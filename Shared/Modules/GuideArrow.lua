local _, Project = ...
-- Zygor's direction arrow in the NoRushFlow look and as part of the compact card (zentrale #28). Clicks, route and all
-- other symbols (stairs, ship, taxi ...) stay Zygor's. The arrow is a secure frame: it stands on fixed screen
-- coordinates, never on our card, and moves only outside combat. Its texts are repeated beside it in our own frame.
Project.Register("Both", "UI", function(addonName, UI)
local Arrow = {}
Project.GuideArrow = Arrow
local color = (Project.GuideStyle or UI.Style).Color
local WIDTH, SIZE, LEFT = 190, 36, 28
local art = "Interface\\AddOns\\"..addonName.."\\Shared\\Media\\"
local skins = setmetatable({}, {__mode="k"})
local current

local function usable(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    return UI.Public(forbidden) and not forbidden
end

-- Zygor turns its picture through 360 sprites and passes the angle along. Textures are free in combat too.
local function rotate(f, _, angle)
    local skin = skins[f]
    if not skin or current ~= f or not UI.Public(angle) or type(angle) ~= "number" then return end
    skin.needle:SetRotation(angle)
    if not skin.shown then
        skin.shown = true
        skin.needle:Show()
        skin.ring:Show()
        skin.arr:SetAlpha(0)
    end
    if skin.gloss then skin.gloss:SetAlpha(0) end
end

local function special(f, kind)
    local skin = skins[f]
    if not skin then return end
    if current == f and kind == "here" then
        skin.special:SetTexture(art.."BeaconDiamond.tga")
        skin.special:SetTexCoord(0, 1, 0, 1)
        skin.special:SetSize(34, 34)
        skin.special:SetVertexColor(unpack(color.success))
        skin.tinted = true
    elseif skin.tinted then
        -- Zygor sets picture, crop and size with every symbol, but no colour.
        skin.special:SetVertexColor(1, 1, 1)
        skin.tinted = false
    end
end

local function make(f)
    local graphic = f.arrow
    if not usable(graphic) or not usable(graphic.arr) or not usable(f.special)
        or type(f.ShowTraveling) ~= "function" or type(f.ShowSpecial) ~= "function" then return end
    local function icon(file, size, alpha)
        local texture = graphic:CreateTexture(nil, "OVERLAY")
        texture:SetPoint("CENTER")
        texture:SetSize(size, size)
        texture:SetTexture(art..file..".tga")
        texture:SetVertexColor(unpack(color.success))
        texture:SetAlpha(alpha)
        texture:Hide()
        return texture
    end
    local skin = {arr=graphic.arr, gloss=graphic.arrspecular, special=f.special,
        needle=icon("BeaconChevron", 48, 1), ring=icon("BeaconRing", 49, .5)}
    skins[f] = skin
    hooksecurefunc(f, "ShowTraveling", rotate)
    hooksecurefunc(f, "ShowSpecial", special)
    return skin
end

local function release()
    local f = current
    local skin = f and skins[f]
    current = nil
    if not skin then return end
    if skin.shown then
        skin.needle:Hide()
        skin.ring:Hide()
        skin.arr:SetAlpha(1)
        if skin.gloss then skin.gloss:SetAlpha(.7) end
        skin.shown = false
    end
    if f.specialmode == "here" then f:ShowSpecial("here") else special(f) end
    for label, font in pairs(skin.fonts or {}) do label:SetFont(font[1], font[2], font[3]) end
    skin.fonts = nil
end

function Arrow.Skin(z, enabled)
    if InCombatLockdown() then return end
    -- The separate skin add-on owns the look of the arrow when it is loaded.
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local separate = loaded and loaded("ZygorForeverSkin")
    local f = enabled and not separate and z and z.Pointer and z.Pointer.ArrowFrame or nil
    if f == current then return end
    release()
    if not usable(f) then return end
    local skin = skins[f] or make(f)
    if not skin then return end
    current, skin.fonts = f, {}
    if UI.Kompakt and UI.Kompakt.Font then
        for _, label in ipairs({f.title, f.desc}) do
            local file, size, flags = label:GetFont()
            if file and UI.Public(size) and type(size) == "number" then
                skin.fonts[label] = {file, size, flags}
                UI.Kompakt.Font(label, size, flags or "")
            end
        end
    end
    if f.specialmode == "here" then f:ShowSpecial("here") end
end

local dock, panel
local function near(a, b) return UI.Public(a) and type(a) == "number" and type(b) == "number" and math.abs(a-b) < .1 end
local function shown(f)
    if not usable(f) then return false end
    local visible = f:IsVisible()
    return UI.Public(visible) and visible and true or false
end

local function plain(text)
    if not UI.Public(text) or type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n")
    return text:match("^%s*(.-)%s*$")
end

-- Side, width and height the arrow adds to the card, nothing while there is no arrow to see.
function Arrow.Extent(card)
    if dock and dock.card == card and panel.visible then
        return dock.side, dock.side == "below" and card.wide or WIDTH, panel.need
    end
end

local function layout()
    local card, side = dock.card, dock.side
    local width = side == "below" and card.wide or WIDTH
    panel:ClearAllPoints()
    if side == "right" then panel:SetPoint("TOPLEFT", card, "TOPRIGHT", 0, 0)
    elseif side == "left" then panel:SetPoint("TOPRIGHT", card, "TOPLEFT", 0, 0)
    else panel:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, 0) end
    panel.title:SetWidth(width-2*LEFT-8)
    panel.info:SetWidth(width-2*LEFT-8)
    local h = panel.title:GetStringHeight()+panel.info:GetStringHeight()+3
    panel.need = math.max(2*LEFT, math.ceil(h)+16)
    panel:SetSize(width, panel.need)
    Project.GuideCard.Cover(card)
end

-- Repeats what Zygor writes under its arrow, in combat too. Only our own frame changes here.
local function update()
    local f = dock.frame
    local visible = shown(f.arrow) or shown(f.special) or shown(f.ArrowIcon)
    local title, info = f.title:GetText(), f.desc:GetText()
    if not UI.Public(title) then title = nil end
    if not UI.Public(info) then info = nil end
    if visible == panel.visible and title == panel.rawTitle and info == panel.rawInfo and panel.wide == dock.card.wide
        and panel.side == dock.side then return end
    panel.visible, panel.rawTitle, panel.rawInfo, panel.wide, panel.side = visible, title, info, dock.card.wide, dock.side
    panel.title:SetText(visible and plain(title) or "")
    panel.info:SetText(visible and plain(info) or "")
    layout()
end

local function build()
    panel = CreateFrame("Frame", "NoRushFlowGuideArrowText", UIParent)
    panel:SetFrameStrata("MEDIUM")
    panel.title = Project.GuideCard.Text(panel, 13, color.muted)
    panel.title:SetPoint("TOPLEFT", 2*LEFT, -8)
    panel.info = Project.GuideCard.Text(panel, 15, color.success)
    panel.info:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -3)
    for _, text in ipairs({panel.title, panel.info}) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        if text.SetMaxLines then text:SetMaxLines(3) end
    end
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed+dt
        if elapsed < .1 or not dock then return end
        elapsed = 0
        update()
    end)
end

-- The player moves the arrow only at Zygor's own place, so Zygor never stores a place inside the card.
local function drag(z, f, on)
    local profile = z.db and z.db.profile
    for _, frame in ipairs({f, usable(f.ArrowIcon) and f.ArrowIcon or nil}) do
        if frame.RegisterForDrag then
            if on then frame:RegisterForDrag(profile and profile.arrowfreeze and "none" or "LeftButton")
            else frame:RegisterForDrag() end
        end
    end
end

local function ours(ctrl)
    if not dock.x or ctrl:GetNumPoints() ~= 1 then return false end
    local point, parent, relative, x, y = ctrl:GetPoint(1)
    return point == "CENTER" and parent == UIParent and relative == "BOTTOMLEFT" and near(x, dock.x) and near(y, dock.y)
end
local function anchors(ctrl)
    local list = {}
    for i = 1, ctrl:GetNumPoints() do list[i] = {ctrl:GetPoint(i)} end
    return list
end

-- "right", "below" or "left" of the card, nothing while the arrow stands at Zygor's place.
function Arrow.Side() return dock and dock.side end

function Arrow.Release()
    if not dock then return true end
    if InCombatLockdown() then return false end
    local old = dock
    local mine = usable(old.ctrl) and ours(old.ctrl)
    dock = nil
    panel.visible, panel.side = false, nil
    panel:Hide()
    if usable(old.ctrl) then
        old.ctrl:SetScale(old.scale)
        if mine then
            old.ctrl:ClearAllPoints()
            for _, point in ipairs(old.points) do old.ctrl:SetPoint(unpack(point)) end
        end
    end
    if usable(old.frame) then
        if old.frame.title:GetAlpha() == 0 then old.frame.title:SetAlpha(old.title) end
        if old.frame.desc:GetAlpha() == 0 then old.frame.desc:SetAlpha(old.desc) end
        drag(old.viewer, old.frame, true)
    end
    Project.GuideCard.Cover(old.card)
    return true
end

-- Would this rectangle leave the screen or cover the minimap or a side bar? Everything in screen pixels.
local function free(left, right, bottom, top)
    local scale = UIParent:GetEffectiveScale()
    if left < 0 or bottom < 0 or right > UIParent:GetWidth()*scale or top > UIParent:GetHeight()*scale then return false end
    for _, name in ipairs({"Minimap", "MultiBarRight", "MultiBarLeft"}) do
        local f = _G[name]
        if shown(f) and f.GetRight then
            local s, l, r, b, t = f:GetEffectiveScale(), f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
            if UI.Public(l) and UI.Public(r) and UI.Public(b) and UI.Public(t) and l and r and b and t
                and l*s < right and r*s > left and b*s < top and t*s > bottom then return false end
        end
    end
    return true
end

-- Right of the card where there is room, otherwise flush below it, otherwise on the left.
function Arrow.Place(z, card)
    if InCombatLockdown() then return end
    local p, profile = z and z.Pointer, z and z.db and z.db.profile
    local f, ctrl = p and p.ArrowFrame, p and p.ArrowFrameCtrl
    if not card.wide or not usable(f) or not usable(ctrl) or not usable(f.arrow) or not usable(f.special)
        or not usable(f.title) or not usable(f.desc) or f.dragging or (profile and profile.arrowshow == false) then
        return Arrow.Release()
    end
    if dock and (dock.frame ~= f or dock.ctrl ~= ctrl or dock.card ~= card) then Arrow.Release() end
    local left, top, scale = card:GetLeft(), card:GetTop(), card:GetEffectiveScale()
    if not UI.Public(left) or not UI.Public(top) or not left or not top then return end
    if not panel then build() end
    if not dock then
        local points = anchors(ctrl)
        if not points[1] then return end
        dock = {viewer=z, card=card, frame=f, ctrl=ctrl, points=points, scale=ctrl:GetScale(),
            title=f.title:GetAlpha(), desc=f.desc:GetAlpha()}
        drag(z, f, false)
    elseif not ours(ctrl) then
        -- Zygor or its options have placed the arrow meanwhile. That is its own place from now on.
        dock.points = anchors(ctrl)
    end
    panel:SetParent(card)
    panel:SetFrameStrata(card:GetFrameStrata())
    local need, l, t = panel.need or 2*LEFT, left*scale, top*scale
    local w, h, side = card.wide*scale, card.high*scale, nil
    if free(l+w, l+w+WIDTH*scale, t-need*scale, t) then side = "right"
    elseif free(l, l+w, t-h-need*scale, t-h) then side = "below"
    elseif free(l-WIDTH*scale, l, t-need*scale, t) then side = "left"
    else return Arrow.Release() end
    dock.side = side
    -- The secure travel button (hearthstone, toy) is a sibling of the arrow and shares its anchor.
    local icon = shown(f.ArrowIcon) and f.ArrowIcon or f
    local size = icon:GetWidth()*icon:GetEffectiveScale()
    if size > 0 and math.abs(size/(SIZE*scale)-1) > .01 then ctrl:SetScale(ctrl:GetScale()*SIZE*scale/size) end
    local x = side == "right" and l+w or side == "left" and l-WIDTH*scale or l
    local y = side == "below" and t-h or t
    local own = ctrl:GetEffectiveScale()
    x, y = (x+LEFT*scale)/own, (y-LEFT*scale)/own
    if not ours(ctrl) or not near(x, dock.x) or not near(y, dock.y) then
        dock.x, dock.y = x, y
        ctrl:ClearAllPoints()
        ctrl:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    end
    if f.title:GetAlpha() > 0 then f.title:SetAlpha(0) end
    if f.desc:GetAlpha() > 0 then f.desc:SetAlpha(0) end
    if not panel:IsShown() then panel.side = nil end
    panel:Show()
    update()
end
end)
