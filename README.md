# DuelBook

A level-60 duel tracker for **WoW: Forever** (client 1.60.1, interface 16001).

DuelBook listens for duel results in system chat, checks that both players are level 60, and saves the result on your computer. Ratings, a leaderboard and brackets are planned for later steps.

## Status

**Step 2: duel capture and storage. Alpha, in testing.**

Not yet built: ratings, leaderboard, brackets, main window.

## Install

1. Download the code with the green **Code** button, then **Download ZIP**, and unzip it.
2. Rename the unzipped folder to `DuelBook`. The file `DuelBook.toc` must sit directly inside it.
3. Copy the `DuelBook` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
4. Start the Forever client, click **AddOns** at character select, and make sure DuelBook is enabled.
5. Log in. You should see a DuelBook line in chat.

## Commands

- `/duelbook` shows the addon status.
- `/duelbook debug` shows which duel text patterns your client uses.

## How it works

- Only duels where both players are level 60 are counted.
- The game can't look up a player's level by name, so target or mouse over each duelist once before the duel ends. If DuelBook never saw a player, it can't confirm their level and ignores the duel.
- You need to be near the duel to see its result line.
- Data stays on your own computer.

## Known limits

- Early alpha. Expect bugs.
- Not tested yet on every Forever build.

## Feedback

Found a bug? Open an issue on this page and include the exact error text from BugSack if you have it.

See `STEP2.md` for full details of the Step 2 code.
