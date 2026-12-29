local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local busy, queued, pending, manualOnly

local function changed(status)
    B.preview, B.status = nil, status
    if B.RefreshMenu then B.RefreshMenu() end
end

-- Bars that were filled with the earlier default mode (removed 28.12.2026, zentrale #80). They stay exactly as they are, nothing follows
-- there, until the player's own click fills the keypad. "Undo" of that click leads back here.
function B.OldMode()
    return B.Table(B.state) and B.state.enabled == true and B.state.profile ~= "tartarus"
end

function B.Enable(on)
    local state = B.state
    state.enabled = on == true
    if on and state.profile ~= "tartarus" and not next(state.managed) and not state.confirmed and not state.undo then
        if B.Table(state.keypad) then state.keypad.on = nil end -- Switched on is not filled: that takes "Automatic".
        B.Tartarus.Select()
    end
    if on and B.inWorld and state.profile == "tartarus" then
        for slot in pairs(state.managed) do B.CheckSlot(slot) end
        B.Tartarus.CheckNewClicks()
    end
    B.ResetPreview()
end

function B.ResetPreview(status)
    B.state.auto, B.state.classAuto, B.state.confirmed, pending = false, false, false, false
    changed(status)
end

function B.Preview()
    manualOnly = false -- An earlier rejection must not lock the next explicit attempt until a reload.
    B.preview = B.Plan(false)
    if B.preview and B.preview.tartarus and B.DPSPlacement and not B.preview.dps then
        B.preview.dps, B.preview.dpsReason = B.DPSPlacement.Preview(true)
    end
    B.status = not B.preview and "blocked" or nil
    if B.RefreshMenu then B.RefreshMenu() end
    return B.preview
end

-- An earlier refusal must not decide a new explicit attempt.
function B.Retry() manualOnly = false end

local function samePlan(a, b)
    if not a or not b or a.spec ~= b.spec or a.tartarus ~= b.tartarus or a.role ~= b.role
        or a.formsRequireF ~= b.formsRequireF
        or #a.changes ~= #b.changes or #a.empty ~= #b.empty then return false end
    for i, change in ipairs(a.changes) do
        local other = b.changes[i]
        if change.slot ~= other.slot or change.key ~= other.key or change.formPage ~= other.formPage
            or change.after.name ~= other.after.name
            or change.launcherBody ~= other.launcherBody
            or change.after.healBody ~= other.after.healBody or change.after.create ~= other.after.create
            or change.after.category ~= other.after.category or change.after.override ~= other.after.override
            or not B.Same(change.before, other.before)
            or not B.Same(change.after, other.after) then return false end
    end
    if not NRF.MacroTools.Equal(a.classes, b.classes) then return false end
    for i, slot in ipairs(a.empty) do
        if b.empty[i] ~= slot or (a.keys and a.keys[slot] ~= b.keys[slot]) then return false end
    end
    return true
end

function B.Supported(plan)
    return not manualOnly and B.CanPlace(plan)
end

local function failed(reason)
    if not reason then manualOnly = true end
    B.state.auto, B.state.classAuto, pending = false, false, false
    changed(reason or "manual")
    return false
end

local function place(change)
    if change.key and not B.Tartarus.Allowed(change, true) then return false, "stale" end
    busy = true
    local ok, placed, reason = pcall(B.Place, change)
    busy = false
    if reason == "manual" then manualOnly = true end
    if ok then return placed, reason end
    return false
end

local function allowed(change, action)
    if action.dpsRole then
        if not B.ValidSlot(change.slot) or B.state.protected[change.slot] then return false end
        if change.key then return B.Tartarus.Allowed(change) end
        return B.OldMode()
    end
    if action.classSpell then
        if action.replace then return B.ReplacePlace(change.slot, change.key, action.buffLink) end
        return B.ClassPlace(change.slot, change.key)
    end
    if change.key then return B.Tartarus.Allowed(change) end
    local state = B.state
    return B.OldMode() and not state.protected[change.slot] and state.slots[change.slot] == action.category -- Its last "Undo" still works.
end

local function apply(plan, appendUndo)
    local state = B.state
    if not plan or busy or B.Blocked() or not B.CursorFree() then changed("blocked") return false end
    if not B.Supported(plan) then return failed("manual") end
    local layout = B.Layout()
    local previous = layout.undo
    local backup = {}
    -- Individual repairs retain the earlier undo history.
    local first = plan.changes[1]
    local single = #plan.changes == 1 and (first.starter ~= nil or
        (first.key == "SHIFT-7" and first.after.classSpell == 6544 and B.Table(previous) and #previous > 0))
    if appendUndo or single then
        for i, step in ipairs(previous or {}) do backup[i] = step end
    end
    local start = #backup
    for _, change in ipairs(plan.changes) do
        local slot = change.slot
        if B.Blocked() or not allowed(change, change.after)
            or not B.Same(B.Read(slot,nil,change.formPage), change.before) then changed("stale") return false end
        backup[#backup+1] = {slot=slot, key=change.key, formPage=change.formPage, before=change.after, after=change.before}
    end
    if single then backup[start+1].separate = true end
    if #backup > 0 then layout.undo = backup end
    for i, change in ipairs(plan.changes) do
        local placed, reason = place(change)
        if not placed then
            if i == 1 then layout.undo = previous end
            return failed(reason)
        end
        state.managed[change.slot] = change.after
        B.ClassLocation(change)
        backup[start+i].applied = true
        if change.after.classSpell and change.key == "SHIFT-7" then
            local slot = change.slot
            local live = B.Read(slot)
            if not B.Same(live,change.after) or not B.VerifyClass(change.after,slot,live.id)
                or not B.ClassStillAllowed(change) then return failed("stale") end
        end
        if reason then return failed(reason) end
    end
    for _, slot in ipairs(plan.empty) do
        local current = B.Read(slot)
        if current and current.kind == "empty" then
            current.key = plan.keys and plan.keys[slot]
            if B.IsExtra(slot, current.key) then
                current.extra = true
            elseif B.Tartarus.clickIndex[current.key] then
                return failed("stale")
            end
            state.managed[slot] = current
        end
    end
    state.confirmed = false
    for slot, owned in pairs(state.managed) do
        if (plan.keys and plan.keys[slot] and plan.keys[slot] == owned.key) or (not plan.keys and not owned.key) then
            state.confirmed = true
            break
        end
    end
    changed(state.confirmed and "done" or "noSpace")
    return state.confirmed
end

function B.PlaceStarter(offer)
    if busy or B.Configure.busy or not NRF.ValidStarterPlacement(offer) then return false end
    local after = {kind="macro", key="F", preset="damage", category="rotation",
        id=offer.index, name=offer.entry.name}
    local change = {slot=offer.slot, key="F", before={kind="empty",key="F"}, after=after, starter=offer}
    return apply({changes={change}, keys={[offer.slot]="F"}, empty={}})
end

-- Setup uses the same cursor, slot and undo validation as manual confirmation.
function B.ApplyConfigured(batch)
    if not B.Configure.busy or busy then return false end
    for _, change in ipairs(batch.changes) do
        if not B.Tartarus.UniqueKey(change.key,B.Layout().links[change.key]) then return false end
        if change.before.kind ~= "empty" or change.after.kind == "empty" then return false end
    end
    return apply(batch)
end

function B.ApplyDPSPlacement(changes, appendUndo)
    if busy or not changes or #changes==0 then return false end
    local keys={}
    for _,v in ipairs(changes) do
        if v.before.kind~="empty" or not v.after.dpsRole or not B.VerifiedMacro(v.after) then return false end
        if v.key then keys[v.slot]=v.key end
    end
    return apply({changes=changes,keys=next(keys) and keys or nil,empty={}},appendUndo)
end

local function confirmPlan(confirmMacro)
    if not B.state.enabled or not B.preview then return false end
    local dps = B.preview.dps
    if dps and #dps.actions>0 and (not B.DPSPlacement or not B.DPSPlacement.Match(dps)) then
        changed("stale") return false
    end
    local fresh = B.Plan(false)
    if not samePlan(B.preview, fresh) then changed("stale") return false end
    if not NRF.MacroTools.Equal(B.preview.shortcut,fresh.shortcut) then return failed("stale") end
    if fresh.shortcut then
        local option = fresh.shortcut
        if (not option.id and confirmMacro ~= true) or busy or B.Blocked() or not B.CursorFree()
            or not B.Supported(fresh) or (fresh.macro and fresh.macro.create) then return false end
        busy = true
        local ok, change, reason = pcall(B.PrepareClass,option,false)
        busy = false
        if not ok or not change then return failed(ok and reason or "classCreate") end
        -- Re-read name, body, actual macro index and position after possible library reordering.
        for _, item in ipairs(fresh.changes) do
            if item.key == option.key then item.after.id = change.after.id end
        end
        local ready = B.Plan(false)
        if not samePlan(fresh,ready) or not ready.shortcut or ready.shortcut.id ~= change.after.id
            or not NRF.MacroTools.Equal(ready.shortcut.entry,option.entry) then return failed("stale") end
        fresh = ready
    end
    if fresh.macro and fresh.macro.create then
        if confirmMacro ~= true or busy or not B.Supported(fresh) or not B.CursorFree() then return false end
        busy = true
        local ok, created = pcall(B.Tartarus.CreateHeal, fresh.macro)
        busy = false
        if not ok or not created then
            B.state.auto, B.state.classAuto, pending = false, false, false
            B.Preview()
            return false
        end
        for slot, owned in pairs(B.state.managed) do
            if B.Table(owned) and owned.classSpell then B.CheckSlot(slot) end
        end
        if not B.Tartarus.RecheckLaunchers(fresh) then return failed("stale") end
        local ready = B.Plan(false)
        if not samePlan(fresh, ready) then return failed("stale") end
        fresh = ready
    end
    if dps and #dps.actions>0 then
        if fresh.formsRequireF then
            if not B.DPSPlacement.Apply(dps,false) then changed("stale") return false end
            if not B.DPSPlacement.ConfirmedF() then changed("stale") return false end
            if #fresh.changes==0 then return true end
            return apply(fresh,true)
        end
        if #fresh.changes>0 and not apply(fresh) then return false end
        local ok = B.DPSPlacement.Apply(dps,#fresh.changes>0)
        if not ok then changed("stale") end
        return ok
    end
    return apply(fresh)
end

-- This private build is manual. Loading an older opt-in cannot arm a timer.
function B.SetAutomatic()
    B.state.auto, B.state.classAuto, pending = false, false, false
    return false
end

local function confirmClass(preview, automatic, appendUndo)
    local state = B.state
    if busy or not state.enabled or B.Blocked() or not B.CursorFree() or not preview or not preview.entry
        or (automatic and not (state.confirmed and state.auto and state.classAuto)) then return false, "blocked" end
    busy = true
    local ok, change, reason, created = pcall(B.PrepareClass, preview, automatic)
    busy = false
    if not ok or not change then return false, ok and reason or "classCreate" end
    local plan = {changes={change}, empty={}, keys=change.key and {[change.slot]=change.key}}
    if not apply(plan, appendUndo) then
        if created and B.state.managed[change.slot] ~= change.after then return false, "classUnplaced" end
        return false, B.status
    end
    -- Spell and macro of one confirmation are one undo step: back to what was there before.
    local undo = appendUndo and B.Layout().undo
    local last = undo and undo[#undo]
    for i = last and #undo-1 or 0, 1, -1 do
        local step = undo[i]
        if step.slot == last.slot and step.applied and B.Same(step.before, last.after) then
            last.after = step.after
            table.remove(undo, i)
            break
        end
    end
    return true, "done"
end

-- With the macro consent of the preview, every listed macro takes its spell's place in the same confirmation.
-- A failure stops there and leaves the normal spells on the remaining slots.
function B.Confirm(confirmMacro)
    local shown = confirmMacro == true and B.preview and B.preview.classes or {}
    local before = B.Layout().undo
    local ok = confirmPlan(confirmMacro)
    if not ok or #shown == 0 then return ok end
    local append = B.Layout().undo ~= before
    for _, entry in ipairs(shown) do
        local option = B.ClassProposal(entry.index, entry.slot)
        local placed, reason = false, option and option.reason or "stale"
        if option and option.before and option.entry and option.body == entry.body and option.key == entry.key then
            placed, reason = confirmClass(option, false, append)
        end
        if not placed and B.classFailures then
            -- The keypad goes on with the next key and names this one.
            B.classFailures[entry.slot] = reason or "manual"
            B.Retry()
        elseif not placed then changed(reason) return true end
        append = append or placed
    end
    changed("done")
    return true
end

function B.ConfirmClass(preview)
    return confirmClass(preview, false)
end

-- Every spell this addon placed whose macro is meant to stand in its place. Counts the free macro slots first.
function B.ClassBatch()
    local batch = {list={}, need=0}
    local book, reason = NRF.MacroTools.Library()
    if not book then batch.reason = reason return batch end
    batch.free = book.max-#book.entries
    for i in ipairs(B.ClassVariants() or {}) do
        local option = B.ClassProposal(i)
        if option and option.before then
            if option.entry then
                batch.list[#batch.list+1] = option
                if not option.id then batch.need = batch.need+1 end
            elseif option.reason == "full" then batch.need = batch.need+1
            end
        end
    end
    if batch.need > batch.free then batch.reason = "classFull" end
    return batch
end

-- One confirmation for the shown list. The first difference stops it, and undo covers what was placed.
function B.ConfirmClassBatch(batch)
    if not batch or batch.reason or #batch.list == 0 then return false, 0, "blocked" end
    if not NRF.MacroTools.Equal(batch, B.ClassBatch()) then return false, 0, "stale" end
    for n, shown in ipairs(batch.list) do
        local option = B.ClassProposal(shown.index, shown.slot)
        if not option or not option.before or option.key ~= shown.key or option.body ~= shown.body
            or option.rank ~= shown.rank then return false, n-1, "stale" end
        local placed, reason = confirmClass(option, false, n > 1)
        if not placed then return false, n-1, reason end
    end
    return true, #batch.list
end

function B.Undo()
    local state = B.state
    local layout = B.Layout()
    if not state.enabled or busy or not B.Table(layout.undo) or B.Blocked() or not B.CursorFree() then
        changed("blocked")
        return false
    end
    -- A rejected placement stops maintenance. An explicit rollback can still remove verified actions.
    if not B.CanPlace() then return failed("manual") end
    state.auto, state.classAuto, pending = false, false, false
    local remaining = false
    local last = layout.undo[#layout.undo]
    local single = B.Table(last) and last.separate == true and (last.key == "SHIFT-7" or last.key == "F")
    for _, change in ipairs(single and {last} or layout.undo) do
        if B.Table(change) and change.applied then
            local slot = change.slot
            B.CheckSlot(slot)
            if (change.formPage and not B.ValidFormSlot(slot,change.formPage)
                or not change.formPage and not B.ValidSlot(slot))
                or not B.Table(change.before) or not B.Table(change.after)
                or not allowed(change, change.before) or not B.Same(state.managed[slot], change.before)
                or not B.Same(B.Read(slot,nil,change.formPage), change.before) then
                remaining = true
            else
                local placed, reason = place(change)
                if not placed then return failed(reason) end
                change.after.key = change.key
                state.managed[slot] = change.after
                B.ClassLocation(change)
                change.applied = nil
                if reason then return failed(reason) end
            end
        end
    end
    if not remaining then
        if single then table.remove(layout.undo) else layout.undo = nil end
    end
    changed(remaining and "protected" or "undone")
    return not remaining
end

-- Retain the original event-driven preview invalidation, never apply a
-- generated plan from an event. Only the two Confirm handlers may do that.
local function queue() pending = false end

local refreshOnly = {
    ACTIONBAR_SHOWGRID=true, ACTIONBAR_HIDEGRID=true, UPDATE_MULTI_ACTIONBAR=true,
    EDIT_MODE_LAYOUTS_UPDATED=true, DISPLAY_SIZE_CHANGED=true, UI_SCALE_CHANGED=true,
    PLAYER_REGEN_DISABLED=true, UPDATE_EXTRA_ACTIONBAR=true,
}


function B.SetClassAutomatic() return B.SetAutomatic() end

function NRF.LoadBars()
    local state = NRF.char.barAssistant
    if not B.Table(state) then
        state = {slots={}}
        NRF.char.barAssistant = state
    end
    for _, key in ipairs({"managed","protected","slots"}) do
        if not B.Table(state[key]) then state[key] = {} end
    end
    state.enabled = state.enabled == true
    state.confirmed = state.confirmed == true
    if not B.Table(state.undo) then state.undo = nil end
    if state.profile == "tartarus" then
        if not B.Table(state.tartarus) or not B.Table(state.tartarus.links) then
            state.profile, state.enabled, state.confirmed = nil, false, false
        elseif not B.Table(state.tartarus.undo) then state.tartarus.undo = nil end
    end
    state.auto, state.classAuto = false, false
    B.inWorld = not IsLoggedIn or B.Call(IsLoggedIn) == true
    B.state = state
    if NRF.MacroTools then NRF.MacroTools.Normalize() end
    SlashCmdList.NRFBARS = function(input)
        local command = (input or ""):lower()
        if command == "off" or command == "aus" then B.Enable(false) return end
        if (command == "check" or command == "prüfen") and B.Keypad then B.Keypad.Diagnose() return end
        local fly = command:match("^flug%s*(.*)$") or command:match("^flight%s*(.*)$")
        if fly and B.Flight then B.Flight.Command(fly) return end
        if command == "on" or command == "an" then B.Enable(true) end
        B.Open(command == "laden" or command == "apply" or command == "restore")
    end
    local events = CreateFrame("Frame")
    for event in pairs(refreshOnly) do pcall(events.RegisterEvent, events, event) end
    for _, event in ipairs({"PLAYER_LEVEL_UP", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB", "PLAYER_TALENT_UPDATE",
        "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED",
        "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "CHARACTER_POINTS_CHANGED",
        "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_ENABLED", "UPDATE_MACROS", "PET_BATTLE_CLOSE",
        "UPDATE_BINDINGS", "PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM",
        "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
        "CURSOR_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR",
        "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_POSSESS_BAR"}) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_, event, arg)
        if event == "PLAYER_LEAVING_WORLD" then
            B.inWorld, pending, B.preview = false, false, nil
            return
        end
        if event == "PLAYER_ENTERING_WORLD" then
            B.inWorld = true
            if state.enabled and state.profile == "tartarus" then
                B.Settle(function(protected)
                    if protected then changed("protected") end
                    if pending then queue() end
                    if B.Keypad then B.Keypad.Settled() end
                end)
                B.Tartarus.CheckNewClicks()
                B.Tartarus.QueueClicks()
                queue()
            end
            return
        end
        if busy or (B.Configure and B.Configure.busy) or not B.inWorld or not state.enabled or not B.Public(arg) then return end
        local tartarus = state.profile == "tartarus"
        if tartarus and (refreshOnly[event] or event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_BINDINGS"
            or event == "PLAYER_REGEN_ENABLED" or event == "ACTIONBAR_PAGE_CHANGED" or event:find("^UPDATE_")) then
            B.Tartarus.QueueClicks()
        end
        if refreshOnly[event] then return end
        if event == "ACTIONBAR_SLOT_CHANGED" then
            local protected = tartarus and B.Tartarus.CheckNewClicks(arg)
            if arg == 0 or arg == nil then
                for slot in pairs(state.managed) do protected = B.CheckSlot(slot, true) or protected end
            elseif B.Number(arg) and state.managed[arg] then protected = B.CheckSlot(arg, true) end
            if protected then changed("protected") end
        elseif event == "UPDATE_BINDINGS" or event == "PLAYER_ROLES_ASSIGNED" or event == "ROLE_CHANGED_INFORM" then
            if state.profile == "tartarus" then
                if B.preview then changed("stale") end
                if event ~= "UPDATE_BINDINGS" then queue() end
            end
        elseif event == "UPDATE_MACROS" then
            local protected
            for slot, owned in pairs(state.managed) do
                if B.Table(owned) and (owned.healBody or owned.classSpell or owned.preset) then
                    protected = B.CheckSlot(slot, true) or protected
                elseif B.Table(owned) and owned.kind == "empty" then
                    if owned.key == "F" or owned.key == "G" then queue() end
                end
            end
            if protected then changed("protected") end
        elseif event == "PLAYER_REGEN_ENABLED" or event == "CURSOR_CHANGED" or event == "PET_BATTLE_CLOSE"
            or event == "ACTIONBAR_PAGE_CHANGED" or event:find("^UPDATE_") then
            if pending then queue() end
        elseif event ~= "PLAYER_SPECIALIZATION_CHANGED" or not arg or arg == "player" then
            queue()
        end
    end)
    B.events = events
end
end)
