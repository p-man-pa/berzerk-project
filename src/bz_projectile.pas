unit bz_projectile;

interface

uses
    bz_globals;

var
    {$i missile_sprites.inc} 

procedure projectile_init;
procedure projectile_reset(i: byte);
procedure projectile_reset_all;
function projectile_advance(i: byte; fast: boolean): boolean;

implementation

{------------------------------------------------------------------------------
    projectile_init

    Allocates and initializes the projectile pool.

    Slots 0-4 are reserved for robot bullets.
    Slots 5-6 are reserved for player bullets.
------------------------------------------------------------------------------}
procedure projectile_init;
var
    i : byte;
begin
    //for i := 0 to (PROJECTILE_MAX - 1) do               // Initialize every projectile slot
    //    Projectiles[i] := GetMem(sizeof(TProjectile));  // Allocate projectile record            
    Projectiles[0] := @Projectile0;
    Projectiles[1] := @Projectile1;
    Projectiles[2] := @Projectile2;
    Projectiles[3] := @Projectile3;
    Projectiles[4] := @Projectile4;
    Projectiles[5] := @Projectile5;
    Projectiles[6] := @Projectile6;
    projectile_reset_all();
end;

{------------------------------------------------------------------------------
    projectile_reset

    Returns one projectile slot to its inactive state.
------------------------------------------------------------------------------}
procedure projectile_reset(i: byte);
begin
    Projectiles[i]^.projectileType := ptNone;   // Remove projectile type
    Projectiles[i]^.x              := 0;        // Clear horizontal position
    Projectiles[i]^.y              := 0;        // Clear vertical position
    Projectiles[i]^.oldY           := 255;      // Clear old vertical position
    Projectiles[i]^.direction      := dirNone;  // Clear direction
    Projectiles[i]^.owner          := 0;        // Clear owner
    Projectiles[i]^.moveCount      := 0;        // Clear movement accumulator
end;

{------------------------------------------------------------------------------
    projectile_reset_all

    Resets all projectile slots.
------------------------------------------------------------------------------}
procedure projectile_reset_all;
var
    i: byte;
begin
    for i := 0 to PROJECTILE_MAX - 1 do
        projectile_reset(i);
end;

{------------------------------------------------------------------------------
    projectile_move_steps

    Calculates the number of whole pixels a projectile should
    move during the current game update.

    Movement is accumulated in quarter-pixel units.
    Fractional movement is retained for the next update.
------------------------------------------------------------------------------}
function projectile_move_steps(i, speed: byte): byte;
var
    count : byte;
begin
    // Accumulate fractional movement
    count := Projectiles[i]^.moveCount + speed;

    // Calculate whole pixel movement
    Result := count shr LASER_MOVE_SHIFT;

    // Retain fractional remainder
    Projectiles[i]^.moveCount := count and LASER_MOVE_MASK;
end;


// Return false on leaving the playfield so the caller can erase its sprite.
function projectile_advance(i: byte; fast: boolean): boolean;
var
    direction, speed, steps, s: byte;
    newX, newY: smallint;
begin
    direction := Projectiles[i]^.direction;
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
    newX := Projectiles[i]^.x;
    newY := Projectiles[i]^.y;
    for s := 1 to steps do
    begin
        newX := newX + DIR_X[direction];
        newY := newY + DIR_Y[direction];
    end;

    // Straight paths cannot re-enter the playfield during a single update.
    Result := false;
    if (newX < PLAYFIELD_LEFT) or (newX > PLAYFIELD_RIGHT) or
       (newY < PLAYFIELD_TOP) or (newY > PLAYFIELD_BOTTOM) then Exit;

    Projectiles[i]^.x := byte(newX);
    Projectiles[i]^.y := byte(newY);
    Result := true;
end;

end.