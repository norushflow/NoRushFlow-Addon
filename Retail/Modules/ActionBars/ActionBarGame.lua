local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
local B = {}
NRF.Bars = B

-- Geschützte Werte niemals indexieren, vergleichen oder formatieren.
function B.Public(v) return not (issecretvalue and issecretvalue(v)) end
function B.Number(v) return B.Public(v) and type(v)=="number" and v==v end
function B.Text(v) return B.Public(v) and type(v)=="string" and v~="" end
function B.Table(v) return B.Public(v) and type(v)=="table" end
function B.Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok and B.Public(a) and B.Public(b) and B.Public(c) and B.Public(d) and B.Public(e) then
        return a, b, c, d, e
    end
end

function B.SpellName(id)
    if not B.Number(id) or id <= 0 then return end
    local info = B.Call(C_Spell and C_Spell.GetSpellInfo, id)
    if B.Table(info) and B.Text(info.name) then
        return info.name, B.Public(info.iconID) and info.iconID or nil
    end
    local name, _, icon = B.Call(GetSpellInfo, id)
    if B.Text(name) then return name, icon end
end

-- Ohne bekannte Kontogrenze lässt sich ein Charaktermakro nicht sicher erkennen.
local macroBase
function B.MacroBase()
    if macroBase then return macroBase end
    local base=B.Number(MAX_ACCOUNT_MACROS) and MAX_ACCOUNT_MACROS
    local constants=Constants
    if not base and B.Table(constants) and B.Table(constants.MacroConsts) then
        local value=constants.MacroConsts.MAX_ACCOUNT_MACROS
        if B.Number(value) then base=value end
    end
    if base and base>=1 then macroBase=base;return base end
end

-- Nur den Makronamen lesen. Bevorzugt die aktuelle C_Macro-API; GetMacroInfo
-- bleibt als Rückfall, weil dort geschützte Icon-/Textwerte den Namen nicht
-- mit verwerfen dürfen.
function B.MacroName(index)
    local api=C_Macro
    if B.Table(api) and type(api.GetMacroName)=="function" then
        local ok,name=pcall(api.GetMacroName,index)
        if ok and B.Text(name) then return name end
    end
    if type(GetMacroInfo)~="function" then return end
    local ok,name=pcall(GetMacroInfo,index)
    if ok and B.Text(name) then return name end
end

-- Sucht ausschließlich im Charakterbereich. Ein accountweites Makro wird nie
-- als Ersatz verwendet, auch wenn es denselben Namen hat.
function B.MacroLookup(name, rejectAliases)
    if not B.Text(name) then return end
    local alias = rejectAliases and name:lower()
    local base=B.MacroBase()
    local account,character=B.Call(GetNumMacros)
    if not base or not B.Number(account) or not B.Number(character) then return nil,"api" end
    local found, unreadable
    for n=1,character do
        local index=base+n
        local current = B.MacroName(index)
        if not current then unreadable = true end
        if current==name or (alias and current and current:lower()==alias) then
            if found or current~=name then return nil,"ambiguous" end
            found=index
        end
    end
    if unreadable then return nil,"api",true end
    for n=1,math.min(account,base) do
        local current = B.MacroName(n)
        if not current then return nil,"api",true end
        if current==name or (alias and current:lower()==alias) then return nil,found and "ambiguous" or "account" end
    end
    if found then return found,"character" end
    if NRF.MacroTools and NRF.MacroTools.Held(name) then return nil,"removed" end
    return nil,"missing"
end

-- Only the normal Blizzard bars. Page two, stances, vehicles and possess slots are excluded.
B.offsets = {0, 60, 48, 24, 36, 144, 156, 168}
local slotLimit = B.Number(NUM_ACTIONBAR_SLOTS) and NUM_ACTIONBAR_SLOTS or 180
function B.ValidSlot(slot)
    return B.Number(slot) and slot % 1 == 0 and slot > 0 and slot <= slotLimit
        and (slot <= 12 or (slot >= 25 and slot <= 72) or (slot >= 145 and slot <= 180))
end

local special = {"HasVehicleActionBar", "HasOverrideActionBar", "HasTempShapeshiftActionBar",
    "HasPossessBar", "HasBonusActionBar"}
function B.Blocked()
    if B.inWorld == false or B.Call(InCombatLockdown) ~= false then return true end
    if C_PetBattles and C_PetBattles.IsInBattle and B.Call(C_PetBattles.IsInBattle) ~= false then return true end
    for _, key in ipairs(special) do
        local check = C_ActionBar and C_ActionBar[key] or _G[key]
        if check and B.Call(check) ~= false then return true end
    end
    local page = C_ActionBar and C_ActionBar.GetActionBarPage or GetActionBarPage
    return page and B.Call(page) ~= 1
end

-- Bonus pages remain excluded from ordinary writes. Only explicit Cat/Bear plans use this adapter.
function B.ValidFormSlot(slot, page)
    local _, class = B.Call(UnitClass, "player")
    return Project.client == "Retail" and class == "DRUID" and (page == 7 or page == 9)
        and NUM_ACTIONBAR_PAGES == 6 and NUM_ACTIONBAR_BUTTONS == 12
        and B.Number(slot) and slot % 1 == 0 and slot <= slotLimit
        and slot > (page-1)*12 and slot <= page*12
        and B.Call(C_ActionBar and C_ActionBar.GetBonusBarIndexForSlot, slot) == page
end

function B.Read(slot, requiredMacroIndex, formPage)
    if (formPage and not B.ValidFormSlot(slot, formPage) or not formPage and not B.ValidSlot(slot))
        or type(GetActionInfo) ~= "function" then return end
    local ok, kind, id, sub = pcall(GetActionInfo, slot)
    if not ok or not B.Public(kind) or not B.Public(id) then return end
    local has = C_ActionBar and C_ActionBar.HasAction or HasAction
    if kind == nil then
        if id == nil and B.Public(sub) and sub == nil and B.Call(has, slot) == false then return {kind = "empty"} end
        return
    end
    if (kind == "spell" or kind == "macro") and B.Number(id) and id > 0 then
        if kind == "macro" then
            if not B.Public(sub) then return end
            -- A spell or item macro may report the associated spell/item ID instead of the macro index.
            if sub == "spell" or sub == "item" then
                local name = B.Call(C_ActionBar and C_ActionBar.GetActionText, slot)
                local book = B.Text(name) and NRF.MacroTools and NRF.MacroTools.Library()
                id = book and book.names[name:lower()]
                if not id or id < 1 then return nil, "SUB" end
            end
            if requiredMacroIndex and id ~= requiredMacroIndex then return nil, "INDEX" end
        end
        return {kind = kind, id = id}
    end
    return {kind = "foreign"}
end

function B.Same(a, b)
    return B.Table(a) and B.Table(b) and a.kind == b.kind and a.id == b.id
end

-- The client's own line endings are not an edit.
function B.RouteBody(text)
    if B.Text(text) then return (text:gsub("\r\n","\n"):gsub("\n$","")) end
end
function B.Rotation(spec, existingName, preset, blockBody)
    preset = preset or "damage"
    if preset ~= "damage" and preset ~= "heal" then return end
    local key = B.Table(NRF.char.presetKeys) and NRF.char.presetKeys[preset]
    if not B.Text(key) or not key:match("^NRFRot%d+$") or (existingName and existingName ~= key) then
        return nil, nil, "noPreset", "KEY"
    end
    local index, scope, unreadable = B.MacroLookup(key)
    if unreadable then return nil, nil, "macroUnverified", "NAMES" end
    if not index then
        local missing = scope == "missing" or scope == "removed"
        return nil, nil, missing and "macroMissing" or "macroUnverified", scope == "ambiguous" and "DUP" or "SCOPE"
    end
    local store = NRF.RotationStore
    local data = B.Table(NRF.db.rotationStore) and NRF.db.rotationStore[store.Class()]
    local name, _, body = B.Call(GetMacroInfo, index)
    if name ~= key or not B.Text(body) then return nil, nil, "macroUnverified", "INFO" end
    local own = NRF.char.tartarusLaunchers
    if B.Table(own) and own[preset] then
        local rec = NRF.CharacterRotation.Read(preset,key,body,spec or store.Spec(),existingName)
        local stage
        if not rec and preset=="damage" and NRF.ReadKeypadStarter then
            rec=NRF.ReadKeypadStarter(key,index,body,spec or store.Spec())
            stage="EOL"
        end
        if not rec or (blockBody and blockBody ~= rec.body) then return nil,nil,"macroDiff","SETUP" end
        return {kind="macro",id=index,name=key,preset=preset},rec,nil,stage
    end
    if not B.Table(data) or not B.Table(data.specs) then return nil, nil, "noPreset", "CLASS" end
    local eol
    if blockBody and body ~= blockBody then
        local crlf = blockBody:gsub("\n", "\r\n")
        eol = body == crlf or body == crlf.."\r\n" or body == blockBody.."\n"
    end
    -- The shared launcher may still belong to the previous spec while its replacement is loading.
    -- Only an already managed slot may match that older record. New placements require the active spec.
    local activeSpec=spec or store.Spec()
    local lists={}
    if existingName then
        for key,list in pairs(data.specs) do lists[key]=store.ViewSpec and store.ViewSpec(key,list) or list end
    else
        local list=data.specs[activeSpec]
        lists[1]=store.ViewSpec and store.ViewSpec(activeSpec,list) or list
    end
    local reason, stage = "noPreset", "SPEC"
    for _, list in pairs(lists) do
        if B.Table(list) then
            if stage == "SPEC" then stage = "RECORD" end
            for _, record in ipairs(list) do
                if B.Table(record) and record.preset == preset and record.key == key then
                    if record.presetCustom then
                        if reason == "noPreset" then stage = "CUSTOM" end
                    elseif B.Text(record.body) and B.RouteBody(record.body) == B.RouteBody(body) then
                        return {kind = "macro", id = index, name = key, preset = preset}, record, nil, eol and "EOL" or nil
                    elseif B.Text(record.body) then
                        reason, stage = "macroDiff", "TEXT"
                    end
                end
            end
        end
    end
    return nil, nil, reason, stage
end

function B.VerifiedMacro(action, previous)
    if action.dpsRole then return NRF.VerifyDPSBarMacro and NRF.VerifyDPSBarMacro(action) end
    if action.classSpell then return B.VerifyClass(action) end
    if action.healBody then return B.Tartarus.VerifyHeal(action) end
    local live, _, reason = B.Rotation(nil, previous and action.name or nil, action.preset)
    return B.Same(live, action) and live.name == action.name, reason
end

local function cursor()
    if type(GetCursorInfo) ~= "function" then return end
    local ok, kind, index, _, id, base = pcall(GetCursorInfo)
    if not ok or not B.Public(kind) or not B.Public(index) or not B.Public(id) or not B.Public(base) then return end
    if kind == nil then return {kind = "empty"} end
    if kind == "spell" then return {kind = kind, id = id, base = base} end
    if kind == "macro" then return {kind = kind, id = index} end
end

local function matchesCursor(entry)
    local current = cursor()
    return B.Same(current, entry) or (current and current.kind == "spell" and entry.kind == "spell"
        and (current.base == entry.id or (entry.override and current.id == entry.override)))
end

function B.CanPlace(plan)
    if type(GetActionInfo) ~= "function" or type(GetCursorInfo) ~= "function"
        or type(PlaceAction) ~= "function" or type(PickupAction) ~= "function" or type(ClearCursor) ~= "function"
        or not C_Spell or type(C_Spell.PickupSpell) ~= "function"
        or type(C_ActionBar and C_ActionBar.HasAction or HasAction) ~= "function" then return false end
    if plan and type(PickupMacro) ~= "function" then
        for _, change in ipairs(plan.changes) do
            if change.after.kind == "macro" then return false end
        end
    end
    return true
end

function B.CursorFree()
    local current = cursor()
    return current and current.kind == "empty"
end

-- Re-read after pickup. A changed slot or cursor invalidates the plan even inside a single click.
function B.Place(change)
    local slot, before, after = change.slot, change.before, change.after
    local function read() return B.Read(slot, nil, change.formPage) end
    if (change.formPage and not B.ValidFormSlot(slot, change.formPage) or not change.formPage and not B.ValidSlot(slot))
        or not B.Table(before) or not B.Table(after) then return false, "stale" end
    if before.kind ~= "empty" and before.kind ~= "spell" and before.kind ~= "macro" then return false, "stale" end
    if B.Blocked() or not B.CursorFree() then return false, "blocked" end
    if not B.Same(read(), before) then return false, "stale" end
    if before.kind == "macro" and ((after.kind ~= "empty" and not (before.replace and after.kind == "spell"))
        or not B.VerifiedMacro(before)) then
        return false, "stale"
    end
    local ok, result
    if after.kind == "empty" then
        ok, result = pcall(PickupAction, slot)
    else
        local pickup = C_Spell.PickupSpell
        if after.kind == "macro" then
            if not B.VerifiedMacro(after) then return false, "stale" end
            pickup = PickupMacro
        elseif after.kind ~= "spell" then return false end
        ok, result = pcall(pickup, after.id)
        if not ok or not B.Public(result) or result == false then
            if not B.Blocked() and matchesCursor(after) then pcall(ClearCursor) end
            return false
        end
        if not matchesCursor(after) then return false end
        if B.Blocked() then return false, "blocked" end
        if not B.Same(read(), before) or (change.key and not B.Tartarus.Allowed(change, true))
            or (after.kind=="macro" and NRF.MacroTools and not NRF.MacroTools.Ready(nil,nil,true))
            or (change.starter and not NRF.ValidStarterPlacement(change.starter))
            or (after.classSpell and not B.ClassStillAllowed(change))
            or (after.kind == "macro" and not B.VerifiedMacro(after)) then
            if matchesCursor(after) then pcall(ClearCursor) end
            return false, "stale"
        end
        ok, result = pcall(PlaceAction, slot)
        local actual = read()
        -- Remember the ID the slot really reports. Subsequent manual edits must still match exactly.
        if after.override and actual and actual.kind == "spell" and actual.id == after.override then
            after.id = actual.id
        end
        if not B.Same(actual, after) then
            if not B.Blocked() and matchesCursor(after) then pcall(ClearCursor) end
            return false
        end
    end
    if before.kind ~= "empty" and not B.Blocked() and matchesCursor(before) then pcall(ClearCursor) end
    if not B.Same(read(), after) then return false end
    -- A hook can fail after Blizzard has changed the slot. Keep that change undoable.
    if not ok or not B.Public(result) or result == false then return true, "manual" end
    if not B.CursorFree() or B.Blocked() then return true, "blocked" end
    return true
end
end)
