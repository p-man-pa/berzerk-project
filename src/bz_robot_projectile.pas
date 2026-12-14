unit bz_robot_projectile;

interface

procedure robot_projectile_draw;
procedure robot_projectile_erase(projectileNum: byte);
procedure robot_projectile_move;
procedure robot_projectile_fire;
procedure robot_projectile_check_collisions();

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_projectile,
    bz_robot;

{------------------------------------------------------------------------------
    robot_projectile_draw

    Draws active robot projectiles using the five PMG objects reserved
    for robot bullets.

    Projectile slot 0 -> Player 1
    Projectile slot 1 -> Player 2
    Projectile slot 2 -> Player 3
    Projectile slot 3 -> Missile 0
    Projectile slot 4 -> Missile 1
------------------------------------------------------------------------------}
procedure robot_projectile_draw;
var
    i             : byte;
    player        : byte;
    missile       : byte;
    shift         : byte;
    mask          : byte;
    bulletGraphic : byte;
    p, f          : ^byte;
begin

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin

        if Projectiles[i]^.projectileType = ptRobotBullet then
        begin

            { -------------------------------------------------------------- }
            { PLAYER BASED PROJECTILES - P1, P2, P3                         }
            { -------------------------------------------------------------- }
            if i <= 2 then
            begin

                // Slot 0 -> P1, Slot 1 -> P2, Slot 2 -> P3
                player := i + 1;

                p := pointer(PMG_BASE + PMG_OFFSET_P0 + (word(player) * $100) + Projectiles[i]^.y);
                f := PlayerMissiles[Projectiles[i]^.direction];

                // Redraw vertical graphics only if Y changed
                if Projectiles[i]^.y <> Projectiles[i]^.oldY then
                begin
                    robot_projectile_erase(i);

                    p^ := f^; inc(p); inc(f);
                    p^ := f^; inc(p); inc(f);
                    p^ := f^; inc(p); inc(f);
                    p^ := f^;
                end;

                { Set horizontal position for P1/P2/P3 }
                PMG_hpos[player] := Projectiles[i]^.x;
            end

            { -------------------------------------------------------------- }
            { MISSILE BASED PROJECTILES - M0, M1                            }
            { -------------------------------------------------------------- }
            else
            begin

                // Slot 3 -> M0, Slot 4 -> M1
                missile := i - 3;

                mask  := MISSILE_MASKS[missile];
                shift := MISSILE_SHIFT[missile];

                p := pointer(PMG_BASE + PMG_OFFSET_MX + Projectiles[i]^.y);
                f := Missiles[Projectiles[i]^.direction];

                // Redraw vertical graphics only if Y changed
                if Projectiles[i]^.y <> Projectiles[i]^.oldY then
                begin
                    robot_projectile_erase(i);

                    bulletGraphic := f^ shl shift;
                    p^ := (p^ and mask) or bulletGraphic;
                    inc(p);
                    inc(f);

                    bulletGraphic := f^ shl shift;
                    p^ := (p^ and mask) or bulletGraphic;
                    inc(p);
                    inc(f);

                    bulletGraphic := f^ shl shift;
                    p^ := (p^ and mask) or bulletGraphic;
                    inc(p);
                    inc(f);

                    bulletGraphic := f^ shl shift;
                    p^ := (p^ and mask) or bulletGraphic;

                end;

                // Set horizontal position for M0/M1
                PMG_hposm[missile] := Projectiles[i]^.x;

            end;

            // Save current projectile position }
            Projectiles[i]^.oldY := Projectiles[i]^.y;

        end;

    end;

end;


{------------------------------------------------------------------------------
    projectile_robot_erase

    Erases the previous graphics for one robot projectile.

    Slots 0-2 use Players P1-P3.
    Slots 3-4 use Missiles M0-M1.
------------------------------------------------------------------------------}
procedure robot_projectile_erase(projectileNum: byte);
var
    player  : byte;
    missile : byte;
    mask    : byte;
    p       : ^byte;
begin

    //if (projectileNum >= ROBOT_BULLET_FIRST) and (projectileNum <= ROBOT_BULLET_LAST) then
    if projectileNum <= ROBOT_BULLET_LAST then  // assumes first is always 0
    begin

        // Prevents accessing an invalid previous position
        if Projectiles[projectileNum]^.oldY = 255 then Exit;

        { -------------------------------------------------------------- }
        { PLAYER BASED PROJECTILES                                      }
        { -------------------------------------------------------------- }

        if projectileNum <= 2 then
        begin
            player := projectileNum + 1;
            p := pointer(PMG_BASE + ROBOT_BULLET_PMG_OFFSET[projectileNum] + Projectiles[projectileNum]^.oldY);
            p^ := 0; inc(p);
            p^ := 0; inc(p);
            p^ := 0; inc(p);
            p^ := 0;
        end

        { -------------------------------------------------------------- }
        { MISSILE BASED PROJECTILES                                     }
        { -------------------------------------------------------------- }

        else
        begin
            missile := projectileNum - 3;
            mask    := MISSILE_MASKS[missile];
            p := pointer(PMG_BASE + PMG_OFFSET_MX + Projectiles[projectileNum]^.oldY);
            p^ := p^ and mask; inc(p);
            p^ := p^ and mask; inc(p);
            p^ := p^ and mask; inc(p);
            p^ := p^ and mask;
        end;

    end;

end;


{------------------------------------------------------------------------------
    robot_projectile_fire

    Attempts to fire a projectile from a single robot.

    Robot projectiles:
      - Use projectile slots 0 through 4
      - Are limited by RobotMaxLasers
      - Use an individual robot firing timer
      - Only fire when the player is aligned horizontally, vertically,
        or diagonally with the robot
------------------------------------------------------------------------------}
procedure robot_projectile_fire;
var
    i, activeShots  : byte;
    spawnX, spawnY  : smallint;
    dir             : TDirection;
    rcx, rcy    : byte;
    pcx, pcy    : byte;
    dx, dy      : byte;
    diff        : byte;
    robotNum    : byte;
begin

    // If there are no robots, exit early
    if RobotCount = 0 then Exit;
    if RobotMaxLasers = 0 then Exit;

    // ----------------------------------------------------------
    // UPDATE GLOBAL ROBOT FIRING COOLDOWN
    // ----------------------------------------------------------
    if RobotLaserCooldown > 0 then
    begin
        Dec(RobotLaserCooldown);
        if RobotLaserCooldown > 0 then Exit;
    end;    

    // ----------------------------------------------------------
    // SELECT NEXT ROBOT
    // ----------------------------------------------------------
    robotNum := RobotFireIndex;
    Inc(RobotFireIndex);
    if RobotFireIndex >= RobotCount then
        RobotFireIndex := 0;
    
    // ----------------------------------------------------------
    // CAN THIS ROBOT TYPE FIRE?                                 
    // ----------------------------------------------------------
    if Not RobotActive[robotNum] then Exit;
    if RobotState[robotNum] >= psExplodeStart then Exit;            

    { ---------------------------------------------------------- }
    { CHECK GLOBAL ROBOT LASER LIMIT                             }
    { ---------------------------------------------------------- }

    activeShots := 0;
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        if Projectiles[i]^.projectileType = ptRobotBullet then
        begin
            Inc(activeShots);
            if activeShots >= RobotMaxLasers then
                Exit;
        end;
    end;

    { ---------------------------------------------------------- }
    { GET PLAYER AND ROBOT CENTER COORDINATES                    }
    { ---------------------------------------------------------- }
    
    rcx := robotCX[robotNum];
    rcy := robotCY[robotNum];

    pcx := Player.cx;
    pcy := Player.cy;

    { ---------------------------------------------------------- }
    { CALCULATE CENTER-TO-CENTER DISTANCE                        }
    { ---------------------------------------------------------- }

    if rcx < pcx then
        dx := pcx - rcx
    else
        dx := rcx - pcx;

    if rcy < pcy then
        dy := pcy - rcy
    else
        dy := rcy - pcy;

    { ---------------------------------------------------------- }
    { GET DIRECTION TO PLAYER                                    }
    { ---------------------------------------------------------- }

    if dx <= ROBOT_FIRE_TOLERANCE then
    begin
        { Player is vertically aligned }
        if rcy > pcy then
            dir := dirUp
        else if rcy < pcy then
            dir := dirDown
        else
            Exit;
    end
    else if dy <= ROBOT_FIRE_TOLERANCE then
    begin
        { Player is horizontally aligned }
        if rcx > pcx then
            dir := dirLeft
        else
            dir := dirRight;
    end
    else
    begin
        { Player is diagonally positioned }
        if rcy > pcy then
        begin
            if rcx > pcx then
                dir := dirUpLeft
            else
                dir := dirUpRight;
        end
        else
        begin
            if rcx > pcx then
                dir := dirDownLeft
            else
                dir := dirDownRight;
        end;
    end;
    
    { ---------------------------------------------------------- }
    { CHECK FIRING ALIGNMENT                                     }
    { ---------------------------------------------------------- }

    case dir of

        { Vertical shot }
        dirUp, dirDown:
        begin
            if dx > ROBOT_FIRE_TOLERANCE then
                Exit;
        end;

        { Horizontal shot }
        dirLeft, dirRight:
        begin
            if dy > ROBOT_FIRE_TOLERANCE then
                Exit;
        end;

        { Diagonal shot }
        dirUpLeft, dirUpRight, dirDownLeft, dirDownRight:
        begin
            if dx > dy then
                diff := dx - dy
            else
                diff := dy - dx;

            if diff > ROBOT_FIRE_TOLERANCE then
                Exit;
        end;

    end;

    { ---------------------------------------------------------- }
    { FIND AVAILABLE PROJECTILE SLOT                             }
    { ---------------------------------------------------------- }

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        if Projectiles[i]^.projectileType = ptNone then
        begin

            // Found an available projectile slot, initialize it
            Projectiles[i]^.projectileType := ptRobotBullet;

            // Convert screen coordinates to PMG coordinates
            spawnX := robotX[robotNum] + PLAYER_PMG_X_OFF;
            spawnY := robotY[robotNum] + PLAYER_PMG_Y_OFF;

            // Apply directional spawn offsets
            Inc(spawnX, ROBOT_SPAWN_OFFSET_X[dir]);
            Inc(spawnY, ROBOT_SPAWN_OFFSET_Y[dir]);

            // Adjust for graphic offsets: slots 0-2 use hardware players (P1-P3),
            // while slots 3-4 use hardware missiles (M0-M1).            
            if i <= 2 then
            begin
                Inc(spawnX, ROBOT_PLAYER_GFX_X[dir]);
                Inc(spawnY, ROBOT_PLAYER_GFX_Y[dir]);
            end
            else
            begin
                Inc(spawnX, ROBOT_MISSILE_GFX_X[dir]);
                Inc(spawnY, ROBOT_MISSILE_GFX_Y[dir]);
            end;
            
            // CREATE PROJECTILE
            Projectiles[i]^.x              := spawnX;
            Projectiles[i]^.y              := spawnY;
            Projectiles[i]^.oldY           := 255;
            Projectiles[i]^.direction      := dir;
            Projectiles[i]^.owner          := robotNum;
            //Projectiles[i]^.moveTimer      := RobotLaserMoveDelay;
            
            // RESET THIS ROBOT'S FIRING TIMER
            RobotLaserCooldown := RobotLaserDelay;

            audio_play_sound(SND_ROBOT_LASER);

            Exit;
        end;
    end;
end;


{------------------------------------------------------------------------------
    robot_projectile_move

    Moves all active robot bullets in their current direction.
    Bullet speed is controlled by RobotLaserSpeed.
    Bullets that leave the playable area are deactivated.
------------------------------------------------------------------------------}
procedure robot_projectile_move;
var
    i, s : byte;
    newX : smallint;
    newY : smallint;
    direction: Byte;
begin

    // Process only robot projectile slots
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        // Only process active projectiles
        if Projectiles[i]^.projectileType = ptRobotBullet then
        begin

            // ----------------------------------------------------------
            // CHECK PROJECTILE MOVEMENT TIMER
            // ----------------------------------------------------------

            // Decrement the movement timer
            {if Projectiles[i]^.moveTimer > 0 then
                Projectiles[i]^.moveTimer := Projectiles[i]^.moveTimer - 1;

            // Skip movement until the timer reaches zero
            if Projectiles[i]^.moveTimer > 0 then
                Continue;

            // Reset the movement timer
            Projectiles[i]^.moveTimer := RobotLaserMoveDelay;}

            // ----------------------------------------------------------
            // MOVE PROJECTILE
            // ----------------------------------------------------------
            
            // Move projectile based on robot laser speed
            for s := 1 to RobotLaserSpeed do
            begin

                // CALCULATE NEW POSITION
                direction := Projectiles[i]^.direction;

                if robotLaserSpeed = 2 then
                begin
                    newX := SmallInt(Projectiles[i]^.x) + ROBOT_MISSILE_FAST_DIR_X[direction];
                    newY := SmallInt(Projectiles[i]^.y) + ROBOT_MISSILE_FAST_DIR_Y[direction];
                end
                else
                begin
                    newX := SmallInt(Projectiles[i]^.x) + ROBOT_MISSILE_SLOW_DIR_X[direction];
                    newY := SmallInt(Projectiles[i]^.y) + ROBOT_MISSILE_SLOW_DIR_Y[direction];
                end;

                // If the projectile is outside the playable area, erase it and reset the projectile slot
                if (newX > PLAYFIELD_RIGHT) or (newX < PLAYFIELD_LEFT) or
                   (newY > PLAYFIELD_BOTTOM) or (newY < PLAYFIELD_TOP) then
                begin
                    robot_projectile_erase(i);
                    projectile_reset(i);
                    Break;
                end;

                // Update the projectile's position
                Projectiles[i]^.x := byte(newX);
                Projectiles[i]^.y := byte(newY);

            end;

        end;

    end;

end;

{------------------------------------------------------------------------------
    robot_projectile_check_collisions

    Checks active robot projectiles for collisions with the player and
    maze using GTIA hardware collision registers.

    Robot projectile slots:
        0 = P1
        1 = P2
        2 = P3
        3 = M0
        4 = M1

    Player 0 (P0) is the human player.
------------------------------------------------------------------------------}
procedure robot_projectile_check_collisions;
var
    i                  : byte;
    missile            : byte;
    playfieldCollision : byte;
    playerCollision    : byte;
    translatedBulletX  : byte;      // Bullet X translated to bitmap coordinates
    translatedBulletY  : byte;      // Bullet Y translated to bitmap coordinates
begin

    // Process robot projectile slots only
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin

        if Projectiles[i]^.projectileType = ptNone then
            Continue;

        // ----------------------------------------------------------
        // HARDWARE PLAYERS P1, P2, P3
        // ----------------------------------------------------------
        if i <= 2 then
        begin

            asm
                ldy i

                // P1PF, P2PF, P3PF
                lda $D005,y
                sta playfieldCollision

                // P1PL, P2PL, P3PL
                lda $D00D,y
                sta playerCollision
            end;

        end

        // ----------------------------------------------------------
        // HARDWARE MISSILES M0, M1
        // ----------------------------------------------------------
        else
        begin

            missile := i - 3;

            asm
                ldy missile

                // M0PF, M1PF
                lda $D000,y
                sta playfieldCollision

                // M0PL, M1PL
                lda $D008,y
                sta playerCollision
            end;

        end;

        // ----------------------------------------------------------
        // CHECK PLAYER COLLISION
        // ----------------------------------------------------------
        if (playerCollision and P0_MASK) <> 0 then
        begin

            // Only damage the player if not invincible or dying
            if (Player.invincible = false) and
               (Player.state <> byte(psExplodeStart)) and
               (Player.state <> byte(psExploding)) and
               (Player.state <> byte(psDead)) then
            begin
                Player.state := byte(psExplodeStart);
            end;

            // Remove the projectile
            robot_projectile_erase(i);
            projectile_reset(i);

            Continue;
        end;

        // ----------------------------------------------------------
        // CHECK MAZE COLLISIONS
        // ----------------------------------------------------------
        if (playfieldCollision and
           (PF1_MASK or PF2_MASK or PF3_MASK)) <> 0 then
        begin

            // Remove the projectile
            robot_projectile_erase(i);
            projectile_reset(i);

            Continue;
        end;

        // ----------------------------------------------------------
        // CHECK ROBOT COLLISIONS
        // ----------------------------------------------------------
        if (playfieldCollision and
           (PF0_MASK)) <> 0 then
        begin
            // Translate PMG coordinates into bitmap/playfield coordinates
            translatedBulletX := Projectiles[i]^.x - 48;
            translatedBulletY := Projectiles[i]^.y - 32;

            robot_destroy(translatedBulletX, translatedBulletY, MISSILE_WIDTH, MISSILE_HEIGHT);

            // Remove the projectile
            robot_projectile_erase(i);
            projectile_reset(i);

            Continue;
        end;
        
    end;

end;

end.