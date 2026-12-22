{==============================================================================
    BERZERK - Atari 8-bit

    File        : DigitizedSpeech.pas
    Author      : Paul Manili (p_man_pa)
    Compiler    : Mad Pascal
    Platform    : Atari 8-bit / MOS 6502

    Description:
        Plays headerless unsigned 4-bit mono PCM through POKEY volume-only
        output. Each byte holds two samples, high nibble first. All lengths
        are byte counts.

    Responsibilities:
        - PlaySpeech blocks the caller and uses WSYNC to pace channel 1.
        - StartSpeech streams audio on channel 2 using timer 2 interrupts.
        - StopSpeech releases timer 2 and restores the previous IRQ vector.

    Dependencies:
        Both playback paths patch instruction operands and must run in RAM.
        Keep background samples readable until playback stops, including
        while the OS ROM is mapped in. The title screen uses this path.

    Hardware:
        $0010  POKMSK, the OS shadow of the POKEY interrupt enable mask
        $0216  VIMIRQ, the IRQ vector saved and restored by this unit
        $D201  AUDC1, blocking output
        $D202  AUDF2, timer 2 divisor
        $D203  AUDC2, background output shared with the robot laser
        $D209  STIMER, restarts the POKEY timers
        $D20E  IRQEN on write, active-low IRQST on read
        $D40A  WSYNC, waits for the next scanline
        $D40E  NMIEN, controls vertical blank and display list interrupts
==============================================================================}

unit DigitizedSpeech;

interface

// StartSpeech reads this divisor at startup. With the standard POKEY clock,
// 7 gives about 8 kHz and 15 gives about 4 kHz. PlaySpeech uses fixed timing.
var
  SpeechTimer: byte = 7;
  // Read-only status for callers, cleared by the IRQ or StopSpeech.
  [volatile] SpeechActive: boolean = false;

// Blocking playback leaves only vertical blank NMIs enabled. A caller
// that depends on display list interrupts must re-enable them afterward.
procedure PlaySpeech(sampleAddr, byteCount: word); assembler;

// Reserve channel 2 for background audio. A zero byte count is ignored.
procedure StartSpeech(sampleAddr, byteCount: word); assembler;

// Stop background speech and restore the previous IRQ vector.
procedure StopSpeech; assembler;

implementation

var
  savedIRQ: word;

{------------------------------------------------------------------------------
    StopSpeech

    Stops timer 2 interrupts, restores the original IRQ vector and
    silences POKEY channel 2. Repeated calls are harmless. The previous
    channel frequency and volume are not restored.
------------------------------------------------------------------------------}
procedure StopSpeech; assembler;
asm {
  php
  sei

  // Leave the IRQ vector alone if speech has already stopped.
  lda SpeechActive
  beq stopped
  lda $10
  and #$FD
  sta $10
  sta $D20E
  mwa savedIRQ $0216
  lda #0
  sta $D203
  sta SpeechActive
stopped
  plp
};
end;

{------------------------------------------------------------------------------
    StartSpeech

    Start or replace background playback. Ignore empty requests and leave
    an existing sample running. If another handler already owns timer 2,
    return without changing its vector or interrupt mask.

    Keep channel 2 free until StopSpeech or natural completion. Starting a
    sample writes STIMER, restarting all POKEY timers. The IRQ handles one
    nibble per tick and chains unrelated interrupts to the saved vector.
------------------------------------------------------------------------------}
procedure StartSpeech(sampleAddr, byteCount: word); assembler;
asm {
  php
  sei

  // Check both bytes before claiming timer 2 or interrupting a sample.
  lda byteCount
  ora byteCount+1
  beq done

  // Save the IRQ vector only on the first start.
  lda SpeechActive
  bne restart
  lda $10
  and #2
  bne done
  mwa $0216 savedIRQ
  inc SpeechActive

  // Disable timer 2 while setting up the sample.
restart
  lda $10
  and #$FD
  sta $10
  sta $D20E
  lda #0
  sta $D203
  sta phase+1

  // Save the address just past the last byte of the sample.
  clc
  lda sampleAddr
  adc byteCount
  sta endLow+1
  lda sampleAddr+1
  adc byteCount+1
  sta endHigh+1

  // Set the starting address and install the speech IRQ.
  mwa sampleAddr fetchByte+1
  mwa savedIRQ chain+1
  mwa #tick $0216

  // Set the playback speed and start the timers.
  lda SpeechTimer
  sta $D202
  sta $D209
  lda $10
  ora #2
  sta $10
  sta $D20E
done
  plp
  rts

  // Handle timer 2 here and pass other IRQs to the original handler.
tick
  pha
  lda $D20E       ; IRQST bits are active low
  and #2
  beq audio
  pla
chain
  jmp $FFFF

  // Acknowledge timer 2 by clearing its enable bit. Leave the shadow
  // intact so each sample path can re-enable the timer from POKMSK.
audio
  lda $10
  and #$FD
  sta $D20E
  // The immediate operand holds the phase between interrupts.
  // 0 fetches a byte, 1 plays its low nibble, and $FF ends playback.
phase
  lda #0
  bmi silence
  bne second
  lda $10
  sta $D20E

  // Play the high nibble and save the byte for the next interrupt.
fetchByte
  lda $FFFF
  sta second+1
  lsr
  lsr
  lsr
  lsr
  ora #$10
  sta $D203
  inc phase+1
  inc fetchByte+1
  bne returnIRQ
  inc fetchByte+2
returnIRQ
  pla
  rti

  // Play the low nibble and check for the end of the sample.
second
  lda #0
  and #$0F
  ora #$10
  sta $D203
  lda $10
  sta $D20E
  dec phase+1
  lda fetchByte+1
endLow
  cmp #0
  bne returnIRQ
  lda fetchByte+2
endHigh
  cmp #0
  bne returnIRQ
  dec phase+1       ; $FF: silence on the next tick
  pla
  rti

  // The last nibble has played for one tick. Timer 2 is already disabled
  // in hardware. Update the shadow, release the vector and mute the channel.
silence
  mwa savedIRQ $0216
  lda #0
  sta SpeechActive
  lda $10
  and #$FD
  sta $10
  lda #0
  sta $D203
  pla
  rti
};
end;

{------------------------------------------------------------------------------
    PlaySpeech

    Play two samples per byte on channel 1, waiting two scanlines per
    sample. A zero length returns without touching the hardware.

    Nonempty playback disables IRQs and ANTIC NMIs. PLP restores the CPU
    flags, but NMIEN is explicitly set to $40 on exit. This enables vertical
    blank interrupts only. Restore the display list interrupt before waiting
    for RobotRenderReady if this routine is used during gameplay.
------------------------------------------------------------------------------}
procedure PlaySpeech(sampleAddr, byteCount: word); assembler;
asm {
  lda byteCount
  ora byteCount+1
  beq finished
  php
  sei
  txa
  pha
  lda #0
  sta $D40E       ; disable ANTIC NMIs during playback
  mwa sampleAddr fetch+1

  // Save the packed byte in X and play the high nibble first.
fetch
  lda $FFFF
  tax
  lsr
  lsr
  lsr
  lsr
  ora #$10
  ; Two scanlines per sample, about 7.85 kHz on NTSC.
  sta $D40A
  sta $D40A
  sta $D201
  inc fetch+1
  bne advanced
  inc fetch+2

  // Play the low nibble from the same byte.
advanced
  txa
  and #$0F
  ora #$10
  sta $D40A
  sta $D40A
  sta $D201

  // Count down once for each pair of samples.
  lda byteCount
  bne decrement
  dec byteCount+1
decrement
  dec byteCount
  lda byteCount
  ora byteCount+1
  bne fetch

  // Let the last sample finish before turning off channel 1.
  sta $D40A
  sta $D40A
  sta $D201
  lda #$40
  sta $D40E       ; restore standard Atari OS vertical blank
  pla
  tax
  plp
finished
};
end;

end.
