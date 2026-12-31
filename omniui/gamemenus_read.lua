-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus_read.lua : what one of the game's windows shows (vana.gameui.window's table), as YunaUI draws it. Nothing here
-- draws or changes anything.
--
-- What it gives, places in pixels from the window's corner:
--   rows   { id, text, x, y, w, h, cursor, off, color }: what can be picked
--   lines  { text, x, y, w, h, color }: every other word (the question, a page number; all of a window of text)
--   dots   { x, y }: a window of text's bullets
--   blank  how many rows the player sees that have no words YunaUI can read
--   list   a list of commands, one under the other (not answers side by side: Yes, No)
--   key    its rows' words together: the same words, the same width
local R = {};
local MOST_ROWS = 12;                                                -- (an NPC's question: VanaCore's menu.rows at most)

local function count_of(w) return tonumber(w.count) or 0; end
local function scale_of(w) return tonumber(w.scale) or 1; end
local function overlap_y(a, b) return math.abs(a.y - b.y) < a.h * 0.5; end

-- Its buttons in order. An NPC's question has three of its own however many rows it shows: the rest go on under them
local function buttons(w, asks)
    local out = {};
    for _, r in ipairs(w.rows or {}) do
        if r.id and r.id >= 1 and (r.w or 0) > 8 and (r.h or 0) > 4 then out[#out + 1] = r; end
    end
    table.sort(out, function(a, b) return a.id < b.id; end);
    if asks and #out >= 2 then
        local a, last = out[1], out[#out];
        local pitch = out[2].y - a.y;
        for id = last.id + 1, math.min(count_of(w), MOST_ROWS) do
            if pitch > 4 then out[#out + 1] = { id = id, text = '', x = a.x, y = last.y + (id - last.id) * pitch, w = a.w, h = a.h }; end
        end
    end
    return out;
end
-- The words drawn in a button's place, taken off the window's lines
local function lines_in(w, r, taken, wide)                             -- (wide: an answer longer than its button is its words all the same)
    local out = {};
    for i, l in ipairs(w.lines or {}) do
        local cx, cy = l.x + l.w / 2, l.y + l.h / 2;
        if not taken[i] and (wide or (cx >= r.x and cx <= r.x + r.w)) and cy >= r.y and cy < r.y + r.h then
            taken[i] = true;
            out[#out + 1] = l;
        end
    end
    return out;
end
local function join(parts)                                           -- (a picked row is drawn again over itself, growing: its words once)
    table.sort(parts, function(a, b) return a.x < b.x; end);
    local s, color = {}, nil;
    for i, l in ipairs(parts) do
        if not (i > 1 and parts[i - 1].text == l.text) then s[#s + 1] = l.text; end
        color = color or l.color;
    end
    return table.concat(s, ' '), color;
end
local function row_of(w, r, text, color)
    return { id = r.id, text = text, x = r.x - w.x, y = r.y - w.y, w = r.w, h = r.h, cursor = r.id == w.cursor, off = r.disabled == true, color = r.mark and '#FF5A5A' or color };   -- (mark: the macro book in use)
end
local function line_of(w, l) return { text = l.text, x = l.x - w.x, y = l.y - w.y, w = l.w, h = l.h, color = l.color }; end

local function bullets(w)                                            -- (its small pictures, away from its frame)
    local out, k = {}, scale_of(w);
    for _, p in ipairs(w.pictures or {}) do
        local cx, cy = p.x + p.w / 2 - w.x, p.y + p.h / 2 - w.y;
        if p.w <= 14 * k and p.h <= 14 * k and cx > 8 * k and cx < w.w - 12 * k and cy > 8 * k and cy < w.h - 8 * k and not p.name:find('fon') then
            out[#out + 1] = { x = cx, y = cy };
        end
    end
    return out;
end
local function read_text(w)
    local info = { rows = {}, lines = {}, dots = bullets(w), blank = 0, list = false };
    for _, l in ipairs(w.lines or {}) do if l.text ~= '' then info.lines[#info.lines + 1] = line_of(w, l); end end
    if #info.lines == 0 then info.blank = 1; return info; end
    for _, r in ipairs(buttons(w, false)) do info.rows[#info.rows + 1] = row_of(w, r, ''); end
    return info;
end
local function read_rows(w, group, asks)
    local info = { rows = {}, lines = {}, dots = {}, blank = 0 };
    local src, taken = buttons(w, asks), {};
    local wide = group == 'q';                                       -- (one answer under the other, none side by side)
    for i = 1, #src - 1 do if overlap_y(src[i], src[i + 1]) then wide = false; end end
    for _, r in ipairs(src) do
        local parts = lines_in(w, r, taken, wide);
        local text, color = r.text or '', nil;
        local who = nil;
        if text == '' then
            text, color = join(parts);
            if text ~= '' then who = parts; end                      -- (words the window draws itself, no button's label)
        end
        if text == '' then
            if r.drawn ~= false and r.id <= count_of(w) then info.blank = info.blank + 1; end
        elseif not (w.count and r.id > w.count and #parts == 0) then info.rows[#info.rows + 1] = row_of(w, r, text, color); info.rows[#info.rows].parts = who; end
    end
    for i, l in ipairs(w.lines or {}) do
        local over = false;                                          -- (the picked row's growing copy, reaching past its row: not a line of its own)
        if group ~= 'q' then
            for _, r in ipairs(src) do if l.x < r.x + r.w and r.x < l.x + l.w and l.y < r.y + r.h and r.y < l.y + l.h then over = true; end end
        end
        if not taken[i] and not over and l.text ~= '' then info.lines[#info.lines + 1] = line_of(w, l); end
    end
    info.list = group ~= 'q' or wide;
    info.asks = group == 'q';
    for i = 1, #info.rows - 1 do if overlap_y(info.rows[i], info.rows[i + 1]) then info.list = false; end end
    return info;
end

-- A linkshell's members: each row a name and where they are (and their jobs, which the game draws as pictures) -> info.people
local PLACES = { ssandoria = "South San d'Oria", nsandoria = "North San d'Oria", psandoria = "Port San d'Oria", portsandoria = "Port San d'Oria" };
function R.people(w, info, clean, word)
    if #info.rows == 0 then return false; end
    for _, r in ipairs(info.rows) do if not r.parts then return false; end end
    local found = 0;
    for _, r in ipairs(info.rows) do
        local t = {};
        for i, l in ipairs(r.parts) do local s = clean(l.text or ''):gsub('^%s+', ''):gsub('%s+$', ''); if s ~= '' and not (i > 1 and t[#t] == s) then t[#t + 1] = s; end end
        local name, place = table.concat(t, ' '):match('^(%S+)%s*(.*)$');   -- (a name has no space: what follows is the place)
        place = place or '';
        place = PLACES[place:lower():gsub('%A', '')] or word(place);
        r.name, r.place = name or r.text, place;
        if place ~= '' then found = found + 1; end
        for _, p in ipairs(w.players or {}) do
            local cy = (p.y or 0) + (p.h or 0) / 2 - w.y;
            if cy >= r.y and cy < r.y + r.h and (p.main_job or 0) > 0 then r.jobs = { p.main_job, p.main_job_level or 0, p.sub_job or 0, p.sub_job_level or 0 }; info.jobs = true; end
        end
    end
    if found == 0 and #(w.players or {}) == 0 then return false; end
    info.people = true;
    return true;
end

-- menu: its entry in the list; clean, word: how its words are tidied (yunaui.lua's, the list's)
-- A linkshell's two commands. The game draws a word of theirs as a picture, so nothing in the window says it: they're known by the word that
-- can be read, or by what the help line says of them
local CMDS = { 'Link List', 'Unequip' };
function R.shell_cmds(name, w, title, help)
    local n = #buttons(w, false);
    if (n > 0 and n ~= 2) or count_of(w) > 2 or (n == 0 and count_of(w) ~= 2) or (w.w or 0) > 260 * scale_of(w) then return false; end
    local function is(t) t = tostring(t or ''):lower():gsub('[^%a]', ''); return t:find('^linklist') ~= nil or t == 'unequip'; end
    for _, r in ipairs(w.rows or {}) do if is(r.text) then return true; end end
    for _, l in ipairs(w.lines or {}) do if is(l.text) then return true; end end
    return name == 'link4' or (title == 'Linkshell' and tostring(help or ''):find('linked to this', 1, true) ~= nil);
end
local function read_cmds(w)
    local info = { rows = {}, lines = {}, dots = {}, blank = 0, list = true, cmds = true };
    local src, k = buttons(w, false), scale_of(w);
    for i, t in ipairs(CMDS) do
        local r = src[i] or { id = i, x = w.x + 8 * k, y = w.y + (6 + (i - 1) * 18) * k, w = w.w - 16 * k, h = 18 * k };
        info.rows[i] = row_of(w, r, t); info.rows[i].cursor = (tonumber(w.cursor) or 1) == r.id;
    end
    return info;
end
function R.read(name, w, menu, clean, word)
    local info = menu.cmds and read_cmds(w) or menu.text and read_text(w) or read_rows(w, menu.group, name == 'query' or name == 'gmtell');
    if menu.title == 'LINKSHELL' and not menu.cmds then R.people(w, info, clean, word); end
    local words = {};
    for _, r in ipairs(info.rows) do
        r.text = clean(r.text);
        if menu.group ~= 'q' and not menu.raw then r.text = word(r.text); end
        words[#words + 1] = r.text;
    end
    for _, l in ipairs(info.lines) do l.text = clean(l.text); if info.asks then l.text = l.text:gsub('([%?!:])(%u)', '%1 %2'); end end   -- (the game's line break taken out: "Teleport where?Ru'Aun Gardens")
    if info.asks then for _, l in ipairs(info.lines) do info.said = (info.said or '') .. l.text .. '|'; end info.said = info.said or ''; end
    info.key = table.concat(words, '|') .. (info.said or '');
    return info;
end
-- Is there nothing to show yet? (as a menu opens its words come a moment after its frame)
function R.unreadable(info) return info.blank > 0 and info.blank * 2 >= #info.rows; end
function R.empty(info) return #info.rows == 0 and #info.lines == 0; end

---------------------------------------------------------------------------------------------------- menus not in the list
local ANSWERS = { yes = true, no = true, ok = true, cancel = true, back = true };
local function live_rows(w)
    local out = {};
    for _, r in ipairs(w.rows or {}) do if r.id >= 1 and r.id <= count_of(w) then out[#out + 1] = r; end end
    return out;
end
-- Every row a button with its words, and no picture in it but its buttons and its frame
local function is_commands(w, rows)
    local k = scale_of(w);
    if not w.drawn or #rows < 2 or #rows ~= w.count or w.w > 260 * k then return false; end
    for _, r in ipairs(rows) do if (r.text or '') == '' then return false; end end
    for _, p in ipairs(w.pictures or {}) do
        local cx, cy = p.x + p.w / 2 - w.x, p.y + p.h / 2 - w.y;
        local edge = cx < 26 * k or cx > w.w - 26 * k or cy < 26 * k or cy > w.h - 26 * k or p.w > w.w * 0.8;
        if not edge and not p.name:find('^menu%s+button') and not p.name:find('^menu%s+keytop') and not p.name:find('fon') then return false; end
    end
    return true;
end
-- Yes / No and nothing else: Log Out's, Shut Down's, a sort's
local function is_yes_no(rows)
    local yes = false;
    for _, r in ipairs(rows) do
        local t = (r.text or ''):lower():gsub('[^%a]', '');
        if not ANSWERS[t] then return false; end
        yes = yes or t == 'yes';
    end
    return yes and #rows >= 2 and #rows <= 4;
end
-- One YunaUI can draw though nobody listed it?
function R.drawable(w)
    local rows = live_rows(w);
    return is_commands(w, rows) or is_yes_no(rows);
end

---------------------------------------------------------------------------------------------------- Edit Mode's pretend menu
-- sample: the list's; ref: { x, y, w, h, scale } where the game last had this group's own (nil: about where it puts it)
function R.pretend(sample, ref, W, H)
    ref = type(ref) == 'table' and ref or nil;
    local right, asks = sample.group == 'm', sample.group == 'q';
    local s = ref and tonumber(ref[5]) or math.max(1, H / 1080);
    local pitch = 18 * s;
    local w, h = ref and ref[3] or (asks and 366 or 112) * s, 12 * s + #sample.rows * pitch;
    local x, y;
    if ref then x, y = ref[1], right and ref[2] or ref[2] + ref[4] - h;
    else x, y = right and W - w - 16 * s or 16 * s, right and 48 * s or H - h - 150 * s; end
    local info = { rows = {}, lines = {}, dots = {}, blank = 0, list = not asks, key = table.concat(sample.rows, '|', asks and 2 or 1) };
    for i, t in ipairs(sample.rows) do
        local ry = 6 * s + (i - 1) * pitch;
        if asks and i == 1 then info.lines[1] = { text = t, x = 14 * s, y = ry, w = 10, h = pitch };
        else info.rows[#info.rows + 1] = { id = i, text = t, x = 8 * s, y = ry, w = w - 16 * s, h = pitch, cursor = i == 2 }; end
    end
    return { name = 'sample', x = x, y = y, w = w, h = h, scale = s, info = info };
end
return R;
