-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_names.lua : the names in Macros' two lists, the macro books' and the equipment sets'. The game draws them as
-- little pictures of letters, which VanaCore can't give as words, so they're put together from two things:
--   the game's own files  USER\<your character>\mcr.ttl, mcr_2.ttl (24 bytes, then 20 names of 16) and es0.dat ... es9.dat
--                         (24 bytes, then 20 sets of 80, each beginning with its name). Only read, never written.
--   the letters it draws  each a piece of one sheet of letters: the same letter is always the same piece (d3d_dpup, only
--                         while one of the two lists is up; it still comes for a list that's hidden)
-- A page of names is right when every letter of it is always the same piece, and no two letters are. That tells the pages
-- apart, and what each piece is: a book renamed since the game wrote its file is then read from the pieces alone.
local N = { why = 'not opened yet' };
local E = nil;
local ROWS, HEAD = 20, 24;
local LISTS = {
    mcrselec = { files = { 'mcr.ttl', 'mcr_2.ttl' }, size = 344, step = 16, default = 'Book%02d', options = 'mcrselop' },
    mcres20 = { files = {}, size = 1624, step = 80, default = 'Set%03d', options = 'mcresmn' },
};
for i = 0, 9 do LISTS.mcres20.files[i + 1] = 'es' .. i .. '.dat'; end
local CHANGES = { ['Change Name'] = true, Paste = true, Delete = true };   -- (what in a book's or a set's options can change its name)
local dir_of = {};                                                   -- character's id -> their folder (false: not found)
local collect, next_look = true, 0;                                  -- (ten times a second is enough)
local quads, hooked, dead = {}, false, false;                        -- (what the game drew since the last frame; listening; it can't be)
local known, piece_of = {}, {};                                      -- piece -> its letter, letter -> its piece: learned from a page that was right
local last = {};                                                     -- by list: { sig, names, page, seen }

function N.init(env) E = env; end
function N.has(name) return LISTS[name] ~= nil; end

---------------------------------------------------------------------------------------------------- the game's files
local function read(path, size)
    local f = io.open(path, 'rb');
    if not f then return nil; end
    local s = f:read('*a');
    f:close();
    return s and #s == size and s or nil;
end
local function game_folder()                                         -- (where FFXiMain.dll was loaded from)
    local out = nil;
    pcall(function() local g = vana.paths.game; if type(g) == 'string' and g ~= '' then out = g:gsub('[\\/]+$', ''); end end);
    return out;
end
local function folder()
    local id = 0;
    pcall(function() id = tonumber(AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0)) or 0; end);
    if id == 0 then return nil; end
    if dir_of[id] == nil then
        dir_of[id] = false;
        local tries, up = {}, E.root;
        local g = game_folder();
        if g then tries[1] = g; end
        for _ = 1, 5 do                                              -- (else beside the launcher's client: ...\Game\FINAL FANTASY XI)
            up = up and up:match('^(.*)[\\/][^\\/]+$');
            if up then tries[#tries + 1] = up .. E.sep .. 'Game' .. E.sep .. 'FINAL FANTASY XI'; end
        end
        for _, t in ipairs(tries) do
            local d = t .. E.sep .. 'USER' .. E.sep .. string.format('%x', id) .. E.sep;
            if read(d .. 'mcr.ttl', 344) then dir_of[id] = d; break; end
        end
    end
    return dir_of[id] or nil;
end
-- Every page a list can show: { file, stamp, names } (a file that isn't there: the names the game gives)
local function pages_of(L)
    if L.pages and os.clock() - L.pages_at < 3 then return L.pages; end
    local d = folder();
    if not d then return nil; end
    local out = {};
    for n, f in ipairs(L.files) do
        local s, names = read(d .. f, L.size), {};
        for i = 1, ROWS do
            names[i] = s and s:sub(HEAD + (i - 1) * L.step + 1, HEAD + (i - 1) * L.step + 16):match('^[^%z]*') or L.default:format((n - 1) * ROWS + i);
        end
        out[n] = { file = f, stamp = s and s:sub(1, HEAD):gsub('.', function(c) return string.format('%02x', c:byte()); end) or 'none', names = names };
    end
    L.pages, L.pages_at = out, os.clock();
    return out;
end

function N.books()                                                   -- (the 40 macro books' names, as the game last wrote them)
    local P, out = pages_of(LISTS.mcrselec), {};
    for _, p in ipairs(P or {}) do for _, s in ipairs(p.names) do out[#out + 1] = s; end end
    return out;
end
---------------------------------------------------------------------------------------------------- the letters it draws
local function on_draw(e)
    if not collect or e.primitive_type ~= 5 or e.primitive_count ~= 2 or e.vertex_stream_zero_stride ~= 28 or #quads >= 6000 then return; end
    local ffi = require('ffi');
    local v = ffi.cast('float*', e.vertex_stream_zero_data);
    local x0, y0, x1, y1 = math.min(v[0], v[21]), math.min(v[1], v[22]), math.max(v[0], v[21]), math.max(v[1], v[22]);
    if x1 - x0 < 1 or x1 - x0 > 40 or y1 - y0 < 3 or y1 - y0 > 48 then return; end
    local hr, t = require('d3d8').get_device():GetTexture(0);
    if hr ~= 0 or t == nil then return; end
    local p = tonumber(ffi.cast('uint32_t', t));
    t:Release();
    quads[#quads + 1] = { x = x0, y = y0, w = x1 - x0, h = y1 - y0, t = p, g = string.format('%.4f %.4f', math.min(v[5], v[26]), math.min(v[6], v[27])) };
end
local function hook(on)
    if on == hooked or (on and dead) then return; end
    hooked, quads = on, {};
    local ok = pcall(function()
        if on then ashita.events.register('d3d_dpup', 'yui_menunames', on_draw); else ashita.events.unregister('d3d_dpup', 'yui_menunames'); end
    end);
    if on and not ok then hooked, dead = false, true; end
end
-- The rows of a list -> { [row] = { { x, w } ... } } from VanaCore's pictures (where and how wide, not which), the row in use marked
local function drawn_in(w, rows, k)
    local out, marks = {}, {};
    for i, r in pairs(rows) do
        local at = {};
        for _, p in ipairs(w.pictures or {}) do
            local cx, cy = p.x + p.w / 2, p.y + p.h / 2;
            if cx >= r.x and cx <= r.x + r.w and cy >= r.y - 2 * k and cy <= r.y + r.h + 3 * k then
                if p.name:find('keytop', 1, true) then
                    if cy >= r.y and cy < r.y + r.h and p.w <= 20 * k then
                        local again = false;                         -- (a shadow under one isn't another)
                        for _, q in ipairs(at) do if math.abs(q.x - p.x) <= 2.2 * k then again = true; end end
                        if not again then at[#at + 1] = { x = p.x, y = p.y, w = p.w }; end
                    end
                elseif p.w >= r.w * 0.6 and p.h <= 5 * k and cy > r.y + r.h * 0.6 then marks[i] = true; end
            end
        end
        table.sort(at, function(a, b) return a.x < b.x; end);
        out[i] = at;
    end
    return out, marks;
end
-- The rows' pieces, in order -> { [row] = { piece, ... } }; nil: none came
local function pieces_in(rows, drawn, k)
    local sheet, votes = nil, {};                                    -- (the letters' sheet: what's drawn just where the pictures are)
    for _, at in pairs(drawn) do
        for _, p in ipairs(at) do
            for _, q in ipairs(quads) do if math.abs(q.x - p.x) <= 1.6 and math.abs(q.y - p.y) <= 1.6 and math.abs(q.w - p.w) <= 2.5 then votes[q.t] = (votes[q.t] or 0) + 1; end end
        end
    end
    for t, n in pairs(votes) do if not sheet or n > votes[sheet] then sheet = t; end end
    if not sheet then return nil; end
    local out = {};
    for i, r in pairs(rows) do
        local at = {};
        for _, q in ipairs(quads) do
            local cx, cy = q.x + q.w / 2, q.y + q.h / 2;
            if q.t == sheet and cx >= r.x and cx <= r.x + r.w and cy >= r.y and cy < r.y + r.h and q.w <= 20 * k then
                local again = false;
                for _, o in ipairs(at) do if o.g == q.g and math.abs(o.x - q.x) <= 2.2 * k then again = true; end end
                if not again then at[#at + 1] = q; end
            end
        end
        table.sort(at, function(a, b) return a.x < b.x; end);
        local row = {};
        for j, q in ipairs(at) do row[j] = q.g; end
        out[i] = row;
    end
    return out;
end

---------------------------------------------------------------------------------------------------- which names they are
local function bare(s) return (s:gsub('%W', '')); end                -- (what the game has a letter for)
-- Could these names be what those pieces spell? sure: a letter seen in one row alone must be known already
local function spells(names, pieces, sure)
    local to, from, rows_of = {}, {}, {};
    local good = 0;
    for i, row in pairs(pieces) do
        local s = bare(names[i] or '');
        if #s ~= #row then return false; end
        if #s > 0 then good = good + 1; end
        for j, g in ipairs(row) do
            local c = s:sub(j, j);
            if (to[g] or known[g] or c) ~= c or (from[c] or piece_of[c] or g) ~= g then return false; end
            to[g], from[c] = c, g;
            if rows_of[c] == nil then rows_of[c] = i; elseif rows_of[c] ~= i then rows_of[c] = true; end
        end
    end
    if sure then for c, r in pairs(rows_of) do if r ~= true and not piece_of[c] then return false; end end end
    return good >= 3, to;
end
local function letters_of(pieces)                                    -- (every piece known already: read as they are)
    local out = {};
    for i, row in pairs(pieces) do
        local s = {};
        for j, g in ipairs(row) do if not known[g] then return nil; end s[j] = known[g]; end
        out[i] = table.concat(s);
    end
    return out;
end
-- The same from how many letters there are, and how wide each is, alone (no pieces came)
local function fits(names, drawn, full)
    local wide, good = {}, 0;
    for i, at in pairs(drawn) do
        local s = bare(names[i] or '');
        if #s ~= #at then
            if not (full and #at < #s and i > 6) then return false; end
        else
            if #s > 0 then good = good + 1; end
            for j, p in ipairs(at) do
                local c = s:sub(j, j);
                if wide[c] and math.abs(wide[c] - p.w) > 2.5 then return false; end
                wide[c] = wide[c] or p.w;
            end
        end
    end
    return good >= 3;
end
local function old(p) local o = E.cfg().gm_books_old; return type(o) == 'table' and o[p.file] == p.stamp; end
-- The books' names as the game holds them now (its files are only written as you log out, so they can be behind): looked for in the
-- macro controller and what it points to, by the names never changed ("Book07" is where it should be, and 20 of them in a row)
local mem = { at = -99 };
local function names_in(s, L)
    local word = L.default:match('^%a+');
    local from = 1;
    while true do
        local a, b, num = s:find(word .. '(%d+)%z', from);
        if not a then return; end
        local n = tonumber(num);
        local base = a - ((n - 1) % ROWS) * L.step;
        if n >= 1 and L.default:format(n) == word .. num and base >= 1 and base + ROWS * L.step - 1 <= #s then
            local names, good = {}, true;
            for i = 1, ROWS do
                local slot = s:sub(base + (i - 1) * L.step, base + (i - 1) * L.step + 15);
                local nm = slot:match('^[ -~]*');
                if #nm < 16 and slot:byte(#nm + 1) ~= 0 then good = false; break; end
                names[i] = nm;
            end
            if good then mem.pages[math.floor((n - 1) / ROWS) + 1] = names; end
        end
        from = b;
    end
end
local function look(L)
    if mem.pages and os.clock() - mem.at < 1 then return mem.pages; end
    mem.at = os.clock();
    mem.pages = {};
    pcall(function()
        local C = E.hud().C;
        local o = C.mb_obj(C.MB.p_macro);
        if not o or o == 0 then return; end
        local rb = vana.memory.read_bytes;
        if mem.o == o and mem.spots then                             -- (where they were found before)
            for _, a in ipairs(mem.spots) do local s = rb(a, 0x400); if s then names_in(s, L); end end
            if next(mem.pages) then return; end
        end
        if mem.o == o and mem.tried and os.clock() - mem.tried < 20 then return; end
        mem.o, mem.tried, mem.spots = o, os.clock(), {};
        local s = rb(o, 0x2000);
        if not s then return; end
        local function try(a) local n0 = 0; for _ in pairs(mem.pages) do n0 = n0 + 1; end local t = rb(a, 0x400); if t then names_in(t, L); end local n1 = 0; for _ in pairs(mem.pages) do n1 = n1 + 1; end if n1 > n0 then mem.spots[#mem.spots + 1] = a; end end
        for i = 0, 0x1C00, 0x200 do try(o + i); end
        local seen = {};
        for i = 1, #s - 3, 4 do
            local b1, b2, b3, b4 = s:byte(i, i + 3);
            local a = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216;
            if a > 0x10000 and a < 0xFFF00000 and a % 4 == 0 and not seen[a] then seen[a] = true; try(a); end
        end
    end);
    return mem.pages;
end
local function number_now()                                          -- (the help line says which one the cursor is on: "Macro Book (#6)")
    local n, title = nil, nil;
    pcall(function()
        for _, l in ipairs(vana.gameui.window('helpwind').lines or {}) do n = n or tonumber(l.text:match('#%s*(%d+)')); end
        local t = {}; for _, l in ipairs(vana.gameui.window('titlewin').lines or {}) do t[#t + 1] = l.text; end
        title = table.concat(t, ' ');
    end);
    return n, title;
end
-- Never the game's own list: the page the help line says (or that fits best), and a name that doesn't fit is its number until the cursor has been on it
local function rough(L, w, rows, k)
    local drawn, marks = drawn_in(w, rows, k);
    local any = false;
    for _, at in pairs(drawn) do if #at > 0 then any = true; end end
    local book = L == LISTS.mcrselec;
    local n, title = number_now();
    local c = E.cfg();
    if book and n and title and title ~= '' then c.gm_books = type(c.gm_books) == 'table' and c.gm_books or {}; if c.gm_books[n] ~= title then c.gm_books[n] = title; end end
    local list = {};
    local now = book and look(L) or {};
    for q, p in ipairs(pages_of(L) or {}) do list[q] = p.names; end
    for q, p in pairs(now) do list[q] = p; end
    local page, best = book and n and math.floor((n - 1) / ROWS) + 1 or L.page, -1;
    if not page then
        for q, names in pairs(list) do
            local fit = 0;
            for i, at in pairs(drawn) do if #at > 0 and #bare(names[i] or '') == #at then fit = fit + 1; end end
            if fit > best then page, best = q, fit; end
        end
    end
    page = page or 1; L.page = page;
    local out = {};
    for i = 1, ROWS do
        local id = (page - 1) * ROWS + i;
        local nm = list[page] and list[page][i] or nil;
        if nm and not now[page] and any and drawn[i] and #drawn[i] > 0 and #bare(nm) ~= #drawn[i] then nm = nil; end
        if not now[page] and book and type(c.gm_books) == 'table' and c.gm_books[id] then
            local t = c.gm_books[id];
            if not (any and drawn[i] and #drawn[i] > 0 and #bare(t) ~= #drawn[i]) then nm = t; end
        end
        out[i] = nm and nm ~= '' and nm or L.default:format(id);
    end
    return out, marks, nil, 'page ' .. page .. (now[page] and ' from the game itself' or ' as well as it can be told');
end
local function find(L, w, rows, k)
    local drawn, marks = drawn_in(w, rows, k);
    local pieces = hooked and pieces_in(rows, drawn, k) or nil;
    local pages = pages_of(L);
    local got, many = nil, false;
    if pieces then
        for _, p in ipairs(pages or {}) do
            local ok, to = spells(p.names, pieces, old(p));
            if ok then many = many or got ~= nil; got = got or { names = p.names, page = p, to = to }; end
        end
        if got and not many then
            for g, c in pairs(got.to) do known[g], piece_of[c] = c, g; end
            return got.names, marks, got.page, 'letters read, ' .. got.page.file;
        end
        local names = letters_of(pieces);
        if names then return names, marks, nil, 'letters read'; end
        return nil, nil, nil, many and 'several pages fit the letters' or 'no page fits the letters';
    end
    if not pages then return nil, nil, nil, 'the game\'s USER folder was not found'; end
    for _, p in ipairs(pages) do
        if fits(p.names, drawn, #(w.pictures or {}) >= 250) then many = many or got ~= nil; got = got or { names = p.names, page = p }; end
    end
    local c = {};
    for i = 1, ROWS do c[i] = tostring(drawn[i] and #drawn[i] or '-'); end
    local how = ' (no letters came; drawn ' .. table.concat(c, ' ') .. ' of ' .. #(w.pictures or {}) .. ' pictures)';
    if not got or many then return nil, nil, nil, (many and 'several pages fit' or 'no page fits') .. how; end
    if old(got.page) then return nil, nil, nil, got.page.file .. ' is from before a change' .. how; end
    return got.names, marks, got.page, got.page.file .. how;
end

---------------------------------------------------------------------------------------------------- run by gamemenus.lua
-- Every frame, with the lists that are up: listens to the letters only then
function N.listen(up)
    local any = false;
    for name in pairs(LISTS) do if up[name] then any = true; else last[name], LISTS[name].since = nil, nil; end end
    if any and not hooked then collect = true; end
    hook(any);
end
function N.frame_done()
    if not hooked then return; end
    quads = {};
    collect = os.clock() >= next_look;
end
-- One of the lists -> do its rows have their names (changed: they're others than before)
function N.fill(name, w)
    local L, k = LISTS[name], math.max(0.5, tonumber(w.scale) or 1);
    local rows, n = {}, 0;
    for _, r in ipairs(w.rows or {}) do
        if r.id >= 1 and r.id <= ROWS then
            if (r.text or '') ~= '' and not r.ours then N.why = name .. ': they are words already'; return true, false; end
            rows[r.id] = r; n = n + 1;
        end
    end
    if n < 3 then N.why = name .. ': no rows'; return false, false; end
    local told, cnt = {}, 0;                                         -- (VanaCore's True Font: they are drawn as text, in the window's lines)
    for _, l in ipairs(w.lines or {}) do
        local cy = l.y + l.h / 2;
        for i, r in pairs(rows) do if cy >= r.y and cy < r.y + r.h and l.x >= r.x - 4 and l.x < r.x + r.w then told[i] = (told[i] and told[i] .. ' ' or '') .. l.text; cnt = cnt + 1; break; end end
    end
    if cnt >= 3 then
        local _, marks = drawn_in(w, rows, k);
        local changed = false;
        for i, r in pairs(rows) do local t = told[i] or ''; if r.text ~= t or r.mark ~= marks[i] then changed = true; end r.text, r.mark, r.ours = t, marks[i], true; end
        N.why = name .. ': read as text';
        return true, changed;
    end
    local was, now = last[name], os.clock();
    L.since = L.since or now;
    if was and was.w == w and now < next_look then return true, false; end
    if hooked and #quads == 0 and (was and now - was.t < 0.3 or not was and now - L.since < 0.2) then   -- (its letters come with the next frame)
        next_look = 0;
        if not was then return false, false; end
        local changed = false;
        for i, r in pairs(rows) do
            if r.text ~= was.names[i] then changed = true; end
            r.text, r.mark, r.ours = was.names[i], was.marks[i], true;
        end
        return true, changed;
    end
    local names, marks, page, why = find(L, w, rows, k);
    if not names then
        local ok, a, b, c, d = pcall(rough, L, w, rows, k);
        if ok and a then names, marks, page, why = a, b, c, tostring(why) .. '; ' .. d; end
    end
    N.why = name .. ': ' .. tostring(why);
    if not names then
        last[name] = nil;
        for _, r in pairs(rows) do r.text, r.ours, r.mark = '', nil, nil; end
        return false, was ~= nil;
    end
    local changed = false;
    for i, r in pairs(rows) do
        local mark = marks[i] or nil;
        if r.text ~= names[i] or r.mark ~= mark then changed = true; end
        r.text, r.mark, r.ours = names[i], mark, true;
    end
    last[name] = { w = w, names = names, marks = marks, page = page, t = now };
    next_look = now + 0.1;
    return true, changed;
end
-- The options of a book or a set closed on this row: could it have changed a name? (its file isn't right until the game writes it)
function N.closed(options, row)
    if not CHANGES[row or ''] then return; end
    for name, L in pairs(LISTS) do
        local p = L.options == options and last[name] and last[name].page or nil;
        if p then
            local cfg = E.cfg();
            cfg.gm_books_old = type(cfg.gm_books_old) == 'table' and cfg.gm_books_old or {};
            cfg.gm_books_old[p.file] = p.stamp;
        end
    end
end
function N.off() pcall(hook, false); end
return N;
