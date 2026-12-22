{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_pmg.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Initialize player/missile graphics (PMG) for gameplay.

    Responsibilities:
        - Select the PMG memory base and single-line resolution.
        - Clear sprite memory and move all hardware sprites off screen.
        - Reset the four player color shadows to black.

    Dependencies:
        atari, b_pmg, bz_globals

    Hardware allocation:
        P0      Player character
        P1-P3   Robot shots and Evil Otto, who can claim one free slot
        M0-M1   Robot shots
        M2-M3   Player shots
==============================================================================}

unit bz_pmg;

interface

uses
    atari,
    b_pmg,
    bz_globals;

// ============================================================================
// PUBLIC PMG API
// ============================================================================

procedure init_pmg;

implementation

{------------------------------------------------------------------------------
    init_pmg

    Called by game_init at startup and after leaving the title screen.
    Configure PMG before clearing memory so PMG_Clear uses the selected
    base address and the buffer size for single-line resolution.
------------------------------------------------------------------------------}
procedure init_pmg;
var
    i : byte;
begin
    PMG_Init(Hi(PMG_BASE_ADDRESS), PMG_sdmctl_default or PMG_sdmctl_oneline);
    PMG_Clear;

    // Clearing sprite memory leaves positions and color shadows unchanged.
    for i := 0 to 3 do
    begin
        PMG_hpos[i]    := 0;
        PMG_hposm[i]   := 0;
        PMG_pcolr_S[i] := 0;
    end;
end;

end.
