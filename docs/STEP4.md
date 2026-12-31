# DuelBook step 4 — automatic levels, public Elo, and the ladder window

This page is written for a solo developer who is new to addons. Step 4 is a revision of the step 3 addon. Capture still saves level-60 duels. Ratings still use Elo. The window is now a public ladder, and levels no longer require targeting every duelist by hand.

The owner's spec called this "Step 3". In this project it is step 4, because step 3 already shipped ratings and the first window.

## Test season stays on

Until the full release, `ns.TEST_SEASON = true` in `Core.lua`.

While that flag is true:

- every saved duel is stamped `test = true` and `season = "alpha"`
- real captured duels **do** update ratings, so the ladder can be tested
- fake `/duelbook testduel` rows do **not** change any rating
- the window still shows: `Test season: ratings will reset at release`
- `/duelbook resettest confirm` wipes test-season duels and test-season ratings only

### How the new names map onto the old tables

Step 3 stored numbers in two tables:

- `DuelBookDB.testRatings` — test-season ladder
- `DuelBookDB.ratings` — real ladder, kept empty during the test season

Step 4 uses the names from the new spec, split by season so test numbers cannot mix with release numbers:

| Old step 3 table | New step 4 table | Used when |
| --- | --- | --- |
| `testRatings` | `publicElo.alpha` | `TEST_SEASON` is true (now) |
| `ratings` | `publicElo.release` | `TEST_SEASON` is false (full release) |
| (none) | `ratedElo.alpha` / `ratedElo.release` | reserved, empty, not used yet |

On login, schema version 1 data is copied forward:

- each `testRatings` row is copied into `publicElo.alpha` if that name is not already there
- each `ratings` row is copied into `publicElo.release` if that name is not already there
- old tables are left in place, so nothing is deleted
- `schemaVersion` becomes `2`

Each player row now stores `name`, `wins`, `losses`, `publicElo`, and `lastDuelTime`. A `rating` field is kept as the same number so older checks still work.

During the test season, `testRatings` is pointed at the same table as `publicElo.alpha`. Clearing or rebuilding one clears or rebuilds the other.

## What step 4 adds

1. Levels are learned automatically. You do not have to target each duelist.
2. If a level is still unknown when the duel ends, the duel waits up to 5 minutes.
3. Ignored duels store one of three reasons: `unknown level`, `not level 60`, or `duelist out of range`.
4. The window has a **Public Ladder** tab (top 50, scrollable) and a **Rated** tab that only says `Coming in a later step`.
5. Recent Duels sits under the ladder and shows the last 20 fights, with time ago and the rating change.
6. A minimap button opens and closes the window.
7. `/duelbook commtest` checks whether this client can send addon messages. It does not share duel results.

## Automatic level detection

When a duel result line appears, DuelBook looks up each name in this order:

1. your own character
2. current target and mouseover
3. party and raid members
4. the session cache, then the saved cache

A saved level of **60** stays valid after `/reload` or a relog, because 60 is the cap. A saved level below 60 is **not** trusted later, because that player may have leveled. The addon then tries a quiet `/who` lookup.

`/who` rules:

- at most one query every 5 seconds
- names wait in a queue
- results are read from the who-list API (`GetNumWhoResults` / `GetWhoInfo`), not from chat
- `SetWhoToUI(1)` is used when it exists, so results go to the who list instead of the chat frame
- the Friends/Who window is kept from popping up by unregistering `WHO_LIST_UPDATE` on `FriendsFrame` for the length of our lookup, then registering it again
- a chat filter hides leftover `/who` system lines while our lookup is in flight, if the client allows filters
- if `SendWho` errors or looks blocked, the addon does not throw a Lua error
- if the client only allows `/who` after a click, lookups wait until you click the DuelBook window or the minimap button

Type `/duelbook debug` to see whether `SendWho` exists, whether a lookup needed a click, and the last query result.

This offline build cannot prove what the live Forever client will allow. The in-game debug line is the finding.

## Pending duels and ignore reasons

If both levels are known and both are 60, the duel is saved at once.

If one known level is not 60, the duel is ignored at once with reason `not level 60`.

If a level is still unknown, the duel goes on the pending list. Chat says it is waiting. `/duelbook pending` lists those rows.

After 5 minutes:

- **duelist out of range** — the result line was seen, but neither name ever produced a level. The usual cause is that neither duelist was visible and `/who` never returned a level.
- **unknown level** — at least one level arrived, but the other never did.

Pending rows are saved, so a `/reload` during the 5 minutes does not lose them. After 5 minutes they are dropped from pending and written to the ignored list.

## Elo

Unchanged from step 3:

- start rating 1000
- K-factor 32
- two equal players move by 16 (1016 / 984)

When a real level-60 duel is rated, the duel row stores `winnerDelta` and `loserDelta`. Recent Duels shows those numbers, for example `+16 / -16`. Fake testduel rows show `no rating change`.

`ratedElo` is reserved and is not updated.

## Files

Load order in `DuelBook.toc` (`## Interface: 16001` is unchanged):

1. `Core.lua` — replaced
2. `Levels.lua` — **new**
3. `Rating.lua` — replaced
4. `Capture.lua` — replaced
5. `UI.lua` — replaced
6. `CommTest.lua` — **new**

Docs kept in the zip: `docs/STEP2.md`, `docs/STEP3.md`, `docs/STEP4.md`.

### `Core.lua`

- Version `0.4.0-step4`, schema `2`
- Defaults for `publicElo`, `ratedElo`, `levelCache`, `pendingDuels`, `ignoredDuels`, window position, minimap angle
- `MigrateDB` copies step 3 ratings forward
- New slash commands: `commtest`, `pending`
- `/duelbook debug` also prints the `/who` check

### `Levels.lua` — new

Automatic cache, quiet `/who` queue, pending list, ignore reasons.

### `Capture.lua`

- Visible units are saved into the level cache
- Unknown levels wait instead of being thrown away at once
- Ignore reasons are stored
- Step 2 parse and save behaviour is otherwise the same

### `Rating.lua`

- Reads and writes `publicElo.alpha` or `publicElo.release`
- Stores the rating change on each rated duel
- `GetPublicLadder` returns the top 50

### `UI.lua`

- Public Ladder + Recent Duels on the first tab
- Rated placeholder tab
- Window position saved
- Minimap button, draggable around the minimap, no library

### `CommTest.lua` — new

Capability test only.

## Slash commands

All earlier commands still work.

| Command | Purpose |
| --- | --- |
| `/duelbook` or `/duelbook help` | Command list |
| `/duelbook debug` | Client string checks, `/who` check, then toggle extra debug lines |
| `/duelbook persisttest` | Write a marker for `/reload` and relog |
| `/duelbook testduel` | Fake 60/60 knockout, marked TEST, no rating change |
| `/duelbook testduel fled` | Fake fled duel |
| `/duelbook testduel under60` | Fake duel that must be ignored |
| `/duelbook list` | Recent saved duels |
| `/duelbook skips` | Ignored duels and saved ignore reasons |
| `/duelbook hear <line>` | Run one system line through capture |
| `/duelbook cleartest` | Delete only fake TEST rows |
| `/duelbook show` | Open or close the window |
| `/duelbook ratings` | Print the ladder in chat |
| `/duelbook rebuildratings` | Rebuild ratings from saved real duels |
| `/duelbook resetratings confirm` | Clear the active ratings only |
| `/duelbook resettest confirm` | Wipe test-season duels and test-season ratings |
| `/duelbook pending` | Show duels waiting for a level |
| `/duelbook commtest` | Check addon messages and a custom channel |

## `/who` and addon-message findings

These are the findings from the code and from public Classic API notes. They are **not** a live Forever client result.

**`/who`**

- Classic clients provide `SendWho`, `SetWhoToUI`, `WHO_LIST_UPDATE`, `GetNumWhoResults`, and `GetWhoInfo`.
- Forever runs a modern UI client underneath. On those clients, `SendWho` can be restricted to a hardware event (a real click or keypress) and can open the Friends/Who frame.
- DuelBook guards every call with `pcall`, never lets a `/who` error become a Lua error, and tries not to open `FriendsFrame`.
- If a lookup is blocked until a click, `/duelbook debug` says so. Click the DuelBook window or the minimap button to send the next queued lookup.
- Please run `/duelbook debug` in the live client and send back the Who lookup lines.

**Addon messages**

- `/duelbook commtest` checks whether `SendAddonMessage` exists, registers prefix `DuelBookT` if `RegisterAddonMessagePrefix` exists, and sends a test payload to whisper (self), party, and guild when those calls are possible.
- `C_ChatInfo.SendAddonMessage` is only checked for existence. This step does not call it.
- The test also tries `JoinChannelByName("DuelBookTest")` and a normal channel chat line. That checks whether a custom channel can be joined. It is not a sharing feature.
- On Classic Era, addon messages on custom channels were disabled. Party, guild, and whisper are the usual working paths. Forever still has to be tested.
- A send that returns success only means the client accepted the call. Receipt is confirmed only if `CHAT_MSG_ADDON` comes back.

## In-game test checklist

Turn on Lua errors first: `/console scriptErrors 1`.

A full client restart is needed the first time `Levels.lua` and `CommTest.lua` are added. After that, `/reload` is enough for Lua edits.

### Level detection

1. Log in. `/duelbook debug` should print the Who lookup check. Note whether `SendWho` exists and whether it says a click is needed.
2. Target a nearby level-60 player. You should not need to do this for every later duel, but it fills the cache.
3. Have two level-60 players duel **without** targeting them, if they are in your party, raid, or mouseover. The duel should still count.
4. If a name is unknown, chat should say it is waiting for levels. `/duelbook pending` should list it.
5. After the level arrives, the duel should count. If nothing arrives for 5 minutes, `/duelbook skips` should show `duelist out of range` or `unknown level`.
6. A duel with a known player under 60 should be ignored at once with `not level 60`.

### Duel recorded and rating change

7. First real 60/60 duel, both unrated. Chat should show test ratings **1016** and **984**.
8. `/duelbook show`. Public Ladder should list the winner first. Recent Duels should show time ago and `+16 / -16`.
9. `/duelbook testduel`. Recent Duels may show a `[fake]` row. Ratings must stay 1016 / 984.
10. The window label **Test season: ratings will reset at release** must still be visible.

### Window

11. `/duelbook show` opens and closes the window.
12. Drag the window. `/reload`. Open it again. It should come back in the same place.
13. Escape closes the window.
14. Click **Rated**. It should say `Coming in a later step`.
15. Click the minimap button. The window should toggle. Drag the button around the minimap. `/reload`. The button should stay at the new angle.
16. If `/duelbook debug` said `/who` needs a click, click the open window and see whether a pending lookup then runs.

### Reload and relog persistence

17. `/duelbook persisttest`, `/reload`, then a full relog. Duels, ratings, window position, and minimap angle should survive.
18. A saved level 60 should still be known after `/reload`.

### Comm test (capability only)

Solo:

19. `/duelbook commtest`. Write down every printed line: whether `SendAddonMessage` exists, whether the whisper/party/guild sends succeeded, whether the custom channel joined, and whether a message was received.

Two accounts:

20. Both accounts install this same addon and log in.
21. Account A runs `/duelbook commtest`. Account B runs `/duelbook commtest` within a few seconds.
22. If they are in the same party, each should report whether an addon message was received.
23. Repeat while both are in the same guild, then with a whisper if the client allows it.
24. Note whether joining `DuelBookTest` worked, and whether that channel stayed hidden or appeared in chat.
25. This test does not share duel results. Do not treat a failed channel join as a failed addon.

### Cleanup

26. `/duelbook resettest confirm` wipes test-season duels and `publicElo.alpha`. Release ratings stay empty.

## What to send back

1. The `/duelbook debug` Who lookup lines
2. Whether a 60/60 duel counted without targeting both players
3. The 1016 / 984 result and the Recent Duels rating change
4. Whether the window, Escape, position save, and minimap button worked
5. Whether ratings survived `/reload` and a full relog
6. The full `/duelbook commtest` output from one account, and from two accounts if you can

Then stop. Later steps wait for that confirmation.

## Later steps, not built now

- Rated sign-up list, daily reset, closest-rating matching, both-sides confirmation
- Sharing between addon users, after the comm test above
- Tip module
