{------------------------------------------------------------------------------
  DigitizedSpeech.pas
  Atari 8-bit digitized audio playback in Mad Pascal and 6502 assembly

  Developed by Paul Manili (p_man_pa)

  Uses POKEY volume-only output for unsigned 4-bit mono PCM. Each byte holds
  two samples, high nibble first. The input buffer contains no file header.

  PlaySpeech   Blocks the caller and uses WSYNC to time POKEY channel 1.
  StartSpeech  Plays in the background using POKEY timer 2 and channel 2.
  StopSpeech   Ends background playback and restores the previous IRQ vector.

  The player modifies its own instructions, so it must execute from RAM.
  Background playback hooks VIMIRQ ($0216). Keep the sample visible to the
  CPU during interrupts, including when the OS ROM is temporarily enabled.
------------------------------------------------------------------------------}

unit DigitizedSpeech;

interface

// Lower values play faster. Use 7 for 8 kHz or 15 for 4 kHz.
var SpeechTimer: byte = 7;

// Pause the game until the sample finishes playing.
procedure PlaySpeech(sampleAddr, byteCount: word); assembler;

// Play the sample in the background. Keep POKEY channel 2 free.
procedure StartSpeech(sampleAddr, byteCount: word); assembler;

// Stop background speech and restore the previous IRQ vector.
procedure StopSpeech; assembler;

implementation

var
  savedIRQ: word;
  installed: byte = 0;

{------------------------------------------------------------------------------
    StopSpeech

    Stops timer 2 interrupts, restores the original IRQ vector and
    turns off POKEY channel 2.
------------------------------------------------------------------------------}
procedure StopSpeech; assembler;
asm {
  php
  sei

  // Leave the IRQ vector alone if speech has already stopped.
  lda installed
  beq stopped
  lda $10
  and #$FD
  sta $10
  sta $D20E
  mwa savedIRQ $0216
  lda #0
  sta $D203
  sta installed
stopped
  plp
};
end;

{------------------------------------------------------------------------------
    StartSpeech

    Plays the sample while the game is running. Calling this again
    starts the new sample immediately.

    Uses POKEY timer 2 with the standard 64 kHz clock.
------------------------------------------------------------------------------}
procedure StartSpeech(sampleAddr, byteCount: word); assembler;
asm {
  php
  sei

  // Save the IRQ vector once. Leave timer 2 alone if it is in use.
  lda installed
  bne restart
  lda $10
  and #2
  bne done
  mwa $0216 savedIRQ
  inc installed

  // Disable timer 2 while setting up the sample.
restart
  lda $10
  and #$FD
  sta $10
  sta $D20E
  lda #0
  sta $D203
  sta phase+1
  lda byteCount
  ora byteCount+1
  beq done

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

  // Clear the timer 2 interrupt.
audio
  lda $10
  and #$FD
  sta $D20E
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

  // Restore the original IRQ vector and silence channel 2.
silence
  mwa savedIRQ $0216
  lda #0
  sta installed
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

    Plays the entire sample on POKEY channel 1 before returning
    to the game. Uses WSYNC to time each sample.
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
  sta $D40E       ; suspend OS vertical blank during playback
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





