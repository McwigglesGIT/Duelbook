# DuelBook step 5b — solid backdrop fix

This is a small follow-up to step 5. Capture, ratings, sharing, tabs, scale, drag, Escape, and saved position are unchanged.

## What the owner saw

In game, the DuelBook window had **no visible background**. The panel looked transparent.

## Why it was transparent

Two things stacked:

1. Step 5 painted the window with `frame:SetBackdrop({...})` only when that method already existed on the frame. Forever runs a modern UI engine. On those clients, `SetBackdrop` was removed from plain frames and lives on `BackdropTemplate`. A plain `CreateFrame("Frame")` has no `SetBackdrop`, so the call was skipped.
2. The fallback drew a colour with `texture:SetTexture(r, g, b, a)`. That is the old 1.12 way. Modern clients need `SetColorTexture`, or a white texture plus `SetVertexColor`. The old call did not paint an opaque fill.

The owner originally asked to avoid `BackdropTemplate` because he assumed it did not exist. Using it **only when `BackdropTemplateMixin` exists**, as a guarded fallback, is safe. Plain 1.12 frames still use native `SetBackdrop`.

## What changed

Only `DuelBook/UI.lua` (plus this note).

The window now always draws an **opaque black** fill first (alpha 0.96). Then it picks a backdrop path:

1. native `SetBackdrop`, if the frame already has it
2. `BackdropTemplateMixin` / `"BackdropTemplate"`, only when that mixin exists
3. otherwise manual textures: black fill plus gold/dark border pieces

Border art tries, in order:

- `Interface\DialogFrame\UI-DialogBox-Gold-Border`
- `Interface\DialogFrame\UI-DialogBox-Border`
- `Interface\Tooltips\UI-Tooltip-Border`

Each texture is checked after `SetTexture`. If it does not load, the addon uses a solid colour so nothing shows as a green square.

The title banner uses `UI-DialogBox-Header` when it loads, with crossed-swords / PvP icons beside `DuelBook`, and a thin red line under the header. Rows stay dark with faint stripes. The same backdrop fix is applied to the minimap button and the tab buttons.

`/duelbook debug` now also prints:

- which backdrop path was used (`native SetBackdrop`, `BackdropTemplate`, or `manual textures`)
- whether native `SetBackdrop` and `BackdropTemplateMixin` exist
- which border and banner textures loaded

## Files

- Replaced: `DuelBook/UI.lua`
- New: `docs/STEP5b.md`
- Unchanged: every other addon file

## Test checklist

1. Restart the client, or `/reload` after replacing `UI.lua`.
2. `/duelbook show`. The window must have a **solid black** background. You should not see the world through the panel.
3. The border should look gold and dark, like a PvP panel. The title banner should say `DuelBook`.
4. Drag the window, press Escape, `/reload`, open it again. Position and scale should still work.
5. Tabs, Public Ladder, Recent Duels, and the Rated placeholder should still work.
6. The minimap button should still toggle the window and should not be a green square.
7. `/duelbook debug`. Write down the Backdrop check lines: path used, and which textures loaded.
8. Sharing, test-season label, and `/duelbook testduel` should behave as in step 5.

## What to send back

1. Whether the window background is now solid black
2. Whether the gold border and title banner look right
3. The Backdrop check lines from `/duelbook debug`
