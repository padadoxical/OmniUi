-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_list.lua : which of the game's menus YunaUI draws, and what it calls them. To add one: a line in MENUS, with the
-- name /yui menus info gives it.
--
-- A menu is { group, title, deep, text }:
--   group  where it goes and how it's laid out: 'q' what's asked (NPCs, teleports, Yes / No), 'a' the Action Menu, 'm' the
--          main menu and the menus it opens, 't' a window of text, left where the game has it
--   title  the words over its rows (none: it has its own)
--   deep   it's given back to the game when its rows have no words YunaUI can read
--   text   a window of text: each line where the game puts it, its bullets as dots
local L = { menus = {}, order = {} };                                -- (order: drawn in this order, a menu after the one that opens it)

function L.add(name, menu)
    if not L.menus[name] then L.order[#L.order + 1] = name; end
    L.menus[name] = menu;
end

-- { group, title, names, deep }
local MENUS = {
    { 'q', nil, 'query gmtell' },                                    -- (an NPC's, the server's own: CatsEyeXI's warps)
    { 'a', nil, 'playermo mp_pmode' },
    { 'm', 'COMMANDS', 'menuwind socialme' },
    { 'm', 'CONFIG', 'configwi' }, { 'm', 'MAGIC', 'mgcmenu' }, { 'm', 'ABILITIES', 'abimenu' }, { 'm', 'PARTY', 'prty1' },
    { 'm', 'SEARCH', 'searchma' }, { 'm', 'MISSIONS', 'missionm' }, { 'm', 'COMMUNICATION', 'commenu' }, { 'm', 'VIEW HOUSE', 'mogcont' },
    { 'm', 'MACROS', 'mcrmenu' }, { 'm', 'SYNTHESIS', 'cmbmenu' }, { 'm', 'STATUS', 'statcom2' },
    -- the menus those open, however deep
    { 'a', 'MAGIC', 'magselec', true }, { 'a', 'ABILITIES', 'abiselec mp_abisc', true },
    { 'm', 'ABILITIES', 'mp_mnabi', true }, { 'm', 'SYNTHESIS', 'cmbhwin', true },
    { 'm', 'PARTY', 'prty2 prty3 prty4 prty5 prty5us prty5fr prty5de prty6 prty7 prty8', true },
    { 'm', 'UNITY', 'ut_menu', true }, { 'm', 'MERIT POINTS', 'merit1 merit2 merit3', true },
    { 'm', 'REGION INFO', 'region', true }, { 'm', 'MAP', 'map0 mapscan', true }, { 'm', 'BAZAAR', 'bazaar', true },
    { 'm', 'STORAGE', 'mnstorag itmstora mcrmogc', true }, { 'm', 'MACRO BOOKS', 'mcrselec', true }, { 'm', 'EQUIPMENT SETS', 'mcres20', true },
    { 'm', 'OPTIONS', 'mgcsortw blusortw abisortw itmsortw itmsort2 emosortw mcresmn mcrselop mcrbedit mcrledit', true },
    { 'm', 'LINKSHELL', 'lscswin link1 link2 link3 link4 link5 link6 link7 link8 link9 link10 link11 link12 link13', true },
    { 'm', 'SEARCH', 'searchjo searchle searchna searchra scindex scsibori scchar scname scmlev scoption sccomite sccomls sccompar', true },
    { 'm', 'AUCTION HOUSE', 'auc1 auc2 auc3 auc4 aucweapo aucarmor aucmagic aucammo aucmater aucfood aucmeals aucitem', true },
    { 'm', 'SORT', 'wepsort armsort', true },
};
for _, d in ipairs(MENUS) do
    for name in d[3]:gmatch('%S+') do L.add(name, { group = d[1], title = d[2], deep = d[4] }); end
end
L.menus.mcrselec.raw, L.menus.mcres20.raw = true, true;                                         -- (names you gave: left as they are)
for _, name in ipairs({ 'quest00', 'miss00', 'missiton' }) do L.add(name, { group = 't', deep = true, text = true }); end

-- The game's windows that aren't menus: the keys being on one of these is nobody's menu
L.HUD = { partywin = true, targetwi = true, buff = true, logwindo = true, inline = true, helpwind = true, titlewin = true, netstat = true };

-- Windows you type in (the macro editor, the macro bar being edited, a comment, a letter, an amount): the game's own, recoloured
local TYPED = { macro = true, comment = true, stringdl = true, post1 = true, post2 = true, money = true, passinpu = true, trade = true };
function L.typed(name) return TYPED[name] == true or name:find('^mcr%d?ed') ~= nil; end

-- The game's short words, whole
L.WORDS = { ['Job Abil.'] = 'Job Abilities', ['Weapon Skl.'] = 'Weapon Skills', ['Ranged Atk.'] = 'Ranged Attack',
    ['Combat Skl.'] = 'Combat Skills', ['Magic Skl.'] = 'Magic Skills', ['Craft Skl.'] = 'Craft Skills' };
-- A command as YunaUI writes it. The game's small letters leave out the space: "RegionInfo", "Mog Wardrobe2"
function L.word(s)
    s = L.WORDS[s] or s;
    s = s:gsub('^(Mog %a+)(%d)$', '%1 %2');
    s = s:gsub('(%l)(%u)', '%1 %2');
    return s;
end

-- Edit Mode with no menu up: each group's pretend one, drawn as this menu with these rows (q: its first is the question)
L.SAMPLE = {
    { group = 'q', as = 'query', rows = { 'Where will you go?', 'Home Point #1', 'Home Point #2', 'Nowhere' } },
    { group = 'a', as = 'playermo', rows = { 'Attack', 'Magic', 'Abilities', 'Items' } },
    { group = 'm', as = 'menuwind', rows = { 'Status', 'Equipment', 'Magic', 'Items', 'Abilities', 'Party', 'Trade', 'Search' } },
};
return L;
