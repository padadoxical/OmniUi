-- omniheads.lua : bars and plates over heads, the game's own windows, macros and the sounds
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, ffi, JP, cfg, EDIT, save, msg, C, U4, DL, sized, unsized,
    tex, image, NEON, NEON2, text, glow_bar, lagged, BUFFS, draw_buffs, enemies, ENGAGED, is_party_id,
    index_of, FIGHT, target_index, tot_index, OUTLINE, cat_of, chat_col, is_combat = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)
-- BARS > YOUR BARS > Where: 'head' / 'both' - thin HP, MP and TP bars over your own head, no numbers. TP in three
-- pieces (1000 each), dim while filling, gold when full (a gold piece = a weapon skill ready), a flash each time one
-- fills. Low HP breathes. They follow you smoothly; hidden in cutscenes and under the big map.
C.HB = { x = nil, y = nil, hp = nil, mp = nil, tp = nil, segs = 0, flash = -9 };
function C.head_where()                                             -- (where your bars are: 'fixed', 'head' or 'both' - Hex link its own, Vex its own choice)
    return cfg.vex_head or 'fixed';                                   -- (Hex link: over your head unless BARS > Where says otherwise)
end
function C.head_bars_on()                                           -- (over your head: Hex link always; Vex when BARS > Where says so)
    local w = C.head_where();
    return w == 'head' or w == 'both';
end
function C.aggro()                                                   -- (a monster on you or your party: the enemy list's, alive and in sight)
    local A = C.AGG or { t = -9, on = false };
    C.AGG = A;
    if os.clock() - A.t < 0.25 then return A.on; end
    A.t, A.on = os.clock(), false;
    pcall(function()
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        for idx in pairs(ENGAGED) do
            local rf = ent:GetRenderFlags0(idx) or 0;
            if bit.band(rf, 0x200) == 0x200 and bit.band(rf, 0x4000) == 0 and (ent:GetHPPercent(idx) or 0) > 0
               and bit.band(ent:GetSpawnFlags(idx) or 0, 0x10) ~= 0 then A.on = true; return; end
        end
    end);
    return A.on;
end
function C.head_bars_show()                                          -- (on, and - BARS > Show - in a fight, or with aggro)
    if not C.head_bars_on() then return false; end
    local when = cfg.head_when or (cfg.head_fight == true and 'engaged') or 'always';
    if when == 'always' then return true; end
    if when == 'never' then return false; end                         -- (BARS > Show > Never: no HP / MP / TP over your head)
    local st = 0;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local me = mm:GetParty():GetMemberTargetIndex(0) or 0;
        if me ~= 0 then st = mm:GetEntity():GetStatus(me) or 0; end
    end);
    local on = st == 1 or (when == 'aggro' and C.aggro());
    local H = C.HB;
    if on then H.fight_t = os.clock(); return true; end
    return os.clock() - (H.fight_t or -99) < 3;                      -- (3 s after it ends: no flicker between monsters)
end
-- each race's height over the ground for the bars (yalms): Hume m/f, Elvaan m/f, Tarutaru m/f, Mithra, Galka
C.HB_RACE = { [1] = 2.25, [2] = 2.15, [3] = 2.45, [4] = 2.35, [5] = 1.35, [6] = 1.35, [7] = 2.1, [8] = 2.5 };
-- VanaCore's own setting [graphics] nameplates.hideown (/vana > Options > Nameplates > Hide own nameplate): on while the
-- bars are over your head (your name and stars would sit on them), put back as it was when they're not. Only where
-- VanaCore lets addons reach its settings (vana.config); otherwise BARS says where to turn it on by hand.
function C.vana_cfg()
    local v = rawget(_G, 'vana');
    if type(v) == 'table' and type(v.config) == 'table' and type(v.config.set) == 'function' and type(v.config.get) == 'function' then return v.config; end
    return nil;
end
-- CHAT > hide the game's chat / typing bar through VanaCore's own settings ([client] chat.hide, chat2.hide, input.hide):
-- set while the options are on, put back as they were when they're off. true when VanaCore does it (then YunaUI leaves
-- the game's windows alone: no memory written into them).
C.VCH_KEYS = { 'chat.hide', 'chat2.hide', 'input.hide' };
-- VanaCore's addon hide (vana.gameui): the game's own window not drawn while YunaUI draws its own, drawn again when
-- not; VanaCore shows it again by itself if YunaUI unloads. Asked only when it changes.
C.GUH = {};
function C.gameui()
    local v = rawget(_G, 'vana');
    local gu = type(v) == 'table' and v.gameui or nil;
    if type(gu) == 'table' and type(gu.hide) == 'function' and type(gu.show) == 'function' then return gu; end
    return nil;
end
function C.gu_set(gu, el, on)
    on = on and true or false;
    if C.GUH[el] == on then return; end
    if not on and C.GUH[el] == nil then C.GUH[el] = false; return; end   -- (never hidden by YunaUI: left alone, no "show" for a window it didn't hide)
    local ok = pcall(on and gu.hide or gu.show, el);
    if ok or not on then C.GUH[el] = on; end
end

C.FISH_ST = {                                                       -- [FISH] (entity animation / GetStatus: fishing states)
    [6] = true, [32] = true,                                       -- (legacy / NPC fishing)
    [38] = true, [39] = true, [40] = true, [41] = true, [42] = true, [43] = true,   -- (older ANIMATION_FISHING_*)
    [50] = true, [51] = true, [52] = true, [53] = true,            -- (fishing_start / fight 1-3: the stamina gauge)
    [56] = true, [57] = true, [58] = true, [59] = true, [60] = true, [61] = true, [62] = true,   -- (retail / new fishing: 57 = fish on the line)
};                                                                  -- (85 is a mount, not fishing - YunaUI head bars already treat it that way)
function C.fish_status()                                            -- [FISH] (entity GetStatus, and GetPlayer():GetStatus if it exists)
    local ent_st, ply_st, vc_st = 0, nil, nil;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local me = mm:GetParty():GetMemberTargetIndex(0) or 0;
        if me ~= 0 then ent_st = tonumber(mm:GetEntity():GetStatus(me)) or 0; end
        pcall(function() ply_st = tonumber(mm:GetPlayer():GetStatus()); end);
    end);
    pcall(function()
        local v = rawget(_G, 'vana');
        if v and v.game and type(v.game.self) == 'function' then
            local a = { v.game.self() };
            vc_st = tonumber(a[7]);                                  -- (vana.game.self: status is the 7th return)
        end
    end);
    local fish = C.FISH_ST[ent_st] or (ply_st ~= nil and C.FISH_ST[ply_st]) or (vc_st ~= nil and C.FISH_ST[vc_st]) or false;
    return fish, ent_st, ply_st, vc_st;
end
function C.fish_debug()                                             -- [FISH] (/yui fishdebug: status and party_list hide, for the fishing gauge)
    local fish, ent_st, ply_st, vc_st = C.fish_status();
    local opt = cfg.party_fish ~= false;
    local want_hide = (cfg.party and true or false) and not (opt and fish);
    local rec = C.GUH and C.GUH['party_list'];
    rec = (rec == nil) and 'nil' or tostring(rec);
    local hud = '-';
    pcall(function()
        local vc = C.vana_cfg();
        if vc then
            local v = vc.get('client', 'party.hide');
            if v ~= nil then hud = tostring(v); end
        end
    end);
    local who = '-';
    pcall(function()
        local gu = C.gameui();
        if gu and type(gu.hidden) == 'function' then
            who = tostring(gu.hidden('party_list') or '-');
        end
    end);
    local gw = '-';
    pcall(function()
        local v = rawget(_G, 'vana');
        if not (v and v.gameui and v.gameui.window) then return; end
        local w = v.gameui.window('gaugewin');
        if w then
            gw = string.format('x=%s y=%s hidden=%s drawn=%s', tostring(w.x), tostring(w.y), tostring(w.hidden), tostring(w.drawn));
        else
            gw = 'nil';
        end
    end);
    local function yn(v)
        local s = v and 'yes' or 'no';
        local J = rawget(_G, 'JP');                                  -- (Japanese comes through the usual JP.t / JP.fmt path; safe if JP is absent)
        if J and type(J.t) == 'function' then s = J.t(s); end
        return s;
    end
    local fmt = 'Fishing debug: entity %s, player %s, VanaCore %s, detected %s, hide requested %s, OmniUI hid-record %s, option %s, HUD party.hide %s, hidden() %s, gaugewin %s';
    local args = {
        tostring(ent_st), tostring(ply_st), tostring(vc_st),
        yn(fish), yn(want_hide), rec, yn(opt), hud, who, gw,
    };
    local text = string.format(fmt, unpack(args));
    local J = rawget(_G, 'JP');
    if J and type(J.fmt) == 'function' then text = J.fmt(fmt, unpack(args)); end
    msg(text);
end
function C.gu_sync()                                                 -- (the party / alliance lists, the Target window, the network window)
    if not C.GOTOP then                                              -- (the game's menus drawn over YunaUI's windows where they meet - the
        C.GOTOP = true; if C.GM then C.GM.reset_top(); end                                             --  player's [client] menus.ontop=0 turns it off; on again for Vekien's
        local want = true;                                           --  fix of a just-closed menu cutting the minimap)
        pcall(function() local vc = C.vana_cfg(); if vc then local x = vc.get('client', 'menus.ontop'); if x ~= nil and tostring(x) == '0' then want = false; end end end);
        pcall(function() local v = rawget(_G, 'vana'); if v and v.ui and v.ui.game_on_top then v.ui.game_on_top(want); end end);
    end
    local gu = C.gameui();
    if gu == nil then return; end
    C.gu_set(gu, 'network_window', false);                           -- (no longer hidden by YunaUI: VanaCore's HUD > Hide decides - hiding it here
                                                                     --  locked that switch, players couldn't bring the window back)
    local hide_party = cfg.party and true or false;               -- [FISH]
    if hide_party and cfg.party_fish ~= false then             -- [FISH] (show the game's party list again, so the stamina gauge can appear)
        local now_ = os.clock();                                     -- (asked 4 times a second, not every frame)
        if now_ - (C.FISH_AT or -9) > 0.25 then C.FISH_AT = now_; C.FISH_ON = C.fish_status() and true or false; end
        local fish_ = C.FISH_ON;
        if fish_ then hide_party = false; end                  -- [FISH] (56-62 retail / 38-43 older / 50-53 fight: not 85, which is a mount)
    end
    C.gu_set(gu, 'party_list', hide_party);                     -- [FISH]
    C.gu_set(gu, 'alliance_lists', cfg.alliance);
    C.gu_set(gu, 'target_window', cfg.target);
end
function C.vchat_sync()
    local gu = C.gameui();
    if gu then                                                       -- (VanaCore's addon hide: the chat log and chat line)
        if cfg.vch_prev and next(cfg.vch_prev) ~= nil then           -- (the settings the old way changed: as they were)
            local vc = C.vana_cfg();
            if vc then
                pcall(function()
                    for k, v in pairs(cfg.vch_prev) do vc.set('client', k, (v ~= '' and v ~= '0') and v or '0'); end
                end);
            end
            cfg.vch_prev = nil;
            pcall(save);
        end
        C.gu_set(gu, 'chat_log', cfg.chat and cfg.hide_game_chat);
        C.gu_set(gu, 'chat_input', cfg.chat and cfg.hide_game_input);   -- (only with CHAT > Hide the game's chat line: hidden this way it left a thin band with a line across the whole bottom of the screen)
        return true;
    end
    local vc = C.vana_cfg();
    if vc == nil then return false; end
    local now = os.clock();
    local want = { (cfg.chat and cfg.hide_game_chat) and true or false, (cfg.chat and cfg.hide_game_chat) and true or false, (cfg.chat and cfg.hide_game_input) and true or false };
    local key = tostring(want[1]) .. tostring(want[3]);
    if key == C.VCH_last then return true; end
    if C.VCH_at and now < C.VCH_at then return true; end
    C.VCH_at = now + 1;
    local ok = pcall(function()
        cfg.vch_prev = cfg.vch_prev or {};
        for i, k in ipairs(C.VCH_KEYS) do
            if want[i] then
                if cfg.vch_prev[k] == nil then local v = vc.get('client', k); cfg.vch_prev[k] = (v ~= nil) and tostring(v) or ''; end
                vc.set('client', k, '1');
            elseif cfg.vch_prev[k] ~= nil then                       -- (off: as it was before YunaUI set it)
                local v = cfg.vch_prev[k];
                vc.set('client', k, (v ~= '' and v ~= '0') and v or '0');
                cfg.vch_prev[k] = nil;
            end
        end
    end);
    if not ok then return false; end
    C.VCH_last = key;
    pcall(save);
    return true;
end
-- TARGET > YunaUI target arrow: VanaCore draws YunaUI's picture where the game's arrow was (one per mode); off or no
-- vana.gameui: the game's own. Set only when it changes.
function C.tarrow_redo()                                             -- (the arrow's picture asked for again 3 s and 10 s from now: at a login or
    local t = os.clock();                                            --  a zone VanaCore's target window may not be ready yet, and took the
    C.TAR_redo = { t + 3, t + 10 };                                  --  picture without showing it - the arrow was missing until toggled)
end
C.tarrow_redo();
-- A huge monster (a dragon): the game puts its arrow far over it, as high as it flies - YunaUI's arrow drawn lower
-- instead, by its head (the same height as the target bar's, C.thead), the game's hidden while it's targeted
function C.bigarrow()
    C.TBIG = nil;
    if cfg.tarrow == false then return; end
    local tg = AshitaCore:GetMemoryManager():GetTarget();
    local idx = tg and tg:GetTargetIndex(0) or 0;
    if idx ~= 0 and C.TGS and C.TGS[1] == idx and os.clock() - C.TGS[2] < 0.3 then C.TBIG = 'plate'; return; end   -- (a targeted stranger: YunaUI's bigger arrow over their name)
    if idx ~= 0 and C.plated and C.plated(idx) then C.TBIG = 'plate'; return; end   -- (BARS > Enemy plates: the game's arrow hidden - YunaUI's sits right under the plate)
    if idx == 0 or idx >= 0x400 then return; end                      -- (players and their pets: the game's)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local t = C.tall(idx, ent);
    if not t or t <= (C.BIGTEST or 4.5) then return; end
    local px, py, pz, obj = C.tpos(idx, ent);
    if px == nil or obj then return; end
    local cap = 4.5 + (t - 4.5) * 0.35;
    local sx, sy = C.w2s(px, pz - cap - 0.4, py);
    if not sx then return; end
    C.TBIG = idx;
    local _, H = C.screen();
    local u = (H or 1080) / 800;                                      -- (the game's interface units, in pixels)
    ;
    local w, h = 28 * u, 28 * u;
    local fg = imgui.GetForegroundDrawList();
    image(fg, tex('omni_target.png'), sx - w / 2, sy - h, sx + w / 2, sy, { 1, 1, 1, 1 });
end
function C.tarrow_sync()
    if C.TAR_redo and C.TAR_redo[1] and os.clock() >= C.TAR_redo[1] then table.remove(C.TAR_redo, 1); C.TAR_last = nil; end
    local v = rawget(_G, 'vana');
    local gu = type(v) == 'table' and v.gameui or nil;
    if type(gu) ~= 'table' or type(gu.image) ~= 'function' then return; end
    local want = (cfg.tarrow ~= false) and ('normal') or 'off';
    if want == 'hex' then                                            -- (Hex link: the white prism where the game's arrow goes, over whatever
        want = 'prism';                                              --  you target - a monster, a player, you, an NPC or object)
    end
    if want == 'normal' then want = 'vex'; end                       -- (Vex mode: the party cards' triangle, soft pink into your HP pink)
    if want ~= 'off' and C.TBIG then want = 'none'; end              -- (a huge monster: the game's arrow hidden - YunaUI draws it lower, C.bigarrow)
    -- (picking a target - Switch Target in a fight, <st>, <stal>: YunaUI's marker stays on your target, the game's blue
    --  cursor still shows the one you're picking - it used to hand the arrow back to the game then: the standard one showed)
    local jc = C.myjobcol and C.myjobcol();
    local tint = (want == 'prism') and '#FFFFFF' or '';              -- (the prism over you: white - over the red HP bar, gold read as orange)
    if want == C.TAR_last and tint == (C.TAR_tint or '') then return; end
    local was = C.TAR_last;
    C.TAR_last, C.TAR_tint = want, tint;
    if want == 'none' then pcall(gu.image, 'target_arrow'); pcall(gu.hide, 'target_arrow'); return; end
    if was == 'none' then pcall(gu.show, 'target_arrow'); end
    if want == 'prism' then                                          -- (Hex link, you on yourself: the gold prism, where the game puts its arrow)
        local ok_;
        local r_;
        if tint ~= '' then ok_, r_ = pcall(gu.image, 'target_arrow', 'images/tarrow_prism_white.png', { width = 23, height = 22, color = tint });   -- (your job's colour)
        else ok_, r_ = pcall(gu.image, 'target_arrow', 'images/tarrow_prism2.png', { width = 23, height = 22 }); end
        if not ok_ then C.TAR_last = nil; end                        -- (held by another addon: ours follows when it lets go - asked once)
        return;
    end
    if want == 'vex' then
        local ok_, r_ = pcall(gu.image, 'target_arrow', 'images/' .. OMNI_THEME.file('omni_target.png'), { width = 28, height = 28 });
        pcall(gu.image, 'sub_target_arrow', 'images/omni_subtarget.png', { width = 28, height = 28 });   -- (the one you are choosing: blue)
        if not ok_ then C.TAR_last = nil; end
        return;
    end
    pcall(gu.image, 'target_arrow'); pcall(gu.image, 'sub_target_arrow');   -- (the game's own arrows)
end
-- ACTION BARS: what a macro does, for its icon (images/mbicons/<kind>.png): from its first action line - a weapon
-- skill, a job ability, a pet command, a ranged attack, an item, or magic (healing, a song, ninjutsu, or another spell
-- with its element); multisend's "/mst Name /ja ..." looked through. Kept per macro text.
C.MB_KIND = {};
function C.mb_kind(id)
    local M = C.MB;
    local sig = M.names[id] or '';
    local K = C.MB_KIND[id];
    if K and K.sig == sig and os.clock() - K.at < 5 then return K.k, K.el; end
    local k, el = (sig == '') and 'empty' or 'cmd', nil;
    local rm = AshitaCore:GetResourceManager();
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_pline, id, l);
        if ok and type(ln) == 'string' and ln:match('%S') then
            local verb, rest = ln:match('^%s*/(%a+)%s*(.*)$');
            verb, rest = (verb or ''):lower(), rest or '';
            if verb == 'mst' or verb == 'ms' or verb == 'mss' then       -- (multisend: the command it sends)
                local v2, r2 = rest:match('/(%a+)%s*(.*)$');
                if v2 then verb, rest = v2:lower(), r2 or ''; end
            end
            local nm = rest:match('^"([^"]+)"') or (rest:gsub('%s*<[^>]*>.*$', ''):gsub('%s+$', ''));
            if verb == 'ws' or verb == 'weaponskill' then k = 'ws'; break;
            elseif verb == 'ja' or verb == 'jobability' then k = 'ja'; break;
            elseif verb == 'pet' then k = 'pet'; break;
            elseif verb == 'ra' or verb == 'range' or verb == 'shoot' then k = 'ranged'; break;
            elseif verb == 'item' then k = 'item'; break;
            elseif verb == 'song' or verb == 'sing' then k = 'song'; break;
            elseif verb == 'ni' or verb == 'ninjutsu' then k = 'ninja'; break;
            elseif verb == 'ma' or verb == 'magic' then
                k = 'spell';
                pcall(function()
                    local sp = rm:GetSpellByName(nm, 0);
                    if sp == nil then return; end
                    local sk = tonumber(sp.Skill) or 0;              -- (33 healing, 39 ninjutsu, 40 singing)
                    el = tonumber(sp.Element);
                    if sk == 40 then k = 'song'; elseif sk == 39 then k = 'ninja';
                    elseif sk == 33 or nm:match('^Cur') or nm:match('^Regen') or nm:match('^Raise') then k = 'heal'; end
                end);
                break;
            end
        end
    end
    C.MB_KIND[id] = { sig = sig, at = os.clock(), k = k, el = el };
    return k, el;
end
function C.mb_wsname(id)                                             -- (the weapon skill a macro uses, if any - read from its lines, kept while it's unchanged)
    local M = C.MB;
    M.wsn = M.wsn or {};
    local sig = M.names[id] or '';
    local c = M.wsn[id];
    if c and c.sig == sig and os.clock() - c.at < 5 then return c.nm; end
    local nm = nil;
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_pline, id, l);
        if ok and type(ln) == 'string' then
            local verb, rest = ln:match('^%s*/(%a+)%s+(.*)$');
            verb = (verb or ''):lower();
            if verb == 'mst' or verb == 'ms' or verb == 'mss' then local v2, r2 = (rest or ''):match('/(%a+)%s*(.*)$'); if v2 then verb, rest = v2:lower(), r2; end end
            if verb == 'ws' or verb == 'weaponskill' then
                nm = (rest:match('^"([^"]+)"') or rest:gsub('%s*<[^>]*>.*$', '')):gsub('^%s+', ''):gsub('%s+$', '');
                break;
            end
        end
    end
    M.wsn[id] = { sig = sig, at = os.clock(), nm = nm };
    return nm;
end
if JP.ws then pcall(JP.ws, FIGHT, C); end   -- [JP]
function C.mb_fight(now)                                             -- (what's open on your target now: { close = { ws lower -> { result, level } }, burst = { element -> true }, go })
    local M = C.MB;
    if M.fakesc and now - M.fakesc.ts < M.fakesc.dur then return M.fakesc; end
    local st = nil;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local idx = mm:GetTarget():GetTargetIndex(0) or 0;
        if idx ~= 0 then st = FIGHT.sc[mm:GetEntity():GetServerId(idx)]; end
    end);
    if not st then return nil; end
    local t = now - (st.ts or now);
    if t < 0 or t > (st.dur or 0) then return nil; end
    local out = { close = {}, burst = {}, go = t >= (st.wait or 0) };
    if not st.closed and cfg.show_fan ~= false then
        local ok, opts = pcall(FIGHT.options, st);
        if ok and type(opts) == 'table' then for _, o in ipairs(opts) do out.close[tostring(o[1]):lower()] = { o[2], o[3] }; end end
    end
    if st.chain then for _, e in ipairs(st.elems or {}) do out.burst[e] = true; end end
    return out;
end
-- a macro's recast: its first /ma (a spell) or /ja /pet (an ability) line, looked up once per macro text; the full
-- length is the first value seen (as the timers do); a pulse when it comes back
C.MB_CD = { what = {}, full = {}, was = {}, back = {} };
function C.mb_what(id)
    local K = C.MB_CD;
    local sig = C.MB.names[id] or '';
    local w = K.what[id];
    if w and w.sig == sig and os.clock() - w.at < 5 then return w; end
    w = { sig = sig, at = os.clock() };
    local rm = AshitaCore:GetResourceManager();
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_pline, id, l);
        if ok and type(ln) == 'string' then
            local verb, rest = ln:match('^%s*/(%a+)%s+(.*)$');
            verb = (verb or ''):lower();
            if (verb == 'ws' or verb == 'weaponskill') and not w.kind then w.ws = true; end   -- (a weapon skill: it glows at 1000 TP)
            if verb == 'ma' or verb == 'magic' or verb == 'ja' or verb == 'jobability' or verb == 'pet' or verb == 'ni' or verb == 'ninjutsu' or verb == 'song' then
                local nm = rest:match('^"([^"]+)"') or rest:gsub('%s*<[^>]*>.*$', ''):gsub('%s+%d+%s*$', '');
                nm = nm:gsub('^%s+', ''):gsub('%s+$', '');
                local kind, tid, el;
                if verb == 'ja' or verb == 'jobability' or verb == 'pet' then
                    local a = rm:GetAbilityByName(nm, 0);
                    if a then kind, tid = 'ja', a.RecastTimerId; end
                else
                    local sp = rm:GetSpellByName(nm, 0);
                    if sp then kind, tid, el = 'ma', sp.Index, tonumber(sp.Element); end
                end
                if kind then                                         -- (each one in the macro, once: Berserk and Warcry both)
                    w.acts = w.acts or {};
                    local dup = false;
                    for _, a_ in ipairs(w.acts) do if a_.kind == kind and a_.tid == tid then dup = true; end end
                    if not dup and #w.acts < 3 then w.acts[#w.acts + 1] = { kind = kind, tid = tid, nm = nm }; end
                    if not w.kind then w.kind, w.tid, w.elem = kind, tid, el; end
                end
            end
        end
    end
    K.what[id] = w;
    return w;
end
function C.mb_cds(row)                                               -- (k -> { f = 0..1 left, s = seconds, ready = 0..1 pulse })
    local out = {};
    local rc = AshitaCore:GetMemoryManager():GetRecast();
    local ab = {};
    for i = 0, 31 do local id = rc:GetAbilityTimerId(i); if id ~= 0 or i == 0 then ab[id] = rc:GetAbilityTimer(i) or 0; end end
    local K, now = C.MB_CD, os.clock();
    for k = 0, 9 do
        local id = (row - 1) * 10 + k;
        local w = C.mb_what(id);
        local list = {};
        for _, a_ in ipairs(w.acts or {}) do                         -- (each ability / spell of the macro: its own recast)
            local key = a_.kind .. a_.tid;
            local left = (a_.kind == 'ja') and (ab[a_.tid] or 0) or (rc:GetSpellTimer(a_.tid) or 0);
            local e;
            if left > 0 then
                if left > (K.full[key] or 0) then K.full[key] = left; end
                e = { f = math.min(1, left / K.full[key]), s = left / 60, nm = a_.nm };
            else
                if (K.was[key] or 0) > 0 then K.back[key] = now; end
                K.full[key] = nil;
                local q = 1 - (now - (K.back[key] or -99)) / 0.6;
                e = { f = 0, s = 0, ready = (q > 0) and q or nil, nm = a_.nm };
            end
            K.was[key] = left;
            list[#list + 1] = e;
        end
        if #list == 1 then
            local e = list[1];
            if e.f > 0 or e.ready then out[k] = e; end
        elseif #list > 1 then                                        -- (several: each shown with its own timer; the key itself never turns over)
            local rq;
            for _, e in ipairs(list) do if e.ready then rq = math.max(rq or 0, e.ready); end end
            out[k] = { f = 0, s = 0, ready = rq, list = list };
        end
    end
    return out;
end
function C.hideown_sync()
    local on = C.head_bars_show();                                   -- (Only in a fight: your name back while you're not engaged)
    if C.HB.own == on then return; end
    C.HB.own = on;
    local vc = C.vana_cfg();
    if vc == nil then return; end
    pcall(function()
        local lp = vc.get('omnilink_old', 'hideown.prev');               -- (how it was, as the old helper yunalink kept it: taken over)
        if lp ~= nil then
            if cfg.hideown_prev == nil then cfg.hideown_prev = tostring(lp); end
            vc.set('omnilink_old', 'hideown.prev', nil);
        end
        if on then
            if cfg.hideown_prev == nil then cfg.hideown_prev = tostring(vc.get('graphics', 'nameplates.hideown') or '0'); end
            vc.set('graphics', 'nameplates.hideown', '1');
        elseif cfg.head_when == 'never' and C.head_bars_on() then       -- (BARS > Show > Never: no bars over your head - VanaCore's own name there, always on)
            vc.set('graphics', 'nameplates.hideown', nil);
            cfg.hideown_prev = nil;
        elseif cfg.hideown_prev ~= nil then
            vc.set('graphics', 'nameplates.hideown', (cfg.hideown_prev ~= '0' and cfg.hideown_prev ~= '') and cfg.hideown_prev or nil);
            cfg.hideown_prev = nil;
        elseif not cfg.hideown_fix1 then                             -- (once: a name left hidden with no note of how it was - Normal mode
            vc.set('graphics', 'nameplates.hideown', nil);           --  has no bars over your head, so your name shows again)
        end
        if not on then cfg.hideown_fix1 = true; end
        pcall(save);
    end);
end
function C.head_bars()
    pcall(C.hideown_sync);                                           -- (your own name over your head: hidden while the bars are there)
    if not C.head_bars_on() or YUI_MAPCOVER or (YMAP and YMAP.big) then C.HB.x = nil; return; end
    if not C.head_bars_show() and not (EDIT and EDIT.on) then   -- (Only in a fight, not engaged: your name shows,
        C.HB.x, C.HB.seen = nil, -99;                                --  the bars come in with their entrance as you engage)
        return;
    end
    local ds = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ 0, 0 }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ ds.x, ds.y }, ImGuiCond_Always);
    local fl = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoInputs,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoBringToFrontOnFocus, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoScrollbar);
    if imgui.Begin('##yui_headbars', { true }, fl) then
        local ok, err = pcall(C.head_bars_);
        if not ok and YUI_ERRLOG then YUI_ERRLOG('headbars', err); end
    end
    imgui.End();
end
-- BARS > TP sound: an energy surge as your TP reaches 1000, 2000 and 3000 (sounds/tp1-3.wav, made for YunaUI) - each
-- one stronger. Played from memory by Windows (winmm PlaySound), at TP sound volume: the samples scaled once per volume.
C.SND = { last = 0, bufs = {}, raw = {}, keep = {} };
pcall(ffi.cdef, 'int __stdcall PlaySoundA(const char* pszSound, void* hmod, uint32_t fdwSound);');
function C.snd_play(name, volkey)                                  -- (volkey: the setting its volume comes from - TP sound volume if none)
    local S = C.SND;
    if S.winmm == nil then local ok, lib = pcall(ffi.load, 'winmm'); S.winmm = ok and lib or false; end
    if not S.winmm then return; end
    local vol = math.max(0, math.min(2.0, tonumber(cfg[volkey or 'tp_sound_vol']) or 0.6));
    if vol <= 0.001 then return; end
    local key = name .. '@' .. string.format('%.2f', vol);
    local buf = S.bufs[key];
    if buf == nil then
        local raw = S.raw[name];
        if raw == nil then
            local f = io.open(addon.path .. '/sounds/' .. name .. '.wav', 'rb');
            if not f then S.raw[name] = false; return; end
            raw = f:read('*a'); f:close();
            S.raw[name] = raw;
        end
        if not raw or #raw < 48 then return; end
        buf = ffi.new('uint8_t[?]', #raw);
        ffi.copy(buf, raw, #raw);
        local n = math.floor((#raw - 44) / 2);                       -- (16-bit samples after the 44-byte header)
        local smp = ffi.cast('int16_t*', buf + 44);
        for i = 0, n - 1 do
            local v = smp[i] * vol;
            if vol > 1 then                                          -- (louder than recorded: the peaks rounded off, not cut flat - no crackle)
                local a = (v < 0) and -v or v;
                if a > 22000 then a = 22000 + 10767 * (1 - math.exp(-(a - 22000) / 10767)); v = (v < 0) and -a or a; end
            end
            if v > 32767 then v = 32767; elseif v < -32768 then v = -32768; end
            smp[i] = v;
        end
        S.bufs[key] = buf;
    end
    S.keep[#S.keep + 1] = buf;                                       -- (kept alive while Windows plays it)
    if #S.keep > 4 then table.remove(S.keep, 1); end
    pcall(function() S.winmm.PlaySoundA(ffi.cast('const char*', buf), nil, 0x0001 + 0x0002 + 0x0004); end);   -- (async, no default beep, from memory)
end
-- an MP3 from sounds/, by Windows' MCI (winmm): opened once, played from its start, at volume key's setting (1 = as recorded)
pcall(ffi.cdef, 'uint32_t __stdcall mciSendStringA(const char* cmd, char* ret, uint32_t n, void* cb);');
-- Linux (Wine / Steam Proton): MCI opening an MP3 can freeze the game for good there (no codec for it) - the item sound
-- when you got loot hung a player's game at every drop. Those MP3s are left silent under Wine; the WAV sounds still play.
pcall(ffi.cdef, 'const char* wine_get_version(void);');
function C.is_wine()
    if C.WINE == nil then
        C.WINE = false;
        pcall(function() local n = ffi.load('ntdll'); C.WINE = n.wine_get_version ~= nil; end);   -- (only Wine's ntdll has it: Windows' throws)
    end
    return C.WINE;
end
function C.mp3_play(name, volkey)
    local S = C.SND;
    if C.is_wine() then return; end
    if S.winmm == nil then local ok, lib = pcall(ffi.load, 'winmm'); S.winmm = ok and lib or false; end
    if not S.winmm then return; end
    local vol = math.max(0, math.min(1.5, tonumber(cfg[volkey]) or 0.8));
    if vol <= 0.001 then return; end
    local al = 'yui_' .. name;
    S.mci = S.mci or {};
    pcall(function()
        if not S.mci[name] then
            local path = (addon.path .. '/sounds/' .. name .. '.mp3'):gsub('/', string.char(92));
            S.winmm.mciSendStringA('close ' .. al, nil, 0, nil);       -- (still open from before a reload: closed first, or opening it again fails and it stays silent)
            if S.winmm.mciSendStringA('open "' .. path .. '" type mpegvideo alias ' .. al, nil, 0, nil) ~= 0 then return; end
        end
        S.mci[name] = os.clock();                                    -- (when it last played: C.snd_tidy closes it once it's been quiet a while)
        S.winmm.mciSendStringA('setaudio ' .. al .. ' volume to ' .. math.floor(math.min(1000, vol * 1000 / 1.5)), nil, 0, nil);
        S.winmm.mciSendStringA('play ' .. al .. ' from 0', nil, 0, nil);
    end);
end
-- ACTION BARS > Voice: when a job ability you used comes off a recast of 30 s or more, a soft voice says it - "Berserk up"
-- (sounds\jav\<ability id>.mp3, Amy's voice made with Piper - tools\yunaui-voice\make_all.py). One at a time, in turn.
C.JAV = { used = {}, was = {}, full = {}, queue = {}, busy = 0 };
function C.jav_used(aid)                                            -- (you used this job ability: its recast's voice is its name)
    local a = AshitaCore:GetResourceManager():GetAbilityById(aid);
    if a and a.RecastTimerId then C.JAV.used[a.RecastTimerId] = aid; end
end
function C.jav_say(aid, preview)
    local S = C.SND;
    if C.is_wine() then return; end                                  -- (MCI's MP3 under Wine / Proton: it can freeze the game)
    if S.winmm == nil then local ok, lib = pcall(ffi.load, 'winmm'); S.winmm = ok and lib or false; end
    if not S.winmm then return; end
    local vol = math.max(0, math.min(1.5, tonumber(cfg.mb_voice_vol) or 0.8));
    if vol <= 0.001 then return; end
    local path = (addon.path .. '/sounds/' .. (preview or ('jav/' .. tostring(aid))) .. '.mp3'):gsub('/', string.char(92));   -- (preview: another file - a voice to try)
    pcall(function()
        S.winmm.mciSendStringA('close yui_jav', nil, 0, nil);
        if S.winmm.mciSendStringA('open "' .. path .. '" type mpegvideo alias yui_jav', nil, 0, nil) ~= 0 then return; end
        S.winmm.mciSendStringA('setaudio yui_jav volume to ' .. math.floor(math.min(1000, vol * 1000 / 1.5)), nil, 0, nil);
        S.winmm.mciSendStringA('play yui_jav from 0', nil, 0, nil);
        S.jav_at = os.clock();
    end);
end
-- The sound files stay open while a sound plays (Windows' MCI): left open for good, Windows kept them "in use" and a
-- player copying a new YunaUI over the folder couldn't replace them. Each one is closed after 8 quiet seconds, all on unload.
function C.snd_tidy(all)
    local S = C.SND;
    if not S.winmm then return; end
    local now = os.clock();
    if S.mci then
        for name, t in pairs(S.mci) do
            if all or now - t > 8 then pcall(function() S.winmm.mciSendStringA('close yui_' .. name, nil, 0, nil); end); S.mci[name] = nil; end
        end
    end
    if S.jav_at and (all or now - S.jav_at > 15) then
        pcall(function() S.winmm.mciSendStringA('close yui_jav', nil, 0, nil); end);
        S.jav_at = nil;
    end
end
function C.jav_tick()
    local J = C.JAV;
    local now = os.clock();
    if now >= (J.next or 0) then
        J.next = now + 0.2;
        local cur = {};
        pcall(function()
            local rc = AshitaCore:GetMemoryManager():GetRecast();
            for i = 0, 31 do
                local id, t = rc:GetAbilityTimerId(i), rc:GetAbilityTimer(i) or 0;
                if (id ~= 0 or i == 0) and t > 0 then cur[id] = t; end
            end
        end);
        for rid, t in pairs(cur) do if t > (J.full[rid] or 0) then J.full[rid] = t; end end
        for rid, t in pairs(J.was) do
            if t > 0 and not cur[rid] then                           -- (its recast just ended)
                if (J.full[rid] or 0) >= 30 * 60 and J.used[rid] and cfg.mb_voice ~= false then J.queue[#J.queue + 1] = J.used[rid]; end
                J.full[rid] = nil;
            end
        end
        J.was = cur;
    end
    if #J.queue > 0 and now >= J.busy then                           -- (one at a time)
        local aid = table.remove(J.queue, 1);
        C.jav_say(aid);
        J.busy = now + 1.6;
    end
end
-- SOUND ALERTS > You're stunned: Amy's voice (sounds/stunned.wav, made like the ability callouts) as Stun lands on you -
-- once per stun, not again within 2 s
function C.stun_sound()
    local S = C.SND;
    local now_ = os.clock();
    if now_ < (S.stun_next or 0) then return; end
    S.stun_next = now_ + 0.15;                                       -- (looked at a few times a second)
    local on = false;
    pcall(function()
        local b = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();
        for k = 0, 31 do if tonumber(b[k]) == 10 then on = true; break; end end
    end);
    if on and not S.stunned and cfg.stun_snd ~= false and now_ - (S.stun_t or -99) > 2 then
        S.stun_t = now_;
        C.snd_play('stunned', 'stun_vol');
    end
    S.stunned = on;
end
function C.tp_sound()
    local tp = 0;
    pcall(function() tp = AshitaCore:GetMemoryManager():GetParty():GetMemberTP(0) or 0; end);
    local tier = math.min(3, math.floor(tp / 1000));
    local S = C.SND;
    if not S.init then S.init = true; S.last = tier; return; end     -- (a reload with TP already up: no chime)
    if tier > S.last and cfg.tp_vex_snd ~= false then C.snd_play('tp_vex' .. tier, 'tp_vex_vol'); end   -- (Vex mode: a softer Surge, higher each 1000)
    S.last = tier;
end
function C.head_bars_()                                             -- (the bars themselves, inside that window)
    local mm = AshitaCore:GetMemoryManager();
    local party, ent = mm:GetParty(), mm:GetEntity();
    local me = party:GetMemberTargetIndex(0) or 0;
    if me == 0 or ent:GetRawEntity(me) == nil then C.HB.x = nil; return; end
    local okst, st_ = pcall(function() return ent:GetStatus(me); end);
    if okst and st_ == 4 then C.HB.x = nil; return; end               -- (in a cutscene)
    local ap = ent:GetActorPointer(me);
    if ap == nil or ap == 0 then return; end
    local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
    local race = 0;                                                  -- (how tall your character is: the bars just over its head, any race)
    pcall(function() race = ent:GetRace(me) or 0; end);
    if race == 0 then pcall(function() race = mm:GetPlayer():GetRace() or 0; end); end
    local tall = C.HB_RACE[race] or 2.45;
    local riding = okst and (st_ == 5 or st_ == 85);                 -- (on a chocobo or a mount: you sit about a yalm higher - eased, so it glides)
    C.HB.ride = (C.HB.ride or 0) + (((riding and 1) or 0) - (C.HB.ride or 0)) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 6);
    tall = tall + 1.05 * C.HB.ride;
    local sx, sy = C.w2s(px, pz - tall, py);                         -- (a little over the head, not on it)
    if sx == nil then C.HB.x = nil; return; end
    local SW, SH = C.screen();
    local sc = 0.85 * math.max(0.6, SH / 1080) * math.max(0.5, math.min(2.5, tonumber(cfg.head_bars_scale) or 1));   -- (0.85: a touch smaller at 1x)
    sy = sy - 24 * sc + (tonumber(cfg.head_bars_y) or 0) * sc;      -- (BARS > Head bars height: up or down from there)
    do                                                               -- (you target yourself: the game's arrow shows over your head - the bars
        local self_ = (target_index() or 0) == me;                   --  glide up out of its way, and back down after; Hex link: the prism's room)
        local dt_ = imgui.GetIO().DeltaTime or 0.016;
        C.HB.lift = (C.HB.lift or 0) + (((self_ and 1) or 0) - (C.HB.lift or 0)) * math.min(1, dt_ * 10);
        sy = sy - C.HB.lift * 22 * sc;
    end
    local dt = imgui.GetIO().DeltaTime or 0.016;
    local H = C.HB;
    if H.x == nil and os.clock() - (H.seen or -99) > 1.5 then H.t0 = os.clock(); end   -- (back after a while: the entrance plays)
    H.seen = os.clock();
    if H.x == nil or math.abs(sx - H.x) > 120 or math.abs(sy - H.y) > 120 then H.x, H.y = sx, sy;   -- (a jump: straight there)
    else local k = math.min(1, dt * 16); H.x, H.y = H.x + (sx - H.x) * k, H.y + (sy - H.y) * k; end
    local hpp = (party:GetMemberHPPercent(0) or 0) / 100;
    local mpp = (party:GetMemberMPPercent(0) or 0) / 100;
    local tp = party:GetMemberTP(0) or 0;
    if YUI_FAKE_TP then tp = YUI_FAKE_TP; end                        -- (the guide's slide: a pretend TP filling up)
    local e = math.min(1, dt * 8);                                   -- (the bars ease to their values - down quickly, up slower: a heal's light
    local eu = math.min(1, dt * 2.5);                                --  shows ahead and the bar catches up)
    H.hp = H.hp and (H.hp + (hpp - H.hp) * ((hpp > H.hp) and eu or e)) or hpp;
    H.mp = H.mp and (H.mp + (mpp - H.mp) * ((mpp > H.mp) and eu or e)) or mpp;
    local function trail(cur, kl, kc, kt)                            -- (what was just lost: held half a second, then it drains)
        if H[kl] == nil or cur >= H[kl] then H[kl], H[kc], H[kt] = cur, cur, os.clock(); return; end
        if cur < (H[kc] or cur) - 0.0001 then H[kt] = os.clock(); end
        H[kc] = cur;
        if os.clock() - (H[kt] or 0) > 0.5 then H[kl] = math.max(cur, H[kl] - dt * 0.35); end
    end
    trail(hpp, 'hl', 'hlc', 'hlt');
    trail(mpp, 'ml', 'mlc', 'mlt');
    H.tp = H.tp and (H.tp + (tp - H.tp) * math.min(1, dt * 12)) or tp;
    local segs = math.floor(tp / 1000);
    local now = os.clock();
    if segs > H.segs then H.flash = now; end                         -- (a piece just filled: a flash)
    H.segs = segs;
    -- two thin straight bars, HP over MP, and the TP as three dots under them (a little bigger than the bars are thick)
    local dl = imgui.GetBackgroundDrawList();
    local W = math.floor(110 * sc);
    ;                            -- (Hex link: the bars right over the head, the numbers mirrored to their left)
    local x0, y0 = math.floor(H.x - W / 2 - ((H.colw or 0) / 2)), math.floor(H.y);   -- (bars and numbers together centred over the head:
                                                                     --  the numbers' width from the frame before)
    local function bar(y, h, v, c1, c2, bx, bw, al, ex)              -- (bx, bw, al: where and how wide it is now, how see-through - the entrance)
        bx, bw, al = bx or x0, bw or W, al or 1;                     -- (ex: Hex link's life - lag, lead)
        if al >= 0.999 then                                          -- (Vex: the party plates' glowing bars with a black edge - landed, not the entrance's trail)
            glow_bar(dl, bx, y, bw, h, v, ex and ex.lag or nil, c1, c2, (ex and ex.seed) or 0, 'none');   -- (no moving effect over your head)
            DL.R(dl, bx - 1.5, y - 1.5, bx + bw + 1.5, y + h + 1.5, U4(0, 0, 0, 0.90), h / 2 + 1.5, C.rall, 1.4);
            return;
        end
        DL.RF(dl, bx - 1, y - 1, bx + bw + 1, y + h + 1, U4(0, 0, 0, 0.55 * al), (h + 2) / 2);   -- (a dark track)
        local fw = bw * math.max(0, math.min(1, v));
        if fw >= 1 then
            local r = math.min(h / 2, fw / 2);
            DL.RF(dl, bx, y, bx + math.min(fw, h), y + h, U4(c1[1], c1[2], c1[3], al), r);
            DL.RF(dl, bx + fw - math.min(fw, h), y, bx + fw, y + h, U4(c2[1], c2[2], c2[3], al), r);
            if fw > h then
                pcall(function() DL.RFM(dl, bx + r, y, bx + fw - r, y + h, U4(c1[1], c1[2], c1[3], al), U4(c2[1], c2[2], c2[3], al), U4(c2[1], c2[2], c2[3], al), U4(c1[1], c1[2], c1[3], al)); end);
            end
        end
    end
    local hc = (type(YUI_HP_COL) == 'table' and type(YUI_HP_COL[1]) == 'table') and YUI_HP_COL or { { 0.95, 0.45, 0.06 }, { 0.86, 0.24, 0.86 } };
    do                                                               -- (BARS > HP colour by job: your own job's)
        local jc;
        jc = C.myjobcol();
        if jc then hc = jc; end
        H.heat = nil;
    end
    local h1, h2 = hc[1], hc[2];
    if hpp < 0.5 and hpp > 0 then                                    -- (low HP: it breathes, faster as it gets lower)
        local bb = 0.5 + 0.5 * math.sin(now * (4 + (0.5 - hpp) * 10));
        h1 = { h1[1] + (1 - h1[1]) * bb * 0.5, h1[2] + (1 - h1[2]) * bb * 0.5, h1[3] + (1 - h1[3]) * bb * 0.5 };
    end
    local hh, mh, g = math.max(4, math.floor(6 * sc + 0.5)), math.max(3, math.floor(5 * sc + 0.5)), math.max(3, math.floor(4 * sc + 0.5));
    H.rx, H.my, H.seen_t, H.top, H.sc = x0 + W, y0 + (hh + g + mh) / 2, os.clock(), y0, sc;
    local cw_ = H.colw or 0;                                         -- (the whole thing - numbers, bars, TP - for the guide's box)
    H.rect = { x0 - (0) - 4, y0 - 6, W + cw_ + 8, hh + g + mh + 8 * sc + 2 * math.max(4, 5 * sc) * 1.5 + 12 };   -- (their right end, middle, top and size: Hex link sits beside them)
    -- The entrance (about a second and a half): the pieces arrive one after the other - the HP bar slides in from the left
    -- and settles, then the MP bar from the right, then the TP dots pop out, then HP, MP and TP attach beside them; a light
    -- runs along each bar as it lands
    local ae = now - (H.t0 or -99);
    local intro = ae < 1.6;
    local function clamp01(v) return math.max(0, math.min(1, v)); end
    H.pw = 0;                                                        -- (Vex: no plate - the bars on their own, as the user asked)
    local function back(u) u = u - 1; return 1 + 2.70158 * u ^ 3 + 1.70158 * u ^ 2; end   -- (eases in, overshooting a touch)
    local uh = intro and clamp01(ae / 0.30) or 1;
    local um = intro and clamp01((ae - 0.3) / 0.30) or 1;
    local function slide(u, t1, y, h, v, c1, c2, dir, ex)            -- (from 80 px out, overshooting a touch: a fading trail behind it, a flash as it lands)
        if u <= 0 then return; end
        if u < 1 then
            for k = 2, 1, -1 do
                local gu = clamp01(u - 0.14 * k);
                bar(y, h, v, c1, c2, x0 + (1 - back(gu)) * 80 * sc * dir, W, u * 0.24 / k);
            end
        end
        bar(y, h, v, c1, c2, x0 + (1 - back(u)) * 80 * sc * dir, W, u, ex);
        local la = intro and clamp01(1 - (ae - t1) / 0.30) or 0;     -- (landed: a light round it, opening out and fading)
        if u >= 1 and la > 0 then
            local gw = (1 - la) * 5 * sc;
            DL.RF(dl, x0 - 2 - gw, y - 2 - gw, x0 + W + 2 + gw, y + h + 2 + gw, U4(c1[1], c1[2], c1[3], 0.35 * la), (h + 4) / 2 + gw);
            DL.RF(dl, x0, y, x0 + W, y + h, U4(1, 1, 1, 0.45 * la * la), h / 2);
        end
    end
    slide(uh, 0.30, y0, hh, H.hp, h1, h2, -1, { lag = H.hl, lead = hpp });
    local mc_ = (type(YUI_MP_COL) == 'table') and YUI_MP_COL or C.MPCOL;
    mc_ = { C.mpb1 or C.mp, C.mpb2 or C.mp2 };   -- (Vex: the party plates' MP)
    slide(um, 0.60, y0 + hh + g, mh, H.mp, mc_[1], mc_[2], 1, { lag = H.ml, lead = mpp });
    local function sweep(y, h, t0, v)                                -- a light running along one bar once, inside its filled part only (clear of its round ends)
        local q = (ae - t0) / 0.42;
        if not intro or q <= 0 or q >= 1 then return; end
        local bw = 18 * sc;
        local bx = x0 - bw + q * (W + bw * 2);
        local in0, in1 = x0 + h / 2, x0 + W * math.max(0, math.min(1, v)) - h / 2;
        if math.min(in1, bx + bw) <= math.max(in0, bx - bw) then return; end
        C.clip(dl, { in0, y }, { in1, y + h }, true);
        pcall(function()
            local c0, c1 = U4(1, 1, 1, 0), U4(1, 1, 1, 0.6);
            DL.RFM(dl, bx - bw, y, bx, y + h, c0, c1, c1, c0);
            DL.RFM(dl, bx, y, bx + bw, y + h, c1, c0, c0, c1);
        end);
        dl:PopClipRect();
    end
    sweep(y0, hh, 0.28, H.hp);
    sweep(y0 + hh + g, mh, 0.58, H.mp);
    local na = 1;
    do                                                               -- BARS > Head bars numbers: the HP / MP at the end of each bar - when they
        local mode = cfg.head_nums or 'always';
        if mode == 'inside' then mode = 'off'; end                   -- (the old "inside the bars" choice: gone)
        if mode == 'off' then H.colw = 0; end                        -- (their room is kept while they're faded or still coming in, so the bars
                                                                     --  never shift sideways when they show)                      --  change (shown 3 s, then they fade), always, or never
        if mode ~= 'off' then
            local hpv, mpv = party:GetMemberHP(0) or 0, party:GetMemberMP(0) or 0;
            if H.hpv ~= hpv then H.hpv, H.ht = hpv, (H.hpv ~= nil) and now or -99; end
            if H.mpv ~= mpv then H.mpv, H.mt = mpv, (H.mpv ~= nil) and now or -99; end
            if H.tpv ~= tp then H.tpv, H.tt = tp, (H.tpv ~= nil) and now or -99; end
            local function alpha(t) if mode == 'always' then return 1; end return math.max(0, math.min(1, 1 - (now - (t or -99) - 2.5) / 0.6)); end
            local pushed = sized('chat', 11 * sc / 0.85);
            local th_ = imgui.GetTextLineHeight();
            local a = math.max(alpha(H.ht), alpha(H.mt), alpha(H.tt)) * na;            -- (right of the bars: "| HP  1306" over "| MP  745" - a little bar in each one's
            do                                                       --  colour, the label, the number right-aligned; no box, a thin dark outline)
                local hs, ms, ts = tostring(hpv), tostring(mpv), tostring(tp);
                local lw = math.max(tonumber((imgui.CalcTextSize('HP'))) or 0, tonumber((imgui.CalcTextSize('MP'))) or 0, tonumber((imgui.CalcTextSize('TP'))) or 0);
                local nw = math.max(tonumber((imgui.CalcTextSize(hs))) or 0, tonumber((imgui.CalcTextSize(ms))) or 0, tonumber((imgui.CalcTextSize(ts))) or 0, tonumber((imgui.CalcTextSize('0000'))) or 0);
                local rowh = th_ * 1.1;
                local pw = math.max(2, 2.2 * sc);                    -- (the little bar before each label)
                local lg = math.max(3, 4 * sc);
                local fw_ = pw + lg + lw + 10 * sc + nw;
                local fx = math.floor((x0 + W + 8 * sc + (H.pw or 0)));
                H.colw = 8 * sc + fw_ + (H.pw or 0);
                local my = y0 + (hh + g + mh) / 2;
                local function otext(px_, py_, col, str, oa)
                    for _, o in ipairs(OUTLINE) do DL.T(dl, px_ + o[1], py_ + o[2], U4(0, 0, 0, 0.9 * (oa or a)), str); end   -- (the chat's full outline)
                    DL.T(dl, px_, py_, col, str);
                end
                local rowk = 0;
                local function row(lbl, str, cy_, lc)
                    local rk = rowk; rowk = rowk + 1;                -- (the entrance: each line slides in from the right after the one before and
                    local ra = intro and clamp01((ae - (0.95 + 0.08 * rk)) / 0.22) or 1;   --  attaches, a flash on its little bar as it lands)
                    if ra <= 0 then return; end
                    local q = 1 - (1 - ra) ^ 3;
                    local ra_ = a * q;
                    local fx = fx + (1) * (1 - q) * 22 * sc;   -- (slides in from the outer side)
                    local mc = cy_ - th_ * 0.14;                     -- (the capitals sit a little above the line's middle: the bar lines up with them)
                    local bx_ = fx;      -- (the little bar: on the bars' side)
                    DL.RF(dl, bx_ - 1, mc - th_ * 0.34 - 1, bx_ + pw + 1, mc + th_ * 0.34 + 1, U4(0, 0, 0, 0.7 * ra_), pw / 2 + 1);
                    DL.RF(dl, bx_, mc - th_ * 0.34, bx_ + pw, mc + th_ * 0.34, U4(lc[1], lc[2], lc[3], ra_), pw / 2);
                    local land = intro and clamp01(1 - (ae - (0.95 + 0.08 * rk + 0.22)) / 0.25) or 0;
                    if ra >= 1 and land > 0 then DL.CF(dl, bx_ + pw / 2, mc, (3 + 4 * (1 - land)) * sc, U4(lc[1], lc[2], lc[3], 0.5 * land * a), 14); end
                    local w_ = tonumber((imgui.CalcTextSize(str))) or 0;
                    otext(fx + pw + lg, cy_ - th_ / 2, U4(lc[1], lc[2], lc[3], ra_), lbl, ra_);
                        otext(fx + fw_ - w_, cy_ - th_ / 2, U4(0.95, 0.95, 0.97, ra_), str, ra_);
                end
                local tpy = y0 + hh + mh + g + 8 * sc + math.max(4, 5 * sc) + th_ * 0.14;   -- (TP on the dots' line; MP and HP evenly above it)
                tpy = y0 + hh + g + mh + g + mh / 2 + th_ * 0.14 + rowh * 0.35;   -- (Vex: by the TP bar)
                row('HP', hs, tpy - rowh * 2, (C.myjobcol and C.myjobcol() and { 1, 1, 1 }) or (false) or (hc and hc[1]) or { 0.95, 0.50, 0.76 });   -- (Vex: the label in your HP bar's colour)
                row('MP', ms, tpy - rowh, { 0.62, 0.58, 1.00 });
                if tp > 0 then row('TP', ts, tpy, { 1.0, 0.83, 0.42 }); end
            end
            unsized(pushed);
        end
    end
    -- TP: an outline while empty, a dim dot growing in it while it fills, gold when full (a weapon skill ready), a ring
    -- of light opening from one as it fills
    local fl = math.max(0, 1 - (now - H.flash) / 0.7);
    local ut = intro and clamp01((ae - 0.62) / 0.28) or 1;        --  a mark at 1000 and 2000, a light as each one fills)
        if ut <= 0 then return; end
        local tw = math.floor(W * 0.55);
        local tx = math.floor(x0 + (W - tw) / 2);
        local ty = y0 + hh + g + mh + g;
        local th = mh;
        local t1, t2 = { 1.00, 0.95, 0.74 }, { 0.95, 0.76, 0.34 };
        if ut >= 1 then
            glow_bar(dl, tx, ty, tw, th, math.min(1, H.tp / 3000), nil, t1, t2, 11, 'none');
            DL.R(dl, tx - 1.5, ty - 1.5, tx + tw + 1.5, ty + th + 1.5, U4(0, 0, 0, 0.90), th / 2 + 1.5, C.rall, 1.4);
        else
            DL.RF(dl, tx, ty, tx + tw, ty + th, U4(t2[1], t2[2], t2[3], 0.6 * ut), th / 2);
        end
        for k = 1, 2 do                                              -- (the 1000 / 2000 marks)
            local mx = math.floor(tx + tw * k / 3);
            DL.L(dl, mx, ty, mx, ty + th, U4(0, 0, 0, 0.75 * ut), math.max(1, sc));
        end
        if fl > 0 then
            local gw = (1 - fl) * 5 * sc;
            DL.RF(dl, tx - 2 - gw, ty - 2 - gw, tx + tw + 2 + gw, ty + th + 2 + gw, U4(1, 0.92, 0.65, 0.35 * fl), (th + 4) / 2 + gw);
        end
        return;
end
-- BARS > Party bars over heads (the gold mode): everyone in your party and alliance - trusts too - gets an HP bar and a
-- thin MP bar just under the name the game writes over their head, as your own bars: the same look and colours (Gold or
-- Void red, the HP warnings as the party list's). Only members you can see, within 30 yalms: a big alliance never crowds
-- the screen. The bars ease to their values, as yours.
C.MB2 = {};
C.MB_RACE = { [3] = 0.15, [7] = -0.15, [8] = 0.18 };                                        -- (per race: the name's height against C.HB_RACE - Mithra's name sits lower)
function C.member_bars_on() return cfg.member_bars == true; end   -- (both modes: Hex link gold, Vex its own round glowing bars)
function C.member_bars()
    local mbo, mpo = C.member_bars_on(), C.mob_plates_on and C.mob_plates_on();
    C.NP_T0 = C.NP_T0 or os.clock();                                 -- (names shown for the first moment after loading: the game draws them, their heights are measured)
    local npok_ = os.clock() - C.NP_T0 > 0.7;
    pcall(C.mp_names, npok_ and mpo and not YUI_MAPCOVER and not (YMAP and YMAP.big));
    pcall(C.np_hide, 'hideplayers', false);                          -- (players keep their own names: VanaCore's nameplates ignore hideplayers, so hiding gave
                                                                     --  party members two names - until VanaCore has a hide-party/alliance-names option)   -- (friend plates on every player: their names go inside)
    do                                                               -- (party / alliance players with a plate: VanaCore's own name off, it's inside the plate
        local h_ = npok_ and mbo and not YUI_MAPCOVER and not (YMAP and YMAP.big);   --  - VanaCore's hideparty / hidealliance; strangers keep theirs)
        pcall(C.np_hide, 'hideparty', h_);
        pcall(C.np_hide, 'hidealliance', h_ and cfg.member_bars_who ~= 'party');
    end
    pcall(C.np_hide, 'hidetrusts', npok_ and mbo and not YUI_MAPCOVER and not (YMAP and YMAP.big));   -- (trusts always have a plate: their names go inside too)   -- (plates drawn: the monsters' own names off - VanaCore's setting; else back)
    if not (mbo or mpo) or YUI_MAPCOVER or (YMAP and YMAP.big) then return; end
    local ds = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ 0, 0 }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ ds.x, ds.y }, ImGuiCond_Always);
    local fl = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoInputs,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoBringToFrontOnFocus, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoScrollbar);
    if imgui.Begin('##yui_memberbars', { true }, fl) then
        C.MBR = {};                                                   -- (this frame's plates: the friends' step aside from the enemies' and each other's)
        if mpo then                                                   -- (the enemies' plates first: the party's bars over them)
            local ok2, err2 = pcall(C.mob_plates_);
            if not ok2 and YUI_ERRLOG then YUI_ERRLOG('mobplates', err2); end
        end
        if mbo then
            local ok, err = pcall(C.member_bars_);
            if not ok and YUI_ERRLOG then YUI_ERRLOG('memberbars', err); end
        end
    end
    imgui.End();
end
function C.mb_place(x1, y1, x2, y2)                                  -- (a friend plate landing on one already drawn this frame: moved up over it - two
    local R = C.MBR or {};                                           --  people in the same spot each keep a readable plate)
    C.MBR = R;
    local dy = 0;
    for _ = 1, 4 do
        local moved = false;
        for _, r in ipairs(R) do
            local ox = math.min(x2, r[3]) - math.max(x1, r[1]);
            if ox > (x2 - x1) * 0.35 and y1 - dy < r[4] and y2 - dy > r[2] then dy = dy + (y2 - dy - r[2]) + 2; moved = true; end
        end
        if not moved then break; end
    end
    R[#R + 1] = { x1, y1 - dy, x2, y2 - dy };
    return dy;
end
function C.member_bars_()
    local mm = AshitaCore:GetMemoryManager();
    local party, ent = mm:GetParty(), mm:GetEntity();
    local me = party:GetMemberTargetIndex(0) or 0;
    if me == 0 or ent:GetRawEntity(me) == nil then return; end
    local okst, st_ = pcall(function() return ent:GetStatus(me); end);
    if okst and st_ == 4 then return; end                             -- (in a cutscene)
    local myzone = party:GetMemberZone(0) or 0;
    local myx, myy = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
    local SW, SH = C.screen();
    local base = 0.85 * math.max(0.6, SH / 1080) * math.max(0.5, math.min(2.5, tonumber(cfg.member_bars_scale) or 1));
    local dl = imgui.GetBackgroundDrawList();
    local dt = imgui.GetIO().DeltaTime or 0.016;
    local now = os.clock();
    local seen = {};
    local list, inp = {}, {};
    local last_ = (cfg.member_bars_who == 'party') and 5 or 17;       -- (BARS > Party bars for: your party only, or your alliance too)
    for i = 1, last_ do                                               -- (your party and alliance, trusts too: HP and MP)
        if (party:GetMemberIsActive(i) or 0) ~= 0 and (party:GetMemberZone(i) or 0) == myzone then
            local idx = party:GetMemberTargetIndex(i) or 0;
            if idx > 0 and idx ~= me then
                inp[idx] = true;
                list[#list + 1] = { idx = idx, key = party:GetMemberName(i) or tostring(idx), hpp = (party:GetMemberHPPercent(i) or 0) / 100, mpp = (party:GetMemberMPPercent(i) or 0) / 100,
                    grp = (i <= 5) and 'party' or 'ally', pl = bit.band(ent:GetSpawnFlags(idx) or 0, 0x01) ~= 0, nm = party:GetMemberName(i) };
            end
        end
    end
    if cfg.target == false then                                       -- (TARGET > Show off: a player outside your party you target gets a plate as a
        local t_ = 0;                                                 --  friend's - name, HP % and bar - with YunaUI's arrow over it; the game's name hidden)
        pcall(function() t_ = mm:GetTarget():GetTargetIndex(0) or 0; end);
        if t_ >= 0x400 and t_ < 0x700 and t_ ~= me and not inp[t_] and ent:GetRawEntity(t_) ~= nil and bit.band(ent:GetSpawnFlags(t_) or 0, 0x1) ~= 0 then
            list[#list + 1] = { idx = t_, key = 't' .. t_, hpp = (ent:GetHPPercent(t_) or 0) / 100, grp = 'other', pl = true, tg = true, nm = ent:GetName(t_) or '' };
        end
    end
    for _, it in ipairs(list) do it.d2 = 0; pcall(function() it.d2 = ent:GetDistance(it.idx) or 0; end); end
    table.sort(list, function(a_, b_) return (a_.d2 or 0) > (b_.d2 or 0); end)   -- (the farthest first: the nearest plates on top)
    local tgi_ = 0;
    pcall(function() tgi_ = mm:GetTarget():GetTargetIndex(0) or 0; end);
    for _, it in ipairs(list) do
        local idx = it.idx;
        if ent:GetRawEntity(idx) ~= nil then
            local rf = ent:GetRenderFlags0(idx) or 0;
            local vis = bit.band(rf, 0x200) == 0x200 and bit.band(rf, 0x4000) == 0;
            local ex, ey = ent:GetLocalPositionX(idx) or 0, ent:GetLocalPositionY(idx) or 0;
            local dist = math.sqrt((ex - myx) ^ 2 + (ey - myy) ^ 2);
            local ap = ent:GetActorPointer(idx);
            if vis and dist <= 30 and ap ~= nil and ap ~= 0 then
                local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
                local race = 0;
                pcall(function() race = ent:GetRace(idx) or 0; end);
                local tall = (C.HB_RACE[race] or 2.45) + (C.MB_RACE[race] or 0);   -- (where the game puts that race's name: a Mithra's lower than the head bars' height)
                if not C.HB_RACE[race] then                           -- (a trust with a monster's model - Abenzio: its own height, as an enemy plate's
                    local okh_, ph_ = pcall(C.plate_h, idx, ent);     --  - the game's name height for that model, else its hitbox)
                    if okh_ and tonumber(ph_) then tall = ph_ + 0.26; end
                    local ve_ = nil; pcall(function() ve_ = vana.game.entity(idx); end);
                    local hb_ = ve_ and tonumber(ve_.hitbox_size) or nil;
                    if hb_ and hb_ > 1.0 and hb_ <= 2.0 then tall = math.max(tall, hb_ * ((hb_ > 1.4) and 1.62 or 1.48) + 0.26); end   -- (a person-sized trust - ArkE, Prishe: a touch taller than its hitbox says)
                    local mk_ = 'm' .. tostring(ent:GetLookHair(idx) or 0);   -- (best: where the game draws that model's name - measured the moment it's shown,
                    local nh_ = C.MNH[mk_] or (type(cfg.mob_nh) == 'table' and tonumber(cfg.mob_nh[mk_])) or nil;   --  kept per model, as the monsters')
                    if nh_ == nil and ve_ and tonumber(ve_.name_bottom) then
                        local _, fy_ = C.w2s(px, pz, py);
                        local _, fy1_ = C.w2s(px, pz - 1, py);
                        if fy_ and fy1_ and fy_ - fy1_ > 4 then
                            local h_ = (fy_ - tonumber(ve_.name_bottom)) / (fy_ - fy1_);
                            if h_ > 0.2 and h_ < 15 then nh_ = h_; C.MNH[mk_] = h_; pcall(C.mnh_keep, mk_, h_); end
                        end
                    end
                    if nh_ then tall = nh_ + 0.26; end
                end
                local mst = 0;
                pcall(function() mst = ent:GetStatus(idx) or 0; end);
                if mst == 5 or mst == 85 then tall = tall + 1.05; end   -- (on a chocobo or a mount)
                local drop = tonumber(YUI_MB_DROP) or 0.45;           -- (yalms under the name's height: between the name and the head)
                local sx, sy = C.w2s(px, pz - (tall - drop), py);     -- (in the world, a little under the game's name - over the head at any camera angle)
                if sx then
                    local _, sy1 = C.w2s(px, pz - (tall - drop) - 1, py);    -- (how big a yalm is on the screen there: the camera far, or them far -
                    local ppy = sy1 and (sy - sy1) or 70;            --  the bars as small as the game's name gets, never far under it)
                    local sc = base * math.max(0.3, math.min(1.2, ppy / 70));
                    sy = sy + (tonumber(cfg.member_bars_y) or 0) * sc;   -- (the bars' foot at that point)
                    local key = it.key;
                    seen[key] = true;
                    local S = C.MB2[key] or {};
                    C.MB2[key] = S;
                    local hpp, mpp = it.hpp, it.mpp;
                    local e, eu = math.min(1, dt * 8), math.min(1, dt * 2.5);
                    S.hp = S.hp and (S.hp + (hpp - S.hp) * ((hpp > S.hp) and eu or e)) or hpp;
                    if mpp then S.mp = S.mp and (S.mp + (mpp - S.mp) * ((mpp > S.mp) and eu or e)) or mpp; end
                    if S.hl == nil or hpp >= S.hl then S.hl, S.ht = hpp, now; elseif now - (S.ht or 0) > 0.5 then S.hl = math.max(hpp, S.hl - dt * 0.35); end
                    local W = math.floor(80 * sc * math.max(0.4, math.min(3, tonumber(cfg.member_bars_w) or 1)));   -- (BARS > Party bars width)
                    local th_ = math.max(0.4, math.min(3, tonumber(cfg.member_bars_th) or 1));   -- (BARS > Party bars thickness)
                    local hh, mh, g = math.max(2, math.floor(5 * sc * th_ + 0.5)), math.max(2, math.floor(3.5 * sc * th_ + 0.5)), math.max(2, math.floor(3 * sc + 0.5));
                    local wmp = cfg.member_bars_mp ~= false and mpp ~= nil;   -- (BARS > Party bars: MP - off, or a player outside your party: the HP bar alone)
                    if not wmp then mh, g = 0, 0; end
                    local x0, y0 = math.floor(sx - W / 2), math.floor(sy - (hh + g + mh));
                    local nx_, ntop_, nbot_ = nil, nil, nil;           -- (where the game really drew the name - VanaCore 0.8.224+: follows hats, hoods, mounts;
                    pcall(function()                                   --  nil while the name isn't drawn: then the race-based guess below)
                        local en = vana.game.entity(idx);
                        if en and en.name_bottom then nx_, ntop_, nbot_ = en.name_x, en.name_top, en.name_bottom;
                        elseif vana.world.name_at then nx_, ntop_, nbot_ = vana.world.name_at(idx); end
                    end);
                    local _, nby = C.w2s(px, pz - (tall - 0.26), py);   -- (the foot of the game's name by the race guess - placed in the world every frame,
                    if nbot_ and nby and ppy > 4 and S.lsx and math.abs(sx - S.lsx) < 1.5 and math.abs(nby - (S.lsy or nby)) < 1.5 then
                        local dz = (nby - nbot_) / ppy;                  --  so it never trails the camera; the game's real name (drawn a moment ago) only
                        S.dz = S.dz and (S.dz + (dz - S.dz) * 0.25) or dz;   --  measures, while the camera is still, how much higher that name sits -
                        S.nh = (nbot_ - (ntop_ or nbot_)) / ppy;         --  a hat, a hood, a mount - in yalms: kept, and added to the height)
                    end
                    S.lsx, S.lsy = sx, nby;
                    if S.dz and nby then
                        local _, ny2 = C.w2s(px, pz - (tall - 0.26 + S.dz), py);
                        if ny2 then
                            nby = ny2;
                            y0 = math.floor(nby + math.max(2, (S.nh or 0.3) * ppy * 0.12) + (tonumber(cfg.member_bars_y) or 0) * sc);
                            if y0 < nby then y0 = math.floor(nby); end
                        end
                    elseif nby then
                        y0 = math.floor(nby + (tonumber(cfg.member_bars_y) or 0) * sc);
                        if y0 < nby then y0 = math.floor(nby); end
                    end
                    local _, hty = C.w2s(px, pz - (tall - 0.50), py);   -- (the top of the head: the bars never on it - too little room, a
                    if not S.dz and hty and y0 + hh + g + mh > hty then   --  Tarutaru's: the bars thinner to fit between the name and the head - the guess only)
                        local room = math.max(5, hty - y0);
                        local k_ = room / (hh + g + mh);
                        hh, g, mh = math.max(2, math.floor(hh * k_)), math.max(wmp and 1 or 0, math.floor(g * k_)), math.max(wmp and 2 or 0, math.floor(mh * k_));
                    end
                    do local al = (hpp <= 0) and 0.55 or 1;          --  a thin white edge, a top line in the group's colour - mint party, blue alliance)
                        local c1, c2 = { 0.72, 1.00, 0.74 }, { 0.22, 0.80, 0.46 };   -- (a friend: green - pink is an enemy's; BARS > Party bars HP colour)
                        if cfg.mb_hpcol_vex == 'purple' then c1, c2 = C.hp or NEON2, C.hp2 or NEON;
                        elseif cfg.mb_hpcol_vex == 'white' then c1, c2 = { 1.0, 1.0, 1.0 }, { 0.80, 0.82, 0.88 }; end
                        if hpp < 0.75 and hpp > 0 then               -- (as the party cards: yellow under 75%, orange under 50%, red under 25%)
                            local wa_, wb_ = C.hpheatN({ inzone = true }, hpp);
                            if wa_ and cfg.card_low ~= false then c1, c2 = wa_, wb_; end
                        end
                        if al < 1 then c1, c2 = { c1[1] * al, c1[2] * al, c1[3] * al }, { c2[1] * al, c2[2] * al, c2[3] * al }; end   -- (knocked out: dimmed)
                        local hv = math.max(3, hh);
                        local mv = wmp and math.max(2, mh) or 0;
                        local nk_ = it.pl and C.NPH.hideplayers or C.NPH.hidetrusts;   -- (its name hidden - by us, or the player's own setting: drawn inside, with the HP %)
                        local inner = it.pl or (nk_ and (nk_.mine or nk_.own)) and true or false;   -- (players: always their name inside, VanaCore's own names left on)
                        local acc = (it.grp == 'party') and { 0.50, 0.88, 0.75 } or ((it.grp == 'ally') and { 0.50, 0.72, 1.00 }) or nil;
                        local px_, py_ = math.floor(6 * sc), math.floor(4 * sc);
                        local pushed, lh, nh_ = false, 0, 0;
                        if inner then
                            pushed = sized('chat', 13 * sc); lh = imgui.GetTextLineHeight(); nh_ = lh + 2 * sc;
                            local fs9_ = C.FS or 1;                      -- (never narrower than a short name and its HP %: they never run into each other)
                            imgui.SetWindowFontScale(fs9_ * 0.85);
                            local pw9_ = tonumber((imgui.CalcTextSize('100%'))) or 30;
                            imgui.SetWindowFontScale(fs9_);
                            local mw9_ = math.floor(pw9_ + (tonumber((imgui.CalcTextSize('Wwwwww'))) or 60) + 8 * sc);
                            if W < mw9_ then x0 = math.floor(x0 - (mw9_ - W) / 2); W = mw9_; end
                        end
                        if inner then y0 = math.floor(y0 - (hv + (wmp and (g + mv) or 0) + py_)); end   -- (its name inside: the whole plate over where the name stood, its foot
                        local bx1, bx2 = x0 - px_, x0 + W + px_;                                         --  at the name's foot - never down on the head)
                        local by1 = y0 - py_ - nh_;
                        local by2 = y0 + hv + (wmp and (g + mv) or 0) + py_;
                        local dy_ = C.mb_place(bx1, by1, bx2, by2);
                        if dy_ > 0 then y0 = y0 - dy_; by1, by2 = by1 - dy_, by2 - dy_; end it.by1 = by1;
                        local oth = it.grp == 'other';
                        local rr_ = 6 * sc;
                        local ont_ = idx == tgi_;                      -- (your target: a bright white edge, a soft line inside, the glass stronger)
                        DL.RF(dl, bx1, by1, bx2, by2, U4(0.029, 0.067, 0.127, (ont_ and 0.70 or (oth and 0.34 or 0.40)) * al), rr_);
                        if ont_ then
                            DL.R(dl, bx1 - 1, by1 - 1, bx2 + 1, by2 + 1, U4(1, 1, 1, 0.95 * al), rr_ + 1, C.rall, 1.8);
                            DL.R(dl, bx1 + 2, by1 + 2, bx2 - 2, by2 - 2, U4(1, 1, 1, 0.25 * al), rr_ - 2, C.rall, 1.0);
                        else
                            DL.R(dl, bx1, by1, bx2, by2, U4(1, 1, 1, (oth and 0.18 or 0.24) * al), rr_, C.rall, 1.0);
                        end
                        if acc then DL.RF(dl, bx1 + rr_, by1, bx2 - rr_, by1 + math.max(1, math.floor(1.5 * sc)), U4(acc[1], acc[2], acc[3], 0.95 * al)); end
                        if inner then
                            local pct_ = string.format('%d%%', math.floor(hpp * 100 + 0.5));
                            local fs0 = C.FS or 1;
                            imgui.SetWindowFontScale(fs0 * 0.85);
                            local pw_ = imgui.CalcTextSize(pct_);
                            local plh_ = imgui.GetTextLineHeight();
                            imgui.SetWindowFontScale(fs0);
                            local nm_ = it.nm or '';
                            local room_ = W - pw_ - 6 * sc;
                            local n0_ = nm_;
                            while #nm_ > 3 and imgui.CalcTextSize(nm_) > room_ do nm_ = nm_:sub(1, #nm_ - 1); end
                            if nm_ ~= n0_ then nm_ = nm_:sub(1, #nm_ - 1) .. '..'; end
                            local ty_ = by1 + py_ * 0.7;
                            text(dl, x0, ty_, nm_, oth and { 0.88, 0.88, 0.90, al } or { 1, 1, 1, al });
                            imgui.SetWindowFontScale(fs0 * 0.85);
                            text(dl, x0 + W - pw_, ty_ + (lh - plh_), pct_, (hpp < 0.25 and hpp > 0) and { 1, 0.70, 0.70, al } or { 0.90, 0.89, 0.94, al });
                            imgui.SetWindowFontScale(fs0);
                            unsized(pushed);
                        end
                        glow_bar(dl, x0, y0, W, hv, S.hp, S.hl, c1, c2, (idx % 97) * 0.37, 'flow');
                        DL.R(dl, x0 - 1.5, y0 - 1.5, x0 + W + 1.5, y0 + hv + 1.5, U4(0, 0, 0, 0.90 * al), hv / 2 + 1.5, C.rall, 1.4);   -- (a black edge: readable on any ground)
                        if wmp then
                            glow_bar(dl, x0, y0 + hv + g, W, mv, S.mp, nil, C.mpb1 or C.mp, C.mpb2 or C.mp2, (idx % 97) * 0.37 + 30, 'flow');
                            DL.R(dl, x0 - 1.5, y0 + hv + g - 1.5, x0 + W + 1.5, y0 + hv + g + mv + 1.5, U4(0, 0, 0, 0.90 * al), mv / 2 + 1.5, C.rall, 1.4);
                        end end                                              -- (Hex link's gold bars)
                    if it.tg then pcall(C.tg_mark, dl, idx, sx, sc, it.by1 or y0); end   -- (the stranger you target: the arrow over its plate)
                end
            end
        end
    end
    for k in pairs(C.MB2) do if not seen[k] then C.MB2[k] = nil; end end
end
-- Vex mode: a plate over each monster you and your party fight (and your target): dark glass with a pink-violet contour,
-- its name, its HP bar with the percent, and the debuffs seen landing on it under that (BARS > Enemy plates over heads)
C.MP3 = {};                                                          -- (per monster: its plate's state)
C.MNH = {};                                                          -- (per model: how high the game draws its name, in yalms - measured once)
function C.mob_plates_on() return cfg.mob_plates == true; end      -- (both modes - in Hex link your target keeps its own target bar, the rest get small Hex bars)
function C.plated(idx) return C.mob_plates_on() and idx ~= nil and C.MP3[idx] ~= nil and C.MP3[idx].drawn ~= nil and os.clock() - C.MP3[idx].drawn < 0.3; end   -- (a plate over it now)
C.NODL = setmetatable({}, { __index = function() return function() end; end });   -- (a draw list that draws nothing)
function C.plate_h(idx, ent)                                         -- (where its plate sits, in yalms over its feet: where the game puts its name, else
    local hz = C.model_h(idx, ent);                                  --  from its real size - the hitbox VanaCore reports, never the target bar's
    if hz then return hz; end                                        --  2-yalm least: a Mandragora is 0.8 yalms, its plate right over it)
    local _, hb = C.msize(idx, ent);
    if not (hb and hb > 0.05 and hb < 40) then
        pcall(function() local e = vana.game.entity(idx); hb = e and tonumber(e.hitbox_size); end);
    end
    if not (hb and hb > 0.05 and hb < 40) then return C.tall(idx, ent); end
    local h = math.max(0.6, 1.3 * hb);                               -- (a Goblin's name: 1.29 x its hitbox; a Mandragora's 1.02 - flat)
    if C.flat(idx, ent) then h = math.min(h, math.max(0.6, hb * 1.03)); end   -- (wide but low: a crab's hitbox is wide, not tall)
    return h;
end
function C.tg_mark(dl, idx, sx, sc, top)                            -- (a targeted player outside your party: YunaUI's arrow over their plate, bigger
    C.TGS = { idx, os.clock() };                                     --  than the game's - the game's own arrow and name hidden meanwhile: C.bigarrow, C.hide_tname)
    if cfg.tarrow == false then return; end
    ;
    local aw_, ah_ = math.floor((27) * sc), math.floor((18) * sc);
    local tip = top - 5 * sc + math.sin(os.clock() * 3.2) * 2.5 * sc;
    image(dl, tex('omni_target.png'), sx - aw_ / 2, tip - ah_, sx + aw_ / 2, tip, { 1, 1, 1, 1 });
end
C.NPH = {};                                                          -- (VanaCore's [graphics] nameplates.hide* we turned on: put back as they were)
function C.np_hide(key, on)                                          -- (key: 'hidemonsters' / 'hideplayers' - set only if the player hadn't already,
    if cfg.mob_plates_ini == true then                               --  and only ours turned back off)
        if type(cfg.np_mine) ~= 'table' then cfg.np_mine = {}; end
        cfg.np_mine.hidemonsters = true; cfg.mob_plates_ini = nil;
    end
    local st = C.NPH[key];
    if st == nil then st = { mine = type(cfg.np_mine) == 'table' and cfg.np_mine[key] == true }; C.NPH[key] = st; end
    local ck = 'nameplates.' .. key;
    if on and not st.mine then
        if st.own then return; end
        local cur = tostring(vana.config.get('graphics', ck, '0') or '0');
        if cur == '1' or cur == 'true' then st.own = true; return; end   -- (their own setting: left alone)
        vana.config.set('graphics', ck, '1'); vana.config.reload();
        st.mine = true;
        if type(cfg.np_mine) ~= 'table' then cfg.np_mine = {}; end
        cfg.np_mine[key] = true; save();
    elseif not on and st.mine then
        vana.config.set('graphics', ck, '0'); vana.config.reload();
        st.mine = false;
        if type(cfg.np_mine) == 'table' then cfg.np_mine[key] = nil; end
        save();
    end
    if not on then st.own = nil; end
end
function C.mp_names(on) C.np_hide('hidemonsters', on); end           -- (the monsters' own names off while the enemy plates show them)
function C.mnh_keep(k, h)                                            -- (a family's name height, kept for next time: its plate right where its name was)
    if type(cfg.mob_nh) ~= 'table' then cfg.mob_nh = {}; end
    if tonumber(cfg.mob_nh[k]) then return; end
    cfg.mob_nh[k] = math.floor(h * 100 + 0.5) / 100;
    save();
end
function C.mpn_all_off() pcall(C.np_hide, 'hidemonsters', false); pcall(C.np_hide, 'hideplayers', false); pcall(C.np_hide, 'hidetrusts', false); pcall(C.np_hide, 'hideparty', false); pcall(C.np_hide, 'hidealliance', false); end               -- (YunaUI unloading: the monsters' names back)
function C.mob_plates_()
    local mm = AshitaCore:GetMemoryManager();
    local party, ent = mm:GetParty(), mm:GetEntity();
    local me = party:GetMemberTargetIndex(0) or 0;
    if me == 0 or ent:GetRawEntity(me) == nil then return; end
    local okst, st_ = pcall(function() return ent:GetStatus(me); end);
    if okst and st_ == 4 then return; end                             -- (in a cutscene)
    local myx, myy = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
    local SW, SH = C.screen();
    local base = 0.85 * math.max(0.6, SH / 1080) * math.max(0.5, math.min(2.5, tonumber(cfg.mob_plates_scale) or 1));
    local dl = imgui.GetBackgroundDrawList();
    local dt = imgui.GetIO().DeltaTime or 0.016;
    local tidx = 0;
    pcall(function() tidx = mm:GetTarget():GetTargetIndex(0) or 0; end);
    local want = {};
    local function mob_(i)                                            -- (a monster: the zone's own, or one spawned later - a Domain Invasion boss sits at
        if ent:GetRawEntity(i) == nil then return false; end          --  0x700 and up; players 0x400-0x6FF never)
        local f = ent:GetSpawnFlags(i) or 0;
        return bit.band(f, 0x10) ~= 0 and bit.band(f, 0x01) == 0;
    end
    for idx = 1, 0x8FF do                                             -- (every monster near you: always, targeted or not - your target last, on top)
        if (idx < 0x400 or idx >= 0x700) and idx ~= tidx and mob_(idx) then want[#want + 1] = idx; end
    end
    if tidx > 0 and (tidx < 0x400 or tidx >= 0x700) and mob_(tidx) then want[#want + 1] = tidx; end
    local seen = {};
    local tpl_ = tidx > 0 and (tidx < 0x400 or tidx >= 0x700) and mob_(tidx);   -- (a monster targeted: every other plate faded right down - in a big pull your target stands out)
    for _, idx in ipairs(want) do
        YUI_ADIM = (tpl_ and idx ~= tidx) and 0.50 or nil;
        local ok_ = pcall(function()
            if ent:GetRawEntity(idx) == nil or is_party_id(ent:GetServerId(idx)) then return; end
            local hpp = (ent:GetHPPercent(idx) or 0) / 100;
            if hpp <= 0 then return; end
            local rf = ent:GetRenderFlags0(idx) or 0;
            if not (bit.band(rf, 0x200) == 0x200 and bit.band(rf, 0x4000) == 0) then return; end
            local ex, ey = ent:GetLocalPositionX(idx) or 0, ent:GetLocalPositionY(idx) or 0;
            if idx ~= tidx and math.sqrt((ex - myx) ^ 2 + (ey - myy) ^ 2) > 30 then return; end   -- (your target: its plate at any distance - never the old target bar)
            local px, py, pz, obj = C.tpos(idx, ent);
            if px == nil then return; end
            local S = C.MP3[idx] or {};
            C.MP3[idx] = S;
            seen[idx] = true;
            S.t0 = S.t0 or os.clock();
            local sid_ = 'm' .. tostring(ent:GetLookHair(idx) or 0);   -- (its model: every monster of a family the same height)
            local nh_ = C.MNH[sid_] or (type(cfg.mob_nh) == 'table' and tonumber(cfg.mob_nh[sid_])) or nil;                                  -- (how high the game drew its name, in yalms: measured from VanaCore's
            if nh_ == nil then                                        --  name_bottom before the name is hidden - the plate goes right there)
                pcall(function()
                    local e = vana.game.entity(idx);
                    local nb = e and tonumber(e.name_bottom);
                    if not nb then return; end
                    local _, fy = C.w2s(px, pz, py);
                    local _, fy1 = C.w2s(px, pz - 1, py);
                    if fy and fy1 and fy - fy1 > 4 then
                        local h = (fy - nb) / (fy - fy1);
                        if h > 0.2 and h < 15 then nh_ = h; C.MNH[sid_] = h; C.mnh_keep(sid_, h); end
                    end
                end);
            end
            local th_ = nh_ or (obj and 0.8) or C.plate_h(idx, ent);
            if th_ > 4.5 then th_ = 4.5 + (th_ - 4.5) * 0.35; end     -- (a huge monster: the plate by its body, not far over its head)
            local hx, hy = C.w2s(px, pz - th_, py);                   -- (where its name was, placed in the world every frame)
            if not hx then return; end
            local _, hy1 = C.w2s(px, pz - th_ - 1, py);
            local ppy = hy1 and (hy - hy1) or 70;                     -- (a yalm on the screen there)
            local sc = base * math.max(0.45, math.min(1.2, ppy / 70));
            local by = hy - ((idx == tidx) and 20 or 0) * sc + (tonumber(cfg.mob_plates_y) or 0) * sc;   -- (the plate's foot where the name's foot was - your target's over the game's arrow)
            S.hp = S.hp and (S.hp + (hpp - S.hp) * math.min(1, dt * 8)) or hpp;
            -- what goes in it
            local W = math.floor(120 * sc * math.max(0.5, math.min(3, tonumber(cfg.mob_plates_w) or 1)));
            local bh = math.max(3, math.floor(4 * sc + 0.5));
            local pad = math.floor(7 * sc);
            local ids, left = {}, {};
            if cfg.mob_plates_debuffs ~= false then
                local d, now = enemies[ent:GetServerId(idx)], os.clock();
                if d then for st, exp in pairs(d) do if exp > now then ids[#ids + 1] = st; left[st] = exp - now; end end end
                table.sort(ids);
            end
            local isz = math.floor(18 * sc * math.max(0.6, math.min(2.5, tonumber(cfg.target_buff_scale) or tonumber(cfg.buff_scale) or 1)));   -- (TARGET > Buffs / debuffs size)
            local span_ = W + 8 * sc + pad * 2;                      -- (the row as wide as the plate; up to three rows - more debuffs than fit: smaller icons, never dropped)
            local per = math.max(1, math.floor((span_ + 2) / (isz + 2)));
            if #ids > per * 3 then per = math.ceil(#ids / 3); isz = math.max(8, math.floor((span_ + 2) / per) - 2); end
            local drows = (#ids > 0) and math.ceil(#ids / per) or 0;
            local tk_ = math.max(0.5, math.min(1.6, tonumber(cfg.buff_timer_scale) or 1));   -- (TARGET > Debuff timer size - kept under its icon's width, so the times never run together)
            local dh = drows * (isz + 2 + math.floor(isz * 0.55 * tk_));
            local pushed = sized('chat', 15 * sc);
            local lh = imgui.GetTextLineHeight();
            local nm = C.mob_name(ent:GetName(idx) or '') or '';
            local pct = string.format('%d%%', math.floor(hpp * 100 + 0.5));
            local pw = imgui.CalcTextSize(pct);
            local tot_, totw_, toth_ = nil, 0, 0;                      -- (your target: who it's after, small, on the name's line over the HP % - the name
            if idx == tidx and cfg.subtarget then                       --  makes room for it)
                pcall(function()
                    local ti = tot_index(idx);
                    if not ti or ti == 0 or ent:GetRawEntity(ti) == nil then return; end
                    local tn = C.mob_name(ent:GetName(ti) or '') or '';
                    if tn == '' then return; end
                    local fs0 = C.FS or 1;
                    imgui.SetWindowFontScale(fs0 * 0.72);
                    local room = (W + pw + 8 * sc) * 0.45;
                    local tn0 = tn;
                    while #tn > 3 and imgui.CalcTextSize(tn) > room do tn = tn:sub(1, #tn - 1); end
                    if tn ~= tn0 then tn = tn:sub(1, #tn - 1) .. '..'; end
                    totw_, toth_ = imgui.CalcTextSize(tn);
                    imgui.SetWindowFontScale(fs0);
                    tot_ = tn;
                end);
            end
            local nroom_ = tot_ and (W + pw + 8 * sc - totw_ - math.floor(toth_ * 0.8) - 12 * sc) or W;
            local nm0 = nm;
            while #nm > 3 and imgui.CalcTextSize(nm) > nroom_ do nm = nm:sub(1, #nm - 1); end
            if nm ~= nm0 then nm = nm:sub(1, #nm - 1) .. '..'; end
            local infw_ = 0;                                          -- (your target: its Monster info sitting on the plate's top edge, a tab on the border)
            if idx == tidx then
                pcall(function() infw_ = tonumber(C.mob_info(dl, 0, 0, lh, idx, ent:GetName(idx), 1, sc, 'measure')) or 0; end);
            end
            local H = pad + lh + 3 * sc + bh + pad * 0.8;
            local srv_ = ent:GetServerId(idx) or 0;                   -- (what it's casting or readying: a strip hung under the plate)
            S.sid = srv_;
            local cst_ = FIGHT.casts and FIGHT.casts[srv_] or nil;
            if cst_ then
                local nw_ = os.clock();
                if (cst_.broke and nw_ - cst_.broke > 1.0) or nw_ - cst_.t0 > (cst_.dur or 0) + 2.0 then cst_ = nil; end
            end
            local csh_ = cst_ and math.floor(lh * 0.72 + 9 * sc) or 0;
            local pb = by - ((drows > 0) and (dh + 4 * sc) or 0) - csh_;   -- (the plate's foot: the cast strip, then the debuffs hang under it, outside)
            local x0 = math.floor(hx - (W + pw + 8 * sc) / 2);
            local y0 = math.floor(pb - H);
            local x1, y1 = x0 - pad, y0;
            local x2, y2 = x0 + W + pw + 8 * sc + pad, math.floor(pb);
            local on = idx == tidx;
            ;                      -- (Hex link: square, a gold edge, the HP bar a hexagon in the claim's colour)
            local rr = 6 * sc;
            local ca, cb = { 1.0, 0.42, 0.72 }, { 0.86, 0.24, 0.86 };   -- (an enemy's: always pink to violet - never your HP colour, green is a friend's)
            for k = 1, 3 do DL.RF(dl, x1 - k, y1 - k + 1, x2 + k, y2 + k + 1, U4(0, 0, 0, 0.10 - k * 0.025), rr + k); end   -- (a soft shadow)
            DL.RF(dl, x1, y1, x2, y2, U4(0.029, 0.067, 0.127, on and 0.80 or 0.66), rr);
            DL.RFM(dl, x1 + 1, y1 + 1, x2 - 1, y1 + (y2 - y1) * 0.45, U4(1, 1, 1, 0.05), U4(1, 1, 1, 0.05), U4(1, 1, 1, 0), U4(1, 1, 1, 0));   -- (the glass's light at its top)
            DL.R(dl, x1, y1, x2, y2, U4(ca[1], ca[2], ca[3], on and 0.95 or 0.55), rr, C.rall, on and 1.6 or 1.1);
            if on then DL.R(dl, x1 + 2, y1 + 2, x2 - 2, y2 - 2, U4(1, 1, 1, 0.22), rr - 2, C.rall, 1); end
            DL.RFM(dl, x1 + rr, y1, x2 - rr, y1 + math.max(1, math.floor(1.5 * sc)), U4(ca[1], ca[2], ca[3], 0.95), U4(cb[1], cb[2], cb[3], 0.95), U4(cb[1], cb[2], cb[3], 0.95), U4(ca[1], ca[2], ca[3], 0.95));
            -- its name, then the HP bar with the percent at its end
            if on then                                                -- (your target, on the plate's top edge: the lock-on padlock, its level and aggro; its
                local iy_ = math.floor(y1 - lh * 0.92);               --  distance at the right end, past the edge)
                local ix_ = x0;
                if cfg.target_lock ~= false and C.locked_on and C.locked_on() then
                    local isz_ = math.floor(lh * 0.80);
                    local A2 = (NEON2 or { 1.0, 0.42, 0.72 });
                    local iy2_ = iy_ + (lh - isz_) / 2 + lh * 0.08;   -- (level with the info's icons)
                    pcall(function() image(dl, C.tex_at('panel/lock.png', isz_), ix_, iy2_, ix_ + isz_, iy2_ + isz_, { A2[1], A2[2], A2[3], 1 }); end);
                    ix_ = ix_ + isz_ + math.floor(5 * sc);
                end
                if infw_ > 0 then pcall(C.mob_info, dl, ix_, iy_, lh, idx, ent:GetName(idx), 1, sc); end
                local iend_ = ix_ + (infw_ or 0);                     -- (where the info ends: the distance never runs into it)
                pcall(function()
                    local d2 = ent:GetDistance(idx);
                    if type(d2) ~= 'number' or d2 < 0 then return; end
                    local d = math.sqrt(d2);
                    local fs0 = C.FS or 1;
                    imgui.SetWindowFontScale(fs0 * 0.80);
                    local ds = string.format('%.1f', d);
                    local dw, dh = imgui.CalcTextSize(ds);
                    dw, dh = tonumber(dw) or 20, tonumber(dh) or lh;
                    text(dl, math.max(x2 - dw, iend_ + 6 * sc), iy_ + (lh - dh) * 0.6, ds, (d > 20.8) and { 1, 0.66, 0.80, 1 } or { 0.96, 0.95, 1, 1 });   -- (beyond spell range: a soft pink)
                    imgui.SetWindowFontScale(fs0);
                end);
            end
            local ty = y0 + pad * 0.7;
            text(dl, x0, ty, nm, { 1, 1, 1, 1 });
            local bY = math.floor(ty + lh + 3 * sc);
            local c1, c2 = C.tgt1 or { 1, 0.78, 0.96 }, C.tgt2 or C.hp2 or ca;
            if hpp < 0.25 then c1, c2 = { 1.0, 0.55, 0.50 }, { 0.92, 0.22, 0.28 }; end   -- (low: red)
            glow_bar(dl, x0, bY, W, bh, S.hp, lagged('mp3' .. idx, hpp, dt), c1, c2, (idx % 97) * 0.41);
            text(dl, x0 + W + 8 * sc, math.floor(bY + bh / 2 - lh / 2), pct, (hpp < 0.25) and { 1, 0.55, 0.55, 1 } or { 1, 0.86, 0.94, 1 });
            S.drawn = os.clock();
            S.rect = { x1, y1 - lh, x2, y2 + csh_ + ((drows > 0) and (dh + 6 * sc) or 0) };   -- (where it is on screen, all of it)
            if C.MBR then C.MBR[#C.MBR + 1] = { S.rect[1], S.rect[2], S.rect[3], S.rect[4] }; end
            if tot_ then                                              -- (the target of target: a small blue arrow and its name, right-aligned)
                local fs0 = C.FS or 1;
                imgui.SetWindowFontScale(fs0 * 0.72);
                local cbl = { 0.45, 0.72, 1.00 };
                local tx_ = x2 - pad - totw_;
                local cy_ = ty + lh / 2;
                local aw = math.floor(toth_ * 0.32);
                local ax = tx_ - aw - 4 * sc;
                DL.TF(dl, ax, cy_ - aw * 0.6, ax, cy_ + aw * 0.6, ax + aw * 0.85, cy_, U4(cbl[1], cbl[2], cbl[3], 0.95));
                text(dl, tx_, math.floor(cy_ - toth_ / 2), tot_, { 0.84, 0.93, 1, 1 });
                imgui.SetWindowFontScale(fs0);
            end
            if cst_ then                                              -- (the cast strip: the same glass, a little narrower, joined to the plate's foot -
                local nw_ = os.clock();                               --  the action, who it's aimed at, and a thin bar filling along its bottom)
                local tp_ = cst_.kind == 'tp';
                local f_ = math.min(1, (nw_ - cst_.t0) / math.max(0.1, cst_.dur or 1));
                local fl_ = cst_.broke and math.max(0, 1 - (nw_ - cst_.broke)) or 1;
                local sx1, sx2 = x1 + rr, x2 - rr;
                local sy1, sy2 = y2 - 1, y2 + csh_;
                local bot = ImDrawFlags_RoundCornersBottom or ImDrawCornerFlags_Bot or 12;
                DL.RF(dl, sx1, sy1, sx2, sy2, U4(0.029, 0.067, 0.127, 0.74 * fl_), rr * 0.8, bot);   -- (Hex link: no box, as its plate)
                local k1 = tp_ and { 0.95, 0.45, 0.06 } or { 1.0, 0.62, 0.18 };   -- (a TP move rose to orange, a spell violet - as the top cast bar)
                local k2 = tp_ and { 1.0, 0.70, 0.40 } or { 0.85, 0.70, 1.0 };
                DL.R(dl, sx1, sy1, sx2, sy2, U4(k1[1], k1[2], k1[3], 0.50 * fl_), rr * 0.8, bot, 1.0);
                local fs0 = C.FS or 1;
                imgui.SetWindowFontScale(fs0 * 0.72);
                local clh = imgui.GetTextLineHeight();
                local cx_ = sx1 + 6 * sc;
                local cy_ = sy1 + 2 * sc;
                local lab = cst_.broke and ('Interrupted: ' .. (cst_.name or '')) or (cst_.name or '');
                local tgn = nil;
                if not cst_.broke and cst_.tid and cst_.tid ~= 0 and cst_.tid ~= srv_ then
                    pcall(function() local ti = index_of(cst_.tid); tgn = ti and ent:GetName(ti) or nil; end);
                end
                local room = sx2 - cx_ - 6 * sc;
                local tgw = 0;
                if tgn and tgn ~= '' then tgw = imgui.CalcTextSize(tgn) + clh * 0.7; if tgw > room * 0.5 then tgn = nil; tgw = 0; end end
                local lab0 = lab;
                while #lab > 3 and imgui.CalcTextSize(lab) > room - tgw do lab = lab:sub(1, #lab - 1); end
                if lab ~= lab0 then lab = lab:sub(1, #lab - 1) .. '..'; end
                local lc = cst_.broke and { 1, 1, 1, 0.5 + 0.5 * fl_ } or { 1, 0.93, 0.88, 1 };
                text(dl, cx_, cy_, lab, lc);
                if tgn then                                           -- (who it's aimed at: a small arrow and the name, at the strip's right end)
                    local tgx = sx2 - 6 * sc - imgui.CalcTextSize(tgn);
                    local am = clh * 0.28;
                    local acx, acy = tgx - am * 1.6, cy_ + clh / 2;
                    DL.TF(dl, acx, acy - am, acx, acy + am, acx + am * 1.3, acy, U4(k2[1], k2[2], k2[3], 0.95));
                    text(dl, tgx, cy_, tgn, { 0.88, 0.94, 1, 1 });
                end
                imgui.SetWindowFontScale(fs0);
                local bx1, bx2 = sx1 + 5 * sc, sx2 - 5 * sc;          -- (the bar along its foot)
                local bby = sy2 - 4 * sc;
                local bth = math.max(2, math.floor(2 * sc + 0.5));
                DL.RF(dl, bx1, bby, bx2, bby + bth, U4(0, 0, 0, 0.55), bth);
                if cst_.broke then
                    DL.RF(dl, bx1, bby, bx1 + (bx2 - bx1) * (cst_.at or f_), bby + bth, U4(1, 1, 1, 0.3 + 0.6 * fl_), bth);
                else
                    local fx_ = bx1 + (bx2 - bx1) * f_;
                    if fx_ > bx1 + 1 then
                        DL.RFM(dl, bx1, bby, fx_, bby + bth, U4(k1[1], k1[2], k1[3], 1), U4(k2[1], k2[2], k2[3], 1), U4(k2[1], k2[2], k2[3], 1), U4(k1[1], k1[2], k1[3], 1));
                        DL.RF(dl, fx_ - 1.5, bby - 1, fx_, bby + bth + 1, U4(1, 1, 1, 0.95));
                    end
                end
            end
            unsized(pushed);
            -- the debuffs under it, each with its time left
            if drows > 0 then BUFFS.tk = tk_; draw_buffs(dl, x1 + 2 * sc, y2 + csh_ + 4 * sc, ids, isz, per, 3, 1, left, nil, cfg.target_buff_tips ~= false); BUFFS.tk = nil; end   -- (TARGET > Debuff details on hover; Debuff timer size)   -- (under the plate (and its cast), outside it)
            if on and cfg.tarrow ~= false then                        -- (your target: YunaUI's arrow right under its plate - the game's is hidden, it sat far over a big one)
                local aw_, ah_ = math.floor(18 * sc), math.floor(12 * sc);
                local at_ = by + 4 * sc;
                image(dl, tex('omni_target.png'), hx - aw_ / 2, at_, hx + aw_ / 2, at_ + ah_, { 1, 1, 1, 1 });
            end
        end);
        YUI_ADIM = nil;
        if not ok_ then C.MP3[idx] = nil; end
    end
    for k in pairs(C.MP3) do if not seen[k] then C.MP3[k] = nil; end end
end
-- Say and party lines: a bubble over the head of whoever said it, nearby, for a few seconds
function C.bubble_draw()
    if next(C.BUBS) == nil then return; end
    -- (its text size needs a window of its own - without one ImGui opens its "Debug" window): an invisible one, the
    -- whole screen, that takes no clicks
    local ds = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ 0, 0 }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ ds.x, ds.y }, ImGuiCond_Always);
    local fl = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoInputs,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoBringToFrontOnFocus, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoScrollbar);
    if imgui.Begin('##yui_bubbles', { true }, fl) then pcall(C.bubble_draw_); end
    imgui.End();
end
function C.bubble_draw_()
    local now = os.clock();
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local bg = imgui.GetBackgroundDrawList();
    local SW, SH = C.screen();
    local sc = math.max(0.8, SH / 1080);
    local pushed = sized('chat', 15 * sc);
    local lh = imgui.GetTextLineHeight();
    for who, B in pairs(C.BUBS) do
        local life = 5 + math.min(5, #B.msg / 25);
        local age = now - B.t;
        if age > life or ent:GetRawEntity(B.idx) == nil or ent:GetName(B.idx) ~= who then C.BUBS[who] = nil;
        else
            local ok, sx, sy = pcall(function()
                local ap = ent:GetActorPointer(B.idx);
                if ap == nil or ap == 0 then return nil; end
                local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
                return C.w2s(px, pz - 2.25, py);                     -- (over the head: the game's "up" is minus)
            end);
            local dist = (ent:GetDistance(B.idx) or 0);
            if ok and sx and sy and dist < 30 * 30 and sx > -200 and sx < SW + 200 and sy > -100 and sy < SH + 100 then
                local inn = 1 - (1 - math.min(1, age / 0.25)) ^ 3;
                local a = inn * math.max(0, math.min(1, (life - age) / 0.5));
                local c = chat_col(B.cat);
                local rows = C.pop_rows(B.msg, 240 * sc);
                local w = 0;
                for _, row in ipairs(rows) do w = math.max(w, imgui.CalcTextSize(row)); end
                w = w + 20 * sc;
                local h = lh * #rows + 12 * sc;
                local x, y = sx + 30 * sc + (1 - inn) * 8 * sc, sy + 16 * sc - h / 2;   -- right of the head, sliding in
                local sh = tex('bubble_soft.png');                       -- on a soft shadow: one smooth picture, darkest in the middle
                if sh then image(bg, sh, x - 26 * sc, y - 14 * sc, x + w + 26 * sc, y + h + 14 * sc, { 1, 1, 1, 0.80 * a }); end
                for r, row in ipairs(rows) do
                    C.atext(bg, x + 10 * sc, y + 6 * sc + lh * (r - 1), row, { 0.97, 0.96, 1, a });
                end
            end
        end
    end
    unsized(pushed);
end
-- With the combat log split off, the battle's aftermath goes there too (it isn't a battle message to the game, so it
-- used to fill the All tab): experience, limit points, EXP chains, gil and items found or obtained, Records of
-- Eminence progress, sparks / accolades, level-ups, "You cannot attack that target"...
C.SPAM = { 'experience points', 'limit points', 'EXP chain', 'Obtained %d[%d,]* gil', 'Records of Eminence', '^Progress: %d+/%d+',
           'You find .+ on the ', ' obtains? .+%.$', 'sparks of eminence', 'Unity accolades', 'attains level %d+',
           'cannot attack that target', 'concealing a treasure', 'Venture mobs must', 'This objective may be repeated',
           'You have completed the following Records', 'falls to the ground', 'too far away', 'out of range',
           'cannot see ', 'Unable to see ', 'You must wait longer', 'lost the ', 'was defeated', 'defeats ',
           'venture target', 'activity points', 'venture points', 'Linkshell Point Accumulation', 'Your venture begins',
           'cleared to fulfill this objective', ' effect wears off', ' wears off%.$' };   -- (effects wearing off: battle lines too)
function C.battle_spam(mode, line)
    if is_combat(mode) then return false; end
    local cat = cat_of(mode);
    if cat ~= 'system' and cat ~= 'exp' and cat ~= 'other' and cat ~= 'error' and cat ~= 'say' then return false; end
    local sl = line:gsub('[\1\2]', '');
    if cat == 'say' and sl:find(' : ', 1, true) then return false; end   -- (somebody really talking)
    for _, pat in ipairs(C.SPAM) do if sl:find(pat) then return true; end end
    return false;
end
