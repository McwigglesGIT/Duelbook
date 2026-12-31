# DuelBook 0.7.5 — hardening, window polish, and duel toasts

0.7.5 is a test-season release on top of 0.7.4. Ratings still reset at the official release. `ns.TEST_SEASON` stays true.

## Version

- `ns.VERSION = "0.7.5"`
- `ns.ADDON_VERSION = "0.7.5"`
- `## Version: 0.7.5` in the `.toc`
- Schema stays 9. New saved keys are filled from defaults.

## Self test

`/duelbook selftest` runs each check in `pcall`, prints `PASS` or `FAIL`, then a summary. Failures go to the event log and the bug list. The test uses a scratch copy for the global-string parse and restores the window afterwards. It also builds the header controls, shows and hides a test toast, and prints which toast sounds resolved. `DuelBookDB.selftest.lastRun` records the run and the next run prints the previous marker.

The offline stub rejects what this client rejects: `SetFont` needs a flags string, plain frames have no `SetBackdrop`, and a numeric `SetTexture` does not paint. `tools/test_step11.lua` runs the selftest offline.

## Save safety and caps

`PLAYER_LOGOUT` stamps `lastCleanSave`. If the previous session never stamped it, login posts a notification that last-session duels may be missing and shared data can refill them.

`ns.MAX_DUELS = 3000`. Older duels fold into a per-bracket rating base so ratings, K game counts, and the pair cap stay correct. `/duelbook rebuildratings` starts from that base and replays the kept rows. The last 3 rating snapshots are kept so a bad rebuild can recover.

Other caps: level cache 5000 and drop entries unseen for 30 days, seen-share 400, notifications 100, event log 200. Prune runs on login and after a rebuild, never during combat or a duel. `/duelbook debug` prints table counts and an estimated save size.

## Sharing checks

Incoming share messages are limited to 30 per sender per minute. Extra messages log `rate limited`. Names, levels, and timestamps are checked before a row is saved.

Options has `Count only witnessed duels`. It is off during the test season. At the official release it turns on. A duel counts as witnessed when a third addon user, not one of the two duelists, also reported it. Recent shows a small tick on those rows.

## Window

The bracket control sits on the title row as accent text, `Level 60 v`, and the menu opens below the title. The subtitle has its own line. Cog and close are borderless glyphs. Rank insignia are bare, with a medal glow on the top three. Columns are rank, icon, name, W, L, and a right-aligned rating. Provisional `?` is a small muted mark.

Bottom tabs are text only. The active tab has an accent underline that slides when the client can animate it. Ranked and Leagues stay locked.

Locked tabs use a lock glyph only. A `COMING SOON` ribbon would add a second line and bring back the stacked Soon clutter from 0.7.4. The tooltip carries the teaser: Ranked Weekly says `Coming soon. Moderated weekly battles for the top spot.` Leagues says `Private March-Madness style brackets for your guild.` Hover does not highlight a locked tab, and a click does nothing, including no sound. The cursor and tooltip still work.

Polish: a faint lighter wash at the top, a 1px highlight under the header, a soft outer shadow, and a low-alpha faction watermark behind the list. Top-three rows have a medal bar. Your row has an accent bar and stays pinned if it scrolls off. Empty brackets show the emblem and `No duels in this bracket yet. Challenge someone!` The footer latest line uses a small crossed-swords mark and a relative time.

## Duel toast

A duel that involves you shows a toast near the top centre, even if the main window is closed. Drag it to move it. Options has `Reset toast position`, `Show duel result banner`, and `Banner sound`.

Every toast starts with a small letter-spaced `D U E L B O O K` wordmark. FRIZQT has no true small caps, so the letters are spaced instead.

- Counted win: `Victory!` and `You beat <Name>. +18 rating (1538)`. A rank-up line appears when your place improves.
- Counted loss: `Aww, tough one.` and `<Name> took this one. -16 rating (1484)`.
- Test duel: `Test duel recorded. No rating change.`
- Skipped duel: a short neutral line saying why it did not count.

The toast slides in, holds 4 seconds, and fades out. Hover pauses it. Click opens the Ladder. One toast shows at a time. Win, loss, and test toasts may appear in combat. Skip toasts wait until combat ends. The same text is posted to Notifications. The rating change is the Elo change on your own bracket row.

## Sounds

Options has `Victory sound` and `Defeat sound`, each with Preview. Both default to `DuelBook Announcer`.

- `DuelBook Announcer` plays `Media/Announcer-Victory.ogg` or `Media/Announcer-Defeat.ogg`.
- `DuelBook Classic` plays the synthesized `Media/Victory.ogg` or `Media/Defeat.ogg`.
- Built-in choices use known 1.12 sound kits and files.
- `None` plays nothing.

Until the owner records the voice lines, the Announcer files are copies of the Classic clips so playback works. Replace them with mono 44.1 kHz OGG Vorbis under 2.5 seconds. Playback does not assume a clip length.

`PlaySoundFile` returns whether the file will play. If the Announcer file does not start, DuelBook tries Classic, then one built-in sound, then silence. `Banner sound` is the master switch.

New or changed sound files need a full client restart. `/reload` is not enough for the client to pick up a replaced `.ogg`.

## Mock critique

The Horde and Alliance mocks put the bracket on the title row, drop the tile buttons, and use text tabs with a lock glyph. Ranked stays muted, and its tooltip is shown without a tab highlight. The empty mock centres the emblem and the challenge line. The toast mock shows the wordmark above both win and loss copy for each faction. A short list keeps the 420px minimum height, so the footer stays put.

## In-game check

1. `/reload`, then `/duelbook show`. The window should match the 0.7.5 layout for your faction.
2. Hover Ranked. The lock stays muted and the tooltip appears. Clicking does nothing.
3. `/duelbook selftest` should end with 0 failed.
4. Options, Alerts: Victory sound and Defeat sound should say `DuelBook Announcer`. Preview should play.
5. After a real duel, the toast should show the wordmark, the result, and the rating change.
6. `/duelbook debug` prints save counts.
7. Log out and back in. The duel should still be there.
