-- All character macros at once: saved first, deleted with one click, brought back from the same backup (28.12.2026, zentrale #80).
-- Works on the macro list alone. It needs no proof about unused action slots, and never touches general macros.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, M = NRF.Bars, NRF.MacroTools
local R = {}
M.Reset = R
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
-- All of these are checks of NoRushFlow. Only "refused" is an answer of WoW.
local why = {
    combat = tr("Im Kampf nicht möglich.", "Not possible in combat."),
    special = tr("Bitte Normalgestalt und normale Leiste wählen.", "Please use your normal form and the normal bar."),
    cursor = tr("Bitte zuerst den Mauszeiger leeren.", "Please empty the cursor first."),
    popup = tr("Bitte den offenen Makrodialog schließen.", "Please close the open macro dialog."),
    clickMode = tr("Bitte die Klickbindungen schließen.", "Please close click bindings."),
    editing = tr("Der Makrotext ist nicht gespeichert. Bitte ein anderes Makro anklicken.",
        "The macro text is not saved. Please select another macro."),
    tab = tr("Bitte den Reiter für Charaktermakros öffnen.", "Please open the character macros tab."),
    capture = tr("Ein Makro lässt sich nicht sichern: ", "A macro cannot be saved: "),
    identity = tr("Charakter nicht lesbar.", "Character not readable."),
    empty = tr("Keine Charaktermakros vorhanden.", "There are no character macros."),
    noBackup = tr("Keine passende Sicherung für diesen Charakter.", "No matching backup for this character."),
    storage = tr("Der Sicherungsspeicher ist nicht lesbar.", "The backup storage is not readable."),
    refused = tr("WoW hat die Makroänderung nicht ausgeführt.", "WoW did not carry out the macro change."),
    unread = tr("WoW zeigt die Makros gerade nicht an. Die Sicherung bleibt vollständig, „Rückgängig“ holt zurück, was fehlt.",
        "WoW does not list the macros right now. The backup stays complete, \"Undo\" brings back what is missing."),
}
-- A check without words of its own names itself, so that a report shows which one it was.
function R.Label(reason, detail)
    if not why[reason] then
        return tr("NoRushFlow kann die Makros gerade nicht prüfen: ", "NoRushFlow cannot check the macros right now: ")..tostring(reason)
    end
    return why[reason]..(reason == "capture" and tostring(detail or "?") or "")
end

local function copy(entry) return {name=entry.name, icon=entry.icon, body=entry.body} end

function R.Stack()
    local stack = NRF.char.macroBackups
    if stack == nil then return {} end
    if not B.Table(stack) then return end
    local n = 0
    for key, saved in pairs(stack) do
        if not B.Number(key) or key < 1 or key > #stack or key % 1 ~= 0 or not B.Table(saved) then return end
        n = n+1
    end
    return n == #stack and stack or nil
end

-- Everything that has to be true before anything changes. Two macros with the same name are no obstacle.
local function open()
    if not B.Table(NRF.char) or B.inWorld == false then return nil, "identity" end
    if B.Call(InCombatLockdown) ~= false then return nil, "combat" end
    if M.busy then return nil, "busy" end
    if not M.CharacterTab() then return nil, "tab" end
    local book, reason, partial = M.Library()
    if not book then
        if reason == "capture" then
            for _, entry in ipairs(partial.entries) do
                if not M.Captured(entry) then return nil, reason, entry.name end
            end
        end
        return nil, reason
    end
    local selection = M.Selection(book)
    if not selection then return nil, "tab" end
    local ready, problem = M.Ready(book, selection)
    if not ready then return nil, problem end
    if not R.Stack() then return nil, "storage" end
    return book, selection
end

-- What one click would delete.
function R.Plan()
    local book, reason, detail = open()
    if not book then return nil, reason, detail end
    if #book.entries == 0 then return nil, "empty" end
    if type(DeleteMacro) ~= "function" then return nil, "api" end
    return book
end

-- Slots with a macro, read before anything is deleted. An empty slot is reported while the deletion still runs and would look
-- like one the player has emptied. Afterwards those that lost their macro are free again. On the keys of the keypad this holds for
-- every macro, also one the player had put there or locked: the note about it would only keep the key empty.
local function placed()
    local state, K, slots, seen, own = B.state, B.Keypad, {}, {}, {}
    local function add(slot)
        if seen[slot] then return end
        seen[slot], slots[#slots+1] = true, slot
        if K and K.Own(slot) then own[#own+1] = slot end
    end
    for slot, owned in pairs(B.Table(state) and B.Table(state.managed) and state.managed or {}) do
        if B.Table(owned) and owned.kind == "macro" and B.Text(owned.name) and not state.protected[slot] then add(slot) end
    end
    for _, target in ipairs(K and K.Active() and K.Grid and K.Grid.Field() or {}) do
        local live = B.Read(target.slot)
        if live and live.kind == "macro" then add(target.slot) end
    end
    return slots, own
end
local function settle(slots, own)
    if B.Keypad then B.Keypad.Emptied(own) end
    for _, slot in ipairs(slots) do
        local live = B.Read(slot)
        if live and live.kind == "empty" then
            B.ReleaseSlot(slot)
            local marks = B.Table(B.state) and B.Table(B.state.slots) and B.state.slots
            if marks and (marks[slot] == "lock" or marks[slot] == "keep") then marks[slot] = nil end
        end
    end
end

-- What of the list is not among the live macros, one for one.
local function missing(entries, live)
    local seen, rest = {}, {}
    for _, entry in ipairs(entries) do
        local found
        for i, other in ipairs(live) do
            if not seen[i] and M.Equal(entry, other) then seen[i], found = true, true break end
        end
        if not found then rest[#rest+1] = entry end
    end
    return rest
end

-- A backup holds what is gone (`entries`) and the macros of the same names that stayed or are back already (`rest`). Together they are
-- what the character had. Only so a twin that is still there does not pass for the one that is gone.
function R.Twins(entries, live)
    local names, twins = {}, {}
    for _, entry in ipairs(entries) do names[entry.name:lower()] = true end
    for _, entry in ipairs(live) do if names[entry.name:lower()] then twins[#twins+1] = copy(entry) end end
    return twins
end
-- What of a backup has to be created now, what is there already, and the names something else has taken since then.
local function compare(saved, live)
    local rest, wanted, taken = {}, {}, {}
    for _, entry in ipairs(B.Table(saved.rest) and saved.rest or {}) do if M.Captured(entry) then rest[#rest+1] = copy(entry) end end
    for _, entry in ipairs(saved.entries) do if M.Captured(entry) then wanted[#wanted+1] = copy(entry) end end
    local others = missing(live, rest) -- The twins first: what is left over can be one of the wanted.
    for _, entry in ipairs(missing(others, wanted)) do taken[entry.name:lower()] = true end
    local open = missing(wanted, others)
    return open, missing(wanted, open), rest, taken
end

-- Returns the number of macros that are really gone. A second value says that WoW stopped it, the third names what is still there.
function R.Delete()
    local book, reason, detail = R.Plan()
    if not book then return nil, reason, detail end
    local stack = R.Stack()
    local saved = {owner=book.owner, entries={}, all=true}
    for i, entry in ipairs(book.entries) do saved.entries[i] = copy(entry) end
    stack[#stack+1] = saved
    NRF.char.macroBackups = stack
    local slots, own = placed()
    M.busy = {}
    local live = book
    -- From the end, so that no index moves. Every step is read again from WoW.
    pcall(function()
        for n=#book.entries,1,-1 do
            local ok, result = pcall(DeleteMacro, live.base+n)
            local after = M.Library()
            if not after or not M.Delta(live, after, nil, n) then break end
            live = after
            if not ok or not B.Public(result) or result == false then break end
        end
    end)
    M.busy = nil
    M.deleteDenied, M.createDenied = nil, nil -- One refusal must not decide the next click.
    settle(slots, own)
    -- Counted from what WoW lists now, not from the calls. Without that list nothing is known, and the backup keeps everything.
    local now = M.Library()
    if not now then return nil, "unread" end
    local left = now.entries
    saved.entries = missing(saved.entries, left)
    saved.rest = R.Twins(saved.entries, left)
    local done = #saved.entries
    if done == 0 then table.remove(stack) end
    if #left == 0 then return done end
    local names = {}
    for _, entry in ipairs(left) do names[#names+1] = entry.name end
    return done, "refused", names
end

-- The one click of both macro windows, with the words for its result. The sequences for F and G follow by themselves where the
-- keypad takes care of the bars, as soon as the macro window is closed.
function R.Click()
    local done, reason, detail = R.Delete()
    if not done and reason == "unread" then
        if B.Keypad then B.Keypad.Cleared() end
        return R.Label(reason)
    end
    if not done then return tr("Nichts gelöscht. ", "Nothing deleted. ")..R.Label(reason, detail) end
    local text = tr("Gelöscht: ", "Deleted: ")..done..". "
    if reason then
        text = text..tr("Nicht gelöscht: ", "Not deleted: ")..table.concat(detail, ", ")..". "..R.Label(reason).." "
    end
    if done == 0 then return text end
    local follows = B.Keypad and B.Keypad.Cleared()
    return text..tr("„Rückgängig“ holt sie zurück.", "\"Undo\" brings them back.")
        ..(follows and " "..tr("Beim Schließen dieses Fensters kommen die Makros für F und G.",
            "The macros for F and G arrive when you close this window.") or "")
end

function R.Undo()
    local done, reason, names = R.Restore()
    if not done then return R.Label(reason, names) end
    if #names > 0 then
        return tr("Wiederhergestellt: ", "Restored: ")..done..". "
            ..tr("Noch in der Sicherung, Name belegt oder kein Platz: ", "Still in the backup, name taken or no room: ")
            ..table.concat(names, ", ")
    end
    return tr("Wiederhergestellt: ", "Restored: ")..done..". "..tr("Leistenplätze bleiben leer.", "Action slots stay empty.")
end

-- For the button: how many it deletes, before the click.
function R.Count()
    local _, count = B.Call(GetNumMacros)
    return B.Number(count) and count or 0
end
R.what = tr("Löscht jedes Makro dieses Charakters, auch eigene und fremde. Allgemeine Makros bleiben. „Rückgängig“ holt sie zurück.",
    "Deletes every macro of this character, also your own and those of other addons. General macros stay. \"Undo\" brings them back.")

-- Creates what is missing. What cannot come back stays in the backup and is named.
function R.Restore()
    local book, selection, detail = open()
    if not book then return nil, selection, detail end
    local stack = R.Stack()
    local saved = stack[#stack]
    if not saved or not B.Table(saved.entries) or not M.Equal(saved.owner, book.owner) then return nil, "noBackup" end
    local left, names, done = {}, {}, 0
    for _, entry in ipairs(saved.entries) do if not M.Captured(entry) then left[#left+1] = entry end end
    -- A name the player has used for something else since then stays with the new macro. Two of one name in the backup both come back.
    local wanted, present, rest, taken = compare(saved, book.entries)
    for _, entry in ipairs(present) do rest[#rest+1] = entry end
    M.createDenied = nil
    for _, entry in ipairs(wanted) do
        local after = not taken[entry.name:lower()] and M.Create(book, entry, M.Selection(book), true)
        if after then book, done, rest[#rest+1] = after, done+1, entry
        else left[#left+1] = entry end
    end
    saved.rest = rest
    for _, entry in ipairs(left) do names[#names+1] = tostring(B.Table(entry) and entry.name or "?") end
    if #left == 0 then table.remove(stack) else saved.entries = left end
    return done, nil, names
end
end)
