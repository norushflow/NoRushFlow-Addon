-- Zentrale #77, #52: enemies have stacked nameplates. Friendly players show only their name in the class colour, no health bar.
-- Friendly NPCs and minions have nothing; an account had NPC plates on before and the Retail list did not name that option.
-- Both clients read the three player options one by one (Blizzard_NamePlateUnitFrame.lua), under the same names.
local client = ONLY and ONLY({"Retail", "Forever"})[1] or "Forever"
local file = assert(io.open(client .. "/Modules/Setup/Welcome.lua"))
local text = file:read("*a") file:close()
local list = {}
for name, value in text:gmatch('\n%s*{"([%w_]+)", "([^"]*)"}') do
    assert(list[name] == nil or not name:find("^nameplate"), "twice: " .. name)
    list[name] = value
end
for name, want in pairs({nameplateShowEnemies = "1", nameplateShowFriendlyPlayers = "1",
    nameplateShowOnlyNameForFriendlyPlayerUnits = "1", nameplateUseClassColorForFriendlyPlayerUnitNames = "1", nameplateShowFriendlyPlayerMinions = "0",
    nameplateShowFriendlyNpcs = "0", nameplateStackingTypes = "AA"}) do
    assert(list[name] == want, client .. " " .. name .. " " .. tostring(list[name]))
end
print("nameplate preset " .. client .. " OK")
