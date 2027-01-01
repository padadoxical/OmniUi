-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- GPL-3.0 with an attribution term: keep this credit (see NOTICE and LICENSE).
-- Japanese localization: Tsukasa (yunaui_jp.lua, yunaui_lang.lua; the [JP] lines) - https://github.com/Tsukasa-17/yunaui-jp
addon.name    = 'omniui';
addon.author  = 'padadoxical';
addon.version = '0.9.49';
addon.desc    = 'OmniUI: target bar, party and alliance lists, chat, your bars, gear strip, pet bar, cooldowns and a damage meter, in one style.';
addon.link    = '';

-- YunaUI is a VanaCore addon: VanaCore\addons\vanacore\yunaui. Loaded any other way (as an Ashita addon, where `vana`
-- isn't there) it says so and does nothing else. Its code uses Ashita's addon API names: native.lua sets them up first,
-- from VanaCore's own Ashita layer.
if rawget(_G, 'vana') == nil then
    print('OmniUI needs VanaCore.');
    return;
end
if rawget(_G, 'AshitaCore') == nil then
    local src = (debug.getinfo(1, 'S').source or ''):gsub('^@', '');
    local dir = src:match('^(.*)[\\/][^\\/]+$') or (vana.paths.addons .. '\\vanacore\\omniui');
    assert(loadfile(dir .. '\\native.lua'))(dir);
end

require('common');
local imgui    = require('imgui');
local settings = require('settings');
local chat     = require('chat');
local ffi      = require('ffi');
local d3d      = require('d3d8');

-- The first load: the install screen (omniinstall.lua) alone, then loaded again.
do
    local dir_ = (addon.path:gsub('[\\/]+$', ''));
    local s_ = dir_:find('\\', 1, true) and '\\' or '/';
    local f_ = io.open(dir_ .. s_ .. 'installed.txt', 'rb');
    if not f_ then                                                   -- (its settings are there: it has been set up here before - no install screen again)
        local ok_, was_ = pcall(function() return ashita.fs.exists((AshitaCore:GetInstallPath():gsub('[\\/]+$', '')) .. '\\config\\addons\\omniui'); end);
        if ok_ and was_ then
            f_ = { close = function() end };
            pcall(vana.fs.write, dir_ .. s_ .. 'installed.txt', 'OmniUI was already set up here. Delete this file to see the install screen again.');
        end
    end
    if f_ then f_:close(); else dofile(dir_ .. s_ .. 'omniinstall.lua'); return; end
end

-- The themes (omnitheme.lua): Omni, Dark, Pearl. Every file after this gets ImGui through them
OMNI_THEME = assert(loadfile((addon.path:gsub('[\\/]+$', '')) .. '/omnitheme.lua'))();
OMNI_THEME.root = (addon.path:gsub('[\\/]+$', ''));
imgui = OMNI_THEME.hook(imgui);
pcall(function() package.loaded.imgui = imgui; end);                -- (equip.lua and dps.lua ask for it themselves)

-- The game in Japanese (its text is Shift-JIS, in Japanese): YunaUI turns it into UTF-8 where it draws or measures
-- text, and merges a Japanese font into its own (load_fonts). A japanese.flag file in YunaUI's folder forces it.
YUI_JP = false;
pcall(function()
    local z = vana.ashita.string('zones.names', 230, 0) or '';      -- (Southern San d'Oria: in Japanese, not ASCII)
    YUI_JP = z:find('[\128-\255]') ~= nil;
end);
pcall(function() local f = io.open(addon.path .. '/japanese.flag', 'rb'); if f then f:close(); YUI_JP = true; end end);
local JP;                                                            -- [JP] Japanese localization by Tsukasa (yunaui_jp.lua, yunaui_lang.lua): the
do                                                                   --  [JP] lines below; in English it does nothing. Its files missing or broken:
    local ok_, m_ = pcall(require, 'omni_jp');                     --  a stand-in that leaves every text as it is - YunaUI never fails for it
    if ok_ and type(m_) == 'table' and pcall(m_.boot) then JP = m_; end
    if JP == nil then
        local same = function(x) return x; end;
        local none = function() end;
        JP = { t = same, msg = same, psize = same, fsize = same, fit = same, mb = function() return false; end,
               item_name = function(_, n) return n; end, exit_name = function(_, _, n) return n; end, command = function() return false; end,
               wrap_dl = none, timers = none, loot = none, panel_wfs = none, size_ui = none, settings_ui = none, fonts = none };
    end
end
YUI_U8C, YUI_U8N = {}, 0;
function YUI_U8OK(s)                                                 -- (already UTF-8: YunaUI's own text, or text turned once)
    local i, n = 1, #s;
    while i <= n do
        local c = s:byte(i);
        if c < 0x80 then i = i + 1;
        elseif c >= 0xC2 and c <= 0xDF then
            local d = s:byte(i + 1);
            if not d or d < 0x80 or d > 0xBF then return false; end
            i = i + 2;
        elseif c >= 0xE0 and c <= 0xEF then
            local d, e = s:byte(i + 1, i + 2);
            if not e or d < 0x80 or d > 0xBF or e < 0x80 or e > 0xBF then return false; end
            i = i + 3;
        else return false; end
    end
    return true;
end
function YUI_U8(s)                                                   -- (the game's Shift-JIS text as UTF-8; anything else as it is)
    if not YUI_JP or type(s) ~= 'string' or not s:find('[\128-\255]') then return s; end
    local c = YUI_U8C[s];
    if c then return c; end
    c = s;
    if not YUI_U8OK(s) then
        local ok, r = pcall(vana.encoding.from_shift_jis, s);
        if ok and type(r) == 'string' then c = r; end
    end
    if YUI_U8N > 4000 then YUI_U8C, YUI_U8N = {}, 0; end
    YUI_U8C[s], YUI_U8N = c, YUI_U8N + 1;
    return c;
end
if YUI_JP then                                                       -- (ImGui's own text calls: the same)
    local base = imgui;
    imgui = setmetatable({
        CalcTextSize = function(t, ...) return base.CalcTextSize(YUI_U8(t), ...); end,
        Text = function(t, ...) return base.Text(YUI_U8(t), ...); end,
        TextUnformatted = function(t, ...) return base.TextUnformatted(YUI_U8(t), ...); end,
        TextWrapped = function(t, ...) return base.TextWrapped(YUI_U8(t), ...); end,
        TextColored = function(col, t, ...) return base.TextColored(col, YUI_U8(t), ...); end,
    }, { __index = base });
end

-- Is this font able to be pushed at any size (VanaCore's ImGui)? Asked once per font, safely.
YUI_FONTNEW = YUI_FONTNEW or setmetatable({}, { __mode = 'k' });
YUI_NEWFONT = function(f)
    if f == nil then return false; end
    local v = YUI_FONTNEW[f];
    if v == nil then
        local ok, ls = pcall(function() return f.LegacySize; end);
        v = (ok and ls ~= nil) and true or false;
        pcall(function() YUI_FONTNEW[f] = v; end);
    end
    return v;
end

----------------------------------------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------------------------------------
local defaults = T{
    logo_x = 700, logo_y = 600, logo_size = 72, fan_right = false, fan_room = false,
    win_x = 240, win_y = 160,
    target = true, target_x = -1, target_y = 60, target_w = 520,
    party = true, party_fish = true, party_x = 1600, party_y = 450, buffs_left = false,  -- [FISH]
    alliance = true, alliance_x = 40, alliance_y = 250, ally2_x = 330, ally2_y = 250, ally1_scale = 0.75, ally2_scale = 0.75, party_cols = 1, ally1_cols = 1, ally2_cols = 1, party_gap = 0,
    barfx = 'none', barfx_target = 'same', barfx_party = 'same', barfx_alliance = 'same', barfx_equip = 'same', barfx_pet = 'same', barfx_alpha = 1.0, barfx_size = 0.6,
    map_frame = 'glass', strip_under = 'free', strip_fx = 'none', strip_fit = true, strip_cols = 4, strip_icon = 26, strip_dim = 0.35, strip_swap_only = false, strip_x = -1, strip_y = -1,
    equip_look = 'strip', doll_x = -1, doll_y = -1, doll_scale = 1.0, doll_slot = 34, doll_alpha = 0.85, ring_radius = 175, center_size = 1.3, portal_strength = 1.0,
    buffs = true, job_icons = 'hats', icon_scale = 1.0, arrow_scale = 1.0, target_mark = 'flare', flare_try = false, glow_style = 4, glow_anim = 'still', inferno_try = false, glow_bright = 1.3, glow_len = 1.0, buff_set = 'XIView_Elemental', crisp_try = false, tets_pick = false, pixel_try = false, remaster_try = false, elem_try = false, hat_anim = 'float', bar_fx = 'still',
    subtarget = true, sub_x = 560, sub_y = 140, sub_w = 300, sub_scale = 1.0,
    enemylist = true, enemy_x = 1500, enemy_y = 200, enemy_w = 200, enemy_scale = 1.0, enemy_max = 8,
    castbar = true, cast_x = -1, cast_y = -1, cast_w = 300, cast_h = 5, cast_scale = 1.0, cast_fx = 'same',
    gil = true, gil_x = -1, gil_y = -1, bag = true, bag_x = -1, bag_y = -1, gb_scale = 1.0, bag_style = 'row',
    petbar = true, pet_x = -1, pet_y = -1, pet_scale = 1.0, pet_w = 260, pet_recasts = true, pet_target = true, pet_anim = true, pet_fx = 'fade',
    timers = true, timer_x = -1, timer_y = -1, timers_scale = 1.0, timers_w = 260, timers_h = 4, timers_max = 10, timers_abils = true,
    timers_spells = true, timers_flash = true, timers_up = false, timers_fmt = 'short', timers_fx = 'same',
    expbar = true, exp_x = -1, exp_y = -1, exp_w = 520, exp_scale = 1.0,
    chat = true, chat_x = 20, chat_y = 720, chat_w = 620, chat_h = 260, chat_size = 16,
    chat_split = false, chat2_x = 660, chat2_y = 720, chat2_w = 520, chat2_h = 260,
    chat3 = false, chat3_x = -1, chat3_y = -1, chat3_w = 460, chat3_h = 260, c3_tell = true, c3_ls = true, c3_ls2 = true,
    c3_party = false, c3_say = false, c3_shout = false, c3_unity = false,
    cm_tell = true, cm_ls = true, cm_ls2 = true, cm_party = true, cm_say = true, cm_shout = true, cm_unity = true,
    chat_fade = true, spine_edge_anim = 'shine', card_shape = 'blade', card_theme = 'pearl', card_fx = 'sheen', card_low = true, card_shake = true, mb_scale = 1.0, tag_look = 'role', target_buff_scale = 1.0, target_name_scale = 1.0, ecast_font = 1.0, target_look = 'dd2', spine_line = true, ecast_scale = 0.75, spine_trace = true, card_style = 'clean', bracket_look = 'glass', card_h = 1.0, fan_scale = 1.0, hp_outline = true, target_hp_color = 'pink', party_look = 'spine', spine_edge = 'thin', spine_edge_col = 'black', ally1_icon = 1.0, ally2_icon = 1.0, ally_anchor = false, ally_select_fx = 'chroma', ally_style = 'full', ally_smart_hp = 75, strip_show = true, hp_color = 'pink', fight_info = true, fan_layout = 'fan', fan_shape = 'blade', fan_accent = 'slash', fan_tint = 'dark', target_bar_h = 4, fan_place = 'bar', ecast_place = 'bar', fan_x = -1, fan_y = -1, ecast_x = -1, ecast_y = -1, buffs_off = {}, party_bar_h = 3, party_vgap = 0, chat_save = false, chat_gap = 6, chat_outline = 'outline', chat_ground = true, chat_ground_a = 0.5, chat_linebg = true, party_dim_far = true, party_range = 20.8, party_dist = true, party_buff_side = 'left', party_buff_row = 8, exp_text = 1.0, target_fx = 'blade', minimap = true, map_size = 220, map_zoom = 60, map_mobs = true, map_gp = true, map_hpsg = true, map_npcs = false, mob_icon_scale = 1.6, mob_info = true, bigmap_size = 640, map_color = 'white', map_title = 'fade', map3d_size = 560, map_style = '2d', map3d_follow = true, map_ground = 'none', map_replace = false, map_arrow_color = 'lines', map_lines = 'hp', chat_time_dim = true, chat_hold = 12, chat_bright = 1.0, chat_tab = 1, chat_anim = true, chat_feed = true, chat_bubbles = true, chat_fade_old = true, chat_fade_w1 = true, chat_fade_w2 = true, chat_fade_w3 = true, chat_f_others = true, chat_f_debuff = true, chat_f_wear = true, cf_w_me = true, cf_w_party = true, cf_w_alliance = true, cf_w_trust = true, cf_w_monster = true, cf_w_npc = true, cf_t_melee = true, cf_t_ranged = true, cf_t_magic = true, cf_t_uses = true, cf_t_healing = true, cf_t_defence = true, cf_t_effects = true, cf_t_items = true, cf_cols = false, party_zone = true, loot_win = true, loot_scale = 1.0, loot_coin_scale = 1.0, chat_time_sec = false, chat_time_12 = false, chat_time_case = 'lower', target_bar_anim = true, map_hub = false, chat_look = 'clear', head_bars = 'fixed', head_fight = false, head_bars_scale = 1.0, head_bars_y = 0, head_nums = 'always', hl_path = 'elbow', hl_line = 'neon', hl_lcol = 'match', hl_lw = 0.6, hl_rest = 'hide', hl_pulse = false, hl_head = 'none', hl_icon = 'diamond', hl_isz = 0.65, hl_mcol = 'gold', hl_fcol = 'mint', hl_ianim = 'pulse', hl_fan = 0.8, show_fan = true, show_mb = true, hl_pct = 1.0, hl_cast = 0.8, hl_tot = 0.8, hl_hidename = true, hl_claim = true, map_tilt = true, party_buff_ffxi = true, party_tag_col = 'job', party_hp_th = 1.0, party_mp_th = 1.0, target_buff_tips = true, buff_tip_scale = 1.0, member_bars_who = 'alliance', mb_hpcol_hex = 'gold', mb_hpcol_vex = 'green', buff_timer_scale = 1.0, tp_sound = true, tp_sound_vol = 0.6, loot_voice = true, loot_voice_vol = 0.8, tarrow = true, macrobar = true, mb_show = 'hold', mb_always = false, mb_pad = 'hold', mb_btn = 'l2', mb_scale = 1.0, mb_look = 'strip', mb_style = 'cards', hp_by_job = false, mb_timers = true, mb_wave = 'bars', mb_text = 1.0, mb_both = true, mb_frame = 'arc', mb_view = 'pills', mbp_x = -1, mbp_y = -1, mb_brush = 'all', mb_layout = 'lens', mb_wcol = 'gold', mb_nstyle = 'wave', mb_wavecol = 'job', mb_sound = true, mb_snd_vol = 0.6, mb_voice = true, mb_voice_vol = 0.8, mb_cards_at = 'feet', mb_dn = 'hd_circle', mb_dh = 'hd_sigil', mb_x = -1, mb_y = -1, mbs_x = -1, mbs_y = -1, mbc_x = -1, mbc_y = -1, chat_panel_a = 0.72, chat_msg_gap = 5,  map_dock = true, enemy_buff_scale = 1.0, enemy_buff_text = 1.0, chat_tab_reset = true, chat_rounds = true, hex_party = true, setup_done = false,
    hide_game_chat = true, chat_time = false, hide_game_input = false, chat_typing = true, min_anim = 'fly', dps_backdrop = 0.55, dps_title_b = 1.0, dps_detail_b = 1.0,
    target_scale = 1.0, party_scale = 1.0, alliance_scale = 1.0, buff_scale = 1.0,
    game_menus = true, game_windows = true, gm_scale = 1.0, gm_alpha = 0.92,
    omni_bars = true, ob_show = 'always', ob1_size = 1.0, ob2_size = 1.0, ob_gap = 6, ob_names = true, ob_keys = true, ob_empty = true, ob_label = true, ob_pic = 'job', ob_tint = 'orange', omni_jobhp = true, omni_meter = true, om_size = 1.0, om_rows = 6, om_dps = true, om_dark = 0.62,
    omni_tip = true, tip_at = 'menu', tip_size = 1.0, tip_x = -1, tip_y = -1, tipi_x = -1, tipi_y = -1, omni_you = true, oy_size = 1.0, ot_size = 1.0, corners = 'round', oy_thick = 1.0, ot_thick = 1.0, party_thick = 1.0, ally_thick = 1.0, enemy_thick = 1.0, target_thick = 1.0, sub_thick = 1.0, pet_thick = 1.0, timers_thick = 1.0, omni_party = true, op_buffs = true, omni_enemy = true, omni_loot = true, omni_compass = true, oc_size = 1.0, oc_look = 'camera', oc_party = true, oc_place = true, omni_map = true, ow_size = 1.0, ow_look = 'paint', ow_me = 'mandy', ow_cone = true, oc_sign = 1, omni_setup = false, os_step = 1, omni_theme = 'omni', omni_fx = true, omni_target = true, omni_cast = true, omni_timers = true, omni_pet = true, omni_chain = true, sc_size = 1.0, sc_dark = 0.7, omni_gear = true, omni_letters = true, omni_effects = true, omni_mob = true, mobc_size = 1.0, mobc_rows = 6, mobc_drops = true, mobc_fight = false, fx_size = 1.0, fx_cols = 16, omni_helpbar = false, chat_combat = 'tab',
    locked = false, panel_scale = 1.0, panel_alpha = 0.95, mini_x = -1, mini_y = -1,
    scale = 1.0,
};
local cfg = settings.load(defaults);
-- OmniUI's other files: each run here at its place, with the locals it shares; told when the settings become another character's
local PART = { told = {} };
function PART.cfg(fn) PART.told[#PART.told + 1] = fn; end
local function part(file, ...) return assert(loadfile((addon.path:gsub('[\\/]+$', '')) .. '\\' .. file))(PART, ...); end
cfg.thanks_v1, cfg.welcomed, cfg.setup_done, cfg.mode_v1, cfg.mode_v2, cfg.mode_v3 = true, true, true, true, true, true;   -- (OmniUI has its own first time card: omnihud.lua)
settings.register('settings', 'yui_settings', function(s) if s ~= nil then cfg = s; for _, fn in ipairs(PART.told) do fn(s); end cfg.thanks_v1, cfg.welcomed, cfg.setup_done, cfg.mode_v1, cfg.mode_v2, cfg.mode_v3 = true, true, true, true, true, true; end end);
-- Settings shared between characters: when another character copies its settings into ours (the COPY button), our
-- settings file changes under us; every 2 s we look (and before every save), and if it did, we take the new settings at once (windows move
-- too). WATCH.own / WATCH.eq hold what the files said the last time we looked or saved.
local WATCH = { at = 0, own = nil, eq = nil, move = 0 };
-- Edit Mode (GENERAL > LAYOUT > EDIT MODE, or /yui edit): every piece shows (with a pretend one where needed), a grid and
-- the screen's middle lines appear, and a piece you drag shows pink-to-violet guides when it lines up with another one
-- or the middle; let go and it snaps there (or to the grid)
local EDIT = { on = false, guides = {}, drag = nil };
local function own_file(name)
    local ok, data = pcall(function()
        local p = AshitaCore:GetMemoryManager():GetParty();
        local path = AshitaCore:GetInstallPath():gsub('[\\/]+$', '') .. string.format('\\config\\addons\\omniui\\%s_%d\\%s',
            p:GetMemberName(0) or '', p:GetMemberServerId(0) or 0, name);
        local f = io.open(path, 'rb');
        if f == nil then return nil; end
        local d = f:read('*a'); f:close();
        return d;
    end);
    return ok and data or nil;
end
local function save()
    if WATCH.own ~= nil then                                         -- (settings copied in from another character since we last looked: taken next frame -
        local disk = own_file('settings.lua');                       --  saving now wrote our old ones over them, the copy lost: it took several tries)
        if disk and disk ~= WATCH.own then WATCH.at = 0; return; end
    end
    YUI_NSAVE = (YUI_NSAVE or 0) + 1;                                -- (/yui prof: how often the settings are written)
    settings.save();
    WATCH.own = own_file('settings.lua');                          -- our own change: not "from outside"
end
local function msg(t)
    t = JP.msg(t);   -- [JP]
    print(chat.header(addon.name):append(chat.message(t)));
    if YUI_CHAT_ADD and cfg and cfg.chat then pcall(YUI_CHAT_ADD, 1, '[omniui] ' .. tostring(t)); end   -- (YunaUI's own chat too: an addon's own lines never come back to it -
end                                                                  --  /yui screen showed nothing in game)
-- Errors also go to a file (yunaui-errors.txt in the addon's folder): with the game's chat hidden they can't always
-- be seen in game
YUI_ERRSEEN = {};
YUI_ERRLOG = function(where, err)
    local e = tostring(err);
    if YUI_ERRSEEN[e] then return; end
    YUI_ERRSEEN[e] = true;
    pcall(function()
        local f = io.open((addon.path:gsub('[\\/]+$', '')) .. '\\omniui-errors.txt', 'a');
        if f then f:write(os.date('%Y-%m-%d %H:%M:%S') .. '  [' .. where .. ']  ' .. e .. '\n'); f:close(); end
    end);
end

-- YunaEquip, now part of YunaUI: its code is equip.lua, its pictures and fonts are in the equip folder. It reads
-- YunaUI's bar effect through YUI_BAR_FX, and asks for its settings tab with YUI_OPEN_EQUIP.
YUI_EQ_PATH = (addon.path:gsub('[\\/]+$', '')) .. '\\equip';
YUI_BAR_FX = function() return cfg.bar_fx or 'flow'; end
do
    local ok, err = pcall(require, 'equip');
    if not ok then print('[omniui] OmniUI gear part failed to load: ' .. tostring(err)); YUI_ERRLOG('load equip', err); end
end
-- The Damage Meter (it was the separate YunaDPS addon): dps.lua, settings in its own dps.lua, the DAMAGE METER tab
do
    local ok, err = pcall(require, 'dps');
    if not ok then print('[omniui] Damage Meter part failed to load: ' .. tostring(err)); YUI_ERRLOG('load dps', err); end
end

----------------------------------------------------------------------------------------------------
-- Look: YunaGearOpt's palette, fonts and controls
----------------------------------------------------------------------------------------------------
local C = {
    bg       = { 0.061, 0.141, 0.269, 1.00 },
    frame    = { 0.176, 0.196, 0.271, 1.00 },
    frame_hi = { 0.220, 0.243, 0.333, 1.00 },
    border   = { 0.560, 0.620, 1.000, 0.12 },
    line     = { 0.700, 0.750, 1.000, 0.08 },
    gold     = { 0.490, 0.557, 1.000, 1.00 },   -- YGO's periwinkle accent
    ice      = { 0.550, 0.880, 1.000, 1.00 },
    text     = { 0.910, 0.922, 0.957, 1.00 },
    muted    = { 0.545, 0.576, 0.667, 1.00 },
    rall     = ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15,   -- round all corners (0 = none in this ImGui)
    rleft    = ImDrawFlags_RoundCornersLeft or ImDrawCornerFlags_Left or 5,   -- round the left corners only
    acc      = { 0.74, 0.66, 0.95, 1.00 },      -- the settings panel's accent: a soft lavender
    pbg      = { 0.043, 0.099, 0.189 },          -- the panel: near-black with a hint of violet
    pframe   = { 0.165, 0.158, 0.205 },
    ps       = 1, wfs = 1,                       -- panel size, and the window font scale it runs at
    hp       = { 1.000, 0.36, 0.62 },            -- the HP bars: pink to magenta
    hp2      = { 0.86, 0.24, 0.86 },
    hpb1     = { 1.000, 0.36, 0.62 },            -- your / party / alliance HP bars (BARS > HP bar colour: Pink or Red)
    hpb2     = { 0.86, 0.24, 0.86 },
    mp       = { 0.40, 0.55, 1.00 },             -- the MP bars: blue to violet
    mp2      = { 1.0, 0.62, 0.18 },
};
function C.empty(t) for k in pairs(t) do t[k] = nil; end end
-- The gold look's accent, as picked (BARS > HP bar colour): Gold, or Void red - then every gold YunaUI draws (frames, titles,
-- lines, the minimap, the chat's edge, the meter, the pool...) turns red, and its palest golds and creams white: red and
-- white. Oranges and reds stay (HP warnings), and other colours too. YUI_TINT_ON is set by C.apply_hp.
YUI_TINT_ON = false;
YUI_TINT_W = false;
function YUI_TINTW(f, ...)                                           -- (f drawn with gold turned white)
    local o = YUI_TINT_W; YUI_TINT_W = true;
    local ok, e = pcall(f, ...);
    YUI_TINT_W = o;
    return ok, e;
end
function YUI_NOTINT(f)                                              -- (f always drawn in its own colours - the chat's words: never the theme's)
    return function(...)
        local o = YUI_TINT_ON; YUI_TINT_ON = false;
        local r = { pcall(f, ...) };
        YUI_TINT_ON = o;
        if not r[1] then error(r[2], 0); end
        return unpack(r, 2, table.maxn(r));
    end
end
function YUI_U4K(r, g, b, a)                                         -- (a colour kept as it is - the gil coin stays gold)
    local o = YUI_TINT_ON; YUI_TINT_ON = false;
    local c = imgui.GetColorU32({ r, g, b, a });
    YUI_TINT_ON = o;
    return c;
end
function YUI_TINT(r, g, b)
    local mx = math.max(r, g, b);
    if mx <= 0.05 or r < g or g < b then return r, g, b; end         -- (gold: red the most, then green, then blue)
    local mn = b;
    local s = (mx - mn) / mx;
    if s < 0.22 then return r, g, b; end                             -- (near grey: kept)
    local h = 60 * (g - b) / (mx - mn);                              -- (its hue, 0 red .. 60 yellow)
    if h < 36 or h > 62 then return r, g, b; end                     -- (oranges and reds kept - the HP warnings)
    if h > 48 and s > 0.6 then return r, g, b; end                   -- (a strong yellow kept too: the HP warning's outline under 75%, as in Gold)
    if YUI_TINT_W or mn / mx > 0.55 then local w = mx * 0.98; return w, w, w * 1.0; end   -- (a pale gold / cream - or anything in a white place: white)
    local s2 = math.min(1, s * 1.10);                                -- (a gold: red - bright, not dark)
    return mx, mx * (1 - s2), mx * (1 - s2) * 1.08;
end
local U32S_ = { 0, 0, 0, 1 };
local function u32(c)                                              -- (with Void red picked: its gold turned red / white, as U4)
    if YUI_TINT_ON and c[1] then U32S_[1], U32S_[2], U32S_[3] = YUI_TINT(c[1], c[2], c[3]); U32S_[4] = (c[4] or 1) * (YUI_ADIM or 1); return imgui.GetColorU32(U32S_); end
    if YUI_ADIM and c[1] then U32S_[1], U32S_[2], U32S_[3], U32S_[4] = c[1], c[2], c[3], (c[4] or 1) * YUI_ADIM; return imgui.GetColorU32(U32S_); end   -- (BARS > Enemy plates: the ones you don't target, faded)
    return imgui.GetColorU32(c);
end
-- Frame cost (VanaCore's findings): no Lua table made per draw call. U4(r, g, b, a) is u32({ r, g, b, a }) through one
-- scratch table; DL.L(dl, x, y, x2, y2, ...) is dl:AddLine({ x, y }, { x2, y2 }, ...) through scratch points (the binding
-- reads them during the call and keeps nothing). The arguments are all worked out before a call fills its scratch.
local U4, DL;
do
    local c4, P1, P2, P3, P4 = { 0, 0, 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 };
    U4 = function(r, g, b, a) if YUI_TINT_ON then r, g, b = YUI_TINT(r, g, b); end c4[1], c4[2], c4[3], c4[4] = r, g, b, a * (YUI_ADIM or 1); return imgui.GetColorU32(c4); end
    DL = {};
    function DL.L(d, a, b, c, e, ...) P1[1], P1[2], P2[1], P2[2] = a, b, c, e; return d:AddLine(P1, P2, ...); end
    function DL.R(d, a, b, c, e, ...) P1[1], P1[2], P2[1], P2[2] = a, b, c, e; return d:AddRect(P1, P2, ...); end
    function DL.RF(d, a, b, c, e, ...) P1[1], P1[2], P2[1], P2[2] = a, b, c, e; return d:AddRectFilled(P1, P2, ...); end
    function DL.RFM(d, a, b, c, e, ...) P1[1], P1[2], P2[1], P2[2] = a, b, c, e; return d:AddRectFilledMultiColor(P1, P2, ...); end
    function DL.C(d, a, b, ...) P1[1], P1[2] = a, b; return d:AddCircle(P1, ...); end
    function DL.CF(d, a, b, ...) P1[1], P1[2] = a, b; return d:AddCircleFilled(P1, ...); end
    function DL.T(d, a, b, col, t, ...) P1[1], P1[2] = a, b; return d:AddText(P1, col, YUI_U8(t), ...); end
    function DL.TF(d, a, b, c, e, f, g, ...) P1[1], P1[2], P2[1], P2[2], P3[1], P3[2] = a, b, c, e, f, g; return d:AddTriangleFilled(P1, P2, P3, ...); end
    function DL.I(d, t, a, b, c, e, f, g, h, k, ...) P1[1], P1[2], P2[1], P2[2], P3[1], P3[2], P4[1], P4[2] = a, b, c, e, f, g, h, k; return d:AddImage(t, P1, P2, P3, P4, ...); end
    function DL.I2(d, t, a, b, c, e, ...) P1[1], P1[2], P2[1], P2[2] = a, b, c, e; return d:AddImage(t, P1, P2, ...); end
end
JP.wrap_dl(DL);   -- [JP]
OMNI_THEME.wrap(DL);
-- Every clip area goes through here: inside the screen, on whole pixels and at least 1 px. Plain Ashita (DirectX 8)
-- can't draw with one bigger than the screen (every window after it vanishes, the settings too), and one partly off the
-- screen, on half pixels or with no size makes every addon's window shake (as equip.lua's JOBS.clip already knew).
C.SCR = { t = -9, w = 0, h = 0 };
function C.screen()                                                  -- (the size YunaUI draws in = VanaCore's interface size (vana.ui.screen): ImGui's own
    local ds = imgui.GetIO().DisplaySize;                            --  can be half of it (a 4K screen scaled by Windows: the bar cut off) or bigger than it
    local w, h = math.floor((ds and tonumber(ds.x)) or 1920), math.floor((ds and tonumber(ds.y)) or 1080);   --  (3840 x 2160 said, 2560 x 1440 drawn), and
    local S, now = C.SCR, os.clock();                                --  the window's picture can be bigger too: taking the biggest put every piece off
    if now - S.t > 1 then                                            --  the screen, out of reach even in Edit Mode - Byegawd)
        S.t, S.w, S.h, S.cw, S.ch = now, 0, 0, 0, 0;
        pcall(function() local a, b = vana.ui.screen(); S.w, S.h = tonumber(a) or 0, tonumber(b) or 0; end);
        pcall(function() local i = vana.window.info(); S.cw, S.ch = tonumber(i.client_width) or 0, tonumber(i.client_height) or 0; end);
    end
    if cfg.screen_mode == 'imgui' then return w, h; end              -- (GENERAL > Screen size: a way out for a PC where the guess is wrong)
    if cfg.screen_mode == 'big' then return math.max(w, S.w, S.cw), math.max(h, S.h, S.ch); end
    if cfg.res_follow ~= false then                                  -- (Follow the resolution: the size it last accepted, until it accepts another - a size
        local aw, ah = tonumber(cfg.res_w) or 0, tonumber(cfg.res_h) or 0;   --  said for a moment (an alt-tab, the game minimized) squeezed every window
        if aw >= 320 and ah >= 240 then return math.floor(aw), math.floor(ah); end   --  into it at once, before the change was even taken: the layout was lost)
    end
    if S.w > 200 and S.h > 200 then return math.floor(S.w), math.floor(S.h); end   -- (VanaCore's interface size: what ImGui and the mouse work in)
    return math.max(w, S.cw), math.max(h, S.ch);                     -- (not told yet - the first frame, an old VanaCore: the biggest, as before)
end
function YUI_GS() return math.max(0.5, math.min(4, tonumber(cfg.scale) or 1)); end   -- GENERAL > Size of everything (equip.lua's bars too)
-- GENERAL > SIZE > Follow the resolution: VanaCore's interface size (vana.ui.screen) watched; when it changes - the
-- resolution changed in VanaCore - every piece is resized by the same amount (Size of everything) and moved to the same
-- place in proportion (right edge stays at the right edge), so the UI looks the same at 1080p, 1440p or 4K. The first
-- time it only notes the size: a look already set stays exactly as it is. Your own sizes stay yours, on top.
C.RES = { PX = { chat = true, chat2 = true, chat3 = true } };
function C.res_now()
    local w, h = 0, 0;
    pcall(function() local a, b = vana.ui.screen(); w, h = tonumber(a) or 0, tonumber(b) or 0; end);
    return math.floor(w), math.floor(h);
end
function C.res_apply(ow, oh, nw, nh)                                -- (from one interface size to another: sizes by the height, places in proportion)
    local k = nh / oh;
    local kx, ky = nw / ow, nh / oh;
    cfg.scale = math.max(0.5, math.min(4, (tonumber(cfg.scale) or 1) * k));
    cfg.party_bot = nil;                                             -- (PARTY > Grow upward: its bottom taken again at its new place)
    for key, v in pairs(cfg) do
        if type(key) == 'string' and type(v) == 'number' then
            local base = key:match('^(.+)_x$');
            if base and type(cfg[base .. '_y']) == 'number' and v >= 0 and cfg[base .. '_y'] >= 0 then
                cfg[key] = math.floor(v * kx + 0.5);
                cfg[base .. '_y'] = math.floor(cfg[base .. '_y'] * ky + 0.5);
            end
            local wb = key:match('^(.+)_w$');                        -- (a window's own width and height in pixels: the chats' - by the same amount)
            if wb and C.RES.PX[wb] and type(cfg[wb .. '_h']) == 'number' and v > 0 and cfg[wb .. '_h'] > 0 then   -- (only the chats: their sizes are pixels - the cast bar's is times Size already)
                cfg[key] = math.floor(v * k + 0.5);
                cfg[wb .. '_h'] = math.floor(cfg[wb .. '_h'] * k + 0.5);
            end
        end
    end
    pcall(function()                                                 -- (the HP / MP / TP bars - equip.lua: their places; their size is Size of everything's)
        local E = YUI_EQ_GET and YUI_EQ_GET();
        if type(E) ~= 'table' then return; end
        local t = {};
        for _, b_ in ipairs({ 'hpbar', 'mpbar', 'tpbar' }) do
            local x_, y_ = tonumber(E[b_ .. '_x']), tonumber(E[b_ .. '_y']);
            if x_ and y_ and x_ >= 0 and y_ >= 0 then t[b_ .. '_x'], t[b_ .. '_y'] = math.floor(x_ * kx + 0.5), math.floor(y_ * ky + 0.5); end
        end
        if next(t) and YUI_EQ_APPLY then YUI_EQ_APPLY(t); end
    end);
    pcall(function()                                                 -- (the Damage Meter - dps.lua: its own size and place)
        local D = YUI_DPS and YUI_DPS.get and YUI_DPS.get();
        if type(D) ~= 'table' then return; end
        D.size = math.floor(math.max(50, math.min(250, (tonumber(D.size) or 100) * k)) + 0.5);
        if tonumber(D.x) and tonumber(D.y) then YUI_DPS.place(D.x * kx, D.y * ky); else YUI_DPS.save(); end
    end);
    for _, T_ in ipairs({ WATCH.size or {}, WATCH.calm or {} }) do   -- (each window's measured size by the same amount: kept on the screen by its old,
        for _, z in pairs(T_) do                                     --  bigger size for a frame, a window by the edge was pushed off its new place)
            if type(z) == 'table' and tonumber(z[1]) and tonumber(z[2]) then z[1], z[2] = z[1] * k, z[2] * k; end
        end
    end
    C.RES.relay = os.clock();
    WATCH.move = 3;
end
-- The layout as it stands (every place, the chats' sizes, Size of everything, your bars, the Damage Meter), and put back.
-- Kept for each resolution it was used at: coming BACK to a size gives that size's own layout exactly - scaling there and
-- back again lost it (pieces pushed against the edges in between, rounding): a game that reports another size for a
-- moment - alt-tabbing out of full screen - left the chat, party list and target bar off the screen (Byegawd).
function C.res_grab()
    local t = { scale = tonumber(cfg.scale) or 1, pos = {}, t = os.time() };
    for key, v in pairs(cfg) do
        if type(key) == 'string' and type(v) == 'number' then
            local base = key:match('^(.+)_x$');
            if base and type(cfg[base .. '_y']) == 'number' then t.pos[key], t.pos[base .. '_y'] = v, cfg[base .. '_y']; end
            local wb = key:match('^(.+)_w$');
            if wb and C.RES.PX[wb] and type(cfg[wb .. '_h']) == 'number' then t.pos[key], t.pos[wb .. '_h'] = v, cfg[wb .. '_h']; end
        end
    end
    pcall(function()
        local E = YUI_EQ_GET and YUI_EQ_GET();
        if type(E) ~= 'table' then return; end
        t.eq = {};
        for _, k_ in ipairs({ 'hpbar_x', 'hpbar_y', 'mpbar_x', 'mpbar_y', 'tpbar_x', 'tpbar_y' }) do t.eq[k_] = tonumber(E[k_]); end
    end);
    pcall(function()
        local D = YUI_DPS and YUI_DPS.get and YUI_DPS.get();
        if type(D) == 'table' and tonumber(D.x) and tonumber(D.y) then t.dps = { tonumber(D.x), tonumber(D.y), tonumber(D.size) }; end
    end);
    return t;
end
function C.res_put(t)
    cfg.scale = math.max(0.5, math.min(4, tonumber(t.scale) or 1));
    for k_, v in pairs(t.pos or {}) do if type(k_) == 'string' and type(v) == 'number' then cfg[k_] = v; end end
    cfg.party_bot = nil;                                             -- (PARTY > Grow upward: its bottom taken again where it lands)
    pcall(function() if type(t.eq) == 'table' and next(t.eq) and YUI_EQ_APPLY then YUI_EQ_APPLY(t.eq); end end);
    pcall(function()
        local D = YUI_DPS and YUI_DPS.get and YUI_DPS.get();
        if type(D) ~= 'table' or type(t.dps) ~= 'table' or not t.dps[1] then return; end
        if tonumber(t.dps[3]) then D.size = t.dps[3]; end
        YUI_DPS.place(t.dps[1], t.dps[2]);
    end);
    C.RES.relay = os.clock();
    WATCH.move = 3;
end
function C.res_tick()
    if cfg.res_follow == false then return; end
    local R, now = C.RES, os.clock();
    if now - (R.t or -9) < 0.5 then return; end
    R.t = now;
    local w, h = C.res_now();
    if w < 320 or h < 240 then return; end
    local ow, oh = tonumber(cfg.res_w) or 0, tonumber(cfg.res_h) or 0;
    if ow < 320 or oh < 240 then cfg.res_w, cfg.res_h = w, h; pcall(save); return; end   -- (the first time: noted, nothing changes)
    if math.abs(w - ow) <= 2 and math.abs(h - oh) <= 2 then R.seen = nil; return; end
    local away = false;                                              -- (the game minimized: whatever size it says then isn't one you play at)
    pcall(function() local i_ = vana.window.info(); away = type(i_) == 'table' and i_.minimized == true; end);
    if away then R.seen = nil; return; end
    if not R.seen or R.seen[1] ~= w or R.seen[2] ~= h then R.seen = { w, h, now }; return; end   -- (a new size: once it holds for three seconds - not mid-drag of the
    if now - R.seen[3] < 3.0 then return; end                        --  window, not the moment an alt-tab takes)
    R.seen = nil;
    local S = type(cfg.res_snap) == 'table' and cfg.res_snap or {};  -- (each size's own layout: this one kept as it is now, the new size's put back if it has one)
    cfg.res_snap = S;
    S[ow .. 'x' .. oh] = C.res_grab();
    local back = S[w .. 'x' .. h];
    local had = type(back) == 'table' and type(back.pos) == 'table' and next(back.pos) ~= nil;
    if had then C.res_put(back); else C.res_apply(ow, oh, w, h); end
    do                                                               -- (at most four sizes kept: the oldest goes)
        local n_, old_k, old_t = 0, nil, nil;
        for k_, v in pairs(S) do
            if type(v) == 'table' then
                n_ = n_ + 1;
                if k_ ~= (w .. 'x' .. h) and k_ ~= (ow .. 'x' .. oh) and (old_t == nil or (tonumber(v.t) or 0) < old_t) then old_k, old_t = k_, tonumber(v.t) or 0; end
            end
        end
        if n_ > 4 and old_k then S[old_k] = nil; end
    end
    R.n, R.last = (R.n or 0) + 1, string.format('%dx%d -> %dx%d', ow, oh, w, h);   -- (/yui screen and /yui dragdebug say it)
    cfg.res_w, cfg.res_h = w, h;
    pcall(save);
    if had then msg(('Resolution %dx%d: your layout for this size is back. GENERAL > SIZE > Follow the resolution turns this off.'):format(w, h));
    else msg(('Resolution %dx%d: the UI resized to match (Size of everything %.2fx). GENERAL > SIZE > Follow the resolution turns this off.'):format(w, h, tonumber(cfg.scale) or 1)); end
end
function C.cliprect(a, b)
    local w, h = C.screen();
    local x1 = math.floor(math.max(0, math.min(w - 1, a[1])));
    local y1 = math.floor(math.max(0, math.min(h - 1, a[2])));
    local x2 = math.ceil(math.max(x1 + 1, math.min(w, b[1])));
    local y2 = math.ceil(math.max(y1 + 1, math.min(h, b[2])));
    return { x1, y1 }, { x2, y2 };
end
function C.clip(dl, a, b, inter) local p1, p2 = C.cliprect(a, b); dl:PushClipRect(p1, p2, inter); end
function C.iclip(a, b, inter) local p1, p2 = C.cliprect(a, b); imgui.PushClipRect(p1, p2, inter); end
function C.fullclip(dl)                                              -- (drawing outside a window's own box: the whole screen)
    if C.FCLIP then dl:PushClipRect({ C.FCLIP[1], C.FCLIP[2] }, { C.FCLIP[3], C.FCLIP[4] }, false); return; end   -- (a preview in the panel: never past the panel's own box)
    local w, h = C.screen();
    dl:PushClipRect({ 0, 0 }, { w, h }, false);
end

-- Tooltips in YunaUI's style (used by the whole UI, the Damage Meter and the bars too): a dark violet card with
-- rounded corners, a thin violet edge, a pink-to-violet line along the top; the first line white, the rest softer.
function YUI_TIP(t, ts)                                             -- (ts: a size for this tip, 1 = normal)
    t = tostring(t or '');
    t = JP.t(t);   -- [JP]
    if not (imgui.BeginTooltip and imgui.EndTooltip) then imgui.SetTooltip(t); return; end
    if YUI_PANEL_TIP then                                            -- (in the /yui panel: its own glass look - dark warm, round, a soft edge)
        imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 10);
        imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 11, 7 });
        imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1);
        imgui.PushStyleColor(ImGuiCol_PopupBg, { 0.047, 0.109, 0.208, 0.97 });
        imgui.PushStyleColor(ImGuiCol_Border, { 1, 1, 1, 0.14 });
        imgui.PushStyleColor(ImGuiCol_Text, { 1, 1, 1, 0.95 });
        if imgui.BeginTooltip() ~= false then
            imgui.SetWindowFontScale(0.86);
            local first = true;
            for line in (t .. '\n'):gmatch('([^\n]*)\n') do
                if first then imgui.Text(line); else imgui.TextColored({ 1, 1, 1, 0.60 }, line); end
                first = false;
            end
            imgui.SetWindowFontScale(1);
            imgui.EndTooltip();
        end
        imgui.PopStyleColor(3);
        imgui.PopStyleVar(3);
        return;
    end
    ;                           -- (Hex link mode: square corners, a gold edge, the line gold to azure)
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 6);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 7, 3 });       -- (snug: just a little bigger than the text)
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 1);
    imgui.PushStyleColor(ImGuiCol_PopupBg, { 0.029, 0.067, 0.127, 0.96 });
    imgui.PushStyleColor(ImGuiCol_Border, { 1.0, 0.62, 0.18, 0.55 });
    imgui.PushStyleColor(ImGuiCol_Text, { 0.93, 0.92, 0.98, 1 });
    if imgui.BeginTooltip() ~= false then
        imgui.SetWindowFontScale(0.88 * (tonumber(ts) or 1));
        local first = true;
        for line in (t .. '\n'):gmatch('([^\n]*)\n') do
            if first then imgui.Text(line); else imgui.TextColored({ 0.70, 0.68, 0.80, 1 }, line); end
            first = false;
        end
        pcall(function()                                             -- the line along the top, like the HP bar
            local dl = imgui.GetWindowDrawList();
            local wx, wy = imgui.GetWindowPos();
            local ww = imgui.GetWindowSize();
            if type(wx) == 'table' then wx, wy = wx.x or wx[1], wx.y or wx[2]; end
            if type(ww) == 'table' then ww = ww.x or ww[1]; end
            local p1, p2 = imgui.GetColorU32({ 0.95, 0.45, 0.06, 0.9 }), imgui.GetColorU32({ 1.0, 0.62, 0.18, 0.9 });
            DL.RFM(dl, wx + 6, wy + 1, wx + ww - 6, wy + 2, p1, p2, p2, p1);
        end);
        imgui.SetWindowFontScale(1);
        imgui.EndTooltip();
    end
    imgui.PopStyleColor(3);
    imgui.PopStyleVar(3);
end

local fonts = { main = nil, title = nil };
-- CHAT > TEXT > Font: the chat's messages in YunaUI's own font or one of these Windows fonts (players found the
-- YunaUI font hard to read); made when YunaUI loads, so a change needs a reload
C.CHAT_FONTS = {
    { 'omniui', 'OmniUI' }, { 'segoe', 'Segoe UI', 'segoeui.ttf' }, { 'segoesb', 'Segoe UI Semibold', 'seguisb.ttf' },
    { 'verdana', 'Verdana', 'verdana.ttf' }, { 'tahoma', 'Tahoma', 'tahoma.ttf' }, { 'arial', 'Arial', 'arial.ttf' },
    { 'calibri', 'Calibri', 'calibri.ttf' }, { 'trebuchet', 'Trebuchet', 'trebuc.ttf' }, { 'consolas', 'Consolas', 'consola.ttf' },
};
function C.chat_kind()                                                -- (the font list the chat's messages use)
    local k = (JP.chat_kind and JP.chat_kind()) or 'chat';
    if k == 'chat' and fonts.sized and fonts.sized.chatlog then return 'chatlog'; end
    return k;
end
local function load_fonts()
    local dir = (os.getenv('WINDIR') or 'C:\\Windows') .. '\\Fonts\\';
    local function add(name, size)
        local f = io.open(dir .. name, 'rb');
        if f == nil then return nil; end
        f:close();
        local ok, font = pcall(imgui.AddFontFromFileTTF, dir .. name, size);
        return (ok and font) or nil;
    end
    local add0 = add;                                                -- (OmniUI's own font everywhere: Montserrat, from the addon's fonts folder)
    local own = { ['segoeui.ttf'] = 'Montserrat-SemiBold.ttf', ['seguisb.ttf'] = 'Montserrat-Bold.ttf', ['bahnschrift.ttf'] = 'Montserrat-Bold.ttf' };
    add = function(name, size)
        if own and own[name] then
            local ok, font = pcall(imgui.AddFontFromFileTTF, (addon.path:gsub('[\\/]+$', '')) .. '/fonts/' .. own[name], math.floor(size * 0.94 + 0.5));
            if ok and font then return font; end
        end
        return add0(name, size);
    end
    fonts.main = add('segoeui.ttf', 17) or add('SegUIVar.ttf', 17);
    fonts.semi = add('seguisb.ttf', 17);
    fonts.title = add('bahnschrift.ttf', 22);
    fonts.light = add('segoeuil.ttf', 96) or add('seguisli.ttf', 96);   -- (the AFK screen's clock: Segoe UI Light, thin)
    -- the same fonts made at a few sizes, so the size sliders stay sharp (the nearest bigger one is shrunk a little)
    fonts.sized = { main = {}, semi = {}, chat = {} };
    for _, px in ipairs({ 13, 17, 22, 28, 36 }) do
        local m = (px == 17) and fonts.main or (add('segoeui.ttf', px) or add('SegUIVar.ttf', px));
        local s = (px == 17) and fonts.semi or add('seguisb.ttf', px);
        if m then table.insert(fonts.sized.main, { m, px }); end
        if s then table.insert(fonts.sized.semi, { s, px }); end
    end
    -- the chat's font: AvantGarde-Book, from the addon's fonts folder (any of these names); if it's missing,
    -- Century Gothic (the closest Windows font), then Segoe UI
    local fdir = addon.path .. '/fonts/';
    local file = nil;
    for _, n in ipairs({ 'Montserrat-SemiBold.ttf', 'AvantGarde-Book.ttf', 'AvantGarde-Book.otf', 'AvantGardeBook.ttf', 'avantgarde.ttf', 'AVGARDN.TTF',
                         'texgyreadventor-regular.otf', 'TeXGyreAdventor-Regular.otf' }) do
        local f = io.open(fdir .. n, 'rb');
        if f then f:close(); file = fdir .. n; fonts.chat_name = n; break; end
    end
    local jp = nil;                                                  -- (the game in Japanese: a Japanese font merged into each, for its characters)
    if YUI_JP then
        for _, n in ipairs({ 'YuGothM.ttc', 'meiryo.ttc', 'msgothic.ttc' }) do
            local f = io.open(dir .. n, 'rb');
            if f then f:close(); jp = dir .. n; break; end
        end
    end
    fonts.jpcfg = {};
    local jk = math.max(0.7, math.min(1.8, tonumber(cfg.chat_jp_scale) or 1));   -- (CHAT > Japanese text size: the Japanese characters alone bigger or smaller
    C.JPK = jk;                                                      --  than the chat font's letters - made at that size here, so a reload applies it)
    YUI_JPK = (jk ~= 1) and jk or nil;                               -- ([JP] its own merge, right after each font, reads this)
    YUI_CHAT_JPK = jk;                                               -- ([JP] and the chat's own font, made later: JP.load_chat_fonts)
    local function jp_merge(font, px)                                -- [JP] (the Japanese font merged into one of the chat's fonts)
        if not (font and jp and not (JP.font_has_japanese and JP.font_has_japanese(font))) then return; end
            pcall(function()
                local T_ = (imgui.types or vana.imgui.types).ImFontConfig;
                local c = T_.new();
                c.MergeMode = true;
                pcall(function() c.DstFont = font; end);
                fonts.jpcfg[#fonts.jpcfg + 1] = c;                   -- (kept while the font lives)
                imgui.AddFontFromFileTTF(jp, px * jk, c);
            end);
    end
    for _, px in ipairs({ 13, 16, 20, 26, 34 }) do
        local font = nil;
        if file then
            local ok, ff = pcall(imgui.AddFontFromFileTTF, file, px);
            font = ok and ff or nil;
        end
        font = font or add('GOTHIC.TTF', px) or add('segoeui.ttf', px);
        if font then table.insert(fonts.sized.chat, { font, px }); end
        jp_merge(font, px);
    end
    own = nil;                                                       -- (the chat's font list below: the ones it names)
    fonts.sized.chatlog, fonts.chatlog_name = nil, nil;              -- (CHAT > TEXT > Font: the messages' own font, when not YunaUI's)
    for _, o in ipairs(C.CHAT_FONTS) do
        if o[1] == cfg.chat_font and o[3] then
            local list = {};
            for _, px in ipairs({ 13, 16, 20, 26, 34 }) do
                local font = add(o[3], px);
                if font then list[#list + 1] = { font, px }; jp_merge(font, px); end
            end
            if #list > 0 then fonts.sized.chatlog, fonts.chatlog_name = list, o[2]; end
        end
    end
    YUI_JPK = nil;
    fonts.chat = fonts.sized.chat[2] and fonts.sized.chat[2][1] or fonts.main;
    YUI_FONTS = fonts;                                              -- (the Damage Meter uses these: no font of its own)
end
local function push_font(f, size)
    size = JP.psize(size, cfg);   -- [JP]
    if f == nil then return false; end
    if YUI_NEWFONT(f) then return (pcall(imgui.PushFont, f, size)); end
    return (pcall(imgui.PushFont, f));
end
-- Text at any size: picks the nearest made size at or above it and scales it down a touch. Returns a token for unsize().
C.FS = 1;                                                       -- the font scale now in use (for small text inside)
local function sized(kind, size)
    size = JP.fsize(size, cfg);   -- [JP]
    local list = fonts.sized and fonts.sized[kind] or nil;
    if list == nil or #list == 0 then C.FS = 1; return false; end
    local pick = list[#list];
    for _, e in ipairs(list) do if e[2] >= size - 0.5 then pick = e; break; end end
    if size > pick[2] + 0.5 and YUI_NEWFONT(pick[1]) then            -- (bigger than the biggest made: drawn at its own size, sharp -
        local ok = push_font(pick[1], size);                         --  Size of everything on a 4K screen)
        if ok then C.FS = 1; imgui.SetWindowFontScale(1); return true; end
    end
    local pushed = push_font(pick[1], pick[2]);
    C.FS = pushed and (size / pick[2]) or (size / 17);
    imgui.SetWindowFontScale(C.FS);
    return pushed;
end
local function unsized(pushed)
    imgui.SetWindowFontScale(1);
    C.FS = 1;
    if pushed then imgui.PopFont(); end
end

-- Pictures from the images folder, loaded once
local texs = {};
local function tex(name)
    name = OMNI_THEME.file(name);
    if texs[name] ~= nil then return texs[name] or nil; end
    texs[name] = false;
    pcall(function()
        local f = io.open(addon.path .. '/images/' .. name, 'rb');
        if f == nil then return; end
        local data = f:read('*a');
        f:close();
        local ptr = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0, nil, nil, ptr) == ffi.C.S_OK then
            local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]));
            texs[name] = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
        end
    end);
    return texs[name] or nil;
end
-- A picture made at exactly the size it's drawn (px x px), shrunk once with a smooth filter when it's loaded:
-- sharper than letting the screen squeeze a big picture every frame. Each size you use gets its own copy.
function C.tex_at(name, px)
    local key = name .. '@' .. px;
    if texs[key] ~= nil then return texs[key] or nil; end
    texs[key] = false;
    pcall(function()
        local f = io.open(addon.path .. '/images/' .. name, 'rb');
        if f == nil then return; end
        local data = f:read('*a');
        f:close();
        local ptr = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, px, px, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, 4, ffi.C.D3DX_DEFAULT, 0, nil, nil, ptr) == ffi.C.S_OK then   -- (4: the triangle filter)
            local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]));
            texs[key] = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
        end
    end);
    return texs[key] or nil;
end
local function image(dl, t, x1, y1, x2, y2, col)
    if t == nil then return; end
    pcall(function() DL.I(dl, t.ptr, x1, y1, x2, y2, 0, 0, 1, 1, u32(col or { 1, 1, 1, 1 })); end);
end

local function push_theme()
    local cols = {
        { ImGuiCol_WindowBg, { C.pbg[1], C.pbg[2], C.pbg[3], 0.92 } }, { ImGuiCol_ChildBg, { 0, 0, 0, 0 } }, { ImGuiCol_PopupBg, { C.pbg[1], C.pbg[2], C.pbg[3], 0.98 } },
        { ImGuiCol_Border, { 1, 1, 1, 0.08 } }, { ImGuiCol_Text, C.text }, { ImGuiCol_TextDisabled, C.muted },
        { ImGuiCol_FrameBg, { 1, 1, 1, 0.06 } }, { ImGuiCol_FrameBgHovered, { 1, 1, 1, 0.10 } }, { ImGuiCol_FrameBgActive, { C.acc[1], C.acc[2], C.acc[3], 0.14 } },   -- (glass boxes)
        { ImGuiCol_Button, { 1, 1, 1, 0.035 } }, { ImGuiCol_ButtonHovered, { 1, 1, 1, 0.08 } }, { ImGuiCol_ButtonActive, { 1, 1, 1, 0.12 } },
        { ImGuiCol_Separator, { 1, 1, 1, 0.07 } }, { ImGuiCol_ScrollbarBg, { 0, 0, 0, 0 } },
        { ImGuiCol_ScrollbarGrab, { 1, 1, 1, 0.07 } }, { ImGuiCol_ScrollbarGrabHovered, { C.acc[1], C.acc[2], C.acc[3], 0.55 } },   -- (the scrollbar: barely there
        { ImGuiCol_ScrollbarGrabActive, { C.acc[1], C.acc[2], C.acc[3], 0.80 } },                                                     --  until the mouse is on it)
    };
    local nc, nv = 0, 0;                                             -- (any name this ImGui doesn't have is skipped)
    for _, c in ipairs(cols) do if c[1] ~= nil then imgui.PushStyleColor(c[1], c[2]); nc = nc + 1; end end
    local vars = {
        { ImGuiStyleVar_WindowRounding, 12 }, { ImGuiStyleVar_FrameRounding, 10 },
        { ImGuiStyleVar_WindowPadding, { 20, 16 } }, { ImGuiStyleVar_FramePadding, { 10, 6 } },
        { ImGuiStyleVar_ItemSpacing, { 8, 8 } }, { ImGuiStyleVar_WindowBorderSize, 1 }, { ImGuiStyleVar_FrameBorderSize, 0 },
        { ImGuiStyleVar_ScrollbarSize, 5 }, { ImGuiStyleVar_ScrollbarRounding, 3 }, { ImGuiStyleVar_GrabMinSize, 30 },
    };
    for _, v in ipairs(vars) do if v[1] ~= nil then imgui.PushStyleVar(v[1], v[2]); nv = nv + 1; end end
    return nc, nv;
end
local NEON = { 0.86, 0.24, 0.86 };                                   -- (the panel's colours: your own HP bar's, see C.apply_hp)
local NEON2 = { 0.95, 0.45, 0.06 };
-- a small diamond (the panel's mark): an outline, and a filled one inside when it's lit
local function diamond(dl, cx, cy, r, lit, alpha)
    alpha = alpha or 1;
    local c = U4(lit and NEON2[1] or 0.62, lit and NEON2[2] or 0.60, lit and NEON2[3] or 0.70, alpha);
    DL.L(dl, cx, cy - r, cx + r, cy, c, 1.4);
    DL.L(dl, cx + r, cy, cx, cy + r, c, 1.4);
    DL.L(dl, cx, cy + r, cx - r, cy, c, 1.4);
    DL.L(dl, cx - r, cy, cx, cy - r, c, 1.4);
    local q = r * 0.45;
    local f = u32(lit and { 0.95, 0.85, 1, alpha } or { 0.55, 0.52, 0.65, alpha * 0.8 });
    DL.TF(dl, cx, cy - q, cx + q, cy, cx, cy + q, f);
    DL.TF(dl, cx, cy + q, cx - q, cy, cx, cy - q, f);
end
-- text with letter spacing (the section names, the buttons)
local function spaced(dl, x, y, str, col, gap)
    str = JP.t(str); if JP.mb(str) then return JP.spaced(dl, x, y, str, col, gap, DL.T); end   -- [JP]
    local cx = x;
    for i = 1, #str do
        local ch = str:sub(i, i);
        DL.T(dl, cx, y, col, ch);
        cx = cx + imgui.CalcTextSize(ch) + gap;
    end
    return cx - x - gap;
end
local function spaced_w(str, gap)
    str = JP.t(str); if JP.mb(str) then return JP.spaced_w(str, gap); end   -- [JP]
    local w = 0;
    for i = 1, #str do w = w + imgui.CalcTextSize(str:sub(i, i)) + gap; end
    return w - gap;
end
-- CONTROLS > Controller in the panel: the D-pad moves a ring from one setting to the next (up / down), left / right
-- change it, confirm presses it, LB / RB (L1 / R1) turn the tabs, cancel closes the panel. Each control the panel draws
-- puts itself in the list (C.nav_reg); a press is kept for the one the ring is on and done as it's drawn (C.nav_take).
C.NAV = { list = {}, kinds = {}, nxt = {}, nkinds = {}, fire = {}, rects = {}, nrects = {} };
C.BIND = { held = {} };                                             -- (CONTROLS > Open / close the panel: a key or button being picked, what's held)
function C.pad_ours() return C.OB ~= nil and C.OB.pad ~= nil and C.OB.pad.open(); end   -- (omnipad.lua: OmniUI's own window has the controller)
-- A menu of the game's is up and has its cursor: the controller is that menu's, whole, whatever of ours is open beside it
C.GMENU = { t = -9, v = false };
function C.game_menu()
    local M = C.GMENU;
    local now = os.clock();
    if now - M.t < 0.05 and now >= M.t then return M.v; end
    M.t, M.v = now, false;
    pcall(function()
        for _, n in ipairs(vana.gameui.windows() or {}) do
            if (n == 'playermo' or not C.MB_HUD[n]) and not n:find('^mcr') and not n:find('macro') and not n:find('^log') then
                local w = vana.gameui.window(n);
                if w and w.focused and not w.closing and (n ~= 'playermo' or w.drawn == true) then M.v = true; return; end   -- (playermo, the Action Menu: only once it is there to be seen)
            end
        end
    end);
    return M.v;
end
function C.nav_on() if C.BIND.listen or C.game_menu() then return false; end if C.pad_ours() then return true; end return C.UI and C.UI.open and cfg.panel_pad_nav ~= false and not C.BIND.listen; end
function C.nav_reg(id, kind, x1, y1, x2, y2)                        -- (a control drawn: in the list; the ring round it when it's the one)
    if not YUI_PANEL_TIP then return; end                            -- (the panel's own controls only)
    local N = C.NAV;
    if C.pad_ours() then
        if not (C.HOSTS and C.HOSTS.skip) then N.fire[id] = C.OB.pad.item(id, kind, x1, y1, x2 - x1, y2 - y1); end
        return;
    end
    N.nxt[#N.nxt + 1] = id;
    N.nkinds[id] = kind;
    N.nrects[id] = { x1, y1, x2, y2 };                               -- (where it is: the D-pad goes to the nearest one that way)
    if N.active and N.zone == 'body' and N.cur == id then
        if N.scroll == id then pcall(imgui.SetScrollHereY, 0.4); N.scroll = nil; end
        local dl, ps = imgui.GetWindowDrawList(), C.ps;
        local A = NEON2;
        local br = 0.75 + 0.25 * math.sin(os.clock() * 4);         -- (a slow breath, so the eye finds it)
        if kind == 'button' then                                     -- (a button: it lights as under the mouse - a thin ring hugging its pill)
            local p = 3 * ps;
            local r = (y2 - y1) / 2 + p;
            DL.R(dl, x1 - p, y1 - p, x2 + p, y2 + p, U4(A[1], A[2], A[3], 0.18 * br), r, C.rall, 4 * ps);
            DL.R(dl, x1 - p, y1 - p, x2 + p, y2 + p, U4(A[1], A[2], A[3], 0.95), r, C.rall, 1.5);
        elseif N.edit == id then                                     -- (a slider held: brighter, and an arrow at each end - left / right change it)
            local px, py = 8 * ps, 3 * ps;
            local r = 10 * ps;
            DL.RF(dl, x1 - px, y1 - py, x2 + px, y2 + py, U4(A[1], A[2], A[3], 0.16), r);
            DL.R(dl, x1 - px, y1 - py, x2 + px, y2 + py, U4(A[1], A[2], A[3], 0.95), r, C.rall, 2);
            local cy, q = (y1 + y2) / 2, 4 * ps;
            DL.TF(dl, x1 - px + 2 * ps, cy, x1 - px + 2 * ps + q, cy - q, x1 - px + 2 * ps + q, cy + q, U4(A[1], A[2], A[3], 1));
            DL.TF(dl, x2 + px - 2 * ps, cy, x2 + px - 2 * ps - q, cy + q, x2 + px - 2 * ps - q, cy - q, U4(A[1], A[2], A[3], 1));
        else                                                         -- (a setting's row: a soft light across it)
            local px, py = 8 * ps, 3 * ps;
            local r = 10 * ps;
            DL.RF(dl, x1 - px, y1 - py, x2 + px, y2 + py, U4(1, 1, 1, 0.05), r);
            DL.RF(dl, x1 - px, y1 - py, x2 + px, y2 + py, U4(A[1], A[2], A[3], 0.06 * br), r);
            DL.R(dl, x1 - px, y1 - py, x2 + px, y2 + py, U4(A[1], A[2], A[3], 0.45 * br), r, C.rall, 1);
        end
    end
end
function C.nav_take(id)                                              -- (a press waiting for this control: 'ok', 'left' or 'right')
    if not YUI_PANEL_TIP then return nil; end
    local N = C.NAV;
    local f = N.fire[id];
    if f then N.fire[id] = nil; end
    return f;
end
function C.nav_input(w)                                              -- (one press: up / down / left / right / ok / back / lb / rb)
    if C.pad_ours() then C.OB.pad.input(w); return; end
    local N = C.NAV;
    local was = N.active;
    N.active = true;
    N.zone = N.zone or 'rail';                                       -- (first the tabs on the left; confirm goes into the one you're on)
    local n = #C.TABS;
    if w == 'lb' or w == 'rb' then                                   -- (LB / RB: the tab before / after, from anywhere)
        C.PANEL.pick(((C.UI.tab or 1) - 1 + ((w == 'rb') and 1 or -1)) % n + 1);
        N.cur, N.first = nil, true;
        return;
    end
    if N.zone == 'rail' then                                         -- (on the tabs: up / down choose one - it opens as you land on it -,
        if not was then return; end                                  --  confirm or right goes into it, cancel closes the panel)
        if w == 'up' or w == 'down' then
            local t = (C.UI.tab or 1) + ((w == 'down') and 1 or -1);
            if t >= 1 and t <= n then C.PANEL.pick(t); end
        elseif w == 'ok' or w == 'right' then
            N.zone, N.cur, N.first, N.held = 'body', nil, true, nil;
        elseif w == 'back' then
            C.UI.open = false; N.active, N.held = false, nil;
        end
        return;
    end
    if w == 'back' then                                              -- (in a tab: cancel lets a held slider go - else back to the tabs)
        if N.edit then N.edit = nil; return; end
        N.zone, N.cur, N.held = 'rail', nil, nil;
        return;
    end
    local L = N.list;
    if #L == 0 then return; end
    local i = 0;
    for k, id in ipairs(L) do if id == N.cur then i = k; end end
    if i == 0 or not was then                                        -- (the first press: the ring shows, on the first one or where it was)
        N.cur = (i > 0) and L[i] or L[1]; N.scroll = N.cur;
        return;
    end
    local kind = N.kinds[N.cur];
    if N.edit and N.edit == N.cur then                               -- (a slider held: left / right change it, confirm lets it go)
        if w == 'left' or w == 'right' then N.fire[N.cur] = w; return; end
        N.edit = nil;
        if w == 'ok' then return; end
    end
    N.edit = nil;
    if w == 'ok' then                                                -- (confirm: a slider is held - the rest are pressed / turned on or off / the next choice)
        if kind == 'slider' then N.edit = N.cur; else N.fire[N.cur] = 'ok'; end
        return;
    end
    local R = N.rects;                                               -- (up / down / left / right: the nearest one that way on screen - up / down
    local c = R[N.cur];                                              --  keep to its column, left / right cross to the card beside it)
    if not c then return; end
    local cx, cy = (c[1] + c[3]) / 2, (c[2] + c[4]) / 2;
    local best, bs = nil, nil;
    for _, id in ipairs(L) do
        local r = R[id];
        if id ~= N.cur and r then
            local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2;
            local dx, dy = x - cx, y - cy;
            local fit, sc = false, 0;
            local ov = math.min(r[3], c[3]) - math.max(r[1], c[1]);  -- (up / down: what's under or over it - side by side with it counts as
            local gap = (ov > 0) and 0 or -ov;                       --  under, as a colour swatch under a slider - else the nearest column)
            if w == 'down' then fit, sc = dy > 4, dy + 4 * gap + 0.01 * math.abs(dx);
            elseif w == 'up' then fit, sc = dy < -4, -dy + 4 * gap + 0.01 * math.abs(dx);
            elseif w == 'right' then fit, sc = r[1] >= c[3] - 2, (r[1] - c[3]) + 3 * math.abs(dy);
            else fit, sc = r[3] <= c[1] + 2, (c[1] - r[3]) + 3 * math.abs(dy); end
            if fit and (bs == nil or sc < bs) then best, bs = id, sc; end
        end
    end
    if best then N.cur, N.scroll = best, best;
    elseif w == 'left' then N.zone, N.cur, N.held = 'rail', nil, nil; end   -- (left from the left column: back to the tabs)
end
function C.nav_press(w)
    local N = C.NAV;
    if w == 'up' or w == 'down' or w == 'left' or w == 'right' then N.held = { w = w, nxt = os.clock() + 0.35 }; end   -- (held: it goes on)
    C.nav_input(w);
end
function C.nav_release(w)
    local N = C.NAV;
    if N.held and (w == nil or N.held.w == w) then N.held = nil; end
end
function C.nav_frame()                                               -- (after the panel's body: this frame's list for the next presses; a held D-pad repeats)
    local N = C.NAV;
    N.list, N.kinds, N.nxt, N.nkinds = N.nxt, N.nkinds, {}, {};
    N.rects, N.nrects = N.nrects, {};
    if N.first and #N.list > 0 and N.zone == 'body' then N.first = false; if N.active then N.cur, N.scroll = N.list[1], N.list[1]; end end
    if N.held and not C.pad_ours() and os.clock() >= N.held.nxt then N.held.nxt = os.clock() + 0.09; C.nav_input(N.held.w); end
    pcall(function()                                                 -- (the mouse moved: the ring goes, till the next press)
        local d = imgui.GetIO().MouseDelta;
        local dx, dy = (type(d) == 'table') and (d.x or d[1]) or 0, (type(d) == 'table') and (d.y or d[2]) or 0;
        if math.abs(tonumber(dx) or 0) + math.abs(tonumber(dy) or 0) > 2 then N.active = false; end
    end);
end
function C.panel_toggle(pad)                                         -- (the key or button you picked: the panel opens - or closes)
    local ui_ = C.UI;
    ui_.open = not ui_.open;
    if ui_.open then
        ui_.min, C.PANEL.anim = false, nil;
        C.NAV.cur, C.NAV.first, C.NAV.active, C.NAV.zone = nil, true, pad and cfg.panel_pad_nav ~= false, 'rail';   -- (opened: on the tabs)
    end
end
local function switch(id, on)
    local x, y = imgui.GetCursorScreenPos();
    local ps = C.ps;
    local w, h = math.floor(52 * ps), math.floor(26 * ps);
    local clicked = imgui.InvisibleButton(id, { w, h });
    C.nav_reg(id, 'switch', x + w - (YUI_ROW_W or 300), y - (imgui.GetFrameHeight() - h) / 2, x + w, y + h);   -- (the ring round its row)
    local f_ = C.nav_take(id);
    if f_ == 'ok' then clicked = true; end
    local hov = imgui.IsItemHovered();
    local dl = imgui.GetWindowDrawList();
    local A = C.SWA or {};                                           -- (each switch's knob glides over, its colour fading in)
    C.SWA = A;
    local v = A[id] or (on and 1 or 0);
    v = v + ((on and 1 or 0) - v) * math.min(1, (tonumber(imgui.GetIO().DeltaTime) or 0.016) * 14);
    A[id] = v;
    -- (square, as every OmniUI button: dark blue off, orange on, a white block that slides over)
    local c0, c1 = { 0.045, 0.110, 0.195 }, { 0.90, 0.45, 0.05 };
    local lr, lg, lb = c0[1] + (c1[1] - c0[1]) * v, c0[2] + (c1[2] - c0[2]) * v, c0[3] + (c1[3] - c0[3]) * v;
    local g0, g1 = U4(math.min(1, lr * 1.12), math.min(1, lg * 1.12), math.min(1, lb * 1.12), 1), U4(lr * 0.80, lg * 0.80, lb * 0.80, 1);
    DL.RFM(dl, x, y, x + w, y + h, g0, g0, g1, g1);
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 1), 0, 0, 1);
    local kw = math.floor(w * 0.42);
    local kx = x + 2 + (w - 4 - kw) * v;
    DL.RF(dl, kx, y + 2, kx + kw, y + h - 2, hov and U4(1, 1, 1, 1) or U4(0.90, 0.92, 0.95, 1), 0);
    return clicked;
end
C.ROW_W = 340;
-- The controls below change YunaUI's own settings, or another table when given one (tbl) with on_change(key, value)
-- called instead of saving (the EQUIP tab uses that to change YunaEquip)
-- Undo (the panel): each switch, slider, choice and colour you change is kept (the last 20); the pill at the panel's foot
-- and Ctrl+Z put the last one back
C.UNDO = { list = {} };
function C.undo_push(S, key, old, label, on_change)
    if S[key] == old then return; end
    local U = C.UNDO;
    U.list[#U.list + 1] = { S = S, key = key, old = old, label = label, on_change = on_change };
    if #U.list > 20 then table.remove(U.list, 1); end
    U.t, U.undone = os.clock(), nil;
end
local function row_switch(id, text, key, hint, tbl, on_change)
    if C.host_skip and C.host_skip(id) then return; end
    local S = tbl or cfg;
    if C.FIND.go then C.find_at(id); end                             -- (Search: the one picked glows)
    local x0 = imgui.GetCursorPosX();
    imgui.AlignTextToFramePadding();
    imgui.TextColored(C.text, text);
    if hint and imgui.IsItemHovered() then YUI_TIP(hint); end
    imgui.SameLine(x0 + C.ROW_W - math.floor(52 * C.ps));
    if switch(id, S[key] == true) then
        local old = S[key];
        S[key] = not (S[key] == true);
        if on_change then on_change(key, S[key]); else save(); end
        C.undo_push(S, key, old, text, on_change);
    end
end
-- A slider on one line: the name, a violet track, the value at the end. Double click puts it back to normal.
local function row_slider(id, text, key, lo, hi, step, fmt, tbl, on_change)
    if C.host_skip and C.host_skip(id) then return; end
    local S = tbl or cfg;
    if C.FIND.go then C.find_at(id); end
    local v = tonumber(S[key]) or lo;
    local ps = C.ps;
    local x0 = imgui.GetCursorPosX();
    imgui.AlignTextToFramePadding();
    imgui.TextColored(C.text, text);
    local lw = imgui.CalcTextSize(text);
    local label = string.format(fmt, v);
    local vw = imgui.CalcTextSize(label);
    local tl = math.max(lw + 24 * ps, C.ROW_W * 0.30);                 -- the track: after the name, before the value
    local tr = C.ROW_W - math.max(vw, 44 * ps) - 22 * ps;
    imgui.SameLine(x0 + tl);
    local x, y = imgui.GetCursorScreenPos();
    local w, h = math.max(40, tr - tl), imgui.GetFrameHeight();
    imgui.InvisibleButton(id, { w, h });
    do                                                               -- (the controller: left / right a step)
        C.nav_reg(id, 'slider', x - tl, y, x - tl + C.ROW_W, y + h);
        local f_ = C.nav_take(id);
        if f_ == 'left' or f_ == 'right' then
            local old = S[key];
            local nv = math.max(lo, math.min(hi, (tonumber(S[key]) or lo) + ((f_ == 'right') and step or -step)));
            nv = lo + math.floor((nv - lo) / step + 0.5) * step;
            if nv ~= tonumber(S[key]) then
                S[key] = nv; v = nv; label = string.format(fmt, v);
                if on_change then on_change(key, S[key]); else save(); end
                C.undo_push(S, key, old, text, on_change);
            end
        end
    end
    local act, hov = imgui.IsItemActive(), imgui.IsItemHovered();
    if imgui.IsItemActivated() then C.UNDO.drag = { old = S[key] }; end   -- (held: what it was, for Undo)
    if act then
        local mx = imgui.GetMousePos();
        local f = math.max(0, math.min(1, (mx - x) / w));
        local nv = lo + math.floor((f * (hi - lo)) / step + 0.5) * step;
        if math.abs(nv - v) > step * 0.01 then S[key] = nv; v = nv; label = string.format(fmt, v); end
    end
    if imgui.IsItemDeactivated() then
        if on_change then on_change(key, S[key]); else save(); end
        if C.UNDO.drag then C.undo_push(S, key, C.UNDO.drag.old, text, on_change); C.UNDO.drag = nil; end
    end
    if not tbl and hov and imgui.IsMouseDoubleClicked(0) then
        local old = cfg[key];
        cfg[key] = defaults[key]; v = defaults[key]; save();
        C.undo_push(cfg, key, old, text);
    end
    local dl = imgui.GetWindowDrawList();
    local f = math.max(0, math.min(1, (v - lo) / (hi - lo)));
    local cy = y + h / 2;
    local th = math.max(6, math.floor(8 * ps));                      -- (OmniUI's bar: dark blue, filled orange, a white block to hold)
    DL.RF(dl, x, cy - th / 2, x + w, cy + th / 2, U4(0.045, 0.110, 0.195, 1), 0);
    if f > 0 then local a_, b_ = U4(0.80, 0.33, 0.0, 1), U4(1, 0.62, 0.18, 1); DL.RFM(dl, x, cy - th / 2, x + w * f, cy + th / 2, a_, b_, b_, a_); end
    DL.R(dl, x, cy - th / 2, x + w, cy + th / 2, U4(0, 0, 0, 1), 0, 0, 1);
    DL.RF(dl, x + w * f - 5 * ps, cy - 9 * ps, x + w * f + 5 * ps, cy + 9 * ps, U4(0, 0, 0, 1), 0);
    DL.RF(dl, x + w * f - 4 * ps, cy - 8 * ps, x + w * f + 4 * ps, cy + 8 * ps, (act or hov) and U4(1, 1, 1, 1) or U4(0.90, 0.92, 0.95, 1), 0);
    imgui.SameLine(x0 + C.ROW_W - vw);
    imgui.TextColored({ 1, 1, 1, 0.70 }, label);
end
-- A section's name: the name in spaced capitals, a faint line on to the edge
function C.host_skip(id)                                             -- (a row this page leaves out)
    local H = C.HOSTS;
    if not H then return false; end
    if H.skip then return true; end
    id = tostring(id):match('##(.*)$') or tostring(id);
    if H.only and not H.only[id] then return true; end
    return H.drop ~= nil and H.drop[id] == true;
end
function C.host_back()                                               -- (what was left out is over: back to where it began)
    local H = C.HOSTS;
    if H and H.skip then
        imgui.PopClipRect();
        H.skip = nil;
        imgui.SetCursorScreenPos({ H.sx, H.sy });
    end
end
local function section(text)
    local HS_ = C.HOSTS;
    if HS_ then
        C.host_back();
        if HS_.show and not HS_.show[text] then                      -- (not on this page: drawn where nothing shows and nothing can be pressed)
            if C.CARDS then C.card_close(); end
            HS_.sx, HS_.sy = imgui.GetCursorScreenPos();
            HS_.skip = true;
            imgui.PushClipRect({ -10, -10 }, { -9, -9 }, false);
            return;
        end
    end
    if C.split then C.split(); end
    if C.CARDS then pcall(C.card_next, text); end                    -- (the panel's body: each section on its own frosted card)
    imgui.Spacing(); imgui.Spacing();
    if C.FIND.go then C.find_at('sec:' .. text); end
    local ps = C.ps;
    local dl = imgui.GetWindowDrawList();
    local x0, y0 = imgui.GetCursorScreenPos();
    if C.CARDS then                                                  -- (on a card: its name small and grey, as a card's title)
        local t_ = JP.t(text);
        if C.OB.words and not t_:find('[\128-\255]') then
            local n_ = math.floor(#t_ / 2);
            local w_ = C.OB.words(dl, 'omnihead', 22 * ps, t_:sub(1, n_):upper(), x0, y0 - 2 * ps, { 1, 1, 1 }, 1, 0);
            C.OB.words(dl, 'omnihead', 22 * ps, t_:sub(n_ + 1):upper(), x0 + w_, y0 - 2 * ps, { 1, 0.62, 0.18 }, 1, 0);
        else DL.T(dl, x0, y0, U4(1, 1, 1, 1), t_); end
        imgui.Dummy({ C.ROW_W, 24 * ps });
        return;
    end
    local pushed = push_font(fonts.semi, 17 * ps);
    local lh = imgui.GetTextLineHeight();
    local tw = spaced(dl, x0, y0, text:upper(), U4(0.93, 0.90, 1.00, 1), 2.5 * ps);
    if pushed then imgui.PopFont(); end
    DL.L(dl, x0 + tw + 18 * ps, y0 + lh / 2, x0 + C.ROW_W, y0 + lh / 2, U4(1, 1, 1, 0.08), 1);
    imgui.Dummy({ C.ROW_W, lh + 2 * ps });
end
-- A pill button, its name in plain words: the main one filled in the panel's colour, a small one white (a chosen chip),
-- quiet = true a glass chip
function C.scase(name)                                               -- ('EXPORT MY UI' -> 'Export my UI')
    local t = name:lower():gsub('^(%W*)(%a)', function(a, b) return a .. b:upper(); end);
    for _, w in ipairs({ 'ui', 'hp', 'mp', 'tp', 'ws', 'pdf', 'rng', 'exp' }) do
        t = t:gsub('%f[%w]' .. w .. '%f[%W]', w:upper());
    end
    return (t:gsub('Omniui', 'OmniUI'):gsub('omniui', 'OmniUI'):gsub('ko%-fi', 'Ko-fi'):gsub('%f[%w]classic%f[%W]', 'Omni'));
end
local function accent_button(label, size, quiet, small)
    if C.HOSTS and not C.HOSTS.skip and C.host_skip(label) then imgui.Dummy({ 1, 0 }); return false; end
    local ps = C.ps;
    if C.FIND.go then C.find_at(label); end
    local name = JP.t(label:gsub('##.*$', ''):upper());
    if not JP.mb(name) then name = C.scase(name); end
    if small then imgui.SetWindowFontScale((C.wfs or 1) * 0.86); end
    local tw = imgui.CalcTextSize(name);
    local w = (size and size[1] and size[1] > 0) and size[1] or (tw + 30 * ps);
    if small then imgui.SetWindowFontScale(C.wfs or 1); end
    local h = (size and size[2] and size[2] > 0) and size[2] or math.floor(imgui.GetFrameHeight() * (small and 0.95 or 1.1));
    local x, y = imgui.GetCursorScreenPos();
    local clicked = imgui.InvisibleButton(label, { w, h });
    C.nav_reg(label, 'button', x, y, x + w, y + h);                 -- (the controller: confirm presses it)
    if C.nav_take(label) == 'ok' then clicked = true; end
    local hov, act = imgui.IsItemHovered(), imgui.IsItemActive();
    if YUI_PANEL_TIP and C.NAV.active and C.NAV.cur == label then hov = true; end   -- (the controller's ring on it: lit as under the mouse)
    local dl = imgui.GetWindowDrawList();
    local tc = U4(1, 1, 1, 1);                                       -- (blue; the chosen one orange)
    local u = act and 0.85 or (hov and 1.45 or 1);
    if quiet then local a_, b_ = U4(0.085 * u, 0.205 * u, 0.335 * u, 1), U4(0.050 * u, 0.125 * u, 0.220 * u, 1); DL.RFM(dl, x, y, x + w, y + h, a_, a_, b_, b_);
    else u = act and 0.85 or (hov and 1.12 or 1); local a_, b_ = U4(math.min(1, 0.93 * u), 0.50 * u, 0.10 * u, 1), U4(0.75 * u, 0.31 * u, 0, 1); DL.RFM(dl, x, y, x + w, y + h, a_, a_, b_, b_); end
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 1), 0, 0, 1);
    if small then imgui.SetWindowFontScale((C.wfs or 1) * 0.86); end
    local lw, lh = imgui.CalcTextSize(name);
    DL.T(dl, x + (w - lw) / 2, y + (h - lh) / 2, tc, name);
    if small then imgui.SetWindowFontScale(C.wfs or 1); end
    return clicked;
end
-- (for equip.lua's rows in the BARS tab - your HP / MP / TP: the panel's own switch, buttons, controller and Undo)
YUI_SWITCH, YUI_ACCENT = switch, accent_button;
function YUI_SWITCH_W() return math.floor(52 * C.ps); end
function YUI_UNDO_PUSH(...) return C.undo_push(...); end
-- A choice: the name on the left, a dark pill on the right with the current one and a small arrow; click it for the list
local function row_pick(id, text, key, opts, tbl, on_change)
    if C.host_skip and C.host_skip(id) then return; end
    local S = tbl or cfg;
    if C.FIND.go then C.find_at(id); end
    local ps = C.ps;
    local x0 = imgui.GetCursorPosX();
    imgui.AlignTextToFramePadding();
    imgui.TextColored(C.text, text);
    local cur = 1;
    for k, o in ipairs(opts) do if o[1] == S[key] then cur = k; end end
    local bw, bh = math.floor(math.min(C.ROW_W * 0.55, 320 * ps)), imgui.GetFrameHeight();
    local need = 0;                                                  -- (the longest choice, with room for the arrow)
    for _, o in ipairs(opts) do need = math.max(need, math.floor(imgui.CalcTextSize(o[2]) + 70 * ps)); end
    bw = math.max(bw, need);
    local room = math.floor(C.ROW_W - imgui.CalcTextSize(text) - 14 * ps);
    if bw > room and need <= room then bw = room; end                -- (narrower, to sit beside its name)
    if bw > room then                                                -- (no room beside its name: on the line under it, the whole width)
        bw = C.ROW_W;
        imgui.SetCursorPosX(x0);
    else
        imgui.SameLine(x0 + C.ROW_W - bw);
    end
    local bx, by = imgui.GetCursorScreenPos();
    local clicked = imgui.InvisibleButton(id, { bw, bh });
    do                                                               -- (the controller: left / right the choice before / after, confirm the next)
        C.nav_reg(id, 'pick', bx + bw - C.ROW_W, by, bx + bw, by + bh);
        local f_ = C.nav_take(id);
        if f_ == 'ok' then                                           -- (confirm: the next choice)
            local n_ = #opts;
            local k_ = cur % n_ + 1;
            local old = S[key];
            S[key] = opts[k_][1];
            if on_change then on_change(key, S[key]); else save(); end
            C.undo_push(S, key, old, text, on_change);
        end
    end
    local hov = imgui.IsItemHovered();
    local dl = imgui.GetWindowDrawList();
    local u_ = hov and 1.4 or 1;
    do local a_, b_ = U4(0.085 * u_, 0.205 * u_, 0.335 * u_, 1), U4(0.050 * u_, 0.125 * u_, 0.220 * u_, 1); DL.RFM(dl, bx, by, bx + bw, by + bh, a_, a_, b_, b_); end
    DL.R(dl, bx, by, bx + bw, by + bh, U4(0, 0, 0, 1), 0, 0, 1);
    local label = opts[cur][2];
    local lw, lh = imgui.CalcTextSize(label);
    DL.T(dl, bx + (bw - lw) / 2, by + (bh - lh) / 2, U4(0.93, 0.92, 0.98, 1), label);
    local ax, ay, r = bx + bw - 22 * ps, by + bh / 2, 4.5 * ps;     -- the little down arrow
    local ac = U4(0.85, 0.83, 0.95, hov and 1 or 0.75);
    DL.L(dl, ax - r, ay - r * 0.5, ax, ay + r * 0.5, ac, 1.5);
    DL.L(dl, ax, ay + r * 0.5, ax + r, ay - r * 0.5, ac, 1.5);
    if clicked then imgui.OpenPopup(id .. '_list'); end
    -- the list of choices: some room inside (it was stuck to the edges), dark like the panel, a soft violet on the chosen
    local pv = 0;
    for _, v in ipairs({ { ImGuiStyleVar_WindowPadding, { 12 * ps, 10 * ps } }, { ImGuiStyleVar_ItemSpacing, { 6 * ps, 6 * ps } },
                         { ImGuiStyleVar_PopupRounding, 0 }, { ImGuiStyleVar_PopupBorderSize, 1 } }) do
        if v[1] ~= nil then imgui.PushStyleVar(v[1], v[2]); pv = pv + 1; end
    end
    imgui.PushStyleColor(ImGuiCol_PopupBg, { 0.035, 0.080, 0.153, 0.98 });
    imgui.PushStyleColor(ImGuiCol_Border, { 1, 1, 1, 0.10 });
    imgui.PushStyleColor(ImGuiCol_Header, { 1, 1, 1, 0.12 });
    imgui.PushStyleColor(ImGuiCol_HeaderHovered, { 1, 1, 1, 0.08 });
    imgui.PushStyleColor(ImGuiCol_HeaderActive, { 1, 1, 1, 0.16 });
    if imgui.BeginPopup(id .. '_list') then
        for k, o in ipairs(opts) do
            if imgui.Selectable('  ' .. o[2] .. '##' .. id .. k, k == cur, 0, { bw, 0 }) then
                local old = S[key];
                S[key] = o[1];
                if on_change then on_change(key, S[key]); else save(); end
                C.undo_push(S, key, old, text, on_change);
            end
        end
        imgui.EndPopup();
    end
    imgui.PopStyleColor(5);
    imgui.PopStyleVar(pv);
end
-- The title as YGO draws it: YUNA in white, the rest flowing between periwinkle and ice blue
local function title(dl, full)
    local pushed = push_font(fonts.title, 22 * C.ps);
    if not pushed then imgui.SetWindowFontScale(1.3 * C.wfs); end
    local t = os.clock();
    local x0, y0 = imgui.GetCursorScreenPos();
    local tw, lh = imgui.CalcTextSize(full);
    for i = 1, #full do
        local ch = full:sub(i, i);
        if ch ~= ' ' then
            local cx = x0 + imgui.CalcTextSize(full:sub(1, i - 1));
            local col = C.text;
            if i > 5 then
                local u = 0.5 + 0.5 * math.sin(t * 1.2 - i * 0.45);
                local a1, a2 = C.hp, C.mp2;
                col = { a1[1] + (a2[1] - a1[1]) * u, a1[2] + (a2[2] - a1[2]) * u, a1[3] + (a2[3] - a1[3]) * u, 1 };
            end
            DL.T(dl, cx, y0, u32(col), ch);
        end
    end
    imgui.Dummy({ tw, lh });
    if pushed then imgui.PopFont(); else imgui.SetWindowFontScale(C.wfs); end
end

-- A window with no background or frame, that remembers where it was dragged to
local NOFRAME = nil;
-- A party list pushed back on the screen (taller for a moment: members joining, a login, a zone): where you had it kept in the
-- settings (cfg.keep_want), so ALLY.keep puts it back there once it fits again. Lost before, and the pushed place saved:
-- the party crept up at each reload / login (Grandtrance, Akro). Never for a drag or Edit Mode: there the new place is yours.
C.KEEPK = { party_x = true, alliance_x = true, ally2_x = true };
function C.keep_note(kx, ky, nx, ny)
    if not C.KEEPK[kx] or EDIT.on or imgui.IsMouseDown(0) or imgui.IsMouseReleased(0) then return; end
    if type(cfg.keep_want) ~= 'table' then cfg.keep_want = {}; end
    local x, y = tonumber(cfg[kx]) or 0, tonumber(cfg[ky]) or 0;
    local w = cfg.keep_want[kx];
    if not (w and math.abs(x - (w.sx or -1e9)) <= 1 and math.abs(y - (w.sy or -1e9)) <= 1) then
        w = { x = x, y = y }; cfg.keep_want[kx] = w;
    end
    w.sx, w.sy = nx, ny;
end
local function plain_window(name, kx, ky, force)
    if NOFRAME == nil then
        NOFRAME = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_AlwaysAutoResize,
            ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoBackground,
            ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoSavedSettings);
    end
    local one = WATCH.one and WATCH.one[kx];                        -- (just this window put back on the screen: only it moves)
    if one then WATCH.one[kx] = (one > 1) and (one - 1) or nil; end
    local px, py = tonumber(cfg[kx]) or 100, tonumber(cfg[ky]) or 100;
    local follow = type(kx) == 'string' and kx:sub(1, 1) == '_';     -- (_tx, _sbx, _sx: placed every frame by what they follow - Hex link's bar over
    if px > -1000 and py > -1000 and not follow then                 --  the target's head; its whole box, wider than the bar, was pushed in and the
                                                                     --  bar thrown to the left on a 1920 screen. Kept on the screen before it's drawn, by its last size: on plain
        local W, H = C.screen();                                     --  Ashita a window partly off the screen for even one frame hides the
        local sz = (WATCH.calm and WATCH.calm[kx]) or (WATCH.size and WATCH.size[kx]);   --  windows drawn after it, the settings panel flickered - its settled size)
        local sw, sh = (sz and sz[1]) or 1, (sz and sz[2]) or 1;
        local nx = math.max(0, math.min(W - math.min(sw, W), px));   -- (the whole window on the screen - never partly off it)
        local ny = math.max(0, math.min(H - math.min(sh, H), py));
        if nx ~= px or ny ~= py then
            if C.DD and imgui.IsMouseDown(0) then C.dd_note(kx, 'clamp'); end   -- (/yui dragdebug: kept on the screen while the button is down)
            C.keep_note(kx, ky, nx, ny);
            px, py, one = nx, ny, one or 1; cfg[kx], cfg[ky] = nx, ny;
        end
    end
    local seen = WATCH.seen and WATCH.seen[kx];                      -- (its place changed while it wasn't drawn - a mode switch with the macro bar shut:
    local moved_ = seen and (math.abs(seen[1] - px) > 0.5 or math.abs(seen[2] - py) > 0.5);   --  it goes there when it shows, not back to where it was)
    if C.DD and imgui.IsMouseDown(0) then                            -- (/yui dragdebug: every reason this window is put back while the button is down)
        C.dd_note(kx, 'n');
        if WATCH.move > 0 then C.dd_note(kx, 'all'); end
        if force then C.dd_note(kx, 'fixed'); end
        if one then C.dd_note(kx, 'one'); end
        if moved_ then C.dd_note(kx, 'moved'); end
        if (cfg.locked and not EDIT.on) or force or (EDIT.on and EDIT.rs_hot) then C.dd_note(kx, 'nomove'); end
    end
    local first_ = seen == nil;                                      -- (its first draw since YunaUI loaded: where the settings say - ImGui still remembers
                                                                     --  where the window stood before a reload, and that old place was written back into
                                                                     --  the settings: a fresh config kept the old, broken places - Byegawd)
    local keys_ = WATCH.key;                                         -- (a window that changes what places it - the target bar: over the head in Hex link,
    if not keys_ then keys_ = {}; WATCH.key = keys_; end             --  its usual place in Edit Mode and Vex; the gear strip, the sub-target: put there
    local swap_ = keys_[name] ~= nil and keys_[name] ~= kx;          --  at once. Left where it last stood, that spot - wherever the head had been, off the
    keys_[name] = kx;                                                --  screen even - was saved as its usual place: "sometimes high, sometimes low", Byegawd)
    local held_ = WATCH.grab == kx and imgui.IsMouseDown(0);         -- (the one you're holding with the mouse: never put back while you hold it - whatever
    if WATCH.grab and not imgui.IsMouseDown(0) then WATCH.grab = nil; end   --  else is asking every window to its place that frame. Anything that kept asking
                                                                     --  (the party list re-fitting itself, a counter left up) made every drag snap straight
                                                                     --  back: the chat, the party list - Byegawd. Let go, it's kept on the screen as before)
    imgui.SetNextWindowPos({ px, py }, (force or (not held_ and (WATCH.move > 0 or one or moved_ or first_ or swap_))) and ImGuiCond_Always or ImGuiCond_FirstUseEver);
    local flags = NOFRAME;
    if (cfg.locked and not EDIT.on) or force or (EDIT.on and EDIT.rs_hot) then flags = bit.bor(flags, ImGuiWindowFlags_NoMove); end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    local open = imgui.Begin(name, { true }, flags);
    return open;
end
-- Every YunaUI window stays on the screen, whatever its size: one that sticks out (a smaller resolution, a monitor change,
-- settings copied from a bigger screen) is pushed back inside - never while it's being dragged. Gives back the new
-- place and true when it moved it. (YUI_ONSCREEN: the same for equip.lua's bars and the Damage Meter.)
function YUI_ONSCREEN(wx, wy, sw, sh)
    if type(wx) ~= 'number' or type(wy) ~= 'number' or type(sw) ~= 'number' or type(sh) ~= 'number' or sw < 4 then return wx, wy, false; end
    if imgui.IsMouseDown(0) or wx < -1000 then return wx, wy, false; end   -- (not while dragged; not one parked off screen on purpose)
    local W, H = C.screen();                                         -- (the biggest size the game window is said to be - ImGui's alone was too small on a
    if not W or W < 200 or not H or H < 200 then return wx, wy, false; end   --  scaled 4K screen: every window kept away from the right edge)
    local nx = math.max(0, math.min(W - math.min(sw, W), wx));      -- (the whole window on the screen, as plain_window)
    local ny = math.max(0, math.min(H - math.min(sh, H), wy));
    if math.abs(nx - wx) > 1 or math.abs(ny - wy) > 1 then return math.floor(nx), math.floor(ny), true; end
    return wx, wy, false;
end
local function end_plain(kx, ky)
    local wx, wy = imgui.GetWindowPos();
    local sw, sh = imgui.GetWindowSize();                             -- (its size, for GENERAL > LAYOUT)
    if type(sw) == 'number' and type(sh) == 'number' then
        WATCH.size = WATCH.size or {}; WATCH.size[kx] = { sw, sh }; WATCH.at_ = WATCH.at_ or {}; WATCH.at_[kx] = os.clock();
        WATCH.calm = WATCH.calm or {};                               -- (its settled size: the smallest over the last second - a frame or two
        local c_, now_ = WATCH.calm[kx], os.clock();                 --  wider, cards sliding in, never pushes it off its place)
        if c_ == nil or now_ - c_[3] > 1 then c_ = { sw, sh, now_ }; WATCH.calm[kx] = c_;
        else c_[1], c_[2] = math.min(c_[1], sw), math.min(c_[2], sh); end   -- (each second it starts again from now: a real grow is seen)
    end
    do                                                               -- (is a YunaUI window the one under the mouse? Edit Mode: when none has been for a
        local hov_ = imgui.IsWindowHovered();                        --  moment while the mouse is over this one, something else - another addon's
        local down_ = imgui.IsMouseDown(0);                          --  see-through window - lies on top and takes the click: this one comes to the front)
        if hov_ then C.EDH = os.clock(); end
        if hov_ and imgui.IsMouseClicked(0) then WATCH.grab = kx; end   -- (taken with the mouse: plain_window leaves it alone while it's held)
        local mx_, my_ = imgui.GetMousePos();
        local in_ = type(mx_) == 'number' and type(sw) == 'number' and mx_ >= wx and mx_ <= wx + sw and my_ >= wy and my_ <= wy + sh;
        if C.DD and down_ and in_ then C.dd_note(kx, hov_ and 'grab' or 'under'); end
        if EDIT.on and in_ and not hov_ and not down_ and os.clock() - (C.EDH or 0) > 0.25 then pcall(imgui.SetWindowFocus); end
    end
    local follow_ = type(kx) == 'string' and kx:sub(1, 1) == '_';   -- (_tx, _sbx: placed every frame by what they follow - never saved: on some
    if not follow_ and (math.abs(wx - (tonumber(cfg[kx]) or 0)) > 0.5 or math.abs(wy - (tonumber(cfg[ky]) or 0)) > 0.5) then   --  PCs the game set them a hair
        cfg[kx], cfg[ky] = wx, wy;                                   --  off, and the settings were written to disk every frame - the frame rate fell)
        if EDIT.on then EDIT.drag = kx; end                           -- (Edit Mode: this one is being dragged)
        if not imgui.IsMouseDown(0) then
            if os.clock() - (WATCH.saved or 0) > 1 then WATCH.saved = os.clock(); save(); else WATCH.later = true; end   -- (at most once a second)
        end
    end
    if EDIT.on and EDIT.drag == kx and type(sw) == 'number' then
        local nx, ny, guides = EDIT.snap(kx, wx, wy, sw, sh);
        EDIT.guides = guides;
        if not imgui.IsMouseDown(0) then                             -- let go: it snaps
            cfg[kx], cfg[ky] = nx, ny;
            EDIT.drag, EDIT.guides = nil, {};
            WATCH.move = 2;
            save();
        end
    end
    WATCH.seen = WATCH.seen or {};                                   -- (where it was last drawn: plain_window moves it if that changes while it's hidden)
    WATCH.seen[kx] = { tonumber(cfg[kx]) or wx, tonumber(cfg[ky]) or wy };
    local cz = WATCH.calm and WATCH.calm[kx];
    local nx, ny, moved = YUI_ONSCREEN(wx, wy, cz and cz[1] or sw, cz and cz[2] or sh);   -- (always on the screen - by its settled size)
    if type(kx) == 'string' and kx:sub(1, 1) == '_' then moved = false; end   -- (one that follows something - Hex link's target bar: where it follows to)
    if moved then                                                   -- only this window goes back (moving all of them made the whole UI
        C.keep_note(kx, ky, nx, ny);
        cfg[kx], cfg[ky] = nx, ny;                                   --  tremble while one was growing, e.g. the pet bar popping in);
        WATCH.one = WATCH.one or {};                                 --  saved at most once a second
        WATCH.one[kx] = 2;
        if os.clock() - (WATCH.saved or 0) > 1 then WATCH.saved = os.clock(); save(); else WATCH.later = true; end
    end
    imgui.End();
    imgui.PopStyleVar(2);
end

-- Text with a thin dark edge (readable on any ground)
local function text(dl, x, y, str, col)
    for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do DL.T(dl, x + o[1], y + o[2], U4(0, 0, 0, 0.8), str); end
    DL.T(dl, x, y, u32(col), str);
end

-- A thin living bar: a glowing coloured edge, the colours flowing along inside it,
-- a sheen that sweeps along now and then, and a lighter piece that drains after a loss. Used by the target bar and the party/alliance lists.
local function frac(v) return v - math.floor(v); end
local function glow_bar(dl, x, y, w, h, v, lag, c1, c2, seed, fxo)
    v = math.max(0, math.min(1, v or 0));
    seed = seed or 0;
    local now = os.clock();
    DL.RF(dl, x, y, x + w, y + h, U4(0.031, 0.071, 0.136, 0.70), h / 2);
    if lag and lag > v + 0.002 then
        DL.RF(dl, x + math.max(0, math.min(w * v, w * lag - h)), y, x + w * lag, y + h, U4(1, 0.92, 0.95, 0.40), h / 2);   -- (what was just lost: never a sliver - that came out square, its corners poking out of the round edge)
    end
    if v <= 0 then return; end
    local fw = w * v;
    local pulse = (fxo == 'none') and 0.5 or (0.5 + 0.5 * math.sin(now * 2.2 + seed));   -- ('none': still - no breathing either)
    for k = 1, 4 do                                                  -- the coloured glow around it, breathing
        DL.RF(dl, x - k, y - k, x + fw + k, y + h + k, U4(c2[1], c2[2], c2[3], (0.11 - k * 0.022) * (0.75 + 0.5 * pulse)), h / 2 + k);
    end
    DL.RF(dl, x - 1, y - 1, x + fw + 1, y + h + 1, U4(c2[1], c2[2], c2[3], 0.85), h / 2 + 1);   -- the edge
    -- the fill: the two colours flow along the bar in slow waves
    local segs = math.max(4, math.floor(w / 40));
    local fx = fxo or cfg.bar_fx or 'flow';                          -- the bars' effect (a setting; fxo: this bar's own)
    local ph = (fx == 'flow') and (now * 0.35 + seed * 0.21) or 0.3;
    local function col_at(f)
        local u = 0.5 + 0.5 * math.sin((f * 1.6 - ph) * math.pi * 2);
        return U4(c1[1] + (c2[1] - c1[1]) * u, c1[2] + (c2[2] - c1[2]) * u, c1[3] + (c2[3] - c1[3]) * u, 1);
    end
    local r_ = math.min(h / 2, fw / 2);                              -- (the fill's two ends are round, like its edge)
    local L_ = (v < 0.985) and math.min(fw, math.max(8, h * 2.6)) or 0;   -- (its end lights up in the bar's own colour: not on a full bar)
    local lt_ = { c2[1] + (1 - c2[1]) * 0.85, c2[2] + (1 - c2[2]) * 0.85, c2[3] + (1 - c2[3]) * 0.85 };
    local function colx(px)                                          -- the fill's colour at px: the flowing colours, lighter towards the end
        local f = (px - x) / w;
        local u = 0.5 + 0.5 * math.sin((f * 1.6 - ph) * math.pi * 2);
        local c = { c1[1] + (c2[1] - c1[1]) * u, c1[2] + (c2[2] - c1[2]) * u, c1[3] + (c2[3] - c1[3]) * u };
        local t = (L_ > 0) and 0.45 * math.max(0, math.min(1, (px - (x + fw - L_)) / math.max(1, L_ - r_))) or 0;
        return U4(c[1] + (lt_[1] - c[1]) * t, c[2] + (lt_[2] - c[2]) * t, c[3] + (lt_[3] - c[3]) * t, 1);
    end
    DL.RF(dl, x, y, x + math.min(fw, h), y + h, colx(x), r_);
    DL.RF(dl, x + fw - math.min(fw, h), y, x + fw, y + h, colx(x + fw), r_);
    local cuts = {};                                                 -- (the strips: the colours' steps, and where the light starts)
    for k = 0, segs do cuts[#cuts + 1] = x + w * k / segs; end
    if L_ > 0 then cuts[#cuts + 1] = x + fw - L_; end
    table.sort(cuts);
    for k = 1, #cuts - 1 do
        local x1, x2 = math.max(x + r_, cuts[k]), math.min(x + fw - r_, cuts[k + 1]);
        if x2 > x1 then
            local a, b = colx(x1), colx(x2);
            DL.RFM(dl, x1, y, x2, y + h, a, b, b, a);
        end
    end
    -- the sheen: a soft band of light that runs along the bar every few seconds
    local sp = frac(now * 0.32 + seed * 0.137);
    local hx, hw = x - 40 + sp * (fw + 80), 40;
    local function band(x1, x2, a1, a2)
        local cx1, cx2 = math.max(x + math.min(h / 2, fw / 2), x1), math.min(x + fw - math.min(h / 2, fw / 2), x2);   -- (inside the round ends)
        if cx2 <= cx1 then return; end
        local f1, f2 = (cx1 - x1) / (x2 - x1), (cx2 - x1) / (x2 - x1);
        local b1, b2 = a1 + (a2 - a1) * f1, a1 + (a2 - a1) * f2;
        DL.RFM(dl, cx1, y, cx2, y + h, U4(1, 1, 1, b1), U4(1, 1, 1, b2), U4(1, 1, 1, b2), U4(1, 1, 1, b1));
    end
    if fx == 'flow' then
        band(hx - hw, hx, 0, 0.55);
        band(hx, hx + hw, 0.55, 0);
    elseif fx == 'electric' then
        -- a light electric crackle that lives inside the fill: thin jagged threads that jump about many times a
        -- second, brightening in pulses (never outside the bar)
        local beat = math.max(0, math.sin(now * 2.6 + seed)) ^ 3;
        local a = 0.18 + 0.55 * beat;
        C.clip(dl, { x, y }, { x + fw, y + h }, true);
        local tick = math.floor(now * 14);
        local step = math.max(4, h * 1.8);
        for pass = 1, 2 do
            local px, py = x, y + h / 2;
            local k = 0;
            while px < x + fw do
                k = k + 1;
                local r = frac(math.sin(tick * 31.7 + k * 12.9898 + seed * 7.1 + pass * 3.3) * 43758.5453);
                local nx = math.min(x + fw, px + step * (0.6 + 0.8 * frac(r * 7.7)));
                local ny = y + h * (0.12 + 0.76 * r);
                DL.L(dl, px, py, nx, ny, U4(0.92, 0.97, 1, a * ((pass == 1) and 1 or 0.4)), (pass == 1) and 1 or 1.6);
                px, py = nx, ny;
            end
        end
        DL.RF(dl, x, y, x + fw, y + h, U4(1, 1, 1, 0.10 * beat));
        dl:PopClipRect();
    elseif fx == 'pulse' then
        -- the whole fill brightens softly and back
        local b = 0.5 - 0.5 * math.cos(now * 2.2 + seed);
        DL.RF(dl, x, y, x + fw, y + h, U4(1, 1, 1, 0.22 * b), h / 2);
    end
end

-- Animated effects laid over the HP bars (the user's FootageCrate clips): stretched over the filled part, so the beam's
-- bright head sits where the HP ends. Which one: GENERAL tab > Bar overlay (for all), or each bar on its own.
local BAR_FX = {
    beam    = { fmt = 'beam/%03d.png',    wfmt = 'beam_w/%03d.png',    n = 65, fps = 15, tall = 14 },   -- Electric Beam (its core ~ the bar's thickness)
    inferno = { fmt = 'inferno/%02d.png', wfmt = 'inferno_w/%02d.png', n = 41, fps = 24, tall = 7 },    -- Blue Inferno
};
-- The effect takes the bar's colour (BARS > Your HP bar / Target bar): drawn from white copies of its frames (_w), tinted.
-- White bars keep the effect's own colours.
C.FXTINT = { pink = { 1.0, 0.52, 0.86 }, red = { 1.0, 0.46, 0.42 }, green = { 0.55, 1.0, 0.62 } };
function C.fxtint(choice) return C.FXTINT[choice or 'pink']; end
local function bar_fx_for(which)                                    -- which: 'target', 'party', 'alliance', 'equip', 'pet'
    local k = cfg['barfx_' .. which] or 'same';
    if k == 'same' then k = cfg.barfx or 'none'; end
    return BAR_FX[k];
end
local function bar_overlay(x, y, fw, h, fx, seed, tint)
    if fx == nil or fw < 2 or C.bigchat then return; end            -- (not over the pad's big chat: it draws on top of every window)
    local k = (math.floor(os.clock() * fx.fps) + math.floor(seed * 7)) % fx.n;
    local t = tex(string.format((tint and fx.wfmt) or fx.fmt, k));
    if t == nil then return; end
    local fl = nil;
    pcall(function() fl = imgui.GetForegroundDrawList(); end);       -- on top, so it's never cut by its window
    if fl == nil then return; end
    local k = math.max(0.3, math.min(1, tonumber(cfg.barfx_size) or 0.6));   -- (BARS > Height: how far it reaches out of the bar)
    local hh = math.max(6, h * fx.tall * k);
    local a = math.max(0, math.min(1, tonumber(cfg.barfx_alpha) or 1));
    local c = tint or { 1, 1, 1 };
    local y0, y1 = y + h / 2 - hh / 2, y + h / 2 + hh / 2;
    pcall(function()                                                 -- (the frames are weak at their ends: their middle stretched over
        DL.I(fl, t.ptr, x, y0, x + fw, y1, 0.06, 0, 0.95, 1, U4(c[1], c[2], c[3], a));   -- the bar, and a mirrored
        DL.I(fl, t.ptr, x, y0, x + fw, y1, 0.95, 0, 0.06, 1, U4(c[1], c[2], c[3], a * 0.55));   -- copy, so it fills it evenly)
    end);
end
function C.hexpts(x, y, r)                                           -- (a hexagon's corners, pointy top)
    local out = {};
    for k = 0, 5 do local an = -math.pi / 2 + k * math.pi / 3; out[k + 1] = { x + r * math.cos(an), y + r * math.sin(an) }; end
    return out;
end
function C.hexdot(dl, x, y, r, col)                                  -- (a filled hexagon, in one go: as six triangles their seams
    local p_ = C.hexpts(x, y, r);                                    --  showed as a dark cross over what was under it)
    if not pcall(function() dl:AddConvexPolyFilled(p_, col); end) then
        for k = 1, 6 do dl:AddTriangleFilled({ x, y }, p_[k], p_[k % 6 + 1], col); end
    end
end
function C.hexring(dl, x, y, r, col, th)                             -- (a hexagon's edge)
    local p_ = C.hexpts(x, y, r);
    for k = 1, 6 do dl:AddLine(p_[k], p_[k % 6 + 1], col, th or 1); end
end
-- the same for YunaEquip's own HP bar ('Separate bars'), which lives in equip.lua
YUI_HIDE_STATBARS = function() return C.head_where and C.head_where() == 'head'; end   -- (equip.lua: BARS > Where = Over your head - Hex link mode only)
YUI_BAR_OVERLAY = function(x, y, fw, h, seed) bar_overlay(x, y, fw, h, bar_fx_for('equip'), seed or 1, C.fxtint(cfg.my_hp_color or cfg.hp_color or 'pink')); end
-- BARS > TP bar effect (Vex mode): from 1000 TP your TP bar crackles like the target bar, in gold (images/dd2tp) -
-- stronger at 2000, strongest at 3000, a short flash as each step is reached
C.TPFX = { tier = 0 };
YUI_TP_FX = function(x, y, w, h, v, tp)
    local T = C.TPFX;
    local tier = math.min(3, math.floor((tonumber(tp) or 0) / 1000));
    if tier > T.tier then T.t0 = os.clock(); end
    T.tier = tier;
    if cfg.tp_fx == false or tier < 1 or C.bigchat then return; end
    local fw = w * math.max(0, math.min(1, v or 0));
    if fw < 2 then return; end
    local t = tex(string.format('dd2tp/%02d.png', math.floor(os.clock() * 24) % 48));
    if t == nil then return; end
    local fl = nil;
    pcall(function() fl = imgui.GetForegroundDrawList(); end);       -- (on top, so its glow isn't cut by the bar's small window)
    if fl == nil then return; end
    local v0, v1 = 0.36, 0.64;                                       -- (only the frame's band - the bar's own height, no glow round it:
    local bh = h * 1.15;                                             --  the crackling white core runs inside the TP bar)
    local k = bh / ((v1 - v0) * 48);
    local u1 = math.min(1, fw / (1024 * k));                         -- (the frame at its own scale, as much as the TP covers)
    local fa = T.t0 and math.max(0, 1 - (os.clock() - T.t0) / 0.6) or 0;   -- (a short brightening as a step is reached)
    local a = math.min(1, ({ 0.70, 0.85, 1.0 })[tier] + 0.3 * fa);
    local cy = y + h / 2;
    pcall(function() DL.I(fl, t.ptr, x, cy - bh / 2, x + fw, cy + bh / 2, 0, v0, u1, v1, U4(1, 1, 1, a)); end);
end

----------------------------------------------------------------------------------------------------
-- Game data
----------------------------------------------------------------------------------------------------
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
               'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' };
local lag = {};                                                     -- per bar: the draining "what was lost" value
local function lagged(key, v, dt)
    local l = lag[key];
    if l == nil or v >= l then l = v; else l = math.max(v, l - dt * 0.5); end
    lag[key] = l;
    return l;
end
-- "Show party" / "Show alliance" (GENERAL tab): fill the empty places with pretend members, so the lists can be placed
-- and sized when you're alone (not saved: they're off again next time)
local PREVIEW = { party = false, alliance = false };
local DEMO = { 'Omni', 'Slayern', 'Tankie', 'Ninjy', 'Bardo', 'Corsi' };
local function lead_mix(u, a)
    return U4(1.0 + (0.62 - 1.0) * u, 0.36 + (0.40 - 0.36) * u, 0.62 + (1.0 - 0.62) * u, a);
end
function LEAD_MARK(dl, cx, cy, r, alliance, a, style)
    a = a or 1;
    style = style or 'dots';
    local dark = U4(0, 0, 0, 0.7 * a);
    if style == 'vdots' then local n = alliance and 3 or 2;
        local rr = r * 0.46;
        local y0 = cy - (n - 1) * rr * 1.05;
        for k = 1, n do
            local py = y0 + (k - 1) * rr * 2.1;
            DL.CF(dl, cx, py, rr + 1.2, dark, 16);
            DL.CF(dl, cx, py, rr, lead_mix((k - 1) / math.max(1, n - 1), a), 16);
        end elseif style == 'dots' then local n = alliance and 3 or 2;
        local rr = r * 0.46;
        local x0 = cx - (n - 1) * rr * 0.92;
        for k = 1, n do
            local px = x0 + (k - 1) * rr * 1.84;
            DL.CF(dl, px, cy, rr + 1.2, dark, 16);
            DL.CF(dl, px, cy, rr, lead_mix((k - 1) / math.max(1, n - 1), a), 16);
        end elseif style == 'bar' then local n = alliance and 2 or 1;
        for k = 1, n do
            local x = cx + (k - (n + 1) / 2) * r * 0.75;
            local y0, y1 = cy - r * 0.95, cy + r * 0.95;
            DL.L(dl, x, y0, x, y1, dark, 4);
            pcall(function()
                DL.RFM(dl, x - 1.2, y0, x + 1.2, y1, lead_mix(0, a), lead_mix(0, a), lead_mix(1, a), lead_mix(1, a));
            end);
            DL.CF(dl, x, y0 + 0.5, 2.2, U4(1, 1, 1, a), 10);   -- the bright tip, like the bars'
        end elseif style == 'gem' then local function diamond(rr, col, th)
            local p = { { cx, cy - rr }, { cx + rr * 0.72, cy }, { cx, cy + rr }, { cx - rr * 0.72, cy } };
            if th then for k = 1, 4 do dl:AddLine(p[k], p[k % 4 + 1], col, th); end
            else dl:AddTriangleFilled(p[1], p[2], p[3], col); dl:AddTriangleFilled(p[1], p[3], p[4], col); end
        end
        if alliance then diamond(r * 1.25, U4(1.0, 0.62, 0.18, 0.75 * a), 1.2); end
        diamond(r * 0.95, dark, 3);
        diamond(r * 0.95, U4(1.0, 0.62, 0.18, a));
        diamond(r * 0.52, U4(1.0, 0.42, 0.68, a));
        DL.CF(dl, cx - r * 0.12, cy - r * 0.28, math.max(1, r * 0.12), U4(1, 1, 1, 0.95 * a), 8); elseif style == 'halo' then local function ring(rr, th)
            local n = 28;
            for k = 0, n - 1 do
                local a0, a1 = k / n * math.pi * 2 - math.pi / 2, (k + 1) / n * math.pi * 2 - math.pi / 2;
                local u = (k < n / 2) and (k / (n / 2)) or ((n - k) / (n / 2));
                DL.L(dl, cx + math.cos(a0) * rr, cy + math.sin(a0) * rr, cx + math.cos(a1) * rr, cy + math.sin(a1) * rr, lead_mix(u, a), th);
            end
        end
        DL.C(dl, cx, cy, r * 0.82, dark, 24, 3.4);
        ring(r * 0.82, 1.8);
        if alliance then ring(r * 1.2, 1.1); end
        DL.CF(dl, cx, cy, r * 0.30, U4(1, 1, 1, a), 12); else local w, top, base = r * 1.15, cy - r * 0.62, cy + r * 0.55;
        local pts = { { cx - w, base }, { cx - w, top + r * 0.18 }, { cx - w * 0.48, cy - r * 0.02 }, { cx, top },
                      { cx + w * 0.48, cy - r * 0.02 }, { cx + w, top + r * 0.18 }, { cx + w, base } };
        for k = 1, #pts do dl:AddLine(pts[k], pts[k % #pts + 1], U4(0, 0, 0, 0.75 * a), 2.6); end
        local mid = { cx, base };
        local c1, c2 = U4(1.00, 0.86, 0.46, a), U4(0.96, 0.70, 0.26, a);
        for k = 2, #pts - 2 do dl:AddTriangleFilled(mid, pts[k], pts[k + 1], (k % 2 == 0) and c1 or c2); end
        dl:AddTriangleFilled(mid, pts[1], pts[2], c2);
        dl:AddTriangleFilled(mid, pts[#pts - 1], pts[#pts], c2);
        DL.L(dl, cx - w, base - r * 0.14, cx + w, base - r * 0.14, U4(0.70, 0.46, 0.14, a), 1);
        for _, k in ipairs({ 2, 4, 6 }) do dl:AddCircleFilled(pts[k], math.max(1, r * 0.16), U4(1, 0.97, 0.85, a), 8); end
        if alliance then
            DL.CF(dl, cx, cy + r * 0.16, r * 0.24, U4(0.95, 0.45, 0.06, a), 10);
            DL.CF(dl, cx + r * 0.06, cy + r * 0.12, r * 0.12, U4(1.0, 0.62, 0.18, a), 8);
        end
    end
end
local function member(i)
    local p = AshitaCore:GetMemoryManager():GetParty();
    if p:GetMemberIsActive(i) == 0 then
        if (i < 6 and PREVIEW.party) or (i >= 6 and PREVIEW.alliance) then
            local k = i % 6 + 1;
            local nm = (i < 6) and DEMO[k] or ('Ally ' .. (i - 5));
            for j = 0, 17 do                                         -- (never the name of someone really there: two cards would share a place)
                if p:GetMemberIsActive(j) ~= 0 and (p:GetMemberName(j) or '') == nm then nm = 'Member ' .. (i + 1); break; end
            end
            return { name = nm, zone = 0, job = (i * 7) % 22 + 1, lvl = 75, sub = (i * 5) % 22 + 1,
                     sublvl = 37, hp = 900 + i * 61, mp = 300 + i * 47, tp = (i * 450) % 3000, hpp = 1 - (i % 5) * 0.17,
                     mpp = 1 - (i % 4) * 0.2, idx = 0, inzone = true, fake = true, leader = (k == 1), aleader = (i == 0), far = (k == 5) };
        end
        return nil;
    end
    local m = { name = p:GetMemberName(i), zone = p:GetMemberZone(i), job = p:GetMemberMainJob(i), lvl = p:GetMemberMainJobLevel(i),
                sub = p:GetMemberSubJob(i), sublvl = p:GetMemberSubJobLevel(i), hp = p:GetMemberHP(i), mp = p:GetMemberMP(i),
                tp = p:GetMemberTP(i), hpp = p:GetMemberHPPercent(i) / 100, mpp = p:GetMemberMPPercent(i) / 100,
                idx = p:GetMemberTargetIndex(i) };
    m.inzone = (m.zone == p:GetMemberZone(0));
    if i == 0 and (m.job or 0) == 0 then                             -- (yourself, with the party list's job not filled in - solo, /anon: from
        pcall(function()                                             --  your own character, as the game's own menu shows it)
            local pl = AshitaCore:GetMemoryManager():GetPlayer();
            m.job, m.lvl = pl:GetMainJob() or 0, pl:GetMainJobLevel() or 0;
            m.sub, m.sublvl = pl:GetSubJob() or 0, pl:GetSubJobLevel() or 0;
            if (m.mpp or 0) == 0 and (pl:GetMPMax() or 0) > 0 then m.mpp = (m.mp or 0) / pl:GetMPMax(); end
        end);
    end
    if i ~= 0 and m.inzone then                                      -- how far they are: beyond spell range (or too far to be seen) = far
        pcall(function()
            if (m.idx or 0) == 0 then m.far = true; return; end
            local d2 = AshitaCore:GetMemoryManager():GetEntity():GetDistance(m.idx);
            if type(d2) == 'number' and d2 >= 0 then
                m.dist = math.sqrt(d2);
                m.far = m.dist > (tonumber(cfg.party_range) or 20.8);
            end
        end);
    end
    pcall(function()
        local sid = p:GetMemberServerId(i);
        local lead = (i < 6 and p:GetAlliancePartyLeaderServerId1()) or (i < 12 and p:GetAlliancePartyLeaderServerId2()) or p:GetAlliancePartyLeaderServerId3();
        m.leader = (sid ~= 0 and sid == lead);
        local al = p:GetAllianceLeaderServerId();
        local others = (p:GetAlliancePartyLeaderServerId2() or 0) ~= 0 or (p:GetAlliancePartyLeaderServerId3() or 0) ~= 0;
        m.aleader = others and sid ~= 0 and sid == al;               -- (only in an alliance)
        if i == 0 and (lead or 0) == 0 and (PREVIEW.party or PREVIEW.alliance) then   -- (alone, with pretend members: you lead them,
            m.leader, m.aleader = true, PREVIEW.alliance and true or false;           --  so the marks show while you place the lists)
        end
    end);
    return m;
end
-- Buffs and debuffs. Your own come from the game; the other party members' arrive in packet 0x076 (the server
-- doesn't send the alliance's). The icons are the game's own, made into pictures once each.
local DEBUFF = {};
for id in ('1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,28,29,30,31,128,129,130,131,132,133,134,135,136,137,' ..
    '138,139,140,141,142,143,144,145,146,147,148,149,155,156,168,171,172,173,174,175,186,189,192,193,194,223,259,260,261,262,' ..
    '263,264,291,298,299,309,391,392,393,394,395,396,397,398,399,400,448,449,450,451,452,404,557,536,558,559,560,561,562,563,' ..
    '564,565,566,567,572,576,597,798,805,630,631'):gmatch('%d+') do DEBUFF[tonumber(id)] = true; end
local party_buffs = {};                                             -- server id -> { status ids }
local function read_party_buffs(e)
    local t = {};
    for i = 0, 4 do
        local off = 0x04 + 0x30 * i + 1;
        local id = struct.unpack('L', e.data, off);
        if id > 0 then
            local list = {};
            for j = 0, 31 do
                local hi = bit.lshift(ashita.bits.unpack_be(e.data, off + 7, j * 2, 2), 8);  -- (the packet's bytes, as the low part)
                local b = hi + struct.unpack('B', e.data, off + 0x10 + j);
                if b == 255 then break; end
                list[#list + 1] = b;
            end
            t[id] = list;
        end
    end
    party_buffs = t;
end
function C.party_buffs_seed()                                        -- (loaded after the login, or reloaded: the server's last party buffs taken from
    local ok, pk, at = pcall(vana.packets.last, true, 0x076);         --  VanaCore's copy - it sends them only when one changes, so the members'
    if not ok or type(pk) ~= 'string' or #pk < 0x04 + 0x30 then return; end   --  buffs stayed off their cards until someone cast a buff)
    read_party_buffs({ id = 0x076, data = pk });
end
-- BUFFS > Hide on party cards: { section, { buff id, its setting, its name, its tooltip }... } - shown unless the player ticks one
C.BUFF_HIDE = {
    { 'ABYSSEA', {
        { 285, 'buff_hide_visitant', 'Visitant', 'Your time left in Abyssea.' },
        { 287, 'buff_hide_atma', 'Atma', 'Every Atma is the same icon, so three of them make a row.' },
        { { 80, 81, 82, 83, 84, 85, 86, 88, 89, 90, 91, 92, 93, 190, 191 }, 'buff_hide_abyenh', 'Enhancement effects',
          "The Cruor boosts (STR to CHR, Max HP / MP, Accuracy, Attack, Evasion, Defense, Magic Attack / Defense) - only while you're in Abyssea: the same buffs from spells elsewhere still show.", true } } },
    { 'REGION', {
        { 253, 'buff_hide_signet', 'Signet', 'From a Conquest guard.' },
        { 256, 'buff_hide_sanction', 'Sanction', 'From an Aht Urhgan Immigration NPC.' },
        { 268, 'buff_hide_sigil', 'Sigil', 'From a Campaign Allied Notes NPC.' } } },
    { 'EXPERIENCE RINGS', {
        { 249, 'buff_hide_dedication', 'Dedication', 'The bonus experience from rings like Emperor Band or Chariot Band.' },
        { 579, 'buff_hide_commitment', 'Commitment', 'The bonus capacity / experience from rings like Capacity Ring.' } } },
};
function C.in_abyssea()                                              -- (you're in an Abyssea zone - its name, read again each second)
    local A = C.ABYZ or {};
    C.ABYZ = A;
    if os.clock() - (A.t or -9) > 1 then
        A.t, A.on = os.clock(), false;
        pcall(function()
            local z = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0) or 0;
            local n = AshitaCore:GetResourceManager():GetString('zones.names', z) or '';
            A.on = n:find('Abyssea') ~= nil;
        end);
    end
    return A.on;
end
function C.buff_hidden_set()                                         -- { [buff id] = true } for the ones ticked (a list of ids: all of them; [5]: only in Abyssea)
    local set = {};
    for _, sec in ipairs(C.BUFF_HIDE) do
        for _, b in ipairs(sec[2]) do
            if cfg[b[2]] == true and (not b[5] or C.in_abyssea()) then
                if type(b[1]) == 'table' then for _, id in ipairs(b[1]) do set[id] = true; end else set[b[1]] = true; end
            end
        end
    end
    return set;
end
local function member_buffs(i)
    local out = {};
    if i == 0 then
        local pl = AshitaCore:GetMemoryManager():GetPlayer();         -- (the game's own icons, as its buff bar: a Cursna'd Curse
        local ok, b = pcall(function() return pl:GetStatusIcons(); end);  --  leaves at once; else the buff list)
        if not (ok and type(b) == 'table') then b = pl:GetBuffs(); end
        if b then for k = 0, 32 do local v = tonumber(b[k]); if v and v > 0 and v ~= 255 then out[#out + 1] = v; end end end
    elseif i < 6 then
        local pt = AshitaCore:GetMemoryManager():GetParty();
        local z0, zi = pt:GetMemberZone(0) or 0, pt:GetMemberZone(i) or 0;
        if z0 ~= 0 and zi ~= 0 and zi ~= z0 then return out; end    -- (in another zone: no buffs shown - they're not seen from here)
        local sid_ = pt:GetMemberServerId(i);
        local list = (C.peer_buffs and C.peer_buffs(sid_)) or party_buffs[sid_];   -- (one of your own characters: its YunaUI's list, at once -
        if list then for _, v in ipairs(list) do if v > 0 and v ~= 255 then out[#out + 1] = v; end end end   --  the server's comes only when
                                                                     --  a buff changes, and was empty when they joined)
    end
    -- debuffs first, so they're easy to spot; otherwise the game's own order (kept steady, so nothing swaps places)
    local deb, rest = {}, {};
    local hide_ = C.buff_hidden_set();                               -- (BUFFS > Hide on party cards: each one ticked by the player - shown by default)
    for _, v in ipairs(out) do
        if hide_[v] then                                             -- (left out)
        elseif DEBUFF[v] then deb[#deb + 1] = v; else rest[#rest + 1] = v; end
    end
    for _, v in ipairs(rest) do deb[#deb + 1] = v; end
    return deb;
end
local icons = {};
local function buff_icon(id, px)
    -- your redrawn sets (images/status/HD, XIView, Tetsouou: <id>.png); a missing one falls back to the game's icon
    -- OmniUI's own pictures first (images/status/Omni), unless you pick the game's
    local set = cfg.omni_fx ~= false and 'Omni' or 'game';
    if set ~= 'game' then
        local name = 'status/' .. set .. '/' .. id .. '.png';
        px = px and math.floor(px + 0.5) or nil;
        if px and px >= 8 and px <= 128 then                         -- (made at the size it's drawn: crisp at any Size)
            local t = C.tex_at(name, px);
            if t then return t; end
        end
        local t = tex(name);
        if t then return t; end
    end
    if icons[id] ~= nil then return icons[id] or nil; end
    icons[id] = false;
    pcall(function()
        local info = AshitaCore:GetResourceManager():GetStatusIconByIndex(id);
        if info == nil or info.Bitmap == nil or (info.ImageSize or 0) <= 0 then return; end
        local ptr = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), info.Bitmap, math.max(info.ImageSize, (type(info.Bitmap) == 'string') and #info.Bitmap or 0), 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, ptr) == ffi.C.S_OK then
            local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]));
            pcall(function()                                         -- (the game's original icons: most sit on a black square, a few like Blind don't - the
                local res, rect = t:LockRect(0, nil, 0);             --  near-black joined to the edge is made see-through, so all look the same, clean; the
                if res ~= ffi.C.S_OK or rect == nil then return; end --  icon's own dark parts inside its outline stay)
                local w, h = 32, 32;
                pcall(function() local dr, d = t:GetLevelDesc(0); if dr == ffi.C.S_OK and d ~= nil then w, h = tonumber(d.Width), tonumber(d.Height); end end);
                local bits, pitch = ffi.cast('uint8_t*', rect.pBits), tonumber(rect.Pitch);
                local function bg(x, y) local q = bits + y * pitch + x * 4; return q[3] == 0 or math.max(q[0], q[1], q[2]) <= 24; end   -- (see-through or near-black)
                local seen, queue, opq = {}, {}, 0;
                for y = 0, h - 1 do for x = 0, w - 1 do if (bits + y * pitch + x * 4)[3] > 0 then opq = opq + 1; end end end
                local function push(x, y) local k = y * w + x; if not seen[k] and bg(x, y) then seen[k] = true; queue[#queue + 1] = { x, y }; end end
                for x = 0, w - 1 do push(x, 0); push(x, h - 1); end
                for y = 1, h - 2 do push(0, y); push(w - 1, y); end
                local i, gone, core = 1, 0, false;
                while i <= #queue do
                    local x, y = queue[i][1], queue[i][2]; i = i + 1;
                    if (bits + y * pitch + x * 4)[3] > 0 then gone = gone + 1; end
                    if math.abs(x - w / 2) < 4 and math.abs(y - h / 2) < 4 then core = true; end
                    if x > 0 then push(x - 1, y); end
                    if x < w - 1 then push(x + 1, y); end
                    if y > 0 then push(x, y - 1); end
                    if y < h - 1 then push(x, y + 1); end
                end
                if gone > 0 and not core and gone < opq * 0.7 then      -- (it would reach the middle, or most of it: a dark icon itself (Regen) - kept as it is)
                    for _, e in ipairs(queue) do (bits + e[2] * pitch + e[1] * 4)[3] = 0; end
                end
                t:UnlockRect(0);
            end);
            icons[id] = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
        end
    end);
    return icons[id] or nil;
end
local function buff_name(id)
    local ok, n = pcall(function() return AshitaCore:GetResourceManager():GetString('buffs.names', id); end);
    return (ok and n and n ~= '') and n or ('#' .. id);
end
-- Rows of icons (perrow per row, at most rows rows), going right from x (dir 1) or left from x (dir -1); hovering one
-- shows its name. Returns the width and height used.
-- Each party member's buffs can be folded away: click their job icon (cfg.buffs_off[name] = true). v per member goes
-- 0 (hidden) .. 1 (shown) over ~0.45 s; pop = when the icon was clicked (it bounces)
local BUFFS = { v = {}, pop = {}, last = nil, dt = 0 };
function BUFFS.tick()
    local now = os.clock();
    BUFFS.dt = BUFFS.last and math.min(0.1, now - BUFFS.last) or 0;
    BUFFS.last = now;
end
-- Your enhancing magic duration from your gear, read from the game: each piece's description ("Enhancing magic effect
-- duration +30%"); the pieces whose text gives no number take the CatsEyeXI server's value (catseyexi.com item mods 890).
-- Read several times a second and kept for a few seconds, so the cast's set - worn only while casting - is the one counted.
BUFFS.ENH_FIX = { [11148] = 20, [11248] = 10, [11383] = 25, [11575] = 3, [16204] = 10, [27947] = 15 };   -- Estq. Houseaux +2 / +1,
BUFFS.ENH_ID = {};                                                   --  Mirage Charuqs +1, Grapevine Cape, Estoqueur's Cape, Atrophy Gloves
function BUFFS.enh_of(id)                                            -- (one item's %, read once)
    local v = BUFFS.ENH_ID[id];
    if v ~= nil then return v; end
    v = BUFFS.ENH_FIX[id] or 0;
    if not BUFFS.ENH_FIX[id] then
        pcall(function()
            local r = AshitaCore:GetResourceManager():GetItemById(id);
            local d = ((r and r.Description and r.Description[1]) or ''):lower():gsub('[\r\n]', ' ');
            local n = d:match('enhancing magic[%a%s%.]-duration%s*%+%s*(%d+)') or d:match('enh%.? mag%.? eff%.? dur%.?%s*%+%s*(%d+)');
            v = tonumber(n) or 0;
        end);
    end
    BUFFS.ENH_ID[id] = v;
    return v;
end
function BUFFS.enh_now()                                             -- (all your equipped pieces together, %)
    local t = 0;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        for slot = 0, 15 do
            local e = inv:GetEquippedItem(slot);
            if e and (e.Index or 0) ~= 0 then
                local it = inv:GetContainerItem(bit.rshift(bit.band(e.Index, 0xFF00), 8), bit.band(e.Index, 0x00FF));
                if it and it.Id and it.Id ~= 0 and it.Id ~= 65535 then t = t + BUFFS.enh_of(it.Id); end
            end
        end
    end);
    return t;
end
function BUFFS.enh_sample()                                          -- (a few times a second: the highest of the last few seconds is the cast's)
    local now = os.clock();
    if now - (BUFFS.enh_t or -9) < 0.15 then return; end
    BUFFS.enh_t = now;
    local H = BUFFS.enh_h or {};
    BUFFS.enh_h = H;
    H[#H + 1] = { now, BUFFS.enh_now() };
    while #H > 0 and now - H[1][1] > 4 do table.remove(H, 1); end
end
function BUFFS.enh_recent()
    local m = 0;
    for _, x in ipairs(BUFFS.enh_h or {}) do if x[2] > m then m = x[2]; end end
    return m;
end
BUFFS.SP_BASE = { [107] = 180, [110] = 60, [111] = 60 };
function BUFFS.sane(len, spell, buff)                                -- (a measured length that fits what the spell can last: base x your gear x factor,
    if not len then return nil; end                                  --  well within half to double - a wrong match (another's cast, a renewal) is left out)
    local ok, g = pcall(BUFFS.gear_len, spell, buff);
    if not ok or not g then return len; end
    if len < g * 0.55 or len > g * 2.0 then return nil; end
    return len;
end
function BUFFS.learn_factor(spell, buff, real)                       -- (an enhancing spell's real length against base x your gear: the rest of your bonus, kept)
    local base = BUFFS.SP_BASE[spell] or BUFFS.DUR[buff];
    if not base or not real or real < 10 then return; end
    local sk = nil;
    pcall(function() local r = AshitaCore:GetResourceManager():GetSpellById(spell); sk = r and r.Skill; end);
    if sk ~= 34 then return; end
    local f = real / (base * (1 + BUFFS.enh_recent() / 100));
    if f < 0.6 or f > 2.5 then return; end                           -- (way off: something else - another caster's, a renewal)
    BUFFS.keep('factor', math.floor(f * 1000 + 0.5) / 1000);
end            -- (a spell's own base where its buff's is another's: Phalanx II, Regen II / III)
function BUFFS.gear_len(spell, buff)                                -- (an enhancing spell you cast on someone: its base length times your gear's bonus)
    local base = BUFFS.SP_BASE[spell] or BUFFS.DUR[buff];
    if not base then return nil; end
    local sk = nil;
    pcall(function() local r = AshitaCore:GetResourceManager():GetSpellById(spell); sk = r and r.Skill; end);
    if sk ~= 34 then return nil; end                                 -- (enhancing magic only: songs and the rest keep their own lengths)
    local L = type(cfg.buff_learn) == 'table' and cfg.buff_learn or {};
    local f = math.max(0.5, math.min(3, tonumber(L.factor) or 1));   -- (what your casts on yourself showed beyond the gear's text: traits, merits, the server's own)
    return math.floor(base * (1 + BUFFS.enh_recent() / 100) * f + 0.5);
end
function BUFFS.off(key) return type(cfg.buffs_off) == 'table' and cfg.buffs_off[key] == true; end
-- The buffs you cast on party members: when one lands ("gains the effect of", from your own spell) its timer starts, for
-- that spell's duration - learned from yourself when you've cast it on you (your gear counted: your own timer is exact),
-- otherwise the spell's usual duration. Kept per spell, not per buff: Honor March and Victory March are both "March", each
-- with its own timer. Gone when it runs out, when they lose it, or on zoning.
BUFFS.cast, BUFFS.pend = {}, {};
BUFFS.DUR = { [40] = 1800, [41] = 1800, [33] = 180, [43] = 150, [42] = 75, [116] = 180, [36] = 300, [37] = 300, [39] = 600,
              [113] = 3600, [71] = 300, [69] = 300, [100] = 150, [101] = 150, [102] = 150, [103] = 150, [104] = 150, [105] = 150,
              [106] = 150, [107] = 150, [108] = 150, [109] = 150, [110] = 150, [111] = 150,
              [195] = 120, [196] = 120, [197] = 120, [198] = 120, [199] = 120, [200] = 120, [201] = 120, [214] = 120, [215] = 120,
              [216] = 120, [217] = 120, [218] = 120, [219] = 120, [222] = 120, [223] = 120,
              [178] = 180, [179] = 180, [180] = 180, [181] = 180, [182] = 180, [183] = 180, [184] = 180, [185] = 180 };   -- (SCH's storms)
function BUFFS.composure()                                           -- (Composure on you: your own enhancing spells last about 3 times longer on you only)
    local on = false;
    pcall(function()
        local b = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();
        for i = 0, 31 do if b[i] == 419 then on = true; break; end end
    end);
    return on;
end
function BUFFS.learned(spell, other)                                -- (saved per spell: 's' .. its id on you, 'o' .. its id on someone else -
    local L = type(cfg.buff_learn) == 'table' and cfg.buff_learn or {};   --  seen on one of your own characters: Pianissimo songs, sung in other
    local c_ = tonumber(L['c' .. tostring(spell)]);                  --  gear, last longer than yours; 'c' .. its id on you under Composure: three
    return (other and tonumber(L['o' .. tostring(spell)])) or tonumber(L['s' .. tostring(spell)])   --  times its length elsewhere - a Red Mage who always
        or (c_ and math.floor(c_ / 3 + 0.5)) or nil;                 --  casts with it up still gets their gear's length)
end
function BUFFS.forget_once()                                         -- (once: the lengths learned on you before Composure was told apart - some were
    if cfg.buff_learn_v2 then return; end                            --  three times too long; they're learned again at the next casts)
    local L = {};
    if type(cfg.buff_learn) == 'table' then for k, v in pairs(cfg.buff_learn) do if type(k) == 'string' and k:sub(1, 1) == 'o' then L[k] = v; end end end
    cfg.buff_learn, cfg.buff_learn_v2 = L, true;
    pcall(save);
end
function BUFFS.keep(key, len)
    local L = {};
    if type(cfg.buff_learn) == 'table' then for k, v in pairs(cfg.buff_learn) do L[k] = v; end end   -- (a plain table: saved ones come back as T{})
    L[key] = len;
    cfg.buff_learn = L;
    save();
end
-- New timers between two readings of someone's buffs: one not there last time (counted down) just landed or was renewed -
-- two Ballads, the new one beside the old. { { id, seconds }, ... }
function BUFFS.diff(pv, pt, arr, now)
    local out = {};
    if not (pv and pt) then return out; end
    for id, list in pairs(arr) do
        local was = {};
        for _, v in ipairs(pv[id] or {}) do was[#was + 1] = v - (now - pt); end
        for _, v in ipairs(list) do
            local hit = nil;
            for j, w in ipairs(was) do if math.abs(v - w) < 3 then hit = j; break; end end
            if hit then table.remove(was, hit); elseif v > 5 then out[#out + 1] = { id, v }; end
        end
    end
    return out;
end
BUFFS.peer, BUFFS.opend = {}, {};
function BUFFS.share()                                               -- (each second: your own timers to your other characters' YunaUI)
    local now = os.clock();
    if now < (BUFFS.sh_at or 0) then return; end
    BUFFS.sh_at = now + 1;
    local ok_, n_ = pcall(function() return #vana.clients.list(); end);
    if not ok_ or (n_ or 0) < 2 then return; end
    local sid = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0) or 0;
    if sid == 0 then return; end
    BUFFS.mine();
    local parts = {};
    if cfg.party_buff_timers ~= false then
        for id, l in pairs(BUFFS.marr or {}) do
            local a = {};
            for k, v in ipairs(l) do a[k] = string.format('%.1f', v); end
            parts[#parts + 1] = id .. '=' .. table.concat(a, ',');
        end
    end
    local ids = {};                                                  -- (and every buff you have, in the game's order: your other characters'
    pcall(function()                                                 --  party cards show them at once, timer or not)
        local ic = AshitaCore:GetMemoryManager():GetPlayer():GetStatusIcons();
        for k = 0, 31 do local v = tonumber(ic[k]); if v and v > 0 and v ~= 255 then ids[#ids + 1] = v; end end
    end);
    pcall(vana.ipc.send, 'bt ' .. sid .. ' ' .. table.concat(parts, ';') .. ' L' .. table.concat(ids, ','));
end
function BUFFS.on_ipc(e)
    local sid, body = tostring(e and e.message or ''):match('^bt (%d+) ?(.*)$');
    sid = tonumber(sid);
    if not sid then return; end
    local now, arr = os.clock(), {};
    for id, l in body:gmatch('(%d+)=([%d%.,]+)') do
        local a = {};
        for v in l:gmatch('[%d%.]+') do a[#a + 1] = tonumber(v); end
        arr[tonumber(id)] = a;
    end
    local old = BUFFS.peer[sid];
    local lst = nil;
    local ls_ = body:match('L([%d,]*)');
    if ls_ then lst = {}; for v in ls_:gmatch('%d+') do lst[#lst + 1] = tonumber(v); end end
    BUFFS.peer[sid] = { t = now, arr = arr, list = lst };
    local new = old and BUFFS.diff(old.arr, old.t, arr, now) or {};
    for _, nv in ipairs(new) do                                      -- (a buff you cast on them just showed up there: its real length on others)
        for j = #BUFFS.opend, 1, -1 do
            local o = BUFFS.opend[j];
            if now - o.t > 5 then table.remove(BUFFS.opend, j);
            elseif o.tid == sid and o.buff == nv[1] then
                table.remove(BUFFS.opend, j);
                local ol_ = math.floor(nv[2] + (now - o.t) + 0.5);
                if BUFFS.sane(ol_, o.sp, o.buff) then
                    BUFFS.keep('o' .. tostring(o.sp), ol_);
                    for _, bs in pairs(BUFFS.cast) do                -- (the same cast's timers on the others - a -ra: they had the guess, now the real length)
                        for _, e in ipairs(bs[o.buff] or {}) do
                            if e.sp == o.sp and math.abs(e.t0 - o.t) < 4 then e.dur, e.wait = ol_, nil; end
                        end
                    end
                end
                pcall(BUFFS.learn_factor, o.sp, o.buff, nv[2] + (now - o.t));
                break;
            end
        end
    end
end
function C.peer_buffs(sid)                                           -- (the buffs one of your own characters has, from its YunaUI a moment ago)
    local P = BUFFS.peer[sid];
    if P and P.list and os.clock() - P.t < 4 then return P.list; end
    return nil;
end
function BUFFS.cast_on(actor, tid, buff, spell)
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0) or 0;
    if actor ~= me or (buff or 0) <= 0 then return; end
    spell = tonumber(spell) or 0;
    if tid == me then                                                -- (on yourself: its real length is learned from your own timer - the new one
        BUFFS.pend[spell] = { os.clock(), buff };                    --  of that buff that appears around now, BUFFS.fresh)
        BUFFS.mt = nil; pcall(BUFFS.mine);
        return;
    end
    BUFFS.opend[#BUFFS.opend + 1] = { t = os.clock(), tid = tid, buff = buff, sp = spell };   -- (learned when it shows up on them)
    if #BUFFS.opend > 30 then table.remove(BUFFS.opend, 1); end
    pcall(BUFFS.forget_once);
    local Lo_ = type(cfg.buff_learn) == 'table' and tonumber(cfg.buff_learn['o' .. tostring(spell)]) or nil;   -- (seen on one of your own characters: exact)
    local okg_, g_ = pcall(BUFFS.gear_len, spell, buff);
    Lo_ = BUFFS.sane(Lo_, spell, buff);
    local Ls_ = BUFFS.sane(BUFFS.learned(spell, false), spell, buff); -- (measured on you - under Composure a third - when it fits)
    local dur = Lo_ or Ls_ or (okg_ and g_) or BUFFS.DUR[buff];      -- (else your gear's length, read from the game, times what your own casts taught)
    if BUFFS.dbg then                                                -- (/yui buffdebug: how this timer was worked out)
        local nm = tostring(spell);
        pcall(function() nm = AshitaCore:GetResourceManager():GetSpellById(spell).Name[1]; end);
        local src = (Lo_ and 'seen on your own character') or (Ls_ and 'learned on you') or ((okg_ and g_) and 'base x gear x factor') or (BUFFS.learned(spell, true) and 'learned on you') or 'default';
        local Lf_ = type(cfg.buff_learn) == 'table' and tonumber(cfg.buff_learn.factor) or nil;
        msg(string.format('[buffs] %s on %s: %s s (%s; base %s, gear +%d%%, factor %s, composure %s)', nm, tostring(tid), tostring(dur), src,
            tostring(BUFFS.SP_BASE[spell] or BUFFS.DUR[buff]), BUFFS.enh_recent(), Lf_ and string.format('%.2f', Lf_) or '-', tostring(BUFFS.composure())));
    end
    local wait = nil;                                                -- (no known length: it waits a moment for yours - the same cast on you too,
    if not dur then dur, wait = 6, true; end                         --  Accession, a -ra: your own timer gives it; none comes: no guessed timer)
    BUFFS.cast[tid] = BUFFS.cast[tid] or {};
    local list = BUFFS.cast[tid][buff] or {};
    BUFFS.cast[tid][buff] = list;
    for k = #list, 1, -1 do if list[k].sp == spell then table.remove(list, k); end end   -- (the same spell again: its timer starts over)
    list[#list + 1] = { t0 = os.clock(), dur = dur, sp = spell, wait = wait };
end
function BUFFS.learn_from()                                         -- (a spell you just cast on yourself: its full length with your gear, kept)
    local now = os.clock();
    for spell, pd in pairs(BUFFS.pend) do
        local t, buff = pd[1], pd[2];
        local f = nil;                                               -- (a new timer of that buff, seen within 4 s of the cast - before or after it:
        for _, x in ipairs((BUFFS.fresh and BUFFS.fresh[buff]) or {}) do   --  the server's timers can come before the "gains the effect")
            if not x.used and math.abs(x.t - t) < 4 and x.v > 5 then f = x; break; end
        end
        if f then
            f.used = true;
            BUFFS.pend[spell] = nil;
            local len = math.floor(f.v + 0.5);
            pcall(BUFFS.learn_factor, spell, buff, BUFFS.composure() and len / 3 or len);
            if BUFFS.composure() then                                -- (lengthened by Composure: kept apart - a third of it on others; a Red Mage's
                BUFFS.keep('c' .. tostring(spell), len);             --  Refresh / Haste on the party were timed three times too long)
                len = math.floor(len / 3 + 0.5);
                for _, bs in pairs(BUFFS.cast) do
                    for _, e in ipairs(bs[buff] or {}) do
                        if e.sp == spell and math.abs(e.t0 - t) < 4 and (e.wait or e.dur ~= len) then e.dur, e.wait = len, nil; end
                    end
                end
                goto next_pend;
            end
            BUFFS.keep('s' .. tostring(spell), len);
            local Lo = type(cfg.buff_learn) == 'table' and tonumber(cfg.buff_learn['o' .. tostring(spell)]) or nil;   -- (its length on others, if ever seen -
            for _, bs in pairs(BUFFS.cast) do                       --  not BUFFS.learned: that has the length on you just kept, and none was fixed)
                for _, e in ipairs(bs[buff] or {}) do                -- (the same cast on others - Protectra, a song: it landed on them before
                    if e.sp == spell and math.abs(e.t0 - t) < 4 then e.dur, e.wait = Lo or len, nil; end   --  your own length was known, so they had the usual one: now the real one)
                end
            end
        elseif now - t > 4 then BUFFS.pend[spell] = nil;
        end
        ::next_pend::
    end
end
function BUFFS.mine()
    local now = os.clock();
    if BUFFS.mt and now - BUFFS.mt < 0.25 then return BUFFS.mlist; end
    BUFFS.mt, BUFFS.mlist, BUFFS.marr = now, {}, {};                -- (marr: each buff's timers in the icons' order - two marches, two timers)
    pcall(function()
        if BUFFS.clk == nil then
            BUFFS.clk = false;
            local p = ashita.memory.find('FFXiMain.dll', 0, '8B0D????????8B410C8B49108D04808D04808D04808D04C1C3', 2, 0);
            local a = (p and p ~= 0) and ashita.memory.read_uint32(p) or 0;
            local b = (a and a ~= 0) and ashita.memory.read_uint32(a) or 0;
            if b and b ~= 0 then BUFFS.clk = b; end
        end
        if not BUFFS.clk then return; end
        local stamp = ashita.memory.read_uint32(BUFFS.clk + 0x0C);
        local pl = AshitaCore:GetMemoryManager():GetPlayer();
        local ic, tm = pl:GetStatusIcons(), pl:GetStatusTimers();
        local base = ((stamp - 0x3C307D70) * 60) % 4294967296;
        for k = 0, 31 do
            local id = tonumber(ic[k]);
            if id and id > 0 and id ~= 255 then
                local raw = tonumber(tm[k]) or 0;
                if raw < 0 then raw = raw + 4294967296; end
                if raw ~= 0x7FFFFFFF then
                    local rem = raw - base;
                    if rem < -2147483648 then rem = rem + 4294967296; elseif rem > 2147483647 then rem = rem - 4294967296; end
                    local s = math.max(0, rem / 60);
                    if s > 0 and (BUFFS.mlist[id] == nil or s < BUFFS.mlist[id]) then BUFFS.mlist[id] = s; end
                    local a_ = BUFFS.marr[id] or {}; BUFFS.marr[id] = a_; a_[#a_ + 1] = s;   -- (0: just ran out - kept, so the next icon keeps its own)
                end
            end
        end
    end);
    BUFFS.fresh = BUFFS.fresh or {};                                 -- (each buff's new timers: one not there last time - counted down - is a buff
    for _, nv in ipairs(BUFFS.diff(BUFFS.mprev, BUFFS.mprevt, BUFFS.marr, now)) do
        local fl = BUFFS.fresh[nv[1]] or {}; BUFFS.fresh[nv[1]] = fl;
        fl[#fl + 1] = { t = now, v = nv[2] };
    end
    for id, fl in pairs(BUFFS.fresh) do                              -- (kept 5 s)
        for j = #fl, 1, -1 do if now - fl[j].t > 5 then table.remove(fl, j); end end
        if #fl == 0 then BUFFS.fresh[id] = nil; end
    end
    BUFFS.mprev, BUFFS.mprevt = BUFFS.marr, now;
    if next(BUFFS.pend) then pcall(BUFFS.learn_from); end   -- (a buff you cast on yourself: its length learned for when you cast it on others)
    return BUFFS.mlist;
end
function BUFFS.flip(key)
    local t = {};
    if type(cfg.buffs_off) == 'table' then for k, v in pairs(cfg.buffs_off) do if v == true and k ~= key then t[k] = true; end end end
    if not BUFFS.off(key) then t[key] = true; end                    -- (a plain table: saved tables come back as T{})
    cfg.buffs_off = t;
    BUFFS.pop[key] = os.clock();
    save();
end
-- One buff's share of the fold: the ones nearest the job icon come out first and go back last (a ripple)
function BUFFS.part(v, k, n)
    local st = 0.10;
    local p = v * (1 + (n - 1) * st) - (k - 1) * st;
    p = math.max(0, math.min(1, p));
    return p, 1 - (1 - p) ^ 3;
end
local function draw_buffs(dl, x, y, list, size, perrow, rows, dir, timers, fold, tips)   -- (tips: hovering an icon shows its name and time left)
    local mx, my = imgui.GetMousePos();
    local n = math.min(#list, perrow * rows);
    if fold and fold <= 0 then return 0, 0; end
    BUFFS.ovl = fold ~= nil;                                        -- (a party card's: its timers on the icons, not under them)
    local th = 0;                                                   -- timers: a small line of seconds under each icon
    if timers and next(timers) then                                  -- (its size grows with the icons; TARGET > Debuff timer size on top)
        local tk = math.max(0.5, math.min(2.5, BUFFS.tk or tonumber(cfg.buff_timer_scale) or 1));   -- (BUFFS.tk: the enemy list's own text size)
        if BUFFS.ovl then tk = math.max(0.5, math.min(2.5, tonumber(cfg.party_timer_scale) or 1)); end   -- (a party card's: PARTY > Timer text size)
        imgui.SetWindowFontScale(math.max(0.55, math.min(2.6, 0.72 * (size / 22) * tk)));
        th = imgui.GetTextLineHeight();
        if BUFFS.ovl then                                            -- (under the icons: small, and no room taken - the cards below stay put)
            BUFFS.ofs = math.max(0.42, math.min(2.0, 0.50 * (size / 22) * tk));
            imgui.SetWindowFontScale(BUFFS.ofs);
            th = 0.0001;
            local nr = math.ceil(n / math.max(1, perrow));
            if nr > 1 then                                           -- (PARTY > Buffs per row, two or three rows: a gap for each row's timers -
                th = imgui.GetTextLineHeight() * 0.85;               --  they were hidden under the next row's icons; the block stays centred)
                y = y - (nr - 1) * th / 2;
            end
        end
    end
    local occ = BUFFS.occ or {};                                     -- (a party card's timers: a list per buff, one per icon of it - two marches)
    BUFFS.occ = occ;
    for k_ in pairs(occ) do occ[k_] = nil; end
    for k = 1, n do
        local id = list[k];
        local secs = timers and timers[id];
        if type(secs) == 'table' then
            occ[id] = (occ[id] or 0) + 1;
            secs = secs[occ[id]];
            if secs and secs <= 0 then secs = nil; end
        end
        local c, r = (k - 1) % perrow, math.floor((k - 1) / perrow);
        local ix = (dir == -1) and (x - (c + 1) * (size + 2) + 2) or (x + c * (size + 2));
        local iy = y + r * (size + 2 + th);
        if fold and fold < 1 then                                    -- folding: each slides in from / back to the job icon
            local p, e = BUFFS.part(fold, c + 1, math.min(n, perrow));
            if p <= 0 then goto next_buff; end
            local ox = (dir == -1) and (x - size) or x;              -- (where they fold to: next to the job icon)
            local fx = ox + (ix - ox) * e;
            local k = 0.45 + 0.55 * e;                               -- small while tucked away
            local cx, cy = fx + size / 2, iy + size / 2;
            if p < 1 then                                            -- a short pink-to-violet streak behind it as it moves
                local tail = (dir == -1) and (cx + size * 0.9 * (1 - e)) or (cx - size * 0.9 * (1 - e));
                DL.L(dl, cx, cy, tail, cy, U4(0.95, 0.45, 0.06, 0.35 * p * (1 - p) * 4), size * 0.35);
                DL.L(dl, cx, cy, tail, cy, U4(0.85, 0.70, 1.0, 0.6 * p * (1 - p) * 4), 1.2);
            end
            image(dl, buff_icon(id), cx - size * k / 2, cy - size * k / 2, cx + size * k / 2, cy + size * k / 2, { 1, 1, 1, math.min(1, p * 1.6) });
            goto next_buff;
        end
        ix, iy = math.floor(ix + 0.5), math.floor(iy + 0.5);           -- (on whole pixels: the icon's pixels land on the screen's)
        image(dl, buff_icon(id, size), ix, iy, ix + size, iy + size);
        if tips and mx >= ix and mx < ix + size and my >= iy and my < iy + size then   -- (TARGET > Debuff details on hover)
            local secs_ = secs;
            local tl = nil;
            if secs_ then
                local sec = math.max(0, math.ceil(secs_));
                tl = (sec >= 60) and string.format('%d:%02d left', math.floor(sec / 60), sec % 60) or string.format('%ds left', sec);
            end
            DL.R(dl, ix - 1, iy - 1, ix + size + 1, iy + size + 1, U4(1, 1, 1, 0.8), 2, C.rall, 1.2);
            YUI_TIP(buff_name(id) .. (tl and ('\n' .. tl) or ''), tonumber(cfg.buff_tip_scale) or 1);   -- (TARGET > Details size)
        end
        if secs then
            local str = (secs >= 3600) and string.format('%dh', math.floor(secs / 3600)) or (BUFFS.ovl and secs >= 60) and string.format('%dm', math.floor(secs / 60))   -- (a party card's: minutes rounded down, as the game's own icons)
                or ((secs >= 100) and string.format('%dm', math.floor(secs / 60 + 0.5)) or string.format('%d', math.ceil(secs)));
            local tw = imgui.CalcTextSize(str);
            local ty_ = BUFFS.ovl and (iy + size - 1) or (iy + size);   -- (a party card's: right under the icon, small - in the card's room, never over the icon)
            local room_ = size * 0.8;                                -- (its outline takes a pixel each side: a clear gap to the next)
            local fit_ = BUFFS.ovl and tw > room_;                   -- (wider than its icon: smaller, so a row of them never runs together - "3m6m5m")
            if fit_ then imgui.SetWindowFontScale(BUFFS.ofs * room_ / tw); tw = imgui.CalcTextSize(str); end
            local tc_ = (secs <= 10) and { 1, 0.55, 0.55, 1 } or { 1, 1, 1, 0.95 };
            if BUFFS.ovl then                                        -- (your buffs running out: orange in the last minute, red in the last 20 s)
                if secs <= 20 then tc_ = { 1.00, 0.36, 0.36, 1 }; elseif secs <= 60 then tc_ = { 1.00, 0.68, 0.24, 1 }; end
            end
            if BUFFS.ovl and C.HALO then                             -- (a party card's: a soft dark haze behind it, its size following the text's - readable on any ground, no plate)
                local _, th2_ = imgui.CalcTextSize(str); th2_ = tonumber(th2_) or 10;
                local r1_, r2_ = math.max(1.5, th2_ * 0.20), math.max(1, th2_ * 0.11);
                local c1_, c2_ = U4(0, 0, 0, 0.18), U4(0, 0, 0, 0.30);
                local hx_ = ix + (size - tw) / 2;
                for _, o in ipairs(C.HALO) do
                    DL.T(dl, hx_ + o[1] * r1_, ty_ + o[2] * r1_ * 0.85, c1_, str);
                    DL.T(dl, hx_ + o[1] * r2_, ty_ + o[2] * r2_ * 0.85, c2_, str);
                end
            end
            text(dl, ix + (size - tw) / 2, ty_, str, tc_);
            if fit_ then imgui.SetWindowFontScale(BUFFS.ofs); end
        end
        ::next_buff::
    end
    if th > 0 then imgui.SetWindowFontScale(1); end
    if n == 0 then return 0, 0; end
    return math.min(n, perrow) * (size + 2), math.ceil(n / perrow) * (size + 2 + th);
end

-- Debuffs on enemies (XIUI's way): the server never lists a monster's effects, so they're followed from the action
-- packets (0x028: "is afflicted with...", Dia/Bio and the like) and dropped on "wears off" / death (0x029).
local SPELL_DEBUFF = {};
for k, v in ('230=135,231=135,232=135,23=134,33=134,24=134,25=134,58=4,80=4,56=13,79=13,357=13,216=12,217=12,254=5,276=5,361=5,59=6,359=6,253=2,' ..
    '259=19,273=2,274=19,258=11,362=11,252=10,220=3,221=3,222=3,223=3,224=3,225=3,226=3,227=3,228=3,229=3,239=132,238=131,' ..
    '237=130,236=129,235=128,240=133,421=194,422=194,423=194,368=192,369=192,370=192,371=192,372=192,373=192,374=192,376=193,' ..
    '377=193,463=193,471=193,466=14,472=223,454=217,455=217,456=217,457=217,458=217,459=217,460=217,461=217,597=13,341=4,' ..
    '342=4,343=4,344=13,345=13,346=13,347=5,348=5,349=5,350=3,351=3,352=3,319=147,508=168,286=21,256=31,257=9,98=19,356=4,' ..
    '366=12,255=7,365=7,278=186,279=186,280=186,281=186,282=186,283=186,284=186,285=186'):gmatch('(%d+)=(%d+)') do
    SPELL_DEBUFF[tonumber(k)] = tonumber(v);
end
local function set_of(s) local t = {}; for n in s:gmatch('%d+') do t[tonumber(n)] = true; end return t; end
local MSG_ON    = set_of('127,160,164,166,186,194,203,205,230,236,266,267,268,269,237,271,272,277,278,279,280,319,320,375,412,645,754,755,804');
local MSG_OFF   = set_of('64,83,159,168,204,206,321,322,341,342,343,344,350,378,531,647,805,806');
local MSG_DEATH = set_of('6,20,97,113,406,605,646');
local MSG_SPELLDMG = set_of('2,252,264,265');
local DEBUFF_TIME = { [2] = 60, [19] = 90, [193] = 60, [11] = 60, [10] = 5, [4] = 120, [13] = 180, [5] = 180, [6] = 120,
                      [12] = 120, [3] = 90, [134] = 120, [135] = 120, [7] = 60, [28] = 60, [21] = 60 };
local enemies = {};                                                 -- server id -> { [status] = expiry time }
local DEBUFF_DB = {};                                               -- debuff_durations.lua: how long each spell / WS / JA's lasts
pcall(function()
    local fn = loadfile(addon.path .. '/debuff_durations.lua');
    if fn then DEBUFF_DB = fn() or {}; end
end);
-- how long a debuff lasts: by what caused it (action kind: 4 spell, 3 weapon skill, 6/14/15 ability, 11/13 pet), else by
-- the debuff itself
local function debuff_secs(kind, param, status)
    local e = nil;
    if kind == 4 then e = DEBUFF_DB.spells and DEBUFF_DB.spells[param];
    elseif kind == 3 then e = DEBUFF_DB.weaponSkills and DEBUFF_DB.weaponSkills[param];
    elseif kind == 6 or kind == 14 or kind == 15 then e = (DEBUFF_DB.ja and DEBUFF_DB.ja[param]) or (DEBUFF_DB.jaPhysical and DEBUFF_DB.jaPhysical[param]);
    elseif kind == 11 or kind == 13 then e = DEBUFF_DB.pet and DEBUFF_DB.pet[param]; end
    local d = (type(e) == 'table') and tonumber(e.duration) or nil;
    return d or DEBUFF_TIME[status] or 180;
end
-- the 2-hours a monster can use (as a job ability or a mob skill id): debuff_durations.lua's ja table gives their effect
C.MOB2HR = { [16] = true, [17] = true, [19] = true, [20] = true, [21] = true, [22] = true, [23] = true, [688] = true, [690] = true,
             [691] = true, [692] = true, [693] = true, [694] = true, [695] = true, [696] = true, [730] = true, [1933] = true };
function C.esrc(id, status, kind, param, actor)                      -- (what put a debuff on a monster: the spell / ability's own name - Gravity, not "weight";
    local me_ = 0;                                                   --  and whether it was YOU - TIMERS shows only yours)
    pcall(function() me_ = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0) or 0; end);
    C.EMINE = C.EMINE or {};
    C.EMINE[tostring(id) .. ':' .. tostring(status)] = (actor ~= nil and actor == me_) or nil;
    local nm = nil;
    pcall(function()
        local rm = AshitaCore:GetResourceManager();
        if kind == 4 then local r = rm:GetSpellById(param); nm = r and r.Name and r.Name[1];
        elseif kind == 6 or kind == 14 or kind == 15 then local r = rm:GetAbilityById((param or 0) + 512); nm = r and r.Name and r.Name[1];
        elseif kind == 3 then local r = rm:GetAbilityById(param or 0); nm = r and r.Name and r.Name[1]; end
    end);
    if nm and nm ~= '' then C.ESRC = C.ESRC or {}; C.ESRC[tostring(id) .. ':' .. tostring(status)] = nm; end
end
local function enemy_add(id, status, secs)
    if id == nil or id == 0 or status == nil or status <= 0 or status == 255 then return; end
    enemies[id] = enemies[id] or {};
    if status == 134 then enemies[id][135] = nil; elseif status == 135 then enemies[id][134] = nil; end   -- (Dia and Bio overwrite each other)
    enemies[id][status] = os.clock() + (secs or DEBUFF_TIME[status] or 180);
    C.EFULL = C.EFULL or {};
    C.EFULL[tostring(id) .. ':' .. tostring(status)] = secs or DEBUFF_TIME[status] or 180;   -- (TIMERS > Debuffs on your target: its bar)
end
C.SPIKES = { [1] = 34, [2] = 35, [3] = 173, [5] = 38, [6] = 403 };   -- (a spikes reaction's effect -> its status: Blaze, Ice, Dread, Shock Spikes, Reprisal)
C.MSG_PHYS = set_of('103,110,185,187,238,242,317,802');              -- (a physical hit: melee, ability or weapon skill)
C.MSG_JAONLY = set_of('110,317');                                    -- (only an ability says these)
function C.ja_hit(tid, kind, param, m)                               -- an ability that hit: its hidden effect (a Bash's stun), on the monster
    if not (kind == 3 or kind == 6 or kind == 14) or not C.MSG_PHYS[m] then return; end
    local id = param % 65536;
    local jid = (id >= 512 and id < 1024) and (id - 512) or id;
    if kind == 3 and jid == id and not C.MSG_JAONLY[m] then return; end   -- (a weapon skill's id, not an ability's)
    local e = DEBUFF_DB.jaPhysical and (DEBUFF_DB.jaPhysical[jid] or DEBUFF_DB.jaPhysical[id]);
    if type(e) ~= 'table' or not e.buffId then return; end
    local ids = e.buffIds or { e.buffId };
    for _, b in ipairs(ids) do
        enemy_add(tid, b, (e.buffDurations and e.buffDurations[b]) or e.duration);
    end
end
C.STEPMSG = { [519] = 386, [520] = 391, [521] = 396, [591] = 448 };   -- (a Dancer's step that landed: Lethargic / Sluggish / Weakened / Bewildered Daze)
function C.step_hit(tid, lv, m, param, actor)                        -- (its param is the daze's level: lv.1 .. lv.5 are five statuses in a row - the
    local base = C.STEPMSG[m];                                       --  old level comes off, the new one goes on, 60 s from this step)
    if not base or tid == nil or tid == 0 then return; end
    lv = math.max(1, math.min(5, math.floor(tonumber(lv) or 1)));
    if enemies[tid] then for k = 0, 4 do enemies[tid][base + k] = nil; end end
    enemy_add(tid, base + lv - 1, 60);
    pcall(C.esrc, tid, base + lv - 1, 14, param, actor);
end
local function enemy_off(id, status)
    if enemies[id] then enemies[id][status] = nil; end
    local pb = party_buffs[id];                                     -- (a party member's: off their card now, not at the next update)
    if pb then for k = #pb, 1, -1 do if pb[k] == status then table.remove(pb, k); end end end
end
-- Enemy list (XIUI's way): a monster joins the list when it acts on you or a party member, or when its claim passes to
-- one of you (packet 0x00E); it leaves when it dies, despawns or goes out of sight, and on zoning.
local ENGAGED = {};                                                 -- entity index -> true
-- Target of target (XIUI's way): who each one last hit with an attack, spell or skill (types 1, 4, 7, 11), for 30 s
local LASTHIT = {};                                                 -- server id -> { id = its target's server id, t = time }
local PIDS = { at = 0, ids = {} };
local function is_party_id(id)
    if id == nil or id == 0 then return false; end
    if os.clock() >= PIDS.at then
        PIDS.at = os.clock() + 1;
        PIDS.ids = {};
        pcall(function()
            local p = AshitaCore:GetMemoryManager():GetParty();
            local ent = AshitaCore:GetMemoryManager():GetEntity();
            for i = 0, 17 do
                if p:GetMemberIsActive(i) ~= 0 then
                    PIDS.ids[p:GetMemberServerId(i)] = true;
                    pcall(function()                                 -- (and their pet: automaton, avatar, wyvern...)
                        local ti = p:GetMemberTargetIndex(i);
                        local pi = (ti and ti > 0) and ent:GetPetTargetIndex(ti) or 0;
                        if pi and pi > 0 then local ps = ent:GetServerId(pi); if ps and ps ~= 0 then PIDS.ids[ps] = true; end end
                    end);
                end
            end
        end);
    end
    return PIDS.ids[id] == true;
end
local function index_of(id)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local guess = bit.band(id, 0xFFF);
    if ent:GetServerId(guess) == id then return guess; end
    for i = 0, 2303 do if ent:GetServerId(i) == id then return i; end end
    return nil;
end
local function engage(mob_id)
    pcall(function()
        local idx = index_of(mob_id);
        if idx and idx < 0x400 and not is_party_id(mob_id) and bit.band(AshitaCore:GetMemoryManager():GetEntity():GetSpawnFlags(idx), 0x10) ~= 0 then ENGAGED[idx] = true; end   -- (monsters only: never trusts, pets or players)
    end);
end
local function read_claim(e)
    local idx = struct.unpack('H', e.data, 0x08 + 1);
    local flags = struct.unpack('B', e.data, 0x0A + 1);
    if bit.band(flags, 0x02) == 0x02 then
        local claim = struct.unpack('L', e.data, 0x2C + 1);
        if idx < 0x400 and is_party_id(claim) then ENGAGED[idx] = true; end
    end
end

-- Your casting (XIUI's way): an action packet from you of type 8 (spell) or 9 (item) with param 0x6163 starts it
-- (the spell / item id is in the first action), 28787 there means interrupted; type 4 / 5 is the cast landing.
SUBPREVIEW = nil;                                                   -- set later: true while the BARS tab is open (previews)
local CAST = { on = false, name = '', t0 = 0, done = 0, broke = false, preview = false };
local function cast_event(actor, kind, param, first)
    local me = 0;
    pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0); end);
    if actor == 0 or actor ~= me then return; end
    local rm = AshitaCore:GetResourceManager();
    if (kind == 8 or kind == 9) and param == 0x6163 then
        local name = '';
        pcall(function()
            local r = (kind == 8) and rm:GetSpellById(first) or rm:GetItemById(first);
            name = (r and r.Name and r.Name[1]) or '';
        end);
        CAST.on, CAST.name, CAST.t0, CAST.broke = true, name, os.clock(), false;
    elseif (kind == 8 or kind == 9) and param == 28787 then
        if CAST.on then CAST.on, CAST.done, CAST.broke = false, os.clock(), true; end
    elseif kind == 4 or kind == 5 then
        if CAST.on then CAST.on, CAST.done, CAST.broke = false, os.clock(), false; end
    end
end
-- In the fight, read from the action packets (0x028), shown over your target's name:
--   casts[mob]: what a monster is casting or readying (spell: its cast time; TP move: ~3 s), gone when it lands or breaks
--   sc[mob]: the party's last weapon skill on it (the window to chain) and the skillchain it made (the Magic Burst window)
local FIGHT = { casts = {}, sc = {} };
FIGHT.SC = {                                                        -- skillchain message -> its name and the burst elements
    [288] = { 'Light', { 'Fire', 'Wind', 'Thunder', 'Light' } }, [289] = { 'Darkness', { 'Ice', 'Earth', 'Water', 'Dark' } },
    [290] = { 'Gravitation', { 'Earth', 'Dark' } }, [291] = { 'Fragmentation', { 'Wind', 'Thunder' } },
    [292] = { 'Distortion', { 'Ice', 'Water' } }, [293] = { 'Fusion', { 'Fire', 'Light' } }, [294] = { 'Compression', { 'Dark' } },
    [295] = { 'Liquefaction', { 'Fire' } }, [296] = { 'Induration', { 'Ice' } }, [297] = { 'Reverberation', { 'Water' } },
    [298] = { 'Transfixion', { 'Light' } }, [299] = { 'Scission', { 'Earth' } }, [300] = { 'Detonation', { 'Wind' } },
    [301] = { 'Impaction', { 'Thunder' } }, [767] = { 'Radiance', { 'Fire', 'Wind', 'Thunder', 'Light' } },
    [768] = { 'Umbra', { 'Ice', 'Earth', 'Water', 'Dark' } },
};
for k = 0, 13 do FIGHT.SC[385 + k] = FIGHT.SC[288 + k]; end         -- (the same chains, made with magic)
FIGHT.SC[769], FIGHT.SC[770] = FIGHT.SC[767], FIGHT.SC[768];
FIGHT.CHAIN_WAIT, FIGHT.CHAIN_END, FIGHT.BURST = 3.0, 8.0, 8.0;      -- (seconds: a chain can close from 3 to 8 s; burst ~8 s)
-- (XIUI's logic, handlers/enemycasts.lua: type 7 = a TP move starts (message 0 = it broke), type 8 = a spell starts (the
-- same spell again = it broke), type 4 / 11 = it landed unless the message is 16 / 84 / 106 (interrupted, paralyzed,
-- intimidated); 0x029 with those messages breaks it too)
FIGHT.BREAK = { [16] = true, [84] = true, [106] = true };
function FIGHT.readies_name(line)                                    -- (a TP move still unnamed, started just now: named from its chat line)
    local nm = line:gsub('[\1\2]', ''):match(' readies (.-)%.?$');
    if not nm or nm == '' or not nm:find('%w') then return; end
    local best, bt = nil, -1;
    for _, c in pairs(FIGHT.casts) do
        if c.pending and os.clock() - c.t0 < 2 and c.t0 > bt then best, bt = c, c.t0; end
    end
    if best then best.name, best.pending = nm, nil; end
end
function FIGHT.broke(actor)
    local c = FIGHT.casts[actor];
    if c and not c.broke then c.broke = os.clock(); c.at = math.min(1, (os.clock() - c.t0) / c.dur); end
end
function FIGHT.on_action(actor, kind, param, p, m, tid)
    local now = os.clock();
    local rm = AshitaCore:GetResourceManager();
    if not is_party_id(actor) then
        if kind == 7 then                                            -- a TP move (or an ability) starts
            if m == 0 or param == 28787 then FIGHT.broke(actor); return; end
            local name = nil;
            pcall(function()
                if p < 256 then
                    local r = rm:GetAbilityById(p);
                    name = r and r.Name and r.Name[1] or nil;
                else
                    local n = rm:GetString('monsters.abilities', p - 256);
                    if type(n) == 'string' and n ~= '' then name = n:gsub('%z.*$', ''); end
                end
            end);
            if name and not name:find('%w') then name = nil; end    -- (a blank entry - "." - in the list: the chat line will name it)
            if name and name ~= '' then FIGHT.casts[actor] = { name = name, t0 = now, dur = 3, kind = 'tp', tid = tid };
            else FIGHT.casts[actor] = { name = '...', t0 = now, dur = 3, kind = 'tp', tid = tid, pending = true }; end
        elseif kind == 8 then                                        -- a spell starts (the same one again: it broke)
            local c = FIGHT.casts[actor];
            if param == 28787 or (c and c.spell == p and not c.broke) then FIGHT.broke(actor); return; end
            local name, dur = nil, 3;
            pcall(function()
                local r = rm:GetSpellById(p);
                if r and r.Name then name = r.Name[1]; dur = math.max(0.5, (tonumber(r.CastTime) or 12) / 4); end
            end);
            if name and name ~= '' then FIGHT.casts[actor] = { name = name, t0 = now, dur = dur, kind = 'spell', spell = p, tid = tid }; end
        elseif kind == 4 or kind == 11 then                          -- it landed, or broke (paralyzed, intimidated...)
            if FIGHT.BREAK[m] then FIGHT.broke(actor); else FIGHT.casts[actor] = nil; end
        end
    end
end
-- Skillchains, the way the Chains addon works it out (Sippius, from Ivaar's skillchains; skillchains.lua is its
-- skills.lua, BSD licence): each weapon skill / spell / pet move has properties; the first one on a monster opens them
-- (wait = its delay, the window lasts 7 + delay s); a skill whose property meets one of them makes a skillchain (the
-- added effect carries which: 1..16), opening that one (window 8 - step + delay s) and the Magic Burst.
FIGHT.SKILLS = {};
pcall(function() local fn = loadfile(addon.path .. '/skillchains.lua'); if fn then FIGHT.SKILLS = fn() or {}; end end);
FIGHT.PROP = { 'Light', 'Darkness', 'Gravitation', 'Fragmentation', 'Distortion', 'Fusion', 'Compression', 'Liquefaction',
               'Induration', 'Reverberation', 'Transfixion', 'Scission', 'Detonation', 'Impaction', 'Radiance', 'Umbra' };
FIGHT.MSG = { [2] = true, [110] = true, [185] = true, [187] = true, [317] = true, [802] = true };
FIGHT.PETMSG = { [110] = true, [317] = true };
FIGHT.SCMSG = {};                                                    -- the added-effect messages of a skillchain (damage, healing...)
for _, id in ipairs({ 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302, 385, 386, 387, 388, 389, 390, 391,
                      392, 393, 394, 395, 396, 397, 398, 399, 732, 767, 768, 769, 770 }) do FIGHT.SCMSG[id] = true; end
FIGHT.CHAIN = {                                                     -- opened property -> { level, burst, [closing property] = result }
    Radiance = { 4, { 'Fire', 'Wind', 'Thunder', 'Light' } }, Umbra = { 4, { 'Earth', 'Ice', 'Water', 'Dark' } },
    Light = { 3, { 'Fire', 'Wind', 'Thunder', 'Light' }, Light = { 4, 'Light' } },
    Darkness = { 3, { 'Earth', 'Ice', 'Water', 'Dark' }, Darkness = { 4, 'Darkness' } },
    Gravitation = { 2, { 'Earth', 'Dark' }, Distortion = { 3, 'Darkness' }, Fragmentation = { 2, 'Fragmentation' } },
    Fragmentation = { 2, { 'Wind', 'Thunder' }, Fusion = { 3, 'Light' }, Distortion = { 2, 'Distortion' } },
    Distortion = { 2, { 'Ice', 'Water' }, Gravitation = { 3, 'Darkness' }, Fusion = { 2, 'Fusion' } },
    Fusion = { 2, { 'Fire', 'Light' }, Fragmentation = { 3, 'Light' }, Gravitation = { 2, 'Gravitation' } },
    Compression = { 1, { 'Dark' }, Transfixion = { 1, 'Transfixion' }, Detonation = { 1, 'Detonation' } },
    Liquefaction = { 1, { 'Fire' }, Impaction = { 2, 'Fusion' }, Scission = { 1, 'Scission' } },
    Induration = { 1, { 'Ice' }, Reverberation = { 2, 'Fragmentation' }, Compression = { 1, 'Compression' }, Impaction = { 1, 'Impaction' } },
    Reverberation = { 1, { 'Water' }, Induration = { 1, 'Induration' }, Impaction = { 1, 'Impaction' } },
    Transfixion = { 1, { 'Light' }, Scission = { 2, 'Distortion' }, Reverberation = { 1, 'Reverberation' }, Compression = { 1, 'Compression' } },
    Scission = { 1, { 'Earth' }, Liquefaction = { 1, 'Liquefaction' }, Reverberation = { 1, 'Reverberation' }, Detonation = { 1, 'Detonation' } },
    Detonation = { 1, { 'Wind' }, Compression = { 2, 'Gravitation' }, Scission = { 1, 'Scission' } },
    Impaction = { 1, { 'Thunder' }, Liquefaction = { 1, 'Liquefaction' }, Detonation = { 1, 'Detonation' } },
};
FIGHT.PCOL = { Light = { 1, 1, 0.92 }, Darkness = { 0.62, 0.38, 0.85 }, Gravitation = { 0.72, 0.50, 0.38 },
               Fragmentation = { 0.78, 0.60, 1.0 }, Distortion = { 0.45, 0.72, 1.0 }, Fusion = { 1.0, 0.58, 0.32 },
               Compression = { 0.62, 0.45, 0.82 }, Liquefaction = { 1.0, 0.40, 0.28 }, Induration = { 0.55, 0.90, 1.0 },
               Reverberation = { 0.40, 0.62, 1.0 }, Transfixion = { 1, 1, 0.92 }, Scission = { 0.90, 0.72, 0.35 },
               Detonation = { 0.45, 0.95, 0.55 }, Impaction = { 0.80, 0.52, 1.0 }, Radiance = { 1, 1, 1 }, Umbra = { 0.55, 0.30, 0.75 } };
local read_action, read_message, target_index, party_cursor, draw_target, tot_index, draw_subtarget, draw_enemies = part('omnitarget.lua',
    imgui, cfg, EDIT, C, u32, U4, DL, sized, tex, image, text, member,
    member_buffs, BUFFS, SPELL_DEBUFF, MSG_ON, MSG_OFF, MSG_DEATH, MSG_SPELLDMG, enemies, DEBUFF_DB, debuff_secs, enemy_add, enemy_off,
    ENGAGED, LASTHIT, is_party_id, index_of, engage, cast_event, FIGHT);
local ALLY, draw_party = part('omniparty.lua',
    imgui, cfg, WATCH, EDIT, save, C, u32, U4, DL, fonts, push_font, sized,
    unsized, tex, image, accent_button, text, glow_bar, JOBS, lagged, member, member_buffs, BUFFS, party_cursor);
local logs, cw, OUTLINE, CHAT_COLS, cat_of, chat_col, is_combat, clean, CHANNELS, TAB_OF, unread, chat_seen_new,
    CHATLOG = part('omnichatlog.lua',
    imgui, ffi, d3d, cfg, save, C, u32, U4, DL);
part('omniheads.lua',
    imgui, ffi, JP, cfg, EDIT, save, msg, C, U4, DL, sized, unsized,
    tex, image, NEON, NEON2, text, glow_bar, lagged, BUFFS, draw_buffs, enemies, ENGAGED, is_party_id,
    index_of, FIGHT, target_index, tot_index, OUTLINE, cat_of, chat_col, is_combat);
local chat_add, legacy, pin_game_chat, draw_chat = part('omnichat.lua',
    imgui, JP, cfg, WATCH, save, msg, C, u32, U4, DL, sized, unsized,
    tex, image, text, JOBS, ENGAGED, FIGHT, ALLY, logs, cw, OUTLINE, cat_of, chat_col,
    is_combat, clean, CHANNELS, TAB_OF, unread, chat_seen_new, CHATLOG);
local commas, outlined, first_place, GOLD, draw_exp, draw_gil, draw_bag, item_icon, DOLL, draw_doll, draw_strip, draw_cast = part('omnigear.lua',
    imgui, ffi, d3d, JP, cfg, WATCH, save, C, u32, U4, DL, sized,
    unsized, tex, image, plain_window, end_plain, text, glow_bar, JOBS, CAST, FIGHT, ALLY, cw,
    OUTLINE);

----------------------------------------------------------------------------------------------------
-- The old floating logo with its fan of buttons (no longer drawn: the violet logo at the top of the screen opens YunaUI)
----------------------------------------------------------------------------------------------------
local ui = { open = false, fan = false, fan_t = 0, min = false };
C.UI = ui;                                                           -- (for the code above it: CONTROLS' navigation)
local TIMERS, PET = part('omnitimers.lua',
    imgui, JP, cfg, C, U4, DL, sized, unsized, tex, image, plain_window, end_plain,
    text, frac, glow_bar, bar_fx_for, bar_overlay, lagged, buff_name, enemies, target_index, outlined, first_place);
local LAYOUT, PANEL = part('omnipages.lua',
    imgui, ffi, d3d, JP, cfg, WATCH, EDIT, own_file, save, msg, C, U4,
    DL, fonts, load_fonts, push_font, sized, unsized, tex, image, push_theme, NEON, NEON2, spaced,
    spaced_w, switch, row_switch, row_slider, section, accent_button, row_pick, plain_window, end_plain, JOBS, PREVIEW, member,
    buff_icon, buff_name, BUFFS, FIGHT, target_index, ALLY, cw, CHAT_COLS, clean, CHANNELS, CHATLOG, legacy,
    item_icon, ui, TIMERS);
part('omnishare.lua', LAYOUT, cfg, defaults, C, WATCH, save, imgui);
local last = os.clock();
part('omnimap.lua',
    imgui, ffi, d3d, JP, cfg, WATCH, save, msg, C, u32, U4, DL,
    sized, unsized, tex, NEON, NEON2, plain_window, end_plain, text, JOBS, target_index, ALLY, commas,
    outlined, first_place, GOLD, PANEL);
----------------------------------------------------------------------------------------------------
-- The first-time guide (also /yui guide): one card at a time, the screen dimmed except the piece it talks about.
-- Edit Mode stays on underneath, so every piece shows (a pretend target, fight, party, pet...). The last card hands
-- over to Edit Mode to place everything.
----------------------------------------------------------------------------------------------------
EDIT.G = { on = false, i = 1, h = 240 };
function EDIT.G.win(kx)                                              -- a YunaUI window: where it is and how big
    local ky = kx:gsub('_x$', '_y');
    local x, y = tonumber(cfg[kx]), tonumber(cfg[ky]);
    local sz = WATCH.size and WATCH.size[kx];
    if not (x and y and sz and sz[1] and sz[1] > 4 and sz[2] > 4) then return nil; end
    return { x, y, sz[1], sz[2] };
end
function EDIT.G.anc(p)                                               -- a piece of the target bar (its name, fan, burst, cast)
    local d = FIGHT.drawn and FIGHT.drawn[p];
    if d and os.clock() - d[5] < 0.5 then return { d[1], d[2], d[3], d[4] }; end   -- (just drawn: exactly its size)
    if p ~= 'tn' then return nil; end                                -- (not showing: no box)
    local a = FIGHT.anc and FIGHT.anc[p];
    if not a or a[3] < 2 then return nil; end
    local dx, dy = FIGHT.off(p);
    return { a[1] + dx, a[2] + dy, a[3], a[4] };
end
function EDIT.G.eq()                                                 -- your HP / MP / TP bars (equip.lua)
    local ok, r = pcall(function() return YUI_EQ_RECT and YUI_EQ_RECT() or nil; end);
    return ok and r or nil;
end
function EDIT.G.recent(r) if type(r) == 'table' and r[5] and os.clock() - r[5] < 0.5 then return { r[1], r[2], r[3], r[4] }; end return nil; end
function EDIT.G.chat(n) return EDIT.G.recent(C.CHATR and C.CHATR[n]); end
function EDIT.G.heads()                                              -- (your bars over your head)
    local H = C.HB;
    if H and H.rect and os.clock() - (H.seen_t or -99) < 0.5 then return H.rect; end
    return nil;
end
function EDIT.G.dps()                                                -- the Damage Meter
    local ok, r = pcall(function()
        local ds = YUI_DPS and YUI_DPS.get and YUI_DPS.get();
        if not ds or ds.visible == false or ds.minimized then return nil; end
        local dr = YUI_DPS.rect and YUI_DPS.rect();                  -- (as drawn: in Hex link its height follows its rows)
        if dr then return dr; end
        local k = math.max(0.5, math.min(2.5, (tonumber(ds.size) or 100) / 100));
        return { tonumber(ds.x) or 0, tonumber(ds.y) or 0, 404 * k, (tonumber(ds.h) or 300) * k };
    end);
    return ok and r or nil;
end
function EDIT.G.start()
    local G = EDIT.G;
    G.on, G.i, G.edit0 = true, 1, EDIT.on;
    do local t = LAYOUT.capture();
        t.o.strip_x, t.o.strip_y = tonumber(cfg.strip_x), tonumber(cfg.strip_y);   -- (the gear strip too)
        t.o.mbp_x, t.o.mbp_y = tonumber(cfg.mbp_x), tonumber(cfg.mbp_y);   -- (and the action bar)
        t.o.got_x, t.o.got_y = tonumber(cfg.got_x), tonumber(cfg.got_y);   -- (the item popup)
        cfg.g_backup = t;
        pcall(save); end
    C.GST, G.slide = {}, nil;
    if G.show0 == nil then G.show0 = FIGHT.show; end
    EDIT.on, ui.open, FIGHT.show = true, false, true;                -- (Edit Mode underneath: every piece shows; a pretend fight on your target)
    pcall(function()                                                 -- (the Damage Meter on, with a pretend fight, while the guide shows)
        local ds = YUI_DPS.get();
        if G.dps0 == nil then G.dps0 = { ds.visible ~= false, ds.minimized == true }; cfg.g_dps0 = G.dps0; end   -- (kept: a reload mid-guide puts it back)
        YUI_DPS.set_visible(true); YUI_DPS.set_minimized(false); YUI_DPS.demo(true);
    end);
end
function EDIT.G.unstage()                                            -- (every piece back where you had it)
    YUI_PRES, C.GST, FIGHT.psy, EDIT.G.slide, YUI_FAKE_TP = nil, nil, nil, nil, nil;
    local t = false;
    if type(false) ~= 'table' then return; end
    cfg.g_backup = nil;
    local o, eq = {}, {};
    for k, v in pairs(t.o or {}) do o[k] = v; end
    for k, v in pairs(t.eq or {}) do eq[k] = v; end
    pcall(LAYOUT.apply, o, eq, (type(t.dps) == 'table' and t.dps[1]) and t.dps or nil);
end
function EDIT.G.stop(place)
    local G = EDIT.G;
    G.on = false;
    pcall(G.unstage);
    G.finale = place and true or nil;                                -- (finished it: the send-off comes when Edit Mode is DONE)
    if G.show0 ~= nil then FIGHT.show, G.show0 = G.show0, nil; end
    pcall(function()                                                 -- (the Damage Meter back as it was)
        YUI_DPS.demo(false);
        if G.dps0 then YUI_DPS.set_visible(G.dps0[1]); YUI_DPS.set_minimized(G.dps0[2]); G.dps0 = nil; end
        cfg.g_dps0 = nil;
    end);
    if not place and not G.edit0 then EDIT.on, EDIT.drag, EDIT.guides = false, nil, {}; end
    pcall(save);
end
-- The send-off: after the guide, when you press DONE in Edit Mode, a big line fills the screen for a few seconds
EDIT.G.TITLE, EDIT.G.SUB = "OMNI UI", "Built for me. Shared with you.";
function EDIT.G.lines(s, maxw)                                       -- a paragraph cut into lines that fit
    local out, cur = {}, '';
    for word in s:gmatch('%S+') do
        local try = (cur == '') and word or (cur .. ' ' .. word);
        if cur ~= '' and imgui.CalcTextSize(try) > maxw then out[#out + 1] = cur; cur = word; else cur = try; end
    end
    if cur ~= '' then out[#out + 1] = cur; end
    return out;
end
-- The guide is a presentation: the screen dims, and each slide borrows the piece it's about - drawn live, with a
-- pretend target, fight and party - into a picture in the middle of a card, the words under it. Nothing else shows;
-- your own layout is kept (cfg.g_backup) and put back when the guide ends, even after a reload.
-- What each slide shows (by its title): the pieces, each { rect, where it's anchored, move it, what draws it }
function EDIT.G.show(title)
    ;
    if title == 'Target bar' or title == 'Enemy cast' then return { 'tgt' }; end
    if title == 'Skillchains and Magic Burst' then return ((C.mob_plates_on and C.mob_plates_on())) and { 'bn' } or { 'tgt3' }; end   -- (Enemy plates: the Banner too)
    if title == 'Target of target and enemies' then return { 'tgt2', 'enemy' }; end
    if title == 'Party' then return { 'party' }; end
    if title == 'Alliance' then return { 'ally1', 'ally2' }; end
    if title == 'Your HP, MP and TP' then return C.head_bars_on() and { 'heads' } or { 'eq' }; end
    if title == 'Cast bar, EXP, gil and bag' then return (YMAP.dock_on and YMAP.dock_on()) and { 'cast', 'map' } or { 'cast', 'exp', 'gil', 'bag' }; end
    if title == 'Pet' then return { 'pet' }; end
    if title == 'Timers' then return { 'timers' }; end
    if title == 'Action bars' then return { 'mbar' }; end
    if title == 'Treasure pool' then return { 'loot', 'got' }; end
    if title == 'Mode switch' then return { 'modesw' }; end
    if title == 'Gear' then return { 'strip' }; end
    if title == 'Damage Meter' then return { 'dps' }; end
    if title == 'Chat' then return { 'chat' }; end
    return {};
end
function EDIT.G.item(id)
    local G = EDIT.G;
    local function win(kx, gate)
        local ky = kx:gsub('_x$', '_y');
        return { gate = { gate }, rect = function() return G.win(kx); end,
            get = function() return tonumber(cfg[kx]) or 0, tonumber(cfg[ky]) or 0; end,
            set = function(x, y) cfg[kx], cfg[ky] = math.floor(x), math.floor(y); WATCH.move = math.max(WATCH.move, 2); end };
    end
    local function union(list)
        local r = nil;
        for _, q in pairs(list) do
            if type(q) == 'table' then
                if r == nil then r = { q[1], q[2], q[1] + q[3], q[2] + q[4] };
                else r = { math.min(r[1], q[1]), math.min(r[2], q[2]), math.max(r[3], q[1] + q[3]), math.max(r[4], q[2] + q[4]) }; end
            end
        end
        return r and { r[1], r[2], r[3] - r[1], r[4] - r[2] } or nil;
    end
    if id == 'tgt' or id == 'tgt2' or id == 'tgt3' then             -- (tgt2: with its target of target; tgt3: with its fan and Magic Burst)
        local tot, sc3 = id == 'tgt2', id == 'tgt3';
        local gate = tot and { 'tgt', 'sub' } or { 'tgt' };
        local it = win('target_x', 'tgt');
        it.gate = gate;
        it.rect = function() return union({ G.win('target_x'), sc3 and G.anc('fo') or nil, sc3 and G.anc('mb') or nil, tot and G.win('sub_x') or nil }); end;   -- (only what this slide shows)
        return it;
    end
    if id == 'plates' then                                           -- (the guide's Enemy plates / Bars over your party: the real plates over the heads - nothing to move)
        return { gate = { 'plates' }, rect = function()             -- (where the plates are on screen this moment: lit, the slide's card kept off them)
                local R = C.MBR or {};
                if #R == 0 then return nil; end
                local x1, y1, x2, y2 = 1e9, 1e9, -1e9, -1e9;
                for _, q in ipairs(R) do x1, y1, x2, y2 = math.min(x1, q[1]), math.min(y1, q[2]), math.max(x2, q[3]), math.max(y2, q[4]); end
                return { x1 - 6, y1 - 6, x2 - x1 + 12, y2 - y1 + 12 };
            end, get = function() return 0, 0; end, set = function() end, fixed_x = true };
    end
    if id == 'bn' then
        return { gate = {}, rect = function() return G.anc('bn'); end,
            get = function() return 0, FIGHT.psy or 0; end, set = function(_, y) FIGHT.psy = math.floor(y); end, fixed_x = true };
    end
    if id == 'heads' then
        return { gate = { 'heads' }, rect = function() return G.heads(); end,
            get = function() ; return (C.HB and C.HB.x) or 0, (C.HB and C.HB.y) or 0; end,
            set = function(x, y) C.GST = {}; C.GST.hb = { math.floor(x), math.floor(y) }; end };
    end
    if id == 'eq' then
        return { gate = { 'eq' }, rect = function() return G.eq(); end,
            get = function() local e = YUI_EQ_GET and YUI_EQ_GET() or {}; return tonumber(e.hpbar_x) or 0, tonumber(e.hpbar_y) or 0; end,
            set = function(x, y)
                local e = YUI_EQ_GET and YUI_EQ_GET();
                if not e or not YUI_EQ_APPLY then return; end
                local dx, dy = x - (tonumber(e.hpbar_x) or 0), y - (tonumber(e.hpbar_y) or 0);   -- (all three bars moved together)
                local t = {};
                for _, b in ipairs({ 'hpbar', 'mpbar', 'tpbar' }) do
                    t[b .. '_x'], t[b .. '_y'] = math.floor((tonumber(e[b .. '_x']) or 0) + dx), math.floor((tonumber(e[b .. '_y']) or 0) + dy);
                end
                YUI_EQ_APPLY(t);
            end };
    end
    if id == 'dps' then
        return { gate = { 'dps' }, rect = function() return G.dps(); end,
            get = function() local d = YUI_DPS and YUI_DPS.get and YUI_DPS.get(); return tonumber(d and d.x) or 0, tonumber(d and d.y) or 0; end,
            set = function(x, y) if YUI_DPS and YUI_DPS.place then YUI_DPS.place(x, y); end end };
    end
    if id == 'chat' then
        local it = win('chat_x', 'chat');
        it.rect = function()                                         -- (the combat log anchored beside / on it: both in the picture)
            if cfg.chat_split and cfg.chat_link then return union({ G.chat(1), G.chat(2) }); end
            return G.chat(1);
        end;
        return it;
    end
    local W_ = { party = { 'party_x', 'party' }, ally1 = { 'alliance_x', 'party' }, ally2 = { 'ally2_x', 'party' }, enemy = { 'enemy_x', 'enemy' },
                 cast = { 'cast_x', 'cast' }, exp = { 'exp_x', 'exp' }, gil = { 'gil_x', 'gil' }, bag = { 'bag_x', 'bag' }, pet = { 'pet_x', 'pet' },
                 timers = { 'timer_x', 'timers' }, strip = { 'strip_x', 'strip' }, map = { 'map_x', 'map' }, mbar = { 'mbp_x', 'mbar' },
                 loot = { 'loot_x', 'loot' }, got = { 'got_x', 'got' }, modesw = { 'modesw_x', 'modesw' } };
    local w = W_[id];
    return w and win(w[1], w[2]) or nil;
end
-- Under the slide's pieces (drawn first each frame): the screen dimmed and the card, from the last frame's place
function EDIT.G.dim()
    local G = EDIT.G;
    if not G.on then return; end
    local bg = nil;
    pcall(function() bg = imgui.GetBackgroundDrawList(); end);
    if bg == nil then return; end
    local W, H = C.screen();
    DL.RF(bg, 0, 0, W, H, U4(0.01, 0.01, 0.02, 0.80));
    local g = G.geo;
    if not g then return; end
    ;
    local edge = NEON2;
    local rr = 14 * g.k;
    DL.RF(bg, g.x, g.y, g.x + g.w, g.y + g.h, U4(0.029, 0.068, 0.129, 0.97), rr);
    if g.ph > 0 then                                                 -- (the picture: a little darker, its own fine edge)
        local pr = 10 * g.k;
        DL.RF(bg, g.px, g.py, g.px + g.pw, g.py + g.ph, U4(0.022, 0.051, 0.098, 0.9), pr);
        DL.R(bg, g.px, g.py, g.px + g.pw, g.py + g.ph, U4(edge[1], edge[2], edge[3], 0.22), pr, C.rall, 1);
    end
    DL.R(bg, g.x, g.y, g.x + g.w, g.y + g.h, U4(edge[1], edge[2], edge[3], 0.75), rr, C.rall, 1.4);
end
----------------------------------------------------------------------------------------------------
-- The mode chooser (once after this update, on the first launch, or /yui mode): a card at the bottom of the screen with
-- a NORMAL | HEX LINK switch. A pretend target, fight, cast and target of target show live, so flipping the switch shows
-- each mode on your own screen; NEXT walks through the pieces. The last card asks: Hex link or Normal?
----------------------------------------------------------------------------------------------------
C.MD = { on = false, i = 1, h = 260 };
function C.MD.start(then_guide)
    local M = C.MD;
    if M.on then return; end
    M.on, M.i, M.then_guide = true, 1, then_guide;
    M.fx0, M.hb0, M.show0 = cfg.target_fx, cfg.head_bars, FIGHT.show;
    M.link = false;
    M.base = {};                                                     -- (your sizes now: the mode you're in keeps them)
    for _, k in ipairs(C.MODEKEYS) do M.base[k] = cfg[k]; end
    C.modesave(M.link);
    FIGHT.show = true;                                               -- (a pretend fight, cast and target of target on your target - or a pretend one)
    do local t = LAYOUT.capture();
        for _, p_ in ipairs({ 'tn', 'mb', 'fo', 'co', 'mi' }) do t.o[p_ .. '_dx'], t.o[p_ .. '_dy'] = tonumber(cfg[p_ .. '_dx']), tonumber(cfg[p_ .. '_dy']); end
        t.fan_place, t.ecast_place = cfg.fan_place, cfg.ecast_place;
        t.fx0, t.hb0, t.base = cfg.target_fx, cfg.head_bars, M.base;   -- (your mode and sizes too: a reload mid-demo puts them back)
        cfg.md_backup = t; end
    cfg.fan_place, cfg.ecast_place = 'bar', 'bar';                   -- (the fan and the cast by the bar, where they belong)
    M.lay = true;                                                    -- (the Classic layout, on the next frame)
    M.apply();
end
function C.MD.restore()                                              -- (your own layout back, as it was before the demo)
    local t = false;
    if type(false) ~= 'table' then return; end
    cfg.md_backup = nil;
    if type(t.base) == 'table' then for k, v in pairs(t.base) do cfg[k] = v; end end
    if t.fx0 ~= nil then cfg.target_fx = t.fx0; end
    if t.hb0 ~= nil then cfg.head_bars = t.hb0; end
    if t.fan_place ~= nil then cfg.fan_place = t.fan_place; end
    if t.ecast_place ~= nil then cfg.ecast_place = t.ecast_place; end
    local o = {};
    for k, v in pairs(t.o or {}) do o[k] = v; end
    local eq = {};
    for k, v in pairs(t.eq or {}) do eq[k] = v; end
    pcall(LAYOUT.apply, o, eq, (type(t.dps) == 'table' and t.dps[1]) and t.dps or nil);
end
function C.MD.apply()                                                -- (the switch: show that mode live, not saved yet)
    local M = C.MD;
    for k, v in pairs(M.base or {}) do cfg[k] = v; end              -- (your sizes as they were, then that mode's own if it has some kept)
    local had = C.modeload(M.link);
    if M.link then                                                   -- (each mode as it's meant to look: Hex link with your bars over your
        cfg.target_fx = 'link';                                      --  head, Normal with them in their place - unless that mode keeps its own)
        if not had then cfg.head_bars = 'head'; end
    else
        cfg.target_fx = (M.fx0 and M.fx0 ~= 'link') and M.fx0 or (cfg.std_fx or 'blade');
        if cfg.target_fx == 'off' then cfg.target_fx = 'blade'; end
        if not had then cfg.head_bars = 'fixed'; end
    end
    FIGHT.fx.t0 = os.clock();                                        -- (its entrance plays again)
end
function C.MD.pick(link)
    local M = C.MD;
    for k, v in pairs(M.base or {}) do cfg[k] = v; end              -- (back as it was, then the choice - with that mode's own sizes)
    cfg.target_fx = M.fx0;
    C.MD.restore();
    local had = type(cfg[link and 'ms_hex' or 'ms_norm']) == 'table' and (M.fx0 == 'link') ~= link;
    C.setmode(link);
    if not had then
        if link and (cfg.head_bars or 'fixed') == 'fixed' then cfg.head_bars = 'head'; end   -- (Hex link: your bars over your head)
        if not link and M.fx0 == 'link' and cfg.head_bars == 'head' then cfg.head_bars = 'fixed'; end
    end
    FIGHT.show = M.show0 or false;
    M.on = false;
    cfg.mode_v1 = true;
    pcall(save);
    if M.then_guide then pcall(EDIT.G.start); end                    -- (the first launch: the guide comes next)
end
function YUI_OUT()                                                   -- (logged out - the title and character screens: the party's data stays,
    local out = false;                                               --  but you're not in the world; dps.lua and equip.lua ask too)
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local me_ = mm:GetParty():GetMemberTargetIndex(0) or 0;
        out = me_ == 0 or (mm:GetEntity():GetRenderFlags0(me_) or 0) == 0;
    end);
    return out;
end
function C.input_tick()                                              -- (the game's typing bar: not drawn while YunaUI's chat shows what you type; back if it can't)
    if not C.GM then return; end
    local now, open = os.clock(), false;
    pcall(function() local o_ = AshitaCore:GetChatManager():IsInputOpen(); open = o_ == 0x11 or o_ == 1; end);
    if not open then C.TYPE_O = nil; elseif not C.TYPE_O then C.TYPE_O = now; end
    local want = cfg.chat and cfg.chat_typing ~= false and now - (C.CH1_T or -9) < 0.25;
    if want and open and now - C.TYPE_O > 0.3 and now - (C.TYPE_T or -9) > 0.3 then want = false; end   -- (typing, and YunaUI isn't showing it)
    C.GM.input(want, open);
end
ashita.events.register('d3d_present', 'yui_present', function()
    pcall(C.input_tick);
    if C.GM then pcall(C.GM.guard, os.clock()); end                  -- (YunaUI not drawing - zoning, F11: the game's own menus back)
    if OMNI_THEME.set(cfg.omni_theme) then C.TAR_last = nil; end       -- (Omni, Dark or Pearl)
    pcall(C.apply_hp);
    local logged = false;                                            -- (logged in: a character really there - logging out or /shutdown
    pcall(function()                                                 --  switches to the settings with no character, which look brand new)
        local pt = AshitaCore:GetMemoryManager():GetParty();
        logged = pt:GetMemberIsActive(0) ~= 0 and (pt:GetMemberName(0) or '') ~= '' and (pt:GetMemberServerId(0) or 0) ~= 0;
    end);
    if C.WS then                                                     -- (GENERAL > GAME MENUS > The game's other windows)
        local okw_, erw_ = pcall(C.WS.tick, logged, os.clock());
        if not okw_ then YUI_ERRLOG('windowskin', erw_); C.WS.why = tostring(erw_); pcall(C.WS.off); C.WS.tick = function() end; end
    end
    if C.GM and logged and not C.GM.told then C.GM.told = true; msg('Game menus: build ' .. tostring(C.GM.BUILD) .. ', loaded from ' .. tostring(addon.path)); end   -- (which files are really running)
    if cfg.welcomed == nil and logged then                           -- (the very first launch: Edit Mode opens once, to place everything;
        cfg.welcomed = true;                                         --  a player who already had YunaUI doesn't get it)
        if not cfg.spine_v2 then EDIT.welcome = true; cfg.mode_v1, cfg.mode_v2, cfg.mode_v3 = true, true, true;  end   -- (the mode chooser, then the guide, then Edit Mode)
        pcall(save);
    end
    if not cfg.pieces_v1 then                                        -- (once: old Edit Mode offsets of the target's name, Magic Burst, fan and
        for _, pc in ipairs(FIGHT.PIECES) do cfg[pc[1] .. '_dx'], cfg[pc[1] .. '_dy'] = 0, 0; end   --  cast cleared - they follow the bar)
        cfg.pieces_v1 = true; pcall(save);
    end
    if not cfg.slots_v1 then cfg.strip_cols, cfg.strip_icon, cfg.strip_fit, cfg.slots_v1 = 4, 32, false, true; pcall(save); end   -- (once: the gear as floating slots, 4 x 4)
    if not cfg.cards_v2 then cfg.card_style, cfg.tag_look, cfg.card_h, cfg.cards_v2 = 'clean', 'role', 1.0, true; pcall(save); end   -- (the look is fixed now: Clean)
    if not cfg.party_bl_v1 then                                      -- (once: the party box lost its buff room; keep the list where it was)
        if (cfg.party_look or 'spine') == 'spine' and (tonumber(cfg.party_cols) or 1) == 1 then
            local psc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.party_scale) or 1);
            cfg.party_x = (tonumber(cfg.party_x) or 0) + ((math.floor(20 * psc * (tonumber(cfg.buff_scale) or 1)) + 2) * 16 + 8);
        end
        cfg.party_bl_v1 = true; WATCH.move = 3; pcall(save);
    end
    if not cfg.bracket_v1 then cfg.bracket_v1 = true; end
    if not cfg.plate_v1 then cfg.plate_v1 = true; end
    if not cfg.style_v3 then cfg.style_v3 = true; end
    if not cfg.tags_v2 then cfg.tag_look, cfg.tags_v2 = 'role', true; pcall(save); end   -- (once: back to the coloured job tags)
    if not cfg.chatread_v1 then cfg.chat_outline, cfg.chat_ground, cfg.chat_ground_a, cfg.chatread_v1 = 'outline', true, 0.5, true; pcall(save); end   -- (once: the new readable chat)
    if not cfg.tbuff_v1 then cfg.target_buff_scale, cfg.tbuff_v1 = tonumber(cfg.buff_scale) or 1, true; pcall(save); end   -- (once: the target's buffs start at the party's size)
    if not cfg.style_v4 then cfg.card_style, cfg.style_v4 = 'clean', true; pcall(save); end   -- (once: Clean - no cards)
    if not cfg.clean_v1 then                                         -- (once: the options taken out of the panel take their default)
        cfg.target_look, cfg.fan_place, cfg.ecast_place, cfg.fan_layout = 'dd2', 'bar', 'bar', 'fan';
        cfg.fan_shape, cfg.fan_tint, cfg.party_cols = 'tab', 'dark', 1;
        cfg.clean_v1 = true; WATCH.move = 3; pcall(save);
    end
    if not cfg.slim_v2 then cfg.spine_line, cfg.spine_trace, cfg.slim_v2 = true, true, true; pcall(save); end   -- (an old step; it used to put Slim back on new installs)
    if cfg.card_style ~= 'clean' then cfg.card_style = 'clean'; pcall(save); end   -- (the party's look is fixed: Clean, the CARDS options are gone)
    if not cfg.spine_v2 then                                         -- (once: the new default places)
        pcall(function()
            local ds = imgui.GetIO().DisplaySize;
            if ds and ds.x and ds.x > 100 then
                local psc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.party_scale) or 1);
                cfg.party_x = math.floor(ds.x - 330 * psc - 24);
                cfg.party_y = math.floor(ds.y - 230 * psc - 110);
                cfg.ally_anchor = true;
                if not cfg.spine_v1 then
                    cfg.ally1_scale = 0.75 * (tonumber(cfg.party_scale) or 1);
                    cfg.ally2_scale = 0.75 * (tonumber(cfg.party_scale) or 1);
                end
                cfg.spine_v1, cfg.spine_v2 = true, true;
                ALLY.home = true;                                    -- (then set right by the window's real size)
                WATCH.move = 3;
                save();
            end
        end);
    end
    local now = os.clock();
    local dt = math.min(0.1, now - last);
    last = now;
    local ok, err = pcall(function()
        local evt_ = false;                                          -- (talking to an NPC, a cutscene: the game's interface is hidden, but
        if not AshitaCore:GetFontManager():GetVisible() then         --  its log stays - so YunaUI's chat stays too, alone; F11 hides it all)
            local okh, f11 = pcall(function() return vana.ui.interface_hidden(); end);
            if (okh and f11) or not (cfg.chat or (C.GM and C.GM.on())) then return; end
            evt_ = true;
            pcall(function() if not vana.ashita.gui_visible() then vana.ashita.gui_visible(true); end end);   -- (VanaCore hides every ImGui window then: shown again, for the chat)
        end
        local p = AshitaCore:GetMemoryManager():GetParty();
        if p == nil or p:GetMemberIsActive(0) == 0 then return; end   -- not logged in / zoning
        if YUI_OUT() then return; end
        if C.GM then pcall(C.GM.draw); end   -- (GENERAL > GAME MENUS: here, so an NPC's questions are drawn too)
        pcall(C.res_tick);                                           -- (GENERAL > SIZE > Follow the resolution)
        if C.DD_T and os.clock() > C.DD_T then pcall(C.dd_report); end   -- (/yui dragdebug: its 15 seconds are over)
        do local oku_, eru_ = pcall(C.upd_frame); if not oku_ and YUI_ERRLOG then YUI_ERRLOG('update', eru_); end end
        do local okt_, ert_ = pcall(C.ty_frame); if not okt_ and YUI_ERRLOG then YUI_ERRLOG('thanks', ert_); end end   -- (the one-time thank-you card)
   -- (the in-game updater: its check and its card)
        -- each piece on its own: a problem in one (shown once in chat) never stops the others, the logo or the window
        if C.PROF then C.PROF_N = (C.PROF_N or 0) + 1; end           -- (/yui prof: frames counted)
        local function piece(fn, ...)
            ;
            local t0_ = C.PROF and os.clock();
            local ok2, e2 = pcall(fn, ...);
            if t0_ then local k_ = (C.PF and C.PF[fn]) or tostring(fn); C.PROF[k_] = (C.PROF[k_] or 0) + (os.clock() - t0_); end   -- (/yui prof: each piece's time)
            if not ok2 then
                YUI_ERRLOG('draw', e2);
                if ui.last_err ~= tostring(e2) then ui.last_err = tostring(e2); msg('Draw error: ' .. ui.last_err); end
            end
        end
        YUI_MAPCOVER = ((YMAP.big and YMAP.bygame) or legacy.inmap) and true or false;   -- (the game's Map open: none of the UI over it - or, with
        if YUI_MAPCOVER then                                         --  MINIMAP > Open with the game's Map, YunaUI's big map on its own)
            pcall(legacy.pad_tick);                                  -- (still watching for the game's Map closing)
            if YMAP.bygame then piece(YMAP.draw); end
            return;
        end
        if evt_ then                                                 -- (the chats as you set them: the combat log and the gear card joined in the row too)
            piece(draw_chat, 1); piece(draw_chat, 2); piece(draw_chat, 3);
            if C.sanc_on and C.sanc_on() then YUI_EQ_HIDE = true; piece(draw_strip); end
            return;
        end   -- (an NPC's menu or a cutscene: only the chat, to read what it says and what you got)
        -- settings copied in from another character? take them now
        if os.clock() >= WATCH.at then                               -- (settings copied in from another character: looked for every 2 s, as the copy
            WATCH.at = os.clock() + 2;                               --  promises - two small files read from disk, off the every-frame path)
            local function parse(data)
                local chunk = data and loadstring(data);
                if chunk == nil then return nil; end
                setfenv(chunk, { T = function(x) return x; end, require = function() end });
                local ok3, res = pcall(chunk);
                return (ok3 and type(res) == 'table') and res or nil;
            end
            local s = own_file('settings.lua');
            if WATCH.own == nil then WATCH.own = s;
            elseif s and s ~= WATCH.own then
                WATCH.own = s;
                local new = parse(s);
                if new then
                    for k, v in pairs(new) do cfg[k] = v; end
                    WATCH.move = 3;                                  -- move the windows to their new places
                    for _, e in ipairs(logs[1]) do e.lines = nil; end
                    for _, e in ipairs(logs[2]) do e.lines = nil; end
                    msg('Settings updated (copied from another character).');
                end
            end
            local q = own_file('equip.lua');
            if WATCH.eq == nil then WATCH.eq = q;
            elseif q and q ~= WATCH.eq then
                WATCH.eq = q;
                local new = parse(q);
                if new and YUI_EQ_APPLY then YUI_EQ_APPLY(new); end
            end
        end
        if WATCH.move > 0 then WATCH.move = math.min(WATCH.move, 6) - 1; end   -- (never left up: whatever raised it, it's down again within a few frames)
        if WATCH.later and os.clock() - (WATCH.saved or 0) > 1 then WATCH.later, WATCH.saved = nil, os.clock(); pcall(save); end
        if not ui.open and not EDIT.on then ALLY.pick = nil; end     -- (the pretend selection mark lasts only while placing things)
        SUBPREVIEW = SUBPREVIEW or function() return (ui.open and ui.tab == 2) or EDIT.on or FIGHT.show; end   -- (Preview them: the target of target too)
        if EDIT.on then PREVIEW.party, PREVIEW.alliance = true, true;
        elseif EDIT.was then PREVIEW.party, PREVIEW.alliance = false, false; end
        EDIT.was = EDIT.on;
        C.PF = C.PF or { [draw_target] = 'tgt', [draw_subtarget] = 'sub', [draw_enemies] = 'enemy', [draw_chat] = 'chat',
            [draw_party] = 'party', [draw_exp] = 'exp', [draw_cast] = 'cast', [PET.draw] = 'pet', [TIMERS.draw] = 'timers', [TIMERS.drawmob] = 'timers',
            [C.head_bars] = 'heads', [draw_strip] = 'strip', [draw_gil] = 'gil', [draw_bag] = 'bag', [YMAP.draw] = 'map', [C.macrobar] = 'mbar', [C.loot_win] = 'loot', [C.got_win] = 'got', [C.modesw] = 'modesw',
            [C.member_bars] = 'plates',  };   -- (the guide: which slide shows what)
        piece(draw_target, dt);
        piece(C.bigarrow);                                           -- (a huge monster: its arrow lower)
        piece(FIGHT.edit_pieces);                                    -- (Edit Mode: the target's name, fan and cast)
        piece(FIGHT.win);                                            -- (the fan / enemy cast when placed anywhere)
        piece(draw_subtarget, dt);
        piece(draw_enemies, dt);
        C.fc = (C.fc or 0) + 1;                                      -- (game memory read and written every 6th frame, not every one: plenty)
        pcall(C.mb_tick);
        pcall(BUFFS.share);                                          -- (PARTY > Buff timers: yours to your other characters, each second)                                            -- (ACTION BARS: a macro run from YunaUI, line by line)
        pcall(BUFFS.enh_sample);                                     -- (PARTY > Buff timers: your gear's enhancing duration, a few times a second)
        if C.fc % 6 == 0 then pcall(C.tarrow_sync); pcall(C.mb_sync); end   -- (TARGET > YunaUI target arrow, BARS > MACRO BAR: set again only when they change)
        pcall(C.gu_sync);                                            -- (the game's party / alliance lists, Target window: hidden while YunaUI's are on)
        local okv, byvc = pcall(C.vchat_sync);                       -- (VanaCore hides them itself: nothing written into the game's windows)
        C.byvc = okv and byvc or false;
        if C.byvc then
            if not C.byvc_done then C.byvc_done = true; pcall(legacy.hide_logs, false); pcall(legacy.hide_input, false); end   -- (anything YunaUI hid the old way: back)
        else
            if C.fc % 6 == 0 then
                if cfg.chat and cfg.hide_game_chat then pcall(pin_game_chat); end
                legacy.hide_logs(cfg.chat and cfg.hide_game_chat);       -- the game's chat windows: not drawn at all
            end
            legacy.hide_input(cfg.chat and cfg.hide_game_input);         -- the game's typing bar: not drawn (you type in YunaUI's)
        end
        if YUI_OPEN_EQUIP then YUI_OPEN_EQUIP = false; ui.open = true; ui.tab = 6; end
        pcall(legacy.pad_tick);                                      -- (the pad opened the game's log: YunaUI's chat instead)
        C.chat_lit_all = ui.open or not cfg.setup_done or false or legacy.pad.open;
        if ui.open then ui.was_open = true;
        elseif ui.was_open and not cfg.setup_done then cfg.setup_done = true; save(); end
        if not (C.AFK.on and (C.AFK.fade or 0) >= 0.97) then        -- (the AFK screen up: the chat hidden - its cards say what came)
        piece(draw_chat, 1);
        piece(draw_chat, 2);
        piece(draw_chat, 3);
        end
        piece(draw_party, dt);
        piece(draw_exp, dt);
        CAST.preview = (ui.open and ui.tab == 4) or EDIT.on;       -- the BARS tab (and Edit Mode) show a preview of it
        piece(draw_cast);
        PET.preview = (ui.open and ui.tab == 4) or EDIT.on;         -- the BARS tab (and Edit Mode) show a pretend pet
        piece(PET.draw, dt);
        piece(YMAP.draw);                                            -- the minimap (BARS > MINIMAP)
        TIMERS.preview = (ui.open and ui.tab == 7) or EDIT.on;      -- the TIMERS tab (and Edit Mode) show a preview of it
        piece(TIMERS.draw);
        piece(TIMERS.drawmob);                                       -- (TIMERS > Debuffs in their own window)
        piece(C.loot_win);                                           -- (TREASURE POOL)
        piece(C.got_win);                                            -- (TREASURE POOL > Item popup)
        piece(C.bubble_draw);                                        -- (CHAT > Speech bubbles)
        pcall(C.hide_tname);                                         -- (Hex link: the game's name over your target hidden)
        pcall(C.tp_sound);                                           -- (BARS > TP sound: a chime at 1000 / 2000 / 3000)
        pcall(C.stun_sound);                                         -- (SOUND ALERTS > You're stunned)
        pcall(C.snd_tidy);                                           -- (sound files closed once quiet: never left "in use")
        pcall(C.jav_tick);               -- (ACTION BARS > Voice: a job ability ready again - not in the public version: no ACTION BARS tab to turn it off)
        piece(C.macrobar);                                           -- (BARS > MACRO BAR)
        piece(C.head_bars);                                          -- (BARS > YOUR BARS > Where: over your head)
        piece(C.member_bars);                                        -- (BARS > Party bars over heads)
        YUI_EQ_HIDE = true;                                          -- (the old gear wheel never shows)
        YUI_LOCKED = cfg.locked and true or false;                 -- the HP / MP / TP bars (equip.lua) follow this lock
        DOLL.preview = (ui.open and ui.tab == 6) or (false);                     -- the EQUIP tab shows the strip at full brightness
        if not (C.AFK.on and (C.AFK.fade or 0) >= 0.97) then piece(draw_strip); end   -- the wheel steps aside while the paper doll is on (and the AFK screen)
        piece(draw_doll);
        piece(draw_gil);
        piece(draw_bag);
        piece(EDIT.draw);
        piece(C.modesw);                                             -- (the mode switch icon)
        do local oka_, era_ = pcall(C.afk_frame); if not oka_ and YUI_ERRLOG then YUI_ERRLOG('afk', era_); end end   -- (GENERAL > AFK SCREEN: last, over all of it)
    end);
    if not ok then YUI_ERRLOG('frame', err); end
    if not ok and ui.last_err ~= tostring(err) then ui.last_err = tostring(err); msg('Draw error: ' .. ui.last_err); end
end);

ashita.events.register('packet_out', 'yui_packet_out', function(e)   -- (what you just did: names your gear swaps)
    if e.id == 0x01A then pcall(DOLL.on_out, e); end
    if e.id == 0x041 or e.id == 0x042 then pcall(C.loot_out, e); end   -- (TREASURE POOL: a lot / pass from anywhere - YunaUI never sends a second one)
end);
ashita.events.register('packet_in', 'yui_packet', function(e)
    if e.id == 0x00A and C.UPD and C.UPD.zoned then pcall(C.UPD.zoned); end   -- (another zone: is there a new version?)
    if e.id == 0x076 then pcall(read_party_buffs, e);
    elseif e.id == 0x028 then pcall(read_action, e); pcall(PET.action, e);
    elseif e.id == 0x068 then pcall(PET.sync, e);
    elseif e.id == 0x029 then pcall(read_message, e);
    elseif e.id == 0x0D3 then pcall(C.loot_packet, e);
    elseif e.id == 0x0DC then pcall(C.inv_packet, e);                -- (PARTY > Party invite alert)
    elseif e.id == 0x0C8 then pcall(C.inv_close);                    -- (the party formed: the invite's card goes)
    elseif e.id == 0x021 then pcall(C.trade_packet, e);              -- (PARTY > Trade request alert)
    elseif e.id == 0x022 then pcall(C.trade_close);                  -- (the trade went on: its card goes)
    elseif e.id == 0x0D2 then pcall(C.loot_drop, e);               -- (an item fell in the pool: it flies in from the monster)              -- (a lot or a pass on a treasure pool item)
    elseif e.id == 0x00E then pcall(read_claim, e);
    elseif e.id == 0x057 then pcall(C.weather_packet, e);
    elseif e.id == 0x0F4 then pcall(YMAP.ws_list, e);               -- (Widescan: a monster in its list - its name)
    elseif e.id == 0x0F5 then pcall(YMAP.ws_track, e);              -- (Widescan > Track: where the tracked one is)
    elseif e.id == 0x00A then C.tarrow_redo(); YMAP.track, YMAP.ws_names = nil, {}; C.empty(enemies); BUFFS.cast = {}; C.empty(ENGAGED); CAST.on = false; C.empty(LASTHIT); FIGHT.casts = {}; FIGHT.sc = {}; FIGHT.mine_at = nil; pcall(C.weather_packet, e);
                                                                     -- (a new zone: party members' buffs kept - the server sends 0x076 only when one
                                                                     --  changes, so clearing them here left their cards empty until a buff landed)
    elseif e.id == 0x0AC then FIGHT.mine_at = nil; end                -- (your weapon skills changed)
end);

YUI_CHAT_ADD = chat_add;                                             -- (msg: YunaUI's own lines into its chat)
ashita.events.register('text_in', 'yui_text', function(e)
    if e.blocked or e.message == nil or #e.message > 2048 then return; end
    local mode = bit.band(e.mode, 0xFF);
    do                                                               -- (kind 152 was dropped whole: only what was just said is; and a training regime's page is never a battle line)
        local h_ = C.OB.hud;
        local okc_, s_ = pcall(clean, e.message);
        if okc_ and h_ and h_.burst_line then pcall(h_.burst_line, s_); end   -- (a Magic Burst's own line)
        if mode == 152 then
            if not (h_ and h_.told and okc_) then return; end
            local bare = s_:gsub('[\1\2]', ''):gsub('\7', '\n'):match('[^\n]*%S[^\n]*');
            if not bare then return; end
            bare = h_.bare(bare);
            if bare == '' then return; end
            for _, q in ipairs(h_.told()) do if q.s == bare and os.clock() - q.t < 15 then return; end end
        end
        if h_ and h_.note_line and okc_ then pcall(h_.note_line, mode, s_); end
        if mode == 152 or (h_ and h_.is_regime and okc_ and is_combat(mode) and h_.is_regime(s_) and not s_:find('Progress')) then mode = 151; end
    end
    if C.AFK.on then pcall(C.afk_tell, mode, e.message); end            -- (the AFK screen: a tell gets a card)
    local ours_ = nil;
    if C.OB.mob then local okq, q_ = pcall(C.OB.mob.said, clean(e.message) or ''); if okq then ours_ = q_; end end   -- (a /check's answer: with its level)
    if ours_ ~= '' then chat_add(mode, ours_ or e.message); end
    if ours_ and not (cfg.chat and cfg.hide_game_chat) then if ours_ == '' then e.blocked = true; else e.message_modified = ours_; end end
    -- (as FancyChat does) battle lines go only to YunaUI's chat: the game's own chat never gets them, so in a busy fight
    -- it doesn't keep trying to pop open. Talk, NPC dialogue (150 / 151) and system lines still reach it.
    if cfg.chat and cfg.hide_game_chat and is_combat(mode) then e.blocked = true; end
end);

ashita.events.register('dinput_button', 'yui_pad_d', function(e)    -- PlayStation and other DirectInput pads
    pcall(C.afk_input, "d", e);                                           -- (the AFK screen: you're back)
    local b, st = e.button, e.state or 0;
    local L_ = C.MBL;                                                -- (ACTION BARS > Set my buttons: the next two buttons pressed are the pad's macro buttons -
    if L_ and os.clock() - L_.at > 20 then C.MBL, L_ = nil, nil; end   --  every pad numbers its shoulders its own way: teknetic's opened the bar with L1 / R1)
    if L_ and type(b) == 'number' and b >= 48 and st >= 128 then
        if L_.step == 1 then cfg.mb_dl, L_.step, L_.at = b, 2, os.clock();
        elseif b ~= cfg.mb_dl then cfg.mb_dr, C.MBL = b, nil; pcall(save); msg('Action bars: your controller buttons are set.'); end
        e.blocked = true; return;
    end
    do local okp_, blk_ = pcall(C.pad_event, 'd', b, st); if okp_ and blk_ then e.blocked = true; return; end end   -- (CONTROLS: the panel's)
    local pg_ = C.pad_game();
    local bl_, br_ = pg_.bl, pg_.br;                                         -- (MACRO BAR: L2 / R2 held - or L1 / R1, as the player picked)
    if cfg.mb_btn == 'l1' then bl_, br_ = 52, 53; end
    if tonumber(cfg.mb_dl) and tonumber(cfg.mb_dr) then bl_, br_ = tonumber(cfg.mb_dl), tonumber(cfg.mb_dr); end
    if C.OB.X then local okx_, tk_ = pcall(C.OB.X.pad_d, e, b, st, bl_, br_); if okx_ and tk_ then return; end end
   -- (the player's own, learned: they win)
    if b == bl_ then C.MB.dl2 = st >= 128; elseif b == br_ then C.MB.dr2 = st >= 128; end
    if (b == bl_ or b == br_) and st >= 128 and C.mb_mine() and not (C.MB.dl2 and C.MB.dr2) then   -- (the game never sees one trigger go down: its hidden palette stays shut - a release always reaches it, or it could think one still held)
        e.blocked = true; return;
    end
    local PB = C.padbtn();                                           -- (the game's own confirm / cancel buttons)
    if b == PB.d_ok then C.MB.dok = st >= 128; end                   -- (followed: while it's held the bar keeps the pad, C.mb_btn_down)
    if b == PB.d_ok and C.MB.okheld then                             -- (the confirm that ran a macro: never the game's, down to its release)
        if st < 128 then C.MB.okheld = false; end
        e.blocked = true; return;
    end
    if ((C.MB.tog or 0) ~= 0 or (C.MB.ktog or 0) ~= 0) and b == PB.d_back and st >= 128 then   -- (MACRO BAR, press to show: cancel closes it - opened by the pad or by a Ctrl / Alt tap)
        C.MB.tog, C.MB.ktog = 0, 0; e.blocked = true; return;
    end
    local povwas;
    if b == 32 then                                                  -- (the D-pad followed always - a release missed made the next press not count)
        povwas = C.MB.pov;
        C.MB.pov = st;
        C.MB.hold = (st == 27000) and 'left' or ((st == 9000) and 'right' or nil);   -- (left: the one before; right: the next - up / down turn the page)
        if C.MB.hold ~= nil and st ~= povwas then C.MB.hold_t, C.MB.hold_n = os.clock(), nil; end
    end
    if (C.MB.padrow or 0) ~= 0 and not C.mb_free() then              -- (a macro row open: the D-pad and Cross are the bar's - not while the game picks a sub target)
        if b == 32 then
            if st == 27000 or st == 9000 or st == 0 or st == 18000 then   -- (the D-pad: the bar's - up / down move along the lists, left / right too; L2 + R2 + up / down still turns the page)
                if st ~= povwas then C.mb_padkey((st == 27000 and 'left') or (st == 9000 and 'right') or (st == 0 and 'up') or 'down'); end
                e.blocked = true; return;
            elseif st > 0 and st < 36000 then                        -- (a diagonal - a thumb rolling between two: the bar's too, not the game's targeting)
                e.blocked = true; return;
            end
        elseif b == PB.d_ok then
            if st >= 128 then C.mb_padkey('ok'); end
            e.blocked = true; return;
        end
    end
    local id = 'd' .. b;
    if b >= 48 and st >= 128 then legacy.pad_press('d', b); end      -- (buttons only: a stick's position isn't a press)
    if id == cfg.pad_log and cfg.chat and cfg.hide_game_chat and (legacy.pad.big or legacy.pad.mine) then   -- the log button: the game's (its log, a 2nd press your buffs), but the next tab in the big chat
        if st >= 128 and legacy.pad_once('log') then
            if legacy.pad.big then legacy.pad_tab(1); else legacy.pad_toggle(not legacy.pad.mine); end
        end
        e.blocked = true;
        return;
    end
    if not legacy.pad.open or C.game_menu() then return; end          -- (a game menu up: not our chat's)
    if id == legacy.pad_btn('d', 'back') and (legacy.pad.mine or legacy.pad.big) then    -- Circle: back (big -> lit -> closed)
        if st >= 128 and legacy.pad_once('close') then legacy.pad_back(); end
        e.blocked = true;
        return;
    end
    if id == legacy.pad_btn('d', 'big') and legacy.pad.open then     -- the full-log button (usually Cross): the big chat
        if st >= 128 and legacy.pad_once('big') then legacy.pad.big = not legacy.pad.big; legacy.pad.combat = false; cw[1].scroll = 0; end
        e.blocked = true;
        return;
    end
    if b == 52 or b == 53 then                                       -- L1 / R1: the tab
        if st >= 128 and legacy.pad_once('tab' .. b) then legacy.pad_tab((b == 52) and -1 or 1); end
        e.blocked = true;
    elseif b == 32 then                                              -- the D-pad (an angle): up / down scroll
        if st == 0 or st == 4500 or st == 31500 then if legacy.pad_once('up') then legacy.pad_scroll(3); end e.blocked = true;
        elseif st == 18000 or st == 13500 or st == 22500 then if legacy.pad_once('down') then legacy.pad_scroll(-3); end e.blocked = true; end
    end
end);
function C.mb_mine()                                                -- (YunaUI's bar is up in place of the game's: the triggers are its)
    return cfg.macrobar ~= false and C.MB.ok == true and C.MB.hid == true and not YUI_MAPCOVER and not C.mb_inmenu();
end
C.MB_MENU = { t = -9, v = false };
C.MB_HUD = { helpwind = true, titlewin = true, partywin = true, netstat = true, buff = true, logwindo = true, casttime = true, targetwi = true, inline = true, mapframe = true, gaugewin = true, playermo = true };   -- (playermo: the game's field mode - the cursor's home while you just play or fight)
function C.mb_inmenu()                                               -- (a game menu has the cursor - bags, a trade, a shop...: the triggers are the game's, as
    local M = C.MB_MENU;                                             --  always - R2 held in a two-list menu keeps you on one list, left / right turn its pages)
    if os.clock() - M.t < 0.1 then return M.v; end                   -- (looked at ten times a second)
    M.t = os.clock(); M.v = false;
    pcall(function()
        for _, n in ipairs(vana.gameui.windows() or {}) do
            if not C.MB_HUD[n] and not n:find('^mcr') and not n:find('macro') then   -- (the game's own macro palette - hidden, YunaUI's bar in its place - isn't a menu)
                local w = vana.gameui.window(n);
                if w and w.focused and not w.closing then M.v = true; return; end
            end
        end
    end);
    return M.v;
end
C.MB_XBITS = { { 0, 0x0001 }, { 1, 0x0002 }, { 2, 0x0004 }, { 3, 0x0008 }, { 12, 0x1000 } };   -- (D-pad up, down, left, right; confirm - A unless the game says otherwise)
-- The game's own confirm / cancel buttons (vana.gamepad.bindings): a PlayStation-style pad set up with Circle to confirm
-- runs macros with Circle, not the Cross YunaUI always took. DirectInput: button n is 48 + n. XInput: A / B unless the
-- game's setting names an XInput button (12-15).
C.PADB = { at = -9, d_ok = 49, d_back = 50, x_ok = 12, x_back = 13 };
function C.padbtn()
    local P = C.PADB;
    if os.clock() - P.at < 3 then return P; end
    P.at = os.clock();
    pcall(function()
        local b = vana.gamepad.bindings() or {};
        local ok_, bk_ = tonumber(b.confirm) or -1, tonumber(b.cancel) or -1;
        if b.xinput then
            P.x_ok = (ok_ >= 12 and ok_ <= 15) and ok_ or 12;
            P.x_back = (bk_ >= 12 and bk_ <= 15) and bk_ or 13;
        else
            if ok_ >= 0 and ok_ < 32 then P.d_ok = 48 + ok_; end
            if bk_ >= 0 and bk_ < 32 then P.d_back = 48 + bk_; end
        end
    end);
    C.MB_XBITS[5] = { P.x_ok, bit.lshift(1, P.x_ok) };
    return P;
end
function C.mb_xpad(b, down, was)                                     -- (an Xbox D-pad / A press or release; true = the bar's)
    if b == 2 or b == 3 then                                         -- (left: the one before; right: the next - held, it keeps going)
        local w_ = (b == 2) and 'left' or 'right';
        if down and not was then C.MB.hold, C.MB.hold_t, C.MB.hold_n = w_, os.clock(), nil;
        elseif not down and C.MB.hold == w_ then C.MB.hold = nil; end
    end
    if (C.MB.padrow or 0) ~= 0 and not C.mb_free() then              -- (a macro row open: the D-pad and A are the bar's)
        if down and not was then                                     -- (only as it goes down; up / down turn the page)
            if b == 2 then C.mb_padkey('left'); elseif b == 3 then C.mb_padkey('right'); elseif b == 0 then C.mb_padkey('up'); elseif b == 1 then C.mb_padkey('down'); elseif b == C.padbtn().x_ok then C.mb_padkey('ok'); end
        end
        return true;
    end
    return false;
end
ashita.events.register('xinput_state', 'yui_pad_xs', function(e)    -- Xbox (XInput) pads: what the game reads
    local M = C.MB;
    if e.state == nil then return; end
    if C.OB.X then local okx_, tk_ = pcall(C.OB.X.pad_state, e); if okx_ and tk_ then return; end end   -- (the cross bar: L2 / R2 held)
    local ok = pcall(function()
        local g = ffi.cast('YUI_XSTATE*', e.state).Gamepad;
        if C.mb_l1() then                                            -- (L1 / R1 picked: the shoulder buttons, as if triggers fully down)
            M.xl = bit.band(g.wButtons, 0x0100) ~= 0 and 255 or 0;
            M.xr = bit.band(g.wButtons, 0x0200) ~= 0 and 255 or 0;
            M.xt = os.clock();
        else
            M.xl, M.xr, M.xt = tonumber(g.bLeftTrigger) or 0, tonumber(g.bRightTrigger) or 0, os.clock();
        end
        if M.okheld and bit.band(g.wButtons, bit.lshift(1, C.padbtn().x_ok)) == 0 then M.okheld = false; end   -- (the confirm that ran a macro: let go)
        local wb = tonumber(g.wButtons) or 0;                        -- (the D-pad and A read here too: on some set-ups the button events never came,
        M.xb = M.xb or {};                                           --  so an Xbox pad's D-pad did nothing on the bar - whichever comes first counts, once)
        for _, q in ipairs(C.MB_XBITS) do
            local down = bit.band(wb, q[2]) ~= 0;
            local was = M.xb[q[1]] and true or false;
            if down ~= was then M.xb[q[1]] = down; C.mb_xpad(q[1], down, was); end
        end
    end);
    if e.state_modified ~= nil and (C.nav_on() or C.BIND.listen == 'pad' or C.BIND.pfired) then   -- (CONTROLS: the panel open, a button being picked,
        pcall(function()                                             --  the open combo held - the game doesn't read those buttons either)
            local g = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad;
            if C.BIND.listen == 'pad' then g.wButtons = 0; return; end
            local PB = C.padbtn();
            local mask = bit.bor(0x000F, bit.lshift(1, PB.x_ok), bit.lshift(1, PB.x_back), C.pad_ours() and 0x0300 or 0);   -- (and LB / RB: OmniUI's window turns its pages with them)
            for _, tb_ in ipairs({ (cfg.panel_tabprev or {})[1], (cfg.panel_tabnext or {})[1] }) do   -- (and the tab buttons you picked)
                local n_ = tb_ and tb_:sub(1, 1) == 'x' and tonumber(tb_:sub(2));
                if n_ then mask = bit.bor(mask, bit.lshift(1, n_)); end
            end
            if C.BIND.pfired then for _, v in ipairs(cfg.panel_pad or {}) do local n_ = tonumber(v:sub(2)); if v:sub(1, 1) == 'x' and n_ then mask = bit.bor(mask, bit.lshift(1, n_)); end end end
            if not C.nav_on() and C.BIND.pfired then mask = 0; for _, v in ipairs(cfg.panel_pad or {}) do local n_ = tonumber(v:sub(2)); if v:sub(1, 1) == 'x' and n_ then mask = bit.bor(mask, bit.lshift(1, n_)); end end end
            g.wButtons = bit.band(g.wButtons, bit.bnot(mask));
        end);
    end
    if M.okheld and e.state_modified ~= nil then                     -- (held: the game never sees it - it would target what's in front)
        pcall(function() local g = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad; g.wButtons = bit.band(g.wButtons, bit.bnot(bit.lshift(1, C.padbtn().x_ok))); end);
    end
    if not ok or not C.mb_mine() or e.state_modified == nil then M.xdlock = false; return; end
    if M.xl > 60 and M.xr > 60 then return; end                       -- (both: the game's - L2 + R2 + up / down turns the page)
    local trig = cfg.mb_pad ~= 'toggle' and ((M.xl or 0) > 20 or (M.xr or 0) > 20);   -- (Hold to show: a trigger down at all - the row this frame, not last frame's)
    local takebtn = ((M.padrow or 0) ~= 0 or trig) and not C.mb_free() and not (C.OB.X and C.OB.X.cross_on());   -- (the cross bar takes what is its own by itself: a trigger barely touched is nothing)
    pcall(function()
        local g = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad;
        if C.mb_l1() then g.wButtons = bit.band(g.wButtons, bit.bnot(0x0300));   -- (the game never sees one macro button: its hidden palette stays shut)
        else g.bLeftTrigger, g.bRightTrigger = 0, 0; end
        local dpad = bit.band(g.wButtons, 0x000F) ~= 0;
        if takebtn then
            g.wButtons = bit.band(g.wButtons, bit.bnot(bit.bor(0x000F, bit.lshift(1, C.padbtn().x_ok))));   -- (and while a row is open: the D-pad and confirm are the bar's)
            M.xdlock = dpad;
        elseif M.xdlock then                                         -- (the row shut with the D-pad still held - the trigger let go first: the rest of
            if dpad then g.wButtons = bit.band(g.wButtons, bit.bnot(0x000F)); else M.xdlock = false; end   --  that press stays the bar's, not a target change)
        end
    end);
end);
ashita.events.register('xinput_button', 'yui_pad_x', function(e)    -- Xbox (XInput) pads
    pcall(C.afk_input, "x", e);                                           -- (the AFK screen: you're back)
    local b, st = e.button, e.state or 0;
    do local okp_, blk_ = pcall(C.pad_event, 'x', b, st); if okp_ and blk_ then e.blocked = true; return; end end   -- (CONTROLS: the panel's)
    if C.OB.X then local okx_, tk_ = pcall(C.OB.X.pad_x, e, b, st); if okx_ and tk_ then return; end end
    if (b == 8 or b == 9) and C.mb_l1() and st ~= 0 and C.mb_mine() and not ((C.MB.xl or 0) > 60 and (C.MB.xr or 0) > 60) then   -- (L1 / R1 picked: one shoulder never the game's)
        e.blocked = true; return;
    end
    local PB = C.padbtn();
    if b == PB.x_ok and C.MB.okheld then                             -- (the confirm that ran a macro: never the game's, down to its release)
        if st == 0 then C.MB.okheld = false; end
        e.blocked = true; return;
    end
    if ((C.MB.tog or 0) ~= 0 or (C.MB.ktog or 0) ~= 0) and b == PB.x_back and st ~= 0 then   -- (MACRO BAR, press to show: cancel closes it - opened by the pad or by a Ctrl / Alt tap)
        C.MB.tog, C.MB.ktog = 0, 0; e.blocked = true; return;
    end
    C.MB.xb = C.MB.xb or {};
    local was = C.MB.xb[b];                                          -- (followed always - a release missed made the next press not count)
    C.MB.xb[b] = st ~= 0;
    if (b <= 3 or b == PB.x_ok) and C.mb_xpad(b, st ~= 0, was) then e.blocked = true; return; end
    local id = 'x' .. b;
    if b > 3 and st ~= 0 then legacy.pad_press('x', b); end
    if id == cfg.pad_log and cfg.chat and cfg.hide_game_chat and (legacy.pad.big or legacy.pad.mine) then   -- the log button (often X): as above
        if st ~= 0 and legacy.pad_once('log') then
            if legacy.pad.big then legacy.pad_tab(1); else legacy.pad_toggle(not legacy.pad.mine); end
        end
        e.blocked = true;
        return;
    end
    if not legacy.pad.open or C.game_menu() then return; end          -- (a game menu up: not our chat's)
    if id == legacy.pad_btn('x', 'back') and (legacy.pad.mine or legacy.pad.big) then    -- B: back (big -> lit -> closed)
        if st ~= 0 and legacy.pad_once('close') then legacy.pad_back(); end
        e.blocked = true;
        return;
    end
    if id == legacy.pad_btn('x', 'big') and legacy.pad.open then     -- the full-log button (usually A): the big chat
        if st ~= 0 and legacy.pad_once('big') then legacy.pad.big = not legacy.pad.big; legacy.pad.combat = false; cw[1].scroll = 0; end
        e.blocked = true;
        return;
    end
    if b == 8 or b == 9 then                                         -- LB / RB: the tab
        if st ~= 0 and legacy.pad_once('tab' .. b) then legacy.pad_tab((b == 8) and -1 or 1); end
        e.blocked = true;
    elseif b == 0 or b == 1 then                                     -- D-pad up / down: scroll
        if st ~= 0 and legacy.pad_once('sc' .. b) then legacy.pad_scroll((b == 0) and 3 or -3); end
        e.blocked = true;
    end
end);
-- Keyboard players, the same as the pad: F is Triangle / Y (YunaUI's chat; with the big chat open, the next tab), Enter
-- is X / A (the big chat), Escape is Circle / B (back), Page Up / Page Down scroll. F works only with no menu open and
-- nothing being typed; the others only while YunaUI's chat is open. A key is kept from the game only when it did something.
-- The game's own way works too: numpad + moves the game's focus (your buffs, the cursor, the chat); when it lands on
-- the chat, the game's log is hidden (legacy.log_away) and YunaUI's chat lights up instead, and then Enter makes it big
-- (not the game's full log), Escape goes back, Page Up / Down scroll - numpad + itself always stays the game's.
legacy.kb = { held = {}, keys = { 0x21, 0x1C, 0x9C, 0x01, 0xC9, 0xD1, 0x4E } };
function legacy.kb_act(k)                                            -- (what a key does right now, or nil)
    if not (cfg.chat and cfg.hide_game_chat) then return nil; end
    local io = imgui.GetIO();
    if io.WantTextInput or io.KeyCtrl or io.KeyAlt or io.KeyShift then return nil; end
    if C.mb_typing and C.mb_typing() then return nil; end           -- (typing a line in the game's chat: Enter sends it - /lw lot, /uw... (Totsuki))
    if k == 0x21 then return (legacy.pad.menu == '' or legacy.pad.mine) and 'log' or nil; end
    if not legacy.pad.open then return nil; end                     -- (YunaUI's chat lit: opened with F, or the game's focus on its chat)
    if k == 0x4E then return legacy.pad.big and 'log' or nil; end   -- (numpad +: in the big chat, the next tab - as F; else it stays the game's)
    if k == 0x1C or k == 0x9C then return 'big'; end
    if k == 0x01 then return (legacy.pad.mine or legacy.pad.big) and 'back' or nil; end   -- (else Escape is the game's: it leaves its chat)
    if k == 0xC9 then return 'up'; end
    if k == 0xD1 then return 'down'; end
    return nil;
end
function legacy.kb_do(a)
    if a == 'log' then if legacy.pad.big then legacy.pad_tab(1); else legacy.pad_toggle(not legacy.pad.mine); end
    elseif a == 'big' then legacy.pad.big = not legacy.pad.big; legacy.pad.combat = false; cw[1].scroll = 0;
    elseif a == 'back' then legacy.pad_back();
    else legacy.pad_scroll((a == 'up') and 6 or -6); end
end
-- ACTION BARS, keyboard: Ctrl / Alt held, the arrow keys move the pick (left / up back, right / down on) - the game
-- doesn't get them then (its own hidden palette took them: nothing moved)
C.MB_ARROWS = { [0xCB] = -1, [0xCD] = 1 };                         -- (left / right only: up / down stay the game's - Ctrl / Alt + up / down turns the macro page)
function C.mb_kbact(what, row)                                       -- ('run' / -1 / 1: once per press, whichever input reports it first)
    local M = C.MB;
    local now = os.clock();
    if M.kbact_w == what and now - (M.kbact_t or -9) < 0.05 then return; end   -- (the same press seen by two inputs: once)
    if what == 'run' and M.kbrun_lock then return; end              -- (Enter still down since it ran one: not again till it's let go - held a moment,
    M.kbact_w, M.kbact_t = what, now;                                --  a flicker of Ctrl ran the macro twice: /sk stop twice, the party line twice)
    if what == 'run' then
        M.kbrun_lock = now;
        local id = (row - 1) * 10 + (M.sel or 0);
        if (M.names[id] or '') ~= '' then
            M.flash[id] = now; pcall(C.mb_run, row, M.sel or 0);
            if C.mb_hasst(row, M.sel or 0) then M.free_until = now + 0.8; end   -- (a <st>/<stal> macro: the keys are the game's while it picks - any other, the next straight away)
            M.kbok = true;                                           -- (but the Enter that ran it stays ours till it's let go: held, the game ran its own hidden macro)
            if C.mb_kbtog() then M.ktog = 0; end                      -- (opened with a tap: running closes it, as the pad's does)
        end
    else
        M.sel = ((M.sel or 0) + what) % 10;
        M.lastsel[row] = M.sel;
    end
end
function C.mb_typing()                                               -- (the game's chat line open, or one of YunaUI's boxes: you're typing)
    local t = false;
    pcall(function() local o = AshitaCore:GetChatManager():IsInputOpen(); t = (o == 0x11 or o == 1); end);
    if not t then pcall(function() if imgui.GetIO().WantTextInput then t = true; end end); end
    return t;
end
function C.mb_kbrow()
    if not (C.mb_mine and C.mb_mine()) then return 0; end
    if C.mb_typing() then C.MB.ktog = 0; return 0; end              -- (typing: Enter sends the line, the arrows move the caret - a tap-opened row closes)
    if C.mb_free and C.mb_free() then return 0; end                 -- (picking a target for a macro just run: Enter and the arrows are the game's)
    if C.mb_key(0x11) then return 1; end
    if C.mb_key(0x12) then return 2; end
    if (C.MB.ktog or 0) ~= 0 then return C.MB.ktog; end             -- (opened with a tap, Press to show: the keys work as the pad's - no Ctrl / Alt to hold)
    return 0;
end
function C.mb_kbtog()                                                -- (open by a tap, Ctrl / Alt not held: up / down move the pick too, as the pad's D-pad)
    return (C.MB.ktog or 0) ~= 0 and not C.mb_key(0x11) and not C.mb_key(0x12) and C.mb_kbrow() ~= 0;
end
-- (the same through the game window's key messages: Enter and the arrows don't always come as DirectInput events)
C.MB_VK = { [0x25] = -1, [0x27] = 1, [0x0D] = 'run' };               -- (up / down left to the game: they turn the macro page)
ashita.events.register('key', 'yui_mb_key', function(e)
    pcall(C.afk_input, "k", e);                                           -- (the AFK screen: you're back)
    local wp = tonumber(e.wparam) or 0;
    if wp >= 0x30 and wp <= 0x39 then                                -- (the digit YunaUI ran a macro with: not the game's as a window message either)
        for _, vk in pairs(C.MB.kdig or {}) do if vk == wp then e.blocked = true; return; end end
    end
    if cfg.mb_arrows ~= true then return; end                       -- (ACTION BARS > Ctrl / Alt + arrows: off - the arrows and Enter are the game's: Ctrl + Left / Right pages the inventory)
    local w = C.MB_VK[wp];
    if w == nil and (wp == 0x26 or wp == 0x28) and C.mb_kbtog() then w = (wp == 0x26) and -1 or 1; end   -- (open by a tap: up / down move the pick)
    if w == nil then return; end
    if w == 'run' and C.MB.kbok then e.blocked = true; return; end
    local row = C.mb_kbrow();
    if row == 0 then return; end
    local lp = tonumber(e.lparam) or 0;
    local up, rep_ = bit.band(lp, 0x80000000) ~= 0, bit.band(lp, 0x40000000) ~= 0;
    if not up and not rep_ then C.mb_kbact(w, row); end
    e.blocked = true;
end);
-- Ctrl / Alt + 1..0 with YunaUI's bar up: the macro is played by YunaUI, as the pad's are - not by the game's hidden
-- palette. The game stops a macro still playing (the lines after a <wait>) when its palette is opened again, so a
-- Ctrl / Alt pressed during the wait cut the macro short; YunaUI's player stops only for another macro.
C.MB_DIK = { [0x02] = 0, [0x03] = 1, [0x04] = 2, [0x05] = 3, [0x06] = 4, [0x07] = 5, [0x08] = 6, [0x09] = 7, [0x0A] = 8, [0x0B] = 9 };
function C.mb_kbrun(row, slot)
    local M = C.MB;
    local id = (row - 1) * 10 + slot;
    M.flash[id] = os.clock();                                        -- (the pick stays where it was: a number key runs its macro, it doesn't move the highlight)
    if M.dbg then msg(string.format('[mb] run %s %d (keyboard)', (row == 1) and 'Ctrl' or 'Alt', (slot + 1) % 10)); end
    C.mb_run(row, slot);
    if C.mb_hasst(row, slot) then M.free_until = os.clock() + 0.8; end
end
ashita.events.register('key_data', 'yui_kb', function(e)
    local k = e.key;
    do local okb_, blk_ = pcall(C.bind_key, k, e.down); if okb_ and blk_ then e.blocked = true; return; end end   -- (CONTROLS: the key that opens the panel, or one being picked)
    local dslot = C.MB_DIK[k];
    if dslot ~= nil then
        local M = C.MB;
        M.kdig = M.kdig or {};
        if not e.down then
            if M.kdig[k] then M.kdig[k] = nil; e.blocked = true; return; end
        elseif M.kdig[k] then e.blocked = true; return;              -- (held: once per press)
        else
            local row = C.mb_kbrow();
            if row ~= 0 and not C.mb_typing() then                      -- (typing - the chat, or the macro editor's boxes: the digit is the text's)
                M.kdig[k] = (dslot == 9) and 0x30 or (0x31 + dslot);
                pcall(C.mb_kbrun, row, dslot);
                e.blocked = true; return;
            end
        end
    end
    if (k == 0x1C or k == 0x9C) and C.MB.kbok then e.blocked = true; return; end   -- (the Enter that ran a macro: never the game's)
    if (k == 0x1C or k == 0x9C) and cfg.mb_arrows == true then       -- (Ctrl / Alt + Enter: the picked macro runs - ACTION BARS > Ctrl / Alt + arrows on)
        local row = C.mb_kbrow();
        if row ~= 0 then
            local M = C.MB;
            if e.down and not (M.arrow or {})[k] then C.mb_kbact('run', row); end
            M.arrow = M.arrow or {};
            M.arrow[k] = e.down and true or nil;
            e.blocked = true;
            return;
        end
    end
    local dir = (cfg.mb_arrows == true) and C.MB_ARROWS[k] or nil;   -- (off: Ctrl + Left / Right the game's - its inventory pages)
    if dir == nil and cfg.mb_arrows == true and (k == 0xC8 or k == 0xD0) and C.mb_kbtog() then dir = (k == 0xC8) and -1 or 1; end   -- (open by a tap: up / down move the pick)
    if dir then
        local row = C.mb_kbrow();
        if row ~= 0 then
            if e.down and not (C.MB.arrow or {})[k] then C.mb_kbact(dir, row); end
            C.MB.arrow = C.MB.arrow or {};
            C.MB.arrow[k] = e.down and true or nil;
            e.blocked = true;
            return;
        end
    end
    if not e.down then
        if legacy.kb.held[k] then legacy.kb.held[k] = nil; e.blocked = true; end
        return;
    end
    if legacy.kb.held[k] then e.blocked = true; return; end          -- (held down: once per press)
    local ok, a = pcall(legacy.kb_act, k);
    if not ok or a == nil then return; end
    legacy.kb.held[k] = true;
    pcall(legacy.kb_do, a);
    e.blocked = true;
end);
ashita.events.register('key_state', 'yui_kb_state', function(e)    -- (the game also reads held keys from here)
    local keys = ffi.cast('uint8_t*', e.data_raw);
    if C.BIND.kheld then if keys[C.BIND.kheld] == 0 then C.BIND.kheld = nil; else keys[C.BIND.kheld] = 0; end end   -- (the panel's key: hidden from the game down to its release)
    for dk, vk in pairs(C.MB.kdig or {}) do                          -- (a digit that ran a macro: the game never sees it, down to its release)
        if C.mb_key(vk) then keys[dk] = 0; else C.MB.kdig[dk] = nil; end
    end
    if cfg.mb_arrows == true and C.mb_kbrow() ~= 0 then for k in pairs(C.MB_ARROWS) do keys[k] = 0; end keys[0x1C] = 0; keys[0x9C] = 0; end   -- (Ctrl / Alt + arrows / Enter: the bar's)
    if C.mb_kbrow() ~= 0 then for dk in pairs(C.MB_DIK) do keys[dk] = 0; end end   -- (and the digits, every read: the game read the state before the key's event came - Ctrl + 7 ran its macro too)
    if cfg.mb_arrows == true and C.mb_kbtog() then keys[0xC8] = 0; keys[0xD0] = 0; end         -- (open by a tap: up / down too)
    if C.MB.kbok then                                                -- (the Enter that ran a macro: hidden from the game down to its release)
        if keys[0x1C] == 0 and keys[0x9C] == 0 and not C.mb_key(0x0D) then C.MB.kbok = false; else keys[0x1C] = 0; keys[0x9C] = 0; end
    end
    for _, k in ipairs(legacy.kb.keys) do
        if keys[k] == 0 then legacy.kb.held[k] = nil;                -- (a key up whose event got lost: let it go)
        elseif legacy.kb.held[k] then keys[k] = 0;
        else local ok, a = pcall(legacy.kb_act, k); if ok and a then keys[k] = 0; end end
    end
end);
ashita.events.register('command', 'yui_command', function(e)
    local args = e.command:args();
    if #args == 0 then return; end
    local cmd = args[1]:lower():gsub('^/+', '');
    if (cmd == 'assist' or cmd == 'as') and C.mb_assist(e.command) then e.blocked = true; return; end   -- (typed /assist too: on anyone with a target)
    if cmd == 'afk' then e.blocked = true; pcall(C.afk_toggle); return; end   -- (/afk: the AFK screen now)
    if cmd ~= 'omni' and cmd ~= 'omniui' then return; end
    e.blocked = true;
    local sub = (args[2] or ''):lower();
    if JP.command(sub, args, msg) then return; end   -- [JP]
    if sub == '' then C.OB.hud.toggle(); elseif sub == '' then ui.open = not ui.open; elseif sub == 'zone' then if C.OB.zone then C.OB.zone.demo = os.clock(); end elseif sub == 'setups' or sub == 'export' or sub == 'import' or sub == 'share' then C.OB.hud.setups_open = true; ui.open = false; elseif sub == 'press' then if C.OB.X and not C.mb_typing() then pcall(C.OB.X.press, args[3]); end elseif sub == 'keys' or sub == 'kb' or sub == 'keybind' or sub == 'keybinds' or sub == 'bind' or sub == 'binds' then if C.OB.X then if C.OB.X.keying then C.OB.X.stop_keys(); else C.OB.X.start_keys(); end end elseif sub == 'icons' or sub == 'icon' then C.OB.hud.show('Edit buttons'); elseif sub == 'update' or sub == 'updates' then if C.UPD then C.OB.hud.show('Updates'); C.UPD.check(true); else msg('Updates are not available here.'); end elseif sub == 'burst' then msg(C.OB.hud.burst_test()); elseif sub == 'edit' then EDIT.on = not EDIT.on; if EDIT.on then ui.open = false; end elseif sub == 'gearcol' then local ok, err = pcall(function()
            local inv = AshitaCore:GetMemoryManager():GetInventory();
            for _, slot in ipairs({ 5, 4, 7 }) do
                local e = inv:GetEquippedItem(slot);
                local idx = e and e.Index or -1;
                local id = -1;
                if e and (e.Index or 0) ~= 0 then
                    local it = inv:GetContainerItem(bit.rshift(bit.band(e.Index, 0xFF00), 8), bit.band(e.Index, 0x00FF));
                    id = it and it.Id or -1;
                end
                local hdr, sz = '', -1;
                if id > 0 then
                    local r = AshitaCore:GetResourceManager():GetItemById(id);
                    sz = r and r.ImageSize or -1;
                    if r and r.Bitmap ~= nil then local b = ffi.cast('uint8_t*', r.Bitmap); for q = 0, 31 do hdr = hdr .. string.format('%02X', b[q]); end end
                end
                C.GEARC[id] = nil;
                local c = (id > 0) and C.icon_colour(id) or nil;
                msg(string.format('slot %d index %s item %d size %d head %s -> %s', slot, tostring(idx), id, sz, hdr,
                    c and string.format('%.2f %.2f %.2f', c[1][1], c[1][2], c[1][3]) or 'none'));
            end
        end);
        if not ok then msg('gearcol error: ' .. tostring(err)); end elseif sub == 'preview' then FIGHT.show = not FIGHT.show; msg('Preview ' .. (FIGHT.show and 'on' or 'off')); elseif sub == 'mbedit' then local n = tonumber(args[3] or '');
        if n and n >= 1 and n <= 20 then pcall(C.mb_edit_open, n - 1); else msg('Usage: /omni mbedit <1-20>  (1-10 Ctrl, 11-20 Alt)'); end elseif sub == 'gottest' then pcall(C.got_add, tonumber(args[3] or '') or 13014); elseif sub == 'mbtest' then local M = C.MB;
        local now = os.clock();
        M.fake = { [2] = { now, now + 8 }, [3] = { now, now + 5 } };
        M.fakesc = { fake = true, ts = now, dur = 10, go = true, close = {}, burst = {} };   -- (and a pretend skillchain: weapon skills close it, spells burst)
        M.flash[2], M.flash[3] = now, now + 0.15;
        msg('Action bars test: Ctrl 3 and 4 used - hold Ctrl to watch them heal'); elseif sub == 'dragdebug' then C.DD, C.DD_T = {}, os.clock() + 15;
        msg('Drag debug: for the next 15 seconds, try to drag the piece that is stuck (hold it and pull). A report follows.'); elseif sub == 'place' then local nm_, px_, py_ = (args[3] or ''):lower(), tonumber(args[4]), tonumber(args[5]);
        local NM = { alliance1 = 'alliance', alliance2 = 'ally2', ally1 = 'alliance', minimap = 'map', timers = 'timer', gear = 'strip', treasure = 'loot', enemies = 'enemy', castbar = 'cast', equip = 'strip', gearstrip = 'strip', equipment = 'strip' };
        nm_ = NM[nm_] or nm_;
        if nm_ == 'strip' and type(cfg.strip_x) ~= 'number' then cfg.strip_x, cfg.strip_y = -1, -1; end
        if nm_ == '' or type(cfg[nm_ .. '_x']) ~= 'number' or not px_ or not py_ then
            msg('Usage: /omni place <piece> <x> <y>   e.g. /omni place party 600 300   (pieces: party, alliance, ally2, target, sub, enemy, pet, cast, exp, gil, bag, timer, strip, loot, chat, chat2, map)');
        else
            cfg[nm_ .. '_x'], cfg[nm_ .. '_y'] = math.floor(px_), math.floor(py_);
            if nm_ == 'party' then ALLY.py_set, cfg.party_bot = nil, nil; end
            if nm_ == 'strip' then cfg.strip_anchor, cfg.strip_under = false, 'free'; end   -- (joined to the chats or under a bar it never moves: on its own, where you said)
            WATCH.one = WATCH.one or {}; WATCH.one[nm_ .. '_x'] = 3;
            WATCH.move = 3;
            save();
            msg(string.format('%s placed at %d, %d.', nm_, math.floor(px_), math.floor(py_)));
        end elseif sub == 'fishdebug' then pcall(C.fish_debug); elseif sub == 'chat' and (args[3] or ''):lower() == 'home' then pcall(C.chat_home); elseif sub == 'thanks' then C.TY.force, C.TY.t0 = true, nil; elseif sub == 'menus' then if not C.GM then msg('Game menus: gamemenus.lua is missing.');
        elseif (args[3] or ''):lower() == 'info' then local okm_, m_ = pcall(C.GM.dump); msg('Game menus: ' .. tostring(m_));
        else cfg.game_menus = cfg.game_menus == false; save(); msg('Game menus: ' .. (cfg.game_menus and "OmniUI's." or "the game's own.")); end elseif sub == 'afk' then pcall(C.afk_toggle); elseif sub == 'screen' then local out_, msg0_ = {}, msg;                                 -- (said in the chat, and copied: the chat may be the thing that's off the screen)
        pcall(function()                                             --  screen it doesn't fit - a scaled 4K one cut the bar at its middle)
            local function msg(t) out_[#out_ + 1] = tostring(t); msg0_(t); end
            local ds = imgui.GetIO().DisplaySize;
            local fb = imgui.GetIO().DisplayFramebufferScale;
            local u1, u2 = 0, 0; pcall(function() u1, u2 = vana.ui.screen(); end);
            local wi = {}; pcall(function() wi = vana.window.info() or {}; end);
            local W, H = C.screen();
            pcall(function()                                             -- (the game's window on its monitor: a window bigger than the monitor, or partly off it,
                local mo = type(wi.monitors) == 'table' and wi.monitors[tonumber(wi.monitor) or 1] or nil;   --  shows only a part of the interface - the rest is "off screen")
                msg(string.format('Window: at %s,%s size %sx%s (picture %sx%s) | monitor %s: at %s,%s size %sx%s | full screen %s, maximized %s',
                    tostring(wi.x), tostring(wi.y), tostring(wi.width), tostring(wi.height), tostring(wi.client_width), tostring(wi.client_height), tostring(wi.monitor),
                    tostring(mo and mo.x), tostring(mo and mo.y), tostring(mo and mo.width), tostring(mo and mo.height), tostring(wi.covering), tostring(wi.maximized)));
            end);
            local sz = WATCH.size and WATCH.size.mbp_x;
            msg(string.format('Screen: ImGui %sx%s (scale %s) | VanaCore UI %sx%s | window %sx%s | OmniUI uses %dx%d', tostring(ds and ds.x), tostring(ds and ds.y),
                tostring(fb and fb.x), tostring(u1), tostring(u2), tostring(wi.client_width), tostring(wi.client_height), W, H));
            msg(string.format('Resolution changes this session: %d (last %s) | Follow the resolution %s | noted size %sx%s', (C.RES and C.RES.n) or 0, tostring(C.RES and C.RES.last), tostring(cfg.res_follow ~= false), tostring(cfg.res_w), tostring(cfg.res_h)));
            msg(string.format('Macro bar: at %s,%s size %s x %s | Size of everything %s, bar size %s', tostring(cfg.mbp_x), tostring(cfg.mbp_y),
                tostring(sz and math.floor(sz[1])), tostring(sz and math.floor(sz[2])), tostring(cfg.scale), tostring(cfg.mbar_scale)));
            local tsz = (WATCH.calm and WATCH.calm['_tx']) or (WATCH.size and WATCH.size['_tx']);   -- (Hex link's target bar: where it thinks the head is, where it went)
            local hd, bp_ = C.TBB, C.TBP;
            local tw_ = C.TBW;
            if tw_ and os.clock() - tw_[5] < 1 then msg(string.format('Target bar window: at %d,%d - %d,%d from where it was asked (drawn where asked)', tw_[1], tw_[2], tw_[3], tw_[4])); end
            msg(string.format('Target bar: head %s,%s | bar %s,%s | box %s x %s | usual place %s,%s | mode %s',
                tostring(hd and math.floor(hd[1])), tostring(hd and math.floor(hd[2])), tostring(bp_ and math.floor(bp_[1])), tostring(bp_ and math.floor(bp_[2])),
                tostring(tsz and math.floor(tsz[1])), tostring(tsz and math.floor(tsz[2])), tostring(cfg.target_x), tostring(cfg.target_y), tostring(cfg.target_fx)));
            pcall(function()                                             -- (the same head by both ways of placing a point of the world on the screen: they should agree)
                local mm_ = AshitaCore:GetMemoryManager();
                local ti_ = mm_:GetTarget():GetTargetIndex(0) or 0;
                if ti_ == 0 then return; end
                local en_ = mm_:GetEntity();
                local px_, py_, pz_ = C.tpos(ti_, en_);
                if not px_ then return; end
                local th_ = C.tall(ti_, en_);
                local n1, n2 = C.w2s(px_, pz_ - th_, py_);
                local was_ = cfg.w2s_old;
                cfg.w2s_old = true;
                local o1, o2 = C.w2s(px_, pz_ - th_, py_);
                cfg.w2s_old = was_;
                msg(string.format('Head check: used %s,%s | old way %s,%s | VanaCore way %s', tostring(n1 and math.floor(n1)), tostring(n2 and math.floor(n2)), tostring(o1 and math.floor(o1)),
                    tostring(o2 and math.floor(o2)), (C.W2SN and was_ ~= true) and 'on' or 'off'));
            end);
            local function win_(k)                                   -- (a window: where it's kept and how big it measured - one bigger than the screen can't be moved)
                local s1, s2 = WATCH.size and WATCH.size[k .. '_x'], WATCH.calm and WATCH.calm[k .. '_x'];
                return string.format('%s,%s size %sx%s (settled %sx%s)', tostring(cfg[k .. '_x']), tostring(cfg[k .. '_y']), tostring(s1 and math.floor(s1[1])), tostring(s1 and math.floor(s1[2])),
                    tostring(s2 and math.floor(s2[1])), tostring(s2 and math.floor(s2[2])));
            end
            msg('Party: ' .. win_('party') .. ' | Alliance 1: ' .. win_('alliance') .. ' | Alliance 2: ' .. win_('ally2'));
            local mp_ = imgui.GetIO().MousePos;
            msg(string.format('Party: grow up %s, bottom %s, alliances anchored %s, locked %s, party size %s | mouse %s,%s (move it to the bottom right corner first)',
                tostring(cfg.party_up), tostring(cfg.party_bot), tostring(cfg.ally_anchor), tostring(cfg.locked), tostring(cfg.party_scale),
                tostring(mp_ and math.floor(mp_.x)), tostring(mp_ and math.floor(mp_.y))));
            msg(string.format('Chat: at %s,%s size %sx%s | combat log on %s joined %s | third chat %s joined %s | big %s | Follow the resolution %s', tostring(cfg.chat_x), tostring(cfg.chat_y),
                tostring(cfg.chat_w), tostring(cfg.chat_h), tostring(cfg.chat_split), tostring(cfg.chat_link), tostring(cfg.chat3), tostring(cfg.chat3_link), tostring(C.bigchat), tostring(cfg.res_follow ~= false)));
            pcall(function()                                         -- (the game's own chat windows: one still drawn is laid over YunaUI's chat where they
                local gw_ = {};                                      --  meet (game on top) - the chat looked gone at the bottom left, fine higher up - Crobat)
                for _, nm in ipairs(vana.gameui.windows() or {}) do
                    if tostring(nm):find('^log') then
                        local g_ = vana.gameui.window(nm);
                        if g_ then gw_[#gw_ + 1] = string.format('%s at %d,%d size %dx%d hidden %s', tostring(nm), math.floor(g_.x or 0), math.floor(g_.y or 0), math.floor(g_.w or 0), math.floor(g_.h or 0), tostring(g_.hidden)); end
                    end
                end
                local sc_ = C.SCARD;
                msg(string.format('Gear strip: show %s, joined to chats %s, under %s, at %s,%s | last drawn %s | showing %s', tostring(cfg.strip_show), tostring(C.sanc_on()),
                    tostring(cfg.strip_under), tostring(cfg.strip_x), tostring(cfg.strip_y), sc_ and string.format('%d,%d to %d,%d', math.floor(sc_[1]), math.floor(sc_[2]), math.floor(sc_[3]), math.floor(sc_[4])) or 'never', tostring(DOLL and DOLL.shown)));
                local dr_ = C.CHATR and C.CHATR[1];
                msg(string.format('Game chat: hide it %s, hidden by %s | %s | OmniUI chat drawn %s', tostring(cfg.hide_game_chat), tostring(vana.gameui.hidden('chat_log')),
                    (#gw_ > 0) and table.concat(gw_, ' ; ') or 'no game chat window up', dr_ and string.format('at %d,%d %.1fs ago', math.floor(dr_[1]), math.floor(dr_[2]), os.clock() - dr_[5]) or 'never'));
            end);
        end);
        if #out_ > 0 then pcall(C.dd_copy, out_); msg('Copied: paste it (Ctrl V) in Discord. Also saved as omniui-debug.txt in the OmniUI folder.'); end elseif sub == 'buffdebug' then BUFFS.dbg = not BUFFS.dbg; msg('Buff timer debug ' .. (BUFFS.dbg and 'on' or 'off')); elseif sub == 'mbdebug' then C.MB.dbg = not C.MB.dbg; msg('Macro bar debug ' .. (C.MB.dbg and 'on' or 'off')); elseif sub == 'lootmenu' then local t = {};
        for k in pairs(C.LOOT.menus) do t[#t + 1] = k; end
        msg('Menus seen with items in the pool: ' .. ((#t > 0) and table.concat(t, ', ') or 'none yet')); elseif sub == 'tallinfo' then local ok, err = pcall(function()
            local mm = AshitaCore:GetMemoryManager();
            local ent, tg = mm:GetEntity(), mm:GetTarget();
            local idx = tg:GetTargetIndex(0) or 0;
            if idx == 0 then msg('Tall info: target something first.'); return; end
            local ap = ent:GetActorPointer(idx);
            local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
            local a1, a2, a3 = tg:GetArrowPositionX(0), tg:GetArrowPositionY(0), tg:GetArrowPositionZ(0);
            local ms, hb = C.msize(idx, ent);
            local mh = 0;
            pcall(function() mh = ashita.memory.read_float(ashita.memory.read_uint32(ap + 0x70) + 0x204); end);
            msg(string.format('Tall info: %s at %.1f / %.1f / %.1f, arrow X %s Y %s Z %s, model height %.2f, hitbox %s, tall %.2f',
                tostring(ent:GetName(idx)), px, py, pz, tostring(a1), tostring(a2), tostring(a3), mh or 0, tostring(hb), C.tall(idx, ent)));
        end);
        if not ok then msg('Tall info failed: ' .. tostring(err)); end elseif sub == 'prof' then C.PROF, C.PROF_T, C.PROF_N, YUI_NSAVE = {}, os.clock(), 0, 0;
        msg('Measuring for 10 seconds - keep playing as usual (target something if that is when it slows down)...');
        ashita.tasks.once(10, function()
            local el = math.max(0.1, os.clock() - (C.PROF_T or os.clock()));
            local r = {};
            for k, v in pairs(C.PROF or {}) do r[#r + 1] = { k, v }; end
            table.sort(r, function(a_, b_) return a_[2] > b_[2]; end);
            local fps = (C.PROF_N or 0) / el;
            local out = string.format('FPS %.0f, saves %d. Per frame:', fps, YUI_NSAVE or 0);
            for q = 1, math.min(6, #r) do out = out .. string.format(' %s %.2fms', tostring(r[q][1]), r[q][2] / math.max(1, C.PROF_N or 1) * 1000); end
            C.PROF = nil;
            msg(out);
        end); elseif sub == 'mapinfo' then local ok, err = pcall(C.map_info);                           -- (always says something: the line, or why it couldn't)
        if not ok then msg('Map info failed: ' .. tostring(err)); end elseif sub == 'guide' and args[3] == 'close' then elseif sub == 'setup' or sub == 'guide' or sub == 'tour' or sub == 'install' or sub == 'installer' then C.OB.hud.fresh = true; cfg.omni_setup = false; cfg.os_step = 1; ui.open = false; elseif sub == 'sizes' then for k, sz in pairs(WATCH.size or {}) do msg(string.format('%s  x=%d  w=%d h=%d', k, tonumber(cfg[k]) or -1, sz[1], sz[2])); end elseif sub == 'lock' or sub == 'unlock' then cfg.locked = (sub == 'lock'); save(); msg(cfg.locked and 'Locked.' or 'Unlocked.'); elseif sub == 'reset' then settings.reset(); msg('Reset to default (reload the addon to move everything back).'); else msg('/omni  - open OmniUI   |   /omni edit   |   /omni icons   |   /omni setups   |   /omni guide   |   /omni lock | unlock   |   /omni chat home   |   /omni reset');
    end
end);

-- The AFK screen's on/off for /afk and /yui afk (its hooks are in the key, pad and command handlers above:
-- VanaCore keeps one handler per event)
function C.afk_toggle()
    if C.AFK.on then C.AFK.calm = 0; C.afk_stop(); else C.afk_start(true); end
end
