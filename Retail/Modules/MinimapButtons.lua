local _, NRF = ...
-- Use the existing strip and placement. Only the noninteractive backing differs.
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
if not config or not config.account or not config.account.ui or config.account.ui.blizzardSkin == false then
    NRF.CreateMinimapBar(UI, config)
    return
end
local look = UI.LookStyle
if look then
    local rim, inset = look.Color.mapEdge, look.menu.Color.inset
    NRF.CreateMinimapBar(UI, config, {
        palette = {rimSoft = rim, mint = look.look.gold, sunken = inset, surface = look.menu.Color.background},
        buttonPlate = function(button)
            local plate = button:CreateTexture(nil, "BACKGROUND", nil, -3)
            plate:SetAllPoints(button)
            plate:SetColorTexture(inset[1], inset[2], inset[3], .55)
            return look.Border(button, rim, "BORDER")
        end,
        barPlate = function() end,
        -- Below the map in the Forever arrangement, above it while the map stands at the bottom.
        anchor = function(bar)
            local ratio = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local placed = UI.LookPlaced()
            bar:SetScale((placed and .84 or 1) * ratio)
            bar:ClearAllPoints()
            if placed then bar:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -8)
            else bar:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 5) end
        end,
    })
    return
end
NRF.CreateMinimapBar(UI, config, {
    barPlate = function(bar)
        local p = NRF.AuroraMenu(UI.Style).Palette
        local fill = bar:CreateTexture(nil, "BACKGROUND", nil, -6)
        fill:SetAllPoints(bar)
        local c = p.plate or p.surface
        fill:SetColorTexture(c[1], c[2], c[3], .9)
        UI.Style.Border(bar, p.rimSoft, "BORDER")
    end,
})
end)
