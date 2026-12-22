# Atari 8-bit Berzerk — Project Instructions

## Target hardware and tools

- Target Atari XL/XE machines with at least 64 KB RAM. The game must fit within the standard 64 KB address space and must not depend on extended RAM.
- NTSC (60 Hz) is the primary timing target. Consider PAL (50 Hz) compatibility and account for refresh rate when implementing real-time delays.
- Use Mad Pascal 1.7.8 and MADS, targeting the MOS 6502 with code origin `$1000`. Use the existing DEBUG and RELEASE build profiles in `.vscode/zbuild.bat`.
- Use Altirra for visual, audio and gameplay tests.

## Reference documentation

- Read [docs/memory-map.md](docs/memory-map.md) before changing fixed memory addresses, display lists, shared buffers or memory under OS ROM. Use `src/bz_const.inc` and current build labels to verify addresses.
- Read [docs/optimization.md](docs/optimization.md) before optimizing per-frame code, modifying projectile behavior, changing PMG clearing or revisiting deferred bugs.
- Update the memory map and build history when code size or memory allocations change. Keep the optimization tracker focused on outstanding work and deferred bugs.

## Graphics and memory

- Gameplay uses ANTIC Mode E for the 160 × 176 pixel maze and ANTIC Mode 4 for the two-row, 16-scanline HUD. The playfield starts at `$A150` and crosses into a second display block at `$B000`. Preserve the ANTIC 4 KB display memory boundary handling and `ScreenRowAddresses`.
- Robots use 8 × 11 pixel software sprites, with 4–11 robots per maze. The player, projectiles and Otto use player/missile graphics (PMG). Preserve firing order, shot reservations and Otto's shared hardware slot.
- PMG occupies `$9800–$9FFF`. Audit all clearing paths before reusing any of that memory.
- Gameplay, the title screen and the high score screens share display RAM and the character set at `$9400`. Restore display lists, interrupt handlers, character sets, DMA, colors and PMG state when switching screens. Preserve the session high score table across games.
- Use Atari 8-bit hardware registers and OS shadows where appropriate. In DLIs, preserve every CPU register modified by the handler, follow Mad Pascal's interrupt conventions and maintain scanline timing. Preserve the top-of-maze palette restoration DLI and the bottom HUD DLI's robot rendering signal.
- Respect OS ROM banking and hardware I/O ranges. Preserve the CPU vectors at `$FFFA-$FFFF`. The asynchronous speech IRQ runs through the OS with ROM mapped in, so gameplay PCM samples are copied from RAM beneath OS ROM into the shared buffer at `$8000-$93FF` before playback.
- Treat `$8000` as the current upper limit for program code, data and runtime stack. Verify compiler and assembler memory labels after adding code or resources. Fixed-address buffers must remain free of compiler allocations.
- Preserve speech priority over ordinary POKEY effects. Stop earlier playback before overwriting the buffer, restore timer 2 and its vector on round transitions, keep death speech from being interrupted by Otto and allow queued extra-life tones to resume afterward.

## Code and optimization

- Show proposed source changes first unless the user explicitly asks for edits.
- Prioritize speed in per-frame updates, rendering and collision detection. Favor smaller, readable code for initialization and other infrequently executed routines.
- Retain unrolled projectile drawing and erasing routines. Keep all six adjustable robot projectile spawn offset pairs and preserve configurable gameplay constants.
- Avoid expensive runtime multiplication, division and unnecessary calls in hot loops. Inspect generated 6502 assembly before claiming a size or speed improvement.
- Preserve the existing parallel arrays for robots and projectiles, byte-sized coordinates where appropriate, and cached screen and sprite pointers. Avoid redundant state and unnecessary type widening.
- Preserve gameplay behavior during refactoring. Keep deferred bugs documented and revisit them only when requested.
- Prefer simple, maintainable code when an optimization yields negligible savings.
- Maintain the existing source file headers, including author Paul Manili (p_man_pa), procedure descriptions, section headings and meaningful inline comments. Explain hardware constraints and non-obvious code.

## Verification

- Compile DEBUG and RELEASE after source changes. For optimization work, compare equivalent builds and inspect the generated assembly and memory labels.
- Use isolated builds for experiments where practical so the user's working build remains available. Report measured binary sizes, memory requirements and any unverified assumptions.
- Distinguish estimated cycle counts, simulated CPU tests and actual Altirra measurements.
- Check affected game behavior, including screen transitions and hardware state restoration when relevant. Record outstanding Altirra checks in the optimization tracker.
