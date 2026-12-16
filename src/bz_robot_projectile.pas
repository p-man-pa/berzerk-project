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


// Release a reserved shot using the direction captured at windup.
function robot_projectile_spawn(robotNum: byte; dir: TDirection): boolean;
var
    i: byte;
    spawnX, spawnY: smallint;
begin
    Result := false;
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
            Projectiles[i]^.moveCount      := 0;

            audio_play_sound(SND_ROBOT_LASER);
            Result := true;
            Exit;
        end;
    end;
end;

function robot_begin_firing(robotNum: byte): boolean;
var
    dir: TDirection;
    rcx, rcy, pcx, pcy, dx, dy, diff: byte;
begin
    Result := false;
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
        // Only accept diagonals within the same tolerance as the axes.
        if dx > dy then diff := dx - dy
        else diff := dy - dx;
        if diff > ROBOT_FIRE_TOLERANCE then Exit;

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

    robotFiringDir[robotNum] := dir;
    robotState[robotNum] := byte(psFiring);
    robotAnim[robotNum] := byte(raStand);
    robotFrame[robotNum] := 0;
    robotFrameCount[robotNum] := ROBOT_FIRE_DURATION;
    Result := true;
end;

procedure robot_projectile_fire;
var
    i, reservedShots: byte;
begin
    if (RobotCount = 0) or (RobotMaxLasers = 0) then Exit;

    // Count flying shots before releasing any pending shots.
    reservedShots := 0;
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
        if Projectiles[i]^.projectileType = ptRobotBullet then Inc(reservedShots);

    // Finish existing windups first. A release keeps its reservation.
    for i := 0 to RobotCount - 1 do
    begin
        if not robotActive[i] then Continue;
        if robotState[i] >= byte(psExplodeStart) then Continue;
        if robotState[i] = byte(psFiring) then
        begin
            Inc(reservedShots);
            if robotFrameCount[i] > 0 then Dec(robotFrameCount[i]);
            if robotFrameCount[i] > 0 then
            begin
                // Advance the standing eye animation every two updates.
                if (robotFrameCount[i] and 1) = 0 then
                begin
                    Inc(robotFrame[i]);
                    if robotFrame[i] >= ROBOT_STAND_FRAMES then robotFrame[i] := 0;
                end;
                Continue;
            end;
            if not robot_projectile_spawn(i, TDirection(robotFiringDir[i])) then Continue;
            robotShotTimer[i] := RobotLaserDelay;
            robotFiringDir[i] := dirNone;
            robotState[i] := byte(psStanding);
            robotFrame[i] := 0;
        end
        else if robotShotTimer[i] > 0 then
            Dec(robotShotTimer[i]);
    end;

    // New windups start at the full duration, even when several start together.
    for i := 0 to RobotCount - 1 do
    begin
        if reservedShots >= RobotMaxLasers then Break;
        if not robotActive[i] then Continue;
        if robotState[i] >= byte(psFiring) then Continue;
        if robotShotTimer[i] <> 0 then Continue;
        if robot_begin_firing(i) then Inc(reservedShots);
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
    i: byte;
begin
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        if Projectiles[i]^.projectileType <> ptRobotBullet then Continue;
        if not projectile_advance(i, RobotLaserSpeed = 2) then
        begin
            robot_projectile_erase(i);
            projectile_reset(i);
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