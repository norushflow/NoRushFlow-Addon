local _, Project = ...
-- The compact guide card, the same on both clients (zentrale #28): one see-through surface with the head line (step
-- back, number, step forward, quests, Zygor), Zygor's buttons, the text and the direction arrow. Our own frames only.
Project.Register("Both", "UI", function(_, UI)
local Card = {HEAD=30, FILL={0, 0, 0, .24}}
Project.GuideCard = Card
-- Forever keeps the approved look of the card in every design (Forever/Modules/Menu/Design.lua).
local Style = Project.GuideStyle or UI.Style
local color = Style.Color
local PAD, CHOICE = 10, 24

function Card.Text(parent, size, tint)
    local text = Style.Text(parent, size, tint)
    if UI.Kompakt and UI.Kompakt.Font then UI.Kompakt.Font(text, size, "", tint) end
    return text
end

-- The surface lies one strata lower: Zygor's arrow and buttons are always in front of it.
function Card.Surface(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameStrata("LOW")
    local fill = f:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(Card.FILL))
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    return f
end

function Card.Control(parent, title, width, size, name)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(width, 26)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.label = Card.Text(b, size or 13, color.gold)
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(title)
    local highlight = b:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, .83, .46, .18)
    return b
end

function Card.Enable(b, on)
    on = on and true or false
    if b.on == on then return end
    b.on = on
    b:SetEnabled(on)
    b.label:SetAlpha(on and 1 or .35)
end

-- parent.prev, .number and .next. The clients add the clicks.
function Card.Steps(parent, names)
    parent.prev = Card.Control(parent, "‹", 28, 22, names and names[1])
    parent.prev:SetPoint("TOPLEFT", 4, -2)
    parent.number = Card.Text(parent, 14, color.text)
    parent.number:SetPoint("LEFT", parent.prev, "RIGHT", 0, 0)
    parent.number:SetWidth(44)
    parent.number:SetJustifyH("CENTER")
    parent.next = Card.Control(parent, "›", 28, 22, names and names[2])
    parent.next:SetPoint("LEFT", parent.number, "RIGHT", 0, 0)
end

-- The whole head line: steps on the left, quests, Zygor's window and fold on the right.
function Card.Head(parent, names)
    Card.Steps(parent, names)
    parent.fold = Card.Control(parent, "−", 24, 16)
    parent.fold:SetPoint("TOPRIGHT", -4, -2)
    parent.details = Card.Control(parent, "Zygor", 54)
    parent.details:SetPoint("RIGHT", parent.fold, "LEFT", 0, 0)
    parent.quests = Card.Control(parent, GetLocale() == "deDE" and "Quests" or Project.Inline("Quests", "Quests"), 60)
    parent.quests:SetPoint("RIGHT", parent.details, "LEFT", 0, 0)
end

-- The way back from Zygor's own window or the quest list, the same small surface on both clients.
function Card.Back(name)
    local title = GetLocale() == "deDE" and "‹ Kompakt" or Project.Inline("‹ Kompakt", "‹ Compact")
    local b = Card.Control(UIParent, title, 96, 14, name)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(Card.FILL))
    b:Hide()
    return b
end

function Card.Hint()
    return GetLocale() == "deDE" and "Klick für Quests · Umschalt-Klick oder Rechtsklick für Zygor"
        or Project.Inline("Klick für Quests · Umschalt-Klick oder Rechtsklick für Zygor",
            "Click for quests · Shift-click or right-click for Zygor")
end

local function gold(text) return (text:gsub("(%d+%s*/%s*%d+)", Style.Hex(color.gold).."%1|r")) end

local function choices(card, v, y, bottom)
    card.choices = card.choices or {}
    local host, used = card.body or card, 0
    for i, entry in ipairs(v.collapsed and {} or v.clicks or {}) do
        if y > bottom then break end
        local b = card.choices[i]
        if not b then
            b = CreateFrame("Button", nil, host)
            b:RegisterForClicks("LeftButtonUp")
            b.label = Card.Text(b, 15, color.gold)
            b.label:SetPoint("TOPLEFT", 0, -3)
            b.label:SetJustifyH("LEFT")
            b.label:SetWordWrap(true)
            local highlight = b:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(1, .83, .46, .18)
            b:SetScript("OnClick", function(self) if self.entry and card.Choose then card.Choose(self.entry) end end)
            card.choices[i] = b
        end
        used, b.entry = i, entry
        b.label:SetWidth(v.width-2*PAD)
        b.label:SetText("› "..entry.text)
        local h = math.max(CHOICE, b.label:GetStringHeight()+6)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
        b:SetSize(v.width-2*PAD, h)
        b:Show()
        y = y+h+2
    end
    for i = used+1, #card.choices do
        card.choices[i].entry = nil
        card.choices[i]:Hide()
    end
    return y
end

-- Very long text ends with dots instead of giving up the card.
local function write(card, label, text, y, width, limit)
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    label:SetWidth(width-2*PAD)
    label:SetHeight(0)
    label:SetText(text ~= "" and gold(text) or "")
    label:SetShown(text ~= "")
    if text == "" then return y end
    local h = label:GetStringHeight()
    if h > limit then h = limit label:SetHeight(h) end
    return y+math.max(13, h)+4
end

-- v = {width, title, detail, row, clicks, collapsed}: write the text below the head line and the row of buttons and
-- size the card. Nothing is written again while everything stays the same.
function Card.Fill(card, v)
    local key = {v.width, v.row or 0, tostring(v.collapsed or false), v.title or "", v.detail or "", UIParent:GetHeight()}
    for _, entry in ipairs(v.clicks or {}) do key[#key+1] = entry.text end
    key = table.concat(key, "\n")
    local title, detail = card.title, card.detail
    if card.key == key and card.tall == title:GetStringHeight()+detail:GetStringHeight() then
        for i, entry in ipairs(v.clicks or {}) do if card.choices[i] and card.choices[i].entry then card.choices[i].entry = entry end end
        return
    end
    local y, limit = Card.HEAD+(v.row or 0), UIParent:GetHeight()*.3
    if v.collapsed then
        title:Hide()
        detail:Hide()
    else
        y = write(card, title, v.title or "", y+4, v.width, limit)
        y = write(card, detail, v.detail or "", y, v.width, limit)
    end
    y = choices(card, v, y, UIParent:GetHeight()*.7)+(v.collapsed and 0 or 4)
    y = math.ceil(y)
    card:SetSize(v.width, y)
    card.wide, card.high, card.row, card.collapsed = v.width, y, v.row or 0, v.collapsed
    if card.fold then card.fold.label:SetText(v.collapsed and "+" or "−") end
    card.key, card.tall = key, title:GetStringHeight()+detail:GetStringHeight()
    Card.Cover(card)
end

-- One surface behind the card and the arrow beside or below it.
function Card.Cover(card)
    if not card.shade or not card.wide then return end
    local w, h = card.wide, card.high
    local side, arrowW, arrowH = Project.GuideArrow.Extent(card)
    if side == "below" then h = h+arrowH
    elseif side then w, h = w+arrowW, math.max(h, arrowH) end
    card.shade:ClearAllPoints()
    card.shade:SetPoint(side == "left" and "TOPRIGHT" or "TOPLEFT", card, side == "left" and "TOPRIGHT" or "TOPLEFT", 0, 0)
    card.shade:SetSize(w, h)
end
end)
