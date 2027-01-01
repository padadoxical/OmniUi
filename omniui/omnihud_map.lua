-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2027-01-01; see NOTICE and README.md
-- omnihud_map.lua : the compass and the minimap
-- A part of omnihud.lua, which runs it and hands it H (everything it makes goes there) and T (the drawing they share).
local H, T = ...;
local E, O, C, cfg, imgui, DL, U4;
T.late[#T.late + 1] = function(t) E, O, C, cfg, imgui, DL, U4 = t.E, t.O, t.C, t.cfg, t.imgui, t.DL, t.U4; end
local floor, max, min, abs = math.floor, math.max, math.min, math.abs;
local WH, GREY, SOFT, clamp, bar, shadow, two, job_icon, window, size, ground = T.WH, T.GREY, T.SOFT, T.clamp, T.bar, T.shadow, T.two, T.job_icon, T.window, T.size, T.ground;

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

