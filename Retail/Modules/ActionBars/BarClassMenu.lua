local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B, M = NRF.Bars, NRF.MacroTools
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local hints = {
    leap=tr("Taste · Springt sofort zum Mauszeiger. Freie Landestelle wählen. Der Aufprall trifft Gegner.",
        "Key · Leap straight to the cursor. Aim for clear ground. Landing hits nearby enemies."),
    B=tr("Beim Tastendruck sofort am Mauszeiger, auch in Bewegung. Kein zweiter Klick.",
        "Press once, even while moving. Takes effect at the cursor immediately. No second click."),
    S=tr("Beim Tastendruck sofort an deinem eigenen Standort.", "Press once to place it right where you stand."),
    Z=tr("Nur auf dein gewähltes lebendes gegnerisches Ziel.", "Only affects your selected living enemy."),
    P=tr("Nur auf deinen feindlichen Fokus.", "Only affects your hostile focus."),
    PF=tr("Nur auf deinen freundlichen Fokus.", "Only affects your friendly focus."),
    MO=tr("Beim Tastendruck nur auf den lebenden Gegner unter der Maus, auch in Bewegung. Sonst passiert nichts.",
        "Press once, even while moving. Only affects a living enemy under the mouse. No fallback."),
    FH=tr("Ein Tastendruck, auch in Bewegung. Nur auf lebende Verbündete unter der Maus. Kein Ausweichziel.",
        "Press once, even while moving. Only affects a living ally under the mouse. No fallback."),
    MT=tr("Auf den lebenden Gegner unter der Maus, sonst auf dein gewähltes gegnerisches Ziel.",
        "Affects the living enemy under the mouse, otherwise your selected enemy."),
    H=tr("Heilt den Verbündeten unter der Maus, sonst dein freundliches Ziel, sonst dich selbst.",
        "Heals the ally under the mouse, otherwise your friendly target, otherwise you."),
    FT=tr("Auf den lebenden Verbündeten unter der Maus, sonst auf dein gewähltes freundliches Ziel.",
        "Affects the living ally under the mouse, otherwise your selected ally."),
    BF=tr("Auf den lebenden Verbündeten unter der Maus, sonst auf dein freundliches Ziel, sonst auf dich selbst.",
        "Affects the living ally under the mouse, otherwise your friendly target, otherwise you."),
    TOT=tr("Auf den toten Verbündeten unter der Maus, sonst auf dein gewähltes totes freundliches Ziel.",
        "Affects the dead ally under the mouse, otherwise your selected dead ally."),
    reagent=tr("Benötigt Blendungspulver.", "Requires Blinding Powder."),
}
local clickHints = {
    leap=tr("Klick · Öffnet den Zielkreis. Klicke auf den Boden, um zu springen. Der Aufprall trifft Gegner.",
        "Click · Show the targeting circle, then click the ground to leap. Landing hits nearby enemies."),
    B=tr("Klick öffnet den Zielkreis. Mit dem zweiten Klick den Ort wählen.",
        "Click to show the targeting circle. Click the ground to choose the spot."),
    MO=tr("Klick wirkt nur auf den ausgewählten lebenden Gegner, auch in Bewegung. Kein Mouseover.",
        "Click to cast on your selected living enemy only, even while moving. No mouseover."),
    FH=tr("Klick wirkt nur auf das ausgewählte lebende freundliche Ziel, auch in Bewegung. Kein Mouseover.",
        "Click to cast on your selected living ally only, even while moving. No mouseover."),
}
clickHints.BF=tr("Klick wirkt auf dein gewähltes freundliches Ziel, sonst auf dich selbst.",
    "Click to cast on your selected friendly target, otherwise on yourself.")
local notices = {
    classRoom=tr("Kein freier Makroplatz, normaler Zauber bleibt", "No free macro slot, normal spell stays"),
    classBook=tr("Zauberbuch nicht sicher prüfbar.", "Cannot verify the spellbook."),
    classRank=tr("Der Zaubername ändert sich mit Rang 2. Bis dahin den normalen Zauber nutzen.",
        "The spell name changes at rank 2. Use the regular spell until then."),
    classSpace=tr("Ein leeres Extra wählen. Bei Keypad geht auch ein Platz mit + rechts von G.",
        "Choose an empty Extra. In Keypad you can also use a + slot to the right of G."),
    classCreate=tr("Anlage gesperrt oder unbestätigt. Makroliste prüfen.", "Creation blocked or unverified. Check your macros."),
    classPlace=tr("Platzierung nicht verfügbar. Nur Vorschau.", "Placement unavailable. Preview only."),
    classSwap=tr("Tritt auf diesem Platz an die Stelle des normalen Zaubers. Rückgängig bringt ihn zurück.",
        "Takes the place of the normal spell on this slot. Undo brings it back."),
    classFull=tr("Zu wenig freie Makroplätze. Nichts angelegt.", "Not enough free macro slots. Nothing created."),
    classBatchDone=tr("Makros auf der Leiste. Rückgängig bringt die normalen Zauber zurück.",
        "Macros placed. Undo brings the normal spells back."),
    classUnplaced=tr("Makro angelegt. Platzierung nicht bestätigt. Leiste prüfen.", "Macro created. Placement unconfirmed. Check the bar."),
    classReady=tr("Makro auf der Leiste. Rückgängig erhält das Makro.", "Macro placed. Undo keeps the macro."),
    classAuto=tr("Auto Extra ist aus. Makros einzeln prüfen und bestätigen. Bei Klickplätzen Ziel oder Bodenposition wählen.",
        "Auto Extra is off. Review each macro before confirming. Click slots use your target or a second click on the ground."),
}
local choose = tr("Variante wählen. Den normalen Zauber kannst du weiter nutzen.", "Choose a variant. Your regular spell stays available.")
local create = tr("Erstellen + platzieren", "Create + place")
local reuse = tr("Wiederverwenden + platzieren", "Reuse + place")
local automatic = tr("Auto Extra", "Auto Extra")
local batchText = tr("Alle Zauber auf der Leiste ersetzen · ", "Replace all spells on the bar · ")
local batchConfirm = tr("Gezeigte Makros anlegen + ersetzen", "Create + replace the listed macros")
local slotsText = tr("Freie Makroplätze: ", "Free macro slots: ")
local needText = tr(" · benötigt: ", " · needed: ")
-- Several macros of one spell differ only in their target.
local tags = {S=tr("selbst", "self"), Z=tr("Ziel", "target"), P=tr("Fokus", "focus"), PF=tr("Fokus", "focus"),
    MO=tr("Maus", "mouse"), B=tr("Boden", "ground")}

local function hintFor(option, variant)
    local key = option and option.click and clickHints[variant.hint or variant.kind] and "click"
    if key then return clickHints[variant.hint] or clickHints[variant.kind] end
    if variant.hint and hints[variant.hint] then return hints[variant.hint] end
    if variant.use == "replace" and variant.kind == "MO" then return hints.MT end
    if variant.use == "replace" and variant.kind == "FH" then return hints.FT end
    return hints[variant.kind]
end

function B.ClassNotice(reason)
    return notices[reason] or (M and M.Text and M.Text[reason])
end

local function position(place)
    if place.key then return B.Tartarus.Caption(place.key) end
    for bar, offset in ipairs(B.offsets) do
        if place.slot > offset and place.slot <= offset+12 then
            return M.Text.bar.." "..bar.." / "..(place.slot-offset)
        end
    end
end

local function build(frame)
    local style = frame.style
    local p = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    local rows = 0
    for _, v in ipairs(B.ClassVariants()) do if v.use ~= "none" then rows = rows+1 end end
    rows = math.ceil(rows/2)
    -- The lower half moves down with the number of rows. Up to two rows need no extra room.
    local down = math.max(0, rows-2)*27
    frame.suggestions, p.choices = p, {}
    p:SetSize(474, 504+down)
    p:SetPoint("CENTER")
    p:SetFrameLevel(frame:GetFrameLevel()+15)
    p:EnableMouse(true)
    style.Window(p, 40)
    local close = style.Close(CreateFrame("Button", nil, p, "UIPanelCloseButton"))
    close:ClearAllPoints()
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() p:Hide() end)
    local function label(y, role)
        local text = style.Text(p, role or "body")
        text:SetPoint("TOPLEFT", 18, -y)
        text:SetWidth(430)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        return text
    end
    local function button(x, y, w, action)
        local b = style.Button(CreateFrame("Button", nil, p, "UIPanelButtonTemplate"))
        b:SetPoint("TOPLEFT", x, -y)
        b:SetSize(w, 27)
        b:SetScript("OnClick", action)
        return b
    end
    label(12, "heading"):SetText(frame.classMacros:GetText())
    p.hint, p.status = label(126+down), label(250+down, "small")
    p.body = B.Tartarus.MacroText(p, 190+down, 438)
    p.explain = label(349+down, "small")
    p.explain:SetText(notices.classAuto)
    local current, selected, slot, batch
    local function display(i, option, preferred)
        current, selected, batch = option, i, nil
        p.body.source = option and option.body or ""
        p.body:SetText(p.body.source)
        local variant = option and B.ClassVariants()[i]
        p.hint:SetText(variant and hintFor(option, variant)..(variant.reagent and " "..hints.reagent or "") or choose)
        local places = B.ClassSlots(false, option)
        local place = option and option.slot and option or preferred or places[1]
        slot = place and place.slot
        p.slot:SetText(place and position(place)..(#places > 1 and "  >" or "") or "–")
        p.slot:SetEnabled(#places > 1)
        p.status:SetText(option and option.entry and position(option).."  →  "..option.entry.name
                ..(option.before and "\n"..notices.classSwap or "")
            or B.ClassNotice(option and option.reason) or (not place and notices.classSpace or ""))
        if B.state.profile=="tartarus" and B.ShortcutVariant and i then
            local T=B.Tartarus
            local variant,index=B.ShortcutVariant("SHIFT-7",T.Role())
            if index==i and variant then
                local dest=T.Resolve("SHIFT-7")
                local used=dest and B.Read(dest)
                local why=dest and (B.state.protected[dest] or T.Reserved(dest,"SHIFT-7",true)) and tr("geschützt","protected")
                    or (used and used.kind~="empty" and tr("belegt","occupied"))
                if why then
                    p.status:SetText("Shift+7 · "..why.." · "..tr("Bleibt erhalten.","Kept."))
                end
            end
        end
        p.create:SetText(option and option.id and reuse or create)
        p.create:SetEnabled(option and option.entry ~= nil or false)
        for k, b in ipairs(p.choices) do style.Select(b, k == i) end
        p.auto:SetText(automatic.."  ·  "..NRF.L[B.state.classAuto and "AN" or "AUS"])
        p.auto:SetEnabled(false)
        style.Select(p.auto, B.state.classAuto)
    end
    for i=1,#B.ClassVariants() do
        p.choices[i] = button(18, 51, 216, function()
            -- A replacement goes to its normal spell first, everything else to the slot already shown.
            local option = B.ClassProposal(i)
            if slot and not (option and option.before) then option = B.ClassProposal(i, slot) end
            display(i, option)
        end)
    end
    p.slot = button(18, 300+down, 154, function()
        local places = B.ClassSlots(false, current)
        for k, place in ipairs(places) do
            if place.slot == slot and #places > 1 then
                local nextSlot = places[k % #places+1].slot
                display(selected, selected and B.ClassProposal(selected, nextSlot), places[k % #places+1])
                break
            end
        end
    end)
    p.create = button(182, 300+down, 274, function()
        if batch then
            local shown = batch
            batch = nil
            p.create:SetEnabled(false)
            local placed, count, reason = B.ConfirmClassBatch(shown)
            p:Refresh()
            p.status:SetText(count.."/"..#shown.list.." · "..(placed and notices.classBatchDone
                or B.ClassNotice(reason) or notices.classPlace))
            return
        end
        if not current or not current.entry or not p:IsShown() or not frame:IsShown() then return end
        local preview = current
        current = nil
        p.create:SetEnabled(false)
        local placed, reason = B.ConfirmClass(preview)
        p:Refresh()
        p.status:SetText(placed and notices.classReady or B.ClassNotice(reason) or notices.classPlace)
        if not placed then p.body.source = preview.body p.body:SetText(preview.body) end
    end)
    p.auto = button(18, 420+down, 438, function()
        if not p:IsShown() or not frame:IsShown() then return end
        B.SetClassAutomatic(not B.state.classAuto)
    end)
    -- First press lists every replacement, only the create button confirms the list.
    p.batch = button(18, 454+down, 438, function()
        if not p:IsShown() or not frame:IsShown() then return end
        display()
        local shown = B.ClassBatch()
        local lines = {}
        for _, option in ipairs(shown.list) do
            lines[#lines+1] = position(option).." "..option.spell
        end
        p.body.source = table.concat(lines, " · ")
        p.body:SetText(p.body.source)
        p.hint:SetText(notices.classSwap)
        p.status:SetText((shown.reason and B.ClassNotice(shown.reason).."\n" or "")
            ..(shown.free and slotsText..shown.free..needText..shown.need or ""))
        if shown.reason or #shown.list == 0 then return end
        batch = shown
        p.create:SetText(batchConfirm)
        p.create:SetEnabled(true)
    end)
    p:SetScript("OnHide", function() current, batch = nil, nil end)
    function p:CheckClick(buttons, stale)
        if not current or not current.click or current.before then return end
        local b = buttons[current.key]
        if not b.allowed or not B.Layout().links[current.key] or B.state.protected[current.slot]
            or not M.Equal(b.displayed, current.link) then self:Refresh(stale) end
    end
    function p:Refresh(status)
        display()
        local options, problem = B.ClassChoices()
        local shown, twins = 0, {}
        for _, option in pairs(options) do twins[option.spell] = (twins[option.spell] or 0)+1 end
        for i, b in ipairs(self.choices) do
            local option = options[i]
            b:SetShown(option ~= nil)
            local tag = option and twins[option.spell] > 1 and tags[option.kind]
            b:SetText(option and option.spell..(tag and " · "..tag or "") or "")
            if option then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 18+(shown%2)*222, -(51+math.floor(shown/2)*27))
                shown = shown+1
            end
        end
        local count = 0
        for i in pairs(options) do
            local places = B.ClassSlots(false, options[i])
            if places[1] and places[1].before then count = count+1 end
        end
        self.batch:SetText(batchText..count)
        self.batch:SetEnabled(count > 0)
        if not next(options) then self.hint:SetText(B.ClassNotice(problem) or tr("Keine passende Fähigkeit", "No suitable ability")) end
        if status and status ~= "" then self.status:SetText(status) end
    end
end

function B.ClassMacros(frame)
    if not M or B.Blocked() or not B.ClassVariants() then return end
    if not frame.suggestions then build(frame) end
    frame.suggestions:Refresh()
    frame.suggestions:Show()
end
end)
