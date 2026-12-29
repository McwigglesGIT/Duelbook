# DuelBook step 3 — ratings, leaderboard, and the main window

This page is written for a solo developer who is new to addons. Step 2 still captures and saves duels. Step 3 adds Elo ratings and a simple window.

## Test season rule

Until the full version is released, **every saved duel is a test-season duel**. That includes:

- real duels captured from chat
- fake rows from `/duelbook testduel`

The switch is one flag in `Core.lua`:

```lua
ns.TEST_SEASON = true
```

Flip it to `false` for the full release.

While the flag is true:

- every saved duel is stamped `test = true` and `season = "alpha"`
- real captured duels **do** update ratings, so Elo and the window can be tested
- those ratings live in `DuelBookDB.testRatings`, **never** in `DuelBookDB.ratings`
- the real ratings table stays empty and ready
- fake `/duelbook testduel` rows do **not** change any ratings, not even test ratings
- the window shows: `Test season: ratings will reset at release`

`/duelbook resettest confirm` wipes test-season duels and test ratings only. Real ratings are left alone.

## Elo in one paragraph

Each player starts at **1000**. After a counted duel, the winner goes up and the loser goes down. The most either rating can move is **32** (the K-factor). Two equal players always move by 16.

The formula:

1. Expected score for the winner = `1 / (1 + 10 ^ ((loserRating - winnerRating) / 400))`
2. New winner rating = old + `32 * (1 - expected)`
3. New loser rating = old + `32 * (0 - expectedForLoser)`
4. Round to the nearest whole number

### Examples you can check

**Equal start**

- Asha 1000 beats Borin 1000
- Asha becomes **1016**
- Borin becomes **984**

**Same two players again, Asha still wins**

- Asha 1016 beats Borin 984
- Expected score for Asha is about 0.546
- Asha becomes about **1031**
- Borin becomes about **969**

Ratings never set a gold amount. They are display only.

## How a captured duel becomes a rating

1. `Capture.lua` saves the duel, stamps the test-season fields, then calls `ns.ApplyRatedDuel`.
2. If the row is a fake `testduel` (`isTest = true`), ratings are left alone.
3. Otherwise, during the test season, both players' rows in `testRatings` are updated.
4. If the window is open, it redraws.

A fled duel counts the same as a knockout: the player who stayed is the winner.

## Files

### `DuelBook/DuelBook.toc`

Now loads, in order: `Core.lua`, `Rating.lua`, `Capture.lua`, `UI.lua`.

### `DuelBook/Core.lua` — what changed

- Version is `0.3.0-step3`.
- `ns.TEST_SEASON = true` and `ns.TEST_SEASON_TAG = "alpha"`.
- Saved defaults now include `ratings`, `testRatings`, and `ratingsMeta`.
- New slash commands: `show`, `ratings`, `rebuildratings`, `resetratings confirm`, `resettest confirm`.
- On load, Core also starts ratings and the window.

### `DuelBook/Capture.lua` — what changed

- Each saved duel now also stores `test` and `season`.
- After a duel is saved, Capture calls `ns.ApplyRatedDuel(record)`.
- Fake `testduel` rows still set `isTest = true`.

### `DuelBook/Rating.lua` — new

Elo math, the two ratings tables, rebuild, and reset.

### `DuelBook/UI.lua` — new

The main window.

## Functions in Rating.lua

| Function | What it does |
| --- | --- |
| `RoundRating` | Rounds to the nearest whole number. |
| `ns.GetActiveRatingsTable` | Returns `testRatings` during the test season, otherwise `ratings`. |
| `ns.StampExistingDuelsForTestSeason` | Adds `test` / `season` to older step 2 rows that were saved before those fields existed. |
| `ns.InitRatings` | Creates missing tables, stamps old rows, and rebuilds once from history on first step 3 load. |
| `ns.EnsurePlayerRating` | Returns a player's row, creating a 1000 / 0 / 0 row if needed. Does not overwrite existing numbers. |
| `ns.ExpectedScore` | Elo expected score. |
| `ns.CalculateElo` | Returns the new winner and loser ratings. |
| `IsFakeTestDuel` | True for `/duelbook testduel` rows. |
| `ns.ApplyRatedDuel` | Updates the active ratings table after a real captured duel. Fake rows are ignored. |
| `ReplayDuel` | Applies one saved duel during a rebuild. |
| `ns.RebuildRatings` | Clears the active table and replays history. Fake rows are skipped. During the test season, real ratings stay empty. |
| `ns.ResetRatings` | After `confirm`, clears the active ratings only. History stays. Safe because rebuild can restore them. |
| `ns.ResetTestSeason` | After `confirm`, deletes test-season duels and clears `testRatings`. Real ratings stay. |
| `ns.GetLeaderboard` | Sorted list: rating high to low, then more wins, then name. |
| `ns.GetRecentDuels` | Last 20 saved duels, newest first. |
| `ns.PrintLeaderboard` | Prints the same list in chat. |

## Functions in UI.lua

| Function | What it does |
| --- | --- |
| `CreateSafeFrame` | `CreateFrame`, using `BackdropTemplate` only if that mixin exists. |
| `PaintFrame` | Uses `SetBackdrop` if the frame has it; otherwise draws a plain dark texture. |
| `MakeLabel` | Font string with a Blizzard font when available. |
| `MakeButton` | Button with `UIPanelButtonTemplate` if that template works. |
| `PageCount` / `ClampPage` | Paging math so extra rows never run off the window. |
| `DuelTimeText` | Readable time for a saved duel. |
| `ClearRow` | Empties one unused row. |
| `LayoutLeaderboardColumns` / `LayoutRecentColumns` | Column widths for each tab. |
| `ShowLeaderboard` | Draws rank, name, W, L, rating. |
| `ShowRecentDuels` | Draws winner, loser, time. Fake rows are marked `[fake]`. Other test-season rows are marked `[test]`. |
| `ns.RefreshUI` | Redraws the open tab and the test-season label. |
| `SelectTab` | Switches tabs and returns to page 1. |
| `ns.InitUI` | Builds the window once: drag, close button, Escape via `UISpecialFrames`, tabs, 8 rows, Prev/Next, mouse wheel if available. |
| `ns.ToggleMainWindow` | `/duelbook show`. |

The window shows 8 rows at a time. Extra leaderboard players or the last 20 duels use Prev / Next. That avoids errors when there are more rows than fit.

## Slash commands added in step 3

| Command | Purpose |
| --- | --- |
| `/duelbook show` | Open or close the window |
| `/duelbook ratings` | Print the leaderboard in chat |
| `/duelbook rebuildratings` | Rebuild the active ratings from saved history |
| `/duelbook resetratings confirm` | Clear the active ratings only |
| `/duelbook resettest confirm` | Wipe test-season duels and test ratings |

All step 2 commands still work.

## In-game test checklist

Turn on Lua errors first: `/console scriptErrors 1`.

A full client restart is needed the first time these new files are added. After that, `/reload` is enough for Lua edits.

### Solo

1. Log in. Existing step 2 commands should still work.
2. `/duelbook show` opens the window. The label **Test season: ratings will reset at release** is visible.
3. Drag the window by its body. It should move.
4. Press Escape. The window should close.
5. `/duelbook show` again. Click **Recent Duels**, then **Leaderboard**. Tabs should switch without errors.
6. `/duelbook testduel` and `/duelbook testduel fled`. Recent Duels should show `[fake]` rows. Leaderboard should stay empty. `/duelbook ratings` should say the leaderboard is empty.
7. `/duelbook resettest` without `confirm` should refuse and explain the confirm step.
8. `/duelbook resettest confirm` should remove the fake rows and leave both ratings tables empty.

### Two accounts or a friend

Use two level-60 characters. The moderator runs DuelBook and stands close enough to see the result line. Target each duelist once before the duel ends.

9. First real duel, both start unrated. After a knockout, chat should show test ratings **1016** and **984**. Leaderboard should list the winner first.
10. `/reload`. `/duelbook show` and `/duelbook ratings` should still show 1016 and 984. The real table is not shown.
11. A fled duel between the same two players, winner unchanged. Ratings should move again from 1016 / 984, not from 1000 / 1000.
12. Optional: a third level-60 player. After they play, the leaderboard should stay sorted by rating, highest first.
13. Recent Duels should list the real fights as `[test]`, newest first. If more than 8 rows exist, Prev / Next should work.
14. `/duelbook persisttest`, `/reload`, then a full relog. Ratings and the duel list should survive both.
15. `/duelbook resetratings confirm` clears the leaderboard but keeps the duel list. `/duelbook rebuildratings` brings the same ratings back.
16. `/duelbook resettest confirm` wipes the test-season duels and test ratings. Leaderboard is empty. This is the clean start for the full release.

## What to send back

1. Whether the window opened, dragged, closed with Escape, and switched tabs
2. The 1016 / 984 result from the first real 60/60 duel
3. Whether those ratings survived `/reload` and a full relog
4. Confirmation that `/duelbook testduel` did not change the leaderboard
5. Confirmation that `/duelbook resettest confirm` cleared test data

Then stop. Later steps wait for that confirmation.
