unit bz_player_projectile;

interface

procedure player_projectile_fire;
procedure player_projectile_move;
procedure player_projectile_draw;
procedure player_projectile_erase(projectileNum: byte);
procedure player_projectile_check_collisions;

implementation

uses
    atari,
    b_pmg,
    bz_audio,
    bz_globals,
    bz_projectile,
    bz_robot;

{------------------------------------------------------------------------------
    player_projectile_fire

    Attempts to fire a player projectile.

    Player projectiles are restricted to projectile slots 5 and 6.
    The first available slot is initialized and fired.
------------------------------------------------------------------------------}
procedure player_projectile_fire;
var
    i, spawnX, spawnY : byte;
begin
    // Exit if the player is not in firing state or still cooling down from the previous shot
    if (Player.state <> psFiring) or (PlayerBulletCooldown > 0) then Exit;

    // Search only the projectile slots reserved for player bullets
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        // Check if this projectile slot is available
        if Projectiles[i]^.projectileType = ptNone then
        begin

            // Initialize this projectile slot as a player bullet
            Projectiles[i]^.projectileType  := ptPlayerBullet;

            // Calculate the bullet's starting position based on player direction
            spawnX := byte(shortint(Player.x) + PLAYER_BULLET_SPAWN_X[Player.dir]);
            spawnY := byte(shortint(Player.y) + PLAYER_BULLET_SPAWN_Y[Player.dir]);
            
            // Activate this projectile slot
            Projectiles[i]^.direction       := Player.dir;
            Projectiles[i]^.x               := spawnX;
            Projectiles[i]^.y               := spawnY;
            Projectiles[i]^.oldY            := 255;

            // Set the cooldown before the player can fire again
            PlayerBulletCooldown := PLAYER_BULLET_COOLDOWN;

            audio_play_sound(SND_PLAYER_LASER);

            // Only fire one projectile
            Break;
        end;
    end;
end;

{------------------------------------------------------------------------------
    player_projectile_move

    Moves all active player bullets in their current direction.
    Bullets that leave the playable area are deactivated.
------------------------------------------------------------------------------}
procedure player_projectile_move;
var
    i : byte; 
begin
    // Process only the projectile slots reserved for player bullets
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        // Only process active projectiles
        if Projectiles[i]^.projectileType = ptPlayerBullet then
        begin
            // Move the bullet horizontally and verically based on its direction
            Projectiles[i]^.x := byte(shortint(Projectiles[i]^.x) + MISSILE_DIR_X[Projectiles[i]^.direction]);
            Projectiles[i]^.y := byte(shortint(Projectiles[i]^.y) + MISSILE_DIR_Y[Projectiles[i]^.direction]);

            // Deactivate the bullet if it leaves the playable area
            if (Projectiles[i]^.x > PLAYFIELD_RIGHT)  or (Projectiles[i]^.x < PLAYFIELD_LEFT) or
               (Projectiles[i]^.y > PLAYFIELD_BOTTOM) or (Projectiles[i]^.y < PLAYFIELD_TOP)  then
            begin
                player_projectile_erase(i); // Remove the last rendered bullet
                projectile_reset(i);        // Return the projectile slot to its initial state
            end;
        end;
    end;
end;

{------------------------------------------------------------------------------
    player_projectile_draw

    Erases the previous position of each player bullet and draws active
    player bullets using hardware missiles M2 and M3.

    Projectile slot 5 maps to M2.
    Projectile slot 6 maps to M3.
------------------------------------------------------------------------------}
procedure player_projectile_draw;
var
    i             : byte;      // Projectile pool index
    missile       : byte;      // Hardware missile index (2 or 3)
    shift         : byte;
    mask          : byte;
    bulletGraphic : byte;      // Shifted missile graphics data
    p, f          : ^byte;     // PMG memory and graphics-data pointers
begin
    // Process the two projectile slots reserved for player bullets
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
      
        // Draw only active player bullets
        if Projectiles[i]^.projectileType = ptPlayerBullet then
        begin

            // Convert projectile slot 5/6 into hardware missile 2/3
            missile := PLAYER_BULLET_FIRST_MISSILE + (i - PLAYER_BULLET_FIRST);
            mask    := MISSILE_MASKS[missile];
            shift   := MISSILE_SHIFT[missile];

            p := pointer(PMG_BASE + PMG_OFFSET_MX + Projectiles[i]^.y);
            f := Missiles[Projectiles[i]^.direction];

            // Only erase and redraw the bullet if it has moved vertically
            if Projectiles[i]^.y <> Projectiles[i]^.oldY then
            begin
                player_projectile_erase(i);
                
                bulletGraphic := f^ shl shift;
                p^ := (p^ and mask) or bulletGraphic;                
                inc(p); inc(f);

                bulletGraphic := f^ shl shift;
                p^ := (p^ and mask) or bulletGraphic;
                inc(p); inc(f);

                bulletGraphic := f^ shl shift;
                p^ := (p^ and mask) or bulletGraphic;
                inc(p); inc(f);
                
                bulletGraphic := f^ shl shift;
                p^ := (p^ and mask) or bulletGraphic;
            end;

            // Set the horizontal position of the hardware missile
            PMG_hposm[missile] := Projectiles[i]^.x;

            //Projectiles[i]^.oldX := Projectiles[i]^.x;
            Projectiles[i]^.oldY := Projectiles[i]^.y;
        end;
    end;
end;

{------------------------------------------------------------------------------
    player_projectile_erase

    Erases the previous graphics for one player bullet from PMG memory.

    Projectile slots 5 and 6 map to hardware missiles M2 and M3.
------------------------------------------------------------------------------}
procedure player_projectile_erase(projectileNum: byte);
var
    missile : byte;      // Hardware missile index (2 or 3)
    mask    : byte;      // Missile mask
    p       : ^byte;     // Pointer to missile graphics memory
begin
    
    // Prevents accessing an invalid previous position
    if Projectiles[projectileNum]^.oldY = 255 then Exit;
    
    // Make sure this is a valid player bullet slot
    if (projectileNum >= PLAYER_BULLET_FIRST) and (projectileNum <= PLAYER_BULLET_LAST) then
    begin
        // Convert projectile slot 5/6 to hardware missile M2/M3 and grab the mask
        missile := PLAYER_BULLET_FIRST_MISSILE + (projectileNum - PLAYER_BULLET_FIRST);
        mask    := MISSILE_MASKS[missile];

        // Point to the beginning of the previous bullet graphics
        p := pointer(PMG_BASE + PMG_OFFSET_MX + Projectiles[projectileNum]^.oldY);

        // Clear this missile's bits from four PMG scanlines
        p^ := p^ and mask; inc(p);
        p^ := p^ and mask; inc(p);
        p^ := p^ and mask; inc(p);
        p^ := p^ and mask;

    end;
end;

{------------------------------------------------------------------------------
    player_projectile_check_collisions

    Checks active player bullets for collisions using the GTIA missile-to-
    playfield collision registers.

    Projectile slots 5 and 6 map to hardware missiles M2 and M3.
------------------------------------------------------------------------------}
procedure player_projectile_check_collisions;
var
    i                 : byte;      // Projectile pool index
    missile           : byte;      // Hardware missile index (M2 or M3)
    collisionValue    : byte;      // Collision bits reported by GTIA
    translatedBulletX : byte;      // Bullet X translated to bitmap coordinates
    translatedBulletY : byte;      // Bullet Y translated to bitmap coordinates
begin
    // Process only the projectile slots reserved for player bullets
    for i := PLAYER_BULLET_FIRST to PLAYER_BULLET_LAST do
    begin
        // Only check active player bullets
        if Projectiles[i]^.projectileType = ptPlayerBullet then
        begin
            // Convert projectile slot 5/6 to hardware missile M2/M3
            missile := PLAYER_BULLET_FIRST_MISSILE + (i - PLAYER_BULLET_FIRST);

            // Read the collision bits for this hardware missile
            asm
                ldy missile               // Load the missile index (0-3) into the Y register
                lda $D000,y               // Read hardware collision register (m0pf + Y)
                sta collisionValue        // Store the result back into your Pascal variable
            end;

            // Continue only if the bullet hit part of the playfield
            if collisionValue <> 0 then
            begin
                // Translate PMG coordinates into bitmap/playfield coordinates
                translatedBulletX := Projectiles[i]^.x - PMG_X_ORIGIN;
                translatedBulletY := Projectiles[i]^.y - PMG_Y_ORIGIN;

                // Remove the bullet from PMG memory
                player_projectile_erase(i);

                // Return this projectile slot to the available pool
                projectile_reset(i);

                // PF0 contains the software-drawn robots
                if (collisionValue and PF0_MASK) <> 0 then
                begin
                    robot_destroy(translatedBulletX, translatedBulletY, MISSILE_WIDTH, MISSILE_HEIGHT);
                end;

                // PF1 collision
                if (collisionValue and PF1_MASK) <> 0 then
                begin
                    // Currently no action
                end;

                // PF2 collision
                if (collisionValue and PF2_MASK) <> 0 then
                begin
                    // Currently no action
                end;

                // PF3 contains the maze/walls
                if (collisionValue and PF3_MASK) <> 0 then
                begin
                    // Bullet is already destroyed above
                end;
            end;
        end;
    end;
end;

end.