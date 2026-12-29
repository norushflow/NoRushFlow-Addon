-- Astra review of 28.12.2026, F2: the first setup of an account that never chose its modules, through the real window and the real handlers,
-- up to the reload. "Off" is a choice and stays. Computed, not seen in the game.
local _, foreverOpen = dofile("tests/forever_scenes.lua")
local retailOpen = dofile("tests/retail_screen.lua")
local function open(client, choice, before)
    local x = {timers = {}, options = {env = {}}}
    x.options.saved = function(db)
        if before then for key, value in pairs(before.db) do db[key] = value end
        elseif choice == "none" then db[client].buddy.enabled.bars = nil
        else db[client].buddy.enabled.bars = choice end
        x.db = db
    end
    if before then x.options.env.NoRushFlowCharDB = before.char end
    if client == "Retail" then x.options.screen, x.options.pixels = {1920, 1200}, {3440, 1440} x.w = retailOpen(x.options) x.w.begin()
    else x.w = foreverOpen("menu", x.options) end
    local env = x.w.env
    x.char, x.N, x.UI = env.NoRushFlowCharDB, x.w.spaces.NRF, x.w.spaces.UI
    env.InCombatLockdown = function() return x.combat == true end
    env.C_Timer.After = function(_, fn) x.timers[#x.timers + 1] = fn end
    function x.later() for _ = 1, 60 do local fn = table.remove(x.timers, 1) if not fn then return end pcall(fn) end end
    function x.show() x.UI.ShowWelcome(true) x.p = assert(x.UI.welcome) x.flow = x.p.flow end
    function x.says(text) for _, r in ipairs(x.p.rows) do if r.text.shown and r.text.text:find(text, 1, true) then return true end end return false end
    return x
end
local function click(b) assert(b.enabled ~= false and b:IsVisible(), "cannot be clicked: " .. tostring(b.text0)) b.scripts.OnClick(b, "LeftButton") end

for _, client in ipairs({"Forever", "Retail"}) do
    for _, way in ipairs({"next", "all"}) do
        local x = open(client, "none")
        local enabled = x.db[client].buddy.enabled
        assert((enabled.bars == nil) == (client == "Forever"), client .. ": the missing choice was written down as " .. tostring(enabled.bars))
        x.show()
        assert(client == "Retail" or x.N.Bars.state == nil and not x.N.loaded.bars, "looking at the window is no click")
        x.UI.ApplySetupLayout = function(finish) finish(true) end
        click(way == "next" and x.p.next or x.p.main)
        assert(enabled.bars == true and x.N.loaded.bars and type(x.N.Bars.state) == "table", client .. " " .. way .. ": the click did not start the bars")
        local _, why = x.N.Bars.Clear.Look(false)
        assert(why ~= "busy", "clearing is still blocked")
        if way == "all" then assert(x.N.Bars.state.setupOpen, "the click is noted for the reload") end
        -- The reload: the module is there by itself and still knows what it was asked for.
        local y = open(client, nil, {db = x.db, char = x.char})
        assert(y.N.loaded.bars and type(y.N.Bars.state) == "table" and y.N.Bars.state == y.char[client].buddy.barAssistant, "gone after the reload")
        if way == "all" then assert(y.N.Bars.state.setupOpen) end
    end
    -- In combat nothing starts. The button of the page does it afterwards.
    if client == "Forever" then
        local x = open(client, "none") x.show() x.combat = true click(x.p.next) assert(not x.N.loaded.bars)
        x.combat = false x.p.Paint() click(x.p.main) assert(x.N.loaded.bars and x.flow.State("clear") == nil, "only started, nothing cleared")
    end
    -- Switched off on purpose: stays off, and every page that needs the bars says so and how to change it.
    local x = open(client, false) x.show()
    x.UI.ApplySetupLayout = function(finish) finish(true) end
    click(x.p.next) assert(x.flow.Step() == "clear" and x.says("switched off in NoRushFlow") and x.p.main.enabled == false)
    x.flow.Skip() x.flow.Skip() assert(x.flow.Step() == "bars" and x.says("switched off in NoRushFlow") and x.p.main.enabled == false)
    while x.flow.CanBack() do x.flow.Back() end click(x.p.main) x.later()
    local state, result = x.flow.State("bars")
    assert(x.flow.Step() == "done" and state == "failed" and result.bars == "off" and x.says("switched off in NoRushFlow"))
    assert(x.db[client].buddy.enabled.bars == false and not x.N.loaded.bars and x.N.Bars.state == nil, "a deliberate off was overruled")
    -- Control: switched on is used as it is.
    local z = open(client, true) z.show() click(z.p.next) assert(z.N.loaded.bars and not z.says("switched off"))
end
print("first setup ok")
