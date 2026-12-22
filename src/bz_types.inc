{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_types.inc
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Shared enumerations and actor records included in the type section
        of bz_globals.pas. Robots and projectiles use parallel arrays there.

    Notes:
        Keep enumeration values in order. Movement and animation tables use
        their numeric indices, and gameplay code compares state ranges.
==============================================================================}

// ============================================================================
// COMMON TYPES
// ============================================================================

// Keep the eight directions aligned with DIR_X, DIR_Y and the sprite tables.
// A centered joystick selects dirNone.
TDirection = (
    dirUp,
    dirDown,
    dirRight,
    dirLeft,
    dirUpRight,
    dirDownRight,
    dirUpLeft,
    dirDownLeft,
    dirNone
);

// The frame loop ends on maze exit or death. The round loop handles lives.
TGameState = (
    GAME_STATE_PLAYING,
    GAME_STATE_WIN,     // Award the escape bonus
    GAME_STATE_DEAD     // Deduct a life
);

// Sound effects managed by bz_audio.
TSoundType = (
    SND_NONE,
    SND_PLAYER_LASER,
    SND_PLAYER_DIE,
    SND_ROBOT_LASER,
    SND_ROBOT_DIE,
    SND_EXTRA_LIFE
);

// ============================================================================
// PROJECTILE SLOTS
// ============================================================================

// The slot type determines which unit may update or draw its occupant.
TProjectileType = (
    ptNone,         // Available for reuse
    ptRobotBullet,  // Robot shot in slots 0-4
    ptPlayerBullet, // Player shot in slots 5-6
    ptOtto          // Otto holds one of slots 0-2 for hardware player P1-P3
);

// ============================================================================
// SPRITE STATES AND ANIMATION
// ============================================================================

// Robot movement considers states below psFiring. All living states precede
// psExplodeStart. Preserve both boundaries when changing this enumeration.
TSpriteState = (
    psStanding,
    psMoving,
    psFiring,
    psExplodeStart, // Initialize the explosion on the next drawing pass
    psExploding,    // Advance the explosion animation
    psDead          // Finish player death or queue the robot's final erase
);

// Indices into RobotAnimStart in bz_robot.pas.
TRobotAnim = (
    raStand,
    raLeft,
    raRight,
    raUp,
    raDown
);

// ============================================================================
// PLAYER DATA
// ============================================================================

TPlayer = record
    // Coordinate systems
    x, y        : byte;         // Hardware player P0 position in PMG coordinates
    sx, sy      : byte;         // Sprite position relative to the playfield
    cx, cy      : byte;         // Playfield center of the sprite for targeting and room lookup

    // Movement and animation
    dir         : TDirection;   // Joystick direction for movement or firing
    state       : TSpriteState; // Current action or stage of death
    frame       : byte;         // Index within the current animation
    frameCount  : byte;         // Updates since the last animation step
    moveCountX  : byte;         // Horizontal movement carried toward the next pixel
    moveCountY  : byte;         // Vertical movement carried toward the next pixel

    // Round and game state
    room        : byte;         // Maze cell containing the player's center
    startRoom   : byte;         // Entrance cell, updated on escape for the next maze
    deathTimer  : byte;         // Countdown until the death animation ends
    invincible  : boolean;      // Ignore otherwise fatal collisions
    score       : cardinal;     // Points earned across rounds
    levelOffset : word;         // Starting threshold until paid into the score
    firstMaze   : boolean;      // Remains true across deaths until first escape
    lives       : byte;         // Remaining lives
    bonus       : word;         // Maze bonus awarded on escape
    level       : byte;         // Current difficulty level
end;

// ============================================================================
// EVIL OTTO DATA
// ============================================================================

TOtto = record
    active         : boolean;  // True once Otto claims a hardware player
    x, y           : byte;     // PMG chase position before applying the bounce
    oldY           : byte;     // Last drawn Y for erasure and collisions, 255 before first draw

    // Arrival and movement timing
    spawnTimer     : word;     // Updates until the first spawn attempt
    moveTimer      : byte;     // Updates remaining before the next bounce step

    // Negative offsets lift Otto above his chase position.
    offsetY        : smallint; // Doubled when converting to PMG scanlines
    velocityY      : smallint; // Change in offset per bounce step
    chaseStepDue   : boolean;  // Alternate chase steps until no robots remain

    frame          : byte;     // 0 for landing, 1 for airborne
    projectileSlot : byte;     // Slots 0-2 map to P1-P3, 255 means unassigned
end;
