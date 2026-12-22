{==============================================================================
    BERZERK - Atari 8-bit

    File        : berzerk.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Main program for the title screen, gameplay and round transitions.

    Responsibilities:
        - Initialize the hardware and restore it after the title screen.
        - Start each round and coordinate player, robot and Otto updates.
        - Synchronize robot drawing with the display list interrupt.
        - Resolve collisions, maze exits, bonuses and remaining lives.

    Dependencies:
        The uses list below identifies the Atari libraries and game units.

    Notes:
        The outer loop starts a new game, the middle loop starts each round
        and the inner loop runs until the player dies or leaves the maze.
==============================================================================}

program Berzerk;

// Use RAM under the OS ROM and supply a custom character set.
{$DEFINE ROMOFF}
{$DEFINE NOROMFONT}
{$R speech.rc}

{$librarypath 'C:\Users\pmani\OneDrive\Archive\GameDev\Atari-Dev\mp.1.7.8\blibs\'}

uses
    atari,
    b_pmg,
    b_system,
    bz_audio,
    bz_charset,
    bz_display,
    bz_globals,
    bz_maze,
    bz_otto,
    bz_player,
    bz_player_projectile,
    bz_pmg,
    bz_projectile,
    bz_robot,
    bz_robot_projectile,
    bz_robot_render,
    bz_scoring,
    bz_high_scores,
    bz_title;

// ============================================================================
// SECTION 1 - GAME AND ROUND SETUP
// ============================================================================

{------------------------------------------------------------------------------
    game_init

    Set up the display, sound, player/missile graphics and HUD font.
    Run once at startup and again after the title screen changes the
    hardware settings.
------------------------------------------------------------------------------}
procedure game_init;
begin
    init_display();
    init_audio();
    init_pmg();
    init_charset();
end;

{------------------------------------------------------------------------------
    game_start_round

    Prepare a fresh maze, reset projectiles and show the player's starting
    position. Enter the playing state once all actors are ready.
------------------------------------------------------------------------------}
procedure game_start_round;
begin
    GenerateMaze();
    player_init_round();
    projectile_reset_all();
    hud_update();

    // Show the player before the robots appear.
    player_draw();
    player_blink();

    // Otto's spawn delay depends on the robot count set by robot_spawn.
    robot_spawn();
    otto_init();

    GameState := GAME_STATE_PLAYING;
end;

// ============================================================================
// SECTION 2 - FRAME UPDATE AND DRAWING
// ============================================================================

{------------------------------------------------------------------------------
    game_update

    Advance the game by one update. Build the robot render queues before
    game_draw waits for the display interrupt.
------------------------------------------------------------------------------}
procedure game_update;
begin
{$IFDEF DEBUG}
    // The display interrupt samples this counter to measure update rate.
    Inc(DebugUpdateCount);
{$ENDIF}

    // Update the cooldown before checking whether the player can fire.
    if PlayerBulletCooldown > 0 then dec(PlayerBulletCooldown);
    player_read_input();
    player_move();
    player_projectile_fire();
    player_projectile_move();
    player_animate();

    // The opening delay holds robot movement and firing, but not animation.
    if RobotStartDelay > 0 then
        Dec(RobotStartDelay)
    else
    begin
        robot_move();
        robot_projectile_fire();
        robot_projectile_move();
    end;

    robot_animate();
    otto_move();

    robot_pre_render();
end;

{------------------------------------------------------------------------------
    game_draw

    Update player/missile graphics, then apply the queued robot XOR
    operations to the playfield during the rendering window.
------------------------------------------------------------------------------}
procedure game_draw;
begin
    player_draw();
    player_projectile_draw();
    robot_projectile_draw();
    otto_draw();

    // Discard any earlier signal. The next display list interrupt in
    // bz_display sets RobotRenderReady when drawing can begin.
    RobotRenderReady := 0;
    while RobotRenderReady = 0 do begin end;
    robot_render();
end;

// ============================================================================
// SECTION 3 - MAIN PROGRAM
// ============================================================================

begin
    game_init();

    // Clear the session table only once, never during a display reset.
    high_scores_init;
    repeat
        title_show();
        title_cycle_colors();

        // Restore gameplay hardware before resetting the player's statistics.
        game_init();
        player_init();

        // Start a fresh round after each maze exit or lost life.
        repeat
            game_start_round();

            // Run one update and draw pass before checking collisions.
            repeat
                game_update();
                game_draw();
                audio_update();

                // Keep the hardware collision latches intact until every
                // collision handler has had a chance to read them.
                player_projectile_check_collisions();
                player_check_collisions();
                robot_check_collisions();
                robot_projectile_check_collisions();
                otto_check_collisions();
                PMG_hitclr := 0;

                // A maze exit takes priority over death on the same update.
                if player_exited_maze() then
                    GameState := GAME_STATE_WIN;

            until (GameState <> GAME_STATE_PLAYING);

            // Keep earned life notifications queued across the bonus tones.
            PMG_Clear();
            audio_end_round();

            // Escaping earns the maze bonus. Death costs one life.
            if GameState = GAME_STATE_WIN then
                player_award_bonus()
            else
                Dec(Player.lives);

        until (Player.lives = 0);

        high_scores_show(true);

    until (false);

end.
