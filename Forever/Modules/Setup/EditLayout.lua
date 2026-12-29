local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local L = UI.L
local layoutName = "NoRushFlow"
-- Layouts saved before the rename keep working; the setup renames them when it replaces them.
local legacyName = "ForeverBuddyUI"
local function ours(name)
    return name == layoutName or name == legacyName
end
UI.OwnLayoutName = ours
-- The tested layout of test.34 with four differences (zentrale #52): bars 1 to 3 have twelve slots at 80 percent instead of
-- seven at 90 and start on the left above the chat, bar 4 stands upright on the right edge, the stance bar keeps its place.
local layoutString = [=[5 0 59 0 0 0 6 6 UIParent 32.0 300.0 -1 ##$$%/&&'%)$+#,$ 0 1 0 6 0 MainActionBar 0.0 4.0 -1 ##$$%/&&'%(#,$ 0 2 0 0 6 MainActionBar 0.0 -4.0 -1 ##$$%/&&'%(#,$ 0 3 0 5 5 UIParent -3.0 -77.0 -1 #$$$%/&%'%(#,$ 0 4 1 5 5 UIParent -5.0 -77.0 -1 #$$$%/&('%(#,$ 0 5 1 1 4 UIParent 0.0 0.0 -1 ##$$%/&('%(#,$ 0 6 1 1 4 UIParent 0.0 -50.0 -1 ##$$%/&('%(#,$ 0 7 1 1 4 UIParent 0.0 -100.0 -1 ##$$%/&('%(#,$ 0 10 0 4 4 UIParent 0.0 -149.0 -1 ##$$&('% 0 11 0 8 6 BagsBar -407.5 0.5 -1 ##$$&('%,# 0 12 0 0 6 MinimapCluster 0.0 -4.0 -1 ##$$&('% 1 -1 0 4 4 UIParent 0.0 -323.0 -1 #&$#%# 2 -1 1 2 2 UIParent 0.0 0.0 -1 ##$#%(&( 3 0 0 2 0 MainActionBar 16.0 16.0 -1 $#3# 3 1 0 0 2 MainActionBar -16.0 16.0 -1 %#3# 3 2 0 4 4 UIParent 900.0 143.3 -1 %#&#3# 3 3 0 0 0 UIParent 1111.3 -956.0 -1 '$(#)$-[.G/#1$3#5#6(7-7$8(9( 3 4 1 0 2 CompactRaidFrameManager 0.0 -5.0 -1 ,#-=.+/#0#1#2(3#5#6(7-7$8(9( 3 5 0 2 2 UIParent -391.7 -502.0 -1 &#*$3# 3 6 1 5 5 UIParent 0.0 0.0 -1 -=.+/#4$5#6(7-7$8(9( 3 7 1 4 4 UIParent 0.0 0.0 -1 3# 4 -1 1 7 7 UIParent 0.0 -4.0 -1 # 5 -1 1 7 7 UIParent 0.0 -4.0 -1 # 6 0 0 1 1 UIParent 963.3 -2.0 -1 ##$#%#&.(()( 6 1 0 4 4 UIParent -300.0 -120.0 -1 ##$#%#'+(()(-$ 6 2 1 1 1 UIParent 0.0 -25.0 -1 ##$#%$&.(()(+#,-,$ 7 -1 1 7 7 UIParent 0.0 -4.0 -1 # 8 -1 0 1 1 UIParent -1209.5 -962.0 -1 #'$A%$&i 9 -1 0 8 6 MinimapCluster -4.0 0.0 -1 # 10 -1 1 0 0 UIParent 16.0 -116.0 -1 # 11 -1 1 8 8 UIParent -9.0 85.0 -1 # 12 -1 0 0 0 UIParent 54.0 -52.0 -1 #K$#%# 13 -1 0 0 0 UIParent 11.0 -4.0 -1 ##$#%) 14 -1 0 7 7 UIParent 1313.7 1.5 -1 ##$#%# 15 0 0 1 1 UIParent 0.0 -2.0 -1 && 15 1 0 0 6 MainStatusTrackingBarContainer 0.0 -4.0 -1 && 16 -1 1 5 5 UIParent 0.0 0.0 -1 #( 17 -1 1 1 1 UIParent 0.0 -100.0 -1 ## 18 -1 1 5 5 UIParent 0.0 0.0 -1 #- 19 -1 1 7 7 UIParent 0.0 0.0 -1 ## 20 0 1 7 7 UIParent 0.0 310.0 -1 ##$/%$&('%(-($)#+$,$-$ 20 1 1 7 7 UIParent 0.0 240.0 -1 ##$*%$&('%(-($)#+$,$-$ 20 2 1 7 7 UIParent 0.0 370.0 -1 ##$$%$&('((-($)#+$,$-$ 20 3 1 7 7 UIParent 420.0 430.0 -1 #$$$%#&('((-($)#*#+$,$-$.-.$ 21 -1 1 7 7 UIParent -410.0 380.0 -1 ##%#&#'((()#*-*$+#,&-#.#/(0#1# 22 0 1 8 7 UIParent -457.0 336.0 -1 #$$$%#&('((#)U*$+%,$-#.#/U0% 22 1 1 1 1 UIParent 0.0 -40.0 -1 &('()U*#+% 22 2 1 1 1 UIParent 0.0 -90.0 -1 &('()U*#+% 22 3 1 1 1 UIParent 0.0 -130.0 -1 &('()U*#+% 23 -1 1 0 0 UIParent 0.0 0.0 -1 ##$#%$&7&%'7(%)U+$,$-$.(/U 24 -1 1 1 1 UIParent 0.0 -182.0 -1 # 25 -1 0 4 4 UIParent 0.0 -152.0 -1 # 26 0 0 1 1 UIParent 545.3 -141.0 -1 #$ 26 1 0 2 2 UIParent -656.5 -143.0 -1 #$ 27 -1 0 1 1 UIParent -1075.5 -2.0 -1 #- 28 -1 1 4 4 UIParent 0.0 0.0 -1 #( 29 0 1 7 7 UIParent 0.0 450.0 -1 #($U%#&D&%'2($)$ 29 1 1 7 7 UIParent 0.0 425.0 -1 #($U%#&D&%'2($)$ 29 2 1 7 7 UIParent 0.0 400.0 -1 #($U%#&D&%'2($)$]=]

-- The template for this screen. Also the yardstick for "nobody changed it since the setup" (LayoutBackup.lua).
function UI.SetupLayoutTemplate(display)
    local template = layoutString
    if NRF.Display.Kind(display or UI.GetDisplayInfo()) == "16x9" then
        -- The 16:9 export differs only in the buff anchor.
        template = template:gsub("6 0 0 1 1 UIParent 963%.3 %-2%.0", "6 0 0 2 0 MinimapCluster 11.0 0.0", 1)
    end
    return C_EditMode.ConvertStringToLayoutInfo(template)
end

-- A second character can select the already updated account layout without
-- replacing any adjustments made since the first character's setup.
-- `check` only asks whether everything needed is there and writes nothing (Astra review F3).
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
-- The number of a layout once our own new one, which had no place before the setup, is off the list again.
local function without(undo, active)
    return not undo.before and undo.written and undo.chosen and active > undo.chosen and active-1 or active
end
-- The choice of the setup counts once: as soon as it was seen active, any other active layout is a later choice of the player, and the
-- setup never selects over it (Astra review F3). Before that it may ask once more, but only from exactly the state it started with.
local function chosen(undo, active)
    if undo and undo.chosen and active == undo.chosen then undo.confirmed = true end
    return undo and undo.confirmed == true
end
local function mayselect(undo, active)
    return not chosen(undo, active) and (not undo.chosen or without(undo, active) == undo.active)
end
-- WoW can confirm the choice between two looks of the setup.
local watcher = CreateFrame("Frame")
pcall(watcher.RegisterEvent, watcher, "EDIT_MODE_LAYOUTS_UPDATED")
watcher:SetScript("OnEvent", function()
    if UI.setupLayoutUndo then pcall(function() chosen(UI.setupLayoutUndo, C_EditMode.GetLayouts().activeLayout) end) end
end)
function UI.EnableEditLayout(reuse, state, check)
    if InCombatLockdown() or UI.editLayoutFinalizing then return false end
    local action = L["bereits vorhanden"]
    local expectedFailure
    local function requireSetup(value, message)
        if value then return end
        expectedFailure = true
        error(message or L["Layoutdaten nicht verfügbar"], 0)
    end
    local ok, failure = xpcall(function()
        local api = C_EditMode
        requireSetup(api and type(api.GetLayouts) == "function" and type(api.SetActiveLayout) == "function")
        if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_EditMode") end
        local manager = EditModeManagerFrame
        requireSetup(manager and not manager:IsForbidden(), L["Bearbeitungsmodus nicht verfügbar"])
        requireSetup(not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
        local function findLayout()
            -- Use the same indexed list as Blizzard's dropdown (including presets).
            local info = manager.layoutInfo
            requireSetup(type(info) == "table" and type(info.layouts) == "table", L["Bitte Bearbeitungsmodus einmal öffnen und schließen."])
            for index, layout in pairs(info.layouts) do
                if ours(layout.layoutName) then return index, info.activeLayout end
            end
        end
        local index, active = findLayout()
        -- Started again after a fight: a layout the player has chosen since the first try stays. Only a new click starts over.
        local earlier = UI.setupLayoutUndo
        if earlier and earlier.chosen then
            local now = api.GetLayouts().activeLayout
            requireSetup(now == earlier.chosen or now == index or mayselect(earlier, now),
                L["Layoutauswahl nicht bestätigt. Bitte Einrichtung erneut starten."])
        end
        local display = UI.GetDisplayInfo and UI.GetDisplayInfo()
        -- Unknown screens never silently receive the ultrawide template.
        requireSetup(UI.IsSupportedDisplay and UI.IsSupportedDisplay(display), L["Bildschirmauflösung nicht unterstützt"])
        local replacement = UI.SetupLayoutTemplate(display)
        requireSetup(type(replacement) == "table" and type(replacement.systems) == "table" and #replacement.systems > 0, L["Vorlage ungültig"])
        if index and not reuse then
            requireSetup(type(api.SaveLayouts) == "function", L["Layouts können nicht gespeichert werden"])
        elseif not index then
            requireSetup(type(manager.ImportLayout) == "function", L["Layoutimport nicht verfügbar"])
            requireSetup(manager.highestLayoutIndexByType, L["Bitte Bearbeitungsmodus einmal öffnen und schließen."])
        end
        if check then return requireSetup(state, L["Layoutdaten nicht verfügbar"]) end
        -- No way back, no write: the present state is kept before anything is replaced.
        requireSetup(UI.KeepLayoutBackup(state, replacement, not (index and reuse)), L["Layoutdaten nicht verfügbar"])
        if index and not reuse then
            -- Work on the API snapshot, never mutate the manager's cached layout table.
            local saved = copy(api.GetLayouts())
            local previous
            for slot, existing in pairs(saved.layouts or {}) do
                if ours(existing.layoutName) then
                    requireSetup(existing.layoutType ~= Enum.EditModeLayoutType.Preset, L["Blizzard-Vorlagen bleiben unverändert"])
                    replacement.layoutName = layoutName
                    replacement.layoutType = existing.layoutType or Enum.EditModeLayoutType.Account
                    previous = existing
                    saved.layouts[slot] = replacement
                    break
                end
            end
            requireSetup(previous, L["Layoutdaten nicht verfügbar"])
            UI.setupLayoutUndo = UI.setupLayoutUndo or {before = previous, active = saved.activeLayout}
            UI.setupLayoutUndo.written = copy(replacement)
            api.SaveLayouts(saved)
            action = L["überschrieben"]
        elseif not index then
            UI.setupLayoutUndo = UI.setupLayoutUndo or {active = api.GetLayouts().activeLayout}
            UI.setupLayoutUndo.written = copy(replacement)
            manager:ImportLayout(replacement, Enum.EditModeLayoutType.Account, layoutName)
            action = L["neu importiert"]
            index, active = findLayout()
            requireSetup(index, L["Layout import failed"])
        end
        -- The manager may already show the imported layout before it is active.
        active = api.GetLayouts().activeLayout
        UI.setupLayoutUndo = UI.setupLayoutUndo or {active = active}
        local undo = UI.setupLayoutUndo
        undo.chosen = index
        if index ~= active then
            api.SetActiveLayout(index)
            action = action .. L[", ausgewählt"]
        else
            action = action .. L[", bereits aktiv"]
        end
        chosen(undo, api.GetLayouts().activeLayout)
        UI.editLayoutPending = {index=index, action=action, written=UI.setupLayoutUndo.written}
    end, function(err)
        if not expectedFailure and type(geterrorhandler) == "function" then
            local handler = geterrorhandler()
            if type(handler) == "function" then pcall(handler, err) end
        end
        return err
    end)
    if not ok then
        UI.Message(L["Layout konnte nicht aktiviert werden: "] .. tostring(failure))
        return false, tostring(failure)
    end
    return true
end

local function stored()
    for slot, layout in pairs(C_EditMode.GetLayouts().layouts or {}) do
        if ours(layout.layoutName) and layout.layoutType ~= Enum.EditModeLayoutType.Preset then return slot, layout end
    end
end
-- A setup that did not succeed takes back its own writes, and only those: our layout if it still holds what was written, and the choice
-- of the active layout as long as it is still the one the setup made. Other layouts and later changes stay. Not in combat, there the setup goes on after the fight.
function UI.UndoSetupLayout()
    local undo = UI.setupLayoutUndo
    UI.setupLayoutUndo = nil
    if not undo then return end
    pcall(function()
        local manager = EditModeManagerFrame
        assert(not manager:IsShown())
        local slot, layout = stored()
        local active = C_EditMode.GetLayouts().activeLayout
        local own = undo.chosen ~= nil and active == undo.chosen -- Anything else is a later choice of the player and stays.
        local back = own and undo.active or active
        if undo.written and slot and UI.SameEditLayout(undo.written, layout) then
            local saved = copy(C_EditMode.GetLayouts())
            if undo.before then saved.layouts[slot] = copy(undo.before) else table.remove(saved.layouts, slot) end
            if not own then back = without(undo, active) end
            saved.activeLayout = back
            C_EditMode.SaveLayouts(saved)
        end
        if C_EditMode.GetLayouts().activeLayout ~= back then C_EditMode.SetActiveLayout(back) end
    end)
end

-- Let import notifications settle before committing the explicit setup/reload.
-- `onFailed(reason)` is called where `onReady` is not.
function UI.CompleteEditLayoutSetup(onReady, onFailed, retries)
    onFailed = onFailed or function() end
    local pending = UI.editLayoutPending
    if not pending or UI.editLayoutFinalizing then return onFailed() end
    UI.editLayoutFinalizing = true
    local attempts = 0
    local function finish()
        if UI.editLayoutPending ~= pending then UI.editLayoutFinalizing = nil; return onFailed() end
        local ok, selected = pcall(function()
            assert(not InCombatLockdown(), L["Bitte nach dem Kampf erneut versuchen"])
            local manager = EditModeManagerFrame
            assert(manager and not manager:IsForbidden() and not manager:IsShown(), L["Bitte Bearbeitungsmodus schließen"])
            local layout = manager.layoutInfo.layouts[pending.index]
            assert(layout and (ours(layout.layoutName) or layout.layoutName == pending.name), L["Layoutliste hat sich geändert"])
            local active = C_EditMode.GetLayouts().activeLayout
            local undo = not pending.restore and UI.setupLayoutUndo or nil
            if undo then chosen(undo, active) end
            if attempts == 0 and active ~= pending.index and (not undo or mayselect(undo, active)) then
                C_EditMode.SetActiveLayout(pending.index)
                -- Seen active at once, like the first choice: a fight can end this look before the next one.
                if undo then chosen(undo, C_EditMode.GetLayouts().activeLayout) end
                return false -- Confirm on the next tick, never reload in a write callback.
            end
            if active ~= pending.index then return false end
            -- The right name is not enough: what WoW stored must be what was written.
            local _, kept = stored()
            return not pending.written or UI.SameEditLayout(pending.written, kept)
        end)
        attempts = attempts + 1
        if ok and not selected and attempts < 20 then -- two seconds: WoW may still be storing
            C_Timer.After(0.1, finish)
            return
        end
        UI.editLayoutFinalizing = nil
        UI.editLayoutPending = nil
        if not ok or not selected then
            local reason = L["Layoutauswahl nicht bestätigt. Bitte Einrichtung erneut starten."]
            if not (retries and InCombatLockdown()) then UI.Message(reason) end -- after a fight the setup tries again by itself, nobody else does
            return onFailed(reason)
        end
        if not pending.restore then uiDB.editLayoutResult = pending.action end
        onReady()
    end
    C_Timer.After(0, finish)
end

-- After the reload of the setup, once: only a layout that is not the active one now is worth a line.
function UI.ReportEditLayoutResult()
    local result = uiDB and uiDB.editLayoutResult
    if not result then return end
    uiDB.editLayoutResult = nil
    local ok, activeName = pcall(function()
        local info = EditModeManagerFrame and EditModeManagerFrame.layoutInfo or C_EditMode.GetLayouts()
        local layout = info.layouts[info.activeLayout]
        return layout and layout.layoutName
    end)
    if not (ok and ours(activeName)) then
        UI.Message(L["Layout-Import: "] .. result .. L[". Nach Reload nicht bestätigt; aktives Layout: "] .. (ok and tostring(activeName) or L["nicht lesbar"]) .. ".")
    end
end

-- Read-only diagnosis without a reload, including when the addon is disabled.
function UI.PrintEditLayoutStatus()
    local ok, failure = pcall(function()
        assert(C_EditMode and type(C_EditMode.GetLayouts) == "function", L["Layout-API fehlt"])
        local info = EditModeManagerFrame and EditModeManagerFrame.layoutInfo or C_EditMode.GetLayouts()
        assert(type(info) == "table" and type(info.layouts) == "table", L["Layoutliste nicht verfügbar"])
        UI.Message(L["Aktiver Layoutindex: "] .. tostring(info.activeLayout))
        local found = false
        for index, layout in pairs(info.layouts) do
            if type(layout) == "table" then
                UI.Message("Layout " .. tostring(index) .. ": " .. tostring(layout.layoutName)
                    .. (index == info.activeLayout and L[" [aktiv]"] or ""))
                if ours(layout.layoutName) then found = true end
            end
        end
        UI.Message(L["NoRushFlow-Layout: "] .. (found and L["vorhanden"] or L["fehlt"]))
    end)
    if not ok then UI.Message(L["Layoutstatus: "] .. tostring(failure)) end
end
end)
