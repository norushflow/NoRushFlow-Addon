local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
local rejected

-- A distinct character namespace, never a rotation launcher. Missing or unreadable names block creation.
local function library()
    local base = B.MacroBase()
    local max = Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_CHARACTER_MACROS
    if not B.Number(max) then max = MAX_CHARACTER_MACROS end
    local account, count = B.Call(GetNumMacros)
    if not base or not B.Number(max) or not B.Number(account) or not B.Number(count)
        or account < 0 or account > base or count < 0 or count > max or max > 500 or base > 500 then return end
    local names = {}
    for i=1,account+count do
        local index = i <= account and i or base+i-account
        local name = B.MacroName(index)
        if not name then return end
        local key = name:lower()
        names[key] = (i <= account or names[key]) and -1 or index
    end
    return names, count < max
end

local function verified(index, name, body)
    if not B.Number(index) or index < 1 then return false end
    local actual, _, text = B.Call(GetMacroInfo, index)
    return actual == name and B.Text(text) and B.RouteBody(text) == body
end

function T.VerifyHeal(action)
    local config = B.state.tartarus
    local name = action.name
    if not B.Table(config) or not B.Table(config.heals) or not B.Text(name)
        or not name:match("^NRFHeal[1-9]%d?$") or config.heals[name] ~= action.healBody then return false end
    local names = library()
    return names and names[name:lower()] == action.id and verified(action.id, name, action.healBody)
end

-- Restoration (264) learns Healing Wave in Healing Surge's spellbook slot.
-- Both the heal draft and the direct heal on 3 need the same active spell.
-- A linked action button or a translated spell name is not proof of learning.
function T.RestorationHeal(spell)
    local id = spell.override or spell.id
    if id ~= 77472 and id ~= 8004 then return end
    local level = B.Call(UnitLevel, "player")
    if not B.Number(level) or level < 1 then return end
    if id == 77472 and (NRF.RotationStore.Class() ~= "SHAMAN" or NRF.RotationStore.Spec() ~= 264
        or level < 10) then return end
    if not spell.override then
        if B.CanMacroSpell(spell) then return spell end
        return
    end
    if spell.id ~= 8004 or id ~= 77472 then return end
    local api, book = C_Spell, C_SpellBook
    if not api or not book or not B.Text(spell.name) or B.SpellName(id) ~= spell.name
        or B.Call(api.IsSpellPassive, id) ~= false
        or B.Call(api.GetOverrideSpell, spell.id, 0, true) ~= id then return end
    local required = B.Call(api.GetSpellLevelLearned, id)
    if spell.name:find("[%c%[%];/|]") or (required ~= nil and (not B.Number(required) or required > level))
        or B.Call(api.GetOverrideSpell, id, 0, true) ~= id then return end
    -- Some spellbooks report knowledge on the base. The active item plus
    -- GetOverrideSpell(base, current spec, onlyKnown) must still agree.
    local learned = B.Call(book.IsSpellKnown, id)
    if learned ~= true and not (learned == false and B.Call(book.IsSpellKnown, spell.id) == true) then return end
    return {kind="spell", id=id, name=spell.name, category=spell.category}
end

function T.HealProposal(spell)
    local name = spell.name
    if not B.Text(name) or name:find("[%c%[%];/|]") or spell.override then return end
    local body = "#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..name
    if #body > 255 then return end
    local proposal = {kind="macro", healBody=body, spell=name, category="heal"}
    local owned = B.Layout().heals
    local names, room = library()
    if names and type(GetMacroInfo) == "function" and type(PickupMacro) == "function" then
        local free
        for i=1,99 do
            local key = "NRFHeal"..i
            local index = names[key:lower()]
            if not index then
                if not free and not (NRF.MacroTools and NRF.MacroTools.HeldOther(key, body)) then free = key end
            elseif verified(index, key, body) then
                proposal.name = key
                -- The keypad takes over its own macro again when only the note about it is gone.
                if B.keypadRun and B.Keypad.busy and (not B.Table(owned) or owned[key] ~= body) then
                    local layout = B.Layout()
                    if not B.Table(layout.heals) then layout.heals = {} end
                    layout.heals[key], owned = body, layout.heals
                end
                if B.keypadRun or B.Table(owned) and owned[key] == body then proposal.id = index
                else proposal.manual = true end
                return proposal
            end
        end
        if room and free and not rejected and type(CreateMacro) == "function" then
            proposal.name, proposal.create = free, true
            return proposal
        end
    end
    proposal.manual = true
    return proposal
end

-- Only reached from the explicit "Confirm + macro" click, after rebuilding and comparing the preview.
function T.CreateHeal(proposal)
    if rejected or B.Blocked() or not B.CursorFree() or not proposal.create
        or not proposal.name:match("^NRFHeal[1-9]%d?$") then return false end
    local names, room = library()
    if not room or names[proposal.name:lower()] then return false end
    local index = B.Call(CreateMacro, proposal.name, 134400, proposal.healBody, true)
    names = library()
    if not names or names[proposal.name:lower()] ~= index
        or not verified(index, proposal.name, proposal.healBody) then
        rejected = true
        return false
    end
    local config = B.Layout()
    if not B.Table(config.heals) then config.heals = {} end
    config.heals[proposal.name] = proposal.healBody
    proposal.id, proposal.create = index, nil
    return true
end

-- Inserting a macro may renumber the character library. Only follow the exact verified launchers.
function T.RecheckLaunchers(plan)
    for _, item in ipairs(plan.items) do
        if item.launcherBody then
            local live, record = B.Rotation(plan.spec, nil, item.after.preset)
            if not live or live.name ~= item.after.name or record.body ~= item.launcherBody then return false end
            if item.before.kind == "macro" and item.before.id ~= live.id then
                if not B.Same(B.Read(item.slot), live) or B.state.managed[item.slot] ~= item.before then return false end
                item.before.id = live.id
            end
            item.after.id = live.id
        end
    end
    return true
end
end)
