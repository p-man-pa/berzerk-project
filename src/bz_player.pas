{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_player.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Controls the player from the first maze entrance through death
        or escape into the next maze.

    Responsibilities:
        - Apply game settings and initialize each round.
        - Translate joystick input into movement and firing states.
        - Animate and draw hardware player P0.
        - Handle contact with walls, robots and Otto.
        - Select the next entrance when the player leaves the maze.

    Dependencies:
        atari, b_pmg, bz_audio, bz_globals, bz_maze, bz_robot, joystick
        player_sprites.inc supplies the player graphics.

    Notes:
        Player.x and Player.y position P0 in player/missile graphics (PMG).
        Player.sx and Player.sy locate the sprite on the playfield.
        Player.cx and Player.cy identify its center for robot targeting
        and maze room selection.
==============================================================================}

unit bz_player;

interface

// ============================================================================
// PUBLIC PLAYER API
// ============================================================================
procedure player_read_input;
procedure player_init;
procedure player_init_round;
procedure player_blink;
procedure player_animate;
procedure player_move;
procedure player_draw;
procedure player_check_collisions;
function  player_exited_maze: boolean;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_maze,
    bz_robot,
    joystick,
    bz_speech;

var
    {$i player_sprites.inc}

    lastSprite  : pointer;  // Previously drawn player sprite
    lastSpriteY : byte;     // Previous sprite vertical position

// ============================================================================
// SECTION 1 - INPUT AND INITIALIZATION
// ============================================================================

{------------------------------------------------------------------------------
    player_read_input

    A centered stick stops the player even when the trigger is held.
    With a direction selected, the trigger switches from walking to firing.
    bz_player_projectile handles the cooldown and shot allocation.
------------------------------------------------------------------------------}
procedure player_read_input;
var
    st            : byte;                  // Current joystick direction
    stick0Value   : byte absolute $0278;   // Joystick 0 direction
    trigger0Value : byte absolute $0284;   // Joystick 0 trigger
begin
    // Disable controls while exploding or dead
    if Player.state >= psExplodeStart then Exit;

    st := stick0Value;

    if st = 15 then
    begin
        Player.dir   := dirNone;
        Player.state := psStanding;
        Exit;
    end;

    case st of
        joy_right_up:   Player.dir := dirUpRight;
        joy_right_down: Player.dir := dirDownRight;
        joy_left_up:    Player.dir := dirUpLeft;
        joy_left_down:  Player.dir := dirDownLeft;
        joy_up:         Player.dir := dirUp;
        joy_down:       Player.dir := dirDown;
        joy_left:       Player.dir := dirLeft;
        joy_right:      Player.dir := dirRight;
    end;

    if trigger0Value = 0 then
        Player.state := psFiring
    else
        Player.state := psMoving;
end;

{------------------------------------------------------------------------------
    player_init

    Apply the starting score, lives, level, invincibility setting and first
    entrance once per game. These values carry over between rounds.
------------------------------------------------------------------------------}
procedure player_init();
begin
    Player.score        := GameStartScore;
    Player.lives        := GameStartLives;
    Player.level        := GameStartLevel;
    Player.levelOffset  := RobotTypes[GameStartLevel - 1, ROBOT_TYPE_THRESHOLD];
    Player.firstMaze    := true;
    Player.invincible   := GameStartInvincible;
    Player.startRoom    := GameStartRoom;
end;

{------------------------------------------------------------------------------
    player_init_round

    Place the player at the selected entrance and synchronize PMG, playfield
    and center coordinates. Reset animation, movement and the maze bonus
    while preserving the current score and remaining lives.
------------------------------------------------------------------------------}
procedure player_init_round();
begin
    // Clear player/missile graphics
    PMG_Clear;

    // Invalidate the sprite cache after clearing PMG memory.
    lastSprite := nil;

    // Set player starting position based on maze entrance
    case Player.startRoom of

        5:  // Left entrance
        begin
            Player.x := 60;
            Player.y := 110;
        end;

        9:  // Right entrance
        begin
            Player.x := 188;
            Player.y := 110;
        end;

        2:  // Top entrance
        begin
            Player.x := 124;
            Player.y := 52;
        end;

        12: // Bottom entrance
        begin
            Player.x := 124;
            Player.y := 168;
        end;

    else
        Player.x := 0;
        Player.y := 0;
    end;

    // Convert PMG coordinates to ANTIC Mode E screen coordinates
    Player.sx := Player.x - PLAYER_PMG_X_OFF;
    Player.sy := Player.y - PLAYER_PMG_Y_OFF;

    // Calculate player center for robot targeting
    Player.cx := Player.sx + (PLAYER_WIDTH shr 1);
    Player.cy := Player.sy + (PLAYER_HEIGHT shr 1);

    // Initialize current maze room for robot wall avoidance
    Player.room := maze_get_room_index(Player.cx, Player.cy);

    // Initialize player state and animation
    Player.dir        := dirNone;
    Player.state      := psStanding;
    Player.frame      := 0;
    Player.frameCount := 0;

    // Reset death timer and maze completion bonus
    Player.deathTimer := PLAYER_DEATH_TIME;
    Player.bonus      := 0;

    // Reset fractional movement accumulators
    Player.moveCountX := 0;
    Player.moveCountY := 0;

    // Initialize hardware player
    PMG_hpos0      := Player.x;     // Set horizontal position
    PMG_pcolr_S[0] := COLOR_GREEN;  // Set player color
    PMG_hitclr     := 0;            // Clear collision registers
end;

{------------------------------------------------------------------------------
    player_blink

    Mark the entrance before gameplay starts. Hide P0 by moving it off
    screen, then restore its X position without rewriting sprite memory.
------------------------------------------------------------------------------}
procedure player_blink;
const
    BLINK_INTERVAL = 15;    // Display frames per visible or hidden phase
    BLINK_CYCLES   = 5;     // Number of complete blink cycles
var
    i: byte;

    // Play pending extra-life beeps during the existing entrance delay.
    procedure wait_blink;
    var
        tick: byte;
    begin
        for tick := 1 to BLINK_INTERVAL do
        begin
            audio_update;
            Pause(1);
        end;
    end;
begin
    for i := 1 to BLINK_CYCLES do
    begin

        PMG_hpos[0] := 0;
        wait_blink;

        PMG_hpos[0] := Player.x;
        wait_blink;
    end;
end;

// ============================================================================
// SECTION 2 - ANIMATION, MOVEMENT AND DRAWING
// ============================================================================

{------------------------------------------------------------------------------
    player_animate

    Advance the walking or death frame at the configured interval.
    player_draw manages the separate countdown that ends the death sequence.
------------------------------------------------------------------------------}
procedure player_animate;
begin

    if (Player.state <> psMoving) and
       (Player.state <> psExploding) then Exit;

    Inc(Player.frameCount);

    if Player.frameCount < PLAYER_ANIM_SPEED then Exit;

    Player.frameCount := 0;

    Inc(Player.frame);

    if Player.frame >= PLAYER_FRAMES then
        Player.frame := 0;
end;

{------------------------------------------------------------------------------
    player_move

    Accumulate movement independently on each axis. Keep any remainder
    after a pixel step so the two axes can advance at different rates.
    Update the current room using the player's center.
------------------------------------------------------------------------------}
procedure player_move;
begin

    if Player.state <> psMoving then Exit;

    // Horizontal Movement
    if DIR_X[Player.dir] <> 0 then
    begin

        Inc(Player.moveCountX, 5);

        if Player.moveCountX >= PLAYER_MOVE_SPEED_X then
        begin

            Dec(Player.moveCountX, PLAYER_MOVE_SPEED_X);

            // Update PMG, screen and center coordinates
            Player.x  := Player.x + DIR_X[Player.dir];
            Player.sx := Player.x - PLAYER_PMG_X_OFF;
            Player.cx := Player.sx + (PLAYER_WIDTH shr 1);
        end;
    end;

    // Vertical Movement
    if DIR_Y[Player.dir] <> 0 then
    begin

        Inc(Player.moveCountY, 5);

        if Player.moveCountY >= PLAYER_MOVE_SPEED_Y then
        begin

            Dec(Player.moveCountY, PLAYER_MOVE_SPEED_Y);

            // Update PMG, screen and center coordinates
            Player.y  := Player.y + DIR_Y[Player.dir];
            Player.sy := Player.y - PLAYER_PMG_Y_OFF;
            Player.cy := Player.sy + (PLAYER_HEIGHT shr 1);
        end;
    end;

    // Update current maze room using player center coordinates
    if Player.cx < MAZE_WIDTH then
        Player.room := maze_get_room_index(Player.cx, Player.cy);
end;

{------------------------------------------------------------------------------
    player_draw

    Select the sprite for the current state and advance the death countdown
    before checking the drawing cache. Horizontal movement alone requires
    only a position register write.
------------------------------------------------------------------------------}
procedure player_draw;
var
    sprite : pointer;      // Selected player animation frame
begin
    // Select Player Sprite
    case Player.state of

        psStanding:
            sprite := @p0FrameStand;

        // Select running animation based on facing direction
        psMoving:
            case Player.dir of

                dirLeft, dirUpLeft, dirDownLeft:
                    sprite := p0RunLeftFrames[Player.frame];

                dirNone:
                    Exit;

            else
                sprite := p0RunRightFrames[Player.frame];
            end;

        // Select directional firing sprite
        psFiring:
            sprite := p0FireFrames[Player.dir];

        // All lethal hits reach this state once, including robot shots.
        psExplodeStart:
        begin
            play_got_intruder();
            Player.frame      := 0;
            Player.frameCount := 0;
            Player.deathTimer := PLAYER_DEATH_TIME;
            Player.state      := psExploding;
            Exit;
        end;

        // Select death animation frame and update countdown
        psExploding:
        begin
            sprite := p0DeathFrames[Player.frame];

            if Player.deathTimer > 0 then
                Dec(Player.deathTimer);

            // Keep the death sequence active until the announcement finishes.
            if Player.deathTimer = 0 then
                if not speech_is_active then Player.state := psDead;
        end;

        // Report death to the main loop after the last animation update.
        psDead:
        begin
            GameState := GAME_STATE_DEAD;
            Exit;
        end;

    end;

    // Update Hardware Player

    // Update horizontal position independently of sprite graphics
    PMG_hpos0 := Player.x;

    // Skip rendering when sprite and vertical position are unchanged
    if (sprite = lastSprite) and (Player.y = lastSpriteY) then Exit;

    lastSprite  := sprite;
    lastSpriteY := Player.y;

    // Copy selected sprite into player/missile graphics memory
    Move(sprite, pointer(PMG_BASE + PMG_OFFSET_P0 + Player.y),
         PLAYER_HEIGHT);
end;

// ============================================================================
// SECTION 3 - COLLISIONS AND MAZE EXITS
// ============================================================================

{------------------------------------------------------------------------------
    player_check_collisions

    Check P0 against robots and maze walls first, then Otto if neither
    playfield bit was set. Ignore hits while invincible or dying.
    bz_robot_projectile handles hits from robot shots.
------------------------------------------------------------------------------}
procedure player_check_collisions;
begin

    if Player.invincible then Exit;
    if Player.state >= psExplodeStart then Exit;

    // Check Playfield Collisions

    // PF0 = Robot graphics
    // PF2 = Maze walls
    if (P0PF and (PF0_MASK or PF2_MASK)) = 0 then
    begin
        // Check Evil Otto Collision

        if not Otto.active then Exit;

        // Otto occupies hardware player P1, P2 or P3 according to his slot.
        if (PMG_ppl[Otto.projectileSlot + 1] and
            PMG_collision_player_to_p0) = 0 then Exit;
    end

    // Destroy any robot involved in the player collision
    else if (P0PF and PF0_MASK) <> 0 then
        robot_destroy(Player.sx, Player.sy,
                      PLAYER_WIDTH, PLAYER_HEIGHT);

    // Initiate Player Death Sequence
    Player.state := psExplodeStart;
end;

{------------------------------------------------------------------------------
    player_exited_maze

    Exit when the player's sprite bounds reach a maze boundary.
    Update the maze coordinates and select the opposite entrance for the
    next round. The main loop awards the escape bonus.
------------------------------------------------------------------------------}
function player_exited_maze: boolean;
const
    // Use the same sprite dimensions for every animation frame.
    PLAYER_MIN_X = PMG_X_ORIGIN;
    PLAYER_MAX_X = PMG_X_ORIGIN + MAZE_WIDTH - PLAYER_WIDTH;
    PLAYER_MIN_Y = PMG_Y_ORIGIN;
    PLAYER_MAX_Y = PMG_Y_ORIGIN + MAZE_HEIGHT - PLAYER_HEIGHT;
begin
    Result := false;

    // Only standing or moving players can exit.
    if Player.state >= psFiring then Exit;

    if Player.x <= PLAYER_MIN_X then
    begin
        Dec(MazeRoomX);
        Player.startRoom := 9;       // Enter next maze from right
    end

    else if Player.x >= PLAYER_MAX_X then
    begin
        Inc(MazeRoomX);
        Player.startRoom := 5;       // Enter next maze from left
    end

    else if Player.y <= PLAYER_MIN_Y then
    begin
        Dec(MazeRoomY);
        Player.startRoom := 12;      // Enter next maze from bottom
    end

    else if Player.y >= PLAYER_MAX_Y then
    begin
        Inc(MazeRoomY);
        Player.startRoom := 2;       // Enter next maze from top
    end

    else Exit;

    // Signal successful maze completion
    PMG_pcolr_S[0] := COLOR_BLUE;
    Result := true;
end;

end.
