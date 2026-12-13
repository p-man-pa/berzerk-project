unit bz_globals;

interface

type
    {$i bz_types.inc}

const
    {$i bz_const.inc}  

var

    //-----------------------------------------------------------------------
    // PROJECTILE GLOBAL VARIABLES
    //-----------------------------------------------------------------------

    // Individual projectile records for each projectile slot
    Projectile0, Projectile1, Projectile2, Projectile3, Projectile4, Projectile5, Projectile6: TProjectile;

    // Array of pointers used to access the projectile pool
    Projectiles : array[0..PROJECTILE_MAX-1] of ^TProjectile;
    
    //-----------------------------------------------------------------------
    // MISC
    //-----------------------------------------------------------------------
    
    isTriggerPulled : boolean = false;
    stick           : byte absolute $278;
    ch              : byte absolute 764; // Atari OS Keyboard Code register

    //-----------------------------------------------------------------------
    // GLOBAL ENGINE VARIABLES
    //-----------------------------------------------------------------------
  
    custom_dlist    : array[0..202]  of byte absolute DISPLAY_LIST_ADDRESS;
    screen_buffer   : array[0..7039] of byte absolute VIDEO_RAM_ADDRESS;
    pmg_buffer      : array[0..2047] of byte absolute PMG_BASE_ADDRESS;
    hud_buffer      : array[0..HUD_SIZE-1]   of byte absolute HUD_SCREEN_ADDRESS;
    ScreenRowAddresses: array[0..175] of word absolute ROW_LOOKUP_ADDRESS;     // Pre-calculated screen line addresses for ANTIC E / Mode 7 (up to 175 lines or 240 lines)
    //screen_buffer   : array[0..7679] of byte absolute VIDEO_RAM_ADDRESS;
    
  
    //-----------------------------------------------------------------------
    // GAME SPECIFIC SETTINGS
    //-----------------------------------------------------------------------

    GameLevel           : byte = 0;         // incremented each time a room cleared
    GameSelection       : byte = 0;         // 0 = arcade, reserved for future use
    GamePaused          : boolean = false;  // game paused flag
    GameLevelComplete   : boolean = false;  // level complete flag
    GameState           : TGameState;
    GameHighScore       : word = 0;

    GameStartInvincible : boolean = PLAYER_START_INVINCIBLE;// start invincible
    GameStartScore      : word    = PLAYER_START_SCORE;     // starting score
    GameStartLives      : byte    = PLAYER_START_LIVES;     // starting lives
    GameStartLevel      : byte    = PLAYER_START_LEVEL;     // starting level
    GameStartRoom       : byte    = PLAYER_START_ROOM;      // starting room

    //-----------------------------------------------------------------------
    // PLAYER SPECIFIC VARIABLES
    //-----------------------------------------------------------------------

    Player              : TPlayer;  
    PlayerBulletCooldown: byte = 15;      // cooldown time between each shot
    bulletSoundTimer    : byte = 0;
    bulletSoundVol      : byte = 0;

    //-----------------------------------------------------------------------
    // OTTO SPECIFIC VARIABLE
    //-----------------------------------------------------------------------

    Otto                : TOtto;

    //-----------------------------------------------------------------------
    // ROBOT SPECIFIC VARIABLES
    //-----------------------------------------------------------------------

    robotActive       : array[0..ROBOT_MAX-1] of boolean;   // is the robot active or not
    robotX            : array[0..ROBOT_MAX-1] of byte;      // the robot's UL X position on the screen
    robotY            : array[0..ROBOT_MAX-1] of byte;      // the robot's UL Y position on the screen
    robotX2           : array[0..ROBOT_MAX-1] of byte;      // the robot's LR X position on the screen
    robotY2           : array[0..ROBOT_MAX-1] of byte;      // the robot's LR Y position on the screen
    robotCX           : array[0..ROBOT_MAX-1] of byte;      // the robot's center X position on the screen
    robotCY           : array[0..ROBOT_MAX-1] of byte;      // the robot's center Y position on the screen
    robotOldX         : array[0..ROBOT_MAX-1] of byte;      // the robot's previous UL X position on the screen
    robotOldY         : array[0..ROBOT_MAX-1] of byte;      // the robot's previous UL Y position on the screen
    robotState        : array[0..ROBOT_MAX-1] of byte;      // the robot's current state (see TSpriteState)
    robotFrame        : array[0..ROBOT_MAX-1] of byte;      // the robot's current animation frame
    robotOldFrame     : array[0..ROBOT_MAX-1] of byte;      // the robot's previous animation frame
    robotFrameCount   : array[0..ROBOT_MAX-1] of byte;      // the robot's current animation frame count
    robotAnim         : array[0..ROBOT_MAX-1] of byte;      // the robot's current animation (see TRobotAnim)
    robotOldAnim      : array[0..ROBOT_MAX-1] of byte;      // the robot's previous animation (see TRobotAnim)
    robotPlayerDir    : array[0..ROBOT_MAX-1] of byte;      // the direction the robot is moving towards the player (see TDirection)
    robotShotTimer    : array[0..ROBOT_MAX-1] of byte;      // the robot's current shot timer
    robotMoveTimer    : array[0..ROBOT_MAX-1] of byte;      // the robot's current move timer
    
    robotFullRenderScreenPtr : array[0..(ROBOT_MAX * 2)-1] of PByte;        // pre-calculated screen pointers for full robot render queue
    robotFullRenderSpritePtr : array[0..(ROBOT_MAX * 2)-1] of PByte;        // pre-calculated sprite pointers for full robot render queue
    robotEyeRenderScreenPtr  : array[0..(ROBOT_MAX * 2)-1] of PByte;        // pre-calculated screen pointers for robot eye render queue
    robotEyeRenderSpritePtr  : array[0..(ROBOT_MAX * 2)-1] of PByte;        // pre-calculated sprite pointers for robot eye render queue
    robotFullRenderExplosion : array[0..(ROBOT_MAX * 2)-1] of boolean;      // pre-calculated explosion flags for full robot render queue
    
    // Round state and robot type
    RobotCount          : byte; // Number of robots spawned
    RobotKillCount      : byte; // Number of robots destroyed
    RobotType           : byte; // Index into RobotTypes
    RobotColor          : byte; // Robot color
    RobotStartDelay     : byte; // Initial delay before robot activity

    // Movement
    RobotMoveDelay      : byte; // Frames between moves per robot
    RobotUpdateIndex    : byte; // Next robot considered for movement
    RobotMovedIndex     : byte; // Robot that moved this update; $FF if none

    // Firing and projectiles
    RobotFireIndex      : byte; // Next robot considered for firing
    RobotMaxLasers      : byte; // Maximum simultaneous robot lasers
    RobotLaserSpeed     : byte; // Movement steps per laser update
    RobotLaserDelay     : byte; // Global firing delay/countdown
//    RobotLaserMoveDelay : byte; // Frames between laser movement updates

    // Render queues
    RobotFullRenderCount : byte; // Number of queued full-sprite operations
    RobotEyeRenderCount  : byte; // Number of queued eye-only operations

implementation

end.