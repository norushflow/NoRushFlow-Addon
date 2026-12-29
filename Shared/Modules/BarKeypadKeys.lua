-- Optional: take over the keypad's key bindings (zentrale #29). Only on the keypad page under "Advanced", never part of
-- Automatic or Preview. The list shows every change first, one confirmation writes it, undo only touches those keys.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local K, T = B.Keypad, B.Tartarus
local Keys = {}
K.Keys = Keys
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

-- Bar 1: 1 2 3 6 7 Q E, bar 2: the same with Shift, bar 3: F and G for the sequences. Same names in both clients.
local rows = {"MULTIACTIONBAR1BUTTON", "ACTIONBUTTON", "MULTIACTIONBAR2BUTTON"}
-- The rest of the 3 x 12 grid, the same in both clients (Retail since zentrale #77). A key that is free, on a bar or still on one of WoW's own defaults moves. Every other
-- use stays and is named, and so does a key whose slot holds something of the player.
local rest = {{2, "F8", 8}, {2, "F10", 9}, {2, "8", 10}, {2, "9", 11}, {2, "0", 12},
    {1, "SHIFT-F8", 8}, {1, "SHIFT-F10", 9}, {1, "SHIFT-8", 10}, {1, "SHIFT-9", 11}, {1, "SHIFT-0", 12},
    {3, "4", 3}, {3, "SHIFT-4", 4}, {3, "CTRL-Q", 5}, {3, "CTRL-X", 6}, {3, "CTRL-E", 7}, {3, "CTRL-2", 8}, {3, "CTRL-3", 9},
    {3, "CTRL-4", 10}, {3, "X", 11}, {3, "SHIFT-X", 12}}
local defaults = {"^ACTIONPAGE%d$", "^BONUSACTIONBUTTON%d+$", "^TOGGLEBAG%d$", "^TOGGLEBACKPACK$", "^SITORSTAND$"}
-- Retail (zentrale #77): two window keys that belong to the keypad set. Only a free key or WoW's own default on it moves.
local extras = Project.client == "Retail" and {{"SHIFT-M", "OPENALLBAGS", "^TOGGLEBATTLEFIELDMINIMAP$"}, {"F11", "TOGGLEFPS", "^TOGGLEBAG%d$"}} or {}
-- WoW's second key on the places of 9 and 0. The button shows only the first one, so the keypad keys looked wrong.
local doubles = {{"-", "9", "ACTIONBUTTON11"}, {"=", "0", "ACTIONBUTTON12"}}
local offsets = {ACTIONBUTTON=0, MULTIACTIONBAR1BUTTON=60, MULTIACTIONBAR2BUTTON=48, MULTIACTIONBAR3BUTTON=24}
-- nil: may move. Otherwise what the key does today.
local function occupied(key, target, now)
    if now == "" or now == target then return end
    local bar, n = now:match("^(%u+%d*BUTTON)(%d+)$")
    n = tonumber(n)
    if bar and (offsets[bar] or bar:find("^MULTIACTIONBAR%dBUTTON$")) then
        local offset = offsets[bar]
        if not offset or n <= (bar == "MULTIACTIONBAR2BUTTON" and 2 or bar == "MULTIACTIONBAR3BUTTON" and 0 or 7) then return end
        local content = K.slots.raw(offset+n)
        if content and (content.kind == "empty" or K.Own(offset+n)) then return end
        return now
    end
    for _, pattern in ipairs(defaults) do if now:find(pattern) then return end end
    return now
end
local saved
local account = Enum and Enum.BindingSet and Enum.BindingSet.Account or 1
local character = Enum and Enum.BindingSet and Enum.BindingSet.Character or 2

local function context(command)
    return C_KeyBindings and B.Call(C_KeyBindings.GetBindingContextForAction, command)
end
-- "" means free, nil means not readable.
local function action(key, area)
    local ok, command = pcall(GetBindingAction, key, false, area)
    if ok and B.Public(command) then return command or "" end
end
local function bind(key, command, area) return pcall(SetBinding, key, command ~= "" and command or nil, area) end
local function title(command)
    if command == "" then return tr("ohne Belegung", "not bound") end
    return B.Call(GetBindingName, command) or command
end

-- The client's own windows hold unsaved bindings. Saving now would keep them.
local function why()
    if InCombatLockdown() then return "combat" end
    if not B.state.enabled or B.state.profile ~= "tartarus" then return "api" end
    if K.busy then return "blocked" end
    for _, frame in ipairs({SettingsPanel or false, QuickKeybindFrame or false}) do
        if frame and B.Call(frame.IsShown, frame) ~= false then return "keysOpen" end
    end
    local set = B.Call(GetCurrentBindingSet)
    if type(SetBinding) ~= "function" or type(SaveBindings) ~= "function" or type(LoadBindings) ~= "function"
        or set ~= account and set ~= character then return "unreadable" end
    return nil, set
end

local function scope(set)
    return set == account and tr("Gilt für alle Charaktere, die Account-Tasten nutzen", "Applies to all characters using account key bindings")
        or tr("Gilt nur für diesen Charakter", "Applies to this character only")
end

local function plan()
    local reason, set = why()
    if reason then return nil, reason end
    local p = {set=set, changes={}, rows={scope(set)}}
    local wanted, lost = {}, {}
    for _, row in ipairs({2, 1, 3}) do for i, key in ipairs(T.rows[row]) do wanted[key] = rows[row]..i end end
    local stays = {}
    for _, def in ipairs(rest) do
        local command = rows[def[1]]..def[3]
        local now = action(def[2], context(command))
        if not now then return nil, "unreadable" end
        if occupied(def[2], command, now) then stays[#stays+1] = {key=def[2], now=now} else wanted[def[2]] = command end
    end
    local function change(key, after, area)
        local before = action(key, area)
        if not before then return false end
        if before ~= after then
            p.changes[#p.changes+1] = {key=key, before=before, after=after, area=area}
            p.rows[#p.rows+1] = T.Caption(key).."  ·  "..title(before).."  →  "..title(after)
            if before ~= "" then lost[#lost+1] = {command=before, area=area} end
        end
        return true
    end
    for _, row in ipairs({2, 1, 3}) do for _, key in ipairs(T.rows[row]) do
        local command = wanted[key]
        local area = context(command)
        if not change(key, command, area) then return nil, "unreadable" end
        -- The keypad needs exactly one key per place. A further one, like 4 on the fourth button, is released.
        local result = {pcall(GetBindingKey, command, false, area)}
        if not result[1] then return nil, "unreadable" end
        for i=2,#result do
            local other = result[i]
            if not B.Text(other) then return nil, "unreadable" end
            if not wanted[other] and not change(other, "", area) then return nil, "unreadable" end
        end
    end end
    for _, def in ipairs(rest) do
        local command = rows[def[1]]..def[3]
        if wanted[def[2]] and not change(def[2], command, context(command)) then return nil, "unreadable" end
    end
    for _, def in ipairs(doubles) do
        local area = context(def[3])
        if wanted[def[2]] == def[3] and action(def[1], area) == def[3] and not change(def[1], "", area) then return nil, "unreadable" end
    end
    for _, def in ipairs(extras) do
        local area = context(def[2])
        local now = action(def[1], area)
        if not now then return nil, "unreadable" end
        if now == "" or now:find(def[3]) then
            if not change(def[1], def[2], area) then return nil, "unreadable" end
        elseif now ~= def[2] then stays[#stays+1] = {key=def[1], now=now} end
    end
    for _, item in ipairs(stays) do
        p.rows[#p.rows+1] = "!  "..T.Caption(item.key).."  ·  "..title(item.now).."  ·  "..tr("bleibt, anders belegt", "stays, in use")
    end
    -- Name what loses its last key, for example strafing on Q and E.
    local moved, named = {}, {}
    for _, item in ipairs(p.changes) do moved[item.key] = true end
    for _, item in ipairs(lost) do
        local left = named[item.command]
        for i, key in ipairs({pcall(GetBindingKey, item.command, false, item.area)}) do
            if i > 1 and not moved[key] then left = true end
        end
        left = left or (item.command:find("^ACTIONBUTTON%d+$") or item.command:find("^MULTIACTIONBAR%dBUTTON%d+$")) -- Moving a bar key is the point of the list.
        if not left then
            p.rows[#p.rows+1] = "!  "..title(item.command).."  ·  "..tr("hat danach keine Taste mehr", "has no key left afterwards")
        end
        named[item.command] = true
    end
    if #p.changes == 0 then p.rows[#p.rows+1] = tr("Alle Tasten passen schon.", "All keys already match.") end
    return p
end

local function show(p, reason, done)
    K.shown, K.report, K.reason = nil, nil, nil
    Keys.shown, Keys.done = p, done
    if reason then K.reason = reason end
    if B.RefreshMenu then B.RefreshMenu() end
end

-- How many keys the list would change. Read only.
function Keys.Open()
    local p = plan()
    return p and #p.changes or 0
end

function Keys.Clear() Keys.shown, Keys.done = nil, nil end

function Keys.Preview()
    local p, reason = plan()
    show(p, reason)
    return p, reason
end

-- One backup per scope, account or character.
function saved()
    if not B.Table(NRF.char.keypadKeys) then NRF.char.keypadKeys = {} end
    return NRF.char.keypadKeys
end

-- All or nothing: a refused key loads the saved bindings again.
local function write(list, set)
    for _, item in ipairs(list) do bind(item.key, nil, item.area) end
    local good = true
    for _, item in ipairs(list) do if item.after ~= "" then bind(item.key, item.after, item.area) end end
    for _, item in ipairs(list) do good = good and action(item.key, item.area) == item.after end
    if good then
        good = pcall(SaveBindings, set)
    end
    if not good then pcall(LoadBindings, set) end
    return good
end

function Keys.Confirm()
    local shown = Keys.shown
    if not shown then return false end
    local p, reason = plan()
    if not p then show(nil, reason) return false, reason end
    if p.set ~= shown.set or not NRF.MacroTools.Equal(p.changes, shown.changes) then
        show(p)
        return false, "stale"
    end
    if #p.changes == 0 then show(nil) return true end
    -- A second import keeps the first state of each key.
    local store = saved()
    local old = store[p.set]
    local backup, known = {changes={}}, {}
    if B.Table(old) and B.Table(old.changes) then
        for _, item in ipairs(old.changes) do
            known[item.key] = {key=item.key, before=item.before, after=item.after, area=item.area}
            backup.changes[#backup.changes+1] = known[item.key]
        end
    end
    for _, item in ipairs(p.changes) do
        if known[item.key] and known[item.key].after == item.before then known[item.key].after = item.after
        elseif known[item.key] then known[item.key].before, known[item.key].after = item.before, item.after
        else backup.changes[#backup.changes+1] = {key=item.key, before=item.before, after=item.after, area=item.area} end
    end
    store[p.set] = backup
    if not write(p.changes, p.set) then
        store[p.set] = old
        show(nil, "keysFailed")
        return false, "keysFailed"
    end
    K.Relink()
    show(nil, nil, {tr("Tasten übernommen. „Automatisch“ belegt jetzt die Plätze.", "Keys taken over. \"Automatic\" now fills the slots."),
        scope(p.set)})
    return true
end

function Keys.CanUndo()
    local set = B.Call(GetCurrentBindingSet)
    local record = set and saved()[set]
    return B.Table(record) and B.Table(record.changes) and #record.changes > 0 or false
end

-- Only keys that still do what the import gave them. Later changes by the player stay.
function Keys.Undo()
    if not Keys.CanUndo() then return false end
    local reason, set = why()
    if reason then show(nil, reason) return false, reason end
    local list, kept = {}, {}
    for _, item in ipairs(saved()[set].changes) do
        if action(item.key, item.area) == item.after then
            list[#list+1] = {key=item.key, after=item.before, area=item.area}
        else kept[#kept+1] = T.Caption(item.key) end
    end
    if not write(list, set) then show(nil, "keysFailed") return false, "keysFailed" end
    saved()[set] = nil
    K.Relink()
    local lines = {tr("Tasten zurückgenommen.", "Keys restored.")}
    if #kept > 0 then
        lines[2] = tr("Seitdem selbst geändert, bleibt: ", "Changed by you since, stays: ")..table.concat(kept, ", ")
    end
    show(nil, nil, lines)
    return true
end
end)
