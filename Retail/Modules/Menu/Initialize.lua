local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
function NRF.Initialize()
    NRF.db.enabled = NRF.db.enabled or {}
    NRF.db.clock, NRF.db.schedule = nil, nil
    NRF.db.enabled.clock, NRF.db.enabled.schedule = nil, nil
    NRF.db.minimap = NRF.db.minimap or {angle=220}
    NRF.db.minimap.angle = tonumber(NRF.db.minimap.angle) or 220
    NRF.loaded = {}
    for _,module in ipairs(NRF.modules) do
        NRF.db[module.key] = NRF.db[module.key] or {}
        if NRF.db.enabled[module.key]==nil then NRF.db.enabled[module.key]=true end
        if NRF.db.enabled[module.key] then
            NRF[module.loader]()
            NRF.loaded[module.key] = true
        end
    end
    SlashCmdList.NRFMENU=function(input)
        local command=(input or ""):match("^%s*(.-)%s*$"):lower()
        local aliases={chars="characters",charaktere="characters",tiefen="delves",omnium="omnium",
            meter="meters",schadensmeter="meters",bars="bars",leisten="bars",aktionsleisten="bars",ring="rings",ringe="rings"}
        if Project.retailDungeonTransmog then aliases.transmog="transmog" end
        for _, module in ipairs(NRF.modules) do
            if module.key == aliases[command] then
                if module.key=="bars" then return NRF.Toggle("bars") end
                return NRF.OpenModule(module)
            end
        end
        NRF.Toggle()
    end
end
events:SetScript("OnEvent",function()
    NRF.InitializeRotation()
    NRF.CreateMinimap()
    if NRF.loaded.delves then NRF.StartLayout() end
    events:UnregisterEvent("PLAYER_LOGIN")
end)
end)
