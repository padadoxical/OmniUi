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

------------------------------------------------------------------ the compass: a line across the screen, the way you look in its middle
local PTS = { [0] = 'N', [45] = 'NE', [90] = 'E', [135] = 'SE', [180] = 'S', [225] = 'SW', [270] = 'W', [315] = 'NW' };
local sw = { at = nil, off = false, t = -9 };                        -- (the game's own compass: its on / off byte)
-- The game's own pieces OmniUI draws itself or has no use for: hidden through VanaCore's switches, in the running game
-- alone (never in its settings file), and put back when OmniUI goes.
local held = {};
function H.lend()                                                    -- (the font in OmniUI's own folder, for this game window alone: nothing is installed)
    if H.lent == nil then
        H.lent = false;
        pcall(function()
            local ffi = require('ffi');
            pcall(ffi.cdef, 'int __stdcall AddFontResourceExA(const char* name, unsigned long fl, void* res);');
            H.lent = ffi.load('gdi32').AddFontResourceExA((E.root .. '/fonts/Montserrat-Bold.ttf'):gsub('/', '\\') .. '', 0x10, nil) > 0;
        end);
    end
    return H.lent;
end
-- The game's lists of spells, abilities, weapon skills and mounts: where you put them in Edit layout. VanaCore moves the game's own
-- window there (its actionlist and actionmount), held like the rest, so the mouse and the keys go with it. X their left, Y their bottom.
function H.list_size()
    local r = cfg().gms_ref;
    if type(r) == 'table' and tonumber(r[3]) and tonumber(r[4]) then return max(80, r[3]), max(80, r[4]); end
    local s = 1;
    for _, g in ipairs({ 'a', 'q', 'm' }) do local q = cfg()['gm_' .. g .. '_ref']; if type(q) == 'table' and tonumber(q[5]) then s = max(0.5, tonumber(q[5])); break; end end
    return floor(182 * s), floor(330 * s);
end
function H.list_moved()
    local cg = cfg();
    local x, y = tonumber(cg.gms_x) or -1, tonumber(cg.gms_y) or -1;
    return x >= 0 and y >= 0 and not (x == cg.gms_hx and y == cg.gms_hy);   -- (only looked at in Edit layout, never dragged: the game's place)
end
function H.list_seen(w)                                              -- (one is open: how big, and where the game puts it)
    if E.editing() then return; end
    local cg, r = cfg(), cfg().gms_ref;
    if type(r) ~= 'table' then r = nil; end
    if H.list_moved() then return; end
    if not r or r[1] ~= w.x or r[2] ~= w.y or r[3] ~= w.w or r[4] ~= w.h then cg.gms_ref = { w.x, w.y, w.w, w.h }; end
end
function H.list_want(want)
    if not E.editing() then                                          -- (while you drag it: as it was, till you are done)
        H.lp = nil;
        if H.list_moved() then
            local SW, SH = E.screen();
            local _, h = H.list_size();
            local px = max(0, min(100, cfg().gms_x / SW * 100));
            local py = max(0, min(100, (cfg().gms_y + h) / SH * 100));
            H.lp = { ('%.3f'):format(px), ('%.3f'):format(py) };
        end
    end
    if H.lp then for _, id in ipairs({ 'actionlist', 'actionmount' }) do want[id .. '.move'], want[id .. '.x'], want[id .. '.y'] = '1', H.lp[1], H.lp[2]; end end
end
-- ... and the other two places the game opens lists in: Items, and whatever the main menu opens (spells, trusts, abilities, Status, quests).
-- VanaCore's inventory and menucontent: X their left edge, Y their top one
H.PLACES = { { 'gmi', 'inventory', 'Items' }, { 'gmc', 'menucontent', 'Main menu lists' } };
local function put_at(q)                                             -- (where it was dragged to; nil: the game's own place)
    local cg = cfg();
    local x, y = tonumber(cg[q .. '_x']) or -1, tonumber(cg[q .. '_y']) or -1;
    return x >= 0 and y >= 0 and not (x == cg[q .. '_hx'] and y == cg[q .. '_hy']) and { x, y } or nil;
end
H.placed = put_at;
function H.places_want(want)
    local SW, SH = E.screen();
    H.pl = H.pl or {};
    for _, p in ipairs(H.PLACES) do
        if not E.editing() then local at = put_at(p[1]); H.pl[p[1]] = at and { ('%.3f'):format(max(0, min(100, at[1] / SW * 100))), ('%.3f'):format(max(0, min(100, at[2] / SH * 100))) } or nil; end
        local v = H.pl[p[1]];
        if v then want[p[2] .. '.move'], want[p[2] .. '.x'], want[p[2] .. '.y'] = '1', v[1], v[2]; end
    end
end
local ROWS_OF = { gmi = { 'Echo Drops', 'Hi-Potion', 'Instant Warp', 'Prism Powder', 'Remedy', 'Silent Oil', 'Shihei', 'Fire Crystal', 'Ice Crystal', 'Wind Crystal' }, gmc = { 'Cure', 'Cure II', 'Protect', 'Shell', 'Trust', 'Haste', 'Regen', 'Blink', 'Aquaveil', 'Stoneskin' } };
function H.places_edit()                                             -- (Edit layout: a pretend one of each, to drag)
    local cg = cfg();
    local W, HH = H.list_size();
    for i, p in ipairs(H.PLACES) do
        local q = p[1];
        local kx, ky = q .. '_x', q .. '_y';
        local fresh = not put_at(q) and not E.EDIT.drag;
        if fresh then cg[kx], cg[ky] = -1, -1; end
        window('OmniUI Place ' .. q .. '##omni_' .. q, kx, ky, W, HH, function(SW, SH) return SW * 0.006 + (i - 1) * (W + 12), SH * 0.03; end, function(dl, x, y)
            if fresh then cg[q .. '_hx'], cg[q .. '_hy'] = cg[kx], cg[ky]; end
            local k = max(0.7, W / 182);
            ground(dl, x, y, W, HH, 0.97, k);
            O.words(dl, 'omnihead', 18 * k, p[3]:upper(), x + 8 * k, y + 6 * k, WH, 1, 0, W - 16 * k);
            for n = 1, floor((HH - 34 * k) / (17 * k)) do O.words(dl, 'omni', 12.5 * k, ROWS_OF[q][(n - 1) % 10 + 1], x + 12 * k, y + (30 + (n - 1) * 17) * k, SOFT, 1, 0, W - 20 * k); end
        end);
    end
end
local PRETEND = { 'Cure', 'Cure II', 'Cure III', 'Dia', 'Dia II', 'Protect', 'Shell', 'Haste', 'Regen', 'Stoneskin', 'Blink', 'Aquaveil' };
function H.list_edit()                                               -- (Edit layout: a pretend one, to drag)
    local cg = cfg();
    local W, HH = H.list_size();
    local fresh = not H.list_moved() and not E.EDIT.drag;
    if fresh then cg.gms_x, cg.gms_y = -1, -1; end
    window('OmniUI Lists##omni_gms', 'gms_x', 'gms_y', W, HH, function(SW, SH)
        local r = cg.gms_ref;
        if type(r) == 'table' and tonumber(r[1]) and tonumber(r[2]) then return r[1], r[2]; end
        return SW * 0.008, SH * 0.958 - HH;
    end, function(dl, x, y)
        if fresh then cg.gms_hx, cg.gms_hy = cg.gms_x, cg.gms_y; end
        local k = max(0.7, W / 182);
        ground(dl, x, y, W, HH, 0.97, k);
        local rh = 16 * k;
        for i = 1, floor((HH - 12 * k) / rh) do
            local s = PRETEND[(i - 1) % #PRETEND + 1];
            local ry = y + 6 * k + (i - 1) * rh;
            local ok, t = pcall(O.named, s, 48);
            if ok and t then DL.I(dl, t.ptr, x + 8 * k, ry, x + 8 * k + rh - 1, ry + rh - 1, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
            O.words(dl, 'omni', 12.5 * k, s, x + 14 * k + rh, ry - 1, WH, 1, 0, W - 22 * k - rh);
        end
    end);
end
function H.native()
    local cv = vana and vana.config or nil;
    if not (cv and cv.hold) then return false; end
    local on = H.on('omni_compass');
    local want = { ['compass.hide'] = on and '1' or nil, ['clock.hide'] = on and '1' or nil };
    if O.zone and O.zone.name_on() and not H.nozone then want.zonename, want['zonename.region'] = '0', '0'; end   -- (the zone's name: omnizone.lua's)
    if E.C.GM and E.C.GM.on and E.C.GM.on() then want['menu.rows'] = '10'; end   -- (what an NPC or a home point asks: ten choices seen at once, not three)
    if cfg().game_menus ~= false then                                -- (the Status window laid out as the game does it, your name at its top in orange)
        want.status, want['status.jobs'], want['status.itemlevel'], want['status.taller'], want['status.separator'], want['status.colors'] = '1', 'game', '1', '0', '0', '0';
        want['status.name.color'] = '#FF9E2E';
        if cfg().omni_letters ~= false and H.lent then want['status.name.font'], want['status.name.font.family'], want['status.name.font.size'], want['status.name.font.outline'] = 'sharp', 'Montserrat', '15', '2'; end
    end
    pcall(H.list_want, want);
    pcall(H.places_want, want);
    local same = true;
    if cfg().omni_letters ~= false and H.lend() then                 -- (the game's own windows in OmniUI's letters)
        for a, px in pairs({ menu = '12.5', lists = '12.5', help = '12.5', tips = '12.5', buttons = '10', titles = '10', mainmenu = '10', status = '10', gil = '10', profile = '10', equip = '9', ['equip.stats'] = '10' }) do
            want[a .. '.font'], want[a .. '.font.family'], want[a .. '.font.size'] = 'sharp', 'Montserrat', px;
        end
        want['trade.font'] = 'game';                                 -- (a trade, the delivery box: left as the game's, letters too. Its words are set close, by its own letters' widths: wider ones ran into each other)
        if cfg().game_windows == false or not (E.C.GM and E.C.GM.on and E.C.GM.on()) then want['items.font'], want['items.font.family'], want['items.font.size'] = 'sharp', 'Montserrat', '12.5'; else want['items.font'] = 'game'; end   -- (OmniUI writes the names in item lists itself, and reads how faint the game's own letters are to know what is already in a trade: they have to be the game's)
    end
    for k_, v in pairs(want) do if held[k_] ~= v then same = false; end end
    for k_ in pairs(held) do if want[k_] == nil then same = false; end end
    if same then                                                     -- (VanaCore's own zone lighting lets go of everything held each time you change zone: ours taken up again)
        local now = os.clock();
        if now - (H.held_at or -9) < 1 and now >= (H.held_at or -9) then return true; end
        H.held_at = now;
        for k_, v in pairs(want) do
            local a, b = true, v;
            if cv.get then a, b = pcall(cv.get, 'client', k_); end
            if a and tostring(b) ~= v then pcall(cv.hold, 'client', k_, v); H.held_new = now; end
        end
        if on and now - (H.held_new or 0) > 3 then sw.off = nil; H.game_compass(true); end   -- (held, and the compass still drawn: switched off straight)
        return true;
    end
    if next(held) then pcall(cv.release); end
    H.held_at, H.held_new = nil, os.clock();
    local ok = true;
    held = {};
    for k_, v in pairs(want) do held[k_] = v; local a, b = pcall(cv.hold, 'client', k_, v); if k_:find('hide', 1, true) then ok = ok and a and b ~= false; end end
    H.noheld = not ok;
    return ok;
end
function H.game_compass(hide)
    if sw.off == hide then return; end
    if sw.at == nil then
        sw.at = 0;
        pcall(function() sw.at = ashita.memory.find('FFXiMain.dll', 0, '33C0668B81????????483DE3000000', 0x24, 0) or 0; end);
    end
    if sw.at == 0 then return; end
    pcall(function()
        if ashita.memory.read_uint8(sw.at) == (hide and 1 or 0) then ashita.memory.write_uint8(sw.at, hide and 0 or 1); sw.off = hide; end   -- (only if it reads as it should)
    end);
end
local SIGN = { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } };
local ln = { t = 0, n = 0, e = { 0, 0, 0, 0 } };
-- Which way round the camera's numbers run is checked against the way you run: over a minute of running about, the camera
-- is mostly behind you. If another way round fits far better, that one is used from then on.
function H.learn(ent, me, x, z)
    if cfg().oc_auto == false or H.walk_on or ln.done then return; end
    local now = os.clock();
    if now - ln.t < 0.1 then return; end
    ln.t = now;
    local X, Y = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
    local dx, dy = X - (ln.x or X), Y - (ln.y or Y);
    ln.x, ln.y = X, Y;
    local far = math.sqrt(dx * dx + dy * dy);
    if far < 0.2 or far > 3 then return; end                         -- (standing, or a jump: a zone, a teleport)
    local run = math.deg(math.atan2(dx, dy));
    for i, g in ipairs(SIGN) do ln.e[i] = ln.e[i] + abs((run - math.deg(math.atan2(x * g[1], z * g[2])) + 540) % 360 - 180); end
    ln.n = ln.n + 1;
    if ln.n < 300 then return; end
    local was, best = tonumber(cfg().oc_sign) or 1, 1;
    for i = 2, 4 do if ln.e[i] < ln.e[best] then best = i; end end
    if best ~= was and ln.e[best] / ln.n < 40 and ln.e[was] / ln.n > ln.e[best] / ln.n + 40 then cfg().oc_sign = best; E.save(); end
    if ln.e[best] / ln.n < 40 then ln.done = true; else ln.n, ln.e = 0, { 0, 0, 0, 0 }; end
end
function H.heading(ent, me)                                          -- (degrees: 0 north, 90 east)
    if cfg().oc_look ~= 'me' then
        local ok, x, z = pcall(E.view);
        if ok and x and (abs(x) + abs(z)) > 0.001 then
            H.learn(ent, me, x, z);
            local g = SIGN[tonumber(cfg().oc_sign) or 1] or SIGN[1];
            return math.deg(math.atan2(x * g[1], z * g[2])) % 360;
        end
    end
    local yaw = 0;
    pcall(function() yaw = ent:GetLocalPositionYaw(me) or 0; end);
    return math.deg(math.atan2(math.cos(yaw), -math.sin(yaw))) % 360;
end
local function turn(a, b) return (a - b + 540) % 360 - 180; end      -- (from b to a, -180 to 180)
function H.compass()
    local mm = AshitaCore:GetMemoryManager();
    local ent, party = mm:GetEntity(), mm:GetParty();
    local me = party:GetMemberTargetIndex(0) or 0;
    if me == 0 then return; end
    local k = size('oc_size');
    local W, SPAN = floor(640 * k), 180;                             -- (half the horizon in view)
    window('OmniUI Compass##omni_compass', 'oc_x', 'oc_y', W, floor(82 * k), function(SW, SH) return SW / 2 - W / 2, 14; end, function(dl, x, y)
        local lite = O.job();
        local head = H.heading(ent, me);
        local cx, ly, px = x + W / 2, y + floor(30 * k), W / SPAN;
        local function fade(d) return max(0, 1 - (abs(d) / (SPAN / 2)) ^ 2.6); end
        for i = 0, 31 do                                             -- (the line, thinning out to both ends)
            local d1, d2 = -90 + i * 180 / 32, -90 + (i + 1) * 180 / 32;
            local a1, a2 = fade(d1), fade(d2);
            local xa, xb = cx + d1 * px, cx + d2 * px;
            DL.RFM(dl, xa, ly - 1, xb, ly + 3, U4(0, 0, 0, 0.7 * a1), U4(0, 0, 0, 0.7 * a2), U4(0, 0, 0, 0.7 * a2), U4(0, 0, 0, 0.7 * a1));
            DL.RFM(dl, xa, ly, xb, ly + 2, U4(1, 1, 1, 0.85 * a1), U4(1, 1, 1, 0.85 * a2), U4(1, 1, 1, 0.85 * a2), U4(1, 1, 1, 0.85 * a1));
        end
        for d = 0, 345, 15 do
            local t = turn(d, head);
            local a = fade(t);
            if a > 0.02 and abs(t) < 90 then
                local tx, p = floor(cx + t * px + 0.5), PTS[d];
                if p then
                    local big = #p == 1;
                    O.words(dl, 'omnihead', (big and 27 or 18) * k, p, tx, ly + (big and 6 or 9) * k, d == 0 and lite or WH, a, 0.5);
                    DL.RF(dl, tx - 1, ly - 4 * k, tx + 1, ly + 5 * k, U4(1, 1, 1, a), 0);
                else DL.RF(dl, tx, ly + 2, tx + 1, ly + 7 * k, U4(1, 1, 1, 0.65 * a), 0); end
            end
        end
        local X, Y = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
        local function way(idx)                                      -- (where someone is on the line: from the middle, and how far they are)
            local ex, ey = ent:GetLocalPositionX(idx), ent:GetLocalPositionY(idx);
            if not ex or not ey or (ent:GetRenderFlags0(idx) or 0) == 0 then return nil; end
            local dx, dy = ex - X, ey - Y;
            local far = math.sqrt(dx * dx + dy * dy);
            if far < 0.5 then return nil; end
            return turn(math.deg(math.atan2(dx, dy)), head), far;
        end
        if cfg().oc_party ~= false then
            for i = 5, 1, -1 do
                pcall(function()
                    if party:GetMemberIsActive(i) == 0 or party:GetMemberZone(i) ~= party:GetMemberZone(0) then return; end
                    local idx = party:GetMemberTargetIndex(i) or 0;
                    if idx == 0 then return; end
                    local t = way(idx);
                    if t and abs(t) < 88 then local z = 20 * k; job_icon(dl, party:GetMemberMainJob(i), cx + t * px - z / 2, ly - z - 4 * k, z, max(0.25, fade(t))); end
                end);
            end
        end
        pcall(function()                                             -- (your target: a red diamond; behind you, an arrow at that end)
            local idx = E.target();
            if idx == 0 or idx == me then return; end
            local t, far = way(idx);
            if not t then return; end
            local r, c = 6.5 * k, U4(0.95, 0.25, 0.22, 1);
            local edge = abs(t) > 86;
            local tx, ty = cx + max(-86, min(86, t)) * px, ly - 13 * k;
            for q = 1, 2 do
                local z = q == 1 and r + 2 or r;
                local col = q == 1 and U4(0, 0, 0, 0.9) or c;
                if edge then local s = t < 0 and -1 or 1; DL.TF(dl, tx + s * z, ty, tx - s * z * 0.7, ty - z, tx - s * z * 0.7, ty + z, col);
                else DL.TF(dl, tx - z, ty, tx, ty - z, tx + z, ty, col); DL.TF(dl, tx - z, ty, tx + z, ty, tx, ty + z, col); end
            end
            O.words(dl, 'omni', 11 * k, ('%.0f'):format(far), tx, ty - 21 * k, { 1, 0.72, 0.68 }, 1, 0.5);
        end);
        DL.TF(dl, cx - 6 * k, ly - 8 * k, cx + 6 * k, ly - 8 * k, cx, ly - 1, U4(0, 0, 0, 0.9));   -- (the middle: the way you look)
        DL.TF(dl, cx - 4.5 * k, ly - 7 * k, cx + 4.5 * k, ly - 7 * k, cx, ly - 2, U4(lite[1], lite[2], lite[3], 1));
        if cfg().oc_place ~= false then
            local vt = (os.time() - 1009810800) * 25;
            local s = ('%02d:%02d'):format(floor(vt / 3600) % 24, floor(vt / 60) % 60);
            local ok, cell = pcall(E.cell, X, Y);
            if ok and cell then s = s .. '   (' .. cell .. ')'; end
            O.words(dl, 'omni', 12.5 * k, s, cx, ly + 32 * k, SOFT, 1, 0.5);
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

------------------------------------------------------------------ the game's help line, its title and its cost box: out of the top of the screen, and beside the menu instead
local bars = { helpwind = false, titlewin = false };                 -- (the game's windows at the top -> hidden by us)
local HUDW = { partywin = 1, raid1 = 1, raid2 = 1, targetwi = 1, buff = 1, logwin = 1, logwindo = 1, casttime = 1, inline = 1, netstat = 1, mcr1pall = 1, mcr2pall = 1, mcr1long = 1, mcr2long = 1, gaugewin = 1, helpwind = 1, titlewin = 1 };
local HT = { at = -9 };
local items = {};                                                    -- (the game's item descriptions, hidden: drawn as a card beside the menu)
local function said(w)                                               -- (a window's words, a line for each row of them)
    local rows, by = {}, {};
    for _, l in ipairs(w and w.lines or {}) do
        local t = tostring(l.text or ''):gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '');
        if t ~= '' and t ~= 'Help' then
            local key = floor((l.y or 0) / 6 + 0.5);
            if not by[key] then by[key] = {}; rows[#rows + 1] = by[key]; end
            table.insert(by[key], { l.x or 0, #by[key], t });
        end
    end
    for i, r in ipairs(rows) do                                      -- (left to right, however the game wrote them)
        table.sort(r, function(a, b) if a[1] ~= b[1] then return a[1] < b[1]; end return a[2] < b[2]; end);
        local t = {}; for n, q in ipairs(r) do t[n] = q[3]; end
        rows[i] = table.concat(t, ' ');
    end
    return rows;
end
local cov = { at = -9, list = {} };
function H.covered(x, y, w, h)                                       -- (is a window of the game's open over this place?)
    local g = vana and vana.gameui or nil;
    if not (g and g.windows and g.window) then return false; end
    local now = os.clock();
    if now - cov.at > 0.1 or now < cov.at then
        cov.at, cov.list = now, {};
        local menu, all = false, {};
        for _, n in ipairs(g.windows() or {}) do
            if not HUDW[n] and bars[n] ~= true and items[n] ~= true then
                local o = g.window(n);
                if o and not o.closing and (o.w or 0) > 20 and (o.h or 0) > 20 then menu = menu or o.focused; all[#all + 1] = { o.x, o.y, o.w, o.h }; end
            end
        end
        if menu then cov.list = all; end                             -- (only while you're in a menu)
    end
    for _, o in ipairs(cov.list) do if x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + h then return true; end end
    return false;
end
function H.item_rows(w)                                              -- (its lines, top to bottom: { words, color })
    local rows, by = {}, {};
    for _, l in ipairs(w.lines or {}) do
        local t = tostring(l.text or ''):gsub('%c', '');
        if t:match('%S') then
            local key = nil;
            for _, r in ipairs(rows) do if math.abs(r.y - (l.y or 0)) < 6 then key = r; end end
            if not key then key = { y = l.y or 0 }; rows[#rows + 1] = key; end
            key[#key + 1] = { l.x or 0, (t:gsub('^%s+', ''):gsub('%s+$', '')), l.color };
        end
    end
    table.sort(rows, function(a, b) return a.y < b.y; end);
    for i, r in ipairs(rows) do
        table.sort(r, function(a, b) return a[1] < b[1]; end);
        local t = {}; for q, p in ipairs(r) do t[q] = p[2]; end
        local c = tostring(r[1][3] or ''):match('^#(%x%x%x%x%x%x)');
        rows[i] = { table.concat(t, '  '), c and { tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 } or nil };
    end
    return rows;
end
local known = {};
local function costs(w)                                              -- (the little box of what a skill or spell costs: it always has a number. The map's own window has the place's name and none: never hidden)
    if tostring(w.name or ''):find('map', 1, true) then return false; end
    for _, l in ipairs(w.lines or {}) do if tostring(l.text):find('%d') then return true; end end
    return false;
end
local function item_of(name)                                         -- (-> its number, rare, exclusive)
    if known[name] == nil then
        known[name] = false;
        pcall(function()
            local rm = AshitaCore:GetResourceManager();
            local it = rm:GetItemByName(name, 0) or rm:GetItemByName((name:gsub('^[Ss]croll of ', ''):gsub(' [Ss]chema$', '')), 0);   -- (its card says Scroll of ... or ... Schema, its name doesn't)
            if it and (it.Id or 0) > 0 then local f = tonumber(it.Flags) or 0; known[name] = { it.Id, floor(f / 0x8000) % 2 == 1, floor(f / 0x4000) % 2 == 1 }; end
        end);
    end
    return known[name] or nil;
end
local function tip_mine(q) local cg = cfg(); return cg.tip_at == 'mine' and (tonumber(cg[q .. '_x']) or -1) >= 0 and (tonumber(cg[q .. '_y']) or -1) >= 0; end   -- (put somewhere by hand)
local TIP_HOME = { tip = function(SW, SH) return SW * 0.62, SH * 0.06; end, tipi = function(SW, SH) return SW * 0.62, SH * 0.06 + 96 * max(0.8, SH / 1080); end };
function H.item_card(T, b, SW, SH, k, edit)
    local rows = T.item.rows;
    if #rows == 0 then return; end
    local cg = cfg();
    local W, HH = HT.iw or floor(330 * k), HT.ih or floor(120 * k);
    local top = (HT.t_y or b.y) + ((T.text ~= '' or T.info ~= '') and (HT.h or 0) + 10 * k or 0);
    local X = b.x + b.w + 14 * k; if X + W > SW - 4 then X = max(4, b.x - W - 14 * k); end
    local Y = max(4, min(SH - HH - 4, top));
    if tip_mine('tipi') then X, Y = max(4, min(SW - W - 4, cg.tipi_x)), max(4, min(SH - HH - 4, cg.tipi_y)); end
    cg._oi_x, cg._oi_y = floor(X), floor(Y);
    window(edit and 'OmniUI Item card place##omni_tipi' or 'OmniUI Item info##omni_iteminfo', edit and 'tipi_x' or '_oi_x', edit and 'tipi_y' or '_oi_y', edit and W or 1, edit and HH or 1, edit and TIP_HOME.tipi or function() return X, Y; end, function(dw, wx, wy)
        local dl = edit and dw or imgui.GetForegroundDrawList();
        local x, y = floor(edit and wx or X), floor(edit and wy or Y);
        local lite = O.job();
        local px = 14 * k;
        local name = rows[1][1];
        local it = item_of(name);
        local spell = name;
        if not it or not name:find('^[Ss]croll of ') then            -- (whatever its card is called: the spell it teaches has the item's name)
            local all = {}; for i = 2, #rows do all[#all + 1] = rows[i][1]; end
            all = table.concat(all, ' '):gsub('%s+', ' ');
            local n = all:match('Teaches the %a+ magic (.-)%.') or all:match('Teaches the %a+ (.-)%.');
            if n then spell = n; it = it or item_of(n); end
        end
        local z = floor(46 * k);
        local w = O.width('omnihead', 26 * k, name) + z + (it and it[2] and 52 * k or 0) + (it and it[3] and 34 * k or 0) + 44 * k;
        for i = 2, #rows do w = max(w, O.width('omni', px, rows[i][1]) + 30 * k); end
        local learn, lc = nil, nil;                                  -- (a scroll: do you know it, can you learn it)
        if not edit and E.C.GM and E.C.GM.scroll then
            local oks, how, job, lv, have = pcall(E.C.GM.scroll, spell);
            if oks and how then
                learn = how == 'known' and 'You know this spell.' or how == 'now' and 'You can learn this now.' or how == 'as' and ('You can learn this as %s.'):format(job)
                    or how == 'no' and ("Your job can't learn this. %s %d."):format(job, lv) or have > 0 and ('Needs %s %d. Yours is %d.'):format(job, lv, have) or ('Needs %s %d.'):format(job, lv);
                lc = ({ known = { 0.42, 0.95, 0.50 }, now = { 1.0, 0.90, 0.25 }, later = WH })[how] or GREY;
                w = max(w, O.width('omni', px, learn) + 30 * k);
            end
        end
        w = floor(min(SW * 0.5, w));
        local h = floor(z + 24 * k + max(0, #rows - 2) * 20 * k + 8 * k + (learn and 26 * k or 0));
        HT.iw, HT.ih = w, h;
        shadow(dl, x, y, w, h);
        H.tools.ground(dl, x, y, w, h, 0.98, k);
        DL.RF(dl, x + 12 * k, y + 11 * k, x + 12 * k + z, y + 11 * k + z, U4(0.033, 0.076, 0.144, 1), 0);
        local t = it and E.item_icon(it[1]) or nil;
        if t then DL.I(dl, t.ptr, x + 14 * k, y + 13 * k, x + 10 * k + z, y + 9 * k + z, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        DL.R(dl, x + 12 * k, y + 11 * k, x + 12 * k + z, y + 11 * k + z, U4(lite[1], lite[2], lite[3], 0.9), 0, 0, 1);
        local tx, rx = x + z + 24 * k, x + w - 12 * k;
        local function badge(s, c) local bw = floor(O.width('omni', 11 * k, s) + 12 * k); rx = rx - bw; DL.RF(dl, rx, y + 13 * k, rx + bw, y + 31 * k, U4(c[1], c[2], c[3], 1), 0); DL.R(dl, rx, y + 13 * k, rx + bw, y + 31 * k, U4(0, 0, 0, 1), 0, 0, 1); O.words(dl, 'omni', 11 * k, s, rx + bw / 2, y + 14.5 * k, WH, 1, 0.5); rx = rx - 4 * k; end
        if it and it[3] then badge('Ex', { 0.10, 0.45, 0.28 }); end
        if it and it[2] then badge('Rare', { 0.62, 0.42, 0.05 }); end
        two(dl, 26 * k, name, tx, y + 9 * k, lite, 1, rx - tx - 4 * k);
        if rows[2] then O.words(dl, 'omni', 13 * k, rows[2][1], tx, y + 37 * k, SOFT, 1, 0, x + w - 12 * k - tx); end
        for i = 3, #rows do
            local c = rows[i][2];
            local wait = rows[i][1]:find('^<%d+/%d+%s.*%d:%d%d') ~= nil;   -- ("<1/1 1:20:22/[20:00:00, 0:05]>": its charges, and how long until it can be used)
            if c then local hi, lo = max(c[1], c[2], c[3]), min(c[1], c[2], c[3]); if hi < 0.35 or hi - lo < 0.18 then c = nil; end end
            O.words(dl, 'omni', px, rows[i][1], x + 14 * k, y + z + 22 * k + (i - 3) * 20 * k, wait and O.CYAN or c or WH, 1, 0, w - 26 * k);
        end
        if learn then DL.RF(dl, x + 14 * k, y + h - 30 * k, x + w - 14 * k, y + h - 29 * k, U4(0.75, 0.80, 0.88, 0.25), 0); O.words(dl, 'omni', px, learn, x + 14 * k, y + h - 25 * k, lc, 1, 0, w - 26 * k); end
        if edit then return w, h; end
        return 1, 1;
    end);
    cg._oi_x, cg._oi_y = nil, nil;
end
-- What the game and the server say, the last few lines: a training regime's page says who to defeat and what it pays in the chat, just
-- before it asks. Those lines are shown with the question (gamemenus_draw.lua)
local TOLD = {};
local REG = { 'defeat the following', 'instructs you', 'training regime', 'level range', 'training area', 'members? of the .+ family', 'members? of .+ family', 'designated target' };
function H.is_regime(s) s = s:lower(); for _, p in ipairs(REG) do if s:find(p) then return true; end end return false; end
function H.bare(s) return (s:gsub('[\1\2]', ''):gsub('^%s+', ''):gsub('^%[%d%d?:%d%d[^%]]-%]%s*', ''):gsub('%s+$', '')); end   -- (a line without another addon's "[08:43:48]" before it: the same line, sent again)
function H.note_line(mode, s)
    if type(s) ~= 'string' or (mode >= 1 and mode <= 15) or mode == 213 or mode == 214 then return; end
    for part in s:gsub('\7', '\n'):gmatch('[^\n]+') do
        part = H.bare(part);
        if part ~= '' then
            local same = false;
            for _, q in ipairs(TOLD) do if q.s == part and os.clock() - q.t < 2 then same = true; end end   -- (the same line, told twice)
            if not same then TOLD[#TOLD + 1] = { t = os.clock(), s = part, mode = mode }; if #TOLD > 30 then table.remove(TOLD, 1); end end
        end
    end
end
function H.told() return TOLD; end
-- Fields and Grounds of Valor in the chat: how far along you are, always in All and in a colour of its own (\3 orange, \4 blue, \5 back)
local vl = { t = -9, a = 0, b = 0, at = -9 };
local function regime_line(a, b)
    vl.a, vl.b, vl.at = a, b, os.clock();
    H.vf = { t = vl.at, a = a, b = b };
    return ('\3Training regime  %d / %d\5  %s'):format(a, b, a >= b and 'All of them defeated!' or (b - a) .. ' to go');
end
local function told_now(a, b) return vl.a == a and vl.b == b and os.clock() - vl.at < 3; end
local vsaid = {};                                                    -- (what the server said about it, for /omni menus info)
function H.vsay(s) vsaid[#vsaid + 1] = { t = os.clock(), s = s }; if #vsaid > 40 then table.remove(vsaid, 1); end end
function H.vsaid() return vsaid; end
function H.valor_msg(m, a, b)                                        -- (the server's own message: 558 one more defeated, a of b)
    a, b = tonumber(a) or 0, tonumber(b) or 0;
    if (m >= 550 and m <= 650) or (b > 1 and b <= 20 and a <= b) then H.vsay(('message %d: %d, %d'):format(m, a, b)); end
    if m ~= 558 or a < 1 or b < 1 or a > b or b > 60 or told_now(a, b) then return nil; end
    return regime_line(a, b);
end
function H.valor(line)                                               -- (a line of the chat -> how it is written; '': said already; nil: nothing to do with it)
    local s = line:gsub('[\1\2]', '');
    local low = s:lower();
    local now = os.clock();
    local a, b = low:match('progress:%s*(%d+)%s*/%s*(%d+)');
    local mark = low:find('designated target', 1, true) ~= nil or low:find('regime target', 1, true) ~= nil;
    if a or mark or H.is_regime(low) or low:find('regime', 1, true) or low:find('prowess', 1, true) then H.vsay(('line: %s'):format(s)); end
    if mark then vl.t = now; end
    if a and (mark or now - vl.t < 3 or low:find('%(%s*progress') or low:find('regime', 1, true)) then   -- (Records of Eminence says it with no bracket)
        a, b = tonumber(a), tonumber(b);
        if told_now(a, b) then return ''; end
        return regime_line(a, b);
    end
    if mark then                                                     -- (its count comes right after, or came just before; none at all: the words themselves, never lost)
        if now - vl.at < 3 then return ''; end
        return '\3Training regime\5  one more defeated';
    end
    if low:find('completed the training regime', 1, true) or low:find('completed your training regime', 1, true) then H.vf = { t = now, a = vl.b, b = vl.b, done = true }; return '\3Training regime complete!\5'; end
    if low:find('training regime', 1, true) then return (s:gsub('([Tt]raining regime)', '\3%1\5')); end
    if low:find('%d+ tabs?%f[%A]') and (low:find('obtain') or low:find('total')) then return (s:gsub('(%d[%d,]*)', '\3%1\5')); end
    if H.is_regime(low) then return (s:gsub('(%d+[~%-]?%d*)', '\3%1\5')); end
    return nil;
end
-- ... and big on the screen for a moment: how many are down, and when it is finished
function H.valor_flash()
    local edit = E.editing();
    local f = edit and { t = os.clock() - 0.6, a = 3, b = 6 } or H.vf;
    if not f or cfg().omni_valor == false then return; end
    local age, stay = os.clock() - f.t, f.done and 5 or 3.2;
    if age > stay or age < 0 then H.vf = nil; return; end
    local a = min(1, age / 0.18) * min(1, (stay - age) / 0.6);
    local k = size('vf_size');
    local pop = 1 + 0.35 * (1 - min(1, age / 0.22)) ^ 2;             -- (it lands: a little too big, then its size)
    local W, HH = floor(420 * k), floor(96 * k);
    window('OmniUI Training regime##omni_valor', 'vf_x', 'vf_y', W, HH, function(SW, SH) return (SW - W) / 2, SH * 0.38; end, function(dl, x, y)
        local cx, full = x + W / 2, f.done or f.a >= f.b;
        local c = full and { 0.45, 0.95, 0.50 } or O.ORANGE[1];
        local e0, e1 = U4(0.02, 0.07, 0.13, 0), U4(0.02, 0.07, 0.13, 0.80 * a);
        DL.RFM(dl, x, y, cx, y + HH, e0, e1, e1, e0); DL.RFM(dl, cx, y, x + W, y + HH, e1, e0, e0, e1);
        O.words(dl, 'omnihead', 22 * k, 'TRAINING REGIME', cx, y + 8 * k, WH, a, 0.5);
        local px = 44 * k * pop;
        O.words(dl, 'omnihead', px, f.done and 'COMPLETE' or ('%d / %d'):format(f.a, f.b), cx, y + 54 * k - px / 2, c, a, 0.5);
        local bx, bw, by = cx - 130 * k, 260 * k, y + 82 * k;        -- (one piece of the line for each to defeat)
        local n = max(1, f.b); local g = n > 1 and 3 * k or 0; local w = (bw - g * (n - 1)) / n;
        for i = 1, n do
            local x0 = bx + (i - 1) * (w + g);
            local on = f.done or i <= f.a;
            local new = i == f.a and not f.done and max(0, 1 - age / 0.7) or 0;
            DL.RF(dl, x0 - 1, by - 1, x0 + w + 1, by + 6 * k + 1, U4(0, 0, 0, 0.9 * a), 0);
            DL.RF(dl, x0, by, x0 + w, by + 6 * k, on and U4(c[1] + (1 - c[1]) * new, c[2] + (1 - c[2]) * new, c[3] + (1 - c[3]) * new, a) or U4(0.13, 0.24, 0.36, a), 0);
        end
        return W, HH;
    end);
end
-- A Magic Burst that landed: how much it did, and the spell. (omnitarget.lua's read_action tells of it)
local bu = nil;
local function commas(n) local s = tostring(floor(n)); while true do local r, q = s:gsub('^(%d+)(%d%d%d)', '%1,%2'); s = r; if q == 0 then return s; end end end
local function spell_name(id)
    local n = nil;
    if id then pcall(function() n = AshitaCore:GetResourceManager():GetSpellById(id).Name[1]; end); end
    return type(n) == 'string' and n or '';
end
local seen = { packet = 0, line = 0 };
local function same_name(a, b) return a:gsub('[^%w]', ''):lower() == b:gsub('[^%w]', ''):lower(); end
local function my_burst() local n = ''; pcall(function() n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end); return n; end
-- It is told twice: by the battle message, and by its line in the chat (whoever writes it: the game or SimpleLog). Whichever comes first shows it
local function burst_add(name, me, spell, amount, what, via)
    local now, n = os.clock(), tonumber(amount) or 0;
    if n <= 0 then return; end
    seen[via] = seen[via] + 1;
    if not me and bu and bu.me and now - bu.t < 1.5 then return; end   -- (yours is not pushed off by another's)
    if bu and same_name(bu.by, name) and now - bu.t < 1.5 and now >= bu.t and bu.via ~= via then
        if via == 'line' then return; end                            -- (shown already)
        bu.n, bu.via, bu.what = n, via, what;                        -- (the line came first: the message's own number, the others it hit are added to it)
        if spell ~= '' then bu.name = spell; end
        return;
    end
    if bu and same_name(bu.by, name) and bu.name == spell and bu.via == via and now - bu.t < 0.25 then bu.n = bu.n + n; return; end   -- (one spell on several of them: all of it together)
    bu = { t = now, by = name, name = spell, n = n, what = what, me = me, who = me and '' or name, via = via };
end
function H.burst_hit(actor, spell, amount, what)
    local party = AshitaCore:GetMemoryManager():GetParty();
    local me, who = actor == party:GetMemberServerId(0), '';
    if not me then pcall(function()                                  -- (your avatar's or wyvern's is yours)
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        local pet = ent:GetPetTargetIndex(party:GetMemberTargetIndex(0));
        me = pet ~= nil and pet ~= 0 and ent:GetServerId(pet) == actor;
    end); end
    if me then who = my_burst();
    else
        if cfg().bu_who ~= 'party' then return; end
        for i = 1, 17 do if party:GetMemberIsActive(i) == 1 and party:GetMemberServerId(i) == actor then who = party:GetMemberName(i) or ''; end end
        if who == '' then return; end
    end
    burst_add(who, me, spell_name(spell), amount, what, 'packet');
end
local cast = { t = -9 };
local WHAT = { HP = 'HP drained', MP = 'MP drained', TP = 'TP drained' };
function H.burst_line(line)
    local said_ = tostring(line or ''):gsub('[\1\2]', ''):gsub('\7', '\n');
    for part in said_:gmatch('[^\n]+') do
        part = H.bare(part);
        local by, sp = part:match('^(.-) casts (.-)%.');
        if by then cast = { t = os.clock(), by = by, spell = sp }; end
        if part:find('Magic Burst!', 1, true) then
            local who, n, kind, spell = part:match('^%[(%D.-)%] (%d+) ?([HMT]?P?) ?Magic Burst! (.-) > ');   -- "[Paradoxical] 188 Magic Burst! Fire > DeathJacket"
            if not who then who, n, kind, spell = part:match('^%[%d+%] %[(.-)%] (%d+) ?([HMT]?P?) ?Magic Burst! (.-) > '); end
            if not who and os.clock() - cast.t < 3 then              -- "Magic Burst! The Death Jacket takes 188 points of damage."
                n = part:match('Magic Burst!.- takes (%d+) points? of damage');
                if not n then n, kind = part:match('Magic Burst! (%d+) ([HMT]P) drained'); end
                if n then who, spell = cast.by, cast.spell; end
            end
            if who and n then
                local mine, owner = my_burst(), who:match('%((.-)%)');
                local me = mine ~= '' and (same_name(who, mine) or (owner ~= nil and same_name(owner, mine)));
                local ok = me;
                if not me and cfg().bu_who == 'party' then
                    local party = AshitaCore:GetMemoryManager():GetParty();
                    for i = 1, 17 do if party:GetMemberIsActive(i) == 1 and same_name(party:GetMemberName(i) or '', who) then ok = true; end end
                end
                if ok then burst_add(me and mine or who, me, spell or '', n, WHAT[kind or ''] or 'damage', 'line'); end
            end
        end
    end
end
function H.burst_test()                                              -- (/omni burst: a sample, and whether any have been seen)
    bu = { t = os.clock(), by = '', name = 'Blizzard III', n = 1284, what = 'damage', me = true, who = '', via = 'packet' };
    return ('OmniUI %s. Magic bursts on screen: %s. Seen since it loaded: %d in the battle messages, %d in the chat. Last moves: %s'):format(tostring(addon and addon.version or ''), cfg().omni_burst == false and 'off (/omni edit)' or 'on', seen.packet, seen.line, C.fight_said and C.fight_said() or '');
end
function H.burst()
    local edit = E.editing();
    local f = edit and { t = os.clock() - 0.9, n = 1284, what = 'damage', name = 'Blizzard III', who = '' } or bu;
    if not f or cfg().omni_burst == false then return; end
    local age, stay = os.clock() - f.t, 2.8;
    if age > stay or age < 0 then bu = nil; return; end
    local a = min(1, age / 0.08) * min(1, (stay - age) / 0.5);
    local k = size('bu_size');
    local W, HH = floor(260 * k), floor(84 * k);
    window('OmniUI Magic burst##omni_burst', 'bu_x', 'bu_y', W, HH, function(SW, SH) return (SW - W) / 2, SH * 0.22; end, function(dl, x, y)
        local up = min(1, max(0, age - 0.05) / 0.35);                -- (the number runs up to what it did)
        local big, small = 50 * k, 22 * k;
        local word = f.what:upper();
        local x0 = x + (W - O.width('omnihead', big, commas(f.n)) - 8 * k - O.width('omnihead', small, word)) / 2;   -- (in the middle, by its last number: it holds still while it runs)
        local s = commas(up >= 1 and f.n or f.n * (1 - (1 - up) ^ 3));
        O.words(dl, 'omnihead', big, s, x0, y + 4 * k, WH, a, 0);
        O.words(dl, 'omnihead', small, word, x0 + O.width('omnihead', big, commas(f.n)) + 8 * k, y + 27 * k, O.ORANGE[1], a, 0);
        local under = f.name or '';
        if (f.who or '') ~= '' then under = f.who .. (under ~= '' and '   ' .. under or ''); end
        if under ~= '' then O.words(dl, 'omni', 14 * k, under, x0, y + 58 * k, { 0.55, 1.0, 0.80 }, a, 0); end
        return W, HH;
    end);
end
local rg = {};
function H.regime(said_)                                             -- (a question -> the lines that came with it, or nil: not one about a regime)
    if type(said_) ~= 'string' or not said_:lower():find('regime') then return nil; end
    local now = os.clock();
    if rg.said ~= said_ or now - rg.at > 0.5 or now < rg.at or (now - rg.t0 < 1 and rg.n ~= #TOLD) then
        local l, from = {}, 1;
        for _, q in ipairs(TOLD) do
            if now - q.t < 8 and not said_:find(q.s, 1, true) and ((q.mode < 20 or q.mode > 120) or H.is_regime(q.s)) then
                l[#l + 1] = q.s;
                if q.s:lower():find('following') or q.s:lower():find('instructs') then from = #l; end   -- (another page looked at just before: only this one)
            end
        end
        if from > 1 and l[from]:find('^%l') then from = from - 1; l[from] = l[from] .. ' ' .. table.remove(l, from + 1); end   -- (one sentence sent as two lines)
        local out = {}; for i = from, min(#l, from + 9) do out[#out + 1] = l[i]; end
        rg = { said = said_, t0 = rg.said == said_ and rg.t0 or now, lines = #out > 0 and out or (rg.said == said_ and rg.lines or nil), n = #TOLD };
    end
    rg.at = now;
    return rg.lines;
end
-- What the help line says, whole. A long one rolls past in the game (and round again), a piece at a time: a card that copied it would never
-- stand still. So: the game's own words for the skill or spell in the list, once what is showing is a piece of them; anything else shows as it
-- began until all of it has gone by once, then whole (and is known from then on)
local roll = { known = {} };
local function bare(t) return (t:gsub('[^%w]', '')); end
local function told_of(name)                                         -- (a skill's or spell's description, on one line)
    local d = nil;
    pcall(function()
        local rm = AshitaCore:GetResourceManager();
        for _, get in ipairs({ 'GetAbilityByName', 'GetSpellByName' }) do
            local r = rm[get](rm, name, 0);
            local t = r and r.Description and r.Description[1];
            if type(t) == 'string' and #t > 20 then d = d or {}; d[#d + 1] = t:gsub('\129\96', '~'):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', ''); end
        end
    end);
    return d;
end
function H.whole(text, names)
    if #text < 24 then roll.first, roll.acc, roll.full = nil, nil, nil; return text; end
    local v = bare(text);
    if roll.data and #v > 12 and roll.data[2]:find(v, 1, true) then return roll.data[1]; end
    roll.data = nil;
    if text ~= roll.tried then
        roll.tried = text;
        for _, n in ipairs(names or {}) do
            if roll.known[n] == nil then roll.known[n] = told_of(n) or false; end
            for _, d in ipairs(roll.known[n] or {}) do
                local b = bare(d);
                if not d:find('[\128-\255]') and #v > 12 and (b .. b):find(v, 1, true) then roll.data = { d, b .. b }; roll.first = nil; return d; end
            end
        end
    end
    local acc = roll.first and roll.acc or nil;
    if acc then
        if text == roll.first and #acc == #text then return roll.full or text; end
        local all = roll.full and (roll.full .. ' ' .. roll.full) or nil;
        if all and #v > 12 and bare(all):find(v, 1, true) then return roll.full; end
        local add = nil;
        if acc:sub(-#text) == text then add = '';
        else for l = min(#text - 1, #acc), max(12, floor(#text * 0.6)), -1 do if acc:sub(-l) == text:sub(1, l) then add = text:sub(l + 1); break; end end end
        if add and not roll.full then
            roll.acc = acc .. add;
            local p = roll.acc:find(roll.first:sub(1, 24), #roll.first, true);   -- (round again: that was all of it)
            if p then roll.full = roll.acc:sub(1, p - 1):gsub('%s+', ' '):gsub(' $', ''); roll['=' .. roll.first] = roll.full; end
            return roll.full or roll.first;
        end
        if #acc > #roll.first and text:sub(1, 24) == roll.first:sub(1, 24) then   -- (back at its beginning at once: the end was seen too)
            roll.full = acc; roll['=' .. roll.first] = acc; return acc;
        end
    end
    roll.first, roll.acc, roll.full = text, text, roll['=' .. text];
    return roll.full or text;
end
function H.read_help()
    local g = vana.gameui;
    local SW, SH = E.screen();
    local T = { info = {}, boxes = {} };
    local menu = nil;
    for _, n in ipairs(g.windows() or {}) do
        local w = g.window(n);
        if w and not w.closing then
            if w.focused and not HUDW[n] then menu = n; T.w = w; end
            if bars[n] ~= nil and n ~= 'helpwind' and n ~= 'titlewin' then T.info[#T.info + 1] = w;
            elseif n == 'iteminfo' or n:find('^item[%dx]') then
                if not items[n] then items[n] = true; pcall(g.hide, n); end
                if w.lines and #w.lines > 0 then T.item = w; end
            elseif not HUDW[n] and n:find('map', 1, true) then T.map = T.map or n ~= 'map0';   -- (the game's map is up)
            elseif not HUDW[n] and not w.focused and #(w.rows or {}) == 0 and w.drawn and costs(w) and (w.x > SW * 0.80 or w.x < SW * 0.16) and w.y < SH * 0.06 and w.h < SH * 0.10 and w.w < SW * 0.16 then
                bars[n] = true; pcall(g.hide, n);                    -- (the little box at the top right: what a skill or spell costs)
                T.info[#T.info + 1] = w;
            elseif not HUDW[n] then T.boxes[#T.boxes + 1] = { w.x, w.y, w.w, w.h }; end
        end
    end
    H.menu_now = menu;
    if not menu or (T.map and (menu == 'query' or menu == 'gmtell')) then return nil; end   -- (where will you go: the map shows it, nothing of ours over it)
    T.title = table.concat(said(g.window('titlewin')), ' ');
    T.text = table.concat(said(g.window('helpwind')), ' ');
    local names, cy = {}, nil;                                        -- (the picked one's name first, then the rest of the list's)
    for _, r in ipairs(T.w.rows or {}) do if r.cursor then cy = r.y + (r.h or 16) / 2; end end
    for _, l in ipairs(T.w.lines or {}) do
        local n = tostring(l.text or ''):gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '');
        if #n > 2 and n:find('%a') then if cy and math.abs((l.y or 0) + (l.h or 16) / 2 - cy) < 9 then table.insert(names, 1, n); else names[#names + 1] = n; end end
    end
    T.text = H.whole(T.text, names);
    for i, w in ipairs(T.info) do T.info[i] = table.concat(said(w), '   '); end
    T.info = table.concat(T.info, '   ');
    T.info = T.info:gsub('^(%d+)%s*MP%s*Cost', 'MP Cost %1'):gsub('MP%s*Cost%s*', 'MP cost '):gsub('(%d+) (%d) (%d) Next', 'Next %1 %2 %3'):gsub('Next%s*(%d+)%s*:?%s*(%d)%s*(%d)', 'Next %1:%2%3'):gsub('%s*Next 0+:00', '');   -- (what it costs, and how long until it's ready)
    if T.item then T.item = { rows = H.item_rows(T.item) }; end
    if T.text == '' and T.info == '' and not T.item then return nil; end
    T.box = E.C.GM and E.C.GM.box and E.C.GM.box(menu) or T.w;
    local y0, y1 = 1e9, -1e9;
    for _, r in ipairs(T.w.rows or {}) do y0, y1 = min(y0, r.y), max(y1, r.y + (r.h or 16)); if r.cursor then T.cy = r.y; end end
    if T.cy and T.box ~= T.w and y1 > y0 then T.cy = T.box.y + 16 + (T.box.h - 32) * (T.cy - y0) / (y1 - y0); end   -- (our own menu can stand elsewhere than the game's: beside the choice in ours)
    return T;
end
function H.help()
    local g = vana and vana.gameui or nil;
    if not (g and g.hide and g.window and g.windows) then return; end
    local off = cfg().omni_helpbar ~= true;
    for n, hid in pairs(bars) do if hid ~= off then bars[n] = off; pcall(off and g.hide or g.show, n); end end
    for n, hid in pairs(items) do if hid ~= off then items[n] = off; pcall(off and g.hide or g.show, n); end end
    if E.editing() then HT.t = nil; if off then H.tip_edit(); end return; end
    HT.was = nil;
    if not off or cfg().omni_tip == false then HT.t = nil; if off then local ok, t = pcall(H.read_help); end return; end
    local now = os.clock();
    if now - HT.at > 0.05 or now < HT.at then HT.at = now; local ok, t = pcall(H.read_help); HT.t = ok and t or nil; end
    local T = HT.t;
    if not T then return; end
    local k = max(0.5, (tonumber(cfg().scale) or 1) * (tonumber(cfg().tip_size) or 1));
    local W, HH = HT.w or floor(300 * k), HT.h or floor(60 * k);
    local SW, SH = E.screen();
    local b, best, X, Y = T.box, nil, 0, 0;
    local cy = (T.cy or b.y) - 10 * k;
    for i, p in ipairs({ { b.x + b.w + 14 * k, cy }, { b.x - W - 14 * k, cy }, { b.x, b.y - HH - 12 * k }, { b.x, b.y + b.h + 12 * k } }) do
        local px, py = max(4, min(SW - W - 4, p[1])), max(4, min(SH - HH - 4, p[2]));
        local bad = i;
        T.boxes[#T.boxes + 1] = { b.x, b.y, b.w, b.h };
        for _, o in ipairs(T.boxes) do bad = bad + max(0, min(px + W, o[1] + o[3]) - max(px, o[1])) * max(0, min(py + HH, o[2] + o[4]) - max(py, o[2])); end
        T.boxes[#T.boxes] = nil;
        if not best or bad < best then best, X, Y = bad, px, py; end
    end
    HT.t_y = floor(Y);
    if T.item then H.item_card(T, b, SW, SH, k); end
    if T.text == '' and T.info == '' then return; end
    H.help_card(T, X, Y, W, HH, SW, SH, k);
end
-- Edit layout: a sample of each, to drag where they should be. Dragging one puts them where you left them from then on
function H.tip_edit()
    local cg = cfg();
    if cg.omni_tip == false then return; end
    local SW, SH = E.screen();
    local k = max(0.5, (tonumber(cg.scale) or 1) * (tonumber(cg.tip_size) or 1));
    H.help_card({ title = 'Menu tooltip', text = 'What the menu you are in says shows here. Drag it where you want it.', info = '' }, 0, 0, HT.w or floor(300 * k), HT.h or floor(60 * k), SW, SH, k, true);
    H.item_card({ item = { rows = { { 'Item card' }, { 'What you point at in a list' }, { 'DEF:1  HP+5' }, { 'Lv.1 All Jobs' } } }, text = '', info = '' }, { x = 0, y = 0, w = 0, h = 0 }, SW, SH, k, true);
    local now, was = { cg.tip_x, cg.tip_y, cg.tipi_x, cg.tipi_y }, HT.was;
    if was and imgui.IsMouseDown(0) then
        for i = 1, 4 do if was[i] >= 0 and now[i] >= 0 and math.abs(was[i] - now[i]) > 0.5 and cg.tip_at ~= 'mine' then cg.tip_at = 'mine'; H.dirty = os.clock(); end end
    end
    HT.was = now;
end
function H.help_card(T, X, Y, W, HH, SW, SH, k, edit)
    local cg = cfg();
    if tip_mine('tip') then X, Y = max(4, min(SW - W - 4, cg.tip_x)), max(4, min(SH - HH - 4, cg.tip_y)); end
    cg._oh_x, cg._oh_y = floor(X), floor(Y);
    window(edit and 'OmniUI Tooltip place##omni_tip' or 'OmniUI Help##omni_help', edit and 'tip_x' or '_oh_x', edit and 'tip_y' or '_oh_y', W, HH, edit and TIP_HOME.tip or function() return X, Y; end, function(dw, x, y)
        local dl = edit and dw or imgui.GetForegroundDrawList();
        if edit then x, y = floor(x), floor(y); else x, y = floor(X), floor(Y); end
        local lite = O.job();
        local px, most = 13.5 * k, 330 * k;
        if HT.key ~= T.text .. k then                                -- (measured when the words change)
            HT.key, HT.lines, HT.lw = T.text .. k, {}, 0;
            if T.text ~= '' then
                local line = '';
                for word in T.text:gmatch('%S+') do
                    local t = line == '' and word or (line .. ' ' .. word);
                    if line ~= '' and O.width('omni', px, t) > most then HT.lines[#HT.lines + 1] = line; line = word; else line = t; end
                end
                HT.lines[#HT.lines + 1] = line;
            end
            for _, l in ipairs(HT.lines) do HT.lw = max(HT.lw, O.width('omni', px, l)); end
        end
        local tw, iw = O.width('omnihead', 20 * k, T.title), T.info ~= "" and O.width('omni', px, T.info) or 0;
        local w = floor(max(HT.lw, tw + (iw > 0 and iw + 22 * k or 0), 90 * k) + 24 * k);
        local h = floor((T.title ~= '' or iw > 0) and 32 * k or 9 * k) + #HT.lines * floor(18 * k) + floor(7 * k);
        HT.w, HT.h = w, h;
        shadow(dl, x, y, w, h);
        local p, q = U4(0.055, 0.190, 0.305, 0.98), U4(0.030, 0.075, 0.150, 0.98);
        DL.RFM(dl, x, y, x + w, y + h, p, p, q, q);
        DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 1), 0, 0, 1);
        DL.RF(dl, x, y, x + floor(4 * k), y + h, U4(lite[1], lite[2], lite[3], 1), 0);
        if T.title ~= '' then two(dl, 20 * k, T.title, x + 13 * k, y + 6 * k, lite, 1); end
        if iw > 0 then
            local cost, next_ = T.info:match('^(.-)(Next %d+:%d%d.*)$');
            if next_ then
                O.words(dl, 'omni', px, next_, x + w - 10 * k, y + 8 * k, O.CYAN, 1, 1);
                if cost ~= '' then O.words(dl, 'omni', px, cost, x + w - 10 * k - iw, y + 8 * k, GOLD, 1, 0); end
            else O.words(dl, 'omni', px, T.info, x + w - 10 * k, y + 8 * k, GOLD, 1, 1); end
        end
        local ty = y + ((T.title ~= '' or iw > 0) and 32 * k or 8 * k);
        for i, l in ipairs(HT.lines) do O.words(dl, 'omni', px, l, x + 13 * k, ty + (i - 1) * floor(18 * k), WH, 1, 0); end
        if edit then return w, h; end
        return 1, 1;
    end);
    cg._oh_x, cg._oh_y = nil, nil;
end

------------------------------------------------------------------ your setups: kept in the addon's own setups folder, one for each character
local SETS = { at = -99, auto = 0 };
local function my_name() local n = ''; pcall(function() n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end); return n; end
local function set_dir() return E.root .. '/setups'; end
function H.setup_list()
    if os.clock() - SETS.at < 2 and SETS.list then return SETS.list; end
    SETS.at, SETS.list = os.clock(), {};
    pcall(function()
        local l = ashita.fs.get_directory((set_dir() .. '/'):gsub('/', E.root:find('\\', 1, true) and '\\' or '/'), '.*\\.txt$');
        for _, f in pairs(type(l) == 'table' and l or {}) do local n = tostring(f):match('([^\\/]+)%.txt$'); if n then SETS.list[#SETS.list + 1] = n; end end
    end);
    table.sort(SETS.list);
    return SETS.list;
end
function H.setup_save(name)                                          -- (this character's, as it is now)
    name = name or SETS.me or my_name();
    if name == '' or cfg().omni_setup ~= true then return false; end
    SETS.me = name;
    local ok, code = pcall(E.C.LAYOUT.share_code);
    if not ok or type(code) ~= 'string' then return false; end
    if code == SETS.last then return true; end
    pcall(function() if not ashita.fs.exists(set_dir()) then ashita.fs.create_directory(set_dir()); end end);
    local f = io.open(set_dir() .. '/' .. name .. '.txt', 'wb');
    if not f then return false; end
    f:write(code); f:close();
    SETS.last, SETS.at = code, -99;
    return true;
end
function H.setup_take(code)                                          -- (a code -> this character's from now on)
    local pk, why = E.C.LAYOUT.share_read(code);
    if not pk then return false, why; end
    local ok, err = pcall(E.C.LAYOUT.share_apply, pk);
    if not ok then return false, tostring(err); end
    local cg = cfg();
    cg.omni_setup, cg.os_ever, cg.os_step, cg.os_places, cg.os_all, cg.os_old = true, true, 1, nil, nil, nil;
    E.save();
    return true;
end
function H.setup_use(name)
    local f = io.open(set_dir() .. '/' .. name .. '.txt', 'rb');
    if not f then return false, 'That setup is gone.'; end
    local s = f:read('*a'); f:close();
    return H.setup_take(s);
end
function H.setups(new, pane)                                               -- (new: a character OmniUI hasn't been set up on yet)
    local k = max(0.8, select(2, E.screen()) / 1080);
    local list = H.setup_list();
    local shown = min(#list, 8);
    local W, HH = floor(560 * k), floor((new and 190 or 268) * k) + max(1, shown) * floor(40 * k);
    local go = nil;
    H.incard = true;
    if pane then W = pane.W; end
    local function body(dl, x, y)
        if not pane then H.sheet(dl, x, y, W, HH); end
        local lite = O.job();
        local L, R_ = x + 26 * k, x + W - 26 * k;
        two(dl, 36 * k, new and 'WELCOME BACK' or 'MY SETUPS', L, y + (pane and 26 or 18) * k, lite, 1);
        local say = new and 'OmniUI is already set up on another character. Use the same setup here?' or 'Every character\'s setup is saved here by itself. Use one on this character, or take it to another PC.';
        local yy = y + 66 * k;
        for _, l in ipairs(H.wrap(13.5 * k, say, W - 52 * k)) do O.words(dl, 'omni', 13.5 * k, l, L, yy, SOFT, 1, 0); yy = yy + 19 * k; end
        yy = yy + 8 * k;
        if #list == 0 then O.words(dl, 'omni', 13.5 * k, 'Nothing saved yet. Press Save this one.', L, yy + 8 * k, GREY, 1, 0); yy = yy + 40 * k; end
        for i = 1, shown do
            local n = list[i];
            local me = n == my_name();
            DL.RF(dl, L, yy, R_, yy + 34 * k, U4(0.045, 0.120, 0.215, 0.92), 0);
            O.words(dl, 'omni', 15 * k, n .. (me and '  (this character)' or ''), L + 12 * k, yy + 8 * k, WH, 1, 0, W - 330 * k);
            local sure = SETS.sure == n and os.clock() - (SETS.sure_t or -9) < 4;
            if tag(dl, 'su' .. i, R_ - 110 * k, yy + 3 * k, 106 * k, 28 * k, (sure and not new) and 'Sure?' or 'Use this', 1.1 * k, true) then
                if new or sure then
                    SETS.sure = nil;
                    local ok, why = H.setup_use(n);
                    SETS.word = ok and ('Now using ' .. n .. "'s setup.") or why;
                    if ok and new then go = 'used'; end
                else SETS.sure, SETS.sure_t = n, os.clock(); end
            end
            if not new and tag(dl, 'sc' .. i, R_ - 226 * k, yy + 3 * k, 112 * k, 28 * k, 'Copy its code', 1.05 * k) then
                local f = io.open(set_dir() .. '/' .. n .. '.txt', 'rb');
                if f then local s = f:read('*a'); f:close(); SETS.word = E.C.LAYOUT.clip_set(s) and 'Copied. On the other PC, copy it again and press Paste a code.' or 'Could not copy it.'; end
            end
            yy = yy + 40 * k;
        end
        if new then
            if tag(dl, 'su_new', L, y + HH - 52 * k, W - 52 * k, 34 * k, 'No, set it up from scratch', 1.15 * k) then go = 'fresh'; end
            return;
        end
        local bw = (W - 52 * k - 16 * k) / 3;
        yy = yy + 6 * k;
        if tag(dl, 'su_save', L, yy, bw, 34 * k, 'Save this one', 1.1 * k, true) then SETS.last = nil; SETS.word = H.setup_save() and 'Saved.' or 'Finish the guided setup first, then save.'; end
        if tag(dl, 'su_paste', L + bw + 8 * k, yy, bw, 34 * k, 'Paste a code', 1.1 * k) then local ok, why = H.setup_take(E.C.LAYOUT.clip_get()); SETS.word = ok and 'Done. This character uses that setup now.' or why; end
        if tag(dl, 'su_undo', L + 2 * (bw + 8 * k), yy, bw, 34 * k, 'Undo', 1.1 * k, false, type(cfg().share_backup) ~= 'string') and type(cfg().share_backup) == 'string' then pcall(E.C.LAYOUT.share_undo); SETS.word = 'Your setup from before is back.'; end
        yy = yy + 42 * k;
        for i, l in ipairs(H.wrap(12.5 * k, SETS.word or 'For another PC you can also copy the setups folder inside the omniui folder.', W - 52 * k)) do O.words(dl, 'omni', 12.5 * k, l, L, yy + (i - 1) * 17 * k, SETS.word and lite or GREY, 1, 0); end
        if not pane and tag(dl, 'su_x', R_ - 36 * k, y + 20 * k, 36 * k, 32 * k, 'X', 1.2 * k) then go = 'x'; end
    end
    if pane then body(pane.dl, pane.x, pane.y); return; end
    window('OmniUI Setups##omni_setups', 'ou_x', 'ou_y', W, HH, function(SW, SH) return (SW - W) / 2, (SH - HH) * 0.4; end, body);
    H.incard = false;
    if go == 'x' then H.setups_open = false; SETS.word = nil; end
    return go;
end
function H.setup_tick()                                              -- (kept up to date by itself: every two minutes when something changed, and as it unloads)
    local now = os.clock();
    if SETS.auto == 0 then SETS.auto = now + 20; end
    if now < SETS.auto then return; end
    SETS.auto = now + 120;
    if cfg().omni_setup == true and not H.walk_on and not E.editing() then SETS.me = nil; pcall(H.setup_save); end
end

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

------------------------------------------------------------------ the minimap: the game's own map picture, you in its middle
-- A map as the game keeps it in its files, made into a picture file Direct3D reads (a .bmp or a .dds, in memory).
local function u16(d, o) local a, b = d:byte(o + 1, o + 2); return a + b * 256; end
local function u32(d, o) local a, b, c, e = d:byte(o + 1, o + 4); return a + b * 256 + c * 65536 + e * 16777216; end
local function le(v) return string.char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256); end
function H.picture(d)                                                -- (its bytes, its width and height; or nil and why)
    local pos = 0;
    while pos + 16 <= #d do
        local meta = u32(d, pos + 4);
        local len = floor(meta / 128) % 0x80000 * 16;
        if len < 16 then break; end
        local o = pos + 16;
        local kind = d:byte(o + 1);
        if meta % 128 == 0x20 and o + 69 <= #d and (kind == 0xA1 or kind == 0xB1 or kind == 0x91 or kind == 0x81 or kind == 0x01) then
            local w, h, bits = u32(d, o + 21), u32(d, o + 25), u16(d, o + 31);
            if w >= 64 and h >= 64 and w <= 4096 and h <= 4096 then
                local p = o + 57;
                if kind == 0xA1 then
                    local t = d:sub(p + 1, p + 4);
                    if t ~= '1TXD' and t ~= '3TXD' then return nil, 'a kind of map picture not known: ' .. t; end
                    local n = floor((w + 3) / 4) * floor((h + 3) / 4) * (t == '1TXD' and 8 or 16);
                    if p + 12 + n > #d then return nil, 'the map file is cut short'; end
                    return 'DDS ' .. le(124) .. le(0x81007) .. le(h) .. le(w) .. le(n) .. le(0) .. le(0) .. ('\0'):rep(44) ..
                        le(32) .. le(4) .. t:reverse() .. ('\0'):rep(20) .. le(0x1000) .. ('\0'):rep(16) .. d:sub(p + 13, p + 12 + n), w, h;
                end
                if kind == 0xB1 then p = p + 4; end
                if bits == 32 then
                    if p + w * h * 4 > #d then return nil, 'the map file is cut short'; end
                    return 'BM' .. le(54 + w * h * 4) .. le(0) .. le(54) .. le(40) .. le(w) .. le(h) .. '\1\0\32\0' .. le(0) .. le(w * h * 4) .. ('\0'):rep(16) .. d:sub(p + 1, p + w * h * 4), w, h;
                end
                local pal = {};
                if u32(d, o + 53) == 16 then
                    for i = 0, 255 do local v = u16(d, p + i * 2); pal[i + 1] = string.char(floor((v % 32) * 255 / 31), floor((floor(v / 32) % 32) * 255 / 31), floor((floor(v / 1024) % 32) * 255 / 31), 0); end
                    p = p + 512;
                else pal[1] = d:sub(p + 1, p + 1024); p = p + 1024; end
                if p + w * h > #d then return nil, 'the map file is cut short'; end
                return 'BM' .. le(1078 + w * h) .. le(0) .. le(1078) .. le(40) .. le(w) .. le(h) .. '\1\0\8\0' .. le(0) .. le(w * h) .. le(0) .. le(0) .. le(256) .. le(0) ..
                    table.concat(pal) .. d:sub(p + 1, p + w * h), w, h;
            end
        end
        pos = floor((pos + len + 15) / 16) * 16;
    end
    return nil, 'no picture in the map file';
end
local gm = {};                                                       -- (the map shown now)
function H.game_map(Y)
    local e = Y.entry;
    if not e then return nil; end
    local key = e.zone .. '_' .. e.floor;
    if gm.key == key then return gm.tex; end
    gm = { key = key };
    local ok, err = pcall(function()
        local path = E.map_path(e.zone, e.floor);
        if not path or path == '' then error('no map file for ' .. key); end
        local f = io.open(path, 'rb');
        if not f then error('could not open ' .. path); end
        local d = f:read('*a'); f:close();
        local img, w = H.picture(d);
        if not img then error(w .. ' (' .. path .. ')'); end
        gm.tex = E.mem_tex(img);
        if not gm.tex then error('Direct3D would not make the map picture (' .. path .. ')'); end
    end);
    if not ok then E.err('omnihud map', err); end                    -- (said once a map: the painted one shows instead)
    return gm.tex;
end
-- The painted map: the lines of the zone's map in brown ink, the land inside them in the zone's own colours, on darker
-- paper. Made once when you enter a zone, a little each frame, from the clean line drawing OmniUI has for it, or else
-- from the game's own map picture. src: { p = bytes (B G R A), pitch, w, h }; out: 1024 x 1024 of the same.
local LAND = { green = { 140, 156, 96 }, sand = { 214, 184, 118 }, snow = { 214, 224, 232 }, sky = { 206, 204, 196 }, stone = { 150, 146, 140 }, town = { 186, 158, 122 }, swamp = { 116, 124, 84 }, fire = { 164, 104, 78 }, sea = { 126, 154, 178 } };
local ZONES = {
    green = { 130, 289, 121, 1, 2, 3, 24, 25, 44, 45, 46, 47, 51, 52, 58, 59, 65, 81, 82, 83, 84, 88, 89, 91, 95, 96, 97, 98, 100, 101, 102, 104, 105, 106, 107, 108, 110, 115, 116, 117, 119, 120, 123, 124, 126, 127, 132, 140, 145, 149, 215, 216, 217, 220, 221, 227, 228, 254, 260, 261, 262, 263, 264, 266, 281, 288, 291 },
    sand = { 4, 7, 15, 39, 40, 103, 113, 114, 118, 125, 128, 208, 212, 218, 247, 249, 248, 265 }, snow = { 5, 9, 10, 111, 112, 134, 135, 136, 137, 203, 253, 267 },
    sky = { 122, 177, 178, 180, 181 }, swamp = { 79, 90, 92, 109, 147, 160, 169, 258 }, fire = { 61, 62, 63, 205 }, sea = { 33, 34, 35, 36, 54, 32 },
    town = { 26, 48, 50, 53, 80, 87, 94, 230, 231, 232, 233, 234, 235, 236, 237, 238, 239, 240, 241, 242, 243, 244, 245, 246, 250, 252, 256, 257, 280, 187 } };
local kind_of = {};
for name, l in pairs(ZONES) do for _, z in ipairs(l) do kind_of[z] = name; end end
H.PN = 1024;
H.AIR = 0.0022;
function H.painter(src, lines, out, opitch, zone)                    -- (a coroutine's body: it yields as it goes)
    local sky = kind_of[zone] == 'sky' or zone == 130 or zone == 289;  -- (islands in the air)
    local ffi, N, G = require('ffi'), src.n or H.PN, sky and 512 or 256;
    local every = N > 1024 and 11 or 23;
    local ink = ffi.new('uint8_t[?]', N * N);
    local p, pitch, w, h = src.p, src.pitch, src.w, src.h;
    local fx, fy = w / N, h / N;
    local n = max(1, floor(fx));
    local paper = nil;
    if not lines then                                                -- (a picture: how bright its paper is, by 32 x 32 patches - a line is darker than the paper round it)
        paper = ffi.new('float[?]', 34 * 34);
        for gy = 0, 31 do
            for gx = 0, 31 do
                local c = ffi.new('int[32]'); local tot = 0;
                for yy = 0, 15 do
                    local row = p + floor((gy + yy / 16) * h / 32) * pitch;
                    for xx = 0, 15 do
                        local q = row + floor((gx + xx / 16) * w / 32) * 4;
                        local l = floor((q[2] * 77 + q[1] * 150 + q[0] * 29) / 2048);
                        c[l] = c[l] + 1; tot = tot + 1;
                    end
                end
                local sum, at = 0, 31;
                while at > 0 do sum = sum + c[at]; if sum >= tot * 0.35 then break; end at = at - 1; end   -- (a third of it is brighter than this)
                paper[(gy + 1) * 34 + gx + 1] = at * 8 + 4;
            end
        end
        for i = 0, 33 do paper[i] = paper[34 + max(1, min(32, i))]; paper[33 * 34 + i] = paper[32 * 34 + max(1, min(32, i))]; end
        for i = 0, 33 do paper[i * 34] = paper[i * 34 + 1]; paper[i * 34 + 33] = paper[i * 34 + 32]; end
        coroutine.yield();
    end
    for y = 0, N - 1 do
        local r0 = floor(y * fy);
        local gy = y * 32 / N + 0.5; local iy = floor(gy); local ty = gy - iy;
        for x = 0, N - 1 do
            local sx, a = floor(x * fx), 0;
            for j = 0, n - 1 do
                local q = p + min(h - 1, r0 + j) * pitch + sx * 4;
                for i = 0, n - 1 do if lines then a = a + q[3]; else a = a + q[2] * 0.30 + q[1] * 0.59 + q[0] * 0.11; end q = q + 4; end
            end
            a = a / (n * n);
            if not lines then
                local gx = x * 32 / N + 0.5; local ix = floor(gx); local tx = gx - ix;
                local k = iy * 34 + ix;
                local pp = (paper[k] * (1 - tx) + paper[k + 1] * tx) * (1 - ty) + (paper[k + 34] * (1 - tx) + paper[k + 35] * tx) * ty;
                a = ((pp - a) / max(40, pp - 45) - 0.20) * 1.7 * 255;   -- (its grid and its grain are left out)
            end
            ink[y * N + x] = a < 0 and 0 or a > 255 and 255 or a;
        end
        if y % (every + 1) == every then coroutine.yield(); end
    end
    -- the land: what the lines close in. Gaps up to about 30 dots (the ways out) count as closed.
    local R, S = sky and 1 or 4, floor(N / G);
    local wall, near = ffi.new('uint8_t[?]', G * G), ffi.new('uint8_t[?]', G * G);
    for y = 0, G - 1 do for x = 0, G - 1 do
        local m = 0;
        for j = 0, S - 1 do for i = 0, S - 1 do m = max(m, ink[(y * S + j) * N + x * S + i]); end end
        wall[y * G + x] = m > 110 and 1 or 0;
    end end
    coroutine.yield();
    local function grow(a, b, rad, v)                                -- (b: the cells within rad of an a that is v)
        ffi.fill(b, G * G);
        for y = 0, G - 1 do for x = 0, G - 1 do
            if a[y * G + x] == v then
                for j = -rad, rad do for i = -rad, rad do
                    if i * i + j * j <= rad * rad + 1 then local X, Y = x + i, y + j; if X >= 0 and Y >= 0 and X < G and Y < G then b[Y * G + X] = 1; end end
                end end
            end
        end if y % 128 == 127 then coroutine.yield(); end end
    end
    grow(wall, near, R, 1);
    local out_, stack, sp = ffi.new('uint8_t[?]', G * G), ffi.new('int[?]', G * G + 8), 0;
    local function push(i) if out_[i] == 0 and near[i] == 0 then out_[i] = 1; stack[sp] = i; sp = sp + 1; end end
    for i = 0, G - 1 do push(i); push((G - 1) * G + i); push(i * G); push(i * G + G - 1); end
    while sp > 0 do
        sp = sp - 1; local i = stack[sp]; local x = i % G;
        if x > 0 then push(i - 1); end if x < G - 1 then push(i + 1); end if i >= G then push(i - G); end if i < G * (G - 1) then push(i + G); end
    end
    local ext, thin, land = ffi.new('uint8_t[?]', G * G), ffi.new('uint8_t[?]', G * G), ffi.new('uint8_t[?]', G * G);
    if sky then                                                      -- (a big open space between the lines is air too: only the small ones are ground)
        local seen = ffi.new('uint8_t[?]', G * G);
        for i0 = 0, G * G - 1 do
            if out_[i0] == 0 and near[i0] == 0 and seen[i0] == 0 then
                local n0, n1 = 0, 1;
                stack[0] = i0; seen[i0] = 1;
                while n0 < n1 do
                    local i = stack[n0]; n0 = n0 + 1;
                    local x = i % G;
                    for d = 1, 4 do
                        local q = d == 1 and (x > 0 and i - 1) or d == 2 and (x < G - 1 and i + 1) or d == 3 and (i >= G and i - G) or d == 4 and (i < G * (G - 1) and i + G);
                        if q and out_[q] == 0 and near[q] == 0 and seen[q] == 0 then seen[q] = 1; stack[n1] = q; n1 = n1 + 1; end
                    end
                end
                if n1 > G * G * H.AIR then for q = 0, n1 - 1 do out_[stack[q]] = 1; end end
            end
        end
        coroutine.yield();
    end
    grow(out_, ext, R, 1);                                           -- (back out to the lines)
    grow(ext, thin, 2, 1);                                           -- (lone lines and arrows aren't land)
    grow(thin, land, 2, 0);
    local soft = ffi.new('float[?]', G * G);
    local area = 0;
    for y = 0, G - 1 do for x = 0, G - 1 do
        local t, c = 0, 0;
        for j = -1, 1 do for i = -1, 1 do local X, Y = x + i, y + j; if X >= 0 and Y >= 0 and X < G and Y < G then t = t + land[Y * G + X]; c = c + 1; end end end
        soft[y * G + x] = t / c; area = area + land[y * G + x];
    end end
    H.area = area / (G * G);
    if H.area > 0.80 then ffi.fill(soft, G * G * 4); end             -- (it leaked in or ran together: plain paper)
    local halo = ffi.new('float[?]', G * G);                         -- (the paper a little darker round the land)
    for y = 0, G - 1 do for x = 0, G - 1 do
        local t, c = 0, 0;
        for j = -6, 6, 3 do for i = -6, 6, 3 do local X, Y = x + i, y + j; if X >= 0 and Y >= 0 and X < G and Y < G then t = t + soft[Y * G + X]; end c = c + 1; end end
        halo[y * G + x] = t / c;
    end end
    coroutine.yield();
    -- a cloudy grain, the same each time
    local seed = 7 + zone;
    local function rnd() seed = (seed * 16807) % 2147483647; return seed / 2147483647; end
    local g1, g2 = ffi.new('float[?]', 18 * 18), ffi.new('float[?]', 66 * 66);
    for i = 0, 18 * 18 - 1 do g1[i] = rnd() - 0.5; end for i = 0, 66 * 66 - 1 do g2[i] = rnd() - 0.5; end
    local function at(g, side, u, v) local x, y = floor(u), floor(v); local a, b = u - x, v - y; a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); local k = y * side + x; return (g[k] * (1 - a) + g[k + 1] * a) * (1 - b) + (g[k + side] * (1 - a) + g[k + side + 1] * a) * b; end
    local L = LAND[kind_of[zone] or 'stone'];
    local lr, lg, lb = L[1], L[2], L[3];
    local gs = N / 16;
    for y = 0, N - 1 do
        local row = out + y * opitch;
        local v = max(0, min(G - 1.001, y / S - 0.5)); local y0 = floor(v); local b = v - y0; local y1 = min(G - 1, y0 + 1);
        for x = 0, N - 1 do
            local u = max(0, min(G - 1.001, x / S - 0.5)); local x0 = floor(u); local a = u - x0; local x1 = min(G - 1, x0 + 1);
            local w00, w10, w01, w11 = (1 - a) * (1 - b), a * (1 - b), (1 - a) * b, a * b;
            local k00, k10, k01, k11 = y0 * G + x0, y0 * G + x1, y1 * G + x0, y1 * G + x1;
            local m = soft[k00] * w00 + soft[k10] * w10 + soft[k01] * w01 + soft[k11] * w11;
            local e = halo[k00] * w00 + halo[k10] * w10 + halo[k01] * w01 + halo[k11] * w11;
            local g = at(g1, 18, x / gs, y / gs) * 20 + at(g2, 66, x * 4 / gs, y * 4 / gs) * 8;
            local sh = e * (1 - m) * 58;
            local R_, G_, B_ = (188 - sh) * (1 - m) + lr * m + g, (168 - sh) * (1 - m) + lg * m + g, (128 - sh) * (1 - m) + lb * m + g * 0.9;
            local i = ink[y * N + x] / 255 * 0.94;
            local q = row + x * 4;
            R_, G_, B_ = R_ + (58 - R_) * i, G_ + (38 - G_) * i, B_ + (22 - B_) * i;
            q[0] = B_ < 0 and 0 or B_ > 255 and 255 or B_; q[1] = G_ < 0 and 0 or G_ > 255 and 255 or G_; q[2] = R_ < 0 and 0 or R_ > 255 and 255 or R_; q[3] = 255;
        end
        if y % (every + 1) == every then coroutine.yield(); end
    end
end
local pm = {};                                                       -- (the painted map shown now, or being made)
function H.painted(Y)
    local e = Y.entry;
    if not e then return nil; end
    local key = e.zone .. '_' .. e.floor;
    if pm.key ~= key then
        pm = { key = key };
        local mine = pm;
        pm.co = coroutine.create(function()
            local new, new_n = nil, nil;
            for try = 1, 2 do                                        -- (the clean drawing first; one with hardly anything on it: the game's picture)
                local lines = try == 1 and Y.ltex ~= nil;
                local t = lines and Y.ltex or H.game_map(Y);
                if t and (lines or try == 1 or new) then
                    local src = E.lock(t, true);
                    if not src then error('the map picture could not be read', 0); end
                    local big = lines and t.w and t.w >= 2048 and 2048 or H.PN;   -- (as sharp as its drawing)
                    if new == nil then new = E.blank(big, big); src.n = big; if new == nil and big > H.PN then new = E.blank(H.PN, H.PN); src.n = H.PN; end new_n = src.n; else src.n = new_n; end
                    local dst = new and E.lock(new, false);
                    if not dst then E.unlock(t); error('no room for a painted map', 0); end
                    local ok, err = pcall(H.painter, src, lines, dst.p, dst.pitch, e.zone);
                    E.unlock(t); E.unlock(new);
                    if not ok then error(err, 0); end
                    if not lines or H.area > 0.07 then break; end
                end
            end
            mine.tex = new;
        end);
    end
    if pm.co then
        local t0 = os.clock();
        repeat
            local ok, err = coroutine.resume(pm.co);
            if not ok then E.err('omnihud painted map', err); pm.co = nil; pm.bad = true; elseif coroutine.status(pm.co) == 'dead' then pm.co = nil; end
        until not pm.co or os.clock() - t0 > 0.004;
    end
    return pm.tex, pm.co ~= nil;
end
local function comma(n) local t = tostring(floor(n)); while true do local a, k = t:gsub('^(%-?%d+)(%d%d%d)', '%1,%2'); t = a; if k == 0 then break; end end return t; end
H.comma = comma;
function H.map(Y, party, ent, zid, me)
    local cg = cfg();
    local k = size('ow_size');
    local M = floor(300 * k);
    window('OmniUI Map##omni_map', 'map_x', 'map_y', M, M + floor((56 + (O.points and O.points.rows(zid) or 0)) * k), function(SW, SH) return SW - M - 40, 40; end, function(dl, x, y)
        local lite, deep = O.job();
        local name = (Y.name and Y.name ~= '') and Y.name or '?';
        local X, Yp = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
        -- the zone, and your square
        local cell = nil; pcall(function() cell = Y.gridpos(); end);
        local nw, gw = O.width('omnihead', 26 * k, name), cell and (O.width('omni', 14 * k, cell) + 7 * k) or 0;
        local npx = 26 * k * min(1, (M - gw - 20 * k) / max(1, nw));
        nw = nw * npx / (26 * k);
        local nx = x + (M - nw - gw) / 2;
        local my = y + 4;
        local cx, cy = x + M / 2, my + M / 2;
        if imgui.IsWindowHovered() and not E.editing() then
            local wheel = imgui.GetIO().MouseWheel or 0;
            if wheel ~= 0 then cg.map_zoom = floor(max(16, min(256, (tonumber(cg.map_zoom) or 60) * (wheel > 0 and 1 / 1.18 or 1.18))) + 0.5); gm.save = os.clock(); end
        end
        if gm.save and os.clock() - gm.save > 1 then gm.save = nil; E.save(); end
        -- its frame and its ground
        shadow(dl, x, my, M, M);
        DL.RF(dl, x - 4, my - 4, x + M + 4, my + M + 4, U4(0, 0, 0, 1), 0);
        DL.RF(dl, x - 3, my - 3, x + M + 3, my + M + 3, U4(0.055, 0.150, 0.255, 1), 0);
        DL.RF(dl, x - 1, my - 1, x + M + 1, my + M + 1, U4(0, 0, 0, 1), 0);
        DL.RF(dl, x, my, x + M, my + M, U4(0.035, 0.082, 0.157, 1), 0);
        if cg.ow_v ~= 1 then cg.ow_v = 1; if cg.ow_look == 'game' then cg.ow_look = 'paint'; end end   -- (the painted map is the one now; the game's is still there to pick)
        if cg.ow_look == 'lines' then cg.ow_look = 'paint'; end       -- (that look is gone: painted, or the game's own)
        local tex, busy = nil, false;
        if cg.ow_look == 'game' then tex = H.game_map(Y); end
        if not tex then tex, busy = H.painted(Y); end
        if not tex and not busy and cg.ow_look ~= 'game' then tex = H.game_map(Y); end   -- (it couldn't be painted)
        if Y.entry and (tex or busy) then
            local R = max(8, tonumber(cg.map_zoom) or 60);           -- (map pixels, of 512, from the middle to the edge)
            local q = (M / 2) / R;
            local px, py = Y.to_map(X, Yp);
            local u0, v0 = px - R, py - R;
            local a0, b0, a1, b1 = max(0, u0), max(0, v0), min(512, px + R), min(512, py + R);
            local function pic(t, col, ox, oy)
                if t and a1 > a0 and b1 > b0 then DL.I(dl, t.ptr, x + (a0 - u0) * q + (ox or 0), my + (b0 - v0) * q + (oy or 0), x + (a1 - u0) * q + (ox or 0), my + (b1 - v0) * q + (oy or 0), a0 / 512, b0 / 512, a1 / 512, b1 / 512, col); end
            end
            if tex then pic(tex, U4(0.92, 0.92, 0.92, 1)); end
            local function tomap(wx, wy) local mx, mz = Y.to_map(wx, wy); return cx + (mx - px) * q, cy + (mz - py) * q; end
            local function inside(sx, sy) return sx > x + 5 and sx < x + M - 5 and sy > my + 5 and sy < my + M - 5; end
            if cg.ow_cone ~= false then                              -- (the way the camera looks)
                local h = math.rad(H.heading(ent, me));
                local L, last = M * 0.30, nil;
                for i = 0, 8 do
                    local a = h + (i / 8 - 0.5) * 1.0;
                    local p = { cx + math.sin(a) * L, cy - math.cos(a) * L };
                    if last then DL.TF(dl, cx, cy, last[1], last[2], p[1], p[2], U4(1, 1, 1, 0.30)); end
                    last = p;
                end
            end
            Y.hudbox = { x + 6, my + 42 * k, x + M - 6, my + M - 48 * k, k, cx, cy };   -- (zone names small and kept inside; the arrow is this one)
            local ok, err = pcall(Y.marks, dl, ent, party, zid, me, tomap, 1.15 * k, inside);
            Y.hudbox = nil;
            local yaw = 0; pcall(function() yaw = ent:GetLocalPositionYaw(me) or 0; end);
            local ax, ay = math.cos(yaw), math.sin(yaw);
            local head = cg.ow_me ~= 'arrow' and E.tex('omni_mandy.png') or nil;
            if head then                                             -- (you: Mandy, always upright; a small pointer the way you face only with the view's wedge off)
                for q = 1, cg.ow_cone == false and 2 or 0 do
                    local a, b, w, c_ = (q == 1 and 27 or 25) * k, (q == 1 and 14.5 or 16) * k, (q == 1 and 8.5 or 6) * k, q == 1 and U4(0, 0, 0, 1) or U4(1, 1, 1, 1);
                    DL.TF(dl, cx + ax * a, cy + ay * a, cx + ax * b - ay * w, cy + ay * b + ax * w, cx + ax * b + ay * w, cy + ay * b - ax * w, c_);
                end
                local z = 16 * k;
                DL.I(dl, head.ptr, floor(cx - z), floor(cy - z), floor(cx + z), floor(cy + z), 0, 0, 1, 1, U4(1, 1, 1, 1));
            end
            for q = 1, head and 0 or 2 do                            -- (you: a white arrow, turned the way you face)
                local a, w, c_ = (q == 1 and 14 or 11) * k, (q == 1 and 10 or 7.2) * k, q == 1 and U4(0, 0, 0, 1) or U4(1, 1, 1, 1);
                local b = (q == 1 and 10 or 7.6) * k;
                local tx, ty, lx, ly, rx, ry, nx_, ny_ = cx + ax * a, cy + ay * a, cx - ax * b - ay * w, cy - ay * b + ax * w, cx - ax * b + ay * w, cy - ay * b - ax * w, cx - ax * b * 0.45, cy - ay * b * 0.45;
                DL.TF(dl, tx, ty, lx, ly, nx_, ny_, c_); DL.TF(dl, tx, ty, nx_, ny_, rx, ry, c_);
            end
            if not ok then E.err('omnihud map marks', err); end
        else O.words(dl, 'omni', 13 * k, 'No map for this zone', cx, cy - 8 * k, GREY, 1, 0.5); end
        -- a soft shade behind the words at its top and bottom
        local z0, z1 = U4(0, 0, 0, 0.62), U4(0, 0, 0, 0);
        DL.RFM(dl, x, my, x + M, my + 40 * k, z0, z0, z1, z1);
        DL.RFM(dl, x, my + M - 52 * k, x + M, my + M, z1, z1, z0, z0);
        two(dl, npx, name, nx, my + 7 * k + (26 * k - npx) * 0.6, lite, 1);   -- (the zone and your square, over the map)
        if cell then O.words(dl, 'omni', 14 * k, cell, nx + nw + 7 * k, my + 13 * k, WH, 1, 0); end
        -- the day and the time
        local vt = (os.time() - 1009810800) * 25;
        local d = C.VDAYS[floor(vt / 86400) % 8 + 1];
        local dw = O.words(dl, 'omni', 13 * k, ('%s %02d:%02d'):format(d[1], floor(vt / 3600) % 24, floor(vt / 60) % 60), x + M - 8 * k, my + M - 24 * k, WH, 1, 1);
        DL.CF(dl, x + M - 16 * k - dw, my + M - 16 * k, 5 * k, U4(0, 0, 0, 0.9), 16);
        DL.CF(dl, x + M - 16 * k - dw, my + M - 16 * k, 4 * k, U4(d[2][1], d[2][2], d[2][3], 1), 16);
        -- merits when your level is capped, else EXP
        local pl = AshitaCore:GetMemoryManager():GetPlayer();
        local mj, lv, sj, sl = pl:GetMainJob() or 0, pl:GetMainJobLevel() or 0, pl:GetSubJob() or 0, pl:GetSubJobLevel() or 0;
        local cap, lim = false, false;
        pcall(function() cap = C.lv75(pl, lv) and true or false; lim = cap and pl:GetIsLimitModeEnabled() and true or false; end);
        local pts, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1;
        if lim then pts, need = pl:GetLimitPoints() or 0, 10000; end
        local f = need > 0 and clamp(pts / need) or 0;
        O.words(dl, 'omni', 13 * k, cap and ('Merits %d/%d'):format(pl:GetMeritPoints() or 0, pl:GetMeritPointsMax() or 0) or ('EXP %d%%'):format(floor(f * 100)), x + M - 8 * k, my + M - 42 * k, WH, 1, 1);
        -- the room left in your bag
        local used, room = 0, 0;
        pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, room = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end);
        if room > 0 then
            local open = max(0, room - used);
            local t = E.tex('basic/item.png');
            local tx = x + 8 * k;
            if t then DL.I(dl, t.ptr, tx, my + M - 27 * k, tx + 22 * k, my + M - 5 * k, 0, 0, 1, 1, U4(1, 1, 1, 1)); tx = tx + 27 * k; end
            local c = open == 0 and { 1, 0.42, 0.40 } or open <= 5 and { 1, 0.72, 0.35 } or WH;
            local w = O.words(dl, 'omni', 17 * k, open == 0 and 'Full' or tostring(open), tx, my + M - 28 * k, c, 1, 0);
            O.words(dl, 'omni', 12 * k, open == 0 and (used .. '/' .. room) or ('open of ' .. room), tx + w + 6 * k, my + M - 23 * k, SOFT, 1, 0);
        end
        -- under it: EXP or limit points as a bar, your jobs, your gil
        local by = my + M + floor(9 * k);
        bar(dl, x - 4, by, M + 8, floor(11 * k), f, deep, lite);
        local js = (E.jobs[mj] or '?') .. ' ' .. lv;
        if sj > 0 and E.jobs[sj] then js = js .. ' / ' .. E.jobs[sj] .. ' ' .. sl; end
        O.words(dl, 'omni', 14.5 * k, js, x - 3, by + 16 * k, WH, 1, 0);
        if O.points and (O.points.gil_apart() or O.points.dynamis(zid)) then   -- (omnipoints.lua: sparks, accolades and gil, or Dynamis' time)
            local fight = false; pcall(function() fight = ent:GetStatus(me) == 1; end);
            local mx, mz = imgui.GetMousePos();
            local okp, tip = pcall(O.points.draw, dl, x, by + 40 * k, M, k, zid, fight and not E.editing(), C.gil_read(), mx, mz);
            if not okp then if not gm.perr then gm.perr = true; E.err('omnipoints draw', tip); end elseif tip and YUI_TIP and not E.editing() then YUI_TIP(tip); end
            if O.points.gil_apart() then return; end
        end
        local gw2 = O.words(dl, 'omni', 14.5 * k, comma(C.gil_read()), x + M + 3, by + 16 * k, { 1.0, 0.86, 0.48 }, 1, 1);
        local ct = E.tex('basic/coin.png');
        if ct then DL.I(dl, ct.ptr, x + M + 3 - gw2 - 25 * k, by + 14 * k, x + M + 3 - gw2 - 4 * k, by + 35 * k, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
    end);
end

------------------------------------------------------------------ joined to the rest
-- the first time: every piece in turn, lit up, to place and size and set (/omni setup brings it back)
function H.arrange(k)                                                -- (every piece to OmniUI's own place, at one size)
    local cg = cfg();
    local SW, SH = E.screen();
    cg.scale = floor(k * max(0.8, SH / 1080) * 100 + 0.5) / 100;
    cg.tip_at = 'menu';
    for _, key in ipairs({ 'tip', 'tipi', 'mobc', 'got', 'fx', 'strip', 'target', 'sub', 'cast', 'timer', 'mobt', 'pet', 'sc', 'oy', 'ot', 'oc', 'party', 'alliance', 'ally2', 'enemy', 'loot', 'vf', 'bu', 'gms', 'gmi', 'gmc', 'map', 'ob1', 'ob2', 'ox0', 'ox1', 'ox2', 'ox3', 'ox4', 'ox5', 'ox6', 'omm' }) do cg[key .. '_x'], cg[key .. '_y'] = -1, -1; end   -- (-1: each finds its place)
    for _, key in ipairs({ 'mobc_size', 'fx_size', 'oy_size', 'ot_size', 'oc_size', 'ow_size', 'party_scale', 'ally1_scale', 'ally2_scale', 'enemy_scale', 'loot_scale', 'vf_size', 'bu_size', 'ob1_size', 'ob2_size', 'ox0_size', 'ox1_size', 'ox2_size', 'ox3_size', 'ox4_size', 'ox5_size', 'ox6_size', 'om_size', 'target_scale', 'sub_scale', 'cast_scale', 'timers_scale', 'pet_scale', 'sc_size' }) do cg[key] = 1.0; end
    cg.target_w = 520;
    cg.om_x, cg.om_y = floor(SW - 440 * cg.scale), floor(SH - 320 * cg.scale);
    cg.party_up, cg.ally_anchor = false, false;
end
local KEEP = { 'scale', 'party_up', 'ally_anchor', 'tip_at', 'tip_size' };                  -- (what the OmniUI layout changes: kept, so "Keep my places" puts it back)
for _, q in ipairs({ 'tip', 'tipi', 'mobc', 'got', 'fx', 'strip', 'target', 'sub', 'cast', 'timer', 'mobt', 'pet', 'sc', 'oy', 'ot', 'oc', 'party', 'alliance', 'ally2', 'enemy', 'loot', 'vf', 'bu', 'gms', 'gmi', 'gmc', 'map', 'ob1', 'ob2', 'ox0', 'ox1', 'ox2', 'ox3', 'ox4', 'ox5', 'ox6', 'om', 'omm' }) do KEEP[#KEEP + 1] = q .. '_x'; KEEP[#KEEP + 1] = q .. '_y'; end
for _, q in ipairs({ 'mobc_size', 'fx_size', 'oy_size', 'ot_size', 'oc_size', 'ow_size', 'party_scale', 'ally1_scale', 'ally2_scale', 'enemy_scale', 'loot_scale', 'vf_size', 'bu_size', 'ob1_size', 'ob2_size', 'ox0_size', 'ox1_size', 'ox2_size', 'ox3_size', 'ox4_size', 'ox5_size', 'ox6_size', 'om_size', 'target_scale', 'sub_scale', 'cast_scale', 'timers_scale', 'pet_scale', 'sc_size', 'target_w' }) do KEEP[#KEEP + 1] = q; end
local function base() local _, SH = E.screen(); return max(0.8, SH / 1080); end
local function overall(v)                                            -- (Small / Normal / Large, for this screen)
    local cg = cfg();
    if cg.os_places == 'mine' then cg.scale = floor(v * base() * 100 + 0.5) / 100; else H.arrange(v); end
end
-- Every step: the piece it lights up, what to know about it, and its settings. Rows: { 'pick', words, setting, choices },
-- { 'on', words, setting }, { 'num', words, setting, least, most, step, how it's written }.
H.STEPS = {
    { 'Pick your theme', nil, "Welcome to OmniUI. This takes you through everything once, from the look to every piece on your screen. First, your theme: frames, menus, bars, chat, zone names and the away screen all follow it.", {}, 'Themes', "Three looks for everything: frames, menus, bars, chat, zone names and the away screen. Click one and all of it changes at once. You can switch any time.", look = 'themes', wide = 980 },
    { 'Pick your bars', nil, "How do you play? Pick a layout and the others hide. The macros on it are your own Ctrl and Alt macros, the same on all three, so you can change your mind any time. To pick keys for the HotBar later, type /omni keys.", {}, look = 'bars', wide = 980 },
    { 'Extend your theme', nil, "Your theme can reach the game's own windows and your VanaCore apps too. It is up to you: only what you pick here changes. The pictures show how each one looks now. Click one to change it, and click again to go back.", {}, 'Menus and apps', "How far your theme goes: the game's own windows, and the VanaCore apps that can wear it. The pictures show how each one looks now. Click one to change it.", look = 'reach', wide = 980 },
    { 'Your layout', nil, "Now what is on your screen. Pick where to start from and how big. After this every piece lights up in turn, the chat first, so you can move it, size it and choose what it shows. Finish now keeps everything as it is.",
        { { 'pick', 'Start from', 'os_places', { { 'OmniUI layout', 'omni' }, { 'As it is now', 'mine' } }, function(v) local cg = cfg(); if v == 'mine' then for _, q in ipairs(KEEP) do if H.old then cg[q] = H.old[q]; end end else H.arrange(cg.os_all or 1.0); end end },
          { 'pick', 'Overall size', 'os_all', { { 'Small', 0.85 }, { 'Normal', 1.0 }, { 'Large', 1.2 } }, overall },
          { 'pick', 'Highlights', 'ob_tint', { { 'Theme color', 'orange' }, { 'My job color', 'job' }, { 'My own', 'own' } } }, { 'hue', 'Your own color', 'ob_hue' }, { 'pick', 'Corners', 'corners', { { 'Rounded', 'round' }, { 'Square', 'square' } } } } },
    { 'DLSS 5', nil, "NVIDIA's DLSS 5 redraws the light and surfaces of the 3D world as you play. It needs an RTX 50 card, and NVIDIA's own file in VanaCore's dlss folder. This is VanaCore's own switch, the same one as in /vana. Leave it if you are not sure.",
        { { 'dlss', 'DLSS 5' }, { 'room', '' } } },
    { 'Your controller', nil, "The CrossBar shows the buttons of the controller in your hands. If these are not the ones on yours, pick it here. You can change it any time under Action bars, Configuration.",
        { { 'pick', 'Controller', 'ox0_type', { { 'Detect it', 'auto' }, { 'Xbox', 'xbox' }, { 'PlayStation', 'ps' } } }, { 'pad', 'Your buttons' } }, on = function() return O.X ~= nil and O.X.cross_on(); end },
    { 'Moving things', { 'oy_x' }, "Try it on your health bar. Drag it anywhere: lines show when it lines up with another piece, and it snaps to them. To resize it, drag the three little lines at its bottom right corner. This works the same way for every piece.",
        { { 'on', 'Show your bars', 'omni_you' }, { 'num', 'Size', 'oy_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Thickness', 'oy_thick', 0.5, 2.0, 0.1, '%.1fx' } }, 'Health', "Your health bar, with your name and jobs." },
    { 'Your TP', { 'ot_x' }, "TP has its own bar so you can put it where your eyes are in a fight. It turns gold at 1000, when a weapon skill is ready. Your MP is the blue bar right under it, and it hides on jobs with no MP.",
        { { 'num', 'Size', 'ot_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Thickness', 'ot_thick', 0.5, 2.0, 0.1, '%.1fx' } } },
    { 'Your effects', { 'fx_x' }, "Everything on you, good and bad, with the time left under each one. It takes the place of the game's own icons. One that is nearly gone fades in and out. Point at one for its name, right-click it to cancel it.",
        { { 'on', 'Show', 'omni_effects' }, { 'num', 'Size', 'fx_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Icons in a row', 'fx_cols', 2, 32, 1, '%.0f' } }, look = 'fx' },
    { 'Action bars', { 'ob1_x', 'ob2_x' }, "Your Ctrl and Alt macros, one bar each. Pick a shape, then drag single buttons to make it your own: a button dropped on another swaps with it. Drag the word Ctrl or Alt to move that whole bar.",
        { { 'pick', 'Shape', 'ob_layout', { { 'Two rows', 'rows' }, { '4 wide', 'blocks' }, { '5 wide', 'five' }, { 'Columns', 'tall' } }, function(v) O.preset(v); end },
          { 'num', 'Ctrl size', 'ob1_size', 0.4, 2.5, 0.05, '%.2fx' }, { 'num', 'Alt size', 'ob2_size', 0.4, 2.5, 0.05, '%.2fx' }, { 'num', 'Space between', 'ob_gap', 0, 30, 1, '%.0f' } }, on = function() return cfg().ob_use ~= false; end },
    { 'Action buttons', { 'ob1_x', 'ob2_x', 'ox1_x', 'ox2_x', 'ox0_x' }, "What each button shows. To choose pictures or edit macros, open /omni and go to Action bars, or right-click a button on the bar.",
        { { 'on', 'Macro names', 'ob_names' }, { 'on', 'Key numbers', 'ob_keys' }, { 'on', 'Empty buttons', 'ob_empty' }, { 'on', 'Ctrl and Alt words', 'ob_label' },
          { 'pick', 'Ability pictures', 'ob_pic', { { 'Job icon', 'job' }, { 'Buff icon', 'buff' } } }, { 'on', "Use this page for the game's Edit Macro", 'ob_medit' } } },
    { 'Party', { 'party_x' }, "A small card for everyone in your party, in their job's color, with MP and TP underneath. Click a card to target that person. The names here are pretend ones, so you can place it while alone.",
        { { 'on', 'Show', 'party' }, { 'num', 'Size', 'party_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'party_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'on', 'Buffs beside each card', 'op_buffs' }, { 'on', 'OmniUI effect icons', 'omni_fx' }, { 'num', 'Fades past (yalms)', 'party_range', 5, 50, 1, '%.0f' } } },
    { 'Alliance', { 'alliance_x', 'ally2_x' }, "The two other parties, as tiles. Each tile fills with that person's health in their job's color. It gets a red edge when they are low and goes dark when they are down.",
        { { 'on', 'Show', 'alliance' }, { 'num', 'Alliance 1 size', 'ally1_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Alliance 2 size', 'ally2_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'ally_thick', 0.9, 2.0, 0.1, '%.1fx' } } },
    { 'Target', { 'target_x' }, "Who you have targeted, facing your own bar. Under it: how far, its level, what makes it attack, what it is casting, and every debuff on it with the time left.",
        { { 'on', 'Show', 'target' }, { 'num', 'Size', 'target_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'target_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'num', 'Length', 'target_w', 160, 700, 10, '%.0f' }, { 'num', 'Debuff icon size', 'target_buff_scale', 0.6, 2.5, 0.05, '%.2fx' }, { 'on', 'Marker over your target', 'tarrow' }, { 'on', 'Level and how it aggros', 'mob_info' } } },
    { "Target's target", { 'sub_x' }, "Who your target is looking at or fighting. It also shows who you are choosing when a macro asks you to pick someone.",
        { { 'on', 'Show', 'subtarget' }, { 'num', 'Size', 'sub_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'sub_thick', 0.8, 2.0, 0.1, '%.1fx' } } },
    { 'Menu tooltip', { 'tip_x', 'tipi_x' }, "What the game says about the choice you are on, and the card for an item you point at. They sit beside the menu. If they are in the way, drag them anywhere and they stay there.",
        { { 'on', 'Show', 'omni_tip' }, { 'pick', 'Where', 'tip_at', { { 'Beside the menu', 'menu' }, { 'Where I put it', 'mine' } }, function(v)
              local cg = cfg(); local SW, SH = E.screen();
              if v == 'mine' then for q, f in pairs(TIP_HOME) do if (tonumber(cg[q .. '_x']) or -1) < 0 then local x, y = f(SW, SH); cg[q .. '_x'], cg[q .. '_y'] = floor(x), floor(y); end end end
          end }, { 'num', 'Size', 'tip_size', 0.5, 2.5, 0.05, '%.2fx' } }, look = 'tip' },
    { 'Monster card', { 'mobc_x' }, "Target a monster while you are not fighting and this card tells you how tough it is, whether it attacks on its own, and what it drops. It goes away when you draw your weapon. The names and chances come from catseyexi.com.",
        { { 'on', 'Show', 'omni_mob' }, { 'num', 'Size', 'mobc_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Drops shown', 'mobc_rows', 3, 30, 1, '%.0f' }, { 'on', 'Show its drops', 'mobc_drops' }, { 'on', 'Keep it in a fight', 'mobc_fight' }, { 'on', 'Level and colors in /check', 'chk_color' } } },
    { 'Skillchains', { 'sc_x' }, "When a weapon skill opens a skillchain, this shows when to follow it, which of your weapon skills chain and into what, and then the elements to magic burst with.",
        { { 'on', 'Show', 'fight_info' }, { 'num', 'Size', 'sc_size', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Background', 'sc_dark', 0, 1, 0.05, '%.2f' } } },
    { 'Enemy list', { 'enemy_x' }, "Everything fighting your party. It says ON YOU when a monster is attacking you, and shows what has landed on it with the time left. Click one to target it.",
        { { 'on', 'Show', 'enemylist' }, { 'num', 'Size', 'enemy_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'enemy_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'num', 'Most shown', 'enemy_max', 1, 20, 1, '%.0f' } } },
    { 'Cast bar', { 'cast_x' }, "The spell or item you are using, over a bar that fills up.",
        { { 'on', 'Show', 'castbar' }, { 'num', 'Size', 'cast_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Length', 'cast_w', 120, 900, 10, '%.0f' }, { 'num', 'Thickness', 'cast_h', 1, 20, 1, '%.0f' } } },
    { 'Compass', { 'oc_x' }, "One line in place of the game's compass. Turn your camera now: N should come to the middle when you look north. OmniUI checks this by itself as you run around. If left and right are still swapped, press Swap.",
        { { 'on', 'Show', 'omni_compass' }, { 'num', 'Size', 'oc_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Follows', 'oc_look', { { 'Camera', 'camera' }, { 'Character', 'me' } } }, { 'on', 'Party on the line', 'oc_party' }, { 'on', 'Time and square', 'oc_place' },
          { 'do', 'Left and right', 'Swap', function() local cg = cfg(); cg.oc_auto = false; cg.oc_sign = ({ 2, 1, 4, 3 })[tonumber(cg.oc_sign) or 1] or 1; end } } },
    { 'Minimap', { 'map_x' }, "You are in the middle and the light wedge is where your camera looks. Under it are your jobs and, out of a fight, your sparks, Unity accolades and gil. In Dynamis it shows which time extensions you have. In its corner is how many bag slots are open. Roll the mouse wheel over it to zoom.",
        { { 'on', 'Show', 'minimap' }, { 'num', 'Size', 'ow_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Picture', 'ow_look', { { 'Painted', 'paint' }, { "In game", 'game' } } }, { 'num', 'Shows this much', 'map_zoom', 16, 256, 4, '%.0f' }, { 'pick', 'You on the map', 'ow_me', { { 'Mandy', 'mandy' }, { 'Arrow', 'arrow' } } }, { 'on', 'Camera wedge', 'ow_cone' }, { 'on', 'Sparks, accolades, gil', 'ow_points' }, { 'on', 'Dynamis time extensions', 'ow_dyn' } } },
    { 'On the map', { 'map_x' }, "What is marked on the minimap.",
        { { 'on', 'Monsters', 'map_mobs' }, { 'on', 'People to talk to', 'map_npcs', true }, { 'on', 'Gathering points', 'map_gp' }, { 'on', 'Home Points and guides', 'map_hpsg' }, { 'on', 'Zone exits', 'map_exits' } } },
    { 'Treasure', { 'loot_x', 'got_x' }, "When something drops it shows here with the time left, who is winning, and Lot and Pass buttons. The second card pops up when you win something, with your roll. The small - button folds it away until you need it.",
        { { 'on', 'Show', 'loot_win' }, { 'num', 'Size', 'loot_scale', 0.5, 2.0, 0.05, '%.2fx' }, { 'on', 'Sound when you win', 'loot_voice' } } },
    { 'Damage meter', { 'om_x' }, "Your party's damage, in job colors. Click a name to see what it is made of. Its - button folds it to the top three, and that small one can be moved too.",
        { { 'num', 'Size', 'om_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'num', 'Players shown', 'om_rows', 1, 18, 1, '%.0f' }, { 'num', 'Background', 'om_dark', 0, 1, 0.05, '%.2f' }, { 'on', 'Damage a second', 'om_dps', true } } },
    { 'Chat', { 'chat_x', 'chat2_x' }, "Whatever is lit up can be moved: drag it where you want it. Drag the chat to move it, and drag the small corner at its top right to resize it. Combat text can have its own tab, kept out of All, or a second window beside the chat.",
        { { 'on', 'Show', 'chat' }, { 'on', "Hide the game's chat", 'hide_game_chat' }, { 'pick', 'Combat text', 'chat_combat', { { 'Own tab', 'tab' }, { 'Own window', 'window' }, { 'In All', 'all' } }, function(v) cfg().chat_split = v == 'window'; if v ~= 'tab' and tonumber(cfg().chat_tab) == C.CHAT_COMBAT then cfg().chat_tab = 1; end end }, { 'on', 'Always show the tabs', 'chat_tabs_always', true }, { 'on', 'Timestamps', 'chat_time', true }, { 'num', 'Text size', 'chat_size', 10, 32, 1, '%.0f' }, { 'num', 'Lines stay for (s)', 'chat_hold', 3, 60, 1, '%.0f' } } },
    { 'Timers', { 'timer_x' }, "Your ability and spell recasts, shortest first. It can also count down the debuffs you put on your target, so you know when to put them on again.",
        { { 'on', 'Show', 'timers' }, { 'num', 'Size', 'timers_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'timers_thick', 0.8, 2.0, 0.1, '%.1fx' }, { 'num', 'Most shown', 'timers_max', 1, 20, 1, '%.0f' }, { 'on', 'Abilities', 'timers_abils' }, { 'on', 'Spells', 'timers_spells' }, { 'on', 'Debuffs on your target', 'timers_mob', true } } },
    { 'Pet', { 'pet_x' }, "Your avatar, wyvern, automaton or beast, with its timers and what it is fighting. It only shows while you have one out.",
        { { 'on', 'Show', 'petbar' }, { 'num', 'Size', 'pet_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'num', 'Thickness', 'pet_thick', 0.5, 2.0, 0.1, '%.1fx' }, { 'on', 'Ability timers', 'pet_recasts' }, { 'on', 'What it is fighting', 'pet_target' } } },
    { 'Gear strip', { 'strip_x' }, "The gear you are wearing. A piece that changes lights up in orange, so you can see a gear swap went through.",
        { { 'on', 'Show', 'strip_show' }, { 'pick', 'Rows', 'strip_cols', { { '1 row', 16 }, { '2 rows', 8 }, { '4 rows', 4 } } }, { 'num', 'Icon size', 'strip_icon', 16, 48, 1, '%.0f' }, { 'on', 'Only on a gear change', 'strip_swap_only', true } } },
    { 'Game menus', nil, "The next steps change things that are not OmniUI's own. Click a picture to have that look: it changes right away, and you can switch back any time. First, the game's menus and windows.",
        { { 'num', 'Menu size', 'gm_scale', 0.6, 2.0, 0.05, '%.2fx' } }, look = 'menus' },
    { 'Game letters', nil, "The letters in the game's own windows, such as Status and Equipment.", {}, look = 'text' },
    { 'Changing zone', nil, "What you see while a new zone loads, and the zone's name as you arrive. Type /omni zone to watch it any time.",
        { { 'on', 'Loading screen', 'omni_load' }, { 'on', 'Zone name when you arrive', 'omni_zone' } }, look = 'zone' },
    { 'Party Finder', nil, "Party Finder is a separate add-on. If you like, it can match: its colors, and its picture. This uses its own theme setting, and going back brings your old theme back.", {}, look = 'pf' },
    { 'All set', nil, "That is everything. Go back to any step with the marks along the top. Later on, /omni opens all the settings, /omni edit moves things, and Run installer, at the top of /omni, brings this back.",
        { { 'on', 'Lock everything in place', 'locked', true } }, logo = true },
};
-- (after the installer: what you look at most first, the chat, your health, your party and who you fight; then the rest as it stands)
do
    local first, by, new, used = { 'DLSS 5', 'Your controller', 'Chat', 'Moving things', 'Your TP', 'Party', 'Target', "Target's target", 'Action bars', 'Action buttons', 'Your effects', 'Minimap', 'Enemy list', 'Cast bar', 'Timers' }, {}, {}, {};
    for i, s in ipairs(H.STEPS) do by[s[1]] = s; if i <= 4 then new[i] = s; used[s] = true; end end
    for _, n in ipairs(first) do new[#new + 1] = by[n]; used[by[n]] = true; end
    for _, s in ipairs(H.STEPS) do if not used[s] then new[#new + 1] = s; end end
    H.STEPS = new;
end
for _, s in ipairs(H.STEPS) do if s[1] == 'Game menus' or s[1] == 'Game letters' or s[1] == 'Changing zone' or s[1] == 'Party Finder' then s.skip = true; end end   -- (picked already, with Extend your theme; they are pages of /omni)
local function shown_step(s) return not s.skip and (s.on == nil or s.on()) and true or false; end
function H.step_from(n, d)                                           -- (the next one to show that way; nil: none)
    local q = n + d;
    while H.STEPS[q] and not shown_step(H.STEPS[q]) do q = q + d; end
    return H.STEPS[q] and q or nil;
end
H.INSTALL = 4;                                                       -- (the first four are the installer: theme, bars, how far it goes, done)
local function wrap(px, str, room)
    local out, line = {}, '';
    for word in str:gmatch('%S+') do
        local t = line == '' and word or (line .. ' ' .. word);
        if line ~= '' and O.width('omni', px, t) > room then out[#out + 1] = line; line = word; else line = t; end
    end
    out[#out + 1] = line;
    return out;
end
H.wrap = wrap;
local function set(row, v) cfg()[row[3]] = v; if row[1] == 'pick' and row[5] then row[5](v); end H.dirty = os.clock(); end
local front;
local ART = 1280 / 697;                                               -- (the user's own art: the moon over the ruins)
local function card(dl, x, y, W, HH, low)                                 -- (the ground of the settings, the setup and the editor)
    local t = E.tex('omni_bg.png');
    OMNI_ROUND.begin(x, y, x + W, y + HH, 14);
    DL.RF(dl, x, y, x + W, y + HH, U4(0.022, 0.051, 0.098, 1), 0);
    if t then
        local a, u0, u1, v1 = W / HH, 0, 1, 1;
        if a < ART then u1 = min(1, 0.72 + a / ART / 2); u0 = u1 - a / ART; else v1 = ART / a; end
        local v0 = 0; if low then v0, v1 = 0.42, 1; end
        -- (a narrow one: the part with the moon)
        DL.I(dl, t.ptr, x, y, x + W, y + HH, u0, v0, u1, v1, U4(1, 1, 1, 1));
        local pl = OMNI_THEME and OMNI_THEME.id == 'pearl';          -- (Pearl's light washes cover far more than the dark ones: thin, or her forest is gone)
        local p, q = U4(0.023, 0.052, 0.099, pl and 0.06 or 0.30), U4(0.023, 0.052, 0.099, pl and 0.20 or 0.62);
        DL.RFM(dl, x, y, x + W, y + HH * 0.42, p, p, q, q); DL.RF(dl, x, y + HH * 0.42, x + W, y + HH, q, 0);   -- (darker behind the words)
    end
    DL.R(dl, x, y, x + W, y + HH, U4(0, 0, 0, 1), 0, 0, 1);
    OMNI_ROUND.done();
    local g, L, w = 7, 26, 4;                                        -- (its frame: orange corners, thin lines fading out between them)
    local x0, y0, x1, y1 = x + g, y + g, x + W - g, y + HH - g;
    local o, s0, s1 = U4(1, 0.50, 0.03, 1), U4(0.75, 0.80, 0.88, 0.45), U4(0.75, 0.80, 0.88, 0);
    for _, yy in ipairs({ y0, y1 - 1 }) do
        DL.RFM(dl, x0 + L, yy, x0 + W * 0.28, yy + 1, s0, s1, s1, s0); DL.RFM(dl, x1 - W * 0.28, yy, x1 - L, yy + 1, s1, s0, s0, s1);
    end
    for _, xx in ipairs({ x0, x1 - 1 }) do
        DL.RFM(dl, xx, y0 + L, xx + 1, y0 + HH * 0.32, s0, s0, s1, s1); DL.RFM(dl, xx, y1 - HH * 0.32, xx + 1, y1 - L, s1, s1, s0, s0);
    end
    OMNI_ROUND.corners(DL, dl, x0, y0, x1, y1, L, w, o);
end
local function num_row(dl, row, id, x, y, w, k)                      -- (- a bar to drag +)
    local v = tonumber(cfg()[row[3]]) or row[4];
    local lite, deep = O.job();
    local b = 28 * k;
    local function put(n) n = floor(n / row[6] + 0.5) * row[6]; n = max(row[4], min(row[5], n)); if n ~= v then set(row, n); v = n; end end
    H.nopad = true;                                                  -- (the controller has the whole row: left and right)
    if tag(dl, id .. 'less', x, y, b, b, '-', 1.25 * k) then put(v - row[6]); end
    if tag(dl, id .. 'more', x + w - b, y, b, b, '+', 1.25 * k) then put(v + row[6]); end
    H.nopad = nil;
    if H.incard and O.pad then local f = O.pad.item(id, 'slider', x, y, w, b); if f == 'left' then put(v - row[6]); elseif f == 'right' then put(v + row[6]); end end
    local bx, bw = x + b + 8 * k, w - 2 * b - 70 * k;
    imgui.SetCursorScreenPos({ bx - 4, y });
    imgui.InvisibleButton('##oh_' .. id .. 'bar', { bw + 8, b });
    if imgui.IsItemActive() then local mx = imgui.GetMousePos(); put(row[4] + clamp((mx - bx) / bw) * (row[5] - row[4])); end
    bar(dl, bx, y + b / 2 - 4 * k, bw, 8 * k, (v - row[4]) / (row[5] - row[4]), deep, lite);
    local kx = bx + bw * clamp((v - row[4]) / (row[5] - row[4]));
    DL.RF(dl, kx - 5 * k, y + 4 * k, kx + 5 * k, y + b - 4 * k, U4(0, 0, 0, 1), 0);
    DL.RF(dl, kx - 4 * k, y + 5 * k, kx + 4 * k, y + b - 5 * k, U4(1, 1, 1, 1), 0);
    O.words(dl, 'omni', 13 * k, row[7]:format(v), x + w - b - 27 * k, y + 6 * k, WH, 1, 0.5, 50 * k);
end
local function veil(fg, holes, W, HH)                                -- (all of the screen but the holes, darker)
    local ys = { 0, HH };
    for _, h in ipairs(holes) do ys[#ys + 1] = max(0, min(HH, h[2])); ys[#ys + 1] = max(0, min(HH, h[2] + h[4])); end
    table.sort(ys);
    local c = U4(0, 0, 0, 0.60);
    for i = 1, #ys - 1 do
        local a, b = ys[i], ys[i + 1];
        if b - a > 0.5 then
            local cut = {};
            for _, h in ipairs(holes) do if h[2] < b - 0.25 and h[2] + h[4] > a + 0.25 then cut[#cut + 1] = { h[1], h[1] + h[3] }; end end
            table.sort(cut, function(p, q) return p[1] < q[1]; end);
            local x = 0;
            for _, q in ipairs(cut) do if q[1] > x then DL.RF(fg, x, a, q[1], b, c, 0.01); end x = max(x, q[2]); end
            if x < W then DL.RF(fg, x, a, W, b, c, 0.01); end
        end
    end
end
local function over(a, b) local w, h = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1]), min(a[2] + a[4], b[2] + b[4]) - max(a[2], b[2]); return (w > 0 and h > 0) and w * h or 0; end
-- DLSS 5: VanaCore's own switch ([graphics] dlss5, the one in /vana), with what it needs said. Nothing is changed until it is pressed. It runs on
-- DLSS, so On turns that on too (and FSR off, as VanaCore's own DLSS switch does)
function H.dlss()                                                    -- -> can it run here, is it on, what to say
    local V = rawget(_G, 'vana');
    if not (V and V.config and V.config.get and V.graphics and V.graphics.info) then return false, false, 'This VanaCore does not have it.'; end
    local ok, i = pcall(V.graphics.info);
    if not ok or type(i) ~= 'table' then return false, false, 'VanaCore has not said yet if it can run.'; end
    local function get(q) local a, v = pcall(V.config.get, 'graphics', q); return a and tostring(v or ''):lower() or ''; end
    if i.running and i.running ~= 'd3d12' then return false, false, 'Not available: the game has to run in DirectX 12 (/vana, Graphics).'; end
    if i.dlss5 == false then
        local why = tostring(i.dlss5_why or ''); if why == '' then why = 'it can not run on this PC'; end
        return false, false, 'Not available: ' .. why:gsub('%.$', '') .. '.';
    end
    if i.dlss_card == false then return false, false, 'Not available: it needs an NVIDIA RTX 50 card.'; end
    local base = get('dlss'); base = base ~= '' and base ~= 'off' and base ~= '0';
    local on = base and (tonumber(get('dlss5')) or 0) ~= 0;
    return true, on, on and 'On.' or base and 'Ready. Press On to start it.' or 'Ready. On turns DLSS on with it, and FSR off.';
end
function H.dlss_set(on)
    local can = H.dlss();
    if not can then return false; end
    local function put(q, v) return pcall(vana.config.set, 'graphics', q, v); end
    if on then
        local a, v = pcall(vana.config.get, 'graphics', 'dlss'); v = a and tostring(v or ''):lower() or '';
        if v == '' or v == 'off' or v == '0' then put('fsr', 'off'); put('dlss', 'on'); end
    end
    return put('dlss5', on and '1' or '0');
end
function H.setrows(dl, list_, pre, x, y, W, k, lab)                  -- (a piece's settings, one under the other)
    local cg = cfg();
    local cx, cw = x + (lab or 188) * k, W - (lab or 188) * k;
    for i, row in ipairs(list_) do
        local yy = y + (i - 1) * floor(min(40 * k, H.pitch or 40 * k));
        O.words(dl, 'omni', 14.5 * k, row[2], x, yy + 5 * k, WH, 1, 0, ((lab or 188) - 8) * k);
        local id = pre .. i;
        if row[1] == 'num' then num_row(dl, row, id, cx, yy, cw, k);
        elseif row[1] == 'hue' then                                  -- (a strip of colours; a click makes it yours)
            local n = 18;
            local cwd = floor(min(cw, 430 * k) / n);
            for j = 1, n do
                local c = O.hue(j);
                local bx = cx + (j - 1) * cwd;
                local hit, hov = press(id .. '_' .. j, bx, yy, cwd - 2, 28 * k);
                DL.RF(dl, bx, yy, bx + cwd - 2, yy + 28 * k, (YUI_U4K or U4)(c[1], c[2], c[3], 1), 0);
                local on = cg.ob_tint == 'own' and (tonumber(cg.ob_hue) or 1) == j;
                if on or hov then DL.R(dl, bx - 1, yy - 1, bx + cwd - 1, yy + 28 * k + 1, (YUI_U4K or U4)(1, 1, 1, 1), 0, 0, on and 3 or 1); end
                if hit then cg.ob_hue, cg.ob_tint = j, 'own'; H.dirty = os.clock(); end
            end
        elseif row[1] == 'dlss' then
            local now = os.clock();                                  -- (asked twice a second, not every frame)
            local S = H.dls; if not S or now - S[4] > 0.5 or now < S[4] then local a, b, c = H.dlss(); S = { a, b, c, now }; H.dls = S; end
            for j = 1, 2 do
                local want = j == 1;
                if tag(dl, id .. '_' .. j, cx + (j - 1) * 77 * k, yy, 72 * k, 28 * k, want and 'On' or 'Off', 1.05 * k, S[1] and S[2] == want or (not S[1] and not want), not S[1]) and S[1] then H.dlss_set(want); H.dls = nil; end
            end
            for q, s in ipairs(wrap(13 * k, S[3], W - 4)) do if q < 4 then O.words(dl, 'omni', 13 * k, s, x, yy + 24 * k + q * 18 * k, S[1] and SOFT or GREY, 1, 0); end end
        elseif row[1] == 'pad' then                                  -- (its four buttons and its triggers, as the bar shows them)
            for j, q in ipairs({ 7, 6, 5, 4 }) do O.X.glyph(dl, q, cx + (14 + (j - 1) * 34) * k, yy + 14 * k, 12 * k, 1); end
            local g = O.X.grips();
            O.words(dl, 'omni', 14 * k, table.concat(g, '   '), cx + 150 * k, yy + 5 * k, SOFT, 1, 0);
        elseif row[1] == 'room' then                                 -- (space for the line above)
        elseif row[1] == 'do' then if tag(dl, id, cx, yy, 110 * k, 28 * k, row[3], 1.1 * k) then row[4](); H.dirty = os.clock(); end
        else
            local list, v = row[4], cg[row[3]];
            if row[1] == 'on' then list = { { 'On', true }, { 'Off', false } }; if row[4] then v = v == true; else v = v ~= false; end end   -- (row[4]: off until it's set)
            local bw = floor((cw - (#list - 1) * 5 * k) / #list);
            if row[1] == 'on' then bw = floor(min(72 * k, bw)); end
            for j, q in ipairs(list) do
                if tag(dl, id .. '_' .. j, cx + (j - 1) * (bw + 5 * k), yy, bw, 28 * k, q[1], 1.05 * k, v == q[2]) then set(row, q[2]); end
            end
        end
    end
end
local function kept() if H.dirty and os.clock() - H.dirty > 1 then H.dirty = nil; E.save(); end end
-- /omni: every piece on the left, its settings on the right. The rest of the old settings are one button away.
local GENERAL = { 'General', nil, "The whole look at once. Changes show right away and are saved by themselves.",
    { { 'num', 'Size of everything', 'scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'pick', 'Highlights', 'ob_tint', { { 'Theme color', 'orange' }, { 'My job color', 'job' }, { 'My own', 'own' } } }, { 'hue', 'Your own color', 'ob_hue' }, { 'pick', 'Corners', 'corners', { { 'Rounded', 'round' }, { 'Square', 'square' } } }, { 'on', 'OmniUI effect icons', 'omni_fx' },
      { 'on', 'Loading screen', 'omni_load' }, { 'on', 'Zone name when you arrive', 'omni_zone' }, { 'on', 'Training regime on screen', 'omni_valor' }, { 'on', 'Magic bursts on screen', 'omni_burst' },
      { 'on', 'Party health in job color', 'omni_jobhp' }, { 'on', 'Menus in OmniUI style', 'game_menus' }, { 'num', 'Menu size', 'gm_scale', 0.6, 2.0, 0.05, '%.2fx' }, { 'on', "The game's own top bar", 'omni_helpbar', true }, { 'on', "OmniUI's letters in the game's windows", 'omni_letters' }, { 'on', 'Lock everything in place', 'locked', true } } };
function H.zone_failed() H.nozone = true; end
front = function(what) if H.infront ~= what then H.infront = what; pcall(imgui.SetNextWindowFocus); end end   -- (a card comes up over the rest, once)
function H.toggle() H.open = not H.open; H.infront = nil; end
-- /omni: everything in one window. Groups down the left, each with its pages along the top. A page is one of the steps above, a
-- page of the older settings drawn in here (old: its tab, its sections, and the rows to take or leave), or one with a drawing of its own.
local function set_of(t) local o = {}; for _, v in ipairs(t or {}) do o[v] = true; end return o; end
local function old(tab, show, only, drop) return { old = tab, show = show and set_of(show) or nil, only = only and set_of(only) or nil, drop = drop and set_of(drop) or nil }; end
H.GROUPS = {
    { 'General', { { 'Themes', 'Pick your theme' }, { 'Menus and apps', 'Extend your theme' }, { 'Look', GENERAL }, { 'DLSS 5', 'DLSS 5' }, { 'Menu tooltip', 'Menu tooltip' }, { 'Game menus', 'Game menus' }, { 'Letters', 'Game letters' }, { 'Zones', 'Changing zone' }, { 'Party Finder', 'Party Finder' }, { 'Screen and menus', old(1, { 'SIZE', 'GAME MENUS', 'MOVING' }) }, { 'Away screen', old(1, { 'AFK SCREEN' }) }, { 'Updates', 'updates' }, { 'Saved layouts', old(1, { 'MY LAYOUTS' }) } } },
    { 'Action bars', { { 'Layout', 'bars' }, { 'Edit buttons', 'pictures' }, { 'Configuration', 'barconf' } } },
    { 'You', { { 'Health', 'Moving things' }, { 'TP and MP', 'Your TP' }, { 'Effects', 'Your effects' }, { 'Cast bar', 'Cast bar' }, { 'Gear', 'Gear strip' }, { 'Pet', 'Pet' } } },
    { 'Target', { { 'Target', 'Target' }, { 'Its target', "Target's target" }, { 'Monster card', 'Monster card' }, { 'Skillchains', 'Skillchains' }, { 'Enemy list', 'Enemy list' }, { 'Over monsters', old(2, { 'ENEMY PLATES' }) } } },
    { 'Party', { { 'Party', 'Party' }, { 'Alliance', 'Alliance' }, { 'Over their heads', old(3, { 'BARS OVER HEADS' }) }, { 'Alerts and more', old(3, { 'PARTY LIST' }, { 'yui_pfish', 'yui_ptrd', 'yui_pinv', 'yui_pbord', 'yui_pfar' }) }, { 'Hide effects', old(13) } } },
    { 'Map', { { 'Minimap', 'Minimap' }, { 'On the map', 'On the map' }, { 'Compass', 'Compass' } } },
    { 'Treasure', { { 'Treasure', 'Treasure' }, { 'When you win', old(10, { 'TREASURE POOL' }, { 'yui_lootg', 'yui_gottry' }) } } },
    { 'Damage', { { 'Damage meter', 'Damage meter' }, { 'More', old(8, { 'DAMAGE METER' }, { 'yui_dm_on', 'yui_dm_min', 'yui_dm_mode', 'RESET THE NUMBERS' }) } } },
    { 'Chat', { { 'Chat', 'Chat' }, { 'Windows', old(5, { 'CHAT', 'HISTORY' }, nil, { 'yui_sanc', 'yui_c2' }) }, { 'Combat text', old(5, { 'COMBAT LOG' }) }, { 'Tabs and text', old(5, { 'LOOK', 'TEXT' }) }, { 'Colors', old(5, { 'COLOURS' }) } } },
    { 'Timers', { { 'Timers', 'Timers' }, { 'What they show', old(7, { 'COOLDOWNS' }, nil, { 'yui_tm' }) } } },
    { 'Sounds', { { 'Sounds', old(11, { 'YOUR TP', 'YOU', 'PARTY', 'TREASURE POOL', 'ACTION BARS' }) } } },
    { 'My setups', { { 'My setups', 'setups' } } },
    { 'Keys', { { 'Keys', old(14, { 'OPEN / CLOSE THE PANEL' }) } } },
};
H.BARCONF = { 'Bars', 'Buttons', 'Controller' };                      -- (Action bars > Configuration: its three parts)
local PADS = old(12, { 'ACTION BARS' }, { 'yui_mbon', 'yui_mbbt', 'yui_mblearn', 'yui_mbforget', 'yui_mbsw', 'yui_mbpd', 'yui_mbarw' });
function H.page_at(g, p)                                             -- (-> its group, its page, what is on it)
    local G = H.GROUPS[max(1, min(#H.GROUPS, g or 1))];
    local P = G[2][max(1, min(#G[2], p or 1))];
    local w = P[2];
    if w == 'barconf' then local t = H.bct or 1; if t == 2 then w = 'Action buttons'; elseif t == 3 then w = PADS; elseif cfg().ox_layout == 'classic' then w = 'Action bars'; end end
    if type(w) == 'string' and w ~= 'barconf' and w ~= 'pictures' and w ~= 'bars' and w ~= 'setups' and w ~= 'updates' then for _, st in ipairs(H.STEPS) do if st[1] == w then w = st; break; end end end
    return G, P, w;
end
function H.show(name)                                                -- (open at the page of that name)
    for g, G in ipairs(H.GROUPS) do for p, P in ipairs(G[2]) do if P[1] == name then H.grp, H.pgs = g, H.pgs or {}; H.pgs[g] = p; end end end
    H.open, H.infront = true, nil;
end
function H.panel()
    local k, cg = base(), cfg();
    local W, HH = floor(1200 * k), floor(740 * k);
    local go = nil;
    H.grp, H.pgs = max(1, min(#H.GROUPS, H.grp or 1)), H.pgs or {};
    local G, P, w = H.page_at(H.grp, H.pgs[H.grp]);
    H.incard = true;
    front('settings');
    window('OmniUI Settings##omni_settings', 'op_x', 'op_y', W, HH, function(SW, SH) return (SW - W) / 2, (SH - HH) * 0.35; end, function(dl, x, y)
        card(dl, x, y, W, HH);
        DL.RF(dl, x + 13, y + 69 * k, x + W - 13, y + HH - 58 * k, U4(0.028, 0.064, 0.121, (OMNI_THEME and OMNI_THEME.id == 'pearl') and 0.20 or 0.55), 0);
        local lite, deep = O.job();
        two(dl, 42 * k, 'OMNIUI', x + 26 * k, y + 16 * k, lite, 1);
        O.words(dl, 'omni', 13 * k, 'Version ' .. tostring(addon and addon.version or '') .. '.  Type /omni to open or close this', x + 158 * k, y + 32 * k, GREY, 1, 0);
        if tag(dl, 'p_x', x + W - 64 * k, y + 20 * k, 36 * k, 34 * k, 'X', 1.2 * k) then go = 'x'; end
        if tag(dl, 'p_edit', x + W - 210 * k, y + 20 * k, 138 * k, 34 * k, 'Edit layout', 1.15 * k, true) then go = 'edit'; end
        if tag(dl, 'p_walk', x + W - 366 * k, y + 20 * k, 148 * k, 34 * k, 'Run installer', 1.1 * k) then go = 'walk'; end
        DL.RF(dl, x + 12, y + 68 * k, x + W - 12, y + 69 * k, U4(0.75, 0.80, 0.88, 0.18), 0);
        DL.RF(dl, x + 206 * k, y + 69 * k, x + 207 * k, y + HH - 24 * k, U4(0.75, 0.80, 0.88, 0.18), 0);
        local function lit(x0, y0, x1, y1) local a, b = U4(lite[1] * 0.90, lite[2] * 0.85, lite[3] * 0.80, 1), U4(deep[1], deep[2], deep[3], 1); DL.RFM(dl, x0, y0, x1, y1, a, a, b, b); DL.R(dl, x0, y0, x1, y1, U4(0, 0, 0, 1), 0, 0, 1); end
        local rh = floor(min(44 * k, (HH - 108 * k) / #H.GROUPS));
        for i, g in ipairs(H.GROUPS) do
            local yy = y + 80 * k + (i - 1) * rh;
            local hit, hov = press('grp' .. i, x + 18 * k, yy, 180 * k, rh - 3);
            if i == H.grp then lit(x + 18 * k, yy, x + 198 * k, yy + rh - 3); elseif hov then DL.RF(dl, x + 18 * k, yy, x + 198 * k, yy + rh - 3, U4(0.12, 0.27, 0.43, 0.9), 0); end
            O.words(dl, 'omni', 15 * k, g[1], x + 30 * k, yy + (rh - 3) / 2 - 10 * k, WH, 1, 0, 164 * k);
            if hit then H.grp = i; H.infront = 'settings'; end
        end
        local rx, rw = x + 228 * k, W - 252 * k;
        local ry = y + 82 * k;
        if G[1] == 'Action bars' then local tw = O.words(dl, 'omnihead', 38 * k, 'ACTION ', rx, ry - 8 * k, WH, 1, 0); O.words(dl, 'omnihead', 38 * k, 'BARS', rx + tw, ry - 8 * k, lite, 1, 0); ry = ry + 34 * k; end
        if #G[2] > 1 then                                            -- (this group's pages)
            local cx = rx;
            for i, p in ipairs(G[2]) do
                local tw = floor(O.width('omni', 14 * k, p[1]) + 26 * k);
                if cx > rx and cx + tw > rx + rw then cx, ry = rx, ry + 37 * k; end   -- (no room left: a second row)
                local hit, hov = press('sub' .. H.grp .. '_' .. i, cx, ry, tw, 32 * k);
                if p == P then lit(cx, ry, cx + tw, ry + 32 * k);
                else local u = hov and 1.5 or 1; DL.RF(dl, cx, ry, cx + tw, ry + 32 * k, U4(0.060 * u, 0.150 * u, 0.250 * u, 0.95), 0); DL.R(dl, cx, ry, cx + tw, ry + 32 * k, U4(0, 0, 0, 1), 0, 0, 1); end
                O.words(dl, 'omni', 14 * k, p[1], cx + tw / 2, ry + 7 * k, WH, 1, 0.5);
                if hit then H.pgs[H.grp] = i; end
                cx = cx + tw + 5 * k;
            end
            ry = ry + 46 * k;
        end
        if P[2] == 'barconf' then
            for i, t in ipairs(H.BARCONF) do if tag(dl, 'bct' .. i, rx + (i - 1) * 110 * k, ry, 104 * k, 28 * k, t, 1.05 * k, (H.bct or 1) == i) then H.bct = i; end end
            ry = ry + 44 * k;
        end
        local rh_ = y + HH - 26 * k - ry;
        if O.pad and O.pad.active then O.words(dl, 'omni', 12 * k, 'D-pad: move, change a slider     Confirm: press     L1 / R1: pages     Cancel: back, then close', x + W - 26 * k, y + HH - 23 * k, GREY, 1, 1); end
        if w == 'pictures' then O.pictures(dl, rx, ry, rw, rh_, k);
        elseif w == 'bars' then O.X.page(dl, rx, ry, rw, rh_, k);
        elseif w == 'barconf' then O.X.conf(dl, rx, ry, rw, rh_, k);
        elseif w == 'updates' then if E.C.UPD and E.C.UPD.D then E.C.UPD.panel(E.C.UPD.D, dl, rx, ry, rw, k); else O.words(dl, 'omni', 14 * k, 'Updates are not available here.', rx, ry, WH, 1, 0); end
        elseif w == 'setups' then H.setups(false, { dl = dl, x = rx - 26 * k, y = ry - 60 * k, W = min(rw + 52 * k, 760 * k) });
        elseif w.old then
            local ok, err = pcall(E.C.oldpage, { x = rx - 4 * k, y = ry, w = rw + 8 * k, h = rh_, tab = w.old, id = H.grp .. '_' .. (H.pgs[H.grp] or 1), ps = k * 0.98, show = w.show, only = w.only, drop = w.drop });
            if not ok then E.err('omnihud page', err); O.words(dl, 'omni', 14 * k, 'This page could not be shown.', rx, ry, WH, 1, 0); end
        else
            two(dl, 36 * k, w[5] or w[1], rx, ry - 4 * k, lite, 1, rw);
            local lines = wrap(13.5 * k, w[6] or w[3], min(rw, 760 * k));
            for i, t in ipairs(lines) do O.words(dl, 'omni', 13.5 * k, t, rx, ry + 42 * k + (i - 1) * 19 * k, SOFT, 1, 0); end
            local ly = ry + 58 * k + #lines * 19 * k;
            local lw = w.look == 'themes' and rw or min(rw, 620 * k);
            if w.look and O.looks then O.looks.draw(dl, w.look, rx, ly, lw, k); ly = ly + O.looks.height(lw, k, w.look); end
            H.pitch = (y + HH - 32 * k - ly) / max(1, #w[4]);         -- (many rows: closer together, never off the window)
            H.setrows(dl, w[4], 'p' .. H.grp .. '_' .. (H.pgs[H.grp] or 1) .. '_', rx, ly, min(rw, 720 * k), k, 250);
            H.pitch = nil;
        end
    end);
    H.incard = false;
    kept();
    if O.want_macro then local id = O.want_macro; O.want_macro = nil; H.open = false; pcall(E.C.mb_edit_open, id); end
    if go then H.open = false; end
    if go == 'edit' then E.EDIT.on = true; elseif go == 'walk' then H.fresh = true; cg.omni_setup, cg.os_step = false, 1; end
end
-- the older pages know which of them is open by the old window's own words for it (their pretend pieces show then); and whatever used to
-- open that window opens this one
function H.sync()
    local u = E.C.UI;
    if not u then return; end
    cfg().panel_pad_nav = false;
    local _, _, w = H.page_at(H.grp, H.pgs and H.pgs[H.grp]);
    local host = H.open and not E.editing() and type(w) == 'table' and w.old or nil;
    if u.open and not H.hosting then H.open = not H.open; H.infront = nil; u.open = false; host = nil;
    elseif H.hosting and not u.open then H.open, host = false, nil; end
    H.hosting = host ~= nil;
    u.open = H.hosting; if host then u.tab = host; end
end
H.sheet = card;
-- /omni edit: everything on the screen as it will stand, a list of the pieces, and the one you picked
local PIECES = nil;
local pieces;
function pieces()
    if PIECES then                                                   -- (and the bars of yours that are on)
        local t = {};
        for _, p in ipairs(PIECES) do if not ((p[1] == 'ob1_x' or p[1] == 'ob2_x') and cfg().ob_use == false) then t[#t + 1] = p; end end
        H.vfp = H.vfp or { 'vf_x', 'Training regime', { { 'num', 'Size', 'vf_size', 0.5, 2.5, 0.05, '%.2fx' } }, { 'on', 'Show', 'omni_valor' } };
        t[#t + 1] = H.vfp;
        if cfg().bu_who == nil then cfg().bu_who = 'me'; end
        H.bup = H.bup or { 'bu_x', 'Magic burst', { { 'num', 'Size', 'bu_size', 0.5, 2.5, 0.05, '%.2fx' }, { 'pick', 'Whose', 'bu_who', { { 'Mine', 'me' }, { 'My party too', 'party' } } } }, { 'on', 'Show', 'omni_burst' } };
        t[#t + 1] = H.bup;
        H.gmsp = H.gmsp or { 'gms_x', 'Action menu lists', {} };
        t[#t + 1] = H.gmsp;
        H.gmp = H.gmp or { { 'gmi_x', 'Items', {} }, { 'gmc_x', 'Main menu lists', {} } };
        for _, p in ipairs(H.gmp) do t[#t + 1] = p; end
        for b = 0, O.X and 6 or -1 do
            local on = b == 0 and 'ox_cross' or 'ox' .. b;
            if cfg()[on] == true then
                H.oxp = H.oxp or {};
                H.oxp[b] = H.oxp[b] or { 'ox' .. b .. '_x', b == 0 and 'Cross bar' or 'Bar ' .. b, { { 'num', 'Size', 'ox' .. b .. '_size', 0.4, 2.5, 0.05, '%.2fx' }, b > 0 and { 'num', 'Buttons', 'ox' .. b .. '_n', 1, b == 1 and 20 or 12, 1, '%.0f' } or { 'num', 'Sets', 'ox0_sets', 1, 3, 1, '%.0f' } }, { 'on', 'Show', on, true } };
                t[#t + 1] = H.oxp[b];
            end
        end
        return t;
    end
    PIECES = {};
    local cut = { alliance_x = { 'Alliance 1', 2 }, ally2_x = { 'Alliance 2', 3 }, ob1_x = { 'Ctrl bar', 2 }, ob2_x = { 'Alt bar', 3 }, map_x = { 'Minimap' }, oy_x = { 'You' }, ot_x = { 'TP and MP' }, chat2_x = { 'Combat log' }, tipi_x = { 'Item card' }, got_x = { 'Items you got' } };
    local seen = {};
    for _, st in ipairs(H.STEPS) do
        for _, kx in ipairs(st[2] or {}) do
            if not seen[kx] and not kx:find('^ox') then
                seen[kx] = true;
                local rows, show = {}, nil;
                for i, row in ipairs(st[4]) do
                    local c = cut[kx];
                    if row[1] == 'on' and i == 1 then show = row;
                    elseif not ((kx == 'alliance_x' or kx == 'ob1_x') and row[3] and (row[3] == 'ally2_scale' or row[3] == 'ob2_size')) and not ((kx == 'ally2_x' or kx == 'ob2_x') and row[3] and (row[3] == 'ally1_scale' or row[3] == 'ob1_size')) and #rows < 3 then rows[#rows + 1] = row; end
                    if kx == 'ot_x' then show = nil; end
                end
                PIECES[#PIECES + 1] = { kx, (cut[kx] and cut[kx][1]) or st[1], rows, show };
            end
        end
    end
    return pieces();
end
local function places() local cg, t = cfg(), {}; for _, q in ipairs(KEEP) do t[q] = cg[q]; end return t; end
local function same(a, b) for _, q in ipairs(KEEP) do if a[q] ~= b[q] then return false; end end return true; end
function H.edit()
    if O.pick then return; end                                       -- (choosing an icon: nothing over it)
    local cg, k = cfg(), base();
    local SW, SH = E.screen();
    local lite, deep = O.job();
    local list = pieces();
    local ED = E.EDIT;
    local bg, fg = imgui.GetBackgroundDrawList(), imgui.GetForegroundDrawList();
    DL.RF(bg, 0, 0, SW, SH, U4(0.022, 0.051, 0.098, 0.40), 0);
    if cg.oe_grid ~= false then
        for gx = 0, SW, 40 do DL.L(bg, gx, 0, gx, SH, U4(1, 1, 1, 0.05), 1); end
        for gy = 0, SH, 40 do DL.L(bg, 0, gy, SW, gy, U4(1, 1, 1, 0.05), 1); end
        DL.L(bg, SW / 2, 0, SW / 2, SH, U4(lite[1], lite[2], lite[3], 0.35), 1.5);
        DL.L(bg, 0, SH / 2, SW, SH / 2, U4(lite[1], lite[2], lite[3], 0.18), 1);
    end
    -- undo: a step each time something has moved or been resized and let go
    H.undo = H.undo or {};
    if not imgui.IsMouseDown(0) then
        local now_ = places();
        if H.last and not same(H.last, now_) and not H.undoing then H.undo[#H.undo + 1] = H.last; if #H.undo > 40 then table.remove(H.undo, 1); end end
        H.last, H.undoing = now_, false;
    end
    local W = floor(372 * k);
    local rows = floor((#list + 1) / 2);
    local sel = nil;
    for _, p in ipairs(list) do if p[1] == H.sel then sel = p; end end
    local mx, my = imgui.GetMousePos();
    local boxes, small = {}, nil;
    for _, p in ipairs(list) do
        local r = E.rect(p[1]);
        if r then
            boxes[p[1]] = r;
            if mx >= r[1] and mx <= r[1] + r[3] and my >= r[2] and my <= r[2] + r[4] and (not small or r[3] * r[4] < small[2]) then small = { p[1], r[3] * r[4] }; end
        end
    end
    local pn = H.panelrect;
    local onpanel = pn and mx >= pn[1] and mx <= pn[1] + pn[3] and my >= pn[2] and my <= pn[2] + pn[4];
    if imgui.IsMouseClicked(0) and small and not onpanel then H.sel = small[1]; end
    if ED.drag then for _, p in ipairs(list) do if p[1] == ED.drag then H.sel = ED.drag; end end end
    for _, p in ipairs(list) do                                      -- (each piece's frame and its name)
        local r = boxes[p[1]];
        if r then
            local on = p[1] == H.sel;
            DL.R(bg, r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3, on and U4(lite[1], lite[2], lite[3], 1) or U4(1, 1, 1, 0.45), 0, 0, on and 2.5 or 1);
        end
    end
    ED.last_hot = ED.grips(fg, boxes);
    for _, g in ipairs(ED.guides or {}) do
        if g[1] == 'v' then DL.L(fg, g[2], 0, g[2], SH, U4(lite[1], lite[2], lite[3], 0.9), 1.2); else DL.L(fg, 0, g[2], SW, g[2], U4(lite[1], lite[2], lite[3], 0.9), 1.2); end
    end
    local nr = sel and #sel[3] or 0;
    local HH = floor((104 + rows * 31 + (sel and 88 or 0) + nr * 40 + 98) * k);
    local go = nil;
    H.incard = true;
    front('edit');
    window('OmniUI Edit layout##omni_edit', 'oe_x', 'oe_y', W, HH, function() return (SW - W) / 2, 100 * k; end, function(dl, x, y)
        H.panelrect = { x, y, W, HH };
        card(dl, x, y, W, HH);
        two(dl, 34 * k, 'EDIT LAYOUT', x + 16 * k, y + 12 * k, lite, 1);
        if tag(dl, 'e_undo', x + W - 86 * k, y + 14 * k, 70 * k, 30 * k, 'Undo', 1.1 * k, false, #H.undo == 0) and #H.undo > 0 then
            local t = table.remove(H.undo);
            for _, q in ipairs(KEEP) do cg[q] = t[q]; end
            H.last, H.undoing, H.dirty = nil, true, os.clock();
        end
        for i, t in ipairs(wrap(13 * k, 'Drag anything to move it. Pick a piece to change it or hide it.', W - 32 * k)) do O.words(dl, 'omni', 13 * k, t, x + 16 * k, y + 52 * k + (i - 1) * 18 * k, SOFT, 1, 0); end
        local cw = floor((W - 38 * k) / 2);
        for i, p in ipairs(list) do
            local px, py = x + 16 * k + ((i - 1) % 2) * (cw + 6 * k), y + 98 * k + floor((i - 1) / 2) * 31 * k;
            local shown = not p[4] or (p[4][4] and cg[p[4][3]] == true) or (not p[4][4] and cg[p[4][3]] ~= false);
            local ew = p[4] and 30 * k or 0;
            if tag(dl, 'e_p' .. i, px, py, cw - ew, 27 * k, p[2], 1.05 * k, p[1] == H.sel, not shown) then H.sel = p[1]; end
            if p[4] then
                if tag(dl, 'e_s' .. i, px + cw - ew + 1, py, ew - 1, 27 * k, '', k) then cg[p[4][3]] = not shown; H.dirty = os.clock(); end
                local tx = E.tex(shown and 'basic/eye.png' or 'basic/hide.png');
                if tx then DL.I(dl, tx.ptr, px + cw - ew + 5 * k, py + 3 * k, px + cw - ew + 26 * k, py + 24 * k, 0, 0, 1, 1, U4(1, 1, 1, shown and 1 or 0.55)); end
            end
        end
        local yy = y + (104 + rows * 31) * k;
        if sel then
            DL.RF(dl, x, yy, x + W, yy + 1, U4(0, 0, 0, 0.7), 0);
            two(dl, 24 * k, sel[2], x + 16 * k, yy + 10 * k, lite, 1);
            local r = boxes[sel[1]];
            O.words(dl, 'omni', 12.5 * k, r and ('At %d, %d'):format(r[1], r[2]) or 'Hidden, or nothing to show', x + W - 16 * k, yy + 16 * k, GREY, 1, 1);
            H.setrows(dl, sel[3], 'e_r' .. sel[1], x + 16 * k, yy + 44 * k, W - 32 * k, k, 112);
            local by = yy + 44 * k + nr * 40 * k;
            local kx, ky = sel[1], (sel[1]:gsub('_x$', '_y'));
            if tag(dl, 'e_mid', x + 16 * k, by, cw, 30 * k, 'Center it', 1.05 * k) and r then cg[kx] = floor((SW - r[3]) / 2); H.dirty = os.clock(); end
            if tag(dl, 'e_back', x + 22 * k + cw, by, cw, 30 * k, 'Put back', 1.05 * k) then if kx == 'chat_x' or kx == 'chat2_x' then cg[kx], cg[ky] = kx == 'chat_x' and 20 or 660, floor(SH - 330 * k); elseif kx == 'om_x' then cg[kx], cg[ky] = floor(SW - 440 * k), floor(SH - 320 * k); else cg[kx], cg[ky] = -1, -1; end H.dirty = os.clock(); end
        end
        local ly = y + HH - 86 * k;                                  -- (what happens to it all once you are done here)
        if tag(dl, 'e_lock', x + 16 * k, ly, W - 32 * k, 32 * k, cg.locked and 'Everything locks when you press Done' or 'Lock everything when I am done', 1.05 * k, cg.locked == true) then cg.locked = not cg.locked; H.dirty = os.clock(); end
        local by = y + HH - 46 * k;
        if tag(dl, 'e_grid', x + 16 * k, by, 90 * k, 34 * k, 'Grid', 1.1 * k, cg.oe_grid ~= false) then cg.oe_grid = cg.oe_grid == false; H.dirty = os.clock(); end
        if tag(dl, 'e_set', x + 112 * k, by, 100 * k, 34 * k, 'Settings', 1.1 * k) then go = 'set'; end
        if tag(dl, 'e_done', x + 218 * k, by, W - 234 * k, 34 * k, 'Done', 1.15 * k, true) then go = 'done'; end
    end);
    H.incard = false;
    kept();
    if go then ED.on, ED.drag, ED.guides, H.undo, H.last = false, nil, {}, nil, nil; H.infront = nil; E.save(); if go == 'set' then H.open = true; end end
end
function H.walking() return H.walk_on == true; end
function H.start()
    local cg = cfg();
    H.walk_on, H.at = true, nil;
    H.old = {};
    for _, q in ipairs(KEEP) do H.old[q] = cg[q]; end
    if type(cg.os_old) == 'table' then H.old = cg.os_old; else cg.os_old = H.old; end   -- (reloaded half way: the places from before it all)
    if cg.ob_layout == nil then cg.ob_layout = 'rows'; end
    if cg.os_places == nil then                                      -- (the very first time: OmniUI's layout; later: yours as it is)
        if cg.os_ever then cg.os_places = 'mine'; else
            cg.os_places, cg.os_all = 'omni', 1.0; H.arrange(1.0);
            if O.looks then O.looks.untouched(); end                 -- (a new player: the game's windows and other add-ons stay as they are until picked)
        end
    end
    cg.os_step = max(1, min(#H.STEPS, floor(tonumber(cg.os_step) or 1)));
    E.EDIT.on = true;                                                -- (every piece shows, with pretend ones where needed)
end
function H.finish()
    local cg = cfg();
    H.walk_on, H.old = false, nil;
    cg.os_ever = true;
    cg.omni_setup, cg.os_step, cg.os_places, cg.os_all, cg.os_old = true, 1, nil, nil, nil;
    E.EDIT.on, E.EDIT.drag, E.EDIT.guides = false, nil, {};
    E.save();
end
function H.walk()                                                    -- (drawn last, in Edit Mode's place)
    if O.pick then return; end                                       -- (choosing an icon: nothing over it)
    local cg, k = cfg(), base();
    local SW, SH = E.screen();
    local n = max(1, min(#H.STEPS, tonumber(cg.os_step) or 1));
    local st = H.STEPS[n];
    local lite, deep = O.job();
    local W = floor((st.logo and 640 or st.wide or 540) * k);
    local ban = st.logo and floor((W - 28) * 474 / 1024) or 0;        -- (the logo, over the first step)
    H.lines = H.lines or {};
    local lk = n .. ':' .. floor(W);
    local lines = H.lines[lk] or { '', '', '', '' };                 -- (measured inside the card the first time: words can't be measured outside a window)
    local top = ban + floor(92 * k) + #lines * floor(20 * k) + floor(12 * k);
    local lh = st.look and O.looks and O.looks.height(W - 52 * k, k, st.look) or 0;   -- (the pictures of before and after)
    local HH = top + #st[4] * floor(40 * k) + lh + floor(76 * k);
    -- the piece, lit; the card where it isn't in its way
    local holes, boxes, gone = {}, {}, st[2] ~= nil;
    for _, kx in ipairs(st[2] or {}) do
        local r = E.rect(kx);
        if r then holes[#holes + 1] = { r[1] - 8, r[2] - 8, r[3] + 16, r[4] + 16 }; boxes[kx] = r; gone = false; end
    end
    if H.at ~= n or (H.card and not imgui.IsMouseDown(0)) then
        local best, spot = nil, nil;
        for i, p in ipairs({ { 0.5, 0.5 }, { 0.5, 0.42 }, { 0.72, 0.5 }, { 0.28, 0.5 }, { 0.5, 0.96 }, { 0.5, 0.04 }, { 0.97, 0.5 }, { 0.03, 0.5 }, { 0.97, 0.96 }, { 0.03, 0.96 }, { 0.97, 0.04 }, { 0.03, 0.04 } }) do
            local c = { floor((SW - W) * p[1]), floor((SH - HH) * p[2]), W, HH };
            local bad = i * 0.01;
            for _, h in ipairs(holes) do bad = bad + over(c, h); end
            if best == nil or bad < best then best, spot = bad, c; end
        end
        local now_bad = 0;
        if H.card and H.at == n then for _, h in ipairs(holes) do now_bad = now_bad + over({ H.card[1], H.card[2], W, HH }, h); end end
        if H.at ~= n or (now_bad > 0 and best < now_bad * 0.5) then H.card = spot; end   -- (it stays put unless the piece is under it)
        H.at = n;
    end
    local X, Y = H.card[1], max(0, min(H.card[2], SH - HH));
    local fg = imgui.GetForegroundDrawList();
    holes[#holes + 1] = { X - 3, Y - 3, W + 6, HH + 8 };
    veil(fg, holes, SW, SH);
    local pulse = 0.65 + 0.35 * math.sin(os.clock() * 4);
    for _, r in pairs(boxes) do DL.R(fg, r[1] - 8, r[2] - 8, r[1] + r[3] + 8, r[2] + r[4] + 8, U4(lite[1], lite[2], lite[3], pulse), 0, 0, 2); end
    E.EDIT.last_hot = E.EDIT.grips(fg, boxes);
    for _, g in ipairs(E.EDIT.guides or {}) do
        if g[1] == 'v' then DL.L(fg, g[2], 0, g[2], SH, U4(lite[1], lite[2], lite[3], 0.9), 1.2); else DL.L(fg, 0, g[2], SW, g[2], U4(lite[1], lite[2], lite[3], 0.9), 1.2); end
    end
    local go = nil;
    cg.os_x, cg.os_y = X, Y;
    H.incard = true;
    front('step' .. n);
    window('OmniUI Setup##omni_setup', 'os_x', 'os_y', W, HH, nil, function(dl, x, y)
        card(dl, x, y, W, HH, ban > 0);
        if ban > 0 then
            local t = E.tex('omni_welcome.png');
            if t then DL.I(dl, t.ptr, x + 14, y + 32 * k, x + W - 14, y + 32 * k + ban, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        end
        local gp = 3 * k;                                            -- (a mark for each step: done, this one, to come; click one to go there)
        local go_to, at_ = {}, 1;                                    -- (one line of them, from the first to the last)
        for i, s in ipairs(H.STEPS) do if shown_step(s) or i == n then go_to[#go_to + 1] = i; if i == n then at_ = #go_to; end end end
        local mw = (W - 52 * k + gp) / #go_to;
        for q, i in ipairs(go_to) do
            local mx = x + 26 * k + (q - 1) * mw;
            local hit, hov = press('st' .. i, mx, y + 10 * k, mw - gp, 16 * k);
            local c = i == n and lite or i < n and deep or { 0.13, 0.30, 0.42 };
            local u = hov and 1.25 or 1;
            DL.RF(dl, mx, y + 15 * k, mx + mw - gp, y + 20 * k, U4(min(1, c[1] * u), min(1, c[2] * u), min(1, c[3] * u), 1), 0);
            if hit then go = i; end
        end
        if not H.lines[lk] then lines = wrap(14 * k, st[3], W - 52 * k); H.lines[lk] = lines; H.at = nil; end
        local one, rest = st[1]:match('^(.* )(%S+)$');               -- (its last word in the theme's colour)
        if one then local tw = O.words(dl, 'omnihead', 40 * k, one, x + 26 * k, y + ban + 36 * k, WH, 1, 0); O.words(dl, 'omnihead', 40 * k, rest, x + 26 * k + tw, y + ban + 36 * k, lite, 1, 0);
        else two(dl, 40 * k, st[1], x + 26 * k, y + ban + 36 * k, lite, 1, W - 130 * k); end
        O.words(dl, 'omni', 13 * k, at_ .. ' of ' .. #go_to, x + W - 26 * k, y + ban + 52 * k, GREY, 1, 1);
        for i, t in ipairs(lines) do O.words(dl, 'omni', 14 * k, t, x + 26 * k, y + ban + 88 * k + (i - 1) * 20 * k, SOFT, 1, 0); end
        if lh > 0 then O.looks.draw(dl, st.look, x + 26 * k, y + top, W - 52 * k, k); end
        H.setrows(dl, st[4], 'w' .. n .. '_', x + 26 * k, y + top + lh, W - 52 * k, k);
        if gone then O.words(dl, 'omni', 12.5 * k, 'Turned off, or nothing to show here right now.', x + 26 * k, y + HH - 80 * k, GREY, 1, 0); end
        local by, bh = y + HH - 54 * k, 36 * k;
        local back, next_ = H.step_from(n, -1), H.step_from(n, 1);
        if back and tag(dl, 'w_back', x + 26 * k, by, 100 * k, bh, 'Back', 1.15 * k) then go = back; end
        if next_ then
            if tag(dl, 'w_skip', x + W - 306 * k, by, 130 * k, bh, 'Finish now', 1.1 * k) then go = 'end'; end
            if tag(dl, 'w_next', x + W - 166 * k, by, 140 * k, bh, 'Next', 1.15 * k, true) then go = next_; end
        elseif tag(dl, 'w_done', x + W - 166 * k, by, 140 * k, bh, 'Done', 1.15 * k, true) then go = 'end'; end
    end, true);
    H.incard = false;
    if go == 'end' then H.finish();
    elseif go then
        cg.os_step = go; E.save(); H.dirty = nil;
    elseif H.dirty and os.clock() - H.dirty > 1 then H.dirty = nil; E.save(); end
end
function H.frame()                                                   -- (each frame, with the action bars)
    OMNI_ROUND.on = cfg().corners ~= 'square'; OMNI_ROUND.frame(E.screen());
    if O.pad then local ok, err = pcall(O.pad.frame); if not ok then E.err('omnipad', err); end end
    if YUI_MAPCOVER then return; end
    if O.looks then O.looks.tick(); end
    do                                                               -- (the combat text's place, and the old settings' switch for it, kept together)
        local cg = cfg();
        if cg.chat_split == true then cg.chat_combat = 'window'; elseif cg.chat_combat == nil or cg.chat_combat == 'window' then cg.chat_combat = 'tab'; end
    end
    local on = H.on('omni_compass');
    if not H.native() or H.noheld then H.game_compass(on); end
    if vana and vana.gameui and H.gauge ~= H.on('omni_you') then     -- (the game's HP, MP and TP box, that comes up with its menus)
        H.gauge = H.on('omni_you'); pcall(H.gauge and vana.gameui.hide or vana.gameui.show, 'gaugewin');
    end
    local nw = cfg().omni_helpbar ~= true;                           -- (and the network box at the end of the top bar)
    if vana and vana.gameui and (H.net or false) ~= nw then H.net = nw; pcall(nw and vana.gameui.hide or vana.gameui.show, 'network_window'); end
    local cb = H.on('omni_cast') and cfg().castbar ~= false;         -- (your cast: ours, so the game's box goes)
    if vana and vana.gameui and (H.cbhid or false) ~= cb then H.cbhid = cb; pcall(cb and vana.gameui.hide or vana.gameui.show, 'casttime'); end
    if not H.said then H.said = true; print('OmniUI ' .. tostring(addon and addon.version or '') .. ' is running. Type /omni for its settings.'); end
    local mine = H.on('omni_effects');                               -- (what is on you: ours, so the game's row goes)
    if vana and vana.gameui and (H.fxhid or false) ~= mine then H.fxhid = mine; pcall(mine and vana.gameui.hide or vana.gameui.show, 'status_icons'); end
    if mine then local ok, err = pcall(H.fx); if not ok then E.err('omnihud effects', err); end end
    do local ok, err = pcall(H.help); if not ok then E.err('omnihud help', err); end end
    H.setup_tick();
    if O.mob then local ok, err = pcall(O.mob.frame); if not ok then E.err('omnimob', err); end end
    if H.walk_on and not E.EDIT.on then E.EDIT.on = true; end        -- (/omni edit in the middle of it: carried on)
    if cfg().omni_setup ~= true and not H.walk_on then
        local me = 0; pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0; end);
        if me ~= 0 and not H.fresh then                              -- (set up on another character already: offered here first)
            local l = H.setup_list();
            if #l > 0 then
                local ok, go = pcall(H.setups, true);
                H.incard = false;
                if not ok then H.fresh = true; E.err('omnihud setups', go); elseif go == 'fresh' then H.fresh = true; end
                me = 0;
            end
        end
        if me ~= 0 then H.fresh = nil; local ok, err = pcall(H.start); if not ok then H.walk_on = false; cfg().omni_setup = true; E.err('omnihud setup', err); end end
    end
    if E.editing() then local ok, err = pcall(H.list_edit); if not ok then E.err('omnihud lists', err); end if not H.walking() then ok, err = pcall(H.places_edit); if not ok then E.err('omnihud places', err); end end end
    do local ok, err = pcall(H.burst); if not ok then bu = nil; E.err('omnihud burst', err); end end
    do local ok, err = pcall(H.valor_flash); if not ok then H.vf = nil; E.err('omnihud regime', err); end end
    if on then local ok, err = pcall(H.compass); if not ok then E.err('omnihud compass', err); end end
end
function H.late()                                                    -- (after everything else)
    if H.setups_open then H.setups_open = false; H.show('My setups'); end
    H.sync();
    if H.open and not E.editing() then local ok, err = pcall(H.panel); H.incard = false; if not ok then H.open = false; E.err('omnihud settings', err); end end
end
function H.rows(switch, slider, pick, hint)
    switch('##yui_ohy', 'Your bars', 'omni_you', 'Your health, MP and TP as OmniUI draws them.');
    switch('##yui_oht', 'Target', 'omni_target', 'Your target facing your own bar, with its casts, its level and what has landed on it.');
    switch('##yui_ohlt', "OmniUI's letters in the game's windows", 'omni_letters', 'Equipment, macros, items and the rest in the same letters as everything else.');
    switch('##yui_ohfx', 'Your effects', 'omni_effects', "What is on you, in OmniUI's pictures with the time left. Off: the game's own icons.");
    switch('##yui_ohmb', 'Monster card', 'omni_mob', 'Target a monster out of a fight: its level, how it behaves and what it drops.');
    if H.on('omni_mob') then
        slider('##yui_ohmr', 'Drops shown', 'mobc_rows', 3, 30, 1, '%.0f');
        switch('##yui_ohmd', 'Its drops', 'mobc_drops', 'What it drops, and how often. From catseyexi.com.');
        switch('##yui_ohmf', 'Keep it in a fight', 'mobc_fight', 'Off: the card goes when you draw your weapon.');
    end
    switch('##yui_ohg', 'Gear', 'omni_gear', 'What you are wearing; a piece that just changed lights up.');
    switch('##yui_ohk', 'Skillchains', 'omni_chain', 'When to chain, with which weapon skill, and what to burst with.');
    switch('##yui_ohca', 'Cast bar', 'omni_cast', 'What you are casting.');
    switch('##yui_ohti', 'Timers', 'omni_timers', 'Your recasts, and the debuffs on your target if you turn those on.');
    switch('##yui_ohpe', 'Pet', 'omni_pet', 'Your pet, its timers and what it is fighting.');
    switch('##yui_ohp', 'Party and alliance', 'omni_party', 'Small cards for the party, tiles for the alliance.');
    switch('##yui_ohb', 'Party buffs', 'op_buffs', 'Their buffs beside each card.');
    switch('##yui_ohx', 'OmniUI effect icons', 'omni_fx', "Buffs and debuffs in OmniUI's own pictures. Off: the game's.");
    switch('##yui_ohe', 'Enemy list', 'omni_enemy', 'What your party is fighting, who it is attacking, and what has landed on it.');
    switch('##yui_ohl', 'Treasure', 'omni_loot', 'What dropped, with Lot and Pass.');
    switch('##yui_ohc', 'Compass line', 'omni_compass', "A line across the screen in place of the game's compass.");
    if H.on('omni_compass') then
        pick('##yui_ohf', 'Compass follows', 'oc_look', { { 'camera', 'Camera' }, { 'me', 'Character' } });
        switch('##yui_oh1', 'Party on the compass', 'oc_party', "Your party's job icons on the line.");
        switch('##yui_oh2', 'Time and square under it', 'oc_place', "Vana'diel's time and your square on the map.");
    end
    switch('##yui_ohm', 'Minimap', 'omni_map', 'The map round you, with the time, your open bag slots, jobs and gil.');
    pick('##yui_ohw', 'Map picture', 'ow_look', { { 'paint', 'Painted' }, { 'game', 'In game' } });
        slider('##yui_ohz', 'Map zoom', 'map_zoom', 16, 256, 2, '%d');
        switch('##yui_oh3', 'Where the camera looks', 'ow_cone', 'A light wedge on the map.');
    hint('Off: the old look for that piece. Move and size them in Edit mode.');
end
function H.init(env, bars)
    E, O, C, cfg, imgui, DL, U4 = env, bars, env.C, env.cfg, env.imgui, env.DL, env.U4;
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
    ashita.events.register('unload', 'omnihud_unload', function() SETS.last = nil; if my_name() ~= '' then pcall(H.setup_save, my_name()); end H.game_compass(false); pcall(function() vana.config.release(); end); end);
end
return H;
