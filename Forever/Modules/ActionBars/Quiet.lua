-- PlaceAction, PickupAction and the macro functions fire their events at once, inside our own call. Blizzard's buttons then
-- update under our name and keep values from it. The next change of such a slot in combat, a macro icon or the number of an
-- item, runs into UpdateShownButtons and every SetShown of that bar is blocked (zentrale #52).
-- So the native buttons do not listen while we write. Blizzard's secure handler then refreshes exactly the changed buttons.
local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B = NRF.Bars
local names = {MainActionBar="ActionButton", MultiBarBottomLeft="MultiBarBottomLeftButton",
    MultiBarBottomRight="MultiBarBottomRightButton", MultiBarRight="MultiBarRightButton", MultiBarLeft="MultiBarLeftButton",
    MultiBar5="MultiBar5Button", MultiBar6="MultiBar6Button", MultiBar7="MultiBar7Button"}
local header, watcher, changed
local depth = 0

local function force() return C_ActionBar and C_ActionBar.ForceUpdateAction end
local function usable()
    if depth > 0 or InCombatLockdown() or not B.Table(ActionBarButtonEventsFrame) or type(SecureHandlerExecute) ~= "function"
        or type(SecureHandlerSetFrameRef) ~= "function" or type(force()) ~= "function" then return false end
    -- The gamepad bars share these events and have buttons of their own.
    local pad = InputUtil and InputUtil.IsGamepadUIEnabled
    return not pad or B.Call(pad) == false
end

local function each(action)
    for bar, prefix in pairs(names) do
        for i=1,12 do
            local button = _G[prefix..i]
            if B.Table(button) and B.Number(button.action) and (changed[0] or changed[button.action]) then action(button, bar) end
        end
    end
end

local REFRESH = [[
    for i=1,... do
        local button = self:GetFrameRef("slot"..i)
        if button and button:IsShown() then button:Hide() button:Show() end
    end
]]
local function stale(button)
    local texture = (C_ActionBar.GetActionTexture or GetActionTexture)(button.action)
    local icon = button.icon
    if not B.Public(texture) or not B.Table(icon) then return false end
    if texture and not button:IsShown() then return true end
    return icon:IsShown() ~= (texture ~= nil) or texture ~= nil and icon:GetTexture() ~= texture
end

local function refresh()
    local n = 0
    each(function(button)
        n = n+1
        SecureHandlerSetFrameRef(header, "slot"..n, button)
    end)
    if n > 0 then pcall(SecureHandlerExecute, header, (REFRESH:gsub("%.%.%.", n))) end
    -- A wrong picture is worse: what did not follow gets the ordinary update.
    local late = {}
    each(function(button)
        local ok, old = pcall(stale, button)
        if not ok or old then late[button.action] = true end
    end)
    for slot in pairs(late) do pcall(force(), slot) end
end

-- Like pcall. Nested calls belong to the outer one.
function B.Quiet(fn, ...)
    if not usable() then return pcall(fn, ...) end
    if not header then
        header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
        watcher = CreateFrame("Frame")
        watcher:SetScript("OnEvent", function(_, _, slot) if B.Number(slot) then changed[slot] = true end end)
    end
    local muted = {}
    local function mute(frame, event)
        if B.Table(frame) and frame:IsEventRegistered(event) then
            frame:UnregisterEvent(event)
            muted[#muted+1] = {frame, event}
        end
    end
    depth, changed = 1, {}
    watcher:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    mute(ActionBarButtonEventsFrame, "ACTIONBAR_SLOT_CHANGED")
    for bar in pairs(names) do
        mute(_G[bar], "ACTIONBAR_SHOWGRID")
        mute(_G[bar], "ACTIONBAR_HIDEGRID")
    end
    return (function(...)
        for _, entry in ipairs(muted) do entry[1]:RegisterEvent(entry[2]) end
        watcher:UnregisterEvent("ACTIONBAR_SLOT_CHANGED")
        if next(changed) and not InCombatLockdown() then pcall(refresh) end
        depth = 0
        return ...
    end)(pcall(fn, ...))
end

local function finish(ok, ...)
    if not ok then error((...), 0) end
    return ...
end
local function wrap(owner, list)
    for name in list:gmatch("%S+") do
        local fn = owner and owner[name]
        if type(fn) == "function" then owner[name] = function(...) return finish(B.Quiet(fn, ...)) end end
    end
end
wrap(B.Keypad, "Automatic Confirm Undo Follow SwitchSpec")
wrap(B, "Place Confirm ConfirmClass ConfirmClassBatch ApplyDPSPlacement SetAutomatic SetClassAutomatic Undo")
wrap(B.Tartarus, "CreateHeal")
wrap(NRF.MacroTools, "Create Confirm")
end)
