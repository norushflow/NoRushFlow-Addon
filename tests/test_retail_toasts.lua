-- zentrale #52: achievement, boss banner, log, dungeon and collection at once, as after the last boss of a dungeon.
-- The column at the right edge has a fixed height, nothing overlaps, nothing is lost, the centre stays free.
local made, hooks = {}, {}
local function region() return {alpha = 1, SetAlpha = function(s, a) s.alpha = a end, SetVertexColor = function(s, ...) s.tint = {...} end,
    SetTextColor = function(s, ...) s.color = {...} end, Hide = function(s) s.hidden = true end} end
local function clock() return {Play = function(s) s.playing = true end, Stop = function(s) s.playing = false end} end
local W, H
local UIParent = {GetHeight = function() return H end}
local function frame(name, width, height)
    local f = {name = name, w = width, h = height, scale = 1, shown = false, scripts = {}, animIn = clock(), waitAndAnimOut = clock()}
    f.waitAndAnimOut.animOut = {SetStartDelay = function(s, d) s.delay = d end}
    function f:IsForbidden() return false end
    function f:GetHeight() return self.h end
    function f:IsShown() return self.shown end
    function f:SetScale(s) self.scale = s end
    function f:ClearAllPoints() self.at = nil end
    function f:SetPoint(...) assert(not self.at, "two anchors") self.at = {...} end
    function f:ManagesOwnOutroAnimation() return true end
    function f:HookScript(name_, fn) self.scripts[name_] = fn end
    function f:CreateTexture() local t = region() t.SetPoint = function() end t.SetColorTexture = function() end self.plates = (self.plates or 0) + 1 return t end
    -- Screen rectangle: right-relative x, y from the top. nil while waiting outside.
    function f:rect()
        if self.at[3] == "BOTTOM" then return end
        assert(self.at[2] == UIParent and self.at[3] == "TOPRIGHT")
        local x, y = self.at[4] * self.scale, -self.at[5] * self.scale
        return x - self.w * self.scale / 2, y, x + self.w * self.scale / 2, y + self.h * self.scale
    end
    return f
end
local container = {alertFrameSubSystems = {}}
local function system() local s = {active = {}} s.alertFramePool = {EnumerateActive = function() local k return function() k = next(s.active, k) return k end end}
    container.alertFrameSubSystems[#container.alertFrameSubSystems + 1] = s return s end
function container:UpdateAnchors() end
function container:AddAlertFrame(f) self:UpdateAnchors() f.shown = true f.animIn:Play() f.waitAndAnimOut:Play() end
local banner = frame("BossBanner", 128, 156)
for _, k in ipairs({"SkullSpikes", "RedFlash", "FlashBurst", "Title", "SubTitle", "BottomFillagree"}) do banner[k] = region() end
local placed = true
local env = setmetatable({AlertFrame = container, BossBanner = banner, UIParent = UIParent, hooksecurefunc = function(object, name, after)
    local own = object[name]
    object[name] = function(...) own(...) after(...) end
end}, {__index = _G})
env._G = env
local palette = {ink = {.9, .9, .85}, rim = {.3, .3, .3}, inset = {.05, .05, .05}}
local UI = {LookStyle = {}, Style = {}, LookPlaced = function() return placed end, Public = function() return true end,
    Foreign = function(f, action) action(f) return true end}
local function load(path)
    local chunk = assert(loadfile(path)) setfenv(chunk, env)
    chunk("NoRushFlow", {client = "Retail", LookMenu = function() return {Palette = palette} end, Register = function(_, _, fn) fn("NoRushFlow", UI) end})
end
H = 1200
load("Retail/Modules/Toasts.lua")
load("Shared/Modules/Alerts.lua")
for _, script in ipairs({"OnShow", "OnHide", "OnSizeChanged"}) do assert(banner.scripts[script], script) end

for _, height in ipairs({1200, 1080}) do
    H = height
    container.alertFrameSubSystems = {}
    local all = {}
    local function alert(name, w, h)
        local f, s = frame(name, w, h), system()
        f.Background, f.glow, f.Unlocked, f.Name = region(), region(), region(), region()
        s.active[f], f.pool = true, s
        all[#all + 1] = f
        container:AddAlertFrame(f)
        return f
    end
    local function leave(f) f.pool.active[f] = nil f.shown = false container:UpdateAnchors() end
    local function check(when)
        local boxes, visible = {}, 0
        if banner.shown then boxes[1] = {"banner", banner:rect()} end
        for _, f in ipairs(all) do
            if f.shown then
                local l, t, r, b = f:rect()
                if l then
                    visible = visible + 1
                    boxes[#boxes + 1] = {f.name, l, t, r, b}
                    assert(f.waitAndAnimOut.playing, when .. ": " .. f.name .. " would stay for ever")
                else assert(not f.waitAndAnimOut.playing, when .. ": " .. f.name .. " runs out unseen") end
            end
        end
        for i, a in ipairs(boxes) do
            -- Between boss and focus frames (-390) and the bar at the edge (-50), under the map and its buttons.
            assert(a[2] >= -390 and a[4] <= -52 and a[3] >= 330, when .. ": " .. a[1] .. " leaves the column")
            assert(i == 1 or a[5] <= H / 2 - 38, when .. ": " .. a[1] .. " covers the armour figure")
            for j = i + 1, #boxes do assert(boxes[j][3] >= a[5], when .. ": " .. a[1] .. " under " .. boxes[j][1]) end
        end
        return visible
    end
    banner.shown = true banner.h = 156 banner.scripts.OnShow(banner)
    local list = {alert("Achievement", 300, 101), alert("Log", 256, 84), alert("Dungeon", 336, 80), alert("Collected", 276, 96)}
    check("all at once")
    assert(banner.SkullSpikes.hidden and banner.RedFlash.hidden and banner.Title.color and not banner.Title.hidden)
    assert(list[1].Background.alpha == 0 and list[1].plates == 2 and list[1].Unlocked.color and list[1].glow.tint[1] == 0)
    banner.h = 156 + 200 banner.scripts.OnSizeChanged(banner)
    assert(check("loot list") == 0, "messages wait behind a long loot list")
    banner.shown = false banner.h = 156 banner.scripts.OnHide(banner)
    assert(check("banner gone") >= 2)
    -- Everything is seen exactly in the order of arrival.
    for i, f in ipairs(list) do
        assert(f:rect(), height .. ": " .. f.name .. " not seen in its turn")
        check("before " .. i)
        leave(f)
    end
    -- One tall message alone always shows; a pooled frame comes back as a new one.
    local tall = alert("Tall", 276, 420) assert(tall:rect(), "a tall message must show") leave(tall)
    list[1].pool.active[list[1]] = true container:AddAlertFrame(list[1])
    assert(list[1]:rect() and list[1].plates == 2, "reused frame") leave(list[1])
end
-- Any other arrangement keeps the earlier place at the top centre.
placed = false
container.alertFrameSubSystems = {}
local s, f = system(), frame("Old", 300, 100)
f.SetPoint = function(self, ...) self.at = {...} end
s.active[f] = true
container.ClearAllPoints, container.SetPoint = function() end, function() end
container:UpdateAnchors()
assert(f.at[1] == "TOP" and f.at[3] == "TOP" and f.at[5] == -120 and f.scale == 1)
print("Retail toasts: column, order, waiting, banner, other arrangements OK")
