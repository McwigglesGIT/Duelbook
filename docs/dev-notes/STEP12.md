# DuelBook 0.7.6 — ornate heroic window

0.7.6 keeps the 0.7.5 rules and changes the look to the approved concept B frames.

## Version

- `ns.VERSION = "0.7.6"`
- `## Version: 0.7.6` in the `.toc`
- Schema stays 9

## Frame

`frame-alliance.png` and `frame-horde.png` are sliced into banner, side edges, bottom bar, and bottom corners. The Horde shield is empty, so the window draws the built-in Horde emblem on it. The Alliance shield keeps the painted lion.

Neutral theme and the shoulder toggle hide the ornate pieces. Faction auto-detect and the Options override stay.

## Window

The panel is deep navy for Alliance and blood red for Horde. `DuelBook` uses `Fonts\\MORPHEUS.TTF` when the client has it, otherwise FRIZQT. Every `SetFont` still passes `""`.

Locked tabs show a padlock and do not highlight. The tooltip is `Season 1 coming soon`.

## Sounds

The owner Announcer files from 0.7.5 stay in place. A new or changed sound file still needs a full client restart.
