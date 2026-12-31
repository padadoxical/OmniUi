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
X.DEFAULTS = { ob_use = true, ox_cross = false, ox_by = 'book', ox0_size = 1.0, ox0_sets = 1, ox0_show = 'always', ox0_pad = 'ps', ox0_set = 1 };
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
-- One macro, both bars: the cross bar's 72 buttons are the six key bars' 72 (its set 1 is bars 1 and 2, L2 first, then R2, then both held),
-- so a macro added to either is on the other too. (ox_link; off: each has its own)
local function twin(id)                                              -- (a cross bar's button -> its key bar's, and the other way)
    if id >= 1000 then local n = id - 1000; local i = 24 * floor(n / 100) + 8 * (floor(n / 10) % 10) + n % 10; return 100 * (floor(i / 12) + 1) + i % 12; end
    local i = 12 * (floor(id / 100) - 1) + id % 100;
    return 1000 + 100 * floor(i / 24) + 10 * (floor(i / 8) % 3) + i % 8;
end
X.twin = twin;
function X.linked() return cfg().ox_link == true; end
local function kept(id) return id >= 1000 and X.linked() and twin(id) or id; end   -- (where its macro is kept)
function X.link_step()                                               -- (sharing turned on or off: nobody's macros are lost by it)
    local c = cfg();
    local sets = type(c.ox_sets) == 'table' and c.ox_sets or {};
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
function X.sync()
    X.link_step();
    local k = X.key_of_set();
    if k ~= X.now or X.names ~= C.MB.names then X.now, X.names = k, C.MB.names; each(forget); if O.MF then O.MF.drafts = {}; end end
end

------------------------------------------------------------------ playing one
function X.press(id)
    id = tonumber(id);
    if not id or not X.own(id) then return false; end
    local s = X.slot(id);
    if not s or O.what(id).kind == 'empty' then return false; end
    local M, g, k = C.MB, floor(id / 10) + 1, id % 10;
    M.flash[id] = os.clock();
    if X.linked() then M.flash[twin(id)] = os.clock(); end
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
    if cfg().ob_use ~= false and spec:find('^[%^!]%d$') then say(X.says(spec) .. ' already runs your ' .. (spec:sub(1, 1) == '^' and 'Ctrl' or 'Alt') .. ' bar.', true); return false; end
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
function X.play(how)                                                 -- (mouse and keyboard, a controller, or both: which bars are up)
    local c, any = cfg(), false;
    for b = 1, BARS do any = any or c['ox' .. b] == true; end
    if how == 'pad' then
        if any then c.ox_had = {}; for b = 1, BARS do c.ox_had[b] = c['ox' .. b] == true; c['ox' .. b] = false; end end
    elseif not any then
        for b = 1, BARS do if type(c.ox_had) == 'table' and c.ox_had[b] then c['ox' .. b], any = true, true; end end
        if not any then c.ox1 = true; end
    end
    c.ox_cross = how ~= 'keys';
    c.ox_play = how;
end
function X.playing()
    local any = false;
    for b = 1, BARS do any = any or cfg()['ox' .. b] == true; end
    return cfg().ox_cross == true and (any and 'both' or 'pad') or any and 'keys' or nil;
end
function X.start_keys()
    if not (vana and vana.binds and vana.binds.capture_begin) then print('OmniUI: this VanaCore is too old to set keys. Update it with the launcher.'); return; end
    local any = false;
    for b = 1, BARS do any = any or cfg()['ox' .. b] == true; end
    if not any then cfg().ox1 = true; E.save(); end                  -- (none on: the first one, or there is nothing to point at)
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
local function control(n, down)                                      -- (one control, as it goes down or up; told twice, by both pad events: counted once) -> the cross bar's?
    local was = P.held[n];
    P.held[n] = down or nil;
    if not down then local l = P.lock[n]; P.lock[n] = nil; return l == true; end
    if was then return P.lock[n] == true; end
    local h = X.hold();
    if h == 0 or C.mb_free() then return false; end
    if n == 8 or n == 9 then
        if (tonumber(cfg().ox0_sets) or 1) < 2 then return false; end
        X.turn(n == 8 and -1 or 1);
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
            if not (l1 and (n == 8 or n == 9)) then local d = bit.band(b, m) ~= 0; if d ~= (P.held[n] == true) then control(n, d); end end
        end
        if h == 0 and not next(P.lock) then return false; end
        if e.state_modified ~= nil then
            local w = ffi.cast('YUI_XSTATE*', e.state_modified).Gamepad;
            local keep = 0xFFFF;
            for n, m in pairs(BIT) do
                if P.lock[n] or (h ~= 0 and AT[n] and not C.mb_free()) or (l1 and (n == 8 or n == 9)) then keep = bit.band(keep, bit.bnot(m)); end
            end
            w.wButtons = bit.band(tonumber(w.wButtons) or 0, keep);
            if not l1 then w.bLeftTrigger, w.bRightTrigger = 0, 0; end   -- (the game never sees them: its own macro row stays shut)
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
    local n = FACE[cfg().ox0_pad == 'xbox' and 'xbox' or 'ps'][b] or (b == 52 and bl ~= 52 and 8) or (b == 53 and br ~= 53 and 9) or nil;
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
    local own = id < 1000;
    local key = own and X.says(X.key(id), true) or '';
    O.spots[id] = { x, y, s, os.clock() };
    local mx, my = imgui.GetMousePos();
    local on = mx >= x and mx < x + s and my >= y and my < y + s;
    O.button(dl, floor(id / 10) + 1, id % 10, x, y, s, a, recast(id), { key = key, fight = chain(), edit = edit });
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
        if b == 1 then return (SW - W) / 2, SH - s - 12; elseif b == 2 then return 40, SH - rows * step - 12; elseif b == 3 then return SW - W - 40, SH - rows * step - 12; end
        return (SW - W) / 2, SH * 0.40 + (b - 4) * (s + 2 * gap);
    end, function(dl, x, y)
        if a > 0.01 then for k = 0, n - 1 do draw_one(dl, 100 * b + k, x + (k % cols) * step, y + floor(k / cols) * step, s, a, edit); end end
        if edit then O.words(dl, 'omnihead', 22 * sc, 'BAR ' .. b, x, y - 24 * sc, WH, 0.95, 0); end
    end);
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
    local half, top = 2 * four + floor(0.25 * s), floor(30 * sc);
    local W, HH = 2 * half + mid, top + 2 * step;
    box(0, 'OmniUI Cross bar##omni_ox0', W, HH, function(SW, SH) return (SW - W) / 2, cg.ob_use == false and SH * 0.79 or SH * 0.42; end, function(dl, x, y)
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
        local xb = cg.ox0_pad == 'xbox';
        if C.mb_l1() then xb = xb and { 'LB', 'RB' } or { 'L1', 'R1' }; else xb = xb and { 'LT', 'RT' } or { 'L2', 'R2' }; end
        if h == 3 then                                               -- (both held: their own eight, in the middle)
            eight(3, x + floor((W - half) / 2), a, true); name(xb[1] .. ' + ' .. xb[2], x + W / 2, true, a);
        else
            for i = 1, 2 do
                local x0 = x + (i - 1) * (half + mid);
                local al = a * ((h ~= 0 and h ~= i) and 0.35 or 1);
                eight(i, x0, al, h == i); name(xb[i], x0 + half / 2, h == i, al);
            end
            if sets > 1 then
                for i = 1, sets do
                    local cy = y + top + step + (i - (sets + 1) / 2) * 26 * sc;
                    if i == set then DL.RF(dl, x + W / 2 - 11 * sc, cy - 11 * sc, x + W / 2 + 11 * sc, cy + 11 * sc, U4(O.ORANGE[2][1], O.ORANGE[2][2], O.ORANGE[2][3], a), 0); end
                    O.words(dl, 'omni', 13 * sc, tostring(i), x + W / 2, cy - 8 * sc, i == set and WH or GREY, a, 0.5);
                end
            end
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
function X.page(dl, x, y, W, HH, k)
    local cg = cfg();
    local tag, lite = H.tools.tag, O.ORANGE[1];
    local dirty = false;
    local function put(key, v) cg[key] = v; dirty = true; end
    local tw = O.words(dl, 'omnihead', 36 * k, 'YOUR ', x, y - 4 * k, WH, 1, 0);
    O.words(dl, 'omnihead', 36 * k, 'BARS', x + tw, y - 4 * k, lite, 1, 0);
    O.words(dl, 'omni', 13.5 * k, 'Turn on the ones you want. Move them with Edit layout, at the top.', x, y + 38 * k, SOFT, 1, 0);
    if tag(dl, 'bk_set', x + W - 150 * k, y, 150 * k, 36 * k, 'Set keys', 1.15 * k, true) then X.start_keys(); end
    local yy, rh = y + 66 * k, 38 * k;
    O.words(dl, 'omni', 14.5 * k, 'How you play', x, yy + 5 * k, WH, 1, 0);
    for i, q in ipairs({ { 'keys', 'Mouse and keyboard', 158 }, { 'pad', 'Controller', 110 }, { 'both', 'Both', 80 } }) do
        if tag(dl, 'bk_pl' .. i, x + ({ 150, 314, 430 })[i] * k, yy, q[3] * k, 28 * k, q[2], 1.05 * k, X.playing() == q[1]) then X.play(q[1]); dirty = true; end
    end
    yy = yy + rh;
    local function onoff(id, key, def, label)
        local on = cg[key]; if on == nil then on = def; end
        DL.RF(dl, x, yy - 6 * k, x + W, yy - 5 * k, U4(0.75, 0.80, 0.88, 0.12), 0);
        O.words(dl, 'omni', 14.5 * k, label, x, yy + 5 * k, on and WH or GREY, 1, 0, 146 * k);
        if tag(dl, id .. '_on', x + 150 * k, yy, 44 * k, 28 * k, 'On', 1.05 * k, on) then put(key, true); end
        if tag(dl, id .. '_off', x + 197 * k, yy, 44 * k, 28 * k, 'Off', 1.05 * k, not on) then put(key, false); end
        return on;
    end
    local function step(id, key, bx, w, lo, hi, d, f, def)
        local v = tonumber(cg[key]) or def;
        if tag(dl, id .. '_l', bx, yy, 26 * k, 28 * k, '-', 1.2 * k) then put(key, max(lo, floor((v - d) / d + 0.5) * d)); end
        O.words(dl, 'omni', 13 * k, f:format(v), bx + w / 2, yy + 6 * k, WH, 1, 0.5);
        if tag(dl, id .. '_m', bx + w - 26 * k, yy, 26 * k, 28 * k, '+', 1.2 * k) then put(key, min(hi, floor((v + d) / d + 0.5) * d)); end
    end
    local function turn(id, key, bx, w, list, def)                   -- (click: the next one)
        local at = 1; for i, q in ipairs(list) do if (cg[key] == nil and def or cg[key]) == q[1] then at = i; end end
        if tag(dl, id, bx, yy, w, 28 * k, list[at][2], 1.05 * k) then put(key, list[at % #list + 1][1]); end
    end
    local function edit(id, sel) if tag(dl, id, x + W - 92 * k, yy, 92 * k, 28 * k, 'Edit buttons', 1.0 * k) then O.sel = sel; H.show('Edit buttons'); end end
    onoff('bk0', 'ob_use', true, 'Ctrl and Alt bars'); edit('bk0_e', 0);
    O.words(dl, 'omni', 13 * k, "The game's own macros, from your open macro page.", x + 258 * k, yy + 6 * k, GREY, 1, 0, W - 370 * k);
    yy = yy + rh;
    for b = 1, BARS do
        local id = 'bk' .. b;
        if onoff(id, 'ox' .. b, false, 'Key bar ' .. b) then
            local bx = x + 258 * k;
            turn(id .. '_s', 'ox' .. b .. '_shape', bx, 76 * k, X.SHAPES, 12);
            step(id .. '_n', 'ox' .. b .. '_n', bx + 86 * k, 138 * k, 1, 12, 1, '%d buttons', 12);
            step(id .. '_z', 'ox' .. b .. '_size', bx + 234 * k, 116 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
            turn(id .. '_h', 'ox' .. b .. '_show', bx + 360 * k, 128 * k, { { 'always', 'Always shown' }, { 'fight', 'In a fight' }, { 'mouse', 'Mouse over it' } }, 'always');
            edit(id .. '_e', 100 * b);
        end
        yy = yy + rh;
    end
    if onoff('bkc', 'ox_cross', false, 'Controller cross bar') then
        local bx = x + 258 * k;
        turn('bkc_p', 'ox0_pad', bx, 96 * k, { { 'ps', 'PlayStation' }, { 'xbox', 'Xbox' } }, 'ps');
        step('bkc_n', 'ox0_sets', bx + 106 * k, 118 * k, 1, 3, 1, '%d sets', 1);
        step('bkc_z', 'ox0_size', bx + 234 * k, 116 * k, 0.4, 2.5, 0.05, '%.2fx', 1);
        turn('bkc_h', 'ox0_show', bx + 360 * k, 128 * k, { { 'always', 'Always shown' }, { 'hold', 'While held' } }, 'always');
        edit('bkc_e', 1000);
    end
    yy = yy + rh;
    onoff('bkl', 'ox_link', true, 'Shared macros');
    O.words(dl, 'omni', 13 * k, cg.ox_link ~= false and 'Add a macro to a key bar or the cross bar and it works on both.' or 'The key bars and the cross bar each have their own macros.', x + 258 * k, yy + 6 * k, GREY, 1, 0, W - 262 * k);
    yy = yy + rh + 4 * k;
    O.words(dl, 'omni', 14.5 * k, 'Buttons change with', x, yy + 5 * k, WH, 1, 0);
    for i, q in ipairs({ { 'book', 'Macro book' }, { 'page', 'Book and page' }, { 'none', 'Never' } }) do
        if tag(dl, 'bk_by' .. i, x + (258 + (i - 1) * 130) * k, yy, 124 * k, 28 * k, q[2], 1.05 * k, (cg.ox_by or 'book') == q[1]) then put('ox_by', q[1]); end
    end
    O.words(dl, 'omni', 13 * k, 'Cross bar: hold ' .. (C.mb_l1() and 'L1, R1' or 'L2, R2') .. ' or both, then press the D-pad or a face button.' .. ((tonumber(cg.ox0_sets) or 1) > 1 and not C.mb_l1() and ' L1 and R1 change the set while you hold.' or ''), x, yy + 38 * k, GREY, 1, 0, W);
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
    one(0, 'Ctrl and Alt', 0);
    for b = 1, BARS do if cfg()['ox' .. b] == true or now == b then one(b, 'Key bar ' .. b, 100 * b); end end
    if cfg().ox_cross == true or now == 7 then one(7, 'Cross bar', 1000 + 100 * (X.set_now() - 1)); end
    if tag(dl, 'src_more', fx + 4 * k, y, 108 * k, 28 * k, 'Add a bar', 1.08 * k) then H.show('Your bars'); end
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
        O.button(dl, floor(n / 10) + 1, n % 10, bx, by, z, 1, nil, { edit = true, key = n < 1000 and X.says(X.key(n), true) or '' });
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
        for g = 1, 2 do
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
        if X.linked() then local o = twin(id); O.words(dl, 'omni', 12 * k, ('Also key bar %d, button %d'):format(floor(o / 100), o % 100 + 1), x + 8 * (z + g) + 22 * k, y + 78 * k + z, SOFT, 1, 0); end
        for h = 0, 1 do for n = 0, 7 do put(1000 + 100 * set + 10 * h + n, x + (h * 8 + n) * (z + g) + h * 22 * k + (n > 3 and 6 * k or 0), y + 18 * k, z); end O.words(dl, 'omni', 12 * k, h == 0 and 'Hold L2' or 'Hold R2', x + h * (8 * (z + g) + 22 * k), y, SOFT, 1, 0); end
        O.words(dl, 'omni', 12 * k, 'Hold both', x, y + 24 * k + z, SOFT, 1, 0);
        for n = 0, 7 do put(1020 + 100 * set + n, x + n * (z + g) + (n > 3 and 6 * k or 0), y + 42 * k + z, z); end
        if (tonumber(cfg().ox0_sets) or 1) > 1 then
            for i = 1, tonumber(cfg().ox0_sets) do if tag(dl, 'src_set' .. i, x + 8 * (z + g) + 22 * k + (i - 1) * 66 * k, y + 42 * k + z, 60 * k, 28 * k, 'Set ' .. i, 1.05 * k, set == i - 1) then O.sel = 1000 + 100 * (i - 1) + (id - 1000) % 100; cfg().ox0_set = i; end end
        end
    end
    local by = cfg().ox_by or 'book';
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
    for b = 0, BARS do N['ox' .. b .. '_x'], Z['ox' .. b .. '_x'] = b == 0 and 'Cross bar' or 'Key bar ' .. b, { 'ox' .. b .. '_size', 0.4, 2.5 }; end
    local listed = env.EDIT.listed;
    env.EDIT.listed = function(kx) local b = type(kx) == 'string' and kx:match('^ox(%d)_x$'); if b then return O.on() and cfg().macrobar ~= false and cfg()[b == '0' and 'ox_cross' or 'ox' .. b] == true; end return listed(kx); end;
    ashita.events.register('unload', 'omnikeys_unload', function() X.stop_keys(); X.rebind(true); end);
end
return X;
