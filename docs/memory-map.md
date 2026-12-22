# Berzerk memory map | 2026-12-22

**Release XEX 38,278 bytes.** The main program has **1,473 bytes**
between `PROGRAMSTACK` and the speech playback buffer at `$8000`.
Leave room for runtime stack use when budgeting new code or data.

The title announcement is embedded in program code. Two gameplay speech
resources are loaded beneath OS ROM and copied into the shared playback
buffer before playback. See the [optimization tracker](optimization.md)
for planned changes and candidate uses of the gaps.

## Release history

| Checkpoint | XEX bytes | Headroom below $9400 |
|---|---:|---:|
| Original baseline | 35,717 | Unrecorded |
| Before title rewrite | 27,173 | Unrecorded |
| Phase 4 menu, before credit | 21,090 | 14,753 |
| 2026-12-21 · Two-line Mode 6 credit | 21,164 | 14,679 |
| 2026-12-21 - Credit removed, separate screen planned | 21,090 | 14,753 |
| 2026-12-21 - Fixed maze exits and dedicated POKEY channels | 20,688 | 15,197 |
| 2026-12-21 - Starting level progression | 20,740 | 15,151 |
| 2026-12-21 - 32-bit scoring and starting level bonus | 21,460 | 14,404 |
| 2026-12-21 - Extra lives and five-beep notifications | 21,781 | 14,044 |
| 2026-12-21 - Session high scores | 23,654 | 12,069 |
| 2026-12-21 - Hall of Fame initials entry | 24,123 | 11,600 |
| 2026-12-21 - Mixed Mode 4 and 6 score table | 24,725 | 10,987 |
| 2026-12-21 - PMG cleanup, screen timers and left/right initials | 24,745 | 10,963 |
| 2026-12-22 - Three speech clips and shared playback buffer | 38,217 | 6,669 |
| 2026-12-22 - Speech priority and death completion | 38,278 | 6,593 |

The release includes 12,863 bytes of PCM speech and resource loader
overhead. History reports headroom below `$9400` before deducting the
reserved 5 KB speech buffer. The XEX is 2,561 bytes larger than the
original baseline with the current features and speech.

## Release RAM layout

Addresses are hexadecimal and both endpoints are inclusive. The table
covers the full 64 KiB address space. The low 4 KiB is grouped together
because the program starts at `$1000`.

| Start | End | Bytes | Use |
|---|---|---:|---|
| $0000 | $0FFF | 4,096 | System, loader and compiler workspace |
| $1000 | $67C6 | 22,471 | Program code, including Coins Detected PCM4 |
| $67C7 | $68BC | 246 | Compiler placement gap, leave reserved |
| $68BD | $78C6 | 4,106 | Initialized data, tables and sprites |
| $78C7 | $7A3E | 376 | Uninitialized variables |
| $7A3F | $7FFF | 1,473 | Program growth and runtime stack |
| $8000 | $93FF | 5,120 | Shared speech playback buffer (5 KB) |
| $9400 | $97FF | 1,024 | Shared character set |
| $9800 | $9FFF | 2,048 | Player/missile graphics (PMG) |
| $A000 | $A0CA | 203 | Display list allocation |
| $A0CB | $A14F | 133 | Gap after display list |
| $A150 | $BCCF | 7,040 | Gameplay screen, 176 rows of 40 bytes |
| $BCD0 | $BDFF | 304 | Gap after playfield |
| $BE00 | $BE4F | 80 | HUD, two rows of 40 bytes |
| $BE50 | $BFAF | 352 | 176 playfield row addresses |
| $BFB0 | $BFFF | 80 | Top ten scores (40 bytes), levels (10) and initials (30) |
| $C000 | $C4FF | 1,280 | Mode C logo resource under OS ROM |
| $C500 | $C5FF | 256 | Gap under OS ROM |
| $C600 | $C9FF | 1,024 | Full AtariSquare2.fnt resource under OS ROM |
| $CA00 | $CFFF | 1,536 | Gap under OS ROM |
| $D000 | $D7FF | 2,048 | Hardware I/O |
| $D800 | $EB6E | 4,975 | Got Intruder PCM4 |
| $EB6F | $FB83 | 4,117 | Intruder Alert PCM4 |
| $FB84 | $FFF9 | 1,142 | Unallocated RAM under OS ROM |
| $FFFA | $FFFF | 6 | NMI, RESET and IRQ vectors |

## Title screen overlays

These buffers reuse the allocations above. Count them only once.
`title_show` copies the logo and first 64 font glyphs into display RAM.
`game_init` restores the gameplay display after the title.

| Start | End | Bytes | Title use |
|---|---|---:|---|
| $9400 | $95FF | 512 | Active Mode 6 font |
| $9C71 | $9C86 | 22 | Double-height robot in P0 |
| $A000 | $A059 | 90 | Title display list |
| $A150 | $A64F | 1,280 | Logo bitmap |
| $A650 | $A69F | 80 | Four menu rows, including the reserved row |

The initials and high score screens use the same Mode 6 font, a 32-byte display list
at `$A000` and screen RAM at `$A150`. Initials use 480 bytes. The score table uses
500 bytes through `$A343` and Mode 4 glyphs at `$9600-$976F`. Only
`high_scores_init` clears the table at startup. The session table lives
outside the display buffers and survives new games.

## Capacity and constraints

| Region | Bytes |
|---|---:|
| Program growth and runtime stack | 1,473 |
| Two display memory gaps | 437 |
| Two title resource gaps under OS ROM | 1,792 |
| Upper RAM under OS ROM | 1,142 |
| **Combined theoretical capacity** | **4,844** |

The 4.73 KiB total spans separate blocks. RAM under OS ROM depends on
banking, including during interrupts. The 768 bytes at `$9800-$9AFF`
are excluded because `PMG_Clear()` clears the entire 2 KiB PMG allocation.

## Speech inventory

These files are in [assets/speech](../assets/speech/). Each byte holds
two unsigned 4-bit samples, high nibble first, at 3,995 Hz mono.

| File | Bytes |
|---|---:|
| bzChicken.pcm4 | 789 |
| bzChickenFight.pcm4 | 4,256 |
| bzCoinDrop.pcm4 | 1,917 |
| bzCoinsDetected.pcm4 | 3,771 |
| bzGotIntruder.pcm4 | 4,975 |
| bzIntruderAlert.pcm4 | 4,117 |
| bzMustNotEscape.pcm4 | 3,943 |
| **Total** | **23,768** |

The three included clips account for 12,863 bytes. The four remaining
clips total 10,905 bytes, which exceeds the theoretical free capacity
by 6,061 bytes before stack use and fragmentation.

The current asynchronous player reads ordinary RAM because its OS interrupt
runs with ROM mapped in. `bz_speech.pas` stops previous playback and copies
either gameplay clip to `$8000` before calling `StartSpeech`. The title
clip is embedded in program code. The top-of-maze DLI restores the playfield
palette when speech interrupts prevent the OS VBI from restoring colors.

The previous build with all three clips embedded reached into PMG memory.
The release finishes at `$7A3E` and DEBUG finishes at `$7A5C`, leaving
1,473 and 1,443 bytes respectively before the playback buffer. These figures
include space needed for the runtime stack.
The copy and playback start tests verified that PMG and character-set memory
remain intact. The audio unit now suppresses ordinary effects during speech,
queues extra lives, and releases the speech timer on round cleanup. Death
takes priority over Otto's announcement and waits for speech completion.
The simulated DEBUG build passed timing, priority and cleanup checks.
Altirra verification is pending.

## Next checks

- [ ] Verify the relocated Got Intruder and Intruder Alert clips in Altirra
  with the 64 KB machine configuration. Check PMG, maze colors, lasers,
  speech completion, and transitions between gameplay and the title.
- [ ] Investigate reading speech directly from RAM beneath ROM to reclaim
  the 5 KB playback buffer when the current version is stable.
- [ ] Measure stack use before committing the remaining program headroom.
- [ ] Check all PMG clearing paths before reusing any part of the PMG block.

## Updating this checkpoint

1. Build RELEASE with Mad Pascal 1.7.8 and MADS using code origin `$1000`.
   Append the XEX byte count and headroom to the history above.
2. Read `@END`, `DATAORIGIN`, `VARINITSIZE` and `PROGRAMSTACK` from
   `berzerk.lab`. Code ends at `@END - 1`. Initialized data ends at
   `DATAORIGIN + VARINITSIZE - 1`. Headroom below the current speech buffer
   is `$8000 - PROGRAMSTACK`.
3. Compare the resource ranges in `berzerk.lst` with
   [title.rc](../src/title.rc), [speech.rc](../src/speech.rc), [bz_const.inc](../src/bz_const.inc) and
   [bz_globals.pas](../src/bz_globals.pas). Check title overlays against
   [bz_title.pas](../src/bz_title.pas).
4. Refresh the date, ranges and totals. Confirm the main table covers
   65,536 bytes without gaps or overlaps. Recount PCM4 files if they change.
