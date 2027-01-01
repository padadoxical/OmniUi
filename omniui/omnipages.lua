-- omnipages.lua : the settings' own pages, saved layouts, treasure and what you won
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, ffi, d3d, JP, cfg, WATCH, EDIT, own_file, save, msg, C, U4,
    DL, fonts, load_fonts, push_font, sized, unsized, tex, image, push_theme, NEON, NEON2, spaced,
    spaced_w, switch, row_switch, row_slider, section, accent_button, row_pick, plain_window, end_plain, JOBS, PREVIEW, member,
    buff_icon, buff_name, BUFFS, FIGHT, target_index, ALLY, cw, CHAT_COLS, clean, CHANNELS, CHATLOG, legacy,
    item_icon, ui, TIMERS = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)

local TABS = { 'GENERAL', 'TARGET', 'PARTY', 'BARS', 'CHAT', 'EQUIP', 'TIMERS', 'DAMAGE METER', 'MINIMAP', 'TREASURE POOL', 'SOUND ALERTS', 'ACTION BARS', 'BUFFS', 'CONTROLS' };
C.TABS = TABS;
pcall(os.remove, (addon.path or '') .. 'public.flag');               --  over the old folder keeps it - hid the mode switch, Hex link and the Action Bars; removed)
-- Search settings (the box at the sidebar's bottom): every setting of every tab - read once from this file, by the
-- tab it's drawn in and the section it's under. Typing lists the ones that match; a click opens its tab, scrolls to it
-- and it glows a moment (C.find_at, called by the rows, the sections and the buttons).
C.FIND = { q = { '' }, idx = nil, go = nil, go_t = 0 };
function C.find_at(id)                                               -- (the setting Search picked: scrolled to, a glow round it fading)
    local F = C.FIND;
    if F.go ~= id then return; end
    local t = os.clock() - F.go_t;
    if t > 2.5 then F.go = nil; return; end
    if t < 0.25 then pcall(imgui.SetScrollHereY, 0.3); end
    local x, y = imgui.GetCursorScreenPos();
    local h = imgui.GetFrameHeight();
    local a = (t < 1.5) and 1 or (1 - (t - 1.5));
    local A2 = NEON2;
    local dl = imgui.GetWindowDrawList();
    DL.RF(dl, x - 8 * C.ps, y - 3 * C.ps, x + C.ROW_W + 8 * C.ps, y + h + 3 * C.ps, U4(A2[1], A2[2], A2[3], 0.16 * a), 8 * C.ps);
    DL.R(dl, x - 8 * C.ps, y - 3 * C.ps, x + C.ROW_W + 8 * C.ps, y + h + 3 * C.ps, U4(A2[1], A2[2], A2[3], 0.9 * a), 8 * C.ps, C.rall, 1.5);
end
-- Layouts (GENERAL > LAYOUT): one click puts every piece of the UI in its place for your screen size.
-- Built-in: Classic (bars bottom middle, party top right, timers left), Raid (party top left, bars stacked bottom
-- middle, timers right) and Compact (everything gathered round the bars, a little below the middle).
-- My layout 1 / 2: SAVE keeps where everything is now, LOAD puts it back.
-- PARTY > TREASURE POOL: what's in the pool (from the game's memory), everyone's lots and passes (from the game's 0x0D3
-- messages), YunaUI's own pool window with Lot / Pass, and each member's lot on the party and alliance lists while an
-- item is picked - in that window (mouse over it, or a click to keep it), or with the cursor on it in the game's own pool.
C.LOOT = { pool = {}, lots = {}, first = {}, menus = {}, n = 0, t = -1, fly = {}, hold = {}, flash = {}, rowy = {}, seen = {} };
C.LOOT.MENUS = { 'loot', 'pool', 'trea', 'lotw' };                   -- (the game's own pool window: its menu name has one of these)
C.LOOT.LIFE = 300;                                                   -- (an item stays 5 minutes in the pool)
C.LOOT.FAKE = { { 4096, 'Fire Crystal' }, { 13014, 'Leaping Boots' }, { 640, 'Copper Ore' } };   -- (the preview, to place it)
function C.loot_name(id)
    C.LOOT.names = C.LOOT.names or {};
    local nm = C.LOOT.names[id];
    if nm == nil then
        nm = '';
        pcall(function() local it = AshitaCore:GetResourceManager():GetItemById(id); nm = (it and it.Name and it.Name[1]) or ''; end);
        C.LOOT.names[id] = nm;
    end
    return nm;
end
JP.loot(C);   -- [JP]
-- Your Lot / Pass, to the game
-- Before a lot / pass reaches the server (the GMs asked, 2026-11-08: log spam): never while you're dead, and never a lot
-- on a Rare item you already have (in any bag, wardrobe or Mog House storage) - the server would refuse it anyway.
C.LOOT.warned = {};
function C.loot_dead()
    local dead = false;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        if (mm:GetParty():GetMemberHP(0) or 1) == 0 then dead = true; end
        local me = mm:GetParty():GetMemberTargetIndex(0) or 0;
        if me ~= 0 then local st = mm:GetEntity():GetStatus(me) or 0; if st == 2 or st == 3 then dead = true; end end
    end);
    return dead;
end
function C.loot_have_rare(id)                                         -- (a Rare item, and one already yours: true)
    local rare = false;
    pcall(function()
        local r = AshitaCore:GetResourceManager():GetItemById(id);
        rare = r ~= nil and bit.band(tonumber(r.Flags) or 0, 0x8000) ~= 0;
    end);
    if not rare then return false; end
    local have = false;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        for c = 0, 16 do
            local max = 80;
            pcall(function() max = inv:GetContainerCountMax(c) or 80; end);
            for i = 0, max do
                local it = inv:GetContainerItem(c, i);
                if it and tonumber(it.Id) == id then have = true; return; end
            end
        end
    end);
    return have;
end
function C.loot_bag_full()                                           -- (no room left in your inventory: the server would refuse the lot)
    local full = false;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        local used, max = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0;
        full = max > 0 and used >= max;
    end);
    return full;
end
C.LOOT.out = {};                                                     -- (per slot: a lot / pass packet that went out, from anywhere: { key, t })
function C.loot_out(e)                                               -- (packet_out 0x041 / 0x042: a lot or a pass leaving this game - YunaUI's, the game
    if e.blocked then return; end                                    --  menu's or another addon's (Lootwhore): never a second one - the GMs, 2026-11-09)
    local slot = struct.unpack('B', e.data, 0x04 + 1);
    if slot == nil or slot > 9 then return; end
    local L = C.LOOT;
    pcall(C.loot_read);
    local p = L.pool and L.pool[slot];
    L.out = L.out or {};
    L.out[slot] = { key = p and p.key or nil, t = os.clock() };
end
function C.loot_ok(slot, lot)                                         -- (may this lot / pass go to the server? else a short note, once per item)
    local L = C.LOOT;
    pcall(C.loot_read);                                              -- (the pool read again this moment: an item that came and went at once - a fast
    local it = L.pool and L.pool[slot];                              --  cleave - is never lotted after it left)
    if not it then return false; end
    if it.mine ~= nil then return false; end                         -- (already lotted or passed: never twice)
    local o = L.out and L.out[slot];                                 -- (a lot / pass already left the game for this item, from anywhere: not again)
    if o and (o.key == it.key or (o.key == nil and os.clock() - o.t < 5)) then return false; end
    local key = (it and it.key or tostring(slot)) .. (lot and ':l' or ':p');
    local function note(s) if L.warned[key] == nil then L.warned[key] = true; msg(s); end end
    if C.loot_dead() then note("You can't lot or pass while you're knocked out."); return false; end
    if lot and C.loot_bag_full() then note("Not lotted: " .. C.loot_name(it.id) .. " - your inventory is full."); return false; end
    if lot and it and C.loot_have_rare(it.id) then note("Not lotted: " .. C.loot_name(it.id) .. " is Rare and you already have one."); return false; end
    return true;
end
function C.loot_act(slot, lot) if C.loot_ok(slot, lot) then C.loot_send(lot and 0x41 or 0x42, slot); end end
-- TREASURE POOL: your alts' LOT ALL / PASS ALL on your main's pool - the other games on this PC (vana.clients) whose
-- character is in your party or alliance; a click tells that game's YunaUI (vana.ipc), which lots / passes its own pool
C.ALTS = { at = -9, list = {} };
function C.loot_alts()
    local A = C.ALTS;
    if os.clock() - A.at < 2 then return A.list; end
    A.at, A.list = os.clock(), {};
    pcall(function()
        local inparty = {};
        local p = AshitaCore:GetMemoryManager():GetParty();
        for i = 1, 17 do if p:GetMemberIsActive(i) ~= 0 then inparty[(p:GetMemberName(i) or ''):lower()] = true; end end
        for _, c in ipairs(vana.clients.list() or {}) do
            if not c.self and c.name and c.name ~= '' and inparty[c.name:lower()] then A.list[#A.list + 1] = c.name; end
        end
        table.sort(A.list);
    end);
    return A.list;
end
function C.loot_alt_send(who, lot)
    local ok = false;
    pcall(function() ok = vana.ipc.send('pool ' .. (lot and 'lot' or 'pass') .. ' ' .. who); end);
    msg((ok and '' or 'Could not reach ') .. who .. (ok and (lot and ': lot all' or ': pass all') or '.'));
end
function C.loot_ipc(e)                                               -- (this game is the alt: its main asked it to lot / pass all)
    local act, who = tostring(e and e.message or ''):match('^pool (%a+) (.+)$');
    if not act then return; end
    local me = '';
    pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end);
    if who:lower() ~= me:lower() then return; end
    pcall(C.loot_read);
    local n = 0;
    for _, slot in ipairs(C.LOOT.ord or {}) do
        local it = C.LOOT.pool[slot];
        if it and it.mine == nil then C.loot_act(slot, act == 'lot'); n = n + 1; end
    end
    msg(string.format('Your main asked: %s all (%d item%s).', act, n, (n == 1) and '' or 's'));
end
pcall(function() vana.on('ipc', function(e) pcall(C.loot_ipc, e); pcall(BUFFS.on_ipc, e); end); end);
function C.loot_read()
    local L = C.LOOT;
    local pool, n = {}, 0;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        for slot = 0, 9 do
            local it = inv:GetTreasurePoolItem(slot);
            local id = it and tonumber(it.ItemId) or 0;
            if id > 0 and id ~= 65535 then
                local key = slot .. ':' .. id .. ':' .. tostring(it.DropTime or 0);
                L.first[key] = L.first[key] or os.time();            -- (when it was first seen: the 5 minutes count from there)
                local mine = tonumber(it.Lot) or 0;
                pool[slot] = { slot = slot, id = id, key = key, at = L.first[key], dt = tonumber(it.DropTime) or 0, mine = (mine >= 65535) and -1 or ((mine > 0) and mine or nil),
                               win = tonumber(it.WinningLot) or 0, winner = tostring(it.WinningEntityName or '') };
                n = n + 1;
            end
        end
    end);
    for slot, t in pairs(L.lots) do                                  -- (a slot with another item now: its old lots go)
        local p = pool[slot];
        if p and t.key == nil then t.key = p.key; elseif p and t.key ~= p.key then L.lots[slot] = nil; end
    end
    if n == 0 then L.lots = {}; L.first = {}; L.out = {}; end
    L.pool, L.n = pool, n;
    local ord = {};                                                  -- (the items in the game's own order: by slot, as its pool menu lists them)
    for slot = 0, 9 do if pool[slot] then ord[#ord + 1] = slot; end end
    L.ord = ord;
    if L.pick and pool[L.pick] == nil then L.pick = nil; end
end
-- The game's own treasure pool window, when it's the one in use: which item its cursor is on (nil if it isn't open)
function C.loot_menu()
    local L = C.LOOT;
    local obj, _, name = legacy.menu_ptrs();
    if obj == nil or name == nil or name == '' then return nil; end
    L.menus[name] = true;                                            -- (/yui lootmenu: the menus seen while something was in the pool)
    local low = name:lower();
    local hit = false;
    for _, k in ipairs(L.MENUS) do if low:find(k, 1, true) then hit = true; break; end end
    if not hit then return nil; end
    local slot = nil;
    if L.mcur and low:find('loot', 1, true) then slot = L.mcur - 1;  -- (VanaCore's menu events: the row the cursor is on, from 1 = slot 0)
    else
        if not C.readable(obj + 0x0C, 0x41) then return nil; end   -- (the menu's memory checked first: never a read of a pointer that's gone)
        local idx = (ashita.memory.read_uint8(obj + 0x4C) or 1) - 1; -- (its cursor: the row, from 1)
        pcall(function()                                             -- (a list: its own count from the top, from 0)
            local lp = ashita.memory.read_uint32(obj + 0x0C);
            if lp and lp ~= 0 and C.readable(lp + 0x30, 2) then idx = ashita.memory.read_uint16(lp + 0x30) or idx; end
        end);
        slot = idx;                                                  -- (its rows are the slots: an empty slot is an empty row)
    end
    if slot and L.pool[slot] then return slot; end
    return nil;
end
pcall(function()                                                     -- (the game's pool menu, 'loot': each move, select or open gives its row)
    vana.gameui.on('loot', '*', function(e) local r = tonumber(e.item); if r and r >= 1 and r <= 10 then C.LOOT.mcur = r; end end);
end);
function C.loot_tick()
    local L = C.LOOT;
    if os.clock() - L.t < 0.05 then return; end
    L.t = os.clock();
    C.loot_read();
    local sel = nil;
    if L.n > 0 then
        if L.hov and L.pool[L.hov] then sel = L.hov; end
        if sel == nil then local ok, s = pcall(C.loot_menu); if ok then sel = s; end end
        if sel == nil and L.pick and L.pool[L.pick] then sel = L.pick; end
    end
    L.sel = sel;
end
-- 0x0D3: a member lotted or passed (or the item went to someone)
function C.loot_packet(e)
    local L = C.LOOT;
    local d = e.data;
    local wid = struct.unpack('I4', d, 0x04 + 1);
    local eid = struct.unpack('I4', d, 0x08 + 1);
    local wlot = struct.unpack('H', d, 0x0E + 1);
    local flag = bit.band(bit.rshift(struct.unpack('H', d, 0x10 + 1), 15), 1);
    local lot = struct.unpack('h', d, 0x12 + 1);
    local slot = struct.unpack('B', d, 0x14 + 1);
    local judge = struct.unpack('B', d, 0x15 + 1);
    local wname = (d:sub(0x16 + 1, 0x16 + 16):match('^[^%z]*')) or '';
    local ename = (d:sub(0x26 + 1, 0x26 + 16):match('^[^%z]*')) or '';
    if slot == nil or slot > 9 then return; end
    if (judge or 0) >= 1 then                                        -- (it went to someone, or nobody wanted it)
        L.lots[slot] = nil;
        pcall(function()                                             -- (to you: TREASURE POOL > Item popup)
            local me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or '';
            local p = L.pool[slot];
            local gid = (p and p.id) or (L.dropid and L.dropid[slot]);   -- (not read yet: the item the drop said)
            if (wid or 0) > 0 and me ~= '' and wname == me and gid then C.got_add(gid, wlot); end
        end);
        if (wid or 0) > 0 and cfg.loot_voice ~= false then           -- (to you: the item sound - once for a burst of items)
            local me = '';
            pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end);
            if me ~= '' and wname == me and os.clock() - (L.voice_t or -99) > 2 then L.voice_t = os.clock(); C.mp3_play('item', 'loot_voice_vol'); end
        end
        return;
    end
    local cur = L.pool[slot];
    local t = L.lots[slot];
    if t == nil or (cur and t.key and t.key ~= cur.key) then t = { key = cur and cur.key or nil, by = {} }; L.lots[slot] = t; end
    if (eid or 0) > 0 and ename ~= '' then
        if flag == 1 or (lot or 0) < 0 then t.by[ename] = -1; else t.by[ename] = lot; end
    end
    if (wid or 0) > 0 and (wlot or 0) > 0 then t.win, t.wlot = wname, wlot; end
end
-- A member's lot on the picked item: a number, -1 for a pass, nil for not yet
function C.lot_of(name, slot)
    local L = C.LOOT;
    slot = slot or L.sel;
    if slot == nil or name == nil then return nil; end
    local t = L.lots[slot];
    local v = t and t.by[name];
    if v == nil then                                                 -- (yourself: the game keeps your own lot)
        local me = '';
        pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end);
        if name == me and L.pool[slot] then v = L.pool[slot].mine; end
    end
    return v;
end
function C.loot_waiting(slot)
    local out = {};
    for i = 0, 17 do
        local m = member(i);
        if m and m.name and m.inzone ~= false and C.lot_of(m.name, slot) == nil then out[#out + 1] = m.name; end
    end
    return out;
end
function C.lot_winner(slot)
    local L = C.LOOT;
    local t, p = L.lots[slot], L.pool[slot];
    if t and t.win and t.win ~= '' then return t.win, t.wlot; end
    if p and p.winner ~= '' and (p.win or 0) > 0 and p.win < 65535 then return p.winner, p.win; end
    return nil, nil;
end
-- The job tag turning over to its back (the lot) and back again: how far it has turned, eased; gives back nil when it
-- shows the job and isn't moving. The lot stays on the back while it turns back, so it never shows an empty tag.
function C.lot_flip(m, i)
    if m == nil then return nil; end
    local L = C.LOOT;
    L.fk, L.fv = L.fk or {}, L.fv or {};
    local key = m.name or ('m' .. i);
    local lv = (L.sel ~= nil) and C.lot_of(m.name) or nil;
    local wait = L.sel ~= nil and lv == nil and m.inzone ~= false;   -- (still to lot or pass: an amber "?")
    if lv ~= nil then L.fv[key] = lv; elseif wait then L.fv[key] = 'wait'; end
    local k = L.fk[key] or 0;
    local want = (lv ~= nil or wait) and 1 or 0;
    if k == 0 and want == 0 then return nil; end
    local dt = imgui.GetIO().DeltaTime or 0.016;
    k = (want > k) and math.min(1, k + dt * 3.0) or math.max(0, k - dt * 3.0);
    L.fk[key] = k;
    local e = (k < 0.5) and (2 * k * k) or (1 - ((2 - 2 * k) ^ 2) / 2);
    local val = L.fv[key] or -1;
    local back = e > 0.5;
    if val == 'wait' then
        local q = 0.80 + 0.20 * math.sin(os.clock() * 3 + i);
        return { w = math.max(0.04, math.abs(math.cos(math.pi * e))), back = back, text = '?', fill = { 1.0 * q, 0.66 * q, 0.26 * q },
                 ink = { 0.22, 0.12, 0.02 }, glow = 0 };
    end
    local wn = L.sel and C.lot_winner(L.sel) or nil;
    local win = back and val >= 0 and wn ~= nil and wn == m.name;
    return { w = math.max(0.04, math.abs(math.cos(math.pi * e))), back = back, text = (val < 0) and '--' or tostring(val),
             fill = win and { 1.0, 0.80, 0.34 } or ((val < 0) and { 0.22, 0.21, 0.27 } or { 0.93, 0.91, 0.98 }),
             ink = win and { 0.30, 0.18, 0.02 } or ((val < 0) and { 0.70, 0.68, 0.78 } or { 0.061, 0.141, 0.269 }),
             glow = win and (0.5 + 0.5 * math.sin(os.clock() * 4)) or 0 };
end
-- Under a member's name, when they're in another zone: where they are (PARTY > Zone of members elsewhere)
function C.zone_name(id)
    C.ZN = C.ZN or {};
    if C.ZN[id] == nil then
        local nm = '';
        pcall(function() nm = AshitaCore:GetResourceManager():GetString('zones.names', id) or ''; end);
        C.ZN[id] = nm;
    end
    return C.ZN[id];
end
-- YunaUI's treasure pool, in the party list's look: each item a slanted card - its icon in a dark block, its name in
-- spaced capitals, a thin glowing time bar, who is winning and the time left - with slanted LOT / PASS tags at its right.
-- The cards slide in from the left; an item that drops pops out of the monster and glides in first.
function C.lw_bez(P, t)
    local u = 1 - t;
    local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t;
    return a * P[1][1] + b * P[2][1] + c * P[3][1] + d * P[4][1], a * P[1][2] + b * P[2][2] + c * P[3][2] + d * P[4][2];
end
function C.loot_send(pid, slot)
    pcall(function() AshitaCore:GetPacketManager():AddOutgoingPacket(pid, { pid, 0x04, 0x00, 0x00, slot, 0x00, 0x00, 0x00 }); end);
end
-- 0x0D2: an item fell in the pool - from which monster (0x12: its index; 0x08: its id) - so it can fly from where it died
function C.loot_drop(e)
    local d = e.data;
    local sid = struct.unpack('I4', d, 0x08 + 1) or 0;
    local id = struct.unpack('H', d, 0x10 + 1) or 0;
    local idx = struct.unpack('H', d, 0x12 + 1) or 0;
    local slot = struct.unpack('B', d, 0x14 + 1);
    local old = struct.unpack('B', d, 0x15 + 1) or 0;                -- (already there when you came in: no flight)
    if slot ~= nil and slot <= 9 and id > 0 and id ~= 65535 then     -- (kept: the item in that slot, for WON when it goes to you before the pool is read -
        C.LOOT.dropid = C.LOOT.dropid or {};                         --  a solo drop: "it fell" and "it's yours" come together. The chat's line was the
        C.LOOT.dropid[slot] = id;                                    --  only other sign, and it is English only - Shomachan's Japanese game never had WON)
    end
    if slot == nil or slot > 9 or id == 0 or old ~= 0 then return; end
    if idx == 0 and sid > 0 then idx = bit.band(sid, 0xFFF); end
    do return; end                                                   -- (the coin flying from the monster into the pool: removed - the item just slides into the pool)
    C.loot_fly(slot, id, idx);
end
function C.loot_fly(slot, id, idx)
    local L = C.LOOT;
    local w = nil;
    pcall(function()
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        local ap = (idx and idx > 0) and ent:GetActorPointer(idx) or nil;
        local ahead = false;
        if ap == nil or ap == 0 then                                 -- (no monster: from just in front of you)
            ap = ent:GetActorPointer(AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0);
            ahead = true;
        end
        if ap and ap ~= 0 then
            w = { ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C) };
            if ahead then w[1] = w[1] + 2.5; end
        end
    end);
    local t0 = math.max(os.clock(), (L.fly_last or 0) + 0.22);       -- (several at once: one after another)
    L.fly_last = t0;
    L.fly[#L.fly + 1] = { t0 = t0, slot = slot, id = id, w = w };
    L.hold[slot] = t0 + C.LOOT.FLY;
end
C.LOOT.FLY = 1.0;
-- The flights: from the monster's place on screen, curving into the line on the pool's left side, the item's icon at its head
function C.loot_flights(fg, sc)
    local L = C.LOOT;
    local now = os.clock();
    local keep = {};
    local W, H = C.screen();
    for _, f in ipairs(L.fly) do
        local t = (now - f.t0) / L.FLY;
        if t < 1.05 then keep[#keep + 1] = f; end
        if t >= 0 and t < 1.05 then
            local sx, sy = nil, nil;
            if f.w then pcall(function() sx, sy = C.w2s(f.w[1], f.w[3] - 1.0, f.w[2]); end); end
            if sx == nil then sx, sy = W * 0.5, H * 0.62; end
            local win = L.win or { tonumber(cfg.loot_x) or 100, tonumber(cfg.loot_y) or 100, 360 * sc, 200 * sc };
            local tx, ty = win[1] + 2 * sc, L.rowy[f.slot] or (win[2] + win[4] * 0.5);
            if L.chest_to then tx, ty = L.chest_to[1], L.chest_to[2]; end   -- (the chest shut: into it)
            local P = { { sx, sy }, { sx + (tx - sx) * 0.25, sy - 140 * sc }, { tx - 160 * sc, ty - 30 * sc }, { tx + 30 * sc, ty } };
            if t < 1 then
                local pop = math.min(1, t / 0.18);                   -- (the pop: out of the monster, a touch past full size)
                local grow = (pop < 1) and (1 - (1 - pop) ^ 3) * 1.15 or (1 + 0.15 * math.max(0, 1 - (t - 0.18) / 0.15));
                local tt = math.max(0, (t - 0.12) / 0.88);           -- (the toss: up and over, into its place)
                local e = tt * tt * (3 - 2 * tt);
                local hx, hy = C.lw_bez(P, e);
                local spin = math.cos(e * math.pi * 6);              -- (three turns: it narrows to its edge and opens again)
                local wk = math.max(0.06, math.abs(spin));
                local R = 17 * sc * grow * math.max(0.3, math.min(3, tonumber(cfg.loot_coin_scale) or 1));   -- (PARTY > TREASURE POOL > Drop coin size)
                local ga = (t < 0.85) and 1 or math.max(0, 1 - (t - 0.85) / 0.15);
                local function ell(cx_, cy_, rx, ry)                  -- (an ellipse, as points: a coin seen turning)
                    local pts = {};
                    for k = 0, 27 do local an = k / 28 * math.pi * 2; pts[#pts + 1] = { cx_ + math.cos(an) * rx, cy_ + math.sin(an) * ry }; end
                    return pts;
                end
                DL.CF(fg, hx, hy, R * 1.25, U4(1.0, 0.82, 0.40, 0.06 * ga), 24);   -- (a faint warm halo, hugging it)
                local side = (1 - wk) * 3.5 * sc * ((spin < 0) and -1 or 1);   -- (its thickness, showing as it turns)
                ALLY.poly(fg, ell(hx + side, hy, R * wk, R), U4(0.66, 0.42, 0.10, ga));
                ALLY.poly(fg, ell(hx, hy, R * wk, R), U4(1.0, 0.84, 0.38, ga));   -- its bright rim
                ALLY.poly(fg, ell(hx, hy, R * 0.82 * wk, R * 0.82), U4(0.70, 0.46, 0.12, ga));   -- its face, a deeper gold
                local ic = YUI_EQ_ICON and YUI_EQ_ICON(f.id) or nil;  -- the item on its face (mirrored on the back)
                if ic and wk > 0.22 then
                    local iw, ih = R * 1.08 * wk / 2, R * 1.08 / 2;
                    pcall(function() DL.I(fg, ic.ptr, hx - iw, hy - ih, hx + iw, hy + ih, (spin < 0) and 1 or 0, 0, (spin < 0) and 0 or 1, 1, U4(1, 1, 1, ga)); end);
                end
                DL.CF(fg, hx - R * 0.45 * wk, hy - R * 0.55, math.max(1, R * 0.10), U4(1, 1, 0.92, 0.75 * ga * wk), 10);   -- (a glint on its rim)
                local tw = 0.5 + 0.5 * math.sin(now * 14 + f.slot * 2.1);   -- a small sparkle by it, twinkling
                local sx_, sy_ = hx + R * 0.95, hy - R * 0.95;
                local sr = (3 + 4 * tw) * sc;
                local sq = sr * 0.22;
                ALLY.poly(fg, { { sx_, sy_ - sr }, { sx_ + sq, sy_ }, { sx_, sy_ + sr }, { sx_ - sq, sy_ } }, U4(1, 0.95, 0.75, ga));
                ALLY.poly(fg, { { sx_ - sr, sy_ }, { sx_, sy_ - sq }, { sx_ + sr, sy_ }, { sx_, sy_ + sq } }, U4(1, 0.95, 0.75, ga));
            elseif not f.done then
                f.done = true;
                L.flash[f.slot] = now;                               -- (it arrived: the line on the left lights up, the row slides out)
                if L.chest_to then C.CHEST.shake = now; end          -- (into the shut chest: it gives a little jump)
            end
        end
    end
    L.fly = keep;
end
-- TREASURE POOL > Chest: when something drops, a small chest at the party list's top left instead of the whole list -
-- glowing, the number of items on it, a jump when another lands in it. A click: the lid opens in a burst of light and
-- the list comes out; its MINIMISE (or a click on the chest) sends it back in. Its pictures: images/panel/chest_*.png
-- (Vex mode purple, Hex link gold - made from Yunas' own art).
C.CHEST = { open = false, t = -9, shake = -9, n = 0, a = 0 };
function C.loot_win()
    C.loot_tick();
    local L = C.LOOT;
    local now = os.clock();
    local fg = nil;
    pcall(function() fg = imgui.GetForegroundDrawList(); end);
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.loot_scale) or 1);
    if fg and #L.fly > 0 then pcall(C.loot_flights, fg, sc); end
    L.hov = nil; return;                 -- (the items between the chest and the list)
end
-- TREASURE POOL > Item popup: an item that goes to you (a drop, or the pool won) pops up as a card in the pool's style - WON
-- in YunaUI's font in the slanted dark block with the bright stripe, its name beside it. Gold in Hex link, pink to violet in
-- Vex mode. Newest on top; each slides in, its edge flashing, stays a few seconds and fades. Its own window: Edit Mode places it.
C.GOT = { list = {} };
function C.got_add(id, lot)
    if (id or 0) <= 0 or cfg.loot_got == false then return; end
    local G = C.GOT;
    local now = os.clock();                                          -- (the pool's packet and the chat's line both tell it: once)
    G.seen = G.seen or {};
    if now - (G.seen[id] or -99) < 3 then return; end
    G.seen[id] = now;
    table.insert(G.list, 1, { id = id, lot = lot, t0 = os.clock() });
    while #G.list > 5 do table.remove(G.list); end
end
function C.inv_packet(e)                                             -- (0x0DC: someone invites you to their party or alliance)
    if cfg.party_invite == false then return; end
    local name = (e.data:sub(0x0C + 1, 0x0C + 16):match('^[^%z]*')) or '';
    if name == '' then name = 'Someone'; end
    pcall(C.afk_alert, 'invite', name);                              -- (the AFK screen: a card for it)
    local G = C.GOT;
    for i = #G.list, 1, -1 do if G.list[i].inv then table.remove(G.list, i); end end   -- (a new invite replaces an old one)
    table.insert(G.list, 1, { inv = true, label = 'INVITE', text = name .. '   /join to accept', t0 = os.clock(), life = 12 });
    if cfg.invite_snd ~= false then pcall(C.snd_play, 'invite', 'invite_vol'); end   -- (SOUND ALERTS > Party invite)
    pcall(C.inv_flash);
end
function C.trade_packet(e)                                           -- (0x021: someone wants to trade with you - their id, then their index)
    local idx = struct.unpack('H', e.data, 0x08 + 1);
    C.TRD = { idx = idx, t = os.clock() };
    if cfg.trade_alert == false then return; end
    local name = '';
    pcall(function() name = AshitaCore:GetMemoryManager():GetEntity():GetName(idx) or ''; end);
    if name == '' then name = 'Someone'; end
    local G = C.GOT;
    for i = #G.list, 1, -1 do if G.list[i].trade then table.remove(G.list, i); end end   -- (a new request replaces an old one)
    table.insert(G.list, 1, { trade = true, label = 'TRADE', text = name .. '   wants to trade with you', t0 = os.clock(), life = 60 });
    pcall(C.inv_flash);
end
function C.trade_answer(yes)                                         -- (the trade card's Accept / Decline: the game's own accept / cancel of a request)
    pcall(function() AshitaCore:GetPacketManager():AddOutgoingPacket(0x33, { 0x33, 0x06, 0x00, 0x00, yes and 0x00 or 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00 }); end);
    pcall(C.trade_close);
end
function C.trade_close()                                             -- (0x022: the trade opened, ended or was cancelled - its card goes)
    C.TRD = nil;
    local G = C.GOT;
    for _, it in ipairs(G.list) do if it.trade and os.clock() - it.t0 < (it.life or 60) then it.life = os.clock() - it.t0; end end
end
function C.inv_close()                                               -- (you joined, or the invite's gone: its card goes)
    local G = C.GOT;
    for _, it in ipairs(G.list) do if it.inv and os.clock() - it.t0 < (it.life or 12) then it.life = os.clock() - it.t0; end end
end
pcall(ffi.cdef, [[
    typedef struct { uint32_t cbSize; void* hwnd; uint32_t dwFlags; uint32_t uCount; uint32_t dwTimeout; } YUI_FLASHWINFO;
    int __stdcall FlashWindowEx(YUI_FLASHWINFO* pfwi);
    void* __stdcall FindWindowExA(void* parent, void* after, const char* cls, const char* name);
]]);
function C.inv_flash()                                               -- (in another window: the game's taskbar button flashes until you come back)
    if C.mb_focused and C.mb_focused() then return; end
    local u = C.MB.user32 or ffi.load('user32');
    local h = C.MB.hwnd;
    if h == nil then                                                 -- (this game's window - with two games open, not the other one's)
        local me, pid, w = ffi.C.GetCurrentProcessId(), ffi.new('uint32_t[1]'), nil;
        for _ = 1, 16 do
            w = u.FindWindowExA(nil, w, 'FFXiClass', nil);
            if w == nil then break; end
            u.GetWindowThreadProcessId(w, pid);
            if pid[0] == me then h = w; break; end
        end
    end
    if h == nil then return; end
    local fi = ffi.new('YUI_FLASHWINFO');
    fi.cbSize, fi.hwnd, fi.dwFlags, fi.uCount, fi.dwTimeout = ffi.sizeof('YUI_FLASHWINFO'), h, 0x3 + 0xC, 0, 0;   -- (FLASHW_ALL | FLASHW_TIMERNOFG)
    u.FlashWindowEx(fi);
end
function C.got_chat(s)                                               -- ("Yunas obtains a crab shell.": solo, the pool hands it over before
    if cfg.loot_got == false or not s:find('obtain', 1, true) then return; end   --  YunaUI sees it there - the chat's line is the sure sign)
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or '';
    if me == '' then return; end
    local rm = AshitaCore:GetResourceManager();
    for line in (s .. '\n'):gmatch('([^\n\7]*)[\n\7]') do
        local sl = line:gsub('[%c]', ''):gsub('^%[[^%]]*%]%s*', '');
        local who, what = sl:match('^(.-) obtains? (.-)%.$');
        if who == me and what then
            what = what:gsub('^an? ', ''):gsub('^the ', ''):gsub('^%d+ ', '');
            local it = rm:GetItemByName(what, 0) or rm:GetItemByName((what:gsub('e?s$', '')), 0);
            if it and (it.Id or 0) > 0 then C.got_add(it.Id); end
        end
    end
end
function C.got_win(...) return C.OB.hud.got(ui.open and ui.tab == 10); end   -- (omnihud.lua: OmniUI's own card)
local LAYOUT = {
    KEYS = { 'target', 'sub', 'enemy', 'party', 'alliance', 'ally2', 'chat', 'chat2', 'chat3', 'exp', 'gil', 'bag', 'cast', 'timer', 'pet', 'doll', 'map', 'bigmap', 'loot' },
    GUESS = { loot = { 350, 270 }, target = { 540, 60 }, sub = { 320, 50 }, enemy = { 230, 220 }, party = { 340, 300 }, alliance = { 260, 170 },
              ally2 = { 260, 170 }, exp = { 540, 40 }, gil = { 170, 26 }, bag = { 320, 26 }, cast = { 320, 44 },
              timer = { 290, 230 }, pet = { 290, 180 }, doll = { 300, 420 } },
    FULL = { party = true, alliance = true, ally2 = true, enemy = true, timer = true, pet = true },   -- (lists that grow)
};
function LAYOUT.size(k)
    if k == 'chat' then return tonumber(cfg.chat_w) or 620, tonumber(cfg.chat_h) or 260; end
    if k == 'chat2' then return tonumber(cfg.chat2_w) or 520, tonumber(cfg.chat2_h) or 260; end
    if k == 'chat3' then return tonumber(cfg.chat3_w) or 460, tonumber(cfg.chat3_h) or 260; end
    if k == 'dps' then                                               -- the Damage Meter: its own window (dps.lua), at its size
        local ds = YUI_DPS and YUI_DPS.get and YUI_DPS.get() or nil;
        local z = ((ds and tonumber(ds.size)) or 100) / 100;
        return math.floor(404 * z), math.floor(((ds and tonumber(ds.h)) or 300) * z);
    end
    if k == 'fan' then                                               -- the skillchain fan in a window of its own (TARGET > Anywhere)
        local fsc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.target_scale) or 1) * FIGHT.fsc();
        return FIGHT.fan_size(fsc);
    end
    local sc = tonumber(cfg.scale) or 1;
    local m = WATCH.size and WATCH.size[k .. '_x'];
    if k == 'loot' then                                              -- (the pool: as it shows with four items)
        local ls = sc * (tonumber(cfg.loot_scale) or 1);
        if m and m[1] > 4 then return m[1], math.max(m[2], 270 * ls); end
        return 350 * ls, 270 * ls;
    end
    if k == 'map' and not (m and m[1] > 4) then                      -- (not shown yet: the map's own size and its title)
        local M = (tonumber(cfg.map_size) or 220) * sc;
        return M + 8, M + 40;
    end
    local g = LAYOUT.GUESS[k] or { 300, 100 };
    local gh = g[2] * sc * ((k == 'party') and (tonumber(cfg.party_scale) or 1) or 1);
    if m and m[1] > 4 and m[2] > 4 then                              -- (measured while it was on screen)
        if LAYOUT.FULL[k] then return m[1], math.max(m[2], gh); end  -- (a list measured short - solo, one enemy: room for a full one)
        return m[1], m[2];
    end
    return g[1] * sc, gh;
end
-- Put piece k so its own (ax, ay) corner sits at the screen's (ax, ay) point, moved by (ox, oy)
function LAYOUT.at(out, k, ax, ay, ox, oy)
    local W, H = LAYOUT.W, LAYOUT.H;
    local w, h = LAYOUT.size(k);
    LAYOUT.xy(out, k, W * ax - w * ax + (ox or 0), H * ay - h * ay + (oy or 0));
end
function LAYOUT.xy(out, k, x, y)
    if k == 'dps' then out._dps = { math.floor(x), math.floor(y) }; return; end   -- (the meter is placed through dps.lua)
    if LAYOUT.auto and LAYOUT.auto[k] then return; end               -- (alliances anchored to the party: they follow it)
    out[k .. '_x'], out[k .. '_y'] = math.floor(x), math.floor(y);
end
-- Pieces in a column from (x, y0) down to ybot, each under the one before (and under anything already there); one that
-- doesn't fit starts the next column beside it, toward the middle. side 1: x is the left edge; -1: x is the right edge
function LAYOUT.on(k)
    if k == 'doll' then return (cfg.equip_look or 'wheel') == 'doll'; end
    if k == 'map' then return cfg.minimap ~= false; end
    if k == 'loot' then return cfg.loot_win ~= false; end
    if k == 'timer' then return cfg.timers ~= false; end
    if k == 'alliance' or k == 'ally2' then return cfg.alliance ~= false; end
    if k == 'party' then return cfg.party ~= false; end
    return true;
end
function LAYOUT.apply(o, eq, dps)
    for k, v in pairs(o) do cfg[k] = v; end
    ALLY.py_set, cfg.party_bot = nil, nil;                           -- (PARTY > Grow upward: its bottom taken again where the layout puts it)
    WATCH.move = 3;                                                  -- every window jumps to its new place
    save();
    if eq and next(eq) and YUI_EQ_APPLY then pcall(YUI_EQ_APPLY, eq); end
    if dps and dps[3] and YUI_DPS and YUI_DPS.get then              -- (a layout of yours: the meter's size and rows too)
        pcall(function()
            local ds = YUI_DPS.get();
            ds.size = tonumber(dps[3]) or ds.size;
            if dps[4] then ds.h = tonumber(dps[4]) or ds.h; end
        end);
    end
    if dps and YUI_DPS and YUI_DPS.place then pcall(YUI_DPS.place, dps[1], dps[2]); end
end
-- What MY LAYOUTS keep besides the places: every size, length and thickness (and, since 1.1.33, every other setting too - see save_mine)
LAYOUT.SIZES = { 'scale', 'target_scale', 'target_name_scale', 'target_w', 'target_bar_h', 'fan_scale', 'fan_hub', 'mb_scale', 'mbar_scale', 'ecast_scale',
    'ecast_font', 'target_buff_scale', 'sub_scale', 'sub_w', 'enemy_scale', 'enemy_w', 'party_scale', 'icon_scale', 'ally1_scale',
    'ally1_icon', 'ally2_scale', 'ally2_icon', 'buff_scale', 'party_buff_scale', 'party_timer_scale', 'party_bar_h', 'party_vgap', 'ally_gap', 'card_h', 'card_w', 'party_tp_text', 'party_dist_text', 'party_dist_x', 'timers_text', 'timers_mob_scale', 'timers_mob_text', 'timers_mob_w', 'timers_mob_h', 'exp_scale', 'exp_w', 'cast_scale',
    'cast_w', 'cast_h', 'pet_scale', 'pet_w', 'gb_scale', 'gil_scale', 'exp_text', 'chat_size', 'chat_gap', 'timers_scale', 'timers_w', 'timers_h', 'strip_icon' };
LAYOUT.EQ_SIZES = { 'sb_scale', 'sb_thick', 'sb_hp_size', 'sb_hp_len', 'sb_mp_thick', 'sb_mp_size', 'sb_mp_len', 'sb_tp_size', 'sb_tp_len' };
-- GENERAL > MY LAYOUTS: five slots, each with a name you type (kept in cfg.layout_names; the layouts in cfg.layouts)
LAYOUT.bufs = {};
function LAYOUT.name(n)
    local t = cfg.layout_names;
    local v = (type(t) == 'table') and t[n] or nil;
    return (type(v) == 'string' and v ~= '') and v or nil;
end
function LAYOUT.mine_rows()
    local ps = C.ps;
    local bw = math.floor(64 * ps);
    for n = 1, 5 do
        local b = LAYOUT.bufs[n];
        if b == nil then b = { LAYOUT.name(n) or '' }; LAYOUT.bufs[n] = b; end
        local has = type(cfg.layouts) == 'table' and type(cfg.layouts['mine' .. n]) == 'table';
        imgui.PushItemWidth(C.ROW_W - 2 * bw - 16);
        imgui.InputText('##yui_lname' .. n, b, 32);
        imgui.PopItemWidth();
        if imgui.IsItemDeactivated() then                            -- (its name, kept when you leave the box)
            local names = {};
            for k = 1, 5 do names[k] = LAYOUT.name(k) or ''; end
            names[n] = tostring(b[1] or '');
            cfg.layout_names = names;
            save();
        end
        if (b[1] or '') == '' and not imgui.IsItemActive() then     -- (an empty box: a faint placeholder)
            local mx, my = imgui.GetItemRectMin();
            pcall(function() imgui.GetWindowDrawList():AddText({ mx + 8 * ps, my + 4 * ps }, U4(1, 1, 1, 0.30), 'Layout ' .. n .. (has and ' (saved)' or '')); end);
        end
        imgui.SameLine(0, 8);
        if accent_button('SAVE##yui_lsave' .. n, { bw, 0 }, true, true) then LAYOUT.save_mine(n); end
        imgui.SameLine(0, 8);
        if accent_button('LOAD##yui_lload' .. n, { bw, 0 }, true, true) and has then LAYOUT.load_mine(n); end
    end
end
function LAYOUT.capture()                                            -- where everything is now, and every size
    local o, eq = {}, {};
    for _, k in ipairs(LAYOUT.KEYS) do o[k .. '_x'], o[k .. '_y'] = tonumber(cfg[k .. '_x']), tonumber(cfg[k .. '_y']); end
    for _, k in ipairs({ 'chat_w', 'chat_h', 'chat2_w', 'chat2_h', 'chat3_w', 'chat3_h' }) do o[k] = tonumber(cfg[k]); end   -- (the chats' sizes too)
    local ec = YUI_EQ_GET and YUI_EQ_GET() or nil;
    if ec then
        for _, k in ipairs({ 'hpbar_x', 'hpbar_y', 'mpbar_x', 'mpbar_y', 'tpbar_x', 'tpbar_y' }) do eq[k] = tonumber(ec[k]); end
        eq.sb_anchor = ec.sb_anchor;                                 -- (true / false: not a number)
        for _, k in ipairs(LAYOUT.EQ_SIZES) do eq[k] = tonumber(ec[k]); end   -- your HP / MP / TP bars' sizes
    end
    for _, k in ipairs(LAYOUT.SIZES) do o[k] = tonumber(cfg[k]); end   -- every size, length and thickness
    local ds = YUI_DPS and YUI_DPS.get and YUI_DPS.get() or nil;
    return { o = o, eq = eq, dps = ds and { tonumber(ds.x), tonumber(ds.y), tonumber(ds.size), tonumber(ds.h) } or nil };
end
function LAYOUT.save_mine(n)
    local t = LAYOUT.capture();
    t.link = false;                                -- (the mode it was saved in: loading it goes back to that mode)
    local all = {};                                                  -- (and every other setting as it is now: looks, colours, on / off - loading it brings back exactly this)
    for k, v in pairs(cfg) do
        if type(k) == 'string' and not LAYOUT.SKIP[k] and not LAYOUT.NOKEEP[k] then all[k] = LAYOUT.plain(v); end
    end
    t.all = all;
    local all = {};
    if type(cfg.layouts) == 'table' then for k, v in pairs(cfg.layouts) do all[k] = v; end end
    all['mine' .. n] = t;
    cfg.layouts = all;
    save();
    LAYOUT.msg = 'Saved: ' .. (LAYOUT.name(n) or ('Layout ' .. n)) .. '.';
end
function LAYOUT.load_mine(n)
    local t = type(cfg.layouts) == 'table' and cfg.layouts['mine' .. n] or nil;
    if type(t) ~= 'table' then LAYOUT.msg = (LAYOUT.name(n) or ('Layout ' .. n)) .. ' is empty: SAVE it first.'; return; end
    local o = {};
    for k, v in pairs(t.o or {}) do o[k] = v; end
    local eq = {};
    for k, v in pairs(t.eq or {}) do eq[k] = v; end
    if type(t.all) == 'table' then                                   -- (every setting as it was saved: looks, colours, on / off - a layout saved before this keeps only places and sizes)
        for k, v in pairs(t.all) do
            if type(k) == 'string' and not LAYOUT.SKIP[k] and not LAYOUT.NOKEEP[k] then cfg[k] = LAYOUT.plain(v); end
        end
    end
    LAYOUT.apply(o, eq, (type(t.dps) == 'table' and t.dps[1]) and t.dps or nil);
    LAYOUT.msg = 'Loaded: ' .. (LAYOUT.name(n) or ('Layout ' .. n)) .. '.';
end

-- GENERAL > SHARE MY UI: your whole UI as one code to send to someone - every setting you changed (not the defaults),
-- every place, your HP / MP / TP bars and the Damage Meter. Places are kept with your screen's size, so on another
-- screen everything lands in the same spot. Importing keeps what you had first (UNDO puts it back).
LAYOUT.SKIP = { gfx_asked = true, cm_v1 = true, setup_done = true, welcomed = true, mode_v1 = true, mode_v2 = true, mode_v3 = true, md_backup = true, g_backup = true, g_dps0 = true, layouts = true,
    layout_names = true, share_backup = true, locked = true };
LAYOUT.NOKEEP = { chat_want = true, undo = true, undo_stack = true, ms_norm = true, ms_hex = true, ms_soul = true, ws_prev = true };                  -- (MY LAYOUTS: not kept in a layout)
C.LAYOUT = LAYOUT;                                                   -- (for testing from the console)
function LAYOUT.plain(v, d)                                          -- (a copy with only numbers, strings, booleans and tables of them)
    d = d or 0;
    local tv = type(v);
    if tv == 'number' or tv == 'string' or tv == 'boolean' then return v; end
    if tv ~= 'table' or d > 6 then return nil; end
    local o = {};
    for k, x in pairs(v) do
        if type(k) == 'number' or type(k) == 'string' then o[k] = LAYOUT.plain(x, d + 1); end
    end
    return o;
end

----------------------------------------------------------------------------------------------------
-- The settings panel's frame: a sidebar (your logo in violet-white, YUNA UI, the tabs) on the left, the settings in
-- two columns (split at the section nearest half way, measured the frame before), - and X at the top right.
-- Minimised, it's just the logo at the top of the screen: click it to open the panel again (drag it to move it).
----------------------------------------------------------------------------------------------------
local PANEL = { h = {}, col = 1 };
C.PANEL = PANEL;                                                     -- (for the code above it: CONTROLS' navigation)
function PANEL.split()
    if PANEL.col ~= 1 or (PANEL.split_at or 0) <= 0 then return; end
    local _, cy = imgui.GetCursorScreenPos();
    if cy - PANEL.top < PANEL.split_at then return; end
    PANEL.col, PANEL.h1, PANEL.bot1 = 2, cy - PANEL.top, cy;
    imgui.PopTextWrapPos();
    imgui.Indent(PANEL.ind2);
    imgui.SetCursorScreenPos({ PANEL.cx2, PANEL.top });
    imgui.PushTextWrapPos(imgui.GetCursorPosX() + C.ROW_W);
end
-- The two modes (the switch at the top of the panel, and the first-run chooser): Normal - YunaUI's own look; Hex link -
-- the target bar over the target's head with a line to it, hexagon bars, the skillchain banner at the top
C.MODEKEYS = { 'target_scale', 'target_name_scale', 'target_w', 'target_bar_h', 'target_buff_scale', 'sub_w',
               'head_bars', 'head_bars_scale', 'head_bars_y', 'head_nums', 'target_x', 'target_y' };
function C.modekeys()                                                -- (the sizes, the target bar's place and its pieces' places)
    local K = {};
    for _, k in ipairs(C.MODEKEYS) do K[#K + 1] = k; end
    for _, pc in ipairs(FIGHT.PIECES or {}) do K[#K + 1] = pc[1] .. '_dx'; K[#K + 1] = pc[1] .. '_dy'; end
    return K;
end
C.MODE_STAY = { win_x = true, md_x = true, modesw_x = true };       -- (the panel, the chooser and the switch itself: where they are)
function C.modesave(link)                                            -- (this mode's sizes and its whole layout, kept: cfg.ms_hex / cfg.ms_norm)
    local t = {};
    for _, k in ipairs(C.modekeys()) do t[k] = cfg[k]; end
    local pos = {};                                                  -- (every window's place: any key_x with its key_y, the pieces' _dx / _dy)
    for k, v in pairs(cfg) do
        if type(k) == 'string' and type(v) == 'number' and (k:match('_x$') or k:match('_dx$')) and not C.MODE_STAY[k] then
            local ky = k:gsub('x$', 'y');
            if type(cfg[ky]) == 'number' then pos[k], pos[ky] = v, cfg[ky]; end
        end
    end
    for _, k in ipairs({ 'chat_w', 'chat_h', 'chat2_w', 'chat2_h', 'chat3_w', 'chat3_h' }) do pos[k] = tonumber(cfg[k]); end   -- (the chats' sizes, dragged too)
    t.pos = pos;
    local ec = YUI_EQ_GET and YUI_EQ_GET() or nil;                   -- (your HP / MP / TP bars)
    if ec then
        t.eq = {};
        for _, k in ipairs({ 'hpbar_x', 'hpbar_y', 'mpbar_x', 'mpbar_y', 'tpbar_x', 'tpbar_y' }) do t.eq[k] = tonumber(ec[k]); end
        t.eq.sb_anchor = ec.sb_anchor;
    end
    local ds = YUI_DPS and YUI_DPS.get and YUI_DPS.get() or nil;     -- (the Damage Meter)
    if ds and tonumber(ds.x) and tonumber(ds.y) then t.dps = { tonumber(ds.x), tonumber(ds.y) }; end
    cfg[link and 'ms_hex' or 'ms_norm'] = t;
end
function C.modeload(link)                                            -- (that mode's, if it has some kept; true: its target bar place too)
    local t = cfg[link and 'ms_hex' or 'ms_norm'];
    if type(t) ~= 'table' then return false; end
    for _, k in ipairs(C.modekeys()) do if t[k] ~= nil then cfg[k] = t[k]; end end
    if type(t.pos) == 'table' then                                   -- (its whole layout back - kept since the per-mode layouts)
        for k, v in pairs(t.pos) do if type(v) == 'number' and not C.MODE_STAY[k] then cfg[k] = v; end end
        ALLY.py_set, cfg.party_bot = nil, nil;                       -- (PARTY > Grow upward: its bottom taken again where it lands)
        WATCH.move = 3;                                              -- (every window to its place now)
        if type(t.eq) == 'table' and next(t.eq) and YUI_EQ_APPLY then pcall(YUI_EQ_APPLY, t.eq); end
        if type(t.dps) == 'table' and t.dps[1] and YUI_DPS and YUI_DPS.place then pcall(YUI_DPS.place, t.dps[1], t.dps[2]); end
    end
    return t.target_x ~= nil and t.target_y ~= nil;
end
function C.setmode(link)
    ;
    local placed = false;
    if false ~= link then C.modesave(false); placed = C.modeload(link); end   -- (each mode with its own sizes and target bar place)
    if link then
        cfg.std_fx = cfg.target_fx;
        cfg.target_fx = 'link';
    else
        cfg.target_fx = (cfg.std_fx and cfg.std_fx ~= 'link') and cfg.std_fx or 'blade';
    end
    save();
end
C.GOLDH, C.GOLDH2 = { 1.0, 0.76, 0.34 }, { 1.0, 0.90, 0.62 };   -- (Hex link's gold: C fields, for code above PANEL)
PANEL.GOLD, PANEL.GOLD2 = C.GOLDH, C.GOLDH2;
function PANEL.card(dl, x1, y1, x2, y2, hero, hov)                   -- (a card: darker glass; hero - the tab's first - filled with the panel's colour;
    local ps = C.ps;                                                 --  hov: the mouse over it - its edge lights up)
    local a_, b_ = U4(0.050, 0.150, 0.245, 0.90), U4(0.028, 0.072, 0.145, 0.90);
    DL.RFM(dl, x1, y1, x2, y2, a_, a_, b_, b_);
    DL.R(dl, x1, y1, x2, y2, U4(0, 0, 0, 1), 0, 0, 1);
    DL.R(dl, x1 + 1, y1 + 1, x2 - 1, y2 - 1, hov and U4(1, 0.55, 0.12, 0.45) or U4(0.188, 0.45, 0.60, 0.30), 0, 0, 1);
end
-- The body's cards: section() closes the one before (its height kept for the next frame) and draws the new one's card
-- behind it, the size it was last frame - so the card is there before what's on it is drawn
C.CARDH, C.CARDCOL = {}, {};
function C.card_close(y)
    local K = C.CARDS;
    if not (K and K.key) then return; end
    local ps = C.ps;
    if not y then local _, y_ = imgui.GetCursorScreenPos(); y = y_; end
    local h = y - K.y0 + 6 * ps;
    C.CARDH[K.key] = h;
    K.cb[K.col] = K.y0 - (K.off or 0) + h + K.gap;                   -- (where the next one in this column goes: as if this one had landed)
    if K.hints then                                                  -- (the card's notes: an i in its corner, the notes when the mouse is over it)
        local dl = imgui.GetWindowDrawList();
        local sz = math.floor(16 * ps);
        local ix, iy = K.cx1 + K.cw - K.pad - sz, K.y0 + 13 * ps;
        local mx, my = imgui.GetMousePos();
        local over = mx >= ix - 3 and mx <= ix + sz + 3 and my >= iy - 3 and my <= iy + sz + 3;
        image(dl, C.tex_at('panel/info.png', sz), ix, iy, ix + sz, iy + sz, { 1, 1, 1, over and 0.95 or 0.45 });
        if over then YUI_TIP(table.concat(K.hints, '\n\n')); end
    end
    K.key, K.hints = nil, nil;
end
function C.card_next(text)
    local K = C.CARDS;
    local _, y = imgui.GetCursorScreenPos();
    C.card_close(y);
    if not K.cb then K.cb = { y, y }; end                            -- (the first card: both columns start here)
    local key = tostring(K.tab) .. ':' .. tostring(text);
    local h = C.CARDH[key] or 0;
    local col = (K.cb[2] < K.cb[1] - 1) and 2 or 1;                  -- (the shorter column - but a card keeps the column it had unless
    local was = C.CARDCOL[key];                                      --  the other is much shorter: two cards the same height swapped every frame)
    if was and math.abs(K.cb[1] - K.cb[2]) < 60 * C.ps then col = was; end
    C.CARDCOL[key] = col;
    local off = 0;                                                   -- (a new tab: the cards slide up into place, one after another)
    do
        local age = os.clock() - (C.CARD_T0 or -9) - K.n * 0.035;
        if age < 0.30 then local e = math.max(0, age) / 0.30; off = (1 - (1 - (1 - e) ^ 3)) * 16 * C.ps; end
    end
    local y0 = K.cb[col] + off;
    local want = (col - 1) * (K.cw + K.gap);                         -- (the indent moved to that column)
    if want > K.ind then imgui.Indent(want - K.ind); elseif want < K.ind then imgui.Unindent(K.ind - want); end
    K.ind = want;
    C.ROW_W = K.colw; YUI_ROW_W = C.ROW_W;
    imgui.PopTextWrapPos();
    local x1 = K.x1 + want;
    imgui.SetCursorScreenPos({ x1 + K.pad, y0 });
    imgui.PushTextWrapPos(imgui.GetCursorPosX() + C.ROW_W);
    K.n = K.n + 1;
    K.key, K.y0, K.col, K.cx1, K.hints, K.off = key, y0, col, x1, nil, off;
    if h > 0 then
        local mx, my = imgui.GetMousePos();
        local hov = mx >= x1 and mx <= x1 + K.cw and my >= y0 and my <= y0 + h and imgui.IsWindowHovered();
        PANEL.card(imgui.GetWindowDrawList(), x1, y0, x1 + K.cw, y0 + h, K.n == 1, hov);
    end
end
function C.cards_end(bx)                                             -- (the body's end: back to one column, under the longer one)
    C.host_back();
    local K = C.CARDS;
    if not K then return; end
    C.card_close();
    if K.cb then
        if K.ind > 0 then imgui.Unindent(K.ind); K.ind = 0; end
        C.ROW_W = K.full; YUI_ROW_W = C.ROW_W;
        imgui.PopTextWrapPos();
        imgui.SetCursorScreenPos({ bx + K.pad, math.max(K.cb[1], K.cb[2]) });
        imgui.PushTextWrapPos(imgui.GetCursorPosX() + C.ROW_W);
    end
    C.CARDS = nil;
end
PANEL.KOFI = '';
function PANEL.pick(k)                                               -- (a tab chosen: its cards slide in, a soft sound)
    if (ui.tab or 1) ~= k then
        ui.tab = k;
        C.CARD_T0 = os.clock();
        if cfg.panel_sound ~= false then pcall(C.snd_play, 'panel_tab', 'panel_sound_vol'); end
    end
    C.FIND.q[1] = '';
end
-- CONTROLS > Open / close the panel: the names of keys and buttons, the rows to pick them, and the listening
C.DIK_NAME = { [0x01] = 'Esc', [0x0E] = 'Backspace', [0x0F] = 'Tab', [0x1C] = 'Enter', [0x39] = 'Space', [0x29] = '`', [0x0C] = '-', [0x0D] = '=',
    [0x1A] = '[', [0x1B] = ']', [0x2B] = '\\', [0x27] = ';', [0x28] = "'", [0x33] = ',', [0x34] = '.', [0x35] = '/', [0xD2] = 'Insert', [0xD3] = 'Delete',
    [0xC7] = 'Home', [0xCF] = 'End', [0xC9] = 'Page Up', [0xD1] = 'Page Down', [0xC5] = 'Pause', [0x46] = 'Scroll Lock', [0xC8] = 'Up', [0xD0] = 'Down',
    [0xCB] = 'Left', [0xCD] = 'Right', [0x37] = 'Num *', [0x4A] = 'Num -', [0x4E] = 'Num +', [0xB5] = 'Num /', [0x9C] = 'Num Enter', [0x53] = 'Num .',
    [0x52] = 'Num 0', [0x4F] = 'Num 1', [0x50] = 'Num 2', [0x51] = 'Num 3', [0x4B] = 'Num 4', [0x4C] = 'Num 5', [0x4D] = 'Num 6', [0x47] = 'Num 7', [0x48] = 'Num 8', [0x49] = 'Num 9' };
do
    local rows = { { 0x10, 'QWERTYUIOP' }, { 0x1E, 'ASDFGHJKL' }, { 0x2C, 'ZXCVBNM' } };
    for _, r in ipairs(rows) do for i = 1, #r[2] do C.DIK_NAME[r[1] + i - 1] = r[2]:sub(i, i); end end
    for i = 1, 9 do C.DIK_NAME[0x01 + i] = tostring(i); end
    C.DIK_NAME[0x0B] = '0';
    for i = 1, 10 do C.DIK_NAME[0x3A + i] = 'F' .. i; end
    C.DIK_NAME[0x57], C.DIK_NAME[0x58] = 'F11', 'F12';
end
C.XPAD_NAME = { [0] = 'D-pad up', [1] = 'D-pad down', [2] = 'D-pad left', [3] = 'D-pad right', [4] = 'Start', [5] = 'Back', [6] = 'Left stick',
    [7] = 'Right stick', [8] = 'LB', [9] = 'RB', [12] = 'A', [13] = 'B', [14] = 'X', [15] = 'Y' };
function C.bind_name(kind)
    if kind == 'kb' then
        local K = cfg.panel_kb;
        if type(K) ~= 'table' or not K.dik then return nil; end
        local t = {};
        if K.ctrl then t[#t + 1] = 'Ctrl'; end
        if K.alt then t[#t + 1] = 'Alt'; end
        if K.shift then t[#t + 1] = 'Shift'; end
        t[#t + 1] = C.DIK_NAME[K.dik] or string.format('Key %02X', K.dik);
        return table.concat(t, ' + ');
    end
    local P = cfg[C.BIND_KEY[kind] or 'panel_pad'];
    if type(P) ~= 'table' or #P == 0 then return nil; end
    local t = {};
    for _, id in ipairs(P) do
        local k_, n_ = id:sub(1, 1), tonumber(id:sub(2)) or 0;
        t[#t + 1] = (k_ == 'x') and (C.XPAD_NAME[n_] or ('Button ' .. n_)) or ('Button ' .. (n_ - 47));
    end
    return table.concat(t, ' + ');
end
C.BIND_KEY = { pad = 'panel_pad', tprev = 'panel_tabprev', tnext = 'panel_tabnext' };   -- (each controller pick's setting: none by default -
C.BIND_LABEL = { kb = 'Keyboard', pad = 'Controller', tprev = 'Tab before', tnext = 'Tab after' };   --  LB / RB are many players' macro buttons)
function C.bind_row(kind)                                            -- (Keyboard / Controller / Tab before / after: what it is now, CHANGE (then press it), CLEAR)
    local B, ps = C.BIND, C.ps;
    if B.listen and os.clock() - (B.listen_t or 0) > 10 then B.listen = nil; end   -- (nothing pressed: given up)
    local x0 = imgui.GetCursorPosX();
    imgui.AlignTextToFramePadding();
    imgui.TextColored(C.text, C.BIND_LABEL[kind] or kind);
    local cw_, clw_ = math.floor(76 * ps), math.floor(64 * ps);
    imgui.SameLine(x0 + C.ROW_W - cw_ - clw_ - 6 * ps);
    if accent_button('CHANGE##yui_bind' .. kind, { cw_, 0 }, true, true) then B.listen, B.listen_t, B.got, B.held = kind, os.clock(), nil, {}; end
    imgui.SameLine(0, 6 * ps);
    if accent_button('CLEAR##yui_bclr' .. kind, { clw_, 0 }, true, true) then
        if kind == 'kb' then cfg.panel_kb = nil; else cfg[C.BIND_KEY[kind]] = nil; end
        save();
    end
    local listening = B.listen == kind;                              -- (the line under it: the key or button - or "press it now")
    local txt = listening and ((kind == 'kb') and 'Press a key... (Esc: cancel)' or ((kind == 'pad') and 'Press a button, or two together...' or 'Press a button...')) or (C.bind_name(kind) or 'Not set');
    local x, y = imgui.GetCursorScreenPos();
    local h = imgui.GetFrameHeight();
    local dl = imgui.GetWindowDrawList();
    local A = NEON2;
    local pu = 0.5 + 0.5 * math.sin(os.clock() * 5);
    DL.RF(dl, x, y, x + C.ROW_W, y + h, listening and U4(A[1], A[2], A[3], 0.10 + 0.10 * pu) or U4(1, 1, 1, 0.05), h / 2);
    DL.R(dl, x, y, x + C.ROW_W, y + h, listening and U4(A[1], A[2], A[3], 0.9) or U4(1, 1, 1, 0.12), h / 2, C.rall, 1);
    local tw, th = imgui.CalcTextSize(txt);
    DL.T(dl, x + (C.ROW_W - tw) / 2, y + (h - th) / 2, listening and U4(A[1], A[2], A[3], 1) or U4(1, 1, 1, C.bind_name(kind) and 0.95 or 0.45), txt);
    imgui.Dummy({ C.ROW_W, h });
end
function C.bind_key(k, down)                                         -- (each key: picked while listening, or the one that opens the panel; true = the game doesn't get it)
    local B = C.BIND;
    local MOD = { [0x1D] = 1, [0x9D] = 1, [0x2A] = 1, [0x36] = 1, [0x38] = 1, [0xB8] = 1 };
    if B.listen == 'kb' then
        if MOD[k] then return false; end                             -- (Ctrl / Alt / Shift alone: waiting for the key with them)
        if not down then return true; end
        if k == 0x01 then B.listen = nil; return true; end
        local io_ = imgui.GetIO();
        cfg.panel_kb = { dik = k, ctrl = io_.KeyCtrl and true or nil, alt = io_.KeyAlt and true or nil, shift = io_.KeyShift and true or nil };
        save();
        B.listen, B.kheld = nil, k;
        return true;
    end
    local K = cfg.panel_kb;
    if type(K) ~= 'table' or K.dik ~= k then return false; end
    if not down then
        if B.kheld == k then B.kheld = nil; return true; end
        return false;
    end
    if B.kheld == k then return true; end                            -- (held: once)
    local io_ = imgui.GetIO();
    if (K.ctrl == true) ~= (io_.KeyCtrl == true) or (K.alt == true) ~= (io_.KeyAlt == true) or (K.shift == true) ~= (io_.KeyShift == true) then return false; end
    if C.mb_typing() then return false; end                          -- (typing in the chat: it's a letter)
    B.kheld = k;
    C.panel_toggle(false);
    return true;
end
function C.pad_event(kind, b, st)                                    -- (each controller button: picked while listening, the open / close combo, the panel's own; true = the game doesn't get it)
    local B, N = C.BIND, C.NAV;
    if kind == 'd' and b == 32 then                                  -- (a PlayStation-style D-pad: an angle)
        if not C.nav_on() then return false; end
        local dir = (st == 0 and 'up') or (st == 18000 and 'down') or (st == 27000 and 'left') or (st == 9000 and 'right') or nil;
        N.last = N.last or {};
        if dir then
            if (not N.held or N.held.w ~= dir) and os.clock() - (N.last[dir] or -9) > 0.15 then N.last[dir] = os.clock(); C.nav_press(dir); end
        else C.nav_release(); end
        return true;
    end
    if kind == 'd' and b < 48 then return false; end                 -- (a stick: not a button)
    local down = (kind == 'x') and (st ~= 0) or (st >= 128);
    local id = kind .. b;
    if B.listen and B.listen ~= 'kb' then                            -- (picking: every button held together - one for a tab button - kept as you let go)
        if down then
            B.held[id] = true;
            B.got = B.got or {};
            local have = false;
            for _, v in ipairs(B.got) do if v == id then have = true; end end
            if not have and #B.got < ((B.listen == 'pad') and 2 or 1) then B.got[#B.got + 1] = id; end
        else
            B.held[id] = nil;
            if B.got and next(B.held) == nil then cfg[C.BIND_KEY[B.listen]] = B.got; save(); B.listen, B.pfired = nil, false; end   -- (all let go: the next press of it opens the panel)
        end
        return true;
    end
    C.PADHELD = C.PADHELD or {};
    local was_ = C.PADHELD[id] == true;
    C.PADHELD[id] = down or nil;
    local P = cfg.panel_pad;
    if type(P) == 'table' and #P > 0 then                            -- (the open / close combo: all of it held)
        local inP, all = false, true;
        for _, v in ipairs(P) do if v == id then inP = true; end if not C.PADHELD[v] then all = false; end end
        if inP then
            if down and all and not B.pfired then B.pfired = true; C.panel_toggle(true); return true; end
            if not down and not all then local any = false; for _, v in ipairs(P) do if C.PADHELD[v] then any = true; end end if not any then B.pfired = false; end end
            if B.pfired then return true; end
        end
    end
    if C.nav_on() then                                               -- (the panel open: the D-pad, confirm, cancel and the shoulders are its)
        local PB = C.padbtn();
        local w;
        if kind == 'x' then
            w = ({ [0] = 'up', [1] = 'down', [2] = 'left', [3] = 'right' })[b];
            if b == PB.x_ok then w = 'ok'; elseif b == PB.x_back then w = 'back'; end
        else
            if b == PB.d_ok then w = 'ok'; elseif b == PB.d_back then w = 'back'; end
        end
        if not w and C.pad_ours() then                               -- (L1 / R1: OmniUI's pages)
            if (kind == 'x' and b == 8) or (kind == 'd' and b == 52) then w = 'lb'; elseif (kind == 'x' and b == 9) or (kind == 'd' and b == 53) then w = 'rb'; end
        end
        if not w then                                                -- (the tab buttons you picked, if any)
            if id == (cfg.panel_tabprev or {})[1] then w = 'lb'; elseif id == (cfg.panel_tabnext or {})[1] then w = 'rb'; end
        end
        if w then                                                    -- (once per press: a button held reports again, and a pad seen both as
            if down then                                             --  DirectInput and XInput (DS4Windows, Steam) sends each press twice)
                local N = C.NAV;
                N.last = N.last or {};
                if not was_ and os.clock() - (N.last[w] or -9) > 0.15 then N.last[w] = os.clock(); C.nav_press(w); end
            else
                C.nav_release(w);
            end
            return true;
        end
    end
    return false;
end
function C.ms_hex(dl, cx, cy, r, a, t, sc)                          -- (Hex link: the user's picture - two star orbs in a gold ring, crescent blades)
    local half = r * 1.00;                                           -- (its picture fills its square: the same height as Vex mode's ring, inside the box)
    local im = C.mip('hexlink_icon', half * 2 / 512);
    if not im then return; end
    local an = math.sin(t * 0.9) * 0.10;                             -- (it sways a little, to and fro)
    local ca, sa = math.cos(an), math.sin(an);
    local function P(px, py) return cx + (px * ca - py * sa) * half, cy + (px * sa + py * ca) * half; end
    pcall(function()
        local x1, y1 = P(-1, -1); local x2, y2 = P(1, -1); local x3, y3 = P(1, 1); local x4, y4 = P(-1, 1);
        dl:AddImageQuad(im.ptr, { x1, y1 }, { x2, y2 }, { x3, y3 }, { x4, y4 }, { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, U4(1, 1, 1, a));
    end);
    for i, st in ipairs({ { -0.38, -0.205, { 0.55, 0.75, 1.00 }, 0.0 }, { 0.45, 0.30, { 0.78, 0.55, 1.00 }, 2.1 } }) do
        local px, py = P(st[1], st[2]);                              -- (its two stars twinkle, each in its own time)
        local tw = math.max(0, math.sin(t * 1.7 + st[4])) ^ 2;
        local c = st[3];
        DL.CF(dl, px, py, half * 0.16 * (0.6 + 0.4 * tw), U4(c[1], c[2], c[3], 0.30 * a * tw), 16);
        local L, w = half * (0.10 + 0.14 * tw), 0.9 * sc;
        local c1 = U4(1, 1, 1, a * (0.35 + 0.65 * tw));
        DL.TF(dl, px - L, py, px, py - w, px + L, py, c1); DL.TF(dl, px - L, py, px + L, py, px, py + w, c1);
        DL.TF(dl, px, py - L, px + w, py, px, py + L, c1); DL.TF(dl, px, py - L, px, py + L, px - w, py, c1);
    end
end
function C.modesw()
    return;
end
local function draw_window(host)                                     -- (host: omnihud.lua's /omni window: { x, y, w, h, tab, id, ps, show, only, drop })
    C.sound_rows = function()                                        -- (SOUND ALERTS: every sound YunaUI plays, by what it's for)
        local function vol(id, label, key, prevkey, play, mx)        -- (a volume slider; letting go plays the sound at its new volume; up to 2x - an MP3 1.5x, its loudest)
            if cfg[key] == nil then cfg[key] = 0.6; end                  -- (never set: the 0.6 it plays at, not 0)
            row_slider(id, label, key, 0.0, mx or 2.0, 0.05, '%.2fx', nil, function() C.SND.bufs = {}; C.SND[prevkey] = os.clock(); save(); end);
            if C.SND[prevkey] and os.clock() - C.SND[prevkey] > 0.35 then C.SND[prevkey] = nil; pcall(play); end
        end
        section('YOUR TP');
        if cfg.tp_vex_snd == nil then cfg.tp_vex_snd = true; end
            row_switch('##yui_tpvs', 'TP sound', 'tp_vex_snd', 'A soft chime as your TP reaches 1000, 2000 and 3000 - a step higher each time, so you can hear how much TP you have.');
            if cfg.tp_vex_snd ~= false then vol('##yui_tpvv', 'TP sound volume', 'tp_vex_vol', 'prevv', function() C.snd_play('tp_vex3', 'tp_vex_vol'); end); end
        section('YOU');
        if cfg.stun_snd == nil then cfg.stun_snd = true; end
        row_switch('##yui_stuns', "You're stunned", 'stun_snd', 'A voice says "You\'re stunned" the moment Stun lands on you.');
        if cfg.stun_snd ~= false then vol('##yui_stunv', 'Stun voice volume', 'stun_vol', 'prevst', function() C.snd_play('stunned', 'stun_vol'); end); end
        section('PARTY');
        if cfg.invite_snd == nil then cfg.invite_snd = true; end
        row_switch('##yui_pinvs', 'Party invite', 'invite_snd', 'A short sound when someone invites you to a party or alliance (with the invite card - PARTY > Party invite alert).');
        if cfg.invite_snd ~= false then vol('##yui_pinvv', 'Party invite volume', 'invite_vol', 'previ', function() C.snd_play('invite', 'invite_vol'); end); end
        section('TREASURE POOL');
        row_switch('##yui_lootv', 'Item won', 'loot_voice', 'A short sound when an item from the treasure pool goes to you.');
        section('ACTION BARS');
            row_switch('##yui_mbsn', 'Scroll sound', 'mb_sound', 'A short tick each time the pick moves on the action bar.');
            if cfg.mb_sound ~= false then vol('##yui_mbsv', 'Scroll sound volume', 'mb_snd_vol', 'prevs', function() C.mp3_play('mb_scroll', 'mb_snd_vol'); end, 1.5); end
            row_switch('##yui_mbvo', 'Voice when an ability is ready', 'mb_voice', 'When a job ability you used comes off a recast of 30 s or more, a soft voice says it - "Berserk up".');
            if cfg.mb_voice ~= false then vol('##yui_mbvv', 'Voice volume', 'mb_voice_vol', 'prevj', function() C.jav_say(551); end, 1.5); end
        imgui.TextColored(C.muted, 'Every sound OmniUI plays is here. Moving a volume slider plays the sound at its new volume.');
    end
    if not host then return; end                                     -- (it has no window of its own any more)
    C.ps = host.ps or math.max(0.7, math.min(1.8, tonumber(cfg.panel_scale) or 1));   -- GENERAL > Settings panel size
    local ps = C.ps;
    local SW = math.floor(80 * ps);                                  -- the icon rail
    local PAD, GAP = math.floor(14 * ps), math.floor(12 * ps);       -- the cards: two columns
    local COLW = math.floor((host.w - GAP - 16 * ps) / 2) - PAD * 2;
    local CARDW = COLW + PAD * 2;
    C.ROW_W = CARDW * 2 + GAP - PAD * 2;                               -- (the whole width, until the first card - then a card's)
    YUI_ROW_W = C.ROW_W;                                               -- (the EQUIP tab's own rows, in equip.lua)
    local MARGIN = 2 + PAD;
    local CW = CARDW * 2 + GAP + 4;
    local WIN_W = SW + CW + math.floor(40 * ps);
    local ds = imgui.GetIO().DisplaySize;
    local WIN_H = math.floor(math.min(((ds and ds.y) or 1080) - 40, 820 * ps));
    do                                                               -- (as tall as this tab needs - what it took last time - never shorter than the rail)
        local bh = PANEL.bh and PANEL.bh[(ui.tab or 1)];
        local want = WIN_H;
        if bh then want = math.max(math.min(WIN_H, 640 * ps), math.min(WIN_H, (PANEL.toff or 130 * ps) + bh + 24 * ps)); end
        local dt = math.min(0.1, tonumber(imgui.GetIO().DeltaTime) or 0.016);
        PANEL.wh = PANEL.wh and (PANEL.wh + (want - PANEL.wh) * math.min(1, dt * 12)) or want;
        if math.abs(PANEL.wh - want) < 0.5 then PANEL.wh = want; end
        WIN_H = math.floor(PANEL.wh);
    end
    -- minimising / opening: the panel fades into the icon (or out of it) with the chosen look (GENERAL > Minimise animation)
    local palpha = 1;
    ;
    local nc, nv = push_theme();
    imgui.PushStyleVar(ImGuiStyleVar_Alpha, math.max(0.01, palpha));
    nv = nv + 1;
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    nv = nv + 2;
    local flags = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse);
    local pushed = push_font(fonts.chat or fonts.main, 15 * C.ps);  -- (a step under the card titles' weight: room round every row)
    local open = { true };
    YUI_PANEL_TIP = true;                                            -- (the panel's tooltips in its own look)
    C.HOSTS = host;
    do
        if os.clock() - (PANEL.was_open or -9) > 0.5 then C.CARD_T0 = os.clock(); end   -- (opened: the cards slide in)
        PANEL.was_open = os.clock();
        local dl = imgui.GetWindowDrawList();
        local pf = fonts.chat or fonts.main;
        C.wfs = 1;                                                   -- older ImGui can't size a font: scale the window's text
        if pf == nil or not YUI_NEWFONT(pf) then C.wfs = C.ps; imgui.SetWindowFontScale(C.wfs); end
        JP.panel_wfs(C, pf, cfg);   -- [JP]
        local wx, wy = imgui.GetWindowPos();
        if (ui.tab or 1) > #TABS then ui.tab = 1; end                -- (the old HEX LINK tab's number)
        local tab, cx, ctop, ch = host.tab, host.x, host.y, host.h;
        C.FIND.q[1] = '';
        imgui.SetCursorScreenPos({ cx, ctop });
        imgui.BeginChild('##yui_body' .. host.id, { host.w, ch }, false);
        if C.wfs ~= 1 then imgui.SetWindowFontScale(C.wfs); end
        do
            local bx_ = imgui.GetWindowPos();
            C.CARDS = { x1 = bx_ + 2, cw = CARDW, gap = GAP, pad = PAD, colw = COLW, full = C.ROW_W, ind = 0, n = 0, tab = host.id };
            C.CARDS.bx = bx_;
        end
        imgui.Indent(MARGIN);
        imgui.PushTextWrapPos(imgui.GetCursorPosX() + C.ROW_W);         -- long hints wrap inside the column
        -- a colour row: the name, a swatch to pick the colour, R to put it back
        local function colour_row(key, label, def, name_col)
            local x0 = imgui.GetCursorPosX();
            imgui.AlignTextToFramePadding();
            local cur = (type(cfg[key]) == 'table') and cfg[key] or def;
            imgui.TextColored(name_col and { cur[1], cur[2], cur[3], 1 } or C.text, label);
            local fh = imgui.GetFrameHeight();
            imgui.SameLine(x0 + C.ROW_W - fh * 2 - 6 * ps);
            local edit = { cur[1], cur[2], cur[3] };
            do                                                       -- (a round swatch, as everything on the panel; a click opens the colour picker)
                local sx, sy = imgui.GetCursorScreenPos();
                local swc_ = imgui.InvisibleButton('##sw' .. key, { fh, fh });
                C.nav_reg('##sw' .. key, 'button', sx, sy, sx + fh, sy + fh);
                if C.nav_take('##sw' .. key) == 'ok' then swc_ = true; end
                if swc_ then imgui.OpenPopup('##cp' .. key); C.UNDO.col = { key = key, old = cfg[key], label = label }; end
                local hs = imgui.IsItemHovered();
                local dl_ = imgui.GetWindowDrawList();
                DL.CF(dl_, sx + fh / 2, sy + fh / 2, fh / 2 - 1, U4(cur[1], cur[2], cur[3], 1), 32);
                DL.C(dl_, sx + fh / 2, sy + fh / 2, fh / 2 - 0.5, U4(1, 1, 1, hs and 0.75 or 0.30), 32, 1.2);
                if hs then YUI_TIP('Pick a colour'); end
                if imgui.BeginPopup('##cp' .. key) then
                    local ok_, ch_ = pcall(imgui.ColorPicker3, '##cpp' .. key, edit, bit.bor(ImGuiColorEditFlags_NoInputs or 0, ImGuiColorEditFlags_NoSidePreview or 0));
                    if not ok_ then ch_ = imgui.ColorEdit3('##cpp' .. key, edit); end
                    if ch_ then cfg[key] = { edit[1], edit[2], edit[3] }; ui.col_dirty = true; end
                    imgui.EndPopup();
                elseif C.UNDO.col and C.UNDO.col.key == key then         -- (the picker closed: the colour before it, for Undo)
                    C.undo_push(cfg, key, C.UNDO.col.old, C.UNDO.col.label);
                    C.UNDO.col = nil;
                end
            end
            imgui.SameLine(x0 + C.ROW_W - fh);
            if accent_button('R##r' .. key, { fh, fh }, true, true) then local old = cfg[key]; cfg[key] = nil; save(); C.undo_push(cfg, key, old, label); end
            if imgui.IsItemHovered() then YUI_TIP('Back to the normal colour'); end
        end
        local function hint(s)                                       -- (on a card: kept for its i in the corner; else grey words)
            local K = C.CARDS;
            if K and K.key then K.hints = K.hints or {}; K.hints[#K.hints + 1] = s; return; end
            imgui.TextColored(C.muted, s);
        end
        if tab == 1 then section('SIZE');                                         -- every piece at once (each one's own Size on top of it)
            row_slider('##yui_gscale', 'Size of everything', 'scale', 0.5, 4.0, 0.05, '%.2fx');
            JP.size_ui(row_slider, cfg);   -- [JP]
            do
                local bw5 = math.floor((C.ROW_W - 32) / 5);
                for i, pr in ipairs({ { '1x', 1.0, '1080p' }, { '1.5x', 1.5, '1440p' }, { '2x', 2.0, '4K' }, { '3x', 3.0, 'a big 4K TV, or sitting far away' } }) do
                    if i > 1 then imgui.SameLine(0, 8); end
                    if accent_button(pr[1] .. '##yui_gsp' .. i, { bw5, 0 }, math.abs((tonumber(cfg.scale) or 1) - pr[2]) > 0.01, true) then cfg.scale = pr[2]; save(); end
                    if imgui.IsItemHovered() then YUI_TIP('Everything at ' .. pr[1] .. ' - for ' .. pr[3]); end
                end
                imgui.SameLine(0, 8);
                if accent_button('FIT##yui_gsfit', { bw5, 0 }, true, true) then
                    local _, sh = C.screen();
                    cfg.scale = math.max(0.5, math.min(4, math.floor(sh / 1080 / 0.05 + 0.5) * 0.05));
                    save();
                end
                if imgui.IsItemHovered() then YUI_TIP('Fit my screen: the size for your resolution\n(1080p 1x, 1440p 1.35x, 4K 2x)'); end
            end
            if cfg.res_follow == nil then cfg.res_follow = true; end
            row_switch('##yui_resf', 'Follow the resolution', 'res_follow', 'On: when you change the resolution (in VanaCore or the game), every piece resizes by the same amount and keeps its place on the screen, so the UI looks the same at 1080p, 1440p or 4K. Your own sizes stay yours. Off: nothing changes by itself.');
            hint('Makes every piece bigger or smaller at once. With Follow the resolution on it changes by itself when your resolution does. Each piece\'s own Size still works on top of it.');
            do                                                       -- (the size YunaUI places things in: said here, with a way out when it's wrong for a PC)
                if cfg.screen_mode == nil then cfg.screen_mode = 'auto'; end
                row_pick('##yui_scrm', 'Screen size', 'screen_mode', { { 'auto', 'Automatic' }, { 'imgui', 'Game window' }, { 'big', 'Biggest' } }, nil, function() C.SCR.t = -9; WATCH.move = 3; save(); end);
                local sw_, sh_ = C.screen();
                hint((JP.fmt and JP.fmt('OmniUI is using %d x %d. If pieces sit off the screen, or stop short of its edge, try another choice here.', sw_, sh_)) or string.format('OmniUI is using %d x %d. If pieces sit off the screen, or stop short of its edge, try another choice here.', sw_, sh_));   -- [JP]
            end
            if C.GM then                                             -- (the game's menus drawn by YunaUI: gamemenus.lua)
                section('GAME MENUS');
                row_switch('##yui_gmn', "OmniUI's own menus", 'game_menus', "On: OmniUI draws the main menu, the Action Menu and what NPCs, home points and teleports ask you, in your mode's look. The keys and the pad work as always; click a row to pick it, right-click to go back. Off: the game's own.");
                if cfg.game_menus ~= false then
                    row_switch('##yui_gmw', "The game's other windows", 'game_windows', "On: Missions, Quests, Equipment, Status, bags, shops and every other window of the game wear OmniUI's dark glass with a frame in your mode's colour. Off: the game's blue.");
                    row_slider('##yui_gmz', 'Size', 'gm_scale', 0.6, 2.0, 0.05, '%.2fx');
                    row_slider('##yui_gma', 'Background', 'gm_alpha', 0.3, 1.0, 0.02, '%.2f');
                end
                hint(C.GM.why or not C.GM.can() and "The game's own menus are shown: this game client is on the game's old DirectX. In /vana, Graphics, set Renderer to DirectX 12 and start the game again." or "Move them in Edit Mode: the NPC choices, the Action Menu and the main menu each have their own place. The game's other windows are recoloured where they are.");
            end
             section('AFK SCREEN');                                   -- (the game dimmed while you're away: the time, your tells and invites)
            row_switch('##yui_afkw', 'Mandy runs around', 'omni_afk', 'On: Mandy has the place to herself while you are away. Off: the game is just dimmed.');
            if cfg.omni_afk ~= false then if cfg.omni_afk_see == nil then cfg.omni_afk_see = 50; end row_slider('##yui_afksee', 'Game shows through', 'omni_afk_see', 0, 85, 5, '%d%%'); end
            if cfg.afk_auto == nil then cfg.afk_auto = true; end
            row_switch('##yui_afka', 'Turn on by itself', 'afk_auto', 'On: after a while with no key, button or mouse move the game is dimmed and a calm screen shows the time, the zone, and a card for each tell and party invite. Not while you fight, are knocked out or in a cutscene. Any key or mouse move brings the game back.');
            if cfg.afk_auto ~= false then
                if cfg.afk_min == nil then cfg.afk_min = 5; end
                row_slider('##yui_afkm', 'After', 'afk_min', 1, 30, 1, '%d min');
            end
            row_switch('##yui_afk12', '12-hour clock', 'afk_12h', 'On: the AFK screen shows 10:38 PM. Off: 22:38.');
            hint('Type /afk to turn it on now. When you come back, the chat says what came while you were away.');
            section('MY LAYOUTS');                                   -- five of your own, each with a name
            pcall(LAYOUT.mine_rows);
            hint('Give it a name, SAVE keeps your whole UI as it is now: where everything is, every size, look, colour and on / off (the chat and the Damage Meter too). LOAD puts it all back exactly as saved. (A layout saved before 1.1.33 keeps only places and sizes: SAVE it again.)');
            section('MOVING');
            row_switch('##yui_l', 'Lock positions', 'locked', 'On: nothing can be dragged.');
            hint('Drag anything to move it; each piece is free.'); elseif tab == 2 then ;                      -- (Hex link mode: its own settings in place of the Normal ones)
            section('ENEMY PLATES');                                 -- (ENEMY PLATES: a plate over each monster)
            do                                                       -- (a bar over each monster near you - Hex link: your target keeps its own target bar)
                row_switch('##yui_mplt', 'Show', 'mob_plates', 'On: every monster within 30 yalms (your target at any distance) gets a plate over its head in place of its name: name, HP bar and %, its cast and its debuffs under it. Your target adds its level, aggro, lock-on and distance on top, and its plate replaces the target bar; the other plates fade while you target one. Skillchains and Magic Burst show as a banner at the top.');
                if cfg.mob_plates == true then
                    row_slider('##yui_mpls', 'Size', 'mob_plates_scale', 0.5, 2.0, 0.05, '%.2fx');
                    row_slider('##yui_mplw', 'Width', 'mob_plates_w', 0.5, 3.0, 0.05, '%.2fx');
                    if cfg.mob_plates_debuffs == nil then cfg.mob_plates_debuffs = true; end
                    row_switch('##yui_mpld', 'Debuffs under the plate', 'mob_plates_debuffs', 'On: the debuffs seen landing on it under its HP bar, each with the time it has left.');
                    row_slider('##yui_mply', 'Height', 'mob_plates_y', -60, 60, 1, '%d');
                end
            end
            hint('The debuffs use TARGET BAR > Buffs / debuffs size, Debuff timer size and Debuff details on hover.'); elseif tab == 3 then section('PARTY LIST');
            row_switch('##yui_p', 'Show', 'party');
            if cfg.party then                                   -- [FISH]
                row_switch('##yui_pfish', 'Show the game\'s party list while fishing', 'party_fish',   -- [FISH]
                    'On: while you fish, the game\'s own party list is shown again, so the hooked fish\'s stamina gauge can appear. Off: it stays hidden during fishing too.');   -- [FISH]
            end
            row_switch('##yui_pup', 'Grow upward', 'party_up', 'On: the list fills from the bottom - with a small party (or alone) it sits low, its bottom where a full party\'s would be, and new members push it up.', nil, function()
                if ALLY.pgap and ALLY.pn then                        -- (turned on: down to where a full party's bottom would be; off: back up)
                    local d = (6 - ALLY.pn) * ALLY.pgap;
                    cfg.party_y = (tonumber(cfg.party_y) or 0) + (cfg.party_up and d or -d);
                    WATCH.one = WATCH.one or {}; WATCH.one.party_x = 2;
                    ALLY.py_set, cfg.party_bot = nil, nil;
                end
                save();
            end);
            row_switch('##yui_pp', 'Pretend members (to place it)', 'party', 'Fills the empty places so you can place and size the list when alone.', PREVIEW, function() end);
            row_slider('##yui_s_p', 'Size', 'party_scale', 0.6, 2.0, 0.05, '%.2fx');
            if ALLY.ALLB then                                        -- (the turned cards' own settings: only while the cards are turned - they change only them)
                if cfg.card_w == nil then cfg.card_w = 1.0; end
                if cfg.card_h == nil then cfg.card_h = 1.0; end
                row_slider('##yui_s_pcw', 'Turned card length', 'card_w', 0.6, 1.6, 0.05, '%.2fx');
                row_slider('##yui_s_pch', 'Turned card height', 'card_h', 0.7, 1.6, 0.05, '%.2fx');
                if cfg.party_tp_text == nil then cfg.party_tp_text = 1.0; end
                if cfg.party_dist_text == nil then cfg.party_dist_text = 1.0; end
                row_slider('##yui_s_ptpt', 'TP text size', 'party_tp_text', 0.6, C.tlim(), 0.05, '%.2fx');
                if cfg.party_dist ~= false then row_slider('##yui_s_pdt', 'Distance text size', 'party_dist_text', 0.6, C.tlim(), 0.05, '%.2fx'); end
                if cfg.party_dist ~= false then      -- (Vex: the yalms after the name, slid back or forward)
                    if cfg.party_dist_x == nil then cfg.party_dist_x = 0; end
                    row_slider('##yui_s_pdx', 'Distance position', 'party_dist_x', -40, 120, 1, '%d');
                end
            end
            if cfg.party_vgap == nil then cfg.party_vgap = 0; end
            if cfg.ally_gap == nil then cfg.ally_gap = 0; end
            row_slider('##yui_s_pvg', 'Space between members', 'party_vgap', -10, 30, 1, '%d');
            if cfg.ally_anchor then                                  -- (only for alliances anchored to the party - free ones sit where you put them)
                row_slider('##yui_s_alg', 'Space between lists', 'ally_gap', -10, 60, 1, '%d');
            end
            hint('Space between members: more or less room between the cards in a list.' .. (cfg.ally_anchor and ' Space between lists: between the party and the alliances.' or ' (Anchor the alliances to the party - the two dots by PARTY - for a Space between lists slider.)'));
            hint('Card length / height: the party and alliance cards longer or shorter, taller or flatter - Size makes everything bigger or smaller.');
            row_switch('##yui_pfar', 'Fade far members', 'party_dim_far', 'On: a member farther than the distance below (out of range for spells like Cure) is shown faded, party and alliance. A pretend member shows it while you place the list.');
            if cfg.party_dim_far ~= false then row_slider('##yui_s_pfar', 'Far from', 'party_range', 10, 50, 0.5, '%.1f yalms'); end
            row_pick('##yui_pbside', 'Buffs side', 'party_buff_side', { { 'left', 'Left of the cards' }, { 'right', 'Right of the line' } });
            if cfg.party_buff_timers == nil then cfg.party_buff_timers = true; end
            row_switch('##yui_pbtm', 'Buff timers', 'party_buff_timers', "On: time left under the buff icons (1h, 5m, 45) - yours, and your other characters' (with OmniUI running there too). Other players' buffs show without timers. The buffs stay on one row (their timers need the room under it).");
            row_slider('##yui_s_pbsz', 'Buff icon size', 'party_buff_scale', 0.6, 2.5, 0.05, '%.2fx');   -- (the party's buffs only; BUFFS > Size is for all)
            if cfg.party_buff_timers ~= false then
                row_slider('##yui_s_ptsz', 'Timer text size', 'party_timer_scale', 0.6, 2.0, 0.05, '%.2fx');   -- (grows with the icons too)
            end
            if cfg.party_buff_timers == false then                   -- (Buffs per row only without timers: a second row covered the first one's timers)
                row_slider('##yui_s_pbrow', 'Buffs per row', 'party_buff_row', 4, 16, 1, '%d');   -- (more wrap onto a second / third row, smaller)
            end
            row_switch('##yui_pbord', 'FFXI buff order', 'party_buff_ffxi', "On: each member's buffs read left to right in the game's own order. Off: the newest next to the card.");
            row_pick('##yui_ptagc', 'Job tag colours', 'party_tag_col', { { 'job', 'Each job its colour' }, { 'role', 'By role' } });
            if not ALLY.ALLB then        -- (Vex, cards not turned only: Hex link's plates and the turned cards' bars are their own size)
                row_slider('##yui_phth', 'HP bar thickness', 'party_hp_th', 0.5, 3.0, 0.05, '%.2fx');
                row_slider('##yui_pmth', 'MP bar thickness', 'party_mp_th', 0.5, 3.0, 0.05, '%.2fx');
            end
            row_switch('##yui_pdist', 'Distance', 'party_dist', 'On: how far each member is (in yalms), small, after the name. Pink when out of range.');
            hint(ALLY.ALLB and 'Turned cards: Turned card length / height, TP text size and the distance settings change only them. Turn them back (the card icon by PARTY) for the other card settings.'
                or 'Turn the cards over (the card icon by PARTY) for their own settings: length, height, TP and distance text.');
            row_switch('##yui_pzone', 'Zone of members elsewhere', 'party_zone', 'On: a member in another zone shows where they are, under their name (party and alliance).');
            if cfg.party_invite == nil then cfg.party_invite = true; end
            if cfg.trade_alert == nil then cfg.trade_alert = true; end
            row_switch('##yui_ptrd', 'Trade request alert', 'trade_alert', 'On: when someone wants to trade with you, a card shows who, with ACCEPT and DECLINE, until the trade opens or is cancelled; if you are in another window, the game flashes in the taskbar. It sits with the item popup.');
            row_switch('##yui_pinv', 'Party invite alert', 'party_invite', 'On: when someone invites you to a party or alliance, a card shows who (with /join to accept); if you are in another window, the game flashes in the taskbar. Move the card in Edit Mode (it sits with the item popup). Its sound: SOUND ALERTS.');
            section('BARS OVER HEADS');                              -- (BARS OVER HEADS: the plates over your party's heads)
            do                                                       -- (both modes: Vex mode's in its own look - round, glowing, your HP colours)
                row_switch('##yui_mbars', 'Show', 'member_bars', 'On: your party and alliance (trusts too) get a plate over their head where the game puts their name - name, HP %, HP and MP bars. Only the ones you can see, within 30 yalms. The one you target is outlined.');
                if cfg.member_bars == true then row_slider('##yui_mbs', 'Size', 'member_bars_scale', 0.5, 2.0, 0.05, '%.2fx'); row_slider('##yui_mbw', 'Width', 'member_bars_w', 0.4, 3.0, 0.05, '%.2fx'); row_slider('##yui_mbt', 'Bar thickness', 'member_bars_th', 0.4, 3.0, 0.05, '%.2fx'); if cfg.member_bars_mp == nil then cfg.member_bars_mp = true; end row_pick('##yui_mbhcv', 'HP colour', 'mb_hpcol_vex', { { 'green', 'Green' }, { 'purple', 'Purple' }, { 'white', 'White' } }); row_pick('##yui_mbwho', 'Show them for', 'member_bars_who', { { 'alliance', 'Party and alliance' }, { 'party', 'Party only' } }); row_switch('##yui_mbmp', 'MP bar', 'member_bars_mp', 'On: an MP bar under each HP bar. Off: the HP bar alone.'); row_slider('##yui_mby', 'Height', 'member_bars_y', -60, 60, 1, '%d'); end
            end elseif tab == 5 then section('CHAT');
            row_switch('##yui_c', 'Show', 'chat');
            row_switch('##yui_ctype', 'Show what you type', 'chat_typing', "On: while you type, your text also shows in OmniUI's chat (a line above the tabs). Off: only the game's own typing bar shows it.");
            row_switch('##yui_ch', 'Hide the game chat', 'hide_game_chat', 'On: while OmniUI chat is on, the game\'s own chat windows are not drawn at all.');
            if cfg.pad_log then
                imgui.TextColored(C.text, 'Pad: log on ' .. legacy.pad_name(cfg.pad_log) .. ', big on ' .. legacy.pad_name(cfg.pad_big or ((cfg.pad_log:sub(1, 1) == 'd') and 'd49' or 'x12')));
            else
                imgui.TextColored(C.text, 'Pad: not learned yet');
            end
            if accent_button('PAD: LEARN AGAIN##yui_cpad', { C.ROW_W, 0 }) then cfg.pad_log, cfg.pad_big = nil, nil; legacy.pad_toggle(false); save(); end
            hint("OmniUI learns your pad: the button that opens the game's log (Triangle, X...) then opens OmniUI's chat instead. Learn again: forget it, then press your log button once.");
            row_switch('##yui_c2', 'Split combat log', 'chat_split', 'On: battle messages go to a second chat window of their own (move and size it like the first).');
            if cfg.chat_split then                                   -- (the anchors as switches too: an anchor button covered by another window was hard to reach)
                row_switch('##yui_c2l', 'Combat log joined to the chat', 'chat_link', 'On: the combat log sits right beside the chat, the same size (its anchor at its bottom right does the same). Off: it moves on its own.', nil, function() cfg.chat_link_v = false; cw[2].relink = true; end);
            end
            if (cfg.equip_look or 'wheel') == 'strip' and cfg.strip_show ~= false then
                row_switch('##yui_sanc', 'Gear card joined to the chats', 'strip_anchor', 'On: the gear card sits in the row of chats, between the chat and the combat log (its anchor over the card does the same). Off: it moves on its own.', nil, function() cw[1].relink = true; cw[2].relink = true; end);
            end
            hint('Main chat shows:');
            for _, q in ipairs(C.C3) do row_switch('##yui_cm_' .. q[1], '   ' .. q[2], 'cm_' .. q[1], 'Off: ' .. q[2] .. " are left out of the main chat's All tab (its " .. q[2] .. ' tab still shows them).'); end
            row_switch('##yui_c3', 'Third chat', 'chat3', 'On: one more chat window (move and size it like the others) for the channels you pick below - good on a wide screen.', nil, C.c3_pick);
            if cfg.chat3 then row_switch('##yui_c3l', 'Join to the other chats', 'chat3_link', 'On: the third chat sits right beside the chat (the combat log, when it\'s anchored beside the chat, after it), the same height - one panel. Off: it moves on its own. Also its anchor at its bottom right.', nil, C.c3_free); end
            if cfg.chat3 then
                hint('Third chat shows (picking one takes it out of the main chat - turn it on there again to have it in both):');
                for _, q in ipairs(C.C3) do row_switch('##yui_c3_' .. q[1], '   ' .. q[2], 'c3_' .. q[1], 'On: ' .. q[2] .. ' show in the third chat.', nil, C.c3_pick); end
            end
            row_switch('##yui_ct', 'Timestamps', 'chat_time');
            if cfg.chat_time then
                row_switch('##yui_cts', 'Seconds', 'chat_time_sec');
                row_switch('##yui_ct12', '12-hour clock (8:34pm)', 'chat_time_12');
                if cfg.chat_time_12 then row_pick('##yui_ctc', 'AM/PM case', 'chat_time_case', { { 'lower', 'am / pm' }, { 'upper', 'AM / PM' } }); end
                colour_row('chat_time_col', 'Colour', { 0.62, 0.60, 0.68 }, true);
            end
            section('COMBAT LOG');
            hint('Who:');
            for _, w in ipairs(C.CF_WHO) do
                row_switch('##yui_cfwho_' .. w[1], w[2], 'cf_w_' .. w[1], 'Off: their battle lines are left out of the chat.');
                if w[1] == 'trust' then
                    row_switch('##yui_cfo', 'Other players', 'chat_f_others', 'Off: everything about players outside your party - what they do, and monsters hitting them - is left out. Anything that involves you or your party still shows.');
                end
            end
            hint('What:');
            for _, w in ipairs(C.CF_WHAT) do row_switch('##yui_cfwhat_' .. w[1], w[2], 'cf_t_' .. w[1], 'Off: these battle lines are left out of the chat, whoever did them.'); end
            row_switch('##yui_cfd', 'Area debuff lines', 'chat_f_debuff', 'Off: when one spell or ability puts the same debuff on several monsters (or several resist it), only the first line shows.');
            row_switch('##yui_cfw', 'Buffs wearing off', 'chat_f_wear', 'Off: "... effect wears off" and "... is no longer ..." lines are left out, for everyone but you.');
            hint('"Readies" and "starts casting" lines always show. A battle line shows when both who did it and what it is are on.');
            row_switch('##yui_cfcols', 'Colour by kind', 'cf_cols', 'On: each kind of battle line in its own colour (set them below).');
            if cfg.cf_cols then
                for _, w in ipairs(C.CF_WHAT) do colour_row('cf_col_' .. w[1], w[2], w[3], true); end
                if JP.cf_enemy_ui then JP.cf_enemy_ui(colour_row, hint, C.CF_WHAT); end   -- [JP]
            end
            section('LOOK');
            row_pick('##yui_clook', 'Look', 'chat_look', { { 'clear', 'Clear' }, { 'classic', 'Classic' } });
            do                                                       -- CHAT > Tabs: which ones show (All always does)
                if type(cfg.chat_tabs_on) ~= 'table' then cfg.chat_tabs_on = {}; end
                local names = {};
                for i_ = 2, #CHANNELS do names[#names + 1] = CHANNELS[i_][1]; end
                names[#names + 1] = 'Combat';
                hint('Tabs to show (All always shows):');
                YUI_JP_CHAN = true; for _, nm in ipairs(names) do   -- [JP]
                    if cfg.chat_tabs_on[nm] == nil then cfg.chat_tabs_on[nm] = true; end
                    row_switch('##yui_ctab_' .. nm, nm == 'Combat' and 'Combat (the combat log)' or nm, nm, nil, cfg.chat_tabs_on);
                end YUI_JP_CHAN = nil;   -- [JP]
            end
            row_switch('##yui_ctbr', 'Back to All when it closes', 'chat_tab_reset', 'On: a tab you pick in the full screen chat (Say, Party, Shout...) goes back to All when you leave it, so command results (/find...) show again. A tab picked anywhere else stays.');
            row_switch('##yui_ctabs', 'Always show tabs', 'chat_tabs_always', 'On: the channel tabs (All, Say, Party...) stay at the bottom of the chat all the time. Off: they show while the mouse is over the chat or you type.');
            row_switch('##yui_croe', 'Records of Eminence in All', 'chat_roe_all', 'On: Records of Eminence lines show in the All tab, and the RoE tab goes away. Off: they show only in their own RoE tab.');
            if cfg.chat_look ~= 'classic' then
                hint('Clear: a dark rounded panel, a thin bar in each channel\'s colour, the time small on the left, long messages kept in one block.');
                row_slider('##yui_cpa', 'Panel darkness', 'chat_panel_a', 0.0, 1.0, 0.05, '%.2f');
                row_switch('##yui_cbord', 'Panel border', 'chat_border', "On: a fine lavender-violet edge with a soft glow round each chat panel - the gear card's own. Off: the panel alone.");
                row_switch('##yui_cfull', 'Panel always full size', 'chat_full', "On: each chat's panel always fills the size you gave it - an empty combat log too (no gap beside the chat before your first fight). Off: at rest a panel is only as tall as its lines.");
                row_slider('##yui_cmg', 'Space between messages', 'chat_msg_gap', 0, 14, 1, '%d px');
                hint('Panel darkness: 0 is no panel at all. Space between messages: the room between one message and the next (TEXT > Line spacing is the room between the rows of the same message).');
            else
                hint('Classic: the first look - a soft shade behind the lines, the time in brackets at the start of each message.');
            end
            row_switch('##yui_canim', 'Animated lines', 'chat_anim', 'On: new lines slide in with a soft glow (Classic: also a short bar in their channel\'s colour for a moment).');
            row_switch('##yui_cfeed', 'Combat feed', 'chat_feed', 'On: a spell or ability is one line that grows as it happens (who > spell > target, then a tick, the damage, the HP healed or miss) instead of three or four lines. Only new lines.');
            if cfg.chat_feed ~= false then row_switch('##yui_crounds', 'Melee rounds', 'chat_rounds', 'On: one attack round (several hits - Kraken Club, double and triple attacks) is one line: who > target, hits, their damage, crits and misses. Only new lines.'); end
            row_switch('##yui_cfade', 'Fade when idle', 'chat_fade_old', 'On: each line shows for a while, then fades away, and the panel shrinks with it, so the chat clears when nobody writes (put the mouse over it to see everything). Off: every line stays visible all the time.');
            if cfg.chat_fade_old ~= false then
                row_slider('##yui_s_h', 'Lines stay for', 'chat_hold', 3, 60, 1, '%d s');
                hint('Which windows fade:');                         -- (each window on its own: off, its lines stay)
                row_switch('##yui_cfw1', 'Main chat', 'chat_fade_w1');
                if cfg.chat_split then row_switch('##yui_cfw2', 'Combat log', 'chat_fade_w2'); end
                if cfg.chat3 then row_switch('##yui_cfw3', 'Third chat', 'chat_fade_w3'); end
            end
            row_switch('##yui_cbub', 'Speech bubbles', 'chat_bubbles', 'On: say and party lines also show as a bubble over the head of whoever said it (when they\'re near you).');
            section('HISTORY');
            row_switch('##yui_csave', 'Save chat logs', 'chat_save', 'On: every chat line is also written to a text file, one per day: Ashita\\chatlogs\\<your name>_<date>.txt');
            if accent_button('SAVE THE CHAT NOW##yui_csnow', { C.ROW_W, 0 }) then pcall(CHATLOG.save_now); end
            hint(CHATLOG.msg or 'The chat keeps your last 3000 conversation lines (say, party, linkshells, tells...) and 2000 battle / system lines. Scroll up with the mouse wheel to read them.');
            if cfg.hide_game_chat and legacy.tries > 5 and (legacy.draw == nil or legacy.draw == 0) then
                imgui.TextColored({ 1, 0.5, 0.6, 1 }, 'Could not find the game chat to hide.');
            end
            section('TEXT');
            row_slider('##yui_s_c', 'Size', 'chat_size', 11, 34, 1, '%d px');
            row_slider('##yui_s_cg', 'Line spacing', 'chat_gap', 0, 16, 1, '%d px');
            hint('Line spacing: the room between rows, also inside a long message.');
            if YUI_JP then                                           -- (the game in Japanese: its characters' size against the chat font's letters)
                if cfg.chat_jp_scale == nil then cfg.chat_jp_scale = 1.0; end
                row_slider('##yui_s_cjp', 'Japanese text size', 'chat_jp_scale', 0.8, 1.6, 0.05, '%.2fx');
                hint('Only the Japanese characters in the chat grow or shrink; letters and numbers stay as they are. Reload OmniUI to see it.');
                if math.abs((tonumber(cfg.chat_jp_scale) or 1) - (C.JPK or 1)) > 0.001 and accent_button('RELOAD OMNIUI TO APPLY##yui_s_cjpr', { C.ROW_W, 0 }) then
                    save();
                    pcall(function() AshitaCore:GetChatManager():QueueCommand(1, '/addon reload omniui'); end);
                end
            end
            if cfg.chat_font == nil then cfg.chat_font = 'omniui'; end
            row_pick('##yui_cfont', 'Font', 'chat_font', C.CHAT_FONTS_PICK or (function() local t = {}; for _, o in ipairs(C.CHAT_FONTS) do t[#t + 1] = { o[1], o[2] }; end C.CHAT_FONTS_PICK = t; return t; end)());
            hint('The font of the chat\'s messages. Verdana, Tahoma and Segoe UI are the easiest to read at small sizes.');
            if (fonts.chatlog_name or 'OmniUI') ~= ((function() for _, o in ipairs(C.CHAT_FONTS) do if o[1] == cfg.chat_font then return (o[3] and o[2]) or 'OmniUI'; end end return 'OmniUI'; end)())
                and accent_button('RELOAD OMNIUI TO APPLY##yui_cfontr', { C.ROW_W, 0 }) then
                save();
                pcall(function() AshitaCore:GetChatManager():QueueCommand(1, '/addon reload omniui'); end);
            end
            if JP.chat_fx_ui then JP.chat_fx_ui(section, accent_button, hint, row_slider, row_switch, row_pick); end   -- [JP]
            section('COLOURS');
            hint('Each channel\'s colour is used for its text and (Clear look) for the bar on the left of its messages.');
            row_slider('##yui_cbri', 'Brightness', 'chat_bright', 0.6, 2.0, 0.05, '%.2fx');
            hint('Makes every chat colour brighter (or darker), for screens where the colours are hard to see.');
            YUI_JP_CHAN = true; for _, cc in ipairs(CHAT_COLS) do colour_row('col_' .. cc[1], cc[2], cc[3], true); end YUI_JP_CHAN = nil; elseif tab == 7 then section('COOLDOWNS');
            row_switch('##yui_tm', 'Show', 'timers', 'Your job ability and spell recasts, shortest at the top (a preview shows while this tab is open).');
            row_switch('##yui_tma', 'Job abilities', 'timers_abils');
            row_switch('##yui_tms', 'Spells', 'timers_spells');
            row_switch('##yui_tmmob', 'Debuffs on your target', 'timers_mob', 'On: the debuffs YOU put on the monster you target (Dia, Slow, Paralyze...) show here too, in red, with how long they have left - so you know when to cast them again.');
            if cfg.timers_mob == true then
                row_switch('##yui_tmsep', 'Debuffs in their own window', 'timers_mob_sep', 'On: the debuffs on your target get a window of their own - drag it anywhere (Edit Mode, or here while this tab is open). Off: they show in the Timers list.');
            end
            row_switch('##yui_tmr', 'READY flash', 'timers_flash', 'A short flash with READY when a cooldown comes back.');
            row_switch('##yui_tmu', 'Grow upward', 'timers_up', 'On: the shortest sits at the bottom and the list grows up from there.');
            row_pick('##yui_tmf', 'Time', 'timers_fmt', { { 'short', '4:51' }, { 'clock', '00:04:51' } }); elseif tab == 11 then C.sound_rows(); elseif tab == 13 then local hide_hint_ = 'Hide on party cards: tick a status to keep it off every party card (yours included). Nothing is hidden unless you tick it.';
            local function brow(id_, key_, label_, tip_)              -- (its icon and name, the switch at the row's end as every other)
                local dl_ = imgui.GetWindowDrawList();
                local x0_ = imgui.GetCursorPosX();
                local bx_, by_ = imgui.GetCursorScreenPos();
                local sz_ = math.floor(imgui.GetFrameHeight());
                image(dl_, buff_icon(id_, sz_), bx_, by_, bx_ + sz_, by_ + sz_);
                imgui.Dummy({ sz_, sz_ });
                imgui.SameLine(0, 8);
                imgui.AlignTextToFramePadding();
                imgui.TextColored(C.text, label_);
                if imgui.IsItemHovered() then YUI_TIP(tip_); end
                imgui.SameLine(x0_ + C.ROW_W - math.floor(52 * C.ps));
                if switch('##yui_bh_' .. key_, cfg[key_] == true) then cfg[key_] = not (cfg[key_] == true); save(); end
            end
            for _, sec in ipairs(C.BUFF_HIDE) do
                section(sec[1]);
                if hide_hint_ then hint(hide_hint_); hide_hint_ = nil; end   -- (on the first card: there's no empty card above them)
                for _, b in ipairs(sec[2]) do brow(type(b[1]) == 'table' and b[1][1] or b[1], b[2], b[3], 'On: ' .. b[3] .. (type(b[1]) == 'table' and ' are' or ' is') .. ' not shown on the party cards. ' .. b[4]); end
            end elseif tab == 12 then section('ACTION BARS');
            row_switch('##yui_mbon', 'Show', 'macrobar', "On: OmniUI's own macro bar in place of the game's - your macros as they are, Ctrl and Alt rows.");
            if cfg.macrobar ~= false then
                ;                                    -- (the wave's own settings: both modes)
                local row_switch, row_slider = row_switch, row_slider;
                row_switch, row_slider = C.OB.rows(row_switch, row_slider, row_pick, hint, accent_button);
                row_switch('##yui_mbboth', 'Both rows', 'mb_both', 'On: Ctrl and Alt rows one over the other, the row you hold bright. Off: only the row you hold.');
                row_slider('##yui_mbtx', 'Text size', 'mb_text', 0.6, 2.5, 0.05, '%.2fx');
                row_pick('##yui_mbbt', 'Macro buttons (controller)', 'mb_btn', { { 'l2', 'As the game has it' }, { 'l1', 'L1 / R1' } });   -- (as the player set the game's pad)
                do                                                   -- (Set my buttons: for a pad that numbers its shoulders its own way - the two pressed next)
                    local L_ = C.MBL;
                    if L_ and os.clock() - L_.at > 20 then C.MBL, L_ = nil, nil; end
                    local own_ = tonumber(cfg.mb_dl) and tonumber(cfg.mb_dr);
                    local bw_ = own_ and (C.ROW_W - 8) / 2 or C.ROW_W;
                    if accent_button((L_ and 'WAITING - CLICK TO STOP' or 'SET MY BUTTONS') .. '##yui_mblearn', { bw_, 0 }, true) then
                        if L_ then C.MBL = nil; else C.MBL = { step = 1, at = os.clock() }; end
                    end
                    if imgui.IsItemHovered() then YUI_TIP('For a controller where the bar opens with the wrong buttons, or not at all:\npress the button for the Ctrl row, then the one for the Alt row.'); end
                    if own_ then
                        imgui.SameLine(0, 8);
                        if accent_button('FORGET THEM##yui_mbforget', { bw_, 0 }, true) then cfg.mb_dl, cfg.mb_dr, C.MBL = nil, nil, nil; pcall(save); end
                    end
                    if L_ then hint((L_.step == 1) and 'Now press the controller button that should open the Ctrl row (the left one).' or 'Now press the button for the Alt row (the right one).');
                    elseif own_ then hint(string.format('Your own buttons are in use (%d and %d) - the choice above is not used for this controller.', tonumber(cfg.mb_dl) - 47, tonumber(cfg.mb_dr) - 47));
                    else hint('Bar opens with the wrong buttons, or not at all? SET MY BUTTONS and press yours. (Xbox controllers do not need this.)'); end
                end
                row_switch('##yui_mbsw', 'Swap Ctrl / Alt (controller)', 'mb_padswap', 'On: the right button opens the Ctrl row and the left one the Alt row.');
                row_switch('##yui_mbnum', 'Show numbers', 'mb_nums', 'Off: only the macro names on the bar, no 1 - 0 over them.');
                row_pick('##yui_mbpd', C.mb_bn() .. ' (controller)', 'mb_pad', { { 'hold', 'Hold to show' }, { 'toggle', 'Press to show, press again to hide' } });   -- (Ctrl / Alt: always held, as the game)
                row_slider('##yui_mbarsc', 'Size', 'mbar_scale', 0.5, 2.0, 0.05, '%.2fx');
                row_switch('##yui_mbtt', 'Buttons touching', 'mb_tight', 'On: the buttons sit right next to each other, no gap between them.');
                row_switch('##yui_mbin', 'Instant (no animation)', 'mb_instant', 'On: the bar is there at once - no buttons popping in, no bounce, flash or rings when you use a macro.');
                row_switch('##yui_mbarw', 'Ctrl / Alt + arrows pick a macro', 'mb_arrows', "On: with Ctrl or Alt held, Left / Right move the bar's highlight and Enter runs it. Off: they are the game's - Ctrl + Left / Right pages through your inventory. Ctrl / Alt + 1 to 0 always work.");
                hint('Keyboard: hold Ctrl or Alt and press 1 to 0, as in the game. Controller: hold ' .. (C.mb_l1() and 'L1 or R1' or 'L2 or R2') .. ', pick with the D-pad left / right, Cross (A) runs it. Move the bar in Edit Mode. Right-click a button to edit that macro.');
            end elseif tab == 10 then section('TREASURE POOL');
            row_switch('##yui_lootw', 'Show the pool', 'loot_win', "On: when something drops, OmniUI's own treasure pool shows it: time left, who is winning, and Lot / Pass buttons. Click an item to keep it picked.");
            row_slider('##yui_s_loot', 'Pool size', 'loot_scale', 0.6, 2.0, 0.05, '%.2fx');
            if cfg.loot_chest == nil then cfg.loot_chest = true; end
            cfg.loot_auto = nil;
            row_switch('##yui_lootch', 'Chest', 'loot_chest', "On: when something drops, a small treasure chest shows at the party list's top left instead of the whole list - click it and the list comes out; MINIMISE sends it back in. Off: the list shows by itself, as before.");
            if cfg.loot_chest ~= false then
                row_slider('##yui_s_chest', 'Chest size', 'loot_chest_size', 0.5, 2.5, 0.05, '%.2fx');
                hint('Drag the chest to move it anywhere: it stays where you put it.');
                local trying_ = C.CHEST.try_until and os.clock() < C.CHEST.try_until;
                if accent_button((trying_ and 'STOP THE TRY' or 'TRY THE CHEST') .. '##yui_chesttry', { C.ROW_W, 0 }, true) then   -- (a pretend pool for a minute - or stop it)
                    if trying_ then C.CHEST.try_until, C.CHEST.open = nil, false;
                    else
                        C.CHEST.try_until, C.CHEST.open, C.CHEST.a, C.CHEST.n = os.clock() + 60, false, 0, 0;
                        ui.open = false;
                    end
                end
            end
            if cfg.loot_got == nil then cfg.loot_got = true; end
            row_switch('##yui_lootg', 'Item popup', 'loot_got', 'On: an item that goes to you - a drop, or the pool won - pops up - WON and its name - for a few seconds. Move it in Edit Mode.');
            if cfg.loot_got ~= false and accent_button('TRY THE ITEM POPUP##yui_gottry', { C.ROW_W, 0 }, true) then   -- (a pretend item won: see it come in and go)
                local L_ = C.LOOT.FAKE;
                C.got_add(L_[math.random(#L_)][1]);
            end
            hint("With an item picked (the mouse over it or a click in the pool, or the cursor on it in the game's own pool), everyone's lot shows on their party card: a number, -- for a pass, ? for still to go, the highest in gold."); elseif tab == 14 then section('OPEN / CLOSE THE PANEL');
            pcall(C.bind_row, 'kb');
            pcall(C.bind_row, 'pad');
            hint('A key (with Ctrl, Alt or Shift if you like) or a controller button - or two pressed together, such as Back + Start - that opens and closes this panel. Pick one the game doesn\'t use. /omni always works too.'); else local D = YUI_DPS;
            if D == nil then
                imgui.TextColored({ 1, 0.5, 0.6, 1 }, 'The damage meter did not load (dps.lua).');
            else
                local ds = D.get();
                local function dsave() D.save(); end
                if ds.bright_title == nil then ds.bright_title = 1; end
                if ds.bright_detail == nil then ds.bright_detail = 1; end
                if ds.backdrop == nil then ds.backdrop = 0.55; end
                section('DAMAGE METER');
                if C.OB.meter then C.OB.meter.rows(row_switch, row_slider, row_pick, hint); end
                local vis = { visible = ds.visible ~= false, minimized = ds.minimized == true };
                row_switch('##yui_dm_on', 'Show it', 'visible', "Your party's damage, live (also /dps).", vis, function(k, v) D.set_visible(v); end);
                row_switch('##yui_dm_min', 'Minimised (top 3)', 'minimized', 'Only the top lines: click DAMAGE on it to open it again.', vis, function(k, v) D.set_minimized(v); end);
                local anc = { anchor = ds.anchor == true };
                row_switch('##yui_dm_anc', 'Anchor to your HP bar', 'anchor', 'On: the meter flies to the right of your HP bar and stays there (it follows the bar if you move it). Off: drag it anywhere.',
                    anc, function(k, v) if D.set_anchor then D.set_anchor(v); end end);
                if D.try_anchor and accent_button('TRY IT##yui_dm_atry', { C.ROW_W, 0 }) then D.try_anchor(); end
                local mv = { mode = tonumber(ds.mode) or 1 };
                row_pick('##yui_dm_mode', 'View', 'mode', { { 1, 'Damage' }, { 3, 'Enmity' } }, mv, function(k, v) D.set_mode(v); end);
                if accent_button('RESET THE NUMBERS', { C.ROW_W, 0 }) then D.reset(); end
                hint('Right click the meter to post the top 5 in party or linkshell chat. /dps shows or hides it.');
                section('COLOURS');
                local function dcol(key, label, def)                -- a colour of the meter: swatch to pick it, R to put it back
                    local x0 = imgui.GetCursorPosX();
                    imgui.AlignTextToFramePadding();
                    local cur = (type(ds[key]) == 'table') and ds[key] or def;
                    imgui.TextColored({ cur[1], cur[2], cur[3], 1 }, label);
                    local fh = imgui.GetFrameHeight();                   -- (a round swatch and a round R, as the panel's other colours)
                    imgui.SameLine(x0 + C.ROW_W - fh * 2 - 6 * ps);
                    local edit = { cur[1], cur[2], cur[3] };
                    local sx, sy = imgui.GetCursorScreenPos();
                    local swc_ = imgui.InvisibleButton('##dmsw' .. key, { fh, fh });
                    C.nav_reg('##dmsw' .. key, 'button', sx, sy, sx + fh, sy + fh);
                    if C.nav_take('##dmsw' .. key) == 'ok' then swc_ = true; end
                    if swc_ then imgui.OpenPopup('##dmcp' .. key); C.UNDO.col = { key = key, old = ds[key], label = label, ds = true }; end
                    local hs = imgui.IsItemHovered();
                    local dl_ = imgui.GetWindowDrawList();
                    DL.CF(dl_, sx + fh / 2, sy + fh / 2, fh / 2 - 1, U4(cur[1], cur[2], cur[3], 1), 32);
                    DL.C(dl_, sx + fh / 2, sy + fh / 2, fh / 2 - 0.5, U4(1, 1, 1, hs and 0.75 or 0.30), 32, 1.2);
                    if hs then YUI_TIP('Pick a colour'); end
                    if imgui.BeginPopup('##dmcp' .. key) then
                        local ok_, ch_ = pcall(imgui.ColorPicker3, '##dmcpp' .. key, edit, bit.bor(ImGuiColorEditFlags_NoInputs or 0, ImGuiColorEditFlags_NoSidePreview or 0));
                        if not ok_ then ch_ = imgui.ColorEdit3('##dmcpp' .. key, edit); end
                        if ch_ then ds[key] = { edit[1], edit[2], edit[3] }; ui.dm_dirty = true; end
                        imgui.EndPopup();
                    elseif C.UNDO.col and C.UNDO.col.key == key and C.UNDO.col.ds then   -- (the picker closed: the colour before it, for Undo)
                        C.undo_push(ds, key, C.UNDO.col.old, C.UNDO.col.label, function() dsave(); end);
                        C.UNDO.col = nil;
                    end
                    imgui.SameLine(x0 + C.ROW_W - fh);
                    if accent_button('R##dmr' .. key, { fh, fh }, true, true) then local old = ds[key]; ds[key] = nil; dsave(); C.undo_push(ds, key, old, label, function() dsave(); end); end
                    if imgui.IsItemHovered() then YUI_TIP('Back to the normal colour'); end
                end
                dcol('col_name', 'Names', { 1, 1, 1 });
                dcol('col_bar1', 'Bars (start)', { 0.95, 0.45, 0.06 });
                dcol('col_bar2', 'Bars (end)', { 1.0, 0.62, 0.18 });
                dcol('col_title', 'DAMAGE title', { 0.80, 0.58, 1.00 });
                row_slider('##yui_dm_tb', 'DAMAGE title brightness', 'bright_title', 0.4, 1.8, 0.05, '%.2f', ds, dsave);
                dcol('col_detail', 'Details (click a name)', { 0.88, 0.84, 1.00 });
                row_slider('##yui_dm_db', 'Details brightness', 'bright_detail', 0.4, 1.8, 0.05, '%.2f', ds, dsave);
                row_slider('##yui_dm_bk', 'Shadow behind it', 'backdrop', 0, 1, 0.05, '%.2f', ds, dsave);
                hint('A soft dark shadow behind the meter so it reads on bright ground.');
                if ui.dm_dirty and not imgui.IsMouseDown(0) then ui.dm_dirty = false; dsave(); end
            end
        end
        if ui.col_dirty and not imgui.IsMouseDown(0) then ui.col_dirty = false; save(); end   -- colours: saved once you let go
        local bkey_ = C.CARDS and C.CARDS.tab or tab;
        do local bx_ = C.CARDS and C.CARDS.bx or cx; pcall(C.cards_end, bx_); end
        pcall(C.nav_frame);                                          -- (CONTROLS: the controller's list for the next presses)
        C.CARDS = nil;
        imgui.Dummy({ 1, 6 * ps });
        PANEL.bh = PANEL.bh or {};
        PANEL.bh[bkey_] = imgui.GetCursorPosY();                     -- (how tall this tab's cards are: the panel fits it next frame)
        imgui.PopTextWrapPos();
        imgui.Unindent(MARGIN);
        imgui.EndChild();
    end
    C.HOSTS = nil;
    YUI_PANEL_TIP = false;
    if pushed then imgui.PopFont(); end
    imgui.PopStyleVar(nv);
    imgui.PopStyleColor(nc);
end
C.oldpage = draw_window;

----------------------------------------------------------------------------------------------------
-- Events
----------------------------------------------------------------------------------------------------
ashita.events.register('load', 'yui_load', function()
    pcall(C.party_buffs_seed);
    -- the party window now has the buffs on its left: move it left once so the list stays where it was
    if not cfg.buffs_left then
        cfg.party_x = (tonumber(cfg.party_x) or 40) - ((math.floor(16 * (tonumber(cfg.scale) or 1)) + 2) * 16 + 8);
        cfg.buffs_left = true;
        save();
    end
    -- the new Crisp icon sets: switch to Crisp HD once, to try them (the old sets stay in the list)
    if not cfg.crisp_try then cfg.buff_set = 'Crisp_HD'; cfg.crisp_try = true; save(); end
    -- the user's pick: the Crisp Tetsouou set (the bright, clean-drawn icons)
    if not cfg.tets_pick then cfg.buff_set = 'Crisp_Tetsouou'; cfg.tets_pick = true; save(); end
    -- and now the Pixel Preserving version of it, to try
    if not cfg.pixel_try then cfg.buff_set = 'Pixel_Tetsouou'; cfg.pixel_try = true; save(); end
    if not cfg.remaster_try then cfg.buff_set = 'XIView_Remastered'; cfg.remaster_try = true; save(); end
    -- the standards now: XIView buff icons, the glow mark, Blue inferno or Magic spell, Still or Breathe
    cfg.buff_set, cfg.target_mark = 'XIView_HD', 'flare';
    if tonumber(cfg.glow_style) ~= 4 and tonumber(cfg.glow_style) ~= 6 then cfg.glow_style = 4; end
    cfg.glow_anim = 'still';                                         -- (the glow's animation choice is gone: the clips play as they are)
    cfg.equip_look = 'strip';                                        -- (your gear: always the strip; the wheel / diamond ring are gone)
    cfg.strip_fx, cfg.strip_under = 'none', 'free';                -- (the gear card: no swap effect, dragged anywhere - those choices are gone)
    if cfg.bar_fx == 'electric' then cfg.bar_fx = 'still'; end       -- (Electric bar effect and Magic spell overlay are gone)
    if cfg.cast_fx == 'electric' then cfg.cast_fx = 'same'; end
    for _, k in ipairs({ 'barfx', 'barfx_target', 'barfx_party', 'barfx_alliance', 'barfx_equip' }) do
        if cfg[k] == 'spell' then cfg[k] = (k == 'barfx') and 'none' or 'same'; end
    end
    if not cfg.inferno_try then cfg.glow_style = 4; cfg.glow_anim = 'still'; cfg.target_mark = 'flare'; cfg.inferno_try = true; save(); end   -- try the blue flame
    if not cfg.flare_try then cfg.target_mark = 'flare'; cfg.flare_try = true; save(); end   -- try the golden glow once
    if not cfg.elem_try then cfg.buff_set = 'XIView_Elemental'; cfg.elem_try = true; save(); end
    -- the fan now opens to the right, so the logo no longer needs room above it: move it once so it stays put
    if not cfg.fan_right then
        local sz = (tonumber(cfg.logo_size) or 72) * (tonumber(cfg.scale) or 1);
        cfg.logo_y = (tonumber(cfg.logo_y) or 0) + 3 * (sz * 0.62 + 8);
        cfg.fan_right = true;
        save();
    end
    -- and it now has a little room above it for the fan's top button: move it up by that once
    if not cfg.fan_room then
        local sz = (tonumber(cfg.logo_size) or 72) * (tonumber(cfg.scale) or 1);
        local fr, fR = sz * 0.31, sz * 0.5 + sz * 0.31 + 12;
        cfg.logo_y = (tonumber(cfg.logo_y) or 0) - (math.max(10, math.ceil(fR * math.sin(math.rad(25)) + fr - sz / 2 + 6)) - 10);
        cfg.fan_room = true;
        save();
    end
    for _, k in ipairs({ 'omni_party', 'omni_target', 'omni_enemy', 'omni_loot', 'omni_map', 'omni_bars' }) do cfg[k] = true; end   -- (OmniUI's own, always: an old switch left off is put right)
    load_fonts();
    pcall(C.OB.fonts);
    JP.fonts(YUI_FONTS);   -- [JP]
end);
-- On unload, save only if our settings file is still the one we know: if another character copied its settings in
-- meanwhile, keep them (saving here used to write the old settings back over the copy)
-- TARGET > Hide the game's name over your target (Hex link mode): the game skips a name when bit 0x8 of the entity's
-- flags at +0x128 is set (FFXiMain.dll's name pass, read 2026-10-23) - VanaCore's own names come after that check, so
-- they go too. Set on your target, taken off again when you change target, turn it off, leave Hex link or unload.
-- Written only when VanaCore's own name_flags / render_flags for that entity sit beside it (+0x124 / +0x120): never a wrong address.
C.HN = { idx = 0, ep = 0, set = false };
function C.hn_off()
    local H = C.HN;
    if H.set and H.ep ~= 0 then
        pcall(function()
            local f = ashita.memory.read_uint32(H.ep + 0x128);
            if f and bit.band(f, 8) ~= 0 then ashita.memory.write_uint32(H.ep + 0x128, bit.band(f, bit.bnot(8))); end
        end);
    end
    H.idx, H.ep, H.set = 0, 0, false;
end
function C.hide_tname()
    local idx = 0;
    pcall(function() idx = AshitaCore:GetMemoryManager():GetTarget():GetTargetIndex(0) or 0; end);
    local me = 0;
    pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0; end);
    local want = false;               -- (bars over their head: their name stays when you target them)
    if idx ~= 0 and C.TGS and C.TGS[1] == idx and os.clock() - C.TGS[2] < 0.3 then want = true; end   -- (a targeted stranger's plate has their name inside)
    local H = C.HN;
    if not want or idx ~= H.idx then C.hn_off(); end
    if not want then return; end
    pcall(function()
        local ap = AshitaCore:GetMemoryManager():GetEntity():GetActorPointer(idx);
        if not ap or ap == 0 then return; end
        local ep = ashita.memory.read_uint32(ap + 0x70);
        if not ep or ep == 0 then return; end
        local f = ashita.memory.read_uint32(ep + 0x128);
        if H.idx ~= idx then                                         -- (a new target: check it's the right place first)
            local e = vana and vana.game and vana.game.entity and vana.game.entity(idx);
            if type(e) ~= 'table' or tonumber(e.name_flags) ~= ashita.memory.read_uint32(ep + 0x124)   -- (VanaCore's name_flags and render_flags are
                or tonumber(e.render_flags) ~= ashita.memory.read_uint32(ep + 0x120) then return; end    --  this record's +0x124 / +0x120: it's the right one)
            H.idx, H.ep = idx, ep;
        end
        if bit.band(f, 8) == 0 then                                  -- (the server can rewrite it: put it back each frame)
            ashita.memory.write_uint32(ep + 0x128, bit.bor(f, 8));
            H.set = true;
        end
    end);
end
-- BARS > MACRO BAR - the game's macro objects and functions, found once (the patterns XIUI's macro library uses, GPL-3.0)
C.MB = { names = {}, at = -99, flash = {}, keys = {}, a = 0, lastsel = {} };
pcall(ffi.cdef, [[
    typedef const char* (__thiscall* YUI_mb_name_f)(uint32_t, uint32_t);
    typedef const char* (__thiscall* YUI_mb_line_f)(uint32_t, uint32_t, uint32_t);
    typedef void        (__thiscall* YUI_mb_run_f)(uint32_t, uint8_t, uint8_t);
    typedef int         (__thiscall* YUI_mb_setname_f)(uint32_t, const char*);
    typedef int         (__thiscall* YUI_mb_setline_f)(uint32_t, int, const char*);
    typedef void        (__thiscall* YUI_mb_save_f)(uint32_t, int, uint32_t);
    short __stdcall GetAsyncKeyState(int vKey);
    typedef struct { uint16_t wButtons; uint8_t bLeftTrigger; uint8_t bRightTrigger; int16_t sThumbLX, sThumbLY, sThumbRX, sThumbRY; } YUI_XPAD;
    typedef struct { uint32_t dwPacketNumber; YUI_XPAD Gamepad; } YUI_XSTATE;
    uint32_t __stdcall XInputGetState(uint32_t dwUserIndex, YUI_XSTATE* pState);
]]);
function C.mb_init()
    local M = C.MB;
    if M.ok or (M.ok == false and os.clock() < (M.again or 0)) then return M.ok; end
    M.ok, M.looks = false, (M.looks or 0) + 1;                       -- (not found: looked for again, after 2 seconds, then 4, 8... It used to be given up for good)
    M.again = os.clock() + math.min(60, 2 ^ M.looks);
    if M.xs == nil then
        local ok, u = pcall(ffi.load, 'user32');
        M.user32 = ok and u or nil;
        for _, dll in ipairs({ 'xinput1_4', 'xinput1_3', 'xinput9_1_0' }) do   -- (an Xbox pad's triggers)
            local okx, x = pcall(ffi.load, dll);
            if okx and x then M.xin = x; break; end
        end
        M.xs = ffi.new('YUI_XSTATE');
    end
    local function find(pat, off)
        local r = nil;
        pcall(function() r = ashita.memory.find('FFXiMain.dll', 0, pat, off, 0); end);
        if r == nil or r == 0 then pcall(function() r = ashita.memory.find(0, 0, pat, off, 0); end); end
        return (r ~= nil and r ~= 0) and r or nil;
    end
    M.p_macro = find('8B0D????????E8????????8B4424105EC38B15????????68', 2);
    M.p_ctrl = find('A3????????EB??891D????????6A50E8', 1);
    if not M.p_macro then return false; end                          -- (the first one missing: no use looking for the rest)
    M.f_name = find('8B44240485C07C??83F8147D??8D1440C1E2052BD08D4C9104E8????????85C0', 0);
    M.f_line = find('8B44240485C07C??83F8147D??8B542408528D1440C1E2052BD08D4C9104E8????????C2080033C0C20800', 0);
    M.f_run = find('8A44240453563C018BF175??8A5C24108B4E040FBEC350E8', 0);
    M.f_stop = find('C781????????FFFFFFFFC3', 0);                    -- (FsMacroContainer::stopMacro: its "running" field's offset is in it)
    M.f_setline = find('53568B7424105785F68BD974??8B54241085D27C??83FA067D', 0);   -- (a macro's line: its 6 lines x 61 bytes, 60 letters)
    M.f_setname = find('568B74240885F68BD175??83C8FF5EC20400578BFE83C9FF33C0F2AEF7D1495F83F908', 0);   -- (its name: 8 letters)
    M.f_save = find('8B44240881EC600100008D542400568BF18B8C24680100005051528BCEE8', 0);   -- (the open page written to its mcr<n>.dat, as the game saves it)
    M.f_page = find('568BF1578B7C240C8B86C01D00008D04808D0C878B86BC1D00003BC1', 0);   -- (its setPage: the open page saved, another loaded)
    M.p_mfolder = find('8B86BC1D000068????????992BC28BCED1F850E8', 7);   -- (the folder the game passes to it)
    M.ok = (M.p_macro and M.f_name and M.f_line) and true or false;
    if M.ok then M.at = -9; end
    return M.ok;
end
-- the macro book and page now, as the game keeps them (its setPage: the book at +0x1DC0, the page x 2 at +0x1DB8)
function C.mb_bookpage()
    local o = C.mb_obj(C.MB.p_macro);
    if o == 0 then return nil; end
    local bk, pg = ashita.memory.read_int32(o + 0x1DC0), ashita.memory.read_int32(o + 0x1DB8);
    if bk == nil or pg == nil or bk < 0 or bk > 39 or pg < 0 or pg > 18 then return nil; end
    return bk + 1, math.floor(pg / 2) + 1;
end
function C.mb_obj(ptr)                                              -- (the object a pointer slot holds, 0 if none yet)
    if ptr == nil then return 0; end
    local a = ashita.memory.read_uint32(ptr);
    if a == nil or a == 0 then return 0; end
    return ashita.memory.read_uint32(a) or 0;
end
function C.mb_name(i)
    local M = C.MB;
    local o = C.mb_obj(M.p_macro);
    if o == 0 then return ''; end
    local r = ffi.cast('YUI_mb_name_f', M.f_name)(o, i);
    return (r ~= nil) and ffi.string(r) or '';
end
function C.mb_line(i, l)
    local M = C.MB;
    local o = C.mb_obj(M.p_macro);
    if o == 0 then return ''; end
    local r = ffi.cast('YUI_mb_line_f', M.f_line)(o, i, l);
    return (r ~= nil) and ffi.string(r) or '';
end
-- a macro line as text a command can take: its auto-translate words ({Accession}, {Cure IV}: 0xFD + 4 bytes + 0xFD in
-- the macro) made plain - in quotes when more than one word and not quoted already, as the game reads them
function C.mb_plain(ln)
    if JP.active then local r = JP.mb_plain(ln); if r then return r; end end   -- [JP]
    if not ln:find('\253', 1, true) then return ln; end
    local out, i = {}, 1;
    while true do
        local a = ln:find('\253', i, true);
        if a == nil or a + 5 > #ln or ln:byte(a + 5) ~= 253 then out[#out + 1] = ln:sub(i); break; end
        out[#out + 1] = ln:sub(i, a - 1);
        local seg = ln:sub(a, a + 5);
        local ok, t = pcall(function() return AshitaCore:GetChatManager():ParseAutoTranslate(seg, false); end);
        t = (ok and type(t) == 'string') and t or '';
        t = t:gsub('[%c\127-\255{}]', ''):gsub('^%s+', ''):gsub('%s+$', '');
        local before = table.concat(out);
        local _, nq = before:gsub('"', '');
        if t:find(' ', 1, true) and nq % 2 == 0 then t = '"' .. t .. '"'; end
        out[#out + 1] = t;
        i = a + 6;
    end
    return table.concat(out);
end
function C.mb_pline(id, l)                                          -- (a macro's line, its auto-translate words made plain - what it casts / uses is read from this:
    local ln = C.mb_line(id, l);                                     --  a {Berserk} macro's recast, kind and weapon skill were missed)
    local ok, pl = pcall(C.mb_plain, ln);
    return ok and pl or ln;
end
pcall(ffi.cdef, 'uint32_t __stdcall GetTickCount(void);');
function C.mb_now()                                                  -- (real seconds for a macro's waits: os.clock is the game's CPU time, which runs
    local ok, t = pcall(function() return ffi.C.GetTickCount(); end);   --  faster than the clock when its threads are busy - a <wait1> came too soon)
    return ok and (tonumber(t) / 1000) or os.clock();
end
function C.mb_run(mod, slot)                                        -- (mod 1 Ctrl, 2 Alt; slot 0..9: its lines played as the game plays them)
    local id = (mod - 1) * 10 + slot;
    local lines = {};
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_line, id, l);
        if ok and type(ln) == 'string' and ln:match('%S') then local okp, pl = pcall(C.mb_plain, ln); lines[#lines + 1] = okp and pl or ln; end
    end
    C.mb_play(lines);
end
function C.mb_play(lines)                                           -- (lines played as the game plays a macro's: <wait n>, /wait n)
    local M = C.MB;
    if #lines == 0 then return; end
    if M.dbg and M.queue and #M.queue > 0 then msg(string.format('[mb] %d line(s) left of the last macro: dropped (a new one took over)', #M.queue)); end
    M.queue, M.stwait, M.qnext = {}, nil, C.mb_now(); M.qt0, M.qc0 = M.qnext, os.clock();                -- (a macro already playing: this one takes over, as in the game)
    local d = 0;
    for _, ln in ipairs(lines) do
        local w = tonumber(ln:match('^%s*/wait%s+(%d+%.?%d*)'));     -- ("/wait 2": only a pause)
        if w then d = d + w + 0.1;
        else
            local tw = tonumber(ln:match('<wait%s*(%d+%.?%d*)>'));   -- ("... <wait 2>": the line, then a pause)
            local cmd = ln:gsub('%s*<wait%s*%d+%.?%d*>', '');
            M.queue[#M.queue + 1] = { d = d, cmd = cmd };
            local lc = ' ' .. cmd:lower() .. ' ';
            local ja = lc:find('/ja ', 1, true) or lc:find('/jobability ', 1, true) or lc:find('/pet ', 1, true);
            d = tw and (tw + (ja and 0.6 or 0.1)) or 0;                -- (the game's own wait doesn't count while a job ability's motion plays:
                                                                       --  a spell sent 1 s after one was refused - so after one, a little longer)
        end
    end
    pcall(C.mb_tick);                                                -- (what is due goes out as the button goes down, not a frame later)
end
-- ACTION BARS > edit a macro (right-click a button): its name and 6 lines written with the game's own functions and the
-- page saved as the game saves it (its mcr<n>.dat, checksum and all) - the game's macro menu shows the change too.
function C.mb_canedit()
    local M = C.MB;
    return C.mb_init() and M.f_setline and M.f_setname and M.f_save and M.p_mfolder and true or false;
end
function C.mb_write(id, name, lines)                                -- (id 0..19 on the open page; lines: 6 strings) - true when saved
    local M = C.MB;
    if not C.mb_canedit() then return false, 'not found in this game version'; end
    local o = C.mb_obj(M.p_macro);
    if o == 0 or id < 0 or id > 19 then return false, 'no macro page open'; end
    local mac = o + 4 + id * 380;
    local okw, er = pcall(function()
        ffi.cast('YUI_mb_setname_f', M.f_setname)(mac, name:sub(1, 8));
        for l = 0, 5 do ffi.cast('YUI_mb_setline_f', M.f_setline)(mac, l, (lines[l + 1] or ''):sub(1, 60)); end
        local fno = math.floor((ashita.memory.read_int32(o + 0x1DBC) or 0) / 2);
        local folder = ashita.memory.read_uint32(M.p_mfolder);
        ffi.cast('YUI_mb_save_f', M.f_save)(o, fno, folder);
    end);
    if not okw then return false, tostring(er); end
    M.at = -99;                                                      -- (its name and what it does read again)
    if C.MB_CD and C.MB_CD.what then C.MB_CD.what[id] = nil; end
    if M.wsn then M.wsn[id] = nil; end
    if C.MB_KIND then C.MB_KIND[id] = nil; end
    return true;
end
function C.mb_tidy_name(s)                                           -- (a name tidied: spaces trimmed, the first letter a capital; all one case
    s = tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ');   --  "MEIKYO" / "meikyo" -> "Meikyo"; mixed case kept: "ThirdEye")
    if not (s:match('%u') and s:match('%l')) then s = s:lower(); end
    return (s:gsub('^%l', string.upper));
end
function C.mb_tidy_page()                                            -- (every name on the open page tidied, the page saved once) - how many changed
    local M = C.MB;
    if not C.mb_canedit() then return nil, 'not found in this game version'; end
    local o = C.mb_obj(M.p_macro);
    if o == 0 then return nil, 'no macro page open'; end
    local n = 0;
    local okw, er = pcall(function()
        for id = 0, 19 do
            local okn, nm = pcall(C.mb_name, id);
            nm = okn and nm or '';
            local t = C.mb_tidy_name(nm);
            if t ~= nm then ffi.cast('YUI_mb_setname_f', M.f_setname)(o + 4 + id * 380, t:sub(1, 8)); n = n + 1; end
        end
        if n > 0 then
            local fno = math.floor((ashita.memory.read_int32(o + 0x1DBC) or 0) / 2);
            ffi.cast('YUI_mb_save_f', M.f_save)(o, fno, ashita.memory.read_uint32(M.p_mfolder));
        end
    end);
    if not okw then return nil, tostring(er); end
    M.at = -99;                                                      -- (the names read again)
    return n;
end
C.ME = nil;                                                          -- (the macro being edited: { id, book, page, name = {s}, lines = { {s} x 6 }, raw, plain })
function C.mb_load(id)                                               -- (the macro as it is, to edit)
    local M = C.MB;
    if not C.mb_canedit() then return nil; end
    local bk, pg = C.mb_bookpage();
    local E = { id = id, book = bk, page = pg, raw = {}, plain = {}, lines = {} };
    local okn, nm = pcall(C.mb_name, id);                          -- (the safe read: an empty name comes back as nothing - read as '', or the game crashed)
    E.name = { okn and nm or (M.names[id] or '') };
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_line, id, l);
        ln = (ok and type(ln) == 'string') and ln or '';
        local okp, pl = pcall(C.mb_plain, ln);
        E.raw[l + 1], E.plain[l + 1] = ln, okp and pl or ln;
        E.lines[l + 1] = { E.plain[l + 1] };
    end
    E.name0 = E.name[1];
    JP.me_open(E);   -- [JP]
    return E;
end
function C.mb_save(E)                                                -- (a line left as it was keeps its auto-translate words)
    local t = {};
    for l = 1, 6 do t[l] = (E.lines[l][1] == E.plain[l]) and E.raw[l] or E.lines[l][1]; end
    return C.mb_write(E.id, JP.me_name(E.name[1]), JP.me_lines(E, t));
end
function C.mb_edit_open(id)                                          -- (in the /omni window, with its picture)
    EDIT.on = false; C.OB.sel = id; C.OB.hud.show('Edit buttons');
end
-- /yui dragdebug: for 15 seconds, while the mouse button is down, each window notes why it was put back (kept on the
-- screen, placed by something else, fixed, no-move) and whether it was the one under the mouse; then a line for each.
function C.dd_note(k, what)
    local D = C.DD;
    if not D then return; end
    local r = D[k];
    if not r then r = {}; D[k] = r; end
    r[what] = (r[what] or 0) + 1;
end
function C.dd_copy(out)                                              -- (a report where it can be had with the chat off the screen: the clipboard, and a file)
    local nl_ = string.char(10);
    local txt = 'OmniUI ' .. tostring(addon.version) .. nl_ .. table.concat(out, nl_);
    pcall(function() if imgui.SetClipboardText then imgui.SetClipboardText(txt); end end);
    pcall(function()
        local f = io.open((addon.path:gsub('[' .. string.char(92) .. '/]+$', '')) .. string.char(92) .. 'omniui-debug.txt', 'w');
        if f then f:write(txt, nl_); f:close(); end
    end);
end
function C.dd_report()
    local D = C.DD;
    C.DD, C.DD_T = nil, nil;
    if not D then return; end
    local out = {};
    local function say(t) out[#out + 1] = tostring(t); msg(t); end
    local any = false;
    for k, r in pairs(D) do
        if (r.grab or 0) > 0 or (r.under or 0) > 0 then
            any = true;
            local sz = WATCH.size and WATCH.size[k];
            say(string.format('Drag %s: under the mouse %d frames, covered by something else %d | put back: screen edge %d, placed %d, all windows %d, moved %d, fixed %d, no-move %d | now %s,%s size %sx%s',
                tostring(k):gsub('_x$', ''), r.grab or 0, r.under or 0, r.clamp or 0, r.one or 0, r.all or 0, r.moved or 0, r.fixed or 0, r.nomove or 0,
                tostring(cfg[k]), tostring(cfg[(k:gsub('_x$', '_y'))]), tostring(sz and math.floor(sz[1])), tostring(sz and math.floor(sz[2]))));
        end
    end
    if not any then say('Drag debug: the mouse button was never down over a OmniUI window. (Was it held on the piece?)'); end
    local W, H = C.screen();
    local ds_ = imgui.GetIO().DisplaySize;
    local mp_ = imgui.GetIO().MousePos;
    say(string.format('Drag debug: screen %dx%d (ImGui %sx%s), mouse %s,%s, Edit Mode %s, locked %s, forcing %s, resize grip %s / %s, party grow up %s (bottom %s, set %s), alliances anchored %s, mode %s',
        W, H, tostring(ds_ and math.floor(ds_.x)), tostring(ds_ and math.floor(ds_.y)), tostring(mp_ and math.floor(mp_.x)), tostring(mp_ and math.floor(mp_.y)),
        tostring(EDIT.on), tostring(cfg.locked), tostring(WATCH.move), tostring(EDIT.rs ~= nil), tostring(EDIT.rs_hot), tostring(cfg.party_up), tostring(cfg.party_bot),
        tostring(ALLY.py_set), tostring(cfg.ally_anchor), tostring(cfg.target_fx)));
    say(string.format('Resolution changes this session: %d (last %s) | Follow the resolution %s | noted size %sx%s', (C.RES and C.RES.n) or 0, tostring(C.RES and C.RES.last), tostring(cfg.res_follow ~= false), tostring(cfg.res_w), tostring(cfg.res_h)));
    say(string.format('Chat: at %s,%s size %sx%s | combat log on %s joined %s | third chat %s joined %s | big %s', tostring(cfg.chat_x), tostring(cfg.chat_y), tostring(cfg.chat_w),
        tostring(cfg.chat_h), tostring(cfg.chat_split), tostring(cfg.chat_link), tostring(cfg.chat3), tostring(cfg.chat3_link), tostring(C.bigchat)));
    C.dd_copy(out);
    msg('Drag debug done: the report is copied - paste it (Ctrl V) in Discord. Also saved as omniui-debug.txt in the OmniUI folder.');
end
-- The AFK screen: after a while with no key, button or mouse move (GENERAL > AFK SCREEN, 5 minutes by default), or at
-- once with /afk, the game is dimmed and a calm screen shows the time, Vana'diel's day and hour, the zone and its
-- weather, and a card for each tell and party invite that comes in. Any key, button or mouse move brings the game back,
-- and the chat says what came while you were away. Not while you fight, are knocked out or in a cutscene.
C.AFK = { on = false, last = os.clock(), alerts = {} };
C.AFK_SKIP = { [9] = true, [16] = true, [17] = true, [18] = true, [91] = true, [92] = true, [164] = true, [165] = true };
function C.afk_input(src, e)                                         -- (a key, a button, a mouse move: you're here)
    local A = C.AFK;
    if src == 'k' and e then                                         -- (not Alt / Ctrl / Shift / Win / Tab on their own - an Alt+Tab
        local wp, lp = tonumber(e.wparam) or 0, tonumber(e.lparam) or 0;   --  away isn't you coming back - and not a key let go)
        if C.AFK_SKIP[wp] or lp >= 2147483648 or lp < 0 then return; end
    elseif (src == 'x' or src == 'd') and e then                     -- (a button let go, or a pad's hat at rest)
        local st = tonumber(e.state) or 0;
        if st == 0 or st == -1 or st == 65535 or st == 4294967295 then return; end
        local b = tonumber(e.button) or 0;                           -- (DirectInput: under 32 = the sticks and triggers, which drift by a
        if src == 'd' and (b < 32 or (b >= 48 and st < 128)) then return; end   --  few points all the time; 32 the D-pad; 48 up the buttons)
    end
    A.last = os.clock();
    if A.on and os.clock() > (A.calm or 0) then C.afk_stop(); end
end
function C.afk_can()                                                 -- (only when nothing needs you: idle, alive, no cutscene)
    local st = 0;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local me = mm:GetParty():GetMemberTargetIndex(0) or 0;
        if me ~= 0 then st = mm:GetEntity():GetStatus(me) or 0; end
    end);
    if st == 1 or st == 2 or st == 3 or st == 4 then return false; end
    if C.UI and C.UI.open then return false; end
    return true;
end
function C.afk_start(manual)
    local A = C.AFK;
    A.on, A.t0, A.alerts, A.fade = true, os.clock(), {}, 0;
    A.calm = os.clock() + (manual and 1.5 or 0.3);                    -- (the key that typed /afk, or the last frame's move, doesn't wake it)
    A.fin = manual and 1.0 or 3.0;                                     -- (its fade-in: slow, never a snap)
    A.nt, A.ni = 0, 0;                                                 -- (every tell and invite, for the chat line - cards drop off past six)
    A.mx, A.my = nil, nil;
end
function C.afk_stop()
    local A = C.AFK;
    if not A.on then return; end
    A.on = false;
    local tells, inv = A.nt or 0, A.ni or 0;
    if tells + inv > 0 then
        local p = {};
        if tells > 0 then p[#p + 1] = (JP.fmt and JP.fmt('%d tells', tells)) or (tells .. (tells == 1 and ' tell' or ' tells')); end   -- [JP]
        if inv > 0 then p[#p + 1] = (JP.fmt and JP.fmt('%d party invites', inv)) or (inv .. (inv == 1 and ' party invite' or ' party invites')); end   -- [JP]
        msg((JP.fmt and JP.fmt('While you were away: %s.', table.concat(p, JP.active and '、' or ', '))) or ('While you were away: ' .. table.concat(p, ', ') .. '.'));   -- [JP]
    end
end
function C.afk_alert(kind, who, text)                                -- (a tell or an invite while the screen is up: a card)
    local A = C.AFK;
    if not A.on then return; end
    if kind == 'tell' then A.nt = (A.nt or 0) + 1; else A.ni = (A.ni or 0) + 1; end
    who = who or '?';
    for i, a in ipairs(A.alerts) do                                    -- (the same person again: their one card, its count up, the newest words)
        if a.kind == kind and a.who == who then
            table.remove(A.alerts, i);
            a.n, a.text, a.at = (a.n or 1) + 1, text or a.text, os.time();
            table.insert(A.alerts, 1, a);
            return;
        end
    end
    table.insert(A.alerts, 1, { kind = kind, who = who, text = text or '', at = os.time(), n = 1 });
    while #A.alerts > 6 do table.remove(A.alerts); end
end
function C.afk_front()                                               -- (is the game the window in front? asked 4 times a second)
    local A = C.AFK;
    local now = os.clock();
    if A.front_t and now - A.front_t < 0.25 then return A.front; end
    A.front_t = now;
    local ok, r = pcall(function()
        local ffi = require('ffi');
        if not C.AFK_FFI then
            pcall(ffi.cdef, 'void* GetForegroundWindow(void); unsigned long GetWindowThreadProcessId(void* h, unsigned long* p); unsigned long GetCurrentProcessId(void);');
            C.AFK_FFI = ffi.new('unsigned long[1]');
        end
        C.AFK_FFI[0] = 0;
        ffi.C.GetWindowThreadProcessId(ffi.C.GetForegroundWindow(), C.AFK_FFI);
        return tonumber(C.AFK_FFI[0]) == tonumber(ffi.C.GetCurrentProcessId());
    end);
    A.front = (not ok) or r;                                         -- (can't tell: as before, the mouse counts)
    return A.front;
end
function C.afk_clock(t)                                             -- (the time: 22:38, or 10:38 + PM with the 12-hour clock)
    if cfg.afk_12h then return tostring(tonumber(os.date('%I', t)) or 12) .. os.date(':%M', t), os.date('%p', t); end
    return os.date('%H:%M', t), nil;
end
function C.afk_tell(mode, raw)                                       -- (text_in: an incoming tell, "Name>> words")
    if not C.AFK.on or mode ~= 12 then return; end
    local s = raw;
    pcall(function() local p = AshitaCore:GetChatManager():ParseAutoTranslate(raw, true); if p then s = p; end end);
    s = clean(s) or s;
    local who, words = s:match('^%s*%(?([%w_]+)%)?%s*>>%s*(.*)$');
    if not who then who, words = s:match('^%s*([%w_]+)%s*:%s*(.*)$'); end
    C.afk_alert('tell', who or 'Tell', words or s);
end
function C.afk_frame()
    local A = C.AFK;
    local now = os.clock();
    pcall(function()                                                 -- (the mouse moved, or a button is down: you're here)
        local io = imgui.GetIO();
        local mp = io.MousePos;
        local mx, my = mp and mp.x, mp and mp.y;
        if mx and (math.abs(mx) > 100000 or math.abs(my) > 100000) then mx = nil; end   -- (no mouse: the game lost focus - an Alt+Tab, not a move)
        if not C.afk_front() then mx = nil; end                      -- (another window in front: the mouse is busy there, not with the game)
        if not mx then A.mx, A.my = nil, nil; end
        if mx and (A.mx == nil or math.abs(mx - A.mx) > 2 or math.abs(my - A.my) > 2) then
            if A.mx ~= nil then C.afk_input(); end
            A.mx, A.my = mx, my;
        end
        if mx and (imgui.IsMouseDown(0) or imgui.IsMouseDown(1)) then C.afk_input(); end
    end);
    if not A.on then
        local mins = math.max(1, math.min(60, tonumber(cfg.afk_min) or 5));
        if cfg.afk_auto ~= false and now - A.last > mins * 60 and C.afk_can() then C.afk_start(false); end
        return;
    end
    if not C.afk_can() and (C.UI == nil or not C.UI.open) then C.afk_stop(); return; end   -- (a fight, a cutscene: the game back at once)
    A.fade = math.min(1, (A.fade or 0) + (imgui.GetIO().DeltaTime or 0.016) / (A.fin or 1));
    local f = A.fade * A.fade * (3 - 2 * A.fade);                     -- (eased in and out)
    local W, H = C.screen();
    local ds = imgui.GetIO().DisplaySize;
    imgui.SetNextWindowPos({ 0, 0 }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ ds.x, ds.y }, ImGuiCond_Always);
    local fl = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoInputs,
        ImGuiWindowFlags_NoBackground, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoScrollbar);
    if imgui.Begin('##yui_afk', { true }, fl) then
        local fg = nil;
        pcall(function() fg = imgui.GetForegroundDrawList(); end);
        if fg then
            local k = math.max(0.6, H / 1080);
            ;
            local AC = NEON2;              -- (the mode's colour: gold, or Vex's pink)
            local AC2 = NEON;  -- (and its second: azure, or violet)
            local function c(t, a) return U4(t[1], t[2], t[3], (a or 1) * f); end
            local muted = { 0.62, 0.59, 0.72 };
            local white = { 0.94, 0.92, 0.97 };
            local mine = false;                                      -- (Mandy running about under the moon, omniafk.lua; switched off or broken: the game dimmed right down)
            if C.OB.afk and not A.bad then
                local okm_, r_ = pcall(C.OB.afk.scene, fg, W, H, k, f, A);
                if okm_ then mine = r_; else A.bad = true; if YUI_ERRLOG then YUI_ERRLOG('omniafk', r_); end end
            end
            if not mine then DL.RF(fg, 0, 0, W, H, U4(0.022, 0.051, 0.098, 0.84 * f)); end
            local hush = mine;                                       -- (her place has words of its own)
            local function txt(size, x, y, col, str, centre, gap)                    -- (YunaUI's font at that size, a dark edge)
                if hush then return 0, 0; end
                local pushed = sized('chat', size);
                local w_ = gap and spaced_w(str, gap) or (tonumber((imgui.CalcTextSize(str))) or 0);
                local x_ = centre and (x - w_ / 2) or x;
                if gap then
                    spaced(fg, x_ + 1, y + 1, str, U4(0, 0, 0, 0.6 * f), gap);
                    spaced(fg, x_, y, str, col, gap);
                else
                    DL.T(fg, x_ + 1, y + 1, U4(0, 0, 0, 0.6 * f), str);
                    DL.T(fg, x_, y, col, str);
                end
                local h_ = imgui.GetTextLineHeight();
                unsized(pushed);
                return w_, h_;
            end
            local m = 40 * k;
            txt(15 * k, m, m, c(muted), 'OMNI UI', false, 3 * k);
            local away = math.floor(now - (A.t0 or now));
            local aw = (away >= 3600) and ((JP.fmt and JP.fmt('AWAY  %d:%02d:%02d', math.floor(away / 3600), math.floor(away / 60) % 60, away % 60)) or string.format('AWAY  %d:%02d:%02d', math.floor(away / 3600), math.floor(away / 60) % 60, away % 60))   -- [JP]
                or ((JP.fmt and JP.fmt('AWAY  %d:%02d', math.floor(away / 60), away % 60)) or string.format('AWAY  %d:%02d', math.floor(away / 60), away % 60));   -- [JP]
            local cx, cy = W / 2, H * 0.30;
            local ch = 0;
            local tstr, ampm = C.afk_clock();
            if mine then ch = 0;
            elseif fonts.light and YUI_NEWFONT(fonts.light) and push_font(fonts.light, 128 * k) then   -- (the time, big and thin)
                local tw = tonumber((imgui.CalcTextSize(tstr))) or 0;
                DL.T(fg, cx - tw / 2 + 1, cy + 2, U4(0, 0, 0, 0.30 * f), tstr);
                DL.T(fg, cx - tw / 2, cy, c(white), tstr);
                ch = imgui.GetTextLineHeight();
                imgui.PopFont();
                if ampm then txt(22 * k, cx + tw / 2 + 10 * k, cy + ch * 0.62, c(muted), ampm, false, 2 * k); end   -- (AM / PM, small, beside it)
            else
                local tw_, ch_ = txt(110 * k, cx, cy, c(white), tstr, true);
                ch = ch_;
                if ampm then txt(22 * k, cx + tw_ / 2 + 10 * k, cy + ch * 0.62, c(muted), ampm, false, 2 * k); end
            end
            local ly = cy + ch + 14 * k;
            local breath = 0.75 + 0.25 * math.sin(now * 1.2);
            if not mine then DL.RF(fg, cx - 150 * k, ly, cx + 150 * k, ly + math.max(1, 1.5 * k), c(AC, 0.85 * breath)); end
            local vt = (os.time() - 1009810800) * 25;
            local hr, mn = math.floor(vt / 3600) % 24, math.floor(vt / 60) % 60;
            local d = C.VDAYS and C.VDAYS[math.floor(vt / 86400) % 8 + 1] or { 'Vana\'diel', AC };
            local _, h2 = txt(20 * k, cx, ly + 16 * k, c(d[2]), string.format('%s  %02d:%02d', (JP.active and JP.t and JP.t(d[1])) or d[1]:upper(), hr, mn), true, 4 * k);   -- [JP]
            local zone = '';
            pcall(function() zone = C.zone_name(AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0)) or ''; end);
            local wx = C.AMB and C.AMB.wx or 0;
            local wn = C.WXNAME and C.WXNAME[wx] or nil;
            if wn and JP.wx then wn = JP.wx(wn); end   -- [JP]
            local line = zone .. ((wn and zone ~= '') and ('  -  ' .. wn) or (wn or ''));
            local ny = ly + 16 * k + h2 + 10 * k;
            if line ~= '' then
                local _, h3 = txt(17 * k, cx, ny, c(muted), line, true);
                ny = ny + h3 + 8 * k;
            end
            txt(13 * k, cx, ny, c(muted, 0.75), aw, true, 3 * k);         -- (how long you've been away)
            if mine then
                hush = false;
                local okm_, r_ = pcall(C.OB.afk.front, fg, W, H, f, tstr, ampm, ('%s %02d:%02d'):format(d[1], hr, mn), line, aw);
                if not okm_ then A.bad = true; if YUI_ERRLOG then YUI_ERRLOG('omniafk', r_); end end
            end
            -- the cards: newest first, up to six, in rows of three
            local n = #A.alerts;
            local cw, chh, gap = 250 * k, 66 * k, 12 * k;
            local per = math.min(3, math.max(1, n));
            local top = mine and H * (C.OB.afk.cards or 0.80) or ny + 56 * k;
            for i, a in ipairs(A.alerts) do
                local row, col = math.floor((i - 1) / 3), (i - 1) % 3;
                local inrow = math.min(3, n - row * 3);
                local x0 = cx - (inrow * cw + (inrow - 1) * gap) / 2 + col * (cw + gap);
                local y0 = top + row * (chh + gap);
                local inv = a.kind == 'invite';
                local ac = inv and AC or AC2;
                local cnt = a.n or 1;
                for j = math.min(cnt - 1, 2), 1, -1 do                -- (more than one from them: the cards under it peek out, a small stack)
                    local ix, oy = 10 * k * j, 6 * k * j;
                    DL.RF(fg, x0 + ix, y0 + oy, x0 + cw - ix, y0 + chh + oy, U4(0.061, 0.141, 0.269, (0.92 - 0.2 * j) * f), 6 * k);
                    DL.R(fg, x0 + ix, y0 + oy, x0 + cw - ix, y0 + chh + oy, c(ac, 0.42 - 0.12 * j), 6 * k, C.rall, math.max(1, 1.0 * k));
                end
                DL.RF(fg, x0, y0, x0 + cw, y0 + chh, U4(0.055, 0.127, 0.242, 0.92 * f), 6 * k);
                DL.R(fg, x0, y0, x0 + cw, y0 + chh, c(ac, 0.45), 6 * k, C.rall, math.max(1, 1.0 * k));
                local head = inv and ((cnt > 1) and ((JP.fmt and JP.fmt('%d PARTY INVITES', cnt)) or (cnt .. ' PARTY INVITES')) or (JP.t and JP.t('PARTY INVITE') or 'PARTY INVITE')) or ((cnt > 1) and ((JP.fmt and JP.fmt('%d TELLS', cnt)) or (cnt .. ' TELLS')) or (JP.t and JP.t('TELL') or 'TELL'));   -- [JP]
                txt(10 * k, x0 + 12 * k, y0 + 8 * k, c(ac), head .. '   ' .. table.concat({ C.afk_clock(a.at) }, ' '), false, 2 * k);
                txt(15 * k, x0 + 12 * k, y0 + 22 * k, c(white), a.who);
                local s_ = inv and 'invited you to their party' or a.text;
                do                                                 -- (a long tell: cut with dots to the card's width)
                    local pushed = sized('chat', 13 * k);
                    local room = cw - 24 * k;
                    if (tonumber((imgui.CalcTextSize(s_))) or 0) > room then
                        while #s_ > 3 and (tonumber((imgui.CalcTextSize(s_ .. '...'))) or 0) > room do s_ = s_:sub(1, -2); end
                        s_ = s_ .. '...';
                    end
                    unsized(pushed);
                end
                txt(13 * k, x0 + 12 * k, y0 + 43 * k, c(muted), s_);
            end
            local hint = n > 0 and 'Move the mouse or press any key to come back' or 'Move the mouse or press any key to come back  -  tells and invites will show here';
            local ha = 1 - math.max(0, math.min(1, (now - (A.t0 or now) - 6) / 1.5));   -- (shown 6 seconds, then fades: it sat on the chat)
            if ha > 0 then txt(14 * k, cx, H * (mine and 0.955 or 0.80), c(mine and white or muted, 0.85 * ha), hint, true); end
        end
    end
    imgui.End();
end
-- The in-game updater (yunaui_update.lua): a few seconds after loading it asks GitHub for the newest release; a newer
-- one shows a card - what's new, UPDATE / LATER / SKIP - and UPDATE downloads the changed files, swaps them in and
-- reloads. GENERAL > UPDATES: the check on / off, Check now, Go back to the version before.
function C.upd_frame()
    local U = C.UPD;
    if U == nil then                                                 -- (loaded once; false when it isn't there or can't run here)
        C.UPD = false;
        local ok_, m_ = pcall(dofile, (addon.path:gsub('[\\/]+$', '')) .. '\\omniupdate.lua');
        if not ok_ or type(m_) ~= 'table' or not m_.can() then return; end
        m_.init({ cfg = cfg, save = save, msg = msg, version = addon.version, root = addon.path,
            reload = function() if C.GM and C.GM.keep then pcall(C.GM.keep); end pcall(function() AshitaCore:GetChatManager():QueueCommand(1, '/addon reload omniui'); end); end });
        C.UPD, C.UPD_T0 = m_, os.clock();
        return;
    end
    if not U then return; end
    if U.use then U.use(cfg); end                                    -- (another character: what it put off or skipped is its own)
    if C.UPD_T0 and os.clock() - C.UPD_T0 > 6 then C.UPD_T0 = nil; end   -- (when the game has settled)
    if not C.UPD_T0 then pcall(U.tick); end
    if (C.AFK and C.AFK.on) then return; end
        U.D = U.D or { O = C.OB, H = C.OB.hud, DL = DL, U4 = U4, screen = C.screen, editing = function() return EDIT.on; end, copy = function(v) return C.LAYOUT.clip_set(v); end };
        U.card(U.D);
        return;
end
-- A thank-you card, shown ONCE (a new install, or the first load after this update) and never again: YunaUI is free;
-- support on Ko-fi means more time for fixes, help and updates. Never over a fight, the update card, the guide or Edit
-- Mode; a quiet moment after the login. /yui thanks shows it again. The Ko-fi heart at the top of /yui stays for later.
C.TY = { t0 = nil };
function C.ty_frame()
    if cfg.thanks_v1 == true and not C.TY.force then return; end
    if cfg.welcomed ~= true then return; end                         -- (a brand new player: the first-launch steps first)
    if (EDIT and (EDIT.on)) or (C.AFK and C.AFK.on) then return; end
    if C.UPD and C.UPD.state and C.UPD.state ~= 'idle' and C.UPD.state ~= 'checking' then return; end   -- (the update card first)
    local st_ = 0;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        st_ = tonumber(mm:GetEntity():GetStatus(mm:GetParty():GetMemberTargetIndex(0) or 0)) or 0;
    end);
    if st_ == 1 and not C.TY.force then C.TY.t0 = os.clock(); return; end   -- (fighting: later, when it's calm)
    C.TY.t0 = C.TY.t0 or os.clock();
    if os.clock() - C.TY.t0 < 20 and not C.TY.force then return; end   -- (20 s after the login, not the first thing seen)
    local function T(s) return (JP.t and JP.t(s)) or s; end
    local function done_()
        cfg.thanks_v1, C.TY.force = true, nil;
        pcall(save);
    end
    local ps = C.ps or 1;
    local SW, SH = C.screen();
    local PW = math.max(420, 460 * ps);
    imgui.SetNextWindowPos({ SW / 2 - PW / 2, SH * 0.16 }, ImGuiCond_Appearing);
    imgui.SetNextWindowSize({ PW, 0 }, ImGuiCond_Always);
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0.037, 0.085, 0.161, 0.96 });
    imgui.PushStyleColor(ImGuiCol_Border, { PANEL.GOLD[1], PANEL.GOLD[2], PANEL.GOLD[3], 0.55 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 10 * ps);
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 6 * ps);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 18 * ps, 16 * ps });
    if imgui.Begin('##yui_thanks', { true }, bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing)) then
        local dl = imgui.GetWindowDrawList();
        local pushed = sized('chat', 15 * ps);
        local x, y = imgui.GetCursorScreenPos();
        spaced(dl, x, y, T('THANK YOU FOR USING OMNIUI'), U4(PANEL.GOLD[1], PANEL.GOLD[2], PANEL.GOLD[3], 1), 2 * ps);
        imgui.Dummy({ 10, imgui.GetTextLineHeight() + 4 * ps });
        unsized(pushed);
        local pb_ = sized('chat', 14 * ps);
        imgui.PushTextWrapPos(imgui.GetCursorPosX() + PW - 36 * ps);
        local GREY, WHITE = { 0.62, 0.60, 0.70, 1 }, { 0.92, 0.91, 0.95, 1 };
        imgui.TextColored(WHITE, T('OmniUI is built on OmniUI by Omni, which is free - every part of it, for everyone.'));
        imgui.Dummy({ 4, 6 * ps });
        imgui.TextColored(WHITE, T('OmniUI is made and looked after by one person. Support on their Ko-fi turns into more time for it: quicker fixes, help when something breaks, and new updates.'));
        imgui.Dummy({ 4, 6 * ps });
        imgui.TextColored(GREY, T('Completely optional - nothing changes either way. This card only shows once.'));
        imgui.Dummy({ 4, 12 * ps });
        local bw = (imgui.GetContentRegionAvail() - 8 * ps) / 2;
        if accent_button(T('SUPPORT ON KO-FI') .. '##yui_tyk', { bw, 0 }) then
            local ok_ = false;
            pcall(function() ok_ = vana.system.open_url(PANEL.KOFI) and true or false; end);
            if not ok_ then pcall(function() ashita.misc.open_url(PANEL.KOFI); ok_ = true; end); end
            if not ok_ and imgui.SetClipboardText and pcall(imgui.SetClipboardText, PANEL.KOFI) then msg('Ko-fi link copied: paste it in your browser.'); end
            done_();
        end
        if imgui.IsItemHovered() then YUI_TIP(T('Opens  in your browser.')); end
        imgui.SameLine(0, 8 * ps);
        if accent_button(T('CLOSE') .. '##yui_tyc', { bw, 0 }, true) then done_(); end
        imgui.Dummy({ 4, 6 * ps });
        imgui.TextColored(GREY, T('The Ko-fi heart at the top of /omni is there if you ever want it later.'));
        imgui.PopTextWrapPos();
        unsized(pb_);
    end
    imgui.End();
    imgui.PopStyleVar(3);
    imgui.PopStyleColor(2);
end
function C.mb_editor()                                               -- (the panel: Ctrl 3 - its name, its 6 lines, TEST / SAVE / CANCEL)
    local E = C.ME;
    if not E then return; end
    local ps = C.ps or 1;
    local SW, SH = C.screen();
    local PW = math.max(540, 600 * ps);
    imgui.SetNextWindowPos({ SW / 2 - PW / 2, SH * 0.28 }, ImGuiCond_Appearing);
    imgui.SetNextWindowSize({ PW, 0 }, ImGuiCond_Always);
    imgui.PushStyleColor(ImGuiCol_WindowBg, { 0.037, 0.085, 0.161, 0.96 });
    imgui.PushStyleColor(ImGuiCol_Border, { NEON2[1], NEON2[2], NEON2[3], 0.8 });
    imgui.PushStyleColor(ImGuiCol_FrameBg, { 0.061, 0.141, 0.269, 1 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 10 * ps);
    imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 6 * ps);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 16 * ps, 14 * ps });
    local open = { true };
    local row = (E.id >= 10) and 'ALT' or 'CTRL';
    local key = tostring((E.id % 10 + 1) % 10);
    local jpf_ = JP.active and JP.me_font and JP.me_font();   -- [JP]
    if imgui.Begin('##yui_medit', open, bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings)) then
        local pushed = sized('chat', 15 * ps);
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        spaced(dl, x, y, 'EDIT MACRO  .  ' .. row .. ' ' .. key, U4(NEON2[1], NEON2[2], NEON2[3], 1), 2 * ps);
        imgui.Dummy({ 10, imgui.GetTextLineHeight() + 2 });
        unsized(pushed);
        if E.book then imgui.TextColored({ 0.62, 0.60, 0.72, 1 }, string.format('Book %d  .  Page %d', E.book, E.page)); end
        imgui.Dummy({ 4, 6 });
        local LC = (tonumber((imgui.CalcTextSize('Line 6'))) or 40) + 18;   -- (the labels' column)
        imgui.TextColored({ 0.70, 0.68, 0.80, 1 }, 'Name');
        imgui.SameLine(LC);
        imgui.PushItemWidth(180);
        imgui.InputText('##yui_mename', E.name, JP.active and 33 or 9);   -- [JP]
        imgui.PopItemWidth();
        imgui.SameLine(0, 10 * ps);                                  -- (TIDY NAMES: every name on this page neat - "MEIKYO" -> "Meikyo")
        if accent_button('TIDY NAMES##yui_metidy', { 0, 0 }, true, true) then
            local bk, pg = C.mb_bookpage();
            if bk ~= E.book or pg ~= E.page then
                E.err = 'The macro page changed - open the macro again to edit it.';
            else
                local n, er = C.mb_tidy_page();
                if n then
                    E.name[1] = C.mb_tidy_name(E.name[1]); E.err = nil;
                    msg(n > 0 and string.format('Macro names tidied: %d changed on this page.', n) or 'Macro names: already tidy.');
                else E.err = 'Not tidied: ' .. tostring(er); end
            end
        end
        if imgui.IsItemHovered() then YUI_TIP('Tidy every macro name on this page (Ctrl and Alt):\nspaces trimmed, first letter a capital - "MEIKYO" becomes "Meikyo".\nNames already in mixed case (ThirdEye) keep their capitals.'); end
        imgui.Dummy({ 4, 6 });
        for l = 1, 6 do
            imgui.TextColored({ 0.70, 0.68, 0.80, 1 }, 'Line ' .. l);
            imgui.SameLine(LC);
            imgui.PushItemWidth(-1);
            imgui.InputText('##yui_meline' .. l, E.lines[l], math.max(JP.active and 181 or 61, #E.plain[l] + 1));   -- [JP]   -- (room for a line whose auto-translate words, made plain, run past 60: not cut short)
            imgui.PopItemWidth();
        end
        if E.err then imgui.TextColored({ 1, 0.45, 0.50, 1 }, E.err); end
        imgui.TextColored({ 0.55, 0.53, 0.64, 1 }, 'Name: up to 8 letters.  Lines: up to 60.');
        imgui.Dummy({ 4, 6 * ps });
        local bw = (imgui.GetContentRegionAvail() - 16 * ps) / 3;
        local function lines_out()                                  -- (a line left as it was keeps its auto-translate words)
            local t = {};
            for l = 1, 6 do t[l] = (E.lines[l][1] == E.plain[l]) and E.raw[l] or E.lines[l][1]; end
            return t;
        end
        if accent_button('TEST##yui_metest', { bw, 0 }, true) then
            local t = {};
            for l = 1, 6 do if E.lines[l][1]:match('%S') then t[#t + 1] = E.lines[l][1]; end end
            pcall(C.mb_play, t);
        end
        imgui.SameLine(0, 8 * ps);
        if accent_button('SAVE##yui_mesave', { bw, 0 }) then
            local bk, pg = C.mb_bookpage();
            if bk ~= E.book or pg ~= E.page then
                E.err = 'The macro page changed - open the macro again to edit it.';
            else
                local ok, er = C.mb_write(E.id, JP.me_name(E.name[1]), JP.me_lines(E, lines_out()));   -- [JP]
                if ok then msg(string.format('Macro %s %s saved.', row, key)); C.ME = nil;
                else E.err = 'Not saved: ' .. tostring(er); end
            end
        end
        imgui.SameLine(0, 8 * ps);
        if accent_button('CANCEL##yui_mecancel', { bw, 0 }, true) or imgui.IsKeyPressed(ImGuiKey_Escape or 0x1B) then C.ME = nil; end
    end
    imgui.End();
    if jpf_ then pcall(imgui.PopFont); end   -- [JP]
    imgui.PopStyleVar(3);
    imgui.PopStyleColor(3);
    if not open[1] then C.ME = nil; end
end
C.MB_TCMD = { ma = true, magic = true, ja = true, jobability = true, ws = true, weaponskill = true, ra = true, ranged = true,
    item = true, pet = true, ta = true, target = true, na = true, ninjutsu = true,
    assist = true, as = true };                                      -- (lines the game sends as a macro's: its sub target arrow works - /assist too: typed, it only
                                                                     --  worked on someone engaged)
function C.mb_hasst(mod, slot)                                      -- (does this macro pick a sub target - <st>, <stal>, <stnpc>, <stpc>, <stpt>?)
    local id = (mod - 1) * 10 + slot;
    for l = 0, 5 do
        local ok, ln = pcall(C.mb_line, id, l);
        if ok and type(ln) == 'string' then
            local b = ln:gsub('"[^"]*"', '');
            if b:find('<st>', 1, true) or b:find('<stal>', 1, true) or b:find('<stnpc>', 1, true) or b:find('<stpc>', 1, true) or b:find('<stpt>', 1, true) then return true; end
        end
    end
    return false;
end
function C.mb_assist(line)                                          -- (/assist: the game asks the server, which only answers for someone engaged -
    local ok, r = pcall(function()                                   --  the client already knows who anyone is looking at, so target that; false: the game's own)
        local mm = AshitaCore:GetMemoryManager();
        local ent, party = mm:GetEntity(), mm:GetParty();
        local arg = (line:gsub('"', ''):match('^%s*/%a+%s+(%S+)') or '<t>'):lower();
        local who = 0;
        if arg == '<t>' then who = mm:GetTarget():GetTargetIndex(0) or 0;
        elseif arg:match('^<p%d>$') then who = party:GetMemberTargetIndex(tonumber(arg:match('%d'))) or 0;
        elseif arg:match('^<a[12]%d>$') then
            local a, n = arg:match('^<a(%d)(%d)>$');
            who = party:GetMemberTargetIndex(tonumber(a) * 6 + tonumber(n)) or 0;
        elseif not arg:find('<', 1, true) then
            for j = 0, 2303 do                                       -- (players first - from 1024 - then NPCs and the rest)
                local i = (j + 1024) % 2304;
                local n = ent:GetName(i);
                if n and n:lower() == arg and (ent:GetRenderFlags0(i) or 0) ~= 0 then who = i; break; end
            end
        end
        if who == 0 then return false; end
        local ti = ent:GetTargetedIndex(who) or 0;
        if ti == 0 or ti == who then return false; end
        if (ent:GetName(ti) or '') == '' or (ent:GetRenderFlags0(ti) or 0) == 0 then return false; end
        return vana.game.set_target(ti) and true or false;           -- (/target <server id> doesn't take a player; out of view: false)
    end);
    return ok and r;
end
function C.mb_tick()                                                -- (the playing macro's lines whose time has come: up to one that acts on someone. VanaCore turns
    for _ = 1, 6 do if C.mb_line_out() ~= true then return; end end  --  round the order of those sent together, so never two of them at once)
end
function C.mb_line_out()                                            -- (the next line, when its time comes) -> sent, and another may go with it
    local M = C.MB;
    local Q = M.queue;
    if Q == nil or #Q == 0 then return; end
    local now = C.mb_now();
    if M.stwait then                                                 -- (the game's arrow: wait while you pick who it's for)
        local st = false;
        st = C.mb_picking();
        local w = M.stwait;
        if st then w.seen = true; end
        if (w.seen and not st) or (not w.seen and now - w.t0 > 1.0) then M.stwait = nil; M.qnext = now;   -- (picked - or it never opened)
        elseif now - w.t0 > 30 then M.stwait = nil; M.queue = {}; return;                                  -- (left open: the rest dropped)
        else return; end
    end
    if now < M.qnext + Q[1].d then return; end
    local q = table.remove(Q, 1);
    M.qnext = now;
    local verb = (q.cmd:match('^%s*/(%a+)') or ''):lower();
    local mode = C.MB_TCMD[verb] and 2 or -1;
    local done_ = (verb == 'assist' or verb == 'as') and C.mb_assist(q.cmd);
    if not done_ then pcall(function() AshitaCore:GetChatManager():QueueCommand(mode, JP.cmd(q.cmd)); end); end   -- [JP]
    if M.dbg then msg(string.format('[mb] +%.2fs (cpu +%.2fs) line: %s', now - (M.qt0 or now), os.clock() - (M.qc0 or os.clock()), q.cmd)); end
    local bare = q.cmd:gsub('"[^"]*"', '');
    if mode == 2 and (bare:match('<st>') or bare:match('<stal>') or bare:match('<stnpc>') or bare:match('<stpc>') or bare:match('<stpt>')) then
        M.stwait = { t0 = now, pre = C.mb_stflags() };
    end
    return mode ~= 2 and not done_;
end
function C.mb_l1()                                                  -- (ACTION BARS > Macro buttons: L1 / R1 in place of L2 / R2 - as the player set the game's pad)
    return cfg.mb_btn == 'l1' or C.pad_game().l1 == true;            -- (picked here, or that is how the game's own pad settings have it)
end
-- The controller as the game has it set up: which buttons bring up its Ctrl and Alt macros (the 2nd and 4th of its button map), and
-- whether it is a PlayStation one. A DualSense or DualShock 4 numbers its shoulders 4 L1, 5 R1, 6 L2, 7 R2, the same as the game sees them
C.PADG = { at = -9 };
function C.pad_game()
    local P = C.PADG;
    local now = os.clock();
    if now - P.at < 3 and now >= P.at then return P; end
    P.at, P.ps, P.l1, P.bl, P.br = now, false, false, 54, 55;
    P.xb, P.x, P.name = false, false, nil;
    pcall(function()
        for _, p in ipairs((vana.gamepad.list(false))) do
            local n = tostring(p.name or ''):lower() .. ' ' .. tostring(p.product or ''):lower();
            if n:find('xbox', 1, true) or n:find('xinput', 1, true) or p.xinput == true then P.xb = true;   -- ("Xbox Wireless Controller" is no DualShock)
            elseif n:find('dualsense', 1, true) or n:find('dualshock', 1, true) or n:find('wireless controller', 1, true) then P.ps = true; end
            if P.name == nil or p.reading == true then P.name = tostring(p.name or p.product or ''); end
        end
    end);
    pcall(function()
        local x = (vana.gamepad.bindings() or {}).xinput == true;
        P.x = x;
        local t = {};
        for v in tostring(vana.config.get('ffxi', 'gamepad.buttons') or ''):gmatch('[^,]+') do t[#t + 1] = tonumber(v) or -1; end
        local a, b = t[2], t[4];
        if not (a and b) or a < 0 or b < 0 or a == b then return; end
        if x then P.l1 = (a == 8 and b == 11) or (a == 11 and b == 8);   -- (the launcher's numbers: 8 LB, 9 LT, 11 RB, 12 RT)
        elseif P.ps then
            if a >= 4 and a <= 7 and b >= 4 and b <= 7 and a % 2 ~= b % 2 then
                if a % 2 == 1 then a, b = b, a; end                  -- (the left one, the right one)
                P.bl, P.br, P.l1 = 48 + a, 48 + b, a == 4 and b == 5;
            end
        elseif not (a == 9 and b == 12) and a < 32 and b < 32 then P.bl, P.br = 48 + a, 48 + b; end   -- (another make: the buttons you gave the game; 9 and 12 are only what a fresh install says)
    end);
    return P;
end
function C.mb_bn()                                                  -- (the macro buttons' names, for the words)
    return C.mb_l1() and 'L1 / R1' or 'L2 / R2';
end
function C.mb_pad()                                                 -- (ACTION BARS > Swap: the right button the Ctrl row, the left the Alt row - as some set the game's pad)
    local r = C.mb_pad_raw();
    if cfg.mb_padswap and r ~= 0 then r = 3 - r; end
    return r;
end
function C.mb_pad_raw()                                             -- (a controller's macro button held: 1 the left - Ctrl row, 2 the right - Alt row)
    local M = C.MB;
    M.both = false;
    if M.xl ~= nil and os.clock() - (M.xt or -9) < 0.5 then           -- (an Xbox pad: as the game's own read saw it, before YunaUI hid the triggers from it)
        M.both = M.xl > 60 and M.xr > 60;
        local tl, tr = (M.xheld == 1) and 20 or 60, (M.xheld == 2) and 20 or 60;   -- (open past 60, kept open down to 20: a finger easing off mid-scroll
        local r = (M.xl > tl and 1) or (M.xr > tr and 2) or 0;       --  closed the row, and that D-pad press went to the game - it targeted someone)
        M.xheld = r;
        return r;
    end
    M.both = (M.dl2 and M.dr2) and true or false;
    if M.xin then
        local ok, r = pcall(function() return M.xin.XInputGetState(0, M.xs); end);
        if ok and r == 0 then
            if C.mb_l1() then                                        -- (the shoulder buttons)
                if bit.band(M.xs.Gamepad.wButtons, 0x0100) ~= 0 then return 1; end
                if bit.band(M.xs.Gamepad.wButtons, 0x0200) ~= 0 then return 2; end
            else
                if M.xs.Gamepad.bLeftTrigger > 60 then return 1; end
                if M.xs.Gamepad.bRightTrigger > 60 then return 2; end
            end
        end
    end
    if M.dl2 then return 1; end                                      -- (a DirectInput pad: L2 / R2, from its button events)
    if M.dr2 then return 2; end
    return 0;
end
-- One macro button held + D-pad up / down: the page turns - by the game's own setPage (FsMacroContainer: it saves the open
-- page, then loads the new one), so it works the same on every pad. Its page is page x 2 (0..18); past either end it wraps.
pcall(ffi.cdef, 'typedef int (__thiscall* YUI_mb_page_f)(uint32_t, int);');
function C.mb_pageturn(dir)
    local M = C.MB;
    if not M.f_page then return; end
    local o = C.mb_obj(M.p_macro);
    if o == 0 then return; end
    local cur = ashita.memory.read_int32(o + 0x1DB8) or 0;
    pcall(function() ffi.cast('YUI_mb_page_f', M.f_page)(o, cur + ((dir == 'down') and 2 or -2)); end);
    M.at = -99;                                                      -- (the new page's names read again)
end
-- the controller while a row is open: left / right move the highlight, the confirm button runs it; true = taken
function C.mb_padkey(what)
    local M = C.MB;
    if (M.padrow or 0) == 0 or cfg.macrobar == false then return false; end
    local now = os.clock();
    if what == M.padw and now - (M.padt or -9) < 0.04 then return true; end   -- (the same press reported twice - by both pad drivers: once only)
    M.padt, M.padw = now, what;
    if what == 'left' then M.sel = ((M.sel or 0) + 9) % 10; M.lastsel[M.padrow] = M.sel;
    elseif what == 'right' then M.sel = ((M.sel or 0) + 1) % 10; M.lastsel[M.padrow] = M.sel;
    elseif what == 'up' or what == 'down' then C.mb_pageturn(what);  -- (one macro button + up / down: the page turns - no need for both)
    elseif what == 'ok' then
        local id = (M.padrow - 1) * 10 + (M.sel or 0);
        if (M.names[id] or '') ~= '' then
            M.flash[id] = os.clock(); C.mb_run(M.padrow, M.sel or 0);
            M.tog = 0;                                               -- (run: the row closes, as the game's does)
            M.okheld, M.okt = true, os.clock();                      -- (the press that ran it stays the bar's till it's let go: held, the game took it as "target what's in front")
            if C.mb_hasst(M.padrow, M.sel or 0) then M.free_until = os.clock() + 0.8; end   -- (a <st>, <stal>, <stnpc> macro: the pad is the game's while it picks its target - any other, the next macro straight away)
        end
    end
    return true;
end
-- the game's arrow is up, picking who a line is for. As the game keeps it (XIUI's target library): <st> / <stnpc> set the
-- target's sub target flag; <stal> / <stpt> pick in the party list instead - its own flag (party object + 0x54); <stpc> /
-- <st> with no target yet leave the cursor in the sub slot with the main one empty
function C.mb_stflags()                                             -- (the game's three signs of "picking a target"; one can stay set in a fight)
    local f = { false, false, false };
    pcall(function()
        local t = AshitaCore:GetMemoryManager():GetTarget();
        f[1] = (t:GetIsSubTargetActive() or 0) ~= 0;
        f[2] = (t:GetTargetIndex(0) or 0) == 0 and (t:GetTargetIndex(1) or 0) ~= 0;
        local ptr = AshitaCore:GetPointerManager():Get('party');
        if ptr == nil or ptr == 0 then return; end
        ptr = ashita.memory.read_uint32(ptr); if ptr == nil or ptr == 0 then return; end
        ptr = ashita.memory.read_uint32(ptr); if ptr == nil or ptr == 0 then return; end
        f[3] = (ashita.memory.read_uint32(ptr + 0x54) or 0) ~= 0;
    end);
    return f;
end
-- picking a target for a line YunaUI just sent (<st>, <stal>, <stnpc>...): only then, and only by a sign that wasn't
-- already set when it was sent (engaged, one of them is set all along: the bar then never got the D-pad back)
function C.mb_picking()
    local w = C.MB.stwait;
    if w == nil then return false; end
    local f = C.mb_stflags();
    local pre = w.pre or {};
    for i = 1, 3 do if f[i] and not pre[i] then return true; end end
    return false;
end
function C.mb_btn_down()                                            -- (one of the bar's pad buttons held: the D-pad or the confirm - Xbox or DirectInput)
    local M = C.MB;
    local xb = M.xb or {};
    if xb[0] or xb[1] or xb[2] or xb[3] or xb[C.padbtn().x_ok] then return true; end
    local pv = tonumber(M.pov);
    if pv and pv >= 0 and pv <= 36000 then return true; end         -- (a DirectInput D-pad pressed: centred is 65535 / -1)
    return M.dok and true or false;
end
function C.mb_free()                                                -- (the pad belongs to the game now: just ran a macro, or it's picking a sub target)
    if os.clock() < (C.MB.free_until or 0) then return true; end
    local st = false;
    st = C.mb_picking();
    if st then C.MB.free_until = os.clock() + 0.3; end
    return st;
end
pcall(ffi.cdef, [[
    void* __stdcall GetForegroundWindow(void);
    uint32_t __stdcall GetWindowThreadProcessId(void* hWnd, uint32_t* lpdwProcessId);
    uint32_t __stdcall GetCurrentProcessId(void);
]]);
function C.mb_focused()                                              -- (the game is the window in front: keys pressed in another app aren't ours)
    local M = C.MB;
    local now = os.clock();
    if M.fg_at and now - M.fg_at < 0.1 then return M.fg; end
    M.fg_at = now;
    local ok, r = pcall(function()
        local h = M.user32.GetForegroundWindow();
        if h == nil then return false; end
        local pid = ffi.new('uint32_t[1]');
        M.user32.GetWindowThreadProcessId(h, pid);
        if pid[0] == ffi.C.GetCurrentProcessId() then M.hwnd = h; return true; end   -- (the game's window: kept for PARTY > Party invite alert)
        return false;
    end);
    M.fg = (not ok) or r;                                            -- (if it can't tell: as before)
    return M.fg;
end
function C.mb_key(vk)                                               -- (a key held now - only while the game is in front)
    local u = C.MB.user32;
    if u == nil then return false; end
    if not C.mb_focused() then return false; end
    local ok, v = pcall(function() return u.GetAsyncKeyState(vk); end);
    return ok and v ~= nil and bit.band(v, 0x8000) ~= 0;
end
-- the game's macro bar hidden while YunaUI's shows (VanaCore does it; back when it's off)
function C.mb_sync()
    local v = rawget(_G, 'vana');
    local gu = type(v) == 'table' and v.gameui or nil;
    if type(gu) ~= 'table' or type(gu.hide) ~= 'function' then return; end
    local want = cfg.macrobar ~= false and C.MB.ok == true;
    if want == (C.MB.hid == true) then return; end                   -- (never hidden by YunaUI: never "shown again" either - VanaCore's show on a bar it
    C.MB.hid = want;                                                 --  hadn't hidden lost the slot words on the game's own bar, Arestia 2026-11-15)
    if want then pcall(gu.hide, 'macro_bar'); else pcall(gu.show, 'macro_bar'); end
end
function C.macrobar()
    if cfg.macrobar == false or YUI_MAPCOVER then C.MB.padrow = 0; return; end   -- (not shown: the controller's buttons are the game's again)
    if not C.mb_init() then C.MB.padrow = 0; return; end
    local M = C.MB;
    local now = os.clock();
    if now - M.at > 0.08 then                                        -- (its names, read again 12 times a second: a page turned shows at once)
        M.at = now;
        local sig = {};
        for i = 0, 19 do local ok, n = pcall(C.mb_name, i); M.names[i] = ok and n or ''; sig[#sig + 1] = M.names[i]; end
        sig = table.concat(sig, '|');
        if M.sig and sig ~= M.sig then M.turned = now; end            -- (another page: its slots fade in)
        local okb, bk, pg = pcall(C.mb_bookpage);
        if okb and bk then M.book, M.page = bk, pg; end
        M.sig = sig;
    end
    local ctrl, alt = C.mb_key(0x11), C.mb_key(0x12);
    local held = ctrl and 1 or (alt and 2 or 0);
    if held ~= (M.kbheld or 0) then                                  -- (Ctrl / Alt just pressed: that row's pick where it was left)
        local was = M.kbheld or 0;
        if held ~= 0 then
            M.kdown, M.kused, M.kother, M.kmac = os.clock(), false, false, false;
            M.kpre = {};                                             -- (keys already held when Ctrl / Alt went down - running with W: not a shortcut)
            for vk = 0x08, 0xFE do if C.mb_key(vk) then M.kpre[vk] = true; end end
        end
        M.kbheld = held;
        if M.dbg then msg('[mb] Ctrl / Alt: ' .. held .. ' focused=' .. tostring(C.mb_focused())); end
        if held ~= 0 and M.lastsel[held] then M.sel = M.lastsel[held]; end
    end
    if held ~= 0 then                                                -- (a key used with it: not a tap)
        for vk = 0x30, 0x39 do if C.mb_key(vk) then M.kused, M.kmac = true, true; end end   -- (a macro key / the bar's keys used with it: never a tap)
        for vk in pairs(C.MB_VK or {}) do if C.mb_key(vk) then M.kused, M.kmac = true, true; end end
        if C.mb_key(0x26) or C.mb_key(0x28) then M.kused, M.kmac = true, true; end
        if not M.kother and C.mb_focused() then                        -- (any other key with it - Ctrl + P / L / R..., the game's chat shortcuts: not for the bar,
            for vk = 0x08, 0xFE do                                     --  it stays shut till Ctrl / Alt is let go)
                local mod = (vk >= 0x10 and vk <= 0x12) or (vk >= 0xA0 and vk <= 0xA5) or (vk >= 0x30 and vk <= 0x39) or C.MB_VK[vk] ~= nil or vk == 0x26 or vk == 0x28
                    or vk == 0x57 or vk == 0x41 or vk == 0x53 or vk == 0x44 or vk == 0x20 or vk == 0x25 or vk == 0x27 or (M.kpre and M.kpre[vk]);   -- (moving - W A S D, Space, arrows - or held before: never a shortcut)
                if not mod and C.mb_key(vk) then
                    M.kother, M.kused = true, true;
                    if M.dbg then msg(string.format('[mb] another key held with it: %02X - the bar stays shut', vk)); end
                    break;
                end
            end
        end
        if M.kother then held = 0; end
    end
    if M.kbrun_lock and (not C.mb_key(0x0D) or os.clock() - M.kbrun_lock > 5) then M.kbrun_lock = nil; end   -- (Enter let go: the next press can run one)
    M.ktog = 0;                                                      -- (the keyboard is always hold to show, as the game: a Ctrl / Alt tap never keeps it open - Press to show is the controller's only)
    M.kbk = M.kbk or {};                                             -- (Ctrl / Alt held: the arrows move the pick, Enter runs it - read as the digits are)
    for vk, w in pairs(C.MB_VK or {}) do
        local down = held ~= 0 and cfg.mb_arrows == true and C.mb_key(vk);   -- (ACTION BARS > Ctrl / Alt + arrows: off - not the bar's)
        if down and not M.kbk[vk] then
            if M.dbg then msg(string.format('[mb] key %02X held=%d mine=%s ok=%s hid=%s sel=%s', vk, held, tostring(C.mb_mine()), tostring(M.ok), tostring(M.hid), tostring(M.sel))); end
            if C.mb_mine() and not C.mb_free() then local okk, er = pcall(C.mb_kbact, w, held); if not okk and M.dbg then msg('[mb] error: ' .. tostring(er)); end end
            M.krep = M.krep or {}; M.krep[vk] = C.mb_now() + 0.35;     -- (left / right held: after a moment the pick keeps going, as the game's palette)
        elseif down and w ~= 'run' and M.krep and M.krep[vk] and C.mb_now() >= M.krep[vk] then
            M.krep[vk] = C.mb_now() + 0.09;
            if C.mb_mine() and not C.mb_free() then pcall(C.mb_kbact, w, held); end
        end
        M.kbk[vk] = down;
    end
    if M.dbg and held ~= (M.dbgheld or 0) then M.dbgheld = held; msg('[mb] row held: ' .. held); end
    local padrow = 0;
    local raw = C.mb_pad();                                          -- (or a controller's trigger: then the D-pad picks, Cross / A runs)
    if cfg.mb_pad == 'toggle' and not cfg.mb_always then             -- (ACTION BARS > Controller: a press opens the row, the next one closes it - not when it's always shown)
        if raw ~= 0 and raw ~= (M.rawprev or 0) then M.tog = (M.tog == raw) and 0 or raw; end
        M.rawprev = raw;
        raw = M.tog or 0;
    else M.tog = 0; end
    if held == 0 then held = raw; padrow = M.both and 0 or raw; end    -- (both triggers: the game's - L2 + R2 + up / down turns the page)
    local picking = false;                                           -- (the game's arrow is up - <st>, <stal>, <stnpc>: the bar steps aside, the pad all the game's)
    picking = C.mb_picking();
    if picking then M.tog = 0; padrow = 0; if held == raw then held = 0; end end
    if raw ~= 0 and C.mb_inmenu() then M.tog = 0; padrow = 0; if held == raw then held = 0; end end   -- (a game menu open: the triggers are the menu's - the bar doesn't open)
    if padrow ~= M.padrow then                                       -- (a row just opened: the highlight where you left it)
        M.padrow = padrow;
        if padrow ~= 0 then M.sel = M.lastsel[padrow] or 0; end
    end
    if M.okheld and os.clock() - (M.okt or 0) > 1.5 then M.okheld = false; end   -- (never stuck: its release missed, it lets go anyway)
    if (((M.padrow or 0) ~= 0 and not C.mb_free()) and C.mb_btn_down()) or M.okheld then   -- (a row open and one of its buttons held - D-pad, confirm - or the press that ran
        pcall(function() vana.gamepad.nav(true); end);               --  a macro still held: the game reads the pad at rest - blocking its button events alone missed some pads,
    end                                                              --  the Cross also talked to the NPC in front. Only then: the whole time a row was open, the sticks were
                                                                     --  at rest too - with Press to show, no running while the bar was up)
    if held ~= 0 then                                                -- (a macro pressed: its slot flashes)
        for k = 0, 9 do
            local vk = (k == 9) and 0x30 or (0x31 + k);
            local down = C.mb_key(vk);
            local id = (held - 1) * 10 + k;
            if down and not M.keys[id] then M.flash[id] = now; end   -- (it flashes; the pick stays where it was, as the game's palette)
            M.keys[id] = down;
        end
    end
    if M.hold and (M.padrow or 0) ~= 0 and not C.mb_free() then      -- (left / right held: it keeps going, as the game's does)
        if now - (M.hold_t or now) > 0.32 and now - (M.hold_n or 0) > 0.085 then
            M.hold_n = now; M.padw = nil; C.mb_padkey(M.hold);
        end
    end
    if cfg.mb_show == 'always' then cfg.mb_show = 'hold'; end        -- (the old "When: Always")
    if cfg.mb_always then cfg.mb_always = false; save(); end          -- (ACTION BARS > Always show: removed - buggy; shown while held only)
    if M.a > 0.5 and held ~= 0 then                                  -- (ACTION BARS > Scroll sound: a short tick each time the pick moves)
        if M.sndrow == held and M.sndsel ~= nil and M.sndsel ~= M.sel and cfg.mb_sound ~= false then C.mp3_play('mb_scroll', 'mb_snd_vol'); end
        M.sndrow, M.sndsel = held, M.sel;
    else M.sndrow, M.sndsel = nil, nil; end
    if held == 0 and (M.ktog or 0) ~= 0 then held = M.ktog; end      -- (opened with a Ctrl / Alt tap: shown on that row till the next tap)
    local always = cfg.mb_always == true;
    local early = (M.kbheld or 0) ~= 0 and held == M.kbheld and not M.kused and os.clock() - (M.kdown or 0) < 0.15;   -- (Ctrl / Alt only just down: a moment to see if it's a chat shortcut before it shows)
    M.tabopen = (ui.open and ui.tab == 12) and true or false;
    local recent = false;                                            -- (a macro just run: it closes fast, so you're ready to open it again)
    for _, t_ in pairs(M.flash or {}) do if now - t_ < 0.6 then recent = true; end end
    ;   -- (the guide's Action bars slide: the bar shows live)
    local want = (always or (held ~= 0 and not early) or EDIT.on or M.tabopen or false) and 1 or 0;   -- (shown too while its tab is open)
    do                                                               -- (at an even pace, not a fast fall-off: opening ~0.3 s, hiding ~0.45 s - the panels' depth and
        local dt_ = math.min(0.05, imgui.GetIO().DeltaTime or 0.016);   --  dissolve play out instead of being over in a blink)
        local d_ = want - M.a;
        if cfg.mb_instant then M.a = want;                           -- (ACTION BARS > Instant: there at once, gone at once)
        else M.a = M.a + math.max(-dt_ / (recent and 0.14 or 0.45), math.min(dt_ / 0.30, d_)); end
    end
    ;                                         -- (a macro you ran rings out - even as the bar closes)
    if C.ME then local oke, ere = pcall(C.mb_editor); if not oke then YUI_ERRLOG('medit', ere); C.ME = nil; end end   -- (a macro being edited)
    if M.a < 0.02 then M.ringrow = nil; return; end   -- (the cards going back into the chat: drawn till they're in)
end
ashita.events.register('unload', 'yui_unload', function()
    pcall(function() local v = rawget(_G, 'vana'); if v and v.gameui then v.gameui.image('target_arrow'); end end);   -- (the game's arrow back - VanaCore does it too)
    if C.WS then pcall(C.WS.off); end                                -- (the game's windows: their own pictures back)
    if C.GM then pcall(C.GM.off); end                                -- (the game's own menus back)
    pcall(C.hn_off);                                                 -- (the name over your target back)
    pcall(C.mpn_all_off);                                            -- (and the monsters' names under the enemy plates)
    pcall(function() local v = rawget(_G, 'vana'); if C.MB.hid and v and v.gameui then v.gameui.show('macro_bar'); end end);   -- (the game's macro bar back)
    pcall(function() if CHATLOG.f then CHATLOG.f:close(); CHATLOG.f = nil; end end);   -- the chat log file
    pcall(C.snd_tidy, true);                                         -- the sound files (open, they couldn't be replaced by an update)
    pcall(legacy.hide_input, false);                                 -- the game's typing bar and chat windows back
    pcall(legacy.hide_logs, false);
    if WATCH.own ~= nil and own_file('settings.lua') == WATCH.own then save(); end
end);

-- GENERAL > GAME MENUS: the main menu, the Action Menu and what NPCs, home points and teleports ask, drawn by YunaUI (gamemenus.lua)
function C.gm_theme()                                                -- (the menus' colour: OmniUI's orange)
    return { hex = true, col = { 1.0, 0.616, 0.18 } };
end
do
    local ok_, m_ = pcall(dofile, (addon.path:gsub('[\\/]+$', '')) .. '\\gamemenus.lua');
    if ok_ and type(m_) == 'table' then
        C.GM = m_;
        m_.init({ cfg = function() return cfg; end, imgui = imgui, DL = DL, U4 = U4, rall = C.rall, plain = plain_window, done = end_plain,
            hud = function() return C.OB; end,
            sized = function(px) return sized('chat', px); end, unsized = unsized, screen = C.screen, theme = C.gm_theme, clean = clean,
            t = JP.t, err = YUI_ERRLOG, root = (addon.path:gsub('[\\/]+$', '')), menu_ptrs = legacy.menu_ptrs, readable = C.readable,
            editing = function() return EDIT.on and true; end,
            dragging = function(k) return EDIT.drag == k or (WATCH.grab == k and imgui.IsMouseDown(0)); end,
            recast_left = function(id, t)                            -- (abilities with charges: 0 while you have one, else until the next)
                local n_, l_;
                if id == 0xC3 then n_, l_ = TIMERS.charges('', t, 0xC3, 120, 2);
                elseif id == 0x66 then n_, l_ = TIMERS.charges('', t, 0x66, 90, 3);
                elseif id == 0xE7 then n_, l_ = TIMERS.strats(t, AshitaCore:GetMemoryManager():GetPlayer());
                else return t; end
                return (tonumber(n_:match('%[(%d+)%]')) or 0) > 0 and 0 or l_;
            end,
            skin = function() return C.WS and C.WS.report() or 'windowskin.lua: missing'; end,
            want_top = function()                                    -- (the player's own [client] menus.ontop=0 kept, as C.gu_sync)
                local w_ = true;
                pcall(function() local x = C.vana_cfg().get('client', 'menus.ontop'); if x ~= nil and tostring(x) == '0' then w_ = false; end end);
                return w_;
            end });
    else YUI_ERRLOG('gamemenus', m_); end
    local okw_, w_ = pcall(dofile, (addon.path:gsub('[\\/]+$', '')) .. '\\windowskin.lua');   -- (the game's other windows: Missions, Quests, Equipment, bags...)
    if okw_ and type(w_) == 'table' then C.WS = w_; w_.init({ cfg = function() return cfg; end, theme = C.gm_theme });
    else YUI_ERRLOG('windowskin', w_); end
    local oko_, o_ = pcall(dofile, (addon.path:gsub('[\\/]+$', '')) .. '\\omnibars.lua');   -- (ACTION BARS > OmniUI look)
    if oko_ and type(o_) == 'table' then
        C.OB = o_;
        o_.init({ C = C, EDIT = EDIT, jobs = JOBS, cfg = function() return cfg; end, imgui = imgui, DL = DL, U4 = U4, plain = plain_window, done = end_plain, sized = sized, unsized = unsized,
            screen = C.screen, save = save, err = YUI_ERRLOG, tex = tex, buffs = function() BUFFS.mine(); return BUFFS.marr or {}; end, buff_icon = buff_icon, item_icon = item_icon, root = (addon.path:gsub('[\\/]+$', '')),
            cant = function(n) return C.GM and C.GM.cant and C.GM.cant(n); end, row_w = function() return C.ROW_W; end,
            editing = function() return EDIT.on and true; end, resizing = function() return EDIT.rs ~= nil or EDIT.rs_hot == true; end,
            panel = function() return ui.open and ui.tab == 12; end,
            view = function() local _, v = d3d.get_device():GetTransform(ffi.C.D3DTS_VIEW); return tonumber(v._13), tonumber(v._33); end,
            target = function() return (target_index()) or 0; end, cell = function(x, y) return YMAP.cell(x, y); end,
            bname = buff_name,
            old = function() ui.open = true; end,
            rect = function(kx)                                     -- (a piece drawn just now: x, y, wide, high)
                local ch = kx == 'chat_x' and 1 or kx == 'chat2_x' and 2 or nil;
                if ch then return EDIT.G and EDIT.G.chat(ch) or nil; end
                local s, a, b = WATCH.size and WATCH.size[kx], tonumber(cfg[kx]), tonumber(cfg[(kx:gsub('_x$', '_y'))]);
                if not s or not a or not b or a < -1000 or (WATCH.at_ and WATCH.at_[kx] and os.clock() - WATCH.at_[kx] > 0.5) then return nil; end
                return { a, b, s[1], s[2] };
            end,
            map_path = function(zone, floor)                         -- (the game's own map: its file, from the map table)
                local tp = YMAP.table_ptr();
                if tp == 0 then return nil; end
                for i = 0, 1999 do
                    local b = tp + i * 0x0E;
                    local z, n = ashita.memory.read_uint16(b), ashita.memory.read_uint16(b + 8);
                    if z == 0 and n == 0 and i > 10 then break; end
                    if z == zone and ashita.memory.read_uint8(b + 2) == floor then
                        local base = ({ [0] = 5312, [1] = 53295, [2] = 54295 })[bit.band(ashita.memory.read_uint8(b + 4), 0x0F)];
                        return base and AshitaCore:GetResourceManager():GetFilePath(base + n) or nil;
                    end
                end
            end,
            lock = function(t, read)                                 -- (a picture's bytes, to read or to write)
                local tx = ffi.cast('IDirect3DTexture8*', t.tex);
                local r1, d = tx:GetLevelDesc(0);
                if r1 ~= ffi.C.S_OK or d == nil then return nil; end
                local r2, k = tx:LockRect(0, nil, read and 16 or 0);
                if r2 ~= ffi.C.S_OK or k == nil or k.pBits == nil then return nil; end
                return { p = ffi.cast('uint8_t*', k.pBits), pitch = tonumber(k.Pitch), w = tonumber(d.Width), h = tonumber(d.Height) };
            end,
            unlock = function(t) pcall(function() ffi.cast('IDirect3DTexture8*', t.tex):UnlockRect(0); end); end,
            blank = function(w, h)
                local r, t = d3d.get_device():CreateTexture(w, h, 1, 0, ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED);
                if r ~= ffi.C.S_OK or t == nil then return nil; end
                t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', t));
                return { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
            end,
            mem_tex = function(data)
                local p = ffi.new('IDirect3DTexture8*[1]');
                if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0, ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0, nil, nil, p) ~= ffi.C.S_OK then return nil; end
                local t = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', p[0]));
                return { tex = t, ptr = tonumber(ffi.cast('uint32_t', t)) };
            end });
    else YUI_ERRLOG('omnibars', o_); end
end
return LAYOUT, PANEL;
