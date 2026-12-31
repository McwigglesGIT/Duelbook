# DuelBook

Level-bracket duel tracker, seasonal Elo ladder, and custom Leagues for World of Warcraft: Forever (client 1.60.1, interface 16001).

Version: `0.9.2`. Public ladders are split by level bracket, aligned with WoW: Forever's PvP seasons, and start at 1500. **Leagues** is now open. Ranked Weekly stays locked ("coming soon"). Test season (`ns.TEST_SEASON = true`) is still on until official release.

## Features

- **Public Ladder by Level Bracket (10-19, 20-29, 30-39, 40-49, 50-59, 60):** Automatic duel capture from the client's own global strings, Elo ratings starting at 1500 (K=40 provisional, K=24 settled, K=16 at 2200+), provisional-opponent scaling so established players don't inflate against brand-new duelists, and a 3-per-day cap per pair.
- **WoW: Forever PvP Seasons:** Public ladders follow Forever's PvP seasons (starting at Season 1). When a new season begins, each bracket's top 3 are archived in the **Past Seasons** view and ratings soft-reset halfway toward 1500 while keeping lifetime game counts and duel history.
- **Leagues (Custom Brackets):** Create private single-elimination brackets for 2 to 32 players with automatic byes, one-click target/party roster additions, shuffle, automatic advancement from captured duels (no manual winner picking, no effect on ratings), creator-only match undo, peer-to-peer snapshot syncing, and one-click **CSV export** for Excel or Google Sheets. In 0.9.2 the bracket shows named round columns, connector lines, the winner in the faction color with a check, dimmed losers, byes, and pending matches, plus a status line such as "Round 2 of 3, 2 matches left" or "Champion: X". **Match history** lists every decided duel, including matches the creator later reset, and is shared with synced members as read-only. Click a match to see its details. The CSV export includes that history.
- **Ornate Faction UI & Notifications:** Alliance and Horde themes, duel result banners with optional audio, and a dedicated Notifications tab.

## Commands

- `/duelbook` or `/duelbook help` — show all commands
- `/duelbook show` — open or close the DuelBook window
- `/duelbook leagues` — open the Leagues tab
- `/duelbook league export <name>` — open the CSV export box for a league
- `/duelbook list [bracket]` — print recent duels in chat
- `/duelbook ratings` — print the current bracket's leaderboard in chat
- `/duelbook notifications` — open the Notifications tab
- `/duelbook options` — open Options
- `/duelbook share on|off` — toggle peer-to-peer sharing
- `/duelbook selftest` — run the built-in self-check

## Privacy

- DuelBook reads only in-game duel system messages and visible unit info (class and level, guarded against hidden/secret values). It never registers `COMBAT_LOG` events, never touches gold or trade windows, and never shares personal information.
- When sharing is on, DuelBook shares only the duel result, level, and (when **Share class stats with other DuelBook users** is enabled in Options, on by default) each duelist's non-localized class token. Turning that option off omits class fields from outgoing shares.

## Install

Copy the `DuelBook` folder into:

```
World of Warcraft/_forever_/Interface/AddOns/
```

You should end up with:

```
World of Warcraft/_forever_/Interface/AddOns/DuelBook/DuelBook.toc
World of Warcraft/_forever_/Interface/AddOns/DuelBook/Media/Horde-Pauldron-Left.tga
```

Restart the client after the first install, and whenever a new file is added. New or changed sound files also need a full client restart. Later Lua edits need `/reload`.

## Notes

- Changelog: [CHANGELOG.md](CHANGELOG.md) (full history) and [docs/CHANGELOG.md](docs/CHANGELOG.md)
- Release checklist: [docs/RELEASE-CHECKLIST.md](docs/RELEASE-CHECKLIST.md)
- Leagues bracket mocks: [docs/ui-0.9.0-leagues-bracket-alliance.png](docs/ui-0.9.0-leagues-bracket-alliance.png), [docs/ui-0.9.0-leagues-bracket-horde.png](docs/ui-0.9.0-leagues-bracket-horde.png)
- Leagues create mocks: [docs/ui-0.9.0-leagues-create-alliance.png](docs/ui-0.9.0-leagues-create-alliance.png), [docs/ui-0.9.0-leagues-create-horde.png](docs/ui-0.9.0-leagues-create-horde.png)
- Horde ladder mock: [docs/ui-0.7.7-horde.png](docs/ui-0.7.7-horde.png)
- Alliance ladder mock: [docs/ui-0.7.7-alliance.png](docs/ui-0.7.7-alliance.png)
- Bug extractor: `python3 tools/extract_bugs.py path/to/DuelBook.lua`
