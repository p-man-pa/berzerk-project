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
    bz_maze,
    DigitizedSpeech;

const
    TITLE_COIN_IDLE_SECONDS = 30;
    TITLE_BITMAP_SIZE       = 2560;
    TITLE_LOGO_SCREEN       = $A150;
    TITLE_MENU_SCREEN       = $AB50;
    TITLE_MENU_WIDTH        = 20;
    TITLE_MENU_ROWS         = 4;
    TITLE_MENU_COLOR        = $C0; 
    TITLE_ROBOT_EYE_DELAY   = 4;

var
    title_font          : array[0..1023] of byte absolute HUD_CHARSET_ADDRESS;
    title_bitmap        : array[0..TITLE_BITMAP_SIZE - 1] of byte absolute TITLE_BITMAP_ADDRESS;
    title_menu_buffer   : array[0..79] of byte absolute TITLE_MENU_SCREEN;
    Robot_Title_Body    : array[0..10] of byte = (60, 126, 255, 189, 189, 189, 60, 36, 36, 36, 102);
    Robot_Title_Eye     : array[0..5] of byte = (30, 78, 102, 114, 120, 126); // just the eye byte changes
    destPointer         : pointer;
    titleRobotEyeFrame, titleRobotEyeTimer: byte;
    
procedure title_animate_robot_eye();
begin
    Inc(titleRobotEyeTimer);
    if titleRobotEyeTimer < TITLE_ROBOT_EYE_DELAY then
        Exit;

    titleRobotEyeTimer := 0;

    Inc(titleRobotEyeFrame);
    if titleRobotEyeFrame > High(Robot_Title_Eye) then
        titleRobotEyeFrame := 0;

    Poke(destPointer + 1, Robot_Title_Eye[titleRobotEyeFrame]);
end;

procedure title_set_level_color(robotColor: byte);
begin
    colbaks := COLOR_BLACK;
    color0  := COLOR_WHITE;
    color1  := COLOR_WHITE;
    color2  := robotColor;
    PMG_pcolr_S[0] := robotColor;
end;

procedure title_build_display_list;
var
    pos, row: byte;
begin
    pos := 0;

    // 16 blank scanlines
    custom_dlist[pos] := $70;
    Inc(pos);
    custom_dlist[pos] := $70;
    Inc(pos);
    custom_dlist[pos] := $70;
    Inc(pos);

    // Top margin, then 64 Mode E scanlines.
    custom_dlist[pos] := $70;
    Inc(pos);
    custom_dlist[pos] := $4E;  // Mode E + LMS
    Inc(pos);
    custom_dlist[pos] := Lo(TITLE_LOGO_SCREEN);
    Inc(pos);
    custom_dlist[pos] := Hi(TITLE_LOGO_SCREEN);
    Inc(pos);

    for row := 1 to 63 do
    begin
        custom_dlist[pos] := $0E;
        Inc(pos);
    end;

    // 8 blank scanlines
    custom_dlist[pos] := $70;
    Inc(pos);

    // First menu row starts at TITLE_MENU_SCREEN.
    custom_dlist[pos] := $46;  // Mode + LMS
    Inc(pos);
    custom_dlist[pos] := Lo(TITLE_MENU_SCREEN);
    Inc(pos);
    custom_dlist[pos] := Hi(TITLE_MENU_SCREEN);
    Inc(pos);

    // Three more menu rows, each preceded by 8 blank scanlines.
    for row := 1 to TITLE_MENU_ROWS - 1 do
    begin
        custom_dlist[pos] := $70;
        Inc(pos);
        custom_dlist[pos] := $06;
        Inc(pos);
    end;

    // Bottom margin, then restart the list at vertical blank.
    for row := 1 to 4 do
    begin
        custom_dlist[pos] := $70;
        Inc(pos);
    end;

    custom_dlist[pos] := $41;  // JVB
    Inc(pos);
    custom_dlist[pos] := Lo(DISPLAY_LIST_ADDRESS);
    Inc(pos);
    custom_dlist[pos] := Hi(DISPLAY_LIST_ADDRESS);
end;

procedure title_write_menu_row(row: byte; labelText: string);
var
    i, offset: byte;
begin
    offset := row * TITLE_MENU_WIDTH + 2;

    // Convert uppercase ASCII, digits, spaces, and punctuation
    // to Atari screen codes and select COLPF3.
    for i := 1 to Length(labelText) do
    begin
        title_menu_buffer[offset] := TITLE_MENU_COLOR or (Ord(labelText[i]) - 32);
        Inc(offset);
    end;
end;

procedure title_update_level;
var
    digitOffset: byte;
begin
    // Row 1, column 15, after 'SELECT LEVEL' and a space.
    digitOffset := TITLE_MENU_WIDTH + 15;
    title_menu_buffer[digitOffset + 1] := 0;

    if GameStartLevel >= 10 then
    begin
        title_menu_buffer[digitOffset] := TITLE_MENU_COLOR or $11;
        Inc(digitOffset);
    end;

    title_menu_buffer[digitOffset] :=
        TITLE_MENU_COLOR or ($10 + (GameStartLevel mod 10));
end;

procedure title_draw_menu;
var
    digitOffset: byte;
begin
    FillChar(title_menu_buffer, SizeOf(title_menu_buffer), 0);

    title_write_menu_row(0, 'PRESS OPTION TO');
    title_write_menu_row(1, 'SELECT LEVEL:');
    title_write_menu_row(3, ' START TO PLAY');
    title_update_level();
end;

procedure title_show;
var 
    SavedDMA    : byte;
begin

    // Disable ANTIC display DMA
    SavedDMA := sdmctl;
    sdmctl := $00;
    dmactl := $00;

    title_build_display_list();

    // Set OS shadow and ANTIC hardware registers
    //chbas := $E0;
    //chbase := $E0;

    // Copy title font from RAM under OS ROM to visible RAM
    Move(Mem[TITLE_FONT_ADDRESS], title_font[0], HUD_CHARSET_SIZE);

    // Set OS shadow and ANTIC hardware registers
    chbas := Hi(HUD_CHARSET_ADDRESS);
    chbase := Hi(HUD_CHARSET_ADDRESS);

    // Copy the logo to the screen
    Move(title_bitmap[0], Mem[VIDEO_RAM_ADDRESS], TITLE_BITMAP_SIZE);
    titleRobotEyeFrame := 0;
    titleRobotEyeTimer := 0;

    // Copy the menu to the screen
    title_draw_menu();

    // Set the default colors for the logo cycling effect
    title_set_level_color(COLOR_BROWN);

    // Put a robot on the screen
    destPointer := pointer(PMG_BASE + PMG_OFFSET_P0 + 140);
    PMG_hpos0 := 120;
    PMG_pcolr_S[0] := COLOR_BROWN;
    move(Robot_Title_Body, destPointer, ROBOT_HEIGHT);
    
    // Restore ANTIC display DMA
    sdmctl := SavedDMA;
    dmactl := SavedDMA;

end;

procedure title_recolor_row(row, colorIndex: Byte);
var
    offset: Word;
    column, pixels: Byte;
begin
    offset := Word(row) * 40;

    for column := 0 to 39 do
    begin
        pixels := screen_buffer[offset];
        pixels := (pixels or (pixels shr 1)) and $55;
        screen_buffer[offset] := pixels * colorIndex;
        Inc(offset);
    end;
end;

var
    firstTitle: boolean = true;

procedure play_title_coins;
var
    clipAddr: word = 0;
    clipBytes: word = 0;
begin
    asm {
        jmp ready
coins
        ins '../assets/speech/coins.3995.pcm4'
ready
        mwa #coins clipAddr
        mwa #(ready-coins) clipBytes
    };
    SpeechTimer := 15;
    StartSpeech(clipAddr, clipBytes);
end;

procedure title_cycle_colors;
var 
    titleTrigger: Byte absolute $D010;
    rowOffset, topBand, middleBand, bottomBand, savedBand: Byte;
    consoleButtons, prevButtons: Byte;
    lastTick, nowTick, elapsed: Byte;
    idleTicks, idleLimit: Word;
begin
    if firstTitle then begin
        firstTitle := false;
        play_title_coins();
    end;

    if palnts = 0 then
        idleLimit := TITLE_COIN_IDLE_SECONDS * 60
    else
        idleLimit := TITLE_COIN_IDLE_SECONDS * 50;
    idleTicks := 0;
    prevButtons := consol;
    rowOffset   := 0;
    topBand     := 1;
    middleBand  := 2;
    bottomBand  := 3;

    // Wait for a held trigger to be released.
    while (titleTrigger and 1) = 0 do begin end;

    lastTick := rtclok3;
    while (titleTrigger and 1) <> 0 do
    begin
        Pause(1);

        // Check the console buttons
        consoleButtons := consol;

        // OPTION is active low. Advance only on a new press.
        if ((prevButtons and $04) <> 0) and ((consoleButtons and $04) = 0) then
        begin
            if GameStartLevel >= 14 then
                GameStartLevel := 1
            else
                Inc(GameStartLevel);
            title_update_level();
            title_set_level_color(byte(RobotTypes[(GameStartLevel-1), ROBOT_TYPE_COLOR]));
            audio_play_sound(SND_ROBOT_DIE);
        end;

        // START is active low. Exit on a new press.
        if ((prevButtons and $01) <> 0) and ((consoleButtons and $01) = 0) then
            Break;

        prevButtons := consoleButtons;

        // Count VBI ticks even if an animation update spans several frames.
        nowTick := rtclok3;
        elapsed := nowTick - lastTick;  // byte wraps with the OS clock
        lastTick := nowTick;
        if (consoleButtons and 7) <> 7 then
            idleTicks := 0
        else begin
            Inc(idleTicks, elapsed);
            if idleTicks >= idleLimit then begin
                idleTicks := 0;
                play_title_coins();
            end;
        end;

        // Move each boundary down one scanline.
        title_recolor_row(2  + rowOffset, bottomBand);
        title_recolor_row(22 + rowOffset, topBand);
        title_recolor_row(42 + rowOffset, middleBand);

        Inc(rowOffset);
        if rowOffset = 20 then
        begin
            rowOffset := 0;

            // The bands have moved one full band height.
            savedBand  := bottomBand;
            bottomBand := middleBand;
            middleBand := topBand;
            topBand    := savedBand;
        end;

        audio_update();
        title_animate_robot_eye();
        
    end;

    // Release POKEY channel 2 if the player starts during the clip.
    StopSpeech();
    SpeechTimer := 7;
end;

end.