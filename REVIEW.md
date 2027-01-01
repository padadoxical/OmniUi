# OmniUI 1.0.0: for reviewers

OmniUI is an interface addon for CatsEyeXI on the VanaCore client. It draws the HUD (bars, party, target, map, chat, damage meter) and restyles the game's own menus. This page lists everything it sends, reads, writes and downloads, with the place in the code.

- **Source:** the [`omniui`](omniui) folder of this repository. It is plain Lua, with no DLL, no EXE and nothing packed or hidden.
- **Files that run first:** `omniui/omniui.lua`. Packets in: the `packet_in` handler in the same file.
- **Client:** VanaCore only. Without it the addon prints one line and stops.
- **License and credits:** [`omniui/LICENSE`](omniui/LICENSE) and [`omniui/NOTICE`](omniui/NOTICE).

## In short

| Question | Answer |
|---|---|
| Does it play while you are away? | No. Nothing is cast, used, attacked, moved or traded without a click or a key press. |
| Does it act on game events by itself? | No. Alerts such as the magic burst callout only draw on screen. |
| Does it skip a server rule (recast, range, zone, rate)? | No. |
| Does it show hidden players or GMs? | No. Other players are never put on the map. Monsters get a name plate or a dot only when the game is showing them. |
| Does it show more than the game's own screen? | Yes: cooldowns, distance, party HP/MP/TP, an enmity estimate, skillchain and magic burst hints, gathering points near you and monster data from catseyexi.com. |

We read that as **T1 (Sanctioned Active)** in the [addon policy](https://catseyexi.com/addon-policy), the tier of the full interfaces and button bars already on the approved list: yunaui, xiui, tcrossbar and ashitabars. The look and the information on screen are T0 and T2 on their own. What makes it T1 is that buttons send the player's own macros and a few menu choices, one per press. The tier is yours to decide.

## What it sends to the server

Three packets, each from one click:

| Packet | When | Where |
|---|---|---|
| `0x0F1` | You right-click one of your own status icons to cancel it | `omnihud.lua`, `H.cancel` |
| `0x041` / `0x042` | You click Lot or Pass on an item in the treasure pool | `omnipages.lua`, `C.loot_act` |
| `0x033` | You click Accept or Decline on a trade request | `omnipages.lua`, `C.trade_answer` |

Commands, through the game's own command line:

| Command | When | Where |
|---|---|---|
| Lines of your own macros | You press an action bar button. They go out one by one and keep your `<wait>` times. A new macro replaces the one running | `omnipages.lua`, `C.mb_play`, `C.mb_line_out` |
| `/target`, `/ta` | You click a name in the party, alliance or enemy list | `omnihud.lua`, `omniparty.lua` |
| Chat lines with the damage list | You pick a channel to report to. One line every 1.2 seconds | `dps.lua`, `send_chat_queue` |
| `/addon ...` | You press Install, reload or a theme button | `omniinstall.lua`, `omnipages.lua`, `omnilooks.lua` |
| `/bes off` | Once, if VanaMaps is loaded, so two monster cards do not show | `omnimob.lua` |

**The HotBar and CrossBar are the same thing with more keys.** Up to 20 buttons are the macros on the game's open page. The bars have more places than that, so the rest are extra buttons kept in OmniUI's settings: a name and up to 6 lines, the same size as a game macro. Both kinds run through the same code (`omnikeys.lua`, `X.press`): one press plays one macro once. Nothing repeats, and nothing is chosen for the player. Keys are bound through VanaCore's own key binds.

Choices made with the mouse in a restyled menu go to the game through VanaCore's `vana.gameui.press`.

## What it changes in the game's memory

Only how things are drawn, and it is put back when the addon is turned off or unloaded:

- hides the game's own HUD parts that OmniUI draws itself: chat log, compass, status icons and similar (`omnichat.lua`, `omnihud_map.lua`)
- hides the game's name over your target while OmniUI shows one (`omnipages.lua`, `C.hide_tname`)
- recolors the pictures the game frames its windows with (`windowskin.lua`)

Editing a macro in OmniUI calls the game's own macro functions, which save it in the game's macro file (`omnipages.lua`, `C.mb_write`).

## What it contacts

| Address | Why | What is sent |
|---|---|---|
| `api.github.com`, `raw.githubusercontent.com` | Looks for a new version of OmniUI and downloads it | Nothing about the player |
| `catseyexi.com/api/mob/spawn/<id>` | The monster card's level, behavior and drops | The id of the monster you target |

Nothing about the player, their chat or their fights is uploaded anywhere.

## Updates

OmniUI looks for a new release and shows a card. It installs only after the player presses the button, and not during a fight. It can be turned off in `/omni`, General, Updates. Downloaded Lua is checked to be whole before it replaces anything, and the version before it can be brought back (`omniupdate.lua`).

For the launcher's list this means the entry needs `"self_update": true`.

## What it writes on the PC

- its own settings, in the client's normal addon settings folder
- its own folder: saved setups, added pictures, monster data, a log when you ask for one
- Party Finder's theme file, only if the player turns that look on (`omnilooks.lua`)
- VanaCore's settings for the renderer and DLSS, only when the player presses that button (`omnihud_setup.lua`)
- VanaCore's own switch for hiding name plates, while OmniUI's name plates are on, and put back when they are turned off (`omniheads.lua`)

Everything else it asks of VanaCore is held for the session only (`vana.config.hold`) and never saved

An imported setup is read as plain data in an empty environment, so nothing in it can call a function (`omnishare.lua`, `LAYOUT.share_read`).

## Packaging

- Runs from `addons\ashita\omniui`, which is where players have it now. It has the startup code for `addons\vanacore\omniui` too (`native.lua`), but that folder has not been tried in game with this version.
- About 3,900 files and 190 MB unpacked, all `.lua`, `.png`, `.mp3`, `.wav`, `.ttf`, `.otf`, `.txt` and `.md`, plus LICENSE and NOTICE.
- `tools/vcaddon/pack.py` from cexi-addons packs it as it is.
- Each release has one file, `OmniUI.zip`, with the `omniui` folder in it.

## Try it

1. Set the renderer to DirectX 12 in the launcher (OmniUI's menus need it).
2. Copy `omniui` into `catseyexi-client\Vanacore\addons\ashita`.
3. Type `/addon load omniui ashita` and press Install.
4. `/omni` opens the settings, `/omni edit` moves things, and `/addon unload omniui` removes it all from the screen.
