-- omniafk.lua : the screen while you are away. Each theme has its own place and somebody who lives there: Mandy under the moon with her
-- black sheep, Chad playing his guitar by the magicite, Pearl and Precious in the forest. They do as they like, and jump when somebody
-- writes to you. (omniui.lua's afk_frame draws the cards for tells and invites.)
local A = {};
local E, O, DL, U4 = nil, nil, nil, nil;
local floor, max, min, sin, cos, random = math.floor, math.max, math.min, math.sin, math.cos, math.random;
local PLACE, FRONT, SHEET = 'omni_afk.png', 'omni_afk_front.png', 'omni_run.png';   -- (all of it; what stays solid when the game shows through; the pictures: each theme has its own of the three)
local IW, IH = 1672, 941;                                            -- (a place's own size)
local ART = nil;                                                     -- (omniafk_art.lua: where each picture is on the sheet)
local e = 0.5;
-- What they do, picture by picture: name:seconds. RUN: off to another spot; WITH: the same, Precious along; LEAP: a jump there
local WHO = {
    omni = {
        tall = 205, clock = 0.556, cards = 0.80, y = 0.768, dy = 0.030, spots = { { 0.13, 0.33 }, { 0.64, 0.84 } }, shade = true, soft = true,
        run = { 'c1', 'c2', 'c3', 'c4', 'c5', 'c6' }, stride = 0.60, enter = true,
        acts = {
            look = 'd8:1.4 d7:.35 d8:1.2 a1:.9', wait = 'd8:.9 c10:.8 d8:.9',
            jar = 'a1:.5 a2:1.1 a3:.5 a4:.30 a5:.18 a6:.28 a7:.32 b1:.30 b2:.30 b3:.35 b4:.9 b5:.9 b6:.8 b7:.35 RUN d1:1.1 d2:1.8 d3:1.6 d4:4.5 d5:1.8 d6:.9 d8:.6',
            sleep = 'c7:1.3 c8:2.4 c9:5.5 c10:.9 d8:.6',
        },
        order = { 'look', 'RUN', 'jar', 'RUN', 'wait', 'RUN', 'sleep', 'RUN' }, tell = 'c10:.62 c10:.5 d8:.4',
    },
    dark = {
        tall = 245, clock = 0.80, cards = 0.15, y = 0.752, dy = 0.030, spots = { { 0.30, 0.46 }, { 0.50, 0.70 } }, shade = true, leap = true,
        start = 'a1:.18 a2:.15 a3:.15 a4:.15 a5:.14 a6:.55 a7:.35 a8:.7',
        acts = {
            riff = 'b1:.2 b2:.16 b3:.2 b4:.2 b3:.16 b2:.16 b1:.2 b6:.2 b8:.25 b6:.2 b5:.6 b4:.2 b2:.16 b3:.2 b7:.32 b8:.3 b1:.2 b2:.16 b3:.2 b6:.2 b5:.6 b8:.4',
            solo = 'c1:.55 c2:.28 c3:.16 c4:.20 c5:.20 c6:.45 c7:1.7', cool = 'b8:1.3 c7:1.3 b1:.9',
        },
        order = { 'riff', 'solo', 'riff', 'LEAP', 'cool', 'riff', 'LEAP', 'riff', 'solo', 'cool', 'LEAP' }, tell = 'c1:.8 c2:.26 c3:.16 c4:.20 c5:.20 c6:.45 c7:.8',
    },
    pearl = {
        tall = 184, clock = 0.838, cards = 0.15, y = 0.800, dy = 0.018, spots = { { 0.375, 0.46 }, { 0.51, 0.60 } },
        run = { 'a1', 'a2', 'a3', 'a4', 'a5', 'a6', 'a8' }, with = { 'd9', 'd6' }, stride = 0.62,
        start = 'b6:.9 b7:.9 b8:1.0 b9:.9 b1:.6', small = { e = 0.88 },
        acts = {
            meet = 'c1:1.2 c2:.9 c3:1.6 c4:1.2 c5:1.4 c6:3.5 c7:4.5 c5:.8 c4:.9',
            play = 'd1:.8 d2:.5 d3:.5 d4:.5 d5:.4 d6:.4 d5:.4 d6:.4 d1:.9 d7:3.4 d1:.6',
            bed = 'e6:2.2 e4:5 e5:5 e4:2 c2:.8 c4:.8',
            lotus = 'b3:.5 b4:1.3 b5:1.2 e1:1.2 e2:3.2 e3:3.2 e1:1.0 b9:.8 b1:.5', hum = 'd8:2.8 b1:.5', wave = 'b1:.6 b2:1.2 b1:.7',
        },
        order = { 'meet', 'WITH', 'play', 'WITH', 'bed', 'RUN', 'hum', 'RUN', 'lotus', 'RUN', 'wave' }, tell = 'b2:.62 b2:.6 b1:.4',
    },
};
local BIT_X, BIT = 1760, 96;                                         -- (the little pictures, 3 across: 1-6 what falls, 7 8 dust, 9 a note, 10 a z, 11 a surprise, 12 Chad's note)
local m, puffs, S, T, F = nil, {}, 1, nil, nil;
local X0, Y0 = 0, 0;
local WH, LITE, SOFT = { 1, 1, 1 }, { 1, 0.62, 0.18 }, { 0.80, 0.87, 0.95 };
function A.on() return E.cfg().omni_afk ~= false; end
local function PX(u) return X0 + u * IW * S; end
local function PY(v) return Y0 + v * IH * S; end
local function ground(z) return PY(T.y + T.dy * z), T.tall * (0.95 + 0.10 * z) * S; end   -- (z: 0 at the back, 1 at the front -> where the feet are, how big)
local function spot()                                                -- (somewhere else, not too near)
    local x = m.x;
    for _ = 1, 20 do
        local r = T.spots[random(1, #T.spots)];
        x = r[1] + (r[2] - r[1]) * random();
        if math.abs(x - m.x) > 0.07 then break; end
    end
    return x, random();
end
local function dust(n, z, back)
    for _ = 1, n do
        if #puffs < 30 then puffs[#puffs + 1] = { x = m.x - (back and m.dir * 0.022 or 0) + (random() - 0.5) * 0.02, z = m.z, r = z * (0.10 + 0.08 * random()), v = -m.dir * (0.006 + 0.02 * random()), t = 0, k = random(7, 8) }; end
    end
end
local function add(q, s)                                             -- (an act's words -> what comes next)
    for w in s:gmatch('%S+') do
        local f, d = w:match('^(%w+):([%d%.]+)$');
        q[#q + 1] = f and { f = f, d = tonumber(d) } or { go = w };
    end
end
local function begin()                                               -- (the next thing in the queue)
    if #m.q == 0 then
        m.i = m.i % #T.order + 1;
        local a = T.order[m.i];
        add(m.q, T.acts[a] or a);
    end
    local n = table.remove(m.q, 1);
    m.prev = m.f; m.t = 0;
    if n.go then
        m.go, m.d, m.x1, m.z1 = n.go, nil, m.x, m.z;
        m.tx, m.tz = spot();
        m.dir = m.tx >= m.x and 1 or -1;
        m.fast = 0.85 + 0.4 * random();
    else
        m.go, m.f, m.d, m.dir = nil, n.f, n.d, 1;                    -- (every act faces the way it was painted: its letters and hearts too)
        local _, z = ground(m.z);
        if n.f == 'a6' and T.leap or n.f == 'c6' and T.leap then dust(4, z); end
    end
end
local function step(dt, said)
    local _, z = ground(m.z);
    m.t = m.t + dt;
    if said ~= m.said then
        if said > m.said then m.q = {}; add(m.q, T.tell); m.go = nil; begin(); m.hop = os.clock(); end   -- (somebody wrote or invited you)
        m.said = said;
    end
    if m.go == 'LEAP' then                                           -- (crouch, over in an arc, down)
        local u = (m.t - 0.22) / 0.60;
        if u < 0 then m.f = 'c2'; m.up = 0;
        elseif u < 1 then
            m.f = u < 0.33 and 'c3' or u < 0.70 and 'c4' or 'c5';
            m.x, m.z, m.up = m.x1 + (m.tx - m.x1) * u, m.z1 + (m.tz - m.z1) * u, sin(u * math.pi) * 0.30;
        else m.x, m.z, m.up = m.tx, m.tz, 0; table.insert(m.q, 1, { f = 'c6', d = 0.40 }); table.insert(m.q, 2, { f = 'c7', d = 0.7 }); begin(); end
    elseif m.go then
        local set = m.go == 'WITH' and T.with or T.run;
        local dx, dz = (m.tx - m.x) * IW * S, (m.tz - m.z) * T.dy * IH * S;
        local left = math.sqrt(dx * dx + dz * dz);
        local v = z * (m.go == 'WITH' and 1.25 or 1.75) * m.fast * min(1, 0.4 + m.t * 2);
        if left <= v * dt + 1 then m.x, m.z = m.tx, m.tz; dust(3, z); begin();
        else
            m.x, m.z = m.x + dx / left * v * dt / (IW * S), m.z + (m.tz - m.z) / left * v * dt;
            local was = m.p;
            m.p = m.p + v * dt / (z * T.stride) / (m.go == 'WITH' and 0.8 or 1.6);   -- (the feet keep up with the ground)
            if floor(was * 2) ~= floor(m.p * 2) then dust(1, z, true); end
            m.f = set[floor((m.p % 1) * #set) + 1];
        end
    elseif m.t >= m.d then begin(); end
    for i = #puffs, 1, -1 do local q = puffs[i]; q.t = q.t + dt; if q.t > 0.7 then table.remove(puffs, i); else q.x = q.x + q.v * dt; end end
end
local function small(dl, t, i, x, y, r, a, wide)                     -- (one of the little pictures, in the middle of x, y)
    local u, v = BIT_X + (i - 1) % 3 * BIT, floor((i - 1) / 3) * BIT;
    wide = wide or 1;
    local u0, u1 = (u + e) / 2048, (u + BIT - e) / 2048;
    if wide < 0 then u0, u1, wide = u1, u0, -wide; end
    DL.I(dl, t.ptr, x - r * wide, y - r, x + r * wide, y + r, u0, (v + e) / 1024, u1, (v + BIT - e) / 1024, U4(1, 1, 1, a));
end
-- The place -> true: drawn (false: the plain dark screen instead)
function A.scene(dl, W, H, k, f, st)
    if not A.on() then return false; end
    local id = OMNI_THEME.id;
    T, F = WHO[id] or WHO.omni, (ART[id] or ART.omni).F;
    A.cards = T.cards;
    local sheet, place = E.tex(SHEET), E.tex(PLACE);
    if not sheet or not place then return false; end
    local now = os.clock();
    S = max(W / IW, H / IH);
    X0, Y0 = (W - IW * S) / 2, (H - IH * S) * 0.6;
    if not m or m.t0 ~= st.t0 or m.who ~= T then                     -- (away again)
        puffs = {};
        local r = T.spots[1];
        m = { t0 = st.t0, who = T, x = (r[1] + r[2]) / 2, z = 0.5, dir = 1, p = 0, said = (st.nt or 0) + (st.ni or 0), at = now, t = 0, q = {}, i = 0, up = 0 };
        if st.nt == nil and st.ni == nil then m.said = 0; end
        if T.enter then m.x = -0.08; add(m.q, 'RUN'); else add(m.q, T.start); end   -- (she comes running in; he drops from above; she grows out of a lotus)
        begin();
        if T.enter then m.tx, m.dir = r[2], 1; end
    end
    local dt = max(0, min(0.05, now - m.at));
    m.at = now;
    step(dt, (st.nt or 0) + (st.ni or 0));
    local see = max(0, min(90, tonumber(E.cfg().omni_afk_see) or 50)) / 100;   -- (how much of the game shows through the sky and the mist)
    local front = see > 0 and E.tex(FRONT) or nil;
    if not front then see = 0; end
    if see == 0 then DL.RF(dl, 0, 0, W, H, U4(0.026, 0.059, 0.112, f), 0); end
    DL.I(dl, place.ptr, floor(X0), floor(Y0), floor(X0 + IW * S + 1), floor(Y0 + IH * S + 1), 0, 0, 1, 1, U4(1, 1, 1, f * (1 - see)));
    if front then DL.I(dl, front.ptr, floor(X0), floor(Y0), floor(X0 + IW * S + 1), floor(Y0 + IH * S + 1), 0, 0, 1, 1, U4(1, 1, 1, f)); end
    local c = id == 'dark' and { 0.55, 1, 0.15 } or id == 'pearl' and { 1, 0.80, 0.35 } or { 1, 0.48, 0.06 };
    for i = 1, 14 do                                                 -- (sparks over the ground)
        local x = PX((i * 0.6180339 + 0.018 * sin(now * 0.31 + i * 2.1)) % 1);
        local y = PY((T.soft and 0.62 or 0.40) + (T.soft and 0.30 or 0.46) * (i * 0.3819 % 1) + 0.022 * sin(now * 0.47 + i * 1.3));
        local a = max(0, sin(now * (0.55 + i % 4 * 0.13) + i * 1.9)) * f;
        if a > 0.02 then
            DL.CF(dl, x, y, 9 * S, YUI_U4K(c[1], c[2], c[3], 0.10 * a), 16); DL.CF(dl, x, y, 5 * S, YUI_U4K(c[1], c[2], c[3], 0.22 * a), 14); DL.CF(dl, x, y, 2.2 * S, YUI_U4K(0.5 + c[1] / 2, 0.5 + c[2] / 2, 0.5 + c[3] / 2, 0.95 * a), 10);
        end
    end
    return true;
end
local function falling(dl, t, now, f)                                -- (leaves off the tree, petals)
    if T.leap then return; end
    for i = 1, 7 do
        local life = 9 + i % 4 * 1.7;
        local u = (now / life + i * 0.37) % 1;
        local x = (T.soft and 0.05 or 0.08) + (i * 0.6180339 % 1) * (T.soft and 0.50 or 0.70) + u * 0.20 + 0.014 * sin(now * 1.3 + i * 2);
        local y = 0.06 + (i % 3) * 0.06 + u * 0.72;
        local a = min(1, u * 9, (1 - u) * 7) * f;
        local w = cos(now * 2.1 + i);
        small(dl, t, i % 6 + 1, PX(x), PY(y), (9 + i % 3 * 2) * S, a, max(0.25, math.abs(w)) * (w < 0 and -1 or 1));
    end
end
local function figure(dl, t, n, cx, gy, tall, up, a, sq)            -- (one picture, standing on its ground)
    local q = F[n];
    if not q or a <= 0.004 then return; end
    local s = tall / (ART[OMNI_THEME.id] or ART.omni).H * (T.small and T.small[n:sub(1, 1)] or 1);
    local ax, u0, u1 = q[5], (q[1] + e) / 2048, (q[1] + q[3] - e) / 2048;
    if m.dir < 0 then ax, u0, u1 = q[3] - q[5], u1, u0; end
    local x, y = cx - ax * s, gy - q[6] * s * sq - up * tall;
    DL.I(dl, t.ptr, x, y, x + q[3] * s, y + q[4] * s * sq, u0, (q[2] + e) / 1024, u1, (q[2] + q[4] - e) / 1024, U4(1, 1, 1, a));
end
-- The clock and the rest, then who lives there in front of it all
function A.front(dl, W, H, f, time, ampm, vana, zone, away)
    local t = E.tex(SHEET);
    local px = 50 * S;
    local h, mn = time:match('^(%d+:)(%d+)$');
    if not h then h, mn = time, ''; end
    local a, b = O.width('omnihead', px, h), O.width('omnihead', px, mn);
    local c = ampm and O.width('omnihead', px * 0.5, ampm) + 7 * S or 0;
    local x, y = floor(W / 2 - (a + b + c) / 2), floor(PY(T.clock));
    if T.soft and (tonumber(E.cfg().omni_afk_see) or 50) > 0 then   -- (a soft dark ground for them, so they read over a bright place)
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
    local gy, z = ground(m.z);
    local cx = PX(m.x);
    local up = m.up or 0;
    if m.hop then                                                    -- (two jumps for joy)
        local u = (now - m.hop) / 0.42;
        if u >= 2 then m.hop = nil; elseif not T.leap then up = up + math.abs(sin(u * math.pi)) * 0.20; end
    end
    if T.shade and m.f ~= 'a1' or T.shade and not T.leap then
        local r = z * 0.24 * (1 - 0.35 * min(1, up * 2));
        for q = 1, 3 do local w = r * (1.12 - q * 0.17); DL.RF(dl, cx - w, gy - z * 0.022 * w / r, cx + w, gy + z * 0.022 * w / r, U4(0, 0, 0, 0.22 * f), z * 0.022); end
    end
    for _, q in ipairs(puffs) do
        local u = q.t / 0.7;
        local py = ground(q.z);
        local rr = q.r * (0.55 + 0.75 * u);
        small(dl, t, q.k, PX(q.x), py - rr * 0.55 - z * 0.05 * u, rr, 0.75 * (1 - u) * f);
    end
    local sq = not m.go and (m.d or 0) > 0.7 and 1 + 0.010 * sin(now * 3) or 1;   -- (breathing)
    local u = not m.go and m.prev and m.prev ~= m.f and (m.d or 0) >= 0.45 and m.t / 0.14 or 1;   -- (one picture melts into the next)
    if u < 1 then figure(dl, t, m.prev, cx, gy, z, up, f * (1 - u * u), 1); end
    figure(dl, t, m.f, cx, gy, z, up, f * min(1, 0.25 + u), sq);
    if T.leap and not m.go and m.f and (m.f:sub(1, 1) == 'b' or m.f == 'c7') then   -- (his music)
        for q = 0, 2 do
            local v = (now * 0.42 + q / 3) % 1;
            local side = q % 2 == 0 and 1 or -1;
            small(dl, t, 12, cx + side * z * (0.36 + 0.22 * v) + z * 0.04 * sin(v * 8 + q), gy - z * (0.62 + 0.55 * v), z * (0.07 + 0.03 * v), min(1, v * 6, (1 - v) * 3) * f);
        end
    end
end
function A.me() return m, T, F; end                                  -- (for the tests)
A.WHO = WHO;
function A.init(env, obj)
    E, O = env, obj; DL, U4 = E.DL, E.U4;
    ART = assert(loadfile(E.root .. '/omniafk_art.lua'))();
end
return A;
