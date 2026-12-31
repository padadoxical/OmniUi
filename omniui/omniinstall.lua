-- omniinstall.lua : OmniUI's first load, in the game. The install screen: it checks that every file arrived, puts OmniUI's
-- settings folder in place and loads OmniUI, whose guided setup opens then. Nothing is downloaded, nothing else is read.
-- Part of OmniUI (GPL-3.0; see LICENSE, NOTICE and README.md).
local I = { state = 'ask', done = 0, total = 0, word = '' };
local floor, max, min = math.floor, math.max, math.min;
local root = (addon.path:gsub('[\\/]+$', ''));
local sep = root:find('\\', 1, true) and '\\' or '/';
local MARK = 'installed.txt';                                        -- (written last: there means it has been installed)
local function here(name) return root .. sep .. (name:gsub('/', sep)); end
local function there(path) local f = io.open(path, 'rb'); if f then f:close(); return true; end return false; end
function I.needed() return not there(here(MARK)); end
local function read(path) local f = io.open(path, 'rb'); if not f then return nil; end local d = f:read('*a'); f:close(); return d; end
local function work()
    I.word = 'Installing OmniUI';
    local list = {};
    for line in assert(loadfile(here('omnifiles.lua')))():gmatch('[^\n]+') do list[#list + 1] = line; end
    I.total = #list;
    local lost, first = 0, nil;
    for _, n in ipairs(list) do
        if not there(here(n)) then lost = lost + 1; first = first or n; end
        I.done = I.done + 1;
        coroutine.yield();
    end
    if lost > 0 then error(('%d files are missing (the first is %s). Copy the whole omniui folder in again, then press Try again'):format(lost, first), 0); end
    local ok, why = vana.fs.write(here(MARK), 'OmniUI ' .. tostring(addon.version) .. ' was installed. Delete this file to see the install screen again.');
    if not ok then error('its folder could not be written to: ' .. tostring(why), 0); end
end
function I.start() I.state, I.done, I.why = 'work', 0, nil; I.co = coroutine.create(work); end
function I.step(budget)
    local t0 = os.clock();
    while I.state == 'work' do
        local ok, wait = coroutine.resume(I.co);
        if not ok then I.state, I.why = 'bad', tostring(wait); return; end
        if coroutine.status(I.co) == 'dead' then I.state, I.at = 'done', os.clock(); return; end
        if wait or os.clock() - t0 > (budget or 0.010) then return; end
    end
end
------------------------------------------------------------------ the screen
local imgui, ffi, d3d = require('imgui'), require('ffi'), require('d3d8');
local tex, tried, font, big = nil, false, nil, nil;
local function picture()
    if tried then return tex; end
    tried = true;
    pcall(function()
        local data = read(here('images/omni_splash.png'));
        local p = ffi.new('IDirect3DTexture8*[1]');
        if ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d.get_device(), data, #data, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0, ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0, nil, nil, p) == ffi.C.S_OK then
            tex = { d3d.gc_safe_release(ffi.cast('IDirect3DTexture8*', p[0])) };
            tex.ptr = tonumber(ffi.cast('uint32_t', tex[1]));
        end
    end);
    return tex;
end
ashita.events.register('load', 'omni_install_load', function()
    pcall(function() font = imgui.AddFontFromFileTTF(here('fonts/Montserrat-SemiBold.ttf'), 18); end);
end);
local function u32(r, g, b, a) return imgui.GetColorU32({ r, g, b, a }); end
function I.draw()
    local me = 0;
    pcall(function() me = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) or 0; end);
    if me == 0 then return; end                                      -- (not on the title screen)
    if I.state == 'done' and os.clock() - I.at > 1.2 then
        I.state = 'over';
        AshitaCore:GetChatManager():QueueCommand(-1, '/addon reload omniui');
    end
    local ds = imgui.GetIO().DisplaySize;
    local k = max(0.7, min(1.6, ds.y / 1080));
    local W, H = floor(1000 * k), floor(563 * k);
    imgui.SetNextWindowPos({ floor((ds.x - W) / 2), floor((ds.y - H) / 2) }, ImGuiCond_Always);
    imgui.SetNextWindowSize({ W, H }, ImGuiCond_Always);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 0, 0 });
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0);
    local ok, err = true, nil;
    if imgui.Begin('OmniUI Install##omni_install', { true }, bit.bor(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings)) then
        local f = font and pcall(imgui.PushFont, font) or false;
        ok, err = pcall(function()
            local dl = imgui.GetWindowDrawList();
            local x, y = imgui.GetWindowPos();
            dl:AddRectFilled({ x, y }, { x + W, y + H }, u32(0.03, 0.05, 0.09, 1));
            local t = picture();
            if t then dl:AddImage(t.ptr, { x, y }, { x + W, y + H }); end
            local function words(s, cy, a)                           -- (in the middle, on as many lines as it takes)
                local line, rows = '', {};
                for w in s:gmatch('%S+') do
                    local n = line == '' and w or line .. ' ' .. w;
                    if line ~= '' and (imgui.CalcTextSize(n)) > W * 0.78 then rows[#rows + 1] = line; line = w; else line = n; end
                end
                rows[#rows + 1] = line;
                for i, r in ipairs(rows) do
                    local w = imgui.CalcTextSize(r);
                    local tx, ty = floor(x + (W - w) / 2), floor(cy + (i - 1) * 24);
                    dl:AddText({ tx + 1, ty + 1 }, u32(0, 0, 0, 0.9), r);
                    dl:AddText({ tx, ty }, u32(1, 1, 1, a or 1), r);
                end
            end
            local function button(id, bx, bw, s, hot)
                local by, bh = y + H - 97 * k, 42 * k;
                imgui.SetCursorScreenPos({ bx, by });
                local hit = imgui.InvisibleButton('##oi_' .. id, { bw, bh });
                local u = imgui.IsItemHovered() and 1.25 or 1;
                dl:AddRectFilled({ bx, by }, { bx + bw, by + bh }, hot and u32(min(1, 0.80 * u), 0.35 * u, 0.02, 1) or u32(0.075 * u, 0.17 * u, 0.29 * u, 1));
                dl:AddRect({ bx, by }, { bx + bw, by + bh }, u32(0, 0, 0, 1));
                local w, h = imgui.CalcTextSize(s);
                dl:AddText({ floor(bx + (bw - w) / 2), floor(by + (bh - (h or 18)) / 2) }, u32(1, 1, 1, 1), s);
                return hit;
            end
            local mid, bw = x + W / 2, 200 * k;
            if I.state == 'ask' then
                words('Welcome to OmniUI. Press Install, then pick your theme, your bars and how far your theme goes.', y + 384 * k);
                if button('no', mid - bw - 10 * k, bw, 'Not now') then I.state = 'over'; end
                if button('go', mid + 10 * k, bw, 'Install', true) then I.start(); end
            elseif I.state == 'work' then
                words(('%s: %d of %d files'):format(I.word, I.done, I.total), y + 390 * k);
                local bx, by, w = x + W * 0.2, y + 436 * k, W * 0.6;
                dl:AddRectFilled({ bx, by }, { bx + w, by + 12 * k }, u32(0.075, 0.17, 0.29, 1));
                dl:AddRectFilled({ bx, by }, { bx + w * I.done / max(1, I.total), by + 12 * k }, u32(1, 0.50, 0.03, 1));
                dl:AddRect({ bx, by }, { bx + w, by + 12 * k }, u32(0, 0, 0, 1));
            elseif I.state == 'done' then words('Installed. Opening the setup...', y + 390 * k);
            elseif I.state == 'bad' then
                words('Not finished: ' .. I.why, y + 376 * k);
                if button('no', mid - bw - 10 * k, bw, 'Close') then I.state = 'over'; end
                if button('go', mid + 10 * k, bw, 'Try again', true) then I.start(); end
            end
        end);
        if f then imgui.PopFont(); end
    end
    imgui.End();
    imgui.PopStyleVar(2);
    if not ok then I.state = 'over'; print('OmniUI install: ' .. tostring(err)); end
end
ashita.events.register('d3d_present', 'omni_install_draw', function()
    if I.state == 'over' then return; end
    I.step();
    I.draw();
end);
ashita.events.register('command', 'omni_install_cmd', function(e)
    if e.command:lower():match('^/omni%f[%W]') then e.blocked = true; if I.state == 'over' then I.state = 'ask'; end end   -- (/omni: the screen again)
end);
return I;
