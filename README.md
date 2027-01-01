![OmniUI](docs/img/logo.png)

# OmniUI (beta)

> **Beta client.** Still being tested, and not reviewed by CatsEyeXI staff yet. Check the server's [addon policy](https://new.catseyexi.com/addon-policy) before you use it.

A free, complete interface for Final Fantasy XI on **CatsEyeXI** (VanaCore client). It draws your bars, party, target, map, chat and damage, and restyles the game's own menus to match.

**[See the website](https://padadoxical.github.io/OmniUi/)** · **[Download the beta](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip)**

![The whole interface](docs/img/screen.jpg)

## New in 0.9.51

- **Action bars after the setup:** OmniUI looked for your macros once, and if the game was not ready the bars stayed away until you reloaded. It keeps looking now, and the bars show meanwhile. Picking a bar layout also turns the bars back on if they were off.
- **Bars that stopped:** If the HotBar or CrossBar hits a problem it starts again by itself. /omni bars prints what your bars are doing, to send in if something is still missing.
- **DLSS 5 already on:** OmniUI sees when DLSS or DLSS 5 is on already and leaves it alone. The setup skips that page when it is on.
- **Tidied up inside:** The biggest file is four smaller ones now, and every release is checked for missing parts before it goes out. Nothing looks or works differently.
- **One chat line less:** The technical line about game menus no longer shows when you log in.
- **Import and export works again:** It is the new name of My setups. Copy your setup or save it as a file, and bring one in the same two ways. Undo puts your own back.
- **Import a picture:** Under Action bars, Edit buttons. Pick any .png, .jpg or .bmp on your PC and it goes straight on the button. No more looking for folders.
- **Burst now, from start to end:** The skillchain callout says Burst now from the moment a skillchain is made until the window closes, with the elements to use. It used to switch to Chain now after three seconds.

## In the game

![The Sanctuary of Zi'Tah, with OmniUI](docs/img/live-world.jpg)

![A fight, with OmniUI](docs/img/live-fight.jpg)

![Party, menus and action bars](docs/img/live-menu.jpg)

## Three themes

Omni, Chad or Pearl. One click changes the frames, menus, bars, chat, zone names and the away screen.

![Omni, Chad and Pearl](docs/img/themes.jpg)

Each has its own away screen: Mandy and her black sheep, Chad and his guitar, Pearl and Precious.

![The three away screens](docs/img/themes-away.jpg)

## Put it where you want it

Type `/omni edit` and drag any piece. Each one has its own size, and you can hide the ones you don't need.

![Edit layout](docs/img/edit-layout.jpg)

| As it comes | Everything low | Big party list |
|---|---|---|
| ![](docs/img/layout-1.jpg) | ![](docs/img/layout-2.jpg) | ![](docs/img/layout-3.jpg) |

## Install

1. [Download OmniUI](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip) (about 140 MB: it comes with its maps and icons).
2. Open the zip and the `OmniUi-main` folder in it. Copy the `omniui` folder from there into `catseyexi-client\Vanacore\addons\ashita`. You should end up with `ashita\omniui\omniui.lua`.
3. In game, type `/addon load omniui ashita` and press **Install**. Then pick your theme, your bars and how far the theme goes.

Load only one full interface add-on at a time.

## Features

| | |
|---|---|
| ![Edit buttons](docs/img/edit-buttons.jpg) | **Action bars.** Your Ctrl and Alt macros with recast times. Edit the macro and choose from more than 400 icons on one page. |
| ![Settings](docs/img/settings.jpg) | **One settings window.** Everything is under `/omni`, and changes show right away. |
| ![Installer](docs/img/extend.jpg) | **Installer.** Pick your theme, your bars and how far the theme goes. Then it goes through every piece on your screen, one at a time. Finish any time. |
| ![Icons](docs/img/icons.jpg) | **More than 400 painted icons** for buttons, lists and effects. |
| ![Away screen](docs/img/afk.jpg) | **Away screen.** One for each theme, with the time, your zone, and a card for each tell or invite. |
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
| `/omni keys` | Set the keys of your hotbar |
| `/omni setup` | Run the installer again |
| `/omni setups` | Save, export or import your setup |
| `/omni update` | Look for a new version and install it |
| `/omni zone` | Preview the loading screen and zone name |

The two shots under In the game were taken live, in an earlier version. The other pictures are drawn by the add-on's own code with sample characters, most of them over a still from the game.

## Additional information

Look inspired by ElvUI and ToxUI. Based on YunaUI by Yunas - https://github.com/YunasXI/yunaui

Final Fantasy XI is a trademark of Square Enix. This is a fan project, and Square Enix has no part in it.
