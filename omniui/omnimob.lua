-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnimob.lua : the monster card. Part of OmniUI, under its license: GPL-3.0; see LICENSE and NOTICE.
-- Out of a fight, a monster you target gets a card: its level, health, how it behaves and what it drops. What it drops comes
-- from CatsEyeXI's public pages (catseyexi.com), asked once for each monster and kept in this addon's own mobcache folder.
local R = {};
local E, O, H, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
R.DEFAULTS = { omni_mob = true, chk_color = true, mobc_size = 1.0, mobc_rows = 6, mobc_drops = true, mobc_fight = false };
local WH, GREY, SOFT, GOLD = { 1, 1, 1 }, { 0.70, 0.72, 0.78 }, { 0.90, 0.92, 0.96 }, { 1, 0.82, 0.36 };
local RED, REDD, GRN = { 0.93, 0.27, 0.25 }, { 0.52, 0.08, 0.09 }, { 0.47, 0.86, 0.50 };
local SITE = 'https://catseyexi.com';

------------------------------------------------------------------ how hard it is for you, as /check would say it
-- levels over yours at which it turns Easy, Decent, Even, Tough, Very Tough, Incredibly Tough; a line for every five of your levels
local STEP = { { -6, -2, 0, 1, 5, 6 }, { -8, -2, 0, 1, 5, 6 }, { -9, -2, 0, 1, 5, 6 }, { -9, -2, 0, 1, 5, 6 }, { -10, -2, 0, 1, 5, 6 }, { -10, -2, 0, 1, 5, 6 }, { -11, -3, 0, 1, 5, 5 },
    { -12, -3, 0, 1, 5, 5 }, { -13, -4, 0, 1, 5, 5 }, { -14, -4, 0, 1, 6, 6 }, { -15, -5, 0, 1, 6, 7 }, { -16, -5, 0, 1, 7, 8 }, { -17, -6, 0, 1, 7, 8 }, { -18, -6, 0, 1, 7, 8 }, { -20, -7, 0, 1, 7, 8 } };
local HARD = { [0] = { 'Too weak', { 0.66, 0.70, 0.78 } }, { 'Easy prey', { 0.45, 0.70, 1.0 } }, { 'Decent', { 0.47, 0.86, 0.50 } }, { 'Even match', { 1, 1, 1 } }, { 'Tough', { 1, 0.82, 0.36 } },
    { 'Very tough', { 1, 0.62, 0.18 } }, { 'Incredibly tough', { 1, 0.40, 0.38 } } };
function R.hard(mine, its)
    if not mine or mine < 1 or not its then return nil end
    local s, n = STEP[min(#STEP, floor((mine - 1) / 5) + 1)], 0;
    for i, d in ipairs(s) do if its - mine >= d then n = i; end end
    return n;
end

------------------------------------------------------------------ what the site knows about it
local mem, busy, wait_, dirty, seen = {}, {}, {}, {}, {};            -- (id -> the shaped answer, or { none = true })
local out, hold = 0, 0;
local function num(v) return tonumber(v); end
local function tidy(s) s = tostring(s or ''):gsub('_', ' '); return s; end
local function zone_of(id) return floor(id / 4096) % 4096; end
local function item_name(id, other)
    local n = nil;
    pcall(function() n = vana.gamedata.items[id].name; end);
    if not n or n == '' then pcall(function() n = E.C.loot_name(id); end); end
    if n and n ~= '' then return n; end
    other = tidy(other);
    return other ~= '' and (other:sub(1, 1):upper() .. other:sub(2)) or ('Item ' .. id);
end
function R.shape(j)                                                  -- (the site's answer -> what the card draws. Its rates are in thousandths)
    local m = { at = os.time(), name = tidy(j.name), lo = num(j.minLevel), hi = num(j.maxLevel), hp = num(j.HP), respawn = num(j.respawntime), pool = num(j.poolid),
                aggro = j.aggro == true, link = j.link == true, truly = j.trueDetection == true, senses = {}, drops = {}, groups = {}, steal = {}, despoil = {} };
    if m.lo and m.hi and m.lo > m.hi then m.lo, m.hi = m.hi, m.lo; end
    pcall(function()
        local f = vana.gamedata.monster_families[num(j.family)];
        for _, n in ipairs({ f.super_family, f.server_name, f.name }) do if type(n) == 'string' and n:match('%a') then m.family = tidy(n); break; end end
    end);
    local d, bits = type(j.detect) == 'table' and j.detect or {}, num(j.detects) or 0;
    for _, s in ipairs({ { 'sight', 1, 'sight' }, { 'sound', 2, 'sound' }, { 'lowHP', 4, 'low HP' }, { 'magic', 32, 'magic' }, { 'weaponskill', 64, 'weapon skills' }, { 'jobAbility', 128, 'abilities' }, { 'scent', 256, 'scent' } }) do
        if d[s[1]] == true or floor(bits / s[2]) % 2 == 1 then m.senses[#m.senses + 1] = s[3]; end
    end
    local by = {};
    for _, q in ipairs(type(j.drops) == 'table' and j.drops or {}) do
        local id, kind, rate = num(q.itemid) or 0, num(q.dropType) or 0, num(q.rate) or 0;
        if kind == 1 then                                            -- (one of a group: the group's chance, shared out by weight; "nothing" has a share too)
            local gid = num(q.groupId) or 0;
            local g = by[gid];
            if not g then g = { rate = (num(q.groupRate) or 0) / 10, sum = 0 }; by[gid] = g; m.groups[#m.groups + 1] = g; end
            g.sum = g.sum + rate;
            if id > 0 then g[#g + 1] = { id = id, name = item_name(id, q.name), w = rate }; end
        elseif id > 0 then
            local t = kind == 2 and m.steal or kind == 4 and m.despoil or m.drops;
            t[#t + 1] = { id = id, name = item_name(id, q.name), rate = rate / 10 };
        end
    end
    local function most(a, b) return a.rate > b.rate; end
    m.count = #m.drops;
    for _, g in ipairs(m.groups) do for _, it in ipairs(g) do it.rate = g.rate * it.w / max(1, g.sum); end table.sort(g, most); m.count = m.count + #g; end
    table.sort(m.drops, most);
    local c = j.spawnConditions;
    if type(c) == 'table' then
        m.nm = { chance = num(c.chance), from = {} };
        if type(c.cooldown) == 'table' then m.nm.lo, m.nm.hi = num(c.cooldown.min), num(c.cooldown.max); end
        local had = {};
        for _, p in ipairs(type(c.placeholders) == 'table' and c.placeholders or {}) do local n = tidy(p.name); if n ~= '' and not had[n] then had[n] = true; m.nm.from[#m.nm.from + 1] = n; end end
    elseif type(j.dynamic) == 'table' and j.dynamic.nm == true then m.nm = { from = {} }; end
    return m;
end
local function file_of(z) return E.root .. '/mobcache/' .. z .. '.json'; end
local function load_zone(z)
    if seen[z] then return; end
    seen[z] = true;
    pcall(function()
        local f = io.open(file_of(z), 'rb');
        if not f then return; end
        local s = f:read('*a'); f:close();
        for id, m in pairs(vana.json.decode(s) or {}) do if type(m) == 'table' and mem[tonumber(id)] == nil then mem[tonumber(id)] = m; end end
    end);
end
local saved = 0;
function R.save(now_)
    if not next(dirty) or (not now_ and os.clock() - saved < 15) then return; end
    saved = os.clock();
    pcall(function() if not ashita.fs.exists(E.root .. '/mobcache') then ashita.fs.create_directory(E.root .. '/mobcache'); end end);
    for z in pairs(dirty) do
        pcall(function()
            local t = {};
            for id, m in pairs(mem) do if zone_of(id) == z then t[tostring(id)] = m; end end
            local s = vana.json.encode(t);
            local f = s and io.open(file_of(z), 'wb');
            if f then f:write(s); f:close(); end
        end);
    end
    dirty = {};
end
local function keep(id, m) mem[id] = m; dirty[zone_of(id)] = true; end
function R.get(id, name, camp)                                       -- (-> the monster, or nil and 'asking', 'none' or 'fail')
    load_zone(zone_of(id));
    local m, now = mem[id], os.time();
    if m and camp and name and m.for_ ~= name then m = nil; end      -- (one the server makes as it goes: its number may have been another's)
    local old = m and now - (m.at or 0) > (m.none and (camp and 3600 or 86400) or 3 * 86400);
    if (not m or old) and not busy[id] and out < 3 and now >= hold and now >= (wait_[id] or 0) then
        busy[id], out = true, out + 1;
        local function done(fail) busy[id] = nil; out = max(0, out - 1); if fail then wait_[id] = os.time() + 20; end end
        local ok = pcall(vana.http.get, SITE .. '/api/mob/spawn/' .. id, { timeout = 10, max_time = 20, headers = { Accept = 'application/json' } }, function(res, err)
            if err or not res then return done(true); end
            if res.status == 404 then keep(id, { at = os.time(), none = true, for_ = name }); return done(); end
            if res.status == 429 then hold = os.time() + 60; return done(true); end
            local okj, j = pcall(function() return res:json(); end);
            if not okj or type(j) ~= 'table' or j.mobid == nil then return done(true); end
            local oks, s = pcall(R.shape, j);
            if not oks then return done(true); end
            s.for_ = name;
            keep(id, s); done();
        end);
        if not ok then done(true); end
    end
    if m and m.none then return nil, 'none'; end
    if m then return m; end
    return nil, busy[id] and 'asking' or 'fail';
end

------------------------------------------------------------------ the card
local SAMPLE = { name = 'Sprinkler', family = 'Magic Pot', lo = 73, hi = 76, aggro = true, senses = { 'magic' }, respawn = 300, count = 9, pool = nil,
    drops = { { id = 1, name = 'Magic Pot Shard', rate = 15 }, { id = 1, name = 'Mercury', rate = 10 }, { id = 1, name = 'Rdm. Testimony', rate = 10 }, { id = 1, name = "Ru'Aun Coffer Key", rate = 5 } },
    groups = { { rate = 5, { id = 1, name = 'Thunder III', rate = 1.8 }, { id = 1, name = 'Shell IV', rate = 1 } } }, steal = {}, despoil = { { id = 1, name = 'Magic Pot Shard' } } };
R.SAMPLE = SAMPLE;
local hps, checked, st = {}, {}, { id = nil, all = false, shut = nil };
local function rate_word(r) if r >= 10 then return floor(r + 0.5) .. '%'; elseif r >= 0.1 then local s = ('%.1f'):format(r):gsub('%.0$', ''); return s .. '%'; elseif r > 0 then return '<0.1%'; end return '0%'; end
local function rate_col(r) if r >= 10 then return GRN; elseif r >= 5 then return { 0.45, 0.70, 1.0 }; elseif r >= 1 then return { 0.80, 0.62, 1.0 }; end return GOLD; end
local function span(s)
    if s < 90 then return floor(s + 0.5) .. 's'; elseif s < 5400 then return floor(s / 60 + 0.5) .. 'm'; elseif s < 129600 then local t = ('%.1f'):format(s / 3600):gsub('%.0$', ''); return t .. 'h'; end
    return floor(s / 86400 + 0.5) .. 'd';
end
local function join(t) if #t < 2 then return t[1] or ''; end return table.concat(t, ', ', 1, #t - 1) .. ' and ' .. t[#t]; end
local function target()
    local ok, t = pcall(vana.game.target);
    if not ok or type(t) ~= 'table' or not t.active or (t.index or 0) == 0 then return nil; end
    local e = vana.game.entity(t.index);
    if type(e) ~= 'table' or not e.id or floor((e.spawn_flags or 0) / 16) % 2 == 0 then return nil; end
    return e, t.index;
end
local function most_hp(e)
    if e.hp_max and e.hp_max_source ~= 'estimate' then hps[e.id] = { at = os.clock(), v = e.hp_max }; return e.hp_max; end
    local h = hps[e.id];
    if vana.game.request_max_hp and (not h or os.clock() - h.at > 120) then
        hps[e.id] = { at = os.clock(), v = h and h.v };
        pcall(vana.game.request_max_hp, e.id, function(a) a = a and a[1]; if a and a.status == 'ok' and a.hp_max then hps[e.id] = { at = os.clock(), v = a.hp_max }; end end);
    end
    return h and h.v;
end
local function here()                                                -- (only CatsEyeXI: the site is its own)
    if R.cexi == nil then local ok, s = pcall(vana.game.server); if ok and type(s) == 'table' and s.name then R.cexi = s.name == 'CatsEyeXI'; end end
    return R.cexi == true and vana.http ~= nil;
end
function R.frame()
    if cfg().omni_mob == false or not (vana and vana.game and vana.game.target) then return; end
    local edit = E.editing();
    local e, idx, m, why = nil, nil, nil, nil;
    local mine, status = nil, 0;
    pcall(function() local _, _, _, lv, _, _, s = vana.game.self(); mine, status = tonumber(lv), tonumber(s) or 0; end);
    if not edit then
        if not here() or status == 4 or (cfg().mobc_fight ~= true and (status == 1 or status == 3)) then return; end
        e, idx = target();
        if not e then st.id, st.shut = nil, nil; return; end
        if e.id ~= st.id then st.id, st.all, st.shut = e.id, false, nil; end
        if st.shut then return; end
        m, why = R.get(e.id, e.name, (idx or 0) >= 0x700);
    else e, m, mine = { id = 0, name = 'Sprinkler', hpp = 100 }, SAMPLE, 75; end
    if not edit and cfg().mobc_alone ~= true and os.clock() - (st.look or -99) > 5 then   -- (one card, not two: VanaMaps' own is switched off, once. /bes on has it back)
        st.look = os.clock();
        pcall(function()
            for _, a in ipairs(vana.addons.loaded() or {}) do
                if tostring(a.name):lower() == 'vanamaps' then
                    AshitaCore:GetChatManager():QueueCommand(1, '/bes off');
                    cfg().mobc_alone = true; E.save();
                    break;
                end
            end
        end);
    end
    local T = O.hud.tools;
    local k = (tonumber(cfg().scale) or 1) * max(0.5, min(2.5, tonumber(cfg().mobc_size) or 1));
    local W, P = floor(330 * k), floor(13 * k);
    T.window('OmniUI Monster##omni_mob', 'mobc_x', 'mobc_y', W, floor((st.h or 300) * k), function(SW, SH) return SW - W - 24 * k, SH * 0.39; end, function(dl, x, y)
        local lite, deep = O.job();
        local HH = floor((st.h or 300) * k);
        T.shadow(dl, x, y, W, HH);
        T.ground(dl, x, y, W, HH, 0.97, k);
        local L, X = x + P, x + W - P;
        local yy = y + floor(9 * k);
        -- its name, its level
        if T.tag(dl, 'mobx', X - 20 * k, yy + 2 * k, 20 * k, 20 * k, 'x', k) and not edit then st.shut = true; end
        local c = checked[e.id];
        local lo, hi = m and m.lo, m and m.hi;
        if c and c.level then lo, hi = c.level, c.level; end
        local hot, d2 = R.hard(mine, lo), R.hard(mine, hi);
        local rx = X - 28 * k;
        if c and c.itg then rx = rx - O.words(dl, 'omnihead', 22 * k, 'LV ??', rx, yy + 1 * k, HARD[6][2], 1, 1) - 10 * k;
        elseif hi then rx = rx - O.words(dl, 'omnihead', 22 * k, 'LV ' .. ((lo and lo ~= hi) and (lo .. '-' .. hi) or hi), rx, yy + 1 * k, (m and m.nm) and GOLD or d2 and HARD[d2][2] or WH, 1, 1) - 10 * k; end
        T.two(dl, 27 * k, (m and m.name ~= '' and m.name) or tidy(e.name), L, yy - 1 * k, lite, 1, rx - L);
        yy = yy + floor(31 * k);
        -- its health
        local pc = max(0, min(100, tonumber(e.hpp) or 0));
        local mhp = edit and 4253 or most_hp(e);
        T.shadow(dl, L, yy, X - L, 18 * k);
        T.bar(dl, L, yy, X - L, floor(18 * k), pc / 100, REDD, RED);
        O.words(dl, 'omni', 12 * k, mhp and ('%d / %d'):format(floor(mhp * pc / 100 + 0.5), mhp) or (m and m.hp and m.hp > 0) and ('about ' .. m.hp) or '', L + 6 * k, yy + 2 * k, WH, 1, 0);
        O.words(dl, 'omni', 12 * k, pc .. '%', X - 6 * k, yy + 2 * k, WH, 1, 1);
        yy = yy + floor(26 * k);
        local mx, my = imgui.GetMousePos();
        local tip = nil;
        local function over(a, b, w, h) return mx >= a and mx < a + w and my >= b and my < b + h; end
        -- how it behaves
        local ch, cx = floor(20 * k), L;
        local function chip(word, col, about)
            local w = floor(O.width('omni', 11.5 * k, word) + 14 * k);
            if cx > L and cx + w > X then cx, yy = L, yy + ch + floor(5 * k); end
            DL.RF(dl, cx, yy, cx + w, yy + ch, U4(col[1] * 0.28, col[2] * 0.28, col[3] * 0.28, 0.92), 0);
            DL.RF(dl, cx, yy, cx + floor(3 * k), yy + ch, U4(col[1], col[2], col[3], 1), 0);
            DL.R(dl, cx, yy, cx + w, yy + ch, U4(0, 0, 0, 1), 0, 0, 1);
            O.words(dl, 'omni', 11.5 * k, word, cx + 8 * k, yy + 2.5 * k, WH, 1, 0);
            if over(cx, yy, w, ch) then tip = about; end
            cx = cx + w + floor(5 * k);
        end
        if d2 then chip((hot and hot ~= d2) and (HARD[hot][1] .. ' to ' .. HARD[d2][1]:lower()) or HARD[d2][1], HARD[d2][2], 'How it checks at your level, ' .. mine .. '.'); end
        if m then
            if m.family then chip(m.family, { 0.45, 0.70, 0.95 }, 'What kind of monster it is.'); end
            if m.aggro and d2 == 0 then chip("Won't attack you", GREY, 'It is too weak for you to bother it, unless you rest.');
            elseif m.aggro then chip('Aggressive', RED, 'It attacks on sight of you.' .. (#m.senses > 0 and (' It notices you by ' .. join(m.senses) .. '.') or ''));
            else chip('Calm', GRN, 'It leaves you alone unless you attack it.'); end
            if m.link then chip('Links', GOLD, 'Others of its kind nearby join in.'); end
            if m.truly then chip('True sight', { 0.80, 0.62, 1.0 }, 'It notices you through Sneak and Invisible.'); end
            if not m.nm and (m.respawn or 0) > 0 then chip('Back in ' .. span(m.respawn), GREY, 'How long after it dies it comes back.'); end
        end
        yy = yy + ch + floor(9 * k);
        local function head(a, b, n)
            local w = O.words(dl, 'omnihead', 19 * k, a, L, yy, WH, 1, 0);
            w = w + O.words(dl, 'omnihead', 19 * k, b, L + w, yy, lite, 1, 0);
            if n then w = w + 8 * k + O.words(dl, 'omni', 12 * k, tostring(n), L + w + 8 * k, yy + 4 * k, SOFT, 1, 0); end
            DL.RF(dl, L + w + 9 * k, yy + 11 * k, X, yy + 11 * k + 1, U4(lite[1], lite[2], lite[3], 0.45), 0);
            yy = yy + floor(26 * k);
        end
        if not m then
            local s = why == 'none' and 'Nothing is known about this one yet.' or why == 'asking' and 'Looking it up...' or "Can't reach catseyexi.com. Trying again soon.";
            O.words(dl, 'omni', 13 * k, s, L, yy, SOFT, 1, 0, X - L);
            yy = yy + floor(24 * k);
        else
            if m.nm then
                head('NOTORIOUS ', 'MONSTER');
                local function line(a, b) O.words(dl, 'omni', 12.5 * k, a, L, yy, GOLD, 1, 0); O.words(dl, 'omni', 12.5 * k, b, L + 84 * k, yy, WH, 1, 0, X - L - 84 * k); yy = yy + floor(19 * k); end
                if #m.nm.from > 0 then line('Pops from', join(m.nm.from)); end
                if m.nm.chance then line('Chance', rate_word(m.nm.chance) .. ' each time one dies'); end
                if (m.nm.lo or 0) >= 60 or (m.nm.hi or 0) >= 60 then local a, b = span(m.nm.lo or m.nm.hi), span(m.nm.hi or m.nm.lo); line('Wait', (a == b and a or (a .. ' to ' .. b)) .. ' after it dies'); end
                if #m.nm.from == 0 and not m.nm.chance then line('Pops', 'by its own conditions'); end
                yy = yy + floor(6 * k);
            end
            if cfg().mobc_drops ~= false then
                head('DR', 'OPS', m.count > 0 and m.count or nil);
                local lim = st.all and 999 or max(1, floor(tonumber(cfg().mobc_rows) or 6));
                local n, rest = 0, 0;
                local rh, z = floor(29 * k), floor(24 * k);
                local function row(it, dx)
                    if n >= lim then rest = rest + 1; return; end
                    n = n + 1;
                    local a = L + dx;
                    if over(a, yy, X - a, rh) then
                        DL.RF(dl, a - 3 * k, yy - 1, X + 3 * k, yy + rh - 2, U4(lite[1], lite[2], lite[3], 0.16), 0);
                        tip = it.name .. '\n' .. rate_word(it.rate) .. ' chance, before Treasure Hunter';
                    end
                    local p, q = U4(0.075, 0.215, 0.340, 1), U4(0.035, 0.085, 0.165, 1);
                    DL.RFM(dl, a, yy, a + z, yy + z, p, p, q, q);
                    local t = E.item_icon(it.id);
                    if t then DL.I(dl, t.ptr, a + 1, yy + 1, a + z - 1, yy + z - 1, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
                    DL.R(dl, a, yy, a + z, yy + z, U4(0, 0, 0, 1), 0, 0, 1);
                    local col = rate_col(it.rate);
                    local w = O.words(dl, 'omni', 13 * k, rate_word(it.rate), X, yy + 2 * k, col, 1, 1);
                    local nx = a + z + 9 * k;
                    O.words(dl, 'omni', 13 * k, it.name, nx, yy + 2 * k, WH, 1, 0, X - w - 8 * k - nx);
                    DL.RF(dl, nx, yy + 20 * k, X, yy + 23 * k, U4(0.033, 0.076, 0.144, 1), 0);
                    DL.RF(dl, nx, yy + 20 * k, nx + (X - nx) * math.sqrt(max(0, min(1, it.rate / 100))), yy + 23 * k, U4(deep[1], deep[2], deep[3], 1), 0);
                    yy = yy + rh;
                end
                for _, it in ipairs(m.drops) do row(it, 0); end
                for _, g in ipairs(m.groups) do
                    if #g > 0 and n < lim then
                        O.words(dl, 'omni', 11.5 * k, 'One of these, ' .. rate_word(g.rate), L + 12 * k, yy, GREY, 1, 0);
                        yy = yy + floor(19 * k);
                        local y0 = yy;
                        for _, it in ipairs(g) do row(it, 12 * k); end
                        DL.RF(dl, L + 2 * k, y0 - 12 * k, L + 4 * k, yy - 6 * k, U4(lite[1], lite[2], lite[3], 0.8), 0);
                    else rest = rest + #g; end
                end
                if m.count == 0 then O.words(dl, 'omni', 13 * k, 'Drops nothing.', L, yy, GREY, 1, 0); yy = yy + floor(22 * k); end
                for _, q in ipairs({ { 'Steal', m.steal }, { 'Despoil', m.despoil } }) do
                    if #q[2] > 0 then
                        local names = {}; for i, it in ipairs(q[2]) do names[i] = it.name; end
                        yy = yy + 2 * k;
                        O.words(dl, 'omni', 12.5 * k, q[1], L, yy, lite, 1, 0); O.words(dl, 'omni', 12.5 * k, table.concat(names, ', '), L + 62 * k, yy, WH, 1, 0, X - L - 62 * k);
                        yy = yy + floor(20 * k);
                    end
                end
                if rest > 0 or st.all then if T.tag(dl, 'mobmore', L, yy + 2 * k, X - L, 23 * k, st.all and 'Show fewer' or ('Show ' .. rest .. ' more'), 1.05 * k) and not edit then st.all = not st.all; end yy = yy + floor(31 * k); end
            end
            if m.pool then
                if T.tag(dl, 'mobsite', L, yy, 118 * k, 20 * k, 'Open its web page', 0.95 * k) then pcall(vana.system.open_url, SITE .. '/mob/' .. m.pool); end
                yy = yy + floor(24 * k);
            end
        end
        if tip and not edit and YUI_TIP then YUI_TIP(tip); end
        st.h = (yy - y + 8 * k) / k;                                 -- (as tall as what is on it, from the next frame)
        return W, floor(st.h * k);
    end);
    R.save();
end
------------------------------------------------------------------ /check, and a spell learned, in the chat: names blue, level and spell orange
local SEEMS = { [0x40] = 'too weak to be worthwhile', [0x41] = 'incredibly easy prey', [0x42] = 'easy prey', [0x43] = 'a decent challenge', [0x44] = 'an even match', [0x45] = 'tough', [0x46] = 'very tough', [0x47] = 'incredibly tough' };
local TRAIT = { [170] = 'high evasion, high defense', [171] = 'high evasion', [172] = 'high evasion, low defense', [173] = 'high defense', [175] = 'low defense', [176] = 'low evasion, high defense', [177] = 'low evasion', [178] = 'low evasion, low defense' };
local asked, HUE, hues = nil, {}, 0;
local function paint(s, c) return (s:gsub('%S+', function(w) return c .. w .. '\5'; end)); end   -- (word by word: a line that wraps keeps its colours)
local function keep(plain, seen) if hues > 200 then HUE, hues = {}, 0; end if not HUE[plain] then hues = hues + 1; end HUE[plain] = seen; end
function R.note_check(msg, index, level, kind, now)
    if cfg().chk_color == false or not (msg == 249 or (msg >= 170 and msg <= 178)) then return; end
    local name = nil; pcall(function() name = AshitaCore:GetMemoryManager():GetEntity():GetName(index); end);
    if type(name) ~= 'string' or name == '' then return; end
    local lv = msg ~= 249 and level > 0 and level < 200 and 'Lv ' .. level or 'Lv ?';
    local how = msg == 249 and 'is impossible to gauge' or 'seems ' .. (SEEMS[kind] or 'hard to judge');
    local trait = msg ~= 249 and TRAIT[msg] and '  (' .. TRAIT[msg] .. ')' or '';
    local plain = ('%s  %s  %s%s'):format(name, lv, how, trait);
    keep(plain, ('%s  %s  %s%s'):format(paint(name, '\4'), paint(lv, '\3'), how, trait));
    asked = { name = name:lower(), plain = plain, t = now };
end
function R.said(line)                                                -- (the game's own words for it, or the checker add-on's -> ours; '' : nothing more to say)
    local a = asked;
    if not a or os.clock() - a.t > 3 then asked = nil; return nil; end
    local low = line:lower();
    if a.done then
        if os.clock() - a.done < 0.5 and not low:find(a.name, 1, true) and (low:find('evasion', 1, true) or low:find('defense', 1, true)) and low:find('^%W*it ') then return ''; end
        if low:find('[checker]', 1, true) then return ''; end
        return nil;
    end
    if low:find(a.name, 1, true) and (low:find('seems', 1, true) or low:find('gauge', 1, true) or low:find('too weak', 1, true) or low:find('checker', 1, true)) then a.done = os.clock(); return a.plain; end
    return nil;
end
function R.hue(line)                                                 -- (a line of the chat with its colours, or as it is)
    if HUE[line] then return HUE[line]; end
    if cfg().chk_color == false then return line; end
    local who, what = line:match("^([%a][%w%s'%-]-) learns ([%w%s'%-:%.&]+)[!%.]$");
    if who and #who < 32 then return paint(who, '\4') .. ' learns ' .. paint(what, '\3') .. '!'; end
    return line;
end
function R.init(env, o)
    E, O, cfg, imgui, DL, U4 = env, o, env.cfg, env.imgui, env.DL, env.U4;
    env.EDIT.NAMES.mobc_x, env.EDIT.SIZE.mobc_x = 'Monster card', { 'mobc_size', 0.5, 2.5 };
    ashita.events.register('packet_in', 'omnimob_check', function(e)  -- (/check's answer: its exact level)
        if e.id ~= 0x029 or #(e.data or '') < 0x1A then return; end
        local function u(at, n) local v = 0; for i = n, 1, -1 do v = v * 256 + e.data:byte(at + i); end return v; end
        local msg, id = u(0x18, 2), u(0x08, 4);
        pcall(R.note_check, msg, u(0x16, 2), u(0x0C, 4), u(0x10, 4), os.clock());
        if msg >= 170 and msg <= 178 then checked[id] = { level = u(0x0C, 4) }; elseif msg == 249 then checked[id] = { itg = true }; end
    end);
    ashita.events.register('unload', 'omnimob_unload', function() R.save(true); end);
end
return R;
