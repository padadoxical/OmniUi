![OmniUI](docs/img/logo.png)

# OmniUI (beta)

> **Beta client.** Still being tested, and not reviewed by CatsEyeXI staff yet. Check the server's [addon policy](https://new.catseyexi.com/addon-policy) before you use it.

A free, complete interface for Final Fantasy XI on **CatsEyeXI** (VanaCore client). It draws your bars, party, target, map, chat and damage, and restyles the game's own menus to match.

**[See the website](https://padadoxical.github.io/OmniUi/)** · **[Download the beta](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip)**

![The whole interface](docs/img/screen.jpg)

## New in 0.9.22

- **Updates from inside the game:** OmniUI checks for new versions and asks before it installs one. Type `/omni update` to check right away.
- **A clearer linkshell list:** Name, location and job each have a column, with a scroll bar, the mouse wheel and a member count.
- **Training regime pages tidied up:** Each line shows once, and each monster to defeat has its own marker.
- **Cyan cooldown timers:** On item cards, tooltips, action buttons and the spell and ability lists.
- **See the game while you are away:** It shows through the away screen's sky. Set how much under General, Away screen.
- **Your name in orange:** At the top of the Status window.
- **A big clean-up inside:** About 11,000 lines of unused code are gone.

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

Free software under the GNU GPL version 3, with an attribution term: see [LICENSE](LICENSE) and [NOTICE](NOTICE). Fonts: Montserrat and Bebas Neue (SIL Open Font License).

Final Fantasy XI is a trademark of Square Enix. This is a fan project, and Square Enix has no part in it.
