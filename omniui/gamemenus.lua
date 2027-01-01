-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- gamemenus.lua : the game's menus drawn by YunaUI (GENERAL > GAME MENUS): what NPCs, home points and teleports ask, the main
-- menu, the Action Menu and the menus they open. The game's window isn't drawn and YunaUI draws its own in its place, from
-- what the game's holds (vana.gameui.watch). The game still runs the menu: the keys and the pad work as always, and a click
-- is handed to it (vana.gameui.press).
--
-- This file says which menus are up and shown. Its parts:
--   gamemenus_list.lua   the menus, and what they're called
--   gamemenus_read.lua   what one of the game's windows shows
--   gamemenus_draw.lua   one menu, drawn, and the mouse on it
--   gamemenus_over.lua   the lists with pictures (abilities, spells, items), drawn over the game's
--   gamemenus_keep.lua   puts the lines that load all this back in yunaui.lua after a YunaUI update
--   gamemenus_names.lua  the macro books' and equipment sets' names, which the game draws as pictures
--   gamemenus_use.lua    which abilities and spells can't be used now (those lists show them grey)
-- (windowskin.lua recolours the game's other windows: bags, shops, equipment.)
--
-- A menu is only hidden while YunaUI is really drawing: M.guard, run first every frame, gives them all back otherwise.
local M = {
    BUILD = 'menus 19',
    why = nil,                                                       -- why it isn't working (for the panel and /yui menus info)
    calm = 0.4,                                                      -- seconds with no menu before the game's windows go on top again
    linger = 0.12,                                                   -- how long a menu that closed stays while nothing takes its place
    patience = 1,                                                    -- how long a menu may have no words before it's given back
    dead = 0.25,                                                     -- not drawn for this long: the game's own menus back
};
local E, List, Read, Draw, Over, Names = nil, nil, nil, nil, nil, nil;
local over, over_order, over_bad = {}, {}, nil;                      -- (the lists drawn over the game's: by name; in the order found; why not)
local kept, laid = {}, {};                                            -- (each list as it was last drawn; since when another window lies on it)
local blocked, blocked_at = {}, -9;                                  -- (those another window of the game's lies on)
local up, ready, blank, ghost, refused = {}, {}, {}, {}, {};         -- by menu: the window as it stands; drawn at least once; wordless since; (by group) the one that
                                                                     --  just closed; given back to the game
local watch_id, hidden, drawn_at, busy_at, ask = nil, false, -9, -9, nil;
local unnamed, lent = {}, {};                                        -- (Macros' lists: their names not known since; the game's own shown meanwhile)
local tucked, people_at = {}, {};                                     -- (lists put away under a linkshell's window; how far down its members we were)
local bar_hidden, typing, menus_clear, top = false, false, true, nil;

local function api()
    local v = rawget(_G, 'vana');
    local g = type(v) == 'table' and v.gameui or nil;
    if type(g) == 'table' and g.hide and g.show and g.watch and g.window and g.press then return g; end
    return nil;
end

---------------------------------------------------------------------------------------------------- the game's own windows
-- The game's windows laid over YunaUI's where they meet (menus.ontop): off while a menu of ours is up, or the typing bar is
-- hidden and open. VanaCore copies a hidden window's place too, with nothing drawn in it, and lays that over YunaUI's own.
local function sync_top()
    local on = menus_clear and not typing;
    if top == on then return; end
    top = on;
    pcall(function() vana.ui.game_on_top(on and E.want_top() or false); end);
end
function M.reset_top() top = nil; end                                -- (yunaui.lua set it itself: ours again at the next frame)
local function untuck(name)                                          -- (a list put away: shown again)
    if tucked[name] then tucked[name] = nil; pcall(api().show, name); local w = up[name]; if w then w.over = nil; end end
end
local function hide_all(on)
    if not on and api() then for name in pairs(tucked) do untuck(name); end end
    local g = api();
    if hidden == on or not g then return; end
    hidden = on;
    lent = {};
    for _, name in ipairs(List.order) do if List.menus[name] then pcall(on and g.hide or g.show, name); end end
    if not on then menus_clear = true; sync_top(); end
end
-- CHAT > Show what you type: the game's typing bar isn't drawn while YunaUI's chat shows the line (it lay over the chat)
function M.input(want, open)
    local g = api();
    if not g or not E then return; end
    want = want and true or false;
    if want ~= bar_hidden then bar_hidden = want; pcall(want and g.hide or g.show, 'inline'); end
    open = want and open and true or false;
    if open ~= typing then typing = open; sync_top(); end
end

---------------------------------------------------------------------------------------------------- which menus are up
local function heard(e)
    local name = e.name;
    if e.what ~= 'close' then up[name] = e.window; return; end
    untuck(name); people_at[name] = nil;
    local menu = List.menus[name];
    if menu and up[name] and ready[name] then ghost[menu.group] = { name = name, w = up[name], t = os.clock() }; end   -- (the one that takes its place comes a few frames later)
    if (name == 'mcrselop' or name == 'mcresmn') and up[name] and Names then   -- (a macro book's options, an equipment set's)
        local on = nil;
        for _, r in ipairs(up[name].rows or {}) do if r.id == up[name].cursor then on = r.text; end end
        if on then Names.closed(name, List.word(on)); end
    end
    up[name], ready[name], blank[name], unnamed[name] = nil, nil, nil, nil;
    if lent[name] then lent[name] = nil; if hidden then pcall(api().hide, name); end end
end
local function rewatch()
    local g = api();
    if watch_id then pcall(g.unwatch, watch_id); end
    local names = {};
    for _, n in ipairs(List.order) do names[#names + 1] = n; end
    for _, n in ipairs(over_order) do if not List.menus[n] then names[#names + 1] = n; end end
    local ok, id = pcall(g.watch, names, heard);
    watch_id = ok and id or nil;
    return ok, id;
end
local function give_back(name)                                       -- (a menu YunaUI can't show whole: the game's own, from now on)
    List.menus[name], up[name], refused[name] = nil, nil, true;
    pcall(api().show, name);
end
-- A menu nobody listed that YunaUI can draw: one of its own from now on
local function adopt(name, w)
    if List.menus[name] or refused[name] or not name:match('^[%w_]+$') or not Read.drawable(w) then return; end
    local W = E.screen();
    List.add(name, { group = (w.x + w.w / 2 > W * 0.6) and 'm' or 'q', deep = true });   -- (at the right: with the main menu; over the chat: with the NPCs' questions)
    rewatch();
    if hidden then pcall(api().hide, name); end
end
-- A linkshell's Link List and Unequip, whatever the game calls that window: known by what is in it, and by name from then on
local function adopt_cmds(name, w)
    local menu = List.menus[name];
    if (menu and menu.cmds) or (menu and menu.title ~= 'LINKSHELL') or not w or w.closing or List.typed(name) or not name:match('^[%w_]+$') then return; end
    local function words(n) local o, t = api().window(n), {}; for _, l in ipairs(o and o.lines or {}) do t[#t + 1] = E.clean(l.text or ''); end return table.concat(t, ' '); end
    if not Read.shell_cmds(name, w, words('titlewin'), words('helpwind')) then return; end
    refused[name], blank[name] = nil, nil;
    if not menu then List.add(name, { group = 'm', title = 'LINKSHELL', deep = true }); rewatch(); end
    List.menus[name].cmds = true;
    w.info, up[name] = nil, w;
    if hidden then pcall(api().hide, name); end
end
-- As a window opens its words can come after its frame, and nothing tells when: read again until they're there
local again = {};
local function look_again(name, w)
    local now = os.clock();
    if again[name] and now - again[name] < 0.08 and now >= again[name] then return; end
    again[name] = now;
    local n = api().window(name);
    if n and not n.closing and up[name] == w then n.shell, n.info, n.over = w.shell, nil, nil; up[name] = n; end
end
-- For yunaui-menus.txt: the colours a window's words, buttons and pictures have had since it was first seen (what the game greys)
local seen, seen_order = {}, {};
local function remember(name, w)
    local s = seen[name];
    if not s then
        if #seen_order >= 12 then return; end
        s = { n = 0 }; seen[name] = s; seen_order[#seen_order + 1] = name;
    end
    local function note(t) if s.n < 160 and not s[t] then s.n = s.n + 1; s[t] = true; s[s.n] = t; end end
    for _, l in ipairs(w.lines or {}) do note(('"%s" %s'):format(tostring(l.text), tostring(l.color))); end
    for _, r in ipairs(w.rows or {}) do note(('button %s state %s at %d,%d %dx%d'):format(tostring(r.id), tostring(r.state), r.x - w.x, r.y - w.y, r.w, r.h)); end
    for _, p in ipairs(w.pictures or {}) do note(('picture "%s" %s at %d,%d %dx%d'):format(tostring(p.name), tostring(p.color), p.x - w.x, p.y - w.y, p.w, p.h)); end
end
local function note_rows(name, info)                                 -- (and how bright its rows' words were)
    local s = seen[name];
    for _, r in ipairs(info.rows or {}) do
        if s and r.bright then
            local t = ('"%s" brightness %.2f'):format(tostring(r.name.text), r.bright);
            if not s[t] and s.n < 240 then s.n = s.n + 1; s[t] = true; s[s.n] = t; end
        end
    end
end
-- A list with pictures (abilities, spells, items): drawn over from now on
local function overs_on() return Over ~= nil and over_bad == nil and E.cfg().game_windows ~= false; end
local function adopt_over(name, w)
    if over[name] or List.menus[name] or List.typed(name) or not overs_on() or not name:match('^[%w_]+$') or not Over.read(w) then return; end
    over[name] = true;
    over_order[#over_order + 1] = name;
    rewatch();
    up[name] = w;
end
-- The menu the keys go to: its name and its window
local function focus()
    local ok, _, _, name = pcall(E.menu_ptrs);
    name = ok and type(name) == 'string' and name:gsub('^menu%s+', ''):gsub('%s+$', '') or '';
    if name == '' or List.HUD[name] then return nil; end
    local w = api().window(name);
    if not w or w.closing then return nil; end
    adopt_cmds(name, w);
    adopt(name, w);
    adopt_over(name, w);
    if not List.menus[name] and not over[name] and not List.typed(name) and w.drawn and not w.noted then w.noted = true; pcall(remember, name, w); end
    return name, w;
end
local function meet(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h; end
-- Does this menu step aside for the one with the keys? (it opened over it, and it's there to be seen)
local function covered(name, w, fname, fw)
    if not fw or fname == name or (List.menus[fname] and not ready[fname]) then return false; end
    return meet((List.menus[fname] or not w.box) and w or w.box, fw);
end
-- How many choices an NPC's question has in all (it scrolls): the menu's own count, read as VanaCore reads it
local function total_of(name)
    if name ~= 'query' and name ~= 'gmtell' then return nil; end
    local n = nil;
    pcall(function()
        local obj, _, focused = E.menu_ptrs();
        if not obj or not (focused:find('query', 1, true) or focused:find('gmtell', 1, true)) or not E.readable(obj + 0xC) then return; end
        local rd = ashita.memory.read_uint32;
        local own = rd(obj + 0xC);
        if not E.readable(own, 0x28) or rd(own + 8) ~= obj then return; end
        local t = rd(own + 0x24);
        if t and t > 0 and t < 1000 then n = t; end
    end);
    return n;
end

---------------------------------------------------------------------------------------------------- showing them
-- One menu -> was it drawn. opt: main (its group's first), closing (it's gone: no mouse), sample (Edit Mode's pretend one)
local function show(name, w, opt)
    local menu = List.menus[name];
    if Names.has(name) and not opt.sample and not opt.closing then   -- (names drawn as pictures: read again every frame)
        local ok, has, changed = pcall(Names.fill, name, w);
        if not ok then E.err('gamemenus_names', has); has = false; end
        if changed then w.info = nil; end
        if not has then                                              -- (not known: the game's own shows meanwhile, still followed)
            unnamed[name] = unnamed[name] or os.clock();
            if os.clock() - unnamed[name] > 0.25 and not lent[name] then lent[name] = true; pcall(api().show, name); end
            ready[name] = nil;
            return false;
        end
        unnamed[name] = nil;
        if lent[name] then lent[name] = nil; if hidden then pcall(api().hide, name); end end
    end
    if w.info == nil then w.info = Read.read(name, w, menu, E.clean, List.word); end   -- (once each time the game's changes)
    local info = w.info;
    if menu.deep and Read.unreadable(info) then
        blank[name] = blank[name] or os.clock();
        if os.clock() - blank[name] > M.patience then give_back(name); else look_again(name, w); end
        return false;
    end
    blank[name] = nil;
    if Read.empty(info) then if menu.deep then look_again(name, w); end return false; end
    local title, total, at = menu.title, nil, nil;
    if info.cmds then w.shell = opt.shell or w.shell; title = w.shell or title; end   -- (whose: Link List, Unequip)
    if info.people then                                              -- (a linkshell's members: its own name over them, and how many there are in all)
        w.shell = opt.shell or w.shell;                              -- (kept as it closes)
        title = w.shell or title;
        if w.focused and Over then local t, page, first = Over.scroll(#info.rows); if t then people_at[name] = { t, page, first }; end end
        at = people_at[name];
        total = at and at[1] or nil;
    end
    local drawn, what, row, times = Draw.menu({ name = name, w = w, info = info, group = menu.group, title = title, main = opt.main, scroll = at,
        live = not opt.sample and not opt.closing and not w.closing and not E.editing(), total = total or not opt.sample and total_of(name) or nil });
    if what and ask and ask.name == name and ask.what == what and not ask.row and not row then ask.n, ask.t = math.min(40, ask.n + (times or 1)), os.clock();   -- (the wheel turned on: further)
    elseif what then ask = { name = name, row = row, what = what, t = os.clock(), n = times or 1 }; end
    return drawn;
end
-- What the mouse asked, handed to the game: only to the menu the keys go to, tried again while it isn't taking keys
local function answer()
    if not ask then return; end
    local w = os.clock() - ask.t <= 0.4 and api().window(ask.name) or nil;
    if not w or w.closing or not w.focused then ask = nil; return; end
    local ok, done = pcall(api().press, ask.name, ask.row, ask.what);
    if not ok then ask = nil;
    elseif done then ask.n = ask.n - 1; ask.t = os.clock(); if ask.n < 1 then ask = nil; end end   -- (a page: that many steps, one after the other)
end

-- Is another window of the game's lying on this one? (YunaUI's would hide it: the game's own list shows meanwhile)
local function under(name, w)
    local found, k = false, 4 * (tonumber(w.scale) or 1);
    local box = { x = w.x + k, y = w.y + k, w = w.w - 2 * k, h = w.h - 2 * k };
    for _, n in ipairs(api().windows() or {}) do
        if n == name then found = true;
        elseif not List.HUD[n] then
            local o = api().window(n);
            if o and not o.closing and not o.hidden and n ~= 'iteminfo' and not n:find('^item[%dx]') and (found or o.focused) and meet(box, o) then return true; end   -- (hidden, or OmniUI's own card instead: it covers nothing)
        end
    end
    return false;
end
local function show_overs()                                          -- (-> was one drawn)
    if #over_order == 0 or not overs_on() or E.editing() then return false; end
    local now, any = os.clock(), false;
    local look = now - blocked_at >= 0.1;
    if look then blocked_at = now; end
    for _, name in ipairs(over_order) do
        local w = up[name];
        if w and not List.menus[name] and M.shell_over(name, w) then   -- (the pearls' list under its own shell's window: put away, not left showing through)
            if not tucked[name] then tucked[name] = true; pcall(api().hide, name); end
        elseif tucked[name] then untuck(name); end
        if not w then blocked[name] = nil;
        elseif tucked[name] then blocked[name] = nil;
        elseif not List.menus[name] then
            if look or blocked[name] == nil then
                local on = under(name, w);
                laid[name] = on and (laid[name] or now) or nil;
                blocked[name] = on and (not kept[name] or now - laid[name] > 0.3);   -- (a box that only passes by, as gear is put on, doesn't make it blink)
            end
            if (name == 'magic' or name == 'ability' or name == 'mount') and not w.closing then pcall(function() E.hud().hud.list_seen(w); end); end
            if w.over == nil then w.over = Over.read(w) or false; pcall(remember, name, w); end
            if w.over == false and not w.closing then look_again(name, w); end
            local ow, info = w, w.over;
            local q = kept[name];
            if info then kept[name] = { w = w, info = info, t = now };
            elseif q and now - q.t < 0.4 and math.abs(q.w.x - w.x) < 3 and math.abs(q.w.y - w.y) < 3 then ow, info = q.w, q.info; end   -- (being filled again: as it was, a moment more)
            if info and not blocked[name] then
                local ok, r = pcall(Over.draw, name, ow, info);
                if not ok then over_bad = tostring(r); E.err('gamemenus_over', r); return any; end
                any = any or r;
                pcall(note_rows, name, info);
            end
        end
    end
    return any;
end
-- The linkshell's windows come one on another: the small one with its name, then its members. Only the last is drawn, with the name
local function shells()
    local list, name, where, cmds = nil, nil, nil, nil;
    for _, n in ipairs(List.order) do
        local menu, w = List.menus[n], up[n];
        if menu and menu.title == 'LINKSHELL' and w and not w.closing then
            if w.info == nil then w.info = Read.read(n, w, menu, E.clean, List.word); end
            if w.info.people then list = n;
            elseif w.info.cmds then cmds = n;
            elseif #w.info.rows == 0 then
                for _, l in ipairs(w.info.lines) do if l.text:find('%w') and l.text ~= 'Linkshell' then name, where = l.text, n; break; end end
            end
        end
    end
    return list, name, where, cmds;
end
function M.shell_over(which, w)                                      -- (is one of them open over this list? Ours can be taller than the game's: also where ours stands)
    local ok, _, _, now = pcall(E.menu_ptrs);
    now = ok and type(now) == 'string' and now:gsub('^menu%s+', ''):gsub('%s+$', '') or '';
    if now == which then return false; end                           -- (the keys are on the list itself)
    if List.menus[now] and List.menus[now].title == 'LINKSHELL' then return true; end
    for _, n in ipairs(List.order) do
        local menu, o = List.menus[n], up[n];
        if menu and menu.title == 'LINKSHELL' and o and not o.closing and ready[n] and (meet(w, o) or (o.box and meet(w, o.box))) then return true; end
    end
    return false;
end
local function show_open(shown)                                      -- (-> false: one couldn't be drawn)
    local cfg = E.cfg();
    local fname, fw = focus();
    local members, shell, small, cmds = shells();
    for _, name in ipairs(List.order) do
        local menu, w = List.menus[name], up[name];
        if menu and w and not covered(name, w, fname, fw) and not (name == small and (members or cmds)) then   -- (its name is on the one that opened from it)
            local ok, r = pcall(show, name, w, { main = not shown[menu.group], shell = (name == members or name == cmds) and shell or nil });
            if not ok then return false, r; end
            if r then
                shown[menu.group], ready[name] = true, true;
                if menu.group ~= 't' then cfg['gm_' .. menu.group .. '_ref'] = { w.x, w.y, w.w, w.h, w.scale }; end
            end
        end
    end
    return true;
end
local function show_closed(shown)                                    -- (nothing in its place yet: the one that just closed, a moment more)
    local any = false;
    for group, g in pairs(ghost) do
        if shown[group] or os.clock() - g.t > M.linger or not List.menus[g.name] then ghost[group] = nil;
        else
            local ok, r = pcall(show, g.name, g.w, { main = true, closing = true });
            any = any or (ok and r);
        end
    end
    return any;
end
local function show_samples(shown)
    local W, H = E.screen();
    for _, s in ipairs(List.SAMPLE) do
        if not shown[s.group] then pcall(show, s.as, Read.pretend(s, E.cfg()['gm_' .. s.group .. '_ref'], W, H), { main = true, sample = true }); end
    end
end

---------------------------------------------------------------------------------------------------- run by yunaui.lua
local PARTS = { 'gamemenus_list', 'gamemenus_read', 'gamemenus_draw', 'gamemenus_over', 'gamemenus_use', 'gamemenus_names' };
function M.init(env)
    if not api() then M.why = 'This VanaCore is too old for it: update it with the launcher.'; return; end
    local sep, got = env.root:find('\\', 1, true) and '\\' or '/', {};
    for i, part in ipairs(PARTS) do
        local ok, r = pcall(dofile, env.root .. sep .. part .. '.lua');
        if not ok or type(r) ~= 'table' then M.why = part .. '.lua is missing from the omniui folder, or broken: ' .. tostring(r); return; end
        got[i] = r;
    end
    E, List, Read, Draw, Over = env, got[1], got[2], got[3], got[4];
    E.sep = sep;
    Draw.init(E);
    got[5].init(E);
    M.cant = function(name) return got[5].cant('', name); end;
    M.scroll = got[5].scroll;
    Names = got[6];
    Names.init(E);
    Over.init(E, Draw, got[5]);
    local ok, id = rewatch();
    if not ok then M.why = 'VanaCore could not read the menus: ' .. tostring(id); end
end
function M.box(name) local w = up[name]; return w and w.box or nil; end   -- (where a menu of ours is drawn)
-- The lists with pictures (weapon skills, magic, items) that are open: does one lie over this place? They come first: the chat and the
-- other pieces under one aren't drawn meanwhile (and a moment longer, so nothing blinks between one list and the next)
local lain = {};
local pages, pages_at = {}, -9;                                      -- (the game's settings pages, and any other big window of its own with the keys)
function M.over(x, y, w, h)
    if not M.on() or E.editing() then return false; end
    local now = os.clock();
    if now - pages_at > 0.1 or now < pages_at then
        pages, pages_at = {}, now;
        pcall(function()
            for _, n in ipairs(api().windows() or {}) do
                if not List.HUD[n] and not List.menus[n] and not over[n] then
                    local o = api().window(n);
                    local s = o and tonumber(o.scale) or 1;
                    if o and not o.closing and not o.hidden and (n:find('^conf') or n:find('^cfilter') or n:find('^fxfilter') or n:find('^textcol') or (o.focused and #(o.rows or {}) > 0 and o.w >= 200 * s and o.h >= 180 * s)) then
                        pages[#pages + 1] = { o.x, o.y, o.w, o.h };
                    end
                end
            end
        end);
    end
    for _, o in ipairs(pages) do if x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + h then return true; end end
    for _, n in ipairs(over_order) do
        local o = up[n];
        if o and not List.menus[n] and not o.closing and overs_on() then lain[n] = { o.x, o.y, o.w, o.h, now }; end
    end
    for n, o in pairs(lain) do
        if now - o[5] > 0.15 or now < o[5] then lain[n] = nil;
        elseif x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + h then return true; end
    end
    return false;
end
-- VanaCore leaves a window's picture out only when it draws the game itself (DirectX 12 or 11). On the game's own DirectX 8, or 9, the
-- window stays on the screen however often it is hidden: its menu and ours showed at once. The game's own are used there
local can, can_at = true, -9;
function M.can()
    local now = os.clock();
    if now - can_at > 2 or now < can_at then
        can_at = now;
        local ok, i = pcall(function() return vana.graphics.info(); end);
        can = not (ok and type(i) == 'table' and i.active == false);
    end
    return can;
end
local seen_at = -9;
local function keep_hidden()                                         -- (one that is up and no longer hidden: hidden again)
    local now = os.clock();
    if now - seen_at < 0.3 and now >= seen_at then return; end
    seen_at = now;
    for name in pairs(up) do
        if List.menus[name] and not lent[name] then
            local ok, w = pcall(api().window, name);
            if ok and w and w.hidden == false and not w.closing then pcall(api().hide, name); end
        end
    end
end
function M.on() return watch_id ~= nil and E.cfg().game_menus ~= false and M.can(); end
function M.guard(now)                                                -- (first thing every frame)
    if hidden and (not M.on() or now - drawn_at > M.dead) then hide_all(false); end
end
function M.draw()                                                    -- (every frame, where YunaUI draws even while an NPC's event runs)
    if not M.on() then if Names then Names.off(); Over.listen(false); end return; end
    drawn_at = os.clock();
    hide_all(true);
    keep_hidden();
    local shown = {};
    Names.listen(up);
    local ok, err = show_open(shown);
    Names.frame_done();
    if not ok then
        E.err('gamemenus', err);
        M.why = 'OmniUI could not draw a menu: the game\'s own are shown (see /omni menus info).';
        M.off();
        return;
    end
    local any = next(shown) ~= nil;
    if show_closed(shown) then any = true; end
    local lists = false;
    for _, n in ipairs(over_order) do if up[n] and not List.menus[n] then lists = true; end end
    Over.listen(lists and overs_on());
    if show_overs() or (lists and overs_on()) then any = true; end   -- (never the game's laid over ours between two draws of a list)
    Over.frame_done();
    if E.editing() then
        show_samples(shown);
        any = true;
    end
    if any then busy_at = drawn_at; end
    menus_clear = not any and drawn_at - busy_at >= M.calm;          -- (not switched back and forth between one menu and the next)
    sync_top();
    answer();
end
function M.off()
    if not E then return; end
    if Names then Names.off(); end
    if Over then pcall(Over.listen, false); end
    pcall(M.dump);                                                   -- (yunaui-menus.txt: how it all stood, for finding what went wrong)
    hide_all(false);
    M.input(false, false);
    if watch_id then pcall(api().unwatch, watch_id); watch_id = nil; end
    up = {};
end

-- /yui menus info: every window the game has up, as VanaCore reads it, into yunaui-menus.txt - to see why one looks wrong,
-- or to draw one that's still the game's
-- A YunaUI update has just put its own yunaui.lua in: the lines that load all this back into it, before it reloads
function M.keep()
    local ok, k = pcall(dofile, E.root .. E.sep .. 'gamemenus_keep.lua');
    local done, why = false, tostring(k);
    if ok and type(k) == 'table' then
        local okr, r, w = pcall(k.run, E.root .. E.sep .. 'omniui.lua');
        done, why = okr and r == true, tostring(okr and w or r);
    end
    if not done then E.err('gamemenus_keep', why); end
    return done, why;
end
function M.dump()
    local g = api();
    if not g or not E then return M.why or 'VanaCore cannot read the menus.'; end
    local gone, out = {}, {};
    local function add(...) out[#out + 1] = string.format(...); end
    for name in pairs(refused) do gone[#gone + 1] = name; end
    add('build %s in %s\ndrawn by OmniUI: %s%s', M.BUILD, E.root, tostring(M.on()), M.why and (' (' .. M.why .. ')') or '');
    add('given back to the game: %s', table.concat(gone, ' '));
    add('drawn over: %s%s', table.concat(over_order, ' '), over_bad and (' (stopped: ' .. over_bad .. ')') or '');
    add('macro lists: %s', Names and Names.why or '-');
    if E.skin then out[#out + 1] = E.skin(); end
    pcall(function() local i = vana.graphics.info(); add('graphics: %s picked, %s running, can hide windows: %s', tostring(i.renderer), tostring(i.running), tostring(i.active)); end);
    pcall(function() for _, q in ipairs(E.hud().hud.told()) do add('said (kind %d, %.1f s ago): %s', q.mode, os.clock() - q.t, q.s); end end);   -- (to see why something a page says didn't show)
    pcall(function() add('OmniUI %s', tostring(addon and addon.version)); for _, q in ipairs(E.hud().hud.vsaid()) do add('regime (%.0f s ago) %s', os.clock() - q.t, q.s); end end);
    local names = g.windows();
    for _, n in ipairs(names) do
        local w = not List.typed(n) and g.window(n) or nil;            -- (never what you type)
        if w then
            add('\n[%s] %s,%s %sx%s scale %s cursor %s count %s focused %s hidden %s drawn %s', n, w.x, w.y, w.w, w.h, w.scale, w.cursor, w.count, tostring(w.focused), tostring(w.hidden), tostring(w.drawn));
            for _, r in ipairs(w.rows) do add('  row %s "%s" %s,%s %sx%s state %s drawn %s', r.id, r.text, r.x, r.y, r.w, r.h, tostring(r.state), tostring(r.drawn)); end
            for _, l in ipairs(w.lines) do add('  line "%s" %s,%s %sx%s %s', l.text, l.x, l.y, l.w, l.h, tostring(l.color)); end
            for _, p in ipairs(w.pictures) do add('  picture "%s" %s,%s %sx%s', p.name, p.x, p.y, p.w, p.h); end
        end
    end
    for _, n in ipairs(seen_order) do
        add('\n(seen) [%s]', n);
        for _, t in ipairs(seen[n]) do add('  %s', t); end
    end
    local f = io.open(E.root .. E.sep .. 'omniui-menus.txt', 'w');
    if not f then return 'Could not write omniui-menus.txt.'; end
    f:write(table.concat(out, '\n') .. '\n'); f:close();
    return 'Windows up: ' .. table.concat(names, ', ') .. '. Details saved in omniui-menus.txt, in the OmniUI folder.';
end
function M.books() return Names and Names.books() or nil; end           -- (the macro books' names, for Edit buttons)
return M;
