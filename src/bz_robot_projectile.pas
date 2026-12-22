{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_robot_projectile.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Manages robot shots from target selection through impact or removal.

    Responsibilities:
        - Check firing alignment and reserve capacity during the firing delay.
        - Allocate hardware slots and position shots at the robot's muzzle.
        - Move, draw and erase shots using player/missile graphics (PMG).
        - Resolve hits on the player, maze and other robots.

    Dependencies:
        atari, b_pmg, bz_audio, bz_globals, bz_projectile, bz_robot

    Notes:
        Slots 0-2 use hardware players P1-P3. Otto can claim one of these
        slots. Slots 3-4 use missiles M0-M1 and share scanline bytes with
        the player's missiles. Only ptRobotBullet slots belong to this unit.
==============================================================================}

unit bz_robot_projectile;

interface

// ============================================================================
// PUBLIC ROBOT PROJECTILE API
// ============================================================================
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

const
    // Direction tables follow TDirection. Add the common muzzle offsets to
    // the robot position in PMG coordinates, then apply one hardware adjustment.

    // Common offsets for both hardware players and missiles.
    ROBOT_SPAWN_OFFSET_X : array[0..8] of shortint = (7, 7, 1, -1, 1, 1, -1, -1, 0);
    ROBOT_SPAWN_OFFSET_Y : array[0..8] of shortint = (-4, 7, 7, 7, 0, 7, 0, 7, 0);

    // Additional offsets for shots drawn with P1-P3.
    ROBOT_PLAYER_GFX_X   : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);
    ROBOT_PLAYER_GFX_Y   : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);

    // Additional offsets for shots drawn with M0-M1.
    ROBOT_MISSILE_GFX_X  : array[0..8] of shortint     = (-1, -1, 7, 0, 7, 7, 0, 0, 0);
    ROBOT_MISSILE_GFX_Y  : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);

// ============================================================================
// SECTION 1 - DRAWING AND ERASURE
// ============================================================================

{------------------------------------------------------------------------------
    robot_projectile_draw

    Redraw four scanlines on the first draw or a change in Y. Horizontal
    movement only requires a position register write. Keep both drawing
    paths unrolled to avoid loop overhead for each active shot.
------------------------------------------------------------------------------}
procedure robot_projectile_draw;
var
    i             : byte;      // Projectile pool index
    missile       : byte;      // Hardware missile index (M0 or M1)
    mask          : byte;      // Mask to preserve other missiles
    shift         : byte;      // Missile graphics bit offset
    bulletGraphic : byte;      // Shifted missile graphics data
    p, f          : ^byte;     // PMG memory and sprite data pointers

    // HPOSP1 through HPOSM1 are consecutive in projectile slot order.
    robotBulletHPos : array[0..4] of byte absolute $D001;

begin

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        // Skip inactive slots and slots occupied by Otto
        if projectileType[i] <> byte(ptRobotBullet) then Continue;

        // Redraw graphics only when the vertical position changes
        if projectileY[i] <> projectileOldY[i] then
        begin

            robot_projectile_erase(i);

            // Hardware Players P1-P3 (Slots 0-2)
            if i <= 2 then
            begin

                p := pointer(PMG_BASE + ROBOT_BULLET_PMG_OFFSET[i]
                             + projectileY[i]);

                f := PlayerMissiles[projectileDirection[i]];

                // Draw four scanlines using unrolled indexed access
                p[0] := f[0];
                p[1] := f[1];
                p[2] := f[2];
                p[3] := f[3];
            end

            // Hardware Missiles M0-M1 (Slots 3-4)
            else
            begin

                missile := i - 3;

                mask  := MISSILE_MASKS[missile];
                shift := MISSILE_SHIFT[missile];

                // Calculate PMG destination and sprite pointers
                p := pointer(PMG_BASE + PMG_OFFSET_MX + projectileY[i]);
                f := Missiles[projectileDirection[i]];

                // Draw four scanlines while preserving other missile bits
                bulletGraphic := f[0] shl shift;
                p[0] := (p[0] and mask) or bulletGraphic;

                bulletGraphic := f[1] shl shift;
                p[1] := (p[1] and mask) or bulletGraphic;

                bulletGraphic := f[2] shl shift;
                p[2] := (p[2] and mask) or bulletGraphic;

                bulletGraphic := f[3] shl shift;
                p[3] := (p[3] and mask) or bulletGraphic;
            end;

            // Save vertical position for subsequent erasure
            projectileOldY[i] := projectileY[i];
        end;

        // Update hardware horizontal position every frame
        robotBulletHPos[i] := projectileX[i];
    end;
end;

{------------------------------------------------------------------------------
    robot_projectile_erase

    Erase the four scanlines at the last drawn Y without releasing the slot.
    Clear dedicated player bytes directly and mask shared missile bytes.
------------------------------------------------------------------------------}
procedure robot_projectile_erase(projectileNum: byte);
var
    mask : byte;     // Mask to preserve other missiles
    p    : ^byte;    // PMG memory pointer
begin
    // Validate robot projectile slot (0-4)
    if projectileNum > ROBOT_BULLET_LAST then Exit;

    // Skip projectiles that have not yet been drawn
    if projectileOldY[projectileNum] = 255 then Exit;

    // Hardware Players P1-P3 (Slots 0-2)
    if projectileNum <= 2 then
    begin
        // Calculate PMG address of previously drawn projectile
        p := pointer(PMG_BASE + ROBOT_BULLET_PMG_OFFSET[projectileNum]
                     + projectileOldY[projectileNum]);

        // Clear four scanlines of dedicated player graphics
        p[0] := 0;
        p[1] := 0;
        p[2] := 0;
        p[3] := 0;
    end

    // Hardware Missiles M0-M1 (Slots 3-4)
    else
    begin

        mask := MISSILE_MASKS[projectileNum - 3];

        // Calculate PMG address of previously drawn missile
        p := pointer(PMG_BASE + PMG_OFFSET_MX
                     + projectileOldY[projectileNum]);

        // Clear four scanlines while preserving other missile bits
        p[0] := p[0] and mask;
        p[1] := p[1] and mask;
        p[2] := p[2] and mask;
        p[3] := p[3] and mask;
    end;
end;

// ============================================================================
// SECTION 2 - TARGETING AND FIRING
// ============================================================================

{------------------------------------------------------------------------------
    robot_projectile_spawn

    Claim the first free robot slot and return true. If all slots are busy,
    return false so the firing robot can retry without losing its aim.
------------------------------------------------------------------------------}
function robot_projectile_spawn(robotNum: byte; dir: TDirection): boolean;
var
    i              : byte;    // Projectile pool index
    spawnX, spawnY : byte;    // Hardware graphics alignment offsets
begin

    Result := false;

    // Search projectile slots reserved for robot bullets
    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin

        if projectileType[i] = byte(ptNone) then
        begin

            projectileType[i] := byte(ptRobotBullet);

            // Select graphics alignment offsets based on PMG hardware
            if i <= 2 then
            begin

                spawnX := ROBOT_PLAYER_GFX_X[dir];
                spawnY := ROBOT_PLAYER_GFX_Y[dir];
            end
            else
            begin

                spawnX := ROBOT_MISSILE_GFX_X[dir];
                spawnY := ROBOT_MISSILE_GFX_Y[dir];
            end;

            // Add the PMG origin, directional muzzle offset and hardware alignment.
            projectileX[i] := robotX[robotNum] + PLAYER_PMG_X_OFF
                              + ROBOT_SPAWN_OFFSET_X[dir] + spawnX;

            projectileY[i] := robotY[robotNum] + PLAYER_PMG_Y_OFF
                              + ROBOT_SPAWN_OFFSET_Y[dir] + spawnY;

            // A Y of 255 prevents erasure before the first draw.
            projectileOldY[i]      := 255;
            projectileDirection[i] := byte(dir);
            projectileOwner[i]     := robotNum;
            projectileMoveCount[i] := 0;

            audio_play_sound(SND_ROBOT_LASER);

            Result := true;
            Exit;
        end;
    end;
end;

{------------------------------------------------------------------------------
    robot_begin_firing

    Test alignment with the player's center in vertical, horizontal and
    diagonal order. Return true after saving the direction and starting
    the firing countdown. No hardware slot is claimed at this stage.
------------------------------------------------------------------------------}
function robot_begin_firing(robotNum: byte): boolean;
var
    dir      : TDirection;  // Direction to fire
    rcx, rcy : byte;        // Robot center coordinates
    dx, dy   : byte;        // Absolute distance to player
    diff     : byte;        // Diagonal alignment difference
begin

    Result := false;

    rcx := robotCX[robotNum];
    rcy := robotCY[robotNum];

    if rcx < Player.cx then
        dx := Player.cx - rcx
    else
        dx := rcx - Player.cx;

    // Vertical Firing
    if dx <= ROBOT_FIRE_TOLERANCE then
    begin
        if rcy > Player.cy then
            dir := dirUp
        else if rcy < Player.cy then
            dir := dirDown
        else
            Exit;
    end
    else
    begin
        // Calculate vertical distance only when required
        if rcy < Player.cy then
            dy := Player.cy - rcy
        else
            dy := rcy - Player.cy;

        // Horizontal Firing
        if dy <= ROBOT_FIRE_TOLERANCE then
        begin
            if rcx > Player.cx then
                dir := dirLeft
            else
                dir := dirRight;
        end

        // Diagonal Firing
        else
        begin
            // A 45-degree shot needs nearly equal horizontal and vertical distances.
            if dx > dy then
                diff := dx - dy
            else
                diff := dy - dx;

            if diff > ROBOT_FIRE_TOLERANCE then Exit;

            if rcy > Player.cy then
            begin
                if rcx > Player.cx then
                    dir := dirUpLeft
                else
                    dir := dirUpRight;
            end
            else
            begin
                if rcx > Player.cx then
                    dir := dirDownLeft
                else
                    dir := dirDownRight;
            end;
        end;
    end;

    // Initialize Firing Animation
    robotFiringDir[robotNum]  := dir;
    robotState[robotNum]      := byte(psFiring);
    robotAnim[robotNum]       := byte(raStand);
    robotFrame[robotNum]      := 0;
    robotFrameCount[robotNum] := ROBOT_FIRE_DURATION;

    Result := true;
end;

{------------------------------------------------------------------------------
    robot_projectile_fire

    Count active bullets and process pending shots before selecting new
    shooters in robot index order. Each pending shot counts towards
    RobotMaxLasers, even when it must wait for a hardware slot.
------------------------------------------------------------------------------}
procedure robot_projectile_fire;
var
    i             : byte;    // Robot or projectile index
    reservedShots : byte;    // Active bullets and pending shots
begin

    if (RobotCount = 0) or (RobotMaxLasers = 0) then Exit;

    // Count Active Robot Projectiles
    reservedShots := 0;

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
        if projectileType[i] = byte(ptRobotBullet) then
            Inc(reservedShots);

    // Process Existing Firing Sequences
    for i := 0 to RobotCount - 1 do
    begin
        // Skip inactive, exploding and destroyed robots
        if not robotActive[i] then Continue;
        if robotState[i] >= byte(psExplodeStart) then Continue;

        if robotState[i] = byte(psFiring) then
        begin
            // Count this shot once whether it spawns now or stays pending.
            Inc(reservedShots);

            if robotFrameCount[i] > 0 then
                Dec(robotFrameCount[i]);

            // Animate robot eye while preparing to fire
            if robotFrameCount[i] > 0 then
            begin
                // Advance eye animation every second update
                if (robotFrameCount[i] and 1) = 0 then
                begin
                    Inc(robotFrame[i]);

                    if robotFrame[i] >= ROBOT_STAND_FRAMES then
                        robotFrame[i] := 0;
                end;

                Continue;
            end;

            // Keep the original aim and retry next update if Otto or other shots
            // occupy all available hardware slots.
            if not robot_projectile_spawn(i,
                TDirection(robotFiringDir[i])) then Continue;

            // Reset firing cooldown and return to standing
            robotShotTimer[i] := RobotLaserDelay;
            robotFiringDir[i] := dirNone;
            robotState[i]     := byte(psStanding);
            robotFrame[i]     := 0;
        end

        // Update cooldown for robots not currently firing
        else if robotShotTimer[i] > 0 then
            Dec(robotShotTimer[i]);
    end;

    // Start New Firing Sequences

    // Skip targeting when all available shots are reserved
    if reservedShots >= RobotMaxLasers then Exit;

    i := 0;

    repeat

        if (robotShotTimer[i] = 0) and robotActive[i] and
           (robotState[i] < byte(psFiring)) then
        begin

            if robot_begin_firing(i) then
            begin
                Inc(reservedShots);

                if reservedShots >= RobotMaxLasers then Exit;
            end;
        end;

        Inc(i);

    until i = RobotCount;
end;

// ============================================================================
// SECTION 3 - MOVEMENT AND COLLISIONS
// ============================================================================

{------------------------------------------------------------------------------
    robot_projectile_move

    Advance only robot bullets. When a shot leaves the playfield, erase
    its last visible image before releasing the slot.
------------------------------------------------------------------------------}
procedure robot_projectile_move;
var
    i: byte;
begin

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        if projectileType[i] = byte(ptRobotBullet) then
        begin
            // Speed 2 selects the fast movement profile.
            if not projectile_advance(i, RobotLaserSpeed = 2) then
            begin
                robot_projectile_erase(i);   // Erase the last visible position
                projectile_reset(i);         // Release the slot for reuse
            end;
        end;
    end;
end;

{------------------------------------------------------------------------------
    robot_projectile_check_collisions

    Check the player first, then the playfield. A hit consumes the shot
    even when the player is invincible. Only a hit on PF0 alone is eligible
    for a robot kill. The main loop clears the collision latches.
------------------------------------------------------------------------------}
procedure robot_projectile_check_collisions;
const
    // GTIA lists missiles before players. Map slots 0-4 to P1-P3 and M0-M1.
    GTIA_INDEX : array[0..4] of byte = (5, 6, 7, 0, 1);

var
    i   : byte;     // Projectile pool index
    idx : byte;     // GTIA collision register index
    pf  : byte;     // Playfield collision bits

    // GTIA hardware collision registers
    hitPF : array[0..7] of byte absolute $D000;
    hitPL : array[0..7] of byte absolute $D008;

begin

    for i := ROBOT_BULLET_FIRST to ROBOT_BULLET_LAST do
    begin
        // Skip inactive slots and slots occupied by Otto
        if projectileType[i] <> byte(ptRobotBullet) then Continue;

        idx := GTIA_INDEX[i];

        // Player Collision
        if (hitPL[idx] and P0_MASK) <> 0 then
        begin
            // Damage player only when vulnerable
            if (not Player.invincible) and
               (Player.state < byte(psExplodeStart)) then
                Player.state := byte(psExplodeStart);
        end

        // Playfield Collision
        else
        begin

            pf := hitPF[idx] and
                  (PF0_MASK or PF1_MASK or PF2_MASK or PF3_MASK);

            if pf = 0 then Continue;

            // A maze hit takes priority if several playfield bits are set.
            // Convert PMG coordinates to maze pixels for the robot bounds test.
            if pf = PF0_MASK then
                robot_destroy(projectileX[i] - PMG_X_ORIGIN,
                              projectileY[i] - PMG_Y_ORIGIN,
                              MISSILE_WIDTH, MISSILE_HEIGHT);
        end;

        // Remove Projectile
        robot_projectile_erase(i);    // Remove graphics from PMG memory
        projectile_reset(i);         // Release projectile slot
    end;
end;

end.
