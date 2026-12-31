-- OmniUI - based on YunaUI 1.1.87 by Yunas - https://github.com/YunasXI/yunaui - changed 2026-12-30; see NOTICE and README.md
-- omnilooks.lua : what OmniUI changes outside its own pieces (the game's menus, its help bar, its letters, changing zone, your effects,
-- the Party Finder add-on), each with a picture of before and after to click. Used by the guided setup and by /omni.
local L = {};
local E, O, H, cfg, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil;
local floor, max, min = math.floor, math.max, math.min;
local WH, SOFT, GREY = { 1, 1, 1 }, { 0.80, 0.85, 0.92 }, { 0.62, 0.66, 0.74 };

------------------------------------------------------------------ Party Finder: another add-on. Changed only when you click, by its own commands
local PF = { name = 'partyfinder-vanacore', at = -99 };
local function slash(p) return (p:gsub('/', '\\')); end
local function there(p) local f = io.open(p, 'rb'); if f then f:close(); return true; end return false; end
local function whole(p) local f = io.open(p, 'rb'); if not f then return nil; end local s = f:read('*a'); f:close(); return s; end
local function put(p, s) local f = io.open(p, 'wb'); if not f then return false; end f:write(s); f:close(); return true; end
function PF.look()                                                   -- (is it running, and where)
    local now = os.clock();
    if now - PF.at < 1 and now >= PF.at then return PF.on; end
    PF.at, PF.on = now, false;
    pcall(function()
        for _, a in ipairs(vana.addons.loaded() or {}) do
            if tostring(a.name):lower() == PF.name then
                PF.on = true;
                if not PF.dir then
                    local base = vana.paths.addons;
                    for _, d in ipairs({ type(a.file) == 'string' and a.file:match('^(.*)[\\/][^\\/]+$') or '', base .. '\\vanacore\\' .. PF.name, base .. '\\' .. PF.name, base .. '\\ashita\\' .. PF.name }) do
                        if d ~= '' and there(slash(d) .. '\\' .. PF.name .. '.lua') then PF.dir = slash(d); break; end
                    end
                end
            end
        end
    end);
    return PF.on;
end
local function say(s) pcall(function() AshitaCore:GetChatManager():QueueCommand(1, s); end); end
function PF.look_of(name)                                            -- (OmniUI's theme that is on: its file here, its name there)
    local id = cfg().omni_theme;
    if id ~= 'dark' and id ~= 'pearl' then return name and 'omniui' or 'theme'; end
    return name and 'omniui-' .. id or 'theme-' .. id;
end
function PF.icon_of(here)                                            -- (and its button's picture: who lives in that theme)
    local id = cfg().omni_theme;
    local tail = (id == 'dark' or id == 'pearl') and '-' .. id or '';
    return here and 'partyfinder-icon' .. tail .. '.png' or 'omniui' .. tail .. (tail ~= '' and '-2' or '') .. '.png';   -- (2: the second drawing. A new name, so the first is never shown from memory)
end
function PF.saved()                                                  -- (the look it has right now, from its own settings: theme, icon)
    local theme, icon = nil, nil;
    pcall(function()
        local me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);
        local s = whole(vana.paths.install .. '\\config\\addons\\' .. PF.name .. '\\' .. me .. '.lua') or '';
        theme, icon = s:match('%["theme"%] = "([^"]+)"'), s:match('%["icon"%] = "([^"]+)"');
    end);
    return theme, icon;
end
function PF.set(on)
    local c = cfg();
    if not PF.look() then return; end
    if on then
        if type(c.pf_was) ~= 'table' then                            -- (its look now, to go back to)
            local theme, icon = PF.saved();
            c.pf_was = { theme = theme and not theme:find('^omniui') and theme or 'aurora', icon = icon and not icon:find('^file:omniui') and icon or 'beacon' };
        end
        local new = false;
        if PF.dir then
            for _, q in ipairs({ { '\\extras\\partyfinder-' .. PF.look_of() .. '.txt', '\\themes\\' .. PF.look_of(true) .. '.lua' }, { '\\extras\\' .. PF.icon_of(true), '\\images\\icons\\' .. PF.icon_of() } }) do
                if not there(PF.dir .. q[2]) then
                    local s = whole(slash(E.root) .. q[1]);
                    pcall(vana.fs.create_dir, (PF.dir .. q[2]):match('^(.*)\\'));
                    if s and put(PF.dir .. q[2], s) then new = true; end
                end
            end
        end
        if new then say('/addon reload ' .. PF.name); end            -- (it only looks for new themes as it starts)
        PF.todo = { t = os.clock() + (new and 3 or 0), '/pf theme ' .. PF.look_of(true), '/pf icon file:' .. PF.icon_of(), theme = PF.look_of(true), icon = 'file:' .. PF.icon_of(), n = (PF.again or 0) };
        PF.again, PF.id = nil, cfg().omni_theme or 'omni';
    else
        local w = type(c.pf_was) == 'table' and c.pf_was or { theme = 'aurora', icon = 'beacon' };
        PF.todo = { t = 0, '/pf theme ' .. tostring(w.theme), '/pf icon ' .. tostring(w.icon) };
        c.pf_was = nil;
    end
    c.pf_look = on;
end
function L.tick()
    local now = os.clock();
    local q = PF.todo;
    if q then
        if now >= q.t then
            PF.todo = nil;
            for _, s in ipairs(q) do say(s); end
            if q.theme then PF.check = { t = now + 2.5, theme = q.theme, icon = q.icon, n = q.n }; end
        end
        return;
    end
    local w = PF.check;                                              -- (did it take? it may still have been starting: told again, four times at most)
    if w then
        if now < w.t then return; end
        PF.check = nil;
        local theme, icon = PF.saved();
        if theme and (theme ~= w.theme or icon ~= w.icon) and w.n < 4 and cfg().pf_look == true then PF.again = w.n + 1; PF.set(true); end
        return;
    end
    if now - (PF.seen or -9) < 2 and now >= (PF.seen or 0) then return; end   -- (every two seconds: is it on the look of the theme that is on?)
    PF.seen = now;
    local id = cfg().omni_theme or 'omni';
    if PF.id == id or not PF.look() then return; end
    local live = PF.id ~= nil;                                       -- (you changed the theme just now; or it is the first look since loading)
    PF.id = id;
    local theme, icon = PF.saved();
    if not theme then return; end
    if cfg().pf_look ~= true and theme:find('^omniui') then cfg().pf_look = true; end   -- (in our colours already, however it got them)
    local ours = theme:find('^omniui') ~= nil;                       -- (a theme or a picture you picked there yourself is left alone at loading)
    if cfg().pf_look == true and (live or ours) and (theme ~= PF.look_of(true) or (icon or ''):find('^file:omniui') and icon ~= 'file:' .. PF.icon_of()) then PF.set(true); end
end

------------------------------------------------------------------ the looks: is it OmniUI's now, and the change
local function flag(...)
    local keys = { ... };
    return { get = function() for _, k in ipairs(keys) do if cfg()[k] == false then return false; end end return true; end, set = function(on) for _, k in ipairs(keys) do cfg()[k] = on; end end };
end
L.LOOKS = {
    menus = flag('game_menus'), text = flag('omni_letters'), zone = flag('omni_load', 'omni_zone'), fx = flag('omni_effects'),
    tip = { get = function() return cfg().omni_helpbar ~= true; end, set = function(on) cfg().omni_helpbar = not on; if on then cfg().omni_tip = true; end end },
    pf = { get = function() return cfg().pf_look == true; end, set = PF.set, ready = PF.look, was = 'As it was', no = 'The Party Finder add-on is not running, so there is nothing to change.' },
};
------------------------------------------------------------------ the theme cards: each in its own colours, with a small screen of it, and who comes with it
local SAY = { omni = 'Deep blue frames, orange highlights.', dark = 'Black frames, bright white letters, lime highlights.', pearl = 'Light green frames, red highlights, black letters in the chat.' };
local function text(dl, kind, px, s, x, y, c, al, room)              -- (no edge round the letters: they lie on the card)
    local p = E.sized(kind, px);
    local w = tonumber((imgui.CalcTextSize(s))) or 0;
    if room and w > room and w > 0 then E.unsized(p); p = E.sized(kind, max(8, px * room / w)); w = tonumber((imgui.CalcTextSize(s))) or 0; end
    DL.T(dl, floor(x - w * (al or 0) + 0.5), floor(y + 0.5), U4(c[1], c[2], c[3], 1), s);
    E.unsized(p);
    return w;
end
local function two(dl, px, s, x, y, a, b) local n = floor(#s / 2); local w = text(dl, 'omnihead', px, s:sub(1, n), x, y, a); return w + text(dl, 'omnihead', px, s:sub(n + 1), x + w, y, b); end
local function fill(dl, x0, y0, x1, y1, a, b, al) local p, q = U4(a[1], a[2], a[3], al or 1), U4(b[1], b[2], b[3], al or 1); DL.RFM(dl, floor(x0), floor(y0), floor(x1), floor(y1), p, p, q, q); end
local function box(dl, x0, y0, x1, y1) DL.R(dl, floor(x0), floor(y0), floor(x1), floor(y1), U4(0, 0, 0, 1), 0, 0, 1); end
local function corners(dl, x0, y0, x1, y1, c, L, w)
    local o = U4(c[1], c[2], c[3], 1);
    x0, y0, x1, y1, L, w = floor(x0), floor(y0), floor(x1), floor(y1), floor(L), max(2, floor(w));
    DL.RF(dl, x0, y0, x0 + L, y0 + w, o, 0); DL.RF(dl, x0, y0, x0 + w, y0 + L, o, 0); DL.RF(dl, x1 - L, y0, x1, y0 + w, o, 0); DL.RF(dl, x1 - w, y0, x1, y0 + L, o, 0);
    DL.RF(dl, x0, y1 - w, x0 + L, y1, o, 0); DL.RF(dl, x0, y1 - L, x0 + w, y1, o, 0); DL.RF(dl, x1 - L, y1 - w, x1, y1, o, 0); DL.RF(dl, x1 - w, y1 - L, x1, y1, o, 0);
end
local function one(dl, id, x, y, W, HH, k, on, hov)
    local q = OMNI_THEME.LOOK[id];
    fill(dl, x, y, x + W, y + HH, q.a, q.b);
    box(dl, x, y, x + W, y + HH);
    if hov and not on then DL.R(dl, x - 1, y - 1, x + W + 1, y + HH + 1, U4(q.hi[1], q.hi[2], q.hi[3], 0.9), 0, 0, 2); end
    corners(dl, x, y, x + W, y + HH, q.hi, 20 * k, 3 * k);
    local t = E.tex('themes/who_' .. id .. '.png');
    local ww, wh = ({ omni = 178 / 240, dark = 178 / 300, pearl = 252 / 300 })[id], 122 * k;
    if t then DL.I(dl, t.ptr, floor(x + W - 10 * k - wh * ww), floor(y + 8 * k), floor(x + W - 10 * k), floor(y + 8 * k + wh), 0, 0, 1, 1, U4(1, 1, 1, 1)); end
    two(dl, 46 * k, OMNI_THEME.NAME[id]:upper(), x + 14 * k, y + 8 * k, q.t, q.hi);
    text(dl, 'omni', 12 * k, 'With ' .. OMNI_THEME.WHO[id], x + 14 * k, y + 58 * k, q.hi, 0, W - 40 * k - wh * ww);
    local ly = y + 78 * k;                                           -- (what it is, on as many lines as it takes)
    for _, s in ipairs(H.wrap(11.5 * k, SAY[id], W - 34 * k - wh * ww)) do text(dl, 'omni', 11.5 * k, s, x + 14 * k, ly, q.t2); ly = ly + 15 * k; end
    -- a small screen of it
    local x0, y0, x1, y1 = x + 10 * k, y + 140 * k, x + W - 10 * k, y + HH - 48 * k;
    local g = E.tex(id == 'omni' and 'omni_bg.png' or 'themes/' .. id .. '/omni_afk.png');
    if g then
        local ar, need = 1672 / 941, (x1 - x0) / (y1 - y0);
        local u = min(1, need / ar);
        DL.I(dl, g.ptr, floor(x0), floor(y0), floor(x1), floor(y1), 0.5 - u / 2, id == 'omni' and 0 or 0.16, 0.5 + u / 2, (id == 'omni' and 0 or 0.16) + 0.84 * min(1, ar / need), U4(0.80, 0.80, 0.80, 1));
    end
    box(dl, x0, y0, x1, y1);
    local w = x1 - x0;
    local bw = w * 0.52;                                             -- (your bar)
    text(dl, 'omnihead', 16 * k, 'PARADOXICAL', x0 + 9 * k, y0 + 7 * k, { 0, 0, 0 }); text(dl, 'omnihead', 16 * k, 'PARADOXICAL', x0 + 8 * k, y0 + 6 * k, { 1, 1, 1 });
    fill(dl, x0 + 8 * k, y0 + 24 * k, x0 + 8 * k + bw, y0 + 39 * k, q.b, q.b);
    DL.RFM(dl, floor(x0 + 8 * k), floor(y0 + 24 * k), floor(x0 + 8 * k + bw * 0.82), floor(y0 + 39 * k), U4(q.lo[1], q.lo[2], q.lo[3], 1), U4(q.hi[1], q.hi[2], q.hi[3], 1), U4(q.hi[1], q.hi[2], q.hi[3], 1), U4(q.lo[1], q.lo[2], q.lo[3], 1));
    box(dl, x0 + 8 * k, y0 + 24 * k, x0 + 8 * k + bw, y0 + 39 * k);
    for i, n in ipairs({ 'fire', 'earth', 'bomb', 'food', 'eye' }) do   -- (some buttons)
        local bx, s = x0 + 8 * k + (i - 1) * 28 * k, 26 * k;
        if bx + s > x0 + 8 * k + bw + 2 * k then break; end
        fill(dl, bx, y0 + 46 * k, bx + s, y0 + 46 * k + s, q.a, q.b);
        local p = E.tex('basic/' .. n .. '.png');
        if p then DL.I(dl, p.ptr, floor(bx + 3 * k), floor(y0 + 48 * k), floor(bx + s - 3 * k), floor(y0 + 44 * k + s), 0, 0, 1, 1, U4(1, 1, 1, 1)); end
        DL.RF(dl, floor(bx), floor(y0 + 44 * k + s), floor(bx + s), floor(y0 + 46 * k + s), U4(q.hi[1], q.hi[2], q.hi[3], 1), 0);
        box(dl, bx, y0 + 46 * k, bx + s, y0 + 46 * k + s);
    end
    local mx = x1 - 8 * k - w * 0.36;                                -- (a menu)
    fill(dl, mx, y0 + 8 * k, x1 - 8 * k, y0 + 118 * k, q.a, q.b); box(dl, mx, y0 + 8 * k, x1 - 8 * k, y0 + 118 * k); corners(dl, mx, y0 + 8 * k, x1 - 8 * k, y0 + 118 * k, q.hi, 8 * k, 2 * k);
    two(dl, 16 * k, 'COMMANDS', mx + 8 * k, y0 + 13 * k, q.t, q.hi);
    for i, s in ipairs({ 'Status', 'Magic', 'Items', 'Abilities', 'Party' }) do
        local ry = y0 + 32 * k + (i - 1) * 16.5 * k;
        if i == 2 then fill(dl, mx + 5 * k, ry, x1 - 13 * k, ry + 15.5 * k, q.hi, q.lo); box(dl, mx + 5 * k, ry, x1 - 13 * k, ry + 15.5 * k); end
        text(dl, 'omni', 10.5 * k, s, mx + 10 * k, ry + 1.5 * k, i == 2 and q.on or q.t, 0, w * 0.36 - 18 * k);
    end
    local cy = y1 - 8 * k - 74 * k;                                  -- (the chat)
    DL.RF(dl, floor(x0 + 8 * k), floor(cy), floor(x0 + 8 * k + w * 0.80), floor(y1 - 8 * k), U4(q.chat[1], q.chat[2], q.chat[3], q.chat[4]), 0);
    for i, s in ipairs({ { '[Karm] anyone up for Dynamis?', { 0.45, 0.95, 0.55 } }, { 'Halver>> omw, need 2 min', { 1, 0.55, 0.90 } }, { '(Borlin) pulling the next one', { 0.40, 0.80, 1 } }, { 'Training regime 3 / 6', { 1, 0.80, 0.30 } } }) do
        local ry = cy + 5 * k + (i - 1) * 16.5 * k;
        DL.RF(dl, floor(x0 + 14 * k), floor(ry + 1 * k), floor(x0 + 16.5 * k), floor(ry + 13 * k), U4(s[2][1], s[2][2], s[2][3], 1), 0);
        text(dl, 'omni', 10.5 * k, s[1], x0 + 22 * k, ry, id == 'pearl' and q.ink or { 0.4 + 0.6 * s[2][1], 0.4 + 0.6 * s[2][2], 0.4 + 0.6 * s[2][3] }, 0, w * 0.80 - 20 * k);
    end
    -- its button
    local bx0, by0, bx1, by1 = x + 10 * k, y + HH - 40 * k, x + W - 10 * k, y + HH - 10 * k;
    if on or hov then fill(dl, bx0, by0, bx1, by1, q.hi, q.lo); else fill(dl, bx0, by0, bx1, by1, q.a, q.b); end
    box(dl, bx0, by0, bx1, by1);
    text(dl, 'omni', 13.5 * k, on and 'On now' or 'Use ' .. OMNI_THEME.NAME[id], (bx0 + bx1) / 2, by0 + 6 * k, (on or hov) and q.on or q.t, 0.5);
end
local TALL = 400;
function L.themes(dl, x, y, W, k)
    local gap = floor(12 * k);
    local w, h = floor((W - 2 * gap) / 3), floor(TALL * k);
    local now = OMNI_THEME.id;
    for i, id in ipairs(OMNI_THEME.LIST) do
        local px = x + (i - 1) * (w + gap);
        imgui.SetCursorScreenPos({ px, y });
        local hit = imgui.InvisibleButton('##oh_theme_' .. id, { w, h });
        local hov = imgui.IsItemHovered();
        if O.pad and H.incard then local n = 'theme_' .. id; if O.pad.item(n, 'button', px, y, w, h) then hit = true; end hov = hov or O.pad.on(n); end
        OMNI_THEME.plain(one, dl, id, px, y, w, h, k, now == id, hov);
        if hit and now ~= id then
            cfg().omni_theme = id;
            H.dirty = os.clock();
        end
    end
end
------------------------------------------------------------------ how far the theme goes: the game's own windows and the other add-ons, each with a small picture of it
L.REACH = {
    { 'menus', 'Game menus', 'The game', 'Magic, Items, Trust and every other list.' },
    { 'tip', 'Menu help', 'The game', 'What a choice does, beside the menu.' },
    { 'text', 'Game letters', 'The game', 'Status, Equipment and the like.' },
    { 'zone', 'Loading and zones', 'The game', 'The loading screen and zone names.' },
    { 'fx', 'Your effects', 'The game', 'The icons for buffs and debuffs.' },
    { 'pf', 'Party Finder', 'VanaCore app', 'Window, pop-ups and button.' },
};
function L.untouched() for _, q in ipairs(L.REACH) do if q[1] ~= 'pf' then L.LOOKS[q[1]].set(false); end end end
local PREVIEW = {};                                                  -- (drawn as OmniUI draws, so in the theme that is on. x0, y0: the picture's corner; s: its size against 480 x 270)
local function pane(dl, x0, y0, x1, y1)
    local p, q = U4(0.047, 0.180, 0.290, 1), U4(0.028, 0.068, 0.138, 1);
    DL.RFM(dl, floor(x0), floor(y0), floor(x1), floor(y1), p, p, q, q); DL.R(dl, floor(x0), floor(y0), floor(x1), floor(y1), U4(0, 0, 0, 1), 0, 0, 1);
end
local function rows(dl, x, y, w, s, list)
    local hi, lo = O.ORANGE[1], O.ORANGE[2];
    pane(dl, x, y, x + w * s, y + (18 + 40 * #list) * s);
    corners(dl, x, y, x + w * s, y + (18 + 40 * #list) * s, hi, 14 * s, 3 * s);
    for i, t in ipairs(list) do
        local ry = y + (10 + (i - 1) * 40) * s;
        if i == 1 then DL.RF(dl, floor(x + 12 * s), floor(ry), floor(x + (w - 12) * s), floor(ry + 36 * s), U4(lo[1], lo[2], lo[3], 1), 0); end
        O.words(dl, 'omni', 24 * s, t, x + 26 * s, ry + 3 * s, WH, 1, 0);
    end
end
function PREVIEW.menus(dl, x, y, s) rows(dl, x + 128 * s, y + 45 * s, 225, s, { 'Magic', 'Abilities', 'Trust', 'Items' }); end
function PREVIEW.tip(dl, x, y, s)
    rows(dl, x + 18 * s, y + 45 * s, 160, s, { 'Cure', 'Protect', 'Stone', 'Water' });
    local hi = O.ORANGE[1];
    pane(dl, x + 194 * s, y + 60 * s, x + 464 * s, y + 140 * s);
    DL.RF(dl, floor(x + 194 * s), floor(y + 60 * s), floor(x + 200 * s), floor(y + 140 * s), U4(hi[1], hi[2], hi[3], 1), 0);
    local w = O.words(dl, 'omnihead', 28 * s, 'MAGIC ', x + 212 * s, y + 68 * s, WH, 1, 0);
    O.words(dl, 'omnihead', 28 * s, 'LIST', x + 212 * s + w, y + 68 * s, hi, 1, 0);
    O.words(dl, 'omni', 20 * s, "Restores target's HP.", x + 212 * s, y + 102 * s, WH, 1, 0, 244 * s);
end
function PREVIEW.zone(dl, x, y, s)
    DL.RF(dl, floor(x), floor(y), floor(x + 480 * s), floor(y + 270 * s), U4(0.02, 0.02, 0.025, 1), 0);
    local t = E.tex(OMNI_THEME.file('omni_ruins.png'));
    if t then DL.I(dl, t.ptr, floor(x + 8 * s), floor(y + 22 * s), floor(x + 472 * s), floor(y + 149 * s), 0, 0, 1, 1, U4(1, 1, 1, 1)); end
    local hi, lo = O.ORANGE[1], O.ORANGE[2];
    O.words(dl, 'omni', 46 * s, 'VALKURM DUNES', x + 240 * s, y + 58 * s, hi, 1, 0.5, 430 * s);
    DL.RF(dl, floor(x + 48 * s), floor(y + 190 * s), floor(x + 432 * s), floor(y + 204 * s), U4(0.035, 0.082, 0.157, 1), 0);
    DL.RF(dl, floor(x + 48 * s), floor(y + 190 * s), floor(x + 362 * s), floor(y + 204 * s), U4(lo[1], lo[2], lo[3], 1), 0);
    DL.R(dl, floor(x + 48 * s), floor(y + 190 * s), floor(x + 432 * s), floor(y + 204 * s), U4(0, 0, 0, 1), 0, 0, 1);
    O.words(dl, 'omni', 18 * s, 'Loading 13 of 16', x + 48 * s, y + 212 * s, SOFT, 1, 0);
end
function PREVIEW.pf(dl, x, y, s)
    local hi = O.ORANGE[1];
    local t = E.tex('../extras/' .. PF.icon_of(true));
    if t then DL.I(dl, t.ptr, floor(x + 14 * s), floor(y + 85 * s), floor(x + 104 * s), floor(y + 175 * s), 0, 0, 1, 1, U4(1, 1, 1, 1)); end
    pane(dl, x + 114 * s, y + 80 * s, x + 464 * s, y + 188 * s);
    DL.RF(dl, floor(x + 114 * s), floor(y + 80 * s), floor(x + 120 * s), floor(y + 188 * s), U4(hi[1], hi[2], hi[3], 1), 0);
    local w = O.words(dl, 'omnihead', 38 * s, 'NEW ', x + 136 * s, y + 92 * s, WH, 1, 0);
    O.words(dl, 'omnihead', 38 * s, 'PARTY', x + 136 * s + w, y + 92 * s, hi, 1, 0);
    O.words(dl, 'omni', 23 * s, 'Valkurm Dunes  2 / 6', x + 136 * s, y + 140 * s, WH, 1, 0, 316 * s);
end
local function reach_size(W, k) local w = floor((W - 24 * k) / 3); return w, floor(w * 0.44), floor(w * 0.44) + floor(52 * k); end
function L.reach_h(W, k) local _, _, h = reach_size(W, k); return 2 * h + floor(58 * k); end
function L.reach(dl, x, y, W, k)
    local lite, deep = O.ORANGE[1], O.ORANGE[2];
    local w, ph, h = reach_size(W, k);
    local tag = H.tools.tag;
    local all, none = true, true;
    for _, q in ipairs(L.REACH) do local v = L.LOOKS[q[1]]; if not v.ready or v.ready() then if v.get() then none = false; else all = false; end end end
    local function every(on) for _, q in ipairs(L.REACH) do local v = L.LOOKS[q[1]]; if (not v.ready or v.ready()) and v.get() ~= on then v.set(on); end end H.dirty = os.clock(); end
    if tag(dl, 'reach_all', x, y, 140 * k, 30 * k, 'Theme everything', 1.1 * k, all) and not all then every(true); end
    if tag(dl, 'reach_none', x + 148 * k, y, 140 * k, 30 * k, 'Leave them all', 1.1 * k, none) and not none then every(false); end
    O.words(dl, 'omni', 13 * k, 'Or click them one by one.', x + 302 * k, y + 7 * k, GREY, 1, 0, W - 304 * k);
    for i, q in ipairs(L.REACH) do
        local v = L.LOOKS[q[1]];
        local px, py = floor(x + ((i - 1) % 3) * (w + 12 * k)), floor(y + 42 * k + floor((i - 1) / 3) * (h + 12 * k));
        local ok = not v.ready or v.ready();
        local on = ok and v.get();
        imgui.SetCursorScreenPos({ px, py });
        local hit = imgui.InvisibleButton('##oh_reach_' .. q[1], { w, h });
        local hov = imgui.IsItemHovered();
        if O.pad and H.incard then local n = 'reach_' .. q[1]; if O.pad.item(n, 'button', px, py, w, h) then hit = true; end hov = hov or O.pad.on(n); end
        DL.RF(dl, px, py, px + w, py + h, U4(0.035, 0.090, 0.165, 1), 0);
        -- the picture: OmniUI's in your theme, or the game's (the middle of it: the cards are low)
        local s = w / 480;
        local off = (270 * s - ph) / 2;
        local clip = pcall(function() dl:PushClipRect({ px, py }, { px + w, py + ph }, true); end);
        local t = E.tex('setup/' .. q[1] .. '_' .. (((on or not ok) and 'omni') or 'game') .. '.png');
        local fine = true;
        if on and PREVIEW[q[1]] or not ok then
            DL.RF(dl, px, py, px + w, py + ph, U4(0.16, 0.20, 0.17, 1), 0);
            fine = pcall(PREVIEW[q[1]], dl, px, py - off, s);
        end
        if t and (not fine or not (on and PREVIEW[q[1]] or not ok)) then local u = off / (270 * s); DL.I(dl, t.ptr, px, py, px + w, py + ph, 0, u, 1, 1 - u, U4(1, 1, 1, 1)); end
        if not ok then DL.RF(dl, px, py, px + w, py + ph, U4(0, 0, 0, 0.55), 0); end
        if clip then pcall(function() dl:PopClipRect(); end); end
        DL.RF(dl, px, py + ph, px + w, py + h, U4(0.035, 0.090, 0.165, 1), 0);
        local ty = py + ph + 6 * k;
        O.words(dl, 'omnihead', 21 * k, q[2]:upper(), px + 10 * k, ty, on and lite or WH, 1, 0, w - 100 * k);
        O.words(dl, 'omni', 11.5 * k, not ok and 'Not running. It can follow later, from /omni.' or q[3] == 'The game' and q[4] or q[3] .. '. ' .. q[4], px + 10 * k, ty + 25 * k, SOFT, 1, 0, w - 20 * k);
        if ok then
            DL.RF(dl, px + w - 86 * k, ty, px + w - 8 * k, ty + 21 * k, on and U4(deep[1], deep[2], deep[3], 1) or U4(0.075, 0.170, 0.290, 1), 0);
            O.words(dl, 'omni', 11.5 * k, on and 'Themed' or 'As it was', px + w - 47 * k, ty + 3 * k, WH, 1, 0.5);
        end
        DL.R(dl, px, py, px + w, py + h, on and U4(lite[1], lite[2], lite[3], 1) or hov and ok and U4(1, 1, 1, 0.7) or U4(0, 0, 0, 1), 0, 0, on and 2 or 1);
        if hit and ok then v.set(not on); H.dirty = os.clock(); end
    end
end
function L.height(W, k, name)
    if name == 'reach' then return L.reach_h(W, k); end
    if name == 'themes' then return floor((TALL + 14) * k); elseif name == 'bars' then return O.X and O.X.cards_h(k) or 0; end
    return floor((W - 14 * k) / 2 * 270 / 480) + floor(44 * k); end
function L.draw(dl, name, x, y, W, k)                                -- (both pictures side by side; click one to have it)
    if name == 'reach' then L.reach(dl, x, y, W, k); return; end
    if name == 'themes' then L.themes(dl, x, y, W, k); return; elseif name == 'bars' then if O.X then O.X.cards(dl, x, y, W, k); end return; end
    local q = L.LOOKS[name];
    if not q then return; end
    if q.ready and not q.ready() then O.words(dl, 'omni', 14 * k, q.no, x, y + 8 * k, GREY, 1, 0, W); return; end
    local lite = O.ORANGE[1];
    local w = floor((W - 14 * k) / 2);
    local h = floor(w * 270 / 480);
    local on = q.get();
    for i, v in ipairs({ { 'game', false, q.was or "The game's own" }, { 'omni', true, 'OmniUI' } }) do
        local px = x + (i - 1) * (w + floor(14 * k));
        imgui.SetCursorScreenPos({ px, y });
        local hit = imgui.InvisibleButton('##oh_look_' .. name .. '_' .. v[1], { w, h + floor(30 * k) });
        local hov, mine = imgui.IsItemHovered(), on == v[2];
        if O.pad and H.incard then local id = 'look_' .. name .. '_' .. v[1]; if O.pad.item(id, 'button', px, y, w, h + floor(30 * k)) then hit = true; end hov = hov or O.pad.on(id); end
        local t = E.tex('setup/' .. name .. '_' .. v[1] .. '.png');
        if t then DL.I(dl, t.ptr, px, y, px + w, y + h, 0, 0, 1, 1, (mine or hov) and U4(1, 1, 1, 1) or U4(0.60, 0.60, 0.60, 1)); end
        DL.R(dl, px, y, px + w, y + h, U4(0, 0, 0, 1), 0, 0, 2);
        if mine then DL.R(dl, px - 2, y - 2, px + w + 2, y + h + 2, U4(lite[1], lite[2], lite[3], 1), 0, 0, 3); elseif hov then DL.R(dl, px - 1, y - 1, px + w + 1, y + h + 1, U4(1, 1, 1, 0.8), 0, 0, 2); end
        O.words(dl, 'omni', 14 * k, v[3] .. (mine and '  (on now)' or ''), px + w / 2, y + h + 8 * k, mine and lite or hov and WH or SOFT, 1, 0.5, w);
        if hit and not mine then q.set(v[2]); H.dirty = os.clock(); end
    end
end
function L.init(env, bars) E, O, H, cfg, imgui, DL, U4 = env, bars, bars.hud, env.cfg, env.imgui, env.DL, env.U4; end
return L;
