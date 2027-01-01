-- omnichat.lua : the chat window: what goes in it, and how it is drawn
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, JP, cfg, WATCH, save, msg, C, u32, U4, DL, sized, unsized,
    tex, image, text, JOBS, ENGAGED, FIGHT, ALLY, logs, cw, OUTLINE, cat_of, chat_col,
    is_combat, clean, CHANNELS, TAB_OF, unread, chat_seen_new, CHATLOG = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)
-- CHAT > COMBAT FILTERS: battle lines left out by who did them - your party's / trusts' plain hits and misses, and
-- everything players outside your party do. Your own lines and monsters' always stay.
C.CF = { kinds = {}, at = 0 };
function C.actor_kind(name)                                          -- 'me', 'party', 'trust', 'outsider' or 'other' (monsters...)
    local K = C.CF;
    if os.clock() - K.at > 2 then K.kinds, K.at = {}, os.clock(); end
    if K.kinds[name] then return K.kinds[name]; end
    local kind = 'other';
    pcall(function()
        local p = AshitaCore:GetMemoryManager():GetParty();
        for i = 0, 17 do
            if p:GetMemberIsActive(i) ~= 0 and p:GetMemberName(i) == name then
                kind = (i == 0) and 'me' or (((p:GetMemberServerId(i) or 0) >= 0x01000000) and 'trust' or 'party');
                return;
            end
        end
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        for i = 0x400, 0x6FF do                                      -- (players' entities: someone outside the party)
            if ent:GetRawEntity(i) ~= nil and ent:GetName(i) == name then
                if bit.band(ent:GetSpawnFlags(i) or 0, 0x01) ~= 0 then kind = 'outsider'; end
                return;
            end
        end
    end);
    K.kinds[name] = kind;
    return kind;
end
C.CF.ACT = { ' casts ', ' uses ', ' readies ', ' starts casting ', ' hits ', ' misses ', 'critical hit', ' performs ' };
function C.cf_starts(sl)                                             -- (true: this line starts someone's new action)
    for _, w in ipairs(C.CF.ACT) do if sl:find(w, 1, true) then return true; end end
    return false;
end
-- CHAT > COMBAT FILTERS > Buffs wearing off: "X's Haste effect wears off." / "X is no longer paralyzed." for anyone but you
function C.wear_skip(line)
    if cfg.chat_f_wear ~= false then return false; end
    local sl = line:gsub('[\1\2]', '');
    local w = sl:match("^(.-)'s? .- effect wears off%.$") or sl:match('^(.-) is no longer .-%.$');
    return w ~= nil and C.actor_kind(w) ~= 'me';
end
function C.cf_sets()                                                 -- (players near you outside your party, and your party, by name)
    local K = C.CF;
    if K.sets_at and os.clock() - K.sets_at < 2 then return K.outs, K.ins, K.multi; end
    local outs, ins, multi = {}, {}, {};
    pcall(function()
        local p = AshitaCore:GetMemoryManager():GetParty();
        for i = 0, 17 do if p:GetMemberIsActive(i) ~= 0 then ins[p:GetMemberName(i) or ''] = true; end end
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        local me = p:GetMemberTargetIndex(0) or 0;                   -- (your own pet: yours, never someone else's)
        local pi = (me > 0) and ent:GetPetTargetIndex(me) or 0;
        if pi and pi > 0 then ins[ent:GetName(pi) or ''] = true; end
        for i = 0x400, 0x8FF do                                      -- (players, and from 0x700 their pets and trusts)
            if ent:GetRawEntity(i) ~= nil then
                local nm = ent:GetName(i);
                local fl = ent:GetSpawnFlags(i) or 0;
                if nm and nm ~= '' and not ins[nm] and bit.band(fl, 0x10) == 0 and (i >= 0x700 or bit.band(fl, 0x01) ~= 0) then outs[nm] = true; end
            end
        end
    end);
    for nm in pairs(ins) do if nm ~= '' and nm:find('[^%w]') then multi[#multi + 1] = { nm, true }; end end
    for nm in pairs(outs) do if nm:find('[^%w]') then multi[#multi + 1] = { nm, false }; end end
    K.outs, K.ins, K.multi, K.sets_at = outs, ins, multi, os.clock();
    return outs, ins, multi;
end
function C.combat_skip(line)                                         -- (true: this battle line is filtered out)
    local sl = line:gsub('[\1\2]', '');
    local F = C.CF;
    if F.tskip and os.clock() - F.tskip < 0.02 and not C.cf_starts(sl) then return true; end   -- (what a left-out trust action did)
    F.tskip = nil;
    if cfg.chat_f_debuff == false then                               -- (Area debuff lines: one spell on many monsters = its first line only)
        local t, what = sl:match('^(.-) is (.-)%.$');
        if t == nil then t, what = sl:match('^(.-) receives the effect of (.-)%.$'); end
        if t == nil then t = sl:match('^(.-) resists the spell') or sl:match('^(.-) resists the effects of the spell'); what = 'resist'; end
        if t ~= nil and what ~= nil and not what:find('^no longer') and C.actor_kind(t) == 'other' then
            local now = os.clock();
            if F.deb and F.deb.what == what and now - F.deb.t < 0.5 then F.deb.t = now; return true; end
            F.deb = { what = what, t = now };
        end
    end
    if F.skipnext and os.clock() - F.skipnext < 0.25 and sl:find('^.- takes %d+ points? of damage%.$') then F.skipnext = nil; return true; end
    F.skipnext = nil;
    local who = sl:match('^(.-) hits .- for %d+ points? of damage%.$') or sl:match('^(.-) misses .-%.$')
             or sl:match('^(.-) scores a critical hit!$');
    local melee = who ~= nil;
    who = who or sl:gsub('^%[%d+%] ', ''):match('^%[(.-)%]') or sl:match('^([%w%-]+)[ \']');   -- (anything else: its first word, the one who did it - or simplelog's "[Name]")
    if who == nil then return false; end
    local kind = C.actor_kind(who);
    local skip = false;
    if not skip and cfg.chat_f_others == false then                  -- (a player outside your party in it - doing it or having it done - and
        local outs, ins, multi = C.cf_sets();                        --  none of yours: what they do to you or your party still shows)
        local all = (F.whole or sl):gsub('[\1\2]', '');             -- (the whole message: "X casts Fire IV." and its "The Goblin takes
        local out_, in_ = kind == 'outsider', false;                 --  500 points of damage." are one - its second line names no one)
        for w in all:gmatch('%u[%w]*') do
            if ins[w] then in_ = true; elseif outs[w] then out_ = true; end
        end
        for _, m in ipairs(multi or {}) do                           -- (names with a space or brackets: "Shantotto II", "Ayame (UC)")
            if all:find(m[1], 1, true) then if m[2] then in_ = true; else out_ = true; end end
        end
        if out_ and not in_ then skip = true; F.oskip = os.clock();
        elseif not out_ and not in_ and F.oskip and os.clock() - F.oskip < 0.05 and not C.cf_starts(sl) then
            skip = true;                                             -- (a left-out area action's further targets: "The Bat takes 480...")
        elseif C.cf_starts(sl) then F.oskip = nil; end
    end
    if skip and sl:find('critical hit!$') then F.skipnext = os.clock(); end   -- (its damage comes on the next line)
    return skip;
end
-- CHAT > COMBAT LOG - every battle line sorted by who did it (you, your party, alliance, your pet, trusts, others'
-- pets, other players, NPCs, the monsters you're fighting, other monsters) and by what it is (melee, ranged, magic,
-- damage, healing, misses, blocks, parries, dodges, guards, items, abilities, readies, casting, effects): each can be
-- switched off, and each kind can have a colour of its own (CHAT > COMBAT LOG > Colour by kind)
C.CF_WHO = { { 'me', 'You and your pet' }, { 'party', 'Your party' }, { 'alliance', 'Your alliance' }, { 'trust', 'Trusts' },
             { 'monster', 'Monsters' }, { 'npc', 'NPCs' } };          -- (other players: chat_f_others, the smart filter)
C.CF_GROUP = { me = 'me', mypet = 'me', party = 'party', alliance = 'alliance', trust = 'trust', other = 'other', pet = 'other',
               enemy = 'monster', monster = 'monster', npc = 'npc' };
C.CF_WHAT = {
    { 'melee', 'Melee hits', { 1.00, 0.86, 0.70 } }, { 'ranged', 'Ranged', { 0.86, 0.95, 0.66 } },
    { 'magic', 'Magic', { 0.76, 0.70, 1.00 } }, { 'uses', 'Abilities and weapon skills', { 1.00, 0.76, 0.46 } },
    { 'healing', 'Healing', { 0.56, 1.00, 0.70 } }, { 'defence', 'Misses and defences', { 0.70, 0.80, 0.95 } },
    { 'effects', 'Buffs and debuffs', { 0.95, 0.86, 1.00 } }, { 'items', 'Items', { 1.00, 0.90, 0.55 } },
};
C.CF_KIND = { misses = 'defence', blocks = 'defence', parries = 'defence', dodges = 'defence', guards = 'defence' };   -- (into the eight)
C.CF_TYPES = {                                                       -- (what a line is: the first of these it matches)
    { 'readies', ' readies ' }, { 'casting', ' starts casting ' }, { 'items', ' uses an? ' }, { 'items', ' uses %d+ ' },
    { 'ranged', 'ranged attack' }, { 'magic', ' casts ' }, { 'magic', 'Magic Burst' }, { 'magic', 'resists the spell' },
    { 'uses', ' uses ' }, { 'guards', ' guards ' }, { 'blocks', ' blocks ' }, { 'parries', ' parries ' },
    { 'dodges', ' evades' }, { 'dodges', 'shadow' }, { 'dodges', ' dodges' }, { 'dodges', ' anticipates' },
    { 'misses', ' miss' }, { 'healing', ' recovers %d+ [HM]P' }, { 'healing', '[HM]P drained' },
    { 'effects', 'effect of ' }, { 'effects', 'effect wears off' }, { 'effects', ' is no longer ' }, { 'effects', '^.- is %a+%.$' },
    { 'melee', ' hits? ' }, { 'melee', 'critical hit' }, { 'damage', 'points? of damage' },
};
function C.cf_type(sl)
    for _, t in ipairs(C.CF_TYPES) do if sl:find(t[2]) then return t[1]; end end
    return nil;
end
C.CW = { kinds = {}, at = 0 };
function C.cf_who(name)                                              -- (who a name is: one of C.CF_WHO's keys)
    local K = C.CW;
    if os.clock() - K.at > 2 then K.kinds, K.at = {}, os.clock(); end
    if K.kinds[name] then return K.kinds[name]; end
    local kind = 'monster';
    pcall(function()
        local mm = AshitaCore:GetMemoryManager();
        local p = mm:GetParty();
        for i = 0, 17 do
            if p:GetMemberIsActive(i) ~= 0 and p:GetMemberName(i) == name then
                if i == 0 then kind = 'me'; elseif (p:GetMemberServerId(i) or 0) >= 0x01000000 then kind = 'trust';
                elseif i < 6 then kind = 'party'; else kind = 'alliance'; end
                return;
            end
        end
        local ent = mm:GetEntity();
        local me = p:GetMemberTargetIndex(0) or 0;
        local pi = (me > 0) and ent:GetPetTargetIndex(me) or 0;
        if pi and pi > 0 and ent:GetName(pi) == name then kind = 'mypet'; return; end
        for i = 0, 0x8FF do
            if ent:GetRawEntity(i) ~= nil and ent:GetName(i) == name then
                if i >= 0x700 then kind = 'pet';
                elseif i >= 0x400 then kind = 'other';
                elseif bit.band(ent:GetSpawnFlags(i) or 0, 0x10) ~= 0 then kind = ENGAGED[i] and 'enemy' or 'monster';
                else kind = 'npc'; end
                return;
            end
        end
    end);
    K.kinds[name] = kind;
    return kind;
end
-- simplelog's short lines ("[Actor] 57 hit > Target", "[Actor] 652 HP Cure V > Target", "[Actor] Meditate > Actor"): who,
-- and what by the action's name (a spell, an ability or weapon skill, an item); nil when the line isn't one of them
C.SLOG = { hit = 'melee', ['critical hit'] = 'melee', RA = 'ranged', ['critical RA'] = 'ranged', ['RA hit squarely'] = 'ranged',
           ['RA struck true'] = 'ranged', Barrage = 'ranged', missed = 'misses', ['missed RA'] = 'misses', ['dodged by'] = 'dodges',
           ['evaded by'] = 'dodges', ['anticipated by'] = 'dodges', ['absorbed by'] = 'dodges', ['parried by'] = 'parries',
           ['intimidated by'] = 'dodges', ['is paralyzed'] = 'effects', AE = 'melee', counter = 'melee', ['from counter'] = 'melee',
           ['missed counter'] = 'misses', retaliation = 'melee', ['from retaliation'] = 'melee' };
for n in ('Light Darkness Gravitation Fragmentation Distortion Fusion Compression Liquefaction Induration Reverberation ' ..
          'Transfixion Scission Detonation Impaction Radiance Umbra'):gmatch('%a+') do C.SLOG[n] = 'uses'; end   -- (skillchains)
C.SLOG_N = {};                                                       -- (action name -> kind, looked up once)
function C.cf_slog(sl)
    sl = sl:gsub('^%[%d+%] ', '');                                   -- ("[2] [Actor] 540 hit": hits counted together)
    local a, mid = sl:match('^%[(.-)%] (.-) > ');
    if not a then a, mid = sl:match('^(%S+) (.-) > '); if a == 'AOE' then a = nil; end end
    if not mid then return nil, nil; end
    if a then a = a:gsub(' %(.*%)$', ''); end                         -- (a pet's line: "Carbuncle (Yunas)")
    local heal = mid:match('^%d+ [HM]P ') ~= nil;
    local nm = mid:gsub('^%d+ [HMT]P ', ''):gsub('^%d+ ', ''):gsub(' %(.*%)$', '');
    if heal then return a, 'healing'; end
    if C.SLOG[nm] then return a, C.SLOG[nm]; end
    if nm:find('^Magic Burst! ') then return a, 'magic'; end
    if nm:find('^AE: ') then return a, 'melee'; end                  -- (an added effect: TH, Death...)
    nm = nm:gsub('^Bust! ', ''):gsub(' fails$', '');
    if nm == '' or nm:match('^%d+$') then return a, nil; end
    local k = C.SLOG_N[nm];
    if k == nil then
        k = false;
        pcall(function()
            local rm = AshitaCore:GetResourceManager();
            if rm:GetSpellByName(nm, 0) then k = 'magic';
            elseif rm:GetAbilityByName(nm, 0) then k = 'uses';
            elseif rm:GetItemByName(nm, 0) then k = 'items'; end
        end);
        C.SLOG_N[nm] = k;
    end
    return a, k or nil;
end
function C.cf_sort(line)                                             -- (who did it, and what it is)
    local sl = line:gsub('[\1\2]', '');
    if YUI_JP_CF then local ja, jt = YUI_JP_CF(sl); if ja or jt then return ja and C.cf_who(ja) or nil, jt; end end   -- [JP]
    local sa, st = C.cf_slog(sl);                                    -- (simplelog's way of writing them)
    if sa or st then return sa and C.cf_who(sa) or nil, st; end
    local nm = sl:match("^%d+ of (.-)'s shadow") or sl:match('^(.-) hits? ') or sl:match('^(.-) miss') or sl:match('^(.-) casts ')
            or sl:match('^(.-) uses ') or sl:match('^(.-) readies ') or sl:match('^(.-) starts casting ') or sl:match('^(.-) scores ')
            or sl:match('^(.-) recovers ') or sl:match('^(.-) takes? ') or sl:match('^(.-) is ') or sl:match('^(.-) receives ')
            or sl:match('^(.-) gains ') or sl:match('^(.-) blocks ') or sl:match('^(.-) parries ') or sl:match('^(.-) guards ')
            or sl:match('^(.-) evades') or sl:match('^(.-) dodges') or sl:match("^(.-)'s ") or sl:match('^([%w%-]+)');
    if nm then nm = nm:gsub("'s .*$", ''):gsub("'s$", ''):gsub('^[Tt]he ', ''); end   -- ("Yunas's ranged attack" -> Yunas)
    return nm and C.cf_who(nm) or nil, C.cf_type(sl);
end
function C.cf_col(t)                                                 -- (CHAT > COMBAT LOG > Colour by kind: this kind's colour)
    local c = cfg['cf_col_' .. t];
    if type(c) == 'table' and tonumber(c[1]) then return c; end
    for _, w in ipairs(C.CF_WHAT) do if w[1] == t then return w[3]; end end
    return nil;
end
C.ML = {};                                                           -- (the two logs as one, in time order - remade only when either changes)
function C.merge_logs(a, b)
    local M = C.ML;
    if M.a == a[#a] and M.b == b[#b] and M.na == #a and M.nb == #b then return M.out; end
    local out, i, j = {}, 1, 1;
    local function first(x, y)                                       -- (by the clock time; the same second: by when YunaUI had it)
        if (x.ts or 0) ~= (y.ts or 0) then return (x.ts or 0) < (y.ts or 0); end
        return (x.t0 or x.t or 0) <= (y.t0 or y.t or 0);
    end
    while i <= #a or j <= #b do
        if j > #b or (i <= #a and first(a[i], b[j])) then out[#out + 1] = a[i]; i = i + 1;
        else out[#out + 1] = b[j]; j = j + 1; end
    end
    M.a, M.b, M.na, M.nb, M.out = a[#a], b[#b], #a, #b, out;
    return out;
end
C.RL = { n = 0, t = {} };                                            -- (the lines of the last few seconds, by text)
function C.seen_line(line, stamped)                                  -- (true: a time-stamped copy of a line YunaUI just had)
    local R, now = C.RL, os.clock();
    local dup = stamped and R.t[line] ~= nil and now - R.t[line] < 3;
    if R.n > 400 then R.t, R.n = {}, 0; end
    if R.t[line] == nil then R.n = R.n + 1; end
    R.t[line] = now;
    return dup;
end
-- NPC dialogue (a home point, a moogle, any menu NPC): the game sends the same line again each time its menu opens or
-- redraws - its own log hides the copies, so the same line from an NPC within 15 s is left out here too (and any other
-- system line, not talk or battle, sent twice within 3 s)
C.NPCMODE = { [142] = true, [144] = true, [150] = true, [151] = true };
C.NPCSEEN = { n = 0, t = {} };
function C.npc_dup(mode, line, combat)
    local win = C.NPCMODE[mode] and 2.5 or 2;                        -- (short: a menu's copies come within a second or two; a chest
                                                                     --  peered into again, or another with the same words, still shows)
    if combat or (mode >= 1 and mode <= 15) or mode == 213 or mode == 214 then return false; end   -- (talk and battle: never)
    local sl = line:gsub('[\1\2]', '');                              -- (loot: three of the same item from the pool are three lines, each one counts)
    if sl:find(' obtains? ') or sl:find('^You find ') or sl:find('falls to the ground') or sl:find('Obtained') then return false; end
    local R, now = C.NPCSEEN, os.clock();
    local dup = R.t[line] ~= nil and now - R.t[line] < win;
    if R.n > 200 then R.t, R.n = {}, 0; end
    if R.t[line] == nil then R.n = R.n + 1; end
    R.t[line] = now;                                                 -- (copies coming one after another stay hidden; a pause and it shows again)
    return dup;
end
C.ROE_MODE = 300;
C.ROE = { 'Records of Eminence', '^Progress: %d+/%d+', 'sparks of eminence', 'Unity accolades', 'This objective may be repeated',
          'You have completed the following Records', 'cleared to fulfill this objective' };
function C.is_roe(line)
    local sl = line:gsub('[\1\2]', '');
    for _, pat in ipairs(C.ROE) do if sl:find(pat) then return true; end end
    return false;
end
-- A trust's line, "(Koru-Moru) Hoo hoo...": as it comes it's said in the party's mode, as it leaves in another one; both
-- go as party lines (one colour, the Party tab)
C.TRN = {};                                                          -- (name -> is a trust, looked up once)
function C.trust_line(s)
    local nm = s:match('^%(([^%(%)]+)%) %S');
    if not nm then return false; end
    if C.TRN[nm] == nil then
        C.TRN[nm] = false;
        pcall(function()
            if not C.TRK then                                        -- (every trust spell's name, without its (UC) / II / [S], spaces
                local K, rm = {}, AshitaCore:GetResourceManager();   --  and dots: "Shikaree Z" talks as "ShikareeZ", "AAEV" as "ArkEV")
                for i = 896, 1023 do
                    local sp = rm:GetSpellById(i);
                    local sn = sp and sp.Name and sp.Name[1];
                    if sn and #sn > 1 then
                        local k = sn:gsub('%s*%b()', ''):gsub('%s*%b[]', ''):gsub(' II$', ''):gsub('[^%w]', ''):lower():gsub('^aa', 'ark');
                        K[k] = true;
                    end
                end
                C.TRK = K;
            end
            local key = nm:gsub('[^%w]', ''):lower();
            if C.TRK[key] then C.TRN[nm] = true; return; end
            if #key >= 4 then                                        -- (a trust talking by a short name: "Mihli" for Mihli Aliapoh)
                for k in pairs(C.TRK) do
                    if k:sub(1, #key) == key then C.TRN[nm] = true; return; end
                end
            end
        end);
    end
    if not C.TRN[nm] then                                            -- (any other special trust: a trust in your party by that name -
        pcall(function()                                             --  remembered, so its goodbye after it left is a party line too)
            local p = AshitaCore:GetMemoryManager():GetParty();
            for i = 1, 5 do
                if p:GetMemberIsActive(i) ~= 0 and (p:GetMemberServerId(i) or 0) >= 0x01000000 and p:GetMemberName(i) == nm then C.TRN[nm] = true; return; end
            end
        end);
    end
    return C.TRN[nm];
end
function C.valor_add(text, raw)
    local pre = cfg.chat_time and C.ts_text(os.time()) or '';
    CHATLOG.add(logs[1], { text = pre .. text, raw = raw or (text:gsub('[\3-\5]', '')), cat = 'valor', t = os.clock(), t0 = os.clock(), ts = os.time(), mode = 151, tslen = #pre });
    chat_seen_new(151);
    if cw[1].scroll > 0 then cw[1].scroll = cw[1].scroll + 1; end
end
local function chat_add(mode, raw)
    local ok, s = pcall(function()
        local m = raw;
        if mode < 20 or mode > 212 then
            local ok2, p = pcall(function() return AshitaCore:GetChatManager():ParseAutoTranslate(raw, true); end);
            if ok2 and p then m = p; end
        end
        return clean(m);
    end);
    if not ok or s == nil then return; end
    C.CF.whole = s;                                                  -- (CHAT > COMBAT LOG > Other players judges the whole message)
    if mode >= 120 and mode <= 130 then pcall(C.got_chat, s); end   -- (TREASURE POOL > Item popup: "Yunas obtains ...")
    if mode ~= 5 and mode ~= 13 then                                 -- (a trust's goodbye: a party line, like its hello)
        local okt, tr = pcall(C.trust_line, s);
        if okt and tr then mode = 5; end
    end
    local n = (cfg.chat_split and is_combat(mode)) and 2 or 1;
    local log = logs[n];
    for line in (s .. '\n'):gmatch('([^\n\7]*)[\n\7]') do
        line = line:match('^%s*(.-)%s*$');
        if line ~= '' then
            local stamped, l2 = false, line:gsub('^%[%d%d?:%d%d[^%]]-%]%s*', '');   -- (another chat addon's "[12:43:45]": YunaUI
            if l2 ~= line and l2 ~= '' then stamped, line = true, l2; end            --  has its own times; its copy of a line
            if C.seen_line(line, stamped) then goto skip_line; end
            if is_combat(mode) then pcall(FIGHT.readies_name, line); end   -- ("The Golem readies Ice Break.": the name a move's number didn't give)
            if C.npc_dup(mode, line, is_combat(mode)) then goto skip_line; end         -- (an NPC's line sent again by its menu)                  --  YunaUI already has is left out)
            local raw_line = line;
            if mode > 15 and mode ~= 213 and mode ~= 214 and C.OB.hud.valor then   -- (Fields and Grounds of Valor: in All, never lost among the battle)
                local okv_, v_ = pcall(C.OB.hud.valor, raw_line);
                if okv_ and v_ then if v_ ~= '' then C.valor_add(v_, raw_line); end goto skip_line; end
            end
            if C.is_roe(raw_line) then                               -- (Records of Eminence: to their own tab, RoE)
                local pre_ = cfg.chat_time and C.ts_text(os.time()) or '';
                CHATLOG.add(logs[1], { text = pre_ .. line, raw = raw_line, cat = 'roe', t = os.clock(), t0 = os.clock(), ts = os.time(), mode = C.ROE_MODE, tslen = #pre_ });
                chat_seen_new(C.ROE_MODE);
                if cw[1].scroll > 0 then cw[1].scroll = cw[1].scroll + 1; end
                goto skip_line;
            end
            local fd = nil;
            local n_, log_ = n, log;
            if n == 1 and cfg.chat_split then                        -- (the battle's aftermath: to the combat log)
                local oks, sp = pcall(C.battle_spam, mode, raw_line);
                if oks and sp then n_, log_ = 2, logs[2]; end
            end
            local cut_ = false;
            if is_combat(mode) then local okc, r = pcall(C.combat_skip, raw_line); cut_ = okc and r; end   -- (CHAT > COMBAT FILTERS)
            if not cut_ and mode >= 20 then local okw, r = pcall(C.wear_skip, raw_line); cut_ = okw and r; end
            YUI_JP_MODE, YUI_JP_WHOLE = mode, s;   -- [JP]
            local ctype = nil;
            if not cut_ and is_combat(mode) then                     -- (CHAT > COMBAT LOG)
                local okk, who, what = pcall(C.cf_sort, raw_line);
                if okk then
                    who = who and C.CF_GROUP[who] or who;
                    what = what and (C.CF_KIND[what] or what) or nil;
                    if what == 'readies' or what == 'casting' or what == 'damage' then what = nil; end   -- (always shown)
                    ctype = what;
                    if (who and who ~= 'other' and cfg['cf_w_' .. who] == false) or (what and cfg['cf_t_' .. what] == false) then cut_ = true; end
                end
            end
            if cut_ then                                             -- (hidden: still finishes a feed line already showing)
                if is_combat(mode) then pcall(C.feed_take, log_, raw_line, mode, true); end
                goto skip_line;
            end
            if is_combat(mode) then local okf, r = pcall(C.feed_take, log_, raw_line, mode); fd = okf and r or nil; end   -- (CHAT > Combat feed)
            if fd == nil then
                if not is_combat(mode) then pcall(C.chat_pop, mode, raw_line); end   -- (CHAT > Speech bubbles)
                local pre = cfg.chat_time and C.ts_text(os.time()) or '';
                if C.OB.mob then local okh, h_ = pcall(C.OB.mob.hue, line); if okh and h_ then line = h_; end end   -- (/check and spells learned, in colour)
                line = pre .. line;
                local motd_ = false;                                 -- (the message of the day: its linkshell's tab only, not All)
                do                                                   -- (a linkshell's message of the day, at login: "[1]<Shell: Who>", its text, the date -
                    local M_ = C.MOTD;                               --  the game prints it outside the linkshell's own mode: it went only to All)
                    local ls_ = raw_line:match('^%[([12])%]%s*<[^>]*:[^>]*>');
                    motd_ = false;
                    if ls_ then
                        motd_ = true;
                        C.MOTD = { mode = (ls_ == '1') and 6 or 213, n = 4, t = os.clock() };
                        mode = C.MOTD.mode;
                    elseif M_ and M_.n > 0 and os.clock() - M_.t < 3 and not TAB_OF[mode] and not is_combat(mode) then
                        mode = M_.mode;
                        motd_ = true;
                        M_.n = M_.n - 1;
                        if raw_line:match('%(%d%d%d%d, %a+%.? %d+ %d+:%d+:%d+%)') then M_.n = 0; end   -- (its date: the message ends there)
                    end
                end
                local cat_ = cat_of(mode);                            -- (an addon's own message - "[Name] ..." on a channel nobody talks on: Addons)
                if cat_ ~= 'combat' and raw_line:match('^%[[%a][%w%s%._:%-]*%]') then cat_ = raw_line:match('^%[PartyFinder%]') and 'finder' or 'addon'; end   -- (the server's Party Finder: its own colour - the addons' blue was the party's)   -- (any channel: players' lines never start so - a linkshell's is "[1]<Name>")
                CHATLOG.add(log_, { text = line, raw = raw_line, cat = cat_, t = os.clock(), t0 = os.clock(), ts = os.time(), mode = mode, tslen = #pre, ctype = ctype, motd = motd_ or nil });
                if YUI_JP_CFE and is_combat(mode) then pcall(YUI_JP_CFE, log_[#log_]); end   -- [JP]
                if n_ == 1 then chat_seen_new(mode); end
                if n_ == 1 and cfg.chat3 and C.c3_has(log_[#log_]) then   -- (a line for the third chat: its ground darkens a moment;
                    cw[3].last3 = os.clock();                        --  scrolled back, the view stays still)
                    if cw[3].scroll > 0 then cw[3].scroll = cw[3].scroll + 1; end
                end
            end
            if fd ~= 'merged' and cw[n_].scroll > 0 then cw[n_].scroll = cw[n_].scroll + 1; end
        end
        ::skip_line::
    end
end
-- Break a line into pieces that fit the width (kept until the width or the text size changes)
-- How wide a line is, with the auto-translate marks counted as their icons
local function line_w(s)
    if JP.chat_line_width and JP.chat_current() then return JP.chat_line_width(s); end   -- [JP]
    local plain = s:gsub('[\1-\5]', '');
    local _, n = s:gsub('[\1\2]', '');
    return imgui.CalcTextSize(plain) + n * (imgui.GetTextLineHeight() * 0.42 + 2);
end
-- The game's auto-translate icons: a green bracket opening the phrase, a red one closing it
local function at_icon(dl, x, y, lh, open, a)
    local bw = lh * 0.42;
    local col = open and { 0.35, 1.0, 0.45, a } or { 1.0, 0.32, 0.32, a };
    local x1, x2 = x + bw * 0.15, x + bw * 0.85;
    local p = open and { { x2, y + lh * 0.22 }, { x1, y + lh * 0.52 }, { x2, y + lh * 0.82 } }
                    or { { x1, y + lh * 0.22 }, { x2, y + lh * 0.52 }, { x1, y + lh * 0.82 } };
    local oc = U4(0, 0, 0, 0.85 * a);
    dl:AddLine(p[1], p[2], oc, 4); dl:AddLine(p[2], p[3], oc, 4);
    dl:AddLine(p[1], p[2], u32(col), 2); dl:AddLine(p[2], p[3], u32(col), 2);
    return bw + 2;
end
-- One chat line: dark outline round every letter (readable on any ground), its colour, and the auto-translate icons
-- How the letters are edged (CHAT > Letter edge): strong = dark all round (the old look, best on snow), soft = a
-- lighter edge so the letters keep their shape, shadow = only a soft drop shadow (the cleanest, for darker places)
local CHAT_EDGE = {
    outline = { { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }, 0.85 },   -- (a thin black line all round)
    strong = { OUTLINE, 0.9 },
    soft   = { { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 1, 1 } }, 0.75 },
    shadow = { { { 1, 1 }, { 2, 2 } }, 0.55 },
};
-- Words picked out in colour in the chat: how tough a monster is when you /check it (the game's own check colours)
C.HL = { { 'too weak to be worthwhile', { 0.62, 0.62, 0.66 } }, { 'easy prey', { 0.55, 0.85, 1.0 } },
         { 'decent challenge', { 0.40, 0.65, 1.0 } }, { 'even match', { 1, 1, 1 } }, { 'incredibly tough', { 1.0, 0.30, 0.30 } },
         { 'very tough', { 1.0, 0.58, 0.25 } }, { 'tough', { 1.0, 0.90, 0.35 } }, { 'impossible to gauge', { 0.85, 0.45, 1.0 } } };
local function chat_line(dl, x, y, s, c, a, lh)
    local edge = CHAT_EDGE.outline;                                  -- (always: a thin dark line round every letter)
    if JP.chat_edge then edge = JP.chat_edge(edge); end   -- [JP]
    local OUTLINE = edge[1];
    local oc = U4(0, 0, 0, edge[2] * a);
    local tc = U4(c[1], c[2], c[3], a);
    local cx = x;
    local low = -math.floor(imgui.GetTextLineHeight() * 0.11 + 0.5);   -- (this font draws < and > low, centred on small letters: raised to sit centred on capitals and numbers, as in "<3")
    local put1;
    local sl_ = s:lower();                                           -- (only a /check result: "... seems tough", "... is impossible to gauge")
    local hlok = sl_:find('seems', 1, true) ~= nil or sl_:find('impossible to gauge', 1, true) ~= nil;
    local function put(str)                                          -- (a piece of text at cx: the C.HL words in their colour)
        local low_ = str:lower();
        local best, bs, be;
        if hlok then
            for _, h in ipairs(C.HL) do
                local i = low_:find(h[1], 1, true);
                while i do                                           -- (a whole word: never the end of a name like Ramtough)
                    local b4, af = low_:sub(i - 1, i - 1), low_:sub(i + #h[1], i + #h[1]);
                    if not b4:find('%a') and not af:find('%a') then break; end
                    i = low_:find(h[1], i + 1, true);
                end
                if i and (bs == nil or i < bs) then best, bs, be = h, i, i + #h[1] - 1; end
            end
        end
        if best == nil then put1(str, tc); return; end
        if bs > 1 then put1(str:sub(1, bs - 1), tc); end
        put1(str:sub(bs, be), U4(best[2][1], best[2][2], best[2][3], a));
        if be < #str then put(str:sub(be + 1)); end
    end
    put1 = function(str, tc)                                         -- (its < and > set down)
        local p_ = 1;
        while p_ <= #str do
            local q = str:find('[<>]', p_);
            local run = str:sub(p_, (q or (#str + 1)) - 1);
            if run ~= '' then
                if JP.chat_shadow_pass then JP.chat_shadow_pass(dl, DL.T, cx, y, run, a); end   -- [JP]
                for _, o in ipairs(OUTLINE) do DL.T(dl, cx + o[1], y + o[2], oc, run); end
                DL.T(dl, cx, y, tc, run);
                cx = cx + imgui.CalcTextSize(run);
            end
            if q == nil then break; end
            local ch = str:sub(q, q);
            if JP.chat_shadow_pass then JP.chat_shadow_pass(dl, DL.T, cx, y + low, ch, a); end   -- [JP]
            for _, o in ipairs(OUTLINE) do DL.T(dl, cx + o[1], y + low + o[2], oc, ch); end
            DL.T(dl, cx, y + low, tc, ch);
            cx = cx + imgui.CalcTextSize(ch);
            p_ = q + 1;
        end
    end
    do                                                               -- "<Name>" at the start: a little room inside the brackets
        local nm, rest = s:match('^<([^<>\1\2]+)>(.*)$');
        if nm then
            local gap = math.max(1, imgui.GetTextLineHeight() * 0.14);
            for _, seg in ipairs({ { '<', gap }, { nm, gap }, { '>', 0 } }) do
                put(seg[1]);
                cx = cx + seg[2];
            end
            s = rest;
        end
    end
    local i, n = 1, #s;
    while i <= n do
        local j = s:find('[\1-\5]', i);
        local seg = s:sub(i, (j or (n + 1)) - 1);
        if seg ~= '' then put(seg); end
        if j == nil then break; end
        local hue = s:byte(j);
        if hue >= 3 then                                             -- (OmniUI's own colours inside a line: 3 orange, 4 blue, 5 back to the line's)
            if hue == 3 then tc = U4(1.0, 0.56, 0.14, a); elseif hue == 4 then tc = U4(0.42, 0.76, 1.0, a); else tc = U4(c[1], c[2], c[3], a); end
            i = j + 1; goto hue_done;
        end
        cx = cx + at_icon(dl, cx, y, (JP.chat_icon_height and JP.chat_icon_height(lh)) or (lh - 2), s:byte(j) == 1, a);   -- [JP]
        i = j + 1;
        ::hue_done::
    end
end
-- One combat-feed line: who (bright), a small chevron, the spell (violet) or ability (gold), dots while it's being cast,
-- the target, then a green tick when it lands, damage in orange, HP healed in green, "miss" in red. Returns its width;
-- measure = true only measures. row: 1 (or nil) the spell and its first result; 2.. each further result (an area
-- spell's other targets), a row of its own under it, indented.
function C.feed_rows(e) return math.max(1, #((e.feed and e.feed.res) or {})) + ((e.feed and e.feed.split) and 1 or 0); end
function C.feed_fit(dl, e, maxw, notime)                             -- (does its first row fit maxw? if not it's split - kept until the width changes)
    local f = e.feed;
    if f == nil then return; end
    local sig = tostring(maxw) .. ':' .. tostring(#(f.res or {})) .. ':' .. tostring(f.state) .. ':' .. tostring(f.target);
    sig = sig .. ':' .. tostring(imgui.GetFontSize());   -- [JP]
    if f.fit_sig == sig then return; end
    f.split = nil;
    local w_ = C.feed_draw(dl, 0, 0, e, 1, 0, true, notime, 1) or 0;
    f.split = (w_ > maxw) and f.target ~= nil or nil;
    f.fit_sig = sig;
end
function C.feed_draw(dl, x, y, e, a, lh, measure, notime, row)
    local f = e.feed;
    local part = nil;                                                -- (split in two: row 1 who > what, row 2 > target and the result)
    if f.split then
        if (row or 1) == 1 then part = 'head';
        elseif row == 2 then part = 'tail'; row = 1;
        else row = row - 1; end
    end
    local th = imgui.GetTextLineHeight();
    local cx = x;
    local function txt(str, col, al)
        if str == nil or str == '' then return; end
        if not measure then chat_line(dl, cx, y, str, col, a * (al or 1), lh); end
        cx = cx + imgui.CalcTextSize(str);
    end
    local function chev(col)                                         -- (a small ">" drawn, with its dark edge)
        local w_ = th * 0.42;
        if not measure then
            local x0, x1, ym = cx + w_ * 0.3, cx + w_ * 0.75, y + th * 0.52;
            local p = { { x0, ym - th * 0.2 }, { x1, ym }, { x0, ym + th * 0.2 } };
            dl:AddLine(p[1], p[2], U4(0, 0, 0, 0.8 * a), 3.2); dl:AddLine(p[2], p[3], U4(0, 0, 0, 0.8 * a), 3.2);
            dl:AddLine(p[1], p[2], U4(col[1], col[2], col[3], a), 1.5); dl:AddLine(p[2], p[3], U4(col[1], col[2], col[3], a), 1.5);
        end
        cx = cx + w_;
    end
    local function tick()                                            -- (a green tick: it landed)
        local w_ = th * 0.62;
        if not measure then
            local x0, ym = cx + w_ * 0.12, y + th * 0.55;
            local p = { { x0, ym }, { x0 + w_ * 0.28, ym + th * 0.2 }, { x0 + w_ * 0.78, ym - th * 0.26 } };
            dl:AddLine(p[1], p[2], U4(0, 0, 0, 0.8 * a), 3.6); dl:AddLine(p[2], p[3], U4(0, 0, 0, 0.8 * a), 3.6);
            dl:AddLine(p[1], p[2], U4(0.45, 1.0, 0.55, a), 1.8); dl:AddLine(p[2], p[3], U4(0.45, 1.0, 0.55, a), 1.8);
        end
        cx = cx + w_;
    end
    local sp = imgui.CalcTextSize(' ');
    local function result(r, named)                                  -- (one result: who, then the damage / heal / miss / tick)
        if r.dmg then
            if named then txt(r.who .. ' ', { 0.88, 0.87, 0.94 }); end
            txt(r.dmg, { 1.0, 0.62, 0.32 });
        elseif r.heal then
            if named then txt(r.who .. ' ', { 0.88, 0.87, 0.94 }); end
            txt('+' .. r.heal, { 0.45, 1.0, 0.55 });
        elseif r.miss then
            if named then txt(r.who .. ' ', { 0.88, 0.87, 0.94 }); end
            txt('miss', { 1.0, 0.40, 0.45 });
        else
            tick();
            if named then cx = cx + sp * 0.3; txt(r.who, { 0.88, 0.87, 0.94 }); end
        end
    end
    if f.kind == 'melee' then                                        -- (CHAT > Melee rounds: who > target, then the round's hits, damage, crits, misses)
        if (row or 1) > 1 then return 0; end
        if part ~= 'tail' then
            if e.tpre and not notime then txt(e.tpre, C.ts_col(), 0.85); end
            txt(f.actor, { 0.97, 0.96, 1.0 });
            cx = cx + sp * 0.5; chev({ 0.70, 0.68, 0.80 }); cx = cx + sp * 0.5;
            txt(f.target or '', { 0.88, 0.87, 0.94 });
            if part == 'head' then return cx - x; end
            cx = cx + sp * 1.2;
        else
            cx = cx + sp * 2;                                        -- (the second half, indented)
        end
        local hits = tonumber(f.hits) or 0;
        txt(hits .. ((hits == 1) and ' hit' or ' hits'), { 0.80, 0.79, 0.88 });
        if (tonumber(f.dmg) or 0) > 0 then
            local ds, k = tostring(f.dmg); repeat ds, k = ds:gsub('^(%d+)(%d%d%d)', '%1,%2'); until k == 0   -- (1,245)
            cx = cx + sp; txt(ds, { 1.0, 0.62, 0.32 });
        end
        if (tonumber(f.crit) or 0) > 0 then cx = cx + sp; txt(f.crit .. ' crit', { 1.0, 0.86, 0.40 }); end
        if (tonumber(f.miss) or 0) > 0 then cx = cx + sp; txt(f.miss .. ' miss', { 1.0, 0.40, 0.45 }); end
        return cx - x;
    end
    if row and row > 1 then                                          -- a further target: indented, a dim chevron, then it
        local r = f.res[row];
        if r == nil then return 0; end
        cx = cx + sp * 4;
        chev({ 0.55, 0.53, 0.64 });
        cx = cx + sp * 0.5;
        result(r, true);
        return cx - x;
    end
    if part ~= 'tail' then
        if e.tpre and not notime then txt(e.tpre, C.ts_col(), 0.85); end   -- (the clear look draws it itself, small, after the bar)
        txt(f.actor, { 0.97, 0.96, 1.0 });
        cx = cx + sp * 0.5;                                          -- (a space each side of the chevron)
        chev({ 0.70, 0.68, 0.80 });
        cx = cx + sp * 0.5;
        local kc = (f.kind == 'magic') and { 0.74, 0.64, 1.0 } or { 1.0, 0.82, 0.45 };
        if cfg.cf_cols then kc = C.cf_col((f.kind == 'magic') and 'magic' or 'uses') or kc; end   -- (CHAT > COMBAT LOG > Colour by kind: the spell / ability its colour)
        txt(f.act, kc);
        if f.state == 'cast' then                                    -- (being cast: three dots that pulse)
            local k = math.floor(os.clock() * 3) % 3;
            for d = 0, 2 do txt('.', kc, (d == k) and 1 or 0.35); end
        end
        if part == 'head' then return cx - x; end
    else
        cx = cx + sp * 2;                                            -- (the second half, indented)
    end
    if f.target then cx = cx + sp * 0.5; chev({ 0.70, 0.68, 0.80 }); cx = cx + sp * 0.5; txt(f.target, { 0.88, 0.87, 0.94 }); end
    local function same(a_, b_)                                      -- ("the Goblin Gambler" is "The Goblin Gambler")
        if a_ == nil or b_ == nil then return false; end
        return (a_:lower():gsub('^the ', '')) == (b_:lower():gsub('^the ', ''));
    end
    if f.res[1] then cx = cx + sp * 1.2; result(f.res[1], not same(f.res[1].who, f.target)); end   -- (the first result on this row)
    return cx - x;
end
-- CHAT > LOOK > Look: 'clear' (a dark rounded panel, channel bars, the time small on the left) or 'classic' (the first
-- look: a soft shade behind the lines, the time in brackets at the start of each message)
function C.clear_on() return cfg.chat_look ~= 'classic'; end
function C.wrapc(e, maxw, key)                                       -- (classic: the whole line, time and all, wrapped)
    if JP.chat_wrap and JP.chat_current() then return JP.chat_wrap(e, maxw, key, false); end   -- [JP]
    if e.ww == maxw and e.wk == key and e.lines then return e.lines; end
    local out, cur = {}, '';
    for word in e.text:gmatch('%S+') do
        local try = (cur == '') and word or (cur .. ' ' .. word);
        if cur ~= '' and line_w(try) > maxw then out[#out + 1] = cur; cur = word; else cur = try; end
    end
    if cur ~= '' then out[#out + 1] = cur; end
    e.lines, e.ww, e.wk = out, maxw, key;
    return out;
end
function C.soft_ground(dl, x, y, w, h, a, solid_l, solid_r)          -- (classic: a dark ground with soft edges all round; solid_l / _r: that side
    if a <= 0.01 then return; end                                    --  doesn't fade - another chat touches it)
    local e = math.min(28, w * 0.1);
    local xs = { x, x + e, x + w - e, x + w };
    local ys = { y, y + h * 0.45, y + h - 10, y + h };
    local rowa = { 0, 0.50 * a, 0.88 * a, 0 };
    local function c(i, j)
        local edge = ((i == 1 and not solid_l) or (i == 4 and not solid_r)) and 0 or 1;
        return U4(0.022, 0.051, 0.098, rowa[j] * edge);
    end
    for i = 1, 3 do
        for j = 1, 3 do
            DL.RFM(dl, xs[i], ys[j], xs[i + 1], ys[j + 1], c(i, j), c(i + 1, j), c(i + 1, j + 1), c(i, j + 1), true);
        end
    end
end
-- The chat's rows (clear look): the message without its time, wrapped narrower (the time and the channel bar sit on its left, so
-- the rows after the first start under the message, not under the time). Gives the rows and the time ("12:39").
function C.wrapb(e, maxw, key)
    if JP.chat_wrap and JP.chat_current() then return JP.chat_wrap(e, maxw, key, true); end   -- [JP]
    if e.btext == e.text and e.bw == maxw and e.bk == key and e.blines then return e.blines, e.bts; end
    local tl = e.tslen or 0;
    local ts = (tl > 0 and #e.text > tl) and e.text:sub(1, tl) or nil;
    local body = ts and e.text:sub(tl + 1) or e.text;
    local out, cur = {}, '';
    for word in body:gmatch('%S+') do
        local try = (cur == '') and word or (cur .. ' ' .. word);
        if cur ~= '' and line_w(try) > maxw then out[#out + 1] = cur; cur = word; else cur = try; end
    end
    if cur ~= '' then out[#out + 1] = cur; end
    if #out == 0 then out[1] = ''; end
    e.blines, e.bw, e.bk, e.btext = out, maxw, key, e.text;
    e.bts = ts and (ts:gsub('[%[%]]', ''):match('^%s*(.-)%s*$')) or nil;
    return out, e.bts;
end
-- Keep the game's own chat log closed while YunaUI chat is on: every frame, set the "stay open"
-- timer of both log windows to zero, so a new message never pops them open. The full log you open yourself still works.
local legacy = { draw = nil, tries = 0 };
-- Experimental (CHAT > Hide the game's typing bar), step 1: only READS. While you type, the game's input menu
-- ("menu    inline") is the focused one; two snapshots of its memory go to inline_dump.txt so its screen position can
-- be found. Nothing in the game is changed.
function C.readable(a, n)                                             -- (can n bytes at a be read? checked before every read of a game pointer, so a
    if type(a) ~= 'number' or a < 0x10000 or a > 0xFFFFFFFF then return false; end   --  stale one never crashes the game - the GMs, 2026-11-09)
    local ok, b = pcall(vana.memory.read_bytes, a, n or 4);
    return ok and b ~= nil;
end
function legacy.menu_ptrs()
    legacy.pmenu = legacy.pmenu or ashita.memory.find('FFXiMain.dll', 0, '8B480C85C974??8B510885D274??3B05', 16, 0);
    if legacy.pmenu == nil or legacy.pmenu == 0 or not C.readable(legacy.pmenu) then return nil; end
    local sub = ashita.memory.read_uint32(legacy.pmenu);
    if sub == nil or sub == 0 or not C.readable(sub) then return nil; end
    local obj = ashita.memory.read_uint32(sub);
    if obj == nil or obj == 0 or not C.readable(obj + 4) then return nil; end
    local head = ashita.memory.read_uint32(obj + 4);
    if head == nil or head == 0 or not C.readable(head + 0x46, 16) then return nil; end
    return obj, head, (ashita.memory.read_string(head + 0x46, 16) or ''):gsub('%z', '');
end
-- Hiding the game's own windows the way UIBegone does (DragoHorse, after atom0s's hideparty, GPL): each native window
-- has a UI object whose byte +0x69 says "draw my graphics". Set to 0 the window isn't drawn at all; the game still
-- runs it (typing still works). The original byte is kept and put back when the option is off or YunaUI unloads.
--   chat1 / chat2: the two chat log windows (slots found from the party-frame signature, +0x0F / +0x37)
--   inline:        the typing bar: while you type it is the game's focused menu ("menu    inline"), found with
--                  legacy.menu_ptrs(); its menu object has the same +0x69 byte (seen in inline_dump.txt)
legacy.UI = {
    chat1  = { sig = '66C78182000000????C7818C000000????????C781900000', off = 0x0F },
    chat2  = { sig = '66C78182000000????C7818C000000????????C781900000', off = 0x37 },
    inline = { focused = 'inline' },
    logwin = { focused = 'logwindo', fresh = true },                 -- the log the pad expands (Triangle) and its full view (then X):
    fulllog = { focused = 'fulllog', fresh = true },                 -- hidden too, YunaUI's chat opens instead (see legacy.pad)
};
function legacy.in_game(a)
    if type(a) ~= 'number' or a < 0x10000 then return false; end
    legacy.base = legacy.base or ashita.memory.get_base('FFXiMain.dll');
    legacy.size = legacy.size or ashita.memory.get_size('FFXiMain.dll');
    if not legacy.base or not legacy.size then return true; end
    return a >= legacy.base and a + 4 <= legacy.base + legacy.size;
end
function legacy.ui_object(row)
    if row.focused then                                              -- (only while it's the focused menu)
        local obj, _, name = legacy.menu_ptrs();
        row.tries = (legacy.pmenu and legacy.pmenu ~= 0) and 0 or 9;
        if obj and name:find(row.focused) then return obj; end
        return nil;
    end
    if row.slot == nil then
        if (row.tries or 0) > 3 then return nil; end
        row.tries = (row.tries or 0) + 1;
        local m = ashita.memory.find('FFXiMain.dll', 0, row.sig, 0, 0);
        if m == nil or m == 0 then return nil; end
        local slot = ashita.memory.read_uint32(m + row.off);
        if not legacy.in_game(slot) then return nil; end
        row.slot = slot;
    end
    local first = ashita.memory.read_uint32(row.slot);
    if first == nil or first == 0 then return nil; end
    local obj = ashita.memory.read_uint32(first + 0x08);
    if obj == nil or obj == 0 then return nil; end
    return obj;
end
function legacy.ui_hide(key, on)
    local row = legacy.UI[key];
    if on then
        local obj = legacy.ui_object(row);
        if obj == nil then return; end
        if row.obj ~= obj then row.obj, row.orig = obj, ashita.memory.read_uint8(obj + 0x69); end
        if row.orig ~= 0 and ashita.memory.read_uint8(obj + 0x69) ~= 0 then ashita.memory.write_uint8(obj + 0x69, 0); end
        row.found = true;
    elseif row.fresh then
        row.obj, row.orig = nil, nil;                                -- (a menu made anew each time: nothing to put back)
    elseif row.obj then
        local obj = legacy.ui_object(row) or (row.focused and row.obj);  -- (the typing bar: put back even when closed)
        if obj == row.obj and ashita.memory.read_uint8(obj + 0x69) == 0 and (row.orig or 0) ~= 0 then
            ashita.memory.write_uint8(obj + 0x69, row.orig);
        end
        row.obj, row.orig = nil, nil;
    end
end
function legacy.hide_input(on) pcall(legacy.ui_hide, 'inline', on); end
function legacy.hide_logs(on)
    pcall(legacy.ui_hide, 'chat1', on); pcall(legacy.ui_hide, 'chat2', on);
    pcall(legacy.ui_hide, 'logwin', on); pcall(legacy.ui_hide, 'fulllog', on);
end
-- Pad players: every pad has its own layout (on many Xbox pads Y is the main menu and X the log), so YunaUI learns it:
-- the button that opened the game's own log is remembered (cfg.pad_log, e.g. 'd51' = DirectInput Triangle, 'x14' =
-- XInput X), and the one that then opened the full log (cfg.pad_big). Until then no button is taken from the game.
-- The log button stays the game's: its own log opens (moved below the screen, see legacy.log_away) and YunaUI's chat
-- lights up, and a second press highlights your buffs (top left, to cancel one) as always. The big-log button (Cross /
-- A) opens YunaUI's big chat instead of the game's full log; Circle / B closes it. While YunaUI's chat is lit, L1 / R1
-- (LB / RB) change the tab and the D-pad up / down scrolls; in the big chat the log button is the next tab.
-- CHAT > Pad: learn again forgets the learned buttons.
legacy.pad = { open = false, mine = false, big = false, menu = '', prev = '' };
legacy.PADN = { d = { [48] = 'SQUARE', [49] = 'CROSS', [50] = 'CIRCLE', [51] = 'TRIANGLE', [52] = 'L1', [53] = 'R1', [54] = 'L2', [55] = 'R2' },
    x = { [12] = 'A', [13] = 'B', [14] = 'X', [15] = 'Y', [8] = 'LB', [9] = 'RB', [4] = 'START', [5] = 'BACK' } };
function legacy.pad_name(id)
    if type(id) ~= 'string' then return '?'; end
    local n = tonumber(id:sub(2));
    return (legacy.PADN[id:sub(1, 1)] or {})[n] or ('BUTTON ' .. tostring(n));
end
function legacy.pad_press(api, b)                                    -- (a press: maybe the one that opens the game's log)
    legacy.pad.last, legacy.pad.last_t, legacy.pad.kind = api .. b, os.clock(), api;
end
function legacy.pad_btn(api, what)                                   -- (the learned button, or the usual one for this pad)
    if what == 'log' then return cfg.pad_log; end
    if what == 'big' then return cfg.pad_big or ((api == 'd') and 'd49' or 'x12'); end
    return (api == 'd') and 'd50' or 'x13';                          -- back: Circle / B
end
-- The big chat's HELP, right-aligned at rx: a small "HELP" tag; the mouse on it opens the buttons guide under it
function C.big_help(dl, rx, ty)
    pcall(function() dl = imgui.GetForegroundDrawList() or dl; end);   -- (over the chat's lines, when it's full)
    local tp = sized('chat', 15);
    local lab = 'HELP';
    local lw, lh = imgui.CalcTextSize(lab);
    local x0, y0, x1, y1 = rx - lw - 18, ty, rx, ty + lh + 8;
    local mx, my = imgui.GetMousePos();
    local hov = mx >= x0 and mx <= x1 and my >= y0 and my <= y1;
    DL.RF(dl, x0, y0, x1, y1, u32(hov and { 0.20, 0.10, 0.26, 0.96 } or { 0.061, 0.141, 0.269, 0.9 }), (y1 - y0) / 2);
    text(dl, x0 + 9, y0 + 4, lab, hov and { 1.0, 0.80, 0.93, 1 } or { 0.80, 0.78, 0.88, 1 });
    if hov then
        local xb = legacy.pad.kind == 'x';
        local rows = {
            { legacy.pad_name(cfg.pad_log or (xb and 'x15' or 'd51')) .. ' / F / ' .. (xb and 'LB / RB' or 'L1 / R1'), 'change tab' },
            { 'UP / DOWN / PAGE UP / DOWN', 'scroll' },
            { legacy.pad_name(legacy.pad_btn(xb and 'x' or 'd', 'back')) .. ' / ESC', 'back' },
        };
        local kw, dw = 0, 0;
        for _, r in ipairs(rows) do kw = math.max(kw, (imgui.CalcTextSize(r[1]))); dw = math.max(dw, (imgui.CalcTextSize(r[2]))); end
        local cw, gap = kw + dw + 50, lh + 8;
        local cx0, cy0 = rx - cw, y1 + 6;
        DL.RF(dl, cx0, cy0, rx, cy0 + #rows * gap + 14, U4(0.045, 0.103, 0.195, 0.97), 8);
        DL.RF(dl, cx0, cy0 + 8, cx0 + 3, cy0 + #rows * gap + 6, u32(C.hp), 2);   -- (the YunaUI line on its left)
        for i, r in ipairs(rows) do
            local yy = cy0 + 7 + (i - 1) * gap;
            text(dl, cx0 + 16, yy, r[1], { 0.97, 0.96, 0.99, 1 });
            text(dl, cx0 + 16 + kw + 22, yy, r[2], { 0.70, 0.68, 0.80, 1 });
        end
    end
    unsized(tp);
end
function legacy.pad_tick()
    for _, k in ipairs({ 'pad_log', 'pad_big' }) do                  -- (a stick learned as a button by mistake: forgotten)
        local v = cfg[k];
        if type(v) == 'string' and v:sub(1, 1) == 'd' and (tonumber(v:sub(2)) or 0) < 48 then cfg[k] = nil; pcall(save); end
    end
    local ok, _, _, name = pcall(legacy.menu_ptrs);
    legacy.pad.menu = (ok and name) or '';
    do                                                               -- the game's Map ("map0", then "mapframe" while open): YunaUI's big map
        local inmap = legacy.pad.menu:find('map', 1, true) ~= nil;   --  opens over it, the whole screen (BARS > MINIMAP > Open with the game's Map)
        if inmap and not legacy.inmap then legacy.premap = legacy.pad.prev or ''; end   -- (the window you were on before the Map: back on it = the Map is closed)
        if not inmap and legacy.inmap and legacy.pad.menu ~= '' and legacy.pad.menu ~= (legacy.premap or '') then inmap = true; end   -- (Widescan, Markers... opened from the Map: still the Map - not the fight's own window you were on)
        if cfg.map_native_v == nil then cfg.map_native_v = 1; cfg.map_replace = false; end   -- (once: the game's own Map, now drawn in YunaUI's look, is used as it is)
        if cfg.map_replace == true and YMAP.have() then
            if inmap and not legacy.inmap then YMAP.big, YMAP.bygame = true, true; end
            if not inmap and legacy.inmap and YMAP.bygame then YMAP.big, YMAP.bygame = false, nil; end
        end
        legacy.inmap = inmap;
    end
    local game = legacy.pad.menu:find('logwindo', 1, true) ~= nil or legacy.pad.menu:find('fulllog', 1, true) ~= nil;
    local was = legacy.pad.prev;
    legacy.pad.prev = legacy.pad.menu;
    pcall(legacy.log_away);                                          -- (the game's log, while open: below the screen)
    if legacy.pad.last and os.clock() - (legacy.pad.last_t or 0) < 0.7 and was ~= legacy.pad.menu then   -- (learn the pad's layout)
        local now_log, now_full = legacy.pad.menu:find('logwindo', 1, true) ~= nil, legacy.pad.menu:find('fulllog', 1, true) ~= nil;
        local was_log = was:find('logwindo', 1, true) ~= nil;
        if now_log and not was_log and was:find('fulllog', 1, true) == nil and cfg.pad_log ~= legacy.pad.last then
            cfg.pad_log = legacy.pad.last; legacy.pad.last = nil; pcall(save);
        elseif now_full and was_log and cfg.pad_big ~= legacy.pad.last then
            cfg.pad_big = legacy.pad.last; legacy.pad.last = nil; pcall(save);
        end
    end
    if not (cfg.chat and cfg.hide_game_chat) then legacy.pad.mine = false; end
    if legacy.pad.mine and legacy.pad.menu ~= '' and not game then legacy.pad.mine, legacy.pad.big = false, false; end   -- (a menu opened: it closes)
    local open = legacy.pad.mine or (game and cfg.chat and cfg.hide_game_chat) or false;
    if open and not legacy.pad.open then cw[1].scroll = 0; end
    legacy.pad.open = open;
    if not open and legacy.pad.big then legacy.pad.big, legacy.pad.combat = false, false; end   -- (the log closed: the big chat too)
end
-- The game's log, while active, is chat window 1 grown taller (the same menu object; its +0x69 "draw" byte is ignored
-- then), so it can't be hidden the usual way: it's moved below the screen instead (its y at +0x3C and +0x8E), every
-- frame while it's open, and put back when it closes. Still the game's: a second press of the log button highlights
-- your buffs (top left) as always.
function legacy.log_away()
    local open = legacy.pad.menu:find('logwindo', 1, true) ~= nil and cfg.chat and cfg.hide_game_chat and not C.byvc;   -- (VanaCore's chat.hide: not needed)
    local T = legacy.lt or {};
    legacy.lt = T;
    if not open then
        if T.obj then
            local still = false;                                     -- (put back only on the log's own window - never on another one now there)
            pcall(function()
                local head = ashita.memory.read_uint32(T.obj + 4);
                local nm = head and head ~= 0 and (ashita.memory.read_string(head + 0x46, 16) or '') or '';
                still = nm:find('logwindo', 1, true) ~= nil or nm:find('logwin', 1, true) ~= nil;
            end);
            if still then for off, v in pairs(T.orig or {}) do pcall(ashita.memory.write_uint16, T.obj + off, v); end end
            T.obj, T.orig = nil, nil;
        end
        return;
    end
    local obj = legacy.menu_ptrs();
    if obj == nil then return; end
    if T.obj ~= obj then
        T.obj, T.orig = obj, {};
        for _, off in ipairs({ 0x3C, 0x8E }) do T.orig[off] = ashita.memory.read_uint16(obj + off); end
    end
    ashita.memory.write_uint16(obj + 0x3C, 0x3000); ashita.memory.write_uint16(obj + 0x8E, 0x3000);
end
function legacy.pad_once(key)                                        -- (each press arrives twice: count it once)
    legacy.pad.t = legacy.pad.t or {};
    local now = os.clock();
    if now - (legacy.pad.t[key] or -1) < 0.12 then return false; end
    legacy.pad.t[key] = now;
    return true;
end
function legacy.pad_toggle(on)                                       -- (the log button: no menu open, YunaUI chat on)
    legacy.pad.mine = on;
    legacy.pad.open = on;
    if not on then legacy.pad.big, legacy.pad.combat = false, false; end
    cw[1].scroll = 0;
end
function legacy.pad_back()                                           -- (Circle / B: from big back to lit, then closed)
    if legacy.pad.big then legacy.pad.big, legacy.pad.combat = false, false; else legacy.pad_toggle(false); end
end
function legacy.pad_tab(dir)
    local n = #CHANNELS;
    local combat = legacy.pad.big;                                   -- (the combat log: a tab of its own in the big chat)
    local count = combat and (n + 1) or n;
    local cur = legacy.pad.combat and (n + 1) or (tonumber(cfg.chat_tab) or 1);
    local t = (cur - 1 + dir) % count + 1;
    legacy.pad.combat = (t == n + 1);
    if not legacy.pad.combat then cfg.chat_tab = t; unread[t] = nil; end
    cw[1].scroll = 0;
    pcall(save);
end
function legacy.pad_scroll(lines)
    local lg = (legacy.pad.combat and cfg.chat_split) and logs[2] or logs[1];
    cw[1].scroll = math.max(0, math.min(#lg * 2, (cw[1].scroll or 0) + lines));
end
local function pin_game_chat()
    if legacy.draw == nil or legacy.draw == 0 then
        if legacy.tries > 5 then return; end
        legacy.tries = legacy.tries + 1;
        legacy.draw = ashita.memory.find('FFXiMain.dll', 0, 'A1????????C64059018B0D????????C6415901C20800', 0, 0);
        if legacy.draw == nil or legacy.draw == 0 then return; end
    end
    for _, off in ipairs({ 0x01, 0x0B }) do
        local slot = ashita.memory.read_uint32(legacy.draw + off);
        if slot ~= nil and slot ~= 0 then
            local win = ashita.memory.read_uint32(slot);
            if win ~= nil and win ~= 0 then
                ashita.memory.unprotect(win + 0x34, 4);
                ashita.memory.write_uint32(win + 0x34, 0);
            end
        end
    end
end


-- What you're typing in the game's input line: the text (auto-translate phrases as their icons), where the caret is,
-- and the colour of the channel it will go to (from its /command)
local TYPE_COL = { ['/s'] = 'say', ['/say'] = 'say', ['/p'] = 'party', ['/party'] = 'party', ['/l'] = 'ls', ['/linkshell'] = 'ls',
    ['/l2'] = 'ls2', ['/linkshell2'] = 'ls2', ['/sh'] = 'shout', ['/shout'] = 'shout', ['/y'] = 'yell', ['/yell'] = 'yell',
    ['/t'] = 'tell', ['/tell'] = 'tell', ['/em'] = 'emote', ['/emote'] = 'emote', ['/u'] = 'unity', ['/unity'] = 'unity' };
local function typing_now()
    local ok, r = pcall(function()
        local cm = AshitaCore:GetChatManager();
        local open = cm:IsInputOpen();
        if open ~= 0x11 and open ~= 1 then return nil; end
        local raw = cm:GetInputTextRaw() or '';
        local caret = #raw;
        pcall(function() caret = math.max(0, math.min(#raw, cm:GetInputTextRawCaretPosition() or #raw)); end);
        local function shown(t)
            local ok2, q = pcall(function() return cm:ParseAutoTranslate(t, true); end);
            return clean((ok2 and q) or t);
        end
        local cmd = raw:match('^%s*(/%a+%d?)');
        return { text = shown(raw), before = shown(raw:sub(1, caret)), cat = cmd and TYPE_COL[cmd:lower()] or 'say' };
    end);
    return ok and r or nil;
end
local CHATFLAGS = nil;
-- Items in the chat: a line that names an item (loot, "You obtain...", an auto-translate item in linkshell...) gets its
-- icon at the end; the mouse over the icon shows a card with the item (its icon, name, level, jobs and stats).
-- The game's item names are read once into a table, a few hundred a frame so it never stutters.
C.ITEMS = { map = {}, nxt = 1, done = false };
function C.items_index()
    local I = C.ITEMS;
    if I.done then return; end
    local res = AshitaCore:GetResourceManager();
    local stop = math.min(I.nxt + 700, 30000);
    for id = I.nxt, stop do
        local ok, it = pcall(function() return res:GetItemById(id); end);
        if ok and it then
            pcall(function()
                for _, nm in ipairs({ it.Name and it.Name[1], it.LogNameSingular and it.LogNameSingular[1], it.LogNamePlural and it.LogNamePlural[1] }) do
                    if type(nm) == 'string' and #nm > 2 then
                        local k = nm:lower();
                        if I.map[k] == nil then I.map[k] = id; end
                    end
                end
            end);
        end
    end
    I.nxt = stop + 1;
    if I.nxt > 30000 then I.done = true; end
end
function C.items_find(line)                                          -- (the item ids a chat line names; {} when none)
    local I = C.ITEMS;
    local out, seen = {}, {};
    local function try(nm)
        if nm == nil then return; end
        nm = nm:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%.$', ''):gsub('^the ', ''):gsub('^an? ', '');
        local id = I.map[nm:lower()];
        if id == nil then id = I.map[(nm:gsub('^%d+ ', '')):lower()]; end   -- ("3 beastcoins")
        if id and not seen[id] and #out < 3 then seen[id] = true; out[#out + 1] = id; end
    end
    for nm in line:gmatch('\1([^\1\2]+)\2') do try(nm); end         -- auto-translate phrases
    local sl = line:gsub('[\1\2]', '');
    for _, pat in ipairs({ 'obtains? (.+)%.', 'Obtained: (.+)%.', 'finds? (.+) on ', 'finds? (.+)%.', 'You buy (.+) for', 'You sell (.+) for',
                           'bought (.+) for', 'sold (.+) for', 'You throw away (.+)%.', 'lost (.+)%.', 'receive[sd]? (.+)%.' }) do
        local m = sl:match(pat);
        if m then try(m); end
    end
    return out;
end
-- The item card: drawn by YunaUI (not ImGui's plain tooltip) next to the mouse - a soft shadow, a dark rounded panel,
-- the icon, name, level and jobs, Rare / Ex, then the stats, with the game's element marks drawn as little gems in
-- each element's colour (the font can't show the game's own symbols).
C.ELEM = { [0x1F] = { 1.0, 0.36, 0.26 }, [0x20] = { 0.60, 0.88, 1.0 }, [0x01] = { 0.60, 0.88, 1.0 }, [0x21] = { 0.45, 0.95, 0.50 }, [0x22] = { 0.86, 0.70, 0.36 },
           [0x23] = { 0.78, 0.52, 1.0 }, [0x24] = { 0.32, 0.56, 1.0 }, [0x25] = { 1.0, 0.98, 0.82 }, [0x26] = { 0.42, 0.30, 0.62 } };
function C.elem_gem(dl, x, cy, r, col, a)
    local pts = { { x + r, cy - r }, { x + 2 * r, cy }, { x + r, cy + r }, { x, cy } };
    dl:AddQuadFilled(pts[1], pts[2], pts[3], pts[4], U4(0, 0, 0, 0.85 * a));
    local k = r * 0.78;
    dl:AddQuadFilled({ x + r, cy - k }, { x + r + k, cy }, { x + r, cy + k }, { x + r - k, cy }, U4(col[1], col[2], col[3], a));
    DL.CF(dl, x + r - k * 0.3, cy - k * 0.35, math.max(1, k * 0.22), U4(1, 1, 1, 0.75 * a), 8);
end
function C.item_card(id)
    -- The item card: a solid dark card (nothing shows through it), above the mouse so it never covers the line you're
    -- reading. A coloured edge on the left (gold Rare, violet Ex, else soft blue), the icon in a framed slot, the name,
    -- level and jobs, RARE / EX pills, a thin line, then the stats as little chips, each on its own - "DEF:6",
    -- "Attack+8", "Double Attack"+1% - with the element marks as coloured gems. A line like "On Darksdays: ..." gets its
    -- condition as a small heading over its own chips. Laid out first, then drawn; it opens with a quick fade and rise.
    local ok, it = pcall(function() return AshitaCore:GetResourceManager():GetItemById(id); end);
    if not ok or it == nil then return; end
    local fg = imgui.GetForegroundDrawList();
    local SW, SH = C.screen();
    local sc = math.max(0.8, SH / 1080);
    local CD = C.CARD or {};
    C.CARD = CD;
    if CD.id ~= id or os.clock() - (CD.seen or 0) > 0.3 then CD.id, CD.t0 = id, os.clock(); end
    CD.seen = os.clock();
    local k = 1 - (1 - math.min(1, (os.clock() - CD.t0) / 0.18)) ^ 3;  -- (its opening: 0 -> 1)
    local pushed = sized('chat', 13.5 * sc);
    local fs = C.FS or 1;
    local lh = imgui.GetTextLineHeight();
    local name = (it.Name and it.Name[1]) or '?';
    local lv = tonumber(it.Level) or 0;
    local jobs = tonumber(it.Jobs) or 0;
    local js;
    if bit.band(jobs, 0x007FFFFE) == 0x007FFFFE then js = 'All jobs';
    else local t_ = {}; for j = 1, 22 do if bit.band(jobs, bit.lshift(1, j)) ~= 0 then t_[#t_ + 1] = JOBS[j]; end end; js = table.concat(t_, ' '); end
    local sub = ((lv > 0) and ('Lv.' .. lv) or '') .. ((lv > 0 and js ~= '') and '  \xC2\xB7  ' or '') .. js;
    sub = sub:gsub('\xC2\xB7', '-');
    local fl = tonumber(it.Flags) or 0;
    local rare, ex = bit.band(fl, 0x8000) ~= 0, bit.band(fl, 0x6040) ~= 0;
    local acc = rare and { 0.95, 0.76, 0.31 } or (ex and { 0.76, 0.66, 1.0 } or { 0.45, 0.70, 1.0 });
    -- the stats: groups (a heading or none, then chips); a chip is a list of pieces (text, or an element gem)
    local d = ((it.Description and it.Description[1]) or ''):gsub('\x81\x60', '~'):gsub('\xEF\x20', '\xEF\x01');
    local groups = {};
    local function chips_of(str)
        local out, cur, inq = {}, '', false;
        for i = 1, #str do
            local ch = str:sub(i, i);
            local prev = (i > 1) and str:byte(i - 1) or 0;
            if ch == '"' then inq = not inq; end
            if ch == ' ' and not inq and prev ~= 0xEF then
                if cur ~= '' then out[#out + 1] = cur; end
                cur = '';
            else cur = cur .. ch; end
        end
        if cur ~= '' then out[#out + 1] = cur; end
        local merged, pend = {}, nil;                                -- (a stat is words up to the one with its number: "Magic Accuracy+3")
        for _, w_ in ipairs(out) do
            pend = pend and (pend .. ' ' .. w_) or w_;
            if w_:find('%d') then merged[#merged + 1] = pend; pend = nil; end
        end
        if pend then merged[#merged + 1] = pend; end
        return merged;
    end
    for para in (d .. '\n'):gmatch('([^\n]*)\n') do
        para = para:gsub('^%s+', ''):gsub('%s+$', '');
        if para ~= '' then
            local headp, rest = para:match('^([^:%d%+]+):%s+(.+)$');
            if headp and #headp >= 3 then groups[#groups + 1] = { head = headp, chips = chips_of(rest) };
            else
                if #groups == 0 or groups[#groups].head then groups[#groups + 1] = { chips = {} }; end
                for _, c_ in ipairs(chips_of(para)) do table.insert(groups[#groups].chips, c_); end
            end
        end
    end
    local SM = 0.84;                                                 -- (the chips' text: a little smaller than the name)
    local isz = math.floor(lh * SM * 0.78);
    local function parts_of(chip)                                    -- (a chip's pieces and its width, at the chips' size)
        local parts, w_, i = {}, 0, 1;
        while i <= #chip do
            if chip:byte(i) == 0xEF and i < #chip and C.ELEM[chip:byte(i + 1)] then
                parts[#parts + 1] = { gem = C.ELEM[chip:byte(i + 1)] }; w_ = w_ + isz + 3; i = i + 2;
            else
                local j = chip:find('\xEF', i + 1, true) or (#chip + 1);
                local t_ = chip:sub(i, j - 1):gsub('[\x80-\xFF]', '');
                if t_ ~= '' then parts[#parts + 1] = { t = t_ }; w_ = w_ + imgui.CalcTextSize(t_); end
                i = j;
            end
        end
        return parts, w_;
    end
    local W = math.floor(264 * sc);
    local pad, gap = math.floor(10 * sc), math.floor(5 * sc);
    local cpx, cpy = math.floor(6 * sc), math.floor(1 * sc);
    imgui.SetWindowFontScale(fs * SM);
    local clh = imgui.GetTextLineHeight();
    local chh = clh + cpy * 2;
    local maxw = W - pad * 2;
    local layout, yy = {}, 0;                                         -- (each chip's place, from the stats' top)
    for gi, g in ipairs(groups) do
        if g.head then yy = yy + ((gi > 1) and 4 * sc or 0); layout[#layout + 1] = { head = g.head, y = yy }; yy = yy + clh + 3 * sc; end
        local cx_, rowon = 0, false;
        for _, chip in ipairs(g.chips) do
            local parts, cw = parts_of(chip);
            local wbox = cw + cpx * 2;
            if wbox > maxw then                                      -- (too long for a chip - a sentence, the item's story: plain text,
                if rowon then cx_, rowon = 0, false; yy = yy + chh + gap; end   --  wrapped to the card's width)
                local cur_ = '';
                for word in chip:gsub('[\x80-\xFF]', ''):gmatch('%S+') do
                    local try = (cur_ == '') and word or (cur_ .. ' ' .. word);
                    if cur_ ~= '' and imgui.CalcTextSize(try) > maxw then layout[#layout + 1] = { text = cur_, y = yy }; yy = yy + clh; cur_ = word;
                    else cur_ = try; end
                end
                if cur_ ~= '' then layout[#layout + 1] = { text = cur_, y = yy }; yy = yy + clh; end
                yy = yy + gap;
            else
                if cx_ > 0 and cx_ + wbox > maxw then cx_ = 0; yy = yy + chh + gap; end
                layout[#layout + 1] = { parts = parts, x = cx_, y = yy, w = wbox };
                cx_, rowon = cx_ + wbox + gap, true;
            end
        end
        if rowon then yy = yy + chh + gap; end
    end
    imgui.SetWindowFontScale(fs);
    local isl = math.floor(30 * sc);                                 -- (the icon's slot)
    local pills = (rare and 1 or 0) + (ex and 1 or 0);
    local avail = W - pad - (pad + isl + math.floor(9 * sc));        -- (the room right of the icon)
    local subrows = {};
    imgui.SetWindowFontScale(fs * SM);
    do
        local cur_ = '';
        for word in sub:gmatch('%S+') do
            local try = (cur_ == '') and word or (cur_ .. ' ' .. word);
            if cur_ ~= '' and imgui.CalcTextSize(try) > avail then subrows[#subrows + 1] = cur_; cur_ = word; else cur_ = try; end
        end
        if cur_ ~= '' then subrows[#subrows + 1] = cur_; end
    end
    imgui.SetWindowFontScale(fs);
    if imgui.CalcTextSize(name) > avail then
        while #name > 1 and imgui.CalcTextSize(name .. '...') > avail do name = name:sub(1, -2); end
        name = name .. '...';
    end
    local textblock = lh + clh * #subrows + ((pills > 0) and (clh + 6 * sc) or 0);
    local headh = math.max(isl, textblock);
    local H = pad + headh + ((yy > 0) and (pad * 0.8 + 1 + pad * 0.8 + yy - gap) or 0) + pad;
    local mx, my = imgui.GetMousePos();
    local x = math.max(4, math.min(mx - 20 * sc, SW - W - 4));
    local y = my - H - 16 * sc;                                      -- (above the mouse; under it only if there's no room)
    if y < 4 then y = math.min(my + 22 * sc, SH - H - 4); end
    y = y + (1 - k) * 8 * sc;
    x, y, H = math.floor(x), math.floor(y), math.floor(H);            -- (whole pixels: crisp edges, nothing blurred)
    local A = k;
    local r = math.floor(7 * sc);
    local rgt = ImDrawFlags_RoundCornersRight or ImDrawCornerFlags_Right or 10;
    local sh_ = tex('bubble_soft.png');                              -- a soft shadow under it
    if sh_ then image(fg, sh_, x - 24 * sc, y - 10 * sc, x + W + 24 * sc, y + H + 26 * sc, { 1, 1, 1, 0.65 * A }); end
    -- the card: a thin dark line all round it (it stands out on any ground), then its colour as the left edge - the
    -- whole card filled in that colour, the dark face laid over it from 3 px in, so the edge follows the round corners
    -- exactly - then a fine light rim inside, brighter along the top
    DL.R(fg, x - 1, y - 1, x + W + 1, y + H + 1, U4(0, 0, 0, 0.85 * A), r + 1, C.rall, 1.5);
    DL.RF(fg, x, y, x + W, y + H, U4(acc[1], acc[2], acc[3], A), r);
    local ew = math.max(3, math.floor(3 * sc));
    DL.RF(fg, x + ew, y, x + W, y + H, U4(0.033, 0.076, 0.145, A), r, rgt);
    DL.R(fg, x + 0.5, y + 0.5, x + W - 0.5, y + H - 0.5, U4(0.36, 0.33, 0.50, 0.55 * A), r, C.rall, 1);
    pcall(function()                                                 -- (the top rim: a touch of light, fading toward the ends)
        local c1, c0 = U4(1, 1, 1, 0.16 * A), U4(1, 1, 1, 0);
        DL.RFM(fg, x + r, y + 1, x + W / 2, y + 2, c0, c1, c1, c0);
        DL.RFM(fg, x + W / 2, y + 1, x + W - r, y + 2, c1, c0, c0, c1);
    end);
    local ix, iy = x + pad, y + pad;                                 -- the icon in its slot
    DL.RF(fg, ix, iy, ix + isl, iy + isl, U4(0.061, 0.141, 0.269, A), 6);
    DL.R(fg, ix, iy, ix + isl, iy + isl, U4(0.30, 0.28, 0.42, A), 6, C.rall, 1);
    local t = YUI_EQ_ICON and YUI_EQ_ICON(id) or nil;
    local ip = math.floor(3 * sc);
    if t then pcall(function() DL.I(fg, t.ptr, ix + ip, iy + ip, ix + isl - ip, iy + isl - ip, 0, 0, 1, 1, U4(1, 1, 1, A)); end); end
    local tx = ix + isl + 9 * sc;
    local ty = iy + (headh - textblock) / 2;
    C.atext(fg, tx, ty, name, { 1, 1, 1, A });
    imgui.SetWindowFontScale(fs * SM);
    for ri, row in ipairs(subrows) do C.atext(fg, tx, ty + lh + clh * (ri - 1), row, { 0.70, 0.64, 0.90, A }); end
    if pills > 0 then                                                -- RARE / EX
        local px_, py_ = tx, ty + lh + clh * #subrows + 6 * sc;
        imgui.SetWindowFontScale(fs * SM * 0.86);
        local plh = imgui.GetTextLineHeight();
        for _, pl in ipairs({ rare and { 'RARE', { 0.95, 0.76, 0.31 } } or nil, ex and { 'EX', { 0.76, 0.66, 1.0 } } or nil }) do
            if pl then
                local pw = imgui.CalcTextSize(pl[1]) + 14 * sc;
                DL.RF(fg, px_, py_, px_ + pw, py_ + plh + 2 * sc, U4(pl[2][1] * 0.28, pl[2][2] * 0.24, pl[2][3] * 0.30, A), (plh + 2 * sc) / 2);
                DL.T(fg, px_ + 7 * sc, py_ + 1 * sc, U4(pl[2][1], pl[2][2], pl[2][3], A), pl[1]);
                px_ = px_ + pw + 6 * sc;
            end
        end
        imgui.SetWindowFontScale(fs * SM);
    end
    if yy > 0 then                                                   -- a thin line, then the stats
        local ly_ = y + pad + headh + pad * 0.8;
        pcall(function() DL.RFM(fg, x + pad, ly_, x + W - pad, ly_ + 1, U4(0.40, 0.36, 0.60, A), U4(0.40, 0.36, 0.60, 0), U4(0.40, 0.36, 0.60, 0), U4(0.40, 0.36, 0.60, A)); end);
        local sy0 = ly_ + 1 + pad * 0.8;
        for _, L_ in ipairs(layout) do
            if L_.head then
                C.atext(fg, x + pad, sy0 + L_.y, L_.head, { 0.58, 0.54, 0.76, A });
            elseif L_.text then                                      -- (a wrapped sentence)
                C.atext(fg, x + pad, sy0 + L_.y, L_.text, { 0.82, 0.79, 0.92, A });
            else
                local bx, by = x + pad + L_.x, sy0 + L_.y;
                DL.RF(fg, bx, by, bx + L_.w, by + chh, U4(0.061, 0.141, 0.269, A), 5);
                local cx2 = bx + cpx;
                for _, pt in ipairs(L_.parts) do
                    if pt.gem then C.elem_gem(fg, cx2, by + chh / 2, isz / 2, pt.gem, A); cx2 = cx2 + isz + 3;
                    else DL.T(fg, cx2, by + cpy, U4(0.93, 0.92, 0.98, A), pt.t); cx2 = cx2 + imgui.CalcTextSize(pt.t); end
                end
            end
        end
    end
    imgui.SetWindowFontScale(fs);
    unsized(pushed);
end
-- The chat's ground, by how bright it is where you are (no options): darker in the snow, the desert and the sun, lighter
-- at night - from the zone, Vana'diel's time and the weather (the real pixels behind it can't be read cheaply here)
C.AMB = { v = 0.55, wx = 0 };
C.BRIGHT_ZONES = { [111] = true, [112] = true, [5] = true, [203] = true, [114] = true, [125] = true, [247] = true, [130] = true,
                   [178] = true, [119] = true, [120] = true, [24] = true, [25] = true };
function C.amb_alpha(dt)
    local A = C.AMB;
    local hr = math.floor((os.time() - 1009810800) * 25 / 3600) % 24;   -- (Vana'diel's hour)
    local b = (hr >= 7 and hr <= 16) and 0.6 or ((hr >= 20 or hr <= 4) and 0.25 or 0.45);
    local zid = 0;
    pcall(function() zid = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0) or 0; end);
    if C.BRIGHT_ZONES[zid] then b = b + 0.3; end
    local wx = A.wx or 0;
    if wx == 1 or wx == 12 or wx == 13 or wx == 16 or wx == 17 then b = b + 0.15;
    elseif wx == 3 or wx == 6 or wx == 7 or wx == 18 or wx == 19 then b = b - 0.1; end
    b = math.max(0, math.min(1, b));
    A.v = A.v + (b - A.v) * math.min(1, (dt or 0.016) * 0.5);       -- (changes slowly, never jumps)
    return 0.40 + 0.40 * A.v;
end
function C.weather_packet(e)                                         -- (0x057: the weather changed; 0x00A: a new zone)
    local w = nil;
    if e.id == 0x057 then w = struct.unpack('H', e.data, 0x08 + 1);
    elseif e.id == 0x00A then w = struct.unpack('H', e.data, 0x68 + 1); end
    if w and w >= 0 and w <= 19 then C.AMB.wx = w; end
end
function C.sbridge(x1, x2, y1, y2, fa, ea, rr, openL, openR, hx)      -- (the gear card anchored between the chats: the panel behind it, from x1 to x2 -
    if x2 - x1 < 1 then return; end                                  --  open on a side another panel goes on from; drawn behind the windows)
    local bg = imgui.GetBackgroundDrawList();
    if hx then                                                       -- (Hex link: the chats' fading panel, square - no border, no corners: the card's
        local c0, c1 = U4(0.035, 0.080, 0.153, hx[1]), U4(0.035, 0.080, 0.153, hx[2]);   --  pieces sit in the row as they are)
        DL.RFM(bg, x1, y1, x2, y2, c0, c0, c1, c1);
        return;
    end
    local rr2, fl = rr, C.rall;
    if openL and openR then rr2 = 0;
    elseif openL then fl = ImDrawFlags_RoundCornersRight or ImDrawCornerFlags_Right or 10;
    elseif openR then fl = ImDrawFlags_RoundCornersLeft or ImDrawCornerFlags_Left or 5; end
    DL.RF(bg, x1, y1, x2, y2, U4(0.035, 0.080, 0.153, fa), rr2, fl);
    if cfg.chat_border then                                          -- (its share of the one border: top and foot, a side where nothing goes on)
        local rx1, rx2 = openL and (x1 - 6) or x1, openR and (x2 + 6) or x2;
        local cx1, cx2 = openL and x1 or (x1 - 5), openR and x2 or (x2 + 5);
        local clp = pcall(function() bg:PushClipRect({ cx1, y1 - 5 }, { cx2, y2 + 5 }, true); end);
        for g = 3, 1, -1 do DL.R(bg, rx1 - g, y1 - g, rx2 + g, y2 + g, U4(1.0, 0.50, 0.03, 0.07 * ea), rr2 + g, fl, 2); end
        DL.R(bg, rx1 + 0.5, y1 + 0.5, rx2 - 0.5, y2 - 0.5, U4(1.0, 0.50, 0.03, 0.90 * ea), rr2, fl, 1.4);
        if clp then pcall(function() bg:PopClipRect(); end); end
    end
end
function C.sanc_on()                                                 -- (the gear card anchored between the chats: chat | third chat | gear | combat log)
    return cfg.strip_anchor == true and (cfg.equip_look or 'wheel') == 'strip' and cfg.strip_show ~= false and not cfg.chat_link_v;
end
function C.scard_w()                                                 -- (its width in the row of chats: the combat log goes after it)
    if C.sanc_on() and C.SCARD then return math.floor(C.SCARD[3] - C.SCARD[1] + 0.5); end
    return 0;
end
-- The chats' own place, kept: pushed onto the screen (the game telling a smaller size for a moment while you log in or zone, the
-- side-by-side chats slid over to fit), the place you put each one is remembered in the settings (cfg.chat_want), and it goes
-- back there once it fits again - pushed, it was saved as its new place and stayed there after logging back in (Integrity)
function C.cw_push(p, x, y, w, h)
    local W = type(cfg.chat_want) == 'table' and cfg.chat_want or {};
    cfg.chat_want = W;
    local ox, oy = tonumber(cfg[p .. 'x']) or 0, tonumber(cfg[p .. 'y']) or 0;
    local ow, oh = tonumber(cfg[p .. 'w']) or 600, tonumber(cfg[p .. 'h']) or 260;
    if not W[p] then W[p] = { x = ox, y = oy, w = ow, h = oh }; end
    x, y, w, h = math.floor(x or ox), math.floor(y or oy), math.floor(w or ow), math.floor(h or oh);
    cfg[p .. 'x'], cfg[p .. 'y'], cfg[p .. 'w'], cfg[p .. 'h'] = x, y, w, h;
    local t = W[p];
    t.sx, t.sy, t.sw, t.sh = x, y, w, h;                              -- (where it was pushed to: moved anywhere else - by you, a layout - your new place)
end
function C.chat_screen()                                             -- (the screen the chats are kept on: the size taken (C.screen), or the game's own size
    local W, H = C.screen();                                         --  now when that's smaller - a resolution switch is taken after 3 seconds, and until
    local lw, lh = C.res_now();                                      --  then the chats were kept on the old, bigger screen: gone, Crobat / Integrity)
    if lw >= 320 and lh >= 240 and C.scr_auto() then W, H = math.min(W, lw), math.min(H, lh); end
    return W, H;
end
function C.scr_auto()                                                -- (GENERAL > Screen size on Automatic: a size picked by the player is theirs - ImGui
    return cfg.screen_mode ~= 'imgui' and cfg.screen_mode ~= 'big';  --  bigger than the game's window, the chat was held 5 % above the bottom - Ramtough)
end
function C.chat_home()                                               -- (/yui chat home: every chat back at the screen's bottom left, the size it had - for a lost one)
    local W, H = C.chat_screen();
    cfg.chat_want = nil;
    cfg.chat_link_v = false;
    local cw_ = math.min(tonumber(cfg.chat_w) or 620, math.floor(W * 0.45));
    local ch_ = math.min(tonumber(cfg.chat_h) or 260, math.floor(H * 0.4));
    cfg.chat_w, cfg.chat_h = cw_, ch_;
    cfg.chat_x, cfg.chat_y = 20, math.floor(math.max(40, (H - ch_) / 2));   -- (the middle of the left side, not the bottom: a game window taller than the
                                                                     --  monitor hides its bottom, and a chat put there stayed gone - Crobat)
    if cfg.chat_split and not cfg.chat_link then cfg.chat2_x, cfg.chat2_y = math.floor(20 + cw_ + 12), cfg.chat_y; end
    if cfg.chat3 and not cfg.chat3_link then cfg.chat3_x, cfg.chat3_y = 20, math.max(0, cfg.chat_y - (tonumber(cfg.chat3_h) or 260) - 44); end
    for i = 1, 3 do if cw[i] then cw[i].relink = true; end end
    WATCH.move = 3;
    pcall(save);
    msg('The chats are back on the left of the screen. Still gone? Type /omni screen and paste what it copies in Discord.');
end
function C.cw_back(p)                                                -- (each frame, before the chat is placed: its own place put back, to be pushed again if
    local W = cfg.chat_want;                                         --  it still doesn't fit)
    local t = type(W) == 'table' and W[p] or nil;
    if not t then return; end
    local function d(a, b) return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) > 1; end
    if t.sx == nil or d(cfg[p .. 'x'], t.sx) or d(cfg[p .. 'y'], t.sy) or d(cfg[p .. 'w'], t.sw) or d(cfg[p .. 'h'], t.sh) then
        W[p] = nil;                                                  -- (it fitted last time, or you moved it: nothing to put back)
        return;
    end
    cfg[p .. 'x'], cfg[p .. 'y'], cfg[p .. 'w'], cfg[p .. 'h'] = t.x, t.y, t.w, t.h;
end
function C.chat_chain()                                              -- (the chats joined side by side, left to right: the chat, the combat log anchored
    local t = { 1 };                                                 --  beside it, the third chat joined; nil when it's only one)
    if cfg.chat_split and cfg.chat_link and not cfg.chat_link_v then t[#t + 1] = 2; end
    if cfg.chat3 and cfg.chat3_link then t[#t + 1] = 3; end
    if #t < 2 then return nil; end
    local px = { 'chat_x', 'chat2_x', 'chat3_x' };
    table.sort(t, function(a, b) return (tonumber(cfg[px[a]]) or 0) < (tonumber(cfg[px[b]]) or 0); end);
    return t;
end
function C.chat_strip()                                              -- (the chats joined side by side: on the chat's left? - true when there's no room on
    local W = C.screen() or 1920;                                    --  its right; no room on either side: the chat slides over so they all fit, whole)
    local tw, cx = tonumber(cfg.chat_w) or 620, tonumber(cfg.chat_x) or 20;
    local rest = ((cfg.chat3 and cfg.chat3_link) and math.max(200, tonumber(cfg.chat3_w) or 460) or 0)
        + ((cfg.chat_split and cfg.chat_link and not cfg.chat_link_v) and ((C.scard_w() > 0) and 200 or tw) or 0) + C.scard_w();
    if rest == 0 or cx + tw + rest <= W then return false; end
    if cx - rest >= 0 then return true; end
    C.cw_push('chat_', math.max(0, W - tw - rest));
    cw[1].relink = true;
    return false;
end
function C.c3_free()                                                 -- (the third chat let go: up above the chats, clear of the combat log coming back)
    if not cfg.chat3_link then
        cfg.chat3_y = math.floor(math.max(0, (tonumber(cfg.chat_y) or 720) - (tonumber(cfg.chat3_h) or 260) - 44));
        cw[3].relink = true;
    end
    save();
end
function C.chat_copy(e, itip)                                        -- (CHAT: a click on a line - not a drag - copies its words, without the time)
    local P = C.CPY or {};
    C.CPY = P;
    local mx, my = imgui.GetMousePos();
    local fc = tonumber(imgui.GetFrameCount and imgui.GetFrameCount()) or os.clock();
    local first = P.fc ~= fc;                                        -- (called once per chat window each frame: only the one under the mouse counts)
    P.fc = fc;
    if imgui.IsMouseClicked(0) then
        if first then P.e = nil; end
        if e and not itip then P.e, P.x, P.y = e, mx, my; end
    elseif imgui.IsMouseReleased(0) and P.e and e == P.e then
        local pe = P.e;
        P.e = nil;
        if math.abs(mx - (P.x or mx)) < 4 and math.abs(my - (P.y or my)) < 4 then
            local t = tostring(pe.text or pe.raw or '');
            if (pe.tslen or 0) > 0 and #t > pe.tslen then t = t:sub(pe.tslen + 1); end
            t = t:gsub('\1', '{'):gsub('\2', '}'):gsub('[%z\3-\31]', ''):gsub('^%s+', ''):gsub('%s+$', '');
            if t ~= '' then
                local out = t;
                if YUI_JP then pcall(function() local r = vana.encoding.to_shift_jis(t); if type(r) == 'string' then out = r; end end); end
                local ok = pcall(vana.system.set_clipboard, out);
                if ok then pe.flash = os.clock(); P.msg_t, P.mx, P.my = os.clock(), mx, my; end
            end
        end
    end
    if first and P.msg_t and os.clock() - P.msg_t < 1.0 then         -- ("Copied" by the mouse, a moment)
        local fg = imgui.GetForegroundDrawList();
        local a = 1 - math.max(0, (os.clock() - P.msg_t) - 0.6) / 0.4;
        local tw = tonumber((imgui.CalcTextSize(JP.t('Copied')))) or 40;   -- [JP]
        DL.RF(fg, P.mx + 12, P.my - 22, P.mx + 22 + tw, P.my - 2, U4(0.034, 0.078, 0.149, 0.9 * a), 5);
        DL.T(fg, P.mx + 17, P.my - 20, U4(1, 1, 1, a), JP.t('Copied'));   -- [JP]
    end
end
do
    local plain_ = chat_line;                                        -- (Pearl: black letters)
    chat_line = function(...) OMNI_THEME.chat = true; local ok_, e_ = pcall(plain_, ...); OMNI_THEME.chat = false; if not ok_ then error(e_, 0); end end;
end
chat_line = YUI_NOTINT(chat_line);                                  -- (the chat's words and feeds: their channels' own colours, whatever the theme)
do local plain_ = C.feed_draw; C.feed_draw = function(...) OMNI_THEME.chat = true; local ok_, r_ = pcall(plain_, ...); OMNI_THEME.chat = false; if not ok_ then error(r_, 0); end return r_; end; end
C.feed_draw = YUI_NOTINT(C.feed_draw);
local function draw_chat(n)
    if n == 1 then
        local sig = tostring(cfg.chat_time) .. tostring(cfg.chat_time_sec) .. tostring(cfg.chat_time_12) .. tostring(cfg.chat_time_case);
        if sig ~= C.tssig then if C.tssig then pcall(C.ts_rebuild); end C.tssig = sig; end
    end
    if n == 1 then C.bigchat = false; end
    if n == 1 and cfg.cm_v1 == nil then                              -- (once, with Main chat shows: a third chat already on keeps its picks out of the main one)
        cfg.cm_v1 = true;
        if cfg.chat3 then for _, q in ipairs(C.C3) do if cfg['c3_' .. q[1]] == true then cfg['cm_' .. q[1]] = false; end end end
    end
    if not cfg.chat or (n == 2 and not cfg.chat_split) or (n == 3 and not cfg.chat3) then return; end
    if C.GM and C.GM.over and not (n == 1 and legacy.pad.big) and not C.mb_typing() then   -- (a weapon skill, magic or item list open over it: the list comes first)
        local q_ = (n == 1) and 'chat_' or ((n == 2) and 'chat2_' or 'chat3_');
        local oko_, un_ = pcall(C.GM.over, tonumber(cfg[q_ .. 'x']) or 20, tonumber(cfg[q_ .. 'y']) or 700, tonumber(cfg[q_ .. 'w']) or 600, tonumber(cfg[q_ .. 'h']) or 260);
        if oko_ and un_ then return; end
    end
    if n == 2 and legacy.pad.big then return; end                    -- (the big chat is open: the combat log shows inside it, as a tab)
    if CHATFLAGS == nil then
        CHATFLAGS = bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoScrollbar,
            ImGuiWindowFlags_NoScrollWithMouse, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoBackground,
            ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoSavedSettings,
            ImGuiWindowFlags_NoBringToFrontOnFocus);
    end
    local p = (n == 1) and 'chat_' or ((n == 2) and 'chat2_' or 'chat3_');
    local st, log = cw[n], logs[(n == 3) and 1 or n];                -- (the third chat: the chat's lines it takes)
    if not (st.grab and imgui.IsMouseDown(0)) then pcall(C.cw_back, p); end   -- (pushed onto the screen before: its own place first)
    if n == 3 and (tonumber(cfg.chat3_x) or -1) < 0 then              -- (first time: beside the chats, at their bottom - no room there: above the chat)
        local SW_ = C.screen();
        local r_ = (tonumber(cfg.chat_x) or 20) + (tonumber(cfg.chat_w) or 620);
        if cfg.chat_split then r_ = math.max(r_, (tonumber(cfg.chat2_x) or 0) + (tonumber(cfg.chat2_w) or 520)); end
        local w3, h3 = tonumber(cfg.chat3_w) or 460, tonumber(cfg.chat3_h) or 260;
        if r_ + 12 + w3 <= SW_ then
            cfg.chat3_x = math.floor(r_ + 12);
            cfg.chat3_y = math.floor((tonumber(cfg.chat_y) or 720) + (tonumber(cfg.chat_h) or 260) - h3);
        else
            cfg.chat3_x = math.floor(tonumber(cfg.chat_x) or 20);
            cfg.chat3_y = math.floor(math.max(0, (tonumber(cfg.chat_y) or 720) - h3 - 44));   -- (clear of YUNA UI on the chat's top edge)
        end
        st.relink = true;
    end
    if n == 2 and cfg.chat_link then                                 -- anchored: the combat log sits right beside the chat, the same size,
        local tw, th = tonumber(cfg.chat_w) or 620, tonumber(cfg.chat_h) or 260;   -- its edges lined up, and follows it when it moves
        local cx_, cy_ = tonumber(cfg.chat_x) or 20, tonumber(cfg.chat_y) or 700;
        local W, H = C.screen();                                     -- (the chats' own screen size, as the third chat's and the keep-on-screen use)
        W, H = W or 1920, H or 1080;
        local w3 = (cfg.chat3 and cfg.chat3_link) and math.max(200, tonumber(cfg.chat3_w) or 460) or 0;   -- (the third chat joined: between them)
        local nx, ny = cx_ + tw + w3 + C.scard_w(), cy_;             -- (edge to edge: one panel - the gear card between them, anchored)
        if cfg.chat_link_v then                                      -- (the anchor's 2nd click: on top of the chat, or under it if there's no room)
            nx, ny = cx_, cy_ - th;
            if ny < 0 then ny = cy_ + th; end
        elseif C.chat_strip() then nx = cx_ - tw - w3;               -- (no room on its right: on its left)
        else nx = (tonumber(cfg.chat_x) or cx_) + tw + w3 + C.scard_w(); end   -- (the chat may have slid over to make room)
        cfg.chat2_w, cfg.chat2_h = tw, th;
        if C.scard_w() > 0 and not cfg.chat_link_v then              -- (the gear card in the row: the combat log takes the room left on the screen)
            cfg.chat2_w = math.floor(math.max(200, math.min(tw, W - nx)));
        end
        cfg.chat2_x, cfg.chat2_y = math.floor(nx), math.floor(ny);
        st.relink = true;
    end
    if n == 3 and cfg.chat3_link then                                -- anchored: the third chat right beside the chat (the combat log, anchored beside it,
        local th = tonumber(cfg.chat_h) or 260;                      --  after it: chat | third chat | combat log) - the same height, its own width;
        local cx_, cy_ = tonumber(cfg.chat_x) or 20, tonumber(cfg.chat_y) or 700;   --  no room on the right: on the left
        local tw = tonumber(cfg.chat_w) or 620;
        local w3 = math.max(200, tonumber(cfg.chat3_w) or 460);
        local left_ = C.chat_strip();
        cx_ = tonumber(cfg.chat_x) or cx_;                           -- (the chat may have slid over to make room)
        local nx = left_ and (cx_ - w3) or (cx_ + tw);
        cfg.chat3_h = th;
        cfg.chat3_x, cfg.chat3_y = math.floor(nx), math.floor(cy_);
        st.relink = true;
    end
    local w, h = math.max(200, tonumber(cfg[p .. 'w']) or 600), math.max(80, tonumber(cfg[p .. 'h']) or 260);
    do                                                               -- (never bigger than most of the screen: one as tall as the screen
        local SW_, SH_ = C.screen();                                 --  was held on it - stuck, and could no longer be moved)
        if SW_ and SW_ > 200 and SH_ and SH_ > 200 then
            local mw, mh = math.floor(SW_ * 0.9), math.floor(SH_ * 0.8);
            if w > mw or h > mh then w, h = math.min(w, mw), math.min(h, mh); C.cw_push(p, nil, nil, w, h); end
        end
    end
    local big = (n == 1) and legacy.pad.big;                         -- (the pad's big chat: Triangle, then X)
    if n == 1 then C.bigchat = big; end
    if big then
        local SW, SH = C.screen();
        local bw = math.floor(math.max(math.min(w, SW - 40), SW * 0.55));
        local bh = math.floor(SH * 0.70);
        local bx = math.floor((SW - bw) / 2);
        local by = SH - bh - math.max(6, math.floor(SH * 0.01));      -- (sits on the bottom of the screen, any resolution)
        imgui.SetNextWindowPos({ bx, by }, ImGuiCond_Always);
        w, h = bw, bh;
        st.wasbig = true;
    else
        if st.wasbig then st.wasbig, st.relink = nil, true; end      -- (back to its own size and place)
        do                                                           -- (kept whole on the screen: dragged past the bottom, its tabs were hidden)
            local SW_, SH_ = C.chat_screen();
            local ox_, oy_ = tonumber(cfg[p .. 'x']) or 20, tonumber(cfg[p .. 'y']) or 700;
            local nx_ = math.max(0, math.min(SW_ - w, ox_));
            local ny_ = math.max(0, math.min(SH_ - h, oy_));
            if nx_ ~= ox_ or ny_ ~= oy_ then C.cw_push(p, nx_, ny_); st.relink = true; end
        end
        local sx_, sy_ = tonumber(cfg[p .. 'x']) or 20, tonumber(cfg[p .. 'y']) or 700;
        local moved_ = st.seen and (math.abs(st.seen[1] - sx_) > 0.5 or math.abs(st.seen[2] - sy_) > 0.5);   -- (its place changed while it wasn't drawn - a mode
        if st.grab and not imgui.IsMouseDown(0) then st.grab = nil; end   -- (held with the mouse: never put back while you hold it - see plain_window)
        if C.DD and imgui.IsMouseDown(0) then                        -- (/yui dragdebug: the chats too)
            local dk_ = p .. 'x';
            C.dd_note(dk_, 'n');
            if st.grab then C.dd_note(dk_, 'grab'); end
            if WATCH.move > 0 then C.dd_note(dk_, 'all'); end
            if st.relink then C.dd_note(dk_, 'one'); end
            if moved_ then C.dd_note(dk_, 'moved'); end
            if cfg.locked then C.dd_note(dk_, 'nomove'); end
        end
        imgui.SetNextWindowPos({ sx_, sy_ }, (not st.grab and (WATCH.move > 0 or st.relink or moved_ or st.seen == nil)) and ImGuiCond_Always or ImGuiCond_FirstUseEver);   --  switch, the wave not on it yet: it goes there, not back; its first draw since loading: where the settings say)
    end
    st.relink = false;                                               -- (resized by its linked twin: placed again, its bottom kept)
    imgui.SetNextWindowSize({ w, h }, ImGuiCond_Always);
    local flags = CHATFLAGS;
    if cfg.locked or (n == 2 and cfg.chat_link) or (n == 3 and cfg.chat3_link) then flags = bit.bor(flags, ImGuiWindowFlags_NoMove); end   -- (anchored: it moves with the chat)
    if big then                                                      -- (the big chat sits on top of everything: bars, damage...)
        flags = bit.band(flags, bit.bnot(ImGuiWindowFlags_NoBringToFrontOnFocus));
        pcall(imgui.SetNextWindowFocus);
    end
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    if imgui.Begin((n == 1) and 'OmniUI Chat##yui_chat' or ((n == 2) and 'OmniUI Combat##yui_chat2' or 'OmniUI Chat 3##yui_chat3'), { true }, flags) then
        pcall(function()                                             -- (where it is, for the guide's box)
            local wx_, wy_ = imgui.GetWindowPos();
            local ww_, wh_ = imgui.GetWindowSize();
            C.CHATR = C.CHATR or {};
            C.CHATR[n] = { wx_, wy_, ww_, wh_, os.clock() };
        end);
        if not big and imgui.IsWindowHovered() and imgui.IsMouseClicked(0) then st.grab = true; end   -- (taken with the mouse)
        local dl = imgui.GetWindowDrawList();
        local x, y = imgui.GetWindowPos();
        local now = os.clock();
        -- the mouse over it lights it up (smoothly); away, it fades back to just the newest lines
        local hov = imgui.IsWindowHovered(ImGuiHoveredFlags_AllowWhenBlockedByActiveItem or 0) or imgui.IsWindowFocused() and imgui.IsMouseDown(0);
        local typing = (n == 1 and cfg.chat_typing ~= false) and typing_now() or nil;   -- you're typing: it shows it (CHAT tab)
        if n == 1 then C.CH1_T = os.clock(); if typing then C.TYPE_T = C.CH1_T; end end   -- (C.input_tick: the game's own bar isn't needed)
        st.hovraw = hov;
        local linked = cfg.chat_link and cfg.chat_split and n ~= 3;   -- (the chat and the combat log anchored)
        local other = cw[(n == 1) and 2 or 1];
        local chain = C.chat_chain();                                -- (the chats joined side by side, left to right; this one's place in it)
        local pos_, sm_ = nil, {};
        if chain then
            for k_, v_ in ipairs(chain) do if v_ == n then pos_ = k_; end end
            if pos_ then for _, v_ in ipairs(chain) do if v_ ~= n then sm_[#sm_ + 1] = cw[v_]; end end end
        end
        local hovx = hov or (linked and other.hovraw) or false;     -- (anchored: the mouse over either lights both)
        for _, o_ in ipairs(sm_) do if o_.hovraw then hovx = true; end end
        local want = (hovx or typing or C.chat_lit_all or st.scroll > 0) and 1 or 0;
        st.hv = st.hv + (want - st.hv) * math.min(1, (imgui.GetIO().DeltaTime or 0.016) * 8);
        if n == 1 then                                               -- CHAT > Back to All when it closes: a tab picked in the full screen chat
            if legacy.pad.big then st.was_open = true;               --  (Say, Party, Shout...) goes back to All as it closes - command results
            elseif st.was_open then                                  --  (/find...) show again; a tab picked anywhere else stays
                st.was_open = false;
                if cfg.chat_tab_reset ~= false and (tonumber(cfg.chat_tab) or 1) ~= 1 then cfg.chat_tab = 1; save(); end
            end
        end
        local sl_, sr_ = false, false;                               -- (joined side by side: another chat on its left / on its right)
        if pos_ then sl_, sr_ = pos_ > 1, pos_ < #chain; end
        -- The chat's one look (no options): a soft dark ground with no edges, behind the newest lines when it's at rest (a
        -- little darker for a moment when a line arrives), growing to the whole chat when it's lit (the mouse over it,
        -- typing, scrolling). Readable on grass, snow or sand, and never a box.
        do
            local x, w = x, w;                                       -- (joined side by side, overlapping the one on its left by a few pixels: the
            if sl_ and chain and pos_ then                           --  panel starts at that one's right edge - two dark panels over each other
                local ln_ = chain[pos_ - 1];                         --  showed as a darker band where they meet)
                local pre_ = (ln_ == 1) and 'chat' or ('chat' .. tostring(ln_));
                local lx_, lw_ = tonumber(cfg[pre_ .. '_x']), tonumber(cfg[pre_ .. '_w']);
                if lx_ and lw_ and lx_ + lw_ > x and lx_ + lw_ < x + w - 20 then w = x + w - (lx_ + lw_); x = lx_ + lw_; end
            end
            local lg_ = logs[(n == 2) and 2 or 1];
            local last = (lg_ and lg_[#lg_] and (lg_[#lg_].t0 or lg_[#lg_].t)) or -99;
            if n == 3 then last = st.last3 or -99; end               -- (the third chat: its own newest line)
            local pulse = math.max(0, 1 - (now - last) / 2.5);
            st.pulse = pulse;
            local uh = st.used_h or 0;
            local othv = linked and cfg.chat_link_v and (((other.used_h or 0) > 0) or (other.hv or 0) > 0.02);   -- (the linked one shows a panel too: they join; empty, this one stands alone)
            local oth = othv or false;
            for _, o_ in ipairs(sm_) do if (o_.used_h or 0) > 0 or (o_.hv or 0) > 0.02 then oth = true; end end
            if #sm_ > 0 and ((st.used_h or 0) > 0 or (st.hv or 0) > 0.02) then oth = true; end   -- (joined: one with lines is enough - the empty one beside it still
                                                                     --  shows its panel, so the corners where they meet stay square: one shape)
            if linked and cfg.chat_link_v and C.clear_on() then      -- (anchored one on top of the other: the top one's panel as tall as
                local me_y = tonumber(cfg[(n == 1) and 'chat_y' or 'chat2_y']) or 0;   --  its own lines; the bottom one's whole height when the top
                local ot_y = tonumber(cfg[(n == 1) and 'chat2_y' or 'chat_y']) or 0;   --  one has lines - so they always meet, no gap between them)
                if ot_y < me_y and (other.used_h or 0) > 0 then uh = h; end
                pulse = math.max(pulse, other.pulse or 0);
            elseif #sm_ > 0 and (not C.clear_on() or oth) then        -- (joined, with lines: the same height and strength, so where they meet
                for _, o_ in ipairs(sm_) do                           --  there's no step and no seam)
                    uh = math.max(uh, o_.used_h or 0);
                    pulse = math.max(pulse, o_.pulse or 0);
                end
            end
            local gh = math.min(h, uh + 26);
            if cfg.chat_full and C.clear_on() then gh = h; end          -- (CHAT > Panel always full size: its whole size, lines or not)
            local gy = y + (h - gh) * (1 - st.hv);
            if C.clear_on() then                                     -- (clear: a dark rounded panel, so the words read on any ground)
                local A = math.max(0, math.min(1, tonumber(cfg.chat_panel_a) or 0.72));
                if (gh > 30 or st.hv > 0.02) and not big then        -- (the big chat has its own panel)
                    local sjl_, sjr_, sjc_ = false, false, nil;      -- (the gear card anchored between the chats: this panel joined to it on a side -
                    if C.sanc_on() and C.SCARD then                  --  that side square, no corner cut, the panel running on behind the card)
                        local c_ = C.SCARD;
                        if gy < c_[4] and y + h > c_[2] then
                            if math.abs(c_[1] - (x + w)) < 16 then sjr_, sjc_ = true, c_; end
                            if math.abs(c_[3] - x) < 16 then sjl_, sjc_ = true, c_; end
                        end
                    end
                    local sl_, sr_, oth = sl_ or sjl_, sr_ or sjr_, oth or sjl_ or sjr_;
                    C.CPAN = C.CPAN or {};
                    C.CPAN[n] = { x, gy, x + w, y + h, os.clock() };
                    local fl = C.rall;                               -- (round corners; linked side by side: only the outer ones, so the two read as one panel;
                    local rr = 0;                                    -- (square, as every OmniUI piece)
                    if not oth then                                  --  the other one empty: all four)
                    elseif sl_ and sr_ then rr = 0;                  -- (the middle one of three: square)
                    elseif sl_ then fl = ImDrawFlags_RoundCornersRight or ImDrawCornerFlags_Right or 10;
                    elseif sr_ then fl = ImDrawFlags_RoundCornersLeft or ImDrawCornerFlags_Left or 5; end
                    if linked and cfg.chat_link_v then               -- (linked one on top of the other: only the corners away from the other one)
                        local me_y = tonumber(cfg[(n == 1) and 'chat_y' or 'chat2_y']) or 0;
                        local ot_y = tonumber(cfg[(n == 1) and 'chat2_y' or 'chat_y']) or 0;
                        if ot_y < me_y then fl = ((other.used_h or 0) > 0) and (ImDrawFlags_RoundCornersBottom or ImDrawCornerFlags_Bot or 12) or C.rall;   -- (the top one empty: all round)
                        else fl = othv and (ImDrawFlags_RoundCornersTop or ImDrawCornerFlags_Top or 3) or C.rall; end
                    end
                    local first_ = not oth or not (sl_ or (linked and cfg.chat_link_v and (tonumber(cfg[(n == 1) and 'chat2_y' or 'chat_y']) or 0) < (tonumber(cfg[(n == 1) and 'chat_y' or 'chat2_y']) or 0)));
                    local pfill = U4(0.035, 0.080, 0.153, math.min(1, A * (0.92 + 0.08 * pulse + 0.10 * st.hv)));
                    local kc = 18;                                   -- (Hex link: the top left corner cut at 45 degrees, as its frames' corners - big enough to read)
                    local mir = sl_ or (not sr_ and (x + w / 2) > (C.screen() / 2));   -- (a chat on the right of the screen, or the right one of two
                                                                     --  side by side: its top right corner cut - the two mirrored)
                    ;
                    DL.RF(dl, x, gy, x + w, y + h, pfill, rr, fl); kc = 0;
                    if cfg.chat_border then          -- (CHAT > Panel border, Vex: a fine edge in the map's colours - as the minimap and gear)
                        local ea_ = math.min(1, A + 0.25) * (0.75 + 0.25 * st.hv);   -- (the gear card's own edge: lavender violet, a soft violet glow round it)
                        local ec_ = U4(1.0, 0.50, 0.03, 0.90 * ea_);
                        local rx1, rx2, ry1, ry2 = x, x + w, gy, y + h;   -- (joined: each panel draws its share of one frame - the rect runs past a joined side,
                        if (oth and sl_) or sjl_ then rx1 = x - 6; end   --  clipped exactly at its own edge: the top and foot lines meet the next panel's,
                        if (oth and sr_) or sjr_ then rx2 = x + w + 6; end   --  no edge between them)
                        if linked and cfg.chat_link_v and othv then
                            local me_y = tonumber(cfg[(n == 1) and 'chat_y' or 'chat2_y']) or 0;
                            local ot_y = tonumber(cfg[(n == 1) and 'chat2_y' or 'chat_y']) or 0;
                            if ot_y < me_y then ry1 = gy - 6; else ry2 = y + h + 6; end
                        end
                        local jl_, jr_ = (oth and sl_) or sjl_, (oth and sr_) or sjr_;
                        local cx1_ = jl_ and x or (x - 1);
                        local cx2_ = jr_ and (x + w) or (x + w + 1);
                        if not jl_ then cx1_ = cx1_ - 4; end            -- (room for the glow outside)
                        if not jr_ then cx2_ = cx2_ + 4; end
                        local clp_ = pcall(function() dl:PushClipRect({ cx1_, gy - 5 }, { cx2_, y + h + 5 }, true); end);
                        for g = 3, 1, -1 do DL.R(dl, rx1 - g, ry1 - g, rx2 + g, ry2 + g, U4(1.0, 0.50, 0.03, 0.07 * ea_), rr + g, fl, 2); end
                        DL.R(dl, rx1 + 0.5, ry1 + 0.5, rx2 - 0.5, ry2 - 0.5, ec_, rr, fl, 1.4);
                        if clp_ then pcall(function() dl:PopClipRect(); end); end
                    end
                    if sjc_ then                                     -- (the panel's share behind the gear card: the one on its left draws it to the
                        local fa_ = math.min(1, A * (0.92 + 0.08 * pulse + 0.10 * st.hv));   --  next chat (or the card's edge); with none on its left, the one on its right)
                        ;
                        local ea2_ = math.min(1, A + 0.25) * (0.75 + 0.25 * st.hv);
                        local now_ = os.clock();
                        local function chat_at(ex)                   -- (another chat's panel edge within reach of ex)
                            for m_, q_ in pairs(C.CPAN or {}) do
                                if m_ ~= n and now_ - q_[5] < 0.5 and q_[2] < y + h and q_[4] > gy then
                                    if math.abs(q_[1] - ex) < 16 then return q_[1], 'l'; end
                                    if math.abs(q_[3] - ex) < 16 then return q_[3], 'r'; end
                                end
                            end
                            return nil;
                        end
                        if sjr_ then
                            local rx_ = chat_at(sjc_[3]);
                            pcall(C.sbridge, x + w, rx_ or sjc_[3], gy, y + h, fa_, ea2_, rr, true, rx_ ~= nil, false);
                        elseif sjl_ and not chat_at(sjc_[1]) then
                            pcall(C.sbridge, sjc_[1], x, gy, y + h, fa_, ea2_, rr, false, true, false);
                        end
                    end
                end
            elseif (gh > 30 or st.hv > 0.02) and not big then        -- (classic: the soft shade, darker where the game is bright)
                C.soft_ground(dl, x, gy, w, (y + h) - gy, math.min(1, C.amb_alpha(imgui.GetIO().DeltaTime) + 0.15 * pulse + 0.30 * st.hv), sl_, sr_);
            end
        end
        if big then                                                  -- the pad's big chat: a panel like the game's full log
            DL.RF(dl, x, y, x + w, y + h, U4(0.035, 0.080, 0.153, 0.92), 10, C.rall);   -- (the chat's own panel, rounded; no edge, no corners)
            pcall(C.big_help, dl, x + w - 12, y + 10);               -- (a small HELP at the top right: the buttons guide on hover)
        end
        st.vis_n = 0;
        pcall(C.items_index);                                         -- (the game's item names, read a little each frame until done)
        local itip = nil;                                            -- (an item icon under the mouse: its card, after the text)
        local hov_e = nil;                                           -- (the line under the mouse: a click copies it)
        -- the text, from the bottom up
        local size = (tonumber(cfg.chat_size) or 16) * YUI_GS();   -- (CHAT > Size, times GENERAL > Size of everything)
        local pushed = sized(C.chat_kind(), (JP.chat_size and JP.chat_size(size)) or size);   -- [JP] (CHAT > TEXT > Font)
        local lh = imgui.GetTextLineHeight() + math.max(0, math.min(16, tonumber(cfg.chat_gap) or 6));   -- CHAT > Line spacing
        local pad = 12;
        local bar = math.floor(((JP.chat_size and JP.chat_size(size)) or size) * 1.5 + 6);   -- [JP]                       -- room for the tabs (the combat window's label)
        local maxw = w - pad * 2;
        C.iclip({ x, y }, { x + w, y + h }, true);
        local tk = 1 - (1 - math.max(0, math.min(1, st.hv))) ^ 3;
        if cfg.chat_tabs_always and n == 1 and not big then tk = 1; end   -- (CHAT > Always show tabs: their room stays open)    -- (the tabs' room opens only while it's lit - the mouse over it,
        local barv = bar * tk;                                       --  typing - and the lines slide up; at rest they go to the bottom)
        local ly = y + h - pad - lh - barv;
        local type_h = typing and (lh + 10) or 0;                     -- room for the typing line above the tabs
        ly = ly - type_h;
        local skip = st.scroll;
        local hold, fade = tonumber(cfg.chat_hold) or 12, 3;
        local bright = 1.4;                                          -- (the chat's brightness: fixed, Yunas's own setting)
        local tab = (n == 1) and (tonumber(cfg.chat_tab) or 1) or 1;
        local only = nil;                                            -- (the big chat: 'combat' = only battle lines, 'talk' = none)
        if n == 1 and not big then                                   -- (a hidden tab picked before: back to All)
            local nm_ = (tab == C.CHAT_COMBAT) and 'Combat' or (CHANNELS[tab] and CHANNELS[tab][1]);
            if not nm_ or not C.tab_on(nm_) then tab = 1; end
            if tab == C.CHAT_COMBAT then                             -- (the Combat tab: the combat log - its own window's lines when split)
                if cfg.chat_split then log = logs[2]; else only = 'combat'; end
                tab = 1;
            elseif tab == 1 and not cfg.chat_split and cfg.chat_combat == 'tab' then only = 'talk'; end   -- (All without the battle: it's in the Combat tab)
        end
        if big then
            if legacy.pad.combat then
                if cfg.chat_split then log = logs[2]; else only = 'combat'; end
                tab = 1;
            elseif not cfg.chat_split then only = 'talk';
            elseif logs[2] then log = C.merge_logs(logs[1], logs[2]); end   -- (its All: everything - the combat log's lines in among the rest)
        end
        local CL;                                                    -- (clear look: the time column, the indent, the space between messages)
        if C.clear_on() then
            CL = { gap = math.max(0, math.min(14, tonumber(cfg.chat_msg_gap) or 5)), extra = 0, tsk = 0.78 };
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * CL.tsk);
            local sample = cfg.chat_time and (C.ts_text(os.time()):gsub('[%[%]]', ''):match('^%s*(.-)%s*$')) or nil;
            CL.tw = sample and ((tonumber((imgui.CalcTextSize(sample))) or 0) + 8) or 0;   -- (the time's column: as wide as the time)
            CL.sh = imgui.GetTextLineHeight();
            imgui.SetWindowFontScale(fs);
            CL.ind = 3 + 7 + CL.tw;                                  -- (the bar, a little room, the time)
        end
        local i = #log;
        local rown, vrows = 0, 0;                                    -- (vrows: the rows still showing at rest - the ground's height)                                              -- (rows drawn so far, from the bottom: at rest the newest 3 show, 2 more fade)
        while i >= 1 and ly > y - lh do
            local e = log[i];
            if tab ~= 1 and TAB_OF[e.mode or 0] ~= tab then i = i - 1; goto next_line; end
            if tab == 1 and e.motd then i = i - 1; goto next_line; end   -- (a linkshell's message of the day: in its own tab, not All)
            if tab == 1 and e.mode == C.ROE_MODE and not cfg.chat_roe_all then i = i - 1; goto next_line; end   -- (RoE: only in its own tab - unless CHAT > Records of Eminence in All)
            if only and ((only == 'combat') ~= C.is_fight(e)) then i = i - 1; goto next_line; end
            if n == 3 then                                           -- (CHAT > Third chat: only the channels picked for it...)
                if not C.c3_has(e) then i = i - 1; goto next_line; end
            elseif n == 1 and tab == 1 and not big and only ~= 'combat' and not C.cm_has(e) then i = i - 1; goto next_line; end   -- (CHAT > Main chat shows)
            do
            local keep = cfg.chat_fade_old == false or cfg['chat_fade_w' .. n] == false;   -- CHAT > Fade when idle (and that window's own switch): on, a line shows for 'Lines stay for' then fades
            local lt = keep and 1 or math.max(0, math.min(1, 1 - ((now - (e.t or now)) - hold) / fade));   --  away, shade and all (the chat
            local life = lt;                                         --  clears when nobody writes); off, every line stays
            local vis = math.max(st.hv, life);
            if vis <= 0.01 and skip <= 0 then break; end            -- older lines are all faded out
            local lines, bts = nil, nil;
            if e.feed then                                           -- (a combat-feed line: drawn by C.feed_draw, a row for the spell
                pcall(C.feed_fit, dl, e, maxw - (CL and CL.ind or 0), CL and true or false);   --  and each further target it hit - split in two when too wide)
                lines = {};
                for r_ = 1, C.feed_rows(e) do lines[r_] = e.text; end
                if CL and e.tpre then bts = (e.tpre:gsub('[%[%]]', ''):match('^%s*(.-)%s*$')); end
            elseif CL then lines, bts = C.wrapb(e, maxw - CL.ind, size);
            else lines = C.wrapc(e, maxw, size); end
            local drew = false;
            local age = (cfg.chat_anim ~= false) and (now - (e.t0 or -99)) or 99;   -- CHAT > Animated lines: slides in, then settles
            local slide, ain = 0, 1;
            if age < 0.35 then local q = 1 - (1 - age / 0.35) ^ 3; slide, ain = (1 - q) * 28, q; end
            local glow = (cfg.chat_anim ~= false) and math.max(0, 1 - (now - (e.flash or e.t0 or -99)) / 0.9) or 0;
            for k = #lines, 1, -1 do
                if skip > 0 then skip = skip - 1;
                else
                    local rest = 1;
                    local a = math.max(0, math.min(1, (ly - y) / (h * 0.25))) * math.max(st.hv, rest * lt) * ain;    -- fades toward the top
                    if rest * lt > 0.05 then vrows = vrows + 1; end
                    if a > 0.01 then
                        st.vis_n = math.max(st.vis_n or 0, vis);
                        -- readable on any ground (snow, sand, bright floors): a full dark outline round every letter
                        local c = (cfg.cf_cols and e.ctype and C.cf_col(e.ctype)) or chat_col(e.cat);   -- (CHAT > COMBAT LOG > Colour by kind)
                        if cfg.cf_cols and e.cside and JP.cf_col then c = JP.cf_col(cfg, e, c); end   -- [JP]
                        local cg = math.max(0.6, math.min(2.0, tonumber(cfg.chat_bright) or 1));   -- CHAT > COLOURS > Brightness
                        if cg ~= 1 then c = { math.min(1, c[1] * cg), math.min(1, c[2] * cg), math.min(1, c[3] * cg) }; end
                        if bright >= 1 then                          -- brighter: toward white; dimmer: toward dark
                            local u = math.min(1, bright - 1);
                            c = { c[1] + (1 - c[1]) * u, c[2] + (1 - c[2]) * u, c[3] + (1 - c[3]) * u };
                        else
                            c = { c[1] * bright, c[2] * bright, c[3] * bright };
                        end
                        local txt = lines[k];
                        local px = x + pad - slide;                  -- (where this row starts: sliding in when new)
                        local cl_ = CL and true or false;
                        if cl_ then                                  -- clear look: the channel's bar, the time on the first row, the words after them
                            local th0 = lh - math.max(0, math.min(16, tonumber(cfg.chat_gap) or 6));
                            local bc = chat_col(e.cat);
                            if e.cat == 'system' or e.cat == 'exp' or e.cat == 'other' or e.cat == 'combat' then bc = { 0.40, 0.38, 0.46 }; end
                            if e.cat == 'ls' or e.cat == 'ls2' then          -- (a linkshell's line: its pearl's colour)
                                local li_ = C.ls_info((e.cat == 'ls') and 1 or 2);
                                if li_ and li_.col then bc = li_.col; end
                            end
                            DL.RF(dl, px, ly - ((k < #lines) and 0 or 0), px + 3, ly + ((k < #lines) and lh or th0), YUI_U4K(bc[1], bc[2], bc[3], 0.95 * a), 1.5);
                            if k == 1 and bts then
                                local fs = C.FS;
                                imgui.SetWindowFontScale(fs * CL.tsk);
                                chat_line(dl, px + 10, ly + math.floor((th0 - CL.sh) / 2 + 1), bts, C.ts_col(), a * 0.75, lh);
                                imgui.SetWindowFontScale(fs);
                            end
                            px = px + CL.ind;
                        end
                        local tw_ = e.feed and C.feed_draw(dl, px, ly, e, a, lh, true, cl_, k) or line_w(txt);
                        local th = lh - math.max(0, math.min(16, tonumber(cfg.chat_gap) or 6));
                        do                                           -- (the line under the mouse: a click copies it)
                            local mx_, my_ = imgui.GetMousePos();
                            if a > 0.3 and mx_ >= x and mx_ <= x + w and my_ >= ly - 1 and my_ < ly + lh - 1 then hov_e = e; end
                        end
                        if glow > 0.01 then                          -- (new, or a feed line that just grew: a soft glow in its colour)
                            DL.RF(dl, px - 5, ly - 2, px + tw_ + 5, ly + th + 1, YUI_U4K(c[1], c[2], c[3], 0.22 * glow * glow * a), 4);
                        end
                        local fresh = (cfg.chat_anim ~= false) and math.max(0, math.min(1, 1 - ((now - (e.flash or e.t0 or -99)) - 1.5) / 1.5)) or 0;
                        if fresh > 0.01 and not cl_ then             -- (the clear look has its bar all the time)                         -- (new, or a feed line that just grew: a short bar in its colour on the
                            DL.RF(dl, px - 10, ly, px - 7, ly + th - 1, YUI_U4K(c[1], c[2], c[3], 0.9 * fresh * a), 1.5);   --  left, for a moment)
                        end
                        local ts = (not cl_ and not e.feed and k == 1 and (e.tslen or 0) > 0 and #txt > e.tslen) and txt:sub(1, e.tslen) or nil;
                        if e.feed then
                            C.feed_draw(dl, px, ly, e, a, lh, false, cl_, k);
                        elseif ts then                               -- the time in its own colour (CHAT > Timestamps > Colour), so the words stand out
                            chat_line(dl, px, ly, ts, C.ts_col(), a * 0.85, lh);
                            chat_line(dl, px + line_w(ts), ly, txt:sub(#ts + 1), c, a, lh);
                        else
                            chat_line(dl, px, ly, txt, c, a, lh);
                        end
                        if k == #lines and not e.feed and C.ITEMS.done then   -- the items it names: their icons after its last row
                            if e.items == nil then local oki, r_ = pcall(C.items_find, e.raw or e.text or ''); e.items = oki and r_ or {}; end
                            local ix = px + tw_ + 6;
                            local isz = math.floor(th * 0.82);
                            local ly0 = ly;
                            ly = ly0 + (th - isz) / 2;
                            for _, iid in ipairs(e.items) do
                                local t = YUI_EQ_ICON and YUI_EQ_ICON(iid) or nil;
                                if t then
                                    pcall(function() DL.I(dl, t.ptr, ix, ly, ix + isz, ly + isz, 0, 0, 1, 1, U4(1, 1, 1, a)); end);
                                    local mx, my = imgui.GetMousePos();
                                    if a > 0.3 and mx >= ix and mx <= ix + isz and my >= ly and my <= ly + isz then
                                        itip = iid;
                                        DL.R(dl, ix - 1, ly - 1, ix + isz + 1, ly + isz + 1, U4(1, 1, 1, 0.8), 2, C.rall, 1.2);
                                    end
                                    ix = ix + isz + 3;
                                end
                            end
                            ly = ly0;
                        end
                    end
                    ly = ly - lh;
                    rown = rown + 1;
                    drew = true;
                    if ly <= y - lh then break; end
                end
            end
            if CL and drew then                                      -- (clear look: a little room between messages)
                ly = ly - CL.gap;
                if lt > 0.05 then CL.extra = CL.extra + CL.gap; end
            end
            i = i - 1;
            end
            ::next_line::
        end
        st.vis = st.vis_n;
        st.used_h = (vrows > 0) and (vrows * lh + (CL and CL.extra or 0) + barv + pad + type_h) or 0;   -- (how tall the resting ground is: the rows still showing - none, no ground)
        imgui.PopClipRect();
        if itip then pcall(C.item_card, itip); end
        pcall(C.chat_copy, hov_e, itip);
        if typing then                                               -- the typing line: a dark strip, your text, a blinking caret
            local tx0, ty0 = x + pad - 4, y + h - barv - type_h - 2;
            local tw0, th0 = maxw + 8, lh + 6;
            DL.RF(dl, tx0, ty0, tx0 + tw0, ty0 + th0, U4(0.022, 0.051, 0.098, 0.75), 6);
            local tc_ = C.acc;           -- (Hex link: a faint gold edge)
            DL.R(dl, tx0, ty0, tx0 + tw0, ty0 + th0, U4(tc_[1], tc_[2], tc_[3], 0.35), 6, C.rall, 1);
            local c = { 1, 1, 1 };                                -- (what you type: always white, whatever channel it goes to)
            local cx = line_w(typing.before);
            local shift = math.max(0, cx - (maxw - 14));               -- long text: keep the caret in view
            C.iclip({ tx0 + 2, ty0 }, { tx0 + tw0 - 2, ty0 + th0 }, true);
            chat_line(dl, x + pad - shift, ty0 + 3, typing.text, c, 1, lh);
            if math.floor(now * 2.4) % 2 == 0 then
                local kx = x + pad - shift + cx + 1;
                DL.RF(dl, kx, ty0 + 4, kx + 2, ty0 + th0 - 4, U4(c[1], c[2], c[3], 0.95));
            end
            imgui.PopClipRect();
        end
        -- the channel buttons, only while the chat is lit up
        local thv = (cfg.chat_tabs_always and not big) and 1 or st.hv;  -- (CHAT > Always show tabs: shown at rest too)
        if n == 1 and thv > 0.05 then
            local bx, by = x + pad, y + h - barv - 2;                -- (rising from the bottom as it lights up)
            local mx, my = imgui.GetMousePos();
            local tabs_ = {};                                        -- (the Combat log tab at the end; CHAT > Tabs leaves some out)
            for ci_, ch in ipairs(CHANNELS) do if big or C.tab_on(ch[1]) then tabs_[#tabs_ + 1] = { ch, ci_ }; end end
            if big or C.tab_on('Combat') then tabs_[#tabs_ + 1] = { { 'Combat' }, C.CHAT_COMBAT }; end
            local sel_ = tonumber(cfg.chat_tab) or 1;                -- (the tab shown: a hidden one counts as All)
            if sel_ == C.CHAT_COMBAT then if not C.tab_on('Combat') then sel_ = 1; end
            elseif not (CHANNELS[sel_] and C.tab_on(CHANNELS[sel_][1])) then sel_ = 1; end
            for _, tci in ipairs(tabs_) do
                local ch, ci = tci[1], tci[2];
                local lsi = (ch[1] == 'LS') and C.ls_info(1) or ((ch[1] == 'LS2') and C.ls_info(2) or nil);   -- (a linkshell: its own name and colour)
                local label = ch[1];
                if lsi then label = (#lsi.name > 12) and (lsi.name:sub(1, 11) .. '.') or lsi.name; end
                local tw = imgui.CalcTextSize(label);
                local bw2 = tw + 16;
                local over = mx >= bx and mx < bx + bw2 and my >= by and my < by + bar - 4;
                local cmb = big and ci == #CHANNELS + 1;
                local on = (big and legacy.pad.combat) and cmb or (not cmb and tab == ci and not (big and legacy.pad.combat));
                if not big then on = (sel_ == ci); end
                local col = (lsi and lsi.col) or { 0.95, 0.95, 0.97 };   -- the tabs are plain white (a linkshell: its pearl's colour)
                -- just the words (no boxes): the chosen tab bright with a short line under it, the others dimmer
                local ty_ = by + (bar - 4 - lh + 2) / 2;
                local ta = (on and 1 or (over and 0.85 or 0.5)) * thv;
                YUI_JP_CHAN = true; DL.T(dl, bx + 9, ty_ + 1, U4(0, 0, 0, 0.8 * ta), label);   -- [JP]
                DL.T(dl, bx + 8, ty_, U4(col[1], col[2], col[3], ta), label); YUI_JP_CHAN = nil;   -- [JP]
                if on then
                    local tw_ = imgui.CalcTextSize(label);
                    local uc = { 1.0, 0.616, 0.18 };     -- (Hex link: the chosen tab underlined in gold)
                    DL.L(dl, bx + 8, ty_ + lh - 1, bx + 8 + tw_, ty_ + lh - 1, U4(uc[1], uc[2], uc[3], thv), 2);
                end
                if unread[ci] then                                   -- new messages on this tab
                    DL.CF(dl, bx + bw2 - 3, by + 3, 3, U4(col[1], col[2], col[3], thv), 10);
                end
                imgui.SetCursorScreenPos({ bx, by });
                if imgui.InvisibleButton('##yui_ch' .. ci, { bw2, bar - 4 }) then
                    if cmb then legacy.pad.combat = true; st.scroll = 0;
                    else legacy.pad.combat = false; cfg.chat_tab = ci; unread[ci] = nil; st.scroll = 0; save(); end
                end
                bx = bx + bw2 + 6;
            end
        end
        if n >= 2 and st.hv > 0.05 then                              -- the combat window says what it is (the third chat: what it shows)
            local fs = C.FS;
            imgui.SetWindowFontScale(fs * 0.62);
            DL.T(dl, x + pad, y + h - imgui.GetTextLineHeight() - 8, U4(C.muted[1], C.muted[2], C.muted[3], 0.7 * st.hv), (n == 2) and 'COMBAT LOG' or C.c3_label());
            imgui.SetWindowFontScale(fs);
        end
        -- (no further back than the first line at the top: it could be scrolled until nothing was left)
        st.most = nil;
        if i < 1 then
            if st.scroll > 0 then st.scroll = math.max(0, st.scroll - skip - math.max(0, math.floor((ly - y) / lh))); end
            st.most = st.scroll;
        end
        unsized(pushed);
        -- the mouse wheel scrolls back; a small arrow at the bottom right jumps to the newest
        if hov then
            local wheel = imgui.GetIO().MouseWheel or 0;
            if wheel ~= 0 then st.scroll = math.max(0, math.min(st.most or #log * 2, st.scroll + math.floor(wheel * 3))); end
        end
        if st.scroll > 0 then
            imgui.SetCursorScreenPos({ x + w - 26, y + h - bar - 22 });
            if imgui.InvisibleButton('##yui_chat_end' .. n, { 20, 18 }) then st.scroll = 0; end
            local cx, cy = x + w - 16, y + h - bar - 13;
            DL.TF(dl, cx - 5, cy - 3, cx + 5, cy - 3, cx, cy + 3, U4(C.gold[1], C.gold[2], C.gold[3], 0.9));
        end
        -- resize from the top right corner (the bottom stays where it is)
        local nowc = os.clock();                                     -- (the corner icons fade 5 s after the mouse leaves; back when it's over)
        if hov or st.lastov == nil then st.lastov = nowc; end
        local gf = math.max(0, math.min(1, 1 - (nowc - st.lastov - 5) / 0.6));
        if (n == 2 or n == 3) and gf > 0.02 and st.hv > 0.05 then    -- the anchor (the combat log's / third chat's bottom right, while it's lit): beside the chat
            local bs = 22;
            local ax, ay = x + w - bs - 10, y + h - bar + (bar - bs) / 2 - 2;
            imgui.SetCursorScreenPos({ ax, ay });
            if imgui.InvisibleButton('##yui_chat_link' .. n, { bs, bs }) then   -- clicks go round: beside the chat -> on top of it (if there's room) -> free
                if n == 3 then cfg.chat3_link = not cfg.chat3_link; C.c3_free();   -- (the third chat: joined beside the chat, or free)
                elseif not cfg.chat_link then cfg.chat_link, cfg.chat_link_v = true, false;
                elseif not cfg.chat_link_v then
                    local _, H = ALLY.screen();
                    local th_, cy_ = tonumber(cfg.chat_h) or 260, tonumber(cfg.chat_y) or 700;
                    if cy_ - th_ >= 0 or cy_ + 2 * th_ <= (H or 1080) then cfg.chat_link_v = true;   -- (room above, or under)
                    else cfg.chat_link, cfg.chat_link_v = false, false; end
                else cfg.chat_link, cfg.chat_link_v = false, false; end
                save();
            end
            local hv2 = imgui.IsItemHovered();
            if hv2 and n == 3 then YUI_TIP(cfg.chat3_link and 'Joined to the other chats (click to free it)' or 'Join the third chat to the other chats: beside the chat, the same height');
            elseif hv2 then YUI_TIP((not cfg.chat_link) and 'Anchor the combat log to the chat: beside it, the same size'
                or ((not cfg.chat_link_v) and 'Beside the chat (click: on top of it)' or 'On top of the chat (click to free it)')); end
            local on = (n == 3) and cfg.chat3_link == true or (n == 2 and cfg.chat_link == true);
            local c = on and { 0.86, 0.58, 1.0, (hv2 and 1 or 0.9) * gf } or { 0.62, 0.60, 0.70, (hv2 and 1 or 0.7) * gf };
            local cx, cy = ax + bs / 2, ay + bs / 2;
            local vx, vy = 5, 0;                                     -- (the two dots: side by side, or one above the other when on top)
            if on and n == 2 and cfg.chat_link_v then vx, vy = 0, 5; end
            if on then DL.L(dl, cx - vx, cy - vy, cx + vx, cy + vy, u32(c), 2.2); end
                DL.CF(dl, cx - vx, cy - vy, 3.3, u32(c), 12);
                DL.CF(dl, cx + vx, cy + vy, 3.3, u32(c), 12);
        end
        if not cfg.locked and not big then                           -- (the big chat has no resize grip)
            local gl = sr_;                                          -- (the left one of two side by side: its grip on its left, the outer corner)
            if n == 3 and sl_ and sr_ then gl = (tonumber(cfg.chat3_x) or 0) < (tonumber(cfg.chat_x) or 0); end   -- (the third chat in the middle: on the side away from the chat)
            local gox = 9;                         -- (Hex link: inside the cut corner, not on its line)
            local goy = 9;
            imgui.SetCursorScreenPos({ gl and x or (x + w - 36), y });   -- (a bigger corner to take: 24 pixels was hard to hit)
            imgui.InvisibleButton('##yui_chat_size' .. n, { 36, 36 });
            local act = imgui.IsItemActive();
            if st.hv > 0.05 and gf > 0.02 then
                -- the grip: a small dot in the corner, a soft halo round it, a little bigger under the mouse
                local on = act or imgui.IsItemHovered();
                local k = st.hv * (on and 1 or 0.6) * gf;
                local cx, cy = gl and (x + gox) or (x + w - gox), y + goy;
                local r = on and 3.6 or 3;
                local g1, g2 = C.hp, C.hp2;
                DL.CF(dl, cx, cy, r + 3, U4(g2[1], g2[2], g2[3], 0.18 * k), 20);
                DL.CF(dl, cx, cy, r, U4(g1[1], g1[2], g1[3], 0.85 * k), 16);
            end
            if act then
                local dx, dy = imgui.GetMouseDragDelta(0);
                if dx ~= 0 or dy ~= 0 then
                    local nw, nh = math.max(200, gl and (w - dx) or (w + dx)), math.max(80, h - dy);
                    do                                               -- (the top stops at the screen's top, the side at its edge - the bottom
                        local SW_, SH_ = C.screen();                 --  stays where it is; no bigger than most of the screen)
                        nh = math.min(nh, math.max(80, y + h), math.floor((SH_ or 1080) * 0.8));
                        nw = math.min(nw, math.max(200, gl and (x + w) or ((SW_ or 1920) - x)), math.floor((SW_ or 1920) * 0.9));
                    end
                    cfg[p .. 'w'], cfg[p .. 'h'] = nw, nh;
                    imgui.SetWindowPos({ gl and (x + (w - nw)) or x, y + (h - nh) });   -- (the grip on the left: the right edge stays)
                    if cfg.chat_link and cfg.chat_split and n == 2 then -- (anchored: resizing the combat log resizes the chat too, its bottom kept)
                        cfg.chat_y = (tonumber(cfg.chat_y) or 700) + ((tonumber(cfg.chat_h) or 260) - nh);
                        cfg.chat_w, cfg.chat_h = nw, nh;
                        cw[1].relink = true;
                    end
                    if cfg.chat3_link and n == 3 then                -- (joined: its height is the chat's - the chat's bottom kept)
                        cfg.chat_y = (tonumber(cfg.chat_y) or 700) + ((tonumber(cfg.chat_h) or 260) - nh);
                        cfg.chat_h = nh;
                        cw[1].relink = true;
                    end
                    imgui.ResetMouseDragDelta(0);
                end
            end
        end
        local wx, wy = imgui.GetWindowPos();
        if not big then                                              -- (the big chat's place is never kept)
            cfg[p .. 'x'], cfg[p .. 'y'] = wx, wy;
            do                                                       -- (always on the screen)
                local nx, ny, moved = YUI_ONSCREEN(wx, wy, tonumber(cfg[p .. 'w']) or w, tonumber(cfg[p .. 'h']) or h);
                if moved then C.cw_push(p, nx, ny); st.relink = true; end
            end
            st.seen = { tonumber(cfg[p .. 'x']) or wx, tonumber(cfg[p .. 'y']) or wy };   -- (where it was last drawn: see moved_ above)
            local key = string.format('%d,%d,%d,%d', math.floor(wx), math.floor(wy), math.floor(cfg[p .. 'w']), math.floor(cfg[p .. 'h']));
            if st.saved == nil then st.saved = key; end
            if key ~= st.saved and not imgui.IsMouseDown(0) then st.saved = key; save(); end
        end
    end
    imgui.End();
    imgui.PopStyleVar(2);
end
return chat_add, legacy, pin_game_chat, draw_chat;
