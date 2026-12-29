local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local L = UI.L
local classes = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER"}
function UI.RaidTest(argument)
    if InCombatLockdown() then UI.Message(L["Raid-Vorschau nur außerhalb des Kampfes."]); return end
    if argument == "off" then
        if UI.raidPreview then UI.raidPreview:Hide() end
        return
    end
    if not UI.raidAnchor then
        UI.Message(L["Gruppenfenster aktivieren: /nrf ui groupframes on"])
        return
    end
    local count = argument == "" and 20 or tonumber(argument)
    if not count or count < 1 or count > 40 or count ~= math.floor(count) then
        UI.Message(L["/nrf ui raidtest 1–40 (z. B. 10, 20, 25, 30, 40) · /nrf ui raidtest off"])
        return
    end
    local panel = UI.raidPreview
    if not panel then
        -- Bare preview cells at the live raid anchor; no window decoration.
        panel = CreateFrame("Frame", nil, UIParent)
        UI.raidPreview = panel
        -- Same corner as the live grid: top-right.
        panel:SetPoint("TOPRIGHT", UI.raidAnchor, "TOPRIGHT", 0, 0)
        panel:SetFrameStrata("DIALOG")
        panel.cells = {}
        for i=1,40 do
            local cell = CreateFrame("Frame", nil, panel)
            local size = UI.GroupCell
            cell:SetSize(size.width, size.height)
            local overlay = UI.CreateRaidCard(cell, size.width, size.height)
            local class = classes[(i-1)%#classes+1]
            UI.SetRaidClass(cell, RAID_CLASS_COLORS[class])
            local percent = 100 - ((i*7)%45)
            cell.health:SetMinMaxValues(0, 100)
            cell.health:SetValue(percent)
            local tank = i == 1 or i == 6
            local healer = class == "PRIEST" or class == "PALADIN" or class == "DRUID"
            cell.role:SetText(tank and "T" or healer and "+" or "")
            cell.name:SetFormattedText(i == 1 and "Crennhildur" or "Raid %02d", i)
            cell.percent:SetFormattedText("%d%%", percent)
            cell.percent:SetShown(percent < 100)
            local power = cell.power
            power:SetStatusBarColor(.15, .55, 1)
            power:SetValue(1)
            -- Static sample debuffs only; preview never registers live unit auras.
            cell.debuffIcons = {}
            for j, texture in ipairs({"Spell_Shadow_ShadowWordPain", "Spell_Frost_FrostNova", "Ability_Poisons"}) do
                local icon = overlay:CreateTexture(nil, "ARTWORK")
                icon:SetSize(10, 10)
                icon:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 3+(j-1)*11, 4)
                icon:SetTexture("Interface\\Icons\\"..texture)
                icon:SetTexCoord(.07, .93, .07, .93)
                cell.debuffIcons[j] = icon
            end
            panel.cells[i] = cell
        end
        panel:RegisterEvent("PLAYER_REGEN_DISABLED")
        panel:SetScript("OnEvent", function(self) self:Hide() end)
    end
    local scale = UI.RaidSlotScale(count)
    local step = UI.GroupCell
    local columns, rows = math.ceil(count / 5), math.min(5, count)
    panel:SetSize(((columns-1)*step.stepX + step.width)*scale, ((rows-1)*step.stepY + step.height)*scale)
    for i, cell in ipairs(panel.cells) do
        cell:SetScale(scale)
        UI.PlaceRaidCell(cell, panel, i)
        if i <= count then cell:Show() else cell:Hide() end
    end
    panel:Show()
end
end)
