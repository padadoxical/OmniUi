-- omniround.lua: round corners on everything OmniUI draws (General > Look > Corners). Under the themes: each file's own drawing table
-- goes through here, so nothing else has to know. A box gets its corners by its size; what is drawn right on a box that was just
-- rounded (its fill, its outline, a stripe down its side) gets the corners it shares with it, and no others
local R = { on = true };
local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt;
local TL, TR, BL, BR, ALL = 16, 32, 64, 128, 240;                    -- (ImDrawFlags_RoundCorners...)
local band = require('bit').band;
local stack, n = {}, 0;                                              -- (one shape made of several pieces: only its own four corners)
local last, at = {}, 0;                                              -- (the boxes rounded last)
for i = 1, 4 do last[i] = { 0, 0, -1, -1, 0 }; end
R.SQUARE = 0.01;                                                     -- (given as a shape's rounding: left as it is)
function R.size(w, h)
    local m = min(w, h);
    if m < 7 then return 0; elseif m < 14 then return floor(m * 0.34); elseif m < 30 then return 5; elseif m < 64 then return 7; end
    return 10;
end
function R.begin(x0, y0, x1, y1, r) n = n + 1; local s = stack[n] or {}; stack[n] = s; s[1], s[2], s[3], s[4], s[5] = x0, y0, x1, y1, r or R.size(x1 - x0, y1 - y0); end
function R.done() if n > 0 then local s = stack[n]; n = n - 1; at = at % 4 + 1; local q = last[at]; for i = 1, 5 do q[i] = s[i]; end end end
function R.frame(sw, sh) n = 0; R.sw, R.sh = sw or R.sw, sh or R.sh; end
local function shared(s, a, b, c, e, t)                              -- (the corners of s this one has too)
    local l, r, u, d = abs(a - s[1]) <= t, abs(c - s[3]) <= t, abs(b - s[2]) <= t, abs(e - s[4]) <= t;
    return (l and u and TL or 0) + (r and u and TR or 0) + (l and d and BL or 0) + (r and d and BR or 0);
end
local function pick(a, b, c, e, fade)                                -- -> how round, which corners
    local w, h = c - a, e - b;
    if w < 1 or h < 1 then return 0, 0; end
    if n > 0 then
        local s = stack[n];
        local f = shared(s, a, b, c, e, 1.1);
        return f > 0 and s[5] or 0, f;
    end
    for i = 0, 3 do
        local s = last[(at - i - 1) % 4 + 1];
        if s[5] > 0 and a >= s[1] - 1.6 and b >= s[2] - 1.6 and c <= s[3] + 1.6 and e <= s[4] + 1.6 then
            local f = shared(s, a, b, c, e, 1.6);
            if f > 0 then return s[5], f; end
        end
    end
    if fade then return 0, 0; end
    local sw, sh = R.sw or 1920, R.sh or 1080;
    if w > sw * 0.72 or h > sh * 0.92 or a <= 0 or b <= 0 or c >= sw or e >= sh then return 0, 0; end   -- (a shade over the screen, or up against its edge)
    local r = R.size(w, h);
    if r > 0 then at = at % 4 + 1; local q = last[at]; q[1], q[2], q[3], q[4], q[5] = a, b, c, e, r; end
    return r, ALL;
end
local function slim(r, f, a, b, c, e)                                -- (a stripe on a rounded edge: it starts where the curve lets it)
    local w, h = c - a, e - b;
    if min(w, h) >= r then return a, b, c, e; end
    local t = min(w, h);
    local cut = r - sqrt(max(0, r * r - (r - t) * (r - t)));
    cut = floor(cut + r * 0.22 + 0.5);
    if w <= h then
        if band(f, TL + TR) ~= 0 then b = b + cut; end
        if band(f, BL + BR) ~= 0 then e = e - cut; end
    else
        if band(f, TL + BL) ~= 0 then a = a + cut; end
        if band(f, TR + BR) ~= 0 then c = c - cut; end
    end
    return a, b, max(a + 1, c), max(b + 1, e);
end
-- how far each line of a corner's curve is from the edge, lines with the same put together: { { from, to, in }, ... }
local CURVE = {};
local function curve(r)
    r = floor(r + 0.5);
    local t = CURVE[r];
    if t then return t; end
    t = {};
    for y = 0, r - 1 do
        local d = r - y - 0.5;
        local x = floor(r - sqrt(max(0, r * r - d * d)) + 0.5);
        if x < 1 then break; end
        local q = t[#t];
        if q and q[3] == x then q[2] = y + 1; else t[#t + 1] = { y, y + 1, x }; end
    end
    t.h = #t > 0 and t[#t][2] or 0;
    CURVE[r] = t;
    return t;
end
local A = 16777216;
local P1, P2, P3, P4 = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 };
function R.wrap(DL)
    local R_, RF, RFM, I = DL.R, DL.RF, DL.RFM, DL.I;
    function DL.R(d, a, b, c, e, col, round, flags, th)
        if R.on and (round == nil or round == 0) then
            local r, f = pick(a, b, c, e);
            if r > 0 and f == ALL then return R_(d, a, b, c, e, col, r, ALL, th); end
        end
        return R_(d, a, b, c, e, col, round == R.SQUARE and 0 or round, flags, th);
    end
    function DL.RF(d, a, b, c, e, col, round, ...)
        if R.on and (round == nil or round == 0) then
            local r, f = pick(a, b, c, e);
            if r > 0 then
                a, b, c, e = slim(r, f, a, b, c, e);
                return RF(d, a, b, c, e, col, min(r, c - a, e - b), f);
            end
        end
        return RF(d, a, b, c, e, col, round == R.SQUARE and 0 or round, ...);
    end
    function DL.RFM(d, a, b, c, e, c1, c2, c3, c4, square)           -- (ImGui has no round one in several colours: the lines of the curve, then the rest)
        if R.on and square == nil and type(c1) == 'number' then
            local fade = c1 < A or c2 < A or c3 < A or c4 < A;        -- (it fades out on a side: no edge to round, but on a rounded box)
            local r, f = pick(a, b, c, e, fade);
            if r > 0 then
                local w, h = c - a, e - b;
                if min(w, h) < r then a, b, c, e = slim(r, f, a, b, c, e); w, h = c - a, e - b; r = min(r, w, h); end
                if f ~= TL and f ~= TR and f ~= BL and f ~= BR and f ~= TL + BL and f ~= TR + BR then r = min(r, w / 2); end
                if band(f, TL + TR) ~= 0 and band(f, BL + BR) ~= 0 then r = min(r, h / 2); end
                local q = curve(r);
                local top, low = b, e;
                if band(f, TL + TR) ~= 0 then
                    local l, g = band(f, TL) ~= 0 and 1 or 0, band(f, TR) ~= 0 and 1 or 0;
                    for i = 1, #q do local s = q[i]; RFM(d, a + s[3] * l, b + s[1], c - s[3] * g, b + s[2], c1, c2, c2, c1); end
                    top = b + q.h;
                end
                if band(f, BL + BR) ~= 0 then
                    local l, g = band(f, BL) ~= 0 and 1 or 0, band(f, BR) ~= 0 and 1 or 0;
                    for i = 1, #q do local s = q[i]; RFM(d, a + s[3] * l, e - s[2], c - s[3] * g, e - s[1], c4, c3, c3, c4); end
                    low = e - q.h;
                end
                if low > top then return RFM(d, a, top, c, low, c1, c2, c3, c4); end
                return;
            end
        end
        return RFM(d, a, b, c, e, c1, c2, c3, c4);
    end
    function DL.I(d, t, a, b, c, e, u0, v0, u1, v1, col, ...)
        if R.on and n > 0 and type(a) == 'number' and u1 then         -- (a picture that fills a rounded shape)
            local r, f = pick(a, b, c, e);
            if r > 0 then
                P1[1], P1[2], P2[1], P2[2], P3[1], P3[2], P4[1], P4[2] = a, b, c, e, u0, v0, u1, v1;
                return d:AddImageRounded(t, P1, P2, P3, P4, col or 4294967295, r, f);
            end
        end
        return I(d, t, a, b, c, e, u0, v0, u1, v1, col, ...);
    end
end
-- the four coloured corners of a window: L long, w thick
function R.corners(DL, d, x0, y0, x1, y1, L, w, o, r)
    if R.on and R.paths == nil then local ok, f = pcall(function() return d.PathLineTo and d.PathArcToFast and d.PathStroke; end); R.paths = ok and f ~= nil and f ~= false; end
    if not (R.on and R.paths) then                                   -- (square, or a game client that can not draw a curve)
        DL.RF(d, x0, y0, x0 + L, y0 + w, o, 0); DL.RF(d, x0, y0, x0 + w, y0 + L, o, 0); DL.RF(d, x1 - L, y0, x1, y0 + w, o, 0); DL.RF(d, x1 - w, y0, x1, y0 + L, o, 0);
        DL.RF(d, x0, y1 - w, x0 + L, y1, o, 0); DL.RF(d, x0, y1 - L, x0 + w, y1, o, 0); DL.RF(d, x1 - L, y1 - w, x1, y1, o, 0); DL.RF(d, x1 - w, y1 - L, x1, y1, o, 0);
        return;
    end
    r = r or R.size(x1 - x0, y1 - y0);
    L = max(L, r + 2);
    local h = w / 2;
    x0, y0, x1, y1, r = x0 + h, y0 + h, x1 - h, y1 - h, max(1, r - h);
    local function p(x, y) P1[1], P1[2] = x, y; d:PathLineTo(P1); end
    local function arc(x, y, i, j) P1[1], P1[2] = x, y; d:PathArcToFast(P1, r, i, j); end
    p(x0, y0 + L); arc(x0 + r, y0 + r, 6, 9); p(x0 + L, y0); d:PathStroke(o, 0, w);
    p(x1 - L, y0); arc(x1 - r, y0 + r, 9, 12); p(x1, y0 + L); d:PathStroke(o, 0, w);
    p(x1, y1 - L); arc(x1 - r, y1 - r, 0, 3); p(x1 - L, y1); d:PathStroke(o, 0, w);
    p(x0 + L, y1); arc(x0 + r, y1 - r, 3, 6); p(x0, y1 - L); d:PathStroke(o, 0, w);
end
OMNI_ROUND = R;
return R;
