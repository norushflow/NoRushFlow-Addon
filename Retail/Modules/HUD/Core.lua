local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local uiCharacter = config.character.ui
local addonName, UI = ...
local L = UI.L
local Style = UI.Style
UI.VERSION = C_AddOns.GetAddOnMetadata(addonName, "Version")
-- Private test packages carry an ID behind the release version. The setup only asks again for a new release.
UI.RELEASE = UI.VERSION and UI.VERSION:gsub("%-test%..*$", "") or nil
-- Setup acknowledgement belongs to this character, not the account layout.
function UI.GetCharacterSettings()
    return uiCharacter
end
function UI.Public(value)
    return not (issecretvalue and issecretvalue(value))
end
-- True while the arrangement of Forever is the active Edit Mode layout (zentrale #52). Until then, and with "Design: bisher",
-- everything keeps its earlier place. Once seen it holds until the next reload.
local lookPlaced
function UI.LookPlaced()
    if not lookPlaced and UI.LookStyle and NRF.LookLayout and UI.ActiveEditLayout then
        lookPlaced = NRF.LookLayout.Is(UI.ActiveEditLayout())
    end
    return lookPlaced or false
end
-- Auch Methoden-/Feldauflösung fremder Frames gehört in den Schutzblock.
-- One shared function: a new one per call was a main source of short-lived memory (#13).
local function shielded(frame, action)
    local forbidden = frame:IsForbidden()
    if not UI.Public(forbidden) or forbidden then error("forbidden") end
    return action(frame)
end
function UI.Foreign(frame, action)
    if not UI.Public(frame) or not frame then return false end
    return pcall(shielded, frame, action)
end
function UI.Text(parent, size, point, relative, x, y, color, flags)
    local text = Style.Text(parent, size, color, flags)
    text:SetPoint(point, relative or parent, point, x or 0, y or 0)
    return text
end
function UI.Panel(parent, width, height)
    -- Anchored panels can inherit secret dimensions (especially tooltips).
    -- Solid textures need no size reads or Backdrop OnSizeChanged arithmetic.
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(width, height)
    Style.Panel(panel)
    return panel
end
function UI.StyleStatusBar(bar)
    bar:SetStatusBarTexture(Style.WHITE)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetColorTexture(unpack(Style.Color.inset))
end
local fadeTexture = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\UnitFade.tga"
function UI.StyleFadedBar(status, withTrack, texture)
    -- Standard secondary resources (including Brewmaster Stagger) use the
    -- same flat inset as the HUD. No mask, gradient or colour over the fill.
    -- The caller still owns the full length, class colour, values and events.
    local k = UI.Kompakt
    if withTrack and not texture and k and k.pal and k.pal.gauge then
        status:SetStatusBarTexture(Style.WHITE)
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetColorTexture(unpack(k.pal.gauge))
        k.Rim(status, k.pal.rim, "OVERLAY", 1)
        return
    end
    texture = texture or fadeTexture
    status:SetStatusBarTexture(Style.WHITE)
    -- The mask stays on the fixed bar geometry as the native fill changes.
    local mask = status:CreateMaskTexture()
    mask:SetAllPoints(status)
    mask:SetTexture(texture, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    status:GetStatusBarTexture():AddMaskTexture(mask)
    if withTrack then
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetTexture(texture)
    end
    return mask
end
function UI.Message(text)
    print(Style.Hex(Style.Color.gold) .. "NoRushFlow:|r " .. text)
end
function UI.Anchor(frame, key, point, x, y, relative, relativePoint)
    frame:ClearAllPoints()
    local position = uiDB.positions[key]
    if position then
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", position.x, position.y)
    else
        frame:SetPoint(point, relative or UIParent, relativePoint or point, x, y)
    end
end
local questAnchorPending, anchoringQuest
local function anchorQuestDialog(frame)
    if anchoringQuest then return end
    anchoringQuest = true
    UI.Foreign(frame, function(dialog)
        if InCombatLockdown() and dialog:IsProtected() then
            questAnchorPending = true
            return
        end
        local inset = -250 / dialog:GetScale()
        local horizontalOffset = inset - dialog:GetWidth()
        dialog:ClearAllPoints()
        dialog:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", horizontalOffset, inset)
        questAnchorPending = nil
    end)
    anchoringQuest = false
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD",
    "GROUP_ROSTER_UPDATE", "ADDON_LOADED", "EDIT_MODE_LAYOUTS_UPDATED", "PET_BATTLE_CLOSE", "PLAYER_SPECIALIZATION_CHANGED",
}) do
    events:RegisterEvent(event)
end

-- Blizzard can apply its own Edit-Mode/bar layout after our handler has already
-- run, which leaves the bars misplaced until the next layout pass (previously
-- the end of the first fight). Reapply shortly after zone, scale and roster
-- changes, but only outside combat.
local REAPPLY = {
    PLAYER_ENTERING_WORLD = true,
    GROUP_ROSTER_UPDATE = true,
    UI_SCALE_CHANGED = true,
    DISPLAY_SIZE_CHANGED = true,
    PET_BATTLE_CLOSE = true, -- the game restores its own minimap column after a pet battle
    -- The game places every frame of the layout again, in its own handler and perhaps after ours. A specialization brings its
    -- layout without a layout event: the buffs then stood wrong until the Edit Mode was opened and closed (zentrale #80).
    EDIT_MODE_LAYOUTS_UPDATED = true,
    PLAYER_SPECIALIZATION_CHANGED = true,
}
function UI.ReapplySoon()
    for _, delay in ipairs({0, 0.6, 2}) do
        C_Timer.After(delay, function()
            if UI.started and not InCombatLockdown() then UI.ApplyLayout() end
        end)
    end
end

local raidState
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
    if event == "PLAYER_LOGIN" then
        uiDB.positions = uiDB.positions or {}
        uiDB.positions.chat = nil -- Retire only the unused addon chat anchor.
        UI.ReportEditLayoutResult()
        if uiDB.enabled == false then return end
        if InCombatLockdown() then UI.pendingStart = true; return end
        UI.Start()
    elseif event == "PLAYER_REGEN_ENABLED" and UI.pendingStart then
        UI.pendingStart = nil
        UI.Start()
    elseif event == "ADDON_LOADED" then
        -- Nachgeladenes Blizzard_EditMode: Schließen-Hook einmalig nachziehen.
        if UI.started then UI.WatchEditMode() end
    elseif UI.started and not InCombatLockdown() then
        if event == "PLAYER_REGEN_ENABLED" and questAnchorPending then
            anchorQuestDialog(QuestFrame)
            anchorQuestDialog(GossipFrame)
        end
        if event == "GROUP_ROSTER_UPDATE" then
            UI.QueueNativeGroupMask()
            UI.PositionRaid()
            local raid = (IsInRaid and IsInRaid()) and true or false
            if raid == raidState then return end
            raidState = raid
        end
        UI.ApplyLayout()
        if REAPPLY[event] then UI.ReapplySoon() end
    end
end)
function UI.Start()
    if UI.started then return end
    if not uiDB.rightEdge046 then
        uiDB.positions.minimap=nil
        uiDB.rightEdge046=true
    end
    if not uiDB.bossFocusLayout018 then
        local bossPosition = uiDB.positions.bosses
        if bossPosition then bossPosition.x = bossPosition.x - 360 end
        uiDB.positions.focus = nil
        uiDB.bossFocusLayout018 = true
    end
    if not uiDB.bossFocusLayout019 then
        for _, key in ipairs({"bosses", "focus"}) do
            local position = uiDB.positions[key]
            if position then position.y = position.y - 100 end
        end
        uiDB.bossFocusLayout019 = true
    end
    if not uiDB.combatLayout024 then
        -- Retain the previous group row's height as the centre layout origin.
        local group = uiDB.positions.group
        if group then
            uiDB.positions.combatOrigin = {x=group.x, y=group.y-7}
        end
        for _, key in ipairs({"player", "target", "group", "actions1", "actions2", "actions3"}) do
            uiDB.positions[key] = nil
        end
        uiDB.combatLayout024 = true
    end
    if not uiDB.upperUnits026 then
        uiDB.positions.player = nil
        uiDB.positions.target = nil
        uiDB.upperUnits026 = true
    end
    if not uiDB.combatOffset028 then
        -- Stored positions are absolute; relative attachments follow the block
        -- automatically and must not receive the offset a second time.
        for _, key in ipairs({"combatOrigin", "player", "target", "group", "actions1", "actions2", "actions3"}) do
            local position = uiDB.positions[key]
            if position then position.y = position.y + 10 end
        end
        uiDB.combatOffset028 = true
    end
    if not uiDB.actionTop047 then
        for _,key in ipairs({"actions1","actions2","actions3"}) do
            local position=uiDB.positions[key]
            if position then position.y=position.y+5 end
        end
        uiDB.actionTop047=true
    end
    UI.CreateUnits()
    if UI.CreateNameplateQuestProgress then UI.CreateNameplateQuestProgress() end
    if UI.CreateNameplates then UI.CreateNameplates() end
    if UI.CreateHelpTips then UI.CreateHelpTips() end
    UI.CreateLayout()
    UI.ApplyLayout()
    if UI.LookStyle and uiDB.blizzardSkin ~= false and UI.StartNativeLook then UI.StartNativeLook() end
    UI.started = true
    if UI.StartGuide then UI.StartGuide() end
    UI.Foreign(QuestFrame, function(dialog)
        dialog:HookScript("OnShow", anchorQuestDialog)
        -- Blizzard also positions the panel again while it is already open.
        hooksecurefunc(dialog, "SetPoint", anchorQuestDialog)
        anchorQuestDialog(dialog)
    end)
    -- NPC dialogs open at the same place as the quest panel.
    UI.Foreign(GossipFrame, function(dialog)
        dialog:HookScript("OnShow", anchorQuestDialog)
        hooksecurefunc(dialog, "SetPoint", anchorQuestDialog)
        anchorQuestDialog(dialog)
    end)
    UI.InstallEquipment()
    raidState = (IsInRaid and IsInRaid()) and true or false
    UI.Message(L["Version %s geladen. /nrf ui zeigt die Befehle."]:format(UI.VERSION))
end
-- The layout step of the setup, only after its click: the layout "NoRushFlow", bars 2 to 4, no cooldown manager of WoW.
-- `finish(ok, why)` is always called, once.
local setupRunning
function UI.ApplySetupLayout(finish)
    local combat = L["Bitte nach dem Kampf erneut versuchen."]
    if InCombatLockdown() then return finish(false, combat) end
    if setupRunning then return finish(false) end
    setupRunning = true
    local function answer(ok, why)
        setupRunning = nil
        finish(ok, why)
    end
    local spec = UI.Kompakt and UI.Kompakt.LayoutSpec and UI.Kompakt.LayoutSpec() or nil
    local started, _, problem = UI.EnableEditLayout(spec, true) -- the page has named what is replaced
    if not started then return answer(false, problem) end
    local barFailure = L["Aktionsleisten 2 bis 4 wurden nicht bestätigt. Bitte die WoW-Optionen prüfen."]
    local complete = NRF.SetupSteps.Guard(function()
        local viewerDisabled = pcall(function()
            local key = "cooldownViewerEnabled"
            local value = C_CVar.GetCVar(key)
            assert(UI.Public(value) and type(value) == "string")
            if value ~= "0" then
                C_CVar.SetCVar(key, "0")
                value = C_CVar.GetCVar(key)
                assert(UI.Public(value) and value == "0")
            end
        end)
        if not viewerDisabled then UI.Message(L["Abklingzeitmanager konnte nicht deaktiviert werden. Bitte die WoW-Optionen prüfen."]) end
        uiDB.enabled = true
        if NRF.DisableBuddyRotation() then UI.Message(L["BuddyRotation wurde deaktiviert, NoRushFlow enthält die Rotation. Gilt nach /reload."]) end
        answer(true)
    end, function() answer(false) end)
    -- SetActionBarToggles only stores the choice. Without WoW's own options the bars themselves appear at the next loading screen, so a
    -- new character had no bar 3 to fill (play test 89). Only what is chosen and still hidden, and never beside a vehicle bar.
    local function showActionBars()
        if not MainActionBar or MainActionBar:IsShown() ~= true then return end
        for _, name in ipairs({"MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight"}) do
            local bar = _G[name]
            if bar and bar:IsShown() == false then bar:SetShown(true) end
        end
    end
    local function confirmActionBars(remaining)
        if InCombatLockdown() then return answer(false, combat) end
        local ok, bar2, bar3, bar4 = pcall(GetActionBarToggles)
        if ok and UI.Public(bar2) and UI.Public(bar3) and UI.Public(bar4)
            and bar2 == true and bar3 == true and bar4 == true then
            pcall(showActionBars)
            complete()
        elseif remaining > 0 and ok then
            C_Timer.After(0.2, function() confirmActionBars(remaining - 1) end)
        else answer(false, barFailure) end
    end
    UI.CompleteEditLayoutSetup(function()
        if InCombatLockdown() then return answer(false, combat) end
        local ok = pcall(function()
            local bar2, bar3, bar4, bar5, bar6, bar7, bar8 = GetActionBarToggles()
            local toggles = {bar2, bar3, bar4, bar5, bar6, bar7, bar8}
            for index = 1, 7 do
                local enabled = toggles[index]
                assert(UI.Public(enabled) and type(enabled) == "boolean")
            end
            if not (bar2 and bar3 and bar4) then
                -- Send all visibility flags together so the server receives one mask.
                SetActionBarToggles(true, true, true, bar5, bar6, bar7, bar8)
            end
        end)
        if not ok then return answer(false, barFailure) end
        confirmActionBars(10)
    end, function(reason) answer(false, reason) end, true)
end

SlashCmdList.NRFUI = function(message)
    local command = (message or ""):lower():match("^%s*(.-)%s*$")
    if InCombatLockdown() then UI.Message(L["Bitte nach dem Kampf erneut versuchen."]); return end
    if command == "zygor" and UI.ToggleGuide then
        UI.ToggleGuide()
        UI.Message(UI.GuideStatus())
    elseif command == "zygor status" and UI.GuideStatus then
        UI.Message(UI.GuideStatus())
    elseif (command == "zygor an" or command == "zygor on" or command == "zygor aus" or command == "zygor off")
        and UI.SetGuideMode then
        UI.SetGuideMode(command == "zygor an" or command == "zygor on")
        UI.Message(UI.GuideStatus())
    elseif command:match("^guide%f[%W]") and UI.GuideChoice then
        UI.GuideChoice.Command(command:sub(7))
    elseif command == "quests" and UI.ToggleGuideQuests then
        UI.ToggleGuideQuests()
    elseif command == "layoutstatus" then
        UI.PrintEditLayoutStatus()
    elseif command == "kompakt" or command:match("^kompakt%s") then
        UI.Kompakt.Command(command:match("^kompakt%s*(.*)$"))
    elseif command == "presetstatus" then
        UI.PrintPresetStatus()
    elseif command == "blizzard" then
        UI.editLayoutPending = nil
        uiDB.enabled = false
        UI.Message(L["Neustart ohne UI-Eingriffe. Danach Blizzard-Bearbeitungsmodus normal öffnen; zurück mit /nrf setup."])
        NRF.AskReload()
    elseif command == "on" then
        UI.ShowWelcome(true)
    elseif command == "off" then
        UI.editLayoutPending = nil
        uiDB.enabled = false
        NRF.AskReload()
    elseif not UI.started then
        UI.Message(L["Deaktiviert. Mit /nrf setup einschalten."])
    elseif command == "groupframes off" or command == "groupframes on" then
        local enabled = command == "groupframes on"
        if (uiDB.groupFrames ~= false) ~= enabled then
            uiDB.groupFrames = enabled
            NRF.AskReload()
        end
    elseif command == "raidtest" or command:match("^raidtest%s") then
        UI.RaidTest(command:match("^raidtest%s*(.*)$"))
    elseif command == "skyriding" then
        UI.ToggleSkyridingPreview()
    elseif command == "reset" then
        uiDB.positions = {}
        UI.ApplyLayout()
    else
        UI.Message(L["/nrf ui reset · groupframes off/on · raidtest 20 · raidtest off · blizzard · off · layoutstatus · presetstatus."])
        UI.Message("/nrf ui kompakt layout · status · font 10–20")
    end
end
end)
