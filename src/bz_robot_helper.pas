unit bz_robot_helper;

uses
    bz_globals;

implementation

{------------------------------------------------------------------------------
    robot_projectile_get_spawn

    Calculates the PMG coordinates corresponding to the center of a robot.

    Robot coordinates are screen-relative.
    Projectile coordinates are hardware PMG positions.
------------------------------------------------------------------------------}
procedure robot_projectile_get_spawn(robotIndex : byte; var x, y   : byte);
begin
    x := robotCX[robotIndex] + PLAYER_PMG_X_OFF;
    y := robotCY[robotIndex] + PLAYER_PMG_Y_OFF;
end;