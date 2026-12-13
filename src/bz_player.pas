unit bz_player;

interface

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
    joystick;

var
    {$i player_sprites.inc} 

procedure player_read_input();
var 
    st  : byte;
    stick_ports: array[0..1] of byte absolute $278;
    strig_ports: array [0..1] of byte absolute $0284; 
begin
    isTriggerPulled := false;
    
    // If the player is exploding or dead, lock them out of controls
    if (Player.state = psExplodeStart) or 
       (Player.state = psExploding) or 
       (Player.state = psDead) then Exit;

    { Read standard Atari joystick 0 port state directly }
    st := stick_ports[0]; 

    if st = 15 then begin
        Player.dir := dirNone;
        Player.state := psStanding;
    end
    else begin

        // Default to moving when the stick is tilted
        Player.state := psMoving; 

        // Map hardware joystick registers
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
    end;

    // Only valid if the stick is actively tilted
    if (strig_ports[0] = 0) and (st <> 15) then 
    begin
        Player.state := psFiring;
        isTriggerPulled := true;
    end;

end;

procedure player_init();
begin    
    Player.score        := GameStartScore;
    Player.lives        := GameStartLives;
    Player.level        := GameStartLevel;
    Player.invincible   := GameStartInvincible;
    Player.room         := GameStartRoom;
    Player.startRoom    := GameStartRoom;
end;

procedure player_init_round();
var
    startX, startY : byte;
begin
    
    startX := 0;
    startY := 0;
    case Player.startRoom of
        5: // Left
        begin
            startX := 60;
            startY := 110;
        end;
        
        9: // Right
        begin
            startX := 188;
            startY := 110;
        end;

        2: // Top
        begin
            startX := 124;
            startY := 52;
        end;
        
        12: // Bottom
        begin
            startX := 124;
            startY := 168;
        end;

    end;

    { initialize the players }
    PMG_Clear;

    Player.x            := startX;
    Player.y            := startY;
    Player.oldY         := Player.y;
    
    { Convert PMG coordinates to ANTIC Mode E screen coordinates }
    Player.sx := Player.x - PLAYER_PMG_X_OFF;
    Player.sy := Player.y - PLAYER_PMG_Y_OFF;
    Player.oldSX        := Player.sx;
    Player.oldSY        := Player.sy;
    
    { Calculate center in ANTIC Mode E screen coordinates }
    Player.cx := Player.sx + (PLAYER_WIDTH shr 1);
    Player.cy := Player.sy + (PLAYER_HEIGHT shr 1);
    Player.oldCX         := Player.cx;
    Player.oldCY         := Player.cy;

    Player.dir          := dirNone;
    Player.state        := psStanding;
    Player.frame        := 0;
    Player.frameCount   := 0;

    Player.deathTimer   := PLAYER_DEATH_TIME;
    Player.bonus        := 0;

    Player.moveCountX   := 0;
    Player.moveCountY   := 0;
    
    PMG_hpos0           := Player.x;
    PMG_pcolr_S[0]      := COLOR_GREEN;
    PMG_hitclr          := 0;    // Clear hardware collision registers

end;

procedure player_blink;
const
    BLINK_INTERVAL = 15;
    BLINK_CYCLES   = 5;
var
    i, j: byte;
begin
    for i := 1 to BLINK_CYCLES do
    begin
        // Hide player
        PMG_hpos[0] := 0;

        // Wait 10 frames
        for j := 1 to BLINK_INTERVAL do
            Pause(1);

        // Show player
        PMG_hpos[0] := Player.x;

        // Wait 10 frames
        for j := 1 to BLINK_INTERVAL do
            Pause(1);
    end;

    // Ensure player is visible when finished
    PMG_hpos[0] := Player.x;
end;

procedure player_animate;
begin

    case Player.state of
        
        psMoving, psExploding:
        begin
            Inc(Player.frameCount);
            if Player.frameCount >= PLAYER_ANIM_SPEED then
            begin
                Player.frameCount := 0;
                Player.frame := (Player.frame + 1) mod PLAYER_FRAMES;
            end;
        end;

    end;

end;

procedure player_move;
begin

    // Only allow position updates if the player is actively moving
    if Player.state <> psMoving then Exit;

    // Check the lookup table to see if the current direction requires left/right movement
    if DIR_X[Player.dir] <> 0 then
    begin
        Inc(Player.moveCountX, 5);
        if Player.moveCountX >= PLAYER_MOVE_SPEED_X then
        begin
            Player.oldSX := Player.sx;
            Player.oldCX := Player.cx;
            Dec(Player.moveCountX, PLAYER_MOVE_SPEED_X);
            Player.x  := Player.x + DIR_X[Player.dir]; 
            Player.sx := Player.x - PLAYER_PMG_X_OFF;
            Player.cx := Player.sx + (PLAYER_WIDTH shr 1);
        end;
    end;

    // Check the lookup table to see if the current direction requires up/down movement
    if DIR_Y[Player.dir] <> 0 then
    begin
        //Player.moveCountY := Player.moveCountY + 1.0;   
        Inc(Player.moveCountY, 5);
        if Player.moveCountY >= PLAYER_MOVE_SPEED_Y then
        begin
            Player.oldY  := Player.y;
            Player.oldSY := Player.sy;
            Player.oldCY := Player.cy;
            Dec(Player.moveCountY, PLAYER_MOVE_SPEED_Y);
            Player.y  := Player.y + DIR_Y[Player.dir]; 
            Player.sy := Player.y - PLAYER_PMG_Y_OFF;
            Player.cy := Player.sy + (PLAYER_HEIGHT shr 1);
        end;
    end;

    Player.room := maze_get_room_index_player(Player.x, Player.y);

end;

procedure player_draw;
var
    destPointer : pointer;
begin

    { Calculate the destination memory address }
    destPointer := pointer(PMG_BASE + PMG_OFFSET_P0 + Player.y);

    { Blit the animation frame into PMG memory based on state and direction }
    case Player.state of

        psStanding:
        begin
            PMG_hpos0 := Player.x;
            move(p0FrameStand, destPointer, PLAYER_HEIGHT);
        end;

        psMoving:
        begin
            PMG_hpos0 := Player.x;
            case Player.dir of
                dirRight, dirUpRight, dirDownRight, dirUp, dirDown:
                    move(p0RunRightFrames[Player.frame], destPointer, PLAYER_HEIGHT);
                dirLeft, dirUpLeft, dirDownLeft:
                    move(p0RunLeftFrames[Player.frame], destPointer, PLAYER_HEIGHT);
            end;
        end;

        psExplodeStart:
        begin
          Player.frame      := 0;
          Player.frameCount := 0;
          Player.deathTimer := PLAYER_DEATH_TIME;
          Player.state      := psExploding;          
        end;

        psExploding:
        begin
            PMG_hpos0 := Player.x; 
            move(p0DeathFrames[Player.frame], destPointer, PLAYER_HEIGHT);  

            if Player.deathTimer > 0 then
                dec(Player.deathTimer);

            if Player.deathTimer = 0 then
                Player.state := psDead;    
        end;

        psFiring:
        begin
            // Simply render the gun pointing in the active direction
            PMG_hpos0 := Player.x; 
            move(p0FireFrames[Player.dir], destPointer, PLAYER_HEIGHT);            

            {if fireCooldown > 0 then
            begin
                dec(fireCooldown);
            end else begin
                move(p0FireFrames[Player.dir], destPointer, PLAYER_HEIGHT);
                FirePlayerBullet();
            end;}
        end;
        
        psDead:
        begin
            GameState := GAME_STATE_DEAD; 
        end;
    end;
end;

procedure player_check_collisions;
begin

    if not Player.invincible and 
          (Player.state <> psExplodeStart) and
          (Player.state <> psExploding) and
          (Player.state <> psDead) then
    begin
        // Player touched Evil Otto
        if Otto.active and ((PMG_ppl[Otto.projectileSlot + 1] and PMG_collision_player_to_p0) <> 0) then
        begin
            Player.state := psExplodeStart;
            audio_play_sound(SND_PLAYER_DIE);
        end;
    
        // Player touched wall
        if (P0PF and PF2_MASK) <> 0 then
        begin
            Player.state := psExplodeStart;
            audio_play_sound(SND_PLAYER_DIE);
        end;

        // Player touched robot
        if (P0PF and PF0_MASK) <> 0 then
        begin
            // lookup to determine WHICH robot
            robot_destroy(Player.sx, Player.sy, PLAYER_WIDTH, PLAYER_HEIGHT);

            // Kill the player
            Player.state := psExplodeStart;
            audio_play_sound(SND_PLAYER_DIE);
        end;
    end;
end;

{------------------------------------------------------------------------------
    player_exited_maze

    Returns TRUE when the player reaches the PMG screen boundary.
------------------------------------------------------------------------------}
function player_exited_maze: boolean;
begin
    if ((Player.state = psMoving) or (Player.state = psStanding)) then
    begin
        if Player.x < PLAYER_MIN_X then
        begin
            Dec(MazeRoomX);
            Player.startRoom := 9;                            
            PMG_pcolr_S[0] := COLOR_BLUE;
            Result := true;
        end
        else if Player.x > PLAYER_MAX_X then
        begin
            Inc(MazeRoomX);
            Player.startRoom := 5;                            
            PMG_pcolr_S[0] := COLOR_BLUE;
            Result := true;
        end
        else if Player.y < PLAYER_MIN_Y then
        begin
            Dec(MazeRoomY);
            Player.startRoom := 12;
            PMG_pcolr_S[0] := COLOR_BLUE;
            Result := true;
        end
        else if Player.y > PLAYER_MAX_Y then
        begin
            Inc(MazeRoomY);
            Player.startRoom := 2;
            PMG_pcolr_S[0] := COLOR_BLUE;
            Result := true;
        end
        else
            Result := false;
    end
end;

end.