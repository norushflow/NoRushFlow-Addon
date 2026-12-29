local _, NRF = ...
NRF.Register("Both", "UI", function(...)
local _, UI = ...
-- Blizzard alerts (loot, achievements, new mounts and toys, finished quests) start at the top
-- centre and stack downwards instead of rising from the bottom centre. Runs after Blizzard's own
-- anchoring, so the alert queues and timings stay Blizzard's; only positions change.
local TOP_OFFSET, GAP = -120, 10
local container = AlertFrame
if not container or not hooksecurefunc or type(container.UpdateAnchors) ~= "function" then return end
local autoAnchored = AlertFrameAutoAnchoredMixin and AlertFrameAutoAnchoredMixin.AdjustAnchors

-- Every alert is anchored to UIParent alone, at the height that follows from the alerts above it. Chaining
-- alerts to each other left anchors behind that Blizzard's next pass (it chains them in its own order,
-- which can differ between passes) then ran into: "Cannot anchor to a region dependent on it".
local placed = setmetatable({}, {__mode = "k"})
local function place(frame, offset)
    placed[frame] = true
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOP", 0, offset)
    local height = frame:GetHeight()
    if type(height) ~= "number" or (issecretvalue and issecretvalue(height)) then height = 0 end
    return offset - height - GAP
end

-- Trading Post and account store fill the screen with a window outside UIParent and hang the alerts on it. A frame with an
-- anchor in each is refused ("SetPoint would result in anchor family connection"), so there Blizzard's places stay.
local function away() return container.baseAnchorFrame ~= nil and container.baseAnchorFrame ~= container end

local function anchorFromTop(self)
    if away() then
        if UI and UI.Toasts then UI.Toasts.Away() end
        return
    end
    -- Retail with the arrangement of Forever: a quiet column at the right edge (Retail/Modules/Toasts.lua).
    if UI and UI.Toasts and UI.Toasts.Place() then return end
    self:ClearAllPoints()
    self:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
    local offset = TOP_OFFSET
    for _, system in ipairs(self.alertFrameSubSystems or {}) do
        local pool = system.alertFramePool
        if pool and pool.EnumerateActive then
            for alert in pool:EnumerateActive() do
                offset = place(alert, offset)
            end
        elseif autoAnchored and system.AdjustAnchors == autoAnchored then
            local frame = system.anchorFrame
            -- Frames moved in Edit Mode keep their own place.
            local default = not frame or not frame.IsInDefaultPosition or frame:IsInDefaultPosition()
            if frame and frame:IsShown() and default then
                offset = place(frame, offset)
            end
        end
    end
end

-- The window opens or closes: every anchor of ours goes, also on frames resting in their pool.
local function moved()
    if away() then
        local base, offset = container.baseAnchorFrame, 10
        local function leave(frame)
            frame:ClearAllPoints()
            if frame:IsShown() then
                frame:SetPoint("BOTTOM", base, "TOP", 0, offset)
                local height = frame:GetHeight()
                if type(height) ~= "number" or (issecretvalue and issecretvalue(height)) then height = 0 end
                offset = offset + height + GAP
            end
        end
        for frame in pairs(placed) do leave(frame) end
        placed = setmetatable({}, {__mode = "k"})
        if UI and UI.Toasts then UI.Toasts.Away(leave) end
    else anchorFromTop(container) end
end

hooksecurefunc(container, "UpdateAnchors", anchorFromTop)
for _, name in ipairs({"SetBaseAnchorFrame", "ResetBaseAnchorFrame"}) do
    if type(container[name]) == "function" then hooksecurefunc(container, name, moved) end
end
anchorFromTop(container)
end)
