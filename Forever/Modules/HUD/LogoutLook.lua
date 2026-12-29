local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
-- The countdown before logging out in the Forever look (zentrale #42, #53): ground, edge and the Cancel button. Blizzard's popup
-- frames serve many dialogs, so the look comes with this one dialog and is taken back when it closes. The countdown, its text,
-- size, clicks and Escape stay Blizzard's. Only widget methods are used and nothing is written into the tables of the dialog.
-- "Exit Game" has a dialog of its own with a protected button ("Exit now"): it is left alone.
local Style = UI.Style
local look, EDGE = Style.look, Style.Color.mapEdge
local DIALOG = "CAMP"
local STATES = {Normal = {"gold", .55}, Pushed = {"gold", .95}, Disabled = {"dim", .22}, Highlight = {"gold", .60}}
local FONTS = {Normal = "gold", Highlight = "ink", Disabled = "dim"}
local fonts, grounds, saved = nil, {}, {}

-- Our regions belong to the background frame: the dialog measures its own regions for its size.
local function ground(dialog)
    local back, list = dialog.BG, {}
    local function add(layer, sub)
        local t = back:CreateTexture(nil, layer, nil, sub)
        list[#list + 1] = t
        return t
    end
    local fill = add("BACKGROUND", -6)
    fill:SetAllPoints(dialog)
    look.Gradient(fill, "VERTICAL", {.055, .059, .047, .87}, {.118, .11, .08, .84})
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line, flat = add("BORDER"), side == "TOP" or side == "BOTTOM"
        line:SetPoint(flat and side .. "LEFT" or "TOP" .. side, dialog)
        line:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side, dialog)
        if flat then line:SetHeight(1) else line:SetWidth(1) end
        line:SetColorTexture(unpack(EDGE))
    end
    local gold = add("BORDER")
    gold:SetPoint("TOPLEFT", dialog, "TOPLEFT", 1, -1)
    gold:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", 1, 1)
    gold:SetWidth(1)
    gold:SetColorTexture(.91, .8, .553, .33)
    return list
end

local function dressButton(button, keep)
    keep.button = button
    for state, tone in pairs(STATES) do
        local t = button["Get" .. state .. "Texture"](button)
        if t then
            keep.art[t] = {file = t:GetTexture(), blend = t:GetBlendMode(), coords = {t:GetTexCoord()}, color = {t:GetVertexColor()}}
            local color = look[tone[1]]
            t:SetTexture(look.MEDIA .. "LookButton.tga")
            t:SetTexCoord(0, 1, 0, 1)
            t:SetBlendMode("BLEND")
            if t.SetTextureSliceMargins then t:SetTextureSliceMargins(3, 3, 3, 3) end
            t:SetVertexColor(color[1], color[2], color[3], tone[2])
        end
    end
    -- The size is the one of the client, which follows its setting for larger text.
    local text = button:GetFontString()
    local _, size = text:GetFont()
    for state, tone in pairs(FONTS) do
        keep.fonts[state] = button["Get" .. state .. "FontObject"](button)
        Style.Face(fonts[state], size, look[tone], "")
        button["Set" .. state .. "FontObject"](button, fonts[state])
    end
end

local function restoreButton(keep)
    local button = keep.button
    for t, was in pairs(keep.art) do
        if t.ClearTextureSlice then t:ClearTextureSlice() end
        t:SetTexture(was.file)
        t:SetTexCoord(unpack(was.coords))
        t:SetBlendMode(was.blend)
        t:SetVertexColor(unpack(was.color))
    end
    for state, object in pairs(keep.fonts) do button["Set" .. state .. "FontObject"](button, object) end
end

local function undress(dialog)
    local keep = saved[dialog]
    if not keep then return end
    saved[dialog] = nil
    for region, alpha in pairs(keep.regions) do region:SetAlpha(alpha) end
    for _, region in ipairs(grounds[dialog]) do region:Hide() end
    restoreButton(keep)
end

local function dress(dialog)
    undress(dialog)
    local back, button = dialog.BG, dialog.ButtonContainer and dialog.ButtonContainer.Button2
    if dialog.which ~= DIALOG or not back or not back.Top or not back.Bottom or not button then return end
    local keep = {regions = {}, art = {}, fonts = {}}
    saved[dialog] = keep
    grounds[dialog] = grounds[dialog] or ground(dialog)
    for _, region in ipairs(grounds[dialog]) do region:Show() end
    for _, region in ipairs({back.Top, back.Bottom}) do
        keep.regions[region] = region:GetAlpha()
        region:SetAlpha(0)
    end
    dressButton(button, keep)
end

function UI.StartLogoutLook()
    if fonts or not look or not CreateFont then return end
    fonts = {}
    for state in pairs(FONTS) do
        fonts[state] = CreateFont("NoRushFlowLookLogout" .. state)
        if fonts[state].SetShadowColor then
            fonts[state]:SetShadowColor(.06, .055, .03, 1)
            fonts[state]:SetShadowOffset(1, -1)
        end
    end
    for i = 1, 4 do
        UI.Foreign(_G["StaticPopup" .. i], function(dialog)
            dialog:HookScript("OnShow", function(frame) UI.Foreign(frame, dress) end)
            dialog:HookScript("OnHide", function(frame) UI.Foreign(frame, undress) end)
        end)
    end
end
end)
