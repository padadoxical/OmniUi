-- omnipad.lua : the controller in OmniUI's own window, the guided setup and the layout editor. The D-pad moves a ring from one thing to the next,
-- confirm presses it, left and right change a slider, L1 and R1 turn the pages, cancel goes back to the list on the left and then closes.
-- Everything that can be pressed says where it is as it is drawn (P.item); a press waits for the one the ring is on.
local P = { list = {}, nxt = {}, at = {}, nat = {}, cur = nil, active = false, fire = nil, want = nil, scroll = nil };
local E, O, C, H, imgui, DL, U4 = nil, nil, nil, nil, nil, nil, nil;
local max, min, abs = math.max, math.min, math.abs;

function P.where()                                                   -- (what the controller would be moving in: nil, nothing of ours)
    if not H then return nil; end
    if H.walk_on then return 'setup'; end
    if H.open then return 'panel'; end
    if E.EDIT and E.EDIT.on then return 'edit'; end
    return nil;
end
function P.open() return P.where() ~= nil; end
function P.on(id) return P.active and P.cur == id; end
local function ring(dl, x, y, w, h)
    local q = 0.75 + 0.25 * math.sin(os.clock() * 5);
    DL.R(dl, x - 4, y - 4, x + w + 4, y + h + 4, U4(0, 0, 0, 0.9), 0, 0, 1);
    DL.R(dl, x - 3, y - 3, x + w + 3, y + h + 3, U4(1, 1, 1, q), 0, 0, 2);
end
-- One thing that can be pressed, drawn now -> what the controller asks of it: 'ok', for a slider also 'left' or 'right'
function P.item(id, kind, x, y, w, h, zone)
    if not P.open() then return nil; end
    P.nxt[#P.nxt + 1] = id;
    P.nat[id] = { x, y, x + w, y + h, kind, zone or 'body' };
    if P.on(id) then
        if P.scroll == id then P.scroll = nil; pcall(imgui.SetScrollHereY, 0.4); end
        pcall(ring, imgui.GetWindowDrawList(), x, y, w, h);
        local f = P.fire;
        if f and f[1] == id then P.fire = nil; return f[2]; end
    end
    return nil;
end
local function first(zone, near)                                     -- (the first one there; near: the nearest to that place)
    local best, bs = nil, nil;
    for _, id in ipairs(P.list) do
        local r = P.at[id];
        if r[6] == zone then
            if not near then return id; end
            local s = abs((r[1] + r[3]) / 2 - near[1]) + 2 * abs((r[2] + r[4]) / 2 - near[2]);
            if not bs or s < bs then best, bs = id, s; end
        end
    end
    return best;
end
local function rail() return 'grp' .. (H.grp or 1); end
local function tab() return 'sub' .. (H.grp or 1) .. '_' .. (H.pgs and H.pgs[H.grp] or 1); end
local function go(id) if id then P.cur, P.scroll = id, id; end end
local function step(w)                                               -- (the nearest one that way, in the same part of the window)
    local c = P.at[P.cur];
    local cy = (c[2] + c[4]) / 2;
    local best, bs = nil, nil;
    for _, id in ipairs(P.list) do
        local r = P.at[id];
        if id ~= P.cur and r[6] == c[6] then
            local dy = (r[2] + r[4]) / 2 - cy;
            local gap = max(0, max(r[1], c[1]) - min(r[3], c[3]));
            local side = max(0, max(r[2], c[2]) - min(r[4], c[4]));
            local fit, s = false, 0;
            if w == 'down' then fit, s = dy > 4 and r[2] >= c[4] - 4, dy + 2 * gap + 0.05 * abs(r[1] - c[1]);
            elseif w == 'up' then fit, s = dy < -4 and r[4] <= c[2] + 4, -dy + 2 * gap + 0.05 * abs(r[1] - c[1]);
            elseif w == 'right' then fit, s = r[1] >= c[3] - 2 and side <= (c[4] - c[2]), r[1] - c[3] + 3 * abs(dy);
            else fit, s = r[3] <= c[1] + 2 and side <= (c[4] - c[2]), c[1] - r[3] + 3 * abs(dy); end
            if fit and (not bs or s < bs) then best, bs = id, s; end
        end
    end
    return best;
end
local function page(by)                                              -- (L1, R1: the page before, the page after; on into the next group)
    local g, p = H.grp or 1, (H.pgs and H.pgs[H.grp] or 1) + by;
    if p < 1 then g = (g - 2) % #H.GROUPS + 1; p = #H.GROUPS[g][2]; elseif p > #H.GROUPS[g][2] then g = g % #H.GROUPS + 1; p = 1; end
    H.grp, H.pgs = g, H.pgs or {};
    H.pgs[g] = p;
    P.cur, P.want = nil, 'body';
end
function P.input(w)                                                  -- (one press: up / down / left / right / ok / back / lb / rb)
    local where, was = P.where(), P.active;
    if not where then return; end
    if P.now ~= where then P.now, P.cur, P.want = where, nil, nil; was = false; end
    P.active = true;
    if w == 'lb' or w == 'rb' then
        if where == 'panel' then page(w == 'rb' and 1 or -1);
        elseif where == 'setup' then local id = w == 'rb' and (P.at.w_next and 'w_next' or 'w_done') or 'w_back'; if P.at[id] then P.cur, P.fire = id, { id, 'ok' }; end end
        return;
    end
    local c = P.cur and P.at[P.cur];
    if not c or not was then                                         -- (the first press shows where it is)
        if not c then
            if where == 'panel' then P.cur = rail(); elseif where == 'setup' then P.cur = P.at.w_next and 'w_next' or P.at.w_done and 'w_done' or first('body'); else P.cur = first('body'); end
        end
        if w ~= 'back' then return; end
        c = P.cur and P.at[P.cur];
    end
    local zone = c and c[6] or 'body';
    if w == 'back' then
        if where == 'setup' then if P.at.w_back then P.cur, P.fire = 'w_back', { 'w_back', 'ok' }; end
        elseif where == 'edit' then if P.at.e_done then P.cur, P.fire = 'e_done', { 'e_done', 'ok' }; end
        elseif zone == 'rail' then H.open, P.active, P.cur = false, false, nil;
        else P.cur = rail(); end
        return;
    end
    if not c then return; end
    if zone == 'rail' then                                           -- (the groups on the left: one opens as you land on it)
        if w == 'up' or w == 'down' then
            H.grp = max(1, min(#H.GROUPS, (H.grp or 1) + (w == 'down' and 1 or -1))); P.cur = rail(); H.infront = 'settings';
        elseif w == 'ok' or w == 'right' then P.cur, P.want = nil, 'body'; end
        return;
    end
    if c[5] == 'slider' and (w == 'left' or w == 'right') then P.fire = { P.cur, w }; return; end
    if w == 'ok' then if c[5] ~= 'slider' then P.fire = { P.cur, 'ok' }; end return; end
    local to = step(w);
    if to then
        go(to);
        if zone == 'tabs' then P.fire = { to, 'ok' }; end            -- (a page opens as you land on it)
        return;
    end
    if where ~= 'panel' then return; end
    local here = { (c[1] + c[3]) / 2, (c[2] + c[4]) / 2 };
    if w == 'left' then P.cur = rail();
    elseif w == 'up' then go(zone == 'body' and P.at[tab()] and tab() or zone ~= 'top' and first('top', here) or nil);
    elseif w == 'down' then go(zone == 'top' and P.at[tab()] and tab() or zone ~= 'body' and first('body', here) or nil); end
end
function P.frame()                                                   -- (once a frame, before anything of ours is drawn)
    P.list, P.at, P.nxt, P.nat = P.nxt, P.nat, {}, {};
    local where = P.where();
    if not where then P.active, P.fire, P.cur, P.now, P.want = false, nil, nil, nil, nil; if C.NAV then C.NAV.held = nil; end return; end
    if P.want and #P.list > 0 then
        P.wait = (P.wait or 0) + 1;                                  -- (a page turned: its things are drawn by the frame after)
        if P.wait > 1 then P.wait = nil; go(first(P.want) or P.at[tab()] and tab() or rail()); P.want = nil; end
    elseif P.active and P.cur and not P.at[P.cur] and #P.list > 0 then   -- (what it was on is gone)
        P.lost = (P.lost or 0) + 1;
        if P.lost > 2 then P.lost = nil; P.cur = P.last and first('body', P.last) or (where == 'panel' and rail()) or first('body'); end
    else P.lost = nil; end
    local c = P.cur and P.at[P.cur]; if c then P.last = { (c[1] + c[3]) / 2, (c[2] + c[4]) / 2 }; end
    if P.fire and P.fire.t and os.clock() - P.fire.t > 0.5 then P.fire = nil; elseif P.fire then P.fire.t = P.fire.t or os.clock(); end
    local h = C.NAV and C.NAV.held;                                  -- (the D-pad held: it goes on)
    if h and os.clock() >= h.nxt then h.nxt = os.clock() + 0.09; P.input(h.w); end
    pcall(function()                                                 -- (the mouse moved: the ring goes until the next press)
        local mx, my = imgui.GetMousePos();
        if P.mx and abs(mx - P.mx) + abs(my - P.my) > 3 then P.active = false; end
        P.mx, P.my = mx, my;
    end);
end
function P.init(env, o) E, O, C, H, imgui, DL, U4 = env, o, env.C, o.hud, env.imgui, env.DL, env.U4; end
return P;
