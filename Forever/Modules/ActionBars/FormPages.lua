local _, Project = ...
-- The bear page in the real client (zentrale #80). Up to test.54 its spells were planned for the right slots and the client did not take
-- them. The saved data proves that much, not why. So every attempt is noted here, and two more ways are tried: the spell from its place in
-- the spellbook, and the slot while the form is active. The note stays in our own character data (formPageLog), nothing is sent.
-- test.58 showed that nothing was planned at all: one slot without a clear answer took the whole page out of the plan, without a word.
Project.Register("Forever", "NRF", function(_, NRF)
local B = NRF.Bars
local T, K = B.Tartarus, B.Keypad
if not T or not K then return end
local LIMIT = 40
local owed = {} -- slot -> change that the client refused outside the form

local function now() return B.Call(GetServerTime) or 0 end
local function note(entry)
    if not B.Table(NRF.char) then return end
    local log = B.Table(NRF.char.formPageLog) and NRF.char.formPageLog or {}
    NRF.char.formPageLog = log
    entry.time, entry.build = now(), B.Call(C_AddOns and C_AddOns.GetAddOnMetadata, "NoRushFlow", "Version")
    log[#log+1] = entry
    while #log > LIMIT do table.remove(log, 1) end
    return entry
end
local function shown(...)
    local parts = {}
    for i=1,select("#", ...) do
        local value = select(i, ...)
        parts[i] = value == nil and "-" or B.Public(value) and tostring(value) or "?"
    end
    return table.concat(parts, " ")
end
local function content(slot)
    local has = C_ActionBar and C_ActionBar.HasAction or HasAction
    return shown(B.Call(GetActionInfo, slot)).." | "..shown(B.Call(has, slot))
end

-- An action the client itself cannot name any more: no kind, no picture, no text, yet HasAction does not say "empty". The player sees an
-- empty button. Such a slot of a form page counts as empty. Should something real come off it, B.Place puts it back.
local function blank(slot)
    local ok, kind = pcall(GetActionInfo, slot)
    if not ok or not B.Public(kind) or kind ~= nil then return false end
    local api = C_ActionBar or {}
    for _, check in ipairs({api.GetActionTexture or GetActionTexture or false, api.GetActionText or GetActionText or false}) do
        if check then
            local fine, value = pcall(check, slot)
            if not fine or not B.Public(value) or value ~= nil and value ~= "" and value ~= 0 then return false end
        end
    end
    return true
end
local read = B.Read
function B.Read(slot, index, page)
    local live = read(slot, index, page)
    if not live and page and not index and B.ValidFormSlot(slot, page) and blank(slot) then return {kind="empty"} end
    return live
end

-- One slot as text, with HasAction where it contradicts the rest.
local function plain(slot)
    local kind, id = B.Call(GetActionInfo, slot)
    local has = shown((B.Call(C_ActionBar and C_ActionBar.HasAction or HasAction, slot)))
    return (kind == nil and "-" or shown(kind, id))..(has ~= (kind == nil and "false" or "true") and " has "..has or "")
end

local formOf = {[768]=7, [5487]=9, [9634]=9}
local function active()
    local n = B.Call(GetNumShapeshiftForms)
    for i=1,B.Number(n) and n or 0 do
        local _, on, _, spell = B.Call(GetShapeshiftFormInfo, i)
        if on == true then return B.Number(spell) and formOf[spell] or -1 end
    end
    return 0
end
local function offset() return B.Call(C_ActionBar and C_ActionBar.GetBonusBarOffset or GetBonusBarOffset) end

-- Two ways to the same spell. The second takes it from its place in the spellbook, like the player's own drag.
local ways = {
    {"id", function(id) return C_Spell.PickupSpell(id) end},
    {"book", function(id)
        local book = C_SpellBook
        local index, bank = book.FindSpellBookSlotForSpell(id)
        if index then return book.PickupSpellBookItem(index, bank) end
    end},
}
local function try(change, entry)
    local slot, act = change.slot, change.after
    for _, way in ipairs(ways) do
        if InCombatLockdown() or not B.CursorFree() then entry.stop = "busy" return false end
        local ok, fault = pcall(way[2], act.id)
        local kind, _, _, id, base = B.Call(GetCursorInfo)
        entry[way[1]] = shown(kind, id, base)..(ok and "" or " ! "..tostring(fault))
        if kind == "spell" and B.Number(id) and (id == act.id or base == act.id or id == act.override) then
            local placed, problem = pcall(PlaceAction, slot)
            entry[way[1]] = entry[way[1]].." > "..content(slot)..(placed and "" or " ! "..tostring(problem))
        end
        if not B.CursorFree() then pcall(ClearCursor) end
        if B.Same(B.Read(slot, nil, change.formPage), act) then entry.done = way[1] return true end
    end
    return false
end
local function begin(change, reason)
    return {slot=change.slot, spell=change.after.id, page=change.formPage, form=active(), offset=offset(), reason=reason}
end

local function cursor() local kind = B.Call(GetCursorInfo) return kind end
local place = B.Place
function B.Place(change)
    local odd = change.formPage and B.Table(change.before) and change.before.kind == "empty"
        and B.Call(C_ActionBar and C_ActionBar.HasAction or HasAction, change.slot) ~= false
    local ok, reason = place(change)
    if odd then
        local entry = begin(change, "blank")
        entry.done = ok and "place" or nil
        if ok and cursor() ~= nil and not InCombatLockdown() then -- It held something of the player after all.
            entry.done, entry.back = nil, shown(B.Call(GetCursorInfo))
            pcall(PlaceAction, change.slot)
            if not B.CursorFree() then pcall(ClearCursor) end
            ok, reason = false, "stale"
        end
        entry.now = content(change.slot)
        note(entry)
        if reason == "stale" then return ok, reason end
    end
    if ok or not change.formPage or not B.Table(change.after) or change.after.kind ~= "spell" then return ok, reason end
    local entry = begin(change, reason or "refused")
    local live = B.Read(change.slot, nil, change.formPage)
    if not reason and not B.Blocked() and live and live.kind == "empty" and T.Allowed(change, true) and try(change, entry) then
        B.failedSlot, K.writes = nil, (K.writes or 0)+1
        note(entry)
        return true
    end
    note(entry)
    if not reason then owed[change.slot] = change end
    if C_Timer and C_Timer.After then -- A bar that is only told later would show here.
        C_Timer.After(1, function() entry.later = content(change.slot) end)
    end
    return ok, reason
end

-- Everything that also forbids placing elsewhere, except the bar of the form itself.
local function ready(form)
    if InCombatLockdown() or active() ~= form or not K.Active() or K.busy or not B.CursorFree() then return false end
    if C_PetBattles and C_PetBattles.IsInBattle and B.Call(C_PetBattles.IsInBattle) ~= false then return false end
    local api = C_ActionBar or {}
    for _, key in ipairs({"HasVehicleActionBar", "HasOverrideActionBar", "HasTempShapeshiftActionBar", "HasPossessBar"}) do
        local check = api[key] or _G[key]
        if check and B.Call(check) ~= false then return false end
    end
    local page, main = T.SeenFormPage(form), api.GetActionBarPage or GetActionBarPage
    return page and offset() == page-6 and (not main or B.Call(main) == 1) and page or false
end

local last
local function look()
    if not B.Table(B.state) or not K.Active() or NRF.RotationStore.Class() ~= "DRUID" then return end
    local form = active()
    if form ~= 7 and form ~= 9 then return end
    local page = ready(form)
    for slot, change in pairs(page and owed or {}) do
        if change.formPage == form then
            local live = B.Read(slot, nil, form)
            if not live or live.kind ~= "empty" or B.state.managed[slot] or B.state.protected[slot]
                or slot <= (page-1)*12 or slot > page*12 or not T.FormCandidate(change) then owed[slot] = nil
            else
                local entry = begin(change, "in form")
                if try(change, entry) then
                    owed[slot] = nil
                    B.state.managed[slot] = change.after
                    local undo = B.state.keypad.undo
                    if B.Table(undo) and not undo[slot] then
                        undo[slot] = {slot=slot, key=change.key, page=form, before={kind="empty"}, category=B.state.slots[slot]}
                    end
                end
                note(entry)
            end
        end
    end
    -- What this form really shows: page of the bar, slot of the first button and all twelve slots.
    local at = T.SeenFormPage(form)
    local button, parts = _G.ActionButton1, {}
    for i=1,at and 12 or 0 do
        parts[i] = plain((at-1)*12+i)
    end
    local text = shown(form, at, offset(), button and button.action).." : "..table.concat(parts, ", ")
    if text ~= last then last = text
        note({seen=text, open=next(owed) ~= nil, plan=T.formTrace and table.concat(T.formTrace, ", ")})
        T.formTrace = nil -- Also what a rebuild without a click had planned.
    end
end

local events, waiting = CreateFrame("Frame"), false
for _, event in ipairs({"UPDATE_SHAPESHIFT_FORM", "UPDATE_BONUS_ACTIONBAR", "PLAYER_REGEN_ENABLED"}) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function()
    if waiting or not C_Timer or not C_Timer.After then return end
    waiting = true
    C_Timer.After(.6, function() waiting = false pcall(look) end) -- After the page itself was observed.
end)

-- What a click found: known forms, learned spells of the bear page and what lies there afterwards.
local function found(way, ok, report)
    local learned, known, parts = B.Spellbook(), {}, {}
    for _, id in ipairs({6795, 6807, 1328617, 99, 5209, 779, 407995, 22842, 5211, 16857}) do
        local spell = learned(id, "form", true)
        if spell then known[#known+1] = shown(id, spell.id, spell.override) end
    end
    for slot=97,108 do parts[#parts+1] = plain(slot) end
    note({click=shown(way, ok, B.Table(report) and "report" or report), bear=shown(T.KnowsForm(9), T.SeenFormPage(9)),
        learned=table.concat(known, ", "), slots=table.concat(parts, ", "),
        plan=table.concat(T.formTrace or {"no plan"}, ", ")})
end
for _, way in ipairs({"Automatic", "Confirm"}) do
    local run = K[way]
    K[way] = function(...)
        T.formTrace = nil
        local ok, report = run(...)
        if NRF.RotationStore.Class() == "DRUID" then pcall(found, way, ok, report) end
        return ok, report
    end
end
-- The same for a rebuild without a click. Its plan is noted, not the one of the click before.
local follow = K.Follow
function K.Follow(...)
    local kept, log = T.formTrace, NRF.char and NRF.char.formPageLog
    local count = B.Table(log) and #log or 0
    T.formTrace = nil
    local report = follow(...)
    log = NRF.char and NRF.char.formPageLog
    local noted = B.Table(log) and log[#log] and #log ~= count and log[#log].click -- A click kept for after the fight notes itself.
    if B.Table(report) and T.formTrace and not noted and NRF.RotationStore.Class() == "DRUID" then
        pcall(found, "Follow", report.ok, report)
    end
    T.formTrace = T.formTrace or kept
    return report
end
-- The buff key in Bear and Cat Form (zentrale #80). The client refuses Mark of the Wild and Gift of the Wild there (1.60.1.71619: SpellMisc
-- "not shapeshifted", SpellShapeshift only names two other forms). So the same key of the form page gets a macro of its own that
-- leaves the form first. Nothing happens without the player's key press, and the result says what the key does.
local S, M = K.Supplies, NRF.MacroTools
local buffs, PREFIX = {1126, 21849}, "NRFMarkForm"
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local function markOf(id)
    local family = T.KeypadSpellFamily or function(spell) return spell end
    for _, buff in ipairs(B.Number(id) and buffs or {}) do if family(id) == family(buff) then return true end end
    return false
end
-- The own macro with exactly this text, or the next free name for it.
local function buffMacro(body)
    local book, reason = M.Library()
    if not book then return nil, reason end
    local free
    for i=1,9 do
        local name = PREFIX..i
        local index = book.names[name:lower()]
        local entry = index and index > book.base and book.entries[index-book.base]
        if entry and entry.body == body then return name, nil, book, index end
        if not index then free = free or name end
    end
    return free, not free and "classRoom" or nil, book
end
local function buffReady(entry)
    local name, reason, book, index = buffMacro(entry.body)
    if name ~= entry.name then return false, reason or "stale" end
    if index then return true end
    if not M.Create(book, {name=name, icon=134400, body=entry.body}) then return false, "classCreate" end
    -- A new macro can move the numbers of the others.
    for slot, owned in pairs(B.state.managed) do if B.Table(owned) and owned.kind == "macro" then B.CheckSlot(slot) end end
    return true
end
local function buffKeys(p, list)
    if NRF.RotationStore.Class() ~= "DRUID" or not K.Grid or not K.Grid.On(p.mode) then return end
    local at, spell
    for _, entry in ipairs(list) do -- Where the normal page has it, so the key stays the same.
        local id = entry.slot and entry.slot <= 12 and (entry.kind == "macro" and entry.classSpell or entry.kind == "spell" and entry.id)
        if id and markOf(id) then at, spell = entry.slot, entry.kind == "macro" and entry.spell or entry.name end
    end
    if not at or not B.Text(spell) or spell:find("[%c%[%];/|]") then return end
    local bound = B.Call(GetBindingKey, "ACTIONBUTTON"..at)
    local body = "#showtooltip\n/cancelform\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..spell
    if #body > 255 then return end
    for _, form in ipairs({9,7}) do
        local page = T.KnowsForm(form) and T.SeenFormPage(form)
        local slot = page and (page-1)*12+at
        local content = slot and not S.Reserved(p, slot) and K.slots.raw(slot)
        if content then
            local supply = "form:"..form..":buff"
            local own = S.Owns(supply, slot, content)
            local key = B.labels[form == 9 and "bearPage" or "catPage"].." · "..(B.Text(bound) and bound or T.Caption("9"))
            if own or content.kind == "empty" and (p.mode == "full" or not S.Receipts()[supply]) then
                local name, reason, book, index = buffMacro(body)
                local new = name and not index
                for _, other in ipairs(new and list or {}) do if other.name == name then new = false end end
                -- The least important macro of all: a sequence on F or G can need one more than its plan names, for each of the two.
                if new and #book.entries+S.Creating(p, list)+2 >= book.max then name, reason = nil, "classRoom" end
                if name then
                    list[#list+1] = {supply=supply, slot=slot, key=key, kind="macro", name=name, body=body, create=new or nil,
                        spell=spell.."  ·  "..tr("verlässt die Gestalt", "leaves the form"), ready=buffReady}
                elseif reason then list[#list+1] = {key=key, note=spell.."  ·  "..K.Label(reason)} end
            elseif p.mode == "full" and content.kind ~= "empty" then
                list[#list+1] = {key=key, note=spell.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
            end
        end
    end
end
if S and M then
    local plan = S.Plan
    function S.Plan(p)
        local list = plan(p)
        buffKeys(p, list)
        return list
    end
end
B.FormPages = {Look=look, Owed=owed}
end)
