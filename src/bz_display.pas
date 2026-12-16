unit bz_display;

interface

uses
    atari,
    bz_globals;

const
    
    // ============================================================
    // ANTIC DISPLAY LIST CONFIGURATION
    // ============================================================
    DLIST_MAX_MODE_LINES = 176;
    DLIST_BANK1_LINES    = 94; // Mode E rows in first memory block
    DLIST_BANK2_LINES    = DLIST_MAX_MODE_LINES - DLIST_BANK1_LINES;
    
    // Starting offset of second screen memory block
    DLIST_BANK_OFFSET = DLIST_BANK1_LINES * SCREEN_BYTES_X;

var
    RobotRenderReady : byte = 0;

{$IFDEF DEBUG}
    // Temporary FPS debugging
    DebugFrameCount  : byte = 0;
    DebugUpdateCount : byte = 0;
    DebugFPS         : byte = 0;    
{$ENDIF}

// ============================================================
// PUBLIC PROCEDURES
// ============================================================

procedure init_display;

implementation

{------------------------------------------------------------------------------
    display_dli

    Called by ANTIC near the end of the visible frame.

    Signals that robot XOR rendering may begin.

    The DLI does not draw anything.
------------------------------------------------------------------------------}
procedure display_dli; assembler; interrupt;
asm {
    pha

    // Wait for the next scanline (start of HUD)
    sta $D40A           // WSYNC

    // Set HUD foreground to green
//    lda #$0E
//    sta $D017           // COLPF1

    // Set HUD background to black
//    lda #$00
//    sta $D018           // COLPF2

    lda #$C8
    sta $D016

    lda #$C8
    sta $D017

    lda #$C8
    sta $D018

    lda #$00
    sta $D01A

    // Signal robot rendering can begin
    lda #$01
    sta RobotRenderReady

    .ifdef BZ_DISPLAY.DEBUGFRAMECOUNT
    // Sample gameplay updates every 60 display frames.
    inc DebugFrameCount
    lda DebugFrameCount
    cmp #60
    bcc fpsDone
    lda DebugUpdateCount
    sta DebugFPS
    lda #0
    sta DebugFrameCount
    sta DebugUpdateCount
fpsDone
    .endif
    pla
};
end;

{------------------------------------------------------------------------------
    init_display

    Initializes the Atari ANTIC display system using a custom display list.

    Display Configuration:
      - ANTIC Mode E (160x192, 4 colors)
      - 24 blank scanlines at the top of the display
      - Screen memory divided into two LMS blocks
      - Display list loops continuously using DL_JVB

    Initialization:
      1. Disable ANTIC display DMA.
      2. Construct the custom display list.
      3. Configure display list and screen memory addresses.
      4. Clear screen memory.
      5. Precalculate screen row addresses.
      6. Enable ANTIC display DMA.

    ScreenRowAddresses[]:
      Contains the starting address of each screen row.
      Used by maze rendering and other graphics routines to avoid
      repeated address calculations.

    Called once during game initialization.
------------------------------------------------------------------------------}
procedure init_display;
var
    i, j: byte;
    r   : byte;
begin   
    
    // Disable display DMA while configuring ANTIC
    sdmctl := $00;

    // ---------------------------------------------------------
    // TOP BORDER - 24 blank scanlines
    // ---------------------------------------------------------
    
    i := 0;

    custom_dlist[i] := DL_BLANK8; Inc(i);
    custom_dlist[i] := DL_BLANK8; Inc(i);
    custom_dlist[i] := DL_BLANK8; Inc(i);

    // ---------------------------------------------------------
    // FIRST ANTIC MODE E BLOCK
    // ---------------------------------------------------------
    
    // Set the starting screen memory address
    custom_dlist[i] := DL_LMS + DL_MODE_E; Inc(i);
    custom_dlist[i] := lo(VIDEO_RAM_ADDRESS); Inc(i);
    custom_dlist[i] := hi(VIDEO_RAM_ADDRESS); Inc(i);

    // Add remaining Mode E instructions
    for j := 1 to DLIST_BANK1_LINES - 1  do
    begin
        custom_dlist[i] := DL_MODE_E; 
        Inc(i);
    end;

    // ---------------------------------------------------------
    // SECOND ANTIC MODE E BLOCK
    // ---------------------------------------------------------
    
    // Set the starting screen memory address
    custom_dlist[i] := DL_LMS + DL_MODE_E; Inc(i);
    custom_dlist[i] := lo(VIDEO_RAM_ADDRESS + DLIST_BANK_OFFSET); Inc(i);
    custom_dlist[i] := hi(VIDEO_RAM_ADDRESS + DLIST_BANK_OFFSET); Inc(i);
    
    // Add remaining Mode E instructions
    for j := 1 to DLIST_BANK2_LINES - 1 do
    begin
        // Trigger DLI at screen row 176, Physical scanline = 24 + 176 = 200
        if j = (DLIST_BANK2_LINES - 1) then
            custom_dlist[i] := DL_MODE_E + DL_DLI
        else
            custom_dlist[i] := DL_MODE_E;
        Inc(i);
    end;
   
    // ---------------------------------------------------------
    // THIRD BLOCK - HUD AREA
    // ---------------------------------------------------------
    
    // First scoreboard row - 8 scanlines
    custom_dlist[i] := DL_LMS + DL_MODE_4; Inc(i);
    custom_dlist[i] := lo(HUD_SCREEN_ADDRESS); Inc(i);
    custom_dlist[i] := hi(HUD_SCREEN_ADDRESS); Inc(i);

    // Second scoreboard row - 8 scanlines
    custom_dlist[i] := DL_MODE_4; Inc(i);
    
    // ---------------------------------------------------------
    // DISPLAY LIST LOOP
    // ---------------------------------------------------------
    
    // Jump back to the beginning of the display list
    custom_dlist[i] := DL_JVB; Inc(i);
    custom_dlist[i] := lo(word(@custom_dlist)); Inc(i);
    custom_dlist[i] := hi(word(@custom_dlist)); Inc(i);

    // ---------------------------------------------------------
    // INITIALIZE DISPLAY MEMORY
    // ---------------------------------------------------------
    
    // Set ANTIC display list and screen memory addresses
    sdlstl := DISPLAY_LIST_ADDRESS;
    savmsc := VIDEO_RAM_ADDRESS;
    
    // Clear the screen buffer
    FillByte(@screen_buffer, SizeOf(screen_buffer), 0);

    // Clear the HUD area
    FillChar(@hud_buffer, SizeOf(hud_buffer), 0);

    // Precalculate screen row addresses
    for r := 0 to DLIST_MAX_MODE_LINES - 1 do
        ScreenRowAddresses[r] := VIDEO_RAM_ADDRESS + (word(r) * SCREEN_BYTES_X);

    // ---------------------------------------------------------
    // ENABLE DISPLAY AND DLI
    // ---------------------------------------------------------

    // Disable DLI while configuring the interrupt vector
    NMIEN := $40;

    // Install our custom DLI handler
    VDSLST := word(@display_dli);

    // Initialize synchronization flag
    RobotRenderReady := 0;
    
    // Enable normal playfield DMA
    sdmctl := $22;

    // Enable DLI and VBI interrupts
    NMIEN := $C0;

    // initialize default playfield
    color0 := COLOR_YELLOW;  // robots $FC = Yellow
    color1 := COLOR_BLACK;  // Default $CA
    color2 := COLOR_BLUE;  // walls $83 = Blue
    color3 := COLOR_BLACK;  // Default $46
    color4 := COLOR_BLACK;  // background

    color1  := COLOR_WHITE;  // White
    color3  := COLOR_GREEN;  // Green
   
end;

end.
