{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_audio.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Play POKEY effects and queue extra-life notifications. Speech has
        priority over ordinary effects while its timer interrupt is active.

    Dependencies:
        atari, bz_globals, DigitizedSpeech

    Channel assignments:
        1   Player laser during play, bonus tones between mazes
        2   Robot laser or asynchronous speech
        3   Robot explosion and title level selection
        4   Player death and extra lives
==============================================================================}

unit bz_audio;

interface

uses
    atari,
    bz_globals;

procedure init_audio;
procedure audio_play_sound(soundId: TSoundType);
procedure audio_stop_sound;
procedure audio_end_round;
procedure audio_update;
procedure audio_bonus_tone(divisor, frames: byte);

implementation

uses
    DigitizedSpeech;

const
    LASER_DISTORTION   = $A0;
    EXPLODE_DISTORTION = $80;
    LIFE_BEEPS         = 5;
    LIFE_TONE_TICKS    = 5;
    LIFE_GAP_TICKS     = 4;
    LIFE_REPEAT_GAP    = 12;  // Silence between two awards
    LIFE_DIVISOR       = 40;
    LIFE_VOLUME        = 12;

var
    // Zero ticks means silent. Frequencies are initialized on each trigger.
    playerLaserTicks, playerLaserFreq: byte;
    robotLaserTicks, robotLaserFreq: byte;
    explosionTicks, explosionFreq: byte;
    deathTicks: byte;
    lifeAwards, beepsLeft, lifeTicks: byte;
    lifeToneOn: boolean;

// Maze bonuses and initials entry run outside the gameplay loop.
// Time each note in vertical blanks and silence it before returning.
procedure audio_bonus_tone(divisor, frames: byte);
begin
    AUDF1 := divisor;
    AUDC1 := LASER_DISTORTION or 9;
    Pause(frames);
    AUDC1 := 0;
end;

{------------------------------------------------------------------------------
    audio_end_round

    Stop speech and gameplay effects. Preserve the extra-life queue across the bonus
    sequence, which uses channel 1 while audio_update is paused.
------------------------------------------------------------------------------}
procedure audio_end_round;
begin
    StopSpeech;
    playerLaserTicks := 0;
    robotLaserTicks := 0;
    explosionTicks := 0;
    deathTicks := 0;
    AUDC1 := 0;
    AUDC2 := 0;
    AUDC3 := 0;
    AUDC4 := 0;
end;

// A new game or title screen must not inherit any queued announcements.
procedure audio_stop_sound;
begin
    audio_end_round;
    lifeAwards := 0;
end;

// The title and gameplay use four independent channels at the standard clock.
procedure init_audio;
begin
    AUDCTL := 0;
    audio_stop_sound;
end;

{------------------------------------------------------------------------------
    audio_play_sound

    Start effects immediately when speech is idle. Queue extra lives even
    during speech so the notification can resume when playback ends.
    Unknown IDs and SND_NONE leave the current sounds alone.
------------------------------------------------------------------------------}
procedure audio_play_sound(soundId: TSoundType);
begin
    // Keep every effect silent while speech owns POKEY channel 2.
    if SpeechActive and (soundId <> SND_EXTRA_LIFE) then Exit;

    case soundId of
        SND_PLAYER_LASER:
        begin
            playerLaserTicks := 12;
            playerLaserFreq := 8;
            AUDF1 := playerLaserFreq;
            AUDC1 := LASER_DISTORTION or 15;
        end;
        SND_ROBOT_LASER:
        begin
            robotLaserTicks := 13;
            robotLaserFreq := 80;
            AUDF2 := robotLaserFreq;
            AUDC2 := LASER_DISTORTION or 13;
        end;
        SND_ROBOT_DIE:
        begin
            explosionTicks := 29;
            explosionFreq := 25;
            AUDF3 := explosionFreq;
            AUDC3 := EXPLODE_DISTORTION or 15;
        end;
        SND_PLAYER_DIE:
        begin
            lifeAwards := 0;
            deathTicks := 24;
            AUDF4 := 30;
            AUDC4 := EXPLODE_DISTORTION or 15;
        end;
        SND_EXTRA_LIFE:
        begin
            if lifeAwards = 0 then
            begin
                lifeTicks := 0;
                beepsLeft := LIFE_BEEPS;
                lifeToneOn := false;
            end;
            Inc(lifeAwards);
        end;
    end;
end;

// Alternate tone and silence without blocking the game loop. A second
// milestone gets a longer pause before its own complete sequence.
procedure audio_update_lives;
begin
    if lifeTicks = 0 then
    begin
        if lifeToneOn then
        begin
            lifeToneOn := false;
            AUDC4 := 0;
            if beepsLeft = 0 then
            begin
                Dec(lifeAwards);
                if lifeAwards = 0 then Exit;
                beepsLeft := LIFE_BEEPS;
                lifeTicks := LIFE_REPEAT_GAP;
            end
            else lifeTicks := LIFE_GAP_TICKS;
        end
        else
        begin
            lifeToneOn := true;
            Dec(beepsLeft);
            lifeTicks := LIFE_TONE_TICKS;
        end;
    end;

    // Reassert the tone if a maze transition muted POKEY mid-beep.
    if lifeToneOn then
    begin
        AUDF4 := LIFE_DIVISOR;
        AUDC4 := LASER_DISTORTION or LIFE_VOLUME;
    end;
    Dec(lifeTicks);
end;

{------------------------------------------------------------------------------
    audio_update

    Called once per gameplay, entrance blink or title update. Fixed channels
    let idle effects skip all register writes and indexed lookups.
------------------------------------------------------------------------------}
procedure audio_update;
begin
    // Do not change POKEY registers or advance queued tones during speech.
    if SpeechActive then Exit;

    // Player laser fades from 15 to 4, then cuts off.
    if playerLaserTicks <> 0 then
    begin
        Dec(playerLaserTicks);
        if playerLaserTicks = 0 then AUDC1 := 0
        else
        begin
            Inc(playerLaserFreq, 12);
            AUDF1 := playerLaserFreq;
            AUDC1 := LASER_DISTORTION or (playerLaserTicks + 3);
        end;
    end;

    // Robot laser loses one volume step per update.
    if robotLaserTicks <> 0 then
    begin
        Dec(robotLaserTicks);
        if robotLaserTicks = 0 then AUDC2 := 0
        else
        begin
            Inc(robotLaserFreq, 4);
            AUDF2 := robotLaserFreq;
            AUDC2 := LASER_DISTORTION or robotLaserTicks;
        end;
    end;

    // Drop to 14 on the first update, then fade every other update.
    if explosionTicks <> 0 then
    begin
        Dec(explosionTicks);
        if explosionTicks = 0 then AUDC3 := 0
        else
        begin
            Inc(explosionFreq, 7);
            AUDF3 := explosionFreq;
            AUDC3 := EXPLODE_DISTORTION or ((explosionTicks + 1) shr 1);
        end;
    end;

    // Alternate divisors by timer parity. Both divisors are odd.
    if deathTicks <> 0 then
    begin
        Dec(deathTicks);
        if deathTicks = 0 then AUDC4 := 0
        else
        begin
            if (deathTicks and 1) <> 0 then AUDF4 := 15
            else AUDF4 := 45;
            AUDC4 := EXPLODE_DISTORTION or 13;
        end;
    end
    else if lifeAwards <> 0 then
        audio_update_lives;
end;

end.
