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
function PF.set(on)
    local c = cfg();
    if not PF.look() then return; end
    if on then
        if type(c.pf_was) ~= 'table' then                            -- (its look now, to go back to)
            local theme, icon = nil, nil;
            pcall(function()
                local me = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);
                local s = whole(vana.paths.install .. '\\config\\addons\\' .. PF.name .. '\\' .. me .. '.lua') or '';
                theme, icon = s:match('%["theme"%] = "([^"]+)"'), s:match('%["icon"%] = "([^"]+)"');
            end);
            c.pf_was = { theme = theme ~= 'omniui' and theme or 'aurora', icon = icon ~= 'file:omniui.png' and icon or 'beacon' };
        end
        local new = false;
        if PF.dir then
            for _, q in ipairs({ { '\\extras\\partyfinder-theme.txt', '\\themes\\omniui.lua' }, { '\\extras\\partyfinder-icon.png', '\\images\\icons\\omniui.png' } }) do
                if not there(PF.dir .. q[2]) then
                    local s = whole(slash(E.root) .. q[1]);
                    pcall(vana.fs.create_dir, (PF.dir .. q[2]):match('^(.*)\\'));
                    if s and put(PF.dir .. q[2], s) then new = true; end
                end
            end
        end
        if new then say('/addon reload ' .. PF.name); end            -- (it only looks for new themes as it starts)
        PF.todo = { t = os.clock() + (new and 3 or 0), '/pf theme omniui', '/pf icon file:omniui.png' };
    else
        local w = type(c.pf_was) == 'table' and c.pf_was or { theme = 'aurora', icon = 'beacon' };
        PF.todo = { t = 0, '/pf theme ' .. tostring(w.theme), '/pf icon ' .. tostring(w.icon) };
        c.pf_was = nil;
    end
    c.pf_look = on;
end
function L.tick() local q = PF.todo; if q and os.clock() >= q.t then PF.todo = nil; for _, s in ipairs(q) do say(s); end end end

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
function L.height(W, k) return floor((W - 14 * k) / 2 * 270 / 480) + floor(44 * k); end
function L.draw(dl, name, x, y, W, k)                                -- (both pictures side by side; click one to have it)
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
