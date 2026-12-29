# DuelBook step 2 — duel capture, storage, and the persistence test

This page is written for a solo developer who is new to addons. It explains every file and every function in plain language, then gives a numbered in-game test.

Step 2 does **not** add ratings, a leaderboard, brackets, a main window, or the tip module. Those come later.

## What step 2 does

When a nearby duel ends, the game prints a system chat line such as:

- `Asha Brightvale has defeated Borin Stonehelm in a duel`
- `Borin Stonehelm has fled from Asha Brightvale in a duel`

DuelBook listens for that line, reads the two names from the client's own text templates (not from hardcoded English), checks that **both** players are level 60, and saves the result on **this** computer only.

If a level cannot be read, the duel is **not** counted. Chat says why.

## Install

1. Copy the `DuelBook` folder into:

   `World of Warcraft/_forever_/Interface/AddOns/`

2. Confirm this file exists:

   `World of Warcraft/_forever_/Interface/AddOns/DuelBook/DuelBook.toc`

3. Start the Forever client. On the character screen, click **AddOns** and make sure DuelBook is enabled.

4. Log in. You should see a DuelBook line in chat.

A full client restart is required the first time, and whenever a new file is added. After that, `/reload` is enough for Lua edits.

## Global string names — what research found

The original notes used the example name `DUEL_WINNER_KNOCKED_OUT`. That name is **not** the real global.

| Client | Knockout global | Knockout text (enUS) | Flee global | Flee text (enUS) |
| --- | --- | --- | --- | --- |
| Vanilla 1.12 | `DUEL_WINNER_KNOCKOUT` | `%1$s has defeated %2$s in a duel` | `DUEL_WINNER_RETREAT` | `%2$s has fled from %1$s in a duel` |
| Classic Era 1.15.9 (interface 11xxx) | same | same | same | same |
| Forever 1.60.1 (interface 16001) | same | same | same | same |

In both templates, `%1$s` is the **winner** and `%2$s` is the **loser**. The flee line prints the loser first, which is why the numbers are swapped.

`DUEL_WINNER_KNOCKED_OUT` was missing from:

- vanilla 1.12 GlobalStrings
- Classic Era 1.15.9 GlobalStrings
- Forever 1.60.1 GlobalStrings (including the Forever UI dump)

A Forever string lookup for `DUEL_WINNER_KNOCKED_OUT` returned "not found". `DUEL_WINNER_KNOCKOUT` and `DUEL_WINNER_RETREAT` were present.

DuelBook therefore:

1. Builds patterns from `DUEL_WINNER_KNOCKOUT` and `DUEL_WINNER_RETREAT`.
2. Also checks `DUEL_WINNER_KNOCKED_OUT` in `/duelbook debug`, in case a private build used the other name.
3. Does **not** hardcode the English sentences as the matcher. If your client is not English, the patterns follow that language's strings.

### Is a 16001 client more like vanilla or Classic Era?

For **these two strings**, vanilla 1.12, Classic Era, and Forever currently agree.

The Forever **client itself** is not a 1.12 or Classic Era program. Public Forever addon notes describe it as a modern (Mainline) UI client with interface `16001`. DuelBook still uses older, widely available APIs (`CreateFrame`, `CHAT_MSG_SYSTEM`, `UnitLevel`, `UnitName`) and guards anything newer (`GetServerTime`, `GetUnitName`, `issecretvalue`, nameplates).

### What is still uncertain, and must be checked in your client

- Your exact Forever build could theoretically rename a string. `/duelbook debug` prints what **your** client actually has.
- Forever chat shows two-part names (`First Surname`). Capture allows spaces in names. Please confirm a real duel line looks like the examples above.
- Nearby players should see the result line. If the moderator stands too far away, the line may never appear, and nothing can be saved.
- Forever can hide some values from addons ("secret values"). DuelBook refuses to use a hidden value and treats it as unknown.

## How levels are obtained

The game does not offer a simple "give me the level of the player named X" call. DuelBook can only read a level from a unit it can see:

- `player` — you
- `target` — whoever you have targeted
- `mouseover` — whoever the mouse is over
- `focus` — your focus target, if the client has one
- `party1` … and `raid1` … — group members
- `nameplate1` … — nearby nameplates, if the client exposes them

When you target, mouse over, or group with someone, DuelBook remembers that person's full name and level for the rest of the session.

On Forever, `UnitName("target")` returns first name and surname separately. DuelBook prefers `GetUnitName`, which returns `First Surname` as one string, so it can match the chat line.

**Moderator habit that makes capture work:** before the duel ends, target each duelist once (or mouse over them). If DuelBook never saw a player, it cannot prove they are 60, and the duel is ignored.

If either level is missing, not a number, hidden by the client, or not 60, the duel is not saved.

## Saved data

The TOC asks the game to save a table named `DuelBookDB`. On `ADDON_LOADED`, DuelBook creates that table if needed and fills in missing keys only. Existing keys are left alone.

Reserved now, even though later steps do not use them yet:

- `schemaVersion`
- `settings.tipJarEnabled = false`
- `duels`
- `tipWindows`
- `tipEntries`
- `persist` (used by the persistence test)

No tip logic is included.

Each counted duel stores:

- `winner`, `loser`
- `outcome` (`knockout` or `fled`)
- `serverTime` and `timeSource`
- `winnerLevel`, `loserLevel`
- `isTest` (true only for `/duelbook testduel`)

Time comes from `GetServerTime()` when that function exists. If it does not, DuelBook falls back to `time()` (this computer's clock) and records `timeSource = "time"`.

## Files

### `DuelBook/DuelBook.toc`

The addon's ID card. The game reads this first.

- `Interface: 16001` — Forever 1.60.1
- `Title: DuelBook`
- `Notes: Level 60 duel tracker.` — short and neutral
- `SavedVariables: DuelBookDB` — keep data after logout
- Then it loads `Core.lua`, then `Capture.lua`

### `DuelBook/Core.lua`

Starts the addon, prepares saved data, owns `/duelbook`, and reports the persistence check.

### `DuelBook/Capture.lua`

Builds patterns, listens for system chat, remembers levels, applies the level-60 rule, and saves duels.

## Functions in Core.lua

| Function | What it does |
| --- | --- |
| `MergeDefaults` | Copies missing keys from the default table into saved data. Never overwrites a key that already exists. Nested tables are merged the same way. |
| `ns.IsSecret` | Returns true if Forever has hidden a value from addons. On clients without `issecretvalue`, it returns false. |
| `ns.SafeCall` | Calls a game function and returns nil if the function is missing, errors, or returns a hidden value. |
| `ns.Print` | Writes one DuelBook line to chat. |
| `ns.Debug` | Writes a quieter line, but only after debug is turned on. |
| `ns.Now` | Returns the current time and which clock was used (`GetServerTime` or `time`). |
| `ns.FormatTime` | Turns a time number into `YYYY-MM-DD HH:MM:SS` for chat. |
| `ns.InitDB` | Creates `DuelBookDB` if needed and merges defaults. |
| `ns.WritePersistMarker` | Used by `/duelbook persisttest`. Increases a counter and stores the time and duel count. |
| `ns.ReportPersistence` | After login or `/reload`, says whether the previous marker was found. |
| `PrintHelp` | Lists the slash commands. |
| `OnSlash` | Reads `/duelbook ...` and runs the matching command. |
| Event frame | On `ADDON_LOADED`, starts the database and capture. On `PLAYER_LOGIN`, reports persistence. Other events are forwarded to Capture.lua. |

## Functions in Capture.lua

| Function | What it does |
| --- | --- |
| `RememberSkip` | Stores an ignored duel in memory and prints the reason. |
| `ns.StripChatDecorations` | Removes colour codes and player links from a chat line. |
| `ns.NormalizeName` | Cleans a name and treats a hyphen as a space, so Forever names match. |
| `ns.GlobalStringToPattern` | Turns a global format string into a Lua pattern. Handles `%1$s`, `%2$s`, `%s`, and escapes magic characters such as `.` and `-`. |
| `WinnerLoserFromMatch` | Uses the `%1$s` / `%2$s` positions so the flee line still yields the correct winner and loser. |
| `ns.BuildDuelPatterns` | Builds the knockout and fled patterns from the live globals. |
| `ns.ParseDuelMessage` | Returns winner, loser, and outcome if the line is a duel result. |
| `UsesSurnames` | True on Forever-style clients, so a two-part `UnitName` is joined with a space. |
| `ns.FullUnitName` | Full display name for a unit. Prefers `GetUnitName`. |
| `ns.ReadUnitLevel` | Reads `UnitLevel` and rejects hidden, missing, or skull (`-1`) levels. |
| `ns.RememberUnit` | If the unit is a visible player with a readable level, stores name → level. |
| `ns.RememberVisibleUnits` | Scans you, target, mouseover, focus, group, and nameplates. |
| `ns.LookupLevel` | Finds a cached level for a name from the result line. First-name fallback is used only when exactly one cached full name has that first name. |
| `ns.EvaluateDuel` | The level-60 gate. Unknown or under-60 means "do not count". |
| `ns.SaveDuel` | Appends one record to `DuelBookDB.duels`. |
| `ns.ConsiderDuel` | Shared path for real results and test duels. Saves only if `EvaluateDuel` passes. |
| `ns.OnSystemChat` | Parses a system line and tries to count it. |
| `ns.InsertTestDuel` | Fake knockout, fake fled, or fake under-60, so you can test without a partner. |
| `ns.ListRecentDuels` | Prints recent saved duels. |
| `ns.ListRecentSkips` | Prints ignored duels from this session. |
| `ns.ClearTestDuels` | Deletes only rows marked TEST. |
| `ns.PrintGlobalChecks` | `/duelbook debug` report: which globals exist, their values, the built patterns, and whether `GetServerTime` exists. |
| `ns.InitCapture` | Builds patterns and registers chat / target / group events. |
| `ns.HandleCaptureEvent` | Receives those events from Core.lua. |

## Slash commands

| Command | Purpose |
| --- | --- |
| `/duelbook` | Help |
| `/duelbook debug` | Print the global-string check, then toggle extra debug lines |
| `/duelbook persisttest` | Write the persistence marker |
| `/duelbook testduel` | Save a fake 60/60 knockout marked TEST |
| `/duelbook testduel fled` | Save a fake 60/60 fled result marked TEST |
| `/duelbook testduel under60` | Offer a fake 60 vs 42 duel; it must be ignored |
| `/duelbook list` | Show recent saved duels |
| `/duelbook skips` | Show ignored duels from this session |
| `/duelbook hear <line>` | Feed one system line through capture by hand |
| `/duelbook cleartest` | Delete TEST rows only |

## In-game test plan

Use two accounts, or one account plus a friend. You also need a way to have one character below 60 for test 5. The moderator is the character with DuelBook installed.

Turn on Lua errors first:

```
/console scriptErrors 1
```

### 1. Load and string check

1. Log in on the moderator.
2. Expect a line like `DuelBook: Loaded. Saved duels on this client: 0.`
3. On a first-ever login, expect `Persistence check: no marker found.` That is normal.
4. Type `/duelbook debug`.
5. Expect:
   - `DUEL_WINNER_KNOCKED_OUT is MISSING` (this is the expected research result)
   - `DUEL_WINNER_KNOCKOUT EXISTS = "%1$s has defeated %2$s in a duel"` (or your client's language)
   - `DUEL_WINNER_RETREAT EXISTS = "%2$s has fled from %1$s in a duel"`
   - `GetServerTime EXISTS` on current Forever builds
   - two built patterns
6. If `DUEL_WINNER_KNOCKOUT` is missing, or the text is different, stop and copy the debug output. Capture cannot be trusted until that is understood.
7. Type `/duelbook debug` again to turn extra debug lines back off, unless you want them on.

### 2. Solo fake duels (no partner needed)

1. `/duelbook testduel`  
   Expect: `Counted [TEST] knockout: Test Winner (60) beat Test Loser (60).`
2. `/duelbook testduel fled`  
   Expect: `Counted [TEST] fled: ...`
3. `/duelbook testduel under60`  
   Expect: `Ignored a duel ... both players must be level 60 ...`
4. `/duelbook list`  
   Expect two TEST rows, and **no** under-60 row.

### 3. Persistence: `/reload`

1. `/duelbook persisttest`
2. Expect `Persistence marker written` and `counter = 1` (or higher if you ran it before).
3. Type `/reload`.
4. Expect `Persistence check: previous marker FOUND` and the same counter.
5. `/duelbook list` should still show the TEST duels.

If the marker is **not** found after `/reload`, the Forever SavedVariables reload bug is still present on your client. Stop and report that. Do not continue to later steps until data survives `/reload`.

### 4. Persistence: full relog

1. `/duelbook persisttest` again so the counter increases.
2. Log out to the character screen, then quit the client completely.
3. Start the client and log back in.
4. Expect `previous marker FOUND` with the new counter.
5. `/duelbook list` should still show the same duels.

If `/reload` worked but a full relog did not, report that separately.

### 5. Real knockout, both level 60

1. Stand the moderator close enough to see the duelists' system messages.
2. Target duelist A, then target duelist B, so DuelBook can read both levels. With debug on, targeting is enough; you do not need a command.
3. Have the two level-60 characters duel until one is knocked out.
4. Expect a system line like `Winner has defeated Loser in a duel`.
5. Expect `DuelBook: Counted knockout: Winner (60) beat Loser (60).`
6. `/duelbook list` should show that real duel **without** a TEST tag.

If you see `Ignored a duel` and a level reason, target both players and repeat. If the system line never appears on the moderator, move closer.

### 6. Real fled duel, both level 60

1. Target both duelists again.
2. Have one player run away from the duel flag, or use `/forfeit`.
3. Expect a system line like `Loser has fled from Winner in a duel`.
4. Expect `Counted fled: Winner (60) beat Loser (60).` The winner is the player who stayed.

### 7. One player under 60 — must be ignored

1. Use a character below 60, or a friend who is not 60.
2. Moderator targets both players.
3. Let them duel to a finish.
4. Expect `Ignored a duel` and a message that both players must be level 60.
5. `/duelbook list` must **not** add this fight.
6. `/duelbook skips` should show the ignored row.

### 8. Cleanup

```
/duelbook cleartest
/duelbook list
```

TEST rows should be gone. Real counted duels from tests 5 and 6 should remain.

## What to send back after testing

Please copy:

1. The full `/duelbook debug` output
2. Whether `/reload` found the marker
3. Whether a full relog found the marker
4. The chat lines from the 60/60 knockout, the fled duel, and the under-60 duel
5. `/duelbook list` after those three real duels

Then stop. Step 3 (ratings and leaderboard) waits for that confirmation.
