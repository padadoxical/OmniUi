-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnikeys.lua : OmniUI's own action bars. Up to six bars of twelve buttons with a key each (point at a button, press the key),
-- and a cross bar for a controller (hold L2, R2 or both: the D-pad and the four face buttons). Every button holds a macro of
-- its own, kept in OmniUI's settings and changed with the game's macro book. One press plays one macro, as the game's own does.
-- Part of OmniUI (GPL-3.0; see LICENSE, NOTICE and README.md).
local X = { keying = false };
local E, O, H, C, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local WH, GREY, SOFT, RED = { 1, 1, 1 }, { 0.62, 0.66, 0.74 }, { 0.80, 0.85, 0.92 }, { 1, 0.45, 0.42 };
local BARS, MOST, SIZE = 6, 12, 68;
local function most(b) return b == 1 and 20 or MOST; end              -- (bar 1 is your macro page: Ctrl's ten, then Alt's ten)
X.SHAPES = { { 12, '12 wide' }, { 10, '10 wide' }, { 6, '6 wide' }, { 5, '5 wide' }, { 4, '4 wide' }, { 3, '3 wide' }, { 2, '2 wide' }, { 1, '1 wide' } };
X.DEFAULTS = { ob_use = true, ox_cross = false, ox0_size = 1.0, ox0_sets = 1, ox0_show = 'always', ox0_pad = 'ps', ox0_type = 'auto', ox0_set = 1, ox0_look = 'one', ox0_lr = 'game', ox0_r1 = true };
for b = 1, BARS do X.DEFAULTS['ox' .. b], X.DEFAULTS['ox' .. b .. '_n'], X.DEFAULTS['ox' .. b .. '_shape'], X.DEFAULTS['ox' .. b .. '_size'], X.DEFAULTS['ox' .. b .. '_show'] = false, 12, (b == 2 or b == 3) and 6 or 12, 1.0, 'always'; end

------------------------------------------------------------------ the buttons: bar b (1 to 6) button k (0 to 11) is 100 b + k; the cross
-- bar's set s, hold h (1 L2, 2 R2, 3 both), button k (0 to 7) is 1000 + 100 (s - 1) + 10 (h - 1) + k; R1's four are 1030 to 1033
function X.own(id) return (tonumber(id) or 0) >= 100; end
local function each(f)
    for b = 1, BARS do for k = 0, most(b) - 1 do f(100 * b + k); end end
    for s = 0, 2 do for h = 0, 2 do for k = 0, 7 do f(1000 + 100 * s + 10 * h + k); end end end
    for k = 0, 3 do f(1030 + k); end
end
function X.key_of_set()                                              -- (whose buttons these are: this macro book's, this book and page's, or always the same)
    local by, M = cfg().ox_by, C.MB;
    if by == 'none' then return 'all'; end
    if M.book then X.bk, X.pg = M.book, M.page; end
    if not X.bk then return nil; end                                 -- (not known yet: none, rather than another book's)
    return by == 'page' and ('b%dp%d'):format(X.bk, X.pg or 1) or 'b' .. X.bk;
end
function X.plate(dl, x0, y0, x1, y1) DL.RF(dl, x0, y0, x1, y1, U4(0.045, 0.120, 0.215, 0.92), 0); end   -- (a row's ground)
function X.same(b) return cfg()['ox' .. b .. '_all'] == true; end    -- (a bar that is the same on every book and page)
local function shelf(make, id)
    local k = X.now;
    if k and id and id >= 200 and id < 1000 and X.same(floor(id / 100)) then k = 'all'; end
    if not k then return nil; end
    local c = cfg();
    if type(c.ox_sets) ~= 'table' then if not make then return nil; end c.ox_sets = {}; end
    if type(c.ox_sets[k]) ~= 'table' then if not make then return nil; end c.ox_sets[k] = {}; end
    return c.ox_sets[k];
end
-- One macro, every layout. The cross bar's set 1 is a whole macro page: L2 your Ctrl 1 to 8, R2 your Alt 1 to 8, R1 Ctrl 9, 0 and Alt 9, 0;
-- L2 and R2 together are four more, on the face buttons (bar 2's 5 to 8). Its sets 2 and 3 are bars 3 to 6. (ox_link; off: each has its own)
local function twin(id)                                              -- (a cross bar's button -> its bar's, and the other way; nil: it has none)
    if id >= 1000 then
        local n = id - 1000;
        local s, h, k = floor(n / 100), floor(n / 10) % 10, n % 10;
        if s == 0 then
            if h < 2 then return 100 + 10 * h + k; elseif h == 2 then return 200 + k; end
            return (k < 2 and 108 or 116) + k;
        end
        if h < 2 then return 100 * (2 * s + 1 + h) + k; end
        return k < 4 and 100 * (2 * s + 1) + 8 + k or 100 * (2 * s + 2) + 4 + k;
    end
    local b, k = floor(id / 100), id % 100;
    if b == 1 then local n, r = k % 10, floor(k / 10); return n < 8 and 1000 + 10 * r + n or 1022 + n + 2 * r; end
    if b == 2 then return k < 8 and 1020 + k or nil; end
    local s, two = floor((b - 1) / 2), (b - 1) % 2;
    return 1000 + 100 * s + (k < 8 and 10 * two + k or 20 + 4 * two + k - 8);
end
local FOUR3 = { [0] = 1022, 1023, 1026, 1027 };
local function twin3(id)                                             -- (as 0.9.38 had it)
    if id >= 1000 then
        local n = id - 1000;
        local s, h, k = floor(n / 100), floor(n / 10) % 10, n % 10;
        if s == 0 then
            if h < 2 then return 100 + 10 * h + k; end
            if k % 4 < 2 then return (k < 4 and 108 or 114) + k; end
            return 200 + (k < 4 and k - 2 or k - 4);
        end
        if h < 2 then return 100 * (2 * s + 1 + h) + k; end
        return k < 4 and 100 * (2 * s + 1) + 8 + k or 100 * (2 * s + 2) + 4 + k;
    end
    local b, k = floor(id / 100), id % 100;
    if b == 1 then local n = k % 10; return (n < 8 and 1000 + 10 * floor(k / 10) + n) or 1012 + n + 4 * floor(k / 10); end
    if b == 2 then return FOUR3[k]; end
    local s, two = floor((b - 1) / 2), (b - 1) % 2;
    return 1000 + 100 * s + (k < 8 and 10 * two + k or 20 + 4 * two + k - 8);
end
local function twin2(id) local n = id - 1000; local b, h, q = 2 * floor(n / 100) + 1, floor(n / 10) % 10, n % 10; if h < 2 then return 100 * (b + h) + q; end return q < 4 and 100 * b + 8 + q or 100 * (b + 1) + 4 + q; end   -- (as 0.9.37 had it)
local function was_twin(id) local n = id - 1000; local i = 24 * floor(n / 100) + 8 * (floor(n / 10) % 10) + n % 10; return 100 * (floor(i / 12) + 1) + i % 12; end   -- (as 0.9.36 had it)
X.twin = twin;
function X.linked() return cfg().ox_link == true; end
local function kept(id) return id >= 1000 and X.linked() and twin(id) or id; end   -- (where its macro is kept)
function X.to_three(c, sets)                                         -- (bar 1 grew to your whole macro page: what was yours on it, and the Alt row's keys, go along)
    c.ox_twin = 3;
    local keys, own2, went = type(c.ox_keys) == 'table' and c.ox_keys or {}, {}, {};
    for _, t in pairs(sets) do if type(t) == 'table' then
        if c.ox_cross == true and c.ox_link == true then             -- (played on the cross bar: every macro stays under its button)
            local new = {};
            for s = 0, 2 do for h = 0, 2 do for q = 0, 7 do local id = 1000 + 100 * s + 10 * h + q; new['m' .. twin3(id)] = t['m' .. twin2(id)]; end end end
            for b = 1, BARS do for q = 0, most(b) - 1 do t['m' .. (100 * b + q)] = new['m' .. (100 * b + q)]; end end
        else
            for _, m in ipairs({ 'm110', 'm111' }) do
                if t[m] ~= nil then for q = 0, MOST - 1 do if t['m' .. (200 + q)] == nil then t['m' .. (200 + q)], t[m] = t[m], nil; went[m] = 'm' .. (200 + q); break; end end end
            end
        end
        for q = 0, MOST - 1 do if t['m' .. (200 + q)] ~= nil then own2[q] = true; end end
    end end
    local was = {}; for m, s in pairs(keys) do was[m] = s; end
    keys.m110, keys.m111 = nil, nil;
    for q = 0, 9 do if was['m' .. (200 + q)] and not own2[q] then keys['m' .. (110 + q)], keys['m' .. (200 + q)] = was['m' .. (200 + q)], nil; end end
    for m, to in pairs(went) do if was[m] and not keys[to] then keys[to] = was[m]; end end
    if c.ox_layout == 'keys' or c.ox_picked then c.ox1_n, c.ox1_shape, c.ox1_x, c.ox2 = 15, 5, -1, c.ox2 == true and next(own2) ~= nil; end
    if c.ox0_size == nil or c.ox0_size == 1 then c.ox0_size = tonumber(c.ob1_size) or 1; end
    if c.ox0_look ~= 'two' then c.ox0_x = -1; end
    if type(c.ox_had) == 'table' then c.ox_had[2] = next(own2) ~= nil and c.ox_had[2] or false; end
    X.now = nil;
    E.save();
end
function X.to_four(c, sets)                                          -- (R1 has a row of its own now, and both held is eight more)
    c.ox_twin = 4;
    local any = false;
    for _, t in pairs(sets) do if type(t) == 'table' then
        any = any or next(t) ~= nil;
        if c.ox_cross == true and c.ox_link == true then             -- (an extra one stays under its button)
            local a, b, d, e = t.m200, t.m201, t.m202, t.m203;
            if (a or b or d or e) and not (t.m204 or t.m205 or t.m206 or t.m207) then t.m200, t.m201, t.m202, t.m203, t.m206, t.m207 = nil, nil, a, b, d, e; end
        end
    end end
    if not any and (c.ox_by == nil or c.ox_by == 'book') then c.ox_by = 'page'; end   -- (every button goes with your macro page)
    if c.ox0_look ~= 'two' then c.ox0_x = -1; end
    X.now = nil;
    E.save();
end
function X.link_step()                                               -- (sharing turned on or off: nobody's macros are lost by it)
    local c = cfg();
    local sets = type(c.ox_sets) == 'table' and c.ox_sets or {};
    if c.ox_twin ~= 2 and c.ox_twin ~= 3 and c.ox_twin ~= 4 then                                           -- (someone who plays on the cross bar alone: every macro stays under the button it was on)
        c.ox_twin = 2;
        local keys = false; for b = 1, BARS do keys = keys or c['ox' .. b] == true; end
        if c.ox_link == true and c.ox_was == true and c.ox_cross == true and not keys then
            for _, t in pairs(sets) do if type(t) == 'table' then
                local new = {};
                for s = 0, 2 do for h = 0, 2 do for q = 0, 7 do local id = 1000 + 100 * s + 10 * h + q; new['m' .. twin2(id)] = t['m' .. was_twin(id)]; end end end
                for b = 1, BARS do for q = 0, MOST - 1 do local m = 'm' .. (100 * b + q); t[m] = new[m]; end end
            end end
            X.now = nil;
        end
    end
    if c.ox_twin == 2 then X.to_three(c, sets); end
    if c.ox_twin == 3 then X.to_four(c, sets); end
    if c.ox_link == nil then                                         -- (never asked: shared, unless both already have a different macro on one button)
        c.ox_link = true;
        for _, t in pairs(sets) do for m, s in pairs(type(t) == 'table' and t or {}) do
            local id = tonumber(m:sub(2));
            local o = id and id >= 1000 and t['m' .. twin(id)];
            if o and type(s) == 'table' and (o.n ~= s.n or table.concat(o.l or {}, '\n') ~= table.concat(s.l or {}, '\n')) then c.ox_link = false; end
        end end
    end
    if c.ox_link == c.ox_was then return; end
    local first = c.ox_was == nil;
    c.ox_was = c.ox_link;
    if c.ox_link or not first then                                   -- (an empty button takes the other bar's; one that has a macro keeps it)
        for _, t in pairs(sets) do if type(t) == 'table' then
            for s = 0, 2 do for h = 0, s == 0 and 3 or 2 do for k = 0, h == 3 and 3 or 7 do
                local pad = 1000 + 100 * s + 10 * h + k;
                local to, from = 'm' .. twin(pad), 'm' .. pad;
                if not c.ox_link then to, from = from, to; end
                local q = t[from];
                if type(q) == 'table' and t[to] == nil then local l = {}; for i = 1, 6 do l[i] = q.l and q.l[i] or ''; end t[to] = { n = q.n, l = l, p = q.p }; end
            end end end
        end end
    end
    X.now = nil;                                                     -- (every button read again)
    E.save();
end
function X.slot(id) local t = shelf(nil, kept(id)); local s = t and t['m' .. kept(id)]; return type(s) == 'table' and s or nil; end
-- Bar 1 is your macro page: Ctrl 1 to 0, then Alt 1 to 0, the game's own macros, written in one place, on every layout.
-- (One of ours already on such a button stays, until it is emptied.)
function X.real(id)                                                  -- (-> the button whose macro this one plays)
    if id < 100 or X.slot(id) then return id; end
    local q = id < 1000 and id or twin(id);
    return q and q >= 100 and q < 120 and q - 100 or id;
end
function X.home(id)                                                  -- (the same macro's button in the layout you use)
    local how = cfg().ox_layout;
    if how == 'keys' then
        if id >= 1000 then id = twin(id); if id >= 200 and cfg()['ox' .. floor(id / 100)] ~= true then id = 100; end end
        if id < 20 then id = 100 + id; end
        return id < 200 and id - 100 >= X.count(1) and 100 or id;
    elseif how == 'cross' then
        if id < 20 then id = 100 + id; end
        id = id < 1000 and (twin(id) or 1000) or id;
        return floor(id / 10) % 10 == 2 and id % 10 < 4 and id + 4 or id;   -- (both held has only the face buttons)
    elseif how == 'classic' and id >= 100 then local r = X.real(id); return r < 100 and r or 0; end
    return id;
end
local function forget(id)                                            -- (read again: what it does, its recast, its name)
    local M = C.MB;
    local s = X.slot(id);
    M.names[id] = s and s.n or '';
    if C.MB_CD and C.MB_CD.what then C.MB_CD.what[id] = nil; end
    if M.wsn then M.wsn[id] = nil; end
    if C.MB_KIND then C.MB_KIND[id] = nil; end
    if O.forget then O.forget(id); end
end
function X.put(id, name, lines, pic)                                 -- (its macro and its picture; all of it empty: no button at all)
    local t = shelf(true, kept(id));
    if not t then return false, 'your macro book is not known yet'; end
    local l, any = {}, false;
    for i = 1, 6 do l[i] = tostring(lines and lines[i] or ''); any = any or l[i]:find('%S') ~= nil; end
    name = tostring(name or '');
    t['m' .. kept(id)] = (any or name ~= '' or pic) and { n = name, l = l, p = pic } or nil;
    forget(id);
    local o = X.linked() and twin(id); if o then forget(o); if O.MF and O.MF.drafts then O.MF.drafts[o] = nil; end end
    E.save();
    return true;
end
local function kinds()                                               -- (which of the three are on)
    local c, any = cfg(), false;
    for b = 1, BARS do any = any or c['ox' .. b] == true; end
    return c.ob_use ~= false, any, c.ox_cross == true;
end
function X.set_same(b, on)                                           -- (what is on it now stays on it: a button that has none of its own in the other place takes it along)
    local c, had = cfg(), {};
    for q = 0, MOST - 1 do had[q] = X.slot(100 * b + q); end
    c['ox' .. b .. '_all'] = on and true or nil;
    for q = 0, MOST - 1 do local s = had[q]; if s and not X.slot(100 * b + q) then local l = {}; for i = 1, 6 do l[i] = s.l and s.l[i] or ''; end X.put(100 * b + q, s.n, l, s.p); end end
    X.now = nil;                                                     -- (every button read again)
    E.save();
end
function X.sync()
    X.link_step();
    if cfg().ox_layout == nil then                                   -- (from before there were layouts: the one that is on. More than one: yours to pick)
        local a, b, c = kinds();
        if a and not b and not c then cfg().ox_layout = 'classic'; elseif b and not a and not c then cfg().ox_layout = 'keys'; elseif c and not a and not b then cfg().ox_layout = 'cross'; end
    end
    local k = X.key_of_set();
    if k ~= X.now or X.names ~= C.MB.names then X.now, X.names = k, C.MB.names; each(forget); if O.MF then O.MF.drafts = {}; end end
end

------------------------------------------------------------------ playing one
function X.press(id)
    id = tonumber(id);
    if not id or not X.own(id) then return false; end
    id = X.real(id);
    if O.what(id).kind == 'empty' then return false; end
    local M, g, k = C.MB, floor(id / 10) + 1, id % 10;
    M.flash[id] = os.clock();
    local o = id >= 100 and X.linked() and twin(id); if o then M.flash[o] = os.clock(); end
    pcall(C.mb_run, g, k);
    local ok, st = pcall(C.mb_hasst, g, k);
    if ok and st then M.free_until = os.clock() + 0.8; end           -- (it asks for a target: the controller is the game's meanwhile)
    return true;
end

------------------------------------------------------------------ keys. VanaCore's own key binds run them, so the game never sees the key
local bound = {};                                                    -- (spec -> the command OmniUI gave it)
local NICE = { mbutton = 'Mouse 3', xbutton1 = 'Mouse 4', xbutton2 = 'Mouse 5', wheelup = 'Wheel up', wheeldown = 'Wheel down', wheelleft = 'Wheel left', wheelright = 'Wheel right', lbutton = 'Left click', rbutton = 'Right click',
    pageup = 'Page Up', pagedown = 'Page Down', ['return'] = 'Enter', space = 'Space', backspace = 'Backspace', insert = 'Insert', delete = 'Delete', home = 'Home', ['end'] = 'End', up = 'Up', down = 'Down', left = 'Left', right = 'Right', tab = 'Tab' };
local TINY = { mbutton = 'M3', xbutton1 = 'M4', xbutton2 = 'M5', wheelup = 'WU', wheeldown = 'WD', wheelleft = 'WL', wheelright = 'WR', pageup = 'PU', pagedown = 'PD', ['return'] = 'Ent', space = 'Spc', backspace = 'Bks', insert = 'Ins', delete = 'Del', home = 'Hm' };
local MODS = { { '^', 'Ctrl + ', 'C-' }, { '!', 'Alt + ', 'A-' }, { '+', 'Shift + ', 'S-' }, { '@', 'Win + ', 'W-' }, { '#', 'Menu + ', 'M-' } };
function X.says(spec, short)                                         -- ('^f1' -> 'Ctrl + F1', or 'C-F1')
    if type(spec) ~= 'string' or spec == '' then return ''; end
    local mods, key = spec:match('^([%^!%+@#]*)(.+)$');
    if not key then return spec; end
    local out = '';
    for _, m in ipairs(MODS) do if mods:find(m[1], 1, true) then out = out .. (short and m[3] or m[2]); end end
    local n = key:lower();
    return out .. ((short and TINY[n]) or NICE[n] or (n:gsub('^numpad', short and 'N' or 'Numpad ')):upper():gsub('^NUMPAD', 'Numpad'));
end
function X.key(id) local t = cfg().ox_keys; return type(t) == 'table' and t['m' .. id] or nil; end
local function on_bar(id) local b = floor(id / 100); return id < 1000 and cfg()['ox' .. b] == true and id % 100 < X.count(b); end
function X.rebind(none)                                              -- (what is bound made what it should be: nothing while you type or set keys)
    local V = rawget(_G, 'vana');
    local B = type(V) == 'table' and V.binds or nil;
    if type(B) ~= 'table' or not B.add then return; end
    local want = {};
    if not none then for m, spec in pairs(type(cfg().ox_keys) == 'table' and cfg().ox_keys or {}) do local id = tonumber(m:sub(2)); if id and on_bar(id) and type(spec) == 'string' then want['%' .. spec] = '/omni press ' .. id; end end end
    for spec, cmd in pairs(bound) do if want[spec] ~= cmd then pcall(B.remove, spec); bound[spec] = nil; end end
    for spec, cmd in pairs(want) do if not bound[spec] then local ok, r = pcall(B.add, spec, cmd); if ok and r then bound[spec] = cmd; end end end
end
local function taken(spec)                                           -- (someone else's bind on that key -> what it runs)
    local ok, l = pcall(function() return vana.binds.list(); end);
    for _, b in ipairs(ok and type(l) == 'table' and l or {}) do
        local s = tostring(b.spec or ''):lower():gsub('[%%%$]', ''):gsub('~', '+');
        local a, c = {}, {};
        for ch in s:gmatch('[%^!%+@#]') do a[ch] = true; end
        for ch in spec:gmatch('[%^!%+@#]') do c[ch] = true; end
        local same = s:gsub('[%^!%+@#]', '') == spec:gsub('[%^!%+@#]', '');
        for _, m in ipairs(MODS) do if a[m[1]] ~= c[m[1]] then same = false; end end
        if same and not b.up and not tostring(b.command or ''):find('^/omni press') then return tostring(b.command); end
    end
    return nil;
end
local function say(t, bad) X.said, X.bad, X.said_at = t, bad, os.clock(); end
function X.name(id)                                                  -- (-> 'BAR 1 ', '5')
    if id < 20 then return id < 10 and 'CTRL ' or 'ALT ', tostring((id % 10 + 1) % 10); end
    if id < 1000 then return 'BAR ' .. floor(id / 100) .. ' BUTTON ', tostring(id % 100 + 1); end
    local h, g = floor(id / 10) % 10, X.grips();
    if h == 3 then return g[3] .. ' + ', X.pad_word(X.ROW1[id % 10]); end
    return ({ g[1], g[2], g[1] .. ' + ' .. g[2] })[h + 1] .. ' + ', X.pad_word(id % 10);
end
function X.set_key(id, spec)                                         -- (nil: none) -> did it, and what to say
    if type(cfg().ox_keys) ~= 'table' then cfg().ox_keys = {}; end
    local t = cfg().ox_keys;
    local a, b = X.name(id);
    local who = (a:gsub('BAR', 'Bar'):gsub('BUTTON', 'button')) .. b;
    if not spec then t['m' .. id] = nil; E.save(); say(who .. ' has no key now.'); return true; end
    if spec:find('^[%^!]%d$') then say(X.says(spec) .. ' already runs your ' .. (spec:sub(1, 1) == '^' and 'Ctrl' or 'Alt') .. ' macro.', true); return false; end
    local other = taken(spec);
    if other then say(X.says(spec) .. ' already runs ' .. other:sub(1, 40) .. '. Free it in /keybinds first.', true); return false; end
    local from = nil;
    for m, s in pairs(t) do if s == spec and m ~= 'm' .. id then from = m; end end
    if from then t[from] = nil; end
    t['m' .. id] = spec;
    E.save();
    say(who .. ' is ' .. X.says(spec) .. '.' .. (from and ' It was on another button, which has no key now.' or ''));
    return true;
end
-- The top row, as most games have it: 1 to 0, - and = on the first key bar's twelve. Buttons that have a key keep it
local ROW = { '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=' };
function X.fill_keys()
    if type(cfg().ox_keys) ~= 'table' then cfg().ox_keys = {}; end
    local t, used, put, busy = cfg().ox_keys, {}, 0, 0;
    for _, s in pairs(t) do used[s] = true; end
    for k = 0, min(#ROW, X.count(1)) - 1 do
        local s = ROW[k + 1];
        if not t['m' .. (100 + k)] and not used[s] then if taken(s) then busy = busy + 1; else t['m' .. (100 + k)] = s; put = put + 1; end end
    end
    E.save();
    say(put > 0 and ('Bar 1: %d keys set.%s'):format(put, busy > 0 and (' %d were in use already.'):format(busy) or '') or 'Nothing to fill: those keys or buttons are taken.', put == 0);
end
-- The layouts: one is on the screen, the others are put away
X.LAYOUTS = {                                                        -- (its words: 1, 2, 3 the triggers' own names)
    { 'classic', 'STAN', 'DARD', { 'Standard macro triggers, Ctrl and Alt, from the base game.', 'Create up to 10 macros per trigger.', '', '2 bars total per macro book page.' } },
    { 'keys', 'HOT', 'BAR', { 'Set custom triggers that work with mouse and keyboard.', 'Bind a key of your own to a button and map the macro.', '', '3 bars total per macro book page.' } },
    { 'cross', 'CROSS', 'BAR', { '{1} trigger with controller buttons', '{2} trigger with controller buttons', '{1} and {2} together with the four face buttons', '{3} with the four face buttons', 'Highlights when you hold the trigger', 'All buttons map to your macro pages', 'Every other game command on the controller still works' } },
};
function X.layout(how)
    local c = cfg();
    c.macrobar, c.omni_bars, X.dead = true, true, nil;               -- (one picked is one you want to see)
    local _, any = kinds();
    if how ~= 'keys' then
        if any and c.ox_layout == 'keys' then c.ox_had = {}; for b = 1, BARS do c.ox_had[b] = c['ox' .. b] == true; end end
        for b = 1, BARS do c['ox' .. b] = false; end
    else
        local had = type(c.ox_had) == 'table' and c.ox_had or {};
        if not any then for b = 1, BARS do if had[b] then c['ox' .. b], any = true, true; end end end
        if not any or c.ox_picked ~= true then
            c.ox1 = true;
            if not c.ox_picked and X.count(1) >= 10 then c.ox1_n, c.ox1_shape, c.ox1_size, c.ox1_x = 15, 5, tonumber(c.ob1_size) or 1, -1; end
        end
        c.ox_picked = true;
    end
    if how == 'cross' and c.ox_crossed ~= true then                  -- (never moved from the middle of the screen: down where the other bars were)
        c.ox_crossed = true;
        c.ox0_x = -1;
        if c.ox0_size == nil or c.ox0_size == 1 then c.ox0_size = tonumber(c.ob1_size) or 1; end
    end
    c.ob_use, c.ox_cross, c.ox_layout, c.ox_play = how == 'classic', how == 'cross', how, nil;
    O.sel = X.home(O.sel or 0);
    X.note = nil;
    E.save();
end
-- After the installer, or with a setup brought in: the bars you picked are there. A switch left off from before, or none picked, is put right
function X.ensure()
    local c = cfg();
    c.macrobar, c.omni_bars = true, true;
    local a, b, x = kinds();
    local how = c.ox_layout;
    if not (how == 'classic' and a or how == 'keys' and b or how == 'cross' and x) then X.layout(how or (b and 'keys' or x and 'cross' or 'classic')); end
    X.dead = nil;
end
local function H_gfx() local ok, i = pcall(function() return vana.graphics.info(); end); return ok and type(i) == 'table' and tostring(i.running) .. (i.active == false and ' (too old for the menus)' or '') or 'not known'; end
function X.state()                                                   -- (/omni bars: what the bars are doing, to send to whoever helps)
    local c, M = cfg(), C.MB;
    local a, b, x = kinds();
    local SW, SH = E.screen();
    local at = c.ox_layout == 'cross' and 'ox0' or c.ox_layout == 'keys' and 'ox1' or 'ob1';
    local n = 0; for i = 0, 19 do if (M.names and M.names[i] or '') ~= '' then n = n + 1; end end
    return ('OmniUI %s. Bars: %s, picked %s (standard %s, HotBar %s, CrossBar %s). Your macros: %s, %d with a name, book %s page %s. At %s, %s on a %d x %d screen, size %s. DirectX: %s.%s'):format(
        tostring(addon and addon.version or ''), c.macrobar == false and 'OFF' or YUI_MAPCOVER and 'hidden by the map' or 'on', tostring(c.ox_layout or 'none'), a and 'on' or 'off', b and 'on' or 'off', x and 'on' or 'off',
        M.ok and 'found' or 'NOT FOUND', n, tostring(M.book or '?'), tostring(M.page or '?'), tostring(c[at .. '_x']), tostring(c[at .. '_y']), SW, SH, tostring(c.scale or 1), H_gfx(), X.why and ' Last problem: ' .. tostring(X.why) or '');
end
function X.start_keys()
    if not (vana and vana.binds and vana.binds.capture_begin) then print('OmniUI: this VanaCore is too old to set keys. Update it with the launcher.'); return; end
    local _, any = kinds();
    if not any then                                                  -- (nothing to point at: the layouts, and why)
        X.note = cfg().ox_layout == 'keys' and 'Turn on a bar first, then set its keys.' or 'Keys are for the HotBar. Pick it here first.';
        H.show('Layout');
        return;
    end
    X.keying, X.said = true, nil;
    H.open, E.EDIT.on = false, false;
    X.rebind(true);
    pcall(vana.binds.capture_begin);
end
function X.stop_keys()
    if not X.keying then return; end
    X.keying = false;
    pcall(vana.binds.capture_end);
    E.save();
end
local function hovered()
    local mx, my = imgui.GetMousePos();
    local id = O.at(mx, my);
    return id and id >= 100 and id < 1000 and id or nil;
end
local function key_step()
    local ok, c = pcall(vana.binds.capture);
    if not ok or type(c) ~= 'table' then X.stop_keys(); return; end
    local id = X.over_card and nil or hovered();
    if c.done and c.key then
        local spec = (c.ctrl and '^' or '') .. (c.alt and '!' or '') .. (c.shift and '+' or '') .. (c.win and '@' or '') .. (c.apps and '#' or '') .. tostring(c.key):lower();
        if id then X.set_key(id, spec); else say('Point at a button first, then press the key.', true); end
        pcall(vana.binds.capture_begin);
    elseif c.cancelled then
        if id and X.key(id) then X.set_key(id, nil); pcall(vana.binds.capture_begin); else X.stop_keys(); end
    elseif c.active == false then pcall(vana.binds.capture_begin); end
end
local function key_card()
    local k = max(0.8, min(2, tonumber(cfg().scale) or 1));
    local W, HH = floor(560 * k), floor(150 * k);
    local cg = cfg();
    local SW = E.screen();
    cg._ok_x, cg._ok_y = floor((SW - W) / 2), floor(70 * k);
    local go = nil;
    H.tools.window('OmniUI Keys##omni_keys', '_ok_x', '_ok_y', W, HH, function() return 0, 0; end, function(dl, x, y)
        H.tools.ground(dl, x, y, W, HH, 0.98, k);
        local tw = O.words(dl, 'omnihead', 34 * k, 'SET ', x + 20 * k, y + 14 * k, WH, 1, 0);
        O.words(dl, 'omnihead', 34 * k, 'KEYS', x + 20 * k + tw, y + 14 * k, O.ORANGE[1], 1, 0);
        O.words(dl, 'omni', 14 * k, 'Point at a button and press the key you want for it.', x + 20 * k, y + 56 * k, WH, 1, 0);
        O.words(dl, 'omni', 13 * k, 'Escape over a button takes its key away. Side mouse buttons work too.', x + 20 * k, y + 78 * k, GREY, 1, 0);
        local id = X.over_card and nil or hovered();
        local t, col = '', SOFT;
        if X.said and os.clock() - X.said_at < 6 then t, col = X.said, X.bad and RED or O.ORANGE[1];
        elseif id then local a, b = X.name(id); t = (a:gsub('BAR', 'Bar'):gsub('BUTTON', 'button')) .. b .. ': ' .. (X.key(id) and X.says(X.key(id)) or 'no key'); end
        O.words(dl, 'omni', 14.5 * k, t, x + 20 * k, y + 112 * k, col, 1, 0, W - 40 * k);
        if cfg().ox1 == true and H.tools.tag(dl, 'k_fill', x + W - 262 * k, y + 16 * k, 124 * k, 34 * k, 'Bar 1: 1 to =', 1.0 * k) then X.fill_keys(); end
        if H.tools.tag(dl, 'k_done', x + W - 130 * k, y + 16 * k, 110 * k, 34 * k, 'Done', 1.15 * k, true) then go = true; end
        local mx, my = imgui.GetMousePos();
        X.over_card = mx >= x and mx <= x + W and my >= y and my <= y + HH;
    end);
    cg._ok_x, cg._ok_y = nil, nil;
    if go then X.stop_keys(); end
end

------------------------------------------------------------------ the controller
X.PAD = { [0] = { 0, 'Up' }, { 2, 'Left' }, { 3, 'Right' }, { 1, 'Down' }, { 15, 'Triangle', 'Y' }, { 14, 'Square', 'X' }, { 13, 'Circle', 'B' }, { 12, 'Cross', 'A' } };   -- (button k: the control's number, its name)
X.ROW1 = { [0] = 5, 4, 6, 7 };                                       -- (R1's four, left to right: the face buttons)
local AT = {}; for k = 0, 7 do AT[X.PAD[k][1]] = k; end
-- An Xbox controller's letters, or a PlayStation one's signs: as it was picked, or by the one that is plugged in
function X.xbox()
    local t = cfg().ox0_type;
    if t == 'xbox' or t == 'ps' then return t == 'xbox'; end
    local g = C.pad_game and C.pad_game() or {};
    if g.ps and not (g.xb and g.x) then return false; end
    if g.xb or g.x then return true; end
    return cfg().ox0_pad == 'xbox';                                  -- (none plugged in: as it was before)
end
function X.pad_word(k) local q = X.PAD[k]; return X.xbox() and q[3] or q[2]; end
local P = { l = 0, r = 0, held = {}, lock = {}, run_at = {} };
X.P = P;
function X.cross_on() return cfg().ox_cross == true and cfg().macrobar ~= false and O.on(); end
local function mine() return X.cross_on() and os.clock() - (X.drawn or -9) < 0.5 and not E.editing() and not X.keying and C.mb_mine() and true or false; end
function X.hold()                                                    -- (0 neither, 1 L2, 2 R2, 3 both: down past 60, kept down to 20)
    local a, b = P.ld, P.rd;                                         -- (one held: the other counts sooner, or a quick L2 + R2 + button was L2 + button)
    P.ld, P.rd = P.l > (a and 20 or b and 25 or 60), P.r > (b and 20 or a and 25 or 60);
    return P.ld and P.rd and 3 or P.ld and 1 or P.rd and 2 or 0;
end
local function trigger(right, v) if cfg().mb_padswap then right = not right; end if right then P.r = v; else P.l = v; end end
function X.turn(d)
    local n = max(1, min(3, tonumber(cfg().ox0_sets) or 1));
    if n < 2 then return; end
    cfg().ox0_set = ((max(1, min(n, tonumber(cfg().ox0_set) or 1)) - 1 + d) % n) + 1;
    X.turned = os.clock();
end
function X.set_now() return max(1, min(max(1, tonumber(cfg().ox0_sets) or 1), tonumber(cfg().ox0_set) or 1)); end
function X.page_turn(dir) if C.mb_pageturn then pcall(C.mb_pageturn, dir); X.paged = os.clock(); end end
local function control(n, down)                                      -- (one control, as it goes down or up; told twice, by both pad events: counted once) -> the cross bar's?
    local was = P.held[n];
    P.held[n] = down or nil;
    if not down then local l = P.lock[n]; P.lock[n] = nil; return l == true; end
    if was then return P.lock[n] == true; end
    local h = X.hold();
    if C.mb_free() then                                              -- (a target is being picked, or is about to be: confirm, cancel and the D-pad are the game's)
        local B = C.padbtn and C.padbtn() or {};
        if h == 0 or n < 4 or n == 8 or n == 9 or not AT[n] or n == (B.x_ok or 12) or n == (B.x_back or 13) then return false; end
        local id = 1000 + 100 * (X.set_now() - 1) + 10 * (h - 1) + AT[n];   -- (any other button with a macro is still yours: the game's answer to it is its main menu)
        if C.mb_picking and C.mb_picking() then if h ~= 3 and O.what(X.real(id)).kind == 'empty' then return false; end
        elseif not X.press(id) and h ~= 3 then return false; end
        P.lock[n] = true;
        return true;
    end
    if h == 0 then                                                   -- (no trigger: the controller is the game's, but for R1 held with a face button that has a macro)
        if cfg().ox0_r1 == false or not (P.held[9] and AT[n] and AT[n] > 3) then return false; end
        for q = 0, 3 do if X.ROW1[q] == AT[n] and X.press(1030 + q) then P.lock[n] = true; return true; end end
        return false;
    end
    -- Only what is yours is taken: a button with a macro on it. An empty one, and L1 / R1 unless you gave them a job, are the game's as ever
    if n == 8 or n == 9 then
        if (tonumber(cfg().ox0_sets) or 1) > 1 then X.turn(n == 8 and -1 or 1);
        elseif cfg().ox0_lr == 'page' then X.page_turn(n == 8 and 'up' or 'down');
        else return false; end
    elseif h == 3 and n < 4 then                                     -- (both held: the four face buttons are ours; up and down always turn your macro page, left and right are the game's)
        if n > 1 then return false; end
        X.page_turn(n == 0 and 'up' or 'down');
    elseif AT[n] then
        if not X.press(1000 + 100 * (X.set_now() - 1) + 10 * (h - 1) + AT[n]) then
            if n > 1 and h ~= 3 then return false; end               -- (both held: a face button with nothing on it does nothing. The game's answer to it is its main menu)
            if n < 2 then X.page_turn(n == 0 and 'up' or 'down'); end   -- (up and down with nothing on them: your macro page, as the game's own macro buttons do it)
        end
    else return false; end
    P.lock[n] = true;                                                -- (its release is the bar's too)
    return true;
end
local BIT = { [0] = 0x0001, [1] = 0x0002, [2] = 0x0004, [3] = 0x0008, [8] = 0x0100, [9] = 0x0200, [12] = 0x1000, [13] = 0x2000, [14] = 0x4000, [15] = 0x8000 };
P.over = {};                                                         -- (the bar's buttons still down as a menu or a target arrow opened: not the game's until let go)
local function rest() for n in pairs(P.lock) do P.over[n] = true; end P.l, P.r, P.ld, P.rd, P.held, P.lock = 0, 0, nil, nil, {}, {}; end
local function leftover(e)
    if next(P.over) == nil or e.state == nil then return; end
    pcall(function()
        local ffi = require('ffi');
        local b = tonumber(ffi.cast('YUI_XSTATE*', e.state).Gamepad.wButtons) or 0;
        local keep = 0xFFFF;
        for n in pairs(P.over) do if BIT[n] and bit.band(b, BIT[n]) ~= 0 then keep = bit.band(keep, bit.bnot(BIT[n])); else P.over[n] = nil; end end
        if e.state_modified ~= nil then local w = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad; w.wButtons = bit.band(tonumber(w.wButtons) or 0, keep); end
    end);
end
function X.pad_state(e)                                              -- (an Xbox pad as the game reads it) -> taken, and nothing else should look at it
    if not mine() then rest(); leftover(e); return false; end
    if next(P.over) ~= nil then leftover(e); end
    local ffi = require('ffi');
    local ok, out = pcall(function()
        local g = ffi.cast('YUI_XSTATE*', e.state).Gamepad;
        local b, l1 = tonumber(g.wButtons) or 0, C.mb_l1();
        if l1 then trigger(false, bit.band(b, 0x0100) ~= 0 and 255 or 0); trigger(true, bit.band(b, 0x0200) ~= 0 and 255 or 0);
        else trigger(false, tonumber(g.bLeftTrigger) or 0); trigger(true, tonumber(g.bRightTrigger) or 0); end
        local h = X.hold();
        for n, m in pairs(BIT) do
            do                                                       -- (L1 / R1 are the ones held: L2 / R2 take their place)
                local d = bit.band(b, m) ~= 0;
                if l1 and n == 8 then d = (tonumber(g.bLeftTrigger) or 0) > 60; elseif l1 and n == 9 then d = (tonumber(g.bRightTrigger) or 0) > 60; end
                if d ~= (P.held[n] == true) then control(n, d); end end
        end
        if h == 0 and not next(P.lock) then return false; end
        if e.state_modified ~= nil then
            local w = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad;
            local keep = 0xFFFF;
            for n, m in pairs(BIT) do
                if P.lock[n] or (l1 and (n == 8 or n == 9)) then keep = bit.band(keep, bit.bnot(m)); end
            end
            w.wButtons = bit.band(tonumber(w.wButtons) or 0, keep);
            if not l1 or P.lock[8] or P.lock[9] then w.bLeftTrigger, w.bRightTrigger = 0, 0; end   -- (the game never sees them: its own macro row stays shut)
        end
        C.MB.xl, C.MB.xr = 0, 0;
        return true;
    end);
    return ok and out == true;
end
function X.pad_x(e, b, st)                                           -- (an Xbox pad's button) -> taken
    if not mine() then rest(); return false; end                     -- (a menu is up: it is all the game's, and nothing stays held for us - its release may come while we are not listening)
    local l1 = C.mb_l1();
    if (l1 and (b == 8 or b == 9)) or (not l1 and (b == 16 or b == 17)) then
        trigger(b == 9 or b == 17, l1 and (st ~= 0 and 255 or 0) or st); X.hold();
        if st ~= 0 then e.blocked = true; end
        return true;
    end
    if l1 and (b == 16 or b == 17) then b, st = b - 8, st > 60 and 1 or 0; end
    if control(b, st ~= 0) then e.blocked = true; return true; end
    return false;
end
local POV = { [0] = 0, [9000] = 3, [18000] = 1, [27000] = 2 };
local FACE = { ps = { [48] = 14, [49] = 12, [50] = 13, [51] = 15 }, xbox = { [48] = 12, [49] = 13, [50] = 14, [51] = 15 } };
function X.pad_d(e, b, st, bl, br)                                   -- (a PlayStation or any other pad's button) -> taken
    if not mine() then rest(); return false; end                     -- (a menu is up: it is all the game's, and nothing stays held for us - its release may come while we are not listening)
    if b == bl or b == br then
        trigger(b == br, st >= 128 and 255 or 0); X.hold();
        if st >= 128 then e.blocked = true; end                      -- (a release always reaches the game)
        return true;
    end
    if b == 32 then
        local n, hit = POV[st], false;
        for d = 0, 3 do if d ~= n and P.held[d] and not (st > 0 and st < 36000 and n == nil) then hit = control(d, false) or hit; end end
        if n then hit = control(n, true) or hit; end
        if hit then e.blocked = true; return true; end
        return false;
    end
    local n = FACE[X.xbox() and not (C.pad_game and C.pad_game().ps) and 'xbox' or 'ps'][b] or (b == 52 and bl ~= 52 and 8) or (b == 53 and br ~= 53 and 9) or (b == 54 and bl == 52 and 8) or (b == 55 and br == 53 and 9) or nil;
    if not n then return false; end
    if control(n, st >= 128) then e.blocked = true; return true; end
    return false;
end

------------------------------------------------------------------ drawing
local cd_at, cds = {}, {};
local function recast(id)                                            -- (ten buttons at a time, ten times a second)
    local g, now = floor(id / 10) + 1, os.clock();
    if now - (cd_at[g] or -9) > 0.1 or now < cd_at[g] then local ok, t = pcall(C.mb_cds, g); cds[g], cd_at[g] = ok and t or {}, now; end
    return cds[g] and cds[g][id % 10] or nil;
end
local fight_at, fight = -9, nil;
local function chain() if os.clock() - fight_at > 0.1 or os.clock() < fight_at then local ok, f = pcall(C.mb_fight, os.clock()); fight, fight_at = ok and f or nil, os.clock(); end return fight; end
local function fighting() local r = false; pcall(function() local mm = AshitaCore:GetMemoryManager(); r = mm:GetEntity():GetStatus(mm:GetParty():GetMemberTargetIndex(0)) == 1; end); return r; end
local FC = { [4] = { 0.36, 0.86, 0.72 }, [5] = { 0.95, 0.56, 0.82 }, [6] = { 1, 0.42, 0.42 }, [7] = { 0.52, 0.72, 1 } };
local FX = { [4] = { 1, 0.84, 0.25 }, [5] = { 0.40, 0.66, 1 }, [6] = { 1, 0.36, 0.32 }, [7] = { 0.45, 0.88, 0.42 } };
function X.sign(id) return floor(id / 10) % 10 == 3 and X.ROW1[id % 10] or id % 10; end   -- (which control's sign a cross bar button wears)
function X.glyph(dl, k, cx, cy, r, a)                                -- (the control's own sign in a dark disc)
    local K = YUI_U4K or U4;                                         -- (dark in every theme: its signs are bright)
    DL.CF(dl, cx, cy, r + 1, K(0, 0, 0, 0.9 * a), 20); DL.CF(dl, cx, cy, r, K(0.10, 0.14, 0.20, a), 20);
    local q = r * 0.52;
    if k < 4 then
        local c = U4(1, 1, 1, a);
        if k == 0 then DL.TF(dl, cx, cy - q, cx + q, cy + q * 0.7, cx - q, cy + q * 0.7, c); elseif k == 3 then DL.TF(dl, cx, cy + q, cx - q, cy - q * 0.7, cx + q, cy - q * 0.7, c);
        elseif k == 1 then DL.TF(dl, cx - q, cy, cx + q * 0.7, cy - q, cx + q * 0.7, cy + q, c); else DL.TF(dl, cx + q, cy, cx - q * 0.7, cy + q, cx - q * 0.7, cy - q, c); end
        return;
    end
    if X.xbox() then local c = FX[k]; O.words(dl, 'omni', r * 1.35, X.PAD[k][3], cx, cy - r * 0.82, c, a, 0.5); return; end
    local c = FC[k]; c = U4(c[1], c[2], c[3], a);
    local th = max(1.5, r * 0.20);
    if k == 4 then DL.L(dl, cx, cy - q, cx + q, cy + q * 0.75, c, th); DL.L(dl, cx + q, cy + q * 0.75, cx - q, cy + q * 0.75, c, th); DL.L(dl, cx - q, cy + q * 0.75, cx, cy - q, c, th);
    elseif k == 5 then DL.R(dl, cx - q * 0.85, cy - q * 0.85, cx + q * 0.85, cy + q * 0.85, c, 0, 0, th);
    elseif k == 6 then DL.CF(dl, cx, cy, q, c, 18); DL.CF(dl, cx, cy, q - th, K(0.10, 0.14, 0.20, a), 18);
    else DL.L(dl, cx - q * 0.8, cy - q * 0.8, cx + q * 0.8, cy + q * 0.8, c, th); DL.L(dl, cx + q * 0.8, cy - q * 0.8, cx - q * 0.8, cy + q * 0.8, c, th); end
end
local function draw_one(dl, id, x, y, s, a, edit)                    -- (one of ours: its key or its control in the corner; the mouse on it)
    local own, rid = id < 1000, X.real(id);
    local key = own and (X.key(id) and X.says(X.key(id), true) or rid < 20 and (rid < 10 and 'C-' or 'A-') .. (rid % 10 + 1) % 10) or '';   -- (the game's own keys for it still work)
    O.spots[id] = { x, y, s, os.clock() };
    local mx, my = imgui.GetMousePos();
    local on = mx >= x and mx < x + s and my >= y and my < y + s;
    O.button(dl, floor(rid / 10) + 1, rid % 10, x, y, s, a, recast(rid), { key = key, fight = chain(), edit = edit, low = own });
    if not own then local r = max(6, s * 0.15); X.glyph(dl, X.sign(id), x + s - r - 1, y + r + 1, r, a); end
    if X.keying and own then
        local lite = O.ORANGE[1];
        DL.RF(dl, x, y, x + s, y + s, U4(0.027, 0.062, 0.119, on and 0.35 or 0.62), 0);
        DL.R(dl, x, y, x + s, y + s, on and U4(lite[1], lite[2], lite[3], 1) or U4(1, 1, 1, 0.45), 0, 0, on and 3 or 1);
        if key ~= '' then O.words(dl, 'omni', s * 0.27, key, x + s / 2, y + s * 0.32, WH, 1, 0.5, s * 0.92); end
        return;
    end
    if on and a > 0.5 and not edit and imgui.IsWindowHovered() then
        DL.RF(dl, x + 1, y + 1, x + s - 1, y + s - 1, U4(1, 1, 1, 0.10 * a), 0);
        if imgui.IsMouseClicked(0) and not O.pick then if O.shift() then O.pick = { id = id }; else X.press(id); end end
    end
end
local fade = {};
local function shown(b, want)                                        -- (comes and goes at an even pace)
    local a = fade[b] or (want and 1 or 0);
    local dt = min(0.1, max(0, os.clock() - (fade['t' .. b] or os.clock()))); fade['t' .. b] = os.clock();
    a = want and min(1, a + dt * 7) or max(0, a - dt * 4);
    fade[b] = a;
    return a;
end
local function near(b)                                               -- (the mouse over where it was last)
    local r = fade['r' .. b];
    if not r then return false; end
    local mx, my = imgui.GetMousePos();
    return mx >= r[1] - 6 and mx <= r[1] + r[3] + 6 and my >= r[2] - 6 and my <= r[2] + r[4] + 6;
end
local function low(W, HH, second)                                    -- (where your Ctrl and Alt rows are: a new layout starts there) -> x, y or nil
    local cg = cfg();
    local x, y = tonumber(cg.ob1_x) or -1, tonumber(second and cg.ob2_y or cg.ob1_y) or -1;
    if x < 0 or y < 0 then return nil; end
    local sc = (tonumber(cg.scale) or 1) * max(0.4, min(2.5, tonumber(cg.ob1_size) or 1));
    local s, gap = floor(SIZE * sc + 0.5), floor(max(0, tonumber(cg.ob_gap) or 6) * sc + 0.5);
    local ok, nc, nr = pcall(function() return O.span(O.cells(1)); end);
    if not ok or nr ~= 1 then return nil; end
    local lx = cg.ob_label ~= false and 54 * sc or 0;
    return x + lx + (nc * (s + gap) - gap) / 2 - W / 2, y, s;
end
local function box(b, name, W, HH, home, fn)                         -- (a window that is only as big as its buttons)
    local cg, kx, ky = cfg(), 'ox' .. b .. '_x', 'ox' .. b .. '_y';
    local SW, SH = E.screen();
    if (tonumber(cg[kx]) or -1) < 0 then local x, y = home(SW, SH); cg[kx], cg[ky] = floor(max(0, min(SW - W, x))), floor(max(0, min(SH - HH, y))); end
    if not E.plain(name, kx, ky, not E.editing()) then imgui.End(); imgui.PopStyleVar(2); return; end
    local clip = false;
    local ok, err = pcall(function()
        local dl = imgui.GetWindowDrawList();
        pcall(function() dl:PushClipRect({ 0, 0 }, { SW, SH }, false); clip = true; end);
        local x, y = imgui.GetCursorScreenPos();
        fade['r' .. b] = { x, y, W, HH };
        fn(dl, x, y);
        imgui.SetCursorScreenPos({ x, y });
    end);
    if clip then pcall(function() imgui.GetWindowDrawList():PopClipRect(); end); end
    if not ok then E.err('omnikeys', err); end
    imgui.Dummy({ W, HH });
    E.done(kx, ky);
end
function X.count(b) return max(1, min(most(b), floor(tonumber(cfg()['ox' .. b .. '_n']) or MOST))); end
local function bar(b)
    local cg, edit = cfg(), E.editing();
    local how = cg['ox' .. b .. '_show'];
    local a = shown(b, edit or X.keying or how == 'always' or how == nil or (how == 'fight' and fighting()) or (how == 'mouse' and near(b)));
    if a <= 0.01 and how ~= 'mouse' then return; end
    local sc = (tonumber(cg.scale) or 1) * max(0.4, min(2.5, tonumber(cg['ox' .. b .. '_size']) or 1));
    local s, gap = floor(SIZE * sc + 0.5), floor(max(0, tonumber(cg.ob_gap) or 6) * sc + 0.5);
    local n, cols = X.count(b), max(1, min(MOST, tonumber(cg['ox' .. b .. '_shape']) or 12));
    cols = min(cols, n);
    local step, rows = s + gap, math.ceil(n / cols);
    box(b, 'OmniUI Bar ' .. b .. '##omni_ox' .. b, cols * step - gap, rows * step - gap, function(SW, SH)
        local W = cols * step - gap;
        if b == 1 then
            local x, y = low(W, s);
            if x then return x, y; end
            return (SW - W) / 2, SH - rows * step - 12;
        elseif b == 2 then return 40, SH - rows * step - 12; elseif b == 3 then return SW - W - 40, SH - rows * step - 12; end
        return (SW - W) / 2, SH * 0.40 + (b - 4) * (s + 2 * gap);
    end, function(dl, x, y)
        if a > 0.01 then for k = 0, n - 1 do draw_one(dl, 100 * b + k, x + (k % cols) * step, y + floor(k / cols) * step, s, a, edit); end end
        if edit then O.words(dl, 'omnihead', 22 * sc, 'BAR ' .. b, x, y - 24 * sc, WH, 0.95, 0); end
    end);
end
function X.grips()                                                   -- (what the two triggers are called on your controller, and the one with a row of its own)
    local xb = X.xbox();
    if C.mb_l1() then return xb and { 'LB', 'RB', 'RT' } or { 'L1', 'R1', 'R2' }; end
    return xb and { 'LT', 'RT', 'RB' } or { 'L2', 'R2', 'R1' };
end
local SPOT = { [0] = { 1, 0 }, { 0, 0.5 }, { 2, 0.5 }, { 1, 1 } };   -- (four in a diamond: up, left, right, down)
-- Where everything on the cross is, for buttons `st` apart: L2's eight at the left, R2's at the right, between them R1's row of four over the
-- one for both held -> W, H, at(h, k) x, y and how far apart those are, word(h) the middle of its name, frame(h) round all of it
local function plan(st)
    local ss = 0.62 * st;
    local mid, y0 = 6.1 * st, 0.50 * st;                             -- (where the middle begins; the big ones' top)
    local W = 16.1 * st;
    local sy, rx, ry = 1.90 * st, W / 2 - 2.2 * ss, 0.42 * st;
    local function at(h, k)
        if h > 1 then                                                -- (two rows of four, the face buttons in the same order)
            if h == 2 then k = k == 4 and 1 or k == 5 and 0 or k - 4; end
            return floor(rx + k * 1.1 * ss), floor(h == 2 and sy or ry), ss;
        end
        local q, wide, u = SPOT[k % 4], 3.05 * st, st;
        return floor(h * 10 * st + (k > 3 and wide or 0) + q[1] * u), floor(y0 + q[2] * u), u;
    end
    local function word(h) return (h == 0 and 3.02 or h == 1 and 13.02 or 8.02) * st, h < 2 and 0.42 * st or h == 3 and 0 or 1.46 * st; end
    local function frame(h)
        if h > 1 then local y = h == 2 and sy or ry; return rx, y, rx + 4.3 * ss, y + ss; end
        return h * 10 * st, y0, h * 10 * st + 6.05 * st, y0 + 2 * st;
    end
    return W, 2.95 * st, at, word, frame;
end
local function cross()
    X.drawn = os.clock();
    local cg, edit = cfg(), E.editing();
    local h = mine() and X.hold() or 0;
    local a = shown(0, edit or X.keying or cg.ox0_show ~= 'hold' or h ~= 0);
    if a <= 0.01 then return; end
    local sc = (tonumber(cg.scale) or 1) * max(0.4, min(2.5, tonumber(cg.ox0_size) or 1)) * 0.86;
    local s = floor(SIZE * sc + 0.5);
    local step = s + floor(max(0, tonumber(cg.ob_gap) or 6) * sc * 0.7 + 0.5);
    local four, mid = 3 * step, floor(0.95 * s);                     -- (four buttons; the middle, with the sets' marks)
    local one = cg.ox0_look ~= 'two';                                -- (one cross that changes in place while you hold; or L2's and R2's side by side)
    local half, top = 2 * four + floor(0.25 * s), one and 6 or floor(30 * sc);
    local CW, CH, at, word, frame = plan(step);
    CW, CH = floor(CW), floor(CH);
    local W, HH = one and CW or 2 * half + mid, one and top + CH or top + 2 * step;
    if X.mid then cg.ox0_x = floor(X.mid - W / 2); X.mid = nil; end
    X.cross_w = W;
    box(0, 'OmniUI Cross bar##omni_ox0', W, HH, function(SW, SH)
        local lx, ly = low(W, HH);
        if lx then return lx, ly + 8; end
        return (SW - W) / 2, SH - HH - 24;
    end, function(dl, x, y)
        local lite = O.job();
        local set, sets = X.set_now(), max(1, min(3, tonumber(cg.ox0_sets) or 1));
        local function eight(hold, x0, al, lit)
            if lit then
                local x1 = x0 + half - floor(0.02 * s);
                DL.RF(dl, x0 - 8 * sc, y + top - 6 * sc, x1 + 4 * sc, y + top + 2 * step + 2 * sc, U4(0.02, 0.07, 0.13, 0.72 * al), 0);
                DL.R(dl, x0 - 8 * sc, y + top - 6 * sc, x1 + 4 * sc, y + top + 2 * step + 2 * sc, U4(lite[1], lite[2], lite[3], al), 0, 0, 2);
            end
            for k = hold == 3 and 4 or 0, 7 do
                local q = SPOT[k % 4];
                draw_one(dl, 1000 + 100 * (set - 1) + 10 * (hold - 1) + k, x0 + (k > 3 and four + floor(0.25 * s) or 0) + floor(q[1] * step), y + top + floor(q[2] * step), s, al, edit);
            end
        end
        local function name(t, cx, lit, al) O.words(dl, 'omnihead', 24 * sc, t, cx, y - 1, lit and lite or GREY, al, 0.5); end
        local function marks(cx, cy, dx, dy)                         -- (which set)
            if sets < 2 then return; end
            for i = 1, sets do
                local mx, my = cx + (i - (sets + 1) / 2) * dx, cy + (i - (sets + 1) / 2) * dy;
                if i == set then DL.RF(dl, mx - 11 * sc, my - 11 * sc, mx + 11 * sc, my + 11 * sc, U4(O.ORANGE[2][1], O.ORANGE[2][2], O.ORANGE[2][3], a), 0); end
                O.words(dl, 'omni', 13 * sc, tostring(i), mx, my - 8 * sc, i == set and WH or GREY, a, 0.5);
            end
        end
        local xb = X.grips();
        local function book(cx, by)                                  -- (which macro book and page these are)
            local M = C.MB;
            if not M.book then return; end
            local new = X.paged and os.clock() - X.paged < 1.5;
            O.words(dl, 'omnihead', 15 * sc, 'BOOK ' .. M.book, cx, by, SOFT, a, 0.5);
            O.words(dl, 'omnihead', 15 * sc, 'PAGE ' .. (M.page or '?'), cx, by + 15 * sc, new and lite or SOFT, a, 0.5);
        end
        if one then
            local ex = step - s;                                     -- (the space between two)
            local live = h ~= 0 and h or (cg.ox0_r1 ~= false and mine() and P.held[9] and not C.mb_free()) and 4 or 0;   -- (the bar you have active: 1 L2, 2 R2, 3 both, 4 R1)
            X.live = live;
            for i = 0, cg.ox0_r1 == false and 2 or 3 do
                local on = live == i + 1;
                local al = a * ((on or edit) and 1 or live ~= 0 and 0.40 or 0.85);
                if on then                                           -- (lit, and framed in the theme's colour)
                    local x0, y0, x1, y1 = frame(i);
                    x0, y0, x1, y1 = floor(x + x0) - 5, floor(y + top + y0) - 5, floor(x + x1 - ex) + 5, floor(y + top + y1 - ex) + 5;
                    DL.RF(dl, x0, y0, x1, y1, U4(0.02, 0.07, 0.13, 0.80 * a), 0);
                    DL.R(dl, x0 - 2, y0 - 2, x1 + 2, y1 + 2, U4(lite[1], lite[2], lite[3], (0.28 + 0.08 * math.sin(os.clock() * 5)) * a), 0, 0, 5);
                    DL.R(dl, x0, y0, x1, y1, U4(lite[1], lite[2], lite[3], a), 0, 0, 2);
                end
                for k = i == 2 and 4 or 0, i == 3 and 3 or 7 do
                    local bx, by, u = at(i, k);
                    draw_one(dl, (i == 3 and 1030 or 1000 + 100 * (set - 1) + 10 * i) + k, x + bx, y + top + by, floor(u * s / step), al, edit);
                end
                local wx, wy = word(i);
                local px = (i < 2 and 26 or 19) * sc;
                local t = i == 3 and xb[3] or i == 2 and xb[1] .. ' + ' .. xb[2] or xb[i + 1];
                local tw = O.width('omnihead', px, t);
                wx, wy = x + wx - ex / 2, y + top + wy;
                if on then local g = O.ORANGE[2]; DL.RF(dl, wx - tw / 2 - 7 * sc, wy, wx + tw / 2 + 7 * sc, wy + px * 1.12, U4(g[1], g[2], g[3], a), 0); end
                O.words(dl, 'omnihead', px, t, wx, wy, on and WH or lite, on and a or al, 0.5);
            end
            local M = C.MB;
            if M.book then
                local new = X.paged and os.clock() - X.paged < 1.5;
                O.words(dl, 'omnihead', 16 * sc, 'BOOK ' .. M.book .. '   PAGE ' .. (M.page or '?'), x, y + top + 2.55 * step, new and lite or SOFT, a * (live ~= 0 and 0.6 or 0.9), 0);
            end
            marks(x + W - 30 * sc, y + top + 2.72 * step, 23 * sc, 0);
        elseif h == 3 then                                           -- (both held: their own eight, in the middle)
            eight(3, x + floor((W - half) / 2), a, true); name(xb[1] .. ' + ' .. xb[2], x + W / 2, true, a);
        else
            for i = 1, 2 do
                local x0 = x + (i - 1) * (half + mid);
                local al = a * ((h ~= 0 and h ~= i) and 0.35 or 1);
                eight(i, x0, al, h == i); name(xb[i], x0 + half / 2, h == i, al);
            end
            marks(x + W / 2, y + top + step, 0, 26 * sc);
            book(x + W / 2, y - 3 * sc);
        end
    end);
    if h ~= 0 and not C.mb_free() then for n in pairs(P.lock) do if n then pcall(function() vana.gamepad.nav(true); end); break; end end end   -- (a button of ours held: the game reads the pad at rest)
end
function X.frame()
    X.sync();
    local typing = false; pcall(function() typing = imgui.GetIO().WantTextInput == true; end);
    if X.keying then key_step(); end
    X.rebind(typing or X.keying or not O.on() or cfg().macrobar == false);   -- (a box you type in: your keys are letters again)
    for b = 1, BARS do if cfg()['ox' .. b] == true then bar(b); end end
    if X.cross_on() then cross(); end
    if X.keying then key_card(); end
end

------------------------------------------------------------------ /omni > Action bars > Your bars
function X.cards_h(k) return floor(412 * k); end                      -- (in the installer)
function X.cards(dl, x, y, W, k, HH)                                 -- (the three layouts, each with your own macros on it; click one to have it)
    local gap = floor(12 * k);
    local w0, h = floor((W - 2 * gap) * 0.265), floor(HH or 400 * k);   -- (the cross is a wide one)
    local lite, deep, now = O.ORANGE[1], O.ORANGE[2], cfg().ox_layout;
    local a_, b_, c_ = kinds();                                      -- (picked, and really on: one that is off can be picked again)
    if cfg().macrobar == false or not (now == 'classic' and a_ or now == 'keys' and b_ or now == 'cross' and c_) then now = nil; end
    for i, q in ipairs(X.LAYOUTS) do
        local px, how = floor(x + (i - 1) * (w0 + gap)), q[1];
        local w = i == 3 and floor(W - 2 * (w0 + gap)) or w0;
        imgui.SetCursorScreenPos({ px, y });
        local hit = imgui.InvisibleButton('##oh_lay_' .. how, { w, h });
        local hov, on = imgui.IsItemHovered(), now == how;
        if O.pad and H.incard then local n = 'lay_' .. how; if O.pad.item(n, 'button', px, y, w, h) then hit = true; end hov = hov or O.pad.on(n); end
        DL.RF(dl, px, y, px + w, y + h, U4(0.035, 0.090, 0.165, hov and 1 or 0.92), 0);
        local mid = px + w / 2;
        local w1, w2 = O.width('omnihead', 42 * k, q[2]), O.width('omnihead', 42 * k, q[3]);
        O.words(dl, 'omnihead', 42 * k, q[2], mid - (w1 + w2) / 2, y + 12 * k, WH, 1, 0);
        O.words(dl, 'omnihead', 42 * k, q[3], mid - (w1 + w2) / 2 + w1, y + 12 * k, lite, 1, 0);
        local function mini(id, bx, by, z)
            local r = X.real(id);
            O.button(dl, floor(r / 10) + 1, r % 10, floor(bx), floor(by), floor(z), (on or hov) and 1 or 0.80, nil, { bare = true, edit = true });
        end
        local top, foot = y + 66 * k, y + 210 * k;                -- (the picture's place)
        if how == 'classic' then                                     -- (the first five of each)
            local g = 4 * k;
            local z = floor(min(40 * k, (w - 72 * k) / 5 - g));
            local x0, y0 = px + (w - 40 * k - 5 * (z + g) + g) / 2 + 40 * k, y + 78 * k;
            for r = 0, 1 do
                local ry = y0 + r * (z + 10 * k);
                O.words(dl, 'omnihead', 19 * k, r == 0 and 'CTRL' or 'ALT', x0 - 9 * k, ry + z / 2 - 10 * k, lite, 1, 1);
                for n = 0, 4 do mini(10 * r + n, x0 + n * (z + g), ry, z); end
            end
        elseif how == 'keys' then
            local g = 5 * k;
            local z = floor(min(44 * k, (foot - top + g) / 3 - g, (w - 30 * k) / 5 - g));
            local x0, y0 = mid - (5 * (z + g) - g) / 2, y + 72 * k;
            for n = 0, 14 do
                local bx, by = x0 + (n % 5) * (z + g), y0 + floor(n / 5) * (z + g);
                mini(100 + n, bx, by, z);
                local key = X.key(100 + n);
                O.words(dl, 'omni', 12 * k, key and X.says(key, true) or (n < 10 and 'C-' or 'A-') .. (n + 1) % 10, bx + z - 3 * k, by + z - 17 * k, lite, 1, 1, z - 4 * k);
            end
        else
            local st = (w - 26 * k) / 16.1;
            local CW, CH, at, word = plan(st);
            local x0, y0 = mid - (CW - 3 * k) / 2, y + 88 * k;
            local g = X.grips();
            for h_ = 0, 3 do
                for n = h_ == 2 and 4 or 0, h_ == 3 and 3 or 7 do
                    local bx, by, u = at(h_, n);
                    local z = floor(u - 2.5 * k);
                    mini(1000 + 10 * h_ + n, x0 + bx, y0 + by, z);
                    if h_ < 2 then X.glyph(dl, n, x0 + bx + z - 3 * k, y0 + by + 3 * k, 5 * k, 1); end
                end
                local wx, wy = word(h_);
                O.words(dl, 'omnihead', (h_ < 2 and 17 or 13) * k, h_ == 3 and g[3] or h_ == 2 and g[1] .. '+' .. g[2] or g[h_ + 1], x0 + wx, y0 + wy - (h_ < 2 and 4 or 2) * k, lite, 1, 0.5);
            end
        end
        local gr = X.grips();                                        -- (what it is, in a box of its own)
        local bx0, by0, bx1, by1 = px + 14 * k, y + (how == 'classic' and 186 or 214) * k, px + w - 14 * k, y + h - 54 * k;
        DL.RF(dl, bx0, by0, bx1, by1, U4(0.028, 0.068, 0.138, 0.90), 0);
        DL.R(dl, bx0, by0, bx1, by1, U4(0.14, 0.31, 0.44, 0.9), 0, 0, 1);
        local ly = by0 + 9 * k;
        for _, t in ipairs(q[4]) do
            if t == '' then ly = ly + 9 * k;
            else for _, s_ in ipairs(H.wrap(12.5 * k, (t:gsub('{(%d)}', function(n) return gr[tonumber(n)]; end)), bx1 - bx0 - 22 * k)) do if ly + 15 * k < by1 then O.words(dl, 'omni', 12.5 * k, s_, bx0 + 11 * k, ly, on and WH or SOFT, 1, 0, bx1 - bx0 - 16 * k); end ly = ly + 17 * k; end ly = ly + 3 * k; end
        end
        local by = y + h - 42 * k;
        DL.RF(dl, px + 12 * k, by, px + w - 12 * k, by + 30 * k, (on or hov) and U4(deep[1], deep[2], deep[3], 1) or U4(0.075, 0.170, 0.290, 0.92), 0);
        DL.R(dl, px + 12 * k, by, px + w - 12 * k, by + 30 * k, U4(0, 0, 0, 1), 0, 0, 1);
        O.words(dl, 'omni', 13.5 * k, on and 'On now' or 'Use this', mid, by + 6 * k, WH, 1, 0.5);
        DL.R(dl, px, y, px + w, y + h, on and U4(lite[1], lite[2], lite[3], 1) or hov and U4(1, 1, 1, 0.7) or U4(0, 0, 0, 1), 0, 0, on and 3 or hov and 2 or 1);
        if hit and not on then X.layout(how); H.dirty = os.clock(); end
    end
end
function X.page(dl, x, y, W, HH, k)                                  -- (Layout: pick one)
    local how = cfg().ox_layout;
    O.words(dl, 'omni', 13.5 * k, X.note or how == nil and 'You have more than one on. Pick the one you use and the others hide.' or 'Pick the one you use and the others hide. Then set your macros under Edit buttons.', x, y, (X.note or how == nil) and O.ORANGE[1] or SOFT, 1, 0, W);
    X.cards(dl, x, y + 28 * k, W, k, HH - 30 * k);
end
function X.conf(dl, x, y, W, HH, k)                                  -- (Configuration: the one you use)
    local cg = cfg();
    local tag, lite = H.tools.tag, O.ORANGE[1];
    local dirty = false;
    local function put(key, v) cg[key] = v; dirty = true; end
    local how, yy = cg.ox_layout, y;
    local rh = min(40 * k, HH / 9);
    if how == nil then O.words(dl, 'omni', 14 * k, 'Pick a layout first.', x, y, WH, 1, 0); return; end
    if how == 'keys' and tag(dl, 'bk_set', x + W - 120 * k, y - 40 * k, 120 * k, 32 * k, 'Set keys', 1.15 * k, true) then X.start_keys(); end
    local function step(id, key, bx, w, lo, hi, d, f, def)
        local v = tonumber(cg[key]) or def;
        if tag(dl, id .. '_l', bx, yy, 26 * k, 28 * k, '-', 1.2 * k) then put(key, max(lo, floor((v - d) / d + 0.5) * d)); end
        O.words(dl, 'omni', 13 * k, f:format(v), bx + w / 2, yy + 6 * k, WH, 1, 0.5);
        if tag(dl, id .. '_m', bx + w - 26 * k, yy, 26 * k, 28 * k, '+', 1.2 * k) then put(key, min(hi, floor((v + d) / d + 0.5) * d)); end
    end
    local function line(label, grey)
        DL.RF(dl, x, yy - 5 * k, x + W, yy - 4 * k, U4(0.75, 0.80, 0.88, 0.12), 0);
        O.words(dl, 'omni', 14.5 * k, label, x, yy + 5 * k, grey and GREY or WH, 1, 0, 146 * k);
    end
    local function onoff(id, key, label)
        local on = cg[key] == true;
        line(label, not on);
        if tag(dl, id .. '_on', x + 150 * k, yy, 44 * k, 28 * k, 'On', 1.05 * k, on) then put(key, true); end
        if tag(dl, id .. '_off', x + 197 * k, yy, 44 * k, 28 * k, 'Off', 1.05 * k, not on) then put(key, false); end
        return on;
    end
    local function turn(id, key, bx, w, list, def)                   -- (click: the next one)
        local at = 1; for i, q in ipairs(list) do if (cg[key] == nil and def or cg[key]) == q[1] then at = i; end end
        if tag(dl, id, bx, yy, w, 28 * k, list[at][2], 1.05 * k) then put(key, list[at % #list + 1][1]); end
    end
    local function choose(id, label, key, list, w, def, fn)
        line(label);
        for i, q in ipairs(list) do
            if tag(dl, id .. i, x + (150 + (i - 1) * (w + 6)) * k, yy, w * k, 28 * k, q[2], 1.05 * k, (cg[key] == nil and def or cg[key]) == q[1]) then if fn then fn(q[1]); end put(key, q[1]); end
        end
        yy = yy + rh;
    end
    if how == 'keys' then
        for b = 1, BARS do
            local id = 'bk' .. b;
            if onoff(id, 'ox' .. b, b == 1 and 'Bar 1: macros' or 'Bar ' .. b) then
                local bx = x + 258 * k;
                turn(id .. '_s', 'ox' .. b .. '_shape', bx, 76 * k, X.SHAPES, 12);
                step(id .. '_n', 'ox' .. b .. '_n', bx + 86 * k, 138 * k, 1, most(b), 1, '%d buttons', 12);
                step(id .. '_z', 'ox' .. b .. '_size', bx + 234 * k, 116 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
                turn(id .. '_h', 'ox' .. b .. '_show', bx + 360 * k, 128 * k, { { 'always', 'Always shown' }, { 'fight', 'In a fight' }, { 'mouse', 'Mouse over it' } }, 'always');
                if b > 1 then if tag(dl, id .. '_g', bx + 494 * k, yy, 150 * k, 28 * k, X.same(b) and 'On every page' or 'Changes with page', 1.0 * k, X.same(b)) then X.set_same(b, not X.same(b)); dirty = true; end
                else O.words(dl, 'omni', 12 * k, 'Your macro page', bx + 498 * k, yy + 6 * k, GREY, 1, 0, 150 * k); end
            end
            yy = yy + rh;
        end
    elseif how == 'cross' then
        choose('bkc_p', 'Controller', 'ox0_type', { { 'auto', 'Detect it' }, { 'xbox', 'Xbox' }, { 'ps', 'PlayStation' } }, 128, 'auto');
        choose('bkc_k', 'Look', 'ox0_look', { { 'one', 'Everything' }, { 'two', 'Triggers only' } }, 128, 'one', function() if X.cross_w and (tonumber(cg.ox0_x) or -1) >= 0 then X.mid = cg.ox0_x + X.cross_w / 2; end end);
        choose('bkc_h', 'Show it', 'ox0_show', { { 'always', 'Always' }, { 'hold', 'While held' } }, 128, 'always');
        do
            local o = C.mb_l1() and (X.xbox() and { 'LT', 'RT' } or { 'L2', 'R2' }) or (X.xbox() and { 'LB', 'RB' } or { 'L1', 'R1' });
            O.words(dl, 'omni', 13 * k, 'While a trigger is held. ' .. ((tonumber(cg.ox0_sets) or 1) > 1 and 'With more sets they change the set.' or 'Up or down with both held turns the page too.'), x + 426 * k, yy + 6 * k, GREY, 1, 0, W - 430 * k);
            choose('bkc_l', o[1] .. ' and ' .. o[2], 'ox0_lr', { { 'game', "Stay the game's" }, { 'page', 'Turn the page' } }, 128, 'game');
            O.words(dl, 'omni', 13 * k, o[2] .. ' still does its own job in the game.', x + 426 * k, yy + 6 * k, GREY, 1, 0, W - 430 * k);
            choose('bkc_r', o[2] .. ' row', 'ox0_r1', { { true, 'On' }, { false, 'Off' } }, 128, true);
        end
        if cg.ox_link ~= false then
            line(X.grips()[1] .. ' + ' .. X.grips()[2] .. ' row');
            if tag(dl, 'bkc_g1', x + 150 * k, yy, 128 * k, 28 * k, 'Changes with page', 1.0 * k, not X.same(2)) and X.same(2) then X.set_same(2, false); dirty = true; end
            if tag(dl, 'bkc_g2', x + 284 * k, yy, 128 * k, 28 * k, 'On every page', 1.0 * k, X.same(2)) and not X.same(2) then X.set_same(2, true); dirty = true; end
            O.words(dl, 'omni', 13 * k, 'Four buttons that can stay the same in every macro book.', x + 426 * k, yy + 6 * k, GREY, 1, 0, W - 430 * k);
            yy = yy + rh;
        end
        line('Size and sets');
        step('bkc_z', 'ox0_size', x + 150 * k, 128 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
        step('bkc_n', 'ox0_sets', x + 284 * k, 128 * k, 1, 3, 1, (tonumber(cg.ox0_sets) or 1) == 1 and '%d set' or '%d sets', 1);
        O.words(dl, 'omni', 13 * k, 'Each set after the first is 20 more buttons.', x + 426 * k, yy + 6 * k, GREY, 1, 0, W - 430 * k);
        yy = yy + rh;
    end
    if how == 'keys' or how == 'cross' then
        if cg.ox_link == false then
            line('Same macros');
            if tag(dl, 'bkl_on', x + 150 * k, yy, 150 * k, 28 * k, 'Use on both', 1.05 * k) then put('ox_link', true); end
            O.words(dl, 'omni', 13 * k, 'Right now the Hotbar and the Cross bar each keep their own extra macros.', x + 314 * k, yy + 6 * k, GREY, 1, 0, W - 318 * k);
            yy = yy + rh;
        end
        O.words(dl, 'omni', 13 * k, 'Buttons past your 20 macros.', x + 614 * k, yy + 6 * k, GREY, 1, 0, W - 616 * k);
        choose('bk_by', 'Extra buttons', 'ox_by', { { 'page', 'With book and page' }, { 'book', 'With the book only' }, { 'none', 'Never change' } }, 146, 'page');
    end
    if dirty then H.dirty = os.clock(); end
end

------------------------------------------------------------------ /omni > Action bars > Edit buttons: which bar, and its buttons
function X.source(id) return id < 100 and 0 or id < 1000 and floor(id / 100) or 7; end
-- the macro book and page, picked as the game's own menu has it: a book by its name, a page by its number
function X.books()                                                   -- (-> 40 names)
    local l = nil;
    pcall(function() l = E.C.GM and E.C.GM.books and E.C.GM.books(); end);
    if type(l) ~= 'table' then l = {}; end
    for n = #l + 1, 40 do l[n] = ('Book%02d'):format(n); end
    return l;
end
local function tell(s) pcall(function() AshitaCore:GetChatManager():QueueCommand(1, s); end); C.MB.at = -99; end
function X.set_book(n) tell('/macro book ' .. max(1, min(40, n))); X.pick_book = false; end
function X.set_page(n) tell('/macro set ' .. max(1, min(10, n))); end
function X.header(dl, x, y, W, k)                                    -- (the layout's bars at the left, your macro book and page at the right -> how high)
    local tag, now = H.tools.tag, X.source(O.sel);
    local fx, how = x, cfg().ox_layout;
    local function one(src, t, sel)
        local w = floor(O.width('omni', 13 * k, t) + 24 * k);
        if tag(dl, 'src' .. src, fx, y, w, 28 * k, t, 1.08 * k, now == src) and now ~= src then O.sel = sel; end
        fx = fx + w + 5 * k;
    end
    if how == 'classic' or how == nil or now == 0 then one(0, 'Standard', 0); end
    for b = 1, BARS do if cfg()['ox' .. b] == true or now == b then one(b, (b == 1 and (cfg().ox2 or cfg().ox3 or cfg().ox4 or cfg().ox5 or cfg().ox6) ~= true) and 'HotBar' or 'Bar ' .. b, 100 * b); end end
    if cfg().ox_cross == true or now == 7 then one(7, 'CrossBar', 1000 + 100 * (X.set_now() - 1)); end
    local bk, pg = nil, nil; pcall(function() bk, pg = C.mb_bookpage(); end);
    local names = X.books();
    local bx = x + W - 10 * 25 * k;
    for n = 1, 10 do if tag(dl, 'mac_pg' .. n, bx + (n - 1) * 25 * k, y, 23 * k, 28 * k, tostring(n), 1.08 * k, n == pg) and n ~= pg then X.set_page(n); end end
    O.words(dl, 'omnihead', 20 * k, 'PAGE', bx - 6 * k, y + 4 * k, WH, 1, 1);
    bx = bx - 46 * k - 236 * k;
    if tag(dl, 'mac_bk_l', bx, y, 26 * k, 28 * k, '<', 1.2 * k) then X.set_book(((bk or 1) - 2) % 40 + 1); end
    if tag(dl, 'mac_bk', bx + 29 * k, y, 172 * k, 28 * k, bk and ('Book %d: %s'):format(bk, names[bk] or '') or 'Macro book', 1.08 * k, X.pick_book == true) then X.pick_book = not X.pick_book; end
    if tag(dl, 'mac_bk_r', bx + 204 * k, y, 26 * k, 28 * k, '>', 1.2 * k) then X.set_book((bk or 0) % 40 + 1); end
    return floor(38 * k);
end
function X.book_list(dl, x, y, W, HH, k)                             -- (every book by its name, over the rest of the page)
    local bk = nil; pcall(function() bk = C.mb_bookpage(); end);
    local names = X.books();
    O.words(dl, 'omnihead', 26 * k, 'PICK A MACRO BOOK', x, y, WH, 1, 0);
    local w, rh = (W - 4 * 6 * k) / 5, min(46 * k, (HH - 40 * k) / 8);
    for n = 1, 40 do
        if H.tools.tag(dl, 'mac_bk' .. n, x + ((n - 1) % 5) * (w + 6 * k), y + 38 * k + floor((n - 1) / 5) * rh, w, rh - 6 * k, ('%d  %s'):format(n, names[n]), 1.1 * k, n == bk) then X.set_book(n); end
    end
end
function X.buttons(dl, x, y, W, k, gap)                              -- (one of our bars, in the shape it has on the screen -> how high)
    local id, src, tag, lite = O.sel, X.source(O.sel), H.tools.tag, O.ORANGE[1];
    local function put(n, bx, by, z)
        bx, by, z = floor(bx), floor(by), floor(z);
        imgui.SetCursorScreenPos({ bx, by });
        if imgui.InvisibleButton('##omni_pb_' .. n, { z, z }) then O.sel = n; end
        local hov = imgui.IsItemHovered();
        if O.pad and O.pad.item('pb_' .. n, 'button', bx, by, z, z) then O.sel = n; end
        local r_ = X.real(n);
        local key = n < 1000 and (X.key(n) and X.says(X.key(n), true) or r_ < 20 and (r_ < 10 and 'C-' or 'A-') .. (r_ % 10 + 1) % 10) or '';
        O.button(dl, floor(r_ / 10) + 1, r_ % 10, bx, by, z, 1, nil, { edit = true, key = key, low = n < 1000 });
        if n >= 1000 then local r = max(6, z * 0.15); X.glyph(dl, X.sign(n), bx + z - r - 1, by + r + 1, r, 1); end
        if n == id then DL.R(dl, bx - 2, by - 2, bx + z + 2, by + z + 2, U4(1, 1, 1, 1), 0, 0, 3); elseif hov then DL.R(dl, bx - 1, by - 1, bx + z + 1, by + z + 1, U4(lite[1], lite[2], lite[3], 1), 0, 0, 2); end
    end
    local tx, high;                                                  -- (the words beside it)
    if src < 7 then
        local n = X.count(src);
        local cols = max(1, min(n, tonumber(cfg()['ox' .. src .. '_shape']) or 12));
        if math.ceil(n / cols) > 4 then cols = math.ceil(n / 4); end -- (a tall one: four rows at most in here)
        local rows = math.ceil(n / cols);
        local z = floor(({ 56, 50, 44, 36 })[rows] * k);
        for q = 0, n - 1 do put(100 * src + q, x + (q % cols) * (z + gap), y + floor(q / cols) * (z + gap), z); end
        tx, high = x + cols * (z + gap) + 18 * k, rows * (z + gap);
    else
        local set = floor((id - 1000) / 100);
        local st = 45 * k;
        local CW, CH, at, word = plan(st);
        local g = X.grips();
        for h = 0, 3 do
            local on = floor(id / 10) % 10 == h;
            local wx, wy = word(h);
            O.words(dl, 'omnihead', (h < 2 and 24 or 18) * k, h == 3 and g[3] or h == 2 and g[1] .. ' + ' .. g[2] or g[h + 1], x + wx, y + wy - (h < 2 and 3 or 1) * k, on and lite or GREY, 1, 0.5);
            for n = h == 2 and 4 or 0, h == 3 and 3 or 7 do local bx, by, u = at(h, n); put((h == 3 and 1030 or 1000 + 100 * set + 10 * h) + n, x + bx, y + by, u - 3 * k); end
        end
        tx, high = x + CW + 10 * k, CH - 8 * k;
        local sets = tonumber(cfg().ox0_sets) or 1;
        if sets > 1 then for i = 1, sets do if tag(dl, 'src_set' .. i, tx, y + 18 * k + (i - 1) * 27 * k, min(70 * k, x + W - tx), 25 * k, 'Set ' .. i, 1.05 * k, set == i - 1) then O.sel = 1000 + 100 * (i - 1) + (id - 1000) % 100; cfg().ox0_set = i; end end end
    end
    if src < 7 and x + W - tx > 200 * k then
        local sp = X.key(id);
        O.words(dl, 'omni', 14 * k, 'Key: ' .. (sp and X.says(sp) or X.real(id) < 20 and (X.real(id) < 10 and 'Ctrl + ' or 'Alt + ') .. (X.real(id) % 10 + 1) % 10 or 'none'), tx, y + 6 * k, WH, 1, 0, 190 * k);
        if tag(dl, 'src_keys', tx + 198 * k, y, 90 * k, 28 * k, 'Set keys', 1.08 * k, true) then X.start_keys(); end
        for g = 1, src > 1 and 2 or 0 do
            if tag(dl, 'src_copy' .. g, tx + (g - 1) * 134 * k, y + 34 * k, 128 * k, 28 * k, g == 1 and 'Copy Ctrl bar here' or 'Copy Alt bar here', 1.0 * k) then
                for n = 0, min(9, X.count(src) - 1) do
                    local from, l = (g - 1) * 10 + n, {};
                    for i = 0, 5 do local ok, t = pcall(C.mb_pline, from, i); l[i + 1] = ok and type(t) == 'string' and t or ''; end
                    X.put(100 * src + n, C.MB.names[from] or '', l, O.icon(from));
                end
                O.MF.drafts = {};
            end
        end
        if X.real(id) >= 100 then
            local by = cfg().ox_by or 'page';
            if src > 1 and X.same(src) then by = 'none'; end
            for i, t in ipairs(H.wrap(12.5 * k, by == 'none' and 'An extra button. It stays the same in every macro book.' or by == 'page' and 'An extra button. It changes with your macro book and page.' or 'An extra button. It changes with your macro book.', x + W - tx)) do O.words(dl, 'omni', 12.5 * k, t, tx, y + (66 + (i - 1) * 17) * k, GREY, 1, 0); end
        end
    end
    return floor(high);
end

function X.init(env, bars)
    E, O, H, C, cfg, imgui, DL, U4 = env, bars, bars.hud, env.C, env.cfg, env.imgui, env.DL, env.U4;
    for k, v in pairs(X.DEFAULTS) do if cfg()[k] == nil then cfg()[k] = v; end end
    -- the game's macro readers, told of our buttons too: what a button does, its recast and its picture all come from these
    local line, run_load, run_save, pad = C.mb_line, C.mb_load, C.mb_save, C.mb_pad;
    C.mb_line = function(id, l) if X.own(id) then local s = X.slot(id); return s and s.l and s.l[l + 1] or ''; end return line(id, l); end;
    X.load = function(id)
        local s = X.slot(id);
        local e = { id = id, raw = {}, plain = {}, lines = {}, name = { s and s.n or '' }, name0 = s and s.n or '' };
        for i = 1, 6 do local t = s and s.l and s.l[i] or ''; e.raw[i], e.plain[i], e.lines[i] = t, t, { t }; end
        return e;
    end;
    X.save = function(e)
        local l = {}; for i = 1, 6 do l[i] = e.lines[i][1]; end
        local s = X.slot(e.id);
        return X.put(e.id, e.name[1], l, s and s.p);
    end;
    C.mb_load = function(id) return (X.own(id) and X.load or run_load)(id); end;
    C.mb_save = function(e) return (X.own(e.id) and X.save or run_save)(e); end;
    C.mb_pad = function(...) if X.cross_on() then return 0; end return pad(...); end;   -- (the triggers are the cross bar's: the Ctrl and Alt rows don't open on them)
    local N, Z = env.EDIT.NAMES, env.EDIT.SIZE;
    for b = 0, BARS do N['ox' .. b .. '_x'], Z['ox' .. b .. '_x'] = b == 0 and 'Cross bar' or 'Bar ' .. b, { 'ox' .. b .. '_size', 0.4, 2.5 }; end
    local listed = env.EDIT.listed;
    env.EDIT.listed = function(kx) local b = type(kx) == 'string' and kx:match('^ox(%d)_x$'); if b then return O.on() and cfg().macrobar ~= false and cfg()[b == '0' and 'ox_cross' or 'ox' .. b] == true; end return listed(kx); end;
    ashita.events.register('unload', 'omnikeys_unload', function() X.stop_keys(); X.rebind(true); end);
end
return X;
