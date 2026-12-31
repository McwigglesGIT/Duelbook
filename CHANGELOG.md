# Changelog

## Project overview

**DuelBook** is a duel tracker for World of Warcraft: Forever (client 1.60.1, interface 16001). It records nearby duels from the game's own system messages, rates players with Elo, and shows a seasonal public ladder for each level bracket aligned with WoW: Forever's PvP seasons, plus custom single-elimination Leagues. Ranked Weekly is planned and ships locked ("coming soon").

- Repository: https://github.com/McwigglesGIT/Duelbook
- Author: Moose Yusuf
- Started: 2026-12-29
- Built in Lua 5.1 for the Forever client, one tested step at a time.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Until the official release, DuelBook runs a test season (`ns.TEST_SEASON = true`): real captured duels update test-season ratings, and fake `/duelbook testduel` rows never change any rating.

## [0.9.2] - 2026-12-31

### Added

- **League match history.** Each league has a Match history view for the creator and for synced members. Members see it read-only. It lists every decided match with the round, both players, the winner, how it ended (knockout or fled), the server date and time, class-colored names when the class is known, who reported it (own capture or a member's report), and whether the creator later reset it. Reset matches stay in the list marked Reset. The list can be filtered by round.
- **Match details.** Clicking a match in the bracket opens a small panel with the same details.
- **History sync.** History is sent in separate LH chunks, so older clients that only understand the bracket snapshot still receive the bracket. Chunks stay within the share size limit and are validated.
- **History in CSV.** The CSV export adds a history section with the existing columns plus how_ended, winner_class, loser_class, reported_by, and status.

- **Horde crest emblem.** The empty Horde shield at the top of the window now shows an original gold-and-bronze Horde emblem from the new Media/Horde-Emblem.tga file. Alliance keeps the lion painted into its banner.

### Changed

- **Cleaner brackets.** Round columns use names that depend on bracket size (Round 1, Quarterfinals, Semifinals, Final). Connector lines join matches to the next round. The winner is shown in the faction accent with a check, the loser is dimmed, byes are subtle, and pending matches are marked Pending. Each league shows a status line such as "Round 2 of 3, 2 matches left" or "Champion: X".
- **Paging.** The league list, the create roster, the setup roster, and the bracket can be paged, including a 32-player bracket. Bracket paging moves by four matches so connector pairs stay aligned.

- **Options panel.** Options now uses the same panel tone and gold header as the main window, with a thin gold divider, bordered buttons, an active tab, styled checkboxes, and slider tracks and thumbs in the faction accent. It docks flush against the main window and matches its height.
- **Smoother controls.** Rows have a subtle alternating tint, softer top-3 colors, and a faction-colored hover. Buttons have hover and pressed states. The Past Seasons button and the bracket dropdown share the bordered button style.
- **Fades.** The main window, the Options panel, and tab content fade in over about 0.15 seconds. The close button and the Options Back button fade out before hiding. Escape still closes immediately.

### Fixed

- **League list paging.** The league list showed only the first 7 leagues and had no way to reach the rest. It can now be paged.
- **Large rosters.** Create and setup showed only the first 7 or 8 players. They can now be paged up to 32.
- **Bracket paging.** Up and Down moved one match at a time, which could split a connector pair, and the next round used the same offset, so later pages could show the wrong next-round matches. Paging now moves by four and the next round follows the matching pair.
- **Match detail panel.** On clients whose test frames lack SetFrameLevel, opening Leagues could error. The panel now sets its level only when that call exists.

- **Empty Horde shield.** The Horde banner art has no emblem inside the shield. Earlier versions tried to overlay a built-in game texture, but that overlay did not appear in game, so the shield stayed empty. The addon now draws its own emblem texture on top of the shield.

## [0.9.1] - 2026-12-30

### Fixed

- **Overlapping Public Ladder controls.** The Past Seasons button, which also returns from the Past Seasons view, moved from the title row to the right end of the subtitle row. The level-bracket dropdown now has the title row to itself, and the subtitle is shortened before it can reach the button.
- **Other overlapping text and controls.** Long league and player names are now kept on one line so they do not run into nearby buttons or status labels in Leagues and the CSV export dialog. Recent no longer repeats its title over the column headers. The Notifications Clear button moved to the right end of the title row, away from the notification list, and notification rows no longer run under the update notice. On Leagues, the update notice appears at the right end of the title row. The Past Seasons cards now fit inside the window when three past seasons are shown.

## [0.9.0] - 2026-12-30

### Added

- **Leagues (custom single-elimination brackets).** The Leagues tab is now unlocked (`FEATURE_LEAGUES = true`). Players can create private, custom-named March-Madness-style brackets for 2 to 32 players, add players by `Name-Realm` or with one-click **Add Target** and **Add Party/Raid**, shuffle seeds, and start the bracket with automatic byes for non-power-of-two sizes.
- **Automatic bracket advancement & Undo.** Winners advance automatically from captured in-game duel results (both knockouts and retreats, parsed via Blizzard global strings) with no manual winner picking. League pairings ignore level-bracket restrictions and daily pair caps, and never affect Public or Ranked ratings. Creators have a two-click **Reset** undo on decided non-bye matches in case a duel was captured by mistake.
- **Peer-to-peer League sync.** The creator's client is the source of truth and broadcasts chunked, versioned, validated snapshots (`LS`) over DuelBook's existing share transport. Members see a read-only bracket with a "last synced" timestamp (kept when the creator is offline) and automatically report captured league duels (`LR`) back to the creator. Malformed, oversized, stale, and spoofed (non-creator) messages are rejected.
- **CSV export for Excel & Google Sheets.** Every league has an **Export CSV** button (and `/duelbook league export <name>`) that opens a copyable edit box with RFC 4180-escaped summary metadata and match rows ready to paste into a spreadsheet.
- **Forever PvP Seasons & Past Seasons archive.** The Public Ladder now aligns with WoW: Forever's PvP seasons (`Season 1`). When a new season starts (via addon update, a validated +1 peer advertisement, or a safe client PvP season API check), the top 3 of every level bracket are archived into `DuelBookDB.seasons` and shown in a new **Past Seasons** view with gold, silver, and bronze crown/laurel art. Active ratings soft-reset toward 1500 (`1500 + (old - 1500) * 0.5`), season wins and losses reset to 0, and lifetime totals plus game counts are preserved so established players never become provisional again.
- **Provisional-opponent Elo scaling.** When an established player (20+ counted games in a bracket) duels a provisional opponent (under 20 games), the established player's rating change is scaled by `clamp(opponentGames / 20, 0.25, 1)` while the provisional player keeps full unscaled K=40. Duels against players without the addon continue to count normally.
- **Class-vs-class duel stats.** Captured duels now store non-localized class file tokens (`winnerClass`, `loserClass`), levels, a stable unique `id`, and server timestamp in `DuelBookDB.duels`, guarded with `issecretvalue` and `pcall`. Outgoing shared duel payloads include optional class tokens in a backward-compatible way, controlled by a new **Share class stats with other DuelBook users** checkbox in Options (on by default).
- **Schema 10 migration & tests.** Safe migration from schema 9 to 10 preserves all existing duels, ratings, and settings. Added `tools/test_leagues.lua` (77 offline checks) and expanded `/duelbook selftest`.

### Changed

- Public ladders now follow WoW: Forever PvP seasons with soft resets and archived top-3 standings, replacing the old "never resets" rule.
- Ranked Weekly remains locked (`FEATURE_RANKED = false`) until opened.

## [0.7.8] - 2026-12-30

### Fixed

- **Minimap button jumping out of button bars.** Clicking the DuelBook button inside a minimap button bar such as EllesmereUI moved it back onto the minimap. The click opens the main window, and opening the window re-applied the window settings, which re-anchored the button to its saved angle around the minimap. Refreshing or showing the button no longer moves it. Only a real drag moves it around the minimap, and only while the button still belongs to the minimap. While another addon has moved the button off the minimap, DuelBook leaves its position alone, including on the explicit `/duelbook minimap reset`. Left-click still opens the window and right-click still opens Options.
- **Errors on hidden ("secret") values.** DuelBook's own bug log recorded `attempt to perform string conversion on a secret string value (execution tainted by 'Duelbook')` from its core event handler. Forever can hide some event values from addons, and comparing or searching such a value throws. The core event handler, the share-message handler, the share channel chat filter, the quiet `/who` chat filter, and the bug capture code now check for hidden values with `issecretvalue` and skip them instead of reading them.

### Added

- `/duelbook selftest` checks that refreshing the minimap button does not move it, and that DuelBook creates no unexpected global variables.

### Notes

- The saved bug log shows the blocked-action notice (`ADDON_ACTION_FORBIDDEN: Invite()`) came from Blizzard's own `/ginvite` slash handler and was attributed to DuelBook. A review of 0.7.7 found no leaked globals, no replaced Blizzard functions other than the chained error handler used for bug capture, and no guild-invite code in DuelBook. The secret-value guards above remove the one taint-related error DuelBook recorded, and the Escape-key list (`UISpecialFrames`) is no longer rewritten where nothing changed. If the notice appears again, the in-game bug list will show whether DuelBook is still named.

## [0.7.7] - 2026-12-29

### Fixed

- Window layout on both factions. The recent-duel line has its own row above the tab bar, so the Ladder, Ranked, and Leagues tabs stay readable.
- Tabs fit inside the frame. The Notifications count stays inside the frame at the top-right of that tab.
- Options and Close sit inside the top-right of the content area.

### Changed

- The active tab is a filled faction-coloured button with a gold edge. Ranked and Leagues show a padlock to the right of the label.
- Removed the old top border line, header rule, and zone band. The title is a large gold "DuelBook" under the crest, with the zone as a small subtitle.
- The Horde crest is scaled to fill the shield. Alliance uses the same header and tab layout.

## [0.7.6] - 2026-12-29

### Added

- Ornate Alliance and Horde window frames, sliced from concept art into banner, side edges, bottom bar, and bottom corners.
- Gold, silver, and bronze laurels and crowns for the top three ladder rows.
- A padlock texture and chevron texture for locked tabs and the bracket menu.

### Changed

- The main window uses the ornate faction frames. The floating shoulder pauldrons are gone.
- The title uses a gold serif font (`MORPHEUS`) when the client has it.
- Ranked and Leagues stay locked, with the tooltip "Season 1 coming soon".
- Toasts and Options use the same faction panel colours and frame edges.
- The owner's recorded announcer voice lines replaced the placeholder clips.

## [0.7.5] - 2026-12-29

### Added

- **Self-test suite.** `/duelbook selftest` checks saved data, the window, tabs, brackets, options, minimap button, notifications, Elo math, duel parsing, sharing, toasts, and sounds. Each check runs in `pcall`, and failures go to the event log and bug list. The test parses duels on a scratch copy and restores the window afterwards.
- **Duel result toast.** A duel that involves you shows a banner near the top of the screen with the result and your rating change, even when the main window is closed. It can be dragged, paused by hovering, and turned off in Options.
- **Sound choices.** Victory and Defeat sound pickers with Preview. If a file will not play, DuelBook falls back to a Classic clip, then a built-in sound, then silence.
- **Save safety.** `PLAYER_LOGOUT` stamps a clean save. If the previous session did not, the next login posts a notice. The last rating snapshots are kept so `/duelbook rebuildratings` can recover.
- `Store.lua` caps saved duels at 3000. Older rows fold into a per-bracket rating base, so ratings, game counts, and the pair cap stay correct.
- `Count only witnessed duels` option, off during the test season and on at the official release.
- Offline test stub that rejects what the Forever client rejects, such as `SetFont` without a flags string.

### Changed

- Incoming share messages are limited to 30 per sender per minute, and names, levels, and timestamps are checked before a row is saved.
- Tighter ladder layout: bracket text on the title row, text tabs, and a lock glyph on Ranked and Leagues.

## [0.7.4] - 2026-12-29

### Added

- `/duelbook minimap reset` puts the minimap button back at its default angle of 225.

### Fixed

- The minimap button kept following the cursor when the client missed `OnDragStop`, for example when a click opened the main window. Dragging now stops as soon as the left mouse button is released, and small wobbles during a click are ignored.

## [0.7.3] - 2026-12-29

### Fixed

- Every `SetFont` call now passes the flags string this client requires. In 0.7.2 the window failed to build with `bad argument #3 to 'SetFont'`, so `/duelbook show` did nothing.

## [0.7.2] - 2026-12-29

### Added

- **Level brackets** for the public ladder: 10-19, 20-29, 30-39, 40-49, 50-59, and 60. A duel counts only when both players are in the same bracket, and levels below 10 never count. Each bracket has its own all-time ladder.
- A bracket dropdown. Ladder and Recent open on the player's own bracket, and a level-up into a new bracket posts a notification.
- **Faction themes.** Auto follows the player's faction. Horde uses blood-red accents and Horde pauldrons, Alliance uses royal blue with Alliance pauldrons, and Neutral uses gold and bronze.
- Locked Ranked and Leagues tabs behind `FEATURE_RANKED` and `FEATURE_LEAGUES`.

### Changed

- **Elo tuning.** Public and rated ratings start at 1500. The K-factor is 40 for a player's first 19 counted games (provisional, shown with a muted "?"), then 24, or 16 once the rating is 2200 or higher.
- Only the first 3 counted public duels per pair per server day change ratings. Later duels are saved with the reason "daily pair cap".
- Schema 9 rebuilds test-season ratings from duel history onto the 1500 scale. Older saved duels migrate as bracket 60.
- Share payloads include the bracket. Older payloads without one count only when both levels are 60.

## [0.7.1] - 2026-12-29

### Added

- A round minimap button in its own `Minimap.lua`, with no external library. Left-click opens the window, right-click opens Options, dragging moves it around the minimap, and unread notifications show as a badge.
- A **Notifications** tab. Addon notices are stored there instead of filling the chat window. Chat still answers slash commands.
- A version check on shared hello and duel messages. A newer peer version notifies once per session and offers the project link.

### Changed

- Flatter window: chamfered outer corners, fewer nested borders, flat rows, and underlined tabs.
- The open rated queue is closed. The Rated tab shows a championship card and the rated ladder, and rated sign-up commands say it is handled by moderators.

## [0.7.0] - 2026-12-29

### Added

- **Options window** with window scale, opacity, position lock, minimap button, decorations, faction theme, alerts, sharing, and bug tools.
- **Bug tracking** in `Bugs.lua`. Errors from DuelBook's own handlers, the chained global error handler (only when the message or stack mentions DuelBook), and blocked-action events are saved with version, client build, stack, and recent log lines. Identical errors increase a count.
- Player bug reports and a copy box with a Markdown report. `tools/extract_bugs.py` reads the same records from a SavedVariables file, and a GitHub bug-report form was added.
- Shoulder armour art on the top corners of the window, with a toggle.

## [0.6.1] - 2026-12-29

### Changed

- Window redesign built from shared helpers for panels, borders, headers, column headers, rows, tabs, and scroll gutters.
- Ladder columns line up across the full width, with right-aligned numbers.
- Custom scroll gutters sit outside the rows, so scroll buttons no longer cover them.
- Rank emblems from rating bands, with gold, silver, and bronze rings for the top three.
- Recent Duels shows a status badge, winner, loser, time, and rating change.

### Fixed

- Removed the large empty area at the bottom of the window, the "[test]" tag glued to winner names, and the extra icons that looked like a second close button.

## [0.6.0] - 2026-12-29

### Added

- **Automatic matchmaking** for rated sign-ups (`Match.lua`). Every client builds the same pairs from the shared sign-up list: a snapshot 15 seconds before each 5-minute round, sorted by rating, pairing closest neighbours within a rating gap that widens the longer a player waits.
- Match acknowledgements, a 15-minute no-result timeout, and a cancel option.
- A key binding to toggle the DuelBook window (`Bindings.xml`).

### Changed

- Rated tab polish: status strip, one large primary action button, card-style rows, and a "My match" panel.
- The Report result button re-sends the locally captured result. It never lets a player pick a winner by hand.
- Schema 5.

## [0.5.0] - 2026-12-29

### Added

- **Rated tab** with daily sign-up, withdrawal, and a shared sign-up list.
- Manual challenges with an Accept or Decline pop-up.
- **Rated Elo**, stored separately from public Elo. A rated result counts only when both duelists are signed up, both are level 60, and both duelists' own clients report the same winner within 10 minutes. Disputed or unconfirmed results do not change ratings.
- A capped **event log** (last 200 entries) with `/duelbook log`. Handlers run inside `pcall`.

### Changed

- Plain version number 0.5.0 in `Core.lua` and the `.toc`.
- Schema 4.

### Fixed

- The step 5b window fix became the only paint path: panels and borders are drawn with solid `CreateTexture` fills, and `SetBackdrop` is not called on plain frames.

## [Step 5b] - 2026-12-29

### Fixed

- The main window was transparent. Forever's modern UI engine removed `SetBackdrop` from plain frames, and the old colour fallback did not paint. The window now draws an opaque fill and border with textures.

## [Step 5] - 2026-12-29

### Added

- **Peer-to-peer sharing** (`Comm.lua`). DuelBook announces the player's name, level, and class, and broadcasts recorded duels. The transport is chosen at runtime: addon messages when available, otherwise a hidden custom channel, otherwise sharing stays off.
- Duel ids built from winner, loser, outcome, and server time rounded to a 60-second window, so two clients that saw the same fight produce the same id. Reports from both duelists mark a duel confirmed; one report marks it unconfirmed.
- Out-of-order reports rebuild ratings from oldest to newest, so clients converge on the same ladder.
- **Validation and limits:** at most 4 outgoing messages every 10 seconds, per-sender limits, and checks on message format, version, name length, level range, and duel time.
- `/duelbook share on` and `/duelbook share off`.

### Changed

- Window polish: title banner, close button, real tab buttons, striped rows, class-coloured names, gold, silver, and bronze rank marks, and `/duelbook scale`.

## [Step 4] - 2026-12-29

### Added

- **Automatic level detection** (`Levels.lua`). Levels are read from the player, target, mouseover, group members, and caches, with a quiet, rate-limited `/who` lookup as a fallback.
- Pending duels: if a level is unknown when the duel ends, the duel waits up to 5 minutes. Ignored duels store a reason.
- Public Ladder tab (top 50, scrollable) and Recent Duels with rating changes.
- A draggable minimap button that opens and closes the window.
- `/duelbook commtest` checks whether the client can send addon messages.

### Changed

- Ratings moved to `publicElo.alpha` and `publicElo.release`, with `ratedElo` reserved. Schema 2 copies step 3 tables forward without deleting them.

## [Step 3] - 2026-12-29

### Added

- **Elo ratings** (`Rating.lua`), starting at 1000 with K-factor 32.
- The main window (`UI.lua`) with a leaderboard.
- The test season flag. Real captured duels update test-season ratings, and fake `testduel` rows never change ratings.
- `/duelbook show`, `/duelbook ratings`, `/duelbook rebuildratings`, and reset commands.

## [Step 2] - 2026-12-29

### Added

- **Duel capture** (`Capture.lua`). DuelBook listens for system chat lines and matches them against patterns built from the client's own global strings, `DUEL_WINNER_KNOCKOUT` and `DUEL_WINNER_RETREAT`, so it works in any client language instead of relying on hardcoded English.
- Only duels where both players are level 60 are counted.
- **SavedVariables** storage in `DuelBookDB`, with a schema version and a persistence marker to confirm data survives `/reload` and a full relog.
- `/duelbook` slash commands, including `testduel`, `list`, `debug`, and `persisttest`.
- Hidden ("secret") values from the client are treated as unknown.
