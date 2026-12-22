{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_robot.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Manages robots from spawning through destruction and prepares
        sprite updates for the renderer.

    Responsibilities:
        - Place robots in unoccupied maze rooms.
        - Move robots toward the player and check for collisions.
        - Update movement and explosion timing as robots are destroyed.
        - Animate robots and queue full sprites or eye-only updates.

    Dependencies:
        atari, b_pmg, bz_audio, bz_display, bz_globals, bz_maze, bz_scoring
        Sprite data comes from robot_sprites.inc.

    Notes:
        Parallel arrays hold robot state. Each robot caches its screen
        and sprite addresses so the renderer can erase the previous frame.
        This unit builds the queues before display synchronization.
        bz_robot_render.pas performs the XOR drawing.
==============================================================================}

unit bz_robot;

interface

// ============================================================================
// PUBLIC ROBOT API
// ============================================================================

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

const
    ROBOT_EXPLODE_OFFSET_X   = 3;  // Shift the explosion left in pixels
    ROBOT_EXPLODE_OFFSET_Y   = 1;  // Shift the explosion up in scanlines
    ROBOT_COLLISION_MARGIN_X = 4;  // Horizontal clearance used in movement decisions
    ROBOT_COLLISION_MARGIN_Y = 10;  // Vertical clearance used in movement decisions

    // TRobotAnim selects the first step of a sequence in RobotFrameOffset.
    RobotAnimStart : array[0..4] of byte = (
        ROBOT_STAND_START,
        ROBOT_LEFT_START,
        ROBOT_RIGHT_START,
        ROBOT_UP_START,
        ROBOT_DOWN_START
    );

    // Map each animation step to a byte offset in any horizontal shift bank.
    // The multipliers are stored image numbers in robot_sprites.inc.
    // Mad Pascal evaluates these products at compile time.
    RobotFrameOffset : array[0..ROBOT_TOTAL_FRAMES-1] of word = (
        // Standing images must remain consecutive for eye-only updates.
         0 * ROBOT_FRAME_SIZE,
         1 * ROBOT_FRAME_SIZE,
         2 * ROBOT_FRAME_SIZE,
         3 * ROBOT_FRAME_SIZE,
         4 * ROBOT_FRAME_SIZE,
         5 * ROBOT_FRAME_SIZE,

        // Walking left
         6 * ROBOT_FRAME_SIZE,
         7 * ROBOT_FRAME_SIZE,

        // Walking right
         8 * ROBOT_FRAME_SIZE,
         9 * ROBOT_FRAME_SIZE,

        // Walking up alternates standing image 5 with two stride poses.
         5 * ROBOT_FRAME_SIZE,
        10 * ROBOT_FRAME_SIZE,
         5 * ROBOT_FRAME_SIZE,
        11 * ROBOT_FRAME_SIZE,

        // Walking down alternates standing image 2 with two stride poses.
         2 * ROBOT_FRAME_SIZE,
        12 * ROBOT_FRAME_SIZE,
         2 * ROBOT_FRAME_SIZE,
        13 * ROBOT_FRAME_SIZE
    );

var
    // Updates per explosion frame, set by each kill before animation starts.
    RobotExplodeDelay : byte;

    // Normal sprites and explosions share these pointers. They identify the
    // last queued full frame so an XOR erase can reuse its exact addresses.
    // Ignore both pointers until the first draw (robotOldY[i] <> 255).
    robotScreenPtr : array[0..ROBOT_MAX-1] of PByte;
    robotSpritePtr : array[0..ROBOT_MAX-1] of PByte;

    {$i robot_sprites.inc}

// ============================================================================
// SECTION 1 - ROBOT MANAGEMENT
// ============================================================================

// State comparisons rely on standing and moving preceding psFiring,
// and all destruction states starting at psExplodeStart.

{------------------------------------------------------------------------------
    robot_animate

    Advance standing eyes at a fixed interval and explosions at the shared
    delay. robot_move advances walking frames only when a robot moves.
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

            // ----------------------------------------------------------------
            // Standing animation
            // ----------------------------------------------------------------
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

            // ----------------------------------------------------------------
            // Explosion animation
            // ----------------------------------------------------------------
            byte(psExploding):
            begin
                fCount := robotFrameCount[i] + 1;
                if fCount < RobotExplodeDelay then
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

    Check the robot identified by RobotMovedIndex against maze walls and
    other active robots. At most one robot moves per update, so only that
    robot can create a new overlap through movement.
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

    // Check for a maze wall collision.
    if robot_hits_wall(i) then
    begin
        robot_destroy(ix1, iy1, ROBOT_WIDTH, ROBOT_HEIGHT);
        Exit;
    end;

    // Check for collisions with other robots.
    for j := 0 to (robotCount - 1) do
    begin

        // Skip the moving robot itself.
        if i = j then
            continue;

        // Ignore inactive robots
        if not robotActive[j] then
            continue;

        // Ignore robots already exploding/dead
        if robotState[j] >= byte(psExplodeStart) then
            continue;

        if ix2 < robotX[j] then
            continue;

        if ix1 > robotX2[j] then
            continue;

        if iy2 < robotY[j] then
            continue;

        if iy1 > robotY2[j] then
            continue;

        // Destroy both overlapping robots.
        robot_destroy(ix1, iy1, ROBOT_WIDTH, ROBOT_HEIGHT);
        robot_destroy(robotX[j], robotY[j], ROBOT_WIDTH, ROBOT_HEIGHT);
        Break; // Stop checking after the collision
    end;
end;

{------------------------------------------------------------------------------
    robot_destroy

    Start an explosion for the first eligible robot touching the rectangle
    at (x, y) with the supplied width and height. Award points, update both
    delays and play the destruction sound.

    The robot stays active until its final XOR erase is queued.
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

        if robotState[r] < byte(psExplodeStart) then
        begin
            robotFrame[r]      := 0;
            robotFrameCount[r] := 0;
            robotFiringDir[r]  := dirNone;
            robotState[r]      := psExplodeStart;

            // Count the kill before adjusting the delays.
            Inc(robotKillCount);

            // Shorten movement delays as the number of survivors falls.
            RobotMoveDelay := (word(GAME_FPS) * (RobotCount - RobotKillCount)) shr 4;

            // Each pair of survivors adds one update to the shared explosion delay.
            RobotExplodeDelay := ROBOT_EXPLODE_SPEED + ((RobotCount - RobotKillCount) shr 1);

            // All causes of destruction count toward clearing the maze.
            if RobotKillCount = RobotCount then
                Player.bonus := RobotCount * ROBOT_BONUS_POINTS;
            player_add_score(ROBOT_POINTS);
            audio_play_sound(SND_ROBOT_DIE);
            break;
        end;
    end;
end;

{------------------------------------------------------------------------------
    robot_init

    Reset active slots and timers, then select the robot type and round
    settings. robot_spawn initializes each robot's position and animation.
------------------------------------------------------------------------------}
procedure robot_init;
begin
    FillChar(robotActive,     SizeOf(robotActive),      0);
    FillChar(robotMoveTimer,  SizeOf(robotMoveTimer),   0);

    // Player.level is one-based, so it indexes the next row in RobotTypes.
    // The offset becomes zero only if the starting bonus was paid.
    while Player.level < ROBOT_TYPE_COUNT do
    begin
        if Player.score < RobotTypes[Player.level, ROBOT_TYPE_THRESHOLD] - Player.levelOffset then
            Break;
        Inc(Player.level);
    end;
    
    RobotType           := Player.level - 1;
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

    // Set the robot playfield color and the colors shared by missiles 1-3.
    PMG_pcolr_S[1]      := RobotColor;
    PMG_pcolr_S[2]      := RobotColor;
    PMG_pcolr_S[3]      := RobotColor;
    color0              := RobotColor;
end;

{------------------------------------------------------------------------------
    robot_spawn

    Reserve the player's starting room and place one robot in each randomly
    selected room. Keep each sprite inside the room's wall margins.
------------------------------------------------------------------------------}
procedure robot_spawn();
const
    // Keep the entire robot inside the room walls.
    X_RANGE = MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH shl 1) - ROBOT_WIDTH + 1;
    Y_RANGE = MAZE_ROOM_OFFSET_Y - (MAZE_WALL_HEIGHT shl 1) - ROBOT_HEIGHT + 1;
var
    i, gridnumber, gx, gy : byte;
    robotGrid             : array[0..14] of byte;
begin

    // Reset robot slots and round settings
    robot_init();

    // Reserve the player's starting room.
    FillChar(robotGrid, sizeof(RobotGrid), 0);
    robotGrid[Player.startRoom] := 2;

    // Place each robot in a different room.
    for i := 0 to (robotCount-1) do
    begin

        // Choose an unoccupied room.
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

        // Place the robot at a random location within the selected room
        robotX[i] := gx + MAZE_WALL_WIDTH + Random(X_RANGE);
        robotY[i] := gy + MAZE_WALL_HEIGHT + Random(Y_RANGE);
        robotX2[i] := robotX[i] + ROBOT_WIDTH;
        robotY2[i] := robotY[i] + ROBOT_HEIGHT;
        robotCX[i] := robotX[i] + (ROBOT_WIDTH shr 1);
        robotCY[i] := robotY[i] + (ROBOT_HEIGHT shr 1) + 1;

        // Initialize animation history. A previous Y of 255 means the first
        // draw must skip erasure because no sprite is on screen yet.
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

    Update movement timers and select at most one eligible robot per update
    in round-robin order. Step toward the player on each axis, checking for
    walls when the robot and player occupy different rooms.

    Update the robot's bounds and animation. Record its index for collision
    testing only if its position changed.
------------------------------------------------------------------------------}
procedure robot_move;
const
    // Horizontal collision boundaries
    LEFT_PAD   = MAZE_ROOM_START_X + ROBOT_COLLISION_MARGIN_X;
    RIGHT_PAD  = ROBOT_WIDTH - 1 + ROBOT_COLLISION_MARGIN_X
                 - MAZE_ROOM_START_X;

    // Last maze column
    LAST_COL   = MAZE_ROOM_SIZE_X - 1;
    LAST_COL_X = LAST_COL * MAZE_ROOM_OFFSET_X;

    // Vertical boundaries for the three maze rows
    ROW1_Y     = MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y;
    ROW2_Y     = MAZE_ROOM_START_Y + MAZE_ROOM_OFFSET_Y * 2;
    BOTTOM_PAD = ROBOT_HEIGHT - 1 + ROBOT_COLLISION_MARGIN_Y;
var
    i, scan             : byte;
    robot_room          : byte;
    stepX, stepY        : shortint;
    pcx, pcy            : byte;
    rx, ry, rcx, rcy    : byte;
    rr1, rr2, rr3, rr4  : byte;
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

    // Scan in round-robin order until one robot can take a turn.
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
        if robotState[i] >= byte(psFiring) then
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

        // Determine current maze room using robot center coordinates
        robot_room := maze_get_room_index(rcx, rcy);

        // --------------------------------------------------------------------
        // Movement direction
        // --------------------------------------------------------------------

        // Default to no movement
        stepX := 0;
        stepY := 0;

        // Determine horizontal direction toward player
        if rcx < pcx then
            stepX := 1
        else if rcx > pcx then
            stepX := -1;

        // Determine vertical direction toward player
        if rcy < pcy then
            stepY := 1
        else if rcy > pcy then
            stepY := -1;

        // --------------------------------------------------------------------
        // Wall avoidance
        // --------------------------------------------------------------------

        if robot_room <> Player.room then
        begin

            // Clamp columns before byte arithmetic to prevent wraparound
            if rx < LEFT_PAD then
                leftCol := 0
            else if rx >= LAST_COL_X + LEFT_PAD then
                leftCol := LAST_COL
            else
                leftCol := byte(rx - LEFT_PAD) div MAZE_ROOM_OFFSET_X;

            if rx >= LAST_COL_X - RIGHT_PAD then
                rightCol := LAST_COL
            else
                rightCol := byte(rx + RIGHT_PAD) div MAZE_ROOM_OFFSET_X;

            // Adjust the row thresholds for the robot's collision margins
            if ry < ROW1_Y + ROBOT_COLLISION_MARGIN_Y then
                topRow := 0
            else if ry < ROW2_Y + ROBOT_COLLISION_MARGIN_Y then
                topRow := 1
            else
                topRow := 2;

            if ry < ROW1_Y - BOTTOM_PAD then
                bottomRow := 0
            else if ry < ROW2_Y - BOTTOM_PAD then
                bottomRow := 1
            else
                bottomRow := 2;

            // Read the rooms under the four corners of the collision bounds.
            rr1 := MazeWalls[topRow,    leftCol];
            rr2 := MazeWalls[topRow,    rightCol];
            rr3 := MazeWalls[bottomRow, rightCol];
            rr4 := MazeWalls[bottomRow, leftCol];

            // Block movement toward right wall
            if (stepX > 0) and (((rr1 or rr4) and MAZE_WALL_RIGHT) <> 0) then
                stepX := 0;

            // Block movement toward left wall
            if (stepX < 0) and (((rr2 or rr3) and MAZE_WALL_LEFT) <> 0) then
                stepX := 0;

            // Block movement toward bottom wall
            if (stepY > 0) and (((rr1 or rr2) and MAZE_WALL_DOWN) <> 0) then
                stepY := 0;

            // Block movement toward top wall
            if (stepY < 0) and (((rr3 or rr4) and MAZE_WALL_UP) <> 0) then
                stepY := 0;

        end;

        // --------------------------------------------------------------------
        // Apply movement
        // --------------------------------------------------------------------

        // Apply permitted movement along both axes
        rx := rx + stepX;
        ry := ry + stepY;

        // --------------------------------------------------------------------
        // Store position and bounds
        // --------------------------------------------------------------------

        robotX[i]  := rx;
        robotY[i]  := ry;
        robotX2[i] := rx + ROBOT_WIDTH;
        robotY2[i] := ry + ROBOT_HEIGHT;
        robotCX[i] := rx + (ROBOT_WIDTH shr 1);
        robotCY[i] := ry + (ROBOT_HEIGHT shr 1) + 1;

        // Reset this robot's movement timer
        robotMoveTimer[i] := RobotMoveDelay;

        // Only a change in position requires a collision check.
        if (rx <> startX) or (ry <> startY) then
            RobotMovedIndex := i;

        // --------------------------------------------------------------------
        // Walking and standing animation
        // --------------------------------------------------------------------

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

        break; // Limit movement to one robot per update.

    end;

end;

// ============================================================================
// SECTION 2 - WALL COLLISION DETECTION
// ============================================================================

{------------------------------------------------------------------------------
    robot_hits_wall

    Return true if the robot's inclusive pixel bounds touch a maze wall.
    Use the room spacing to locate a possible vertical wall and test the
    two horizontal boundaries against the columns occupied by the robot.
------------------------------------------------------------------------------}
function robot_hits_wall(i: byte): boolean;
var
    x1, x2       : byte;
    y1, y2       : byte;
    col1, col2   : byte;
    row1, row2   : byte;
    wallOffset, wallCol : byte;
begin

    result := false;

    // ------------------------------------------------------------------------
    // Inclusive robot bounds
    // ------------------------------------------------------------------------

    x1 := robotX[i];
    x2 := x1 + ROBOT_WIDTH - 1;      // 8 pixels: X .. X+7

    y1 := robotY[i];
    y2 := y1 + ROBOT_HEIGHT - 1;     // 11 lines: Y .. Y+10

    // ------------------------------------------------------------------------
    // Exterior walls
    // ------------------------------------------------------------------------

    if (x1 < MAZE_WALL_WIDTH) or
       (x2 >= MAZE_WIDTH - MAZE_WALL_WIDTH) or
       (y1 < MAZE_WALL_HEIGHT) or
       (y2 >= MAZE_HEIGHT - MAZE_WALL_HEIGHT) then
    begin
        Result := true;
        Exit;
    end;

    // ------------------------------------------------------------------------
    // Occupied rows
    // ------------------------------------------------------------------------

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

    // ------------------------------------------------------------------------
    // Occupied columns
    // ------------------------------------------------------------------------

    // Determine the maze columns occupied by the robot's edges.
    // With 32-pixel rooms the compiler uses five right shifts.
    col1 := x1 div MAZE_ROOM_OFFSET_X;
    col2 := x2 div MAZE_ROOM_OFFSET_X;

    // ------------------------------------------------------------------------
    // Vertical walls
    // ------------------------------------------------------------------------

    // Ignore robots entirely before the first vertical wall
    if x2 >= MAZE_VWALL_1_X then
    begin
        // Distance from the first wall to the robot's right edge
        wallOffset := x2 - MAZE_VWALL_1_X;

        // Check whether the robot overlaps a vertical wall boundary
        if (wallOffset mod MAZE_ROOM_OFFSET_X) <
           (ROBOT_WIDTH + MAZE_WALL_WIDTH - 1) then
        begin
            // Determine which wall the robot overlaps
            wallCol := wallOffset div MAZE_ROOM_OFFSET_X;

            // Check both rows occupied by the robot
            if ((MazeWalls[row1, wallCol] or
                 MazeWalls[row2, wallCol]) and MAZE_WALL_RIGHT) <> 0 then
            begin
                Result := true;
                Exit;
            end;
        end;
    end;

    // ------------------------------------------------------------------------
    // Horizontal walls
    // ------------------------------------------------------------------------

    // First interior boundary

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

    // Second interior boundary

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
// SECTION 3 - ROBOT PRE-RENDERING
// ============================================================================

// Prepare XOR queues before display synchronization. bz_robot_render.pas
// applies them during the rendering window. Queue erases before draws.

{------------------------------------------------------------------------------
    robots_pre_render_explode

    Queue the transition from a normal sprite to a stationary explosion.
    Reuse the screen address until the final frame is queued for erasure.
------------------------------------------------------------------------------}
procedure robots_pre_render_explode(i : byte);
var
    x, y, shift  : byte;
    screenPtr    : PByte;
    spritePtr    : PByte;
begin
    if robotState[i] = byte(psExplodeStart) then
    begin
        // A newly spawned robot has no previous sprite to erase.
        if robotOldY[i] <> 255 then
        begin
            robotFullRenderScreenPtr[robotFullRenderCount] := robotScreenPtr[i];
            robotFullRenderSpritePtr[robotFullRenderCount] := robotSpritePtr[i];
            robotFullRenderExplosion[robotFullRenderCount] := false;
            inc(robotFullRenderCount);
        end;

        // Center frame zero on the robot's current position.
        x := robotX[i] - ROBOT_EXPLODE_OFFSET_X;
        y := robotY[i] - ROBOT_EXPLODE_OFFSET_Y;
        screenPtr := Pointer(ScreenRowAddresses[y] + (x shr 2));
        shift := x and 3;
        case shift of
            0: spritePtr := @ExplosionSpriteShift0[0];
            1: spritePtr := @ExplosionSpriteShift1[0];
            2: spritePtr := @ExplosionSpriteShift2[0];
            3: spritePtr := @ExplosionSpriteShift3[0];
        end;
        robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
        robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
        robotFullRenderExplosion[robotFullRenderCount] := true;
        inc(robotFullRenderCount);

        // robot_destroy already reset the frame and animation timer.
        robotScreenPtr[i] := screenPtr;
        robotSpritePtr[i] := spritePtr;
        robotOldFrame[i]   := 0;
        robotState[i]      := byte(psExploding);
        Exit;
    end;

    // Unchanged frames need no work. A dead robot still needs its final erase.
    if robotState[i] = byte(psExploding) then
        if robotFrame[i] = robotOldFrame[i] then Exit;

    // Erase the visible explosion frame before advancing or deactivating.
    screenPtr := robotScreenPtr[i];
    spritePtr := robotSpritePtr[i];
    robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
    robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
    robotFullRenderExplosion[robotFullRenderCount] := true;
    inc(robotFullRenderCount);

    if robotState[i] = byte(psDead) then
    begin
        robotActive[i] := false;
        Exit;
    end;

    // robot_animate advances one frame at a time within the same shift table.
    spritePtr := Pointer(word(spritePtr) + ROBOT_EXPLOSION_FRAME_SIZE);
    robotFullRenderScreenPtr[robotFullRenderCount] := screenPtr;
    robotFullRenderSpritePtr[robotFullRenderCount] := spritePtr;
    robotFullRenderExplosion[robotFullRenderCount] := true;
    inc(robotFullRenderCount);

    robotSpritePtr[i] := spritePtr;
    robotOldFrame[i]   := robotFrame[i];
end;

{------------------------------------------------------------------------------
    robot_pre_render_stand

    Queue only the changing eye scanline. Keep the full sprite pointer
    current so a later move or explosion erases the correct frame.
------------------------------------------------------------------------------}
procedure robot_pre_render_stand(i : byte);
var
    frame     : byte;
    screenPtr : PByte;
    spritePtr : PByte;
begin
    // The caller verified that only the frame changed. The eye is on row 1.
    screenPtr := Pointer(word(robotScreenPtr[i]) + SCREEN_BYTES_X);
    spritePtr := robotSpritePtr[i];

    // XOR out the old eye using the cached full sprite.
    robotEyeRenderScreenPtr[robotEyeRenderCount] := screenPtr;
    robotEyeRenderSpritePtr[robotEyeRenderCount] := Pointer(word(spritePtr) + ROBOT_BYTES);
    inc(robotEyeRenderCount);

    // Standing images 0-5 are consecutive. Adjust the cached pointer within
    // the same shift bank, including when the eye wraps or firing resets it.
    frame := robotFrame[i];
    spritePtr := Pointer(word(spritePtr) -
                         word(robotOldFrame[i]) * ROBOT_FRAME_SIZE +
                         word(frame) * ROBOT_FRAME_SIZE);
    robotSpritePtr[i] := spritePtr;

    // XOR in the new eye at the same screen address.
    robotEyeRenderScreenPtr[robotEyeRenderCount] := screenPtr;
    robotEyeRenderSpritePtr[robotEyeRenderCount] := Pointer(word(spritePtr) + ROBOT_BYTES);
    inc(robotEyeRenderCount);
    robotOldFrame[i] := frame;
end;

{------------------------------------------------------------------------------
    robot_pre_render_full

    Queue the previous sprite for erasure if present, then queue the new
    sprite and cache its addresses for subsequent updates.
------------------------------------------------------------------------------}
procedure robot_pre_render_full(i : byte);
var
    x, y, shift  : byte;
    frame, anim  : byte;
    spriteOffset : word;
    screenPtr    : PByte;
    spritePtr    : PByte;
begin
    // A newly spawned robot has no previous sprite to erase.
    if robotOldY[i] <> 255 then
    begin
        robotFullRenderScreenPtr[robotFullRenderCount] := robotScreenPtr[i];
        robotFullRenderSpritePtr[robotFullRenderCount] := robotSpritePtr[i];
        robotFullRenderExplosion[robotFullRenderCount] := false;
        inc(robotFullRenderCount);
    end;

    // The caller already detected a full redraw. Calculate only the new frame.
    x := robotX[i];
    y := robotY[i];
    frame := robotFrame[i];
    anim := robotAnim[i];
    screenPtr := Pointer(ScreenRowAddresses[y] + (x shr 2));

    // Resolve the animation step before selecting the horizontal shift.
    spriteOffset := RobotFrameOffset[RobotAnimStart[anim] + frame];
    shift := x and 3;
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

    // Save the full frame for the next erase, eye update or explosion.
    robotScreenPtr[i] := screenPtr;
    robotSpritePtr[i] := spritePtr;
    robotOldX[i]      := x;
    robotOldY[i]      := y;
    robotOldFrame[i]  := frame;
    robotOldAnim[i]   := anim;
end;

{------------------------------------------------------------------------------
    robot_pre_render

    Rebuild both queues. Position and animation changes take priority over
    eye-only updates. Skip unchanged normal sprites.
------------------------------------------------------------------------------}
procedure robot_pre_render;
var
    i : byte;
begin
    // Clear both queues even when there are no robots to process.
    robotFullRenderCount := 0;
    robotEyeRenderCount  := 0;
    if robotCount = 0 then Exit;

    for i := 0 to (robotCount - 1) do
    begin
        if not robotActive[i] then Continue;

        // The final three states cover explosion start, animation and erase.
        if robotState[i] >= byte(psExplodeStart) then
            robots_pre_render_explode(i)

        // A position or animation change requires a full redraw.
        else if (robotX[i] <> robotOldX[i]) or
                (robotY[i] <> robotOldY[i]) or
                (robotAnim[i] <> robotOldAnim[i]) then
            robot_pre_render_full(i)

        // When only the frame changes, standing robots need just the eye row.
        else if robotFrame[i] <> robotOldFrame[i] then
        begin
            if robotState[i] = byte(psStanding) then
                robot_pre_render_stand(i)
            else
                robot_pre_render_full(i);
        end;
    end;
end;

end.
