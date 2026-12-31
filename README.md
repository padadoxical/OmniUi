![OmniUI](docs/img/logo.png)

# OmniUI (beta)

> **Beta client.** Still being tested, and not reviewed by CatsEyeXI staff yet. Check the server's [addon policy](https://new.catseyexi.com/addon-policy) before you use it.

A free, complete interface for Final Fantasy XI on **CatsEyeXI** (VanaCore client). It draws your bars, party, target, map, chat and damage, and restyles the game's own menus to match.

**[See the website](https://padadoxical.github.io/OmniUi/)** · **[Download the beta](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip)**

![The whole interface](docs/img/screen.jpg)

## New in 0.9.34

- **Three themes:** Omni is the blue and orange you know. Dark is black with bright white letters and lime. Pearl is light green with red, and black letters in the chat. Everything changes together: frames, menus, bars, chat, zone names, the loading screen, the target arrow and your face on the map. Pick one under General, Themes, or in the guided setup.
- **An away screen for each:** Mandy throws a jar, meets a black sheep and naps with it. Chad drops in and plays his guitar by the magicite. Pearl grows out of a lotus in the forest and spends her day with Precious.
- **Party Finder to match:** If you use OmniUI's look for the Party Finder add-on, it changes with your theme.
- **Scrolls in color:** In shops and other item lists, a scroll's line is green if you know the spell, yellow if you can learn it now, white if your level is too low, and grey if your job can't learn it.
- **Long names in the list of what is near:** Names the game splits over two lines, such as Goblin Brawler, show on one line instead of on top of each other.
- **The controller works in /omni:** The D-pad moves, confirm presses, left and right change a slider, L1 and R1 turn the pages, and cancel goes back, then closes. It works in the guided setup too. Pick a button that opens it under Keys.
- **Tab in the macro editor:** Tab fills in what you started typing, as in the game: skills, spells, phrases and items you carry. Tab again, the arrow keys or a click picks another. A macro you change also keeps its {phrases} now.
- **Two looks for the minimap:** Painted or in game. The wire lines are gone, also while a map loads and in zones without one.

## In the game

![The Sanctuary of Zi'Tah, with OmniUI](docs/img/live-world.jpg)

![A fight, with OmniUI](docs/img/live-fight.jpg)

![Party, menus and action bars](docs/img/live-menu.jpg)

## Three themes

Omni, Dark or Pearl. One click changes the frames, menus, bars, chat, zone names and the away screen.

![Omni, Dark and Pearl](docs/img/themes.jpg)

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
3. In game, type `/addon load omniui ashita` and press **Install**. The guided setup opens right after.

Load only one full interface add-on at a time.

## Features

| | |
|---|---|
| ![Edit buttons](docs/img/edit-buttons.jpg) | **Action bars.** Your Ctrl and Alt macros with recast times. Edit the macro and choose from more than 400 icons on one page. |
| ![Settings](docs/img/settings.jpg) | **One settings window.** Everything is under `/omni`, and changes show right away. |
| ![Guided setup](docs/img/setup.jpg) | **Guided setup.** Place, size and choose each piece, with before and after pictures. |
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
| `/omni keys` | Set the keys of your key bars |
| `/omni setup` | Run the guided setup again |
| `/omni setups` | Save, export or import your setup |
| `/omni update` | Look for a new version and install it |
| `/omni zone` | Preview the loading screen and zone name |

The two shots under In the game were taken live, in an earlier version. The other pictures are drawn by the add-on's own code with sample characters, most of them over a still from the game.

## Additional information

Look inspired by ElvUI and ToxUI. Based on YunaUI by Yunas - https://github.com/YunasXI/yunaui

Final Fantasy XI is a trademark of Square Enix. This is a fan project, and Square Enix has no part in it.
