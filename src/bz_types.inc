
// ============================================================================
// COMMON TYPES
// ============================================================================

// Direction of movement or projectile travel.
// Supports 8-way movement plus a stationary state.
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

// Main game state machine. 
// Controls transitions between title, gameplay, and game-over screens.
TGameState = (
    GAME_STATE_TITLE,
    GAME_STATE_START,
    GAME_STATE_START_ROUND,
    GAME_STATE_PLAYING,
    GAME_STATE_ESCAPE,
    GAME_STATE_WIN,
    GAME_STATE_DEAD,
    GAME_STATE_OVER
);

// Sound effect identifiers used by the audio subsystem.
TSoundType = (
    SND_NONE,
    SND_PLAYER_LASER,
    SND_PLAYER_DIE,
    SND_ROBOT_LASER,
    SND_ROBOT_DIE
);


// ============================================================================
// PROJECTILE TYPES
// ============================================================================

// Identifies the occupant of a projectile slot.
TProjectileType = (
    ptNone,         // Slot is inactive and available for use
    ptRobotBullet,  // Projectile was fired by a robot
    ptPlayerBullet, // Projectile was fired by the player
    ptOtto          // Slot is being used by Evil Otto
);

// Stores the state and position of an individual projectile.
TProjectile = record             
    projectileType : TProjectileType;   // Identifies the type/owner category of the projectile
    x, y           : byte;              // Current PMG position
    oldY           : byte;              // Previous coordinates for erasing
    direction      : TDirection;        // Travel direction
    owner          : byte;              // Robot index that fired projectile
    moveCount      : byte;              // Fractional movement accumulator
end;


// ============================================================================
// SPRITE TYPES
// ============================================================================

// Shared animation and lifecycle states for players and robots.
TSpriteState = (
    psStanding,         // Stationary
    psMoving,           // Moving
    psFiring,           // Firing a projectile
    psExplodeStart,     // Beginning explosion
    psExploding,        // Explosion animation in progress
    psDead              // Dead or inactive
);

// Robot animation direction. 
// Used to select the appropriate robot sprite frames.
TRobotAnim = (
    raStand,            // Standing animation
    raLeft,             // Moving left
    raRight,            // Moving right
    raUp,               // Moving up
    raDown              // Moving down
);


// ============================================================================
// PLAYER DATA
// ============================================================================

TPlayer = record

    // Position and rendering coordinates
    x, y        : byte;         // Current player position
    OldY        : byte;         // Previous player Y position

    sx, sy      : byte;         // Secondary position coordinates
    oldSX, OldSY: byte;         // Previous secondary coordinates

    cx, cy      : byte;         // Center coordinates
    oldCX, OldCY: byte;         // Previous center coordinates

    // Movement and animation
    dir         : TDirection;   // Facing/movement direction
    state       : TSpriteState; // Current animation/lifecycle state
    frame       : byte;         // Current animation frame
    frameCount  : byte;         // Animation timing counter
    moveCountX  : byte;
    moveCountY  : byte;

    // Gameplay state
    room        : byte;         // Current maze cell
    startRoom   : byte;         // Room player started in
    deathTimer  : byte;         // Death animation timer

    invincible  : boolean;      // Temporary collision immunity
    score       : word;         // Total score
    lives       : byte;         // Remaining lives
    bonus       : word;         // Bonus score
    level       : byte;         // Current level
end;

TOtto = record
    active       : boolean;
    x, y         : byte;        // Position used to chase the player
    oldX, oldY   : byte;        // Previous drawn position for erasing

    spawnTimer   : word;        // Countdown until Otto appears
    moveTimer    : byte;        // Countdown between movement updates

    offsetY      : smallint;    // Bounce offset above chase position
    velocityY    : smallint;    // Vertical bounce velocity
    chaseStepDue : Boolean;     // Toggles each movement update so Otto chases every other update

    frame        : byte;        // 0 = squash, 1 = bounce
    projectileSlot : byte;      // 0–2 when allocated; 255 = none
end;
