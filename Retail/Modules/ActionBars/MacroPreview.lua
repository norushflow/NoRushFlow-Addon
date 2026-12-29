local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B, M = NRF.Bars, NRF.MacroTools

-- Only fixed check codes and the loop index belong in the preview.
local function slotFailure(slot, check)
    return "slots", check.." #"..slot
end

-- Highest mapped MKB page, not the end of action storage. Pinned to
-- ActionButtonUtil and MultiActionBars.xml, checked against our actual map.
local function mappedExtent()
    local pages = {1,6,5,3,4,13,14,15}
    if not B.Public(NUM_ACTIONBAR_BUTTONS) or (NUM_ACTIONBAR_BUTTONS ~= nil and NUM_ACTIONBAR_BUTTONS ~= 12)
        or not B.Table(B.offsets) or #B.offsets ~= #pages then return end
    local top = 0
    for i, page in ipairs(pages) do
        if not B.Number(B.offsets[i]) or B.offsets[i] ~= (page-1)*12 then return end
        top = math.max(top, B.offsets[i]+12)
    end
    return top
end

-- ActionButtonUtil and GamepadActionBarBindingUtil exclude the reserved buttons on each page.
-- This is a candidate range. Require the client's slot predicate and an independent end check too.
-- No fixed build number (zentrale #77): it only counts while the running client confirms every slot of it and none behind it.
-- Otherwise the slots are checked one by one from the first gamepad slot on, see padCoverage.
local function gamepadRange(mapped)
    local pad = Constants and Constants.GamepadActionBarConstants
    if not B.Table(pad) or not B.Table(C_GamepadUI) then return end
    local function matches(key, value)
        return B.Number(pad[key]) and pad[key] == value
    end
    if not matches("NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 96)
        or not matches("NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 3)
        or not matches("NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT", 4)
        or not matches("NUM_SLOTS_PER_GAMEPAD_ACTION_BAR", 8)
        or not matches("NUM_GAMEPAD_STANCE_ACTION_BARS", 5) then return end
    local first = B.Call(C_GamepadUI.GetFirstGamepadActionStorageSlotIndex)
    if not B.Number(first) or first % 1 ~= 0 or first <= mapped then return end
    local normal = pad.NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT
        - pad.NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT * pad.NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT
    local last = first + normal + pad.NUM_SLOTS_PER_GAMEPAD_ACTION_BAR * pad.NUM_GAMEPAD_STANCE_ACTION_BARS - 1
    if last > 500 then return end
    for slot = first-1, 600 do
        if B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, slot) ~= (slot >= first and slot <= last) then return end
    end
    return first, last
end

-- RequiresValidActionSlot fails with ReturnNothing. A nil result or false is not that guarantee.
local function checkEnd(slot, ok, ...)
    if not ok then return slotFailure(slot, "END/API") end
    if select("#", ...) == 0 then return end
    local extra = ...
    if not B.Public(extra) then return slotFailure(slot, "END/SECRET") end
    if extra == false then return slotFailure(slot, "END/false") end
    if extra == true then return slotFailure(slot, "END/true") end
    if extra == nil then return slotFailure(slot, "END/nil") end
    return slotFailure(slot, "END/OTHER")
end

-- No account catalogue or name-based lookup. Require the *current*
-- Blizzard tab AND the pinned character index range, even on stale clicks.
local function characterScope()
    local f = MacroFrame
    if not B.Table(f) or B.Call(f.IsForbidden, f) ~= false or B.Call(f.IsProtected, f) ~= false
        or not M.CharacterTab() or B.Call(InCombatLockdown) ~= false then return false end
    local c = B.Table(Constants) and Constants.MacroConsts
    return B.Table(c) and B.Number(c.MAX_ACCOUNT_MACROS) and c.MAX_ACCOUNT_MACROS == 120
        and B.Number(c.MAX_CHARACTER_MACROS) and c.MAX_CHARACTER_MACROS == 30 and B.MacroBase() == 120
        and B.Number(f.macroBase) and f.macroBase == 120 and B.Number(f.macroMax) and f.macroMax == 30
        and B.Table(f.MacroSelector) and B.Public(f.MacroSelector.buttonTemplate)
        and f.MacroSelector.buttonTemplate == "MacroButtonTemplate"
        and B.Call(f.GetMacroDataIndex, f, 1) == 121 and B.Call(f.GetMacroDataIndex, f, 30) == 150
end

-- Invalidate even an in-flight scan on close, tab change or refresh.
local revision = 0
local function characterCount()
    return select(2, GetNumMacros())
end

-- M.Library checks cross-scope duplicates for the placement assistant.
-- That would read account names. This view never grants ownership or
-- declares anything unused, even when all action slots are verifiable.
local function characterBook(at)
    if not characterScope() then return nil, "tab" end
    local f = MacroFrame
    local n = B.Call(characterCount)
    if not B.Number(n) or n < 0 or n > 30 or n % 1 ~= 0
        or not B.Number(f.MacroSelector.numMacros) or n ~= f.MacroSelector.numMacros
        or not B.Table(C_Macro) or type(C_Macro.GetMacroName) ~= "function"
        or type(GetMacroInfo) ~= "function" then return nil, "api" end
    local guid = B.Call(UnitGUID, "player")
    local name, realm = B.Call(UnitFullName or UnitName, "player")
    if not B.Text(realm) then realm = B.Call(GetRealmName) end
    if not B.Text(guid) or not B.Text(name) or not B.Text(realm) then return nil, "identity" end
    local book = {base=120, max=30, entries={}, names={}}
    local failure
    if type(C_Macro.GetSelectedMacroIcon) ~= "function" then failure = "capture" end
    for i=1,n do
        local id = book.base+i
        if not characterScope() or at ~= revision or B.Call(f.GetMacroDataIndex, f, i) ~= id then return nil, "tab" end
        local key = B.Call(C_Macro.GetMacroName, id)
        if at ~= revision then return nil, "stale" end
        if not B.Text(key) or key:find("[%c|]") then return nil, "api" end
        local lower = key:lower()
        book.names[lower] = book.names[lower] and -1 or id
        local actual, _, body = B.Call(GetMacroInfo, id)
        if at ~= revision then return nil, "stale" end
        local icon = B.Call(C_Macro.GetSelectedMacroIcon, id)
        local entry = {name=key, icon=icon, body=M.Plain(body)}
        if actual ~= key or not M.Captured(entry) then failure = "capture" end
        book.entries[i] = entry
    end
    if at ~= revision or not characterScope() or n ~= B.Call(characterCount) or guid ~= B.Call(UnitGUID, "player") then return nil, "stale" end
    if failure then return nil, failure, book end
    return book
end

local function inspectSlot(api,book,rows,at,slot)
    local has = B.Call(api.HasAction, slot)
    if at ~= revision or (book.pad and not characterScope()) then return "stale" end
    if has ~= true and has ~= false then return slotFailure(slot, "HAS") end
    local ok, kind, id, sub = pcall(GetActionInfo, slot)
    if at ~= revision then return "stale" end
    if not ok then return slotFailure(slot, "INFO/API") end
    if not B.Public(kind) or not B.Public(id) then return slotFailure(slot, "INFO/SECRET") end
    if not B.Public(sub) then return slotFailure(slot, "SUB/SECRET") end
    if has == true then
        if not B.Text(kind) then return slotFailure(slot, "TYPE") end
        if kind == "macro" then
            if not B.Number(id) or id < 1 or id % 1 ~= 0 then return slotFailure(slot, "REF") end
            -- Spell/item subtypes can return a spell/item ID instead.
            -- A name would disclose a possibly account-wide macro. Only
            -- read the label of a directly indexed character macro.
            if sub == nil or sub == "macro" then
                if id > book.base then
                    local row = rows[id-book.base]
                    if not row then return slotFailure(slot, "LOOKUP") end
                    if not characterScope() then return "tab" end
                    local text = B.Call(api.GetActionText, slot)
                    if not B.Text(text) then return slotFailure(slot, "TEXT") end
                    if book.names[text:lower()] ~= id or text ~= row.name then return slotFailure(slot, "MATCH") end
                    row.slots[#row.slots+1] = slot
                end
            else
                book.uncertain = true
                -- Remember the action position only. No subtype ID, label or macro body.
                book.ambiguous = book.ambiguous or {}
                book.ambiguous[#book.ambiguous+1] = "#"..slot
            end
        end
    elseif kind ~= nil or id ~= nil or sub ~= nil then return slotFailure(slot, "EMPTY") end
end

-- Include hidden pages, bonus bars and slots that the placement assistant never writes.
local function references(book, rows, at)
    local api = C_ActionBar
    if not api or type(api.HasAction) ~= "function" then return "slots", "HAS/API" end
    if type(GetActionInfo) ~= "function" then return "slots", "INFO/API" end
    if not B.Public(NUM_ACTIONBAR_SLOTS) then return "slots", "LIMIT/SECRET" end
    local mapped = mappedExtent()
    if not mapped then return "slots", "LIMIT/MAP" end
    local first, last = gamepadRange(mapped)
    -- A global supplied by another addon cannot certify the end of action storage.
    local limit = last or mapped
    if NUM_ACTIONBAR_SLOTS ~= nil and not B.Number(NUM_ACTIONBAR_SLOTS) then return "slots", "LIMIT" end
    if last and NUM_ACTIONBAR_SLOTS and NUM_ACTIONBAR_SLOTS ~= last then return "slots", "LIMIT/CONFLICT" end
    for slot=1,limit do
        if at ~= revision then return "stale" end
        if first and slot >= first and B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, slot) ~= true then
            return slotFailure(slot, "PAD")
        end
        local why, detail = inspectSlot(api,book,rows,at,slot)
        if why then return why, detail end
        book.checked = slot
    end
    if at ~= revision then return "stale" end
    if first and B.Call(C_GamepadUI.IsValidGamepadActionStorageSlotIndex, limit+1) ~= false then
        return slotFailure(limit+1, "PAD/END")
    end
    if not first and NUM_ACTIONBAR_SLOTS then return "slots", "LIMIT/API" end
    local problem, check = checkEnd(limit+1, pcall(api.HasAction, limit+1))
    if problem then return problem, check end
    if not first then return "slots", "LIMIT/API" end
    if at ~= revision or not characterScope() then return "stale" end
    local bindings = B.Call(C_ClickBindings and C_ClickBindings.GetProfileInfo)
    local macro = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Macro
    if not B.Table(bindings) or not B.Number(macro) then return "bindings" end
    for _, binding in pairs(bindings) do
        if not B.Table(binding) or not B.Number(binding.type) then return "bindings" end
        if binding.type == macro then
            local id = binding.actionID
            if not B.Number(id) or id % 1 ~= 0 or not rows[id-book.base] then return "bindings" end
            return "bound"
        end
    end
    for _, row in ipairs(rows) do
        if at ~= revision then return "stale" end
        local ok, key, other = pcall(GetBindingKey, "MACRO "..row.name)
        if not ok or not B.Public(key) or not B.Public(other)
            or (key ~= nil and not B.Text(key)) or (other ~= nil and not B.Text(other)) then return "bindings" end
        if key or other then row.bound = true end
    end
end

-- Explicit, read-only UI. Keep only display data after a scan, never bodies or a pending operation.
local L = M.Text
local previewLabel = GetLocale() == "deDE" and "Bestand anzeigen" or Project.Inline("Bestand anzeigen", "Show inventory")
-- Unlike the original full tool, this view never creates a backup and hides results during editing.
local de = GetLocale() == "deDE"
local hint = de and "Charaktermakros prüfen oder ein ausgewähltes Makro löschen"
    or "Review character macros or delete one selected macro"
local notices = {
    scope = de and "Nur Charakterplätze. Unklare Zuordnungen bleiben offen."
        or "Character slots only. Unverified links remain unresolved.",
    editing = de and "Ungespeicherter Text. Vorschau pausiert." or "Unsaved text. Preview paused.",
    capture = de and "Name, Text oder Symbol nicht prüfbar. Nur Namen werden angezeigt."
        or "Cannot verify name, text or icon. Showing names only.",
}
-- Secondary observations cannot clear a slot warning or grant ownership.
-- Only the manual scan runs these probes. The Details button changes pages.
local function tr(d, e) if de then return d end return e end
local function inline(d, e) return de and d or Project.Inline(d, e) end
local function live(at)
    return at == revision and characterScope() and at == revision
end
local function integer(v)
    return B.Number(v) and v > 0 and v % 1 == 0 and v <= 2147483647
end
local function label(v) return integer(v) and tostring(v) or "?" end
local function flag(v)
    if v == true then return tr("ja", "yes") end
    if v == false then return tr("nein", "no") end
    return "?"
end
local function probe(plan, at)
    local slot = tonumber((plan.slotCheck or ""):match("^END/[^ ]+ #(%d+)$") or "")
    if not slot or not live(at) then return end
    local _, build = B.Call(GetBuildInfo)
    local pad = B.Table(C_GamepadUI) and C_GamepadUI or {}
    local first = B.Call(pad.GetFirstGamepadActionStorageSlotIndex)
    if not live(at) then return end
    local valid = B.Call(pad.IsValidGamepadActionStorageSlotIndex, slot)
    if not live(at) then return end
    local base = B.Text(build) and #build <= 10 and build:match("^%d+$") or "?"
    local meaning = tr("Bereich offen. Kein Nachweis für das Ende.", "Range unknown. No proof of the end.")
    if integer(first) and (valid == true or valid == false) then
        if (first == slot and not valid) or (first > slot and valid) then
            meaning = tr("Gamepad-Angaben widersprüchlich.", "Conflicting gamepad results.")
        elseif valid then
            meaning = tr("Gamepad-Platz bestätigt. Ende offen.", "Gamepad slot confirmed. End unknown.")
        else
            meaning = tr("Kein Gamepad-Treffer. Andere Bereiche offen.", "No gamepad match. Other ranges unknown.")
        end
    end
    -- A positive predicate identifies a gamepad slot, never the end of all slots.
    -- A negative predicate does not establish invalidity in other slot families.
    local confirmed = valid == true and first == slot and slot == 181 -- Measured, whatever the build (zentrale #77).
    return "Build "..base.." · Pad #"..slot.." = "..flag(valid).." · Start = "..label(first), meaning, confirmed and first or nil
end
local function pages(at)
    local api = B.Table(C_ActionBar) and C_ActionBar or {}
    local function value(fn)
        if live(at) then return label(B.Call(api[fn])) end
        return "?"
    end
    local current, bonus = value("GetActionBarPage"), value("GetBonusBarIndex")
    local override, vehicle = value("GetOverrideBarIndex"), value("GetVehicleBarIndex")
    local form, extra = value("GetTempShapeshiftBarIndex"), value("GetExtraBarIndex")
    local observed = current == "1" and vehicle == "31" and form == "32" and override == "33" and extra == "34"
    return tr("Seite ", "Page ")..current.." · Bonus "..bonus.." · Override "..override
        .." · "..tr("Fahrzeug ", "Vehicle ")..vehicle.." · Form "..form.." · Extra "..extra,
        observed and (tonumber(vehicle)-1)*12 or nil
end

-- Only the first three pageable gamepad pages have a documented dense
-- mapping. Beyond them check each index independently, up to (but not
-- including) the first observed special page. Never infer the final slot.
local function padCoverage(plan, book, at, first, beforeSpecial)
    if not first or not beforeSpecial or not live(at) or book.checked ~= first-1 then return end
    local pad = B.Table(Constants) and Constants.GamepadActionBarConstants
    if not B.Table(pad) or not B.Table(C_GamepadUI) then return end
    local function same(k,n) return B.Number(pad[k]) and pad[k] == n end
    if not same("NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT",96)
        or not same("NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT",4)
        or not same("NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT",3)
        or not same("NUM_SLOTS_PER_GAMEPAD_ACTION_BAR",8) then return end
    local isPad = C_GamepadUI.IsValidGamepadActionStorageSlotIndex
    if B.Call(isPad,first-1) ~= false or not live(at) then return end
    local normalEnd = first+pad.NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT
        -pad.NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT*pad.NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT-1
    local evidence, staged = {}, {}
    for i,row in ipairs(plan.rows) do staged[i] = {name=row.name,slots={}} end
    local shadow = {base=book.base,names=book.names,pad=true}
    local function segment(a,b)
        local count, read, unknown, gap = 0,0,0,nil
        for slot=a,b do
            if not live(at) then return end
            local valid = B.Call(isPad,slot)
            if not live(at) or (slot == first and valid ~= true) then return end
            if valid == true then
                count = count+1
                local problem = inspectSlot(C_ActionBar,shadow,staged,at,slot)
                if not live(at) then return end
                if not problem then read = read+1
                else unknown, gap = unknown+1, gap or slot end
            elseif valid ~= false then
                unknown, gap = unknown+1, gap or slot
            end
        end
        evidence[#evidence+1] = a.."–"..b.." · Pad "..count.."/"..(b-a+1)..tr(" · gelesen ", " · read ")..read
            ..(gap and (" · ? "..unknown.." (#"..gap..")") or "")
        return true
    end
    if not segment(first,normalEnd) then return end
    if beforeSpecial <= normalEnd or not segment(normalEnd+1,beforeSpecial) then return end
    if not live(at) or B.Call(C_GamepadUI.GetFirstGamepadActionStorageSlotIndex) ~= first or not live(at) then return end
    local _, again = pages(at)
    if not live(at) or again ~= beforeSpecial then return end
    -- Commit only verified display references, never a plan to act on a slot.
    for i,row in ipairs(staged) do
        local out = plan.rows[i].slots
        for _,slot in ipairs(row.slots) do out[#out+1] = slot end
    end
    if shadow.uncertain then
        book.uncertain = true
        book.ambiguous = book.ambiguous or {}
        for _,position in ipairs(shadow.ambiguous) do book.ambiguous[#book.ambiguous+1] = position end
    end
    return evidence
end

local function command(slot)
    for i, offset in ipairs(B.offsets) do
        if slot > offset and slot <= offset+12 then
            local prefix = i == 1 and "ACTIONBUTTON" or "MULTIACTIONBAR"..(i-1).."BUTTON"
            return prefix..(slot-offset)
        end
    end
end

-- Compare the saved and effective command. Do not resolve foreign commands
-- or query other macros by name. Key hits are not evidence of ownership.
local function bindingNotes(lines, book, rows, at)
    local missing, total, clicks = false, 0, 0
    local function keys(row, cmd, tag)
        if not cmd then missing = true return end
        if not live(at) then return end
        local ok, one, two, other = pcall(GetBindingKey, cmd)
        if not ok or not B.Public(one) or not B.Public(two) or not B.Public(other) or other ~= nil then
            missing = true return
        end
        for i=1,2 do
            local key = select(i,one,two)
            if key ~= nil then
                if not live(at) then return end
                if B.Text(key) and #key <= 24 and key:match("^[%w%-]+$") then
                    local saved = B.Call(GetBindingAction, key, false)
                    if not live(at) then return end
                    local active = B.Call(GetBindingAction, key, true)
                    if not live(at) then return end
                    local status
                    if saved ~= cmd or not B.Text(active) then
                        missing, status = true, tr("Basis/aktiv unklar", "saved/effective unknown")
                    elseif active == cmd then
                        status = tr("Basis = aktiv", "saved = effective")
                    elseif row.name:match("^NRFRot%d+$") and active == "CLICK NRFSequence"..row.name..":LeftButton" then
                        status = tr("aktiv NRF-Klick", "effective NRF click")
                    else
                        status = tr("aktiv abweichend", "override differs")
                    end
                    total = total+1
                    lines[#lines+1] = tag.." · "..key.." · "..status
                else missing = true end
            end
        end
    end
    if not live(at) then return end
    local profiles = B.Call(B.Table(C_ClickBindings) and C_ClickBindings.GetProfileInfo)
    local kind = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Macro
    local profileKnown = B.Table(profiles) and B.Number(kind)
    if profileKnown then
        for _, item in pairs(profiles) do
            if not live(at) then return end
            if not B.Table(item) or not B.Number(item.type) then profileKnown = false
            elseif item.type == kind then
                local id = item.actionID
                if not integer(id) then profileKnown = false
                elseif id > book.base then
                    local row = rows[id-book.base]
                    if row then
                        clicks = clicks+1
                        lines[#lines+1] = tr("Klickprofil · ", "Click profile · ")..row.name
                    else profileKnown = false end
                end
            end
        end
    end
    for i,row in ipairs(rows) do
        if not live(at) then return end
        if book.names[row.name:lower()] == book.base+i then
            keys(row, "MACRO "..row.name, "MACRO "..row.name)
        else missing = true end
        for _,slot in ipairs(row.slots) do keys(row, command(slot), "#"..slot) end
    end
    lines[#lines+1] = tr("Tastentreffer ", "Key hits ")..total..(missing and " + ?" or "")
        ..tr(" · Klickprofil ", " · Click profile ")..clicks..(profileKnown and "" or " + ?")
    if total == 0 or clicks == 0 then
        lines[#lines+1] = tr("0 Treffer beweisen keine freie Belegung.", "Zero hits do not prove a binding is free.")
    end
    lines[#lines+1] = tr("Nur sichtbare Verweise. Namen, andere Kontexte und Umleitungen bleiben offen.",
        "Observed links only. Name collisions, other contexts and overrides remain open.")
end

-- Only compare known, active, non-replaced spells. A template alone is
-- insufficient to suggest a rotation: require the matching stored role,
-- sequence, key, compiler format, launcher and current spell blocks.
local function learned(spell, level)
    if not B.CanMacroSpell(spell) then return false end
    local required = B.Call(C_Spell.GetSpellLevelLearned or GetSpellLevelLearned, spell.id)
    return B.Number(required) and required >= 0 and required <= level
end
local function knownBlocks(steps, level)
    local required = {}
    for _, step in ipairs(steps) do
        if not B.Text(step.macro) or not B.Text(step.name) then return false end
        required[step.name] = true
        for line in step.macro:gmatch("[^\n]+") do
            local name = line:match("^/cast (.+)$")
            if not name then return false end
            required[name:gsub("%b[]", ""):gsub("^ +", "")] = true
        end
    end
    local spells = NRF.GetRotationSpells(true)
    for _, spell in ipairs(spells) do
        if B.Text(spell.name) and required[spell.name] and not spell.assistant and integer(spell.id)
            and (not spell.actionID or spell.actionID == spell.id) and learned(spell, level) then
            required[spell.name] = nil
        end
    end
    return #steps > 0 and not next(required)
end
local function rotationState(book, class, spec, level, role, expected)
    local keys = NRF.char.presetKeys
    local key = B.Table(keys) and keys[role]
    local store = B.Table(NRF.db) and NRF.db.rotationStore
    local data = B.Table(store) and store[class]
    local specs = B.Table(data) and data.specs
    local list = B.Table(specs) and specs[spec]
    if not B.Text(key) or #key > 16 or not key:match("^NRFRot[1-9]%d*$") or not B.Table(list) then
        return tr("kein bestätigter Bezug", "no confirmed link")
    end
    local conflict = tr("abweichend oder mehrdeutig", "differs or ambiguous")
    local other = role == "heal" and "damage" or "heal"
    if keys[other] == key or NRF.char.rotationPresetsOff then return conflict end
    local record
    for k, group in pairs(specs) do
        if not B.Table(group) then return conflict end
        for _, item in pairs(group) do
            if not B.Table(item) or not B.Text(item.key) then return conflict end
            if item.key:lower() == key:lower() or (k == spec and item.preset == role) then
                if record or k ~= spec or item.key ~= key or item.preset ~= role or item.presetCustom then return conflict end
                record = item
            end
        end
    end
    local c = NRF.RotationCompiler
    if not record or not B.Text(record.body) or not B.Table(expected) or record.macroFormat ~= c.MACRO_FORMAT
        or record.resetMode ~= expected.resetMode or record.attack ~= expected.attack
        or not M.Equal(record.steps, expected.steps) or not M.Equal(record.priority, expected.priority)
        or not knownBlocks(expected.steps, level) then
        return tr("Folge nicht bestätigt", "sequence unverified")
    end
    expected.preset, expected.key = role, key -- private, freshly derived table only
    local compiled = c.Compile(expected)
    if not compiled or not compiled.runner or compiled.runner.count < 1 or compiled.body ~= record.body
        or compiled.body ~= "/nq\n/click "..c.ButtonName(key) then return conflict end
    local index = book.names[key:lower()]
    for i,item in ipairs(book.entries) do
        if index == i+book.base then
            if item.name ~= key or item.body ~= compiled.body or item.icon ~= expected.steps[1].icon then return conflict end
        elseif B.RouteBody(item.body) == compiled.body then return conflict end
    end
    if index == -1 then return conflict end
    if index then return key..tr(" · Vorlage stimmt", " · template matches") end
    return key..tr(" · fehlt im Charakter", " · missing on character"), key
end

local function standards(book)
    local store, state = NRF.RotationStore, B.state
    local class, spec, level = store.Class(), store.Spec(), B.Call(UnitLevel, "player")
    local templates = B.Text(class) and NRF.RotationPresets.Retail[class]
    if not integer(level) or not integer(spec) or not B.Table(templates) or not B.Table(templates[spec])
        or store.TalentChangePending() ~= false or not B.Table(state) or state.enabled ~= true
        or state.confirmed ~= true or B.Blocked() then return end
    local lines, missing = {}, {}
    local keys = NRF.char.presetKeys
    local want = B.Table(keys) and (B.Text(keys.damage) or B.Text(keys.heal))
        and not NRF.char.rotationPresetsOff and NRF.CleanupTemplates()
    for _, role in ipairs({"damage","heal"}) do
        local text, key = rotationState(book,class,spec,level,role,B.Table(want) and want[role])
        local kind = role == "damage" and tr("Schaden", "Damage") or tr("Heilfolge", "Heal rotation")
        lines[#lines+1] = kind.." · "..text
        if key then missing[#missing+1] = key end
    end
    local choices, issue = B.ClassChoices()
    local variants = B.ClassVariants() or {}
    for i, variant in ipairs(variants) do
        local choice = choices[i]
        local status = tr("nicht bestätigt", "unverified")
        if not issue and choice and not choice.reason and choice.class == class and choice.spec == spec
            and choice.base == variant.id and choice.rank == variant.id
            and learned({id=choice.rank, name=choice.spell},level) then
            local records = state.classMacros
            local held = records ~= nil and (not B.Table(records) or B.ClassHeld(variant))
            local prefix, tap = variant.prefix:lower(), "nrftap"..variant.prefix:sub(4):lower()
            local matching, collision = 0, false
            for _,entry in ipairs(book.entries) do
                local name = entry.name:lower()
                if B.RouteBody(entry.body) == choice.body then matching = matching+1
                elseif B.IsEarlierBody(choice, B.RouteBody(entry.body)) then -- Kept from an earlier version.
                elseif name:sub(1,#prefix) == prefix or name:sub(1,#tap) == tap then collision = true end
            end
            if collision or matching > 1 then status = tr("Namens- oder Textkonflikt", "name or text conflict")
            elseif matching == 1 then status = tr("Text vorhanden", "matching text found")
            elseif held then status = tr("alter Verweis offen", "saved link unresolved")
            else
                status = tr("fehlt im Charakter", "missing on character")
                missing[#missing+1] = variant.prefix
            end
        end
        -- Only spells this character knows. Retired macros and unlearned variants would fill the list.
        if choice or issue then lines[#lines+1] = variant.prefix.." · "..status end
    end
    if store.Class() ~= class or store.Spec() ~= spec or B.Call(UnitLevel, "player") ~= level
        or store.TalentChangePending() ~= false then return end
    if #missing == 0 then lines[#lines+1] = tr("Kein bestätigter Vorschlag.", "No confirmed suggestion.")
    elseif #missing > book.max-#book.entries then
        lines[#lines+1] = tr("Zu wenig Charakterplätze. Kein Plan.", "Not enough character slots. No plan.")
    else
        lines[#lines+1] = tr("Nur Prüfplan · ", "Review only · ")..table.concat(missing, ", ")
    end
    return lines
end
local function details(plan, book, at)
    local lines = {}
    local meaning, first
    plan.probe, meaning, first = probe(plan, at)
    if not live(at) then return end
    local pageInfo, beforeSpecial = pages(at)
    if first and book.checked == first-1 then
        plan.coverage = tr("Tastatur/Maus 1–180 · Gamepad ab 181", "Keyboard/mouse 1–180 · Gamepad from 181")
        local measured = padCoverage(plan, book, at, first, beforeSpecial)
        if measured then
            for _,line in ipairs(measured) do lines[#lines+1] = line end
        else lines[#lines+1] = tr("Nur Gamepad-Start bestätigt.", "Only the gamepad start is confirmed.") end
        lines[#lines+1] = tr("Ende offen · Sonderseiten nicht gelesen.", "End unknown · special pages not read.")
        if book.uncertain then
            lines[#lines+1] = tr("Unklare Makrozuordnungen · ", "Ambiguous macro links · ")..#book.ambiguous
        end
        lines[#lines+1] = pageInfo
        if book.ambiguous then
            for i=1,#book.ambiguous,4 do
                lines[#lines+1] = tr("Unklare Plätze · ", "Unresolved slots · ")
                    ..table.concat(book.ambiguous, ", ", i, math.min(i+3,#book.ambiguous))
            end
        end
        lines[#lines+1] = plan.probe
    else
        if plan.probe then
            lines[#lines+1] = plan.probe
            lines[#lines+1] = meaning
        end
        lines[#lines+1] = tr("Gelesene Plätze ", "Slots read ")..(book.checked and "1–"..book.checked or "?")
            ..tr(" · Gesamtumfang offen", " · full range unknown")
        lines[#lines+1] = pageInfo
        if book.uncertain then lines[#lines+1] = tr("Uneindeutige Makro-IDs.", "Ambiguous macro IDs.") end
    end
    if not live(at) then return end
    local ok = pcall(bindingNotes, lines, book, plan.rows, at)
    if not ok then lines[#lines+1] = tr("Bindungen unklar.", "Bindings unknown.") end
    if not live(at) then return end
    local layout = B.Table(B.state) and B.Layout()
    for i,entry in ipairs(book.entries) do
        if entry.name:match("^NRFHeal[1-9]%d?$") then
            local exact = book.names[entry.name:lower()] == book.base+i and B.Table(layout)
                and B.Table(layout.heals) and layout.heals[entry.name] == entry.body
            lines[#lines+1] = entry.name..(exact and tr(" · Direktheiltext stimmt", " · direct heal text matches")
                or tr(" · Direktheilung unklar", " · direct heal unknown"))
        end
    end
    if not live(at) then return end
    local verified, list = pcall(standards, book)
    if verified and list then
        for _, line in ipairs(list) do lines[#lines+1] = line end
    else
        lines[#lines+1] = tr("Standards nicht bestätigt. Kein Plan.", "Standards unverified. No plan.")
    end
    lines[#lines+1] = inline("Allgemeine Makros ungeprüft.", "General macros unchecked.")
    return lines
end

local function review(at)
    local plan = {rows={}}
    if not characterScope() then plan.error = "tab" return plan end
    if M.busy or B.inWorld == false or not B.Table(NRF.char) then plan.error = "blocked" return plan end
    if B.Call(InCombatLockdown) ~= false then plan.error = "combat" return plan end
    local book, problem, partial = characterBook(at)
    if not book then
        plan.error = problem or "api"
        if partial then
            for i, entry in ipairs(partial.entries) do plan.rows[i] = {name=entry.name, slots={}} end
        end
        return plan
    end
    local selection = M.Selection(book)
    local ready, reason = M.Ready(book, selection)
    if not ready or not selection then plan.error = reason or "editor" return plan end
    for i, entry in ipairs(book.entries) do plan.rows[i] = {name=entry.name, slots={}} end
    local err, detail = references(book, plan.rows, at)
    plan.error, plan.slotCheck = err or "scope", detail
    if live(at) and (not err or err == "bound" or err == "bindings" or (err == "slots"
        and detail and (detail:match("^END/false ") or detail:match("^END/true ") or detail == "LIMIT/API"))) then
        local ok, notes = pcall(details, plan, book, at)
        if ok and live(at) then plan.details = notes end
    end
    plan.uncertain = book.uncertain
    for _, row in ipairs(plan.rows) do
        if book.names[row.name:lower()] == -1 then row.reason = "duplicate"
        elseif #row.slots > 0 then row.reason = "used"
        elseif not err and row.bound then row.reason = "bound" end
    end
    return plan
end

local panel, plan, page, refreshPreview, lastCheck, showDetails
local armedCleanup, result
local events = CreateFrame("Frame")
local changes = {"UPDATE_MACROS", "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "TRAIT_CONFIG_UPDATED",
    "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR"}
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

-- Keep the same seven rows on a normal page. If a translated warning,
-- a name or several slot labels wrap, paginate by their actual height.
local function drawRows(p, lines)
    local function height(fs)
        local h = B.Call(fs.GetStringHeight, fs)
        return B.Number(h) and math.max(17, math.ceil(h)) or 17
    end
    local y = p.noticeTop + height(p.notice) + 12
    p.summary:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -y)
    p.details:SetPoint("TOPRIGHT", p, "TOPRIGHT", -14, 3-y)
    local top = y + math.max(27, height(p.summary)+7)
    local available = p:GetHeight() - 46 - top
    local starts, heights, used = {1}, {}, 0
    for i, line in ipairs(lines) do
        p.measure:SetText(line)
        local h = height(p.measure)
        if i > starts[#starts] and (i-starts[#starts] >= #p.rows or used+h > available) then
            starts[#starts+1], used = i, 0
        end
        heights[i], used = h, used+h+6
    end
    p.measure:SetText("")
    page = math.max(1, math.min(page or 1, #starts))
    local last = (starts[page+1] or #lines+1)-1
    for i, row in ipairs(p.rows) do
        local index = starts[page]+i-1
        row:SetText(index <= last and lines[index] or "")
        if index <= last then
            row:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -top)
            top = top + heights[index]+6
        end
    end
    p.page:SetText(page.." / "..#starts)
    p.back:SetEnabled(page > 1)
    p.next:SetEnabled(page < #starts)
end

local function draw(message)
    local p, lines, affected = panel, {}, {}
    p.message = message
    p.all:SetText("|cffff6868"..L.all.."  ·  "..M.Reset.Count().."|r")
    local warning = plan and plan.error and (notices[plan.error] or L[plan.error])
    if warning and plan.slotCheck then warning = warning.."  ·  "..plan.slotCheck end
    if warning and plan.uncertain and plan.error == "slots" then
        warning = warning.."\n"..(de and "Nur eindeutige Charakterplätze werden angezeigt." or "Only verified character slots are shown.")
    end
    if plan and plan.coverage then
        warning = plan.coverage.."\n"..inline("Teilprüfung · nicht alle Plätze lesbar", "Partial scan · not all slots readable")
    end
    p.notice:SetText(message or warning or (plan and L.unsupported or hint.."\n"..M.Reset.what))
    for _, row in ipairs(plan and plan.rows or {}) do
        lines[#lines+1] = row.reason and row.name.."   ·   "..L[row.reason] or row.name
        for i=1,#row.slots,3 do
            local names = {}
            for j=i,math.min(i+2, #row.slots) do names[#names+1] = slotName(row.slots[j], affected) end
            lines[#lines+1] = "     "..table.concat(names, "     ")
        end
    end
    local available = plan and plan.details
    p.details:SetShown(available ~= nil)
    p.details:SetText(showDetails and tr("Liste", "List") or "Details")
    p.summary:SetWidth(p:GetWidth()-(available and 110 or 28))
    if showDetails and available then
        lines = available
        p.summary:SetText(tr("Bestand", "Inventory"))
    else
        p.summary:SetText(plan and L.preview.."  ·  "..#plan.rows or "")
    end
    drawRows(p, lines)
end

local function reset(message)
    armedCleanup=nil
    if message==L.stale and result then plan=nil return draw(result) end
    result=nil
    revision = revision+1
    if message == L.stale and message then
        -- On repeated events retain only the previous non-personal boundary
        -- response. Never retain macro names, proposed actions or key data.
        if plan then
            lastCheck = plan.coverage or plan.slotCheck and (plan.slotCheck..(plan.probe and " · "..plan.probe or "")) or nil
        end
        if lastCheck then message = message.."\n"..tr("Zuletzt · ", "Last scan · ")..lastCheck end
    else lastCheck = nil end
    plan, page, showDetails = nil, 1, false
    draw(message)
end


-- Selected deletion is an explicit choice, not a declaration that all
-- storage is scanned. Keep the existing inventory for reference only.
local function matchesRef(t, name, seen, index)
    if not B.Public(t) then return true end
    if type(t) == "string" then return t:lower() == name end
    if not B.Table(t) or seen[t] then return false end
    seen[t] = true
    if index and t.kind == "macro" and t.id == index then return true end
    for k,v in pairs(t) do
        if not B.Public(k) or (type(k) == "string" and k:lower() == name) or matchesRef(v,name,seen,index) then return true end
    end
    return false
end

local function cleanupSelection()
    if not characterScope() or M.busy then return end
    local book = M.Library()
    if not book then return end
    local sel = M.Selection(book)
    if not sel or not M.Ready(book,sel) then return end
    return book,sel
end

local function selectedTarget(book,sel)
    local entry = book.entries[sel]
    if not M.Captured(entry) then return nil,inline("Name, Text oder Symbol nicht sicherbar.","Name, text or icon cannot be saved.") end
    if book.names[entry.name:lower()] ~= book.base+sel then
        return nil,inline("Der Name kommt mehrfach vor.","The name exists more than once.")
    end
    local lower, index, state = entry.name:lower(), book.base+sel, B.state
    local char, db, seen = NRF.char, NRF.db, {}
    for _, source in ipairs({
        {"Rotation", char.presetKeys, char.rotationFollowV2, db and db.rotationStore},
        {"Keypad", char.tartarusLaunchers, state and state.managed, state and state.undo, state and state.tartarus},
        {inline("Klassenmakros","Class macros"), state and state.classMacros},
        {"Ring", db and db.rings}}) do
        for i=2,5 do
            if source[i] ~= nil and matchesRef(source[i],lower,seen,index) then
                return nil,inline("NoRushFlow verwendet es: ","NoRushFlow uses it: ")..source[1].."."
            end
        end
    end
    for i, other in ipairs(book.entries) do
        if i ~= sel and other.body:lower():find(lower,1,true) then
            return nil,inline("Ein anderes Makro ruft es auf: ","Another macro calls it: ")..other.name.."."
        end
    end
    local ok,key,key2 = pcall(GetBindingKey,"MACRO "..entry.name)
    if not ok or not B.Public(key) or not B.Public(key2) or key or key2 then
        return nil,inline("Eine Taste ruft es direkt auf.","A key calls it directly.")
    end
    local click = B.Call(C_ClickBindings and C_ClickBindings.GetProfileInfo)
    local macro = Enum and Enum.ClickBindingType and Enum.ClickBindingType.Macro
    if B.Table(click) and B.Number(macro) then
        for _, bind in pairs(click) do
            if not B.Table(bind) or not B.Number(bind.type)
                or (bind.type == macro and (not B.Number(bind.actionID) or bind.actionID == index)) then
                return nil,inline("Eine Klickbindung verwendet es.","A click binding uses it.")
            end
        end
    end
    -- Block positive references in standard storage without treating unknown
    -- pages, ambiguous assignments or unreadable values as evidence of absence.
    for slot=1,(mappedExtent() or 180) do
        local kind,id = B.Call(GetActionInfo,slot)
        if kind == "macro" and id == index then
            return nil,inline("Es liegt auf einer Leiste: ","It is on an action bar: ")..slotName(slot,{}).."."
        end
    end
    return entry,index
end

local function stackForCleanup()
    local stack = NRF.char.macroBackups
    if stack == nil then return {} end
    if not B.Table(stack) then return end
    local n=0
    for k,v in pairs(stack) do
        if not integer(k) or k<1 or k>#stack or not B.Table(v) then return end
        n=n+1
    end
    if n==#stack then return stack end
end

local function selectedCleanup()
    result=nil
    local book,sel = cleanupSelection()
    if not book then
        armedCleanup=nil
        local _,reason,detail=M.Reset.Plan()
        return draw(inline("Nichts gelöscht. ","Nothing deleted. ")..M.Reset.Label(reason,detail))
    end
    local entry,index=selectedTarget(book,sel)
    if not entry then
        armedCleanup=nil
        return draw(inline("Nichts gelöscht. ","Nothing deleted. ")..tostring(index))
    end
    local stack = book and stackForCleanup()
    M.deleteDenied, M.createDenied = nil, nil -- A new click is a new attempt.
    if not entry or not stack or type(DeleteMacro)~="function" or type(CreateMacro)~="function" then
        armedCleanup=nil
        return draw(tr("Makro nicht löschbar: Auswahl, Verwendung oder Sicherung nicht prüfbar.",
            "Can't delete: selection, use or backup could not be verified."))
    end
    if not armedCleanup or armedCleanup.sel~=sel or not M.Equal(armedCleanup.book,book) then
        armedCleanup={book=book,sel=sel}
        return draw(tr("„"..entry.name.."“ löschen? Nicht alle Leisten und Zuweisungen sind prüfbar. Erneut klicken.",
            "Delete "..entry.name.."? Not all bars and bindings are readable. Click again to confirm."))
    end
    armedCleanup=nil
    if not M.Watch(book,sel) then
        return draw(tr("Auswahl geändert. Nichts gelöscht.", "Selection changed. Nothing deleted."))
    end
    local others={}
    for i,other in ipairs(book.entries) do if i~=sel then others[#others+1]=other end end
    stack[#stack+1]={owner=book.owner,entries={{name=entry.name,icon=entry.icon,body=entry.body}},
        rest=M.Reset.Twins({entry},others),selectedCleanup=true}
    NRF.char.macroBackups=stack
    local ok,result=pcall(DeleteMacro,index)
    local finished,_,changed=pcall(M.Finish,book,nil,sel)
    M.busy=nil
    if not ok or not B.Public(result) or result==false or not finished or not changed then
        M.deleteDenied=true
        return draw(tr("Löschen nicht bestätigt. Sicherung bleibt.", "Deletion not verified. Backup retained."))
    end
    plan=nil
    draw(tr("Gelöscht: "..entry.name..". „Rückgängig“ holt es zurück.",
        "Deleted: "..entry.name..". \"Undo\" brings it back."))
end

local function restoreSelectedCleanup()
    armedCleanup,result=nil,nil
    M.createDenied=nil
    local book,sel=cleanupSelection()
    local stack=book and stackForCleanup()
    local receipt=stack and stack[#stack]
    if not receipt or receipt.selectedCleanup~=true or not M.Equal(receipt.owner,book.owner)
        or not B.Table(receipt.entries) or #receipt.entries~=1 or not M.Captured(receipt.entries[1]) then
        return draw(tr("Keine passende Sicherung für diesen Charakter.", "No matching backup for this character."))
    end
    local entry=receipt.entries[1]
    local id=book.names[entry.name:lower()]
    local present=id and id>book.base and M.Equal(book.entries[id-book.base],entry)
    local ok,restored
    if not present and not id then ok,restored=pcall(M.Create,book,entry,sel); M.busy=nil end
    if not present and (not ok or not restored) then
        return draw(tr("Wiederherstellung nicht bestätigt. Sicherung bleibt.", "Restore not verified. Backup retained."))
    end
    table.remove(stack)
    plan=nil
    draw(tr("Vorhanden: "..entry.name..". Leisten wurden nicht neu belegt.",
        "Available: "..entry.name..". Action bars were not reassigned."))
end


-- Both keep their words on screen: WoW reports the changed macros a moment later, and that must not wipe the result.
local function act(run)
    armedCleanup = nil
    plan, page, showDetails = nil, 1, false
    result = run()
    draw(result)
end
local function resetAll() act(M.Reset.Click) end

local function restore()
    local stack=stackForCleanup()
    local receipt=stack and stack[#stack]
    if not receipt or receipt.all~=true then return restoreSelectedCleanup() end
    act(M.Reset.Undo)
end

local function preview()
    armedCleanup,result=nil,nil
    if not panel or not panel:IsShown() then return end
    if not M.button:IsShown() or not characterScope() then panel:Hide() return end
    local at = revision
    local ok, result = pcall(review, at)
    if at ~= revision then return end
    if not panel:IsShown() or not characterScope() then panel:Hide() return end
    if not ok then reset(L.api) return end
    plan, page, showDetails, lastCheck = result, 1, false, nil
    draw()
end

-- The child inherits MacroFrame's UI scale. Measure screen space in
-- that same coordinate system and leave the native window untouched.
local function fitPanel(p)
    local f, root, gap = MacroFrame, UIParent, 6
    local w, h = f:GetSize()
    if not B.Number(w) or not B.Number(h) or w <= 0 or h <= 0 then return end
    w = math.max(w, 500) -- Blizzard's own width is too narrow for the reasons.
    local leftSide = false
    local scale, ui = B.Call(f.GetEffectiveScale, f), B.Call(root.GetEffectiveScale, root)
    local x, right = B.Call(f.GetLeft, f), B.Call(f.GetRight, f)
    local sw, sh = B.Call(root.GetSize, root)
    if B.Number(scale) and scale > 0 and B.Number(ui) and ui > 0 and B.Number(sw) and sw > 0
        and B.Number(sh) and sh > 0 and B.Number(x) and B.Number(right) then
        sw, sh = sw*ui/scale, sh*ui/scale
        local before, after = x-gap, sw-right-gap
        leftSide = after < w and before > after
        -- Prefer a full-width sibling on either side. With less room,
        -- keep readable controls and let screen clamping handle the edge.
        w = math.min(w, sw, math.max(264, leftSide and before or after))
        h = math.min(h, sh)
    end
    if p.panelWidth == w and p.panelHeight == h and p.leftSide == leftSide then return end
    p.panelWidth, p.panelHeight, p.leftSide = w, h, leftSide
    p:ClearAllPoints()
    p:SetSize(w, h)
    if leftSide then p:SetPoint("TOPRIGHT", f, "TOPLEFT", -gap, 0)
    else p:SetPoint("TOPLEFT", f, "TOPRIGHT", gap, 0) end
    p.title:SetWidth(w-80)
    p.clean:SetWidth(w-24)
    p.all:SetWidth(w-24)
    p.remove:SetWidth((w-28)/2)
    p.restore:SetWidth((w-28)/2)
    p.notice:SetWidth(w-28)
    p.summary:SetWidth(w-28)
    p.measure:SetWidth(w-28)
    for _, row in ipairs(p.rows) do row:SetWidth(w-28) end
    return true
end

local function build(style)
    local p = CreateFrame("Frame", nil, MacroFrame, "BackdropTemplate")
    panel, p.rows = p, {}
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    style.Window(p, 30)
    local function text(role)
        local fs = style.Text(p, role or "body")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        return fs
    end
    local function button(w, label, action)
        local btn = style.Button(CreateFrame("Button", nil, p, "UIPanelButtonTemplate"))
        btn:SetSize(w, 27)
        btn:SetText(label)
        btn:SetScript("OnClick", action)
        return btn
    end
    local close = style.Close(CreateFrame("Button", nil, p, "UIPanelCloseButton"))
    close:SetScript("OnClick", function() p:Hide() end)
    p.title = text("heading")
    p.title:SetPoint("CENTER", p, "TOP", 0, -15)
    p.title:SetJustifyH("CENTER")
    p.title:SetText("Cleanup")
    p.clean = button(240, previewLabel, preview)
    p.clean:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -41)
    p.remove = button(118, tr("Auswahl löschen", "Delete selected"), selectedCleanup)
    p.remove:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -74)
    p.restore = button(118, tr("Rückgängig", "Undo"), restore)
    p.restore:SetPoint("LEFT", p.remove, "RIGHT", 4, 0)
    p.all = button(240, L.all, resetAll)
    p.all:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -107)
    p.notice, p.noticeTop = text(), 144
    p.notice:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -p.noticeTop)
    p.summary = text("heading")
    p.details = button(74, "Details", function()
        if not p:IsShown() or not plan or not plan.details then return end
        if not characterScope() or not M.button:IsShown() then p:Hide() return end
        showDetails, page = not showDetails, 1
        draw()
    end)
    p.details:SetHeight(22)
    p.details:Hide()
    p.measure = text()
    p.measure:Hide()
    for i=1,7 do p.rows[i] = text() end
    p.page = text()
    p.page:SetWidth(78)
    p.page:SetJustifyH("CENTER")
    p.page:SetPoint("CENTER", p, "BOTTOM", 0, 24)
    p.back = button(34, "<", function() page = page-1 draw() end)
    p.next = button(34, ">", function() page = page+1 draw() end)
    p.back:SetPoint("RIGHT", p.page, "LEFT", -8, 0)
    p.next:SetPoint("LEFT", p.page, "RIGHT", 8, 0)
    fitPanel(p)
    p:SetScript("OnShow", function()
        fitPanel(p)
        reset()
        for _, name in ipairs(changes) do events:RegisterEvent(name) end
    end)
    p:SetScript("OnHide", function()
        reset()
        for _, name in ipairs(changes) do events:UnregisterEvent(name) end
    end)
    local elapsed = 0
    p:SetScript("OnUpdate", function(_, dt)
        if not characterScope() then p:Hide() return end
        elapsed = elapsed + (dt or 0)
        if elapsed >= .1 then
            elapsed = 0
            if fitPanel(p) then draw(p.message) end
        end
    end)
    p:Hide()
end

local function attach()
    if M.button or not B.Table(MacroFrame) or not NRF.Style then return end
    if B.Call(InCombatLockdown) ~= false then events:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    local f, del, new = MacroFrame, MacroDeleteButton, MacroNewButton
    if B.Call(f.IsForbidden, f) ~= false or B.Call(f.IsProtected, f) ~= false
        or type(f.ChangeTab) ~= "function" or not hooksecurefunc or not B.Table(del) or not B.Table(new)
        or B.Call(del.GetParent, del) ~= f or B.Call(new.GetParent, new) ~= f then return end
    local style = Project.AuroraMenu(NRF.Style)
    local button = style.Button(CreateFrame("Button", nil, f, "UIPanelButtonTemplate"))
    M.button = button
    button:Hide()
    button:SetSize(76, 22)
    button:SetPoint("RIGHT", new, "LEFT", -4, 0)
    button:SetText(de and "Aufräumen" or "Cleanup")
    if button.SetRoundLayoutToNearestPixel then button:SetRoundLayoutToNearestPixel(true) end
    for _, edge in ipairs(button.auroraRim or {}) do
        if edge.SetRoundLayoutToNearestPixel then edge:SetRoundLayoutToNearestPixel(true) end
    end
    local function fits()
        if B.Call(del.IsForbidden, del) ~= false or B.Call(new.IsForbidden, new) ~= false
            or B.Call(del.GetParent, del) ~= f or B.Call(new.GetParent, new) ~= f
            or B.Call(del.IsShown, del) ~= true or B.Call(new.IsShown, new) ~= true then return false end
        local a, b = B.Call(del.GetRight, del), B.Call(new.GetLeft, new)
        local y, z = B.Call(del.GetBottom, del), B.Call(new.GetBottom, new)
        local label = button:GetFontString()
        local w = label and B.Call(label.GetUnboundedStringWidth or label.GetStringWidth, label)
        local h, k = B.Call(del.GetHeight, del), B.Call(new.GetHeight, new)
        return B.Number(a) and B.Number(b) and b-a >= 84 and B.Number(y) and B.Number(z)
            and math.abs(y-z) < 1 and B.Number(h) and B.Number(k) and math.abs(h-22) < 1 and math.abs(k-h) < 1
            and B.Number(w) and w > 0 and w <= 68 and B.Call(label.IsTruncated, label) == false
    end
    local function hideTip()
        if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end
    local function refresh()
        local show = characterScope() and fits()
        if not show and panel then panel:Hide() end
        button:SetShown(show)
    end
    local function changed()
        if panel then panel:Hide() end
        refresh()
    end
    button:HookScript("OnEnter", function()
        if GameTooltip and button:IsShown() and characterScope() then
            GameTooltip:SetOwner(button, "ANCHOR_TOP")
            GameTooltip:SetText(hint)
            GameTooltip:Show()
        end
    end)
    button:HookScript("OnLeave", hideTip)
    button:HookScript("OnHide", hideTip)
    button:SetScript("OnClick", function()
        if panel and panel:IsShown() then panel:Hide() return end
        if not button:IsShown() or not characterScope() or not fits() then return end
        if not panel then build(style) end
        panel:Show()
    end)
    hooksecurefunc(f, "ChangeTab", changed)
    f:HookScript("OnShow", changed)
    f:HookScript("OnHide", function()
        if panel then panel:Hide() end
        button:Hide()
    end)
    f:HookScript("OnSizeChanged", refresh)
    events:UnregisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("UI_SCALE_CHANGED")
    events:RegisterEvent("DISPLAY_SIZE_CHANGED")
    refreshPreview = refresh
    refresh()
end

events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "Blizzard_MacroUI" then attach() end
    elseif event == "PLAYER_REGEN_ENABLED" and not M.button then attach()
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED"
        or event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if refreshPreview then refreshPreview() end
    elseif panel and panel:IsShown() then reset(L.stale) end
end)
events:RegisterEvent("ADDON_LOADED")
attach()
end)
