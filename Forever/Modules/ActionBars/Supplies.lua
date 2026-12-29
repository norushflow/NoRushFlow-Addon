-- The two conjuring spells of the mage at the left end of bar 4. What they conjure belongs to the consumables bar alone
-- (zentrale #52). With the full rows bar 4 belongs to the player: nothing new goes there (zentrale #80). Only empty slots are used, only own, unchanged ones follow a higher rank.
local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B, Store = NRF.Bars, NRF.RotationStore
local K = B.Keypad
local S = K.Supplies
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local raw, same = K.slots.raw, K.slots.same

-- Spells per rank, ascending (SpellEffect, Forever 1.60.1.71542).
local food = {587, 597, 990, 6129, 10144, 10145, 28612}
local water = {5504, 5505, 5506, 6127, 10138, 10139, 10140}
local places = {{name="food", ranks=food, button=1}, {name="water", ranks=water, button=2}}
local bar, buttons, offset = "MultiBarRight", "MultiBarRightButton", 24

local receipts, reserved = S.Receipts, S.Reserved

-- The highest learned rank.
local function best(place, learned)
    for i=#place.ranks,1,-1 do
        local id = place.ranks[i]
        if B.Table(learned[id]) and learned[id].id == id then return {kind="spell", id=id, name=learned[id].name} end
    end
end

local function onBar(i)
    local button, frame = _G[buttons..i], _G[bar]
    if not B.Table(button) or not B.Table(frame) or B.Call(frame.IsShown, frame) ~= true
        or button.action ~= offset+i then return end
    return button.action
end

local function plan(p, list)
    if Store.Class() ~= "MAGE" then return end
    local _, learned = NRF.GetRotationSpells(true)
    local used = {}
    for _, entry in ipairs(list) do if entry.slot then used[entry.slot] = true end end
    local function free(slot) return slot and not used[slot] and not reserved(p, slot) end
    for _, place in ipairs(places) do
        local want, saved = best(place, learned), receipts()[place.name]
        local slot
        if want and B.Table(saved) and free(saved.slot) and S.Owns(place.name, saved.slot, raw(saved.slot)) then
            slot = saved.slot
        elseif want and not (K.Grid and K.Grid.On(p.mode)) and (p.mode == "full" or not saved) then -- Taken away by the player: only the next explicit use asks again.
            local first, empty = onBar(place.button), nil
            for i=1,12 do -- Already on the bar, also from the player's own hand: that place stays.
                local candidate = onBar(i)
                if free(candidate) and same(raw(candidate), want) then slot = candidate break end
            end
            if not slot and free(first) and raw(first) and raw(first).kind == "empty" then slot = first end
            if not slot and p.mode == "full" then
                for i=3,10 do -- The usual place is taken.
                    local candidate = onBar(i)
                    if free(candidate) and raw(candidate) and raw(candidate).kind == "empty" then empty = candidate break end
                end
                slot = empty
                if not slot and first then
                    list[#list+1] = {key=tr("Leiste 4 · Platz ", "Bar 4 · slot ")..place.button,
                        note=want.name.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
                end
            end
        end
        if want and not slot and p.mode == "full" and K.Grid and K.Grid.On(p.mode) then
            local there -- Named like every other spell without a key, unless the player has it on the bar.
            for i=1,12 do local candidate = onBar(i) there = there or candidate and same(raw(candidate), want) end
            if not there then list[#list+1] = {key=tr("Ohne feste Taste", "No fixed key"), note=want.name} end
        end
        if slot then
            used[slot] = true
            list[#list+1] = {supply=place.name, slot=slot, key=tr("Leiste 4 · Platz ", "Bar 4 · slot ")..slot-offset,
                kind=want.kind, id=want.id, name=want.name}
        end
    end
end
table.insert(S.rules, 1, {plan=plan})
end)
