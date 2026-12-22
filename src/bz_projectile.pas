{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_projectile.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Shared slot management and movement for player and robot shots.

    Responsibilities:
        - Release individual projectile slots or reset the pool for a round.
        - Convert fractional speeds into whole movement steps.
        - Update coordinates only when the shot stays inside the playfield.

    Dependencies:
        bz_globals supplies projectile state, direction tables and constants.
        missile_sprites.inc defines the shared projectile graphics.

    Notes:
        bz_player_projectile and bz_robot_projectile handle firing, drawing
        and collisions. Each caller erases and releases an out-of-bounds shot.
==============================================================================}

unit bz_projectile;

interface

uses
    bz_globals;

var
    {$i missile_sprites.inc}

// ============================================================================
// PUBLIC PROJECTILE API
// ============================================================================
procedure projectile_reset(i: byte);
procedure projectile_reset_all;
function projectile_advance(i: byte; fast: boolean): boolean;

implementation

// ============================================================================
// PROJECTILE FRACTIONAL MOVEMENT
// ============================================================================

const
    // The accumulator stores quarter pixels. Shift by two for whole pixels
    // and retain the low two bits for the next update.

    LASER_MOVE_SHIFT = 2;
    LASER_MOVE_MASK  = 3;

    // Keep whole steps within the wall thickness (2 pixels X, 3 scanlines Y).
    // Horizontal laser movement
    LASER_SPEED_SLOW_X = 4;     // 1.00 pixels per update
    LASER_SPEED_FAST_X = 8;     // 2.00 pixels per update

    // Vertical laser movement
    LASER_SPEED_SLOW_Y = 5;     // 1.25 pixels per update
    LASER_SPEED_FAST_Y = 10;    // 2.50 pixels per update

    // Equal X and Y steps follow the robot's diagonal alignment test.
    LASER_SPEED_SLOW_DIAG = 3;  // 0.75 pixels per axis per update
    LASER_SPEED_FAST_DIAG = 6;  // 1.50 pixels per axis per update

// ============================================================================
// SECTION 1 - PROJECTILE SLOTS
// ============================================================================

{------------------------------------------------------------------------------
    projectile_reset

    Mark slot i as available without erasing its sprite or clearing the
    remaining fields. Firing initializes them before the next use.
------------------------------------------------------------------------------}
procedure projectile_reset(i: byte);
begin
    projectileType[i] := byte(ptNone);
end;

{------------------------------------------------------------------------------
    projectile_reset_all

    Release both player and robot slots at the start of a round.
------------------------------------------------------------------------------}
procedure projectile_reset_all;
var
    i: byte;
begin
    for i := 0 to PROJECTILE_MAX - 1 do
        projectile_reset(i);
end;

// ============================================================================
// SECTION 2 - PROJECTILE MOVEMENT
// ============================================================================

{------------------------------------------------------------------------------
    projectile_move_steps

    Accumulate speed in quarter-pixel units. Return the number of whole
    steps due this update and carry the remainder into the next one.
------------------------------------------------------------------------------}
function projectile_move_steps(i, speed: byte): byte;
var
    count: byte;
begin
    count := projectileMoveCount[i] + speed;

    // The upper bits give whole steps. The low two bits retain the fraction.
    Result := count shr LASER_MOVE_SHIFT;
    projectileMoveCount[i] := count and LASER_MOVE_MASK;
end;

{------------------------------------------------------------------------------
    projectile_advance

    Advance shot i using the speed for its direction. Player shots always
    use the fast setting. Robot shots use the speed selected for the round.

    Return true for an in-bounds position, even if no whole step was due.
    Return false on exit and leave X and Y intact for the caller's erase.
------------------------------------------------------------------------------}
function projectile_advance(i: byte; fast: boolean): boolean;
var
    direction, speed, steps: byte;
    newX, newY: byte;
begin
    direction := projectileDirection[i];

    // Horizontal, vertical and diagonal shots have separate speed settings.
    case direction of
        byte(dirLeft), byte(dirRight):
            if fast then speed := LASER_SPEED_FAST_X
            else speed := LASER_SPEED_SLOW_X;

        byte(dirUp), byte(dirDown):
            if fast then speed := LASER_SPEED_FAST_Y
            else speed := LASER_SPEED_SLOW_Y;

    else
        if fast then speed := LASER_SPEED_FAST_DIAG
        else speed := LASER_SPEED_SLOW_DIAG;
    end;

    steps := projectile_move_steps(i, speed);
    newX := projectileX[i];
    newY := projectileY[i];

    // Each diagonal step changes both coordinates by one pixel.
    while steps > 0 do
    begin
        newX := newX + DIR_X[direction];
        newY := newY + DIR_Y[direction];
        Dec(steps);
    end;

    // Test the final position before writing either coordinate.
    Result := false;
    if (newX < PLAYFIELD_LEFT) or (newX > PLAYFIELD_RIGHT) or
       (newY < PLAYFIELD_TOP) or (newY > PLAYFIELD_BOTTOM) then Exit;

    projectileX[i] := newX;
    projectileY[i] := newY;

    Result := true;
end;

end.
