-- omnitimers.lua : recasts and your pet
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, JP, cfg, C, U4, DL, sized, unsized, tex, image, plain_window, end_plain,
    text, frac, glow_bar, bar_fx_for, bar_overlay, lagged, buff_name, enemies, target_index, outlined, first_place = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)

----------------------------------------------------------------------------------------------------
-- The YunaUI window (YunaGearOpt's style): what to show, and shortcuts to the three addons
----------------------------------------------------------------------------------------------------

-- The tabs under the title: each shows one group of settings
----------------------------------------------------------------------------------------------------
-- Cooldowns (TIMERS tab): your job ability and spell recasts, read from the game's recast memory the same way the
-- Timers addon does (the game counts them in 1/60 s; the first value seen is taken as the full length). Shortest at
-- the top: the name, the time left, and a bar that drains. A short READY flash when one comes back.
----------------------------------------------------------------------------------------------------
local TIMERS = { abils = {}, spells = {}, ready = {}, at = 0, snap = 0, preview = false };
TIMERS.SP1 = { 'Mighty Strikes', 'Hundred Fists', 'Benediction', 'Manafont', 'Chainspell', 'Perfect Dodge', 'Invincible',
    'Blood Weapon', 'Familiar', 'Soul Voice', 'Eagle Eye Shot', 'Meikyo Shisui', 'Mijin Gakure', 'Spirit Surge', 'Astral Flow',
    'Azure Lore', 'Wild Card', 'Overdrive', 'Trance', 'Tabula Rasa', 'Bolster', 'Elemental Sforzo' };
TIMERS.SP2 = { 'Brazen Rush', 'Inner Strength', 'Asylum', 'Subtle Sorcery', 'Stymie', 'Larceny', 'Intervene', 'Soul Enslavement',
    'Unleash', 'Clarion Call', 'Overkill', 'Yaegasumi', 'Mikage', 'Fly High', 'Astral Conduit', 'Unbridled Wisdom', 'Cutting Cards',
    'Heady Artifice', 'Grand Pas', 'Caper Emissarius', 'Widened Compass', 'Odyllic Subterfuge' };
TIMERS.NAMES = { [12] = 'Cascade', [231] = 'Stratagems', [242] = 'Jigs' };
TIMERS.SKIP = { [10] = true, [218] = true };
TIMERS.FAKE = { { 'Meikyo Shisui', 3600, 'sp' }, { 'Hasso', 60, 'ja' }, { 'Meditate', 180, 'ja' }, { 'Berserk', 300, 'ja' },
    { 'Warcry', 300, 'ja' }, { 'Cure IV', 12, 'ma' } };
function TIMERS.abil_name(id, job)
    if id == 0 then return TIMERS.SP1[job] or '(One hour)'; end
    if id == 254 then return TIMERS.SP2[job] or '(Second one hour)'; end
    if TIMERS.NAMES[id] then return TIMERS.NAMES[id]; end
    local r = AshitaCore:GetResourceManager():GetAbilityByTimerId(id);
    return (r and r.Name and r.Name[1]) or '(Ability)';
end
-- the seconds your gear / merits take off an ability's recast (Ready and Quick Draw need it to count charges)
function TIMERS.reduction(recast_id)
    local v = 0;
    pcall(function()
        local base = ashita.memory.read_uint32(AshitaCore:GetPointerManager():Get('recast.abilities'));
        for i = 1, 32 do
            if ashita.memory.read_uint8(base + i * 8 + 3) == recast_id then v = ashita.memory.read_int16(base + i * 8 + 4); return; end
        end
    end);
    return v;
end
-- charged abilities: the charges you have, and the time to the next one
function TIMERS.charges(name, t, recast_id, secs, n)
    local full = 60 * (secs + TIMERS.reduction(recast_id));
    local one = full / n;
    return string.format('%s [%d]', name, math.max(0, math.floor((full - t) / one))), math.fmod(t, one), one;
end
function TIMERS.strats(t, pl)
    local lvl = (pl:GetMainJob() == 20) and pl:GetMainJobLevel() or pl:GetSubJobLevel();
    local r = (lvl < 30 and 240) or (lvl < 50 and 120) or (lvl < 70 and 80) or (lvl < 90 and 60) or 48;
    return string.format('Stratagems [%d]', math.max(0, math.floor((240 - t / 60) / r))), math.fmod(t, r * 60), r * 60;
end
function TIMERS.scan()
    local mm = AshitaCore:GetMemoryManager();
    local rc, pl = mm:GetRecast(), mm:GetPlayer();
    local job = pl:GetMainJob() or 0;
    local abils, spells = {}, {};
    if cfg.timers_abils ~= false then
        for i = 0, 31 do pcall(function()                           -- (each on its own: one bad read no longer empties the whole list)
            local id, t = rc:GetAbilityTimerId(i), rc:GetAbilityTimer(i);
            if (id ~= 0 or i == 0) and (t or 0) > 0 and not TIMERS.SKIP[id] then
                local name, left, full;
                if id == 0xC3 then name, left, full = TIMERS.charges('Quick Draw', t, 0xC3, 120, 2);
                elseif id == 0x66 then name, left, full = TIMERS.charges('Ready', t, 0x66, 90, 3);
                elseif id == 0xE7 then name, left, full = TIMERS.strats(t, pl);
                else
                    local ok_, n_ = pcall(TIMERS.abil_name, id, job);
                    name, left = (ok_ and n_) or '(Ability)', t;
                end
                local old = TIMERS.abils[id];
                full = full or ((old and old.full >= left) and old.full or left);
                abils[id] = { name = name, left = left, full = full, kind = (id == 0 or id == 254) and 'sp' or 'ja' };
            end
        end); end
    end
    if cfg.timers_spells ~= false then
        for i = 0, 1023 do                                           -- (the game's 1024 spell recasts: 0-1023)
            local ok_, t = pcall(rc.GetSpellTimer, rc, i);
            if ok_ and (tonumber(t) or 0) > 0 then
                local old = TIMERS.spells[i];
                local name = old and old.name;
                if name == nil then
                    pcall(function()
                        local r = AshitaCore:GetResourceManager():GetSpellById(i);
                        name = r and r.Name and r.Name[1];
                    end);
                    name = name or '(Spell)';
                end
                spells[i] = { name = name, left = t, full = (old and old.full >= t) and old.full or t, kind = 'ma' };
            end
        end
    end
    -- the ones that just came back (gone while almost done, not from a job change): READY
    local now = os.clock();
    local gone = (now - TIMERS.snap) * 60;
    for _, pair in ipairs({ { TIMERS.abils, abils }, { TIMERS.spells, spells } }) do
        for k, e in pairs(pair[1]) do
            if pair[2][k] == nil and e.left - gone < 90 then TIMERS.ready[e.name] = { now, e.kind }; end
        end
    end
    TIMERS.abils, TIMERS.spells, TIMERS.snap = abils, spells, now;
end
JP.timers(TIMERS);   -- [JP]
function TIMERS.clock(left)
    local s = math.max(0, math.ceil(left / 60));
    local h, m = math.floor(s / 3600), math.floor(s / 60) % 60;
    if cfg.timers_fmt == 'clock' then return string.format('%02d:%02d:%02d', h, m, s % 60); end
    if h > 0 then return string.format('%d:%02d:%02d', h, m, s % 60); end
    if m > 0 then return string.format('%d:%02d', m, s % 60); end
    return string.format('%ds', s);
end
function TIMERS.colour(kind)
    if kind == 'sp' then return (type(cfg.timers_csp) == 'table') and cfg.timers_csp or { 1.00, 0.45, 0.75 }; end
    if kind == 'ma' then return (type(cfg.timers_cma) == 'table') and cfg.timers_cma or { 0.55, 0.80, 1.00 }; end
    if kind == 'mob' then return (type(cfg.timers_cmob) == 'table') and cfg.timers_cmob or { 1.00, 0.45, 0.45 }; end   -- (a debuff on your target: red, or yours)
    return (type(cfg.timers_cja) == 'table') and cfg.timers_cja or { 1.00, 0.85, 0.45 };
end
function TIMERS.drawmob() return TIMERS.draw(true); end
function TIMERS.draw(mobwin)
    if not cfg.timers then return; end
    local sep = cfg.timers_mob == true and cfg.timers_mob_sep == true;   -- (TIMERS > In their own window: the debuffs moved out, placed anywhere)
    if mobwin and not sep then return; end
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    if pl == nil or (pl:GetMainJob() or 0) == 0 then return; end
    local now = os.clock();
    if now >= TIMERS.at then TIMERS.at = now + 0.25; pcall(TIMERS.scan); end
    local list = {};
    if TIMERS.preview and mobwin then                                -- (the TIMERS tab open: a pretend debuff, to place the window)
        list[#list + 1] = { 'Dia II', (55 - (now % 50)) * 60, 120 * 60, 'mob', nil, 'Target' };
    elseif TIMERS.preview then                                       -- the TIMERS tab is open: pretend ones
        for k, f in ipairs(TIMERS.FAKE) do
            local secs = f[2] * (0.9 - ((now * (f[2] > 600 and 20 or 1) / f[2] + k * 0.17) % 0.85));
            list[#list + 1] = { f[1], math.max(1, secs) * 60, f[2] * 60, f[3] };
        end
    else
        local gone = (now - TIMERS.snap) * 60;                      -- smooth between the looks
        for _, src in ipairs(mobwin and {} or { TIMERS.abils, TIMERS.spells }) do
            for _, e in pairs(src) do
                local left = e.left - gone;
                if left > 0 then list[#list + 1] = { e.name, left, e.full, e.kind }; end
            end
        end
        if cfg.timers_mob == true and (mobwin or not sep) then       -- TIMERS > Debuffs on your target: how long each lasts on it
            pcall(function()
                local idx = target_index();
                if not idx or idx == 0 or idx >= 0x400 then return; end
                local sid = AshitaCore:GetMemoryManager():GetEntity():GetServerId(idx);
                local mn_ = C.mob_name(AshitaCore:GetMemoryManager():GetEntity():GetName(idx)) or '';
                for st, exp in pairs(enemies[sid] or {}) do
                    local left = exp - now;
                    if left > 0 and C.EMINE and C.EMINE[tostring(sid) .. ':' .. tostring(st)] then   -- (only the ones YOU put on it - not its own buffs, not others')
                        local full = (C.EFULL and C.EFULL[tostring(sid) .. ':' .. tostring(st)]) or left;
                        local bn_ = (C.ESRC and C.ESRC[tostring(sid) .. ':' .. tostring(st)]) or buff_name(st);   -- (the spell's name when known: Gravity, Blind)
                        bn_ = (bn_:sub(1, 1):upper()) .. bn_:sub(2);
                        list[#list + 1] = { bn_, left * 60, math.max(left, full) * 60, 'mob', nil, mn_ };   -- (e[6]: the monster it's on)
                    end
                end
            end);
        end
    end
    if not mobwin then
        for name, r in pairs(TIMERS.ready) do
            if cfg.timers_flash ~= false and now - r[1] < 2 then list[#list + 1] = { name, 0, 1, r[2], now - r[1] };
            else TIMERS.ready[name] = nil; end
        end
    end
    if #list == 0 then return; end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] < b[2]; end return a[1] < b[1]; end);
    if C.OB.hud.on('omni_timers') then C.OB.hud.timers(list, TIMERS.clock, mobwin); return; end
    local maxn = math.floor(tonumber(cfg.timers_max) or 10);
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.timers_scale) or 1);
    local w = (tonumber(cfg.timers_w) or 260) * sc;
    local bh = math.max(2, math.floor((tonumber(cfg.timers_h) or 4) * sc));
    local tk_ = math.max(0.6, math.min(2.0, tonumber(cfg.timers_text) or 1));   -- (the words' size)
    if mobwin then                                                   -- (the debuff window: its own size, length, thickness and text)
        sc = (tonumber(cfg.scale) or 1) * math.max(0.6, math.min(2.0, tonumber(cfg.timers_mob_scale) or tonumber(cfg.timers_scale) or 1));
        w = (tonumber(cfg.timers_mob_w) or ((tonumber(cfg.timers_w) or 260) * 1.35)) * sc;
        bh = math.max(2, math.floor((tonumber(cfg.timers_mob_h) or tonumber(cfg.timers_h) or 4) * sc));
        tk_ = math.max(0.6, math.min(2.0, tonumber(cfg.timers_mob_text) or tonumber(cfg.timers_text) or 1));
    end
    local kx_, ky_ = mobwin and 'mobt_x' or 'timer_x', mobwin and 'mobt_y' or 'timer_y';
    if mobwin and not cfg.timers_mob_w then w = w * math.max(1, tk_); end   -- (wider with bigger text, unless you set its length)
    if mobwin then first_place(kx_, ky_, -w / 2 - 420 + w + 30, -420);
    else first_place('timer_x', 'timer_y', -w / 2 - 420, -420); end
    if plain_window(mobwin and 'OmniUI Debuff timers##yui_mobt' or 'OmniUI Timers##yui_timers', kx_, ky_) then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        x, y = x + 8, y + 6;
        local pushed = sized('chat', 15 * sc * tk_);                -- (TIMERS > Text size: the words alone)
        local lh = imgui.GetTextLineHeight();
        local rowh = lh + 3 * sc + bh + 6 * sc;
        local n = math.min(#list, maxn);
        local tc = (type(cfg.timers_tc) == 'table') and cfg.timers_tc or { 1, 1, 1 };
        local fx = 'same';                                           -- (the timers move like the bars)
        if fx == 'same' then fx = nil; end
        for k = 1, n do
            local e = list[k];
            local ry = cfg.timers_up and (y + (maxn - k) * rowh) or (y + (k - 1) * rowh);
            local c = TIMERS.colour(e[4]);
            local by = ry + lh + 3 * sc;
            if e[5] then                                             -- READY: a bright flash that fades
                local a = 1 - e[5] / 2;
                local pulse = 0.6 + 0.4 * math.sin(e[5] * 12);
                DL.RF(dl, x - 6, ry - 2, x + w + 6, by + bh + 3, U4(c[1], c[2], c[3], 0.18 * a * pulse), 4);
                outlined(dl, x, ry, e[1], { tc[1], tc[2], tc[3], a });
                local rs = 'READY';
                outlined(dl, x + w - imgui.CalcTextSize(rs), ry, rs, { c[1], c[2], c[3], a });
                DL.RF(dl, x, by, x + w, by + bh, U4(c[1], c[2], c[3], a * pulse), bh / 2);
            else
                local nm_ = e[1];                                    -- (a long name cut short before its time - never over it)
                local room_ = w - imgui.CalcTextSize(TIMERS.clock(e[2])) - 8 * sc - ((e[6] and e[6] ~= '') and (imgui.CalcTextSize('Abc.') + 14 * sc) or 0);   -- (the spell's name first: the monster's gets what's left)
                if imgui.CalcTextSize(nm_) > room_ then
                    while #nm_ > 2 and imgui.CalcTextSize(nm_ .. '.') > room_ do nm_ = nm_:sub(1, -2); end
                    nm_ = nm_ .. '.';
                end
                outlined(dl, x, ry, nm_, { tc[1], tc[2], tc[3], 1 });
                if e[6] and e[6] ~= '' then                          -- (a debuff on your target: an arrow, then the monster it's on)
                    local ax_ = x + imgui.CalcTextSize(nm_) + 6 * sc;
                    local ay_ = ry + lh * 0.55;
                    local tw_, th_ = 5 * sc, 3.5 * sc;                    -- (a small white triangle, a light black edge - no shaft)
                    local P1, P2, P3 = { ax_ + tw_, ay_ }, { ax_, ay_ - th_ }, { ax_, ay_ + th_ };
                    DL.TF(dl, P1[1] + 1, P1[2], P2[1] - 0.7, P2[2] - 1, P3[1] - 0.7, P3[2] + 1, U4(0, 0, 0, 0.7));
                    local ac_ = (type(cfg.timers_carrow) == 'table') and cfg.timers_carrow or { 1, 1, 1 };
                    DL.TF(dl, P1[1], P1[2], P2[1], P2[2], P3[1], P3[2], U4(ac_[1], ac_[2], ac_[3], 0.95));
                    local mx0_ = ax_ + tw_ + 6 * sc;
                    local room_ = (x + w - imgui.CalcTextSize(TIMERS.clock(e[2])) - 8 * sc) - mx0_;
                    local mn_ = e[6];
                    if imgui.CalcTextSize(mn_) > room_ then
                        while #mn_ > 2 and imgui.CalcTextSize(mn_ .. '.') > room_ do mn_ = mn_:sub(1, -2); end
                        mn_ = mn_ .. '.';
                    end
                    local mc_ = (type(cfg.timers_cmn) == 'table') and cfg.timers_cmn or { 0.92, 0.88, 0.96 };
                    outlined(dl, mx0_, ry, mn_, { mc_[1], mc_[2], mc_[3], 1 });
                end
                local ts = TIMERS.clock(e[2]);
                local soon = e[2] < 600 and (0.75 + 0.25 * math.sin(now * 8)) or 1;   -- the last 10 s blink softly
                outlined(dl, x + w - imgui.CalcTextSize(ts), ry, ts, { c[1], c[2], c[3], soon });
                glow_bar(dl, x, by, w, bh, e[2] / math.max(1, e[3]), nil, { c[1], c[2], c[3] },
                    { c[1] * 0.75, c[2] * 0.75, c[3] * 0.75 }, 3.3 + k, fx);
            end
        end
        unsized(pushed);
        imgui.Dummy({ w + 16, (cfg.timers_up and maxn or n) * rowh + 10 });
        end_plain(kx_, ky_);
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end

----------------------------------------------------------------------------------------------------
-- Pet bar (BARS tab > PET): your avatar / wyvern / automaton / beast as YunaUI draws things: the name and HP% over a
-- thin bar, MP when it has some, TP, its job's ability timers (Blood Pact: Rage READY...), and what it's fighting.
-- Data as XIUI reads it: the pet is your entity's pet index; MP and TP from the player; the pet's target from the
-- pet sync packet (0x068) and from the pet's own actions (0x028).
----------------------------------------------------------------------------------------------------
local PET = { target = nil, tidx = nil, full = {}, preview = false };
-- per job (main or sub): the ability timers worth seeing while the pet is out
PET.ABILS = {
    [15] = { { 173, 'Blood Pact: Rage' }, { 174, 'Blood Pact: Ward' } },        -- SMN
    [9]  = { { 102, 'Ready' }, { 103, 'Reward' } },                             -- BST
    [14] = { { 162, 'Spirit Link' }, { 164, 'Deep Breathing' } },               -- DRG
    [18] = { { 206, 'Repair' }, { 207, 'Deploy' } },                            -- PUP
};
function PET.sync(e)                                                -- 0x068: the pet's owner and what it's targeting
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0);
    if struct.unpack('I', e.data, 0x08 + 1) ~= me then return; end
    PET.pk = { idx = struct.unpack('H', e.data, 0x0C + 1), hpp = struct.unpack('B', e.data, 0x0E + 1),   -- (the pet's HP / MP % and TP as the server sends them:
               mpp = struct.unpack('B', e.data, 0x0F + 1), tp = struct.unpack('H', e.data, 0x10 + 1) };  --  read from memory they can stay 0 - Dracko's pet showed empty)
    local t = struct.unpack('I', e.data, 0x14 + 1);
    if t and t ~= 0 then PET.target = t; PET.tidx = nil; end
end
function PET.action(e)                                              -- 0x028: the pet hitting something = its target
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local pi = ent:GetPetTargetIndex(me);
    if pi == nil or pi == 0 then return; end
    if struct.unpack('I', e.data, 0x05 + 1) ~= ent:GetServerId(pi) then return; end
    local t = ashita.bits.unpack_be(e.data_raw, 0, 0x96, 0x20);
    if t and t ~= 0 and t ~= ent:GetServerId(pi) then PET.target = t; PET.tidx = nil; end
end
function PET.index_of(sid)                                          -- entity index of a server id (mobs: its low 12 bits)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local i = bit.band(sid, 0xFFF);
    if ent:GetServerId(i) == sid then return i; end
    for k = 0, 2303 do if ent:GetServerId(k) == sid then return k; end end
    return nil;
end
function PET.timers(pl)
    local out = {};
    local rc = AshitaCore:GetMemoryManager():GetRecast();
    for _, job in ipairs({ pl:GetMainJob(), pl:GetSubJob() }) do
        for _, a in ipairs(PET.ABILS[job] or {}) do
            local left = 0;
            for i = 0, 31 do
                if rc:GetAbilityTimerId(i) == a[1] then left = rc:GetAbilityTimer(i) or 0; break; end
            end
            local name = a[2];                                       -- (our names: a timer is shared by many pacts / moves)
            if left > (PET.full[a[1]] or 0) then PET.full[a[1]] = left; end      -- the first value seen is the full length
            if left <= 0 then PET.full[a[1]] = nil; end
            out[#out + 1] = { name, left, PET.full[a[1]] or 1 };
        end
        if #out > 0 then break; end                                  -- (main job's pet first)
    end
    return out;
end
PET.FX_DUR = { fade = 0.45, rise = 0.5, drop = 0.6, fill = 0.7, wipe = 0.5, glitch = 0.45, summon = 0.8, spell = 0.8 };
function PET.draw(dt)
    if cfg.petbar == false then return; end
    local mm = AshitaCore:GetMemoryManager();
    local pl, ent = mm:GetPlayer(), mm:GetEntity();
    if pl == nil or (pl:GetMainJob() or 0) == 0 then return; end
    local now = os.clock();
    local me = mm:GetParty():GetMemberTargetIndex(0);
    local pi = ent:GetPetTargetIndex(me) or 0;
    local d;                                                         -- what's shown
    if pi ~= 0 and (ent:GetName(pi) or '') ~= '' then
        local tp = pl:GetPetTP() or 0;
        if tp < 0 or tp > 3000 then tp = 0; end
        local hp_, mp_ = ent:GetHPPercent(pi) or 0, pl:GetPetMPPercent() or 0;
        local pk = PET.pk;                                           -- (memory gave 0: the server's own numbers for this pet)
        if pk and pk.idx == pi then
            if hp_ <= 0 and (pk.hpp or 0) > 0 then hp_ = pk.hpp; end
            if mp_ <= 0 and (pk.mpp or 0) > 0 then mp_ = pk.mpp; end
            if tp <= 0 and (pk.tp or 0) > 0 and pk.tp <= 3000 then tp = pk.tp; end
        end
        d = { name = ent:GetName(pi), hp = math.min(100, hp_) / 100, mp = math.min(100, mp_) / 100, tp = tp,
            dist = math.sqrt(ent:GetDistance(pi) or 0), timers = (cfg.pet_recasts ~= false) and PET.timers(pl) or {}, idx = pi };
        if PET.pet ~= d.name then PET.pet, PET.target, PET.tidx, PET.full, PET.born = d.name, nil, nil, {}, now; end   -- a new pet: start clean
        PET.last, PET.gone, PET.pv = d, nil, nil;
        if PET.target and cfg.pet_target ~= false then
            PET.tidx = PET.tidx or PET.index_of(PET.target);
            local ti = PET.tidx;
            if ti and ti ~= pi and ent:GetServerId(ti) == PET.target and (ent:GetHPPercent(ti) or 0) > 0 then
                d.tname, d.thp = C.mob_name(ent:GetName(ti)), (ent:GetHPPercent(ti) or 0) / 100;
            else PET.target, PET.tidx = nil, nil; end                -- it died or went away
        end
    elseif PET.preview then                                          -- the BARS tab is open: a pretend Carbuncle
        if not PET.pv then PET.pv, PET.born = true, now; end
        d = { name = 'Carbuncle', hp = 1, mp = 0.8, tp = 450, dist = 8.5, idx = -1,
            timers = { { 'Blood Pact: Rage', 0, 1 }, { 'Blood Pact: Ward', 60 * (1 + (now % 60)), 3660 } }, tname = 'Goblin Mugger', thp = 0.72 };
    elseif PET.last and cfg.pet_anim ~= false then                    -- it just went: the last look fades away
        PET.gone = PET.gone or now;
        if now - PET.gone > 0.4 then PET.last, PET.gone, PET.pet, PET.pv = nil, nil, nil, nil; return; end
        d = PET.last;
    else
        PET.pet, PET.pv = nil, nil;
        return;
    end
    if C.OB.hud.on('omni_pet') then if not PET.gone then C.OB.hud.pet(d, TIMERS.clock); end return; end
    local fx = 'wipe';                                               -- (the pop-in: Wipe, the cleanest; the others are kept in the code)
    if cfg.pet_anim == false then fx = 'none'; end
    local appear = (fx == 'none') and 1 or math.max(0, math.min(1, (now - (PET.born or 0)) / (PET.FX_DUR[fx] or 0.5)));
    local ease = 1 - (1 - appear) ^ 3;
    local out = PET.gone and math.max(0, 1 - (now - PET.gone) / 0.4) or 1;   -- fading away when it's dismissed
    local alpha, yoff, xoff, grow = ease, 0, 0, 1;
    if fx == 'rise' then yoff = (1 - ease) * 16;
    elseif fx == 'drop' then                                         -- falls in and settles with a tiny bounce
        local b = appear - 1;
        yoff = -(1 - (1 + 2.7 * b * b * b + 1.7 * b * b)) * 28;
        alpha = math.min(1, appear * 2.5);
    elseif fx == 'fill' then grow = ease; alpha = math.min(1, appear * 3);   -- the bars fill up from empty
    elseif fx == 'wipe' then alpha = 1;
    elseif fx == 'glitch' then                                       -- flickers and jitters in
        if appear < 1 then
            local r = frac(math.sin(math.floor(now * 30) * 12.9898) * 43758.5453);
            alpha = (r > 0.35 or appear > 0.8) and (0.4 + 0.6 * appear) or 0.08;
            xoff = (r - 0.5) * 12 * (1 - appear);
        end
    elseif fx == 'summon' or fx == 'spell' then alpha = math.max(0, math.min(1, (appear - 0.25) / 0.6)); end
    alpha = alpha * out;
    local sc = (tonumber(cfg.scale) or 1) * (tonumber(cfg.pet_scale) or 1);
    local w = (tonumber(cfg.pet_w) or 260) * sc;
    local bh = math.max(3, math.floor(4 * sc));
    first_place('pet_x', 'pet_y', 200, -420);
    if plain_window('OmniUI Pet##yui_pet', 'pet_x', 'pet_y') then
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetCursorScreenPos();
        local y_top = y;
        x, y = x + 6 + xoff * sc, y + 4 + yoff * sc;
        imgui.PushStyleVar(ImGuiStyleVar_Alpha, math.max(0.01, alpha));
        local clipped = false;
        if fx == 'wipe' and appear < 1 then                          -- revealed left to right
            clipped = pcall(function() C.clip(dl, { x - 8, y_top - 4 }, { x - 8 + (w + 24 * sc) * ease, y_top + 2000 }, true); end);
        end
        local nh, cy, p2, sh;
        do local pushed = sized('semi', 16 * sc);
        local nw;
        nw, nh = imgui.CalcTextSize(d.name);
        text(dl, x, y, d.name, { 1, 1, 1, 1 });
        local pct = string.format('%d%%', math.floor(d.hp * 100 + 0.5));
        text(dl, x + w - imgui.CalcTextSize(pct), y, pct, { 1, 0.85, 0.92, 1 });
        unsized(pushed);
        p2 = sized('chat', 12 * sc);
        sh = imgui.GetTextLineHeight();
        outlined(dl, x + nw + 8 * sc, y + nh - sh - 1, string.format('%.1f', d.dist), { 0.75, 0.75, 0.85, 0.8 });
        unsized(p2);
        cy = y + nh + 5 * sc;
        glow_bar(dl, x, cy, w, bh, d.hp * grow, lagged('pet' .. d.idx, d.hp, dt), C.hp, C.hp2, 6.1);
        bar_overlay(x, cy, w * math.max(0, math.min(1, d.hp * grow)), bh, bar_fx_for('pet'), 6.1);
        cy = cy + bh + 5 * sc;
        if d.mp > 0 then
            glow_bar(dl, x, cy, w, math.max(2, bh - 1), d.mp * grow, nil, C.mpb1 or C.mp, C.mpb2 or C.mp2, 6.7);
            cy = cy + bh + 4 * sc;
        end
        -- TP, small, gold when it's 1000 or more
        p2 = sized('chat', 13 * sc);
        sh = imgui.GetTextLineHeight();
        local tpc = d.tp >= 1000 and { 1, 0.9, 0.5, 1 } or { 0.85, 0.85, 0.9, 0.85 };
        outlined(dl, x, cy, 'TP ' .. d.tp, tpc);
        cy = cy + sh + 4 * sc; end
        -- its abilities: the name, READY (glowing gold) or the time left, and a thin bar that fills back up
        for k, t in ipairs(d.timers) do
            local ready = t[2] <= 0;
            outlined(dl, x, cy, t[1], ready and { 1, 0.92, 0.6, 1 } or { 0.8, 0.8, 0.88, 0.9 });
            local rs = ready and 'READY' or TIMERS.clock(t[2]);
            local pulse = ready and (0.75 + 0.25 * math.sin(now * 4 + k)) or 0.8;
            outlined(dl, x + w - imgui.CalcTextSize(rs), cy, rs, ready and { 1, 0.85, 0.45, pulse } or { 0.85, 0.85, 0.9, 0.8 });
            local ty = cy + sh + 2 * sc;
            if ready then
                glow_bar(dl, x, ty, w, 2, grow, nil, { 1.00, 0.95, 0.74 }, { 0.95, 0.76, 0.34 }, 7 + k);
            else
                glow_bar(dl, x, ty, w, 2, (1 - t[2] / math.max(1, t[3])) * grow, nil, { 0.70, 0.74, 0.95 }, { 0.45, 0.50, 0.85 }, 7 + k);
            end
            cy = ty + 2 + 6 * sc;
        end
        -- what it's fighting: a faint line, then the name and HP% over a thin bar in the enemy list's colours
        if d.tname then
            DL.L(dl, x, cy, x + w, cy, U4(1, 1, 1, 0.12), 1);
            cy = cy + 5 * sc;
            outlined(dl, x, cy, '> ' .. d.tname, { 1, 0.8, 0.75, 1 });
            local tp_ = string.format('%d%%', math.floor(d.thp * 100 + 0.5));
            outlined(dl, x + w - imgui.CalcTextSize(tp_), cy, tp_, { 1, 0.75, 0.7, 0.9 });
            cy = cy + sh + 2 * sc;
            glow_bar(dl, x, cy, w, 3, d.thp * grow, nil, { 1.00, 0.62, 0.45 }, { 0.92, 0.22, 0.28 }, 8.8);
            cy = cy + 3 + 4 * sc;
        end
        unsized(p2);
        if clipped then pcall(function() dl:PopClipRect(); end); end
        imgui.PopStyleVar(1);
        if appear < 1 and not PET.gone then                          -- each effect's own flourish, drawn at full strength
            local fade_ = 1 - appear;
            local fg = dl;                                           -- (the ones bigger than the bar go on top: not cut at its edge)
            pcall(function() fg = imgui.GetForegroundDrawList() or dl; end);
            if fx == 'rise' then                                     -- a soft light sweeping across it
                local t = math.max(0, math.min(1, (appear - 0.1) / 0.8));
                local lx = x - 40 * sc + (w + 80 * sc) * t;
                local la = math.sin(t * math.pi) * 0.45;
                pcall(function()
                    DL.RFM(dl, lx - 30 * sc, y - 2, lx, cy, U4(1, 0.85, 1, 0), U4(1, 0.85, 1, la), U4(1, 0.85, 1, la), U4(1, 0.85, 1, 0));
                    DL.RFM(dl, lx, y - 2, lx + 30 * sc, cy, U4(1, 0.85, 1, la), U4(1, 0.85, 1, 0), U4(1, 0.85, 1, 0), U4(1, 0.85, 1, la));
                end);
            elseif fx == 'wipe' then                                 -- the bright edge of the reveal
                local ex = x - 8 + (w + 24 * sc) * ease;
                DL.RF(dl, ex - 10 * sc, y - 4, ex, cy, U4(C.hp2[1], C.hp2[2], C.hp2[3], 0.16 * fade_));
                DL.RF(dl, ex - 2, y - 4, ex, cy, U4(1, 0.9, 1, 0.9 * fade_));
            elseif fx == 'glitch' then                               -- a few pink / blue scan lines
                for q = 1, 3 do
                    local r = frac(math.sin((math.floor(now * 30) + q * 7) * 78.233) * 43758.5453);
                    local ly = y + (cy - y) * r;
                    local col = (q % 2 == 0) and { 0.45, 0.85, 1.0 } or { 0.95, 0.45, 0.06 };
                    DL.RF(dl, x - 4 + (r - 0.5) * 20 * sc, ly, x + w * (0.4 + r * 0.6), ly + 2 * sc, U4(col[1], col[2], col[3], 0.45 * fade_));
                end
            elseif fx == 'summon' then                               -- rings opening out from the pet's name
                local cxr, cyr = x + 10 * sc, y + nh / 2;
                local r = (8 + appear * 70) * sc;
                DL.C(fg, cxr, cyr, r, U4(C.mp2[1], C.mp2[2], C.mp2[3], 0.9 * fade_), 48, 2);
                DL.C(fg, cxr, cyr, r * 0.6, U4(C.hp[1], C.hp[2], C.hp[3], 0.6 * fade_), 40, 1.5);
                DL.CF(fg, cxr, cyr, 10 * sc * fade_, U4(1, 0.9, 1, 0.8 * fade_), 20);
            elseif fx == 'spell' then                                -- the violet magic flash (Magic Spell 9) on the name
                local fk = math.floor((now - (PET.born or now)) * 30);
                if fk < 24 then
                    local rr = 48 * sc;
                    image(fg, tex(string.format('swap_spell9/%02d.png', fk)), x + 12 * sc - rr, y + nh / 2 - rr, x + 12 * sc + rr, y + nh / 2 + rr);
                end
            end
        end
        imgui.Dummy({ w + 12, cy - y_top + 8 });
        end_plain('pet_x', 'pet_y');
    else
        imgui.End(); imgui.PopStyleVar(2);
    end
end
return TIMERS, PET;
