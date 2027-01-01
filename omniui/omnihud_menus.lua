-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2027-01-01; see NOTICE and README.md
-- omnihud_menus.lua : the game's own menus and help: the tooltip and item card, where its lists open, what it is not to draw; the callouts for bursts and training regimes
-- A part of omnihud.lua, which runs it and hands it H (everything it makes goes there) and T (the drawing they share).
local H, T = ...;
local E, O, C, cfg, imgui, DL, U4;
T.late[#T.late + 1] = function(t) E, O, C, cfg, imgui, DL, U4 = t.E, t.O, t.C, t.cfg, t.imgui, t.DL, t.U4; end
local floor, max, min = math.floor, math.max, math.min;
local WH, GREY, SOFT, GOLD, shadow, two, window, size = T.WH, T.GREY, T.SOFT, T.GOLD, T.shadow, T.two, T.window, T.size;

------------------------------------------------------------------ the game's help line, its title and its cost box: out of the top of the screen, and beside the menu instead
local bars = { helpwind = false, titlewin = false };                 -- (the game's windows at the top -> hidden by us)
local HUDW = { partywin = 1, raid1 = 1, raid2 = 1, targetwi = 1, buff = 1, logwin = 1, logwindo = 1, casttime = 1, inline = 1, netstat = 1, mcr1pall = 1, mcr2pall = 1, mcr1long = 1, mcr2long = 1, gaugewin = 1, helpwind = 1, titlewin = 1 };
local HT = { at = -9 };
local items = {};                                                    -- (the game's item descriptions, hidden: drawn as a card beside the menu)
local function said(w)                                               -- (a window's words, a line for each row of them)
    local rows, by = {}, {};
    for _, l in ipairs(w and w.lines or {}) do
        local t = tostring(l.text or ''):gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '');
        if t ~= '' and t ~= 'Help' then
            local key = floor((l.y or 0) / 6 + 0.5);
            if not by[key] then by[key] = {}; rows[#rows + 1] = by[key]; end
            table.insert(by[key], { l.x or 0, #by[key], t });
        end
    end
    for i, r in ipairs(rows) do                                      -- (left to right, however the game wrote them)
        table.sort(r, function(a, b) if a[1] ~= b[1] then return a[1] < b[1]; end return a[2] < b[2]; end);
        local t = {}; for n, q in ipairs(r) do t[n] = q[3]; end
        rows[i] = table.concat(t, ' ');
    end
    return rows;
end
local cov = { at = -9, list = {} };
function H.covered(x, y, w, h)                                       -- (is a window of the game's open over this place?)
    local g = vana and vana.gameui or nil;
    if not (g and g.windows and g.window) then return false; end
    local now = os.clock();
    if now - cov.at > 0.1 or now < cov.at then
        cov.at, cov.list = now, {};
        local menu, all = false, {};
        for _, n in ipairs(g.windows() or {}) do
            if not HUDW[n] and bars[n] ~= true and items[n] ~= true then
                local o = g.window(n);
                if o and not o.closing and (o.w or 0) > 20 and (o.h or 0) > 20 then menu = menu or o.focused; all[#all + 1] = { o.x, o.y, o.w, o.h }; end
            end
        end
        if menu then cov.list = all; end                             -- (only while you're in a menu)
    end
    for _, o in ipairs(cov.list) do if x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + h then return true; end end
    return false;
end
function H.item_rows(w)                                              -- (its lines, top to bottom: { words, color })
    local rows, by = {}, {};
    for _, l in ipairs(w.lines or {}) do
        local t = tostring(l.text or ''):gsub('%c', '');
        if t:match('%S') then
            local key = nil;
            for _, r in ipairs(rows) do if math.abs(r.y - (l.y or 0)) < 6 then key = r; end end
            if not key then key = { y = l.y or 0 }; rows[#rows + 1] = key; end
            key[#key + 1] = { l.x or 0, (t:gsub('^%s+', ''):gsub('%s+$', '')), l.color };
        end
    end
    table.sort(rows, function(a, b) return a.y < b.y; end);
    for i, r in ipairs(rows) do
        table.sort(r, function(a, b) return a[1] < b[1]; end);
        local t = {}; for q, p in ipairs(r) do t[q] = p[2]; end
        local c = tostring(r[1][3] or ''):match('^#(%x%x%x%x%x%x)');
        rows[i] = { table.concat(t, '  '), c and { tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 } or nil };
    end
    return rows;
end
local known = {};
local function costs(w)                                              -- (the little box of what a skill or spell costs: it always has a number. The map's own window has the place's name and none: never hidden)
    if tostring(w.name or ''):find('map', 1, true) then return false; end
    for _, l in ipairs(w.lines or {}) do if tostring(l.text):find('%d') then return true; end end
    return false;
end
local function item_of(name)                                         -- (-> its number, rare, exclusive)
    if known[name] == nil then
        known[name] = false;
        pcall(function()
            local rm = AshitaCore:GetResourceManager();
            local it = rm:GetItemByName(name, 0) or rm:GetItemByName((name:gsub('^[Ss]croll of ', ''):gsub(' [Ss]chema$', '')), 0);   -- (its card says Scroll of ... or ... Schema, its name doesn't)
            if it and (it.Id or 0) > 0 then local f = tonumber(it.Flags) or 0; known[name] = { it.Id, floor(f / 0x8000) % 2 == 1, floor(f / 0x4000) % 2 == 1 }; end
        end);
    end
    return known[name] or nil;
end
local function tip_mine(q) local cg = cfg(); return cg.tip_at == 'mine' and (tonumber(cg[q .. '_x']) or -1) >= 0 and (tonumber(cg[q .. '_y']) or -1) >= 0; end   -- (put somewhere by hand)
H.TIP_HOME = { tip = function(SW, SH) return SW * 0.62, SH * 0.06; end, tipi = function(SW, SH) return SW * 0.62, SH * 0.06 + 96 * max(0.8, SH / 1080); end };
function H.item_card(T, b, SW, SH, k, edit)
    local rows = T.item.rows;
    if #rows == 0 then return; end
    local cg = cfg();
    local W, HH = HT.iw or floor(330 * k), HT.ih or floor(120 * k);
    local top = (HT.t_y or b.y) + ((T.text ~= '' or T.info ~= '') and (HT.h or 0) + 10 * k or 0);
    local X = b.x + b.w + 14 * k; if X + W > SW - 4 then X = max(4, b.x - W - 14 * k); end
    local Y = max(4, min(SH - HH - 4, top));
    if tip_mine('tipi') then X, Y = max(4, min(SW - W - 4, cg.tipi_x)), max(4, min(SH - HH - 4, cg.tipi_y)); end
    cg._oi_x, cg._oi_y = floor(X), floor(Y);
    window(edit and 'OmniUI Item card place##omni_tipi' or 'OmniUI Item info##omni_iteminfo', edit and 'tipi_x' or '_oi_x', edit and 'tipi_y' or '_oi_y', edit and W or 1, edit and HH or 1, edit and H.TIP_HOME.tipi or function() return X, Y; end, function(dw, wx, wy)
        local dl = edit and dw or imgui.GetForegroundDrawList();
        local x, y = floor(edit and wx or X), floor(edit and wy or Y);
        local lite = O.job();
        local px = 14 * k;
        local name = rows[1][1];
        local it = item_of(name);
        local spell = name;
        if not it or not name:find('^[Ss]croll of ') then            -- (whatever its card is called: the spell it teaches has the item's name)
            local all = {}; for i = 2, #rows do all[#all + 1] = rows[i][1]; end
            all = table.concat(all, ' '):gsub('%s+', ' ');
            local n = all:match('Teaches the %a+ magic (.-)%.') or all:match('Teaches the %a+ (.-)%.');
            if n then spell = n; it = it or item_of(n); end
        end
        local z = floor(46 * k);
        local w = O.width('omnihead', 26 * k, name) + z + (it and it[2] and 52 * k or 0) + (it and it[3] and 34 * k or 0) + 44 * k;
        for i = 2, #rows do w = max(w, O.width('omni', px, rows[i][1]) + 30 * k); end
        local learn, lc = nil, nil;                                  -- (a scroll: do you know it, can you learn it)
        if not edit and E.C.GM and E.C.GM.scroll then
            local oks, how, job, lv, have = pcall(E.C.GM.scroll, spell);
            if oks and how then
                learn = how == 'known' and 'You know this spell.' or how == 'now' and 'You can learn this now.' or how == 'as' and ('You can learn this as %s.'):format(job)
                    or how == 'no' and ("Your job can't learn this. %s %d."):format(job, lv) or have > 0 and ('Needs %s %d. Yours is %d.'):format(job, lv, have) or ('Needs %s %d.'):format(job, lv);
                lc = ({ known = { 0.42, 0.95, 0.50 }, now = { 1.0, 0.90, 0.25 }, later = WH })[how] or GREY;
                w = max(w, O.width('omni', px, learn) + 30 * k);
            end
        end
        w = floor(min(SW * 0.5, w));
        local h = floor(z + 24 * k + max(0, #rows - 2) * 20 * k + 8 * k + (learn and 26 * k or 0));
        HT.iw, HT.ih = w, h;
        shadow(dl, x, y, w, h);
        H.tools.ground(dl, x, y, w, h, 0.98, k);
        DL.RF(dl, x + 12 * k, y + 11 * k, x + 12 * k + z, y + 11 * k + z, U4(0.033, 0.076, 0.144, 1), 0);
        local t = it and E.item_icon(it[1]) or nil;
        if t then DL.I(dl, t.ptr, x + 14 * k, y + 13 * k, x + 10 * k + z, y + 9 * k + z, 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        DL.R(dl, x + 12 * k, y + 11 * k, x + 12 * k + z, y + 11 * k + z, U4(lite[1], lite[2], lite[3], 0.9), 0, 0, 1);
        local tx, rx = x + z + 24 * k, x + w - 12 * k;
        local function badge(s, c) local bw = floor(O.width('omni', 11 * k, s) + 12 * k); rx = rx - bw; DL.RF(dl, rx, y + 13 * k, rx + bw, y + 31 * k, U4(c[1], c[2], c[3], 1), 0); DL.R(dl, rx, y + 13 * k, rx + bw, y + 31 * k, U4(0, 0, 0, 1), 0, 0, 1); O.words(dl, 'omni', 11 * k, s, rx + bw / 2, y + 14.5 * k, WH, 1, 0.5); rx = rx - 4 * k; end
        if it and it[3] then badge('Ex', { 0.10, 0.45, 0.28 }); end
        if it and it[2] then badge('Rare', { 0.62, 0.42, 0.05 }); end
        two(dl, 26 * k, name, tx, y + 9 * k, lite, 1, rx - tx - 4 * k);
        if rows[2] then O.words(dl, 'omni', 13 * k, rows[2][1], tx, y + 37 * k, SOFT, 1, 0, x + w - 12 * k - tx); end
        for i = 3, #rows do
            local c = rows[i][2];
            local wait = rows[i][1]:find('^<%d+/%d+%s.*%d:%d%d') ~= nil;   -- ("<1/1 1:20:22/[20:00:00, 0:05]>": its charges, and how long until it can be used)
            if c then local hi, lo = max(c[1], c[2], c[3]), min(c[1], c[2], c[3]); if hi < 0.35 or hi - lo < 0.18 then c = nil; end end
            O.words(dl, 'omni', px, rows[i][1], x + 14 * k, y + z + 22 * k + (i - 3) * 20 * k, wait and O.CYAN or c or WH, 1, 0, w - 26 * k);
        end
        if learn then DL.RF(dl, x + 14 * k, y + h - 30 * k, x + w - 14 * k, y + h - 29 * k, U4(0.75, 0.80, 0.88, 0.25), 0); O.words(dl, 'omni', px, learn, x + 14 * k, y + h - 25 * k, lc, 1, 0, w - 26 * k); end
        if edit then return w, h; end
        return 1, 1;
    end);
    cg._oi_x, cg._oi_y = nil, nil;
end
-- What the game and the server say, the last few lines: a training regime's page says who to defeat and what it pays in the chat, just
-- before it asks. Those lines are shown with the question (gamemenus_draw.lua)
local TOLD = {};
local REG = { 'defeat the following', 'instructs you', 'training regime', 'level range', 'training area', 'members? of the .+ family', 'members? of .+ family', 'designated target' };
function H.is_regime(s) s = s:lower(); for _, p in ipairs(REG) do if s:find(p) then return true; end end return false; end
function H.bare(s) return (s:gsub('[\1\2]', ''):gsub('^%s+', ''):gsub('^%[%d%d?:%d%d[^%]]-%]%s*', ''):gsub('%s+$', '')); end   -- (a line without another addon's "[08:43:48]" before it: the same line, sent again)
function H.note_line(mode, s)
    if type(s) ~= 'string' or (mode >= 1 and mode <= 15) or mode == 213 or mode == 214 then return; end
    for part in s:gsub('\7', '\n'):gmatch('[^\n]+') do
        part = H.bare(part);
        if part ~= '' then
            local same = false;
            for _, q in ipairs(TOLD) do if q.s == part and os.clock() - q.t < 2 then same = true; end end   -- (the same line, told twice)
            if not same then TOLD[#TOLD + 1] = { t = os.clock(), s = part, mode = mode }; if #TOLD > 30 then table.remove(TOLD, 1); end end
        end
    end
end
function H.told() return TOLD; end
-- Fields and Grounds of Valor in the chat: how far along you are, always in All and in a colour of its own (\3 orange, \4 blue, \5 back)
local vl = { t = -9, a = 0, b = 0, at = -9 };
local function regime_line(a, b)
    vl.a, vl.b, vl.at = a, b, os.clock();
    H.vf = { t = vl.at, a = a, b = b };
    return ('\3Training regime  %d / %d\5  %s'):format(a, b, a >= b and 'All of them defeated!' or (b - a) .. ' to go');
end
local function told_now(a, b) return vl.a == a and vl.b == b and os.clock() - vl.at < 3; end
local vsaid = {};                                                    -- (what the server said about it, for /omni menus info)
function H.vsay(s) vsaid[#vsaid + 1] = { t = os.clock(), s = s }; if #vsaid > 40 then table.remove(vsaid, 1); end end
function H.vsaid() return vsaid; end
function H.valor_msg(m, a, b)                                        -- (the server's own message: 558 one more defeated, a of b)
    a, b = tonumber(a) or 0, tonumber(b) or 0;
    if (m >= 550 and m <= 650) or (b > 1 and b <= 20 and a <= b) then H.vsay(('message %d: %d, %d'):format(m, a, b)); end
    if m ~= 558 or a < 1 or b < 1 or a > b or b > 60 or told_now(a, b) then return nil; end
    return regime_line(a, b);
end
function H.valor(line)                                               -- (a line of the chat -> how it is written; '': said already; nil: nothing to do with it)
    local s = line:gsub('[\1\2]', '');
    local low = s:lower();
    local now = os.clock();
    local a, b = low:match('progress:%s*(%d+)%s*/%s*(%d+)');
    local mark = low:find('designated target', 1, true) ~= nil or low:find('regime target', 1, true) ~= nil;
    if a or mark or H.is_regime(low) or low:find('regime', 1, true) or low:find('prowess', 1, true) then H.vsay(('line: %s'):format(s)); end
    if mark then vl.t = now; end
    if a and (mark or now - vl.t < 3 or low:find('%(%s*progress') or low:find('regime', 1, true)) then   -- (Records of Eminence says it with no bracket)
        a, b = tonumber(a), tonumber(b);
        if told_now(a, b) then return ''; end
        return regime_line(a, b);
    end
    if mark then                                                     -- (its count comes right after, or came just before; none at all: the words themselves, never lost)
        if now - vl.at < 3 then return ''; end
        return '\3Training regime\5  one more defeated';
    end
    if low:find('completed the training regime', 1, true) or low:find('completed your training regime', 1, true) then H.vf = { t = now, a = vl.b, b = vl.b, done = true }; return '\3Training regime complete!\5'; end
    if low:find('training regime', 1, true) then return (s:gsub('([Tt]raining regime)', '\3%1\5')); end
    if low:find('%d+ tabs?%f[%A]') and (low:find('obtain') or low:find('total')) then return (s:gsub('(%d[%d,]*)', '\3%1\5')); end
    if H.is_regime(low) then return (s:gsub('(%d+[~%-]?%d*)', '\3%1\5')); end
    return nil;
end
-- ... and big on the screen for a moment: how many are down, and when it is finished
function H.valor_flash()
    local edit = E.editing();
    local f = edit and { t = os.clock() - 0.6, a = 3, b = 6 } or H.vf;
    if not f or cfg().omni_valor == false then return; end
    local age, stay = os.clock() - f.t, f.done and 5 or 3.2;
    if age > stay or age < 0 then H.vf = nil; return; end
    local a = min(1, age / 0.18) * min(1, (stay - age) / 0.6);
    local k = size('vf_size');
    local pop = 1 + 0.35 * (1 - min(1, age / 0.22)) ^ 2;             -- (it lands: a little too big, then its size)
    local W, HH = floor(420 * k), floor(96 * k);
    window('OmniUI Training regime##omni_valor', 'vf_x', 'vf_y', W, HH, function(SW, SH) return (SW - W) / 2, SH * 0.38; end, function(dl, x, y)
        local cx, full = x + W / 2, f.done or f.a >= f.b;
        local c = full and { 0.45, 0.95, 0.50 } or O.ORANGE[1];
        local e0, e1 = U4(0.02, 0.07, 0.13, 0), U4(0.02, 0.07, 0.13, 0.80 * a);
        DL.RFM(dl, x, y, cx, y + HH, e0, e1, e1, e0); DL.RFM(dl, cx, y, x + W, y + HH, e1, e0, e0, e1);
        O.words(dl, 'omnihead', 22 * k, 'TRAINING REGIME', cx, y + 8 * k, WH, a, 0.5);
        local px = 44 * k * pop;
        O.words(dl, 'omnihead', px, f.done and 'COMPLETE' or ('%d / %d'):format(f.a, f.b), cx, y + 54 * k - px / 2, c, a, 0.5);
        local bx, bw, by = cx - 130 * k, 260 * k, y + 82 * k;        -- (one piece of the line for each to defeat)
        local n = max(1, f.b); local g = n > 1 and 3 * k or 0; local w = (bw - g * (n - 1)) / n;
        for i = 1, n do
            local x0 = bx + (i - 1) * (w + g);
            local on = f.done or i <= f.a;
            local new = i == f.a and not f.done and max(0, 1 - age / 0.7) or 0;
            DL.RF(dl, x0 - 1, by - 1, x0 + w + 1, by + 6 * k + 1, U4(0, 0, 0, 0.9 * a), 0);
            DL.RF(dl, x0, by, x0 + w, by + 6 * k, on and U4(c[1] + (1 - c[1]) * new, c[2] + (1 - c[2]) * new, c[3] + (1 - c[3]) * new, a) or U4(0.13, 0.24, 0.36, a), 0);
        end
        return W, HH;
    end);
end
-- A Magic Burst that landed: how much it did, and the spell. (omnitarget.lua's read_action tells of it)
local bu = nil;
local function commas(n) local s = tostring(floor(n)); while true do local r, q = s:gsub('^(%d+)(%d%d%d)', '%1,%2'); s = r; if q == 0 then return s; end end end
local function spell_name(id)
    local n = nil;
    if id then pcall(function() n = AshitaCore:GetResourceManager():GetSpellById(id).Name[1]; end); end
    return type(n) == 'string' and n or '';
end
local seen = { packet = 0, line = 0, last = 'none yet' };            -- (last: what became of the last one, for /omni burst)
local function same_name(a, b) return a:gsub('[^%w]', ''):lower() == b:gsub('[^%w]', ''):lower(); end
local function my_burst() local n = ''; pcall(function() n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end); return n; end
-- It is told twice: by the battle message, and by its line in the chat (whoever writes it: the game or SimpleLog). Whichever comes first shows it
local function burst_add(name, me, spell, amount, what, via)
    local now, n = os.clock(), tonumber(amount) or 0;
    if n <= 0 then seen.last = 'no damage in it'; return; end
    seen.last = 'shown';
    seen[via] = seen[via] + 1;
    if not me and bu and bu.me and now - bu.t < 1.5 then return; end   -- (yours is not pushed off by another's)
    if bu and same_name(bu.by, name) and now - bu.t < 1.5 and now >= bu.t and bu.via ~= via then
        if via == 'line' then return; end                            -- (shown already)
        bu.n, bu.via, bu.what = n, via, what;                        -- (the line came first: the message's own number, the others it hit are added to it)
        if spell ~= '' then bu.name = spell; end
        return;
    end
    if bu and same_name(bu.by, name) and bu.name == spell and bu.via == via and now - bu.t < 0.25 then bu.n = bu.n + n; return; end   -- (one spell on several of them: all of it together)
    bu = { t = now, by = name, name = spell, n = n, what = what, me = me, who = me and '' or name, via = via };
end
function H.burst_hit(actor, spell, amount, what)
    local party = AshitaCore:GetMemoryManager():GetParty();
    local me, who = actor == party:GetMemberServerId(0), '';
    if not me then pcall(function()                                  -- (your avatar's or wyvern's is yours)
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        local pet = ent:GetPetTargetIndex(party:GetMemberTargetIndex(0));
        me = pet ~= nil and pet ~= 0 and ent:GetServerId(pet) == actor;
    end); end
    if me then who = my_burst();
    else
        if cfg().bu_who ~= 'party' then seen.last = 'not yours, and Whose is set to Mine'; return; end
        for i = 1, 17 do if party:GetMemberIsActive(i) == 1 and party:GetMemberServerId(i) == actor then who = party:GetMemberName(i) or ''; end end
        if who == '' then return; end
    end
    burst_add(who, me, spell_name(spell), amount, what, 'packet');
end
local cast = { t = -9 };
local WHAT = { HP = 'HP drained', MP = 'MP drained', TP = 'TP drained' };
function H.burst_line(line)
    local said_ = tostring(line or ''):gsub('[\1\2]', ''):gsub('\7', '\n');
    for part in said_:gmatch('[^\n]+') do
        part = H.bare(part);
        local by, sp = part:match('^(.-) casts (.-)%.');
        if by then cast = { t = os.clock(), by = by, spell = sp }; end
        if part:find('Magic Burst!', 1, true) then
            local who, n, kind, spell = part:match('^%[(%D.-)%] (%d+) ?([HMT]?P?) ?Magic Burst! (.-) > ');   -- "[Paradoxical] 188 Magic Burst! Fire > DeathJacket"
            if not who then who, n, kind, spell = part:match('^%[%d+%] %[(.-)%] (%d+) ?([HMT]?P?) ?Magic Burst! (.-) > '); end
            if not who and os.clock() - cast.t < 3 then              -- "Magic Burst! The Death Jacket takes 188 points of damage."
                n = part:match('Magic Burst!.- takes (%d+) points? of damage');
                if not n then n, kind = part:match('Magic Burst! (%d+) ([HMT]P) drained'); end
                if n then who, spell = cast.by, cast.spell; end
            end
            if who and n then
                local mine, owner = my_burst(), who:match('%((.-)%)');
                local me = mine ~= '' and (same_name(who, mine) or (owner ~= nil and same_name(owner, mine)));
                local ok = me;
                if not me and cfg().bu_who == 'party' then
                    local party = AshitaCore:GetMemoryManager():GetParty();
                    for i = 1, 17 do if party:GetMemberIsActive(i) == 1 and same_name(party:GetMemberName(i) or '', who) then ok = true; end end
                end
                if not ok then seen.last = ('by %s, you are %s, and Whose is set to %s'):format(who, mine ~= '' and mine or 'not known', cfg().bu_who == 'party' and 'My party too' or 'Mine'); end
                if ok then burst_add(me and mine or who, me, spell or '', n, WHAT[kind or ''] or 'damage', 'line'); end
            else seen.last = 'a line it could not read: ' .. part:sub(1, 90); end
        end
    end
end
function H.burst_test()                                              -- (/omni burst: a sample, and whether any have been seen)
    bu = { t = os.clock(), by = '', name = 'Blizzard III', n = 1284, what = 'damage', me = true, who = '', via = 'packet' };
    return ('OmniUI %s. Magic bursts on screen: %s. Seen since it loaded: %d in the battle messages, %d in the chat. The last one: %s. Last moves: %s'):format(tostring(addon and addon.version or ''), cfg().omni_burst == false and 'off (/omni edit)' or 'on', seen.packet, seen.line, seen.last, C.fight_said and C.fight_said() or '');
end
function H.burst_off() bu = nil; end
-- It lands like a shout: MAGIC BURST! slams in from twice its size with a flash, beats twice with the number
-- under it, and drifts off: the words first, the number a little after
function H.burst()
    local edit = E.editing();
    local f = edit and { t = os.clock() - 1.70, n = 1284, what = 'damage', name = 'Blizzard III', who = '' } or bu;
    if not f or cfg().omni_burst == false then return; end
    local age, stay = os.clock() - f.t, 3.5;
    if age > stay or age < 0 then bu = nil; return; end
    local LAND = 0.13;
    local function ease(v) v = max(0, min(1, v)); return v * v * (3 - 2 * v); end
    local off, off2 = ease((age - stay + 1.45) / 1.0), ease((age - stay + 0.95) / 0.95);   -- (how far gone: the words, the number)
    local a = min(1, age / 0.07) * (1 - off);
    local k = size('bu_size') * 1.25;
    local W, HH = floor(460 * k), floor(186 * k);
    local cg = cfg();
    if cg.bu_v2 ~= true then                                         -- (it was smaller: the same middle as before)
        cg.bu_v2 = true;
        local x = tonumber(cg.bu_x) or -1;
        if x >= 0 then cg.bu_x = max(0, floor(x - (W - 260 * size('bu_size')) / 2)); end
    end
    local s = 1;                                                     -- (how big: it falls in, then two beats)
    if age < LAND then local u = 1 - age / LAND; s = 1 + 1.15 * u * u;
    else for _, at in ipairs({ 0.55, 1.00 }) do local u = (age - at) / 0.34; if u > 0 and u < 1 then s = s + 0.17 * math.sin(u * math.pi) ^ 2; end end end
    local hit = max(0, 1 - max(0, age - LAND) / 0.28) * (age >= LAND and 1 or 0);   -- (the flash as it lands)
    window('OmniUI Magic burst##omni_burst', 'bu_x', 'bu_y', W, HH, function(SW, SH) return (SW - W) / 2, SH * 0.20; end, function(dl, x, y)
        local cx, cy = x + W / 2, y + (46 - 22 * off) * k;
        local hi, lo = O.ORANGE[1], O.ORANGE[2];
        local bh, bw = (34 + 10 * hit) * k * s, W * 0.5 * min(1.25, 0.55 + 0.45 * min(1, age / LAND) + 0.25 * hit);
        local dark = YUI_U4K or U4;                                  -- (dark in Pearl too: the white letters need it)
        local c0, c1 = dark(0.02, 0.05, 0.10, 0), dark(0.02, 0.05, 0.10, 0.62 * a);
        DL.RFM(dl, cx - bw, cy - bh, cx, cy + bh, c0, c1, c1, c0); DL.RFM(dl, cx, cy - bh, cx + bw, cy + bh, c1, c0, c0, c1);
        local g0, g1 = U4(hi[1], hi[2], hi[3], 0), U4(hi[1], hi[2], hi[3], (0.16 + 0.60 * hit + 0.9 * max(0, s - 1)) * a);
        DL.RFM(dl, cx - bw, cy - bh * 0.7, cx, cy + bh * 0.7, g0, g1, g1, g0); DL.RFM(dl, cx, cy - bh * 0.7, cx + bw, cy + bh * 0.7, g1, g0, g0, g1);
        for _, q in ipairs({ -1, 1 }) do                             -- (a line over it and one under it, shooting out from the middle)
            local ly = cy + q * bh * 0.86;
            local o0, o1 = U4(hi[1], hi[2], hi[3], 0), U4(hi[1], hi[2], hi[3], a);
            DL.RFM(dl, cx - bw, ly - 1.2 * k, cx, ly + 1.2 * k, o0, o1, o1, o0); DL.RFM(dl, cx, ly - 1.2 * k, cx + bw, ly + 1.2 * k, o1, o0, o0, o1);
        end
        local px = 62 * k * s;
        local w1, w2 = O.width('omnihead', px, 'MAGIC '), O.width('omnihead', px, 'BURST!');
        local tx, ty = cx - (w1 + w2) / 2, cy - px * 0.53;
        local mix = { hi[1] + (1 - hi[1]) * hit, hi[2] + (1 - hi[2]) * hit, hi[3] + (1 - hi[3]) * hit };
        O.words(dl, 'omnihead', px, 'MAGIC ', tx, ty, WH, a, 0);
        O.words(dl, 'omnihead', px, 'BURST!', tx + w1, ty, mix, a, 0);
        local q = age - 0.45;                                        -- (the number: a slam of its own, then it beats with the words)
        if q < 0 then return W, HH; end
        local b, ns = min(1, q / 0.06) * (1 - off2), 1;
        if q < 0.14 then ns = 1 + (1 - q / 0.14) ^ 2; else local u = (age - 1.00) / 0.34; if u > 0 and u < 1 then ns = 1 + 0.17 * math.sin(u * math.pi) ^ 2; end end
        local nhit = q >= 0.14 and max(0, 1 - (q - 0.14) / 0.28) or 0;
        local ny = y + (124 - 22 * off2) * k;
        local nb, nh = 190 * k, 36 * k * ns;
        local d0, d1 = dark(0.02, 0.05, 0.10, 0), dark(0.02, 0.05, 0.10, 0.62 * b);
        DL.RFM(dl, cx - nb, ny - nh, cx, ny + nh, d0, d1, d1, d0); DL.RFM(dl, cx, ny - nh, cx + nb, ny + nh, d1, d0, d0, d1);
        local e0, e1 = U4(hi[1], hi[2], hi[3], 0), U4(hi[1], hi[2], hi[3], (0.05 + 0.55 * nhit) * b);
        DL.RFM(dl, cx - nb, ny - nh * 0.8, cx, ny + nh * 0.8, e0, e1, e1, e0); DL.RFM(dl, cx, ny - nh * 0.8, cx + nb, ny + nh * 0.8, e1, e0, e0, e1);
        local big, small = 76 * k * ns, 30 * k * ns;
        local word, all = f.what:upper(), commas(f.n);
        local nw = O.width('omnihead', big, all);
        local x0 = cx - (nw + 8 * k + O.width('omnihead', small, word)) / 2;
        O.words(dl, 'omnihead', big, all, x0, ny - big * 0.53, WH, b, 0);
        O.words(dl, 'omnihead', small, word, x0 + nw + 8 * k, ny + big * 0.35 - small * 0.88, hi, b, 0);
        local under = f.name or '';
        if (f.who or '') ~= '' then under = f.who .. (under ~= '' and '   ' .. under or ''); end
        if under ~= '' then O.words(dl, 'omni', 15 * k, under, cx, y + (164 - 22 * off2) * k, { 0.55, 1.0, 0.80 }, b, 0.5); end
        return W, HH;
    end);
end
local rg = {};
function H.regime(said_)                                             -- (a question -> the lines that came with it, or nil: not one about a regime)
    if type(said_) ~= 'string' or not said_:lower():find('regime') then return nil; end
    local now = os.clock();
    if rg.said ~= said_ or now - rg.at > 0.5 or now < rg.at or (now - rg.t0 < 1 and rg.n ~= #TOLD) then
        local l, from = {}, 1;
        for _, q in ipairs(TOLD) do
            if now - q.t < 8 and not said_:find(q.s, 1, true) and ((q.mode < 20 or q.mode > 120) or H.is_regime(q.s)) then
                l[#l + 1] = q.s;
                if q.s:lower():find('following') or q.s:lower():find('instructs') then from = #l; end   -- (another page looked at just before: only this one)
            end
        end
        if from > 1 and l[from]:find('^%l') then from = from - 1; l[from] = l[from] .. ' ' .. table.remove(l, from + 1); end   -- (one sentence sent as two lines)
        local out = {}; for i = from, min(#l, from + 9) do out[#out + 1] = l[i]; end
        rg = { said = said_, t0 = rg.said == said_ and rg.t0 or now, lines = #out > 0 and out or (rg.said == said_ and rg.lines or nil), n = #TOLD };
    end
    rg.at = now;
    return rg.lines;
end
-- What the help line says, whole. A long one rolls past in the game (and round again), a piece at a time: a card that copied it would never
-- stand still. So: the game's own words for the skill or spell in the list, once what is showing is a piece of them; anything else shows as it
-- began until all of it has gone by once, then whole (and is known from then on)
local roll = { known = {} };
local function bare(t) return (t:gsub('[^%w]', '')); end
local function told_of(name)                                         -- (a skill's or spell's description, on one line)
    local d = nil;
    pcall(function()
        local rm = AshitaCore:GetResourceManager();
        for _, get in ipairs({ 'GetAbilityByName', 'GetSpellByName' }) do
            local r = rm[get](rm, name, 0);
            local t = r and r.Description and r.Description[1];
            if type(t) == 'string' and #t > 20 then d = d or {}; d[#d + 1] = t:gsub('\129\96', '~'):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', ''); end
        end
    end);
    return d;
end
function H.whole(text, names)
    if #text < 24 then roll.first, roll.acc, roll.full = nil, nil, nil; return text; end
    local v = bare(text);
    if roll.data and #v > 12 and roll.data[2]:find(v, 1, true) then return roll.data[1]; end
    roll.data = nil;
    if text ~= roll.tried then
        roll.tried = text;
        for _, n in ipairs(names or {}) do
            if roll.known[n] == nil then roll.known[n] = told_of(n) or false; end
            for _, d in ipairs(roll.known[n] or {}) do
                local b = bare(d);
                if not d:find('[\128-\255]') and #v > 12 and (b .. b):find(v, 1, true) then roll.data = { d, b .. b }; roll.first = nil; return d; end
            end
        end
    end
    local acc = roll.first and roll.acc or nil;
    if acc then
        if text == roll.first and #acc == #text then return roll.full or text; end
        local all = roll.full and (roll.full .. ' ' .. roll.full) or nil;
        if all and #v > 12 and bare(all):find(v, 1, true) then return roll.full; end
        local add = nil;
        if acc:sub(-#text) == text then add = '';
        else for l = min(#text - 1, #acc), max(12, floor(#text * 0.6)), -1 do if acc:sub(-l) == text:sub(1, l) then add = text:sub(l + 1); break; end end end
        if add and not roll.full then
            roll.acc = acc .. add;
            local p = roll.acc:find(roll.first:sub(1, 24), #roll.first, true);   -- (round again: that was all of it)
            if p then roll.full = roll.acc:sub(1, p - 1):gsub('%s+', ' '):gsub(' $', ''); roll['=' .. roll.first] = roll.full; end
            return roll.full or roll.first;
        end
        if #acc > #roll.first and text:sub(1, 24) == roll.first:sub(1, 24) then   -- (back at its beginning at once: the end was seen too)
            roll.full = acc; roll['=' .. roll.first] = acc; return acc;
        end
    end
    roll.first, roll.acc, roll.full = text, text, roll['=' .. text];
    return roll.full or text;
end
function H.read_help()
    local g = vana.gameui;
    local SW, SH = E.screen();
    local T = { info = {}, boxes = {} };
    local menu = nil;
    for _, n in ipairs(g.windows() or {}) do
        local w = g.window(n);
        if w and not w.closing then
            if w.focused and not HUDW[n] then menu = n; T.w = w; end
            if bars[n] ~= nil and n ~= 'helpwind' and n ~= 'titlewin' then T.info[#T.info + 1] = w;
            elseif n == 'iteminfo' or n:find('^item[%dx]') then
                if not items[n] then items[n] = true; pcall(g.hide, n); end
                if w.lines and #w.lines > 0 then T.item = w; end
            elseif not HUDW[n] and n:find('map', 1, true) then T.map = T.map or n ~= 'map0';   -- (the game's map is up)
            elseif not HUDW[n] and not w.focused and #(w.rows or {}) == 0 and w.drawn and costs(w) and (w.x > SW * 0.80 or w.x < SW * 0.16) and w.y < SH * 0.06 and w.h < SH * 0.10 and w.w < SW * 0.16 then
                bars[n] = true; pcall(g.hide, n);                    -- (the little box at the top right: what a skill or spell costs)
                T.info[#T.info + 1] = w;
            elseif not HUDW[n] then T.boxes[#T.boxes + 1] = { w.x, w.y, w.w, w.h }; end
        end
    end
    H.menu_now = menu;
    if not menu or (T.map and (menu == 'query' or menu == 'gmtell')) then return nil; end   -- (where will you go: the map shows it, nothing of ours over it)
    T.title = table.concat(said(g.window('titlewin')), ' ');
    T.text = table.concat(said(g.window('helpwind')), ' ');
    local names, cy = {}, nil;                                        -- (the picked one's name first, then the rest of the list's)
    for _, r in ipairs(T.w.rows or {}) do if r.cursor then cy = r.y + (r.h or 16) / 2; end end
    for _, l in ipairs(T.w.lines or {}) do
        local n = tostring(l.text or ''):gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '');
        if #n > 2 and n:find('%a') then if cy and math.abs((l.y or 0) + (l.h or 16) / 2 - cy) < 9 then table.insert(names, 1, n); else names[#names + 1] = n; end end
    end
    T.text = H.whole(T.text, names);
    for i, w in ipairs(T.info) do T.info[i] = table.concat(said(w), '   '); end
    T.info = table.concat(T.info, '   ');
    T.info = T.info:gsub('^(%d+)%s*MP%s*Cost', 'MP Cost %1'):gsub('MP%s*Cost%s*', 'MP cost '):gsub('(%d+) (%d) (%d) Next', 'Next %1 %2 %3'):gsub('Next%s*(%d+)%s*:?%s*(%d)%s*(%d)', 'Next %1:%2%3'):gsub('%s*Next 0+:00', '');   -- (what it costs, and how long until it's ready)
    if T.item then T.item = { rows = H.item_rows(T.item) }; end
    if T.text == '' and T.info == '' and not T.item then return nil; end
    T.box = E.C.GM and E.C.GM.box and E.C.GM.box(menu) or T.w;
    local y0, y1 = 1e9, -1e9;
    for _, r in ipairs(T.w.rows or {}) do y0, y1 = min(y0, r.y), max(y1, r.y + (r.h or 16)); if r.cursor then T.cy = r.y; end end
    if T.cy and T.box ~= T.w and y1 > y0 then T.cy = T.box.y + 16 + (T.box.h - 32) * (T.cy - y0) / (y1 - y0); end   -- (our own menu can stand elsewhere than the game's: beside the choice in ours)
    return T;
end
function H.help()
    local g = vana and vana.gameui or nil;
    if not (g and g.hide and g.window and g.windows) then return; end
    local off = cfg().omni_helpbar ~= true;
    for n, hid in pairs(bars) do if hid ~= off then bars[n] = off; pcall(off and g.hide or g.show, n); end end
    for n, hid in pairs(items) do if hid ~= off then items[n] = off; pcall(off and g.hide or g.show, n); end end
    if E.editing() then HT.t = nil; if off then H.tip_edit(); end return; end
    HT.was = nil;
    if not off or cfg().omni_tip == false then HT.t = nil; if off then local ok, t = pcall(H.read_help); end return; end
    local now = os.clock();
    if now - HT.at > 0.05 or now < HT.at then HT.at = now; local ok, t = pcall(H.read_help); HT.t = ok and t or nil; end
    local T = HT.t;
    if not T then return; end
    local k = max(0.5, (tonumber(cfg().scale) or 1) * (tonumber(cfg().tip_size) or 1));
    local W, HH = HT.w or floor(300 * k), HT.h or floor(60 * k);
    local SW, SH = E.screen();
    local b, best, X, Y = T.box, nil, 0, 0;
    local cy = (T.cy or b.y) - 10 * k;
    for i, p in ipairs({ { b.x + b.w + 14 * k, cy }, { b.x - W - 14 * k, cy }, { b.x, b.y - HH - 12 * k }, { b.x, b.y + b.h + 12 * k } }) do
        local px, py = max(4, min(SW - W - 4, p[1])), max(4, min(SH - HH - 4, p[2]));
        local bad = i;
        T.boxes[#T.boxes + 1] = { b.x, b.y, b.w, b.h };
        for _, o in ipairs(T.boxes) do bad = bad + max(0, min(px + W, o[1] + o[3]) - max(px, o[1])) * max(0, min(py + HH, o[2] + o[4]) - max(py, o[2])); end
        T.boxes[#T.boxes] = nil;
        if not best or bad < best then best, X, Y = bad, px, py; end
    end
    HT.t_y = floor(Y);
    if T.item then H.item_card(T, b, SW, SH, k); end
    if T.text == '' and T.info == '' then return; end
    H.help_card(T, X, Y, W, HH, SW, SH, k);
end
-- Edit layout: a sample of each, to drag where they should be. Dragging one puts them where you left them from then on
function H.tip_edit()
    local cg = cfg();
    if cg.omni_tip == false then return; end
    local SW, SH = E.screen();
    local k = max(0.5, (tonumber(cg.scale) or 1) * (tonumber(cg.tip_size) or 1));
    H.help_card({ title = 'Menu tooltip', text = 'What the menu you are in says shows here. Drag it where you want it.', info = '' }, 0, 0, HT.w or floor(300 * k), HT.h or floor(60 * k), SW, SH, k, true);
    H.item_card({ item = { rows = { { 'Item card' }, { 'What you point at in a list' }, { 'DEF:1  HP+5' }, { 'Lv.1 All Jobs' } } }, text = '', info = '' }, { x = 0, y = 0, w = 0, h = 0 }, SW, SH, k, true);
    local now, was = { cg.tip_x, cg.tip_y, cg.tipi_x, cg.tipi_y }, HT.was;
    if was and imgui.IsMouseDown(0) then
        for i = 1, 4 do if was[i] >= 0 and now[i] >= 0 and math.abs(was[i] - now[i]) > 0.5 and cg.tip_at ~= 'mine' then cg.tip_at = 'mine'; H.dirty = os.clock(); end end
    end
    HT.was = now;
end
function H.help_card(T, X, Y, W, HH, SW, SH, k, edit)
    local cg = cfg();
    if tip_mine('tip') then X, Y = max(4, min(SW - W - 4, cg.tip_x)), max(4, min(SH - HH - 4, cg.tip_y)); end
    cg._oh_x, cg._oh_y = floor(X), floor(Y);
    window(edit and 'OmniUI Tooltip place##omni_tip' or 'OmniUI Help##omni_help', edit and 'tip_x' or '_oh_x', edit and 'tip_y' or '_oh_y', W, HH, edit and H.TIP_HOME.tip or function() return X, Y; end, function(dw, x, y)
        local dl = edit and dw or imgui.GetForegroundDrawList();
        if edit then x, y = floor(x), floor(y); else x, y = floor(X), floor(Y); end
        local lite = O.job();
        local px, most = 13.5 * k, 330 * k;
        if HT.key ~= T.text .. k then                                -- (measured when the words change)
            HT.key, HT.lines, HT.lw = T.text .. k, {}, 0;
            if T.text ~= '' then
                local line = '';
                for word in T.text:gmatch('%S+') do
                    local t = line == '' and word or (line .. ' ' .. word);
                    if line ~= '' and O.width('omni', px, t) > most then HT.lines[#HT.lines + 1] = line; line = word; else line = t; end
                end
                HT.lines[#HT.lines + 1] = line;
            end
            for _, l in ipairs(HT.lines) do HT.lw = max(HT.lw, O.width('omni', px, l)); end
        end
        local tw, iw = O.width('omnihead', 20 * k, T.title), T.info ~= "" and O.width('omni', px, T.info) or 0;
        local w = floor(max(HT.lw, tw + (iw > 0 and iw + 22 * k or 0), 90 * k) + 24 * k);
        local h = floor((T.title ~= '' or iw > 0) and 32 * k or 9 * k) + #HT.lines * floor(18 * k) + floor(7 * k);
        HT.w, HT.h = w, h;
        shadow(dl, x, y, w, h);
        local p, q = U4(0.055, 0.190, 0.305, 0.98), U4(0.030, 0.075, 0.150, 0.98);
        DL.RFM(dl, x, y, x + w, y + h, p, p, q, q);
        DL.R(dl, x, y, x + w, y + h, U4(0, 0, 0, 1), 0, 0, 1);
        DL.RF(dl, x, y, x + floor(4 * k), y + h, U4(lite[1], lite[2], lite[3], 1), 0);
        if T.title ~= '' then two(dl, 20 * k, T.title, x + 13 * k, y + 6 * k, lite, 1); end
        if iw > 0 then
            local cost, next_ = T.info:match('^(.-)(Next %d+:%d%d.*)$');
            if next_ then
                O.words(dl, 'omni', px, next_, x + w - 10 * k, y + 8 * k, O.CYAN, 1, 1);
                if cost ~= '' then O.words(dl, 'omni', px, cost, x + w - 10 * k - iw, y + 8 * k, GOLD, 1, 0); end
            else O.words(dl, 'omni', px, T.info, x + w - 10 * k, y + 8 * k, GOLD, 1, 1); end
        end
        local ty = y + ((T.title ~= '' or iw > 0) and 32 * k or 8 * k);
        for i, l in ipairs(HT.lines) do O.words(dl, 'omni', px, l, x + 13 * k, ty + (i - 1) * floor(18 * k), WH, 1, 0); end
        if edit then return w, h; end
        return 1, 1;
    end);
    cg._oh_x, cg._oh_y = nil, nil;
end

