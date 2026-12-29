local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B, M = NRF.Bars, NRF.MacroTools
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local L = {
    clean = tr("NoRushFlow-/BuddyReport-Reste bereinigen", "Clean up NoRushFlow/BuddyReport leftovers"),
    all = tr("Alle Makros dieses Charakters löschen", "Delete all macros for this character"),
    restore = tr("Rückgängig", "Undo"),
    tab = tr("Öffne den Reiter für Charaktermakros und wähle eine Vorschau.", "Open the character macros tab and choose a preview."),
    api = tr("Makrozugriff nicht sicher. Nur Vorschau.", "Macro access uncertain. Preview only."),
    blocked = tr("Makroaktion gesperrt.", "Macro action blocked."),
    combat = tr("Im Kampf. Nur Vorschau.", "In combat. Preview only."),
    special = tr("Sonderleiste oder andere Leistenseite. Nur Vorschau.", "Special bar or another action page. Preview only."),
    cursor = tr("Cursor belegt oder nicht prüfbar. Nur Vorschau.", "Cursor occupied or unavailable. Preview only."),
    popup = tr("Makrodialog offen oder nicht prüfbar. Nur Vorschau.", "Macro dialog open or unavailable. Preview only."),
    clickMode = tr("Klickbindungen werden bearbeitet. Nur Vorschau.", "Editing click bindings. Preview only."),
    editor = tr("Makroauswahl oder Editor nicht prüfbar. Nur Vorschau.", "Cannot verify the selection or editor. Preview only."),
    editing = tr("Ungespeicherter Text. Die Vorschau zeigt gespeicherte Makros.", "Unsaved text. Preview shows saved macros."),
    identity = tr("Charakter oder Bereich nicht eindeutig.", "Cannot verify character or scope."),
    capture = tr("Sicherung gesperrt. Name, Text oder gewähltes Symbol nicht prüfbar.", "Cannot back up the name, text or selected icon safely."),
    slots = tr("Leistenplätze nicht vollständig prüfbar.", "Cannot verify all action slots."),
    bindings = tr("Tasten oder Klickbindungen nicht prüfbar.", "Cannot verify keys or click bindings."),
    bound = tr("Tasten- oder Klickbindung geschützt", "Key or click binding protected"),
    duplicate = tr("Namenskonflikt", "Name conflict"),
    unknown = tr("Herkunft nicht belegt", "Ownership unverified"),
    linked = tr("Noch verknüpft", "Still linked"),
    edited = tr("Text oder Symbol weicht ab", "Text or icon differs"),
    used = tr("Auf Leiste", "On action bar"),
    orphanPreview = tr("Verwaist", "Orphaned"),
    orphan = tr("Verwaist · löschen", "Orphaned · delete"),
    remove = tr("Löschen", "Delete"),
    present = tr("Schon vorhanden", "Already present"),
    full = tr("Zu wenig freie Makroplätze", "Not enough free macro slots"),
    noBackup = tr("Keine offene Sicherung", "No pending backup"),
    stale = tr("Daten geändert. Vorschau erneuern.", "Data changed. Refresh preview."),
    stopped = tr("Vorgang gestoppt. Makros und Sicherung prüfen.", "Stopped. Check macros and backup."),
    done = tr("Abgeschlossen", "Completed"),
    preview = tr("Vorschau", "Preview"),
    saved = tr("WoW speichert die Sicherung erst beim Ausloggen oder mit /reload auf dem Gerät. Sie stellt nur Makros wieder her. Leistenplätze bleiben leer.",
        "WoW saves the backup to disk on logout or /reload. It restores macros only. Action slots stay empty."),
    unsupported = tr("BuddyReport bleibt erhalten. Kein eigenes Format belegt.", "BuddyReport stays. No verified macro format."),
    summary = tr("%d Makros · %d ausgewählt · %d Leistenplätze", "%d macros · %d selected · %d action slots"),
    bar = tr("Leiste", "Bar"),
    confirm = tr("Reste löschen", "Delete leftovers"),
}
M.Text = L

local panel, plan, page
local events = CreateFrame("Frame")
local changes = {"UPDATE_MACROS", "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_DISABLED"}
local function slotName(slot, affected)
    for bar, offset in ipairs(B.offsets) do
        if slot > offset and slot <= offset+12 then
            affected[bar] = true
            return L.bar.." "..bar.." / "..(slot-offset)
        end
    end
    if affected.extra then affected.more = true else affected.extra = slot end
    return "#"..slot
end

local function draw(message)
    local p, lines, affected = panel, {}, {}
    local mode, book = plan and plan.mode, plan and plan.book
    local ready = plan and not plan.error and (#plan.targets > 0 or mode == "restore")
    p.title:SetText("NoRushFlow  ·  "..(book and book.owner.character or MACRO or ""))
    local warning = plan and plan.error and L[plan.error]
    if plan and plan.error == "slots" and plan.slotCheck then warning = warning.."  ·  "..plan.slotCheck end
    p.notice:SetText(message or warning or (not plan and M.Reset.what)
        or (mode == "clean" and L.unsupported) or L.restore)
    for _, row in ipairs(plan and plan.rows or {}) do
        local reason = row.reason
        if plan.error and reason ~= "duplicate" and reason ~= "bound"
            and (reason == plan.error or reason == "orphan" or reason == "restore") then
            reason = reason == "orphan" and "orphanPreview" or nil
        end
        lines[#lines+1] = reason and row.name.."   ·   "..L[reason] or row.name
        for i=1,#row.slots,3 do
            local names = {}
            for j=i,math.min(i+2, #row.slots) do names[#names+1] = slotName(row.slots[j], affected) end
            lines[#lines+1] = "     "..table.concat(names, "     ")
        end
    end
    p.all:SetText("|cffff6868"..L.all.."  ·  "..M.Reset.Count().."|r")
    local summary = ""
    if plan and plan.error and #plan.rows > 0 then summary = L.preview.."  ·  "..#plan.rows
    elseif book and not plan.error then summary = L.summary:format(#plan.rows, #plan.targets, 0) end
    p.summary:SetText(summary)
    local pages = math.max(1, math.ceil(#lines/#p.rows))
    page = math.max(1, math.min(page or 1, pages))
    for i, row in ipairs(p.rows) do row:SetText(lines[(page-1)*#p.rows+i] or "") end
    p.page:SetText(page.." / "..pages)
    p.back:SetEnabled(page > 1)
    p.next:SetEnabled(page < pages)
    p.confirm:SetShown(ready or false)
    p.confirm:SetText(mode == "restore" and L.restore or L.confirm)
    for _, k in ipairs({"clean","restore"}) do p.style.Select(p[k], mode == k) end
end

local function reset(message)
    plan, page = nil, 1
    draw(message)
end

local function preview(mode)
    plan, page = M.Preview(mode), 1
    draw()
end

local function confirm()
    if not plan then return end
    local current = plan
    plan = nil
    M.deleteDenied, M.createDenied = nil, nil -- A new click is a new attempt.
    local status, count = M.Confirm(current)
    reset(L[status].."  ·  "..count)
end

local function build(style)
    local p = CreateFrame("Frame", nil, MacroFrame, "BackdropTemplate")
    panel, p.style, p.rows = p, style, {}
    p:SetSize(510, 518)
    -- One row with Blizzard's window: the same top edge, a narrow seam.
    p:SetPoint("TOPLEFT", MacroFrame, "TOPRIGHT", 4, 0)
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    style.Window(p, 40)
    local function text(x, y, width, role)
        local fs = style.Text(p, role or "body")
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        return fs
    end
    local function button(x, y, w, label, action)
        local btn = style.Button(CreateFrame("Button", nil, p, "UIPanelButtonTemplate"))
        btn:SetPoint("TOPLEFT", x, -y)
        btn:SetSize(w, 27)
        btn:SetText(label)
        btn:SetScript("OnClick", action)
        return btn
    end
    local close = style.Close(CreateFrame("Button", nil, p, "UIPanelCloseButton"))
    close:ClearAllPoints()
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() p:Hide() end)
    p.title = text(16, 13, 440, "heading")
    p.clean = button(16, 49, 478, L.clean, function() preview("clean") end)
    p.all = button(16, 81, 478, L.all, function() reset(M.Reset.Click()) end)
    p.restore = button(16, 113, 478, L.restore, function()
        -- The backup of a whole deletion comes back at once, one of single leftovers is shown first.
        local stack = M.Reset.Stack()
        local last = stack and stack[#stack]
        if last and last.all then reset(M.Reset.Undo()) else preview("restore") end
    end)
    p.notice = text(18, 151, 474)
    p.summary = text(18, 193, 474, "heading")
    for i=1,7 do
        p.rows[i] = text(18, 197+i*23, 474)
        p.rows[i]:SetWordWrap(false)
    end
    p.back = button(16, 381, 34, "<", function() page = page-1 draw() end)
    p.page = text(62, 388, 78)
    p.next = button(142, 381, 34, ">", function() page = page+1 draw() end)
    text(18, 418, 474, "small"):SetText(L.saved)
    p.confirm = button(260, 473, 234, L.confirm, confirm)
    p:SetScript("OnShow", function()
        reset()
        for _, name in ipairs(changes) do events:RegisterEvent(name) end
    end)
    p:SetScript("OnHide", function()
        plan = nil
        for _, name in ipairs(changes) do events:UnregisterEvent(name) end
    end)
    p:Hide()
end

local function attach()
    if M.button or not MacroFrame or not NRF.Style then return end
    if B.Call(InCombatLockdown) ~= false then events:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    if MacroFrame.IsForbidden and MacroFrame:IsForbidden() then return end
    local style = (Project.client == "Forever" and Project.NativeMenu or Project.AuroraMenu)(NRF.Style)
    local button = style.Button(CreateFrame("Button", nil, MacroFrame, "UIPanelButtonTemplate"))
    M.button = button
    button:SetSize(188, 27)
    button:SetPoint("BOTTOMLEFT", MacroFrame, "TOPRIGHT", 4, 4)
    button:SetText("NoRushFlow  ·  "..L.preview)
    button:SetScript("OnClick", function()
        if panel and panel:IsShown() then panel:Hide() return end
        if B.Call(InCombatLockdown) ~= false then return end
        if not panel then build(style) end
        panel:Show()
    end)
    if Project.client == "Forever" then
        local f = MacroFrame
        local function place()
            if B.Call(InCombatLockdown) ~= false then return end
            local del, new = _G.MacroDeleteButton, _G.MacroNewButton
            local function measure(control, getter)
                if not control or B.Call(control.GetParent, control) ~= f or B.Call(control.IsForbidden, control) == true
                    or B.Call(control.IsShown, control) ~= true then return nil end
                return B.Call(control[getter], control)
            end
            local left, right = measure(del, "GetRight"), measure(new, "GetLeft")
            local y, z = measure(del, "GetBottom"), measure(new, "GetBottom")
            local h, k = measure(del, "GetHeight"), measure(new, "GetHeight")
            local text = GetLocale() == "deDE" and "Aufräumen" or "Cleanup"
            local label = button:GetFontString()
            button:SetText(text)
            local w = label and B.Call(label.GetUnboundedStringWidth or label.GetStringWidth, label)
            button:ClearAllPoints()
            if type(left) == "number" and type(right) == "number" and type(y) == "number"
                and type(z) == "number" and type(h) == "number" and type(k) == "number"
                and math.abs(y - z) < 1 and math.abs(h - k) < 1 and h >= 16 and h <= 32
                and type(w) == "number" and w > 0 and right - left >= math.max(60, w + 12) + 8 then
                local width = math.min(76, math.floor(right - left - 8))
                button:SetSize(width, h)
                button:SetPoint("RIGHT", new, "LEFT", -(right - left - width) / 2, 0)
            else
                button:SetText("NoRushFlow  ·  "..L.preview)
                button:SetSize(188, 27)
                -- Above the place of the cleanup window, never on it.
                button:SetPoint("BOTTOMLEFT", f, "TOPRIGHT", 4, 4)
            end
        end
        f:HookScript("OnShow", function()
            place()
            if C_Timer and C_Timer.After then C_Timer.After(0, function() if f:IsShown() then place() end end) end
        end)
        f:HookScript("OnSizeChanged", place)
        if type(f.ChangeTab) == "function" and hooksecurefunc then hooksecurefunc(f, "ChangeTab", place) end
        place()
    end
    events:UnregisterEvent("ADDON_LOADED")
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
end

events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "Blizzard_MacroUI" then attach() end
    elseif event == "PLAYER_REGEN_ENABLED" then attach()
    elseif plan then reset(event == "PLAYER_REGEN_DISABLED" and L.combat or L.stale) end
end)
events:RegisterEvent("ADDON_LOADED")
attach()
end)
