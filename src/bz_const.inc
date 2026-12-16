// ; ============================================================================
// ; project wide constants
// ; ============================================================================

MEM_PAGE_0 = $D8;   // can use $D8 - $FF (40 bytes)
MEM_PAGE_6 = $600;  // can use $600 - $6FF (256 bytes)

GAME_VER = 1;
GAME_FPS = 60;

{$IFDEF DEBUG}
    PLAYER_START_INVINCIBLE = True;
    PLAYER_START_SCORE      = 0;
    PLAYER_START_LIVES      = 3;
    PLAYER_START_LEVEL      = 1;
    PLAYER_START_ROOM       = 5;
{$ELSE}
    PLAYER_START_INVINCIBLE = False;
    PLAYER_START_SCORE      = 0;
    PLAYER_START_LIVES      = 3;
    PLAYER_START_LEVEL      = 1;
    PLAYER_START_ROOM       = 5;
{$ENDIF}

JOY_BUTTON_PRESSED = 0;

// ; ============================================================================
// ; ABSOLUTE MEMORY LOCATIONS
// ; ============================================================================

HUD_CHARSET_ADDRESS   = $9400;  // HUD character set
PMG_BASE_ADDRESS      = $9800;  // Start of PMG
DISPLAY_LIST_ADDRESS  = $A000;  // Display list location
VIDEO_RAM_ADDRESS     = $A150;  // Start of Main Screen RAM
HUD_SCREEN_ADDRESS    = $BE00;  // Start of HUD
ROW_LOOKUP_ADDRESS    = $BE50;  // Start of ScreenRowAddresses
TITLE_BITMAP_ADDRESS  = $C000;  // Start of the title bitmap
TITLE_FONT_ADDRESS    = $E000;  // Where the title page font is loaded

HUD_COLUMNS           = 40;
HUD_ROWS              = 2;
HUD_SIZE              = HUD_COLUMNS * HUD_ROWS;
HUD_CHARSET_SIZE      = 1024;

// ; ============================================================================
// ; MAZE
// ; ============================================================================

MAZE_WIDTH          = 160;      // Width of the maze
MAZE_HEIGHT         = 175;      // Height of the maze

// ; ============================================================================
// ; DISPLAY
// ; ============================================================================

// ; ANTIC Mode E Fixed Screen Resolution display dimensions (do not change these without also changing the custom display list)
SCREEN_MAX_X        = 160;      // 160 pixels across (40 bytes total)
SCREEN_MAX_Y        = 192;      // 192 scanlines high
SCREEN_BYTES_X      = 40;       // bytes per row 

MIN_X               = 0; 
MAX_X               = MAZE_WIDTH-3;   // max width minus 3 horizontal bytes width (12 pixels)
MIN_Y               = 0; 
MAX_Y               = MAZE_HEIGHT-12; // maze height minus 12 lines sprite height

COLOR_BLACK       = $00;
COLOR_BROWN       = $24;
COLOR_RED         = $46;
COLOR_TEAL        = $B6;
COLOR_GREEN       = $CA;
COLOR_LIGHT_GREEN = $CA;
COLOR_PURPLE      = $66;
COLOR_YELLOW      = $FC;
COLOR_WHITE       = $0E;
COLOR_PINK        = $4A;
COLOR_GREY        = $08;
COLOR_CYAN        = $9C;
COLOR_BLUE        = $83;
COLOR_LIGHT_BLUE  = $83;
COLOR_ORANGE      = $3C;
COLOR_TURQUOISE   = $AC;
COLOR_VIOLET      = $6A;

// ; ============================================================================
// ; PMG
// ; ============================================================================

// ; PLAYFIELD (PMG) BOUNDARIES
PLAYFIELD_LEFT   = 48;      // Left edge of playable area
PLAYFIELD_RIGHT  = 205;     // Right edge of playable area
PLAYFIELD_TOP    = 35;      // Top edge of playable area
PLAYFIELD_BOTTOM = 205;     // Bottom edge of playable area

// ; PMG OFFSETS 
PMG_SIZE = 1280;            // single line uses 768 to 2048
PMG_OFFSET_MX = 768;        // missile offsets
PMG_OFFSET_P0 = 1024;       // player offsets
PMG_OFFSET_P1 = 1280;
PMG_OFFSET_P2 = 1536;
PMG_OFFSET_P3 = 1792;

PMG_X_ORIGIN  = 48;   // PMG offset to screen
PMG_Y_ORIGIN  = 31;


// ; ============================================================================
// ; PROJECTILE CONSTANTS 
// ; ============================================================================

PROJECTILE_MAX              = 7;    // Total number of hardware projectile slots available

ROBOT_BULLET_FIRST          = 0;    // First slot reserved for robot bullets
ROBOT_BULLET_LAST           = 4;    // Last slot reserved for robot bullets
ROBOT_BULLET_PMG_OFFSET : array[0..2] of word =
    (
        PMG_OFFSET_P1,
        PMG_OFFSET_P2,
        PMG_OFFSET_P3
    );

PLAYER_BULLET_FIRST         = 5;    // First slot reserved for player bullets
PLAYER_BULLET_LAST          = 6;    // Last slot reserved for player bullets
PLAYER_BULLET_COOLDOWN      = 15;   // Frames before the player can fire again
PLAYER_BULLET_FIRST_MISSILE = 2;    // First hardware missile used by player bullets

// ; There are four different missile masks: 0 = 11111100, 1 = 11110011, 2 = 11001111, 3 = 00111111
MISSILE_MASKS: array[0..3] of byte = ($FC, $F3, $CF, $3F);
MISSILE_SHIFT: array[0..3] of byte = (0, 2, 4, 6);

// Horizontal spawn offset relative to Player.x for each firing direction
PLAYER_BULLET_SPAWN_X: array[0..8] of shortint = (
    6,      // dirUp
    5,      // dirDown
    6,      // dirRight
   -2,      // dirLeft
    7,      // dirUpRight
    7,      // dirDownRight
   -1,      // dirUpLeft
   -1,      // dirDownLeft
    0       // dirNone
);

// Vertical spawn offset relative to Player.y for each firing direction
PLAYER_BULLET_SPAWN_Y: array[0..8] of shortint = (
    2,      // dirUp
    6,      // dirDown
    3,      // dirRight
    3,      // dirLeft
   -1,      // dirUpRight
    6,      // dirDownRight
   -1,      // dirUpLeft
    6,      // dirDownLeft
    0       // dirNone
);


// ; ============================================================================
// ; OTTO CONSTANTS & MOVEMENT LOOKUP TABLES
// ; ============================================================================

OTTO_HEIGHT         = 8;
OTTO_MOVE_DELAY     = 2;
OTTO_JUMP_VELOCITY  = 6;
OTTO_GRAVITY        = 1;
OTTO_SPAWN_DELAYS : array[0..11] of word = (16, 616, 616, 616, 736, 856, 976, 1096, 1216, 1336, 1456, 1832);

// ; ============================================================================
// ; ROBOT CONSTANTS & MOVEMENT LOOKUP TABLES
// ; ============================================================================

ROBOT_POINTS             = 50;  // Points per robot destroyed
ROBOT_BONUS_POINTS       = 10;  // Bonus points per robot destroyed

ROBOT_MIN                = 4;    // Minimum number of robots per board
ROBOT_MAX                = 11;   // Maximum number of robots per board
ROBOT_MOVE_SPEED_X       = 3.2;  // Fraction accumulation threshold required to step one horizontal pixel
ROBOT_MOVE_SPEED_Y       = 2.4;  // Fraction accumulation threshold required to step one vertical pixel
ROBOT_ANIM_SPEED         = 6;    // Frame interval required to advance the sprite animation index
ROBOT_EXPLODE_SPEED      = 2;  
ROBOT_EXPLODE_OFFSET_X   = 3;
ROBOT_EXPLODE_OFFSET_Y   = 1;
ROBOT_COLOR_REG          = 1;    // Robots use color register 1, maxe uses color reg 3
ROBOT_COLLISION_MARGIN_X = 4;    // Horiz trailing edge buffer
ROBOT_COLLISION_MARGIN_Y = 10;    // Vert trailing edge buffer MAY NEED TO BR 10
ROBOT_FIRE_TOLERANCE = 4;
ROBOT_FIRE_DURATION = 10;

ROBOT_TYPE_COUNT        = 14;  // the number of robot types
ROBOT_TYPE_THRESHOLD    = 0;
ROBOT_TYPE_COLOR        = 1;
ROBOT_TYPE_MAX_LASERS   = 2;
ROBOT_TYPE_LASER_SPEED  = 3;
ROBOT_TYPE_START_DELAY  = 4;
ROBOT_TYPE_LASER_DELAY  = 5;

// ; Normal robot sprite dimensions
ROBOT_WIDTH              = 8;   // Sprite width in pixels
ROBOT_HEIGHT             = 11;  // Sprite height in scanlines
ROBOT_BYTES              = 3;   // Bytes used for each scanline
ROBOT_FRAME_SIZE         = 33;  // 11 lines * 3 bytes

// ; Normal robot animation frames
ROBOT_STAND_FRAMES       = 6;   // Stationary animation
ROBOT_LEFT_FRAMES        = 2;   // Walking left
ROBOT_RIGHT_FRAMES       = 2;   // Walking right
ROBOT_UP_FRAMES          = 4;   // Walking up
ROBOT_DOWN_FRAMES        = 4;   // Walking down
ROBOT_TOTAL_FRAMES       = ROBOT_STAND_FRAMES + ROBOT_LEFT_FRAMES + ROBOT_RIGHT_FRAMES + ROBOT_UP_FRAMES + ROBOT_DOWN_FRAMES;
ROBOT_SPRITE_SIZE        = 594; // 18 frames * 33 bytes

// ; Starting frame within the combined sprite bank
ROBOT_STAND_START        = 0;   // Frames 0-5
ROBOT_LEFT_START         = 6;   // Frames 6-7
ROBOT_RIGHT_START        = 8;   // Frames 8-9
ROBOT_UP_START           = 10;  // Frames 10-13
ROBOT_DOWN_START         = 14;  // Frames 14-17

// ; Exploding robot sprite dimensions
ROBOT_EXPLOSION_WIDTH       = 16;  // Explosion width in pixels
ROBOT_EXPLOSION_HEIGHT      = 16;  // Explosion height in scanlines
ROBOT_EXPLOSION_BYTES       = 5;   // Bytes used for each scanline
ROBOT_EXPLOSION_FRAMES      = 3;   // Exploding animation
ROBOT_EXPLOSION_FRAME_SIZE  = ROBOT_EXPLOSION_HEIGHT * ROBOT_EXPLOSION_BYTES;
ROBOT_EXPLOSION_SIZE        = ROBOT_EXPLOSION_FRAMES * ROBOT_EXPLOSION_FRAME_SIZE;

// ; First frame of each animation in the combined sprite bank
RobotAnimStart : array[0..4] of byte = (
    ROBOT_STAND_START,
    ROBOT_LEFT_START,
    ROBOT_RIGHT_START,
    ROBOT_UP_START,
    ROBOT_DOWN_START
);

// ; Number of frames in each animation
RobotAnimFrames : array[0..4] of byte = (
    ROBOT_STAND_FRAMES,
    ROBOT_LEFT_FRAMES,
    ROBOT_RIGHT_FRAMES,
    ROBOT_UP_FRAMES,
    ROBOT_DOWN_FRAMES
);

// score threshold 
// robot color
// max lasers on screen 
// laser speed
// robot level start delay
// firing cooldown delay 
RobotTypes : array[0..13, 0..5] of word =
    (
        (    0, COLOR_YELLOW,   0, 0, 80, 80 ),
        (  300, COLOR_RED,      1, 1, 80, 80 ),
        ( 1500, COLOR_TEAL,     2, 1, 20, 20 ),
        ( 3000, COLOR_GREEN,    3, 1, 10, 10 ),
        ( 4500, COLOR_PURPLE,   4, 1, 10, 10 ),
        ( 6000, COLOR_YELLOW,   5, 1, 15, 15 ),
        ( 7500, COLOR_WHITE,    1, 2, 60, 60 ),
        ( 9000, COLOR_ORANGE,   1, 2, 50, 50 ),
        (10000, COLOR_TURQUOISE,2, 2, 35, 35 ),
        (11000, COLOR_PINK,     3, 2, 25, 25 ),
        (13000, COLOR_GREY,     4, 2, 20, 20 ),
        (15000, COLOR_VIOLET,   5, 2, 15, 15 ),
        (17000, COLOR_BLUE,     5, 2, 10, 10 ),
        (19000, COLOR_CYAN,     5, 2,  5,  5 )
    );

// Robot projectile spawn offsets relative to robotX/Y, adjusted for PMG graphics
// Direction order: Up, Down, Right, Left, UpRight, DownRight, UpLeft, DownLeft, None

// GOOD: L,R,U,D,UL,
ROBOT_SPAWN_OFFSET_X : array[0..8] of shortint = (7, 7, 1, -1, 1, 1, -1, -1, 0);
ROBOT_SPAWN_OFFSET_Y : array[0..8] of shortint = (-4, 7, 7, 7, 0, 7, 0, 7, 0);

// Left and Right are good
ROBOT_PLAYER_GFX_X   : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);
ROBOT_PLAYER_GFX_Y   : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);

// NON TESTED YET
ROBOT_MISSILE_GFX_X  : array[0..8] of shortint     = (-1, -1, 7, 0, 7, 7, 0, 0, 0);
ROBOT_MISSILE_GFX_Y  : array[0..8] of shortint     = (0, 0, 0, 0, 0, 0, 0, 0, 0);

// ; ============================================================================
// ; PLAYER CONSTANTS & LOOKUP TABLES
// ; ============================================================================

PLAYER_WIDTH        = 8;    // Horizontal size of the player's sprite graphic
PLAYER_HEIGHT       = 17;   // Vertical size of the player's sprite graphic in scanlines
PLAYER_PMG_X_OFF    = 48;   // PMG offset to screen
PLAYER_PMG_Y_OFF    = 31;
PLAYER_FRAMES       = 4;    // Total number of sprite images available for the player's walking loop
PLAYER_COLOR        = $CC;  // Player sprite classic Berzerk green/yellow color
PLAYER_START_X      = 60;   // Player sprite starting X position
PLAYER_START_Y      = 110;  // Player sprite starting Y position
PLAYER_MAX          = 2;    // Maximum number of players
PLAYER_MAX_BULLETS  = 2;    // Maximum number of bullets a player can shoot

PLAYER_ANIM_SPEED    = 4;   // Frame interval required to advance the player's sprite animation index
PLAYER_MOVE_SPEED_X  = 16;  // Accumulation threshold required to step one horizontal pixel
PLAYER_MOVE_SPEED_Y  = 12;  // Accumulation threshold required to step one vertical pixel
PLAYER_EXPLODE_SPEED = 2;
PLAYER_DEATH_TIME    = 120; // 2 seconds

{ PMG screen boundaries }
PLAYER_MIN_X = PMG_X_ORIGIN - (PLAYER_WIDTH shr 1);
PLAYER_MAX_X = MAZE_WIDTH  + PMG_X_ORIGIN - (PLAYER_WIDTH shr 1);
PLAYER_MIN_Y = PMG_Y_ORIGIN - (PLAYER_HEIGHT shr 2);
PLAYER_MAX_Y = MAZE_HEIGHT + PMG_Y_ORIGIN - PLAYER_HEIGHT + (PLAYER_HEIGHT shr 2);

PF0_MASK = $01;
PF1_MASK = $02;
PF2_MASK = $04;
PF3_MASK = $08;

P0_MASK  = $01;
P1_MASK  = $02;
P2_MASK  = $04;
P3_MASK  = $08;

// ; Create Lookup Tables for X and Y speed offsets mapped to the TDirection enum index
DIR_X: array[0..8] of shortint = (
    0,   // dirUp
    0,   // dirDown
    1,   // dirRight
   -1,   // dirLeft
    1,   // dirUpRight
    1,   // dirDownRight
   -1,   // dirUpLeft
   -1,   // dirDownLeft
    0    // dirNone
);

DIR_Y: array[0..8] of shortint = (
   -1,   // dirUp
    1,   // dirDown
    0,   // dirRight
    0,   // dirLeft
   -1,   // dirUpRight
    1,   // dirDownRight
   -1,   // dirUpLeft
    1,   // dirDownLeft
    0    // dirNone
);

// ; ============================================================================
// ; MISSILE CONSTANTS & LOOKUP TABLES
// ; ============================================================================

MISSILE_COOLDOWN = 15;  // ; FPS cooldown before shooting may contine
MISSILE_WIDTH = 2;
MISSILE_HEIGHT = 4;

// Horizontal missile spawning adjustment offsets relative to Player.x
SPAWN_OFFSET_X: array[0..8] of shortint = (
    6,   // dirUp
    5,   // dirDown
    6,   // dirRight (Spawn at the front edge of player width)
    -2,  // dirLeft  (Spawn slightly behind player left edge)
    7,   // dirUpRight
    7,   // dirDownRight
    -1,  // dirUpLeft
    -1,  // dirDownLeft
    0    // dirNone
);

// Vertical missile spawning adjustment offsets relative to Player.y
SPAWN_OFFSET_Y: array[0..8] of shortint = (
    2,   // dirUp
    6,  // dirDown
    3,   // dirRight
    3,   // dirLeft
    -1,  // dirUpRight
    8,  // dirDownRight
    -1,  // dirUpLeft
    8,  // dirDownLeft
    0    // dirNone
);

// ============================================================
// PROJECTILE FRACTIONAL MOVEMENT
// ============================================================
// Movement expressed in quarter-pixel units.
// 4 units = 1 pixel.

LASER_MOVE_SHIFT = 2;
LASER_MOVE_MASK  = 3;

// Keep whole steps within wall thickness: 2 pixels X, 3 scanlines Y.
// Horizontal laser movement
LASER_SPEED_SLOW_X = 4;     // 1.00 pixels per update
LASER_SPEED_FAST_X = 8;     // 2.00 pixels per update

// Vertical laser movement
LASER_SPEED_SLOW_Y = 5;     // 1.25 pixels per update
LASER_SPEED_FAST_Y = 10;    // 2.50 pixels per update

// Equal X and Y steps follow the robot's diagonal alignment test.
LASER_SPEED_SLOW_DIAG = 3;  // 0.75 pixels per axis per update
LASER_SPEED_FAST_DIAG = 6;  // 1.50 pixels per axis per update
