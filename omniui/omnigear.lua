-- omnigear.lua : the gear strip, the cast bar, experience and gil
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, ffi, d3d, JP, cfg, WATCH, save, C, u32, U4, DL, sized,
    unsized, tex, image, plain_window, end_plain, text, glow_bar, JOBS, CAST, FIGHT, ALLY, cw,
    OUTLINE = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)

----------------------------------------------------------------------------------------------------
-- EXP bar: job and level, the experience (or limit points when they're on), a thin living bar in a soft yellow,
-- and at its right your gil (with what you've made since logging in) and your bag as a grid of little slots
----------------------------------------------------------------------------------------------------
local gil_start = nil;
local function commas(n)
    local s = tostring(math.floor(n or 0));
    local neg = s:sub(1, 1) == '-';
    if neg then s = s:sub(2); end
    s = s:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '');
    return (neg and '-' or '') .. s;
end
local function outlined(dl, tx, ty, s, col)
    local oc = U4(0, 0, 0, 0.9 * (col[4] or 1));
    for _, o in ipairs(OUTLINE) do DL.T(dl, tx + o[1], ty + o[2], oc, s); end
    DL.T(dl, tx, ty, u32(col), s);
end
C.outlined = outlined;                                               -- (for the monster info tag, above)
C.HALO = {};                                                         -- (a soft dark haze round words with no plate: readable on bright sky and snow)
for k = 0, 11 do local a = k * math.pi / 6; C.HALO[#C.HALO + 1] = { math.cos(a), math.sin(a) }; end
function C.halo(dl, tx, ty, s, col)
    local al = col[4] or 1;
    local c1, c2 = U4(0, 0, 0, 0.16 * al), U4(0, 0, 0, 0.26 * al);
    for _, o in ipairs(C.HALO) do
        DL.T(dl, tx + o[1] * 4, ty + o[2] * 3.5, c1, s);
        DL.T(dl, tx + o[1] * 2.5, ty + o[2] * 2.2, c2, s);
    end
    outlined(dl, tx, ty, s, col);
end
-- the first time, each one is placed near the bottom middle of the screen (then they go wherever you drag them)
local function first_place(kx, ky, dx, dy)
    if (tonumber(cfg[kx]) or -1) >= 0 then return; end
    local dw, dh = C.screen();                                       -- (the full screen: ImGui's own size could be too small)
    cfg[kx], cfg[ky] = math.floor(dw / 2 + dx), math.floor(dh + dy);
end
local GOLD = { 1.00, 0.90, 0.58 };
-- The fan and the cast line in windows of their own, when they're placed anywhere (TARGET > Skillchain fan / Enemy
-- cast: "Anywhere"): drag them, or place them in Edit Mode. They show only while there's something in them.
function FIGHT.fsc() return math.max(0.4, math.min(2.0, tonumber(cfg.fan_scale) or 1)); end   -- the fan's own size
function FIGHT.win()
    return;
end
-- BARS > EXP BAR: the ring. A picture of 40 glowing dashes, pink at the top turning violet (images/exp_ring.png, made
-- from the user's own design), drawn in 40 slices: each dash lit or faint by how far the experience has got.
-- Beside it: the jobs, the points and the % in pink.
C.RING = { n = 40, mid = 0.435, r1 = 0.355, r2 = 0.5 };             -- (in the picture: the dashes' middle, the slices' inner and outer edge)
function C.exp_ring(sc, v, job, label, third)
    if not plain_window('OmniUI Exp##yui_exp', 'exp_x', 'exp_y') then imgui.End(); imgui.PopStyleVar(2); return; end
    local dl = imgui.GetWindowDrawList();
    local x, y = imgui.GetCursorScreenPos();
    x, y = x + 10, y + 10;
    local G = C.RING;
    local R = 36 * sc;                                               -- the dashes' middle on screen
    local S_ = R / G.mid;                                            -- (the whole picture's size on screen)
    local half = S_ * G.r2;
    local cx, cy = math.floor(x + half) + 0.5, math.floor(y + half) + 0.5;
    local px = math.max(16, math.min(1024, math.floor(S_ + 0.5)));
    local t = C.tex_at('exp_ring.png', px) or tex('exp_ring.png');   -- (made at the size it's drawn: sharp)
    local head = v * G.n;
    if t then
        local step = math.pi * 2 / G.n;
        for k = 0, G.n - 1 do
            local a0 = -math.pi / 2 + (k - 0.5) * step;
            local a1 = a0 + step;
            local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1);
            local function P(cc, ss, r) return { cx + cc * r * S_, cy + ss * r * S_ }; end
            local function U(cc, ss, r) return { 0.5 + cc * r, 0.5 + ss * r }; end
            local on = (k + 1) <= head + 0.001;
            pcall(function()
                dl:AddImageQuad(t.ptr, P(c0, s0, G.r1), P(c0, s0, G.r2), P(c1, s1, G.r2), P(c1, s1, G.r1),
                    U(c0, s0, G.r1), U(c0, s0, G.r2), U(c1, s1, G.r2), U(c1, s1, G.r1), U4(1, 1, 1, on and 1 or 0.14));
            end);
        end
    end
    local L = half - R;                                              -- (for the layout below: from the dashes' middle to the edge)
    do                                                               -- the % in the middle of the ring, in pink
        local pp = sized('chat', 17 * sc);                           -- (small: it sits well inside the dashes)
        local ps = C.exp_mid or string.format('%d%%', math.floor(v * 100));   -- (at 75: your merits)
        local pw = tonumber((imgui.CalcTextSize(ps))) or 0;
        local ph = imgui.GetTextLineHeight();                        -- (the line's height: CalcTextSize gives only the width here)
        outlined(dl, math.floor(cx - pw / 2 + 0.5), math.floor(cy - ph / 2 + 0.5), ps, { 1.00, 0.62, 0.80, 1 });
        unsized(pp);
    end
    -- beside it, with room: the jobs, the points, the % in pink
    local tsc = (tonumber(cfg.scale) or 1) * math.max(0.5, math.min(2.5, tonumber(cfg.exp_text) or 1));   -- BARS > EXP BAR > Text size
    local pushed = sized('chat', 20 * tsc);
    local lh = imgui.GetTextLineHeight();
    local gap = 6 * tsc;
    local tx = cx + R + L + 24 * sc;
    local nl = third and 3 or 2;                                     -- (two lines beside it: the % is inside the ring - a third for your merits)
    local ty = cy - (lh * nl + gap * (nl - 1)) / 2;
    outlined(dl, tx, ty, job, { 0.97, 0.96, 0.98, 1 });
    outlined(dl, tx, ty + lh + gap, label, { 0.84, 0.83, 0.88, 1 });
    local tw = math.max(imgui.CalcTextSize(job), imgui.CalcTextSize(label));
    if third then
        outlined(dl, tx, ty + (lh + gap) * 2, third, { 1.00, 0.62, 0.80, 1 });
        tw = math.max(tw, imgui.CalcTextSize(third));
    end
    unsized(pushed);
    imgui.Dummy({ (tx - x) + tw + 20, math.max(R * 2 + L * 2, lh * nl + gap * (nl - 1)) + 20 });
    end_plain('exp_x', 'exp_y');
end
-- your jobs and experience (or limit points), for the map hub: nil when there's no character
-- EXP / merits: the job at 75 or more - its real level, not the synced one (a level sync party lowers GetMainJobLevel;
-- the game's own per-job level keeps the real one)
function C.lv75(pl, lvl)                                             -- (capped: 75, AND its EXP full - EXP lost at 75 (a death) is earned back as EXP
    local at75 = (tonumber(lvl) or 0) >= 75;                         --  first, the game's bar shows EXP again: merits only once it's full - Mythicangel)
    if not at75 then
        local ok, real = pcall(function() return pl:GetJobLevel(pl:GetMainJob() or 0); end);
        at75 = ok and (tonumber(real) or 0) >= 75 or false;
    end
    if not at75 then return false; end
    local okx, cur, need = pcall(function() return tonumber(pl:GetExpCurrent()) or 0, tonumber(pl:GetExpNeeded()) or 0; end);
    if not okx or need <= 0 then return true; end
    return cur >= need - 1;
end
function C.expinfo()
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    if pl == nil or (pl:GetMainJob() or 0) == 0 then return nil; end
    local mj, lvl, sub, sublvl = pl:GetMainJob(), pl:GetMainJobLevel() or 0, pl:GetSubJob() or 0, pl:GetSubJobLevel() or 0;
    local cur, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1;
    local limit = (pl.GetIsLimitModeEnabled and pl:GetIsLimitModeEnabled()) and C.lv75(pl, lvl);
    local label, v;
    if limit then
        local lp, mp, mpx = pl:GetLimitPoints() or 0, pl:GetMeritPoints() or 0, pl:GetMeritPointsMax() or 0;
        label, v = string.format('LIMIT %s / 10,000   MERITS %d/%d', commas(lp), mp, mpx), lp / 10000;
    else
        label, v = string.format('EXP %s / %s', commas(cur), commas(need)), (need > 0) and (cur / need) or 0;
        if C.lv75(pl, lvl) then label = string.format('MERITS %d/%d', pl:GetMeritPoints() or 0, pl:GetMeritPointsMax() or 0); end   -- (capped: your merits instead)
    end
    local rest = tostring(lvl) .. ((JOBS[sub] and sublvl > 0) and ('  /  ' .. JOBS[sub] .. ' ' .. sublvl) or '');
    local tc = ALLY.tagcol(mj);                                      -- (the job's tag in its colour, as in the party list)
    return { v = math.max(0, math.min(1, v)), label = label, tag = JOBS[mj] or '?', rest = rest, col = tc[1], ink = tc[2] };
end
function C.gil_read()
    local gil = 0;
    pcall(function() local it = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(0, 0); gil = (it and it.Count) or 0; end);
    if gil_start == nil and gil > 0 then gil_start = gil; end
    return gil;
end
function C.gil_diff(gil)                                             -- what just changed: changes close together add up (+500, +500 = +1,000);
    local G = C.GIL or {};                                           --  shown 8 s, then it fades. Gives the change and its alpha.
    C.GIL = G;
    local now = os.clock();
    if G.prev == nil and gil > 0 then G.prev, G.base, G.t = gil, gil, -99; end
    if G.prev and gil ~= G.prev then
        if now - G.t > 9.5 then G.base = G.prev; end                 -- (the last one had faded: a new count)
        G.prev, G.t = gil, now;
    end
    if cfg.gil_session and gil_start and gil > 0 then                -- (BARS > GIL > Session total: what you made or spent since you logged in, kept
        G.sess = gil - gil_start;                                    --  up - not gone after 8 s; Teknetic. A zone's 0 for a moment keeps the last)
    end
    if cfg.gil_session then return G.sess or 0, 1; end
    local ga = math.max(0, math.min(1, 1 - (now - (G.t or -99) - 8) / 1.5));
    return (ga > 0 and G.base) and (gil - G.base) or 0, ga;
end
local function draw_exp(dt)
    if not cfg.expbar then return; end
    if YMAP and YMAP.hub_on and YMAP.hub_on() then return; end      -- (MINIMAP > EXP, gil and bag on the map: shown there)
    if YMAP and YMAP.dock_on and YMAP.dock_on() then return; end    -- (docked to the minimap: Visor / Capsule)
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    if pl == nil or (pl:GetMainJob() or 0) == 0 then return; end
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.exp_scale) or 1);
    first_place('exp_x', 'exp_y', -(tonumber(cfg.exp_w) or 520) * sc / 2, -110);
    local lvl, sub, sublvl = pl:GetMainJobLevel() or 0, pl:GetSubJob() or 0, pl:GetSubJobLevel() or 0;
    local cur, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1;
    local limit = (pl.GetIsLimitModeEnabled and pl:GetIsLimitModeEnabled()) and C.lv75(pl, lvl);
    local label, v, third;
    if limit then                                                    -- (your merits on a line of their own, under the limit points: at the end of
        local lp, mp, mpx = pl:GetLimitPoints() or 0, pl:GetMeritPoints() or 0, pl:GetMeritPointsMax() or 0;   --  that line they were cut off - Arestia)
        label, v, third = string.format('LIMIT %s / 10,000', commas(lp)), lp / 10000, string.format('MERITS %d/%d', mp, mpx);
    else
        label, v = string.format('EXP %s / %s', commas(cur), commas(need)), (need > 0) and (cur / need) or 0;
    end
    C.exp_mid = nil;
    if C.lv75(pl, lvl) and not limit then                                  -- (capped: your merits instead - in the ring, which fills with them)
        local mp, mpx = pl:GetMeritPoints() or 0, pl:GetMeritPointsMax() or 0;
        label, v, C.exp_mid = 'MERITS', (mpx > 0) and (mp / mpx) or 0, string.format('%d/%d', mp, mpx);
    end
    v = math.max(0, math.min(1, v));
    local job = (JOBS[pl:GetMainJob()] or '?') .. ' ' .. lvl .. ((JOBS[sub] and sublvl > 0) and (' / ' .. JOBS[sub] .. ' ' .. sublvl) or '');
    do return C.exp_ring(sc, v, job, label, third); end              -- (the ring: the old bar look is gone)
    if plain_window('OmniUI Exp##yui_exp', 'exp_x', 'exp_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        x, y = x + 8, y + 6;
        local w = (tonumber(cfg.exp_w) or 520) * sc;
        local pushed = sized('chat', 15 * sc);
        local lh = imgui.GetTextLineHeight();
        local bh = math.max(3, math.floor(4 * sc));
        local by = y + 4 * sc;
        glow_bar(dl, x, by, w, bh, v, nil, { 1.00, 0.95, 0.74 }, { 0.95, 0.76, 0.34 }, 3.3);
        local ty = by + bh + 6 * sc;
        outlined(dl, x, ty, job, { 0.95, 0.95, 0.97, 1 });
        local pct = string.format('%d%%', math.floor(v * 100));
        local pw, lw = imgui.CalcTextSize(pct), imgui.CalcTextSize(label);
        outlined(dl, x + w - pw, ty, pct, { GOLD[1], GOLD[2], GOLD[3], 1 });
        outlined(dl, x + w - pw - 10 * sc - lw, ty, label, { 0.82, 0.82, 0.88, 1 });
        unsized(pushed);
        imgui.Dummy({ w + 16, ty + lh - y + 10 });
        end_plain('exp_x', 'exp_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end
-- Gil: a little coin and the amount
local function draw_gil()
    if not cfg.gil then return; end
    if YMAP and YMAP.hub_on and YMAP.hub_on() then C.gil_diff(C.gil_read()); return; end   -- (shown on the map hub)
    if YMAP and YMAP.dock_on and YMAP.dock_on() then return; end    -- (docked to the minimap: Visor / Capsule)
    local gil = 0;
    pcall(function() local it = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(0, 0); gil = (it and it.Count) or 0; end);
    if gil_start == nil and gil > 0 then gil_start = gil; end
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.gil_scale) or tonumber(cfg.gb_scale) or 1);   -- BARS > GIL > Size
    first_place('gil_x', 'gil_y', 300, -112);
    if plain_window('OmniUI Gil##yui_gil', 'gil_x', 'gil_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        x, y = x + 6, y + 6;
        local pushed = sized('chat', 16 * sc);
        local lh = imgui.GetTextLineHeight();
        local cr = 7 * sc;
        local ccx, ccy = x + cr, y + lh / 2;
        DL.CF(dl, ccx, ccy, cr + 2, YUI_U4K(0.95, 0.76, 0.34, 0.18), 20);
        DL.CF(dl, ccx, ccy, cr, YUI_U4K(0.86, 0.66, 0.24, 1), 20);
        DL.CF(dl, ccx, ccy, cr * 0.68, YUI_U4K(1, 0.88, 0.50, 1), 20);
        DL.C(dl, ccx, ccy, cr, U4(0, 0, 0, 0.7), 20, 1);
        local gs = commas(gil);
        outlined(dl, x + cr * 2 + 6 * sc, y, gs, { GOLD[1], GOLD[2], GOLD[3], 1 });
        local gw = imgui.CalcTextSize(gs);
        local h2 = lh;
        do                                                           -- what just changed, under it: green +, pink -; 8 s, then it fades
            local diff, ga = C.gil_diff(gil);
            if diff ~= 0 then
                local fs = C.FS;
                imgui.SetWindowFontScale(fs * 0.8);
                outlined(dl, x + cr * 2 + 6 * sc, y + lh, (diff > 0 and '+' or '') .. commas(diff), diff > 0 and { 0.55, 1, 0.65, ga } or { 1, 0.5, 0.65, ga });
                h2 = lh + imgui.GetTextLineHeight();
                imgui.SetWindowFontScale(fs);
            end
        end
        unsized(pushed);
        imgui.Dummy({ cr * 2 + 6 * sc + gw + 16, h2 + 12 });
        end_plain('gil_x', 'gil_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end
-- Bag: the count over a single row of 20 little blocks (each a share of the bag), blue to violet as it fills,
-- pink when it's nearly full
local function draw_bag()
    if not cfg.bag then return; end
    if YMAP and YMAP.hub_on and YMAP.hub_on() then return; end      -- (shown on the map hub)
    if YMAP and YMAP.dock_on and YMAP.dock_on() then return; end    -- (docked to the minimap: Visor / Capsule)
    local used, max = 0, 0;
    pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, max = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end);
    if max <= 0 then return; end
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.gb_scale) or 1);
    first_place('bag_x', 'bag_y', 470, -120);
    if plain_window('OmniUI Bag##yui_bag', 'bag_x', 'bag_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        x, y = x + 6, y + 4;
        local style = cfg.bag_style or 'row';
        local n = 20;
        local cs, gap = math.max(4, math.floor(8 * sc)), math.max(2, math.floor(3 * sc));
        local gcols = 10;                                            -- grid / dots: one cell per slot, 10 a row
        local gs, gg = math.max(3, math.floor(7 * sc)), math.max(1, math.floor(2 * sc));
        local w = (style == 'grid' or style == 'dots') and (gcols * (gs + gg) - gg) or (n * (cs + gap) - gap);
        local full = used >= max - 5;
        local pushed = sized('chat', 19 * sc);
        local lh = imgui.GetTextLineHeight();
        local cnt = string.format('%d/%d', used, max);
        local cw = imgui.CalcTextSize(cnt);
        outlined(dl, x + w - cw, y, cnt, full and { 1, 0.6, 0.78, 1 } or { 0.92, 0.92, 0.96, 1 });
        unsized(pushed);
        local by = y + lh + 4 * sc;
        local function slot_col(f)
            if full then return { C.hp[1], C.hp[2], C.hp[3], 1 }; end
            return { C.mp[1] + (C.mp2[1] - C.mp[1]) * f, C.mp[2] + (C.mp2[2] - C.mp[2]) * f, C.mp[3] + (C.mp2[3] - C.mp[3]) * f, 1 };
        end
        local bottom = by + cs;
        if style == 'grid' or style == 'dots' then
            -- every slot its own little square (or dot), full ones lit
            local rows = math.ceil(max / gcols);
            for k = 0, max - 1 do
                local r, c = math.floor(k / gcols), k % gcols;
                local sx, sy = x + c * (gs + gg), by + r * (gs + gg);
                local on = k < used;
                local col = on and slot_col(c / (gcols - 1)) or { 0.32, 0.33, 0.38, 0.55 };
                if style == 'dots' then
                    if on then DL.CF(dl, sx + gs / 2, sy + gs / 2, gs / 2 + 1, U4(col[1], col[2], col[3], 0.2), 10); end
                    DL.CF(dl, sx + gs / 2, sy + gs / 2, gs / 2, u32(col), 10);
                else
                    DL.RF(dl, sx, sy, sx + gs, sy + gs, u32(col), 1);
                end
            end
            bottom = by + rows * (gs + gg) - gg;
            n = 0;
        elseif style == 'bar' then
            -- a thin living bar like the others
            local f = used / max;
            glow_bar(dl, x, by + 2, w, math.max(3, math.floor(4 * sc)), f, nil, full and C.hp or C.mp, full and C.hp2 or C.mp2, 7.7);
            bottom = by + 8 * sc;
            n = 0;
        end
        local filled = math.ceil(used / max * n - 0.001);
        for k = 0, n - 1 do
            local bx = x + k * (cs + gap);
            if k < filled then
                local f = k / (n - 1);
                local col = full and { C.hp[1], C.hp[2], C.hp[3], 1 }
                    or { C.mp[1] + (C.mp2[1] - C.mp[1]) * f, C.mp[2] + (C.mp2[2] - C.mp[2]) * f, C.mp[3] + (C.mp2[3] - C.mp[3]) * f, 1 };
                DL.RF(dl, bx - 1, by - 1, bx + cs + 1, by + cs + 1, U4(col[1], col[2], col[3], 0.18), 2);
                DL.RF(dl, bx, by, bx + cs, by + cs, u32(col), 1.5);
                DL.L(dl, bx + 1, by + 1, bx + cs - 1, by + 1, U4(1, 1, 1, 0.35), 1);
            else
                DL.RF(dl, bx, by, bx + cs, by + cs, U4(0.32, 0.33, 0.38, 0.55), 1.5);
            end
        end
        imgui.Dummy({ w + 14, bottom - y + 10 });
        end_plain('bag_x', 'bag_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end

-- Paper doll (EQUIP > Look: Paper doll): your 16 equipment slots, each just the item's icon (no body, no square) (HQ / +1 items get the sketchy circle). Drag a slot to put it anywhere;
-- drag the empty space round the body to move the whole doll. Hover a slot for the item's name.
----------------------------------------------------------------------------------------------------
-- slot: { name, where it starts on the body (0..1 across, 0..1 down) }
local DOLL_SLOTS = {
    [0] = { 'Main', 0.06, 0.47 }, [1] = { 'Sub', 0.94, 0.47 }, [2] = { 'Range', 0.80, 0.16 }, [3] = { 'Ammo', 0.95, 0.31 },
    [4] = { 'Head', 0.50, 0.065 }, [5] = { 'Body', 0.50, 0.33 }, [6] = { 'Hands', 0.16, 0.62 }, [7] = { 'Legs', 0.50, 0.70 },
    [8] = { 'Feet', 0.50, 0.92 }, [9] = { 'Neck', 0.50, 0.195 }, [10] = { 'Waist', 0.50, 0.51 }, [11] = { 'Ear 1', 0.30, 0.11 },
    [12] = { 'Ear 2', 0.70, 0.11 }, [13] = { 'Ring 1', 0.10, 0.75 }, [14] = { 'Ring 2', 0.90, 0.75 }, [15] = { 'Back', 0.84, 0.62 },
};
local item_icons = {};
local function item_icon(id)
    if id == nil or id == 0 or id == 65535 then return nil; end
    if item_icons[id] ~= nil then return item_icons[id] or nil; end
    item_icons[id] = false;
    pcall(function()
        local it = AshitaCore:GetResourceManager():GetItemById(id);
        if it == nil or it.Bitmap == nil or (it.ImageSize or 0) <= 0 then return; end
        local ptr = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), it.Bitmap, math.max(it.ImageSize, (type(it.Bitmap) == 'string') and #it.Bitmap or 0), 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, ptr) == ffi.C.S_OK then
            local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]));
            item_icons[id] = { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
        end
    end);
    return item_icons[id] or nil;
end
local function equipped(slot)                                       -- the item id in a slot, its name, and how many (ammo: the rounds left)
    local id, name, count = nil, nil, nil;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        local e = inv:GetEquippedItem(slot);
        if e == nil or (e.Index or 0) == 0 then return; end
        local idx, cont = bit.band(e.Index, 0x00FF), bit.rshift(bit.band(e.Index, 0xFF00), 8);
        local it = inv:GetContainerItem(cont, idx);
        if it and it.Id and it.Id ~= 0 and it.Id ~= 65535 then
            id, count = it.Id, tonumber(it.Count);
            local r = AshitaCore:GetResourceManager():GetItemById(id);
            name = r and r.Name and r.Name[1] or nil;
            name = JP.item_name(r, name);   -- [JP]
        end
    end);
    return id, name, count;
end
local DOLL = { drag = nil, items = {}, at = 0, prev = {}, hit = {} };
-- The pieces the game shows in a light box in its Equipment window: the box is in the item's own icon (its corner light
-- grey, half see-through) - YunaUI's HD icons don't have it, so the game's icon is looked at once per item. If it
-- can't be read: a "+1", "+2"... name.
DOLL.BOX = {};
function DOLL.boxed(id, name)
    if not id then return false; end
    local v = DOLL.BOX[id];
    if v == nil then
        v = false;
        local ok = pcall(function()
            local s = AshitaCore:GetResourceManager():GetItemById(id).Bitmap;
            if type(s) ~= 'string' or #s < 2105 then error('no icon'); end
            local function px(x, y)                                  -- (32 x 32, 8-bit, bottom-up, after its header and 256-colour palette)
                local q = 57 + s:byte(1081 + (31 - y) * 32 + x + 1) * 4;
                return s:byte(q + 3), s:byte(q + 2), s:byte(q + 1), s:byte(q + 4);
            end
            local n = 0;                                             -- (the box's edge, sampled round the icon: grey, solid - some boxes are darker,
            for _, p in ipairs({ { 0, 0 }, { 31, 0 }, { 0, 31 }, { 31, 31 }, { 16, 0 }, { 0, 16 }, { 1, 1 } }) do   --  Kraken Club +1's corner was 112)
                local r, g, b, a = px(p[1], p[2]);
                if a > 0 and r >= 90 and math.abs(r - g) < 24 and math.abs(g - b) < 24 then n = n + 1; end
            end
            v = n >= 5;
        end);
        if not v and type(name) == 'string' and name:find('%+%d+$') then v = true; end   -- (a "+1", "+2"... name: boxed whatever its icon)
        DOLL.BOX[id] = v;
    end
    return v;
end
-- The equipment as a rune circle (EQUIP > Look: Diamond ring): your 16 slots in violet-edged diamonds round a dark
-- circle with the Violet Portal (the user's animated clip) in the middle, a thin line from the circle to each diamond.
-- Drag anywhere on it to move it all (the diamonds keep their places in the circle).
-- the same slots at the same angles as the wheel (range, main, sub, ammo on top; neck, ears, rings right; back, waist
-- below; feet up to head on the left)
local RING_ORDER = { { 2, -123.75 }, { 0, -101.25 }, { 1, -78.75 }, { 3, -56.25 }, { 9, -33.75 }, { 11, -11.25 }, { 12, 11.25 },
    { 13, 33.75 }, { 14, 56.25 }, { 15, 78.75 }, { 10, 101.25 }, { 8, 123.75 }, { 7, 146.25 }, { 6, 168.75 }, { 5, 191.25 }, { 4, 213.75 } };
local function quad_fill(dl, a, b, c, d, col) dl:AddTriangleFilled(a, b, c, col); dl:AddTriangleFilled(a, c, d, col); end
local function quad_line(dl, a, b, c, d, col, th)
    dl:AddLine(a, b, col, th); dl:AddLine(b, c, col, th); dl:AddLine(c, d, col, th); dl:AddLine(d, a, col, th);
end
local function draw_doll()
    if (cfg.equip_look or 'wheel') ~= 'doll' then return; end
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.doll_scale) or 1);
    local S = math.floor((tonumber(cfg.doll_slot) or 34) * sc);       -- the item icon's size
    local hd = S * 0.85;                                              -- half the diamond's diagonal
    local R = (tonumber(cfg.ring_radius) or 175) * sc;                -- how far out the diamonds sit
    local cr = (tonumber(cfg.center_size) or 1.3) * 38 * sc;          -- the centre circle's radius
    local half = R + hd + 8 * sc;
    first_place('doll_x', 'doll_y', 260, -560);
    if plain_window('OmniUI Doll##yui_doll', 'doll_x', 'doll_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        local cx, cy = x + half, y + half;
        local now = os.clock();
        local V = { 0.62, 0.45, 1.00 };                               -- the violet
        local pos = (type(cfg.ring_pos) == 'table') and cfg.ring_pos or {};
        -- where each slot is (its default spot on the circle, or where you dragged it)
        local spots = {};
        for _, so in ipairs(RING_ORDER) do
            local slot = so[1];
            local a = math.rad(so[2]);
            local ux, uy = math.cos(a), math.sin(a);
            spots[slot] = { cx + ux * R, cy + uy * R, ux, uy };
        end
        -- the centre: the animated portal (its size and colour strength are settings), dark only inside its void
        local pr = cr * 1.35;
        for q = 0, 5 do                                              -- the void: dark, with a soft edge
            DL.CF(dl, cx, cy, pr * (0.30 - q * 0.02), U4(0.022, 0.051, 0.098, 0.12 + q * 0.14), 40);
        end
        local ptex = tex(string.format('portal/%03d.png', math.floor(now * 15) % 115));   -- a seamless loop
        local ps = tonumber(cfg.portal_strength) or 1;               -- above 1: drawn again on top, more vivid
        while ps > 0.01 do
            image(dl, ptex, cx - pr, cy - pr, cx + pr, cy + pr, { 1, 1, 1, math.min(1, ps) });
            ps = ps - 1;
        end
        -- the diamonds
        local hovered = nil;
        for _, so in ipairs(RING_ORDER) do
            local slot = so[1];
            local sp = spots[slot];
            local sx, sy = sp[1], sp[2];
            -- (the diamonds stay in their circle; the whole thing moves when you drag anywhere on it)
            local mxp, myp = imgui.GetMousePos();
            local hov = imgui.IsWindowHovered() and (math.abs(mxp - sx) + math.abs(myp - sy) <= hd);
            if hov then hovered = slot; end
            local top, rgt, bot, lft = { sx, sy - hd }, { sx + hd, sy }, { sx, sy + hd }, { sx - hd, sy };
            for g = 3, 1, -1 do                                      -- a soft violet glow round it
                local k = g * 1.6 * sc;
                quad_fill(dl, { sx, sy - hd - k }, { sx + hd + k, sy }, { sx, sy + hd + k }, { sx - hd - k, sy }, U4(V[1], V[2], V[3], 0.05));
            end
            quad_fill(dl, top, rgt, bot, lft, U4(0.035, 0.080, 0.153, 0.82));
            quad_line(dl, top, rgt, bot, lft, U4(V[1], V[2], V[3], hov and 1 or 0.8), 1.5);
            local ih = hd - 3 * sc;                                  -- a thin inner line
            quad_line(dl, { sx, sy - ih }, { sx + ih, sy }, { sx, sy + ih }, { sx - ih, sy }, U4(1, 1, 1, 0.08), 1);
            if os.clock() >= DOLL.at then DOLL.items[slot] = { equipped(slot) }; end   -- looked up twice a second
            local it_ = DOLL.items[slot] or {};
            local id, name = it_[1], it_[2];
            local was = DOLL.prev[slot];                             -- a swap: item -> another item (not login / zoning)
            if type(was) == 'number' and id and id ~= was then DOLL.hit[slot] = os.clock(); end
            if id then DOLL.prev[slot] = id; end
            local nm = DOLL_SLOTS[slot][1];
            if id then
                local isz = hd * 0.95;                               -- the biggest square that fits inside the diamond
                image(dl, (YUI_EQ_ICON or item_icon)(id), sx - isz / 2, sy - isz / 2, sx + isz / 2, sy + isz / 2);
                if hov then YUI_TIP(nm .. ': ' .. (name or '?')); end
            elseif hov then YUI_TIP(nm .. ': (empty)'); end
            local ht = DOLL.hit[slot];
            if ht then                                               -- the swap burst, on top of everything
                local k = math.floor((now - ht) * 30);
                if k >= 44 then DOLL.hit[slot] = nil;
                else
                    local fl = dl;
                    pcall(function() fl = imgui.GetForegroundDrawList() or dl; end);
                    local r = S * 1.4;
                    image(fl, tex(string.format('hit/%02d.png', k)), sx - r, sy - r, sx + r, sy + r);
                end
            end
        end
        if os.clock() >= DOLL.at then DOLL.at = os.clock() + 0.5; end
        if DOLL.drag and not imgui.IsMouseDown(0) then DOLL.drag = nil; save(); end
        imgui.SetCursorScreenPos({ x, y });
        imgui.Dummy({ half * 2, half * 2 });
        end_plain('doll_x', 'doll_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end

-- The equipment as a slim strip (EQUIP > Look: Strip): your 16 slots in two rows of 8 (the game's own equipment order),
-- no frames, under your MP (or HP / TP) bar and as wide as it. Dimmed while nothing happens; a gear swap lights it up
-- for a moment with a soft glow on each slot that changed. Hover it to see it all, hover an icon for the item's name.
DOLL.STRIP = { 0, 1, 2, 3, 4, 9, 11, 12, 5, 6, 13, 14, 15, 10, 7, 8 };
-- the swap effects (FootageCrate clips cut to small frames): size is how many icons wide it's drawn
DOLL.SWAP_FX = {
    muzzle = { dir = 'swap_muzzle', n = 20, fps = 30, size = 2.2, aspect = 1 },               -- Scifi Muzzle Flash 1
    swirl = { dir = 'swap_swirl', n = 44, fps = 30, size = 2.6, aspect = 108 / 256 },         -- Anime Auras: Swirly Lines
    lightning = { dir = 'swap_lightning', n = 23, fps = 24, size = 2.2, aspect = 1 },         -- Super Lightning Wall 10
    spell9 = { dir = 'swap_spell9', n = 24, fps = 30, size = 2.0, aspect = 1 },               -- Magic Spell 9 Attack Glow (black keyed out)
    hit = { dir = 'hit', n = 30, fps = 34, size = 1.45, aspect = 1, dx = -0.06, alpha = 0.8, behind = true },   -- Magic Hit Side 1
    -- (hit: a side-on burst, so nudged left to sit on the piece, drawn behind it at icon size, its faint tail cut)
};
DOLL.lit = 0;
-- Hex link's one window frame, in the Visor's language: cut corners, a dark glass fill, a fine gold edge with brighter
-- gold running round two opposite corners; o.title sits on the top edge, which breaks round it. The gear strip and the
-- Damage Meter wear it, so every Hex link window looks like one family.   o: a (alpha), s (scale), cut, fill, title
function YUI_HEXFRAME(dl, x0, y0, x1, y1, o)
    o = o or {};                                                     -- (o.t: seconds since it appeared - it draws itself in; o.glint: 0..1
    local a, s = o.a or 1, o.s or 1;                                 --  round the edge, a light running along it (o.gs its strength);
    local GO = C.GOLDH or { 1.0, 0.76, 0.34 };                       --  o.pulse: { colour, 0..1 } the whole edge lit)
    local e = o.t and math.max(0, math.min(1, o.t / 0.55)) or 1;
    local ee = 1 - (1 - e) ^ 3;
    local k = math.min(o.cut or 11 * s, (y1 - y0) * 0.3, (x1 - x0) * 0.3);
    local P = { { x0 + k, y0 }, { x1 - k, y0 }, { x1, y0 + k }, { x1, y1 - k }, { x1 - k, y1 }, { x0 + k, y1 }, { x0, y1 - k }, { x0, y0 + k } };
    local fill = U4(0.023, 0.054, 0.102, (o.fill or 0.82) * a * ee);
    if not pcall(function() dl:AddConvexPolyFilled(P, fill); end) then
        local mx, my = (x0 + x1) / 2, (y0 + y1) / 2;
        for i = 1, #P do dl:AddTriangleFilled({ mx, my }, P[i], P[i % #P + 1], fill); end
    end
    local g0, g1 = nil, nil;                                         -- (the title's gap in the top edge)
    local tw, th, pushed = 0, 0, nil;
    if o.title then
        pushed = sized('chat', 12 * s);
        tw = tonumber((imgui.CalcTextSize(o.title))) or 0;
        th = imgui.GetTextLineHeight();
        g0, g1 = (x0 + x1) / 2 - tw / 2 - 7 * s, (x0 + x1) / 2 + tw / 2 + 7 * s;
    end
    local function L(p0, p1, c, w)                                   -- a line, broken round the title on the top edge
        if g0 and math.abs(p0[2] - y0) < 0.5 and math.abs(p1[2] - y0) < 0.5 then
            local xa, xb = math.min(p0[1], p1[1]), math.max(p0[1], p1[1]);
            if xb <= g0 or xa >= g1 then dl:AddLine(p0, p1, c, w); return; end
            if xa < g0 then DL.L(dl, xa, y0, g0, y0, c, w); end
            if xb > g1 then DL.L(dl, g1, y0, xb, y0, c, w); end
            return;
        end
        dl:AddLine(p0, p1, c, w);
    end
    local function dist(p, q) return math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2); end
    local function along(path, f, c, w)                              -- the first f of a path
        local tot = 0;
        for i = 1, #path - 1 do tot = tot + dist(path[i], path[i + 1]); end
        local left = tot * f;
        for i = 1, #path - 1 do
            if left <= 0 then break; end
            local p0, p1 = path[i], path[i + 1];
            local d = dist(p0, p1);
            if d <= left then L(p0, p1, c, w);
            else local u = left / d; L(p0, { p0[1] + (p1[1] - p0[1]) * u, p0[2] + (p1[2] - p0[2]) * u }, c, w); end
            left = left - d;
        end
    end
    local ec = U4(GO[1], GO[2], GO[3], 0.42 * a);
    if e >= 1 then
        for i = 1, #P do L(P[i], P[i % #P + 1], ec, 1); end
    else                                                             -- drawing itself in: from the top left corner round both ways,
        local A, B = { P[8], P[1], P[2], P[3], P[4], P[5] }, { P[8], P[7], P[6], P[5] };   --  meeting at the bottom right
        local bc = U4(GO[1], GO[2], GO[3], 0.95 * a);
        along(A, ee, bc, 1.4 * s); along(B, ee, bc, 1.4 * s);
    end
    local ra = a * math.max(0, math.min(1, (e - 0.55) / 0.45));     -- (the bright corners and the title come in at the end)
    if ra > 0.01 then
        local L2 = math.min(26 * s, (x1 - x0) * 0.2);                -- the bright gold round the top left and bottom right corners
        local bc, gc = U4(GO[1], GO[2], GO[3], 0.95 * ra), U4(GO[1], GO[2], GO[3], 0.22 * ra);
        local function run(pts) for i = 1, #pts - 1 do dl:AddLine(pts[i], pts[i + 1], gc, 3.5 * s); dl:AddLine(pts[i], pts[i + 1], bc, 1.4 * s); end end
        run({ { x0, y0 + k + L2 * 0.6 }, { x0, y0 + k }, { x0 + k, y0 }, { math.min(x0 + k + L2, g0 or 1e9), y0 } });
        run({ { x1, y1 - k - L2 * 0.6 }, { x1, y1 - k }, { x1 - k, y1 }, { x1 - k - L2, y1 } });
    end
    if o.pulse and (o.pulse[2] or 0) > 0.01 then                     -- the whole edge lit for a moment (a fight starts)
        local pc, pk = o.pulse[1], o.pulse[2];
        for i = 1, #P do
            L(P[i], P[i % #P + 1], U4(pc[1], pc[2], pc[3], 0.30 * pk * a), 5 * s);
            L(P[i], P[i % #P + 1], U4(pc[1], pc[2], pc[3], 0.90 * pk * a), 1.5 * s);
        end
    end
    if o.glint and e >= 1 then                                       -- a light running round the edge
        local loop, cum = { P[1], P[2], P[3], P[4], P[5], P[6], P[7], P[8], P[1] }, { 0 };
        for i = 1, #loop - 1 do cum[i + 1] = cum[i] + dist(loop[i], loop[i + 1]); end
        local tot = cum[#cum];
        local function at(d)
            d = d % tot;
            for i = 1, #loop - 1 do
                if d <= cum[i + 1] then
                    local u = (d - cum[i]) / math.max(0.001, cum[i + 1] - cum[i]);
                    return { loop[i][1] + (loop[i + 1][1] - loop[i][1]) * u, loop[i][2] + (loop[i + 1][2] - loop[i][2]) * u };
                end
            end
            return loop[1];
        end
        local d0, half, n = o.glint * tot, 34 * s, 10;
        local gs = (o.gs or 1) * a;
        local wc = { 1.0, 0.95, 0.82 };
        for q = 0, n - 1 do
            local u0, u1 = q / n, (q + 1) / n;
            local p0, p1 = at(d0 - half + 2 * half * u0), at(d0 - half + 2 * half * u1);
            local tent = 1 - math.abs((u0 + u1) - 1);                -- (brightest in the middle)
            L(p0, p1, U4(GO[1], GO[2], GO[3], 0.30 * tent * gs), 4.5 * s);
            L(p0, p1, U4(wc[1], wc[2], wc[3], 0.95 * tent * gs), 1.6 * s);
        end
    end
    if o.title then
        local c2 = o.tcol or C.GOLDH2 or { 1.0, 0.90, 0.62 };       -- (o.tcol: the title in its own colour)
        local tx, ty = math.floor((x0 + x1) / 2 - tw / 2), math.floor(y0 - th / 2);
        outlined(dl, tx, ty, o.title, { c2[1], c2[2], c2[3], math.max(0.01, ra) });
        unsized(pushed);
        return { tx, ty, tw, th };                                   -- (where the title is: the Damage Meter's is a button)
    end
end
function YUI_HEXGLINT(t0)                                            -- (the idle glint: once every 11 s, from 2 s after it appeared)
    local t = os.clock() - (t0 or 0);
    if t < 2 then return nil; end
    local ph = (t % 11) / 1.6;
    if ph < 1 then return ph; end
    return nil;
end
-- The glass card (the minimap and the gear card): smoked black glass with rounded corners, the gold not a frame round it
-- but light inside the glass - a soft champagne haze gathered in its corners and along parts of its edges, uneven as a
-- real reflection, breathing very slowly; no gold edge, only a barely-there lip; a faint sheen on its top;
-- and now and then a tiny gold spark drifting out of its edge.   o: a (alpha), s (scale), r (corner radius), key (its sparks)
C.GLS = {};
function C.glass(dl, x0, y0, x1, y1, o)
    o = o or {};
    local a, s = o.a or 1, o.s or 1;
    if a <= 0.01 then return; end
    local GO = { 1.0, 0.82, 0.52 };                                  -- (champagne gold)
    local W, H = x1 - x0, y1 - y0;
    local r = math.min(o.r or 12 * s, W * 0.3, H * 0.3);
    local now = os.clock();
    local allc = C.rall or ImDrawFlags_RoundCornersAll or 15;
    local function g(c, al) return U4(c[1], c[2], c[3], math.max(0, math.min(1, al * a))); end
    local gt9 = tex('glass/panel.png');                              -- (the frame picture, 9-sliced: tools\yunaui-macrobar\glass_gen.py)
    if gt9 then
        local k = o.k or 0.5 * s;                                    -- (drawn at 2x: a texture pixel is half a screen pixel at scale 1)
        local E, B = 40 * k, 120 * k;                                -- (its glow margin outside the glass, its corner slice)
        local X = { x0 - E, x0 - E + B, x1 + E - B, x1 + E };
        local Yv = { y0 - E, y0 - E + B, y1 + E - B, y1 + E };
        if X[2] > X[3] then local m_ = (X[1] + X[4]) / 2; X[2], X[3] = m_, m_; end
        if Yv[2] > Yv[3] then local m_ = (Yv[1] + Yv[4]) / 2; Yv[2], Yv[3] = m_, m_; end
        local U = { 0, 120 / 320, 200 / 320, 1 };
        local col = U4(1, 1, 1, a);
        pcall(function()
            for i = 1, 3 do for j = 1, 3 do
                if X[i + 1] > X[i] and Yv[j + 1] > Yv[j] then DL.I(dl, gt9.ptr, X[i], Yv[j], X[i + 1], Yv[j + 1], U[i], U[j], U[i + 1], U[j + 1], col); end
            end end
        end);
    end
    if o.key and o.sparks == true then                               -- (tiny gold sparks drifting out of its edge: off - only when asked for)
        local st = C.GLS[o.key] or { list = {}, t = now };
        C.GLS[o.key] = st;
        local dt = math.min(0.1, now - st.t);
        st.t = now;
        if math.random() < dt * 2.6 * a then
            local per = 2 * (W + H);
            local d = math.random() * per;
            local px, py, nx, ny;
            if d < W then px, py, nx, ny = x0 + d, y0, 0, -1;
            elseif d < W + H then px, py, nx, ny = x1, y0 + (d - W), 1, 0;
            elseif d < 2 * W + H then px, py, nx, ny = x1 - (d - W - H), y1, 0, 1;
            else px, py, nx, ny = x0, y1 - (d - 2 * W - H), -1, 0; end
            st.list[#st.list + 1] = { u = (px - x0) / W, v = (py - y0) / H, nx = nx, ny = ny, t0 = now, life = 1.3 + math.random() * 1.2,
                                      sp = (8 + math.random() * 12), sz = 0.7 + math.random() * 0.8, w = math.random() * 6.28 };
        end
        for i = #st.list, 1, -1 do
            local p = st.list[i];
            local t = now - p.t0;
            if t > p.life then table.remove(st.list, i);
            else
                local q = t / p.life;
                local dd = p.sp * t * s;
                local sx = x0 + p.u * W + p.nx * dd + math.sin(t * 2.2 + p.w) * 2 * s;
                local sy = y0 + p.v * H + p.ny * dd - t * 6 * s;
                local fa = math.sin(q * math.pi) * a;
                DL.CF(dl, sx, sy, 3.2 * s * p.sz, U4(GO[1], GO[2], GO[3], 0.10 * fa), 10);
                DL.CF(dl, sx, sy, 1.1 * s * p.sz, U4(1, 0.93, 0.75, 0.75 * fa), 8);
            end
        end
    end
end
function C.rail(dl, x0, x1, y, a, s)                                -- (a fine gold line of light across a glass card, brightest in its middle)
    a = a or 1;
    local GO, GL = { 1.0, 0.77, 0.38 }, { 1.0, 0.88, 0.62 };
    local mx = (x0 + x1) / 2;
    y = math.floor(y) + 0.5;
    local g0, g1 = U4(GO[1], GO[2], GO[3], 0), U4(GO[1], GO[2], GO[3], 0.13 * a);
    DL.RFM(dl, x0, y - 2.5 * s, mx, y + 2.5 * s, g0, g1, g1, g0); DL.RFM(dl, mx, y - 2.5 * s, x1, y + 2.5 * s, g1, g0, g0, g1);
    local l0, l1 = U4(GL[1], GL[2], GL[3], 0.12 * a), U4(GL[1], GL[2], GL[3], 0.75 * a);
    DL.RFM(dl, x0, y - 0.5, mx, y + 0.5, l0, l1, l1, l0); DL.RFM(dl, mx, y - 0.5, x1, y + 0.5, l1, l0, l0, l1);
end
function C.mip(name, f)                                              -- (a card picture at about its drawn size: the game shrinks pictures without
    local suf = (f <= 0.27) and '_q' or ((f <= 0.37) and '_t' or ((f <= 0.6) and '_h' or ''));   --  smoothing, so
    return tex(name .. suf .. '.png') or tex(name .. '.png');         --  card_from_ref.py saves smoothly shrunk copies)
end
function C.breath(ph)                                                -- (the glass cards' slow glow: 0..1, a long breath with a little unevenness)
    local t = os.clock();
    return math.max(0, math.min(1, 0.5 + 0.42 * math.sin(t * 1.8 + (ph or 0)) + 0.08 * math.sin(t * 0.6 + 1.7 + (ph or 0))));   -- (~3.5 s)
end
function C.plate(dl, x0, y0, x1, y1, sl, sr, a)                      -- (a dark plate on a glass card; sl / sr: its ends' slant - more than 0 cuts
    a = a or 1;                                                      --  its top corner in, less than 0 its bottom corner)
    local p = { { x0 + math.max(sl, 0), y0 }, { x1 - math.max(sr, 0), y0 }, { x1 + math.min(sr, 0), y1 }, { x0 - math.min(sl, 0), y1 } };
    pcall(function() dl:AddConvexPolyFilled(p, U4(0.02, 0.018, 0.016, 0.38 * a)); end);
    local GO = { 1.0, 0.77, 0.38 };
    dl:AddLine(p[1], p[2], U4(GO[1], GO[2], GO[3], 0.30 * a), 1);
    if sr ~= 0 then dl:AddLine(p[2], p[3], U4(GO[1], GO[2], GO[3], 0.30 * a), 1); end
    if sl ~= 0 then dl:AddLine(p[4], p[1], U4(GO[1], GO[2], GO[3], 0.30 * a), 1); end
    dl:AddLine(p[4], p[3], U4(GO[1], GO[2], GO[3], 0.14 * a), 1);
end
-- What caused a swap (Hex link: the grid's title as it comes up): the action you just sent - a weapon skill, a spell, an
-- ability - names the swaps right after it; otherwise your status (ENGAGED, IDLE...).
function DOLL.on_out(e)                                              -- (packet_out 0x1A: what you just did)
    local d = e.data;
    local cat = d:byte(11) + d:byte(12) * 256;
    local p_ = d:byte(13) + d:byte(14) * 256;
    local rm = AshitaCore:GetResourceManager();
    local label, kind = nil, nil;
    if cat == 3 then local r = rm:GetSpellById(p_); label, kind = r and r.Name and r.Name[1], 'spell';
    elseif cat == 7 then local r = rm:GetAbilityById(p_); label, kind = r and r.Name and r.Name[1], 'ws';
    elseif cat == 9 then local r = rm:GetAbilityById(p_ + 512); label, kind = r and r.Name and r.Name[1], 'ja'; pcall(C.jav_used, p_ + 512);
    elseif cat == 16 then label, kind = 'Ranged attack', 'ws';
    elseif cat == 2 then label, kind = 'Engaged', 'state';
    elseif cat == 4 then label, kind = 'Idle', 'state'; end
    if label and label ~= '' then DOLL.cause = { t = os.clock(), label = label, kind = kind }; end
end
local function draw_strip()
    local hud_ = C.OB.hud;                                  -- (omnihud.lua: OmniUI's own gear tiles)
    if hud_.on('omni_gear') then
        if cfg.strip_show == false then return; end
        local now = os.clock();
        if now >= (DOLL.at or 0) then
            DOLL.at = now + 0.2;
            for _, slot in ipairs(DOLL.STRIP) do
                DOLL.items[slot] = { equipped(slot) };
                local id, was = DOLL.items[slot][1], DOLL.prev[slot];
                if type(was) == 'number' and id and id ~= was then DOLL.hit[slot] = now; DOLL.lit = now; end
                if id then DOLL.prev[slot] = id; end
            end
        end
        local ok_, er_ = pcall(hud_.gear, DOLL.items, DOLL.STRIP, DOLL.hit, DOLL.lit, DOLL_SLOTS);
        if not ok_ then YUI_ERRLOG('hud gear', er_); end
        return;
    end
    if (cfg.equip_look or 'wheel') ~= 'strip' then return; end
    if cfg.strip_show == false then return; end                     -- EQUIP > GEAR STRIP > Show
    local now = os.clock();
    local look = (now >= DOLL.at);
    for _, slot in ipairs(DOLL.STRIP) do
        if look then DOLL.items[slot] = { equipped(slot) }; end      -- looked up twice a second
        local id = (DOLL.items[slot] or {})[1];
        local was = DOLL.prev[slot];                                 -- a swap: item -> another item (not login / zoning)
        if type(was) == 'number' and id and id ~= was then
            DOLL.hit[slot] = now; DOLL.lit = now;
        end
        if id then DOLL.prev[slot] = id; end
    end
    if look then DOLL.at = now + (0.5); end       -- (Hex link: quick, so the swap is matched to what caused it)
    local per = math.floor(tonumber(cfg.strip_cols) or 4);   -- icons in a row: 8 (2 rows), 16 (1 row), 4 (4 rows) - Hex link always 4 x 4
    local sc = tonumber(cfg.scale) or 1;
    local S = math.floor((tonumber(cfg.strip_icon) or 26) * sc);
    local pad = math.max(2, math.floor(3 * sc));                     -- (room for the violet outline round a piece)
    local gap = math.floor(6 * sc);
    local under = cfg.strip_under or 'mp';
    local bp = (under ~= 'free' and type(YUI_EQ_BARPOS) == 'table') and YUI_EQ_BARPOS[under] or nil;
    if bp and now - (bp[4] or 0) > 1 then bp = nil; end             -- that bar isn't showing: a window of its own
    if C.sanc_on() then bp = nil; end                                -- (anchored between the chats: not under a bar)
    if bp and cfg.strip_fit ~= false then                            -- spread the row across the bar's width
        gap = math.max(math.floor(6 * sc), (bp[3] - per * S) / math.max(1, per - 1));
    end
    local rows = math.ceil(16 / per);
    if C.sanc_on() then                                              -- (anchored between the chats: the pieces a little smaller if needed, so the card is
        local th_ = tonumber(cfg.chat_h) or 260;                     --  no taller than the row)
        local fit_ = math.floor((th_ - 2 * pad - 2 * math.floor(6 * sc) - (rows - 1) * gap) / rows);
        if fit_ >= 12 and fit_ < S then S = fit_; end
    end
    local W, H = per * S + (per - 1) * gap, rows * S + (rows - 1) * gap;
    -- how bright: dimmed at rest, full when you swap gear (then it fades back) or hover it, or while EQUIP is open
    local rest = cfg.strip_swap_only and 0 or (tonumber(cfg.strip_dim) or 0.35);
    local a = rest;
    local since = now - (DOLL.lit or 0);
    local hold = 2.5;                               -- (Hex link: hidden at rest, it comes up when you change gear)
    if since < hold then a = 1; elseif since < hold + 0.8 then a = rest + (1 - rest) * (1 - (since - hold) / 0.8); end
    if DOLL.hover or DOLL.preview then a = 1; end
    if a > 0.01 and not DOLL.shown then DOLL.t0 = now; end          -- (just came up: it draws itself in)
    DOLL.shown = a > 0.01;
    if a <= 0.01 then DOLL.hover = false; return; end
    local kx, ky = 'strip_x', 'strip_y';
    local anc_ = C.sanc_on() and DOLL.coff and C.SCARD and not C.chat_strip();
    if anc_ then                                                     -- (anchored: after the chat - and the third chat joined to it - centred on the row)
        local w3 = (cfg.chat3 and cfg.chat3_link) and math.max(200, tonumber(cfg.chat3_w) or 460) or 0;
        local cx_, cy_ = tonumber(cfg.chat_x) or 20, tonumber(cfg.chat_y) or 700;
        local tw, th = tonumber(cfg.chat_w) or 620, tonumber(cfg.chat_h) or 260;
        cfg._sx = math.floor(cx_ + tw + w3 - DOLL.coff[1] + 0.5);
        cfg._sy = math.floor(cy_ + (th - (C.SCARD[4] - C.SCARD[2])) / 2 - DOLL.coff[2] + 0.5);
        kx, ky = '_sx', '_sy';
        WATCH.move = WATCH.move + 1;
    elseif bp then
        cfg._sx, cfg._sy = bp[1] - 8, bp[2] + 6 * sc;                -- (the window adds no padding: 8 px like the bars)
        kx, ky = '_sx', '_sy';
        WATCH.move = WATCH.move + 1;                                 -- follow the bar every frame
    else
        first_place('strip_x', 'strip_y', -W / 2, -330);
    end
    if kx == '_sx' then                                              -- (joined to the chat or under a bar: still kept whole on the screen - what it follows
        local SW_, SH_ = C.screen();                                 --  may sit by an edge, and a piece that follows was never kept in: off the screen, Byegawd)
        local z_ = (WATCH.size and WATCH.size['_sx']) or { W + 2 * pad + 20 * sc, H + 2 * pad + 40 * sc };   -- (its size not known yet: about the card's)
        if z_ and tonumber(cfg._sx) and tonumber(cfg._sy) and SW_ and SH_ then
            cfg._sx = math.max(0, math.min(SW_ - math.min(z_[1], SW_), cfg._sx));
            cfg._sy = math.max(0, math.min(SH_ - math.min(z_[2], SH_), cfg._sy));
        end
    end
    local open = plain_window('OmniUI Strip##yui_strip', kx, ky);
    if bp or anc_ then WATCH.move = WATCH.move - 1; cfg._sx, cfg._sy = nil, nil; end
    ;                                  -- (Hex link, on its own: in Hex link's frame, GEAR on its edge)
    ;                                                -- (the Original frame only)              -- (EQUIP > Frame > Original: the first Hex link frame, GEAR on its edge)
    local top_ = (math.floor(6 * sc) or 0);   -- (the glass card: room at its top; Vex: room for its card's edge)
    if not bp then top_ = top_ + math.floor(22 * sc); end            -- (room over the card for its anchor)
    if open then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        local wx_, wy_ = x, y;
        local G_ = 0;  -- (room round the glass card for its glow)
        x, y = x + 8 + pad + G_, y + 2 + pad + top_ + G_;
        DOLL.gf = nil;
        local gf_ = S / 90;                                          -- (the reference's gear card: an icon of S is 90 of its px)
        ;
        do local m_ = math.floor(6 * sc);
            local x0, y0, x1, y1 = x - pad - m_, y - pad - m_, x + W + pad + m_, y + H + pad + m_;
            local rr = math.floor(12 * sc);
            C.SCARD = { x0, y0, x1, y1 };                            -- (CHAT > Gear card joined to the chats: where the card is)
            local joined_ = false;
            if C.sanc_on() then
                for _, q_ in pairs(C.CPAN or {}) do
                    if now - q_[5] < 0.5 and q_[2] < y1 and q_[4] > y0 and (math.abs(q_[3] - x0) < 16 or math.abs(q_[1] - x1) < 16) then joined_ = true; end
                end
            end
            if joined_ then goto strip_card_done; end                -- (part of the chat panel: no card of its own)
            DL.RF(dl, x0, y0, x1, y1, U4(0.022, 0.051, 0.098, 0.82 * a), rr, C.rall);
            for g = 3, 1, -1 do DL.R(dl, x0 - g, y0 - g, x1 + g, y1 + g, U4(1.0, 0.50, 0.03, 0.07 * a), rr + g, C.rall, 2); end
            DL.R(dl, x0, y0, x1, y1, U4(1.0, 0.50, 0.03, 0.90 * a), rr, C.rall, math.max(1, 1.4 * sc));
            ::strip_card_done:: end
        if C.SCARD then DOLL.coff = { C.SCARD[1] - wx_, C.SCARD[2] - wy_ }; end
        local mx, my = imgui.GetMousePos();
        DOLL.hover = imgui.IsWindowHovered() or (mx >= x and mx <= x + W and my >= y and my <= y + H);
        if C.SCARD and not bp then                                   -- the anchor over the card: in the row of chats, or free
            local on_ = cfg.strip_anchor == true;
            local bs_ = math.floor(20 * sc);
            local ak = 1.4 * sc;                                     -- (a little bigger than the party's)
            local ax_, ay_ = math.floor((C.SCARD[1] + C.SCARD[3]) / 2 - bs_ / 2), math.max(wy_, math.floor(C.SCARD[2] - bs_ - 2 * sc));   -- (just over the card, in its middle)
            local hv_ = mx >= ax_ and mx <= ax_ + bs_ and my >= ay_ and my <= ay_ + bs_;
            local c_ = on_ and { 0.86, 0.58, 1.0, hv_ and 1 or 0.9 } or { 0.62, 0.60, 0.70, hv_ and 1 or 0.7 };
            local cxa, cya = ax_ + bs_ / 2, ay_ + bs_ / 2;
            if on_ then DL.L(dl, cxa - 3.6 * ak, cya, cxa + 3.6 * ak, cya, u32(c_), 1.6 * ak); end
                DL.CF(dl, cxa - 3.6 * ak, cya, 2.4 * ak, u32(c_), 12);
                DL.CF(dl, cxa + 3.6 * ak, cya, 2.4 * ak, u32(c_), 12);
            imgui.SetCursorScreenPos({ ax_, ay_ });
            if imgui.InvisibleButton('##yui_sanc', { bs_, bs_ }) then
                cfg.strip_anchor = not on_;
                if cfg.strip_anchor then                             -- (the row: chat | third chat | gear | combat log, all anchored)
                    cfg.chat_link, cfg.chat_link_v = true, false;
                    if cfg.chat3 then cfg.chat3_link = true; end
                    cw[1].relink, cw[2].relink, cw[3].relink = true, true, true;
                end
                save();
            end
            if hv_ then YUI_TIP(on_ and 'Free the gear card from the chats' or 'Anchor the gear card between the chats'); end
            imgui.SetCursorScreenPos({ wx_, wy_ });
        end
        local allc = ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15;
        for k, slot in ipairs(DOLL.STRIP) do
            local c, r = (k - 1) % per, math.floor((k - 1) / per);
            local sx, sy = x + c * (S + gap), y + r * (S + gap);
            if DOLL.gf then sx, sy = DOLL.gx + (59 + c * 116.7) * DOLL.gf - S / 2, DOLL.gy + (61 + r * 122.3) * DOLL.gf - S / 2; end   -- (in the picture's cells)
            local id, name = (DOLL.items[slot] or {})[1], (DOLL.items[slot] or {})[2];
            local cx_, cy_ = sx + S / 2, sy + S / 2;
            local ca, wave = 1, 0;                                   -- (Hex link: as it comes up, the pieces come in one after another,
            local ic = id and (YUI_EQ_ICON or item_icon)(id) or nil;
            local ht = DOLL.hit[slot];
            local t = ht and (now - ht) or nil;
            if t and t > 1.6 then DOLL.hit[slot], t = nil, nil; end
            local sfx = cfg.strip_fx or 'muzzle';
            local sw = t and DOLL.SWAP_FX[sfx] or nil;
            local function swap_clip()                               -- the swap: one of the user's clips, played once on the slot
                local fk = math.floor(t * sw.fps);
                if fk >= sw.n then return; end
                local fl = dl;                                       -- (over the others: the foreground; behind the piece: this window)
                if not sw.behind then pcall(function() fl = imgui.GetForegroundDrawList() or dl; end); end
                local hw = S * sw.size / 2;
                local hh = hw * sw.aspect;
                local ox = (sw.dx or 0) * hw * 2;
                local fa = (sw.alpha or 1) * ((fk > sw.n * 0.6) and (1 - (fk - sw.n * 0.6) / (sw.n * 0.4)) or 1);
                image(fl, tex(string.format('%s/%02d.png', sw.dir, fk)), cx_ - hw + ox, cy_ - hh, cx_ + hw + ox, cy_ + hh, { 1, 1, 1, fa });
            end
            do local hv_ = DOLL.hover and mx >= sx and mx < sx + S and my >= sy and my < sy + S;   -- under the mouse or just swapped
                if hv_ or (t and t < 1.2) then
                    local x0, y0, x1, y1 = sx - pad, sy - pad, sx + S + pad, sy + S + pad;
                    local rr = math.max(3, 5 * sc);
                    local k = hv_ and 1 or math.max(0, 1 - t / 1.2);
                    for g = 3, 1, -1 do DL.R(dl, x0 - g, y0 - g, x1 + g, y1 + g, U4(1.0, 0.50, 0.03, 0.10 * k * a), rr + g, allc, 2); end
                    DL.R(dl, x0, y0, x1, y1, U4(1.0, 0.50, 0.03, 0.95 * k * a), rr, allc, 1.5);
                end end
            if sw and sw.behind then swap_clip(); end
            if ic then
                local hv = DOLL.hover and mx >= sx and mx < sx + S and my >= sy and my < sy + S;
                local m = hv and -2 or 0;                            -- the one under the mouse grows a touch
                if t and t < 0.3 then m = m - S * 0.14 * (1 - t / 0.3); end   -- a new piece pops in, then settles
                image(dl, ic, sx + m, sy + m, sx + S - m, sy + S - m, { 1, 1, 1, a * ca });
                if DOLL.boxed(id, name) then                         -- (a piece the game boxes in its own Equipment window: a gold accent, a fine edge and its corner)
                    local ga = a * ca;                               -- (the game's own item box, in gold: square, lit top / left, shaded bottom / right)
                    local o_ = math.max(1, math.floor(1.5 * sc + 0.5));
                    local x0_, y0_, x1_, y1_ = math.floor(sx) - o_, math.floor(sy) - o_, math.floor(sx + S) + o_, math.floor(sy + S) + o_;
                    local lit_, mid_, dk_ = U4(1.00, 0.95, 0.72, 0.95 * ga), U4(0.92, 0.72, 0.30, 0.95 * ga), U4(0.55, 0.38, 0.10, 0.95 * ga);
                    local rr_ = math.max(3, 5 * sc);
                        for g = 3, 1, -1 do DL.R(dl, sx - g, sy - g, sx + S + g, sy + S + g, U4(1, 1, 1, 0.12 * ga), rr_ + g, allc, 2); end
                        DL.R(dl, sx, sy, sx + S, sy + S, U4(1, 1, 1, 1.0 * ga), rr_, allc, math.max(1.5, 1.6 * sc));
                end
            end
            local cnt_ = (DOLL.items[slot] or {})[3];
            if ic and slot == 3 and cnt_ and cnt_ > 1 then           -- (the ammo: how many are left, in its corner as the game's own Equipment window)
                local cs_ = tostring(cnt_);
                local fs_ = C.FS or 1;
                imgui.SetWindowFontScale(fs_ * math.max(0.45, math.min(1.2, S / 40)));
                local cw_, ch_ = imgui.CalcTextSize(cs_);
                cw_, ch_ = tonumber(cw_) or 0, tonumber(ch_) or 10;
                text(dl, sx + S - cw_ - 1, sy + S - ch_ + 1, cs_, { 1, 1, 1, a * ca });
                imgui.SetWindowFontScale(fs_);
            end
            if sw and not sw.behind then swap_clip(); end
            if t and sfx == 'line' then                              -- the swap, drawn like the HP / MP bars: a thin pink-to-violet
                local grow = math.min(1, t / 0.35);                  -- line runs in under the piece with the bright tip, then fades
                grow = 1 - (1 - grow) * (1 - grow);
                local f = (t < 0.9) and 1 or math.max(0, 1 - (t - 0.9) / 0.7);
                local ly, lw = sy + S + math.max(1, gap * 0.35), math.max(1.5, 2 * sc);
                local c1, c2 = { 0.95, 0.45, 0.06 }, { 1.0, 0.62, 0.18 };
                local n = 8;
                for q = 0, n - 1 do
                    local u0, u1 = q / n, (q + 1) / n;
                    if u0 >= grow then break; end
                    local u = (u0 + u1) / 2;
                    local col = { c1[1] + (c2[1] - c1[1]) * u, c1[2] + (c2[2] - c1[2]) * u, c1[3] + (c2[3] - c1[3]) * u };
                    DL.RF(dl, sx + S * u0, ly, sx + S * math.min(u1, grow), ly + lw, U4(col[1], col[2], col[3], f));
                    DL.RF(dl, sx + S * u0, ly - lw, sx + S * math.min(u1, grow), ly + lw * 2, U4(col[1], col[2], col[3], 0.18 * f));
                end
                local hx = sx + S * grow;                            -- the tip: a small white dot with a soft halo
                DL.CF(dl, hx, ly + lw / 2, lw * 2.6, U4(1, 0.85, 1, 0.22 * f), 12);
                DL.CF(dl, hx, ly + lw / 2, lw * 1.1, U4(1, 1, 1, 0.95 * f), 10);
            end
            if ic then
                local hv = DOLL.hover and mx >= sx and mx < sx + S and my >= sy and my < sy + S;
                if hv then YUI_TIP(DOLL_SLOTS[slot][1] .. ': ' .. (name or '?')); end
            else                                                     -- empty: a faint dot
                DL.CF(dl, cx_, cy_, math.max(1.5, S * 0.06), U4(1, 1, 1, 0.25 * a), 8);
            end
        end
        if DOLL.gf then imgui.Dummy({ DOLL.bw, DOLL.bh }); else imgui.Dummy({ W + 16 + pad * 2 + 4 * sc, H + 6 + pad * 2 + top_ + 12 * sc });
        end
        if bp or anc_ then imgui.End(); imgui.PopStyleVar(2); else end_plain('strip_x', 'strip_y'); end
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end

-- Cast bar: the spell (or item) you're casting, in YunaUI's font, over a living bar that fills as the cast goes;
-- it flashes and fades when the cast lands, and turns red and fades if it's interrupted
local function draw_cast()
    if not cfg.castbar then return; end
    local now = os.clock();
    local pct, alpha, label, broke = 0, 1, CAST.name, false;
    if CAST.on then
        pcall(function() pct = AshitaCore:GetMemoryManager():GetCastBar():GetPercent() or 0; end);
        if now - CAST.t0 > 30 then CAST.on = false; end             -- never left hanging
    elseif now - CAST.done < 0.6 then                               -- landed / interrupted: a short fade
        alpha = 1 - (now - CAST.done) / 0.6;
        pct = CAST.broke and pct or 1;
        broke = CAST.broke;
    elseif CAST.preview then
        pct, label = 0.5 + 0.45 * math.sin(now * 0.8), 'Cure IV';
    else
        return;
    end
    pct = math.max(0, math.min(1, pct));
    if C.OB.hud.on('omni_cast') then C.OB.hud.cast(label, pct, alpha, broke); return; end
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.cast_scale) or 1);
    local w = (tonumber(cfg.cast_w) or 300) * sc;
    local bh = math.max(2, math.floor((tonumber(cfg.cast_h) or 5) * sc));
    first_place('cast_x', 'cast_y', -w / 2, -260);
    if plain_window('OmniUI Cast##yui_cast', 'cast_x', 'cast_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        x, y = x + 8, y + 6;
        local c1 = (type(cfg.cast_c1) == 'table') and cfg.cast_c1 or { 0.55, 0.88, 1.00 };
        local c2 = (type(cfg.cast_c2) == 'table') and cfg.cast_c2 or { 0.49, 0.56, 1.00 };
        if broke then c1, c2 = { 1, 0.45, 0.45 }, { 0.85, 0.15, 0.25 }; end
        local fx = cfg.cast_fx or 'same';
        if fx == 'same' then fx = nil; end
        local pushed = sized('chat', 16 * sc);
        local lh = imgui.GetTextLineHeight();
        local tc = (type(cfg.cast_tc) == 'table') and cfg.cast_tc or { 1, 1, 1 };
        outlined(dl, x, y, label ~= '' and label or '...', { tc[1], tc[2], tc[3], alpha });
        local ps = broke and 'Interrupted' or string.format('%d%%', math.floor(pct * 100));
        local pw = imgui.CalcTextSize(ps);
        outlined(dl, x + w - pw, y, ps, broke and { 1, 0.55, 0.6, alpha } or { tc[1], tc[2], tc[3], 0.8 * alpha });
        unsized(pushed);
        local by = y + lh + 4 * sc;
        glow_bar(dl, x, by, w, bh, pct, nil, { c1[1], c1[2], c1[3] }, { c2[1], c2[2], c2[3] }, 9.1, fx);
        if alpha < 1 and not broke then                              -- the landing flash
            DL.RF(dl, x - 2, by - 2, x + w + 2, by + bh + 2, U4(1, 1, 1, 0.5 * alpha), bh);
        end
        imgui.Dummy({ w + 16, by + bh - y + 12 });
        end_plain('cast_x', 'cast_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end
return commas, outlined, first_place, GOLD, draw_exp, draw_gil, draw_bag, item_icon, DOLL, draw_doll, draw_strip, draw_cast;
