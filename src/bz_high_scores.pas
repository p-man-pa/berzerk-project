{==============================================================================
    BERZERK - Atari 8 - bit

    File        : bz_high_scores.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8 - bit / MOS 6502

    Description:
        Maintain the ten highest completed game scores for the current session.

    Responsibilities:
        - Clear the table at program startup and insert qualifying scores.
        - Collect three initials using the joystick and fire button.
        - Display ranked scores, initials and final player levels.
        - Show the table after game over or during the title idle sequence.

    Dependencies:
        atari, b_pmg, bz_globals, bz_audio
        high_score_font.inc supplies the Mode 4 digits and letters.

    Hardware:
        The table occupies 80 bytes at $BFB0-$BFFF. Both screens reuse the
        gameplay display list, playfield memory and character set at $9400.
        Initials entry uses ANTIC Mode 6. The score table combines Mode 6
        headings and footer with ten Mode 4 rows for colored text and numbers.

    Notes:
        Scores survive new games until the program restarts. The title
        preview reads the table without inserting a score. title_show
        restores the animated title display when the score screen returns.
==============================================================================}

unit bz_high_scores;

interface

// ============================================================================
// PUBLIC HIGH SCORE API
// ============================================================================

procedure high_scores_init;
procedure high_scores_show(gameOver: boolean);
procedure mode6_text(pos: word; ink: byte; const caption: string);

implementation

uses
    atari,
    b_pmg,
    bz_globals,
    bz_audio;

// ============================================================================
// SECTION 1 - TABLE STORAGE AND DISPLAY CONSTANTS
// ============================================================================

const
    COUNT = 10;  // Maximum number of ranked entries
    WIDTH = 20;  // Characters per Mode 6 row

    // Two Mode 6 header rows, ten 40-character Mode 4 rows and a divider.
    FOOTER = 3 * WIDTH + COUNT * 40;

    // Mode 6 screen code bits 6 and 7 select the playfield color.
    CYAN_INK  = $40;
    GOLD_INK  = $80;
    WHITE_INK = $C0;

    // Mode 6 screen codes for the first and last uppercase letters.
    LETTER_A = 33;
    LETTER_Z = 58;

var
    // Parallel arrays share one contiguous 80-byte block between the
    // playfield row addresses and title logo. A rank indexes all three.
    scores   : array[0..COUNT - 1] of cardinal absolute HIGH_SCORE_ADDRESS;               // 40 bytes
    levels   : array[0..COUNT - 1] of byte absolute HIGH_SCORE_ADDRESS + 4 * COUNT;       // 10 bytes
    initials : array[0..3 * COUNT - 1] of byte absolute HIGH_SCORE_ADDRESS + 5 * COUNT;   // 30 bytes

    direction : byte absolute $0278;  // Active-low joystick 0 shadow
    trigger   : byte absolute $D010;  // Active-low joystick 0 fire button

// ============================================================================
// SECTION 2 - SCORE TABLE MANAGEMENT
// ============================================================================

{------------------------------------------------------------------------------
    high_scores_init

    Clear the entire session table at program startup. Each score of zero
    marks an unused entry. Do not call this when starting a new game.
------------------------------------------------------------------------------}
procedure high_scores_init;
begin
    FillByte(@scores, SizeOf(scores) + SizeOf(levels) + SizeOf(initials), 0);
end;

{------------------------------------------------------------------------------
    insert_score

    Find the new score position by scanning from the bottom of the table.
    Shift lower scores, levels and initials together to make room. Existing
    equal scores retain priority, and a zero score cannot fill an empty slot.

    Return the new zero-based rank, or COUNT when the score does not qualify.
    Initialize the three initials to A before the entry screen opens.
------------------------------------------------------------------------------}
function insert_score: byte;
var
    i, j: byte;
begin
    i := COUNT;
    while i > 0 do
    begin
        if Player.score <= scores[i - 1] then Break;
        if i < COUNT then
        begin
            scores[i] := scores[i - 1];
            levels[i] := levels[i - 1];
            j := i * 3;
            Move(initials[j - 3], initials[j], 3);
        end;
        Dec(i);
    end;
    if i < COUNT then
    begin
        scores[i] := Player.score;
        levels[i] := Player.level;
        FillByte(@initials[i * 3], 3, LETTER_A);
    end;
    Result := i;
end;

// ============================================================================
// SECTION 3 - SHARED TEXT AND NUMBER DRAWING
// ============================================================================

{------------------------------------------------------------------------------
    mode6_text

    Convert uppercase ASCII text in the range 32-95 to Mode 6 screen codes.
    Apply the selected color bits and write to the given playfield offset.
    The title menu and score screens share this routine and video RAM.
------------------------------------------------------------------------------}
procedure mode6_text(pos: word; ink: byte; const caption: string);
var
    i: byte;
begin
    for i := 1 to Length(caption) do
    begin
        screen_buffer[pos] := ink or (Ord(caption[i]) - 32);
        Inc(pos);
    end;
end;

{------------------------------------------------------------------------------
    put_number

    Draw a decimal value right-aligned at pos using the selected Mode 4
    digit codes. Support the full cardinal range of ten digits. The caller
    must provide enough columns and clear or initialize the field first.
    A value of zero still draws one digit.
------------------------------------------------------------------------------}
procedure put_number(pos: word; digitBase: byte; value: cardinal);
begin
    repeat
        screen_buffer[pos] := digitBase + byte(value mod 10);
        Dec(pos);
        value := value div 10;
    until value = 0;
end;

// ============================================================================
// SECTION 4 - DISPLAY SETUP AND HIGH SCORE DRAWING
// ============================================================================

{------------------------------------------------------------------------------
    prepare_display

    Disable display list interrupts and DMA before changing the shared
    playfield. Hide all player and missile positions and silence effects.

    Build a static 24 - row Mode 6 display list with the title font, initialize
    its color palette and clear the 480-byte text buffer. The caller enables
    playfield DMA after the screen content is ready.
------------------------------------------------------------------------------}
procedure prepare_display;
const
    Header: array[0..5] of byte = (DL_BLANK8, DL_BLANK8, DL_BLANK8,
        DL_LMS + $06, Lo(VIDEO_RAM_ADDRESS), Hi(VIDEO_RAM_ADDRESS));
var
    i: byte;
begin
    // Leave vertical blank enabled for the OS clock and joystick shadow.
    NMIEN := $40;
    sdmctl := 0;
    dmactl := 0;

    // PMG_Clear leaves hardware positions intact. Hide every player and
    // missile while the initials and score screens use playfield DMA only.
    for i := 0 to 3 do
    begin
        PMG_hpos[i] := 0;
        PMG_hposm[i] := 0;
    end;
    audio_stop_sound;

    // Three blank scanline groups, 24 text rows and a jump to the start.
    Move(Header, custom_dlist[0], SizeOf(Header));
    FillByte(@custom_dlist[6], 23, $06);
    custom_dlist[29] := DL_JVB;
    custom_dlist[30] := Lo(DISPLAY_LIST_ADDRESS);
    custom_dlist[31] := Hi(DISPLAY_LIST_ADDRESS);
    sdlstl := DISPLAY_LIST_ADDRESS;

    // Copy the 64 Mode 6 glyphs into the shared character set.
    Move(Mem[TITLE_FONT_ADDRESS], Mem[HUD_CHARSET_ADDRESS], 64 * 8);
    chbas := Hi(HUD_CHARSET_ADDRESS);
    chbase := chbas;

    // Default palette for the initials entry screen.
    color0 := COLOR_GREEN;
    color1 := COLOR_CYAN;
    color2 := COLOR_YELLOW;
    color3 := COLOR_WHITE;
    color4 := COLOR_BLACK;

    FillByte(@screen_buffer, WIDTH * 24, 0);
end;

{------------------------------------------------------------------------------
    draw_scores

    Convert ten rows of the prepared display list to Mode 4, separated by
    8-line blanks. Keep the Mode 6 heading, dividers and footer. Together
    the visible rows use 500 bytes of the shared playfield.

    Draw rank, score, initials and final level for each occupied entry.
    rank identifies the new entry whose initials are highlighted in gold;
    COUNT means no entry is highlighted. Leave unused entries blank.
------------------------------------------------------------------------------}
procedure draw_scores(rank: byte);
const
    {$I high_score_font.inc}

    FIRST_DIGIT  = 64;   // Gold score digits 0-9
    FIRST_LETTER = 74;   // Mode 4 letters A-Z
    RED_DIGIT    = 100;  // Red rank digits 0-9
    LEVEL_LABEL: array[0..4] of byte = (85, 78, 95, 78, 85);  // LEVEL
    RULE         = 63;   // Temporary Mode 6 horizontal divider glyph
var
    i, j: byte;
    pos: word;
begin
    // Reserve PF1 for rank digits and PF3 for colored initials.
    color1 := COLOR_RED;
    color3 := COLOR_VIOLET;
    Move(HIGH_SCORE_FONT_DATA, Mem[HUD_CHARSET_ADDRESS + 512], SizeOf(HIGH_SCORE_FONT_DATA));
    for i := 0 to 79 do
        Mem[HUD_CHARSET_ADDRESS + RED_DIGIT * 8 + i] :=
            HIGH_SCORE_FONT_DATA[i] and $AA;

    // A single solid scanline tiles across the full playfield.
    FillByte(pointer(HUD_CHARSET_ADDRESS + RULE * 8), 8, 0);
    Mem[HUD_CHARSET_ADDRESS + RULE * 8 + 3] := $FF;
    mode6_text(4, 0, 'HIGH SCORES');
    FillByte(@screen_buffer[WIDTH], WIDTH, RULE);
    FillByte(@screen_buffer[FOOTER - WIDTH], WIDTH, RULE);
    FillByte(@screen_buffer[FOOTER], WIDTH, 0);
    FillByte(@screen_buffer[FOOTER + WIDTH], WIDTH, RULE);

    // Each score entry consumes 40 bytes. Blank display lines use no RAM.
    pos := 2 * WIDTH;
    for i := 0 to COUNT - 1 do
    begin
        custom_dlist[7 + i * 2] := $04;
        if i < COUNT - 1 then custom_dlist[8 + i * 2] := DL_BLANK8;
        if scores[i] <> 0 then
        begin
            // Fixed columns keep ten-digit scores clear of the initials.
            put_number(pos + 6, RED_DIGIT, i + 1);
            put_number(pos + 18, FIRST_DIGIT, scores[i]);
            for j := 0 to 2 do
                screen_buffer[pos + 21 + j] := (FIRST_LETTER + initials[i * 3 + j] - LETTER_A) or $80;
            Move(LEVEL_LABEL, screen_buffer[pos + 26], 5);
            screen_buffer[pos + 32] := FIRST_DIGIT;
            put_number(pos + 33, FIRST_DIGIT, levels[i]);
            // Highlight the newly entered initials in gold.
            if i = rank then
                for j := 0 to 2 do
                    screen_buffer[pos + 21 + j] := screen_buffer[pos + 21 + j] and $7F;
        end;
        Inc(pos, 40);
    end;

end;

// ============================================================================
// SECTION 5 - INITIALS ENTRY
// ============================================================================

{------------------------------------------------------------------------------
    enter_initials

    Display a congratulations message and the three-letter initials field.
    The joystick right and left directions cycle through A-Z with wraparound
    and a short repeat delay. Fire confirms one letter and plays a tone.

    Require a release before each fire press so held fire from gameplay
    cannot enter or skip letters. Store the chosen initials directly in the
    qualified table entry. Wait indefinitely until all three are confirmed.
------------------------------------------------------------------------------}
procedure enter_initials(rank: byte);
const
    FIRST_LETTER = 12 * WIDTH + 8;
var
    pos: word;
    index, i, delay, stick, lastFire: byte;
begin
    // Center each line in the 20-column Mode 6 layout.
    mode6_text(WIDTH + 2, GOLD_INK, 'CONGRATULATIONS!');
    mode6_text(4 * WIDTH + 3, CYAN_INK, 'YOU HAVE JOINED');
    mode6_text(5 * WIDTH + 3, CYAN_INK, 'THE IMMORTALS');
    mode6_text(7 * WIDTH + 3, CYAN_INK, 'IN THE BERZERK');
    mode6_text(8 * WIDTH + 4, CYAN_INK, 'HALL OF FAME');
    mode6_text(10 * WIDTH + 1, CYAN_INK, 'ENTER YOUR INITIALS');
    mode6_text(16 * WIDTH + 2, 0, 'MOVE LEFT/RIGHT');
    mode6_text(17 * WIDTH + 2, 0, 'TO CHANGE LETTER');
    mode6_text(19 * WIDTH + 3, 0, 'PRESS FIRE TO');
    mode6_text(20 * WIDTH + 4, 0, 'STORE LETTER');

    // Define the underscore in the temporary Mode 6 font copy.
    FillByte(pointer(HUD_CHARSET_ADDRESS + 63 * 8), 7, 0);
    Mem[HUD_CHARSET_ADDRESS + 63 * 8 + 7] := $FE;
    pos := FIRST_LETTER;
    mode6_text(pos, WHITE_INK, 'A__');
    sdmctl := $22;
    // Each table entry occupies three consecutive initials bytes.
    index := rank * 3;
    lastFire := 0;
    delay := 0;
    for i := 0 to 2 do
    begin
        repeat
            screen_buffer[pos] := WHITE_INK or initials[index];
            Pause(1);
            if (lastFire <> 0) and (trigger = 0) then Break;
            lastFire := trigger;
            stick := direction and $0C;  // Active-low left and right bits
            // Reset the repeat delay when the stick returns to center.
            if stick = $0C then delay := 0
            else if delay > 0 then Dec(delay)
            else
            begin
                delay := 8;
                if stick = $04 then  // Right
                begin
                    if initials[index] = LETTER_Z then initials[index] := LETTER_A
                    else Inc(initials[index]);
                end
                else if stick = $08 then  // Left
                begin
                    if initials[index] = LETTER_A then initials[index] := LETTER_Z
                    else Dec(initials[index]);
                end;
            end;
        until false;
        lastFire := 0;
        audio_bonus_tone(18, 3);
        Inc(index);
        Inc(pos);
    end;
end;

// ============================================================================
// SECTION 6 - SCREEN CONTROL
// ============================================================================

{------------------------------------------------------------------------------
    high_scores_show

    Insert the completed game only when called from the game-over path.
    Show initials entry if it qualifies, then rebuild the playfield for the
    ranked table. A title preview only displays the existing table.

    Keep the table visible for ten seconds using the detected TV rate.
    Allow fire, START or OPTION to dismiss it early. At game over, require
    fire to be released before beginning the display wait. The caller
    restores the title display after this procedure returns.
------------------------------------------------------------------------------}
procedure high_scores_show(gameOver: boolean);
var
    rank   : byte;
    frames : word;
begin
    // Insert the player's score after game over.
    rank := COUNT;
    if gameOver then
        rank := insert_score;

    prepare_display;

    // Collect initials if the score qualifies.
    if rank < COUNT then
    begin
        enter_initials(rank);

        sdmctl := 0;
        dmactl := 0;
        FillByte(@screen_buffer, WIDTH * 24, 0);
    end;

    // Display the ranked score table.
    draw_scores(rank);

    if gameOver then
        mode6_text(FOOTER + 3, GOLD_INK, 'FIRE FOR TITLE')
    else
        mode6_text(FOOTER + 4, GOLD_INK, 'PRESS START');

    sdmctl := $22;

    // Wait for the fire button to be released.
    if gameOver then
    begin
        repeat
            Pause(1);
        until trigger <> 0;
    end;

    // Set the display duration for NTSC or PAL.
    if palnts = 0 then
        frames := 10 * 60
    else
        frames := 10 * 50;

    // Wait for the timeout or user input.
    repeat
        Pause(1);
        Dec(frames);
    until (frames = 0)
       or (trigger = 0)
       or ((consol and 5) <> 5);
end;

end.
