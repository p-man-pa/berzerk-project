# Berzerk optimization tracker

See the [memory map](memory-map.md) for the current release layout,
shared buffers, speech storage estimates and build history.

## Deferred bugs

- **Robots sometimes hit their own downward shots while moving right.**
  The exact cause is unconfirmed. The fix is deferred because the issue is
  occasional and permanent owner immunity would also prevent a robot from
  walking into its own shot after it clears the muzzle.
- **Player and robot shots pass through each other even when their pixels overlap.**
  Collision cancellation is deferred because the tested implementation added 401
  bytes and extra work per frame. Same-side shots and fast shots that cross
  between frames without pixel overlap should still pass through.
- **Colors remain incorrect when starting a game after attract mode.**
  After leaving the game idle long enough for the Atari OS attract mode to
  activate, start a new game and check whether the normal gameplay palette
  is restored. Investigate clearing the OS attract state and restoring the
  color shadows when leaving the title screen. The cause and fix remain
  unverified.
