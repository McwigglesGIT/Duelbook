# DuelBook

Duel ladder for World of Warcraft: Forever. Interface **16001**. Current version **0.7.7**.

DuelBook records nearby duels and keeps a Public Ladder for each level bracket. Ranked Weekly and Leagues are coming in Season 1.

## Features

- **Public Ladder** for each level bracket: 10-19, 20-29, 30-39, 40-49, 50-59, and 60. A duel counts only when both players are in the same bracket. Levels below 10 never count.
- Elo starts at **1500**. Ratings show a `?` while they are provisional, for the first 20 games.
- Only the first 3 duels between the same pair on a server day change ratings.
- Victory and defeat banners show the result, the rating change, and play the announcer voice.
- Ornate Alliance and Horde themes.
- **Notifications** tab for addon notices.
- Minimap button: left-click opens the window, right-click opens Options.
- **Ranked Weekly** and **Leagues** are coming in Season 1. Those tabs stay locked until then.

## Install

### CurseForge app

1. Open the CurseForge app and pick **WoW: Forever**.
2. Search for **DuelBook** and install it.
3. Fully restart the game.

### Manual

1. Download the release zip.
2. Put the `DuelBook` folder in `World of Warcraft/_forever_/Interface/AddOns`.
3. You should have `World of Warcraft/_forever_/Interface/AddOns/DuelBook/DuelBook.toc`.
4. Fully restart the game. On the character screen, open **AddOns** and enable DuelBook.

## Commands

`/duelbook` and `/dbook` are the same command.

| Command | What it does |
| --- | --- |
| `/duelbook` | Show the command list |
| `/duelbook selftest` | Run the in-game checks |
| `/duelbook minimap reset` | Put the minimap button back at its default spot |
| `/duelbook notifications` | Open the Notifications tab |

## Good to know

- Saved data stays on your PC. There is no DuelBook server.
- DuelBook never touches gold or trades.
- This is a test season. Ratings shown now reset at the official launch.

## Bug reports

Open the [Issues](https://github.com/McwigglesGIT/Duelbook/issues) tab and use the bug report form.

In game, open Options, then **Copy bug report**, and paste that text into the form. If BugSack captured a Lua error, paste that text as well. Include the DuelBook version, the Forever client build, and what you were doing.

## For developers

Developer notes are in [`docs/`](docs/). Offline Lua 5.1 tests and luacheck live in [`tools/`](tools/) and run in GitHub Actions.

From the repo root:

```
luacheck DuelBook tools
lua tools/test_step11.lua
lua tools/test_setfont.lua
```

The drop-in addon folder is `DuelBook/`.
