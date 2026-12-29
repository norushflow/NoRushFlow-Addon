-- Zentrale #42 and #53: the countdown before logging out in the Forever look. The popup frames are shared by all dialogs, so
-- everything has to be Blizzard's again once it closes, and no other dialog may change.
local native, popups = dofile("tests/forever_native.lua"), dofile("tests/forever_popup.lua")
local unpack = unpack or table.unpack
local STATES = {"Normal", "Pushed", "Disabled", "Highlight"}
local function keys(t) local k = {} for key in pairs(t) do k[key] = true end return k end
local function state(d)
    local s = {d.BG.Top.alpha, d.BG.Bottom.alpha, d.Text.font, d.Text.size, d.width, d.height, #d.kids}
    for _, name in ipairs({"Button1", "Button2"}) do
        local b = d.ButtonContainer[name]
        for _, key in ipairs(STATES) do
            local t = b["Get" .. key .. "Texture"](b)
            for _, v in ipairs({t.texture, t.blend, t.slices and "sliced" or "plain", unpack(t.coords)}) do s[#s + 1] = v end
            for _, v in ipairs(t.color) do s[#s + 1] = v end
        end
        for _, key in ipairs({"normalFont", "highlightFont", "disabledFont"}) do s[#s + 1] = tostring(b[key]) end
        local c = b:GetFontString()
        for _, v in ipairs({c.font, c.size, c.color[1], c.color[2], c.color[3], b.width, b.height}) do s[#s + 1] = v end
    end
    for _, t in ipairs(d.BG.kids) do if t ~= d.BG.Top and t ~= d.BG.Bottom then assert(not t.shown, "our ground is still there") end end
    for i, v in ipairs(s) do s[i] = tostring(v) end
    return table.concat(s, "|")
end

for _, fight in ipairs({false, true}) do
    local w = native()
    local all = popups(w)
    local look = w.start().Style.look
    w.combat(fight)
    local clean = state(all[1])
    -- Another dialog first, then the countdown twice, then the dialog with the protected button in the same frame.
    w.popup(1, "DELETE_ITEM", "Delete?", "Yes", "No") assert(state(all[1]) == clean) all[1]:Hide()
    local count
    for _ = 1, 2 do
        local before, fields = keys(all[1]), keys(all[1].ButtonContainer.Button2)
        local clicked
        all[1].ButtonContainer.Button2.scripts.OnClick = function() clicked = true end
        fields.scripts = true
        local d, b, other = w.popup(1, "CAMP", "8 Seconds until logout", nil, "Cancel")
        for k in pairs(d) do assert(before[k], "written into the dialog: " .. tostring(k)) end
        assert(#d.kids == 3, "nothing new to measure for the size of the dialog")
        assert(d.BG.Top.alpha == 0 and d.BG.Bottom.alpha == 0 and d.width == 320 and d.height == 72)
        assert(d.Text.text == "8 Seconds until logout" and d.Text.font == "Blizzard" and d.Text.color[3] == 1)
        for _, key in ipairs(STATES) do
            local t = b["Get" .. key .. "Texture"](b)
            assert(t.texture:find("LookButton", 1, true) and t.slices and t.coords[2] == 1 and t.blend == "BLEND", key)
            assert(other["Get" .. key .. "Texture"](other).texture == key, "the other button stays")
        end
        local label = b:GetFontString()
        assert(label.text == "Cancel" and label.font:find("OpenSans", 1, true) and label.size == 12 and label.color[1] == look.gold[1])
        d.Text:SetText("7 Seconds until logout") assert(d.Text.text == "7 Seconds until logout")
        assert(not b.scripts.OnMouseDown and not b.scripts.OnEnter) b:Click() assert(clicked)
        count = count or #w.all
        assert(#w.all == count, "opening again adds nothing")
        d:Hide() assert(state(d) == clean, "back to Blizzard's look")
    end
    w.popup(1, "QUIT", "8 Seconds until exit", "Exit now", "Cancel") assert(state(all[1]) == clean, "the protected dialog stays")
    -- Reused without closing in between, and the countdown in the second frame while another dialog is open.
    all[1].shown = false w.popup(2, "CAMP", "5 Seconds until logout", nil, "Cancel") assert(all[2].BG.Top.alpha == 0 and state(all[1]) == clean)
    all[2].shown = false w.popup(2, "DELETE_ITEM", "Delete?", "Yes", "No") assert(state(all[2]) == clean)
end
-- A larger text of the client stays larger.
do
    local w = native()
    local all = popups(w)
    w.start()
    all[1].ButtonContainer.Button2:GetFontString().size = 18
    local _, b = w.popup(1, "CAMP", "8 Seconds until logout", nil, "Cancel")
    assert(b:GetFontString().size == 18)
end
-- "bisher" keeps Blizzard's dialog.
do
    local w = native({design = "classic"})
    local all = popups(w)
    w.start()
    local clean = state(all[1])
    w.popup(1, "CAMP", "8 Seconds until logout", nil, "Cancel")
    assert(state(all[1]) == clean)
end
print("test_forever_logout: ok")
