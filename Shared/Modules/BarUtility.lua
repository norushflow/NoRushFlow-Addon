-- Situational spells the 16 keypad keys have no room for: control, group cooldowns, dispels, defensives (zentrale #52).
-- They go to free slots of the visible bars 1 to 3, slots with a key of the player first. Nothing is ever displaced, no key is
-- bound here, and what finds no slot is named in the list instead of being left out silently.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, M, Store = NRF.Bars, NRF.MacroTools, NRF.RotationStore
local T, K = B.Tartarus, B.Keypad
local S = K.Supplies
local U = {}
K.Utility = U
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local raw, same = K.slots.raw, K.slots.same

-- frame, buttons, binding, slot offset, first and last button. The first seven belong to the keypad rows. The bar of
-- F and G is left out, its free slots are the click row for buffs. Bar 4 belongs to the player.
local bars = {
    {"MultiBarBottomRight", "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON", 48, 8, 12, 3},
    {"MultiBarBottomLeft", "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON", 60, 8, 12, 2},
    {"MainActionBar", "ActionButton", "ACTIONBUTTON", 0, 8, 12, 1},
}
local visible = {{"MainActionBar",0}, {"MultiBarBottomLeft",60}, {"MultiBarBottomRight",48}, {"MultiBarRight",24},
    {"MultiBarLeft",36}, {"MultiBar5",144}, {"MultiBar6",156}, {"MultiBar7",168}}
-- Forms and stealth switch the page of the main bar. A spell there would vanish with it.
local paged = {DRUID=true, ROGUE=true}
local order = {"util", "cd", "def", "heal", "stun", "control", "move", "direct", "late", "calm"}
local rotational = {cd=true, late=true}

local function family(id) return T.KeypadSpellFamily and T.KeypadSpellFamily(id) or id end

local function casts(body, names)
    for line in (B.Text(body) and body or ""):gmatch("[^\r\n]+") do
        local payload = line:match("^%s*/cast%a*%s+(.+)$") or line:match("^%s*/use%s+(.+)$")
        if payload then
            payload = payload:gsub("%b[]", ""):gsub("^%s*reset=[^%s]+%s*", "")
            for name in payload:gmatch("[^;,]+") do
                name = name:match("^%s*!?(.-)%s*$"):gsub("%s*%b()$", "")
                if name ~= "" then names[name] = true end
            end
        end
    end
end

-- What the steps of F and G cast, the same before and after their macro exists. A sequence that is on no key covers nothing.
local function covered(p)
    local ids, names, wanted = {}, {}, {}
    local function read(record)
        record = NRF.PendingDefault and NRF.PendingDefault(record) or record
        local assistant
        for _, step in ipairs(B.Table(record) and record.steps or {}) do
            if B.Table(step) then
                if step.assistant then assistant = true
                elseif B.Text(step.macro) then casts(step.macro, names)
                else
                    if B.Number(step.id) then ids[family(step.id)] = true end
                    if B.Text(step.name) then names[step.name] = true end
                end
            end
        end
        local api = C_AssistedCombat
        for _, id in ipairs(assistant and B.Call(api and api.IsAvailable) == true and B.Call(api.GetRotationSpells) or {}) do
            if B.Number(id) then ids[family(id)] = true end
        end
    end
    for _, offer in ipairs(p.plan.dps and p.plan.dps.actions or {}) do wanted[offer.key] = true read(offer.record) end
    local records = NRF.ReadDPSSequences and NRF.ReadDPSSequences()
    for _, key in ipairs({"F","G"}) do
        local link = p.view.tartarus.links[key]
        local now = not wanted[key] and B.Table(link) and raw(link.slot)
        if now and now.kind == "macro" then
            for _, record in ipairs(B.Table(records) and records or {}) do if record.key == now.name then read(record) end end
        end
    end
    return function(spell)
        return ids[family(spell.id)] or spell.override and ids[family(spell.override)] or names[spell.name] or false
    end
end

-- Every spell that lies on a visible slot once this plan is done, on the keypad, by hand or inside a macro.
-- base: without the pages of the druid forms, their spells are out of reach in every other form.
-- planned: only what the plan itself places. A copy left somewhere else is no reason to keep a role off its key.
local function present(p, list, base, only)
    local ids, names, planned = {}, {}, {}
    local book = M.Library()
    local function mark(entry, slot)
        if not entry or entry.kind == "empty" then return end
        local owned = slot and B.state.managed[slot]
        if entry.kind == "spell" then
            if B.Number(entry.id) then ids[family(entry.id)] = true end
            if B.Number(entry.override) then ids[family(entry.override)] = true end
            local name = entry.name or B.SpellName(entry.id)
            if name then names[name] = true end
        elseif entry.kind == "macro" and not (B.Text(entry.name) and NRF.RotationCompiler.IsAddonMacro(entry.name)) then
            if entry.sub == "spell" and B.Number(entry.id) then ids[family(entry.id)] = true end
            if entry.classSpell then ids[family(entry.classSpell)] = true end
            if B.Text(entry.spell) then names[entry.spell] = true end
            if B.Table(owned) and owned.name == entry.name and owned.classSpell then ids[family(owned.classSpell)] = true end
            local index = book and B.Text(entry.name) and book.names[entry.name:lower()]
            for _, item in ipairs(index and book.entries or {}) do
                if item.name == entry.name then casts(item.body, names) end
            end
        end
    end
    for _, item in ipairs(p.plan.items) do
        if item.slot and item.after and not (base and item.formPage) then planned[item.slot] = true mark(item.after) end
        if item.extra then mark({kind="macro", name=item.extra.name, spell=item.extra.spell}) end
    end
    for _, entry in ipairs(list) do if entry.slot then planned[entry.slot] = true mark(entry) end end
    local own = {}
    for name, saved in pairs(only and {} or S.Receipts()) do -- Two can name one slot after the player changed it: the one that fits counts.
        if (name:match("^util:") or name:match("^grid:")) and saved.slot and S.Owns(name, saved.slot, raw(saved.slot)) then own[saved.slot] = name end
    end
    local function scan(offset)
        for slot=offset+1,offset+12 do
            local content = not planned[slot] and not p.drop[slot] and raw(slot)
            -- The own copy is not a reason against itself.
            if content and not (own[slot] and S.Owns(own[slot], slot, content)) then mark(content, slot) end
        end
    end
    for _, def in ipairs(only and {} or visible) do
        local frame = _G[def[1]]
        if def[2] == 0 or B.Table(frame) and B.Call(frame.IsShown, frame) == true then scan(def[2]) end
    end
    if Store.Class() == "DRUID" and not base and not only then for _, page in ipairs({7,9}) do scan((page-1)*12) end end
    return function(spell)
        return ids[family(spell.id)] or spell.override and ids[family(spell.override)] or names[spell.name] or false
    end, function(spell) mark(spell) end
end

U.Present = present

-- Free slots, the ones with a key first: next to the Shift row, then next to the main row.
local function places(p, list)
    local with, without, taken = {}, {}, {}
    -- A slot the player emptied by hand is no free place for the next spell. Only the next explicit click fills it again.
    if p.mode ~= "full" then for _, saved in pairs(S.Receipts()) do if B.Table(saved) and saved.slot then taken[saved.slot] = true end end end
    for _, entry in ipairs(list) do if entry.slot then taken[entry.slot] = true end end
    local f = p.view.tartarus.links.F
    local clicks = B.Table(f) and math.floor((f.slot-1)/12)
    local grid = K.Grid and K.Grid.On(p.mode) -- The three rows belong to the key matrix, bar 4 to the player.
    if grid then return {} end
    local mounts = {[B.Call(GetBindingAction, "X", false) or ""]=true, [B.Call(GetBindingAction, "SHIFT-X", false) or ""]=true}
    for _, def in ipairs(bars) do
        local frame, offset = _G[def[1]], def[4]
        if offset == 0 and not B.Table(frame) then frame = _G.MainMenuBar end
        if offset/12 ~= clicks and not (offset == 0 and paged[Store.Class()]) and B.Table(frame)
            and B.Call(frame.IsShown, frame) == true then
            for i=def[5],def[6] do
                local button, command, slot = _G[def[2]..i], def[3]..i, offset+i
                local content = B.Table(button) and button.action == slot and not mounts[command] and not taken[slot]
                    and not S.Reserved(p, slot) and raw(slot)
                if content and content.kind == "empty" then
                    local key = B.Call(GetBindingKey, command)
                    if B.Text(key) and key ~= "" then with[#with+1] = {slot=slot, key=key}
                    else without[#without+1] = {slot=slot, key=tr("Leiste ", "Bar ")..def[7]..tr(" · Platz ", " · slot ")..i} end
                end
            end
        end
    end
    for _, place in ipairs(without) do with[#with+1] = place end
    return with
end

-- The spells that need a place, most important first.
function U.Wanted(p, list)
    local skills = T.skills[Store.Class()]
    local wanted = {}
    if not skills then return wanted end
    local learned, stance = B.Spellbook(), B.StanceSpells()
    local there, mark = present(p, list)
    local inSequence = covered(p)
    local categories = order
    if K.Grid and K.Grid.On(p.mode) then -- Buffs without a place in the matrix, like poisons, lose the click row.
        categories = {"util", "buff", "click"}
        for i=2,#order do categories[#categories+1] = order[i] end
    end
    for _, category in ipairs(categories) do
        for _, id in ipairs(category == "buff" and T.buffs or skills[category] or {}) do
            local spell = learned(id, category, true)
            if spell and not there(spell) and not B.OnStanceBar(spell.id, stance) then
                mark(spell)
                -- Covered by F or G: no new copy, one that is already there stays where it is.
                wanted[#wanted+1] = {name="util:"..family(id), spell=spell,
                    covered=rotational[category] and inSequence(spell) and true or nil}
            end
        end
    end
    return wanted
end

-- With the full rows every slot has its fixed role. A spell without a role never fills one of them, it is named in the list
-- (zentrale #77). Bar 4 belongs to the player: nothing new goes there, what is there stays (zentrale #80).
local function spare(slot) return K.Grid.Slot(slot) end

local function plan(p, list)
    local started = B.Table(B.state.keypad) and B.state.keypad.extras == true
    if p.mode ~= "full" and not started then return end
    local receipts, wanted = S.Receipts(), U.Wanted(p, list)
    local keep, open, none, given = {}, {}, {}, {}
    local lean = K.Grid and K.Grid.On(p.mode)
    local alive = lean and T.GridAlive(p.plan.spec, (B.Spellbook()))
    local stealth = lean and K.Grid.StealthHome and K.Grid.StealthHome(p) or function() end
    for _, entry in ipairs(list) do if entry.slot then given[entry.slot] = true end end
    for _, want in ipairs(wanted) do
        local saved = receipts[want.name]
        local slot = B.Table(saved) and saved.slot
        if slot and not (lean and p.mode == "full" and spare(slot)) and not given[slot] and not S.Reserved(p, slot) and S.Owns(want.name, slot, raw(slot)) then
            keep[want.name] = true
            list[#list+1] = {supply=want.name, slot=slot, key=saved.key, kind="spell", id=want.spell.id,
                override=want.spell.override, name=want.spell.name}
        elseif not want.covered and (p.mode == "full" or not saved or lean and given[slot]) then open[#open+1] = want end -- What the player took away stays away.
    end
    -- On a key now, or no longer learned: the own copy goes, the next spell without a place takes its slot.
    local left, gone = {}, {}
    for name, saved in pairs(receipts) do
        local retired = p.mode == "full" and (name == "drink" or name == "eat") -- The consumables bar has them (zentrale #52).
        if (retired or name:match("^util:") and not keep[name] and (#wanted > 0 or p.mode == "full" and p.grid or alive)
            and B.Table(saved) and saved.kind == "spell") and B.Table(saved)
            and not given[saved.slot] and not S.Reserved(p, saved.slot) and S.Owns(name, saved.slot, raw(saved.slot)) then
            local into = lean and gone or left
            if S.Open(saved) then -- Not on bar 4 of the player.
                into[#into+1] = {slot=saved.slot, key=saved.key, drops=name, instead=raw(saved.slot)}
            end
        end
    end
    table.sort(left, function(a, b) return a.slot < b.slot end)
    local free = left
    local count = #left
    for _, place in ipairs(places(p, list)) do free[#free+1] = place end
    -- Emptied first, its spell may get another place below.
    for _, old in ipairs(gone) do list[#list+1] = {supply=old.drops, slot=old.slot, key=old.key, kind="empty"} end
    for i, want in ipairs(open) do
        local place = free[i]
        if place then
            list[#list+1] = {supply=want.name, slot=place.slot, key=place.key, kind="spell", id=want.spell.id,
                override=want.spell.override, name=want.spell.name, instead=place.instead, drops=place.drops}
        elseif not stealth(want.spell) then none[#none+1] = want.spell.name end
    end
    for i=#open+1,count do
        list[#list+1] = {supply=left[i].drops, slot=left[i].slot, key=left[i].key, kind="empty"}
    end
    p.homeless = none
    if #none > 0 and p.mode == "full" then
        list[#list+1] = {key=lean and tr("Ohne feste Taste", "No fixed key") or tr("Kein freier Platz", "No free slot"), note=table.concat(none, "  ·  ")}
    end
end
S.rules[#S.rules+1] = {plan=plan}
end)
