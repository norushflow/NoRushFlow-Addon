local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF, config)
-- The old HUD kept a second snapshot even when the tools module was disabled.
function NRF.Bars.CharacterSlots()
    local ui = config.character.ui
    local actions = type(ui) == "table" and ui.actions
    if type(actions) == "table" and type(actions.slots) == "table" then return actions.slots end
end
end)
