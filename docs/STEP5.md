# DuelBook step 5 — window polish and sharing

This page is written for a solo developer who is new to addons. Step 5 keeps the step 4 capture, levels, and Public Ladder. It polishes the window and adds sharing between DuelBook users.

The owner confirmed step 4 in game. He has not yet sent `/duelbook debug` Who lines or `/duelbook commtest` results, so sharing picks its transport at runtime.

## Test season stays on

`ns.TEST_SEASON = true` in `Core.lua`.

- every saved duel, including a shared report, is stamped `test = true` and `season = "alpha"`
- fake `/duelbook testduel` rows still change no rating and are not broadcast
- `/duelbook resettest confirm` wipes test-season duels, including shared reports, and clears `publicElo.alpha`
- the window still shows: `Test season: ratings will reset at release`

## Part A — window polish

The window now has:

- a dark panel with a gold-trimmed border, using `SetBackdrop` and a plain table
- a title banner across the top with the text `DuelBook`
- a close button in the corner
- real tab buttons along the bottom, with the active tab highlighted
- alternating row stripes
- gold names and rank marks (`1*`, `2*`, `3*`) for places 1 to 3
- class colours for names when the class is known
- green / red rating changes in Recent Duels
- drag, Escape, and saved position, same as before
- `/duelbook scale 0.7` to `/duelbook scale 1.3`

Textures come from the default client, for example:

- `Interface\DialogFrame\UI-DialogBox-Background`
- `Interface\Tooltips\UI-Tooltip-Border`
- `Interface\Tooltips\UI-Tooltip-Background`
- `Interface\PaperDollInfoFrame\UI-Character-ActiveTab`
- `Interface\PaperDollInfoFrame\UI-Character-InActiveTab`

A solid colour is painted behind those textures. If a path is missing, the panel still has a dark fill instead of an empty hole.

Class is learned from `UnitClass` when the player is visible, from `/who` results, and from the login announce. Colours use `RAID_CLASS_COLORS` when that table exists, otherwise a built-in table.

The Rated tab is still only the text `Coming in a later step`.

## Part B — sharing

### Transport is chosen at runtime

`/duelbook commtest` re-checks the client and prints which of these work:

1. `SendAddonMessage`
2. a hidden custom chat channel using `JoinChannelByName` and `SendChatMessage`
3. neither

The result is saved in `DuelBookDB.settings.transport`.

Sharing then uses:

1. `SendAddonMessage` if that works (party, raid, guild)
2. otherwise the hidden channel
3. otherwise sharing stays off. No fake sharing is built.

**Addon messages do not reach strangers** who are not in your party, raid, or guild. A hidden channel would add a way for nearby or realm-wide DuelBook users to hear each other without grouping. That is why the channel is the fallback.

If the hidden channel is used, DuelBook tries to keep those lines out of every chat frame: it removes the channel from chat frames and installs a chat filter. If a line still appears, say so.

### What gets shared

On login, and when you join a group, DuelBook announces your name, level, and class. Other users cache that level, so lookup can know a DuelBook user without targeting.

When a valid level-60 duel is recorded, DuelBook broadcasts a compact message: winner, loser, time, outcome, levels, reporter, and a short id.

Receivers store it as a reported duel and update the Public Ladder. Duplicates are ignored by id.

- reported by only one side = `unconfirmed` (Recent Duels shows `[?]`)
- both duelists report the same result = `confirmed` (Recent Duels shows `[ok]`)

A local capture by the moderator merges with an incoming report of the same duel. It does not count twice.

### Duel ids

The id is built from winner, loser, outcome, and server time rounded to a 60-second window. Two clients that see the same fight a few seconds apart still produce the same id. A second check also merges the same pair if the times are within 90 seconds.

### Ratings and order

Each distinct duel is applied once. If reports arrive out of time order, ratings are rebuilt from oldest to newest, then by winner and loser. That way every client converges on the same ladder.

### Unconfirmed reports can be forged

Anyone running a modified addon can send a fake unconfirmed report. Per the owner's spec, those reports still update the Public Ladder, and they are marked `[?]` in Recent Duels.

To switch later to confirmed-only ratings, change one constant in `Rating.lua`:

```lua
ns.PUBLIC_LADDER_CONFIRMED_ONLY = false
```

Set it to `true` and only local captures plus confirmed reports will change ratings. The default follows the owner's spec: unconfirmed reports still count, and they stay marked.

### Safety

- at most 4 outgoing messages every 10 seconds; extras wait in a queue
- each sender is limited to 8 accepted messages every 10 seconds
- malformed, oversized, or wrong-version messages are ignored
- every message starts with `DB5` and a version number
- names must be a sane length; levels must be 1 to 60; duel times must be recent
- messages from yourself are ignored as duplicates
- `/duelbook share on` and `/duelbook share off`

Shared duels still require both levels to be 60.

## Hidden channel notes

A custom channel is ordinary chat. Other players can join it if they know the name. DuelBook tries to hide it, but a client may still show a join notice. Do not use the channel for ordinary conversation. Some realms treat addon traffic on public channels as poor etiquette, and Classic later blocked addon messages on custom channels. This step uses plain `SendChatMessage` only as a fallback, and only for the compact `DB5|...` lines.

## Files

Load order in `DuelBook.toc` (`## Interface: 16001` is unchanged):

1. `Core.lua` — replaced
2. `Levels.lua` — replaced (who results now also save class; ticker also runs the share queue)
3. `Rating.lua` — replaced
4. `Capture.lua` — replaced
5. `Comm.lua` — **new**
6. `UI.lua` — replaced
7. `CommTest.lua` — replaced

Docs kept in the zip: `docs/STEP2.md`, `docs/STEP3.md`, `docs/STEP4.md`, `docs/STEP5.md`.

## Slash commands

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
| `/duelbook rebuildratings` | Rebuild ratings from saved history |
| `/duelbook resetratings confirm` | Clear the active ratings only |
| `/duelbook resettest confirm` | Wipe test-season duels and test-season ratings |
| `/duelbook pending` | Show duels waiting for a level |
| `/duelbook commtest` | Re-check addon messages and a custom channel |
| `/duelbook scale <0.7 to 1.3>` | Resize the window |
| `/duelbook share on` | Turn sharing on |
| `/duelbook share off` | Turn sharing off |

## In-game test checklist

Turn on Lua errors first: `/console scriptErrors 1`.

A full client restart is needed the first time `Comm.lua` is added. After that, `/reload` is enough for Lua edits.

### Window

1. `/duelbook show`. The window should be a dark panel with a gold trim, a `DuelBook` banner, and a close button.
2. Tabs sit along the bottom. The active tab is highlighted.
3. Places 1 to 3 have gold rank marks. Names use class colour when the class is known.
4. Recent Duels shows green or red rating changes.
5. Drag the window, press Escape, `/reload`, open it again. Position should come back.
6. `/duelbook scale 1.2` should enlarge the window. `/duelbook scale 0.8` should shrink it. `/duelbook scale 2` should refuse.
7. Rated still says `Coming in a later step`. The test-season label is still visible.

### Transport

8. `/duelbook commtest`. Write down every line, including which transport it chose.
9. If it chose `SendAddonMessage`, remember that strangers who are not grouped or guilded will not hear those messages.
10. If it chose the hidden channel, check that `DB5` lines do not appear in chat.

### Two-player sharing

Use two level-60 characters, both running this addon.

11. Both log in. Each should announce. On the other client, that name and level should be known without targeting. `/duelbook debug` can help if needed.
12. `/duelbook share off` on one client. The other client's announce should be ignored. Turn sharing back on.
13. The two characters duel. Each client that sees the result should save it once.
14. A third client that did not see the fight, but can hear the share transport, should get a reported duel marked `[?]` if only one duelist's client sent it.
15. When both duelists' clients have reported the same result, the mark should become `[ok]`.
16. The Public Ladder on both clients should show the same ratings after both reports, even if the messages arrived in a different order.
17. `/duelbook testduel` still changes no rating and should not create a shared report.
18. `/duelbook resettest confirm` clears shared test-season duels too.
19. `/reload` and a full relog. Duels, ratings, scale, and share on/off should survive.

## What to send back

1. Whether the polished window, tabs, scale, Escape, and position save worked
2. The full `/duelbook commtest` output
3. Whether a login announce reached the other DuelBook user
4. Whether a shared duel appeared once, marked `[?]` then `[ok]`
5. Whether both ladders matched after the two-player test

Then stop. The Rated sign-up system is still a later step.
