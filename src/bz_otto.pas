unit bz_otto;

interface

procedure otto_init;
procedure otto_move;
procedure otto_draw;
//procedure otto_check_collisions;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_maze;

const
    OTTO_MAX_Y = PLAYER_PMG_Y_OFF + MAZE_HEIGHT - 8;  // Last Y where Otto's 8-line sprite fits.

var
    {$i otto_sprites.inc} 

{------------------------------------------------------------------------------
    otto_init

    Resets Evil Otto at the start of each room.
    spawnDelay specifies the number of updates before he appears.
------------------------------------------------------------------------------}
procedure otto_init();
begin
    Otto.active     := false;

    Otto.x          := Player.x;
    Otto.y          := Player.y + (MAZE_ROOM_OFFSET_Y div 2);
    Otto.oldX       := 0;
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

    Searches robot projectile slots 2, 1, then 0 for a free hardware player.
    If all three are occupied, leaves Otto inactive so spawning can retry.
------------------------------------------------------------------------------}
procedure otto_spawn;
var
    i : byte;
begin
    if Otto.active then Exit;

    i := 2;
    repeat
        if Projectiles[i]^.projectileType = ptNone then
        begin
            Projectiles[i]^.projectileType := ptOtto;

            Otto.projectileSlot := i;
            Otto.oldY           := 255;
            Otto.moveTimer      := 0;
            Otto.offsetY        := 0;
            Otto.velocityY      := 0;
            Otto.frame          := 0;

            PMG_hpos[i+1]       := Otto.x;
            PMG_pcolr_S[i+1]    := COLOR_YELLOW;

            Otto.active         := true;

            Exit;
        end;

        if i = 0 then Exit;
        Dec(i);
    until false;
end;

{------------------------------------------------------------------------------
    otto_move

    Counts down until Otto spawns.
    Once active, moves him toward the player and updates his bounce.
    Otto ignores maze walls.
------------------------------------------------------------------------------}
procedure otto_move;
var
    targetY : Word;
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

    Otto.moveTimer := ((Word(PLAYER_MOVE_SPEED_Y) + 4) div 5) + (RobotCount - RobotKillCount) - 1;
    
    // Chase the player's position
    if (RobotKillCount = RobotCount) or Otto.chaseStepDue then
    begin
        if Otto.x < Player.x then
            Inc(Otto.x)
        else if Otto.x > Player.x then
            Dec(Otto.x);
        targetY := Word(Player.y) + (MAZE_ROOM_OFFSET_Y div 2);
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

{------------------------------------------------------------------------------
    otto_draw

    Draws Otto using his allocated hardware player, P1–P3.
    Clears the previous graphic when his vertical position changes.
    Frame 0 = landing; frame 1 = airborne.
------------------------------------------------------------------------------}
procedure otto_draw;
var
    destPointer : pointer;
    playerBase  : word;
    drawY       : smallint;
begin
    if not Otto.active then Exit;

    playerBase := word(PMG_BASE) + PMG_OFFSET_P0 + (word(Otto.projectileSlot + 1) * $100);

    //drawY := smallint(Otto.y) + Otto.offsetY;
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

end.