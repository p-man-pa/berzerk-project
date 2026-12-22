{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_globals.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Shares game state and hardware buffers across the game units.

    Responsibilities:
        - Map the display, HUD and player/missile graphics (PMG) buffers.
        - Store round settings, actor state and projectile slots.
        - Pass queued drawing operations from bz_robot to bz_robot_render.

    Dependencies:
        bz_types.inc and bz_const.inc

    Notes:
        Robot and projectile arrays use separate index ranges.
==============================================================================}
unit bz_globals;

interface

type
    {$i bz_types.inc}

const
    {$i bz_const.inc}

var

    // ========================================================================
    // PROJECTILE SLOTS
    // ========================================================================

    // A slot index identifies the same shot across all parallel arrays.
    // Slots 0-2 use hardware players P1-P3. Otto can claim one of these.
    // Robot shots also use M0-M1 (slots 3-4). Player shots use M2-M3 (5-6).

    projectileType      : array[0..PROJECTILE_MAX-1] of byte; // Slot type and availability
    projectileX         : array[0..PROJECTILE_MAX-1] of byte; // Horizontal PMG position
    projectileY         : array[0..PROJECTILE_MAX-1] of byte; // Vertical PMG position
    projectileOldY      : array[0..PROJECTILE_MAX-1] of byte; // Previous Y for sprite erasure
    projectileDirection : array[0..PROJECTILE_MAX-1] of byte; // Direction of travel
    projectileOwner     : array[0..PROJECTILE_MAX-1] of byte;  // Firing robot index recorded at spawn
    projectileMoveCount : array[0..PROJECTILE_MAX-1] of byte; // Fractional movement accumulator

    // ========================================================================
    // FIXED MEMORY BUFFERS
    // ========================================================================

    // These absolute declarations map existing addresses. They do not
    // prevent other allocations from overlapping the same memory.
    // bz_display builds the display list and the scanline address table.
    custom_dlist        : array[0..202]  of byte absolute DISPLAY_LIST_ADDRESS;
    screen_buffer       : array[0..7039] of byte absolute VIDEO_RAM_ADDRESS;  // 176 scanlines of 40 bytes each
    pmg_buffer          : array[0..2047] of byte absolute PMG_BASE_ADDRESS;  // 2 KB PMG region shared with b_pmg
    hud_buffer          : array[0..HUD_SIZE-1]   of byte absolute HUD_SCREEN_ADDRESS;  // Two rows of 40 character codes
    ScreenRowAddresses  : array[0..175] of word absolute ROW_LOOKUP_ADDRESS;  // ANTIC E row starts, indexed 0-175

    // ========================================================================
    // GAME STATE AND STARTING SETTINGS
    // ========================================================================

    GameState           : TGameState;
    GameHighScore       : cardinal = 0;
    // player_init copies these defaults into Player for a new game.
    // The title screen can change GameStartLevel before play begins.
    GameStartInvincible : boolean = PLAYER_START_INVINCIBLE;
    GameStartScore      : cardinal = PLAYER_START_SCORE;
    GameStartLives      : byte    = PLAYER_START_LIVES;
    GameStartLevel      : byte    = PLAYER_START_LEVEL;  // One-based level selection
    GameStartRoom       : byte    = PLAYER_START_ROOM;  // Initial entrance cell, indexed 0-14

    // ========================================================================
    // PLAYER
    // ========================================================================

    Player              : TPlayer;
    PlayerBulletCooldown: byte = PLAYER_BULLET_COOLDOWN;  // Updates remaining before the next shot

    // ========================================================================
    // EVIL OTTO
    // ========================================================================

    Otto                : TOtto;

    // ========================================================================
    // ROBOT STATE
    // ========================================================================

    // One index per robot. Coordinates are relative to the playfield.
    // X/Y are the upper-left corner and CX/CY are the center.
    robotActive       : array[0..ROBOT_MAX-1] of boolean;  // Slot in use
    robotX            : array[0..ROBOT_MAX-1] of byte;
    robotY            : array[0..ROBOT_MAX-1] of byte;
    robotX2           : array[0..ROBOT_MAX-1] of byte;  // X plus sprite width
    robotY2           : array[0..ROBOT_MAX-1] of byte;  // Y plus sprite height
    robotCX           : array[0..ROBOT_MAX-1] of byte;
    robotCY           : array[0..ROBOT_MAX-1] of byte;
    robotOldX         : array[0..ROBOT_MAX-1] of byte;  // Previously drawn X
    robotOldY         : array[0..ROBOT_MAX-1] of byte;  // Previous Y, or 255 before the first draw
    robotState        : array[0..ROBOT_MAX-1] of byte;  // Current sprite state
    robotFrame        : array[0..ROBOT_MAX-1] of byte;  // Frame within the animation
    robotOldFrame     : array[0..ROBOT_MAX-1] of byte;  // Last rendered frame
    robotFrameCount   : array[0..ROBOT_MAX-1] of byte;  // Animation counter or firing countdown
    robotAnim         : array[0..ROBOT_MAX-1] of byte;  // Current animation (TRobotAnim)
    robotOldAnim      : array[0..ROBOT_MAX-1] of byte;  // Last rendered animation
    robotMoveTimer    : array[0..ROBOT_MAX-1] of byte;  // Movement countdown
    robotShotTimer    : array[0..ROBOT_MAX-1] of byte;  // Firing cooldown
    robotFiringDir    : array[0..ROBOT_MAX-1] of byte;  // Locked firing direction (TDirection)

    // ========================================================================
    // ROBOT XOR QUEUES
    // ========================================================================

    // bz_robot queues up to two operations per robot to erase the old
    // image and draw the new one. bz_robot_render reads them after the DLI.
    // Eye pointers already address the second scanline.
    robotFullRenderScreenPtr : array[0..(ROBOT_MAX * 2)-1] of PByte;
    robotFullRenderSpritePtr : array[0..(ROBOT_MAX * 2)-1] of PByte;
    robotEyeRenderScreenPtr  : array[0..(ROBOT_MAX * 2)-1] of PByte;
    robotEyeRenderSpritePtr  : array[0..(ROBOT_MAX * 2)-1] of PByte;
    robotFullRenderExplosion : array[0..(ROBOT_MAX * 2)-1] of boolean;

    // ========================================================================
    // ROUND SETTINGS AND QUEUE COUNTS
    // ========================================================================

    RobotCount          : byte;     // Number of robots spawned
    RobotKillCount      : byte;     // Number of robots destroyed
    RobotType           : byte;     // Zero-based row in RobotTypes
    RobotColor          : byte;     // Robot color
    RobotStartDelay     : byte;     // Remaining startup freeze frames

    // Movement
    RobotMoveDelay      : byte;     // Movement countdown reset value
    RobotUpdateIndex    : byte;     // Next robot considered for movement
    RobotMovedIndex     : byte;     // Robot that moved this update; $FF if none

    // Firing and projectiles
    RobotMaxLasers      : byte;     // Maximum simultaneous robot lasers
    RobotLaserSpeed     : byte;     // Speed selector. Value 2 selects fast movement
    RobotLaserDelay     : byte;     // Configured delay between robot shots

    // Render queues
    RobotFullRenderCount : byte;    // Number of queued full-sprite operations
    RobotEyeRenderCount  : byte;    // Number of queued eye-only operations

implementation

end.
