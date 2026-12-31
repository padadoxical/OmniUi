-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnizone.lua : while the game changes zone, OmniUI's own loading card; and the zone's name as you arrive.
-- VanaCore's own two step back only while these are on, and only in the running game: nothing of theirs is changed on disk.
local Z = {};
local E, O, H, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local WH, SOFT = { 1, 1, 1 }, { 0.80, 0.85, 0.92 };
local st = { shown = 0, bar = 0, asked = -9 };                       -- (the card: how much of it shows; the bar; when the other one was last asked to step back)
local nm = {};                                                       -- (the name: to = zone, from; t0 when it began)
local LONGEST = 12;                                                  -- (a wait for the server longer than this is no zone change)
local QUIET = 'if OMNI_LOADING == nil and vana.game.loading then OMNI_LOADING = vana.game.loading; '
    .. 'vana.game.loading = function() local s = OMNI_LOADING(); if s and s.out_type == 1 then return s end return nil end end';   -- (a logout's fade to black stays theirs)
local BACK = 'if OMNI_LOADING then vana.game.loading = OMNI_LOADING; OMNI_LOADING = nil end';

function Z.card_on() return cfg().omni_load ~= false; end
function Z.name_on() return cfg().omni_zone ~= false; end
local names = {};
local function name_of(id)
    id = tonumber(id) or 0;
    if id == 0 then return nil; end
    if names[id] == nil then
        names[id] = false;
        pcall(function() local r = vana.gamedata.zones[id]; local n = type(r) == 'table' and r.name or nil; if type(n) == 'string' and n ~= '' and n ~= 'unknown' then names[id] = n; end end);
    end
    return names[id] or nil;
end
local function in_house()                                            -- (your Mog House: its zone is the city's, so no name)
    local yes = false;
    pcall(function() local d = vana.packets.last(true, 0x00A); yes = type(d) == 'string' and d:byte(0x81) == 1; end);
    return yes;
end
-- VanaCore's loading screen steps back (true: nothing of it shows, or it isn't there)
local function quiet(on, now)
    if st.quiet == on and now - st.asked < 5 and now >= st.asked then return st.ok; end
    st.quiet, st.asked, st.ok = on, now, true;
    pcall(function()
        for _, a in ipairs(vana.addons.loaded() or {}) do
            if tostring(a.name):lower() == 'loadscreen' then st.ok = vana.addons.run('loadscreen', on and QUIET or BACK) == true; end
        end
    end);
    return st.ok;
end
local function target(s)                                             -- (how full the bar should be)
    if s.ready then return 1; end
    if s.phase == 'server' then local w = tonumber(s.wait) or 0; return 0.03 + 0.10 * (w > 0 and min(1, (s.elapsed or 0) / w) or 0.5); end
    local n, all = tonumber(s.zone_files) or 0, tonumber(s.zone_expected) or 0;
    if all > 0 then return min(0.98, 0.13 + 0.85 * n / all); end
    return 0.13 + 0.80 * (1 - math.exp(-n / 12));
end
local function doing(s, from)
    if s.phase == 'server' then
        local w = tonumber(s.wait) or 0;
        if w > 0 and (s.elapsed or 0) > w * 2 + 1 then return ('The server is slow to answer.  %.0f s'):format(s.elapsed); end
        if s.step == 'leaving' then return from and 'Leaving ' .. from or 'Leaving the zone'; end
        if s.step == 'connecting' then return 'Connecting'; end
        return 'Waiting for the server';
    end
    if s.ready then return 'Ready'; end
    local n, all = tonumber(s.zone_files) or 0, tonumber(s.zone_expected) or 0;
    return all > 0 and ('Loading  %d of %d'):format(min(n, all), all) or ('Loading  %d files'):format(n);
end
-- The user's own banner: the moon over the ruins, and the name across it in big orange letters with a black edge
local ART = 1280 / 349;
local ROUND = {};
for i = 0, 15 do local t = i / 16 * 2 * math.pi; ROUND[i + 1] = { math.cos(t), math.sin(t) }; end
local function letters(dl, px, s, x, y, a)                           -- (lighter at the top; spaced a little)
    local gap, k = px * 0.045, max(1.5, px * 0.045);
    local p = E.sized('omni', px);
    local at, cx = {}, x;
    for c in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do at[#at + 1] = { c, cx }; cx = cx + (tonumber((imgui.CalcTextSize(c))) or 0) + gap; end
    local w = cx - x - gap;
    if dl then
        local sh, bk = U4(0, 0, 0, 0.22 * a), U4(0, 0, 0, a * a);
        for q = 1, 3 do for _, c in ipairs(at) do DL.T(dl, c[2] + q, y + k + q * 1.6, sh, c[1]); end end
        for _, o in ipairs(ROUND) do for _, c in ipairs(at) do DL.T(dl, c[2] + o[1] * k, y + o[2] * k, bk, c[1]); end end
        local y0, y1, n = y + px * 0.22, y + px * 1.02, 8;           -- (its capitals, top to foot, in bands)
        for i = 0, n - 1 do
            local t = i / (n - 1);
            local col = U4(0.96 - 0.24 * t, 0.42 - 0.13 * t, 0.12 - 0.02 * t, a);
            if OMNI_THEME.id == 'dark' then col = YUI_U4K(0.80 - 0.28 * t, 1 - 0.22 * t, 0.32 - 0.20 * t, a); elseif OMNI_THEME.id == 'pearl' then col = YUI_U4K(1 - 0.12 * t, 0.40 - 0.24 * t, 0.40 - 0.20 * t, a); end   -- (lime; red)
            local top, foot = floor(i == 0 and y - 4 or y0 + (y1 - y0) * i / n), floor(i == n - 1 and y1 + px * 0.4 or y0 + (y1 - y0) * (i + 1) / n);
            dl:PushClipRect({ max(0, x - 4), max(0, top) }, { x + w + 8, foot }, true);
            for _, c in ipairs(at) do DL.T(dl, c[2], y, col, c[1]); end
            dl:PopClipRect();
        end
    end
    E.unsized(p);
    return w;
end
local function banner(dl, s, cx, cy, k, a, most)                     -- (-> how far down it reaches, how wide)
    s = s:upper();
    local px = 62 * k;
    local w = letters(nil, px, s, 0, 0, 1);
    if w > most then px = max(20, px * most / w); w = letters(nil, px, s, 0, 0, 1); end
    local aw = min(most * 1.2, max(w * 1.16, 620 * k));
    local ah = min(aw / ART, 250 * k);
    local t = E.tex('omni_ruins.png');
    if t then DL.I(dl, t.ptr, floor(cx - aw / 2), floor(cy - ah / 2), floor(cx + aw / 2), floor(cy + ah / 2), 0, 0, 1, 1, U4(1, 1, 1, a)); end
    letters(dl, px, s, floor(cx - w / 2), floor(cy - px * 0.62), a);
    return cy + ah / 2, aw;
end
local function layer(name, x, y, fn)                                 -- (drawn over everything; the window is only there to measure in)
    local cg = cfg();
    cg._oz_x, cg._oz_y = floor(x), floor(y);
    H.tools.window(name, '_oz_x', '_oz_y', 1, 1, function() return x, y; end, function() fn(imgui.GetForegroundDrawList()); return 1, 1; end);
    cg._oz_x, cg._oz_y = nil, nil;
end
local function card(s, now)
    local SW, SH = E.screen();
    local k = max(0.8, SH / 1080) * max(0.7, min(1.6, tonumber(cfg().scale) or 1));
    local W = floor(560 * k);
    local x, cy = floor((SW - W) / 2), floor(SH * 0.43);
    local a = st.shown;
    layer('OmniUI Loading##omni_load', x, cy, function(dl)
        local lite, deep = { 1, 0.62, 0.18 }, { 0.80, 0.33, 0.02 };
        DL.RF(dl, 0, 0, SW, SH, U4(0.022, 0.051, 0.098, 0.55 * a), 0);
        local to, from = name_of(s.zone), name_of(s.previous);
        local head = to or (s.login and 'Logging in' or s.phase == 'server' and 'Traveling' or 'Loading');
        local y = banner(dl, head, SW / 2, cy, k, a, SW * 0.72);
        local bx, bw, by, bh = x, W, floor(y + 14 * k), floor(14 * k);
        DL.RF(dl, bx - 1, by - 1, bx + bw + 1, by + bh + 1, U4(0, 0, 0, a), 0);
        DL.RF(dl, bx, by, bx + bw, by + bh, U4(0.040, 0.095, 0.165, a), 0);
        local fw = floor(bw * max(0, min(1, st.bar)));
        if fw > 1 then
            local p, q = U4(deep[1], deep[2], deep[3], a), U4(lite[1], lite[2], lite[3], a);
            DL.RFM(dl, bx, by, bx + fw, by + bh, p, q, q, p);
            DL.RF(dl, bx + fw - 2, by, bx + fw, by + bh, U4(1, 1, 1, 0.85 * a), 0);
        end
        O.words(dl, 'omni', 14 * k, doing(s, from), bx, by + bh + 12 * k, WH, a, 0);
        if s.answer and s.phase ~= 'server' then O.words(dl, 'omni', 13 * k, ('Server  %d ms'):format(floor(s.answer + 0.5)), bx + bw, by + bh + 13 * k, SOFT, a, 1); end
        if from and to and from ~= to then O.words(dl, 'omni', 13 * k, 'From ' .. from, SW / 2, by + bh + 40 * k, SOFT, a, 0.5); end
    end);
end
local function title(now)
    local t = now - nm.t0;
    local IN, STAY, OUT = 0.5, 2.8, 0.9;
    if t > IN + STAY + OUT then nm.t0 = nil; return; end
    local a = t < IN and t / IN or t < IN + STAY and 1 or 1 - (t - IN - STAY) / OUT;
    a = a * a * (3 - 2 * a);
    local SW, SH = E.screen();
    local k = max(0.8, SH / 1080) * max(0.7, min(1.6, tonumber(cfg().scale) or 1));
    layer('OmniUI Zone name##omni_zone', SW / 2, SH * 0.27, function(dl) banner(dl, nm.name, SW / 2, SH * 0.27 - (1 - a) * 10 * k, k, a, SW * 0.72); end);
end
function Z.frame()
    local now = os.clock();
    local dt = max(0, min(0.1, now - (st.t or now)));
    st.t = now;
    if not (vana and vana.game) then return; end
    local free = quiet(Z.card_on(), now);
    local s = nil;
    if Z.demo then
        local t = now - Z.demo;
        if t > 7 then Z.demo = nil;
        elseif t < 2.6 then
            local n = floor(min(1, t / 2.2) * 16);
            s = { phase = t < 0.5 and 'server' or 'zone', step = 'connecting', elapsed = t, wait = 0.6, zone = 103, previous = 102, zone_files = n, zone_expected = 16, answer = 101, ready = false };
        end
    elseif vana.game.loading then local ok, v = pcall(vana.game.loading); s = ok and v or nil; end
    if s and (s.out_type == 1 or (s.phase == 'server' and (tonumber(s.elapsed) or 0) > LONGEST)) then s = nil; nm.wait, nm.t0 = nil, nil; end
    local busy = s ~= nil and not s.ready;
    -- the card
    if busy then st.last = s; end
    if Z.card_on() and free ~= false then
        if busy and st.shown <= 0 then st.bar = 0; end
        st.shown = busy and min(1, st.shown + dt / 0.15) or max(0, st.shown - dt / 0.35);
        local show = busy and s or st.last;
        if st.shown > 0 and show then
            st.bar = busy and st.bar + (target(show) - st.bar) * min(1, dt * 8) or 1;
            card(show, now);
        end
    else st.shown = 0; end
    -- the name, a moment after you can see the place
    if busy then nm.t0, nm.zone, nm.prev, nm.wait = nil, tonumber(s.zone) or 0, s.previous, true; nm.free = nil;
    elseif nm.wait then
        local there = Z.demo ~= nil;
        if not there then pcall(function() there = not vana.game.zoning() and vana.game.self() ~= nil; end); end
        nm.free = there and (nm.free or now) or nil;
        if nm.free and now - nm.free > 0.8 then
            nm.wait = nil;
            nm.name = name_of(nm.zone);
            local from = name_of(nm.prev);
            nm.from = from ~= nm.name and from or nil;
            if nm.name and Z.name_on() and (Z.demo or not in_house()) then nm.t0 = now; end
        end
    end
    if nm.t0 then title(now); end
end
function Z.off() pcall(function() quiet(false, os.clock() + 99); end); end
function Z.init(env, bars)
    E, O, H, cfg, imgui, DL, U4 = env, bars, bars.hud, env.cfg, env.imgui, env.DL, env.U4;
    local dead = false;
    ashita.events.register('d3d_present', 'omnizone_present', function()
        if dead then return; end
        local ok, err = pcall(Z.frame);
        if not ok then dead = true; E.err('omnizone', err); Z.off(); if H.zone_failed then H.zone_failed(); end end
    end);
    ashita.events.register('unload', 'omnizone_unload', Z.off);
end
return Z;
