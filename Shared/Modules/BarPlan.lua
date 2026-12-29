local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
-- Has the client told any spell yet? Every character knows some. Without one nothing can be planned, so nothing may be cleared either.
function B.BookRead() return #(NRF.GetRotationSpells(true)) > 0 end
-- Match the current spellbook, including replacements and the highest learned rank.
function B.Spellbook()
    local spells, byID = NRF.GetRotationSpells(true)
    local byName = {}
    for _, spell in ipairs(spells) do
        if not spell.assistant and B.Number(spell.id) and spell.id > 0 then byName[spell.name] = spell end
    end
    return function(id, category, strict)
        if Project.client == "Forever" and id == 12294 and not NRF.RotationStore.HasMortalStrike() then return end
        local entry = byID[id]
        local spell = entry
        if strict then
            -- A translated name and a rank label can also belong to a triggered effect.
            local ranks = B.Tartarus.ranks and B.Tartarus.ranks[id]
            for i = ranks and #ranks or 0, 1, -1 do
                local rank = byID[ranks[i]]
                if rank and rank.id == ranks[i] and (not rank.actionID or rank.actionID == rank.id
                    or rank.actionID == id or rank.actionID == ranks[i-1]) then
                    local spell = {kind="spell", id=rank.id, name=rank.name, category=category}
                    if Project.client == "Forever" then spell.rankID, spell.rankText = rank.id, rank.rankText end
                    return spell
                end
            end
            if not entry or entry.id ~= id then return end
        else
            if entry == false then return end
            spell = byName[entry and entry.name or B.SpellName(id)]
        end
        if not spell then return end
        local base = spell.actionID or spell.id
        return {kind="spell", id=base, override=spell.id ~= base and spell.id or nil,
            name=spell.name, category=category}
    end, byName
end

-- Auras and stances the client itself keeps on its stance bar. Druid forms belong to the form pages and stay out of this.
function B.StanceSpells()
    local own, family = {}, B.Tartarus and B.Tartarus.KeypadSpellFamily
    local n = NRF.RotationStore.Class() ~= "DRUID" and B.Call(GetNumShapeshiftForms)
    for i=1,B.Number(n) and n <= 20 and n or 0 do
        local _, _, _, id = B.Call(GetShapeshiftFormInfo, i)
        if B.Number(id) and id > 0 then own[id], own[family and family(id) or id] = true, true end
    end
    return own
end
function B.OnStanceBar(id, own)
    local family = B.Tartarus and B.Tartarus.KeypadSpellFamily
    return B.Number(id) and (own[id] or own[family and family(id) or id]) or false
end

-- At a login the client can tell the macros and the bars a moment later than the addon asks. Nothing that differs in
-- that moment is an edit. Slots are judged once the list is there, and nothing is placed before.
function B.MacrosUnread()
    for slot, owned in pairs(B.state.managed) do
        if B.Table(owned) and owned.kind == "macro" then
            local live = B.Read(slot, nil, owned.formPage)
            if not live or live.kind == "macro" then
                local book = NRF.MacroTools and NRF.MacroTools.Library()
                if not book or #book.entries == 0 then return true end
                for _, entry in ipairs(book.entries) do if entry.body ~= "" then return false end end
                return true
            end
        end
    end
    return false
end

local function barsUnread()
    local any = false
    for slot, owned in pairs(B.state.managed) do
        if B.Table(owned) and owned.kind ~= "empty" and not owned.formPage then
            local live = B.Read(slot)
            if live and live.kind ~= "empty" then return false end
            any = true
        end
    end
    return any
end

local settling
function B.Settle(done)
    local state, turn = B.state, {}
    local function look()
        local protected
        for slot in pairs(state.managed) do protected = B.CheckSlot(slot) or protected end
        done(protected)
    end
    if not C_Timer or not C_Timer.After then return look() end
    settling, B.loading = turn, true
    local function wait(left)
        C_Timer.After(3, function()
            if settling ~= turn then return end
            local ready = state == B.state and state.enabled and B.inWorld
            if ready and left > 0 and (B.MacrosUnread() or barsUnread()) then return wait(left-1) end
            B.loading = nil
            if ready then look() end
        end)
    end
    wait(5)
end

local rechecking = {}
function B.CheckSlot(slot, slotEvent)
    local state = B.state
    local previous = state.managed[slot]
    if not previous then return end
    local watched = NRF.MacroTools and NRF.MacroTools.busy
    if watched and watched[slot] == previous then return end
    local current = B.Read(slot,nil,previous.formPage)
    if not current then return end
    if previous.classSpell and current.kind == "macro" and previous.id ~= current.id
        and B.VerifyClass(previous, slot, current.id) then
        NRF.MacroTools.Reindex(slot, previous, current.id)
        return
    end
    -- A new macro moves the others in the alphabetical list. The slot can report the new place at once or a moment
    -- later. Neither is an edit: the name decides, and a slot that still lags behind is looked at again.
    if previous.kind == "macro" and current.kind == "macro" and B.Text(previous.name) then
        local index, scope = B.MacroLookup(previous.name, true)
        local shown = B.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText, slot)
        if index and scope == "character" and (index ~= previous.id or current.id ~= index) then
            if current.id == index or B.Text(shown) and shown == previous.name then
                if index ~= previous.id then NRF.MacroTools.Reindex(slot, previous, index) end
                current.id = index
            elseif current.id == previous.id and slotEvent ~= "again" and C_Timer and C_Timer.After then
                if not rechecking[slot] then
                    rechecking[slot] = true
                    C_Timer.After(1, function()
                        rechecking[slot] = nil
                        if state == B.state and state.enabled and B.inWorld and state.managed[slot] == previous
                            and B.CheckSlot(slot, "again") then
                            B.preview, B.status = nil, "protected"
                            if B.RefreshMenu then B.RefreshMenu() end
                        end
                    end)
                end
                return
            end
        end
    end
    if B.Same(current, previous) then
        if previous.kind ~= "macro" then return end
        -- In combat, while loading and during a talent change the sequences cannot be read. That is not an edit.
        if previous.dpsRole and (not NRF.ReadDPSSequences or not NRF.ReadDPSSequences()) then return end
        local verified, reason = B.VerifiedMacro(previous, true)
        if verified then return end
        -- EditMacro can fire synchronously, before the rotation has verified and stored the new body.
        if slotEvent and previous.preset and reason == "macroDiff" and C_Timer and C_Timer.After then
            if not rechecking[slot] then
                rechecking[slot] = true
                C_Timer.After(0, function()
                    rechecking[slot] = nil
                    if state == B.state and state.enabled and B.inWorld and state.managed[slot] == previous
                        and B.CheckSlot(slot) then
                        B.preview, B.status = nil, "protected"
                        if B.RefreshMenu then B.RefreshMenu() end
                    end
                end)
            end
            return
        end
    end
    if B.loading then return end
    state.managed[slot] = nil
    state.protected[slot] = "changed" -- Found by itself. true is the player's own choice (or an older version).
    return true
end

-- A slot this addon's own cleanup emptied is free again. It needs a new preview and confirmation.
-- guarded is the protection from before the cleanup. Only the player's own choice survives.
function B.ReleaseSlot(slot, guarded)
    local state = B.state
    if not B.Table(state) or not B.Table(state.managed) or not B.Table(state.protected) then return end
    state.managed[slot] = nil
    state.protected[slot] = guarded == true or nil
    for _, saved in pairs(B.Table(state.classMacros) and state.classMacros or {}) do
        if B.Table(saved) and saved.slot == slot then saved.slot = nil end
    end
    for _, layout in ipairs({state, B.Table(state.tartarus) and state.tartarus or nil}) do
        local open = false
        for _, step in ipairs(B.Table(layout.undo) and layout.undo or {}) do
            if B.Table(step) then
                if step.slot == slot then step.applied = nil end
                open = open or step.applied == true
            end
        end
        if not open then layout.undo = nil end
    end
end

function B.Plan(automatic)
    local state = B.state
    if not state.enabled or state.profile ~= "tartarus" or B.Blocked() or NRF.RotationStore.TalentChangePending() then return end
    local plan = B.Tartarus.Plan(automatic)
    if plan and not automatic and B.ClassPlan then B.ClassPlan(plan) end
    return plan
end
end)
