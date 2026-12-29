local _, Project = ...
-- Stealth shows page 7 of the main bar, slots 73 to 84 (SpellShapeshiftForm 30, bonus bar 1). Planned like in Retail from version 4 of
-- the matrix on: bar 1 again, with the spells that only work there (B.stealthSpells, G.Stealth, zentrale #80).
Project.Register("Forever", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
if not T or not B.Keypad then return end
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
B.labels.stealthPage = B.labels.stealthPage or tr("Verstohlenheit", "Stealth")

function T.StealthPage()
    if NRF.RotationStore.Class() ~= "ROGUE" or T.GridVersion() < 4 then return end
    local seen = B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad.stealthPage
    local index = C_ActionBar and C_ActionBar.GetBonusBarIndexForSlot
    if seen and seen ~= 7 or index and B.Call(index, 73) ~= 7 then return end
    return B.Keypad.Grid.Learned(1784) and 7 or nil
end

-- Which page stealth really shows. Reads only, so it may run in combat too. Another page than 7 ends the plan above.
local function look()
    if NRF.RotationStore.Class() ~= "ROGUE" or B.Call(IsStealthed) ~= true or not B.Table(B.state) or not B.Table(B.state.keypad) then return end
    local api = C_ActionBar or {}
    if B.Call(api.HasBonusActionBar or HasBonusActionBar) ~= true then return end
    for _, key in ipairs({"HasVehicleActionBar", "HasOverrideActionBar", "HasTempShapeshiftActionBar", "HasPossessBar", "HasExtraActionBar"}) do
        local check = api[key] or _G[key]
        if check and B.Call(check) ~= false then return end
    end
    local offset = B.Call(api.GetBonusBarOffset or GetBonusBarOffset)
    if B.Number(offset) and offset > 0 then B.state.keypad.stealthPage = offset+6 end
end
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "UPDATE_BONUS_ACTIONBAR")
events:SetScript("OnEvent", function() if C_Timer and C_Timer.After then C_Timer.After(.3, function() pcall(look) end) end end)
B.StealthLook = look
end)
