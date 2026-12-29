-- The keypad as one flow. "Automatic" and "Preview" plan and place through the same functions: all keys of the
-- layout, their macros, F and G. Occupied slots of the layout are remembered and replaced, one undo brings them back.
-- After the first use the layout follows new spells, ranks, talents, forms and specializations outside combat.
-- With the full rows the player's own click owns all twelve slots of bars 1 to 3 and of the form pages (zentrale #80): what does not
-- belong there leaves its place. Bar 4 and the macros themselves stay. One click places at once, without a list (28.12.2026).
-- A change of specialization, main tree or chosen role does the same without a click and says so (27.12.2026).
-- Login, talents and levels never move anything of the player. Bars placed by an older layout are only offered a rebuild after an
-- update (K.Outdated). Both never meet: a pending rebuild of its own (keypad.first) or a paused automatic asks nothing.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, M, Store = NRF.Bars, NRF.MacroTools, NRF.RotationStore
local T = B.Tartarus
local K = {}
B.Keypad = K
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local function say(text) print("NoRushFlow: "..text) end
local clone = Store.Clone

local why = {
    combat = tr("Im Kampf nicht möglich.", "Not possible in combat."),
    form = tr("Bitte in die Normalgestalt wechseln.", "Please switch to your normal form."),
    special = tr("Sonderleiste oder andere Leistenseite aktiv.", "A special bar or another action page is active."),
    cursor = tr("Bitte zuerst den Mauszeiger leeren.", "Please empty the cursor first."),
    talents = tr("Talentwechsel läuft noch.", "Talent change still in progress."),
    macroTab = tr("Bitte das Makrofenster schließen.", "Please close the macro window."),
    noPlan = tr("Klasse oder Zauberbuch noch nicht lesbar.", "Class or spellbook not readable yet."),
    api = tr("WoW erlaubt gerade keine Leistenänderung.", "WoW does not allow action bar changes right now."),
    keysOpen = tr("Bitte zuerst das Fenster für Optionen oder Tastenbelegung schließen.", "Please close the options or key binding window first."),
    keysFailed = tr("WoW hat die Tasten nicht übernommen. Der alte Stand ist wieder geladen.",
        "WoW did not accept the keys. The previous state is loaded again."),
    book = tr("Das Zauberbuch ist noch nicht lesbar. Es wurde nichts geändert.", "The spellbook cannot be read yet. Nothing was changed."),
    bars = tr("Leiste 2 oder 3 ist ausgeblendet. Es wurde nichts geändert. Bitte zuerst in Schritt 3 das Layout anwenden.",
        "Bar 2 or 3 is hidden. Nothing was changed. Please apply the layout in step 3 first."),
    noTarget = tr("Kein Zauber im Zauberbuch passt auf Leiste 1 bis 3. Es wurde nichts geändert.", "No spell in the spellbook fits bars 1 to 3. Nothing was changed."),
    macroRoom = tr("Für F oder G ist kein Platz für ein Charaktermakro frei. Was dort lag, bleibt.", "No free character macro slot for F or G. What was there stays."),
    otherBar = tr("Taste gehört zu einer anderen Leiste, dort bleibt alles", "Key belongs to another bar, nothing changes there"),
    stale = tr("Leisten geändert. Bitte die neue Vorschau prüfen.", "Action bars changed. Please check the new preview."),
}
-- Reasons from bindBlockKeys, in words.
local routes = {
    combat = tr("im Kampf nicht prüfbar", "cannot be checked in combat"),
    blocked = tr("Sonderleiste oder andere Leistenseite aktiv", "special bar or another action page active"),
    talents = tr("Talentwechsel läuft noch", "talent change still in progress"),
    form = tr("in dieser Gestalt nicht umgeleitet", "not redirected in this form"),
    button = tr("Leistentaste nicht lesbar", "action button not readable"),
    slot = tr("Leistentaste zeigt einen anderen Platz", "action button shows another slot"),
    sequence = tr("keine geladene Folge zu diesem Makro", "no loaded sequence for this macro"),
    index = tr("Makro nicht eindeutig im Charakterbereich", "macro not unique among character macros"),
    macro = tr("auf dem Platz liegt kein passendes Makro", "no matching macro in the slot"),
    text = tr("Makrotext weicht von der Folge ab", "macro text differs from the sequence"),
    key = tr("Taste nicht eindeutig zugewiesen", "key binding not unique"),
    override = tr("ein anderes Add-on leitet die Taste um", "another add-on redirects the key"),
}

local function label(reason)
    return why[reason] or B.ClassNotice and B.ClassNotice(reason) or B.labels and B.labels[reason] or tostring(reason)
end
K.Label = label

local function data()
    local state = B.state
    if not B.Table(state.keypad) then state.keypad = {} end
    return state.keypad
end

function K.Active()
    local state = B.state
    return B.Table(state) and B.Table(state.keypad) and state.keypad.on == true
        and state.enabled and state.profile == "tartarus" or false
end

-- The bars of this specialization were placed by an older version of the layout, and nothing is pending that replaces them anyway.
-- A paused automatic and a rebuild the player took back stay quiet. B.gridVersion only rises when keys really change.
function K.Outdated()
    if not K.Active() or not B.gridVersion or not K.Grid then return false end
    local keypad = B.state.keypad
    if keypad.first or keypad.paused or keypad.declined == B.gridVersion then return false end
    return K.Behind() and (K.Grid.Ready()) or false
end
-- Only where this specialization has other keys now, or where the rebuild for them left slots open.
function K.Behind()
    local keypad = B.state.keypad
    local used = B.Number(keypad.matrix) and keypad.matrix or 1
    return keypad.unfinished == B.gridVersion or used < B.gridVersion and T.GridChanged(used)
end

-- An explicit cleanup or undo ends the follow-up until the keypad is used again.
local function halt()
    if B.Table(B.state) and B.Table(B.state.keypad) then B.state.keypad.on = nil end
    K.shown, K.report = nil, nil
    if K.Withdraw then K.Withdraw() end
end
function K.Stop()
    K.wanted = nil
    halt()
end

-- Raw slot content --------------------------------------------------------------------------------------------------

-- Blizzard's random favorite mount has no mount of its own behind its number.
local RANDOM_MOUNT = 268435455
local overlay
local hidden -- What the player's click takes off the grid. The plan sees these slots empty.
local read = B.Read
function B.Read(slot, index, page)
    -- Reads with a macro index check a sequence that is already on its key. They always see the real slot.
    if not index and (overlay and overlay[slot] or hidden and hidden[slot]) then return {kind="empty"} end
    return read(slot, index, page)
end

local function raw(slot)
    local ok, kind, id, sub = pcall(GetActionInfo, slot)
    if not ok or not B.Public(kind) or not B.Public(id) or not B.Public(sub) then return end
    if kind == nil then return {kind="empty"} end
    if not B.Text(kind) then return end
    if kind == "summonmount" and not B.Call(C_MountJournal and C_MountJournal.GetMountInfoByID, id) then id = RANDOM_MOUNT end
    local entry = {kind=kind, id=id, sub=sub}
    if kind == "macro" then
        entry.name = B.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText, slot)
        if not B.Text(entry.name) and sub ~= "spell" and sub ~= "item" and B.Number(id) then entry.name = B.MacroName(id) end
    end
    return entry
end

local function same(a, b)
    if not a or not b or a.kind ~= b.kind then return false end
    if a.kind == "macro" then return B.Text(a.name) and a.name == b.name end
    if a.kind == "empty" or a.id == b.id then return true end
    -- A talent can replace a spell. The slot then reports the replacement, not the spell that was placed. In Retail one spell
    -- can have several numbers (Frantic Frenzy, zentrale #77). Without ranks there the same name means the same spell.
    if a.kind == "spell" and Project.client == "Retail" and B.Number(a.id) and B.Number(b.id) then
        local name = B.SpellName(a.id)
        if B.Text(name) and name ~= "" and name == B.SpellName(b.id) then return true end
    end
    return a.kind == "spell" and (a.override ~= nil and a.override == b.id or b.override ~= nil and b.override == a.id) or false
end

-- A name does not identify a macro, not even one of the add-on: it can be renamed and another one can get its name. What is saved for
-- "Undo" therefore always keeps the text and whether it is a macro of the character.
-- Second result: the list is not complete, WoW did not tell every name.
local function macros(name)
    local list, base, hidden = {}, B.MacroBase(), false
    local account, character = B.Call(GetNumMacros)
    if not base or not B.Number(account) or not B.Number(character) then return list, true end
    for n=1,account+character do
        local index = n <= account and n or base+n-account
        local called = B.MacroName(index)
        if not called then hidden = true end
        if called == name then
            local _, _, body = B.Call(GetMacroInfo, index)
            list[#list+1] = {index=index, scope=n <= account and "account" or "character", body=M.Plain(body),
                icon=B.Call(C_Macro and C_Macro.GetSelectedMacroIcon, index)}
        end
    end
    return list, hidden
end
local function identify(entry)
    if not entry or entry.kind ~= "macro" or not B.Text(entry.name) then return entry end
    local list, found = macros(entry.name), nil
    for _, item in ipairs(list) do
        if entry.sub ~= "spell" and entry.sub ~= "item" and item.index == entry.id then found = item end
    end
    found = found or #list == 1 and list[1]
    if found and found.body then entry.scope, entry.body, entry.icon = found.scope, found.body, found.icon end
    return entry
end
-- Whether NoRushFlow itself wrote exactly this text for a character macro of this name: "own". It is the proof that a macro it had
-- placed has only been continued since. "adopted": the text belongs to a macro of the player that is used for a key.
local function author(name, body)
    if not B.Text(name) or not B.Text(body) then return end
    body = B.RouteBody(body)
    local class = Store.Class()
    local data = class and B.Table(NRF.db) and B.Table(NRF.db.rotationStore) and NRF.db.rotationStore[class]
    for spec, list in pairs(NRF.RotationCompiler.IsAddonMacro(name) and B.Table(data) and B.Table(data.specs) and data.specs or {}) do
        list = Store.ViewSpec and Store.ViewSpec(spec, list) or list
        for _, record in ipairs(B.Table(list) and list or {}) do
            if B.Table(record) and record.key == name and B.RouteBody(record.body) == body then return "own" end
        end
    end
    local guid = B.Call(UnitGUID, "player")
    for _, saved in pairs(B.Table(NRF.char.tartarusLaunchers) and NRF.char.tartarusLaunchers or {}) do
        local record = B.Table(saved) and saved.record
        if B.Table(record) and record.key == name and saved.guid == guid and B.RouteBody(record.body) == body then return "own" end
    end
    local state = B.state
    local heals = B.Table(state.tartarus) and state.tartarus.heals
    if B.Table(heals) and B.RouteBody(heals[name]) == body then return "own" end
    local keypad = B.Table(state.keypad) and state.keypad or {} -- Macros outside the layout, like those of the form pages.
    local lists = {keypad.supply or false, B.Table(keypad.before) and keypad.before.supply or false}
    for _, saved in pairs(B.Table(keypad.specs) and keypad.specs or {}) do lists[#lists+1] = B.Table(saved) and saved.supply or false end
    for _, list in ipairs(lists) do
        for _, saved in pairs(B.Table(list) and list or {}) do
            if B.Table(saved) and saved.kind == "macro" and saved.name == name and B.RouteBody(saved.body) == body then return "own" end
        end
    end
    local adopted
    for _, saved in pairs(B.Table(state.classMacros) and state.classMacros or {}) do
        local entry = B.Table(saved) and saved.entry
        if B.Table(entry) and entry.name == name and B.RouteBody(entry.body) == body and B.Table(saved.owner) and saved.owner.guid == guid then
            if not saved.adopted then return "own" end
            adopted = "adopted"
        end
    end
    return adopted
end
-- A step of an earlier version kept a macro without its text. No other note tells what the player had there: the one about the slot, the
-- class macro and the keypad's own can all be older than a change by hand, and the saved step looks the same either way (Astra review B4).
local function textless(entry) return entry.kind == "macro" and not entry.scope and not entry.unsure end
-- A macro of that name is the saved one if its text is, or if both texts come from NoRushFlow.
local function continued(entry, item)
    return item.scope == "character" and item.body and entry.scope == "character" and entry.ours == true
        and author(entry.name, item.body) == "own" or false
end
-- The same content as the saved one, for macros the same text as well. nil: the macro of that name cannot be read for the moment.
-- false, true: a macro of that name lies there, but it is another one.
local function unchanged(content, saved)
    if not same(content, saved) then return false end
    if content.kind ~= "macro" then return true end
    local now = identify({kind="macro", id=content.id, sub=content.sub, name=content.name})
    if now.body == nil then return nil end
    if saved.scope and now.body == saved.body and now.scope == saved.scope or continued(saved, now) then return true end
    -- A step of an earlier version about a macro of the player: its text is not known, so nothing can be said against this one either.
    return false, saved.scope ~= nil or saved.name:match("^NRF%a+%d+$") ~= nil
end

-- What is on a bar right now, before it is saved: its name has to be the only one.
local function live(name)
    local book = M.Library()
    local index = book and book.names[name:lower()]
    if not book then index = B.MacroLookup(name) end
    if index and index > 0 then return PickupMacro, index end
end
-- A saved or planned macro: never by its name alone.
local function pickMacro(entry)
    local list, found, others = {}, nil, {}
    local scope = entry.scope or entry.body and "character" -- A planned one has only its text.
    for _, item in ipairs(macros(entry.name)) do
        if scope and item.body and item.scope == scope and item.body == M.Plain(entry.body) then
            list[#list+1] = item
            if entry.icon ~= nil and item.icon == entry.icon then found = item end
        elseif continued(entry, item) then others[#others+1] = item end
    end
    found = found or #list == 1 and list[1] -- Several copies: only the one with the same icon.
    if not found and #list == 0 and #others == 1 then found = others[1] end
    if found then return PickupMacro, found.index end
end

-- Only what can be put back may be replaced.
local function pickup(entry)
    if entry.kind == "spell" and B.Number(entry.id) then
        return C_Spell and C_Spell.PickupSpell, entry.id
    elseif entry.kind == "item" and B.Number(entry.id) then
        return C_Item and C_Item.PickupItem or PickupItem, entry.id
    elseif entry.kind == "macro" and B.Text(entry.name) then
        return pickMacro(entry)
    elseif entry.kind == "summonmount" and entry.id == RANDOM_MOUNT then
        return C_MountJournal and C_MountJournal.Pickup, 0
    elseif entry.kind == "summonmount" and B.Number(entry.id) then
        local _, spell = B.Call(C_MountJournal and C_MountJournal.GetMountInfoByID, entry.id)
        if B.Number(spell) then return C_Spell and C_Spell.PickupSpell, spell end
    elseif entry.kind == "summonpet" and B.Text(entry.id) then
        return C_PetJournal and C_PetJournal.PickupPet, entry.id
    end
end
-- The same for what lies on a bar and is not saved yet.
local function offered(content)
    if content.kind == "macro" then if B.Text(content.name) then return live(content.name) end return end
    return pickup(content)
end
-- Why what lies on a slot cannot be told apart, and why a saved macro does not come back: its name belongs to another one now.
local shared = tr("mehrere Makros tragen diesen Namen, „Rückgängig“ wartet, bis er eindeutig ist",
    "several macros have this name, \"Undo\" waits until only one has it")
local replaced = tr("ein anderes Makro trägt jetzt diesen Namen, „Rückgängig“ wartet auf das ursprüngliche",
    "another macro has this name now, \"Undo\" waits for the original one")
local unproven = tr("alte Sicherung ohne Makrotext, das Original ist nicht sicher erkennbar. Mit etwas anderem auf dem Platz ist der Schritt erledigt",
    "old backup without the macro text, the original cannot be told for certain. Anything else on the slot settles this step")
-- What to say where a macro of the saved name lies on the slot and is not the saved one.
local function another(entry) return textless(entry) and unproven or replaced end
local function conflict(entry)
    if textless(entry) then return unproven end
    if entry.kind ~= "macro" or not B.Text(entry.name) or pickMacro(entry) then return end
    local list = macros(entry.name)
    for _, item in ipairs(list) do if not item.body then return end end -- Not readable is no conflict yet.
    return #list > 0 and replaced or nil
end

local function restorable(entry)
    return entry.kind == "empty" or type((offered(entry))) == "function"
end

-- The client may not hand out a spell that is not learned any more.
local function gone(entry, learned)
    return entry.kind == "spell" and B.Number(entry.id) and not learned(entry.id, "grid", true)
end

-- Five cases of the player's click on the full rows (zentrale #80, 8113460674). true: it stays and is named. false: it makes room.
-- Working basis, each one can still be changed here.
local stays = {ownMacro=false, ownMount=false, unlearned=false, locked=true, missingItem=true}
local locked = tr("von dir gesperrt, bleibt", "locked by you, stays")
local fixed = tr("bleibt, WoW kann es nicht zurücklegen", "stays, WoW could not put it back")
local function holds(target, content, view, learned)
    local slot = target.slot
    -- A lock protects what lies there. On an empty key it only kept the key empty for good, and nothing in the window takes it off
    -- any more (an old rogue without her F, zentrale #80, 8144770899).
    if content.kind == "empty" then return end
    if stays.locked and (view.protected[slot] == true or view.slots[slot] == "lock") then return locked end
    if not restorable(content) or not K.slots.sure(content) then return fixed end
    if stays.missingItem and content.kind == "item" and B.Call(C_Item and C_Item.GetItemCount or GetItemCount, content.id) == 0 then return fixed end
    if stays.unlearned and gone(content, learned) then return fixed end
    if stays.ownMount and content.kind == "summonmount" and (slot == 59 or slot == 60) then return locked end
    if stays.ownMacro and (slot == 49 or slot == 50) and content.kind == "macro" and not NRF.RotationCompiler.IsAddonMacro(content.name) then return locked end
end

local function clear(slot)
    if B.Blocked() or not B.CursorFree() then return false end
    pcall(PickupAction, slot)
    local now = raw(slot)
    if not B.Blocked() and now and now.kind == "empty" then pcall(ClearCursor) end
    return now and now.kind == "empty" and B.CursorFree() or false
end

local function put(slot, entry)
    if entry.kind == "empty" then return clear(slot) end
    local pick, id = pickup(entry)
    if type(pick) ~= "function" or B.Blocked() or not B.CursorFree() then return false end
    pcall(pick, id)
    if B.CursorFree() then return false end
    if B.Blocked() then return false end
    pcall(PlaceAction, slot)
    if not B.Blocked() then pcall(ClearCursor) end
    local now = raw(slot)
    return now and (same(now, entry) or entry.kind == "summonmount" and now.kind ~= "empty") or false
end

-- Planning ----------------------------------------------------------------------------------------------------------

local function ownForm()
    local n = Store.Class() == "DRUID" and B.Call(GetNumShapeshiftForms)
    for i=1,B.Number(n) and n or 0 do
        local _, active = B.Call(GetShapeshiftFormInfo, i)
        if active == true then return true end
    end
end

function K.Why()
    if not B.Table(B.state) or B.inWorld == false or not B.Table(NRF.char) then return "noPlan" end
    if B.Call(InCombatLockdown) ~= false then return "combat" end
    if B.Blocked() then return ownForm() and "form" or "special" end
    if not B.CursorFree() then return "cursor" end
    if Store.TalentChangePending() then return "talents" end
    if MacroFrame and B.Call(MacroFrame.IsShown, MacroFrame) == true then return "macroTab" end
    if not B.CanPlace() then return "api" end
    if B.loading and B.MacrosUnread() then return "noPlan" end
end

-- Fields a plan may see differently before anything is written.
local fields = {"managed","protected","slots","tartarus","profile","enabled"}
local function swap(view)
    local state = B.state
    local old = {}
    for _, key in ipairs(fields) do old[key] = state[key] end
    for _, key in ipairs(fields) do state[key] = view[key] end
    return old
end

local function shallow(source)
    local copy = {}
    for k, v in pairs(B.Table(source) and source or {}) do copy[k] = v end
    return copy
end

-- Every key of the layout finds its own button through its binding. Each row stays on one bar.
local function link(layout)
    local missing, old = {}, layout.links
    layout.links = {}
    local found, bars = {}, {}
    for i, keys in ipairs(T.rows) do
        local votes, best = {}, nil
        for _, key in ipairs(keys) do
            local item, _, reason = T.Find(key)
            found[key] = item
            if item then
                votes[item.bar] = (votes[item.bar] or 0)+1
                if not best or votes[item.bar] > votes[best] then best = item.bar end
            else missing[key] = reason or "binding" end
        end
        bars[i] = best
    end
    for _, i in ipairs({3,2,1}) do
        for _, key in ipairs(T.rows[i]) do
            if found[key] and found[key].bar == bars[i] then
                layout.links[key] = found[key]
                local ok, reason = T.Resolve(key)
                if not ok then layout.links[key], missing[key] = nil, reason or "binding" end
            elseif found[key] then missing[key] = "rowConflict" end
        end
    end
    for _, key in ipairs(T.clickKeys) do
        layout.links[key] = B.Table(old) and old[key] or nil
    end
    return missing
end

-- The player bound the keypad keys differently since the last run, for example by taking over the keypad keys. The old
-- links name buttons that belong to other keys now, and a single one of them stops new spells and the form pages.
-- Only real changes of a binding count. While a button cannot be read for the moment everything stays as it is.
local lost = {binding=true, ambiguous=true, otherBar=true}
local function relink(layout, asked)
    local old = layout.links
    local stale = asked
    for key, item in pairs(old) do
        if not stale and not T.clickIndex[key] and B.Table(item) then stale = select(3, T.Find(key)) == "changedSlot" end
    end
    if not stale then return end
    local missing = link(layout)
    local changed = false
    for _, keys in ipairs(T.rows) do
        for _, key in ipairs(keys) do
            local before, after = B.Table(old[key]) and old[key], layout.links[key]
            if before and (after and before.command == after.command and before.slot ~= after.slot
                or not after and not lost[missing[key]]) then
                layout.links = old
                return
            end
            changed = changed or not M.Equal(before or nil, after)
        end
    end
    if not changed then layout.links = old end
    return changed
end

local function targets(links)
    local list, seen = {}, {}
    local function add(slot, key, page)
        if slot and not seen[slot] and (page or T.Row(slot)) then -- Links of older versions can name bar 4.
            seen[slot] = true
            list[#list+1] = {slot=slot, key=key, page=page}
        end
    end
    for _, keys in ipairs({T.rows[3],T.rows[2],T.rows[1]}) do
        for _, key in ipairs(keys) do if links[key] then add(links[key].slot, key) end end
    end
    for _, page in ipairs({9,7}) do
        for _, key in ipairs(T.rows[2]) do
            if links[key] and T.KnowsForm and T.KnowsForm(page) then add(T.FormSlot(key, page, true), key, page) end
        end
    end
    return list
end

-- Buffs on the click slots right of G have no link. Only a higher rank moves them.
local function buffs(list, all)
    for slot, owned in pairs(B.state.managed) do
        if B.Table(owned) and owned.buffLink and T.Row(slot) and (all or owned.kind == "spell") then
            list[#list+1] = {slot=slot, key=owned.key, buff=true}
        end
    end
    return list
end

-- An own buff that also lies on the client's stance bar, like the auras of a paladin.
local function doubled(owned, stance)
    return B.Table(owned) and owned.buffLink ~= nil and owned.kind == "spell" and B.OnStanceBar(owned.id, stance)
end

-- Builds before 22.12.2026 kept receipts for form slots that are really empty. They would block those slots for good.
local function forget(only)
    local keypad = B.Table(B.state.keypad) and B.state.keypad
    if not T.ObserveFormPage or not keypad or keypad.forms then return end
    for slot, owned in pairs(B.state.managed) do
        if (not only or slot == only) and B.Table(owned) and owned.formPage and owned.kind ~= "empty" then
            local content = raw(slot)
            if content and content.kind == "empty" then B.state.managed[slot] = nil end
        end
    end
end

-- Reasons that pass by themselves. The spell is still owed then.
local passing = {hidden=true, faded=true, editingBar=true, blocked=true}
local function owed(plan, links)
    for _, item in ipairs(plan.items) do
        if not item.formPage and links[item.key] and passing[item.reason] then return true end
    end
    local _, reason = T.ClickRow()
    return reason ~= nil and passing[reason] == true
end

-- The own sequence on F or G has no learned spell left and no new draft (zentrale #80).
local function idle(owned)
    if not B.Table(owned) or not owned.dpsRole or not NRF.IdleRotation then return false end
    for _, record in ipairs(NRF.ReadDPSSequences and NRF.ReadDPSSequences() or {}) do
        if record.key == owned.name then return NRF.IdleRotation(record) end
    end
    return false
end

-- An own action whose spell, text or sequence no longer belongs to the current spec and spellbook.
local function outdated(owned, choices, names, learned)
    if T.Misplaced and T.Misplaced(owned) then return true end
    if owned.formPage or owned.buffLink and owned.kind == "spell" then
        -- The normal keys look for higher ranks themselves, form pages and buffs only fill empty slots.
        local family = T.KeypadSpellFamily
        local ranks = T.ranks and family and T.ranks[family(owned.id)]
        for i=ranks and #ranks or 0,1,-1 do
            local spell = learned(ranks[i], owned.category, true)
            if spell then return spell.id ~= owned.id end
        end
        return learned(owned.id, owned.category, true) == nil
    end
    if owned.dpsRole then return owned.dpsSpec ~= Store.Spec() or owned.dpsClass ~= Store.Class() or idle(owned) end
    if owned.healBody then return owned.spell ~= nil and names[owned.spell] == nil end
    if owned.classSpell then
        for _, choice in pairs(choices) do
            if choice.base == owned.classSpell and (not owned.classKind or choice.kind == owned.classKind) then return false end
        end
        return true
    end
    return false
end

local function intact(owned, slot, key, page)
    if not B.Table(owned) or owned.key ~= key or owned.formPage ~= page or B.state.protected[slot] then return false end
    return B.Same(read(slot, nil, page), owned) and (owned.kind ~= "macro" or owned.dpsRole or B.VerifiedMacro(owned, true)) and true or false
end

-- Placed by NoRushFlow and unchanged since. Not a lock and not a foreign action.
function K.Own(slot)
    local content = raw(slot)
    if not content or content.kind == "empty" then return false end
    for name in pairs(K.Supplies and B.Table(B.state.keypad) and B.Table(B.state.keypad.supply) and B.state.keypad.supply or {}) do
        if K.Supplies.Owns(name, slot, content) then return true end
    end
    local owned = B.state.managed[slot]
    return B.Table(owned) and same(content, owned) or false
end

-- For Supplies, which keeps its own few slots outside the layout.
K.slots = {same=same, put=put, passing=passing, offered=offered, unchanged=unchanged, conflict=conflict, another=another, random=RANDOM_MOUNT}
function K.slots.raw(slot)
    if hidden and hidden[slot] then return {kind="empty"} end
    return raw(slot)
end

-- WoW copies the bars into a new specialization. What NoRushFlow had placed there for another one is still its own copy.
local function copied(slot, content)
    for _, saved in pairs(B.Table(B.state.keypad) and B.Table(B.state.keypad.specs) and B.state.keypad.specs or {}) do
        if same(content, B.Table(saved.managed) and saved.managed[slot]) then return true end
        for _, entry in pairs(B.Table(saved.supply) and saved.supply or {}) do
            if B.Table(entry) and entry.slot == slot and same(content, entry) then return true end
        end
    end
    return false
end

-- The macros the add-on takes care of, by their receipts and only as long as the text is the one it wrote. The name alone proves nothing:
-- a player can call an own macro NRFMine1 or NRFRot8 as well.
local function written()
    local names, keypad = {}, B.Table(B.state.keypad) and B.state.keypad or {}
    local function add(owned)
        if not B.Table(owned) or owned.kind ~= "macro" or not B.Text(owned.name) or names[owned.name] then return end
        local index, scope = B.MacroLookup(owned.name, true)
        if not index or scope ~= "character" then return end
        local _, _, body = B.Call(GetMacroInfo, index)
        if owned.dpsRole then names[owned.name] = B.Text(body) and B.RouteBody(body) == owned.dpsBody or nil
        elseif owned.classSpell then names[owned.name] = B.VerifyClass(owned, nil, index) or nil
        elseif owned.body then names[owned.name] = B.GridMacroIntact ~= nil and B.GridMacroIntact(owned) or nil
        elseif index == owned.id then names[owned.name] = B.VerifiedMacro(owned, true) or nil end
    end
    local function all(from)
        for _, list in ipairs({B.Table(from.managed) and from.managed or {}, B.Table(from.supply) and from.supply or {}}) do
            for _, owned in pairs(list) do add(owned) end
        end
    end
    all({managed=B.state.managed, supply=keypad.supply})
    for _, saved in pairs(B.Table(keypad.specs) and keypad.specs or {}) do if B.Table(saved) then all(saved) end end
    return names
end
local function ownMacro(slot, content)
    if K.Own(slot) or copied(slot, content) then return true end
    -- Every macro of the add-on has such a name, so any other needs no look at the receipts.
    return B.Text(content.name) and content.name:match("^NRF%a+%d+$") ~= nil and written()[content.name] == true
end
-- What "Undo" keeps of a slot: every macro with its text, and whether NoRushFlow wrote that text. One that cannot be told apart from
-- others is never picked up again.
function K.slots.save(content)
    if not content or content.kind ~= "macro" then return content end
    identify(content)
    content.unsure = not content.scope or nil
    content.ours = content.scope == "character" and author(content.name, content.body) == "own" or nil
    return content
end
function K.slots.sure(content)
    return content.kind ~= "macro" or identify({kind="macro", id=content.id, sub=content.sub, name=content.name}).scope ~= nil
end

K.slots.written = written

local function count(list, field)
    local n = 0
    for _, entry in ipairs(list or {}) do if entry[field] then n = n+1 end end
    return n
end

local function buildPlan()
    local plan = B.Plan(false)
    if plan and not plan.dps and B.DPSPlacement then plan.dps, plan.dpsReason = B.DPSPlacement.Preview(true) end
    return plan
end

local function itemFor(plan, key)
    for _, item in ipairs(plan.items) do if item.key == key and not item.formPage then return item end end
end

-- Extra macros have no spell to replace. They only use Shift+1 and Shift+2 where those are set to Extra.
local function extras(plan, layout, book)
    local list = {}
    if not B.ClassVariants() or T.GridOn and T.GridOn() then return list end -- The grid has a fixed role for both keys.
    local choices, free, room = B.ClassChoices(), {}, book and book.max-#book.entries or 0
    for _, key in ipairs({"SHIFT-1","SHIFT-2"}) do
        local item = itemFor(plan, key)
        if T.Purpose(key) == "extra" and item and item.slot and not item.after and layout.links[key]
            and B.Same(B.Read(item.slot), {kind="empty"}) then free[#free+1] = item end
    end
    room = room - count(plan.dps and plan.dps.actions, "create") - count(plan.classes, "create")
        - (plan.macro and plan.macro.create and 1 or 0)
    for i, variant in ipairs(B.ClassVariants()) do
        local choice = choices[i]
        if #free > 0 and variant.use == "extra" and choice and not choice.reason then
            local option = B.ClassProposal(i, free[1].slot)
            if option and option.entry and (option.id or room > 0) then
                if not option.id then room = room-1 end
                local item = table.remove(free, 1)
                item.extra = {index=i, slot=item.slot, key=item.key, spell=option.spell, name=option.entry.name,
                    create=not option.id}
                list[#list+1] = item.extra
            elseif option and option.entry then plan.roomMissing = true end
        end
    end
    return list
end

local function name(entry)
    if not entry or entry.kind == "empty" then return B.labels and B.labels.empty or tr("Leer", "Empty") end
    return entry.name or entry.kind == "spell" and B.SpellName(entry.id)
        or entry.kind == "summonmount" and B.Text((B.Call(C_MountJournal and C_MountJournal.GetMountInfoByID, entry.id))) and (B.Call(C_MountJournal.GetMountInfoByID, entry.id))
        or entry.kind == "item" and B.Call(C_Item and C_Item.GetItemNameByID, entry.id) or entry.kind.." "..tostring(entry.id or "")
end

-- What the add-on recognized, with IDs. Without this an unknown starting spell looks like a silent failure.
local function recognized(names)
    local list = {}
    for _, spell in pairs(names or {}) do list[#list+1] = spell.name.." "..spell.id end
    table.sort(list)
    local more = #list-8
    for i=#list,9,-1 do list[i] = nil end
    if more > 0 then list[9] = "+"..more end
    return tr("Keine Rotation möglich. Im Zauberbuch erkannt:", "No rotation possible. Recognized in the spellbook:").."  ·  "
        ..(#list > 0 and table.concat(list, "  ·  ") or tr("keine aktiven Zauber", "no active spells"))
end

-- The page of the main bar in a form. The page of the cat is the one of stealth for a rogue.
function K.PageName(page)
    local L = B.labels or {}
    if page == 7 and Store.Class() == "ROGUE" then return L.stealthPage end
    if Store.Class() ~= "DRUID" then return end -- a warrior's stances use the same pages
    return page == 9 and L.bearPage or page == 7 and L.catPage or page == 10 and L.moonPage or nil
end

local macroWord = tr("Makro", "Macro")
local idleText = tr("Folge ohne gelernten Zauber, Platz wird frei", "sequence without a learned spell, slot becomes free")
local function describe(p)
    local rows, notes, plan = {}, {}, p.plan
    local L = B.labels or {}
    local function title(key, page)
        local form = K.PageName(page)
        return (form and form.." · " or "")..T.Caption(key)
    end
    -- One line for everything of the player that loses its place.
    local function leaves(target, content)
        notes[#notes+1] = title(target.key, target.page).."  ·  "..name(content).."  ·  "..tr("Platz wird frei", "slot becomes free")
            .."  ·  "..(gone(content, p.learned) and tr("„Rückgängig“ kann es erst zurücklegen, wenn es wieder gelernt ist",
                "\"Undo\" cannot put it back until it is learned again")
            or tr("„Rückgängig“ holt es zurück", "\"Undo\" brings it back"))
        p.gone[#p.gone+1] = notes[#notes]
    end
    local function row(key, page, slot, text)
        local before = raw(slot)
        -- Said openly in the result too: an action of the player gives way to the role of this key.
        if K.Grid and p.grid and before and before.kind ~= "empty" and not p.own[slot] and not K.Own(slot) and not p.homes(before)
            and not (before.kind == "macro" and ownMacro(slot, before)) then
            notes[#notes+1] = title(key, page).."  ·  "..name(before).."  →  "..text.."  ·  "
                ..(p.strict and gone(before, p.learned) and tr("„Rückgängig“ kann es erst zurücklegen, wenn es wieder gelernt ist",
                    "\"Undo\" cannot put it back until it is learned again")
                or tr("ersetzt, „Rückgängig“ holt es zurück", "replaced, \"Undo\" brings it back"))
            p.gone[#p.gone+1] = notes[#notes]
        end
        rows[#rows+1] = title(key, page).."  ·  "..(before and before.kind ~= "empty" and name(before).."  →  " or "")..text
    end
    local taken = {}
    for _, offer in ipairs(plan.dps and plan.dps.actions or {}) do
        taken[offer.key] = true
        p.expect[#p.expect+1] = {slot=offer.slot, key=offer.key, kind="macro", name=offer.name, text=offer.name}
        row(offer.key, nil, offer.slot, B.DPSPlacement.RoleName(offer.role).."  ·  "..macroWord.." "..offer.name)
    end
    for _, item in ipairs(plan.items) do
        local after, macro = item.after, item.macro or item.extra
        local done = after and p.own[item.slot] and B.Same(p.own[item.slot], after)
        if taken[item.key] then -- F and G are listed above.
        elseif macro or after and after.kind == "macro" and not done then
            local text = macro and macro.name or after.name
            p.expect[#p.expect+1] = {slot=item.slot, key=item.key, page=item.formPage, kind="macro", name=text,
                text=macro and macro.spell or after.spell or text}
            local shown = (macro and macro.spell or after.spell or name(after)).."  ·  "..macroWord.." "..text
            local own = p.own[item.slot]
            if own and own.kind == "macro" and own.name == text then rows[#rows+1] = title(item.key, item.formPage).."  =  "..shown
            else row(item.key, item.formPage, item.slot, shown) end
        elseif after and after.kind ~= "empty" then
            p.expect[#p.expect+1] = {slot=item.slot, key=item.key, page=item.formPage, kind=after.kind, id=after.id,
                override=after.override, name=after.name, text=name(after)}
            if done or B.Same(read(item.slot, nil, item.formPage), after) then
                rows[#rows+1] = title(item.key, item.formPage).."  =  "..name(after)
            else row(item.key, item.formPage, item.slot, name(after)) end
            if item.macroNote then
                notes[#notes+1] = title(item.key).."  ·  "..tr("bleibt Zauber: ", "stays a spell: ")..label(item.macroNote)
            end
        elseif item.reason and item.reason ~= "unconfirmed" and not p.missing[item.key] then
            local content = item.slot and raw(item.slot)
            if p.kept[item.slot] == "named" then -- With its reason below.
            elseif p.kept[item.slot] then
                notes[#notes+1] = title(item.key).."  ·  "..name(content).."  ·  "..(p.kept[item.slot] == "own"
                    and tr("eigene Folge bleibt. Taste leeren, um sie zu ersetzen", "own sequence stays. Clear the key to replace it")
                    or tr("bleibt, WoW kann es nicht zurücklegen", "stays, WoW could not put it back"))
            else
                notes[#notes+1] = title(item.key, item.formPage).."  ·  "..label(item.key == "F" and plan.dpsReason or item.reason)
            end
        end
    end
    local listed = {}
    for _, item in ipairs(plan.items) do if item.slot then listed[item.slot] = true end end
    for _, target in ipairs(targets(p.view.tartarus.links)) do
        local own = target.page and not listed[target.slot] and p.own[target.slot]
        if own then rows[#rows+1] = title(target.key, target.page).."  =  "..name(own) end
    end
    for _, entry in ipairs(p.supplies) do
        if entry.note then notes[#notes+1] = title(entry.key).."  ·  "..entry.note
        else
            -- A macro on the grid is only known to its supply (zentrale #80).
            local macro = entry.kind == "macro"
            local shown = macro and entry.spell.."  ·  "..macroWord.." "..entry.name or name(entry)
            p.expect[#p.expect+1] = {slot=entry.slot, key=entry.key, kind=entry.kind, id=entry.id, text=name(entry),
                name=macro and entry.name or nil, supply=macro and entry.supply or nil}
            if same(raw(entry.slot), entry) then rows[#rows+1] = title(entry.key).."  =  "..shown
            else row(entry.key, nil, entry.slot, shown) end
        end
    end
    for _, entry in ipairs(p.supplies) do if K.Grid and entry.slot then listed[entry.slot] = true end end
    for slot, target in pairs(p.drop) do
        if target.idle then notes[#notes+1] = title(target.key).."  ·  "..idleText
        elseif target.foreign then leaves(target, raw(slot))
        elseif not listed[slot] then
            row(target.key, target.page, slot, (target.role or K.Grid and p.grid and target.buff) and tr("Platz wird frei", "slot becomes free") or tr("liegt schon auf der eigenen Leiste, Platz wird frei", "already on its own bar, slot becomes free"))
        end
    end
    for _, target in ipairs(p.sweep) do if target.free then leaves(target, raw(target.slot)) end end
    for _, target in ipairs(p.stuck) do
        notes[#notes+1] = title(target.key, target.page).."  ·  "..name(raw(target.slot)).."  ·  "..target.why
    end
    local f = p.view.tartarus.links.F
    local now = f and raw(f.slot)
    if f and plan.dps and not taken.F and not plan.dps.full and not NRF.char.rotationPresetsOff
        and not (now and now.kind == "macro" and NRF.RotationCompiler.IsAddonMacro(now.name)) then
        p.bookNote = "F  ·  "..recognized(p.names)
        table.insert(notes, 1, p.bookNote)
    end
    if plan.dps and plan.dps.full then
        table.insert(notes, 1, "F/G  ·  "..tr("Kein freier Platz für ein Charaktermakro", "No free character macro slot"))
    end
    if NRF.char.rotationPresetsOff then
        table.insert(notes, 1, "F/G  ·  "..tr("Standardrotationen sind ausgeschaltet", "Default rotations are turned off"))
    end
    if plan.roomMissing then
        notes[#notes+1] = tr("Extra-Makro  ·  kein freier Platz für ein Charaktermakro", "Extra macro  ·  no free character macro slot")
    end
    if p.macroProblem then
        table.insert(notes, 1, tr("Makros nicht prüfbar: ", "Cannot check macros: ")..(M.Text and M.Text[p.macroProblem] or p.macroProblem))
    end
    for _, keys in ipairs(T.rows) do
        for _, key in ipairs(keys) do
            if p.missing[key] then
                notes[#notes+1] = title(key).."  ·  "..label(p.missing[key])
            end
        end
    end
    p.problems = #notes
    p.rows = {}
    for _, line in ipairs(notes) do p.rows[#p.rows+1] = "!  "..line end
    for _, line in ipairs(rows) do p.rows[#p.rows+1] = line end
end

-- An own macro or a sequence the player wrote or changed on F and G. Automatic leaves both alone (zentrale #52). On the grid only
-- the sequence stays, it is the rotation of that key. Any other macro gives way to the click like on every key (zentrale #80).
local function personal(key, content, strict)
    if key ~= "F" and key ~= "G" or content.kind ~= "macro" or not B.Text(content.name) then return false end
    if not NRF.RotationCompiler.IsAddonMacro(content.name) then return not strict end
    for _, record in ipairs(NRF.ReadDPSSequences and NRF.ReadDPSSequences() or {}) do
        if record.key == content.name then return record.presetCustom == true or not (record.preset or record.templateKind) end
    end
    return false
end

-- Whether the plan puts at least one spell or macro on bars 1 to 3 or a form page, or finds it there already. A mount, water or food alone
-- is no layout. A plan that would only clear is none either (Astra review B6): that is what "Clear" is for.
local function useful(p)
    for _, entry in ipairs(p.expect) do
        if (entry.kind == "spell" or entry.kind == "macro") and (entry.page or T.Row(entry.slot)) then return true end
    end
    return false
end

-- mode "full" (Automatic, Preview) may replace everything on the layout. "follow" only touches own, unchanged slots.
function K.Plan(mode)
    local reason = K.Why()
    if reason then return nil, reason end
    forget()
    if mode == "full" then M.createDenied = nil end -- A refusal from before must not decide a new explicit attempt.
    -- F may still be redirected to a sequence that was just taken off the bar.
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
    local state = B.state
    local view = {managed=shallow(state.managed), protected=shallow(state.protected), slots=shallow(state.slots),
        tartarus=shallow(state.tartarus), profile="tartarus", enabled=true}
    if not B.Table(view.tartarus.links) then view.tartarus.links = {} end
    local p = {mode=mode, view=view, slots={}, own={}, kept={}, missing={}, expect={}, replace={}, drop={}, idle={},
        sweep={}, stuck={}, gone={}, copied=copied, loses=0}
    local old = swap(view)
    local running, asked = B.keypadRun, B.keypadAsked
    B.keypadRun, B.keypadAsked = mode, mode == "full"
    B.Retry()
    local ok, problem = pcall(function()
        local layout = view.tartarus
        if mode == "full" then p.missing = link(layout)
        elseif relink(layout, B.Table(state.keypad) and state.keypad.relink) then p.moved, p.work = true, true end
        local book, trouble = M.Library()
        p.macroProblem = not book and trouble or nil
        local learned, names = B.Spellbook()
        if next(names) == nil then p.unread = true return end -- Not told yet. Nothing is cleared for a plan nobody can know.
        p.names, p.learned = names, learned
        local choices = B.ClassVariants() and B.ClassChoices() or {}
        overlay = {}
        -- A lock that only says "changed" and holds nothing any more ends with the next explicit use.
        p.released = {}
        local row = mode == "full" and B.Table(layout.links.F) and math.floor((layout.links.F.slot-1)/12)
        for slot, mark in pairs(row and state.protected or {}) do
            local content = mark == "changed" and B.Number(slot) and math.floor((slot-1)/12) == row and raw(slot)
            if content and content.kind == "empty" then p.released[#p.released+1] = slot end
        end
        for _, slot in ipairs(p.released) do view.protected[slot] = nil end
        local stance = B.StanceSpells()
        local grid = mode == "full" and T.GridOn and T.GridOn() -- The click row of Forever becomes part of the key matrix.
        local strict = grid and K.Grid ~= nil -- The player's own click on the full rows, or a new specialization.
        p.strict = strict
        local list = buffs(targets(layout.links), grid)
        if p.moved then
            local listed = {}
            for _, target in ipairs(list) do listed[target.slot] = true end
            for slot, owned in pairs(view.managed) do
                local new = B.Table(owned) and not listed[slot] and not owned.buffLink and layout.links[owned.key]
                if new and (owned.formPage or new.slot ~= slot and T.Row(slot)) and not T.clickIndex[owned.key] then
                    list[#list+1] = {slot=slot, key=owned.key, page=owned.formPage, left=true}
                end
            end
        end
        for _, target in ipairs(list) do
            local slot, key, page = target.slot, target.key, target.page
            local owned, content = view.managed[slot], raw(slot)
            local good = intact(owned, slot, key, page)
            local drop = good and target.buff and (grid or doubled(owned, stance))
            if p.moved and not target.buff and B.Table(owned) and (target.left or owned.key ~= key)
                and intact(owned, slot, owned.key, owned.formPage) then
                good, drop = true, owned.kind ~= "empty"
                if not drop then view.managed[slot] = nil end
            end
            local fresh = drop or good and outdated(owned, choices, names, learned)
            if target.buff and not fresh then -- Stays where it is.
            elseif not content then p.kept[slot] = true
            elseif mode == "full" and not good and (strict or not personal(key, content)) and holds(target, content, view, learned) then
                target.why, p.kept[slot], p.stuck[#p.stuck+1] = holds(target, content, view, learned), "named", target
            elseif not good and personal(key, content, strict) then p.kept[slot] = "own"
            elseif not fresh and (mode ~= "full" or good and (key == "F" or key == "G")) then -- Following keeps every key where it is.
                if good then p.own[slot] = owned end
            elseif not restorable(content) or not K.slots.sure(content) then p.kept[slot] = true
            else
                if good then p.own[slot] = owned end
                p.slots[#p.slots+1] = target
                view.managed[slot], view.protected[slot] = nil, nil
                if view.slots[slot] == "keep" or view.slots[slot] == "lock" then view.slots[slot] = nil end
                if content.kind ~= "empty" then overlay[slot] = true end
                if good and owned.dpsRole and idle(owned) then p.idle[slot] = target end
                if drop then p.drop[slot], p.replace[slot], p.work = target, true, true end
            end
        end
        if strict then
            -- The rest of the twelve slots of each bar and form page.
            local listed, unsure = {}, false
            for _, target in ipairs(list) do listed[target.slot] = true end
            for _, reason in pairs(p.missing) do unsure = unsure or passing[reason] == true end
            hidden = {}
            for _, target in ipairs(K.Grid.Field()) do
                local slot = target.slot
                local content = not listed[slot] and raw(slot)
                local owned = content and view.managed[slot]
                if not content then -- A key of the layout, planned above, or not readable.
                elseif B.Table(owned) and unsure and same(content, owned) then -- Its key cannot be read for the moment.
                elseif not B.Table(owned) and K.Own(slot) then -- A supply of NoRushFlow finds its own way.
                elseif holds(target, content, view, learned) then
                    target.why = holds(target, content, view, learned)
                    if content.kind ~= "empty" then p.stuck[#p.stuck+1] = target end
                else
                    hidden[slot] = content.kind ~= "empty" or nil
                    p.sweep[#p.sweep+1] = target
                    view.managed[slot], view.protected[slot] = nil, nil
                    if view.slots[slot] == "keep" or view.slots[slot] == "lock" then view.slots[slot] = nil end
                end
            end
        end
        if mode == "full" then
            local extra = 0
            for i, variant in ipairs(B.ClassVariants() or {}) do
                if variant.use == "extra" and choices[i] and not choices[i].reason then extra = extra+1 end
            end
            if layout["SHIFT-1"] == nil then layout["SHIFT-1"] = extra > 0 and "extra" or "def" end
            if layout["SHIFT-2"] == nil then layout["SHIFT-2"] = extra > 1 and "extra" or "cd" end
            -- Key 3: the class macro of the heal comes first, the general heal macro only where there is none.
            layout.macro = nil
        end
        if book then
            local ready, reason = M.Ready(book)
            if not ready then p.macroProblem = reason end
        end
        local function complete()
            local plan = buildPlan()
            local three = plan and mode == "full" and not layout.macro and not plan.shortcut and itemFor(plan, "3")
            if three and three.after and three.after.kind == "spell" and not three.macro and not three.macroNote
                and (three.after.category == "direct" or three.after.category == "heal") and book
                and count(plan.dps and plan.dps.actions, "create")+count(plan.classes, "create") < book.max-#book.entries then
                layout.macro = true
                local other = buildPlan()
                local item = other and itemFor(other, "3")
                if item and item.after and item.after.healBody then plan = other else layout.macro = nil end
            end
            return plan
        end
        local plan = complete()
        if plan then p.extras = extras(plan, layout, book) end
        -- Content without a replacement stays, and counts as present for the other keys.
        local fixed = grid or T.GridOn and T.GridOn() and T.GridRoles() and T.GridAlive(Store.Spec(), learned)
        local keyed = {}
        for _, target in ipairs(p.slots) do keyed[target.slot] = target end
        for _=1,4 do
            local homes = grid and plan and T.GridHomes(p, plan)
            local filled, stays = {}, false
            for _, item in ipairs(plan and plan.items or {}) do
                if item.slot and (item.after and item.after.kind ~= "empty" or item.extra) then filled[item.slot] = true end
            end
            for _, offer in ipairs(plan and plan.dps and plan.dps.actions or {}) do filled[offer.slot] = true end
            p.short = plan and plan.dps and plan.dps.short -- F or G without room for its macro: what lies there stays.
            for slot in pairs(overlay) do
                local own = fixed and p.own[slot]
                if p.idle[slot] and not filled[slot] then
                    p.drop[slot] = {slot=slot, key=p.idle[slot].key, role=true, idle=true}
                    p.replace[slot], p.work = true, true
                end
                local other = strict and own and own.dpsRole and plan and plan.dps and own.dpsSpec ~= Store.Spec() -- F or G of the specialization before.
                if other and not filled[slot] and not p.drop[slot] then
                    p.drop[slot] = {slot=slot, key=own.key, role=true}
                    p.replace[slot], p.work = true, true
                end
                if not own and not filled[slot] and p.short and keyed[slot] and p.short[keyed[slot].key] then p.kept[slot] = "named"
                elseif strict and not own and not filled[slot] and not p.drop[slot] and keyed[slot] then -- Nothing of the player stays on the grid.
                    p.drop[slot] = {slot=slot, key=keyed[slot].key, page=keyed[slot].page, role=true, foreign=true}
                    p.replace[slot], p.work = true, true
                elseif own and not filled[slot] and T.GridKey(own.key)
                    and (not (own.formPage and T.ObserveFormPage) or strict or mode == "full" and T.FormRetired(own)) then -- Every key of the grid keeps its role or stays empty.
                    p.drop[slot] = {slot=slot, key=own.key, page=own.formPage, role=true}
                    p.replace[slot], p.work = true, true
                elseif homes and not filled[slot] and not p.drop[slot] and keyed[slot] and not keyed[slot].page
                    and T.GridKey(keyed[slot].key) and homes(raw(slot)) then -- A copy of a spell that has another key.
                    p.drop[slot] = {slot=slot, key=keyed[slot].key, role=true}
                    p.replace[slot], p.work = true, true
                elseif not filled[slot] and not p.drop[slot] then overlay[slot], stays = nil, true end
            end
            if not stays then break end
            plan = complete()
            if plan then p.extras = extras(plan, layout, book) end
        end
        if not plan then return end
        p.plan = plan
        for _, item in ipairs(plan.items) do -- An own spell of the grid that is not learned any more leaves its key.
            if item.before and item.before.kind ~= "empty" and item.after and item.after.kind == "empty" then p.work = true end
        end
        p.homes = grid and T.GridHomes(p, plan) or function() end
        p.supplies = K.Supplies and K.Supplies.Plan(p) or {}
        local wanted = {}
        for _, entry in ipairs(strict and p.supplies or {}) do if entry.slot then wanted[entry.slot] = entry end end
        for _, target in ipairs(p.sweep) do
            local entry, content = wanted[target.slot], raw(target.slot)
            if content.kind ~= "empty" and hidden[target.slot] then
                if entry then entry.adopt = true end
                target.take = not (entry and same(content, entry))
                target.free = target.take and (not entry or entry.kind == "empty")
                if target.take then p.loses = p.loses+1 end
            end
        end
        describe(p)
        if mode == "full" and not useful(p) then p.plan, p.useless = nil, true return end
        p.owed = owed(plan, layout.links)
        for _, entry in ipairs(p.expect) do
            local own = p.own[entry.slot]
            if overlay[entry.slot] and not (own and own.kind == entry.kind
                and (entry.kind == "macro" and own.name == entry.name or entry.kind ~= "macro" and own.id == entry.id)) then
                p.replace[entry.slot] = true
            end
            local content = raw(entry.slot)
            if not content or content.kind ~= entry.kind or (entry.kind == "macro" and content.name ~= entry.name)
                or entry.kind ~= "macro" and content.id ~= entry.id and content.id ~= entry.override then p.work = true end
        end
        local planned = {}
        for _, entry in ipairs(p.expect) do planned[entry.slot] = entry end
        for _, target in ipairs(p.slots) do -- Things of the player on the keys of the layout.
            local slot = target.slot
            local content = p.replace[slot] and not p.own[slot] and raw(slot)
            if content and content.kind ~= "empty" and not K.Own(slot) and not same(content, planned[slot]) then p.loses = p.loses+1 end
        end
    end)
    overlay, hidden = nil, nil
    B.keypadRun, B.keypadAsked = running, asked
    swap(old)
    if not ok then p.fault = tostring(problem) end
    if not ok or not p.plan then return nil, p.unread and "book" or p.useless and "noTarget" or "noPlan", p.fault end
    return p
end

-- Placing -----------------------------------------------------------------------------------------------------------

local resuming -- The undo step of a run that combat interrupted.
-- Whether NoRushFlow itself put there what the slot holds now, or emptied it by deleting its macro.
local function ours(slot, content)
    if K.Own(slot) then return true end
    local keypad = data()
    if B.Table(keypad.emptied) and keypad.emptied[slot] and content and content.kind == "empty" then return true end
    local entry = B.Table(keypad.older) and B.Table(keypad.older.undo) and keypad.older.undo[slot]
    if B.Table(entry) and entry.open and content and content.kind == "empty" then return true end -- Emptied by the click before.
    return B.Table(entry) and B.Table(entry.owned) and K.Supplies.Fits(entry.owned, slot, content) or false
end
-- What "Undo" keeps of a slot before it changes, and whether NoRushFlow had put it there: then an older step of the same slot counts more.
function K.slots.keep(slot, content)
    local mine = ours(slot, content)
    content = K.slots.save(content)
    return content, mine and (content.kind ~= "macro" or author(content.name, content.body) ~= nil) or nil -- Its name alone does not make it ours.
end
-- Who put there what the slot holds now: "own", "hand", or nil where that is not certain. Two macros can have one name, and WoW often names
-- only the spell of a macro. Only a proven change by hand settles a step (Astra review B4). Second result: why it is not certain.
local function origin(entry, content)
    local slot, state, S = entry.slot, B.state, K.Supplies
    local receipts = B.Table(data().supply) and data().supply or {}
    if entry.supply and S and (S.Owns(entry.supply, slot, content) or B.Table(entry.owned) and S.Fits(entry.owned, slot, content))
        or intact(state.managed[slot], slot, entry.key, entry.page) then return "own" end
    if content.kind ~= "macro" or state.protected[slot] == true then return "hand" end
    if not B.Text(content.name) then return nil, "unread" end
    local proof, named = false, nil -- What NoRushFlow is known to have put there.
    local function add(saved)
        if not B.Table(saved) then return end
        proof = true
        if saved.kind == "macro" and saved.name == content.name then named = named or saved end
    end
    add(state.managed[slot]) add(entry.placed) add(entry.owned)
    for _, saved in pairs(receipts) do if B.Table(saved) and saved.slot == slot then add(saved) end end
    if proof and not named then return "hand" end
    local list, hidden = macros(content.name)
    local index = content.sub ~= "spell" and content.sub ~= "item" and content.id
    local written = named and B.RouteBody(named.dpsBody or named.healBody or named.body)
    local possible, here = 0, nil
    for _, item in ipairs(list) do
        if not item.body then return nil, "unread" end
        item.fits = item.scope == "character" and (written ~= nil and B.RouteBody(item.body) == written or author(content.name, item.body) ~= nil)
        if item.fits then possible = possible+1 end
        if item.index == index then here = item end
    end
    if index and not here or not index and hidden then return nil, "unread" end
    if here and not here.fits or possible == 0 then return "hand" end
    if named and possible == 1 and (here or #list == 1) then return "own" end
    return nil, "shared"
end
local function remember(undo, target)
    local slot, state = target.slot, B.state
    local known, before = undo[slot], raw(slot)
    if known and known.open and B.Table(data().emptied) and data().emptied[slot] then return end -- Its macro comes back into the same step.
    if known and intact(state.managed[slot], slot, target.key, target.page) then return end
    if known and known.open and undo == resuming then return end -- Cleared before the fight that interrupted this run.
    local mine
    before, mine = K.slots.keep(slot, before)
    undo[slot] = {slot=slot, key=target.key, page=target.page, before=before, managed=clone(state.managed[slot]),
        protected=state.protected[slot], category=state.slots[slot], mine=mine}
end

-- Every macro was deleted, also the own ones on the bars. Those slots are empty by our own doing: "Undo" may fill them with what lay there
-- before, and a new macro there continues the same step. `list` has only slots that held something of NoRushFlow.
function K.Emptied(list)
    local keypad = B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad
    if not keypad then return end
    local function open(steps, slot)
        local found
        for _, step in ipairs({steps, B.Table(steps.older) and steps.older or {}}) do
            local entry = B.Table(step.undo) and step.undo[slot]
            if B.Table(entry) then entry.open, found = true, true end
        end
        return found
    end
    for _, slot in ipairs(list) do
        local content = raw(slot)
        if content and content.kind == "empty" and open(keypad, slot) then
            if not B.Table(keypad.emptied) then keypad.emptied = {} end
            keypad.emptied[slot] = true
        end
    end
    -- The bars of the other specializations have lost their macros as well.
    for _, saved in pairs(B.Table(keypad.specs) and keypad.specs or {}) do
        for slot, owned in pairs(B.Table(saved) and B.Table(saved.managed) and saved.managed or {}) do
            if B.Table(owned) and owned.kind == "macro" then open(saved, slot) end
        end
    end
end

-- Two steps of undo: keypad.undo with keypad.before is the last click, keypad.older holds everything before it (zentrale #80).
-- What the keypad knew about itself comes back together with the bars.
local notes = {"on","grid","roles","supply","matrix","unfinished","extras"}
local function note(keypad)
    local saved = {}
    for _, key in ipairs(notes) do saved[key] = clone(keypad[key]) end
    return saved
end

-- The note about an own slot from before. A macro created since then can have moved the numbers of the others.
local function receipt(owned)
    owned = clone(owned)
    if B.Table(owned) and owned.kind == "macro" and B.Text(owned.name) then
        local index, scope = B.MacroLookup(owned.name, true)
        if index and scope == "character" then
            owned.id = index
            local _, _, body = B.Call(GetMacroInfo, index)
            if owned.dpsRole and author(owned.name, body) == "own" then owned.dpsBody = B.RouteBody(body) end -- Continued meanwhile.
        end
    end
    return owned
end

K.slots.receipt = receipt

-- The first click on bars of the earlier default mode (zentrale #80): what "Undo" needs besides the slots to lead back to exactly there.
local function earlier()
    local state, old = B.state, {places={}, kept={}}
    for _, key in ipairs({"slots","managed","protected","undo","auto","classAuto","confirmed"}) do old[key] = clone(state[key]) end
    old.paused = B.Table(state.keypad) and state.keypad.paused
    for key, saved in pairs(B.Table(state.classMacros) and state.classMacros or {}) do
        if B.Table(saved) then old.places[key] = saved.slot end
    end
    return old
end
local function restore(old)
    local state = B.state
    state.profile, state.undo = nil, old.undo
    state.slots = B.Table(old.slots) and old.slots or state.slots
    state.auto, state.classAuto, state.confirmed = old.auto, old.classAuto, old.confirmed
    state.keypad.paused = old.paused
    -- Every receipt and lock as it was, except where the player has changed the slot by hand since then.
    for _, key in ipairs({"managed","protected"}) do
        local saved = B.Table(old[key]) and old[key] or {}
        for slot in pairs(state[key]) do if saved[slot] == nil and not old.kept[slot] then state[key][slot] = nil end end
        for slot, value in pairs(saved) do
            if not old.kept[slot] then state[key][slot] = key == "managed" and receipt(value) or value end
        end
    end
    for key, slot in pairs(old.places) do
        if B.Table(state.classMacros) and B.Table(state.classMacros[key]) then state.classMacros[key].slot = slot end
    end
end

local function older(keypad)
    local old = B.Table(keypad.older) and keypad.older
    if not B.Table(keypad.undo) then return old or nil end
    if not old or not B.Table(old.undo) then return {undo=keypad.undo, before=keypad.before} end
    -- A third click joins the two before it. The older content counts as long as only NoRushFlow changed the slot in between.
    local undo = shallow(old.undo)
    for slot, entry in pairs(keypad.undo) do
        local first = undo[slot] and entry.mine and shallow(undo[slot])
        -- What lies there now was left by the later click, so its notes about that go on.
        if first then first.open, first.supply, first.owned, first.placed = entry.open, entry.supply, entry.owned, entry.placed end
        undo[slot] = first or entry
    end
    if B.Table(old.before) and B.Table(keypad.before) then old.before.flight = old.before.flight or keypad.before.flight end
    return {undo=undo, before=old.before}
end

-- Slots the run left exactly as they were need no way back.
local function prune(undo)
    for slot, entry in pairs(undo) do
        local content = raw(slot)
        local still = content and unchanged(content, entry.before)
        if (still or still == nil and content and entry.before.unsure) and M.Equal(B.state.managed[slot], entry.managed)
            and B.state.protected[slot] == entry.protected then undo[slot] = nil end
    end
end

local function giveBack(entry)
    local state, slot = B.state, entry.slot
    if not put(slot, entry.before) then return false end
    B.ReleaseSlot(slot)
    state.managed[slot], state.protected[slot] = receipt(entry.managed), entry.protected
    if entry.category then state.slots[slot] = entry.category end
    local owned = state.managed[slot]
    if B.Table(owned) and owned.classSpell then B.ClassLocation({slot=slot, key=owned.key, after=owned}) end
    if owned then B.CheckSlot(slot) end
    return true
end

local function verify(p)
    local problems, good = {}, 0
    local L = B.labels or {}
    for _, entry in ipairs(p.expect) do
        local now = raw(entry.slot)
        local ok
        if entry.kind == "macro" and entry.supply then ok = same(now, entry)
        elseif entry.kind == "macro" then
            -- The slot itself has to hold a macro. Text in the macro list alone proves nothing.
            -- A macro created in the same run can have moved the number of this one. CheckSlot follows it by name.
            local owned = B.state.managed[entry.slot]
            if B.Table(owned) and now and now.kind == "macro" and owned.name == now.name then
                B.CheckSlot(entry.slot)
                owned = B.state.managed[entry.slot]
            end
            ok = now and now.kind == "macro" and B.Table(owned) and owned.kind == "macro" and owned.name == now.name
                and B.Same(read(entry.slot), owned)
        else
            ok = now and (now.kind == entry.kind and (now.id == entry.id or now.id == entry.override) or same(now, entry)) or false
        end
        if ok then good = good+1
        else
            local form = K.PageName(entry.page)
            problems[#problems+1] = (form and form.." · " or "")..T.Caption(entry.key).."  ·  "
                ..tr("erwartet ", "expected ")..(entry.kind == "macro" and macroWord.." " or "")..tostring(entry.text)
                ..tr(", auf dem Platz: ", ", in the slot: ")..(now and (now.kind == "macro" and macroWord.." " or "")..name(now) or "?")
                ..((p.failed[entry.slot] or p.problem) and "  ·  "..label(p.failed[entry.slot] or p.problem) or "")
        end
    end
    return problems, good
end

-- Whether F and G really start their sequence, and if not, why.
function K.RouteLines()
    local lines = {}
    for _, key in ipairs({"F","G"}) do
        local layout = B.state and B.Table(B.state.tartarus) and B.state.tartarus.links
        local item = B.Table(layout) and layout[key]
        local now = item and raw(item.slot)
        if now and now.kind == "macro" and B.Text(now.name) and NRF.RotationCompiler.IsAddonMacro(now.name) then
            local reason, direct
            if NRF.KeyRouteReason then reason, direct = NRF.KeyRouteReason(key, now.name) end
            if T.Keyless(key) == item.command then
                local bound = B.Call(GetBindingAction, key, false)
                local other = B.Text(bound) and bound ~= "" and (B.Call(GetBindingName, bound) or bound)
                lines[#lines+1] = {key=key, reason="key", text=key.."  ·  "..now.name.."  ·  "
                    ..tr("Folge liegt bereit, aber die Taste gehört nicht zu diesem Platz. WoW-Tastaturbelegung: Aktionsleiste 3, Taste ",
                        "Sequence is in place, but the key does not belong to this slot. WoW key bindings: Action Bar 3, button ")
                    ..(key == "F" and 1 or 2)..(B.Text(other) and "  ·  "..key.." "..tr("bisher: ", "currently: ")..other or "")}
            elseif reason then lines[#lines+1] = {key=key, reason=reason, text=key.."  ·  "..now.name.."  ·  "
                ..tr("Taste startet die Folge nicht: ", "key does not start the sequence: ")..(routes[reason] or reason)}
            elseif direct then lines[#lines+1] = {key=key, text=key.."  ·  "..now.name.."  ·  "
                ..tr("Taste startet die Folge.", "key starts the sequence.")}
            else lines[#lines+1] = {key=key, text=key.."  ·  "..now.name.."  ·  "
                ..tr("Taste startet die Folge. Ein Mausklick zaubert nicht.", "key starts the sequence. A mouse click casts nothing.")} end
        elseif item then
            lines[#lines+1] = {key=key, reason="macro", text=key.."  ·  "..name(now or {kind="?"}).."  ·  "
                ..tr("keine Folge auf dieser Taste", "no sequence on this key")}
        end
    end
    return lines
end

local function pending(plan)
    if not plan then return false end
    return #plan.changes > 0 or #(plan.classes or {}) > 0 or #(plan.dps and plan.dps.actions or {}) > 0
end

local function execute(p)
    local state, keypad, view = B.state, data(), p.view
    local undo = B.Table(keypad.undo) and keypad.undo or {}
    local asked, last = B.keypadAsked, {undo=keypad.undo, before=keypad.before, older=keypad.older}
    resuming = p.resume and undo or nil
    if asked and not resuming then -- A click is a step of its own, a new specialization as well.
        keypad.older = older(keypad)
        undo, keypad.before = {}, note(keypad)
        keypad.before.turn = p.turn
        if B.OldMode() then
            keypad.before.old = earlier()
            state.auto, state.classAuto, state.confirmed = false, false, false -- Its own follow-up would write past the keypad's undo.
        end
    end
    keypad.paused = nil
    p.failed = {}
    state.enabled, state.profile = true, "tartarus"
    if not B.Table(state.tartarus) then state.tartarus = {} end
    for key in pairs(state.tartarus) do if view.tartarus[key] == nil then state.tartarus[key] = nil end end
    for key, value in pairs(view.tartarus) do state.tartarus[key] = value end
    state.tartarus.undo, B.preview = nil, nil
    keypad.undo = undo
    local spec = Store.Spec()
    keypad.on, keypad.spec = true, (Project.client == "Retail" or B.Number(spec)) and spec or keypad.spec or spec
    if B.keypadAsked and p.grid then keypad.matrix, keypad.declined = B.gridVersion or 1, nil end -- From this click on the keys follow the current matrix.
    keypad.role = view.tartarus.role or "auto"
    NRF.char.macrosCleared = nil
    if T.ObserveFormPage then keypad.forms = true end
    for _, slot in ipairs(p.released) do
        if state.protected[slot] == "changed" then B.ReleaseSlot(slot) end
    end
    local wanted, cleared = {}, {}
    for _, entry in ipairs(p.expect) do wanted[entry.slot] = true end
    for _, target in ipairs(p.sweep) do
        local slot = target.slot
        if target.take then remember(undo, target) end
        B.ReleaseSlot(slot)
        state.slots[slot] = view.slots[slot]
        if target.take then
            if not clear(slot) then
                p.failed[slot], p.stopped = B.Blocked() and "blocked" or "cursor", true
                break
            end
            if target.free then undo[slot].open = true else cleared[#cleared+1] = undo[slot] end
        end
    end
    for _, target in ipairs(p.stopped and {} or p.slots) do
        local slot = target.slot
        local content = raw(slot)
        if not content then p.failed[slot] = "unreadable"
        elseif p.replace[slot] and content.kind ~= "empty" then
            remember(undo, target)
            B.ReleaseSlot(slot)
            state.slots[slot] = view.slots[slot]
            if not clear(slot) then
                p.failed[slot], p.stopped = B.Blocked() and "blocked" or "cursor", true
                break
            end
            if p.drop[slot] then undo[slot].open = true else cleared[#cleared+1] = undo[slot] end
        elseif content.kind == "empty" then
            if wanted[slot] then remember(undo, target) end
            B.ReleaseSlot(slot)
            state.slots[slot] = view.slots[slot]
        end
    end
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
    -- The forms of a druid and the second sequence build on F. A slot that refuses does not hold up the others.
    local skipped = {}
    for _=1,p.stopped and 0 or 12 do
        if K.Why() then p.stopped = true break end
        local plan = B.Preview()
        if not pending(plan) then break end
        for _, item in ipairs(plan.items) do
            if item.slot and item.after and not undo[item.slot] then remember(undo, {slot=item.slot, key=item.key, page=item.formPage}) end
        end
        for _, offer in ipairs(plan.dps and plan.dps.actions or {}) do
            if not undo[offer.slot] then remember(undo, {slot=offer.slot, key=offer.key}) end
        end
        local writes = K.writes or 0
        B.failedSlot, B.classFailures = nil, {}
        B.Confirm(true)
        for slot, reason in pairs(B.classFailures) do p.failed[slot] = reason end
        local bad = B.failedSlot
        if bad and not state.protected[bad] then
            skipped[bad], state.protected[bad] = true, "skip"
            p.failed[bad] = B.status ~= "done" and B.status or p.failed[bad] or "manual"
        elseif (K.writes or 0) == writes then
            -- F or G could not take its sequence. That is no reason to leave every other key as it was (zentrale #80).
            local held = false
            for _, offer in ipairs(B.status ~= "done" and plan.dps and plan.dps.actions or {}) do
                if not state.protected[offer.slot] then
                    skipped[offer.slot], state.protected[offer.slot], held = true, "skip", true
                    p.failed[offer.slot] = B.status or "manual"
                end
            end
            if not held then
                if B.status ~= "done" then p.problem = B.status end
                break
            end
        end
    end
    for slot in pairs(skipped) do if state.protected[slot] == "skip" then state.protected[slot] = nil end end
    if not p.stopped then
        for _, extra in ipairs(p.extras or {}) do
            local option = B.ClassProposal(extra.index, extra.slot)
            if option and option.entry then
                if not undo[extra.slot] then remember(undo, {slot=extra.slot, key=extra.key}) end
                local ok, reason = B.ConfirmClass(option)
                if not ok then p.failed[extra.slot] = reason end
            elseif option then p.failed[extra.slot] = option.reason end
        end
        if K.Supplies then K.Supplies.Place(p, undo) end
    end
    -- Nothing may end up empty because its replacement failed.
    for _, entry in ipairs(cleared) do
        local now = raw(entry.slot)
        if now and now.kind == "empty" and entry.before.kind ~= "empty" then
            if giveBack(entry) then undo[entry.slot] = nil else entry.open = true end
        else entry.open = nil end
    end
    for slot in pairs(B.Table(keypad.emptied) and keypad.emptied or {}) do
        local now = raw(slot)
        if now and now.kind ~= "empty" then
            if undo[slot] then undo[slot].open = nil end
            keypad.emptied[slot] = nil
        end
    end
    state.tartarus.undo = nil
    resuming = nil
    if asked and not p.stopped then keypad.built = true end -- These bars belong to this specialization now.
    if asked then prune(undo) end
    if not next(undo) then
        keypad.undo = nil
        local old = asked and B.Table(keypad.before) and keypad.before.old
        if old then -- Nothing was placed: the earlier default mode stays as well.
            keypad.on = nil
            restore(old)
        end
        if asked then keypad.undo, keypad.before, keypad.older = last.undo, last.before, last.older end
    end
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
end

local refill, dirty = nil, false
local settling -- When the bars were built for another specialization. Its spells can still be on their way.
local queued, now = false, function() return B.Call(GetTime) or 0 end
local place = B.Place
function B.Place(change)
    -- The last look before anything is written: a run of the keypad never leaves its rows and the pages of the forms.
    if B.keypadRun ~= nil and not change.formPage and not T.Row(change.slot) then
        B.failedSlot = change.slot
        return false, "otherBar"
    end
    local ok, reason = place(change)
    if ok then K.writes = (K.writes or 0)+1 else B.failedSlot = change.slot end
    return ok, reason
end

local function run(p)
    local matrix = data().matrix
    local behind = data().on and B.gridVersion and K.Behind() or false
    K.busy, B.keypadRun, B.keypadAsked = true, p.mode, p.mode == "full"
    local ok, fault = pcall(execute, p)
    K.busy, B.keypadRun, B.keypadAsked, B.preview, B.classFailures = false, nil, nil, nil, nil
    if not ok then
        p.fault = tostring(fault)
        data().matrix = matrix -- A rebuild that broke off does not count as done.
    end
    local problems, good = verify(p)
    local report = {placed=good, open=#problems, rows={}, fault=p.fault}
    for _, line in ipairs(problems) do report.rows[#report.rows+1] = "!  "..line end
    if p.fault then report.rows[#report.rows+1] = "!  "..p.fault end
    if p.stopped then
        report.stopped = K.Why() or "cursor"
        report.rows[#report.rows+1] = "!  "..label(report.stopped)
        dirty = true
    end
    local bookNote = p.bookNote and "!  "..p.bookNote
    if bookNote then report.rows[#report.rows+1] = bookNote end
    for _, line in ipairs(K.RouteLines()) do report.rows[#report.rows+1] = (line.reason and "!  " or "")..line.text end
    for _, line in ipairs(p.rows) do if line:sub(1,1) == "!" and line ~= bookNote then report.rows[#report.rows+1] = line end end
    local keys = Project.client == "Retail" and p.mode == "full" and p.grid and K.Keys and K.Keys.Open() or 0
    if keys > 0 then
        report.keys = keys
        table.insert(report.rows, 1, "!  "..tr("Tasten, die noch nicht zum Raster passen:", "Keys that do not fit the grid yet:").." "..keys
            .."  ·  "..tr("„Erweitert“ und dann „Keypad-Tastenbelegung übernehmen“", "\"Advanced\", then \"Take over keypad key bindings\""))
    end
    -- F or G without its sequence is no complete result, whatever else has been placed.
    for _, key in ipairs({"F","G"}) do
        if p.short and p.short[key] then report.open, report.why = report.open+1, "macroRoom" end
    end
    report.ok = #problems == 0 and not report.why and not p.stopped and not p.fault
    if p.mode == "full" and p.grid then -- The slots already follow the current matrix. As long as one is open the rebuild is still owed,
        -- F or G without room for its macro as well.
        data().unfinished = behind and not report.ok and B.gridVersion or nil
    end
    -- Keys that belong to something else in WoW. They are never bound here, only named.
    report.unbound = {}
    for _, keys in ipairs(T.rows) do for _, key in ipairs(keys) do
        local reason = p.missing[key]
        if reason == "binding" or reason == "ambiguous" or reason == "otherBar" then report.unbound[#report.unbound+1] = key end
    end end
    for _, line in ipairs(p.mode == "full" and K.RouteLines() or {}) do if line.reason == "key" then report.unbound[#report.unbound+1] = line.key end end
    if K.Withdraw then K.Withdraw() end
    return report
end

local function refresh() if B.RefreshMenu then B.RefreshMenu() end end

function K.Preview()
    if K.busy then return end
    K.report = nil
    local p, reason, fault = K.Plan("full")
    K.shown, K.reason = p, reason
    if fault then say(fault) end
    refresh()
    return p, reason
end

-- A macro WoW does not hand out again (deleted, or without a readable name) stays on its slot on purpose. That has to be said
-- plainly and with the way out, not only at the end of a list (zentrale #80).
function K.MacroNote(places)
    if #places == 0 then return end
    return tr("Makro bleibt liegen, weil WoW es nicht zurücklegen könnte: ", "Macro stays, because WoW could not put it back: ")
        ..table.concat(places, ", ").."  ·  "..tr("Zieh es von Hand von der Leiste. Alte Charaktermakros entfernt die Makro-Bereinigung im Makrofenster.",
            "Drag it off the bar by hand. The macro cleanup in the macro window removes old character macros.")
end
local function stuckMacros(p)
    local places = {}
    for _, target in ipairs(p.stuck) do
        local content = raw(target.slot)
        if content and content.kind == "macro" and target.why == fixed then
            local form = K.PageName(target.page)
            places[#places+1] = (form and form.." · " or "")..T.Caption(target.key)
        end
    end
    return K.MacroNote(places)
end

local function start(p)
    local note = stuckMacros(p)
    K.shown, K.reason, dirty = nil, nil, false
    data().first, data().resume = nil, nil -- A click also settles a rebuild that was still waiting.
    K.report = run(p)
    if p.stopped then data().first, data().resume = true, "click" end -- The rest of this click follows by itself, after a login as well.
    if p.loses > 0 then
        -- No list came before the click, so the result names what left its place.
        table.insert(K.report.rows, 1, tr("Eigenes auf Leiste 1 bis 3 ersetzt: ", "Your own content replaced on bars 1 to 3: ")..p.loses
            .."  ·  "..tr("„Rückgängig“ holt es zurück", "\"Undo\" brings it back"))
        for _, line in ipairs(p.gone) do K.report.rows[#K.report.rows+1] = line end
    end
    if note then
        table.insert(K.report.rows, 1, note)
        say(note)
    end
    if K.Placed then K.Placed() end -- Retail: the skyriding bar of a first setup.
    B.status = nil
    refresh()
    return K.report.ok, K.report
end

-- One click, placed at once. "Undo" is the way back, "Preview" shows the list for those who want it (28.12.2026).
function K.Automatic()
    if K.busy then return false end
    K.report, K.shown, K.wanted = nil, nil, nil
    local p, reason, fault = K.Plan("full")
    if not p then
        K.reason = reason
        K.wanted = reason == "combat" or nil -- Asked for once, done once after combat.
        if reason == "book" or reason == "noTarget" then -- Nothing was changed. Said with what the spellbook gave.
            K.reason = nil
            K.report = {placed=0, open=0, ok=false, why=reason, untouched=true,
                rows={"!  "..label(reason), "!  "..recognized(reason == "noTarget" and select(2, B.Spellbook()) or nil)}}
        end
        if fault then say(fault) end
        refresh()
        return false, reason
    end
    return start(p)
end

function K.Click() return K.Automatic() end

-- One confirmation for exactly the list "Preview" has shown.
function K.Confirm()
    local shown = K.shown
    if K.busy or not shown then return false end
    local p, reason = K.Plan("full")
    if not p or not M.Equal(p.rows, shown.rows) then
        K.shown, K.reason = p, p and "stale" or reason
        refresh()
        return false, K.reason
    end
    return start(p)
end

function K.CanUndo()
    local keypad = B.Table(B.state) and B.state.keypad
    return B.Table(keypad) and B.Table(keypad.undo) and next(keypad.undo) ~= nil or false
end

-- Back to the bars from before the last click. A slot changed by hand since then stays as it is.
function K.Undo()
    if K.busy or not K.CanUndo() then return false end
    local reason = K.Why()
    if reason then
        K.reason = reason
        refresh()
        return false, reason
    end
    local state, keypad = B.state, data()
    local rows, done, open = {}, 0, 0
    K.busy, K.shown, K.reason, K.wanted = true, nil, nil, nil
    local before = B.Table(keypad.before) and keypad.before or {} -- Undo of older versions ends the follow-up.
    keypad.on, dirty = nil, false
    local ok, fault = pcall(function()
        local slots = {}
        for slot in pairs(keypad.undo) do slots[#slots+1] = slot end
        table.sort(slots)
        for _, slot in ipairs(slots) do
            local entry = keypad.undo[slot]
            local content = raw(slot)
            local back, other, from, why
            if content then
                back, other = unchanged(content, entry.before)
                from, why = origin(entry, content)
            end
            if not content or back == nil then -- Not known is not changed by hand. The next try asks again.
                open = open+1
                rows[#rows+1] = "!  "..T.Caption(entry.key).."  ·  "..tr("nicht lesbar, bleibt", "not readable, stays")
            elseif other then -- Neither put back nor the player's answer to it. The step waits.
                open = open+1
                rows[#rows+1] = "!  "..T.Caption(entry.key).."  ·  "..name(entry.before).."  ·  "..another(entry.before)
            elseif back then
                -- Emptied by the player after the add-on had filled it again: what lay there before that stays away as well.
                local first = B.Table(keypad.older) and B.Table(keypad.older.undo) and keypad.older.undo[slot]
                if content.kind == "empty" and state.protected[slot] == "changed" and entry.protected ~= "changed" and B.Table(first) then first.open = nil end
                if B.Table(keypad.before) then state.managed[slot], state.protected[slot] = receipt(entry.managed), entry.protected end
                if entry.category then state.slots[slot] = entry.category end
                keypad.undo[slot] = nil
            elseif not from then -- Not proven either way: the step waits.
                open = open+1
                rows[#rows+1] = "!  "..T.Caption(entry.key).."  ·  "..name(content).."  ·  "
                    ..(why == "shared" and shared or tr("nicht lesbar, bleibt", "not readable, stays"))
            elseif from == "hand" and not (entry.open and content.kind == "empty") then
                rows[#rows+1] = T.Caption(entry.key).."  ·  "..tr("seitdem von Hand geändert, bleibt", "changed by hand since then, stays")
                if B.Table(before.old) then before.old.kept[slot] = true end
                keypad.undo[slot] = nil
            elseif giveBack(entry) then
                done = done+1
                keypad.undo[slot] = nil
            else
                open = open+1
                rows[#rows+1] = "!  "..T.Caption(entry.key).."  ·  "..name(entry.before).."  ·  "
                    ..(conflict(entry.before) or tr("nicht zurückgelegt", "not put back"))
                if K.Why() then break end
            end
        end
    end)
    for _, entry in pairs(keypad.undo) do -- What is still open is recognized as our own again.
        if entry.supply and not entry.owned then entry.owned = clone(B.Table(keypad.supply) and keypad.supply[entry.supply]) end
    end
    keypad.supply, keypad.grid, keypad.roles, keypad.on = clone(before.supply), before.grid, before.roles, before.on
    if B.Table(keypad.before) then keypad.matrix, keypad.unfinished, keypad.extras = before.matrix, before.unfinished, before.extras end
    keypad.first, keypad.resume, settling = nil, nil, nil
    if B.gridVersion and ((keypad.matrix or 1) < B.gridVersion or keypad.unfinished) then keypad.declined = B.gridVersion end -- Taken back on purpose: not offered again.
    keypad.paused = before.turn -- Taken back: nothing follows here until the next click or the next specialization.
    local old = B.Table(before.old) and before.old
    if old then keypad.on = nil end -- Nothing follows there, also while a slot is still on its way back.
    if not next(keypad.undo) then
        if old then restore(old) end
        local step = B.Table(keypad.older) and keypad.older or {}
        keypad.undo, keypad.before, keypad.older = step.undo, step.before, nil
    end
    if NRF.BindBlockKeys then NRF.BindBlockKeys() end
    if B.Table(state.tartarus) then state.tartarus.undo = nil end
    K.busy, B.preview, B.status = false, nil, nil
    if not ok then rows[#rows+1] = "!  "..tostring(fault) end
    table.insert(rows, 1, tr("Zurückgelegt: ", "Put back: ")..done)
    K.report = {rows=rows, undone=done, open=open, ok=ok and open == 0}
    refresh()
    return K.report.ok, K.report
end

-- Every character macro was deleted. Bars the keypad takes care of get their own macros back once the macro window is closed
-- (28.12.2026, zentrale #80). Anywhere else nothing is created until the player asks for it.
function K.Cleared()
    if K.Active() and not data().paused then
        refill, dirty, NRF.char.macrosCleared = true, true, nil
        -- Their slots are empty because of the deletion, not because the player took something off the bar.
        local supply = B.Table(data().supply) and data().supply or {}
        for key, saved in pairs(supply) do
            local content = B.Table(saved) and saved.kind == "macro" and raw(saved.slot)
            if content and content.kind == "empty" then supply[key] = nil end
        end
        K.Queue()
        return true
    end
    halt() -- A setup that waits for the macro window to close goes on.
    NRF.char.macrosCleared = true
    return false
end

-- Following ---------------------------------------------------------------------------------------------------------

-- Retail keeps separate bars for every specialization. The receipts change with them.
local recent = {}
-- 27.12.2026 (zentrale #80): a specialization that already has its bars is cleared like a new one on the way back, except
-- where the player took the change back. false: what the player placed there by hand since then stays.
local clearKnown = true
function K.SwitchSpec()
    local state = B.state
    local keypad = B.Table(state) and state.keypad
    if Project.client ~= "Retail" or K.busy or not B.Table(keypad) or keypad.spec == nil
        or state.profile ~= "tartarus" then return false end
    local spec = Store.Spec()
    if not B.Number(spec) or spec == keypad.spec then return false end
    -- The client may report the new bars before the new specialization.
    for slot, entry in pairs(recent) do
        if now()-entry.time <= 5 and state.protected[slot] == "changed" then
            state.protected[slot], state.managed[slot] = nil, entry.owned
        end
    end
    recent = {}
    local places = {}
    for key, saved in pairs(B.Table(state.classMacros) and state.classMacros or {}) do
        if B.Table(saved) then places[key], saved.slot = saved.slot, nil end
    end
    if not B.Table(keypad.specs) then keypad.specs = {} end
    keypad.specs[keypad.spec] = {managed=state.managed, protected=state.protected, undo=keypad.undo, places=places,
        supply=keypad.supply, matrix=keypad.matrix, unfinished=keypad.unfinished, before=keypad.before, older=keypad.older, built=keypad.built, paused=keypad.paused}
    local other = keypad.specs[spec]
    keypad.specs[spec] = nil
    -- WoW copies the bars into a new specialization, so what the player locked there stays locked.
    local locks = {}
    for slot, mark in pairs(not other and state.protected or {}) do if mark == true then locks[slot] = true end end
    state.managed, state.protected = other and other.managed or {}, other and other.protected or locks
    keypad.undo, keypad.spec, keypad.supply = other and other.undo or nil, spec, other and other.supply or nil
    keypad.before, keypad.older = other and other.before or nil, other and other.older or nil
    keypad.declined = nil
    keypad.unfinished, keypad.emptied = other and other.unfinished or nil, nil
    if other then keypad.matrix = other.matrix end -- Every specialization keeps the matrix its bars were placed by.
    -- Macros created meanwhile moved the others. Text and place are checked as usual afterwards.
    for _, owned in pairs(state.managed) do
        if B.Table(owned) and owned.kind == "macro" and B.Text(owned.name) then
            local index, scope = B.MacroLookup(owned.name, true)
            if index and scope == "character" then owned.id = index end
        end
    end
    keypad.built, keypad.paused = other and other.built or nil, other and other.paused or nil
    keypad.first, keypad.resume = not keypad.paused and (clearKnown or not keypad.built) or nil, nil
    for key, slot in pairs(other and other.places or {}) do
        if B.Table(state.classMacros[key]) then state.classMacros[key].slot = slot end
    end
    if B.Table(state.tartarus) then state.tartarus.undo = nil end
    B.preview, dirty = nil, true
    return true
end

-- Forever has one set of bars for all talent groups. Another main tree is another specialization, whether the group was switched or
-- a single point moved it (27.12.2026, zentrale #80). A tree that is not known (no point yet, data not loaded) never counts.
-- The role chosen in the keypad counts the same in both clients. The role of a group does not: it changes with every invitation.
local function turned()
    local keypad = data()
    local role = B.Layout().role or "auto"
    if keypad.role and keypad.role ~= role then keypad.first, keypad.resume, keypad.paused = true, nil, nil end
    keypad.role = role
    local spec = Store.Spec()
    if Project.client == "Retail" or not B.Number(spec) then return end
    if B.Number(keypad.spec) and keypad.spec ~= spec then keypad.first, keypad.resume, keypad.paused = true, nil, nil end
    keypad.spec = spec
end
-- Equal points in two trees: the one the bars were built for stays the main tree.
function Store.TiedSpec()
    return K.Active() and data().spec or nil
end

local swapped = {}
local check = B.CheckSlot
function B.CheckSlot(slot, event)
    if K.SwitchSpec() then K.Queue() return end
    forget(slot)
    local owned = B.state.managed[slot]
    -- Learning a talent tree changes the specialization. The old sequence on F or G is then replaced, not locked.
    if K.Active() and B.Table(owned) and owned.dpsRole and owned.dpsSpec ~= Store.Spec()
        and not K.busy and B.Same(read(slot), owned) then -- Put back by the keypad itself: asking again would never end.
        dirty = true
        K.Queue()
        return
    end
    local locked = check(slot, event)
    if locked then -- A second macro of that name looks like a change by hand as well. "Undo" needs to know what was there.
        local keypad = data()
        local entry = B.Table(keypad.undo) and keypad.undo[slot]
            or B.Table(keypad.older) and B.Table(keypad.older.undo) and keypad.older.undo[slot]
        if B.Table(entry) then entry.placed = clone(owned) end
    end
    if locked and K.Active() then
        -- The client can put the bars of the new specialization in place after they were already filled. That arrives as many slots
        -- in one moment. A single slot is the player.
        if swapped.time ~= now() then swapped = {time=now(), n=0, since=settling} end
        swapped.n = swapped.n+1
        recent[slot], settling = {owned=owned, time=now()}, nil
        if swapped.n >= 4 and swapped.since and now()-swapped.since <= 10 and not K.busy then
            data().first, data().resume, settling, dirty = true, "spells", swapped.since, true
            K.Queue()
        end
    end
    return locked
end

-- Nothing is written while the macro window is open. Closing it asks again.
local waiting
local function waitForMacros()
    if waiting == MacroFrame or type(MacroFrame.HookScript) ~= "function" then return end
    waiting = MacroFrame
    MacroFrame:HookScript("OnHide", function() if dirty then K.Queue() end end)
end

-- Up to test 9 a moved macro number locked F and G although their own sequence still lay there. Such a sequence
-- stopped following new spells. The lock ends only while place, text and stored default match exactly.
local function adopt()
    local state = B.state
    local links = B.Table(state.tartarus) and state.tartarus.links
    local records = B.Table(links) and NRF.ReadDPSSequences and NRF.ReadDPSSequences()
    for _, key in ipairs(records and {"F","G"} or {}) do
        local slot = B.Table(links[key]) and links[key].slot
        local content = slot and state.protected[slot] == "changed" and not state.managed[slot] and raw(slot)
        if content and content.kind == "macro" and B.Text(content.name) and NRF.RotationCompiler.IsAddonMacro(content.name) then
            local index, scope = B.MacroLookup(content.name, true)
            for _, record in ipairs(records) do
                local role = record.templateKind
                if scope == "character" and record.key == content.name and record.followOwner ~= nil
                    and record.followOwner == B.Call(UnitGUID, "player") and not record.presetCustom
                    and (key == "F" and (role == "damage" or role == "bear") or key == "G" and (role == "caster" or role == "heal")) then
                    local own = {kind="macro", id=index, name=content.name, key=key, dpsBody=B.RouteBody(record.body),
                        dpsRole=role, dpsClass=Store.Class(), dpsSpec=Store.Spec(), category=key == "F" and "rotation" or "second"}
                    if NRF.VerifyDPSBarMacro(own) then
                        state.managed[slot], state.protected[slot] = own, nil
                        if NRF.RefreshRotationPresets then NRF.RefreshRotationPresets() end
                    end
                end
            end
        end
    end
end

-- Up to test 12 a login could lock an untouched class macro, and the same macro went to the next free slot (zentrale #33).
-- Such a copy is only taken away where the own record says: this slot was empty, NoRushFlow filled it, and it still holds
-- exactly the own macro. One place stays. Everything without that record, and every slot locked by the player, stays.
local function reclaim()
    local state, undo = B.state, data().undo
    if not B.Table(undo) or not B.ClassReceipts then return end
    local order, n = {}, 0
    for _, keys in ipairs({T.rows[2],T.rows[1]}) do for _, key in ipairs(keys) do n = n+1 order[key] = n end end
    for i=#T.clickKeys,1,-1 do n = n+1 order[T.clickKeys[i]] = n end
    for _, own in ipairs(B.ClassReceipts()) do
        local kept, copies = nil, {}
        for slot, owned in pairs(state.managed) do
            if B.Table(owned) and owned.name == own.action.name and same(raw(slot), owned) then kept = slot end
        end
        for slot, entry in pairs(undo) do
            local content = state.protected[slot] == "changed" and not state.managed[slot] and B.Table(entry)
                and B.Table(entry.before) and entry.before.kind == "empty" and not entry.page and order[entry.key]
                and (T.clickIndex[entry.key] ~= nil) == own.click and raw(slot)
            if content and same(content, own.action) then copies[#copies+1] = entry end
        end
        table.sort(copies, function(a, b) return order[a.key] < order[b.key] end)
        local first = not kept and copies[1]
        if first then
            local action, link = clone(own.action), nil
            action.key = first.key
            if own.click then
                local running = B.keypadRun
                B.keypadRun = "follow"
                local item = T.ClickRow()[first.key]
                B.keypadRun = running
                link = item and item.link.slot == first.slot and item.link
                action.buffLink, action.category = link, "buff"
            else
                link = B.Table(state.tartarus) and B.Table(state.tartarus.links) and state.tartarus.links[first.key]
                link = B.Table(link) and link.slot == first.slot
                action.category = T.Purpose(first.key)
            end
            if link then
                state.managed[first.slot], state.protected[first.slot] = action, nil
                kept, own.saved.slot = first.slot, first.slot
                table.remove(copies, 1)
            end
        end
        for _, entry in ipairs(kept and copies or {}) do
            K.busy = true
            local ok, done = pcall(giveBack, entry)
            K.busy = false
            if not ok or not done then break end
            undo[entry.slot], own.saved.slot = nil, kept
        end
    end
end

-- Some reasons end without an event of their own: a talent change, a cursor, a spellbook that is not readable yet. Asked again for a minute.
local tries = 0
local quiet = {talents=true, cursor=true, special=true, noPlan=true, api=true}
local function later(reason)
    if not quiet[reason] or tries >= 5 then return end
    tries = tries+1
    K.Queue(2^tries)
end

-- What the player has put, locked or emptied by hand is the same after this plan.
local function spares(p)
    for slot in pairs(B.state.protected) do
        if p.replace[slot] or p.drop[slot] then return false end
        local live = raw(slot)
        for _, entry in ipairs(live and live.kind == "empty" and p.expect or {}) do
            if entry.slot == slot then return false end
        end
    end
    return true
end

function K.Follow()
    queued = false
    if K.wanted then
        if K.Why() == "combat" then return end
        if not (K.GoOn and K.GoOn()) then K.Click() end
        return K.report
    end
    if not K.Active() or K.busy then return end
    K.SwitchSpec()
    if not dirty or B.loading then return end -- Settled asks again.
    local reason = K.Why()
    if reason == "macroTab" then waitForMacros() end
    if reason then return later(reason) end -- Stays marked. The end of combat, form or special bar asks again.
    turned()
    local keypad = data()
    if keypad.paused then
        dirty = false
        if K.Withdraw then K.Withdraw() end -- A hint opened for the specialization before has nothing to do here.
        return
    end
    adopt()
    reclaim()
    dirty = false
    local turn = keypad.first
    if K.Outdated() and K.Offer then K.Offer() end
    -- After deleting every macro the same step as "Automatic", so that each key gets its own macro back. Where the player has put or
    -- moved something since the last click only the empty places are filled.
    local again = refill and not turn and not K.Outdated() and K.Plan("full")
    local p = again and again.loses == 0 and spares(again) and again or K.Plan(turn and "full" or "follow")
    if not p then dirty = true return later("noPlan") end
    tries = 0
    local click = keypad.resume == "click"
    local late = click or keypad.resume == "spells"
    p.turn, p.resume = turn, turn and keypad.resume
    settling = turn and now() or settling
    keypad.first, keypad.resume, keypad.relink = nil, nil, nil
    if p.owed then dirty = true end
    if not p.work and p.loses == 0 then
        if click and K.Finished then K.Finished({ok=true}) end
        refill = nil
        if turn then
            keypad.built = true
            if p.grid then -- Everything lies where the current layout wants it, except a macro that found no room.
                local owes = p.short and next(p.short) and B.gridVersion and K.Behind()
                keypad.matrix, keypad.unfinished = B.gridVersion or 1, owes and B.gridVersion or nil
            end
            if K.Withdraw then K.Withdraw() end
        end
        return
    end
    local report = run(p)
    if click and K.Finished then K.Finished(report) end
    if refill and not p.stopped then
        refill = nil
        local lines = {}
        for _, line in ipairs(K.RouteLines()) do lines[#lines+1] = line.text end
        if #lines > 0 then say(table.concat(lines, "\n")) end
    end
    if turn and p.stopped then keypad.first, keypad.resume = true, click and "click" or "fight" -- The rest follows after the fight, as the same step.
    elseif turn and not late then
        say(tr("Leisten 1 bis 3 an die Spezialisierung angepasst. „Rückgängig“ im Keypad holt den Stand davor zurück.",
            "Bars 1 to 3 adapted to the specialization. \"Undo\" in the keypad brings back the bars from before."))
    end
    if K.shown then K.shown, K.reason = nil, "stale" end
    for slot, target in pairs(p.idle) do
        if p.drop[slot] and not p.failed[slot] then say(T.Caption(target.key).."  ·  "..idleText) end
    end
    if report.open > 0 then say(tr("Keypad: ", "Keypad: ")..report.rows[1]:gsub("^!%s+", "")) end
    refresh()
    return report
end

-- The earlier request wins: the end of a fight must not wait for a long retry that is already running.
local asked = 0
function K.Queue(delay)
    if not C_Timer or not C_Timer.After then return end
    delay = delay or .8
    local due = now()+delay
    if queued and queued <= due then return end
    queued, asked = due, asked+1
    local mine = asked
    C_Timer.After(delay, function() if mine == asked then K.Follow() end end)
end

function K.Settled() if K.wanted or dirty and K.Active() then K.Queue() end end

-- Both clients report a new spell with LEARNED_SPELL_IN_SKILL_LINE. The older LEARNED_SPELL_IN_TAB is unknown to them.
-- Retail learns with the level, Forever at the trainer: there the open trainer window reports the purchase as well.
local growth = {PLAYER_LEVEL_UP=true, SPELLS_CHANGED=true, LEARNED_SPELL_IN_SKILL_LINE=true, LEARNED_SPELL_IN_TAB=true,
    TRAINER_UPDATE=true, TRAINER_CLOSED=true, PLAYER_TALENT_UPDATE=true,
    PLAYER_SPECIALIZATION_CHANGED=true, ACTIVE_TALENT_GROUP_CHANGED=true, TRAIT_CONFIG_UPDATED=true,
    CHARACTER_POINTS_CHANGED=true, PLAYER_ROLES_ASSIGNED=true, ROLE_CHANGED_INFORM=true, PLAYER_ENTERING_WORLD=true}
local again = {PLAYER_REGEN_ENABLED=true, UPDATE_SHAPESHIFT_FORM=true, UPDATE_BONUS_ACTIONBAR=true, CURSOR_CHANGED=true,
    BAG_UPDATE_DELAYED=true, UPDATE_SHAPESHIFT_FORMS=true, EDIT_MODE_LAYOUTS_UPDATED=true, ACTIONBAR_PAGE_CHANGED=true, UPDATE_VEHICLE_ACTIONBAR=true, UPDATE_OVERRIDE_ACTIONBAR=true, PET_BATTLE_CLOSE=true}
-- After the keypad keys were taken over or given back.
function K.Relink()
    if not K.Active() then return end
    data().relink, dirty = true, true
    K.Queue()
end

-- The player chose another role in the keypad. The button steps through its values, so the last one counts.
function K.Rethink()
    if not K.Active() then return end
    dirty = true
    K.Queue(2)
end

local observing, pagesSeen, formsSeen
function K.OnEvent(event, unit)
    if event == "PLAYER_ENTERING_WORLD" and B.OldMode() and K.OfferKeypad then K.OfferKeypad() end
    if K.wanted and event == "PLAYER_REGEN_ENABLED" then return K.Queue() end
    if not K.Active() or K.busy then return end
    if growth[event] then
        if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
        dirty, tries = true, 0
        if (event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_SKILL_LINE") and settling and now()-settling <= 10 and not data().paused then
            local keypad = data()
            if not keypad.first then keypad.first, keypad.resume = true, "spells" end
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if not (K.Supplies and K.Supplies.Due()) then return end
        dirty = true
    elseif event == "UPDATE_SHAPESHIFT_FORMS" then
        -- The client's own bar can arrive after the spell. Only an own double is a reason to look again.
        local stance, double = B.StanceSpells(), false
        for _, owned in pairs(B.state.managed) do double = double or doubled(owned, stance) end
        -- A new form can be listed after its spells were reported. Its page is only planned from then on.
        local forms = Store.Class() == "DRUID"
            and tostring(T.KnowsForm(7, true)).."/"..tostring(T.KnowsForm(9, true)).."/"..tostring(T.MoonPage and T.MoonPage()) or nil
        local new = forms ~= formsSeen
        formsSeen = forms
        if not double and not new then return end
        dirty = true
    elseif event == "UPDATE_BONUS_ACTIONBAR" and T.ObserveMoon and C_Timer and C_Timer.After then
        C_Timer.After(.3, function() pcall(T.ObserveMoon) end)
    elseif (event == "UPDATE_SHAPESHIFT_FORM" or event == "UPDATE_BONUS_ACTIONBAR") and T.ObserveFormPage and not observing and C_Timer and C_Timer.After then
        -- Forever shows the page of a form only while it is active, in combat too. Placing waits for its end.
        observing = true
        C_Timer.After(.3, function()
            observing = nil
            pcall(T.ObserveFormPage)
            local seen = tostring(T.SeenFormPage(7) or 0).."/"..tostring(T.SeenFormPage(9) or 0)
            if seen ~= pagesSeen then
                pagesSeen, dirty = seen, true
                K.Queue()
            end
        end)
    end
    -- Spellbook and talents arrive a little after the character has entered the world.
    if dirty then K.Queue(event == "PLAYER_ENTERING_WORLD" and 4 or nil) end
end
local events = CreateFrame("Frame")
for event in pairs(growth) do pcall(events.RegisterEvent, events, event) end
for event in pairs(again) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event, unit) K.OnEvent(event, unit) end)
K.events = events

-- /nrf bars check: what lies on the keypad and whether F and G start their sequence.
function K.Diagnose()
    local reason = K.Why()
    if reason then say(label(reason)) elseif not B.BookRead() then say(recognized())
    elseif not K.Active() and K.report and K.report.why == "noTarget" then say(recognized(select(2, B.Spellbook()))) end
    local lines = K.RouteLines()
    if not K.Active() then say(tr("Keypad noch nicht eingesetzt.", "Keypad not used yet.")) end
    for _, line in ipairs(lines) do say(line.text) end
    if not reason and lines[1] and lines[1].key == "F" and lines[1].reason == "macro" and not NRF.char.rotationPresetsOff then
        local drafts = NRF.RotationDrafts and NRF.RotationDrafts()
        if drafts and not drafts.damage and not drafts.bear then say("F  ·  "..recognized(select(2, B.Spellbook()))) end
    end
    local locked = {}
    local links = B.Table(B.state.tartarus) and B.state.tartarus.links or {}
    for _, keys in ipairs(T.rows) do
        for _, key in ipairs(keys) do
            local item = links[key]
            if B.Table(item) and B.state.protected[item.slot] then locked[#locked+1] = T.Caption(key) end
        end
    end
    if #locked > 0 then say(tr("Von Hand geändert, wird nicht nachgezogen: ", "Changed by hand, not updated: ")..table.concat(locked, ", ")) end
    return lines
end
end)
