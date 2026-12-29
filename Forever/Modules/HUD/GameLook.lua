local _, Project = ...
Project.Register("Both", "UI", function(_, UI)
-- The game menu (Escape) and the warning for loss of control in the Forever look (zentrale #42). Both stay Blizzard's: entries,
-- clicks, Log Out, Exit Game, times, texts and places. Only widget methods change pictures and fonts. Nothing is written into the
-- tables of these frames and none of their functions is hooked or called, so protected actions keep running untainted.
-- "bisher" has no look and stays as it was.
local Style = UI.LookStyle or UI.Style -- Retail keeps the look apart from its own style (zentrale #52)
local look, EDGE = Style.look, Style.Color.mapEdge
local fonts, frameDone, buttons, warned = nil, nil, setmetatable({}, {__mode = "k"}), nil
local function fade(region) region:SetAlpha(0) end

local function font(key, color)
    local f = CreateFont("NoRushFlowLookGame" .. key)
    Style.Face(f, 16, color, "")
    if f.SetShadowColor then
        f:SetShadowColor(.06, .055, .03, 1)
        f:SetShadowOffset(1, -1)
    end
    return f
end

---------------------------------------------------------------------------------------------------
-- Game menu. The states of a button are its own normal, pushed, disabled and highlight pictures: the client switches them.
local function plate(button, method, color, alpha)
    button["Set" .. method](button, look.MEDIA .. "LookButton.tga")
    local texture = button["Get" .. method](button)
    if texture.SetTextureSliceMargins then texture:SetTextureSliceMargins(3, 3, 3, 3) end
    texture:SetVertexColor(color[1], color[2], color[3], alpha)
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", button, "TOPLEFT", 0, -3)
    texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 3)
end

local function dressButton(button)
    -- Only the red three-part buttons of the menu, no labels or marks.
    if not button:IsObjectType("Button") or not (button.Left and button.Center and button.Right) then return end
    local text = button:GetText()
    if not UI.Public(text) then text = nil end
    -- The pool hands a button out for another entry next time, so its kind is set on every opening.
    local kind = text and (text == _G.LOG_OUT or text == _G.EXIT_GAME) and "Leave" or text and text == _G.RETURN_TO_GAME and "Return" or "Entry"
    if not buttons[button] then
        for _, key in ipairs({"Left", "Center", "Right"}) do UI.Foreign(button[key], fade) end
        plate(button, "PushedTexture", look.gold, .95)
        plate(button, "DisabledTexture", look.dim, .22)
        plate(button, "HighlightTexture", look.gold, .60)
        button:SetHighlightFontObject(fonts.Over)
        button:SetDisabledFontObject(fonts.Off)
    end
    if buttons[button] ~= kind then
        plate(button, "NormalTexture", kind == "Leave" and look.urgent or kind == "Return" and look.gold or look.linen, kind == "Entry" and .30 or .55)
        button:SetNormalFontObject(fonts[kind])
        buttons[button] = kind
    end
end

local function dressFrame(menu)
    local border, header = menu.Border, menu.Header
    if frameDone or not border or not header then return end
    frameDone = true
    -- The ground lies on Blizzard's border, which its layout already leaves out of the measuring.
    for _, region in ipairs({border:GetRegions()}) do UI.Foreign(region, fade) end
    local ground = border:CreateTexture(nil, "BACKGROUND", nil, -6)
    ground:SetAllPoints(menu)
    look.Gradient(ground, "VERTICAL", {.055, .059, .047, .87}, {.118, .11, .08, .84})
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line = border:CreateTexture(nil, "BORDER")
        local flat = side == "TOP" or side == "BOTTOM"
        line:SetPoint(flat and side .. "LEFT" or "TOP" .. side, menu)
        line:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side, menu)
        if flat then line:SetHeight(1) else line:SetWidth(1) end
        line:SetColorTexture(unpack(EDGE))
    end
    local gold = border:CreateTexture(nil, "BORDER")
    gold:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -1)
    gold:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 1, 1)
    gold:SetWidth(1)
    gold:SetColorTexture(.91, .8, .553, .33)
    for _, key in ipairs({"LeftBG", "RightBG", "CenterBG"}) do UI.Foreign(header[key], fade) end
    UI.Foreign(header.Text, function(title)
        title:SetFontObject(fonts.Title)
        title:ClearAllPoints()
        title:SetPoint("TOP", menu, "TOP", 0, -15)
    end)
    local rule = border:CreateTexture(nil, "BORDER")
    rule:SetPoint("TOPLEFT", menu, "TOPLEFT", 28, -40)
    rule:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -28, -40)
    rule:SetHeight(1)
    rule:SetColorTexture(unpack(look.edge))
end

local function dressGameMenu(menu)
    UI.Foreign(menu, dressFrame)
    for _, child in ipairs({menu:GetChildren()}) do UI.Foreign(child, dressButton) end
end

---------------------------------------------------------------------------------------------------
-- Loss of control: the glowing red bars become a clear line with a short glow in the warning tone, the panel a dark band with
-- soft ends. The regions stay Blizzard's own, so size, movement, icon, name, time and place are the same.
local ALARM = {1, .29, .20}
local function dressWarning(frame)
    if warned or not frame.RedLineTop or not frame.RedLineBottom then return end
    warned = true
    for _, key in ipairs({"RedLineTop", "RedLineBottom"}) do
        frame[key]:SetTexture(look.MEDIA .. "LookAlarm.tga")
        frame[key]:SetVertexColor(ALARM[1], ALARM[2], ALARM[3], 1)
    end
    UI.Foreign(frame.blackBg, function(band)
        band:SetTexture(look.MEDIA .. "LookBand.tga")
        band:SetVertexColor(.055, .059, .047, .80)
    end)
    UI.Foreign(frame.Icon, function(icon)
        icon:SetTexCoord(.07, .93, .07, .93)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
        edge:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
        edge:SetColorTexture(unpack(EDGE))
    end)
end

function UI.StartGameLook()
    if fonts or not look or not CreateFont then return end
    fonts = {Entry = font("Entry", look.linen), Over = font("Over", look.ink), Off = font("Off", look.dim), Leave = font("Leave", look.urgent),
        Return = font("Return", look.gold), Title = font("Title", look.gold)}
    UI.Foreign(_G.LossOfControlFrame, dressWarning)
    UI.Foreign(_G.GameMenuFrame, function(menu)
        -- Blizzard builds the entries when the menu opens and again when the shop reports: afterwards is our turn.
        local function after(frame) UI.Foreign(frame, dressGameMenu) end
        menu:HookScript("OnShow", after)
        menu:HookScript("OnEvent", after)
        dressGameMenu(menu)
    end)
end
end)
