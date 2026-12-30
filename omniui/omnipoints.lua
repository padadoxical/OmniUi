-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnipoints.lua : under the minimap. Out of a fight: your sparks, Unity accolades and gil. In Dynamis: the five time extensions,
-- lit once you have them, and the time you have left.
local P = {};
local E, O, H, cfg, DL, U4 = nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local WH, SOFT, GOLD = { 1, 1, 1 }, { 0.80, 0.85, 0.92 }, { 1.0, 0.86, 0.48 };
local st = { got = {}, at = {}, look = -9 };
-- the granules of time (key items 1545-1549), and the minutes each is worth: the cities and the north, and the Dreamlands
local GRAINS = { { 1545, 'Crimson', { 0.93, 0.22, 0.20 } }, { 1546, 'Azure', { 0.28, 0.58, 1.0 } }, { 1547, 'Amber', { 1.0, 0.72, 0.16 } }, { 1548, 'Alabaster', { 0.95, 0.95, 0.92 } }, { 1549, 'Obsidian', { 0.40, 0.36, 0.48 } } };
local CITY, DREAM = { 10, 10, 10, 15, 15 }, { 10, 10, 10, 10, 20 };
local ZONES = { [134] = CITY, [135] = CITY, [185] = CITY, [186] = CITY, [187] = CITY, [188] = CITY, [39] = DREAM, [40] = DREAM, [41] = DREAM, [42] = DREAM };
P.ZONES, P.st = ZONES, st;
local function u32(s, at) if type(s) ~= 'string' or #s < at + 4 then return nil; end local a, b, c, d = s:byte(at + 1, at + 4); return a + b * 256 + c * 65536 + d * 16777216; end
local function comma(n) local s = tostring(floor(n)); local r = s:reverse():gsub('(%d%d%d)', '%1,'):reverse(); return (r:gsub('^,', '')); end
local function find_sparks()                                         -- (where the game keeps them; its own bytes are read, nothing is changed)
    if st.spot ~= nil then return; end
    st.spot = false;
    pcall(function()
        local at = ashita.memory.find('FFXiMain.dll', 0, '8B4C240C8B4104??????????', 0, 0);
        if type(at) ~= 'number' or at == 0 then return; end
        local a = u32(vana.memory.read_bytes(at + 8, 4), 0);
        if a and a > 0x10000 then st.spot = a; end
    end);
end
local function read(now)
    if now - st.look < 1 and now >= st.look then return; end
    st.look = now;
    find_sparks();
    if st.spot then
        local ok, v = pcall(function() return u32(vana.memory.read_bytes(st.spot, 4), 0); end);
        if ok and v and v <= 99999 and (v > 0 or st.sparks == nil) then st.sparks = v; end
    end
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local ok, v = pcall(function() return pl:GetUnityPoints(); end);
    if ok and type(v) == 'number' and v >= 0 and v <= 99999 and (v > 0 or st.acc == nil) then st.acc = v; end
    if st.zone and ZONES[st.zone] then
        for i, g in ipairs(GRAINS) do
            local fine, has = pcall(function() return pl:HasKeyItem(g[1]); end);
            if fine then
                has = has == true or has == 1;
                if has and st.got[i] == false then st.at[i] = now; end   -- (just picked up)
                st.got[i] = has;
            end
        end
    else st.got = {}; end
end
-- what the game says about your time there
function P.heard(line)
    line = line:gsub('%c', ' ');
    local c = cfg();
    local n = line:match('(%d+) minutes[^%d]-remaining in Dynamis');
    if n then c.dyn_end = os.time() + n * 60; return true; end
    local q, unit = line:match('will be expelled from Dynamis in (%d+) (%a+)');
    if q then c.dyn_end = os.time() + q * (unit:find('^min') and 60 or 1); return true; end
    n = line:match('stay in Dynamis has been extended by (%d+) minute');
    if n and c.dyn_end then c.dyn_end = c.dyn_end + n * 60; return true; end
    return false;
end
local function pic(dl, name, x, y, w, h, a) local t = E.tex(name); if t then DL.I(dl, t.ptr, floor(x), floor(y), floor(x + w), floor(y + h), 0, 0, 1, 1, U4(1, 1, 1, a or 1)); end end
function P.dynamis(zid) return cfg().ow_dyn ~= false and ZONES[zid or 0] ~= nil; end
function P.rows(zid) return P.dynamis(zid) and 74 or cfg().ow_points ~= false and 24 or 0; end   -- (how much taller the map's window is)
function P.gil_apart() return cfg().ow_points ~= false; end          -- (its gil is drawn here, not beside your jobs)
function P.draw(dl, x, y, M, k, zid, fighting, gil, mx, my)
    local now = os.clock();
    if zid and zid > 0 and zid ~= st.zone then st.zone, st.got, st.at, st.look = zid, {}, {}, -9; if not ZONES[zid] and cfg().dyn_end then cfg().dyn_end = nil; end end
    read(now);
    if P.dynamis(zid) then
        local worth, sum, n = ZONES[zid], 0, 0;
        local w, h = 34 * k, 50 * k;
        local left = nil;
        if cfg().dyn_end then left = cfg().dyn_end - os.time(); if left < -60 or left > 4 * 3600 then left = nil; end end
        local room = left and M * 0.70 or M;
        local step = room / 5;
        local tip = nil;
        for i, g in ipairs(GRAINS) do
            local has = st.got[i] == true;
            if has then sum, n = sum + worth[i], n + 1; end
            local cx = x + step * (i - 0.5);
            local t = has and st.at[i] and max(0, 1 - (now - st.at[i]) / 1.2) or 0;
            local z = 1 + 0.35 * t;
            if t > 0 then DL.CF(dl, cx, y + h / 2, 30 * k * z, U4(1, 0.65, 0.15, 0.35 * t), 24); end
            pic(dl, has and 'omni_time_on.png' or 'omni_time_off.png', cx - w * z / 2, y + h / 2 - h * z / 2, w * z, h * z, has and 1 or 0.80);
            DL.RF(dl, cx - 13 * k, y + h + 2 * k, cx + 13 * k, y + h + 6 * k, U4(0, 0, 0, 1), 0);
            DL.RF(dl, cx - 12 * k, y + h + 3 * k, cx + 12 * k, y + h + 5 * k, U4(g[3][1], g[3][2], g[3][3], has and 1 or 0.45), 0);
            O.words(dl, 'omni', 12 * k, '+' .. worth[i], cx, y + h + 7 * k, has and GOLD or SOFT, has and 1 or 0.7, 0.5);
            if mx and mx >= cx - step / 2 and mx < cx + step / 2 and my >= y and my < y + h + 20 * k then tip = ('%s granules of time: %d more minutes.\n%s'):format(g[2], worth[i], has and 'You have it.' or 'Not picked up yet.'); end
        end
        if left then
            left = max(0, left);
            local s = left >= 3600 and ('%d:%02d:%02d'):format(floor(left / 3600), floor(left / 60) % 60, left % 60) or ('%d:%02d'):format(floor(left / 60), left % 60);
            local c = left < 300 and { 1, 0.42, 0.36 } or left < 900 and { 1, 0.72, 0.35 } or WH;
            O.words(dl, 'omni', 12 * k, 'Time left', x + M, y + 5 * k, SOFT, 1, 1);
            O.words(dl, 'omnihead', 26 * k, s, x + M, y + 19 * k, c, 1, 1, M - room - 2 * k);
            O.words(dl, 'omni', 12 * k, n .. ' of 5', x + M, y + 49 * k, n == 5 and GOLD or SOFT, 1, 1);
        end
        return tip;
    end
    if cfg().ow_points == false or fighting then return nil; end
    local list = { { 'mine/2.1.11.png', st.sparks, 'Sparks of Eminence' }, { 'basic/flag.png', st.acc, 'Unity accolades' }, { 'basic/coin.png', gil, 'Gil' } };
    local px, z, gap = 14 * k, 19 * k, 5 * k;
    local wide = 0;
    for _, q in ipairs(list) do q[4] = q[2] and comma(q[2]) or '-'; q[5] = O.width('omni', px, q[4]); wide = wide + q[5] + z + gap; end
    if wide > M - 12 * k then local s = (M - 12 * k) / wide; px, z, gap, wide = px * s, z * s, gap * s, wide * s; for _, q in ipairs(list) do q[5] = q[5] * s; end end
    local air = (M + 6 - wide) / 2;                                  -- (first at the left edge, last at the right)
    local at, tip = x - 3, nil;
    for i, q in ipairs(list) do
        pic(dl, q[1], at, y + (20 * k - z) / 2, z, z);
        local full = i < 3 and (q[2] or 0) >= 99999;
        O.words(dl, 'omni', px, q[4], at + z + gap, y + 1.5 * k, i == 3 and GOLD or full and { 1, 0.55, 0.35 } or WH, 1, 0);
        if mx and mx >= at and mx < at + z + gap + q[5] and my >= y and my < y + 22 * k then tip = q[3] .. (full and ': full' or ''); end
        at = at + z + gap + q[5] + air;
    end
    return tip;
end
function P.init(env, bars)
    E, O, H, cfg, DL, U4 = env, bars, bars.hud, env.cfg, env.DL, env.U4;
    ashita.events.register('packet_in', 'omnipoints_in', function(e)
        local d = e.data;
        if e.id == 0x110 then st.sparks = u32(d, 0x04) or st.sparks;
        elseif e.id == 0x113 then st.sparks = u32(d, 0x74) or st.sparks; st.acc = u32(d, 0xE4) or st.acc; end
    end);
    ashita.events.register('text_in', 'omnipoints_text', function(e)
        if e.injected or not (st.zone and ZONES[st.zone]) then return; end
        local ok, yes = pcall(P.heard, tostring(e.message or ''));
        if ok and yes then E.save(); end
    end);
end
return P;
