# DuelBook

Level-bracket public duel tracker for World of Warcraft: Forever.

<p>
  <img src="docs/images/ui-0.7.7-horde.png" alt="DuelBook 0.7.7 Horde Public Ladder" width="48%">
  <img src="docs/images/ui-0.7.7-alliance.png" alt="DuelBook 0.7.7 Alliance Public Ladder" width="48%">
</p>

![DuelBook 0.7.7 empty Horde bracket](docs/images/ui-0.7.7-horde-empty.png)

![Interface 16001](https://img.shields.io/badge/Interface-16001-blue)
![Lua 5.1](https://img.shields.io/badge/Lua-5.1-blue)

DuelBook records nearby same-bracket duels and keeps an all-time public Elo ladder for each level bracket. Ranked Weekly and Leagues are coming soon. Data stays on the player's computer and is shared peer-to-peer with other DuelBook users.

Current version: **0.7.7**. See [CHANGELOG.md](CHANGELOG.md) for the full history.

## Features

- Captures duel results from the client's own global strings, so the matcher follows the client's language.
- Counts a public duel only when both levels are known and fall in the same bracket: 10-19, 20-29, 30-39, 40-49, 50-59, or 60. Below 10 never counts.
- Public Elo ladders per bracket. Ladder and Recent open on the player's own bracket.
- Elo starts at 1500. K is 40 for the first 19 counted games, then 24, or 16 from 2200. Provisional ratings show a muted `?`.
- Only the first 3 counted public duels per pair per server day change ratings.
- Ranked and Leagues tabs stay locked, with a padlock and the tooltip `Season 1 coming soon`.
- Peer-to-peer sharing over addon messages, with a hidden custom channel as fallback. Incoming share messages are rate-limited and checked before a row is saved.
- Version check: a newer DuelBook on another client notifies once per session.
- Live main window with Ladder, Ranked, Leagues, Recent, and Notifications tabs.
- Notifications tab for addon notices, with an unread badge. Chat stays for slash-command answers.
- Options window for scale, lock, opacity, alerts, sharing, bugs, and about.
- `/duelbook selftest` runs in-game checks for saved data, the window, tabs, Elo, sharing, toasts, and sounds, then prints a pass/fail summary.
- Win and loss toasts with the DuelBook wordmark, the result, and the rating change. Drag to move, click to open the Ladder. Options can hide the banner or its sound.
- Victory and Defeat sound pickers. Both default to `DuelBook Announcer`, which plays the author's recorded voice lines. If a file will not play, DuelBook falls back to Classic, a built-in sound, then silence.
- `Count only witnessed duels` is off during the test season and turns on at the official release.
- Save-safety notice if the previous session did not log out cleanly. Saved duels are capped at 3000; older rows fold into the rating base.
- In-game bug capture, a red dot on the options cog, and a copy-to-issue export.
- Ornate Horde and Alliance faction frames: banner, side edges, bottom bar, and corner pieces. Neutral theme and the shoulder toggle hide the ornate pieces.
- Top three ladder rows use gold, silver, and bronze tint, a laurel, and a crown.
- Round minimap button: left-click toggles the window, right-click opens Options.
- Key binding to toggle the window.
- Test season: ratings shown now reset at the full release.

## Installation

1. Download the latest source or a release zip.
2. Copy the `DuelBook` folder into the Forever AddOns directory:

```
World of Warcraft/_forever_/Interface/AddOns/DuelBook/DuelBook.toc
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Minimap.lua
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Toast.lua
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Media/Horde-Banner.tga
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Media/Alliance-Banner.tga
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Media/Victory.ogg
```

3. Restart the client after the first install, and whenever a new file is added. New or changed sound files also need a full client restart. Later Lua edits need `/reload`.
4. On the character screen, open **AddOns** and enable DuelBook.
5. Log in. A DuelBook line in chat confirms the addon loaded.

From this repository, the drop-in folder is `DuelBook/` at the top level. The `Media` folder must stay inside it.

## Usage

`/duelbook` and `/dbook` are the same command. Type `/duelbook` for this list in chat.

| Command | What it does |
| --- | --- |
| `/duelbook` or `/duelbook help` | Show the command list |
| `/duelbook show` | Open or close the main window |
| `/duelbook options` or `/duelbook config` | Open the Options window |
| `/duelbook rated` | Ranked Weekly is coming soon |
| `/duelbook notifications` | Open the Notifications tab |
| `/duelbook minimap` | Show or hide the minimap button |
| `/duelbook minimap reset` | Put the minimap button back at its default angle |
| `/duelbook selftest` | Run the in-game checks and print a pass/fail summary |
| `/duelbook signup` | Ranked Weekly is coming soon |
| `/duelbook withdraw` | Ranked Weekly is coming soon |
| `/duelbook match` | Ranked Weekly is coming soon |
| `/duelbook ratings` | Print the selected public ladder in chat |
| `/duelbook list` | Show recent duels in your own bracket |
| `/duelbook list 20` | Show recent duels in the 20-29 bracket |
| `/duelbook skips` | Show recently ignored duels |
| `/duelbook pending` | Show duels waiting for a level |
| `/duelbook scale <0.7 to 1.3>` | Resize the window |
| `/duelbook share on` or `off` | Turn sharing on or off |
| `/duelbook resettime HH:MM` | Ranked Weekly is coming soon |
| `/duelbook bug [text]` | Open the bug report dialog, or save text and open the copy box |
| `/duelbook bugs` | List captured issues |
| `/duelbook bugs clear confirm` | Clear captured issues and player reports |
| `/duelbook log [n]` | Show the event log |
| `/duelbook log clear` | Empty the event log |
| `/duelbook debug` | Print client checks, then toggle extra debug lines |
| `/duelbook debug throw` | Raise a deliberate test error while debug is on |
| `/duelbook commtest` | Check addon messages and a custom channel |
| `/duelbook persisttest` | Write a marker to test `/reload` and a full relog |
| `/duelbook hear <line>` | Run one system-chat line through capture |
| `/duelbook testduel` | Save a fake 60/60 knockout, marked TEST |
| `/duelbook testduel fled` | Save a fake fled result, marked TEST |
| `/duelbook testduel 25` | Save a fake duel in the 20-29 bracket, marked TEST |
| `/duelbook testduel under60` | Offer a fake duel that must be ignored |
| `/duelbook cleartest` | Delete only the TEST duels |
| `/duelbook rebuildratings` | Rebuild public ratings from saved real duels |
| `/duelbook resetratings confirm` | Clear the active public ratings only |
| `/duelbook resettest confirm` | Wipe test-season duels, ratings, and matches |

`/duelbook bugs clear` asks for `confirm` before it deletes anything.

You can also bind **Toggle DuelBook window** in the game key-binding screen, under DuelBook. The cog on the main window opens Options.

## How it works

Load order is set in `DuelBook/DuelBook.toc`. `Bindings.xml` is loaded by the client automatically.

| File | Role |
| --- | --- |
| `Core.lua` | Starts the addon, SavedVariables, schema migration, slash commands, and the event log |
| `Bugs.lua` | Captures DuelBook errors and player reports, and builds the Markdown export |
| `Levels.lua` | Learns levels from visible units, cache, and a quiet `/who` queue |
| `Rating.lua` | Public Elo math, rebuild, and the per-bracket public ladders |
| `Store.lua` | Storage caps, rating base, and save-safety helpers |
| `Capture.lua` | Parses duel result lines and applies the same-bracket gate |
| `Comm.lua` | Peer-to-peer sharing of levels, duels, and version checks |
| `Rated.lua` | Ranked Weekly helpers. The Ranked tab stays locked |
| `Match.lua` | Ranked pairing helpers. Open-queue matchmaking is currently off |
| `UI.lua` | Main window, ornate faction frame, bracket filters, Notifications tab, and live refresh |
| `Toast.lua` | Win and loss toasts, banner sounds, and sound fallback |
| `Minimap.lua` | Round minimap button, drag, tooltip, and unread badge |
| `Options.lua` | Options window, report dialog, copy box, and sound pickers |
| `SelfTest.lua` | `/duelbook selftest` in-game checks |
| `CommTest.lua` | `/duelbook commtest` transport check |
| `Bindings.xml` | Key binding that toggles the window |
| `Media/*.tga` | Ornate Horde and Alliance frame pieces, crowns, laurels, lock, and chevron |
| `Media/*.ogg` | Victory and Defeat clips, including the recorded Announcer voice lines |

Data flow:

1. **Capture** reads a nearby duel result from system chat.
2. **Levels** confirms both players' levels, waiting up to 5 minutes if a level is still unknown.
3. **Rating** updates that bracket's public Elo when both players share a bracket.
4. **Rated / Match** keep Ranked Weekly locked until Season 1.
5. **Comm** shares reports with other DuelBook users and checks peer versions.
6. **Store** caps saved duels and stamps a clean logout.
7. **Bugs** records DuelBook errors and player reports.
8. **UI / Toast / Minimap / Options** redraw the ladder, result toasts, minimap button, and settings.

Saved data lives in `DuelBookDB`. `schemaVersion` is currently **9**. On load, missing keys are filled in and older ratings are copied forward. Existing rows are kept. Captured issues live in `DuelBookDB.bugs`. Notices live in `DuelBookDB.notifications`.

While `TEST_SEASON` is true in `Core.lua`, real captured public duels update the test-season ladder for their bracket only. Fake testduel rows change no ratings.

## Design principles

- No trade or gold handling. No wagering. Ratings are never tied to gold.
- No donation prompts in game.
- Written for Lua 5.1. Newer or optional game APIs are guarded.
- Checked with luacheck and the offline Lua 5.1 tests in `tools/`. From the repo root: `luacheck DuelBook tools`, `lua5.1 tools/test_step11.lua`, and `lua5.1 tools/test_setfont.lua`.

## Reporting bugs

In game:

1. Open Options, then Bugs, then **Report a bug**, or type `/duelbook bug`.
2. Use **Copy bug report**.
3. Paste that text into a [bug report](https://github.com/McwigglesGIT/Duelbook/issues/new?template=bug_report.yml).

A red dot on the cog means this session captured an issue. `/duelbook bugs` lists them.

After a logout or `/reload` that wrote SavedVariables, you can also extract the same report from disk:

```
python3 tools/extract_bugs.py "WTF/Account/<ACCOUNT>/SavedVariables/DuelBook.lua"
```

A sample file is in `tools/sample_DuelBook.lua`.

Include the DuelBook version, Forever client build, steps to reproduce, and screenshots when the window is involved.

Feature ideas can go in a [feature request](https://github.com/McwigglesGIT/Duelbook/issues/new?template=feature_request.yml).

## Roadmap

- **Public:** available now. All-time ladders split by level bracket.
- **Ranked Weekly:** coming soon. Moderator-run level-60 system, locked until Season 1.
- **Leagues:** coming soon. Private, user-created brackets that never change ratings.
- Full release: turn the test season off. Test-season ratings reset; the release ladder starts empty.

Developer notes for each build step are in [`docs/dev-notes/`](docs/dev-notes/), including the 0.7.7 notes in `STEP13.md` and the release checklist. Earlier mocks stay in [`docs/images/`](docs/images/).

## Status

**Alpha. Test season is on.** Expect bugs. Ratings shown now will reset at release.

Not every Forever build has been tested yet.

## License

All rights reserved.

No open-source license file is published with this repository. You may read the source. Copying, redistribution, or reuse needs the author's permission.
