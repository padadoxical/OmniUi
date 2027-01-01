-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_over.lua : the game's lists with small pictures (abilities, spells, items...) in YunaUI's look. Those pictures can't
-- be drawn by YunaUI, so the game's window isn't hidden: YunaUI's is laid right over it, with an opening where each picture is.
-- It takes no mouse: clicks, the wheel and the keys all go to the game's own list under it.
--
-- A window it can't make out is left alone: the game's own shows, recoloured (windowskin.lua).
local V = {};
local E, D, Use = nil, nil, nil;                                     -- (yunaui.lua's own; gamemenus_draw.lua; gamemenus_use.lua)
local use_bad = false;
local MOST_HOLES = 48;

function V.init(env, draw, use) E, D, Use = env, draw, use; end

---------------------------------------------------------------------------------------------------- what it shows
local split_numbers;
local function scale_of(w) return math.max(0.5, tonumber(w.scale) or 1); end
-- Its rows, one under the other, evenly (nil: it isn't a list)
local function rows_of(w, k)
    local out = {};
    for _, r in ipairs(w.rows or {}) do
        if r.id >= 1 and r.id <= (tonumber(w.count) or 0) and r.w > 40 * k and r.w >= w.w * 0.4 and r.h > 8 * k then   -- (across the window: a trade's OK and Cancel aren't a list)
            if (r.text or '') ~= '' then return nil; end             -- (buttons with words: gamemenus_read's)
            out[#out + 1] = r;
        end
    end
    if #out == 0 or #(w.rows or {}) < 2 then return nil; end
    table.sort(out, function(a, b) return a.id < b.id; end);
    for i = 2, #out do
        local step = out[i].y - out[i - 1].y;
        if math.abs(out[i].x - out[1].x) > 2 * k or step < 10 * k or step > 40 * k or math.abs(step - (out[2].y - out[1].y)) > 2 * k then return nil; end
    end
    return out;
end
-- The words, each once (drawn again over themselves: the last, it's the one seen)
local function words_of(w)
    local out = {};
    for _, l in ipairs(w.lines or {}) do
        local s = E.clean(l.text or ''):gsub('^(%d) (%d)%f[%D]', '%1%2'):gsub('^(%d%d) (%d)%f[%D]', '%1%2');   -- ("1 2 Fire Cluster": twelve of them, the 1 so narrow that a space seemed to follow)
        for i = #out, 1, -1 do local q = out[i]; if q.text == s and math.abs(q.y - l.y) < l.h * 0.6 and math.abs(q.x - l.x) < l.h * 0.6 then table.remove(out, i); end end
        if s ~= '' then out[#out + 1] = { text = s, x = l.x, y = l.y, w = l.w, h = l.h, color = l.color }; end
    end
    for i = #out, 2, -1 do                                           -- (or its digits come one by one)
        local a, b = out[i - 1], out[i];
        if a.text:find('^%d%d?$') and b.text:find('^%d$') and math.abs(a.y - b.y) < b.h * 0.4 and b.x > a.x and b.x - (a.x + a.w) < b.h * 0.5 then a.text, a.w = a.text .. b.text, b.x + b.w - a.x; table.remove(out, i); end
    end
    return out;
end
local function in_row(r, y) return y >= r.y and y < r.y + r.h; end
local function grey(s)                                               -- (how light a colour with no hue is; nil: it has one)
    local r, g, b = tostring(s or ''):match('^#(%x%x)(%x%x)(%x%x)');
    if not r then return nil; end
    r, g, b = tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255;
    local mx = math.max(r, g, b);
    return mx - math.min(r, g, b) < 0.12 and mx or nil;
end
-- The picture before a row's words: where the game says it is, else a square as tall as the row
local function icon_of(w, r, tx, k)
    local best = nil;
    for _, p in ipairs(w.pictures or {}) do
        if in_row(r, p.y + p.h / 2) and p.w >= 9 * k and p.w <= 26 * k and p.h >= 9 * k and p.h <= 26 * k and p.x + p.w <= tx + 3 * k and p.x > w.x + 3 * k
            and (not best or p.x > best.x) then best = p; end
    end
    if best then return { best.x, best.y, best.x + best.w, best.y + best.h }, grey(best.color); end
    local room = tx - 2 * k - (w.x + 4 * k);
    if room < 12 * k then return nil; end
    local side = math.min(r.h, room);
    local x1, y0 = tx - 2 * k, r.y + (r.h - side) / 2;
    return { x1 - side, y0, x1, y0 + side };
end
-- The other small pictures (a scroll bar, a mark): not its frame's, its background or the picked row's bar
local function others(w, rows, k, holes)
    for _, p in ipairs(w.pictures or {}) do
        local cy = p.y + p.h / 2;
        local edge = p.x <= w.x + 3 * k or p.y <= w.y + 3 * k or p.x + p.w >= w.x + w.w - 3 * k or p.y + p.h >= w.y + w.h - 3 * k;
        if not edge and p.w <= 40 * k then
            local mine = false;
            for _, r in ipairs(rows) do if in_row(r, cy) and p.h < r.h * 1.6 and p.x < r.x + r.w - 20 * k then mine = true; end end   -- (in a row: its picture, seen to, or its bar)
            if not mine then holes[#holes + 1] = { p.x, p.y, p.x + p.w, p.y + p.h }; end
        elseif not edge and p.h > 40 * k and p.w < w.w * 0.9 then return false; end   -- (a big picture: a portrait, a map)
    end
    return true;
end
-- "12Earth Cluster": a number of two digits ends so near its item's name that both come as one word. It's cut in two again:
-- the names all begin in one column, right of the pictures (as wide as a row is tall)
split_numbers = function(info, rows)
    local column, joined = nil, {};
    for _, r in ipairs(rows) do
        for i, l in ipairs(info.lines) do
            if in_row(r, l.y + l.h / 2) then
                local n, name = l.text:match('^(%d%d?%d?%d?)%s*(%D.*)$');
                if n and l.x < r.x + r.h * 0.8 then joined[#joined + 1] = { i = i, n = n, name = name, r = r };
                elseif not l.text:match('^%d+$') and l.x >= r.x + r.h * 0.6 and l.x <= r.x + r.h * 1.6 then column = math.min(column or l.x, l.x); end
            end
        end
    end
    for _, j in ipairs(joined) do
        local l = info.lines[j.i];
        local x = math.max(l.x + 4, column or (j.r.x + j.r.h));
        info.lines[#info.lines + 1] = { text = j.name, x = x, y = l.y, w = math.max(8, l.x + l.w - x), h = l.h, color = l.color };
        l.text, l.w = j.n, math.max(4, x - 1 - l.x);
    end
end
-- "Goblin" with "Brawler" under it: a long name on two lines of one row (the list of what is near, in a narrow window). One line of ours
local function join_stacked(info, rows)
    for _, r in ipairs(rows) do
        local mine = {};
        for _, l in ipairs(info.lines) do if not l.gone and in_row(r, l.y + l.h / 2) then mine[#mine + 1] = l; end end
        table.sort(mine, function(a, b) if math.abs(a.y - b.y) > 3 then return a.y < b.y; end return a.x < b.x; end);
        local at = nil;
        for _, l in ipairs(mine) do
            if at and l.y - at.last > math.max(3, l.h * 0.35) and l.x < at.right and at.x < l.x + l.w and not at.text:match('^%d+$') and not l.text:match('^[%d,%.]+%a?$') then
                at.last, at.right = l.y, math.max(at.right, l.x + l.w);
                at.text, at.w = at.text .. ' ' .. l.text, at.w + l.w + 4;
                at.x = math.min(at.x, l.x);
                l.gone, info.joined = true, true;
            elseif not at or l.x < at.x then at = l; at.last, at.right = l.y, l.x + l.w; end
        end
    end
    for i = #info.lines, 1, -1 do if info.lines[i].gone then table.remove(info.lines, i); end end
end
---------------------------------------------------------------------------------------------------- how bright the game draws a row
-- What can't be picked now (already in the trade, not for this slot...) the game draws fainter: darker or see-through, and
-- only the first of the two is in what VanaCore tells. So while a list is up its letters are looked at as they're drawn
local seen, listening, deaf, collect, next_look = {}, false, false, false, 0;
local FAINT = 0.80;                                                  -- (full is 1: a half-bright grey 0.5, a half see-through one 0.5)
local function on_draw(e)
    if not collect or e.primitive_type ~= 5 or e.primitive_count ~= 2 or e.vertex_stream_zero_stride ~= 28 or #seen >= 6000 then return; end
    local ffi = require('ffi');
    local v = ffi.cast('float*', e.vertex_stream_zero_data);
    local x0, y0, x1, y1 = math.min(v[0], v[21]), math.min(v[1], v[22]), math.max(v[0], v[21]), math.max(v[1], v[22]);
    if x1 - x0 < 1 or x1 - x0 > 48 or y1 - y0 < 3 or y1 - y0 > 48 then return; end
    local c = tonumber(ffi.cast('uint32_t*', e.vertex_stream_zero_data)[4]);
    local a, r, g, b = math.floor(c / 0x1000000), math.floor(c / 0x10000) % 256, math.floor(c / 0x100) % 256, c % 256;
    seen[#seen + 1] = { (x0 + x1) / 2, (y0 + y1) / 2, math.min(1, math.max(r, g, b) / 127) * math.min(1, a / 127) };
end
function V.listen(on)                                                -- (only while one of these lists is up)
    if on == listening or (on and deaf) then return; end
    listening, seen, collect = on, {}, on;
    local ok = pcall(function()
        if on then ashita.events.register('d3d_dpup', 'yui_menurows', on_draw); else ashita.events.unregister('d3d_dpup', 'yui_menurows'); end
    end);
    if on and not ok then listening, deaf = false, true; end
end
function V.frame_done()
    if not listening then return; end
    if collect and #seen > 0 then next_look = os.clock() + 0.1; end
    seen, collect = {}, os.clock() >= next_look;
end
local function brightness(info)                                      -- (each row's words: the brightest letter, so not a shadow)
    if not listening or #seen == 0 then return; end
    for _, r in ipairs(info.rows) do
        local most, n = 0, 0;
        for _, q in ipairs(seen) do
            if q[2] > r.y0 and q[2] < r.y1 and q[1] > r.name.x and q[1] < r.name.x + math.max(r.name.w, 20) then most, n = math.max(most, q[3]), n + 1; end
        end
        if n >= 2 then r.bright = most; end
    end
end

-- What's drawn over this window (nil: nothing, the game's own shows)
function V.read(w)
    if not w or not w.drawn or w.closing or w.hidden then return nil; end
    if w.players and #w.players > 0 then return nil; end             -- (/sea, the linkshell list: their jobs are pictures in the rows)
    local k = scale_of(w);
    local rows = rows_of(w, k);
    if not rows then return nil; end
    local info = { k = k, rows = {}, lines = words_of(w), holes = {} };
    split_numbers(info, rows);
    join_stacked(info, rows);
    local light = 0;
    for _, l in ipairs(info.lines) do light = math.max(light, grey(l.color) or 0); end
    local worded = 0;
    for _, r in ipairs(rows) do
        local tx = nil;
        for _, l in ipairs(info.lines) do
            if in_row(r, l.y + l.h / 2) then l.mid = r.y + r.h / 2; tx = math.min(tx or l.x, l.x); end
        end
        if tx then
            local first, last = nil, nil;
            local mine = {};
            for _, l in ipairs(info.lines) do if l.mid == r.y + r.h / 2 then mine[#mine + 1] = l; end end
            table.sort(mine, function(a, b) return a.x < b.x; end);
            first, last = mine[1], mine[#mine];
            -- how many there are, on the item's picture: the game's own shows, with the picture
            local number = #mine > 1 and first.text:match('^%d+$') ~= nil and first.x + first.w <= mine[2].x + 4 * k and mine[2].x - w.x < 60 * k;
            if number then first, tx = mine[2], mine[2].x; end
            worded = worded + 1;
            local icon, shade = icon_of(w, r, tx, k);
            if number and icon then
                icon[1], icon[3] = math.max(w.x + 3 * k, math.min(icon[1], mine[1].x - 1)), math.max(icon[3], math.min(tx - 1, mine[1].x + mine[1].w));
                mine[1].game = true;
            end
            if r.disabled or (shade and shade < 0.75) then first.dim = true; end   -- (the game has its button, or its picture, grey)
            if icon then info.holes[#info.holes + 1] = icon; end
            info.rows[#info.rows + 1] = { x0 = math.max(w.x + 5 * k, math.min(r.x, icon and icon[1] - 1 or r.x)), x1 = math.max(math.min(w.x + w.w - 6 * k, r.x + r.w), w.x + w.w - 12 * k), y0 = r.y, y1 = r.y + r.h,
                from = icon and icon[3] + 1 or nil, icon = icon, name = first, alone = first == last, cursor = r.id == w.cursor };
        end
    end
    if worded == 0 then return nil; end
    for _, l in ipairs(info.lines) do
        local g = grey(l.color);
        l.dim = l.dim or (g ~= nil and (g < light * 0.9 or g < 0.7));                        -- (what can't be used now is darker than the rest)
        if g then l.color = nil; end
    end
    local own = {};
    if not others(w, rows, k, own) then return nil; end
    -- (a bar drawn as its two ends - how far an objective is: one piece, its middle too)
    for i = #own, 2, -1 do
        for j = 1, i - 1 do
            local a, b = own[i], own[j];
            if a[1] > b[1] then a, b = b, a; end
            local gap = b[1] - a[3];
            if math.abs(a[2] - b[2]) < 3 * k and math.abs(a[4] - b[4]) < 3 * k and a[4] - a[2] <= 18 * k and gap > 20 * k and gap < 150 * k and a[1] > w.x + w.w * 0.5 then
                own[j] = { a[1], math.min(a[2], b[2]), b[3], math.max(a[4], b[4]) };
                table.remove(own, i);
                break;
            end
        end
    end
    -- (a name whose end only comes near one: still ours, made to end before it. Given back whole it came in the game's thick letters on a
    --  dark patch, and under the picked row's bar not at all)
    for _, l in ipairs(info.lines) do
        for _, h in ipairs(own) do
            if not l.text:match('^[%d%s/%%,%.]+$') and l.x < h[1] - 24 * k and l.x + l.w > h[1] - 4 * k and l.y < h[4] and h[2] < l.y + l.h then
                l.stop = math.min(l.stop or h[1], h[1]);
                l.w = math.max(8, h[1] - 4 * k - l.x);
            end
        end
    end
    -- (words on one of its other pictures - a button, a box: the game's own show there, whole, and aren't written again)
    local more = true;
    while more do
        more = false;
        for _, l in ipairs(info.lines) do
            if not l.game then
                for _, h in ipairs(own) do
                    if l.x < h[3] and h[1] < l.x + l.w and l.y < h[4] and h[2] < l.y + l.h then
                        l.game, more = true, true;
                        h[1], h[2], h[3], h[4] = math.min(h[1], l.x), math.min(h[2], l.y), math.max(h[3], l.x + l.w), math.max(h[4], l.y + l.h);
                    end
                end
            end
        end
    end
    for _, h in ipairs(own) do info.holes[#info.holes + 1] = h; end
    if #info.holes > MOST_HOLES then return nil; end
    return info;
end
-- How many the list has in all, and the first one seen -> total, page, first (nil: not known). The game's list object: its
-- window at +8, the rows a page +18h, the first drawn +1Ah, past the last +1Ch, how many +20h
function V.scroll(count)
    local out = nil;
    pcall(function()
        local obj = E.menu_ptrs();
        if not obj or not E.readable(obj + 0xC) then return; end
        local rd = ashita.memory.read_uint32;
        local own = rd(obj + 0xC);
        if not E.readable(own, 0x28) or rd(own + 8) ~= obj then return; end
        local a, b, c = rd(own + 0x18), rd(own + 0x1C), rd(own + 0x20);
        local page, first, last, total = a % 0x10000, math.floor(a / 0x10000), b % 0x10000, c % 0x10000;
        if page >= 1 and page <= 40 and page >= count and total >= last and total < 5000 and last > first and last - first <= page then out = { total, page, first }; end
    end);
    if out then return out[1], out[2], out[3]; end
    return nil;
end

---------------------------------------------------------------------------------------------------- drawing it
-- The box x0,y0-x1,y1 filled but for the holes: in bands between their tops and bottoms -> f(x0, y0, x1, y1) for each piece
function V.around(x0, y0, x1, y1, holes, f)
    local cuts = { y0, y1 };
    for _, h in ipairs(holes) do for _, y in ipairs({ h[2], h[4] }) do if y > y0 and y < y1 then cuts[#cuts + 1] = y; end end end
    table.sort(cuts);
    for i = 1, #cuts - 1 do
        local a, b = cuts[i], cuts[i + 1];
        if b > a then
            local on = {};
            for _, h in ipairs(holes) do if h[2] < b and h[4] > a then on[#on + 1] = h; end end
            table.sort(on, function(p, q) return p[1] < q[1]; end);
            local x = x0;
            for _, h in ipairs(on) do
                if h[1] > x then f(x, a, math.min(h[1], x1), b); end
                x = math.max(x, h[3]);
            end
            if x < x1 then f(x, a, x1, b); end
        end
    end
end
local flags = nil;
local function begin(name, x, y, w, h)
    local imgui = E.imgui;
    flags = flags or bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoInputs, ImGuiWindowFlags_NoScrollbar,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav);
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    return imgui.Begin('OmniUI Over ' .. name .. '##yui_gv_' .. name, { true }, flags);
end
local LEARN = { known = { 0.42, 0.95, 0.50 }, now = { 1.0, 0.90, 0.25 }, later = { 1, 1, 1 }, no = { 0.50, 0.53, 0.58 } };   -- (a scroll's line: green yours, yellow you can learn it, white your level is too low, grey your job can't)
-- What can't be used now: grey, with how long it still takes
local function mark(name, info)
    brightness(info);
    local oksh, shells = pcall(Use.shells, name, info.rows);
    for i, r in ipairs(info.rows) do
        r.off, r.wait = false, nil;
        if not use_bad then
            local ok, off, wait = pcall(Use.cant, name, r.name.text);
            if ok then r.off, r.wait = off, wait; else use_bad = true; E.err('gamemenus_use', off); end   -- (it can't be told: the game's own colours)
        end
        local okw, no = pcall(Use.wear, name, r.name.text);
        if okw and no ~= nil then r.off, r.name.off, r.name.dim = no, no, false;   -- (gear: by your job and level, not by how bright its letters happened to be)
        else r.name.off = r.off or (r.bright ~= nil and r.bright < FAINT); end
        r.learn = nil;
        local oks, how = pcall(Use.scroll, r.name.text, name);
        if oks and how then r.learn = LEARN[how == 'as' and 'no' or how]; r.off, r.name.off, r.name.dim = false, false, false; end   -- (a scroll: its line says whether its spell is yours, or could be)
        if oksh and shells[i] then                                   -- (a linkpearl you have on: blue, as the game has it)
            local t = OMNI_THEME and OMNI_THEME.id or 'omni';
            r.learn = r.cursor and (t == 'pearl' and { 0.72, 0.88, 1.0 } or { 0.05, 0.10, 0.72 }) or t == 'pearl' and { 0.04, 0.28, 0.80 } or { 0.36, 0.72, 1.0 };
        end
    end
end
local function paint(name, w, info, count)
    mark(name, info);
    local DL, U4, k, th = E.DL, E.U4, info.k, E.theme();
    local dl, A = E.imgui.GetWindowDrawList(), th.col;
    local function f(v) return math.floor(v + 0.5); end
    local x0, y0, x1, y1 = f(w.x - 2), f(w.y - 2), f(w.x + w.w + 2), f(w.y + w.h + 2);
    local holes = {};
    local total, page, first = nil, nil, nil;
    if w.focused then total, page, first = V.scroll(count); end
    local strip = w.x + w.w - 18 * k;
    -- (spells, abilities and weapon skills: the very pictures they have on the action bars, instead of the game's)
    local bars = E.hud and E.hud() or nil;
    local ours = {};
    if bars and bars.named and name ~= 'inventor' and name ~= 'itmstora' and name ~= 'mnstorag' then
        for _, r in ipairs(info.rows) do
            r.pic = nil;
            if r.icon and r.name and not r.name.text:find('^%d+$') then
                local ok, t = pcall(bars.named, r.name.text, 48);
                if ok and t then r.pic = t; ours[r.icon] = true; end
            end
        end
    end
    for _, h in ipairs(info.holes) do
        if not ours[h] and not (total and h[1] >= strip) then holes[#holes + 1] = { f(h[1]), f(h[2]), f(h[3]), f(h[4]) }; end   -- (its scroll bar: YunaUI's instead)
    end
    local glass = U4(0.034, 0.078, 0.149, 1);
    for q = 1, 3 do DL.R(dl, x0 - q, y0 - q, x1 + q, y1 + q, U4(0, 0, 0, 0.30 - 0.08 * q), 0, E.rall, 1); end
    local function hue(y) local t = math.max(0, math.min(1, (y - y0) / math.max(1, y1 - y0))); return U4(0.045 - 0.017 * t, 0.160 - 0.090 * t, 0.262 - 0.120 * t, 1); end   -- (the paint's blue, lit from above)
    OMNI_ROUND.begin(x0, y0, x1, y1);
    V.around(x0, y0, x1, y1, holes, function(a, b, c, d) local p, q = hue(b), hue(d); DL.RFM(dl, a, b, c, d, p, p, q, q); end);
    OMNI_ROUND.done();
    DL.R(dl, x0, y0, x1, y1, U4(0, 0, 0, 1), 0, 0, 1);
    do                                                               -- (OmniUI's corners)
        local L, w, o = f(math.max(8, 13 * k)), math.max(2, f(2.4 * k)), U4(1, 0.50, 0.03, 1);
        OMNI_ROUND.corners(DL, dl, x0, y0, x1, y1, L, w, o);
    end
    for _, r in ipairs(info.rows) do
        if r.cursor then
            D.picked(DL, U4, dl, r.from or r.x0, r.y0 + 1, r.x1, r.y1 - 1);
        end
    end
    local small = math.max(10, 11.5 * k);
    for _, r in ipairs(info.rows) do
        r.side = 0;
        if r.pic then
            local z = math.min(r.y1 - r.y0 - 1, 26 * k);
            local cx, cy = (r.icon[1] + r.icon[3]) / 2, (r.y0 + r.y1) / 2;
            local v = (r.off or r.name.off or r.name.dim) and 0.42 or 1;
            DL.I(dl, r.pic.ptr, f(cx - z / 2), f(cy - z / 2), f(cx + z / 2), f(cy + z / 2), 0, 0, 1, 1, U4(1, 1, 1, v));
        elseif (r.off or r.name.off or r.name.dim) and r.icon then DL.RF(dl, r.icon[1], r.icon[2], r.icon[3], r.icon[4], U4(0.030, 0.075, 0.140, 0.62), 0); end   -- (its picture darker)
        if r.wait and r.alone then
            local s = Use.clock(r.wait);
            local old = E.sized(small);
            local sw = tonumber((E.imgui.CalcTextSize(s))) or 0;
            E.unsized(old);
            r.side = sw + 8 * k;
            D.put(dl, r.x1 - sw - 4 * k, (r.y0 + r.y1) / 2, s, small, r.cursor and D.WHITE or D.CYAN, 1, sw + 4 * k);
            r.name.side = r.side + (w.x + w.w - 9 * k - r.x1);
        else r.name.side = 0; end
    end
    local px = math.max(11, 13.5 * k);
    if info.joined then                                              -- (names put on one line: all as small as the longest needs)
        local old, most = E.sized(px), 1;
        for _, l in ipairs(info.lines) do if not l.game then most = math.min(most, math.max(12, w.x + w.w - 9 * k - l.x - 4 * k) / math.max(1, tonumber((E.imgui.CalcTextSize(l.text))) or 1)); end end
        E.unsized(old);
        px = math.max(9, px * most);
    end
    for i, l in ipairs(info.lines) do if not l.game then
        local room, picked, tint = w.x + w.w - 9 * k - l.x - (l.side or 0), false, nil;
        if l.stop then room = math.min(room, l.stop - l.x - 4 * k); end
        for j, q in ipairs(info.lines) do if j ~= i and q.x > l.x and math.abs(q.y - l.y) < l.h * 0.5 then room = math.min(room, q.x - l.x - 5 * k); end end
        for _, r in ipairs(info.rows) do if r.cursor and in_row({ y = r.y0, h = r.y1 - r.y0 }, l.y + l.h / 2) then picked = true; end if r.learn and in_row({ y = r.y0, h = r.y1 - r.y0 }, l.y + l.h / 2) then tint = r.learn; end end
        D.put(dl, l.x + 2 * k, l.mid or l.y + l.h / 2, l.text, px, tint or (l.color and not l.off) and D.color(l.color) or ((picked and not l.dim and not l.off) and D.WHITE or D.PALE), (l.dim or l.off) and not tint and 0.42 or 1, math.max(12, room));
    end end
    if total and total > page and #info.rows > 0 then                -- (how far down the list)
        local t, b = info.rows[1].y0, info.rows[1].y0 + page * (info.rows[1].y1 - info.rows[1].y0);
        b = math.min(b, y1 - 4 * k);
        local bx, span = x1 - 6 * k, b - t;
        local size = math.max(8 * k, span * page / total);
        local at = t + (span - size) * math.min(1, first / (total - page));
        DL.RF(dl, bx, t, bx + 2 * k, b, U4(1, 1, 1, 0.10), k);
        DL.RF(dl, bx, at, bx + 2 * k, at + size, U4(A[1], A[2], A[3], 0.95), k);
    end
end
-- -> was it drawn
function V.draw(name, w, info)
    if begin(name, w.x - 6, w.y - 6, w.w + 12, w.h + 12) then
        local ok, err = pcall(paint, name, w, info, tonumber(w.count) or 0);
        E.imgui.End(); E.imgui.PopStyleVar(2);
        if not ok then error(err, 0); end
        return true;
    end
    E.imgui.End(); E.imgui.PopStyleVar(2);
    return false;
end
return V;
