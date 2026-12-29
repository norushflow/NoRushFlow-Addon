-- Blizzard's popup dialogs as the client builds them (GameDialog.xml of wow-ui-source, branch forever): four frames for all dialogs.
-- Used by test_forever_logout.lua and for the picture comparison. Computed, not seen in the game.
return function(w)
    local env, popups = w.env, {}
    local function art(t, file, color)
        t.sample, t.coords, t.blend = color, {0, 0, 0, .71875, 1, 0, 1, .71875}, "BLEND"
        function t:SetTexture(f) self.texture = f end
        function t:GetTexture() return self.texture end
        function t:SetTexCoord(...) self.coords = {...} end
        function t:GetTexCoord() return (unpack or table.unpack)(self.coords) end
        function t:SetBlendMode(m) self.blend = m end
        function t:GetBlendMode() return self.blend end
        function t:GetVertexColor() local c = self.color or {1, 1, 1, 1} return c[1], c[2], c[3], c[4] end
        function t:SetVertexColor(r, g, b, a) self.color = {r, g, b, a or 1} end
        function t:SetTextureSliceMargins(...) self.slices = {...} end
        function t:ClearTextureSlice() self.slices = nil end
        t:SetTexture(file) t:SetVertexColor(1, 1, 1, 1)
        return t
    end
    local objects = {}
    for state, color in pairs({Normal = {1, .82, 0, 1}, Highlight = {1, 1, 1, 1}, Disabled = {.5, .5, .5, 1}}) do
        objects[state] = w.widget("Font")
        objects[state].font, objects[state].size, objects[state].color = "Blizzard", 12, color
    end
    for i = 1, 4 do
        local d = w.widget("Frame", w.screen, nil, "StaticPopup" .. i)
        d:SetSize(320, 72) d:SetPoint("TOP", 0, -135 - (i - 1) * 80)
        d.BG = w.widget("Frame", d) d.BG:SetAllPoints(d) d.BG:SetFrameLevel(d:GetFrameLevel())
        d.BG.Bottom = art(d.BG:CreateTexture(nil, "BACKGROUND", nil, -7), "Bottom", {0, 0, 0, .85})
        d.BG.Bottom:SetPoint("TOPLEFT", 7, -7) d.BG.Bottom:SetPoint("BOTTOMRIGHT", -7, 7)
        d.BG.Top = art(d.BG:CreateTexture(nil, "BACKGROUND", nil, -4), "Top", {.36, .25, .15, .35}) d.BG.Top:SetAllPoints()
        d.Text = d:CreateFontString() d.Text:SetPoint("TOP", 0, -16) d.Text.color = {1, 1, 1, 1}
        d.ButtonContainer = w.widget("Frame", d) d.ButtonContainer:SetSize(270, 21) d.ButtonContainer:SetPoint("BOTTOM", 0, 16)
        for n = 1, 2 do
            local b = w.widget("Button", d.ButtonContainer)
            b:SetSize(128, 21)
            for _, state in ipairs({"Normal", "Pushed", "Disabled", "Highlight"}) do
                b["Set" .. state .. "Texture"](b, state)
                art(b["Get" .. state .. "Texture"](b), state, {.45, .02, .02, 1})
                if state ~= "Pushed" then
                    b["Set" .. state .. "FontObject"](b, objects[state])
                    b["Get" .. state .. "FontObject"] = function(self) return self[state:lower() .. "Font"] end
                end
            end
            b:GetHighlightTexture():SetBlendMode("ADD")
            d.ButtonContainer["Button" .. n] = b
        end
        d:Hide()
        popups[i] = d
    end
    -- which, text, first button or nil, second button
    function w.popup(i, which, text, one, two)
        local d = popups[i]
        local a, b = d.ButtonContainer.Button1, d.ButtonContainer.Button2
        d.which = which
        d.Text:SetText(text)
        a:SetText(one or "") b:SetText(two or "")
        a:SetShown(one ~= nil) b:SetShown(two ~= nil)
        a:ClearAllPoints() b:ClearAllPoints()
        a:SetPoint("LEFT") b:SetPoint(one and "RIGHT" or "CENTER")
        d:Show()
        return d, b, a
    end
    return popups
end
