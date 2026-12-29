# NoRushFlow 2.0.0-beta.1

**Public beta for Retail and WoW Forever.** One download covers both clients. Version 1.5.0 remains the stable release.

## Before you update

- Back up your `WTF` folder if you want to return to 1.5.0 with your current setup.
- Updating does not open setup or change your layout. New characters are offered setup once. Nothing runs until you click.
- NoRushFlow no longer imports settings from AzerothBuddy, Foreverbuddy or BuddyRotation. Your data in those add-ons stays untouched.

## Guided setup

- `/nrf setup` now takes you through five short pages: welcome, clear bars, layout and settings, fill bars, finish. You can skip any step.
- **One Button Setup** applies the layout and fills bars 1 to 3 in one go. It never clears your bars first.
- Clearing covers every bar except bar 4. Bar 4 is only included if you tick its box. **Undo** restores what was there before.

## Action bars

- The assistant arranges your learned abilities on bars 1 to 3 around a keypad. Click **Automatic** in `/nrf bars` to fill them, **Preview** to see the list first, or **Undo** to go back.
- Once in use, it follows new spells, talent changes and changes of specialization. In combat it waits.
- The earlier mode with a role for every slot is gone. Bars filled with it stay as they are until you choose to switch.
- F starts your damage rotation. G starts an area or healing rotation where one is available.

## Rotations

- Forever: each character gets a version of the default rotation that fits its own spells and grows with them. A new character no longer receives spell ranks from a higher level one. Sequences you edited stay unchanged.
- To move from BuddyRotation, rebuild the sequences you need with `/nrf rotation`. Old macros that click a BuddyRotation button do not cast while NoRushFlow is active.

## Known limitations

- **Forever druids levelled from level 1:** F keeps the caster sequence after you learn Bear Form. Clear the bars and fill them again to get the bear macro.
- **Retail, new characters:** G can hold an area sequence of which you have only learned some spells.
- **Clear bars** can leave a Warband entry in place. This is intentional.
- **Forever:** if you run `/nrf ui layout zurück` and pick another layout right away, the restored layout can be selected again. Pick yours once more.
- **Guild bank:** while tabs are still loading, the bag window can show incomplete contents.
- If filling the bars fails, the message may not name the exact reason.
- Bartender4, Dominos and ElvUI action bars are untested.
- Not every class, level and specialization has been played with this build.

If something goes wrong, please report your client, class, level and the step you were on in the [GitHub issues](https://github.com/norushflow/NoRushFlow-Addon/issues).
