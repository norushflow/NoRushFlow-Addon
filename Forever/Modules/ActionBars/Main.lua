local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B = NRF.Bars
function B.Profiles()
    local profiles = {}
    local class = NRF.RotationStore.Class()
    local library = B.Table(NRF.db.bars) and NRF.db.bars.library
    local shelf = B.Table(library) and library[class]
    local function add(label, profile)
        if B.Table(profile) and B.Table(profile.actions) then
            profiles[#profiles + 1] = {label = label, slots = profile.actions}
        end
    end
    if B.Table(shelf) then
        add(B.Call(UnitClass, "player") or class, shelf.default)
        add(NRF.L["Tank"], shelf.TANK)
        add(NRF.L["Heiler"], shelf.HEALER)
        add(NRF.L["Schaden"], shelf.DAMAGER)
    end
    add(NRF.L["Charaktere"], B.Table(NRF.char.actions) and NRF.char.actions[class])
    local slots = B.CharacterSlots()
    if slots then profiles[#profiles + 1] = {label = "UI", slots = slots} end
    return profiles
end
end)
