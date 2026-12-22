{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_otto.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Controls Evil Otto's arrival, pursuit and bouncing animation.

    Responsibilities:
        - Delay spawning based on the initial robot count.
        - Claim a free hardware player shared with robot shots.
        - Chase the player through walls and speed up as robots die.
        - Draw Otto and check for contact with robots.

    Dependencies:
        atari, b_pmg, bz_audio, bz_globals, bz_maze, bz_robot
        otto_sprites.inc supplies the landing and airborne graphics.

    Notes:
        Player/missile graphics (PMG) retain Otto's sprite between updates.
        Collision checks still run every gameplay frame. bz_player handles
        contact between Otto and the human player.
==============================================================================}

unit bz_otto;

interface

// ============================================================================
// PUBLIC OTTO API
// ============================================================================
procedure otto_init;
procedure otto_move;
procedure otto_draw;
procedure otto_check_collisions;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_maze,
    bz_robot, 
    bz_speech;

const
    OTTO_HEIGHT         = 8;  // Scanlines in each sprite frame
    OTTO_JUMP_VELOCITY  = 6;
    OTTO_GRAVITY        = 1;

    // Initial robot count indexes the delay before Otto appears.
    OTTO_SPAWN_DELAYS : array[0..11] of word = (16, 616, 616, 616, 736, 856, 976, 1096, 1216, 1336, 1456, 1832);

    OTTO_MAX_Y = PLAYER_PMG_Y_OFF + MAZE_HEIGHT - 8;  // Last Y where Otto's 8-line sprite fits.

var
    playerBase  : word;     // PMG address of the player claimed at spawn
    drawPending : boolean;  // Set on spawn and each bounce update

    {$i otto_sprites.inc}

// ============================================================================
// SECTION 1 - INITIALIZATION AND SPAWNING
// ============================================================================

{------------------------------------------------------------------------------
    otto_init

    Reset Otto after the robots spawn so RobotCount selects the arrival
    delay. Set the initial chase position relative to the player's entrance.
    A previous Y of 255 means there is no sprite to erase.
------------------------------------------------------------------------------}
procedure otto_init();
begin
    Otto.active     := false;
    drawPending     := false;

    Otto.x          := Player.x;
    Otto.y          := Player.y + (MAZE_ROOM_OFFSET_Y div 2);
    Otto.oldY       := 255;  // Not drawn yet

    Otto.spawnTimer := OTTO_SPAWN_DELAYS[RobotCount];
    Otto.moveTimer  := 0;
    Otto.chaseStepDue := true;

    Otto.offsetY    := 0;
    Otto.velocityY  := 0;

    Otto.frame      := 0;    // Ground / squash graphic
    Otto.projectileSlot := 255;
end;

{------------------------------------------------------------------------------
    otto_spawn

    Try slots 2, 1 and 0 in order. If all three are busy, leave Otto
    inactive so otto_move can retry on the next update. Cache the PMG
    address and request the first draw only after claiming a slot.
------------------------------------------------------------------------------}
procedure otto_spawn;
var
    i : byte;
begin
    i := 2;
    repeat
        if projectileType[i] = byte(ptNone) then
        begin
            projectileType[i] := byte(ptOtto);

            Otto.projectileSlot := i;
            playerBase := word(PMG_BASE) + PMG_OFFSET_P0 + (word(i + 1) shl 8);
            drawPending := true;

            PMG_hpos[i+1]       := Otto.x;
            PMG_pcolr_S[i+1]    := COLOR_YELLOW;

            Otto.active         := true;
            play_intruder_alert();
            Exit;
        end;

        if i = 0 then Exit;
        Dec(i);
    until false;
end;

// ============================================================================
// SECTION 2 - PURSUIT AND BOUNCING
// ============================================================================

{------------------------------------------------------------------------------
    otto_move

    Count down to spawning, then update the bounce on movement ticks.
    Each surviving robot adds one update to the interval between ticks.
    Otto ignores walls and chases on alternate ticks until the last
    robot dies. He then chases on every tick.
------------------------------------------------------------------------------}
procedure otto_move;
var
    targetY : byte;
begin
    if not Otto.active then
    begin
        if Otto.spawnTimer > 0 then Dec(Otto.spawnTimer);
        if Otto.spawnTimer = 0 then otto_spawn();
        Exit;
    end;

    // Control the rate of movement and bouncing
    if Otto.moveTimer > 0 then
    begin
        Dec(Otto.moveTimer);
        Exit;
    end;

    // A bounce can change the sprite even without a chase step.
    drawPending := true;
    Otto.moveTimer := ((PLAYER_MOVE_SPEED_Y + 4) div 5 - 1) + (RobotCount - RobotKillCount);

    // Aim the chase position half a room below the player so the bounce
    // carries Otto through the player's height.
    if (RobotKillCount = RobotCount) or Otto.chaseStepDue then
    begin
        if Otto.x < Player.x then
            Inc(Otto.x)
        else if Otto.x > Player.x then
            Dec(Otto.x);
        targetY := Player.y + (MAZE_ROOM_OFFSET_Y div 2);
        if Otto.y < targetY then
            Inc(Otto.y)
        else if Otto.y > targetY then
            Dec(Otto.y);
    end;
    Otto.chaseStepDue := not Otto.chaseStepDue;

    // Start a jump after displaying the landing frame
    if Otto.frame = 0 then
    begin
        Otto.velocityY := -OTTO_JUMP_VELOCITY;
        Otto.frame := 1;
    end;

    // Update height above the underlying chase position
    Otto.offsetY := Otto.offsetY + Otto.velocityY;

    // Apply gravity
    Otto.velocityY := Otto.velocityY + OTTO_GRAVITY;

    // Land and display the squash graphic until the next movement update
    if Otto.offsetY >= 0 then
    begin
        Otto.offsetY   := 0;
        Otto.velocityY := 0;
        Otto.frame     := 0;
    end;
end;

// ============================================================================
// SECTION 3 - DRAWING AND COLLISIONS
// ============================================================================

{------------------------------------------------------------------------------
    otto_draw

    Draw on spawn and on movement ticks. Double the signed bounce offset
    to obtain the visible Y position. Keep the previous image if the new
    sprite would extend outside the hardware player's 256-byte page.
------------------------------------------------------------------------------}
procedure otto_draw;
var
    destPointer : pointer;
    drawY       : smallint;
begin
    if not Otto.active then Exit;
    if not drawPending then Exit;

    // PMG memory retains the last sprite between movement updates.
    drawPending := false;

    drawY := SmallInt(Otto.y) + SmallInt(Otto.offsetY) * 2;

    if (drawY < 0) or (drawY > 256 - OTTO_HEIGHT) then Exit;

    // Clear the previous position before drawing at a different Y
    if Otto.oldY <> byte(drawY) then
    begin
        if Otto.oldY <> 255 then
            FillChar(pointer(playerBase + Otto.oldY), OTTO_HEIGHT, 0);
    end;

    PMG_hpos[Otto.projectileSlot + 1] := Otto.x;

    destPointer := pointer(playerBase + word(drawY));

    if Otto.frame = 0 then
        move(otto1FrameLand, destPointer, OTTO_HEIGHT)
    else
        move(otto0FrameBounce, destPointer, OTTO_HEIGHT);

    Otto.oldY := byte(drawY);
end;

{------------------------------------------------------------------------------
    otto_check_collisions

    Use the hardware player's PF0 collision bit to detect possible robot
    contact. Convert the last drawn height to maze coordinates so the
    collision rectangle follows the bounce, even on frames without a draw.
------------------------------------------------------------------------------}
procedure otto_check_collisions;
const
    OTTO_WIDTH = 8;
var
    playerPF: array[0..2] of byte absolute $D005;  // P1PF through P3PF
    x, y: byte;
begin
    if not Otto.active then Exit;
    if (playerPF[Otto.projectileSlot] and PF0_MASK) = 0 then Exit;
    if Otto.oldY = 255 then Exit;

    // Clip at the maze origin to avoid unsigned wrap during a bounce.
    x := 0;
    y := 0;
    if Otto.x >= PMG_X_ORIGIN then x := Otto.x - PMG_X_ORIGIN;
    if Otto.oldY >= PMG_Y_ORIGIN then y := Otto.oldY - PMG_Y_ORIGIN;

    // Use the last drawn Y position to include the bounce.
    robot_destroy(x, y, OTTO_WIDTH, OTTO_HEIGHT);
end;

end.