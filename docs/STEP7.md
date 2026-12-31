# DuelBook 0.6.0 — automatic matchmaking and Rated-tab polish

The owner accepted 0.5.0. Rated credit still follows his spec: both players signed up, both level 60, and both duelists report the same winner within 10 minutes. An accepted challenge is still not required.

The owner's spec called this work Step 6. `docs/STEP6.md` already covers 0.5.0, so this page is `docs/STEP7.md`. Older notes are unchanged.

This page is written for a solo developer who is new to addons.

## Test season stays on

`ns.TEST_SEASON = true` in `Core.lua`.

- public duels still update `publicElo.alpha` only
- rated duels and `ratedElo` use `ratedElo.alpha`
- matches are stamped `test` / `alpha`
- fake `/duelbook testduel` rows change neither ladder
- `/duelbook resettest confirm` also clears test-season matches, acks, and the round snapshot
- the window still shows: `Test season: ratings will reset at release`

## Version

- `ns.VERSION = "0.6.0"`
- `ns.ADDON_VERSION = "0.6.0"`
- `## Version: 0.6.0` in the `.toc`

`/duelbook debug` prints `Version: 0.6.0`.

The window still uses CreateTexture solid fills. `SetBackdrop` is not called on plain frames.

## Automatic matchmaking

Every client builds pairs from the shared sign-up list with the same rule:

1. freeze a snapshot of the list 15 seconds before the round
2. sort by rated rating, high to low
3. tie-break by name
4. pair closest neighbours, which are adjacent rows after that sort

Constants at the top of `Match.lua`:

- round length: 300 seconds
- snapshot lead: 15 seconds
- starting rating gap: 100
- gap growth: 50 per waited round
- gap cap: 400
- no-result timeout: 15 minutes
- ack grace: 20 seconds

Round id is `floor(serverTime / 300)`. If `GetServerTime` is missing, DuelBook falls back to this computer's `time()` clock. Clients whose clocks disagree can disagree on the round.

### Rounds waited

Wait count is derived from the shared sign-up stamp, not a local counter:

`waited = currentRound - floor(signedAt / 300) - 1`, never below 0.

A player who signs up during a round first becomes eligible at the next round, with gap 100. Each later unpaired round widens that player's gap by 50, up to 400.

A pair is allowed only when the rating difference is within **both** players' current gaps. The tighter gap wins.

### Daily cap

The same two players are not paired if they already have 3 **confirmed** rated results since the last daily reset. That check counts shared confirmed rows in `ratedDuels`, not a private local tally.

### Carry-over

Unpaired players stay on the list and wait for the next round. Players already in an active match are left out of the snapshot.

### Opponent found

When a pairing includes you, your client broadcasts a small match ack: round id and both names.

- if the opponent's ack matches, the status becomes **Opponent found**
- if the ack never arrives, the same prompt still appears after 20 seconds

The grace exists so a missed share message does not stall the duel. The remaining risk: if the two clients computed different pairs, the grace can still show a prompt the other player does not share. Check the other player's window if that happens.

The prompt says the opponent name, their rating, and **Find them and duel**.

### No result

If the match has no confirmed result within 15 minutes, it is marked **no result** and both players return to the list. Ratings do not change.

**No duel happened** cancels the current match the same way and tells the other client.

### Manual Challenge stays

The Challenge button is still there as a fallback. Both-sides result confirmation is unchanged.

## Report result

Rated results still come from each duelist's local capture, then the sharing layer.

The **Report result** button does **not** open a winner picker. That would bypass capture. The button:

- shows that a local report exists
- re-sends that local report
- leaves confirmation to the existing both-sides rule

If no local capture exists, it says to duel in game first.

## UI polish

The Rated tab now has:

- a status strip: signed-up state, players waiting, countdown to the next round
- one large primary button: Sign up, Waiting for a match, Opponent found, Report result
- card-style player rows: class-coloured name, rating, status dot, hover highlight
- a **My match** panel with opponent, rating, and live status
- gold accents, dark panel, aligned columns, and the existing banner header

The layout takes booking-list ideas only: one large action and live status. No other addon's code, art, or text was copied.

Also kept:

- minimap button toggles the window, restyled to the same dark/gold look
- Escape closes the window
- dragging, position saving, and `/duelbook scale`

### Key binding

`Bindings.xml` sits in the addon folder. The Forever / classic client loads that file automatically. It is **not** listed in the `.toc`.

In the game key-binding screen, look under **DuelBook** for **Toggle DuelBook window**. If the entry is missing, the client did not load `Bindings.xml`; `/duelbook show` still works.

## Decisions and flags

1. Snapshot is taken 15 seconds before the round so sharing lag has a moment to settle. A client that logs in after that snapshot takes a late snapshot and may pair differently. That edge case is logged.
2. Rounds waited come from sign-up time versus round boundaries.
3. Pairing becomes **Opponent found** when both acks match, or after 20 seconds if an ack is missing.
4. Daily-cap checks count shared confirmed results.
5. Report result re-sends the local capture. It does not pick a winner by hand.
6. `Bindings.xml` is auto-loaded and is not in the `.toc`.
7. Schema is now 5. Old saved data is kept. New match tables start empty.
8. Share version stays 1. New kinds are `M` (ack) and `X` (cancel).

## Files

Load order in `DuelBook.toc` (`## Interface: 16001`):

1. `Core.lua` — replaced
2. `Levels.lua` — unchanged in behaviour
3. `Rating.lua` — unchanged in behaviour
4. `Capture.lua` — unchanged in behaviour
5. `Comm.lua` — replaced (match ack and cancel kinds)
6. `Rated.lua` — replaced (match tick, cap count, reset clears matches)
7. `Match.lua` — **new**
8. `UI.lua` — replaced (Rated-tab polish, primary button, match panel)
9. `CommTest.lua` — unchanged

Also:

- `Bindings.xml` — **new**, auto-loaded, not in the `.toc`
- `docs/STEP7.md` — **new**
- `tools/test_step7.lua` — **new**
- `README.md` — replaced
- older docs — kept

Restart the client the first time `Match.lua` or `Bindings.xml` is added.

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
| `/duelbook resettest confirm` | Wipe test-season public, rated, and match data |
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
| `/duelbook match` | Show the current rated match |

## Main functions added

- `ns.ComputeRatedPairs`, `ns.TakeMatchSnapshot`, `ns.RunMatchRound`
- `ns.CurrentMatchRound`, `ns.MatchRoundsWaited`, `ns.MatchAllowedGap`
- `ns.CountConfirmedPairToday`, `ns.PairAtDailyCap`
- `ns.HandleMatchAck`, `ns.HandleMatchCancel`, `ns.TickMatch`
- `ns.GetMyMatch`, `ns.GetRatedUiState`, `ns.GetRatedStatusStrip`
- `ns.ResendRatedReport`, `ns.CancelMyMatch`, `ns.RatedPrimaryAction`
- `DuelBook_Toggle`

## In-game test checklist

Turn on Lua errors first: `/console scriptErrors 1`. Restart the client after installing this zip.

### Window and polish

1. `/duelbook show`. The window must stay solid black, with gold accents and the `DuelBook` banner.
2. `/duelbook rated`. You should see the status strip, one large primary button, card rows, and the My match panel.
3. Hover a player card. The row should highlight.
4. Minimap button still toggles the window. Escape, drag, `/reload` position, and `/duelbook scale` still work.
5. Open the game key-binding screen. Look for DuelBook / Toggle DuelBook window. If it is missing, say so.
6. `/duelbook debug` should print `Version: 0.6.0`.

### Four-player matchmaking

Use four level-60 characters, all running this addon, and able to hear the share transport. Ratings close enough to pair: for example 1200, 1180, 1020, 1000.

7. All four sign up before a round snapshot, about 15 seconds before the 5-minute boundary.
8. After the round starts, each client should pair the same closest neighbours.
9. Each paired player should see **Opponent found**, the opponent name and rating, and **Find them and duel**.
10. The two paired players duel in game. Both clients report through local capture. Matching reports still confirm as in 0.5.0.
11. Manual **Challenge** still works as a fallback.

### No-result timeout

12. Make a pair and do **not** duel.
13. Wait 15 minutes. The match should become **no result**. Both players should be back on the waiting list. Rated ratings should not change.
14. Optional: click **No duel happened** instead of waiting. The match should cancel.

### Other checks

15. Two players more than 100 rating apart should stay unpaired on the first eligible round, then pair later as the gap widens.
16. After 3 confirmed rated results today, that pair should not be matched again.
17. `/duelbook testduel` still changes no ratings.
18. `/duelbook resettest confirm` clears matches too.
19. `/duelbook match` prints the current match or the status strip.

## What to send back

1. Whether the polished Rated tab, primary button, and My match panel looked right
2. Whether the key binding appeared
3. Whether four players paired the same way on every client
4. Whether a 15-minute no-duel match returned both players to the list
5. Any Lua error text

Then stop.
