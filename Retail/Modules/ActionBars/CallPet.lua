-- Hunter: Call Pet 1 on the top button of bar 4 (28.12.2026, zentrale #80). The only exception to "bar 4 belongs to the player":
-- only with the click on "Automatic", only on an empty slot. Taken away by hand it stays away until the next click.
local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local K = B.Keypad
local S = K.Supplies
local CALL, NAME = 883, "callPet"
local function height(button) return B.Table(button) and B.Call(button.GetTop, button) end

table.insert(S.rules, {plan=function(p, list)
    if p.mode ~= "full" or NRF.RotationStore.Class() ~= "HUNTER" or not K.Grid.On(p.mode) then return end
    local bar, first, last = _G.MultiBarRight, _G.MultiBarRightButton1, _G.MultiBarRightButton12
    local top, bottom = height(first), height(last)
    if not B.Table(bar) or B.Call(bar.IsShown, bar) ~= true or not B.Number(top) or not B.Number(bottom) or bottom > top
        or first.action ~= 25 or S.Reserved(p, 25) then return end
    local spell, content = K.Grid.Learned(CALL), K.slots.raw(25)
    if spell and content and (content.kind == "empty" or K.slots.same(content, spell)) then
        list[#list+1] = {supply=NAME, slot=25, key=B.Clear.Slot(25), kind="spell", id=spell.id, override=spell.override, name=spell.name, adopt=true}
    end
end})
end)
