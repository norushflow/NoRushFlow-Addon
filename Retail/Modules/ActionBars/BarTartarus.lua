local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local T = {
    rows = {
        {"SHIFT-1","SHIFT-2","SHIFT-3","SHIFT-6","SHIFT-7","SHIFT-Q","SHIFT-E"},
        {"1","2","3","6","7","Q","E"},
        {"F","G"},
    },
    options = {
        role={"auto","tank","other"}, ["SHIFT-1"]={"free","core","cd","def","extra"},
        ["SHIFT-2"]={"free","core","cd","def","extra"},
    },
}
B.Tartarus = T
local row = {}
for i, keys in ipairs(T.rows) do for _, key in ipairs(keys) do row[key] = i end end
T.clickKeys, T.clickIndex = {}, {}
for i=3,12 do
    local key = "click"..i
    T.clickKeys[i-2], T.clickIndex[key], row[key] = key, i, 3
end

function B.Layout()
    if B.state.profile == "tartarus" then return B.state.tartarus end
    return B.state
end

-- The assistant knows only the keypad (28.12.2026, zentrale #80). This changes no bar and no key.
function T.Select()
    local state = B.state
    if not state.enabled then return end
    if not B.Table(state.tartarus) then state.tartarus = {} end
    if not B.Table(state.tartarus.links) then state.tartarus.links = {} end
    state.profile = "tartarus"
    B.ResetPreview()
end

function T.Cycle(option)
    if B.state.profile ~= "tartarus" or not B.state.enabled or B.Blocked() then return end
    local config, values = B.Layout(), T.options[option]
    if values then
        local current = config[option] or values[1]
        for i, value in ipairs(values) do
            if value == current then
                local nextValue = values[i % #values+1]
                if nextValue == "extra" and not B.ClassVariants() then nextValue = "free" end
                config[option] = nextValue
                break
            end
        end
    elseif option == "macro" or option == "click" then
        config[option] = not config[option]
    else return end
    B.ResetPreview()
end

function T.Role(view)
    local selected = (view or B.Layout()).role
    if selected == "tank" or selected == "other" then return selected end
    local role
    if Project.client == "Retail" then
        local api = C_SpecializationInfo
        local index = B.Call(api and api.GetSpecialization or GetSpecialization)
        if B.Number(index) and index > 0 then
            role = select(5, B.Call(api and api.GetSpecializationInfo or GetSpecializationInfo, index))
        end
    else
        role = B.Call(UnitGroupRolesAssigned, "player")
    end
    if role == "TANK" then return "tank" end
    if role == "DAMAGER" or role == "HEALER" then return "other" end
    return "unknown"
end

-- The binding names a button, never a page or slot. Read the visible button's current action.
local prefixes = {
    ACTIONBUTTON="ActionButton", MULTIACTIONBAR1BUTTON="MultiBarBottomLeftButton",
    MULTIACTIONBAR2BUTTON="MultiBarBottomRightButton", MULTIACTIONBAR3BUTTON="MultiBarRightButton",
    MULTIACTIONBAR4BUTTON="MultiBarLeftButton", MULTIACTIONBAR5BUTTON="MultiBar5Button",
    MULTIACTIONBAR6BUTTON="MultiBar6Button", MULTIACTIONBAR7BUTTON="MultiBar7Button",
}
-- lenient: Blizzard hides empty buttons and the quiet mode fades whole bars. Both still hold their slot.
function T.Visible(button, allowFaded, lenient)
    if not B.Table(button) or B.Call(button.IsForbidden, button) ~= false then return nil, "unreadable" end
    local visible = B.Call(button.IsVisible, button)
    if visible ~= true and not (lenient and visible == false) then
        return nil, visible == false and "hidden" or "unreadable"
    end
    local alpha = B.Call(button.GetEffectiveAlpha, button)
    if not B.Number(alpha) then return nil, "unreadable" end
    if alpha < 0 or alpha == 0 and not allowFaded then return nil, "faded" end
    local scale = B.Call(button.GetEffectiveScale, button)
    local x,y,w,h = B.Call(button.GetRect, button)
    if B.Number(scale) and scale > 0 and B.Number(x) and B.Number(y)
        and B.Number(w) and w > 0 and B.Number(h) and h > 0 then
        return {x=x*scale, y=y*scale, w=w*scale, h=h*scale}
    end
    return nil, "geometry"
end

-- Named command and physical button. The slot still needs validation.
function T.ButtonIdentity(row,index)
    local prefix = row==1 and "ACTIONBUTTON" or "MULTIACTIONBAR"..(row-1).."BUTTON"
    return prefixes[prefix]..index,prefix..index
end

-- The assistant's own sequence on F or G is a saved record, not a legacy preset key.
local function savedRoute(name, runner)
    local index, scope = B.MacroLookup(name, true)
    if not index or scope ~= "character" then return end
    local actual, _, body = B.Call(GetMacroInfo, index)
    if actual ~= name or B.RouteBody(body) ~= B.RouteBody(runner.rotationBody) then return end
    local found
    for _, record in ipairs(NRF.ReadDPSSequences and NRF.ReadDPSSequences() or {}) do
        if B.Table(record) and record.key == name and B.RouteBody(record.body) == B.RouteBody(runner.rotationBody) then
            if found then return end
            found = record
        end
    end
    if found then return {kind="macro", id=index, name=name}, found end
end

-- bindBlockKeys routes a placed block directly to its secure button. Check both ends
-- before using that button's position as the start of the row.
local function blockRoute(key, active, button, slot)
    if not B.Text(active) then return "unreadable", "ACTIVE" end
    local name = active:match("^CLICK NRFSequence(NRFRot%d+):LeftButton$")
    if not name then return "redirected", "ROUTE" end
    local preset = key == "F" and "damage" or "heal"
    local keys = NRF.char.presetKeys
    local target = NRF.RotationCompiler.ButtonName(name)
    local runner = _G[target]
    local legacy = not NRF.char.rotationPresetsOff and B.Table(keys) and keys[preset] == name
    local launcher, record, reason, stage
    if not legacy then
        if B.Table(runner) and B.Text(runner.rotationBody) then launcher, record = savedRoute(name, runner) end
        if not launcher then
            if NRF.char.rotationPresetsOff or not B.Table(keys) or not B.Text(keys[preset]) then return "noPreset", "KEY" end
            return "redirected", "KEY"
        end
    end
    if not B.Table(runner) or (runner.IsForbidden and B.Call(runner.IsForbidden, runner) ~= false)
        or not B.Public(runner.usesBlocks) or runner.usesBlocks ~= true or not B.Text(runner.rotationBody) then
        return "redirected", "RUNNER"
    end
    if legacy then
        launcher, record, reason, stage = B.Rotation(nil, nil, preset, runner.rotationBody)
        if not launcher then return reason, stage end
    end
    local line = "\n/click "..target
    local saved = B.RouteBody(record.body)
    if saved ~= runner.rotationBody or saved:sub(-#line) ~= line then
        return "macroDiff", "RUNNER"
    end
    local first = B.Table(record.steps) and record.steps[1]
    if not B.Table(first) or not B.Text(first.macro) or B.Call(runner.GetAttribute, runner, "block1") ~= first.macro then
        return "mismatch", "BLOCK"
    end
    if not B.Public(button._state_action) or (B.Number(button._state_action) and button._state_action ~= slot) then
        return "mismatch", "STATE"
    end
    local live, failure = B.Read(slot, launcher.id)
    if not live then return "unreadable", failure or "SLOT" end
    if live.kind ~= "macro" then return "mismatch", "TYPE" end
    if not B.Same(live, launcher) then return "mismatch", "INDEX" end
    if B.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText, slot) ~= name then
        return "mismatch", "LABEL"
    end
    return nil, stage, record.steps
end

-- A fresh account has no keys on bar 3. F and G then get their fixed places there, so the sequence is visible.
-- Only while no key at all belongs to that button. The missing key is named, never set.
function T.Keyless(key)
    local index = key == "F" and 1 or key == "G" and 2
    if not index then return end
    local bound = B.Call(GetBindingAction, key, false)
    if B.Text(bound) and prefixes[bound:match("^([A-Z%d]+BUTTON)%d+$") or ""] then return end
    local command = "MULTIACTIONBAR2BUTTON"..index
    local ok, first = pcall(GetBindingKey, command)
    if ok and first == nil then return command end
end

-- The keypad only fills bars 1 to 3. A key the player has bound to another bar, above all to bar 4, is named and left alone.
function T.Row(slot)
    return B.Number(slot) and (slot >= 1 and slot <= 12 or slot >= 49 and slot <= 72)
end

function T.Find(key, clicks, proposed)
    if not row[key] or B.Blocked() then return nil, nil, "blocked" end
    if T.clickIndex[key] then return T.FindClick(key, clicks) end
    local command = B.Call(GetBindingAction, key, false)
    local keyless = T.Keyless(key)
    if keyless then
        local links = proposed or B.Layout().links
        links = B.Table(links) and links[key]
        if B.keypadRun ~= nil or B.Table(links) and links.command == keyless then command = keyless
        else keyless = nil end
    end
    if not B.Text(command) then return nil, nil, "binding" end
    local kind, number = command:match("^([A-Z%d]+BUTTON)(%d+)$")
    local prefix = prefixes[kind]
    if not prefix or tonumber(number) < 1 or tonumber(number) > 12 then return nil, nil, "binding" end
    local first, second = B.Call(GetBindingKey, command)
    if not keyless and first ~= key or B.Text(second) then return nil, nil, "ambiguous" end
    local name = prefix .. number
    local button = _G[name]
    -- The keypad finds a key again by its confirmed link, whether its bar is on screen or not.
    -- An empty button of a bar that is on screen counts for the first link too.
    local running = B.keypadRun ~= nil
    local saved = running and (proposed or B.Layout().links)
    saved = B.Table(saved) and saved[key]
    saved = B.Table(saved) and saved.command == command and saved.bar == prefix
    local shown = saved or running and B.Table(button) and B.Table(button.bar)
        and B.Call(button.bar.IsShown, button.bar) == true
    local rect, reason = T.Visible(button, running, shown)
    if not rect then return nil, nil, keyless and "binding" or reason end
    if not B.Text(button.bindingAction) or button.bindingAction ~= command then return nil, nil, "mismatch" end
    local slot = button.action
    if not B.ValidSlot(slot) then return nil, nil, "invalidSlot" end
    if running and not T.Row(slot) then return nil, nil, "otherBar" end
    if button.CalculateAction and B.Call(button.CalculateAction, button) ~= slot then return nil, nil, "mismatch" end
    local active = B.Call(GetBindingAction, key, true)
    local stage, steps
    if active ~= command and not keyless then
        if row[key] ~= 3 then return nil, nil, "redirected" end
        reason, stage, steps = blockRoute(key, active, button, slot)
        if reason then return nil, nil, reason, stage end
    end
    if row[key] == 3 and not saved then
        local left = 0
        for i=1,12 do
            local other = T.Visible(_G[prefix..i], running, shown)
            if other and math.abs(other.y-rect.y) < rect.h/2 and other.x < rect.x then left = left+1 end
        end
        if left ~= (key == "F" and 0 or 1) then return nil, nil, "position" end
    end
    -- Hover, calibration and preview must agree about an existing link.
    local links = proposed or B.Layout().links
    if not B.Table(links) then return nil, nil, "unconfirmed" end
    local link = links[key]
    if link and (not B.Table(link) or link.slot ~= slot or link.command ~= command or link.bar ~= prefix) then
        return nil, nil, "changedSlot"
    end
    for other, value in pairs(links) do
        if other ~= key and B.Table(value) then
            if slot == value.slot then return nil, nil, "duplicate" end
            if not T.clickIndex[other] and (row[key] == row[other]) ~= (prefix == value.bar) then
                return nil, nil, "rowConflict"
            end
        end
    end
    return {slot=slot, command=command, bar=prefix}, rect, nil, stage, steps
end

function T.Resolve(key, clicks, proposed)
    local links = proposed or B.Layout().links
    if not B.Table(links) or not links[key] then return nil, "unconfirmed" end
    local link, _, reason, _, steps = T.Find(key, clicks, proposed)
    return link and link.slot, reason, steps
end

function T.Reserved(slot, key, automatic)
    local category, owned = B.state.slots[slot], B.state.managed[slot]
    -- Undo can leave an empty slot registered to the other profile. Only an explicit link can reuse it.
    return category == "keep" or category == "lock"
        or (owned and owned.key ~= key and (automatic or owned.kind ~= "empty"))
end

function T.CanUnlinkClick(key)
    local link = B.Layout().links[key]
    if not B.Table(link) or not B.ValidSlot(link.slot) or B.state.protected[link.slot]
        or T.Reserved(link.slot, key, true) then return false end
    local live, owned = B.Read(link.slot), B.state.managed[link.slot]
    return live and live.kind == "empty" and (not owned or owned.kind == "empty")
end

function T.Calibrate(key, right, displayed)
    local state = B.state
    if not row[key] or not state.enabled or state.profile ~= "tartarus" or B.Blocked() then return end
    local links = B.Layout().links
    local link, _, reason = T.Find(key)
    if T.clickIndex[key] then
        if not B.CursorFree() then return B.ResetPreview("blocked") end
        if displayed and not NRF.MacroTools.Equal(displayed, link) then return B.ResetPreview("changedSlot") end
        if links[key] and not right then
            if not link and reason ~= "changedSlot" then return B.ResetPreview(reason) end
            if not T.CanUnlinkClick(key) then return B.ResetPreview("protected") end
            state.managed[links[key].slot] = nil
        else
            if not link then return B.ResetPreview(reason) end
            local live = B.Read(link.slot)
            if not live or live.kind ~= "empty" then return B.ResetPreview(live and "occupied" or "unreadable") end
            if T.Reserved(link.slot, key, true) or (state.protected[link.slot] and not right) then
                return B.ResetPreview("protected")
            end
        end
    end
    if links[key] and not right then
        links[key] = nil
    else
        if not link then return B.ResetPreview(reason) end
        local slot = link.slot
        if T.Reserved(slot, key) then return B.ResetPreview("protected") end
        if right then
            if not links[key] then return B.ResetPreview("unconfirmed") end
            if state.protected[slot] then
                local live = B.Read(slot)
                if not live or live.kind ~= "empty" then return B.ResetPreview("occupied") end
                state.protected[slot] = nil
            else
                state.managed[slot], state.protected[slot] = nil, true
            end
        else
            links[key] = link
            local verified, failure = T.Resolve(key)
            if not verified then
                links[key] = nil
                return B.ResetPreview(failure)
            end
        end
    end
    B.ResetPreview()
end

local druidForms = {[7]=768,[9]=5487}
function T.KnowsForm(page, includeActive)
    if not druidForms[page] or NRF.RotationStore.Class() ~= "DRUID" then return false end
    local max = B.Call(GetNumShapeshiftForms)
    if not B.Number(max) or max < 1 or max > 20 then return false end
    local learned=false
    for i=1,max do
        local _, active, _, spell = B.Call(GetShapeshiftFormInfo, i)
        if not includeActive and active ~= false then return false end -- Plan and write only from base form.
        if spell == druidForms[page] then learned=true end
    end
    return learned
end

-- Moonkin Form shows page 10, slots 109 to 120 (GetBonusBarOffset 4). Its keys have no plan of their own, the grid mirrors the normal
-- page there (zentrale #80). The client has to agree: with another page seen in the form nothing is placed, and the number stays
-- in our data for the next report.
local moonForms = {[24858]=true, [197625]=true}
local function moonForm()
    if NRF.RotationStore.Class() ~= "DRUID" then return end
    local known, active = false, false
    for i=1,B.Call(GetNumShapeshiftForms) or 0 do
        local _, on, _, spell = B.Call(GetShapeshiftFormInfo, i)
        if moonForms[spell] then known, active = true, on == true end
    end
    return known, active
end
function T.MoonPage()
    local seen = B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad.moonPage
    if not moonForm() or seen and seen ~= 10
        or B.Call(C_ActionBar and C_ActionBar.GetBonusBarIndexForSlot, 109) ~= 10 then return end
    return 10
end
function T.ObserveMoon()
    local _, active = moonForm()
    local page = active and B.Call(C_ActionBar and C_ActionBar.HasBonusActionBar) == true and B.Call(C_ActionBar.GetBonusBarIndex)
    if B.Number(page) and page > 0 and B.Table(B.state.keypad) then B.state.keypad.moonPage = page end
end

-- Stealth and Shadow Dance show page 7, slots 73 to 84 (GetBonusBarOffset 1). Planned from version 4 of the matrix on, with the
-- player's click. As with Moonkin Form the client has to agree.
function T.StealthPage()
    if NRF.RotationStore.Class() ~= "ROGUE" or T.GridVersion() < 4 then return end
    local seen = B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad.stealthPage
    if seen and seen ~= 7 or B.Call(C_ActionBar and C_ActionBar.GetBonusBarIndexForSlot, 73) ~= 7 then return end
    local learned = B.Spellbook()
    return (learned(1784, "grid", true) or learned(115191, "grid", true)) and 7 or nil
end
local observeMoon = T.ObserveMoon
function T.ObserveMoon()
    observeMoon()
    if NRF.RotationStore.Class() ~= "ROGUE" or B.Call(IsStealthed) ~= true
        or B.Call(C_ActionBar and C_ActionBar.HasBonusActionBar) ~= true then return end
    local page = B.Call(C_ActionBar.GetBonusBarIndex)
    if B.Number(page) and page > 0 and B.Table(B.state.keypad) then B.state.keypad.stealthPage = page end
end

function T.FormSlot(key, page, inspect)
    if B.Blocked() or not T.KnowsForm(page) or B.state.profile ~= "tartarus"
        or not B.state.enabled or B.Configure and B.Configure.busy
        or NRF.RotationStore.TalentChangePending()
        or B.Call(C_ActionBar and C_ActionBar.HasExtraActionBar) ~= false
        or B.Call(C_ActionBar and C_ActionBar.IsPossessBarVisible) ~= false then return end
    local links = B.Layout().links
    local link = B.Table(links) and links[key]
    if not B.Table(link) or link.bar ~= "ActionButton" or not B.Text(link.command)
        or T.Resolve(key) ~= link.slot or not T.UniqueKey(key,link) then return end
    local index = tonumber(link.command:match("^ACTIONBUTTON(%d+)$"))
    if not index or index ~= link.slot then return end
    local slot = (page-1)*12+index
    if not B.ValidFormSlot(slot,page) then return end
    if not inspect and (T.Reserved(slot,key,true) or B.state.protected[slot]) then return end
    return slot
end

-- Inspection may show a protected cell; it never broadens the planner's write permissions.
local function activeFormReadSlot(key,page)
    if B.inWorld==false or B.Call(InCombatLockdown)~=false or not T.KnowsForm(page,true)
        or B.state.profile~="tartarus" or not B.state.enabled then return end
    if C_PetBattles and C_PetBattles.IsInBattle and B.Call(C_PetBattles.IsInBattle)~=false then return end
    local api=C_ActionBar
    if not api or B.Call(api.HasBonusActionBar)~=true then return end
    for _,flag in ipairs({"HasExtraActionBar","HasVehicleActionBar","HasOverrideActionBar",
        "HasTempShapeshiftActionBar","HasPossessBar","IsPossessBarVisible"}) do
        local check=api[flag] or _G[flag]
        if check and B.Call(check)~=false then return end
    end
    local active
    for i=1,B.Call(GetNumShapeshiftForms) or 0 do
        local _,on,_,spell=B.Call(GetShapeshiftFormInfo,i)
        if on==true then
            if active then return end
            active=spell
        elseif on~=false then return end
    end
    if not active or not (active==druidForms[7] or active==druidForms[9]) then return end
    local link=B.Layout().links[key]
    if not B.Table(link) or link.bar~="ActionButton" or not B.Text(link.command)
        or not T.UniqueKey(key,link) or B.Call(GetBindingAction,key,false)~=link.command
        or B.Call(GetBindingAction,key,true)~=link.command then return end
    local index=tonumber(link.command:match("^ACTIONBUTTON(%d+)$"))
    if not index or index~=link.slot then return end
    local activePage=active==druidForms[9] and 9 or 7
    local button=_G["ActionButton"..index]
    local activeSlot=(activePage-1)*12+index
    local target=(page-1)*12+index
    if not T.Visible(button) or button.bindingAction~=link.command or button.action~=activeSlot
        or button.CalculateAction and B.Call(button.CalculateAction,button)~=activeSlot
        or not B.ValidFormSlot(activeSlot,activePage) or not B.ValidFormSlot(target,page) then return end
    return target
end

function T.FormCell(key, page)
    local baseSlot=T.FormSlot(key,page,true)
    local slot=baseSlot or activeFormReadSlot(key,page)
    if not slot then return nil, "unreadable" end
    local action = B.Read(slot,nil,page)
    if not action then return slot, "unreadable" end
    if T.Reserved(slot,key,true) then return slot, "protected", action end
    if action.kind ~= "empty" then
        return slot, B.state.protected[slot] and "protected" or "occupied", action
    end
    return slot, B.state.protected[slot] and "protected" or "empty", action, baseSlot~=nil
end

function T.ToggleFormProtection(key,page,displayedSlot,displayedStatus)
    local slot,status,live,canToggle=T.FormCell(key,page)
    if not slot or slot~=displayedSlot or status~=displayedStatus then return B.ResetPreview("changedSlot") end
    if not canToggle or not live or live.kind~="empty" then return B.ResetPreview(status) end
    B.state.managed[slot]=nil
    B.state.protected[slot]=status=="empty" and true or nil
    B.ResetPreview()
    return true
end

function T.Allowed(change, placing)
    local key, slot = change.key, change.slot
    if change.formPage then
        local act, previous = change.after, change.before
        if not B.Table(act) or not B.Table(previous) or not row[key] or row[key] == 3
            or T.FormSlot(key,change.formPage) ~= slot then return false end
        if act.kind == "empty" then
            local owned=B.state.managed[slot]
            return previous.kind == "spell" and previous.formPage == change.formPage
                and B.Table(owned) and owned.formPage==change.formPage and owned.key==key and B.Same(owned,previous)
        end
        if previous.kind ~= "empty" or act.kind ~= "spell" or act.formPage ~= change.formPage then return false end
        return T.FormCandidate and T.FormCandidate(change)
    end
    if not B.state.enabled or B.state.profile ~= "tartarus" or not row[key] or T.Resolve(key) ~= slot
        or T.Reserved(slot, key) or B.state.protected[slot] then return false end
    if B.Configure and B.Configure.busy and not B.Configure.ValidChange(change) then return false end
    if placing and key == "G" and change.after.kind == "macro" then
        if change.after.dpsRole=="area" or change.after.dpsRole=="heal" then return true end
        if Project.client=="Retail" and change.after.dpsRole=="caster" then
            return NRF.RotationStore.Class()=="DRUID" and NRF.RotationStore.Spec()==104
                and B.DPSPlacement and B.DPSPlacement.ConfirmedGuardianF(true)~=nil
        end
        local first = T.Resolve("F")
        return first and B.Same(B.Read(first), B.Rotation())
    end
    return true
end

end)
