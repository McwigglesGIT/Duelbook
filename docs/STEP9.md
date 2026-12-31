# DuelBook 0.7.1 — cleaner window, notifications, minimap button, version check

The owner tested 0.7.0 in game and said the window was not clean. The shoulders had been placed on the box, and the Rated tab was crowded with nested borders. This build flattens the window, moves addon notices off chat, and closes the open rated queue.

## Version

- `ns.VERSION = "0.7.1"`
- `ns.ADDON_VERSION = "0.7.1"`
- `## Version: 0.7.1` in the `.toc`
- Schema 7
- `ns.RATED_OPEN_QUEUE = false`

`/duelbook debug` prints `Version: 0.7.1`.

## What changed

### Window

- One outer frame with chamfered corners. Corner pieces are small alpha TGAs in `DuelBook/Media/`.
- Nested section borders are gone. Sections use spacing and thin divider lines.
- Rows are flat. Alternating rows and hover use a light tint. Selected rows are not boxed.
- The header is one gold `DuelBook` title, a muted zone line, and one status line.
- Cog and close sit in the header, clear of the shoulders.
- Pauldrons are smaller and sit on the outer top corners, partly under the frame edge. They do not cover the title, zone, buttons, or lists.
- Options has a `Shoulder armor` toggle. It defaults on.
- Bottom tabs are flat and underlined: Ladder, Rated, Recent, Notifications.
- Public Ladder and Recent never show `Next round`. That text belongs to Rated, and only while the open queue is on.

### Notifications

Addon notices no longer fill the chat window.

- `ns.Notify(text, kind)` stores `{time, kind, text}` in `DuelBookDB.notifications`.
- Kinds are `info`, `warn`, `duel`, and `system`.
- The list keeps the newest 100 rows.
- The Notifications tab shows newest first, with a muted timestamp and a small kind marker.
- Clear empties the list.
- An unread badge sits on the Notifications tab. The minimap button and the cog also show a red dot while notices are unread or a bug was captured.
- Opening the tab clears the unread count.
- Chat still answers slash commands such as help, list, log, and bugs.
- Lua errors still go to the bug list.
- Options has `Also show notifications in chat`. It defaults off.
- The login message is a notification.

A button click that needs a choice, such as Challenge with no name selected, stays disabled and shows muted text beside the control.

### Minimap button

- `DuelBook/Minimap.lua` draws a round button on the minimap. It uses the crossed-swords icon and the standard round minimap border.
- The button sits on a circle around the minimap edge. Square minimap addons still get that circle placement.
- Drag the button to move it. The angle is saved in `DuelBookDB.settings.minimap.angle`. The default angle is 225.
- Left-click toggles the main window. Right-click opens Options.
- The tooltip says `DuelBook` and `Left-click: open  Right-click: options`.
- Unread notifications show as a small count badge on the button.
- Options, `Show minimap button`, defaults on. `/duelbook minimap` toggles it.
- `DuelBookDB.settings.minimap.hide` defaults false.

### Version check

- Hello and duel share messages now include `ns.VERSION`.
- A peer that does not send a version is ignored.
- Versions are compared as numbers: major, then minor, then patch.
- If a peer reports a newer version, DuelBook notifies once per session: `A newer DuelBook (x.y.z) is available.`
- The window footer shows that line. The Notifications tab also shows a copyable box with `https://github.com/McwigglesGIT/Duelbook`.
- Absurd versions are ignored, including a major number more than one above the current major.
- The event log records the newer version and any ignored absurd version.

### Rated

The Rated tab stays in the bottom nav.

While `ns.RATED_OPEN_QUEUE` is false:

- The Rated tab shows the rated ladder and this card: `Rated Championship — run by moderators. Next event: to be announced.`
- Sign-up, withdraw, challenge, matchmaking ticks, and the challenge popup stay off.
- Messages `S W C Y N R M X` are not broadcast. Incoming copies are ignored silently.
- `/duelbook rated` still opens the tab.
- `/duelbook signup`, `withdraw`, `match`, and `resettime` print `Rated sign-up is handled by moderators in championship events (coming soon).`
- Options hides the daily reset and rated status controls.
- Rated code and saved rated data stay in place.

Public ladder, capture, public sharing, bugs, and options keep working. Test season stays on.

## Files

Replaced:

- `DuelBook/Core.lua`
- `DuelBook/UI.lua`
- `DuelBook/Options.lua`
- `DuelBook/Comm.lua`
- `DuelBook/Rated.lua`
- `DuelBook/Match.lua`
- `DuelBook/Capture.lua`
- `DuelBook/Levels.lua`
- `DuelBook/Rating.lua`
- `DuelBook/Bugs.lua`
- `DuelBook/DuelBook.toc`

New code:

- `DuelBook/Minimap.lua`
- `README.md`

New:

- `DuelBook/Media/Corner-Fill.tga`
- `DuelBook/Media/Corner-Edge.tga`
- `DuelBook/Media/Button-Fill.tga`
- `DuelBook/Media/Button-Edge.tga`
- `tools/make_corners.py`
- `tools/test_step9.lua`
- `tools/make_mock_071.py`
- `docs/STEP9.md`
- `docs/ui-0.7.1-mock.png`
- `docs/ui-0.7.1-mock-noshoulders.png`

## Checklist

1. Install this zip and restart the client.
2. `/duelbook show`. The window should have cut corners, one gold `DuelBook` title, and no nested boxes around every section.
3. If shoulder armor is on, the pauldrons should sit on the outer top corners and stay off the text.
4. Options, Window, can turn `Shoulder armor` off.
5. Ladder and Recent status should not mention `Next round`.
6. Open Rated. You should see the championship card and the rated ladder. You should not see Sign up, Withdraw, or Challenge.
7. `/duelbook signup` should print `Rated sign-up is handled by moderators in championship events (coming soon).`
8. Count or skip a duel. The note should appear on Notifications, not in chat.
9. The Notifications tab should show an unread badge until you open it. Clear should empty the list.
10. Options, Alerts, `Also show notifications in chat` should start off.
11. `/duelbook debug` should print `Version: 0.7.1` and `path used: manual textures`.
12. Confirm the test-season line is still there, and that no gold, trade, or donation text appears.
13. The minimap button should be round. Left-click opens the window. Right-click opens Options. Dragging moves it around the minimap.
14. `/duelbook minimap` hides and shows the button. Options, `Show minimap button`, does the same.

## Planned design

Nothing in this section is built in 0.7.1. Suggested order: 0.8.0 Rated Weekly, then 0.9.0 Challenges.

### 0.8.0 Rated Weekly

Rated Weekly is the moderator-run championship that feeds the overall rated ladder.

- Events are public and weekly. The default is two days a week. A moderator can change the days.
- Moderators are a hardcoded `ns.MODERATORS` list of `Name-Realm` values shipped with the addon. Clients accept event messages only from those names.
- A moderator opens sign-up for the event. Players can sign up only while that event is open.
- The moderator sees eligible players. Eligibility uses a minimum number of confirmed public level-60 duels. That minimum is configurable.
- The moderator sets the pairings or bracket.
- Only those pairings count toward `ratedElo`.
- Results come from captured duels: the global duel strings, and both players must be level 60.
- `Next round` and the event countdown live on this Rated Weekly flow.
- The both-level-60 rule, `pcall` handler wrapping, and the event log stay as they are.
- Nothing in Rated Weekly is tied to gold.

### 0.9.0 Challenges

Challenges are player-created events. They are separate from both public ratings and rated ratings.

- An experienced addon user can create a named challenge. The suggested soft gate is at least 25 recorded public level-60 duels, and a first record at least 14 days old. Both thresholds are configurable.
- That gate is a soft gate. A player can edit their own SavedVariables, so the addon cannot treat the veteran check as proof.
- The organizer invites players and sets up the bracket. The organizer does not pick winners.
- A match winner is decided automatically from the captured duel result. The addons of the organizer and of the participants who are present read the global duel strings, and both players must be level 60.
- Each challenge has its own standings and its own champion.
- A challenge never writes `publicElo` or `ratedElo`.
- Challenge data is shared over addon messages to the invited players.
- Challenges have no gold, entry fees, prizes, or anything tied to who wins.

Proposal: give Challenges their own bottom tab in 0.9.0. Rated Weekly stays on the Rated tab, because that tab is the rated ladder. A challenge is a separate event with its own standings, so mixing it into Rated would make the rated ladder look like it changed when it did not.

## Standing rules

- Test season stays on.
- Ratings are never tied to gold.
- No trade, wager, or donation text.
- The tip module is still not built.
