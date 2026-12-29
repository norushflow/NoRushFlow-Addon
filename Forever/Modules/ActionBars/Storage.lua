local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
-- Keep /nrf ui restore as a read-only entry point for earlier profiles.
local storage = {}
UI.ActionStorage, ForeverBuddyUIActionStorage = storage, storage
function storage.OwnsAutomaticStorage() return false end
function storage.RestoreCharacter()
    local nrf = Project.rotationNamespace
    if nrf and nrf.loaded.bars then nrf.Bars.Open(true)
    elseif nrf then nrf.Toggle("bars") end
    return false
end
end)
