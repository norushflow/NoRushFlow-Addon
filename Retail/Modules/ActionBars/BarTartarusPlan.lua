local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
local order = {"F","G","3","SHIFT-3","6","SHIFT-6","7","SHIFT-7","Q","E","SHIFT-Q","SHIFT-E","1","2","SHIFT-1","SHIFT-2"}
local fixed = {F="rotation", G="second", ["3"]="heal", ["SHIFT-3"]="def", ["6"]="kick", ["SHIFT-6"]="stun",
    Q="cd", E="cd", ["SHIFT-Q"]="cd", ["SHIFT-E"]="cd", ["1"]="core", ["2"]="core"}

function T.Purpose(key, role, view)
    if T.clickIndex[key] then return "extra" end
    if fixed[key] then return fixed[key] end
    if key == "7" or key == "SHIFT-7" then
        if role == "unknown" then return "unknown" end
        if B.ShortcutVariant and B.ShortcutVariant(key,role) then return "move" end
        if key=="SHIFT-7" and role=="other" and NRF.RotationStore.Class()=="WARRIOR"
            and NRF.RotationStore.Spec()~=73 then return NRF.RotationStore.Spec()==72 and "util" or "free" end
        if (key == "7") ~= (role == "tank") then return "move" end
        -- Without a taunt this key stayed empty for good. It takes the first situational spell of the class (zentrale #52).
        local own = T.skills[NRF.RotationStore.Class()]
        return own and not own.taunt and own.util and "util" or "taunt"
    end
    local value = (view or B.Layout())[key]
    if value == "core" or value == "cd" or value == "def" or value == "extra" then return value end
    return "free"
end

local function check(item, automatic, clicks, setup)
    local slot, reason, steps = T.Resolve(item.key, clicks, setup and setup.layout.links)
    if setup and not T.UniqueKey(item.key,setup.layout.links[item.key]) then return "ambiguous" end
    if not slot then return reason end
    item.slot, item.routedSteps = slot, steps
    local owned, live = B.state.managed[slot], B.Read(slot)
    if T.Reserved(slot, item.key, automatic) or B.state.protected[slot] then return "protected" end
    if not live then return "unreadable" end
    if owned and (not B.Same(live, owned) or (owned.kind == "macro" and not B.VerifiedMacro(owned, true))) then
        return "protected"
    end
    if (setup or not owned) and live.kind ~= "empty" then return "occupied" end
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

-- Only verified F coverage may displace a damage key. Prefer literal spell IDs or
-- executable cast lines, not tooltip labels. Include Blizzard's live damage list
-- only if this sequence actually contains the Single-Button Assistant.
local function coverage(record)
    local ids, names = {}, {}
    local assistant = false
    local function casts(body)
        for line in (B.Text(body) and body or ""):gmatch("[^\r\n]+") do
            local kind, payload=line:match("^%s*/(cast%a*)%s+(.+)$")
            if kind=="cast" or kind=="castsequence" then
                payload=payload:gsub("%b[]",""):gsub("^%s*reset=[^%s]+%s*","")
                for name in payload:gmatch("[^;,]+") do
                    local spell=name:match("^%s*!?(.-)%s*$")
                    if B.Text(spell) then names[spell]=true end
                end
            end
        end
    end
    for _, step in ipairs(record and record.steps or {}) do
        if B.Table(step) then
            if step.assistant then assistant=true end
            if B.Text(step.macro) then casts(step.macro)
            elseif not step.assistant then
                if B.Number(step.id) then ids[step.id]=true end
                if B.Text(step.name) then names[step.name]=true end
            end
        end
    end
    casts(record and record.body)
    local api=C_AssistedCombat
    if assistant and B.Call(api and api.IsAvailable)==true then
        local spells=B.Call(api.GetRotationSpells)
        if B.Table(spells) then
            for _,id in ipairs(spells) do if B.Number(id) and id>0 then ids[id]=true end end
        end
    end
    return function(spell)
        return spell and (ids[spell.id] or (spell.override and ids[spell.override]) or names[spell.name]) and true or false
    end
end

-- Only verified fixed-row links are shared across forms. Spell identity
-- tracks base/override IDs, not localized labels. Treat Dash/Tiger Dash as
-- one utility choice; both belong to the same decision on Cat 7.
local function formFamily(id)
    return (id == 1850 or id == 252216) and 1850 or family(id)
end
local function spellIDs(action, emit)
    if not action or action.kind ~= "spell" then return end
    for _,id in pairs({action.id,action.override}) do
        if B.Number(id) and id > 0 then
            emit(formFamily(id))
            local alt = B.Call(C_Spell and C_Spell.GetOverrideSpell, id, 0, true)
            if B.Number(alt) and alt > 0 then emit(formFamily(alt)) end
        end
    end
end
local function markIDs(set, action)
    spellIDs(action,function(id) set[id]=true end)
end
local function hasIDs(set, action)
    local found=false
    spellIDs(action,function(id) if set[id] then found=true end end)
    return found
end
local function readFormPage(page)
    local seen={}
    for i=1,12 do
        local actual=B.Read((page-1)*12+i,nil,page)
        if not actual then return end
        -- F8 to 0 repeat the normal page there. They are no reason to change one of the core keys.
        local grid=i>7 and B.Keypad and B.Keypad.Grid
        if not (grid and grid.Owner((page-1)*12+i,B.Keypad.slots.raw((page-1)*12+i))) then markIDs(seen,actual) end
    end
    return seen
end
local function fixedItem(link)
    return B.Table(link) and link.bar~="ActionButton"
end

-- Keep mobility/defensives manual. Cat never inherits Guardian damage coverage.
local utility={106898,102401,132469,102793,2782,2908,20484,22812,61336,22842,99,5211,102359,33786}
local pageUtility={102401,132469,2782,2908,20484,22812,61336,22842,99,5211,102359,33786}
-- Frenzied Regeneration only works as a bear: never a filler for the cat page (zentrale #52).
local catUtility={102401,132469,2782,2908,20484,22812,61336,99,5211,102359,33786}
local formOrder={"3","6","7","SHIFT-3","SHIFT-6","SHIFT-7","1","2","Q","E","SHIFT-1","SHIFT-2","SHIFT-Q","SHIFT-E"}
local formData={
    [9]={
        fallback={["1"]={33917,77758},["2"]={77758,6807}},
        common={["3"]={22842,22812},["6"]={106839,78675},["7"]={6795},
            ["SHIFT-3"]={61336,22812,192081},["SHIFT-6"]={5211,99,132469},["SHIFT-7"]={102401},
            Q={106898,132469},E={102793,132469,2782,2908}},
    },
    [7]={
        fallback={["1"]={5221,1822},["2"]={1822,22568,1079,106785,5221}},
        common={["3"]={5215,22812},["6"]={106839,78675},["7"]={1850,252216,102401},
            ["SHIFT-3"]={61336,22812},["SHIFT-6"]={5211,22570,132469},["SHIFT-7"]={102401},
            Q={106898,132469},E={102793,132469,2782,2908}},
    },
}
-- Taken off the cat page again: Frenzied Regeneration only works as a bear, Regrowth leaves the cat form (zentrale #52).
local misplaced={[22842]=true,[8936]=true}
function T.Misplaced(owned) return owned.formPage==7 and misplaced[owned.id]==true end
-- With the grid a form page keeps the role of every key as well: the page of the own form has the spells of the matrix, the
-- other one only what fits the role. Q and E stay empty there (zentrale #77).
local formRole={
    [9]={["1"]={33917,77758},["2"]={77758,6807},["3"]={22842},["6"]={106839},["7"]={6795}},
    [7]={["1"]={5221,1822},["2"]={1822,22568},["6"]={106839},["7"]={252216,1850}},
}
local function formIDs(form,key,covered,spec)
    if spec then
        if form==7 and spec==103 or form==9 and spec==104 then return T.GridList(key,spec) end
        return formRole[form] and formRole[form][key] or {}
    end
    local data=formData[form]
    if not data then return {} end
    return (not covered and data.fallback[key]) or data.common[key] or (form==7 and catUtility or pageUtility)
end

-- These only work in their form. Where the form page has its own free slot for them, they do not take a normal key.
local formBound={[22842]={9},[6795]={9},[106839]={9,7}}
local function hasFormSlot(id)
    -- Ironfur has no key of its own there (often it is part of F), but without Bear it does nothing at all.
    if id==192081 then
        for key in pairs(formData[9].common) do if T.FormSlot(key,9) then return true end end
    end
    for _,page in ipairs(formBound[id] or {}) do
        for key,ids in pairs(formData[page].common) do
            if ids[1]==id then
                local slot=T.FormSlot(key,page)
                local live=slot and B.Read(slot,nil,page)
                if live and (live.kind=="empty" or live.kind=="spell" and live.id==id) then return true end
            end
        end
    end
    return false
end

function T.FormCandidate(change)
    local spec=NRF.RotationStore.Spec()
    local act=change.after
    if act.formSpec~=spec then return false end
    local learned=B.Spellbook()
    -- Undo puts back what this assistant itself took off the cat page.
    if act.misplaced and change.formPage==7 and misplaced[act.id] then
        return learned(act.id,act.category,true)~=nil
    end
    for _, mode in ipairs({false,true}) do
        for _,id in ipairs(formIDs(change.formPage,change.key,mode,T.GridOn and T.GridOn() and T.GridRoles() and spec or nil)) do
            local current=learned(id,act.category,true)
            if current and current.id==act.id and current.name==act.name and current.override==act.override then
                return true
            end
        end
    end
    return false
end

local function addFormPages(plan, learned, covered, record, pages, links, grid)
    local shared={}
    -- This includes occupied/protected spells and planned writes, without
    -- changing them. Do not guess if a calibrated fixed slot cannot be read.
    for _,item in ipairs(plan.items) do
        if item.key~="F" and item.key~="G" and fixedItem(links[item.key]) then
            local actual=item.slot and B.Read(item.slot)
            if not actual then return end
            -- A spell that this plan takes off a fixed key is free for the form page.
            if not item.after or B.Same(item.after,actual) then markIDs(shared,actual) end
            markIDs(shared,item.after)
            if item.after and item.after.kind=="macro" and item.after.classSpell then
                markIDs(shared,{kind="spell",id=item.after.classSpell})
            end
            local owned=B.state.managed[item.slot]
            if actual.kind=="macro" and owned and owned.classSpell and B.Same(actual,owned)
                and B.VerifyClass and B.VerifyClass(owned,item.slot) then
                markIDs(shared,{kind="spell",id=owned.classSpell})
            end
        end
    end
    for _,page in ipairs({9,7}) do
        local exists=pages[page]
        if exists then
            for id in pairs(shared) do exists[id]=true end
            local useF=record and (page==9 and plan.spec==104 or page==7 and plan.spec==103)
            for _,key in ipairs(formOrder) do
                local slot=T.FormSlot(key,page)
                local before=slot and B.Read(slot,nil,page)
                local owned=slot and B.state.managed[slot]
                -- Earlier builds filled a free cat key with one of these. Only that own entry goes,
                -- a spell the player put there stays.
                if page==7 and before and before.kind=="spell" and misplaced[before.id] and B.Table(owned)
                    and owned.formPage==7 and owned.key==key and B.Same(owned,before) then
                    local category=T.Purpose(key,plan.role)
                    before={kind="spell",id=before.id,name=owned.name,category=owned.category or category,key=key,
                        formPage=7,formSpec=plan.spec,misplaced=true}
                    local item={key=key,slot=slot,formPage=page,purpose=category,before=before,
                        after={kind="empty",key=key,category=category}}
                    plan.changes[#plan.changes+1],plan.items[#plan.items+1],plan.keys[slot]=item,item,key
                end
                -- An own spell there gives way to a better one of the same key.
                local better=grid and before and before.kind=="spell" and not before.misplaced and B.Table(owned) and owned.formPage==page
                    and owned.key==key and B.Same(owned,before)
                if before and (before.kind=="empty" and (not owned or owned.kind=="empty") or better) then
                    local category=T.Purpose(key,plan.role)
                    for _,id in ipairs(formIDs(page,key,useF,grid and plan.spec or nil)) do
                        local action=learned(id,category,true)
                        if better and action and (action.id==before.id or action.override==before.id) then break end
                        if action and not hasIDs(exists,action) and (grid or not (useF and covered(action))) then
                            markIDs(exists,action)
                            action.key,action.formPage,action.formSpec=key,page,plan.spec
                            local item={key=key,slot=slot,formPage=page,purpose=category,before=before,after=action}
                            plan.changes[#plan.changes+1],plan.items[#plan.items+1],plan.keys[slot]=item,item,key
                            break
                        end
                    end
                end
            end
        end
    end
end

function T.Plan(automatic, setup)
    local config = setup and setup.layout or B.Layout()
    local template, label, heal, _, spec = NRF.RotationTemplate()
    local skills = T.skills[NRF.RotationStore.Class()]
    if not template or not skills or not B.Table(config.links) then return end
    local plan = {tartarus=true, label=label, role=T.Role(config), spec=spec, items={}, keys={},
        changes={}, issues={}, empty={}, clicks={}}
    local learned, byName = B.Spellbook()
    local druidForms=Project.client=="Retail" and not automatic and not setup and NRF.RotationStore.Class()=="DRUID"
    local pages={}
    if druidForms then
        for _,page in ipairs({9,7}) do
            if T.KnowsForm(page) then pages[page]=readFormPage(page) end
        end
    end
    local record
    if druidForms and B.DPSPlacement then
        record=B.DPSPlacement.ConfirmedF()
        plan.dps=B.DPSPlacement.Preview(true)
        if not record then
            for _,row in ipairs(plan.dps and plan.dps.actions or {}) do
                if row.key=="F" and row.role=="damage" then
                    record,plan.formsRequireF=row.record,true
                    break
                end
            end
        end
    end
    local covered=coverage(record)
    local grid = not automatic and not setup and T.GridOn and T.GridOn()
    local used, inRotation, pools = {}, {}, {}
    local keepOnly, roleSpells, manual = {}, {}, {}
    local own = {}
    for _, id in ipairs(skills.util or {}) do own[id] = true end
    local function pool(category)
        if pools[category] then return pools[category] end
        local list, preferred, allowed, available = {}, {}, {}, {}
        local entries = (category == "formUtil" and utility) or skills[category] or {}
        if category == "def" and spec == 73 then
            preferred[2565], preferred[190456] = true, true
        end
        for _, id in ipairs(entries) do allowed[id] = true end
        local opener
        for _, id in ipairs(entries) do
            local spell = learned(id, category, true)
            -- Dispels never take a flexible key. They get a free slot next to the keypad.
            if category == "util" and T.cleanse[id] then spell = nil end
            if grid and category == "move" and id == 783 then spell = nil end -- Travel Form has X in the grid.
            if setup and not NRF.CharacterRotation.Eligible(spell) then spell = nil end
            local talent = category == "stun" and T.stunTalent and T.stunTalent[id]
            if spell and talent and B.Call(C_SpellBook and C_SpellBook.IsSpellKnown, talent) ~= true then
                spell = nil
            end
            -- Both IDs of a replacement must serve this key. A talent can change the action's purpose.
            if spell and spell.override and not allowed[spell.id] then
                -- Where both serve as utility the spell gets its place there, no hint is needed.
                if not automatic and not (own[id] and own[spell.id]) and T.manualBase and T.manualBase[id] == spell.id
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
        if action.category=="formUtil" then
            local selected={}
            for key, value in pairs(action) do selected[key]=value end
            selected.category=item.purpose
            action=selected
        end
        action.key = item.key
        item.after = action
        if action.kind == "spell" then markSpell(action) end
    end
    local clicks = not setup and T.LinkedClicks()
    local shortcut = not automatic and B.ClassShortcut and B.ClassShortcut("SHIFT-7",plan.role,setup)
    local dedicated = B.ShortcutVariant and B.ShortcutVariant("SHIFT-7",plan.role)
    if grid and not shortcut then dedicated = nil end -- The plain spell has the same key.
    if dedicated then used[dedicated.id] = true end
    if shortcut then used[shortcut.rank], used[shortcut.spell] = true, true end
    local function consider(key)
        local item = {key=key, purpose=T.Purpose(key, plan.role, config)}
        if grid and T.GridKey(key) then item.purpose = T.GridPurpose(key, item.purpose) end
        plan.items[#plan.items+1] = item
        item.reason = check(item, automatic, clicks, setup)
        if dedicated and key == "SHIFT-7" then
            if setup then item.reason = item.reason or "missing" return end
            item.shortcut = shortcut and (shortcut.spell.." [@cursor]")
            if item.reason then return end
            if not shortcut then
                item.reason = item.before.kind == "empty" and "missing" or "occupied"
                return
            end
            local old = item.before
            if old.kind ~= "empty" then
                if old.classSpell == shortcut.base and B.VerifyClass(old,item.slot)
                    and B.ClassStillAllowed({slot=item.slot,key=key,after=old,index=shortcut.index,
                        rank=shortcut.rank,spec=shortcut.spec}) then item.after = old
                else item.reason = "occupied" end
                return
            end
            if T.Reserved(item.slot,key,true) then item.reason = "protected" return end
            local option = B.ClassProposal(shortcut.index,item.slot,false)
            if not option or not option.entry or option.key ~= key or option.click
                or option.body ~= shortcut.body or option.entry.body ~= shortcut.body then
                item.reason = "manual"
                item.detail = option and option.reason
                return
            end
            plan.shortcut, plan.keys[item.slot] = option, key
            item.index, item.rank, item.spec = option.index, option.rank, option.spec
            assign(item,{kind="macro",id=option.id,name=option.entry.name,category="move",classSpell=option.base})
            return
        end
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

    -- A macro in place of a spell counts as that spell. Extras leave the normal spell alone.
    for _, item in ipairs(plan.items) do
        local owned = item.slot and item.key ~= "F" and item.key ~= "G" and B.state.managed[item.slot]
        local id = owned and owned.kind == "macro" and B.Same(B.Read(item.slot),owned) and B.ReplacedSpell
            and B.ReplacedSpell(owned,item.slot)
        if id and not (grid and item.after and item.after ~= item.before) then markSpell({id=id}) end
    end

    -- DPS has a separate preview and is committed only on explicit Confirm.
    -- F/G are never borrowed for a heal, nor filled by background planning.
    if setup then
        for _, preset in ipairs({"damage","area"}) do
            local offer = setup[preset]
            for _, step in ipairs(offer and offer.record.steps or {}) do
                if B.Text(step.name) then inRotation[step.name]=true end
            end
        end
    end

    local function choose(item, keep)
        local old, purpose = item.before, item.purpose
        if item.reason or item.after or not old or purpose == "rotation" or purpose == "second" or purpose == "extra" then return end
        local role = grid and not keep and T.GridKey(item.key) -- Only the spell of the matrix, or nothing (zentrale #77).
        if role and not (item.key == "3" and config.macro) then return end
        local wanted = role and old.kind == "empty" and T.GridCore(item.key, plan.spec, learned, taken)
        if role and old.kind == "empty" and not wanted then return end
        if item.key == "3" and config.macro then
            if setup then item.reason="manual" return end
            if keep or automatic then return end
            local spell
            local restoration = spec == 264 and NRF.RotationStore.Class() == "SHAMAN"
            for _, candidate in ipairs(pool(skills.macroHeal and "macroHeal" or "direct")) do
                local heal = candidate
                if restoration or candidate.id == 77472 then
                    heal = T.RestorationHeal(candidate)
                end
                if heal and heal.name == old.spell then spell = heal break end
                if heal and not spell and (not wanted or family(candidate.id) == family(wanted.id)) and not taken(candidate) then spell = heal end
            end
            if wanted and not spell then return end
            if spell and not restoration and not B.CanMacroSpell(spell) then item.reason = "classBook" return end
            local proposal = spell and T.HealProposal(spell)
            if not proposal then item.reason = "noHeal" return end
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
                local duplicateForm = false
                if druidForms and fixedItem(config.links[item.key]) and old.kind=="empty" then
                    duplicateForm = (pages[7] and hasIDs({[1850]=true},spell))
                        or (pages[9] and hasIDs(pages[9],spell)) or (pages[7] and hasIDs(pages[7],spell))
                    -- Leave Roar to Q when that calibrated form slot can use it.
                    duplicateForm = duplicateForm or formFamily(spell.id)==106898
                        and (pages[9] and T.FormSlot("Q",9) or pages[7] and T.FormSlot("Q",7))
                end
                if druidForms and hasFormSlot(spell.id) then duplicateForm = true end
                if not duplicateForm and not taken(spell) and (keep or not keepOnly[spell])
                    and (keep or (purpose ~= "core" and not (setup and purpose == "cd")) or not inRotation[spell.name])
                    and (not record or not covered(spell))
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
            pick(#pool("stun") > 0 and "stun" or "control")
        elseif record and (purpose=="core" or purpose=="cd") then
            pick("formUtil")
        else
            pick(purpose)
        end
        -- Guardian: Growl sits on the bear page, so 7 would stay empty without a form. Dash and Tiger Dash
        -- change into cat form themselves. The bear page and the cat page keep their own 7.
        if druidForms and not keep and not item.after and item.key=="7" and purpose=="taunt"
            and old.kind~="macro" and T.FormSlot("7",9) then
            for _, spell in ipairs(pool("move")) do
                if formFamily(spell.id)==1850 and not taken(spell) then
                    local dash={}
                    for field,value in pairs(spell) do dash[field]=value end
                    dash.category=purpose
                    assign(item,dash)
                    break
                end
            end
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
                and old.category ~= item.purpose or druidForms and hasFormSlot(old.id)) then
                -- On a role change the opposite action may not exist. Only clear a still-restorable spell.
                -- With a verified F, form utility also fills core and cooldown keys, so look there as well.
                for _, category in ipairs({old.category, druidForms and "formUtil" or nil}) do
                    for _, spell in ipairs(pool(category)) do
                        if old.id == spell.id or old.id == spell.override then
                            after = {kind="empty", key=item.key, category=item.purpose}
                            item.after = after
                            break
                        end
                    end
                    if after then break end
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
    if druidForms then addFormPages(plan,learned,covered,record,pages,config.links,grid and T.GridRoles()) end
    return plan
end
end)
