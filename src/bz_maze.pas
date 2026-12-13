unit bz_maze;

interface

uses
    atari,
    bz_globals;

const
    
  // ============================================================
  // MAZE COLORS
  // ============================================================

  MAZE_COLOR        = $FF; // Interior wall color $FF (Color 3 - BLUE)
  MAZE_PILLAR_COLOR = $FF; // Pillar color $FF (use $55 for testing)
  MAZE_WALL_COLOR   = $FF; // Exterior color $FF (use $AA for testing)
  
  // ============================================================
  // MAZE DIMENSIONS
  // ============================================================
  
  MAZE_WALL_WIDTH   = 2;    // Width in pixels of vertical walls
  MAZE_WALL_HEIGHT  = 3;    // Height in pixels of horizontal walls

  MAZE_ROOM_SIZE_X  = 5;    // 5 rooms across the X axis
  MAZE_ROOM_SIZE_Y  = 3;    // 3 rows of rooms
  
  MAZE_ROOM_START_X = MAZE_WALL_WIDTH;  // Grid x origin 
  MAZE_ROOM_START_Y = MAZE_WALL_HEIGHT; // Grid y origin
  
  MAZE_ROOM_OFFSET_X = MAZE_WIDTH  div MAZE_ROOM_SIZE_X; // Width of each room
  MAZE_ROOM_OFFSET_Y = MAZE_HEIGHT div MAZE_ROOM_SIZE_Y; // Height of each room

  // ============================================================
  // WALL POSITIONS
  // ============================================================

  MAZE_WALL_LEFT      = 1;        // used to specify where walls are located in the maze
  MAZE_WALL_RIGHT     = 2;
  MAZE_WALL_UP        = 4;
  MAZE_WALL_DOWN      = 8;


  // Vertical interior wall positions
  MAZE_VWALL_1_X = MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH div 2);
  MAZE_VWALL_2_X = MAZE_ROOM_OFFSET_X * 2 - (MAZE_WALL_WIDTH div 2);
  MAZE_VWALL_3_X = MAZE_ROOM_OFFSET_X * 3 - (MAZE_WALL_WIDTH div 2);
  MAZE_VWALL_4_X = MAZE_ROOM_OFFSET_X * 4 - (MAZE_WALL_WIDTH div 2);

  // Horizontal interior wall positions
  MAZE_HWALL_1_Y = MAZE_ROOM_OFFSET_Y;
  MAZE_HWALL_2_Y = MAZE_ROOM_OFFSET_Y * 2;

type

  // ============================================================
  // MAZE INTERIOR WALL DIRECTIONS
  // ============================================================

  TDirection = (dirNorth, dirSouth, dirEast, dirWest);

var  

  // ============================================================
  // MAZE STATE
  // ============================================================
  
  RoomSeed  : word = 0;           // Deterministic room generation seed
  
  MazeRoomX : byte = 0;           // Current room X coordinate
  MazeRoomY : byte = 0;           // Current room Y coordinate
  
  // ============================================================
  // MAZE COLLISION DATA
  // ============================================================
  
  // 3x5 collision grid containing wall flags for each room
  MazeWalls : array[0..MAZE_ROOM_SIZE_Y-1, 0..MAZE_ROOM_SIZE_X-1] of byte; 

  // ============================================================
  // PUBLIC PROCEDURES AND FUNCTIONS
  // ============================================================
  
  procedure GenerateMaze;

  function maze_get_room_wall(x, y: byte): byte;
  function maze_get_room_index_player(x, y : byte) : byte;
  function maze_get_room_index_robot(x, y : byte) : byte;

implementation

// ============================================================================
//
//  MAZE DRAWING FUNCTIONS
//
// ============================================================================

{------------------------------------------------------------------------------
    MazeDrawHorizontal

    Draws a horizontal wall using pixel coordinates.

    Parameters:
      x      - Starting X coordinate in maze pixels
      y      - Starting Y coordinate in maze scanlines
      width  - Width of the wall in pixels
      color  - ANTIC Mode E packed color ($00, $55, $AA, $FF)

    Wall height is determined by MAZE_WALL_HEIGHT.

    ANTIC Mode E stores 4 pixels per byte (2 bits per pixel).
------------------------------------------------------------------------------}
procedure MazeDrawHorizontal(x, y, width: byte; color: byte);
var
    px, py: byte;
    byteIndex, shift: byte;
    mask, pixelColor: byte;
    row_ptr: PByte;
begin
    if width = 0 then Exit;

    pixelColor := color and $03;

    for py := y to y + MAZE_WALL_HEIGHT - 1 do
    begin
        row_ptr := pointer(ScreenRowAddresses[py]);

        for px := x to x + width - 1 do
        begin
            byteIndex := px shr 2;
            shift := (3 - (px and 3)) shl 1;
            mask := $03 shl shift;

            row_ptr[byteIndex] :=
                (row_ptr[byteIndex] and not mask) or
                (pixelColor shl shift);
        end;
    end;
end;

{------------------------------------------------------------------------------
    MazeDrawVertical

    Draws a vertical wall using pixel coordinates.

    Parameters:
      x      - Starting X coordinate in maze pixels
      y      - Starting Y coordinate in maze scanlines
      height - Height of the wall in scanlines
      color  - ANTIC Mode E packed color ($00, $55, $AA, $FF)

    Wall width is determined by MAZE_WALL_WIDTH.
------------------------------------------------------------------------------}
procedure MazeDrawVertical(x, y, height: byte; color: byte);
var
    px, py: byte;
    byteIndex, shift: byte;
    mask, pixelColor: byte;
    row_ptr: PByte;
begin
    if height = 0 then Exit;

    pixelColor := color and $03;

    for py := y to y + height - 1 do
    begin
        row_ptr := pointer(ScreenRowAddresses[py]);

        for px := x to x + MAZE_WALL_WIDTH - 1 do
        begin
            byteIndex := px shr 2;
            shift := (3 - (px and 3)) shl 1;
            mask := $03 shl shift;

            row_ptr[byteIndex] :=
                (row_ptr[byteIndex] and not mask) or
                (pixelColor shl shift);
        end;
    end;
end;


// ============================================================================
//
//  MAZE LOOKUP / COLLISION FUNCTIONS
//
// ============================================================================


{------------------------------------------------------------------------------
    maze_get_room_index_player

    Converts player PMG coordinates into a maze collision-cell index (0-14).

    The maze consists of 3 rows and 5 columns, with each cell measuring
    MazeRoomOffsetX pixels wide by MazeRoomOffsetY scanlines tall.

    Grid Layout:
          Col 0   Col 1   Col 2   Col 3   Col 4
      Row 0   0       1       2       3       4
      Row 1   5       6       7       8       9
      Row 2  10      11      12      13      14

    Returns:
      Maze cell index (0-14).
------------------------------------------------------------------------------}
function maze_get_room_index_player(x, y: byte): byte;
var
    screen_x, screen_y: byte;
    row_offset: byte;
begin
    // Convert PMG coordinates to maze-relative coordinates
    screen_x := x - PMG_X_ORIGIN;
    screen_y := y - PMG_Y_ORIGIN;

    // Determine the maze row (0, 5, or 10)
    if screen_y < MAZE_ROOM_SIZE_Y then
        row_offset := 0
    else if screen_y < (MAZE_ROOM_SIZE_Y * 2) then
        row_offset := 5
    else
        row_offset := 10;

    // Determine column using division by 32 (bit shift)
    Result := row_offset + (screen_x shr 5);
end;


{------------------------------------------------------------------------------
    maze_get_room_index_robot

    Converts robot maze-relative coordinates into a collision-cell index
    within the 3-row x 5-column maze grid.

    Each cell measures MazeRoomOffsetX pixels wide by MazeRoomOffsetY scanlines 
    tall.

    Grid Layout:
          Col 0   Col 1   Col 2   Col 3   Col 4
      Row 0   0       1       2       3       4
      Row 1   5       6       7       8       9
      Row 2  10      11      12      13      14

    Parameters:
      x, y : Robot coordinates relative to the maze origin.

    Returns:
      Maze collision-cell index (0-14).
------------------------------------------------------------------------------}
function maze_get_room_index_robot(x, y: byte): byte;
var
    row: byte;
begin
    // Determine maze row offset (0, 5, or 10)
    if y < MAZE_ROOM_SIZE_Y then
        row := 0
    else if y < (MAZE_ROOM_SIZE_Y * 2) then
        row := MAZE_ROOM_SIZE_X
    else
        row := MAZE_ROOM_SIZE_X * 2;

    // Determine column and return the maze cell index
    Result := row + (x shr 5);
end;

{------------------------------------------------------------------------------
    maze_get_room_wall

    Returns the wall flags for the maze cell containing the specified
    pixel coordinates.

    The maze consists of 3 rows and 5 columns, with each cell measuring
    MazeRoomOffsetX pixels wide by MazeRoomOffsetY scanlines tall.

    Maze Origin:
      X = MazeRoomStartX (3)
      Y = MazeRoomStartY (3)

    Wall Flags:
      MAZE_WALL_LEFT  = 1
      MAZE_WALL_RIGHT = 2
      MAZE_WALL_UP    = 4
      MAZE_WALL_DOWN  = 8

    Parameters:
      x, y : Pixel coordinates relative to the maze screen.

    Returns:
      Bitmask containing the walls surrounding the specified maze cell.
------------------------------------------------------------------------------}
function maze_get_room_wall(x, y: byte): byte;
var
  row, col: Byte;
begin
    if y < (MAZE_ROOM_START_Y + MAZE_ROOM_SIZE_Y) then
        row := 0
    else if y < (MAZE_ROOM_START_Y + MAZE_ROOM_SIZE_Y * 2) then
        row := 1
    else
        row := 2;
  col := byte(x - MAZE_ROOM_START_X) shr 5;
  Result := MazeWalls[row, col]; 
end;


// ============================================================================
//
//  MAZE GENERATION FUNCTIONS
//
// ============================================================================

{------------------------------------------------------------------------------
    DrawHorizontalBars

    Draws the top and bottom horizontal maze walls with centered openings.

    Wall dimensions and positions are calculated from:
      MAZE_W
      MAZE_H
      MAZE_WALL_WIDTH
      MAZE_WALL_HEIGHT

    The opening is one maze-cell wide, centered horizontally.

    Uses MazeDrawHorizontal to draw the wall segments.
------------------------------------------------------------------------------}
procedure DrawHorizontalBars;
var
    openingX     : byte;
    openingWidth : byte;
    rightX       : byte;
begin
    // Calculate the centered opening
    openingX := (MAZE_ROOM_SIZE_X div 2) * MAZE_ROOM_OFFSET_X + (MAZE_WALL_WIDTH div 2);
    openingWidth := MAZE_ROOM_OFFSET_X - MAZE_WALL_WIDTH;

    // Calculate the starting X coordinate of the right wall
    rightX := openingX + openingWidth;

    // ---------------------------------------------------------
    // TOP WALL
    // ---------------------------------------------------------

    // Left section
    MazeDrawHorizontal(
        0,
        0,
        openingX,
        MAZE_WALL_COLOR
    );

    // Right section
    MazeDrawHorizontal(
        rightX,
        0,
        MAZE_WIDTH - rightX,
        MAZE_WALL_COLOR
    );

    // ---------------------------------------------------------
    // BOTTOM WALL
    // ---------------------------------------------------------

    // Left section
    MazeDrawHorizontal(
        0,
        MAZE_HEIGHT - MAZE_WALL_HEIGHT,
        openingX,
        MAZE_WALL_COLOR
    );

    // Right section
    MazeDrawHorizontal(
        rightX,
        MAZE_HEIGHT - MAZE_WALL_HEIGHT,
        MAZE_WIDTH - rightX,
        MAZE_WALL_COLOR
    );
end;

{------------------------------------------------------------------------------
    DrawVerticalSidebars

    Draws the left and right exterior vertical maze walls, leaving
    centered openings for moving between rooms.

    Wall dimensions and positions are calculated from:
      MAZE_W
      MAZE_H
      MAZE_WALL_WIDTH
      MAZE_WALL_HEIGHT
      MAZE_ROOM_OFFSET_Y

    Uses MazeDrawVertical to draw the wall segments.
------------------------------------------------------------------------------}
procedure DrawVerticalSidebars;
var
    openingY      : byte;
    openingHeight : byte;
    bottomY       : byte;
begin
    // Calculate the centered vertical opening
    openingY := MAZE_ROOM_OFFSET_Y + MAZE_WALL_HEIGHT;
    openingHeight := MAZE_ROOM_OFFSET_Y - MAZE_WALL_HEIGHT;

    // Calculate where the lower wall section begins
    bottomY := openingY + openingHeight;

    // ---------------------------------------------------------
    // LEFT WALL
    // ---------------------------------------------------------

    // Upper section
    MazeDrawVertical(
        0,
        MAZE_WALL_HEIGHT,
        openingY - MAZE_WALL_HEIGHT,
        MAZE_WALL_COLOR
    );

    // Lower section
    MazeDrawVertical(
        0,
        bottomY,
        MAZE_HEIGHT - MAZE_WALL_HEIGHT - bottomY,
        MAZE_WALL_COLOR
    );

    // ---------------------------------------------------------
    // RIGHT WALL
    // ---------------------------------------------------------

    // Upper section
    MazeDrawVertical(
        MAZE_WIDTH - MAZE_WALL_WIDTH,
        MAZE_WALL_HEIGHT,
        openingY - MAZE_WALL_HEIGHT,
        MAZE_WALL_COLOR
    );

    // Lower section
    MazeDrawVertical(
        MAZE_WIDTH - MAZE_WALL_WIDTH,
        bottomY,
        MAZE_HEIGHT - MAZE_WALL_HEIGHT - bottomY,
        MAZE_WALL_COLOR
    );
end;

{------------------------------------------------------------------------------
    DrawPillars

    Draws the eight interior maze pillars arranged in two rows
    and four columns.

    Pillar positions are calculated from the maze room grid.

    Each pillar measures:
      MAZE_WALL_WIDTH  pixels wide
      MAZE_WALL_HEIGHT scanlines tall

    Uses MazeDrawVertical to draw each pillar.
------------------------------------------------------------------------------}
procedure DrawPillars;
var
    row, col : byte;
    x, y     : byte;
begin
    // Draw two rows of four pillars
    for row := 1 to MAZE_ROOM_SIZE_Y - 1 do
    begin
        // Calculate the pillar Y coordinate
        y := row * MAZE_ROOM_OFFSET_Y;

        for col := 1 to MAZE_ROOM_SIZE_X - 1 do
        begin
            // Calculate the pillar X coordinate
            x := col * MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH div 2);

            // Draw the pillar
            MazeDrawVertical(
                x,
                y,
                MAZE_WALL_HEIGHT,
                MAZE_PILLAR_COLOR
            );
        end;
    end;
end;

{------------------------------------------------------------------------------
    DrawPathFromPillar

    Draws a wall extending from one of the eight interior pillars
    in the specified direction.

    Pillars are arranged in two rows and four columns.

    All coordinates are calculated using the configured maze
    dimensions and wall thickness.

    Directions:
      North - Connect to the upper pillar or exterior wall
      South - Connect to the lower pillar or exterior wall
      East  - Connect to the next pillar or exterior wall
      West  - Connect to the previous pillar or exterior wall

    Uses MazeDrawHorizontal and MazeDrawVertical.
------------------------------------------------------------------------------}
procedure DrawPathFromPillar(pillarNum: byte; dir: TDirection);
var
    row, col : byte;
    x, y     : word;
    targetX  : word;
    targetY  : word;
begin
    // Validate pillar number
    if (pillarNum < 1) or (pillarNum > (MAZE_ROOM_SIZE_X - 1) * (MAZE_ROOM_SIZE_Y - 1)) then Exit;

    // Convert pillar number to zero-based row and column
    col := (pillarNum - 1) mod (MAZE_ROOM_SIZE_X - 1);
    row := (pillarNum - 1) div (MAZE_ROOM_SIZE_X - 1);

    // Calculate the pillar's upper-left pixel coordinate
    x := (col + 1) * MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH div 2);
    y := (row + 1) * MAZE_ROOM_OFFSET_Y;

    case dir of

        // ---------------------------------------------------------
        // NORTH - Connect to upper pillar or exterior wall
        // ---------------------------------------------------------
        dirNorth:
        begin
            if row = 0 then
                targetY := MAZE_WALL_HEIGHT
            else
                targetY := row * MAZE_ROOM_OFFSET_Y + MAZE_WALL_HEIGHT;

            if y > targetY then
                MazeDrawVertical(x, targetY, y - targetY, MAZE_COLOR);
        end;

        // ---------------------------------------------------------
        // SOUTH - Connect to lower pillar or exterior wall
        // ---------------------------------------------------------
        dirSouth:
        begin
            if row = MAZE_ROOM_SIZE_Y - 2 then
                targetY := MAZE_HEIGHT - MAZE_WALL_HEIGHT
            else
                targetY := (row + 2) * MAZE_ROOM_OFFSET_Y;

            if targetY > y + MAZE_WALL_HEIGHT then
                MazeDrawVertical(
                    x,
                    y + MAZE_WALL_HEIGHT,
                    targetY - (y + MAZE_WALL_HEIGHT),
                    MAZE_COLOR
                );
        end;

        // ---------------------------------------------------------
        // EAST - Connect to next pillar or exterior wall
        // ---------------------------------------------------------
        dirEast:
        begin
            if col = MAZE_ROOM_SIZE_X - 2 then
                targetX := MAZE_WIDTH - MAZE_WALL_WIDTH
            else
                targetX := (col + 2) * MAZE_ROOM_OFFSET_X -
                           (MAZE_WALL_WIDTH div 2);

            if targetX > x + MAZE_WALL_WIDTH then
                MazeDrawHorizontal(
                    x + MAZE_WALL_WIDTH,
                    y,
                    targetX - (x + MAZE_WALL_WIDTH),
                    MAZE_COLOR
                );
        end;

        // ---------------------------------------------------------
        // WEST - Connect to previous pillar or exterior wall
        // ---------------------------------------------------------
        dirWest:
        begin
            if col = 0 then
                targetX := MAZE_WALL_WIDTH
            else
                targetX := col * MAZE_ROOM_OFFSET_X -
                           (MAZE_WALL_WIDTH div 2) +
                           MAZE_WALL_WIDTH;

            if x > targetX then
                MazeDrawHorizontal(
                    targetX,
                    y,
                    x - targetX,
                    MAZE_COLOR
                );
        end;

    end;
end;

{------------------------------------------------------------------------------
    GenerateMaze

    Generates the maze layout using a deterministic random seed derived from 
    the current room coordinates.

    Each room contains:
      - Exterior walls with openings between adjacent rooms
      - Eight interior pillars arranged in two rows
      - One randomly directed wall extending from each pillar

    The maze layout is stored in MazeWalls[][] for collision detection and 
    drawn directly into screen memory.

    The same room coordinates always produce the same maze layout.
------------------------------------------------------------------------------}
procedure GenerateMaze;
const
    SEED_CONST = 12627; 
var
    pillarIndex : byte;
    rand_dir    : byte;
    col, row    : byte;
    chosen_dir  : TDirection;
    SavedDMA    : byte;
begin

    // Disable ANTIC display DMA
    SavedDMA := sdmctl;
    dmactl    := $00;
    sdmctl    := $00;

    // clear screen mem and maze wall array
    FillChar(@screen_buffer, SizeOf(screen_buffer), 0);
    FillChar(MazeWalls, SizeOf(MazeWalls), 0);

    // mark the exterior horizontal walls
    for col := 0 to 4 do begin
        MazeWalls[0, col] := MazeWalls[0, col] or MAZE_WALL_UP;
        MazeWalls[2, col] := MazeWalls[2, col] or MAZE_WALL_DOWN;
    end;
    
    // Mark the exterior vertical walls
    for row := 0 to 2 do begin
        MazeWalls[row, 0] := MazeWalls[row, 0] or MAZE_WALL_LEFT;
        MazeWalls[row, 4] := MazeWalls[row, 4] or MAZE_WALL_RIGHT;
    end;
    
    // Build the maze borders and 8 interior pillars
    DrawHorizontalBars;
    DrawVerticalSidebars;
    DrawPillars;

    // Initialize seed from room coordinates
    RoomSeed := (word(MazeRoomY) shl 8) or MazeRoomX;

    // Advance once before generating the first pillar
    RoomSeed := RoomSeed * 7 + SEED_CONST;
    
    // Iterate sequentially through all 8 pillars 
    for pillarIndex := 1 to 8 do
    begin
        // Apply the exact linear-congruential dual-step scrambling sequence
        RoomSeed := (RoomSeed * 7) + SEED_CONST;
        RoomSeed := (RoomSeed * 7) + SEED_CONST;

        // Pull out bits 8 and 9 (bits 1 & 2 of the upper 8 bits): (seed >> 8) & 3
        rand_dir := (RoomSeed shr 8) and 3;

        // Calculate the pillar's position in the 2x4 grid
        row := (pillarIndex - 1) shr 2;
        col := (pillarIndex - 1) and 3;

        { 4. Map the extraction bits directly to your engine directions }
        case rand_dir of
            0:  begin
                  chosen_dir := dirNorth;      
                  MazeWalls[row, col]   := MazeWalls[row, col] or MAZE_WALL_RIGHT;
                  MazeWalls[row, col+1] := MazeWalls[row, col+1] or MAZE_WALL_LEFT;
                end;
            1:  begin
                  chosen_dir := dirSouth;
                  MazeWalls[row+1, col]   := MazeWalls[row+1, col] or MAZE_WALL_RIGHT;
                  MazeWalls[row+1, col+1] := MazeWalls[row+1, col+1] or MAZE_WALL_LEFT;
                end;
            2:  begin
                  chosen_dir := dirEast;
                  MazeWalls[row, col+1]   := MazeWalls[row, col+1] or MAZE_WALL_DOWN;
                  MazeWalls[row+1, col+1] := MazeWalls[row+1, col+1] or MAZE_WALL_UP;
                end;
            3:  begin
                  chosen_dir := dirWest;
                  MazeWalls[row, col]   := MazeWalls[row, col] or MAZE_WALL_DOWN;
                  MazeWalls[row+1, col] := MazeWalls[row+1, col] or MAZE_WALL_UP;
                end;
        end;

        { 5. Blit the path directly onto your screen memory space }
        DrawPathFromPillar(pillarIndex, chosen_dir);
    end;

    // Restore ANTIC display DMA
    dmactl := SavedDMA; 
    sdmctl := SavedDMA; 

end;

end.
