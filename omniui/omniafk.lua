-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omniafk.lua : the screen while you are away. Mandy has the place to herself: she runs about under the moon, stops to look round,
-- hums, sits down and falls asleep, and jumps when somebody writes to you. (omniui.lua's afk_frame draws the cards for tells and invites.)
local A = {};
local E, O, DL, U4 = nil, nil, nil, nil;
local floor, max, min, sin, cos, random = math.floor, math.max, math.min, math.sin, math.cos, math.random;
local PLACE, FRONT, SHEET = 'omni_afk.png', 'omni_afk_front.png', 'omni_run.png';   -- (all of it; what stays solid when the game shows through; her)
local IW, IH = 1672, 941;                                            -- (the place's own size)
-- the sheet, 8 across of 256: 0-6 running, 7 8 11 13 standing, 9 eyes shut, 10 a foot up, 12 a step, 14 off again, 15 drowsy, 16 sitting,
-- 17 asleep, 18 humming. Its last rows, 16 across of 128: 0-5 leaves, 6 7 dust, 8 a note, 9 a z, 10 a surprise
local STAND = { 7, 8, 11, 13 };
local m, puffs, leaves, S = nil, {}, {}, 1;
local X0, Y0 = 0, 0;
local WH, LITE, SOFT = { 1, 1, 1 }, { 1, 0.62, 0.18 }, { 0.80, 0.87, 0.95 };
function A.on() return E.cfg().omni_afk ~= false; end
local function PX(u) return X0 + u * IW * S; end
local function PY(v) return Y0 + v * IH * S; end
local function ground(z) return PY(0.752 + 0.030 * z), (192 + 26 * z) * S; end   -- (z: 0 at the back, 1 at the front -> where her feet are, how big she is)
local function go(any)                                               -- (somewhere else, not too near; she stops at the sides, not before the clock)
    local x = m.x;
    for _ = 1, 20 do
        x = random() < 0.5 and 0.13 + 0.22 * random() or 0.65 + 0.22 * random();
        if any or math.abs(x - m.x) > 0.16 then break; end
    end
    m.tx, m.tz, m.state, m.t, m.fast = x, random(), 'run', 0, 0.85 + 0.4 * random();
end
local function dust(n, z, back)
    for _ = 1, n do
        if #puffs < 30 then puffs[#puffs + 1] = { x = m.x - (back and m.dir * 0.028 or 0) + (random() - 0.5) * 0.012, z = m.z, r = z * (0.10 + 0.09 * random()), v = -m.dir * (0.006 + 0.02 * random()), t = 0, k = random(6, 7) }; end
    end
end
local function become(s, stay) m.state, m.t, m.stay = s, 0, stay or 1; end
local function step(dt, said)
    local _, z = ground(m.z);
    m.t = m.t + dt;
    if said ~= m.said then
        if said > m.said then become('hop'); m.hops, m.glad = 3, true; end   -- (somebody wrote or invited you: she jumps for it)
        m.said = said;
    end
    local s = m.state;
    if s == 'run' then
        local dx, dz = (m.tx - m.x) * IW * S, (m.tz - m.z) * 0.030 * IH * S;
        local left = math.sqrt(dx * dx + dz * dz);
        local v = z * 1.75 * m.fast * min(1, 0.4 + m.t * 2);
        if left <= v * dt + 1 then
            m.x, m.z = m.tx, m.tz;
            dust(3, z);
            local r = random();
            if r < 0.45 then become('look', 2 + 2.5 * random()); elseif r < 0.62 then become('hum', 4 + 3 * random());
            elseif r < 0.82 then become('sit', 2.2); else become('hop'); m.hops, m.glad = random(1, 2), false; end
            m.blink = 0.5 + random();
        else
            if math.abs(dx) > 3 then m.dir = dx > 0 and 1 or -1; end
            m.x, m.z = m.x + dx / left * v * dt / (IW * S), m.z + (m.tz - m.z) / left * v * dt;
            local was = m.p;
            m.p = m.p + v * dt / (z * 1.05);                         -- (her feet keep up with the ground)
            if floor(was * 2) ~= floor(m.p * 2) then dust(1, z, true); end
        end
    elseif s == 'look' then
        if not m.turned and m.stay > 3 and m.t > m.stay * 0.55 then m.turned, m.dir = true, -m.dir; end
        if m.t > m.stay then m.turned = nil; go(); end
    elseif s == 'hum' then if m.t > m.stay then go(); end
    elseif s == 'sit' then if m.t > m.stay then become('sleep', 7 + 6 * random()); end
    elseif s == 'sleep' then if m.t > m.stay then become('hop'); m.hops, m.glad = 1, true; end
    elseif s == 'hop' then
        if m.t > 0.62 then m.t, m.hops = 0, m.hops - 1; dust(2, z); if m.hops < 1 then go(); end end
    end
    for i = #puffs, 1, -1 do local q = puffs[i]; q.t = q.t + dt; if q.t > 0.7 then table.remove(puffs, i); else q.x = q.x + q.v * dt; end end
end
local function pose()                                                -- (-> which picture, how far off the ground: 0-1, how squashed)
    local s, t = m.state, m.t;
    if s == 'run' then return floor((m.p % 1) * 7), 0, 1; end
    if s == 'hum' then return 18, 0, 1 + 0.018 * sin(t * 7); end
    if s == 'sit' then return t < 1.0 and 16 or 15, 0, 1; end
    if s == 'sleep' then return 17, 0, 1 + 0.022 * sin(t * 2.2); end
    if s == 'hop' then
        if t < 0.10 then return 10, 0, 0.93; elseif t > 0.54 then return 7, 0, 0.92; end
        local u = sin((t - 0.10) / 0.44 * math.pi);
        return 10, u, 1 + 0.03 * u;
    end
    local b = t - (m.blink or 1);
    if (b > 0 and b < 0.14) or (b > 1.7 and b < 1.84) then return 9, 0, 1; end
    return STAND[floor(t / 0.55) % #STAND + 1], 0, 1 + 0.008 * sin(t * 3);
end
local e = 0.5;
local function small(dl, t, i, x, y, r, a, wide)                     -- (one of the little pictures, in the middle of x, y)
    local u, v = i % 16 * 128, 768 + floor(i / 16) * 128;
    wide = wide or 1;
    local u0, u1 = (u + e) / 2048, (u + 128 - e) / 2048;
    if wide < 0 then u0, u1, wide = u1, u0, -wide; end
    DL.I(dl, t.ptr, x - r * wide, y - r, x + r * wide, y + r, u0, (v + e) / 1024, u1, (v + 128 - e) / 1024, U4(1, 1, 1, a));
end
-- The place -> true: drawn (false: the plain dark screen instead)
function A.scene(dl, W, H, k, f, st)
    if not A.on() then return false; end
    local sheet, place = E.tex(SHEET), E.tex(PLACE);
    if not sheet or not place then return false; end
    local now = os.clock();
    S = max(W / IW, H / IH);
    X0, Y0 = (W - IW * S) / 2, (H - IH * S) * 0.6;
    if not m or m.t0 ~= st.t0 then                                   -- (away again: she comes running in)
        puffs = {};
        m = { t0 = st.t0, x = -0.08, z = 0.4, dir = 1, p = 0, said = 0, at = now, t = 0, state = 'run', tx = 0.30, tz = 0.5, fast = 1.1 };
    end
    local dt = max(0, min(0.05, now - m.at));
    m.at, m.f = now, f;
    step(dt, (st.nt or 0) + (st.ni or 0));
    local see = max(0, min(90, tonumber(E.cfg().omni_afk_see) or 50)) / 100;   -- (how much of the game shows through the sky and the mist)
    local front = see > 0 and E.tex(FRONT) or nil;
    if not front then see = 0; end
    if see == 0 then DL.RF(dl, 0, 0, W, H, U4(0.026, 0.059, 0.112, f), 0); end
    DL.I(dl, place.ptr, floor(X0), floor(Y0), floor(X0 + IW * S + 1), floor(Y0 + IH * S + 1), 0, 0, 1, 1, U4(1, 1, 1, f * (1 - see)));
    if front then DL.I(dl, front.ptr, floor(X0), floor(Y0), floor(X0 + IW * S + 1), floor(Y0 + IH * S + 1), 0, 0, 1, 1, U4(1, 1, 1, f)); end
    for i = 1, 11 do                                                 -- (sparks over the grass)
        local x = PX((i * 0.6180339 + 0.018 * sin(now * 0.31 + i * 2.1)) % 1);
        local y = PY(0.62 + 0.30 * (i * 0.3819 % 1) + 0.022 * sin(now * 0.47 + i * 1.3));
        local a = max(0, sin(now * (0.55 + i % 4 * 0.13) + i * 1.9)) * f;
        if a > 0.02 then
            DL.CF(dl, x, y, 9 * S, U4(1, 0.45, 0.05, 0.10 * a), 16); DL.CF(dl, x, y, 5 * S, U4(1, 0.52, 0.08, 0.22 * a), 14); DL.CF(dl, x, y, 2.2 * S, U4(1, 0.82, 0.45, 0.95 * a), 10);
        end
    end
    return true;
end
local function falling(dl, t, now, f)                                -- (leaves off the tree)
    for i = 1, 7 do
        local life = 9 + i % 4 * 1.7;
        local u = (now / life + i * 0.37) % 1;
        local x = 0.05 + (i * 0.6180339 % 1) * 0.50 + u * 0.20 + 0.014 * sin(now * 1.3 + i * 2);
        local y = 0.06 + (i % 3) * 0.06 + u * 0.72;
        local a = min(1, u * 9, (1 - u) * 7) * f;
        small(dl, t, i % 6, PX(x), PY(y), (9 + i % 3 * 2) * S, a, max(0.25, math.abs(cos(now * 2.1 + i))) * (cos(now * 2.1 + i) < 0 and -1 or 1));
    end
end
-- The clock and the rest under the title, then her in front of it all
function A.front(dl, W, H, f, time, ampm, vana, zone, away)
    local t = E.tex(SHEET);
    local px = 50 * S;
    local h, mn = time:match('^(%d+:)(%d+)$');
    if not h then h, mn = time, ''; end
    local a, b = O.width('omnihead', px, h), O.width('omnihead', px, mn);
    local c = ampm and O.width('omnihead', px * 0.5, ampm) + 7 * S or 0;
    local x, y = floor(W / 2 - (a + b + c) / 2), floor(PY(0.556));
    if (tonumber(E.cfg().omni_afk_see) or 50) > 0 then              -- (a soft dark ground for them, so they read over a bright place)
        local c0, c1 = U4(0.022, 0.051, 0.098, 0), U4(0.022, 0.051, 0.098, 0.42 * f);
        local xa, xb, xc, xd, ya, yb, yc, yd = W / 2 - 330 * S, W / 2 - 170 * S, W / 2 + 170 * S, W / 2 + 330 * S, y - 26 * S, y + 6 * S, y + px * 1.35, y + px * 1.35 + 30 * S;
        DL.RFM(dl, xb, ya, xc, yb, c0, c0, c1, c1); DL.RFM(dl, xb, yb, xc, yc, c1, c1, c1, c1); DL.RFM(dl, xb, yc, xc, yd, c1, c1, c0, c0);
        DL.RFM(dl, xa, yb, xb, yc, c0, c1, c1, c0); DL.RFM(dl, xc, yb, xd, yc, c1, c0, c0, c1);
        DL.RFM(dl, xa, ya, xb, yb, c0, c0, c1, c0); DL.RFM(dl, xc, ya, xd, yb, c0, c0, c0, c1); DL.RFM(dl, xa, yc, xb, yd, c0, c1, c0, c0); DL.RFM(dl, xc, yc, xd, yd, c1, c0, c0, c0);
    end
    O.words(dl, 'omnihead', px, h, x, y, WH, f, 0); O.words(dl, 'omnihead', px, mn, x + a, y, LITE, f, 0);
    if ampm then O.words(dl, 'omnihead', px * 0.5, ampm, x + a + b + 7 * S, y + px * 0.47, SOFT, f, 0); end
    local under = away:gsub('^AWAY%s+', 'Away ');
    if (zone or '') ~= '' then under = zone:gsub('%s+%-%s+', ', ') .. '   |   ' .. under; end
    O.words(dl, 'omni', 14.5 * S, vana .. '   |   ' .. under, W / 2, y + px * 1.10, SOFT, f, 0.5);
    local now = os.clock();
    falling(dl, t, now, f);
    -- her shadow, the dust, and her
    local gy, z = ground(m.z);
    local cx = PX(m.x);
    local i, up, sq = pose();
    local r = z * 0.27 * (1 - 0.35 * up) * ((m.state == 'sleep' or m.state == 'sit' or m.state == 'hum') and 1.25 or 1);
    for q = 1, 3 do local w = r * (1.12 - q * 0.17); DL.RF(dl, cx - w, gy - z * 0.024 * w / r, cx + w, gy + z * 0.024 * w / r, U4(0, 0, 0, 0.22 * f), z * 0.024); end
    for _, q in ipairs(puffs) do
        local u = q.t / 0.7;
        local py = ground(q.z);
        local rr = q.r * (0.55 + 0.75 * u);
        small(dl, t, q.k, PX(q.x), py - rr * 0.55 - z * 0.05 * u, rr, 0.75 * (1 - u) * f);
    end
    local w, tall = z * (2 - sq), z * sq;
    local foot = gy + z * 0.040 - up * z * 0.36;                     -- (her feet are at 246 of 256)
    local u0, u1, v0 = (i % 8 * 256 + e) / 2048, (i % 8 * 256 + 256 - e) / 2048, floor(i / 8) * 256;
    local at = cx - w * 140 / 256;                                   -- (her head's middle is at 140)
    if m.dir < 0 then u0, u1, at = u1, u0, cx - w * 116 / 256; end
    DL.I(dl, t.ptr, at, foot - tall, at + w, foot, u0, (v0 + e) / 1024, u1, (v0 + 256 - e) / 1024, U4(1, 1, 1, f));
    if m.state == 'sleep' then
        for q = 0, 2 do local u = (m.t * 0.42 + q / 3) % 1; small(dl, t, 9, cx + m.dir * z * (0.10 + 0.24 * u) + z * 0.02 * sin(u * 9), gy - z * (0.60 + 0.42 * u), z * (0.035 + 0.05 * u), min(1, u * 5, (1 - u) * 3) * f); end
    elseif m.state == 'hum' then
        for q = 0, 1 do local u = (m.t * 0.5 + q / 2) % 1; small(dl, t, 8, cx + m.dir * z * (0.34 + 0.10 * u) + z * 0.03 * sin(u * 8 + q), gy - z * (0.70 + 0.32 * u), z * 0.075, min(1, u * 5, (1 - u) * 3) * f); end
    elseif m.state == 'hop' and m.glad then
        small(dl, t, 10, cx + m.dir * z * 0.36, foot - z * 0.88, z * 0.10, f, m.dir);
    end
end
function A.me() return m; end                                        -- (for the tests)
function A.init(env, obj) E, O = env, obj; DL, U4 = E.DL, E.U4; end
return A;
