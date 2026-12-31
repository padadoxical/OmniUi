-- omniparty.lua : the party and alliance: what the cards are filled from
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, cfg, WATCH, EDIT, save, C, u32, U4, DL, fonts, push_font, sized,
    unsized, tex, image, accent_button, text, glow_bar, JOBS, lagged, member, member_buffs, BUFFS, party_cursor = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)

----------------------------------------------------------------------------------------------------
-- Party / alliance: a row per member: job icon, name, level, HP and MP bars with their numbers
----------------------------------------------------------------------------------------------------
-- The hats' animation (a setting, "Hat animation"): none, float, sway, pulse, glint, halo
local function hat_anim(dl, jt, job, x, y, icon, sc, ia, i)
    local mode = 'none';                                             -- (the other animations are kept, not offered)
    local t = os.clock() + i * 1.1;
    if job == nil or jt == nil then return; end                      -- job not known yet (just joined, a trust...)
    local hl = (mode ~= 'none') and tex('jobs_halo/' .. job:lower() .. '.png') or nil;
    local g = icon * 0.10;
    if mode == 'float' then                                          -- bobs gently, a soft shadow under it
        local fy = math.sin(t * 1.3) * 1.6 * sc;
        local up = 0.5 - 0.5 * math.sin(t * 1.3);
        local sw = icon * (0.34 - 0.05 * up);
        for k = 1, 3 do DL.CF(dl, x + icon / 2, y + icon * 0.96, sw * (1 - k * 0.2), U4(0, 0, 0, (0.10 - 0.03 * up) * ia), 20); end
        image(dl, jt, x, y + fy, x + icon, y + icon + fy, { 1, 1, 1, ia });
    elseif mode == 'sway' then                                       -- tilts a little side to side, from its base
        local ang = math.rad(math.sin(t * 1.1) * 5);
        local cx, cy = x + icon / 2, y + icon * 0.85;
        local function rot(px, py)
            local dx, dy = px - cx, py - cy;
            return { cx + dx * math.cos(ang) - dy * math.sin(ang), cy + dx * math.sin(ang) + dy * math.cos(ang) };
        end
        local ok = jt and pcall(function()
            dl:AddImageQuad(jt.ptr, rot(x, y), rot(x + icon, y), rot(x + icon, y + icon), rot(x, y + icon),
                { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, U4(1, 1, 1, ia));
        end);
        if not ok then image(dl, jt, x, y, x + icon, y + icon, { 1, 1, 1, ia }); end
    elseif mode == 'pulse' then                                      -- swells a touch and back, like breathing
        local k = icon * 0.035 * (0.5 + 0.5 * math.sin(t * 1.8));
        image(dl, jt, x - k, y - k, x + icon + k, y + icon + k, { 1, 1, 1, ia });
    elseif mode == 'glint' then                                      -- every few seconds a quick soft flash of light
        local ph = (t / 5) % 1;
        local f = (ph < 0.12) and math.sin(ph / 0.12 * math.pi) or 0;
        if f > 0.01 then image(dl, hl, x - g, y - g, x + icon + g, y + icon + g, { 1, 0.95, 0.85, 0.45 * f * ia }); end
        image(dl, jt, x, y, x + icon, y + icon, { 1, 1, 1, ia });
    elseif mode == 'halo' then                                       -- still, a faint light breathing behind it
        local br = 0.5 + 0.5 * math.sin(t * 1.2);
        image(dl, hl, x - g, y - g, x + icon + g, y + icon + g, { 1, 0.95, 0.85, (0.06 + 0.14 * br) * ia });
        image(dl, jt, x, y, x + icon, y + icon, { 1, 1, 1, ia });
    else                                                             -- none
        image(dl, jt, x, y, x + icon, y + icon, { 1, 1, 1, ia });
    end
end
-- The member you're targeting: your triangle (images/arrow.png) over their job icon, pointing down, still, in the
-- target bar's look, all inside the shape: its two colours flowing down through it and a sheen sliding down.
-- The colours are settings (PARTY tab > TARGET ARROW).
local ARROW_V0, ARROW_V1 = 0.289, 0.711;                            -- where the shape sits, top to bottom, in arrow.png
-- The glow line under your target's MP bar: which streak (glow0 = the golden flare, glow1-3 = the user's blue
-- streaks, all white so they take any colour), its colour, brightness and animation are settings (PARTY tab)
local GLOW_FX = {
    [4] = { dir = 'inferno', fmt = '%s/%02d.png', n = 41, fps = 24, aspect = 56 / 512 },                 -- Blue Inferno (loops)
    [5] = { dir = 'paint',   fmt = '%s/%03d.png', n = 60, fps = 30, aspect = 41 / 512, tint = true, once = true },   -- Paint Stroke
    [6] = { dir = 'spell',   fmt = '%s/%03d.png', n = 75, fps = 15, aspect = 79 / 384 },                 -- Magic Spell (loops)
    [7] = { dir = 'bolt',    fmt = '%s/%02d.png', n = 24, fps = 30, aspect = 158 / 512 },                -- Looping Blaster Bolt
};
-- Edit Mode: where a piece of size w x h at (x, y) should snap. Lines up its left / middle / right (and top / middle /
-- bottom) with the other pieces' and with the screen's middle when within 10 px; otherwise the 8 px grid.
EDIT.NAMES = { target_x = 'Target', sub_x = 'Sub-target', enemy_x = 'Enemies', party_x = 'Party', alliance_x = 'Alliance 1',
               ally2_x = 'Alliance 2', exp_x = 'Exp', gil_x = 'Gil', bag_x = 'Bag', cast_x = 'Cast bar', timer_x = 'Timers', mobt_x = 'Debuff timers',
               pet_x = 'Pet', doll_x = 'Equipment', strip_x = 'Gear strip', logo_x = 'Logo', mini_x = 'Logo',
               fan_x = 'Skillchain fan', ecast_x = 'Enemy cast', tn_x = 'Target name', mb_x = 'Magic Burst', fo_x = 'Skillchain', co_x = 'Enemy cast',
               loot_x = 'Treasure pool', mi_x = 'Monster info', gmq_x = 'NPC choices / teleports', gma_x = 'Action menu', gmm_x = 'Main menu' };
EDIT.PLATEOFF = { mi_x = true, mb_x = true, fo_x = true, co_x = true, fan_x = true, ecast_x = true };
function EDIT.listed(k)
    if (k == 'gmq_x' or k == 'gma_x' or k == 'gmm_x') and not (C.GM and C.GM.on()) then return false; end   -- (GENERAL > GAME MENUS off: the game's own)
    if k == 'mobt_x' and not (cfg.timers_mob == true and cfg.timers_mob_sep == true) then return false; end   -- (the Debuff timers window: only while it's on)
    if C.mob_plates_on and C.mob_plates_on() and EDIT.PLATEOFF[k] then return false; end   -- (BARS > Enemy plates on: a monster's cast, info and debuffs are on its plate, the
    return EDIT.NAMES[k] and true;                --  skillchain the Banner at the top - nothing to place)
end       --  target bar or the top - not placed)
EDIT.SIZE = { target_x = { 'target_scale', 0.6, 2.0 }, sub_x = { 'sub_scale', 0.6, 2.0 }, enemy_x = { 'enemy_scale', 0.6, 2.0 },
              party_x = { 'party_scale', 0.6, 2.0 }, alliance_x = { 'ally1_scale', 0.6, 2.0 }, ally2_x = { 'ally2_scale', 0.6, 2.0 },
              exp_x = { 'exp_scale', 0.5, 2.5 }, gil_x = { 'gb_scale', 0.5, 2.5 }, bag_x = { 'gb_scale', 0.5, 2.5 },
              cast_x = { 'cast_scale', 0.6, 2.0 }, timer_x = { 'timers_scale', 0.6, 2.0 }, mobt_x = { 'timers_scale', 0.6, 2.0 }, pet_x = { 'pet_scale', 0.6, 2.0 },
              loot_x = { 'loot_scale', 0.6, 2.0 }, fan_x = { 'fan_scale', 0.4, 2.0 }, fo_x = { 'fan_scale', 0.4, 2.0 },
              ecast_x = { 'ecast_scale', 0.4, 2.0 }, co_x = { 'ecast_scale', 0.4, 2.0 }, mb_x = { 'mb_scale', 0.5, 2.5 },
              gmq_x = { 'gm_scale', 0.6, 2.0 }, gma_x = { 'gm_scale', 0.6, 2.0 }, gmm_x = { 'gm_scale', 0.6, 2.0 },
              tn_x = { 'target_name_scale', 0.5, 2.5 }, mi_x = { 'mob_icon_scale', 0.5, 3.0 } };
-- Edit Mode's resize grips: one at each piece's bottom-right corner; dragging it changes that piece's Size (grows to the
-- right and down, its top-left corner stays). EDIT.rs = the one being dragged; EDIT.rs_hot = the mouse is on a grip
-- (the pieces don't move then, so the drag is a resize)
function EDIT.grips(fg, boxes)
    local mx, my = imgui.GetMousePos();
    local down, R = imgui.IsMouseDown(0), EDIT.rs;
    if R and not down then save(); EDIT.rs, R = nil, nil; end           -- let go: kept
    if R and boxes[R.k] == nil then EDIT.rs, R = nil, nil; end
    local hot = nil;
    for k, b in pairs(boxes) do
        local sz = EDIT.SIZE[k];
        if sz then
            local g = 16;
            local x1, y1 = b[1] + b[3], b[2] + b[4];
            local over = mx >= x1 - g - 2 and mx <= x1 + 4 and my >= y1 - g - 2 and my <= y1 + 4;
            if over and not R then hot = k; end
            local on = (R and R.k == k) or (not R and over);
            local a = on and 1 or 0.6;
            for i = 1, 3 do                                          -- (three short diagonal lines, pink to violet)
                local d = i * 4.5;
                DL.L(fg, x1 - d - 1, y1 - 3, x1 - 3, y1 - d - 1, U4(0, 0, 0, 0.7 * a), 3.5);
                DL.L(fg, x1 - d - 1, y1 - 3, x1 - 3, y1 - d - 1, U4(1.0, 0.62, 0.18, a), 1.6);
            end
        end
    end
    if hot and imgui.IsMouseClicked(0) then                          -- a grip taken: from this size, at this mouse
        local b, sz = boxes[hot], EDIT.SIZE[hot];
        EDIT.rs = { k = hot, mx = mx, my = my, w = math.max(20, b[3]), h = math.max(20, b[4]), s = tonumber(cfg[sz[1]]) or 1 };
        R = EDIT.rs;
    end
    if R then
        local sz = EDIT.SIZE[R.k];
        local r = ((R.w + (mx - R.mx)) / R.w + (R.h + (my - R.my)) / R.h) / 2;
        local v = math.max(sz[2], math.min(sz[3], math.floor(R.s * r * 20 + 0.5) / 20));
        if v ~= tonumber(cfg[sz[1]]) then cfg[sz[1]] = v; end
        local b = boxes[R.k];                                        -- (its size beside the grip)
        local str = string.format('%.2fx', v);
        local tw = imgui.CalcTextSize(str);
        local tx, ty = b[1] + b[3] - tw - 26, b[2] + b[4] - 20;
        DL.RF(fg, tx - 6, ty - 1, tx + tw + 6, ty + 17, U4(0.032, 0.074, 0.140, 0.92), 5);
        DL.T(fg, tx, ty, U4(1.0, 0.70, 0.88, 1), str);
    end
    EDIT.rs_hot = (hot ~= nil) or (R ~= nil);
    return R and R.k or hot;
end
function EDIT.snap(kx, x, y, w, h)
    local W, H = C.screen();                                         -- (the full screen: ImGui's own size could be too small)
    local xs, ys = { W / 2 }, { H / 2 };                             -- the lines to line up with
    for k, sz in pairs(WATCH.size or {}) do
        local ky = k:gsub('_x$', '_y');
        local ox, oy = tonumber(cfg[k]), tonumber(cfg[ky]);
        if k ~= kx and ox and oy and EDIT.listed(k) then
            xs[#xs + 1] = ox; xs[#xs + 1] = ox + sz[1] / 2; xs[#xs + 1] = ox + sz[1];
            ys[#ys + 1] = oy; ys[#ys + 1] = oy + sz[2] / 2; ys[#ys + 1] = oy + sz[2];
        end
    end
    local guides = {};
    local function best(v, size, lines)                              -- v: its start; tries its start, middle and end
        local bd, bv, bl = 11, nil, nil;
        for _, l in ipairs(lines) do
            for _, o in ipairs({ 0, size / 2, size }) do
                local d = math.abs(v + o - l);
                if d < bd then bd, bv, bl = d, l - o, l; end
            end
        end
        return bv, bl;
    end
    local sx, lx = best(x, w, xs);
    local sy, ly = best(y, h, ys);
    if lx then guides[#guides + 1] = { 'v', lx }; end
    if ly then guides[#guides + 1] = { 'h', ly }; end
    return math.floor((sx or (math.floor(x / 8 + 0.5) * 8)) + 0.5), math.floor((sy or (math.floor(y / 8 + 0.5) * 8)) + 0.5), guides;
end
-- Edit Mode's screen: a soft dark veil, the grid, the middle lines, every piece outlined with its name, the guides while
-- dragging, and a bar at the top with DONE
function EDIT.draw()
    if not EDIT.on then return; end
    if C.OB.hud.walking() then                 -- (omnihud.lua: the guided setup, in place of the grid and the panel)
        local ok_, er_ = pcall(C.OB.hud.walk);
        if not ok_ then YUI_ERRLOG('hud walk', er_); pcall(C.OB.hud.finish); end
        return;
    end
    if not EDIT.old then                       -- (its own layout editor; the old one if that ever fails)
        local ok_, er_ = pcall(C.OB.hud.edit);
        C.OB.hud.incard = false;
        if ok_ then return; end
        YUI_ERRLOG('hud edit', er_); EDIT.old = true;
    end
    local W, H = C.screen();                                         -- (the full screen: ImGui's own size could be too small)
    local dl = nil;
    pcall(function() dl = imgui.GetBackgroundDrawList(); end);
    local fg = nil;
    pcall(function() fg = imgui.GetForegroundDrawList(); end);
    if dl then
        DL.RF(dl, 0, 0, W, H, U4(0.022, 0.051, 0.098, 0.35));
        for gx = 0, W, 40 do DL.L(dl, gx, 0, gx, H, U4(1, 1, 1, 0.045), 1); end
        for gy = 0, H, 40 do DL.L(dl, 0, gy, W, gy, U4(1, 1, 1, 0.045), 1); end
        DL.L(dl, W / 2, 0, W / 2, H, U4(0.95, 0.45, 0.06, 0.30), 1);
        DL.L(dl, 0, H / 2, W, H / 2, U4(1.0, 0.62, 0.18, 0.30), 1);
    end
    if fg then
        local all = ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15;
        local lf = push_font(fonts.chat, 15);                        -- (the labels in the UI's font)
        local boxes, order = {}, {};
        local mx, my = imgui.GetMousePos();
        for k, sz in pairs(WATCH.size or {}) do
            local ky = k:gsub('_x$', '_y');
            local ox, oy = tonumber(cfg[k]), tonumber(cfg[ky]);
            if ox and oy and EDIT.listed(k) and sz[1] > 4 then
                boxes[k] = { ox, oy, sz[1], sz[2] };
                order[#order + 1] = k;
            end
        end
        local mb_ = C.MIBOX;                                         -- (Vex: the monster info - not moved, sized by its grip)
        if mb_ and EDIT.listed('mi_x') and os.clock() - mb_[5] < 0.3 then   -- (Enemy plates: it's on the plate - no box)
            boxes.mi_x = { mb_[1] - 2, mb_[2] - 2, mb_[3] + 4, mb_[4] + 4 };
            order[#order + 1] = 'mi_x';
        end
        local focus = EDIT.drag or (EDIT.rs and EDIT.rs.k) or EDIT.last_hot;
        if not focus then                                            -- (the smallest piece under the mouse)
            local best = nil;
            for k, b in pairs(boxes) do
                if mx >= b[1] and mx <= b[1] + b[3] and my >= b[2] and my <= b[2] + b[4] and (best == nil or b[3] * b[4] < best[2]) then best = { k, b[3] * b[4] }; end
            end
            focus = best and best[1];
        end
        table.sort(order, function(a, b) return (boxes[a][2] < boxes[b][2]) or (boxes[a][2] == boxes[b][2] and a < b); end)
        for _, k in ipairs(order) do
            local b = boxes[k];
            local on = (k == focus);
            DL.R(fg, b[1], b[2], b[1] + b[3], b[2] + b[4], U4(1.0, 0.62, 0.18, on and 0.95 or 0.45), 6, all, on and 2 or 1);
        end
        local placed = {};
        local function label(k)
            local b, nm = boxes[k], EDIT.NAMES[k];
            local tw = imgui.CalcTextSize(nm);
            local r = { b[1], b[2] - 18, b[1] + tw + 12, b[2] - 2 };
            if k ~= focus then
                for _, q in ipairs(placed) do
                    if r[1] < q[3] and r[3] > q[1] and r[2] < q[4] and r[4] > q[2] then return; end   -- (on top of another: left out)
                end
            end
            placed[#placed + 1] = r;
            local on = (k == focus);
            DL.RF(fg, r[1], r[2], r[3], r[4], u32(on and { 0.20, 0.10, 0.26, 0.96 } or { 0.032, 0.074, 0.140, 0.9 }), 5);
            DL.T(fg, b[1] + 6, b[2] - 18, u32(on and { 1.0, 0.80, 0.93, 1 } or { 0.93, 0.92, 0.98, 1 }), nm);
        end
        if focus and boxes[focus] then label(focus); end
        for _, k in ipairs(order) do if k ~= focus then label(k); end end
        EDIT.last_hot = EDIT.grips(fg, boxes);
        if lf then imgui.PopFont(); end
        for _, g in ipairs(EDIT.guides or {}) do                     -- the guides: pink-to-violet lines across the screen
            if g[1] == 'v' then
                DL.L(fg, g[2], 0, g[2], H, U4(0.95, 0.45, 0.06, 0.25), 5);
                DL.L(fg, g[2], 0, g[2], H, U4(1.0, 0.70, 0.88, 0.95), 1.2);
            else
                DL.L(fg, 0, g[2], W, g[2], U4(1.0, 0.62, 0.18, 0.25), 5);
                DL.L(fg, 0, g[2], W, g[2], U4(0.85, 0.75, 1.0, 0.95), 1.2);
            end
        end
    end
    -- the panel on the left, half way down (the top of the screen stays free for the pieces placed there)
    if not pcall(imgui.SetNextWindowPos, { 14, H / 2 }, ImGuiCond_Always, { 0, 0.5 }) then imgui.SetNextWindowPos({ 14, H / 2 - 60 }, ImGuiCond_Always); end
    ;                                             -- (Hex link mode: square, a gold edge, gold heading)
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 16, 8 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 14);
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0.032, 0.074, 0.140, 0.95 });
    imgui.PushStyleColor(ImGuiCol_Border, { 1.0, 0.62, 0.18, 0.7 });
    if imgui.Begin('OmniUI Edit##yui_edit', { true }, bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize,
            ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings)) then
        local ef = sized('chat', 16);                                -- (the UI's font)
        imgui.TextColored({ 1.0, 0.70, 0.88, 1 }, 'EDIT MODE');
        imgui.Spacing();
        imgui.TextColored({ 0.80, 0.78, 0.88, 1 }, 'Drag anything.');
        imgui.TextColored({ 0.80, 0.78, 0.88, 1 }, 'It snaps to the grid and');
        imgui.TextColored({ 0.80, 0.78, 0.88, 1 }, 'lines up with the others.');
        imgui.Spacing();
        imgui.TextColored({ 0.80, 0.78, 0.88, 1 }, 'Drag a corner grip to resize.');
        imgui.Spacing();
        if accent_button('DONE##yui_edit_done', { 190, 0 }) then
            EDIT.on, EDIT.drag, EDIT.guides, EDIT.welcome = false, nil, {}, nil; save();
        end
        unsized(ef);
    end
    imgui.End();
    imgui.PopStyleColor(2);
    imgui.PopStyleVar(2);
end
-- The alliance's look (PARTY > Alliance look), so a full alliance doesn't fill the screen:
--   full:    like the party list
--   compact: thin rows - job icon, name, HP % and one thin HP bar (no MP / TP)
--   tiles:   raid-frame tiles, 3 to a row: the HP fills each tile softly, a bright line at its foot; a low one's edge glows red
--   smart:   one line of six dots coloured by HP; a member opens into a compact row only when it matters - low HP, your
--            target, or the mouse over that alliance - and closes again (smoothly) when it doesn't
local ALLY = { v = {}, hov = {} };
C.ALLY = ALLY;                                                       -- (for the target bar, drawn earlier in the file: a member's job tag)
function ALLY.fit(str, room)                                        -- a name cut short (with a dot) to fit room
    if imgui.CalcTextSize(str) <= room then return str; end
    while #str > 2 and imgui.CalcTextSize(str .. '.') > room do str = str:sub(1, -2); end
    return str .. '.';
end
function ALLY.isc()                                                 -- (PARTY > Job icons, ALLIANCE 1 / 2 > Job icons)
    local key = (ALLY.cur == 0 and 'icon_scale') or (ALLY.cur == 2 and 'ally2_icon') or 'ally1_icon';
    return math.max(0.4, math.min(2.5, tonumber(cfg[key]) or 1));
end
function ALLY.icon(dl, m, x, y, size, a)
    local k = ALLY.isc();
    if k ~= 1 then local d = size * (k - 1) / 2; x, y, size = x - d, y - d, size * k; end   -- (grows / shrinks round its middle)
    local jt = JOBS[m.job or 0] and tex('jobs_32/' .. JOBS[m.job]:lower() .. '.png') or nil;
    image(dl, jt, x, y, x + size, y + size, { 1, 1, 1, a * (m.inzone and 1 or 0.4) });
end
-- The three "showcase" alliance looks (PARTY > Alliance look), each with its own life:
--   orbs:  a round badge per member, the job's hat inside, an HP ring round it (pink to violet) with a glowing head; a
--          glint runs round each bezel now and then; low HP turns the ring red and it beats; your target gets a violet halo
--   spine: a YunaUI line with a node per member; a light runs down it every few seconds; a member who needs you (low HP,
--          your target, or the mouse over it) slides out as a card with name, HP % and a thin bar
--   hex:   honeycomb cells with a glowing contour (YunaUI's), the HP as the living bar inside each cell; red when low;
--          the mouse over a cell shows the name
-- Selecting: a click on an alliance member targets them (/ta); on a pretend one (Pretend members on) it just marks them,
-- so the selection can be seen without a real alliance. PARTY > Selected look: glow (violet) or chromatic (a rainbow
-- light running round the bezel).
ALLY.pick = nil;
function ALLY.is_tgt(m, i, tidx)
    if tidx and tidx < 0 then return not m.fake and i == -tidx - 1; end   -- (the game's party cursor on someone not in your zone)
    return (m.idx ~= 0 and m.idx == tidx) or (m.fake and ALLY.pick == i);   -- (a pick marks only pretend members)
end   -- (a pick marks only pretend members)
function ALLY.click(m, i, over)
    if not over then return; end
    local r = ALLY.irect[i];                                         -- (a click on its hat folds the buffs instead)
    if r then local mx, my = imgui.GetMousePos(); if mx >= r[1] and mx <= r[3] and my >= r[2] and my <= r[4] then return; end end
    if imgui.IsMouseDoubleClicked(0) then ALLY.turn(m, i); return; end   -- (a double click turns the card over: HP and MP in numbers)
    if not imgui.IsMouseClicked(0) then return; end
    if m.fake then ALLY.pick = i; return; end
    pcall(function() AshitaCore:GetChatManager():QueueCommand(1, '/ta ' .. (m.name or '')); end);
end
ALLY.FL = {};                                                        -- (each plate's side: back = the numbers; t = when it turned)
function ALLY.turn(m, i)
    local k = m.name or ('m' .. i);
    local f = ALLY.fl(k) or { back = false, t = -9 };
    f.back, f.t, f.was = not f.back, os.clock(), false;
    ALLY.FL[k] = f;
    if m.name and not m.fake then                                    -- (kept by name: the next login starts with that card as you left it)
        local t = {};
        if type(cfg.cards_turned) == 'table' then for n, v in pairs(cfg.cards_turned) do if type(n) == 'string' and v == true then t[n] = true; end end end
        t[k] = (f.back ~= (ALLY.ALLB or false)) or nil;              -- (only the ones turned the other way from the card icon's choice)
        cfg.cards_turned = t;
        save();
    end
end
function ALLY.fl(key)                                                -- (a card's side - the card icon's last click taken in once, as it's drawn)
    if ALLY.AV == nil and cfg.cards_back then ALLY.ALLB, ALLY.ALLT, ALLY.AV = true, -9, 1; end   -- (logged in: turned already, no turning)
    local f = ALLY.FL[key];
    if f == nil and type(cfg.cards_turned) == 'table' and cfg.cards_turned[key] == true then   -- (a card you turned with a double click, last time)
        f = { back = not (ALLY.ALLB or false), t = -9, av = ALLY.AV };
        ALLY.FL[key] = f;
    end
    if ALLY.AV and (f == nil or f.av ~= ALLY.AV) then
        f = f or { back = false, t = -9 };
        if (f.back or false) ~= (ALLY.ALLB or false) then f.back, f.t, f.was = ALLY.ALLB or false, ALLY.ALLT, false; end
        f.av = ALLY.AV;
        ALLY.FL[key] = f;
    end
    return f;
end
function ALLY.hue(h, a)                                              -- a colour round the wheel (h 0..1)
    h = h % 1;
    local k = h * 6;
    local f = k - math.floor(k);
    local q = 1 - f;
    local r, g, b;
    local seg = math.floor(k);
    if seg == 0 then r, g, b = 1, f, 0; elseif seg == 1 then r, g, b = q, 1, 0; elseif seg == 2 then r, g, b = 0, 1, f;
    elseif seg == 3 then r, g, b = 0, q, 1; elseif seg == 4 then r, g, b = f, 0, 1; else r, g, b = 1, 0, q; end
    return U4(0.35 + 0.65 * r, 0.35 + 0.65 * g, 0.35 + 0.65 * b, a);   -- (a little soft, not neon)
end
function ALLY.chroma() return (cfg.ally_select_fx or 'chroma') == 'chroma'; end
-- a chromatic outline along the points (closed), its colours running round over time
function ALLY.chroma_path(dl, pts, th, a)
    local now = os.clock();
    local n = #pts;
    for k = 1, n do
        local h = (k - 1) / n + now * 0.35;
        dl:AddLine(pts[k], pts[k % n + 1], ALLY.hue(h, 0.22 * a), th + 5);
        dl:AddLine(pts[k], pts[k % n + 1], ALLY.hue(h, 0.95 * a), th);
    end
end
-- A convex shape filled in one go (no seams between triangles), or as triangles if this ImGui can't
function ALLY.poly(dl, pts, col)
    if not pcall(function() dl:AddConvexPolyFilled(pts, col); end) then
        for t_ = 2, #pts - 1 do dl:AddTriangleFilled(pts[1], pts[t_], pts[t_ + 1], col); end
    end
end
-- A convex shape cut to the x range [xa, xb] (for filling part of a card)
function ALLY.clip_x(pts, xa, xb)
    local function clip(poly, keep, edge)
        local out = {};
        for k = 1, #poly do
            local a, b = poly[k], poly[k % #poly + 1];
            local ia, ib = keep(a), keep(b);
            if ia then out[#out + 1] = a; end
            if ia ~= ib then
                local t = (edge - a[1]) / (b[1] - a[1]);
                out[#out + 1] = { edge, a[2] + (b[2] - a[2]) * t };
            end
        end
        return out;
    end
    local p1 = clip(pts, function(q) return q[1] >= xa; end, xa);
    if #p1 < 3 then return {}; end
    return clip(p1, function(q) return q[1] <= xb; end, xb);
end
-- A card's hat, alive (as the party list's): the mouse over it lifts and grows it; a click folds that member's buffs into it
-- (or brings them back) with a little bounce. Its place is kept so a click there doesn't also target the member.
ALLY.irect = {};
-- When a party or an alliance forms (you're invited, or Pretend members goes on), it comes in from the right: the whole
-- list slides in and fades in (~0.7 s) and its cards open one after another
ALLY.was, ALLY.t0 = {}, {};
function ALLY.entry(key, active, list)
    local now = os.clock();
    if active and not ALLY.was[key] then
        local fake = false;                                          -- (pretend members, shown while placing things: no entrance, they just appear)
        for _, e in ipairs(list) do if e[1] and e[1].fake then fake = true; end end
        if fake then
            ALLY.t0[key] = now - 60;
            for _, e in ipairs(list) do ALLY.v[ALLY.vkey(key, e)] = 1; end
        else
            ALLY.t0[key] = now;
            for k, e in ipairs(list) do ALLY.v[ALLY.vkey(key, e)] = -(k - 1) * 0.22; end   -- (each card waits a little more)
        end
    end
    ALLY.was[key] = active;
    local t0 = ALLY.t0[key];
    if t0 == nil then return 1; end
    return math.min(1, (now - t0) / 0.7);
end
-- The party / alliance windows always stay on the screen: placed by their real size (not a guess), and pushed back
-- inside if they ever stick out (a let-go drag, a member joining, a smaller screen)
function ALLY.screen()
    local w, h = C.screen();
    local lw, lh = C.res_now();                                      -- (the game's own size now, when it's smaller: a resolution switch is taken after 3 s -
    if lw >= 320 and lh >= 240 and C.scr_auto() then w, h = math.min(w, lw), math.min(h, lh); end   --  till then the lists were kept on the old, bigger screen, Whitewing)                                         -- (the full screen: ImGui's own size could be too small - the party kept off the right edge)
    if not w or w < 100 or not h or h < 100 then return nil; end
    return w, h;
end
function ALLY.inside(x, y, sw, sh)
    local W, H = ALLY.screen();
    if not W then return x, y; end
    x = math.max(0, math.min(W - sw, x));
    y = math.max(0, math.min(H - sh, y));
    return math.floor(x), math.floor(y);
end
function ALLY.keep(kx, ky)                                          -- (after end_plain, which measured the window)
    local sz = WATCH.size and WATCH.size[kx];
    local sw, sh = sz and sz[1], sz and sz[2];
    local W, H = ALLY.screen();
    if type(sw) ~= 'number' or type(sh) ~= 'number' or not W or sw < 20 then return; end
    if type(cfg.keep_want) ~= 'table' then cfg.keep_want = {}; end   -- (where you had each list, while it's pushed: in the settings, so a reload or
    ALLY.want = cfg.keep_want;                                       --  a login no longer keeps the pushed place for good - the party crept up, Grandtrance)
    if ALLY.home and kx == 'party_x' then                            -- (the default place: bottom right, by its real size)
        ALLY.home = nil;
        cfg.party_x, cfg.party_y = math.floor(W - sw - 16), math.floor(H - sh - 110);
        WATCH.move = 2;
        save();
        return;
    end
    if imgui.IsMouseDown(0) then ALLY.lastw = ALLY.lastw or {}; ALLY.lastw[kx] = sw; return; end   -- (not while it's being dragged)
    ALLY.lastw = ALLY.lastw or {};
    local ek = ({ party_x = 'PARTY', alliance_x = '1', ally2_x = '2' })[kx];   -- (while it slides in - the party forming, a trust's first
    local t0 = ek and ALLY.t0 and ALLY.t0[ek];                       --  card: it reaches past its place for a moment - leave it be,
    if t0 and os.clock() - t0 < 2.0 then ALLY.lastw[kx] = nil; return; end   --  or it'd be pushed left and stay there)
    local pw = ALLY.lastw[kx];
    ALLY.lastw[kx] = sw;
    if C.RES.relay and os.clock() - C.RES.relay < 2 then pw = nil; end   -- (the resolution just changed: its new width isn't a member joining - it stays where the layout put it)
    if pw and math.abs(pw - sw) > 1 then                             -- it got wider / narrower (a trust joined...): on the right half of the
        local x0 = tonumber(cfg[kx]) or 0;                           -- screen its RIGHT edge stays put, so a list by the screen's right edge
        if x0 + pw / 2 > W / 2 then                                  -- doesn't creep left
            cfg[kx] = math.floor(x0 + pw - sw);
            do local wt_ = ALLY.want and ALLY.want[kx]; if wt_ then local d_ = cfg[kx] - x0; wt_.x, wt_.sx = wt_.x + d_, wt_.sx + d_; end end   -- (its place to go back to moves with it)
            WATCH.one = WATCH.one or {}; WATCH.one[kx] = 2;           -- (only this list goes to its place - asking every window, each time its width changed,
            if os.clock() - (WATCH.saved or 0) > 1 then WATCH.saved = os.clock(); save(); else WATCH.later = true; end   --  put back whatever was being dragged; and the
        end                                                          --  settings written to disk every time cost frames: at most once a second now)
    end
    local x, y = tonumber(cfg[kx]) or 0, tonumber(cfg[ky]) or 0;
    ALLY.want = cfg.keep_want;                                       -- (pushed back on the screen - a zone, members joining made it taller for a
    local wt = ALLY.want[kx];                                        --  moment: where you had it is kept, and it goes back there once it fits
    if wt and (math.abs(x - wt.sx) > 1 or math.abs(y - wt.sy) > 1) then ALLY.want[kx], wt = nil, nil; end   --  again - it crept up and stayed, Totsuki; moved by you: your new place)
    local tx, ty = x, y;
    if wt then tx, ty = wt.x, wt.y; end
    local nx, ny = ALLY.inside(tx, ty, sw, sh);
    if math.abs(nx - x) > 1 or math.abs(ny - y) > 1 then
        if not wt then wt = { x = x, y = y }; ALLY.want[kx] = wt; end
        cfg[kx], cfg[ky] = nx, ny;
        WATCH.one = WATCH.one or {}; WATCH.one[kx] = 2;
        if os.clock() - (WATCH.saved or 0) > 1 then WATCH.saved = os.clock(); save(); else WATCH.later = true; end
    end
    if wt then
        if math.abs(nx - wt.x) <= 1 and math.abs(ny - wt.y) <= 1 then ALLY.want[kx] = nil; else wt.sx, wt.sy = nx, ny; end
    end
end
function ALLY.grad(dl, a, b, c1, c2, c3, c4)                         -- a rectangle, its four corners' colours (top left first)
    pcall(function() dl:AddRectFilledMultiColor(a, b, u32(c1), u32(c2), u32(c3), u32(c4)); end);
end
-- A soft vertical band of light (centre cx, half-width bw) inside x0..x1
function ALLY.band(dl, cx, bw, x0, x1, y1, y2, col, a)
    if cx + bw < x0 or cx - bw > x1 or x1 <= x0 then return; end
    if not pcall(function() C.clip(dl, { x0, y1 }, { x1, y2 }, true); end) then return; end
    local c0, cA = { col[1], col[2], col[3], 0 }, { col[1], col[2], col[3], a };
    ALLY.grad(dl, { cx - bw, y1 }, { cx, y2 }, c0, cA, cA, c0);
    ALLY.grad(dl, { cx, y1 }, { cx + bw, y2 }, cA, c0, c0, cA);
    dl:PopClipRect();
end
-- The card itself: its ground, the HP (cut from the same shape), the effect, the low HP warning and the HP's end line.
-- Gives back where the HP ends.
function ALLY.body(dl, pts, g, x1, tip, y1, y2, hp, v, sc, seed, th)
    local now = os.clock();
    local b = th.base;
    ALLY.poly(dl, pts, U4(b[1], b[2], b[3], b[4] * v));
    local fx = x1 + (tip - x1) * hp;
    if hp <= 0 then return fx; end
    local fill = ALLY.clip_x(pts, x1 - 1, fx);
    if #fill < 3 then return fx; end
    local f1, f2, fa = th.f1, th.f2 or th.f1, (th.fa or 1) * v;
    if f2 == f1 then
        ALLY.poly(dl, fill, U4(f1[1], f1[2], f1[3], fa));
    else                                                             -- a gradient: its two ends cut from the shape, a smooth middle
        local function at(x)
            local u = math.max(0, math.min(1, (x - x1) / math.max(1, tip - x1)));
            return { f1[1] + (f2[1] - f1[1]) * u, f1[2] + (f2[2] - f1[2]) * u, f1[3] + (f2[3] - f1[3]) * u, fa };
        end
        local ma, mb = g.ma, math.min(g.mb, fx);
        local ca, cb = at(ma), at(mb);
        local left = ALLY.clip_x(pts, x1 - 1, math.min(fx, ma + 0.5));
        if #left >= 3 then ALLY.poly(dl, left, u32(ca)); end
        if mb > ma then ALLY.grad(dl, { ma, y1 }, { mb, y2 }, ca, cb, cb, ca); end
        if fx > g.mb then
            local right = ALLY.clip_x(pts, g.mb - 0.5, fx);
            if #right >= 3 then ALLY.poly(dl, right, u32(cb)); end
        end
    end
    local ny = (y1 + y2) / 2;
    local bx0, bx1 = g.ma, math.min(g.mb, fx);
    local W = function(a) return { 1, 1, 1, a * v }; end
    local K = function(a) return { 0, 0, 0, a * v }; end
    local gl = th.glint or { 1, 1, 1 };
    local kind = cfg.card_fx or 'sheen';
    if kind ~= 'none' and kind ~= 'gloss' and bx1 > bx0 then          -- (the soft sheen, under every living effect)
        ALLY.grad(dl, { bx0, y1 + 1 }, { bx1, ny }, W(0.35), W(0.35), W(0), W(0));
    end
    if kind == 'gloss' and bx1 > bx0 then
        ALLY.grad(dl, { bx0, y1 + 1 }, { bx1, ny }, W(0.55), W(0.55), W(0.06), W(0.06));
        ALLY.grad(dl, { bx0, ny }, { bx1, y2 - 1 }, K(0), K(0), K(0.18), K(0.18));
        DL.L(dl, bx0 + 1, y1 + 2, bx1 - 1, y1 + 2, u32(W(0.85)), 1);
    elseif kind == 'shimmer' then
        local ph = ((now + seed * 0.53) / 4.5) % 1;
        if ph < 0.4 then
            local q = ph / 0.4;
            local bw = 24 * sc;
            local cx = g.ma - bw + (g.mb - g.ma + 2 * bw) * q;
            ALLY.band(dl, cx, bw, bx0, bx1, y1 + 1, y2 - 1, gl, 0.70 * math.sin(q * math.pi) * v);
        end
    elseif kind == 'flow' then
        local span = g.mb - g.ma;
        for k = 0, 1 do
            local u = ((now * 0.16 + seed * 0.21 + k * 0.5) % 1);
            local bw = 46 * sc;
            ALLY.band(dl, g.ma - bw + (span + 2 * bw) * u, bw, bx0, bx1, y1 + 1, y2 - 1, gl, 0.30 * v);
        end
    elseif kind == 'sparkle' and bx1 - bx0 > 12 then
        local sp = th.spark or { 1, 1, 1 };
        for k = 0, 2 do
            local t = now * 0.7 + seed * 0.31 + k * 0.333;
            local cyc, ph = math.floor(t), t % 1;
            if ph < 0.45 then
                local q = math.sin(ph / 0.45 * math.pi);
                local h1 = ((cyc * 73 + k * 37 + seed * 11) % 97) / 97;
                local h2 = ((cyc * 41 + k * 59 + seed * 7) % 89) / 89;
                local sx, sy = bx0 + 6 + (bx1 - bx0 - 12) * h1, y1 + 4 * sc + (y2 - y1 - 8 * sc) * h2;
                local r = 5 * sc * q;
                local c = U4(sp[1], sp[2], sp[3], 0.95 * q * v);
                DL.CF(dl, sx, sy, 3.2 * sc * q, U4(sp[1], sp[2], sp[3], 0.22 * q * v), 12);   -- (a soft halo)
                DL.L(dl, sx - r, sy, sx + r, sy, c, 1);
                DL.L(dl, sx, sy - r, sx, sy + r, c, 1);
                local d = r * 0.45;
                DL.L(dl, sx - d, sy - d, sx + d, sy + d, U4(sp[1], sp[2], sp[3], 0.55 * q * v), 1);
                DL.L(dl, sx - d, sy + d, sx + d, sy - d, U4(sp[1], sp[2], sp[3], 0.55 * q * v), 1);
                DL.CF(dl, sx, sy, 1.2 * sc, c, 8);
            end
        end
    elseif kind == 'breathe' then
        local bq = 0.5 + 0.5 * math.sin(now * 1.8 + seed * 0.6);
        ALLY.poly(dl, fill, u32(K(0.18 * bq)));
    end
    if cfg.card_low ~= false and hp < 0.25 then                      -- low HP: the fill beats red
        local bq = 0.5 + 0.5 * math.sin(now * 6 + seed);
        ALLY.poly(dl, fill, U4(1.0, 0.22, 0.28, (0.28 + 0.34 * bq) * v));
    end
    if hp < 0.995 then                                               -- the line where it ends
        local e = th.endl or { 0, 0, 0 };
        local poly = ALLY.clip_x(pts, fx - 2 * sc, fx);
        if #poly >= 3 then ALLY.poly(dl, poly, U4(e[1], e[2], e[3], 0.95 * v)); end
    end
    return fx;
end
-- Text on a card, never cut in two: dark ink when the whole word sits on a light HP; white with its dark edge when it
-- sits on the dark, when the HP ends inside it, or on the dark looks
function ALLY.ink(dl, x0, ty, str, fx, y1, y2, tip, v, th)
    local tw = imgui.CalcTextSize(str);
    if th.ink == 'light' or fx < x0 + tw + 2 then text(dl, x0, ty, str, { 1, 1, 1, v }); return; end
    DL.T(dl, x0, ty, U4(0.061, 0.141, 0.269, v), str);
end
-- PARTY > CARDS > Style / Card height: how tall a card is. Slim: a dark card with a thin glowing HP line under the name
-- (the look of your own HP bar: same colours, same Blue Inferno / Beam effect); Filled: the HP fills the card.
function ALLY.sbh(sc) return math.max(1, math.floor(3 * sc * math.max(0.5, math.min(3, tonumber(cfg.party_hp_th) or 1)) + 0.5)); end   -- (PARTY > HP bar thickness)
function ALLY.hexrows() return false; end    -- (Hex link: always the Hex plates - the cards are Normal mode's)
function C.jobtag(m, i)                                                  -- (a card's job tag: PARTY > Support job adds it - "DRK/SAM", to check the
    if m.tagtext then return m.tagtext; end                          --  party's combos at a glance, Whitewing)
    local j = JOBS[m.job or 0] or '?';
    if cfg.party_sub and i ~= 95 and JOBS[m.sub or 0] and (tonumber(m.sublvl) or 0) > 0 then j = j .. '/' .. JOBS[m.sub]; end
    return j;
end
function ALLY.ch(lh, sc, party)
    local m = ALLY.ALLB and math.max(0.7, math.min(1.6, tonumber(cfg.card_h) or 1)) or 1;   -- (PARTY > Card height: while the cards are turned only)
    if ALLY.hexrows() then
        if cfg.turn_look == 'bare' and ALLY.ALLB then return (lh + 18 * sc) * m; end   -- (all turned, no frame: closer together)
        return (lh + 22 * sc) * m;                                    -- (the alliances' plates as tall as the party's: the same bars everywhere)
    end
    if (cfg.card_style or 'plate') ~= 'filled' then
        local bars = ALLY.sbh(sc) + 2 * sc + math.max(2, math.floor(2.2 * sc + 0.5));   -- (the MP line: the alliances' too)
        return math.max(lh + bars + 3 * sc, (lh + bars + 6 * sc) * m);
    end
    return math.max(lh + (party and 7 or 2) * sc, (lh + (party and 11 or 8) * sc) * m);
end
-- Clean style: a member's tag - a small slanted block in its role's colour (tank blue, healer green, support violet,
-- damage red) with its job in it. Alive like the hats: the mouse over it lifts it, a click folds the member's buffs away
-- (or brings them back) with a little bounce. Gives back where it ends.
ALLY.TAGCOL = {                                                      -- flat role colours, the job written in the darkest of each
    tank = { { 0.216, 0.541, 0.867 }, { 0.016, 0.173, 0.325 } }, heal = { { 0.365, 0.792, 0.647 }, { 0.016, 0.204, 0.173 } },
    sup  = { { 0.498, 0.467, 0.867 }, { 0.149, 0.129, 0.361 } }, dps  = { { 0.886, 0.294, 0.290 }, { 0.314, 0.075, 0.075 } } };
-- PARTY > Job tag colours: each job its own colour (the tag, and the job written in a dark or light ink on it)
ALLY.JOBCOL = { [1] = { 0.541, 0.000, 0.063 },
                [2] = { 1.000, 0.549, 0.008 },
                [3] = { 0.980, 0.980, 0.980 },
                [4] = { 0.227, 0.227, 0.263 },
                [5] = { 0.863, 0.000, 0.192 },
                [6] = { 0.075, 0.498, 0.133 },
                [7] = { 0.537, 0.847, 0.969 },
                [8] = { 0.431, 0.137, 0.314 },
                [9] = { 0.467, 0.353, 0.212 },
                [10] = { 0.765, 0.624, 0.439 },
                [11] = { 0.204, 0.776, 0.000 },
                [12] = { 0.706, 0.725, 0.082 },
                [13] = { 0.557, 0.569, 0.596 },
                [14] = { 0.698, 0.404, 0.969 },
                [15] = { 0.067, 0.682, 0.608 },
                [16] = { 0.043, 0.584, 0.973 },
                [17] = { 0.518, 0.251, 0.165 },
                [18] = { 0.878, 0.282, 0.047 },
                [19] = { 1.000, 0.624, 0.816 },
                [20] = { 0.737, 0.737, 0.961 },
                [21] = { 0.102, 0.420, 0.404 },
                [22] = { 0.898, 0.502, 0.361 } };
-- Normal mode: the party's HP bars white; with PARTY > Low HP warning on, yellow under 75%, orange under 50%, red under
-- 25% (the card also beats red). { light end, dark end } (HP colour by job: nil)
function C.hpheatN(m, hp)
    if not (m and m.inzone) or C.jobcol(m) then return nil; end
    if cfg.card_low ~= false then
        hp = hp or 0;
        if hp < 0.25 then return { 1.0, 0.40, 0.42 }, { 0.86, 0.14, 0.20 }; end
        if hp < 0.50 then return { 1.0, 0.64, 0.22 }, { 0.94, 0.40, 0.06 }; end
        if hp < 0.75 then return { 1.0, 0.93, 0.40 }, { 0.92, 0.74, 0.12 }; end
    end
    if cfg.party_hp_col == 'green' then return { 0.62, 1.00, 0.66 }, { 0.16, 0.74, 0.40 }; end   -- (PARTY > HP bar colour)
    if cfg.party_hp_col == 'red' then return { 1.00, 0.45, 0.42 }, { 0.80, 0.12, 0.20 }; end
    return { 1.0, 1.0, 1.0 }, { 0.88, 0.89, 0.93 };                 -- (white, the faintest cool shade at its far end)
end
function ALLY.tagcol(job)                                            -- { fill, ink } for a job's tag
    if cfg.party_tag_col ~= 'role' then
        local c = ALLY.JOBCOL[job or 0];
        local jw_ = C.JOBHP and C.JOBHP[job or 0];                   -- (the job's Sound wave colour: tags and wave always match)
        if jw_ then c = jw_[1]; end
        if c then
            local lum = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3];
            return { c, lum > 0.55 and { c[1] * 0.25, c[2] * 0.25, c[3] * 0.25 } or { 1, 1, 1 } };   -- (dark ink on a light tag, white on a dark one)
        end
    end
    return ALLY.TAGCOL[ALLY.ROLE[job or 0] or 'dps'];
end
function ALLY.tag(dl, m, i, x, ny, ch, sc, v, live, mir, cap)       -- (mir: x is its RIGHT edge, the slant on its left - the card mirrored;
                                                                     --  cap { top, foot, cut }: a Hex plate's end piece - its height, its cut corner)
    if m.far and cfg.party_dim_far ~= false and not ALLY.tagfull then   -- (a far member: the card faded, its job tag kept readable - who's far matters most)
        ALLY.tagfull = true;
        imgui.PushStyleVar(ImGuiStyleVar_Alpha, 0.85);
        local ok, r = pcall(ALLY.tag, dl, m, i, x, ny, ch, sc, v, live, mir, cap);
        imgui.PopStyleVar(1);
        ALLY.tagfull = nil;
        if not ok then error(r, 0); end
        return r;
    end
    local tc = ALLY.tagcol(m.job);
    local dim = m.inzone and 1 or 0.45;
    local job = C.jobtag(m, i);                                      -- (i 95: the target bar's tag - the main job only, its room is set)
    local fs0 = (C.FS or 1) * 0.80 * (ALLY.tagk or 1);                 -- (ALLY.tagk: smaller writing, for a tag in a small box)
    imgui.SetWindowFontScale(fs0 * 0.74);
    local jw, jh = imgui.CalcTextSize(job);
    jh = tonumber(jh) or 10;
    local th = math.floor(math.min(ch * 0.78, jh + 6 * sc) + 0.5);
    if ALLY.tagh then th = math.floor(ALLY.tagh + 0.5); end          -- (ALLY.tagh: a set height - a turned plate's tag as tall as the name's capitals)
    local s = th * 0.30;
    local tw = math.floor(math.max(jw, imgui.CalcTextSize((cfg.party_sub and i ~= 95) and 'WHM/WHM' or 'WHM')) + 12 * sc + s);   -- (all the same width, so the names line up)
    if mir then x = x - tw; end
    local key = m.name or ('m' .. i);
    local h = 0;
    if live then
        local mx, my = imgui.GetMousePos();
        local hov = mx >= x and mx <= x + tw and my >= ny - th / 2 and my <= ny + th / 2;
        ALLY.irect[i] = { x, ny - th / 2, x + tw, ny + th / 2 };
        if hov and imgui.IsMouseClicked(0) and m.name then BUFFS.flip(m.name); end
        BUFFS.hv = BUFFS.hv or {};
        h = BUFFS.hv[key] or 0;
        h = h + ((hov and 1 or 0) - h) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 10);
        BUFFS.hv[key] = h;
    end
    local t = os.clock() - ((BUFFS.pop and BUFFS.pop[key]) or -9);
    local bump = (t < 0.35) and (math.sin(math.pi * t / 0.35) * (1 - t / 0.35) * 3 * sc) or 0;
    local y0 = ny - th / 2 - 1.5 * sc * h - bump;
    local pts = { { x, y0 }, { x + tw, y0 }, { x + tw - s, y0 + th }, { x, y0 + th } };
    local jx = x + (tw - s - jw) / 2 + 1 * sc;
    if ALLY.tagl then                                                -- (ALLY.tagl: its left side at 45 degrees, leaning right - the plate's cut's slant)
        local ln = th;
        tw = tw + ln * 0.6;
        pts = { { x + ln, y0 }, { x + tw, y0 }, { x + tw - s, y0 + th }, { x, y0 + th } };
        jx = x + (tw - s + ln - jw) / 2;
    end
    if mir then pts, jx = { { x + s, y0 }, { x + tw, y0 }, { x + tw, y0 + th }, { x, y0 + th } }, x + s + (tw - s - jw) / 2; end
    if cap then                                                      -- (the plate's end: its right side straight, its foot's corner cut as the
        local lift = ny - th / 2 - y0;                               --  plate's; [1] / [2] its top and foot (else its own height), [4] its left
        if cap[1] and cap[2] then th = cap[2] - cap[1]; y0 = cap[1] - lift; end   --  side leaning as the box's divider (its slope))
        local kc = math.min(cap[3] or 0, th * 0.45);
        local ln = th * (cap[4] or 0);
        pts = { { x + ln, y0 }, { x + tw, y0 }, { x + tw, y0 + th - kc }, { x + tw - kc, y0 + th }, { x, y0 + th } };
        if kc < 0.5 then pts = { { x + ln, y0 }, { x + tw, y0 }, { x + tw, y0 + th }, { x, y0 + th } }; end   -- (no cut corner: no doubled point - a faded tag showed a seam)
        jx = x + (tw + ln * 0.5 - kc * 0.4 - jw) / 2;
    end
    local f, ink = tc[1], tc[2];
    local ta = 1;                                                    -- (its writing: faded while the tag is turning)
    local fl = C.lot_flip(m, i);                                     -- PARTY > TREASURE POOL: the tag turns over to show the lot
    if fl then
        local cx = x + tw / 2;
        for _, p_ in ipairs(pts) do p_[1] = cx + (p_[1] - cx) * fl.w; end
        ta = math.max(0, (fl.w - 0.35) / 0.65);
        if fl.back then
            job, f, ink = fl.text, fl.fill, fl.ink;
            jw = imgui.CalcTextSize(job);
            jx = (mir and (x + s) or x) + (tw - s - jw) / 2 + (mir and 0 or 1 * sc);
        end
    end
    if fl and fl.back then                                           -- the back: the lot (gold for the highest, grey for a pass)
        ALLY.poly(dl, pts, U4(f[1], f[2], f[3], v));
        if ta > 0.01 then DL.T(dl, jx, y0 + (th - jh) / 2 + (ALLY.tagdy or 0), U4(ink[1], ink[2], ink[3], v * ta), job); end
    elseif (cfg.tag_look or 'role') == 'black' then                 -- (PARTY > CARDS > Job tags: black, the job in white with a dark edge)
        ALLY.poly(dl, pts, U4(0.022, 0.051, 0.098, 0.92 * v * dim));
        if ta > 0.01 then text(dl, jx, y0 + (th - jh) / 2 + (ALLY.tagdy or 0), job, { 1, 1, 1, v * dim * ta }); end
    else
        do local t_ = YUI_TINT_ON; YUI_TINT_ON = false; ALLY.poly(dl, pts, U4(f[1], f[2], f[3], v * dim)); YUI_TINT_ON = t_; end   -- (one flat colour; a job's own, never tinted)
        if ALLY.tagol then                                            -- (ALLY.tagol: a black outline round it - one closed line, so its sharp corners join, no notch)
            local olc_ = U4(0, 0, 0, 0.95 * v);
            for q = 1, #pts do                                       -- (each side a touch longer at both ends: the sides overlap at the corners)
                local a_, b_ = pts[q], pts[q % #pts + 1];
                local dx_, dy_ = b_[1] - a_[1], b_[2] - a_[2];
                local ln_ = math.sqrt(dx_ * dx_ + dy_ * dy_);
                if ln_ > 0.01 then
                    local ex_, ey_ = dx_ / ln_ * 0.9, dy_ / ln_ * 0.9;
                    DL.L(dl, a_[1] - ex_, a_[2] - ey_, b_[1] + ex_, b_[2] + ey_, olc_, 1.6);
                end
            end
        end
        if ta > 0.01 then DL.T(dl, jx, y0 + (th - jh) / 2 + (ALLY.tagdy or 0), U4(ink[1], ink[2], ink[3], v * ta), job); end
    end
    imgui.SetWindowFontScale(fs0);
    if mir then return x, s; end
    return x + tw;
end
-- Plate style (PARTY > CARDS > Style): each member on an angular dark plate, led by a block in its role's colour holding
-- its hat; the name in spaced capitals, the HP % at the right, the thin HP line (and your party's MP) under the name.
-- Roles: tank (PLD, NIN, RUN) blue, healer (WHM, SCH) green, support (RDM, BRD, COR, GEO) violet, damage red.
ALLY.ROLE = { [7] = 'tank', [13] = 'tank', [22] = 'tank', [3] = 'heal', [20] = 'heal', [5] = 'sup', [10] = 'sup', [17] = 'sup', [21] = 'sup' };
-- Vex mode's turned card (the user's drawing): the name (and how far) laid across its top edge at its left, the edge cut
-- round it; a small TP tab sitting on the top edge at the right; the job filling the card's right end (its left side
-- leaning as the card); in the card only the bars - HP, a thin MP under it moved ahead (always there, empty for a member
-- with none), the bar's own colour, dark, where it's missing; the MP's number just after the HP's. The card shorter by
-- the old name box, taken off its left (the right ends stay on the line); the leader's dots past its right end
function C.tlim()                                                    -- (how big these texts may get on the turned look in use: past it they ran into the bars)
    return 1.4;
end
ALLY.bk = {};
-- Comings and goings: a member who joins fades in; one who leaves slides off to the right as it fades (a "ghost" of its
-- card, kept for a moment); the others glide to their new places. The arrow by PARTY slides every list off to the right
-- of the screen (and back), the anchor by it ties the alliances to the party (or frees them).
function ALLY.vkey(key, e) return 's' .. tostring(key) .. ':' .. tostring((e[1] and e[1].name) or e[2]) .. ((e[1] and e[1].fake) and ('#' .. tostring(e[2])) or ''); end
ALLY.yp, ALLY.seen, ALLY.ghosts, ALLY.hbh, ALLY.hold = {}, {}, {}, {}, {};
function ALLY.hex(dl, list, x, y, sc, dt, tidx)
    local Rh = 24 * sc;
    local hw = math.sqrt(3) * Rh;                                    -- a cell's width (points up)
    local now = os.clock();
    local c1 = C.hpb1 or C.hp;
    local mx, my = imgui.GetMousePos();
    local hover = nil;
    local function corners(cx, cy, r)
        local p = {};
        for k = 0, 5 do local a = math.rad(-90 + 60 * k); p[#p + 1] = { cx + math.cos(a) * r, cy + math.sin(a) * r }; end
        return p;
    end
    local function fill(p, col) for k = 2, 5 do dl:AddTriangleFilled(p[1], p[k], p[k + 1], col); end end
    for k, e in ipairs(list) do
        local m, i = e[1], e[2];
        local row, col = math.floor((k - 1) / 3), (k - 1) % 3;
        local cx = x + hw / 2 + 2 * sc + col * (hw + 3 * sc) + row * (hw / 2 + 1.5 * sc);
        local cy = y + Rh + 2 * sc + row * (Rh * 1.5 + 3 * sc);
        local a = m.inzone and 1 or 0.4;
        local hp = m.inzone and math.max(0, math.min(1, m.hpp or 0)) or 0;
        local low = m.inzone and hp < 0.5;
        local tgt = ALLY.is_tgt(m, i, tidx);
        local p = corners(cx, cy, Rh);
        ALLY.click(m, i, (mx - cx) ^ 2 + (my - cy) ^ 2 < Rh * Rh);
        fill(p, U4(0.022, 0.051, 0.098, 0.90 * a));
        -- the contour, glowing like YunaUI's panel: violet (red and beating when low, brighter on your target)
        local gc = { 1.0, 0.62, 0.18 };
        local ga, la = 0.55 + 0.20 * math.sin(now * 2 + k), 0.85;
        if tgt then gc, ga = { 1.0, 0.62, 0.18 }, 1; end
        if low then local b = 0.5 + 0.5 * math.sin(now * 7 + i); gc, ga = { 1.0, 0.30, 0.32 }, 0.6 + 0.4 * b; end
        for g = 3, 1, -1 do                                          -- the glow: wide faint strokes
            local pg = corners(cx, cy, Rh + g * 1.2);
            for t_ = 1, 6 do dl:AddLine(pg[t_], pg[t_ % 6 + 1], U4(gc[1], gc[2], gc[3], 0.09 * (4 - g) * ga * a), 1.6 + g * 1.8); end
        end
        for t_ = 1, 6 do dl:AddLine(p[t_], p[t_ % 6 + 1], U4((gc[1] + 1) / 2, (gc[2] + 1) / 2, (gc[3] + 1) / 2, la * a), 1.3); end
        if tgt and ALLY.chroma() then ALLY.chroma_path(dl, corners(cx, cy, Rh + 1.5), 2, 1); end   -- selected: the contour turns chromatic
        if hp > 0 then                                               -- the HP: the living bar, inside the cell under the hat
            local bw, bh_ = hw * 0.66, math.max(3, math.floor(4 * sc));
            glow_bar(dl, cx - bw / 2, cy + Rh * 0.42, bw, bh_, hp, lagged('hx' .. i, hp, dt), low and { 1.0, 0.40, 0.40 } or (C.jhp(m, 1) or C.hp),
                low and { 0.85, 0.15, 0.22 } or (C.jhp(m, 2) or C.hp2), i + 90);
        end
        local ih = Rh * 0.95;
        ALLY.icon(dl, m, cx - ih / 2, cy - ih / 2 - Rh * 0.16, ih, a);  -- (a little up: the HP bar sits under it)
        if m.leader or m.aleader then LEAD_MARK(dl, cx, cy - Rh + 5 * sc, 3.4 * sc, m.aleader, a, 'dots'); end
        if (mx - cx) ^ 2 + (my - cy) ^ 2 < Rh * Rh then hover = { m, cx, cy }; end
    end
    local rows = math.max(1, math.ceil(#list / 3));
    local h = 2 * Rh + (rows - 1) * (Rh * 1.5 + 3 * sc) + 6 * sc;
    if hover then                                                    -- the mouse over a cell: its name in a little pill
        local fs = C.FS or 1;
        imgui.SetWindowFontScale(fs * 0.78);
        local m = hover[1];
        local str = (m.name or '?') .. (m.inzone and string.format('  %d%%', math.floor((m.hpp or 0) * 100 + 0.5)) or '');
        local tw, th = imgui.CalcTextSize(str);
        local px, py = hover[2] - tw / 2 - 8, hover[3] - Rh - th - 12;
        DL.RF(dl, px, py, px + tw + 16, py + th + 6, U4(0.029, 0.067, 0.127, 0.95), (th + 6) / 2);
        DL.R(dl, px, py, px + tw + 16, py + th + 6, U4(1.0, 0.62, 0.18, 0.7), (th + 6) / 2, ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15, 1);
        text(dl, px + 8, py + 3, str, { 1, 1, 1, 1 });
        imgui.SetWindowFontScale(fs);
    end
    return h, 3 * (hw + 3 * sc) + hw / 2 + 6 * sc;
end
local function draw_party(dt)
    local hud_ = C.OB.hud;                                  -- (omnihud.lua: OmniUI's own cards and tiles)
    if hud_.on('omni_you') then local ok_, er_ = pcall(hud_.you, member); if not ok_ then YUI_ERRLOG('hud you', er_); end end
    BUFFS.tick();
        local p_ = AshitaCore:GetMemoryManager():GetParty();
        local a_, b_ = 6, 12;
        pcall(function() local l2_ = p_:GetAlliancePartyLeaderServerId2(); for i = 12, 17 do if (l2_ or 0) ~= 0 and p_:GetMemberIsActive(i) ~= 0 and p_:GetMemberServerId(i) == l2_ then a_, b_ = 12, 6; end end end);
        local how_ = { target = party_cursor(), buffs = member_buffs, first = { a_, b_ } };
        if cfg.party then local ok_, er_ = pcall(hud_.party, member, how_); if not ok_ then YUI_ERRLOG('hud party', er_); end end
        if cfg.alliance then local ok_, er_ = pcall(hud_.alliance, member, how_); if not ok_ then YUI_ERRLOG('hud alliance', er_); end end
        return;
end
return ALLY, draw_party;
