{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_title.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Display the animated title screen and select the starting level.

    Responsibilities:
        - Scroll the Mode C logo palette with display list interrupts.
        - Animate the robot eye and match P0 to the selected level color.
        - Handle level selection, high scores and game start.

    Hardware:
        The logo and menu share gameplay screen RAM. Mode 6 uses the first
        64 glyphs of AtariSquare2.fnt in the shared HUD character buffer.
        The robot uses double-width P0 in single-line PMG memory.

    Dependencies:
        atari, b_pmg, bz_audio, bz_globals, bz_high_scores, title.rc (logo and font)

    Notes:
        The title shares display memory with gameplay. After the title loop
        returns, berzerk.pas calls game_init to restore the gameplay display,
        interrupt handler, player/missile graphics and HUD character set.
==============================================================================}

unit bz_title;

interface

procedure title_show;
procedure title_cycle_colors;

implementation

{$R title.rc}

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_high_scores,
    bz_speech;

// ============================================================================
// SECTION 1 - TITLE LAYOUT
// ============================================================================

const
    TITLE_COIN_IDLE_SECONDS = 30;
    TITLE_LOGO_SCREEN = VIDEO_RAM_ADDRESS;
    TITLE_LOGO_ROWS   = 64;
    TITLE_LOGO_BYTES  = 20;  // Mode C stores eight pixels per byte.
    TITLE_BITMAP_SIZE = TITLE_LOGO_ROWS * TITLE_LOGO_BYTES;
    TITLE_MENU_SCREEN = TITLE_LOGO_SCREEN + TITLE_BITMAP_SIZE;
    TITLE_MENU_WIDTH  = 20;
    TITLE_MENU_ROWS   = 4;

    TITLE_LOGO_MODE   = $0C;  // ANTIC C, 160 pixels per scanline
    TITLE_TEXT_MODE   = $06;  // ANTIC 6, 20 characters per row
    TITLE_COLOR_DELAY = 3;    // Vertical blanks per palette step
    TITLE_DMA         = $3A;  // Normal-width playfield and single-line player DMA
    START_MASK        = $01;  // CONSOL bit 0 is active low
    OPTION_MASK       = $04;
    FIRE_MASK         = $08;  // TRIG0 mapped above the three console bits

    // Center the 16 x 22 robot in the 40 scanlines below the logo.
    TITLE_ROBOT_X = 120;
    TITLE_ROBOT_Y = 40 + TITLE_LOGO_ROWS + (40 - 22) div 2;
    TITLE_EYE_DELAY = 4;
    RobotEye: array[0..5] of byte = (30, 78, 102, 114, 120, 126);

    // Mode 6 uses six bits for the glyph and two for its color.
    TITLE_FONT_BYTES = 64 * 8;

    MENU_KEY   = $40;  // COLPF1 highlights console buttons.
    MENU_LEVEL = $80;  // COLPF2 follows the robot color.
    MENU_TEXT  = $C0;  // COLPF3 stays white as the logo cycles.
    LEVEL_POS  = (TITLE_MENU_WIDTH - 8) div 2;  // Center "LEVEL 01".
    LEVEL_DIGITS = LEVEL_POS + 6;

var
    logoPhase: byte;
    titleTrigger: byte absolute $D010;
    robotLines: array[0..21] of byte
        absolute PMG_BASE_ADDRESS + PMG_OFFSET_P0 + TITLE_ROBOT_Y;
    titleMenu: array[0..TITLE_MENU_WIDTH * TITLE_MENU_ROWS - 1] of byte
        absolute TITLE_MENU_SCREEN;

// ============================================================================
// SECTION 2 - LOGO PALETTE
// ============================================================================

{------------------------------------------------------------------------------
    title_logo_dli

    Each interrupt sets the foreground for the next four logo lines.
    VCOUNT advances once per two scanlines. Subtracting the phase scrolls
    the gradient down without writing to the bitmap or changing the menu.
    Preserve A and X and leave Y untouched. The palette follows the jump
    so the interrupt cannot fall through into the color bytes.
------------------------------------------------------------------------------}
procedure title_logo_dli; assembler; interrupt;
asm {
    pha
    txa
    pha
    lda $D40B           ; VCOUNT
    sec
    sbc logoPhase
    and #$1F
    tax
    lda rainbow,x
    sta $D40A           ; WSYNC
    sta $D016           ; COLPF0
    pla
    tax
    pla
    jmp finished
rainbow
    .byte $38,$3A,$2A,$2C,$1C,$1E,$FC,$FA
    .byte $EA,$DA,$CA,$CC,$BC,$BA,$AA,$AC
    .byte $9C,$9A,$8A,$88,$78,$7A,$6A,$6C
    .byte $5C,$5A,$4A,$48,$46,$36,$38,$36
finished
};
end;

// ============================================================================
// SECTION 3 - DISPLAY SETUP
// ============================================================================

{------------------------------------------------------------------------------
    title_build_display_list

    After the standard 24 blank lines, the visible 192 scanlines contain
    an 8-line margin, 64 logo lines, 40 lines for the robot, four text rows
    separated by 8-line gaps, and a 24-line bottom margin.
------------------------------------------------------------------------------}
procedure title_build_display_list;
const
    // Four blank instructions, then the first logo row and its address.
    LogoHeader: array[0..6] of byte = (
        DL_BLANK8, DL_BLANK8, DL_BLANK8, DL_BLANK8 + DL_DLI,
        DL_LMS + TITLE_LOGO_MODE, Lo(TITLE_LOGO_SCREEN), Hi(TITLE_LOGO_SCREEN)
    );

    // After the logo, reserve the robot area and show four menu rows.
    // Each extra row needs one blank instruction and one text instruction.
    MenuBlock: array[0..13 + 2 * (TITLE_MENU_ROWS - 1)] of byte = (
        DL_BLANK8, DL_BLANK8, DL_BLANK8, DL_BLANK8, DL_BLANK8,
        DL_LMS + TITLE_TEXT_MODE, Lo(TITLE_MENU_SCREEN), Hi(TITLE_MENU_SCREEN),
        DL_BLANK8, TITLE_TEXT_MODE,
        DL_BLANK8, TITLE_TEXT_MODE,
        DL_BLANK8, TITLE_TEXT_MODE,
        DL_BLANK8, DL_BLANK8, DL_BLANK8,
        DL_JVB, Lo(DISPLAY_LIST_ADDRESS), Hi(DISPLAY_LIST_ADDRESS)
    );
    MENU_POS = SizeOf(LogoHeader) + TITLE_LOGO_ROWS - 1;
var
    pos: byte;
begin
    Move(LogoHeader, custom_dlist[0], SizeOf(LogoHeader));
    FillByte(@custom_dlist[SizeOf(LogoHeader)], TITLE_LOGO_ROWS - 1, TITLE_LOGO_MODE);

    // The last blank line primes the first color. Trigger again on logo
    // lines 3, 7, ... 59. The final group ends without a menu interrupt.
    pos := SizeOf(LogoHeader) + 2;
    while pos < MENU_POS - 1 do
    begin
        custom_dlist[pos] := TITLE_LOGO_MODE + DL_DLI;
        Inc(pos, 4);
    end;
    Move(MenuBlock, custom_dlist[MENU_POS], SizeOf(MenuBlock));
end;

{------------------------------------------------------------------------------
    title_draw_robot

    P0 doubles the width in hardware. Repeat each row twice for height.
    The second row starts on the last eye frame so the scan begins at zero.
------------------------------------------------------------------------------}
procedure title_draw_robot;
const
    Body: array[0..10] of byte = (60, 126, 255, 189, 189, 189, 60, 36, 36, 36, 102);
var
    i: byte;
begin
    PMG_sizep0 := 1;
    PMG_hpos0 := TITLE_ROBOT_X;
    for i := 0 to High(Body) do
    begin
        robotLines[i * 2] := Body[i];
        robotLines[i * 2 + 1] := Body[i];
    end;
end;

{------------------------------------------------------------------------------
    title_update_level

    Update only the two digits and the matching level and robot colors.
    Levels 01 through 14 need at most one subtraction.
------------------------------------------------------------------------------}
procedure title_update_level;
var
    digit: byte;
begin
    color2 := byte(RobotTypes[GameStartLevel - 1, ROBOT_TYPE_COLOR]);
    PMG_pcolr_S[0] := color2;
    titleMenu[LEVEL_DIGITS] := MENU_LEVEL or $10;
    digit := GameStartLevel;
    if digit >= 10 then
    begin
        Inc(titleMenu[LEVEL_DIGITS]);
        Dec(digit, 10);
    end;
    titleMenu[LEVEL_DIGITS + 1] := MENU_LEVEL or ($10 + digit);
end;

{------------------------------------------------------------------------------
    title_draw_menu

    Row 1 stays available for a future setting. The two control rows share
    the same button and action columns, with separate Mode 6 colors.
------------------------------------------------------------------------------}
procedure title_draw_menu;
const
    ACTION_COL = 8;

begin
    FillByte(@titleMenu, SizeOf(titleMenu), 0);
    color1 := COLOR_CYAN;
    color3 := COLOR_WHITE;
    mode6_text(TITLE_BITMAP_SIZE + LEVEL_POS, MENU_LEVEL, 'LEVEL');
    mode6_text(TITLE_BITMAP_SIZE + 2 * TITLE_MENU_WIDTH, MENU_KEY, 'OPTION');
    mode6_text(TITLE_BITMAP_SIZE + 2 * TITLE_MENU_WIDTH + ACTION_COL, MENU_TEXT, 'CHANGE LEVEL');
    mode6_text(TITLE_BITMAP_SIZE + 3 * TITLE_MENU_WIDTH, MENU_KEY, 'START');
    mode6_text(TITLE_BITMAP_SIZE + 3 * TITLE_MENU_WIDTH + ACTION_COL, MENU_TEXT, 'PLAY GAME');
    title_update_level;
end;

{------------------------------------------------------------------------------
    title_show

    Keep vertical blank active for the OS clock and color shadows. Disable
    gameplay display interrupts and DMA before reusing the playfield.
------------------------------------------------------------------------------}
procedure title_show;
begin
    NMIEN := $40;
    sdmctl := 0;
    dmactl := 0;

    // Clear any gameplay sound timers before the menu starts updating audio.
    init_audio;
    title_build_display_list;
    sdlstl := DISPLAY_LIST_ADDRESS;
    Move(Mem[TITLE_BITMAP_ADDRESS], screen_buffer[0], TITLE_BITMAP_SIZE);

    Move(Mem[TITLE_FONT_ADDRESS], Mem[HUD_CHARSET_ADDRESS], TITLE_FONT_BYTES);
    chbas := Hi(HUD_CHARSET_ADDRESS);
    chbase := Hi(HUD_CHARSET_ADDRESS);
    title_draw_menu;
    title_draw_robot;
    logoPhase := 0;
    color0 := COLOR_RED;
    color4 := COLOR_BLACK;

    // Let the OS enable the new display at the next vertical blank.
    VDSLST := word(@title_logo_dli);
    NMIEN := $C0;
    sdmctl := TITLE_DMA;
    play_coins_detected();
end;

// ============================================================================
// SECTION 4 - TITLE SCREEN LOOP
// ============================================================================

// Preserve active-low inputs so each button can be released independently.
function title_buttons: byte;
begin
    Result := (consol and (START_MASK or OPTION_MASK)) or
              ((titleTrigger and 1) shl 3);
end;

{------------------------------------------------------------------------------
    title_cycle_colors

    Poll once per vertical blank. A new OPTION press advances the level
    and plays the selection sound. START or joystick fire takes priority.
    The palette and eye advance on independent timers.

    On exit, silence the effects, disable the title DLI and DMA, and restore
    normal P0 width. Leave vertical blank enabled for game_init.
------------------------------------------------------------------------------}
procedure title_cycle_colors;
var
    ticks, eyeTicks, eyeFrame: byte;
    previous, current, pressed: byte;
    idle, timeout: word;
begin
    if palnts = 0 then timeout := 15 * 60 else timeout := 15 * 50;
    idle := 0;
    // Ignore buttons already down when the title first appears.
    previous := title_buttons;
    ticks := 0;
    eyeTicks := 0;
    eyeFrame := 0;
    repeat
        Pause(1);
        current := title_buttons;
        // Only preview with all controls released. Forward the input
        // that ended the preview to the normal title button handler.
        if current = (START_MASK or OPTION_MASK or FIRE_MASK) then
        begin
            Inc(idle);
            if idle = timeout then
            begin
                idle := 0;
                high_scores_show(false);
                current := title_buttons;
                title_show;
                eyeFrame := 0;
            end;
        end
        else idle := 0;
        pressed := previous and (not current);
        previous := current;

        // Treat title controls as activity for the Atari OS.
        if (pressed and (START_MASK or OPTION_MASK or FIRE_MASK)) <> 0 then
            atract := 0;

        // Break out of the loop if START or FIRE is pressed, indicating the player wants to proceed.
        if (pressed and (START_MASK or FIRE_MASK)) <> 0 then Break;

        // Handle OPTION press separately to cycle through game start levels.
        if (pressed and OPTION_MASK) <> 0 then
        begin
            if GameStartLevel >= ROBOT_TYPE_COUNT then
                GameStartLevel := 1
            else
                Inc(GameStartLevel);
            title_update_level;
            audio_play_sound(SND_ROBOT_DIE);
        end;
        audio_update;

        Inc(ticks);
        if ticks = TITLE_COLOR_DELAY then
        begin
            ticks := 0;
            Inc(logoPhase);
        end;

        // Only the two scanlines containing the eye change during the scan.
        Inc(eyeTicks);
        if eyeTicks = TITLE_EYE_DELAY then
        begin
            eyeTicks := 0;
            robotLines[2] := RobotEye[eyeFrame];
            robotLines[3] := robotLines[2];
            Inc(eyeFrame);
            if eyeFrame > High(RobotEye) then
                eyeFrame := 0;
        end;
    until false;
    
    audio_stop_sound;
    // Leave DMA off while game_init rebuilds the gameplay display list.
    NMIEN := $40;
    sdmctl := 0;
    dmactl := 0;
    PMG_sizep0 := 0;  // Gameplay uses P0 at normal width.
end;

end.
