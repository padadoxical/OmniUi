-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnibars.lua : the OmniUI look for YunaUI's action bars. Made on YunaUI - Copyright (C) 2026 Yunas -
-- https://github.com/YunasXI/yunaui - and under its license: GPL-3.0 with the YunaUI attribution term; see LICENSE and NOTICE.
-- YunaUI reads the macros, the keys and the controller and runs them, as before; this draws them as square buttons in two
-- groups, Ctrl and Alt, laid out as you like: every button has its own place in its group (Edit Mode: drag it).
local O = {};
local E, C, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local COLS, ROWS, SIZE = 10, 10, 68;                                 -- (a group's biggest grid; a button at size 1)
O.BUILD = 'bars 6';
O.DEFAULTS = { omni_bars = true, ob_show = 'always', ob1_size = 1.0, ob2_size = 1.0, ob_gap = 6, ob_names = true, ob_keys = true, ob_empty = true, ob_label = true, ob_pic = 'job', ob_tint = 'orange', omni_jobhp = true };

-- each job's two colours, dark end and light end: no two alike (picked as far from each other as 22 can be)
local JOB = { { '5b000b', '8a0010' }, { 'a85c01', 'ff8c02' }, { 'a5a5a5', 'fafafa' }, { '0c0c0d', '3a3a43' }, { '910020', 'dc0031' }, { '0d5416', '137f22' },
    { '5a8fa3', '89d8f7' }, { '491735', '6e2350' }, { '4f3b24', '775a36' }, { '81694a', 'c39f70' }, { '228300', '34c600' }, { '777a0e', 'b4b915' },
    { '5e6064', '8e9198' }, { '7544a3', 'b267f7' }, { '0b7366', '11ae9b' }, { '0762a4', '0b95f8' }, { '572a1c', '84402a' }, { '943008', 'e0480c' },
    { 'a86989', 'ff9fd0' }, { '7c7ca2', 'bcbcf5' }, { '114744', '1a6b67' }, { '97543d', 'e5805c' } };
local function rgb(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }; end
O.DEEP, O.BLUE, O.LITE, O.EDGE = { 0.031, 0.075, 0.149 }, { 0.047, 0.106, 0.196 }, { 0.047, 0.180, 0.290 }, { 0.188, 0.616, 0.741 };   -- (every background: Fathom Blue, in the shade, the paint, and where the light catches it)
for _, p in ipairs(JOB) do OMNI_THEME.keep(rgb(p[1])); OMNI_THEME.keep(rgb(p[2])); end   -- (a job's colours are the same in every theme)
O.ORANGE = { rgb('ff9d2e'), rgb('d05a00') };
local job_at, job_c = -9, nil;
O.HUES = { { 1, 0.27, 0.27 }, { 1, 0.45, 0.20 }, { 1, 0.62, 0.18 }, { 1, 0.80, 0.22 }, { 0.93, 0.95, 0.28 }, { 0.68, 0.95, 0.28 }, { 0.36, 0.90, 0.36 }, { 0.26, 0.88, 0.62 }, { 0.26, 0.88, 0.86 }, { 0.32, 0.76, 1 },
    { 0.36, 0.58, 1 }, { 0.50, 0.46, 1 }, { 0.68, 0.45, 1 }, { 0.86, 0.45, 1 }, { 1, 0.45, 0.86 }, { 1, 0.45, 0.62 }, { 0.80, 0.84, 0.90 }, { 0.78, 0.60, 0.42 } };
function O.hue(n) return O.HUES[max(1, min(#O.HUES, floor(tonumber(n) or 1)))]; end
local theme_o, own_now = { { unpack(O.ORANGE[1]) }, { unpack(O.ORANGE[2]) } }, 0;
local function own_color()                                           -- (Highlights > My own: in the place of the theme's, everywhere it is used)
    local want = cfg().ob_tint == 'own' and max(1, min(#O.HUES, floor(tonumber(cfg().ob_hue) or 1))) or 0;
    if want == own_now then return; end
    own_now = want;
    local a, c = theme_o[1], theme_o[2];
    if want > 0 then a = O.HUES[want]; c = { a[1] * 0.72, a[2] * 0.62, a[3] * 0.72 }; OMNI_THEME.keep(a); OMNI_THEME.keep(c); end
    for i = 1, 3 do O.ORANGE[1][i], O.ORANGE[2][i] = a[i], c[i]; end
end
function O.job()                                                     -- (your job's colours: light, dark)
    own_color();
    if cfg().ob_tint ~= 'job' then return O.ORANGE[1], O.ORANGE[2]; end
    if job_c and os.clock() - job_at < 1 then return job_c[1], job_c[2]; end
    local j = 0;
    pcall(function() j = tonumber(AshitaCore:GetMemoryManager():GetPlayer():GetMainJob()) or 0; end);
    local p = JOB[j] or JOB[1];
    job_at, job_c = os.clock(), { rgb(p[2]), rgb(p[1]) };
    if j == 4 then job_c = { { 0.72, 0.72, 0.78 }, { 0.30, 0.30, 0.34 } }; end   -- (Black Mage: black can't light a button up - silver there)
    return job_c[1], job_c[2];
end

------------------------------------------------------------------ where the buttons are: a cell each, column + 100 x row
O.LAYOUTS = {
    { 'rows', 'Two rows of ten', function(k) return k % 10, 0; end },
    { 'blocks', 'Blocks, 4 wide', function(k) return k % 4, floor(k / 4); end },
    { 'five', 'Blocks, 5 wide', function(k) return k % 5, floor(k / 5); end },
    { 'tall', 'Two columns', function(k) return 0, k; end },
};
local function key(g) return 'ob' .. g .. '_cells'; end
function O.cells(g)                                                  -- (10 numbers, none twice; a broken list is made anew)
    local t, seen = cfg()[key(g)], {};
    local ok = type(t) == 'table';
    for k = 1, 10 do
        local v = ok and tonumber(t[k]) or nil;
        if not v or v ~= floor(v) or v < 0 or v % 100 >= COLS or v >= ROWS * 100 or seen[v] then ok = false; break; end
        seen[v] = true;
    end
    if not ok then t = {}; for k = 1, 10 do t[k] = k - 1; end cfg()[key(g)] = t; end
    return t;
end
function O.span(t)                                                   -- (columns, rows in use)
    local c, r = 0, 0;
    for k = 1, 10 do c, r = max(c, t[k] % 100), max(r, floor(t[k] / 100)); end
    return c + 1, r + 1;
end
-- button k (0 to 9) put in a cell, which may be one outside the grid: whoever is there takes its place.
-- -> how many columns and rows the group's top left corner moved, nil: no room
function O.put(g, k, col, row)
    local t, n = O.cells(g), {};
    local was = t[k + 1];
    for i = 1, 10 do n[i] = { t[i] % 100, floor(t[i] / 100) }; end
    for i = 1, 10 do if i ~= k + 1 and n[i][1] == col and n[i][2] == row then n[i] = { was % 100, floor(was / 100) }; end end
    n[k + 1] = { col, row };
    local c0, r0, c1, r1 = 99, 99, -99, -99;
    for i = 1, 10 do c0, r0, c1, r1 = min(c0, n[i][1]), min(r0, n[i][2]), max(c1, n[i][1]), max(r1, n[i][2]); end
    if c1 - c0 >= COLS or r1 - r0 >= ROWS then return nil; end
    local new = {};
    for i = 1, 10 do new[i] = (n[i][1] - c0) + 100 * (n[i][2] - r0); end
    cfg()[key(g)] = new;
    return c0, r0;
end
function O.preset(name)
    for _, l in ipairs(O.LAYOUTS) do
        if l[1] == name then
            for g = 1, 2 do local t = {}; for k = 0, 9 do local c, r = l[3](k); t[k + 1] = c + 100 * r; end cfg()[key(g)] = t; end
            cfg().ob1_x, cfg().ob1_y, cfg().ob2_x, cfg().ob2_y = -1, -1, -1, -1;   -- (both groups in the middle again, side by side or one over the other)
            return true;
        end
    end
    return false;
end

------------------------------------------------------------------ what a macro is: its picture, and whether it can be used
local what_c, buff_ids, item_ids = {}, nil, {};
local function buff_id(name)                                         -- (Berserk, Haste, Protect...: the picture of the effect with that name)
    if not buff_ids then
        buff_ids = {};
        for id = 1, 1023 do
            local ok, n = pcall(function() return AshitaCore:GetResourceManager():GetString('buffs.names', id); end);
            if ok and type(n) == 'string' and n ~= '' and not buff_ids[n:lower()] then buff_ids[n:lower()] = id; end
        end
    end
    local n = name:lower();
    return buff_ids[n] or buff_ids[(n:gsub('%s+[ivx]+$', ''))] or buff_ids[(n:gsub('ra$', ''))];
end
local jobs_ = {};
local function job_of(name)                                          -- (whose ability it is, 1 WAR to 22 RUN: VanaCore's table of them)
    if jobs_[name] == nil then
        jobs_[name] = false;
        pcall(function()
            local gd = rawget(_G, 'vana').gamedata;
            local id = gd.find('abilities', name);
            local j = id and tonumber(gd.abilities[id].job) or 0;
            if j >= 1 and j <= 22 then jobs_[name] = j; end
        end);
    end
    return jobs_[name] or nil;
end
function O.what(id)
    local M = C.MB;
    local sig = M.names[id] or '';
    local w = what_c[id];
    if w and w.sig == sig and os.clock() - w.at < 5 then return w; end
    w = { sig = sig, at = os.clock(), kind = 'empty', acts = {} };
    local okk, k, el = pcall(C.mb_kind, id);
    if okk and k then w.kind, w.el = k, el; end
    local okw, ws = pcall(C.mb_wsname, id);
    if okw and ws then w.ws, w.kind = ws, 'ws'; end                  -- (a weapon skill anywhere in it: that's what it's for)
    local oka, a = pcall(C.mb_what, id);
    if oka and a and a.acts then w.acts = a.acts; w.elem = a.elem; end
    if w.kind ~= 'ws' and w.acts[1] then w.buff = buff_id(w.acts[1].nm); if w.acts[1].kind == 'ja' then w.job = job_of(w.acts[1].nm); end end
    if w.kind == 'item' then
        for l = 0, 5 do
            local ok, ln = pcall(C.mb_pline, id, l);
            local nm = ok and type(ln) == 'string' and (ln:match('/item%s+"([^"]+)"') or ln:match('/item%s+([^<]-)%s*<')) or nil;
            if nm then
                if item_ids[nm] == nil then
                    item_ids[nm] = false;
                    pcall(function() item_ids[nm] = tonumber(AshitaCore:GetResourceManager():GetItemByName(nm, 0).Id) or false; end);
                end
                w.item = item_ids[nm] or nil;
                break;
            end
        end
    end
    if w.kind == 'empty' and sig == '' then
        for l = 0, 5 do local ok, ln = pcall(C.mb_line, id, l); if ok and type(ln) == 'string' and ln:match('%S') then w.kind = 'cmd'; break; end end
    end
    what_c[id] = w;
    return w;
end
function O.forget(id) what_c[id] = nil; end
local st_at, st_on, st_tp = -9, {}, 0;
local function state()                                               -- (your effects by number, your TP)
    if os.clock() - st_at < 0.1 then return; end
    st_at, st_on, st_tp = os.clock(), {}, 0;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        st_tp = tonumber(mm:GetParty():GetMemberTP(0)) or 0;
        local b = mm:GetPlayer():GetBuffs();
        for i = 0, 31 do local v = tonumber(b[i]); if v and v > 0 and v < 1024 then st_on[v] = true; end end
    end);
end
-- -> 'cd' (seconds, how much is left 0..1) all it does is on recast; 'no' can't be used now; 'on' its effect is on you;
--    'ws' a weapon skill you have the TP for; nil: ready
function O.state(w, cd)
    state();
    if w.kind == 'empty' then return nil; end
    if w.ws then return (st_tp >= 1000 and not st_on[16]) and 'ws' or 'no'; end   -- (16: Amnesia)
    local list = cd and (cd.list or { cd }) or {};
    local s, f, n = nil, 0, 0;
    for _, e in ipairs(list) do
        if (e.f or 0) > 0 then n = n + 1; if not s or e.s < s then s, f = e.s, e.f; end end
    end
    if s and n >= max(1, #w.acts) then return (w.buff and st_on[w.buff]) and 'oncd' or 'cd', s, f; end
    if w.buff and st_on[w.buff] then return 'on'; end
    if w.acts[1] and E.cant then
        local all = true;
        for _, a in ipairs(w.acts) do local ok, c = pcall(E.cant, a.nm); if not ok or not c then all = false; break; end end
        if all then return 'no'; end
    end
    return nil;
end
------------------------------------------------------------------ the pictures: by itself what the macro does, or the one you picked
O.BASIC = { 'ws', 'ja', 'spell', 'song', 'ninja', 'ranged', 'pet', 'heal', 'item', 'cmd', 'shield', 'guard', 'fire', 'ice', 'wind', 'earth', 'thunder', 'water',
    'light', 'dark', 'burst', 'bomb', 'fist', 'skull', 'poison', 'potion', 'food', 'drink', 'run', 'sprint', 'mount', 'home', 'teleport', 'map', 'gear', 'swap',
    'hammer', 'fish', 'leaf', 'flower', 'gem', 'coin', 'key', 'lock', 'star', 'sparkle', 'eye', 'hide', 'sleep', 'silence', 'heart', 'broken', 'timer', 'flag',
    'group', 'trust', 'chat', 'call', 'dice', 'crown' };
-- Your own icons (images/mine, cut from the sheets: sheet.row.number), a tab for each sheet, the big one in two
O.MINE = { { 'Icons 1', 0, { 14, 14, 16, 16, 16, 16 } }, { 'Icons 2', 1, { 17, 18, 18, 19, 18, 19 } }, { 'Icons 3', 2, { 18, 18, 18, 18, 20, 19 } }, { 'Icons 4', 2, { 20, 21, 20, 18, 17 }, 6 } };
-- ... and what a macro gets by itself out of them
local AUTO = { ws = '0.0.0', ja = '2.1.11', spell = '2.1.15', song = '2.1.13', ninja = '1.1.3', ranged = '1.1.10', heal = '2.0.14', item = '2.6.3', cmd = '1.2.4', fire = '2.2.15', ice = '2.2.16',
    wind = '2.1.6', earth = '2.1.8', thunder = '2.1.7', water = '2.1.2', light = '2.3.0', dark = '2.1.14' };
local ELEM = { [0] = 'fire', 'ice', 'wind', 'earth', 'thunder', 'water', 'light', 'dark' };
local function ikey(id)                                              -- (kept by book, page and button: each job's own book has its own)
    local M = C.MB;
    if M.book and M.page then return ('%d.%d.%d'):format(M.book, M.page, id); end
    local n = M.names[id] or ''; return n ~= '' and 'n.' .. n or 'n.#' .. id;
end
local function nkey(id) local n = C.MB.names[id] or ''; return n ~= '' and 'n.' .. n or 'n.#' .. id; end   -- (its book not known: by its name)
function O.icon(id) if id >= 100 and O.X then id = O.X.real(id); end if id >= 100 then local s = O.X and O.X.slot(id); return s and s.p or nil; end local t = cfg().ob_icons; if type(t) ~= 'table' then return nil; end return t[ikey(id)] or t[nkey(id)]; end
function O.does(id) local w = O.what(id); return w.ws or #w.acts == 1 and w.acts[1].nm or nil; end   -- (the one spell, ability or weapon skill a button is for)
local function byname(n) local t = cfg().ob_byname; return n and type(t) == 'table' and t[n] or nil; end
function O.set_icon(id, pic)                                         -- (nil: by itself again)
    if id >= 100 then id = O.X.real(id); end
    if id >= 100 then
        local s = O.X.slot(id) or {};
        O.X.put(id, s.n, s.l, pic);
        local n = O.does(id);
        if n then if type(cfg().ob_byname) ~= 'table' then cfg().ob_byname = {}; end cfg().ob_byname[n] = pic; E.save(); end
        return;
    end
    if type(cfg().ob_icons) ~= 'table' then cfg().ob_icons = {}; end
    cfg().ob_icons[nkey(id)] = nil;
    cfg().ob_icons[ikey(id)] = pic;
    local n = O.does(id);
    if n then if type(cfg().ob_byname) ~= 'table' then cfg().ob_byname = {}; end cfg().ob_byname[n] = pic; end   -- (and that spell or ability has it everywhere)
    E.save();
end
function O.drop_icon(id)                                             -- (a button emptied: its own picture goes too. What you picked for that spell or ability elsewhere stays)
    if id >= 100 then local s = O.X.slot(id); if s and s.p then O.X.put(id, s.n, s.l, nil); end return; end
    local t = cfg().ob_icons;
    if type(t) == 'table' then t[ikey(id)], t['n.#' .. id] = nil, nil; if (C.MB.names[id] or '') == '' then t[nkey(id)] = nil; end end
    E.save();
end
local function load(pic, s)                                          -- ('jobs/war', 'basic/fire', 'custom/mine.png')
    local dir, name = pic:match('^(%a+)/(.+)$');
    if dir == 'custom' then return E.tex('custom/' .. name); elseif dir == 'mine' then return E.tex('mine/' .. name .. '.png'); end
    return E.tex(dir .. (s > 70 and '/' or '_64/') .. name .. '.png');
end
local function picture(id, w, s)
    local own = O.icon(id);
    local does = O.does(id);
    if own and does and not byname(does) then if type(cfg().ob_byname) ~= 'table' then cfg().ob_byname = {}; end cfg().ob_byname[does] = own; end
    own = own or byname(does);
    local t = own and load(own, s) or nil;
    if t then return t; end                                          -- (a picture of yours that's gone: by itself again)
    return O.by_itself(w, s);
end
function O.by_itself(w, s)
    local t = nil;
    if w.job and cfg().ob_pic ~= 'buff' then return load('jobs/' .. E.jobs[w.job]:lower(), s); end
    if w.buff then t = E.buff_icon(w.buff, s); elseif w.item then t = E.item_icon(w.item); end
    if t then return t; end
    local kind = (w.kind == 'spell' and ELEM[w.el or w.elem]) or w.kind;
    t = AUTO[kind] and load('mine/' .. AUTO[kind], s) or nil;
    return t or load('basic/' .. kind, s);
end
-- The same picture for a spell, an ability or a weapon skill in the game's lists -> its texture, or nil: not one of those
local named = {};
function O.named(name, s)
    if type(name) ~= 'string' or name == '' then return nil; end
    local own = byname(name);
    local t = own and load(own, s) or nil;
    if t then return t; end
    local w = named[name];
    if w == nil then
        w = false;
        pcall(function()
            local sp = AshitaCore:GetResourceManager():GetSpellByName(name, 0);
            if sp ~= nil then
                local sk, ix = tonumber(sp.Skill) or 0, tonumber(sp.Index) or 0;
                w = { kind = 'spell', el = tonumber(sp.Element), buff = buff_id(name) };
                if sk == 40 then w.kind = 'song'; elseif sk == 39 then w.kind = 'ninja'; elseif ix >= 896 and ix < 1024 then w.kind, w.buff = 'trust', nil;
                elseif sk == 33 or name:match('^Cur') or name:match('^Regen') or name:match('^Raise') then w.kind = 'heal'; end
                return;
            end
            local gd = rawget(_G, 'vana').gamedata;
            if gd.find('weapon_skills', name) then w = { kind = 'ws', ws = name }; return; end
            local j = job_of(name);
            if j or gd.find('abilities', name) then w = { kind = 'ja', job = j, buff = buff_id(name) }; end
        end);
        named[name] = w;
    end
    if not w then return nil; end
    return O.by_itself(w, s);
end
O.CYAN = { 0.36, 0.90, 1.00 };                                         -- (how long until it's ready again: this colour everywhere)
function O.time(s)                                                   -- (12, 3:41, 48m, 1h)
    s = math.ceil(s);
    if s < 60 then return tostring(s); elseif s < 600 then return ('%d:%02d'):format(floor(s / 60), s % 60); end
    return s < 3600 and floor(s / 60 + 0.5) .. 'm' or floor(s / 3600 + 0.5) .. 'h';
end

------------------------------------------------------------------ drawing
local SIZES = { 12, 15, 19, 24, 30, 40 };
function O.fonts()                                                   -- (OmniUI's letters, from YunaUI's fonts folder; without them, YunaUI's own)
    local F = YUI_FONTS;
    if not F or not F.sized then return; end
    for kind, file in pairs({ omni = 'Montserrat-Bold.ttf', omnihead = 'BebasNeue-Regular.ttf' }) do
        local path, list = E.root .. '/fonts/' .. file, {};
        local f = io.open(path, 'rb');
        if f then
            f:close();
            for _, px in ipairs(SIZES) do local ok, x = pcall(imgui.AddFontFromFileTTF, path, px); if ok and x then list[#list + 1] = { x, px }; end end
        end
        F.sized[kind] = (#list > 0) and list or F.sized.chat;
    end
end
local EDGE = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 2 } };
local function words(dl, kind, px, str, x, y, col, a, al, room)      -- (al: 0 from x, 0.5 centred on it, 1 up to it; made smaller to fit room)
    if str == '' then return 0; end
    local p = E.sized(kind, px);
    local w = tonumber((imgui.CalcTextSize(str))) or 0;
    if room and w > room and w > 0 then
        E.unsized(p); px = max(8, px * room / w); p = E.sized(kind, px);
        w = tonumber((imgui.CalcTextSize(str))) or 0;
        while w > room + 1 and #str > 2 do str = str:sub(1, -2); w = tonumber((imgui.CalcTextSize(str))) or 0; end
    end
    x, y = floor(x - w * (al or 0) + 0.5), floor(y + 0.5);
    local dark = U4(0, 0, 0, 0.85 * a);
    for _, o in ipairs(EDGE) do DL.T(dl, x + o[1], y + o[2], dark, str); end
    DL.T(dl, x, y, U4(col[1], col[2], col[3], a), str);
    E.unsized(p);
    return w;
end
local function pie(dl, x, y, s, f, col, round)                       -- (the part of the square still to wait: it opens clockwise from the top)
    if f <= 0.01 then return; end
    if f > 0.99 then DL.RF(dl, x, y, x + s, y + s, col, round and s / 2 or 0); return; end
    local cx, cy, h = x + s / 2, y + s / 2, s / 2;
    local function at(t)                                             -- (t 0..1 round the square's edge, from the top's middle)
        local a = t * 2 * math.pi;
        local sx, sy = math.sin(a), -math.cos(a);
        local m = round and 1 or max(math.abs(sx), math.abs(sy));
        return cx + sx / m * h, cy + sy / m * h;
    end
    local stops = { 1 - f };
    if round then for q = 1, 31 do if q / 32 > 1 - f then stops[#stops + 1] = q / 32; end end
    else for _, q in ipairs({ 0.125, 0.375, 0.625, 0.875 }) do if q > 1 - f then stops[#stops + 1] = q; end end end
    stops[#stops + 1] = 1;
    for i = 1, #stops - 1 do
        local x1, y1 = at(stops[i]); local x2, y2 = at(stops[i + 1]);
        DL.TF(dl, cx, cy, x1, y1, x2, y2, col);
    end
end
O.words = words;
function O.width(kind, px, str) local p = E.sized(kind, px); local w = tonumber((imgui.CalcTextSize(str))) or 0; E.unsized(p); return w; end
function O.jobcol(j) local p = JOB[tonumber(j) or 0]; if not p then return { 0.60, 0.60, 0.64 }, { 0.38, 0.38, 0.42 }; end return rgb(p[2]), rgb(p[1]); end
local WH, GREY, GOLD = { 1, 1, 1 }, { 0.66, 0.66, 0.70 }, { 1, 0.93, 0.38 };
-- A button in use: how long its macro runs (its own waits), and whether it could work when it was pressed
local used = {};
local function engaged(id, off)
    local t0 = C.MB.flash and C.MB.flash[id];
    if not t0 then return nil; end
    local now, u = os.clock(), used[id];
    if now < t0 then return nil; end
    if not u or u.t ~= t0 then
        if now - t0 > 0.5 then return nil; end
        u = { t = t0, len = 0.9, bad = off };
        pcall(function()
            local sum = 0;
            for l = 0, 5 do
                local ln = C.mb_pline(id, l):lower();
                sum = sum + (tonumber(ln:match('^%s*/wait%s+(%d+%.?%d*)') or ln:match('<wait%s*(%d+%.?%d*)>')) or 0);
            end
            u.len = max(0.9, min(60, sum));
        end);
        for q in pairs(used) do if q ~= id then used[q].stop = used[q].stop or now; end end   -- (a new macro takes over from the one running)
        used[id] = u;
    end
    local t = now - t0;
    if t >= u.len or (u.stop and t > 0.9) then return (t < 0.6) and t or nil, 1, u.bad; end
    return t, t / u.len, u.bad;
end
O.engaged = engaged;
local function button(dl, g, k, x, y, s, a, cd, o)                   -- (one button; o: pick, edit, fight)
    local M = C.MB;
    local id = (g - 1) * 10 + k;
    local w = O.what(id);
    local lite, deep = O.job();
    if w.kind == 'empty' and not o.edit and cfg().ob_empty == false then return; end
    local st, secs, left = O.state(w, cd);
    local off = st == 'cd' or st == 'no' or st == 'oncd';
    local et, ef, bad = nil, 0, false;
    if w.kind ~= 'empty' and not o.edit then et, ef, bad = engaged(id, st == 'cd' or st == 'no'); end
    local EC = bad and { 1, 0.26, 0.20 } or { 1, 0.62, 0.12 };
    local bx, by, bs = x, y, s;
    if et and et < 0.6 then                                          -- (pressed: a ring runs out of it, and it goes in)
        for r = 0, 1 do
            local f = (et - r * 0.10) / 0.5;
            if f > 0 and f < 1 then local q = f * s * 0.34; DL.R(dl, bx - q, by - q, bx + bs + q, by + bs + q, U4(EC[1], EC[2], EC[3], (1 - f) * a), o.round and bs / 2 + q or 0, 0, max(2, s * 0.07 * (1 - f))); end
        end
        if et < 0.16 then local q = floor(s * 0.08); x, y, s = x + q, y + q, s - 2 * q; end
    end
    local rr = o.round and s / 2 or 0;
    local lift = s * (o.low and 0 or 0.08);
    for i = 3, 1, -1 do DL.RF(dl, x - i, y - i + 2, x + s + i, y + s + i + 2, U4(0, 0, 0, 0.16 * a), rr > 0 and rr + i or 2); end   -- (a soft shadow)
    DL.RF(dl, x, y, x + s, y + s, U4(0.035, 0.082, 0.157, (w.kind == 'empty' and 0.60 or 0.95) * a), rr);
    if w.kind ~= 'empty' then
        local top = off and { 0.040, 0.110, 0.185 } or { 0.065, 0.225, 0.350 };
        local bot = off and { 0.028, 0.062, 0.120 } or { 0.035, 0.088, 0.170 };
        local ct, cb = U4(top[1], top[2], top[3], a), U4(bot[1], bot[2], bot[3], a);
        if rr > 0 then DL.RF(dl, x, y, x + s, y + s, ct, rr); else DL.RFM(dl, x, y, x + s, y + s, ct, ct, cb, cb); end
        if not off and rr == 0 then DL.RF(dl, x, y + s - max(2, floor(s * 0.05)), x + s, y + s, U4(lite[1], lite[2], lite[3], a), 0); end   -- (ready: a bright foot)
        local lum = off and 0.38 or 1;
        local d = floor(s * (rr > 0 and 0.17 or 0.13));
        local t = picture(id, w, s - 2 * d);
        if t then DL.I(dl, t.ptr, x + d, y + d - lift, x + s - d, y + s - d - lift, 0, 0, 1, 1, U4(lum, lum, lum, a)); end
    end
    if w.kind == 'empty' and O.icon(id) then                         -- (a picture on a button with no macro yet: there, but dim)
        local d = floor(s * (rr > 0 and 0.17 or 0.13));
        local t = picture(id, w, s - 2 * d);
        if t then DL.I(dl, t.ptr, x + d, y + d - lift, x + s - d, y + s - d - lift, 0, 0, 1, 1, U4(0.6, 0.6, 0.6, a)); end
    end
    if secs then pie(dl, x, y, s, left, U4(0, 0, 0, 0.55 * a), rr > 0); end
    if et and et < 0.35 then local f = 1 - et / 0.35; DL.RF(dl, x, y, x + s, y + s, bad and U4(1, 0.15, 0.10, 0.75 * f * a) or U4(1, 0.90, 0.70, 0.88 * f * a), rr); end
    local ring, name = nil, M.names[id] or '';
    if st == 'on' or st == 'oncd' then ring = lite; elseif st == 'ws' then ring = GOLD; end
    local fight = o.fight;                                           -- (it closes the skillchain open on your target, or bursts on the one just made)
    if fight and w.ws and fight.close[w.ws:lower()] then name, ring = tostring(fight.close[w.ws:lower()][1]), fight.go and WH or GOLD;
    elseif fight and w.elem and fight.burst[w.elem] then name, ring = 'BURST', WH; end
    if o.pick then ring = WH; end
    if ring then DL.R(dl, x + 1, y + 1, x + s - 1, y + s - 1, U4(ring[1], ring[2], ring[3], a), max(0, rr - 1), 0, max(2, s * 0.045));
    elseif rr > 0 then local h = (w.kind == 'empty' or off) and 0.45 or 1; DL.R(dl, x + 1, y + 1, x + s - 1, y + s - 1, U4(lite[1] * h, lite[2] * h, lite[3] * h, a), rr - 1, 0, max(1.5, s * 0.035)); end   -- (round: its rim is its light)
    DL.R(dl, x, y, x + s, y + s, U4(0, 0, 0, a), rr, 0, 1);
    if et then                                                       -- (as long as its macro runs: a bright frame, and a line along the top that runs down)
        local p = bad and 1 or 0.65 + 0.35 * math.sin(os.clock() * 9);
        local th = max(3, floor(s * 0.065));
        DL.R(dl, x - 1, y - 1, x + s + 1, y + s + 1, U4(EC[1], EC[2], EC[3], p * a), rr > 0 and rr + 1 or 0, 0, th);
        DL.RF(dl, x, y - th - 5, x + s, y - 4, U4(0, 0, 0, 0.85 * a), 0);
        DL.RF(dl, x + 1, y - th - 4, x + 1 + (s - 2) * (1 - ef), y - 5, U4(EC[1], EC[2], EC[3], a), 0);
    end
    if (cfg().ob_keys ~= false or o.edit) and not o.bare and o.low then words(dl, 'omni', s * 0.21, o.key or '', x + s - s * 0.06, y + s * 0.72, off and GREY or lite, a, 1, s * 0.86);   -- (the HotBar's: the key low in the corner)
    elseif (cfg().ob_keys ~= false or o.edit) and not o.bare then words(dl, 'omni', s * 0.19, o.key or tostring((k + 1) % 10), x + s - s * 0.07, y + s * 0.04, off and GREY or WH, a, 1, o.key and s * 0.8 or nil); end
    if secs then words(dl, 'omni', s * 0.36, O.time(secs), x + s / 2, y + s * 0.27, O.CYAN, a, 0.5, s * 0.92); end
    if cfg().ob_names ~= false and not o.bare and name ~= '' then words(dl, 'omni', s * 0.165, name, x + s / 2, y + s * (o.low and 0.03 or 0.745), off and GREY or WH, a, 0.5, s * 0.94); end
end
O.button = button;

local drag = nil;                                                    -- (Edit Mode: { g, k } the button you're holding)
local function group(g, a, held, always)
    local cg = cfg();
    local sc = (tonumber(cg.scale) or 1) * max(0.4, min(2.5, tonumber(cg['ob' .. g .. '_size']) or 1));
    local s = floor(SIZE * sc + 0.5);
    local gap = floor(max(0, tonumber(cg.ob_gap) or 6) * sc + 0.5);
    local step = s + gap;
    local t = O.cells(g);
    local nc, nr = O.span(t);
    local edit = E.editing();
    local lab = cg.ob_label ~= false or edit;
    local lx, ly = (lab and nr == 1) and floor(54 * sc) or 0, (lab and nr > 1) and floor(30 * sc) or 0;   -- (its name: left of one row, else over it)
    local W, H = lx + nc * step - gap, ly + nr * step - gap;
    local kx, ky = 'ob' .. g .. '_x', 'ob' .. g .. '_y';
    if (tonumber(cg[kx]) or -1) < 0 then                             -- (never placed: the middle, low; one over the other, or side by side)
        local SW, SH = E.screen();
        local x, y = SW / 2 - W / 2, SH * 0.765 + (g - 1) * (s + 2 * gap);
        if nr > 1 then x, y = SW / 2 + (g == 1 and -(W + 60 * sc) or 60 * sc), min(SH * 0.70, SH - H - 40); end
        cg[kx], cg[ky] = floor(x), floor(y);
    end
    if not E.plain(g == 1 and 'OmniUI Ctrl bar##yui_ob1' or 'OmniUI Alt bar##yui_ob2', kx, ky, not edit) then imgui.End(); imgui.PopStyleVar(2); return; end
    local moved, clip = nil, false;
    local ok, err = pcall(function()
        local dl = imgui.GetWindowDrawList();
        pcall(function() local W_, H_ = E.screen(); dl:PushClipRect({ 0, 0 }, { W_, H_ }, false); clip = true; end);   -- (shadows and words past the window's edge too)
        local x0, y0 = imgui.GetCursorScreenPos();
        local lite = O.job();
        if lab then
            local c = (held == g or held == 0) and lite or GREY;
            if nr == 1 then words(dl, 'omnihead', 24 * sc, g == 1 and 'CTRL' or 'ALT', x0 + lx - 10 * sc, y0 + s / 2 - 13 * sc, c, a, 1);
            else words(dl, 'omnihead', 24 * sc, g == 1 and 'CTRL' or 'ALT', x0, y0, c, a, 0); end
        end
        local M = C.MB;
        local okc, cds = pcall(C.mb_cds, g);
        local okf, fight = pcall(C.mb_fight, os.clock());
        local al = a * ((held ~= 0 and held ~= g) and 0.45 or 1);    -- (the other one held: this one steps back)
        local mx, my = imgui.GetMousePos();
        local over = nil;
        local pick = held == g and ((M.padrow or 0) == g or cg.mb_arrows == true) and (M.sel or 0) or nil;
        for k = 0, 9 do
            local x, y = x0 + lx + (t[k + 1] % 100) * step, y0 + ly + floor(t[k + 1] / 100) * step;
            local mine = drag and drag.g == g and drag.k == k;
            if edit then
                imgui.SetCursorScreenPos({ x, y });
                imgui.InvisibleButton('##ob' .. g .. '_' .. k, { s, s });   -- (it takes the mouse: the group stays put)
                if imgui.IsItemActive() and not drag and not O.pick and not E.resizing() then drag = { g = g, k = k, ox = mx - x, oy = my - y, sx = mx, sy = my }; mine = true; end
            end
            if mx >= x and mx < x + s and my >= y and my < y + s then over = k; end
            O.spots[(g - 1) * 10 + k] = { x, y, s, os.clock() };
            button(dl, g, k, x, y, s, mine and al * 0.3 or al, okc and cds[k] or nil, { pick = pick == k, edit = edit, fight = okf and fight or nil });
            if over == k and imgui.IsWindowHovered() then DL.RF(dl, x + 1, y + 1, x + s - 1, y + s - 1, U4(1, 1, 1, 0.10 * al), 0); end
        end
        if edit and drag and drag.g == g then                        -- (where it can go: the grid, one more all round)
            local fg = imgui.GetForegroundDrawList();
            local SW, SH = E.screen();
            local col, row = floor((mx - x0 - lx + gap / 2) / step), floor((my - y0 - ly + gap / 2) / step);
            col, row = max(nc - COLS, min(COLS - 1, col)), max(nr - ROWS, min(ROWS - 1, row));
            for r = min(-1, row), max(nr, row) do for c = min(-1, col), max(nc, col) do
                local x, y = x0 + lx + c * step, y0 + ly + r * step;
                if x > -s and y > -s and x < SW and y < SH then
                    local here = c == col and r == row;
                    DL.R(fg, x, y, x + s, y + s, U4(lite[1], lite[2], lite[3], here and 1 or 0.35), 0, 0, here and 3 or 1);
                end
            end end
            button(fg, g, drag.k, mx - drag.ox, my - drag.oy, s, 0.9, nil, { edit = true });
            if not imgui.IsMouseDown(0) then
                if math.abs(mx - drag.sx) + math.abs(my - drag.sy) <= 6 then O.pick = { id = (g - 1) * 10 + drag.k };   -- (only clicked: its icon)
                else
                    local dc, dr = O.put(g, drag.k, col, row);
                    if dc then
                        local _, n2 = O.span(O.cells(g));            -- (the name moves from the left to the top: the buttons stay where they were)
                        local lx2, ly2 = (n2 == 1) and floor(54 * sc) or 0, (n2 > 1) and floor(30 * sc) or 0;
                        moved = { x0 + lx + dc * step - lx2, y0 + ly + dr * step - ly2 };
                        cg.ob_layout = 'own';
                    end
                end
                drag = nil;
            end
        end
        if edit then words(dl, 'omni', 13, 'Click a button for its icon.  Drag it, or the word ' .. (g == 1 and 'CTRL' or 'ALT') .. ', to move', x0 + lx, y0 + H + 4, WH, 0.9, 0); end
        if over and not drag and a > 0.6 and (imgui.IsMouseClicked(1) or (not edit and imgui.IsMouseClicked(0) and imgui.IsWindowHovered() and O.shift())) then O.pick = { id = (g - 1) * 10 + over }; end
        if over and not edit and a > 0.6 and imgui.IsWindowHovered() then
            if imgui.IsMouseClicked(0) and not O.pick and O.what((g - 1) * 10 + over).kind ~= 'empty' then
                M.flash[(g - 1) * 10 + over] = os.clock();
                pcall(C.mb_run, g, over);
            end
        end
        imgui.SetCursorScreenPos({ x0, y0 });
    end);
    if clip then pcall(function() imgui.GetWindowDrawList():PopClipRect(); end); end
    if not ok then E.err('omnibars', err); drag = nil; end
    imgui.Dummy({ W, H });
    E.done(kx, ky);
    if moved then cg[kx], cg[ky] = floor(moved[1] + 0.5), floor(moved[2] + 0.5); E.save(); end
end

-- The right button straight from the game's window, whatever else lies over the bars: the button it's on gets its icon chosen
O.spots = {};
function O.at(x, y)
    local now = os.clock();
    for id, r in pairs(O.spots) do if now - r[4] < 0.5 and x >= r[1] and x < r[1] + r[3] and y >= r[2] and y < r[2] + r[3] then return id; end end
    return nil;
end
function O.mouse(e)
    if e.message == 0x204 or e.message == 0x206 then                 -- (right button down, or its second click)
        local id = (cfg().macrobar ~= false) and O.at(e.x, e.y) or nil;
        if id and O.X and O.X.keying then id = nil; end
        if id then O.pick = { id = id }; O.rdown = true; e.blocked = true; end
    elseif e.message == 0x205 and O.rdown then O.rdown = false; e.blocked = true; end
end
function O.on() return cfg().omni_bars ~= false; end
function O.draw()
    local M = C.MB;
    if not M.names then return; end                                  -- (the game's macros not found yet: the bar is there, its buttons empty)
    local held = (M.padrow or 0) ~= 0 and M.padrow or ((M.kbheld or 0) ~= 0 and not M.kother and M.kbheld or 0);
    if not E.editing() then drag = nil; end
    if cfg().ob_use == false then return; end                        -- (turned off: their keys still work)
    if cfg().ob_show == 'hold' and not E.editing() then
        if (M.a or 0) < 0.02 then return; end
        if held ~= 0 then O.last = held; end
        if E.panel() then group(1, M.a, held); group(2, M.a, held); else group(O.last or 1, M.a, O.last or 1); end
    else group(1, 1, held); group(2, 1, held); end
end
------------------------------------------------------------------ right-click a button: its picture
local function mine() return C.SHARE and C.SHARE.pictures() or {}; end   -- (the pictures in images\\custom: omnishare.lua)
-- /omni > Action bars > Edit buttons: every button of both bars, and every picture there is for it
O.sel = 0;
-- 'Change pictures', just over the bars while the mouse is on them or one of the game's macro menus is open
function O.handle()
    local H = O.hud;
    if not H or H.open or E.editing() or (O.X and O.X.keying) then return; end
    local now = os.clock();
    local x0, y0, x1, y1, tx, ty = 1e9, 1e9, -1e9, -1e9, nil, 1e9;
    for id, r in pairs(O.spots) do if id < 100 and now - r[4] < 0.5 then
        x0, y0, x1, y1 = min(x0, r[1]), min(y0, r[2]), max(x1, r[1] + r[3]), max(y1, r[2] + r[3]);
        if r[2] < ty - 1 then tx, ty = r[1] + r[3], r[2]; elseif r[2] <= ty + 1 then tx = max(tx, r[1] + r[3]); end
    end end
    if not tx then return; end
    local mx, my = imgui.GetMousePos();
    if mx >= x0 - 8 and mx <= x1 + 8 and my >= y0 - 44 and my <= y1 + 8 then O.near = now; end
    local macro = type(H.menu_now) == 'string' and H.menu_now:find('^mcr') ~= nil;
    if not macro and now - (O.near or -9) > 0.7 then return; end
    local k = max(0.8, min(2, tonumber(cfg().scale) or 1));
    local w, h = floor(142 * k), floor(28 * k);
    local cg = cfg();
    cg._pb_x, cg._pb_y = floor(tx - w), floor(max(2, ty - h - 8 * k));
    H.tools.window('OmniUI Pictures##omni_picbtn', '_pb_x', '_pb_y', w, h, function() return 0, 0; end, function(dl, x, y)
        if H.tools.tag(dl, 'pb_open', x, y, w, h, 'Edit buttons', 1.1 * k, true) then H.show('Edit buttons'); end
    end);
    cg._pb_x, cg._pb_y = nil, nil;
end
-- The macro itself: its name, its six lines. What you typed is kept for each button until it is saved, or the page turns
local MF = { drafts = {}, said = nil, at = -99 };
O.MF = MF;
local function draft(id, bk, pg)
    if MF.book ~= bk or MF.page ~= pg then MF.drafts, MF.book, MF.page = {}, bk, pg; end
    local d = MF.drafts[id];
    if d and not d.err and not d.touched and os.clock() - d.read > 2 then d = nil; end   -- (nothing typed: read again, it may have been changed in the game)
    if not d then
        local ok, e = pcall(C.mb_load, id);
        if not ok or not e then return nil; end
        d = e; d.read = os.clock();
        if O.fill and id < 100 and not (rawget(_G, 'JP') and rawget(_G, 'JP').active) then       -- (the game's phrases {Like this}, so a line that is changed keeps them)
            for l = 1, 6 do local r = d.raw and d.raw[l]; if type(r) == 'string' and r:find('\253', 1, true) then local t = O.fill.show(r); if not t:find('\253', 1, true) then d.lines[l], d.plain[l] = { t }, t; end end end
        end
        MF.drafts[id] = d;
    end
    return d;
end
local function blank(d) if (d.name[1] or ''):find('%S') then return false; end for l = 1, 6 do if (d.lines[l][1] or ''):find('%S') then return false; end end return true; end
local function changed(d) if d.name[1] ~= d.name0 or d.pasted then return true; end for l = 1, 6 do if d.lines[l][1] ~= d.plain[l] then return true; end end return false; end
local function said(t, bad) MF.said, MF.bad, MF.at = t, bad, os.clock(); end
function O.macro_form(dl, x, y, W, H, k, id, bk, pg)
    local lite = O.ORANGE[1];
    local tag = O.hud.tools.tag;
    local own = id >= 100;
    local tw = words(dl, 'omnihead', 26 * k, 'MACRO ', x, y, WH, 1, 0);
    local n1, n2 = O.X.name(id);
    words(dl, 'omnihead', 26 * k, n1 .. n2:upper(), x + tw, y, lite, 1, 0);
    local d = draft(id, bk, pg);
    if not d then words(dl, 'omni', 14 * k, 'Macros can only be edited once you are in the game.', x, y + 44 * k, GREY, 1, 0, W); return; end
    local px = 14.5 * k;
    local lw, rh = floor(58 * k), floor(max(24 * k, min(33 * k, (H - 146 * k) / 7)));   -- (closer together when the bars above take more room)
    local fh = min(27 * k, rh - 2);
    local yy = y + floor(40 * k);
    local p = E.sized('omni', px);
    local n = 0;
    if imgui.PushStyleColor and imgui.PushStyleVar then
        imgui.PushStyleColor(ImGuiCol_FrameBg, { 0.040, 0.100, 0.180, 1 }); imgui.PushStyleColor(ImGuiCol_Text, { 1, 1, 1, 1 }); imgui.PushStyleColor(ImGuiCol_Border, { 0.16, 0.30, 0.46, 1 }); n = 3;
        imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 0); imgui.PushStyleVar(ImGuiStyleVar_FrameBorderSize, 1);
    end
    local typing, live = false, nil;
    local function field(tag_, buf, most, fx, fy, fw, l)
        if l and O.fill and O.fill.under(id, fx, fy, fw, fh) and not O.fill.open_on(id, l) then   -- (under Tab's list: shown, not clicked)
            DL.RF(dl, fx, fy, fx + fw, fy + fh, U4(0.040, 0.100, 0.180, 1), 0);
            words(dl, 'omni', px, buf[1], fx + 4 * k, fy + 4 * k, WH, 1, 0, fw - 8 * k);
            return;
        end
        if O.pad and O.pad.item('mf_' .. tag_, 'button', fx, fy, fw, fh) then pcall(imgui.SetKeyboardFocusHere); end   -- (confirm: ready to type in)
        imgui.SetCursorScreenPos({ fx, fy });
        imgui.PushItemWidth(fw);
        if l and O.fill then O.fill.box('##omni_mf_' .. tag_ .. '_' .. id, buf, most, id, l, own); if imgui.IsItemActive() then live = l; end
        else imgui.InputText('##omni_mf_' .. tag_ .. '_' .. id, buf, most); end
        if imgui.IsItemActive() then typing = true; end
        imgui.PopItemWidth();
    end
    local ok, err = pcall(function()
        words(dl, 'omni', 13.5 * k, 'Name', x, yy + 5 * k, GREY, 1, 0);
        field('name', d.name, own and 13 or 9, x + lw, yy, floor(150 * k));
        for l = 1, 6 do
            local ly = yy + l * rh;
            words(dl, 'omni', 13.5 * k, 'Line ' .. l, x, ly + 5 * k, GREY, 1, 0);
            field('l' .. l, d.lines[l], own and 121 or O.fill and 241 or max(61, #d.plain[l] + 1), x + lw, ly, W - lw, l);
        end
        if O.fill then O.fill.draw(dl, id, d.lines, live ~= nil and O.fill.open_on(id, live), x + lw, yy + rh, W - lw, rh, k); end
    end);
    if n > 0 then imgui.PopStyleVar(2); imgui.PopStyleColor(3); end
    E.unsized(p);
    if not ok then error(err, 0); end
    local new = changed(d);
    d.touched = new or typing;
    if typing then d.read = os.clock(); end
    yy = yy + 7 * rh + floor(6 * k);
    local bw, bh, g = floor((W - 10 * k) / 3), floor(34 * k), floor(5 * k);
    if tag(dl, 'mac_save', x, yy, bw, bh, new and 'Save' or 'Saved', 1.15 * k, new) and new then
        local b2, p2 = C.mb_bookpage();
        if not own and (b2 ~= d.book or p2 ~= d.page) then said('The macro page changed. Click the button again.', true);
        else
            local fine, why, e = true, nil, d;
            if not own and O.fill then                               -- ({Phrases} back to the game's codes; 60 letters a line, a phrase counts as 6)
                e = {}; for q, v in pairs(d) do e[q] = v; end
                e.lines = {};
                for l = 1, 6 do
                    local t = d.lines[l][1];
                    if t ~= d.plain[l] then t = O.fill.codes(t); if #t > 60 then fine, why = false, ('line %d is %d letters too long.'):format(l, #t - 60); end end
                    e.lines[l] = { t };
                end
            end
            if fine then fine, why = C.mb_save(e); end
            if fine then if blank(d) then O.drop_icon(id); end MF.drafts[id] = nil; said('Saved.'); else said('Not saved: ' .. tostring(why), true); end
        end
    end
    if tag(dl, 'mac_test', x + bw + g, yy, bw, bh, 'Try it', 1.15 * k) then
        local t = {};
        for l = 1, 6 do if d.lines[l][1]:match('%S') then t[#t + 1] = O.fill and O.fill.plain(d.lines[l][1]) or d.lines[l][1]; end end
        pcall(C.mb_play, t);
    end
    if tag(dl, 'mac_undo', x + 2 * (bw + g), yy, bw, bh, 'Undo', 1.15 * k) then MF.drafts[id] = nil; said('Back to how it was.'); end
    yy = yy + bh + g;
    if tag(dl, 'mac_copy', x, yy, bw, bh, 'Copy', 1.05 * k) then
        MF.copy = { name = d.name[1], lines = {}, raw = {}, plain = {} };
        for l = 1, 6 do MF.copy.lines[l], MF.copy.raw[l], MF.copy.plain[l] = d.lines[l][1], d.raw[l], d.plain[l]; end
        said('Copied. Click another button, then Paste.');
    end
    if tag(dl, 'mac_paste', x + bw + g, yy, bw, bh, 'Paste', 1.05 * k) then
        if MF.copy then
            local c = MF.copy;
            d.name, d.pasted = { c.name }, true;
            for l = 1, 6 do d.lines[l], d.raw[l], d.plain[l] = { own and O.fill and O.fill.plain(c.lines[l]) or c.lines[l] }, c.raw[l], c.plain[l]; end
            said('Pasted. Press Save to keep it.');
        else said('Nothing copied yet.', true); end
    end
    if tag(dl, 'mac_clear', x + 2 * (bw + g), yy, bw, bh, 'Clear', 1.05 * k) then
        d.name = { '' }; for l = 1, 6 do d.lines[l] = { '' }; end
        if changed(d) then said('Emptied, its picture too. Press Save to keep it that way.');
        else O.drop_icon(id); said('Emptied.'); end                  -- (no macro on it already: only a picture left)
    end
    yy = yy + bh + floor(9 * k);
    local fresh = MF.said and os.clock() - MF.at < 5;
    words(dl, 'omni', 13 * k, fresh and MF.said or own and 'Name: up to 12 letters. Lines: up to 120. Tab fills in a skill, spell or phrase.' or 'Name: up to 8 letters. Lines: up to 60. Tab fills in a skill, spell or phrase.', x, yy, fresh and (MF.bad and { 1, 0.45, 0.42 } or lite) or GREY, 1, 0, W);
end
-- The game's own Edit Macro: this page opens instead, and the game's menus are backed out of, as with your cancel key
local ED = { at = -9, left = 0 };
local OPENS = { 'mcr1edit', 'mcr2edit', 'mcr1edlo', 'mcr2edlo', 'macro' };
function O.game_editor()
    local g = vana and vana.gameui;
    local now = os.clock();
    if not (g and g.window and g.press) or cfg().ob_medit == false or (now - ED.at < 0.12 and now >= ED.at) then return; end
    ED.at = now;
    local up = nil;
    for _, n in ipairs(OPENS) do local w = g.window(n); if w and not w.closing then up = n; if w.focused then break; end end end
    if up and not ED.up and C.mb_canedit and C.mb_canedit() then
        O.sel = up:find('2') and 10 + (O.sel or 0) % 10 or (O.sel or 0) % 10;
        O.hud.show('Edit buttons');
        ED.left = 8;
    end
    ED.up = up ~= nil;
    if ED.left > 0 then
        ED.left = ED.left - 1;
        local at = nil;
        for _, n in ipairs(g.windows() or {}) do local w = g.window(n); if w and w.focused and not w.closing and (n:find('^mcr') or n == 'macro' or n == 'menuwind') then at = n; end end
        if at then pcall(g.press, at, nil, 'cancel'); elseif not up then ED.left = 0; end
    end
end
function O.pictures(dl, x, y, W, H, k)
    local lite, deep = O.ORANGE[1], O.ORANGE[2];
    if O.X.home then O.sel = O.X.home(O.sel); end                     -- (its button in the layout you use)
    local id = O.sel;
    local gap = floor(6 * k);
    local lab = floor(52 * k);
    local s = floor(min(50 * k, (W - lab - 9 * gap) / 10));
    do local h = O.X.header(dl, x, y, W, k); y, H = y + h, H - h; end
    if O.X.pick_book then O.X.book_list(dl, x, y, W, H, k); return; end
    local high = 2 * (s + gap);
    local bars = id >= 100;
    if bars then high = O.X.buttons(dl, x, y, W, k, gap); end
    for g = 1, bars and 0 or 2 do
        local yy = y + (g - 1) * (s + gap);
        words(dl, 'omnihead', 24 * k, g == 1 and 'CTRL' or 'ALT', x + lab - 10 * k, yy + s / 2 - 13 * k, g == floor(id / 10) + 1 and lite or GREY, 1, 1);
        for b = 0, 9 do
            local n = (g - 1) * 10 + b;
            local bx = x + lab + b * (s + gap);
            imgui.SetCursorScreenPos({ bx, yy });
            if imgui.InvisibleButton('##omni_pb_' .. n, { s, s }) then O.sel = n; end
            local hov = imgui.IsItemHovered();
            if O.pad and O.pad.item('pb_' .. n, 'button', bx, yy, s, s) then O.sel = n; end
            button(dl, g, b, bx, yy, s, 1, nil, { edit = true });
            if n == id then DL.R(dl, bx - 2, yy - 2, bx + s + 2, yy + s + 2, U4(1, 1, 1, 1), 0, 0, 3); elseif hov then DL.R(dl, bx - 1, yy - 1, bx + s + 1, yy + s + 1, U4(lite[1], lite[2], lite[3], 1), 0, 0, 2); end
        end
    end
    local tag = O.hud.tools.tag;
    id = O.X.real(O.sel);                                            -- (from here on: the macro it plays)
    local bk, pg = nil, nil; pcall(function() bk, pg = C.mb_bookpage(); end);
    if id >= 100 then bk, pg = 'own', O.X.now; end
    local yy = y + high + floor(10 * k);
    O.macro_form(dl, x, yy, floor(W * 0.46), y + H - yy, k, id, bk, pg);
    -- its picture, at the right
    x, W = x + floor(W * 0.46) + floor(26 * k), W - floor(W * 0.46) - floor(26 * k);
    DL.RF(dl, x - 14 * k, yy, x - 13 * k, y + H, U4(0.30, 0.45, 0.65, 0.35), 0);
    local now = O.icon(id);
    words(dl, 'omnihead', 26 * k, 'PICTURE', x, yy, WH, 1, 0);
    if tag(dl, 'pic_auto', x + W - 160 * k, yy, 160 * k, 30 * k, 'Choose it by itself', 1.05 * k, now == nil) then O.set_icon(id, nil); end
    if tag(dl, 'pic_add', x + W - 312 * k, yy, 146 * k, 30 * k, 'Import a picture', 1.05 * k) then   -- (from anywhere on the PC: copied in, and on this button at once)
        local f, why = C.SHARE.add_picture();
        if f then O.set_icon(id, 'custom/' .. f); O.shelf_, O.pic_say = 'From a folder', nil; elseif why then O.pic_say = { why, os.clock() }; end
    end
    yy = yy + floor(40 * k);
    if not O.jobpics then
        O.jobpics, O.basics = {}, {};
        for n = 1, 22 do O.jobpics[n] = 'jobs/' .. E.jobs[n]:lower(); end
        for n, b in ipairs(O.BASIC) do O.basics[n] = 'basic/' .. b; end
    end
    local cust = {};
    for n, f in ipairs(O.own_pictures()) do cust[n] = 'custom/' .. f; end
    -- which pictures: yours by the sheet, or the jobs and the basic ones
    O.shelf_ = O.shelf_ or 'Icons 1';
    local fx = x;
    for _, q in ipairs({ { 'Icons 1', 'Set 1' }, { 'Icons 2', 'Set 2' }, { 'Icons 3', 'Set 3' }, { 'Icons 4', 'Set 4' }, { 'Jobs and basic', 'Basic' }, { 'From a folder', 'My own' } }) do
        local t = q[1];
        local tw = floor(O.width('omni', 13 * k, q[2]) + 24 * k);
        if tag(dl, 'pic_t' .. t, fx, yy, tw, 28 * k, q[2], 1.08 * k, O.shelf_ == t) then O.shelf_ = t; end
        fx = fx + tw + 5 * k;
    end
    yy = yy + floor(38 * k);
    if O.pic_say and os.clock() - O.pic_say[2] < 8 then words(dl, 'omni', 13 * k, O.pic_say[1], x, yy, { 1.0, 0.55, 0.45 }, 1, 0, W); yy = yy + floor(22 * k); end
    local set = nil;
    for _, m in ipairs(O.MINE) do if m[1] == O.shelf_ then
        if not m.list then m.list = {}; for r, n in ipairs(m[3]) do for c = 0, n - 1 do m.list[#m.list + 1] = ('mine/%d.%d.%d'):format(m[2], r - 1 + (m[4] or 0), c); end end end
        set = m.list;
    end end
    if O.shelf_ == 'From a folder' then set = cust; end
    local per = 12;
    if set then                                                      -- (as big as they fit)
        per = 8;
        while per < 24 and math.ceil(#set / per) * floor(W / per) > y + H - yy do per = per + 1; end
    end
    local cell = set and floor(min(W / per, 64 * k)) or floor(min(W / per, (y + H - yy - 2 * 32 * k) / 7));
    per = floor(W / cell);
    local function shelf(title, list, rows, none)
        if title then words(dl, 'omnihead', 21 * k, title, x, yy, lite, 1, 0); yy = yy + floor(26 * k); end
        if #list == 0 then words(dl, 'omni', 13 * k, none, x, yy + 4 * k, GREY, 1, 0, W); end
        for n = 1, min(#list, rows * per) do
            local cx, cy = x + ((n - 1) % per) * cell, yy + floor((n - 1) / per) * cell;
            imgui.SetCursorScreenPos({ cx, cy });
            if imgui.InvisibleButton('##omni_pp_' .. list[n], { cell - 2, cell - 2 }) then O.set_icon(id, list[n]); end
            local hov, on = imgui.IsItemHovered(), now == list[n];
            if O.pad and O.pad.item('pp_' .. list[n], 'button', cx, cy, cell - 2, cell - 2) then O.set_icon(id, list[n]); end
            if hov or on then DL.RF(dl, cx, cy, cx + cell - 2, cy + cell - 2, U4(deep[1], deep[2], deep[3], on and 0.75 or 0.40), 0); end
            local t = load(list[n], cell - 8);
            if t then DL.I(dl, t.ptr, cx + 3, cy + 3, cx + cell - 5, cy + cell - 5, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
            if on then DL.R(dl, cx, cy, cx + cell - 2, cy + cell - 2, U4(1, 1, 1, 1), 0, 0, 2); end
        end
        yy = yy + math.ceil(min(max(#list, 1), rows * per) / per) * cell + floor(4 * k);
    end
    if set then shelf(nil, set, 99, 'Press Import a picture to add your own.');
    else shelf('JOBS', O.jobpics, 99); shelf('BASIC', O.basics, 99); end
end
function O.shift() local ok, v = pcall(C.mb_key, 0x10); return ok and v == true; end
O.own_pictures = mine;
function O.picker()
    local P = O.pick;
    if not P then return; end
    if not O.keep_pick and O.hud and O.hud.show then E.EDIT.on = false; O.sel, O.pick = P.id, nil; O.hud.show('Edit buttons'); return; end   -- (in the /omni window; while the layout is being edited, a window of its own)
    local k = max(0.8, min(2, tonumber(cfg().scale) or 1));
    local cell, pad = floor(46 * k), floor(16 * k);
    local W, H = 12 * cell + 2 * pad, floor(100 * k) + 9 * cell + floor(3 * 30 * k) + floor(48 * k) + floor(40 * k);
    local SW, SH = E.screen();
    imgui.SetNextWindowSize({ W, H }, ImGuiCond_Always);
    imgui.SetNextWindowPos({ floor(SW / 2 - W / 2), floor(max(10, SH * 0.42 - H / 2)) }, ImGuiCond_Appearing);
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0.035, 0.082, 0.157, 0.97 });
    imgui.PushStyleColor(ImGuiCol_Border, { 0, 0, 0, 1 });
    if imgui.Begin('OmniUI Icon##omni_icon', { true }, bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings)) then
        local ok, err = pcall(function()
            local dl = imgui.GetWindowDrawList();
            local x0, y0 = imgui.GetWindowPos();
            local lite, deep = O.ORANGE[1], O.ORANGE[2];
            local id, now = P.id, O.icon(P.id);
            local x, y = x0 + pad, y0 + floor(12 * k);
            local function press(name, tag, bx, by, bw, bh, hot)
                imgui.SetCursorScreenPos({ bx, by });
                local hit = imgui.InvisibleButton('##omni_ic_' .. tag, { bw, bh });
                local hov = imgui.IsItemHovered();
                local c = hot and deep or { 0.075, 0.170, 0.290 };
                local u = hov and 1.25 or 1;
                DL.RF(dl, bx, by, bx + bw, by + bh, U4(min(1, c[1] * u), min(1, c[2] * u), min(1, c[3] * u), 1), 0);
                DL.R(dl, bx, by, bx + bw, by + bh, U4(0, 0, 0, 1), 0, 0, 1);
                words(dl, 'omni', 14 * k, name, bx + bw / 2, by + bh / 2 - 9 * k, WH, 1, 0.5, bw - 8);
                return hit;
            end
            button(dl, floor(id / 10) + 1, id % 10, x, y, floor(68 * k), 1, nil, { edit = true });
            local tx = x + floor(82 * k);
            local tw = words(dl, 'omnihead', 28 * k, 'BUTTON ', tx, y, WH, 1, 0);
            words(dl, 'omnihead', 28 * k, 'ICON', tx + tw, y, lite, 1, 0);
            words(dl, 'omni', 14 * k, (id < 10 and 'Ctrl ' or 'Alt ') .. (id % 10 + 1) % 10 .. '   ' .. (C.MB.names[id] or ''), tx, y + 36 * k, GREY, 1, 0, 200 * k);
            local bw, bh = floor(104 * k), floor(34 * k);
            local bx = x0 + W - pad - bw;
            if press('Done', 'done', bx, y, bw, bh, true) then O.pick = nil; end
            if press('Automatic', 'auto', bx - bw - 6, y, bw, bh, now == nil) then O.set_icon(id, nil); end
            if press('Edit macro', 'macro', bx, y + bh + 6, bw, bh) then O.pick = nil; pcall(C.mb_edit_open, id); end
            y = y + floor(84 * k);
            local bc = floor((W - 2 * pad - 10 * k) / 20);           -- (every button of both bars: one click to the next)
            for n = 0, 19 do
                local cx = x + n * bc + (n > 9 and floor(10 * k) or 0);
                imgui.SetCursorScreenPos({ cx, y });
                if imgui.InvisibleButton('##omni_btn_' .. n, { bc - 2, bc - 2 }) then P.id = n; end
                button(dl, floor(n / 10) + 1, n % 10, cx, y, bc - 2, 1, nil, { edit = true, pick = n == id, bare = true });
            end
            y = y + floor(38 * k);
            local function shelf(title, list, rows, none)
                words(dl, 'omnihead', 21 * k, title, x, y + 4 * k, lite, 1, 0);
                y = y + floor(30 * k);
                if #list == 0 then words(dl, 'omni', 13 * k, none, x, y + 6 * k, GREY, 1, 0, W - 2 * pad); end
                for n = 1, min(#list, rows * 12) do
                    local cx, cy = x + ((n - 1) % 12) * cell, y + floor((n - 1) / 12) * cell;
                    imgui.SetCursorScreenPos({ cx, cy });
                    if imgui.InvisibleButton('##omni_pic_' .. list[n], { cell - 2, cell - 2 }) then O.set_icon(id, list[n]); end
                    local hov, on = imgui.IsItemHovered(), now == list[n];
                    if hov or on then DL.RF(dl, cx, cy, cx + cell - 2, cy + cell - 2, U4(deep[1], deep[2], deep[3], on and 0.55 or 0.28), 0); end
                    local t = load(list[n], cell - 8);
                    if t then DL.I(dl, t.ptr, cx + 3, cy + 3, cx + cell - 5, cy + cell - 5, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
                    if on then DL.R(dl, cx, cy, cx + cell - 2, cy + cell - 2, U4(lite[1], lite[2], lite[3], 1), 0, 0, 2); end
                end
                y = y + rows * cell;
            end
            if not O.jobpics then
                O.jobpics, O.basics = {}, {};
                for n = 1, 22 do O.jobpics[n] = 'jobs/' .. E.jobs[n]:lower(); end
                for n, b in ipairs(O.BASIC) do O.basics[n] = 'basic/' .. b; end
            end
            local cust = {};
            for n, f in ipairs(mine()) do cust[n] = 'custom/' .. f; end
            shelf('JOBS', O.jobpics, 2);
            shelf('BASIC', O.basics, 5);
            shelf('YOUR OWN', cust, 2, 'Import your own under Action bars, Edit buttons.');
        end);
        if not ok then E.err('omniicons', err); O.pick = nil; print('OmniUI: the icon window could not open: ' .. tostring(err)); end
    end
    imgui.End();
    imgui.PopStyleColor(2);
end
-- the settings: its own, and the old look's left out while this one is on
local OLD = { ['##yui_mbboth'] = true, ['##yui_mbtx'] = true, ['##yui_mbnum'] = true, ['##yui_mbarsc'] = true, ['##yui_mbtt'] = true };
function O.rows(switch, slider, pick, hint, press)
    switch('##yui_obon', 'OmniUI look', 'omni_bars', "On: square buttons in two groups, Ctrl and Alt, laid out as you like. Off: OmniUI's own bar.");
    pick('##yui_obsh', 'Show them', 'ob_show', { { 'always', 'Always' }, { 'hold', 'While Ctrl or Alt is held' } });
    pick('##yui_obpic', 'Ability pictures', 'ob_pic', { { 'job', 'Job icon' }, { 'buff', 'Buff icon' } });
    switch('##yui_objh', 'Party health in job colors', 'omni_jobhp', 'Every job has its own color.');
    pick('##yui_obti', 'Highlights', 'ob_tint', { { 'orange', 'Theme color' }, { 'job', 'My job' }, { 'own', 'My own' } });
    slider('##yui_ob1s', 'Ctrl size', 'ob1_size', 0.4, 2.5, 0.05, '%.2fx');
    slider('##yui_ob2s', 'Alt size', 'ob2_size', 0.4, 2.5, 0.05, '%.2fx');
    slider('##yui_obg', 'Space between', 'ob_gap', 0, 30, 1, '%.0f');
    switch('##yui_obn', 'Names', 'ob_names', 'The macro names on the buttons.');
    switch('##yui_obk', 'Numbers', 'ob_keys', 'The key of each button, 1 to 0, in its corner.');
    switch('##yui_obe', 'Empty buttons', 'ob_empty', 'Off: a macro with nothing in it has no button.');
    switch('##yui_obl', 'Ctrl and Alt words', 'ob_label', 'The word beside or over each group.');
    if press('Change button icons##yui_obic', { E.row_w(), 0 }, true) then O.pick = { id = 0 }; end
    for _, l in ipairs(O.LAYOUTS) do
        if press(l[2] .. '##yui_obp' .. l[1], { E.row_w(), 0 }, true) then O.preset(l[1]); cfg().ob_layout = l[1]; E.save(); end
    end
    hint('The four buttons put every macro back in that shape. To make your own, press Edit mode and drag the buttons one by one: a button dropped on another swaps with it. Click a button to use it. Right-click it, or Shift and click, to choose its icon or edit its macro.');
    return function(id, ...) if not OLD[id] then return switch(id, ...); end end, function(id, ...) if not OLD[id] then return slider(id, ...); end end;
end
function O.init(env)
    O.C = env.C;
    E, C, cfg, imgui, DL, U4 = env, env.C, env.cfg, env.imgui, env.DL, env.U4;
    local N, Z = env.EDIT.NAMES, env.EDIT.SIZE;
    N.ob1_x, N.ob2_x, Z.ob1_x, Z.ob2_x = 'Ctrl bar', 'Alt bar', { 'ob1_size', 0.4, 2.5 }, { 'ob2_size', 0.4, 2.5 };
    local listed = env.EDIT.listed;
    env.EDIT.listed = function(k) if k == 'ob1_x' or k == 'ob2_x' then return cfg().macrobar ~= false and cfg().ob_use ~= false; elseif k == 'om_x' then return O.meter ~= nil and O.meter.on(); elseif O.hud and O.hud.KEYS[k] then return O.hud.on(O.hud.KEYS[k]); end return listed(k); end;
    local okm, m = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnimeter.lua');   -- (the damage meter's look)
    if okm and type(m) == 'table' then O.meter = m; m.init(env, O); else E.err('omnimeter', m); end
    local okh, h = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnihud.lua');   -- (you, party, enemies, treasure, compass)
    if okh and type(h) == 'table' then O.hud = h; h.init(env, O); else E.err('omnihud', h); end
    local okb, b = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnimob.lua');   -- (the monster card)
    if okb and type(b) == 'table' then O.mob = b; b.init(env, O); else E.err('omnimob', b); end
    local okz, z = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnizone.lua');   -- (the loading screen and the zone's name)
    if okz and type(z) == 'table' and O.hud then O.zone = z; z.init(env, O); else E.err('omnizone', z); end
    local okl, lk = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnilooks.lua');   -- (before and after: what is changed outside OmniUI's own pieces)
    if okl and type(lk) == 'table' and O.hud then O.looks = lk; lk.init(env, O); else E.err('omnilooks', lk); end
    local okf, fl = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnifill.lua');   -- (Tab in the macro editor)
    if okf and type(fl) == 'table' then O.fill = fl; fl.init(env, O); else E.err('omnifill', fl); end
    local okd, pd = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnipad.lua');   -- (the controller in /omni)
    if okd and type(pd) == 'table' and O.hud then O.pad = pd; pd.init(env, O); else E.err('omnipad', pd); end
    local okp, pts = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnipoints.lua');   -- (sparks, accolades, gil and Dynamis time under the map)
    if okp and type(pts) == 'table' and O.hud then O.points = pts; pts.init(env, O); else E.err('omnipoints', pts); end
    local okx, x = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omnikeys.lua');   -- (the bars with keys of their own, and the controller's cross bar)
    if okx and type(x) == 'table' and O.hud then O.X = x; x.init(env, O); else E.err('omnikeys', x); end
    local oka, af = pcall(dofile, E.root .. (E.root:find('\\', 1, true) and '\\' or '/') .. 'omniafk.lua');   -- (the screen while you are away)
    if oka and type(af) == 'table' then O.afk = af; af.init(env, O); else E.err('omniafk', af); end
    pcall(ashita.events.register, 'mouse', 'omnibars_mouse', function(e) local ok, err = pcall(O.mouse, e); if not ok then E.err('omnibars mouse', err); end end);
    local bar = C.macrobar;
    C.macrobar = function(...)
        bar(...);
        if O.hud then O.hud.frame(); end
        if (cfg().macrobar ~= false) and not YUI_MAPCOVER then O.draw(); if O.X and not (O.X.dead and os.clock() < O.X.dead) then local okx_, ex_ = pcall(O.X.frame); if okx_ then O.X.dead = nil; else O.X.fails = (O.X.fails or 0) + 1; O.X.dead = os.clock() + min(60, 2 ^ O.X.fails); pcall(O.X.rebind, true); if not O.X.why then E.err('omnikeys', ex_); print('OmniUI: the action bars had a problem and will try again: ' .. tostring(ex_)); end O.X.why = ex_; end end local ok, err = pcall(O.picker); if not ok then O.pick = nil; E.err('omniicons', err); print('OmniUI: the icon window could not open: ' .. tostring(err)); end end
        do local okg, eg = pcall(O.game_editor); if not okg and not ED.bad then ED.bad = true; E.err('omnibars game editor', eg); end end
        if (cfg().macrobar ~= false) and not YUI_MAPCOVER then local ok, err = pcall(O.handle); if not ok then E.err('omnibars handle', err); end end
        if O.hud then O.hud.late(); end
    end;
end
return O;
