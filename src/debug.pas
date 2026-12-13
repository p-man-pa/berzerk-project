unit debug;

{ Debug drawing helpers for the Berzerk custom ANTIC Mode E bitmap.
  Coordinates are bitmap coordinates (0..159, 0..191), not PMG coordinates.
  This unit writes directly to the two video RAM banks and does not use Graph.

  IMPORTANT: Adjust DEBUG_BANK1_LINES if your active display list uses
  a different number of Mode E scanlines in the first bank.
}

interface

uses
    bz_globals,
    bz_maze;

const
  DEBUG_SCREEN_WIDTH = MAZE_WIDTH;
  DEBUG_SCREEN_HEIGHT = MAZE_HEIGHT;
  DEBUG_ROBOT_WIDTH = ROBOT_WIDTH;
  DEBUG_ROBOT_HEIGHT = ROBOT_HEIGHT;

procedure debug_put_pixel(x, y, color: Byte);
procedure debug_draw_box(x, y, width, height, color: Byte);
procedure debug_robot_box(x, y: Byte);
procedure debug_draw_room_bounds;

implementation

{------------------------------------------------------------------------------
    debug_put_pixel

    Draws a single pixel in ANTIC Mode E.

    Uses ScreenRowAddresses to locate the correct screen row,
    including the transition between video memory banks.

    Coordinates are bitmap coordinates.
    Color is a 2-bit pixel value (0..3).
------------------------------------------------------------------------------}
procedure debug_put_pixel(x, y, color: Byte);
var
    addr     : Word;
    shift    : Byte;
    mask     : Byte;
    pixelPtr : ^Byte;
begin
    // Validate coordinates
    if (x >= MAZE_WIDTH) or
   (y >= MAZE_HEIGHT) or
   (y >= DEBUG_SCREEN_HEIGHT) then Exit;

    // Calculate the address using the existing screen row table
    addr := ScreenRowAddresses[y] + (x shr 2);

    // Calculate pixel position within the byte
    shift := (3 - (x and 3)) shl 1;

    // Create mask for the selected pixel
    mask := $03 shl shift;

    // Get the screen memory address
    pixelPtr := Pointer(addr);

    // Update only the selected pixel
    pixelPtr^ :=
        (pixelPtr^ and not mask) or
        ((color and $03) shl shift);
end;

{ Box includes its top-left and bottom-right pixels. }
procedure debug_draw_box(x, y, width, height, color: Byte);
var
  i: Word;
  rightX, bottomY: Word;
begin
  if (width = 0) or (height = 0) then Exit;

  rightX := Word(x) + width - 1;
  bottomY := Word(y) + height - 1;

  for i := x to rightX do
  begin
    if (i < DEBUG_SCREEN_WIDTH) and (y < DEBUG_SCREEN_HEIGHT) then
      debug_put_pixel(Byte(i), y, color);
    if (i < DEBUG_SCREEN_WIDTH) and (bottomY < DEBUG_SCREEN_HEIGHT) then
      debug_put_pixel(Byte(i), Byte(bottomY), color);
  end;

  for i := y to bottomY do
  begin
    if (x < DEBUG_SCREEN_WIDTH) and (i < DEBUG_SCREEN_HEIGHT) then
      debug_put_pixel(x, Byte(i), color);
    if (rightX < DEBUG_SCREEN_WIDTH) and (i < DEBUG_SCREEN_HEIGHT) then
      debug_put_pixel(Byte(rightX), Byte(i), color);
  end;
end;

{ x,y must be the robot's top-left *bitmap* coordinates. }
procedure debug_robot_box(x, y: Byte);
begin
  debug_draw_box(x, y, DEBUG_ROBOT_WIDTH, DEBUG_ROBOT_HEIGHT, 3);
end;

{------------------------------------------------------------------------------
    debug_draw_room_bounds

    Draws the valid robot spawning area for all 15 maze rooms.
------------------------------------------------------------------------------}
procedure debug_draw_room_bounds;
var
    row, col : byte;
    x1, y1   : word;
    x2, y2   : word;
    halfWall : byte;
begin
    halfWall := MAZE_WALL_WIDTH div 2;

    for row := 0 to MAZE_ROOM_SIZE_Y - 1 do
    begin
        for col := 0 to MAZE_ROOM_SIZE_X - 1 do
        begin

            // ---------------------------------------------
            // LEFT BOUNDARY
            // ---------------------------------------------

            if col = 0 then
                x1 := MAZE_WALL_WIDTH
            else
                x1 := col * MAZE_ROOM_OFFSET_X + MAZE_WALL_WIDTH - halfWall;

            // ---------------------------------------------
            // RIGHT BOUNDARY
            // ---------------------------------------------

            if col = MAZE_ROOM_SIZE_X - 1 then
                x2 := MAZE_WIDTH - MAZE_WALL_WIDTH - 1
            else
                x2 := (col + 1) * MAZE_ROOM_OFFSET_X - halfWall - 1;

            // ---------------------------------------------
            // TOP BOUNDARY
            // ---------------------------------------------

            if row = 0 then
                y1 := MAZE_WALL_HEIGHT
            else
                y1 := row * MAZE_ROOM_OFFSET_Y + MAZE_WALL_HEIGHT;

            // ---------------------------------------------
            // BOTTOM BOUNDARY
            // ---------------------------------------------

            if row = MAZE_ROOM_SIZE_Y - 1 then
                y2 := MAZE_HEIGHT - MAZE_WALL_HEIGHT - 1
            else
                y2 := (row + 1) * MAZE_ROOM_OFFSET_Y - 1;

            // Draw the interior rectangle
            debug_draw_box(x1, y1, x2 - x1 + 1, y2 - y1 + 1, 2);

        end;
    end;
end;

end.
