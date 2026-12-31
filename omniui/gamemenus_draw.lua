-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_draw.lua : one menu, drawn: how big it is (measure), where it goes (place), its look (paint), and what the mouse
-- does on it (mouse). It knows nothing of which menus are up: gamemenus.lua says.
--
-- Everything is drawn between E.plain and E.done, YunaUI's own window: a text sized or measured outside one opens ImGui's
-- empty "Debug" window.
local D = { widths = {} };                                           -- (widths: menu -> { its rows' words, how wide they need it }, in the interface's units)
local E = nil;                                                       -- (yunaui.lua's own: cfg, plain, done, sized, DL, U4...)
local PALE, WHITE, SOFT = { 0.93, 0.92, 0.97 }, { 1, 1, 1 }, { 0.72, 0.70, 0.80 };

function D.init(env) E = env; end

---------------------------------------------------------------------------------------------------- pieces
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)); end
local function tone(c, a) return E.U4(c[1], c[2], c[3], a); end
local function line_color(s)                                         -- (a colour the game means something by is kept; its white is YunaUI's)
    local r, g, b = tostring(s or ''):match('^#(%x%x)(%x%x)(%x%x)');
    if not r then return PALE; end
    local c = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 };
    local mx, mn = math.max(c[1], c[2], c[3]), math.min(c[1], c[2], c[3]);
    return (mx < 0.35 or mx - mn < 0.18) and PALE or c;
end
local function width(s) return tonumber((E.imgui.CalcTextSize(s))) or 0; end
-- Text, its middle at cy, no wider than maxw (smaller first, 65% at least, then cut)
local function put(dl, x, cy, s, px, col, a, maxw)
    local tk = E.sized(px);
    local w = width(s);
    if w > maxw and w > 0 then
        E.unsized(tk);
        tk = E.sized(px * math.max(0.65, maxw / w));
        if width(s) > maxw + 1 and not s:find('[\128-\255]') then
            while #s > 3 and width(s .. '...') > maxw do s = s:sub(1, -2); end
            s = s .. '...';
        end
    end
    local h = E.imgui.GetTextLineHeight();
    x, cy = math.floor(x + 0.5), math.floor(cy - h / 2 + 0.5);
    E.DL.T(dl, x + 1, cy + 1, E.U4(0, 0, 0, 0.75 * a), s);
    E.DL.T(dl, x, cy, tone(col, a), s);
    E.unsized(tk);
end
D.CYAN = { 0.36, 0.90, 1.00 };                                       -- (how long until it can be used again)
D.put, D.color, D.PALE, D.WHITE = put, line_color, PALE, WHITE;         -- (gamemenus_over.lua's too)
local function chevron(dl, x, y, s, up, c)
    local d = up and -1 or 1;
    E.DL.L(dl, x - s, y - d * s * 0.5, x, y + d * s * 0.5, c, 1.6);
    E.DL.L(dl, x, y + d * s * 0.5, x + s, y - d * s * 0.5, c, 1.6);
end

---------------------------------------------------------------------------------------------------- how big, and where
-- S: the size picked; k: pixels to one of the interface's units at that size; top, foot: the room over and under the rows
local function measure(m)
    local w, info = m.w, m.info;
    m.S = clamp(tonumber(E.cfg().gm_scale) or 1, 0.6, 2);
    m.k = math.max(0.5, tonumber(w.scale) or 1) * m.S;
    m.top = m.title and 34 * m.k or 6 * m.k;
    if info.people then m.top = 54 * m.k; end                        -- (the shell's name, then what each column is)
    for _, l in ipairs(info.lines) do m.top = math.max(m.top, -l.y * m.S + 6 * m.k); end   -- (a question the game writes over its window: inside ours)
    m.told = nil;                                                    -- (what came with the question: a training regime's monsters and its pay)
    if info.asks and E.hud and E.hud() and E.hud().hud and E.hud().hud.regime then
        local ok, t = pcall(E.hud().hud.regime, info.said);
        if ok and t then
            local most = math.max(24, math.floor((math.max(w.w * m.S, 300 * m.k) - 30 * m.k) / (7.3 * m.k)));
            m.told = {};
            for q, s in ipairs(t) do
                local line = '';
                local head = q == 1 and s:sub(-1) == ':';            -- (what it asks of you; under it each one to defeat, with a mark)
                local item = s:find('^%d') ~= nil;
                for word in s:gmatch('%S+') do
                    local n = line == '' and word or line .. ' ' .. word;
                    if line ~= '' and #n > most then m.told[#m.told + 1] = { line, head, item }; item = item and 0; line = word; else line = n; end
                end
                m.told[#m.told + 1] = { line, head, item };
            end
            m.told_h = #m.told * 18 * m.k + 16 * m.k;
            m.top = m.top + m.told_h;
        end
    end
    m.more = m.total and m.total > #info.rows;
    m.foot = m.more and 18 * m.k or 6 * m.k;
    m.bw, m.bh = w.w * m.S, w.h * m.S + m.top + m.foot;
    if not info.list then return; end
    local known = D.widths[m.name];                                  -- (a list is wide enough for its longest row. The same words, the same width from the
    if not info.need and known and known[1] == info.key then info.need = known[2]; end   --  first frame: never a jump. New words: a guess, and D.menu measures them)
    local guess = 0;
    if not info.need then for _, r in ipairs(info.rows) do guess = math.max(guess, #r.text); end guess = guess * 7.6 + 34; end
    if info.asks and known and known[3] == info.said then info.need = info.need and math.max(info.need, known[2]) or nil; end   -- (a long list scrolled: as wide as its widest so far, no jumping)
    local want, room = (info.need or guess) * m.k, (E.screen()) * 0.62;
    m.fit = want > room and math.max(0.6, (room - 34 * m.k) / math.max(1, want - 34 * m.k)) or 1;   -- (longer than there is room for: every row smaller alike)
    m.bw = math.max(m.bw, math.min(want, room));
end
local function learn_width(m)                                        -- (inside the window)
    local tk, most = E.sized(math.max(11, 13.5 * m.k)), 0;
    for _, r in ipairs(m.info.rows) do most = math.max(most, width(r.text)); end
    if m.info.asks then for _, l in ipairs(m.info.lines) do most = math.max(most, width(l.text) + l.x * m.S - 6 * m.k); end end
    E.unsized(tk);
    m.info.need = most / m.k + 34;
    local was = D.widths[m.name];
    if m.info.asks and was and was[3] == m.info.said then m.info.need = math.max(m.info.need, was[2]); end
    D.widths[m.name] = { m.info.key, m.info.need, m.info.said };
end
-- The game's own place - its right edge kept for the main menu, its bottom for those over the chat - and how far this group was
-- moved from it (cfg.gm_<group>_dx, _dy: shares of the screen)
local function place(m)
    local cfg, w, g = E.cfg(), m.w, m.group;
    m.W, m.H = E.screen();
    m.gx = (g == 'm') and (w.x + w.w - m.bw) or w.x;
    m.gy = (g == 'm' or g == 't') and w.y or (w.y + w.h - m.bh);     -- (its top where the game's is: never over the Network window)
    m.kx = m.main and ('gm' .. g .. '_x') or ('_gm_' .. m.name .. '_x');
    m.ky = m.kx:sub(1, -2) .. 'y';
    local dx, dy = (tonumber(cfg['gm_' .. g .. '_dx']) or 0) * m.W, (tonumber(cfg['gm_' .. g .. '_dy']) or 0) * m.H;
    cfg[m.kx], cfg[m.ky] = math.floor(clamp(m.gx + dx, 0, m.W - m.bw)), math.floor(clamp(m.gy + dy, 0, m.H - m.bh));
end
local function close(m, dragged)
    local cfg = E.cfg();
    E.done(m.kx, m.ky);
    if dragged and (math.abs(cfg[m.kx] - m.px) >= 1 or math.abs(cfg[m.ky] - m.py) >= 1) then
        cfg['gm_' .. m.group .. '_dx'] = (cfg[m.kx] - m.gx) / m.W;
        cfg['gm_' .. m.group .. '_dy'] = (cfg[m.ky] - m.gy) / m.H;
    end
    if not m.main then cfg[m.kx], cfg[m.ky] = nil, nil; end
end

---------------------------------------------------------------------------------------------------- its look
-- YunaUI's dark glass: Vex round with the line on its left, Hex link square with its fine gold edge
local function ground(DL, U4, dl, x0, y0, x1, y1, alpha, k)          -- (OmniUI's: the blue of the paint, lit from above, and its orange corners)
    x0, y0, x1, y1 = math.floor(x0), math.floor(y0), math.floor(x1), math.floor(y1);
    for q = 1, 3 do DL.RF(dl, x0 - q, y0 - q + 1, x1 + q, y1 + q + 1, U4(0, 0, 0, 0.12), 0); end
    local a, b, c = U4(0.047, 0.180, 0.290, alpha), U4(0.040, 0.100, 0.188, alpha), U4(0.028, 0.068, 0.138, alpha);
    local ym = math.floor(y0 + (y1 - y0) * 0.35);
    DL.RFM(dl, x0, y0, x1, ym, a, a, b, b); DL.RFM(dl, x0, ym, x1, y1, b, b, c, c);
    DL.R(dl, x0, y0, x1, y1, U4(0, 0, 0, 1), 0, 0, 1);
    DL.R(dl, x0 + 1, y0 + 1, x1 - 1, y1 - 1, U4(0.188, 0.45, 0.60, 0.35), 0, 0, 1);
    local L, w, o = math.floor(math.max(8, 13 * k)), math.max(2, math.floor(2.4 * k)), U4(1, 0.50, 0.03, 1);
    DL.RF(dl, x0, y0, x0 + L, y0 + w, o, 0); DL.RF(dl, x0, y0, x0 + w, y0 + L, o, 0); DL.RF(dl, x1 - L, y0, x1, y0 + w, o, 0); DL.RF(dl, x1 - w, y0, x1, y0 + L, o, 0);
    DL.RF(dl, x0, y1 - w, x0 + L, y1, o, 0); DL.RF(dl, x0, y1 - L, x0 + w, y1, o, 0); DL.RF(dl, x1 - L, y1 - w, x1, y1, o, 0); DL.RF(dl, x1 - w, y1 - L, x1, y1, o, 0);
end
local function picked(DL, U4, dl, x0, y0, x1, y1)                    -- (the row the cursor is on: solid orange)
    x0, y0, x1, y1 = math.floor(x0), math.floor(y0), math.floor(x1), math.floor(y1);
    local a, b = U4(0.93, 0.50, 0.10, 1), U4(0.75, 0.31, 0.0, 1);
    DL.RFM(dl, x0, y0, x1, y1, a, a, b, b);
    DL.R(dl, x0, y0, x1, y1, U4(0, 0, 0, 0.9), 0, 0, 1);
end
D.ground, D.picked = ground, picked;
local function panel(m)
    local DL, U4, dl, k = E.DL, E.U4, m.dl, m.k;
    local x0, y0, x1, y1 = m.x, m.y, m.x + m.bw, m.y + m.bh;
    local alpha = math.max((m.group == 'q') and 0.97 or 0.3, math.min(1, tonumber(E.cfg().gm_alpha) or 0.92));
    ground(DL, U4, dl, x0, y0, x1, y1, alpha, k);
    if m.title then
        local O = E.hud and E.hud() or nil;
        if O and O.words then                                        -- (its name as OmniUI writes them: half white, half orange)
            local s, px = m.title:gsub('##.*', ''), 23 * k;
            local n = math.floor(#s / 2);
            if s:find('[\128-\255]') then put(dl, x0 + 13 * k, y0 + 17 * k, s, 13 * k, m.accent, 1, m.bw - 26 * k);
            else local w = O.words(dl, 'omnihead', px, s:sub(1, n), x0 + 13 * k, y0 + 7 * k, { 1, 1, 1 }, 1, 0, m.bw - 26 * k); O.words(dl, 'omnihead', px, s:sub(n + 1), x0 + 13 * k + w, y0 + 7 * k, m.accent, 1, 0, math.max(12, m.bw - 26 * k - w)); end
        else put(dl, x0 + 12 * k, y0 + 11 * k, m.title, 10 * k, m.accent, 1, m.bw - 24 * k); end
    end
end
local function row_box(m, r)
    local S, k = m.S, m.k;
    local y0 = m.y + m.top + r.y * S;
    if m.info.list then return m.x + 8 * k, y0, m.x + m.bw - 8 * k, y0 + r.h * S; end
    local x0 = m.x + r.x * S;
    return math.max(x0, m.x + 8 * k), y0, math.min(x0 + r.w * S, m.x + m.bw - 5 * k), y0 + r.h * S;
end
local JOB = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' };
local function columns(m, x0, x1)                                    -- (a linkshell's: name, location, job -> where each begins)
    local w = x1 - x0;
    if m.info.jobs then return x0 + 9 * m.k, x0 + w * 0.34, x0 + w * 0.76, x1; end
    return x0 + 9 * m.k, x0 + w * 0.42, nil, x1;
end
local function heads(m)
    local k = m.k;
    local x0, x1, cy = m.x + 8 * k, m.x + m.bw - 8 * k, m.y + 43 * k;
    local a, b, c = columns(m, x0, x1);
    put(m.dl, a, cy, 'NAME', 10 * k, m.accent, 1, b - a); put(m.dl, b, cy, 'LOCATION', 10 * k, m.accent, 1, (c or x1) - b);
    if c then put(m.dl, c, cy, 'JOB', 10 * k, m.accent, 1, x1 - c); end
    E.DL.RF(m.dl, x0, m.y + 51 * k, x1, m.y + 52 * k, E.U4(0.75, 0.80, 0.88, 0.25), 0);
end
local function person(m, r, x0, y0, x1, y1)
    local k, cy = m.k, (y0 + y1) / 2;
    local px, a, b, c = math.max(11, math.min(13.5 * k, (y1 - y0) * 0.80)), columns(m, x0, x1);
    local dim = r.off and 0.38 or 1;
    put(m.dl, a, cy, r.name, px, r.cursor and WHITE or line_color(r.color), dim, b - a - 6 * k);
    put(m.dl, b, cy, r.place, px, r.cursor and WHITE or SOFT, dim, (c or x1) - b - 6 * k);
    if c and r.jobs then
        local j = r.jobs;
        local s = (JOB[j[1]] or '') .. (j[2] > 0 and tostring(j[2]) or '') .. (JOB[j[3]] and '/' .. JOB[j[3]] or '');
        put(m.dl, c, cy, s, px * 0.88, r.cursor and WHITE or SOFT, dim, x1 - c - 4 * k);
    end
end
local function slider(m)                                             -- (how far down the list you are)
    local s, rows = m.scroll, m.info.rows;
    if not s or s[1] <= s[2] or #rows == 0 then return; end
    local k, t = m.k, m.y + m.top + rows[1].y * m.S;
    local b = math.min(m.y + m.bh - m.foot, t + s[2] * rows[1].h * m.S);
    local x, span = m.x + m.bw - 5.5 * k, b - t;
    local size = math.max(12 * k, span * s[2] / s[1]);
    local at = t + (span - size) * math.min(1, s[3] / (s[1] - s[2]));
    E.DL.RF(m.dl, x, t, x + 3 * k, b, E.U4(1, 1, 1, 0.12), 0);
    E.DL.RF(m.dl, x, at, x + 3 * k, at + size, tone(m.accent, 1), 0);
end
local function row(m, r)
    local DL, dl, k, round = E.DL, m.dl, m.k, m.hex and 0 or 5 * m.k;
    local x0, y0, x1, y1 = row_box(m, r);
    local hover = false;
    if m.live then
        E.imgui.SetCursorScreenPos({ x0, y0 });
        local hit = E.imgui.InvisibleButton('##yui_gm_' .. m.name .. r.id, { math.max(4, x1 - x0), math.max(4, y1 - y0) });
        if hit and not r.off then m.picked = r.id; end
        hover = E.imgui.IsItemHovered() and not r.off;
    end
    if r.cursor then
        picked(DL, E.U4, dl, x0, y0 + 1, x1, y1 - 1);
    elseif hover then DL.RF(dl, x0, y0 + 1, x1, y1 - 1, E.U4(0.12, 0.27, 0.43, 0.9), 0); end
    if m.info.people then person(m, r, x0, y0, x1, y1);
    elseif r.text ~= '' then
        put(dl, x0 + 9 * k, (y0 + y1) / 2, r.text, math.max(9, math.max(11, math.min(13.5 * k, (y1 - y0) * 0.80)) * (m.fit or 1)), r.cursor and WHITE or line_color(r.color), r.off and 0.38 or 1, x1 - x0 - 14 * k);
    end
end
local function dot(m, d)
    local x, y, q = m.x + d.x * m.S, m.y + m.top + d.y * m.S, 2 * m.k;
    E.DL.RF(m.dl, x - q, y - q, x + q, y + q, tone(m.accent, 0.9), m.hex and 0 or q);
end
local function line(m, l)                                            -- (a question, a page number)
    local x = math.max(12 * m.k, l.x * m.S);
    put(m.dl, m.x + x, m.y + m.top + (l.y + l.h / 2) * m.S, l.text, math.max(11, 13.5 * m.k), line_color(l.color), 1, m.bw - x - 8 * m.k);
end
local function text_line(m, i, l)                                    -- (a window of text's: where it is, no wider than the room before the next on its row)
    local room, mid, lit, dim = m.w.w - l.x - 8 * m.k / m.S, l.y + l.h / 2, false, false;
    for j, q in ipairs(m.info.lines) do if j ~= i and q.x > l.x and math.abs(q.y - l.y) < l.h * 0.5 then room = math.min(room, q.x - l.x - 5); end end
    for _, r in ipairs(m.info.rows) do if mid >= r.y and mid < r.y + r.h then lit, dim = lit or r.cursor, dim or r.off; end end
    put(m.dl, m.x + l.x * m.S, m.y + m.top + mid * m.S, l.text, math.max(11, 13 * m.k), lit and WHITE or line_color(l.color), dim and 0.45 or 1, math.max(12, room * m.S));
end
local function more(m)                                               -- (an NPC's long list: how many there are, and that it scrolls)
    local k, cy, c = m.k, m.y + m.bh - 11 * m.k, tone(m.accent, 0.9);
    local s = m.scroll;
    put(m.dl, m.x + 17 * k, cy, m.info.people and s and ('%d-%d of %d'):format(s[3] + 1, math.min(s[1], s[3] + s[2]), s[1]) or string.format(E.t('%d choices'), m.total), 10 * k, SOFT, 1, m.bw - 60 * k);
    for i, what in ipairs({ 'up', 'down' }) do                       -- (a page at a time)
        local w, h = 24 * k, 15 * k;
        local x0, y0, lit = m.x + m.bw - 8 * k - (3 - i) * (w + 3 * k), cy - h / 2, false;
        if m.live then
            E.imgui.SetCursorScreenPos({ x0, y0 });
            if E.imgui.InvisibleButton('##yui_gm_' .. m.name .. what, { w, h }) then m.page = what; end
            lit = E.imgui.IsItemHovered();
        end
        E.DL.RF(m.dl, x0, y0, x0 + w, y0 + h, lit and tone(m.accent, 1) or E.U4(0.12, 0.27, 0.43, 0.9), 0);
        chevron(m.dl, x0 + w / 2, cy, 4 * k, i == 1, lit and E.U4(0.035, 0.080, 0.153, 1) or c);
    end
end
local function paint(m)
    local theme = E.theme();
    m.accent, m.hex = theme.col, theme.hex;
    m.dl = E.imgui.GetForegroundDrawList() or E.imgui.GetWindowDrawList();   -- (over the rest of the UI; and still there when VanaCore hides windows in a cutscene)
    panel(m);
    if m.info.people then heads(m); slider(m); end
    for _, r in ipairs(m.info.rows) do row(m, r); end
    for _, d in ipairs(m.info.dots) do dot(m, d); end
    for i, l in ipairs(m.info.lines) do if m.group == 't' then text_line(m, i, l); else line(m, l); end end
    if m.told then
        for i, q in ipairs(m.told) do
            local y, in_ = m.y + (8 + (i - 0.5) * 18) * m.k, q[3] and 14 * m.k or 0;
            if q[3] == true then E.DL.RF(m.dl, m.x + 16 * m.k, y - 2.5 * m.k, m.x + 21 * m.k, y + 2.5 * m.k, E.U4(1, 0.50, 0.03, 1), 0); end
            put(m.dl, m.x + 14 * m.k + in_, y, q[1], math.max(11, 13 * m.k), q[2] and m.accent or PALE, 1, m.bw - 28 * m.k - in_);
        end
        E.DL.RF(m.dl, m.x + 12 * m.k, m.y + m.told_h - 3 * m.k, m.x + m.bw - 12 * m.k, m.y + m.told_h - 2 * m.k, E.U4(0.75, 0.80, 0.88, 0.25), 0);
    end
    if m.more then more(m); end
end

---------------------------------------------------------------------------------------------------- the mouse
-- A click picks, the wheel moves the cursor, the right button backs out -> row, what (nil: nothing asked)
local function mouse(m)
    if not m.live then return nil; end
    if m.picked then return m.picked, 'select'; end
    if m.page then return nil, m.page, math.max(1, #m.info.rows); end
    local imgui = E.imgui;
    local mx, my = imgui.GetMousePos();
    local over = imgui.IsWindowHovered() or (mx >= m.x and mx < m.x + m.bw and my >= m.y and my < m.y + m.bh and imgui.IsAnyItemHovered());
    if not over then return nil; end
    if imgui.IsMouseClicked(1) then return nil, 'cancel'; end
    local wheel = tonumber(imgui.GetIO().MouseWheel) or 0;
    if wheel ~= 0 then return nil, wheel > 0 and 'up' or 'down', m.info.people and 3 * math.max(1, math.floor(math.abs(wheel) + 0.5)) or 1; end
    return nil;
end

-- m: { name, w (the game's window), info (gamemenus_read's), group, title, main (its group's own piece, the one Edit Mode
-- moves), live (it takes the mouse), total (an NPC's choices in all) } -> drawn, what the mouse asked, of which row
function D.menu(m)
    if m.group == 't' then m.main = false; end                       -- (a window of text stays where the game has it)
    measure(m);
    place(m);
    if not E.plain('OmniUI Menu ' .. m.name .. '##yui_gm_' .. m.name, m.kx, m.ky) then
        E.imgui.End(); E.imgui.PopStyleVar(2);
        return false;
    end
    local cfg = E.cfg();
    m.px, m.py = cfg[m.kx], cfg[m.ky];
    m.w.box = { x = m.px, y = m.py, w = m.bw, h = m.bh };
    m.x, m.y = E.imgui.GetWindowPos();
    if m.info.list and not m.info.need then                               -- (words never seen before: measured now, drawn from the next frame at their right width)
        learn_width(m);
        E.imgui.Dummy({ 1, 1 });
        close(m, false);
        return false;
    end
    paint(m);
    E.imgui.SetCursorScreenPos({ m.x, m.y });
    E.imgui.Dummy({ m.bw, m.bh });
    local picked, what, times = mouse(m);
    close(m, m.main and E.dragging(m.kx));
    return true, what, picked, times;
end
return D;
