
local recent = { mfact = 0.66, perWorkspace = 3, lastWorkspace = 10, stamps = {}, clock = 0 }

local function touch(address)
    recent.clock = recent.clock + 1
    recent.stamps[address] = recent.clock
end

local function stampOf(w)
    return w and recent.stamps[w.address] or 0
end

local function isRecentLayout()
    return hl.get_config("general.layout") == "lua:recent"
end

local function tiledWindows(id)
    local list = {}
    for _, w in ipairs(hl.get_workspace_windows(id)) do
        if w.mapped and not w.floating then
            if not recent.stamps[w.address] then
                touch(w.address)
            end
            table.insert(list, w)
        end
    end
    table.sort(list, function(a, b) return stampOf(a) > stampOf(b) end)
    return list
end

local function moveTo(w, id)
    hl.dispatch(hl.dsp.window.move({ workspace = id, follow = false, window = w }))
end

local function rebalance()
    for id = 1, recent.lastWorkspace - 1 do
        local here = tiledWindows(id)
        for i = #here, recent.perWorkspace + 1, -1 do
            moveTo(here[i], id + 1)
        end
        if #here < recent.perWorkspace then
            local following = tiledWindows(id + 1)
            for i = 1, math.min(recent.perWorkspace - #here, #following) do
                moveTo(following[i], id)
            end
        end
    end
end

local function later(ms, fn)
    return hl.timer(fn, { timeout = ms, type = "oneshot" })
end

hl.layout.register("recent", {
    recalculate = function(ctx)
        local targets = {}
        for _, t in ipairs(ctx.targets) do
            if t.window and not recent.stamps[t.window.address] then
                touch(t.window.address)
            end
            table.insert(targets, t)
        end
        table.sort(targets, function(a, b) return stampOf(a.window) > stampOf(b.window) end)
        local a, n = ctx.area, #targets
        for i, t in ipairs(targets) do
            if n == 1 then
                t:place(a)
            elseif i == 1 then
                t:place({ x = a.x, y = a.y, w = a.w * recent.mfact, h = a.h })
            else
                local h = a.h / (n - 1)
                t:place({ x = a.x + a.w * recent.mfact, y = a.y + (i - 2) * h, w = a.w * (1 - recent.mfact), h = h })
            end
        end
    end,
    layout_msg = function(ctx, msg)
        local delta = msg:match("^mfact%s+([%+%-]?[%d%.]+)$")
        if delta then
            recent.mfact = math.min(0.85, math.max(0.3, recent.mfact + tonumber(delta)))
            return true
        end
        if msg == "refresh" then
            return true
        end
        if msg == "promote" or msg == "swapwithmaster" then
            local w = hl.get_active_window()
            if w and not w.floating then
                touch(w.address)
            end
            return true
        end
        return false
    end,
})

hl.on("window.open", function(w)
    if not w or not isRecentLayout() then
        return
    end
    local address = w.address
    later(100, function()
        local now = hl.get_window("address:" .. address)
        if now and now.mapped and not now.floating and now.workspace and not now.workspace.special and now.workspace.id ~= 1 then
            hl.dispatch(hl.dsp.window.move({ workspace = 1, follow = true, window = now }))
        end
        rebalance()
    end)
end)

hl.on("window.close", function(w)
    if w then
        recent.stamps[w.address] = nil
    end
    if isRecentLayout() then
        later(100, function() rebalance() end)
    end
end)

local switcher = { active = false, index = 1, list = {}, note = nil }

local function mruWindows()
    local list = {}
    for _, w in ipairs(hl.get_windows({ mapped = true })) do
        if w.workspace and not w.workspace.special and not w.hidden then
            table.insert(list, w)
        end
    end
    table.sort(list, function(a, b) return a.focus_history_id < b.focus_history_id end)
    return list
end

local function stepSwitcher(step)
    if not switcher.active then
        switcher.list = mruWindows()
        if #switcher.list < 2 then
            return
        end
        switcher.active = true
        switcher.index = 1
    end
    switcher.index = (switcher.index - 1 + step) % #switcher.list + 1
    local w = switcher.list[switcher.index]
    if switcher.note then
        switcher.note:dismiss()
    end
    switcher.note = hl.notification.create({
        text = switcher.index .. "/" .. #switcher.list .. "   " .. w.class .. "  —  " .. w.title:sub(1, 60),
        timeout = 10000,
    })
end

local function commitSwitcher()
    if not switcher.active then
        return
    end
    switcher.active = false
    if switcher.note then
        switcher.note:dismiss()
        switcher.note = nil
    end
    local w = switcher.list[switcher.index]
    if not w or switcher.index == 1 then
        return
    end
    if isRecentLayout() and not w.floating then
        if w.workspace and w.workspace.id ~= 1 then
            hl.dispatch(hl.dsp.window.move({ workspace = 1, follow = true, window = w }))
        end
        hl.dispatch(hl.dsp.focus({ window = w }))
        hl.dispatch(hl.dsp.layout("promote"))
        rebalance()
    else
        hl.dispatch(hl.dsp.focus({ window = w }))
    end
end

local function focusOrNextWorkspace(dir)
    local before = hl.get_active_window()
    hl.dispatch(hl.dsp.focus({ direction = dir }))
    local after = hl.get_active_window()
    if not after or (before and before.address == after.address) then
        hl.dispatch(hl.dsp.focus({ workspace = dir == "r" and "r+1" or "r-1" }))
    end
end

local function moveOrNextWorkspace(dir)
    local w = hl.get_active_window()
    if not w then
        return
    end
    local x, y, ws = w.at.x, w.at.y, w.workspace and w.workspace.id
    hl.dispatch(hl.dsp.window.move({ direction = dir }))
    local now = hl.get_active_window()
    if now and now.at.x == x and now.at.y == y and now.workspace and now.workspace.id == ws then
        hl.dispatch(hl.dsp.window.move({ workspace = dir == "r" and "r+1" or "r-1" }))
    end
end

hl.bind("ALT + Tab", function() stepSwitcher(1) end, { description = "Window: Switch to recent (release Alt to pick)" })
hl.bind("ALT + SHIFT + Tab", function() stepSwitcher(-1) end)
hl.bind("ALT_L", commitSwitcher, { ignore_mods = true, transparent = true, release = true })

local function recentMove(dir, w)
    w = w or hl.get_active_window()
    if not w or w.floating or not w.workspace or w.workspace.special then
        return
    end
    local id = w.workspace.id
    local here = tiledWindows(id)
    local pos
    for i, x in ipairs(here) do
        if x.address == w.address then
            pos = i
        end
    end
    if not pos then
        return
    end
    local target, targetWs
    if dir == "l" then
        if pos > 1 then
            target = here[1]
        elseif id > 1 then
            local previous = tiledWindows(id - 1)
            target, targetWs = previous[#previous], id - 1
        end
    elseif dir == "r" then
        if pos == 1 then
            target = here[2]
        else
            target, targetWs = tiledWindows(id + 1)[1], id + 1
        end
    elseif dir == "u" then
        if pos > 2 then
            target = here[pos - 1]
        end
    elseif dir == "d" then
        if pos >= 2 then
            target = here[pos + 1]
        end
    end
    if not target then
        return
    end
    recent.stamps[w.address], recent.stamps[target.address] = recent.stamps[target.address], recent.stamps[w.address]
    if targetWs then
        moveTo(target, id)
        hl.dispatch(hl.dsp.window.move({ workspace = targetWs, follow = true, window = w }))
        hl.dispatch(hl.dsp.focus({ window = w }))
    end
    hl.dispatch(hl.dsp.layout("refresh"))
end

local function moveWindow(dir)
    if isRecentLayout() then
        recentMove(dir)
    elseif dir == "l" or dir == "r" then
        moveOrNextWorkspace(dir)
    else
        hl.dispatch(hl.dsp.window.move({ direction = dir }))
    end
end

for _, side in ipairs({ { "Left", "l" }, { "Right", "r" } }) do
    hl.unbind("SUPER + " .. side[1])
    hl.bind("SUPER + " .. side[1], function() focusOrNextWorkspace(side[2]) end,
        { description = "Window: Focus " .. side[1]:lower() .. ", past the edge to the next workspace" })
end

for _, side in ipairs({ { "Left", "l" }, { "Right", "r" }, { "Up", "u" }, { "Down", "d" } }) do
    hl.unbind("SUPER + SHIFT + " .. side[1])
    hl.bind("SUPER + SHIFT + " .. side[1], function() moveWindow(side[2]) end,
        { description = "Window: Move " .. side[1]:lower() .. ", past the edge to the next workspace" })
end

local layouts = {
    { name = "Recent", config = { general = { layout = "lua:recent" } } },
    { name = "Main 2/3", config = { general = { layout = "master" }, master = { orientation = "left", mfact = 0.66 } } },
    { name = "Centered", config = { general = { layout = "master" }, master = { orientation = "center", mfact = 0.5 } } },
    { name = "Scrolling", config = { general = { layout = "scrolling" } } },
    { name = "Dwindle", config = { general = { layout = "dwindle" } } },
}
local currentLayout = 1

hl.config({
    master = { new_status = "slave", slave_count_for_center_master = 2, center_master_fallback = "left" },
    scrolling = { column_width = 0.5, explicit_column_widths = "0.333, 0.5, 0.667, 1.0" },
})
hl.config(layouts[currentLayout].config)

local function cycleLayout(step)
    currentLayout = (currentLayout - 1 + step) % #layouts + 1
    hl.config(layouts[currentLayout].config)
    hl.notification.create({ text = "Layout: " .. layouts[currentLayout].name, timeout = 1500 })
    if isRecentLayout() then
        later(100, function() rebalance() end)
    end
end

local function resizeMain(sign)
    local layout = hl.get_config("general.layout")
    if layout == "master" or layout == "lua:recent" then
        hl.dispatch(hl.dsp.layout("mfact " .. sign .. "0.05"))
    elseif layout == "scrolling" then
        hl.dispatch(hl.dsp.layout("colresize " .. sign .. "conf"))
    else
        hl.dispatch(hl.dsp.layout("splitratio " .. sign .. "0.1"))
    end
end

hl.unbind("SUPER + Semicolon")
hl.unbind("SUPER + Apostrophe")
hl.bind("SUPER + CTRL + Space", function() cycleLayout(1) end, { description = "Window: Next layout" })
hl.bind("SUPER + CTRL + SHIFT + Space", function() cycleLayout(-1) end, { description = "Window: Previous layout" })
hl.bind("SUPER + Semicolon", function() resizeMain("-") end, { repeating = true, description = "Window: Shrink main area / column" })
hl.bind("SUPER + Apostrophe", function() resizeMain("+") end, { repeating = true, description = "Window: Grow main area / column" })
hl.bind("SUPER + Backslash", hl.dsp.layout("swapwithmaster"), { description = "Window: Swap with main" })
