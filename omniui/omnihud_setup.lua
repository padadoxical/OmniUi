-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2027-01-01; see NOTICE and README.md
-- omnihud_setup.lua : the installer, Edit layout and the /omni window: their steps and pages, and what is drawn each frame
-- A part of omnihud.lua, which runs it and hands it H (everything it makes goes there) and T (the drawing they share).
local H, T = ...;
local E, O, C, cfg, imgui, DL, U4;
T.late[#T.late + 1] = function(t) E, O, C, cfg, imgui, DL, U4 = t.E, t.O, t.C, t.cfg, t.imgui, t.DL, t.U4; end
local floor, max, min = math.floor, math.max, math.min;
local WH, GREY, SOFT, clamp, bar, two, window, press, tag = T.WH, T.GREY, T.SOFT, T.clamp, T.bar, T.two, T.window, T.press, T.tag;

------------------------------------------------------------------ joined to the rest
-- the first time: every piece in turn, lit up, to place and size and set (/omni setup brings it back)
function H.arrange(k)                                                -- (every piece to OmniUI's own place, at one size)
    local cg = cfg();
    local SW, SH = E.screen();
    cg.scale = floor(k * max(0.8, SH / 1080) * 100 + 0.5) / 100;
    cg.tip_at = 'menu';
    for _, key in ipairs({ 'tip', 'tipi', 'mobc', 'got', 'fx', 'strip', 'target', 'sub', 'cast', 'timer', 'mobt', 'pet', 'sc', 'oy', 'ot', 'oc', 'party', 'alliance', 'ally2', 'enemy', 'loot', 'vf', 'bu', 'gms', 'gmi', 'gmc', 'map', 'ob1', 'ob2', 'ox0', 'ox1', 'ox2', 'ox3', 'ox4', 'ox5', 'ox6', 'omm' }) do cg[key .. '_x'], cg[key .. '_y'] = -1, -1; end   -- (-1: each finds its place)
    for _, key in ipairs({ 'mobc_size', 'fx_size', 'oy_size', 'ot_size', 'oc_size', 'ow_size', 'party_scale', 'ally1_scale', 'ally2_scale', 'enemy_scale', 'loot_scale', 'vf_size', 'bu_size', 'ob1_size', 'ob2_size', 'ox0_size', 'ox1_size', 'ox2_size', 'ox3_size', 'ox4_size', 'ox5_size', 'ox6_size', 'om_size', 'target_scale', 'sub_scale', 'cast_scale', 'timers_scale', 'pet_scale', 'sc_size' }) do cg[key] = 1.0; end
    cg.target_w = 520;
    cg.om_x, cg.om_y = floor(SW - 440 * cg.scale), floor(SH - 320 * cg.scale);
    cg.party_up, cg.ally_anchor = false, false;
end
local KEEP = { 'scale', 'party_up', 'ally_anchor', 'tip_at', 'tip_size' };                  -- (what the OmniUI layout changes: kept, so "Keep my places" puts it back)
for _, q in ipairs({ 'tip', 'tipi', 'mobc', 'got', 'fx', 'strip', 'target', 'sub', 'cast', 'timer', 'mobt', 'pet', 'sc', 'oy', 'ot', 'oc', 'party', 'alliance', 'ally2', 'enemy', 'loot', 'vf', 'bu', 'gms', 'gmi', 'gmc', 'map', 'ob1', 'ob2', 'ox0', 'ox1', 'ox2', 'ox3', 'ox4', 'ox5', 'ox6', 'om', 'omm' }) do KEEP[#KEEP + 1] = q .. '_x'; KEEP[#KEEP + 1] = q .. '_y'; end
for _, q in ipairs({ 'mobc_size', 'fx_size', 'oy_size', 'ot_size', 'oc_size', 'ow_size', 'party_scale', 'ally1_scale', 'ally2_scale', 'enemy_scale', 'loot_scale', 'vf_size', 'bu_size', 'ob1_size', 'ob2_size', 'ox0_size', 'ox1_size', 'ox2_size', 'ox3_size', 'ox4_size', 'ox5_size', 'ox6_size', 'om_size', 'target_scale', 'sub_scale', 'cast_scale', 'timers_scale', 'pet_scale', 'sc_size', 'target_w' }) do KEEP[#KEEP + 1] = q; end
local function base() local _, SH = E.screen(); return max(0.8, SH / 1080); end
local function overall(v)                                            -- (Small / Normal / Large, for this screen)
    local cg = cfg();
    if cg.os_places == 'mine' then cg.scale = floor(v * base() * 100 + 0.5) / 100; else H.arrange(v); end
end
-- Every step: the piece it lights up, what to know about it, and its settings. Rows: { 'pick', words, setting, choices },
-- { 'on', words, setting }, { 'num', words, setting, least, most, step, how it's written }.
H.STEPS = {
    { 'Pick your theme', nil, "Welcome to OmniUI. This takes you through everything once, from the look to every piece on your screen. First, your theme: frames, menus, bars, chat, zone names and the away screen all follow it.", {}, 'Themes', "Three looks for everything: frames, menus, bars, chat, zone names and the away screen. Click one and all of it changes at once. You can switch any time.", look = 'themes', wide = 980 },
    { 'DirectX 12', nil, "OmniUI's menus need the game to run on DirectX 12, and this game client is not on it. The bars, frames and map work without it, but the game's own menus stay. Turn it on here, finish the setup, then close the game all the way and start it again.",
        { { 'gfx', 'DirectX 12' }, { 'room', '' } }, on = function() return H.gfx_now() ~= nil; end },
    { 'Pick your bars', nil, "How do you play? Pick a layout and the others hide. The macros on it are your own Ctrl and Alt macros, the same on all three, so you can change your mind any time. To pick keys for the HotBar later, type /omni keys.", {}, look = 'bars', wide = 980 },
    { 'Extend your theme', nil, "Your theme can reach the game's own windows and your VanaCore apps too. It is up to you: only what you pick here changes. The pictures show how each one looks now. Click one to change it, and click again to go back.", {}, 'Menus and apps', "How far your theme goes: the game's own windows, and the VanaCore apps that can wear it. The pictures show how each one looks now. Click one to change it.", look = 'reach', wide = 980 },
    { 'Your layout', nil, "Now what is on your screen. Pick where to start from and how big. After this every piece lights up in turn, the chat first, so you can move it, size it and choose what it shows. Finish now keeps everything as it is.",
        { { 'pick', 'Start from', 'os_places', { { 'OmniUI layout', 'omni' }, { 'As it is now', 'mine' } }, function(v) local cg = cfg(); if v == 'mine' then for _, q in ipairs(KEEP) do if H.old then cg[q] = H.old[q]; end end else H.arrange(cg.os_all or 1.0); end end },
          { 'pick', 'Overall size', 'os_all', { { 'Small', 0.85 }, { 'Normal', 1.0 }, { 'Large', 1.2 } }, overall },
          { 'pick', 'Highlights', 'ob_tint', { { 'Theme color', 'orange' }, { 'My job color', 'job' }, { 'My own', 'own' } } }, { 'hue', 'Your own color', 'ob_hue' }, { 'pick', 'Corners', 'corners', { { 'Rounded', 'round' }, { 'Square', 'square' } } } } },
    { 'DLSS 5', nil, "NVIDIA's DLSS 5 redraws the light and surfaces of the 3D world as you play. It needs an RTX 50 card, and NVIDIA's own file in VanaCore's dlss folder. This is VanaCore's own switch, the same one as in /vana. Leave it if you are not sure.",
        { { 'dlss', 'DLSS 5' }, { 'room', '' } }, on = function() return not H.dlss_was; end },
    { 'Your controller', nil, "The CrossBar shows the buttons of the controller in your hands. If these are not the ones on yours, pick it here. You can change it any time under Action bars, Configuration.",
        { { 'pick', 'Controller', 'ox0_type', { { 'Detect it', 'auto' }, { 'Xbox', 'xbox' }, { 'PlayStation', 'ps' } } }, { 'pad', 'Your buttons' } }, on = function() return O.X ~= nil and O.X.cross_on(); end },
    { 'Moving things', { 'oy_x' }, "Try it on your health bar. Drag it anywhere: lines show when it lines up with another piece, and it snaps to them. To resize it, drag the three little lines at its bottom right corner. This works the same way for every piece.",
        { { 'on', 'Show your bars', 'omni_you' }, { 'num', 'Size', 'oy_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Thickness', 'oy_thick', 0.5, 2.0, 0.1, '%.1fx' } }, 'Health', "Your health bar, with your name and jobs." },
    { 'Your TP', { 'ot_x' }, "TP has its own bar so you can put it where your eyes are in a fight. It turns gold at 1000, when a weapon skill is ready. Your MP is the blue bar right under it, and it hides on jobs with no MP.",
        { { 'num', 'Size', 'ot_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Thickness', 'ot_thick', 0.5, 2.0, 0.1, '%.1fx' } } },
    { 'Your effects', { 'fx_x' }, "Everything on you, good and bad, with the time left under each one. It takes the place of the game's own icons. One that is nearly gone fades in and out. Point at one for its name, right-click it to cancel it.",
        { { 'on', 'Show', 'omni_effects' }, { 'num', 'Size', 'fx_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Icons in a row', 'fx_cols', 2, 32, 1, '%.0f' } }, look = 'fx' },
    { 'Action bars', { 'ob1_x', 'ob2_x' }, "Your Ctrl and Alt macros, one bar each. Pick a shape, then drag single buttons to make it your own: a button dropped on another swaps with it. Drag the word Ctrl or Alt to move that whole bar.",
        { { 'pick', 'Shape', 'ob_layout', { { 'Two rows', 'rows' }, { '4 wide', 'blocks' }, { '5 wide', 'five' }, { 'Columns', 'tall' } }, function(v) O.preset(v); end },
          { 'num', 'Ctrl size', 'ob1_size', 0.4, 2.5, 0.05, '%.2fx' }, { 'num', 'Alt size', 'ob2_size', 0.4, 2.5, 0.05, '%.2fx' }, { 'num', 'Space between', 'ob_gap', 0, 30, 1, '%.0f' } }, on = function() return cfg().ob_use ~= false; end },
    { 'Action buttons', { 'ob1_x', 'ob2_x', 'ox1_x', 'ox2_x', 'ox0_x' }, "What each button shows. To choose pictures or edit macros, open /omni and go to Action bars, or right-click a button on the bar.",
        { { 'on', 'Macro names', 'ob_names' }, { 'on', 'Key numbers', 'ob_keys' }, { 'on', 'Empty buttons', 'ob_empty' }, { 'on', 'Ctrl and Alt words', 'ob_label' },
          { 'pick', 'Ability pictures', 'ob_pic', { { 'Job icon', 'job' }, { 'Buff icon', 'buff' } } }, { 'on', "Use this page for the game's Edit Macro", 'ob_medit' } } },
    { 'Party', { 'party_x' }, "A small card for everyone in your party, in their job's color, with MP and TP underneath. Click a card to target that person. The names here are pretend ones, so you can place it while alone.",
        { { 'on', 'Show', 'party' }, { 'num', 'Size', 'party_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'party_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'on', 'Buffs beside each card', 'op_buffs' }, { 'on', 'OmniUI effect icons', 'omni_fx' }, { 'num', 'Fades past (yalms)', 'party_range', 5, 50, 1, '%.0f' } } },
    { 'Alliance', { 'alliance_x', 'ally2_x' }, "The two other parties, as tiles. Each tile fills with that person's health in their job's color. It gets a red edge when they are low and goes dark when they are down.",
        { { 'on', 'Show', 'alliance' }, { 'num', 'Alliance 1 size', 'ally1_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Alliance 2 size', 'ally2_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'ally_thick', 0.9, 2.0, 0.1, '%.1fx' } } },
    { 'Target', { 'target_x' }, "Who you have targeted, facing your own bar. Under it: how far, its level, what makes it attack, what it is casting, and every debuff on it with the time left.",
        { { 'on', 'Show', 'target' }, { 'num', 'Size', 'target_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'target_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'num', 'Length', 'target_w', 160, 700, 10, '%.0f' }, { 'num', 'Debuff icon size', 'target_buff_scale', 0.6, 2.5, 0.05, '%.2fx' }, { 'on', 'Marker over your target', 'tarrow' }, { 'on', 'Level and how it aggros', 'mob_info' } } },
    { "Target's target", { 'sub_x' }, "Who your target is looking at or fighting. It also shows who you are choosing when a macro asks you to pick someone.",
        { { 'on', 'Show', 'subtarget' }, { 'num', 'Size', 'sub_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'sub_thick', 0.8, 2.0, 0.1, '%.1fx' } } },
    { 'Menu tooltip', { 'tip_x', 'tipi_x' }, "What the game says about the choice you are on, and the card for an item you point at. They sit beside the menu. If they are in the way, drag them anywhere and they stay there.",
        { { 'on', 'Show', 'omni_tip' }, { 'pick', 'Where', 'tip_at', { { 'Beside the menu', 'menu' }, { 'Where I put it', 'mine' } }, function(v)
              local cg = cfg(); local SW, SH = E.screen();
              if v == 'mine' then for q, f in pairs(H.TIP_HOME) do if (tonumber(cg[q .. '_x']) or -1) < 0 then local x, y = f(SW, SH); cg[q .. '_x'], cg[q .. '_y'] = floor(x), floor(y); end end end
          end }, { 'num', 'Size', 'tip_size', 0.5, 2.5, 0.05, '%.2fx' } }, look = 'tip' },
    { 'Monster card', { 'mobc_x' }, "Target a monster while you are not fighting and this card tells you how tough it is, whether it attacks on its own, and what it drops. It goes away when you draw your weapon. The names and chances come from catseyexi.com.",
        { { 'on', 'Show', 'omni_mob' }, { 'num', 'Size', 'mobc_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Drops shown', 'mobc_rows', 3, 30, 1, '%.0f' }, { 'on', 'Show its drops', 'mobc_drops' }, { 'on', 'Keep it in a fight', 'mobc_fight' }, { 'on', 'Level and colors in /check', 'chk_color' } } },
    { 'Skillchains', { 'sc_x' }, "When a weapon skill opens a skillchain, this shows when to follow it, which of your weapon skills chain and into what, and then the elements to magic burst with.",
        { { 'on', 'Show', 'fight_info' }, { 'num', 'Size', 'sc_size', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Background', 'sc_dark', 0, 1, 0.05, '%.2f' } } },
    { 'Enemy list', { 'enemy_x' }, "Everything fighting your party. It says ON YOU when a monster is attacking you, and shows what has landed on it with the time left. Click one to target it.",
        { { 'on', 'Show', 'enemylist' }, { 'num', 'Size', 'enemy_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'enemy_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'num', 'Most shown', 'enemy_max', 1, 20, 1, '%.0f' } } },
    { 'Cast bar', { 'cast_x' }, "The spell or item you are using, over a bar that fills up.",
        { { 'on', 'Show', 'castbar' }, { 'num', 'Size', 'cast_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Length', 'cast_w', 120, 900, 10, '%.0f' }, { 'num', 'Thickness', 'cast_h', 1, 20, 1, '%.0f' } } },
    { 'Compass', { 'oc_x' }, "One line in place of the game's compass. Turn your camera now: N should come to the middle when you look north. OmniUI checks this by itself as you run around. If left and right are still swapped, press Swap.",
        { { 'on', 'Show', 'omni_compass' }, { 'num', 'Size', 'oc_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Follows', 'oc_look', { { 'Camera', 'camera' }, { 'Character', 'me' } } }, { 'on', 'Party on the line', 'oc_party' }, { 'on', 'Time and square', 'oc_place' },
          { 'do', 'Left and right', 'Swap', function() local cg = cfg(); cg.oc_auto = false; cg.oc_sign = ({ 2, 1, 4, 3 })[tonumber(cg.oc_sign) or 1] or 1; end } } },
    { 'Minimap', { 'map_x' }, "You are in the middle and the light wedge is where your camera looks. Under it are your jobs and, out of a fight, your sparks, Unity accolades and gil. In Dynamis it shows which time extensions you have. In its corner is how many bag slots are open. Roll the mouse wheel over it to zoom.",
        { { 'on', 'Show', 'minimap' }, { 'num', 'Size', 'ow_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Picture', 'ow_look', { { 'Painted', 'paint' }, { "In game", 'game' } } }, { 'num', 'Shows this much', 'map_zoom', 16, 256, 4, '%.0f' }, { 'pick', 'You on the map', 'ow_me', { { 'Mandy', 'mandy' }, { 'Arrow', 'arrow' } } }, { 'on', 'Camera wedge', 'ow_cone' }, { 'on', 'Sparks, accolades, gil', 'ow_points' }, { 'on', 'Dynamis time extensions', 'ow_dyn' } } },
    { 'On the map', { 'map_x' }, "What is marked on the minimap.",
        { { 'on', 'Monsters', 'map_mobs' }, { 'on', 'People to talk to', 'map_npcs', true }, { 'on', 'Gathering points', 'map_gp' }, { 'on', 'Home Points and guides', 'map_hpsg' }, { 'on', 'Zone exits', 'map_exits' } } },
    { 'Treasure', { 'loot_x', 'got_x' }, "When something drops it shows here with the time left, who is winning, and Lot and Pass buttons. The second card pops up when you win something, with your roll. The small - button folds it away until you need it.",
        { { 'on', 'Show', 'loot_win' }, { 'num', 'Size', 'loot_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'on', 'Sound when you win', 'loot_voice' } } },
    { 'Damage meter', { 'om_x' }, "Your party's damage, in job colors. Click a name to see what it is made of. Its - button folds it to the top three, and that small one can be moved too.",
        { { 'num', 'Size', 'om_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Players shown', 'om_rows', 1, 18, 1, '%.0f' }, { 'num', 'Background', 'om_dark', 0, 1, 0.05, '%.2f' }, { 'on', 'Damage a second', 'om_dps', true } } },
    { 'Chat', { 'chat_x', 'chat2_x' }, "Whatever is lit up can be moved: drag it where you want it. Drag the chat to move it, and drag the small corner at its top right to resize it. Combat text can have its own tab, kept out of All, or a second window beside the chat.",
        { { 'on', 'Show', 'chat' }, { 'on', "Hide the game's chat", 'hide_game_chat' }, { 'pick', 'Combat text', 'chat_combat', { { 'Own tab', 'tab' }, { 'Own window', 'window' }, { 'In All', 'all' } }, function(v) cfg().chat_split = v == 'window'; if v ~= 'tab' and tonumber(cfg().chat_tab) == C.CHAT_COMBAT then cfg().chat_tab = 1; end end }, { 'on', 'Always show the tabs', 'chat_tabs_always', true }, { 'on', 'Timestamps', 'chat_time', true }, { 'num', 'Text size', 'chat_size', 10, 32, 1, '%.0f' }, { 'num', 'Lines stay for (s)', 'chat_hold', 3, 60, 1, '%.0f' } } },
    { 'Timers', { 'timer_x' }, "Your ability and spell recasts, shortest first. It can also count down the debuffs you put on your target, so you know when to put them on again.",
        { { 'on', 'Show', 'timers' }, { 'num', 'Size', 'timers_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'timers_thick', 0.8, 2.0, 0.1, '%.1fx' }, { 'num', 'Most shown', 'timers_max', 1, 20, 1, '%.0f' }, { 'on', 'Abilities', 'timers_abils' }, { 'on', 'Spells', 'timers_spells' }, { 'on', 'Debuffs on your target', 'timers_mob', true } } },
    { 'Pet', { 'pet_x' }, "Your avatar, wyvern, automaton or beast, with its timers and what it is fighting. It only shows while you have one out.",
        { { 'on', 'Show', 'petbar' }, { 'num', 'Size', 'pet_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'pet_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'on', 'Ability timers', 'pet_recasts' }, { 'on', 'What it is fighting', 'pet_target' } } },
    { 'Gear strip', { 'strip_x' }, "The gear you are wearing. A piece that changes lights up in orange, so you can see a gear swap went through.",
        { { 'on', 'Show', 'strip_show' }, { 'pick', 'Rows', 'strip_cols', { { '1 row', 16 }, { '2 rows', 8 }, { '4 rows', 4 } } }, { 'num', 'Icon size', 'strip_icon', 16, 48, 1, '%.0f' }, { 'on', 'Only on a gear change', 'strip_swap_only', true } } },
    { 'Game menus', nil, "The next steps change things that are not OmniUI's own. Click a picture to have that look: it changes right away, and you can switch back any time. First, the game's menus and windows.",
        { { 'num', 'Menu size', 'gm_scale', 0.6, 2.0, 0.05, '%.2fx' } }, look = 'menus' },
    { 'Game letters', nil, "The letters in the game's own windows, such as Status and Equipment.", {}, look = 'text' },
    { 'Changing zone', nil, "What you see while a new zone loads, and the zone's name as you arrive. Type /omni zone to watch it any time.",
        { { 'on', 'Loading screen', 'omni_load' }, { 'on', 'Zone name when you arrive', 'omni_zone' } }, look = 'zone' },
    { 'Party Finder', nil, "Party Finder is a separate add-on. If you like, it can match: its colors, and its picture. This uses its own theme setting, and going back brings your old theme back.", {}, look = 'pf' },
    { 'All set', nil, "That is everything. Go back to any step with the marks along the top. Later on, /omni opens all the settings, /omni edit moves things, and Run installer, at the top of /omni, brings this back.",
        { { 'on', 'Lock everything in place', 'locked', true } }, logo = true },
};
-- (after the installer: what you look at most first, the chat, your health, your party and who you fight; then the rest as it stands)
do
    local first, by, new, used = { 'DLSS 5', 'Your controller', 'Chat', 'Moving things', 'Your TP', 'Party', 'Target', "Target's target", 'Action bars', 'Action buttons', 'Your effects', 'Minimap', 'Enemy list', 'Cast bar', 'Timers' }, {}, {}, {};
    for i, s in ipairs(H.STEPS) do by[s[1]] = s; if i <= 5 then new[i] = s; used[s] = true; end end
    for _, n in ipairs(first) do new[#new + 1] = by[n]; used[by[n]] = true; end
    for _, s in ipairs(H.STEPS) do if not used[s] then new[#new + 1] = s; end end
    H.STEPS = new;
end
for _, s in ipairs(H.STEPS) do if s[1] == 'Game menus' or s[1] == 'Game letters' or s[1] == 'Changing zone' or s[1] == 'Party Finder' then s.skip = true; end end   -- (picked already, with Extend your theme; they are pages of /omni)
local function shown_step(s) return not s.skip and (s.on == nil or s.on()) and true or false; end
function H.step_from(n, d)                                           -- (the next one to show that way; nil: none)
    local q = n + d;
    while H.STEPS[q] and not shown_step(H.STEPS[q]) do q = q + d; end
    return H.STEPS[q] and q or nil;
end
H.INSTALL = 5;                                                       -- (the first five are the installer: theme, DirectX 12, bars, how far it goes, done)
local function wrap(px, str, room)
    local out, line = {}, '';
    for word in str:gmatch('%S+') do
        local t = line == '' and word or (line .. ' ' .. word);
        if line ~= '' and O.width('omni', px, t) > room then out[#out + 1] = line; line = word; else line = t; end
    end
    out[#out + 1] = line;
    return out;
end
H.wrap = wrap;
local function set(row, v) cfg()[row[3]] = v; if row[1] == 'pick' and row[5] then row[5](v); end H.dirty = os.clock(); end
local front;
local ART = 1280 / 697;                                               -- (the user's own art: the moon over the ruins)
local function card(dl, x, y, W, HH, low)                                 -- (the ground of the settings, the setup and the editor)
    local t = E.tex('omni_bg.png');
    OMNI_ROUND.begin(x, y, x + W, y + HH, 14);
    DL.RF(dl, x, y, x + W, y + HH, U4(0.022, 0.051, 0.098, 1), 0);
    if t then
        local a, u0, u1, v1 = W / HH, 0, 1, 1;
        if a < ART then u1 = min(1, 0.72 + a / ART / 2); u0 = u1 - a / ART; else v1 = ART / a; end
        local v0 = 0; if low then v0, v1 = 0.42, 1; end
        -- (a narrow one: the part with the moon)
        DL.I(dl, t.ptr, x, y, x + W, y + HH, u0, v0, u1, v1, U4(1, 1, 1, 1));
        local pl = OMNI_THEME and OMNI_THEME.id == 'pearl';          -- (Pearl's light washes cover far more than the dark ones: thin, or her forest is gone)
        local p, q = U4(0.023, 0.052, 0.099, pl and 0.06 or 0.30), U4(0.023, 0.052, 0.099, pl and 0.20 or 0.62);
        DL.RFM(dl, x, y, x + W, y + HH * 0.42, p, p, q, q); DL.RF(dl, x, y + HH * 0.42, x + W, y + HH, q, 0);   -- (darker behind the words)
    end
    DL.R(dl, x, y, x + W, y + HH, U4(0, 0, 0, 1), 0, 0, 1);
    OMNI_ROUND.done();
    local g, L, w = 7, 26, 4;                                        -- (its frame: orange corners, thin lines fading out between them)
    local x0, y0, x1, y1 = x + g, y + g, x + W - g, y + HH - g;
    local o, s0, s1 = U4(1, 0.50, 0.03, 1), U4(0.75, 0.80, 0.88, 0.45), U4(0.75, 0.80, 0.88, 0);
    for _, yy in ipairs({ y0, y1 - 1 }) do
        DL.RFM(dl, x0 + L, yy, x0 + W * 0.28, yy + 1, s0, s1, s1, s0); DL.RFM(dl, x1 - W * 0.28, yy, x1 - L, yy + 1, s1, s0, s0, s1);
    end
    for _, xx in ipairs({ x0, x1 - 1 }) do
        DL.RFM(dl, xx, y0 + L, xx + 1, y0 + HH * 0.32, s0, s0, s1, s1); DL.RFM(dl, xx, y1 - HH * 0.32, xx + 1, y1 - L, s1, s1, s0, s0);
    end
    OMNI_ROUND.corners(DL, dl, x0, y0, x1, y1, L, w, o);
end
local function num_row(dl, row, id, x, y, w, k)                      -- (- a bar to drag +)
    local v = tonumber(cfg()[row[3]]) or row[4];
    local lite, deep = O.job();
    local b = 28 * k;
    local function put(n) n = floor(n / row[6] + 0.5) * row[6]; n = max(row[4], min(row[5], n)); if n ~= v then set(row, n); v = n; end end
    H.nopad = true;                                                  -- (the controller has the whole row: left and right)
    if tag(dl, id .. 'less', x, y, b, b, '-', 1.25 * k) then put(v - row[6]); end
    if tag(dl, id .. 'more', x + w - b, y, b, b, '+', 1.25 * k) then put(v + row[6]); end
    H.nopad = nil;
    if H.incard and O.pad then local f = O.pad.item(id, 'slider', x, y, w, b); if f == 'left' then put(v - row[6]); elseif f == 'right' then put(v + row[6]); end end
    local bx, bw = x + b + 8 * k, w - 2 * b - 70 * k;
    imgui.SetCursorScreenPos({ bx - 4, y });
    imgui.InvisibleButton('##oh_' .. id .. 'bar', { bw + 8, b });
    if imgui.IsItemActive() then local mx = imgui.GetMousePos(); put(row[4] + clamp((mx - bx) / bw) * (row[5] - row[4])); end
    bar(dl, bx, y + b / 2 - 4 * k, bw, 8 * k, (v - row[4]) / (row[5] - row[4]), deep, lite);
    local kx = bx + bw * clamp((v - row[4]) / (row[5] - row[4]));
    DL.RF(dl, kx - 5 * k, y + 4 * k, kx + 5 * k, y + b - 4 * k, U4(0, 0, 0, 1), 0);
    DL.RF(dl, kx - 4 * k, y + 5 * k, kx + 4 * k, y + b - 5 * k, U4(1, 1, 1, 1), 0);
    O.words(dl, 'omni', 13 * k, row[7]:format(v), x + w - b - 27 * k, y + 6 * k, WH, 1, 0.5, 50 * k);
end
local function veil(fg, holes, W, HH)                                -- (all of the screen but the holes, darker)
    local ys = { 0, HH };
    for _, h in ipairs(holes) do ys[#ys + 1] = max(0, min(HH, h[2])); ys[#ys + 1] = max(0, min(HH, h[2] + h[4])); end
    table.sort(ys);
    local c = U4(0, 0, 0, 0.60);
    for i = 1, #ys - 1 do
        local a, b = ys[i], ys[i + 1];
        if b - a > 0.5 then
            local cut = {};
            for _, h in ipairs(holes) do if h[2] < b - 0.25 and h[2] + h[4] > a + 0.25 then cut[#cut + 1] = { h[1], h[1] + h[3] }; end end
            table.sort(cut, function(p, q) return p[1] < q[1]; end);
            local x = 0;
            for _, q in ipairs(cut) do if q[1] > x then DL.RF(fg, x, a, q[1], b, c, 0.01); end x = max(x, q[2]); end
            if x < W then DL.RF(fg, x, a, W, b, c, 0.01); end
        end
    end
end
local function over(a, b) local w, h = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1]), min(a[2] + a[4], b[2] + b[4]) - max(a[2], b[2]); return (w > 0 and h > 0) and w * h or 0; end
-- DLSS 5: VanaCore's own switch ([graphics] dlss5, the one in /vana), with what it needs said. Nothing is changed until it is pressed. It runs on
-- DLSS, so On turns that on too (and FSR off, as VanaCore's own DLSS switch does)
-- OmniUI's menus need VanaCore to draw the game (DirectX 12 or 11). Its own start is the game's DirectX 8, and it is kept by each
-- game client, so a setup brought over does not have it. Asked once for each character, and again when a setup is brought in
function H.gfx()                                                     -- -> nil: all is well. 'old': not on. 'set': picked, the game has to start again. 'fail': the game started with it picked, and it did not come up
    local ok, i = pcall(function() return vana.graphics.info(); end);
    if not ok or type(i) ~= 'table' or i.active ~= false then return nil; end
    local a, v = pcall(function() return vana.config.get('graphics', 'renderer'); end);
    v = a and tostring(v or ''):lower() or '';
    if v ~= 'd3d12' and v ~= 'd3d11' then return 'old'; end
    return (i.renderer == 'd3d12' or i.renderer == 'd3d11') and i.running ~= i.renderer and 'fail' or 'set';
end
function H.gfx_now()                                                 -- (looked at once a second, not every frame)
    local now = os.clock();
    if not H.gf or now - H.gf[2] > 1 or now < H.gf[2] then H.gf = { H.gfx(), now }; end
    return H.gf[1];
end
function H.gfx_set()
    local a, v = pcall(function() return vana.config.get('graphics', 'd3d12.unsupported'); end);
    local ok, r = pcall(function() return vana.config.set('graphics', 'renderer', a and tostring(v) == '1' and 'd3d11' or 'd3d12'); end);   -- (a PC that can't run 12: 11)
    return ok and r ~= false;
end
function H.gfx_card()                                                -- (-> true while it is up)
    local cg = cfg();
    if cg.gfx_asked == true or cg.game_menus == false then return false; end
    local st = H.gfx_now();
    if not st then return false; end
    local k = base();
    local SW, SH = E.screen();
    local W, go = floor(560 * k), nil;
    local t = st == 'fail' and "DirectX 12 is picked, but it did not start on this game client, so the game's own menus are shown. Close every game window and start this one first. If it stays like this, VanaCore's log says why: logs, vanacore.log."
        or st == 'set' and "DirectX 12 is picked, but this game window was started without it. Close the game and start it again, and OmniUI's menus take over. Until then you see the game's own."
        or "This game client is on the game's old DirectX. OmniUI can not hide the game's menus there, so you would see both at once. Turn on DirectX 12 and OmniUI's menus take over. It is VanaCore's own switch, the same one as in /vana, Graphics.";
    if H.gfx_bad then t = 'That did not work from here. Open /vana, Graphics, and set Renderer to DirectX 12. Then start the game again.'; end
    H.incard = true;
    front('gfx');
    window('OmniUI Graphics##omni_gfx', 'og_x', 'og_y', W, floor(232 * k), function() return floor((SW - W) / 2), floor((SH - 232 * k) * 0.4); end, function(dl, x, y)
        card(dl, x, y, W, floor(232 * k));
        two(dl, 36 * k, st == 'fail' and 'DIRECTX 12' or st == 'set' and 'START AGAIN' or 'ONE MORE THING', x + 26 * k, y + 20 * k, (O.job()), 1);
        for i, l in ipairs(wrap(14 * k, t, W - 52 * k)) do O.words(dl, 'omni', 14 * k, l, x + 26 * k, y + 66 * k + (i - 1) * 20 * k, SOFT, 1, 0); end
        local by = y + 178 * k;
        if st ~= 'old' or H.gfx_bad then if tag(dl, 'gf_ok', x + W - 166 * k, by, 140 * k, 36 * k, 'OK', 1.15 * k, true) then go = 'no'; end
        else
            if tag(dl, 'gf_no', x + 26 * k, by, 130 * k, 36 * k, 'Not now', 1.1 * k) then go = 'no'; end
            if tag(dl, 'gf_yes', x + W - 246 * k, by, 220 * k, 36 * k, 'Turn on DirectX 12', 1.15 * k, true) then go = 'yes'; end
        end
    end, true);
    H.incard = false;
    if go == 'yes' then H.gfx_bad = not H.gfx_set() or nil; H.gf = nil; if not H.gfx_bad and H.gfx() ~= 'set' then H.gfx_bad = true; end
    elseif go == 'no' then cg.gfx_asked = true; E.save(); end
    return true;
end
function H.dlss()                                                    -- -> can it run here, is it on, what to say
    local V = rawget(_G, 'vana');
    if not (V and V.config and V.config.get and V.graphics and V.graphics.info) then return false, false, 'This VanaCore does not have it.'; end
    local ok, i = pcall(V.graphics.info);
    if not ok or type(i) ~= 'table' then return false, false, 'VanaCore has not said yet if it can run.'; end
    local function get(q) local a, v = pcall(V.config.get, 'graphics', q); return a and tostring(v or ''):lower() or ''; end
    if i.running and i.running ~= 'd3d12' then return false, false, 'Not available: the game has to run in DirectX 12 (/vana, Graphics).'; end
    if i.dlss5 == false then
        local why = tostring(i.dlss5_why or ''); if why == '' then why = 'it can not run on this PC'; end
        return false, false, 'Not available: ' .. why:gsub('%.$', '') .. '.';
    end
    if i.dlss_card == false then return false, false, 'Not available: it needs an NVIDIA RTX 50 card.'; end
    local base = get('dlss'); base = base ~= '' and base ~= 'off' and base ~= '0';
    local on = base and (tonumber(get('dlss5')) or 0) ~= 0;
    return true, on, on and 'It is on already.' or base and 'Ready. DLSS is on already, so On starts only DLSS 5.' or 'Ready. On turns DLSS on with it, and FSR off.', base;
end
function H.dlss_set(on)
    local can, is, _, base = H.dlss();
    if not can then return false; end
    if is == (on == true) then return true; end                      -- (so already: nothing is written, nothing starts again)
    local function put(q, v) return pcall(vana.config.set, 'graphics', q, v); end
    if on and not base then put('fsr', 'off'); put('dlss', 'on'); end
    return put('dlss5', on and '1' or '0');
end
function H.setrows(dl, list_, pre, x, y, W, k, lab)                  -- (a piece's settings, one under the other)
    local cg = cfg();
    local cx, cw = x + (lab or 188) * k, W - (lab or 188) * k;
    for i, row in ipairs(list_) do
        local yy = y + (i - 1) * floor(min(40 * k, H.pitch or 40 * k));
        O.words(dl, 'omni', 14.5 * k, row[2], x, yy + 5 * k, WH, 1, 0, ((lab or 188) - 8) * k);
        local id = pre .. i;
        if row[1] == 'num' then num_row(dl, row, id, cx, yy, cw, k);
        elseif row[1] == 'hue' then                                  -- (a strip of colours; a click makes it yours)
            local n = 18;
            local cwd = floor(min(cw, 430 * k) / n);
            for j = 1, n do
                local c = O.hue(j);
                local bx = cx + (j - 1) * cwd;
                local hit, hov = press(id .. '_' .. j, bx, yy, cwd - 2, 28 * k);
                DL.RF(dl, bx, yy, bx + cwd - 2, yy + 28 * k, (YUI_U4K or U4)(c[1], c[2], c[3], 1), 0);
                local on = cg.ob_tint == 'own' and (tonumber(cg.ob_hue) or 1) == j;
                if on or hov then DL.R(dl, bx - 1, yy - 1, bx + cwd - 1, yy + 28 * k + 1, (YUI_U4K or U4)(1, 1, 1, 1), 0, 0, on and 3 or 1); end
                if hit then cg.ob_hue, cg.ob_tint = j, 'own'; H.dirty = os.clock(); end
            end
        elseif row[1] == 'dlss' then
            local now = os.clock();                                  -- (asked twice a second, not every frame)
            local S = H.dls; if not S or now - S[4] > 0.5 or now < S[4] then local a, b, c = H.dlss(); S = { a, b, c, now }; H.dls = S; end
            for j = 1, 2 do
                local want = j == 1;
                if tag(dl, id .. '_' .. j, cx + (j - 1) * 77 * k, yy, 72 * k, 28 * k, want and 'On' or 'Off', 1.05 * k, S[1] and S[2] == want or (not S[1] and not want), not S[1]) and S[1] and S[2] ~= want then H.dlss_set(want); H.dls = nil; end
            end
            for q, s in ipairs(wrap(13 * k, S[3], W - 4)) do if q < 4 then O.words(dl, 'omni', 13 * k, s, x, yy + 24 * k + q * 18 * k, S[1] and SOFT or GREY, 1, 0); end end
        elseif row[1] == 'gfx' then
            local g = H.gfx_now();
            if tag(dl, id .. '_1', cx, yy, 190 * k, 28 * k, g == 'old' and 'Turn on DirectX 12' or g == 'fail' and 'Did not start' or g == 'set' and 'Picked' or 'Running', 1.05 * k, true, g ~= 'old') and g == 'old' then
                H.gfx_bad = not H.gfx_set() or H.gfx() ~= 'set' or nil; H.gf = nil;
            end
            local t = H.gfx_bad and 'That did not work from here. Pick DirectX 12 as the Renderer in the launcher, then press Save Changes.'
                or g == 'set' and 'DirectX 12 is picked. After the setup, close the game all the way and start it again.'
                or g == 'fail' and "It is picked, but it did not start. Close every game window and start this one first. VanaCore's log says why: logs, vanacore.log."
                or g == 'old' and 'You can also pick it in the launcher: Renderer, DirectX 12, Save Changes.' or 'DirectX 12 is running.';
            for q, l in ipairs(wrap(13 * k, t, W - 4)) do if q < 4 then O.words(dl, 'omni', 13 * k, l, x, yy + 24 * k + q * 18 * k, SOFT, 1, 0); end end
        elseif row[1] == 'pad' then                                  -- (its four buttons and its triggers, as the bar shows them)
            for j, q in ipairs({ 7, 6, 5, 4 }) do O.X.glyph(dl, q, cx + (14 + (j - 1) * 34) * k, yy + 14 * k, 12 * k, 1); end
            local g = O.X.grips();
            O.words(dl, 'omni', 14 * k, table.concat(g, '   '), cx + 150 * k, yy + 5 * k, SOFT, 1, 0);
        elseif row[1] == 'room' then                                 -- (space for the line above)
        elseif row[1] == 'do' then if tag(dl, id, cx, yy, 110 * k, 28 * k, row[3], 1.1 * k) then row[4](); H.dirty = os.clock(); end
        else
            local list, v = row[4], cg[row[3]];
            if row[1] == 'on' then list = { { 'On', true }, { 'Off', false } }; if row[4] then v = v == true; else v = v ~= false; end end   -- (row[4]: off until it's set)
            local bw = floor((cw - (#list - 1) * 5 * k) / #list);
            if row[1] == 'on' then bw = floor(min(72 * k, bw)); end
            for j, q in ipairs(list) do
                if tag(dl, id .. '_' .. j, cx + (j - 1) * (bw + 5 * k), yy, bw, 28 * k, q[1], 1.05 * k, v == q[2]) then set(row, q[2]); end
            end
        end
    end
end
local function kept() if H.dirty and os.clock() - H.dirty > 1 then H.dirty = nil; E.save(); end end
-- /omni: every piece on the left, its settings on the right. The rest of the old settings are one button away.
local GENERAL = { 'General', nil, "The whole look at once. Changes show right away and are saved by themselves.",
    { { 'num', 'Size of everything', 'scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'pick', 'Highlights', 'ob_tint', { { 'Theme color', 'orange' }, { 'My job color', 'job' }, { 'My own', 'own' } } }, { 'hue', 'Your own color', 'ob_hue' }, { 'pick', 'Corners', 'corners', { { 'Rounded', 'round' }, { 'Square', 'square' } } }, { 'on', 'OmniUI effect icons', 'omni_fx' },
      { 'on', 'Loading screen', 'omni_load' }, { 'on', 'Zone name when you arrive', 'omni_zone' }, { 'on', 'Training regime on screen', 'omni_valor' }, { 'on', 'Magic bursts on screen', 'omni_burst' },
      { 'on', 'Party health in job color', 'omni_jobhp' }, { 'on', 'Menus in OmniUI style', 'game_menus' }, { 'num', 'Menu size', 'gm_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'on', "The game's own top bar", 'omni_helpbar', true }, { 'on', "OmniUI's letters in the game's windows", 'omni_letters' }, { 'on', 'Lock everything in place', 'locked', true } } };
function H.zone_failed() H.nozone = true; end
front = function(what) if H.infront ~= what then H.infront = what; pcall(imgui.SetNextWindowFocus); end end   -- (a card comes up over the rest, once)
function H.toggle() H.open = not H.open; H.infront = nil; end
-- /omni: everything in one window. Groups down the left, each with its pages along the top. A page is one of the steps above, a
-- page of the older settings drawn in here (old: its tab, its sections, and the rows to take or leave), or one with a drawing of its own.
local function set_of(t) local o = {}; for _, v in ipairs(t or {}) do o[v] = true; end return o; end
local function old(tab, show, only, drop) return { old = tab, show = show and set_of(show) or nil, only = only and set_of(only) or nil, drop = drop and set_of(drop) or nil }; end
H.GROUPS = {
    { 'General', { { 'Themes', 'Pick your theme' }, { 'Menus and apps', 'Extend your theme' }, { 'Look', GENERAL }, { 'DLSS 5', 'DLSS 5' }, { 'Menu tooltip', 'Menu tooltip' }, { 'Game menus', 'Game menus' }, { 'Letters', 'Game letters' }, { 'Zones', 'Changing zone' }, { 'Party Finder', 'Party Finder' }, { 'Screen and menus', old(1, { 'SIZE', 'GAME MENUS', 'MOVING' }) }, { 'Away screen', old(1, { 'AFK SCREEN' }) }, { 'Updates', 'updates' }, { 'Saved layouts', old(1, { 'MY LAYOUTS' }) } } },
    { 'Action bars', { { 'Layout', 'bars' }, { 'Edit buttons', 'pictures' }, { 'Configuration', 'barconf' } } },
    { 'You', { { 'Health', 'Moving things' }, { 'TP and MP', 'Your TP' }, { 'Effects', 'Your effects' }, { 'Cast bar', 'Cast bar' }, { 'Gear', 'Gear strip' }, { 'Pet', 'Pet' } } },
    { 'Target', { { 'Target', 'Target' }, { 'Its target', "Target's target" }, { 'Monster card', 'Monster card' }, { 'Skillchains', 'Skillchains' }, { 'Enemy list', 'Enemy list' }, { 'Over monsters', old(2, { 'ENEMY PLATES' }) } } },
    { 'Party', { { 'Party', 'Party' }, { 'Alliance', 'Alliance' }, { 'Over their heads', old(3, { 'BARS OVER HEADS' }) }, { 'Alerts and more', old(3, { 'PARTY LIST' }, { 'yui_pfish', 'yui_ptrd', 'yui_pinv', 'yui_pbord', 'yui_pfar' }) }, { 'Hide effects', old(13) } } },
    { 'Map', { { 'Minimap', 'Minimap' }, { 'On the map', 'On the map' }, { 'Compass', 'Compass' } } },
    { 'Treasure', { { 'Treasure', 'Treasure' }, { 'When you win', old(10, { 'TREASURE POOL' }, { 'yui_lootg', 'yui_gottry' }) } } },
    { 'Damage', { { 'Damage meter', 'Damage meter' }, { 'More', old(8, { 'DAMAGE METER' }, { 'yui_dm_on', 'yui_dm_min', 'yui_dm_mode', 'RESET THE NUMBERS' }) } } },
    { 'Chat', { { 'Chat', 'Chat' }, { 'Windows', old(5, { 'CHAT', 'HISTORY' }, nil, { 'yui_sanc', 'yui_c2' }) }, { 'Combat text', old(5, { 'COMBAT LOG' }) }, { 'Tabs and text', old(5, { 'LOOK', 'TEXT' }) }, { 'Colors', old(5, { 'COLOURS' }) } } },
    { 'Timers', { { 'Timers', 'Timers' }, { 'What they show', old(7, { 'COOLDOWNS' }, nil, { 'yui_tm' }) } } },
    { 'Sounds', { { 'Sounds', old(11, { 'YOUR TP', 'YOU', 'PARTY', 'TREASURE POOL', 'ACTION BARS' }) } } },
    { 'Import and export', { { 'Import and export', 'setups' } } },
    { 'Keys', { { 'Keys', old(14, { 'OPEN / CLOSE THE PANEL' }) } } },
};
H.BARCONF = { 'Bars', 'Buttons', 'Controller' };                      -- (Action bars > Configuration: its three parts)
local PADS = old(12, { 'ACTION BARS' }, { 'yui_mbon', 'yui_mbbt', 'yui_mblearn', 'yui_mbforget', 'yui_mbsw', 'yui_mbpd', 'yui_mbarw' });
function H.page_at(g, p)                                             -- (-> its group, its page, what is on it)
    local G = H.GROUPS[max(1, min(#H.GROUPS, g or 1))];
    local P = G[2][max(1, min(#G[2], p or 1))];
    local w = P[2];
    if w == 'barconf' then local t = H.bct or 1; if t == 2 then w = 'Action buttons'; elseif t == 3 then w = PADS; elseif cfg().ox_layout == 'classic' then w = 'Action bars'; end end
    if type(w) == 'string' and w ~= 'barconf' and w ~= 'pictures' and w ~= 'bars' and w ~= 'setups' and w ~= 'updates' then for _, st in ipairs(H.STEPS) do if st[1] == w then w = st; break; end end end
    return G, P, w;
end
function H.show(name)                                                -- (open at the page of that name)
    for g, G in ipairs(H.GROUPS) do for p, P in ipairs(G[2]) do if P[1] == name then H.grp, H.pgs = g, H.pgs or {}; H.pgs[g] = p; end end end
    H.open, H.infront = true, nil;
end
function H.panel()
    local k, cg = base(), cfg();
    local W, HH = floor(1200 * k), floor(740 * k);
    local go = nil;
    H.grp, H.pgs = max(1, min(#H.GROUPS, H.grp or 1)), H.pgs or {};
    local G, P, w = H.page_at(H.grp, H.pgs[H.grp]);
    H.incard = true;
    front('settings');
    window('OmniUI Settings##omni_settings', 'op_x', 'op_y', W, HH, function(SW, SH) return (SW - W) / 2, (SH - HH) * 0.35; end, function(dl, x, y)
        card(dl, x, y, W, HH);
        DL.RF(dl, x + 13, y + 69 * k, x + W - 13, y + HH - 58 * k, U4(0.028, 0.064, 0.121, (OMNI_THEME and OMNI_THEME.id == 'pearl') and 0.20 or 0.55), 0);
        local lite, deep = O.job();
        two(dl, 42 * k, 'OMNIUI', x + 26 * k, y + 16 * k, lite, 1);
        O.words(dl, 'omni', 13 * k, 'Version ' .. tostring(addon and addon.version or '') .. '.  Type /omni to open or close this', x + 158 * k, y + 32 * k, GREY, 1, 0);
        if tag(dl, 'p_x', x + W - 64 * k, y + 20 * k, 36 * k, 34 * k, 'X', 1.2 * k) then go = 'x'; end
        if tag(dl, 'p_edit', x + W - 210 * k, y + 20 * k, 138 * k, 34 * k, 'Edit layout', 1.15 * k, true) then go = 'edit'; end
        if tag(dl, 'p_walk', x + W - 366 * k, y + 20 * k, 148 * k, 34 * k, 'Run installer', 1.1 * k) then go = 'walk'; end
        DL.RF(dl, x + 12, y + 68 * k, x + W - 12, y + 69 * k, U4(0.75, 0.80, 0.88, 0.18), 0);
        DL.RF(dl, x + 206 * k, y + 69 * k, x + 207 * k, y + HH - 24 * k, U4(0.75, 0.80, 0.88, 0.18), 0);
        local function lit(x0, y0, x1, y1) local a, b = U4(lite[1] * 0.90, lite[2] * 0.85, lite[3] * 0.80, 1), U4(deep[1], deep[2], deep[3], 1); DL.RFM(dl, x0, y0, x1, y1, a, a, b, b); DL.R(dl, x0, y0, x1, y1, U4(0, 0, 0, 1), 0, 0, 1); end
        local rh = floor(min(44 * k, (HH - 108 * k) / #H.GROUPS));
        for i, g in ipairs(H.GROUPS) do
            local yy = y + 80 * k + (i - 1) * rh;
            local hit, hov = press('grp' .. i, x + 18 * k, yy, 180 * k, rh - 3);
            if i == H.grp then lit(x + 18 * k, yy, x + 198 * k, yy + rh - 3); elseif hov then DL.RF(dl, x + 18 * k, yy, x + 198 * k, yy + rh - 3, U4(0.12, 0.27, 0.43, 0.9), 0); end
            O.words(dl, 'omni', 15 * k, g[1], x + 30 * k, yy + (rh - 3) / 2 - 10 * k, WH, 1, 0, 164 * k);
            if hit then H.grp = i; H.infront = 'settings'; end
        end
        local rx, rw = x + 228 * k, W - 252 * k;
        local ry = y + 82 * k;
        if G[1] == 'Action bars' then local tw = O.words(dl, 'omnihead', 38 * k, 'ACTION ', rx, ry - 8 * k, WH, 1, 0); O.words(dl, 'omnihead', 38 * k, 'BARS', rx + tw, ry - 8 * k, lite, 1, 0); ry = ry + 34 * k; end
        if #G[2] > 1 then                                            -- (this group's pages)
            local cx = rx;
            for i, p in ipairs(G[2]) do
                local tw = floor(O.width('omni', 14 * k, p[1]) + 26 * k);
                if cx > rx and cx + tw > rx + rw then cx, ry = rx, ry + 37 * k; end   -- (no room left: a second row)
                local hit, hov = press('sub' .. H.grp .. '_' .. i, cx, ry, tw, 32 * k);
                if p == P then lit(cx, ry, cx + tw, ry + 32 * k);
                else local u = hov and 1.5 or 1; DL.RF(dl, cx, ry, cx + tw, ry + 32 * k, U4(0.060 * u, 0.150 * u, 0.250 * u, 0.95), 0); DL.R(dl, cx, ry, cx + tw, ry + 32 * k, U4(0, 0, 0, 1), 0, 0, 1); end
                O.words(dl, 'omni', 14 * k, p[1], cx + tw / 2, ry + 7 * k, WH, 1, 0.5);
                if hit then H.pgs[H.grp] = i; end
                cx = cx + tw + 5 * k;
            end
            ry = ry + 46 * k;
        end
        if P[2] == 'barconf' then
            for i, t in ipairs(H.BARCONF) do if tag(dl, 'bct' .. i, rx + (i - 1) * 110 * k, ry, 104 * k, 28 * k, t, 1.05 * k, (H.bct or 1) == i) then H.bct = i; end end
            ry = ry + 44 * k;
        end
        local rh_ = y + HH - 26 * k - ry;
        if O.pad and O.pad.active then O.words(dl, 'omni', 12 * k, 'D-pad: move, change a slider     Confirm: press     L1 / R1: pages     Cancel: back, then close', x + W - 26 * k, y + HH - 23 * k, GREY, 1, 1); end
        if w == 'pictures' then O.pictures(dl, rx, ry, rw, rh_, k);
        elseif w == 'bars' then O.X.page(dl, rx, ry, rw, rh_, k);
        elseif w == 'barconf' then O.X.conf(dl, rx, ry, rw, rh_, k);
        elseif w == 'updates' then if E.C.UPD and E.C.UPD.D then E.C.UPD.panel(E.C.UPD.D, dl, rx, ry, rw, k); else O.words(dl, 'omni', 14 * k, 'Updates are not available here.', rx, ry, WH, 1, 0); end
        elseif w == 'setups' then H.setups(false, { dl = dl, x = rx - 26 * k, y = ry - 26 * k, W = min(rw + 52 * k, 760 * k) });
        elseif w.old then
            local ok, err = pcall(E.C.oldpage, { x = rx - 4 * k, y = ry, w = rw + 8 * k, h = rh_, tab = w.old, id = H.grp .. '_' .. (H.pgs[H.grp] or 1), ps = k * 0.98, show = w.show, only = w.only, drop = w.drop });
            if not ok then E.err('omnihud page', err); O.words(dl, 'omni', 14 * k, 'This page could not be shown.', rx, ry, WH, 1, 0); end
        else
            two(dl, 36 * k, w[5] or w[1], rx, ry - 4 * k, lite, 1, rw);
            local lines = wrap(13.5 * k, w[6] or w[3], min(rw, 760 * k));
            for i, t in ipairs(lines) do O.words(dl, 'omni', 13.5 * k, t, rx, ry + 42 * k + (i - 1) * 19 * k, SOFT, 1, 0); end
            local ly = ry + 58 * k + #lines * 19 * k;
            local lw = w.look == 'themes' and rw or min(rw, 620 * k);
            if w.look and O.looks then O.looks.draw(dl, w.look, rx, ly, lw, k); ly = ly + O.looks.height(lw, k, w.look); end
            H.pitch = (y + HH - 32 * k - ly) / max(1, #w[4]);         -- (many rows: closer together, never off the window)
            H.setrows(dl, w[4], 'p' .. H.grp .. '_' .. (H.pgs[H.grp] or 1) .. '_', rx, ly, min(rw, 720 * k), k, 250);
            H.pitch = nil;
        end
    end);
    H.incard = false;
    kept();
    if O.want_macro then local id = O.want_macro; O.want_macro = nil; H.open = false; pcall(E.C.mb_edit_open, id); end
    if go then H.open = false; end
    if go == 'edit' then E.EDIT.on = true; elseif go == 'walk' then H.fresh = true; cg.omni_setup, cg.os_step = false, 1; end
end
-- the older pages know which of them is open by the old window's own words for it (their pretend pieces show then); and whatever used to
-- open that window opens this one
function H.sync()
    local u = E.C.UI;
    if not u then return; end
    cfg().panel_pad_nav = false;
    local _, _, w = H.page_at(H.grp, H.pgs and H.pgs[H.grp]);
    local host = H.open and not E.editing() and type(w) == 'table' and w.old or nil;
    if u.open and not H.hosting then H.open = not H.open; H.infront = nil; u.open = false; host = nil;
    elseif H.hosting and not u.open then H.open, host = false, nil; end
    H.hosting = host ~= nil;
    u.open = H.hosting; if host then u.tab = host; end
end
H.sheet = card;
-- /omni edit: everything on the screen as it will stand, a list of the pieces, and the one you picked
local PIECES = nil;
local pieces;
function pieces()
    if PIECES then                                                   -- (and the bars of yours that are on)
        local t = {};
        for _, p in ipairs(PIECES) do if not ((p[1] == 'ob1_x' or p[1] == 'ob2_x') and cfg().ob_use == false) then t[#t + 1] = p; end end
        H.vfp = H.vfp or { 'vf_x', 'Training regime', { { 'num', 'Size', 'vf_size', 0.5, 2.5, 0.05, '%.2fx' } }, { 'on', 'Show', 'omni_valor' } };
        t[#t + 1] = H.vfp;
        if cfg().bu_who == nil then cfg().bu_who = 'me'; end
        H.bup = H.bup or { 'bu_x', 'Magic burst', { { 'num', 'Size', 'bu_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Whose', 'bu_who', { { 'Mine', 'me' }, { 'My party too', 'party' } } } }, { 'on', 'Show', 'omni_burst' } };
        t[#t + 1] = H.bup;
        H.gmsp = H.gmsp or { 'gms_x', 'Action menu lists', {} };
        t[#t + 1] = H.gmsp;
        H.gmp = H.gmp or { { 'gmi_x', 'Items', {} }, { 'gmc_x', 'Main menu lists', {} } };
        for _, p in ipairs(H.gmp) do t[#t + 1] = p; end
        for b = 0, O.X and 6 or -1 do
            local on = b == 0 and 'ox_cross' or 'ox' .. b;
            if cfg()[on] == true then
                H.oxp = H.oxp or {};
                H.oxp[b] = H.oxp[b] or { 'ox' .. b .. '_x', b == 0 and 'Cross bar' or 'Bar ' .. b, { { 'num', 'Size', 'ox' .. b .. '_size', 0.4, 2.5, 0.05, '%.2fx' }, b > 0 and { 'num', 'Buttons', 'ox' .. b .. '_n', 1, b == 1 and 20 or 12, 1, '%.0f' } or { 'num', 'Sets', 'ox0_sets', 1, 3, 1, '%.0f' } }, { 'on', 'Show', on, true } };
                t[#t + 1] = H.oxp[b];
            end
        end
        return t;
    end
    PIECES = {};
    local cut = { alliance_x = { 'Alliance 1', 2 }, ally2_x = { 'Alliance 2', 3 }, ob1_x = { 'Ctrl bar', 2 }, ob2_x = { 'Alt bar', 3 }, map_x = { 'Minimap' }, oy_x = { 'You' }, ot_x = { 'TP and MP' }, chat2_x = { 'Combat log' }, tipi_x = { 'Item card' }, got_x = { 'Items you got' } };
    local seen = {};
    for _, st in ipairs(H.STEPS) do
        for _, kx in ipairs(st[2] or {}) do
            if not seen[kx] and not kx:find('^ox') then
                seen[kx] = true;
                local rows, show = {}, nil;
                for i, row in ipairs(st[4]) do
                    local c = cut[kx];
                    if row[1] == 'on' and i == 1 then show = row;
                    elseif not ((kx == 'alliance_x' or kx == 'ob1_x') and row[3] and (row[3] == 'ally2_scale' or row[3] == 'ob2_size')) and not ((kx == 'ally2_x' or kx == 'ob2_x') and row[3] and (row[3] == 'ally1_scale' or row[3] == 'ob1_size')) and #rows < 3 then rows[#rows + 1] = row; end
                    if kx == 'ot_x' then show = nil; end
                end
                PIECES[#PIECES + 1] = { kx, (cut[kx] and cut[kx][1]) or st[1], rows, show };
            end
        end
    end
    return pieces();
end
local function places() local cg, t = cfg(), {}; for _, q in ipairs(KEEP) do t[q] = cg[q]; end return t; end
local function same(a, b) for _, q in ipairs(KEEP) do if a[q] ~= b[q] then return false; end end return true; end
function H.edit()
    if O.pick then return; end                                       -- (choosing an icon: nothing over it)
    local cg, k = cfg(), base();
    local SW, SH = E.screen();
    local lite, deep = O.job();
    local list = pieces();
    local ED = E.EDIT;
    local bg, fg = imgui.GetBackgroundDrawList(), imgui.GetForegroundDrawList();
    DL.RF(bg, 0, 0, SW, SH, U4(0.022, 0.051, 0.098, 0.40), 0);
    if cg.oe_grid ~= false then
        for gx = 0, SW, 40 do DL.L(bg, gx, 0, gx, SH, U4(1, 1, 1, 0.05), 1); end
        for gy = 0, SH, 40 do DL.L(bg, 0, gy, SW, gy, U4(1, 1, 1, 0.05), 1); end
        DL.L(bg, SW / 2, 0, SW / 2, SH, U4(lite[1], lite[2], lite[3], 0.35), 1.5);
        DL.L(bg, 0, SH / 2, SW, SH / 2, U4(lite[1], lite[2], lite[3], 0.18), 1);
    end
    -- undo: a step each time something has moved or been resized and let go
    H.undo = H.undo or {};
    if not imgui.IsMouseDown(0) then
        local now_ = places();
        if H.last and not same(H.last, now_) and not H.undoing then H.undo[#H.undo + 1] = H.last; if #H.undo > 40 then table.remove(H.undo, 1); end end
        H.last, H.undoing = now_, false;
    end
    local W = floor(372 * k);
    local rows = floor((#list + 1) / 2);
    local sel = nil;
    for _, p in ipairs(list) do if p[1] == H.sel then sel = p; end end
    local mx, my = imgui.GetMousePos();
    local boxes, small = {}, nil;
    for _, p in ipairs(list) do
        local r = E.rect(p[1]);
        if r then
            boxes[p[1]] = r;
            if mx >= r[1] and mx <= r[1] + r[3] and my >= r[2] and my <= r[2] + r[4] and (not small or r[3] * r[4] < small[2]) then small = { p[1], r[3] * r[4] }; end
        end
    end
    local pn = H.panelrect;
    local onpanel = pn and mx >= pn[1] and mx <= pn[1] + pn[3] and my >= pn[2] and my <= pn[2] + pn[4];
    if imgui.IsMouseClicked(0) and small and not onpanel then H.sel = small[1]; end
    if ED.drag then for _, p in ipairs(list) do if p[1] == ED.drag then H.sel = ED.drag; end end end
    for _, p in ipairs(list) do                                      -- (each piece's frame and its name)
        local r = boxes[p[1]];
        if r then
            local on = p[1] == H.sel;
            DL.R(bg, r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3, on and U4(lite[1], lite[2], lite[3], 1) or U4(1, 1, 1, 0.45), 0, 0, on and 2.5 or 1);
        end
    end
    ED.last_hot = ED.grips(fg, boxes);
    for _, g in ipairs(ED.guides or {}) do
        if g[1] == 'v' then DL.L(fg, g[2], 0, g[2], SH, U4(lite[1], lite[2], lite[3], 0.9), 1.2); else DL.L(fg, 0, g[2], SW, g[2], U4(lite[1], lite[2], lite[3], 0.9), 1.2); end
    end
    local nr = sel and #sel[3] or 0;
    local HH = floor((104 + rows * 31 + (sel and 88 or 0) + nr * 40 + 98) * k);
    local go = nil;
    H.incard = true;
    front('edit');
    window('OmniUI Edit layout##omni_edit', 'oe_x', 'oe_y', W, HH, function() return (SW - W) / 2, 100 * k; end, function(dl, x, y)
        H.panelrect = { x, y, W, HH };
        card(dl, x, y, W, HH);
        two(dl, 34 * k, 'EDIT LAYOUT', x + 16 * k, y + 12 * k, lite, 1);
        if tag(dl, 'e_undo', x + W - 86 * k, y + 14 * k, 70 * k, 30 * k, 'Undo', 1.1 * k, false, #H.undo == 0) and #H.undo > 0 then
            local t = table.remove(H.undo);
            for _, q in ipairs(KEEP) do cg[q] = t[q]; end
            H.last, H.undoing, H.dirty = nil, true, os.clock();
        end
        for i, t in ipairs(wrap(13 * k, 'Drag anything to move it. Pick a piece to change it or hide it.', W - 32 * k)) do O.words(dl, 'omni', 13 * k, t, x + 16 * k, y + 52 * k + (i - 1) * 18 * k, SOFT, 1, 0); end
        local cw = floor((W - 38 * k) / 2);
        for i, p in ipairs(list) do
            local px, py = x + 16 * k + ((i - 1) % 2) * (cw + 6 * k), y + 98 * k + floor((i - 1) / 2) * 31 * k;
            local shown = not p[4] or (p[4][4] and cg[p[4][3]] == true) or (not p[4][4] and cg[p[4][3]] ~= false);
            local ew = p[4] and 30 * k or 0;
            if tag(dl, 'e_p' .. i, px, py, cw - ew, 27 * k, p[2], 1.05 * k, p[1] == H.sel, not shown) then H.sel = p[1]; end
            if p[4] then
                if tag(dl, 'e_s' .. i, px + cw - ew + 1, py, ew - 1, 27 * k, '', k) then cg[p[4][3]] = not shown; H.dirty = os.clock(); end
                local tx = E.tex(shown and 'basic/eye.png' or 'basic/hide.png');
                if tx then DL.I(dl, tx.ptr, px + cw - ew + 5 * k, py + 3 * k, px + cw - ew + 26 * k, py + 24 * k, 0, 0, 1, 1, U4(1, 1, 1, shown and 1 or 0.55)); end
            end
        end
        local yy = y + (104 + rows * 31) * k;
        if sel then
            DL.RF(dl, x, yy, x + W, yy + 1, U4(0, 0, 0, 0.7), 0);
            two(dl, 24 * k, sel[2], x + 16 * k, yy + 10 * k, lite, 1);
            local r = boxes[sel[1]];
            O.words(dl, 'omni', 12.5 * k, r and ('At %d, %d'):format(r[1], r[2]) or 'Hidden, or nothing to show', x + W - 16 * k, yy + 16 * k, GREY, 1, 1);
            H.setrows(dl, sel[3], 'e_r' .. sel[1], x + 16 * k, yy + 44 * k, W - 32 * k, k, 112);
            local by = yy + 44 * k + nr * 40 * k;
            local kx, ky = sel[1], (sel[1]:gsub('_x$', '_y'));
            if tag(dl, 'e_mid', x + 16 * k, by, cw, 30 * k, 'Center it', 1.05 * k) and r then cg[kx] = floor((SW - r[3]) / 2); H.dirty = os.clock(); end
            if tag(dl, 'e_back', x + 22 * k + cw, by, cw, 30 * k, 'Put back', 1.05 * k) then if kx == 'chat_x' or kx == 'chat2_x' then cg[kx], cg[ky] = kx == 'chat_x' and 20 or 660, floor(SH - 330 * k); elseif kx == 'om_x' then cg[kx], cg[ky] = floor(SW - 440 * k), floor(SH - 320 * k); else cg[kx], cg[ky] = -1, -1; end H.dirty = os.clock(); end
        end
        local ly = y + HH - 86 * k;                                  -- (what happens to it all once you are done here)
        if tag(dl, 'e_lock', x + 16 * k, ly, W - 32 * k, 32 * k, cg.locked and 'Everything locks when you press Done' or 'Lock everything when I am done', 1.05 * k, cg.locked == true) then cg.locked = not cg.locked; H.dirty = os.clock(); end
        local by = y + HH - 46 * k;
        if tag(dl, 'e_grid', x + 16 * k, by, 90 * k, 34 * k, 'Grid', 1.1 * k, cg.oe_grid ~= false) then cg.oe_grid = cg.oe_grid == false; H.dirty = os.clock(); end
        if tag(dl, 'e_set', x + 112 * k, by, 100 * k, 34 * k, 'Settings', 1.1 * k) then go = 'set'; end
        if tag(dl, 'e_done', x + 218 * k, by, W - 234 * k, 34 * k, 'Done', 1.15 * k, true) then go = 'done'; end
    end);
    H.incard = false;
    kept();
    if go then ED.on, ED.drag, ED.guides, H.undo, H.last = false, nil, {}, nil, nil; H.infront = nil; E.save(); if go == 'set' then H.open = true; end end
end
function H.walking() return H.walk_on == true; end
function H.start()
    local cg = cfg();
    H.walk_on, H.at = true, nil;
    H.dlss_was = select(2, H.dlss()) == true;                        -- (on already: the installer does not ask)
    H.old = {};
    for _, q in ipairs(KEEP) do H.old[q] = cg[q]; end
    if type(cg.os_old) == 'table' then H.old = cg.os_old; else cg.os_old = H.old; end   -- (reloaded half way: the places from before it all)
    if cg.ob_layout == nil then cg.ob_layout = 'rows'; end
    if cg.os_places == nil then                                      -- (the very first time: OmniUI's layout; later: yours as it is)
        if cg.os_ever then cg.os_places = 'mine'; else
            cg.os_places, cg.os_all = 'omni', 1.0; H.arrange(1.0);
            if O.looks then O.looks.untouched(); end                 -- (a new player: the game's windows and other add-ons stay as they are until picked)
        end
    end
    cg.os_step = max(1, min(#H.STEPS, floor(tonumber(cg.os_step) or 1)));
    E.EDIT.on = true;                                                -- (every piece shows, with pretend ones where needed)
end
function H.finish()
    local cg = cfg();
    H.walk_on, H.old = false, nil;
    if O.X and not cg.os_ever then pcall(O.X.ensure); end             -- (the first time only: bars switched off on purpose later stay off)
    cg.os_ever = true;
    cg.omni_setup, cg.os_step, cg.os_places, cg.os_all, cg.os_old = true, 1, nil, nil, nil;
    E.EDIT.on, E.EDIT.drag, E.EDIT.guides = false, nil, {};
    E.save();
end
function H.walk()                                                    -- (drawn last, in Edit Mode's place)
    if O.pick then return; end                                       -- (choosing an icon: nothing over it)
    local cg, k = cfg(), base();
    local SW, SH = E.screen();
    local n = max(1, min(#H.STEPS, tonumber(cg.os_step) or 1));
    local st = H.STEPS[n];
    local lite, deep = O.job();
    local W = floor((st.logo and 640 or st.wide or 540) * k);
    local ban = st.logo and floor((W - 28) * 474 / 1024) or 0;        -- (the logo, over the first step)
    H.lines = H.lines or {};
    local lk = n .. ':' .. floor(W);
    local lines = H.lines[lk] or { '', '', '', '' };                 -- (measured inside the card the first time: words can't be measured outside a window)
    local top = ban + floor(92 * k) + #lines * floor(20 * k) + floor(12 * k);
    local lh = st.look and O.looks and O.looks.height(W - 52 * k, k, st.look) or 0;   -- (the pictures of before and after)
    local HH = top + #st[4] * floor(40 * k) + lh + floor(76 * k);
    -- the piece, lit; the card where it isn't in its way
    local holes, boxes, gone = {}, {}, st[2] ~= nil;
    for _, kx in ipairs(st[2] or {}) do
        local r = E.rect(kx);
        if r then holes[#holes + 1] = { r[1] - 8, r[2] - 8, r[3] + 16, r[4] + 16 }; boxes[kx] = r; gone = false; end
    end
    if H.at ~= n or (H.card and not imgui.IsMouseDown(0)) then
        local best, spot = nil, nil;
        for i, p in ipairs({ { 0.5, 0.5 }, { 0.5, 0.42 }, { 0.72, 0.5 }, { 0.28, 0.5 }, { 0.5, 0.96 }, { 0.5, 0.04 }, { 0.97, 0.5 }, { 0.03, 0.5 }, { 0.97, 0.96 }, { 0.03, 0.96 }, { 0.97, 0.04 }, { 0.03, 0.04 } }) do
            local c = { floor((SW - W) * p[1]), floor((SH - HH) * p[2]), W, HH };
            local bad = i * 0.01;
            for _, h in ipairs(holes) do bad = bad + over(c, h); end
            if best == nil or bad < best then best, spot = bad, c; end
        end
        local now_bad = 0;
        if H.card and H.at == n then for _, h in ipairs(holes) do now_bad = now_bad + over({ H.card[1], H.card[2], W, HH }, h); end end
        if H.at ~= n or (now_bad > 0 and best < now_bad * 0.5) then H.card = spot; end   -- (it stays put unless the piece is under it)
        H.at = n;
    end
    local X, Y = H.card[1], max(0, min(H.card[2], SH - HH));
    local fg = imgui.GetForegroundDrawList();
    holes[#holes + 1] = { X - 3, Y - 3, W + 6, HH + 8 };
    veil(fg, holes, SW, SH);
    local pulse = 0.65 + 0.35 * math.sin(os.clock() * 4);
    for _, r in pairs(boxes) do DL.R(fg, r[1] - 8, r[2] - 8, r[1] + r[3] + 8, r[2] + r[4] + 8, U4(lite[1], lite[2], lite[3], pulse), 0, 0, 2); end
    E.EDIT.last_hot = E.EDIT.grips(fg, boxes);
    for _, g in ipairs(E.EDIT.guides or {}) do
        if g[1] == 'v' then DL.L(fg, g[2], 0, g[2], SH, U4(lite[1], lite[2], lite[3], 0.9), 1.2); else DL.L(fg, 0, g[2], SW, g[2], U4(lite[1], lite[2], lite[3], 0.9), 1.2); end
    end
    local go = nil;
    cg.os_x, cg.os_y = X, Y;
    H.incard = true;
    front('step' .. n);
    window('OmniUI Setup##omni_setup', 'os_x', 'os_y', W, HH, nil, function(dl, x, y)
        card(dl, x, y, W, HH, ban > 0);
        if ban > 0 then
            local t = E.tex('omni_welcome.png');
            if t then DL.I(dl, t.ptr, x + 14, y + 32 * k, x + W - 14, y + 32 * k + ban, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        end
        local gp = 3 * k;                                            -- (a mark for each step: done, this one, to come; click one to go there)
        local go_to, at_ = {}, 1;                                    -- (one line of them, from the first to the last)
        for i, s in ipairs(H.STEPS) do if shown_step(s) or i == n then go_to[#go_to + 1] = i; if i == n then at_ = #go_to; end end end
        local mw = (W - 52 * k + gp) / #go_to;
        for q, i in ipairs(go_to) do
            local mx = x + 26 * k + (q - 1) * mw;
            local hit, hov = press('st' .. i, mx, y + 10 * k, mw - gp, 16 * k);
            local c = i == n and lite or i < n and deep or { 0.13, 0.30, 0.42 };
            local u = hov and 1.25 or 1;
            DL.RF(dl, mx, y + 15 * k, mx + mw - gp, y + 20 * k, U4(min(1, c[1] * u), min(1, c[2] * u), min(1, c[3] * u), 1), 0);
            if hit then go = i; end
        end
        if not H.lines[lk] then lines = wrap(14 * k, st[3], W - 52 * k); H.lines[lk] = lines; H.at = nil; end
        local one, rest = st[1]:match('^(.* )(%S+)$');               -- (its last word in the theme's colour)
        if one then local tw = O.words(dl, 'omnihead', 40 * k, one, x + 26 * k, y + ban + 36 * k, WH, 1, 0); O.words(dl, 'omnihead', 40 * k, rest, x + 26 * k + tw, y + ban + 36 * k, lite, 1, 0);
        else two(dl, 40 * k, st[1], x + 26 * k, y + ban + 36 * k, lite, 1, W - 130 * k); end
        O.words(dl, 'omni', 13 * k, at_ .. ' of ' .. #go_to, x + W - 26 * k, y + ban + 52 * k, GREY, 1, 1);
        for i, t in ipairs(lines) do O.words(dl, 'omni', 14 * k, t, x + 26 * k, y + ban + 88 * k + (i - 1) * 20 * k, SOFT, 1, 0); end
        if lh > 0 then O.looks.draw(dl, st.look, x + 26 * k, y + top, W - 52 * k, k); end
        H.setrows(dl, st[4], 'w' .. n .. '_', x + 26 * k, y + top + lh, W - 52 * k, k);
        if gone then O.words(dl, 'omni', 12.5 * k, 'Turned off, or nothing to show here right now.', x + 26 * k, y + HH - 80 * k, GREY, 1, 0); end
        local by, bh = y + HH - 54 * k, 36 * k;
        local back, next_ = H.step_from(n, -1), H.step_from(n, 1);
        if back and tag(dl, 'w_back', x + 26 * k, by, 100 * k, bh, 'Back', 1.15 * k) then go = back; end
        if next_ then
            if tag(dl, 'w_skip', x + W - 306 * k, by, 130 * k, bh, 'Finish now', 1.1 * k) then go = 'end'; end
            if tag(dl, 'w_next', x + W - 166 * k, by, 140 * k, bh, 'Next', 1.15 * k, true) then go = next_; end
        elseif tag(dl, 'w_done', x + W - 166 * k, by, 140 * k, bh, 'Done', 1.15 * k, true) then go = 'end'; end
    end, true);
    H.incard = false;
    if go == 'end' then H.finish();
    elseif go then
        cg.os_step = go; E.save(); H.dirty = nil;
    elseif H.dirty and os.clock() - H.dirty > 1 then H.dirty = nil; E.save(); end
end
function H.frame()                                                   -- (each frame, with the action bars)
    OMNI_ROUND.on = cfg().corners ~= 'square'; OMNI_ROUND.frame(E.screen());
    if O.pad then local ok, err = pcall(O.pad.frame); if not ok then E.err('omnipad', err); end end
    if YUI_MAPCOVER then return; end
    if O.looks then O.looks.tick(); end
    do                                                               -- (the combat text's place, and the old settings' switch for it, kept together)
        local cg = cfg();
        if cg.chat_split == true then cg.chat_combat = 'window'; elseif cg.chat_combat == nil or cg.chat_combat == 'window' then cg.chat_combat = 'tab'; end
    end
    local on = H.on('omni_compass');
    if not H.native() or H.noheld then H.game_compass(on); end
    if vana and vana.gameui and H.gauge ~= H.on('omni_you') then     -- (the game's HP, MP and TP box, that comes up with its menus)
        H.gauge = H.on('omni_you'); pcall(H.gauge and vana.gameui.hide or vana.gameui.show, 'gaugewin');
    end
    local nw = cfg().omni_helpbar ~= true;                           -- (and the network box at the end of the top bar)
    if vana and vana.gameui and (H.net or false) ~= nw then H.net = nw; pcall(nw and vana.gameui.hide or vana.gameui.show, 'network_window'); end
    local cb = H.on('omni_cast') and cfg().castbar ~= false;         -- (your cast: ours, so the game's box goes)
    if vana and vana.gameui and (H.cbhid or false) ~= cb then H.cbhid = cb; pcall(cb and vana.gameui.hide or vana.gameui.show, 'casttime'); end
    if not H.said then H.said = true; print('OmniUI ' .. tostring(addon and addon.version or '') .. ' is running. Type /omni for its settings.'); end
    local mine = H.on('omni_effects');                               -- (what is on you: ours, so the game's row goes)
    if vana and vana.gameui and (H.fxhid or false) ~= mine then H.fxhid = mine; pcall(mine and vana.gameui.hide or vana.gameui.show, 'status_icons'); end
    if mine then local ok, err = pcall(H.fx); if not ok then E.err('omnihud effects', err); end end
    do local ok, err = pcall(H.help); if not ok then E.err('omnihud help', err); end end
    H.setup_tick();
    if O.mob then local ok, err = pcall(O.mob.frame); if not ok then E.err('omnimob', err); end end
    if H.walk_on and not E.EDIT.on then E.EDIT.on = true; end        -- (/omni edit in the middle of it: carried on)
    if cfg().omni_setup == true and not H.walk_on and not E.editing() then   -- (after the setup, and only with OmniUI's menus picked)
        local me = 0; pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0; end);
        if me ~= 0 then local ok, r = pcall(H.gfx_card); if not ok then H.incard = false; cfg().gfx_asked = true; E.err('omnihud graphics', r); end end
    end
    if cfg().omni_setup ~= true and not H.walk_on then
        local me = 0; pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0; end);
        if me ~= 0 and not H.fresh then                              -- (set up on another character already: offered here first)
            local l = H.setup_list();
            if #l > 0 then
                local ok, go = pcall(H.setups, true);
                H.incard = false;
                if not ok then H.fresh = true; E.err('omnihud setups', go); elseif go == 'fresh' then H.fresh = true; end
                me = 0;
            end
        end
        if me ~= 0 then H.fresh = nil; local ok, err = pcall(H.start); if not ok then H.walk_on = false; cfg().omni_setup = true; E.err('omnihud setup', err); end end
    end
    if E.editing() then local ok, err = pcall(H.list_edit); if not ok then E.err('omnihud lists', err); end if not H.walking() then ok, err = pcall(H.places_edit); if not ok then E.err('omnihud places', err); end end end
    do local ok, err = pcall(H.burst); if not ok then H.burst_off(); E.err('omnihud burst', err); end end
    do local ok, err = pcall(H.valor_flash); if not ok then H.vf = nil; E.err('omnihud regime', err); end end
    if on then local ok, err = pcall(H.compass); if not ok then E.err('omnihud compass', err); end end
end
function H.late()                                                    -- (after everything else)
    if H.setups_open then H.setups_open = false; H.show('Import and export'); end
    H.sync();
    if H.open and not E.editing() then local ok, err = pcall(H.panel); H.incard = false; if not ok then H.open = false; E.err('omnihud settings', err); end end
end
function H.rows(switch, slider, pick, hint)
    switch('##yui_ohy', 'Your bars', 'omni_you', 'Your health, MP and TP as OmniUI draws them.');
    switch('##yui_oht', 'Target', 'omni_target', 'Your target facing your own bar, with its casts, its level and what has landed on it.');
    switch('##yui_ohlt', "OmniUI's letters in the game's windows", 'omni_letters', 'Equipment, macros, items and the rest in the same letters as everything else.');
    switch('##yui_ohfx', 'Your effects', 'omni_effects', "What is on you, in OmniUI's pictures with the time left. Off: the game's own icons.");
    switch('##yui_ohmb', 'Monster card', 'omni_mob', 'Target a monster out of a fight: its level, how it behaves and what it drops.');
    if H.on('omni_mob') then
        slider('##yui_ohmr', 'Drops shown', 'mobc_rows', 3, 30, 1, '%.0f');
        switch('##yui_ohmd', 'Its drops', 'mobc_drops', 'What it drops, and how often. From catseyexi.com.');
        switch('##yui_ohmf', 'Keep it in a fight', 'mobc_fight', 'Off: the card goes when you draw your weapon.');
    end
    switch('##yui_ohg', 'Gear', 'omni_gear', 'What you are wearing; a piece that just changed lights up.');
    switch('##yui_ohk', 'Skillchains', 'omni_chain', 'When to chain, with which weapon skill, and what to burst with.');
    switch('##yui_ohca', 'Cast bar', 'omni_cast', 'What you are casting.');
    switch('##yui_ohti', 'Timers', 'omni_timers', 'Your recasts, and the debuffs on your target if you turn those on.');
    switch('##yui_ohpe', 'Pet', 'omni_pet', 'Your pet, its timers and what it is fighting.');
    switch('##yui_ohp', 'Party and alliance', 'omni_party', 'Small cards for the party, tiles for the alliance.');
    switch('##yui_ohb', 'Party buffs', 'op_buffs', 'Their buffs beside each card.');
    switch('##yui_ohx', 'OmniUI effect icons', 'omni_fx', "Buffs and debuffs in OmniUI's own pictures. Off: the game's.");
    switch('##yui_ohe', 'Enemy list', 'omni_enemy', 'What your party is fighting, who it is attacking, and what has landed on it.');
    switch('##yui_ohl', 'Treasure', 'omni_loot', 'What dropped, with Lot and Pass.');
    switch('##yui_ohc', 'Compass line', 'omni_compass', "A line across the screen in place of the game's compass.");
    if H.on('omni_compass') then
        pick('##yui_ohf', 'Compass follows', 'oc_look', { { 'camera', 'Camera' }, { 'me', 'Character' } });
        switch('##yui_oh1', 'Party on the compass', 'oc_party', "Your party's job icons on the line.");
        switch('##yui_oh2', 'Time and square under it', 'oc_place', "Vana'diel's time and your square on the map.");
    end
    switch('##yui_ohm', 'Minimap', 'omni_map', 'The map round you, with the time, your open bag slots, jobs and gil.');
    pick('##yui_ohw', 'Map picture', 'ow_look', { { 'paint', 'Painted' }, { 'game', 'In game' } });
        slider('##yui_ohz', 'Map zoom', 'map_zoom', 16, 256, 2, '%d');
        switch('##yui_oh3', 'Where the camera looks', 'ow_cone', 'A light wedge on the map.');
    hint('Off: the old look for that piece. Move and size them in Edit mode.');
end
