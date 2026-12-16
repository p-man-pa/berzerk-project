unit bz_robot;

interface

// ============================================================
// PUBLIC ROBOT API
// ============================================================

procedure robot_animate;
procedure robot_check_collisions;
procedure robot_destroy(x, y, width, height : byte);
procedure robot_init;
procedure robot_move;
procedure robot_spawn;
procedure robot_pre_render();

function robot_hits_wall(i : byte): boolean;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_display,
    bz_globals,
    bz_maze,
    bz_scoring;

var
    {$i robot_sprites.inc} 

// ============================================================================
//
//  SECTION 1 - MAIN ROBOT FUNCTIONS
//
// ============================================================================
// High-level robot operations called by the game.
//
// robot_animate
// robot_check_collisions
// robot_destroy
// robot_init
// robot_move
// robot_spawn
//
// ============================================================================

{------------------------------------------------------------------------------
    robot_animate
  
    Advances the standing animation for active robots. Walking animations are
    advanced separately when robot movement occurs.
------------------------------------------------------------------------------}
procedure robot_animate;
var
    i, fCount : byte;
begin
    for i := 0 to (robotCount - 1) do
    begin
        if not robotActive[i] then
            continue;

        case robotState[i] of
            
            { ---------------------------------------------------------- }
            { STANDING ROBOT                                             }
            { ---------------------------------------------------------- }
            byte(psStanding):
            begin
                if robotAnim[i] <> raStand then
                    continue;
                fCount := robotFrameCount[i] + 1;
                if fCount <> byte(ROBOT_ANIM_SPEED) then
                begin
                    robotFrameCount[i] := fCount;
                    continue;
                end;
                robotFrameCount[i] := 0;
                fCount := robotFrame[i] + 1;
                if fCount >= ROBOT_STAND_FRAMES then
                    fCount := 0;
                robotFrame[i] := fCount;
            end;
            
            { ---------------------------------------------------------- }
            { EXPLODING ROBOT                                            }
            { ---------------------------------------------------------- }
            byte(psExploding):
            begin
                fCount := robotFrameCount[i] + 1;
                if fCount < byte(ROBOT_ANIM_SPEED) then
                begin
                    robotFrameCount[i] := fCount;                    
                    continue;
                end;
                robotFrameCount[i] := 0;
                if robotFrame[i] < (ROBOT_EXPLOSION_FRAMES - 1) then
                    robotFrame[i] := robotFrame[i] + 1
                else
                begin
                    robotState[i] := byte(psDead);
                end;
            end;
        end;
    end;
end;

{------------------------------------------------------------------------------
    robot_check_collisions
  
    Performs critical spatial collision testing for all active robots. 
    Iterates through the robot array to detect overlaps or bounding box hits 
    against the human player, player missiles, environment walls, or Otto.
------------------------------------------------------------------------------}
procedure robot_check_collisions;
var
    i, j        : byte;
    ix1, ix2    : byte;
    iy1, iy2    : byte;
begin

    // No robot moved this update
    if RobotMovedIndex = $FF then
        Exit;

    // Get the robot that moved
    i := RobotMovedIndex;

    // Skip inactive robots
    if not robotActive[i] then
        Exit;

    // A robot may have started firing after moving this update.
    if (robotState[i] <> byte(psMoving)) and (robotState[i] <> byte(psFiring)) then
        Exit;

    // Cache moving robot bounds
    ix1 := robotX[i];
    ix2 := robotX2[i];
    iy1 := robotY[i];
    iy2 := robotY2[i];

    // DID THE ROBOT HIT THE WALL
    if robot_hits_wall(i) then
    begin
        robot_destroy(ix1, iy1, ROBOT_WIDTH, ROBOT_HEIGHT);
        audio_play_sound(SND_ROBOT_DIE);
        Exit;
    end;

    { DID THE ROBOT OVERLAP ANOTHER ROBOT }
    for j := 0 to (robotCount - 1) do
    begin

        { don't compare to self }
        if i = j then
            continue;

        { Ignore inactive }
        if not robotActive[j] then
            continue;

        { Ignore robots already exploding/dead }
        if (robotState[j] <> byte(psMoving)) and
           (robotState[j] <> byte(psStanding)) and
           (robotState[j] <> byte(psFiring)) then
            continue;

        if ix2 < robotX[j] then
            continue;

        if ix1 > robotX2[j] then
            continue;

        if iy2 < robotY[j] then
            continue;

        if iy1 > robotY2[j] then
            continue;

        // destroy both robots
        robot_destroy(ix1, iy1, ROBOT_WIDTH, ROBOT_HEIGHT);
        robot_destroy(robotX[j], robotY[j], ROBOT_WIDTH, ROBOT_HEIGHT);
        audio_play_sound(SND_ROBOT_DIE);
        Break; // Stop checking after the collision
    end;
end;

{------------------------------------------------------------------------------
    robot_destroy
  
    Initiates the destruction sequence for a specific active robot sprite.
    Transitions the robot's state to explosion and triggers the corresponding 
    audio effect.
    
    x, y - The location of the object that hit the robot
    width, height - Width and height of the object that hit the robot
------------------------------------------------------------------------------}
procedure robot_destroy(x, y, width, height : byte);
var
    r      : byte;
    x2, y2 : byte;
begin
    x2 := x + width;
    y2 := y + height;
    
    for r := 0 to (ROBOT_MAX - 1) do
    begin
        if not robotActive[r] then
            continue;

        if x2 < robotX[r] then 
            continue;

        if x > robotX2[r] then
            continue;

        if y2 < robotY[r] then
            continue;

        if y > robotY2[r] then
            continue;
            
        if (robotState[r] <> psExplodeStart) and
           (robotState[r] <> psExploding) and
           (robotState[r] <> psDead) then
        begin
            robotFrame[r]      := 0;
            robotFrameCount[r] := 0;
            robotFiringDir[r]  := dirNone;
            robotState[r]      := psExplodeStart;

            // Award points for destroying this robot
            Inc(robotKillCount);

            // Update robot speed based on how many are left
            RobotMoveDelay := (word(GAME_FPS) * (RobotCount - RobotKillCount)) shr 4;
            
            player_add_score(ROBOT_POINTS);        
            audio_play_sound(SND_ROBOT_DIE);
            break;
        end;
    end;
end;

{------------------------------------------------------------------------------
    robot_init
  
    Clears out the parallel array buffers and resets the global robot counter. 
    Must be called at the start of a new game and whenever a new room/level loads.
------------------------------------------------------------------------------}
procedure robot_init;
var
    i        : byte;
    tablePtr : PWord;
begin
    FillChar(robotActive,     SizeOf(robotActive),      0);
    FillChar(robotX,          SizeOf(robotX),           0);
    FillChar(robotY,          SizeOf(robotY),           0);
    FillChar(robotX2,         SizeOf(robotX2),          0);
    FillChar(robotY2,         SizeOf(robotY2),          0);
    FillChar(robotCX,         SizeOf(robotCX),          0);
    FillChar(robotCY,         SizeOf(robotCY),          0);
    FillChar(robotOldX,       SizeOf(robotOldX),        0);
    FillChar(robotOldY,       SizeOf(robotOldY),        0);
    FillChar(robotState,      SizeOf(robotState),       0); // byte(psStanding)
    FillChar(robotFrame,      SizeOf(robotFrame),       0);
    FillChar(robotOldFrame,   SizeOf(robotOldFrame),    0);
    FillChar(robotFrameCount, SizeOf(robotFrameCount),  0);
    FillChar(robotAnim,       SizeOf(robotAnim),        0); // byte(raStand)
    FillChar(robotOldAnim,    SizeOf(robotOldAnim),     0); // byte(raStand)
    FillChar(robotPlayerDir,  SizeOf(robotPlayerDir),   0);
    FillChar(robotMoveTimer,  SizeOf(robotMoveTimer),   0);
    
    if GameStartLevel > 1 then
    begin
        RobotType := GameStartLevel - 1;
        Player.level := GameStartLevel;    
    end
    else
    begin
        for i := 0 to (ROBOT_TYPE_COUNT - 1) do
        begin
            if Player.score >= word(RobotTypes[i, ROBOT_TYPE_THRESHOLD]) then
            begin            
                RobotType := i;
                Player.level := i + 1;
            end
            else
                break;            
        end;
    end;
    
    RobotCount          := ROBOT_MIN + Random(ROBOT_MAX - ROBOT_MIN + 1);
    RobotKillCount      := 0;
    RobotMoveDelay      := (word(GAME_FPS) * (RobotCount - RobotKillCount)) shr 4;
    RobotColor          := byte(RobotTypes[RobotType, ROBOT_TYPE_COLOR]);
    RobotMaxLasers      := byte(RobotTypes[RobotType, ROBOT_TYPE_MAX_LASERS]);
    RobotLaserSpeed     := byte(RobotTypes[RobotType, ROBOT_TYPE_LASER_SPEED]);
    RobotStartDelay     := byte(RobotTypes[RobotType, ROBOT_TYPE_START_DELAY]);
    RobotLaserDelay     := byte(RobotTypes[RobotType, ROBOT_TYPE_LASER_DELAY]);
    FillChar(robotShotTimer, SizeOf(robotShotTimer), RobotLaserDelay);
    FillChar(robotFiringDir, SizeOf(robotFiringDir), byte(dirNone));
    RobotUpdateIndex    := 0;
    RobotMovedIndex     := $FF;

    // update the players 1, 2, 3 for missiles
    PMG_pcolr_S[1]      := RobotColor;
    PMG_pcolr_S[2]      := RobotColor;
    PMG_pcolr_S[3]      := RobotColor;
    color0              := RobotColor;
end;

{------------------------------------------------------------------------------
    robot_spawn
  
    Randomly distributes a calculated pool of active robots across the game 
    board's 15 grid zones (rooms). Blacklists player spawn zones to prevent 
    instant deaths, and derives bounding dimensions from room margins.
------------------------------------------------------------------------------}
procedure robot_spawn();
var
    i, gridnumber, gx, gy : byte;
    x_range, y_range      : byte;
    robotGrid             : array[0..14] of byte;   
begin

    // Initialize all the robot data arrays
    robot_init();

    // Block out the rooms where the player can start
    FillChar(robotGrid, sizeof(RobotGrid), 0);
    robotGrid[Player.startRoom] := 2;

    // Spawn a random number of robots in different grids
    for i := 0 to (robotCount-1) do
    begin        
        
        // Pick an un-occupied room
        repeat
            gridnumber := Random(15);
        until robotGrid[gridnumber] = 0;

        // Mark room as taken
        robotGrid[gridnumber] := 1; 
        
        // Convert grid number into row and column
        gx := gridnumber mod MAZE_ROOM_SIZE_X;
        gy := gridnumber div MAZE_ROOM_SIZE_X;

        // Calculate the pixel origin of the room
        gx := gx * MAZE_ROOM_OFFSET_X;
        gy := gy * MAZE_ROOM_OFFSET_Y;

        // Calculate standard random boundary size
        x_range := MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH shl 1) - ROBOT_WIDTH + 1;
        y_range := MAZE_ROOM_OFFSET_Y - (MAZE_WALL_HEIGHT shl 1) - ROBOT_HEIGHT + 1;
       
        // Place the robot at a random location within the selected room
        robotX[i] := gx + MAZE_WALL_WIDTH + Random(x_range);
        robotY[i] := gy + MAZE_WALL_HEIGHT + Random(y_range);
        robotX2[i] := robotX[i] + ROBOT_WIDTH;
        robotY2[i] := robotY[i] + ROBOT_HEIGHT;
        robotCX[i] := robotX[i] + (ROBOT_WIDTH shr 1);
        robotCY[i] := robotY[i] + (ROBOT_HEIGHT shr 1) + 1;
        
        // Initialize the dynamic record properties  
        robotActive[i]     := true;
        robotState[i]      := psStanding;
        robotOldX[i]       := 255;
        robotOldY[i]       := 255;
        robotFrame[i]      := 0;
        robotOldFrame[i]   := 255;
        robotFrameCount[i] := 0;     
        robotAnim[i]       := raStand;
        robotOldAnim[i]    := raStand;   
    end;
end;

{------------------------------------------------------------------------------
    robot_move
  
    Processes intelligent AI pathfinding and wall evasion tracking for all 
    active robots relative to the player's coordinate space. Implements a 
    Berzerk-style grid cell avoidance mechanic when navigating separate rooms.
------------------------------------------------------------------------------}
procedure robot_move;
var
    i, scan             : byte;
    deltax, deltay      : byte;
    robot_room          : byte;
    stepX, stepY        : shortint;
    pcx, pcy            : byte;
    rx, ry, rcx, rcy    : byte;
    rr1, rr2, rr3, rr4  : byte;
    allowX, allowY      : boolean;
    startX, startY      : byte;
    nextFrame           : byte;
    leftCol, rightCol   : byte;
    topRow, bottomRow   : byte;
begin

    // Reset collision tracking for this update
    RobotMovedIndex := $FF;

    // No robots to update
    if robotCount = 0 then Exit;

    // Update each robot's movement timer once per frame
    for i := 0 to (robotCount - 1) do
    begin
        if robotMoveTimer[i] > 0 then Dec(robotMoveTimer[i]);
    end;

    // Player position only needs to be calculated once
    pcx  := Player.cx;
    pcy  := Player.cy;
    
    // Iterate through all active robots and calculate their next move
    for scan := 0 to (robotCount - 1) do
    begin
        
        // Select next robot
        i := RobotUpdateIndex;

        Inc(RobotUpdateIndex);
        if RobotUpdateIndex >= robotCount then
            RobotUpdateIndex := 0;

        // Skip inactive robots
        if not robotActive[i] then
            Continue;

        // Only standing or moving robots participate
        if (robotState[i] <> byte(psStanding)) and
           (robotState[i] <> byte(psMoving)) then
            Continue;

        // Skip robots whose movement timer hasn't expired
        if robotMoveTimer[i] > 0 then
            Continue;
    
        rx  := robotX[i];
        ry  := robotY[i];
        
        rcx := robotCX[i];
        rcy := robotCY[i];
        
        startX := rx;
        startY := ry;

        robot_room := maze_get_room_index_robot(rcx, rcy);

        stepX := 0;
        stepY := 0;

        allowX := true;
        allowY := true;

        { X distance and direction }
        if rcx < pcx then
        begin
            deltax := pcx - rcx;
            stepX := 1;
        end
        else if rcx > pcx then
        begin
            deltax := rcx - pcx;
            stepX := -1;
        end
        else
            deltax := 0;

        { Y distance and direction }
        if rcy < pcy then
        begin
            deltay := pcy - rcy;
            stepY := 1;
        end
        else if rcy > pcy then
        begin
            deltay := rcy - pcy;
            stepY := -1;
        end
        else
            deltay := 0;

        { ---------------------------------------------------------- }
        { DIRECTION TO PLAYER                                        }
        { ---------------------------------------------------------- }

        if stepY < 0 then
        begin
            if stepX < 0 then
                robotPlayerDir[i] := dirUpLeft
            else if stepX > 0 then
                robotPlayerDir[i] := dirUpRight
            else
                robotPlayerDir[i] := dirUp;
        end
        else if stepY > 0 then
        begin
            if stepX < 0 then
                robotPlayerDir[i] := dirDownLeft
            else if stepX > 0 then
                robotPlayerDir[i] := dirDownRight
            else
                robotPlayerDir[i] := dirDown;
        end
        else
        begin
            if stepX < 0 then
                robotPlayerDir[i] := dirLeft
            else if stepX > 0 then
                robotPlayerDir[i] := dirRight
            else
                robotPlayerDir[i] := dirNone;
        end;

        { ---------------------------------------------------------- }
        { WALL AVOIDANCE                                             }
        { ---------------------------------------------------------- }

        if robot_room <> Player.room then
        begin
            {
            // Calculate the two maze columns once
            leftCol  := byte(rx - ROBOT_COLLISION_MARGIN_X - MAZE_ROOM_START_X) div MAZE_ROOM_OFFSET_X;
            rightCol := byte(rx + ROBOT_WIDTH - 1 + ROBOT_COLLISION_MARGIN_X - MAZE_ROOM_START_X) div MAZE_ROOM_OFFSET_X;

            // Calculate the top maze row once
            if byte(ry - ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y) then
                topRow := 0
            else if byte(ry - ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y * 2) then
                topRow := 1
            else
                topRow := 2;

            // Calculate the bottom maze row once
            if byte(ry + ROBOT_HEIGHT - 1 + ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y) then
                bottomRow := 0
            else if byte(ry + ROBOT_HEIGHT - 1 + ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y * 2) then
                bottomRow := 1
            else
                bottomRow := 2;
            }

            // Calculate left column without byte underflow
            if rx < (MAZE_ROOM_START_X + ROBOT_COLLISION_MARGIN_X) then
                leftCol := 0
            else
                leftCol := (rx - ROBOT_COLLISION_MARGIN_X - MAZE_ROOM_START_X) div MAZE_ROOM_OFFSET_X;

            // Calculate right column using word arithmetic
            rightCol := (word(rx) + ROBOT_WIDTH - 1 +
                        ROBOT_COLLISION_MARGIN_X -
                        MAZE_ROOM_START_X) div MAZE_ROOM_OFFSET_X;

            // Keep both columns inside the maze
            if leftCol  >= MAZE_ROOM_SIZE_X then leftCol  := MAZE_ROOM_SIZE_X - 1;
            if rightCol >= MAZE_ROOM_SIZE_X then rightCol := MAZE_ROOM_SIZE_X - 1;

            // Calculate top row without byte underflow1
            if ry < ROBOT_COLLISION_MARGIN_Y then
                topRow := 0
            else if (ry - ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y) then
                topRow := 0
            else if (ry - ROBOT_COLLISION_MARGIN_Y) < (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y * 2) then
                topRow := 1
            else
                topRow := 2;

            // Calculate bottom row using the same inclusive edge in both checks
            if (word(ry) + ROBOT_HEIGHT - 1 + ROBOT_COLLISION_MARGIN_Y) <
            (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y) then
                bottomRow := 0
            else if (word(ry) + ROBOT_HEIGHT - 1 + ROBOT_COLLISION_MARGIN_Y) <
                    (MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y * 2) then
                bottomRow := 1
            else
                bottomRow := 2;
            
            // Fetch the four surrounding rooms directly 
            rr1 := MazeWalls[topRow,    leftCol];
            rr2 := MazeWalls[topRow,    rightCol];
            rr3 := MazeWalls[bottomRow, rightCol];
            rr4 := MazeWalls[bottomRow, leftCol];

            if (stepX > 0) and
               (((rr1 or rr4) and MAZE_WALL_RIGHT) <> 0) then
                allowX := false;

            if (stepX < 0) and
               (((rr2 or rr3) and MAZE_WALL_LEFT) <> 0) then
                allowX := false;

            if (stepY > 0) and
               (((rr1 or rr2) and MAZE_WALL_DOWN) <> 0) then
                allowY := false;

            if (stepY < 0) and
               (((rr3 or rr4) and MAZE_WALL_UP) <> 0) then
                allowY := false;
        end;

        { ---------------------------------------------------------- }
        { MOVE ROBOT                                                 }
        { ---------------------------------------------------------- }

        if deltay > deltax then
        begin
            if allowY and (stepY <> 0) then
            begin
                if stepY > 0 then
                    ry := ry + 1
                else
                    ry := ry - 1;
            end;

            if allowX and (stepX <> 0) then
            begin
                if stepX > 0 then
                    rx := rx + 1
                else
                    rx := rx - 1;
            end;
        end
        else
        begin
            if allowX and (stepX <> 0) then
            begin
                if stepX > 0 then
                    rx := rx + 1
                else
                    rx := rx - 1;
            end;

            if allowY and (stepY <> 0) then
            begin
                if stepY > 0 then
                    ry := ry + 1
                else
                    ry := ry - 1;
            end;
        end;

        { ---------------------------------------------------------- }
        { BOUNDARIES                                                  }
        { ---------------------------------------------------------- }
        {
        if rx < MIN_X then
            rx := MIN_X;

        if rx > MAX_X then
            rx := MAX_X;

        if ry < MIN_Y then
            ry := MIN_Y;

        if ry > MAX_Y then
            ry := MAX_Y;
        }

        { ---------------------------------------------------------- }
        { STORE POSITION                                              }
        { ---------------------------------------------------------- }

        robotX[i]  := rx;
        robotY[i]  := ry;
        robotX2[i] := rx + ROBOT_WIDTH;
        robotY2[i] := ry + ROBOT_HEIGHT;
        robotCX[i] := rx + (ROBOT_WIDTH shr 1);
        robotCY[i] := ry + (ROBOT_HEIGHT shr 1) + 1;
        
        // Reset this robot's movement timer
        robotMoveTimer[i] := RobotMoveDelay;
        
        // Track which robot moved last for collision detection
        if (rx <> startX) or (ry <> startY) then
            RobotMovedIndex := i;

        { ---------------------------------------------------------- }
        { ANIMATION                                                   }
        { ---------------------------------------------------------- }

        if rx > startX then
        begin
            robotState[i] := byte(psMoving);

            if robotAnim[i] <> raRight then
            begin
                robotAnim[i]       := raRight;
                robotFrame[i]      := 0;
                robotFrameCount[i] := 0;
            end
            else
            begin
                nextFrame := robotFrame[i] + 1;

                if nextFrame >= ROBOT_RIGHT_FRAMES then
                    nextFrame := 0;

                robotFrame[i] := nextFrame;
            end;
        end

        else if rx < startX then
        begin
            robotState[i] := byte(psMoving);

            if robotAnim[i] <> raLeft then
            begin
                robotAnim[i]       := raLeft;
                robotFrame[i]      := 0;
                robotFrameCount[i] := 0;
            end
            else
            begin
                nextFrame := robotFrame[i] + 1;

                if nextFrame >= ROBOT_LEFT_FRAMES then
                    nextFrame := 0;

                robotFrame[i] := nextFrame;
            end;
        end

        else if ry < startY then
        begin
            robotState[i] := byte(psMoving);

            if robotAnim[i] <> raUp then
            begin
                robotAnim[i]       := raUp;
                robotFrame[i]      := 0;
                robotFrameCount[i] := 0;
            end
            else
            begin
                nextFrame := robotFrame[i] + 1;

                if nextFrame >= ROBOT_UP_FRAMES then
                    nextFrame := 0;

                robotFrame[i] := nextFrame;
            end;
        end

        else if ry > startY then
        begin
            robotState[i] := byte(psMoving);

            if robotAnim[i] <> raDown then
            begin
                robotAnim[i]       := raDown;
                robotFrame[i]      := 0;
                robotFrameCount[i] := 0;
            end
            else
            begin
                nextFrame := robotFrame[i] + 1;

                if nextFrame >= ROBOT_DOWN_FRAMES then
                    nextFrame := 0;

                robotFrame[i] := nextFrame;
            end;
        end

        else
        begin
            robotState[i] := byte(psStanding);

            if robotAnim[i] <> raStand then
            begin
                // Robot just entered standing animation
                robotAnim[i]       := raStand;
                robotFrame[i]      := 0;
                robotFrameCount[i] := 0;
            end;
        end;

        { ---------------------------------------------------------- }
        { ROBOT FIRING                                               }
        { ---------------------------------------------------------- }

        //robot_projectile_fire(i);

        break; // only process one robot per frame for smoother movement

    end;

end;



// ============================================================================
// 
//  SECTION 2 - ROBOT HELPER FUNCTIONS
//
// ============================================================================
//
//  Internal calculations and support routines. These should NOT normally be 
//  called outside bz_robots.
//
// ============================================================================

function robot_hits_wall(i: byte): boolean;
var
    x1, x2       : byte;
    y1, y2       : byte;
    col1, col2   : byte;
    row1, row2   : byte;
begin

    result := false;

    { ---------------------------------------------------------- }
    { ROBOT BOUNDS - 2 ANTIC E BYTES = 8 PIXELS                 }
    { ---------------------------------------------------------- }

    x1 := robotX[i];
    x2 := x1 + ROBOT_WIDTH - 1;      // 8 pixels: X .. X+7

    y1 := robotY[i];
    y2 := y1 + ROBOT_HEIGHT - 1;     // 11 lines: Y .. Y+10


    { ---------------------------------------------------------- }
    { EXTERIOR WALLS                                             }
    { ---------------------------------------------------------- }

    if (x1 < MAZE_WALL_WIDTH) or
    (x2 >= MAZE_WIDTH - MAZE_WALL_WIDTH) or
    (y1 < MAZE_WALL_HEIGHT) or
    (y2 >= MAZE_HEIGHT - MAZE_WALL_HEIGHT) then
    begin
        Result := true;
        Exit;
    end;


    { ---------------------------------------------------------- }
    { ROWS OCCUPIED BY ROBOT                                     }
    { ---------------------------------------------------------- }

    if y1 < MAZE_HWALL_1_Y then
        row1 := 0
    else if y1 < MAZE_HWALL_2_Y then
        row1 := 1
    else
        row1 := 2;

    if y2 < MAZE_HWALL_1_Y then
        row2 := 0
    else if y2 < MAZE_HWALL_2_Y then
        row2 := 1
    else
        row2 := 2;


    { ---------------------------------------------------------- }
    { COLUMNS OCCUPIED BY ROBOT                                  }
    { ---------------------------------------------------------- }

    if x1 < MAZE_ROOM_OFFSET_X then
        col1 := 0
    else if x1 < MAZE_ROOM_OFFSET_X * 2 then
        col1 := 1
    else if x1 < MAZE_ROOM_OFFSET_X * 3 then
        col1 := 2
    else if x1 < MAZE_ROOM_OFFSET_X * 4 then
        col1 := 3
    else
        col1 := 4;

    if x2 < MAZE_ROOM_OFFSET_X then
        col2 := 0
    else if x2 < MAZE_ROOM_OFFSET_X * 2 then
        col2 := 1
    else if x2 < MAZE_ROOM_OFFSET_X * 3 then
        col2 := 2
    else if x2 < MAZE_ROOM_OFFSET_X * 4 then
        col2 := 3
    else
        col2 := 4;


    { ========================================================== }
    { VERTICAL WALLS                                             }
    { ========================================================== }

    { ---------------------------------------------------------- }
    { WALL 1: X = 31..32                                         }
    { ---------------------------------------------------------- }

    if (x2 >= MAZE_VWALL_1_X) and
       (x1 < MAZE_VWALL_1_X + MAZE_WALL_WIDTH) then
    begin
        if (((MazeWalls[row1, 0] or
              MazeWalls[row2, 0]) and MAZE_WALL_RIGHT) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;


    { ---------------------------------------------------------- }
    { WALL 2: X = 63..64                                         }
    { ---------------------------------------------------------- }

    if (x2 >= MAZE_VWALL_2_X) and
       (x1 < MAZE_VWALL_2_X + MAZE_WALL_WIDTH) then
    begin
        if (((MazeWalls[row1, 1] or
              MazeWalls[row2, 1]) and MAZE_WALL_RIGHT) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;


    { ---------------------------------------------------------- }
    { WALL 3: X = 95..96                                         }
    { ---------------------------------------------------------- }

    if (x2 >= MAZE_VWALL_3_X) and
       (x1 < MAZE_VWALL_3_X + MAZE_WALL_WIDTH) then
    begin
        if (((MazeWalls[row1, 2] or
              MazeWalls[row2, 2]) and MAZE_WALL_RIGHT) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;


    { ---------------------------------------------------------- }
    { WALL 4: X = 127..128                                       }
    { ---------------------------------------------------------- }

    if (x2 >= MAZE_VWALL_4_X) and
       (x1 < MAZE_VWALL_4_X + MAZE_WALL_WIDTH) then
    begin
        if (((MazeWalls[row1, 3] or
              MazeWalls[row2, 3]) and MAZE_WALL_RIGHT) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;


    { ========================================================== }
    { HORIZONTAL WALLS                                           }
    { ========================================================== }

    { ---------------------------------------------------------- }
    { WALL ROW 1: Y = 58..60                                     }
    { ---------------------------------------------------------- }

    if (y2 >= MAZE_HWALL_1_Y) and
       (y1 < MAZE_HWALL_1_Y + MAZE_WALL_HEIGHT) then
    begin
        if (((MazeWalls[0, col1] or
              MazeWalls[0, col2]) and MAZE_WALL_DOWN) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;


    { ---------------------------------------------------------- }
    { WALL ROW 2: Y = 116..118                                   }
    { ---------------------------------------------------------- }

    if (y2 >= MAZE_HWALL_2_Y) and
       (y1 < MAZE_HWALL_2_Y + MAZE_WALL_HEIGHT) then
    begin
        if (((MazeWalls[1, col1] or
              MazeWalls[1, col2]) and MAZE_WALL_DOWN) <> 0) then
        begin
            Result := true;
            Exit;
        end;
    end;

end;



// ============================================================================
// 
//  SECTION 3 - ROBOT PRE RENDERING
//
// ============================================================================
//
//  PERFORMANCE CRITICAL
//
//  Pre-render, render queues, sprite calculations and actual screen drawing.
//  Be very careful modifying this section. Cycle count matters.
//
//  robot_pre_render
//  robot_pre_render_explode
//  robot_pre_render_full
//  robot_pre_render_stand
//
// ============================================================================

{------------------------------------------------------------------------------
    robot_pre_render_explode

    Handles the transition from a normal robot to explosion frame 0 and
    subsequent explosion-frame changes.
------------------------------------------------------------------------------}
procedure robots_pre_render_explode(i : byte);
var
    x, y         : byte;
    frame, anim  : byte;
    shift        : byte;
    frameIndex   : byte;
    spriteOffset : word;
    screenPtr    : PByte;
    spritePtr    : PByte;
begin
    
    //-------------------------------------------------------------------------
    // START EXPLOSION - Erase the old normal robot and draw explosion frame 0
    //-------------------------------------------------------------------------
    if robotState[i] = byte(psExplodeStart) then
    begin
        
        // Erase the old robot sprite from the screen
        x            := robotOldX[i];
        y            := robotOldY[i];
        frame        := robotOldFrame[i];
        anim         := robotOldAnim[i];
        shift        := x and 3;
        screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2));
        frameIndex   := RobotAnimStart[anim] + frame;
        spriteOffset := (word(frameIndex) shl 5) + frameIndex;
        case shift of
            0: spritePtr := @RobotSpriteShift0[spriteOffset];
            1: spritePtr := @RobotSpriteShift1[spriteOffset];
            2: spritePtr := @RobotSpriteShift2[spriteOffset];
            3: spritePtr := @RobotSpriteShift3[spriteOffset];
        end;
        robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
        robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
        robotFullRenderExplosion[robotFullRenderCount] := false;
        inc(robotFullRenderCount);

        // Draw the first explosion frame
        x            := robotX[i] - ROBOT_EXPLODE_OFFSET_X;
        y            := robotY[i] - ROBOT_EXPLODE_OFFSET_Y;
        shift        := x and 3;
        screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2));
        spriteOffset := 0;
        case shift of
            0: spritePtr := @ExplosionSpriteShift0[spriteOffset];
            1: spritePtr := @ExplosionSpriteShift1[spriteOffset];
            2: spritePtr := @ExplosionSpriteShift2[spriteOffset];
            3: spritePtr := @ExplosionSpriteShift3[spriteOffset];
        end;
        robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
        robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
        robotFullRenderExplosion[robotFullRenderCount] := true;
        inc(robotFullRenderCount);

        // Reset the robot's animation state for the explosion sequence
        robotFrame[i]      := 0;
        robotFrameCount[i] := 0;
        robotOldX[i]       := robotX[i];
        robotOldY[i]       := robotY[i];
        robotOldFrame[i]   := 0;
        robotState[i]      := byte(psExploding);
        exit; // Explosion is now queued
    end;

    //-------------------------------------------------------------------------
    // END EXPLOSION - The final explosion frame is still visible. Queue it one 
    // last time so XOR rendering removes it, then deactivate the robot.
    //-------------------------------------------------------------------------
    if robotState[i] = byte(psDead) then
    begin
        x            := robotOldX[i] - ROBOT_EXPLODE_OFFSET_X;
        y            := robotOldY[i] - ROBOT_EXPLODE_OFFSET_Y;
        frame        := robotOldFrame[i];
        shift        := x and 3;
        screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2));
        spriteOffset := word(frame) * ROBOT_EXPLOSION_FRAME_SIZE;
        case shift of
            0: spritePtr := @ExplosionSpriteShift0[spriteOffset];
            1: spritePtr := @ExplosionSpriteShift1[spriteOffset];
            2: spritePtr := @ExplosionSpriteShift2[spriteOffset];
            3: spritePtr := @ExplosionSpriteShift3[spriteOffset];
        end;
        robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
        robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
        robotFullRenderExplosion[robotFullRenderCount] := true;
        inc(robotFullRenderCount);
        robotActive[i] := false;
        exit; // Final explosion erase is now queued
    end;

    //-------------------------------------------------------------------------
    // EXPLOSION ANIMATION
    //-------------------------------------------------------------------------
    if robotFrame[i] = robotOldFrame[i] then exit; // Nothing changed

    // Erase old explosion frame
    x            := robotOldX[i] - ROBOT_EXPLODE_OFFSET_X;
    y            := robotOldY[i] - ROBOT_EXPLODE_OFFSET_Y;
    frame        := robotOldFrame[i];
    shift        := x and 3;
    screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2));
    spriteOffset := word(frame) * ROBOT_EXPLOSION_FRAME_SIZE;
    case shift of
        0: spritePtr := @ExplosionSpriteShift0[spriteOffset];
        1: spritePtr := @ExplosionSpriteShift1[spriteOffset];
        2: spritePtr := @ExplosionSpriteShift2[spriteOffset];
        3: spritePtr := @ExplosionSpriteShift3[spriteOffset];
    end;
    robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
    robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
    robotFullRenderExplosion[robotFullRenderCount] := true;
    inc(robotFullRenderCount);

    // Draw new explosion frame
    x            := robotX[i] - ROBOT_EXPLODE_OFFSET_X;
    y            := robotY[i] - ROBOT_EXPLODE_OFFSET_Y;
    frame        := robotFrame[i];
    shift        := x and 3;
    screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2));
    spriteOffset := word(frame) * ROBOT_EXPLOSION_FRAME_SIZE;
    case shift of
        0: spritePtr := @ExplosionSpriteShift0[spriteOffset];
        1: spritePtr := @ExplosionSpriteShift1[spriteOffset];
        2: spritePtr := @ExplosionSpriteShift2[spriteOffset];
        3: spritePtr := @ExplosionSpriteShift3[spriteOffset];
    end;
    robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
    robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
    robotFullRenderExplosion[robotFullRenderCount] := true;
    inc(robotFullRenderCount);
    robotOldX[i]     := robotX[i];
    robotOldY[i]     := robotY[i];
    robotOldFrame[i] := robotFrame[i];
end;

{------------------------------------------------------------------------------
    robot_pre_render_stand

    Queues the eye-only XOR operations for a standing robot when its
    roving-eye animation frame changes.
------------------------------------------------------------------------------}
procedure robot_pre_render_stand(i : byte);
var
    x, y         : byte;
    frame, anim  : byte;
    shift        : byte;
    frameIndex   : byte;

    spriteOffset : word;
    screenPtr    : PByte;
    spritePtr    : PByte;
begin

    // Nothing changed
    if robotFrame[i] = robotOldFrame[i] then exit;

    // OLD ROBOT EYE - ERASE
    if robotOldY[i] <> 255 then
    begin
        x     := robotOldX[i];
        y     := robotOldY[i];
        frame := robotOldFrame[i];
        anim  := robotOldAnim[i];
        
        screenPtr    := Pointer(ScreenRowAddresses[y] + (x shr 2) + 40);
        frameIndex   := RobotAnimStart[anim] + frame;
        spriteOffset := (word(frameIndex) shl 5) + frameIndex + 3;
        shift        := x and 3;
        case shift of
            0: spritePtr := @RobotSpriteShift0[spriteOffset];
            1: spritePtr := @RobotSpriteShift1[spriteOffset];
            2: spritePtr := @RobotSpriteShift2[spriteOffset];
            3: spritePtr := @RobotSpriteShift3[spriteOffset];
        end;

        robotEyeRenderScreenPtr[robotEyeRenderCount] := screenPtr;
        robotEyeRenderSpritePtr[robotEyeRenderCount] := spritePtr;
        inc(robotEyeRenderCount);
    end;

    // NEW ROBOT EYE - DRAW

    x     := robotX[i];
    y     := robotY[i];
    frame := robotFrame[i];
    anim  := robotAnim[i];

    shift        := x and 3;

    screenPtr := Pointer(ScreenRowAddresses[y] + (x shr 2) + 40);
    frameIndex := RobotAnimStart[anim] + frame;
    spriteOffset := (word(frameIndex) shl 5) + frameIndex + 3;

    case shift of
        0: spritePtr := @RobotSpriteShift0[spriteOffset];
        1: spritePtr := @RobotSpriteShift1[spriteOffset];
        2: spritePtr := @RobotSpriteShift2[spriteOffset];
        3: spritePtr := @RobotSpriteShift3[spriteOffset];
    end;

    robotEyeRenderScreenPtr[robotEyeRenderCount] := screenPtr;
    robotEyeRenderSpritePtr[robotEyeRenderCount] := spritePtr;
    inc(robotEyeRenderCount);


    // Commit animation state
    robotOldFrame[i] := robotFrame[i];
    robotOldAnim[i]  := robotAnim[i];
end;

{------------------------------------------------------------------------------
    robot_pre_render_full

    Queues full XOR operations when a normal robot changes position,
    animation, or frame.
------------------------------------------------------------------------------}
procedure robot_pre_render_full(i : byte);
var
    moved        : boolean;
    frameChanged : boolean;
    animChanged  : boolean;

    x, y         : byte;
    frame, anim  : byte;
    shift        : byte;
    frameIndex   : byte;

    spriteOffset : word;
    screenPtr    : PByte;
    spritePtr    : PByte;
begin

    moved := (robotX[i] <> robotOldX[i]) or (robotY[i] <> robotOldY[i]);
    frameChanged := robotFrame[i] <> robotOldFrame[i];
    animChanged  := robotAnim[i] <> robotOldAnim[i];

    // Nothing visually changed
    if not (moved or frameChanged or animChanged) then exit;

    // OLD ROBOT - ERASE
    if robotOldY[i] <> 255 then
    begin
        x     := robotOldX[i];
        y     := robotOldY[i];
        frame := robotOldFrame[i];
        anim  := robotOldAnim[i];

        shift := x and 3;

        screenPtr := Pointer(ScreenRowAddresses[y] + (x shr 2));
        frameIndex := RobotAnimStart[anim] + frame;
        spriteOffset := (word(frameIndex) shl 5) + frameIndex;

        case shift of
            0: spritePtr := @RobotSpriteShift0[spriteOffset];
            1: spritePtr := @RobotSpriteShift1[spriteOffset];
            2: spritePtr := @RobotSpriteShift2[spriteOffset];
            3: spritePtr := @RobotSpriteShift3[spriteOffset];
        end;

        robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
        robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
        robotFullRenderExplosion[robotFullRenderCount] := false;
        inc(robotFullRenderCount);
    end;

    { NEW ROBOT - DRAW }

    x     := robotX[i];
    y     := robotY[i];
    frame := robotFrame[i];
    anim  := robotAnim[i];

    shift := x and 3;

    screenPtr :=
        Pointer(ScreenRowAddresses[y] + (x shr 2));

    frameIndex :=
        RobotAnimStart[anim] + frame;

    spriteOffset :=
        (word(frameIndex) shl 5) + frameIndex;

    case shift of
        0: spritePtr := @RobotSpriteShift0[spriteOffset];
        1: spritePtr := @RobotSpriteShift1[spriteOffset];
        2: spritePtr := @RobotSpriteShift2[spriteOffset];
        3: spritePtr := @RobotSpriteShift3[spriteOffset];
    end;

    robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
    robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
    robotFullRenderExplosion[robotFullRenderCount] := false;
    inc(robotFullRenderCount);


    // Commit render state
    robotOldX[i]     := robotX[i];
    robotOldY[i]     := robotY[i];
    robotOldFrame[i] := robotFrame[i];
    robotOldAnim[i]  := robotAnim[i];
end;

{------------------------------------------------------------------------------
    robot_pre_render

    Builds the robot render queues based on each robot's current state.
------------------------------------------------------------------------------}
procedure robot_pre_render;
var
    i            : byte;
    moved        : boolean;
    frameChanged : boolean;
    animChanged  : boolean;

    fullChanged  : boolean;
    eyeChanged   : boolean;
begin

    // Reset render queues
    robotFullRenderCount := 0;
    robotEyeRenderCount  := 0;

    for i := 0 to (robotCount - 1) do
    begin
        if robotActive[i] then
        begin

            { Explosion rendering }
            if (robotState[i] = byte(psExplodeStart)) or 
               (robotState[i] = byte(psExploding)) or
               (robotState[i] = byte(psDead)) then
            begin
                robots_pre_render_explode(i);
            end
            else            
            begin
            
                {
                // Normal robot change detection
                moved        := (robotX[i] <> robotOldX[i]) or (robotY[i] <> robotOldY[i]);
                frameChanged := (robotFrame[i] <> robotOldFrame[i]);
                animChanged  := (robotAnim[i] <> robotOldAnim[i]);

                // Any change requires a full sprite redraw
                if moved or frameChanged or animChanged then
                begin
                    robot_pre_render_full(i);
                end;
                }

                // Normal robot change detection
                moved        := (robotX[i] <> robotOldX[i]) or (robotY[i] <> robotOldY[i]);
                frameChanged := (robotFrame[i] <> robotOldFrame[i]);
                animChanged  := (robotAnim[i] <> robotOldAnim[i]);
                fullChanged  := moved or animChanged or (frameChanged and (robotState[i] <> byte(psStanding)));
                eyeChanged   := frameChanged and (robotState[i] = byte(psStanding));

                if fullChanged then     // Full 11x3 robot render
                begin
                    robot_pre_render_full(i);
                end
                else if eyeChanged then // Standing eye-only render
                begin
                    robot_pre_render_stand(i);
                end;            
            end;
        end;
    end;
end;

end.
