local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local Brand = NRF.RotationBrand
-- Rotation storage: the records per class and specialization in the account database, their
-- serial counter, signatures and the one-time import of the old per-character list. No UI and no macros.
local Bars = NRF.Bars
-- Rotations are stored per class and specialization in the account database, so every
-- character of the same class and spec shares them. The serial counter is per class because
-- character macros (NRFRotN) are shared by all specs of one character.
local STORE_NONE = "none"
local specKey, migrated

local function currentClass()
    local _, class = UnitClass("player")
    return Bars.Text(class) and class or nil
end

-- Classic and current talent tabs expose the points at different positions.
local function talentTab(index)
    local first, name, points, _, spent = Bars.Call(GetTalentTabInfo, index)
    if Bars.Text(first) then return first, points end
    return name, spent
end

local function activeConfig()
    local id = Bars.Call(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if Bars.Number(id) and id > 0 then return id end
    local api = C_SpecializationInfo
    local group = Bars.Call(api and api.GetActiveSpecGroup)
    if Bars.Number(group) then return Bars.Call(api.GetCombatConfigIDForSpecGroup, group) end
end

local function staged()
    if not C_Traits or not C_Traits.ConfigHasStagedChanges then return false end
    local id = activeConfig()
    return Bars.Number(id) and Bars.Call(C_Traits.ConfigHasStagedChanges, id) == true
end

-- Forever has one class spec. Its three visible trees are groups within the active configuration.
local function foreverTree()
    local traits = C_Traits
    if not traits or not traits.GetGroupDisplayInfoByTreeID or not traits.GetGroupCurrencyInfo then return end
    local id = activeConfig()
    local info = Bars.Number(id) and Bars.Call(traits.GetConfigInfo, id)
    local tree = Bars.Table(info) and Bars.Table(info.treeIDs) and info.treeIDs[1]
    if not Bars.Number(tree) then return end
    local groups = Bars.Call(traits.GetGroupDisplayInfoByTreeID, tree)
    if not Bars.Table(groups) or #groups ~= 3 then return end
    local ids, index = {}, {}
    for i, group in ipairs(groups) do
        if not Bars.Table(group) or not Bars.Number(group.groupID) then return end
        ids[i], index[group.groupID] = group.groupID, i
    end
    local totals = Bars.Call(traits.GetGroupCurrencyInfo, id, ids)
    if not Bars.Table(totals) then return end
    local best, selected = 0, STORE_NONE
    for _, group in ipairs(totals) do
        local i = Bars.Table(group) and Bars.Number(group.traitNodeGroupID) and index[group.traitNodeGroupID]
        local currency = i and Bars.Table(group.currencyInfos) and group.currencyInfos[1]
        local spent = Bars.Table(currency) and currency.spent
        if Bars.Number(spent) and spent > 0 and (spent > best or (spent == best and i < selected)) then
            best, selected = spent, i
        end
    end
    local tied = NRF.RotationStore.TiedSpec and NRF.RotationStore.TiedSpec()
    for _, group in ipairs(best > 0 and totals or {}) do
        local currency = Bars.Table(group) and Bars.Table(group.currencyInfos) and group.currencyInfos[1]
        if Bars.Table(currency) and currency.spent == best and index[group.traitNodeGroupID] == tied then selected = tied or selected end
    end
    local label = groups[selected] and groups[selected].displayName
    return selected, Bars.Text(label) and label or nil
end

local function currentSpec()
    local api = C_SpecializationInfo
    if Project.client == "Retail" then
        local index = Bars.Call(api and api.GetSpecialization or GetSpecialization)
        if Bars.Number(index) and index > 0 then
            local id, name = Bars.Call(api and api.GetSpecializationInfo or GetSpecializationInfo, index)
            if Bars.Number(id) and id > 0 then return id, name end
        end
        return STORE_NONE
    end
    local selected, title = foreverTree()
    if selected then return selected, title end
    local chosen = Bars.Call(GetPrimaryTalentTree)
    if not Bars.Number(chosen) and not GetTalentTabInfo and not C_Traits then
        chosen = api and Bars.Call(api.GetSpecialization)
    end
    if Bars.Number(chosen) and chosen >= 1 and chosen <= 3 then
        local label = talentTab(chosen)
        if not Bars.Text(label) and api then label = select(2, Bars.Call(api.GetSpecializationInfo, chosen)) end
        return chosen, label
    end
    local best, tree, label = 0, STORE_NONE
    for index = 1, 3 do
        local name, points = talentTab(index)
        if Bars.Number(points) and (points > best or points == best and best > 0 and NRF.RotationStore.TiedSpec
            and index == NRF.RotationStore.TiedSpec()) then best, tree, label = points, index, name end
    end
    return tree, label
end

local function classData(class)
    local root = NRF.db
    root.rotationStore = type(root.rotationStore) == "table" and root.rotationStore or {}
    local data = root.rotationStore[class]
    if type(data) ~= "table" then
        data = {serial = 0, specs = {}}
        root.rotationStore[class] = data
    end
    data.specs = type(data.specs) == "table" and data.specs or {}
    data.serial = type(data.serial) == "number" and data.serial or 0
    return data
end

local function records()
    local class = currentClass()
    if not class or not NRF.db then return {} end
    local data = classData(class)
    specKey = specKey or currentSpec()
    local list = data.specs[specKey]
    if type(list) ~= "table" then
        list = {}
        data.specs[specKey] = list
    end
    return list, data
end

local function serial()
    local _, data = records()
    return data and data.serial or 0
end

local function setSerial(value)
    local _, data = records()
    if data then data.serial = value end
end

local function signatureOf(record)
    local parts = {record.label or ""}
    for _, step in ipairs(record.steps or {}) do
        parts[#parts + 1] = (step.name or "") .. ":" .. (step.repeats or 1) .. (step.oncePerTarget and "o" or "")
            .. (step.macro or "")
    end
    return table.concat(parts, "|")
end

local function cloneRecord(record)
    if type(record) ~= "table" then return record end
    local copy = {}
    for key, value in pairs(record) do copy[key] = cloneRecord(value) end
    return copy
end

-- Private test packages use the current class store without importing legacy sequences.
local function migrateLegacy()
    migrated = true
    return true
end

local Store = {NONE = STORE_NONE}
NRF.RotationStore = Store
Store.Class, Store.Spec, Store.Records = currentClass, currentSpec, records
Store.TalentChangePending = staged
-- 71542 can retain Mortal Strike in the book after refunding its point.
function Store.HasMortalStrike()
    local id = activeConfig()
    local node = Bars.Number(id) and Bars.Call(C_Traits and C_Traits.GetNodeInfo, id, 105941)
    return Bars.Table(node) and Bars.Number(node.activeRank) and node.activeRank > 0
        and Bars.Table(node.activeEntry) and Bars.Number(node.activeEntry.entryID)
        and node.activeEntry.entryID == 130671 and not staged()
end
Store.Serial, Store.SetSerial = serial, setSerial
Store.Signature, Store.Clone, Store.Migrate = signatureOf, cloneRecord, migrateLegacy
function Store.SpecKey() return specKey end
function Store.SetSpecKey(key) specKey = key end
-- A custom sequence can still have the key it used before it was detached from a default.
function Store.PersonalKeys(current, data)
    local reserved = {}
    local function collect(list)
        for _, record in ipairs(list) do
            if record.key and (not record.preset or record.presetCustom) then reserved[record.key] = true end
        end
    end
    collect(current)
    for _, list in pairs(data and data.specs or {}) do
        if type(list) == "table" and list ~= current then collect(list) end
    end
    return reserved
end
-- nil until the import ran, false while it waits for the specialization, true afterwards.
function Store.Migrated() return migrated end

-- Keep learned or customized variants character-local. Account rows are unchanged
-- references used to identify the user's explicitly adopted or newly created default.
local function deepEqual(a,b,seen)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    seen=seen or {}
    if seen[a] then return seen[a]==b end
    seen[a]=b
    for key,value in pairs(a) do if not deepEqual(value,b[key],seen) then return false end end
    for key in pairs(b) do if a[key]==nil then return false end end
    return true
end
local function characterRows(spec, write)
    local guid=Bars.Call(UnitGUID,"player")
    if not Bars.Text(guid) or not Bars.Table(NRF.char) or (spec~=STORE_NONE and not Bars.Number(spec)) then return end
    local store=NRF.char.rotationFollowV2
    if store==nil and write then store={owner=guid,specs={}};NRF.char.rotationFollowV2=store end
    if not Bars.Table(store) or store.owner~=guid or not Bars.Table(store.specs) then return end
    local rows=store.specs[spec]
    if rows==nil and write then rows={}; store.specs[spec]=rows end
    if Bars.Table(rows) then return rows end
end
local function getLocal(spec, base)
    local rows=characterRows(spec,false)
    local row=rows and base and rows[base.key]
    if Bars.Table(row) and Bars.Table(row.base) and deepEqual(row.base,base)
        and (row.deleted==true or (Bars.Table(row.record) and row.record.key==base.key)) then return row end
end
local function viewSpec(spec,base)
    if not Bars.Table(base) or not characterRows(spec,false) then return base end
    local out, changed={},false
    for _,record in ipairs(base) do
        local row=Bars.Table(record) and getLocal(spec,record)
        if row then
            changed=true
            if not row.deleted then out[#out+1]=row.record end
        else
            out[#out+1]=record
        end
    end
    return changed and out or base
end
local function viewRecords()
    local base,data=records()
    return viewSpec(specKey,base),data
end
local function activeBase(target)
    local base,data=records()
    for i, record in ipairs(base) do
        if Bars.Table(record) and record.key==target.key then
            local row=getLocal(specKey,record)
            if (row and not row.deleted and row.record==target) or (not row and record==target) then
                return record,i,base,row,data
            end
        end
    end
end
function Store.PutFollow(prior,updated)
    if not Bars.Table(prior) or not Bars.Table(updated) or prior.key~=updated.key then return false end
    local base,_,_,existing=activeBase(prior)
    local rows=base and characterRows(specKey,true)
    if not rows then return false end
    if rows[base.key] and not existing then return false end
    rows[base.key]={base=existing and existing.base or cloneRecord(base),record=updated}
    return true
end
function Store.FollowReady(prior)
    if not Bars.Table(prior) then return false end
    local base,_,_,existing=activeBase(prior)
    if not base then return false end
    local rows=characterRows(specKey,false)
    local save=NRF.char.rotationFollowV2
    if save~=nil and not rows then
        local guid=Bars.Call(UnitGUID,"player")
        if not Bars.Table(save) or save.owner~=guid or not Bars.Table(save.specs) or save.specs[specKey]~=nil then return false end
    end
    return not rows or rows[base.key]==nil or existing~=nil
end
function Store.Append(record)
    local base=records()
    base[#base+1]=record
    return record
end
function Store.Save(prior,record)
    if not prior then return Store.Append(record) end
    local base,i,list,row=activeBase(prior)
    if not base then return false end
    if row then row.record=record else list[i]=record end
    return true
end
function Store.Remove(prior)
    local base,i,list,row=activeBase(prior)
    if not base then return false end
    if row then row.deleted,row.record=true,nil else table.remove(list,i) end
    return true
end
Store.ViewSpec, Store.BaseRecords, Store.Records = viewSpec, records, viewRecords
end)
