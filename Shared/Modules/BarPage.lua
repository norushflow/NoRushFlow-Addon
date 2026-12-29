-- The page of the assistant (zentrale #80): one list, one pager, one place for the buttons of the keypad. "Clear bars", "No fixed key"
-- and the one "Undo" for everything are here. Placing, undo and protection stay in the assistant.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local K, C = B.Keypad, B.Clear
local S = {}
B.Page = S
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local TOP = 83
local frame, loose, height

-- Asked by the window first. nil: it shows its own list.
function S.Lines(legacy)
    if not legacy and B.Keypad == K then return C.rows or loose end
end
function S.Drop() C.Drop() loose = nil end

-- What the keypad has learned spells for, but no key.
function S.Loose()
    S.Drop()
    K.shown, K.report, K.reason = nil, nil, nil
    local p, reason = K.Plan("full")
    loose = {}
    if not p then loose[1] = "!  "..K.Label(reason)
    else
        local names = p.homeless or {}
        for i=1,#names,4 do loose[#loose+1] = table.concat(names, "  ·  ", i, math.min(i+3, #names)) end
        if #names == 0 then loose[1] = tr("Alle gelernten Zauber des Keypads haben eine Taste.", "Every learned spell of the keypad has a key.") end
    end
    frame.Top()
    B.RefreshMenu()
    return p and p.homeless
end

-- A keypad step from before the earlier default mode is not what "Undo" means there.
local function step() return not B.OldMode() and K.CanUndo() end
function S.Undo()
    local newer = step() or B.Layout().undo ~= nil
    S.Drop()
    if not newer and C.CanUndo() then return C.Undo() end
    if step() then return K.Undo() end
    return B.Undo()
end
local function canUndo()
    return B.state.enabled and not K.busy and (C.CanUndo() or step() or B.Layout().undo ~= nil and B.CanPlace()) or false
end

-- Window --------------------------------------------------------------------------------------------------------------

local function at(region, x, y, width, tall)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    if width then region:SetSize(width, tall or 26) end
end
local function button(parent, label, action)
    local b = frame.style.Button(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
    b:SetText(label)
    b:SetScript("OnClick", action)
    return b
end

local function attach()
    frame = B.window
    -- The earlier controls stay alive for their functions, but not visible.
    local store = CreateFrame("Frame", nil, frame)
    store:Hide()
    for _, key in ipairs({"tartarus", "preview", "confirm", "undo", "classMacros"}) do
        if frame[key] then frame[key]:SetParent(store) end
    end
    frame.tartarus.options.role:SetParent(frame)
    at(frame.info, 18, 47, 486)
    frame.clear = button(frame, tr("Leisten leeren", "Clear bars"), function()
        S.Drop()
        K.Keys.Clear()
        frame.Top()
        C.Preview()
    end)
    frame.clearNow = button(frame, tr("Jetzt leeren", "Clear now"), function() frame.Top() C.Confirm() end)
    frame.clearStop = button(frame, tr("Abbrechen", "Cancel"), function() C.Drop() B.RefreshMenu() end)
    frame.loose = button(frame, tr("Ohne feste Taste", "No fixed key"), function() K.Keys.Clear() S.Loose() end)
    frame:HookScript("OnHide", S.Drop)
    S.window = frame
end

-- The window is only as high as its page.
local function arrange(legacy)
    at(frame.status, 18, TOP)
    at(frame.pageBack, 372, TOP-7) at(frame.pages, 411, TOP) at(frame.pageNext, 476, TOP-7)
    for i, line in ipairs(frame.rows) do at(line, 18, TOP+24+(i-1)*20) end
    local y, m = TOP+24+#frame.rows*20+6, frame.keypad
    at(frame.profile, 16, y, 325) at(frame.leave, 346, y, 160)
    at(m.automatic, 16, y, 160) at(m.preview, 181, y, 160) at(m.undo, 346, y, 160)
    if not legacy then
        y = y+31
        at(frame.clearNow, 16, y, 325) at(frame.clearStop, 346, y, 160)
        at(frame.clear, 16, y, 160) at(frame.loose, 181, y, 160) at(m.advanced, 346, y, 160) at(m.confirm, 16, y, 490)
        if K.Advanced() then
            y = y+31
            at(m.keys, 16, y, 230) at(m.keysConfirm, 16, y, 355) at(m.keysUndo, 251, y, 120)
            at(frame.tartarus.options.role, 376, y, 130)
        end
    end
    y = y+36
    if frame.back then at(frame.back, 16, y, 490) y = y+34 end
    if y ~= height then
        height = y
        frame:SetHeight(y)
        if frame.back then NRF.DockToMenu(frame, 522, y)
        else frame:SetScale(math.min(1, (UIParent:GetWidth()-20)/522, (UIParent:GetHeight()-20)/y)) end
    end
end

local refreshMenu, open = B.RefreshMenu, B.Open
function B.RefreshMenu()
    if not B.window or not B.window:IsShown() or B.Keypad ~= K then return refreshMenu() end
    if frame ~= B.window then attach() end
    refreshMenu()
    local keypad = frame.tartarus:IsShown() and true or false
    local ready = B.state.enabled and not K.busy and not C.busy
    arrange(not keypad)
    local asking, confirm = C.shown ~= nil, K.shown ~= nil
    frame.clearNow:SetShown(keypad and asking) frame.clearStop:SetShown(keypad and asking)
    frame.clear:SetShown(keypad and not asking and not confirm) frame.clear:SetEnabled(ready)
    frame.loose:SetShown(keypad and not asking and not confirm) frame.loose:SetEnabled(ready)
    frame.tartarus.options.role:SetShown(keypad and K.Advanced() and not confirm and B.state.profile == "tartarus")
    if not keypad then return end
    frame.keypad.advanced:SetShown(not asking and not confirm)
    frame.keypad.undo:SetEnabled(canUndo())
    if C.status then frame.status:SetText(C.status)
    elseif loose then frame.status:SetText(tr("Ohne feste Taste", "No fixed key")) end
end
function B.Open(...)
    height = nil
    S.Drop()
    return open(...)
end
end)
