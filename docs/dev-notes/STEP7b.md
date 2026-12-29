# DuelBook 0.6.1 — window redesign

The owner looked at the 0.6.0 Public Ladder on the Forever client and said it was ugly. This build keeps every earlier behaviour and redraws the window.

The owner's later note was that another addon, Wuber, is the quality bar: readable text, spacing, cards, one obvious action, and real navigation. DuelBook does not copy that addon's art, text, or phone frame. The window is a modern flat card layout that still looks like a WoW PvP addon: charcoal panels, amber/gold accent, and rank insignia.

## Version

- `ns.VERSION = "0.6.1"`
- `ns.ADDON_VERSION = "0.6.1"`
- `## Version: 0.6.1` in the `.toc`

`/duelbook debug` prints `Version: 0.6.1`.

Schema stays 5. Test season stays on. The window still says `Test season: ratings will reset at release`.

## What was wrong in 0.6.0

1. Ladder columns stopped around the left 60% of the window. The header was one space-padded string, so W and L did not line up with the numbers.
2. Small round buttons sat on top of ladder rows 1, 2, and 8, and recent rows 1, 2, and 6. Those were the default up button, thumb, and down button from `FauxScrollFrameTemplate`. Each scroll frame was only 430 pixels wide and sat inside the content area, so the bar drew over the rows.
3. Top 3 ranks were written `1*`, `2*`, `3*`.
4. Every test-season winner name had `[test]` stuck on the end.
5. Recent Duels packed winner, loser, time, and rating change into poorly spaced columns.
6. The window was 680 pixels tall, but the ladder and recent lists ended much higher, so the bottom was a large empty black area.
7. A crossed-swords icon on the left looked like a second close button. A PvP pin sat next to the real X with no clear job.
8. The bottom tabs were flat boxes. Active and inactive looked almost the same.
9. The border was four stretched pieces of dialog art, so the sides were thin and the corners had gaps.
10. Fonts, row height, and hover were inconsistent.
11. The Rated tab did not share one visual system with the Public Ladder.

## What changed

`UI.lua` now builds the window from a small set of helpers: `MakePanel`, `MakeBorder`, `MakeHeader`, `MakeColumnHeaders`, `MakeRow`, `MakeTab`, and `MakeScrollGutter`. Layout numbers sit at the top of the file.

- The panel is charcoal with a 1 pixel amber edge. Corners are square. There is no stretched dialog border.
- The top bar has a zone or test-season pill on the left, a settings button, and one close button. The settings button explains `/duelbook scale`.
- The title is large. A muted subline shows the count and the test-season note. Two small pills show duels today and the next rated round.
- Ladder columns use fixed positions across the full content width. Numbers are right-aligned. Headers use the same anchors as the cells.
- Scroll bars are custom gutters outside the rows. Mouse wheel still works. Nothing overlaps a row.
- Every public and rated ladder row shows a rank emblem from the rating band. Forever 1.60.1 includes `Interface\PvPRankBadges\PvPRank01` through `PvPRank14`. If a badge does not load, the row draws a coloured diamond instead. Band names are DuelBook's own: Squire, Recruit, Duelist, and so on up to Sovereign. Top 3 also get a gold, silver, or bronze ring and a coloured rank number. The My match card shows the opponent's emblem.
- Recent Duels has a status badge, winner, `vs`, loser, time, and rating change. Winner and loser use class colours when the class is known. `[test]` is no longer glued to the name. Hover the badge for the status.
- The Public Ladder tab shows the ladder, a Latest card, and one gold `Open Rated` button. Recent Duels has its own bottom tab, so a short list no longer leaves a huge empty hole. An empty list shows a short line instead of a blank panel.
- Bottom navigation has Ladder, Rated, and Recent, with icon and label. The active tab is gold.
- The Rated tab uses the same cards, gold primary button, status strip, and My match card.
- While the window is open, a throttled OnUpdate refreshes the countdown, counts, ladder, recent duels, and match status about twice a second. Rows are reused. Frames are not created again on each tick.
- The minimap button uses the same charcoal and gold.

Paint path is unchanged: `CreateTexture` solid fills. `SetBackdrop` is not called on plain frames. `/duelbook debug` should still print `path used: manual textures`.

A sketch of both main tabs is in `docs/ui-0.6.1-mock.png`.

## Standing rules

- Test season stays on.
- Ratings are never tied to gold.
- No trade, wager, or donation text.

## Checklist

1. Install this zip and restart the client.
2. `/console scriptErrors 1`
3. `/duelbook show`. The window should be solid charcoal, with gold titles and no buttons sitting on the rows.
4. Ladder columns should line up. W, L, and Rating should sit under their headers.
5. Top rows should show rank insignia, not `1*`. Hover a row to see the band name.
6. Open Recent. Winner names should have no `[test]` suffix. The small badge is the status.
7. If a list is longer than the visible rows, the thin gold gutter should sit to the right of the rows, not on top of them. Mouse wheel should scroll.
8. `/duelbook rated`. You should see the gold Sign up button, sign-up cards, and the My match card.
9. Escape, drag, `/reload` position, minimap button, and `/duelbook scale` should still work.
10. `/duelbook debug` should print `Version: 0.6.1` and `path used: manual textures`.
11. Confirm the test-season line is still there, and that no gold, trade, or donation text appears.
