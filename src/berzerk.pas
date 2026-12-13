program Berzerk;

// Enable extra 8K of ROM space for the game
{$DEFINE ROMOFF}
{$DEFINE NOROMFONT}

{$librarypath '../'}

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
    bz_title;

// --------------------------------------------------
// Initialize Game
// --------------------------------------------------
procedure game_init;
begin
    init_display();     // Initialize display and graphics
    init_audio();       // Initialize sound
    init_pmg();         // Initialize player/missile graphics
    init_charset();     // Load custom HUD character set
end;

// --------------------------------------------------
// Show Title Screen
// --------------------------------------------------
procedure game_show_title_screen;
begin
    title_show();
    title_cycle_colors();
    game_init();
    GameState := GAME_STATE_START;
end;

// --------------------------------------------------
// Start the game
// --------------------------------------------------
procedure game_start;
begin
    player_init();
    projectile_init();
    GameState := GAME_STATE_START_ROUND;
end;

// --------------------------------------------------
// Start a new round
// --------------------------------------------------
procedure game_start_round;
begin
    GenerateMaze();
    //debug_draw_room_bounds();
    player_init_round();
    projectile_reset_all();
    hud_update(@Player.score, @Player.lives, @Player.level, @Player.bonus);    
    player_draw();
    player_blink();
    robot_spawn();
    otto_init(); // must be called after robot_spawn() to set Otto's spawn timer based on the number of robots
    GameState := GAME_STATE_PLAYING;
end;

// --------------------------------------------------
// Update Game
// --------------------------------------------------
procedure game_update;
begin
    if PlayerBulletCooldown > 0 then dec(PlayerBulletCooldown);
    player_read_input();
    player_move();                  
    player_projectile_fire();
    player_projectile_move();
    player_animate();

    // Freeze robots at the beginning of the round
    if RobotStartDelay > 0 then
    begin
        Dec(RobotStartDelay);
        RobotMovedIndex := $FF;
    end
    else
    begin
        // Update robot movement
        robot_update_shot_timers();
        robot_move();                          // move one robot

        // Allow one robot to attempt firing
        if RobotCount > 0 then
        begin
            robot_projectile_fire(RobotFireIndex);

            Inc(RobotFireIndex);

            if RobotFireIndex >= RobotCount then
                RobotFireIndex := 0;
        end;

        robot_projectile_move();         
    end;
    robot_animate();

    // Update Otto's spawn countdown, movement, and bouncing as needed
    otto_move();

    // Calculate all robot screen/sprite pointers and build the full-render and eye-render queues.
    robot_pre_render();
end;

// --------------------------------------------------
// Draw Game
// --------------------------------------------------
procedure game_draw;
begin
    player_draw();                              // Draw player sprite
    player_projectile_draw();                   // Draw player projectile sprite
    robot_projectile_draw();                    // Draw robot projectile sprites
    otto_draw();                                // Draw Otto sprite

    RobotRenderReady := 0;                      // Clear synchronization signal for robot rendering
    while RobotRenderReady = 0 do begin end;    // Wait for the DLI synchronization signal
    RobotRenderReady := 0;                      // Clear synchronization signal
    
    robot_render();                            // Render all robots to screen memory                 
end;


/////////////////////////////////////////////////////////////////
///////////////////// MAIN PROGRAM //////////////////////////////
/////////////////////////////////////////////////////////////////

begin

    game_init();

    repeat 
        GameState   := GAME_STATE_TITLE;

        // main game loop
        repeat

            // Update and draw game based on current state
            case GameState of

                GAME_STATE_TITLE:
                begin
                    game_show_title_screen();
                end;

                GAME_STATE_START:
                begin
                    game_start();                    
                end;

                GAME_STATE_START_ROUND:
                begin
                    game_start_round();
                end;

                GAME_STATE_DEAD:
                begin
                    PMG_Clear();
                    audio_stop_sound();
                    GameState := GAME_STATE_OVER;
                    Dec(Player.lives);
                    if Player.lives > 0 then GameState := GAME_STATE_START_ROUND;
                end;

                GAME_STATE_WIN:
                begin
                    PMG_Clear();
                    audio_stop_sound();
                    player_add_score(Player.bonus);
                    GameState := GAME_STATE_START_ROUND;                
                end;

                GAME_STATE_OVER:
                begin
                end;

                GAME_STATE_PLAYING:
                begin
                    game_update();
                    game_draw();
                    audio_update(); 

                    { -------------------------------------------------- }
                    { COLLISIONS                                         }
                    { -------------------------------------------------- }

                    player_projectile_check_collisions();            
                    player_check_collisions();
                    robot_check_collisions();
                    robot_projectile_check_collisions();       
                    PMG_hitclr := 0;    // Clear hardware collision registers

                    { -------------------------------------------------- }
                    { CHECK FOR MAZE EXIT                                }
                    { -------------------------------------------------- }
                    
                    if player_exited_maze() then
                    begin
                        GameState := GAME_STATE_WIN;
                    end;

                end;

            end;

        until (GameState = GAME_STATE_OVER);
    
    until (false);

end.
