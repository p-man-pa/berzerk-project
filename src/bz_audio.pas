unit bz_audio;

interface

uses
    atari,
    bz_globals,
    crt;

const
    LASER_DURATION   = 12;
    EXPLODE_DURATION = 24;
    LASER_DISTORTION   = $A0;
    EXPLODE_DISTORTION = $80;

var
    soundTimer : array[0..3] of byte;
    soundFreq  : array[0..3] of byte;
    soundVol   : array[0..3] of byte;
    soundType  : array[0..3] of byte;


procedure init_audio;
procedure audio_play_sound(soundId: TSoundType);
procedure audio_stop_sound;
procedure audio_update;

{
    procedure Sound(Chan,Freq,Dist,Vol: byte);
    The procedure reproduces the sound on the POKEY-a 
    CHAN (0..3, 4..7)
    FREQ (0..255) 
    DIST (0..7)
    VOL (0..15)
}


implementation

procedure init_audio;
var
    i: byte;
begin
    for i := 0 to 3 do
    begin
        soundTimer[i] := 0;
        soundFreq[i]  := 0;
        soundVol[i]   := 0;
        soundType[i]  := SND_NONE;
    end;
    AUDCTL := 0;
    AUDC1 := 0;
    AUDC2 := 0;
    AUDC3 := 0;
    AUDC4 := 0;
end;

procedure audio_stop_sound;
var
    i: byte;
begin

    NoSound;
{
    for i := 0 to 3 do
    begin
        soundTimer[i] := 0;
        soundFreq[i]  := 0;
        soundVol[i]   := 0;
        soundType[i]  := SND_NONE;
    end;
    AUDC1 := 0;
    AUDC2 := 0;
    AUDC3 := 0;
    AUDC4 := 0;
    }
end;

procedure audio_play_sound(soundId: TSoundType);
var
    channel: byte;
begin
    // Select POKEY channel
    case soundId of
        SND_PLAYER_LASER: channel := 0;
        SND_ROBOT_LASER:  channel := 1;
        SND_ROBOT_DIE:    channel := 2;
        SND_PLAYER_DIE:   channel := 3;
    else
        exit;
    end;

    // Store current sound
    soundType[channel] := byte(soundId);

    // Initialize sound parameters
    case soundId of

        { -------------------------------------------------- }
        { LASER SOUNDS                                       }
        { -------------------------------------------------- }
        SND_PLAYER_LASER:
        begin
            soundTimer[channel] := LASER_DURATION;
            soundVol[channel]   := 15;
            soundFreq[channel]  := 8;
        end;

        SND_ROBOT_LASER:
        begin
            soundTimer[channel] := LASER_DURATION + 4;
            soundVol[channel]   := 13;
            soundFreq[channel]  := 80;
        end;

        { -------------------------------------------------- }
        { EXPLOSION SOUNDS                                   }
        { -------------------------------------------------- }
        SND_ROBOT_DIE:
        begin
            soundTimer[channel] := 255;
            soundVol[channel]   := 15;
            soundFreq[channel]  := 25;
        end;

        SND_PLAYER_DIE:
        begin
            soundTimer[channel] := EXPLODE_DURATION;
            soundVol[channel]   := 15;
            soundFreq[channel]  := 30;
        end;
    end;

    // Write initial sound settings to POKEY
    case channel of

        0:
        begin
            AUDF1 := soundFreq[channel];
            AUDC1 := LASER_DISTORTION or soundVol[channel];
        end;

        1:
        begin
            AUDF2 := soundFreq[channel];
            AUDC2 := LASER_DISTORTION or soundVol[channel];
        end;

        2:
        begin
            AUDF3 := soundFreq[channel];
            AUDC3 := EXPLODE_DISTORTION or soundVol[channel];
        end;

        3:
        begin
            AUDF4 := soundFreq[channel];
            AUDC4 := EXPLODE_DISTORTION or soundVol[channel];
        end;

    end;
end;

procedure audio_update;
var
    i          : byte;
    distortion : byte;
begin
    for i := 0 to 3 do
    begin
        // Skip inactive channels
        if soundTimer[i] = 0 then
            continue;

        Dec(soundTimer[i]);

        case TSoundType(soundType[i]) of

            { -------------------------------------------------- }
            { PLAYER / ROBOT LASER                               }
            { -------------------------------------------------- }
            SND_PLAYER_LASER:
            begin
                // Sweep downward in pitch
                Inc(soundFreq[i], 12);

                // Gradually reduce volume
                if soundVol[i] > 0 then
                    Dec(soundVol[i]);

                distortion := LASER_DISTORTION;
            end;

            SND_ROBOT_LASER:
            begin
                // Sweep downward in pitch
                Inc(soundFreq[i], 4);

                // Gradually reduce volume
                if soundVol[i] > 0 then
                    Dec(soundVol[i]);

                distortion := LASER_DISTORTION;
            end;

            { -------------------------------------------------- }
            { PLAYER / ROBOT EXPLOSION                           }
            { -------------------------------------------------- }
            SND_PLAYER_DIE:
            begin
                // Rapid frequency changes create electrical crackling
                if (soundFreq[i] and 1) = 0 then
                    soundFreq[i] := 15
                else
                    soundFreq[i] := 45;

                // Keep the sound loud throughout the explosion
                soundVol[i] := 13;

                // Harsh POKEY distortion
                distortion := $80;
            end;

            SND_ROBOT_DIE:
            begin
                // Sweep explosion frequency downward
                Inc(soundFreq[i], 7);

                // Reduce volume every other frame
                if (soundTimer[i] and 1) = 0 then
                begin
                    if soundVol[i] > 0 then
                        Dec(soundVol[i]);
                end;

                distortion := EXPLODE_DISTORTION;
            end;

        else
            distortion := 0;
        end;

        // Stop channel when sound completes
        if soundTimer[i] = 0 then
        begin
            soundVol[i]  := 0;
            soundType[i] := SND_NONE;
            distortion  := 0;
        end;

        { -------------------------------------------------- }
        { UPDATE POKEY REGISTERS                             }
        { -------------------------------------------------- }

        case i of

            0:
            begin
                AUDF1 := soundFreq[i];
                AUDC1 := distortion or soundVol[i];
            end;

            1:
            begin
                AUDF2 := soundFreq[i];
                AUDC2 := distortion or soundVol[i];
            end;

            2:
            begin
                AUDF3 := soundFreq[i];
                AUDC3 := distortion or soundVol[i];
            end;

            3:
            begin
                AUDF4 := soundFreq[i];
                AUDC4 := distortion or soundVol[i];
            end;

        end;
    end;
end;

end.
