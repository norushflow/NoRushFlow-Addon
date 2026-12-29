![NoRushFlow — Back to the game. A lantern lights the path to a mountain keep beneath the crest. WoW Retail and Forever.](docs/norushflow-preview-r03.jpg)

# NoRushFlow

**[Download v1.5.0](https://github.com/norushflow/NoRushFlow-Addon/releases/tag/v1.5.0)** for World of Warcraft Retail and Forever. Both clients use the same ZIP. Each keeps its own layout. Open `/nrf` to choose modules or adjust action bars.

**Before applying setup in v1.5.0**, check the action bar and graphics options. Applying setup replaces your NoRushFlow layout. Close with **X** to keep your current layout.

**Try the public beta: [v2.0.0-beta.1](https://github.com/norushflow/NoRushFlow-Addon/releases/tag/v2.0.0-beta.1).** It brings the guided setup and the new action bar assistant. It does not import settings from older add-ons. Please read the known limitations first. v1.5.0 remains the stable release.

<details>

<summary>January 2027 announcement and original artwork</summary>

## More in January 2027

NoRushFlow 2.0 is planned for January. A fresh start for Retail and Forever: **there will be no import or migration of settings from the older add-ons.** Expect a clean setup. A public beta is available now; v1.5.0 remains the stable release until 2.0 is ready.

[NoRushFlow — Back to the game. A lantern lights the path to a mountain keep beneath the NoRushFlow crest.](https://media.forgecdn.net/attachments/description/1836977/description_227895f8-7d2e-4361-8bb6-59a83fb0e59f.jpg)

</details>

One addon for **World of Warcraft Retail and Forever**. NoRushFlow detects your client at startup. Each client keeps its own interface and layout.

## The NoRushFlow UI for Retail

The **NoRushFlow UI** in [v1.3.0](https://github.com/norushflow/NoRushFlow-Addon/releases/tag/v1.3.0) is the existing Aurora Compact layout under one name. Retail now has one layout rather than a theme picker. WoW Forever keeps its own interface.

![Retail dungeon with the compact HUD and party frames](docs/retail-preview/retail-dungeon-hud.jpg)

| Radial shortcuts | Raid frames and settings |
| --- | --- |
| ![Open radial menu](docs/retail-preview/retail-radial-menu.jpg) | ![Raid frame preview and NoRushFlow settings](docs/retail-preview/retail-raid-and-settings.jpg) |

## What you can do

- **Both clients** support character and rested XP tracking, an optional action bar assistant, radial shortcuts and spell sequences.
- **Retail:** compact HUD, party and raid frames, Delves companion recommendations and Omnium role presets.
- **Forever:** retains its client-specific HUD, profession mail and consumable bars.

[CurseForge](https://www.curseforge.com/wow/addons/norushflow) · [Wago](https://addons.wago.io/addons/norushflow) · [GitHub releases](https://github.com/norushflow/NoRushFlow-Addon/releases)

## Action bar assistant (2.0 beta)

The assistant fills bars 1 to 3 around a keypad. Your bars stay unchanged until you fill them in `/nrf setup` or click **Automatic** in `/nrf bars`. If the action bars module is off, enable it in `/nrf` and reload the interface.

- **Automatic** fills the bars at once and follows new spells, ranks and talent changes from then on. **Preview** shows the list first.
- **Undo** brings back the bars from before the last click and skips slots you changed by hand. **Clear bars** empties bars 1 to 3 and can be undone as well. Bar 4 stays yours: only a few empty slots there are used, and in Retail the top one for the hunter's Call Pet.
- Your key bindings stay free. The assistant only offers the keypad keys under **Advanced** and changes them after you confirm. It pauses in combat and on special action bars. Old profiles remain available for reference.

The earlier default mode with a role for every slot is gone. Bars filled with it stay exactly as they are. One message offers to switch to the keypad, and **Undo** brings the old bars back.

| Key | Middle row (1) | Upper row (2) with Shift |
| --- | --- | --- |
| 1 / 2 | Core or situational abilities | Free until you choose a purpose |
| 3 | Heal or defence | Defence or heal |
| 6 | Interrupt | Stun |
| 7 | Movement | Taunt |
| Q / E | Cooldowns | Cooldowns |

Tanks swap the two actions on 7. Choose your role under **Advanced** when the game cannot supply it. F starts the default rotation, G the area rotation or, for healers, the healing rotation.

## Rotation

![New NoRushFlow rotation editor alongside the Death Knight spellbook in WoW Retail](docs/retail-preview/retail-rotation-editor.jpg)

- Default sequences for all 40 Retail specializations and 27 Forever talent trees, with cooldown steps and healing sequences.
- Retail: Blizzard's Single-Button Assistant is its own step in the damage sequence when available.
- Defaults grow as you learn spells and follow talent changes. Edited sequences keep your settings.
- Searchable spell list, repeat counts, once per target, mouseover per spell, restart off, after combat or on target change.

Open your spellbook and click **Rotation**, or type `/nrf rotation` outside combat. Drag the character macro onto your action bar. Each press advances the sequence. Default sequences are starting points, not verified optimal priorities.

On Retail, press the key already bound to the macro's action bar slot. The rotation module temporarily routes that key to the sequence button. Mouse clicks on a macro block cannot cast the sequence. Use Blizzard's action bars. Bartender4, Dominos and ElvUI remain untested.

In Forever, a hunter's sequence also tries learned melee attacks on the same press. Range, dodge, parry and shared cooldowns still apply. Keep situational abilities such as Multi-Shot and Chain Lightning on separate buttons.

The editor is also available as the standalone addon [BuddyRotation](https://github.com/norushflow/BuddyRotation) ([CurseForge](https://www.curseforge.com/wow/addons/buddyrotation) · [Wago](https://addons.wago.io/addons/buddyrotation)).

### Switching from BuddyRotation (2.0 beta)

NoRushFlow starts with its own current rotations. It does not copy sequences from BuddyRotation.

1. Keep BuddyRotation enabled for one login if you want NoRushFlow to tell you about your own sequences. BuddyRotation stays dormant.
2. Rebuild the sequences you still need with `/nrf rotation` and drag the new macro onto your action bar.
3. Disable BuddyRotation in the AddOns list and type `/reload`. Replace old macros that click a BuddyRotation button. They no longer cast.

**Going back:** disable NoRushFlow, enable BuddyRotation, then type `/reload`. Your sequences are still saved there. Sequences that an earlier NoRushFlow version already copied stay in NoRushFlow and keep working.

## NoRushFlow in WoW Forever

**Forever UI preview (English client).** These screenshots are from a development build. The layout and features available in the current download may differ.

![Forever gameplay HUD with health, mana, and ability icons](docs/forever-preview/forever-hud.jpg)

| Ring Menu | Rotation editor |
| --- | --- |
| [![Ring Menu open over the gameplay HUD](docs/forever-preview/forever-ring-menu.jpg)](docs/forever-preview/forever-ring-menu.jpg) | [![Rotation editor beside the spellbook](docs/forever-preview/forever-rotation.jpg)](docs/forever-preview/forever-rotation.jpg) |

| Character overview | Backpack |
| --- | --- |
| [![Character overview with classes, professions and rested XP](docs/forever-preview/forever-characters.jpg)](docs/forever-preview/forever-characters.jpg) | [![Backpack with items grouped by category](docs/forever-preview/forever-bags.jpg)](docs/forever-preview/forever-bags.jpg) |


## Install

Download the ZIP from [Releases](https://github.com/norushflow/NoRushFlow-Addon/releases), extract the `NoRushFlow` folder into your client's `Interface/AddOns` directory and enable it. The same ZIP works in both clients.

## Commands

`/nrf help` lists the commands for your client.

- Both clients: `/nrf setup`, `/nrf ui`, `/nrf chars`, `/nrf bars`, `/nrf meter`, `/nrf transmog`, `/nrf rotation`
- Retail: `/nrf delves`, `/nrf omnium`. Use `/nrf help` for the commands in your installed build.
- Forever: `/nrf mail`, `/nrf consumables`

## Fonts

The package ships Inter SemiBold (SIL Open Font License 1.1, see `Shared/Media/OFL-Inter.txt`) for both clients, Open Sans Semibold (Apache License 2.0, see `Forever/Media/LICENSE-OpenSans.txt`) for the Forever design and, for the compact Retail layout, Fira Sans Condensed Medium (SIL Open Font License 1.1, see `Retail/Media/OFL-FiraSansCondensed.txt`).
