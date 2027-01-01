-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnihud.lua : OmniUI's own pieces of the screen: you, TP, party, alliance, enemies, treasure and the compass. Made on
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui - and under its license: GPL-3.0 with the YunaUI
-- attribution term; see LICENSE and NOTICE. What they show is read by omniui.lua as before; this draws it.
local H = {};
local E, O, C, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil;
local floor, max, min, abs = math.floor, math.max, math.min, math.abs;
H.DEFAULTS = { omni_you = true, oy_size = 1.0, ot_size = 1.0, omni_party = true, op_buffs = true, omni_enemy = true, omni_loot = true,
    omni_burst = true, bu_who = 'me', bu_size = 1.0, bu_x = -1, bu_y = -1, upd_check = true, omni_afk = true, omni_afk_see = 50, omni_valor = true, vf_size = 1.0, corners = 'round', oy_thick = 1, ot_thick = 1, party_thick = 1, ally_thick = 1, enemy_thick = 1, target_thick = 1, sub_thick = 1, pet_thick = 1, timers_thick = 1, gms_x = -1, gms_y = -1, gmi_x = -1, gmi_y = -1, gmc_x = -1, gmc_y = -1, omni_compass = true, oc_size = 1.0, oc_look = 'camera', oc_party = true, oc_place = true, omni_map = true, ow_size = 1.0, ow_look = 'paint', ow_cone = true, oc_sign = 1, omni_fx = true, omni_target = true, omni_cast = true, omni_timers = true, omni_pet = true, omni_chain = true, sc_size = 1.0, sc_dark = 0.7, omni_gear = true, omni_letters = true, omni_effects = true, fx_size = 1.0, fx_cols = 16, omni_helpbar = false };
local WH, GREY, SOFT = { 1, 1, 1 }, { 0.82, 0.82, 0.85 }, { 0.93, 0.93, 0.95 };
local RED, REDD, GOLD, GOLDD = { 0.93, 0.27, 0.25 }, { 0.50, 0.07, 0.07 }, { 1.0, 0.88, 0.41 }, { 0.85, 0.45, 0.10 };
local BLUE, BLUED, BLACK = { 0.21, 0.64, 1.0 }, { 0.0, 0.25, 0.70 }, 4;
function H.on(k) return cfg ~= nil and cfg()[k] ~= false; end
local function clamp(v) return max(0, min(1, tonumber(v) or 0)); end
local function lower(s) return s:sub(1, 1):upper() .. s:sub(2); end
-- a colour bright enough for letters
local function ink(c)
    local y = c[1] * 0.30 + c[2] * 0.59 + c[3] * 0.11;
    if y >= 0.42 then return c; end
    local k = (0.42 - y) / (1 - y) * 1.15;
    return { c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k };
end
-- a solid bar, f full, dark end to light end; back: it fills from the right
local function bar(dl, x, y, w, h, f, deep, lite, a, back, black)
    a = a or 1;
    OMNI_ROUND.begin(x, y, x + w, y + h);
    DL.RF(dl, x, y, x + w, y + h, U4(deep[1] * 0.12 + 0.030, deep[2] * 0.12 + 0.075, deep[3] * 0.12 + 0.150, 0.86 * a), 0);
    f = clamp(f);
    if f > 0.002 then
        local fw = max(1, floor(w * f + 0.5));
        local x0 = back and (x + w - fw) or x;
        local p, q = U4(deep[1], deep[2], deep[3], a), U4(lite[1], lite[2], lite[3], a);
        if back then DL.RFM(dl, x0, y, x0 + fw, y + h, q, p, p, q); else DL.RFM(dl, x0, y, x0 + fw, y + h, p, q, q, p); end
        if black then DL.RF(dl, x + fw - 2, y, x + fw, y + h, U4(0.72, 0.72, 0.78, a), 0); end
        if h >= 9 then
            local t, z, s0, s1 = U4(1, 1, 1, 0.22 * a), U4(1, 1, 1, 0), U4(0, 0, 0, 0), U4(0, 0, 0, 0.28 * a);
            DL.RFM(dl, x0, y, x0 + fw, y + h * 0.4, t, t, z, z);
            DL.RFM(dl, x0, y + h * 0.5, x0 + fw, y + h, s0, s0, s1, s1);
        end
    end
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, a), 0, 0, 1);
    OMNI_ROUND.done();
end
local function shadow(dl, x, y, w, h, a) for i = 3, 1, -1 do DL.RF(dl, x - i, y - i + 2, x + w + i, y + h + i + 2, U4(0, 0, 0, 0.13 * (a or 1)), 0); end end
local function two(dl, px, s, x, y, c, a, room)                      -- (a name: its first half white, the rest in a colour)
    local n = floor(#s / 2);
    if s:find('[\128-\255]') then return O.words(dl, 'omni', px * 0.72, s, x, y + px * 0.12, WH, a, 0, room); end
    local w = O.words(dl, 'omnihead', px, s:sub(1, n), x, y, WH, a, 0, room);
    return w + O.words(dl, 'omnihead', px, s:sub(n + 1), x + w, y, c, a, 0, room and max(10, room - w) or nil);
end
local function job_icon(dl, j, x, y, z, a)
    local n = E.jobs[j or 0];
    local t = n and E.tex((z > 44 and 'jobs_64/' or z > 32 and 'jobs_48/' or 'jobs_32/') .. n:lower() .. '.png') or nil;
    if t then DL.I(dl, t.ptr, x, y, x + z, y + z, 0, 0, 1, 1, U4(1, 1, 1, a or 1)); end
end
local AWAY = {}; for _, q in ipairs({ 'loot', 'party', 'alliance', 'ally2', 'pet', 'timer', 'enemy', 'strip', 'fx', 'mobc' }) do AWAY[q .. '_x'] = true; end
-- a window of ours: fn draws in it and says how big it is
local function window(name, kx, ky, W, HH, home, fn, still)
    local cg = cfg();
    if (tonumber(cg[kx]) or -1) < 0 then local SW, SH = E.screen(); local x, y = home(SW, SH); cg[kx], cg[ky] = floor(max(0, x)), floor(max(0, y)); end
    if AWAY[kx] and not E.editing() and E.C.GM and E.C.GM.over then
        local ok, o = pcall(E.C.GM.over, cg[kx], cg[ky], W, HH);
        if ok and o then return; end                                 -- (a list of the game's is open right there: it comes first)
    end
    if not E.plain(name, kx, ky, still) then imgui.End(); imgui.PopStyleVar(2); return; end
    local clip = false;
    local ok, err = pcall(function()
        local dl = imgui.GetWindowDrawList();
        pcall(function() local w_, h_ = E.screen(); dl:PushClipRect({ 0, 0 }, { w_, h_ }, false); clip = true; end);
        local x, y = imgui.GetCursorScreenPos();
        local w2, h2 = fn(dl, x, y);
        W, HH = w2 or W, h2 or HH;
        imgui.SetCursorScreenPos({ x, y });
    end);
    if clip then pcall(function() imgui.GetWindowDrawList():PopClipRect(); end); end
    if not ok then E.err('omnihud ' .. kx, err); end
    imgui.Dummy({ W, HH });
    E.done(kx, ky);
end
local function size(key) return (tonumber(cfg().scale) or 1) * max(0.4, min(3, tonumber(cfg()[key]) or 1)); end
local function thick(key) return max(0.5, min(2, tonumber(cfg()[key]) or 1)); end   -- (how thick a piece's bars are, beside its size)
local function press(id, x, y, w, h)
    if E.editing() and not H.incard then return false, false; end    -- (the layout being edited: nothing over the piece, or it could not be taken hold of)
    imgui.SetCursorScreenPos({ x, y });
    local hit = imgui.InvisibleButton('##oh_' .. id, { w, h });
    local hov = imgui.IsItemHovered();
    if H.incard and O.pad and not H.nopad then                       -- (the controller: its ring, its press)
        local zone = id:find('^grp%d') and 'rail' or id:find('^sub%d') and 'tabs' or (id == 'p_x' or id == 'p_edit' or id == 'p_walk') and 'top' or nil;
        if O.pad.item(id, 'button', x, y, w, h, zone) then hit = true; end
        hov = hov or O.pad.on(id);
    end
    return hit, hov;
end
local function tag(dl, id, x, y, w, h, word, k, hot, off)            -- (a small button)
    local hit, hov = press(id, x, y, w, h);
    local lite, deep = O.job();
    if hot then local u = hov and 1.18 or 1; DL.RF(dl, x, y, x + w, y + h, U4(min(1, deep[1] * u), min(1, deep[2] * u), min(1, deep[3] * u), 0.95), 0);
    else local c = hov and 1.6 or 1; DL.RF(dl, x, y, x + w, y + h, U4(0.075 * c, 0.170 * c, 0.290 * c, 0.92), 0); end
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 0.85), 0, 0, 1);
    O.words(dl, 'omni', 12 * k, word, x + w / 2, y + h / 2 - 8 * k, off and GREY or WH, 1, 0.5, w - 4);
    return hit, hov;
end

local function ground(dl, x, y, w, h, a, k)                         -- (a card's ground: the paint's blue lit from above, orange corners)
    local p, q, r = U4(0.047, 0.180, 0.290, a), U4(0.040, 0.100, 0.188, a), U4(0.028, 0.068, 0.138, a);
    local ym = floor(y + h * 0.35);
    OMNI_ROUND.begin(x, y, x + w, y + h);
    DL.RFM(dl, x, y, x + w, ym, p, p, q, q); DL.RFM(dl, x, ym, x + w, y + h, q, q, r, r);
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 1), 0, 0, 1);
    OMNI_ROUND.done();
    local L, t, o = floor(max(8, 13 * k)), max(2, floor(2.4 * k)), U4(1, 0.50, 0.03, 1);
    OMNI_ROUND.corners(DL, dl, x, y, x + w, y + h, L, t, o);
end
H.tools = { window = window, tag = tag, ground = ground, shadow = function(...) return shadow(...); end, bar = function(...) return bar(...); end, two = function(...) return two(...); end };   -- (omnimob.lua's)

------------------------------------------------------------------ you: health, MP under it when your job has any
function H.you(member)
    local m = member(0);
    if not m or (m.name or '') == '' then return; end
    local k = size('oy_size');
    local mh, mm = 0, 0;
    pcall(function() local p = AshitaCore:GetMemoryManager():GetPlayer(); mh, mm = tonumber(p:GetHPMax()) or 0, tonumber(p:GetMPMax()) or 0; end);
    if mh > 0 then m.hpp = (m.hp or 0) / mh; end
    if E.editing() and mm == 0 then mm, m.mp, m.mpp = 100, 78, 0.78; end   -- (Edit Mode: the MP bar's place)
    local W, bh = floor(360 * k), floor(46 * k * thick('oy_thick'));
    window('OmniUI You##omni_you', 'oy_x', 'oy_y', W, floor(32 * k) + bh + floor(24 * k), function(SW, SH) return SW / 2 - 540 * k, SH * 0.60; end, function(dl, x, y)
        local lite, deep = O.job();
        local by = y + floor(32 * k);
        local low = clamp(m.hpp) < 0.25;
        shadow(dl, x, by, W, bh);
        bar(dl, x, by, W, bh, m.hpp, low and REDD or deep, low and RED or lite);
        two(dl, 34 * k, m.name, x + 7 * k, y + 4 * k, lite, 1, 235 * k);
        O.words(dl, 'omni', 40 * k, tostring(floor(clamp(m.hpp) * 100 + 0.5)), x + W - 7 * k, y - 3 * k, low and { 1, 0.6, 0.55 } or WH, 1, 1);
        O.words(dl, 'omni', 15 * k, (m.hp or 0) .. (mh > 0 and (' / ' .. mh) or ''), x + 9 * k, by + bh - 22 * k, WH, 1, 0);
        local js = (E.jobs[m.job or 0] or '?') .. ' ' .. (m.lvl or 0);
        if (m.sub or 0) > 0 and E.jobs[m.sub] then js = js .. ' / ' .. E.jobs[m.sub] .. ' ' .. (m.sublvl or 0); end
        O.words(dl, 'omni', 13 * k, js, x + 2 * k, by + bh + 5 * k, SOFT, 1, 0);
    end);
    -- TP, on its own: gold from 1000 on, a line at each thousand; your MP right under it when your job has any
    local t = size('ot_size');
    local tw = floor(300 * t);
    local tk = thick('ot_thick');
    local mph = (mm > 0) and floor(15 * t * max(0.8, tk)) or 0;
    window('OmniUI TP##omni_tp', 'ot_x', 'ot_y', tw, floor((28 + 16 * tk) * t) + (mph > 0 and mph + floor(3 * t) or 0), function(SW, SH) return SW / 2 - 150 * t, SH * 0.60 + 34 * t; end, function(dl, x, y)
        local tp = tonumber(m.tp) or 0;
        local by, h = y + floor(24 * t), floor(16 * t * tk);
        local ready = tp >= 1000;
        shadow(dl, x, by, tw, h);
        bar(dl, x, by, tw, h, tp / 3000, ready and GOLDD or { 0.30, 0.30, 0.34 }, ready and GOLD or { 0.62, 0.62, 0.68 });
        for i = 1, 2 do DL.RF(dl, x + floor(tw * i / 3), by, x + floor(tw * i / 3) + 1, by + h, U4(0, 0, 0, 0.8), 0); end
        if mph > 0 then
            local my = by + h + floor(3 * t);
            local dry = clamp(m.mpp) < 0.20;
            shadow(dl, x, my, tw, mph);
            bar(dl, x, my, tw, mph, m.mpp, BLUED, BLUE);
            O.words(dl, 'omni', 12.5 * t, 'MP ' .. (m.mp or 0), x + tw / 2, my + mph / 2 - 8 * t, dry and { 1, 0.70, 0.62 } or WH, 1, 0.5);
        end
        O.words(dl, 'omni', 28 * t, tostring(tp), x + tw / 2, y - 2 * t, ready and WH or GREY, 1, 0.5);
    end);
end

------------------------------------------------------------------ party: a small card each; alliance: tiles, three to a row
local function aim(i, m)                                             -- (a click on someone targets them)
    pcall(function()
        if i < 6 then AshitaCore:GetChatManager():QueueCommand(-1, '/target <p' .. i .. '>');
        else AshitaCore:GetChatManager():QueueCommand(-1, ('/target <a%d%d>'):format(floor(i / 6), i % 6)); end
    end);
end
function H.party(member, A)
    local list = {};
    for i = 0, 5 do local m = member(i); if m then list[#list + 1] = { m, i }; end end
    if #list == 0 then return; end
    local k = size('party_scale');
    local pb = floor(17 * k * thick('party_thick'));
    local W, step = floor(184 * k), floor(43 * k) + pb - floor(17 * k);
    window('OmniUI Party##omni_party', 'party_x', 'party_y', W, #list * step, function(SW, SH) return 40, SH * 0.36; end, function(dl, x, y)
        local left = x + W / 2 > (E.screen()) / 2;                   -- (on the right half of the screen: the buffs go to its left)
        for n, v in ipairs(list) do
            local m, i = v[1], v[2];
            local yy = y + (n - 1) * step;
            local lite, deep = O.jobcol(m.job);
            local away = not m.inzone;
            local a = away and 0.45 or (m.far and 0.62) or 1;
            local hit, hov = press('p' .. i, x, yy, W, step - 4);
            local dead = m.inzone and (m.hp or 0) == 0;
            local low = m.inzone and not dead and clamp(m.hpp) < 0.25;
            local bh = pb;
            local by = yy + floor(18 * k);
            shadow(dl, x, by, W, bh, a);
            job_icon(dl, m.job, x + 1 * k, yy - 2 * k, 21 * k, a);
            local pct = dead and 'KO' or tostring(floor(clamp(m.hpp) * 100 + 0.5));
            local pw = O.words(dl, 'omni', 15.5 * k, away and '' or pct, x + W - 2 * k, yy - 2 * k, (dead or low) and { 1, 0.5, 0.48 } or WH, a, 1);
            local nx = x + 26 * k;
            if m.aleader or m.leader then DL.CF(dl, nx + 3 * k, yy + 9 * k, 3 * k, U4(m.aleader and 1 or 1, m.aleader and 0.62 or 0.88, m.aleader and 0.18 or 0.45, a), 12); nx = nx + 9 * k; end
            two(dl, 18 * k, m.name or '?', nx, yy, ink(lite), a, x + W - pw - 8 * k - nx);
            if away then
                bar(dl, x, by, W, bh, 0, { 0.1, 0.2, 0.3 }, { 0.2, 0.3, 0.4 }, 0.8);
                local z = '';
                pcall(function() z = AshitaCore:GetResourceManager():GetString('zones.names', m.zone) or ''; end);
                O.words(dl, 'omni', 11.5 * k, z ~= '' and z or 'Other zone', x + 6 * k, by + 2 * k, SOFT, 0.85, 0, W - 10 * k);
            else
                bar(dl, x, by, W, bh, m.hpp, low and REDD or deep, low and RED or lite, a, false, m.job == BLACK);
                local mw, mh = floor((W - 12 * k) / 2), floor(7 * k);
                bar(dl, x + 5 * k, by + bh - 2, mw, mh, m.mpp, BLUED, BLUE, a);
                local ready = (m.tp or 0) >= 1000;
                bar(dl, x + W - 5 * k - mw, by + bh - 2, mw, mh, (m.tp or 0) / 3000, ready and GOLDD or { 0.30, 0.30, 0.34 }, ready and GOLD or { 0.62, 0.62, 0.68 }, a);
            end
            if (m.idx or 0) ~= 0 and m.idx == A.target then DL.R(dl, x - 3, yy - 4, x + W + 3, yy + step - 6 * k, U4(1, 0.62, 0.18, 1), 0, 0, 2);
            elseif hov then DL.R(dl, x - 3, yy - 4, x + W + 3, yy + step - 6 * k, U4(1, 1, 1, 0.5), 0, 0, 1); end
            if hit and not m.fake then aim(i, m); end
            if cfg().op_buffs ~= false and not m.fake and not away then
                local bz, bx = floor(17 * k), 0;
                local ok, bl = pcall(A.buffs, i);
                if ok and type(bl) == 'table' then
                    for q = 1, min(#bl, 14) do
                        local t = E.buff_icon(bl[q], bz);
                        if t then
                            local c, r = (q - 1) % 7, floor((q - 1) / 7);
                            local ix = left and (x - 8 * k - (c + 1) * (bz + 1)) or (x + W + 8 * k + c * (bz + 1));
                            DL.I(dl, t.ptr, ix, yy + r * (bz + 1), ix + bz, yy + r * (bz + 1) + bz, 0, 0, 1, 1, U4(1, 1, 1, a));
                        end
                    end
                end
            end
        end
    end);
end
function H.alliance(member, A)
    for g = 1, 2 do
        local first = A.first[g];
        local list, up = {}, 0;
        for i = first, first + 5 do local m = member(i); if m then list[#list + 1] = { m, i }; if (m.hp or 0) > 0 then up = up + 1; end end end
        if #list > 0 then
            local kx, ky = (g == 1) and 'alliance_x' or 'ally2_x', (g == 1) and 'alliance_y' or 'ally2_y';
            local k = size(g == 1 and 'ally1_scale' or 'ally2_scale');
            local tw, th, gp = floor(148 * k), floor(52 * k * max(0.85, thick('ally_thick'))), floor(6 * k);
            local W, HH = tw * 3 + gp * 2, floor(28 * k) + math.ceil(#list / 3) * (th + gp) - gp;
            window('OmniUI Alliance ' .. g .. '##omni_ally' .. g, kx, ky, W, HH, function(SW, SH) return 40, 40 + (g - 1) * (HH + 26 * k); end, function(dl, x, y)
                local tl = O.words(dl, 'omnihead', 24 * k, 'ALLI', x, y, WH, 1, 0);
                O.words(dl, 'omnihead', 24 * k, 'ANCE ' .. g, x + tl, y, (O.job()), 1, 0);
                O.words(dl, 'omni', 12.5 * k, up .. ' of ' .. #list .. ' up', x + W, y + 6 * k, SOFT, 1, 1);
                for n, v in ipairs(list) do
                    local m, i = v[1], v[2];
                    local tx, ty = x + ((n - 1) % 3) * (tw + gp), y + floor(28 * k) + floor((n - 1) / 3) * (th + gp);
                    local lite, deep = O.jobcol(m.job);
                    local away, dead = not m.inzone, m.inzone and (m.hp or 0) == 0;
                    local low = m.inzone and not dead and clamp(m.hpp) < 0.30;
                    local a = away and 0.45 or (m.far and 0.70) or 1;
                    local hit, hov = press('a' .. i, tx, ty, tw, th);
                    local mh = floor(6 * k);
                    shadow(dl, tx, ty, tw, th, a);
                    if dead then bar(dl, tx, ty, tw, th - mh, 0, { 0.7, 0.1, 0.1 }, RED, a);
                    else bar(dl, tx, ty, tw, th - mh, away and 1 or m.hpp, low and REDD or deep, low and RED or lite, a, false, m.job == BLACK); end
                    bar(dl, tx, ty + th - mh - 1, tw, mh + 1, away and 0 or m.mpp, BLUED, BLUE, a);
                    job_icon(dl, m.job, tx + 4 * k, ty + 8 * k, 30 * k, a);
                    O.words(dl, 'omnihead', 20 * k, m.name or '?', tx + 39 * k, ty + 6 * k, WH, a, 0, tw - 44 * k);
                    local s = away and 'Other zone' or dead and 'KO' or (clamp(m.hpp) < 0.995 and floor(clamp(m.hpp) * 100 + 0.5) .. '%' or '');
                    O.words(dl, 'omni', 12 * k, s, tx + 39 * k, ty + 26 * k, (dead or low) and { 1, 0.65, 0.62 } or WH, a, 0, tw - 44 * k);
                    if (m.idx or 0) ~= 0 and m.idx == A.target then DL.R(dl, tx, ty, tx + tw, ty + th, U4(1, 0.62, 0.18, 1), 0, 0, 3);
                    elseif low then DL.R(dl, tx, ty, tx + tw, ty + th, U4(1, 0.36, 0.34, 1), 0, 0, 2);
                    elseif hov then DL.R(dl, tx, ty, tx + tw, ty + th, U4(1, 1, 1, 0.6), 0, 0, 1); end
                    if hit and not m.fake then aim(i, m); end
                end
            end);
        end
    end
end

------------------------------------------------------------------ enemies: what your party is fighting
local function on_whom(sid)                                          -- (who it's attacking: 'me', a name, nil)
    local h = YUI_OMNI_HATE;
    local m = h and h.mobs and h.mobs[sid] or nil;
    if not m or not m.target or os.clock() - (m.target_t or -99) > 12 then return nil; end
    local e = m.list and m.list[m.target];
    if not e or not e.who then return nil; end
    return e.who.me and 'me' or e.who.name;
end
H.on_whom = on_whom;
function H.enemies(list, A)                                          -- (list: { idx, name, hp }, as omniui.lua found them)
    local most = max(1, floor(tonumber(cfg().enemy_max) or 8));
    local k = size('enemy_scale');
    local eb = floor(15 * k * thick('enemy_thick'));
    local W, step = floor(230 * k), floor(42 * k) + eb - floor(15 * k);
    local n = min(#list, most);
    window('OmniUI Enemies##omni_enemy', 'enemy_x', 'enemy_y', W, floor(28 * k) + n * step, function(SW, SH) return SW - W - 60, SH * 0.45; end, function(dl, x, y)
        local tl = O.words(dl, 'omnihead', 24 * k, 'ENE', x, y, WH, 1, 0);
        tl = tl + O.words(dl, 'omnihead', 24 * k, 'MIES', x + tl, y, (O.job()), 1, 0);
        O.words(dl, 'omni', 13 * k, tostring(#list), x + W, y + 6 * k, SOFT, 1, 1);
        for q = 1, n do
            local e = list[q];
            local yy = y + floor(28 * k) + (q - 1) * step;
            local hit, hov = press('e' .. e.idx, x, yy, W, step - 4);
            local by, bh = yy + floor(19 * k), eb;
            local sid = 0;
            pcall(function() if e.idx > 0 then sid = A.ent:GetServerId(e.idx) or 0; end end);
            local who = (e.idx > 0) and on_whom(sid) or (e.idx == -1 and 'me') or nil;
            shadow(dl, x, by, W, bh);
            bar(dl, x, by, W, bh, e.hp, REDD, RED);
            local pw = O.words(dl, 'omni', 14 * k, floor(e.hp * 100 + 0.5) .. '%', x + W, yy, WH, 1, 1);
            if who == 'me' then pw = pw + 8 * k + O.words(dl, 'omni', 11.5 * k, 'ON YOU', x + W - pw - 8 * k, yy + 2 * k, { 1, 0.55, 0.50 }, 1, 1);
            elseif who then pw = pw + 8 * k + O.words(dl, 'omni', 11.5 * k, who, x + W - pw - 8 * k, yy + 2 * k, GREY, 1, 1, 80 * k); end
            two(dl, 19 * k, e.name, x + 1, yy - 1, { 1, 0.62, 0.58 }, 1, W - pw - 8 * k);
            if e.idx == A.target then
                DL.R(dl, x - 3, by - 3, x + W + 3, by + bh + 3, U4(1, 0.62, 0.18, 1), 0, 0, 2);
                DL.TF(dl, x - 13 * k, by, x - 13 * k, by + bh, x - 5 * k, by + bh / 2, U4(1, 0.62, 0.18, 1));
            elseif hov then DL.R(dl, x - 3, by - 3, x + W + 3, by + bh + 3, U4(1, 1, 1, 0.5), 0, 0, 1); end
            local d, now = A.debuffs[sid], os.clock();               -- (what has landed on it, with the time left)
            if e.idx > 0 and d then
                local ids = {};
                for st, t in pairs(d) do if t > now then ids[#ids + 1] = st; end end
                table.sort(ids);
                local z = floor(20 * k);
                for j = 1, min(#ids, 8) do
                    local t = E.buff_icon(ids[j], z);
                    local ix = (x + W / 2 > (E.screen()) / 2) and (x - 20 * k - j * (z + 4)) or (x + W + 10 * k + (j - 1) * (z + 4));   -- (toward the screen's middle)
                    if t then DL.I(dl, t.ptr, ix, by - 6 * k, ix + z, by - 6 * k + z, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
                    local left = d[ids[j]] - now;
                    if left < 3600 then O.words(dl, 'omni', 10.5 * k, O.time(left), ix + z / 2, by - 6 * k + z, left < 10 and { 1, 0.6, 0.5 } or SOFT, 1, 0.5); end
                end
            end
            if hit and e.idx > 0 then pcall(function() AshitaCore:GetChatManager():QueueCommand(-1, '/target ' .. sid); end); end
        end
    end);
end

------------------------------------------------------------------ treasure: what dropped, and your lot or pass
function H.loot()
    C.loot_tick();
    local L = C.LOOT;
    L.fly, L.hold = {}, {};                                          -- (the old look's flying items)
    local edit = E.editing();
    local fake = L.n == 0 and edit;
    if L.n == 0 and not fake then L.hov = nil; H.lootn = 0; return; end
    local items = {};
    if fake then for i, f in ipairs(L.FAKE) do items[i] = { slot = i - 1, id = f[1], name = f[2], at = os.time() - i * 70, fake = true }; end
    else for _, s in ipairs(L.ord or {}) do if L.pool[s] then items[#items + 1] = L.pool[s]; end end end
    if #items > (H.lootn or 0) then H.lootf = os.clock(); end        -- (something new: it flashes)
    H.lootn = #items;
    local k, cg, now = size('loot_scale'), cfg(), os.clock();
    local small = cg.ol_small == true and not edit;
    local W, rh = floor(small and 150 * k or 350 * k), floor(48 * k);
    local alts = (not fake and not small and C.loot_alts) and C.loot_alts() or {};
    local HH = floor(30 * k) + (small and 0 or #items * rh + #alts * floor(28 * k));
    local flash = max(0, 1 - (now - (H.lootf or -9)) / 1.2);
    window('OmniUI Treasure##omni_loot', 'loot_x', 'loot_y', W, HH, function(SW, SH) return SW - W - 400 * k, 96 * k; end, function(dl, x, y)
        local lite, deep = O.job();
        if not small then local a, b = U4(0.047, 0.165, 0.275, 0.72), U4(0.035, 0.082, 0.160, 0.72); DL.RFM(dl, x - 6, y - 5, x + W + 6, y + HH + 4, a, a, b, b); end
        if flash > 0 then DL.R(dl, x - 6, y - 5, x + W + 6, y + HH + 4, U4(lite[1], lite[2], lite[3], flash), 0, 0, 2); end
        local tl = O.words(dl, 'omnihead', 24 * k, 'TREA', x, y, WH, 1, 0);
        tl = tl + O.words(dl, 'omnihead', 24 * k, 'SURE', x + tl, y, lite, 1, 0);
        O.words(dl, 'omni', 14 * k, tostring(#items), x + tl + 9 * k, y + 5 * k, SOFT, 1, 0);
        if small then
            local soon = 999; for _, it in ipairs(items) do soon = min(soon, L.LIFE - (os.time() - (it.at or os.time()))); end
            O.words(dl, 'omni', 13 * k, O.time(max(0, soon)), x + W, y + 6 * k, soon < 60 and { 1, 0.5, 0.48 } or GREY, 1, 1);
            if press('lootopen', x, y, W, HH) then cg.ol_small = false; E.save(); end
            return;
        end
        local bh, bx = floor(22 * k), x + W;
        for _, b in ipairs({ { 'lootmin', '-', 22 }, { 'passall', 'Pass all', 64 }, { 'lotall', 'Lot all', 58 } }) do
            local bw = floor(b[3] * k);
            bx = bx - bw;
            if tag(dl, b[1], bx, y + 1, bw, bh, b[2], k, b[1] == 'lotall') and not fake then
                if b[1] == 'lootmin' then cg.ol_small = true; E.save();
                else for _, it in ipairs(items) do if it.mine == nil then C.loot_act(it.slot, b[1] == 'lotall'); end end end
            end
            bx = bx - 4 * k;
        end
        local hov = nil;
        for n, it in ipairs(items) do
            local yy = y + floor(30 * k) + (n - 1) * rh;
            local z = rh - floor(8 * k);
            local mx, my = imgui.GetMousePos();
            if mx >= x and mx < x + W and my >= yy and my < yy + rh then hov = it.slot; end
            DL.RFM(dl, x, yy, x + z, yy + z, U4(0.075, 0.215, 0.340, 0.95), U4(0.075, 0.215, 0.340, 0.95), U4(0.035, 0.085, 0.165, 0.95), U4(0.035, 0.085, 0.165, 0.95));
            DL.R(dl, x, yy, x + z, yy + z, U4(0, 0, 0, 1), 0, 0, 1);
            local t = E.item_icon(it.id);
            if t then DL.I(dl, t.ptr, x + 3, yy + 3, x + z - 3, yy + z - 3, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
            local left = max(0, L.LIFE - (os.time() - (it.at or os.time())));
            local rx, bw = x + W, floor(44 * k);
            local mine = not fake and it.mine or nil;
            if mine == nil or mine >= 0 then
                rx = rx - bw;
                if tag(dl, 'pass' .. it.slot, rx, yy + 8 * k, bw, bh, 'Pass', k) and not fake then C.loot_act(it.slot, false); end
                rx = rx - 4 * k;
            end
            if mine == nil then
                rx = rx - bw;
                if tag(dl, 'lot' .. it.slot, rx, yy + 8 * k, bw, bh, 'Lot', k, true) and not fake then C.loot_act(it.slot, true); end
                rx = rx - 6 * k;
            else rx = rx - 6 * k - O.words(dl, 'omni', 13 * k, mine < 0 and 'Passed' or ('You ' .. mine), rx - 4 * k, yy + 10 * k, mine < 0 and GREY or lite, 1, 1); end
            local tx = x + z + 8 * k;
            local name = it.name or C.loot_name(it.id) or '';
            O.words(dl, 'omni', 14.5 * k, name ~= '' and name or ('Item ' .. it.id), tx, yy + 1 * k, WH, 1, 0, rx - tx - 4 * k);
            local wn, wl = nil, nil;
            if fake then if n == 1 then wn, wl = 'Halver', 742; end else wn, wl = C.lot_winner(it.slot); end
            O.words(dl, 'omni', 12 * k, wn and (wn .. ' ' .. (wl or '')) or 'No lots yet', tx, yy + 18 * k, wn and lite or GREY, 1, 0, rx - tx - 46 * k);
            O.words(dl, 'omni', 12 * k, ('%d:%02d'):format(floor(left / 60), left % 60), rx - 4 * k, yy + 18 * k, left < 60 and { 1, 0.5, 0.48 } or SOFT, 1, 1);
            local s = left < 60;
            bar(dl, tx, yy + z - 5 * k, x + W - tx, max(3, floor(5 * k)), left / L.LIFE, s and REDD or deep, s and RED or lite);
        end
        for n, who in ipairs(alts) do                                -- (your other characters in the party)
            local yy = y + floor(30 * k) + #items * rh + (n - 1) * floor(28 * k);
            O.words(dl, 'omni', 13 * k, who, x + 2, yy + 3 * k, WH, 1, 0, W - 140 * k);
            if tag(dl, 'ap' .. n, x + W - 64 * k, yy, 64 * k, bh, 'Pass all', k) then C.loot_alt_send(who, false); end
            if tag(dl, 'al' .. n, x + W - 126 * k, yy, 58 * k, bh, 'Lot all', k, true) then C.loot_alt_send(who, true); end
        end
        L.hov = (not fake) and hov or nil;
        if hov and not fake and C.loot_waiting then
            local ok, w = pcall(C.loot_waiting, hov);
            if ok and #w > 0 then O.words(dl, 'omni', 12 * k, 'Waiting on ' .. table.concat(w, ', '), x, y + HH + 6, GREY, 1, 0, W); end
        end
    end);
end

------------------------------------------------------------------ your target, and who it is after
local GRN, GRND = { 0.42, 0.80, 0.40 }, { 0.10, 0.36, 0.14 };
local VIO, VIOD = { 0.72, 0.50, 1.0 }, { 0.30, 0.14, 0.62 };
function H.target(t)                                                 -- (t: idx, name, hp, kind mob / pc / npc, job, dist, buffs, left, cast, aim, info)
    local k = size('target_scale');
    local W = floor(360 * k * max(0.3, min(1.6, (tonumber(cfg().target_w) or 520) / 520)));
    local bh, bz = floor(46 * k * thick('target_thick')), floor(26 * k * max(0.6, min(2.5, tonumber(cfg().target_buff_scale) or 1)));
    local n = min(#t.buffs, floor((W + 3) / (bz + 3)) * 2);
    local per = max(1, floor((W + 3) / (bz + 3)));
    local HH = floor(32 * k) + bh + floor(24 * k) + (E.editing() and (floor(20 * k) + bz + floor(14 * k)) or 0);
    window('OmniUI Target##omni_target', 'target_x', 'target_y', W, HH, function(SW, SH) return SW / 2 + 180 * k, SH * 0.60; end, function(dl, x, y)
        local by = y + floor(32 * k);
        local lite, deep = RED, REDD;
        if t.kind == 'pc' then if t.job then lite, deep = O.jobcol(t.job); else lite, deep = BLUE, BLUED; end elseif t.kind == 'npc' then lite, deep = GRN, GRND; end
        local soft = ink({ lite[1] * 0.75 + 0.25, lite[2] * 0.75 + 0.25, lite[3] * 0.75 + 0.25 });
        shadow(dl, x, by, W, bh);
        bar(dl, x, by, W, bh, t.kind == 'npc' and 1 or t.hp, deep, lite, 1, true, t.job == BLACK);   -- (the other way round from yours: the two face each other)
        local pw = t.kind ~= 'npc' and O.words(dl, 'omni', 40 * k, tostring(max(t.hp > 0 and 1 or 0, floor(clamp(t.hp) * 100 + 0.5))), x + 7 * k, y - 3 * k, WH, 1, 0) or 0;
        local room = W - pw - 24 * k;
        local px = 34 * k;
        local nw = O.width('omnihead', px, t.name);
        if nw > room then px = max(16 * k, px * room / nw); nw = O.width('omnihead', px, t.name); end
        two(dl, px, t.name, x + W - 7 * k - min(nw, room), y + 4 * k + (34 * k - px) * 0.7, soft, 1, room);
        -- what it is, and how far
        local yy = by + bh + 5 * k;
        if t.job then job_icon(dl, t.job, x + W - 32 * k, by + (bh - 24 * k) / 2, 24 * k, 1); end
        local ix = x + 2 * k;
        if t.dist then ix = ix + O.words(dl, 'omni', 13 * k, ('%.1f'):format(t.dist), ix, yy, SOFT, 1, 0) + 10 * k; end
        local m = t.info;
        if m then
            local lo, hi = tonumber(m.MinLevel) or 0, tonumber(m.MaxLevel) or 0;
            if hi > 0 then ix = ix + O.words(dl, 'omni', 13 * k, 'Lv ' .. ((lo > 0 and lo ~= hi) and (lo .. '-' .. hi) or hi), ix, yy, m.Notorious and GOLD or WH, 1, 0) + 10 * k; end
            local w = {};
            if m.Aggro then for _, q in ipairs({ 'Sight', 'Sound', 'Magic', 'Blood', 'Scent' }) do if m[q] then w[#w + 1] = q; end end end
            if m.Aggro then ix = ix + O.words(dl, 'omni', 13 * k, #w > 0 and table.concat(w, ', ') or 'Aggressive', ix, yy, { 1, 0.55, 0.50 }, 1, 0) + 10 * k;
            else ix = ix + O.words(dl, 'omni', 13 * k, 'Calm', ix, yy, { 0.60, 0.90, 0.60 }, 1, 0) + 10 * k; end
            if m.Link then ix = ix + O.words(dl, 'omni', 13 * k, 'Links', ix, yy, GOLD, 1, 0) + 10 * k; end
        end
        if t.aim then O.words(dl, 'omni', 13 * k, t.aim == true and 'ON YOU' or t.aim, x + W - 2 * k, yy, t.aim == true and { 1, 0.55, 0.50 } or GREY, 1, 1, max(20, x + W - ix)); end
        yy = yy + 21 * k;
        -- what it is casting or readying
        local c, now = t.cast, os.clock();
        if c then
            local f = c.broke and (c.at or 0) or clamp((now - c.t0) / max(0.1, c.dur));
            local ch = floor(18 * k);
            local tp = c.kind == 'tp';
            local pulse = 0.6 + 0.4 * math.sin(now * 9);
            shadow(dl, x, yy, W, ch);
            if c.broke then bar(dl, x, yy, W, ch, f, { 0.35, 0.35, 0.38 }, { 0.70, 0.70, 0.74 }); else bar(dl, x, yy, W, ch, f, tp and { 0.80, 0.30, 0.05 } or VIOD, tp and { 1.0, 0.62, 0.18 } or VIO); end
            if not c.broke then DL.R(dl, x - 2, yy - 2, x + W + 2, yy + ch + 2, tp and U4(1, 0.62, 0.18, pulse) or U4(0.75, 0.55, 1, pulse * 0.8), 0, 0, 1.5); end
            O.words(dl, 'omni', 13 * k, (c.broke and 'Interrupted: ' or tp and 'Readies ' or 'Casting ') .. c.name .. ((c.aim and not c.broke) and (' > ' .. c.aim) or ''), x + 6 * k, yy + 1 * k, WH, 1, 0, W - 48 * k);
            if not c.broke then O.words(dl, 'omni', 13 * k, ('%.1f'):format(max(0, c.dur - (now - c.t0))), x + W - 5 * k, yy + 1 * k, WH, 1, 1); end
            yy = yy + ch + 7 * k;
        end
        -- what has landed on it (yours and others'), with the time left when it's known
        for i = 1, n do
            local id = t.buffs[i];
            local tx = E.buff_icon(id, bz);
            local bx, y2 = x + ((i - 1) % per) * (bz + 3), yy + floor((i - 1) / per) * (bz + 15 * k);
            if tx then DL.I(dl, tx.ptr, bx, y2, bx + bz, y2 + bz, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
            local left = t.left and t.left[id];
            if left and left < 3600 then O.words(dl, 'omni', 11 * k, O.time(left), bx + bz / 2, y2 + bz - 1, left < 10 and { 1, 0.6, 0.5 } or SOFT, 1, 0.5); end
            local mx, my = imgui.GetMousePos();
            if E.bname and mx >= bx and mx < bx + bz and my >= y2 and my < y2 + bz then YUI_TIP(E.bname(id)); end
        end
    end);
end
function H.sub(name, hp, tag)
    local k = size('sub_scale');
    local W, h = floor(170 * k), floor(16 * k * thick('sub_thick'));
    window('OmniUI Subtarget##omni_sub', 'sub_x', 'sub_y', W, floor(22 * k) + h, function(SW, SH) return SW / 2 + 370 * k, SH * 0.60 - 34 * k; end, function(dl, x, y)
        local lite, deep = O.job();
        if tag ~= 'SUB' then lite, deep = BLUE, BLUED; end
        local pw = O.words(dl, 'omni', 13 * k, floor(clamp(hp) * 100 + 0.5) .. '%', x + W, y + 3 * k, WH, 1, 1);
        two(dl, 18 * k, name, x + 1, y, ink(lite), 1, W - pw - 6 * k);
        shadow(dl, x, y + 20 * k, W, h);
        bar(dl, x, y + 20 * k, W, h, hp, deep, lite);
        O.words(dl, 'omni', 10.5 * k, tag == 'SUB' and 'CHOOSING' or 'ITS TARGET', x + 5 * k, y + 20 * k + h / 2 - 7 * k, WH, 0.9, 0);
    end);
end

------------------------------------------------------------------ the skillchain open on your target: when, and with what
local ELP = { Fire = 'fire', Ice = 'ice', Wind = 'wind', Earth = 'earth', Thunder = 'thunder', Water = 'water', Light = 'light', Dark = 'dark' };
function H.chain(st, opts, cols, who)
    local t = os.clock() - st.ts;
    if t < 0 or t > st.dur then return; end
    local k = size('sc_size');
    local go, burst = t >= st.wait, st.chain ~= nil;
    local n = (not st.closed) and min(#opts, 3) or 0;
    who = who and who ~= '' and who or nil;                          -- (not your target: its name too)
    local W, HH = floor(396 * k), floor((74 + n * 25 + (burst and 34 or 0) + (who and 20 or 0)) * k);
    window('OmniUI Skillchain##omni_chain', 'sc_x', 'sc_y', W, HH, function(SW, SH) return SW / 2 - W / 2, SH * 0.15; end, function(dl, x, y)
        local lite, deep = O.job();
        local title = st.chain or 'Skillchain';
        local c = st.chain and cols[st.chain] or lite;
        do                                                           -- (a faded ground round all of it, the title too: solid behind the words, gone at both ends)
            local a = max(0, min(1, tonumber(cfg().sc_dark) or 0.7));
            local y0, y1, f, ym = floor(y - 8 * k), floor(y + HH + 6 * k), floor(70 * k), floor(y + 44 * k);
            local x0, x1 = floor(x - 8 * k), floor(x + W + 8 * k);
            local t0, t1 = U4(0.050, 0.165, 0.270, a), U4(0.050, 0.165, 0.270, 0);   -- (the title's part a little lighter)
            local b0, b1 = U4(0.022, 0.060, 0.120, a), U4(0.022, 0.060, 0.120, 0);
            DL.RFM(dl, x0 - f, y0, x0, ym, t1, t0, t0, t1); DL.RF(dl, x0, y0, x1, ym, t0, 0.01); DL.RFM(dl, x1, y0, x1 + f, ym, t0, t1, t1, t0);
            DL.RFM(dl, x0 - f, ym, x0, y1, b1, b0, b0, b1); DL.RF(dl, x0, ym, x1, y1, b0, 0.01); DL.RFM(dl, x1, ym, x1 + f, y1, b0, b1, b1, b0);
            local lc = ink({ c[1], c[2], c[3] });
            local l0, l1, h = U4(lc[1], lc[2], lc[3], a > 0.02 and 0.95 or 0), U4(lc[1], lc[2], lc[3], 0), max(2, floor(2 * k));
            for _, ly in ipairs({ y0, y1 - h }) do                   -- (a line over the title and one under the rest, in the title's colour)
                DL.RFM(dl, x0 - f, ly, x + W / 2, ly + h, l1, l0, l0, l1); DL.RFM(dl, x + W / 2, ly, x1 + f, ly + h, l0, l1, l1, l0);
            end
        end
        local tw = O.width('omnihead', 36 * k, title);
        two(dl, 36 * k, title, x + (W - tw) / 2, y, ink({ c[1], c[2], c[3] }), 1);
        local pulse = 0.72 + 0.28 * math.sin(os.clock() * 8);
        local now_ = burst and not (st.early and not go);            -- (a skillchain is made: the burst is open from that moment to the very end, not only until the next chain can be)
        local say = now_ and 'Burst now' or go and not burst and 'Chain now' or 'Get ready';
        local lit = now_ or go;
        O.words(dl, 'omni', 15 * k, say, x + 4 * k, y + 16 * k, (lit or burst) and { 1, 0.80, 0.35 } or GREY, lit and pulse or 1, 0);
        local left = lit and st.dur - t or st.wait - t;
        O.words(dl, 'omni', 24 * k, ('%.1f'):format(left), x + W - 4 * k, y + 8 * k, lit and WH or GREY, 1, 1);
        local by = y + 46 * k;
        local from = (now_ and not st.early) and 0 or st.wait;
        bar(dl, x, by, W, 9 * k, lit and (st.dur - t) / max(0.1, st.dur - from) or t / max(0.1, st.wait), lit and deep or { 0.30, 0.30, 0.34 }, lit and lite or { 0.62, 0.62, 0.68 });
        local yy = by + 17 * k;
        if who then O.words(dl, 'omni', 14 * k, 'on ' .. who, x + W / 2, yy - 1 * k, SOFT, 1, 0.5, W); yy = yy + 20 * k; end
        for i = 1, n do                                              -- (your weapon skills that chain, best first)
            local o = opts[i];
            local w1 = O.width('omnihead', 21 * k, tostring(o[1]));
            local pc = cols[o[2]] or WH;
            O.words(dl, 'omnihead', 21 * k, tostring(o[1]), x + 30 * k, yy, not go and GREY or i == 1 and lite or WH, 1, 0, 200 * k);
            local lw = O.words(dl, 'omni', 13 * k, 'Lv ' .. (o[3] or 1), x + W - 30 * k, yy + 4 * k, SOFT, 1, 1);
            O.words(dl, 'omni', 15 * k, o[2], x + W - 30 * k - lw - 9 * k, yy + 2 * k, ink(pc), 1, 1);
            yy = yy + 25 * k;
        end
        if burst then                                                -- (the elements to burst with)
            local e = st.elems or {};
            local tot = 0;
            for _, q in ipairs(e) do tot = tot + 28 * k + O.width('omni', 14 * k, q) + 12 * k; end
            local ex = x + (W - tot + 12 * k) / 2;
            for _, q in ipairs(e) do
                local tx = E.tex('basic/' .. (ELP[q] or 'light') .. '.png');
                if tx then DL.I(dl, tx.ptr, ex, yy + 1 * k, ex + 24 * k, yy + 25 * k, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
                ex = ex + 28 * k; ex = ex + O.words(dl, 'omni', 14 * k, q, ex, yy + 4 * k, WH, 1, 0) + 12 * k;
            end
        end
    end);
end

------------------------------------------------------------------ your cast, your timers, your pet
function H.cast(name, pct, alpha, broke)
    local k = size('cast_scale');
    local W, h = floor((tonumber(cfg().cast_w) or 300) * k), floor(max(6, (tonumber(cfg().cast_h) or 5) * 1.6 + 10) * k);
    window('OmniUI Cast##omni_cast', 'cast_x', 'cast_y', W, floor(24 * k) + h, function(SW, SH) return SW / 2 - W / 2, SH * 0.60 + 96 * k; end, function(dl, x, y)
        local lite, deep = O.job();
        local a = alpha or 1;
        local by = y + floor(24 * k);
        shadow(dl, x, by, W, h, a);
        bar(dl, x, by, W, h, pct, broke and REDD or deep, broke and RED or lite, a);
        if not broke and pct > 0.01 and pct < 0.995 then DL.RF(dl, x + W * pct - 2, by, x + W * pct, by + h, U4(1, 1, 1, 0.9 * a), 0); end
        if a < 1 and not broke then DL.R(dl, x - 2, by - 2, x + W + 2, by + h + 2, U4(1, 1, 1, a), 0, 0, 2); end
        local pw = O.words(dl, 'omni', 14 * k, broke and 'Interrupted' or floor(pct * 100) .. '%', x + W, y + 4 * k, broke and { 1, 0.6, 0.55 } or WH, a, 1);
        two(dl, 22 * k, (name and name ~= '') and name or '...', x + 1, y, lite, a, W - pw - 8 * k);
    end);
end
function H.timers(list, clock, mob)
    local cg = cfg();
    local kx, ky = mob and 'mobt_x' or 'timer_x', mob and 'mobt_y' or 'timer_y';
    local k = (tonumber(cg.scale) or 1) * max(0.5, min(2, tonumber(mob and cg.timers_mob_scale or cg.timers_scale) or 1));
    local th_ = floor(24 * k * max(0.8, thick('timers_thick')));
    local W, step = floor(210 * k), th_ + floor(5 * k);
    local n = min(#list, max(1, floor(tonumber(cg.timers_max) or 10)));
    window(mob and 'OmniUI Debuff timers##omni_mobt' or 'OmniUI Timers##omni_timers', kx, ky, W, n * step, function(SW, SH) return SW / 2 + 330 * k - (mob and W + 20 or 0), SH * 0.30; end, function(dl, x, y)
        for i = 1, n do
            local e = list[i];
            local yy = y + (cg.timers_up and (n - i) or (i - 1)) * step;
            local lite, deep = O.job();
            if e[4] == 'mob' then lite, deep = RED, REDD; elseif e[4] == 'ma' then lite, deep = BLUE, BLUED; elseif e[4] == 'sp' then lite, deep = VIO, VIOD; end
            local h = step - floor(5 * k);
            if e[5] then                                             -- (ready: it flashes, then goes)
                local a = 1 - e[5] / 2;
                bar(dl, x, yy, W, h, 1, { 0.10, 0.42, 0.16 }, { 0.30, 0.80, 0.36 }, a * (0.7 + 0.3 * math.sin(e[5] * 12)));
                O.words(dl, 'omni', 14 * k, e[1], x + 7 * k, yy + h / 2 - 9 * k, WH, a, 0, W - 66 * k);
                O.words(dl, 'omni', 14 * k, 'Ready', x + W - 6 * k, yy + h / 2 - 9 * k, WH, a, 1);
            else
                shadow(dl, x, yy, W, h, 0.8);
                bar(dl, x, yy, W, h, e[2] / max(1, e[3]), deep, lite);
                local tw = O.words(dl, 'omni', 14 * k, clock(e[2]), x + W - 6 * k, yy + h / 2 - 9 * k, e[2] < 600 and { 1, 0.90, 0.55 } or WH, 1, 1);
                O.words(dl, 'omni', 14 * k, e[1] .. ((e[6] and e[6] ~= '') and (' > ' .. e[6]) or ''), x + 7 * k, yy + h / 2 - 9 * k, WH, 1, 0, W - tw - 20 * k);
            end
        end
    end);
end
function H.pet(d, clock)
    local k = size('pet_scale');
    local W = floor((tonumber(cfg().pet_w) or 260) * 0.85 * k);
    local pt = floor(17 * k * thick('pet_thick'));
    local HH = floor((22 + 8 + 4) * k) + pt + #d.timers * floor(25 * k) + (d.tname and floor(40 * k) or 0);
    window('OmniUI Pet##omni_pet', 'pet_x', 'pet_y', W, HH, function(SW, SH) return SW / 2 - 540 * k, SH * 0.60 - HH - 26 * k; end, function(dl, x, y)
        local lite, deep = O.job();
        local low = clamp(d.hp) < 0.25;
        local pw = O.words(dl, 'omni', 17 * k, floor(clamp(d.hp) * 100 + 0.5) .. '%', x + W, y, low and { 1, 0.55, 0.52 } or WH, 1, 1);
        local dw = O.words(dl, 'omni', 11.5 * k, ('%.1f'):format(d.dist or 0), x + W - pw - 8 * k, y + 5 * k, GREY, 1, 1);
        two(dl, 22 * k, d.name, x + 1, y - 1, lite, 1, W - pw - dw - 20 * k);
        local yy = y + 22 * k;
        shadow(dl, x, yy, W, pt);
        bar(dl, x, yy, W, pt, d.hp, low and REDD or deep, low and RED or lite);
        local mw = floor((W - 12 * k) / 2);
        local my = yy + pt - 2;
        if (d.mp or 0) > 0 then bar(dl, x + 5 * k, my, mw, floor(7 * k), d.mp, BLUED, BLUE); end
        local tr = (d.tp or 0) >= 1000;
        bar(dl, x + W - 5 * k - mw, my, mw, floor(7 * k), (d.tp or 0) / 3000, tr and GOLDD or { 0.30, 0.30, 0.34 }, tr and GOLD or { 0.62, 0.62, 0.68 });
        yy = my + 14 * k;
        for _, t in ipairs(d.timers) do
            local ready = t[2] <= 0;
            bar(dl, x, yy, W, floor(20 * k), ready and 1 or 1 - t[2] / max(1, t[3]), ready and { 0.10, 0.42, 0.16 } or { 0.10, 0.22, 0.34 }, ready and { 0.24, 0.66, 0.30 } or { 0.22, 0.42, 0.58 });
            local tw = O.words(dl, 'omni', 12.5 * k, ready and 'Ready' or clock(t[2]), x + W - 5 * k, yy + 2 * k, WH, 1, 1);
            O.words(dl, 'omni', 12.5 * k, t[1], x + 5 * k, yy + 2 * k, WH, 1, 0, W - tw - 16 * k);
            yy = yy + floor(25 * k);
        end
        if d.tname then
            local w = O.words(dl, 'omni', 13 * k, floor(clamp(d.thp) * 100 + 0.5) .. '%', x + W, yy + 2 * k, WH, 1, 1);
            two(dl, 17 * k, d.tname, x + 1, yy, { 1, 0.62, 0.58 }, 1, W - w - 8 * k);
            bar(dl, x, yy + 20 * k, W, floor(11 * k), d.thp, REDD, RED);
        end
    end);
end

------------------------------------------------------------------ your setups (omnishare.lua)
local function share(f, none, ...) local S = E.C.SHARE; if not S then return none; end return S[f](...); end
function H.setup_list() return share('list', {}); end
function H.setup_save(name) return share('save', false, name); end
function H.setup_tick() return share('tick', nil, H.walk_on or E.editing()); end
function H.setups(new, pane) return share('page', nil, H, E, O, new, pane); end

------------------------------------------------------------------ what you just won; a party invite and a trade use the same card
function H.got(show)                                                 -- (show: the settings' own preview)
    local G, now = C.GOT, os.clock();
    local LIFE, FADE = 5, 0.6;
    for i = #G.list, 1, -1 do if now - G.list[i].t0 > (G.list[i].life or LIFE) + FADE then table.remove(G.list, i); end end
    local items, edit = G.list, E.editing();
    if #items == 0 then
        if not (edit or show) or cfg().loot_got == false then return; end
        items = { { id = 13014, lot = 912, t0 = now - 3, fake = true } };
    end
    local k = size('loot_scale');
    local W, hh, g = floor(400 * k), floor(62 * k), floor(8 * k);
    window('OmniUI Item##omni_got', 'got_x', 'got_y', W, #items * (hh + g) - g, function(SW, SH) return (SW - W) / 2, SH * 0.30; end, function(dl, x, y)
        local lite, deep = O.job();
        for n, it in ipairs(items) do
            local age = now - it.t0;
            local ik = 1 - (1 - max(0, min(1, age / 0.30))) ^ 3;
            local a = ik * (it.fake and 1 or max(0, min(1, ((it.life or LIFE) + FADE - age) / FADE)));
            if a > 0.01 then
                local bx, by = floor(x - (1 - ik) * 40 * k), y + (n - 1) * (hh + g);
                shadow(dl, bx, by, W, hh, a);
                local p, q = U4(0.055, 0.205, 0.325, 0.96 * a), U4(0.030, 0.075, 0.150, 0.96 * a);
                DL.RFM(dl, bx, by, bx + W, by + hh, p, p, q, q);
                DL.R(dl, bx, by, bx + W, by + hh, U4(0, 0, 0, a), 0, 0, 1);
                DL.RF(dl, bx, by, bx + floor(5 * k), by + hh, U4(lite[1], lite[2], lite[3], a), 0);
                local new = it.fake and 0 or max(0, 1 - age / 0.9);
                if new > 0 then
                    DL.R(dl, bx - 1, by - 1, bx + W + 1, by + hh + 1, U4(lite[1], lite[2], lite[3], new * a), 0, 0, 3);
                    local sx = bx + (1 - new) * W;                   -- (a light runs over it once)
                    local s0, s1 = U4(1, 1, 1, 0), U4(1, 1, 1, 0.22 * a);
                    DL.RFM(dl, max(bx, sx - 60 * k), by, min(bx + W, sx), by + hh, s0, s1, s1, s0);
                end
                local tx, rx = bx + 18 * k, bx + W - 12 * k;
                if it.id then
                    local z = hh - floor(14 * k);
                    local ix, iy = bx + floor(13 * k), by + floor(7 * k);
                    DL.RF(dl, ix, iy, ix + z, iy + z, U4(0.033, 0.076, 0.144, 0.9 * a), 0);
                    local t = E.item_icon(it.id);
                    if t then DL.I(dl, t.ptr, ix + 2, iy + 2, ix + z - 2, iy + z - 2, 0, 0, 1, 1, U4(1, 1, 1, a)); end
                    DL.R(dl, ix, iy, ix + z, iy + z, U4(lite[1], lite[2], lite[3], 0.9 * a), 0, 0, 1);
                    tx = ix + z + 12 * k;
                    if (tonumber(it.lot) or 0) > 0 and it.lot < 1000 then
                        local rw = O.words(dl, 'omnihead', 34 * k, tostring(it.lot), rx, by + 8 * k, lite, a, 1);
                        O.words(dl, 'omni', 11 * k, 'Your roll', rx, by + hh - 18 * k, SOFT, a, 1);
                        rx = rx - max(rw, 54 * k) - 10 * k;
                    end
                elseif it.trade and not it.fake then
                    if tag(dl, 'trade_n', rx - 74 * k, by + 17 * k, 74 * k, 28 * k, 'Decline', 1.05 * k) then C.trade_answer(false); end
                    if tag(dl, 'trade_y', rx - 152 * k, by + 17 * k, 74 * k, 28 * k, 'Accept', 1.05 * k, true) then C.trade_answer(true); end
                    rx = rx - 162 * k;
                end
                local h1, h2 = 'YOU ', 'WON';
                if it.trade then h1, h2 = 'TRADE ', 'REQUEST'; elseif it.inv then h1, h2 = 'PARTY ', 'INVITE'; elseif it.label then h1, h2 = '', it.label; end
                local w = O.words(dl, 'omnihead', 24 * k, h1, tx, by + 6 * k, WH, a, 0);
                O.words(dl, 'omnihead', 24 * k, h2, tx + w, by + 6 * k, lite, a, 0);
                local nm = it.text or C.loot_name(it.id) or '';
                O.words(dl, 'omni', 15 * k, nm ~= '' and nm or ('Item ' .. tostring(it.id)), tx, by + 34 * k, WH, a, 0, rx - tx);
            end
        end
    end);
end

------------------------------------------------------------------ what is on you, in place of the game's own row of icons
local PRETEND_FX = { { 56, 171 }, { 68, 174 }, { 33, 95 }, { 40, 1500 }, { 249, 5400 }, { 4, 8 } };
-- An effect of yours ended, as confirming it in the game's own row of icons does (0x0F1 and its number). One that can't be ended stays: the
-- game decides
function H.cancel(id)
    id = tonumber(id);
    if not id or id < 1 or id >= 1024 then return false; end
    local now = os.clock();
    if H.cancelled and H.cancelled[1] == id and now - H.cancelled[2] < 0.5 and now >= H.cancelled[2] then return false; end
    H.cancelled = { id, now };
    return (pcall(function() AshitaCore:GetPacketManager():AddOutgoingPacket(0x0F1, { 0xF1, 0x04, 0x00, 0x00, id % 256, floor(id / 256), 0x00, 0x00 }); end));
end
local function fx_cursor()                                           -- (the game's own cursor in its row, hidden under ours: numpad + or the controller goes there -> which one)
    local n = nil;
    pcall(function() local w = vana.gameui.window('buff'); if w and w.focused and not w.closing then n = tonumber(w.cursor); end end);
    return n;
end
function H.fx()
    local list, edit = {}, E.editing();
    pcall(function()
        local ic = AshitaCore:GetMemoryManager():GetPlayer():GetStatusIcons();
        local left, nth = E.buffs and E.buffs() or {}, {};
        for q = 0, 31 do
            local id = tonumber(ic[q]);
            if id and id >= 0 and id ~= 255 and id < 1024 then
                nth[id] = (nth[id] or 0) + 1;
                list[#list + 1] = { id, left[id] and left[id][nth[id]] or nil };
            end
        end
    end);
    if #list == 0 then if edit then list = PRETEND_FX; else return; end end
    local k = size('fx_size');
    local S, g = floor(30 * k), floor(5 * k);
    local per = max(2, min(32, floor(tonumber(cfg().fx_cols) or 16)));
    local rows, step = math.ceil(#list / per), S + floor(17 * k);
    local W = max(per > #list and #list or per, edit and 4 or 1) * (S + g) - g;
    if not edit and (tonumber(cfg().fx_x) or -1) >= 0 and H.covered(cfg().fx_x, cfg().fx_y, W, rows * step) then return; end   -- (one of the game's windows is open there: it comes first)
    window('OmniUI Effects##omni_fx', 'fx_x', 'fx_y', W, rows * step, function(SW, SH) return 24 * k, 24 * k; end, function(dl, x, y)
        local mx, my = imgui.GetMousePos();
        local at = not edit and fx_cursor() or nil;
        for i, e in ipairs(list) do
            local bx, by = x + ((i - 1) % per) * (S + g), y + floor((i - 1) / per) * step;
            local t = E.buff_icon(e[1], S);
            local soon = e[2] and e[2] > 0 and e[2] < 15;
            local a = soon and 0.55 + 0.45 * math.abs(math.sin(os.clock() * 4)) or 1;   -- (nearly gone: it breathes)
            if t then DL.I(dl, t.ptr, bx, by, bx + S, by + S, 0, 0, 1, 1, U4(1, 1, 1, a)); end
            if e[2] and e[2] > 0 then O.words(dl, 'omni', 11.5 * k, O.time(e[2]), bx + S / 2, by + S, soon and { 1, 0.62, 0.52 } or WH, 1, 0.5); end
            if mx >= bx and mx < bx + S and my >= by and my < by + S and not edit then
                DL.R(dl, bx - 1, by - 1, bx + S + 1, by + S + 1, U4(1, 1, 1, 0.8), 0, 0, 1);
                if E.bname and YUI_TIP then YUI_TIP(E.bname(e[1]) .. '\nRight-click to cancel it'); end
                if imgui.IsMouseClicked(1) and imgui.IsWindowHovered() then H.cancel(e[1]); end
            end
            if at == i then local c = O.job(); DL.R(dl, bx - 3, by - 3, bx + S + 3, by + S + 3, U4(c[1], c[2], c[3], 1), 0, 0, 3); end
        end
    end);
end

------------------------------------------------------------------ your gear: a tile a slot; one that just changed lights up
function H.gear(items, order, hit, lit, names)                       -- (items: slot -> { id, name, count })
    local cg, now = cfg(), os.clock();
    local edit = E.editing();
    local a = 1;
    if cg.strip_swap_only and not edit then local t = now - (lit or -99); a = t < 3 and 1 or max(0, 1 - (t - 3) / 0.6); end
    if a <= 0.01 then return; end
    local k = tonumber(cg.scale) or 1;
    local S, g = floor(max(16, tonumber(cg.strip_icon) or 26) * 1.25 * k), floor(4 * k);
    local per = floor(tonumber(cg.strip_cols) or 4); if per ~= 4 and per ~= 8 and per ~= 16 then per = 4; end
    local rows = math.ceil(16 / per);
    local W, top = per * S + (per - 1) * g, floor(24 * k);
    window('OmniUI Gear##omni_gear', 'strip_x', 'strip_y', W, top + rows * (S + g) - g, function(SW, SH) return max(10, SW / 2 - 440 * k), SH * 0.715; end, function(dl, x, y)
        local lite, deep = O.job();
        two(dl, 22 * k, 'GEAR', x, y, lite, a);
        local tip = nil;
        local mx, my = imgui.GetMousePos();
        for i, slot in ipairs(order) do
            local sx, sy = x + ((i - 1) % per) * (S + g), y + top + floor((i - 1) / per) * (S + g);
            local it = items[slot] or {};
            local p, q = U4(0.065, 0.225, 0.350, 0.92 * a), U4(0.035, 0.088, 0.170, 0.92 * a);
            shadow(dl, sx, sy, S, S, 0.7 * a);
            DL.RFM(dl, sx, sy, sx + S, sy + S, p, p, q, q);
            local t = it[1] and E.item_icon(it[1]) or nil;
            if t then DL.I(dl, t.ptr, sx + 2, sy + 2, sx + S - 2, sy + S - 2, 0, 0, 1, 1, U4(1, 1, 1, a)); end
            if it[1] and slot == 3 and (tonumber(it[3]) or 0) > 1 then O.words(dl, 'omni', max(9, S * 0.34), tostring(it[3]), sx + S - 2, sy + S * 0.60, WH, a, 1); end
            local h = hit and hit[slot] and (now - hit[slot]) or 9;
            if h < 1.6 then
                local f = 1 - h / 1.6;
                DL.RF(dl, sx, sy, sx + S, sy + S, U4(lite[1], lite[2], lite[3], 0.35 * f * a), 0);
                DL.R(dl, sx - 1, sy - 1, sx + S + 1, sy + S + 1, U4(lite[1], lite[2], lite[3], f * a), 0, 0, 2);
            else DL.R(dl, sx, sy, sx + S, sy + S, U4(0, 0, 0, a), 0, 0, 1); end
            if mx >= sx and mx < sx + S and my >= sy and my < sy + S then tip = (names[slot] and names[slot][1] or '') .. ': ' .. (it[2] or 'nothing'); end
        end
        if tip and not edit and YUI_TIP then YUI_TIP(tip); end
    end);
end

------------------------------------------------------------------ its other files: each gets what is made here to draw with
local T = { late = {}, size = size, bar = bar, WH = WH, GREY = GREY, SOFT = SOFT, GOLD = GOLD, clamp = clamp, shadow = shadow, two = two, job_icon = job_icon, window = window, press = press, tag = tag, ground = ground };
H.FILES = { 'omnihud_map.lua', 'omnihud_menus.lua', 'omnihud_setup.lua' };
local function parts(env)
    for _, f in ipairs(H.FILES) do
        local fn, err = loadfile(env.root .. (env.root:find('\\', 1, true) and '\\' or '/') .. f);
        if fn then err = select(2, pcall(fn, H, T)); fn = err == nil; end
        if not fn then env.err(f, err); end
    end
end
function H.init(env, bars)
    E, O, C, cfg, imgui, DL, U4 = env, bars, env.C, env.cfg, env.imgui, env.DL, env.U4;
    parts(env);
    for _, f in ipairs(T.late) do f({ E = E, O = O, C = C, cfg = cfg, imgui = imgui, DL = DL, U4 = U4 }); end
    local N, Z = env.EDIT.NAMES, env.EDIT.SIZE;
    N.oy_x, N.ot_x, N.oc_x = 'You', 'TP and MP', 'Compass';
    N.fx_x, Z.fx_x = 'Your effects', { 'fx_size', 0.5, 2.5 };
    if cfg().omni_map ~= false then Z.map_x = { 'ow_size', 0.5, 2.5 }; end
    Z.oy_x, Z.ot_x, Z.oc_x = { 'oy_size', 0.5, 2.5 }, { 'ot_size', 0.5, 2.5 }, { 'oc_size', 0.5, 2.5 };
    N.tip_x, Z.tip_x, N.tipi_x, Z.tipi_x = 'Menu tooltip', { 'tip_size', 0.5, 2.5 }, 'Item card', { 'tip_size', 0.5, 2.5 };
    N.gms_x, N.gmi_x, N.gmc_x = 'Action menu lists', 'Items', 'Main menu lists';
    N.bu_x, Z.bu_x = 'Magic burst', { 'bu_size', 0.5, 2.5 };
    N.vf_x, Z.vf_x = 'Training regime', { 'vf_size', 0.5, 2.5 };
    N.sc_x, Z.sc_x = 'Skillchain', { 'sc_size', 0.5, 2.0 };
    N.strip_x, Z.strip_x = 'Gear', { 'strip_icon', 16, 48 };
    H.KEYS = { vf_x = 'omni_valor', bu_x = 'omni_burst', tip_x = 'omni_tip', tipi_x = 'omni_tip', mobc_x = 'omni_mob', fx_x = 'omni_effects', sc_x = 'omni_chain', oy_x = 'omni_you', ot_x = 'omni_you', oc_x = 'omni_compass' };
    local pool, where, hide = C.loot_win, C.head_where, YUI_HIDE_STATBARS;
    C.loot_win = function(...) if cfg().loot_win ~= false then return H.loot(); end return pool(...); end;
    C.head_where = function(...) if H.on('omni_you') then return 'fixed'; end return where(...); end;   -- (yours are drawn here: none over your head)
    YUI_HIDE_STATBARS = function() if H.on('omni_you') then return true; end return hide and hide(); end;
    ashita.events.register('unload', 'omnihud_unload', function() if cfg().omni_setup == true then pcall(H.setup_save); end H.game_compass(false); pcall(function() vana.config.release(); end); end);
end
return H;
