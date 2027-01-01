-- omnitarget.lua : your target, its skillchains and casts, what it is fighting, and the enemies round you
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, cfg, EDIT, C, u32, U4, DL, sized, tex, image, text, member,
    member_buffs, BUFFS, SPELL_DEBUFF, MSG_ON, MSG_OFF, MSG_DEATH, MSG_SPELLDMG, enemies, DEBUFF_DB, debuff_secs, enemy_add, enemy_off,
    ENGAGED, LASTHIT, is_party_id, index_of, engage, cast_event, FIGHT = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)
-- SCH Immanence, BLU Chain Affinity: the next spell of that player can open or close a skillchain. It shows from the
-- moment the cast starts (the fan waits in rose for it to land, the Magic Burst card comes up at once), so the party
-- can get ready - and burst casts started - before it lands; when it lands the exact window takes over.
FIGHT.READY = { [317] = true, [94] = true };
FIGHT.ready, FIGHT.pre = {}, {};
function FIGHT.early(actor, param, spell, tid, rdy)
    local e = FIGHT.pre[actor];
    if param == 28787 then                                           -- (the cast broke: back to what was there)
        if e and FIGHT.sc[e.tid] == e.st then FIGHT.sc[e.tid] = e.st.prev; end
        FIGHT.pre[actor] = nil;
        return;
    end
    local sk = rdy and FIGHT.SKILLS[4] and FIGHT.SKILLS[4][spell or 0] or nil;
    if sk == nil then return; end
    local ct = 3;
    pcall(function()
        local r = AshitaCore:GetResourceManager():GetSpellById(spell);
        if r then ct = math.max(0.5, (tonumber(r.CastTime) or 12) / 4); end
    end);
    local now, old = os.clock(), FIGHT.sc[tid];
    if old and old.early then old = old.prev; end
    local hit = nil;
    if old and not old.closed and now + ct < old.ts + old.dur then     -- (it lands while the window is open: what it would make)
        for _, p1 in ipairs(old.property or {}) do
            local row = FIGHT.CHAIN[p1];
            if row then for _, p2 in ipairs(sk.skillchain or {}) do if row[p2] then hit = row[p2]; break; end end end
            if hit then break; end
        end
    end
    local st;
    if hit then                                                      -- it closes one: the Magic Burst card now
        local step = (old.step or 1) + 1;
        local level = hit[1];
        if level == 3 and old.property[1] == hit[2] then level = 4; end
        st = { en = sk.en, property = { hit[2] }, ts = now, dur = ct + 8 - step + 3, wait = ct, step = step,
               closed = (level == 4), chain = hit[2], elems = FIGHT.CHAIN[hit[2]] and FIGHT.CHAIN[hit[2]][2] or {} };
    else                                                             -- it opens its own properties
        st = { en = sk.en, property = sk.skillchain or {}, ts = now, dur = ct + 10, wait = ct + 3, step = 1 };
    end
    st.early, st.prev = true, old;
    FIGHT.sc[tid] = st;
    FIGHT.pre[actor] = { tid = tid, st = st };
end
-- A party member's skill on a monster (its first target and action, with the added effect's property if any)
function C.fight_said() return #FIGHT.said > 0 and table.concat(FIGHT.said, ', ') or 'none seen yet'; end
FIGHT.said = {};                                                     -- (the last moves seen, for /omni burst)
function FIGHT.on_skill(actor, kind, param, m, tid, ap, first, am)
    if tid == nil or tid == 0 or not is_party_id(actor) then return; end
    local rdy = FIGHT.ready[actor] ~= nil and os.clock() - FIGHT.ready[actor] < 60;
    if kind == 6 and FIGHT.READY[param] then
        FIGHT.ready[actor] = os.clock();
        if param == 317 then pcall(function() if actor == AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0) then FIGHT.imm = os.clock(); end end); end
        return;
    end
    if kind == 8 then return FIGHT.early(actor, param, first, tid, rdy); end
    local cat = FIGHT.PETMSG[m] and 13 or kind;
    local sk = FIGHT.SKILLS[cat] and FIGHT.SKILLS[cat][bit.band(param or 0, 0xFFFF)] or nil;
    local prop = ap and FIGHT.PROP[bit.band(ap, 0x3F)] or nil;       -- (which skillchain it made: by its animation, or by the message that tells its damage)
    if am and FIGHT.SC[am] and not (prop and FIGHT.CHAIN[prop]) then prop = FIGHT.SC[am][1]; end
    if kind == 3 or kind == 11 or kind == 13 or prop or (kind == 4 and sk) then
        table.insert(FIGHT.said, 1, ('%d/%d msg %d%s%s'):format(kind, bit.band(param or 0, 0xFFFF), m or 0, prop and ' = ' .. prop or '', sk and '' or ' (unknown)')); FIGHT.said[7] = nil;
    end
    if sk == nil then
        if not prop then return; end
        sk = { en = '' };                                            -- (a trust's or another move of no list: the game itself says it made one)
    end
    local now, old = os.clock(), FIGHT.sc[tid];
    local pre = (kind == 4) and FIGHT.pre[actor] or nil;
    if kind == 4 then FIGHT.ready[actor], FIGHT.pre[actor] = nil, nil; end   -- (only a spell that chains uses it up: a Cure in between does not)
    if old and old.early then                                        -- (the early one: the real thing replaces it)
        if pre and FIGHT.sc[tid] == pre.st then FIGHT.sc[tid] = old.prev; end
        old = old.prev;
    end
    if prop and FIGHT.CHAIN[prop] then                               -- it made a skillchain
        local step = ((old and old.step) or 1) + 1;
        local level = FIGHT.CHAIN[prop][1];
        if level == 3 and old and old.property and old.property[1] == prop then level = 4; end
        FIGHT.sc[tid] = { en = sk.en, property = { prop }, ts = now, dur = math.max(3, 11 - step), wait = 3, step = step,   -- (the server: 10 s less 1 per chain, next one after 3)
                          closed = (level == 4), chain = prop, elems = FIGHT.CHAIN[prop][2] };
    elseif (FIGHT.MSG[m] or (kind == 4 and (m == 252 or m == 265))) and (kind ~= 4 or rdy) then                  -- the first step: it opens its own properties (a spell: under Immanence / Chain Affinity)
        FIGHT.sc[tid] = { en = sk.en, property = sk.skillchain or {}, ts = now, dur = 10, wait = 3, step = 1 };   -- (the server: 10 s, a chain from 3 s)
    elseif m == 529 then                                             -- "... is chainbound" (SAM Konzen-ittai, DNC Wild Flourish): opens theirs
        FIGHT.sc[tid] = { en = sk.en, property = sk.skillchain or {}, ts = now, dur = 9, wait = 2, step = 1 };
    end
end
-- Your weapon skills now (from the game: which ones you have), refreshed every few seconds
function FIGHT.mine()
    local now = os.clock();
    if FIGHT.mine_at and now < FIGHT.mine_at then return FIGHT.mine_list or {}; end
    FIGHT.mine_at = now + 3;
    local out = {};
    pcall(function()
        local pl = AshitaCore:GetMemoryManager():GetPlayer();
        for k, v in pairs(FIGHT.SKILLS[3] or {}) do if v and pl:HasWeaponSkill(k) then out[#out + 1] = v; end end
    end);
    pcall(function()                                                 -- (and your pet's: the blood pacts of the avatar out now, a jug pet's Ready moves -
        local pl = AshitaCore:GetMemoryManager():GetPlayer();         --  the server lists only those, by the pet skill's id + 0x200)
        if pl.HasPetCommand == nil then return; end
        for k, v in pairs(FIGHT.SKILLS[13] or {}) do if v and pl:HasPetCommand(k + 0x200) then out[#out + 1] = v; end end
    end);
    FIGHT.mine_list = out;
    return out;
end
-- The one to show: your target's. With no monster targeted (a healer on the party, a <bt> macro): the newest your party has open -> it, whose
function FIGHT.live()
    local now, mob, sid = os.clock(), false, nil;
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local idx, ent = mm:GetTarget():GetTargetIndex(0) or 0, mm:GetEntity();
        if idx ~= 0 then sid = ent:GetServerId(idx); mob = bit.band(ent:GetSpawnFlags(idx) or 0, 0x10) ~= 0; end
    end);
    local function open(s) return s and now >= s.ts and now - s.ts <= s.dur; end
    if sid and open(FIGHT.sc[sid]) then return FIGHT.sc[sid], sid, false; end
    if mob then return nil; end
    local best, bid = nil, nil;
    for id, s in pairs(FIGHT.sc) do
        if not open(s) then if now - s.ts > 30 or now < s.ts then FIGHT.sc[id] = nil; end
        elseif best == nil or s.ts > best.ts then best, bid = s, id; end
    end
    return best, bid, best ~= nil;
end
function FIGHT.show_chain()
    local hud_ = C.OB.hud;
    if not hud_.on('omni_chain') or cfg.fight_info == false then return; end
    local st, id, other = FIGHT.live();
    if not st then return; end
    local who = nil;
    if other then pcall(function() local i = index_of(id); who = i and C.mob_name(AshitaCore:GetMemoryManager():GetEntity():GetName(i)) or nil; end); end
    hud_.chain(st, FIGHT.options(st), FIGHT.PCOL or {}, who);
end
-- What each of your weapon skills would make on what's open now (best first): { name, result, level }
function FIGHT.options(st)
    local res = {};
    local list = FIGHT.mine();
    if FIGHT.imm and os.clock() - FIGHT.imm < 120 and os.clock() >= FIGHT.imm then   -- (a Scholar chaining with Immanence: the spells too, by element)
        list = { unpack(list) };
        for _, s in ipairs(FIGHT.SKILLS.immanence or {}) do list[#list + 1] = { en = (s.en == 'Lightning' and 'Thunder' or s.en) .. ' spell', skillchain = s.skillchain }; end
    end
    for _, ws in ipairs(list) do
        for _, p1 in ipairs(st.property or {}) do
            local row, hit = FIGHT.CHAIN[p1], nil;
            if row then for _, p2 in ipairs(ws.skillchain or {}) do if row[p2] then hit = row[p2]; break; end end end
            if hit then
                local lvl = hit[1];
                if lvl == 3 and p1 == hit[2] then lvl = 4; end
                res[#res + 1] = { ws.en, hit[2], lvl };
                break;
            end
        end
    end
    table.sort(res, function(a, b) if a[3] ~= b[3] then return a[3] > b[3]; end return a[1] < b[1]; end);
    return res;
end
-- The UI's own font (AvantGarde) at px for the fight lines; gives back what to put back afterwards
function FIGHT.font(px)
    local keep = C.FS or 1;
    local pushed = sized('chat', px);
    return { pushed, keep };
end
function FIGHT.card(dl, o, x2, ym, cw, ch, cut, wn, wa, lh, sc, al, pc, best, go, now, i)
    local shape, accent, tint = cfg.fan_shape or 'blade', cfg.fan_accent or 'slash', cfg.fan_tint or 'dark';
    local x1, y1, y2 = x2 - cw, ym - ch / 2, ym + ch / 2;
    local all = ImDrawFlags_RoundCornersAll or ImDrawCornerFlags_All or 15;
    local function poly(pts, col) for k = 2, #pts - 1 do dl:AddTriangleFilled(pts[1], pts[k], pts[k + 1], col); end end
    local function mix(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }; end
    -- the colours of the look
    local base, light, ea = { 0.029, 0.067, 0.127 }, { 0.056, 0.129, 0.246 }, 0.88;
    if tint == 'tinted' then base, light = mix({ 0.029, 0.067, 0.127 }, pc, 0.16), mix({ 0.056, 0.129, 0.246 }, pc, 0.26);
    elseif tint == 'glass' then base, light, ea = { 0.061, 0.141, 0.269 }, { 0.20, 0.18, 0.27 }, 0.55; end
    local edge = (tint == 'tinted') and { pc[1], pc[2], pc[3], 0.65 * al } or ((tint == 'glass') and { 1, 1, 1, 0.30 * al } or { 1, 1, 1, 0.16 * al });
    if go and best then local g = 0.5 + 0.5 * math.sin(now * 6 + i); edge = { 1.0, 0.82, 0.42, (0.40 + 0.45 * g) * al }; end
    -- the shape: its outline, and where the result part starts (a cut, slanted or straight)
    local slant = (shape == 'blade');
    local mir = FIGHT.mir;                                           -- (mirrored: tip on the left, towards a hub on the left)
    local lx = (slant or (mir and shape == 'chevron')) and (x1 + cut) or x1;   -- (where the text starts after the start)
    local sepx = lx + 14 * sc + wn + wa - 4 * sc + ((not slant and shape ~= 'line' and (accent == 'slash' or accent == 'bar')) and 6 * sc or 0) + ((shape == 'pill') and 4 * sc or 0);
    local outline, respart = nil, nil;
    if shape == 'blade' and mir then
        outline = { { x1, ym }, { x1 + cut, y1 }, { x2, y1 }, { x2 - cut, y2 }, { x1 + cut, y2 } };
        respart = { { sepx, y2 }, { sepx + cut, y1 }, { x2, y1 }, { x2 - cut, y2 } };
    elseif shape == 'chevron' and mir then
        outline = { { x1, ym }, { x1 + cut, y1 }, { x2, y1 }, { x2, y2 }, { x1 + cut, y2 } };
        respart = { { sepx, y2 }, { sepx + cut * 0.6, y1 }, { x2, y1 }, { x2, y2 } };
    elseif shape == 'blade' then
        outline = { { x1, y2 }, { x1 + cut, y1 }, { x2 - cut, y1 }, { x2, ym }, { x2 - cut, y2 } };
        respart = { { sepx, y2 }, { sepx + cut, y1 }, { x2 - cut, y1 }, { x2, ym }, { x2 - cut, y2 } };
    elseif shape == 'chevron' then
        outline = { { x1, y1 }, { x2 - cut, y1 }, { x2, ym }, { x2 - cut, y2 }, { x1, y2 } };
        respart = { { sepx, y2 }, { sepx + cut * 0.6, y1 }, { x2 - cut, y1 }, { x2, ym }, { x2 - cut, y2 } };
    end
    if accent == 'glow' and shape ~= 'line' then                    -- a soft glow round it, in its result's colour
        for k = 3, 1, -1 do
            local gpad = k * 2;
            DL.R(dl, x1 - gpad, y1 - gpad, x2 + gpad, y2 + gpad, U4(pc[1], pc[2], pc[3], 0.06 * (4 - k) * al), (shape == 'pill') and (ch / 2 + gpad) or 8, all, 3);
        end
    end
    if outline then
        poly(outline, U4(base[1], base[2], base[3], ea * al));
        poly(respart, U4(light[1], light[2], light[3], ea * al));
        for k = 1, #outline do
            local c = edge;
            if tint == 'omniui' and not (go and best) then             -- the edge flowing pink to violet
                local m = mix({ 0.95, 0.45, 0.06 }, { 1.0, 0.62, 0.18 }, (k - 1) / (#outline - 1));
                c = { m[1], m[2], m[3], 0.75 * al };
            end
            dl:AddLine(outline[k], outline[k % #outline + 1], u32(c), 1);
        end
        dl:AddLine(respart[1], respart[2], U4(1, 1, 1, 0.14 * al), 1);
    elseif shape == 'pill' or shape == 'tab' then
        local rr = (shape == 'pill') and ch / 2 or 6 * sc;
        DL.RF(dl, x1, y1, x2, y2, U4(base[1], base[2], base[3], ea * al), rr);
        pcall(function()                                             -- the result part, a little lighter
            C.clip(dl, { sepx, y1 - 2 }, { x2 + 2, y2 + 2 }, true);
            DL.RF(dl, x1, y1, x2, y2, U4(light[1], light[2], light[3], ea * al), rr);
            dl:PopClipRect();
        end);
        local c = edge;
        if tint == 'omniui' and not (go and best) then c = { 0.80, 0.40, 0.82, 0.75 * al }; end
        DL.R(dl, x1, y1, x2, y2, u32(c), rr, all, 1);
        DL.L(dl, sepx, y1 + 3, sepx, y2 - 3, U4(1, 1, 1, 0.14 * al), 1);
    else                                                             -- line only: a glowing line under the words
        pcall(function()
            DL.RFM(dl, x1, y2 - 2, x2, y2, U4(pc[1], pc[2], pc[3], 0), U4(pc[1], pc[2], pc[3], 0.95 * al), U4(pc[1], pc[2], pc[3], 0.95 * al), U4(pc[1], pc[2], pc[3], 0));
        end);
    end
    -- the accent at its start
    if mir and slant and (accent == 'slash' or accent == 'bar') then   -- (mirrored: the stripe along the slanted end, on the right)
        local w_ = (accent == 'slash') and 4 * sc or 3 * sc;
        poly({ { x2 - 1, y1 + 1 }, { x2 - cut - 1, y2 - 1 }, { x2 - cut - 1 - w_, y2 - 1 }, { x2 - 1 - w_, y1 + 1 } }, U4(pc[1], pc[2], pc[3], al));
    elseif accent == 'slash' and shape ~= 'line' then
        if slant then                                                -- a stripe along the slanted start, inside it
            local w_ = 4 * sc;
            poly({ { x1 + 1, y2 - 1 }, { x1 + cut + 1, y1 + 1 }, { x1 + cut + 1 + w_, y1 + 1 }, { x1 + 1 + w_, y2 - 1 } }, U4(pc[1], pc[2], pc[3], al));
        else
            local sx0 = x1 + 7 * sc;
            DL.L(dl, sx0, y2 - 4, sx0 + cut * 0.6, y1 + 4, U4(pc[1], pc[2], pc[3], al), 2.4 * sc);
        end
    elseif accent == 'bar' and shape ~= 'line' then
        if slant then
            local w_ = 3 * sc;
            poly({ { x1 + 1, y2 - 1 }, { x1 + cut + 1, y1 + 1 }, { x1 + cut + 1 + w_, y1 + 1 }, { x1 + 1 + w_, y2 - 1 } }, U4(pc[1], pc[2], pc[3], al));
        else
            local rr = (shape == 'pill') and 1.5 * sc or 0;
            DL.RF(dl, x1 + 4 * sc, y1 + 4 * sc, x1 + 7 * sc, y2 - 4 * sc, U4(pc[1], pc[2], pc[3], al), rr);
        end
    end
    -- the words
    local ty = ym - lh / 2 - ((shape == 'line') and 2 or 0);
    local tx = lx + 14 * sc;
    if not slant and shape ~= 'line' and (accent == 'slash' or accent == 'bar') then tx = tx + 6 * sc; end   -- (room for the stripe)
    if shape == 'pill' then tx = tx + 4 * sc; end
    text(dl, tx, ty, o[1], { 1, 1, 1, al });
    text(dl, tx + wn, ty, '  >  ', { 0.70, 0.68, 0.80, al });
    text(dl, sepx + ((slant or shape == 'chevron') and cut or 0) + 6 * sc, ty, o[2], { pc[1], pc[2], pc[3], al });
end
-- The YunaUI line (the cards hang from it; the skillchain fan drops down it): violet at the top to ice blue at the
-- bottom, fading in and out at its ends. Crisp: a solid 2 px core on whole pixels, a 1 px halo each side and a fainter
-- pixel past it - no wide soft glow, so it never looks blurred.
function C.vline(dl, lx, y0, y1, sc, a)
    if y1 - y0 < 4 then return; end
    local X = math.floor(lx + 0.5) - 1;                              -- (the core covers pixels X and X + 1)
    local P, V = { 0.68, 0.50, 1.0 }, { 0.55, 0.86, 1.0 };
    local function c(y, al)
        local u = math.max(0, math.min(1, (y - y0) / (y1 - y0)));
        return U4(P[1] + (V[1] - P[1]) * u, P[2] + (V[2] - P[2]) * u, P[3] + (V[3] - P[3]) * u, al * a);
    end
    local f = math.min(30 * sc, (y1 - y0) * 0.20);
    local pieces = { { y0, y0 + f, 0, 1 }, { y0 + f, y1 - f, 1, 1 }, { y1 - f, y1, 1, 0 } };
    for _, pc in ipairs(pieces) do
        local ya, yb, fa, fb = pc[1], pc[2], pc[3], pc[4];
        if yb > ya then
            local function col(x0, x1, al)
                pcall(function()
                    local ct, cb = c(ya, al * fa), c(yb, al * fb);
                    DL.RFM(dl, x0, ya, x1, yb, ct, ct, cb, cb, true);
                end);
            end
            col(X - 2, X - 1, 0.10); col(X + 3, X + 4, 0.10);        -- the faint outer pixels
            col(X - 1, X, 0.32); col(X + 2, X + 3, 0.32);            -- the halo
            col(X, X + 2, 1.0);                                      -- the core
        end
    end
end
-- Edit Mode: the target's name, the skillchain fan and the enemy cast (when they sit with the target bar) can each be
-- dragged on their own. They keep their place as an offset from the target bar, so they still follow it when it moves.
FIGHT.anc = {};
function FIGHT.off(p)
    local k = p;      -- (Hex link keeps its own offsets)
    if k == 'hl_co' then return -106, 1; end                         -- (Hex link's enemy cast: always under the bar's right end - not moved in Edit Mode)
    if p == 'mi' then                                                -- (the monster info: after the name until it's dragged - then its own place by the bar,
        if C.mi_own() then return tonumber(cfg.mi_dx), tonumber(cfg.mi_dy); end   --  the name moving without it, Averey)
        local f_ = C.MIF;
        if f_ then return f_[1], f_[2]; end
        return 0, 0;
    end
    return tonumber(cfg[k .. '_dx']) or 0, tonumber(cfg[k .. '_dy']) or 0;
end
FIGHT.PIECES = { { 'tn', 'Target name' }, { 'mb', 'Magic Burst' }, { 'fo', 'Skillchain fan' }, { 'co', 'Enemy cast' }, { 'mi', 'Monster info' } };
function C.mi_own()                                                  -- (the monster info has a place of its own: dragged away from the name in Edit Mode)
    return (tonumber(cfg.mi_dx) or 0) ~= 0 or (tonumber(cfg.mi_dy) or 0) ~= 0;
end
function FIGHT.edit_pieces()
    return;
end
-- Fan layout "Drop down": from the hub a YunaUI line runs down (the Damage Meter's anchor light: a soft glow, a pink to
-- violet line, a bright core, a white head), and the cards appear one under the other as it passes them, each fading in
-- while it slides out to the left, joined to the line by a short tick and a dot in its result's colour
function FIGHT.drop(dl, opts, n, hx, hy, r, t, cw, ch, cut, wn, wa, lh, sc, go, now)
    local gap = ch + 7 * sc;
    local y0 = hy + r + 3;                                           -- the line starts under the hub
    local total = 8 * sc + n * gap;
    local grow = math.min(1, t / 0.45);
    local len = total * (1 - (1 - grow) ^ 2);
    C.vline(dl, hx, y0, y0 + len, sc, 1);                            -- the line, violet at the top to ice blue at the bottom
    if grow < 1 then DL.CF(dl, hx, y0 + len, 3 * sc, U4(1, 1, 1, 0.95), 12); end   -- its head while it runs
    for i = 1, n do
        local o = opts[i];
        local cy = y0 + 8 * sc + (i - 0.5) * gap;
        local reach = (cy - y0) / math.max(1, total) * 0.45;          -- (when the line gets to it)
        local u = math.max(0, math.min(1, (t - reach) / 0.35));
        local e = 1 - (1 - u) ^ 3;
        local al = u;
        if al > 0.01 then
            local pc = FIGHT.PCOL[o[2]] or { 1, 1, 1 };
            local best = (o[3] >= 3);
            local tip = hx - 14 * sc + 34 * sc * (1 - e);            -- fades in while it slides out to the left
            if FIGHT.mir then tip = hx + 14 * sc - 34 * sc * (1 - e); end   -- (mirrored: out to the right)
            DL.L(dl, hx, cy, FIGHT.mir and (tip - 2) or (tip + 2), cy, U4(pc[1], pc[2], pc[3], 0.7 * al), 1.4 * sc);   -- the tick to the line
            DL.CF(dl, hx, cy, 3.2 * sc, U4(0, 0, 0, 0.6 * al), 12);
            DL.CF(dl, hx, cy, 2.4 * sc, U4(pc[1], pc[2], pc[3], al), 12);
            FIGHT.card(dl, o, FIGHT.mir and (tip + cw) or tip, cy, cw, ch, cut, wn, wa, lh, sc, al, pc, best, go, now, i);
        end
    end
end
-- How big the fan is, for its own window when it's placed anywhere (TARGET > Skillchain fan)
function FIGHT.fan_size(sc) return 420 * sc, 260 * sc; end
-- TARGET > "Show them to place them": while it's on, the fan, the Magic Burst line and the enemy cast show all the time
-- (on a pretend target when you have none), so you can see where they sit
FIGHT.show = false;
FIGHT.drawn = {};                                                    -- where the fan, burst card and cast were last drawn ({ x, y, w, h, time })
-- Magic Burst! ...: the game's own messages for a spell that burst, each with what its number is
local MBURST = { [252] = 'damage', [265] = 'damage', [379] = 'damage', [650] = 'damage', [747] = 'damage',
                 [274] = 'HP drained', [748] = 'HP drained', [749] = 'HP drained', [803] = 'HP drained', [275] = 'MP drained', [750] = 'MP drained', [751] = 'MP drained',
                 [752] = 'TP drained', [753] = 'TP drained' };        -- (a weakening spell's has no number: not shown)
local function read_action(e)
    local data, pos, max = e.data_raw, 40, e.size * 8;
    local function bits(n)
        if pos + n >= max then max = 0; return 0; end
        local v = ashita.bits.unpack_be(data, 0, pos, n);
        pos = pos + n;
        return v;
    end
    local actor = bits(32);                                         -- who acted
    local first = nil;
    local ntargets = bits(6);
    pos = pos + 4;
    local kind = bits(4);
    local param;
    if kind == 8 or kind == 9 then param = bits(16); bits(16); else param = bits(32); end
    if YUI_JP_ACT then pcall(YUI_JP_ACT, actor, kind, param, e); end   -- [JP]
    bits(32);
    if (kind == 6 or kind == 11 or kind == 14 or kind == 15) and C.MOB2HR[param] and not is_party_id(actor) then
        local e = DEBUFF_DB.ja and DEBUFF_DB.ja[param];              -- (a monster's 2-hour - "uses Mighty Strikes": the message names the move,
        if e and e.buffId then enemy_add(actor, e.buffId, e.duration); end   --  not the effect, so it's put on the monster here, icon and timer)
    end
    local mob_on_us, hit_noted = false, false;
    for _ = 1, ntargets do
        local tid = bits(32);
        if not mob_on_us and is_party_id(tid) and not is_party_id(actor) then mob_on_us = true; engage(actor); end
        if not hit_noted and (kind == 1 or kind == 4 or kind == 7 or kind == 11) then  -- its first target: who it hit
            hit_noted = true;
            LASTHIT[actor] = { id = tid, t = os.clock() };
        end
        local nact = bits(4);
        if nact == 0 or max == 0 then break; end
        for _ = 1, nact do
            bits(5); bits(12); bits(7); bits(3);
            local p = bits(17);
            local m = bits(10);
            bits(31);
            if MBURST[m] and C.OB.hud.burst_hit then pcall(C.OB.hud.burst_hit, actor, kind == 4 and param or nil, p, MBURST[m]); end
            local is_first = (first == nil);
            if is_first then first = p; cast_event(actor, kind, param, p); pcall(FIGHT.on_action, actor, kind, param, p, m, tid); end
            local fx_ap, fx_am = nil, nil;
            if bits(1) == 1 then                                    -- an added effect
                local aa = bits(10);                                 -- (its animation: for a skillchain, which one, 1..16)
                local ap, am = bits(17), bits(10);
                if am == 160 or am == 164 then enemy_add(tid, ap); end
                if FIGHT.SCMSG[am] then fx_ap, fx_am = aa, am; end              -- (a skillchain's own message only; its param is the damage)
            end
            if is_first or fx_ap then pcall(FIGHT.on_skill, actor, kind, param, m, tid, fx_ap, first, fx_am); end   -- skillchains (the Chains way)
            if bits(1) == 1 then                                    -- spikes: the one hit has them - a monster's shown even when its cast was missed
                local sa = bits(10); bits(14); bits(10);             --  (cast before you came, or out of range: the server never lists its buffs)
                local sst = C.SPIKES[sa];
                if sst and not is_party_id(tid) and (enemies[tid] == nil or (enemies[tid][sst] or 0) <= os.clock()) then enemy_add(tid, sst, 180); end   -- (seen by its reaction: put on once, its timer left running - each hit reset it)
            end
            if max == 0 then return; end
            if (m == 230 or m == 266) and kind == 4 then pcall(BUFFS.cast_on, actor, tid, p, param); end   -- (a buff you cast landed: PARTY > Buff timers on their card)
            if not is_party_id(tid) then pcall(C.ja_hit, tid, kind, param, m); end
            if C.STEPMSG[m] and not is_party_id(tid) then pcall(C.step_hit, tid, p, m, param, actor); end   -- (TARGET: a Dancer's steps on the monster)
            if MSG_ON[m] then enemy_add(tid, p, debuff_secs(kind, param, p)); pcall(C.esrc, tid, p, kind, param, actor);
            elseif MSG_OFF[m] then enemy_off(tid, p);
            elseif MSG_DEATH[m] then enemies[tid] = nil; FIGHT.sc[tid] = nil;
            elseif kind == 4 and MSG_SPELLDMG[m] and SPELL_DEBUFF[param] then enemy_add(tid, SPELL_DEBUFF[param], debuff_secs(4, param, SPELL_DEBUFF[param])); pcall(C.esrc, tid, SPELL_DEBUFF[param], 4, param, actor); end
        end
    end
end
local function read_message(e)
    local sender = struct.unpack('I4', e.data, 0x04 + 1);
    local target = struct.unpack('I4', e.data, 0x08 + 1);
    local mid = struct.unpack('H', e.data, 0x18 + 1);
    if FIGHT.BREAK[mid] then pcall(FIGHT.broke, sender); end         -- a monster's cast broke (XIUI's cleanest signal)
    local param = struct.unpack('I4', e.data, 0x0C + 1);
    local m = struct.unpack('H', e.data, 0x18 + 1);
    if C.valor_add and C.OB.hud.valor_msg then pcall(function() local v_ = C.OB.hud.valor_msg(m, param, struct.unpack('I4', e.data, 0x10 + 1)); if v_ then C.valor_add(v_); end end); end   -- (Fields and Grounds of Valor: one more down)
    if MSG_OFF[m] then enemy_off(target, param);
    elseif MSG_DEATH[m] then enemies[target] = nil; FIGHT.sc[target] = nil; end
end
function C.locked_on()                                              -- (the camera locked on your target: the game's own flag)
    local ok, v = pcall(function()
        local t = AshitaCore:GetMemoryManager():GetTarget();         -- (GetLockedOnFlags only: asking for GetIsLockedOn, which VanaCore hasn't, logged a warning)
        return bit.band(tonumber(t:GetLockedOnFlags()) or 0, 1) == 1;
    end);
    return ok and v == true;
end
-- What to show under the target bar: your own buffs, a party member's, or the debuffs seen landing on a monster
local function target_buffs(idx)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local sid = ent:GetServerId(idx);
    local p = AshitaCore:GetMemoryManager():GetParty();
    for i = 0, 5 do
        if p:GetMemberIsActive(i) ~= 0 and p:GetMemberServerId(i) == sid then return member_buffs(i); end
    end
    local out, t, now = {}, enemies[sid], os.clock();
    local left = {};                                                -- status -> seconds left (a monster's debuffs)
    if t then
        for status, exp in pairs(t) do
            if exp < now then t[status] = nil; else out[#out + 1] = status; left[status] = exp - now; end
        end
        table.sort(out);
    end
    return out, left;
end

local function target_index()
    local t = AshitaCore:GetMemoryManager():GetTarget();
    if t == nil then return 0; end
    local sub = (t.GetIsSubTargetActive and t:GetIsSubTargetActive() == 1) and t:GetTargetIndex(1) or 0;
    return t:GetTargetIndex(0) or 0, sub;
end
local function party_cursor()
    local main, sub = target_index();
    local slot = nil;
    pcall(function()                                                -- the game's party menu: is a <stpt> / <stal> pick open?
        local ptr = AshitaCore:GetPointerManager():Get('party');
        if ptr == nil or ptr == 0 then return; end
        ptr = ashita.memory.read_uint32(ptr);
        if ptr == nil or ptr == 0 then return; end
        ptr = ashita.memory.read_uint32(ptr);
        if ptr == nil or ptr == 0 then return; end
        if (ashita.memory.read_uint32(ptr + 0x54) or 0) ~= 0 then slot = ashita.memory.read_uint8(ptr + 0x50); end
    end);
    if slot then
        local ti = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(slot);
        if ti and ti ~= 0 then return ti; end
        return -(slot + 1);                                          -- (someone in another zone: their slot, as -(slot + 1); Leader / Kick)
    end
    -- <st> / <stpc> with a target already held (engaged: a Cure while you fight): the cursor is in the first slot and the
    -- held monster in the second; with nothing held the cursor is in the second
    if sub and sub ~= 0 and main ~= 0 then return main; end
    if sub and sub ~= 0 then return sub; end
    return main;
end

----------------------------------------------------------------------------------------------------
-- Target bar: the name over a long thin glowing bar, the HP % at the right
----------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------
-- TARGET > Entrance: a short show when you target something (about half a second): a line of light opens from the
-- middle, the bar opens behind it, then the name fades in. Drawn without moving clip areas (they shake every window on
-- plain Ashita): the bar's own size changes and the light is drawn on top.
----------------------------------------------------------------------------------------------------
FIGHT.fx = { idx = nil, t0 = -10 };
-- How tall something is (for the Hex link line's start and the bar over its head): from where the game puts its target
-- arrow when that can be read (kept for that one); else the game's own name height (C.model_h); else from its
-- hitbox - 1.5 x, never under 2 yalms - else its model's size.
C.TALL = {};
-- a player's height (yalms, to just over the head) by race: Hume m / f, Elvaan m / f, Tarutaru m / f, Mithra, Galka -
-- the target arrow and the banner sit over it
C.TRACE = { [1] = 2.10, [2] = 2.00, [3] = 2.55, [4] = 2.45, [5] = 1.20, [6] = 1.20, [7] = 1.95, [8] = 2.60 };
-- a target's place in the world for the banner: its model's (its feet) - but the game's own position (as /pos) when the
-- model's is far from it: a door or an object has no proper model, its model's place is somewhere else in the zone
function C.tpos(idx, ent)
    local ex, ey, ez = nil, nil, nil;
    pcall(function() ex, ey, ez = ent:GetLocalPositionX(idx), ent:GetLocalPositionY(idx), ent:GetLocalPositionZ(idx); end);
    local ap = ent:GetActorPointer(idx);
    if ap ~= nil and ap ~= 0 then
        local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
        if px and (ex == nil or ((px - ex) ^ 2 + (py - ey) ^ 2 < 9 and math.abs(pz - ez) < 3)) then return px, py, pz, false; end
    end
    return ex, ey, ez, true;                                         -- (true: the game's own point, already part way up the object)
end
function C.tall(idx, ent)
    local okr, race, fl = pcall(function() return ent:GetRace(idx), ent:GetSpawnFlags(idx); end);   -- (a player: its race's height - the model's
    if okr and race and C.TRACE[race] and fl and bit.band(fl, 0x01) ~= 0 then   --  scale makes a Tarutaru far too tall)
        return C.TRACE[race];
    end
    local sid = 0;
    pcall(function() sid = ent:GetServerId(idx) or 0; end);
    local known = C.TALL[sid];
    pcall(function()
        local tg = AshitaCore:GetMemoryManager():GetTarget();
        for slot = 0, 1 do
            if (tg:GetTargetIndex(slot) or 0) == idx then
                local axw, azw, ayw = tg:GetArrowPositionX(slot), tg:GetArrowPositionZ(slot), tg:GetArrowPositionY(slot);
                local ap = ent:GetActorPointer(idx);
                if axw and azw and ayw and ap and ap ~= 0 then
                    local px, py, pz = ashita.memory.read_float(ap + 0x678), ashita.memory.read_float(ap + 0x680), ashita.memory.read_float(ap + 0x67C);
                    local up = pz - azw;                             -- (the game's "up" is minus: the arrow is over the feet by this much)
                    if (axw - px) ^ 2 + (ayw - py) ^ 2 < 25 and up > 0.8 and up < 40 then
                        known = math.max(1.2, up - 0.35);            -- (just under the arrow: the top of the head)
                        C.TALL[sid] = known;
                    end
                end
                return;
            end
        end
    end);
    if known then return known; end
    local hz = C.model_h(idx, ent);                                  -- (the height the game itself puts names at, every monster alike)
    if hz then return hz; end
    local m, hb = C.msize(idx, ent);                                  -- (the hitbox is what the game fills in for monsters: a Giant's is 3,
    if hb and hb > 0.05 and hb < 40 then                             --  its head ~4.5 yalms up; anything small stays at 2)
        local h = math.max(2.0, 1.5 * hb);
        if C.flat(idx, ent) then h = math.min(h, 1.8); end           -- (wide but low: a Pugil's hitbox is 3.2, it's ~1 yalm tall)
        return h;
    end
    return 2.0 * math.max(1, m or 1);
end
-- Families that are wide but low (their hitbox is big, they aren't tall): the bar over them stays low
C.FLAT = { 'pugil', 'jagil', 'crab', 'clipper', 'snipper', 'leech', 'worm', 'scorpion', 'spider', 'beetle', 'crawler', 'uragnite',
           'urchin', 'lizard', 'eft', 'slime', 'ooze', 'rabbit', 'hare', 'funguar', 'mandragora', 'sapling', 'coeurl', 'tiger', 'wolf', 'raptor' };
C.FLATM = {};                                                        -- (a model seen on a flat family's monster: an NM of that family - its own name,
function C.flat(idx, ent)                                            --  Qoofim the Pugil - shares the model, so it's flat too)
    local function named(nm_) for _, f in ipairs(C.FLAT) do if nm_:find(f, 1, true) then return true; end end return false; end
    local nm, mdl = '', 0;
    pcall(function() nm = string.lower(ent:GetName(idx) or ''); mdl = ent:GetLookHair(idx) or 0; end);
    if named(nm) then if mdl > 0 then C.FLATM[mdl] = true; end return true; end
    if mdl <= 0 then return false; end
    if C.FLATM[mdl] == nil then                                      -- (not known yet: any monster around with that model and a flat name)
        C.FLATM[mdl] = false;
        pcall(function()
            for i = 1, 0x3FF do
                if i ~= idx and (ent:GetLookHair(i) or 0) == mdl and named(string.lower(ent:GetName(i) or '')) then C.FLATM[mdl] = true; break; end
            end
        end);
    end
    return C.FLATM[mdl] == true;
end
-- The game's own rule for a name over a head (FFXiMain.dll: the actor's name point, +0xD42B0 - read from memory 2026-10-23):
-- the feet, raised by the model's height (the entity record + 0x204, through the actor + 0x70) x 1.3. The bar's line
-- goes a little under that: the top of the head.
C.NAMEK = 1.3;
function C.model_h(idx, ent)
    local h = nil;
    pcall(function()
        local ap = ent:GetActorPointer(idx);
        if not ap or ap == 0 then return; end
        local ep = ashita.memory.read_uint32(ap + 0x70);
        if not ep or ep == 0 then return; end
        local m = ashita.memory.read_float(ep + 0x204);
        if m and m == m and m > 0.1 and m < 40 then h = m * C.NAMEK * 0.92; end   -- (just under where the name sits)
    end);
    return h;
end
function C.msize(idx, ent)                                           -- (the model's size, from the game's own entity record - VanaCore's
    local m, hb = nil, nil;                                           --  GetModelSize gives -1)
    pcall(function()
        local r = ent:GetRawEntity(idx);
        if r then m, hb = tonumber(r.ModelSize), tonumber(r.ModelHitboxSize); end
    end);
    if m == nil or m <= 0.05 or m > 40 then
        pcall(function() local v = ent:GetModelSize(idx); if v and v > 0.05 and v < 40 then m = v; end end);
    end
    if m and (m <= 0.05 or m > 40) then m = nil; end
    return m, hb;
end
-- TARGET > Entrance: Hex link - a line from the target's head to an icon at the start of the bar, both drawn as the
-- cfg.hl_* settings say. As you target it the line draws itself, the icon turns in and grows while a ripple of its shape
-- runs out, then it locks with a white flash. While you keep the target the icon stays (and its animation plays) and
-- the line stays as cfg.hl_rest says. (ax, ay: the bar's start; the look: the cfg.hl_* settings)
--   path:  elbow (diagonal, then flat into the icon)  straight  step (up, then across)  curve
--   line:  neon (a tube, the glow inside it)  thin  dashed (marching)  double (two parallel lines)  fade (in from the head)
--   icon:  hex2 (a hexagon in a hexagon)  hex  diamond  bracket (lock-on corners)  triangle (pointing at the bar)  none
-- the Banner's pretend weapon skills, for the preview (name, result, level)
FIGHT.PSOPTS = { { 'Savage Blade', 'Light', 3 }, { 'Requiescat', 'Gravitation', 2 }, { 'Red Lotus Blade', 'Liquefaction', 1 } };
-- Hex link's selection mark: a gold crystal prism, a rendered asset (images/prism_gold.png: 16 frames turning, its point
-- 87% down each frame). tx, ty: where its point goes; Z: the frame's size; side: laid down, pointing right
function C.prism(dl, tx, ty, Z, side, a)
    local jc = C.myjobcol and C.myjobcol();
    local t = tex(YUI_TINT_ON and 'prism_white.png' or 'prism_gold.png');   -- (the gold prism: Hex link's; Void red: the white one, in red)
    if t == nil then return; end
    local f = math.floor(os.clock() * 12) % 16;
    local u0, u1 = f / 16, (f + 1) / 16;
    local col = YUI_TINT_ON and U4(1, 0.32, 0.36, a or 1) or u32({ 1, 1, 1, a or 1 });   -- (white, tinted nothing; Void red: red)
    if not side then
        local x0, y0 = tx - Z / 2, ty - Z * 0.87;
        pcall(function() DL.I(dl, t.ptr, x0, y0, x0 + Z, y0 + Z, u0, 0, u1, 1, col); end);
    else                                                             -- (turned a quarter: its point to the right)
        local x0, y0 = tx - Z * 0.87, ty - Z / 2;
        pcall(function()
            dl:AddImageQuad(t.ptr, { x0, y0 }, { x0 + Z, y0 }, { x0 + Z, y0 + Z }, { x0, y0 + Z },
                { u1, 0 }, { u1, 1 }, { u0, 1 }, { u0, 0 }, col);   -- (the frame's foot to the right)
        end);
    end
end
-- TARGET > Friends look different: what the target is - 'mob', 'pc' (a player, or anyone in your party / alliance,
-- trusts too: then its member slot) or 'npc'
function C.tkind(idx, ent, fake)
    if fake then return 'mob'; end
    local sid = ent:GetServerId(idx);
    local p = AshitaCore:GetMemoryManager():GetParty();
    for i = 0, 17 do
        if p:GetMemberIsActive(i) ~= 0 and p:GetMemberServerId(i) == sid and p:GetMemberName(i) == ent:GetName(idx) then return 'pc', i; end
    end
    local ok, fl = pcall(function() return ent:GetSpawnFlags(idx); end);
    if ok and type(fl) == 'number' then
        if bit.band(fl, 0x10) ~= 0 then return 'mob'; end
        if bit.band(fl, 0x01) ~= 0 then return 'pc'; end
    end
    return 'npc';
end
C.is_party_id = is_party_id;                                         -- (for C.claimcol, above)
-- TARGET > Monster info: a monster's level range and how it aggros, from the mobdb addon's zone files (mobdb\data\<zone>.lua,
-- LandSandBoat's data, by Thorny) - read only, nothing copied; without mobdb the target bar is as it was. (Totsuki)
C.MDB = { zone = nil, data = nil };
function C.mobdb_get(idx, name)
    if idx == 0 and EDIT.on then        -- (Edit Mode, the pretend target: a pretend monster, so its icons can be sized)
        return { MinLevel = 74, MaxLevel = 76, Aggro = true, Sight = true, Sound = true };
    end
    local M = C.MDB;
    local zid = 0;
    pcall(function() zid = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0) or 0; end);
    if zid ~= M.zone then
        M.zone, M.data = zid, false;
        local dirs = {};
        pcall(function() dirs[#dirs + 1] = AshitaCore:GetInstallPath() .. 'addons/mobdb/data/'; end);
        dirs[#dirs + 1] = (addon.path:gsub('[\\/]+$', ''):gsub('[\\/]%a+[\\/]omniui$', '')) .. '/ashita/mobdb/data/';
        for _, d in ipairs(dirs) do
            local f = loadfile(d .. tostring(zid) .. '.lua');
            if f then
                local ok, t = pcall(f);
                if ok and type(t) == 'table' then M.data = t; break; end
            end
        end
    end
    local D = M.data;
    if not D then return nil; end
    return (D.Indices and D.Indices[idx]) or (D.Names and D.Names[name]) or nil;
end
function C.mob_icon(dl, kind, x, cy, r, col)                         -- (one of the small aggro icons, centred at x, cy, radius r; returns its width)
    local c, k = U4(col[1], col[2], col[3], col[4] or 1), U4(0, 0, 0, 0.75 * (col[4] or 1));
    local PIC_ = {};                   -- (YunaUI's own pictures: images/mob - eye and sound a look per mode; the rest both)
    local ONE_ = { sight = 'eye_sight3', sound = 'snd_waves3', blood = 'blood_splat3', magic = 'wand_magic3', aggro = 'eyes_aggro', calm = 'eyes_calm', nm = 'crown_nm_red', nm_calm = 'crown_nm_azure' };   -- (an NM: red crown if it attacks, azure if not)
    if PIC_[kind] or ONE_[kind] then
        local t_ = tex(ONE_[kind] and ('mob/' .. ONE_[kind] .. '.png') or ('mob/' .. PIC_[kind] .. '_' .. ('vex') .. '.png'));
        if t_ then
            local q = r * (((kind == 'nm' or kind == 'nm_calm') and 1.18) or (kind == 'sound' and 1.0) or 1.35);   -- (the crown and the sound waves a little smaller)   -- (the crown a little smaller than the other pictures)
            if C.MOBOUT then                                         -- (Hex link, no frame: a black outline round it, readable on any ground)
                local o_ = math.max(0.8, math.min(1.4, r * 0.06));       -- (a fine outline: about a pixel, soft - not a thick black rim)
                for _, d_ in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
                    image(dl, t_, x - q + d_[1] * o_, cy - q + d_[2] * o_, x + q + d_[1] * o_, cy + q + d_[2] * o_, { 0, 0, 0, 0.6 * (col[4] or 1) });
                end
            end
            image(dl, t_, x - q, cy - q, x + q, cy + q, { 1, 1, 1, col[4] or 1 });
            return r * 2.75;
        end
    end
    if kind == 'sight' then                                          -- (an eye)
        local pts = {};
        for q = 0, 16 do local a = math.pi * q / 8; pts[#pts + 1] = { x + math.cos(a) * r * 1.15, cy + math.sin(a) * r * 0.62 }; end
        for q = 1, 16 do dl:AddLine(pts[q], pts[q + 1], k, 3); end
        for q = 1, 16 do dl:AddLine(pts[q], pts[q + 1], c, 1.4); end
        DL.CF(dl, x, cy, r * 0.42, c, 10);
    elseif kind == 'sound' then                                      -- (a speaker and two sound waves)
        local sx = x - r * 0.75;
        local body = { { sx - r * 0.35, cy - r * 0.32 }, { sx, cy - r * 0.32 }, { sx + r * 0.42, cy - r * 0.75 }, { sx + r * 0.42, cy + r * 0.75 }, { sx, cy + r * 0.32 }, { sx - r * 0.35, cy + r * 0.32 } };
        for q = 1, 6 do dl:AddLine(body[q], body[q % 6 + 1], k, 2.6); end
        pcall(function() dl:AddConvexPolyFilled(body, c); end);
        for q = 1, 2 do
            local rr = r * (0.42 + q * 0.38);
            for pass = 1, 2 do
                local pp = {};
                for s = 0, 6 do local a = -0.8 + 1.6 * s / 6; pp[#pp + 1] = { sx + r * 0.3 + math.cos(a) * rr, cy + math.sin(a) * rr }; end
                for s = 1, 6 do dl:AddLine(pp[s], pp[s + 1], pass == 1 and k or c, pass == 1 and 3 or 1.4); end
            end
        end
    elseif kind == 'magic' then                                      -- (a four-point star)
        local p = { { x, cy - r }, { x + r * 0.28, cy - r * 0.28 }, { x + r, cy }, { x + r * 0.28, cy + r * 0.28 }, { x, cy + r }, { x - r * 0.28, cy + r * 0.28 }, { x - r, cy }, { x - r * 0.28, cy - r * 0.28 } };
        pcall(function() dl:AddConvexPolyFilled(p, c); end);
    elseif kind == 'blood' then                                      -- (a drop: notices low HP)
        DL.CF(dl, x, cy + r * 0.25, r * 0.62, c, 12);
        DL.TF(dl, x - r * 0.58, cy + r * 0.05, x + r * 0.58, cy + r * 0.05, x, cy - r, c);
    elseif kind == 'scent' then                                      -- (three rising wisps)
        for q = -1, 1 do
            local px = x + q * r * 0.55;
            DL.L(dl, px, cy + r * 0.8, px + r * 0.18, cy, k, 3); DL.L(dl, px + r * 0.18, cy, px, cy - r * 0.8, k, 3);
            DL.L(dl, px, cy + r * 0.8, px + r * 0.18, cy, c, 1.4); DL.L(dl, px + r * 0.18, cy, px, cy - r * 0.8, c, 1.4);
        end
    elseif kind == 'link' then                                       -- (a chain: links with its kind)
        DL.C(dl, x - r * 0.38, cy, r * 0.5, k, 12, 3); DL.C(dl, x + r * 0.38, cy, r * 0.5, k, 12, 3);
        DL.C(dl, x - r * 0.38, cy, r * 0.5, c, 12, 1.5); DL.C(dl, x + r * 0.38, cy, r * 0.5, c, 12, 1.5);
    elseif kind == 'calm' then                                       -- (not aggressive: a calm dot)
        DL.CF(dl, x, cy, r * 0.5, k, 12); DL.CF(dl, x, cy, r * 0.38, c, 12);
    end
    return r * 2.3;
end
function C.mob_info(dl, x, y, h, idx, name, a, sc, mid)                -- (TARGET > Monster info: its level range and aggro icons in one tag from x, on a line h tall;
    if cfg.mob_info == false then return 0; end                      --  the tag framed in the mode's look - Vex a rounded glass pill, Hex link cut corners and gold)
    local m = C.mobdb_get(idx, name);
    if not m then return 0; end
    ;
    local lo, hi = tonumber(m.MinLevel) or 0, tonumber(m.MaxLevel) or 0;
    local fs = (C.FS or 1) * math.max(0.6, math.min(2.2, math.sqrt(math.max(0.5, math.min(3, tonumber(cfg.mob_icon_scale) or 1.6)) / 1.6)));   -- (the level grows with Monster info icon size, gently)
    local r = math.max(4, h * 0.31) * math.max(0.5, math.min(3, tonumber(cfg.mob_icon_scale) or 1.6));   -- (TARGET > Monster info icon size)
    local hot = { 1.0, 0.40, 0.52, a };   -- (aggressive: warm red - pinker in Vex)
    local icons = {};                                                -- { kind, colour, width }
    local function pic(k) return k ~= 'scent' and k ~= 'link'; end
    if m.Aggro then
        for _, s_ in ipairs({ { 'Sight', 'sight' }, { 'Sound', 'sound' }, { 'Magic', 'magic' }, { 'Blood', 'blood' }, { 'Scent', 'scent' } }) do
            if m[s_[1]] then icons[#icons + 1] = { s_[2], hot, pic(s_[2]) and r * 2.75 or r * 2.3 }; end
        end
    end
    if m.Link then icons[#icons + 1] = { 'link', { 0.80, 0.78, 1.0, a }, r * 2.3 }; end
    -- measured first: the frame round it all
    local ls = (hi > 0) and ((lo > 0 and lo ~= hi) and (lo .. '-' .. hi) or tostring(hi)) or nil;
    imgui.SetWindowFontScale(fs * 0.62);
    local lw, lh = imgui.CalcTextSize('Lv'); lw, lh = tonumber(lw) or 10, tonumber(lh) or 10;
    imgui.SetWindowFontScale(fs * 0.78);
    local vw, vh = 0, lh;
    if ls then vw, vh = imgui.CalcTextSize(ls); vw, vh = tonumber(vw) or 10, tonumber(vh) or 10; end
    imgui.SetWindowFontScale(fs);
    local bw_ = m.Notorious and r * 2.4 or r * 2.75;                -- (the crown is smaller: its slot too)
    local cw_ = bw_ + 3 * sc;                                -- (one badge before the level: an NM's crown, else the face - its colour says if it attacks)   -- (before the level: the crown of a notorious monster, then the eyes - red it attacks, azure it doesn't)
    local tw_ = cw_ + (ls and (lw + 2 * sc + vw) or 0);
    local iw_ = 0;
    for _, ic in ipairs(icons) do iw_ = iw_ + ic[3]; end
    local fh0 = math.max(vh + 8 * sc, r * 2.6);
    local padx = 0;                                                  -- (no frame, both modes - the tag starts right after the distance)
    local gap = (ls and #icons > 0) and 7 * sc or 0;
    local fw = padx + tw_ + gap + iw_ + padx - ((#icons > 0) and r * 0.25 or 0);
    local fh = math.max(vh + 8 * sc, r * 2.6);                     -- (never shorter than the numbers: small icons keep a frame round the level)
    if mid == 'measure' then return fw; end                          -- (just its width: whether it fits on the name's line)
    local y2 = math.floor(y + h - 2 * sc);
    local y1 = y2 - math.floor(fh);                                  --  or the HP % beside it)
    local cy = (y1 + y2) / 2;
    local x1, x2 = math.floor(x + 4 * sc), math.floor(x + 4 * sc + fw);
    local cx_ = x1 + padx;
    C.MIBOX = { x1, y1, x2 - x1, y2 - y1, os.clock() };   -- (Edit Mode: its box, with a grip for Monster info icon size)
    C.MOBOUT = true;                                                 -- (each piece with a black outline: readable on any ground)
    if m.Notorious then C.mob_icon(dl, m.Aggro and 'nm' or 'nm_calm', cx_ + bw_ / 2, cy, r, { 1, 1, 1, a });
    else C.mob_icon(dl, m.Aggro and 'aggro' or 'calm', cx_ + r * 1.375, cy, r, { 1, 1, 1, a }); end
    cx_ = cx_ + cw_;
    if ls then
        local nm_col = m.Notorious and ({ 1.0, 0.86, 0.50 }) or { 0.96, 0.95, 1.0 };
        local ty_ = math.floor(cy - vh / 2 + 0.5);                   -- (the numbers centred in the tag; Lv on their baseline)
        imgui.SetWindowFontScale(fs * 0.62);
        C.outlined(dl, cx_, ty_ + vh * 0.86 - lh, 'Lv', { 0.86, 0.72, 0.92, 0.85 * a });
        imgui.SetWindowFontScale(fs * 0.78);
        C.outlined(dl, cx_ + lw + 2 * sc, ty_, ls, { nm_col[1], nm_col[2], nm_col[3], a });
        imgui.SetWindowFontScale(fs);
        cx_ = cx_ + (tw_ - cw_) + gap;
    end
    for _, ic in ipairs(icons) do
        C.mob_icon(dl, ic[1], cx_ + ic[3] / 2, cy, r, ic[2]);
        cx_ = cx_ + ic[3];
    end
    C.MOBOUT = nil;
    return fw;
end
local function draw_target(dt)
    local hud_ = C.OB.hud;                                  -- (omnihud.lua: OmniUI's own target and skillchain)
    local idx = target_index() or 0;
        local ent, now = AshitaCore:GetMemoryManager():GetEntity(), os.clock();
        local fake = idx == 0;
        if not fake or not EDIT.on then FIGHT.show_chain(); end
        if fake and not EDIT.on then return; end
        local t, sid = nil, 0;
        if fake then
            t = { idx = 0, name = 'Goblin Mugger', hp = 0.65, kind = 'mob', dist = 4.2, buffs = { 134, 13, 4 }, left = { [134] = 58, [13] = 112, [4] = 8 }, aim = true,
                cast = { name = 'Bomb Toss', t0 = now - now % 3, dur = 3, kind = 'tp' }, info = { MinLevel = 34, MaxLevel = 37, Aggro = true, Sight = true, Link = true } };
        else
            local name = C.mob_name(ent:GetName(idx));
            if name == nil or name == '' then return; end
            sid = ent:GetServerId(idx) or 0;
            local tk, tmi = C.tkind(idx, ent, false);
            local bl, left = target_buffs(idx);
            t = { idx = idx, name = name, hp = (ent:GetHPPercent(idx) or 0) / 100, kind = tk, buffs = cfg.buffs ~= false and bl or {}, left = left or {} };
            if tmi then local m = member(tmi); t.job = m and (m.job or 0) > 0 and m.job or nil; end
            local d2 = ent:GetDistance(idx); if type(d2) == 'number' and d2 > 0 then t.dist = math.sqrt(d2); end
            if tk == 'mob' then
                if cfg.mob_info ~= false then pcall(function() t.info = C.mobdb_get(idx, ent:GetName(idx)); end); end
                pcall(function() t.aim = hud_.on_whom(sid); if t.aim == 'me' then t.aim = true; end end);
                local c = FIGHT.casts[sid];
                if c and ((c.broke and now - c.broke > 1.0) or now - c.t0 > c.dur + 2.0) then FIGHT.casts[sid] = nil; c = nil; end
                if c and cfg.fight_info ~= false then
                    local an = nil;
                    if c.tid and c.tid ~= 0 and c.tid ~= sid then pcall(function() local ti = index_of(c.tid); an = ti and ent:GetName(ti) or nil; end); end
                    t.cast = { name = c.name, t0 = c.t0, dur = c.dur, kind = c.kind, broke = c.broke, at = c.at, aim = an };
                end
            end
        end
        if cfg.target then hud_.target(t); end
        if fake then
            if hud_.on('omni_chain') and cfg.fight_info ~= false then hud_.chain({ ts = now - (now % 9), dur = 10, wait = 3, chain = 'Fusion', elems = { 'Fire', 'Light' }, property = {} }, { { 'Upheaval', 'Light', 3 }, { 'Resolution', 'Fragmentation', 2 } }, FIGHT.PCOL or {}); end
        end
        return;
end

----------------------------------------------------------------------------------------------------
-- Target of target: who your target is fighting / targeting (its last attack, spell or skill in the last 30 s, else
-- the one the game says it's looking at; you, if you target yourself). While you pick a sub target (<st>) it shows
-- that instead. Its name and HP over a cool blue bar.
----------------------------------------------------------------------------------------------------
local function tot_index(idx)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    if idx == me then return me; end
    local sid = ent:GetServerId(idx);
    local h = LASTHIT[sid];
    if h and os.clock() - h.t < 30 then
        local ti = index_of(h.id);
        if ti then return ti; end
    end
    local ok, ti = pcall(function() return ent:GetTargetedIndex(idx); end);
    if ok and ti and ti > 0 then return ti; end
    return nil;
end
local function draw_subtarget(dt)
    if not cfg.subtarget then return; end
    local main, sub = target_index();
    local preview = SUBPREVIEW and SUBPREVIEW() or false;
    local idx, tag = nil, 'TARGET';
    if sub and sub ~= 0 then idx, tag = sub, 'SUB';
    elseif main and main ~= 0 then
        local ok, ti = pcall(tot_index, main);
        if ok then idx = ti; end
    end
    if (idx == nil or idx == 0) and not preview then return; end
    if tag ~= 'SUB' and idx == main and not preview then return; end   -- (Hex link: yourself again under yourself - no)
    if tag ~= 'SUB' and not preview and not cfg.target then return; end   -- (TARGET > Show off - the plates and bars over heads in its place: no target of target floating alone)
    if tag ~= 'SUB' and not preview and main and C.plated and C.plated(main) then return; end   -- (BARS > Enemy plates: beside the monster's plate instead)
    if preview and (main == nil or main == 0) and C.mob_plates_on and C.mob_plates_on() then return; end   -- (Preview them with Enemy plates: it's on the plate - not over the Banner)
    local name, hpp = 'Omni', 0.7;
    if idx and idx ~= 0 then
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        name = C.mob_name(ent:GetName(idx));
        if name == nil or name == '' then return; end
        hpp = (ent:GetHPPercent(idx) or 0) / 100;
    end
    C.OB.hud.sub(name, hpp, tag); return;
end
----------------------------------------------------------------------------------------------------
-- Enemy list: the monsters fighting you and your party, each with its name, HP %, a thin red bar and the debuffs seen
-- on it; the one you're targeting is marked. Click one to target it.
----------------------------------------------------------------------------------------------------
local function draw_enemies(dt)
    if not cfg.enemylist then return; end
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local list = {};
    local preview = SUBPREVIEW and SUBPREVIEW() or false;
    pcall(function()                                                 -- (you died: the monsters leave you - the list empties, not kept till the next fight)
        if (AshitaCore:GetMemoryManager():GetParty():GetMemberHP(0) or 1) == 0 then C.empty(ENGAGED); end
    end);
    for idx in pairs(ENGAGED) do
        local ok, valid, nm, hp = pcall(function()
            if idx >= 0x400 or is_party_id(ent:GetServerId(idx)) then return false; end   -- (trusts, pets, players: not enemies)
            local rf = ent:GetRenderFlags0(idx);
            local vis = bit.band(rf, 0x200) == 0x200 and bit.band(rf, 0x4000) == 0;
            return vis and (ent:GetHPPercent(idx) or 0) > 0, C.mob_name(ent:GetName(idx)), ent:GetHPPercent(idx);
        end);
        if ok and valid and nm and nm ~= '' then list[#list + 1] = { idx = idx, name = nm, hp = (hp or 0) / 100 };
        else ENGAGED[idx] = nil; end
    end
    if #list == 0 and preview then
        list = { { idx = -1, name = 'Goblin Smithy', hp = 0.75 }, { idx = -2, name = 'Yagudo Templar', hp = 0.4 }, { idx = -3, name = 'Crab', hp = 0.15 } };
    end
    if #list == 0 then return; end
    table.sort(list, function(a, b) return a.idx < b.idx; end);
    C.OB.hud.enemies(list, { ent = ent, target = (target_index()), debuffs = enemies }); return;
end
return read_action, read_message, target_index, party_cursor, draw_target, tot_index, draw_subtarget, draw_enemies;
