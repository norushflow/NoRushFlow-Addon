local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
local Bars = NRF.Bars
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end
local panel, title, nameBox, hint
local controls = {rows={}, actions={}, mouseovers={}}
local draft, editing, spells, resetMode
local upcoming, previewOffset = {}, 0
local extras, extraHeading = {}, nil
local EXTRA_ROW, EXTRA_MAX = 26, 6
local loadedSteps -- the saved step list the open draft was copied from
local leftPage, rightPage = 0, 0
local draw
local Compiler, Store = NRF.RotationCompiler, NRF.RotationStore
local currentClass, currentSpec, records = Store.Class, Store.Spec, Store.Records
local serial, setSerial, migrateLegacy = Store.Serial, Store.SetSerial, Store.Migrate

function NRF.GetRotationSpells(unsorted)
    local list, seen, byID = {}, {}, {}
    local function add(name, icon, assistant, id, rank)
        if not Bars.Text(name) then return end
        local entry = {name = name, icon = icon, assistant = assistant, id = id, rank = rank}
        local index = seen[name]
        if not index then
            list[#list + 1] = entry
            seen[name] = #list
        elseif rank and rank > (list[index].rank or 0) then
            list[index] = entry
        end
        return entry
    end
    local function remember(id, entry)
        if Bars.Number(id) and id > 0 then byID[id] = entry or byID[id] or false end
    end
    local function learn(item, active)
        if not Bars.Table(item) or not Bars.Public(item.itemType) then return end
        local id = Bars.Number(item.spellID) and item.spellID > 0 and item.spellID or item.actionID
        local entry = false
        if active and item.itemType == Enum.SpellBookItemType.Spell and Bars.Public(item.isOffSpec)
            and not item.isOffSpec and Bars.Public(item.isPassive) and not item.isPassive and Bars.Number(id) and id > 0 then
            local rank = Bars.Text(item.subName) and tonumber(item.subName:match("%d+"))
            entry = add(item.name, Bars.Public(item.iconID) and item.iconID or nil, nil, id, rank) or false
            if entry and Bars.Number(item.actionID) and item.actionID > 0 then entry.actionID = item.actionID end
        elseif item.itemType ~= Enum.SpellBookItemType.Spell
            and item.itemType ~= Enum.SpellBookItemType.FutureSpell then return end
        remember(item.actionID, entry)
        remember(item.spellID, entry)
    end
    local assisted = Project.client == "Retail" and C_AssistedCombat
    if assisted and Bars.Call(assisted.IsAvailable) and C_Spell then
        local spellID = Bars.Call(assisted.GetActionSpell)
        local spell = Bars.Number(spellID) and spellID > 0 and Bars.Call(C_Spell.GetSpellInfo, spellID)
        if Bars.Table(spell) then add(spell.name, spell.iconID, spellID) end
    end
    local api = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local count = api and bank and Enum.SpellBookItemType and Bars.Call(api.GetNumSpellBookSkillLines)
    if Bars.Number(count) and count <= 100 then
        for line = 1, count do
            local info = Bars.Call(api.GetSpellBookSkillLineInfo, line)
            if Bars.Table(info) and Bars.Number(info.itemIndexOffset) and Bars.Number(info.numSpellBookItems)
                and info.numSpellBookItems <= 1000 then
                local active = Bars.Public(info.offSpecID) and (not info.offSpecID or info.offSpecID == 0)
                for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    learn(Bars.Call(api.GetSpellBookItemInfo, slot, bank), active)
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo and IsPassiveSpell
        and GetSpellBookItemName and GetSpellBookItemTexture then
        for line = 1, GetNumSpellTabs() do
            local _, _, offset, size = GetSpellTabInfo(line)
            for slot = offset + 1, offset + size do
                local kind, id = GetSpellBookItemInfo(slot, "spell")
                if kind == "SPELL" and not IsPassiveSpell(slot, "spell") then
                    local name, sub = GetSpellBookItemName(slot, "spell")
                    local rank = Bars.Text(sub) and tonumber(sub:match("%d+"))
                    local entry = add(name, GetSpellBookItemTexture(slot, "spell"), nil, id, rank)
                    if Bars.Number(id) then byID[id] = entry end
                end
            end
        end
    end
    if unsorted then return list, byID end
    table.sort(list, function(a,b)
        if a.assistant ~= b.assistant then return a.assistant ~= nil end
        return a.name < b.name
    end)
    return list, byID
end

-- Spells of the edited default sequence that are not learned yet, with their level. kind is
-- the record's preset ("damage" or "heal"); own sequences follow no default and list none.
-- They are shown in the preview below the steps, never in the pickable spell list.
local function upcomingSpells(learned, kind)
    local list = {}
    if kind ~= "damage" and kind ~= "heal" then return list end
    local classes = NRF.RotationPresets and NRF.RotationPresets[Project.client]
    local data = classes and classes[currentClass() or ""]
    local level = UnitLevel("player")
    local levelOf = (C_Spell and C_Spell.GetSpellLevelLearned) or GetSpellLevelLearned
    if type(data) ~= "table" or not Bars.Number(level) or not levelOf then return list end
    local seen = {}
    for _, spell in ipairs(learned) do seen[spell.name] = true end
    local function consider(id)
        if not Bars.Number(id) then return end
        local ok, required = pcall(levelOf, id)
        if not (ok and Bars.Number(required) and required > level) then return end
        local name, icon = Bars.SpellName(id)
        if Bars.Text(name) and not seen[name] then
            seen[name] = true
            list[#list + 1] = {name = name, icon = icon, level = required, locked = true}
        end
    end
    local function walk(group)
        if type(group) ~= "table" then return end
        for _, key in ipairs({"once", "cycle", "cd", "priority"}) do
            for _, entry in ipairs(group[key] or {}) do
                if type(entry) == "table" then
                    for _, id in ipairs(entry) do consider(id) end
                else
                    consider(entry)
                end
            end
        end
    end
    local template, _, heal = NRF.RotationTemplate()
    if kind == "damage" then
        walk(data.start)
        if template ~= data.start then walk(template) end
    else
        walk(heal)
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return list
end

NRF.UpcomingRotationSpells = upcomingSpells

-- Learned spells that deserve an own key next to the sequence, in the order of
-- NRF.RotationExtras. Rows can be dragged onto the action bars; nothing is placed automatically.
-- Spells a later level brings follow greyed out with that level, like the preview of the steps.
local function extraSpells(learned)
    local list, later = {}, {}
    local level = UnitLevel and Bars.Call(UnitLevel, "player")
    local levelOf = (C_Spell and C_Spell.GetSpellLevelLearned) or GetSpellLevelLearned
    local classes = NRF.RotationExtras and NRF.RotationExtras[Project.client]
    local data = classes and classes[currentClass() or ""]
    if not data then return list end
    local byName = {}
    for _, spell in ipairs(learned) do byName[spell.name] = spell end
    local seen = {}
    for _, entry in ipairs(data) do
        local id = entry[1]
        local name, icon = Bars.SpellName(id)
        local spell = Bars.Text(name) and byName[name]
        if spell and not seen[name] then
            seen[name] = true
            list[#list + 1] = {id = spell.id or id, name = name, icon = spell.icon, group = entry[2]}
        elseif Bars.Text(name) and not seen[name] and levelOf and Bars.Number(level) then
            local ok, required = pcall(levelOf, id)
            if ok and Bars.Number(required) and required > level then
                seen[name] = true
                later[#later + 1] = {id = id, name = name, icon = icon, group = entry[2], level = required, locked = true}
            end
        end
    end
    table.sort(later, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    for _, spell in ipairs(later) do list[#list + 1] = spell end
    return list
end
NRF.ExtraRotationSpells = extraSpells

local templateDraft
local function start(index, template)
    templateDraft = template
    editing, draft, spells = index, {}, NRF.GetRotationSpells()
    local old = template or records()[index]
    upcoming, previewOffset = upcomingSpells(spells, old and old.preset), 0
    extras = extraSpells(spells)
    loadedSteps = old and old.steps
    resetMode=old and old.resetMode or "none"
    if old then
        for i, step in ipairs(old.steps) do draft[i] = step end
    end
    leftPage, rightPage = 0, 0
    nameBox:SetText(old and old.label or "")
    draw()
end

local runners = {}
local questionIcon, tooltipLine = Compiler.QUESTION_ICON, Compiler.TOOLTIP_LINE
local actionBars = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button",
    "MultiBar6Button", "MultiBar7Button",
}
local iconLayers = {}
local refreshPending

local normalizedMacroBody = Bars.RouteBody

-- Macro indices can move after the first lookup. Repeat the personal check
-- immediately before configuring a block and before forwarding its key.
local function liveBody(body,index,starter,slot)
    if not Bars.Text(body) then return end
    if starter then
        local saved=NRF.char and NRF.char.tartarusLaunchers
        local damage=Bars.Table(saved) and saved.damage
        local protected=Bars.Table(damage) and damage.record==starter and Bars.state and Bars.state.protected[damage.slot]
        if (protected or body~=starter.body)
            and NRF.ReadKeypadStarter(starter.key,index,body,Store.Spec(),slot)~=starter then return end
    end
    return normalizedMacroBody(body)
end

-- This overlay is cosmetic. Never drive native button visibility. Permission
-- can change between the click and the timer. PLAYER_REGEN_ENABLED repaints.
local function mayPaint(region)
    return Bars.Table(region) and Bars.Call(region.IsForbidden,region)==false
        and Bars.Call(region.CanChangeProtectedState,region)==true
end

local function paintRotationIcon(button, icon, texture)
    local entry = iconLayers[button]
    if not entry and not texture then return end
    if Bars.Call(InCombatLockdown)~=false or not mayPaint(button)
        or not Bars.Table(icon) or Bars.Call(icon.IsForbidden,icon)~=false then return end
    if not entry then
        entry = {layer=button:CreateTexture(nil,"ARTWORK",nil,1)}
        iconLayers[button] = entry
    end
    local layer = entry.layer
    if not mayPaint(layer) then return end
    if not texture then layer:Hide() return end
    if not entry.ready then
        layer:SetAllPoints(icon)
        layer:SetTexCoord(icon:GetTexCoord())
        entry.ready = true
    end
    layer:SetTexture(texture)
    layer:SetVertexColor(icon:GetVertexColor())
    layer:Show()
end

local function queueIconRefresh()
    if refreshPending or not C_Timer or (not next(runners) and not next(iconLayers))
        or Bars.Call(InCombatLockdown)~=false then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        if Bars.Call(InCombatLockdown)~=false then return end
        local getTexture = C_ActionBar and C_ActionBar.GetActionTexture or GetActionTexture
        local base = Bars.MacroBase()
        local macroRunners = {}
        for _, prefix in ipairs(actionBars) do
            for slot = 1, 12 do
                local button = _G[prefix .. slot]
                if Bars.Table(button) and Bars.Call(button.IsForbidden,button)==false then
                    local icon = button.icon or button.Icon
                    local action = button.action
                    if not Bars.Number(action) then action = button:GetAttribute("action") end
                    local texture
                    if Bars.Table(icon) and Bars.Call(icon.IsForbidden,icon)==false and Bars.Number(action) then
                        local runner = macroRunners[action]
                        if runner == nil then
                            local kind, index, sub = Bars.Call(GetActionInfo, action)
                            if kind == "macro" and (sub == "spell" or sub == "item") then
                                local label = Bars.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText, action)
                                index = Bars.Text(label) and Bars.MacroLookup(label)
                            end
                            if kind == "macro" and base and Bars.Number(index) and index > base then
                                local actual, _, body = Bars.Call(GetMacroInfo, index)
                                runner = actual and runners[actual]
                                if not (runner and runner.rotationBody and
                                    runner.rotationBody == normalizedMacroBody(body)) then
                                    runner = nil
                                end
                            end
                            macroRunners[action] = runner or false
                        end
                        if runner then
                            if runner.rotationBody:sub(1, #tooltipLine) == tooltipLine then
                                -- A native once-per-target opener takes precedence while WoW reports its icon.
                                texture = Bars.Call(getTexture, action)
                            end
                            if not texture or texture == questionIcon then
                                local step = runner:GetAttribute("next")
                                texture = Bars.Number(step) and runner.rotationIcons[step]
                            end
                        end
                    end
                    paintRotationIcon(button, icon, texture)
                end
            end
        end
    end)
end

local quietUntil, errorFilter
local function installRotationErrorFilter()
    local frame = UIErrorsFrame
    if not frame or frame:IsForbidden() or frame:IsProtected() or InCombatLockdown() then return end
    local onEvent = frame:GetScript("OnEvent")
    if not onEvent or errorFilter then return end
    errorFilter = function(self, event, ...)
        -- The macro marks each key press before attempting a cast.
        if event == "UI_ERROR_MESSAGE" and quietUntil and GetTime() <= quietUntil then return end
        return onEvent(self, event, ...)
    end
    frame:SetScript("OnEvent", errorFilter)
end

local sequenceButtonName = Compiler.ButtonName

-- Channeled spells (ID list in the compiler) run only while no other line casts; a spell tooltip's "Channeled" cast line finds the rest.
local channelCache = {}
local function isChanneled(name)
    if not Bars.Text(name) then return false end
    local cached = channelCache[name]
    if cached ~= nil then return cached end
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, name)
    local id = Bars.Table(info) and Bars.Number(info.spellID) and info.spellID
    if not id then return false end
    if Compiler.CHANNELED[id] then channelCache[name] = true return true end
    local word = _G.SPELL_CAST_CHANNELED
    local data = C_TooltipInfo and C_TooltipInfo.GetSpellByID and Bars.Call(C_TooltipInfo.GetSpellByID, id)
    local lines = Bars.Table(data) and Bars.Table(data.lines) and data.lines
    if not (lines and #lines > 0 and Bars.Text(word)) then return false end
    local found = false
    for _, line in ipairs(lines) do
        if Bars.Table(line) then
            local left, right = line.leftText, line.rightText
            if (Bars.Text(left) and left:find(word, 1, true)) or (Bars.Text(right) and right:find(word, 1, true)) then
                found = true
            end
        end
    end
    channelCache[name] = found
    return found
end

-- The presets build macro blocks with these.
NRF.BlockHelpers = {channeled = isChanneled}

local macroSpellName = Bars.SpellName

-- Spells placed on the ground (list in the compiler): the sequence button cannot place them, so they get an own macro line.
local groundIDs = {}
local unitVariants = {[61882]=462620, [2120]=1254851, [190356]=1248829, [5740]=1214467}
for target, list in pairs(Compiler.GROUND_SPELLS[Project.client] or {}) do
    for _, spellID in ipairs(list) do groundIDs[spellID] = target end
end

local function plainName(name)
    return Bars.Text(name) and (name:gsub("%s*%(.-%)$", "")) or nil
end

-- The same localized name can refer to a ground spell or its enemy-targeted variant.
local function isGround(name, stepID)
    name = plainName(name)
    if not name then return nil end
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, name)
    local id = Bars.Table(info) and Bars.Number(info.spellID) and info.spellID
    local target = groundIDs[id]
    if not target or not Bars.Public(stepID) or (stepID and stepID ~= id) then return nil end
    if unitVariants[id] then
        local known = C_SpellBook and C_SpellBook.IsSpellKnown
        if Bars.Call(known, id) ~= true or Bars.Call(known, unitVariants[id]) ~= false
            or Bars.Call(C_Spell.GetOverrideSpell, id, 0, true) ~= id then return nil end
    end
    return target
end
NRF.BlockHelpers.ground = isGround

-- A replacement (Surging Totem for Healing Rain) ignores @player when cast by its own name and shows
-- the placement cursor. The base spell's name keeps the target; WoW casts the replacement.
local function groundCastName(name)
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, plainName(name))
    local spellID = Bars.Table(info) and info.spellID
    local base = Bars.Number(spellID) and Bars.Call(FindBaseSpellByID, spellID)
    if Bars.Number(base) and base ~= spellID then return macroSpellName(base) or name end
    return name
end

-- Spell names of priority (cooldown) IDs for the editor preview.
local function priorityNames(spellIDs)
    local names = {}
    for _, spellID in ipairs(type(spellIDs) == "table" and spellIDs or {}) do
        names[#names + 1] = macroSpellName(spellID)
    end
    return names
end

-- What the compiler needs from the client.
local game = {
    tr = tr, channeled = isChanneled, spellName = macroSpellName, ground = isGround, groundCastName = groundCastName,
    helpful = function(name)
        local api = C_Spell
        return Bars.Call(api and api.IsSpellHelpful or IsHelpfulSpell, name)
    end,
    harmful = function(name)
        local api = C_Spell
        return Bars.Call(api and api.IsSpellHarmful or IsHarmfulSpell, name)
    end,
}

-- WoW does not run a button's macro block when another macro clicks it. For block sequences the keys of the
-- action bar slots that hold the sequence's macro are therefore bound straight to its button; the macro stays
-- on the bar. Mouse clicks on the bar still go through the macro and cast nothing.
local barCommands = {ActionButton = "ACTIONBUTTON", MultiBarBottomLeftButton = "MULTIACTIONBAR1BUTTON",
    MultiBarBottomRightButton = "MULTIACTIONBAR2BUTTON", MultiBarRightButton = "MULTIACTIONBAR3BUTTON",
    MultiBarLeftButton = "MULTIACTIONBAR4BUTTON", MultiBar5Button = "MULTIACTIONBAR5BUTTON",
    MultiBar6Button = "MULTIACTIONBAR6BUTTON", MultiBar7Button = "MULTIACTIONBAR7BUTTON"}
local keyOwner, boundKeys, keyPending
local routed, routeReasons = {}, {}
local barOffsets = {ActionButton=0, MultiBarBottomLeftButton=60, MultiBarBottomRightButton=48,
    MultiBarRightButton=24, MultiBarLeftButton=36, MultiBar5Button=144, MultiBar6Button=156, MultiBar7Button=168}

-- A normal Druid bonus page must not invalidate an otherwise verified F or G
-- launcher on a fixed multibar. Do not relax Bars.Blocked: it also protects
-- action placement and must still reject all special bars.
local function allowDruidFixedKeys()
    local api = C_ActionBar
    if Bars.inWorld ~= true or Store.Class() ~= "DRUID" or not api
        or Bars.Call(InCombatLockdown) ~= false
        or Bars.Call(api.GetActionBarPage) ~= 1
        or Bars.Call(api.HasBonusActionBar) ~= true
        or Bars.Call(api.HasVehicleActionBar) ~= false
        or Bars.Call(api.HasOverrideActionBar) ~= false
        or Bars.Call(api.HasTempShapeshiftActionBar) ~= false
        or Bars.Call(api.HasExtraActionBar) ~= false
        or Bars.Call(api.IsPossessBarVisible) ~= false
        or Bars.Call(C_PetBattles and C_PetBattles.IsInBattle) ~= false then return false end
    local possess = api.HasPossessBar or HasPossessBar
    if possess and Bars.Call(possess) ~= false then return false end
    local form = Bars.Call(GetShapeshiftForm)
    if not Bars.Number(form) or form < 1 or form > 20 or form % 1 ~= 0 then return false end
    local _, active, _, spell = Bars.Call(GetShapeshiftFormInfo,form)
    if active ~= true then return false end
    local page = Bars.Call(api.GetBonusBarIndex)
    return (spell == 768 and page == 7) or (spell == 5487 and page == 9) or ((spell == 24858 or spell == 197625) and page == 10)
end

-- A secure block cannot run via a macro inside a macro. Only forward the
-- original unmodified key of the SAME live launcher. Reject foreign routes,
-- ambiguous commands and all modified keys (in particular SHIFT-1).
local function bindBlockKeys()
    if InCombatLockdown() or not (SetOverrideBindingClick and ClearOverrideBindings
        and RegisterStateDriver and GetBindingKey and GetBindingAction) then return end
    local found, checked = {}, {}
    local getText = C_ActionBar and C_ActionBar.GetActionText or GetActionText
    local function check(prefix, n, fixedKeys)
        if fixedKeys and prefix=="ActionButton" then return "form" end
        local cmd=barCommands[prefix]..n
        local b=_G[prefix..n]
        if not Bars.Table(b) or (b.IsForbidden and Bars.Call(b.IsForbidden,b) ~= false) then return "button" end
        local slot=b.action
        if not Bars.Number(slot) or slot~=barOffsets[prefix]+n or not Bars.ValidSlot(slot) then return "slot" end
        if b.bindingAction and b.bindingAction~=cmd then return "slot" end
        if b._state_action and b._state_action~=slot then return "slot" end
        if b.CalculateAction and (Bars.Call(b.CalculateAction,b)~=slot or
            Bars.Call(b.CalculateAction,b,"LeftButton")~=slot) then return "slot" end
        local name=Bars.Call(getText,slot)
        local runner=Bars.Text(name) and runners[name]
        if not (runner and runner.usesBlocks and runner.rotationBody and runner.validSpec==Store.Spec()
            and runner.validClass==Store.Class() and runner.validRecord
            and normalizedMacroBody(runner.validRecord.body)==runner.rotationBody) then return "sequence" end
        local index,scope=Bars.MacroLookup(name)
        if scope~="character" or not Bars.Number(index) then return "index" end
        -- For a macro that shows a spell the client reports the spell. The bar label above names the macro.
        local live=Bars.Read(slot,index)
        if not live or live.kind~="macro" or live.id~=index then return "macro" end
        local actual,_,body=Bars.Call(GetMacroInfo,index)
        if name~=actual or liveBody(body,index,runner.keypad and runner.validRecord,slot)~=runner.rotationBody then return "text" end
        -- Every new macro moves the ones behind it. Name, text and slot above still prove the same macro.
        runner.validIndex=index
        local key,other=Bars.Call(GetBindingKey,cmd)
        if not Bars.Text(key) or key:find("-",1,true) or other~=nil or Bars.Call(GetBindingAction,key,false)~=cmd then return "key" end
        -- F, and G when it holds damage. A healing sequence on G would leave the form.
        if fixedKeys and (key ~= "F" and (key ~= "G" or runner.validRecord.templateKind == "heal" or runner.validRecord.preset == "heal")
            or not Bars.Tartarus or not Bars.Tartarus.UniqueKey
            or not Bars.Tartarus.UniqueKey(key,{slot=slot,bar=prefix,command=cmd})) then return "form" end
        local active=Bars.Call(GetBindingAction,key,true)
        local previous=routed[key]
        local own=previous and previous.cmd==cmd and previous.slot==slot
            and active=="CLICK "..previous.button..":LeftButton"
        if active~=cmd and not own then return "override" end
        local target=Compiler.ButtonName(name)
        if _G[target]~=runner then return "sequence" end
        checked[key]={cmd=cmd,slot=slot,button=target,bar=prefix}
        found[#found+1]={name=name,keys={key}}
    end
    routeReasons={}
    local function visit(prefix, n, fixedKeys)
        local ok,reason=pcall(check,prefix,n,fixedKeys)
        routeReasons[barCommands[prefix]..n]=not ok and "macro" or reason or nil
    end
    if not Store.TalentChangePending() then
        local blocked = Bars.Blocked()
        if not blocked or allowDruidFixedKeys() then
            for prefix in pairs(barCommands) do for n=1,12 do visit(prefix,n,blocked) end end
        else routeReasons.all="blocked" end
    else routeReasons.all="talents" end
    local plan=Compiler.BindingPlan(found)
    if plan.signature==(boundKeys or "") then
        local intact=true
        for _,link in ipairs(plan.wanted) do
            if Bars.Call(GetBindingAction,link.key,true)~="CLICK "..link.button..":LeftButton" then
                intact=false;break
            end
        end
        if intact then return end
    end
    if not keyOwner then
        keyOwner=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
        keyOwner:SetAttribute("_onstate-bars", [[
            self:ClearBindings()
            if newstate == "own" then
                for i = 1, self:GetAttribute("keys") or 0 do
                    self:SetBindingClick(false, self:GetAttribute("key" .. i), self:GetAttribute("button" .. i), "LeftButton")
                end
            end
        ]])
        RegisterStateDriver(keyOwner,"bars","[vehicleui][overridebar][possessbar][petbattle][bar:2/3/4/5/6] other; own")
    end
    -- Never clear a player's key. Drop only this frame's transient redirects.
    ClearOverrideBindings(keyOwner)
    routed, boundKeys = {}, ""
    keyOwner:SetAttribute("keys",0)
    local count=0
    for _,entry in ipairs(plan.wanted) do
        local link=checked[entry.key]
        if link and Bars.Call(GetBindingAction,entry.key,false)==link.cmd
            and Bars.Call(GetBindingAction,entry.key,true)==link.cmd then
            count=count+1
            keyOwner:SetAttribute("key"..count,entry.key)
            keyOwner:SetAttribute("button"..count,entry.button)
            SetOverrideBindingClick(keyOwner,false,entry.key,entry.button,"LeftButton")
            routed[entry.key]=link
        end
    end
    keyOwner:SetAttribute("keys",count)
    if count==#plan.wanted then boundKeys=plan.signature else boundKeys="retry" end
end
NRF.BindBlockKeys = bindBlockKeys

-- Why a key does or does not start its sequence. nil: it does. Read-only outside combat.
-- A macro that casts by itself needs no redirected key. The second value names that case.
function NRF.KeyRouteReason(key, name)
    if InCombatLockdown() then return "combat" end
    bindBlockKeys()
    local command=Bars.Call(GetBindingAction,key,false)
    if not Bars.Text(command) or command=="" then return "key" end
    local active=Bars.Call(GetBindingAction,key,true)
    if Bars.Text(active) and active:match("^CLICK NRFSequenceNRFRot%d+:LeftButton$") then return end
    local index=active==command and name and Bars.MacroLookup(name)
    local body=index and select(3,Bars.Call(GetMacroInfo,index))
    local runner=name and runners[name]
    if Bars.Text(body) and (not body:find("/click NRFSequence",1,true)
        or runner and runner.rotationBody and not runner.usesBlocks) then return nil,true end
    return routeReasons.all or routeReasons[command] or "override"
end

local function queueKeyBinding()
    if keyPending or not C_Timer then return end
    if not boundKeys or boundKeys == "" then
        local active
        for _, runner in pairs(runners) do
            if runner.usesBlocks and runner.rotationBody then active = true break end
        end
        if not active then return end
    end
    keyPending = true
    C_Timer.After(.2, function() keyPending = false; bindBlockKeys() end)
end

local function watchBlockKeys()
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "UPDATE_MACROS",
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM",
        "PLAYER_SPECIALIZATION_CHANGED"}) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", queueKeyBinding)
end

local function configure(key, plan, mode, friendlyOnly)
    local runner = runners[key]
    if not runner then
        runner = CreateFrame("Button",sequenceButtonName(key),UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
        runner:RegisterForClicks("LeftButtonUp")
        runner:SetAttribute("useOnKeyDown",false)
        runner.RefreshRotationIcon = queueIconRefresh
        SecureHandlerWrapScript(runner,"OnClick",runner,[[
            local count = self:GetAttribute("count")
            if not count or count == 0 then return end
            local step = self:GetAttribute("next") or 1
            local block = self:GetAttribute("block"..step)
            if block then
                self:SetAttribute("type","macro")
                self:SetAttribute("macrotext",block)
            else
                self:SetAttribute("type","spell")
                self:SetAttribute("macrotext",nil)
                self:SetAttribute("spell",self:GetAttribute("step"..step))
            end
            local condition = self:GetAttribute("mouseover"..step)
            local unit
            if condition then unit = SecureCmdOptionParse(condition .. " mouseover") end
            if not unit and self:GetAttribute("friendlyOnly") then
                unit = SecureCmdOptionParse("[help,nodead] target; player")
            end
            self:SetAttribute("unit", unit)
            self:SetAttribute("next",step % count + 1)
            self:CallMethod("RefreshRotationIcon")
        ]])
        runner:SetAttribute("_onstate-rotationcombat",[[
            if newstate == "out" and self:GetAttribute("resetCombat") then
                self:SetAttribute("next",1)
                self:CallMethod("RefreshRotationIcon")
            end
        ]])

        runners[key]=runner
    end
    if mode=="combat" and not runner.combatDriver then
        RegisterStateDriver(runner,"rotationcombat","[combat] in; out")
        runner.combatDriver=true
    end
    runner:SetAttribute("resetCombat",mode=="combat")
    runner:SetAttribute("friendlyOnly", friendlyOnly)
    runner.rotationIcons = plan.icons
    local count = plan.count
    for n = 1, count do
        runner:SetAttribute("step"..n, plan.spells[n])
        runner:SetAttribute("mouseover"..n, plan.mouseovers[n])
        runner:SetAttribute("block"..n, plan.blocks[n])
    end
    runner:SetAttribute("count",count)
    -- Blocks of an earlier version of this sequence must not survive behind the new steps.
    for index = count + 1, math.max(count, runner.blockSlots or 0) do runner:SetAttribute("block"..index, nil) end
    runner.blockSlots = count
    local block = runner:GetAttribute("block1")
    runner.usesBlocks = block ~= nil
    runner:SetAttribute("macrotext", block)
    runner:SetAttribute("spell",count>0 and not block and runner:GetAttribute("step1") or nil)
    runner:SetAttribute("unit",nil)
    runner:SetAttribute("next",1)
    runner:SetAttribute("type",count>0 and (block and "macro" or "spell") or nil)
end

local function macroBody(index,starter)
    return liveBody(select(3,GetMacroInfo(index)),index,starter)
end

local function applySequence(record, body, options, keypad, explicitSave)
    local key, steps, given = record.key, record.steps, body
    local plan, problem = Compiler.Compile(record, {game = game, body = body, mouseover = options})
    if not plan then return nil, problem end
    body = plan.body
    local index, scope = Bars.MacroLookup(key)
    local dynamic = body:sub(1, #tooltipLine) == tooltipLine
    local icon = dynamic and questionIcon or steps[1].icon or questionIcon
    local actual=index and macroBody(index)
    local ok=index and actual==body
    local previous=normalizedMacroBody(record.body)
    if not explicitSave and not given and index and not ok and scope=="character" and actual==previous then
        -- Long sequences with umlauts: 1.5.0 wrote another text for the same steps. Keep that macro running as it is.
        local old = Compiler.Compile(record, {game = game, mouseover = options, byteLimit = true})
        if old and old.body==actual then plan,body,ok=old,old.body,true end
    end
    -- Restoring a matching launcher never calls a macro write API. Editing
    -- an existing sequence requires its exact previous character macro.
    if not explicitSave then
        if not ok or scope~="character" or actual~=previous then return nil,"unverified" end
    elseif not ok then
        if index and actual and actual==previous and scope=="character" and Compiler.IsAddonMacro(key) then
            ok=pcall(EditMacro,index,key,icon,body)
        elseif scope=="missing" then
            ok=pcall(CreateMacro,key,icon,body,true)
        end
    end
    local second, verifiedScope=Bars.MacroLookup(key)
    if not explicitSave and index~=second then return nil,"unverified" end
    index=second
    local starter=keypad and record.preset=="damage"
    if not ok or not index or verifiedScope~="character" or macroBody(index,starter and record)~=body then
        return nil,tr("Makro prüfen: freier Platz oder manuelle Änderung.","Check macro space or external edits.")
    end
    if plan.runner then configure(key, plan.runner, record.resetMode, plan.friendlyOnly)
    elseif runners[key] then configure(key, Compiler.RunnerPlan({}, {}), nil) end
    local runner = runners[key]
    if runner then
        runner.validRecord,runner.validIndex,runner.keypad=record,index,starter
        runner.validSpec,runner.validClass=Store.Spec(),Store.Class()
        runner.rotationBody = body:find(sequenceButtonName(key), 1, true) and body or nil
        queueIconRefresh()
        queueKeyBinding()
    end
    return body
end

local function sync(record, body, options, preserve, explicitSave)
    local ok,body,problem=pcall(applySequence,record,body,options,false,explicitSave)
    if ok and body and not preserve then record.body=body; record.macroFormat=Compiler.MACRO_FORMAT end
    if not ok then return tostring(body) end
    return problem
end

function NRF.CompileCharacterRotation(record)
    return Compiler.Compile(record, {game=game})
end

-- Older logins could flag the slot as protected and discard its managed ID.
-- An applied undo entry can still prove that ID. Never release the slot here.
local function starterOwner(state,slot,missing)
    local owned=state.managed[slot]
    if missing and Store.Spec()==71 and state.tartarus.links.F and not state.protected[slot]
        and NRF.MacroTools.Equal(owned,{kind="empty",key="F"}) then
        owned=nil
    end
    if not state.protected[slot] and (owned or not missing) then return owned end
    local undo=state.tartarus.undo
    if owned~=nil or (undo~=nil and not Bars.Table(undo)) then return end
    for _,step in pairs(undo or {}) do
        if not Bars.Table(step) then return end
        if step.slot==slot or step.key=="F" then
            if owned or step.slot~=slot or step.key~="F" or step.applied~=true
                or not Bars.Table(step.before) or not Bars.Table(step.after)
                or step.after.kind~="empty" or step.after.key~="F" then return end
            owned=step.before
        end
    end
    -- Distinguish an expired undo from conflicting evidence.
    return owned,owned==nil
end

local function starterProof(key,spec,missing)
    local target=sequenceButtonName(key)
    local expected="/nq\n/click "..target
    if _G[target]~=runners[key]
        or not Bars.Number(spec) or spec~=Store.Spec() or NRF.char.rotationPresetsOff
        or not NRF.CharacterRotation.Pilot() or not Bars.Table(NRF.char.presetKeys)
        or NRF.char.presetKeys.damage~=key or NRF.char.presetKeys.heal==key then return end
    local record=NRF.CharacterRotation.Read("damage",key,expected,spec,false)
    local state=Bars.state
    if not record or record.macroFormat~=Compiler.MACRO_FORMAT or not Bars.Text(record.presetSig)
        or not state or not state.enabled or state.profile~="tartarus" then return end
    local slot=NRF.char.tartarusLaunchers.damage.slot
    if not Bars.ValidSlot(slot) then return end
    local link=state.tartarus.links.F
    -- A protected starter can outlive its calibration. A missing macro has
    -- no valid redirect, so require the original, visible F button directly.
    if missing then
        if link==nil and (spec~=71 or not state.protected[slot]) then return end
        local physical=Bars.Tartarus.Find("F")
        if not physical or Bars.Call(GetBindingAction,"F",true)~=physical.command
            or (link~=nil and not NRF.MacroTools.Equal(link,physical)) then return end
        link=physical
    elseif state.protected[slot] then
        if Bars.Blocked() then return end
        local active=Bars.Call(GetBindingAction,"F",true)
        local route=routed.F
        local physical
        if Bars.Text(active) and active==Bars.Call(GetBindingAction,"F",false) then
            physical=Bars.Tartarus.Find("F")
        elseif route and route.slot==slot and route.button==target and active=="CLICK "..target..":LeftButton" then
            -- Find would recurse through blockRoute while our redirect is active.
            local button=_G[route.bar..(slot-barOffsets[route.bar])]
            if not Bars.Tartarus.Visible(button) or not Bars.Number(button.action) or button.action~=slot
                or not Bars.Text(button.bindingAction) or button.bindingAction~=route.cmd then return end
            physical={slot=slot,bar=route.bar,command=route.cmd}
        end
        if link~=nil and not NRF.MacroTools.Equal(link,physical) then return end
        link=physical
    end
    if not Bars.Table(link) or link.slot~=slot
        or not barOffsets[link.bar] or link.command~=barCommands[link.bar]..(slot-barOffsets[link.bar])
        or Bars.Call(GetBindingAction,"F",false)~=link.command or not Bars.Tartarus.UniqueKey("F",link) then return end
    local owned,noReceipt=starterOwner(state,slot,missing)
    if missing and noReceipt and spec==71 and state.tartarus.links.F then
        -- The character receipt proves the launcher, never ownership of the slot.
        if Bars.Tartarus.Reserved(slot,"F",true) then return end
        for other,action in pairs(state.managed) do
            if not Bars.Table(action) or (other~=slot and (action.key=="F" or action.name==key)) then return end
        end
        return record,nil,slot,link
    end
    if not Bars.Table(owned) or owned.kind~="macro" or owned.key~="F" or owned.preset~="damage"
        or owned.name~=key or not Bars.Number(owned.id) or Bars.Tartarus.Reserved(slot,"F",true) then return end
    return record,owned,slot,link
end

function NRF.ReadKeypadStarter(key,index,body,spec,sourceSlot)
    local record,owned,slot=starterProof(key,spec)
    if not record or (sourceSlot and sourceSlot~=slot)
        or not Bars.Number(index) or normalizedMacroBody(body)~=record.body
        or not Bars.Same(Bars.Read(slot,index),{kind="macro",id=index})
        or Bars.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText,slot)~=key then return end
    if owned.id~=index then
        -- Sorting changes the index, not the protected slot. Never rewrite its undo receipt.
        if spec~=71 or Store.TalentChangePending() or not Bars.state.protected[slot]
            or NRF.MacroTools.Held(key) then return end
        local book=NRF.MacroTools.Library()
        if not book or owned.id%1~=0 or owned.id<=book.base or owned.id>book.base+book.max
            or index<=book.base or book.names[key:lower()]~=index
            or book.owner.guid~=NRF.char.tartarusLaunchers.damage.guid then return end
        local current=book.entries[index-book.base]
        if not current or current.name~=key or current.icon~=questionIcon or current.body~=normalizedMacroBody(body) then return end
        for i,entry in ipairs(book.entries) do
            if book.base+i~=index and normalizedMacroBody(entry.body)==record.body then return end
        end
    elseif Bars.MacroLookup(key,true)~=index then return end
    if Bars.Call(C_Macro and C_Macro.GetMacroName,index)~=key
        or Bars.Call(C_Macro and C_Macro.GetSelectedMacroIcon,index)~=questionIcon then return end
    local actual,_,text=Bars.Call(GetMacroInfo,index)
    if actual==key and text==body then return record end
end

local function unverifiedStarter()
    return nil,tr("F-Makro nicht bestätigt. Charaktermakros in /macro und F in /nrf bars prüfen.",
        "Cannot verify the F macro. Check character macros in /macro and F in /nrf bars.")
end

local function noStarterBinding(key)
    local target=sequenceButtonName(key)
    for _,command in ipairs({"MACRO "..key,"CLICK "..target,"CLICK "..target..":LeftButton"}) do
        local bindings={pcall(GetBindingKey,command)}
        if not bindings[1] or next(bindings,1) then return false end
    end
    return true
end

-- A saved launcher authorizes creation. Placing it also requires a live, unlocked F link.
local function missingStarter()
    local M=NRF.MacroTools
    local keys=NRF.char and NRF.char.presetKeys
    local key=Bars.Table(keys) and keys.damage
    if not Bars.Text(key) or not key:match("^NRFRot[1-9]%d*$") or Bars.Blocked()
        or not M or M.busy or M.createDenied or type(CreateMacro)~="function"
        or not NRF.CharacterRotation or not NRF.CharacterRotation.Pilot() or not Bars.Table(NRF.char.tartarusLaunchers) then return end
    local spec=Store.Spec()
    if select(2,Bars.MacroLookup(key,true))~="missing" then
        if spec==71 and NRF.char.tartarusLaunchers.damage then return unverifiedStarter() end
        return
    end
    local record,owned,slot,link=starterProof(key,spec,true)
    if not record or not Bars.Same(Bars.Read(slot),{kind="empty"})
        or (runners[key] and runners[key].validRecord) then
        if spec==71 then return unverifiedStarter() end
        return nil,tr("F prüfen","Check F")
    end
    local target=sequenceButtonName(key)
    if not noStarterBinding(key) then return end
    local plan=Bars.Configure.Preview()
    if not plan or not plan.wants.damage or plan.book.names[key:lower()]
        or #plan.book.entries>=plan.book.max then
        if spec==71 then return nil,tr("Zauberbuch und Makroplätze prüfen. /macro schließen, dann /nrf rotation öffnen.",
            "Check your spellbook and macro space. Close /macro and reopen /nrf rotation.") end
        return
    end
    if not owned and (plan.spec~=spec or plan.book.owner.guid~=NRF.char.tartarusLaunchers.damage.guid) then
        return unverifiedStarter()
    end
    if owned and (owned.id<=plan.book.base or owned.id>plan.book.base+plan.book.max or owned.id%1~=0) then return end
    for _,index in pairs(plan.book.names) do if index<1 then return end end
    for _,entry in ipairs(plan.book.entries) do
        if entry.body:lower():find(target:lower(),1,true) then return end
    end
    local want=Store.Clone(plan.wants.damage)
    want.key,want.preset=key,"damage"
    local compiled=NRF.CompileCharacterRotation(want)
    if not compiled or not compiled.runner or compiled.runner.count<1 then return end
    want.body,want.macroFormat=compiled.body,Compiler.MACRO_FORMAT
    if not M.Equal(want,record) then
        if spec==71 then return nil,tr("Gespeicherte Folge weicht ab. Skillung und Zauberbuch prüfen.",
            "Saved sequence differs. Check specialization and spellbook.") end
        return
    end
    local entry={name=key,icon=questionIcon,body=record.body}
    if not M.Captured(entry) then return end
    local unlinked=Bars.state.tartarus.links.F==nil
    local protected=Bars.state.protected[slot]
    local managed=Bars.state.managed[slot]
    local place=spec==71 and not unlinked and not protected
        and (managed==nil or M.Equal(managed,{kind="empty",key="F"}))
    return {entry=entry,book=plan.book,record=want,slot=slot,id=owned and owned.id,level=plan.level,spec=plan.spec,
        role=plan.role,link=link,unlinked=unlinked,protected=protected,place=place,want=place and plan.wants.damage}
end

-- A failed placement can be retried only for the macro just created in this session.
local pendingStarter
function NRF.ValidStarterPlacement(offer)
    if not offer or offer~=pendingStarter or not offer.place or Bars.Blocked()
        or Store.TalentChangePending() or Store.Spec()~=71 or Store.SpecKey()~=71
        or Bars.Call(UnitLevel,"player")~=offer.level or NRF.char.rotationPresetsOff then return false end
    local state,slot,M=Bars.state,offer.slot,NRF.MacroTools
    local key=offer.entry.name
    if not state.enabled or state.profile~="tartarus" or state.protected[slot]
        or not Bars.Table(state.tartarus) or not Bars.Table(state.tartarus.links)
        or not Bars.Table(NRF.char.presetKeys) or NRF.char.presetKeys.damage~=key or NRF.char.presetKeys.heal==key
        or _G[sequenceButtonName(key)]~=runners[key]
        or not M.Equal(state.tartarus.links.F,offer.link) or Bars.Tartarus.Reserved(slot,"F",true)
        or Bars.Tartarus.Resolve("F")~=slot or not Bars.Tartarus.UniqueKey("F",offer.link)
        or Bars.Call(GetBindingAction,"F",true)~=offer.link.command or not noStarterBinding(key)
        or not Bars.Same(Bars.Read(slot),{kind="empty"}) then return false end
    local owned=state.managed[slot]
    if owned~=nil and not M.Equal(owned,{kind="empty",key="F"}) then return false end
    local record=NRF.CharacterRotation.Read("damage",key,offer.entry.body,71,false)
    local wants=NRF.SetupRotationWants()
    return record and NRF.char.tartarusLaunchers.damage.slot==slot and M.Equal(record,offer.record)
        and wants and M.Equal(wants.damage,offer.want) and not M.Held(key)
        and Bars.MacroLookup(key,true)==offer.index and M.Equal(M.Library(),offer.book)
end

-- Explicit setup creates through MacroLibrary. This call can only reconnect.
function NRF.ConnectCharacterRotation(record)
    if InCombatLockdown() or Store.TalentChangePending() then return end
    local ok, body = pcall(applySequence,record,nil,nil,true,false)
    return ok and body and body == record.body
end

-- Reading the spellbook list or restoring a runner never creates a profile.
local function storedList(class,spec)
    local store = NRF.db and NRF.db.rotationStore
    local data = Bars.Table(store) and store[class]
    local list = Bars.Table(data) and Bars.Table(data.specs) and data.specs[spec]
    return Store.ViewSpec(spec,list),data
end

local function restoreSequences()
    if InCombatLockdown() then return end
    local class, spec = Store.Class(), Store.Spec()
    local list,data=storedList(class,spec)
    local restored, seen = {}, {}
    if (spec==Store.NONE or Bars.Number(spec)) and Bars.Table(list) and not Store.TalentChangePending() then
        for _,record in ipairs(list) do
            if Bars.Table(record) and Compiler.IsAddonMacro(record.key) then
                seen[record.key]=(seen[record.key] or 0)+1
            end
        end
        local personal = Store.PersonalKeys(list, data)
        for _,record in ipairs(list) do
            if Bars.Table(record) and seen[record.key]==1 and Bars.Table(record.steps) and #record.steps>0
                and Bars.Text(record.body) and (not record.preset or record.presetCustom
                    or (not personal[record.key] and not NRF.char.rotationPresetsOff)) then
                local ok,body=pcall(applySequence,record,nil,nil,false,false)
                if ok and body then restored[record.key]=true end
            end
        end
    end
    if NRF.CharacterRotation then NRF.CharacterRotation.Restore(restored) end
    for key,runner in pairs(runners) do
        if not restored[key] then
            runner.rotationBody,runner.validRecord,runner.usesBlocks=nil,nil,false
            runner:SetAttribute("type",nil)
            runner:SetAttribute("macrotext",nil)
            runner:SetAttribute("spell",nil)
            runner:SetAttribute("count",0)
        end
    end
    bindBlockKeys()
end

local function matchesKeypadOpener(record)
    local wants = NRF.SetupRotationWants and NRF.SetupRotationWants()
    local step = wants and wants.damage and wants.damage.steps[1]
    local first = record.steps[1]
    return step and first and step.name == first.name and step.macro == first.macro
end

-- A staged talent change or an unreadable launcher can outlast login.
-- Retry only the existing, verified Arms launcher. Never regenerate a
-- macro or reset a running sequence on a spellbook refresh.
local function retryKeypadDamage()
    local state = Bars.state
    if not NRF.CharacterRotation or not state or not state.enabled or state.profile ~= "tartarus"
        or not Bars.Table(state.tartarus) or not Bars.Table(state.tartarus.links) or Bars.Blocked()
        or Store.Spec() ~= 71 or Store.TalentChangePending() or Bars.Tartarus.Role() ~= "other" then return end
    local link = state.tartarus.links.F
    if not Bars.Table(link) or not Bars.Text(link.command) or not Bars.ValidSlot(link.slot) or state.protected[link.slot]
        or Bars.Tartarus.Reserved(link.slot,"F",true)
        or Bars.Call(GetBindingAction,"F",true) ~= link.command then return end
    local managed = state.managed[link.slot]
    if not Bars.Table(managed) or managed.key ~= "F" or managed.preset ~= "damage"
        or not Bars.Same(Bars.Read(link.slot),managed) or not Bars.Tartarus.UniqueKey("F",link) then return end
    local record, linked = NRF.CharacterRotation.DisplayDamage()
    if not linked or not record or managed.name ~= record.key then return end
    local runner = runners[record.key]
    if _G[sequenceButtonName(record.key)] ~= runner then return end
    if runner and runner.validRecord then
        if runner.validRecord == record and runner.usesBlocks then queueKeyBinding() end
        return
    end
    if matchesKeypadOpener(record) then NRF.ConnectCharacterRotation(record) end
end

local function save()
    if InCombatLockdown() then return end
    local label = nameBox:GetText():match("^%s*(.-)%s*$")
    if label == "" or #draft == 0 then
        hint:SetText(tr("Name und Zauber fehlen?", "Enter a name and choose a spell."))
        return
    end
    local old = records()[editing]
    if templateDraft then
        local current = NRF.RotationDrafts()
        local want = current and current[templateDraft.kind]
        if currentSpec() ~= Store.SpecKey() or not want or want.presetSig ~= templateDraft.presetSig then
            return hint:SetText(tr("Zauberbuch geändert. Vorlage neu öffnen.", "Spellbook changed. Reopen the template."))
        end
    end
    local source = old or templateDraft
    local counter = serial()
    local key = old and old.key
    if not key then
        -- Deleted launchers can still be reserved by another spec or the character's F/G receipt.
        local _, data = records()
        if not Bars.Table(data) or not Bars.Table(data.specs) or not Bars.Number(counter)
            or counter < 0 or counter % 1 ~= 0 or (NRF.char.presetKeys ~= nil and not Bars.Table(NRF.char.presetKeys)) then
            return hint:SetText(tr("Makronamen unklar.", "Cannot verify macro names."))
        end
        local used = {}
        for _,list in pairs(data.specs) do
            if not Bars.Table(list) then return hint:SetText(tr("Folgen prüfen.", "Check sequences.")) end
            for _,entry in pairs(list) do
                if not Bars.Table(entry) or not Bars.Text(entry.key) then return hint:SetText(tr("Folgen prüfen.", "Check sequences.")) end
                used[entry.key:lower()] = true
            end
        end
        for _,name in pairs(NRF.char.presetKeys or {}) do
            if not Bars.Text(name) then return hint:SetText(tr("Folgen prüfen.", "Check sequences.")) end
            used[name:lower()] = true
        end
        for i=1,512 do
            counter = counter + 1
            local name = NRF.RotationBrand.keyPrefix .. counter
            if #name > 16 then break end
            local _, scope = Bars.MacroLookup(name,true)
            if scope == "api" or not scope then break end
            if scope == "missing" and not used[name:lower()] and not _G[sequenceButtonName(name)] then
                key = name
                break
            end
        end
        if not key then return hint:SetText(tr("Kein freier Makroname.", "No safe macro name available.")) end
    end
    local kind = templateDraft and templateDraft.kind or old and old.templateKind
    local options = Compiler.MouseoverOptions(draft, kind == "heal", game)
    local record = {label=label,steps=draft,key=key,resetMode=resetMode,body=old and old.body,
        fallback=old and old.fallback,priority=source and source.priority,attack=source and source.attack,
        templateKind=kind,retailCaster=source and source.retailCaster,
        combatPriority=old and old.combatPriority}
    local body, problem = Compiler.Launcher(record, options, game)
    if not body then
        hint:SetText(problem)
        return
    end
    -- An edited default keeps its slot (no duplicate) but stops following the template.
    if old and old.preset then record.preset,record.presetCustom=old.preset,true end
    problem=sync(record,body,options,false,true)
    if problem then hint:SetText(problem); return end
    if not Store.Save(old,record) then return end
    setSerial(counter)
    draft,editing,leftPage=nil,nil,0
    draw()
    hint:SetText(tr("Gespeichert: ","Saved: ")..label..(problem and (" — "..problem) or ""))

end

local function requestDelete()
    local record = records()[editing]
    if not record or InCombatLockdown() then return end
    local dialog = NRF.RotationBrand.deleteDialog
    StaticPopupDialogs[dialog] = StaticPopupDialogs[dialog] or {
        text = tr("Folge „%s“ löschen?", "Delete sequence “%s”?"),
        button1 = DELETE, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, target)
            if InCombatLockdown() or records()[editing] ~= target then return end
            local index, scope = Bars.MacroLookup(target.key)
            if scope == "api" or scope == "ambiguous" then
                hint:SetText(tr("Makro konnte nicht geprüft werden.", "Could not verify the macro."))
                return
            end
            if index and scope=="character" and Compiler.IsAddonMacro(target.key) and Bars.Text(target.body)
                and macroBody(index)==normalizedMacroBody(target.body) then
                local ok = pcall(DeleteMacro,index)
                if not ok or Bars.MacroLookup(target.key) then
                    hint:SetText(tr("Makro konnte nicht gelöscht werden.", "Could not delete the macro."))
                    return
                end
            end
            configure(target.key, Compiler.RunnerPlan({}, {}), nil)
            if not Store.Remove(target) then return end
            editing,draft,leftPage=nil,nil,0
            draw()
        end,
    }
    local show = Project.ShowDialog or StaticPopup_Show -- never Blizzard's shared dialog on Retail (HUD/Dialog.lua)
    show(dialog,record.label,nil,record)
end

-- Rotation window in the Aurora menu style. Layout: sequence list, or in edit mode a
-- searchable spell list on the left and the ordered steps on the right. All lists scroll with
-- the mouse wheel; one click on a spell appends it as the next step.
local Menu = Project.AuroraMenu(NRF.Style)
-- Forever keeps the classic Blizzard look: native frame, buttons, check boxes and fonts in
-- gold and parchment tones. Retail keeps Aurora. Only the look differs, never the behaviour.
-- BuddyRotation may ask for it on Retail with NRF.nativeSkin.
local NATIVE = Project.client == "Forever" or NRF.nativeSkin == true
if NATIVE then Menu = Project.NativeMenu(NRF.Style) end
-- build() is at the upvalue limit, so the window title travels with the menu table.
Menu.rotationTitle = NRF.RotationBrand.title
local C = Menu.Color
local WIDTH, MIN_HEIGHT, HEADER = 680, 600, 50
local PAD, GAP, FOOT = 16, 16, 64
local LEFT_W = 260
local RIGHT_X = PAD + LEFT_W + GAP
local RIGHT_W = WIDTH - PAD - RIGHT_X
local ROW_H, STEP_H = 30, 34
local ICON_UP = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up"
local ICON_DOWN = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"
local ICON_REMOVE = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local height = MIN_HEIGHT
local subtitle, spellHeading, stepHeading, resetLabel, searchBox, emptyText
local spellCount, stepCount, sequenceCount, priorityText
local previewHeading, previewCount, previewEmpty
local PREVIEW_ROW, PREVIEW_H = 26, 120
local STEP_TOP = HEADER + 98
local insets, pools, modeButtons, footer = {}, {sequence={}, spell={}, step={}, preview={}, extra={}}, {}, {}
local filter = ""
local spellOffset = 0
local visible

local function text(parent, role, color)
    local fs = Menu.Text(parent, role, color)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function inputBox(box)
    if Menu.EditBox then return Menu.EditBox(box) end
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = box[key]
        if piece and type(piece) ~= "function" then
            piece:SetDesaturated(true)
            piece:SetVertexColor(.55, .78, .71, 1)
        end
    end
    Menu.Font(box, "body", nil, C.text)
    return box
end

local function tooltip(owner, line1, line2)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(line1, 1, 1, 1)
        if line2 then GameTooltip:AddLine(line2, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function inset(x, y, w)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, FOOT)
    frame:SetWidth(w)
    Menu.Inset(frame)
    frame:EnableMouseWheel(true)
    frame.top = y
    return frame
end

local function capacity(frame, rowHeight)
    if frame.fixedRows then return frame.fixedRows end
    return math.max(1, math.floor((height - frame.top - (frame.bottom or FOOT) - 8) / rowHeight))
end

local function scroll(frame, setter, getter, total, rowHeight)
    frame:SetScript("OnMouseWheel", function(_, delta)
        local rows = capacity(frame, rowHeight)
        local maximum = math.max(0, total() - rows)
        setter(math.max(0, math.min(maximum, getter() - delta * 3)))
        draw()
    end)
end

-- A flat list row: subtle stripe, mint hover, icon and label. Used for sequences and spells.
-- While something hangs on the cursor the editor and the open spellbook turn see-through and step behind
-- the action bars, so the item can be dropped on any bar without closing a window. Nothing is hidden
-- or shown, which keeps Blizzard's protected spellbook untouched. Both return to normal as soon as the
-- cursor is empty again (dropped or cancelled).
local dragWatcher, dragAway, dragSaved, dragLate = CreateFrame("Frame"), false, {}, {}
local function topBook()
    for _, name in ipairs({"PlayerSpellsFrame", "SpellBookFrame", "SpellbookFrame", "SpellBookStandaloneFrame"}) do
        local frame = _G[name]
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then return frame end
    end
end
-- Strata cannot be restored in combat; what is left over follows when combat ends.
dragWatcher:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    for _, saved in ipairs(dragLate) do saved.frame:SetFrameStrata(saved.strata) end
    dragLate = {}
end)
local function dragRestore()
    if not dragAway then return end
    dragAway = false
    dragWatcher:SetScript("OnUpdate", nil)
    for _, saved in ipairs(dragSaved) do
        if saved.alpha then saved.frame:SetAlpha(saved.alpha) end
        if saved.strata then
            if InCombatLockdown() then
                dragLate[#dragLate + 1] = saved
                dragWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
            else
                saved.frame:SetFrameStrata(saved.strata)
            end
        end
    end
    dragSaved = {}
end
-- keepAlpha: the frame already turns see-through with its faded parent.
local function dragFade(frame, keepAlpha)
    local entry = {frame = frame}
    if not InCombatLockdown() then entry.strata = frame:GetFrameStrata() end
    if not keepAlpha then
        entry.alpha = frame:GetAlpha()
        frame:SetAlpha(.2)
    end
    dragSaved[#dragSaved + 1] = entry
end
local function dragStart()
    if dragAway or not panel then return end
    dragAway = true
    local book = topBook()
    local inside, parent = false, panel:GetParent()
    while book and parent do
        if parent == book then inside = true break end
        parent = parent:GetParent()
    end
    -- Read every strata before changing one: a parent's change carries over to its children.
    if book then dragFade(book) end
    dragFade(panel, inside)
    for _, saved in ipairs(dragSaved) do
        if saved.strata then saved.frame:SetFrameStrata("BACKGROUND") end
    end
    local waited = 0
    dragWatcher:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < .15 then return end
        if not (GetCursorInfo and GetCursorInfo()) then dragRestore() end
    end)
end
-- An add-on built from this file may restyle new parts through NRF.skinHook(frame, kind).
local function reskin(frame, kind)
    if NRF.skinHook then pcall(NRF.skinHook, frame, kind) end
end

local function listRow(pool, parent, index)
    local row = pools[pool][index]
    if row then return row end
    row = CreateFrame("Button", nil, parent)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(C.inset[1], C.inset[2], C.inset[3], index % 2 == 0 and .9 or .35)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    if NATIVE then
        hover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hover:SetBlendMode("ADD")
    else
        hover:SetColorTexture(unpack(C.highlight))
    end
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.label = text(row, "body")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    row.detail = text(row, "small", C.muted)
    row.detail:SetJustifyH("RIGHT")
    row.detail:SetPoint("RIGHT", -10, 0)
    pools[pool][index] = row
    reskin(row, "list")
    return row
end

local function iconButton(parent, texture, tip, glyph)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    -- Aurora: drawn chevron or cross. Tinted Blizzard textures turn into grey smudges.
    if not NATIVE and Menu.Glyph and Menu.Glyph(b, glyph) then
        tooltip(b, tip)
        return b
    end
    b:SetNormalTexture(texture)
    b:SetHighlightTexture(texture, "ADD")
    local normal, highlight = b:GetNormalTexture(), b:GetHighlightTexture()
    if not NATIVE then
        normal:SetDesaturated(true)
        normal:SetVertexColor(.74, .88, .83, 1)
        highlight:SetDesaturated(true)
        highlight:SetVertexColor(unpack(C.highlight))
    end
    tooltip(b, tip)
    return b
end

-- The spells a macro-block step casts, in order, read back from its macro text.
local function blockSpells(step)
    local names = {}
    for line in (step.macro or ""):gmatch("[^\n]+") do
        local rest = line:match("^/cast%a*%s+(.*)$")
        if rest then
            rest = rest:gsub("^reset=%S+%s*", "")
            while rest:match("^%b[]") do rest = rest:gsub("^%b[]%s*", "") end
            rest = rest:gsub(",%s*null%s*$", "")
            if rest ~= "" then names[#names + 1] = rest end
        end
    end
    return names
end

local function stepRow(index)
    local row = pools.step[index]
    if row then return row end
    local parent = insets.step
    row = CreateFrame("Frame", nil, parent)
    row:SetHeight(STEP_H - 2)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(C.inset[1], C.inset[2], C.inset[3], index % 2 == 0 and .9 or .35)
    row.number = text(row, "small", C.amber)
    row.number:SetJustifyH("RIGHT")
    row.number:SetPoint("LEFT", 2, 0)
    row.number:SetWidth(18)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 24, 0)
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.label = text(row, "body")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.label:SetWidth(112)
    row.label:SetWordWrap(true)
    if row.label.SetMaxLines then row.label:SetMaxLines(2) end
    row:EnableMouse(true)
    row.count = Menu.Button(CreateFrame("Button", nil, row, "UIPanelButtonTemplate"))
    row.count:SetSize(54, 24)
    row.count:SetPoint("LEFT", 172, 0)
    row.count:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tooltip(row.count, tr("Wiederholungen", "Repeats"),
        tr("Linksklick: mehr · Rechtsklick: weniger. Nach 5× folgt „1×/Ziel“.",
            "Left-click: more · right-click: fewer. After 5× comes “1×/unit”."))
    row.mouseover = Menu.Check(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
    row.mouseover:SetSize(22, 22)
    row.mouseover:SetPoint("LEFT", 232, 0)
    tooltip(row.mouseover, "Mouseover", tr("Zauber auf das Ziel unter dem Mauszeiger wirken.",
        "Cast on the unit under the mouse cursor."))
    local mo = text(row, "small", C.muted)
    mo:SetPoint("LEFT", row.mouseover, "RIGHT", 0, 0)
    mo:SetText("MO")
    row.up = iconButton(row, ICON_UP, tr("Nach oben", "Move up"), "up")
    row.up:SetPoint("LEFT", 284, 0)
    row.down = iconButton(row, ICON_DOWN, tr("Nach unten", "Move down"), "down")
    row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
    row.remove = iconButton(row, ICON_REMOVE, tr("Entfernen", "Remove"), "remove")
    row.remove:SetPoint("LEFT", row.down, "RIGHT", 4, 0)
    pools.step[index] = row
    reskin(row, "row")
    return row
end

local function matches(spell)
    if filter == "" then return true end
    return spell.name:lower():find(filter, 1, true) ~= nil
end

local function filteredSpells()
    local list = {}
    for _, spell in ipairs(spells or {}) do
        if matches(spell) then list[#list + 1] = spell end
    end
    return list
end

local function setCount(fs, count, singular, plural)
    fs:SetText(("%d %s"):format(count, count == 1 and singular or plural))
end

local function hideAll()
    for _, pool in pairs(pools) do
        for _, row in ipairs(pool) do row:Hide() end
    end
end

local function stepLabel(step)
    return step.oncePerTarget and tr("1×/Ziel", "1×/unit") or (step.repeats or 1) .. "×"
end

local function placeCreatedStarter(offer)
    if not NRF.MacroTools.Ready(offer.book) or not Bars.Supported() then return false end
    local placed=Bars.PlaceStarter(offer)
    local action=Bars.state.managed[offer.slot]
    if not action or action.id~=offer.index or action.name~=offer.entry.name
        or not Bars.Same(Bars.Read(offer.slot,offer.index),action) or not Bars.VerifiedMacro(action)
        or Bars.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText,offer.slot)~=action.name then
        return false
    end
    pendingStarter=nil
    NRF.CharacterRotation.Restore()
    -- Draw the editor against the verified block route, not the pre-refresh binding.
    bindBlockKeys()
    local link,_,_,_,steps=Bars.Tartarus.Find("F")
    return placed and link and link.slot==offer.slot and steps==NRF.char.tartarusLaunchers.damage.record.steps
end

local function placementProblem(offer)
    if Bars.state.protected[offer.slot] then
        return tr("Makro erstellt. F ist geschützt. Sperre in /nrf bars prüfen.",
            "Macro created. F is protected. Check the lock in /nrf bars.")
    end
    local live=Bars.Read(offer.slot)
    if live and live.kind~="empty" and not Bars.Same(live,{kind="macro",id=offer.index}) then
        return tr("Makro erstellt. F ist belegt. /nrf bars prüfen, dann /nrf rotation öffnen.",
            "Macro created. F is occupied. Check /nrf bars, then reopen /nrf rotation.")
    end
    if not Bars.Supported() then
        return tr("Platzierung gesperrt. Vorhandenes Makro in /macro prüfen und nur auf ein freies Feld ziehen.",
            "Placement blocked. Check the existing macro in /macro and drag it only to an empty slot.")
    end
    return tr("F nicht bestätigt. Makro in /macro und Platz in /nrf bars prüfen.",
        "F placement unverified. Check the macro in /macro and the slot in /nrf bars.")
end

local function createStarterButton()
    footer.recreate=Menu.Button(CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"))
    footer.recreate:SetSize(210,30)
    footer.recreate:SetPoint("BOTTOMRIGHT",-PAD,18)
    footer.recreate:SetScript("OnHide",function(self) self.offer=nil end)
    footer.recreate:SetScript("OnClick",function(self,button)
        local offer=self.offer
        if button~="LeftButton" or not offer or draft or not panel:IsShown() or not self:IsShown() or Bars.Blocked() then return end
        self.offer=nil
        self:Hide()
        local M=NRF.MacroTools
        local created,placed,problem
        if offer==pendingStarter then
            placed=placeCreatedStarter(offer)
        else
            local current
            current,problem=missingStarter()
            if M.Equal(offer,current) then created=M.Create(offer.book,offer.entry) end
            if created and offer.place then
                offer.book,offer.index=created,created.names[offer.entry.name:lower()]
                pendingStarter=offer
                placed=placeCreatedStarter(offer)
            elseif created and not offer.unlinked then
                NRF.CharacterRotation.Restore()
            end
        end
        draw()
        if placed then
            hint:SetText(tr("Standardmakro auf F wiederhergestellt.","Default macro restored on F."))
        elseif offer.index then
            hint:SetText(placementProblem(offer))
        elseif created then
            hint:SetText(tr("Makro erstellt. Belegung unverändert.","Macro created. Action bars unchanged."))
        else
            hint:SetText(problem or tr("Makro prüfen.","Check macro."))
        end
    end)
end

local sequenceTotal=0
local function drawList()
    local list,setup,bound,notice
    if NRF.CharacterRotation and NRF.CharacterRotation.Pilot() then
        list=storedList(Store.Class(),Store.SpecKey() or Store.Spec())
        if not Bars.Table(list) then list={} end
        setup,bound=NRF.CharacterRotation.DisplayDamage()
        local routedF=setup and routed.F and routed.F.button==sequenceButtonName(setup.key)
            and Bars.state and Bars.state.profile=="tartarus" and Bars.state.tartarus.links.F==nil
        if (bound or routedF) and Store.Spec() == 71 and Bars.Table(setup.steps[1]) and Bars.Text(setup.steps[1].macro) then
            -- Find verifies the running block without requiring or creating a calibration.
            local _,_,_,_,steps = Bars.Tartarus.Find("F")
            bound=steps==setup.steps
            if not bound then
                local runner = runners[setup.key]
                local loaded = runner and runner.validRecord == setup and runner.usesBlocks
                    and _G[sequenceButtonName(setup.key)] == runner
                notice = loaded and tr("F prüfen","Check F") or tr("Nicht geladen","Not loaded")
            elseif not matchesKeypadOpener(setup) then
                notice = tr("Start prüfen","Check opener")
            end
        end
    else
        list=records()
    end
    -- Index zero is only a view. All other indices retain their editor meaning.
    local offset=setup and 1 or 0
    sequenceTotal=#list+offset
    local rows = capacity(insets.sequence, 36)
    leftPage = math.max(0, math.min(leftPage, math.max(0, sequenceTotal - rows)))
    for slot = 1, rows do
        local i = leftPage + slot - offset
        local record = i==0 and setup or list[i]
        if record then
            local row = listRow("sequence", insets.sequence, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * 36)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * 36)
            row:SetHeight(34)
            row.icon:SetTexture(record.steps[1] and record.steps[1].icon or questionIcon)
            row.label:SetText(record.label)
            row.label:SetPoint("RIGHT", row.detail, "LEFT", -8, 0)
            local modes = {combat = tr("Kampf", "Combat"), target = tr("Zielwechsel", "Target")}
            local steps = #record.steps
            row.detail:SetText(steps .. (steps == 1 and tr(" Schritt", " step") or tr(" Schritte", " steps"))
                .. (modes[record.resetMode] and (" · " .. modes[record.resetMode]) or ""))
            if i==0 then
                row.label:SetText((bound and "F · " or "").."Keypad · "..record.label)
                row.detail:SetText(notice or tr("Nur Anzeige","Read only"))
                row:RegisterForDrag()
                row:SetScript("OnDragStart",nil)
                row:SetScript("OnClick",function()
                    local names={}
                    for _,step in ipairs(record.steps) do
                        if Bars.Table(step) and Bars.Text(step.name) then names[#names+1]=step.name end
                    end
                    hint:SetText(table.concat(names," → "))
                end)
            else
                row:RegisterForDrag("LeftButton")
                row:SetScript("OnClick", function() searchBox:SetText("") start(i) end)
                row:SetScript("OnDragStart", function()
                    if InCombatLockdown() then return end
                    local index = Bars.MacroLookup(record.key)
                    if index then PickupMacro(index); dragStart() end
                end)
            end
            row:Show()
        end
    end
    setCount(sequenceCount, sequenceTotal, tr("Folge", "sequence"), tr("Folgen", "sequences"))
    local offer,problem
    if not setup then offer,problem=missingStarter() end
    if pendingStarter and Store.Spec()==71 then
        if offer then pendingStarter=nil
        elseif NRF.ValidStarterPlacement(pendingStarter) and Bars.Supported() then
            offer,problem=pendingStarter,nil
        elseif not bound and not problem then
            problem=placementProblem(pendingStarter)
        end
    end
    if problem then
        emptyText:Hide()
        hint:SetText(problem)
        return
    end
    if offer then
        emptyText:Hide()
        if not footer.recreate then createStarterButton() end
        if offer.place then
            hint:SetText(tr("Nur das Standardmakro auf den freien F-Platz setzen.",
                "Only the default macro will be placed on the empty F slot."))
            footer.recreate:SetText(offer.index and tr("Auf F setzen","Place on F")
                or tr("Neu erstellen + auf F","Recreate + place on F"))
        else
            hint:SetText(offer.spec==71 and tr("F ist nicht freigegeben. Nur das Makro wird erstellt.",
                "F is not available. Only the macro will be created.")
                or tr("NoRushFlow-Makro fehlerhaft","NoRushFlow macro error"))
            footer.recreate:SetText(tr("Makro neu erstellen","Recreate macro"))
        end
        footer.recreate.offer=offer
        footer.recreate:Show()
        return
    end
    emptyText:SetShown(sequenceTotal == 0)
    if setup then
        hint:SetText(tr("Keypad-Folge anklicken, um die Schritte zu sehen. Eigene Folgen sind bearbeitbar.",
            "Click the Keypad sequence to view its steps. You can edit your own sequences."))
    else
        hint:SetText(tr("Folge anklicken zum Bearbeiten, in die Aktionsleiste ziehen zum Benutzen.",
            "Click a sequence to edit it, drag it onto your action bar to use it."))
    end
    for _, runner in pairs(runners) do
        if runner.usesBlocks then
            hint:SetText(tr("Aufs Blizzard-Leistenfeld ziehen und per Taste zaubern, nicht per Maus. Andere Leisten-Add-ons: auf eigene Gefahr.",
                "Drag onto a Blizzard action bar and cast by key, not mouse. Other bar add-ons: at your own risk."))
            break
        end
    end
end

local function drawSpells()
    local list = filteredSpells()
    local rows = capacity(insets.spell, ROW_H)
    spellOffset = math.max(0, math.min(spellOffset, math.max(0, #list - rows)))
    for slot = 1, rows do
        local spell = list[spellOffset + slot]
        if spell then
            local row = listRow("spell", insets.spell, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * ROW_H)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * ROW_H)
            row:SetHeight(ROW_H - 2)
            row.icon:SetTexture(spell.icon or questionIcon)
            row.label:SetText(spell.name)
            row.label:SetTextColor(unpack(spell.assistant and C.mint or C.text))
            row.detail:SetText("")
            row:RegisterForDrag()
            row:SetScript("OnDragStart", nil)
            row:SetScript("OnClick", function()
                if not draft then return end
                draft[#draft + 1] = spell
                rightPage = math.max(0, #draft - capacity(insets.step, STEP_H))
                draw()
            end)
            row:Show()
        end
    end
    setCount(spellCount, #list, tr("Zauber", "spell"), tr("Zauber", "spells"))
end

local extraLabels = {
    kick = tr("Unterbrechen", "Interrupt"), def = tr("Schutz", "Defence"), cc = tr("Kontrolle", "Control"),
    move = tr("Bewegung", "Movement"), util = tr("Hilfe", "Utility"),
}

-- Sits below the spell list, which gives up as many rows as the hints need.
local function drawExtras()
    local used = {}
    for _, step in ipairs(draft) do
        used[step.name] = true
        if step.castName then used[step.castName] = true end
    end
    local shown = {}
    for _, spell in ipairs(extras) do
        if not used[spell.name] and #shown < EXTRA_MAX then shown[#shown + 1] = spell end
    end
    local boxHeight = #shown * EXTRA_ROW + 8
    local bottom = #shown > 0 and FOOT + boxHeight + 26 or FOOT
    insets.spell:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PAD, bottom)
    insets.spell.bottom = bottom
    insets.extra:SetHeight(boxHeight)
    insets.extra:SetShown(#shown > 0)
    extraHeading:SetShown(#shown > 0)
    for slot, spell in ipairs(shown) do
        local row = listRow("extra", insets.extra, slot)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * EXTRA_ROW)
        row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * EXTRA_ROW)
        row:SetHeight(EXTRA_ROW - 2)
        row.icon:SetSize(20, 20)
        row.icon:SetTexture(spell.icon or questionIcon)
        row.icon:SetDesaturated(spell.locked == true)
        row.icon:SetAlpha(spell.locked and .6 or 1)
        row.label:SetText(spell.name)
        row.label:SetTextColor(unpack(spell.locked and C.disabled or C.text))
        row.label:SetPoint("RIGHT", row.detail, "LEFT", -6, 0)
        row.detail:SetText(spell.locked and (tr("ab Stufe ", "level ") .. spell.level) or extraLabels[spell.group] or "")
        row.detail:SetTextColor(unpack(spell.locked and C.disabled or C.muted))
        row:SetScript("OnEnter", function(self)
            if not (GameTooltip and GameTooltip.SetSpellByID) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if pcall(GameTooltip.SetSpellByID, GameTooltip, spell.id) then GameTooltip:Show() end
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        -- Drag the spell onto an action bar slot like from the spellbook.
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function()
            if spell.locked or (InCombatLockdown and InCombatLockdown()) then return end
            local pickup = C_Spell and C_Spell.PickupSpell or PickupSpell
            if pickup and pcall(pickup, spell.id) then dragStart() end
        end)
        row:Show()
    end
end

local function drawPreview()
    local rows = capacity(insets.preview, PREVIEW_ROW)
    previewOffset = math.max(0, math.min(previewOffset, math.max(0, #upcoming - rows)))
    for slot = 1, rows do
        local spell = upcoming[previewOffset + slot]
        if spell then
            local row = listRow("preview", insets.preview, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * PREVIEW_ROW)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * PREVIEW_ROW)
            row:SetHeight(PREVIEW_ROW - 2)
            row.icon:SetTexture(spell.icon or questionIcon)
            row.icon:SetDesaturated(true)
            row.icon:SetAlpha(.6)
            row.label:SetText(spell.name)
            row.label:SetTextColor(unpack(C.disabled))
            row.label:SetPoint("RIGHT", row.detail, "LEFT", -6, 0)
            row.detail:SetText(tr("ab Stufe ", "level ") .. spell.level)
            row.detail:SetTextColor(unpack(C.disabled))
            row:EnableMouse(false)
            row:Show()
        end
    end
    setCount(previewCount, #upcoming, tr("Zauber", "spell"), tr("Zauber", "spells"))
    previewEmpty:SetShown(#upcoming == 0)
end

local function replaceStep(i, changes)
    if not (draft and draft[i]) then return end
    local updated = {}
    for key, value in pairs(draft[i]) do updated[key] = value end
    for key, value in pairs(changes) do updated[key] = value end
    draft[i] = updated
end

local function drawSteps()
    local record = editing and records()[editing] or templateDraft
    local priority = record and priorityNames(record.priority) or {}
    if #priority > 0 then
        local title = record.combatPriority and tr("Priorität im Kampf", "Priority in combat") or tr("Priorität", "Priority")
        priorityText:SetText(title .. " · " .. table.concat(priority, ", "))
        priorityText:Show()
    else
        priorityText:Hide()
    end
    local top = STEP_TOP + (#priority > 0 and 22 or 0)
    if insets.step.top ~= top then
        insets.step:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT_X, -top)
        insets.step.top = top
    end
    local rows = capacity(insets.step, STEP_H)
    rightPage = math.max(0, math.min(rightPage, math.max(0, #draft - rows)))
    for slot = 1, rows do
        local i = rightPage + slot
        local step = draft[i]
        if step then
            local row = stepRow(slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * STEP_H)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * STEP_H)
            row.number:SetText(i)
            row.icon:SetTexture(step.icon or questionIcon)
            local spells = step.macro and blockSpells(step) or {}
            row.label:SetText(#spells > 1 and table.concat(spells, " › ") or step.name)
            row:SetScript("OnEnter", function(self)
                if #spells < 2 then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(tr("Dieser Schritt probiert der Reihe nach:", "This step tries in order:"))
                for position, name in ipairs(spells) do GameTooltip:AddLine(position .. ". " .. name, 1, 1, 1) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row.count:SetText(stepLabel(step))
            row.count:SetScript("OnClick", function(_, mouse)
                local current = step.oncePerTarget and 6 or (step.repeats or 1)
                local nextMode = (current - 1 + (mouse == "RightButton" and -1 or 1)) % 6 + 1
                replaceStep(i, {oncePerTarget = nextMode == 6, repeats = nextMode == 6 and 1 or nextMode})
                draw()
            end)
            row.mouseover:SetChecked(step.mouseover == true)
            row.mouseover:SetScript("OnClick", function(self)
                if InCombatLockdown() then self:SetChecked(step.mouseover == true) return end
                replaceStep(i, {mouseover = self:GetChecked() == true})
                draw()
            end)
            row.up:SetEnabled(i > 1)
            row.down:SetEnabled(i < #draft)
            if not row.up.auroraGlyph then
                row.up:SetAlpha(i > 1 and 1 or .35)
                row.down:SetAlpha(i < #draft and 1 or .35)
            end
            for button, delta in pairs({[row.up] = -1, [row.down] = 1}) do
                button:SetScript("OnClick", function()
                    local j = i + delta
                    if not (draft and draft[i] and draft[j]) then return end
                    draft[i], draft[j] = draft[j], draft[i]
                    if j <= rightPage then rightPage = j - 1 elseif j > rightPage + rows then rightPage = j - rows end
                    draw()
                end)
            end
            row.remove:SetScript("OnClick", function()
                if not (draft and draft[i]) then return end
                table.remove(draft, i)
                draw()
            end)
            row:Show()
        end
    end
    setCount(stepCount, #draft, tr("Schritt", "step"), tr("Schritte", "steps"))
    local fallback = record and macroSpellName(record.fallback)
    stepHeading:SetText(tr("Reihenfolge", "Order") .. (fallback and tr(" · Assistent als Reserve", " · Assistant fallback") or ""))
    emptyText:SetShown(#draft == 0)
end

-- Only a saved sequence has a macro that can go onto an action bar.
local function drawDragIcon()
    local button, record = panel.dragIcon, editing and records()[editing]
    local steps = record and record.steps or draft
    button.icon:SetTexture(steps and steps[1] and steps[1].icon or questionIcon)
    button.ready = record and Bars.MacroLookup(record.key) and true or false
    button.icon:SetDesaturated(not button.ready)
    button:SetAlpha(button.ready and 1 or .4)
end

local function buildDragIcon()
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(32, 32)
    button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -(HEADER + 5))
    button.iconSlot = true
    button.rim = button:CreateTexture(nil, "BACKGROUND")
    button.rim:SetAllPoints()
    button.rim:SetColorTexture(unpack(C.amber))
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(.08, .92, .08, .92)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(button.icon)
    hover:SetColorTexture(1, 1, 1, .18)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.ready and tr("In die Aktionsleiste ziehen", "Drag to your action bar")
            or tr("Erst speichern", "Save first"), 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        local record = editing and records()[editing]
        local index = record and Bars.MacroLookup(record.key)
        if index then PickupMacro(index); dragStart() end
    end)
    panel.dragIcon = button
    return button
end

draw = function()
    if not panel then return end
    hideAll()
    footer.delete:Hide()
    if footer.recreate then
        footer.recreate:Hide()
        footer.recreate.offer=nil
    end
    local editMode = draft ~= nil
    for _, region in ipairs(visible.list) do region:SetShown(not editMode) end
    for _, region in ipairs(visible.edit) do region:SetShown(editMode) end
    hint:SetTextColor(unpack(C.muted))
    if not editMode then
        subtitle:SetText(tr("Deine Zauberfolgen für die Aktionsleisten", "Your spell sequences for the action bars"))
        -- Parent the text to the inset: child frames draw above the panel's own regions.
        emptyText:SetParent(insets.sequence)
        emptyText:ClearAllPoints()
        emptyText:SetPoint("CENTER", insets.sequence, "CENTER")
        emptyText:SetText(tr("Noch keine Folge. Starte mit „+ Neue Folge“.", "No sequence yet. Start with “+ New sequence”."))
        drawList()
        return
    end
    subtitle:SetText(editing and tr("Folge bearbeiten", "Edit sequence") or tr("Neue Folge", "New sequence"))
    emptyText:SetParent(insets.step)
    emptyText:ClearAllPoints()
    emptyText:SetPoint("CENTER", insets.step, "CENTER")
    emptyText:SetText(tr("Links einen Zauber anklicken,\num ihn als Schritt anzuhängen.",
        "Click a spell on the left\nto append it as a step."))
    for mode, b in pairs(modeButtons) do Menu.Select(b, mode == resetMode) end
    footer.delete:SetShown(editing ~= nil)
    -- Standard sequences return automatically after deletion, so the action is really a reset.
    local current = editing and records()[editing]
    footer.delete:SetText(current and current.preset and tr("Zurücksetzen", "Reset") or tr("Löschen", "Delete"))
    if resetMode == "target" then
        hint:SetText(tr("Zielwechsel: Die Folge beginnt bei jedem neuen Ziel wieder bei Schritt 1.",
            "Target: the sequence restarts at step 1 for every new target."))
    elseif resetMode == "combat" then
        hint:SetText(tr("Kampf: Nach Kampfende beginnt die Folge wieder bei Schritt 1.",
            "Combat: the sequence resets to step 1 when combat ends."))
    else
        hint:SetText(tr("Zauber links anklicken · Mausrad scrollt · Reihenfolge rechts anpassen",
            "Click spells on the left · mouse wheel scrolls · adjust the order on the right"))
    end
    drawDragIcon()
    drawExtras()
    drawSpells()
    drawSteps()
    drawPreview()
end


function Menu.AddNRFRetailDruidPresets(new)
    if Store.Class()~="DRUID" then return end
    local anchor=new
    for _,row in ipairs({{"damage",tr("Bärvorlage","Bear preset")},{"caster",tr("Zaubervorlage","Caster preset")}}) do
        local kind,label=row[1],row[2]
        local b=Menu.Button(CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"))
        b:SetSize(105,30)
        b:SetPoint("LEFT",anchor,"RIGHT",6,0)
        b:SetText(label)
        b:SetScript("OnClick",function()
            if InCombatLockdown() or Store.TalentChangePending() or Store.Spec()~=104 or Store.SpecKey()~=104 then
                print(tr("Diese Vorlagen sind für Wächter außerhalb des Kampfs.","These presets are for Guardian outside combat."))
                return
            end
            local linked=kind=="damage" and Bars.DPSPlacement and Bars.DPSPlacement.ConfirmedF()
            local choice
            for index,record in ipairs(records()) do
                local match=linked and record==linked
                    or not linked and (record.preset or record.templateKind)==kind
                        and (kind~="caster" or record.retailCaster==true)
                if match then
                    if choice then
                        print(tr("Mehrere passende Folgen; wähle eine in der Liste.","Multiple matching sequences; choose one from the list."))
                        return
                    end
                    choice=index
                end
            end
            searchBox:SetText("")
            if choice then return start(choice) end
            local drafts=NRF.RotationDrafts()
            local want=drafts and drafts[kind]
            if not want then return end
            want.kind=kind
            start(nil,want)
        end)
        visible.list[#visible.list+1]=b
        anchor=b
    end
end

-- Parts of build(): Lua 5.1 allows 60 outer variables per function.
function Menu.AddNRFSequenceList()
    -- List mode
    insets.sequence = inset(PAD, HEADER + 34, WIDTH - 2 * PAD)
    scroll(insets.sequence, function(v) leftPage = v end, function() return leftPage end,
        function() return sequenceTotal end, 36)
    local listHeading = text(panel, "heading")
    listHeading:SetPoint("BOTTOMLEFT", insets.sequence, "TOPLEFT", 2, 8)
    listHeading:SetText(tr("Meine Folgen", "My sequences"))
    sequenceCount = text(panel, "small", C.muted)
    sequenceCount:SetJustifyH("RIGHT")
    sequenceCount:SetPoint("BOTTOMRIGHT", insets.sequence, "TOPRIGHT", -2, 8)
    local new = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    new:SetSize(190, 30)
    new:SetPoint("BOTTOMLEFT", PAD, 18)
    new:SetText(tr("+ Neue Folge", "+ New sequence"))
    new:SetScript("OnClick", function() searchBox:SetText("") start(nil) end)
    for _, region in ipairs({insets.sequence, listHeading, sequenceCount, new}) do
        visible.list[#visible.list + 1] = region
    end
    Menu.AddNRFRetailDruidPresets(new)
end

function Menu.AddNRFFooter()
    footer.delete = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.delete:SetSize(120, 30)
    footer.delete:SetPoint("BOTTOMLEFT", PAD, 18)
    footer.delete:SetText(tr("Löschen", "Delete"))
    footer.delete:SetScript("OnClick", requestDelete)
    footer.back = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.back:SetSize(120, 30)
    footer.back:SetPoint("BOTTOMLEFT", RIGHT_X, 18)
    footer.back:SetText(tr("Zurück", "Back"))
    footer.back:SetScript("OnClick", function() draft = nil leftPage = 0 draw() end)
    footer.save = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.save:SetSize(RIGHT_W - 128, 30)
    footer.save:SetPoint("BOTTOMRIGHT", -PAD, 18)
    footer.save:SetText(tr("Speichern", "Save"))
    footer.save:SetScript("OnClick", save)
end

local function build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(WIDTH, height)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    Menu.Window(panel, HEADER)
    title = Menu.Text(panel, "title")
    title:SetPoint("TOPLEFT", PAD, -12)
    title:SetText(Menu.rotationTitle)
    if NATIVE then
        -- Centred in Blizzard's own title bar.
        title:SetFontObject(GameFontNormal)
        title:ClearAllPoints()
        title:SetPoint("TOP", panel, "TOP", 0, -5)
    end
    subtitle = text(panel, "small", C.muted)
    subtitle:SetPoint("TOPLEFT", PAD, -34)
    local close = Menu.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
    close:SetPoint("TOPRIGHT", NATIVE and 2 or -3, NATIVE and 1 or -3)
    close:SetScript("OnClick", function() panel:Hide() end)
    panel.closeButton = close
    visible = {list = {}, edit = {}}

    Menu.AddNRFSequenceList()

    -- Edit mode, left column: searchable spell list
    spellHeading = text(panel, "heading")
    spellHeading:SetPoint("TOPLEFT", PAD + 2, -(HEADER + 12))
    spellHeading:SetText(tr("Zauber", "Spells"))
    spellCount = text(panel, "small", C.muted)
    spellCount:SetJustifyH("RIGHT")
    spellCount:SetPoint("TOPRIGHT", panel, "TOPLEFT", PAD + LEFT_W - 2, -(HEADER + 15))
    searchBox = inputBox(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    searchBox:SetPoint("TOPLEFT", PAD + 6, -(HEADER + 34))
    searchBox:SetSize(LEFT_W - 6, 24)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(40)
    local searchHint = text(searchBox, "small", C.disabled)
    searchHint:SetPoint("LEFT", 2, 0)
    searchHint:SetText(tr("Suchen …", "Search …"))
    searchBox:SetScript("OnTextChanged", function(self)
        local value = self:GetText() or ""
        searchHint:SetShown(value == "")
        filter, spellOffset = value:lower(), 0
        if draft then draw() end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local first = filteredSpells()[1]
        if first and draft then
            draft[#draft + 1] = first
            rightPage = math.max(0, #draft - capacity(insets.step, STEP_H))
            draw()
        end
    end)
    insets.spell = inset(PAD, HEADER + 66, LEFT_W)
    scroll(insets.spell, function(v) spellOffset = v end, function() return spellOffset end,
        function() return #filteredSpells() end, ROW_H)

    -- Edit mode, right column: name, restart mode and steps
    local nameLabel = text(panel, "body", C.muted)
    nameLabel:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 16))
    nameLabel:SetText("Name")
    nameBox = inputBox(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    nameBox:SetPoint("TOPLEFT", RIGHT_X + 96, -(HEADER + 10))
    nameBox:SetSize(RIGHT_W - 96 - 40, 24)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(32)
    nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    resetLabel = text(panel, "body", C.muted)
    resetLabel:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 44))
    resetLabel:SetText(tr("Neustart", "Restart"))
    -- The buttons start after the label, however long its translation is.
    local labelWidth = math.max(90, math.ceil((resetLabel.GetStringWidth and resetLabel:GetStringWidth() or 0) + 12))
    local x = RIGHT_X + labelWidth
    for _, option in ipairs({{"none", tr("Aus", "Off"), 70}, {"combat", tr("Kampf", "Combat"), 84},
        {"target", tr("Zielwechsel", "Target"), math.max(70, RIGHT_W - labelWidth - 70 - 84 - 8)}}) do
        local mode = option[1]
        local b = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
        b:SetSize(option[3], 26)
        b:SetPoint("TOPLEFT", x, -(HEADER + 38))
        b:SetText(option[2])
        b:SetScript("OnClick", function()
            if InCombatLockdown() then return end
            resetMode = mode
            draw()
        end)
        modeButtons[mode] = b
        visible.edit[#visible.edit + 1] = b
        x = x + option[3] + 4
    end
    priorityText = text(panel, "body", C.text)
    priorityText:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 74))
    priorityText:SetWidth(RIGHT_W - 4)
    insets.step = inset(RIGHT_X, STEP_TOP, RIGHT_W)
    scroll(insets.step, function(v) rightPage = v end, function() return rightPage end,
        function() return draft and #draft or 0 end, STEP_H)
    insets.extra = inset(PAD, 0, LEFT_W)
    insets.extra:ClearAllPoints()
    insets.extra:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PAD, FOOT)
    insets.extra:EnableMouseWheel(false)
    extraHeading = text(panel, "small", C.amber)
    extraHeading:SetPoint("BOTTOMLEFT", insets.extra, "TOPLEFT", 2, 4)
    extraHeading:SetText(tr("Extra auf die Leiste (ziehen)", "Extra for your action bar (drag)"))
    insets.preview = inset(RIGHT_X, 0, RIGHT_W)
    insets.preview:ClearAllPoints()
    insets.preview:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", RIGHT_X, FOOT)
    insets.preview:SetHeight(PREVIEW_H)
    insets.preview.fixedRows = math.floor((PREVIEW_H - 8) / PREVIEW_ROW)
    scroll(insets.preview, function(v) previewOffset = v end, function() return previewOffset end,
        function() return #upcoming end, PREVIEW_ROW)
    insets.step:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", RIGHT_X, FOOT + PREVIEW_H + 26)
    insets.step.bottom = FOOT + PREVIEW_H + 26
    previewHeading = text(panel, "small", C.amber)
    previewHeading:SetPoint("BOTTOMLEFT", insets.preview, "TOPLEFT", 2, 4)
    previewHeading:SetText(tr("Kommt später dazu · Standardfolge", "Added later · default sequence"))
    previewCount = text(panel, "small", C.muted)
    previewCount:SetJustifyH("RIGHT")
    previewCount:SetPoint("BOTTOMRIGHT", insets.preview, "TOPRIGHT", -2, 4)
    previewEmpty = text(insets.preview, "small", C.muted)
    previewEmpty:SetPoint("CENTER")
    previewEmpty:SetText(tr("Keine weiteren Zauber vorgesehen.", "No further spells planned."))
    stepHeading = text(panel, "small", C.amber)
    stepHeading:SetPoint("BOTTOMLEFT", insets.step, "TOPLEFT", 2, 4)
    stepHeading:SetWidth(RIGHT_W - 74)
    stepHeading:SetText(tr("Reihenfolge", "Order"))
    stepCount = text(panel, "small", C.muted)
    stepCount:SetJustifyH("RIGHT")
    stepCount:SetPoint("BOTTOMRIGHT", insets.step, "TOPRIGHT", -2, 4)

    Menu.AddNRFFooter()
    for _, region in ipairs({spellHeading, spellCount, searchBox, insets.spell, nameLabel, nameBox, resetLabel,
        insets.step, stepHeading, stepCount, priorityText, footer.back, footer.save,
        insets.preview, previewHeading, previewCount, insets.extra, extraHeading, buildDragIcon()}) do
        visible.edit[#visible.edit + 1] = region
    end

    emptyText = text(panel, "body", C.muted)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetWordWrap(true)
    emptyText:SetDrawLayer("OVERLAY", 2)
    hint = text(panel, "small", C.muted)
    hint:SetJustifyH("RIGHT")
    hint:SetPoint("BOTTOMRIGHT", -PAD, 52)
    hint:SetPoint("BOTTOMLEFT", PAD, 52)
    reskin(panel, "window")
end

local tabs={}
local OVERLAY_TOP = 74

local function measure(frame, method)
    local ok, value = pcall(frame[method], frame)
    if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then return value end
end

-- Dock beside the book when there is room (minimised book). If the wide two-page book would push the
-- window off screen, lay it over the right-hand page instead, below the book's title bar, so both fit.
-- The book itself is never resized: changing Blizzard's spellbook from addon code would taint it.
-- The book handed in can be the content frame inside Blizzard's window (PlayerSpellsFrame.SpellBookFrame
-- in Retail and Forever), which starts below the title bar. The docked window matches the whole
-- window instead. Returns how far the window reaches above and below the book, in the book's units.
local function windowReach(book)
    local window = PlayerSpellsFrame and book == PlayerSpellsFrame.SpellBookFrame and PlayerSpellsFrame
    if not window then return 0, 0 end
    local top, bottom = measure(book, "GetTop"), measure(book, "GetBottom")
    local wTop, wBottom = measure(window, "GetTop"), measure(window, "GetBottom")
    if not (top and bottom and wTop and wBottom) then return 0, 0 end
    return math.max(0, math.floor(wTop - top + .5)), math.max(0, math.floor(bottom - wBottom + .5))
end

local function place(book)
    local bookHeight, right = measure(book, "GetHeight"), measure(book, "GetRight")
    local above, below = windowReach(book)
    local screen = measure(UIParent, "GetRight")
    local bookScale, uiScale = measure(book, "GetEffectiveScale") or 1, measure(UIParent, "GetEffectiveScale") or 1
    local fits = right and screen and (right + 6 + WIDTH) * bookScale <= screen * uiScale
    panel:ClearAllPoints()
    if fits or not right or not bookHeight or bookHeight - OVERLAY_TOP - 8 < 420 then
        local full = bookHeight and bookHeight + above + below
        height = full and full > MIN_HEIGHT and math.floor(full) or MIN_HEIGHT
        panel:SetHeight(height)
        -- Beside the whole window (its right edge may lie outside the content frame), top to top.
        local window = (above > 0 or below > 0) and PlayerSpellsFrame or book
        panel:SetPoint("TOPLEFT", window, "TOPRIGHT", 6, 0)
    else
        height = math.floor(bookHeight - OVERLAY_TOP - 8)
        panel:SetHeight(height)
        panel:SetPoint("TOPRIGHT", book, "TOPRIGHT", -8, -OVERLAY_TOP)
    end
end

local function toggle(book, forceShow)
    if InCombatLockdown() or not NRF.char then return end
    if panel and panel:IsShown() then
        -- The command and the menu button always open; only the tab button toggles.
        if forceShow and panel:GetParent()==book then return end
        panel:Hide()
        if not forceShow then return end
    end
    if not panel then build() end
    panel:SetParent(book)
    panel:SetFrameStrata("HIGH")
    panel:SetFrameLevel(book:GetFrameLevel()+30)
    place(book)
    draft,editing,leftPage=nil,nil,0
    filter,spellOffset="",0
    searchBox:SetText("")
    panel:Show()
    draw()
end

local function attach(book)
    if not book or tabs[book] then return end
    local header=book
    if PlayerSpellsFrame and book==PlayerSpellsFrame.SpellBookFrame then header=PlayerSpellsFrame end
    local close=header.CloseButton
    local resize=header.MaximizeMinimizeButton or header.MaximizeMinimizeFrame
    -- The title controls can sit outside the clipped spellbook content frame.
    local owner=close and close:GetParent() or header
    local tab=Menu.Button(CreateFrame("Button",nil,owner,NATIVE and "UIPanelButtonTemplate" or nil))
    tab:SetSize(112,22)
    tab:SetText("Rotation")
    tab:SetFrameStrata(close and close:GetFrameStrata() or header:GetFrameStrata())
    tab:SetFrameLevel(math.max(owner:GetFrameLevel(),close and close:GetFrameLevel() or 0,
        resize and resize:GetFrameLevel() or 0)+2)
    if resize and resize:IsShown() then
        tab:SetPoint("RIGHT",resize,"LEFT",-3,0)
    elseif close then
        tab:SetPoint("RIGHT",close,"LEFT",-30,0)
    else
        tab:SetPoint("TOPRIGHT",header,"TOPRIGHT",-58,-3)
    end
    tab:SetShown(book:IsShown())
    book:HookScript("OnShow",function() tab:Show() end)
    -- Follow Blizzard's own minimise/maximise of the book while the window is open.
    for frame in pairs({[book]=true,[header]=true}) do
        frame:HookScript("OnSizeChanged",function()
            if panel and panel:IsShown() and panel:GetParent()==book and not InCombatLockdown() then
                place(book)
                draw()
            end
        end)
    end
    tab:SetScript("OnClick",function() toggle(book) end)
    book:HookScript("OnHide",function()
        tab:Hide()
        if panel and panel:GetParent()==book then panel:Hide() end
    end)
    tabs[book]=tab
    reskin(tab, "tab")
end

local function attachBooks()
    if InCombatLockdown() then return end
    attach(SpellBookFrame)
    attach(SpellbookFrame)
    attach(SpellBookStandaloneFrame)
    if PlayerSpellsFrame then attach(PlayerSpellsFrame.SpellBookFrame or PlayerSpellsFrame) end
end

function NRF.InitializeRotation()
    local taken=SlashCmdList.NRFROTATION
    if taken and taken~=NRF.rotationClaim then return end
    if SlashCmdList.BUDDYROTATION and taken then
        -- With the rotation claimed early, BuddyRotation stays dormant and only left its empty
        -- placeholder command behind. Drop it so NoRushFlow's own command takes the slot.
        SlashCmdList.BUDDYROTATION=nil
    elseif SlashCmdList.BUDDYROTATION then
        -- An older BuddyRotation claimed the rotation before NoRushFlow could. Two editors would
        -- fight over the same macros, so stay dormant and ask for the update.
        if NRF.DisableOlderBuddy and NRF.DisableOlderBuddy() then
            print(tr("NoRushFlow: Eine ältere BuddyRotation war aktiv und wurde deaktiviert. Nach /reload übernimmt NoRushFlow die Rotationen.",
                "NoRushFlow: An older BuddyRotation was active and has been disabled. After /reload NoRushFlow manages the rotations."))
        else
            print(tr("NoRushFlow: Eine ältere BuddyRotation ist aktiv. Bitte BuddyRotation aktualisieren oder deaktivieren, dann übernimmt NoRushFlow die Rotationen.",
                "NoRushFlow: An older BuddyRotation is active. Update or disable BuddyRotation so NoRushFlow can manage rotations."))
        end
        return
    end
    local quiet=NRF.RotationBrand.slash.."QUIET"
    _G["SLASH_"..quiet.."1"]="/nq"
    _G["SLASH_"..quiet.."2"]="/brq"
    SlashCmdList[quiet]=function()
        quietUntil=GetTime()+0.25
    end
    local pendingRestore=InCombatLockdown()
    if not pendingRestore then installRotationErrorFilter() end
    Store.SetSpecKey(currentSpec())
    migrateLegacy(false)
    watchBlockKeys()
    restoreSequences()
    -- Bundled defaults per class and spec (the presets module).
    local function createMissingRelease(record,kind)
        if InCombatLockdown() or Store.TalentChangePending() or currentSpec() ~= Store.SpecKey()
            or select(2, Bars.MacroLookup(record.key,true)) ~= "missing" then return false end
        local options = Compiler.MouseoverOptions(record.steps, kind == "heal", game)
        local body = Compiler.Launcher(record, options, game)
        if not body then return false end
        return not sync(record,body,options,false,true) and type(record.body) == "string"
    end

    function NRF.ReadDPSSequences()
        if InCombatLockdown() or Store.TalentChangePending() or currentSpec()~=Store.SpecKey() then return end
        local list,data=records()
        if not Bars.Table(list) or not Bars.Table(data) or not Bars.Table(data.specs) then return end
        local used={}
        for _,group in pairs(data.specs) do
            if not Bars.Table(group) then return end
            for _,rec in ipairs(group) do
                if not Bars.Table(rec) or not Bars.Text(rec.key) then return end
                used[rec.key:lower()]=true
            end
        end
        for _,key in pairs(NRF.char.presetKeys or {}) do
            if not Bars.Text(key) then return end
            used[key:lower()]=true
        end
        return list,used,serial()
    end
    local function prepareDPSMacro(record, existing)
        local plan=Compiler.Compile(record,{game=game})
        local body=plan and plan.body
        if not Bars.Text(body) or (existing and Bars.RouteBody(existing)~=Bars.RouteBody(body)) then return end
        local book=NRF.MacroTools.Library()
        if not book or not NRF.MacroTools.Ready(book) or NRF.MacroTools.CharacterTab() then return end
        local icon=body:sub(1,#tooltipLine)==tooltipLine and questionIcon or record.steps[1].icon or questionIcon
        local after=NRF.MacroTools.Create(book,{name=record.key,body=body,icon=icon})
        if not after then return end
        record.body,record.macroFormat=body,Compiler.MACRO_FORMAT
        return NRF.ConnectCharacterRotation(record)
    end
    function NRF.PrepareDPSSequence(offer)
        local list,used,counter=NRF.ReadDPSSequences()
        if not list or NRF.char.rotationPresetsOff or Bars.Blocked() or not Bars.CursorFree()
            or not Bars.Text(offer.name) or not Compiler.IsAddonMacro(offer.name) then return end
        local index,scope=Bars.MacroLookup(offer.name,true)
        if offer.new then
            local draft=NRF.RotationDrafts()
            local role=(offer.role=="area" or offer.role=="heal") and offer.role or "damage"
            local want=draft and draft[role]
            if not want or index or scope~="missing" or used[offer.name:lower()]
                or not Bars.Number(counter) or not Bars.Number(offer.serial) or offer.serial<=counter
                or offer.name~=NRF.RotationBrand.keyPrefix..offer.serial then return end
            local record=Store.Clone(want)
            record.key,record.templateKind,record.preset=offer.name,role,nil
            if not NRF.MacroTools.Equal(record,offer.record) or not prepareDPSMacro(record) then return end
            Store.Append(record)
            if Bars.keypadRun and NRF.TrackRotation then NRF.TrackRotation(record,want) end
            setSerial(offer.serial)
            return true
        end
        local record
        for _,rec in ipairs(list) do
            if rec.key==offer.name then
                if record then return end
                record=rec
            end
        end
        if not record or not NRF.MacroTools.Equal(record,offer.record) or not Bars.Text(record.body) then return end
        -- An untouched default of an older version becomes the current one before it goes on F or G.
        local function current()
            local drafts=Bars.keypadRun and NRF.TrackRotation and NRF.RotationDrafts()
            if drafts then NRF.TrackRotation(record,drafts[offer.role]) end
            return true
        end
        local _,_,body
        if index then _,_,body=Bars.Call(GetMacroInfo,index) end
        if index and scope=="character" and Bars.RouteBody(body)==Bars.RouteBody(record.body) then
            -- A stored default is no setup launcher. That check wants the macro to lie on F already, but the keypad has just emptied
            -- the key, and nothing of the new specialization was placed (zentrale #80).
            return not sync(record,nil,nil,true) and current()
        end
        -- "removed" is a rotation deleted in the cleanup. This offer was previewed and confirmed.
        if (scope~="missing" and scope~="removed") or not offer.create then return end
        local options=Compiler.MouseoverOptions(record.steps,offer.role=="heal",game)
        local wanted=Compiler.Launcher(record,options,game)
        if wanted~=Bars.RouteBody(record.body) then return end
        local clone=Store.Clone(record)
        local prepared=prepareDPSMacro(clone,record.body)
        if prepared and NRF.MacroTools.Unhold then NRF.MacroTools.Unhold(record.key,record.body) end
        return prepared and current()
    end

    local function followMacro(record,role,shared)
        if InCombatLockdown() or Store.TalentChangePending() or currentSpec()~=Store.SpecKey()
            or not Bars.Table(record) or not Compiler.IsAddonMacro(record.key) or record.presetCustom
            or not Store.FollowReady(record) or not Bars.Text(record.body) then return end
        local char,tools=NRF.char,NRF.MacroTools
        if tools and tools.busy~=nil then return end
        local index,scope=Bars.MacroLookup(record.key,true)
        if not index or scope~="character" or macroBody(index)~=normalizedMacroBody(record.body) then return end
        local name,icon,text=Bars.Call(GetMacroInfo,index)
        if name~=record.key or not Bars.Text(text) or not Bars.Public(icon) or icon==nil then return end
        local assigned=char.presetKeys
        if assigned~=nil then
            if not Bars.Table(assigned) then return end
            for kind,key in pairs(assigned) do
                if not Bars.Text(key) or (key:lower()==record.key:lower() and kind~=role) then return end
            end
        end
        local starters=char.tartarusLaunchers
        if starters~=nil then
            if not Bars.Table(starters) then return end
            for _,receipt in pairs(starters) do
                if not Bars.Table(receipt) then return end
                local own=receipt.record
                if receipt.key==record.key or receipt.name==record.key or (Bars.Table(own) and own.key==record.key) then return end
            end
        end
        local byKey=Bars.state
        local slots={}
        if byKey then
            for slot,action in pairs(byKey.managed or {}) do
                if Bars.Table(action) and action.kind=="macro" and (action.id==index or action.name==name) then
                    if not tools or byKey.protected[slot] or action.id~=index or action.name~=name
                        -- F or G as the bar assistant placed it, still with exactly this sequence.
                        or action.preset~=role and not ((role=="damage" or role=="area" or role=="heal") and action.dpsRole==role
                            and action.dpsBody==Bars.RouteBody(record.body))
                        or not Bars.Same(Bars.Read(slot,index),action) or not Bars.VerifiedMacro(action,true) then return end
                    slots[slot]=action
                end
            end
            local links=byKey.tartarus and byKey.tartarus.links
            for _,key in ipairs({"F","G"}) do
                local link=links and links[key]
                if Bars.Table(link) and byKey.protected[link.slot] then
                    local action=Bars.Read(link.slot,index)
                    if not action or (action.kind=="macro" and action.id==index) then return end
                end
            end
        end
        return index,name,icon,text,slots
    end
    local function refreshOwnedRelease(previous,record,kind,shared)
        local index,name,icon,text,slots=followMacro(previous,kind,shared)
        if not index then return false,"ownership" end
        local options=Compiler.MouseoverOptions(record.steps,kind=="heal",game)
        local body=Compiler.Launcher(record,options,game)
        local plan=body and Compiler.Compile(record,{game=game,body=body,mouseover=options})
        if not plan then return false,"compile" end
        if not Bars.Text(body) or #body>255 then return false,"compile" end
        local changed=body~=normalizedMacroBody(text)
        if changed and (shared or type(EditMacro)~="function") then return false,"shared" end
        local tools=NRF.MacroTools
        if tools and tools.busy~=nil then return false,"busy" end
        if tools then tools.busy=slots end
        local function verified(expected,exact)
            if Bars.MacroLookup(name,true)~=index then return false end
            local actual,actualIcon,actualBody=Bars.Call(GetMacroInfo,index)
            -- The reported icon follows the shown spell and may change with the text. The text and place decide.
            return actual==name and Bars.Public(actualIcon) and actualIcon~=nil and Bars.Text(actualBody)
                and (exact and actualBody==expected or (not exact and normalizedMacroBody(actualBody)==expected))
        end
        local function transaction()
            if InCombatLockdown() or Store.TalentChangePending() or currentSpec()~=Store.SpecKey() or not verified(text,true) then
                return false,"changed"
            end
            if changed then
                local ok=pcall(EditMacro,index,nil,nil,body)
                if not ok or not verified(body,false) then return false,"write" end
            end
            record.body,record.macroFormat=body,Compiler.MACRO_FORMAT
            if sync(record,body,options,true) or not verified(body,false) then return false,"runner" end
            if not Store.PutFollow(previous,record) then return false,"store" end
            for _,action in pairs(slots) do
                if action.dpsRole then action.dpsBody=Bars.RouteBody(body) end
            end
            return true
        end
        local ok,committed,cause=pcall(transaction)
        if not ok or not committed then
            -- Only revert our exact known new bytes; never revert someone else's macro.
            if changed and verified(body,false) and not InCombatLockdown() then pcall(EditMacro,index,nil,nil,text) end
            if verified(text,true) then
                local previousOptions=Compiler.MouseoverOptions(previous.steps,kind=="heal",game)
                local safe, failure=pcall(sync,previous,normalizedMacroBody(text),previousOptions,true)
                if not safe or failure then cause="rollback" end
            else cause="rollback" end
        end
        if tools and tools.busy==slots then tools.busy=nil end
        return ok and committed==true,cause
    end
    if NRF.StartRotationPresets then
        NRF.StartRotationPresets({records=records, sync=sync, serial=serial, setSerial=setSerial,
            ready=function() return Store.Migrated() == true end,
            sameSpec=function() return currentSpec() == Store.SpecKey() end,
            runnerExists=function(key) return _G[sequenceButtonName(key)] ~= nil end,
            createRelease=createMissingRelease, refreshRelease=refreshOwnedRelease, followMacro=followMacro,
            baseRecords=Store.BaseRecords, append=Store.Append, putFollow=Store.PutFollow})
    end
    attachBooks()
    if hooksecurefunc and ShowUIPanel then
        hooksecurefunc("ShowUIPanel",function(frame)
            attachBooks()
            if not frame or frame:IsForbidden() or InCombatLockdown() then return end
            local label=frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
            if label and label.GetText then
                local text=label:GetText()
                if SPELLBOOK and Bars.Public(text) and text==SPELLBOOK then attach(frame) end
            end
        end)
    end
    for index, alias in ipairs(NRF.RotationBrand.aliases) do _G["SLASH_"..NRF.RotationBrand.slash..index]=alias end
    SlashCmdList[NRF.RotationBrand.slash]=function(input)
        local command=type(input)=="string" and input:lower():match("^%s*(%S+)")
        local kind
        if (command=="vorlage" or command=="defaults") and NRF.ImportRotationPresets then
            local option=input:lower():match("^%s*%S+%s+(%S+)")
            kind=({schaden="damage", damage="damage", heilung="heal", heal="heal", zauber="caster", caster="caster",
                ["fläche"]="area", flaeche="area", area="area"})[option]
            if not kind then return NRF.ImportRotationPresets(option) end
        end
        if InCombatLockdown() then return end
        local function openVisible()
            for book, tab in pairs(tabs) do
                if book:IsShown() or tab:IsVisible() then
                    if InCombatLockdown() then return true end
                    if kind and panel and panel:IsShown() and draft then
                        hint:SetText(tr("Offenen Entwurf zuerst schließen.", "Close the current draft first."))
                        return true
                    end
                    toggle(book, true)
                    if kind and panel and panel:IsShown() then
                        local wants = NRF.RotationDrafts()
                        local want = wants and wants[kind]
                        if want and currentSpec() == Store.SpecKey() then
                            want.kind = kind
                            start(nil, want)
                        else
                            hint:SetText(tr("Keine passende gelernte Folge.", "No matching learned sequence."))
                        end
                    end
                    return true
                end
            end
        end
        local util=PlayerSpellsUtil
        local anyShown=false
        for book in pairs(tabs) do if book:IsShown() then anyShown=true end end
        -- The modern call also switches an open window from the talents tab to the spellbook.
        if util and util.OpenToSpellBookTab then util.OpenToSpellBookTab()
        elseif anyShown then -- already open
        elseif util and util.ToggleSpellBookFrame then util.ToggleSpellBookFrame()
        elseif util and util.ToggleSpellBook then util.ToggleSpellBook()
        elseif ToggleSpellBook then ToggleSpellBook("spell") end
        attachBooks()
        if openVisible() then return end
        -- Blizzard can create or show the spellbook a moment later; try again before giving up.
        if C_Timer and C_Timer.After then
            C_Timer.After(0.15, function()
                if InCombatLockdown() then return end
                attachBooks()
                if not openVisible() then
                    print(tr("NoRushFlow: Zauberbuch nicht gefunden. Bitte mit P öffnen und den Reiter Rotation nutzen.",
                        "NoRushFlow: Spellbook not found. Open it with P and use the Rotation button."))
                end
            end)
        end
    end
    -- Keeps an open editor current after a level up or a talent change.
    local editorPending
    local function refreshEditor()
        editorPending = false
        if not (panel and panel:IsShown() and draft) or InCombatLockdown() then return end
        spells = NRF.GetRotationSpells()
        local record = editing and records()[editing]
        upcoming = upcomingSpells(spells, record and record.preset)
        extras = extraSpells(spells)
        -- Follow an updated default sequence, but never drop changes made in the open draft.
        if record and record.steps ~= loadedSteps and loadedSteps and #draft == #loadedSteps then
            local untouched = true
            for i, step in ipairs(loadedSteps) do untouched = untouched and draft[i] == step end
            if untouched then
                draft, loadedSteps = {}, record.steps
                for i, step in ipairs(record.steps) do draft[i] = step end
            end
        end
        draw()
    end
    local function scheduleEditorRefresh()
        if editorPending or not C_Timer or not (panel and panel:IsShown() and draft) then return end
        editorPending = true
        -- The default sequences update two seconds after these events.
        C_Timer.After(2.5, refreshEditor)
    end
    local editorEvents = {SPELLS_CHANGED = true, PLAYER_LEVEL_UP = true, PLAYER_TALENT_UPDATE = true,
        CHARACTER_POINTS_CHANGED = true, TRAIT_CONFIG_UPDATED = true}
    local events=CreateFrame("Frame")
    for event in pairs(editorEvents) do pcall(events.RegisterEvent, events, event) end
    -- Switching specialization switches to that spec's shared list.
    local function checkSpec(final)
        if Store.TalentChangePending() then return end
        local key=currentSpec()
        local changed=key~=Store.SpecKey()
        if changed then Store.SetSpecKey(key) end
        local wasReady=Store.Migrated()
        migrateLegacy(final)
        if not changed and wasReady==Store.Migrated() then
            retryKeypadDamage()
            return
        end
        draft,editing,leftPage=nil,nil,0
        if InCombatLockdown() then pendingRestore=true
        else restoreSequences() end
        if panel and panel:IsShown() and not InCombatLockdown() then draw() end
        if NRF.RefreshRotationPresets then NRF.RefreshRotationPresets() end
    end
    if C_Timer then C_Timer.After(8, function() checkSpec(true) end) end
    for _, event in ipairs({
        "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED",
        "TRAIT_TREE_CURRENCY_INFO_UPDATED", "PLAYER_TALENT_UPDATE",
    }) do
        pcall(events.RegisterEvent, events, event)
    end
    for _, event in ipairs({
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_ENTERING_WORLD",
        "UPDATE_MACROS", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED",
    }) do
        events:RegisterEvent(event)
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent",function(_,event,unit)
        if event == "PLAYER_SPECIALIZATION_CHANGED" and (not Bars.Public(unit) or (unit and unit ~= "player")) then return end
        if editorEvents[event] then scheduleEditorRefresh() end
        if event=="SPELLS_CHANGED" or (event=="PLAYER_REGEN_ENABLED" and not pendingRestore) then
            retryKeypadDamage()
        end
        if event=="UPDATE_MACROS" or event=="PLAYER_ENTERING_WORLD" then
            if InCombatLockdown() then pendingRestore=true else restoreSequences() end
        end
        if event=="PLAYER_SPECIALIZATION_CHANGED" or event=="ACTIVE_TALENT_GROUP_CHANGED"
            or event=="ACTIVE_COMBAT_CONFIG_CHANGED" or event=="TRAIT_CONFIG_UPDATED" or event=="TRAIT_TREE_CURRENCY_INFO_UPDATED"
            or event=="PLAYER_TALENT_UPDATE" or event=="CHARACTER_POINTS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
            checkSpec(event=="PLAYER_ENTERING_WORLD")
        end
        if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then queueIconRefresh() end
        if event=="PLAYER_REGEN_DISABLED" then
            if panel then panel:Hide() end
        elseif event=="ADDON_LOADED" or event=="PLAYER_REGEN_ENABLED" then
            if pendingRestore and not InCombatLockdown() then
                installRotationErrorFilter()
                restoreSequences()
                pendingRestore=false
            end
            attachBooks()
        else
            queueIconRefresh()
        end
    end)
end
end)
