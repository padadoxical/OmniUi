![OmniUI](docs/img/logo.png)

# OmniUI (beta)

> **Beta client.** Still being tested, and not reviewed by CatsEyeXI staff yet. Check the server's [addon policy](https://new.catseyexi.com/addon-policy) before you use it.

A free, complete interface for Final Fantasy XI on **CatsEyeXI** (VanaCore client). It draws your bars, party, target, map, chat and damage, and restyles the game's own menus to match.

**[See the website](https://padadoxical.github.io/OmniUi/)** · **[Download the beta](https://github.com/padadoxical/OmniUi/archive/refs/heads/main.zip)**

![The whole interface](docs/img/screen.jpg)

## New in 0.9.55

- **Magic burst in your theme's color:** The MAGIC BURST! callout is all red in Pearl and all green in Chad.
- **DirectX 12 in the setup:** OmniUI's menus need the game to run on DirectX 12. The setup now checks for it, right after the theme, and can turn it on. With DirectX 12 running already, the page does not show.
- **Away screen in Chad and Pearl:** The game shows through the middle now, as it does in Omni, so you can see you are still in it. The faint square around the characters is gone.
- **No update card in a fight:** The update card and its chat line wait until nobody in your party has fought for 20 seconds. Healers and mages who never draw a weapon saw it in the middle of a fight.
- **Unity and Records of Eminence pages:** Long objective names came in thick letters on a dark patch, and the picked one had no name at all. They are in OmniUI's letters now.
- **Magic burst callout:** MAGIC BURST! slams in big, beats twice and is gone, with your damage and the spell under it. Size and place are yours in /omni edit. If one does not show, /omni burst says why.
- **Import brings everything:** A few switches that were off on the other character stayed off after an import, the zone screens among them. Every setting now ends up the same as where it came from.
- **Zone names in Chad and Pearl:** The picture behind the name is an outline of crystals or mushrooms now, with no box, so the name stands out.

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
3. In the launcher, edit your game account, set **Renderer** to **DirectX 12** and press **Save Changes**. OmniUI's menus need it. If the game is open, close it all the way and start it again. Each account has its own, so do this for every one you play on.
4. In game, type `/addon load omniui ashita` and press **Install**. Then pick your theme, your bars and how far the theme goes.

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
