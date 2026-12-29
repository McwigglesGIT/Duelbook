# Changelog

All notable changes to DuelBook are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

DuelBook is in an alpha test season. Ratings shown now reset at the full release.

## [0.7.7] - 2026-12-29

### Fixed

- The recent-duel line sits on its own row above the tab bar, so Ladder, Ranked, and Leagues stay readable.
- Tabs fit inside the frame. The active tab is a filled faction button with a gold edge. Ranked and Leagues show the padlock to the right of the label.
- The Notifications count stays inside the frame, at the top-right of that tab.
- The old top border line, header rule, and zone band are gone. The title is large gold `DuelBook` under the crest, with the zone as a small subtitle.
- Options and Close sit inside the top-right of the content area. The Horde crest is scaled to fill the shield. Alliance uses the same header and tab layout.

## [0.7.6] - 2026-12-29

### Changed

- The main window uses the ornate Alliance and Horde frames. The old floating pauldrons are gone.
- The title is a gold serif `DuelBook` under the crest. The bracket menu uses a chevron texture.
- Top three ladder rows use gold, silver, and bronze tint, a laurel, and a crown.
- Ranked and Leagues stay locked, with a padlock and the tooltip `Season 1 coming soon`.
- Toasts and Options use the same faction panel colours and frame edges.
- Schema stays 9. Test season stays on. The recorded Announcer voice lines stay in place.

## [0.7.5] - 2026-12-29

### Added

- `/duelbook selftest` checks saved data, the window, tabs, brackets, options, minimap, notifications, Elo, duel parse, sharing, toast, and sounds. It does not change real duels or ratings.
- Win and loss toasts with the DuelBook wordmark, the result, and the rating change. Options can hide the banner or its sound.
- Victory and Defeat sound pickers. Both default to `DuelBook Announcer`. Until recorded lines are added, those files play the synthesized Classic clips.
- Announcer sounds now use the author's recorded voice lines.
- `Count only witnessed duels` option. It is off during the test season and turns on at the official release.
- Save-safety notice if the previous session did not log out cleanly.

### Changed

- Share messages are limited per sender, and incoming fields are checked before a row is saved.
- Saved duels are capped at 3000. Older rows fold into the rating base so ratings stay the same.
- Ladder window polish: bracket text on the title row, bare rank marks, text tabs, and a lock glyph on Ranked and Leagues.
- Offline tests use a stricter client stub. Schema stays 9. Test season stays on.

## [0.7.4] - 2026-12-29

### Fixed

- The minimap button drag stops when the left mouse button is released, including when a click misses `OnDragStop`.

### Added

- `/duelbook minimap reset` puts the minimap button back at angle 225.

## [0.7.3] - 2026-12-29

### Fixed

- Every `SetFont` call now passes the flags string this client requires. 0.7.2 threw `UI.lua:2872: bad argument #3 to 'SetFont'` while building the window, so `/duelbook show` did nothing.

## [0.7.2] - 2026-12-29

### Added

- Public level brackets: 10-19, 20-29, 30-39, 40-49, 50-59, and 60. Both players must be in the same bracket. Levels below 10 never count.
- Each bracket has its own all-time public ladder. Ladder and Recent open on the player's own bracket.
- Horde and Alliance faction themes with matching pauldron art. Neutral uses gold/bronze and no pauldrons.
- Ranked and Leagues tabs, visible but greyed with a Soon tag.

### Changed

- Public and rated Elo start at 1500. K is 40 for the first 19 counted games, then 24, or 16 from 2200. Provisional ratings show a muted `?`.
- Only the first 3 counted public duels per pair per server day change ratings.
- `/duelbook list` uses the player's own bracket. `/duelbook testduel 25` saves a TEST row in 20-29.
- `/duelbook rated`, `signup`, `withdraw`, `resettime`, and `match` reply that Ranked Weekly is coming soon.
- Schema version 9 rebuilds test-season ratings onto the 1500 scale. Test season stays on.

## [0.7.1] - 2026-12-29

### Added

- Notifications tab for addon notices. Chat stays for slash-command answers. Unread notices show a badge on the tab, minimap button, and cog.
- Round minimap button in `Minimap.lua`. Left-click toggles the window, right-click opens Options, and `/duelbook minimap` shows or hides it.
- Version check on share hello and duel messages. A newer peer version notifies once per session and offers the project link.
- `/duelbook notifications` to open the Notifications tab.

### Changed

- Flattened the main window: chamfered outer corners, fewer nested borders, flat rows, and underlined tabs.
- Closed the open rated queue. The Rated tab shows the rated ladder and a moderator-run championship card. Sign-up, withdraw, challenge, and matchmaking stay off.
- Schema version 7. Saved data from earlier versions is kept. Test season stays on.

## [0.7.0] - 2026-12-29

### Added

- Options window (`/duelbook options` or `/duelbook config`) with Window, Alerts, Share, Bugs, and About sections.
- In-game bug capture for DuelBook errors, blocked actions, and player reports. A red dot on the options cog marks issues captured this session.
- Copy-to-issue export from Options > Copy bug report, `/duelbook bug [text]`, and `tools/extract_bugs.py` for SavedVariables files.
- Faction theming (Auto / Horde / Alliance / Neutral) and original pauldron art on the main window.
- `/duelbook bugs`, `/duelbook bugs clear confirm`, and `/duelbook debug throw`.

### Changed

- Match found can play a sound and flash the client icon, both controlled from Options.
- Schema version 6. Saved data from earlier versions is kept. Test season stays on.

## [0.6.1] - 2026-12-29

### Changed

- Redesigned the main window: charcoal panels, amber accent, aligned ladder columns, rank insignia, and custom scroll gutters that no longer cover rows.
- Split Recent Duels onto its own bottom tab. Public Ladder now shows a Latest card and an Open Rated button.
- Rated tab uses the same card layout, gold primary action, status strip, and My match card.
- Window refreshes live counts, countdown, ladder, recent duels, and match status while it is open.

### Notes

- Addon behaviour outside the window layout is unchanged from 0.6.0.
- Schema version stays 5. Test season stays on.

## [0.6.0] - 2026-12-29

### Added

- Automatic rated matchmaking: every client pairs the same sign-up snapshot by rating, with a widening rating gap for players who wait.
- Match acks, a 15-minute no-result timeout, and a No duel happened cancel.
- Key binding `Toggle DuelBook window` (`Bindings.xml`).
- `/duelbook match` to print the current rated match.

### Changed

- Rated tab polish: status strip, one large primary button, player cards, and a My match panel.
- Schema version 5. Saved data from earlier versions is kept.

## [0.5.0] - 2026-12-29

### Added

- Rated tab with daily sign-up, withdraw, and a shared sign-up list.
- Manual challenges with Accept / Decline. Challenges expire after 2 minutes.
- Separate rated Elo. A rated result counts only when both duelists report the same winner within 10 minutes.
- Anti-boost cap: the same pair can earn rated credit at most 3 times between daily resets.
- Persistent event log (`/duelbook log`).
- `/duelbook rated`, `/duelbook signup`, `/duelbook withdraw`, and `/duelbook resettime HH:MM`.

### Fixed

- Main window background is a solid fill on Forever's modern UI (step 5b).

## [0.4.0] - 2026-12-29

### Added

- Automatic level lookup from visible units, saved cache, and a quiet `/who` queue.
- Pending duels wait up to 5 minutes for a missing level.
- Public Ladder window, minimap button, and `/duelbook commtest`.
- Public Elo tables split into test-season and release seasons.

### Changed

- Schema version 2. Step 3 ratings are copied forward; old tables are kept.

## [0.3.0] - 2026-12-29

### Added

- Elo ratings (start 1000, K-factor 32) for counted level-60 duels.
- Main window with Leaderboard and Recent Duels.
- Test season flag. Fake `/duelbook testduel` rows do not change ratings.
- `/duelbook show`, `/duelbook ratings`, `/duelbook rebuildratings`, `/duelbook resetratings confirm`, and `/duelbook resettest confirm`.

## [0.2.0] - 2026-12-29

### Added

- Duel capture from the client's own global strings (`DUEL_WINNER_KNOCKOUT` and `DUEL_WINNER_RETREAT`).
- Level-60 gate: both players must be confirmed level 60 or the duel is ignored.
- Saved duel history in `DuelBookDB`.
- Persistence test (`/duelbook persisttest`) and capture debug commands.

## [0.1.0] - 2026-12-29

### Added

- Addon skeleton, SavedVariables, and `/duelbook`.
