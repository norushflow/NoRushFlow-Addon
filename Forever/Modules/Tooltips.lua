local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
local Color, look = Style.Color, Style.look
-- The ground and the edge of the tooltips in the menus (LookKit.lua), so that all of them are the same.
local GROUND, EDGE = look and {.055, .059, .047, .96} or Color.inset, look and {.91, .8, .553, .45} or Color.bronze
local skins = setmetatable({}, {__mode="k"})
local tooltipNames = {"GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2"}
if look then
    -- The other tooltips of the client: friends list, quest log, settings, group finder, reputation, unit names in the world.
    for _, name in ipairs({"FriendsTooltip", "GameSmallHeaderTooltip", "GameNoHeaderTooltip", "QuickKeybindTooltip", "SettingsTooltip",
        "NamePlateTooltip", "ReputationParagonTooltip", "WorldMapTooltip", "PerksProgramTooltip", "BattlePetTooltip", "FloatingBattlePetTooltip"}) do
        tooltipNames[#tooltipNames+1] = name
    end
end
local function calm(nineSlice)
    if not nineSlice:IsForbidden() then nineSlice:SetAlpha(0) end
end

function UI.SkinTooltip(tooltip)
    if not tooltip then return end
    -- Never read tooltip contents or touch forbidden/private aura tooltips.
    pcall(function()
        if tooltip:IsForbidden() then return end
        local skin = skins[tooltip]
        if not skin then
            skin = UI.Panel(tooltip, 1, 1)
            skin:SetAllPoints(tooltip)
            skin:SetBackdropColor(unpack(GROUND))
            skin:SetBackdropBorderColor(unpack(EDGE))
            skin:EnableMouse(false)
            skins[tooltip] = skin
            tooltip:HookScript("OnShow", function() UI.SkinTooltip(tooltip) end)
        end
        -- One by one: what the client restricts in combat must not leave the other half in Blizzard's look.
        if tooltip.NineSlice then pcall(calm, tooltip.NineSlice) end
        pcall(function() skin:SetFrameLevel(math.max(0, tooltip:GetFrameLevel()-1)) end)
    end)
end

-- All tooltips inherit these font objects, in and out of combat. The life line of units follows the bars of the HUD.
local dressed
local function dressShared()
    if dressed or not look then return end
    dressed = true
    for name, size in pairs({GameTooltipHeaderText = 16, GameTooltipText = 14, GameTooltipTextSmall = 12}) do
        local font = _G[name]
        if font then pcall(Style.Face, font, size) end
    end
    UI.Foreign(_G.GameTooltipStatusBar, function(bar)
        Style.Bar(bar)
        bar:SetHeight(3)
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(bar)
        track:SetColorTexture(unpack(look.track))
    end)
end

-- Tooltips of the micro menu: Shared/Modules/MenuTooltip.lua. What a high one must not cover:
local function hookMenuTooltip()
    if not look then return end
    NRF.InstallMenuTooltip(UI.Public, function()
        return {UI.QuestSummaryFrame and UI.QuestSummaryFrame() or false, _G.NoRushFlowForeverGuide or false,
            _G.ZGV and _G.ZGV.Frame or false}
    end)
end

function UI.InstallTooltips()
    dressShared()
    hookMenuTooltip()
    for _, name in ipairs(tooltipNames) do UI.SkinTooltip(_G[name]) end
    if not UI.tooltipStyleHooked and type(SharedTooltip_SetBackdropStyle)=="function" then
        UI.tooltipStyleHooked = true
        hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tooltip)
            if skins[tooltip] then UI.SkinTooltip(tooltip) end
        end)
    end
end

function UI.ShowUnitTooltip(frame, defaultAnchor)
    if not GameTooltip then return end
    pcall(function()
        if GameTooltip:IsForbidden() then return end
        if defaultAnchor then
            GameTooltip_SetDefaultAnchor(GameTooltip, frame)
        else
            GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        end
        GameTooltip:SetUnit(frame.unit)
    end)
end
function UI.HideUnitTooltip()
    if not GameTooltip then return end
    pcall(function()
        if not GameTooltip:IsForbidden() then GameTooltip:Hide() end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function()
    if UI.started then UI.InstallTooltips() end
end)
end)
