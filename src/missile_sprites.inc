{------------------------------------------------------------------------------
    MISSILE SPRITE DATA - ATARI PLAYER/MISSILE GRAPHICS (PMG)

    Contains the projectile graphics used by the PMG rendering system.

    Each sprite is 4 scanlines high and contains one byte per scanline.
    Horizontal, vertical, and diagonal patterns support 8-way firing.

    The Missiles[] pointer table follows the TDirection enumeration.
    Opposite directions share the same sprite pattern.
------------------------------------------------------------------------------}

// Missile Graphics - 4 scanlines high
MissileH : array[0..3] of byte = (0, 3, 0, 0);
MissileV : array[0..3] of byte = (1, 1, 1, 1);
MissileUL: array[0..3] of byte = (0, 2, 1, 0);
MissileUR: array[0..3] of byte = (0, 1, 2, 0);

// Directional Sprite Lookup - Indexed by TDirection
Missiles : array[0..8] of pointer = (
    @MissileV,   // dirUp
    @MissileV,   // dirDown
    @MissileH,   // dirRight
    @MissileH,   // dirLeft
    @MissileUR,  // dirUpRight
    @MissileUL,  // dirDownRight
    @MissileUL,  // dirUpLeft
    @MissileUR,  // dirDownLeft
    nil          // dirNone
);

// Player Projectile Graphics - 4 scanlines high
// Centered within the 8-bit player bitmap
PlayerMissileL  : array[0..3] of byte = (%11000000, 0, 0, 0);
PlayerMissileR  : array[0..3] of byte = (%00000011, 0, 0, 0);
PlayerMissileV  : array[0..3] of byte = (%10000000, %10000000, %10000000, %10000000);
PlayerMissileUL : array[0..3] of byte = (0, %10000000, %01000000, 0);
PlayerMissileDL : array[0..3] of byte = (0, %01000000, %10000000, 0);
PlayerMissileUR : array[0..3] of byte = (0, %00000001, %00000010, 0);
PlayerMissileDR : array[0..3] of byte = (0, %00000010, %00000001, 0);

// Directional Player Projectile Sprite Lookup
// Indexed by TDirection

PlayerMissiles : array[0..8] of pointer = (
    @PlayerMissileV,   // dirUp
    @PlayerMissileV,   // dirDown
    @PlayerMissileR,   // dirRight
    @PlayerMissileL,   // dirLeft
    @PlayerMissileUR,  // dirUpRight
    @PlayerMissileDR,  // dirDownRight
    @PlayerMissileUL,  // dirUpLeft
    @PlayerMissileDL,  // dirDownLeft
    nil                // dirNone
);