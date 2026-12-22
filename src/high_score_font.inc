{------------------------------------------------------------------------------
    BERZERK - Atari 8-bit
    File        : high_score_font.inc
    Author      : Paul Manili (p_man_pa)

    Mode 4 glyphs for the high score table. Each eight-byte glyph contains
    four two-bit pixels per scanline. The 288 bytes contain digits 0-9,
    followed by uppercase letters A-Z, in the order listed below.

    draw_scores copies these glyphs to character codes 64-99 in the
    shared character set. Pixel value 3 selects COLPF2 or COLPF3 according
    to screen code bit 7. The ten digit glyphs are copied with mask $AA
    into codes 100-109 to select COLPF1 for the red rank numbers.
------------------------------------------------------------------------------}

    HIGH_SCORE_FONT_DATA: array[0..287] of byte = (
        $00, $FC, $CC, $CC, $CC, $CC, $FC, $00,  // 0
        $00, $30, $F0, $30, $30, $30, $FC, $00,  // 1
        $00, $FC, $0C, $0C, $C0, $C0, $FC, $00,  // 2
        $00, $FC, $0C, $0C, $3C, $0C, $FC, $00,  // 3
        $00, $CC, $CC, $CC, $FC, $0C, $0C, $00,  // 4
        $00, $FC, $C0, $C0, $FC, $0C, $FC, $00,  // 5
        $00, $FC, $C0, $C0, $FC, $CC, $FC, $00,  // 6
        $00, $FC, $0C, $0C, $30, $30, $30, $00,  // 7
        $00, $FC, $CC, $FC, $CC, $CC, $FC, $00,  // 8
        $00, $FC, $CC, $FC, $0C, $0C, $FC, $00,  // 9
        $00, $30, $CC, $CC, $FC, $CC, $CC, $00,  // A
        $00, $F0, $CC, $CC, $F0, $CC, $F0, $00,  // B
        $00, $3C, $C0, $C0, $C0, $C0, $3C, $00,  // C
        $00, $F0, $CC, $CC, $CC, $CC, $F0, $00,  // D
        $00, $FC, $C0, $C0, $F0, $C0, $FC, $00,  // E
        $00, $FC, $C0, $C0, $F0, $C0, $C0, $00,  // F
        $00, $3C, $C0, $C0, $CC, $CC, $3C, $00,  // G
        $00, $CC, $CC, $CC, $FC, $CC, $CC, $00,  // H
        $00, $FC, $30, $30, $30, $30, $FC, $00,  // I
        $00, $0C, $0C, $0C, $0C, $CC, $30, $00,  // J
        $00, $CC, $CC, $C0, $F0, $CC, $CC, $00,  // K
        $00, $C0, $C0, $C0, $C0, $C0, $FC, $00,  // L
        $00, $CC, $FC, $FC, $CC, $CC, $CC, $00,  // M
        $00, $CC, $FC, $FC, $FC, $FC, $CC, $00,  // N
        $00, $30, $CC, $CC, $CC, $CC, $30, $00,  // O
        $00, $F0, $CC, $CC, $F0, $C0, $C0, $00,  // P
        $00, $30, $CC, $CC, $CC, $FC, $3C, $00,  // Q
        $00, $F0, $CC, $CC, $F0, $CC, $CC, $00,  // R
        $00, $3C, $C0, $C0, $30, $0C, $FC, $00,  // S
        $00, $FC, $30, $30, $30, $30, $30, $00,  // T
        $00, $CC, $CC, $CC, $CC, $CC, $FC, $00,  // U
        $00, $CC, $CC, $CC, $CC, $CC, $30, $00,  // V
        $00, $CC, $CC, $CC, $FC, $FC, $CC, $00,  // W
        $00, $CC, $CC, $30, $30, $CC, $CC, $00,  // X
        $00, $CC, $CC, $CC, $30, $30, $30, $00,  // Y
        $00, $FC, $0C, $30, $C0, $C0, $FC, $00   // Z
    );
