local _, NRF = ...
NRF.Register("Forever", "UI", function(_, UI, config)
-- The way back from the setup (zentrale #52): what it replaces is kept first, "/nrf ui layout zurück" writes it again.
-- The oldest state is never dropped, and an untouched copy of our own template is not worth keeping.
local uiDB = config.account.ui
local LIMIT = 6
local function tr(de, en) return GetLocale() == "deDE" and de or NRF.Inline(de, en) end
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
local function ours(layout, kind)
    return type(layout) == "table" and UI.OwnLayoutName(layout.layoutName)
        and layout.layoutType ~= Enum.EditModeLayoutType.Preset and (kind == nil or layout.layoutType == kind)
end
local function findOurs(layouts, kind)
    for slot, layout in ipairs(layouts or {}) do
        if ours(layout, kind) then return slot, layout end
    end
end

-- Compare what both know: Blizzard adds systems and settings of a new patch to saved layouts on its own.
local function sameAnchor(a, b)
    if not a or not b then return a == b end
    return a.point == b.point and a.relativeTo == b.relativeTo and a.relativePoint == b.relativePoint
        and math.abs((a.offsetX or 0) - (b.offsetX or 0)) < .06 and math.abs((a.offsetY or 0) - (b.offsetY or 0)) < .06
end
-- A setting can occur more than once in one system.
local function settingValues(system)
    local values = {}
    for _, entry in ipairs(system.settings or {}) do
        values[entry.setting] = (values[entry.setting] or "").."/"..tostring(entry.value)
    end
    return values
end
local function sameLayout(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    local known, shared = {}, 0
    for _, system in ipairs(b.systems or {}) do known[tostring(system.system).."/"..tostring(system.systemIndex)] = system end
    for _, system in ipairs(a.systems or {}) do
        local other = known[tostring(system.system).."/"..tostring(system.systemIndex)]
        if other then
            shared = shared + 1
            if not sameAnchor(system.anchorInfo, other.anchorInfo) or not sameAnchor(system.anchorInfo2, other.anchorInfo2) then return false end
            local mine, theirs = settingValues(system), settingValues(other)
            for setting, value in pairs(mine) do
                if theirs[setting] and theirs[setting] ~= value then return false end
            end
        end
    end
    return shared > 0
end
UI.SameEditLayout = sameLayout
local function sameTable(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not sameTable(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function viewer(value)
    local name = "cooldownViewerEnabled"
    if value then return (C_CVar and C_CVar.SetCVar or SetCVar)(name, value) end
    value = (C_CVar and C_CVar.GetCVar or GetCVar)(name)
    return UI.Public(value) and (value == "0" or value == "1") and value or nil
end
local function cooldowns()
    local character = UI.GetCharacterSettings()
    local ok, value = pcall(viewer)
    return {mode = character.cooldownMode, off = character.cooldownOff, viewer = ok and value or nil}
end

local function positions()
    local buddy, bags = config.account.buddy or {}, config.account.bags or {}
    local fire, map = buddy.campfire or {}, buddy.minimap or {}
    return {frames = copy(uiDB.positions or {}), bags = {rx = bags.rx, ry = bags.ry}, campfire = {x = fire.x, y = fire.y}, angle = map.angle}
end

-- Reads only. Returns nil if the current state cannot be read; the setup then writes nothing.
function UI.CaptureLayout()
    local ok, state = pcall(function()
        local info = C_EditMode.GetLayouts()
        local _, layout = findOurs(info.layouts)
        local shown = EditModeManagerFrame.layoutInfo
        local active = shown.layouts[info.activeLayout]
        local bars = {}
        for bar = 2, 4 do
            local fine, value = pcall(Settings.GetValue, "PROXY_SHOW_ACTIONBAR_"..bar)
            if fine and UI.Public(value) and type(value) == "boolean" then bars[bar] = value end
        end
        local own = config.character.buddy and config.character.buddy.consumables or {}
        return {
            account = {layout = copy(layout), positions = positions(), applied = uiDB.appliedLayout},
            character = {active = active and {name = active.layoutName, kind = active.layoutType}, bars = bars,
                food = copy(own.food), usable = copy(own.usable), cooldowns = cooldowns()},
        }
    end)
    return ok and state or nil
end

local function find(id)
    for index, entry in ipairs(uiDB.layoutBackups or {}) do if entry.id == id then return entry, index end end
end
-- Own places of the food and consumable bars belong to the character, not to the account.
local function moved(mine)
    return type(mine.food) == "table" and next(mine.food) ~= nil or type(mine.usable) == "table" and next(mine.usable) ~= nil
end
local function touched(account, template)
    local p = account.positions
    return not sameLayout(account.layout, template) or next(p.frames) ~= nil or p.bags.rx ~= nil or p.bags.ry ~= nil
        or p.campfire.x ~= nil or p.campfire.y ~= nil or (p.angle ~= nil and p.angle ~= 220)
end
-- Before the first write. "replaces" is false when only this character joins the finished account layout.
function UI.KeepLayoutBackup(state, template, replaces, restoring)
    if not state then return false end
    uiDB.layoutBackups = uiDB.layoutBackups or {}
    local list, character = uiDB.layoutBackups, UI.GetCharacterSettings()
    local entry
    local changed = touched(state.account, template)
    if replaces and (changed or moved(state.character)) then
        for _, old in ipairs(list) do
            if sameTable(old.layout, state.account.layout) and sameTable(old.positions, state.account.positions) then entry = old end
            -- A setup that a fight cut short: our layout is in already, the positions are not. Its backup is still the state before.
            if not restoring and uiDB.layoutBackupOpen == old.id and sameLayout(state.account.layout, template)
                and sameTable(old.positions, state.account.positions) then entry = old break end
        end
        if not entry then
            uiDB.layoutBackupId = (uiDB.layoutBackupId or 0) + 1
            entry = {id = uiDB.layoutBackupId, layout = state.account.layout, positions = state.account.positions,
                applied = state.account.applied, time = date and date("%d.%m.%Y %H:%M") or ""}
            list[#list + 1] = entry
            for index = 2, #list > LIMIT and #list - 1 or 0 do
                if list[index].id ~= restoring and list[index].id ~= uiDB.layoutBackupLast then table.remove(list, index); break end
            end
        end
        -- A character that only has own places for its consumables must not take the original of the account out of reach.
        -- "zurück" undoes the last setup. States kept while restoring are only reached by their number.
        if not restoring and (changed or not find(uiDB.layoutBackupLast)) then uiDB.layoutBackupLast, uiDB.layoutBackupOpen = entry.id, entry.id end
    end
    local id = entry and entry.id or uiDB.layoutBackupLast or 0
    character.layoutBackups = character.layoutBackups or {}
    for old in pairs(character.layoutBackups) do if old ~= 0 and not find(old) then character.layoutBackups[old] = nil end end
    for _, one in ipairs({id, not restoring and uiDB.layoutBackupLast or id}) do
        if not character.layoutBackups[one] then character.layoutBackups[one] = state.character end
    end
    return true
end

function UI.LayoutBackupCount() return #(uiDB.layoutBackups or {}) end

local function restorePositions(p)
    local account = config.account
    account.buddy = account.buddy or {}
    uiDB.positions = copy(p.frames)
    if account.bags or p.bags.rx or p.bags.ry then
        account.bags = account.bags or {}
        account.bags.rx, account.bags.ry = p.bags.rx, p.bags.ry
    end
    local buddy = account.buddy
    if buddy.campfire or p.campfire.x then
        buddy.campfire = buddy.campfire or {}
        buddy.campfire.x, buddy.campfire.y = p.campfire.x, p.campfire.y
    end
    if buddy.minimap or p.angle then
        buddy.minimap = buddy.minimap or {}
        buddy.minimap.angle = p.angle
    end
end
local function restoreCharacter(saved)
    local character = UI.GetCharacterSettings()
    local buddy = config.character.buddy
    if buddy and (buddy.consumables or saved.food or saved.usable) then
        buddy.consumables = buddy.consumables or {}
        buddy.consumables.food, buddy.consumables.usable = copy(saved.food), copy(saved.usable)
    end
    if UI.SuspendCooldowns then UI.SuspendCooldowns() end
    character.cooldownMode, character.cooldownOff = saved.cooldowns.mode, saved.cooldowns.off
    local ok = pcall(function()
        if saved.cooldowns.viewer and viewer() ~= saved.cooldowns.viewer then viewer(saved.cooldowns.viewer) end
        for bar = 2, 4 do
            local name = "PROXY_SHOW_ACTIONBAR_"..bar
            if saved.bars[bar] ~= nil and Settings.GetValue(name) ~= saved.bars[bar] then Settings.SetValue(name, saved.bars[bar]) end
        end
    end)
    if not ok then UI.Message(tr("Aktionsleisten oder Abklingzeiten bitte in den WoW-Optionen prüfen.", "Please check action bars and cooldowns in the WoW options.")) end
end

local function askReload()
    StaticPopupDialogs["NRF_LAYOUT_RELOAD"] = {
        text = tr("Das vorherige Layout ist eingetragen. Zum Abschließen die UI neu laden.", "The previous layout is in place. Reload the UI to finish."),
        button1 = RELOADUI or "Reload", OnAccept = function() if not InCombatLockdown() then ReloadUI() end end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    StaticPopup_Show("NRF_LAYOUT_RELOAD")
end

function UI.RestoreLayoutBackup(id)
    if InCombatLockdown() then UI.Message(UI.L["Bitte nach dem Kampf erneut versuchen."]); return false end
    local entry = find(id)
    if not entry or UI.editLayoutFinalizing then return false end
    local ok, failure = pcall(function()
        local api, manager = C_EditMode, EditModeManagerFrame
        assert(api and manager and not manager:IsForbidden() and manager.layoutInfo, UI.L["Bearbeitungsmodus nicht verfügbar"])
        assert(not manager:IsShown(), UI.L["Bitte Bearbeitungsmodus schließen"])
        local character = UI.GetCharacterSettings().layoutBackups
        character = character and character[id]
        local state = UI.CaptureLayout()
        assert(state, UI.L["Layoutdaten nicht verfügbar"])
        local kind = entry.layout and entry.layout.layoutType
        if entry.layout then
            local saved = copy(api.GetLayouts())
            local slot = findOurs(saved.layouts, kind)
            local template = UI.SetupLayoutTemplate()
            assert(UI.KeepLayoutBackup(state, template, true, id))
            if slot then
                saved.layouts[slot] = copy(entry.layout)
                api.SaveLayouts(saved)
            else
                assert(manager.highestLayoutIndexByType, UI.L["Bitte Bearbeitungsmodus einmal öffnen und schließen."])
                manager:ImportLayout(copy(entry.layout), kind, entry.layout.layoutName)
            end
        end
        local index, name
        local active = character and character.active
        for slot, layout in ipairs(manager.layoutInfo.layouts) do
            if active and layout.layoutName == active.name and layout.layoutType == active.kind then index, name = slot, layout.layoutName; break end
        end
        if not index then
            index = findOurs(manager.layoutInfo.layouts, kind)
            name = index and manager.layoutInfo.layouts[index].layoutName
        end
        assert(index, UI.L["Layoutdaten nicht verfügbar"])
        if index ~= api.GetLayouts().activeLayout then api.SetActiveLayout(index) end
        UI.editLayoutPending = {index = index, name = name, restore = true}
        UI.CompleteEditLayoutSetup(function()
            restorePositions(entry.positions)
            if character then restoreCharacter(character) end
            uiDB.appliedLayout = entry.applied
            uiDB.layoutRestoreCheck = {id = id, name = name}
            askReload()
        end)
    end)
    if not ok then UI.Message(UI.L["Layout konnte nicht aktiviert werden: "]..tostring(failure)) end
    return ok
end

-- After the reload: compare what WoW really stored with the backup and say so.
function UI.CheckRestoredLayout()
    local check = uiDB.layoutRestoreCheck
    if not check then return end
    uiDB.layoutRestoreCheck = nil
    local entry = find(check.id)
    local ok, same = pcall(function()
        local info = C_EditMode.GetLayouts()
        local active = EditModeManagerFrame.layoutInfo.layouts[info.activeLayout]
        local _, layout = findOurs(info.layouts, entry.layout and entry.layout.layoutType)
        return active.layoutName == check.name and (not entry.layout or sameLayout(entry.layout, layout))
    end)
    UI.layoutRestoreConfirmed = ok and same == true
    UI.Message(UI.layoutRestoreConfirmed
        and tr("Layout zurückgeholt. Es stimmt mit der Sicherung überein.", "Layout restored. It matches the backup.")
        or tr("Layout weicht von der Sicherung ab. Die Sicherung bleibt erhalten, bitte /nrf ui layout zurück wiederholen.",
            "Layout differs from the backup. The backup is kept, please repeat /nrf ui layout back."))
end

-- "layout" lists, "layout zurück" undoes the last setup, "layout zurück 1" takes the oldest state.
function UI.LayoutBackupCommand(argument)
    local list = uiDB.layoutBackups or {}
    if #list == 0 then UI.Message(tr("Noch keine Layout-Sicherung. Das Setup legt sie vor dem Ersetzen an.", "No layout backup yet. Setup creates one before replacing anything.")); return end
    local word, number = (argument or ""):match("^(%S*)%s*(%d*)$")
    if word ~= "zurück" and word ~= "zurueck" and word ~= "back" then
        for index, entry in ipairs(list) do UI.Message(index..": "..entry.time) end
        UI.Message(tr("Zurückholen: /nrf ui layout zurück, ältester Stand: /nrf ui layout zurück 1", "Restore: /nrf ui layout back, oldest state: /nrf ui layout back 1"))
        return
    end
    local entry = find(uiDB.layoutBackupLast) or list[1]
    if number ~= "" then entry = list[tonumber(number)] end
    if not entry then UI.LayoutBackupCommand(""); return end
    StaticPopupDialogs["NRF_LAYOUT_RESTORE"] = {
        text = tr("Layout vom %s zurückholen? Das jetzige Layout „NoRushFlow“ wird ersetzt. Zauber, Tasten und Makros bleiben.",
            "Restore the layout from %s? The current NoRushFlow layout is replaced. Spells, keys and macros stay."):format(entry.time),
        button1 = tr("Zurückholen", "Restore"), button2 = CANCEL or "Cancel",
        OnAccept = function() UI.RestoreLayoutBackup(entry.id) end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    StaticPopup_Show("NRF_LAYOUT_RESTORE")
end
end)
