-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- windowskin.lua : the game's own windows in YunaUI's look (GENERAL > GAME MENUS > The game's other windows): Missions,
-- Quests, Equipment, Status, bags, shops, the help bar... every window the game frames.
--
-- All of them are drawn with the same few pictures: one for the background (128 x 128) and one for the frame (32 x 32). YunaUI
-- finds those in the game's memory and recolours them: dark glass, the frame in your mode's colour. Text, icons, the mouse
-- and the keys stay the game's, and nothing is done per frame. No file is touched; the pictures' own pixels are kept and put
-- back when it's turned off or YunaUI unloads.
local ffi = require('ffi');
local d3d = require('d3d8');
local bit = require('bit');
local M = { why = nil, found = {}, tex = {}, state = 'waiting for a window' };
local E = nil;
local kind_of = {};                                                  -- picture name (16 letters) -> 'back' / 'frame' / 'slot'
kind_of['menu    itemslot'] = 'slot';
local bars = 0;                                                      -- (pictures of the menus' button bars found: "menu    buttonto"...)
local quads = {};                                                    -- picture name -> the address of one of its pieces
local where = {};                                                    -- picture name -> { the table's place it was found at, what was there }
local next_at, scans, tries, hooked, getter = 0, 0, 0, false, nil;

---------------------------------------------------------------------------------------------------- reading the game's memory
local function bytes(a, n)
    if type(a) ~= 'number' or a < 0x10000 or a > 0xFFFF0000 then return nil; end
    local ok, b = pcall(vana.memory.read_bytes, a, n);
    if ok and type(b) == 'string' and #b == n then return b; end
    return nil;
end
local function at32(b, o)
    local p, q, r, s = b:byte(o + 1, o + 4);
    return p + q * 0x100 + r * 0x10000 + s * 0x1000000;
end
local function u32(a) local b = bytes(a, 4); return b and at32(b, 0) or nil; end

-- The game's table of menu pictures: its getter (cdecl: which table), found where the MP bar is drawn - push 1; call it
local function find_getter()
    if getter ~= nil then return getter or nil; end
    getter = false;
    local at = ashita.memory.find('FFXiMain.dll', 0, '6A01E8????????8B008B4C24148B542410518B889C000000528B9088010000', 0, 0);
    if at and at ~= 0 then
        local rel = u32(at + 3);
        if rel then getter = (at + 7 + rel) % 0x100000000; end
    end
    return getter or nil;
end
-- Which tables: 0 and 1, and those the game's window frame drawing asks for (push n; call the getter)
local function tables()
    local fn = find_getter();
    if not fn then return {}; end
    local want, seen = {}, {};
    local function add(n) if not seen[n] then seen[n] = true; want[#want + 1] = n; end end
    local fd = ashita.memory.find('FFXiMain.dll', 0, '83EC085355568BF1DB4424188B0633DBD1E88944240C895C2410DF6C240CD9442420D825', 0, 0);
    local code = fd and fd ~= 0 and bytes(fd, 0x400) or nil;
    if code then
        for i = 0, #code - 8 do
            if code:byte(i + 1) == 0x6A and code:byte(i + 3) == 0xE8 and (fd + i + 7 + at32(code, i + 3)) % 0x100000000 == fn and code:byte(i + 2) < 16 then add(code:byte(i + 2)); end
        end
    end
    add(1); add(0);
    local out = {};
    local call = ffi.cast('uint32_t (__cdecl*)(int)', fn);
    for _, n in ipairs(want) do
        local obj = tonumber(call(n));
        local t = obj and obj ~= 0 and u32(obj) or nil;
        if t and t ~= 0 then out[#out + 1] = t; end
    end
    return out;
end
-- One piece of each picture named in kind_of, from those tables
local function scan()
    scans = scans + 1;
    local n = 0;
    for _, t in ipairs(tables()) do
        local miss = 0;
        for i = 0, 2047 do
            local shape = u32(t + i * 4);
            if shape == nil then break; end
            local s = shape ~= 0 and bytes(shape, 0x18) or nil;
            local count = s and at32(s, 0x14) or 0;
            if count >= 1 and count <= 64 then
                miss = 0;
                local node = at32(s, 4);
                for _ = 1, count do
                    local nb = bytes(node, 0x14);
                    if not nb then break; end
                    local q = at32(nb, 0x10);
                    local name = bytes(q + 0x32, 16);
                    if name and not kind_of[name] and name:sub(1, 14) == 'menu    button' and (u32(q + 0x4C) or 0) ~= 0 then kind_of[name] = 'bar'; bars = bars + 1; end
                    if name and kind_of[name] and quads[name] == nil and (u32(q + 0x4C) or 0) ~= 0 then quads[name] = q; where[name] = { t + i * 4, shape }; n = n + 1; end
                    node = at32(nb, 0);
                end
            else
                miss = miss + 1;
                if miss > 160 then break; end
            end
        end
    end
    return n;
end
-- A piece's Direct3D texture (nil: the piece isn't that picture's any more)
local function texture_of(name)
    local q, at = quads[name], where[name];
    if not q then return nil; end
    if at and u32(at[1]) ~= at[2] then quads[name] = nil; return nil; end   -- (the game has loaded its menus again: this one is an old copy)
    if bytes(q + 0x32, 16) ~= name then quads[name] = nil; return nil; end
    local g = u32(q + 0x4C);
    if not g or g == 0 then return nil; end
    local p = u32(g + 0x40);
    if not p or p == 0 then p = u32(g + 0x44); end
    if not p or p == 0 or not bytes(u32(p) or 0, 4) then return nil; end
    return p;
end

---------------------------------------------------------------------------------------------------- which pictures they are
-- From the windows that are up, by where their pieces lie: the background is as big as its window, the frame's lie on its
-- edges (vana.gameui.window's pictures)
local function learn()
    local g = vana.gameui;
    if not (g and g.window and g.windows) then return; end
    for _, n in ipairs(g.windows() or {}) do
        local w = g.window(n);
        if w and w.drawn and not w.closing and w.w >= 64 and w.h >= 24 then
            local k, edge = math.max(0.5, tonumber(w.scale) or 1), {};
            for _, p in ipairs(w.pictures or {}) do
                local name = (p.name .. string.rep(' ', 16)):sub(1, 16);
                local l, r = math.abs(p.x - w.x) <= 3 * k, math.abs(p.x + p.w - w.x - w.w) <= 3 * k;
                local t, b = math.abs(p.y - w.y) <= 3 * k, math.abs(p.y + p.h - w.y - w.h) <= 3 * k;
                if p.w >= w.w * 0.9 and p.h >= w.h * 0.9 and p.w <= w.w * 1.1 and p.h <= w.h * 1.1 then
                    if not kind_of[name] then kind_of[name] = 'back'; end
                elseif ((l or r) and (t or b) and p.w <= 34 * k and p.h <= 34 * k) or ((l or r) and p.w <= 9 * k) or ((t or b) and p.h <= 9 * k) then
                    edge[name] = (edge[name] or 0) + 1;
                end
            end
            for name, c in pairs(edge) do if c >= 4 and not kind_of[name] then kind_of[name] = 'frame'; end end
        end
    end
end

---------------------------------------------------------------------------------------------------- recolouring
-- One colour (0..1) of a picture in YunaUI's look
local DEEP = nil;                                                    -- (OmniUI's theme: its grounds stay dark, the game's letters are white)
local function shade0(kind, r, g, b, A, op)
    local L = math.max(r, g, b);
    if kind == 'back' then                                           -- (the game shades it from top to bottom itself; the pattern only just there)
        local k = 0.85 + 0.30 * L;
        return 0.055 * k, 0.165 * k, 0.285 * k;
    elseif kind == 'bar' then return 0.24 * L, 0.31 * L, 0.42 * L;   -- (the game tints it blue, and the picked one gold: a dark bar, a gold one)
    elseif kind == 'slot' then return 0.04 + 0.16 * L, 0.10 + 0.26 * L, 0.18 + 0.36 * L; end
    local t = math.max(0, math.min(1, (L - 0.18) / 0.45));
    t = t * t * (3 - 2 * t);
    return 0.03 + (A[1] - 0.03) * t, 0.08 + (A[2] - 0.08) * t, 0.14 + (A[3] - 0.14) * t;
end
local function shade(kind, r, g, b, A, op)
    local x, y, z = shade0(kind, r, g, b, A, op);
    if not DEEP then return x, y, z; end
    if kind == 'frame' then                                          -- (from its ground to its highlight, never a colour between that means nothing)
        local t = math.max(0, math.min(1, (math.max(r, g, b) - 0.18) / 0.45));
        t = t * t * (3 - 2 * t);
        local p, q, s = DEEP(0.030, 0.080, 0.140);
        local u, v, w = DEEP(A[1], A[2], A[3]);
        return p + (u - p) * t, q + (v - q) * t, s + (w - s) * t;
    end
    return DEEP(x, y, z);
end
local function c565(c, kind, A)
    local r, g, b = shade(kind, bit.rshift(c, 11) / 31, bit.band(bit.rshift(c, 5), 63) / 63, bit.band(c, 31) / 31, A);
    return bit.bor(bit.lshift(math.floor(r * 31 + 0.5), 11), bit.lshift(math.floor(g * 63 + 0.5), 5), math.floor(b * 31 + 0.5));
end
local D1, D2, D3, D4, D5 = 827611204, 844388420, 861165636, 877942852, 894720068;
local PIX = { [23] = { 2, 11, 31, 5, 63, 0, 31 }, [24] = { 2, 10, 31, 5, 31, 0, 31 }, [25] = { 2, 10, 31, 5, 31, 0, 31 }, [26] = { 2, 8, 15, 4, 15, 0, 15 },
    [30] = { 2, 8, 15, 4, 15, 0, 15 }, [21] = { 4, 16, 255, 8, 255, 0, 255 }, [22] = { 4, 16, 255, 8, 255, 0, 255 } };
function M.recolour(data, fmt, kind, A)                              -- (a picture's bytes, its format -> the bytes recoloured; nil: a format not known)
    local n = #data;
    local buf = ffi.new('uint8_t[?]', n);
    ffi.copy(buf, data, n);
    if fmt == D1 or fmt == D2 or fmt == D3 or fmt == D4 or fmt == D5 then
        local step, off = (fmt == D1) and 8 or 16, (fmt == D1) and 0 or 8;
        for i = off, n - 8, step do
            local c = ffi.cast('uint16_t*', buf + i);
            local x = ffi.cast('int32_t*', buf + i + 4);
            local o0, o1 = c[0], c[1];
            local c0, c1 = c565(o0, kind, A), c565(o1, kind, A);
            if fmt == D1 and o0 > o1 then                            -- (four colours: the first must stay the bigger)
                if c0 == c1 then x[0] = 0;
                elseif c0 < c1 then c0, c1 = c1, c0; x[0] = bit.bxor(tonumber(x[0]), 0x55555555); end
            elseif fmt == D1 and c0 > c1 then                        -- (three and a clear one: it must not be)
                c0, c1 = c1, c0;
                local v = tonumber(x[0]);
                x[0] = bit.bxor(v, bit.band(bit.bnot(bit.rshift(v, 1)), 0x55555555));
            end
            c[0], c[1] = c0, c1;
        end
        return ffi.string(buf, n);
    end
    local P = PIX[fmt];
    if not P then return nil; end
    local p = ffi.cast((P[1] == 4) and 'int32_t*' or 'uint16_t*', buf);
    local keep = bit.bnot(bit.bor(bit.lshift(P[3], P[2]), bit.lshift(P[5], P[4]), bit.lshift(P[7], P[6])));
    for i = 0, n / P[1] - 1 do
        local v = tonumber(p[i]);
        local r, g, b = shade(kind, bit.band(bit.rshift(v, P[2]), P[3]) / P[3], bit.band(bit.rshift(v, P[4]), P[5]) / P[5], bit.band(bit.rshift(v, P[6]), P[7]) / P[7], A);
        p[i] = bit.bor(bit.band(v, keep), bit.lshift(math.floor(r * P[3] + 0.5), P[2]), bit.lshift(math.floor(g * P[5] + 0.5), P[4]), bit.lshift(math.floor(b * P[7] + 0.5), P[6]));
    end
    return ffi.string(buf, n);
end

---------------------------------------------------------------------------------------------------- the textures
local function tex_ptr(p) return ffi.cast('IDirect3DTexture8*', p); end
local function desc_of(p)
    local hr, d = tex_ptr(p):GetLevelDesc(0);
    if hr ~= 0 or d == nil then return nil; end
    return tonumber(d.Width), tonumber(d.Height), tonumber(d.Format);
end
-- Its first level read (data nil) or written
local function level(p, w, h, fmt, data)
    local dxt = fmt == D1 or fmt == D2 or fmt == D3 or fmt == D4 or fmt == D5;
    local row = dxt and (math.max(1, w / 4) * ((fmt == D1) and 8 or 16)) or (PIX[fmt] and w * PIX[fmt][1]);
    if not row then return nil; end
    local rows = dxt and math.max(1, h / 4) or h;
    local hr, lr = tex_ptr(p):LockRect(0, nil, data and 0 or 0x10);
    if hr ~= 0 or lr == nil then return nil; end
    local pitch, bits = tonumber(lr.Pitch), ffi.cast('uint8_t*', lr.pBits);
    local out = {};
    if pitch >= row then
        for y = 0, rows - 1 do
            if data then ffi.copy(bits + y * pitch, data:sub(y * row + 1, (y + 1) * row), row);
            else out[#out + 1] = ffi.string(bits + y * pitch, row); end
        end
    end
    tex_ptr(p):UnlockRect(0);
    if pitch < row then return nil; end
    return data and true or table.concat(out);
end
local function paint(name, p, kind, th)
    local T = M.tex[name];
    if T and T.p ~= p then T = nil; end                              -- (made again by the game: read afresh)
    local w, h, fmt = desc_of(p);
    if not w then return 'no size'; end
    local want = (kind == 'back') and 128 or 32;
    if (kind == 'back' or kind == 'frame') and (w ~= want or h ~= want) then return string.format('%dx%d', w, h); end
    local now = level(p, w, h, fmt);
    if not now then return 'format ' .. tostring(fmt); end
    if not T or now ~= T.mine then T = { p = p, w = w, h = h, fmt = fmt, game = now }; end
    if T.mine and T.key == th.key then return 'ok'; end
    local mine = M.recolour(T.game, fmt, kind, th.col);
    if not mine then return 'format ' .. tostring(fmt); end
    if not level(p, w, h, fmt, mine) then return 'not written'; end
    T.mine, T.key = mine, th.key;
    M.tex[name] = T;
    return 'ok';
end
local function restore()
    for name, T in pairs(M.tex) do
        pcall(function()
            local p = T.held and T.p or texture_of(name);
            if p == T.p and level(p, T.w, T.h, T.fmt) == T.mine then level(p, T.w, T.h, T.fmt, T.game); end   -- (only where ours still is)
        end);
    end
    M.tex = {};
end

---------------------------------------------------------------------------------------------------- the other way to find them
-- The tables didn't have them: they're looked for as the game draws a window, for a few seconds at most (what's 128 x 128 and
-- window-sized is the background, the 32 x 32 pieces on its edges are the frame)
local held = {};                                                     -- (their textures, kept by us: back, frame)
local boxes, hook_t = {}, 0;
local function on_draw(e)
    if not hooked or e.primitive_type ~= 5 or e.primitive_count ~= 2 or e.vertex_stream_zero_stride ~= 28 then return; end
    local v = ffi.cast('float*', e.vertex_stream_zero_data);
    local x0, y0, x1, y1 = v[0], v[1], v[0], v[1];
    for i = 1, 3 do local x, y = v[i * 7], v[i * 7 + 1]; x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y); end
    local w, h = x1 - x0, y1 - y0;
    local big = w >= 64 and h >= 24;
    if not big and (w > 34 or h > 34) and w > 9 and h > 9 then return; end
    local hr, t = d3d.get_device():GetTexture(0);
    if hr ~= 0 or t == nil then return; end
    local p = tonumber(ffi.cast('uint32_t', t));
    local keep = false;
    pcall(function()
        local tw, th = desc_of(p);
        if tw == 128 and th == 128 and big then
            if #boxes < 32 then boxes[#boxes + 1] = { x0, y0, x1, y1 }; end
            if not held.back then held.back, keep = p, true; end
        elseif tw == 32 and th == 32 and held.back and not held.frame then
            for _, b in ipairs(boxes) do
                local l, r, tp, bt = math.abs(x0 - b[1]) <= 1.5, math.abs(x1 - b[3]) <= 1.5, math.abs(y0 - b[2]) <= 1.5, math.abs(y1 - b[4]) <= 1.5;
                if x0 >= b[1] - 2.5 and x1 <= b[3] + 2.5 and y0 >= b[2] - 2.5 and y1 <= b[4] + 2.5
                   and (((l or r) and (tp or bt)) or ((tp or bt) and h <= 8) or ((l or r) and w <= 8)) then held.frame, keep = p, true; break; end
            end
        end
    end);
    if not keep then t:Release(); end
end
local function hook(on)
    if on == hooked then return; end
    hooked = on;
    if on then hook_t, M.hook_used = os.clock(), true; ashita.events.register('d3d_dpup', 'yui_winskin', on_draw);
    else pcall(ashita.events.unregister, 'd3d_dpup', 'yui_winskin'); end
end

---------------------------------------------------------------------------------------------------- is it what's on the screen?
-- Each time another window opens, for a second (every five at most): the pictures the game really draws with. One that has the very same pixels as the
-- background or the frame had is another copy of it, and is recoloured too
local copies, look, look_end, look_t = {}, nil, 0, -99;
local function on_look(e)
    if not look or look.n >= 24 or e.primitive_type ~= 5 or e.primitive_count ~= 2 or e.vertex_stream_zero_stride ~= 28 then return; end
    local hr, t = d3d.get_device():GetTexture(0);
    if hr ~= 0 or t == nil then return; end
    local p, keep = tonumber(ffi.cast('uint32_t', t)), false;
    if look.seen[p] == nil then
        look.seen[p] = true;
        pcall(function()
            for _, T in pairs(M.tex) do if T.p == p then return; end end
            local w, h = desc_of(p);
            if (w == 128 and h == 128) or (w == 32 and h == 32) then keep = true; look.n = look.n + 1; look[look.n] = p; end
        end);
    end
    if not keep then t:Release(); end
end
local function look_off(th)
    if not look then return; end
    pcall(ashita.events.unregister, 'd3d_dpup', 'yui_winlook');
    local got = look;
    look = nil;
    for i = 1, got.n do
        local p, kept = got[i], false;
        pcall(function()
            local w, h, fmt = desc_of(p);
            local data = th and #copies < 8 and w and level(p, w, h, fmt) or nil;
            if not data then return; end
            for name, T in pairs(M.tex) do
                local kind = kind_of[name] or T.kind;
                if (kind == 'back' or kind == 'frame') and T.p ~= p and T.fmt == fmt and T.game == data then
                    local key = 'copy ' .. (#copies + 1);
                    if paint(key, p, kind, th) == 'ok' then
                        M.tex[key].held, M.tex[key].kind = true, kind;
                        copies[#copies + 1] = { key = key, p = p, kind = kind };
                        kept = true;
                    end
                    return;
                end
            end
        end);
        if not kept then pcall(function() tex_ptr(p):Release(); end); end
    end
    M.looked = (M.looked or 0) + 1;
end
local function look_on(now)
    if look or hooked or now - look_t < 5 then return; end
    look, look_t, look_end = { n = 0, seen = {} }, now, now + 1;
    ashita.events.register('d3d_dpup', 'yui_winlook', on_look);
end

---------------------------------------------------------------------------------------------------- run by yunaui.lua
local was_up, look_due = false, false;
local HUD = { partywin = true, raid1 = true, raid2 = true, targetwi = true, buff = true, logwin = true, logwindo = true, casttime = true, inline = true, mcr1pall = true, mcr2pall = true, mcr1long = true, mcr2long = true, playermo = true };
local SLOTWIN = { equip = true, inventor = true, inspect = true, trade = true, delivery = true, bank = true, post1 = true, mcresed = true };
local scan_at = 0;
local function menu_up()
    for _, n in ipairs(vana.gameui.windows() or {}) do if not HUD[n] then return true; end end
    return false;
end
function M.init(env) E = env; end
function M.on() return E ~= nil and E.cfg().game_menus ~= false and E.cfg().game_windows ~= false; end
function M.tick(logged, now)                                         -- (four times a second, and only while a menu is up)
    boxes = {};
    if hooked and (now - hook_t > 5 or (held.back and held.frame)) then hook(false); end
    if now < next_at then return; end
    next_at = now + 0.25;
    if not M.on() then look_off(nil); if next(M.tex) then restore(); end return; end
    if not logged then look_off(nil); if next(M.tex) then restore(); end was_up = false; return; end   -- (the title, the character list and its questions: the game's own, untouched)
    if not (rawget(_G, 'vana') and vana.gameui and vana.gameui.windows) or not menu_up() then was_up = false; look_off(nil); return; end
    learn();
    local th = E.theme();
    th = { col = th.col, key = string.format('%.3f %.3f %.3f %s', th.col[1], th.col[2], th.col[3], OMNI_THEME and OMNI_THEME.id or 'omni') };
    DEEP = OMNI_THEME and OMNI_THEME.id ~= 'omni' and OMNI_THEME.deep or nil;
    if look and now >= look_end then look_off(th); end
    for _, c in ipairs(copies) do
        M.found[c.key] = c.kind .. ': ' .. paint(c.key, c.p, c.kind, th);
        if M.tex[c.key] then M.tex[c.key].held, M.tex[c.key].kind = true, c.kind; end
    end
    local have = { back = false, frame = false };
    local missing = false;
    local lost = false;                                              -- (one that was there and isn't: looked for at once)
    for name in pairs(where) do if quads[name] ~= nil then texture_of(name); end if quads[name] == nil then where[name] = nil; lost = true; end end
    local slots = false;                                             -- (the item squares: only looked for where a window has them)
    for _, n in ipairs(vana.gameui.windows() or {}) do if SLOTWIN[n] then slots = true; end end
    for name, kind in pairs(kind_of) do if quads[name] == nil and (kind ~= 'slot' or slots) then missing = true; end end
    if bars == 0 and scans < 30 and now - scan_at > 5 then missing = true; end
    if lost then scan_at = now; scan(); missing = false; M.again = (M.again or 0) + 1; end
    if missing and (scans < 12 or now - scan_at > (bars == 0 and scans < 30 and 5 or 15)) then scan_at = now; scan(); end
    for name, kind in pairs(kind_of) do
        local p = texture_of(name);
        if p then
            local r = paint(name, p, kind, th);
            M.found[name] = kind .. ': ' .. r;
            if r == 'ok' then have[kind] = true; end
        else M.found[name] = kind .. ': not in the tables'; end
    end
    for _, kind in ipairs({ 'back', 'frame' }) do                    -- (found the other way)
        if not have[kind] and held[kind] then
            local r = paint('held ' .. kind, held[kind], kind, th);
            if M.tex['held ' .. kind] then M.tex['held ' .. kind].held = true; end
            M.found['held ' .. kind] = r;
            if r == 'ok' then have[kind] = true; end
        end
    end
    if have.back and have.frame then M.state, tries, next_at = 'on', 0, now + 1;
        local up = {};
        for _, n in ipairs(vana.gameui.windows() or {}) do if not HUD[n] then up[#up + 1] = n; end end
        up = table.concat(up, ' ');
        if up ~= was_up then was_up, look_due = up, true; end
        if look_due then look_on(now); if look then look_due = false; end end
        if look then next_at = now + 0.25; end
    else
        tries = tries + 1;
        M.state = 'looking (' .. tries .. ')';
        if tries == 6 then hook(true); end                           -- (a second and a half of a menu up without them)
    end
end
function M.off()
    hook(false);
    look_off(nil);
    restore();
    for _, c in ipairs(copies) do pcall(function() tex_ptr(c.p):Release(); end); end
    copies = {};
    for _, k in ipairs({ 'back', 'frame' }) do if held[k] then pcall(function() tex_ptr(held[k]):Release(); end); held[k] = nil; end end
end
function M.report()
    local t = { 'windows: ' .. M.state .. (M.why and (' - ' .. M.why) or '') .. string.format(' | table getter %s, scans %d, looked for as drawn %s', getter and 'found' or 'not found', scans, tostring(M.hook_used == true)) .. string.format(', menus loaded again %d, copies %d, looks %d', M.again or 0, #copies, M.looked or 0) };
    for n, s in pairs(M.found) do t[#t + 1] = '  "' .. n .. '" ' .. s; end
    return table.concat(t, '\n');
end
return M;
