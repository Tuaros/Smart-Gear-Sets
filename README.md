<p align="center"><img src="logo.png" width="160" alt="Smart Gear Sets logo"></p>

# Smart Gear Sets

Small upgrades for the character window in **World of Warcraft: Forever**. It works with Blizzard's own Equipment Manager, so you keep the sets you already have.

## Features

- **Hover to swap.** Point at a gear slot and the items that fit it pop up from your bags. No arrow to click. Works on both the Character Stats and Equipment Manager pages.
- **Sets that equip themselves.** Each set gets a small button where you choose when to wear it: mounted, swimming, city / inn, dungeon, raid, battleground / arena, or manual only.
- **Your gear comes back.** When the situation ends, the addon puts back the exact items it replaced. Pieces you changed yourself are left alone.
- **Cleaner stats page.** Health, mana, speed and attributes as tiles, with the other stats in categories you can fold. Click **Spell Damage** to choose which schools get their own row.
- **Sets for your talents.** Choose a set for each talent spec, or leave a spec on "Don't change anything".
- **Sets after combat.** Pick a set in a fight and it goes on when the fight ends.
- **Buttons on the screen.** Weapons and off hand (also in combat), all your sets, and your trinkets with their cooldown.
- **Keeps sets up to date.** Replace a piece and the addon offers to save it. It also names items that are missing from a set.
- **Keys for sets.** Give each set its own key.
- **Minimap button.** Opens the settings window. It follows the edge of round and square minimaps.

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

## Settings and keys

Click the minimap button or type `/sgs` to open the settings. On the **Sets** page you choose when each set goes on, and a key for it: click the key button and press the key. Right-click the button to remove it.

## Buttons on the screen

- **Turn them on or off:** open the settings, page **Buttons**. Trinkets are off by default.
- **Move them:** open the game's Edit Mode and drag the first button of a group.
- **Choose what is shown:** point at a weapon or trinket button, hold **Shift**, and click an item to show or hide it.
- **Trinkets:** click a button to use the trinket, point at it to swap it.

## Sets for your talents

Open the settings, page **Sets**. This needs the second talent spec to be unlocked. Your situations still work on top: a city set, for example, stays on while your spec's set waits underneath.

## Commands

| Command | What it does |
| --- | --- |
| `/sgs` | Open the settings |
| `/sgs auto` | Turn automatic swapping on or off |
| `/sgs hover` | Turn the hover list on or off |
| `/sgs stats` | Switch between the tiles and Blizzard's stats page |
| `/sgs weapons` | Show or hide the weapon buttons |
| `/sgs sets` | Show or hide the set button |
| `/sgs trinkets` | Show or hide the trinket buttons |
| `/sgs minimap` | Show or hide the minimap button |

`/smartgearsets` works too, in case another addon uses `/sgs`.

## Good to know

- Only weapons can be swapped in combat. For everything else the addon waits until the fight ends.
- Mount and swim sets are not used in dungeons, raids and battlegrounds unless you allow it in the settings.
- Settings are saved per character.
- Run only one automatic gear swapper at a time, or they will work against each other.

## Report a bug

Type `/console scriptErrors 1`, repeat what went wrong, and open an issue with the error text and your game version.

## Development

`tools/` holds the tests. It is not part of the released addon.

    for t in run ui stats weapons minimap settings; do texlua tools/test_$t.lua; done

To release: raise the version in `SmartGearSets.toc`, add a `## vX.Y.Z` section to `CHANGELOG.md`, then push the tag `vX.Y.Z`. The zip goes to CurseForge and GitHub Releases by itself.

## License

Released under the [MIT License](LICENSE).
