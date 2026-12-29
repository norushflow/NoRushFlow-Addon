-- zentrale #52, Trading Post: Blizzard anchors alerts to PerksProgramFrame there, a window outside UIParent. The client
-- refuses a frame with anchors in both ("SetPoint would result in anchor family connection"). The model does the same.
local function run(column)
    local UIParent, Perks = {name = "UIParent"}, {name = "Perks"}
    UIParent.root, Perks.root = UIParent, Perks
    function UIParent:GetHeight() return 1080 end
    local function clock() return {Play = function(s) s.on = true end, Stop = function(s) s.on = false end} end
    local function root(f, seen)
        if f.root then return f.root end
        for _, p in pairs(f.points or {}) do local r = root(p[1]) if r then return r end end
    end
    local function frame(name)
        local f = {name = name, points = {}, shown = false, scale = 1, animIn = clock(), waitAndAnimOut = clock()}
        function f:IsForbidden() return false end
        function f:GetHeight() return 90 end
        function f:IsShown() return self.shown end
        function f:SetScale(s) self.scale = s end
        function f:ClearAllPoints() self.points = {} end
        function f:SetPoint(point, relative, at, x, y)
            local new = root(relative)
            for other, p in pairs(self.points) do
                assert(other == point or not new or root(p[1]) == nil or root(p[1]) == new, "SetPoint would result in anchor family connection: " .. name)
            end
            self.points[point] = {relative, at, x, y}
        end
        function f:Home() for _, p in pairs(self.points) do return root(p[1]) end end
        return f
    end
    local rotate = frame("Rotate") rotate.points.BOTTOM = {Perks, "BOTTOM", 0, 0}
    local C = frame("AlertFrame") C.points.BOTTOM = {UIParent, "BOTTOM", 0, 0}
    C.alertFrameSubSystems, C.baseAnchorFrame, C.fullscreenFrame = {}, C, UIParent
    local function system()
        local s = {order = {}}
        s.alertFramePool = {EnumerateActive = function() local i = 0 return function() i = i + 1 return s.order[i] end end}
        function s:AdjustAnchors(relative)
            for _, a in ipairs(self.order) do a:SetPoint("BOTTOM", relative, "TOP", 0, 10) relative = a end
            return relative
        end
        C.alertFrameSubSystems[#C.alertFrameSubSystems + 1] = s
        return s
    end
    function C:UpdateAnchors() local r = self.baseAnchorFrame for _, s in ipairs(self.alertFrameSubSystems) do r = s:AdjustAnchors(r) end end
    function C:AddAlertFrame(f) self:UpdateAnchors() f.shown = true f.animIn:Play() f.waitAndAnimOut:Play() end
    function C:SetBaseAnchorFrame(f) self.baseAnchorFrame = f or self end
    function C:ResetBaseAnchorFrame() self.baseAnchorFrame = self end
    local env = setmetatable({AlertFrame = C, UIParent = UIParent, hooksecurefunc = function(o, k, after)
        local own = o[k] o[k] = function(...) own(...) after(...) end end}, {__index = _G})
    env._G = env
    local UI = {LookPlaced = function() return column end, Public = function() return true end, Foreign = function(f, action) action(f) return true end}
    for _, path in ipairs(column and {"Retail/Modules/Toasts.lua", "Shared/Modules/Alerts.lua"} or {"Shared/Modules/Alerts.lua"}) do
        local chunk = assert(loadfile(path)) setfenv(chunk, env)
        chunk("NoRushFlow", {Register = function(_, _, fn) fn("NoRushFlow", UI) end})
    end
    local loot, log = system(), system()
    local function show(s, f) s.order[#s.order + 1] = f C:AddAlertFrame(f) return f end
    local function hide(s) local f = table.remove(s.order, 1) f.shown = false C:UpdateAnchors() return f end
    local function all(home, scale, when)
        for _, s in ipairs(C.alertFrameSubSystems) do for _, f in ipairs(s.order) do
            assert(f:Home() == home, when .. ": " .. f.name) assert(f.scale == scale, when .. " scale")
            assert(f.waitAndAnimOut.on, when .. ": stands still")
        end end
    end
    local normal = column and .75 or 1
    -- A frame used before and lying in the pool, three visible ones while the window opens (more than the column holds).
    local old = show(loot, frame("Old")) hide(loot)
    local seen = {} for i = 1, 5 do seen[i] = show(log, frame("Log" .. i)) end
    C:SetBaseAnchorFrame(rotate)
    all(Perks, 1, "opened")
    show(loot, old) show(loot, frame("New")) show(log, frame("More"))
    all(Perks, 1, "inside")
    hide(log) hide(loot)
    C:ResetBaseAnchorFrame()
    for _, s in ipairs(C.alertFrameSubSystems) do for _, f in ipairs(s.order) do assert(f:Home() == UIParent, "closed: " .. f.name) end end
    while log.order[1] do hide(log) end
    show(log, frame("After")) all(UIParent, normal, "after")
    -- Opened again right away, nothing visible.
    hide(log) while loot.order[1] do hide(loot) end
    C:SetBaseAnchorFrame(rotate) show(loot, old) all(Perks, 1, "again") C:ResetBaseAnchorFrame() all(UIParent, normal, "closed again")
end
for _, column in ipairs({true, false}) do
    local ok, why = pcall(run, column)
    if not ok then print((column and "column: " or "top centre: ") .. tostring(why)) FAILED = true end
end
assert(not FAILED, "alerts and the Trading Post")
print("alerts in a full screen window: OK")
