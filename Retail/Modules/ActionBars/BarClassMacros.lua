local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B, M = NRF.Bars, NRF.MacroTools
local T = B.Tartarus
-- One condition per kind, see ClassMacros.lua. A key uses the ground under the cursor or the unit under the mouse.
local conditions = {
    B="[@cursor]", S="[@player]", Z="[@target,harm,nodead]", P="[@focus,harm,nodead]", PF="[@focus,help,nodead]",
    MO="[@mouseover,harm,nodead]", FH="[@mouseover,help,nodead]", TOT="[@mouseover,help,dead]",
    MT="[@mouseover,harm,nodead][@target,harm,nodead]",
    H="[@mouseover,help,nodead][@target,help,nodead][@player]",
    BF="[@mouseover,help,nodead][@target,help,nodead][@player]",
}
-- Without a matching unit under the mouse, a replacement uses the selected target. Extras do not.
local fallback = {MO="[@target,harm,nodead]", FH="[@target,help,nodead]", TOT="[@target,help,dead]"}
-- On a click slot the mouse is over the bar: selected target, or the game's own targeting circle.
local clickConditions = {B="", MO=fallback.MO.." ", FH=fallback.FH.." ", TOT=fallback.TOT.." ",
    BF=fallback.FH.."[@player] "}

local function castBody(condition, spell)
    return "#showtooltip\n/cast "..condition..spell
end

local function clickBody(option)
    local kind = B.ClassVariants()[option.index].kind
    return castBody(clickConditions[kind] or conditions[kind].." ", option.spell)
end

function B.ClassVariants()
    return B.classVariants and B.classVariants[NRF.RotationStore.Class()]
end

function B.CanMacroSpell(spell)
    if not spell then return false end
    local required = B.Call(C_Spell and C_Spell.GetSpellLevelLearned, spell.id)
    if required ~= nil then
        local level = B.Call(UnitLevel, "player")
        if not B.Number(level) or not B.Number(required) or required > level then return false end
    end
    return not spell.override and B.Text(spell.name) and not spell.name:find("[%c%[%];/|]")
        and spell.name == B.SpellName(spell.id)
        and B.Call(C_SpellBook and C_SpellBook.IsSpellKnown, spell.id) == true
        and B.Call(C_Spell and C_Spell.IsSpellPassive, spell.id) == false
        and B.Call(C_Spell and C_Spell.GetOverrideSpell, spell.id, 0, true) == spell.id
end

-- A replacement spell sits in the slot of its base spell. Only the spell that is active right now counts.
local function activeSpell(spell)
    if not spell or not spell.override then return B.CanMacroSpell(spell) and spell or nil end
    local id, api, book = spell.override, C_Spell, C_SpellBook
    local name = B.SpellName(id)
    local active = {kind="spell", id=id, name=name, category=spell.category}
    if not B.Text(name) or name:find("[%c%[%];/|]") or name ~= spell.name
        or B.Call(api and api.IsSpellPassive, id) ~= false
        or B.Call(api and api.GetOverrideSpell, spell.id, 0, true) ~= id
        or B.Call(api and api.GetOverrideSpell, id, 0, true) ~= id then return end
    local required = B.Call(api and api.GetSpellLevelLearned, id)
    if required ~= nil then
        local level = B.Call(UnitLevel, "player")
        if not B.Number(level) or not B.Number(required) or required > level then return end
    end
    -- Some spellbooks report knowledge on the base spell only.
    local learned = B.Call(book and book.IsSpellKnown, id)
    if learned ~= true and not (learned == false and B.Call(book.IsSpellKnown, spell.id) == true) then return end
    return active
end

local function learnedSpell(lookup, v)
    if v.twin and lookup(v.twin, nil, true) then return end
    for i = v.ranks and #v.ranks or 0, 1, -1 do
        local spell = lookup(v.ranks[i], nil, true)
        if spell then return spell end
    end
    return lookup(v.id, nil, true)
end

function B.ClassChoices(inspect)
    local store, variants = NRF.RotationStore, B.ClassVariants()
    local list = {}
    if not variants or (not inspect and not B.state.enabled) or B.Blocked() or store.TalentChangePending() then return list end
    if not C_SpellBook or type(C_SpellBook.IsSpellKnown) ~= "function" or not C_Spell
        or type(C_Spell.IsSpellPassive) ~= "function" or type(C_Spell.GetOverrideSpell) ~= "function" then
        return list, "classBook"
    end
    local class, spec = store.Class(), store.Spec()
    local presets = NRF.RotationPresets[Project.client][class]
    if not presets or not (presets[spec] or (Project.client == "Forever" and spec == "none")) then return list end
    local lookup = B.Spellbook()
    for i, v in ipairs(variants) do
        local found = v.use ~= "none" and (not v.spec or v.spec == spec) and learnedSpell(lookup, v)
        local spell = found and activeSpell(found)
        if spell then
            -- A rankless cast follows the highest learned rank without editing the macro.
            local condition = conditions[v.kind]
            if v.use == "replace" then condition = condition..(fallback[v.kind] or "") end
            local body = castBody(condition.." ", spell.name)
            if #body <= 255 then
                list[i] = {index=i, class=class, spec=spec, base=v.id, rank=spell.id, spell=spell.name, body=body,
                    kind=v.kind, use=v.use, slotSpell=found.id}
                if v.skipFirstLocale and spell.id == v.id and B.Call(GetLocale) == v.skipFirstLocale then
                    list[i].reason = "classRank"
                end
            end
        end
    end
    return list
end

-- One dedicated keyboard destination. This does not make the key an Extra.
function B.ShortcutVariant(key, role)
    for i, variant in ipairs(B.ClassVariants() or {}) do
        local shortcut = variant.shortcut
        if shortcut and key == shortcut.key and role == shortcut.role and not T.clickIndex[key]
            and NRF.RotationStore.Spec() == shortcut.spec then
            return variant,i
        end
    end
end

function B.ClassShortcut(key, role, inspect)
    local variant,i = B.ShortcutVariant(key,role)
    if variant then
        local option = B.ClassChoices(inspect)[i]
        if option and not option.reason then return option end
    end
end

function B.IsExtra(slot, key, clicks)
    if not B.ValidSlot(slot) or not B.state.enabled or B.state.protected[slot] then return false end
    if B.state.profile == "tartarus" then
        return (key == "SHIFT-1" or key == "SHIFT-2" or T.clickIndex[key]) and T.Purpose(key) == "extra"
            and T.Resolve(key, clicks) == slot and not T.Reserved(slot, key, true)
    end
    return not key and B.state.slots[slot] == "extra" -- "Undo" of the earlier default mode.
end

function B.ClassPlace(slot, key, clicks)
    if B.IsExtra(slot, key, clicks) then return true end
    return B.state.profile == "tartarus" and B.state.enabled and B.ValidSlot(slot)
        and not B.state.protected[slot] and B.ClassShortcut(key,T.Role()) ~= nil
        and T.Resolve(key,clicks) == slot and not T.Reserved(slot,key,true)
end

-- Main keys and bar slots where a macro may take the place of a spell this addon placed.
-- F, G, click slots, form pages and the leap key keep their own rules.
function B.ReplacePlace(slot, key, buffLink)
    local state = B.state
    -- The planner's own buff slots right of G have no link of the player. Their stamp is checked instead.
    if buffLink then return T.Allowed({slot=slot, key=key, after={buffLink=buffLink}}) end
    if not state.enabled or not B.ValidSlot(slot) or state.protected[slot] then return false end
    if state.profile == "tartarus" then
        return B.Text(key) and key ~= "F" and key ~= "G" and not T.clickIndex[key]
            and not (B.ShortcutVariant and B.ShortcutVariant(key, T.Role()))
            and T.Resolve(key) == slot and not T.Reserved(slot, key, true)
    end
    return not key
end

local function replaces(owned, option)
    if not B.Table(owned) or owned.kind ~= "spell" or owned.formPage then return false end
    if owned.id == option.base or owned.id == option.rank or owned.id == option.slotSpell then return true end
    local variant, family = B.ClassVariants()[option.index], T.KeypadSpellFamily
    for _, id in ipairs(variant.ranks or {}) do if owned.id == id then return true end end
    return family ~= nil and family(owned.id) == family(option.base)
end

function B.ClassSlots(automatic, option)
    local result, state = {}, B.state
    if option and option.use == "replace" and not automatic then
        local function swap(slot, key)
            local owned = state.managed[slot]
            if replaces(owned, option) and owned.key == key and B.ReplacePlace(slot, key, owned.buffLink)
                and B.Same(B.Read(slot), owned) then
                result[#result+1] = {slot=slot, key=key, before=owned}
            end
        end
        if state.profile == "tartarus" then
            for row=1,2 do
                for _, key in ipairs(T.rows[row]) do
                    local link = B.Layout().links[key]
                    if B.Table(link) then swap(link.slot, key) end
                end
            end
            for i=#T.clickKeys,1,-1 do
                for slot, owned in pairs(state.managed) do
                    if B.Table(owned) and owned.buffLink and owned.key == T.clickKeys[i] then swap(slot, owned.key) end
                end
            end
        end
    end
    local function add(slot, key, clicks)
        if not B.ClassPlace(slot, key, clicks) then return end
        local owned = state.managed[slot]
        if owned and (owned.kind ~= "empty" or owned.key ~= key) then return end
        if automatic and not (owned and owned.extra) then return end
        local live = B.Read(slot)
        if live and live.kind == "empty" then result[#result+1] = {slot=slot, key=key} end
    end
    if state.profile == "tartarus" then
        local links, clicks = B.Layout().links, T.LinkedClicks()
        if not automatic and B.Table(links["SHIFT-7"]) then add(links["SHIFT-7"].slot,"SHIFT-7") end
        for _, key in ipairs({"SHIFT-1","SHIFT-2"}) do
            if B.Table(links[key]) then add(links[key].slot, key) end
        end
        -- Extra click slots fill from the right, like the buffs.
        for i=#T.clickKeys,1,-1 do
            local key = T.clickKeys[i]
            if B.Table(links[key]) then add(links[key].slot, key, clicks) end
        end
    end
    return result
end

-- Client and class are given by the character's own storage. Records from before the variants use the bare spell ID.
-- A variant whose text changed later keeps its previous kind in "was".
local function recordKey(variant, click, earlier)
    local key = variant.id
    if B.Text(earlier) then key = key..":"..earlier
    elseif not variant.plain and not earlier then key = key..":"..variant.kind end
    return click and "click:"..key or key
end

local function prefix(variant, click)
    return click and "NRFTap"..variant.prefix:sub(4) or variant.prefix
end

local function receipt(variant, click, earlier)
    local records = B.state.classMacros
    return B.Table(records) and records[recordKey(variant, click, earlier)] or nil
end

-- An action without a kind was placed by a version that knew one macro per spell.
local function variantOf(action)
    for _, v in ipairs(B.ClassVariants() or {}) do
        if action.classSpell == v.id then
            if action.classKind and action.classKind == v.kind then return v end
            if v.was and action.classKind == v.was then return v, v.was end
            if not action.classKind and (v.plain or v.earlier) then return v, not v.plain end
        end
    end
end

local function olderReceipt(variant, click)
    return variant.earlier and receipt(variant, click, true) or variant.was and receipt(variant, click, variant.was) or nil
end

function B.ClassHeld(variant)
    for _, click in ipairs({false,true}) do
        if receipt(variant, click) ~= nil or olderReceipt(variant, click) ~= nil then return true end
    end
    return false
end

-- Texts of earlier versions. Such a macro stays valid and is never rewritten.
function B.IsEarlierBody(option, body)
    local variant = B.ClassVariants()[option.index]
    local kind = variant.was or variant.kind
    return variant.earlier and body == castBody(conditions[kind].." ", option.spell)
        or variant.was and body == castBody(conditions[kind]..fallback[kind].." ", option.spell) or false
end

-- The same macro except for its comment lines, for example another #showtooltip.
local function commands(body)
    return (("\n"..B.RouteBody(body)):gsub("\n#[^\n]*", ""))
end

local function sameText(saved, body)
    return saved.entry.body == body or saved.adopted == true and commands(saved.entry.body) == commands(body)
end

local function verified(saved, book, variant, click)
    if not book or not B.Table(saved) or not M.Equal(saved.owner, book.owner) or not M.Captured(saved.entry)
        or saved.adopted ~= true and not saved.entry.name:match("^"..prefix(variant, click).."[1-9]%d?$") then return end
    local id = book.names[saved.entry.name:lower()]
    if id and id > book.base and M.Equal(saved.entry, book.entries[id-book.base]) then return id end
end

function B.VerifyClass(action, slot, id)
    id = id or action.id
    if not B.Number(id) then return false end
    local v, earlier = variantOf(action)
    if not v then return false end
    local click = T.clickIndex[action.key]
    local saved = receipt(v, click, earlier)
    return B.Table(saved) and B.Table(saved.entry) and saved.entry.name == action.name
        and (not slot or saved.slot == slot) and verified(saved, M.Library(), v, click) == id
end

-- The normal spell a verified macro stands for. An extra never displaces it.
function B.ReplacedSpell(action, slot)
    if not B.Table(action) or not B.Number(action.classSpell) or action.classSpell < 1 then return end
    local v = variantOf(action)
    if v and v.use ~= "extra" and B.VerifyClass(action, slot) then return action.classSpell end
end

-- Deleting a managed macro protects its slot. Only an explicit setup on
-- an already released keyboard slot can offer a new, separately named copy.
local function unboundMacro(name)
    local ok,first,second=pcall(GetBindingKey,"MACRO "..name)
    return ok and B.Public(first) and B.Public(second) and first==nil and second==nil
end

local function missingShortcut(option, book, saved, variant)
    if option.click or option.key~="SHIFT-7" or option.base~=6544
        or not B.Table(saved) or not M.Equal(saved.owner,book.owner)
        or not M.Captured(saved.entry) or saved.entry.icon~=134400
        or not saved.entry.name:match("^"..variant.prefix.."[1-9]%d?$")
        or saved.entry.body~=option.body or option.body~="#showtooltip\n/cast [@cursor] "..option.spell
        or book.names[saved.entry.name:lower()] or select(2,B.MacroLookup(saved.entry.name))~="missing"
        or not unboundMacro(saved.entry.name) or not B.ClassPlace(option.slot,option.key)
        or not T.UniqueKey(option.key,B.Layout().links[option.key]) then return end
    local live=B.Read(option.slot)
    if not live or live.kind~="empty" then return end
    local managed=B.state.managed[option.slot]
    if saved.slot==option.slot then return not managed end
    -- Undo clears the receipt slot but keeps the linked key as a managed empty slot.
    return saved.slot==nil and M.Equal(managed,{kind="empty",key=option.key})
end

-- For the keypad: a macro of this character with exactly this effect. It must not belong to another entry.
local function existing(option, book)
    local held = {}
    for _, saved in pairs(B.Table(B.state.classMacros) and B.state.classMacros or {}) do
        if B.Table(saved) and B.Table(saved.entry) and B.Text(saved.entry.name) and B.Number(saved.slot) then
            held[saved.entry.name] = true
        end
    end
    local wanted = commands(option.body)
    for i, entry in ipairs(book.entries) do
        if not held[entry.name] and commands(entry.body) == wanted and book.names[entry.name:lower()] == book.base+i then
            return entry, book.base+i
        end
    end
end

local function chooseEntry(option, book, automatic)
    local variant = B.ClassVariants()[option.index]
    local saved = receipt(variant, option.click)
    if B.keypadRun and not automatic then
        -- A stale or edited receipt does not hold the key back. The edited macro itself stays as it is.
        local id = saved and verified(saved, book, variant, option.click)
        if not id or not sameText(saved, option.body) then saved = nil
        elseif saved.slot and saved.slot ~= option.slot then
            local owned = B.state.managed[saved.slot]
            if B.Table(owned) and owned.classSpell == option.base and owned.name == saved.entry.name then return "used" end
        end
        if saved then
            option.entry, option.id = saved.entry, id
            return
        end
        local entry, index = existing(option, book)
        if entry then
            option.entry, option.id, option.adopt = entry, index, true
            return
        end
    end
    -- Deleted through this addon's cleanup: an explicit confirmation may create a new, separately named macro.
    if not automatic and B.Table(saved) and B.Table(saved.entry) and B.Text(saved.entry.name)
        and not book.names[saved.entry.name:lower()] and M.Held(saved.entry.name) then saved = nil end
    local other = automatic and receipt(variant, not option.click)
    if automatic and (olderReceipt(variant, false) or olderReceipt(variant, true)) then return "used" end
    if other and (not B.Table(other) or other.slot) then return "used" end
    if saved then
        local id = verified(saved, book, variant, option.click)
        if id then
            if not sameText(saved, option.body) then return "edited" end
            if saved.slot and saved.slot ~= option.slot then
                -- An emptied slot no longer holds the macro.
                local held = B.Read(saved.slot)
                if not held or held.kind ~= "empty" then return "used" end
            end
            option.entry, option.id = saved.entry, id
            return
        end
        if automatic or not missingShortcut(option,book,saved,variant) then return "edited" end
        option.recreate = NRF.RotationStore.Clone(saved)
    end
    -- Matching cast lines prevent copies. They never establish ownership.
    local cast = option.body:match("\n(.+)"):gsub("%s+",""):lower()
    for _, entry in ipairs(book.entries) do
        for line in (B.keypadRun and "" or entry.body):gmatch("[^\r\n]+") do
            if line:gsub("%s+",""):lower() == cast then return "present" end
        end
    end
    if #book.entries >= book.max then return "full" end
    if M.createDenied or type(CreateMacro) ~= "function" then return "classCreate" end
    for serial=1,99 do
        local name = prefix(variant, option.click)..serial
        if not book.names[name:lower()] and not M.HeldOther(name, option.body)
            and (not option.recreate or (name~=saved.entry.name and unboundMacro(name))) then
            option.entry = {name=name, icon=134400, body=option.body}
            return
        end
    end
    return "duplicate"
end

local macroPlan = {changes={{after={kind="macro"}}}}
function B.ClassProposal(index, slot, automatic, previewKey)
    if automatic and not (B.state.confirmed and B.state.auto and B.state.classAuto) then return end
    local choices, problem = B.ClassChoices(previewKey)
    local option = choices[index]
    if problem then return {reason=problem} end
    if not option then return end
    if automatic and not B.ClassVariants()[index].auto then return end
    local place
    if previewKey and not automatic then
        -- Preview only. PrepareClass always resolves the actual confirmed layout again.
        place = {key=previewKey,slot=slot}
    else
        for _, available in ipairs(B.ClassSlots(automatic, option)) do
            if not slot or slot == available.slot then place = available break end
        end
    end
    if not place then option.reason = option.reason or "classSpace" return option end
    option.slot, option.key = place.slot, place.key
    if place.before then option.before = NRF.RotationStore.Clone(place.before) end
    if T.clickIndex[place.key] then
        option.click, option.body = true, clickBody(option)
        option.link = B.Layout().links[place.key]
    end
    if option.reason then return option end
    if not B.Supported(macroPlan) then option.reason = "classPlace" return option end
    local book, reason = M.Library()
    if not book then option.reason = reason return option end
    if M.CharacterTab() then option.selection = M.Selection(book) end
    local ready, blocked = M.Ready(book, option.selection)
    if not ready then option.reason = blocked return option end
    for _, id in pairs(book.names) do
        if id < 0 and not B.keypadRun then option.reason = "duplicate" return option end
    end
    option.reason = chooseEntry(option, book, automatic)
    if option.entry then option.book = book end
    return option
end

-- Replacements for the spells of a keypad plan, before anything is placed. Without a free macro slot
-- the normal spell stays. Confirm places the spells first and then puts each macro in their place.
function B.ClassPlan(plan)
    plan.classes = {}
    if not B.ClassVariants() or not B.Supported(macroPlan) then return end
    local choices = B.ClassChoices()
    if not next(choices) then return end
    local items, known = {}, {}
    for _, item in ipairs(plan.items) do
        if item.slot then items[#items+1], known[item.slot] = item, true end
    end
    -- Buffs from an earlier confirmation are no longer part of the plan itself.
    for i=#T.clickKeys,1,-1 do
        for slot, owned in pairs(B.state.managed) do
            if B.Table(owned) and owned.buffLink and owned.key == T.clickKeys[i] and owned.kind == "spell"
                and not known[slot] and B.Same(B.Read(slot), owned) then
                items[#items+1] = {key=owned.key, slot=slot, purpose="buff", before=owned, after=owned, kept=true}
            end
        end
    end
    local offers = {}
    for _, item in ipairs(items) do
        local action = item.after
        if action and action.kind == "spell" and not item.formPage and not item.reason
            and B.ReplacePlace(item.slot, item.key, action.buffLink) then
            for i in ipairs(B.ClassVariants()) do
                local option = choices[i]
                if option and option.use == "replace" and not option.reason and not option.slot
                    and (not B.ClassVariants()[i].asked or B.keypadAsked) and replaces(action, option) then
                    option.slot, option.key = item.slot, item.key
                    if T.clickIndex[item.key] then option.click, option.body = true, clickBody(option) end
                    offers[#offers+1] = {item=item, option=option}
                    break
                end
            end
        end
    end
    if #offers == 0 then return end
    local book, problem = M.Library()
    if book then
        local ready, blocked = M.Ready(book, M.CharacterTab() and M.Selection(book) or nil)
        if not ready then problem = blocked end
        for _, id in pairs(book.names) do if id < 0 and not B.keypadRun then problem = "duplicate" end end
    end
    -- Rotations, the heal macro and the leap key get their macro slots first.
    local room = book and book.max-#book.entries or 0
    local dps = plan.dps or B.DPSPlacement and B.DPSPlacement.Preview(true)
    for _, row in ipairs(dps and dps.actions or {}) do if row.create then room = room-1 end end
    if plan.macro and plan.macro.create then room = room-1 end
    if plan.shortcut and not plan.shortcut.id then room = room-1 end
    for _, offer in ipairs(offers) do
        local item, option = offer.item, offer.option
        local reason = problem or chooseEntry(option, book)
        if option.entry and not option.id then
            if room < 1 then reason, option.entry = "classRoom", nil else room = room-1 end
        elseif reason == "full" then reason = "classRoom" end
        if option.entry then
            item.macro = {index=option.index, slot=option.slot, key=option.key, spell=option.spell, body=option.body,
                name=option.entry.name, create=not option.id}
            plan.classes[#plan.classes+1] = item.macro
        else item.macroNote = reason end
        if item.kept then plan.items[#plan.items+1] = item end
    end
end

-- Keys of the grid (zentrale #80): a buff for one friend lies there as its macro, friend under the mouse, friendly target, then self.
-- Which spells that are is decided by kind and grid in ClassMacros.lua. Everything else, group buffs included, stays a plain spell.
local function gridKind(v)
    return v.use == "replace" and (v.kind == "BF" and v.grid ~= false or v.grid == true)
end

function B.GridMacro(entry, planned)
    if not B.keypadRun or not B.Supported(macroPlan) then return end
    local family, option = T.KeypadSpellFamily or function(id) return id end, nil
    local choices = B.ClassChoices()
    for i, variant in ipairs(B.ClassVariants() or {}) do
        local choice = choices[i]
        if choice and gridKind(variant) and not choice.reason
            and (family(entry.id) == family(variant.id) or choice.slotSpell == entry.id) then option = choice break end
    end
    if not option then return end
    local book, reason = M.Library()
    if not book then return nil, reason end
    local ready, blocked = M.Ready(book)
    if not ready then return nil, blocked end
    option.slot = entry.slot
    reason = chooseEntry(option, book)
    if not option.entry then return nil, reason == "full" and "classRoom" or reason end
    if not option.id and #book.entries+(planned or 0) >= book.max then return nil, "classRoom" end
    return {supply=entry.supply, slot=entry.slot, key=entry.key, kind="macro", name=option.entry.name, body=option.entry.body,
        spell=option.spell, classSpell=option.base, create=not option.id, instead=entry.instead, drops=entry.drops, adopt=entry.adopt,
        plain=entry}
end

-- Creates or takes over the macro right before it goes to its key. The record is the same as for the other class macros.
function B.ReadyGridMacro(entry)
    local fresh, reason = B.GridMacro(entry.plain)
    if not fresh or fresh.name ~= entry.name or fresh.body ~= entry.body then return false, reason or "stale" end
    local state, book = B.state, M.Library()
    if state.classMacros ~= nil and not B.Table(state.classMacros) then return false, "identity" end
    local variant
    for _, v in ipairs(B.ClassVariants()) do if v.id == entry.classSpell and gridKind(v) then variant = v end end
    local saved = {name=fresh.name, icon=134400, body=fresh.body}
    if fresh.create then
        local after, inserted = M.Create(book, saved)
        if not after then return false, inserted and "classUnplaced" or "classCreate" end
        book = after
    end
    local index = book.names[fresh.name:lower()]
    saved = index and book.entries[index-book.base]
    if not saved then return false, "stale" end
    state.classMacros = state.classMacros or {}
    local old = receipt(variant, false)
    state.classMacros[recordKey(variant, false)] = {entry=NRF.RotationStore.Clone(saved), owner=NRF.RotationStore.Clone(book.owner), slot=entry.slot,
        adopted=not fresh.create and not (B.Table(old) and B.Table(old.entry) and old.entry.name == saved.name and not old.adopted) or nil}
    -- A new macro can move the numbers of the others.
    for slot, owned in pairs(fresh.create and state.managed or {}) do if B.Table(owned) and owned.kind == "macro" then B.CheckSlot(slot) end end
    return true
end

-- A macro the player has edited since belongs to the player.
function B.GridMacroIntact(saved)
    local index, scope = B.MacroLookup(saved.name, true)
    if not index or scope ~= "character" then return false end
    local _, _, body = B.Call(GetMacroInfo, index)
    return B.Text(body) and B.RouteBody(body) == B.RouteBody(saved.body)
end

function B.PrepareClass(preview, automatic)
    local option = B.ClassProposal(preview.index, preview.slot, automatic)
    if not option or not option.entry or not M.Equal(option, preview) then return nil, "stale" end
    local created = not option.id
    if option.adopt then
        if B.state.classMacros ~= nil and not B.Table(B.state.classMacros) then return nil, "identity" end
        B.state.classMacros = B.state.classMacros or {}
        B.state.classMacros[recordKey(B.ClassVariants()[option.index], option.click)] =
            {entry=NRF.RotationStore.Clone(option.entry), owner=NRF.RotationStore.Clone(option.book.owner), adopted=true}
    end
    if created then
        if B.state.classMacros ~= nil and not B.Table(B.state.classMacros) then return nil, "identity" end
        local after, inserted = M.Create(option.book, option.entry, option.selection)
        if not after then return nil, inserted and "classUnplaced" or "classCreate" end
        local state = B.state
        if option.recreate and not M.Equal(receipt(B.ClassVariants()[option.index], false),option.recreate) then
            return nil,"classUnplaced"
        end
        state.classMacros = state.classMacros or {}
        state.classMacros[recordKey(B.ClassVariants()[option.index], option.click)] = {entry=option.entry, owner=after.owner}
        -- Creation may have sorted the library, fired events or invalidated the slot.
        option = B.ClassProposal(preview.index, preview.slot, automatic)
        if not option or not option.id or option.key ~= preview.key or option.spec ~= preview.spec
            or option.rank ~= preview.rank or not M.Equal(option.before, preview.before) or not M.Equal(option.link, preview.link) or not M.Equal(option.entry, preview.entry)
            or not M.Equal(option.book, after) then return nil, "classUnplaced" end
    end
    local action = {kind="macro", id=option.id, name=option.entry.name, category="extra",
        classSpell=option.base, key=option.key}
    if not B.ClassVariants()[option.index].plain then action.classKind = option.kind end
    local before = {kind="empty", key=option.key, extra=true}
    -- The replaced spell keeps its category, so the planner and undo still know the slot.
    if option.before then
        before = NRF.RotationStore.Clone(option.before)
        action.category, action.replace, action.buffLink = before.category, true, before.buffLink
    end
    return {slot=option.slot, key=option.key, before=before, after=action, automatic=automatic,
        index=option.index, spec=option.spec, rank=option.rank, link=option.link}, nil, created
end

function B.ClassStillAllowed(change)
    local state, slot = B.state, change.slot
    if change.after.replace then
        if not B.ReplacePlace(slot, change.key, change.after.buffLink) then return false end
    elseif not B.ClassPlace(slot, change.key) then return false end
    if change.automatic then
        local owned = state.managed[slot]
        if not (state.confirmed and state.auto and state.classAuto and owned and owned.extra
            and owned.kind == "empty" and owned.key == change.key) then return false end
    end
    local current = B.ClassChoices()[change.index]
    local click = T.clickIndex[change.key]
    if change.key == "SHIFT-7" and not change.after.replace then
        local target = B.ClassShortcut(change.key,T.Role())
        if click or not target or target.index ~= change.index or not current
            or current.body ~= "#showtooltip\n/cast [@cursor] "..current.spell then return false end
    end
    if click and not M.Equal(change.link, B.Layout().links[change.key]) then return false end
    local variant = current and B.ClassVariants()[change.index]
    local saved = variant and receipt(variant, click)
    return current and current.spec == change.spec and current.rank == change.rank
        and current.base == change.after.classSpell
        and change.after.classKind == (not variant.plain and variant.kind or nil) and B.Table(saved) and B.Table(saved.entry)
        and sameText(saved, click and clickBody(current) or current.body)
end

function B.ClassLocation(change)
    local action = change.after.classSpell and change.after or change.before
    if not action.classSpell then return end
    local variant, earlier = variantOf(action)
    local saved = variant and receipt(variant, T.clickIndex[change.key], earlier)
    if B.Table(saved) then saved.slot = change.after.classSpell and change.slot or nil end
end
end)
