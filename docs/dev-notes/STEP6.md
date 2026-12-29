# DuelBook 0.5.0 — Rated tab, daily sign-up, and the 5b window fix

This zip contains two things the owner asked to test together:

1. the step 5b solid-window fix, which has not been tested in game yet
2. the Rated tab with daily sign-up, manual challenges, and rated Elo

The owner's spec called this work Step 5. These notes already had `docs/STEP5.md` and `docs/STEP5b.md`, so this page is `docs/STEP6.md`. Older notes are unchanged.

This page is written for a solo developer who is new to addons.

## Test season stays on

`ns.TEST_SEASON = true` in `Core.lua`.

- public duels still update `publicElo.alpha` only
- rated duels and `ratedElo` use `ratedElo.alpha`
- fake `/duelbook testduel` rows change neither public nor rated ratings
- `/duelbook resettest confirm` wipes test-season public duels, `publicElo.alpha`, `ratedElo.alpha`, today's rated list, and rated reports
- the window still shows: `Test season: ratings will reset at release`

## Window fix (5b), now the only paint path

The 5b bug was a transparent window. Forever's modern UI engine removed `SetBackdrop` from plain frames, and the old colour fallback did not paint.

This build keeps the 5b look:

- opaque black fill
- gold border art when those textures load, otherwise a solid gold edge
- title banner, crossed-swords icon, and PvP icon
- dark striped rows

It no longer calls `SetBackdrop` on plain frames, and it no longer mixes in `BackdropTemplate`. The manual `CreateTexture` path is the one used on every client. `/duelbook debug` should print `path used: manual textures`.

That change should not break 1.12-style clients: those clients can draw textures, and the 5b fill already used that path as the safety net.

## What this step adds

### Event log

DuelBook did **not** already have a persistent event log. This build adds a capped ring buffer in SavedVariables: the last 200 entries.

- `/duelbook log` shows the last 20
- `/duelbook log 50` shows more, up to 200
- `/duelbook log clear` empties it

Rated events and handler errors go into that log. New rated handlers run inside `pcall`.

### Version

There was a version string, but it was `0.5.0-step5`, not a plain `0.5.0` constant. This build sets:

- `ns.VERSION = "0.5.0"`
- `ns.ADDON_VERSION = "0.5.0"`
- `## Version: 0.5.0` in the `.toc`

`/duelbook debug` now prints `Version: 0.5.0`.

### Rated Elo

Rated ratings live in `ratedElo`, separate from public Elo.

- start: 1000
- K-factor: 32
- 1000 vs 1000 still becomes 1016 / 984
- public duels do not write `ratedElo`
- rated confirmation does not write `publicElo`

A counted public duel still updates the Public Ladder, even if those two players are also on the rated list. The rated result is a second, separate record.

### Daily sign-up

The Rated tab replaces `Coming in a later step`.

- **Sign up for today's rated duels** checks your own level. If it is not 60, the addon refuses and says why.
- **Withdraw** removes you from today's list.
- Each sign-up and withdrawal is broadcast with name, level, rated rating, timestamp, and a version field.
- Receivers add the row to a shared list. Duplicates refresh the row. Malformed messages are ignored. The existing share throttle still applies.
- The list shows name, class colour if known, level, rated rating, and time signed up. It is sorted by rating, highest first.
- Daily reset defaults to **18:00**. `/duelbook resettime HH:MM` changes it.
- On login, entries older than the last reset are discarded.
- A player who has not re-announced for 30 minutes is dropped. While you stay signed up, your client re-announces every 10 minutes.

Reset and the 3-per-day pair cap both use that same reset boundary.

Clock:

- if `GetServerTime` exists, that clock is used
- if it is missing, DuelBook falls back to this computer's `time()` clock
- `date()` reads the stamp in the **client's local timezone**, so a reset hour is local-to-the-client unless the client clock matches server time

### Challenges

This step is manual. There is no automatic matching.

1. Select a name in the sign-up list.
2. Click **Challenge**.
3. The other player sees a small custom pop-up with **Accept** and **Decline**.
4. Nothing is auto-accepted.
5. When both have accepted, each player sees the opponent's name and rated rating, and is asked to duel in game.
6. A challenge expires after 2 minutes. The pop-up hides itself.

Ignored challenges:

- sender is not on today's list
- sender is not level 60
- you are not signed up at level 60
- too many challenges from the same sender (3 in 10 seconds)

### Rated results

A rated duel changes ratings only when:

- both duelists are on today's sign-up list
- both are level 60
- both **duelists' own clients** report the same winner within 10 minutes

A moderator or other third-party report never confirms a rated duel.

If the two reports disagree, the duel is `disputed` and ratings stay put. If only one report arrives, or the second report is late, the duel is `unconfirmed` and ratings stay put. The Rated recent list shows `[ok]`, `[disputed]`, `[unconfirmed]`, or `[capped]`. The Public Ladder recent list also tags a matching rated status.

The same two players can get rated credit at most **3 times** between one reset and the next. A fourth confirmed report that day is marked `[capped]` and does not change ratings.

The Rated leaderboard under the sign-up list shows the top 50 by rated rating.

### What was not built

Automatic matchmaking is not in this zip. Sign-up data stays in `ratedSignups`. The helper `FindClosestRatedOpponent` is present for a later step and is not used by the Rated tab.

## Decisions and flags

1. **Accepted challenge is not required for rated credit.** The owner spec counts a rated duel when both players are signed up, both are 60, and both report the same winner within 10 minutes. The coordinator notes asked for an accepted challenge in the last 15 minutes. This build follows the owner spec. Challenges still exist and are the intended way to start a rated duel. If the owner wants credit locked to an accepted challenge, that can be added later.
2. **Public capture still rates the Public Ladder.** Rated confirmation writes only `ratedElo`. A real 60/60 fight that is also captured as a public duel still moves public Elo, because that is the existing public capture path.
3. **Event log was added.** It did not exist before this zip.
4. **Share version stays 1.** New message kinds are `S`, `W`, `C`, `Y`, `N`, and `R`. Older clients ignore unknown kinds.
5. **Schema is now 4.** Old saved data is kept. New rated tables are filled in empty.

## Files

Load order in `DuelBook.toc` (`## Interface: 16001`):

1. `Core.lua` — replaced
2. `Levels.lua` — replaced (ticker also runs the rated timer)
3. `Rating.lua` — replaced (`resettest` also clears rated test-season data)
4. `Capture.lua` — replaced (local duel reports also go to the rated path)
5. `Comm.lua` — replaced (rated message kinds)
6. `Rated.lua` — **new**
7. `UI.lua` — replaced (manual backdrop path, Rated tab, challenge pop-up)
8. `CommTest.lua` — unchanged in behaviour

Also new or replaced outside the addon folder:

- `docs/STEP6.md` — **new**
- `tools/test_step6.lua` — **new**
- `README.md` — replaced
- older `docs/STEP2.md` through `docs/STEP5b.md` — kept

Restart the client the first time `Rated.lua` is added. After that, `/reload` is enough for Lua edits.

## Slash commands

| Command | Purpose |
| --- | --- |
| `/duelbook` or `/duelbook help` | Command list |
| `/duelbook debug` | Client checks, version, backdrop path, then toggle extra debug lines |
| `/duelbook persisttest` | Write a marker for `/reload` and relog |
| `/duelbook testduel` | Fake 60/60 knockout, marked TEST, no rating change |
| `/duelbook testduel fled` | Fake fled duel |
| `/duelbook testduel under60` | Fake duel that must be ignored |
| `/duelbook list` | Recent saved public duels |
| `/duelbook skips` | Ignored duels |
| `/duelbook hear <line>` | Run one system line through capture |
| `/duelbook cleartest` | Delete only fake TEST rows |
| `/duelbook show` | Open or close the window |
| `/duelbook ratings` | Print the public ladder in chat |
| `/duelbook rebuildratings` | Rebuild public ratings from saved history |
| `/duelbook resetratings confirm` | Clear the active public ratings only |
| `/duelbook resettest confirm` | Wipe test-season public and rated data |
| `/duelbook pending` | Show duels waiting for a level |
| `/duelbook commtest` | Re-check sharing transport |
| `/duelbook scale <0.7 to 1.3>` | Resize the window |
| `/duelbook share on` | Turn sharing on |
| `/duelbook share off` | Turn sharing off |
| `/duelbook rated` | Open the Rated tab |
| `/duelbook signup` | Sign up for today's rated duels |
| `/duelbook withdraw` | Leave today's rated list |
| `/duelbook resettime HH:MM` | Set the daily rated reset |
| `/duelbook log [n]` | Show the event log |
| `/duelbook log clear` | Empty the event log |

## Main functions added

- `ns.LogEvent`, `ns.SafeHandler`, `ns.PrintEventLog`, `ns.ClearEventLog`
- `ns.RatedSignup`, `ns.RatedWithdraw`, `ns.GetRatedSignupList`, `ns.PruneRatedSignups`
- `ns.SetRatedResetTime`, `ns.LastRatedReset`
- `ns.RatedChallenge`, `ns.AcceptRatedChallenge`, `ns.DeclineRatedChallenge`, `ns.ExpireRatedChallenges`
- `ns.OnLocalRatedDuel`, `ns.HandleRatedReport`, `ns.ResolveRatedDuel`, `ns.RebuildRatedRatings`
- `ns.GetRatedLadder`, `ns.GetRatedRecent`, `ns.FindClosestRatedOpponent`
- `ns.ShowRatedTab`, `ns.ShowChallengePopup`, `ns.HideChallengePopup`

## In-game test checklist

Turn on Lua errors first: `/console scriptErrors 1`. Restart the client after installing this zip.

### Window fix (5b), still untested by the owner

1. `/duelbook show`. The window must have a **solid black** background. The world should not show through the panel.
2. The border should look gold and dark. The title banner should say `DuelBook`.
3. Drag, Escape, `/reload`, and `/duelbook scale 1.2` should still work.
4. `/duelbook debug`. Write down `Version: 0.5.0` and the Backdrop check. Path used should be `manual textures`.

### Rated tab, one player

5. Click **Rated**, or type `/duelbook rated`. The placeholder text should be gone. You should see Sign up, Withdraw, Challenge, the sign-up list, and the rated leaderboard.
6. If you are not level 60, Sign up must refuse and say why.
7. On a level-60 character, `/duelbook signup`. You should appear on the list.
8. `/duelbook withdraw`. You should leave the list.
9. `/duelbook resettime 18:00` should accept. `/duelbook resettime 99:00` should refuse.
10. `/duelbook log` should show the rated lines. `/duelbook testduel` still changes no ratings.

### Two-player sign-up, challenge, and result

Use two level-60 characters, both running this addon, and able to hear the share transport.

11. Both sign up. Each client should show both names, sorted by rated rating.
12. Select the other name and click **Challenge**. The other player should see the pop-up. It must not auto-accept.
13. Click **Decline** once. Both sides should see that it was declined.
14. Challenge again and click **Accept**. Both players should see the opponent name and rated rating, and be asked to duel in game.
15. Wait more than 2 minutes on a new challenge without answering. The pop-up should hide and the challenge should expire.
16. After an accepted challenge, duel in game. Each duelist's client should send its own result report.
17. When both reports name the same winner, both clients should mark the rated duel `[ok]` and move rated ratings (1000 vs 1000 becomes 1016 / 984). Public Ladder ratings may also move, because that fight is still a public duel.
18. Repeat with the two clients reporting **different** winners, or with only one client reporting. The rated duel should show `[disputed]` or `[unconfirmed]`, and rated ratings should not change.
19. After 3 confirmed rated results between the same two players today, a fourth should show `[capped]` and leave rated ratings unchanged.
20. `/duelbook resettest confirm` should clear test-season public ratings, rated ratings, and the sign-up list.
21. `/reload` and a full relog. Sign-up rows older than the last reset should be gone. The event log should still be there unless you cleared it.

## What to send back

1. Whether the window background is solid black, with the gold border and banner
2. The `/duelbook debug` version and backdrop lines
3. Whether two-player sign-up, challenge, Accept, and the in-game duel worked
4. Whether matching reports confirmed, and whether a disputed or one-sided result left rated ratings unchanged
5. Any Lua error text

Then stop. Automatic matchmaking is still a later step.
