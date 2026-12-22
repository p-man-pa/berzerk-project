# Berzerk optimization checkpoint | 2026-12-22

See the [memory map](memory-map.md) for the current release layout,
shared buffers, speech storage estimates and build history.

## Deferred bugs

- **Robots sometimes hit their own downward shots while moving right.**
  The exact cause is unconfirmed. We deferred the fix because the issue is
  occasional and permanent owner immunity would also prevent a robot from
  walking into its own shot after it clears the muzzle.
- **Player and robot shots pass through each other even when their pixels overlap.**
  We deferred cancellation because the preferred implementation added 401
  bytes and extra work per frame. Same-side shots and fast shots that cross
  between frames without pixel overlap should still pass through.

## Pending Altirra checks

The current 64 KB game includes three asynchronous announcements. Both
build profiles compiled, and the DEBUG CPU simulation passed speech priority
and completion tests. The top-of-maze DLI fix was confirmed in Altirra.
The remaining checks cover real playback, game transitions and regression
testing.

- [X] Leave the title idle for 15 seconds. Check the ten-second score
  preview, return to the selected level and START or fire during preview.
- [X] Finish a game, enter initials with left/right and fire, then play again.
  Check the highlighted score, final level and table reset on relaunch.
- [X] Listen to simultaneous lasers, robot explosions, OPTION on the title
  screen and player deaths from walls and robot bullets. Check that sounds
  stop at maze exit except for pending extra-life notifications. Verify ordinary
  effects remain silent during an announcement.
- [X] Check movement, collisions and Otto after the `bz_types.inc` cleanup.
- [X] Check vertical robot movement, standing eye animation, firing and
  explosions against the shared sprite frames.
- [X] Test the relocated Got Intruder and Intruder Alert clips. Check the
  gameplay PMG, maze colors, speech quality, death transitions and title
  return. The new top-of-maze DLI fixed the wall color flicker in testing.
- [X] Verify that robot laser and explosion effects stay silent during
  speech, death speech finishes before the next maze, and Otto cannot
  replace the death clip. Check extra-life tones resume after speech.
- [X] Start at level 5, clear the first maze and escape. Check the 4,500-point
  countdown, wall colors, rising tones and return to normal play. The next
  level begins at 6,000 total points after the payout.
- [X] Retry after a death and verify the starting bonus remains available.
  Escape with survivors to forfeit it, then verify level 6 starts at 1,500
  earned points. Check that later clears only award the normal maze bonus.
- [ ] Check level 1 still skips the celebration and the score crosses 65,535.
- [ ] Clear and exit the first maze at level 6 without dying. Expect four
  lives and five beeps during the next entrance. Repeat at level 14 for
  five lives and two groups of five beeps after the bonus tones.
- [ ] Check that the 5,000 and 10,000 awards work during normal play,
  death interrupts the beeps and no extra life is awarded at 15,000.

## Memory planning

These are candidate uses only. Keep the current layout until a feature needs
the space or a benchmark shows a benefit. Moving data to a fixed address
can free program space without reducing the XEX size.

- [ ] Investigate reading PCM directly under OS ROM during speech interrupts
  to reclaim the shared 5 KB buffer at `$8000-$93FF`. Preserve the CPU
  vectors at `$FFFA-$FFFF`. Revisit extended RAM after the 64 KB version
  is stable.
- [ ] Consider `$CA00-$CFFF` (1,536 bytes) for short speech samples.
  An alternative is the four explosion sprite shifts (240 bytes each),
  one per page from `$CA00` through `$CD00`. Compare rendering speed first.
- [ ] Review `$C500-$C5FF` (256 bytes) for audio tables if needed.
  The 168-byte `RobotTypes` table would also fit.
- [ ] Keep `$BCD0-$BDFF` (304 bytes) available for future gameplay state
  and `$A0CB-$A14F` (133 bytes) free for display list growth or scratch space.
- [ ] Investigate `$9800-$9AFF` (768 bytes) for rendering workspace.
  `PMG_Clear()` currently clears all 2,048 bytes. Before storing anything
  there, audit every call and test clearing only `$9B00-$9FFF` (1,280 bytes)
  at startup, between rounds and on return to the title.
- [ ] Add an assembly-time memory boundary check before the buffer at
  `$8000` and measure runtime stack use. The current release has 1,473
  bytes available for code growth and stack use before that buffer.

## Working preferences

- Review headers, procedure descriptions, section headings and inline comments.
  Compare release and debug binaries before and after documentation changes.
- Show proposed source changes first unless the user asks for edits.
- Prioritize speed in per-frame code. Keep the unrolled projectile drawing
  and erasing routines and all six adjustable robot shot offset tables.
- Compare temporary release builds and inspect generated 6502 instructions.
  Distinguish cycle estimates from timings measured in Altirra.
- Preserve firing order, shot reservations and Otto's shared hardware slot.
