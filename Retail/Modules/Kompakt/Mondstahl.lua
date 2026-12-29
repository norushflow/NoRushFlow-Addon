local _, Project = ...
-- The Retail presentation adapter lives in this addon only. The shared style
-- library is also used by the standalone editor and by Forever.
if Project.client ~= "Retail" then return end
local M = {}
Project.Mondstahl = M
local unpack = unpack or table.unpack

local function copy(c, a)
    return {c[1], c[2], c[3], a or c[4]}
end

-- The values live in Shared/Design.lua, one source for both clients.
local T = Project.Design.Roles()

-- Return detached values even for aliases (the API is used by other addons).
function M.Colors()
    local result = {}
    for k, c in pairs(T) do result[k] = copy(c) end
    return result
end

local function write(target, key, c)
    local prev = rawget(target, key)
    if type(prev) == "table" then
        prev[1], prev[2], prev[3], prev[4] = unpack(c)
    else
        target[key] = copy(c)
    end
end

local function fill(frame, layer, level, c)
    local t = frame:CreateTexture(nil, layer, nil, level)
    t:SetColorTexture(unpack(c))
    return t
end

local function shade(edges, c)
    for _, edge in ipairs(edges or {}) do edge:SetColorTexture(unpack(c)) end
end

-- Preserve window, drag, close and layout code, including Blizzard's hit areas.
-- No permanent accent line. Keep the classic header height used by Close().
local function windows(style, base)
    function style.Window(frame, height)
        if frame.auroraWindow then return frame end
        height = height or 38
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        frame.auroraWindow, frame.auroraHeader = true, height
        fill(frame, "BACKGROUND", -7, T.night):SetAllPoints(frame)
        if height > 8 then
            local title = fill(frame, "BACKGROUND", -5, T.header)
            title:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
            title:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
            title:SetHeight(height - 1)
            local divider = style.Divider(frame, T.rimSoft)
            divider:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -height)
            divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -height)
        end
        frame.auroraBorder = base.Border(frame, T.rim)
        return frame
    end
end

-- Use the project's normal template handling and native pressed/disabled
-- states. The visible underline is independent of hue and survives mouse-out.
local function controls(style, base)
    local button, selectButton = style.Button, style.Select
    local prepared = setmetatable({}, {__mode = "k"})
    local function state(texture, c)
        if not texture or type(texture) == "function" then return end
        if texture.SetVertexColor then texture:SetVertexColor(1, 1, 1, 1) end
        if texture.SetColorTexture then texture:SetColorTexture(unpack(c)) end
    end
    local function paint(b)
        local selected = b.auroraSelected
        local over = prepared[b] == "hover" and (not b.IsEnabled or b:IsEnabled())
        state(b:GetNormalTexture(), selected and T.active or over and T.hover or T.button)
        shade(b.auroraRim, (selected or over) and T.focus or T.rim)
    end
    local function enter(b) prepared[b] = "hover"; paint(b) end
    local function leave(b) prepared[b] = true; paint(b) end
    function style.Button(b)
        if not prepared[b] then
            button(b)
            prepared[b] = true
            if b.auroraSheen then b.auroraSheen:Hide() end
            state(b:GetPushedTexture(), T.active)
            state(b:GetDisabledTexture(), T.inset)
            local high = b:GetHighlightTexture()
            if high and type(high) ~= "function" then
                -- Locked highlights also serve focus without a mouse.
                state(high, T.highlight)
                if high.SetBlendMode then high:SetBlendMode("BLEND") end
            end
            if b.HookScript then
                b:HookScript("OnEnter", enter)
                b:HookScript("OnLeave", leave)
                b:HookScript("OnHide", leave)
            end
        end
        paint(b)
        return b
    end
    function style.Select(b, selected)
        selectButton(b, selected)
        if b.auroraSelectMarker then state(b.auroraSelectMarker, T.focus) end
        if prepared[b] then
            if b.auroraSelectFill then b.auroraSelectFill:Hide() end
            paint(b)
        end
    end
    -- Use the native check button's two state textures. No change to
    -- checked state, input handling or the shared/Forever template.
    local baseCheck = style.Check
    function style.Check(b)
        baseCheck(b)
        if b.auroraBox and b.auroraBox.SetColorTexture then b.auroraBox:SetColorTexture(unpack(T.button)) end
        for method, color in pairs({GetCheckedTexture=T.ink, GetDisabledCheckedTexture=T.disabled}) do
            local mark = b[method] and b[method](b)
            if type(mark) == "table" and mark.SetTexture then
                mark:SetTexture("Interface\\AddOns\\NoRushFlow\\Retail\\Media\\Glyph-check.tga")
                mark:SetTexCoord(0, 1, 0, 1)
                mark:SetVertexColor(unpack(color))
                mark:SetSize(18, 18)
                mark:ClearAllPoints()
                mark:SetPoint("CENTER", b, "CENTER", 0, 0)
            end
        end
        return b
    end
    local boxes = setmetatable({}, {__mode = "k"})
    function style.EditBox(box)
        if boxes[box] then return box end
        boxes[box] = true
        for _, key in ipairs({"Left", "Middle", "Right"}) do
            local piece = box[key]
            if type(piece) == "table" and piece.SetAlpha then piece:SetAlpha(0) end
        end
        base.Font(box, "body", "", T.ink)
        fill(box, "BACKGROUND", -6, T.inset):SetAllPoints(box)
        local edges = base.Border(box, T.rim, "BORDER", 1)
        if box.HookScript then
            box:HookScript("OnEditFocusGained", function() shade(edges, T.focus) end)
            box:HookScript("OnEditFocusLost", function() shade(edges, T.rim) end)
        end
        return box
    end
end

-- Let the native status bar handle all (including protected) health values.
-- Only public palette colours enter the following calculation. Fix the linear
-- luminance of the *filled* body at .124; the original class colour remains
-- visible in a narrow, fixed identity mark, including on an empty health bar.
local function linear(c)
    if c <= .04045 then return c / 12.92 end
    return ((c + .055) / 1.055) ^ 2.4
end
function M.HealthTint(r, g, b)
    r, g, b = linear(r), linear(g), linear(b)
    local y = .2126*r + .7152*g + .0722*b
    local scale = .124 / (.165 + y)
    local function channel(value)
        local c = .124 + (value - y) * scale
        return c <= .0031308 and 12.92*c or 1.055*c^(1/2.4) - .055
    end
    return channel(r), channel(g), channel(b)
end

function M.Attach(base)
    local style = Project.AuroraMenu(base)
    if style.mondstahl then return end
    -- Keep references held by the existing controls valid. Both styles are
    -- ready before their first consumers, including when the HUD is disabled.
    for k, c in pairs(T) do write(style.Palette, k, c) end
    local colors = {
        background = T.night, header = T.header, inset = T.inset, border = T.rim, bronze = T.rim,
        text = T.ink, muted = T.muted, gold = T.ink, disabled = T.disabled,
        button = T.button, pushed = T.active, highlight = T.highlight, selected = T.focus,
        success = T.success, danger = T.danger, warning = T.warning, info = T.info,
        mint = T.focus, amber = T.ink, ember = T.muted, strip = T.plate,
    }
    for k, c in pairs(colors) do
        write(base.Color, k, c)
        style.Color[k] = copy(c) -- split fields which used to alias (e.g. header and button)
    end
    windows(style, base)
    controls(style, base)
    style.mondstahl = true
end

Project.Register("Retail", "NRF", function(_, ns)
    M.Attach(ns.Style)
    -- Every menu window asks AuroraMenu for its style and gets the Forever look from here (Look.lua).
    local look = Project.RetailLook and Project.RetailLook(ns.Style)
    if look then ns.Style.menu = look.menu end
end)
