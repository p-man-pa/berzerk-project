unit bz_charset;

interface

procedure init_charset;

implementation

uses
    atari,
    bz_globals;

const
    {$I hud_font.inc}

{------------------------------------------------------------------------------
    init_charset

    Copies the custom HUD font into RAM and configures ANTIC Mode 4
    to use it.
------------------------------------------------------------------------------}
procedure init_charset;
var
    p: PByte;
begin
    // Copy custom font into RAM
    p := Pointer(HUD_CHARSET_ADDRESS);
    Move(HUD_FONT_DATA, p^, 1024);

    // Set OS shadow and ANTIC hardware registers
    chbas := Hi(HUD_CHARSET_ADDRESS);
    chbase := Hi(HUD_CHARSET_ADDRESS);
end;

end.