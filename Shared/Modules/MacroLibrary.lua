local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local M = {}
NRF.MacroTools = M

function M.Equal(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not M.Equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function integer(n, low, high)
    return B.Number(n) and n >= low and n <= high and n % 1 == 0
end

local function fits(text, max)
    if not B.Public(text) or type(text) ~= "string" or text:find("%z") then return false end
    local _, letters = text:gsub("[^\128-\191]", "")
    return letters <= max
end

-- WoW ends the text with a line break once it has read the macro from disk, so after every login or /reload.
-- Every comparison and every receipt uses the text without it.
local function plain(body)
    if B.Public(body) and type(body) == "string" then return (body:gsub("\r\n","\n"):gsub("\n$","")) end
    return body
end
M.Plain = plain

-- Receipts and backups written before that was known.
function M.Normalize()
    local char = NRF.char
    local function fix(entry)
        if B.Table(entry) and entry.body ~= nil then entry.body = plain(entry.body) end
    end
    local state = B.Table(char.barAssistant) and char.barAssistant
    for _, saved in pairs(state and B.Table(state.classMacros) and state.classMacros or {}) do
        if B.Table(saved) then fix(saved.entry) end
    end
    for _, backup in pairs(B.Table(char.macroBackups) and char.macroBackups or {}) do
        if B.Table(backup) and B.Table(backup.entries) then for _, entry in pairs(backup.entries) do fix(entry) end end
        if B.Table(backup) and B.Table(backup.rest) then for _, entry in pairs(backup.rest) do fix(entry) end end
    end
end

function M.Captured(entry)
    return B.Table(entry) and B.Text(entry.name) and not entry.name:find("[%c|]")
        and fits(entry.name, 16) and fits(entry.body, 255) and integer(entry.icon, 1, 4294967295)
end

function M.Ready(book, selection, ownPickup)
    if not B.Table(NRF.char) or B.inWorld == false then return false, "identity" end
    if B.Blocked() then
        local combat = B.Call(InCombatLockdown)
        if combat == nil then return false, "api" end
        return false, combat and "combat" or "special"
    end
    if not ownPickup and not B.CursorFree() then return false, "cursor" end
    if MacroPopupFrame and B.Call(MacroPopupFrame.IsShown, MacroPopupFrame) ~= false then return false, "popup" end
    if InClickBindingMode then
        -- Blizzard returns nil until the click binding frame loads. A failed call is different.
        local ok, active = pcall(InClickBindingMode)
        if not ok or not B.Public(active) then return false, "bindings" end
        if active == true then return false, "clickMode" end
        if active ~= false and not (active == nil and B.Public(ClickBindingFrame) and ClickBindingFrame == nil) then
            return false, "bindings"
        end
    end
    if StaticPopup_Visible then
        local ok, visible = pcall(StaticPopup_Visible, "CONFIRM_DELETE_SELECTED_MACRO")
        if not ok or not B.Public(visible) or visible then return false, "popup" end
    end
    -- SelectMacro calls SetText, which also sets textChanged for an untouched selection.
    if MacroFrame and not B.Public(MacroFrame.textChanged) then return false, "editor" end
    if selection then
        if not MacroFrameText then return false, "editor" end
        local shown = B.Call(MacroFrameText.IsShown, MacroFrameText)
        if shown ~= (selection > 0) then return false, "editor" end
        if selection > 0 then
            local entry = book.entries[selection]
            local name = B.Call(MacroFrameSelectedMacroName and MacroFrameSelectedMacroName.GetText, MacroFrameSelectedMacroName)
            local text = B.Call(MacroFrameText.GetText, MacroFrameText)
            if not entry or name ~= entry.name or type(text) ~= "string" then return false, "editor" end
            if plain(text) ~= entry.body then return false, "editing" end
        end
    elseif MacroFrame and MacroFrame.textChanged and B.Call(MacroFrame.IsShown, MacroFrame) ~= false then
        -- Closing saves the text. Without a selected macro, for example after deleting all of them, Blizzard
        -- leaves the mark behind although there is nothing to lose.
        return false, "editor"
    end
    return true
end

-- The icon returned by GetMacroInfo can follow #showtooltip. Only the selected icon round-trips.
function M.Library()
    local limits = Constants and Constants.MacroConsts
    local base, max = limits and limits.MAX_ACCOUNT_MACROS, limits and limits.MAX_CHARACTER_MACROS
    local count, n = B.Call(GetNumMacros)
    if not integer(base, 1, 500) or not integer(max, 1, 500) or B.MacroBase() ~= base
        or not integer(count, 0, base) or not integer(n, 0, max) or not C_Macro then return nil, "api" end
    local guid = B.Call(UnitGUID, "player")
    local name, realm = B.Call(UnitFullName or UnitName, "player")
    if not B.Text(realm) then realm = B.Call(GetRealmName) end
    if not B.Text(guid) or not B.Text(name) or not B.Text(realm) then return nil, "identity" end
    local owner = {client=Project.client, guid=guid, character=name.."-"..realm, scope="character"}
    local book = {owner=owner, base=base, max=max, account={}, entries={}, names={}}
    local failure
    if type(C_Macro.GetMacroName) ~= "function" or type(GetMacroInfo) ~= "function" then failure = "api"
    elseif type(C_Macro.GetSelectedMacroIcon) ~= "function" then failure = "capture" end
    for i=1,count+n do
        local id = i <= count and i or base+i-count
        local key = B.Call(C_Macro.GetMacroName, id)
        if not B.Text(key) or key:find("[%c|]") then
            key, failure = "#"..id, "api"
        end
        local lower = key:lower()
        book.names[lower] = book.names[lower] and -1 or id
        if id <= base then
            book.account[id] = key
        else
            local actual, _, body = B.Call(GetMacroInfo, id)
            local icon = B.Call(C_Macro.GetSelectedMacroIcon, id)
            local entry = {name=key, icon=icon, body=plain(body)}
            if actual ~= key or not M.Captured(entry) then failure = failure or "capture" end
            book.entries[id-base] = entry
        end
    end
    if failure then return nil, failure, book end
    return book
end

function M.CharacterTab()
    local f = MacroFrame
    return f and B.Call(f.IsShown, f) == true and B.Call(PanelTemplates_GetSelectedTab, f) == 2
end

function M.Selection(book)
    local f = MacroFrame
    if not M.CharacterTab() or not MacroPopupFrame or type(InClickBindingMode) ~= "function"
        or not B.Public(f.macroBase) or f.macroBase ~= book.base
        or not B.Public(f.macroMax) or f.macroMax ~= book.max then return end
    local ok, index = pcall(f.GetSelectedIndex, f)
    if not ok or not B.Public(index) then return end
    if #book.entries == 0 and not index then return 0 end
    if integer(index, 1, #book.entries) and B.Call(f.GetMacroDataIndex, f, index) == book.base+index then
        return index
    end
end

-- Indices can move on either operation. Check the entire resulting collection by content, never by name or order: a character can
-- have several macros of one name, and WoW sorts those anew with every change (zentrale #80, a monk with "Heal" three times).
-- Returns the number of the new macro, or true after a removal.
function M.Delta(before, after, addition, removal)
    if not after or before.base ~= after.base or before.max ~= after.max
        or not M.Equal(before.owner, after.owner) or not M.Equal(before.account, after.account)
        or #after.entries ~= #before.entries + (addition and 1 or -1) then return false end
    local seen = {}
    local function find(entry)
        for i, live in ipairs(after.entries) do
            if not seen[i] and M.Equal(entry, live) then seen[i] = true return i end
        end
    end
    for i, old in ipairs(before.entries) do if i ~= removal and not find(old) then return false end end
    if not addition then return true end
    local new = find(addition)
    return new and after.base+new or false
end

-- Blizzard can renumber surviving macros before DeleteMacro/CreateMacro returns.
function M.Watch(book, selection)
    local watched, state = {}, B.state
    if state and state.enabled then
        for slot, owned in pairs(state.managed) do
            if B.Table(owned) and owned.kind == "macro" and not state.protected[slot] and B.Text(owned.name)
                and book.names[owned.name:lower()] == owned.id and B.Same(B.Read(slot), owned)
                and B.VerifiedMacro(owned, true) then watched[slot] = owned end
        end
    end
    if not M.Equal(book, M.Library()) or not M.Ready(book, selection)
        or (selection and M.Selection(book) ~= selection) then return false end
    M.busy = watched
    return true
end

function M.Reindex(slot, owned, id)
    -- Saved undo records can be separate copies after a reload.
    local layout = owned.key and B.state.tartarus or B.state
    for _, step in ipairs(layout.undo or {}) do
        if B.Table(step) and step.slot == slot and step.applied and M.Equal(step.before, owned) then
            step.before.id = id
        end
    end
    owned.id = id
end

function M.Finish(before, addition, removal)
    local watched, state = M.busy, B.state
    M.busy = nil
    local after = M.Library()
    local changed = M.Delta(before, after, addition, removal)
    for slot, owned in pairs(watched) do
        if state.managed[slot] == owned and not state.protected[slot] then
            local id = changed and after.names[owned.name:lower()]
            local live = B.Read(slot)
            if id and id > after.base and id ~= owned.id and live and live.kind == "macro" and live.id == id then
                M.Reindex(slot, owned, id)
            end
            if removal and changed and owned.name == before.entries[removal].name and live and live.kind == "empty" then
                B.ReleaseSlot(slot)
            else B.CheckSlot(slot) end
        end
    end
    return after, changed
end

-- twin: a macro of the same name may exist already. Only for bringing back what was there before.
function M.Create(book, entry, selection, twin)
    if M.busy or M.createDenied or not M.Ready(book, selection) or not M.Captured(entry)
        or type(CreateMacro) ~= "function" or #book.entries >= book.max
        or not twin and book.names[entry.name:lower()] or not M.Watch(book, selection) then return end
    local ok, index = pcall(CreateMacro, entry.name, entry.icon, entry.body, true)
    local after, actual = M.Finish(book, entry)
    if actual and B.keypadRun then M.Unhold(entry.name, entry.body, entry.icon) end
    if actual and ok and B.Number(index) and (twin or actual == index) then return after end
    M.createDenied = true
    return nil, actual and true or false
end

-- After an explicit confirmation the same macro exists again. Its backup would block the next restore. Exactly this one copy leaves the
-- newest backup that has it: a twin with another icon, a second one of the same kind and older backups stay.
function M.Unhold(name, body, icon)
    local backups = NRF.char and NRF.char.macroBackups
    local guid = B.Call(UnitGUID, "player")
    if not B.Table(backups) or not B.Text(guid) then return end
    if icon == nil then
        local index, scope = B.MacroLookup(name, true)
        icon = index and scope == "character" and B.Call(C_Macro and C_Macro.GetSelectedMacroIcon, index) or nil
    end
    for i=#backups,1,-1 do
        local backup = backups[i]
        if B.Table(backup) and B.Table(backup.entries) and B.Table(backup.owner) and backup.owner.guid == guid
            and backup.owner.client == Project.client and backup.owner.scope == "character" then
            for n=#backup.entries,1,-1 do
                local entry = backup.entries[n]
                if B.Table(entry) and entry.name == name and entry.icon == icon and B.RouteBody(entry.body) == B.RouteBody(body) then
                    if not B.Table(backup.rest) then backup.rest = {} end
                    backup.rest[#backup.rest+1] = table.remove(backup.entries, n)
                    if #backup.entries == 0 then table.remove(backups, i) end
                    return true
                end
            end
        end
    end
end

-- The keypad may use the name of a deleted macro again as long as the backup holds the same text.
function M.HeldOther(name, body)
    if not M.Held(name) then return false end
    if not B.keypadRun then return true end
    for _, backup in ipairs(NRF.char.macroBackups) do
        for _, entry in ipairs(B.Table(backup) and B.Table(backup.entries) and backup.entries or {}) do
            if B.Table(entry) and entry.name == name and B.RouteBody(entry.body) ~= B.RouteBody(body) then return true end
        end
    end
    return false
end

-- A deleted launcher must not be recreated by the normal UPDATE_MACROS or login refresh.
function M.Held(name)
    local backups = NRF.char and NRF.char.macroBackups
    if B.Table(backups) then
        local guid = B.Call(UnitGUID, "player")
        for _, backup in ipairs(backups) do
            if B.Table(backup) and B.Table(backup.entries) and B.Table(backup.owner)
                and backup.owner.client == Project.client and backup.owner.scope == "character"
                and (not B.Text(guid) or backup.owner.guid == guid) then
                for _, entry in ipairs(backup.entries) do
                    if B.Table(entry) and entry.name == name then return true end
                end
            end
        end
    end
end
end)
