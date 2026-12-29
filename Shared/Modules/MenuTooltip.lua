local _, Project = ...
-- Tooltips of the micro menu, the same in both clients (zentrale #52, #77): one fixed place right of the last symbol, its middle
-- at the middle of the row (zentrale #80). Never at the symbol under the mouse, never over the quest list or the guide. Without
-- room on the right they stand left of the row, else below or above it.
local GAP = 14 -- the ground of the row ends 6 behind the last symbol
local EDGE = 4
local watch, busy
-- Blizzard keeps 25 free above every tooltip for the line of a comparison (SharedTooltipTemplates.lua). At the upper edge of the
-- screen that pushed ours below the row. It has no such line, so the room goes while the tooltip is ours and comes back after it.
local room
local function release(tip)
    if not room then return end
    local old = room
    room = nil
    pcall(tip.SetClampRectInsets, tip, old[1], old[2], old[3], old[4])
end
local function micro(owner)
    local name = type(owner) == "table" and owner.GetName and owner:GetName()
    return type(name) == "string" and name:find("MicroButton$") ~= nil
end

-- For the other places of the default tooltip (bags, damage meter): this one is not theirs.
function Project.IsMenuTooltip(tooltip)
    if not watch or not watch.owner or tooltip ~= GameTooltip then return false end
    local ok, owned = pcall(tooltip.IsOwned, tooltip, watch.owner)
    return ok and owned == true
end

-- public: whether a value may be read. obstacles: the frames below the row that a high tooltip must not cover.
function Project.InstallMenuTooltip(public, obstacles)
    if watch or not hooksecurefunc or not GameTooltip or not GameTooltip.SetOwner or not GameTooltip.SetAnchorType then return end
    local function box(frame, scale)
        local ok, result = pcall(function()
            if not frame or frame:IsForbidden() then return end
            local size = frame:GetEffectiveScale()
            local values = {frame:IsVisible(), frame:GetLeft(), frame:GetBottom(), frame:GetRight(), frame:GetTop()}
            for i=1,5 do if not public(values[i]) or not values[i] then return end end
            if not public(size) or values[5]-values[3] <= 1 then return end
            local k = size/scale
            return {values[2]*k, values[3]*k, values[4]*k, values[5]*k}
        end)
        return ok and result or nil
    end
    local function find(tip, owner, w, h)
        local scale, screen = tip:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not public(scale) or not public(screen) then return end
        local width = UIParent:GetWidth()*screen/scale
        local row = box(_G.MicroMenu, scale) or box(_G.MicroMenuContainer, scale) or box(owner, scale)
        if not row then return end
        -- The search eye and the frame rate continue the row while they show.
        local right = row[3]
        for _, name in ipairs({"QueueStatusButton", "FramerateFrame"}) do
            local other = box(_G[name], scale)
            if other and other[1] >= row[3]-1 and other[1] < right+80 and other[2] < row[4] and other[4] > row[2] then
                right = math.max(right, other[3])
            end
        end
        local height = UIParent:GetHeight()*screen/scale
        local left, top = right+GAP, math.max(math.min((row[2]+row[4]+h)/2, height-EDGE), h+EDGE)
        local free = left
        for _=1,2 do
            for _, frame in ipairs(obstacles and obstacles() or {}) do
                local other = box(frame, scale)
                if other and free < other[3] and free+w > other[1] and top > other[2] and top-h < other[4] then free = other[3]+GAP end
            end
        end
        if free+w <= width-EDGE then return free, top end
        if left+w <= width-EDGE then return left, top end
        if row[1]-GAP-w >= EDGE then return row[1]-GAP-w, top end
        top = row[2]-GAP
        if top-h < EDGE then top = row[4]+GAP+h end
        return math.max(EDGE, math.min(left, width-EDGE-w)), top
    end
    local function claim(tip)
        if room or not tip.GetClampRectInsets or not tip.SetClampRectInsets then return end
        local old = {tip:GetClampRectInsets()}
        for i=1,4 do if not public(old[i]) or type(old[i]) ~= "number" then return end end
        room = old
        tip:SetClampRectInsets(0, 0, 0, 0)
    end
    local function place(self)
        local tip, owner = GameTooltip, self.owner
        if not owner or not tip:IsOwned(owner) then self.owner = nil release(tip) self:Hide() return end
        claim(tip)
        local shown = tip:IsShown()
        -- The first call comes from SetOwner, before the text is there.
        if self.left and (not public(shown) or not shown) then return end
        -- Held at two corners it reports the stretched size, so the second one goes first.
        if tip:GetNumPoints() > 1 then
            tip:ClearAllPoints()
            tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", GAP, 0)
        end
        local w, h = tip:GetWidth(), tip:GetHeight()
        if not public(w) or not public(h) or type(w) ~= "number" or type(h) ~= "number" then return end
        if self.left and self.w == w and self.h == h and tip:GetNumPoints() == 1 then
            local point, _, _, x, y = tip:GetPoint(1)
            if point == "TOPLEFT" and public(x) and public(y) and math.abs(x-self.left) < .5 and math.abs(y-self.top) < .5 then return end
        end
        local left, top = find(tip, owner, w, h)
        if not left then return end
        self.left, self.top, self.w, self.h = left, top, w, h
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    watch = CreateFrame("Frame")
    watch:Hide()
    watch:SetScript("OnUpdate", function(self) pcall(place, self) end)
    hooksecurefunc(GameTooltip, "SetOwner", function(tip, owner)
        if busy then return end
        busy = true
        pcall(function()
            if not public(owner) or not micro(owner) then watch.owner = nil release(tip) watch:Hide() return end
            tip:SetAnchorType("ANCHOR_NONE")
            watch.owner, watch.left = owner, nil
            watch:Show()
            place(watch)
        end)
        busy = nil
    end)
    -- The last symbol shows the frame rate at the default place and does so again every second. Blizzard adds the lower right corner
    -- there without removing our upper left one: held at both, the tooltip filled the screen until the next frame.
    if type(GameTooltip_SetDefaultAnchor) == "function" then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tip)
            if not Project.IsMenuTooltip(tip) then return end
            watch.left = nil
            pcall(place, watch)
        end)
    end
end
