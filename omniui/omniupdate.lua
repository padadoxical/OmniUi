-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- YunaUI - Copyright (C) 2026 Yunas - https://github.com/YunasXI/yunaui
-- License: GPL-3.0 with the YunaUI attribution term (GPL-3.0 section 7(b)); see LICENSE and NOTICE.
-- omniupdate.lua : new versions, from inside the game (made from YunaUI's own updater). It asks GitHub's release page for the newest
-- one, shows what is new, and only when the player presses Install downloads the files that changed since theirs, checks them, keeps
-- the old ones (to go back), swaps them in and reloads. Nothing is sent but the request itself. Settings and layouts aren't touched.
local U = {
    REPO = 'padadoxical/OmniUi', IN = 'omniui/',                    -- (the addon's folder inside the repository)
    state = 'idle',                                                  -- idle / checking / offer / listing / downloading / applying / done / failed / manual
    offer = nil,                                                     -- { tag = '1.2.3', notes = { 'line', ... } }
    done = 0, total = 0,
    why = nil,                                                       -- (failed / manual: what to tell the player)
};
local HDR = { ['User-Agent'] = 'OmniUI-updater', ['Accept'] = 'application/vnd.github+json' };
local E = nil;                                                       -- (what yunaui.lua gives: cfg, save, msg, version, root)

local function JT(fmt, ...)                                          -- [JP] format after translation, so joined messages read naturally
    local t = fmt;
    pcall(function()
        local J = rawget(_G, 'JP');
        if type(J) == 'table' and type(J.t) == 'function' then t = J.t(fmt); end
    end);
    if select('#', ...) > 0 then
        local ok, r = pcall(string.format, t, ...);
        if ok then return r; end
        return string.format(fmt, ...);
    end
    return t;
end

local function ver(s)                                                -- '1.2.3' -> 1, 2, 3 (nil when it isn't one)
    local a, b, c = tostring(s or ''):match('^v?(%d+)%.(%d+)%.(%d+)%-?%a*$');
    if not a then return nil; end
    return tonumber(a), tonumber(b), tonumber(c);
end
function U.newer(a, b)                                               -- is version a newer than b?
    local a1, a2, a3 = ver(a);
    local b1, b2, b3 = ver(b);
    if not a1 or not b1 then return false; end
    if a1 ~= b1 then return a1 > b1; end
    if a2 ~= b2 then return a2 > b2; end
    return a3 > b3;
end
local function enc(path)                                             -- a repository path as a URL's
    return (path:gsub('[^%w%._~%-/]', function(ch) return string.format('%%%02X', ch:byte()); end));
end
local function win(path) return (path:gsub('/', '\\')); end
local function dir_of(path) return path:match('^(.*)[\\/][^\\/]+$'); end
local function read_all(path)
    local f = io.open(path, 'rb');
    if not f then return nil; end
    local s = f:read('*a');
    f:close();
    return s;
end
local function write_all(path, data)
    local d = dir_of(path);
    if d and not vana.fs.is_dir(d) then vana.fs.create_dir(d); end
    local ok, why = vana.fs.write(path, data);                       -- (whole or not at all)
    if ok then return true; end
    return nil, why;
end
local function notes_of(body)                                        -- (the release's own list of what is new: plain words)
    local t, on, any = {}, false, tostring(body or ''):find('\n?## New') ~= nil;
    for line in tostring(body or ''):gmatch('[^\r\n]+') do
        if line:find('^##') then on = line:find('^## New') ~= nil;
        elseif (on or not any) and line:find('^%s*[%-%*] ') and #t < 60 then
            line = line:gsub('^%s*[%-%*]%s*', ''):gsub('%*%*', ''):gsub('`', ''):gsub('%[(.-)%]%(.-%)', '%1'):gsub('%s+$', ''):gsub('[\128-\255]', '');
            if line ~= '' then t[#t + 1] = line; end
        end
    end
    return t;
end
local function released()                                            -- (inside a task -> every version that is out, the newest first: { v, tag, notes })
    local ok, res = pcall(function() return vana.http.json('https://api.github.com/repos/' .. U.REPO .. '/releases?per_page=50', { headers = HDR, timeout = 15 }):await(); end);
    if not ok or type(res) ~= 'table' then return nil; end
    local t = {};
    for _, q in ipairs(res) do
        local tag = tostring(q.tag_name or '');
        if ver(tag) and q.draft ~= true then t[#t + 1] = { v = tag:match('%d+%.%d+%.%d+'), tag = tag, notes = notes_of(type(q.body) == 'string' and q.body or '') }; end
    end
    table.sort(t, function(a, b) return U.newer(a.v, b.v); end);
    return t;
end

-- The patch notes in full: of every version since yours, when you skipped some
local function notes_since(list, cur)
    local t, n = {}, 0;
    for _, q in ipairs(list) do if U.newer(q.v, cur) then n = n + 1; end end
    for _, q in ipairs(list) do
        if U.newer(q.v, cur) then
            if n > 1 then t[#t + 1] = '# OmniUI ' .. q.v; end
            for _, s in ipairs(q.notes) do if #t < 120 then t[#t + 1] = s; end end
        end
    end
    return #t > 0 and t or (list[1] and list[1].notes or {});
end
-- Lines to draw, and a page of them when they don't all fit -> this page's lines, is there more than one, which, of how many
local function paged(lines, room)
    if #lines <= room then return lines, 1, 1; end
    local of = math.ceil(#lines / room);
    U.pg = math.max(1, math.min(of, U.pg or 1));
    local t = {};
    for i = (U.pg - 1) * room + 1, math.min(#lines, U.pg * room) do t[#t + 1] = lines[i]; end
    return t, U.pg, of;
end
local function turn(D, H, dl, id, x, y, k, pg, of)                   -- (x: its right edge)
    if of < 2 then return; end
    if H.tools.tag(dl, id .. '_n', x - 30 * k, y, 30 * k, 24 * k, '>', k, false, pg >= of) and pg < of then U.pg = pg + 1; end
    if H.tools.tag(dl, id .. '_p', x - 66 * k, y, 30 * k, 24 * k, '<', k, false, pg <= 1) and pg > 1 then U.pg = pg - 1; end
    D.O.words(dl, 'omni', 12.5 * k, ('%d of %d'):format(pg, of), x - 74 * k, y + 5 * k, { 0.62, 0.68, 0.76 }, 1, 1);
end
function U.init(env)
    E = env;
    U.root = (env.root or ''):gsub('[\\/]+$', '');
    U.cur = env.version;
    U.dev = false;
    pcall(function() U.dev = vana.fs.exists(U.root .. '\\.git') and true or false; end);   -- (a development copy: never updated over)
    local cfg = E.cfg;
    if type(cfg.upd_done) == 'table' and cfg.upd_done.to == U.cur then   -- (just updated: said once)
        E.msg(JT('OmniUI is now %s (it was %s). To go back: /omni, General, Updates.', tostring(cfg.upd_done.to), tostring(cfg.upd_done.from)));   -- [JP]
        cfg.upd_done.said = true;
        cfg.upd_back = cfg.upd_done.from;                            -- (what Go back returns to)
        cfg.upd_done = nil;
        pcall(E.save);
    end
end
function U.can() return type(rawget(_G, 'vana')) == 'table' and type(vana.http) == 'table' and type(vana.async) == 'function' and type(vana.fs) == 'table'; end

-- Is there a newer release? The last answer is good for a minute (GitHub allows 60 requests an hour); force: now.
local function put_off(tag) return U.again ~= nil and U.again_tag == tag and os.clock() < U.again; end   -- (Later: that version alone, never one after it)
function U.use(cfg) if E and cfg then E.cfg = cfg; end end
function U.check(force)
    if not E or not U.can() or (U.dev and not U.test and not force) then return; end   -- (a development copy: only when asked - Check now)
    local cfg = E.cfg;
    if cfg.upd_check == false and not force then return; end
    if U.state ~= 'idle' and U.state ~= 'offer' and U.state ~= 'failed' and U.state ~= 'manual' then return; end
    local now = os.time();
    if not force and type(cfg.upd_tag) == 'string' and now - (tonumber(cfg.upd_t) or 0) < 60 then   -- (asked lately: what it said then)
        if U.newer(cfg.upd_tag, U.cur) and cfg.upd_skip ~= cfg.upd_tag and not put_off(cfg.upd_tag) then
            U.offer = { tag = cfg.upd_tag, notes = type(cfg.upd_notes) == 'table' and cfg.upd_notes or {} };
            U.state = 'offer';
        end
        return;
    end
    U.state, U.why, U.asked = 'checking', nil, os.clock();
    local mine = {}; U.turn = mine;
    vana.async(function()
        local list = released();
        if U.turn ~= mine then return; end                           -- (given up on meanwhile)
        if not list or not list[1] then
            U.state = 'idle';
            U.next = os.clock() + 60;                                -- (no answer: again in a minute)
            if force then U.said = 'Could not reach GitHub. Try again in a minute.'; end
            return;
        end
        cfg.upd_tag, cfg.upd_t, cfg.upd_notes = list[1].v, now, notes_since(list, U.cur);
        cfg.upd_tag = tostring(cfg.upd_tag);
        pcall(E.save);
        if U.newer(cfg.upd_tag, U.cur) and (force or (cfg.upd_skip ~= cfg.upd_tag and not put_off(cfg.upd_tag))) then
            U.offer = { tag = cfg.upd_tag, notes = cfg.upd_notes };
            U.state, U.said = 'offer', JT('%s is out.', cfg.upd_tag);   -- [JP]
            if not force and U.told ~= cfg.upd_tag then U.told, U.tell = cfg.upd_tag, cfg.upd_tag; end   -- (in the chat too, once: after the fight, as the card)
        else
            U.offer = nil;
            U.state = 'idle';
            U.said = JT('Up to date.') .. os.date(' Looked at %H:%M.');   -- [JP]
               -- [JP]
        end
    end);
end
function U.later() if U.state == 'offer' or U.state == 'failed' or U.state == 'manual' or U.state == 'done' then U.state = 'idle'; end U.offer = nil; end
function U.skip()
    if U.offer then E.cfg.upd_skip = U.offer.tag; pcall(E.save); end
    U.later();
end
function U.page() return 'https://github.com/' .. U.REPO .. '/releases'; end

-- The update itself: what changed between the player's version and the new one (GitHub's compare), each changed file
-- downloaded beside the addon (_update), every Lua file checked that it compiles and omniui.lua that it is the new
-- version, the old files copied to _backup, the new ones written over them, then OmniUI reloads.
local function fail(why, manual)
    U.state, U.why = manual and 'manual' or 'failed', why;
    return false;
end
local function clean(paths, dirs)                                    -- (what was staged: its files, then its folders, deepest first)
    for _, p in ipairs(paths) do pcall(vana.fs.remove, p); end
    table.sort(dirs, function(a, b) return #a > #b; end);
    for _, d in ipairs(dirs) do pcall(vana.fs.remove, d); end
end
function U.start()
    if not E or not U.can() or not U.offer or (U.dev and not U.test) then return; end
    if U.state ~= 'offer' and U.state ~= 'failed' then return; end
    local tag, cur, root, cfg = U.offer.tag, U.cur, U.root, E.cfg;
    U.state, U.done, U.total, U.why = 'listing', 0, 0, nil;
    vana.async(function()
        -- 1. what changed
        local list, from, to = released(), nil, nil;
        for _, q in ipairs(list or {}) do
            if q.v == tag then to = q.tag; end
            if not from and not U.newer(q.v, cur) then from = q.tag; end   -- (theirs, or the last one out before it)
        end
        if not list or not to then return fail('GitHub could not be reached. Nothing was changed. Try again in a minute.', false); end
        if not from then return fail('Your version is too old to update from here. Download the new one from the release page.', true); end
        local ok, cmp = pcall(function() return vana.http.json('https://api.github.com/repos/' .. U.REPO .. '/compare/' .. enc(from) .. '...' .. enc(to), { headers = HDR, timeout = 20 }):await(); end);
        if not ok or type(cmp) ~= 'table' or type(cmp.files) ~= 'table' then
            return fail(JT('Could not work out what changed since %s. Download the new version from the release page.', tostring(cur)), true);   -- [JP]
        end
        if #cmp.files >= 300 then return fail(JT('This update is a big one. Download it from the release page.'), true); end   -- [JP]
        local get, del = {}, {};
        for _, f in ipairs(cmp.files) do
            local full = tostring(f.filename or '');
            local own = full:sub(1, #U.IN) == U.IN and #full > #U.IN and not full:find('..', 1, true) and not full:find('[\\:]');   -- (the addon's own files alone)
            local name = full:sub(#U.IN + 1);
            if own then
                if f.status == 'removed' then del[#del + 1] = name;
                else
                    get[#get + 1] = name;
                    if f.status == 'renamed' and tostring(f.previous_filename):sub(1, #U.IN) == U.IN and not tostring(f.previous_filename):find('..', 1, true) then del[#del + 1] = tostring(f.previous_filename):sub(#U.IN + 1); end
                end
            end
        end
        if #get == 0 and #del == 0 then return fail(JT('Nothing to update.'), false); end   -- [JP]
        -- 2. download, beside the addon
        local stage = root .. '\\_update\\' .. tag;
        local staged, dirs = {}, { root .. '\\_update', stage };
        U.state, U.total = 'downloading', #get;
        for _, name in ipairs(get) do
            local dest = stage .. '\\' .. win(name);
            local d = dir_of(dest);
            local dd = d;                                             -- (every folder made on the way, to clear after)
            while dd and #dd > #stage do dirs[#dirs + 1] = dd; dd = dir_of(dd); end
            if d and not vana.fs.is_dir(d) then vana.fs.create_dir(d); end
            local okd, err = pcall(function()
                return vana.http.download('https://raw.githubusercontent.com/' .. U.REPO .. '/' .. enc(to) .. '/' .. enc(U.IN .. name), dest, { headers = { ['User-Agent'] = HDR['User-Agent'] }, timeout = 30, max_time = 900 }):await();
            end);
            if not okd then
                clean(staged, dirs);
                return fail(JT('The download stopped (%s). Nothing was changed. Try again.', name), false);   -- [JP]
            end
            staged[#staged + 1] = dest;
            U.done = U.done + 1;
        end
        -- 3. check before anything is touched
        U.state = 'applying';
        local new = {};
        for _, name in ipairs(get) do
            local data = read_all(stage .. '\\' .. win(name));
            if data == nil then clean(staged, dirs); return fail(JT('A downloaded file could not be read (%s). Nothing was changed.', name), false); end   -- [JP]
            if name:match('%.lua$') then
                local fn, cerr = loadstring(data, '@' .. name);
                if not fn then clean(staged, dirs); return fail(JT('A downloaded file is broken (%s). Nothing was changed.', name), false); end   -- [JP]
            end
            if name == 'omniui.lua' and not data:find("addon.version = '" .. tag .. "'", 1, true) then
                clean(staged, dirs);
                return fail(JT('The download is not version %s. Nothing was changed.', tag), false);   -- [JP]
            end
            new[name] = data;
        end
        -- 4. the old files kept (only the last update's), then the new ones over them
        local bdir = root .. '\\_backup';
        local old_m = nil;
        pcall(function() local f = loadfile(bdir .. '\\manifest.lua'); old_m = f and f() or nil; end);
        if type(old_m) == 'table' and type(old_m.files) == 'table' then   -- (the backup before this one: cleared)
            local ps, ds = { bdir .. '\\manifest.lua' }, {};
            for _, n in ipairs(old_m.files) do
                local p = bdir .. '\\' .. win(n);
                ps[#ps + 1] = p;
                local dd = dir_of(p);
                while dd and #dd > #bdir do ds[#ds + 1] = dd; dd = dir_of(dd); end
            end
            clean(ps, ds);
        end
        local kept, added = {}, {};
        local function keep(name)
            local data = read_all(root .. '\\' .. win(name));
            if data == nil then added[#added + 1] = name; return true; end   -- (not there before: going back removes it)
            local okw = write_all(bdir .. '\\' .. win(name), data);
            if not okw then return false; end
            kept[#kept + 1] = name;
            return true;
        end
        for _, name in ipairs(get) do if not keep(name) then clean(staged, dirs); return fail(JT('Could not keep a copy of the old files. Nothing was changed.'), false); end end   -- [JP]
        for _, name in ipairs(del) do if vana.fs.exists(root .. '\\' .. win(name)) and not keep(name) then clean(staged, dirs); return fail(JT('Could not keep a copy of the old files. Nothing was changed.'), false); end end   -- [JP]
        local man = { 'return { from = ' .. string.format('%q', cur) .. ', to = ' .. string.format('%q', tag) .. ', files = {' };
        for _, n in ipairs(kept) do man[#man + 1] = string.format('%q,', n); end
        man[#man + 1] = '}, added = {';
        for _, n in ipairs(added) do man[#man + 1] = string.format('%q,', n); end
        man[#man + 1] = '} };';
        write_all(bdir .. '\\manifest.lua', table.concat(man, '\n'));
        local written = {};
        for _, name in ipairs(get) do
            local okw = write_all(root .. '\\' .. win(name), new[name]);
            if not okw then                                           -- (a file that can't be written: everything put back as it was)
                for _, w in ipairs(written) do
                    local b = read_all(bdir .. '\\' .. win(w));
                    if b then write_all(root .. '\\' .. win(w), b); else pcall(vana.fs.remove, root .. '\\' .. win(w)); end
                end
                clean(staged, dirs);
                return fail(JT('A file could not be replaced (%s). Everything was put back as it was.', name), false);   -- [JP]
            end
            written[#written + 1] = name;
        end
        for _, name in ipairs(del) do pcall(vana.fs.remove, root .. '\\' .. win(name)); end
        clean(staged, dirs);
        -- 5. done: said after the reload
        cfg.upd_done = { from = cur, to = tag };
        cfg.upd_skip = nil;
        pcall(E.save);
        U.state, U.offer = 'done', nil;
        if not U.test and E.reload then E.reload(); end
    end);
end
-- GENERAL > UPDATES > Go back: the files as they were before the last update, then a reload.
function U.back_to()
    local m = nil;
    pcall(function() local f = loadfile(U.root .. '\\_backup\\manifest.lua'); m = f and f() or nil; end);
    if type(m) == 'table' and type(m.files) == 'table' and m.to == U.cur then return m; end
    return nil;
end
function U.back()
    local m = U.back_to();
    if not m or not U.can() or (U.dev and not U.test) then return false; end
    local root, bdir = U.root, U.root .. '\\_backup';
    for _, n in ipairs(m.files) do                                   -- (every kept file must be there before anything is written)
        if read_all(bdir .. '\\' .. win(n)) == nil then E.msg(JT('Go back: the kept files are not all there. Nothing was changed.')); return false; end   -- [JP]
    end
    for _, n in ipairs(m.files) do write_all(root .. '\\' .. win(n), read_all(bdir .. '\\' .. win(n))); end
    for _, n in ipairs(m.added or {}) do pcall(vana.fs.remove, root .. '\\' .. win(n)); end
    for _, n in ipairs(m.added or {}) do local d = dir_of(root .. '\\' .. win(n)); while d and #d > #root do pcall(vana.fs.remove, d); d = dir_of(d); end end   -- (and the folders they left empty)
    E.cfg.upd_skip = m.to;                                           -- (that version isn't offered again by itself; Check now still finds it)
    E.cfg.upd_done = nil;
    pcall(E.save);
    E.msg(JT('Back to %s. Reloading OmniUI...', tostring(m.from)));   -- [JP]
    if not U.test and E.reload then E.reload(); end
    return true;
end

---------------------------------------------------------------------------------------------------- shown
local floor, max, min = math.floor, math.max, math.min;
local WH, SOFT, GREY = { 1, 1, 1 }, { 0.80, 0.85, 0.92 }, { 0.62, 0.68, 0.76 };
local function busy() return U.state == 'listing' or U.state == 'downloading' or U.state == 'applying' or U.state == 'done'; end
-- You or anyone in your party with a weapon out, and for 20 seconds after: a healer who never draws one is in the fight too
local fought, looked = nil, -9;
local function fighting()
    local now, scene = os.clock(), false;
    pcall(function()
        local m = AshitaCore:GetMemoryManager();
        local p, en = m:GetParty(), m:GetEntity();
        local me = en:GetStatus(p:GetMemberTargetIndex(0)) or 0;
        scene = me == 4;
        if me == 1 then fought = now; end
        if now - looked > 0.5 or now < looked then
            looked = now;
            for i = 1, 5 do
                local ix = p:GetMemberIsActive(i) == 1 and p:GetMemberZone(i) == p:GetMemberZone(0) and p:GetMemberTargetIndex(i) or 0;
                if ix > 0 and en:GetStatus(ix) == 1 then fought = now; end
            end
        end
    end);
    return scene or (fought ~= nil and now >= fought and now - fought < 20);
end
U.fighting = fighting;
local function bar(D, dl, x, y, w, k)
    local f = (U.total or 0) > 0 and (U.done or 0) / U.total or 0;
    D.DL.RF(dl, x, y, x + w, y + 12 * k, D.U4(0.045, 0.110, 0.195, 1), 0);
    if f > 0 then D.DL.RF(dl, x, y, x + w * f, y + 12 * k, D.U4(1, 0.50, 0.03, 1), 0); end
    D.DL.R(dl, x, y, x + w, y + 12 * k, D.U4(0, 0, 0, 1), 0, 0, 1);
end
local function doing()
    if U.state == 'listing' then return 'Looking at what changed...'; end
    if U.state == 'downloading' then return ('Downloading file %d of %d'):format(min((U.done or 0) + 1, U.total or 1), U.total or 0); end
    if U.state == 'applying' then return 'Checking the files and putting them in place...'; end
    return 'Done. Reloading OmniUI...';
end
-- The card that asks. D: { O, H, DL, U4, screen, editing }
function U.card(D)
    if U.state == 'idle' or U.state == 'checking' then return false; end
    if not busy() and (fighting() or D.editing() or D.H.walk_on or D.H.open) then return false; end   -- (the settings page shows it itself; never over a fight)
    local O, H = D.O, D.H;
    local SW, SH = D.screen();
    local k = max(0.8, SH / 1080);
    local W, pad = floor(540 * k), 26 * k;
    H.tools.window('OmniUI Update##omni_update', 'oup_x', 'oup_y', W, floor(300 * k), function() return (SW - W) / 2, SH * 0.16; end, function(dl, x, y)
        local lines = {};
        if U.state == 'offer' then
            for _, n in ipairs(U.offer and U.offer.notes or {}) do
                local head = n:match('^# (.+)'); for i, l in ipairs(H.wrap(13.5 * k, head or n, W - 2 * pad - 18 * k)) do lines[#lines + 1] = { l, i == 1 and not head, head ~= nil }; end
            end
            if #lines == 0 then lines[1] = { 'Fixes and improvements.', true }; end
        elseif not busy() then for _, l in ipairs(H.wrap(13.5 * k, U.why or 'The update did not go through.', W - 2 * pad)) do lines[#lines + 1] = { l }; end end
        local tall, pg, of = min(13, #lines), 1, 1;
        lines, pg, of = paged(lines, 13);
        local HH = floor((busy() and 158 or 158 + tall * 20) * k);
        H.sheet(dl, x, y, W, HH);
        local lite = O.job();
        H.tools.two(dl, 34 * k, U.state == 'offer' and 'UPDATE READY' or busy() and 'UPDATING' or 'UPDATE STOPPED', x + pad, y + 16 * k, lite, 1);
        if busy() then
            O.words(dl, 'omni', 14 * k, doing(), x + pad, y + 62 * k, WH, 1, 0);
            bar(D, dl, x + pad, y + 90 * k, W - 2 * pad, k);
            O.words(dl, 'omni', 12.5 * k, 'You can keep playing. Nothing changes until every file is here and checked.', x + pad, y + 114 * k, GREY, 1, 0, W - 2 * pad);
            return W, HH;
        end
        local yy = y + 62 * k;
        if U.state == 'offer' then O.words(dl, 'omni', 14 * k, ('OmniUI %s is out. You have %s.'):format(U.offer.tag, U.cur), x + pad, yy, WH, 1, 0); turn(D, H, dl, 'upc', x + W - pad, yy - 4 * k, k, pg, of); yy = yy + 28 * k; end
        for _, l in ipairs(lines) do
            if l[2] then D.DL.RF(dl, x + pad + 2 * k, yy + 6 * k, x + pad + 7 * k, yy + 11 * k, D.U4(1, 0.50, 0.03, 1), 0); end
            O.words(dl, 'omni', 13.5 * k, l[1], x + pad + (U.state == 'offer' and not l[3] and 18 * k or 0), yy, l[3] and O.ORANGE[1] or SOFT, 1, 0);
            yy = yy + 20 * k;
        end
        local bw, by = (W - 2 * pad - 16 * k) / 3, y + HH - 52 * k;
        local function b(i, id, s, hot) return H.tools.tag(dl, 'up_' .. id, x + pad + (i - 1) * (bw + 8 * k), by, bw, 36 * k, s, 1.15 * k, hot); end
        if U.state == 'offer' then
            if U.dev and not U.test then O.words(dl, 'omni', 12.5 * k, 'A development copy', x + pad, by + 10 * k, GREY, 1, 0);
            elseif b(1, 'go', 'Install it', true) then U.start(); end
            if b(2, 'later', 'Later') then U.again, U.again_tag = os.clock() + 1800, U.offer and U.offer.tag; U.later(); end
            if b(3, 'skip', 'Skip this one') then U.skip(); end
        else
            if U.state == 'failed' and U.offer and b(1, 'retry', 'Try again', true) then U.start(); end
            if b(2, 'link', 'Copy the link') and D.copy then D.copy(U.page()); E.msg('The release page link is copied. Paste it in your browser.'); end
            if b(3, 'close', 'Close') then U.later(); end
        end
        return W, HH;
    end);
    return true;
end
-- The settings' own page: General, Updates
function U.panel(D, dl, x, y, w, k)
    local O, H = D.O, D.H;
    local lite = O.job();
    w = min(w, 720 * k);
    H.tools.two(dl, 36 * k, 'UPDATES', x, y - 4 * k, lite, 1);
    local yy = y + 46 * k;
    local say = U.state == 'checking' and 'Checking...' or busy() and doing() or U.state == 'offer' and ('OmniUI %s is out. You have %s.'):format(U.offer.tag, U.cur)
        or (U.state == 'failed' or U.state == 'manual') and U.why or ('You have OmniUI %s. %s'):format(U.cur, U.said or '');
    for _, l in ipairs(H.wrap(14 * k, say, w)) do O.words(dl, 'omni', 14 * k, l, x, yy, WH, 1, 0); yy = yy + 20 * k; end
    yy = yy + 8 * k;
    if busy() then bar(D, dl, x, yy, w, k); return; end
    if U.state == 'offer' then
        local lines = {};
        for _, q in ipairs(U.offer.notes or {}) do
            local head = q:match('^# (.+)');
            for i, l in ipairs(H.wrap(13 * k, head or q, w - 18 * k)) do lines[#lines + 1] = { l, i == 1 and not head, head ~= nil }; end
        end
        local tall = min(12, #lines);
        local part, pg, of = paged(lines, 12);
        turn(D, H, dl, 'upp', x + w, yy - 30 * k, k, pg, of);
        for i, l in ipairs(part) do
            local ly = yy + (i - 1) * 19 * k;
            if l[2] then D.DL.RF(dl, x + 2 * k, ly + 6 * k, x + 7 * k, ly + 11 * k, D.U4(1, 0.50, 0.03, 1), 0); end
            O.words(dl, 'omni', 13 * k, l[1], x + (l[3] and 0 or 18 * k), ly, l[3] and O.ORANGE[1] or SOFT, 1, 0);
        end
        yy = yy + tall * 19 * k;
        yy = yy + 10 * k;
    end
    local bw = 190 * k;
    if (U.state == 'offer' or U.state == 'failed') and U.offer and not (U.dev and not U.test) then
        if H.tools.tag(dl, 'upp_go', x, yy, bw, 34 * k, U.state == 'offer' and 'Install it' or 'Try again', 1.1 * k, true) then U.start(); end
    elseif H.tools.tag(dl, 'upp_now', x, yy, bw, 34 * k, 'Check now', 1.1 * k, true) then U.check(true); end
    local m = U.kept;
    if m == nil then m = U.back_to() or false; U.kept = m; end
    if m then
        local sure = U.sure and os.clock() - U.sure < 4;
        if H.tools.tag(dl, 'upp_back', x + bw + 8 * k, yy, bw, 34 * k, sure and 'Sure?' or 'Go back to ' .. tostring(m.from), 1.1 * k) then if sure then U.sure = nil; U.back(); else U.sure = os.clock(); end end
    end
    yy = yy + 50 * k;
    H.setrows(dl, { { 'on', 'Look for new versions', 'upd_check' } }, 'upp_r', x, yy, w, k, 250);
    for i, l in ipairs(H.wrap(12.5 * k, 'It looks when OmniUI loads, when you zone and every five minutes, and always asks before it installs anything. Your settings and layout are not touched.', w)) do O.words(dl, 'omni', 12.5 * k, l, x, yy + 44 * k + (i - 1) * 17 * k, GREY, 1, 0); end
end
function U.zoned() if U.state == 'idle' then U.next = os.clock() + 8; end end   -- (another zone: asked once it has settled)
function U.tick()                                                    -- (while you play: every five minutes, and what you put off for later once more after half an hour)
    local now = os.clock();
    if U.state == 'checking' and now - (U.asked or now) > 45 then U.state, U.turn, U.next = 'idle', nil, now; end   -- (an answer that never came: asked again)
    if U.tell and U.fighting and not U.fighting() then
        if U.state == 'offer' then E.msg(JT('OmniUI %s is out. A card will ask before it installs. Or type /omni update.', U.tell)); end   -- [JP]
        U.tell = nil;
    end
    if U.state ~= 'idle' or now < (U.next or 0) then return; end
    U.next = now + 300;
    U.check();
end
return U;
