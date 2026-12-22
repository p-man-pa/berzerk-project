{==============================================================================
    BERZERK - Atari 8-bit

    File        : otto_sprites.inc
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Defines Evil Otto's two player/missile graphics (PMG) frames.

    Responsibilities:
        - Supply the full airborne shape and the compressed landing pose.

    Dependencies:
        Included in bz_otto.pas, which defines OTTO_HEIGHT and assigns
        Otto a hardware player (P1-P3) shared with robot shots.

    Notes:
        otto_draw copies OTTO_HEIGHT bytes, one per scanline from top to
        bottom. It selects the landing pose when Otto.frame is zero and
        the airborne pose otherwise.
==============================================================================}

// Airborne pose fills all eight scanlines.
otto0FrameBounce : array[0..OTTO_HEIGHT-1] of byte = (60, 126, 219, 255, 255, 189, 66, 60);

// Three blank scanlines keep the shorter landing pose aligned at the bottom.
otto1FrameLand   : array[0..OTTO_HEIGHT-1] of byte = (0, 0, 0, 60, 126, 219, 255, 126);

