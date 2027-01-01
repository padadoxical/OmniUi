-- omnitheme.lua : OmniUI's three themes. Omni: Fathom blue and orange. Chad ('dark' in here): black frames, bright white letters, lime. Pearl:
-- light green, red, and black letters in the chat.
-- Every colour OmniUI draws goes through U4 / u32 (YUI_TINT turns it into the theme's) and every shape and word through the DL table
-- (T.wrap: letters over a light ground are written dark, without their black edge). With Omni on nothing here runs.
local T = { id = 'omni', LIST = { 'omni', 'dark', 'pearl' }, chat = false };
local bit = require('bit');
local ROUND = require('omniround');                                  -- (round corners: under the themes)
local floor, max, min = math.floor, math.max, math.min;
local imgui = nil;
T.NAME = { omni = 'Omni', dark = 'Chad', pearl = 'Pearl' };
T.WHO = { omni = 'Mandy', dark = 'his guitar', pearl = 'Precious' };
-- what a card of it is painted with (never changed by the theme that is on): the ground's top and foot, the outline, the highlight and its
-- deeper shade, words, softer words, the letters on a picked row, the chat's ground
T.LOOK = {
    omni = { a = { 0.047, 0.180, 0.290 }, b = { 0.028, 0.068, 0.138 }, line = { 0.14, 0.31, 0.44 }, hi = { 1, 0.56, 0.12 }, lo = { 0.76, 0.32, 0 }, t = { 1, 1, 1 }, t2 = { 0.77, 0.82, 0.88 }, on = { 1, 1, 1 }, chat = { 0.028, 0.068, 0.138, 0.88 }, ink = { 1, 1, 1 } },
    dark = { a = { 0.105, 0.115, 0.108 }, b = { 0.022, 0.025, 0.023 }, line = { 0.23, 0.25, 0.23 }, hi = { 0.72, 1, 0.24 }, lo = { 0.37, 0.61, 0.07 }, t = { 1, 1, 1 }, t2 = { 0.86, 0.90, 0.86 }, on = { 0.04, 0.06, 0.02 }, chat = { 0.02, 0.022, 0.02, 0.90 }, ink = { 1, 1, 1 } },
    pearl = { a = { 0.890, 0.965, 0.860 }, b = { 0.710, 0.865, 0.685 }, line = { 0.43, 0.65, 0.45 }, hi = { 0.827, 0.125, 0.184 }, lo = { 0.56, 0.06, 0.11 }, t = { 0.06, 0.125, 0.08 }, t2 = { 0.18, 0.29, 0.21 }, on = { 1, 1, 1 }, chat = { 0.86, 0.95, 0.83, 0.94 }, ink = { 0, 0, 0 } },
};
local KEEP = {};                                                     -- (colours that mean something - the jobs' - are never turned)
local function key(r, g, b) return floor(r * 255 + 0.5) * 65536 + floor(g * 255 + 0.5) * 256 + floor(b * 255 + 0.5); end
function T.keep(c) KEEP[key(c[1], c[2], c[3])] = true; end
local function cl(v) return v < 0 and 0 or v > 1 and 1 or v; end

------------------------------------------------------------------ colours
-- which of OmniUI's own it is: 1 a ground (its deep blues), 2 the highlight (its oranges), 3 white or grey, nil: something else, kept
local function kind(r, g, b)
    local mx, mn = max(r, g, b), min(r, g, b);
    if mx < 0.012 then return nil; end
    local s = (mx - mn) / mx;
    if b == mx and s > 0.30 and mx < 0.66 and g >= r - 0.02 then
        local h = 60 * (4 + (r - g) / (mx - mn));
        if h >= 188 and h <= 236 then return 1, mx; end
        return nil;
    end
    if r == mx and s > 0.52 and mx > 0.30 and g >= b then
        local h = 60 * (g - b) / (mx - mn);
        if h >= 15 and h <= 42 then return 2, mx, cl((h - 19) / 12); end
        return nil;
    end
    if s < 0.24 then return 3, mx; end
    return nil;
end
local MAP = {};
function MAP.dark(r, g, b)
    local k, v, u = kind(r, g, b);
    if not k or KEEP[key(r, g, b)] then return r, g, b; end
    if k == 1 then v = v * 0.40; return v * 0.93, v, v * 0.95; end
    if k == 2 then v = min(1, v * (0.76 + 0.32 * u)); return v * 0.71, v, v * 0.20; end
    v = v > 0.45 and min(1, v * 0.55 + 0.47) or v;                   -- (its greys are brighter: bright white letters)
    return v, v, v;
end
function MAP.pearl(r, g, b)
    local k, v, u = kind(r, g, b);
    if not k or KEEP[key(r, g, b)] then return r, g, b; end
    if k == 1 then
        if v > 0.50 then return 0.43, 0.65, 0.45; end                -- (an outline)
        if v > 0.33 then return 0.76, 0.91, 0.72; end                -- (under the mouse)
        local t = cl((v - 0.07) / 0.22);
        return 0.70 + 0.19 * t, 0.86 + 0.105 * t, 0.67 + 0.19 * t;
    end
    if k == 2 then v = v * (0.72 + 0.28 * u); return 0.84 * v, 0.125 * v, 0.18 * v; end
    return r, g, b;
end
-- a ground that must stay dark (the game writes its own white letters on it)
function T.deep(r, g, b)
    if T.id == 'omni' then return r, g, b; end
    local k, v = kind(r, g, b);
    if T.id == 'pearl' and k == 1 then return v * 0.42, v * 0.86, v * 0.55; end
    return MAP[T.id](r, g, b);
end
function T.color(c) if T.id == 'omni' then return c; end local r, g, b = MAP[T.id](c[1], c[2], c[3]); return { r, g, b, c[4] }; end

------------------------------------------------------------------ what is behind the letters
local R, n, fr = {}, 0, -1;                                          -- (this frame's grounds: x0, y0, x1, y1, light or not)
local frame = function() return 0; end;
local SW, SH, sat_t = 1920, 1080, -9;
local function fresh()
    local f = frame();
    if f ~= fr or n > 2400 then fr, n = f, 0; end
end
local function ground(x0, y0, x1, y1, light)
    if x1 - x0 < 16 or y1 - y0 < 9 then return; end
    fresh();
    n = n + 1;
    local q = R[n]; if not q then q = {}; R[n] = q; end
    q[1], q[2], q[3], q[4], q[5] = x0, y0, x1, y1, light;
end
local function over(x, y)                                            -- (the last thing drawn there: true, a light one)
    fresh();
    for i = n, 1, -1 do local q = R[i]; if x >= q[1] and x <= q[3] and y >= q[2] and y <= q[4] then return q[5]; end end
    return false;
end
T.over = over;
local function open(c)                                               -- (a packed colour -> r, g, b, a)
    return bit.band(c, 255) / 255, bit.band(bit.rshift(c, 8), 255) / 255, bit.band(bit.rshift(c, 16), 255) / 255, bit.band(bit.rshift(c, 24), 255) / 255;
end
local function pack(r, g, b, a) return floor(cl(r) * 255 + 0.5) + floor(cl(g) * 255 + 0.5) * 256 + floor(cl(b) * 255 + 0.5) * 65536 + floor(cl(a) * 255 + 0.5) * 16777216; end
T.open, T.pack = open, pack;
local function lum(r, g, b) return 0.30 * r + 0.59 * g + 0.11 * b; end
-- letters: on a light ground dark, a colour kept but deep enough to read; elsewhere as they are (Pearl's red: brighter)
local function ink(r, g, b, light)
    if light then
        if T.chat and T.id == 'pearl' then return 0, 0, 0; end
        local mx, mn, L = max(r, g, b), min(r, g, b), lum(r, g, b);
        if mx - mn < 0.24 * max(mx, 0.01) then
            if T.id == 'dark' then return 0.03, 0.05, 0.02; end
            if L > 0.88 then return 0.05, 0.11, 0.07; elseif L > 0.45 then return 0.18, 0.28, 0.21; end
            return r, g, b;
        end
        local most = T.id == 'dark' and 0.16 or 0.27;
        if L > most then local k = most / L; return r * k, g * k, b * k; end
        return r, g, b;
    end
    if T.id == 'pearl' and r > 0.35 and g < r * 0.30 and b < r * 0.35 and lum(r, g, b) < 0.40 then return 1, 0.36, 0.38; end
    return r, g, b;
end
T.ink = ink;

------------------------------------------------------------------ drawing
local SETS = {};
local last_s, last_n, last_f, last_x, last_y, last_l = nil, -1, -1, 0, 0, false;
local function put(D)                                                -- (its shapes and words, watched)
    local o = D.was;
    function D.d.RF(d, a, b, c, e, col, ...)
        if type(col) == 'number' and type(a) == 'number' then
            local w, h = c - a, e - b;
            local r, g, bl, al = open(col);
            local L = lum(r, g, bl);
            if w > SW * 0.85 and h > SH * 0.85 then if L > 0.45 then col = pack(0.02, 0.05, 0.03, al); end return o.RF(d, a, b, c, e, col, ...); end   -- (the whole screen dimmed: always dark)
            if min(w, h) <= 3.5 then
                if T.id == 'pearl' and L > 0.62 and max(r, g, bl) - min(r, g, bl) < 0.24 and over((a + c) / 2, (b + e) / 2) then col = pack(0.20, 0.36, 0.24, al); end
            elseif T.id == 'pearl' and al > 0.25 and al < 0.97 and L > 0.70 and g > r and g > bl then   -- (its grounds are less see-through: dark letters need them)
                local m = 1 - (1 - al) ^ 2.8;
                col = pack(r, g, bl, m);
                if m > 0.5 then ground(a, b, c, e, true); end
            elseif al > 0.5 then ground(a, b, c, e, L > 0.52); end
        end
        return o.RF(d, a, b, c, e, col, ...);
    end
    function D.d.RFM(d, a, b, c, e, c1, c2, c3, c4, ...)
        if type(c1) == 'number' and type(c3) == 'number' then
            local r, g, bl, al = open(c1);
            local r3, g3, b3, a3 = open(c3);
            local L = (lum(r, g, bl) * al + lum(r3, g3, b3) * a3) / max(0.01, al + a3);
            if min(c - a, e - b) <= 3.5 then
                if T.id == 'pearl' and L > 0.62 and over((a + c) / 2, (b + e) / 2) then
                    local function k(q) local _, _, _, z = open(q); return pack(0.20, 0.36, 0.24, z); end
                    c1, c2, c3, c4 = k(c1), k(c2), k(c3), k(c4);
                end
            elseif (al + a3) / 2 > 0.45 then ground(a, b, c, e, L > 0.52); end
        end
        return o.RFM(d, a, b, c, e, c1, c2, c3, c4, ...);
    end
    function D.d.I(d, t, a, b, c, e, ...)                            -- (a picture as big as the screen: whatever was under it is gone)
        if type(a) == 'number' and c - a > SW * 0.85 and e - b > SH * 0.85 then ground(a, b, c, e, false); end
        return o.I(d, t, a, b, c, e, ...);
    end
    function D.d.L(d, a, b, c, e, col, ...)
        if T.id == 'pearl' and type(col) == 'number' then
            local r, g, bl, al = open(col);
            if lum(r, g, bl) > 0.62 and over((a + c) / 2, (b + e) / 2) then r, g, bl = ink(r, g, bl, true); col = pack(r, g, bl, al); end
        end
        return o.L(d, a, b, c, e, col, ...);
    end
    function D.d.T(d, a, b, col, s, ...)
        if type(col) == 'number' then
            local r, g, bl, al = open(col);
            if s ~= last_s or n ~= last_n or fr ~= last_f or a - last_x > 5 or last_x - a > 5 or b - last_y > 7 or last_y - b > 7 then   -- (a word and its edges: looked up once)
                last_l = over(a + 5, b + 7);
                last_s, last_n, last_f, last_x, last_y = s, n, fr, a, b;
            end
            local light = last_l;
            if light and r + g + bl < 0.12 and al < 0.975 then return; end   -- (the black edge of letters: not on a light ground)
            local r2, g2, b2 = ink(r, g, bl, light);
            if r2 ~= r or g2 ~= g or b2 ~= bl then col = pack(r2, g2, b2, al); end
        end
        return o.T(d, a, b, col, s, ...);
    end
end
function T.wrap(DL)                                                  -- (each file's own drawing table, once)
    ROUND.wrap(DL);
    local D = { d = DL, was = { RF = DL.RF, RFM = DL.RFM, L = DL.L, T = DL.T, I = DL.I } };
    SETS[#SETS + 1] = D;
    if T.id ~= 'omni' then put(D); end
end

------------------------------------------------------------------ ImGui's own words and boxes
function T.hook(base)
    imgui = base;
    local scratch = { 0, 0, 0, 1 };
    local push, colored = base.PushStyleColor, base.TextColored;
    local TX, TD = ImGuiCol_Text, ImGuiCol_TextDisabled;
    local function words(c)
        local r, g, b = MAP[T.id](c[1], c[2], c[3]);
        if T.id == 'pearl' then r, g, b = ink(r, g, b, true); end
        scratch[1], scratch[2], scratch[3], scratch[4] = r, g, b, c[4] or 1;
        return scratch;
    end
    local mine = {
        PushStyleColor = function(i, c, ...)
            if T.id ~= 'omni' and type(c) == 'table' and type(c[1]) == 'number' then
                if i == TX or i == TD then return push(i, words(c), ...); end
                local r, g, b = MAP[T.id](c[1], c[2], c[3]);
                if T.id == 'pearl' and lum(r, g, b) > 0.9 and (c[4] or 1) < 0.5 then r, g, b = 0.20, 0.42, 0.26; end   -- (its see-through whites: see-through greens)
                scratch[1], scratch[2], scratch[3], scratch[4] = r, g, b, c[4] or 1;
                return push(i, scratch, ...);
            end
            return push(i, c, ...);
        end,
        TextColored = function(c, ...)
            if T.id ~= 'omni' and type(c) == 'table' and type(c[1]) == 'number' then return colored(words(c), ...); end
            return colored(c, ...);
        end,
    };
    pcall(function() local f = base.GetFrameCount; if type(f) == 'function' and tonumber(f()) then frame = f; end end);
    if frame() == 0 then local clock = os.clock; frame = clock; end
    return setmetatable(mine, { __index = base });
end

------------------------------------------------------------------ pictures: the theme's own copy, where it has one
local HAS = {};
function T.file(name)
    if T.id == 'omni' then return name; end
    local q = T.id .. '/' .. name;
    if HAS[q] == nil then local f = io.open(T.root .. '/images/themes/' .. q, 'rb'); HAS[q] = f ~= nil; if f then f:close(); end end
    return HAS[q] and 'themes/' .. q or name;
end

------------------------------------------------------------------ which one is on
function T.set(id)
    if id ~= 'dark' and id ~= 'pearl' then id = 'omni'; end
    pcall(function() local ds = imgui.GetIO().DisplaySize; SW, SH = tonumber(ds.x) or SW, tonumber(ds.y) or SH; end);
    if id == T.id then return false; end
    T.id = id;
    for _, D in ipairs(SETS) do for k, f in pairs(D.was) do D.d[k] = f; end if id ~= 'omni' then put(D); end end
    YUI_TINT_ON = id ~= 'omni';
    YUI_TINT = MAP[id] or function(r, g, b) return r, g, b; end;
    return true;
end
-- something drawn in colours of its own, whichever theme is on (the theme cards)
function T.plain(f, ...)
    local id = T.id;
    T.set('omni');
    local r = { pcall(f, ...) };
    T.set(id);
    if not r[1] then error(r[2], 0); end
    return unpack(r, 2);
end
return T;
