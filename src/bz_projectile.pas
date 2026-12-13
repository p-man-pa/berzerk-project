unit bz_projectile;

interface

uses
    bz_globals;

var
    {$i missile_sprites.inc} 

procedure projectile_init;
procedure projectile_reset(i: byte);
procedure projectile_reset_all;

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
    Projectiles[i]^.moveTimer      := 0;        // Clear movement timer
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

end.