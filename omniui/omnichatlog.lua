-- omnichatlog.lua : the chat: its lines, its colours, the log it keeps
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART,
    imgui, ffi, d3d, cfg, save, C, u32, U4, DL = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)

----------------------------------------------------------------------------------------------------
-- Chat: a minimal log, no frame. Dark at the bottom, see-through toward the top (the text fades the same way).
-- Shows only the newest lines, which fade away after a while; the mouse over it lights it all up again.
-- Mouse wheel over it scrolls back; drag it to move; drag the little corner at the top right to resize.
----------------------------------------------------------------------------------------------------
-- Two windows: 1 = general chat (with the channel buttons), 2 = combat log (only when "Split combat log" is on;
-- otherwise everything goes to 1).
local logs = { {}, {} };                                             -- (the chat, the combat log; the third chat reads the chat's)
local cw = { { scroll = 0, hv = 0 }, { scroll = 0, hv = 0 }, { scroll = 0, hv = 0 } };      -- per window: lines scrolled up, hover glow 0..1
local OUTLINE = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 1, 2 } };
C.chat_lit_all = false;                                         -- YunaUI's window is open (or first setup): keep the chats lit
-- The chat's colours, one per kind of message (each can be changed in the CHAT tab; Linkshell is bright white)
local CHAT_COLS = {
    { 'say', 'Say', { 1, 1, 1 } }, { 'party', 'Party', { 0.50, 0.84, 1 } }, { 'ls', 'Linkshell', { 1, 1, 1 } },
    { 'ls2', 'Linkshell 2', { 0.62, 1, 0.55 } }, { 'shout', 'Shout', { 1, 0.45, 0.45 } }, { 'yell', 'Yell', { 1, 0.6, 0.45 } },
    { 'tell', 'Tell', { 0.86, 0.48, 1 } }, { 'emote', 'Emote', { 0.80, 0.65, 1 } }, { 'unity', 'Unity', { 0.95, 0.88, 0.55 } },
    { 'system', 'System / loot / key items', { 1, 0.95, 0.82 } }, { 'exp', 'Experience / gil / merits', { 1, 0.84, 0.50 } },
    { 'error', 'Errors', { 1, 0.35, 0.65 } },
    { 'combat', 'Combat (combat log)', { 0.80, 0.86, 0.95 } }, { 'roe', 'Records of Eminence', { 0.62, 0.92, 0.78 } },
    { 'addon', 'Addons and plugins ([Name] ...)', { 0.56, 0.84, 0.96 } },
    { 'finder', 'Party Finder', { 0.80, 0.95, 0.45 } },
    { 'other', 'Everything else', { 0.92, 0.92, 0.94 } },
};
local CHAT_DEF = {};
for _, c in ipairs(CHAT_COLS) do CHAT_DEF[c[1]] = c[3]; end
local function cat_of(m)
    if m == 1 or m == 9 then return 'say';
    elseif m == 2 or m == 10 then return 'shout';
    elseif m == 3 or m == 11 then return 'yell';
    elseif m == 4 or m == 12 then return 'tell';
    elseif m == 5 or m == 13 then return 'party';
    elseif m == 6 or m == 14 then return 'ls';
    elseif m == 213 or m == 214 then return 'ls2';
    elseif m == 7 or m == 15 then return 'emote';
    elseif m == 211 or m == 212 then return 'unity';
    elseif m == 123 or m == 157 then return 'error';
    elseif m == 131 then return 'exp';                                 -- (experience, gil, limit and merit points: a colour of their own, as the game's)
    elseif m == 121 or (m >= 127 and m <= 148) then return 'system';
    elseif m >= 20 and m <= 122 then return 'combat';
    elseif (m >= 162 and m <= 188) or m == 191 then return 'combat';   -- (the other parties of the alliance)
    end
    return 'other';
end
local function chat_col(cat)
    if cat == 'valor' then return { 1.0, 0.88, 0.50 }; end           -- (Fields and Grounds of Valor)
    local c = cfg['col_' .. (cat or 'other')];
    if type(c) == 'table' and tonumber(c[1]) then return c; end
    return CHAT_DEF[cat or 'other'] or CHAT_DEF.other;
end-- Combat-log lines: battle messages, "can't do that" (122), skill-ups (129), exp and gil (131)
local COMBAT_A = { [162] = true, [163] = true, [164] = true, [165] = true, [166] = true, [167] = true, [168] = true, [170] = true,   -- (the other
    [171] = true, [174] = true, [175] = true, [177] = true, [181] = true, [182] = true, [183] = true, [185] = true, [186] = true,    --  parties of the
    [187] = true, [188] = true, [191] = true };                                                                                       --  alliance's battle lines)
local function is_combat(m) return (m >= 20 and m <= 120) or m == 122 or m == 129 or m == 131 or COMBAT_A[m] == true; end
local SJIS = { ['\129\168'] = '>', ['\129\169'] = '<', ['\129\170'] = '+', ['\129\171'] = '-', ['\129\64'] = ' ',   -- (the game's up / down arrows: + / - - "Damage Taken-", "Attack+" - never a letter v)
               ['\129\154'] = '*', ['\129\153'] = '-', ['\129\69'] = '-', ['\129\124'] = '-', ['\129\117'] = '"', ['\129\118'] = '"',
               -- (the server's own marks - CatsEyeXI's !maat, !rubyweather...: done / not done - as letters the chat's fonts have)
               ['\129\155'] = 'O', ['\129\156'] = 'O', ['\129\157'] = 'O', ['\129\126'] = 'X',   -- (circle, filled circle, double circle; cross)
               ['\129\162'] = '^', ['\129\163'] = '^', ['\129\164'] = 'v', ['\129\165'] = 'v',   -- (triangles up / down)
               ['\129\158'] = '<>', ['\129\159'] = '<>', ['\129\160'] = '[]', ['\129\161'] = '[]' };   -- (diamonds, squares)
local DASH = { ['\129\96'] = '-', ['\129\91'] = '-', ['\129\92'] = '-', ['\129\93'] = '-' };   -- (the wide dashes: "level range: 40-44" had lost its own; the game in Japanese keeps them)
function C.mob_name(s)                                               -- (a name without the marker symbol it may start with)
    if type(s) ~= 'string' then return s; end
    local r = s:gsub('[\128-\255]', ''):gsub('^%?(%a)', '%1');      -- (only a "?" stuck to the front - "???" stays "???", never an empty name)
    if r == '' then r = s; end
    return r;
end
local function clean(s)
    s = s:gsub('\239\39', '{'):gsub('\239%(', '}');                 -- auto-translate brackets
    s = s:gsub('}%(', '}');                                         -- a stray "(" the game leaves after some phrases
    s = s:gsub('[\30\31\127].', '');                                -- colour / control codes (2 bytes each)
    if YUI_JP then                                                   -- (the game in Japanese: its text kept, as UTF-8)
        s = s:gsub('[\129-\159\224-\252].', function(c) return SJIS[c]; end);
        local ok, r = pcall(vana.encoding.from_shift_jis, s);
        if ok and type(r) == 'string' then s = r; end
    else
        s = s:gsub('[\129-\159\224-\252].', function(c) return SJIS[c] or DASH[c] or ''; end);    -- Shift-JIS symbols
    end
    s = s:gsub('[%z\1-\6\8\9\11-\31]', '');
    s = ((' ' .. s):gsub('([%s>])%?(%u)', '%1%2')):sub(2);           -- (a monster's marker symbol, as "?": "The ?Banshee")
    -- auto-translate phrases: their brackets become marks (\1 open, \2 close) drawn as the game's green / red icons
    s = s:gsub('{([^{}\n]-)}', '\1%1\2');
    return s;
end
-- The tabs under the general chat: each shows only its channel; All shows everything. A dot marks
-- a tab with messages you haven't looked at yet.
local CHANNELS = {
    { 'All',   nil,                 { 0.85, 0.87, 0.95 } },
    { 'Say',   { 1, 9, 7, 15 },     { 1, 1, 1 } },
    { 'Party', { 5, 13 },           { 0.50, 0.84, 1 } },
    { 'LS',    { 6, 14 },           { 0.40, 1, 0.82 } },
    { 'LS2',   { 213, 214 },        { 0.62, 1, 0.55 } },
    { 'Shout', { 2, 10 },           { 1, 0.45, 0.45 } },
    { 'Yell',  { 3, 11 },           { 1, 0.6, 0.45 } },
    { 'Tell',  { 4, 12 },           { 0.86, 0.48, 1 } },
    { 'RoE',   { 300 },             { 0.62, 0.92, 0.78 } },          -- (Records of Eminence: YunaUI's own mode 300, see C.is_roe)
};
function C.is_fight(e)                                               -- (a battle line, or its aftermath: EXP, defeats)
    if is_combat(e.mode or 0) then return true; end
    if e.bs == nil then local ok_, r_ = pcall(C.battle_spam, e.mode or 0, e.raw or e.text or ''); e.bs = (ok_ and r_) and true or false; end
    return e.bs;
end
C.CHAT_COMBAT = #CHANNELS + 1;                                       -- (the Combat tab: after the channels)
-- CHAT > Tabs: which tabs show under the chat (cfg.chat_tabs_on[name] = false hides one; All always shows)
C.TAB_CM = { Say = 'say', Party = 'party', LS = 'ls', LS2 = 'ls2', Shout = 'shout', Yell = 'shout', Tell = 'tell' };   -- (CHAT > Main chat shows: a channel off, its tab gone too)
function C.tab_on(name)
    if name == 'All' then return true; end
    if name == 'Combat' and not cfg.chat_split and cfg.chat_combat == 'tab' then return true; end   -- (the combat text's only place: never hidden)
    if name == 'RoE' and cfg.chat_roe_all then return false; end     -- (CHAT > Records of Eminence in All: they're in All, no tab of their own)
    if C.TAB_CM[name] and cfg['cm_' .. C.TAB_CM[name]] == false then return false; end
    return type(cfg.chat_tabs_on) ~= 'table' or cfg.chat_tabs_on[name] ~= false;
end
-- your linkshells as VanaCore knows them (vana.game.linkshell): name, pearl colour (lifted so it reads), message,
-- who set it - asked again every 3 s; nil for a slot with nothing
C.LS = { at = -99 };
function C.ls_info(slot)
    local L = C.LS;
    if os.clock() - L.at > 3 then
        L.at = os.clock();
        local v = rawget(_G, 'vana');
        for sl = 1, 2 do
            L[sl] = nil;
            pcall(function()
                local r = v and v.game and v.game.linkshell and v.game.linkshell(sl);
                if type(r) ~= 'table' or type(r.name) ~= 'string' or r.name == '' then return; end
                local col = nil;
                local cw = tonumber(r.color);
                if cw then                                           -- (the pearl's colour word: 4 bits red, green, blue)
                    col = { (cw % 16) / 15, (math.floor(cw / 16) % 16) / 15, (math.floor(cw / 256) % 16) / 15 };
                elseif type(r.color) == 'table' then
                    col = { (tonumber(r.color.r or r.color[1]) or 255) / 255, (tonumber(r.color.g or r.color[2]) or 255) / 255, (tonumber(r.color.b or r.color[3]) or 255) / 255 };
                end
                if col then                                          -- (a black / very dark pearl: no colour - it can't be read on the chat;
                    local mx = math.max(col[1], col[2], col[3]);     --  a coloured one lifted toward white until it reads)
                    if mx < 0.25 then col = nil;
                    else
                        local lum = 0.3 * col[1] + 0.59 * col[2] + 0.11 * col[3];
                        local u = (lum < 0.62) and math.min(0.7, (0.62 - lum) / math.max(0.05, 1 - lum)) or 0;
                        col = { col[1] + (1 - col[1]) * u, col[2] + (1 - col[2]) * u, col[3] + (1 - col[3]) * u };
                    end
                end
                local msg = (type(r.message) == 'string') and r.message:gsub('[%z\1-\31\128-\255]', ' '):gsub('%s+', ' '):match('^%s*(.-)%s*$') or '';
                local nm = r.name:gsub('[%z%c]', ''):gsub('(%a)%d$', '%1');   -- (a stray last character from the packed name - "Exodus7": dropped)
                L[sl] = { name = nm, col = col, msg = msg, poster = (type(r.poster) == 'string') and r.poster or '' };
            end);
        end
    end
    return L[slot];
end
local TAB_OF = {};                                                  -- chat mode -> tab number
for ti, ch in ipairs(CHANNELS) do if ch[2] then for _, m in ipairs(ch[2]) do TAB_OF[m] = ti; end end end
local unread = {};                                                  -- tab number -> true
local function chat_seen_new(mode)
    local ti = TAB_OF[mode];
    local cur = tonumber(cfg.chat_tab) or 1;
    if ti and ti ~= cur then unread[ti] = true; end
end
-- Chat history: what people say (say, party, linkshells, tells, shouts...) is kept apart from the battle / system
-- spam, so a long fight never pushes your conversations out: the last 3000 conversation lines and 2000 others stay.
-- CHAT > Save chat logs also writes every line to Ashita\chatlogs\<name>_<date>.txt as it comes in, and
-- SAVE THE CHAT NOW writes everything still in the chat to a file of its own.
local CHATLOG = { TALK = { say = true, party = true, ls = true, ls2 = true, shout = true, yell = true, tell = true, emote = true, unity = true },
    CAP_TALK = 3000, CAP_OTHER = 2000 };
C.C3 = { { 'tell', 'Tells', 'TELL' }, { 'ls', 'Linkshell', 'LS' }, { 'ls2', 'Linkshell 2', 'LS2' }, { 'party', 'Party', 'PARTY' },
    { 'say', 'Say', 'SAY' }, { 'shout', 'Shout and Yell', 'SHOUT' }, { 'unity', 'Unity', 'UNITY' } };   -- (CHAT > Third chat: what it can show)
function C.c3_has(e)                                                 -- (does this line go to the third chat?)
    local c = e and e.cat;
    if c == 'yell' then c = 'shout'; end
    return c ~= nil and cfg['c3_' .. c] == true;
end
function C.cm_has(e)                                                 -- (CHAT > Main chat shows: does the main chat's All tab show it?)
    local c = e and e.cat;
    if c == 'yell' then c = 'shout'; end
    return c == nil or cfg['cm_' .. c] ~= false;
end
function C.c3_pick(key, on)                                          -- (a channel picked for the third chat leaves the main chat - and comes back
    cfg[key] = on;                                                   --  when it's taken off; the third chat on or off does the same for its picks)
    local function each(f) for _, q in ipairs(C.C3) do f(q[1]); end end
    if key == 'chat3' then each(function(k) if cfg['c3_' .. k] == true then cfg['cm_' .. k] = not on; end end);
    elseif cfg.chat3 then cfg['cm_' .. key:sub(4)] = not on; end
    save();
end
function C.c3_label()                                                -- ("TELL . LS . LS2": what it shows, said at its bottom)
    local t = {};
    for _, q in ipairs(C.C3) do if cfg['c3_' .. q[1]] == true then t[#t + 1] = q[3]; end end
    return (#t > 0) and table.concat(t, '  .  ') or 'NOTHING PICKED';
end
function CHATLOG.add(log, e)
    local talk = CHATLOG.TALK[e.cat] == true;
    e.talk = talk;
    log[#log + 1] = e;
    log.n_talk, log.n_other = (log.n_talk or 0) + (talk and 1 or 0), (log.n_other or 0) + (talk and 0 or 1);
    local cap = talk and CHATLOG.CAP_TALK or CHATLOG.CAP_OTHER;
    if (talk and log.n_talk or log.n_other) > cap then             -- too many of this kind: drop its oldest line
        for i = 1, #log do
            if (log[i].talk == true) == talk then
                table.remove(log, i);
                if talk then log.n_talk = log.n_talk - 1; else log.n_other = log.n_other - 1; end
                break;
            end
        end
    end
    pcall(CHATLOG.write, e);
end
function CHATLOG.dir()
    local d = AshitaCore:GetInstallPath():gsub('[\\/]+$', '') .. '\\chatlogs\\';
    pcall(function() if ashita.fs and ashita.fs.create_directory and not ashita.fs.exists(d) then ashita.fs.create_directory(d); end end);
    return d;
end
function CHATLOG.who()
    local n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or '';
    n = n:gsub('[^%w]', '');
    return (n ~= '') and n or 'chat';
end
function CHATLOG.label(cat)
    for _, c in ipairs(CHAT_COLS) do if c[1] == cat then return c[2]:gsub(' %(.*%)', ''):gsub(' /.*', ''); end end
    return 'Other';
end
function CHATLOG.line(e)
    local txt = (e.raw or e.text or ''):gsub('\1', '{'):gsub('\2', '}');
    return string.format('%s [%s] %s\n', os.date('[%Y-%m-%d %H:%M:%S]', e.ts or os.time()), CHATLOG.label(e.cat), txt);
end
function CHATLOG.write(e)
    if not cfg.chat_save then
        if CHATLOG.f then CHATLOG.f:close(); CHATLOG.f, CHATLOG.path = nil, nil; end
        return;
    end
    local path = CHATLOG.dir() .. CHATLOG.who() .. '_' .. os.date('%Y-%m-%d', e.ts or os.time()) .. '.txt';
    if CHATLOG.path ~= path then                                    -- (a new day, or a new character: a new file)
        if CHATLOG.f then CHATLOG.f:close(); end
        CHATLOG.f, CHATLOG.path = io.open(path, 'a'), path;
    end
    if CHATLOG.f then CHATLOG.f:write(CHATLOG.line(e)); CHATLOG.f:flush(); end
end
function CHATLOG.save_now()
    local all = {};
    for _, lg in ipairs(logs) do for _, e in ipairs(lg) do all[#all + 1] = e; end end
    table.sort(all, function(a, b) return (a.ts or 0) < (b.ts or 0); end);
    local path = CHATLOG.dir() .. CHATLOG.who() .. '_' .. os.date('%Y-%m-%d_%H-%M-%S') .. '_saved.txt';
    local f = io.open(path, 'w');
    if f == nil then CHATLOG.msg = 'Could not write ' .. path; return; end
    for _, e in ipairs(all) do f:write(CHATLOG.line(e)); end
    f:close();
    CHATLOG.msg = string.format('Saved %d lines to %s', #all, path);
end
-- CHAT > Combat feed: a spell or an ability is ONE line that grows as it happens - "Floona > Stoneskin > Floona", then
-- a tick when it lands, the damage, the HP healed or "miss" - instead of "starts casting...", "casts...", "gains the
-- effect of..." each on a line of its own. Returns 'new' (a feed line was added), 'merged' (an older one grew) or nil
-- (not a feed line: added as usual).
C.FEED = {};
function C.ts_text(ts)                                              -- "[18:24] ", "[18:24:07] ", "[6:24pm] ", "[6:24:07 PM] "...
    local t = os.date('*t', ts or os.time());
    local h, suf = t.hour, '';
    if cfg.chat_time_12 then
        suf = (h < 12) and 'am' or 'pm';
        if cfg.chat_time_case == 'upper' then suf = suf:upper(); end
        if cfg.chat_time_sec then suf = ' ' .. suf; end
        h = h % 12; if h == 0 then h = 12; end
    end
    local str = string.format(cfg.chat_time_12 and '%d:%02d' or '%02d:%02d', h, t.min);
    if cfg.chat_time_sec then str = str .. string.format(':%02d', t.sec); end
    return '[' .. str .. suf .. '] ';
end
function C.ts_col()
    local c = cfg.chat_time_col;
    if type(c) == 'table' and tonumber(c[1]) then return { c[1], c[2], c[3] }; end
    return { 0.62, 0.60, 0.68 };
end
function C.ts_rebuild()                                              -- (the options changed: every line's time written again)
    for _, lg in ipairs(logs) do
        for _, e in ipairs(lg) do
            if e.ts and e.raw then
                local pre = cfg.chat_time and C.ts_text(e.ts) or '';
                if e.feed then e.tpre = (pre ~= '') and pre or nil; e.text = C.feed_text(e);
                else e.text, e.tslen = pre .. e.raw, #pre; end
                e.lines = nil;
            end
        end
    end
end
function C.feed_text(e)                                              -- (its plain text: the saved log, the line's width)
    local f = e.feed;
    if f.kind == 'melee' then                                        -- (a melee round: hits, their total, crits and misses)
        local t = (e.tpre or '') .. f.actor .. ' > ' .. f.target .. '  ' .. f.hits .. ((f.hits == 1) and ' hit' or ' hits');
        if f.dmg > 0 then local ds, k = tostring(f.dmg); repeat ds, k = ds:gsub('^(%d+)(%d%d%d)', '%1,%2'); until k == 0; t = t .. '  ' .. ds; end   -- (1,245)
        local x = {};
        if f.crit > 0 then x[#x + 1] = f.crit .. ' crit'; end
        if f.miss > 0 then x[#x + 1] = f.miss .. ' miss'; end
        if #x > 0 then t = t .. '  (' .. table.concat(x, ', ') .. ')'; end
        return t;
    end
    local t = (e.tpre or '') .. f.actor .. ' > ' .. f.act .. (f.state == 'cast' and '...' or '');
    if f.target then t = t .. ' > ' .. f.target; end
    local none = {};
    for _, r in ipairs(f.res) do
        if r.none then none[#none + 1] = r.who;
        elseif r.dmg then t = t .. '  ' .. r.who .. ' ' .. r.dmg;
        elseif r.heal then t = t .. '  ' .. r.who .. ' +' .. r.heal;
        elseif r.miss then t = t .. '  ' .. r.who .. ' miss';
        else t = t .. '  ok ' .. ((r.who ~= f.target) and r.who or ''); end
    end
    if #none > 0 then t = t .. '  no effect on ' .. table.concat(none, ', ') .. (f.more and (' +' .. f.more) or ''); end
    return t;
end
function C.pgrp(name)                                               -- (which party of the alliance someone is in: 0 yours, 1, 2 - nil if not in it)
    if name == nil then return nil; end
    local G = C.PGRP;
    if G == nil or os.clock() - G.t > 1 then
        G = { t = os.clock(), by = {} };
        pcall(function()
            local pm = AshitaCore:GetMemoryManager():GetParty();
            for i = 0, 17 do
                if pm:GetMemberIsActive(i) == 1 then local n = pm:GetMemberName(i); if n and n ~= '' then G.by[n:lower()] = math.floor(i / 6); end end
            end
        end);
        C.PGRP = G;
    end
    return G.by[(name:gsub('^[Tt]he ', '')):lower()];
end
function C.feed_take(log, line, mode, only)
    -- only: a line the COMBAT LOG filters hide - it may still finish a feed line already showing (its "casts", its
    -- damage), never start one; a hidden spell's own results then don't land on the line before it
    if cfg.chat_feed == false then return nil; end
    local F = C.FEED;
    local now = os.clock();
    local sl = line:gsub('[\1\2]', '');
    local function new(actor, act, target, kind, state)
        if only then F.last = nil; return nil; end
        local e = { raw = line, cat = cat_of(mode), t = now, t0 = now, flash = now, ts = os.time(), mode = mode,
            tpre = cfg.chat_time and C.ts_text(os.time()) or nil,
            feed = { actor = actor, act = act, target = target, kind = kind, state = state, res = {} } };
        e.text = C.feed_text(e);
        CHATLOG.add(log, e);
        F.last, F.last_t = e, now;
        F.recent = F.recent or {};
        table.insert(F.recent, 1, e);
        if #F.recent > 8 then F.recent[9] = nil; end
        return 'new';
    end
    local function grow(e)
        e.t, e.flash = now, now;
        e.text, e.lines = C.feed_text(e), nil;
        F.last, F.last_t = e, now;
        pcall(CHATLOG.write, { raw = line, cat = cat_of(mode), ts = os.time() });
        return 'merged';
    end
    do                                                               -- "X's Poisona has no effect on Y": onto that spell's line
        local na, nsp, nt = sl:match("^(.-)'s (.-) has no effect on (.-)%.$");
        if na then
            local L = F.last;
            if not (L and L.feed and L.feed.kind ~= 'melee' and L.feed.actor == na and L.feed.act == nsp and now - (F.last_t or 0) < 2.5) then
                if only then return nil; end
                new(na, nsp, nil, 'magic', 'done');
                L = F.last;
            end
            if #L.feed.res < 12 then L.feed.res[#L.feed.res + 1] = { who = nt, none = true };
            else L.feed.more = (L.feed.more or 0) + 1; end
            return grow(L);
        end
    end
    if cfg.chat_rounds ~= false then                                 -- CHAT > Melee rounds: one attack round, one line
        local ma, mt, md = sl:match('^(.-) hits? (.-) for (%d+) points? of damage%.$');   -- (hit / take / miss: a plural name - "The Ding Bats take")
        local crit, miss = false, false;
        if ma == nil and F.crit and now - F.crit.t < 0.3 then        -- (a critical hit: its damage comes on the next line)
            mt, md = sl:match('^(.-) takes? (%d+) points? of damage%.$');
            if mt then ma, crit = F.crit.who, true; end
        end
        F.crit = nil;
        if ma == nil then
            local who = sl:match('^(.-) scores a critical hit!$');
            if who then F.crit = { who = who, t = now }; return 'merged'; end
        end
        if ma == nil then
            local L = F.last;                                        -- (a miss right after an ability is that ability's)
            local wa, wt = sl:match('^(.-) misse?s? (.-)%.$');
            if wa and not (L and L.feed and L.feed.state == 'done' and L.feed.actor == wa and now - (F.last_t or 0) < 2.5) then ma, mt, miss = wa, wt, true; end
        end
        if ma then
            local M = F.mel;
            if not (M and M.feed.actor == ma and M.feed.target == mt and now - (F.mel_t or 0) < 1.2) then
                if only then return nil; end
                M = { raw = line, cat = cat_of(mode), t = now, t0 = now, flash = now, ts = os.time(), mode = mode,
                    tpre = cfg.chat_time and C.ts_text(os.time()) or nil,
                    feed = { actor = ma, target = mt, kind = 'melee', state = 'melee', res = {}, hits = 0, dmg = 0, crit = 0, miss = 0 } };
                CHATLOG.add(log, M);
                F.mel = M;
                F.mel_t = now;
                M.feed.hits, M.feed.dmg = (miss and 0 or 1), tonumber(md) or 0;
                M.feed.crit, M.feed.miss = crit and 1 or 0, miss and 1 or 0;
                M.text = C.feed_text(M);
                return 'new';
            end
            if not miss then M.feed.hits = M.feed.hits + 1; M.feed.dmg = M.feed.dmg + (tonumber(md) or 0); end
            if crit then M.feed.crit = M.feed.crit + 1; end
            if miss then M.feed.miss = M.feed.miss + 1; end
            F.mel_t = now;
            M.t, M.flash = now, now;
            M.text, M.lines = C.feed_text(M), nil;
            pcall(CHATLOG.write, { raw = line, cat = cat_of(mode), ts = os.time() });
            return 'merged';
        end
    end
    local a, sp, tg = sl:match('^(.-) starts casting (.-) on (.-)%.$');
    if a then return new(a, sp, tg, 'magic', 'cast'); end
    a, sp = sl:match('^(.-) starts casting (.-)%.$');
    if a then return new(a, sp, nil, 'magic', 'cast'); end
    a, sp = sl:match('^(.-) casts (.-)%.$');
    if a then
        for i = #log, math.max(1, #log - 40), -1 do                  -- (its "starts casting" line, if it's recent)
            local e = log[i];
            if e.feed and e.feed.state == 'cast' and e.feed.actor == a and e.feed.act == sp and now - (e.t0 or 0) < 30 then
                e.feed.state = 'done';
                return grow(e);
            end
        end
        return new(a, sp, nil, 'magic', 'done');
    end
    a, sp = sl:match('^(.-) uses (.-)%.$');
    if a then return new(a, sp, nil, 'ability', 'done'); end
    local L = F.last;                                                -- the results: onto the spell / ability that just went off
    if L and L.feed and L.feed.state == 'done' and now - (F.last_t or 0) < 2.5 then
        local r = nil;
        local w, x = sl:match('^(.-) gains the effect of (.-)%.$');
        if w then r = { who = w }; end
        if not r then w = sl:match('^(.-) receives the effect of .-%.$'); if w then r = { who = w }; end end
        if not r then w, x = sl:match('^(.-) takes? (%d+) points? of damage%.$'); if w then r = { who = w, dmg = x }; end end
        if not r then w, x = sl:match('^(.-) takes? (%d+) damage%.$'); if w then r = { who = w, dmg = x }; end end
        if not r then w, x = sl:match('^(.-) recovers (%d+) HP%.$'); if w then r = { who = w, heal = x }; end end
        if not r then w = sl:match('^(.-) resists? the spell%.$') or sl:match('^.- misse?s? (.-)%.$'); if w then r = { who = w, miss = true }; end end
        if r then
            -- an alliance: several casting at once, the lines don't say whose effect it is - it goes onto a line of someone
            -- in that person's own party (party songs and rolls reach only the caster's party); none there: onto the last
            -- line only as its first result (a single-target spell on someone in another party), otherwise on its own
            local tg, ag = C.pgrp(r.who), C.pgrp(L.feed.actor);
            if tg ~= nil and ag ~= nil and tg ~= ag then
                local T = nil;
                for _, e in ipairs(F.recent or {}) do
                    if e ~= L and e.feed and e.feed.state == 'done' and e.feed.kind ~= 'melee' and now - (e.t or 0) < 2.5 and C.pgrp(e.feed.actor) == tg then T = e; break; end
                end
                if T then
                    if #T.feed.res < 12 then T.feed.res[#T.feed.res + 1] = r; end
                    local keep, kt = F.last, F.last_t;
                    grow(T);
                    F.last, F.last_t = keep, kt;                     -- (the newest line stays the one results go to first)
                    return 'merged';
                end
                if #L.feed.res > 0 then return nil; end
            end
            if #L.feed.res < 12 then L.feed.res[#L.feed.res + 1] = r; end
            return grow(L);
        end
    end
    return nil;
end
-- CHAT > Speech bubbles. Who said a line, and what: "Name : text" (say, shout, yell), "Name>> text"
-- (a tell to you), "(Name) text" (party), "[1]<Name> text" (linkshells).
function C.speaker(mode, line)
    local sl = line:gsub('[\1\2]', '');
    if mode == 12 then return sl:match('^(%S+)>> ?(.*)$'); end
    if mode == 5 or mode == 13 then return sl:match('^%((%S+)%) (.*)$'); end
    if mode == 6 or mode == 14 or mode == 213 or mode == 214 then return sl:match('^%[?%d?%]?<(%S+)> (.*)$'); end
    if mode == 1 or mode == 9 or mode == 2 or mode == 10 or mode == 3 or mode == 11 then return sl:match('^(%S+) : (.*)$'); end
    return nil;
end
function C.atext(dl, x, y, str, col)                             -- (text with a dark edge that fades with it)
    local oc = U4(0, 0, 0, 0.8 * (col[4] or 1));
    for _, o in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do DL.T(dl, x + o[1], y + o[2], oc, str); end
    DL.T(dl, x, y, u32(col), str);
end
C.BUBS = {};
function C.me()
    local ok, n = pcall(function() return AshitaCore:GetMemoryManager():GetParty():GetMemberName(0); end);
    return ok and n or '';
end
function C.chat_pop(mode, line)                                      -- (from chat_add: say / party -> a bubble)
    local who, msg = C.speaker(mode, line);
    if who == nil or msg == nil or msg == '' then return; end
    local now = os.clock();
    if cfg.chat_bubbles ~= false and (mode == 1 or mode == 9 or mode == 5 or mode == 13) then
        local idx = nil;
        pcall(function()                                             -- (who said it, nearby: their entity)
            local ent = AshitaCore:GetMemoryManager():GetEntity();
            for i = 0, 2303 do
                if ent:GetRawEntity(i) ~= nil and ent:GetName(i) == who then idx = i; break; end
            end
        end);
        if idx then C.BUBS[who] = { idx = idx, msg = msg, cat = cat_of(mode), t = now }; end
    end
end
-- A point in the world on the screen (nil when behind the camera). VanaCore's own vana.world.to_screen first: it is the
-- camera VanaCore really draws with. The game's old view and projection (below) gave the same pixel here, but on some
-- PCs it disagrees with what's drawn - the target bar meant to sit over a monster's head stood at the top of the screen
-- or off it, "sometimes high, sometimes low" (Byegawd). The old way stays for a point VanaCore won't place (far off the
-- screen: the callers still want to know which way) and where the function isn't there.
function C.w2s(wx, wy, wz)
    local T = C.W2SN;
    if T == nil then
        T = false;
        pcall(function() if type(vana.world) == 'table' and type(vana.world.to_screen) == 'function' then T = vana.world.to_screen; end end);
        C.W2SN = T;
    end
    if T and cfg.w2s_old ~= true then
        local okn, nx_, ny_ = pcall(T, wx, wz, wy);                  -- (VanaCore: x, y, then the height)
        if okn and tonumber(nx_) and tonumber(ny_) then return nx_, ny_; end
    end
    local dev = d3d.get_device();
    local _, v = dev:GetTransform(ffi.C.D3DTS_VIEW);
    local _, pj = dev:GetTransform(ffi.C.D3DTS_PROJECTION);
    if v == nil or pj == nil then return nil; end
    local x = wx * v._11 + wy * v._21 + wz * v._31 + v._41;
    local y = wx * v._12 + wy * v._22 + wz * v._32 + v._42;
    local z = wx * v._13 + wy * v._23 + wz * v._33 + v._43;
    local cx = x * pj._11 + y * pj._21 + z * pj._31 + pj._41;
    local cy = x * pj._12 + y * pj._22 + z * pj._32 + pj._42;
    local cw = x * pj._14 + y * pj._24 + z * pj._34 + pj._44;
    if cw < 0.1 then return nil; end
    local ds = imgui.GetIO().DisplaySize;
    local W, H = ds.x, ds.y;
    local U = C.UISZ;                                                -- (VanaCore's own interface size, once a second: on some PCs ImGui says 3840 x 2160
    if not U or os.clock() - U.t > 1 then                            --  while the game and its interface are 2560 x 1440 - every bar over a head landed
        U = { t = os.clock() };                                      --  half as far again from the screen's corner, off to the right and down)
        pcall(function() local a_, b_ = vana.ui.screen(); U.w, U.h = tonumber(a_), tonumber(b_); end);
        C.UISZ = U;
    end
    if U.w and U.h and U.w > 200 and U.h > 200 and U.w < W - 1 and U.h < H - 1 then W, H = U.w, U.h; end   -- (only when the interface is the smaller one)
    return (cx / cw + 1) * 0.5 * W, (1 - cy / cw) * 0.5 * H;
end
-- Text broken into rows of at most maxw (at most 3 rows; the last one cut with "...")
function C.pop_rows(msg, maxw)
    local rows, cur = {}, '';
    local words = {};
    for word in msg:gmatch('%S+') do                                 -- (a word too long for a row - "aaaaaaaa..." - is cut into pieces that fit)
        while #word > 1 and imgui.CalcTextSize(word) > maxw do
            local k = #word - 1;
            while k > 1 and imgui.CalcTextSize(word:sub(1, k)) > maxw do k = k - 1; end
            words[#words + 1] = word:sub(1, k);
            word = word:sub(k + 1);
        end
        words[#words + 1] = word;
    end
    for _, word in ipairs(words) do
        local try = (cur == '') and word or (cur .. ' ' .. word);
        if cur ~= '' and imgui.CalcTextSize(try) > maxw then rows[#rows + 1] = cur; cur = word; else cur = try; end
    end
    if cur ~= '' then rows[#rows + 1] = cur; end
    if #rows > 3 then
        rows = { rows[1], rows[2], rows[3] };
        while #rows[3] > 1 and imgui.CalcTextSize(rows[3] .. '...') > maxw do rows[3] = rows[3]:sub(1, -2); end
        rows[3] = rows[3] .. '...';
    end
    return rows;
end
return logs, cw, OUTLINE, CHAT_COLS, cat_of, chat_col, is_combat, clean, CHANNELS, TAB_OF, unread, chat_seen_new,
    CHATLOG;
