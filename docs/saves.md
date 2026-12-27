# Saves

How a player's progress is kept, and what happens when something goes wrong. Back to the [framework](framework.md).

`packages/framework/src/Saves.luau` wraps the vendored ProfileStore 1.0.3. Every place in an experience (Kite Rush's hub, dune and AFK places) opens the same store with the same schema, so one profile follows the player everywhere.

## Sessions

- **One key per player:** `Saves.key(userId)` is `Player_<UserId>`, and the profile records the UserId (`AddUserId`). A right-to-erasure request names only the UserId, so the erasure tool finds the save (and the leaderboard rows, also keyed by UserId) without a lookup.
- **Session lock:** only one server holds a profile. A second server asks the holder to release; the holder saves and ends its session, and if it is unresponsive the asker steals the lock after 40 s (630 s for a server that stopped updating). The old server's `get` returns nil from then on, so no grant lands in a copy that can no longer save, and `awaitSaved` there returns false.
- **Teleports:** the origin's `PlayerRemoving` releases the session; the destination's load waits for that save. A destination that arrives first takes the session with the origin's last save, and the origin's late writes are dropped (`tests/Saves.spec.luau`, teleport race).
- **Double join:** a player who leaves while their save loads holds nothing; their rejoin gets the one session (double join test).
- **Shutdown:** ProfileStore's `BindToClose` ends and saves every session within Roblox's 30 s. Saves does not kick on those ends; `get` returns nil, so a receipt that lands mid-shutdown is retried on the player's next server.

## Versions and migrations

Saves carry `_version`. `SaveSchema.load` runs each migration in turn, then fills new keys from the defaults. Saves migrates a copy: a migration that throws kicks the player and leaves the stored save untouched, to be loaded by a fixed build. A save from a newer build is refused, never overwritten. `tests/SaveFixtures.spec.luau` keeps one real old save per version for every template.

## On a DataStore outage

- **Joining:** ProfileStore retries the load with backoff until it succeeds or the player leaves. Nobody plays on a fresh save that would overwrite the real one.
- **Playing:** play goes on in memory. Autosaves (every 5 minutes) and manual saves fail and are retried on the next save.
- **Purchases:** a receipt is granted only once the save that holds its purchase id is written (`Receipts` `confirmSaved` over `awaitSaved`). Until then Roblox gets `NotProcessedYet` and retries, and the in-save purchase history stops a second grant.
- **Trades:** the swap waits up to 10 s for both journals to save, then applies in memory, and the final saves carry both sides. The one gap is a server crash after only one journal saved: that side replays the trade on its next load (`Trades.recover`) while the other keeps its old items, the case the Trades header calls uncovered.
- **Leaving:** the final save retries until it lands, and the lock stays on meanwhile, so the next server waits. If it is still failing when that server steals the lock (40 s), the player resumes from the last good save and the late final save is refused.
- **Shutdown during an outage:** ProfileStore retries final saves until `BindToClose` runs out. Progress since the last good save can be lost then; purchases are not, because their receipts were never confirmed.
