-- "Clear bars" inside the assistant (zentrale #80, 8119856797). Always a list first, one confirmation, one exact undo.
-- Only the bars 1 to 3 of the keypad. The setup clears the other bars as well, bar 4 only when asked (C.Look, C.Take).
-- Macros and items leave the bar, never the character.
-- What WoW could not put back stays where it is and is named.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, Store = NRF.Bars, NRF.RotationStore
local K, T = B.Keypad, B.Tartarus
local C = {}
B.Clear = C
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local clone = Store.Clone
local raw, same, put, offered = K.slots.raw, K.slots.same, K.slots.put, K.slots.offered
local save, sure, unchanged = K.slots.save, K.slots.sure, K.slots.unchanged

-- Retail has bars of its own for every specialization. Forever has one set.
local function place() return Project.client == "Retail" and tostring(Store.Spec()) or "all" end
local function record()
    local all = B.Table(B.state) and B.state.cleared
    return B.Table(all) and B.Table(all[place()]) and all[place()] or nil
end
local function keep(entry)
    if not B.Table(B.state.cleared) then B.state.cleared = {} end
    B.state.cleared[place()] = entry
end

function C.Name(content)
    if content.kind == "empty" then return B.labels.empty end
    if content.name then return content.name end
    if content.kind == "spell" then return B.SpellName(content.id) or tostring(content.id) end
    if content.kind == "item" then
        local name = B.Call(C_Item and C_Item.GetItemNameByID or GetItemInfo, content.id)
        return B.Text(name) and name or (ITEM or "Item").." "..tostring(content.id)
    end
    return content.kind == "summonmount" and MOUNT or content.kind == "macro" and MACRO or tostring(content.kind)
end
-- The page of a rogue in stealth repeats bar 1, so it is cleared and put back together with it.
local function stealthPage() return B.state.profile == "tartarus" and T.StealthPage and T.StealthPage() or nil end
function C.Slot(slot)
    local form = K.PageName(math.ceil(slot/12))
    if slot > 180 then return "Gamepad  ·  "..tr("Platz", "Slot").." "..slot-180 end
    if form then return form.."  ·  "..tr("Platz", "Slot").." "..((slot-1)%12+1) end
    for bar, offset in ipairs(B.offsets) do
        if slot > offset and slot <= offset+12 then
            return tr("Leiste", "Bar").." "..bar.."  ·  "..tr("Platz", "Slot").." "..(slot-offset), bar, slot-offset
        end
    end
    local page = math.ceil(slot/12)
    return tr("Seite", "Page").." "..page.."  ·  "..tr("Platz", "Slot").." "..(slot-(page-1)*12)
end

local stays = {
    unread = tr("nicht lesbar, bleibt", "not readable, stays"),
    locked = tr("von dir gesperrt, bleibt", "locked by you, stays"),
    fixed = tr("bleibt, WoW kann es nicht zurücklegen", "stays, WoW could not put it back"),
}

-- Bar 4 of the setup texts: the upright one at the right edge.
local function four(slot) return slot > B.offsets[4] and slot <= B.offsets[4]+12 end
-- Gamepad storage of Retail, only where the client names exactly the known range.
local function pads()
    local api, pad = C_ActionBar, C_GamepadUI
    if Project.client ~= "Retail" or not B.Table(api) or not B.Table(pad) then return 1, 0 end
    local valid = pad.IsValidGamepadActionStorageSlotIndex
    if B.Call(pad.GetFirstGamepadActionStorageSlotIndex) ~= 181 or B.Call(api.GetVehicleBarIndex) ~= 31
        or B.Call(api.GetTempShapeshiftBarIndex) ~= 32 or B.Call(api.GetOverrideBarIndex) ~= 33 or B.Call(api.GetExtraBarIndex) ~= 34
        or B.Call(valid, 180) ~= false or B.Call(valid, 181) ~= true then return 1, 0 end
    return 181, 360, valid
end
-- Every slot of the character's own bars. 121 to 144 belong to skyriding and to WoW and stay out.
local function every(withFour)
    local list, limit = {}, math.min(180, B.Number(NUM_ACTIONBAR_SLOTS) and NUM_ACTIONBAR_SLOTS or 180)
    for slot=1,limit do
        if (slot <= 120 or slot > 144) and (withFour or not four(slot)) then list[#list+1] = slot end
    end
    local first, last, valid = pads()
    for slot=first,last do if B.Call(valid, slot) == true then list[#list+1] = slot end end
    return list
end
-- F and G stay reserved until the keypad is used again.
local function reserved()
    local links, found = B.state.profile == "tartarus" and B.Table(B.state.tartarus) and B.state.tartarus.links, {}
    for _, key in ipairs({"F", "G"}) do
        local link = B.Table(links) and links[key]
        if B.Table(link) and link.slot then found[link.slot] = true end
    end
    return found
end
local function stuck(slot, content)
    return type((offered(content))) ~= "function" or not sure(content) or content.kind == "item"
        and B.Call(C_Item and C_Item.GetItemCount or GetItemCount, content.id) == 0
end
-- `wide` is the setup: also without the keypad, and a lock is taken off with its content. Undo brings both back.
local function scanAll(withFour)
    local reason = K.Why()
    if reason then return nil, reason end
    local p, kept = {list={}, kept={}, free={}, place=place(), wide=true, four=withFour == true, locks=0}, reserved()
    for _, slot in ipairs(every(withFour)) do
        local content = raw(slot)
        local why
        if not content then why = "unread"
        elseif content.kind == "empty" then
            if B.state.protected[slot] == true and not kept[slot] then p.free[#p.free+1] = slot end
        elseif B.state.slots[slot] == "lock" then why = "locked"
        elseif stuck(slot, content) then why = "fixed"
        else
            p.list[#p.list+1] = {slot=slot, content=content}
            if B.state.protected[slot] == true then p.locks = p.locks+1 end
        end
        if why then p.kept[#p.kept+1] = {slot=slot, content=content, why=why} end
    end
    p.locks = p.locks+#p.free
    return p
end

local function scan()
    local reason = not B.state.enabled and "blocked" or K.Why()
    if reason then return nil, reason end
    local p = {list={}, kept={}, place=place()}
    local offsets, page = {}, stealthPage()
    for bar=1,3 do offsets[#offsets+1] = B.offsets[bar] end
    if page then offsets[#offsets+1] = (page-1)*12 end
    for _, offset in ipairs(offsets) do
        for slot=offset+1,offset+12 do
            local valid = B.ValidSlot(slot) or page and math.ceil(slot/12) == page
            local content = valid and raw(slot)
            local why
            if valid and not content then why = "unread"
            elseif content and content.kind ~= "empty" then
                if B.state.protected[slot] == true or B.state.slots[slot] == "lock" then why = "locked"
                elseif stuck(slot, content) then why = "fixed"
                else p.list[#p.list+1] = {slot=slot, content=content} end
            end
            if why then p.kept[#p.kept+1] = {slot=slot, content=content, why=why} end
        end
    end
    return p
end

local function equal(a, b)
    if a.place ~= b.place or #a.list ~= #b.list or #a.kept ~= #b.kept then return false end
    for i, entry in ipairs(a.list) do
        if b.list[i].slot ~= entry.slot or not same(b.list[i].content, entry.content) then return false end
    end
    for i, entry in ipairs(a.kept) do if b.kept[i].slot ~= entry.slot then return false end end
    return true
end

local function row(entry, note) return C.Slot(entry.slot).."  ·  "..(entry.content and C.Name(entry.content) or "?")..(note and "  ·  "..note or "") end
local function report(rows, status)
    C.shown, C.rows, C.status = nil, rows, status
    if B.RefreshMenu then B.RefreshMenu() end
end

function C.Drop() C.shown, C.rows, C.status = nil, nil, nil end

function C.Preview()
    if C.busy or K.busy then return end
    B.preview, B.status, K.shown, K.report, K.reason = nil, nil, nil, nil, nil
    local p, reason = scan()
    if not p then
        report({"!  "..K.Label(reason)}, tr("Leisten leeren", "Clear bars"))
        return nil, reason
    end
    local rows = {}
    for _, entry in ipairs(p.list) do rows[#rows+1] = row(entry) end
    for _, entry in ipairs(p.kept) do rows[#rows+1] = "=  "..row(entry, stays[entry.why]) end
    if #rows == 0 then rows[1] = tr("Diese Leisten sind schon leer.", "These bars are already empty.") end
    report(rows, tr("Leisten leeren", "Clear bars").."  ·  "..#p.list.." "..tr("Plätze", "slots"))
    if #p.list > 0 then C.shown = p B.RefreshMenu() end
    return p
end

-- The only proof that a content can come back is that WoW hands it out. Checked before its slot is touched.
local function returns(content)
    local pick, id = offered(content)
    if type(pick) ~= "function" or B.Blocked() or not B.CursorFree() then return false end
    pcall(pick, id)
    local got = not B.CursorFree()
    if got and not B.Blocked() then pcall(ClearCursor) end
    return got and B.CursorFree()
end

local take
function C.Confirm()
    local shown = C.shown
    if not shown or C.busy or K.busy then return false end
    local p, reason = scan()
    if not p or not equal(shown, p) then
        report({"!  "..K.Label(reason or "stale")}, tr("Nicht möglich", "Not possible"))
        return false, reason or "stale"
    end
    return take(p)
end

-- The setup: what "clear" would take, bar 4 only with `withFour`. Reads only. p.list goes, p.kept stays and has a reason.
-- `refused`: what WoW did not hand out in the click before. As long as it lies there unchanged it stays named and is left alone.
local function sift(plan, refused)
    local known = {}
    for _, entry in ipairs(refused or {}) do known[entry.slot] = entry end
    local list = {}
    plan.refused = {}
    for _, entry in ipairs(plan.list) do
        local old = known[entry.slot]
        if old and same(old.content, entry.content) then plan.kept[#plan.kept+1], plan.refused[#plan.refused+1] = old, old
        else list[#list+1] = entry end
    end
    plan.list = list
    return plan
end
function C.Look(withFour, refused)
    if C.busy or K.busy or not B.Table(B.state) then return nil, "busy" end
    local plan, why = scanAll(withFour)
    return plan and sift(plan, refused), why
end
-- Clears what was looked at. What WoW does not hand out is named before anything is taken: then "named", and the next click
-- takes the rest. Returns whether everything is gone, and how many slots.
function C.Take(p)
    if not p or C.busy or K.busy then return false, 0, "busy" end
    local now, reason = scanAll(p.four)
    if not now then return false, 0, reason end
    sift(now, p.refused)
    local list, refused = now.list, now.refused
    if not equal(p, now) then return false, 0, "stale" end
    local fresh = {}
    for _, entry in ipairs(list) do
        if returns(entry.content) then fresh[#fresh+1] = entry
        else
            entry.why = "fixed"
            p.kept[#p.kept+1], refused[#refused+1] = entry, entry
        end
    end
    if #fresh < #list then
        p.list, p.refused = fresh, refused
        return false, 0, "named"
    end
    return take(now)
end

function take(p)
    local state = B.state
    local keypad, tartarus = B.Table(state.keypad) and state.keypad or {}, B.Table(state.tartarus) and state.tartarus or {}
    -- Everything that could still be undone waits behind this step, in its order.
    local step = clone({slots={}, spec=Store.Spec(), on=keypad.on, undo=keypad.undo, before=keypad.before, older=keypad.older, normal=state.undo,
        single=tartarus.undo, classes=state.classMacros, auto=state.auto, classAuto=state.classAuto, confirmed=state.confirmed})
    step.previous = record()
    C.busy = true
    K.Stop()
    B.SetAutomatic(false)
    local rows, done = {}, 0
    local ok, fault = pcall(function()
        for _, entry in ipairs(p.list) do
            local slot = entry.slot
            if K.Why() then rows[#rows+1] = "!  "..K.Label(K.Why()) break end
            if not returns(entry.content) then rows[#rows+1] = "=  "..row(entry, stays.fixed)
            elseif not same(raw(slot), entry.content) then rows[#rows+1] = "!  "..row(entry, K.Label("stale")) break
            else
                local saved = {slot=slot, content=save(clone(entry.content)), managed=clone(state.managed[slot]), protected=state.protected[slot]}
                step.slots[slot] = saved
                if put(slot, {kind="empty"}) then
                    B.ReleaseSlot(slot)
                    done = done+1
                else
                    local now = raw(slot)
                    if same(now, entry.content) then
                        step.slots[slot], state.managed[slot], state.protected[slot] = nil, saved.managed, saved.protected
                    end
                    rows[#rows+1] = "!  "..row(entry, tr("nicht geleert", "not cleared"))
                end
            end
        end
        for _, slot in ipairs(p.free or {}) do
            step.slots[slot] = {slot=slot, content={kind="empty"}, managed=clone(state.managed[slot]), protected=true}
            B.ReleaseSlot(slot)
        end
    end)
    C.busy = false
    step.count = done
    if next(step.slots) then
        keypad.undo, keypad.before, keypad.older, state.undo = nil, nil, nil, nil
        tartarus.undo = nil
        keep(step)
    else keypad.on = step.on end
    if not ok then rows[#rows+1] = "!  "..tostring(fault) end
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
    for _, entry in ipairs(p.kept) do rows[#rows+1] = "=  "..row(entry, stays[entry.why]) end
    local places = {}
    for _, entry in ipairs(p.kept) do
        if entry.why == "fixed" and entry.content.kind == "macro" then places[#places+1] = C.Slot(entry.slot) end
    end
    local note = K.MacroNote(places)
    if note then
        table.insert(rows, 1, note)
        print("NoRushFlow: "..note)
    end
    table.insert(rows, 1, tr("Makros und Gegenstände sind weiter da. „Rückgängig“ legt alles zurück.",
        "Macros and items still exist. \"Undo\" puts everything back."))
    report(rows, tr("Geleert", "Cleared").."  ·  "..done)
    return ok and done == #p.list, done
end

-- A later step has to be undone first. Then this one, and behind it the steps from before.
function C.CanUndo()
    local state = B.state
    return record() ~= nil and not K.CanUndo() and not B.Table(state.undo)
        and not (B.Table(state.tartarus) and B.Table(state.tartarus.undo))
end

-- What the last "Undo" could not put back yet.
function C.Left()
    local step, list = record(), {}
    if step and step.partial then for _, saved in pairs(step.slots) do list[#list+1] = saved end end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

function C.Undo()
    if C.busy or K.busy or not C.CanUndo() then return false end
    local reason = K.Why()
    if reason then report({"!  "..K.Label(reason)}, tr("Nicht möglich", "Not possible")) return false, reason end
    local state, step = B.state, record()
    local rows, done, open, slots = {}, 0, 0, {}
    for slot in pairs(step.slots) do slots[#slots+1] = slot end
    table.sort(slots)
    C.busy = true
    local ok, fault = pcall(function()
        for _, slot in ipairs(slots) do
            local saved, now = step.slots[slot], raw(slot)
            local back, other
            if now then back, other = unchanged(now, saved.content) end
            if not now or back == nil then -- Not known is not empty: nothing is written, the next try asks again.
                open = open+1
                rows[#rows+1] = "!  "..row(saved, stays.unread)
            elseif other then -- A macro of that name lies there, but another one. The step waits for the right one.
                open = open+1
                rows[#rows+1] = "!  "..row(saved, K.slots.another(saved.content))
            elseif not back and now.kind ~= "empty" then
                rows[#rows+1] = row(saved, tr("Platz seitdem belegt, bleibt", "slot filled since then, stays"))
                step.slots[slot] = nil
            elseif back or put(slot, saved.content) then
                B.ReleaseSlot(slot)
                state.managed[slot], state.protected[slot] = K.slots.receipt(saved.managed), saved.protected
                step.slots[slot], done = nil, done+(saved.content.kind ~= "empty" and 1 or 0)
            else
                open = open+1
                rows[#rows+1] = "!  "..row(saved, K.slots.conflict(saved.content) or tr("nicht zurückgelegt", "not put back"))
                if K.Why() then break end
            end
        end
    end)
    C.busy = false
    step.partial = next(step.slots) ~= nil or nil
    if not next(step.slots) then
        if B.Table(state.keypad) then
            local keypad = state.keypad
            -- In Forever the main tree may have changed meanwhile. What was just put back must not be rebuilt at once.
            keypad.on, keypad.undo, keypad.before, keypad.older = Store.Spec() == step.spec and step.on or nil, step.undo, step.before, step.older
        end
        if B.Table(state.tartarus) then state.tartarus.undo = step.single end
        state.undo, state.classMacros = step.normal, step.classes
        state.auto, state.classAuto, state.confirmed = step.auto, step.classAuto, step.confirmed
        keep(step.previous)
        for _, slot in ipairs(slots) do if state.managed[slot] then B.CheckSlot(slot) end end
    end
    if not ok then rows[#rows+1] = "!  "..tostring(fault) end
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
    table.insert(rows, 1, tr("Zurückgelegt: ", "Put back: ")..done)
    B.preview, B.status = nil, nil
    report(rows, B.labels.undone.."  ·  "..done)
    return ok and open == 0, done
end
end)
