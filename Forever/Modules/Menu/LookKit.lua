local _, Project = ...
if Project.client ~= "Forever" and Project.client ~= "Retail" then return end
-- The windows of the Forever look (zentrale #42): what the approved menu (LookPanel.lua) looks like, for every other window.
-- No plates and no frames: a dark ground with a gold line on its left, labels on it, a gold line under what is chosen.
-- Only drawing. Clicks, places and sizes stay with the modules. "bisher" never gets here.
local unpack = unpack or table.unpack
local Kit = {}
Project.ForeverLookKit = Kit

local MUTED, TEXT = {.773, .737, .663, 1}, {.898, .867, .796, 1}
local FOOT, RULE = {.902, .839, .698, .22}, {.902, .839, .698, .16}
local LINE = {.843, .725, .494, 1}
local GROUND = {{.055, .059, .047, .87}, {.118, .11, .08, .84}}
-- Open Sans runs narrower than the Inter these windows were measured with: one point more takes the same room.
local SIZES = {title = 20, heading = 16, body = 14, small = 12, button = 14, hud = 12, tooltip = 14}

local function region(value) return value and type(value) ~= "function" and value or nil end
local function clear(owner, ...)
    for _, method in ipairs({...}) do
        local texture = owner[method] and region(owner[method](owner))
        if texture then texture:SetAlpha(0) end
    end
end
local function caps(owner)
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = region(owner[key])
        if piece then piece:SetAlpha(0) end
    end
end
local function hook(frame, event, fn)
    if frame.HookScript then frame:HookScript(event, fn) end
end

-- Is there a dark ground behind this frame, or does it stand free in the game or on one of Blizzard's windows?
local function grounded(frame)
    for _ = 1, 8 do
        frame = frame and frame.GetParent and frame:GetParent()
        if not frame then return false end
        if rawget(frame, "lookWindow") then return true end
    end
    return false
end

function Kit.Dress(style)
    local look = style.look
    local menu = setmetatable({}, {__index = style})
    style.menu, menu.menu = menu, menu
    menu.Color = setmetatable({
        text = TEXT, gold = look.ink, amber = look.linen, muted = look.dim, disabled = {.60, .57, .49, 1},
        accent = look.gold, selected = look.gold, mint = look.gold, warning = look.warn, danger = look.urgent,
        border = RULE, bronze = look.edge, inset = {.043, .043, .035, .5}, highlight = {.95, .81, .53, .09},
        background = GROUND[2], header = RULE, button = look.field,
    }, {__index = style.Color})
    menu.Palette = Project.foreverPalette
    menu.Gradient = look.Gradient

    function menu.Font(target, role, flags, color)
        return style.Face(target, type(role) == "number" and role or SIZES[role] or SIZES.body, color, flags)
    end
    function menu.Text(parent, role, color, flags)
        local text = parent:CreateFontString(nil, "OVERLAY")
        local heading = role == "title" or role == "heading"
        -- An outline only for numbers on icons.
        menu.Font(text, role, type(role) == "number" and flags or "", color or (heading and look.ink or TEXT))
        text:SetShadowColor(.06, .055, .03, 1)
        text:SetShadowOffset(1, -1)
        return text
    end
    function menu.Divider(frame, color) return style.Divider(frame, color or RULE) end
    function menu.Border(frame, color, layer, sub) return style.Border(frame, color or look.edge, layer, sub) end

    function menu.Window(frame, height, opacity)
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        -- A window on top of another window hides what is below it.
        opacity = opacity or grounded(frame) and .98 or nil
        frame.lookWindow = true
        local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
        ground:SetAllPoints(frame)
        local from, to = GROUND[1], GROUND[2]
        if opacity then from, to = {from[1], from[2], from[3], opacity}, {to[1], to[2], to[3], opacity} end
        look.Gradient(ground, "VERTICAL", from, to)
        local side = frame:CreateTexture(nil, "BORDER")
        side:SetPoint("TOPLEFT")
        side:SetPoint("BOTTOMLEFT")
        side:SetWidth(1)
        side:SetColorTexture(.91, .8, .553, .33)
        if height and height > 0 then
            local rule = style.Divider(frame, RULE)
            rule:SetPoint("TOPLEFT", frame, "TOPLEFT", style.Spacing.panel, -height)
            rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -style.Spacing.panel, -height)
        end
        return frame
    end
    function menu.Inset(frame)
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
        ground:SetAllPoints(frame)
        ground:SetColorTexture(.043, .043, .035, .38)
        -- A list that opens over other things needs its own ground.
        if not grounded(frame) or (frame.GetFrameStrata and frame:GetFrameStrata() == "FULLSCREEN_DIALOG") then
            ground:SetColorTexture(.055, .059, .047, .97)
        end
        local foot = style.Divider(frame, RULE)
        foot:SetPoint("BOTTOMLEFT")
        foot:SetPoint("BOTTOMRIGHT")
        return frame
    end
    function menu.Panel(frame) return menu.Inset(frame) end

    -- Buttons are words. A fine line marks the room that reacts; under a choice it is gold, and gone where nothing is chosen.
    local fonts
    local function face(button, state)
        if not (CreateFont and button.SetNormalFontObject) then return end
        if not fonts then
            fonts = {}
            for key, color in pairs({Normal = TEXT, Chosen = look.ink, Other = MUTED, Highlight = look.gold, Disabled = menu.Color.disabled}) do
                local font = CreateFont("NoRushFlowLook" .. (style.lookName or "") .. key)
                menu.Font(font, "button", "", color)
                if font.SetShadowColor then
                    font:SetShadowColor(.06, .055, .03, 1)
                    font:SetShadowOffset(1, -1)
                end
                fonts[key] = font
            end
        end
        button:SetNormalFontObject(fonts[state])
        button:SetHighlightFontObject(fonts.Highlight)
        button:SetDisabledFontObject(fonts.Disabled)
        -- A new font object takes back the size a long label was shrunk to.
        if button.NRFFitLabel then button:NRFFitLabel() end
    end
    local plain = style.Button
    -- `foreign`: a button of the game. Its functions stay untouched, only its regions change.
    function menu.Button(button, foreign)
        if not foreign then
            plain(button)
            button.nrfBaseSize = nil
        end
        clear(button, "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture")
        caps(button)
        if not button.lookFoot then
            local foot = style.Divider(button, FOOT)
            foot:SetDrawLayer("ARTWORK", 1)
            foot:SetPoint("BOTTOMLEFT", 4, 1)
            foot:SetPoint("BOTTOMRIGHT", -4, 1)
            button.lookFoot = foot
            if not grounded(button) then
                local ground = button:CreateTexture(nil, "BACKGROUND", nil, -5)
                ground:SetAllPoints(button)
                ground:SetColorTexture(unpack(look.field))
                button.lookGround = ground
            end
        end
        face(button, "Normal")
        return button
    end
    function menu.Select(button, selected)
        selected = selected and true or false
        if selected and not button.lookLine then
            local line = button:CreateTexture(nil, "OVERLAY", nil, 2)
            line:SetColorTexture(unpack(LINE))
            line:SetHeight(1.5)
            line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 4, 1)
            line:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 1)
            button.lookLine, button.styleSelection = line, line
        end
        if button.lookLine then button.lookLine:SetShown(selected) end
        if button.lookFoot then face(button, selected and "Chosen" or "Other") end
    end

    function menu.Close(button)
        clear(button, "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture")
        if not button.lookCross then
            local cross = look.Shape(button, "Close", 16, look.linen)
            cross:SetPoint("CENTER")
            button.lookCross = cross
            hook(button, "OnEnter", function() cross:SetVertexColor(unpack(look.gold)) end)
            hook(button, "OnLeave", function() cross:SetVertexColor(unpack(look.linen)) end)
            hook(button, "OnHide", function() cross:SetVertexColor(unpack(look.linen)) end)
        end
        return button
    end

    -- The client still shows and hides the check mark; it is the gold diamond now.
    function menu.Check(button)
        local label = region(button.Text) or region(button.text)
        if label then menu.Font(label, "body", nil, TEXT) end
        clear(button, "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture")
        if not button.lookBox then
            local box = CreateFrame("Frame", nil, button)
            box:SetSize(14, 14)
            box:SetPoint("CENTER")
            box:EnableMouse(false)
            box:SetFrameLevel(button:GetFrameLevel())
            local edges = style.Border(box, look.edge, "BORDER")
            button.lookBox = box
            local function tint(color) return function() for _, edge in ipairs(edges) do edge:SetColorTexture(unpack(color)) end end end
            hook(button, "OnEnter", tint(look.gold))
            hook(button, "OnLeave", tint(look.edge))
        end
        for method, color in pairs({GetCheckedTexture = look.gold, GetDisabledCheckedTexture = menu.Color.disabled}) do
            local mark = button[method] and region(button[method](button))
            if mark then
                mark:SetTexture(look.MEDIA .. "LookDiamond.tga")
                if mark.SetTexCoord then mark:SetTexCoord(0, 1, 0, 1) end
                if mark.SetDesaturated then mark:SetDesaturated(false) end
                mark:SetVertexColor(unpack(color))
                mark:ClearAllPoints()
                mark:SetPoint("CENTER")
                mark:SetSize(10, 10)
            end
        end
        return button
    end

    function menu.EditBox(box)
        menu.Font(box, "body", "", look.ink)
        caps(box)
        if not box.lookFoot then
            local foot = style.Divider(box, look.edge)
            foot:SetPoint("BOTTOMLEFT", -4, 0)
            foot:SetPoint("BOTTOMRIGHT", 4, 0)
            box.lookFoot = foot
            hook(box, "OnEditFocusGained", function() foot:SetColorTexture(unpack(LINE)) end)
            hook(box, "OnEditFocusLost", function() foot:SetColorTexture(unpack(look.edge)) end)
        end
        return box
    end

    -- Slots like the ones of the action bars: a fine edge around the icon, gold while the mouse is on it.
    function menu.Icon(button)
        if button.lookSlot then return button end
        button.lookSlot = true
        local ground = button:CreateTexture(nil, "BACKGROUND", nil, -5)
        ground:SetAllPoints(button)
        ground:SetColorTexture(unpack(look.field))
        style.Border(button, look.edge, "OVERLAY", 2)
        if not button:GetHighlightTexture() then
            button:SetHighlightTexture(style.WHITE, "ADD")
            local light = button:GetHighlightTexture()
            if light then light:SetVertexColor(.95, .81, .53, .16) end
        end
        return button
    end
    local glyphs = {
        up = {{-5, -3, 0, 3}, {0, 3, 5, -3}}, down = {{-5, 3, 0, -3}, {0, -3, 5, 3}},
        remove = {{-4, 4, 4, -4}, {-4, -4, 4, 4}},
    }
    function menu.Glyph(button, kind)
        if not glyphs[kind] or not button.CreateLine then return end
        local lines, hover = {}, false
        button.auroraGlyph = lines -- the rotation editor leaves the alpha of drawn arrows alone
        for i, p in ipairs(glyphs[kind]) do
            local line = button:CreateLine(nil, "OVERLAY", nil, 3)
            line:SetThickness(1.6)
            line:SetStartPoint("CENTER", button, p[1], p[2])
            line:SetEndPoint("CENTER", button, p[3], p[4])
            lines[i] = line
        end
        local function paint()
            local on = not button.IsEnabled or button:IsEnabled()
            local c = on and hover and look.gold or MUTED
            for _, line in ipairs(lines) do line:SetColorTexture(c[1], c[2], c[3], on and 1 or .35) end
        end
        hook(button, "OnEnter", function() hover = true paint() end)
        hook(button, "OnLeave", function() hover = false paint() end)
        hook(button, "OnEnable", paint)
        hook(button, "OnDisable", paint)
        paint()
        return button
    end

    local showTooltip, openTooltip, shown = style.ShowTooltip, style.Tooltip, nil
    function menu.Tooltip(owner, anchor)
        shown = openTooltip(owner, anchor)
        local slice = shown and shown.NineSlice
        if slice then
            slice:SetCenterColor(.055, .059, .047, .96)
            slice:SetBorderColor(.91, .8, .553, .45)
        end
        return shown
    end
    function menu.ShowTooltip()
        showTooltip()
        local name = shown and shown.GetName and shown:GetName()
        if not name then return end
        for line = 1, shown:NumLines() do menu.Font(_G[name .. "TextLeft" .. line], line == 1 and "heading" or "tooltip", "") end
        shown:Show()
    end

    -- Modules that draw their windows with the HUD style get the same parts. Its texts and icons stay as approved.
    for _, key in ipairs({"Window", "Inset", "Button", "Select", "Close", "Check", "EditBox", "Glyph"}) do style[key] = menu[key] end
    return style
end

-- Every window asks one of these two for its style.
function Kit.Install()
    for _, name in ipairs({"NativeMenu", "AuroraMenu"}) do
        local before = Project[name]
        if before then
            Project[name] = function(base) return type(base) == "table" and base.menu or before(base) end
        end
    end
end
