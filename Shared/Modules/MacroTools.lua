local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF, config)
local B, M = NRF.Bars, NRF.MacroTools

-- Only fixed check codes and the loop index belong in the preview.
local function slotFailure(slot, check)
    return "slots", check.." #"..slot
end

-- ActionButtonUtil and GamepadActionBarBindingUtil exclude the reserved buttons on each page.
-- This is a candidate range. Require the client's slot predicate and an independent end check too.
-- Forever: no fixed build number (zentrale #52, END/true #181 after 71542 became 71619). Every bound is measured on the
-- running client instead: 180 is no storage slot, each of 181..360 is one, 361..600 are none, and 361 is empty.
local function gamepadRange()
    if Project.client ~= "Forever" then return end
    local pad = Constants and Constants.GamepadActionBarConstants
    if not B.Table(pad) or not B.Table(C_GamepadUI) then return end
    local function matches(key, value)
        return B.Number(pad[key]) and pad[key] == value
    end
    if not matches("NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 96)
        or not matches("NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 3)
        or not matches("NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 4)
        or not matches("NUM_SLOTS_PER_GAMEPAD_ACTION_BAR", 8)
        or not matches("NUM_GAMEPAD_STANCE_ACTION_BARS", 5) then return end
    local first = B.Call(C_GamepadUI.GetFirstGamepadActionStorageSlotIndex)
    if not B.Number(first) or first % 1 ~= 0 or first < 181 then return end
    -- Seen in the game: storage is 181..360 even when the visible normal/stance page counts describe only 124 entries.
    if first~=181 or B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex,180)~=false then return end
    for slot=361,600 do
        if B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex,slot)~=false then return end
    end
    return first,360,true
end

-- RequiresValidActionSlot fails with ReturnNothing. A nil result or false is not that guarantee.
local function checkEnd(slot, ok, ...)
    if not ok then return slotFailure(slot, "END/API") end
    if select("#", ...) == 0 then return end
    local extra = ...
    if not B.Public(extra) then return slotFailure(slot, "END/SECRET") end
    if extra == false then return slotFailure(slot, "END/false") end
    if extra == true then return slotFailure(slot, "END/true") end
    if extra == nil then return slotFailure(slot, "END/nil") end
    return slotFailure(slot, "END/OTHER")
end

-- Include hidden pages, bonus bars and slots that the placement assistant never writes.
local function references(book, rows)
    local api = C_ActionBar
    if not api or type(api.HasAction) ~= "function" then return "slots", "HAS/API" end
    if type(GetActionInfo) ~= "function" then return "slots", "INFO/API" end
    if not B.Public(NUM_ACTIONBAR_SLOTS) then return "slots", "LIMIT/SECRET" end
    local first,last,foreverRange=gamepadRange()
    -- A global supplied by another addon cannot certify the end of action storage.
    local limit = last or 180
    if NUM_ACTIONBAR_SLOTS ~= nil and not B.Number(NUM_ACTIONBAR_SLOTS) then return "slots", "LIMIT" end
    if last and NUM_ACTIONBAR_SLOTS and NUM_ACTIONBAR_SLOTS~=last
        and not (foreverRange and NUM_ACTIONBAR_SLOTS==304) then return "slots", "LIMIT/CONFLICT" end
    for slot=1,limit do
        if first and slot >= first and B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, slot) ~= true then
            return slotFailure(slot, "PAD")
        end
        local has = B.Call(api.HasAction, slot)
        if has ~= true and has ~= false then return slotFailure(slot, "HAS") end
        local ok, kind, id, sub = pcall(GetActionInfo, slot)
        if not ok then return slotFailure(slot, "INFO/API") end
        if not B.Public(kind) or not B.Public(id) then return slotFailure(slot, "INFO/SECRET") end
        if not B.Public(sub) then return slotFailure(slot, "SUB/SECRET") end
        if has == true then
            if not B.Text(kind) then return slotFailure(slot, "TYPE") end
            if kind == "macro" then
                if not B.Number(id) then return slotFailure(slot, "REF") end
                local text = B.Call(api.GetActionText, slot)
                if not B.Text(text) then return slotFailure(slot, "TEXT") end
                local index = book.names[text:lower()]
                if not index or index < 1 then return slotFailure(slot, "LOOKUP") end
                -- With a spell/item subtype the reported ID can be the spell/item instead.
                if id ~= index and sub ~= "spell" and sub ~= "item" then
                    return slotFailure(slot, "MATCH")
                end
                local row = rows[index-book.base]
                if row then row.slots[#row.slots+1] = slot end
            end
        elseif kind ~= nil or id ~= nil or sub ~= nil then return slotFailure(slot, "EMPTY") end
    end
    if first and B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, limit+1) ~= false then
        return slotFailure(limit+1, "PAD/END")
    end
    if not first and NUM_ACTIONBAR_SLOTS then return "slots", "LIMIT/API" end
    local problem, check
    if foreverRange then
        local slot=limit+1
        local function endHas(ok,...)
            if ok and (select("#",...)==0 or (select("#",...)==1 and B.Public((...)) and (...)==false)) then return end
            return slotFailure(slot,"END/HAS")
        end
        problem,check=endHas(pcall(api.HasAction,slot))
        if not problem then
            local ok,kind,id,sub=pcall(GetActionInfo,slot)
            if not ok or not B.Public(kind) or not B.Public(id) or not B.Public(sub)
                or kind~=nil or id~=nil or sub~=nil then return slotFailure(slot,"END/INFO") end
        end
    else
        problem,check=checkEnd(limit+1,pcall(api.HasAction,limit+1))
    end
    if problem then return problem,check end
    if not first then return "slots", "LIMIT/API" end
    local bindings = B.Call(C_ClickBindings and C_ClickBindings.GetProfileInfo)
    local macro = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Macro
    if not B.Table(bindings) or not B.Number(macro) then return "bindings" end
    for _, binding in pairs(bindings) do
        if not B.Table(binding) or not B.Number(binding.type) then return "bindings" end
        if binding.type == macro then
            local id = binding.actionID
            if not B.Number(id) or id % 1 ~= 0 or not (book.account[id] or rows[id-book.base]) then return "bindings" end
            -- A deletion below a click binding can also change the index it points to.
            if id > book.base then return "bound" end
        end
    end
    for _, row in ipairs(rows) do
        local ok, key, other = pcall(GetBindingKey, "MACRO "..row.name)
        if not ok or not B.Public(key) or not B.Public(other)
            or (key ~= nil and not B.Text(key)) or (other ~= nil and not B.Text(other)) then return "bindings" end
        if key or other then row.bound = true end
    end
end

local function linked(data, name, index, seen)
    if type(data) ~= "table" or seen[data] then return false end
    seen[data] = true
    if (data.kind == "macro" or data.action == "macro") and (data.id == index or data.value == index) then
        return true
    end
    if data.type == Enum.ClickBindingType.Macro and data.actionID == index then return true end
    if B.Text(data.text) and data.text:find(name.."%f[^%d]") then return true end
    for key, value in pairs(data) do
        if key == name or value == name or linked(value, name, index, seen) then return true end
    end
    return false
end

-- Last per-character preset format before the class store (69c77da). Reject later/custom fields.
local function legacySignature(record)
    if record.macroFormat or record.resetMode ~= "combat" or not B.Text(record.label)
        or record.priority or record.fallback or record.combatPriority then return end
    local parts = {record.label}
    for _, step in ipairs(record.steps) do
        if step.macro or step.channeled or not B.Text(step.name) then return end
        parts[#parts+1] = step.name..":"..(step.repeats or 1)..(step.oncePerTarget and "o" or "")
            ..(step.mouseover and "m" or "")..(step.assistant and ":assistant:"..step.assistant or "")
            ..(step.castName and ":cast:"..step.castName or "")
    end
    if record.attack then parts[#parts+1] = record.attack end
    return table.concat(parts, "|")
end

-- These exact names and bodies came from the private pre-editor Forever build.
-- A newly created rotation must already have replaced that role on its fixed key.
local retiredDruidTests={["NRF Druid Bear"]="bear",["NRF Druid Cast"]="caster"}
local function retiredDruid(entry, book, role)
    if Project.client~="Forever" or book.owner.client~="Forever" or book.owner.scope~="character"
        or not NRF.RotationStore or NRF.RotationStore.Class()~="DRUID" or not B.state
        or B.state.profile~="tartarus" or not B.Tartarus then return "unknown" end
    local key=role=="bear" and "F" or "G"
    local slot=B.Tartarus.Resolve(key)
    local replacement=slot and B.state.managed[slot]
    if not B.Table(replacement) or replacement.key~=key or replacement.dpsRole~=role
        or B.state.protected[slot] or not B.Same(B.Read(slot),replacement)
        or not B.VerifiedMacro(replacement,true) then return "linked" end
    if entry.icon~=134400 then return "edited" end
    local function knownName(id)
        local spell=B.SpellName(id)
        if B.Text(spell) and not spell:find("[%c%[%],;|/]") then return spell end
    end
    local expected=false
    if role=="bear" then
        local name=knownName(6807)
        if not name then return "unknown" end
        for form=1,20 do
            local cond="[form:"..form..",harm,nodead]"
            if B.RouteBody(entry.body)=="#showtooltip "..name.."\n/startattack "..cond.."\n/cast "..cond.." "..name then
                expected=true;break
            end
        end
    else
        local wrath,moonfire=knownName(5176),knownName(8921)
        if not wrath then return "unknown" end
        local heading,tail="#showtooltip "..wrath.."\n","/cast [noform,harm,nodead] "..wrath
        local body=B.RouteBody(entry.body)
        expected=body==heading..tail or moonfire and body==heading
            .."/castsequence [noform,harm,nodead] reset=target/combat "..moonfire..", null\n"..tail
    end
    if not expected then return "edited" end
    -- A general macro can call a character macro by name. Don't touch or disclose its text.
    for index,name in pairs(book.account) do
        local live,_,body=B.Call(GetMacroInfo,index)
        if live~=name or not B.Text(body) then return "unknown" end
        if body:find(entry.name,1,true) then return "linked" end
    end
    return "orphan"
end

local function ownership(entry, index, book)
    local char, db, name = NRF.char, NRF.db, entry.name
    local heal = name:match("^NRFHeal[1-9]%d?$")
    local serial = name:match("^NRFRot([1-9]%d*)$")
    local retired=retiredDruidTests[name]
    if not heal and not serial and not retired then return "unknown" end
    for _, other in ipairs(book.entries) do
        if other ~= entry and (retired and other.body:find(name,1,true)
            or not retired and other.body:find(name.."%f[^%d]")) then return "linked" end
    end
    local state = char.barAssistant or {}
    local layout = state.tartarus or {}
    local seen = {}
    if linked(char.presetKeys, name, index, seen) or linked(db.rotationStore, name, index, seen)
        or linked(db.rings, name, index, seen) or linked(db.bars, name, index, seen)
        or linked(char.actions, name, index, seen) or linked(B.CharacterSlots and B.CharacterSlots(), name, index, seen)
        or linked(state.managed, name, index, seen) or linked(state.undo, name, index, seen)
        or linked(layout.undo, name, index, seen) then return "linked" end
    if retired then return retiredDruid(entry,book,retired) end
    if heal then
        local receipt = layout.heals and layout.heals[name]
        if not B.Text(receipt) then return "unknown" end
        if layout.macro then return "linked" end
        if receipt ~= entry.body or entry.icon ~= 134400
            or not receipt:match("^#showtooltip\n/cast %[@mouseover,help,nodead%]%[@target,help,nodead%]%[@player%] [^%c%[%];/|]+$") then
            return "edited"
        end
        return "orphan"
    end
    if char.rotationsMigrated ~= true or not B.Number(char.rotationSerial)
        or tonumber(serial) > char.rotationSerial then return "unknown" end
    for key in pairs(config.character.rotationImported or {}) do
        if key == name or key:match(":"..name.."$") then return "unknown" end
    end
    -- Only a retained per-character original can identify a retired launcher. A class preset cannot.
    local previous
    for _, record in pairs(char.rotations or {}) do
        if record.key == name then
            if previous then return "duplicate" end
            previous = record
        end
    end
    local compiler = NRF.RotationCompiler
    if not previous or (previous.preset ~= "damage" and previous.preset ~= "heal") or previous.presetCustom
        or not B.Text(previous.presetSig) or not B.Table(previous.steps) or not B.Table(previous.steps[1])
        or previous.presetSig ~= legacySignature(previous) then return "unknown" end
    local successor = char.presetKeys and char.presetKeys[previous.preset]
    if not successor or successor == name or not B.Rotation(nil, successor, previous.preset) then return "unknown" end
    local plan = compiler.Compile(previous)
    if not plan or plan.body ~= previous.body or entry.body ~= previous.body then return "edited" end
    local icon = entry.body:sub(1, #compiler.TOOLTIP_LINE) == compiler.TOOLTIP_LINE and compiler.QUESTION_ICON
        or previous.steps[1].icon or compiler.QUESTION_ICON
    if entry.icon ~= icon then return "edited" end
    return "orphan"
end

local function copy(entry)
    return {name=entry.name, icon=entry.icon, body=entry.body}
end

local function snapshot(owner, entries)
    local saved = {owner={}, entries={}}
    for k,v in pairs(owner) do saved.owner[k] = v end
    for i, entry in ipairs(entries) do saved.entries[i] = copy(entry) end
    return saved
end

local function dense(list)
    if not B.Table(list) then return false end
    local count = 0
    for i in pairs(list) do
        if not B.Number(i) or i < 1 or i % 1 ~= 0 or i > #list then return false end
        count = count+1
    end
    return count == #list
end

local function restorePlan(plan, stack)
    local saved = stack[#stack]
    local book = plan.book
    if not saved then plan.error = "noBackup" return end
    if not M.Equal(saved.owner, book.owner) then plan.error = "identity" return end
    if not dense(saved.entries) or #saved.entries == 0 then plan.error = "capture" return end
    local names = {}
    for _, item in ipairs(saved.entries) do
        if not M.Captured(item) or names[item.name:lower()] then plan.error = "capture" return end
        local key, entry = item.name:lower(), copy(item)
        names[key] = true
        local id = book.names[key]
        local row = {name=entry.name, slots={}, reason="restore"}
        if id then
            if M.Equal(book.entries[id-book.base], entry) then row.reason = "present"
            else row.reason, plan.error = "duplicate", "duplicate" end
        else
            plan.targets[#plan.targets+1] = entry
        end
        plan.rows[#plan.rows+1] = row
    end
    plan.backup = snapshot(book.owner, saved.entries)
    if #plan.targets+#book.entries > book.max then plan.error = "full" end
end

local function review(mode)
    local plan = {mode=mode, rows={}, targets={}}
    if M.busy then plan.error = "blocked" return plan end
    if not M.CharacterTab() then plan.error = "tab" return plan end
    if not B.Table(NRF.char) or B.inWorld == false then plan.error = "identity" return plan end
    local book, problem, partial = M.Library()
    if not book then
        plan.error = problem
        if partial then
            plan.book = partial
            for i, entry in ipairs(partial.entries) do
                plan.rows[i] = {name=entry.name, slots={}, reason=problem}
            end
        end
        return plan
    end
    plan.book, plan.selection = book, M.Selection(book)
    local ready, reason = M.Ready(book, plan.selection)
    if not ready then plan.error = reason
    elseif not plan.selection then plan.error = "identity" end
    local stack = NRF.char.macroBackups or {}
    if not dense(stack) then plan.error = "capture" return plan end
    plan.depth = #stack
    if M.createDenied or type(CreateMacro) ~= "function" then plan.error = "api" end
    for _, id in pairs(book.names) do
        if id < 0 then plan.error = "duplicate" end
    end
    if mode == "restore" then restorePlan(plan, stack) return plan end
    if mode ~= "clean" and mode ~= "all" then plan.error = "blocked" return plan end
    if M.deleteDenied or type(DeleteMacro) ~= "function" then plan.error = "api" end
    for i, entry in ipairs(book.entries) do plan.rows[i] = {name=entry.name, slots={}} end
    if reason == "combat" or reason == "special" then return plan end
    problem, plan.slotCheck = references(book, plan.rows)
    plan.error = plan.error or problem
    for i, row in ipairs(plan.rows) do
        if book.names[row.name:lower()] == -1 then row.reason = "duplicate"
        elseif problem then row.reason = problem
        elseif row.bound then
            row.reason = "bound"
            if mode == "all" then plan.error = "bound" end
        elseif mode == "all" then row.reason = "remove"
        elseif #row.slots > 0 then row.reason = "used"
        else row.reason = ownership(book.entries[i], book.base+i, book) end
        if row.reason == "orphan" or row.reason == "remove" then
            plan.targets[#plan.targets+1] = copy(book.entries[i])
        end
    end
    return plan
end

function M.Preview(mode)
    local ok, plan = pcall(review, mode)
    if ok then return plan end
    return {mode=mode, rows={}, targets={}, error="api"}
end

local function apply(plan)
    local book, mode = plan.book, plan.mode
    local char = NRF.char
    local stack = char.macroBackups or {}
    local original = plan.backup or {owner=book.owner, entries=plan.targets}
    if mode ~= "restore" then
        stack[#stack+1] = snapshot(book.owner, plan.targets)
        char.macroBackups = stack
    end
    local done = 0
    for n=#plan.targets,1,-1 do
        local entry = plan.targets[n]
        local live = M.Preview(mode)
        if live.error or char ~= NRF.char or char.macroBackups ~= stack or not M.Equal(original, stack[#stack])
            or not M.Equal(book, live.book) or (done == 0 and live.selection ~= plan.selection) then
            return "stopped", done
        end
        if mode == "restore" then
            if not M.Equal(live.targets[n], entry) then return "stopped", done end
            local after, inserted = M.Create(book, entry, live.selection)
            if not after then return "stopped", done+(inserted and 1 or 0) end
            book = after
        else
            local id = book.names[entry.name:lower()]
            local i = id and id-book.base
            local initial = plan.book.names[entry.name:lower()]-plan.book.base
            if not i or i < 1 or not M.Equal(entry, book.entries[i])
                or not M.Equal(live.rows[i], plan.rows[initial]) or not M.Ready(book, live.selection) then
                return "stopped", done
            end
            if not M.Watch(book, live.selection) then return "stopped", done end
            local ok, result = pcall(DeleteMacro, id)
            local after, removed = M.Finish(book, nil, i)
            if not removed or not ok or not B.Public(result) or result == false then
                M.deleteDenied = true
                return "stopped", done+(removed and 1 or 0)
            end
            book = after
        end
        done = done+1
    end
    if mode == "restore" then
        local check = M.Preview(mode)
        if check.error or #check.targets > 0 or not M.Equal(original, check.backup) then return "stopped", done end
        table.remove(stack)
    end
    return "done", done
end

function M.Confirm(plan, armed)
    if M.busy or not plan or plan.error or (plan.mode == "all" and not armed)
        or (#plan.targets == 0 and plan.mode ~= "restore") then return "blocked", 0 end
    local current = M.Preview(plan.mode)
    if not M.Equal(current, plan) then return "stale", 0 end
    local ok, status, count = pcall(apply, current)
    M.busy = nil
    if ok then return status, count end
    return "stopped", 0
end
end)
