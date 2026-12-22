{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_charset.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Load the heads-up display (HUD) font for ANTIC Mode 4.

    Responsibilities:
        - Restore HUD characters after the title screen uses font RAM.
        - Select the font in the OS shadow and ANTIC hardware registers.

    Dependencies:
        atari, bz_globals and the glyph data in hud_font.inc

    Notes:
        The title and HUD share a 1 KB buffer at HUD_CHARSET_ADDRESS ($9400).
        Each loads its own glyphs for codes 0-63 into the first 512 bytes.
        Extend HUD_FONT_DATA before using higher codes in the HUD.
==============================================================================}

unit bz_charset;

interface

// ============================================================================
// PUBLIC CHARACTER SET API
// ============================================================================

procedure init_charset;

implementation

uses
    atari,
    bz_globals;

const
    {$I hud_font.inc}

{------------------------------------------------------------------------------
    init_charset

    Called by game_init at startup and again when leaving the title screen.
    Copy only the stored glyphs while keeping the full font buffer mapped.
------------------------------------------------------------------------------}
procedure init_charset;
var
    hudFont: array[0..HUD_CHARSET_SIZE-1] of byte absolute HUD_CHARSET_ADDRESS;
begin
    Move(HUD_FONT_DATA, hudFont[0], SizeOf(HUD_FONT_DATA));

    // Keep the OS shadow in sync with ANTIC across vertical blanks.
    chbas := Hi(HUD_CHARSET_ADDRESS);
    chbase := Hi(HUD_CHARSET_ADDRESS);
end;

end.
