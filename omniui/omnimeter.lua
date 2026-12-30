-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnimeter.lua : the damage meter in OmniUI's look. Made on YunaUI - Copyright (C) 2026 Yunas -
-- https://github.com/YunasXI/yunaui - and under its license: GPL-3.0 with the YunaUI attribution term; see LICENSE and NOTICE.
-- dps.lua counts, as before; this draws what it counted: one solid bar each in the job's colour.
local R = {};
local E, O, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
R.DEFAULTS = { omni_meter = true, om_size = 1.0, om_rows = 6, om_dps = true, om_dark = 0.62 };
local WH, GREY, SOFT, RED = { 1, 1, 1 }, { 0.82, 0.82, 0.85 }, { 0.93, 0.93, 0.95 }, { 1.0, 0.36, 0.36 };
local TABS = { { 1, 'Damage', 'DAM', 'AGE' }, { 5, 'Healing', 'HEAL', 'ING' }, { 4, 'Taken', 'DAMAGE ', 'TAKEN' }, { 3, 'Enmity', 'ENM', 'ITY' } };
local SAMPLE = { { 'Paradoxical', 1, 128400, true }, { 'Borlin', 11, 97250 }, { 'Tenzo', 12, 90110 }, { 'Kett', 4, 71300 }, { 'Auric', 7, 38800 }, { 'Cinna', 10, 12950 } };
function R.on() return cfg ~= nil and cfg().omni_meter ~= false; end
function R.short(n)                                                  -- (950, 12.4k, 1.28m)
    n = tonumber(n) or 0;
    if n < 10000 then return tostring(floor(n + 0.5)); elseif n < 1000000 then return ('%.1fk'):format(n / 1000); end
    return ('%.2fm'):format(n / 1000000);
end
-- one bar: r = { name, job, total, me, target }, f how full, right = the words at its right, from the edge in
local function bar(dl, x, y, w, h, r, n, f, right, hov, k)
    local lite, deep = O.jobcol(r.job);
    DL.RF(dl, x, y, x + w, y + h, U4(0.055, 0.125, 0.225, 0.55), 0);
    f = max(0, min(1, f or 0));
    if f > 0.002 then
        local fw = max(2, floor(w * f));
        local a, b = U4(deep[1], deep[2], deep[3], 1), U4(lite[1], lite[2], lite[3], 1);
        DL.RFM(dl, x, y, x + fw, y + h, a, b, b, a);
        if r.job == 4 then DL.RF(dl, x + fw - 2, y, x + fw, y + h, U4(0.72, 0.72, 0.78, 1), 0); end   -- (Black Mage: where the black ends)
    end
    local t, z = U4(1, 1, 1, hov and 0.30 or 0.18), U4(1, 1, 1, hov and 0.10 or 0);
    DL.RFM(dl, x, y, x + w, y + h * 0.45, t, t, z, z);
    local s, s0 = U4(0, 0, 0, 0.30), U4(0, 0, 0, 0);
    DL.RFM(dl, x, y + h * 0.5, x + max(2, w * f), y + h, s0, s0, s, s);
    DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 0.75), 0, 0, 1);
    if r.target then DL.R(dl, x, y, x + w, y + h, U4(RED[1], RED[2], RED[3], 1), 0, 0, 2);
    elseif r.me then DL.RF(dl, x, y, x + 3, y + h, U4(1, 1, 1, 0.95), 0); end
    local ic = E.jobs[r.job or 0] and E.tex('jobs_64/' .. E.jobs[r.job]:lower() .. '.png') or nil;
    local ix = x + 6 * k;
    if ic then DL.I(dl, ic.ptr, ix, y + 1, ix + h - 2, y + h - 1, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
    local ty, rx = y + h / 2 - 9 * k, x + w - 7 * k;
    for i, c in ipairs(right) do O.words(dl, 'omni', (i == 1 and 14 or 12.5) * k, c[1], rx, ty + (i == 1 and 0 or 1) * k, c[2] or WH, 1, 1); rx = rx - c[3] * k; end
    O.words(dl, 'omni', 14 * k, n .. '  ' .. (r.name or '?'), ix + h + 4 * k, ty, WH, 1, 0, max(30, rx - ix - h - 8 * k));
end
-- what a player's damage is made of: { words, damage, share, notes, deeper }
function R.parts(a, cats)
    local out = {};
    for _, cat in ipairs(cats) do
        local c = a.cats[cat];
        if c and (c.dmg > 0 or c.miss > 0) then
            local sw = c.hits + c.miss;
            local note = (cat == 'Melee' or cat == 'Ranged') and ('hits %d%%   crits %d%%'):format(sw > 0 and floor(c.hits / sw * 100 + 0.5) or 0, c.hits > 0 and floor(c.crits / c.hits * 100 + 0.5) or 0)
                or ('%d times   best %s'):format(c.hits, R.short(c.max));
            out[#out + 1] = { cat, c.dmg, a.total > 0 and c.dmg / a.total or 0, note };
            local l = {};
            for n, b in pairs(a.abil) do if b.cat == cat and b.dmg > 0 then l[#l + 1] = { n, b }; end end
            table.sort(l, function(p, q) return p[2].dmg > q[2].dmg; end);
            for i = 1, min(#l, 6) do local b = l[i][2]; out[#out + 1] = { l[i][1], b.dmg, a.total > 0 and b.dmg / a.total or 0, ('%d times   best %s'):format(b.count, R.short(b.max)), true }; end
        end
    end
    return out;
end
-- shrunk: its name and the first three, floating; a click brings the whole meter back, a drag moves it
function R.mini(A, s, shown, hate, dur, seg, k, right)
    local cg = cfg();
    local W, rh = floor(200 * k), floor(27 * k);
    local n = min(3, #shown);
    for i = 4, #shown do if shown[i][1].me then shown[3] = shown[i]; end end   -- (you're one of the three)
    local H = floor(27 * k) + max(1, n) * rh;
    if (tonumber(cg.omm_x) or -1) < 0 then cg.omm_x, cg.omm_y = max(0, right - W), tonumber(cg.om_y) or 100; end
    if not E.plain('OmniUI Damage meter small##omni_meter_s', 'omm_x', 'omm_y') then imgui.End(); imgui.PopStyleVar(2); return; end
    local ok, err = pcall(function()
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        local lite = O.job();
        local tab = TABS[1];
        for _, t in ipairs(TABS) do if t[1] == s.mode then tab = t; end end
        local tw = O.words(dl, 'omnihead', 22 * k, tab[3], x, y, WH, 1, 0);
        tw = tw + O.words(dl, 'omnihead', 22 * k, tab[4], x + tw, y, lite, 1, 0);
        if not hate and seg then O.words(dl, 'omni', 12 * k, A.clock(dur), x + tw + 8 * k, y + 6 * k, SOFT, 1, 0); end
        local top = max(1, shown[1] and shown[1][1].total or 1);
        for i = 1, n do
            local r, yy = shown[i][1], y + floor(27 * k) + (i - 1) * rh;
            local c, deep = O.jobcol(r.job);
            local num = O.words(dl, 'omni', 13.5 * k, (hate and r.target) and 'HAS IT' or R.short(r.total), x + W, yy, (hate and r.target) and { 1, 0.6, 0.6 } or WH, 1, 1);
            O.words(dl, 'omni', 13.5 * k, shown[i][2] .. '  ' .. (r.name or '?'), x, yy, WH, 1, 0, W - num - 10 * k);
            local by, bh = yy + floor(19 * k), max(3, floor(5 * k));
            DL.RF(dl, x - 1, by - 1, x + W + 1, by + bh + 1, U4(0, 0, 0, 0.55), 0);
            local fw = max(2, W * max(0, min(1, r.total / top)));
            if r.total > 0 then
                local a, b = U4(deep[1], deep[2], deep[3], 1), U4(c[1], c[2], c[3], 1);
                DL.RFM(dl, x, by, x + fw, by + bh, a, b, b, a);
                if r.job == 4 then DL.RF(dl, x + fw - 2, by, x + fw, by + bh, U4(0.72, 0.72, 0.78, 1), 0); end
            end
        end
        if n == 0 then O.words(dl, 'omni', 13 * k, 'Waiting for a fight.', x, y + floor(27 * k), SOFT, 1, 0); end
        local mx, my = imgui.GetMousePos();
        local over = imgui.IsWindowHovered();
        if over and imgui.IsMouseClicked(0) then R.at = { mx, my }; end
        if R.at and not imgui.IsMouseDown(0) then
            if over and math.abs(mx - R.at[1]) + math.abs(my - R.at[2]) < 5 then s.minimized = false; A.save(); end
            R.at = nil;
        end
    end);
    if not ok then E.err('omnimeter', err); end
    imgui.Dummy({ W, H });
    E.done('omm_x', 'omm_y');
end
function R.draw(A)
    local cg = cfg();
    local s, ui, edit = A.s(), A.ui, E.editing();
    local k = (tonumber(cg.scale) or 1) * max(0.5, min(2.5, tonumber(cg.om_size) or 1));
    local W, rh, gap = floor(380 * k), floor(26 * k), floor(3 * k);
    local lite = O.job();
    local seg = A.segment();
    local hate = s.mode == 3;
    local mob = hate and A.hate.focus() or nil;
    local list = hate and A.hate.rows(mob) or A.rows(seg);
    local dur, sum = A.duration(seg), seg and seg.sum or 0;
    if edit and (hate or sum == 0) then                              -- (Edit Mode with nothing counted: a pretend fight, so you see its size)
        list, sum, dur, hate = {}, 0, 94, false;
        for i, v in ipairs(SAMPLE) do list[i] = { name = v[1], job = v[2], total = v[3], me = v[4], cats = {}, abil = {} }; sum = sum + v[3]; end
    end
    local most = max(1, min(18, tonumber(cg.om_rows) or 6));
    local shown, mine = {}, nil;
    for i, r in ipairs(list) do if i <= most then shown[i] = { r, i }; elseif r.me then mine = { r, i }; end end
    if mine then shown[most] = mine; end                             -- (you're always there, with your real place)
    if s.minimized and not edit then return R.mini(A, s, shown, hate, dur, seg, k, floor(cg.om_x or 100) + W); end
    local head, tabs, foot = floor(38 * k), floor(28 * k), floor(25 * k);
    local open, H = {}, head + tabs + foot + gap;
    for i, v in ipairs(shown) do
        open[i] = (not hate and not edit and ui.expanded[v[1].name]) and R.parts(v[1], A.cats) or nil;
        H = H + rh + gap + (open[i] and #open[i] * floor(19 * k) + gap or 0);
    end
    if #shown == 0 then H = H + rh + gap; end
    if (tonumber(cg.om_x) or -1) < 0 then local SW, SH = E.screen(); cg.om_x, cg.om_y = floor(SW - W - 40), floor(SH * 0.46); end
    if not E.plain('OmniUI Damage meter##omni_meter', 'om_x', 'om_y') then imgui.End(); imgui.PopStyleVar(2); return; end
    local ok, err = pcall(function()
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        local bg = max(0, min(1, tonumber(cg.om_dark) or 0.62));
        if bg > 0.01 then local a, b = U4(0.050, 0.165, 0.275, bg), U4(0.035, 0.082, 0.160, bg); DL.RFM(dl, x, y, x + W, y + H, a, a, b, b); end   -- (a little smoke, no box)
        local pad = floor(8 * k);
        local function press(id, bx, by, bw, bh)
            imgui.SetCursorScreenPos({ bx, by });
            local hit = imgui.InvisibleButton('##om_' .. id, { bw, bh });
            return hit and not edit, imgui.IsItemHovered() and not edit;
        end
        -- its name, the fight and its clock, the buttons
        local tab = TABS[1];
        for _, t in ipairs(TABS) do if t[1] == s.mode then tab = t; end end
        local tw = O.words(dl, 'omnihead', 25 * k, tab[3], x + pad, y + 6 * k, WH, 1, 0);
        tw = tw + O.words(dl, 'omnihead', 25 * k, tab[4], x + pad + tw, y + 6 * k, lite, 1, 0);
        local bx = x + W - pad;
        for _, b in ipairs({ { 'hide', 'x', 22 }, { 'mini', '-', 22 }, { 'reset', 'Reset', 50 }, { 'report', 'Report', 56 } }) do
            local bw, bh = floor(b[3] * k), floor(22 * k);
            bx = bx - bw;
            local hit, hov = press(b[1], bx, y + floor(8 * k), bw, bh);
            local c = hov and 1.6 or 1;
            DL.RF(dl, bx, y + floor(8 * k), bx + bw, y + floor(8 * k) + bh, U4(0.075 * c, 0.170 * c, 0.290 * c, 0.80), 0);
            DL.R(dl, bx, y + floor(8 * k), bx + bw, y + floor(8 * k) + bh, U4(0, 0, 0, 0.75), 0, 0, 1);
            O.words(dl, 'omni', 12 * k, b[2], bx + bw / 2, y + floor(8 * k) + 3 * k, WH, 1, 0.5);
            if hit then
                if b[1] == 'reset' then A.reset(); elseif b[1] == 'mini' then s.minimized = true; cg.omm_x = -1; A.save(); elseif b[1] == 'hide' then A.hide(); else imgui.OpenPopup('##om_report'); end
            end
            bx = bx - 4 * k;
        end
        local what = hate and (mob and tostring(mob.name) or '') or ((ui.view == 'all') and 'Since reset' or (seg and A.meter.label(seg) or ''));
        if edit then what = 'Forest Hare'; end
        local line = (hate or (not seg and not edit)) and what or (A.clock(dur) .. '   ' .. what);
        local cx, room = x + pad + tw + 10 * k, max(20, bx - (x + pad + tw + 10 * k) - 6 * k);
        if line ~= '' then O.words(dl, 'omni', 12.5 * k, line, cx, y + 12 * k, GREY, 1, 0, room); end
        if not hate and press('fight', cx, y + 6 * k, room, 24 * k) then imgui.OpenPopup('##om_fights'); end
        ui.fights_menu('##om_fights');
        if not edit and imgui.IsWindowHovered() and imgui.IsMouseClicked(1) then imgui.OpenPopup('##om_report'); end
        A.report_menu('##om_report');
        -- the four views
        local tx, tz = x + pad, (W - 2 * pad) / 4;
        for i, t in ipairs(TABS) do
            local ax = tx + (i - 1) * tz;
            local on = t[1] == s.mode;
            local hit, hov = press('tab' .. i, ax, y + head, tz, tabs - 4);
            O.words(dl, 'omni', 13 * k, t[2], ax + tz / 2, y + head + 2 * k, on and WH or hov and SOFT or GREY, 1, 0.5);
            DL.RF(dl, ax, y + head + tabs - 7 * k, ax + tz, y + head + tabs - 5 * k, on and U4(lite[1], lite[2], lite[3], 1) or U4(0.45, 0.45, 0.48, 0.55), 0);
            if hit then ui.set_tab(t[1]); end
        end
        -- everyone
        local yy = y + head + tabs;
        local top = max(1, list[1] and list[1].total or 1);
        if #shown == 0 then O.words(dl, 'omni', 13 * k, hate and 'Nobody has enmity yet.' or 'Waiting for a fight.', x + W / 2, yy + 5 * k, GREY, 1, 0.5); yy = yy + rh + gap; end
        for i, v in ipairs(shown) do
            local r = v[1];
            local hit, hov = press('row' .. i, x + pad, yy, W - 2 * pad, rh);
            local right;
            if hate then right = { { floor(r.total / top * 100 + 0.5) .. '%', WH, 46 }, { r.target and 'HAS IT' or R.short(r.total), r.target and { 1, 0.75, 0.75 } or SOFT, 60 } };
            else
                right = { { R.short(r.total), WH, 58 }, { sum > 0 and floor(r.total / sum * 100 + 0.5) .. '%' or '0%', SOFT, 40 } };
                if cg.om_dps ~= false then table.insert(right, 2, { R.short(r.total / dur), SOFT, 48 }); end
            end
            bar(dl, x + pad, yy, W - 2 * pad, rh, r, v[2], r.total / top, right, hov, k);
            if hit and not hate then ui.expanded[r.name] = not ui.expanded[r.name]; end
            yy = yy + rh + gap;
            for _, p in ipairs(open[i] or {}) do
                local lh, ind = floor(19 * k), p[5] and 26 * k or 12 * k;
                O.words(dl, 'omni', (p[5] and 11.5 or 12.5) * k, p[1], x + pad + ind, yy + 1 * k, p[5] and SOFT or WH, 1, 0, 130 * k);
                O.words(dl, 'omni', 11 * k, p[4], x + pad + 150 * k, yy + 2 * k, GREY, 1, 0, 128 * k);
                O.words(dl, 'omni', 12 * k, R.short(p[2]), x + W - pad - 44 * k, yy + 1 * k, WH, 1, 1);
                O.words(dl, 'omni', 12 * k, floor(p[3] * 100 + 0.5) .. '%', x + W - pad - 6 * k, yy + 1 * k, SOFT, 1, 1);
                yy = yy + lh;
            end
            if open[i] then yy = yy + gap; end
        end
        -- the whole party
        if not hate then                                             -- (the fight going on, or everything since Reset; neither lit: an older fight picked from the list)
            local fx = x + pad;
            for _, b in ipairs({ { 'cur', 'Current', nil, 62 }, { 'all', 'Overall', 'all', 58 } }) do
                local bw, bh = floor(b[4] * k), floor(20 * k);
                local hit, hov = press('seg_' .. b[1], fx, yy + 2 * k, bw, bh);
                local on, _, deep = ui.view == b[3], O.job();
                local u = hov and 1.5 or 1;
                DL.RF(dl, fx, yy + 2 * k, fx + bw, yy + 2 * k + bh, on and U4(deep[1], deep[2], deep[3], 0.95) or U4(0.075 * u, 0.170 * u, 0.290 * u, 0.80), 0);
                DL.R(dl, fx, yy + 2 * k, fx + bw, yy + 2 * k + bh, U4(0, 0, 0, 0.75), 0, 0, 1);
                O.words(dl, 'omni', 12 * k, b[2], fx + bw / 2, yy + 4 * k, on and WH or SOFT, 1, 0.5);
                if hit then ui.view = b[3]; ui.expanded = {}; end
                fx = fx + bw + 4 * k;
            end
        end
        if not hate and sum > 0 then
            O.words(dl, 'omni', 12.5 * k, R.short(sum) .. '     ' .. R.short(sum / dur) .. ' a second', x + W - pad - 6 * k, yy + 3 * k, SOFT, 1, 1);
        elseif hate and #shown > 0 then O.words(dl, 'omni', 11.5 * k, 'An estimate. HAS IT is who the monster is attacking.', x + pad + 2, yy + 3 * k, GREY, 1, 0, W - 2 * pad); end
        imgui.SetCursorScreenPos({ x, y });
    end);
    if not ok then E.err('omnimeter', err); end
    imgui.Dummy({ W, H });
    E.done('om_x', 'om_y');
end
function R.rows(switch, slider, pick, hint)
    switch('##yui_omon', 'OmniUI look', 'omni_meter', "On: solid bars in each job's color. Off: the old meter.");
    if not R.on() then return; end
    slider('##yui_oms', 'Size', 'om_size', 0.5, 2.5, 0.05, '%.2fx');
    slider('##yui_omr', 'Players shown', 'om_rows', 1, 18, 1, '%.0f');
    slider('##yui_omb', 'Background', 'om_dark', 0, 1, 0.05, '%.2f');
    switch('##yui_omd', 'Damage a second', 'om_dps', 'A second number on each bar.');
    hint('Move it in Edit mode. Click a player to see what their damage is made of. The - button shrinks it to the top three; click that to bring it back.');
end
function R.init(env, bars)
    E, O, cfg, imgui, DL, U4 = env, bars, env.cfg, env.imgui, env.DL, env.U4;
    env.EDIT.NAMES.om_x, env.EDIT.SIZE.om_x = 'Damage meter', { 'om_size', 0.5, 2.5 };
    YUI_OMETER = R;
end
return R;
