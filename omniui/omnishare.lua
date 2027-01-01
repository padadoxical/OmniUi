-- omnishare.lua : your setup to take along (/omni > Import and export) and your own pictures for the buttons
-- Part of omniui.lua, which runs it at its place and hands it what it shares. Based on YunaUI (C) 2026 Yunas - GPL-3.0, see NOTICE and LICENSE.
local PART, LAYOUT, cfg, defaults, C, WATCH, save, imgui = ...;
PART.cfg(function(v) cfg = v; end);                                 -- (another character: its settings)
local floor, min, max = math.floor, math.min, math.max;
------------------------------------------------------------------ a setup as text: every setting that is not as it starts, its places by the size of the screen
function LAYOUT.ser(v)                                               -- (a Lua literal of it)
    local tv = type(v);
    if tv == 'number' then
        if v ~= v or v == math.huge or v == -math.huge then return '0'; end
        return (v == math.floor(v)) and string.format('%d', v) or string.format('%.6g', v);
    end
    if tv == 'string' then return string.format('%q', v); end
    if tv == 'boolean' then return tostring(v); end
    if tv ~= 'table' then return 'nil'; end
    local parts = {};
    local keys = {};
    for k in pairs(v) do keys[#keys + 1] = k; end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b); end);
    for _, k in ipairs(keys) do
        local ks = (type(k) == 'string' and k:match('^[%a_][%w_]*$')) and k or ('[' .. LAYOUT.ser(k) .. ']');
        parts[#parts + 1] = ks .. '=' .. LAYOUT.ser(v[k]);
    end
    return '{' .. table.concat(parts, ',') .. '}';
end
LAYOUT.B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
function LAYOUT.b64(str)
    local b, out = LAYOUT.B64, {};
    for i = 1, #str, 3 do
        local a, c, d = str:byte(i, i + 2);
        local n = a * 65536 + (c or 0) * 256 + (d or 0);
        local q = { math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64 };
        out[#out + 1] = b:sub(q[1] + 1, q[1] + 1) .. b:sub(q[2] + 1, q[2] + 1) .. (c and b:sub(q[3] + 1, q[3] + 1) or '=') .. (d and b:sub(q[4] + 1, q[4] + 1) or '=');
    end
    return table.concat(out);
end
function LAYOUT.unb64(str)
    local b, map, out = LAYOUT.B64, {}, {};
    for i = 1, 64 do map[b:byte(i)] = i - 1; end
    str = str:gsub('[^%w%+/=]', '');
    for i = 1, #str, 4 do
        local q = { str:byte(i, i + 3) };
        local v = {};
        for k = 1, 4 do v[k] = map[q[k] or 61] ; end
        if v[1] == nil or v[2] == nil then break; end
        local n = v[1] * 262144 + v[2] * 4096 + (v[3] or 0) * 64 + (v[4] or 0);
        out[#out + 1] = string.char(math.floor(n / 65536) % 256);
        if v[3] then out[#out + 1] = string.char(math.floor(n / 256) % 256); end
        if v[4] then out[#out + 1] = string.char(n % 256); end
    end
    return table.concat(out);
end
function LAYOUT.share_pack()                                         -- (what goes in the code)
    local W, H = C.screen();
    local o = {};
    for k, v in pairs(cfg) do
        if type(k) == 'string' and not LAYOUT.SKIP[k] and not k:find('^_') and not k:find('_try$') and not k:find('_v%d$') then
            local pv = LAYOUT.plain(v);
            if pv ~= nil and LAYOUT.ser(pv) ~= LAYOUT.ser(LAYOUT.plain(defaults[k])) then o[k] = pv; end
        end
    end
    local eq = YUI_EQ_GET and LAYOUT.plain(YUI_EQ_GET()) or nil;
    local ds = YUI_DPS and YUI_DPS.get and LAYOUT.plain(YUI_DPS.get()) or nil;
    if ds then ds.visible, ds.minimized, ds.last_dps = nil, nil, nil; end
    return { v = 1, sw = W, sh = H, link = cfg.target_fx == 'link', cfg = o, eq = eq, dps = ds };
end
function LAYOUT.share_code() return 'OMNI1:' .. LAYOUT.b64(LAYOUT.ser(LAYOUT.share_pack())); end
function LAYOUT.scale_pos(t, fx, fy)                                 -- (places, from their screen to yours)
    if type(t) ~= 'table' then return t; end
    for k, v in pairs(t) do
        if type(k) == 'string' and type(v) == 'number' and v >= 0 then
            if k:find('_x$') or k == 'x' then t[k] = math.floor(v * fx + 0.5);
            elseif k:find('_y$') or k == 'y' then t[k] = math.floor(v * fy + 0.5); end
        end
    end
    return t;
end
function LAYOUT.share_apply(pk, undo)
    local W, H = C.screen();
    local fx, fy = W / math.max(1, tonumber(pk.sw) or W), H / math.max(1, tonumber(pk.sh) or H);
    if not undo then cfg.share_backup = LAYOUT.ser(LAYOUT.share_pack()); end   -- (what you had: UNDO LAST IMPORT)
    if pk.link ~= nil and (pk.link == true) ~= (cfg.target_fx == 'link') then pcall(C.setmode, pk.link == true); end
    for k in pairs(LAYOUT.share_pack().cfg) do                       -- (what you changed and this one did not: back to how it starts, or it would be a mix of the two)
        if (pk.cfg or {})[k] == nil and (undo or defaults[k] ~= nil or (type(cfg[k]) ~= 'table' and not k:find('^os_'))) then   -- (one with no start of its own too: a screen switched off here stayed off. Your lists of pictures stay)
            if defaults[k] == nil then cfg[k] = nil; else local v = LAYOUT.plain(defaults[k]); if type(v) == 'table' then v = T(v); end cfg[k] = v; end
        end
    end
    local c = LAYOUT.scale_pos(pk.cfg or {}, fx, fy);
    for k, v in pairs(c) do
        if type(k) == 'string' and not LAYOUT.SKIP[k] then
            if type(v) == 'table' then local ok, tv = pcall(T, v); cfg[k] = (ok and type(tv) == 'table') and tv or v; else cfg[k] = v; end
        end
    end
    for k, v in pairs(C.OB and C.OB.X and C.OB.X.DEFAULTS or {}) do if cfg[k] == nil then cfg[k] = v; end end
    WATCH.move = 3;
    save();
    if type(pk.eq) == 'table' and YUI_EQ_APPLY then pcall(YUI_EQ_APPLY, LAYOUT.scale_pos(pk.eq, fx, fy)); end
    if type(pk.dps) == 'table' and YUI_DPS and YUI_DPS.get then
        pcall(function()
            local ds = YUI_DPS.get();
            local d = LAYOUT.scale_pos(pk.dps, fx, fy);
            for k, v in pairs(d) do if k ~= 'x' and k ~= 'y' then ds[k] = v; end end
            if d.x and d.y then YUI_DPS.place(d.x, d.y); elseif YUI_DPS.save then YUI_DPS.save(); end
        end);
    end
end
function LAYOUT.share_read(txt)                                      -- (a code back into its table; nil and why when it isn't one)
    if type(txt) ~= 'string' then return nil, 'Nothing is copied yet. Copy a setup first.'; end
    local b = txt:match('OMNI1:([%w%+/=%s]+)');
    if not b then return nil, 'That is not an OmniUI setup.'; end
    local src = LAYOUT.unb64(b);
    local fn = loadstring('return ' .. src);
    if not fn then return nil, 'That setup is cut short. Copy all of it, or use the file.'; end
    setfenv(fn, {});                                                 -- (just a table: nothing in it can run)
    local ok, pk = pcall(fn);
    if not ok or type(pk) ~= 'table' or pk.v ~= 1 or type(pk.cfg) ~= 'table' then return nil, 'That setup is cut short. Copy all of it, or use the file.'; end
    return pk;
end
function LAYOUT.share_undo()
    local fn = type(cfg.share_backup) == 'string' and loadstring('return ' .. cfg.share_backup) or nil;
    if not fn then return false; end
    setfenv(fn, {});
    local ok, pk = pcall(fn);
    if not ok or type(pk) ~= 'table' then return false; end
    LAYOUT.share_apply(pk, true);
    cfg.share_backup = nil;
    save();
    return true;
end
function LAYOUT.clip_set(str)
    local ok, done = pcall(function() return vana.system.set_clipboard(str); end);
    if ok and done then return true; end
    return (pcall(function() imgui.SetClipboardText(str); end));
end
function LAYOUT.clip_get()
    local ok, t = pcall(function() return vana.system.clipboard(); end);
    if ok and type(t) == 'string' and t ~= '' then return t; end
    ok, t = pcall(function() return imgui.GetClipboardText(); end);
    return ok and type(t) == 'string' and t ~= '' and t or nil;
end

------------------------------------------------------------------ files
local S = { at = -99, auto = 0 };
C.SHARE = S;
local function root() return (addon.path:gsub('[\\/]+$', '')); end
local function win(p) return (p:gsub('/', '\\')); end
local function read_all(p) local f = io.open(p, 'rb'); if not f then return nil; end local s = f:read('*a'); f:close(); return s; end
local function write_all(p, s) local f = io.open(p, 'wb'); if not f then return false; end f:write(s); f:close(); return true; end
local function folder(p) pcall(function() if not ashita.fs.exists(p) then ashita.fs.create_directory(p); end end); end
local function ask(title, kinds)                                     -- (Windows' own window to pick a file) -> its path, or nil and why: nothing was picked
    if not (type(rawget(_G, 'vana')) == 'table' and vana.ui and vana.ui.open_file) then return nil, 'This game client can not open files from here.'; end
    local ok, p = pcall(vana.ui.open_file, title, kinds);
    if not ok then return nil, 'The file window did not open.'; end
    return type(p) == 'string' and p ~= '' and p or nil;
end
function S.show(dir) folder(root() .. '/' .. dir); local ok, d = pcall(function() return vana.system.open_folder(win(root() .. '/' .. dir)); end); return ok and d == true; end

------------------------------------------------------------------ your setups: kept in the addon's own setups folder, one for each character
local function my_name() local n = ''; pcall(function() n = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0) or ''; end); return n; end
local function set_dir() return root() .. '/setups'; end
function S.list()
    if os.clock() - S.at < 2 and os.clock() >= S.at and S.l then return S.l; end
    S.at, S.l = os.clock(), {};
    pcall(function()
        local l = ashita.fs.get_directory(root():find('\\', 1, true) and win(set_dir() .. '/') or set_dir() .. '/', '.*\\.txt$');
        for _, f in pairs(type(l) == 'table' and l or {}) do local n = tostring(f):match('([^\\/]+)%.txt$'); if n then S.l[#S.l + 1] = n; end end
    end);
    table.sort(S.l);
    return S.l;
end
function S.code() local ok, c = pcall(LAYOUT.share_code); if ok and type(c) == 'string' then return c; end return nil, 'This setup could not be read: ' .. tostring(c); end
function S.save(name)                                                -- (this character's, as it is now) -> true, or false and why
    name = name or my_name();
    if name == '' then return false, 'Log in to a character first.'; end
    S.me = name;
    local code, why = S.code();
    if not code then return false, why; end
    if code == S.last then return true; end
    folder(set_dir());
    if not write_all(set_dir() .. '/' .. name .. '.txt', code) then return false, 'The file could not be written in the setups folder.'; end
    S.last, S.at = code, -99;
    return true;
end
function S.take(code)                                                -- (a setup -> this character's from now on)
    local pk, why = LAYOUT.share_read(code);
    if not pk then return false, why; end
    local ok, err = pcall(LAYOUT.share_apply, pk);
    if not ok then return false, tostring(err); end
    cfg.omni_setup, cfg.os_ever, cfg.os_step, cfg.os_places, cfg.os_all, cfg.os_old, cfg.gfx_asked = true, true, 1, nil, nil, nil, nil;   -- (the last: this game client is looked at again, its DirectX does not come with a setup)
    save();
    return true;
end
function S.use(name)
    local s = read_all(set_dir() .. '/' .. name .. '.txt');
    if not s then return false, 'That setup is gone.'; end
    return S.take(s);
end
function S.open()                                                    -- (a setup from a file) -> as S.take; nil: nothing was picked
    local p, why = ask('Import an OmniUI setup', '*.txt');
    if not p then if why then return false, why; end return nil; end
    local s = read_all(p);
    if not s then return false, 'That file could not be read. Put it in a folder with a plain English name.'; end
    return S.take(s);
end
function S.tick(busy)                                                    -- (kept up to date by itself: every two minutes when something changed, and as it unloads)
    local now = os.clock();
    if S.auto == 0 or now < S.auto - 200 then S.auto = now + 20; end
    if now >= S.auto then S.auto = now + 120; if cfg.omni_setup == true and not busy then pcall(S.save); end end
end
-- The page in /omni (pane), and the card a new character gets: is it to have a setup that is here already?
function S.page(H, E, O, new, pane)
    local tl = H.tools;
    local k = max(0.8, select(2, E.screen()) / 1080);
    local list = S.list();
    local shown = min(#list, pane and 9 or 8);
    local W, HH = pane and pane.W or floor(560 * k), floor(190 * k) + max(1, shown) * floor(40 * k);
    local go = nil;
    local function body(dl, x, y)
        local lite = O.job();
        local L, R_, w = x + 26 * k, x + W - 26 * k, W - 52 * k;
        local yy = y + (pane and 26 or 18) * k;
        local function said(s, px, c) for _, l in ipairs(H.wrap(px * k, s, w)) do O.words(dl, 'omni', px * k, l, L, yy, c, 1, 0); yy = yy + (px + 5.5) * k; end end
        local GREY_, SOFT_ = { 0.60, 0.68, 0.78 }, { 0.80, 0.86, 0.93 };
        if not pane then H.sheet(dl, x, y, W, HH); end
        tl.two(dl, 36 * k, new and 'WELCOME BACK' or 'IMPORT AND EXPORT', L, yy, lite, 1); yy = yy + 42 * k;
        said(new and 'OmniUI is already set up on another character. Use the same setup here?' or 'Your whole setup in one piece: every place, size, color and bar. Take it to another PC, or give it to a friend.', 13.5, SOFT_);
        yy = yy + 8 * k;
        local function done(ok, why, word) if ok == nil then return; end S.word, S.bad = ok and word or why or 'That did not work.', not ok; end
        if pane then
            local bw = (w - 16 * k) / 3;
            local function row(t, l)
                tl.two(dl, 22 * k, t, L, yy, lite, 1); yy = yy + 28 * k;
                for i, b in ipairs(l) do if tl.tag(dl, b[1], L + (i - 1) * (bw + 8 * k), yy, bw, 34 * k, b[2], 1.1 * k, b[3] and not b[5], b[5]) and not b[5] then b[4](); end end
                yy = yy + 46 * k;
            end
            row('EXPORT', {
                { 'su_copy', 'Copy my setup', true, function() local c, why = S.code(); done(c and LAYOUT.clip_set(c) and true or false, why, 'Copied. Paste it to your friend, or press Paste a setup on the other character.'); end },
                { 'su_save', 'Save it as a file', false, function() S.last = nil; local ok, why = S.save(); done(ok, why, 'Saved as ' .. tostring(S.me) .. '.txt. ' .. (ok and S.show('setups') and 'Its folder is open now: send that file.' or 'It is in the setups folder inside the omniui folder.')); end } });
            row('IMPORT', {
                { 'su_paste', 'Paste a setup', true, function() local ok, why = S.take(LAYOUT.clip_get()); done(ok, why, 'Imported. Undo puts your own back.'); end },
                { 'su_open', 'Open a file', false, function() local ok, why = S.open(); done(ok, why, 'Imported. Undo puts your own back.'); end },
                { 'su_undo', 'Undo', false, function() done(LAYOUT.share_undo(), 'There is nothing to undo.', 'Your setup from before is back.'); end, type(cfg.share_backup) ~= 'string' } });
            if S.word then yy = yy - 4 * k; said(S.word, 13.5, S.bad and { 1.0, 0.55, 0.45 } or lite); yy = yy + 10 * k; end
            tl.two(dl, 22 * k, 'ON THIS PC', L, yy, lite, 1); yy = yy + 28 * k;
            if #list == 0 then said('Each of your characters shows here once it has been played with OmniUI.', 13, GREY_); end
        end
        for i = 1, shown do
            local n = list[i];
            local me = n == my_name();
            O.X.plate(dl, L, yy, R_, yy + 34 * k);
            O.words(dl, 'omni', 15 * k, n .. (me and '  (this character)' or ''), L + 12 * k, yy + 8 * k, { 1, 1, 1 }, 1, 0, w - 250 * k);
            local sure = S.sure == n and os.clock() - (S.sure_t or -9) < 4;
            if not (me and pane) and tl.tag(dl, 'su' .. i, R_ - 110 * k, yy + 3 * k, 106 * k, 28 * k, (sure and not new) and 'Sure?' or 'Use this', 1.1 * k, true) then
                if new or sure then
                    S.sure = nil;
                    local ok, why = S.use(n);
                    done(ok, why, 'Now using ' .. n .. "'s setup. Undo puts your own back.");
                    if ok and new then go = 'used'; end
                else S.sure, S.sure_t = n, os.clock(); end
            end
            yy = yy + 40 * k;
        end
        if new and tl.tag(dl, 'su_new', L, y + HH - 52 * k, w, 34 * k, 'No, set it up from scratch', 1.15 * k) then go = 'fresh'; end
    end
    H.incard = true;
    if pane then body(pane.dl, pane.x, pane.y); return; end
    tl.window('OmniUI Setups##omni_setups', 'ou_x', 'ou_y', W, HH, function(SW, SH) return (SW - W) / 2, (SH - HH) * 0.4; end, body);
    H.incard = false;
    return go;
end

------------------------------------------------------------------ your own pictures for the buttons: kept in images/custom
S.KINDS = { png = true, jpg = true, jpeg = true, bmp = true };
local function kind_of(s)                                            -- (by what is in it, not by its name)
    if s:sub(1, 8) == '\137PNG\r\n\26\n' then return 'png'; elseif s:sub(1, 3) == '\255\216\255' then return 'jpg'; elseif s:sub(1, 2) == 'BM' then return 'bmp'; end
end
function S.pictures()                                                -- (looked for again every 3 seconds)
    local now = os.clock();
    if S.pics and now - S.pics_at < 3 and now >= S.pics_at then return S.pics; end
    S.pics_at, S.pics = now, {};
    local ok, l = pcall(function() return ashita.fs.get_directory(win(root() .. '/images/custom/'), '.*'); end);
    for _, n in pairs(ok and type(l) == 'table' and l or {}) do if type(n) == 'string' and S.KINDS[(n:match('%.(%w+)$') or ''):lower()] then S.pics[#S.pics + 1] = n; end end
    table.sort(S.pics);
    return S.pics;
end
function S.add_picture(path)                                         -- -> its name in the folder, or nil and why (no why: nothing was picked)
    local why = nil;
    if not path then path, why = ask('Import a picture', '*.png;*.jpg;*.jpeg;*.bmp'); if not path then return nil, why; end end
    local s = read_all(path);
    if not s then return nil, 'That picture could not be read. Put it in a folder with a plain English name.'; end
    local kind = kind_of(s);
    if not kind then return nil, 'That is not a picture OmniUI can use. Use a .png, .jpg or .bmp.'; end
    if #s > 12 * 1024 * 1024 then return nil, 'That picture is too big. Use one under 12 MB.'; end
    local name = (path:match('([^\\/]+)%.%w+$') or 'picture'):gsub('[^%w_%- ]', ''):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, 40);
    if name == '' then name = 'picture'; end
    local dir, file, i = root() .. '/images/custom/', name .. '.' .. kind, 1;
    while true do                                                    -- (never over another one; the same picture again is the one that is there)
        local have = read_all(dir .. file);
        if have == s then return file; elseif have == nil then break; end
        i = i + 1; file = name .. ' ' .. i .. '.' .. kind;
    end
    folder(root() .. '/images/custom');
    if not write_all(dir .. file, s) then return nil, 'The picture could not be saved in the images folder.'; end
    S.pics = nil;
    return file;
end
