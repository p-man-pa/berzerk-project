{==============================================================================
    BERZERK - Atari 8-bit

    File        : player_sprites.inc
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Defines the human player's 19 sprite images for hardware player P0.

    Responsibilities:
        - Supply standing, running, firing and death poses.
        - Map animation steps and firing directions to sprite addresses.

    Dependencies:
        Included in bz_player.pas. Each image contains PLAYER_HEIGHT bytes,
        one per scanline from top to bottom. Each bit represents one pixel.

    Notes:
        player_draw indexes the running and death tables with Player.frame
        and the firing table with Player.dir. Keep the animation tables in
        sync with PLAYER_FRAMES and the firing table in TDirection order.
        Projectile graphics are defined separately in missile_sprites.inc.
==============================================================================}

    // Standing pose also supplies the dirNone entry in the firing table.
    p0FrameStand         : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 90, 90, 24, 24, 24, 24, 24, 24, 28, 16, 0);
    
    // Rightward and vertical movement reuse frame 2 in the cycle 1, 2, 3, 2.
    p0FrameRunR1    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 92, 92, 90, 24, 24, 24, 24, 24, 24, 28, 16, 0);
    p0FrameRunR2    : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 92, 92, 62, 24, 24, 20, 242, 130, 2, 3, 0);
    p0FrameRunR3    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 153, 89, 24, 24, 36, 66, 66, 130, 130, 1, 0);  
    p0RunRightFrames: array[0..3] of pointer = (@p0FrameRunR1, @p0FrameRunR2, @p0FrameRunR3, @p0FrameRunR2); 
   
    // Left and both left diagonals use the same 1, 2, 3, 2 sequence.
    p0FrameRunL1    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 58, 58, 90, 24, 24, 24, 24, 24, 24, 56, 8, 0);
    p0FrameRunL2    : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 58, 58, 124, 24, 24, 40, 79, 65, 64, 192, 0);
    p0FrameRunL3    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 153, 154, 24, 24, 36, 66, 66, 65, 65, 128, 0);
    p0RunLeftFrames : array[0..3] of pointer = (@p0FrameRunL1, @p0FrameRunL2, @p0FrameRunL3, @p0FrameRunL2); 

    // Cycle through four frames until the death timer expires.
    p0FrameDeath1   : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 90, 90, 90, 24, 24, 24, 24, 24, 60, 0, 0);
    p0FrameDeath2   : array[0..PLAYER_HEIGHT-1] of byte = (0, 60, 36, 36, 126, 195, 165, 165, 165, 231, 102, 36, 36, 102, 66, 126, 0);
    p0FrameDeath3   : array[0..PLAYER_HEIGHT-1] of byte = (0, 60, 60, 60, 126, 255, 255, 255, 255, 255, 126, 60, 60, 126, 126, 126, 0);
    p0FrameDeath4   : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 36, 36, 66, 129, 129, 129, 129, 129, 66, 36, 36, 36, 66, 60, 0);
    p0DeathFrames   : array[0..3] of pointer = (@p0FrameDeath1, @p0FrameDeath2, @p0FrameDeath3, @p0FrameDeath4); 

    // Eight firing poses. The pointer table below sets their direction order.
    p0FrameFireLeft      : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 248, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireRight     : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 31, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireUp        : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 29, 27, 25, 24, 24, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireDown      : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 58, 58, 58, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireDownLeft  : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 92, 156, 28, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireUpLeft    : array[0..PLAYER_HEIGHT-1] of byte = (0, 152, 88, 32, 28, 28, 28, 28, 28, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireDownRight : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 58, 57, 56, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireUpRight   : array[0..PLAYER_HEIGHT-1] of byte = (0, 25, 26, 4, 56, 56, 56, 56, 56, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FireFrames         : array[0..8] of pointer = (
        @p0FrameFireUp,         // dirUp
        @p0FrameFireDown,       // dirDown
        @p0FrameFireRight,      // dirRight
        @p0FrameFireLeft,       // dirLeft
        @p0FrameFireUpRight,    // dirUpRight
        @p0FrameFireDownRight,  // dirDownRight
        @p0FrameFireUpLeft,     // dirUpLeft
        @p0FrameFireDownLeft,   // dirDownLeft
        @p0FrameStand           // dirNone
    );
