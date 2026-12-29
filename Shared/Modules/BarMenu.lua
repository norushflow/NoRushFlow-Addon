-- The window of the action bar assistant. It knows only the keypad (28.12.2026, zentrale #80); the profiles of very old versions
-- can still be read. BarPage.lua arranges the page, BarKeypadMenu.lua brings its buttons.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
B.title = tr("Leisten-Assistent", "Action bar assistant")
B.legacyTitle = tr("Alte Profile ansehen", "View old profiles")
B.help = tr("Automatisch belegt Leiste 1 bis 3 sofort neu. „Rückgängig“ holt den Stand davor zurück.",
    "Automatic refills bars 1 to 3 at once. \"Undo\" brings back the bars from before.")
local labels = {
    general = tr("Angriffe & Hilfen", "Attacks & utility"), heal = tr("Heilung", "Healing"),
    cd = tr("Cooldowns", "Cooldowns"), rotation = tr("Rotation", "Rotation"),
    keep = tr("Freihalten", "Keep free"), lock = tr("Schützen", "Protect"),
    extra = tr("Extra", "Extra"),
    protected = tr("Geschützt", "Protected"), occupied = tr("Belegt", "Occupied"),
    unreadable = tr("Nicht lesbar", "Unreadable"), unconfirmed = tr("Nicht bestätigt", "Unconfirmed"),
    noSpace = tr("Kein Platz", "No space"), noRotation = tr("Rotationsmakro fehlt oder wurde geändert", "Rotation macro missing or edited"),
    blocked = tr("Kampf, Sonderleiste oder Cursor prüfen", "Check combat, special bars or cursor"),
    stale = tr("Belegung geändert. Vorschau erneuern.", "Slots changed. Refresh the preview."),
    manual = tr("Nur Vorschau. Bitte selbst platzieren.", "Preview only. Place actions manually."),
    done = tr("Bestätigt", "Confirmed"), undone = tr("Rückgängig gemacht", "Undone"),
    empty = tr("Leer", "Empty"),
    preview = tr("Vorschau", "Preview"), bar = tr("Leiste", "Bar"),
    available = tr("Für neue Fähigkeiten", "For new abilities"),
    confirm = tr("Bestätigen", "Confirm"),
    undoHint = tr("Letzten Durchlauf zurücknehmen. Eigene Änderungen bleiben erhalten.",
        "Undo the last update. Manual edits are preserved."),
}
T.Labels(labels, tr)
B.labels = labels
local frame, page, legacy, profiles
function Project.TartarusOpen()
    return frame and frame:IsShown() and frame.tartarus:IsShown() and B.state.enabled
end

local pageSize = 7
local actionLabels = {spell=SPELL, macro=MACRO, item=ITEM, mount=MOUNT, equipmentset=EQUIPMENT_SETS}

local function describe(entry)
    if entry.kind == "empty" then return labels.empty end
    return entry.name or (entry.kind == "spell" and B.SpellName(entry.id)) or tostring(entry.id)
end

local function lines()
    local rows = {}
    local own = B.Page and B.Page.Lines(legacy ~= nil)
    if own then return own end
    if legacy then
        local profile = profiles[legacy]
        if not profile then return {NRF.L["keine Vorlage"]} end
        for slot=1,180 do
            local entry = profile.slots[slot]
            if B.Table(entry) and B.Text(entry.action) and entry.action ~= "empty" and entry.action ~= "ignored"
                and entry.action ~= "keep" then
                local value = entry.action == "spell" and B.Number(entry.value) and B.SpellName(entry.value)
                rows[#rows+1] = slot .. "   " .. (actionLabels[entry.action] or entry.action)
                    .. "   " .. tostring(value or entry.value or "–")
            end
        end
        if #rows == 0 then rows[1] = labels.empty end
    elseif B.Keypad then
        return B.Keypad.Lines()
    elseif B.preview and B.preview.tartarus then
        local actions=B.DPSPlacement and B.DPSPlacement.Rows(B.preview.dps) or {}
        for _,line in ipairs(T.Lines(B.preview,describe)) do actions[#actions+1]=line end
        return actions
    end
    return rows
end

local function refreshHint()
    if legacy then
        frame.info:SetText(tr("Nur zum Nachschlagen. Hier wird nichts belegt.", "Read only. Nothing is placed from here."))
    elseif B.Keypad then
        frame.info:SetText(B.Keypad.Hint(frame))
    else
        frame.info:SetText(frame.tartarus.hasForms and labels.formsHint or labels.calibrate)
    end
end

function B.RefreshMenu()
    if not frame or not frame:IsShown() then return end
    local state, style = B.state, frame.style
    local keypad = not legacy
    frame.enable:SetText(B.title .. " · " .. (state.enabled and NRF.L["AN"] or NRF.L["AUS"]))
    style.Select(frame.enable, state.enabled)
    if frame.classMacros then
        frame.classMacros:SetEnabled(state.enabled and keypad)
        if (not state.enabled or legacy) and frame.suggestions then frame.suggestions:Hide() end
    end
    if B.Keypad then B.Keypad.Layout(frame, keypad) end
    frame.tartarus:SetShown(keypad)
    if keypad and state.profile == "tartarus" then T.Refresh(frame) end
    frame.info:SetWidth(486)
    local macro, shortcut = B.preview and B.preview.macro, B.preview and B.preview.shortcut
    frame.confirm:SetText(((macro and macro.create) or (shortcut and not shortcut.id)
        or B.preview and B.preview.classes and #B.preview.classes > 0) and labels.create or labels.confirm)
    frame.preview:SetEnabled(state.enabled or legacy ~= nil)
    frame.confirm:SetEnabled(B.preview ~= nil and B.Supported(B.preview) and keypad or false)
    frame.undo:SetEnabled(state.enabled and B.Layout().undo ~= nil and B.CanPlace() and keypad or false)
    local profile = legacy and profiles[legacy]
    frame.profile:SetText((profile and profile.label or B.legacyTitle) .. "  >")
    frame.profile:SetShown(legacy ~= nil)
    frame.leave:SetShown(legacy ~= nil)
    refreshHint()
    local rows = lines()
    local count = macro and 3 or pageSize
    local pages = math.max(1, math.ceil(#rows/count))
    page = math.min(math.max(1, page), pages)
    frame.pages:SetText(page .. " / " .. pages)
    for i, row in ipairs(frame.rows) do row:SetText(i <= count and rows[(page-1)*count+i] or "") end
    local status = labels[B.status] or B.ClassNotice(B.status) or ""
    if legacy then status = B.legacyTitle
    elseif B.Keypad then status = B.Keypad.Refresh(frame)
    elseif B.preview then
        status = B.Supported(B.preview) and B.preview.label.."  ·  "..labels.summary:format(T.Changes(B.preview), #B.preview.issues)
            or labels.manual
    end
    if not state.enabled and keypad then status = NRF.L["AUS"] end
    frame.status:SetText(status)
    if frame.suggestions and frame.suggestions:IsShown() then
        frame.suggestions:Refresh(B.status and status)
    end
end

local function create()
    local style = (Project.client == "Forever" and Project.NativeMenu or Project.AuroraMenu)(NRF.Style)
    frame = CreateFrame("Frame", "NoRushFlowBarAssistant", UIParent, "BackdropTemplate")
    frame.style, frame.rows = style, {}
    frame:SetSize(522, 582)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    style.Window(frame, 42)
    local close = style.Close(CreateFrame("Button", nil, frame, "UIPanelCloseButton"))
    close:ClearAllPoints()
    close:SetPoint("TOPRIGHT", -5, -5)
    frame:SetScript("OnHide", function()
        B.preview = nil
        if frame.suggestions then frame.suggestions:Hide() end
    end)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1] = "NoRushFlowBarAssistant" end
    local parent = frame
    local function text(x, y, width, role)
        local label = style.Text(parent, role or "body")
        label:SetPoint("TOPLEFT", x, -y)
        label:SetWidth(width)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        return label
    end
    local function button(x, y, width, label, action)
        local b = style.Button(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
        b:SetSize(width, 26)
        b:SetPoint("TOPLEFT", x, -y)
        b:SetText(label)
        b:SetScript("OnClick", action)
        return b
    end
    local function update() B.RefreshMenu() end
    frame.enable = button(16, 8, 262, "", function()
        legacy = nil
        B.Enable(not B.state.enabled)
    end)
    if B.ClassVariants() then
        frame.classMacros = button(308, 47, 198, tr("Klassenmakros", "Class macros"), function()
            if B.state.enabled and not legacy then B.ClassMacros(frame) end
        end)
    end
    frame.info = text(18, 80, 486, "small")
    frame.info:SetWordWrap(true)
    frame.profile = button(16, 507, 325, "", function()
        legacy = (legacy or 0)%math.max(1,#profiles)+1
        page, B.preview = 1, nil
        update()
    end)
    frame.leave = button(346, 507, 160, "Keypad", function()
        legacy, page = nil, 1
        update()
    end)
    frame.tartarus = CreateFrame("Frame", nil, frame)
    frame.tartarus:SetAllPoints(frame)
    parent = frame.tartarus
    T.CreateMenu(frame, button, text, refreshHint)
    parent = frame
    frame.status = text(18, 285, 352, "heading")
    frame.pageBack = button(372, 278, 30, "<", function() page = page-1 update() end)
    frame.pages = text(411, 285, 64)
    function frame.Top() legacy, page = nil, 1 end
    frame.pageNext = button(476, 278, 30, ">", function() page = page+1 update() end)
    for i=1,pageSize do frame.rows[i] = text(18, 313+(i-1)*26, 486) end
    frame.preview = button(16, 507, 160, labels.preview, function()
        legacy, page = nil, 1
        B.Preview()
    end)
    frame.confirm = button(181, 507, 160, labels.confirm, function()
        local macro = B.preview and B.preview.macro
        local classes, shortcut = B.preview and B.preview.classes, B.preview and B.preview.shortcut
        return B.Confirm((shortcut and not shortcut.id) or (macro and macro.create) or classes and #classes > 0)
    end)
    frame.undo = button(346, 507, 160, tr("Rückgängig", "Undo"), B.Undo)
    frame.undo:HookScript("OnEnter", function() frame.info:SetText(labels.undoHint) end)
    frame.undo:HookScript("OnLeave", refreshHint)
    if B.Keypad then B.Keypad.CreateMenu(frame, button) end
    if Project.client == "Forever" and NRF.DockToMenu and style.look then
        -- A page of the menu: it takes the menu's place and leads back to it.
        frame:SetHeight(618)
        frame.back = button(16, 580, 490, tr("Zurück zum Menü", "Back to the menu"), function()
            if InCombatLockdown() then NRF.Message(NRF.L["Bitte das Kampfende abwarten."]) return end
            frame:Hide()
            NRF.Toggle("bars")
        end)
    end
    B.window = frame
end

function B.Open(showLegacy)
    if InCombatLockdown() then NRF.Message(NRF.L["Bitte das Kampfende abwarten."]) return end
    if NRF.panel then NRF.panel:Hide() end
    if not frame then create() end
    page = 1
    profiles, legacy = B.Profiles(), showLegacy and 1 or nil
    B.preview, B.status = nil, nil
    if frame.back then NRF.DockToMenu(frame, 522, 618)
    else frame:SetScale(math.min(1, (UIParent:GetWidth()-20)/522, (UIParent:GetHeight()-20)/582)) end
    frame:Show()
    B.RefreshMenu()
end
end)
