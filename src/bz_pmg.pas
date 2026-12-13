unit bz_pmg;

interface

uses
  atari,
  b_pmg,
  bz_globals;

// ============================================================
// PUBLIC PROCEDURES AND FUNCTIONS
// ============================================================

procedure init_pmg;

implementation

{------------------------------------------------------------------------------
    init_pmg

    Initializes the Atari Player/Missile Graphics (PMG) hardware.

    Configuration:
      - Enables single-line PMG resolution.
      - Sets the PMG memory base address.
      - Clears all player and missile graphics data.
      - Moves all players and missiles off-screen.
      - Initializes all player colors to black.
      - Initializes default playfield colors.

    PMG Allocation:
      P0    : Player character
      P1-P3 : Robot projectiles
      M0-M1 : Robot projectiles
      M2-M3 : Player projectiles

    Called once during game initialization.
------------------------------------------------------------------------------}

procedure init_pmg;
begin
    // Initialize PMG hardware using single-line resolution
    PMG_Init(Hi(PMG_BASE_ADDRESS), PMG_sdmctl_default or PMG_sdmctl_oneline);
    
    // Clear all player and missile graphics memory
    PMG_Clear;

    // Hide all players by moving them off-screen
    PMG_hpos[0] := 0;
    PMG_hpos[1] := 0;
    PMG_hpos[2] := 0;
    PMG_hpos[3] := 0;
    
    // Hide all missiles by moving them off-screen
    PMG_hposm[0] := 0;
    PMG_hposm[1] := 0;
    PMG_hposm[2] := 0;
    PMG_hposm[3] := 0;

    // Initialize all player colors to black
    PMG_pcolr_S[0] := 0;
    PMG_pcolr_S[1] := 0;
    PMG_pcolr_S[2] := 0;
    PMG_pcolr_S[3] := 0;
end;

end.