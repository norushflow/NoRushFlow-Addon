local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
-- Questions in a window of our own instead of StaticPopup_Show (zentrale #52). Blizzard's dialogs are shared: a dialog an
-- add-on opens leaves its own values in them, and StaticPopup_Hide reads those in the middle of Blizzard's code. The guild
-- control did so right before its Discord calls, and the client blocked them in our name. Same arguments and the same
-- definitions (StaticPopupDialogs, only our own names) as StaticPopup_Show; Blizzard's dialog frames are never touched.
local WIDTH, EDGE = 420, 24

-- NoRushFlow never calls ReloadUI() in Retail. The client refused it even in a click of its own on "Reload UI" (12.1.7, stack
-- saved on 28.12.2026, zentrale #80). Blizzard's way for a protected action of an add-on is a button of its secure template: the
-- click runs the macro line "/reload", the same command the player types, in Blizzard's own code. If the client refuses that as
-- well, the chat asks to type it.
local function text(german, english) return GetLocale() == "deDE" and german or NRF.Inline(german, english) end
local TYPE = {"Zum Anwenden bitte /reload im Chat eingeben.", "To apply this, please type /reload in the chat."}
local prompt, waitingPrompt, waitingValid
local function secure(name, parent)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/reload")
    return b
end
local function buildPrompt()
    local style = NRF.LookMenu(UI.Style)
    local f = CreateFrame("Frame", "NoRushFlowReload", UIParent, "BackdropTemplate")
    f:Hide()
    f:SetSize(WIDTH, 120)
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    style.Window(f, 0)
    f.text = style.Text(f, "body")
    f.text:SetPoint("TOP", f, "TOP", 0, -EDGE)
    f.text:SetWidth(WIDTH - 2 * EDGE)
    f.text:SetJustifyH("CENTER")
    f.text:SetWordWrap(true)
    local function button(x, label)
        local b = style.Button(CreateFrame("Button", nil, f, "UIPanelButtonTemplate"))
        b:SetSize(178, 26)
        b:SetPoint("BOTTOM", f, "BOTTOM", x, 18)
        b:SetText(label)
        return b
    end
    -- What is seen, and Blizzard's untouched button above it, which takes the click.
    f.face = button(-94, text("UI neu laden", "Reload UI"))
    f.face:EnableMouse(false)
    f.reload = secure("NoRushFlowReloadButton", f)
    f.reload:SetAllPoints(f.face)
    f.reload:SetFrameLevel(f.face:GetFrameLevel() + 5)
    f.later = button(94, text("Später", "Later"))
    f.later:SetScript("OnClick", function()
        waitingPrompt = nil
        if not InCombatLockdown() then f:Hide() end
    end)
    return f
end
-- The same button over one of ours in another window (the last page of the setup). It hangs on UIParent and is only laid over it:
-- as a part of that window, or anchored to it, the window itself could no longer be closed in combat.
local cover, face
local function lay()
    if InCombatLockdown() or not face and not cover then return end
    cover = cover or secure("NoRushFlowSetupReloadButton", UIParent)
    if not face or not face:IsVisible() then return cover:Hide() end
    local left, bottom, width, height = face:GetRect()
    if not left then return cover:Hide() end
    local scale = face:GetEffectiveScale() / UIParent:GetEffectiveScale()
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
    cover:SetSize(width * scale, height * scale)
    cover:SetFrameStrata(face:GetFrameStrata())
    cover:SetFrameLevel(face:GetFrameLevel() + 5)
    cover:Show()
end
function NRF.PlaceReload(button)
    face = button
    lay()
end
-- A frame with a secure button may not be shown or hidden in combat: it leaves before the fight and comes back after it.
local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:RegisterEvent("PLAYER_REGEN_ENABLED")
combat:RegisterEvent("PLAYER_ENTERING_WORLD")
combat:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then -- Only a request that has to stay out of instances is looked at again here.
        if waitingPrompt and waitingValid then NRF.AskReload(waitingPrompt, waitingValid) end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        if prompt and prompt:IsShown() then prompt:Hide() end
        if cover then cover:Hide() end
    else
        lay()
        if waitingPrompt then NRF.AskReload(waitingPrompt, waitingValid) end
    end
end)
-- `valid` belongs to a request nobody waits for in an instance: it is asked outside, and only if valid() still says so (Astra review R6).
function NRF.AskReload(reason, valid)
    waitingValid = valid
    waitingPrompt = reason or text("Zum Anwenden wird die Oberfläche einmal neu geladen.", "The interface reloads once to apply this.")
    if InCombatLockdown() then return end
    if valid then
        local inside = IsInInstance and IsInInstance()
        if not inside and not valid() then waitingPrompt = nil end
        if inside or not waitingPrompt then
            if prompt then prompt:Hide() end
            return
        end
    end
    prompt = prompt or buildPrompt()
    prompt.text:SetText(waitingPrompt)
    prompt:SetHeight(math.max(96, math.ceil(prompt.text:GetStringHeight() or 0) + EDGE + 62))
    prompt:Show()
    prompt:Raise()
end
local blocked, told = CreateFrame("Frame"), nil
pcall(blocked.RegisterEvent, blocked, "ADDON_ACTION_BLOCKED")
pcall(blocked.RegisterEvent, blocked, "ADDON_ACTION_FORBIDDEN")
blocked:SetScript("OnEvent", function(_, _, addon, action)
    if not UI.Public(addon) or not UI.Public(action) or addon ~= "NoRushFlow" or action ~= "Reload()" or told then return end
    told = true -- One refusal can arrive as more than one event.
    C_Timer.After(1, function() told = nil end)
    config.account.ui.reloadBlocked = (waitingPrompt or face) and "button" or "typed"
    if waitingPrompt or face then
        waitingPrompt = nil
        UI.Message(text(TYPE[1], TYPE[2]))
        if prompt and not InCombatLockdown() then prompt:Hide() end
    else
        UI.Message(text("WoW hat /reload blockiert. Bitte einmal ausloggen und wieder einloggen.",
            "WoW blocked /reload. Please log out and back in once."))
    end
end)
local frame, escape, current
local waiting = {}

local show
function show(entry)
    local info, style = entry.info, NRF.LookMenu(UI.Style)
    if not frame then
        frame = CreateFrame("Frame", "NoRushFlowDialog", UIParent, "BackdropTemplate")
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
        frame.EditBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        style.EditBox(frame.EditBox)
        frame.EditBox:SetSize(180, 24)
        frame.EditBox:SetAutoFocus(false)
        frame.EditBox:SetPoint("BOTTOM", frame, "BOTTOM", 0, 58)
        frame.EditBox:SetScript("OnEnterPressed", function() frame.accept:Click() end)
        frame.EditBox:SetScript("OnEscapePressed", function() frame.Close("clicked") end)
        for index, key in ipairs({"accept", "cancel"}) do
            local button = style.Button(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
            button:SetSize(178, 26)
            button:SetPoint("BOTTOM", frame, "BOTTOM", index == 1 and -94 or 94, 18)
            frame[key] = button
        end
        -- The window leaves first: the answer may open the next question in this very click.
        frame.accept:SetScript("OnClick", function()
            local entry = current
            if not entry then return end
            frame.Close()
            if entry.info.OnAccept then entry.info.OnAccept(frame, entry.data) end
        end)
        frame.cancel:SetScript("OnClick", function() frame.Close("clicked") end)
        -- Escape hides this empty frame, and only while the question allows it.
        escape = CreateFrame("Frame", "NoRushFlowDialogEscape", UIParent)
        escape:Hide()
        escape:SetScript("OnHide", function(self)
            if current and not self:IsShown() then frame.Close("clicked") end
        end)
        UISpecialFrames[#UISpecialFrames + 1] = "NoRushFlowDialogEscape"
        function frame.Close(reason)
            local entry = current
            if not entry then return end
            current = nil
            frame:Hide()
            escape:Hide()
            if reason and entry.info.OnCancel then entry.info.OnCancel(frame, entry.data, reason) end
            -- After the answer: a question it asks itself comes before the waiting ones.
            C_Timer.After(0, function()
                if not current and waiting[1] then show(table.remove(waiting, 1)) end
            end)
        end
    end
    current = entry
    frame.text:SetText(entry.text)
    frame.accept:SetText(info.button1)
    frame.cancel:SetText(info.button2 or "")
    frame.cancel:SetShown(info.button2 ~= nil)
    frame.accept:ClearAllPoints()
    frame.accept:SetPoint("BOTTOM", frame, "BOTTOM", info.button2 and -94 or 0, 18)
    frame.EditBox:SetText("")
    frame.EditBox:SetShown(info.hasEditBox == true)
    frame:SetHeight(math.max(96, math.ceil(frame.text:GetStringHeight() or 0) + EDGE + 62 + (info.hasEditBox and 38 or 0)))
    escape:SetShown(info.hideOnEscape == true)
    frame:Show()
    frame:Raise()
    if info.hasEditBox then frame.EditBox:SetFocus() end
end

function NRF.ShowDialog(name, first, second, data)
    local info = StaticPopupDialogs[name]
    if not info or not info.whileDead and UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    local text = info.text
    if first ~= nil then text = text:format(first, second) end
    local entry = {name = name, info = info, text = text, data = data}
    if current and current.name == name then
        -- Asked again: the earlier question ends as in the client.
        local old = current
        current = nil
        if old.info.OnCancel then old.info.OnCancel(frame, old.data, "override") end
    elseif current then
        for index, other in ipairs(waiting) do
            if other.name == name then waiting[index] = entry return end
        end
        waiting[#waiting + 1] = entry
        return
    end
    show(entry)
    return frame
end
end)
