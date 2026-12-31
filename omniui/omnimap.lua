-- omnimap.lua : the maps
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, ffi, d3d, JP, cfg, WATCH, save, msg, C, u32, U4, DL,
    sized, unsized, tex, NEON, NEON2, plain_window, end_plain, text, JOBS, target_index, ALLY, commas,
    outlined, first_place, GOLD, PANEL = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)
-- BARS > HP bar colour: Pink (YunaUI) or Red, for your HP bar and the party / alliance lists
C.HPCOL = { pink  = { { 0.95, 0.45, 0.06 }, { 0.86, 0.24, 0.86 }, { 0.95, 0.45, 0.06 } },
            red   = { { 1.00, 0.32, 0.30 }, { 0.80, 0.10, 0.20 }, { 1.00, 0.45, 0.42 } },
            white = { { 1.00, 1.00, 1.00 }, { 0.80, 0.80, 0.86 }, { 1.00, 1.00, 1.00 } },
            green = { { 0.62, 1.00, 0.66 }, { 0.16, 0.74, 0.40 }, { 0.72, 1.00, 0.74 } } };   -- (BARS > HP bar colour: green)
C.HEXHP = { { 1.00, 0.84, 0.42 }, { 0.95, 0.56, 0.16 }, { 1.00, 0.88, 0.55 } };
C.HEXHPS = { gold = { { 1.00, 0.84, 0.42 }, { 0.95, 0.56, 0.16 }, { 1.00, 0.88, 0.55 } },   -- (BARS > HP bar colour in the gold mode: Gold, or Shadow red -
             red  = { { 1.00, 0.27, 0.27 }, { 0.58, 0.07, 0.10 }, { 1.00, 0.58, 0.56 } } };   -- (a touch brighter: it was too dark)   --  deep red fading to near black; its number a lighter red)
-- HP bar colour by job (BARS > HP colour by job): each job its own (light end, dark end), for your bars and your party's
C.JOBHP = {
    [1] = { { 0.541, 0.000, 0.063 }, { 0.357, 0.000, 0.043 } },
    [2] = { { 1.000, 0.549, 0.008 }, { 0.659, 0.361, 0.004 } },
    [3] = { { 0.980, 0.980, 0.980 }, { 0.647, 0.647, 0.647 } },
    [4] = { { 0.227, 0.227, 0.263 }, { 0.047, 0.047, 0.051 } },
    [5] = { { 0.863, 0.000, 0.192 }, { 0.569, 0.000, 0.125 } },
    [6] = { { 0.075, 0.498, 0.133 }, { 0.051, 0.329, 0.086 } },
    [7] = { { 0.537, 0.847, 0.969 }, { 0.353, 0.561, 0.639 } },
    [8] = { { 0.431, 0.137, 0.314 }, { 0.286, 0.090, 0.208 } },
    [9] = { { 0.467, 0.353, 0.212 }, { 0.310, 0.231, 0.141 } },
    [10] = { { 0.765, 0.624, 0.439 }, { 0.506, 0.412, 0.290 } },
    [11] = { { 0.204, 0.776, 0.000 }, { 0.133, 0.514, 0.000 } },
    [12] = { { 0.706, 0.725, 0.082 }, { 0.467, 0.478, 0.055 } },
    [13] = { { 0.557, 0.569, 0.596 }, { 0.369, 0.376, 0.392 } },
    [14] = { { 0.698, 0.404, 0.969 }, { 0.459, 0.267, 0.639 } },
    [15] = { { 0.067, 0.682, 0.608 }, { 0.043, 0.451, 0.400 } },
    [16] = { { 0.043, 0.584, 0.973 }, { 0.027, 0.384, 0.643 } },
    [17] = { { 0.518, 0.251, 0.165 }, { 0.341, 0.165, 0.110 } },
    [18] = { { 0.878, 0.282, 0.047 }, { 0.580, 0.188, 0.031 } },
    [19] = { { 1.000, 0.624, 0.816 }, { 0.659, 0.412, 0.537 } },
    [20] = { { 0.737, 0.737, 0.961 }, { 0.486, 0.486, 0.635 } },
    [21] = { { 0.102, 0.420, 0.404 }, { 0.067, 0.278, 0.267 } },
    [22] = { { 0.898, 0.502, 0.361 }, { 0.592, 0.329, 0.239 } },
};
C.HPRED = { { 0.92, 0.22, 0.30 }, { 0.50, 0.07, 0.13 } };        -- (every HP bar's red: crimson to a deep red - not near-black at its start)
function C.jobcol(m)                                                 -- (the HP colour: your own bars your job's; the party / alliance all one colour, the Ninja's - so nobody gets lost)
    if m and not m.own and cfg.omni_jobhp ~= false then return C.JOBHP[m.job or 0]; end   -- (OmniUI: the party and alliance in their jobs' colours)
    do return nil; end
    return C.HPRED;                                                  -- (all HP bars one colour: the party's red - only the Sound wave goes by job)
end
-- MACRO WAVES > Wave colour: Your gear - the colour of what you're wearing, read from your body piece's icon (head if
-- none): the icon's pixels averaged, weighted by how vivid they are (its dark background and greys count little), then
-- made into a light and a dark end. Kept per item.
C.GEARC = {};
function C.icon_colour(id)
    if C.GEARC[id] ~= nil then return C.GEARC[id] or nil; end
    C.GEARC[id] = false;
    pcall(function()
        local it = AshitaCore:GetResourceManager():GetItemById(id);
        if it == nil or it.Bitmap == nil or (it.ImageSize or 0) < 60 then return; end
        local b = ffi.cast('uint8_t*', it.Bitmap);
        local function u16(o) return b[o] + b[o + 1] * 256; end
        local function u32(o) return b[o] + b[o + 1] * 256 + b[o + 2] * 65536 + b[o + 3] * 16777216; end
        if b[0] ~= 0x42 or b[1] ~= 0x4D then return; end              -- ("BM")
        local off, hsz = u32(10), u32(14);
        local w, h, bpp = u32(18), u32(22), u16(28);
        if h > 0x7FFFFFFF then h = 4294967296 - h; end
        if w <= 0 or w > 256 or h <= 0 or h > 256 then return; end
        local ncol = u32(46); if ncol == 0 and bpp <= 8 then ncol = 2 ^ bpp; end
        local pal = 14 + hsz;
        local stride = math.floor((w * bpp + 31) / 32) * 4;
        local R, G, B, W = 0, 0, 0, 0;
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                local r, g, bl;
                if bpp == 8 then
                    local i = b[off + y * stride + x];
                    if i < ncol then bl, g, r = b[pal + i * 4], b[pal + i * 4 + 1], b[pal + i * 4 + 2]; end
                elseif bpp == 24 or bpp == 32 then
                    local q = off + y * stride + x * (bpp / 8);
                    bl, g, r = b[q], b[q + 1], b[q + 2];
                    if bpp == 32 and b[q + 3] < 40 then r = nil; end
                end
                if r then
                    local mx, mn = math.max(r, g, bl), math.min(r, g, bl);
                    local sat = (mx > 0) and (mx - mn) / mx or 0;
                    local wt = (mx > 40) and (0.15 + sat * sat * 3) * (mx / 255) or 0;   -- (vivid and not dark: what the eye calls its colour)
                    R, G, B, W = R + r * wt, G + g * wt, B + bl * wt, W + wt;
                end
            end
        end
        if W <= 0 then return; end
        local c = { R / W / 255, G / W / 255, B / W / 255 };
        local m = math.max(c[1], c[2], c[3], 0.05);
        local lt = { c[1] / m, c[2] / m, c[3] / m };                     -- (its light end: the hue at full brightness, a little softened)
        lt = { 0.15 + 0.85 * lt[1], 0.15 + 0.85 * lt[2], 0.15 + 0.85 * lt[3] };
        C.GEARC[id] = { lt, { lt[1] * 0.55, lt[2] * 0.55, lt[3] * 0.55 } };
    end);
    return C.GEARC[id] or nil;
end
function C.gearcol()
    local now = os.clock();
    if C.GEAR_at and now - C.GEAR_at < 1 then return C.GEAR_c; end
    C.GEAR_at = now;
    local c;
    pcall(function()
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        for _, slot in ipairs({ 5, 4, 7 }) do                           -- (body, else head, else legs)
            local e = inv:GetEquippedItem(slot);
            if e and (e.Index or 0) ~= 0 then
                local it = inv:GetContainerItem(bit.rshift(bit.band(e.Index, 0xFF00), 8), bit.band(e.Index, 0x00FF));
                if it and it.Id and it.Id ~= 0 and it.Id ~= 65535 then c = C.icon_colour(it.Id); if c then return; end end
            end
        end
    end);
    C.GEAR_c = c;
    return c;
end
function C.myjobcol()                                                -- (your HP colour - the same red as the party's - or nil)
    local jc;
    pcall(function() jc = C.jobcol({ job = AshitaCore:GetMemoryManager():GetPlayer():GetMainJob(), own = true }); end);
    return jc;
end
function C.jhp(m, k)                                                 -- (the HP colour to use for a member: its job's, or the usual)
    local c = C.jobcol(m);
    if c then return c[k]; end
    return (k == 1) and C.hpb1 or C.hpb2;
end   -- (Hex link mode: gold HP, azure MP)
C.HEXMP = { { 0.35, 0.80, 1.00 }, { 0.22, 0.48, 1.00 }, { 0.55, 0.85, 1.00 } };
C.MPCOL = { { 0.40, 0.55, 1.00 }, { 1.0, 0.62, 0.18 }, { 0.62, 0.58, 1.00 } };
C.TGTCOL = { pink = { { 1, 0.78, 0.96 }, nil }, red = { { 1.00, 0.45, 0.42 }, { 0.80, 0.10, 0.20 } },
             white = { { 1.00, 1.00, 1.00 }, { 0.80, 0.80, 0.86 } } };
function C.apply_hp()
    local h = C.HPCOL[cfg.hp_color or 'pink'] or C.HPCOL.pink;
    C.hpb1, C.hpb2 = h[1], h[2];
    YUI_HP_COL = C.HPCOL[cfg.my_hp_color or cfg.hp_color or 'pink'] or h;   -- (equip.lua: your own HP bar)
    local pc_ = (cfg.my_hp_color == 'white') and h or YUI_HP_COL;    -- (a white HP bar: the panel keeps the party's colour, not washed-out grey)
    for k = 1, 3 do                                                  -- the settings panel in your HP bar's colours
        NEON[k], NEON2[k] = pc_[2][k], pc_[3][k];
        C.acc[k] = pc_[3][k];
    end
    local t = C.TGTCOL[cfg.target_hp_color or 'pink'] or C.TGTCOL.pink;
    C.tgt1, C.tgt2 = t[1], t[2] or C.hp2;
    if type(cfg.pub_bak) == 'table' then local b = cfg.pub_bak;
        cfg.pub_bak = nil;
        if b.mb ~= nil then cfg.macrobar = b.mb; end
        pcall(save);
    end
    YUI_HEX = false;                               -- (equip.lua and dps.lua: Hex link mode's look)
    YUI_MP_COL = C.MPCOL;
    C.mpb1, C.mpb2 = C.mp, C.mp2;
    do                                                               -- (the gold mode's HP colour, as picked: copied into C.HEXHP's own tables, so every
        local src_ = C.HEXHPS[cfg.hex_hp_color or 'gold'] or C.HEXHPS.gold;   --  bar that holds them changes at once)
        for i_ = 1, 3 do for k_ = 1, 3 do C.HEXHP[i_][k_] = src_[i_][k_]; end end
    end
    YUI_TINT_ON = false;   -- (Void red: the gold look's accents red and white)
    YUI_HEXCOL = { gold = PANEL.GOLD, gold2 = PANEL.GOLD2, azure = C.HEXMP[1], azure2 = C.HEXMP[3] };
    if YUI_TINT_ON then                                              -- (Void red: the meter's and the bars' 'gold' handed over red / white)
        local function t_(c) local r_, g_, b_ = YUI_TINT(c[1], c[2], c[3]); return { r_, g_, b_, c[4] }; end
        YUI_HEXCOL.gold, YUI_HEXCOL.gold2 = t_(PANEL.GOLD), t_(PANEL.GOLD2);
        YUI_HEXCOL.azure, YUI_HEXCOL.azure2 = { 0.96, 0.97, 1.0 }, { 1, 1, 1 };   -- (its azure white: red and white)
    end
    YUI_HP_OUTLINE = cfg.hp_outline ~= false;                        -- (equip.lua: the thin black edge on your HP bar)
end
-- A thin black edge round a bar (the whole track), so it always shows on any ground
function C.outline(dl, x, y, w, h)
    if cfg.hp_outline == false then return; end
    local all = ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15;
    DL.R(dl, x - 1, y - 1, x + w + 1, y + h + 1, U4(0, 0, 0, 0.92), h / 2 + 1, all, 1.5);   -- (touching the bar: no gap of background inside it)
end
YUI_BAR_OUTLINE = function(dl, x, y, w, h) pcall(C.outline, dl, x, y, w, h); end
YUI_HEXBAR = function(dl, x, y, w, h, v, lag, c1, c2, key)          -- (equip.lua's own HP / MP / TP bars in Hex link: the Hex shape, as over your head)
    return false;
end
----------------------------------------------------------------------------------------------------
-- Minimap and big map (BARS > MINIMAP, /yui map): the game's own maps, redrawn dark in YunaUI's look (mapsimg\
-- <zone>_<floor>.png, made from your installed maps), placed the way the game places them. Which map and floor: the
-- game's map table and its floor check, found in FFXiMain.dll as boussole (loonsies, github.com/loonsies/boussole)
-- does. A map is 512 "map pixels"; a world spot is at X * |scale| / 5, -Y * |scale| / 5, less the map's offset.
----------------------------------------------------------------------------------------------------
YMAP = { zone = -1, floor = -1, entry = nil, tex = nil, mobs = {}, mobs_t = 0, check_t = 0, big = false };
function YMAP.have()                                                 -- (the maps ship in mapsimg - see the README's credits:
    if YMAP.has == nil then                                          --  without the mapsimg folder there is no minimap at all)
        local ok, r = pcall(function() return ashita.fs.exists((addon.path:gsub('[\\/]+$', '')) .. '\\mapsimg'); end);
        YMAP.has = (ok and r) and true or false;
    end
    return YMAP.has;
end
YMAP.COLS = { white = { 1.00, 1.00, 1.00 }, pink = { 1.00, 0.55, 0.78 },                                      -- BARS > MINIMAP > Lines
              cyan = { 0.55, 0.85, 1.00 } };                                                                       -- (cyan: the Target of Target's)
YMAP.ACOLS = { white = { 1, 1, 1 }, pink = { 1.00, 0.55, 0.78 }, violet = { 0.70, 0.55, 1.00 }, cyan = { 0.55, 0.85, 1.00 },
               gold = { 1.00, 0.84, 0.45 }, green = { 0.55, 1.00, 0.65 } };
function YMAP.linecol()                                              -- the map's lines: Hex link mode's azure (its MP bar), else your HP bar's colour
    local jc = C.myjobcol and C.myjobcol();
    if jc then return { 1, 1, 1 }; end                               -- (BARS > HP colour by job: white lines in the red frame)
    if cfg.map_lines == 'white' then return YMAP.COLS.white; end     -- (MINIMAP > Lines: White)
    local h = (type(YUI_HP_COL) == 'table' and type(YUI_HP_COL[1]) == 'table') and YUI_HP_COL[1] or YMAP.COLS.pink;
    return h;
end
function YMAP.acol(al)                                               -- your arrow's colour (MINIMAP > Your arrow; 'lines' = as the lines)
    local c = YMAP.ACOLS[cfg.map_arrow_color or 'lines'] or YMAP.linecol();
    return U4(c[1], c[2], c[3], al or 1);
end
function YMAP.lcol(dim)                                              -- (dim: the place names, softer than the lines)
    local c = YMAP.linecol();
    local m = dim and 0.66 or 1;
    return U4(c[1] * m, c[2] * m, c[3] * m, 1);
end
pcall(ffi.cdef, 'typedef int32_t (__thiscall* YUI_FloorFn)(void* pThis, float X, float Y, float Z);');
function YMAP.table_ptr()
    if YMAP.tp == nil then
        YMAP.tp = 0;
        pcall(function()
            local at = ashita.memory.find('FFXiMain.dll', 0, '8A0D????????5333C05684C95774??8A5424188B7424148B7C2410B9', 0, 0);
            if at ~= 0 then YMAP.tp = ashita.memory.read_uint32(at + 0x1C); end
        end);
    end
    return YMAP.tp;
end
function YMAP.floor_of(x, y, z)                                      -- the game's own floor check (Y and Z swapped, as it wants)
    if YMAP.ffn == nil then
        YMAP.ffn = false;
        pcall(function()
            local fa = ashita.memory.find('FFXiMain.dll', 0, '8B542408568D4424108BF18B4C2410508B44240C', 0, 0);
            local ta = ashita.memory.find('FFXiMain.dll', 0, '8B7424148B4424108B7C240C8B0D', 0x0E, 0);
            if fa ~= 0 and ta ~= 0 then YMAP.ffn, YMAP.fthis = ffi.cast('YUI_FloorFn', fa), ta; end
        end);
    end
    if not YMAP.ffn then return 0; end
    local ok, f = pcall(function()
        local this = ashita.memory.read_uint32(ashita.memory.read_uint32(YMAP.fthis));
        if this == 0 then return 0; end
        return YMAP.ffn(ffi.cast('void*', this), x, z, y);
    end);
    return (ok and tonumber(f)) or 0;
end
function C.map_info()                                                -- /yui mapinfo: one line for a minimap report
    local mm = AshitaCore:GetMemoryManager();
    local zid, x, y, z = 0, 0, 0, 0;
    pcall(function() zid = tonumber(mm:GetParty():GetMemberZone(0)) or 0; end);
    pcall(function()
        local ent, me = mm:GetEntity(), mm:GetParty():GetMemberTargetIndex(0) or 0;
        x, y, z = tonumber(ent:GetLocalPositionX(me)) or 0, tonumber(ent:GetLocalPositionY(me)) or 0, tonumber(ent:GetLocalPositionZ(me)) or 0;
    end);
    local okf, fl = pcall(YMAP.floor_of, x, y, z);
    fl = okf and tonumber(fl) or -1;
    local oke, e = pcall(YMAP.best_entry, zid, fl, x, y);
    if not oke then e = nil; end
    local fls = {};
    local tp = 0;
    pcall(function() tp = YMAP.table_ptr() or 0; end);
    if tp ~= 0 then
        pcall(function()
            for i = 0, 1999 do
                local b_ = tp + i * 0x0E;
                local zz, dat = ashita.memory.read_uint16(b_), ashita.memory.read_uint16(b_ + 8);
                if zz == 0 and dat == 0 and i > 10 then break; end
                if zz == zid then fls[#fls + 1] = tostring(ashita.memory.read_uint8(b_ + 2)); end
            end
        end);
    end
    local zn = '';
    pcall(function() zn = AshitaCore:GetResourceManager():GetString('zones.names', zid) or ''; end);
    msg(string.format('Map info: zone %d%s, at %.1f / %.1f / %.1f, floor %d, map %s%s. Floors in the table: %s%s',
        zid, (zn ~= '') and (' (' .. zn .. ')') or '', x, y, z, fl, e and tostring(e.floor) or 'none',
        (e and e.picked) and ' (picked: the one that shows where you stand)' or ((e and not e.exact) and ' (no exact match: the first map of the zone shown)' or ''),
        (#fls > 0) and table.concat(fls, ' ') or 'none', (tp == 0) and ' (map table not found)' or ''));
end
function YMAP.entry_of(zone, floor)                                  -- the map table's line for this zone and floor
    local tp = YMAP.table_ptr();
    if tp == 0 then return nil; end
    local first = nil;
    for i = 0, 1999 do
        local b = tp + i * 0x0E;
        local z = ashita.memory.read_uint16(b);
        local dat = ashita.memory.read_uint16(b + 8);
        if z == 0 and dat == 0 and i > 10 then break; end
        if z == zone then
            local s = ashita.memory.read_uint8(b + 5);
            local e = { zone = z, floor = ashita.memory.read_uint8(b + 2), scale = (s >= 0x80) and (s - 0x100) or s,
                        ox = ashita.memory.read_int16(b + 0x0A), oy = ashita.memory.read_int16(b + 0x0C) };
            if e.floor == floor then e.exact = true; return e; end
            first = first or e;
        end
    end
    return first;
end
-- mapsimg\cover.lua: for each zone with several maps, which parts of each map have something drawn (64 x 64 squares of
-- 8 map pixels). When the map the game's floor picks has nothing round where you stand (Arrapago Reef's eleven maps),
-- the zone's map that does is shown instead.
function YMAP.cover(zid)
    if YMAP.COV == nil then
        YMAP.COV = false;
        pcall(function()
            local t = dofile((addon.path:gsub('[\\/]+$', '')) .. '\\mapsimg\\cover.lua');
            if type(t) == 'table' then YMAP.COV = t; end
        end);
    end
    return YMAP.COV and YMAP.COV[zid] or nil;
end
function YMAP.covered(e, wx, wy)                                     -- (true: this map has lines within ~2 squares of the spot)
    local cv = YMAP.cover(e.zone);
    local h = cv and cv[e.floor];
    if not h then return true; end                                   -- (nothing known: trusted)
    local k = math.abs(e.scale) / 2560 * 512;
    local mx, my = wx * k - e.ox, -wy * k - e.oy;
    local cx, cy = math.floor(mx / 8), math.floor(my / 8);
    for y_ = cy - 2, cy + 2 do
        for x_ = cx - 2, cx + 2 do
            if x_ >= 0 and x_ < 64 and y_ >= 0 and y_ < 64 then
                local b = y_ * 64 + x_;
                local nib = tonumber(h:sub(math.floor(b / 4) + 1, math.floor(b / 4) + 1), 16) or 0;
                if bit.band(nib, bit.lshift(1, 3 - b % 4)) ~= 0 then return true; end
            end
        end
    end
    return false;
end
function YMAP.entries(zone)                                          -- every line of the map table for this zone
    local tp, out = YMAP.table_ptr(), {};
    if tp == 0 then return out; end
    for i = 0, 1999 do
        local b = tp + i * 0x0E;
        local z = ashita.memory.read_uint16(b);
        local dat = ashita.memory.read_uint16(b + 8);
        if z == 0 and dat == 0 and i > 10 then break; end
        if z == zone then
            local sv = ashita.memory.read_uint8(b + 5);
            out[#out + 1] = { zone = z, floor = ashita.memory.read_uint8(b + 2), scale = (sv >= 0x80) and (sv - 0x100) or sv,
                              ox = ashita.memory.read_int16(b + 0x0A), oy = ashita.memory.read_int16(b + 0x0C) };
        end
    end
    return out;
end
function YMAP.best_entry(zid, fl, wx, wy)                            -- the game's floor's map, or the zone's map that shows this spot
    local e = YMAP.entry_of(zid, fl);
    if e == nil or YMAP.cover(zid) == nil or YMAP.covered(e, wx, wy) then return e; end
    for _, e2 in ipairs(YMAP.entries(zid)) do
        if e2.floor ~= e.floor and YMAP.covered(e2, wx, wy) then e2.picked = true; return e2; end
    end
    return e;
end
function YMAP.load_tex(path)
    local t = nil;
    pcall(function()
        local f = io.open(path, 'rb');
        if f == nil then return; end
        local data = f:read('*a');
        f:close();
        local ptr = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0,
                ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0, nil, nil, ptr) == ffi.C.S_OK then
            local tx = d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', ptr[0]));
            t = { tex = tx, ptr = tonumber(ffi.cast('uint32_t', tx)) };
        end
    end);
    return t;
end
function YMAP.update(ent, me, zid)                                   -- the right map for where you are (checked a few times a second)
    local now = os.clock();
    if zid == YMAP.zone and now - YMAP.check_t < 0.5 then return; end
    YMAP.check_t = now;
    local x, y, z = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0, ent:GetLocalPositionZ(me) or 0;
    local fl = YMAP.floor_of(x, y, z);
    if zid == YMAP.zone and fl == YMAP.floor and (YMAP.entry == nil or YMAP.covered(YMAP.entry, x, y)) then return; end
    local e = YMAP.best_entry(zid, fl, x, y);                        -- (still the same map: nothing to load)
    if zid == YMAP.zone and e and YMAP.entry and e.floor == YMAP.entry.floor then YMAP.floor = fl; return; end   -- (still the same map: nothing to load)
    YMAP.zone, YMAP.floor = zid, fl;
    pcall(function() YMAP.name = AshitaCore:GetResourceManager():GetString('zones.names', zid) or ''; end);
    YMAP.entry = e;
    YMAP.tex, YMAP.ltex, YMAP.ntex, YMAP.mtex = nil, nil, nil, nil;
    if YMAP.entry then                                               -- (no map for this exact floor: the zone's first one still shows;
        local dir = (addon.path:gsub('[\\/]+$', '')) .. '\\mapsimg\\';  --  /yui mapinfo tells which is shown, for reports)
        YMAP.tex = YMAP.load_tex(dir .. zid .. '_' .. YMAP.entry.floor .. '.png');        -- the floor and the icons
        YMAP.ltex = YMAP.load_tex(dir .. zid .. '_' .. YMAP.entry.floor .. '_l.png');     -- the lines, white: tinted as drawn
        YMAP.ntex = YMAP.load_tex(dir .. zid .. '_' .. YMAP.entry.floor .. '_n.png');     -- the place names (tinted, softer)
        YMAP.mtex = YMAP.load_tex(dir .. zid .. '_' .. YMAP.entry.floor .. '_m.png');     -- (some maps) the numbered exit boxes, as drawn
    end
end
function YMAP.to_map(wx, wy)                                         -- world (x east, y north) to map pixels (0..512)
    local e = YMAP.entry;
    local k = math.abs(e.scale) / 2560 * 512;
    return wx * k - e.ox, -wy * k - e.oy;
end
function YMAP.mobs_near(ent)                                         -- monsters around, refreshed a few times a second
    local now = os.clock();
    if now - YMAP.mobs_t < 0.25 then return YMAP.mobs; end
    YMAP.mobs_t = now;
    local out = {};
    for i = 1, 0x3FF do
        pcall(function()
            local fl = ent:GetSpawnFlags(i);
            if fl and bit.band(fl, 0x10) ~= 0 and (ent:GetHPPercent(i) or 0) > 0 and (ent:GetRenderFlags0(i) or 0) ~= 0 then
                out[#out + 1] = { ent:GetLocalPositionX(i), ent:GetLocalPositionY(i), i, ent:GetLocalPositionZ(i) or 0 };
            end
        end);
    end
    YMAP.mobs = out;
    return out;
end
YMAP.GP = { ['Mining Point'] = true, ['Harvesting Point'] = true, ['Logging Point'] = true, ['Excavation Point'] = true, ['Clamming Point'] = true };
YMAP.npcs, YMAP.npcs_t = {}, -9;
function YMAP.npcs_near(ent)                                         -- MINIMAP > Gathering points / NPCs: the ones around (the game knows them
    local now = os.clock();                                          --  within ~50 yalms), refreshed twice a second; 'gp' a gathering point, 'npc' an NPC
    if now - YMAP.npcs_t < 0.5 then return YMAP.npcs; end
    YMAP.npcs_t = now;
    local out = {};
    local wn = cfg.map_npcs == true;
    for i = 1, 2303 do                                               -- (past 0x700 too: NPCs the server adds - the EXP Guide)
        pcall(function()
            if (ent:GetRenderFlags0(i) or 0) == 0 then return; end
            if (ent:GetActorPointer(i) or 0) == 0 then return; end   -- (not in the world now: a point mined out (it moves away - the game keeps
            local fl = ent:GetSpawnFlags(i) or 0;                    --  its old name and place), out of range, a hidden NPC)
                                                                     -- (0x01 a player; 0x02 an NPC; 0x20 too: an object - a door, a lamp; 0x10 a monster)
            if bit.band(fl, 0x01) ~= 0 then return; end
            local n = ent:GetName(i);
            if not n or n == '' then return; end
            local kind = nil;
            if YMAP.GP[n] then kind = 'gp';
            elseif wn and bit.band(fl, 0x02) ~= 0 and bit.band(fl, 0x30) == 0 and n:sub(1, 1) ~= '_'
                and not (cfg.map_hpsg ~= false and (n:find('^Home Point') or n == 'Survival Guide')) then kind = 'npc'; end
            if kind then out[#out + 1] = { ent:GetLocalPositionX(i), ent:GetLocalPositionY(i), i, ent:GetLocalPositionZ(i) or 0, kind }; end
        end);
    end
    YMAP.npcs = out;
    return out;
end
-- Widescan > Track: the game sends the tracked monster's place every few seconds (0x0F5: x, height, north, its index,
-- 1 while tracking); its name comes from the Widescan list (0x0F4). On the map: a pulsing ring and its name - off the
-- map, at the map's edge on the way to it. Gone when tracking stops, after 15 s with no news, or on zoning.
YMAP.ws_names = {};
function YMAP.ws_list(e)
    local d = e.data;
    local idx = struct.unpack('H', d, 0x04 + 1);
    local nm = d:sub(0x0C + 1, 0x0C + 16):gsub('%z.*$', '');
    if idx and nm ~= '' then YMAP.ws_names[idx] = nm; end
end
function YMAP.ws_track(e)
    local d = e.data;
    local x, h, y = struct.unpack('f', d, 0x04 + 1), struct.unpack('f', d, 0x08 + 1), struct.unpack('f', d, 0x0C + 1);
    local idx, st = struct.unpack('H', d, 0x12 + 1), struct.unpack('B', d, 0x14 + 1);
    if st ~= 1 then YMAP.track = nil; return; end
    YMAP.track = { idx = idx, x = x, y = y, z = h, t = os.clock() };
end
function YMAP.track_draw(dl, ent, tomap, sc, inside, px, py)
    local T = YMAP.track;
    if not T then return; end
    if os.clock() - T.t > 15 then YMAP.track = nil; return; end
    local wx, wy = T.x, T.y;
    pcall(function()                                                 -- (in range: where it is now, not where it was)
        if (ent:GetRenderFlags0(T.idx) or 0) ~= 0 and (ent:GetHPPercent(T.idx) or 0) > 0 then wx, wy = ent:GetLocalPositionX(T.idx), ent:GetLocalPositionY(T.idx); end
    end);
    local sx, sy = tomap(wx, wy);
    local edge = not inside(sx, sy);
    if edge then                                                     -- (off the map: as far toward it as the map goes)
        local lo, hi = 0, 1;
        for _ = 1, 14 do
            local m = (lo + hi) / 2;
            if inside(px + (sx - px) * m, py + (sy - py) * m) then lo = m; else hi = m; end
        end
        local k = math.max(0, lo - 0.02);
        sx, sy = px + (sx - px) * k, py + (sy - py) * k;
    end
    local c = { 0.40, 0.95, 1.00 };
    local p = (math.sin(os.clock() * 4) + 1) / 2;
    DL.CF(dl, sx, sy, 3.2 * sc + 1.2, U4(0, 0, 0, 0.85), 12);
    DL.CF(dl, sx, sy, 3.2 * sc, U4(c[1], c[2], c[3], 1), 12);
    DL.C(dl, sx, sy, (6 + 3 * p) * sc, U4(c[1], c[2], c[3], 0.9 - 0.5 * p), 20, 1.6);
    local nm = YMAP.ws_names[T.idx];
    if not nm then pcall(function() nm = ent:GetName(T.idx); end); end
    if nm and nm ~= '' then
        local tw_ = tonumber((imgui.CalcTextSize(nm))) or 0;
        local tx_ = sx - tw_ / 2;
        local ty_ = sy - (12 * sc) - imgui.GetTextLineHeight();
        for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do DL.T(dl, tx_ + o[1], ty_ + o[2], U4(0, 0, 0, 0.9), nm); end
        DL.T(dl, tx_, ty_, U4(c[1], c[2], c[3], 1), nm);
    end
end
-- MINIMAP > Zone exits: every zone line (exits.lua - placed as the game's zone files have them, the zone it leads to from
-- LandSandBoat's list) as a gold line across the way out, with "> the next zone" over it. P(x, north, height) -> the screen.
YMAP.exit_names = {};
function YMAP.exits(zid)
    if YMAP.exit_all == nil then
        YMAP.exit_all = false;
        local ok, t = pcall(dofile, (addon.path:gsub('[\\/]+$', '')) .. '\\exits.lua');
        if ok and type(t) == 'table' then YMAP.exit_all = t; end
    end
    return YMAP.exit_all and YMAP.exit_all[zid] or nil;
end
function YMAP.exits_draw(dl, zid, P, sc, inside, myz)
    if cfg.map_exits == false then return; end
    local L = YMAP.exits(zid);
    if not L then return; end
    local c = { 1.00, 0.80, 0.42 };
    local placed = {};                                               -- (two exits close together: their names stacked, not on top of each other)
    local hb_, told_ = YMAP.hudbox, {};                              -- (OmniUI's minimap: the names small, inside its frame, each zone's once - by its nearest way out)
    if hb_ then
        local t_ = {};
        for _, ex in ipairs(L) do local ax_, ay_ = P(ex[1], ex[2], ex[3]); t_[#t_ + 1] = { ex, ax_ and ((ax_ - hb_[6]) ^ 2 + (ay_ - hb_[7]) ^ 2) or 1e12 }; end
        table.sort(t_, function(a, b) return a[2] < b[2]; end);
        L = {}; for i_, q_ in ipairs(t_) do L[i_] = q_[1]; end
    end
    for _, ex in ipairs(L) do
        local fa = 1;
        if myz then fa = 1 - math.max(0, math.min(1, (math.abs(ex[3] - myz) - 8) / 6)); end   -- (on another floor: faded, gone past 14 yalms)
        local cx, cy = P(ex[1], ex[2], ex[3]);
        if fa > 0.05 and cx and inside(cx, cy) then
            local dx, dy;                                            -- (across the way out: the zone line's box along its longer side)
            if ex[5] >= ex[6] then local hw = math.max(3, ex[5] / 2); dx, dy = math.cos(ex[4]) * hw, -math.sin(ex[4]) * hw;
            else local hw = math.max(3, ex[6] / 2); dx, dy = math.sin(ex[4]) * hw, math.cos(ex[4]) * hw; end
            local ax, ay = P(ex[1] - dx, ex[2] - dy, ex[3]);
            local bx, by = P(ex[1] + dx, ex[2] + dy, ex[3]);
            if ax and bx then
                DL.L(dl, ax, ay, bx, by, U4(0, 0, 0, 0.8 * fa), 4.5);
                DL.L(dl, ax, ay, bx, by, U4(c[1], c[2], c[3], fa), 2.5);
            end
            local nm = YMAP.exit_names[ex[7]];
            nm = JP.exit_name(YMAP.exit_names, ex[7], nm);   -- [JP]
            if nm == nil then
                nm = '';
                pcall(function() nm = AshitaCore:GetResourceManager():GetString('zones.names', ex[7]) or ''; end);
                YMAP.exit_names[ex[7]] = nm;
            end
            if nm ~= '' and not (hb_ and told_[nm]) then
                told_[nm] = true;
                local pf_ = hb_ and sized('chat', 11 * hb_[5]) or nil;
                local t_ = nm;
                local tw_ = tonumber((imgui.CalcTextSize(t_))) or 0;
                local lh_ = imgui.GetTextLineHeight();
                local tx_, ty_ = math.floor(cx - tw_ / 2), math.floor(cy - 8 * sc - lh_);
                if hb_ then tx_ = math.floor(math.max(hb_[1], math.min(hb_[3] - tw_, tx_))); ty_ = math.floor(math.max(hb_[2], math.min(hb_[4] - lh_, ty_))); end
                local moved = true;
                while moved do
                    moved = false;
                    for _, r in ipairs(placed) do
                        if tx_ < r[3] and tx_ + tw_ > r[1] and ty_ < r[4] and ty_ + lh_ > r[2] then ty_ = r[2] - lh_ - 1; moved = true; end
                    end
                end
                placed[#placed + 1] = { tx_, ty_, tx_ + tw_, ty_ + lh_ };
                for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do DL.T(dl, tx_ + o[1], ty_ + o[2], U4(0, 0, 0, 0.9 * fa), t_); end
                DL.T(dl, tx_, ty_, U4(c[1], c[2], c[3], fa), t_);
                if pf_ then unsized(pf_); end
            end
        end
    end
end
YMAP.HPSG = {                                                       -- (MINIMAP > Home Points / Survival Guides: zone -> { kind, x, north, height } - from
                                                                     --  LandSandBoat's zone NPC lists: the towns' first Home Points and the Survival Guides)
    [2] = { {'sg',225,-528,-2} },
    [4] = { {'sg',495,728,-3} },
    [11] = { {'sg',-262,-54,8} },
    [24] = { {'sg',-554,-56,-6.2} },
    [25] = { {'sg',-61,261,-30} },
    [26] = { {'hp',-1.25,107.425,-27.907}, {'sg',-5,102,-28} },
    [27] = { {'sg',252,-266,0} },
    [28] = { {'sg',-220,57,-12} },
    [50] = { {'hp',-21.13,-20.944,0}, {'sg',134,17,0} },
    [51] = { {'sg',-839,98,-20} },
    [53] = { {'hp',-19.86,-25.441,0}, {'sg',-20,-33,0} },
    [54] = { {'sg',475,-20,-15.85} },
    [62] = { {'sg',504,241,-0.41} },
    [65] = { {'sg',218,-104,-24} },
    [68] = { {'sg',4,-91,20.5} },
    [79] = { {'sg',-659,340,-13} },
    [80] = { {'hp',-85.468,-66.454,1}, {'sg',82,-68,1} },
    [81] = { {'sg',661,-599,-19} },
    [82] = { {'sg',-196,-498,-7.1} },
    [83] = { {'sg',-521,207,-32.5} },
    [84] = { {'sg',-404,-163,-16} },
    [87] = { {'hp',-293.048,-102.558,-10}, {'sg',-247,95,0} },
    [88] = { {'sg',-289,533,38.5} },
    [89] = { {'sg',794,772,71.5} },
    [90] = { {'sg',549,-341,24.5} },
    [91] = { {'sg',-37,-866,0.61} },
    [94] = { {'hp',-32.022,131.741,-5}, {'sg',-58,216,-5.368} },
    [95] = { {'sg',83,567,-25} },
    [96] = { {'sg',126,606,-21.2} },
    [97] = { {'sg',734,-10,-33.63} },
    [98] = { {'sg',476,-437,-8} },
    [100] = { {'sg',-452.571,-217.97,-19.807} },
    [102] = { {'sg',775,-18,28.5} },
    [103] = { {'sg',137,98,-7.46} },
    [104] = { {'sg',63,-14,0.4} },
    [105] = { {'sg',-67,449,-2} },
    [106] = { {'sg',-582.687,52.281,40.107} },
    [108] = { {'sg',-222,827,71.2} },
    [109] = { {'sg',467,410,24.49} },
    [110] = { {'sg',-228,386,4.12} },
    [111] = { {'sg',-28,-125,-59.56} },
    [112] = { {'sg',204,-203,-24} },
    [113] = { {'sg',-188,-67,8} },
    [114] = { {'sg',-260,-265,8.5} },
    [115] = { {'sg',-13.322,315.696,-12.459} },
    [117] = { {'sg',-160,648,47} },
    [118] = { {'sg',-485.7,46.2,-32} },
    [119] = { {'sg',-297,423,16.852} },
    [120] = { {'sg',344,-256,5.66} },
    [121] = { {'sg',-45,-151,0.2} },
    [122] = { {'sg',15,53,-28} },
    [123] = { {'sg',-239.5,-404,0} },
    [124] = { {'sg',197,-81,0} },
    [125] = { {'sg',420,11,-3.29} },
    [126] = { {'sg',-252,297,-20} },
    [127] = { {'sg',336,-74,26.13} },
    [128] = { {'sg',-167,24,-8.26} },
    [130] = { {'sg',13,-593,-54} },
    [136] = { {'sg',-144,234,-80} },
    [138] = { {'sg',372,-25,-12} },
    [141] = { {'sg',-143,7,-20} },
    [147] = { {'sg',-264,107,1.55} },
    [149] = { {'sg',223,-10,-0.7} },
    [151] = { {'sg',-221,-13,0.25} },
    [154] = { {'sg',-61,-33,-1.4} },
    [159] = { {'sg',60,57,-8} },
    [161] = { {'sg',372,-25,-12} },
    [164] = { {'sg',-303,127.5,-6.118} },
    [166] = { {'sg',-146,-298,4.11} },
    [167] = { {'sg',-11.7,25.377,0.02} },
    [169] = { {'sg',-308.216,262,15.999} },
    [171] = { {'sg',364,-23,-32.4} },
    [172] = { {'sg',-10,7,0} },
    [173] = { {'sg',-463,-23,-10} },
    [174] = { {'sg',-16,-237,-20.81} },
    [175] = { {'sg',418,-99.5,-52.5} },
    [176] = { {'sg',223,335,-24} },
    [184] = { {'sg',464,-51,0} },
    [190] = { {'sg',-119,248.5,0} },
    [191] = { {'sg',-24,1,-0.35} },
    [192] = { {'sg',453,182.3,-8} },
    [193] = { {'sg',-104,633,-0.22} },
    [195] = { {'sg',418,-99.5,-52.5} },
    [196] = { {'sg',60,-266,-68} },
    [197] = { {'sg',364,-23,-32.4} },
    [198] = { {'sg',-338,-179,-12.35} },
    [200] = { {'sg',-383,363.5,-6.118} },
    [205] = { {'sg',89,-297,0.26} },
    [212] = { {'sg',296,64,-40.7} },
    [213] = { {'sg',-63,-280,-20.26} },
    [230] = { {'hp',-85.468,-66.454,1} },
    [231] = { {'hp',-178.101,71.279,4}, {'sg',-174,80,4} },
    [232] = { {'hp',-38,-63,-4} },
    [234] = { {'hp',39.189,-42.618,0}, {'sg',20,-115,0} },
    [235] = { {'hp',-344,-155,-10} },
    [236] = { {'hp',126,8,8.5} },
    [238] = { {'hp',-32.022,131.741,-5} },
    [240] = { {'hp',-188,101,-4}, {'sg',-220,179,-8.284} },
    [241] = { {'hp',9.088,-0.383,-2.5} },
    [243] = { {'sg',43,-69,10} },
    [244] = { {'hp',-98.981,167.569,0} },
    [245] = { {'hp',-98.588,-183.416,0} },
    [246] = { {'hp',37.076,8.831,0} },
    [247] = { {'hp',-29.276,-76.585,0}, {'sg',-3.5,-95,-2.502} },
    [248] = { {'hp',36.117,34.635,-10.729} },
    [249] = { {'hp',-12.75,87.286,-15.791} },
    [250] = { {'hp',77.654,-94.457,-13}, {'sg',-40,-93,-10} },
    [252] = { {'hp',-26.91,-47.164,0.296}, {'sg',-13,-34,1} },
    [257] = { {'sg',-50,-120,0} },
};
function YMAP.hpsg_draw(dl, zid, P, sc, inside, myz)              -- (a pale blue crystal: a Home Point; a small tan book: a Survival Guide - always, as the game's map: the game only knows NPCs near you)
    if cfg.map_hpsg == false then return; end
    local L = YMAP.HPSG[zid];
    if not L then return; end
    for _, o in ipairs(L) do
        local fa = 1;
        if myz then fa = 1 - math.max(0, math.min(1, (math.abs(o[4] - myz) - 8) / 6)); end   -- (on another floor: faded)
        fa = math.max(fa, 0.35);
        local cx, cy = P(o[2], o[3], o[4]);
        if cx and inside(cx, cy) then
            if o[1] == 'hp' then
                local r = 3.4 * sc;
                local function gem(k) return { { cx, cy - r * 1.6 - k }, { cx + r + k, cy }, { cx, cy + r * 1.6 + k }, { cx - r - k, cy } }; end
                ALLY.poly(dl, gem(1.3), U4(0, 0, 0, 0.85 * fa));
                ALLY.poly(dl, gem(0), U4(0.55, 0.80, 1.0, fa));
                ALLY.poly(dl, { { cx, cy - r * 1.6 }, { cx, cy + r * 1.6 }, { cx - r, cy } }, U4(0.85, 0.95, 1.0, fa));   -- (its lit facet)
            else
                local w, h = 4.2 * sc, 3.2 * sc;
                DL.RF(dl, cx - w - 1.2, cy - h - 1.2, cx + w + 1.2, cy + h + 1.2, U4(0, 0, 0, 0.85 * fa), 1.5 * sc);
                DL.RF(dl, cx - w, cy - h, cx + w, cy + h, U4(0.93, 0.80, 0.55, fa), 1.2 * sc);
                DL.RF(dl, math.floor(cx) - 0.5, cy - h, math.floor(cx) + 0.5, cy + h, U4(0.35, 0.25, 0.12, fa), 0);   -- (its spine)
            end
        end
    end
end
-- Your target is a player outside your party / alliance (players are entity 0x400-0x6FF; the party has its own dots)
YMAP.PCCOL = { 0.80, 0.88, 1.0, 1 };
function YMAP.tgt_pc(party, zid, tidx)
    if tidx < 0x400 or tidx > 0x6FF then return false; end
    for i = 0, 17 do
        if party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == zid and party:GetMemberTargetIndex(i) == tidx then return false; end
    end
    return true;
end
-- What sits on the map: monsters, the party in their role colours, the target, and you (the glowing arrow)
function YMAP.marks(dl, ent, party, zid, me, tomap, sc, inside, tilted)
    local tidx = target_index() or 0;
    local function dot(wx, wy, col, r, ring)
        local sx, sy = tomap(wx, wy);
        if not inside(sx, sy) then return; end
        DL.CF(dl, sx, sy, r + 1.2, U4(0, 0, 0, 0.85), 12);
        DL.CF(dl, sx, sy, r, u32(col), 12);
        if ring then DL.C(dl, sx, sy, r + 4 * sc, U4(1, 1, 1, 0.95), 16, 1.6); end
    end
    if cfg.map_gp ~= false or cfg.map_npcs == true then             -- MINIMAP > Gathering points (a gold diamond) / NPCs (a small green dot) - another floor fades
        local myz = ent:GetLocalPositionZ(me) or 0;
        for _, m in ipairs(YMAP.npcs_near(ent)) do
            local fa = 1 - math.max(0, math.min(1, (math.abs((m[4] or myz) - myz) - 6) / 4));
            if fa > 0.05 or m[3] == tidx then
                local sx, sy = tomap(m[1], m[2]);
                if inside(sx, sy) then
                    if m[5] == 'gp' and cfg.map_gp ~= false then
                        local r = 3.6 * sc;
                        local a_ = math.max(fa, 0.3);
                        local pts = { { sx, sy - r - 1.2 }, { sx + r + 1.2, sy }, { sx, sy + r + 1.2 }, { sx - r - 1.2, sy } };
                        ALLY.poly(dl, pts, U4(0, 0, 0, 0.85 * a_));
                        ALLY.poly(dl, { { sx, sy - r }, { sx + r, sy }, { sx, sy + r }, { sx - r, sy } }, U4(1.0, 0.80, 0.30, a_));
                        if m[3] == tidx then DL.C(dl, sx, sy, r + 4 * sc, U4(1, 1, 1, 0.95), 16, 1.6); end
                    elseif m[5] == 'npc' then
                        dot(m[1], m[2], { 0.45, 0.90, 0.55, 0.85 * math.max(fa, 0.3) }, 1.8 * sc, m[3] == tidx);
                    end
                end
            end
        end
    end
    if cfg.map_mobs ~= false then                                   -- (monsters on another floor - over 6 yalms up or down - fade, gone past 10)
        local myz = ent:GetLocalPositionZ(me) or 0;
        for _, m in ipairs(YMAP.mobs_near(ent)) do
            local fa = 1 - math.max(0, math.min(1, (math.abs((m[4] or myz) - myz) - 6) / 4));
            if fa > 0.05 or m[3] == tidx then dot(m[1], m[2], { 0.89, 0.35, 0.33, 0.9 * math.max(fa, 0.3) }, 2.4 * sc, m[3] == tidx); end
        end
    end
    for i = 1, 17 do
        if party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == zid then
            local idx = party:GetMemberTargetIndex(i) or 0;
            if idx ~= 0 then
                local tc = ALLY.tagcol(party:GetMemberMainJob(i))[1];
                local col = (i < 6) and { tc[1], tc[2], tc[3], 1 } or { 0.70, 0.69, 0.75, 0.9 };
                dot(ent:GetLocalPositionX(idx) or 0, ent:GetLocalPositionY(idx) or 0, col, 3.2 * sc, idx == tidx);
            end
        end
    end
    if tidx ~= 0 and tidx ~= me then
        local ok, tx, ty = pcall(function() return ent:GetLocalPositionX(tidx), ent:GetLocalPositionY(tidx); end);
        if ok and tx then
            local sx, sy = tomap(tx, ty);
            if inside(sx, sy) and YMAP.tgt_pc(party, zid, tidx) then dot(tx, ty, YMAP.PCCOL, 3.2 * sc, false); end   -- (a player outside the party: a pale blue dot)
            if inside(sx, sy) then DL.C(dl, sx, sy, 5 * sc, U4(1, 1, 1, 0.95), 16, 1.6); end
        end
    end
    local px, py = tomap(ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0);
    YUI_TINTW(YMAP.exits_draw, dl, zid, function(wx, wy) return tomap(wx, wy); end, sc, inside, ent:GetLocalPositionZ(me));   -- (MINIMAP > Zone exits)
    pcall(YMAP.hpsg_draw, dl, zid, function(wx, wy) return tomap(wx, wy); end, sc, inside, ent:GetLocalPositionZ(me));    -- (MINIMAP > Home Points / Survival Guides)
    pcall(YMAP.track_draw, dl, ent, tomap, sc, inside, px, py);     -- (Widescan > Track: the monster you track)
    local yaw = 0;
    pcall(function() yaw = ent:GetLocalPositionYaw(me) or 0; end);
    local fx, fy = math.cos(yaw), math.sin(yaw);
    if tilted then                                                   -- (a tilted map: the way you face, as the view shows it - a step ahead, seen)
        local wx, wy = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
        local ax, ay = tomap(wx + math.cos(yaw) * 2, wy - math.sin(yaw) * 2);
        local dx, dy = ax - px, ay - py;
        local L = math.sqrt(dx * dx + dy * dy);
        if L > 1e-3 then fx, fy = dx / L, dy / L; end
    end
    if YMAP.hudbox then return; end                                  -- (OmniUI's own arrow is drawn there)
    do                                                               -- you: the neon outline arrow (images/map_arrow.png), turned your way
        local h = 9.5 * sc;
        local t = C.tex_at('map_arrow.png', math.max(16, math.min(256, math.floor(h * 2 + 0.5)))) or tex('map_arrow.png');
        if t then
            local rx, ry = -fy, fx;                                  -- (the picture's right, as it turns)
            local ok = pcall(function()
                dl:AddImageQuad(t.ptr, { px + (fx - rx) * h, py + (fy - ry) * h }, { px + (fx + rx) * h, py + (fy + ry) * h },
                    { px + (-fx + rx) * h, py + (-fy + ry) * h }, { px + (-fx - rx) * h, py + (-fy - ry) * h },
                    { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, YMAP.acol());   -- (white, tinted: MINIMAP > Your arrow)
            end);
            if ok then return; end
        end
    end
    local s = 7 * sc;
    local tip = { px + fx * s, py + fy * s };
    local l = { px - fx * s * 0.7 - fy * s * 0.65, py - fy * s * 0.7 + fx * s * 0.65 };
    local r = { px - fx * s * 0.7 + fy * s * 0.65, py - fy * s * 0.7 - fx * s * 0.65 };
    local back = { px - fx * s * 0.35, py - fy * s * 0.35 };
    ALLY.poly(dl, { tip, r, back }, U4(0.95, 0.45, 0.06, 1));
    ALLY.poly(dl, { tip, back, l }, U4(0.95, 0.45, 0.06, 1));
    local wc = U4(1, 1, 1, 1);
    dl:AddLine(tip, l, wc, 1.2); dl:AddLine(l, back, wc, 1.2); dl:AddLine(back, r, wc, 1.2); dl:AddLine(r, tip, wc, 1.2);
end
-- MINIMAP > Tilt the map: in a zone with no 3D shape (most of the open country), its map is laid flat on the ground under
-- you and seen by the 3D look's camera - behind you, tilted, turning with you - so every zone reads the same way.
-- Drawn in tiles (each one placed by the camera, a little see-through toward the edge); you, your party and monsters
-- sit on it.
function YMAP.tilt2d(dl, ent, party, zid, me, sc, x, y, M, W, H)
    W, H = W or M, H or M;                                           -- (a map that isn't square: the Visor frame)
    local e = YMAP.entry;
    local kk = math.abs(e.scale) / 2560 * 512;                       -- (map pixels a yalm)
    local X, Y = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0;
    local yaw = (cfg.map3d_follow ~= false) and YMAP.d3facing(ent, me) or 0;
    local R2 = math.max(8, tonumber(cfg.map_zoom) or 60);            -- (the zoom: map pixels to the edge, as the flat map has it)
    local pitch, dist = 0.95, R2 / kk * 0.62;                        -- (the camera's distance in yalms: about as much ground as the flat map)
    local cy_, sy_ = math.cos(yaw), math.sin(yaw);
    local cp, sp = math.cos(pitch), math.sin(pitch);
    local f = H * 1.1;
    local cxs, cys = x + W / 2, y + H / 2;
    local function proj(wx, wy)                                      -- (a spot on the ground at your height -> the screen)
        local dx, dn = wx - X, wy - Y;
        local rx = dx * cy_ - dn * sy_;
        local rn = dx * sy_ + dn * cy_;
        local depth = rn * cp + dist;
        if depth < 1 then return nil; end
        return cxs + f * rx / depth, cys - f * (rn * sp) / depth;
    end
    local pmx, pmy = YMAP.to_map(X, Y);
    local Rm = R2 * 2.2 * math.max(1, W / H);                                             -- (how much of the map round you: past the view's edge)
    local N = 22;
    local step = Rm * 2 / N;
    C.clip(dl, { x + 2, y + 2 }, { x + W - 2, y + H - 2 }, true);
    local layers = { { YMAP.tex, nil }, { YMAP.ltex, 'l' }, { YMAP.ntex, 'n' } };
    for pass = 1, 3 do
        local tx_ = layers[pass][1];
        if tx_ then
            for i = 0, N - 1 do
                for j = 0, N - 1 do
                    local m0x, m0y = pmx - Rm + i * step, pmy - Rm + j * step;
                    local m1x, m1y = m0x + step, m0y + step;
                    local a0, b0, a1, b1 = math.max(0, m0x), math.max(0, m0y), math.min(512, m1x), math.min(512, m1y);
                    if a1 > a0 and b1 > b0 then
                        local function w(mx_, my_) return (mx_ + e.ox) / kk, -(my_ + e.oy) / kk; end   -- (map pixels -> the world)
                        local p1x, p1y = proj(w(a0, b0));
                        local p2x, p2y = proj(w(a1, b0));
                        local p3x, p3y = proj(w(a1, b1));
                        local p4x, p4y = proj(w(a0, b1));
                        if p1x and p2x and p3x and p4x then
                            local al = 1;                            -- (solid: the minimap's soft dark ground under it does the fading)
                            do
                                local uv1, uv2, uv3, uv4 = { a0 / 512, b0 / 512 }, { a1 / 512, b0 / 512 }, { a1 / 512, b1 / 512 }, { a0 / 512, b1 / 512 };
                                if pass == 2 then                    -- (the lines: a dark copy a pixel down first, readable over snow)
                                    pcall(function() dl:AddImageQuad(tx_.ptr, { p1x + 1, p1y + 1 }, { p2x + 1, p2y + 1 }, { p3x + 1, p3y + 1 }, { p4x + 1, p4y + 1 }, uv1, uv2, uv3, uv4, U4(0, 0, 0, 0.30 * al)); end);   -- (lighter: a full dark copy made the lines look thick)
                                end
                                local c_ = (pass == 1) and { 1, 1, 1 } or YMAP.linecol();
                                if pass == 2 then al = al * 0.72; end    -- (the lines a little softer: thinner-looking on the tilted map)
                                if pass == 3 then c_ = { c_[1] * 0.66, c_[2] * 0.66, c_[3] * 0.66 }; end
                                pcall(function() dl:AddImageQuad(tx_.ptr, { p1x, p1y }, { p2x, p2y }, { p3x, p3y }, { p4x, p4y }, uv1, uv2, uv3, uv4, U4(c_[1], c_[2], c_[3], al)); end);
                            end
                        end
                    end
                end
            end
        end
    end
    dl:PopClipRect();
    local function tomap(wx, wy) local sx_, sy_ = proj(wx, wy); if not sx_ then return -9999, -9999; end return sx_, sy_; end
    local function inside(sx_, sy_)
        local qx, qy = sx_ - cxs, sy_ - cys;
        return sx_ > x + 2 and sx_ < x + W - 2 and sy_ > y + 2 and sy_ < y + H - 2 and (qx / (W * 0.47)) ^ 2 + (qy / (H * 0.47)) ^ 2 < 1;
    end
    YMAP.marks(dl, ent, party, zid, me, tomap, sc, inside, true);
end
-- The 3D map (/yui map3d, and the minimap's 3D look): the zone's own shape in 3D - the edges of its collision mesh
-- (maps3d\<zone>.lua, made from LandSandBoat's xiNavmeshOBJs, GPL-3.0) in the map's line colour, round you. Drag the
-- window to turn it, the wheel zooms; far lines fade. You, your party, monsters and your target sit on it.
YMAP.d3 = { yaw = 0.0, pitch = 0.95, dist = 110, zone = -1, on = false };
function YMAP.d3load(zid)
    local D = YMAP.d3;
    if D.zone == zid then return D.mesh; end
    D.zone, D.mesh, D.hs = zid, nil, nil;
    local path = (addon.path:gsub('[\\/]+$', '')) .. '\\maps3d\\' .. tostring(zid) .. '.lua';
    local f = io.open(path, 'r');
    if f == nil then return nil; end
    f:close();
    local ok, m = pcall(dofile, path);
    if ok and type(m) == 'table' and m.v and m.e then D.mesh = m; D.sx, D.sy, D.sd = {}, {}, {}; end
    return D.mesh;
end
function YMAP.d3height(m, X, Y, Z)                                   -- (which way up the game's height runs against the mesh: once a zone)
    local best, sgn = 1e9, -1;
    local v = m.v;
    for i = 1, #v, 3 do
        local dx, dy = v[i] - X, v[i + 2] - Y;
        if dx * dx + dy * dy < 9 then
            local a, b = math.abs(v[i + 1] - Z), math.abs(v[i + 1] + Z);
            if a < best then best, sgn = a, 1; end
            if b < best then best, sgn = b, -1; end
        end
    end
    return sgn;
end
function YMAP.d3facing(ent, me)                                      -- (a camera yaw behind you, looking the way you face)
    local gy = 0;
    pcall(function() gy = ent:GetLocalPositionYaw(me) or 0; end);
    return math.atan2(math.cos(gy), -math.sin(gy));
end
-- The 3D drawing itself, into the box vx, vy, W, H: the zone's lines, then what sits on it
function YMAP.cell(X, Y)                                             -- your square on the game's grid, as the game writes it: "H-7"
    if not (YMAP.entry and YMAP.entry.scale and YMAP.entry.scale ~= 0) then return nil; end
    local mx, my = YMAP.to_map(X, Y);
    local c, r = math.floor((mx - 16) / 32), math.floor((my - 16) / 32) + 1;
    if c < 0 or c > 14 or r < 1 or r > 15 then return nil; end
    return string.char(65 + c) .. '-' .. r;
end
function YMAP.d3render(dl, m, ent, party, zid, me, sc, vx, vy, W, H, yaw, pitch, dist, soft, grid)
    local D = YMAP.d3;
    local X, Y, Z = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0, ent:GetLocalPositionZ(me) or 0;
    D.hs = -1;                                                       -- (the mesh's height runs against the game's: checked on every zone with
                                                                     --  known positions; guessing it from nearby points went wrong where few lines are)
    local hs = D.hs;
    local tx, th, ty = X, Z * hs, Y;
    local cy_, sy_ = math.cos(yaw), math.sin(yaw);
    local cp, sp = math.cos(pitch), math.sin(pitch);
    local f = H * 1.1;
    local cxs, cys = vx + W / 2, vy + H / 2;
    local function proj(px, ph, py)                                  -- a world point -> the screen (nil behind the camera)
        local dx, dh, dn = px - tx, ph - th, py - ty;
        local rx = dx * cy_ - dn * sy_;
        local rn = dx * sy_ + dn * cy_;
        local depth = -dh * sp + rn * cp + dist;
        if depth < 1 then return nil; end
        local up = dh * cp + rn * sp;
        return cxs + f * rx / depth, cys - f * up / depth, depth;
    end
    local v, e = m.v, m.e;
    local SX, SY, SD = D.sx, D.sy, D.sd;
    local n = #v / 3;
    for i = 1, n do
        local j = i * 3 - 2;
        local dx, dh, dn = v[j] - tx, v[j + 1] - th, v[j + 2] - ty;
        local rx = dx * cy_ - dn * sy_;
        local rn = dx * sy_ + dn * cy_;
        local depth = -dh * sp + rn * cp + dist;
        if depth < 1 then SD[i] = -1; else
            SD[i] = depth;
            SX[i] = cxs + f * rx / depth;
            SY[i] = cys - f * (dh * cp + rn * sp) / depth;
        end
    end
    C.clip(dl, { vx + 2, vy + 2 }, { vx + W - 2, vy + H - 2 }, true);
    local lc = YMAP.linecol();
    local fade = dist * 2.6;
    local x0, x1, y0, y1 = vx, vx + W, vy, vy + H;
    local cols = {};                                                 -- (a handful of brightness steps, made once a frame)
    for k = 0, 8 do cols[k] = U4(lc[1], lc[2], lc[3], 0.18 + 0.82 * k / 8); end
    local softc = {};                                                -- (the soft edge: from nothing to full, in 16 steps)
    for k = 0, 16 do softc[k] = U4(lc[1], lc[2], lc[3], k / 16); end
    local blackc = {};                                               -- (the outline: black, a little softer than the line)
    for k = 0, 16 do blackc[k] = U4(0, 0, 0, 0.75 * k / 16); end
    -- (open country: past m.net come the lines of the ground's net - left out: bent over the hills, it read as a crooked
    --  copy of the position grid)
    local netk = m.net or (#e + 1);
    local last = netk - 1;
    -- (the minimap: a black outline under every line first, so they read over bright ground; then the lines)
    for pass = (soft and 1 or 2), 2 do
    for k = 1, last, 2 do
        local a, b = e[k], e[k + 1];
        local da, db = SD[a], SD[b];
        if da > 0 and db > 0 then
            local ax, ay, bx_, by_ = SX[a], SY[a], SX[b], SY[b];
            if not ((ax < x0 and bx_ < x0) or (ax > x1 and bx_ > x1) or (ay < y0 and by_ < y0) or (ay > y1 and by_ > y1)) then
                local t = 1 - (da + db) / (2 * fade);
                local dim = (k >= netk) and 0.28 or 1;
                local fh = math.max(math.abs(v[a * 3 - 1] - th), math.abs(v[b * 3 - 1] - th));   -- (other floors fade out: only yours shows, a little above
                local hx, hy = (v[a * 3 - 2] + v[b * 3 - 2]) / 2 - tx, (v[a * 3] + v[b * 3]) / 2 - ty;   --  and below for steps and ramps -
                local tol = 3.5 + math.min(3, 0.08 * math.sqrt(hx * hx + hy * hy));   --  a little more further away (ramps); tunnels stacked
                if fh > tol then dim = dim * math.max(0, 1 - (fh - tol) / 4.5); end   --  right above or under you still fades)
                if soft or dim < 1 then                              -- (no edge at all: the lines fade out in a circle)
                    local ef = 1;
                    if soft then
                        local ex, ey = ((ax + bx_) / 2 - cxs) / (W / 2), ((ay + by_) / 2 - cys) / (H / 2);
                        ef = math.max(0, math.min(1, (1 - math.sqrt(ex * ex + ey * ey)) / 0.32));
                    end
                    local a_ = (0.18 + 0.82 * math.max(0, math.min(1, t))) * ef * dim;
                    if a_ > 0.03 then
                        if pass == 1 then DL.L(dl, ax, ay, bx_, by_, blackc[math.floor(a_ * 16 + 0.5)], 3);
                        else DL.L(dl, ax, ay, bx_, by_, softc[math.floor(a_ * 16 + 0.5)], 1); end
                    end
                else
                    local step = math.floor(math.max(0, math.min(1, t)) * 8 + 0.5);
                    DL.L(dl, ax, ay, bx_, by_, cols[step], 1);
                end
            end
        end
    end
    end
    if grid and YMAP.entry and YMAP.entry.scale and YMAP.entry.scale ~= 0 then   -- the position grid (A-O, 1-15) on the ground, at your height
        local en = YMAP.entry;
        local kk = math.abs(en.scale) / 2560 * 512;
        local function w2(mx_, my_) return (mx_ + en.ox) / kk, -(my_ + en.oy) / kk; end   -- (map pixels -> the world)
        local function fadeat(sx_, sy_)
            if not soft then return 1; end
            local ex, ey = (sx_ - cxs) / (W / 2), (sy_ - cys) / (H / 2);
            return math.max(0, math.min(1, (1 - math.sqrt(ex * ex + ey * ey)) / 0.32));
        end
        local function seg(m0x, m0y, m1x, m1y, a_)
            for q = 0, 11 do                                         -- (in pieces: a long line still bends right in perspective)
                local ax0, ay0 = w2(m0x + (m1x - m0x) * q / 12, m0y + (m1y - m0y) * q / 12);
                local ax1, ay1 = w2(m0x + (m1x - m0x) * (q + 1) / 12, m0y + (m1y - m0y) * (q + 1) / 12);
                local sx0, sy0 = proj(ax0, th, ay0);
                local sx1, sy1 = proj(ax1, th, ay1);
                if sx0 and sx1 then
                    local al = a_ * fadeat((sx0 + sx1) / 2, (sy0 + sy1) / 2);
                    if al > 0.01 then DL.L(dl, sx0, sy0, sx1, sy1, U4(lc[1], lc[2], lc[3], al), 1); end
                end
            end
        end
        for i = 0, 15 do
            local v = 16 + 32 * i;
            seg(v, 16, v, 496, 0.24);
            seg(16, v, 496, v, 0.24);
        end
        local pg = sized('chat', 12 * sc);
        -- its letters along the top and bottom borders and numbers down both sides, as the game's maps have them: each
        -- one where its column / row crosses the view (taken through where you stand)
        local pmx, pmy = YMAP.to_map(X, Y);
        local lh_ = imgui.GetTextLineHeight();
        local lcol_ = { lc[1], lc[2], lc[3], 0.9 };
        for i = 0, 14 do
            local c = 32 + 32 * i;
            local wx_, wy_ = w2(c, pmy);                             -- (column i, at your row)
            local sx_ = proj(wx_, th, wy_);
            if sx_ and sx_ > x0 + 14 and sx_ < x1 - 14 then
                local L_ = string.char(65 + i);
                local tw_ = imgui.CalcTextSize(L_);
                outlined(dl, math.floor(sx_ - tw_ / 2), math.floor(y0 + 4 * sc), L_, lcol_);
                outlined(dl, math.floor(sx_ - tw_ / 2), math.floor(y1 - lh_ - 4 * sc), L_, lcol_);
            end
            local wx2, wy2 = w2(pmx, c);                             -- (row i, at your column)
            local _, sy_ = proj(wx2, th, wy2);
            if sy_ and sy_ > y0 + lh_ + 8 and sy_ < y1 - lh_ - 8 then
                local N_ = tostring(i + 1);
                local nw_ = imgui.CalcTextSize(N_);
                outlined(dl, math.floor(x0 + 6 * sc), math.floor(sy_ - lh_ / 2), N_, lcol_);
                outlined(dl, math.floor(x1 - nw_ - 6 * sc), math.floor(sy_ - lh_ / 2), N_, lcol_);
            end
        end
        unsized(pg);
    end
    local tidx = target_index() or 0;
    local function dot(wx, wy, wz, col, r, ring)
        local px, py = proj(wx, wz * hs, wy);
        if px == nil or px < x0 or px > x1 or py < y0 or py > y1 then return; end
        if soft then                                                 -- (outside the circle: not shown)
            local ex, ey = (px - cxs) / (W / 2), (py - cys) / (H / 2);
            if ex * ex + ey * ey > 0.80 then return; end
        end
        DL.CF(dl, px, py, r + 1.2, U4(0, 0, 0, 0.85), 12);
        DL.CF(dl, px, py, r, u32(col), 12);
        if ring then DL.C(dl, px, py, r + 4 * sc, U4(1, 1, 1, 0.95), 16, 1.6); end
    end
    if cfg.map_gp ~= false or cfg.map_npcs == true then             -- MINIMAP > Gathering points (a gold diamond) / NPCs (a small green dot)
        for _, mo in ipairs(YMAP.npcs_near(ent)) do
            local mz = mo[4] or Z;
            local fa = 1 - math.max(0, math.min(1, (math.abs(mz - Z) - 6) / 4));
            if fa > 0.05 or mo[3] == tidx then
                if mo[5] == 'gp' and cfg.map_gp ~= false then
                    local px, py = proj(mo[1], mz * hs, mo[2]);
                    local okp = px ~= nil and px >= x0 and px <= x1 and py >= y0 and py <= y1;
                    if okp and soft then
                        local ex, ey = (px - cxs) / (W / 2), (py - cys) / (H / 2);
                        okp = ex * ex + ey * ey <= 0.80;
                    end
                    if okp then
                        local r = 3.8 * sc;
                        local a_ = math.max(fa, 0.3);
                        ALLY.poly(dl, { { px, py - r - 1.2 }, { px + r + 1.2, py }, { px, py + r + 1.2 }, { px - r - 1.2, py } }, U4(0, 0, 0, 0.85 * a_));
                        ALLY.poly(dl, { { px, py - r }, { px + r, py }, { px, py + r }, { px - r, py } }, U4(1.0, 0.80, 0.30, a_));
                        if mo[3] == tidx then DL.C(dl, px, py, r + 4 * sc, U4(1, 1, 1, 0.95), 16, 1.6); end
                    end
                elseif mo[5] == 'npc' then
                    dot(mo[1], mo[2], mz, { 0.45, 0.90, 0.55, 0.85 * math.max(fa, 0.3) }, 1.9 * sc, mo[3] == tidx);
                end
            end
        end
    end
    if cfg.map_mobs ~= false then
        for _, mo in ipairs(YMAP.mobs_near(ent)) do
            local ok, mz = pcall(function() return ent:GetLocalPositionZ(mo[3]); end);
            mz = (ok and mz) or Z;
            local fa = 1 - math.max(0, math.min(1, (math.abs(mz - Z) - 6) / 4));   -- (another floor: faded, gone past 10 yalms)
            if fa > 0.05 or mo[3] == tidx then dot(mo[1], mo[2], mz, { 0.89, 0.35, 0.33, 0.9 * math.max(fa, 0.3) }, 2.6 * sc, mo[3] == tidx); end
        end
    end
    for i = 1, 17 do
        if party:GetMemberIsActive(i) ~= 0 and party:GetMemberZone(i) == zid then
            local idx = party:GetMemberTargetIndex(i) or 0;
            if idx ~= 0 then
                local tc = ALLY.tagcol(party:GetMemberMainJob(i))[1];
                local col = (i < 6) and { tc[1], tc[2], tc[3], 1 } or { 0.70, 0.69, 0.75, 0.9 };
                dot(ent:GetLocalPositionX(idx) or 0, ent:GetLocalPositionY(idx) or 0, ent:GetLocalPositionZ(idx) or 0, col, 3.4 * sc, idx == tidx);
            end
        end
    end
    if tidx ~= 0 and tidx ~= me and YMAP.tgt_pc(party, zid, tidx) then   -- (your target, a player outside the party: a pale blue dot with the ring)
        local ok, tx, ty, tz = pcall(function() return ent:GetLocalPositionX(tidx), ent:GetLocalPositionY(tidx), ent:GetLocalPositionZ(tidx); end);
        if ok and tx then dot(tx, ty, tz or Z, YMAP.PCCOL, 3.4 * sc, true); end
    end
    do                                                               -- you: the arrow, laid on the ground and turned your way
        local gy = 0;
        pcall(function() gy = ent:GetLocalPositionYaw(me) or 0; end);
        local fx, fy = math.cos(gy), -math.sin(gy);                  -- (the game's yaw: 0 east, turning towards south)
        local L_ = 2.2;
        local ax, ay = proj(X + fx * L_, th, Y + fy * L_);
        local lx_, ly_ = proj(X - fx * L_ * 0.7 - fy * L_ * 0.7, th, Y - fy * L_ * 0.7 + fx * L_ * 0.7);
        local rx_, ry_ = proj(X - fx * L_ * 0.7 + fy * L_ * 0.7, th, Y - fy * L_ * 0.7 - fx * L_ * 0.7);
        local cx_, cy2 = proj(X, th, Y);
        if ax and lx_ and rx_ and cx_ then
            local wc = YMAP.acol();
            DL.CF(dl, cx_, cy2, 9 * sc, YMAP.acol(0.16), 20);
            ALLY.poly(dl, { { ax, ay }, { rx_, ry_ }, { cx_, cy2 } }, wc);
            ALLY.poly(dl, { { ax, ay }, { cx_, cy2 }, { lx_, ly_ } }, wc);
        end
    end
    do                                                               -- (Widescan > Track: the 3D minimap too - it was only on the flat one)
        local function tomap(wx, wy)                                 -- (behind the camera: brought closer till it shows - the way to it, at the edge)
            for _ = 1, 12 do
                local sx_, sy_ = proj(wx, th, wy);
                if sx_ then return sx_, sy_; end
                wx, wy = X + (wx - X) / 2, Y + (wy - Y) / 2;
            end
            return -9999, -9999;
        end
        local function inside(sx_, sy_)
            if sx_ < x0 + 2 or sx_ > x1 - 2 or sy_ < y0 + 2 or sy_ > y1 - 2 then return false; end
            if not soft then return true; end
            local ex, ey = (sx_ - cxs) / (W / 2), (sy_ - cys) / (H / 2);
            return ex * ex + ey * ey <= 0.80;
        end
        YUI_TINTW(YMAP.exits_draw, dl, zid, function(wx, wy, wz) local a_, b_ = proj(wx, wz * hs, wy); return a_, b_; end, sc, inside, Z);   -- (MINIMAP > Zone exits)
        pcall(YMAP.hpsg_draw, dl, zid, function(wx, wy, wz) local a_, b_ = proj(wx, wz * hs, wy); return a_, b_; end, sc, inside, Z);    -- (MINIMAP > Home Points / Survival Guides)
        local px_, py_ = proj(X, th, Y);
        if px_ then pcall(YMAP.track_draw, dl, ent, tomap, sc, inside, px_, py_); end
    end
    dl:PopClipRect();
end
function YMAP.draw()
    if not YMAP.have() then return; end
    local mm = AshitaCore:GetMemoryManager();
    local party, ent = mm:GetParty(), mm:GetEntity();
    local zid = party:GetMemberZone(0) or 0;
    local me = party:GetMemberTargetIndex(0) or 0;
    if me == 0 then return; end
    if cfg.minimap == false and not YMAP.big then return; end
    YMAP.update(ent, me, zid);
    local sc = tonumber(cfg.scale) or 1;
    local hud_ = C.OB.hud;
    if cfg.minimap ~= false and not YUI_MAPCOVER then   -- (omnihud.lua: the game's own map, in OmniUI's frame)
        local ok_, er_ = pcall(hud_.map, YMAP, party, ent, zid, me, function(dl, x, y, M)
            local m3 = YMAP.d3load(zid);
            if not m3 then return false; end
            return pcall(YMAP.d3render, dl, m3, ent, party, zid, me, sc, x, y, M, M, 0, 0.95, math.max(16, tonumber(cfg.map_zoom) or 60), false);
        end);
        if not ok_ then YUI_ERRLOG('hud map', er_); end
    end
    if YMAP.big then pcall(YMAP.bigmap, party, ent, zid, me, sc); end
end
-- How bright the game is round the minimap (twice a second): the four corners of its square, outside its round fade, are
-- copied from the back buffer and averaged. Bright ground (snow, sky, sand): the fade under the map goes darker; dark
-- ground (caves, night): lighter. Eased over half a second; if the screen can't be read the fade stays as it is.
YMAP.lum, YMAP.lum_t, YMAP.lum_s = nil, 0, 1;
function YMAP.shade(x, y, M)                                         -- the fade's strength now: 0.5 (dark ground) .. 2.6 (bright)
    local now = os.clock();
    if now - YMAP.lum_t > 0.5 then                                   -- (how bright it is round you, from the zone, the time and the weather -
        YMAP.lum_t = now;                                            --  never read off the screen: that made the game stall twice a second)
        pcall(C.amb_alpha, 0.5);
        YMAP.lum = (C.AMB and C.AMB.v) or 0.55;
    end
    local target = 1;
    if YMAP.lum then target = math.max(0.5, math.min(2.6, 0.45 + YMAP.lum * 2.2 + math.max(0, YMAP.lum - 0.35) * 2.6)); end   -- (bright ground: much darker)
    YMAP.lum_s = YMAP.lum_s + (target - YMAP.lum_s) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 3);
    return YMAP.lum_s;
end
-- The zone's name over the minimap, in the "Fade" look (no box, a soft shade, a hairline). It comes in with a little
-- animation each time the zone changes. Gives back the room it took above the map.
function YMAP.gridpos()                                              -- your place on the map's grid, as the game's <pos>: "(I-7)"
    if not (YMAP.entry and YMAP.to_map) then return nil; end
    local out = nil;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local me = mm:GetParty():GetMemberTargetIndex(0) or 0;
        if me == 0 then return; end
        local ent = mm:GetEntity();
        local mx, my = YMAP.to_map(ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0);
        local c, r = math.floor((mx - 16) / 32), math.floor((my - 16) / 32) + 1;   -- (15 squares a side, A-O and 1-15, from map pixel 16)
        if c >= 0 and c <= 14 and r >= 1 and r <= 15 then out = string.format('(%s-%d)', string.char(65 + c), r); end
    end);
    return out;
end
function YMAP.title_edge(dl, mid, cyl, sc, low)                     -- (low: on the bottom edge, under the frame)                          -- (MINIMAP > Zone name look > On the frame: the name centred on the frame's
    local outlined = outlined;               -- (Hex link: the name has no plate - a soft haze behind it)
    local name = (YMAP.name and YMAP.name ~= '') and YMAP.name or '?';   --  top edge, which breaks round it - YMAP.tgap)
    local now = os.clock();
    if YMAP.tname ~= name then YMAP.tname, YMAP.tt = name, now; end
    local ez = 1 - (1 - math.min(1, (now - (YMAP.tt or 0)) / 0.6)) ^ 3;
    local pushed = sized('chat', 14 * sc);
    local tw = tonumber((imgui.CalcTextSize(name))) or 0;
    local th = imgui.GetTextLineHeight();
    local ty = math.floor(low and (cyl - th * 0.15) or (cyl - th * 0.85));   -- (sitting on the edge, outside the frame: the chips inside stay clear)
    outlined(dl, math.floor(mid - tw / 2), ty, name, { 0.98, 0.97, 1.0, ez });
    local gp = YMAP.gridpos();
    if gp then
        local fs = C.FS;
        imgui.SetWindowFontScale(fs * 0.92);
        local gh = imgui.GetTextLineHeight();
        local gc = C.GOLDH2 or { 1, 0.9, 0.62 };
        outlined(dl, math.floor(mid + tw / 2 + 7 * sc), math.floor(ty + th - gh), gp, { gc[1], gc[2], gc[3], ez });
        imgui.SetWindowFontScale(fs);
    end
    YMAP.trect = { math.floor(mid - tw / 2), ty, tw, th, os.clock() };
    unsized(pushed);
end
function YMAP.tgap_of(mid, sc)                                       -- (where the frame's top edge breaks for the name: x from, x to)
    local name = (YMAP.name and YMAP.name ~= '') and YMAP.name or '?';
    local tw = YMAP.tsize(name, 14 * sc);
    local gpw = 0;
    local gp = YMAP.gridpos();
    if gp then gpw = YMAP.tsize(gp, 14 * sc * 0.92) + 7 * sc; end
    return { mid - tw / 2 - 9 * sc, mid + tw / 2 + gpw + 9 * sc };   -- (.low is set by the minimap)
end
function YMAP.gapline(dl, a, b, c, th, ytop)                         -- (a line, broken round the name where it runs along the top edge)
    local g = YMAP.tgap;
    if not g or math.abs(a[2] - ytop) > 0.6 or math.abs(b[2] - ytop) > 0.6 then dl:AddLine(a, b, c, th); return; end
    local x0, x1 = math.min(a[1], b[1]), math.max(a[1], b[1]);
    if x1 <= g[1] or x0 >= g[2] then dl:AddLine(a, b, c, th); return; end
    if x0 < g[1] then DL.L(dl, x0, a[2], g[1], a[2], c, th); end
    if x1 > g[2] then DL.L(dl, g[2], a[2], x1, a[2], c, th); end
end
function YMAP.title(dl, x, y, M, sc, Wt)                             -- (Wt: the map's width, when it isn't square)
    local name = (YMAP.name and YMAP.name ~= '') and YMAP.name or '?';
    local now = os.clock();
    if YMAP.tname ~= name then YMAP.tname, YMAP.tt = name, now; end
    local age = now - (YMAP.tt or 0);
    local p = math.min(1, age / 0.6);
    local ez = 1 - (1 - p) ^ 3;                                      -- (eased: fast, then settling)
    sc = math.max(0.55, M / 220);                                    -- (it grows and shrinks with the minimap)
    local H = math.floor(26 * sc);
    local pushed = sized('chat', 14 * sc);
    local s = name;
    local tw = tonumber((imgui.CalcTextSize(s))) or 0;
    if tw > M - 28 * sc and tw > 0 then                              -- (a long name: a smaller size, so it fits the map's width)
        unsized(pushed);
        pushed = sized('chat', math.max(9, 14 * sc * (M - 28 * sc) / tw));
        tw = tonumber((imgui.CalcTextSize(s))) or 0;
    end
    local th = imgui.GetTextLineHeight();
    local mid = x + (Wt or M) / 2;
    local pk, vi = C.hp, C.mp2;
    do                                                               -- the name with no box at all: on the same soft dark fade as the map,
        local ty = math.floor(y + (H - th) / 2 + (1 - ez) * 4 * sc); --  a hairline under it fading out both ways
        local ft = tex('map_fade.png');
        if ft then                                                   -- (a soft fade under the name and its map position together: a wide,
            local gpw = 0;                                           --  light layer and a narrower one on it - no edge to see)
            local gp0 = YMAP.gridpos();
            if gp0 then local fs = C.FS; imgui.SetWindowFontScale(fs * 0.92); gpw = (tonumber((imgui.CalcTextSize(gp0))) or 0) + 7 * sc; imgui.SetWindowFontScale(fs); end
            local fmid = mid + gpw / 2;                              -- (drawn here, all inside the name's own room: soft to every side,
            local half = (tw + gpw) / 2 + 90 * sc;                   --  never cut by the window's edge; to the sides it eases out in steps)
            half = math.max((tw + gpw) / 2 + 10 * sc, math.min(half, fmid - x + 2, x + (Wt or M) - fmid - 2));   -- (never wider than the map: no flat cut at the sides)
            local core = (tw + gpw) / 2 * 0.35;
            local y0f, y1f = y + 1, y + H - 1;
            local N, K = 14, 8;
            local function va(yy) local q = 1 - math.abs((yy - (y0f + y1f) / 2) / ((y1f - y0f) / 2)); q = math.max(0, math.min(1, q * 1.6)); return 0.62 * ez * q * q * (3 - 2 * q); end
            local function ha(u) u = math.max(0, math.min(1, 1 - u)); return u * u * (3 - 2 * u); end   -- (u: 0 at the core's edge, 1 at the far end)
            for j = 0, N - 1 do
                local a0 = y0f + (y1f - y0f) * j / N;
                local a1 = y0f + (y1f - y0f) * (j + 1) / N;
                local t0, t1 = va(a0), va(a1);
                local function c(a) return U4(0.022, 0.051, 0.098, a); end
                pcall(function()
                    DL.RFM(dl, fmid - core, a0, fmid + core, a1, c(t0), c(t0), c(t1), c(t1));
                    for k = 0, K - 1 do
                        local u0, u1 = k / K, (k + 1) / K;
                        local h0, h1 = ha(u0), ha(u1);
                        local xa, xb = core + (half - core) * u0, core + (half - core) * u1;
                        DL.RFM(dl, fmid + xa, a0, fmid + xb, a1, c(t0 * h0), c(t0 * h1), c(t1 * h1), c(t1 * h0));
                        DL.RFM(dl, fmid - xb, a0, fmid - xa, a1, c(t0 * h1), c(t0 * h0), c(t1 * h0), c(t1 * h1));
                    end
                end);
            end
        end
        outlined(dl, math.floor(mid - tw / 2), ty, s, { 0.98, 0.97, 1.0, ez });
        local gp = YMAP.gridpos();                                   -- (where you are on the map's grid, as <pos> gives it)
        if gp then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.92);                   -- (clear: nearly the name's size, in gold)
            local gh = imgui.GetTextLineHeight();
            local gc = C.GOLDH2 or { 1, 0.9, 0.62 };
            outlined(dl, math.floor(mid + tw / 2 + 7 * sc), math.floor(ty + th - gh), gp, { gc[1], gc[2], gc[3], ez });
            imgui.SetWindowFontScale(fs);
        end
        YMAP.trect = { math.floor(mid - tw / 2), ty, tw, th, os.clock() };   -- (where the name is: the Hex link dock's day tab keeps clear of it)
        local lc = YMAP.linecol();
        local uw = (tw / 2 + 26 * sc) * ez;
        local ly_ = ty + th + 3 * sc;
        local c1, c0 = U4(lc[1], lc[2], lc[3], 0.85 * ez), U4(lc[1], lc[2], lc[3], 0);
        pcall(function() DL.RFM(dl, mid - uw, ly_, mid, ly_ + 1, c0, c1, c1, c0); end);
        pcall(function() DL.RFM(dl, mid, ly_, mid + uw, ly_ + 1, c1, c0, c0, c1); end);
    end
    unsized(pushed);
    return H + math.floor(6 * sc);
end
-- MINIMAP > EXP, gil and bag on the map: under the minimap your jobs, the points, your gil and your bag - one piece
-- instead of four floating ones.
function YMAP.hub_on() return cfg.map_hub == true and cfg.minimap ~= false and YMAP.have() and not YMAP.dock_on(); end
-- Hex link's map dock, the Visor: the minimap wide in a cut-corner frame - your EXP (or limit points) a gold line along
-- its top, your bag an azure line along its bottom, your jobs and gil in two tags under it. Alive: EXP comets fly in from
-- you, a level up bursts out of the map, the bag beats red when nearly full and shakes when it fills, the gil rolls to
-- its new amount with what changed beside it, a new zone draws the frame and scans it, Vana'diel's time and day sit in
-- its corner. With the map at the top of the screen the tags go over it and the zone's name under it.
function YMAP.frame_on() return cfg.minimap ~= false and YMAP.have(); end   -- (the map's frame: always with the minimap; EXP, gil and bag in it: dock_on)
function YMAP.dock_on() return cfg.minimap ~= false and cfg.map_dock ~= false and YMAP.have() and not YMAP.round(); end   -- (both modes: Hex link's Visor, Normal's Capsule)
function YMAP.round() return false; end   -- (MINIMAP > Frame > Round gold: a plain round map in a gold ring; EXP, gil and bag their own windows)
C.HD = { comets = {} };
C.VDAYS = { { 'Firesday', { 1.0, 0.36, 0.28 } }, { 'Earthsday', { 0.86, 0.68, 0.30 } }, { 'Watersday', { 0.32, 0.62, 1.0 } },
            { 'Windsday', { 0.40, 0.92, 0.50 } }, { 'Iceday', { 0.62, 0.92, 1.0 } }, { 'Lightningday', { 0.78, 0.48, 1.0 } },
            { 'Lightsday', { 1.0, 0.97, 0.88 } }, { 'Darksday', { 0.50, 0.40, 0.72 } } };
C.WXEL = { [4] = 1, [5] = 1, [6] = 3, [7] = 3, [8] = 2, [9] = 2, [10] = 4, [11] = 4, [12] = 5, [13] = 5, [14] = 6, [15] = 6,
           [16] = 7, [17] = 7, [18] = 8, [19] = 8 };                 -- (the weather's element: an index into C.VDAYS' colours)
C.WXNAME = { [4] = 'Hot spell', [5] = 'Heat wave', [6] = 'Rain', [7] = 'Squall', [8] = 'Dust storm', [9] = 'Sandstorm', [10] = 'Wind',
             [11] = 'Gales', [12] = 'Snow', [13] = 'Blizzard', [14] = 'Thunder', [15] = 'Thunderstorm', [16] = 'Auroras', [17] = 'Stellar glare',
             [18] = 'Gloom', [19] = 'Darkness' };
function YMAP.tsize(str, px)                                         -- (a text's width and line height at a size)
    local pushed = sized('chat', px);
    local w_ = tonumber((imgui.CalcTextSize(str))) or 0;
    local h_ = imgui.GetTextLineHeight();
    unsized(pushed);
    return w_, h_;
end
function YMAP.dock(dl, x, y, M, cx, cy, low, MW, MH)                 -- (low: the map at the top of the screen - its jobs and gil go over it)
    local outlined = C.halo;                                         -- (the words have no plates: a soft haze behind them)
    local H = C.HD;
    local now = os.clock();
    local s = math.max(0.55, M / 220);
    local GO, GO2, AZ = C.GOLDH, C.GOLDH2, C.HEXMP[1];
    local jc = C.myjobcol and C.myjobcol();
    if jc then AZ = { 1, 1, 1 }; end                                 -- (Hex link: the frame gold - its identity, red is only for HP - and white inside)
    local function col(c, a) return U4(c[1], c[2], c[3], a); end
    MW, MH = MW or M, MH or M;
    -- the frame: a wide box with cut corners round the map
    local pad = 4 * s;
    local lft, top, rgt, bot = cx - MW / 2 - pad, cy - MH / 2 - pad, cx + MW / 2 + pad, cy + MH / 2 + pad;
    local cut = 7 * s;                                               -- (small cut corners: a plain box, not a badge)
    local P = { { lft + cut, top }, { rgt - cut, top }, { rgt, top + cut }, { rgt, bot - cut }, { rgt - cut, bot }, { lft + cut, bot }, { lft, bot - cut }, { lft, top + cut } };
    local function frame(pp, f, c_, th, bars)                        -- (a closed shape's outline from its first corner, f of the way; bars: the
        local n = #pp;                                               --  top and bottom edges left out - the EXP and bag bars are drawn there)
        local L = f * n;
        for i = 1, n do
            if L <= 0 then break; end
            local a, b = pp[i], pp[i % n + 1];
            local e = math.min(1, L);
            if not (bars and (i == 1 or i == 5)) then dl:AddLine(a, { a[1] + (b[1] - a[1]) * e, a[2] + (b[2] - a[2]) * e }, c_, th); end
            L = L - 1;
        end
    end
    local function bar(a, b, f, c_, ga)                              -- (an edge as a bar: a fine dark track, the frame's hairline faint along
        local L = function(p0, p1, c2, t2) YMAP.gapline(dl, p0, p1, c2, t2, (YMAP.tgap and YMAP.tgap.low) and bot or top); end   --  it, then the colour f of the way with a soft glow - one clean
        L(a, b, col({ 0, 0, 0 }, 0.55), 3.6 * s);                    --  line; broken round the zone's name when it sits on the edge)
        L(a, b, col(GO, 0.22), 1);
        if f > 0.002 then
            local e = { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f };
            L(a, e, col(c_, ga), 4 * s);
            L(a, e, col(c_, 1), 1.8 * s);
        end
    end
    local function scaled(k_)                                        -- (the frame grown round its middle: the level-up burst)
        local q = {};
        for i, p_ in ipairs(P) do q[i] = { cx + (p_[1] - cx) * k_, cy + (p_[2] - cy) * k_ }; end
        return q;
    end
    -- a new zone: the frame draws itself, then a scan runs down it
    local za = now - (YMAP.tt or 0);
    local zf = math.min(1, za / 0.9); zf = 1 - (1 - zf) ^ 3;
    local info = YMAP.dock_on();                                     -- (EXP, gil and bag on the map: off - the frame whole, nothing in it but the day)
    frame(P, 1, col({ 0, 0, 0 }, 0.30), 2.4 * s, info);              -- (one thin gold line - a faint dark edge under it, readable on snow)
    frame(P, zf, col(GO, 0.80), 1.1 * s, info);
    if za > 0.6 and za < 1.6 then
        local q = (za - 0.6) / 1.0;
        local sy = top + q * (bot - top);
        local hw = (rgt - lft) / 2 - 4 * s;
        DL.L(dl, cx - hw, sy, cx + hw, sy, col(AZ, 0.7 * (1 - q)), 2 * s);
        DL.L(dl, cx - hw, sy - 3 * s, cx + hw, sy - 3 * s, col(AZ, 0.25 * (1 - q)), 5 * s);
    end
    -- Vana'diel's time and day (and the weather), inside the frame's top left corner where the map has faded out
    do
        local vt = (os.time() - 1009810800) * 25;
        local hr, mn = math.floor(vt / 3600) % 24, math.floor(vt / 60) % 60;
        local d = C.VDAYS[math.floor(vt / 86400) % 8 + 1];
        local wx = C.AMB and C.AMB.wx or 0;
        local we = C.WXEL[wx];
        local ts, dc = string.format('%s  %02d:%02d', d[1], hr, mn), d[2];
        local wn, wc = we and C.WXNAME[wx] or nil, we and C.VDAYS[we][2] or nil;
        if wn and JP.wx then wn = JP.wx(wn); end   -- [JP]
        local pushed = sized('chat', 10.5 * s);
        local th_ = imgui.GetTextLineHeight();
        local tw0 = tonumber((imgui.CalcTextSize(ts))) or 0;         -- (one line in a slanted chip under the top edge, the tags' shape)
        local ww0 = wn and (tonumber((imgui.CalcTextSize(wn))) or 0) or 0;
        local chh = math.floor(th_ * 1.15);
        local kc = chh;                                              -- (45 degrees, as the frame's cut corner: it lies snug along it)
        local inner = 11 * s + tw0 + (wn and (10 * s + 11 * s + ww0) or 0);
        local y0c = top + 3 * s;
        local x0c = lft + cut - (y0c + chh - top) + 3 * s;          -- (its slanted left end on the cut, a hair inside)
        -- (no plate: the words alone, outlined - clean)
        local tx, ty = x0c + kc + 4 * s, y0c + (chh - th_) / 2;
        C.hexdot(dl, tx + 4 * s, y0c + chh / 2, 3.5 * s, col(dc, 0.95 * zf));
        outlined(dl, tx + 11 * s, ty, ts, { 0.92, 0.90, 0.85, 0.95 * zf });
        if wn then
            local wx_ = tx + 11 * s + tw0 + 10 * s;
            C.hexring(dl, wx_ + 4 * s, y0c + chh / 2, 3.5 * s, col(wc, 0.95 * zf), 1.3);
            outlined(dl, wx_ + 11 * s, ty, wn, { wc[1], wc[2], wc[3], 0.95 * zf });
        end
        unsized(pushed);
    end
    if not YMAP.dock_on() then return bot + 4 * s; end            -- (EXP, gil and bag not on the map: just the frame)
    -- the readings
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local mj, lvl = pl and pl:GetMainJob() or 0, pl and pl:GetMainJobLevel() or 0;
    local sub, sublvl = pl and pl:GetSubJob() or 0, pl and pl:GetSubJobLevel() or 0;
    local limit = pl and pl.GetIsLimitModeEnabled and pl:GetIsLimitModeEnabled() and C.lv75(pl, lvl);
    local pts, need, v = 0, 1, 0;
    if pl then
        if limit then pts, need = pl:GetLimitPoints() or 0, 10000; else pts, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1; end
        v = need > 0 and math.max(0, math.min(1, pts / need)) or 0;
    end
    local merits, mmax = pl and pl:GetMeritPoints() or 0, pl and pl:GetMeritPointsMax() or 0;
    local used, bmax = 0, 0;
    pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, bmax = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end);
    local gil = C.gil_read();
    local blank_ = (lvl <= 0 or mj == 0 or bmax <= 0);                -- (zoning: the game reads level 0, no bag... for a moment -
    if blank_ then H.blank = now; end                                --  no level up, comets or bag alarm from that, nor for 3 s after)
    local live = not blank_ and now - (H.blank or -99) > 3;
    if live and H.pts and pts > H.pts and H.limit == limit and H.lvl == lvl then   -- (EXP comets: what you gained flies from you into the EXP line)
        H.comets[#H.comets + 1] = { t = now, n = pts - H.pts, sx = cx + (math.random() - 0.5) * 20 * s, sy = cy };
    end
    if live and H.lvl and lvl > H.lvl and H.mj == mj then H.burst = now; end   -- (a level up)
    if live and H.used and used > H.used and used >= bmax and bmax > 0 then H.shake = now; end   -- (the bag just filled)
    H.pts, H.limit, H.lvl, H.mj, H.used = pts, limit, lvl, mj, used;
    H.v = H.v and (H.v + (v - H.v) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 4)) or v;
    local bu = H.burst and (now - H.burst) or 99;
    local lit = (bu < 1.2) and (1 - bu / 1.2) or 0;
    local fl = 0;                                                    -- (a comet just arrived: the line flashes)
    for _, c in ipairs(H.comets) do if now - c.t > 0.8 and now - c.t < 1.2 then fl = math.max(fl, 1 - (now - c.t - 0.8) / 0.4); end end
    local sh = H.shake and (now - H.shake) or 99;
    local ox = (sh < 0.5) and math.sin(sh * 60) * 3 * s * (1 - sh / 0.5) or 0;
    local near = bmax > 0 and used >= bmax - 5;
    local beat = near and (0.5 + 0.5 * math.sin(now * 6)) or 0;
    local fc = near and { 1.0, 0.36, 0.40 } or (YUI_TINT_ON and { 0.96, 0.97, 1.0 } or AZ);   -- (Void red: the bag's line white)
    local f = bmax > 0 and used / bmax or 0;
    -- the level-up burst: the frame's shape opening out of the map in light
    if bu < 1.6 then
        for k = 0, 2 do
            local q = (bu - k * 0.18) / 1.2;
            if q > 0 and q < 1 then frame(scaled(0.3 + q * 1.1), 1, col(GO2, 0.85 * (1 - q)), (3 - k) * s); end
        end
        local pushed = sized('chat', 22 * s);
        local ls = 'LEVEL UP';
        local lw = tonumber((imgui.CalcTextSize(ls))) or 0;
        outlined(dl, cx - lw / 2, cy - MH * 0.2, ls, { GO2[1], GO2[2], GO2[3], math.min(1, (1.6 - bu) / 0.4) });
        unsized(pushed);
    end
    local function label(str, px_, x_, y_, c_, align)               -- (a little outlined text; align 'r': right-aligned at x_)
        local pushed = sized('chat', px_);
        local w_ = tonumber((imgui.CalcTextSize(str))) or 0;
        local h_ = imgui.GetTextLineHeight();
        outlined(dl, math.floor((align == 'r') and (x_ - w_) or x_), math.floor(y_), str, c_);
        unsized(pushed);
        return w_, h_;
    end
    -- EXP: a gold line along the top edge, its % at the top right; the bag: an azure line along the bottom edge, its count
    -- at the bottom left
    local pctS = string.format('%d%%', math.floor(v * 100));
    local subS = limit and string.format('LP  %d/%d', merits, mmax) or 'EXP';
    if C.lv75(pl, lvl) and not limit then pctS, subS = string.format('%d/%d', merits, mmax), 'MERITS'; end   -- (capped: your merits instead)
    local a, b = P[1], P[2];
    local ex_ = a[1] + (b[1] - a[1]) * H.v;
    bar(a, b, H.v, GO, 0.20 + 0.4 * fl + 0.4 * lit);
    do
        local pw, ph = YMAP.tsize(pctS, 14 * s);                     -- (in a slanted chip under the top edge's right end: "99%  EXP" on one baseline)
        local sw2, ph2 = YMAP.tsize(subS, 9.5 * s);
        local chh = math.floor(ph * 0.95);
        local kc = chh;                                              -- (mirrored: its slanted right end snug along the right cut corner)
        local y0c = top + 3 * s;
        local x1c = rgt - cut + (y0c + chh - top) - 3 * s;
        local x0c = x1c - (kc * 0.5 + 6 * s + pw + 5 * s + sw2 + 4 * s + kc);
        -- (no plate: the words alone)
        local tyc = y0c + (chh - ph) / 2;
        local tx0 = x0c + kc * 0.5 + 6 * s;
        label(pctS, 14 * s, tx0, tyc, { 1, 1, 1, 1 });                -- (the number white)
        label(subS, 9.5 * s, tx0 + pw + 5 * s, tyc + ph * 0.80 - ph2 * 0.80, { 0.80, 0.76, 0.66, 0.95 });
    end
    do
        local c0, c1 = P[6], P[5];
        bar({ c0[1] + ox, bot }, { c1[1] + ox, bot }, f, fc, 0.20 + 0.3 * beat);
        local uw0, bh = YMAP.tsize(tostring(used), 15 * s);          -- (in a slanted chip on the bag's line, the tags' shape: the count and
        local mw0, bh2 = YMAP.tsize('/' .. tostring(bmax), 11 * s);  --  the size on one baseline)
        local chh = math.floor(bh * 0.95);
        local kc = chh * 0.45;
        local x0c, x1c = c0[1] + ox, c0[1] + ox + kc + 6 * s + uw0 + 2 * s + mw0 + 6 * s + kc;
        local y1c = bot - 3 * s;
        local y0c = y1c - chh;
        local pts_ = { { x0c + kc, y0c }, { x1c, y0c }, { x1c - kc, y1c }, { x0c, y1c } };
        -- (no plate: the count alone, outlined)
        local tyc = y0c + (chh - bh) / 2;
        local base = tyc + bh * 0.80;                                -- (the big number's baseline: the small one sits on it)
        local uw = label(tostring(used), 15 * s, x0c + kc + 6 * s, tyc, near and { 1, 0.7, 0.72, 1 } or { 0.88, 0.95, 1, 1 });
        label('/' .. tostring(bmax), 11 * s, x0c + kc + 6 * s + uw + 2 * s, base - bh2 * 0.80, { 0.68, 0.76, 0.88, 1 });
    end
    -- the comets: "+N" flying from you into the EXP line's end, a spark at its head
    for i = #H.comets, 1, -1 do
        local c = H.comets[i];
        local q = (now - c.t) / 0.8;
        if now - c.t > 1.3 then table.remove(H.comets, i);
        elseif q < 1 then
            local e = q * q * (3 - 2 * q);
            local mx_ = c.sx + (ex_ - c.sx) * e;
            local my_ = c.sy + (top - c.sy) * e - math.sin(q * math.pi) * 30 * s;
            C.hexdot(dl, mx_, my_, 3.5 * s, col(GO2, 1));
            C.hexdot(dl, mx_, my_, 6 * s, col(GO, 0.3));
            label('+' .. commas(c.n), 12 * s, mx_ + 6 * s, my_ - 14 * s, { GO2[1], GO2[2], GO2[3], 1 - q * 0.6 });
        end
    end
    -- your jobs and gil: two tags hung just outside the frame (under it; over it when low), their outer ends carrying on
    -- the frame's cut corners, their inner ends slanting back to meet in the middle
    local phh = math.floor(18 * s);
    local gap = 3 * s;
    local py0 = low and (top - gap - phh) or (bot + gap);
    local py1 = py0 + phh;
    H.gd = H.gd or gil;
    H.gd = H.gd + (gil - H.gd) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 5);
    if math.abs(gil - H.gd) < 1 then H.gd = gil; end
    local function edgeL(yy) return low and (lft + cut + (top - yy)) or (lft + cut + (yy - bot)); end   -- (the cut corners' lines, carried on)
    local function edgeR(yy) return low and (rgt - cut - (top - yy)) or (rgt - cut - (yy - bot)); end
    local near_, far_ = low and py1 or py0, low and py0 or py1;     -- (the side by the frame, the side away from it)
    local function tag4(p) end                                       -- (no plates under the jobs and gil: the words alone, outlined - clean)
    local mL, mR = cx - 4 * s, cx + 4 * s;
    local isl = phh * 0.5;                                           -- (the inner ends: a gentler slant, more room for the words)
    tag4({ { edgeL(near_), near_ }, { mL, near_ }, { mL - isl, far_ }, { edgeL(far_), far_ } });
    tag4({ { mR, near_ }, { edgeR(near_), near_ }, { edgeR(far_), far_ }, { mR + isl, far_ } });
    local pushed = sized('chat', 11.5 * s);
    local th = imgui.GetTextLineHeight();
    local tyy = math.floor(py0 + (phh - th) / 2);
    local midy = py0 + phh / 2;
    do                                                               -- the main job's tag in its role colour, then "75 / SAM 37"
        local x0_, xmax = edgeL(midy) + 7 * s, mL - isl * 0.5 - 5 * s;
        local tag = JOBS[mj] or '?';
        local jt = ' ' .. lvl;
        local st = (JOBS[sub] and sublvl > 0) and (' / ' .. JOBS[sub] .. ' ' .. sublvl) or nil;   -- (the support job, a little smaller: it fits)
        local tgw = tonumber((imgui.CalcTextSize(tag))) or 0;
        local jw = tonumber((imgui.CalcTextSize(jt))) or 0;
        local tc = ALLY.tagcol(mj) or { { 0.9, 0.9, 0.9 } };
        local sw, sh = 0, 0;
        if st then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.84);
            sw = tonumber((imgui.CalcTextSize(st))) or 0;
            sh = imgui.GetTextLineHeight();
            imgui.SetWindowFontScale(fs);
            if x0_ + tgw + jw + sw > xmax then st, sw = nil, 0; end
        end
        local bl_, br_ = edgeL(midy), mL - isl * 0.5;               -- (centred in its block, between its slanted ends)
        x0_ = math.max(x0_, math.floor((bl_ + br_) / 2 - (tgw + jw + sw) / 2));
        outlined(dl, x0_, tyy, tag, { tc[1][1], tc[1][2], tc[1][3], 1 });
        outlined(dl, x0_ + tgw, tyy, jt, { 0.92, 0.90, 0.86, 1 });
        if st then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.84);
            outlined(dl, x0_ + tgw + jw, tyy + th - sh - 1 * s, st, { 0.78, 0.76, 0.72, 1 });
            imgui.SetWindowFontScale(fs);
        end
    end
    do                                                               -- the coin, the amount rolling to its new value, what changed beside it
        local gs = commas(math.floor(H.gd + 0.5));
        local gw = tonumber((imgui.CalcTextSize(gs))) or 0;
        local diff, ga = C.gil_diff(gil);
        local ds = (diff ~= 0) and ((diff > 0 and '+' or '') .. commas(diff)) or nil;
        local dw = ds and ((tonumber((imgui.CalcTextSize(ds))) or 0) * 0.85 + 8 * s) or 0;
        local gx = edgeR(midy) - 8 * s - gw;                       -- (the amount always inside its block; what changed shows just outside it)
        do local o_ = YUI_TINT_ON; YUI_TINT_ON = false; C.hexdot(dl, gx - 9 * s, tyy + th / 2, 5 * s, col(C.GOLDH or { 1, 0.76, 0.34 }, 1)); YUI_TINT_ON = o_; end   -- (the coin always gold, one solid hexagon - its pale centre read as white)
        outlined(dl, gx, tyy, gs, { 1, 1, 1, 1 });                   -- (the amount white)
        if ds then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.85);
            local dw_ = tonumber((imgui.CalcTextSize(ds))) or 0;     -- (under the block - over it when the map's frame is below: it never pushes the amount out)
            local dy_ = (far_ == py1) and (py1 + 1 * s) or (py0 - imgui.GetTextLineHeight() - 1 * s);
            local clip_ = pcall(C.fullclip, dl);                     -- (outside the map window's own box: not cut off)
            outlined(dl, gx + gw - dw_, dy_, ds, diff > 0 and { 0.55, 1, 0.65, ga } or { 1, 0.5, 0.65, ga });
            if clip_ then pcall(function() dl:PopClipRect(); end); end
            imgui.SetWindowFontScale(fs);
        end
    end
    unsized(pushed);
    if low then return bot + 4 * s; end                              -- (the tags are over the map: the zone's name comes under it)
    return py0 + phh + 4 * s;
end
-- Normal mode's map dock, the Capsule: the minimap in a rounded glass card with a pink-to-violet edge - your EXP (or
-- merits, or limit points) glowing along its foot, your bag in a pill at its top right, the day and time in a pill at its
-- top left, your jobs and gil in one rounded pill under it (over it, with the zone's name under, when the map is at the
-- top of the screen). Alive as the Visor is: EXP comets, a level-up burst, the bag beating red near full and shaking when
-- it fills, the gil rolling to its new amount, the frame drawing itself in a new zone.
function YMAP.rrpts(x0, y0, x1, y1, r, n)                            -- (a rounded box's outline, clockwise from its top left)
    local p = {};
    local function arc(cx_, cy_, a0)
        for k = 0, n do local a = a0 + (math.pi / 2) * k / n; p[#p + 1] = { cx_ + math.cos(a) * r, cy_ + math.sin(a) * r }; end
    end
    arc(x1 - r, y0 + r, -math.pi / 2);
    arc(x1 - r, y1 - r, 0);
    arc(x0 + r, y1 - r, math.pi / 2);
    arc(x0 + r, y0 + r, math.pi);
    return p;
end
function YMAP.capsule(dl, x, y, M, cx, cy, low, MW, MH)
    local H = C.HD;
    local now = os.clock();
    local s = math.max(0.55, M / 220);
    local PK, VI, AZ = C.hp or { 1, 0.42, 0.72 }, C.mp2 or { 0.62, 0.40, 1 }, { 0.35, 0.78, 1 };
    local jc = C.myjobcol and C.myjobcol();
    if jc then PK, VI, AZ = jc[1], jc[2], { 1, 1, 1 }; end           -- (BARS > HP colour by job: the frame red, white inside)
    local GO2 = { 1, 0.9, 0.62 };
    local function col(c, a) return U4(c[1], c[2], c[3], a); end
    local function mix(t) return { PK[1] + (VI[1] - PK[1]) * t, PK[2] + (VI[2] - PK[2]) * t, PK[3] + (VI[3] - PK[3]) * t }; end
    local pad = 6 * s;
    local lft, top, rgt, bot = cx - MW / 2 - pad, cy - MH / 2 - pad, cx + MW / 2 + pad, cy + MH / 2 + pad;
    local R = 18 * s;
    local P = YMAP.rrpts(lft, top, rgt, bot, R, 6);
    local function edge(pp, f, a, th)                                -- (the outline f of the way round, pink at the left to violet at the right)
        local n = #pp;
        local L = f * n;
        local w = math.max(1, rgt - lft);
        for i = 1, n do
            if L <= 0 then break; end
            local p0, p1 = pp[i], pp[i % n + 1];
            local e = math.min(1, L);
            local q = { p0[1] + (p1[1] - p0[1]) * e, p0[2] + (p1[2] - p0[2]) * e };
            YMAP.gapline(dl, p0, q, col(mix(math.max(0, math.min(1, (p0[1] - lft) / w))), a), th, (YMAP.tgap and YMAP.tgap.low) and bot or top);
            L = L - 1;
        end
    end
    local function scaled(k_)
        local q = {};
        for i, p_ in ipairs(P) do q[i] = { cx + (p_[1] - cx) * k_, cy + (p_[2] - cy) * k_ }; end
        return q;
    end
    -- a new zone: the edge draws itself round, then a soft scan runs down the card
    local za = now - (YMAP.tt or 0);
    local zf = math.min(1, za / 0.9); zf = 1 - (1 - zf) ^ 3;
    for i = 1, #P do local p0, p1 = P[i], P[i % #P + 1]; YMAP.gapline(dl, p0, p1, col({ 0, 0, 0 }, 0.5), 4 * s, (YMAP.tgap and YMAP.tgap.low) and bot or top); end
    edge(P, zf, 0.25, 5 * s);
    edge(P, zf, 0.9, 1.5 * s);
    if za > 0.6 and za < 1.6 then
        local q = (za - 0.6) / 1.0;
        local sy = top + q * (bot - top);
        local hw = (rgt - lft) / 2 - R * 0.6;
        DL.L(dl, cx - hw, sy, cx + hw, sy, col(PK, 0.6 * (1 - q)), 2 * s);
        DL.L(dl, cx - hw, sy - 3 * s, cx + hw, sy - 3 * s, col(VI, 0.2 * (1 - q)), 5 * s);
    end
    local function pill(x0, y0, x1, y1, ec, ea)                      -- (a rounded pill behind words: dark, a fine edge)
        local r = (y1 - y0) / 2;
        DL.RF(dl, x0, y0, x1, y1, U4(0.045, 0.103, 0.195, 0.88), r);
        DL.R(dl, x0, y0, x1, y1, col(ec, ea), r, C.rall, 1);
    end
    local function label(str, px_, x_, y_, c_, align)
        local pushed = sized('chat', px_);
        local w_ = tonumber((imgui.CalcTextSize(str))) or 0;
        local h_ = imgui.GetTextLineHeight();
        outlined(dl, math.floor((align == 'r') and (x_ - w_) or x_), math.floor(y_), str, c_);
        unsized(pushed);
        return w_, h_;
    end
    -- the day and time (and the weather) in a pill at the top left
    do
        local vt = (os.time() - 1009810800) * 25;
        local hr, mn = math.floor(vt / 3600) % 24, math.floor(vt / 60) % 60;
        local d = C.VDAYS[math.floor(vt / 86400) % 8 + 1];
        local wx = C.AMB and C.AMB.wx or 0;
        local we = C.WXEL[wx];
        local ts = string.format('%s  %02d:%02d', d[1], hr, mn);
        local wn, wc = we and C.WXNAME[wx] or nil, we and C.VDAYS[we][2] or nil;
        if wn and JP.wx then wn = JP.wx(wn); end   -- [JP]
        local tw0, th0 = YMAP.tsize(ts, 10.5 * s);
        local ww0 = wn and YMAP.tsize(wn, 10.5 * s) or 0;
        local ph = math.floor(th0 * 1.25);
        local x0, y0 = lft + R * 0.55, top + 7 * s;
        local inner = 11 * s + tw0 + (wn and (10 * s + 11 * s + ww0) or 0);
        pill(x0, y0, x0 + 8 * s + inner + 9 * s, y0 + ph, PK, 0.5 * zf);
        local tx, ty = x0 + 8 * s, y0 + (ph - th0) / 2;
        DL.CF(dl, tx + 4 * s, y0 + ph / 2, 3.5 * s, col(d[2], 0.95 * zf), 12);
        label(ts, 10.5 * s, tx + 11 * s, ty, { 0.94, 0.92, 0.96, 0.95 * zf });
        if wn then
            local wxx = tx + 11 * s + tw0 + 10 * s;
            DL.C(dl, wxx + 4 * s, y0 + ph / 2, 3.5 * s, col(wc, 0.95 * zf), 12, 1.3);
            label(wn, 10.5 * s, wxx + 11 * s, ty, { wc[1], wc[2], wc[3], 0.95 * zf });
        end
    end
    if not YMAP.dock_on() then return bot + 4 * s; end            -- (EXP, gil and bag not on the map: just the frame)
    -- the readings
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local mj, lvl = pl and pl:GetMainJob() or 0, pl and pl:GetMainJobLevel() or 0;
    local sub, sublvl = pl and pl:GetSubJob() or 0, pl and pl:GetSubJobLevel() or 0;
    local limit = pl and pl.GetIsLimitModeEnabled and pl:GetIsLimitModeEnabled() and C.lv75(pl, lvl);
    local pts, need, v = 0, 1, 0;
    if pl then
        if limit then pts, need = pl:GetLimitPoints() or 0, 10000; else pts, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1; end
        v = need > 0 and math.max(0, math.min(1, pts / need)) or 0;
    end
    local merits, mmax = pl and pl:GetMeritPoints() or 0, pl and pl:GetMeritPointsMax() or 0;
    local used, bmax = 0, 0;
    pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, bmax = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end);
    local gil = C.gil_read();
    local blank_ = (lvl <= 0 or mj == 0 or bmax <= 0);                -- (zoning: the game reads level 0, no bag... for a moment -
    if blank_ then H.blank = now; end                                --  no level up, comets or bag alarm from that, nor for 3 s after)
    local live = not blank_ and now - (H.blank or -99) > 3;
    if live and H.pts and pts > H.pts and H.limit == limit and H.lvl == lvl then
        H.comets[#H.comets + 1] = { t = now, n = pts - H.pts, sx = cx + (math.random() - 0.5) * 20 * s, sy = cy };
    end
    if live and H.lvl and lvl > H.lvl and H.mj == mj then H.burst = now; end
    if live and H.used and used > H.used and used >= bmax and bmax > 0 then H.shake = now; end
    H.pts, H.limit, H.lvl, H.mj, H.used = pts, limit, lvl, mj, used;
    local shown = (C.lv75(pl, lvl) and not limit) and ((mmax > 0) and merits / mmax or 0) or v;   -- (capped: the bar fills with your merits)
    H.v = H.v and (H.v + (shown - H.v) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 4)) or shown;
    local bu = H.burst and (now - H.burst) or 99;
    local lit = (bu < 1.2) and (1 - bu / 1.2) or 0;
    local fl = 0;
    for _, c in ipairs(H.comets) do if now - c.t > 0.8 and now - c.t < 1.2 then fl = math.max(fl, 1 - (now - c.t - 0.8) / 0.4); end end
    local sh = H.shake and (now - H.shake) or 99;
    local ox = (sh < 0.5) and math.sin(sh * 60) * 3 * s * (1 - sh / 0.5) or 0;
    local near = bmax > 0 and used >= bmax - 5;
    local beat = near and (0.5 + 0.5 * math.sin(now * 6)) or 0;
    local bc = near and { 1.0, 0.36, 0.40 } or AZ;
    if bu < 1.6 then                                                 -- (a level up: rounded cards of light opening out of the map)
        for k = 0, 2 do
            local q = (bu - k * 0.18) / 1.2;
            if q > 0 and q < 1 then edge(scaled(0.3 + q * 1.1), 1, 0.85 * (1 - q), (3 - k) * s); end
        end
        local pushed = sized('chat', 22 * s);
        local lw = tonumber((imgui.CalcTextSize('LEVEL UP'))) or 0;
        outlined(dl, cx - lw / 2, cy - MH * 0.2, 'LEVEL UP', { 1, 0.85, 0.95, math.min(1, (1.6 - bu) / 0.4) });
        unsized(pushed);
    end
    -- the bag in a pill at the top right: the count, a fine azure line under it filling with the bag
    do
        local bs = string.format('%d/%d', used, bmax);
        local bw0, bh0 = YMAP.tsize(bs, 12 * s);
        local ph = math.floor(bh0 * 1.25);
        local x1 = rgt - R * 0.55 + ox;
        local x0 = x1 - (bw0 + 18 * s);
        local y0 = top + 7 * s;
        pill(x0, y0, x1, y0 + ph, bc, 0.65 + 0.3 * beat);
        label(bs, 12 * s, x0 + 9 * s, y0 + (ph - bh0) / 2 - 1 * s, near and { 1, 0.72, 0.75, 1 } or { 0.86, 0.94, 1, 1 });
        local f = bmax > 0 and used / bmax or 0;
        local lx0, lx1, ly = x0 + ph * 0.5, x1 - ph * 0.5, y0 + ph - 2.5 * s;
        DL.L(dl, lx0, ly, lx1, ly, col({ 1, 1, 1 }, 0.10), 1.5 * s);
        if f > 0 then DL.L(dl, lx0, ly, lx0 + (lx1 - lx0) * f, ly, col(bc, 1), 1.5 * s); end
    end
    -- EXP (or merits, or limit points) glowing along the card's foot, its words just over its start
    local bx0, bx1 = lft + R * 0.8, rgt - R * 0.8;
    local by = bot - 10 * s;
    local bth = math.max(3, math.floor(4 * s + 0.5));
    DL.RF(dl, bx0, by, bx1, by + bth, U4(0.061, 0.141, 0.269, 0.9), bth / 2);
    local ex_ = bx0 + (bx1 - bx0) * H.v;
    if H.v > 0.003 then
        local fx = math.max(bx0 + bth, ex_);
        DL.RF(dl, bx0 - 2 * s, by - 2 * s, fx + 2 * s, by + bth + 2 * s, col(mix(H.v), 0.12 + 0.3 * fl + 0.3 * lit), bth);
        pcall(function()
            local c1, c2 = col(PK, 1), col(mix(H.v), 1);
            DL.RFM(dl, bx0 + bth / 2, by, fx - bth / 2, by + bth, c1, c2, c2, c1);
        end);
        DL.CF(dl, bx0 + bth / 2, by + bth / 2, bth / 2, col(PK, 1), 10);
        DL.CF(dl, fx - bth / 2, by + bth / 2, bth / 2, col(mix(H.v), 1), 10);
    end
    do
        local word, val;
        if limit then word, val = 'LIMIT', string.format('%d%%  -  merits %d/%d', math.floor(v * 100), merits, mmax);
        elseif C.lv75(pl, lvl) then word, val = 'MERITS', string.format('%d/%d', merits, mmax);
        else word, val = 'EXP', string.format('%d%%', math.floor(v * 100)); end
        local ww, wh = YMAP.tsize(word, 9.5 * s);
        local _, vh = YMAP.tsize(val, 12 * s);
        local ly = by - 4 * s - vh;
        label(word, 9.5 * s, bx0, ly + vh * 0.80 - wh * 0.80, { 0.82, 0.76, 0.90, 0.95 });
        label(val, 12 * s, bx0 + ww + 6 * s, ly, { 1, 1, 1, 1 });           -- (the number white)
    end
    -- the comets: "+N" flying from you into the bar's end
    for i = #H.comets, 1, -1 do
        local c = H.comets[i];
        local q = (now - c.t) / 0.8;
        if now - c.t > 1.3 then table.remove(H.comets, i);
        elseif q < 1 then
            local e = q * q * (3 - 2 * q);
            local mx_ = c.sx + (ex_ - c.sx) * e;
            local my_ = c.sy + (by - c.sy) * e - math.sin(q * math.pi) * 30 * s;
            DL.CF(dl, mx_, my_, 6 * s, col(PK, 0.3), 14);
            DL.CF(dl, mx_, my_, 3.5 * s, col({ 1, 0.85, 0.95 }, 1), 12);
            label('+' .. commas(c.n), 12 * s, mx_ + 6 * s, my_ - 14 * s, { 1, 0.72, 0.88, 1 - q * 0.6 });
        end
    end
    -- your jobs and gil in one rounded pill under the card (over it when low)
    local phh = math.floor(20 * s);
    local py0 = low and (top - 6 * s - phh) or (bot + 6 * s);
    H.gd = H.gd or gil;
    H.gd = H.gd + (gil - H.gd) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 5);
    if math.abs(gil - H.gd) < 1 then H.gd = gil; end
    pill(lft + 4 * s, py0, rgt - 4 * s, py0 + phh, mix(0.5), 0.5);
    local pushed = sized('chat', 11.5 * s);
    local th = imgui.GetTextLineHeight();
    local tyy = math.floor(py0 + (phh - th) / 2);
    local gx;
    do                                                               -- (the gil at the right: the coin, the amount rolling, what changed)
        local gs = commas(math.floor(H.gd + 0.5));
        local gw = tonumber((imgui.CalcTextSize(gs))) or 0;
        local diff, ga = C.gil_diff(gil);
        local ds = (diff ~= 0) and ((diff > 0 and '+' or '') .. commas(diff)) or nil;
        local dw = ds and ((tonumber((imgui.CalcTextSize(ds))) or 0) * 0.85 + 8 * s) or 0;
        gx = rgt - 4 * s - phh / 2 - 6 * s - gw - dw;
        DL.CF(dl, gx - 9 * s, tyy + th / 2, 5 * s, YUI_U4K(0.86, 0.66, 0.24, 1), 14);
        DL.CF(dl, gx - 9 * s, tyy + th / 2, 3 * s, YUI_U4K(1, 0.88, 0.50, 1), 12);
        outlined(dl, gx, tyy, gs, { 1, 1, 1, 1 });                   -- (the amount white)
        if ds then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.85);
            outlined(dl, gx + gw + 8 * s, tyy + 1 * s, ds, diff > 0 and { 0.55, 1, 0.65, ga } or { 1, 0.5, 0.65, ga });
            imgui.SetWindowFontScale(fs);
        end
    end
    do                                                               -- (your jobs at the left: the main one's tag in its colour, "75 / SAM 37")
        local x0_ = lft + 4 * s + phh / 2 + 4 * s;
        local tag = JOBS[mj] or '?';
        local jt = ' ' .. lvl;
        local st = (JOBS[sub] and sublvl > 0) and (' / ' .. JOBS[sub] .. ' ' .. sublvl) or '';
        local tgw = tonumber((imgui.CalcTextSize(tag))) or 0;
        local jw = tonumber((imgui.CalcTextSize(jt))) or 0;
        local sw = tonumber((imgui.CalcTextSize(st))) or 0;
        local tc = ALLY.tagcol(mj) or { { 0.9, 0.9, 0.9 } };
        outlined(dl, x0_, tyy, tag, { tc[1][1], tc[1][2], tc[1][3], 1 });
        outlined(dl, x0_ + tgw, tyy, jt, { 0.94, 0.92, 0.96, 1 });
        if x0_ + tgw + jw + sw < gx - 22 * s then outlined(dl, x0_ + tgw + jw, tyy, st, { 0.80, 0.76, 0.86, 1 }); end
    end
    unsized(pushed);
    if low then return bot + 4 * s; end
    return py0 + phh + 4 * s;
end
function YMAP.hub(dl, cx, cy, M)                                     -- the jobs, the points, gil and bag under the map; gives back its bottom
    local s = math.max(0.55, M / 220);
    local info = (cfg.expbar ~= false) and C.expinfo() or nil;
    local y = cy + M / 2 + 6 * s;
    if info then
        local pushed = sized('chat', 14 * s);                        -- the job's tag, then the levels
        local lh = imgui.GetTextLineHeight();
        local tw = tonumber((imgui.CalcTextSize(info.tag))) or 0;
        local rw = tonumber((imgui.CalcTextSize(info.rest))) or 0;
        local px_ = math.floor(5 * s);
        local th = lh + 2;
        local sl = th * 0.30;                                        -- (the party tag's shape: square on the left, its right side slanted)
        local gw = tw + px_ * 2 + sl;
        local W = gw + 7 * s + rw;
        local x0 = math.floor(cx - W / 2);
        local tc, ink = info.col, info.ink;
        ALLY.poly(dl, { { x0, y }, { x0 + gw, y }, { x0 + gw - sl, y + th }, { x0, y + th } }, U4(tc[1], tc[2], tc[3], 1));
        DL.T(dl, x0 + px_, y + 1, U4(ink[1], ink[2], ink[3], 1), info.tag);
        outlined(dl, x0 + gw + 7 * s, y + 1, info.rest, { 0.97, 0.96, 0.98, 1 });
        y = y + lh + 6 * s;
        unsized(pushed);
        local p2 = sized('chat', 12 * s);                            -- the points under it, and the % in pink
        local ps = string.format('   %d%%', math.floor(info.v * 100));
        local lw = tonumber((imgui.CalcTextSize(info.label))) or 0;
        local pw = tonumber((imgui.CalcTextSize(ps))) or 0;
        local lx = math.floor(cx - (lw + pw) / 2);
        outlined(dl, lx, y, info.label, { 0.80, 0.78, 0.86, 1 });
        outlined(dl, lx + lw, y, ps, { 1.00, 0.62, 0.80, 1 });
        y = y + imgui.GetTextLineHeight() + 7 * s;
        unsized(p2);
    end
    -- under it: your gil (and what just changed, under it) and your bag (a thin bar along its bottom)
    local pushed = sized('chat', 13 * s);
    local lh = imgui.GetTextLineHeight();
    local ch, pad, gap = lh + 8 * s, 9 * s, 8 * s;
    local gil = (cfg.gil ~= false) and C.gil_read() or nil;
    local used, max = 0, 0;
    if cfg.bag ~= false then pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, max = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end); end
    local gs = gil and commas(gil) or nil;
    local bs = (max > 0) and string.format('%d/%d', used, max) or nil;
    local gw = gs and (pad * 2 + 14 * s + (tonumber((imgui.CalcTextSize(gs))) or 0)) or 0;
    local bw = bs and (pad * 2 + 16 * s + (tonumber((imgui.CalcTextSize(bs))) or 0)) or 0;
    local total = gw + bw + ((gs and bs) and gap or 0);
    local x0 = math.floor(cx - total / 2);
    local function chip(x1, w) end                                   -- (no box behind them: just the coin / bag, the text and the bag's bar)
    local bottom = (gs or bs) and (y + ch) or y;
    if gs then
        chip(x0, gw);
        local cr = 5 * s;
        local ccx, ccy = x0 + pad + cr, y + ch / 2;
        DL.CF(dl, ccx, ccy, cr, YUI_U4K(0.86, 0.66, 0.24, 1), 16);
        DL.CF(dl, ccx, ccy, cr * 0.66, YUI_U4K(1, 0.88, 0.50, 1), 16);
        outlined(dl, x0 + pad + 14 * s, math.floor(y + (ch - lh) / 2), gs, { GOLD[1], GOLD[2], GOLD[3], 1 });
        local diff, ga = C.gil_diff(gil);
        if diff ~= 0 then
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.85);
            local ds = (diff > 0 and '+' or '') .. commas(diff);
            local dw = tonumber((imgui.CalcTextSize(ds))) or 0;
            outlined(dl, math.floor(x0 + gw / 2 - dw / 2), y + ch + 2 * s, ds, diff > 0 and { 0.55, 1, 0.65, ga } or { 1, 0.5, 0.65, ga });
            bottom = math.max(bottom, y + ch + 2 * s + imgui.GetTextLineHeight());
            imgui.SetWindowFontScale(fs);
        end
        x0 = x0 + gw + gap;
    end
    if bs then
        chip(x0, bw);
        local full = used >= max - 5;
        local ic = math.floor(9 * s);
        local ix, iy = x0 + pad, math.floor(y + ch / 2 - ic / 2 - 1 * s);
        local vc = full and C.hp or C.mp2;
        DL.R(dl, ix, iy, ix + ic, iy + ic, U4(vc[1], vc[2], vc[3], 1), 2 * s, C.rall, 1.5);
        DL.L(dl, ix + ic * 0.3, iy, ix + ic * 0.3, iy - 2.5 * s, U4(vc[1], vc[2], vc[3], 1), 1.5);
        DL.L(dl, ix + ic * 0.7, iy, ix + ic * 0.7, iy - 2.5 * s, U4(vc[1], vc[2], vc[3], 1), 1.5);
        outlined(dl, x0 + pad + 16 * s, math.floor(y + (ch - lh) / 2 - 1 * s), bs, full and { 1, 0.6, 0.78, 1 } or { 0.92, 0.92, 0.96, 1 });
        local bx0, bx1, by_ = x0 + ch / 2, x0 + bw - ch / 2, math.floor(y + ch - 4 * s);
        local f = math.max(0, math.min(1, used / max));
        DL.RF(dl, bx0, by_, bx1, by_ + 2 * s, U4(1, 1, 1, 0.10), s);
        local a, b = full and C.hp or C.mp, full and C.hp2 or C.mp2;
        if f > 0 then
            pcall(function() DL.RFM(dl, bx0, by_, bx0 + (bx1 - bx0) * f, by_ + 2 * s, U4(a[1], a[2], a[3], 1), U4(b[1], b[2], b[3], 1), U4(b[1], b[2], b[3], 1), U4(a[1], a[2], a[3], 1)); end);
        end
    end
    unsized(pushed);
    return bottom;
end
-- The minimap's glass card: the user's own reference picture (images/glass/mapcard.png, cut from it and emptied by
-- tools\yunaui-macrobar\card_from_ref.py), drawn at f = its scale; the live map in its middle, the words in its plates.
-- Positions are in that picture's pixels (988 x 755; the card 28..960 x 28..727, the map 62..926 x 190..610).
function YMAP.glassdock(dl, ix, iy, f)
    local H = C.HD;
    local now = os.clock();
    local GO, WH, GR = { 1.0, 0.80, 0.42 }, { 1, 1, 1 }, { 0.62, 0.62, 0.64 };
    local AZ = (C.HEXMP and C.HEXMP[1]) or { 0.35, 0.80, 1.00 };
    local function X(px) return ix + px * f; end
    local function Y(py) return iy + py * f; end
    local function say(str, px, x_, ymid, c, al)                     -- (outlined text, its left at x_, its middle at ymid; gives back its width)
        local pushed = sized('chat', px);
        local w_ = tonumber((imgui.CalcTextSize(str))) or 0;
        local h_ = imgui.GetTextLineHeight();
        outlined(dl, math.floor(x_), math.floor(ymid - h_ / 2), str, { c[1], c[2], c[3], al or 1 });
        unsized(pushed);
        return w_;
    end
    local function tw(str, px) return (YMAP.tsize(str, px)); end
    -- the readings
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local mj, lvl = pl and pl:GetMainJob() or 0, pl and pl:GetMainJobLevel() or 0;
    local sub, sublvl = pl and pl:GetSubJob() or 0, pl and pl:GetSubJobLevel() or 0;
    local limit = pl and pl.GetIsLimitModeEnabled and pl:GetIsLimitModeEnabled() and C.lv75(pl, lvl);
    local pts, need, v = 0, 1, 0;
    if pl then
        if limit then pts, need = pl:GetLimitPoints() or 0, 10000; else pts, need = pl:GetExpCurrent() or 0, pl:GetExpNeeded() or 1; end
        v = need > 0 and math.max(0, math.min(1, pts / need)) or 0;
    end
    local merits, mmax = pl and pl:GetMeritPoints() or 0, pl and pl:GetMeritPointsMax() or 0;
    local used, bmax = 0, 0;
    pcall(function() local inv = AshitaCore:GetMemoryManager():GetInventory(); used, bmax = inv:GetContainerCount(0) or 0, inv:GetContainerCountMax(0) or 0; end);
    local gil = C.gil_read();
    local blank_ = (lvl <= 0 or mj == 0 or bmax <= 0);
    if blank_ then H.blank = now; end
    local live = not blank_ and now - (H.blank or -99) > 3;
    if live and H.lvl and lvl > H.lvl and H.mj == mj then H.burst = now; end   -- (a level up)
    if live and H.used and used > H.used and used >= bmax and bmax > 0 then H.shake = now; end   -- (the bag just filled)
    H.pts, H.limit, H.lvl, H.mj, H.used = pts, limit, lvl, mj, used;
    H.v = H.v and (H.v + (v - H.v) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 4)) or v;
    -- your jobs (top left plate: 130 .. 470)
    do
        local xx = X(130);
        xx = xx + say(JOBS[mj] or '?', 44 * f, xx, Y(78), GO);
        xx = xx + say(' ' .. lvl, 44 * f, xx, Y(78), WH);
        if JOBS[sub] and sublvl > 0 then
            local st = ' / ' .. JOBS[sub] .. ' ' .. sublvl;
            local px = 34 * f;
            local room = X(470) - xx;
            if tw(st, px) > room then px = px * math.max(0.7, room / math.max(1, tw(st, px))); end
            if tw(st, px) <= room + 1 then say(st, px, xx, Y(80), GR); end
        end
    end
    -- your gil (after the coin, 678 .. 900), rolling to its new amount, what changed beside it
    do
        H.gd = H.gd or gil;
        H.gd = H.gd + (gil - H.gd) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 5);
        if math.abs(gil - H.gd) < 1 then H.gd = gil; end
        local gs = commas(math.floor(H.gd + 0.5));
        local gw = say(gs, 44 * f, X(678), Y(78), WH);
        local diff, ga = C.gil_diff(gil);
        if diff ~= 0 then
            local ds = (diff > 0 and '+' or '') .. commas(diff);
            if X(678) + gw + 8 * f + tw(ds, 28 * f) <= X(935) then
                say(ds, 28 * f, X(678) + gw + 8 * f, Y(80), diff > 0 and { 0.55, 1, 0.65 } or { 1, 0.5, 0.65 }, ga);
            end
        end
    end
    -- the day and time (left plate of the second row: its dot at 97, its words 120 .. 380)
    do
        local vt = (os.time() - 1009810800) * 25;
        local hr, mn = math.floor(vt / 3600) % 24, math.floor(vt / 60) % 60;
        local d = C.VDAYS[math.floor(vt / 86400) % 8 + 1];
        local ts = string.format('%s  %02d:%02d', d[1], hr, mn);
        local px = 40 * f;
        local room = X(395) - X(120);
        if tw(ts, px) > room * 1.2 then ts = string.format('%s %02d:%02d', (d[1]:gsub('s?day$', '')), hr, mn); end   -- (too long, Lightningday: "Lightning 12:27" - readable, not shrunk)
        if tw(ts, px) > room then px = px * math.max(0.85, room / math.max(1, tw(ts, px))); end
        DL.CF(dl, X(97), Y(158), 11 * f, U4(d[2][1], d[2][2], d[2][3], 1), 20);
        DL.CF(dl, X(94), Y(154), 4 * f, U4(1, 1, 1, 0.55), 10);
        say(ts, px, X(120), Y(158), WH);
    end
    -- your merits, or EXP / limit points (right plate of the second row, ending at 908)
    do
        local vS, kS = string.format('%d%%', math.floor(v * 100)), limit and 'LIMIT' or 'EXP';
        if C.lv75(pl, lvl) and not limit then vS, kS = string.format('%d/%d', merits, mmax), 'MERITS'; end
        local w1, w2 = tw(vS, 40 * f), tw(kS, 32 * f);
        local tx = X(908) - w1 - 8 * f - w2;
        say(vS, 40 * f, tx, Y(158), WH);
        say(kS, 32 * f, tx + w1 + 8 * f, Y(160), GO);
        if H.v > 0.002 and kS ~= 'MERITS' then                       -- (its progress: a fine gold line under the plate)
            DL.L(dl, X(640), Y(186), X(640) + (X(925) - X(640)) * H.v, Y(186), U4(GO[1], GO[2], GO[3], 0.95), math.max(1.2, 4 * f));
        end
    end
    -- the bag (bottom left plate: 108 ..; its line 75 .. 345 under it - red, beating, when nearly full)
    do
        local sh = H.shake and (now - H.shake) or 99;
        local ox = (sh < 0.5) and math.sin(sh * 60) * 3 * f * 3 * (1 - sh / 0.5) or 0;
        local near = bmax > 0 and used >= bmax - 5;
        local beat = near and (0.5 + 0.5 * math.sin(now * 6)) or 0;
        local fc = near and { 1.0, 0.36, 0.40 } or (YUI_TINT_ON and { 0.96, 0.97, 1.0 } or AZ);   -- (Void red: the bag's line white)
        local uw = say(tostring(used), 46 * f, X(108) + ox, Y(650), near and { 1, 0.7, 0.72 } or WH);
        say('/' .. tostring(bmax), 34 * f, X(108) + ox + uw + 4 * f, Y(654), { 0.52, 0.66, 0.80 });
        local fr = bmax > 0 and used / bmax or 0;
        local x0, x1, ly = X(75) + ox, X(345) + ox, Y(687);
        DL.L(dl, x0, ly, x1, ly, U4(0, 0, 0, 0.55), math.max(2, 8 * f));
        if fr > 0 then
            DL.L(dl, x0, ly, x0 + (x1 - x0) * fr, ly, U4(fc[1], fc[2], fc[3], 0.25 + 0.3 * beat), math.max(3, 14 * f));
            DL.L(dl, x0, ly, x0 + (x1 - x0) * fr, ly, U4(fc[1], fc[2], fc[3], 1), math.max(1.5, 5 * f));
        end
    end
    -- the zone and your grid square (the foot plate, centred on 602)
    do
        local zn = (YMAP.name and YMAP.name ~= '') and YMAP.name or '';
        local gp = YMAP.gridpos and YMAP.gridpos() or '';
        local px = 40 * f;
        local w1 = tw(zn, px);
        local w2 = (gp ~= '') and (24 * f + tw(gp, px)) or 0;
        local room = X(840) - X(430);
        if w1 + w2 > room then px = px * math.max(0.65, room / (w1 + w2)); w1 = tw(zn, px); w2 = (gp ~= '') and (24 * f + tw(gp, px)) or 0; end
        local xz = X(602) - (w1 + w2) / 2;
        say(zn, px, xz, Y(692), WH);
        if gp ~= '' then say(gp, px, xz + w1 + 24 * f, Y(692), GO); end
    end
    local bu = H.burst and (now - H.burst) or 99;                    -- (a level up: LEVEL UP in gold over the map, fading)
    if bu < 1.6 then
        local ls = 'LEVEL UP';
        say(ls, 60 * f, X(494) - tw(ls, 60 * f) / 2, Y(330), { 1.0, 0.88, 0.62 }, math.min(1, (1.6 - bu) / 0.4));
    end
    return iy + 755 * f;
end
function YMAP.mini(party, ent, zid, me, sc)                          -- the minimap: the map around you, no grid
    local M = math.floor((tonumber(cfg.map_size) or 220) * sc);
    first_place('map_x', 'map_y', 560, -560);
    if not plain_window('OmniUI Map##yui_map', 'map_x', 'map_y') then imgui.End(); imgui.PopStyleVar(2); return; end
    local dl = imgui.GetWindowDrawList();
    local x, y = imgui.GetCursorScreenPos();
    x, y = math.floor(x + 4), math.floor(y + 4);
    local y0_ = y;
    local style = (YMAP.frame_on() and not YMAP.round()) and ('capsule') or nil;
                                                                     -- (Hex link: the glass card ('card': Glass / Thin gold), or the first Visor)
                                                                     -- (the map with your EXP, bag, jobs and gil built in: Hex link's
                                                                     --  Visor, Normal mode's Capsule)
    local MW, MH = M, M;
    if style == 'visor' or style == 'card' then MW, MH = math.floor(M * 1.35), math.floor(M * 0.8); end   -- (the Visor: a wide map)
    if style == 'capsule' then MW, MH = math.floor(M * 1.25), math.floor(M * 0.9); end   -- (the Capsule: a little wide)
    local s_ = math.max(0.55, M / 220);
    local dockL = style and math.floor(6 * s_) or 0;                 -- (a little room either side for the frame)
    local GP, GH1, GFT, GG = 10 * s_, 26 * s_, 24 * s_, 22 * s_;     -- (the glass card: its padding, top row, foot, room for its glow)
    if YMAP.round() then dockL = math.floor(9 * s_); end            -- (room for the gold ring's glow)
    if style == 'card' then                                          -- (the reference's card: its map place 864 x 420 of its 932 wide card)
        YMAP.gf = (MW + 2 * GP) / 932;
        MW, MH = math.floor(864 * YMAP.gf), math.floor(420 * YMAP.gf);
        dockL = math.floor(62 * YMAP.gf) + 2;
    end
    local padR = dockL;
    x = x + dockL;
    local _, SH_ = C.screen();                                       -- (the zone's name above the map - or under it when the map is at the
    local tlow = (tonumber(cfg.map_y) or 0) + M / 2 < SH_ * 0.4;     --  top of the screen; Hex link's dock flips with it)
    local onedge = style and true or false;                          -- (with a frame the zone's name sits on its edge: the top, or the bottom when low)
    local T;
    if style == 'card' then onedge = false; T = math.floor(190 * YMAP.gf) + 2;   -- (the glass card: jobs and gil in its top rows, the zone's name in its foot)
    elseif onedge and not tlow then T = math.floor(20 * s_);                          -- (a little room: the name sits on the frame's top edge, drawn after it)
    elseif tlow then T = style and math.floor(30 * s_) or 0;
    else T = YMAP.title(dl, x, y, M, sc, MW); end   -- the zone's name, above the map (under it: the dock flips - its plate over the map, the day tab under)
    y = y + T;
    local cx, cy = x + MW / 2, y + MH / 2;
    YMAP.tgap = onedge and YMAP.tgap_of(cx, s_) or nil;
    if YMAP.tgap then YMAP.tgap.low = tlow; end
    if imgui.IsWindowHovered() then                                  -- the mouse wheel zooms in and out (as the Minimap plugin does)
        local wheel = imgui.GetIO().MouseWheel or 0;
        if wheel ~= 0 then
            local z = tonumber(cfg.map_zoom) or 60;
            z = (wheel > 0) and (z / 1.18) or (z * 1.18);
            cfg.map_zoom = math.floor(math.max(16, math.min(256, z)) + 0.5);
            WATCH.later = true;                                      -- (saved a moment later, not every notch)
        end
    end
    if style == 'card' then                                          -- (the glass card under the map: drawn first, the map over it)
        local f = YMAP.gf;
        ;                         -- (MINIMAP > Frame: Glass, or Thin gold - no glass at all: the plain minimap, its
        local gt = C.mip('glass/mapcard', f) or nil;
        if gt then pcall(function() DL.I(dl, gt.ptr, x - 62 * f, y - 190 * f, x + 926 * f, y + 565 * f, 0, 0, 1, 1, U4(1, 1, 1, 1)); end); end
        local gg = C.mip('glass/mapcard_glow', f) or nil;   -- (alive: its gold glowing a little brighter and back, slowly)
        if gg then pcall(function() DL.I(dl, gg.ptr, x - 62 * f, y - 190 * f, x + 926 * f, y + 565 * f, 0, 0, 1, 1, U4(1, 1, 1, 0.03 + 0.32 * C.breath())); end); end
    end
    local ground = 'none';                                           -- (no frame: just the lines over the game, on a soft fade)
    if ground ~= 'none' then
        DL.RF(dl, x, y, x + M, y + M, U4(0.035, 0.082, 0.155, (ground == 'soft') and 0.38 or 0.92), 8 * sc);   -- (the party cards' violet, a little darker)
    else                                                             -- (no frame: a smooth dark fade under the map, images/map_fade.png -
        local ft = tex('map_fade.png');                              --  darkest in the middle, nothing at the edge, no rim anywhere)
        if ft then                                                   -- (darker over bright ground, lighter over dark: YMAP.lum)
            local k = YMAP.shade(x, y, M);
            while k > 0.01 do                                        -- (above 1: drawn again on top, darker)
                DL.I(dl, ft.ptr, x, y, x + MW, y + MH, 0, 0, 1, 1, U4(1, 1, 1, math.min(1, k)));
                k = k - 1;
            end
        end
    end
    local done3 = false;
    do                                                               -- the minimap is 3D (2D only where a zone has no 3D shape; the wheel's zoom is its distance)
        local m3 = YMAP.d3load(zid);
        if m3 then
            local yaw = (cfg.map3d_follow ~= false) and YMAP.d3facing(ent, me) or 0;
            pcall(YMAP.d3render, dl, m3, ent, party, zid, me, sc, x, y, MW, MH, yaw, 0.95, math.max(16, tonumber(cfg.map_zoom) or 60), ground == 'none');
            done3 = true;
        end
    end
    local e = (not done3) and YMAP.entry or nil;
    if e and YMAP.tex and cfg.map_tilt ~= false then                 -- (MINIMAP > Tilt the map: the 3D look's camera over the flat map)
        local ok_, err_ = pcall(YMAP.tilt2d, dl, ent, party, zid, me, sc, x, y, M, MW, MH);
        if not ok_ then YUI_ERRLOG('maptilt', err_); end
    elseif e and YMAP.tex then
        local R = math.max(8, tonumber(cfg.map_zoom) or 60);           -- map pixels from the middle to the edge
        local k = (MH / 2) / R;
        local Rx = (MW / 2) / k;                                     -- (a wide map: more of it either side)
        local pmx, pmy = YMAP.to_map(ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0);
        -- the part of the map in view (kept inside the picture, so its edge never repeats)
        local u0, v0, u1, v1 = pmx - Rx, pmy - R, pmx + Rx, pmy + R;
        local a0, b0 = math.max(0, u0), math.max(0, v0);
        local a1, b1 = math.min(512, u1), math.min(512, v1);
        if a1 > a0 and b1 > b0 then
            DL.I(dl, YMAP.tex.ptr, x + (a0 - u0) * k, y + (b0 - v0) * k, x + (a1 - u0) * k, y + (b1 - v0) * k, a0 / 512, b0 / 512, a1 / 512, b1 / 512, U4(1, 1, 1, 1));
            if YMAP.ltex then
                local ix0, iy0, ix1, iy1 = x + (a0 - u0) * k, y + (b0 - v0) * k, x + (a1 - u0) * k, y + (b1 - v0) * k;
                local bk = U4(0, 0, 0, 0.8);                    -- (a black outline first: readable over bright ground)
                for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
                    DL.I(dl, YMAP.ltex.ptr, ix0 + o[1], iy0 + o[2], ix1 + o[1], iy1 + o[2], a0 / 512, b0 / 512, a1 / 512, b1 / 512, bk);
                end
                DL.I(dl, YMAP.ltex.ptr, ix0, iy0, ix1, iy1, a0 / 512, b0 / 512, a1 / 512, b1 / 512, YMAP.lcol());
            end
            if YMAP.ntex then
                DL.I(dl, YMAP.ntex.ptr, x + (a0 - u0) * k, y + (b0 - v0) * k, x + (a1 - u0) * k, y + (b1 - v0) * k, a0 / 512, b0 / 512, a1 / 512, b1 / 512, YMAP.lcol(true));
            end
            if YMAP.mtex then                                        -- (the numbered exit boxes: in their own colours, on top)
                DL.I(dl, YMAP.mtex.ptr, x + (a0 - u0) * k, y + (b0 - v0) * k, x + (a1 - u0) * k, y + (b1 - v0) * k, a0 / 512, b0 / 512, a1 / 512, b1 / 512, U4(1, 1, 1, 1));
            end
        end
        local function tomap(wx, wy) local mx, my = YMAP.to_map(wx, wy); return cx + (mx - pmx) * k, cy + (my - pmy) * k; end
        local function inside(sx, sy) return sx > x + 2 and sx < x + MW - 2 and sy > y + 2 and sy < y + MH - 2; end
        YMAP.marks(dl, ent, party, zid, me, tomap, sc, inside);
    end
    if ground == 'dark' then DL.R(dl, x, y, x + M, y + M, U4(1, 1, 1, 0.10), 8 * sc, C.rall, 1); end
    local pushed = sized('chat', 13 * sc);
    if not done3 and not (e and YMAP.tex) then
        local m_ = 'No map here';
        local mw = imgui.CalcTextSize(m_);
        text(dl, x + (MW - mw) / 2, y + MH / 2 - 8 * sc, m_, { 0.7, 0.7, 0.75, 0.9 });
    end
    unsized(pushed);
    local bottom = y + MH;
    if YMAP.round() then                                             -- (the gold ring: bright, a soft glow round it, a dark hair inside)
        local rr = M / 2 + 3 * s_;
        local GO, CH = { 1.0, 0.76, 0.34 }, { 1.0, 0.88, 0.56 };
        DL.C(dl, cx, cy, rr + 1, U4(GO[1], GO[2], GO[3], 0.14), 96, 7 * s_);
        DL.C(dl, cx, cy, rr - 2 * s_, U4(0, 0, 0, 0.40), 96, 1.5 * s_);
        DL.C(dl, cx, cy, rr, U4(GO[1], GO[2], GO[3], 1), 96, 2.6 * s_);
        DL.C(dl, cx, cy, rr, U4(CH[1], CH[2], CH[3], 0.9), 96, 1.1 * s_);
        bottom = bottom + 8 * s_;
    end
    if YMAP.hub_on() then bottom = YMAP.hub(dl, cx, cy, M) or bottom; end   -- (MINIMAP > EXP, gil and bag on the map)
    if style then                                                    -- (Hex link: the map dock)
        local okd, rb;
        if style == 'card' then okd, rb = pcall(YMAP.glassdock, dl, x - 62 * YMAP.gf, y - 190 * YMAP.gf, YMAP.gf);
        else okd, rb = pcall((style == 'capsule') and YMAP.capsule or YMAP.dock, dl, x, y, M, cx, cy, tlow, MW, MH); end
        if okd and rb then bottom = math.max(bottom, rb); elseif not okd then YUI_ERRLOG('mapdock', rb); end
        if onedge then                                               -- (the name on the frame's top edge, over the break)
            local fp = ((style == 'capsule') and 6 or 4) * s_;
            if tlow then
                pcall(YMAP.title_edge, dl, cx, cy + MH / 2 + fp, s_, true);
                bottom = math.max(bottom, cy + MH / 2 + fp + 20 * s_);
            else pcall(YMAP.title_edge, dl, cx, cy - MH / 2 - fp, s_); end
        end
    end
    if tlow and not onedge and style ~= 'card' then bottom = bottom + 4 * sc + YMAP.title(dl, x, bottom + 4 * sc, M, sc, MW); end   -- (the zone's name under it all)
    imgui.Dummy({ MW + 8 + dockL + padR, bottom - y0_ + 8 });   -- (the frame's right corner sticks out a little)
    end_plain('map_x', 'map_y');
end
function YMAP.bigmap(party, ent, zid, me, sc)                        -- the big map (/yui map): the whole map with YunaUI's grid,
    local M = math.floor((tonumber(cfg.bigmap_size) or 640) * sc);  --  or the zone in 3D (BARS > MINIMAP > Look) - in the minimap's look
    local kx, ky = 'bigmap_x', 'bigmap_y';
    if YMAP.bygame then                                              -- (opened by the game's Map: as big as the screen, centred, over a dark
        local SW, SH = C.screen();                                   --  cover that hides the game's own map behind it)
        sc = math.max(sc, math.min(SH - 100, SW - 60) / 900);         -- (its letters, name and marks grow with it: the same look at any resolution)
        M = math.floor(math.min(SH - 38 * sc - 60, SW - 60));
        kx, ky = 'gmap_x', 'gmap_y';
        cfg.gmap_x, cfg.gmap_y = math.floor((SW - M - 8) / 2), math.floor((SH - M - 38 * sc - 8) / 2);
        pcall(function()
            local bg = imgui.GetBackgroundDrawList();
            DL.RF(bg, 0, 0, SW, SH, U4(0.022, 0.051, 0.098, 1.0));
        end);
    end
    first_place(kx, ky, -M / 2, -M - 160);
    if not plain_window('OmniUI Big map##yui_bigmap', kx, ky) then imgui.End(); imgui.PopStyleVar(2); return; end
    local dl = imgui.GetWindowDrawList();
    local x, y = imgui.GetCursorScreenPos();
    x, y = math.floor(x + 4), math.floor(y + 4);
    local top = math.floor(38 * sc);
    local my0 = y + top;
    ;                                               -- (no frame: the soft fade)
    do local ft = tex('map_fade.png');
        if ft then
            local g = M * 0.08;
            DL.I(dl, ft.ptr, x - g, my0 - g, x + M + g, my0 + M + g, 0, 0, 1, 1, U4(1, 1, 1, 1));
        end end
    local k = M / 512;
    local e = YMAP.entry;
    local m3 = YMAP.d3load(zid);
    if m3 and e then                                                 -- the zone's 3D shapes seen from straight above, the whole map
        local lc = YMAP.linecol();
        if YMAP.ntex then DL.I(dl, YMAP.ntex.ptr, x, my0, x + M, my0 + M, 0, 0, 1, 1, YMAP.lcol(true)); end   -- (the place names)
        local X, Y, Z = ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0, ent:GetLocalPositionZ(me) or 0;
        if YMAP.d3.hs == nil then YMAP.d3.hs = YMAP.d3height(m3, X, Y, Z); end
        local th = Z * YMAP.d3.hs;
        local kk = math.abs(e.scale) / 2560 * 512;
        local v, ed = m3.v, m3.e;
        local SX, SY, SH = YMAP.d3.sx, YMAP.d3.sy, YMAP.d3.sd;
        for i = 1, #v / 3 do
            local j = i * 3 - 2;
            SX[i] = x + (v[j] * kk - e.ox) * k;
            SY[i] = my0 + (-v[j + 2] * kk - e.oy) * k;
            SH[i] = v[j + 1];
        end
        local cols = {};                                             -- (brightest at your level, fainter above and below)
        for q = 0, 8 do cols[q] = U4(lc[1], lc[2], lc[3], 0.18 + 0.82 * q / 8); end
        local last = (m3.net or (#ed + 1)) - 1;                      -- (open country: no ground net here)
        C.clip(dl, { x, my0 }, { x + M, my0 + M }, true);
        for q = 1, last, 2 do
            local a_, b_ = ed[q], ed[q + 1];
            local dh = math.abs((SH[a_] + SH[b_]) / 2 - th);
            local st = 8 - math.floor(math.min(1, dh / 40) * 7 + 0.5);
            DL.L(dl, SX[a_], SY[a_], SX[b_], SY[b_], cols[st], 1);
        end
        dl:PopClipRect();
        local gc = U4(1, 1, 1, 0.10);
        for i = 0, 15 do                                             -- the grid: every 32 map pixels from the 16th
            local gv = (16 + 32 * i) * k;
            DL.L(dl, x + gv, my0 + 16 * k, x + gv, my0 + M - 16 * k, gc, 1);
            DL.L(dl, x + 16 * k, my0 + gv, x + M - 16 * k, my0 + gv, gc, 1);
        end
        local pushed = sized('chat', 12 * sc);
        for i = 0, 14 do                                             -- its letters and numbers on the borders, in YunaUI's font
            local c = (32 + 32 * i) * k;
            local L_, N_ = string.char(65 + i), tostring(i + 1);
            local lw, lh = imgui.CalcTextSize(L_);
            outlined(dl, x + c - lw / 2, my0 + 8 * k - lh / 2, L_, { 0.86, 0.84, 0.92, 0.85 });
            outlined(dl, x + c - lw / 2, my0 + M - 8 * k - lh / 2, L_, { 0.86, 0.84, 0.92, 0.85 });
            local nw = imgui.CalcTextSize(N_);
            outlined(dl, x + 8 * k - nw / 2, my0 + c - lh / 2, N_, { 0.86, 0.84, 0.92, 0.85 });
            outlined(dl, x + M - 8 * k - nw / 2, my0 + c - lh / 2, N_, { 0.86, 0.84, 0.92, 0.85 });
        end
        unsized(pushed);
        local function tomap(wx, wy) local mx, my = YMAP.to_map(wx, wy); return x + mx * k, my0 + my * k; end
        local function inside(sx, sy) return sx > x and sx < x + M and sy > my0 and sy < my0 + M; end
        YMAP.marks(dl, ent, party, zid, me, tomap, sc, inside);
    elseif e and YMAP.tex then
        DL.I(dl, YMAP.tex.ptr, x, my0, x + M, my0 + M, 0, 0, 1, 1, U4(1, 1, 1, 1));
        if YMAP.ltex then DL.I(dl, YMAP.ltex.ptr, x, my0, x + M, my0 + M, 0, 0, 1, 1, YMAP.lcol()); end
        if YMAP.ntex then DL.I(dl, YMAP.ntex.ptr, x, my0, x + M, my0 + M, 0, 0, 1, 1, YMAP.lcol(true)); end
        if YMAP.mtex then DL.I(dl, YMAP.mtex.ptr, x, my0, x + M, my0 + M, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        local gc = U4(1, 1, 1, 0.08);
        for i = 0, 15 do                                             -- the grid: every 32 map pixels from the 16th
            local v = (16 + 32 * i) * k;
            DL.L(dl, x + v, my0 + 16 * k, x + v, my0 + M - 16 * k, gc, 1);
            DL.L(dl, x + 16 * k, my0 + v, x + M - 16 * k, my0 + v, gc, 1);
        end
        local pushed = sized('chat', 12 * sc);
        for i = 0, 14 do                                             -- its letters and numbers, in YunaUI's font
            local c = (32 + 32 * i) * k;
            local L_, N_ = string.char(65 + i), tostring(i + 1);
            local lw, lh = imgui.CalcTextSize(L_);
            outlined(dl, x + c - lw / 2, my0 + 8 * k - lh / 2, L_, { 0.86, 0.84, 0.92, 0.8 });
            local nw = imgui.CalcTextSize(N_);
            outlined(dl, x + 8 * k - nw / 2, my0 + c - lh / 2, N_, { 0.86, 0.84, 0.92, 0.8 });
        end
        unsized(pushed);
        local function tomap(wx, wy) local mx, my = YMAP.to_map(wx, wy); return x + mx * k, my0 + my * k; end
        local function inside(sx, sy) return sx > x and sx < x + M and sy > my0 and sy < my0 + M; end
        YMAP.marks(dl, ent, party, zid, me, tomap, sc, inside);
    end
    do                                                               -- the zone's name, as the minimap's Fade: no box, a soft shade, a hairline
        local name = (YMAP.name and YMAP.name ~= '') and YMAP.name or '?';
        local cl_ = YMAP.cell(ent:GetLocalPositionX(me) or 0, ent:GetLocalPositionY(me) or 0);
        if cl_ then name = name .. '   (' .. cl_ .. ')'; end                -- (your square on the grid)
        local pushed = sized('chat', 18 * sc);
        local tw = tonumber((imgui.CalcTextSize(name))) or 0;
        local th = imgui.GetTextLineHeight();
        local mid = x + M / 2;
        local ty = math.floor(y + (top - th) / 2 - 2 * sc);
        local ft = tex('map_fade.png');
        if ft then
            local gw, gh = tw * 0.85 + 34 * sc, th * 1.3;
            DL.I(dl, ft.ptr, mid - gw, ty + th / 2 - gh, mid + gw, ty + th / 2 + gh, 0, 0, 1, 1, U4(1, 1, 1, 1));
        end
        outlined(dl, math.floor(mid - tw / 2), ty, name, { 0.98, 0.97, 1.0, 1 });
        local lc = YMAP.linecol();
        local uw, ly_ = tw / 2 + 30 * sc, ty + th + 4 * sc;
        local c1, c0 = U4(lc[1], lc[2], lc[3], 0.85), U4(lc[1], lc[2], lc[3], 0);
        pcall(function() DL.RFM(dl, mid - uw, ly_, mid, ly_ + 1, c0, c1, c1, c0); end);
        pcall(function() DL.RFM(dl, mid, ly_, mid + uw, ly_ + 1, c1, c0, c0, c1); end);
        unsized(pushed);
    end
    local bx = x + M - 26 * sc;                                      -- X to close it (quiet until the mouse is on it)
    imgui.SetCursorScreenPos({ bx, y + 4 * sc });
    if imgui.InvisibleButton('##yui_bigmap_x', { 22 * sc, 22 * sc }) then YMAP.big = false; end
    local hov = imgui.IsItemHovered();
    local xc, yc, rr = bx + 11 * sc, y + 15 * sc, 5 * sc;
    local xcol = u32(hov and { 1, 1, 1, 1 } or { 0.8, 0.78, 0.9, 0.55 });
    DL.L(dl, xc - rr, yc - rr, xc + rr, yc + rr, xcol, 1.6);
    DL.L(dl, xc - rr, yc + rr, xc + rr, yc - rr, xcol, 1.6);
    imgui.SetCursorScreenPos({ x, y });
    imgui.Dummy({ M + 8, M + top + 8 });
    end_plain(kx, ky);
end
