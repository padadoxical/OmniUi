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
X.SHAPES = { { 12, '12' }, { 6, '6 x 2' }, { 4, '4 x 3' }, { 3, '3 x 4' }, { 2, '2 x 6' }, { 1, '1 x 12' } };
X.DEFAULTS = { ob_use = true, ox_cross = false, ox_by = 'book', ox0_size = 1.0, ox0_sets = 1, ox0_show = 'always', ox0_pad = 'ps', ox0_set = 1, ox0_look = 'one' };
for b = 1, BARS do X.DEFAULTS['ox' .. b], X.DEFAULTS['ox' .. b .. '_n'], X.DEFAULTS['ox' .. b .. '_shape'], X.DEFAULTS['ox' .. b .. '_size'], X.DEFAULTS['ox' .. b .. '_show'] = false, 12, (b == 2 or b == 3) and 6 or 12, 1.0, 'always'; end

------------------------------------------------------------------ the buttons: bar b (1 to 6) button k (0 to 11) is 100 b + k; the cross
-- bar's set s, hold h (1 L2, 2 R2, 3 both), button k (0 to 7) is 1000 + 100 (s - 1) + 10 (h - 1) + k
function X.own(id) return (tonumber(id) or 0) >= 100; end
local function each(f)
    for b = 1, BARS do for k = 0, MOST - 1 do f(100 * b + k); end end
    for s = 0, 2 do for h = 0, 2 do for k = 0, 7 do f(1000 + 100 * s + 10 * h + k); end end end
end
function X.key_of_set()                                              -- (whose buttons these are: this macro book's, this book and page's, or always the same)
    local by, M = cfg().ox_by, C.MB;
    if by == 'none' then return 'all'; end
    if M.book then X.bk, X.pg = M.book, M.page; end
    if not X.bk then return nil; end                                 -- (not known yet: none, rather than another book's)
    return by == 'page' and ('b%dp%d'):format(X.bk, X.pg or 1) or 'b' .. X.bk;
end
local function shelf(make)
    local k = X.now;
    if not k then return nil; end
    local c = cfg();
    if type(c.ox_sets) ~= 'table' then if not make then return nil; end c.ox_sets = {}; end
    if type(c.ox_sets[k]) ~= 'table' then if not make then return nil; end c.ox_sets[k] = {}; end
    return c.ox_sets[k];
end
-- One macro, every layout: the cross bar's 72 buttons are the six key bars' 72. Its set 1 is bars 1 and 2: L2 the first eight of bar 1,
-- R2 the first eight of bar 2, both held the last four of each. (ox_link; off: each has its own)
local function twin(id)                                              -- (a cross bar's button -> its key bar's, and the other way)
    if id >= 1000 then
        local n = id - 1000;
        local b, h, k = 2 * floor(n / 100) + 1, floor(n / 10) % 10, n % 10;
        if h < 2 then return 100 * (b + h) + k; end
        return k < 4 and 100 * b + 8 + k or 100 * (b + 1) + 4 + k;
    end
    local b, k = floor(id / 100) - 1, id % 100;
    local s, two = floor(b / 2), b % 2;
    return 1000 + 100 * s + (k < 8 and 10 * two + k or 20 + 4 * two + k - 8);
end
local function was_twin(id) local n = id - 1000; local i = 24 * floor(n / 100) + 8 * (floor(n / 10) % 10) + n % 10; return 100 * (floor(i / 12) + 1) + i % 12; end   -- (as 0.9.36 had it)
X.twin = twin;
function X.linked() return cfg().ox_link == true; end
local function kept(id) return id >= 1000 and X.linked() and twin(id) or id; end   -- (where its macro is kept)
function X.link_step()                                               -- (sharing turned on or off: nobody's macros are lost by it)
    local c = cfg();
    local sets = type(c.ox_sets) == 'table' and c.ox_sets or {};
    if c.ox_twin ~= 2 then                                           -- (someone who plays on the cross bar alone: every macro stays under the button it was on)
        c.ox_twin = 2;
        local keys = false; for b = 1, BARS do keys = keys or c['ox' .. b] == true; end
        if c.ox_link == true and c.ox_was == true and c.ox_cross == true and not keys then
            for _, t in pairs(sets) do if type(t) == 'table' then
                local new = {};
                for s = 0, 2 do for h = 0, 2 do for q = 0, 7 do local id = 1000 + 100 * s + 10 * h + q; new['m' .. twin(id)] = t['m' .. was_twin(id)]; end end end
                for b = 1, BARS do for q = 0, MOST - 1 do local m = 'm' .. (100 * b + q); t[m] = new[m]; end end
            end end
            X.now = nil;
        end
    end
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
            for s = 0, 2 do for h = 0, 2 do for k = 0, 7 do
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
function X.slot(id) local t = shelf(); local s = t and t['m' .. kept(id)]; return type(s) == 'table' and s or nil; end
-- The first ten buttons of bar 1 are your Ctrl macros and of bar 2 your Alt macros, the game's own: written in one place, on every layout.
-- (One of ours already on such a button stays, until it is emptied.)
function X.real(id)                                                  -- (-> the button whose macro this one plays)
    if id < 100 or X.slot(id) then return id; end
    local q = id < 1000 and id or twin(id);
    local b, n = floor(q / 100), q % 100;
    return b <= 2 and n < 10 and 10 * (b - 1) + n or id;
end
function X.home(id)                                                  -- (the same macro's button in the layout you use)
    local how = cfg().ox_layout;
    if how == 'keys' then
        if id >= 1000 then return twin(id); end
        if id < 20 then local t = 100 * (floor(id / 10) + 1) + id % 10; if X.real(t) == id then return t; end end
    elseif how == 'cross' then
        if id >= 100 and id < 1000 then return twin(id); end
        if id < 20 then local t = twin(100 * (floor(id / 10) + 1) + id % 10); if X.real(t) == id then return t; end end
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
    local t = shelf(true);
    if not t then return false, 'your macro book is not known yet'; end
    local l, any = {}, false;
    for i = 1, 6 do l[i] = tostring(lines and lines[i] or ''); any = any or l[i]:find('%S') ~= nil; end
    name = tostring(name or '');
    t['m' .. kept(id)] = (any or name ~= '' or pic) and { n = name, l = l, p = pic } or nil;
    forget(id);
    if X.linked() then local o = twin(id); forget(o); if O.MF and O.MF.drafts then O.MF.drafts[o] = nil; end end
    E.save();
    return true;
end
local function kinds()                                               -- (which of the three are on)
    local c, any = cfg(), false;
    for b = 1, BARS do any = any or c['ox' .. b] == true; end
    return c.ob_use ~= false, any, c.ox_cross == true;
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
    if id >= 100 and X.linked() then M.flash[twin(id)] = os.clock(); end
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
local function on_bar(id) local b = floor(id / 100); return id < 1000 and cfg()['ox' .. b] == true and id % 100 < (tonumber(cfg()['ox' .. b .. '_n']) or MOST); end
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
    local h = floor(id / 10) % 10;
    return ({ 'L2 + ', 'R2 + ', 'L2 + R2 + ' })[h + 1], X.pad_word(id % 10);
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
    for k = 0, X.count(1) - 1 do
        local s = ROW[k + 1];
        if not t['m' .. (100 + k)] and not used[s] then if taken(s) then busy = busy + 1; else t['m' .. (100 + k)] = s; put = put + 1; end end
    end
    E.save();
    say(put > 0 and ('Bar 1: %d keys set.%s'):format(put, busy > 0 and (' %d were in use already.'):format(busy) or '') or 'Nothing to fill: those keys or buttons are taken.', put == 0);
end
-- The layouts: one is on the screen, the others are put away
X.LAYOUTS = { { 'classic', 'Ctrl and Alt', 'The game\'s two macro rows' }, { 'keys', 'Hotbar', 'Mouse and keyboard, any key you like' }, { 'cross', 'Cross bar', 'Controller: hold L2, R2 or both' } };
function X.layout(how)
    local c, first = cfg(), cfg().ox_layout == nil;
    local _, any = kinds();
    if how ~= 'keys' then
        if any and c.ox_layout == 'keys' then c.ox_had = {}; for b = 1, BARS do c.ox_had[b] = c['ox' .. b] == true; end end
        for b = 1, BARS do c['ox' .. b] = false; end
    else
        local had = type(c.ox_had) == 'table' and c.ox_had or {};
        if not any then for b = 1, BARS do if had[b] then c['ox' .. b], any = true, true; end end end
        if not any or first or c.ox_picked ~= true then c.ox1, c.ox2 = true, true; if not c.ox_picked and not had[2] then c.ox1_n, c.ox2_n, c.ox1_shape, c.ox2_shape, c.ox1_size, c.ox2_size = 10, 10, 12, 12, tonumber(c.ob1_size) or 1, tonumber(c.ob2_size) or 1; c.ox1_x, c.ox2_x = -1, -1; end end
        c.ox_picked = true;
    end
    local _, SH = E.screen();
    if how == 'cross' and c.ox_crossed ~= true then                  -- (never moved from the middle of the screen: down where the other bars were)
        c.ox_crossed = true;
        local y = tonumber(c.ox0_y) or -1;
        if math.abs(y - floor(SH * 0.42)) < 3 or math.abs(y - floor(SH * 0.79)) < 3 then c.ox0_x = -1; end
    end
    c.ob_use, c.ox_cross, c.ox_layout, c.ox_play = how == 'classic', how == 'cross', how, nil;
    O.sel = X.home(O.sel or 0);
    X.note = nil;
    E.save();
end
function X.start_keys()
    if not (vana and vana.binds and vana.binds.capture_begin) then print('OmniUI: this VanaCore is too old to set keys. Update it with the launcher.'); return; end
    local _, any = kinds();
    if not any then                                                  -- (nothing to point at: the layouts, and why)
        X.note = cfg().ox_layout == 'keys' and 'Turn on a bar first, then set its keys.' or 'Keys are for the Hotbar. Pick it here first.';
        H.show('Your bars');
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
local AT = {}; for k = 0, 7 do AT[X.PAD[k][1]] = k; end
function X.pad_word(k) local q = X.PAD[k]; return cfg().ox0_pad == 'xbox' and q[3] or q[2]; end
local P = { l = 0, r = 0, held = {}, lock = {}, run_at = {} };
X.P = P;
function X.cross_on() return cfg().ox_cross == true and cfg().macrobar ~= false and O.on(); end
local function mine() return X.cross_on() and os.clock() - (X.drawn or -9) < 0.5 and not E.editing() and not X.keying and C.mb_mine() and true or false; end
function X.hold()                                                    -- (0 neither, 1 L2, 2 R2, 3 both: down past 60, kept down to 20)
    P.ld, P.rd = P.l > (P.ld and 20 or 60), P.r > (P.rd and 20 or 60);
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
    if h == 0 or C.mb_free() then return false; end
    if n == 8 or n == 9 then
        if (tonumber(cfg().ox0_sets) or 1) > 1 then X.turn(n == 8 and -1 or 1);
        else X.page_turn(n == 8 and 'up' or 'down'); end             -- (one set: they turn your macro page, as the D-pad does on the game's own rows)
    elseif AT[n] then X.press(1000 + 100 * (X.set_now() - 1) + 10 * (h - 1) + AT[n]);
    else return false; end
    P.lock[n] = true;                                                -- (its release is the bar's too)
    return true;
end
local BIT = { [0] = 0x0001, [1] = 0x0002, [2] = 0x0004, [3] = 0x0008, [8] = 0x0100, [9] = 0x0200, [12] = 0x1000, [13] = 0x2000, [14] = 0x4000, [15] = 0x8000 };
local function rest() P.l, P.r, P.ld, P.rd, P.held, P.lock = 0, 0, nil, nil, {}, {}; end
function X.pad_state(e)                                              -- (an Xbox pad as the game reads it) -> taken, and nothing else should look at it
    if not mine() then if P.ld or P.rd or next(P.lock) then rest(); end return false; end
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
                if P.lock[n] or (h ~= 0 and AT[n] and not C.mb_free()) or (l1 and (n == 8 or n == 9)) then keep = bit.band(keep, bit.bnot(m)); end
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
    if not mine() then return false; end
    local l1 = C.mb_l1();
    if (l1 and (b == 8 or b == 9)) or (not l1 and (b == 16 or b == 17)) then
        trigger(b == 9 or b == 17, l1 and (st ~= 0 and 255 or 0) or st); X.hold();
        if st ~= 0 then e.blocked = true; end
        return true;
    end
    if l1 and (b == 16 or b == 17) then b, st = b - 8, st > 60 and 1 or 0; end
    if control(b, st ~= 0) then e.blocked = true; return true; end
    if AT[b] and X.hold() ~= 0 and not C.mb_free() then e.blocked = true; return true; end
    return false;
end
local POV = { [0] = 0, [9000] = 3, [18000] = 1, [27000] = 2 };
local FACE = { ps = { [48] = 14, [49] = 12, [50] = 13, [51] = 15 }, xbox = { [48] = 12, [49] = 13, [50] = 14, [51] = 15 } };
function X.pad_d(e, b, st, bl, br)                                   -- (a PlayStation or any other pad's button) -> taken
    if not mine() then return false; end
    if b == bl or b == br then
        trigger(b == br, st >= 128 and 255 or 0); X.hold();
        if st >= 128 then e.blocked = true; end                      -- (a release always reaches the game)
        return true;
    end
    if b == 32 then
        local n, hit = POV[st], false;
        for d = 0, 3 do if d ~= n and P.held[d] and not (st > 0 and st < 36000 and n == nil) then hit = control(d, false) or hit; end end
        if n then hit = control(n, true) or hit; end
        if hit or (X.hold() ~= 0 and not C.mb_free()) then e.blocked = true; return true; end
        return false;
    end
    local n = FACE[cfg().ox0_pad == 'xbox' and 'xbox' or 'ps'][b] or (b == 52 and bl ~= 52 and 8) or (b == 53 and br ~= 53 and 9) or (b == 54 and bl == 52 and 8) or (b == 55 and br == 53 and 9) or nil;
    if not n then return false; end
    if control(n, st >= 128) then e.blocked = true; return true; end
    if AT[n] and X.hold() ~= 0 and not C.mb_free() then e.blocked = true; return true; end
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
function X.glyph(dl, k, cx, cy, r, a)                                -- (the control's own sign in a dark disc)
    DL.CF(dl, cx, cy, r + 1, U4(0, 0, 0, 0.9 * a), 20); DL.CF(dl, cx, cy, r, U4(0.10, 0.14, 0.20, a), 20);
    local q = r * 0.52;
    if k < 4 then
        local c = U4(1, 1, 1, a);
        if k == 0 then DL.TF(dl, cx, cy - q, cx + q, cy + q * 0.7, cx - q, cy + q * 0.7, c); elseif k == 3 then DL.TF(dl, cx, cy + q, cx - q, cy - q * 0.7, cx + q, cy - q * 0.7, c);
        elseif k == 1 then DL.TF(dl, cx - q, cy, cx + q * 0.7, cy - q, cx + q * 0.7, cy + q, c); else DL.TF(dl, cx + q, cy, cx - q * 0.7, cy + q, cx - q * 0.7, cy - q, c); end
        return;
    end
    if cfg().ox0_pad == 'xbox' then local c = FX[k]; O.words(dl, 'omni', r * 1.35, X.PAD[k][3], cx, cy - r * 0.82, c, a, 0.5); return; end
    local c = FC[k]; c = U4(c[1], c[2], c[3], a);
    local th = max(1.5, r * 0.20);
    if k == 4 then DL.L(dl, cx, cy - q, cx + q, cy + q * 0.75, c, th); DL.L(dl, cx + q, cy + q * 0.75, cx - q, cy + q * 0.75, c, th); DL.L(dl, cx - q, cy + q * 0.75, cx, cy - q, c, th);
    elseif k == 5 then DL.R(dl, cx - q * 0.85, cy - q * 0.85, cx + q * 0.85, cy + q * 0.85, c, 0, 0, th);
    elseif k == 6 then DL.CF(dl, cx, cy, q, c, 18); DL.CF(dl, cx, cy, q - th, U4(0.10, 0.14, 0.20, a), 18);
    else DL.L(dl, cx - q * 0.8, cy - q * 0.8, cx + q * 0.8, cy + q * 0.8, c, th); DL.L(dl, cx + q * 0.8, cy - q * 0.8, cx - q * 0.8, cy + q * 0.8, c, th); end
end
local function draw_one(dl, id, x, y, s, a, edit)                    -- (one of ours: its key or its control in the corner; the mouse on it)
    local own, rid = id < 1000, X.real(id);
    local key = own and (X.key(id) and X.says(X.key(id), true) or rid < 20 and (rid < 10 and 'C-' or 'A-') .. (rid % 10 + 1) % 10) or '';   -- (the game's own keys for it still work)
    O.spots[id] = { x, y, s, os.clock() };
    local mx, my = imgui.GetMousePos();
    local on = mx >= x and mx < x + s and my >= y and my < y + s;
    O.button(dl, floor(rid / 10) + 1, rid % 10, x, y, s, a, recast(rid), { key = key, fight = chain(), edit = edit });
    if not own then local r = max(6, s * 0.15); X.glyph(dl, id % 10, x + s - r - 1, y + r + 1, r, a); end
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
function X.count(b) return max(1, min(MOST, floor(tonumber(cfg()['ox' .. b .. '_n']) or MOST))); end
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
        if b < 3 then
            local x, y = low(W, s, b == 2);
            if x and rows == 1 then return x, y; end
            if rows == 1 then return (SW - W) / 2, SH - (b == 2 and 1 or 2) * step - 12; end
        end
        if b == 1 then return (SW - W) / 2, SH - s - 12; elseif b == 2 then return 40, SH - rows * step - 12; elseif b == 3 then return SW - W - 40, SH - rows * step - 12; end
        return (SW - W) / 2, SH * 0.40 + (b - 4) * (s + 2 * gap);
    end, function(dl, x, y)
        if a > 0.01 then for k = 0, n - 1 do draw_one(dl, 100 * b + k, x + (k % cols) * step, y + floor(k / cols) * step, s, a, edit); end end
        if edit then O.words(dl, 'omnihead', 22 * sc, 'BAR ' .. b, x, y - 24 * sc, WH, 0.95, 0); end
    end);
end
function X.grips()                                                   -- (what the two triggers are called on your controller)
    local xb = cfg().ox0_pad == 'xbox';
    if C.mb_l1() then return xb and { 'LB', 'RB' } or { 'L1', 'R1' }; end
    return xb and { 'LT', 'RT' } or { 'L2', 'R2' };
end
local SPOT = { [0] = { 1, 0 }, { 0, 0.5 }, { 2, 0.5 }, { 1, 1 } };   -- (four in a diamond: up, left, right, down)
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
    local half, top, foot = 2 * four + floor(0.25 * s), one and 6 or floor(30 * sc), one and floor(40 * sc) or 0;
    local W, HH = one and half or 2 * half + mid, top + 2 * step + foot;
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
            for k = 0, 7 do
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
            if h ~= 0 then X.last = h; end
            local cur = X.last or 1;
            local mx, my = imgui.GetMousePos();
            eight(cur, x, (h ~= 0 or edit) and a or 0.78 * a, h ~= 0);
            book(x + half / 2, y + top - 3 * sc);
            local tw, th, ty = floor(half / 3 - 6 * sc), floor(25 * sc), y + top + 2 * step + floor(9 * sc);
            for i, q in ipairs({ { 1, xb[1] }, { 3, xb[1] .. ' + ' .. xb[2] }, { 2, xb[2] } }) do   -- (what is held; the mouse can look too)
                local tx = floor(x + (i - 1) * (half - tw) / 2);
                local on, over = q[1] == h, mx >= x + (i - 1) * (half - tw) / 2 and mx < x + (i - 1) * (half - tw) / 2 + tw and my >= ty and my < ty + th;
                local g = O.ORANGE[2];
                DL.RF(dl, tx, ty, tx + tw, ty + th, on and U4(g[1], g[2], g[3], a) or U4(0.035, 0.082, 0.157, (over and 0.95 or 0.75) * a), 0);
                DL.R(dl, tx, ty, tx + tw, ty + th, q[1] == cur and U4(lite[1], lite[2], lite[3], a) or U4(0, 0, 0, a), 0, 0, 1);
                O.words(dl, 'omni', 13 * sc, q[2], tx + tw / 2, ty + 4 * sc, (on or q[1] == cur) and WH or GREY, a, 0.5, tw - 6);
                if over and h == 0 and not edit and imgui.IsWindowHovered() and imgui.IsMouseClicked(0) then X.last = q[1]; end
            end
            marks(x + half / 2, y + top + 2 * step - 16 * sc, 23 * sc, 0);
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
local CARD = 176;
function X.cards_h(k) return floor((CARD + 12) * k); end
function X.cards(dl, x, y, W, k)                                     -- (the three layouts, each with your own macros on it; click one to have it)
    local gap = floor(12 * k);
    local w, h = floor((W - 2 * gap) / 3), floor(CARD * k);
    local lite, deep, now = O.ORANGE[1], O.ORANGE[2], cfg().ox_layout;
    for i, q in ipairs(X.LAYOUTS) do
        local px, how = floor(x + (i - 1) * (w + gap)), q[1];
        imgui.SetCursorScreenPos({ px, y });
        local hit = imgui.InvisibleButton('##oh_lay_' .. how, { w, h });
        local hov, on = imgui.IsItemHovered(), now == how;
        if O.pad and H.incard then local n = 'lay_' .. how; if O.pad.item(n, 'button', px, y, w, h) then hit = true; end hov = hov or O.pad.on(n); end
        DL.RF(dl, px, y, px + w, y + h, U4(0.035, 0.090, 0.165, hov and 1 or 0.92), 0);
        local function mini(id, bx, by, z)
            local r = X.real(id);
            O.button(dl, floor(r / 10) + 1, r % 10, floor(bx), floor(by), floor(z), (on or hov) and 1 or 0.75, nil, { bare = true, edit = true });
        end
        local mid, by = px + w / 2, y + 12 * k;
        if how == 'classic' then
            local z, g = floor((w - 66 * k) / 10 - 3 * k), 3 * k;
            local x0 = px + 50 * k;
            for r = 0, 1 do
                local ry = by + 14 * k + r * (z + 10 * k);
                O.words(dl, 'omnihead', 15 * k, r == 0 and 'CTRL' or 'ALT', x0 - 7 * k, ry + z / 2 - 8 * k, lite, 1, 1);
                for n = 0, 9 do mini(10 * r + n, x0 + n * (z + g), ry, z); end
            end
        elseif how == 'keys' then
            local g = 3 * k;
            local z = floor((w - 24 * k + g) / 10 - g);
            local x0 = mid - (10 * (z + g) - g) / 2;
            for r = 0, 1 do for n = 0, 9 do
                local bx, ry = x0 + n * (z + g), by + 2 * k + r * (z + 18 * k);
                mini(100 * (r + 1) + n, bx, ry, z);
                local key = X.key(100 * (r + 1) + n);
O.words(dl, 'omni', 10.5 * k, key and X.says(key, true) or (r == 0 and 'C-' or 'A-') .. (n + 1) % 10, bx + z / 2, ry + z + 1 * k, SOFT, 1, 0.5, z + g);
            end end
        else
            local z = 31 * k;
            local st = z + 3 * k;
            local all = 6 * st + 22 * k;
            local g = X.grips();
            for n = 0, 7 do
                local p = SPOT[n % 4];
                local bx, ry = mid - all / 2 + (n > 3 and 3 * st + 22 * k or 0) + p[1] * st, by + p[2] * st;
                mini(1000 + n, bx, ry, z);
                X.glyph(dl, n, bx + z - 4 * k, ry + 4 * k, 6 * k, 1);
            end
            for n, t in ipairs({ g[1], g[1] .. ' + ' .. g[2], g[2] }) do
                local tw, tx = 66 * k, mid + (n - 2) * 72 * k - 33 * k;
                DL.RF(dl, tx, by + 2 * st + 5 * k, tx + tw, by + 2 * st + 21 * k, n == 1 and U4(deep[1], deep[2], deep[3], 1) or U4(0.075, 0.170, 0.290, 0.92), 0);
                O.words(dl, 'omni', 10.5 * k, t, tx + tw / 2, by + 2 * st + 6.5 * k, WH, 1, 0.5, tw - 4);
            end
        end
        local fy = y + h - 62 * k;
        O.words(dl, 'omnihead', 25 * k, q[2]:upper(), px + 12 * k, fy + 5 * k, on and lite or WH, 1, 0, w - 110 * k);
        O.words(dl, 'omni', 12 * k, q[3], px + 12 * k, fy + 35 * k, SOFT, 1, 0, w - 24 * k);
        local bw = 78 * k;
        DL.RF(dl, px + w - bw - 10 * k, fy + 5 * k, px + w - 10 * k, fy + 29 * k, (on or hov) and U4(deep[1], deep[2], deep[3], 1) or U4(0.075, 0.170, 0.290, 0.92), 0);
        O.words(dl, 'omni', 12.5 * k, on and 'On now' or 'Use this', px + w - bw / 2 - 10 * k, fy + 9 * k, WH, 1, 0.5);
        DL.R(dl, px, y, px + w, y + h, on and U4(lite[1], lite[2], lite[3], 1) or hov and U4(1, 1, 1, 0.7) or U4(0, 0, 0, 1), 0, 0, on and 3 or hov and 2 or 1);
        if hit and not on then X.layout(how); H.dirty = os.clock(); end
    end
end
function X.page(dl, x, y, W, HH, k)
    local cg = cfg();
    local tag, lite = H.tools.tag, O.ORANGE[1];
    local dirty = false;
    local function put(key, v) cg[key] = v; dirty = true; end
    local tw = O.words(dl, 'omnihead', 36 * k, 'YOUR ', x, y - 4 * k, WH, 1, 0);
    O.words(dl, 'omnihead', 36 * k, 'BARS', x + tw, y - 4 * k, lite, 1, 0);
    local how = cg.ox_layout;
    O.words(dl, 'omni', 13.5 * k, X.note or how == nil and 'You have more than one on. Pick the one you use and the others hide.' or 'Pick one and the others hide. All three show your macros and follow your macro book.', x, y + 38 * k, (X.note or how == nil) and lite or SOFT, 1, 0, W - 260 * k);
    if how == 'keys' and tag(dl, 'bk_set', x + W - 246 * k, y, 120 * k, 34 * k, 'Set keys', 1.15 * k, true) then X.start_keys(); end
    if how ~= nil and tag(dl, 'bk_edit', x + W - 120 * k, y, 120 * k, 34 * k, 'Edit buttons', 1.1 * k) then O.sel = X.home(O.sel or 0); H.show('Edit buttons'); end
    X.cards(dl, x, y + 64 * k, W, k);
    how = cg.ox_layout;
    local yy = y + 66 * k + X.cards_h(k);
    local rh = min(37 * k, (y + HH - yy) / 8);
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
            if onoff(id, 'ox' .. b, b == 1 and 'Bar 1 (Ctrl)' or b == 2 and 'Bar 2 (Alt)' or 'Bar ' .. b) then
                local bx = x + 258 * k;
                turn(id .. '_s', 'ox' .. b .. '_shape', bx, 76 * k, X.SHAPES, 12);
                step(id .. '_n', 'ox' .. b .. '_n', bx + 86 * k, 138 * k, 1, 12, 1, '%d buttons', 12);
                step(id .. '_z', 'ox' .. b .. '_size', bx + 234 * k, 116 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
                turn(id .. '_h', 'ox' .. b .. '_show', bx + 360 * k, 128 * k, { { 'always', 'Always shown' }, { 'fight', 'In a fight' }, { 'mouse', 'Mouse over it' } }, 'always');
            end
            yy = yy + rh;
        end
    elseif how == 'cross' then
        choose('bkc_p', 'Controller', 'ox0_pad', { { 'ps', 'PlayStation' }, { 'xbox', 'Xbox' } }, 128, 'ps');
        choose('bkc_k', 'Look', 'ox0_look', { { 'one', 'One cross' }, { 'two', 'Side by side' } }, 128, 'one', function() if X.cross_w and (tonumber(cg.ox0_x) or -1) >= 0 then X.mid = cg.ox0_x + X.cross_w / 2; end end);
        choose('bkc_h', 'Show it', 'ox0_show', { { 'always', 'Always' }, { 'hold', 'While held' } }, 128, 'always');
        line('Size and sets');
        step('bkc_z', 'ox0_size', x + 150 * k, 128 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
        step('bkc_n', 'ox0_sets', x + 284 * k, 128 * k, 1, 3, 1, (tonumber(cg.ox0_sets) or 1) == 1 and '%d set' or '%d sets', 1);
        local o = C.mb_l1() and (cg.ox0_pad == 'xbox' and 'LT and RT' or 'L2 and R2') or (cg.ox0_pad == 'xbox' and 'LB and RB' or 'L1 and R1');
        O.words(dl, 'omni', 13 * k, 'While you hold: ' .. o .. ((tonumber(cg.ox0_sets) or 1) > 1 and ' change the set.' or ' turn your macro page.'), x + 426 * k, yy + 6 * k, GREY, 1, 0, W - 430 * k);
        yy = yy + rh;
    elseif how == 'classic' then
        O.words(dl, 'omni', 13.5 * k, 'Shape and size are on the Ctrl and Alt page, at the top.', x, yy + 5 * k, GREY, 1, 0, W);
    end
    if how == 'keys' or how == 'cross' then
        if cg.ox_link == false then
            line('Same macros');
            if tag(dl, 'bkl_on', x + 150 * k, yy, 150 * k, 28 * k, 'Use on both', 1.05 * k) then put('ox_link', true); end
            O.words(dl, 'omni', 13 * k, 'Right now the Hotbar and the Cross bar each keep their own extra macros.', x + 314 * k, yy + 6 * k, GREY, 1, 0, W - 318 * k);
            yy = yy + rh;
        end
        O.words(dl, 'omni', 13 * k, 'Buttons past your Ctrl and Alt macros.', x + 614 * k, yy + 6 * k, GREY, 1, 0, W - 616 * k);
        choose('bk_by', 'Extra buttons', 'ox_by', { { 'book', 'Change with book' }, { 'page', 'With book and page' }, { 'none', 'Never change' } }, 146, 'book');
    end
    if dirty then H.dirty = os.clock(); end
end

------------------------------------------------------------------ /omni > Action bars > Edit buttons: which bar, and its buttons
function X.source(id) return id < 100 and 0 or id < 1000 and floor(id / 100) or 7; end
function X.header(dl, x, y, W, k)                                    -- (-> how high the row of bars is)
    local tag, now = H.tools.tag, X.source(O.sel);
    local fx = x;
    local function one(src, t, sel)
        local w = floor(O.width('omni', 13 * k, t) + 24 * k);
        if tag(dl, 'src' .. src, fx, y, w, 28 * k, t, 1.08 * k, now == src) and now ~= src then O.sel = sel; end
        fx = fx + w + 5 * k;
    end
    local how = cfg().ox_layout;                                     -- (only the layout you use)
    if how == 'classic' or how == nil or now == 0 then one(0, 'Ctrl and Alt', 0); end
    for b = 1, BARS do if cfg()['ox' .. b] == true or now == b then one(b, 'Bar ' .. b, 100 * b); end end
    if cfg().ox_cross == true or now == 7 then one(7, 'Cross bar', 1000 + 100 * (X.set_now() - 1)); end
    if tag(dl, 'src_more', fx + 4 * k, y, 122 * k, 28 * k, 'Change layout', 1.08 * k) then H.show('Your bars'); end
    return floor(38 * k);
end
function X.buttons(dl, x, y, W, k, s, gap, lab)                      -- (one of our bars in the place of the two rows)
    local id, src, tag, lite = O.sel, X.source(O.sel), H.tools.tag, O.ORANGE[1];
    local rx = x + lab + 10 * (s + gap) + floor(14 * k);
    local function put(n, bx, by, z)
        imgui.SetCursorScreenPos({ bx, by });
        if imgui.InvisibleButton('##omni_pb_' .. n, { z, z }) then O.sel = n; end
        local hov = imgui.IsItemHovered();
        if O.pad and O.pad.item('pb_' .. n, 'button', bx, by, z, z) then O.sel = n; end
        local r_ = X.real(n);
        O.button(dl, floor(r_ / 10) + 1, r_ % 10, bx, by, z, 1, nil, { edit = true, key = n < 1000 and X.says(X.key(n), true) or '' });
        if n >= 1000 then local r = max(6, z * 0.15); X.glyph(dl, n % 10, bx + z - r - 1, by + r + 1, r, 1); end
        if n == id then DL.R(dl, bx - 2, by - 2, bx + z + 2, by + z + 2, U4(1, 1, 1, 1), 0, 0, 3); elseif hov then DL.R(dl, bx - 1, by - 1, bx + z + 1, by + z + 1, U4(lite[1], lite[2], lite[3], 1), 0, 0, 2); end
    end
    local y2 = y + s + gap;
    if src < 7 then
        local z = floor(min(s, (rx - x - 24 * k - 11 * gap) / 12));
        for n = 0, X.count(src) - 1 do put(100 * src + n, x + n * (z + gap), y, z); end
        local sp = X.key(id);
        O.words(dl, 'omni', 14 * k, 'Key: ' .. (sp and X.says(sp) or 'none'), x, y2 + 6 * k, sp and WH or GREY, 1, 0, 170 * k);
        if tag(dl, 'src_keys', x + 178 * k, y2, 90 * k, 28 * k, 'Set keys', 1.08 * k, true) then X.start_keys(); end
        for g = 1, src > 2 and 2 or 0 do
            if tag(dl, 'src_copy' .. g, x + (276 + (g - 1) * 134) * k, y2, 128 * k, 28 * k, g == 1 and 'Copy Ctrl bar here' or 'Copy Alt bar here', 1.0 * k) then
                for n = 0, min(9, X.count(src) - 1) do
                    local from, l = (g - 1) * 10 + n, {};
                    for i = 0, 5 do local ok, t = pcall(C.mb_pline, from, i); l[i + 1] = ok and type(t) == 'string' and t or ''; end
                    X.put(100 * src + n, C.MB.names[from] or '', l, O.icon(from));
                end
                O.MF.drafts = {};
            end
        end
    else
        local set = floor((id - 1000) / 100);
        local z = floor(min(s, (rx - x - 60 * k - 15 * gap * 0.6) / 16));
        local g = gap * 0.6;
        for h = 0, 1 do for n = 0, 7 do put(1000 + 100 * set + 10 * h + n, x + (h * 8 + n) * (z + g) + h * 22 * k + (n > 3 and 6 * k or 0), y + 18 * k, z); end O.words(dl, 'omni', 12 * k, 'Hold ' .. X.grips()[h + 1], x + h * (8 * (z + g) + 22 * k), y, SOFT, 1, 0); end
        O.words(dl, 'omni', 12 * k, 'Hold both', x, y + 24 * k + z, SOFT, 1, 0);
        for n = 0, 7 do put(1020 + 100 * set + n, x + n * (z + g) + (n > 3 and 6 * k or 0), y + 42 * k + z, z); end
        if (tonumber(cfg().ox0_sets) or 1) > 1 then
            for i = 1, tonumber(cfg().ox0_sets) do if tag(dl, 'src_set' .. i, x + 8 * (z + g) + 22 * k + (i - 1) * 66 * k, y + 42 * k + z, 60 * k, 28 * k, 'Set ' .. i, 1.05 * k, set == i - 1) then O.sel = 1000 + 100 * (i - 1) + (id - 1000) % 100; cfg().ox0_set = i; end end
        end
    end
    local by = cfg().ox_by or 'book';
    if X.real(id) < 100 then return true; end                        -- (the game's own macro: its book and page, drawn by the page itself)
    if x + W - rx > 100 * k then
        if by == 'none' then O.words(dl, 'omnihead', 24 * k, 'EVERY BOOK', rx, y + 2 * k, WH, 1, 0, x + W - rx);
        else O.words(dl, 'omnihead', 24 * k, 'BOOK ' .. tostring(X.bk or '?'), rx, y + 2 * k, WH, 1, 0, x + W - rx); if by == 'page' then O.words(dl, 'omnihead', 24 * k, 'PAGE ' .. tostring(X.pg or '?'), rx, y + 32 * k, lite, 1, 0, x + W - rx); end end
        for i, t in ipairs(H.wrap(12.5 * k, by == 'none' and 'These buttons stay the same.' or 'Change your macro book and these change with it.', x + W - rx)) do O.words(dl, 'omni', 12.5 * k, t, rx, y + (by == 'page' and 64 or 34) * k + (i - 1) * 17 * k, GREY, 1, 0); end
    end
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
