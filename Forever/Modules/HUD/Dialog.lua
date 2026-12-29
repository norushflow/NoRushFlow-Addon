local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
-- One question in a window of our own look (zentrale #52). Same arguments and definitions (StaticPopupDialogs) as
-- StaticPopup_Show. Blizzard's shared dialogs stay untouched.
local WIDTH, EDGE = 420, 24
local frame, current

local function answer(reason)
    local entry = current
    if not entry then return end
    current = nil
    frame:Hide()
    if reason and entry.info.OnCancel then entry.info.OnCancel(frame, entry.data, reason) end
    return entry
end

local function build()
    local style = NRF.Style.menu or NRF.Style
    frame = CreateFrame("Frame", "NoRushFlowForeverDialog", UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetWidth(WIDTH)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    style.Window(frame, 0)
    frame.text = style.Text(frame, "body")
    frame.text:SetPoint("TOP", frame, "TOP", 0, -EDGE)
    frame.text:SetWidth(WIDTH - 2 * EDGE)
    frame.text:SetJustifyH("CENTER")
    frame.text:SetWordWrap(true)
    for index, key in ipairs({"accept", "cancel"}) do
        local button = style.Button(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
        button:SetSize(178, 26)
        button:SetPoint("BOTTOM", frame, "BOTTOM", index == 1 and -94 or 94, 18)
        frame[key] = button
    end
    frame.accept:SetScript("OnClick", function()
        local entry = answer()
        if entry and entry.info.OnAccept then entry.info.OnAccept(frame, entry.data) end
    end)
    frame.cancel:SetScript("OnClick", function() answer("clicked") end)
    -- Escape hides the window. A hidden interface (Alt-Z) only covers it.
    frame:SetScript("OnHide", function(self) if not self:IsShown() then answer("clicked") end end)
    UISpecialFrames[#UISpecialFrames + 1] = "NoRushFlowForeverDialog"
end

function Project.ShowDialog(name, first, second, data)
    local info = StaticPopupDialogs[name]
    if not info or not info.whileDead and UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    if not frame then build() end
    answer("override")
    current = {info = info, data = data}
    frame.text:SetText(first ~= nil and info.text:format(first, second) or info.text)
    frame.accept:SetText(info.button1)
    frame.cancel:SetText(info.button2)
    frame:SetHeight(math.max(96, math.ceil(frame.text:GetStringHeight() or 0) + EDGE + 62))
    frame:Show()
    frame:Raise()
    return frame
end
end)
