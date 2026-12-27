<p align="center"><img src="logo.png" width="160" alt="Smart Gear Sets logo"></p>

# Smart Gear Sets

Small upgrades for the character window in **World of Warcraft: Forever**. It works with Blizzard's own Equipment Manager, so you keep the sets you already have.

## Features

- **Hover to swap.** Point at a gear slot and the items that fit it pop up from your bags. No arrow to click. Works on both the Character Stats and Equipment Manager pages.
- **Sets that equip themselves.** Each set gets a small button where you choose when to wear it: mounted, swimming, city / inn, dungeon, raid, battleground / arena, or manual only.
- **Your gear comes back.** When the situation ends, the addon puts back the exact items it replaced. Pieces you changed yourself are left alone.
- **Cleaner stats page.** Health, mana, speed and attributes as tiles, with the other stats in categories you can fold.

## Install

1. Download the zip from the Releases page.
2. Extract the `SmartGearSets` folder into `World of Warcraft\_forever_\Interface\AddOns`.
3. Restart the game.

## Set up a mount set

1. Open the Equipment Manager and create a set, for example "Mounted".
2. Put on your riding items.
3. Ignore every slot except the ones that hold riding items, then press **Save**.
4. Click the **+** on the set and tick **Mounted**.

If more than one situation applies, the first in this order wins: swimming, mounted, battleground / arena, raid, dungeon, city / inn.

## Commands

| Command | What it does |
| --- | --- |
| `/sgs` | Show the current settings |
| `/sgs auto` | Turn automatic swapping on or off |
| `/sgs hover` | Turn the hover list on or off |
| `/sgs stats` | Switch between the tiles and Blizzard's stats page |

`/smartgearsets` works too, in case another addon uses `/sgs`.

## Good to know

- Gear cannot be swapped in combat. The addon waits until the fight ends.
- Settings are saved per character.
- Run only one automatic gear swapper at a time, or they will work against each other.

## Report a bug

Type `/console scriptErrors 1`, repeat what went wrong, and open an issue with the error text and your game version.

## Development

`tools/` holds the tests. It is not part of the released addon.

    for t in run ui stats; do texlua tools/test_$t.lua; done

To release: raise the version in `SmartGearSets.toc`, add a `## vX.Y.Z` section to `CHANGELOG.md`, then push the tag `vX.Y.Z`. The zip goes to CurseForge and GitHub Releases by itself.

## License

Released under the [MIT License](LICENSE).
