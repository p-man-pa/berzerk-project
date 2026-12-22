{==============================================================================
    BERZERK - Atari 8-bit

    File        : missile_sprites.inc
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Defines projectile graphics for Atari player/missile graphics (PMG).

    Responsibilities:
        - Supply four-scanline patterns for both PMG hardware formats.
        - Map each firing direction to the appropriate sprite.

    Dependencies:
        Included in the interface of bz_projectile.pas. Both drawing routines
        index their tables with projectileDirection in TDirection order.

    Notes:
        Each pattern stores one byte per scanline, top to bottom.
        Both tables map dirNone to nil. Only index them for active shots
        with a valid firing direction.
==============================================================================}

// ============================================================================
// HARDWARE MISSILES M0-M3
// ============================================================================

// robot_projectile_draw uses M0-M1 for slots 3-4.
// player_projectile_draw uses M2-M3 for slots 5-6.
// All four missiles share one byte per scanline. The draw routines shift
// the low two bits into the selected pair and preserve the other three pairs.
MissileH : array[0..3] of byte = (0, 3, 0, 0);
MissileV : array[0..3] of byte = (1, 1, 1, 1);
MissileUL: array[0..3] of byte = (0, 2, 1, 0);
MissileUR: array[0..3] of byte = (0, 1, 2, 0);

// Opposite directions share a pattern because they follow the same axis.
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

// ============================================================================
// HARDWARE PLAYERS P1-P3
// ============================================================================

// robot_projectile_draw uses PlayerMissiles for robot shots in slots 0-2.
// Otto can claim one of these slots. Human player shots always use Missiles.
// Each hardware player has a full byte per scanline, copied directly.
// The left and right patterns place the shot at opposite edges of that byte.
PlayerMissileL  : array[0..3] of byte = (%11000000, 0, 0, 0);
PlayerMissileR  : array[0..3] of byte = (%00000011, 0, 0, 0);
PlayerMissileV  : array[0..3] of byte = (%10000000, %10000000, %10000000, %10000000);
PlayerMissileUL : array[0..3] of byte = (0, %10000000, %01000000, 0);
PlayerMissileDL : array[0..3] of byte = (0, %01000000, %10000000, 0);
PlayerMissileUR : array[0..3] of byte = (0, %00000001, %00000010, 0);
PlayerMissileDR : array[0..3] of byte = (0, %00000010, %00000001, 0);

// Up and down share the vertical pattern. Each diagonal has its own bitmap.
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
