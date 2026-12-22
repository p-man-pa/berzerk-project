{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_player_projectile.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Manages player shots from firing through removal on impact or
        departure from the playfield.

    Responsibilities:
        - Allocate a shot when the firing cooldown permits.
        - Advance active shots using the shared projectile routines.
        - Draw and erase player missiles in player/missile graphics (PMG).
        - Check playfield collisions and pass potential hits to bz_robot.

    Dependencies:
        atari, b_pmg, bz_audio, bz_globals, bz_projectile, bz_robot

    Notes:
        Player slots 5 and 6 map to hardware missiles M2 and M3. All four
        missiles share one byte per scanline. Each write must preserve
        the bits belonging to the other missiles.
==============================================================================}

unit bz_player_projectile;

interface

// ============================================================================
// PUBLIC PLAYER PROJECTILE API
// ============================================================================
procedure player_projectile_fire;
procedure player_projectile_move;
procedure player_projectile_draw;
procedure player_projectile_erase(projectileNum: byte);
procedure player_projectile_check_collisions;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_projectile,
    bz_robot,
    bz_robot_projectile;

const
    // Horizontal spawn offset relative to Player.x for each firing direction
    PLAYER_BULLET_SPAWN_X: array[0..8] of shortint = (
        6,      // dirUp
        5,      // dirDown
        6,      // dirRight
       -2,      // dirLeft
        7,      // dirUpRight
        7,      // dirDownRight
       -1,      // dirUpLeft
       -1,      // dirDownLeft
        0       // dirNone
    );

    // Vertical spawn offset relative to Player.y for each firing direction
    PLAYER_BULLET_SPAWN_Y: array[0..8] of shortint = (
        2,      // dirUp
        6,      // dirDown
        3,      // dirRight
        3,      // dirLeft
       -1,      // dirUpRight
        6,      // dirDownRight
       -1,      // dirUpLeft
        6,      // dirDownLeft
        0       // dirNone
    );

// ============================================================================
// SECTION 1 - FIRING AND MOVEMENT
// ============================================================================

{------------------------------------------------------------------------------
    player_projectile_fire

    Fire at most one shot per update. Start the cooldown and play the
    laser sound only after securing a free player slot.
------------------------------------------------------------------------------}
procedure player_projectile_fire;
var
    i: byte;
begin
    if (Player.state <> psFiring) or (PlayerBulletCooldown > 0) then Exit;

    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        if projectileType[i] = byte(ptNone) then
        begin
            // Direction determines both the muzzle offset and the missile graphic.
            projectileType[i]      := byte(ptPlayerBullet);
            projectileDirection[i] := byte(Player.dir);
            projectileX[i]         := Player.x + PLAYER_BULLET_SPAWN_X[Player.dir];
            projectileY[i]         := Player.y + PLAYER_BULLET_SPAWN_Y[Player.dir];

            // A Y value of 255 means there is no previous image to erase.
            projectileOldY[i]      := 255;
            projectileMoveCount[i] := 0;

            PlayerBulletCooldown := PLAYER_BULLET_COOLDOWN;
            audio_play_sound(SND_PLAYER_LASER);

            Break;
        end;
    end;
end;

{------------------------------------------------------------------------------
    player_projectile_move

    Advance each player shot at the fast speed. If it leaves the playfield,
    erase the last visible image before releasing the slot.
------------------------------------------------------------------------------}
procedure player_projectile_move;
var
    i: byte;
begin
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        if projectileType[i] <> byte(ptPlayerBullet) then Continue;

        if not projectile_advance(i, true) then
        begin
            player_projectile_erase(i);
            projectile_reset(i);
        end;
    end;
end;

// ============================================================================
// SECTION 2 - MISSILE DRAWING AND ERASURE
// ============================================================================

{------------------------------------------------------------------------------
    player_projectile_draw

    Redraw the four scanlines on the first draw or a change in Y.
    Horizontal movement only requires a hardware position update.
------------------------------------------------------------------------------}
procedure player_projectile_draw;
var
    i             : byte;      // Projectile pool index
    missile       : byte;      // Hardware missile index (M2 or M3)
    shift         : byte;      // Missile graphics bit offset
    mask          : byte;      // Mask to preserve other missiles
    bulletGraphic : byte;      // Shifted missile graphics data
    p, f          : ^byte;     // PMG memory and sprite data pointers
begin
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        if projectileType[i] <> byte(ptPlayerBullet) then Continue;

        // Convert the projectile pool index to a hardware missile number.
        missile := PLAYER_BULLET_FIRST_MISSILE + (i - PLAYER_BULLET_FIRST);

        if projectileY[i] <> projectileOldY[i] then
        begin
            player_projectile_erase(i);

            // Clear this missile's two bits and align its replacement pixels.
            mask  := MISSILE_MASKS[missile];
            shift := MISSILE_SHIFT[missile];

            p := pointer(PMG_BASE + PMG_OFFSET_MX + projectileY[i]);
            f := Missiles[projectileDirection[i]];

            // Keep the four writes unrolled to avoid loop overhead per shot.
            bulletGraphic := f[0] shl shift;
            p[0] := (p[0] and mask) or bulletGraphic;

            bulletGraphic := f[1] shl shift;
            p[1] := (p[1] and mask) or bulletGraphic;

            bulletGraphic := f[2] shl shift;
            p[2] := (p[2] and mask) or bulletGraphic;

            bulletGraphic := f[3] shl shift;
            p[3] := (p[3] and mask) or bulletGraphic;

            // Remember the scanlines to erase after the next vertical move.
            projectileOldY[i] := projectileY[i];
        end;

        // Update X even when the scanline data did not change.
        PMG_hposm[missile] := projectileX[i];
    end;
end;

{------------------------------------------------------------------------------
    player_projectile_erase

    Clear only the selected missile's bits at the last drawn Y.
    Leave the slot active so the caller can redraw or release it.
------------------------------------------------------------------------------}
procedure player_projectile_erase(projectileNum: byte);
var
    missile : byte;     // Hardware missile index (M2 or M3)
    mask    : byte;     // Mask to preserve other missiles
    p       : ^byte;    // PMG memory pointer
begin
    if (projectileNum < PLAYER_BULLET_FIRST) or
       (projectileNum > PLAYER_BULLET_LAST) then Exit;

    // A new shot may leave the playfield before its first draw.
    if projectileOldY[projectileNum] = 255 then Exit;

    missile := PLAYER_BULLET_FIRST_MISSILE + (projectileNum - PLAYER_BULLET_FIRST);
    mask := MISSILE_MASKS[missile];
    p := pointer(PMG_BASE + PMG_OFFSET_MX + projectileOldY[projectileNum]);

    // Match the four unrolled scanlines in player_projectile_draw.
    p[0] := p[0] and mask;
    p[1] := p[1] and mask;
    p[2] := p[2] and mask;
    p[3] := p[3] and mask;
end;

// ============================================================================
// SECTION 3 - COLLISION DETECTION
// ============================================================================

{------------------------------------------------------------------------------
    player_projectile_check_collisions

    Remove a shot on any playfield hit. A PF0 hit also triggers a robot
    bounds check. The main loop clears the GTIA collision latches after
    all collision handlers have read them.
------------------------------------------------------------------------------}
procedure player_projectile_check_collisions;
var
    i              : byte;      // Projectile pool index
    collisionValue : byte;      // GTIA playfield collision bits
    // GTIA missile-to-playfield collision registers M0PF through M3PF.
    missilePF      : array[0..3] of byte absolute $D000;
begin
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        if projectileType[i] <> byte(ptPlayerBullet) then Continue;

        collisionValue := missilePF[PLAYER_BULLET_FIRST_MISSILE +
                                    (i - PLAYER_BULLET_FIRST)];
        if collisionValue = 0 then Continue;

        player_projectile_erase(i);

        // Robots use PF0. Convert PMG coordinates to the maze's pixel origin.
        if (collisionValue and PF0_MASK) <> 0 then
            robot_destroy(projectileX[i] - PMG_X_ORIGIN,
                          projectileY[i] - PMG_Y_ORIGIN,
                          MISSILE_WIDTH, MISSILE_HEIGHT);

        projectile_reset(i);
    end;
end;

end.
