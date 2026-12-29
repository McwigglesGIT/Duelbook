# DuelBook

Level-60 duel tracker and rated ladder for World of Warcraft: Forever.

![DuelBook 0.6.1 window mock: Public Ladder and Rated tabs](docs/images/ui-0.6.1-mock.png)

![Interface 16001](https://img.shields.io/badge/Interface-16001-blue)
![Lua 5.1](https://img.shields.io/badge/Lua-5.1-blue)

DuelBook records nearby level-60 duels, keeps a public Elo ladder, and runs a daily rated sign-up with matchmaking. Data stays on the player's computer and is shared peer-to-peer with other DuelBook users.

Current version: **0.6.1**. See [CHANGELOG.md](CHANGELOG.md) for the full history.

## Features

- Captures duel results from the client's own global strings, so the matcher follows the client's language.
- Counts a duel only when both players are confirmed level 60.
- Public Elo ladder (start 1000, K-factor 32).
- Rated daily sign-up with a separate rated Elo ladder.
- Deterministic matchmaking: every client pairs the same frozen sign-up list.
- Rated results need both duelists to report the same winner. The same pair can earn rated credit at most 3 times per day.
- Peer-to-peer sharing over addon messages, with a hidden custom channel as fallback.
- Live main window with Ladder, Rated, and Recent tabs.
- Minimap button and a key binding to toggle the window.
- Test season: ratings shown now reset at the full release.

## Installation

1. Download the latest source or a release zip.
2. Copy the `DuelBook` folder into the Forever AddOns directory:

```
World of Warcraft/_forever_/Interface/AddOns/DuelBook/DuelBook.toc
```

3. Restart the client after the first install, and whenever a new file is added. Later Lua edits need `/reload`.
4. On the character screen, open **AddOns** and enable DuelBook.
5. Log in. A DuelBook line in chat confirms the addon loaded.

From this repository, the drop-in folder is `DuelBook/` at the top level.

## Usage

`/duelbook` and `/dbook` are the same command. Type `/duelbook` for this list in chat.

| Command | What it does |
| --- | --- |
| `/duelbook` or `/duelbook help` | Show the command list |
| `/duelbook show` | Open or close the main window |
| `/duelbook rated` | Open the Rated tab |
| `/duelbook signup` | Sign up for today's rated duels |
| `/duelbook withdraw` | Leave today's rated list |
| `/duelbook match` | Show the current rated match |
| `/duelbook ratings` | Print the public ladder in chat |
| `/duelbook list` | Show recent saved duels |
| `/duelbook skips` | Show recently ignored duels |
| `/duelbook pending` | Show duels waiting for a level |
| `/duelbook scale <0.7 to 1.3>` | Resize the window |
| `/duelbook share on` or `off` | Turn sharing on or off |
| `/duelbook resettime HH:MM` | Set the daily rated reset (default 18:00) |
| `/duelbook log [n]` | Show the event log |
| `/duelbook log clear` | Empty the event log |
| `/duelbook debug` | Print client checks, then toggle extra debug lines |
| `/duelbook commtest` | Check addon messages and a custom channel |
| `/duelbook persisttest` | Write a marker to test `/reload` and a full relog |
| `/duelbook hear <line>` | Run one system-chat line through capture |
| `/duelbook testduel` | Save a fake 60/60 knockout, marked TEST |
| `/duelbook testduel fled` | Save a fake fled result, marked TEST |
| `/duelbook testduel under60` | Offer a fake duel that must be ignored |
| `/duelbook cleartest` | Delete only the TEST duels |
| `/duelbook rebuildratings` | Rebuild public ratings from saved real duels |
| `/duelbook resetratings confirm` | Clear the active public ratings only |
| `/duelbook resettest confirm` | Wipe test-season duels, ratings, and matches |

You can also bind **Toggle DuelBook window** in the game key-binding screen, under DuelBook.

## How it works

Load order is set in `DuelBook/DuelBook.toc`. `Bindings.xml` is loaded by the client automatically.

| File | Role |
| --- | --- |
| `Core.lua` | Starts the addon, SavedVariables, schema migration, slash commands, and the event log |
| `Levels.lua` | Learns levels from visible units, cache, and a quiet `/who` queue |
| `Rating.lua` | Public Elo math, rebuild, and the public ladder |
| `Capture.lua` | Parses duel result lines and applies the level-60 gate |
| `Comm.lua` | Peer-to-peer sharing of levels, duels, sign-ups, and match messages |
| `Rated.lua` | Daily sign-up, challenges, both-sides confirmation, and rated Elo |
| `Match.lua` | Deterministic rated pairing and match timeouts |
| `UI.lua` | Main window, minimap button, and live refresh |
| `CommTest.lua` | `/duelbook commtest` transport check |
| `Bindings.xml` | Key binding that toggles the window |

Data flow:

1. **Capture** reads a nearby duel result from system chat.
2. **Levels** confirms both players are 60, waiting up to 5 minutes if a level is still unknown.
3. **Rating** updates public Elo for a counted public duel.
4. **Rated / Match** handle sign-up, pairing, and rated Elo when both duelists confirm.
5. **Comm** shares reports with other DuelBook users.
6. **UI** redraws the ladder, rated list, and recent duels.

Saved data lives in `DuelBookDB`. `schemaVersion` is currently **5**. On load, missing keys are filled in and older ratings are copied forward. Existing rows are kept.

While `TEST_SEASON` is true in `Core.lua`, real captured public duels update `publicElo.alpha` only, and confirmed rated duels update `ratedElo.alpha` only. Fake testduel rows change no ratings.

## Design principles

- No trade or gold handling. No wagering. Ratings are never tied to gold.
- No donation prompts in game.
- Written for Lua 5.1. Newer or optional game APIs are guarded.
- Intended to be checked with luacheck and offline tests. Those tooling files are not in the 0.6.1 source drop.

## Reporting bugs

Open a [bug report](https://github.com/McwigglesGIT/Duelbook/issues/new?template=bug_report.yml) and include:

- DuelBook version (`/duelbook debug` prints it)
- Forever client build
- steps to reproduce
- the exact error text, if any
- screenshots when the window is involved

An in-game bug report export is planned for 0.7.0. Until then, paste `/duelbook debug` output and `/duelbook log` lines into the issue.

Feature ideas can go in a [feature request](https://github.com/McwigglesGIT/Duelbook/issues/new?template=feature_request.yml).

## Roadmap

- **0.7.0:** options window, in-game bug report export, and PvP decorations.
- Full release: turn the test season off. Test-season ratings reset; the release ladder starts empty.

Developer notes for each build step are in [`docs/dev-notes/`](docs/dev-notes/).

## Status

**Alpha. Test season is on.** Expect bugs. Ratings shown now will reset at release.

Not every Forever build has been tested yet.

## License

All rights reserved.

No open-source license file is published with this repository. You may read the source. Copying, redistribution, or reuse needs the author's permission.
