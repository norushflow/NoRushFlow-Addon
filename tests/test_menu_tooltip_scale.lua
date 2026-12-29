-- Zentrale #80: tooltip of the micro menu, both clients. Right of the menu, middle to middle, inside the screen and never on the menu,
-- for every interface scale, scale of the menu, scale of the tooltip and place of the menu. The clamping of the client is part of it.
local unpack = unpack or table.unpack
local PX_W, PX_H, EDGE = 2560, 1440, 4
local tried, beside, middle = 0, 0, 0
local function run(ui, menuScale, tipScale, x, y, w, h)
    local W, H = PX_W/ui, PX_H/ui -- everything below in units of UIParent
    local hooks = {}
    local env = setmetatable({}, {__index=_G}) env._G = env
    local function frame(l, b, r, t, scale)
        return {IsForbidden=function() return false end, IsVisible=function() return true end, GetEffectiveScale=function() return ui*scale end,
            GetLeft=function() return l/scale end, GetBottom=function() return b/scale end, GetRight=function() return r/scale end, GetTop=function() return t/scale end}
    end
    local mw, mh = 300*menuScale, 40*menuScale
    local l, t = x*(W-mw-12)+6, H-6-y*(H-mh-12)
    local row = {l, t-mh, l+mw, t}
    env.UIParent = {GetWidth=function() return W end, GetHeight=function() return H end, GetEffectiveScale=function() return ui end}
    env.MicroMenu = frame(row[1], row[2], row[3], row[4], menuScale)
    local button = frame(row[3]-20, row[2], row[3], row[4], menuScale) button.GetName = function() return "MainMenuMicroButton" end
    local tip = {insets={0, 0, 25, 0}, points={}}
    env.GameTooltip = tip
    function tip:IsOwned(o) return self.owner == o end
    function tip:SetOwner(o) self.owner, self.points, self.shown = o, {}, false if hooks.SetOwner then hooks.SetOwner(self, o) end end
    function tip:SetAnchorType() end
    function tip:GetEffectiveScale() return ui*tipScale end
    function tip:IsShown() return self.shown end
    function tip:GetNumPoints() return #self.points end
    function tip:GetPoint(i) return unpack(self.points[i]) end
    function tip:ClearAllPoints() self.points = {} end
    function tip:SetPoint(...) self.points[#self.points+1] = {...} end
    function tip:GetWidth() return w end
    function tip:GetHeight() return h end
    function tip:SetClampRectInsets(...) self.insets = {...} end
    function tip:GetClampRectInsets() return unpack(self.insets) end
    local watch
    env.CreateFrame = function() watch = {Show=function(s) s.on = true end, Hide=function(s) s.on = false end, SetScript=function(s, _, f) s.run = f end} return watch end
    env.hooksecurefunc = function(o, n, f) if type(o) == "table" then hooks[n] = f end end
    local chunk = assert(loadfile("Shared/Modules/MenuTooltip.lua"))
    if setfenv then setfenv(chunk, env) else for k, v in pairs(env) do if k ~= "_G" then _G[k] = v end end end
    local Project = {}
    chunk("NoRushFlow", Project)
    Project.InstallMenuTooltip(function() return true end)
    tip:SetOwner(button) tip.shown = true
    for _=1,3 do if watch.on then watch:run() end end
    assert(#tip.points == 1)
    local _, _, _, px, py = tip:GetPoint(1)
    local right, bottom = px+w, py-h
    -- What the client does: with the room above it the tooltip has to fit on the screen.
    local down = math.max(0, py+tip.insets[3]-H/tipScale) py, bottom = py-down, bottom-down
    local box = {px*tipScale, bottom*tipScale, right*tipScale, py*tipScale}
    local where = table.concat({ui, menuScale, tipScale, x, y, w, h}, " ")
    assert(box[1] >= -.01 and box[2] >= -.01 and box[3] <= W+.01 and box[4] <= H+.01, "outside "..where)
    assert(not (box[1] < row[3] and box[3] > row[1] and box[2] < row[4] and box[4] > row[2]), "on the menu "..where)
    tried = tried+1
    if row[3]+(14+w+EDGE)*tipScale <= W then
        beside = beside+1
        assert(math.abs(box[1]-row[3]-14*tipScale) < .01, "not right beside the menu "..where)
        local mid, half = (row[2]+row[4])/2, h/2*tipScale
        if mid+half <= H-EDGE*tipScale and mid-half >= EDGE*tipScale then
            middle = middle+1
            assert(math.abs((box[2]+box[4])/2-mid) < .01, "not in the middle "..where)
        else assert(math.abs(H-EDGE*tipScale-box[4]) < .01 or math.abs(box[2]-EDGE*tipScale) < .01, "not at the edge "..where) end
    end
    tip:SetOwner({}) assert(tip.insets[3] == 25, "the room above other tooltips is gone")
    tip:SetOwner(button) tip.owner = nil watch:run() assert(tip.insets[3] == 25 and not watch.on, "kept after hiding")
end
for _, ui in ipairs({.64, 1, 1.4}) do for _, menu in ipairs({.7, 1, 1.5}) do for _, tip in ipairs({.8, 1, 1.25}) do
    for _, x in ipairs({0, .5, 1}) do for _, y in ipairs({0, .02, .5, 1}) do
        for _, size in ipairs({{150, 34}, {240, 130}, {300, 260}}) do run(ui, menu, tip, x, y, size[1], size[2]) end
    end end
end end end
assert(beside > tried/2 and middle > beside/3)
print("micro menu tooltip at every scale: ok", tried, beside, middle)
