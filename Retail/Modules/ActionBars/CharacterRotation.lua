-- Character-only bridge for the explicit Tartarus setup. Template steps and
-- launcher bytes always come from the existing rotation preset and compiler.
local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B, M, Store = NRF.Bars, NRF.MacroTools, NRF.RotationStore
local R = {}
NRF.CharacterRotation = R
local keys = {"damage", "heal"}

function R.Pilot()
    local class = Store.Class()
    return (Project.client == "Retail" and class == "WARRIOR")
        or (Project.client == "Forever" and class == "SHAMAN")
end

function R.Eligible(spell)
    if not B.CanMacroSpell(spell) then return false end
    local required = B.Call(C_Spell and C_Spell.GetSpellLevelLearned, spell.id)
    local level = B.Call(UnitLevel, "player")
    return B.Number(level) and level >= 1 and (required == nil or (B.Number(required) and required <= level))
end

local function records()
    if not B.Table(NRF.db) then return end
    local root = NRF.db.rotationStore
    -- Missing is a valid first run. False or malformed data is not.
    if root == nil and Project.client=="Retail" then return {}, 0 end
    if not B.Table(root) then return end
    local data = root[Store.Class()]
    if data == nil then return {}, 0 end
    if not B.Table(data) then return end
    if Project.client=="Retail" and not next(data) then return {}, 0 end
    if not B.Table(data.specs) then return end
    local used = {}
    for _, list in pairs(data.specs) do
        if not B.Table(list) then return end
        for _, record in pairs(list) do
            if not B.Table(record) or not B.Text(record.key) then return end
            used[record.key:lower()] = true
        end
    end
    return used, data.serial or 0
end

-- No global record is changed or shadowed. Even a missing personal launcher
-- still reserves its name, across every specialization of this class.
local function receipt(preset)
    local saved = NRF.char.tartarusLaunchers
    return B.Table(saved) and saved[preset] or nil
end

function R.Read(preset, key, body, spec, previous)
    local saved = receipt(preset)
    local record = B.Table(saved) and saved.record
    if not B.Table(record) or record.preset ~= preset or record.presetCustom
        or record.key ~= key or record.body ~= body or not B.Text(body)
        or not B.Text(saved.guid) or B.Call(UnitGUID, "player") ~= saved.guid
        or saved.class ~= Store.Class() or (not previous and saved.spec ~= spec)
        or not B.Table(record.steps) or #record.steps == 0 then return end
    local used = records()
    if used and not used[key:lower()] then return record end
end

-- Only an exact, current, previously confirmed character launcher may be
-- reconnected at login. No template import, creation or edit from this path.
function R.Restore(restored)
    if not NRF.char or not NRF.char.tartarusLaunchers or NRF.char.rotationPresetsOff
        or not R.Pilot() or Store.TalentChangePending() or InCombatLockdown() then return end
    for _, preset in ipairs(keys) do
        if receipt(preset) then
            local action, record = B.Rotation(Store.Spec(), nil, preset)
            if action and R.Read(preset, action.name, record.body, Store.Spec()) == record
                and NRF.ConnectCharacterRotation(record) and restored then restored[action.name] = true end
        end
    end
end

-- Display only the character launcher that the normal verifier recognizes.
-- Never put a synthetic entry into the user's editable class/spec list.
function R.DisplayDamage()
    if not NRF.char or NRF.char.rotationPresetsOff or Store.TalentChangePending()
        or Store.SpecKey()~=Store.Spec() then return end
    local saved=receipt("damage")
    if not B.Table(saved) or not B.Table(saved.record) or not B.Text(saved.record.label) then return end
    local action,record=B.Rotation(Store.Spec(),nil,"damage")
    if not action or record~=saved.record then return end
    local bound=B.state and B.state.profile=="tartarus" and B.ValidSlot(saved.slot)
        and B.Same(B.Read(saved.slot),action) and B.Tartarus.Resolve("F")==saved.slot
    return record,bound
end

local function blankName(plan)
    local used, serial = records()
    if not used or not B.Number(serial) or serial < 0 or serial % 1 ~= 0 then return end
    for _, key in pairs(NRF.char.presetKeys or {}) do
        if not B.Text(key) then return end
        used[key:lower()] = true
    end
    for i=1,512 do
        local key = NRF.RotationBrand.keyPrefix .. (serial+i)
        if #key > 16 then return end
        if not used[key:lower()] and not plan.book.names[key:lower()] and not M.Held(key)
            and not plan.reserved[key] and not _G[NRF.RotationCompiler.ButtonName(key)] then return key end
    end
end

-- A saved F or G is never displaced. A setup-owned secure button may be
-- refreshed on explicit request only when its actual macro bytes stay equal.
function R.Offer(plan, preset, key, slot, want)
    if not want or not slot or not plan.book or NRF.char.rotationPresetsOff
        or (NRF.char.presetKeys ~= nil and not B.Table(NRF.char.presetKeys))
        or (NRF.char.tartarusLaunchers ~= nil and not B.Table(NRF.char.tartarusLaunchers)) then return end
    local live, owned = B.Read(slot), B.state.managed[slot]
    if not live or B.state.protected[slot] or B.Tartarus.Reserved(slot,key,true) then return end
    local stored = NRF.char.presetKeys and NRF.char.presetKeys[preset]
    local saved = receipt(preset)
    if saved and not stored then return end
    local name, active, old
    if stored then
        if not B.Text(stored) or plan.reserved[stored] then return end
        name = stored
        active, old = B.Rotation(plan.spec, saved and name or nil, preset)
        if not active or not old then return end
        if not saved then
            local root = NRF.db.rotationStore[plan.class]
            if Store.PersonalKeys({},root)[name] or old.presetCustom
                or old.presetSig ~= want.presetSig or old.resetMode ~= want.resetMode
                or not M.Equal(old.steps,want.steps) or old.attack ~= want.attack
                or old.fallback or not M.Equal(old.priority,want.priority) then return end
        end
    else
        if live.kind ~= "empty" or plan.capacity < 1 or M.createDenied or type(CreateMacro) ~= "function" then return end
        name = blankName(plan)
        if not name then return end
    end
    if owned and (owned.key ~= key or not B.Same(owned,live)) then return end
    local placed = live.kind ~= "empty"
    if placed and (not active or not B.Same(live,active)) then return end
    if saved and (not B.Table(saved) or saved.slot ~= slot or (placed and not owned)) then return end
    local record = Store.Clone(want)
    record.key, record.preset = name, preset
    local compiled = NRF.CompileCharacterRotation(record)
    if not compiled or not compiled.runner or compiled.runner.count < 1 then return end
    record.body, record.macroFormat = compiled.body, NRF.RotationCompiler.MACRO_FORMAT
    local entry = {name=name, body=record.body, icon=NRF.RotationCompiler.QUESTION_ICON}
    if not M.Captured(entry) then return end
    local retained
    if old and old.body ~= record.body then
        -- A new opener (e.g. Flame Shock) changes launcher text. No edits.
        -- Keep a still-learned starter on F. The planner may offer the opener
        -- separately on a free attack key. G can still take its current heals.
        if not saved or not placed or preset ~= "damage" or old.attack ~= record.attack
            or old.resetMode ~= record.resetMode then return nil, "different" end
        for _,step in ipairs(old.steps) do
            local present
            for _,known in ipairs(record.steps) do
                if M.Equal(step,known) then present=true break end
            end
            if not present then return nil, "different" end
        end
        retained,record,entry.body = true,Store.Clone(old),old.body
    end
    if saved and not R.Read(preset,name,record.body,plan.spec,true) then return end
    local update = saved and (saved.spec ~= plan.spec or not M.Equal(old,record)) or false
    if not old then plan.capacity = plan.capacity-1 end
    plan.reserved[name] = true
    return {preset=preset,key=key,slot=slot,entry=entry,record=record,create=not old,
        update=update,retained=retained,placed=placed,saved=saved and Store.Clone(saved) or nil}
end

function R.Prepare(plan, offer, book)
    local preset, key, record = offer.preset, offer.entry.name, offer.record
    local names = NRF.char.presetKeys or {}
    local used = records()
    if not used or not M.Equal(receipt(preset),offer.saved) then return end
    if offer.create then
        if names[preset] or used[key:lower()] or M.Held(key) or _G[NRF.RotationCompiler.ButtonName(key)]
            or select(2,B.MacroLookup(key)) ~= "missing" then return end
        local after = M.Create(book,offer.entry)
        if not after then return end
        book = after
    elseif names[preset] ~= key then return end
    if B.Blocked() or not B.CursorFree() or Store.TalentChangePending()
        or Store.Class() ~= plan.class or Store.Spec() ~= plan.spec
        or not M.Equal(book,M.Library()) or not M.Ready(book)
        or not M.Equal(receipt(preset), offer.saved) or NRF.char.rotationPresetsOff
        or not M.Equal(NRF.SetupRotationWants(),plan.wants) then return end
    if offer.create or offer.update then
        used = records()
        if not used or used[key:lower()] or (offer.create and (NRF.char.presetKeys or {})[preset]) then return end
        if not NRF.ConnectCharacterRotation(record) then return end
        NRF.char.presetKeys = NRF.char.presetKeys or {}
        NRF.char.presetKeys[preset] = key
        NRF.char.tartarusLaunchers = NRF.char.tartarusLaunchers or {}
        NRF.char.tartarusLaunchers[preset] = {guid=book.owner.guid,class=plan.class,
            spec=plan.spec,slot=offer.slot,record=record}
    else
        local action, original = B.Rotation(plan.spec,nil,preset)
        if not action or action.name ~= key or not M.Equal(original.steps, record.steps)
            or original.body ~= record.body or not NRF.ConnectCharacterRotation(original) then return end
    end
    return book
end
end)
