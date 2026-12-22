{==============================================================================
    BERZERK - Atari 8-bit

    File        : bz_speech.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Start speech announcements using the existing asynchronous PCM player.

    Responsibilities:
        - Play the embedded title announcement directly from ordinary RAM.
        - Copy gameplay speech from RAM beneath OS ROM into a shared buffer.
        - Stop the current clip before overwriting the buffer.

    Dependencies:
        DigitizedSpeech, bz_globals, bz_audio
        speech.rc supplies the two gameplay speech samples.

    Notes:
        POKEY timer interrupts may execute with OS ROM enabled. Keep the
        active sample in ordinary RAM until playback completes.
==============================================================================}

unit bz_speech;

interface

// ============================================================================
// PUBLIC SPEECH API
// ============================================================================

procedure play_coins_detected;
procedure play_got_intruder;
procedure play_intruder_alert;
function speech_is_active: boolean;

implementation

uses
    DigitizedSpeech,
    bz_globals,
    bz_audio;

const
    SPEECH_DIVISOR       = 15;    // Approximately 4 kHz
    GOT_INTRUDER_BYTES   = 4975;
    INTRUDER_ALERT_BYTES = 4117;

{------------------------------------------------------------------------------
    play_coins_detected

    Play the title announcement directly from its embedded PCM data.
    The assembly label difference determines the exact sample length.
------------------------------------------------------------------------------}
procedure play_coins_detected;
var
    clipAddr: word = 0;
    clipBytes: word = 0;
begin
    asm {
        jmp ready
coins
        ins '../assets/speech/bzCoinsDetected.pcm4'
ready
        mwa #coins clipAddr
        mwa #(ready-coins) clipBytes
    };
    audio_end_round;
    SpeechTimer := SPEECH_DIVISOR;
    StartSpeech(clipAddr, clipBytes);
end;

{------------------------------------------------------------------------------
    play_maze_speech

    The caller stops earlier speech and effects before reusing the 5 KB buffer.
    Copy the complete sample from beneath OS ROM while it is mapped out.
    StartSpeech can then read the buffer safely throughout playback.
------------------------------------------------------------------------------}
procedure play_maze_speech(sampleAddr, sampleBytes: word);
begin
    Move(Mem[sampleAddr], Mem[SPEECH_BUFFER_ADDRESS], sampleBytes);
    SpeechTimer := SPEECH_DIVISOR;
    StartSpeech(SPEECH_BUFFER_ADDRESS, sampleBytes);
end;

{------------------------------------------------------------------------------
    play_got_intruder

    Announce the player's death using the shared speech buffer.
------------------------------------------------------------------------------}
procedure play_got_intruder;
begin
    // Death cancels the previous speech, effects and queued life tones.
    audio_stop_sound;
    play_maze_speech(GOT_INTRUDER_ADDRESS, GOT_INTRUDER_BYTES);
end;

{------------------------------------------------------------------------------
    play_intruder_alert

    Announce Otto's arrival using the shared speech buffer.
------------------------------------------------------------------------------}
procedure play_intruder_alert;
begin
    // Otto can still spawn during death. Do not interrupt Got Intruder.
    if Player.state >= psExplodeStart then Exit;
    audio_end_round;
    play_maze_speech(INTRUDER_ALERT_ADDRESS, INTRUDER_ALERT_BYTES);
end;

{------------------------------------------------------------------------------
    speech_is_active

    Report whether the asynchronous player still owns timer 2.
------------------------------------------------------------------------------}
function speech_is_active: boolean;
begin
    Result := SpeechActive;
end;

end.
