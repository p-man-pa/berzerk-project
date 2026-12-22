{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_display.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Configure the gameplay display and signal the robot rendering window.

    Responsibilities:
        - Build the ANTIC display list and install the display list interrupt.
        - Clear the playfield and HUD and build the screen row lookup table.
        - Switch to HUD colors at the end of the playfield.

    Dependencies:
        atari and bz_globals supply registers, display constants and buffers.

    Gameplay memory map (inclusive):
        $9400-$97FF   Character set buffer shared with the title screen
        $9800-$9FFF   Player/missile graphics
        $A000-$A0CA   Display list allocation (203 bytes, 190 used)
        $A150-$AFFF   Mode E rows 0-93
        $B000-$BCCF   Mode E rows 94-175
        $BE00-$BE4F   Two 40-column HUD rows
        $BE50-$BFAF   176 screen row addresses, two bytes each
==============================================================================}

unit bz_display;

interface

uses
    atari,
    bz_globals;

const
    // ANTIC cannot advance the screen address across a 4 KB boundary.
    // At 40 bytes per row, exactly 94 rows fit from $A150 through $AFFF.
    DLIST_MAX_MODE_LINES = 176;
    DLIST_BANK1_LINES    = 94; // Mode E rows in first memory block
    DLIST_BANK2_LINES    = DLIST_MAX_MODE_LINES - DLIST_BANK1_LINES;

    // The second Load Memory Scan (LMS) instruction restarts at $B000.
    DLIST_BANK_OFFSET = DLIST_BANK1_LINES * SCREEN_BYTES_X;

var
    // game_draw clears this flag and waits for the next HUD transition.
    RobotRenderReady : byte = 0;

{$IFDEF DEBUG}
    // DebugFPS counts gameplay updates per 60 display interrupts.
    DebugFrameCount  : byte = 0;
    DebugUpdateCount : byte = 0;
    DebugFPS         : byte = 0;
{$ENDIF}

// ============================================================================
// PUBLIC DISPLAY API
// ============================================================================

procedure init_display;

implementation

// ============================================================================
// SECTION 1 - DISPLAY LIST INTERRUPT
// ============================================================================

{------------------------------------------------------------------------------
    display_dli

    The final Mode E row requests this interrupt. WSYNC aligns the color
    changes with the first HUD scanline. Keep the register writes before
    the render signal. Instruction timing here affects the color boundary.

    game_draw consumes the signal and calls robot_render outside the DLI.
    The handler uses only the accumulator and saves it across the interrupt.
------------------------------------------------------------------------------}
procedure display_dli; assembler; interrupt;
asm {
    pha

    lda $D40B          // VCOUNT
    cmp #$40
    bcc mazePalette

    // Wait for the scanline boundary before switching to the HUD palette.
    sta $D40A           // WSYNC

    // Use the same green for COLPF0, COLPF1 and COLPF2.
    lda #$C8
    sta $D016
    sta $D017
    sta $D018

    lda #$00
    sta $D01A           // COLBK - black HUD background

    // Signal robot rendering can begin
    lda #$01
    sta RobotRenderReady

    .ifdef BZ_DISPLAY.DEBUGFRAMECOUNT
    // This sample spans one second at 60 Hz and 1.2 seconds at 50 Hz.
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

    jmp dliDone

mazePalette
    sta $D40A       // Synchronize with first maze scanline

    lda $02C4
    sta $D016       // Restore robot color

    lda $02C5
    sta $D017       // Restore playfield color

    lda $02C6
    sta $D018       // Restore maze wall color

dliDone

    pla
};
end;

// ============================================================================
// SECTION 2 - GAMEPLAY DISPLAY SETUP
// ============================================================================

{------------------------------------------------------------------------------
    init_display

    Called by game_init at startup and after leaving the title screen.
    Build 24 blank scanlines, a 160 x 176 Mode E playfield and two Mode 4
    character rows of eight scanlines each. The final JVB instruction
    waits for vertical blank before restarting the list.

    The two playfield blocks are contiguous in CPU memory, so the row
    lookup table uses a single stride across the LMS boundary.
------------------------------------------------------------------------------}
procedure init_display;
var
    i, j: byte;
    r   : byte;
begin

    // Request DMA shutdown through the OS shadow for the next vertical blank.
    sdmctl := $00;

    // ---------------------------------------------------------
    // TOP BORDER - 24 blank scanlines
    // ---------------------------------------------------------

    i := 0;

    custom_dlist[i] := DL_BLANK8; Inc(i);
    custom_dlist[i] := DL_BLANK8; Inc(i);
    custom_dlist[i] := DL_BLANK8 + DL_DLI; Inc(i);

    // ---------------------------------------------------------
    // FIRST ANTIC MODE E BLOCK
    // ---------------------------------------------------------

    // The LMS instruction also displays the first row of this block.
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

    // Reload the address at the 4 KB boundary instead of wrapping to $A000.
    custom_dlist[i] := DL_LMS + DL_MODE_E; Inc(i);
    custom_dlist[i] := lo(VIDEO_RAM_ADDRESS + DLIST_BANK_OFFSET); Inc(i);
    custom_dlist[i] := hi(VIDEO_RAM_ADDRESS + DLIST_BANK_OFFSET); Inc(i);

    // Add remaining Mode E instructions
    for j := 1 to DLIST_BANK2_LINES - 1 do
    begin
        // Only the last playfield row (index 175) requests the HUD interrupt.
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

    // JVB waits for vertical blank before returning to the first blank line.
    custom_dlist[i] := DL_JVB; Inc(i);
    custom_dlist[i] := lo(word(@custom_dlist)); Inc(i);
    custom_dlist[i] := hi(word(@custom_dlist)); Inc(i);

    // ---------------------------------------------------------
    // INITIALIZE DISPLAY MEMORY
    // ---------------------------------------------------------

    // Set the OS display list shadow and the playfield base address.
    sdlstl := DISPLAY_LIST_ADDRESS;
    savmsc := VIDEO_RAM_ADDRESS;

    // Clear the screen buffer
    FillByte(@screen_buffer, SizeOf(screen_buffer), 0);

    // Clear the HUD area
    FillChar(@hud_buffer, SizeOf(hud_buffer), 0);

    // Cache row starts so drawing routines can index by Y without multiplying.
    for r := 0 to DLIST_MAX_MODE_LINES - 1 do
        ScreenRowAddresses[r] := VIDEO_RAM_ADDRESS + (word(r) * SCREEN_BYTES_X);

    // ---------------------------------------------------------
    // ENABLE DISPLAY AND DLI
    // ---------------------------------------------------------

    // Keep vertical blank interrupts enabled while replacing the DLI vector.
    NMIEN := $40;

    // Install our custom DLI handler
    VDSLST := word(@display_dli);

    // Discard any render signal left over from the previous display.
    RobotRenderReady := 0;

    // Request normal-width playfield DMA through the OS shadow.
    sdmctl := $22;

    // Enable DLI and VBI interrupts
    NMIEN := $C0;

    // Set the gameplay color shadows. The DLI writes HUD colors directly to GTIA.
    color0 := COLOR_YELLOW;  // Robots
    color1 := COLOR_WHITE;
    color2 := COLOR_BLUE;    // Maze walls
    color3 := COLOR_GREEN;
    color4 := COLOR_BLACK;   // Background

end;

end.
