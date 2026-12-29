local _, Project = ...
-- The Retail viewer draws the step, owns its state and executes navigation.
-- Only its current, already rendered UI is eligible for the tracker card.
if Project.client ~= "Retail" then return end
local Viewer = {name="ZygorGuidesViewer"}
Project.RetailGuideViewer = Viewer

local function public(v)
    if issecretvalue and issecretvalue(v) then error("private") end
    return v
end

local function usable(f)
    if not public(f) or type(f.IsForbidden) ~= "function" or public(f:IsForbidden()) ~= false then return false end
    return not f.IsProtected or public(f:IsProtected()) == false
end

local function shown(f)
    return usable(f) and public(f:IsShown()) == true
end

-- Keep this adapter explicitly scoped to the audited Retail presentation.
-- Never ask the client to load a viewer, open a guide, or change its profile.
function Viewer.Supported()
    if not C_AddOns or not C_AddOns.IsAddOnLoaded or not C_AddOns.GetAddOnMetadata then return false end
    if not public(C_AddOns.IsAddOnLoaded(Viewer.name)) then return false end
    return public(C_AddOns.GetAddOnMetadata(Viewer.name, "Version")) == "9.6"
end

-- Every kind of line can stand in the card (Shared/Modules/GuideGoals.lua). Only a step without readable text or with
-- Zygor's own rating screen stays with the original.
local function visibleStep(z, frame, width)
    local step = public(z.CurrentStep)
    if not public(z.CurrentGuide) then return end
    if not step then return nil, "pending" end
    if public(step.score) then return end
    local list, state = Project.GuideGoals.Read(z, frame, width)
    if not list then return nil, state end
    local number = public(step.num) or public(z.CurrentStepNum)
    return Project.GuideGoals.Compose(list), type(number) == "number" and tostring(number) or ""
end

local function control(frame, key)
    local c = frame.Controls
    local b = c[key] or c.Toolbar[key]
    local handler = frame[key.."_OnClick"]
    if not usable(b) or not b.IsEnabled or type(handler) ~= "function" then return end
    return b, handler, public(b:IsEnabled()) == true
end

function Viewer.Inspect()
    if InCombatLockdown() or not Viewer.Supported() then return nil, "init" end
    local z = public(_G.ZGV)
    if not z or public(z.name) ~= Viewer.name or not public(z.IsRetail) or public(z.IsForever) then return nil, "viewer" end
    local f, t = public(z.Frame), public(_G.ObjectiveTrackerFrame)
    if not shown(f) or not public(f:IsVisible()) or not usable(t) or public(z.framemoving) then return nil, "viewer" end
    if t.GetParent and public(t:GetParent()) ~= UIParent then return nil, "tracker" end
    if (EditModeManagerFrame and shown(EditModeManagerFrame)) or (f.Menu and shown(f.Menu)) then return nil, "editor" end
    local c, border = public(f.Controls), public(f.Border)
    if not c or not shown(border) or not usable(border.Back) or not usable(c.Scroll)
        or not usable(c.Toolbar) or not usable(c.TitleBar) or not usable(c.TabContainer)
        or not usable(c.MenuSettingsButton) then return nil, "api" end
    local special = c.NextButtonSpecial or c.Toolbar.NextButtonSpecial
    if (special and (not usable(special) or shown(special)))
        or (c.DefaultStateButton and (not usable(c.DefaultStateButton) or shown(c.DefaultStateButton))) then
        return nil, "action"
    end
    local prev, _, back = control(f, "PrevButton")
    local nextButton, _, forward = control(f, "NextButton")
    if not prev or not nextButton then return nil, "api" end
    local width = public(t:GetWidth())
    if type(width) ~= "number" or width <= 0 then return nil, "tracker" end
    if t.GetTop and t.GetRight then
        local top, right = public(t:GetTop()), public(t:GetRight())
        if type(top) ~= "number" or type(right) ~= "number" or top < 90 or right < 100 then return nil, "tracker" end
    end
    local v = {viewer=z, frame=f, tracker=t, step=public(z.CurrentStep), controls=c, border=border,
        back=back, forward=forward, width=math.max(280, math.min(400, math.floor(width+.5)))}
    local text, number = visibleStep(z, f, v.width-20)
    if not text and number ~= "pending" then return nil, "action" end
    -- Only a verified, still safe host can bridge a row rebuild. Do not
    -- acquire an unloaded viewer or guess text from any other source.
    if not text or (public(z.loading) and z.loading ~= "") then return nil, "pending", v end
    v.title, v.detail, v.clicks, v.number = text.title, text.detail, text.clicks, number
    return v
end

function Viewer.Navigate(view, key, mouse)
    if InCombatLockdown() or (key ~= "PrevButton" and key ~= "NextButton") then return false end
    local v = Viewer.Inspect()
    if not v or v.viewer ~= view.viewer or v.frame ~= view.frame or v.step ~= view.step then return false end
    local button, handler, enabled = control(v.frame, key)
    if not enabled then return false end
    handler(button, mouse)
    return true
end

-- Presentation lease. Like Forever, keep the live viewer and border shown;
-- the viewer relies on this to update its step. Only ordinary presentation
-- children are folded. Never move an anchor or reparent a secure button.
local function read(f, key)
    if not usable(f) then error("restricted") end
    local value = public(f[key](f))
    if key == "GetAlpha" then
        if type(value) ~= "number" then error("alpha") end
    elseif type(value) ~= "boolean" then error("control") end
    return value
end

local function assign(item, value)
    if InCombatLockdown() or not usable(item.frame) then error("locked") end
    local f = item.frame
    if item.get == "IsShown" then
        if value then f:Show() else f:Hide() end
    else
        f[item.set](f, value)
    end
    if read(f, item.get) ~= value then error("presentation") end
end

local function record(lease, f, get, set, desired)
    if not usable(f) or not f[get] or not f[set] or (get=="IsShown" and not f.Show) then error("control") end
    local value = read(f, get)
    lease[#lease+1] = {frame=f, get=get, set=set, old=value, desired=desired}
end

local controls = {"TitleBar","MenuSettingsButton","TabContainer","Toolbar","Scroll","ProgressBar"}
local handles = {"ResizerLeft","ResizerRight","ResizerBottom","ResizerBottomLeft","ResizerBottomRight","ThinFlash"}

-- The viewer shows these parts again with every redraw (DoUpdateFrame, ShowSpecialState): with a step, a zone
-- change, the next waypoint or quest progress. In combat nothing may be written to them then. So they are already
-- transparent and click-through while they are folded; hiding them only follows (zentrale #28).
local function clear(lease, f)
    record(lease, f, "GetAlpha", "SetAlpha", 0)
    if f.IsMouseEnabled then record(lease, f, "IsMouseEnabled", "EnableMouse", false) end
    if f.IsMouseWheelEnabled then record(lease, f, "IsMouseWheelEnabled", "EnableMouseWheel", false) end
end

-- Rows and buttons inside them would still take clicks meant for the world. New rows join with the next fold.
local function clearInput(lease, f)
    if not f.GetChildren then return end
    for _, child in ipairs({f:GetChildren()}) do
        if usable(child) then
            if not lease.input[child] then
                lease.input[child] = true
                if child.IsMouseEnabled and read(child, "IsMouseEnabled") then
                    record(lease, child, "IsMouseEnabled", "EnableMouse", false)
                end
                if child.IsMouseWheelEnabled and read(child, "IsMouseWheelEnabled") then
                    record(lease, child, "IsMouseWheelEnabled", "EnableMouseWheel", false)
                end
            end
            clearInput(lease, child)
        end
    end
end

-- A viewer repaint may show a child again between two normal polls. Its
-- OnShow only invalidates our presentation: no native calls, visibility
-- changes, overrides or navigation from inside a foreign script. A single
-- observer per frame becomes inert when the compact presentation is released.
local observed = setmetatable({}, {__mode="k"})
local function invalidate(f)
    local active = observed[f]
    -- In the quest view the tracker is shown on purpose.
    if active and not (active.quests and f == active.tracker) then active.dirty = true end
end
local function observe(lease, item)
    local f = item.frame
    if item.get ~= "IsShown" or not usable(f)
        or type(f.HookScript) ~= "function" then return end
    if observed[f] == nil then
        if f.HasScript and not public(f:HasScript("OnShow")) then return end
        if not pcall(f.HookScript, f, "OnShow", invalidate) then return end
    end
    observed[f] = lease
end

function Viewer.Prepare(view, quests)
    local f, c = view.frame, view.controls
    local lease = {viewer=view.viewer, frame=f, tracker=view.tracker, controls=c, quests=quests, border=view.border,
        back=view.border.Back, parts={}, input={}}
    for _, host in ipairs({f,view.border}) do
        record(lease, host, "IsMouseEnabled", "EnableMouse", false)
        if host.IsMouseWheelEnabled then record(lease, host, "IsMouseWheelEnabled", "EnableMouseWheel", false) end
    end
    for _, region in ipairs({view.border:GetRegions()}) do
        if not usable(region) then error("region") end
        if region:IsObjectType("Texture") then record(lease, region, "GetAlpha", "SetAlpha", 0) end
    end
    for _, k in ipairs(controls) do
        lease.parts[k] = c[k]
        if c[k] then
            clear(lease, c[k])
            record(lease, c[k], "IsShown", "Hide", false)
        end
    end
    for _, k in ipairs(handles) do
        lease.parts[k] = f[k]
        if f[k] then record(lease, f[k], "IsShown", "Hide", false) end
    end
    -- The viewer animates the alpha of its flash itself, so the textures of the flash get transparent.
    if f.ThinFlash and f.ThinFlash.GetRegions then
        for _, region in ipairs({f.ThinFlash:GetRegions()}) do
            if usable(region) and region:IsObjectType("Texture") then record(lease, region, "GetAlpha", "SetAlpha", 0) end
        end
    end
    clear(lease, view.border.Back)
    record(lease, view.border.Back, "IsShown", "Hide", false)
    -- A tracker deliberately hidden by the player or another addon stays hidden.
    -- Blizzard's container shows itself at the end of every update, while walking with each new path point of the
    -- tracked quest (SUPER_TRACKING_PATH_UPDATED), in combat too. So it is transparent before it is hidden (zentrale #28).
    lease.hadTracker = read(view.tracker, "IsShown")
    record(lease, view.tracker, "GetAlpha", "SetAlpha", 0)
    record(lease, view.tracker, "IsShown", "Hide", false)
    return lease
end

function Viewer.SameHost(lease, view)
    return lease.viewer == view.viewer and lease.frame == view.frame and lease.tracker == view.tracker
end

local function matches(lease, view)
    if lease.controls ~= view.controls
        or lease.border ~= view.border or lease.back ~= view.border.Back then return false end
    for _, k in ipairs(controls) do if lease.parts[k] ~= view.controls[k] then return false end end
    for _, k in ipairs(handles) do if lease.parts[k] ~= view.frame[k] then return false end end
    return true
end

-- A title, scroll or progress widget can be rebuilt in place by the
-- viewer. Carry over unchanged widgets without a Show/Hide cycle. The old
-- snapshot continues to own any retired widgets until restoration succeeds.
function Viewer.Reconcile(lease, view)
    if matches(lease, view) then return lease end
    local fresh = Viewer.Prepare(view, lease.quests)
    fresh.hadTracker, fresh.retired = lease.hadTracker, lease
    for _, nextItem in ipairs(fresh) do
        for _, item in ipairs(lease) do
            if nextItem.frame == item.frame and nextItem.get == item.get then
                nextItem.old, nextItem.owned = item.old, item.owned
                item.owned = nil
                break
            end
        end
    end
    return fresh
end

local function restoreItem(item)
    if not item.owned then return end
    if read(item.frame, item.get) == item.desired then assign(item, item.old) end
    item.owned = nil
end

-- Quest view only changes the tracker. Restoring every viewer child and
-- immediately hiding it again used to trigger the viewer's own show scripts.
function Viewer.SetQuests(lease, quests)
    if lease.quests == quests then return end
    if quests then
        for _, item in ipairs(lease) do if item.frame == lease.tracker then restoreItem(item) end end
    end
    lease.quests = quests
end

function Viewer.Fold(lease)
    if lease.retired then
        if not Viewer.Restore(lease.retired) then error("retired") end
        lease.retired = nil
    end
    lease.dirty = false
    for _, k in ipairs(controls) do if lease.parts[k] then clearInput(lease, lease.parts[k]) end end
    clearInput(lease, lease.back)
    for _, item in ipairs(lease) do
        if not lease.observing then observe(lease, item) end
        local now = read(item.frame, item.get)
        if now ~= item.desired and not (lease.quests and item.frame == lease.tracker) then
            -- Record intent before the call; a hook can fail after applying a change.
            item.old, item.owned = now, true
            assign(item, item.desired)
        end
    end
    lease.observing = true
end

function Viewer.Restore(lease)
    if not lease then return true end
    if InCombatLockdown() then return false end
    local restored = not lease.retired or Viewer.Restore(lease.retired)
    for i=#lease,1,-1 do
        local item = lease[i]
        if observed[item.frame] == lease then observed[item.frame] = false end
        if item.owned and not pcall(restoreItem, item) then restored = false end
    end
    return restored
end
