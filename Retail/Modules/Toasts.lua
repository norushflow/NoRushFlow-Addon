local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
-- Messages after a boss (zentrale #52). Alerts.lua stacked every alert at the top centre, the very place of Blizzard's boss
-- banner, so achievement, banner, log, dungeon and collection lay on each other over the fight. With the arrangement of
-- Forever they share one narrow column at the right edge, between the map and the armour figure: beside boss and focus
-- frames, left of the action bar. The column has a fixed height. What does not fit waits outside with its clock stopped
-- and starts when there is room, in the order of arrival. Nothing is dropped and every click stays Blizzard's.
-- Widget methods only: no field of a Blizzard table is written, so the alert code keeps running untainted.
if not hooksecurefunc then return end
local Toasts = {AXIS = -229, TOP = 336, GAP = 6, SCALE = .75}
UI.Toasts = Toasts
local container = _G.AlertFrame
local weak = function() return setmetatable({}, {__mode = "k"}) end
local arrival, held, dressed, placed = weak(), weak(), weak(), weak()
local count = 0

local function plain(value) return UI.Public(value) and type(value) == "number" and value or nil end
function Toasts.Active() return UI.LookPlaced ~= nil and UI.LookPlaced() end
-- Down to 8 units above the armour figure (76 high, in the middle of the edge).
function Toasts.Room()
    local height = plain(UIParent:GetHeight()) or 1080
    return math.max(150, height / 2 - 46 - Toasts.TOP)
end

-- Look: a flat dark plate and light text instead of the gold and red art. Icons, item quality, points and rewards stay.
local ART = {"Background", "dungeonArt", "raidArt", "ToastBackground", "PvPBackground", "RatedPvPBackground", "BGAtlas"}
local INK, GOLD = {"completionText", "Name", "ToastText"}, {"Unlocked", "instanceName", "QuestName"}
local function dress(alert)
    if dressed[alert] or not UI.LookStyle then return end
    dressed[alert] = true
    local art
    for _, key in ipairs(ART) do
        if alert[key] and alert[key].SetAlpha then alert[key]:SetAlpha(0); art = true end
    end
    if not art then return end -- a message with a picture of its own (garrison, invasion) keeps it
    local P = NRF.LookMenu(UI.Style).Palette
    local function layer(color, inset, level)
        local fill = alert:CreateTexture(nil, "BACKGROUND", nil, level)
        fill:SetPoint("TOPLEFT", alert, "TOPLEFT", inset, -inset)
        fill:SetPoint("BOTTOMRIGHT", alert, "BOTTOMRIGHT", -inset, inset)
        fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    end
    layer(P.rim, 7, -8)
    layer({P.inset[1], P.inset[2], P.inset[3], .94}, 8, -7)
    -- Additive flashes in black add nothing. Blizzard keeps showing and hiding them.
    local flash = alert.glowFrame and alert.glowFrame.glow
    for _, region in pairs({alert.glow or false, alert.shine or false, flash or false}) do
        if region and region.SetVertexColor then region:SetVertexColor(0, 0, 0) end
    end
    local ring = alert.Unlocked and alert.Icon and alert.Icon.Overlay
    if ring and ring.SetAlpha then ring:SetAlpha(0) end
    -- Loot and collection names carry the item quality (Label beside them): untouched.
    if not alert.Label then
        for _, key in ipairs(INK) do if alert[key] then alert[key]:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1) end end
        for _, key in ipairs(GOLD) do if alert[key] then alert[key]:SetTextColor(1, .82, .35, 1) end end
    end
end

local banner = _G.BossBanner
local quiet
local function dressBanner(frame)
    if quiet then return end
    quiet = true
    for _, key in ipairs({"SkullSpikes", "RedFlash", "FlashBurst", "FlashBurstLeft", "FlashBurstCenter", "BannerTopGlow",
        "BannerBottomGlow", "BannerMiddleGlow", "RightFillagree", "LeftFillagree"}) do
        if frame[key] then frame[key]:Hide() end
    end
    -- The second line hangs on BottomFillagree: only tinted, never moved.
    if frame.BottomFillagree then frame.BottomFillagree:SetVertexColor(.45, .4, .3) end
    if frame.Title then frame.Title:SetTextColor(.96, .92, .82) end
    if frame.SubTitle then frame.SubTitle:SetTextColor(.78, .74, .65) end
end

local function put(frame, y)
    frame:SetScale(Toasts.SCALE)
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOPRIGHT", Toasts.AXIS / Toasts.SCALE, y / Toasts.SCALE)
end
local function height(frame) return (plain(frame:GetHeight()) or 0) * Toasts.SCALE end

local function hold(alert)
    placed[alert] = true
    alert:ClearAllPoints()
    alert:SetPoint("TOP", UIParent, "BOTTOM", 0, -400)
    held[alert] = true
    if alert.animIn then alert.animIn:Stop() end
    if alert.waitAndAnimOut then alert.waitAndAnimOut:Stop() end
end
local function start(alert)
    held[alert] = nil
    if alert.animIn then alert.animIn:Play() end
    local own = not alert.ManagesOwnOutroAnimation or alert:ManagesOwnOutroAnimation()
    if own and alert.waitAndAnimOut then
        local out = alert.waitAndAnimOut.animOut
        if out and out.SetStartDelay then out:SetStartDelay(plain(alert.duration) or 4) end
        alert.waitAndAnimOut:Play()
    end
end

-- A full screen window carries the alerts (Alerts.lua): full size, own place of Blizzard, waiting ones run on.
function Toasts.Away(leave)
    local list = {}
    for alert in pairs(placed) do list[#list + 1] = alert end
    table.sort(list, function(a, b) return (arrival[a] or 0) < (arrival[b] or 0) end)
    for _, alert in ipairs(list) do
        UI.Foreign(alert, function(frame)
            frame:SetScale(1)
            if leave then leave(frame) end
            if held[frame] then start(frame) end
        end)
        if leave then placed[alert] = nil end
    end
end

-- Returns true when the column owns the alerts, otherwise Alerts.lua places them as before.
function Toasts.Place()
    if not container or not Toasts.Active() then return false end
    if container.baseAnchorFrame ~= nil and container.baseAnchorFrame ~= container then return false end
    local list = {}
    for _, system in ipairs(container.alertFrameSubSystems or {}) do
        local pool = system.alertFramePool
        if pool and pool.EnumerateActive then
            for alert in pool:EnumerateActive() do
                if not arrival[alert] then count = count + 1; arrival[alert] = count end
                list[#list + 1] = alert
            end
        end
    end
    table.sort(list, function(a, b) return arrival[a] < arrival[b] end)
    local used, room, full = 0, Toasts.Room(), false
    if banner and banner:IsShown() then
        UI.Foreign(banner, function(frame) dressBanner(frame); put(frame, -Toasts.TOP); used = height(frame) + Toasts.GAP end)
    end
    for _, alert in ipairs(list) do
        UI.Foreign(alert, function(frame)
            dress(frame)
            local need = height(frame)
            -- One message always shows: a tall one must not wait for ever.
            if full or (used > 0 and used + need > room) then full = true; return hold(frame) end
            placed[frame] = true
            put(frame, -Toasts.TOP - used)
            used = used + need + Toasts.GAP
            if held[frame] then start(frame) end
        end)
    end
    return true
end

if container and type(container.AddAlertFrame) == "function" then
    -- A pooled frame comes back as a new message. Blizzard starts its clock after placing it: look again.
    hooksecurefunc(container, "AddAlertFrame", function(_, alert)
        count = count + 1
        arrival[alert], held[alert] = count, nil
        Toasts.Place()
    end)
end
if banner and banner.HookScript then
    -- The loot list grows line by line, the messages below move with it.
    for _, script in ipairs({"OnShow", "OnHide", "OnSizeChanged"}) do
        UI.Foreign(banner, function(frame) frame:HookScript(script, function() Toasts.Place() end) end)
    end
end
end)
