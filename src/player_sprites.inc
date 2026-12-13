{------------------------------------------------------------------------------
    PLAYER SPRITE DATA - ATARI PLAYER/MISSILE GRAPHICS (PMG)

    Contains the player animation frames and projectile graphics used by
    the Atari hardware Player/Missile Graphics system.

    Player Graphics (P0):
      - Standing:        1 frame
      - Running Right:   3 frames (4-step animation sequence)
      - Running Left:    3 frames (4-step animation sequence)
      - Death:           4 frames
      - Firing:          8 directional frames

    Each player sprite contains PLAYER_HEIGHT bytes, with one byte per
    scanline representing an 8-pixel-wide monochrome hardware sprite.

    Animation pointer tables define frame sequences without duplicating
    sprite data. Directional tables follow the TDirection enumeration.

    Player Projectiles:
      - Horizontal, vertical, and diagonal missile patterns.
      - Each pattern contains two bytes of missile graphics data.
      - Directional pointer table selects the appropriate pattern.

    IMPORTANT:
      Frame pointer ordering must remain consistent with TDirection.
      Sprite data and animation sequences are used directly by the
      player rendering and projectile routines.
------------------------------------------------------------------------------}
  
    // Standing
    p0FrameStand         : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 90, 90, 24, 24, 24, 24, 24, 24, 28, 16, 0);
    
    // Running Right - 3 frames, 4-step sequence
    p0FrameRunR1    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 92, 92, 90, 24, 24, 24, 24, 24, 24, 28, 16, 0);
    p0FrameRunR2    : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 92, 92, 62, 24, 24, 20, 242, 130, 2, 3, 0);
    p0FrameRunR3    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 153, 89, 24, 24, 36, 66, 66, 130, 130, 1, 0);  
    p0RunRightFrames: array[0..3] of pointer = (@p0FrameRunR1, @p0FrameRunR2, @p0FrameRunR3, @p0FrameRunR2); 
   
    // Running Left - 3 frames, 4-step sequence
    p0FrameRunL1    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 58, 58, 90, 24, 24, 24, 24, 24, 24, 56, 8, 0);
    p0FrameRunL2    : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 58, 58, 124, 24, 24, 40, 79, 65, 64, 192, 0);
    p0FrameRunL3    : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 90, 153, 154, 24, 24, 36, 66, 66, 65, 65, 128, 0);
    p0RunLeftFrames : array[0..3] of pointer = (@p0FrameRunL1, @p0FrameRunL2, @p0FrameRunL3, @p0FrameRunL2); 

    // Death Animation - 4 frames
    p0FrameDeath1   : array[0..PLAYER_HEIGHT-1] of byte = (0, 0, 24, 24, 0, 60, 90, 90, 90, 24, 24, 24, 24, 24, 60, 0, 0);
    p0FrameDeath2   : array[0..PLAYER_HEIGHT-1] of byte = (0, 60, 36, 36, 126, 195, 165, 165, 165, 231, 102, 36, 36, 102, 66, 126, 0);
    p0FrameDeath3   : array[0..PLAYER_HEIGHT-1] of byte = (0, 60, 60, 60, 126, 255, 255, 255, 255, 255, 126, 60, 60, 126, 126, 126, 0);
    p0FrameDeath4   : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 36, 36, 66, 129, 129, 129, 129, 129, 66, 36, 36, 36, 66, 60, 0);
    p0DeathFrames   : array[0..3] of pointer = (@p0FrameDeath1, @p0FrameDeath2, @p0FrameDeath3, @p0FrameDeath4); 

    // Firing - 8 directional frames
    p0FrameFireLeft      : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 248, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireRight     : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 31, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireUp        : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 29, 27, 25, 24, 24, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireDown      : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 58, 58, 58, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireDownLeft  : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 92, 156, 28, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireUpLeft    : array[0..PLAYER_HEIGHT-1] of byte = (0, 152, 88, 32, 28, 28, 28, 28, 28, 24, 24, 24, 24, 24, 24, 56, 0);
    p0FrameFireDownRight : array[0..PLAYER_HEIGHT-1] of byte = (0, 24, 24, 0, 60, 60, 58, 57, 56, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FrameFireUpRight   : array[0..PLAYER_HEIGHT-1] of byte = (0, 25, 26, 4, 56, 56, 56, 56, 56, 24, 24, 24, 24, 24, 24, 28, 0);
    p0FireFrames         : array[0..8] of pointer = (
        @p0FrameFireUp,
        @p0FrameFireDown,
        @p0FrameFireRight,
        @p0FrameFireLeft,
        @p0FrameFireUpRight,
        @p0FrameFireDownRight,
        @p0FrameFireUpLeft,
        @p0FrameFireDownLeft,
        @p0FrameStand
    );
