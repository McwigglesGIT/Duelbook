# DuelBook 0.7.2 — level brackets, faction themes, and Elo tuning

The owner installed 0.7.1 and asked for public ladders below level 60, a full Alliance look beside the Horde look, and a 1500 Elo scale.

## 0.7.3 hotfix

0.7.3 passes `""` as the third argument to every `SetFont` call. This client requires the flags string. 0.7.2 threw `UI.lua:2872: bad argument #3 to 'SetFont'` while building the window, so `/duelbook show` did nothing. Version is `0.7.3`.

## Version

- `ns.VERSION = "0.7.2"`
- `ns.ADDON_VERSION = "0.7.2"`
- `## Version: 0.7.2` in the `.toc`
- Schema 9
- `ns.RATED_OPEN_QUEUE = false`
- `ns.FEATURE_RANKED = false`
- `ns.FEATURE_LEAGUES = false`

`/duelbook debug` prints `Version: 0.7.2`.

## Level brackets

Public duels use these brackets:

- 10-19
- 20-29
- 30-39
- 40-49
- 50-59
- 60

A level below 10 is never counted. A public duel counts only when both levels at duel time are known and fall in the same bracket. 23 vs 27 counts in 20-29. 58 vs 60 is skipped with reason `different brackets`. An unknown level is still skipped.

Each saved duel stores its bracket. Old records migrate as bracket 60.

Each bracket has its own public Elo ladder. The test-season and release split stays. Fake `/duelbook testduel` rows still never change ratings. A player can appear on more than one ladder.

Level detection is unchanged: visible units, then the saved level-60 cache, then the quiet `/who` fallback. A saved level below 60 is still only a hint.

## Own bracket

Ladder and Recent open on the player's own bracket from `UnitLevel("player")`.

- Level 9 opens 10-19.
- Levels 10 and 19 open 10-19.
- Level 20 opens 20-29.
- Level 59 opens 50-59.
- Level 60 opens Level 60.

The dropdown still lets the player browse other brackets. Opening the window resets both filters to the player's own bracket. The player's own row in the dropdown is marked, for example `Level 20-29 (you)`.

On `PLAYER_LEVEL_UP`, if the new level enters a new bracket, the default switches and Notifications gets `You've entered the 20-29 ladder.`

`/duelbook list` with no argument uses the player's own bracket. `/duelbook list 20` still filters that bracket.

## Elo

Public ladders, per bracket, and the rated ladder all start at 1500.

K-factor, using each player's own games and rating:

- 40 while that player has fewer than 20 counted games on that ladder. The rating shows a muted `?`.
- 24 from 20 games.
- 16 when the rating is 2200 or higher.

Equal 1500 players with provisional K move to 1520 and 1480.

Public pairs: only the first 3 counted duels per pair per server day change ratings. Later ones are still saved, with skip reason `daily pair cap`.

Because this is still the test season, schema 9 rebuilds ratings from stored duel history so existing players move onto the 1500 scale. The alpha and release split stays.

The public ladder is all-time. It never resets.

## Window

- Nav: Ladder, Ranked, Leagues, Recent, Notifications.
- Only the public Ladder, Recent, and Notifications are open.
- Ranked and Leagues stay visible, greyed, with a `Soon` tag. Clicking them shows `Ranked Weekly — Season 1 coming soon` or `Leagues — private brackets, coming soon`.
- Ladder tab: chamfered dropdown labelled with the bracket. It opens on the player's own bracket.
- Recent tab: the same filter, plus `All`.
- `/duelbook rated`, `signup`, `withdraw`, `resettime`, and `match` reply `Ranked Weekly is coming soon.`

## Sharing

Duel share payloads now end with the bracket. An older payload with no bracket is treated as bracket 60 only when both levels are 60. Any other older payload is ignored.

Cross-faction duels and addon messages are not possible on this client, so each ladder is naturally one faction.

## Slash

- `/duelbook list` shows recent saved duels in the player's own bracket.
- `/duelbook list 20` shows the 20-29 bracket.
- `/duelbook testduel 25` saves a test duel in 20-29. It still never counts.

## Faction themes

Theme `Auto` is the default and follows `UnitFactionGroup("player")`.

- Horde: blood-red accent and Horde pauldrons.
- Alliance: royal blue accent (`#2F6FD6`) with gold and silver rank rings, and Alliance pauldrons.
- Neutral: gold/bronze accent and no pauldrons.

Options can override Auto with Horde, Alliance, or Neutral. Shoulder armor still hides the pauldrons.

The existing Horde art was renamed to `Horde-Pauldron-Left.tga` and `Horde-Pauldron-Right.tga`. Alliance art is `Alliance-Pauldron-Left.tga` and `Alliance-Pauldron-Right.tga`. Both pairs already face outward, so the files were not swapped.

A faint faction crest sits behind the DuelBook title at about 0.12 alpha. The client paths checked in the 1.60.1 interface list are:

- `Interface\TargetingFrame\UI-PVP-Horde`
- `Interface\TargetingFrame\UI-PVP-Alliance`

If those files are missing, the addon tries `Interface\PVPFrame\PVP-Currency-Horde` / `Alliance`, then `Interface\GroupFrame\UI-Group-PVP-Horde` / `Alliance`. If none load, the watermark stays hidden.

Top-3 rank rings stay gold, silver, and bronze on every theme.

## Files

- `docs/ui-0.7.2-horde.png`
- `docs/ui-0.7.2-alliance.png`

## Planned design

Nothing in this section is built in 0.7.2.

### Public

The public ladder is all-time, split by level bracket, and never resets. It is for fun. Ratings are never tied to gold.

### Ranked Weekly

Ranked Weekly is the moderator-run level-60 system. It stays locked until the owner opens Season 1.

- 0.8.0 builds Ranked Weekly behind `ns.FEATURE_RANKED`. The tab stays greyed until the owner says to open it.
- Weekly standings reset on Tuesday. The stored reset constants are Tuesday 15:00 server time.
- The top 3 are archived.
- Eligibility and seeding use public level-60 ladder data, for example a minimum number of counted public duels, seeded by public Elo.
- Ranked Weekly is never tied to gold.

### Leagues

Leagues are the renamed Challenges. They are private and user-created.

- 0.9.0 builds Leagues behind `ns.FEATURE_LEAGUES`. The tab stays greyed until the owner says to open it.
- The creator sets a custom league name and adds players.
- The view is a March Madness style single-elimination bracket: rounds as columns, with connector lines.
- Winners advance automatically from captured duel results.
- A league never affects any rating.
- Leagues have no gold.

## In-game checklist

1. Install the 0.7.2 zip and restart the client. Confirm `Media/Horde-Pauldron-Left.tga` and `Media/Alliance-Pauldron-Left.tga` are both present.
2. `/duelbook debug` should print `Version: 0.7.2` and `path used: manual textures`.
3. On a Horde character, Auto should show blood-red accents and Horde pauldrons. On an Alliance character, Auto should show royal-blue accents and Alliance pauldrons.
4. Options: switch Horde / Alliance / Neutral. Neutral should hide pauldrons. Shoulder armor off should hide them on every theme.
5. Ladder dropdown should open on your own bracket, marked `(you)`. Pick another bracket, close the window, open it again, and confirm it returned to your bracket.
6. Recent dropdown should offer `All` plus each bracket, and open on your own bracket.
7. `/duelbook testduel 25` should save a TEST row in 20-29 and change no ratings.
8. `/duelbook testduel under60` should still be ignored.
9. `/duelbook list` should show your own bracket. `/duelbook list 20` should show only 20-29 rows.
10. Nav should show Ladder, Ranked, Leagues, Recent, Notifications. Ranked and Leagues should be greyed with Soon. Clicking them should not open those tabs.
11. `/duelbook rated` should print `Ranked Weekly is coming soon.`
12. A first counted duel between two new players should show 1520 and 1480, each with a `?`.
13. A real same-bracket duel, once both levels are known, should appear on that bracket's ladder only.
14. 58 vs 60 should be skipped as `different brackets`. A duelist below 10 should not count.
15. If you ding into a new bracket, Notifications should say you entered that ladder.
