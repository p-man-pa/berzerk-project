{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_maze.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Builds and draws a repeatable maze from its world coordinates.

    Responsibilities:
        - Draw the outer border, four exits and eight interior pillars.
        - Choose one wall direction per pillar and record both sides.
        - Map playfield coordinates to cells for the player and robots.

    Dependencies:
        atari, bz_globals

    Arcade maze generator reference (Robotron 2084 Guidebook):
    https://web.archive.org/web/20200129074858/http://www.robotron2084guidebook.com/home/games/berzerk/mazegenerator/code/
==============================================================================}
unit bz_maze;

interface

uses
    atari,
    bz_globals;

const
    
  // ============================================================
  // MAZE COLORS
  // ============================================================

  // MazeDrawWall reads the low two bits. Use $55 and $AA to distinguish
  // pillars and borders when checking wall alignment.
  MAZE_COLOR        = $FF; // Interior walls
  MAZE_PILLAR_COLOR = $FF; // Pillars
  MAZE_WALL_COLOR   = $FF; // Outer border
  
  // ============================================================
  // MAZE DIMENSIONS
  // ============================================================
  
  MAZE_WALL_WIDTH   = 2;    // Width in pixels of vertical walls
  MAZE_WALL_HEIGHT  = 3;    // Height in pixels of horizontal walls

  // Each maze contains 15 cells. The ROOM constants describe this local grid.
  MAZE_ROOM_SIZE_X  = 5;    // Columns
  MAZE_ROOM_SIZE_Y  = 3;    // Rows
  
  MAZE_ROOM_START_X = MAZE_WALL_WIDTH;  // First pixel inside the left border
  MAZE_ROOM_START_Y = MAZE_WALL_HEIGHT; // First scanline below the top border
  
  MAZE_ROOM_OFFSET_X = MAZE_WIDTH  div MAZE_ROOM_SIZE_X; // Pixels per column
  MAZE_ROOM_OFFSET_Y = MAZE_HEIGHT div MAZE_ROOM_SIZE_Y; // Scanlines per row

  // ============================================================
  // WALL POSITIONS
  // ============================================================

  // Combine these bits to record the blocked edges of a cell.
  MAZE_WALL_LEFT      = 1;
  MAZE_WALL_RIGHT     = 2;
  MAZE_WALL_UP        = 4;
  MAZE_WALL_DOWN      = 8;

  // First vertical wall position. Remaining walls are spaced
  // MAZE_ROOM_OFFSET_X pixels apart.
  MAZE_VWALL_1_X = MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH div 2);

  // Horizontal interior wall positions
  MAZE_HWALL_1_Y = MAZE_ROOM_OFFSET_Y;
  MAZE_HWALL_2_Y = MAZE_ROOM_OFFSET_Y * 2;

var  

  // ============================================================
  // MAZE STATE
  // ============================================================
  
  MazeRoomX : byte = 0;     // World X coordinate (seed low byte)
  MazeRoomY : byte = 0;     // World Y coordinate (seed high byte)
  
  // ============================================================
  // MAZE COLLISION DATA
  // ============================================================
  
  // MazeWalls[row, column] records all four outer edges as blocked, even
  // where the screen border has exits. Interior walls mark both adjacent cells.
  MazeWalls : array[0..MAZE_ROOM_SIZE_Y-1, 0..MAZE_ROOM_SIZE_X-1] of byte; 

  // ============================================================
  // PUBLIC PROCEDURES AND FUNCTIONS
  // ============================================================
  
  procedure GenerateMaze;
  function maze_get_room_index(x, y: byte): byte;

implementation

// ============================================================================
//
//  MAZE DRAWING FUNCTIONS
//
// ============================================================================

{------------------------------------------------------------------------------
    MazeDrawWall

    Draw one wall segment or pillar in ANTIC Mode E. Supply the top-left
    playfield position, width in pixels and height in scanlines. The caller
    keeps the segment inside the playfield. Draw down one byte column at
    a time so every scanline in that column shares the same edge mask.
------------------------------------------------------------------------------}
procedure MazeDrawWall(x, y, width, height, color: byte);
const
    // Select pixels from the left edge onward or through the right edge.
    LEFT_MASK    : array[0..3] of byte = ($FF, $3F, $0F, $03);
    RIGHT_MASK   : array[0..3] of byte = ($C0, $F0, $FC, $FF);
    // Repeat each color across all four pixel positions.
    PIXEL_COLORS : array[0..3] of byte = ($00, $55, $AA, $FF);
var
    remaining, colorBits, byteIndex: byte;
    firstByte, lastByte, leftBits, rightBits: byte;
    mask, pixelColor: byte;
    row_ptr: PByte;
    startRow: word;
begin
    if (width = 0) or (height = 0) then Exit;

    pixelColor := PIXEL_COLORS[color and $03];

    // Use the inclusive last pixel to select the right edge mask.
    firstByte := x shr 2;
    leftBits := LEFT_MASK[x and 3];
    lastByte := x + width - 1;
    rightBits := RIGHT_MASK[lastByte and 3];
    lastByte := lastByte shr 2;

    startRow := ScreenRowAddresses[y];
    mask := leftBits;
    for byteIndex := firstByte to lastByte do
    begin
        // When both edges share a byte, only their overlap is painted.
        if byteIndex = lastByte then mask := mask and rightBits;
        colorBits := pixelColor and mask;
        mask := not mask;

        // Consecutive playfield scanlines are SCREEN_BYTES_X bytes apart.
        row_ptr := pointer(startRow + byteIndex);
        remaining := height;
        repeat
            row_ptr^ := (row_ptr^ and mask) or colorBits;
            Inc(row_ptr, SCREEN_BYTES_X);
            Dec(remaining);
        until remaining = 0;

        // Subsequent columns start with all four pixels selected.
        mask := $FF;
    end;
end;

// ============================================================================
//
//  MAZE LOOKUP / COLLISION FUNCTIONS
//
// ============================================================================

{------------------------------------------------------------------------------
    maze_get_room_index

    Map a playfield point to a zero-based cell index. Cells run left to
    right across each row (0-4, 5-9, 10-14). Callers supply the player or
    robot center in playfield coordinates. This routine does no clipping.
------------------------------------------------------------------------------}
function maze_get_room_index(x, y: byte): byte;
var
    rowOffset: byte;
begin
    // Two comparisons select the row without dividing Y.
    if y < MAZE_ROOM_OFFSET_Y then
        rowOffset := 0
    else if y < (MAZE_ROOM_OFFSET_Y * 2) then
        rowOffset := MAZE_ROOM_SIZE_X
    else
        rowOffset := MAZE_ROOM_SIZE_X * 2;

    Result := rowOffset + (x div MAZE_ROOM_OFFSET_X);
end;

// ============================================================================
//
//  MAZE GENERATION FUNCTIONS
//
// ============================================================================

{------------------------------------------------------------------------------
    DrawHorizontalBars

    Draw the top or bottom border at Y. Inset the exit by half a wall
    width on each side of the center column.
------------------------------------------------------------------------------}
procedure DrawHorizontalBars(y: byte);
const
    OPENING_X = (MAZE_ROOM_SIZE_X div 2) * MAZE_ROOM_OFFSET_X +
                (MAZE_WALL_WIDTH div 2);
    RIGHT_X   = OPENING_X + (MAZE_ROOM_OFFSET_X - MAZE_WALL_WIDTH);
begin
    MazeDrawWall(0, y, OPENING_X, MAZE_WALL_HEIGHT, MAZE_WALL_COLOR);
    MazeDrawWall(RIGHT_X, y, MAZE_WIDTH - RIGHT_X,
                 MAZE_WALL_HEIGHT, MAZE_WALL_COLOR);
end;

{------------------------------------------------------------------------------
    DrawVerticalSidebars

    Draw the left or right border at X. Stop short of the corners already
    covered by the horizontal borders and leave the middle row open.
------------------------------------------------------------------------------}
procedure DrawVerticalSidebars(x: byte);
const
    BOTTOM_Y = MAZE_ROOM_OFFSET_Y * 2;
begin
    MazeDrawWall(x, MAZE_WALL_HEIGHT, MAZE_WALL_WIDTH,
                 MAZE_ROOM_OFFSET_Y, MAZE_WALL_COLOR);
    MazeDrawWall(x, BOTTOM_Y, MAZE_WALL_WIDTH,
                 MAZE_HEIGHT - MAZE_WALL_HEIGHT - BOTTOM_Y, MAZE_WALL_COLOR);
end;

{------------------------------------------------------------------------------
    DrawPillarAndWall

    Draw one pillar and extend its wall to the next pillar or maze border.
    GenerateMaze supplies the same zero-based row and column used to set
    the collision flags. The wall stops short of the pillar pixels so the
    pillar can use a separate color.
------------------------------------------------------------------------------}
procedure DrawPillarAndWall(row, col: byte; dir: TDirection);
const
    // Clear distance between neighboring pillars.
    GAP_X = MAZE_ROOM_OFFSET_X - MAZE_WALL_WIDTH;
    GAP_Y = MAZE_ROOM_OFFSET_Y - MAZE_WALL_HEIGHT;
var
    x, y, wallWidth, wallHeight: byte;
begin
    // Center the pillar on the column boundary.
    x := (col + 1) * MAZE_ROOM_OFFSET_X - (MAZE_WALL_WIDTH div 2);
    y := (row + 1) * MAZE_ROOM_OFFSET_Y;
    MazeDrawWall(x, y, MAZE_WALL_WIDTH, MAZE_WALL_HEIGHT, MAZE_PILLAR_COLOR);

    // Extend one dimension and keep the other at the pillar thickness.
    // At the outer edges, stop at the inside face of the border.
    wallWidth := MAZE_WALL_WIDTH;
    wallHeight := MAZE_WALL_HEIGHT;
    case dir of

        dirUp:
        begin
            wallHeight := GAP_Y;
            Dec(y, GAP_Y);
        end;

        dirDown:
        begin
            Inc(y, MAZE_WALL_HEIGHT);
            if row = MAZE_ROOM_SIZE_Y - 2 then
                wallHeight := MAZE_HEIGHT - MAZE_WALL_HEIGHT - y
            else
                wallHeight := GAP_Y;
        end;

        dirRight:
        begin
            Inc(x, MAZE_WALL_WIDTH);
            if col = MAZE_ROOM_SIZE_X - 2 then
                wallWidth := MAZE_WIDTH - MAZE_WALL_WIDTH - x
            else
                wallWidth := GAP_X;
        end;

        dirLeft:
        begin
            if col = 0 then
                wallWidth := x - MAZE_WALL_WIDTH
            else
                wallWidth := GAP_X;
            Dec(x, wallWidth);
        end;
    end;

    MazeDrawWall(x, y, wallWidth, wallHeight, MAZE_COLOR);
end;

{------------------------------------------------------------------------------
    GenerateMaze

    Rebuild the playfield and MazeWalls for the current world coordinates.
    Visit the top four pillars from left to right, then the bottom four.
    The seed sequence and traversal order determine which direction each
    wall extends, so returning to the same coordinates restores the layout.
------------------------------------------------------------------------------}
procedure GenerateMaze;
const
    SEED_CONST = $3153; 
var
    RoomSeed    : word;
    pillarIndex : byte;
    rand_dir    : byte;
    col, row    : byte;
    wallRow, wallCol : byte;
    SavedDMA    : byte;
begin

    // Disable both ANTIC DMA and its OS shadow while rebuilding the display.
    SavedDMA := sdmctl;
    dmactl    := $00;
    sdmctl    := $00;

    // Clear the previous maze and its collision flags.
    FillChar(@screen_buffer, SizeOf(screen_buffer), 0);
    FillChar(MazeWalls, SizeOf(MazeWalls), 0);

    // Mark the entire perimeter, including the four visible exits.
    for col := 0 to 4 do begin
        MazeWalls[0, col] := MAZE_WALL_UP;
        MazeWalls[2, col] := MAZE_WALL_DOWN;
    end;
    
    // Preserve the horizontal flags at the four corners.
    for row := 0 to 2 do begin
        MazeWalls[row, 0] := MazeWalls[row, 0] or MAZE_WALL_LEFT;
        MazeWalls[row, 4] := MazeWalls[row, 4] or MAZE_WALL_RIGHT;
    end;
    
    // Only the drawn border leaves gaps for the player to exit.
    DrawHorizontalBars(0);
    DrawHorizontalBars(MAZE_HEIGHT - MAZE_WALL_HEIGHT);
    DrawVerticalSidebars(0);
    DrawVerticalSidebars(MAZE_WIDTH - MAZE_WALL_WIDTH);

    // Pack the world coordinates into the starting seed.
    RoomSeed := (word(MazeRoomY) shl 8) or MazeRoomX;

    // Advance once here and twice per pillar. The first direction uses step 3.
    RoomSeed := RoomSeed * 7 + SEED_CONST;
    
    for pillarIndex := 0 to 7 do
    begin
        RoomSeed := (RoomSeed * 7) + SEED_CONST;
        RoomSeed := (RoomSeed * 7) + SEED_CONST;

        // Bits 8 and 9 select up (0), down (1), right (2) or left (3).
        rand_dir := (RoomSeed shr 8) and 3;

        // Calculate the pillar's position in the 2x4 grid
        row := pillarIndex shr 2;
        col := pillarIndex and 3;

        // Vertical walls separate the cells to the left and right.
        if rand_dir < 2 then
        begin
            wallRow := row + rand_dir;
            MazeWalls[wallRow, col] := MazeWalls[wallRow, col] or MAZE_WALL_RIGHT;
            MazeWalls[wallRow, col+1] := MazeWalls[wallRow, col+1] or MAZE_WALL_LEFT;
        end
        else
        begin
            // Horizontal walls separate the cells above and below.
            wallCol := col;
            if rand_dir = 2 then Inc(wallCol);
            MazeWalls[row, wallCol] := MazeWalls[row, wallCol] or MAZE_WALL_DOWN;
            MazeWalls[row+1, wallCol] := MazeWalls[row+1, wallCol] or MAZE_WALL_UP;
        end;

        DrawPillarAndWall(row, col, TDirection(rand_dir));
    end;

    // Restore the saved DMA setting in ANTIC and its OS shadow.
    dmactl := SavedDMA; 
    sdmctl := SavedDMA; 

end;

end.
