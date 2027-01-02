-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_use.lua : can this ability, weapon skill or spell be used now? By its name, for the lists gamemenus_over.lua draws:
-- its recast, TP, MP, and what stops them all (Amnesia; Silence and Mute).
local U = {};
local E = nil;
local BAGS = { inventor = true, shopbuy = true, shopsell = true, bank = true, trade = true, equip = true, itmstora = true, mnstorag = true, post1 = true,
    delivery = true, bazaar = true, inspect = true };                -- (lists of items: a scroll has its spell's name)
local GROUP = { [199] = 195, [233] = 231, [255] = 102 };             -- (Quick Draw, Stratagems, Ready in the list: what's in them shares this recast)
local PACTS = { [173] = true, [174] = true };                        -- (blood pacts: these cost MP; elsewhere the number means something else)
local known = {};                                                    -- name -> what it is (false: nothing with that name)
local now_at, S = -9, nil;                                           -- (how you are, read ten times a second at most)

function U.init(env) E = env; end
local function what(name)
    if known[name] ~= nil then return known[name]; end
    local w = false;
    local rm = AshitaCore:GetResourceManager();
    local a = rm:GetAbilityByName(name, 0);
    if a ~= nil then
        local id = tonumber(a.Id) or 0;
        if id < 512 then w = { ws = true };
        else
            local t = tonumber(a.RecastTimerId) or 0;
            w = { ja = GROUP[t] or t, tp = tonumber(a.TPCost) or 0, mp = PACTS[t] and tonumber(a.ManaCost) or 0 };
        end
    else
        local s = rm:GetSpellByName(name, 0);
        if s ~= nil then w = { ma = tonumber(s.Index) or 0, mp = tonumber(s.ManaCost) or 0 }; end
    end
    known[name] = w;
    return w;
end
local function state()
    if S and os.clock() - now_at < 0.1 then return S; end
    local mm = AshitaCore:GetMemoryManager();
    local rc, party, buffs = mm:GetRecast(), mm:GetParty(), mm:GetPlayer():GetBuffs();
    local s = { rc = rc, ja = {}, on = {}, tp = tonumber(party:GetMemberTP(0)) or 0, mp = tonumber(party:GetMemberMP(0)) or 0 };
    for i = 0, 31 do
        local id = tonumber(rc:GetAbilityTimerId(i)) or 0;
        if id ~= 0 or i == 0 then s.ja[id] = tonumber(rc:GetAbilityTimer(i)) or 0; end
    end
    if buffs ~= nil then for i = 0, 32 do local b = tonumber(buffs[i]); if b and b > 0 and b < 1024 then s.on[b] = true; end end end
    S, now_at = s, os.clock();
    return s;
end
local function price(s, mp)                                          -- (a spell's MP as you are: never more than it costs)
    if s.on[47] or s.on[229] then return 0; end                      -- (Manafont, Manawell)
    if s.on[360] or s.on[361] then return mp * 0.5; end              -- (Penury, Parsimony)
    if s.on[358] or s.on[359] or s.on[401] or s.on[402] then return mp * 0.9; end   -- (Light / Dark Arts, the Addenda)
    return mp;
end
-- A Scholar's spells that need an Addendum (or Tabula Rasa), as the server has it: only the job that gives you the spell counts,
-- so a Red Mage's own Sleep is never locked by a Scholar support job. 401 / 402 Addendum: White / Black, 416 Enlightenment, 377 Tabula Rasa.
local function locked(s, id)
    local sp = vana.gamedata.spells[id];
    local req = sp and tonumber(sp.requirements) or 0;
    local black, white, rasa = bit.band(req, 2) ~= 0, bit.band(req, 4) ~= 0, bit.band(req, 8) ~= 0;
    if not (black or white or rasa) or type(sp.jobs) ~= 'table' then return false; end
    local p = AshitaCore:GetMemoryManager():GetPlayer();
    local shut = false;
    for i = 1, 2 do
        local job = tonumber(i == 1 and p:GetMainJob() or i == 2 and p:GetSubJob()) or 0;
        local lv = tonumber(i == 1 and p:GetMainJobLevel() or i == 2 and p:GetSubJobLevel()) or 0;
        local need = tonumber(sp.jobs[job]);
        if need and need > 0 and lv >= need and (i == 1 or bit.band(req, 1) == 0) then
            local no = rasa and not s.on[377];
            if job == 20 and not s.on[416] then
                if black then no = no or not s.on[402]; elseif white then no = no or not s.on[401]; end
            end
            if not no then return false; end                         -- (one of your jobs can cast it as you are)
            shut = true;
        end
    end
    return shut;
end
-- -> can't it be used now, and the seconds until its recast is over (nil: that isn't why)
function U.cant(window, name)
    if BAGS[window] or window:sub(1, 3) == 'auc' then return false; end
    local w = what(name);
    if not w then return false; end
    local s = state();
    if w.ws then return s.on[16] == true or s.tp < 1000; end
    if w.ma then
        local t = tonumber(s.rc:GetSpellTimer(w.ma)) or 0;
        if t > 0 then return true, t / 60; end
        if s.on[6] == true or s.on[29] == true or s.mp < price(s, w.mp) then return true; end
        local ok, no = pcall(locked, s, w.ma);
        return ok and no == true;
    end
    local t = s.ja[w.ja] or 0;
    if t > 0 then t = E.recast_left(w.ja, t); end                    -- (charges: only when there's none)
    if t > 0 then return true, t / 60; end
    return s.on[16] == true or (w.tp > 0 and s.tp < w.tp and not s.on[376]) or (w.mp > 0 and s.mp < w.mp);   -- (376 Trance: dances are free)
end
-- A scroll, by its name in a list of items (or 'Scroll of ...', as its card has it): do you know its spell, and could you learn it?
-- As the server has it: known already; or your main or support job is high enough now; or a job of yours is, once you change to it.
-- -> 'known' | 'now' | 'later' (your job learns it: job, level it needs, yours) | 'as' (job: not yours now, but that one could) | 'no' (job, level), nil: not a scroll
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' };
local scrolls, told = {}, { at = -9, by = {} };
local function scroll_of(name)                                       -- (-> { spell's number, { job = level } }, false: no scroll)
    local s = scrolls[name];
    if s ~= nil then return s; end
    s = false;
    pcall(function()
        local rm = AshitaCore:GetResourceManager();
        local it = rm:GetItemByName(name, 0);
        local d = it and it.Description and it.Description[1];
        if type(d) ~= 'string' then return; end
        d = d:gsub('%s+', ' ');
        if not d:find('Teaches the ', 1, true) then return; end
        local sp = rm:GetSpellByName(name, 0);
        if not sp then
            local n = d:match('Teaches the %a+ magic (.-)%.') or d:match('Teaches the %a+ (.-)%.');
            sp = n and rm:GetSpellByName(n, 0) or nil;
        end
        if not sp then return; end                                   -- (a die: a roll of a Corsair's, not a spell)
        local id, need = tonumber(sp.Index) or 0, {};
        local ok, row = pcall(function() return vana.gamedata.spells[id]; end);
        if ok and type(row) == 'table' and type(row.jobs) == 'table' then for j, lv in pairs(row.jobs) do if (tonumber(lv) or 0) > 0 and lv <= 99 then need[tonumber(j)] = lv; end end end
        if next(need) == nil then for j = 1, 22 do local lv = tonumber(sp.LevelRequired[j + 1]) or -1; if lv > 0 and lv <= 99 then need[j] = lv; end end end
        if next(need) ~= nil then s = { id, need }; end
    end);
    scrolls[name] = s;
    return s;
end
function U.scroll(name, window)
    if window and (window == 'magic' or window == 'ability' or window == 'mount' or window:find('^m[cg][rc]') or window:find('^mp_') or window:find('^abi')) then return nil; end   -- (your own spells)
    name = tostring(name or ''):gsub('^[Ss]crolls? of ', ''):gsub(' [Ss]chema$', '');
    if #name < 3 then return nil; end
    local s = scroll_of(name);
    if not s then return nil; end
    local now = os.clock();
    if now - told.at > 0.5 or now < told.at then told = { at = now, by = {} }; end   -- (read again twice a second: the one just learned)
    local t = told.by[name];
    if t then return t[1], t[2], t[3], t[4]; end
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local main, sub = tonumber(pl:GetMainJob()) or 0, tonumber(pl:GetSubJob()) or 0;
    local need = s[2];
    if pl:HasSpell(s[1]) then t = { 'known' };
    elseif (need[main] and (tonumber(pl:GetMainJobLevel()) or 0) >= need[main]) or (need[sub] and (tonumber(pl:GetSubJobLevel()) or 0) >= need[sub]) then t = { 'now' };
    else
        local best, gap, can = nil, nil, nil;
        for j = 1, 22 do
            if need[j] then
                local lv = j == main and tonumber(pl:GetMainJobLevel()) or tonumber(pl:GetJobLevel(j)) or 0;
                if lv >= need[j] then can = can or j; end
                local g = need[j] - lv - (j == main and 100 or 0);   -- (your own job's level first, then the nearest)
                if not gap or g < gap then best, gap = j, g; end
            end
        end
        local yours = need[main] and main or need[sub] and sub or nil;
        if yours then t = { 'later', JOBS[yours], need[yours], yours == main and tonumber(pl:GetMainJobLevel()) or tonumber(pl:GetSubJobLevel()) or 0 };
        elseif can then t = { 'as', JOBS[can], need[can] };
        else t = { 'no', JOBS[best], need[best], best == main and tonumber(pl:GetMainJobLevel()) or tonumber(pl:GetJobLevel(best)) or 0 }; end
    end
    told.by[name] = t;
    return t[1], t[2], t[3], t[4];
end
-- Choosing gear (the Equipment window is up): can your job and level wear this? -> true: no, false: yes, nil: not a piece of gear
local gear, gear_at, gear_up = {}, -9, false;
function U.wear(window, name)
    if window ~= 'inventor' and window ~= 'itmstora' and window ~= 'mnstorag' then return nil; end
    local now = os.clock();
    if now - gear_at > 0.1 or now < gear_at then
        gear_at = now;
        local ok, w = pcall(vana.gameui.window, 'equip');
        gear_up = ok and w ~= nil and not w.closing;
    end
    if not gear_up then return nil; end
    if gear[name] == nil then
        gear[name] = false;
        local it = AshitaCore:GetResourceManager():GetItemByName(name, 0);
        if it ~= nil and (tonumber(it.Jobs) or 0) > 0 then gear[name] = { tonumber(it.Jobs), tonumber(it.Level) or 0 }; end
    end
    local g = gear[name];
    if not g then return nil; end
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    local job, lv = tonumber(pl:GetMainJob()) or 0, tonumber(pl:GetMainJobLevel()) or 0;
    if job < 1 or lv < 1 then return nil; end
    return lv < g[2] or math.floor(g[1] / 2 ^ job) % 2 == 0;
end
-- The linkpearls you have on: the same name on every one, so which row is which goes by their order in your bag (the list keeps it). With
-- only some of them in sight, those at its top are the last ones, those further down the first. rows, top down -> { row = true }
local SHELLS = { [512] = true, [513] = true, [514] = true, [515] = true };
local ls = { at = -9, by = {} };
function U.shells(window, rows)
    if window == 'bank' or window == 'mnstorag' or window == 'delivery' then return {}; end   -- (another bag: none is on there)
    local any = false;
    for _, r in ipairs(rows) do local n = r.name and r.name.text or ''; if n:find('^Link%a+') or n:find('^Pearlsack') then any = true; end end
    if not any then return {}; end
    local now = os.clock();
    if now - ls.at > 0.3 or now < ls.at then
        ls = { at = now, by = {} };
        local inv = AshitaCore:GetMemoryManager():GetInventory();
        local rm = AshitaCore:GetResourceManager();
        local worn = {};
        for _, slot in ipairs({ 16, 17 }) do
            pcall(function() local i = tonumber(inv:GetEquippedItem(slot).Index) or 0; if i > 0 and i < 256 then worn[i] = true; end end);
        end
        for i = 1, 80 do
            local it = inv:GetContainerItem(0, i);
            local id = it and tonumber(it.Id) or 0;
            if SHELLS[id] then
                local res = rm:GetItemById(id);
                local n = res and res.Name and res.Name[1] or nil;
                if type(n) == 'string' then ls.by[n] = ls.by[n] or {}; table.insert(ls.by[n], worn[i] == true or tonumber(it.Flags) == 19); end
            end
        end
    end
    local out = {};
    for n, list in pairs(ls.by) do
        local seen = {};
        for i, r in ipairs(rows) do if r.name and r.name.text == n then seen[#seen + 1] = i; end end
        if #seen <= #list then
            local from = (#seen < #list and seen[1] == 1) and #list - #seen or 0;
            for j, i in ipairs(seen) do if list[from + j] then out[i] = true; end end
        end
    end
    return out;
end
function U.clock(n) n = math.ceil(n); return n >= 3600 and ('%d:%02d:%02d'):format(math.floor(n / 3600), math.floor(n / 60) % 60, n % 60) or ('%d:%02d'):format(math.floor(n / 60), n % 60); end
return U;
