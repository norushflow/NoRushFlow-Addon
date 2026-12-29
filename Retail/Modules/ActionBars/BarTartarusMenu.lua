local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus
local L
function T.Labels(labels, tr)
    L = labels
    L.calibrate = tr("Markierung zeigt den Platz dieser Taste.", "The highlight shows the slot of this key.")
    L.binding = tr("Keine passende Leistentaste", "No matching action bar key")
    L.bound = tr("Taste zugewiesen", "Key assigned")
    L.editingBar = tr("Leisten- oder Tastenbearbeitung beenden", "Exit Edit Mode or Quick Keybind Mode")
    L.buff = tr("Buff", "Buff")
    L.bearPage = tr("Bär", "Bear")
    L.catPage = tr("Katze", "Cat")
    L.moonPage = tr("Mondkin", "Moonkin")
    L.stealthPage = tr("Verstohlenheit", "Stealth")
    L.basePage = tr("Normal", "Normal")
    L.formsHint = tr("Gestalt wählen. Vorschau und Bestätigung in Normalgestalt.",
        "Select a form. Preview and confirm in your normal form.")
    L.buffHint = tr("Freie Buff-Plätze werden von rechts nach links belegt.", "Free buff slots fill from right to left.")
    L.clickName = tr("Klickplatz %d", "Click slot %d")
    L.noClicks = tr("Rechts von G ist kein weiterer Platz sichtbar.", "No other slots are visible to the right of G.")
    L.ambiguous = tr("Taste nicht eindeutig", "Ambiguous key binding")
    L.hidden = tr("Platz nicht sichtbar", "Slot is not visible")
    L.faded = tr("Leiste ausgeblendet", "Bar faded out")
    L.geometry = tr("Position nicht lesbar", "Cannot read slot position")
    L.mismatch = tr("Taste und Platz stimmen nicht überein", "Key and slot do not match")
    L.invalidSlot = tr("Kein normaler Leistenplatz", "Not a standard bar slot")
    L.redirected = tr("Taste wird umgeleitet", "Key is redirected")
    L.own = tr("Von NoRushFlow belegt", "Filled by NoRushFlow")
    L.yours = tr("Von dir belegt, bleibt so", "Filled by you, stays")
    L.byHand = tr("Von Hand geändert, bleibt so. Automatisch gibt den Platz wieder frei, wenn er leer ist.",
        "Changed by hand, stays. Automatic releases the slot once it is empty.")
    L.waiting = tr("Leer, wird mit Automatisch belegt", "Empty, Automatic fills it")
    L.stays = tr("bleibt so", "stays")
    L.position = tr("F zuerst, G an zweiter Stelle", "F must be first, G second")
    L.changedSlot = tr("Platz geändert. Neu verknüpfen.", "Slot changed. Link again.")
    L.duplicate = tr("Platz schon verknüpft", "Slot already linked")
    L.rowConflict = tr("Pro Reihe eine eigene Leiste", "Use a separate bar for each row")
    L.control = tr("Kontrolle (Ersatz)", "Control (fallback)")
    L.stealth = tr("Aus Verstohlenheit", "From Stealth")
    L.noPreset = tr("Keine passende Standardrotation", "No matching default rotation")
    L.macroMissing = tr("Charaktermakro fehlt", "Character macro missing")
    L.macroDiff = tr("Makrotext weicht von der Vorlage ab", "Macro text differs from preset")
    L.macroUnverified = tr("Makro nicht eindeutig prüfbar", "Cannot verify character macro")
    L.noSecond = tr("Keine Heilrotation für F verfügbar", "No healing rotation paired with F")
    L.unknown = tr("Rolle wählen", "Choose role")
    L.autoRole = tr("Rolle im Spiel", "Game role")
    L.tank = tr("Tank", "Tank")
    L.other = tr("Kein Tank", "Non-tank")
    L.free = tr("Frei wählbar", "Configurable")
    L.core = tr("Kernfähigkeit", "Core ability")
    L.def = tr("Schutz", "Defence")
    L.kick = tr("Unterbrechen", "Interrupt")
    L.stun = tr("Betäubung", "Stun")
    L.move = tr("Bewegung", "Movement")
    L.taunt = tr("Spott", "Taunt")
    L.util = tr("Nutzzauber", "Utility")
    L.second = tr("Heilrotation", "Healing rotation")
    L.macroTab = tr("Makrofenster schließen, dann neue Vorschau", "Close the macro window, then preview again")
    L.asMacro = tr("Makro", "Macro")
    L.missing = tr("Keine passende Fähigkeit", "No suitable ability")
    L.area = tr("Fläche", "Area")
    L.click = tr("Klickleiste", "Click bar")
    L.suggest = tr("Nur Vorschlag", "Suggestion only")
    L.summary = tr("Änderungen %d  ·  Hinweise %d", "Changes %d  ·  Notes %d")
    L.macro = tr("Heilmakro", "Heal macro")
    L.create = tr("Bestätigen + Makro", "Confirm + macro")
    L.noHeal = tr("Keine passende Einzelheilung", "No suitable single-target heal")
    L.classBook = B.ClassNotice("classBook")
    L.target = tr("Im Stehen einmal drücken. Heilt Verbündete unter der Maus, sonst das freundliche Ziel, sonst dich.",
        "Press once while standing still. Friendly mouseover, then friendly target, otherwise yourself.")
    L.retain = tr("Rückgängig entfernt das Makro nur von der Leiste.", "Undo removes the macro from the bar only.")
end

-- What a slot holds, for the marks and the hints. Something NoRushFlow placed itself is never called locked.
local function slotState(slot)
    local action, lock = B.Read(slot), B.state.protected[slot]
    if B.Keypad and B.Keypad.Own(slot) and lock ~= true then return " =", L.own end
    if not action then return lock and " X" or "", lock and L.protected or L.unreadable end
    if action.kind ~= "empty" then return lock and " X" or "", L.yours end
    if lock == "changed" then return " X", L.byHand end
    if lock then return " X", L.protected end
    return "", L.empty
end

local function caption(key)
    if T.clickIndex[key] then return L.clickName:format(T.clickIndex[key]) end
    return (key:gsub("^SHIFT%-", "Shift+"))
end
T.Caption = caption

-- A spell that only turns into its macro counts as one change too.
function T.Changes(plan)
    local count, listed = #plan.changes, {}
    for _, change in ipairs(plan.changes) do listed[change] = true end
    for _, item in ipairs(plan.items) do if item.macro and not listed[item] then count = count+1 end end
    return count
end

function T.Lines(plan, describe)
    local changes, rest = {}, {}
    local dps={}
    for _,row in ipairs(plan.dps and plan.dps.actions or {}) do dps[row.key]=true end
    local function rotation(item)
        if item.key~="F" or item.reason~="missing" then return end
        return plan.dpsReason and L[plan.dpsReason] or plan.dps and plan.dps.full and B.ClassNotice("classRoom")
    end
    for _, item in ipairs(plan.items) do
        local key, action = item.key, item.after or item.suggestion
        local purpose = action and action.category or item.purpose
        if purpose == "direct" then purpose = "heal" end
        local form = item.formPage == 9 and L.bearPage or item.formPage == 7 and L.catPage
        local prefix = (form and (form.." · ") or "")..caption(key).."  ·  "..L[purpose].."     "
        if item.shortcut then
            local reason = item.detail and B.ClassNotice(item.detail) or L[item.reason]
            local suffix = item.reason and ("  ·  "..(reason or L.manual)) or ""
            local mark = item.after and B.Same(item.before,item.after) and "=  " or ""
            table.insert(changes,1,caption(key).."  ·  "..mark..item.shortcut..suffix)
        elseif action then
            local value = item.macro and item.macro.spell.."  ·  "..L.asMacro.." "..item.macro.name
                or action.dpsRole and B.DPSPlacement and B.DPSPlacement.RoleName(action.dpsRole) or describe(action)
            if item.macroNote then value = value.."  ·  "..(B.ClassNotice(item.macroNote) or L.manual) end
            value = value..(action.area and "  ·  "..L.area or "")
            if action.stealth then value = value.."  ·  "..L.stealth end
            if item.suggestion then
                rest[#rest+1] = prefix..L.suggest.."  ·  "..value
            elseif item.macro then
                changes[#changes+1] = prefix..describe(item.before).."  →  "..value
            elseif B.Same(item.before, action) or (item.before.kind == "spell" and item.before.id == action.override) then
                rest[#rest+1] = prefix.."=  "..value
            else
                changes[#changes+1] = prefix..describe(item.before).."  →  "..value
            end
        elseif not dps[key] and item.reason ~= "unconfirmed" then
            rest[#rest+1] = item.reason == item.purpose and caption(key).."  ·  "..L[item.reason] or prefix..(rotation(item) or L[item.reason])
        end
    end
    for _, line in ipairs(rest) do changes[#changes+1] = line end
    for _, name in ipairs(plan.clicks) do
        changes[#changes+1] = L.click.."  ·  "..L.suggest.."  ·  "..name
    end
    if #changes == 0 then changes[1] = L.unconfirmed end
    return changes
end

function T.CreateMenu(frame, button, text, refreshHint)
    local panel = frame.tartarus
    local marker = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    marker:SetFrameStrata("TOOLTIP")
    marker:EnableMouse(false)
    marker:SetBackdrop({edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=3})
    marker:SetBackdropBorderColor(1, .8, .15, 1)
    marker:Hide()
    panel:SetScript("OnHide", function() marker:Hide() panel.hover = nil end)
    local function highlight(rect)
        local scale = B.Call(UIParent.GetEffectiveScale, UIParent)
        if not rect or not B.Number(scale) or scale <= 0 then return false end
        marker:ClearAllPoints()
        marker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", rect.x/scale-2, rect.y/scale-2)
        marker:SetSize(rect.w/scale+4, rect.h/scale+4)
        marker:Show()
        return true
    end
    local function leave()
        marker:Hide()
        refreshHint()
    end
    panel.keys, panel.options, panel.clicks, panel.formTabs = {}, {}, {}, {}
    panel.formPage = 0
    for i, form in ipairs({0,9,7}) do
        local chosen=form
        panel.formTabs[chosen]=button(297+(i-1)*70, 92, 67, "", function()
            panel.formPage=chosen
            B.RefreshMenu()
        end)
        panel.formTabs[chosen]:Hide()
    end
    panel.shiftTitle=text(18, 129, 25, "small")
    panel.shiftTitle:SetText("2")
    panel.formTitle=text(5, 161, 36, "small")
    for r, keys in ipairs(T.rows) do
        local keyRow=r
        local y = 124+(r-1)*32
        if r==3 then text(18, y+5, 24, "heading"):SetText("3") end
        for i, key in ipairs(keys) do
            local b = button(42+(i-1)*67, y, 62, caption(key), function(self, mouse)
                if keyRow==2 and panel.formPage~=0 then
                    if mouse=="RightButton" and self.formToggle then
                        T.ToggleFormProtection(key,panel.formPage,self.formSlot,self.formStatus)
                    end
                    return
                end
                T.Calibrate(key, mouse == "RightButton")
            end)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
            b:HookScript("OnEnter", function()
                if keyRow==2 and panel.formPage~=0 then
                    marker:Hide()
                    local _,status,action=T.FormCell(key,panel.formPage)
                    local title=panel.formPage==9 and L.bearPage or L.catPage
                    local name=action and (action.name or action.kind=="spell" and B.SpellName(action.id))
                    frame.info:SetText(title.." · "..caption(key).." · "..(L[status] or L.unreadable)
                        ..(name and " · "..name or ""))
                    return
                end
                local link, rect, reason, stage = T.Find(key)
                local purpose = T.Purpose(key, T.Role())
                if link and B.preview and B.preview.tartarus then
                    for _, item in ipairs(B.preview.items) do
                        local action = item.after or item.suggestion
                        if item.key == key and action then
                            purpose = action.category == "direct" and "heal" or action.category
                            break
                        end
                    end
                end
                local tip = caption(key).."  ·  "..L[purpose]..(stage and " ["..stage.."]" or "")
                if not link or not highlight(rect) then
                    marker:Hide()
                    frame.info:SetText(tip.."  ·  "..L[reason or "geometry"])
                    return
                end
                local _, status = slotState(link.slot)
                if status == L.protected and (key == "F" or key == "G") then status = L.waiting end
                frame.info:SetText(tip.."  ·  "..status.."  ·  "..L.calibrate)
            end)
            b:HookScript("OnLeave", leave)
            panel.keys[key] = b
        end
    end
    panel.lower = text(18, 272, 350, "small")
    function panel:RecheckHover()
        local b = self.hover
        if not b then return end
        if not b:IsShown() or not NRF.MacroTools.Equal(b.seen, b.displayed) then
            marker:Hide()
            frame.info:SetText(L.changedSlot)
        elseif b.displayed then
            highlight(b.rect)
        end
    end
    for i, key in ipairs(T.clickKeys) do
        local main = i <= 5
        local x, y, w = main and 42+(i+1)*67 or 310+(i-6)*39, main and 188 or 249, main and 62 or 35
        local b = button(x, y, w, tostring(i+2), function(self, mouse)
            if not self:IsShown() or not self.allowed then return end
            if panel.hover == self and not NRF.MacroTools.Equal(self.seen, self.displayed) then
                return B.ResetPreview("changedSlot")
            end
            T.Calibrate(key, mouse == "RightButton", self.displayed)
        end)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
        b:HookScript("OnEnter", function()
            local link, rect, reason = T.Find(key)
            panel.hover, b.seen = b, b.displayed
            local title = caption(key).."  ·  "
            if not link or not NRF.MacroTools.Equal(link, b.displayed) or not highlight(rect) then
                marker:Hide()
                frame.info:SetText(title..(L[reason] or L.changedSlot))
                return
            end
            local action = B.Read(link.slot)
            local mark, state = slotState(link.slot)
            local hint = (mark == " =" or not action or action.kind ~= "empty" or state == L.byHand) and state
                or B.state.protected[link.slot] and L.protected or T.Reserved(link.slot, key, true) and L.protected
                or B.Layout().links[key] and L.extra or L.empty
            frame.info:SetText(title..hint)
        end)
        b:HookScript("OnLeave", function()
            panel.hover, b.seen = nil, nil
            leave()
        end)
        panel.clicks[key] = b
    end
    local function option(key, x, y, width)
        panel.options[key] = button(x, y, width, "", function() T.Cycle(key) end)
    end
    option("role", 16, 219, 160)
    panel.options.role:HookScript("OnEnter", function()
        frame.info:SetText(L[T.Role()].."   ·   F  "..L.rotation.."   ·   G  "..L.second)
    end)
    panel.options.role:HookScript("OnLeave", refreshHint)
    option("macro", 181, 219, 160)
    option("click", 346, 219, 160)
    option("SHIFT-1", 16, 249, 142)
    option("SHIFT-2", 163, 249, 142)
    panel.legend = text(315, 255, 191, "small")
    -- One pinned detail for key 3, separate from the paginated list above it.
    panel.macroDivider = frame.style.Divider(panel)
    panel.macroDivider:SetPoint("TOPLEFT", 18, -382)
    panel.macroDivider:SetWidth(486)
    panel.summary = text(18, 388, 486, "heading")
    panel.target = text(18, 408, 486, "small")
    panel.target:SetWordWrap(true)
    panel.body = T.MacroText(panel, 450, 486)
end

function T.MacroText(parent, y, width)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetPoint("TOPLEFT", 18, -y)
    box:SetSize(width, 50)
    box:SetMultiLine(true)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetAutoFocus(false)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(self.source or "") end
    end)
    return box
end

local function refreshClicks(frame)
    local panel, config = frame.tartarus, B.Layout()
    local clicks, reason, anchor, stage = T.ClickRow()
    for i, key in ipairs(T.clickKeys) do
        local b, item = panel.clicks[key], clicks[key]
        b:SetShown(i <= 5 or item ~= nil)
        b.allowed, b.displayed, b.rect = false, nil, nil
        b:SetText(tostring(i+2))
        b:SetEnabled(false)
        frame.style.Select(b, false)
        if item then
            local link, _, problem = T.FindClick(key, clicks)
            local slot = item.link.slot
            local live = link and B.Read(slot)
            local linked = config.links[key] ~= nil
            local reserved = T.Reserved(slot, key, true)
            local protected = B.state.protected[slot] or reserved
            local free = live and live.kind == "empty"
            local mark = problem and problem ~= "bound" and "!" or slotState(slot) == " =" and "=" or (not free or protected) and "X" or linked and "M" or "+"
            b.allowed = B.state.enabled and (free and not reserved and (not protected or linked)
                or linked and problem == "changedSlot" and T.CanUnlinkClick(key)) or false
            b.displayed, b.rect = link, item.rect
            b:SetText((i+2)..mark)
            b:SetEnabled(b.allowed and not B.Keypad)
            frame.style.Select(b, linked and link ~= nil)
        end
    end
    panel:RecheckHover()
    local warning = reason and (anchor or "F/G")..(stage and " ["..stage.."]" or "").."  ·  "..L[reason]
    panel.lower:SetText(next(clicks) and "" or warning or L.noClicks)
    local extended
    for i=6,#T.clickKeys do if clicks[T.clickKeys[i]] then extended=true break end end
    panel.legend:SetShown(not extended)
    panel.legend:SetText(next(clicks) and "+ "..L.empty.."  = NoRushFlow  X "..L.stays or L[T.Role()])
    return reason
end

local refreshPending,refreshingForms
function T.QueueClicks()
    if refreshingForms or refreshPending or not Project.TartarusOpen or not Project.TartarusOpen() or not C_Timer or not C_Timer.After then return end
    refreshPending = true
    C_Timer.After(.3, function()
        refreshPending = nil
        if not Project.TartarusOpen() then return end
        local window = B.window
        if window.tartarus.hasForms then
            refreshingForms=true
            B.RefreshMenu()
            refreshingForms=nil
        else
            refreshClicks(window)
        end
        if window.suggestions and window.suggestions:IsShown() then
            window.suggestions:CheckClick(window.tartarus.clicks, L.stale)
        end
    end)
end

-- Only the five visual slots immediately after F/G are automatically populated.
-- Known, manually cast buffs only; no items, cooldowns or damage spells.
local buffs = ({
    Retail={
        WARRIOR={6673}, PALADIN={465,317920,32223,183435},
        ROGUE={315584,2823,8679,3408,5761,381637}, PRIEST={21562},
        SHAMAN={33757,318038,382021,192106,52127,974}, MAGE={1459},
        WARLOCK={5697}, DRUID={1126}, EVOKER={364342},
    },
    Forever={
        WARRIOR={6673}, PALADIN={465,19746,19891,19888,19876,10290,19740,20217},
        ROGUE={8681,2835,13220,3408,5761}, PRIEST={1243,588,14752,976},
        SHAMAN={8017,8024,8033,8232,324,52127}, MAGE={1459,168,6117,7302},
        WARLOCK={687,706,5697}, DRUID={1126,467},
    },
})[Project.client] or {}

local function buffSlot(key, slot, saved, clicks)
    if not B.state.enabled or B.state.profile~="tartarus" or not B.ValidSlot(slot)
        or B.state.protected[slot] or T.Reserved(slot,key,true) then return end
    local pos=T.clickIndex[key]
    if not pos or pos<3 or pos>7 then return end
    -- A manually linked Extra stays reserved for whichever class macro the player picked.
    if B.Layout().links[key] then return end
    local link=T.FindClick(key,clicks)
    if link and link.slot==slot and (not saved or NRF.MacroTools.Equal(link,saved)) then return link end
end

local oldPlan, oldAllowed = T.Plan, T.Allowed
function T.Allowed(change, placing)
    local after,before = change.after,change.before
    local stamp = (after and after.buffLink) or (before and before.buffLink)
    if not stamp then return oldAllowed(change,placing) end
    if B.Configure and B.Configure.busy then return false end
    return buffSlot(change.key,change.slot,stamp) ~= nil
end

function T.Plan(automatic, setup)
    local plan=oldPlan(automatic,setup)
    if not plan or automatic or setup then return plan end
    local ids=buffs[NRF.RotationStore.Class()]
    T.buffs=ids
    if not ids or T.GridOn and T.GridOn() then return plan end -- The key matrix has the buffs on their own keys.
    local clicks=T.ClickRow()
    local learned=B.Spellbook()
    local used={}
    for i=1,5 do
        local item=clicks[T.clickKeys[i]]
        local live=item and B.Read(item.link.slot)
        if live and live.kind=="spell" then used[live.id]=true end
        local replaced=live and live.kind=="macro" and B.Same(live,B.state.managed[item.link.slot])
            and B.ReplacedSpell(B.state.managed[item.link.slot],item.link.slot)
        if replaced then used[replaced]=true end
    end
    local choices,stance={},B.StanceSpells()
    for _,id in ipairs(ids) do
        local spell=learned(id,"buff",true)
        if spell and not B.OnStanceBar(spell.id,stance) and not used[spell.id] and not used[spell.override] then
            choices[#choices+1]=spell
            used[spell.id]=true
        end
    end
    local nextChoice=1
    for i=5,1,-1 do
        local key, spell = T.clickKeys[i], choices[nextChoice]
        if not spell then break end
        local slot=clicks[key] and clicks[key].link.slot
        local live=slot and B.Read(slot)
        local link=live and live.kind=="empty" and buffSlot(key,slot,nil,clicks)
        if link and not plan.keys[slot] then
            spell.key,spell.buffLink=key,link
            local item={key=key,slot=slot,purpose="buff",before=live,after=spell}
            plan.keys[slot]=key
            plan.items[#plan.items+1]=item
            plan.changes[#plan.changes+1]=item
            nextChoice=nextChoice+1
        end
    end
    return plan
end

function T.Refresh(frame)
    local panel, config = frame.tartarus, B.Layout()
    local enabled = B.state.enabled
    local hasBear,hasCat=T.KnowsForm(9,true),T.KnowsForm(7,true)
    panel.hasForms=hasBear or hasCat
    if panel.formPage==9 and not hasBear or panel.formPage==7 and not hasCat then panel.formPage=0 end
    local titles={[0]=L.basePage,[9]=L.bearPage,[7]=L.catPage}
    local shown={[0]=panel.hasForms,[9]=hasBear,[7]=hasCat}
    for _,form in ipairs({0,9,7}) do
        local tab=panel.formTabs[form]
        tab:SetShown(shown[form])
        tab:SetText(titles[form])
        tab:SetEnabled(enabled and shown[form])
        frame.style.Select(tab, panel.formPage==form)
    end
    panel.formTitle:SetText(panel.hasForms and titles[panel.formPage] or "1")
    for key, button in pairs(panel.keys) do
        if panel.formPage~=0 and not T.clickIndex[key] and key~="F" and key~="G" and not key:match("^SHIFT%-") then
            local slot,status,action,toggle=T.FormCell(key,panel.formPage)
            local mark=status=="protected" and " X" or status=="occupied" and " =" or status=="empty" and " +" or " ?"
            button.formSlot,button.formStatus,button.formToggle=slot,status,toggle
            button:SetText(caption(key)..mark)
            button:SetEnabled(not B.Keypad and enabled and toggle==true)
            frame.style.Select(button,action~=nil and action.kind~="empty")
        else
            button.formSlot,button.formStatus,button.formToggle=nil,nil,nil
            local link = config.links[key]
            local valid = link and T.Resolve(key)
            local suffix = link and not valid and " !" or valid and slotState(valid) or ""
            button:SetText(caption(key)..suffix)
            button:SetEnabled(enabled and not B.Keypad)
            frame.style.Select(button, valid ~= nil)
        end
    end
    local role = T.Role()
    for key, button in pairs(panel.options) do
        local title, active
        if key == "role" then
            active = config.role and config.role ~= "auto"
            title = active and L[role] or L.autoRole
        elseif key == "macro" or key == "click" then
            active = config[key]
            title = (active and "[x] " or "[ ] ")..(key == "macro" and "3 · " or "")..L[key]
        else
            local purpose = T.Purpose(key, role)
            active = purpose ~= "free"
            title = caption(key).." · "..L[purpose]
        end
        button:SetText(title)
        button:SetEnabled(enabled)
        frame.style.Select(button, active)
    end
    local reason = refreshClicks(frame)
    if reason == "faded" or reason == "hidden" then T.QueueClicks() end
    local macro = B.preview and B.preview.macro
    panel.macroDivider:SetShown(macro ~= nil)
    panel.summary:SetShown(macro ~= nil)
    panel.target:SetShown(macro ~= nil)
    panel.body:SetShown(macro ~= nil)
    if macro then
        -- Keep the longer manual instruction at its original width.
        local title = macro.manual and "3" or L.macro.." (3)"
        panel.summary:SetText(title.."  ·  "..macro.spell.."  ·  "..(macro.manual and L.manual or macro.name))
        panel.target:SetText(L.target.."  "..L.retain)
        panel.body.source = macro.healBody
        panel.body:SetText(macro.healBody)
    end
end
end)
