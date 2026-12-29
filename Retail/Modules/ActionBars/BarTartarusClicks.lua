local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local T = B.Tartarus

-- A command can have more than two bindings, including gamepad keys.
local function hasKeys(ok, ...)
    if not ok then return "unreadable" end
    for i=1,select("#", ...) do
        local key = select(i, ...)
        if not B.Public(key) then return "unreadable" end
        if key ~= nil then return "bound" end
    end
end

local function binding(command, expected, ok, actual, category, first, ...)
    if not ok or not B.Text(actual) or actual ~= command or not B.Public(category) then return "unreadable" end
    if not B.Public(first) then return "unreadable" end
    if first ~= expected then return expected and "ambiguous" or "bound" end
    return hasKeys(true, ...)
end

local function checkBinding(command, expected)
    local index = B.Call(C_KeyBindings and C_KeyBindings.GetBindingIndex, command)
    if not B.Number(index) or index < 1 or index % 1 ~= 0 then return "unreadable" end
    return binding(command, expected, pcall(GetBinding, index, true))
end

local mouseButtons = {"", ":LeftButton", ":RightButton", ":MiddleButton", ":Button4", ":Button5", ":Keybind"}
local function unbound(link, name)
    local reason = checkBinding(link.command) or hasKeys(pcall(GetBindingKey, link.command))
    if reason then return reason end
    for _, suffix in ipairs(mouseButtons) do
        reason = hasKeys(pcall(GetBindingKey, "CLICK "..name..suffix))
        if reason then return reason end
    end
end

local function editing()
    if QuickKeybindFrame and B.Call(QuickKeybindFrame.IsShown, QuickKeybindFrame) ~= false then return true end
    local frame = EditModeManagerFrame
    if not frame then return false end
    -- Blizzard only sets editModeActive to false on the first exit.
    local ok, active = pcall(frame.IsEditModeActive, frame)
    return not ok or not B.Public(active) or active or B.Call(frame.IsShown, frame) ~= false
end

local offsets = {MainActionBar=0,MultiBarBottomLeft=60,MultiBarBottomRight=48,
    MultiBarRight=24,MultiBarLeft=36,MultiBar5=144,MultiBar6=156,MultiBar7=168}
local function identity(bar, button, i, name, command)
    local offset = offsets[B.Call(bar.GetName,bar)]
    if not offset or not B.Number(button.action) or button.action~=offset+i then return "invalidSlot" end
    if not B.Public(button.bar) or button.bar ~= bar or not B.Number(button.index) or button.index ~= i
        or B.Call(button.GetName, button) ~= name or B.Call(button.GetID, button) ~= i
        or not B.Text(button.bindingAction) or button.bindingAction ~= command then return "mismatch" end
    local ok, hidden = pcall(button.GetAttribute, button, "statehidden")
    if not ok or not B.Public(hidden) or hidden then return "hidden" end
    local slot = button.action
    if not B.ValidSlot(slot) or B.Call(button.CalculateAction, button) ~= slot
        or B.Call(button.CalculateAction, button, "LeftButton") ~= slot then return "invalidSlot" end
    if button.IsMouseClickEnabled and B.Call(button.IsMouseClickEnabled, button) ~= true then return "hidden" end
end

-- F and G locate the player's row. The displayed number is a position, never an action ID.
local function otherClick(name)
    for _, suffix in ipairs(mouseButtons) do
        local reason=hasKeys(pcall(GetBindingKey,"CLICK "..name..suffix))
        if reason then return reason end
    end
end

-- Automatic detection must account for every binding, including gamepad.
-- Reuse the existing Click Bar validation without changing its behavior.
function T.UniqueKey(key,link)
    if not link or not B.Text(link.command) then return false end
    local i=link.command:match("BUTTON(%d+)$")
    if not i or not link.bar then return false end
    if T.Keyless(key) == link.command then return not unbound(link, link.bar..i) end
    return not checkBinding(link.command,key) and not otherClick(link.bar..i)
end

function T.InspectButton(row,index,slot)
    local name,command=T.ButtonIdentity(row,index)
    local button=_G[name]
    local rect,visibility=T.Visible(button)
    if not rect and (not button or visibility=="faded" or visibility=="hidden") then return end
    local cell={slot=slot,command=command}
    local reason=not rect and (visibility or "unreadable")
    if not reason and (editing() or not B.Table(button.bar) or not B.ValidSlot(slot)
        or not B.Number(button.action) or button.action~=slot) then reason="mismatch" end
    if not reason then reason=identity(button.bar,button,index,name,command) end
    local first=B.Call(GetBindingKey,command)
    if B.Text(first) then
        cell.key=first
        reason=reason or checkBinding(command,first) or otherClick(name)
        if B.Call(GetBindingAction,first,false)~=command or B.Call(GetBindingAction,first,true)~=command then
            reason="redirected"
        end
    else
        local uncertain=unbound(cell,name)
        reason=reason or uncertain
        cell.unbound=not uncertain
    end
    cell.reason=reason or nil
    return cell
end

-- A managed launcher can redirect the F key while the physical multibar slot is
-- still verifiable. Do not repair or accept the route: only locate its row for
-- unrelated, unbound click positions.
local function physicalAnchor(key)
    local link, rect, reason, stage = T.Find(key)
    if link or reason ~= "noPreset" or key ~= "F" then return link,rect,reason,stage end
    local command = B.Call(GetBindingAction,key,false)
    local active = B.Call(GetBindingAction,key,true)
    local launcher = B.Text(active) and active:match("^CLICK NRFSequence(NRFRot%d+):LeftButton$")
    if not B.Text(command) or not launcher then return nil,nil,reason,stage end
    for bar=2,8 do
        for position=1,12 do
            local name, expected = T.ButtonIdentity(bar,position)
            if command==expected then
                local button=_G[name]
                local area = T.Visible(button)
                if not area or not B.Table(button.bar) or identity(button.bar,button,position,name,command)
                    or B.Call(C_ActionBar and C_ActionBar.GetActionText or GetActionText,button.action)~=launcher
                    or otherClick(name) then return nil,nil,reason,stage end
                local live=B.Read(button.action)
                if not live or live.kind~="macro" then return nil,nil,reason,stage end
                return {slot=button.action,command=command,bar=name:match("^(.-)%d+$")},area
            end
        end
    end
    return nil,nil,reason,stage
end

function T.ClickRow()
    local api = C_ActionBar
    if B.Blocked() then return {}, "blocked" end
    if editing() then return {}, "editingBar" end
    if not api or type(api.GetActionBarPage) ~= "function"
        or type(api.HasVehicleActionBar) ~= "function" or type(api.HasOverrideActionBar) ~= "function"
        or type(api.HasBonusActionBar) ~= "function" or type(api.HasTempShapeshiftActionBar) ~= "function"
        or B.Call(api.HasExtraActionBar) ~= false or B.Call(api.IsPossessBarVisible) ~= false then
        return {}, "blocked"
    end
    local f, first, why, fStage = physicalAnchor("F")
    if not f then return {}, why, "F", fStage end
    local g, second, cause, gStage = T.Find("G")
    if not g then return {}, cause, "G", gStage end
    local bindingError = T.Keyless("F") ~= f.command and checkBinding(f.command, "F")
        or T.Keyless("G") ~= g.command and checkBinding(g.command, "G")
    if bindingError then return {}, bindingError == "bound" and "ambiguous" or bindingError end
    if f.bar ~= g.bar or f.slot == g.slot or first.x+first.w > second.x+1
        or math.abs(first.y-second.y) >= first.h/2 then return {}, "position" end
    local prefix = f.command:match("^(.-BUTTON)%d+$")
    local barName = f.bar == "ActionButton" and "MainActionBar" or f.bar:match("^(.-)Button$")
    local bar = _G[barName]
    if not B.Table(bar) or B.Call(bar.IsForbidden, bar) ~= false or B.Call(bar.GetName, bar) ~= barName
        or not B.Table(bar.actionButtons)
        or not B.Number(bar.numButtonsShowable) or bar.numButtonsShowable < 2 or bar.numButtonsShowable > 12
        or bar.numButtonsShowable % 1 ~= 0 then return {}, "unreadable" end
    local scale = B.Call(UIParent.GetEffectiveScale, UIParent)
    local width, height = B.Call(UIParent.GetWidth, UIParent), B.Call(UIParent.GetHeight, UIParent)
    if not B.Number(scale) or scale <= 0 or not B.Number(width) or not B.Number(height) then return {}, "geometry" end
    local row, seen = {}, {}
    local running = B.keypadRun ~= nil
    local shown = running and B.Call(bar.IsShown, bar) == true
    for i=1,bar.numButtonsShowable do
        local button, name = bar.actionButtons[i], f.bar..i
        if not B.Table(button) or not B.Public(_G[name]) or button ~= _G[name] then return {}, "mismatch" end
        local rect, reason = T.Visible(button, running, shown)
        if not rect and reason ~= "hidden" and reason ~= "faded" then return {}, reason end
        if rect and rect.y < first.y+first.h-1 and first.y < rect.y+rect.h-1 then
            if math.abs(rect.y-first.y) > 1 or math.abs(rect.h-first.h) > 1 then return {}, "geometry" end
            local command = prefix..i
            local problem = identity(bar, button, i, name, command)
            if problem then return {}, problem end
            if rect.x < 0 or rect.y < 0 or rect.x+rect.w > width*scale+1 or rect.y+rect.h > height*scale+1 then
                return {}, "geometry"
            end
            local slot = button.action
            if seen[slot] then return {}, "duplicate" end
            seen[slot] = true
            row[#row+1] = {rect=rect, name=name, link={slot=slot, command=command, bar=f.bar,
                first=f.command, second=g.command, firstSlot=f.slot, secondSlot=g.slot}}
        end
    end
    table.sort(row, function(a,b) return a.rect.x < b.rect.x end)
    if not row[2] or row[1].link.command ~= f.command or row[2].link.command ~= g.command
        or row[1].link.slot ~= f.slot or row[2].link.slot ~= g.slot then return {}, "position" end
    local result = {}
    for i=3,#row do
        local previous, item = row[i-1].rect, row[i]
        if previous.x+previous.w > item.rect.x+1 then return {}, "geometry" end
        result[T.clickKeys[i-2]] = item
    end
    return result
end

function T.FindClick(key, clicks)
    local cause
    if not clicks then clicks, cause = T.ClickRow() end
    local item = clicks[key]
    if not item then return nil, nil, cause or clicks.reason or "hidden" end
    local reason = unbound(item.link, item.name)
    if reason then return nil, item.rect, reason end
    local links = B.Layout().links
    for other, link in pairs(links) do
        if other == key then
            if not NRF.MacroTools.Equal(link, item.link) then return nil, item.rect, "changedSlot" end
        elseif B.Table(link) and link.slot == item.link.slot then return nil, item.rect, "duplicate" end
    end
    return item.link, item.rect
end

function T.LinkedClicks()
    local links = B.Layout().links
    for _, key in ipairs(T.clickKeys) do
        if links[key] then
            local clicks, reason = T.ClickRow()
            clicks.reason = reason
            return clicks
        end
    end
end

-- A manual edit also revokes a linked Extra before its first automatic grant.
function T.CheckNewClicks(slot)
    local state, links = B.state, B.Layout().links
    local changed
    for _, key in ipairs(T.clickKeys) do
        local link = links[key]
        local id = B.Table(link) and link.slot
        if id and (not slot or slot == 0 or slot == id) and B.ValidSlot(id)
            and not state.managed[id] and not state.protected[id] then
            local live = B.Read(id)
            if not live or live.kind ~= "empty" then
                state.protected[id], changed = "changed", true
            end
        end
    end
    return changed
end
end)
