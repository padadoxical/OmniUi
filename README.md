![OmniUI](docs/img/logo.png)

# OmniUI (beta)

> **Beta client.** Still being tested, and not reviewed by CatsEyeXI staff yet. Check the server's [addon policy](https://new.catseyexi.com/addon-policy) before you use it.

A free, complete interface for Final Fantasy XI on **CatsEyeXI** (VanaCore client). It draws your bars, party, target, map, chat and damage, and restyles the game's own menus to match.

**[See the website](https://padadoxical.github.io/OmniUi/)** · **[Download the beta](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip)**

![The whole interface](docs/img/screen.jpg)

## New in 0.9.28

- **Two looks for the minimap:** Painted or in game. The wire lines are gone, also while a map loads and in zones without one.
- **Updates when you zone:** OmniUI now also looks for a new version each time you zone. Later puts off that one version for half an hour, and a newer one still asks.
- **Linkshell menus from the first moment:** Your list of pearls opens in OmniUI's look right away, not only after you move the cursor, and Link List and Unequip match too, under your linkshell's name.
- **Magic Bursts, seen twice over:** The number on the screen now comes from the chat line too, so SimpleLog and the like can't keep it from showing. Type `/omni burst` to see a sample.
- **Linkshell windows:** The list of pearls no longer shows through the linkshell's own window, and Link List and Unequip match the rest.
- **Quicker word of new versions:** OmniUI looks every five minutes, not every half hour, and right after a reload. It says so in the chat too, since the card waits while you fight.
- **Descriptions that hold still:** A skill's or spell's description shows whole beside the menu and stands still. It no longer grows and shrinks as the game rolls the text along.
- **Magic Burst damage:** Land one and the damage shows big on the screen, with the spell that did it. Show only yours, or your party's too. Move it, resize it or turn it off in `/omni edit`.

## In the game

![The Sanctuary of Zi'Tah, with OmniUI](docs/img/live-world.jpg)

![A fight, with OmniUI](docs/img/live-fight.jpg)

![Party, menus and action bars](docs/img/live-menu.jpg)

## Put it where you want it

Type `/omni edit` and drag any piece. Each one has its own size, and you can hide the ones you don't need.

![Edit layout](docs/img/edit-layout.jpg)

| As it comes | Everything low | Big party list |
|---|---|---|
| ![](docs/img/layout-1.jpg) | ![](docs/img/layout-2.jpg) | ![](docs/img/layout-3.jpg) |

## Install

1. [Download OmniUI](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip) (about 140 MB: it comes with its maps and icons).
2. Open the zip and the `OmniUi-main` folder in it. Copy the `omniui` folder from there into `catseyexi-client\Vanacore\addons\ashita`. You should end up with `ashita\omniui\omniui.lua`.
3. In game, type `/addon load omniui ashita` and press **Install**. The guided setup opens right after.

Load only one full interface add-on at a time.

## Features

| | |
|---|---|
| ![Edit buttons](docs/img/edit-buttons.jpg) | **Action bars.** Your Ctrl and Alt macros with recast times. Edit the macro and choose from more than 400 icons on one page. |
| ![Settings](docs/img/settings.jpg) | **One settings window.** Everything is under `/omni`, and changes show right away. |
| ![Guided setup](docs/img/setup.jpg) | **Guided setup.** Place, size and choose each piece, with before and after pictures. |
| ![Icons](docs/img/icons.jpg) | **More than 400 painted icons** for buttons, lists and effects. |
| ![Away screen](docs/img/afk.jpg) | **Away screen.** Mandy has the place to herself, with the time, your zone, and a card for each tell or invite. |
| ![Loading screen](docs/img/loading.jpg) | **Loading screen and zone names.** |
| ![Dynamis](docs/img/dynamis.jpg) | **Minimap.** Sparks, accolades and gil out of a fight. In Dynamis, your time extensions and the time left. |
| ![Monster card](docs/img/monster.jpg) | **Monster card.** Level, health, behavior and drops, using data from catseyexi.com. |
| ![Damage meter](docs/img/meter.jpg) | **Damage meter.** Damage, healing, damage taken and enmity, for this fight or overall. |

There is also a party and alliance list in job colors, an enemy list, a skillchain helper, a treasure pool, a chat window, timers, a compass, and setups you can export to another character or PC.

## Commands

| Command | What it does |
|---|---|
| `/omni` | Open or close the settings |
| `/omni edit` | Move and resize everything |
| `/omni icons` | Edit your buttons: macros and pictures |
| `/omni keys` | Set the keys of your key bars |
| `/omni setup` | Run the guided setup again |
| `/omni setups` | Save, export or import your setup |
| `/omni update` | Look for a new version and install it |
| `/omni zone` | Preview the loading screen and zone name |

The two shots under In the game were taken live, in an earlier version. The other pictures are drawn by the add-on's own code with sample characters, most of them over a still from the game.

## Credits and license

Based on YunaUI by Yunas - https://github.com/YunasXI/yunaui

Free software under the GNU GPL version 3, with an attribution term: see [LICENSE](omniui/LICENSE) and [NOTICE](NOTICE). Fonts: Montserrat and Bebas Neue (SIL Open Font License).

Final Fantasy XI is a trademark of Square Enix. This is a fan project, and Square Enix has no part in it.
