-- omnifill.lua : Tab in the macro editor, as in the game's own: the word at the caret becomes a phrase of the game's auto-translate list
-- (shown {Like this}, saved as the game saves it), one of your skills or spells that list doesn't have, or an item you carry. Tab again,
-- or up and down, for the next one; Enter or typing on keeps it.
local F = {};
local E, O, C, imgui, DL, U4 = nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local WH, GREY, SOFT, GREEN = { 1, 1, 1 }, { 0.62, 0.66, 0.74 }, { 0.86, 0.90, 0.95 }, { 0.55, 1.0, 0.80 };
local COLS, ROWS = 2, 5;
local on = nil;                                                      -- (the list that is open: { id, l, list, n, a, b, at })
local list, code_of = nil, {};

local function rm() return AshitaCore:GetResourceManager(); end
local function decode(code)                                          -- (the game's own words for a phrase)
    local ok, t = pcall(function() return AshitaCore:GetChatManager():ParseAutoTranslate(code, false); end);
    t = ok and type(t) == 'string' and t or '';
    if t == code or t:find('[%z\1-\31\127-\255{}]') then return ''; end
    return (t:gsub('^%s+', ''):gsub('%s+$', ''));
end
local function phrases()                                             -- (every phrase: { name, code, id }, read once)
    if list then return list; end
    list = {};
    pcall(function()
        local t = dofile(vana.paths.addons .. '\\vanacore\\libs\\windower\\res\\auto_translates.lua');
        for id, q in pairs(t) do
            local a, b = floor(id / 256), id % 256;
            if type(q) == 'table' and type(q.en) == 'string' and a > 0 and a < 256 and b > 0 and a ~= 253 and b ~= 253 then   -- (b 0: a heading of the list)
                list[#list + 1] = { q.en, string.char(253, 2, 2, a, b, 253), id };
            end
        end
    end);
    table.sort(list, function(x, y) return x[3] < y[3]; end);
    return list;
end
local mine = { at = -99 };
local function yours()                                               -- (your skills, your spells, what you carry)
    if os.clock() - mine.at < 20 and os.clock() >= mine.at then return mine; end
    mine = { at = os.clock(), ja = {}, ma = {}, it = {} };
    pcall(function()
        local pl, r = AshitaCore:GetMemoryManager():GetPlayer(), rm();
        for i = 1, 1791 do
            local ok, has = pcall(pl.HasAbility, pl, i);
            if ok and has == true then local a = r:GetAbilityById(i); local n = a and a.Name and a.Name[1]; if type(n) == 'string' and #n > 1 then mine.ja[n:lower()] = n; end end
        end
        for i = 1, 1023 do
            local ok, has = pcall(pl.HasSpell, pl, i);
            if ok and has == true then local a = r:GetSpellById(i); local n = a and a.Name and a.Name[1]; if type(n) == 'string' and #n > 1 then mine.ma[n:lower()] = n; end end
        end
    end);
    pcall(function()
        local inv, r = AshitaCore:GetMemoryManager():GetInventory(), rm();
        for _, bag in ipairs({ 0, 3, 8, 10, 11, 12, 13, 14, 15, 16 }) do
            for i = 1, min(81, inv:GetContainerCountMax(bag) or 0) do
                local q = inv:GetContainerItem(bag, i);
                if q and (q.Id or 0) > 0 and q.Id < 65535 then local a = r:GetItemById(q.Id); local n = a and a.Name and a.Name[1]; if type(n) == 'string' and #n > 1 then mine.it[n:lower()] = n; end end
            end
        end
    end);
    return mine;
end
local KIND = { ja = 'ja', jobability = 'ja', pet = 'ja', ws = 'ja', weaponskill = 'ja', bstpet = 'ja', ma = 'ma', magic = 'ma', nin = 'ma', ninjutsu = 'ma', so = 'ma', song = 'ma',
               item = 'it', equip = 'it', equipset = 'it', ra = 'it' };
-- What could stand for these words -> { { name, code or nil }, ... }, the likeliest first
function F.find(words, cmd)
    local w = words:lower():gsub('%s+', ' '):gsub(' $', '');
    if #w < 2 then return {}; end
    local me, kind, out, have = yours(), KIND[cmd or ''], {}, {};
    local function add(name, code, id)
        local n = name:lower();
        if have[n] then return; end
        local first = n:sub(1, #w) == w;
        if not first and not (' ' .. n):find(' ' .. w, 1, true) and not n:find('[%-%(\']' .. w:gsub('%p', '%%%0')) then return; end
        have[n] = true;
        local rank = first and 0 or 1;
        if kind == 'ja' or kind == 'ma' then                         -- (after /ja a skill, after /ma a spell; yours before the rest)
            local it = nil;
            pcall(function() it = kind == 'ja' and rm():GetAbilityByName(name, 0) or kind == 'ma' and rm():GetSpellByName(name, 0) or nil; end);
            rank = rank + (me[kind][n] and 0 or it and 4 or 8);
        elseif kind == 'it' then rank = rank + (me.it[n] and 0 or 8); end
        out[#out + 1] = { name, code, rank, id };
    end
    if kind == 'it' then for _, n in pairs(me.it) do add(n, nil, 0); end end
    for _, q in ipairs(phrases()) do add(q[1], q[2], q[3]); end
    if kind ~= 'it' then for i, t in ipairs({ me.ja, me.ma }) do for _, n in pairs(t) do add(n, nil, 90000 + i); end end end   -- (not in the game's list)
    table.sort(out, function(a, b) if a[3] ~= b[3] then return a[3] < b[3]; end if a[4] ~= b[4] then return a[4] < b[4]; end return a[1] < b[1]; end);
    for i = #out, 81, -1 do out[i] = nil; end
    for i = #out, 1, -1 do                                           -- (as this game has it: a phrase it doesn't know is left out)
        local q = out[i];
        if q[2] then local t = decode(q[2]); if t == '' then table.remove(out, i); else q[1] = t; end end
    end
    return out;
end
-- The words before the caret that something fits, the longest first -> where they begin, what fits
local function at_caret(s, caret)
    local cmd = s:match('^%s*/(%a+)');
    cmd = cmd and cmd:lower();
    local head, from = s:sub(1, caret), 1;
    for p in head:gmatch('()["{}<>]') do from = p + 1; end           -- (not across a quote or another phrase)
    local p = head:match('()%S', from);
    while p do
        if head:sub(p, p) ~= '/' then
            local l = F.find(head:sub(p), cmd);
            if #l > 0 then return p, l; end
        end
        p = head:match('^%S+%s+()%S', p);
    end
    return nil;
end
local function written(s, a, q, own)                                 -- (how it is put in -> the words, and where they begin: a lone quote before them goes)
    local before = s:sub(1, a - 1);
    local _, quotes = before:gsub('"', '');
    local open = quotes % 2 == 1;
    if q[2] and not own then
        if open then a = before:match('()"%s*$') or a; end
        return '{' .. q[1] .. '}', a;
    end
    if open then a = before:match('"()%s*$') or a; return q[1] .. '"', a; end
    return q[1]:find(' ', 1, true) and '"' .. q[1] .. '"' or q[1], a;
end
-- The game's codes shown {Like this}, and back
function F.show(raw)
    return (raw:gsub('\253....\253', function(c) local t = decode(c); if t == '' then return nil; end code_of[t:lower()] = c; return '{' .. t .. '}'; end));
end
function F.codes(s)
    return (s:gsub('{([^{}]+)}', function(n)
        local k = n:lower();
        if not code_of[k] then for _, q in ipairs(phrases()) do if q[1]:lower() == k then code_of[k] = q[2]; break; end end end
        return code_of[k];                                           -- (nil: no phrase of the game's, left as typed)
    end));
end
function F.plain(s) local ok, t = pcall(C.mb_plain, F.codes(s)); return ok and t or s; end   -- (as a command takes it)

---------------------------------------------------------------------------------------------------- the box you type in
local function put(d, n)                                             -- (the n-th in the place of what is there now)
    n = (n - 1) % #on.list + 1;
    local s, q = d.Buf, on.list[n];
    local t, a = written(on.base, on.from, q, on.own);
    local tail = on.base:sub(on.caret + 1);
    if t:sub(-1) == '"' and tail:sub(1, 1) == '"' then t = t:sub(1, -2); end
    local all = on.base:sub(1, a - 1) .. t .. tail;
    if #all >= d.BufSize then on = nil; F.none = os.clock(); return; end   -- (no room: left as it is)
    d:DeleteChars(0, #s); d:InsertChars(0, all);
    d.CursorPos = a - 1 + #t; d:ClearSelection();
    on.n, on.now, on.at = n, all, os.clock();
end
local function TAB() return ImGuiInputTextFlags_CallbackCompletion or 64; end
local function UPDOWN() return ImGuiInputTextFlags_CallbackHistory or 128; end
local function call(d)
    local ok, err = pcall(function()
        local f = d.EventFlag;
        if f == TAB() then
            local s = d.Buf;
            if on and on.id == F.id and on.l == F.l and on.now == s then put(d, on.n + 1); return; end
            local caret = d.CursorPos;
            local a, l = at_caret(s, caret);
            if a then on = { id = F.id, l = F.l, own = F.own, list = l, base = s, from = a, caret = caret }; put(d, 1);
            else on = nil; F.none = os.clock(); end
        elseif f == UPDOWN() then
            if on and on.id == F.id and on.l == F.l and on.now == d.Buf then put(d, on.n + (d.EventKey == ImGuiKey_UpArrow and -1 or 1)); end
        end
    end);
    if not ok then on = nil; E.err('omnifill', err); end
    return 0;
end
local flags = nil;
-- One line's box; buf as InputText's. After it: is the list still this one's?
function F.box(label, buf, most, id, l, own)
    F.id, F.l, F.own = id, l, own;
    flags = flags or bit.bor(TAB(), UPDOWN());
    local r = imgui.InputText(label, buf, most, flags, call);
    if on and on.id == id and on.l == l and on.now ~= buf[1] then on = nil; end   -- (typed on: it stays as it is)
    return r;
end
local function over(mx, my) local b = on and on.box; return b and mx >= b[1] and mx < b[3] and my >= b[2] and my < b[4]; end
function F.under(id, x, y, w, h)                                     -- (is the mouse on the list, and this box under it? then the box doesn't take the click)
    local b = on and on.id == id and on.box;
    if not b then return false; end
    local mx, my = imgui.GetMousePos();
    return over(mx, my) and x < b[3] and b[1] < x + w and y < b[4] and b[2] < y + h;
end
function F.close() on = nil; end
function F.open_on(id, l) return on ~= nil and on.id == id and on.l == l; end
-- The list, over the other lines. lines: the boxes' own; active: is that line being typed in
function F.draw(dl, id, lines, active, x, y, w, rh, k)               -- (x, y: line 1's box)
    if not on or on.id ~= id then return; end
    if #on.list < 2 then if not active then on = nil; end return; end
    local mx, my = imgui.GetMousePos();
    if not active and not over(mx, my) then on = nil; return; end
    local each, n = floor(COLS * ROWS), #on.list;
    local page = floor((on.n - 1) / each);
    local shown = min(each, n - page * each);
    local tall = n <= ROWS and n or ROWS;
    local lh, pad = floor(18.5 * k), floor(4 * k);
    local hh = tall * lh + 2 * pad;
    local by = y + (on.l - 1) * rh;
    local y0 = on.l <= 3 and by + floor(27 * k) or by - hh - floor(3 * k);
    on.box = { x, y0, x + w, y0 + hh };
    DL.RF(dl, x - 1, y0 - 1, x + w + 1, y0 + hh + 1, U4(0, 0, 0, 1), 0);
    DL.RF(dl, x, y0, x + w, y0 + hh, U4(0.045, 0.125, 0.225, 1), 0);
    DL.RF(dl, x, y0, x + max(2, floor(3 * k)), y0 + hh, U4(1, 0.50, 0.03, 1), 0);
    local count = (n > 1) and ('%d of %d'):format(on.n, n) or nil;
    local cols = n > ROWS and COLS or 1;
    local cw = floor((w - 12 * k - 62 * k) / cols);
    for i = 1, shown do
        local q = on.list[page * each + i];
        local cx, cy = x + floor(8 * k) + floor((i - 1) / ROWS) * cw, y0 + pad + (i - 1) % ROWS * lh;
        local hot = mx >= cx and mx < cx + cw - 4 * k and my >= cy and my < cy + lh;
        local cur = page * each + i == on.n;
        if cur then DL.RF(dl, cx, cy, cx + cw - 4 * k, cy + lh, U4(0.86, 0.42, 0.05, 1), 0); elseif hot then DL.RF(dl, cx, cy, cx + cw - 4 * k, cy + lh, U4(0.12, 0.27, 0.43, 1), 0); end
        O.words(dl, 'omni', 13 * k, q[1], cx + 6 * k, cy + 1 * k, cur and WH or q[2] and SOFT or GREEN, 1, 0, cw - 16 * k);
        if hot and imgui.IsMouseClicked(0) then                      -- (picked with the mouse)
            local t, a = written(on.base, on.from, q, on.own);
            local tail = on.base:sub(on.caret + 1);
            if t:sub(-1) == '"' and tail:sub(1, 1) == '"' then t = t:sub(1, -2); end
            lines[on.l][1] = on.base:sub(1, a - 1) .. t .. tail;
            on = nil;
            return;
        end
    end
    if count then O.words(dl, 'omni', 11.5 * k, count, x + w - 7 * k, y0 + pad + 1 * k, GREY, 1, 1); end
end
function F.init(env, o) E, O, C, imgui, DL, U4 = env, o, env.C, env.imgui, env.DL, env.U4; end
return F;
