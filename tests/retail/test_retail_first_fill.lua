-- Play test 89 (29.12.2026): a new character has bars 3 and 4 switched off. The layout step switched them on, WoW stored that, and
-- the bars stayed hidden until the next reload. "Fill the bars" waits for visible bars and gave up: "could not be filled completely".
-- Modelled after wow-ui-source (live): SetActionBarToggles only stores the choice. The bars follow in MultiActionBar_Update, which WoW calls
-- for a change made through its own options, for another page and after the loading screen. Computed, not seen in the game.
local open = dofile("tests/retail_screen.lua")
local NAMES = {"MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local function start(on, delay)
    local w = open({screen = {1920, 1200}, pixels = {3440, 1440}})
    local env = w.env
    w.begin()
    w.on, w.writes, w.combat = on, {}, false
    env.InCombatLockdown = function() return w.combat end
    env.GetActionBarToggles = function() return unpack(w.on, 1, 7) end
    env.SetActionBarToggles = function(...)
        local mask = {...}
        w.writes[#w.writes + 1] = mask
        if delay then env.C_Timer.After(delay, function() w.on = mask end) else w.on = mask end
    end
    function w.update() for i, name in ipairs(NAMES) do env[name].shown = w.on[i] and env.MainActionBar.shown end end
    w.update()
    env.C_CVar = {GetCVar = function() return "0" end, SetCVar = function() end}
    function w.layout()
        local n, ok, why = 0
        w.spaces.UI.ApplySetupLayout(function(...) n = n + 1 ok, why = ... end)
        for _ = 1, 40 do w.flush() end
        assert(n == 1, "answers " .. n)
        return ok, why
    end
    function w.shown() local list = {} for i, name in ipairs(NAMES) do list[i] = env[name]:IsShown() and "1" or "0" end return table.concat(list) end
    return w
end
local function new() return {true, false, false, false, false, false, false} end

-- The new character, with an answer of WoW at once and a moment later.
for _, delay in ipairs({false, .1}) do
    local w = start(new(), delay)
    assert(w.shown() == "1000000")
    assert(w.layout() == true)
    assert(#w.writes == 1, "one mask")
    assert(w.shown() == "1110000", "bars 2 to 4 after the layout step: " .. w.shown())
    w.update() assert(w.shown() == "1110000", "and WoW agrees with it")
end
-- The second click of the play test: the choice is stored already, the bars are still hidden.
do
    local w = start(new()) w.on = {true, true, true, false, false, false, false}
    assert(w.shown() == "1000000" and w.layout() == true and #w.writes == 0 and w.shown() == "1110000", w.shown())
end
-- Other bars keep their state, visible or not. A bar that is there already is not touched.
do
    local w = start({true, true, true, true, false, true, false})
    local touched for i = 1, 7 do w.env[NAMES[i]].SetShown = function() touched = true end end
    assert(w.layout() == true and #w.writes == 0 and not touched and w.shown() == "1111010")
end
-- WoW hides all of them itself (vehicle): they stay hidden and come back with WoW's own update.
do
    local w = start(new()) w.env.MainActionBar.shown = false w.update()
    assert(w.layout() == true and w.shown() == "0000000") w.env.MainActionBar.shown = true w.update() assert(w.shown() == "1110000")
end
-- WoW does not take the choice: still an error, and nothing is shown.
do
    local w = start(new()) w.env.SetActionBarToggles = function() end
    local ok, why = w.layout() assert(ok == false and type(why) == "string" and w.shown() == "1000000")
end
-- A fight before the answer: nothing is shown in combat, the step starts again afterwards.
do
    local w = start(new(), .1)
    local set = w.env.SetActionBarToggles w.env.SetActionBarToggles = function(...) set(...) w.combat = true end
    assert(w.layout() == false and w.shown() == "1000000") w.combat = false assert(w.layout() == true and w.shown() == "1110000")
end
print("first layout of a new character shows bars 2 to 4")
