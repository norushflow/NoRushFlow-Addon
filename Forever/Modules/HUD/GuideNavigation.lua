local _, Project = ...
Project.Register("Forever", "UI", function(_, UI, config)
-- Leave Zygor's controls and secure actions intact.
local tracker, tools

-- Combat events and the client's lockdown flag can change on different frames.
function UI.GuideLocked()
    return UI.guideSuspended or InCombatLockdown()
end

-- A closed viewer has no native item bar. Keep a single fixed item action
-- independent of the guide and quest frames, which move even in combat.
local hearth
local function cooldown()
    if not hearth or not hearth.active or InCombatLockdown() then return end
    local start, duration = C_Container.GetItemCooldown(6948)
    if UI.Public(start) and UI.Public(duration) then
        hearth.cooldown:SetCooldown(start or 0, duration or 0)
    end
end

local function makeHearth()
    local b = CreateFrame("Button", "NoRushFlowForeverHearth", UIParent, "SecureActionButtonTemplate")
    b:Hide()
    Project.GuideStyle.Icon(b)
    b:SetSize(36, 36)
    b:SetFrameStrata("MEDIUM")
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b:SetAttribute("type1", "item")
    b:SetAttribute("item1", "item:6948")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(.08, .92, .08, .92)
    icon:SetTexture(select(5, C_Item.GetItemInfoInstant(6948)) or 134414)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(icon)
    b:RegisterEvent("BAG_UPDATE_COOLDOWN")
    b:SetScript("OnEvent", cooldown)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:6948")
        GameTooltip:Show()
    end)
    local function leave()
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    b:SetScript("OnLeave", leave)
    b:SetScript("OnHide", leave)
    return b
end

function UI.PositionHearth(x, y, level)
    if InCombatLockdown() then return end
    if not x then
        if hearth and hearth.active then
            UnregisterStateDriver(hearth, "visibility")
            hearth:Hide()
            hearth.active = false
        end
        return
    end
    hearth = hearth or makeHearth()
    if hearth.x ~= x or hearth.y ~= y then
        hearth:ClearAllPoints()
        hearth:SetPoint("LEFT", UIParent, "TOPLEFT", x, y)
        hearth.x, hearth.y = x, y
    end
    if level and hearth:GetFrameLevel() ~= level then hearth:SetFrameLevel(level) end
    if not hearth.active then
        RegisterStateDriver(hearth, "visibility", "[combat] hide; show")
        hearth.active = true
    end
    cooldown()
end

local function usable(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    return UI.Public(forbidden) and not forbidden
end

local function conceal(old, wanted, restore)
    if old and old ~= wanted then
        if restore and usable(old) and not old:IsShown() then old:Show() end
        old = nil
    end
    if usable(wanted) and wanted:IsShown() then
        wanted:Hide()
        return wanted
    end
    return old
end

-- Blizzard may Show() the tracker again after combat lockdown begins.
-- A hidden parent also suppresses its hit areas. Only borrow the tracker from
-- UIParent or, in its default place, from Blizzard's right column, outside combat.
-- Leave custom tracker parents alone.
local gate, gated, home
local function guardTracker(native, active)
    if gated and (not active or native ~= gated) then
        if gated:GetParent() == gate then gated:SetParent(home) end
        gated = nil
    end
    if not active or not usable(native) or not native.GetParent then return end
    local parent = native:GetParent()
    if parent ~= UIParent and not (parent and parent == _G.RightManagedFrameContainer) then return end
    if not gate then
        gate = CreateFrame("Frame", nil, UIParent)
        gate:SetAllPoints(UIParent)
        gate:Hide()
    end
    home = parent
    native:SetParent(gate)
    gated = native
end

-- Applying an Edit Mode layout, or a new sort of the right column, puts the tracker back under its own parent. It showed
-- on top of our list until the next quest event (zentrale #52). It takes a hidden parent, so becoming visible tells us.
local guarded
local watched = setmetatable({}, {__mode="k"})
local function reguard()
    if not guarded or UI.GuideLocked() or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    pcall(guardTracker, guarded, true)
    tracker = conceal(tracker, guarded, true)
end
local function watchTracker(native)
    if watched[native] or not usable(native) or not native.HookScript then return end
    watched[native] = true
    native:HookScript("OnShow", function(self)
        -- Never inside Blizzard's own call.
        if self == guarded then C_Timer.After(0, reguard) end
    end)
end

local function wanted()
    local choice = Project.GuideChoice
    return config.account.ui.compactGuide ~= false and (not choice or choice.UsesZygor())
end

local function surfaces(z, active, actions)
    if not active or actions ~= "item" or UI.guideQuests then Project.GuideBar.Release() end
    if actions == "item" and UI.guideQuests then actions = nil end
    -- In standalone quest mode, render before consulting any optional
    -- viewer frames. Zygor can hide or replace the Blizzard tracker.
    local standalone = not active and (not z or not wanted())
    local summary = standalone and UI.ShowQuestSummary and UI.ShowQuestSummary(true)
    local profile = z and z.db and z.db.profile
    local native = _G.ObjectiveTrackerFrame or (z and z.Replacements and z.Replacements.ObjectiveTracker)
        or _G.QuestWatchFrame or _G.WatchFrame
    local viewer = z and z.Frame
    local live = viewer and usable(viewer) and viewer:IsVisible()
    if not standalone and UI.ShowQuestSummary and not (active and UI.guideQuests) then
        -- Zygor's own window opened from the card: the quests stay in our list, as without Zygor (zentrale #28).
        local beside = UI.guideDetails and not (profile and profile.hidetracker)
        summary = UI.ShowQuestSummary(not active and (beside or not live or not z.CurrentGuide
            or not z.CurrentStep or (profile and profile.enable_viewer == false)))
    end
    local take = active or summary
    guarded = take and native or nil
    if guarded then pcall(watchTracker, native) end
    pcall(guardTracker, native, take)
    tracker = conceal(tracker, take and native or nil, not (profile and profile.hidetracker and live))
    local bar = z and z.ActionBar
    if bar and bar.Lockdown then return end
    local enabled = live and profile and profile.enable_actionbar ~= false and profile.enable_viewer ~= false
        and z.CurrentGuide and z.CurrentStep and viewer.specialstate ~= "select" and viewer.specialstate ~= "loading"
    tools = conceal(tools, active and (not actions or actions == "hearth") and enabled and bar and bar.Frame or nil,
        enabled and bar and bar.Active ~= false)
end

local function independent(way)
    return way and (way.type == "manual" or way.type == "corpse" or way.source == "findnpc")
end

-- Zygor 1.6 replaces its direction sprite with a secure sibling button on
-- teleport legs. Require the live item action, not just a planned route node.
local function travelHearth(f, way)
    local icon = f.ArrowIcon
    local node = way.pathnode
    if not node or not usable(icon) or not icon:IsVisible() or not UI.Public(icon.item)
        or icon.item ~= 6948 or (node.item or (node.link and node.link.item)) ~= 6948 then return end
    local kind = icon:GetAttribute("type")
    if UI.Public(kind) and kind == "item" then return icon end
end

local function route(p)
    local f = p and p.ArrowFrame
    local way = f and (f.waypoint or p.current_waypoint)
    local dest = p and p.DestinationWaypoint
    if not way or independent(way) or independent(dest) or independent(way.surrogate_for)
        or independent(way.pathnode and way.pathnode.waypoint) then return end
    local finish = dest or way
    local goal = finish.goal or (finish.pathnode and finish.pathnode.waypoint and finish.pathnode.waypoint.goal)
    local node = way.pathnode and way.pathnode.waypoint
    local travel = travelHearth(f, way)
    if not goal and way.type ~= "way" and not (node and node.type == "way") and not (dest and dest.type == "way")
        and not (travel and way.type == "route") then return end
    return f, goal, travel
end

function UI.GuideDestination(z)
    if UI.GuideLocked() then return end
    local _, goal = route(z.Pointer)
    return goal
end

-- Tracker and action bar for the wanted view. True while Zygor's arrow itself is the hearthstone button.
function UI.GuideNavigation(z, active, actions)
    if UI.GuideLocked() then return end
    -- A changed optional widget must not take down the step itself.
    local good = pcall(surfaces, z, active, actions)
    local arrow = Project.GuideArrow
    local ok, travel = pcall(function()
        arrow.Skin(z, wanted())
        if not active then arrow.Release() return end
        local _, _, icon = route(z.Pointer)
        return icon ~= nil
    end)
    if not ok then pcall(arrow.Release) end
    local de = GetLocale() == "deDE"
    UI.GuideNavState = (not good or not ok) and "  ·  API" or not active and "" or
        ((tracker and (de and "  ·  Liste zu" or "  ·  Tracker folded") or "")
        ..(arrow.Side() and (de and "  ·  Pfeil an der Karte" or "  ·  Arrow docked") or ""))
    return ok and travel or false
end
end)
