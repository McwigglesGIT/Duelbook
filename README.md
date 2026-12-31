# DuelBook

Level-bracket duel tracker for World of Warcraft: Forever (client 1.60.1, interface 16001).

This repository currently contains the public duel tracker through 0.7.8: level brackets, faction themes, save safety, duel result toasts, and the ornate window.

Until the full release, `ns.TEST_SEASON = true` in `Core.lua`. Real captured public duels update the test-season ladder for their bracket only. Confirmed rated duels update `ratedElo.alpha` only. Fake `/duelbook testduel` rows do not change ratings.

Version: `0.7.8`. Public ladders are split by bracket and start at 1500. Ranked Weekly and Leagues stay locked. Test season is still on.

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

- Step 2: [docs/STEP2.md](docs/STEP2.md)
- Step 3: [docs/STEP3.md](docs/STEP3.md)
- Step 4: [docs/STEP4.md](docs/STEP4.md)
- Step 5: [docs/STEP5.md](docs/STEP5.md)
- Step 5b window fix: [docs/STEP5b.md](docs/STEP5b.md)
- Rated tab: [docs/STEP6.md](docs/STEP6.md)
- Matchmaking: [docs/STEP7.md](docs/STEP7.md)
- Window redesign: [docs/STEP7b.md](docs/STEP7b.md)
- Options and bugs: [docs/STEP8.md](docs/STEP8.md)
- Window cleanup: [docs/STEP9.md](docs/STEP9.md)
- Level brackets, faction themes, and Elo tuning: [docs/STEP10.md](docs/STEP10.md)
- Hardening, window polish, and duel toasts: [docs/STEP11.md](docs/STEP11.md)
- Ornate faction window: [docs/STEP12.md](docs/STEP12.md)
- Window layout hotfix: [docs/STEP13.md](docs/STEP13.md)
- Release checklist: [docs/RELEASE-CHECKLIST.md](docs/RELEASE-CHECKLIST.md)
- Changelog: [CHANGELOG.md](CHANGELOG.md) (full history) and [docs/CHANGELOG.md](docs/CHANGELOG.md)
- Horde ladder mock: [docs/ui-0.7.7-horde.png](docs/ui-0.7.7-horde.png)
- Alliance ladder mock: [docs/ui-0.7.7-alliance.png](docs/ui-0.7.7-alliance.png)
- Horde empty bracket mock: [docs/ui-0.7.7-horde-empty.png](docs/ui-0.7.7-horde-empty.png)
- Toast mock: [docs/ui-0.7.6-toasts.png](docs/ui-0.7.6-toasts.png)
- Bug extractor: `python3 tools/extract_bugs.py path/to/DuelBook.lua`
