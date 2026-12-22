{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_const.inc
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Defines shared memory addresses, dimensions and gameplay settings.

    Responsibilities:
        - Describe the display layout and hardware sprite assignments.
        - Set movement, firing, animation and scoring parameters.
        - Map directions and difficulty levels to lookup table entries.

    Dependencies:
        Included in the const section of bz_globals.pas after bz_types.inc.

    Notes:
        Keep direction tables in TDirection order, including dirNone.
==============================================================================}

// ============================================================================
// SECTION 1 - GAME SETTINGS
// ============================================================================

GAME_VER = 1;
GAME_FPS = 60;  // Nominal updates per second for timing calculations

// Debug and release builds have independent starting settings.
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

// ============================================================================
// SECTION 2 - MEMORY MAP
// ============================================================================

MEM_PAGE_0 = $D8;   // Zero-page reference address
MEM_PAGE_6 = $600;  // Start of page six

HUD_CHARSET_ADDRESS  = $9400;  // Character set shared with the title screen
PMG_BASE_ADDRESS     = $9800;  // Aligned 2 KB player/missile region
DISPLAY_LIST_ADDRESS = $A000;  // Custom ANTIC display list
VIDEO_RAM_ADDRESS    = $A150;  // First playfield scanline
HUD_SCREEN_ADDRESS   = $BE00;  // HUD character codes
ROW_LOOKUP_ADDRESS   = $BE50;  // Playfield row address table
HIGH_SCORE_ADDRESS   = $BFB0;  // Ten session scores, ending at $BFFF
TITLE_BITMAP_ADDRESS = $C000;  // Title bitmap
TITLE_FONT_ADDRESS   = $C600;  // Title font ($C600-$C9FF), after the logo
SPEECH_BUFFER_ADDRESS = $8000; // Ordinary RAM playback buffer ($8000-$93FF)
GOT_INTRUDER_ADDRESS = $D800;  // Got Intruder PCM4 ($D800-$EB6E)
INTRUDER_ALERT_ADDRESS = $EB6F; // Intruder Alert PCM4 ($EB6F-$FB83)

// ============================================================================
// SECTION 3 - DISPLAY AND MAZE DIMENSIONS
// ============================================================================

// The 192-line display includes 176 ANTIC E scanlines and two 8-line HUD rows.
SCREEN_MAX_X   = 160;  // Pixels across the playfield
SCREEN_MAX_Y   = 192;  // Scanlines including the HUD
SCREEN_BYTES_X = 40;   // Bytes per ANTIC E scanline

MAZE_WIDTH  = 160;  // Playfield pixels
MAZE_HEIGHT = 175;  // Leaves one scanline before the HUD

// HUD dimensions are in characters. Each screen code occupies one byte.
HUD_COLUMNS      = 40;
HUD_ROWS         = 2;
HUD_SIZE         = HUD_COLUMNS * HUD_ROWS;
HUD_CHARSET_SIZE = 1024;  // Bytes in the character set buffer

// ============================================================================
// SECTION 4 - COLOR PALETTE
// ============================================================================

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

// ============================================================================
// SECTION 5 - PLAYER/MISSILE GRAPHICS (PMG)
// ============================================================================

// Projectile limits in PMG coordinates.
PLAYFIELD_LEFT   = 48;
PLAYFIELD_RIGHT  = 205;
PLAYFIELD_TOP    = 35;
PLAYFIELD_BOTTOM = 205;

// Single-line PMG uses bytes 768-2047 of the aligned 2 KB region.
// Four missiles share one page. Each hardware player has its own page.
PMG_SIZE      = 1280;  // Bytes of active graphics data
PMG_OFFSET_MX = 768;   // Shared missile page
PMG_OFFSET_P0 = 1024;  // First hardware player page
PMG_OFFSET_P1 = 1280;
PMG_OFFSET_P2 = 1536;
PMG_OFFSET_P3 = 1792;

// Subtract these origins to convert PMG coordinates to playfield coordinates.
PMG_X_ORIGIN = 48;
PMG_Y_ORIGIN = 31;

// ============================================================================
// SECTION 6 - HARDWARE COLLISION MASKS
// ============================================================================

// GTIA collision bits for playfields (PF) and hardware players (P).
PF0_MASK = $01;
PF1_MASK = $02;
PF2_MASK = $04;
PF3_MASK = $08;

P0_MASK  = $01;
P1_MASK  = $02;
P2_MASK  = $04;
P3_MASK  = $08;

// ============================================================================
// SECTION 7 - PROJECTILES
// ============================================================================

// Slots 0-2 share P1-P3 with Otto. Slots 3-4 use M0-M1 and 5-6 use M2-M3.
PROJECTILE_MAX              = 7;

ROBOT_BULLET_FIRST          = 0;
ROBOT_BULLET_LAST           = 4;

ROBOT_BULLET_PMG_OFFSET : array[0..2] of word =
    (
        PMG_OFFSET_P1,
        PMG_OFFSET_P2,
        PMG_OFFSET_P3
    );

PLAYER_BULLET_FIRST         = 5;
PLAYER_BULLET_LAST          = 6;
PLAYER_BULLET_COOLDOWN      = 15;  // Updates between shots
PLAYER_BULLET_FIRST_MISSILE = 2;   // First hardware missile for player shots

MISSILE_WIDTH  = 2;  // Pixels
MISSILE_HEIGHT = 4;  // Scanlines

// Each mask clears one missile pair while preserving the other three.
// The corresponding shift places the new two-bit pattern in that pair.
MISSILE_MASKS: array[0..3] of byte = ($FC, $F3, $CF, $3F);
MISSILE_SHIFT: array[0..3] of byte = (0, 2, 4, 6);

// ============================================================================
// SECTION 8 - PLAYER
// ============================================================================

PLAYER_WIDTH        = 8;    // Sprite width in pixels
PLAYER_HEIGHT       = 17;   // Sprite height in scanlines
PLAYER_PMG_X_OFF    = 48;   // Subtract from PMG X for playfield X
PLAYER_PMG_Y_OFF    = 31;   // Subtract from PMG Y for playfield Y
PLAYER_FRAMES       = 4;    // Frames in the walking cycle
PLAYER_MAX          = 2;    // Reserved for multiplayer support

PLAYER_ANIM_SPEED   = 4;    // Updates between animation frames
PLAYER_MOVE_SPEED_X = 16;   // Accumulator threshold for one horizontal pixel
PLAYER_MOVE_SPEED_Y = 12;   // Accumulator threshold for one vertical scanline
PLAYER_DEATH_TIME   = 120;  // Two seconds at 60 updates per second

// ============================================================================
// SECTION 9 - ROBOTS
// ============================================================================

ROBOT_POINTS         = 50;  // Points per robot destroyed
ROBOT_BONUS_POINTS   = 10;  // Bonus per starting robot when the maze is cleared

ROBOT_MIN            = 4;   // Minimum number of robots per board
ROBOT_MAX            = 11;  // Maximum number of robots per board
ROBOT_ANIM_SPEED     = 6;   // Updates between animation frames
ROBOT_EXPLODE_SPEED  = 2;   // Base delay before adding half the surviving count
ROBOT_FIRE_TOLERANCE = 4;   // Allowed deviation from a firing line
ROBOT_FIRE_DURATION  = 10;  // Updates before releasing a shot

// ============================================================================
// SECTION 10 - ROBOT SPRITE LAYOUT
// ============================================================================

// Each shifted sprite row includes space for pixels crossing a byte boundary.
// Keep row widths in sync with the unrolled XOR loops in bz_robot_render.
ROBOT_WIDTH              = 8;   // Sprite width in pixels
ROBOT_HEIGHT             = 11;  // Sprite height in scanlines
ROBOT_BYTES              = 3;   // Bytes used for each scanline
ROBOT_FRAME_SIZE         = 33;  // 11 lines * 3 bytes

// Animation lengths count steps, including repeated poses.
ROBOT_STAND_FRAMES       = 6;   // Stationary animation
ROBOT_LEFT_FRAMES        = 2;   // Walking left
ROBOT_RIGHT_FRAMES       = 2;   // Walking right
ROBOT_UP_FRAMES          = 4;   // Walking up
ROBOT_DOWN_FRAMES        = 4;   // Walking down
ROBOT_TOTAL_FRAMES       = ROBOT_STAND_FRAMES + ROBOT_LEFT_FRAMES +
                           ROBOT_RIGHT_FRAMES + ROBOT_UP_FRAMES + ROBOT_DOWN_FRAMES;
// Each shift bank stores 14 images. Four vertical steps reuse standing poses.
ROBOT_STORED_FRAMES      = 14;
ROBOT_SPRITE_SIZE        = ROBOT_STORED_FRAMES * ROBOT_FRAME_SIZE;

// First step of each sequence in RobotFrameOffset (bz_robot.pas).
ROBOT_STAND_START        = 0;   // Frames 0-5
ROBOT_LEFT_START         = 6;   // Frames 6-7
ROBOT_RIGHT_START        = 8;   // Frames 8-9
ROBOT_UP_START           = 10;  // Frames 10-13
ROBOT_DOWN_START         = 14;  // Frames 14-17

// Exploding robot sprite dimensions
ROBOT_EXPLOSION_WIDTH       = 16;  // Explosion width in pixels
ROBOT_EXPLOSION_HEIGHT      = 16;  // Explosion height in scanlines
ROBOT_EXPLOSION_BYTES       = 5;   // Bytes used for each scanline
ROBOT_EXPLOSION_FRAMES      = 3;   // Exploding animation
ROBOT_EXPLOSION_FRAME_SIZE  = ROBOT_EXPLOSION_HEIGHT * ROBOT_EXPLOSION_BYTES;
ROBOT_EXPLOSION_SIZE        = ROBOT_EXPLOSION_FRAMES * ROBOT_EXPLOSION_FRAME_SIZE;

// ============================================================================
// SECTION 11 - ROBOT DIFFICULTY LEVELS
// ============================================================================

// RobotTypes row count and zero-based column indices.
ROBOT_TYPE_COUNT       = 14;
ROBOT_TYPE_THRESHOLD   = 0;
ROBOT_TYPE_COLOR       = 1;
ROBOT_TYPE_MAX_LASERS  = 2;
ROBOT_TYPE_LASER_SPEED = 3;
ROBOT_TYPE_START_DELAY = 4;
ROBOT_TYPE_LASER_DELAY = 5;

// Keep scores in ascending order. The title screen previews the row color.
// Speed selects the laser movement profile. Startup and cooldown count updates.
RobotTypes : array[0..13, 0..5] of word =
(
    // Score Color             Lasers  Speed  Startup  Cooldown
    (    0, COLOR_YELLOW,          0,     0,      80,       80),
    (  300, COLOR_RED,             1,     1,      80,       80),
    ( 1500, COLOR_TEAL,            2,     1,      20,       20),
    ( 3000, COLOR_GREEN,           3,     1,      10,       10),
    ( 4500, COLOR_PURPLE,          4,     1,      10,       10),
    ( 6000, COLOR_YELLOW,          5,     1,      15,       15),
    ( 7500, COLOR_WHITE,           1,     2,      60,       60),
    ( 9000, COLOR_ORANGE,          1,     2,      50,       50),
    (10000, COLOR_TURQUOISE,       2,     2,      35,       35),
    (11000, COLOR_PINK,            3,     2,      25,       25),
    (13000, COLOR_GREY,            4,     2,      20,       20),
    (15000, COLOR_VIOLET,          5,     2,      15,       15),
    (17000, COLOR_BLUE,            5,     2,      10,       10),
    (19000, COLOR_CYAN,            5,     2,       5,        5)
);

// ============================================================================
// SECTION 12 - DIRECTION LOOKUP TABLES
// ============================================================================

// Signed horizontal and vertical steps indexed by TDirection.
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
