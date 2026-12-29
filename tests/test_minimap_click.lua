-- Astra review of 28.12.2026, B8 and R4: the middle click on the minimap button with the meters switched off, and the first fight of the meters.
for _, client in ipairs({"Retail", "Forever"}) do for _, on in ipairs({false, true}) do
    local button, said, calls = nil, {}, 0
    local widget
    function widget()
        return setmetatable({}, {__index = function(_, k)
            if k == "CreateTexture" or k == "CreateMaskTexture" then return widget end
            if k == "SetScript" then return function(self, e, fn) self[e] = fn end end
            if k == "GetWidth" or k == "GetHeight" then return function() return 100 end end
            if k == "IsForbidden" then return function() return false end end
            return function() end
        end})
    end
    local env = setmetatable({Minimap = widget(), SlashCmdList = {}, print = function(t) said[#said + 1] = t end,
        CreateFrame = function(kind) local w = widget() if kind == "Button" then button = w end return w end}, {__index = _G})
    local nrf = {db = {enabled = {meters = on}, minimap = {angle = 220}}, loaded = {meters = on or nil}, L = setmetatable({}, {__index = function(_, k) return k end}),
        Style = {Color = setmetatable({}, {__index = function() return {1, 1, 1, 1} end}), Hex = function() return "" end}, Meters = {Toggle = function() calls = calls + 1 end}}
    local project = {client = client, Register = function(_, _, fn) fn("NoRushFlow", nrf) end, AuroraMenu = function(s) return s end, NativeMenu = function(s) return s end,
        Legacy = {Names = {[client] = {commands = {}, help = ""}}}, SetMinimapLogo = function() end}
    setfenv(assert(loadfile(client .. "/Modules/Menu/Core.lua")), env)("NoRushFlow", project)
    nrf.CreateMinimap()
    button.OnClick(button, "MiddleButton")
    assert(calls == (on and 1 or 0) and #said == (on and 0 or 1), client .. ": toggled " .. calls .. ", said " .. #said)
    assert(on or said[1]:find("Modul aktivieren", 1, true), said[1])
end end

-- "Only in combat": both windows stand beside bar 4 before the first fight begins, in both states of the setting.
local open = dofile("tests/retail_screen.lua")
for _, combatOnly in ipairs({true, false}) do
    local setup = open({screen = {1920, 1080}, pixels = {1920, 1080}})
    setup.begin() assert(setup.arrange())
    local game = open({screen = {1920, 1080}, pixels = {1920, 1080}, store = setup.store})
    local env, fighting = game.env, false
    env.C_DamageMeter = {GetCombatSessionFromType = function() end}
    env.Enum.DamageMeterType, env.Enum.DamageMeterSessionType = {DamageDone = 1, HealingDone = 2}, {Current = 1}
    env.C_CVar = {GetCVarBool = function() return false end}
    local M = game.spaces.NRF.Meters
    M.db.active, M.db.combatOnly = true, combatOnly
    assert(game.begin().LookPlaced())
    assert(#M.windows == 2 and M.windows[2]:IsShown() == not combatOnly, "built, and hidden outside combat")
    env.InCombatLockdown = function() return fighting end
    fighting = true game.fire("PLAYER_REGEN_DISABLED")
    local l, t, r, b = game.rect(env.MultiBarRight)
    for _, w in ipairs(M.windows) do
        assert(w:IsShown())
        local x, y, z, v = game.rect(w)
        assert(math.min(r, z) - math.max(l, x) <= 0 or math.min(b, v) - math.max(t, y) <= 0, "a meter lies over bar 4 in the first fight")
    end
    assert(math.abs(l - select(3, game.rect(M.windows[2])) - 10) < .1)
end
print("minimap click and first fight ok")
