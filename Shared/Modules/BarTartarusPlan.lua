local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
local order = {"F","G","3","SHIFT-3","6","SHIFT-6","7","SHIFT-7","Q","E","SHIFT-Q","SHIFT-E","1","2","SHIFT-1","SHIFT-2"}
local fixed = {F="rotation", G="second", ["3"]="heal", ["SHIFT-3"]="def", ["6"]="kick", ["SHIFT-6"]="stun",
    Q="cd", E="cd", ["SHIFT-Q"]="cd", ["SHIFT-E"]="cd", ["1"]="core", ["2"]="core"}

function T.Purpose(key, role)
    if T.clickIndex[key] then return "extra" end
    if fixed[key] then return fixed[key] end
    if key == "7" or key == "SHIFT-7" then
        if role == "unknown" then return "unknown" end
        if (key == "7") ~= (role == "tank") then return "move" end
        -- Without a taunt this key stayed empty for good. It takes the first situational spell of the class (zentrale #52).
        local own = T.skills[NRF.RotationStore.Class()]
        return own and not own.taunt and own.util and "util" or "taunt"
    end
    local value = B.Layout()[key]
    if value == "core" or value == "cd" or value == "def" or value == "extra" then return value end
    return "free"
end

local function check(item, automatic, clicks)
    local slot, reason, steps = T.Resolve(item.key, clicks)
    if not slot then return reason end
    item.slot, item.routedSteps = slot, steps
    local owned, live = B.state.managed[slot], B.Read(slot)
    if T.Reserved(slot, item.key, automatic) or B.state.protected[slot] then return "protected" end
    if not live then return "unreadable" end
    if owned and (not B.Same(live, owned) or (owned.kind == "macro" and not B.VerifiedMacro(owned, true))) then
        return "protected"
    end
    if not owned and live.kind ~= "empty" then return "occupied" end
    if not owned and automatic then return "unconfirmed" end
    item.before = owned or live
end

-- Translations can change between ranks, or give two unrelated spells the same name.
local firstRank
local function family(id)
    if not T.ranks then return id end
    if not firstRank then
        firstRank = {}
        for base, ranks in pairs(T.ranks) do
            for _, rank in ipairs(ranks) do firstRank[rank] = base end
        end
    end
    return firstRank[id] or id
end

T.KeypadSpellFamily=family
function T.ProvenClassSpell(slot,live)
    if not B.Table(live) or live.kind~="macro" then return end
    local owned=B.state.managed[slot]
    if B.Table(owned) and B.Number(owned.classSpell) and owned.classSpell>0
        and B.Same(live,owned) and B.VerifyClass and B.VerifyClass(owned,slot) then
        if B.ReplacedSpell and not B.ReplacedSpell(owned,slot) then return end -- An extra leaves the normal spell alone.
        return owned.classSpell
    end
end

local function sameSpell(a, b)
    return a.kind == "spell" and (a.id == b.override or family(a.id) == family(b.id))
end

-- Prefer one learned choice per step so two alternatives do not crowd out the next attack.
local function prefer(steps, available, preferred)
    local count = 0
    for _, step in ipairs(steps or {}) do
        for _, id in ipairs(type(step) == "table" and step or {step}) do
            if available[id] then
                if not preferred[id] then count = count+1 end
                preferred[id] = true
                break
            end
        end
    end
    return count
end


-- Forever-specific spell families, validated against the current player spellbook.
local formSpells={
 [9]={["1"]={1328617,6807},["2"]={407995,779},["3"]={22842},["6"]={5211},
        ["7"]={6795},Q={99,5209},E={16857,16979}},
 [7]={["1"]={1082,5221},["2"]={1822,1328618},["6"]={22570},
        ["7"]={1850},Q={5217},E={1079,22568}},
}
-- Up to test.50 Dash moved to 3 while 7 of the cat page was taken. Such a copy leaves with the next "Automatic" (zentrale #80).
function T.FormRetired(owned)
    return owned.kind=="spell" and owned.formPage==7 and owned.key=="3" and family(owned.id)==1850
end
function T.FormCandidate(change)
    local a=change.after
    if a.formSpec~=NRF.RotationStore.Spec() then return false end
    local learned=B.Spellbook()
    for _,id in ipairs(formSpells[change.formPage] and formSpells[change.formPage][change.key] or {}) do
        local act=learned(id,a.category,true)
        if act and (act.id==a.id or act.override==a.id) then return true end
    end
    return false
end
-- These only work in their form. Where the form page has its own free slot for them, they do not take a normal key.
local formBound={[22842]=9,[6795]=9,[5211]=9}
local function hasFormSlot(id)
    local form=Project.client=="Forever" and NRF.RotationStore.Class()=="DRUID" and formBound[family(id)]
    if not form or not T.SeenFormPage(form) then return false end
    for key,ids in pairs(formSpells[form]) do
        if ids[1]==family(id) then
            local slot=T.FormSlot(key,form)
            local live=slot and B.Read(slot,nil,form)
            return live and (live.kind=="empty" or live.kind=="spell" and family(live.id)==family(id)) or false
        end
    end
    return false
end
-- Why a key of a form page gets nothing. One key that cannot be read never holds up the others (zentrale #80).
local function formTrace(lines,...)
    local parts={}
    for i=1,select("#",...) do parts[i]=tostring((select(i,...))) end
    lines[#lines+1]=table.concat(parts," ")
end
local function addFormPages(plan,learned,links)
    if Project.client~="Forever" or NRF.RotationStore.Class()~="DRUID" then return end
    local lines={}
    T.formTrace=T.formTrace or lines -- The first plan of a click counts, later ones see what it placed.
    if B.Blocked() then return formTrace(lines,"blocked") end
    local fixed={}
    local function mark(set,action)
        if not action then return end
        if action.kind=="spell" then
            set[family(action.id)]=true
            if action.override then set[family(action.override)]=true end
        elseif action.classSpell then set[family(action.classSpell)]=true end
    end
    for _,item in ipairs(plan.items) do
        local link=links[item.key]
        if B.Table(link) and link.bar~="ActionButton" and item.key~="F" and item.key~="G" then
            local live=item.slot and B.Read(item.slot)
            local owned=B.state.managed[item.slot]
            if not live then
                formTrace(lines,"unread",item.key,item.slot)
                live={kind="unread"}
                if not item.after and B.Table(owned) then mark(fixed,owned) end
            end
            -- A spell that this plan takes off a fixed key is free for the form page.
            -- Only an own spell there counts. A copy the client or the player put on such a key says nothing about the form (zentrale #80).
            if not item.after and B.Table(owned) and B.Same(live,owned) then mark(fixed,live) end
            mark(fixed,item.after)
            if live.kind=="macro" and B.Table(owned) and owned.classSpell and B.Same(live,owned)
                and B.VerifyClass and B.VerifyClass(owned,item.slot) then mark(fixed,owned) end
        end
    end
    for _,form in ipairs({9,7}) do
        local page=T.SeenFormPage(form)
        if not page then if T.KnowsForm(form,true) then formTrace(lines,form,"nopage") end
        else
            local unread,used={},{}
            for id in pairs(fixed) do used[id]=true end
            for i=1,12 do
                local live=B.Read((page-1)*12+i,nil,form)
                if live then mark(used,live) else unread[(page-1)*12+i]=true end
            end
            do
                for _,key in ipairs({"7","6","3","1","2","Q","E"}) do
                    local slot=T.FormSlot(key,form)
                    local before=slot and B.Read(slot,nil,form)
                    local owner=slot and B.state.managed[slot]
                    local wanted,known
                    for _,id in ipairs(formSpells[form][key] or {}) do known=known or learned(id,"form",true) end
                    if known and not slot then
                        local locked=T.FormSlot(key,form,true)
                        formTrace(lines,form,key,known.id,locked and "protected" or "noslot",locked or select(2,T.Resolve(key)) or "-")
                    elseif known and unread[slot] then
                        formTrace(lines,form,key,known.id,"unread",slot)
                        plan.items[#plan.items+1]={key=key,formPage=form,purpose=T.Purpose(key,plan.role),reason="unreadable"}
                    elseif known and (before.kind~="empty" or owner and owner.kind~="empty") then
                        formTrace(lines,form,key,known.id,before.kind~="empty" and "occupied" or "owned",slot,before.id or owner and owner.id)
                    end
                    if before and before.kind=="empty" and (not owner or owner.kind=="empty") then
                        local category=T.Purpose(key,plan.role)
                        for _,id in ipairs(formSpells[form][key] or {}) do
                            local action=learned(id,category,true)
                            if action and not used[family(action.id)] and (not action.override or not used[family(action.override)]) then
                                mark(used,action)
                                action.key,action.formPage,action.formSpec=key,form,plan.spec
                                local item={key=key,slot=slot,formPage=form,purpose=category,before=before,after=action}
                                plan.changes[#plan.changes+1],plan.items[#plan.items+1],plan.keys[slot]=item,item,key
                                wanted=true
                                formTrace(lines,form,key,action.id,"planned",slot)
                                break
                            end
                        end
                        if known and not wanted then formTrace(lines,form,key,known.id,"used",slot) end
                    end
                end
            end
        end
    end
end

function T.Plan(automatic,setup)
    local config = B.Layout()
    local template, label, heal, _, spec = NRF.RotationTemplate()
    local skills = T.skills[NRF.RotationStore.Class()]
    if not template or not skills or not B.Table(config.links) then return end
    local plan = {tartarus=true, label=label, role=T.Role(), spec=spec, items={}, keys={},
        changes={}, issues={}, empty={}, clicks={}}
    local learned, byName = B.Spellbook()
    local formSetup = not automatic and not setup
    local grid = formSetup and T.GridOn and T.GridOn()
    local used, inRotation, pools = {}, {}, {}
    local keepOnly, roleSpells, manual = {}, {}, {}
    local function pool(category)
        if pools[category] then return pools[category] end
        local list, preferred, allowed, available = {}, {}, {}, {}
        local entries = skills[category] or {}
        for _, id in ipairs(entries) do allowed[id] = true end
        local opener
        for _, id in ipairs(entries) do
            local spell = learned(id, category, true)
            -- Dispels never take a flexible key. They get a free slot next to the keypad.
            if category == "util" and T.cleanse[id] then spell = nil end
            local talent = category == "stun" and T.stunTalent and T.stunTalent[id]
            if spell and talent and B.Call(C_SpellBook and C_SpellBook.IsSpellKnown, talent) ~= true then
                spell = nil
            end
            -- Both IDs of a replacement must serve this key. A talent can change the action's purpose.
            if spell and spell.override and not allowed[spell.id] then
                if not automatic and T.manualBase and T.manualBase[id] == spell.id
                    and B.Call(C_Spell and C_Spell.GetOverrideSpell, spell.id, 0, true) == id then
                    spell.area = T.area[id]
                    manual[category] = spell
                end
            elseif spell then
                -- Former flexible picks stay in place but no longer compete with their dedicated key.
                if T.keepOnly[id] == category then keepOnly[spell] = true end
                spell.area, spell.stealth = T.area[id], T.stealth[id]
                if category == "stun" and spell.stealth then
                    opener = spell
                else
                    available[id] = spell
                end
            end
        end
        if category == "core" then
            if prefer(template.cycle, available, preferred) < 2 then prefer(template.once, available, preferred) end
        elseif category == "cd" then
            prefer(template.cd, available, preferred)
        end
        local front = 0
        for _, id in ipairs(entries) do
            if available[id] then
                if preferred[id] then front = front+1 end
                table.insert(list, preferred[id] and front or #list+1, available[id])
            end
        end
        if #list == 0 and opener then list[1] = opener end
        pools[category] = list
        return list
    end

    local function taken(spell)
        return used[family(spell.id)] or used[spell.override] or used[spell.name]
    end
    local function markSpell(spell)
        used[family(spell.id)] = true
        if Project.client == "Retail" then
            local name = spell.name or B.SpellName(spell.id)
            if name then used[name] = true end
        end
    end
    local function assign(item, action)
        action.key = item.key
        item.after = action
        if action.kind == "spell" then markSpell(action) end
    end
    local clicks = T.LinkedClicks()
    local function consider(key)
        local item = {key=key, purpose=T.Purpose(key, plan.role)}
        if grid and T.GridKey(key) then item.purpose = T.GridPurpose(key, item.purpose) end
        plan.items[#plan.items+1] = item
        item.reason = check(item, automatic, clicks)
        -- Earlier versions could put a dispel on a flexible key. Leave that slot untouched.
        if item.before and item.before.kind == "spell" and T.cleanse[family(item.before.id)] then
            item.reason = "protected"
        end
        if item.purpose == "free" or item.purpose == "unknown" then
            item.reason = item.reason or item.purpose
        end
        if not item.reason then
            plan.keys[item.slot] = key
            if item.purpose == "extra" then
                if item.before.classSpell then item.after = item.before
                elseif item.before.kind ~= "empty" then item.reason = "occupied" end
            end
            if item.before.replace and item.before.classSpell and item.purpose ~= "extra" then item.after = item.before end
            -- An own, verified rotation on F or G is in order. It is not a missing ability.
            if (key == "F" or key == "G") and item.before.kind == "macro" then item.after = item.before end
            if item.before.healBody and item.before.spell then used[item.before.spell] = true end
            local previous = item.before.category
            if (previous == "move" or previous == "taunt" or previous == "util") and previous ~= item.purpose then
                roleSpells[previous] = item.before
            end
        elseif item.slot then
            local live = B.Read(item.slot)
            if live and live.kind == "spell" then markSpell(live) end
        end
    end
    for _, key in ipairs(order) do consider(key) end
    if clicks then
        for _, key in ipairs(T.clickKeys) do
            if config.links[key] then consider(key) end
        end
    end

    -- Every own key of the grid follows its role: the better spell once it is learned, empty when it is gone (zentrale #77).
    local alive = grid and T.GridAlive(plan.spec, learned)
    for _, item in ipairs(grid and plan.items or {}) do
        local spell, known = T.GridFollow(item, plan, learned, taken, family, alive)
        if spell and spell.kind == "empty" then item.after = {kind="empty", key=item.key, category=item.purpose}
        elseif spell then
            spell.category, spell.grid = item.purpose, true
            assign(item, spell)
        elseif known then
            item.after = item.before
            if item.before.kind == "spell" then markSpell(item.before) end
        end
    end

    for _,item in ipairs(plan.items) do
        if item.slot and item.key~="F" and item.key~="G" and not item.formPage and not (grid and item.after and item.after~=item.before) then
            local spellID=T.ProvenClassSpell(item.slot,B.Read(item.slot))
            if spellID then markSpell({id=spellID}) end
        end
    end

    -- DPS has a separate preview and is committed only on explicit Confirm.
    local function choose(item, keep)
        local old, purpose = item.before, item.purpose
        if item.reason or item.after or not old or purpose == "rotation" or purpose == "second" or purpose == "extra" then return end
        local role = grid and not keep and T.GridKey(item.key) -- Only the spell of the matrix, or nothing (zentrale #77).
        if role and not (item.key == "3" and config.macro) then return end
        local wanted = role and old.kind == "empty" and T.GridCore(item.key, plan.spec, learned, taken)
        if role and old.kind == "empty" and not wanted then return end
        if item.key == "3" and config.macro then
            if keep or automatic then return end
            local spell, invalid
            for _, candidate in ipairs(pool(skills.macroHeal and "macroHeal" or "direct")) do
                if not B.CanMacroSpell(candidate) then invalid = true
                elseif candidate.name == old.spell then spell = candidate break
                elseif not spell and not taken(candidate) and (not wanted or family(candidate.id) == family(wanted.id)) then spell = candidate end
            end
            if wanted and not spell then return end
            local proposal = spell and T.HealProposal(spell)
            if not proposal then item.reason = invalid and "classBook" or "noHeal" return end
            if old.kind ~= "empty" and not (old.healBody and B.Same(old, proposal)) then
                item.reason = "occupied"
                return
            end
            plan.macro = proposal
            if proposal.manual or not B.Supported() then
                proposal.create, proposal.manual = nil, true
                item.reason = "manual"
            else
                assign(item, proposal)
                markSpell(spell)
            end
            return
        end
        if old.kind == "macro" then item.reason = "occupied" return end
        local function pick(category)
            for _, spell in ipairs(pool(category)) do
                if not taken(spell) and not (formSetup and hasFormSlot(spell.id)) and (keep or not keepOnly[spell])
                    and (keep or purpose ~= "core" or not inRotation[spell.name])
                    and (not keep or sameSpell(roleSpells[purpose] or old, spell)) then
                    assign(item, spell)
                    return true
                end
            end
        end
        if purpose == "heal" then
            if not pick("direct") and not pick("heal") then pick("def") end
        elseif purpose == "def" then
            if not pick("def") and item.key == "SHIFT-3" and not pick("heal") then pick("direct") end
        elseif purpose == "stun" then
            -- A learned stun supersedes a managed control fallback even during the keep pass.
            -- A stun that belongs to the form page leaves this key to the control fallback.
            local stun = false
            for _, spell in ipairs(pool("stun")) do stun = stun or not (formSetup and hasFormSlot(spell.id)) end
            pick(stun and "stun" or "control")
        else
            pick(purpose)
        end
        if not keep and not item.after and old.kind == "empty" then
            local suggestion = manual[purpose == "stun" and "control" or purpose]
            if suggestion and not taken(suggestion) then
                item.suggestion, item.reason = suggestion, "suggest"
                markSpell(suggestion)
            end
        end
    end

    -- Keep matching families in place before filling gaps, including the second cooldown on each row.
    for _, item in ipairs(plan.items) do choose(item, true) end
    if grid then
        for _, item in ipairs(plan.items) do choose(item, false) end
        for _, item in ipairs(plan.items) do
            local spell = item.before and item.before.kind == "empty" and not item.after and not item.reason
                and T.GridCore(item.key, plan.spec, learned, T.GridTaken(taken, family))
            if spell then
                spell.category, spell.grid = item.purpose, true
                assign(item, spell)
            end
        end
    end
    for _, item in ipairs(plan.items) do
        choose(item, false)
        local old, after = item.before, item.after
        if old and not item.reason and not after then
            if old.kind == "empty" then
                plan.empty[#plan.empty+1] = item.slot
            elseif old.kind == "spell" and ((old.category == "move" or old.category == "taunt" or old.category == "util")
                and old.category ~= item.purpose or formSetup and hasFormSlot(old.id)) then
                -- On a role change the opposite action may not exist. Only clear a still-restorable spell.
                for _, spell in ipairs(pool(old.category)) do
                    if old.id == spell.id or old.id == spell.override then
                        after = {kind="empty", key=item.key, category=item.purpose}
                        item.after = after
                        break
                    end
                end
            end
            if not after then
                item.reason = item.purpose == "extra" and "available" or item.rotationReason or (item.key == "G" and "noSecond" or "missing")
            end
        end
        if after and not B.Same(old, after) and not (old.kind == "spell" and old.id == after.override) then
            plan.changes[#plan.changes+1] = item
        end
        if item.reason and config.links[item.key] and item.reason ~= "free" and item.reason ~= "available" then
            plan.issues[#plan.issues+1] = item
        end
    end
    if config.click then
        for _, spell in ipairs(pool("click")) do plan.clicks[#plan.clicks+1] = spell.name end
    end
    if not automatic and not setup then addFormPages(plan,learned,config.links) end
    return plan
end
end)
