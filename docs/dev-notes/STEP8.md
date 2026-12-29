# DuelBook 0.7.0 — options, bug tracking, and PvP shoulder art

The owner tested 0.6.1 in game and liked the look. This build adds an Options window, bug capture, and Horde plate pauldrons on the main window. The 0.6.1 charcoal and gold layout stays. Test season stays on.

## Version

- `ns.VERSION = "0.7.0"`
- `ns.ADDON_VERSION = "0.7.0"`
- `## Version: 0.7.0` in the `.toc`
- Schema 6

`/duelbook debug` prints `Version: 0.7.0`.

## Files

New:

- `DuelBook/Bugs.lua` — error capture, player reports, Markdown export
- `DuelBook/Options.lua` — options window, report dialog, copy box
- `DuelBook/Media/Pauldron-Left.tga` and `Pauldron-Right.tga` — original owner art
- `tools/extract_bugs.py` — reads a SavedVariables file and prints the same report
- `tools/sample_DuelBook.lua` — sample SavedVariables for the extractor test
- `tools/test_step8.lua`
- `.github/ISSUE_TEMPLATE/bug_report.yml`

Replaced:

- `DuelBook/Core.lua`
- `DuelBook/UI.lua`
- `DuelBook/Match.lua`
- `DuelBook/DuelBook.toc`
- `README.md`

## Options

The cog opens a separate Options window anchored to the right of the main window. `/duelbook options` and `/duelbook config` do the same.

Sections:

- Window: scale 0.7 to 1.3 with live preview, lock position, reset position, background opacity, minimap button, armour decorations, faction theme
- Alerts: sound on match found, flash taskbar, chat verbosity
- Share: sharing on or off, active transport, daily rated reset time and status
- Bugs: debug mode, report a bug, copy bug report, clear hint
- About: version, test-season status, copyable GitHub URL

`/duelbook scale` still works. Escape closes the copy box, then the report dialog, then Options, then the main window.

Settings live in `DuelBookDB.settings`. Schema 6 fills missing keys and leaves old choices alone.

## Armour

The owner's original TGA files sit on the top-left and top-right corners, about 108 pixels, partly outside the frame. Paths:

```
Interface\AddOns\DuelBook\Media\Pauldron-Left
Interface\AddOns\DuelBook\Media\Pauldron-Right
```

The install folder may be named `Duelbook` on disk. The addon also tries that spelling. Decoration frames ignore the mouse. The cog and close buttons sit inward and above the art. If a TGA fails to load, that shoulder is hidden.

Faction theme:

- Auto uses `UnitFactionGroup` when it exists
- Horde keeps the red plate and Horde crest watermark
- Alliance keeps the pauldrons and tints them with `SetVertexColor`, and uses the Alliance crest
- Neutral uses crossed swords

`Show armour decorations` defaults on. The art scales with the window. List text stays below the shoulders.

## Bug tracking

Captured records live in `DuelBookDB.bugs = { schema = 1, nextId = n, list = {...}, reports = {...} }`.

Each issue stores id, count, first and last seen time, version, client build, message, location, trimmed stack, the last 15 log lines, and a context snapshot. Identical message and location increase the count. At most 50 issues are kept.

Capture sources:

1. `ns.SafeHandler` errors
2. The chained `seterrorhandler`, only when the message or stack mentions DuelBook. The previous handler still runs.
3. `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN` for DuelBook, if those events exist
4. Internal sanity warnings logged as `warn` or `sanity`

Chat is not spammed. If this session captured an issue, a red dot appears on the cog. The tooltip says `N issues captured — open Options > Bugs`.

Player reports: Options > Report a bug, or `/duelbook bug [text]`.

Copy box: Options > Copy bug report. The text ends with `Paste this at github.com/McwigglesGIT/Duelbook/issues/new`.

Outside the game, after a logout or `/reload` that wrote SavedVariables:

```
python3 tools/extract_bugs.py "WTF/Account/<ACCOUNT>/SavedVariables/DuelBook.lua"
```

## Commands

- `/duelbook options` or `/duelbook config` — open Options
- `/duelbook bug [text]` — open the report dialog, or save text and open the copy box
- `/duelbook bugs` — list captured issues
- `/duelbook bugs clear` — ask for confirm
- `/duelbook bugs clear confirm` — clear issues and reports
- `/duelbook debug throw` — raise a deliberate test error, only while debug is on
- `/duelbook scale 0.7 to 1.3` — still resizes the window

## Checklist

1. Install this zip and restart the client. The addon folder must contain `Media/Pauldron-Left.tga` and `Media/Pauldron-Right.tga`.
2. `/console scriptErrors 1`
3. `/duelbook show`. Pauldrons should sit on the top corners, partly outside the frame. Ladder text should stay clear of them.
4. Click the cog. Options should open beside the main window. Escape should close Options first, then the main window.
5. Move the scale slider. The window should resize at once. `/duelbook scale 1` should still work.
6. Lock the window and try to drag it. It should stay put. Reset position should centre it again.
7. Turn armour off. The pauldrons should hide. Turn it on again. Switch faction theme and check the tint and watermark.
8. `/reload`. Scale, lock, opacity, armour, and faction theme should come back.
9. `/duelbook debug` twice so debug is on, then `/duelbook debug throw`. Chat should not fill with the Lua error. `/duelbook bugs` should show count 1.
10. Throw the same test error again. The count should become 2.
11. The cog should show a small red dot. Hover it: `N issues captured — open Options > Bugs`.
12. Options > Bugs > Report a bug. Save a short description. The copy box should open with highlighted Markdown.
13. `/duelbook bugs clear` should ask for confirm. `/duelbook bugs clear confirm` should empty the list and hide the red dot.
14. `/duelbook debug` should print `Version: 0.7.0` and `path used: manual textures`.
15. Confirm the test-season line is still there, and that no gold, trade, or donation text appears.

## Standing rules

- Test season stays on.
- Ratings are never tied to gold.
- No trade, wager, or donation text.
- The tip module is still not built.
