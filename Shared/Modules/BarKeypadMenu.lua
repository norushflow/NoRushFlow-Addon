-- The keypad page of the assistant: "Automatic" fills everything at once, "Preview" shows the full list first and takes one
-- confirmation. The question after an update that changed the layout is here as well. All end in BarKeypad. There are no switches for single keys here.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local K, T = B.Keypad, B.Tartarus
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local text = {
    help = tr("Automatisch belegt Leiste 1 bis 3 sofort neu. „Rückgängig“ holt den Stand davor zurück.",
        "Automatic refills bars 1 to 3 at once. \"Undo\" brings back the bars from before."),
    replaces = tr("Leiste 1 bis 3 gehören der Automatik. „Rückgängig“ holt den Stand vor diesem Klick zurück.",
        "Bars 1 to 3 belong to Automatic. \"Undo\" brings back the bars from before this click."),
    later = tr("Vorgemerkt. Das Keypad wird nach dem Kampf belegt.", "Noted. The keypad is filled after combat."),
    follows = tr("Aktiv · neue Fähigkeiten ziehen nach", "Active · new abilities follow"),
    unused = tr("Noch nicht belegt", "Not filled yet"),
    old = tr("Bisherige Belegung, unverändert", "Earlier layout, unchanged"),
    only = tr("Den Leisten-Assistenten gibt es nur noch als Keypad. Deine Leisten und Tasten bleiben, wie sie sind, bis du umstellst.",
        "The action bar assistant is now the keypad only. Your bars and keys stay as they are until you switch."),
    trade = tr("Umstellen belegt Leiste 1 bis 3 neu. „Rückgängig“ im Keypad holt den alten Stand zurück.",
        "Switching refills bars 1 to 3. \"Undo\" in the keypad brings back the old bars."),
    failed = tr("Nicht möglich", "Not possible"),
}

local advanced = false
function K.Advanced() return advanced end

-- Rows do not wrap. Break long ones at their separators so that every reason stays readable.
local function split(rows)
    local out = {}
    for _, row in ipairs(rows) do
        local line
        for part in (row.."  ·  "):gmatch("(.-)  ·  ") do
            local joined = line and line.."  ·  "..part
            if joined and #joined > 78 then
                out[#out+1] = line
                line = "      "..part
            else line = joined or part end
        end
        out[#out+1] = line
    end
    return out
end

function K.Lines()
    local rows = {}
    if K.Keys.shown then return split(K.Keys.shown.rows) end
    if K.Keys.done then return split(K.Keys.done) end
    if K.reason then rows[1] = "!  "..K.Label(K.reason) end
    if K.wanted then rows[#rows+1] = text.later end
    local source = K.shown or K.report
    for _, row in ipairs(source and source.rows or {}) do rows[#rows+1] = row end
    if #rows == 0 and K.Active() then
        for _, line in ipairs(K.RouteLines()) do rows[#rows+1] = (line.reason and "!  " or "")..line.text end
    end
    return split(rows)
end

function K.Hint(frame)
    if K.Keys.shown or advanced then
        return tr("Ändert WoW-Tasten erst nach deiner Bestätigung. „Tasten zurück“ stellt nur diese Tasten wieder her.",
            "Changes WoW keys only after your confirmation. \"Undo keys\" restores only these keys.")
    end
    if K.shown and (K.shown.loses > 0 or next(K.shown.replace)) then return text.replaces end
    if B.OldMode() then return text.only end
    return frame.tartarus.hasForms and Project.client == "Forever" and B.labels.formsHint or text.help
end

local function status()
    if K.Keys.shown then return tr("Tastenbelegung", "Key bindings").."  ·  "..#K.Keys.shown.changes end
    if K.Keys.done then return tr("Tastenbelegung", "Key bindings") end
    if K.shown then return B.labels.preview.."  ·  "..#K.shown.expect.." "..tr("Plätze", "slots") end
    if K.reason then return text.failed end
    local report = K.report
    if report and report.undone then return B.labels.undone.."  ·  "..report.undone end
    if report then
        if (report.ok or report.untouched) and report.placed == 0 then return tr("Nichts belegt", "Nothing placed") end
        return report.ok and tr("Belegt und geprüft", "Filled and checked").."  ·  "..report.placed
            or tr("Abweichungen", "Deviations").."  ·  "..math.max(1, report.open)
    end
    return K.Active() and text.follows or B.OldMode() and text.old or text.unused
end

function K.CreateMenu(frame, button)
    -- Any other way on this page drops an open key list.
    local function other(run) return function() K.Keys.Clear() advanced = false if B.Page then B.Page.Drop() frame.Top() end run() end end
    frame.keypad = {
        automatic = button(16, 507, 160, tr("Automatisch", "Automatic"), other(function() K.Click() end)),
        preview = button(181, 507, 160, B.labels.preview, other(function() K.Preview() end)),
        undo = button(346, 507, 160, tr("Rückgängig", "Undo"), other(function()
            if B.Page then return B.Page.Undo() end
            -- An older single step of the keypad may still be open.
            if K.CanUndo() then K.Undo() else B.Undo() end
        end)),
        confirm = button(16, 540, 490, tr("Liste bestätigen und belegen", "Confirm list and fill"), function() K.Confirm() end),
        advanced = button(396, 540, 110, tr("Erweitert", "Advanced"), function()
            advanced = not advanced
            if B.Page then B.Page.Drop() end
            K.Keys.Clear()
            B.RefreshMenu()
        end),
        keys = button(16, 540, 250, tr("Keypad-Tastenbelegung übernehmen", "Take over keypad key bindings"), function() K.Keys.Preview() end),
        keysUndo = button(271, 540, 120, tr("Tasten zurück", "Undo keys"), function() K.Keys.Undo() end),
        keysConfirm = button(16, 540, 375, tr("Tastenbelegung jetzt ändern", "Change key bindings now"), function() K.Keys.Confirm() end),
    }
    frame.tartarus.options.role:HookScript("OnClick", function()
        K.shown, K.report, K.reason = nil, nil, nil
        K.Keys.Clear()
        B.RefreshMenu()
        K.Rethink()
    end)
    frame:HookScript("OnHide", function()
        K.shown, K.report, K.reason, advanced = nil, nil, nil, false
        K.Keys.Clear()
    end)
end

local function rebuilt(done)
    local ok, reason = K.Automatic()
    if reason == "combat" then print("NoRushFlow: "..text.later)
    elseif ok then print("NoRushFlow: "..done)
    elseif K.reason then print("NoRushFlow: "..K.Label(K.reason)) end
end
-- One question of the keypad at a time, each one once per login. `wanted` decides again before it is shown and before it does something.
local questions, offered, window = {
    -- After an update that changed the layout: until the bars are rebuilt, by this button or by a change of specialization.
    NORUSHFLOW_KEYPAD_REBUILD = {
        wanted = function() return K.Outdated() end,
        text = tr("Die Aktionsleisten-Belegung wurde aktualisiert. Einmal neu aufbauen.",
            "The action bar layout was updated. Rebuild it once."),
        accept = tr("Neu aufbauen", "Rebuild"), cancel = tr("Später", "Later"),
        done = tr("Leisten 1 bis 3 neu aufgebaut. „Rückgängig“ im Keypad holt den Stand davor zurück.",
            "Bars 1 to 3 rebuilt. \"Undo\" in the keypad brings back the bars from before."),
    },
    -- The default mode is gone (28.12.2026, zentrale #80). Said once per character. Without the click nothing changes.
    NORUSHFLOW_KEYPAD_ONLY = {
        wanted = function() return B.OldMode() end,
        text = text.only.."\n\n"..text.trade,
        accept = tr("Umstellen", "Switch"), cancel = tr("So lassen", "Keep as is"),
        done = tr("Leisten 1 bis 3 neu aufgebaut. „Rückgängig“ im Keypad holt den Stand davor zurück.",
            "Bars 1 to 3 rebuilt. \"Undo\" in the keypad brings back the bars from before."),
        shown = function() B.state.keypadOnly = true end,
    },
}, {}, nil
-- Another way settled the question while its window was open: it leaves. A different question in the same window stays.
function K.Withdraw()
    if not window or questions[window.name].wanted() then return end
    local open, name = window.frame, window.name
    window = nil
    if not Project.ShowDialog then return type(StaticPopup_Hide) == "function" and StaticPopup_Hide(name) end
    if not open or B.Call(open.IsShown, open) ~= true or B.Call(open.text.GetText, open.text) ~= questions[name].text then return end
    if open.Close then open.Close("withdrawn") else open:Hide() end
end
local function offer(name)
    local show, q = Project.ShowDialog or StaticPopup_Show, questions[name]
    if offered[name] or not StaticPopupDialogs or type(show) ~= "function" then return end
    offered[name] = true
    local function ask(tries)
        if not q.wanted() then return end
        local other = _G.NoRushFlowForeverDialog -- This window has room for one question. Another one is answered first.
        if B.Call(InCombatLockdown) ~= false or other and B.Call(other.IsShown, other) == true then
            return tries > 0 and C_Timer.After(5, function() ask(tries-1) end) -- Later than that: at the next login.
        end
        StaticPopupDialogs[name] = {
            text = q.text, button1 = q.accept, button2 = q.cancel,
            OnAccept = function() if q.wanted() then rebuilt(q.done) end end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        window = {name=name, frame=show(name)}
        if window.frame and q.shown then q.shown() end
    end
    ask(60)
end
function K.Offer() offer("NORUSHFLOW_KEYPAD_REBUILD") end
function K.OfferKeypad()
    if B.state.keypadOnly or not C_Timer or not C_Timer.After then return end
    C_Timer.After(4, function() offer("NORUSHFLOW_KEYPAD_ONLY") end)
end

function K.Layout(frame, on)
    for _, b in pairs(frame.keypad) do b:SetShown(on) end
    if not on then
        K.shown, K.report, K.reason, advanced = nil, nil, nil, false
        K.Keys.Clear()
    end
end

function K.Refresh(frame)
    local menu, enabled = frame.keypad, B.state.enabled and not K.busy or false
    menu.automatic:SetEnabled(enabled)
    menu.preview:SetEnabled(enabled)
    menu.undo:SetEnabled(enabled and (not B.OldMode() and K.CanUndo() or B.Layout().undo ~= nil and B.CanPlace()) or false)
    menu.confirm:SetShown(K.shown ~= nil)
    menu.confirm:SetEnabled(enabled and K.shown ~= nil)
    local keys = K.Keys.shown
    menu.advanced:SetShown(K.shown == nil)
    menu.advanced:SetEnabled(enabled)
    menu.keys:SetShown(K.shown == nil and advanced and not keys)
    menu.keys:SetEnabled(enabled)
    menu.keysUndo:SetShown(K.shown == nil and advanced and not keys)
    menu.keysUndo:SetEnabled(enabled and K.Keys.CanUndo())
    menu.keysConfirm:SetShown(keys ~= nil)
    menu.keysConfirm:SetEnabled(enabled and keys ~= nil and #keys.changes > 0)
    return status()
end
end)
