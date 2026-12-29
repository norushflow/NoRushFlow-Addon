local _, Project = ...
Project.Register("Both", "UI", function(_, UI, config)
local Style, settings = UI.LookStyle or UI.Style, config.account.ui -- Retail keeps the look apart from its own style (zentrale #52)
local RETAIL = Project.client == "Retail"
local look = Style.look
local watcher, bordered, poll = nil, nil, 0
local caption, zone, north
local textScale = 1
local muted = {}
local handles = {}
local DIM = 0

local function muteRing(region)
    if region:IsObjectType("Texture") then region:SetAlpha(0) end
end

local function square(map)
    -- Keep the cluster movable. Only inset the stock top-right layout.
    local cluster = _G.MinimapCluster
    if cluster and cluster.GetRight and UIParent and UIParent.GetHeight
        and not (_G.EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        local h = UIParent:GetHeight()
        local ratio = cluster:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local right, top = cluster:GetRight(), cluster:GetTop()
        if right and top and UIParent:GetWidth()-right*ratio < 75 and h-top*ratio < 100 then
            local r = map:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local scale = math.max(.85,math.min(1.35,h/1080))/r
            textScale = scale
            map:SetSize(188*scale,188*scale)
            map:ClearAllPoints()
            map:SetPoint("TOPRIGHT",cluster,"TOPRIGHT",
                (UIParent:GetWidth()-right*ratio)/r-36*scale,(h-top*ratio)/r-60*scale)
        end
    end
    map:SetMaskTexture(Style.WHITE)
    -- The circular boundary of quest overlays is rendered independently
    -- of the map mask. Keep the actual area fills, icons and routes.
    for _, method in ipairs({"SetQuestBlobRingAlpha","SetQuestBlobRingScalar",
        "SetArchBlobRingAlpha","SetArchBlobRingScalar"}) do
        if type(map[method]) == "function" then pcall(map[method],map,0) end
    end
    if bordered ~= map then
        local rim = CreateFrame("Frame", nil, map)
        rim:EnableMouse(false)
        rim:SetPoint("TOPLEFT", map, "TOPLEFT", -1, 1)
        rim:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 1, -1)
        -- The Forever look needs no frame of its own: the fine dark edge of the map is enough.
        if not look then Style.Border(rim, Style.Color.border, "OVERLAY") end
        if map.GetEffectiveScale then
            Style.Border(map, Style.Color.mapEdge, "OVERLAY")
        end
        if not look then
        local tick = rim:CreateTexture(nil, "OVERLAY", nil, 1)
        tick:SetPoint("TOP")
        tick:SetSize(8, 2)
        tick:SetColorTexture(unpack(Style.Color.gold))
        end
        bordered = map
    end
    UI.Foreign(_G.MinimapCompassTexture, muteRing)
    UI.Foreign(_G.MinimapBorder, muteRing)
end

local function writeZone()
    if not zone then return end
    local text = GetMinimapZoneText and GetMinimapZoneText()
    if not UI.Public(text) or not text or text == "" then text = GetZoneText and GetZoneText() end
    if not UI.Public(text) or not text or text == "" then zone:SetText(""); return end
    zone:SetText(text)
    if zone.IsTruncated and Style.Font then
        Style.Font(north,12*textScale,nil,Style.Color.gold)
        for i, size in ipairs(look and {19, 16, 14} or {16, 14, 12}) do
            if i == 1 or zone:IsTruncated() then
                Style.Font(zone,size*textScale,look and "OUTLINE" or nil,Style.Color.text)
            end
        end
    end
    local rotating = GetCVarBool and GetCVarBool("rotateMinimap")
    north:SetText(rotating and "" or "N")
end

local function createCaption(map)
    if caption or not _G.MinimapCluster or not MinimapCluster.ZoneTextButton then return end
    local f = CreateFrame("Frame", nil, map)
    f:EnableMouse(false)
    f:SetPoint("BOTTOMLEFT", map, "TOPLEFT", 0, 5)
    f:SetPoint("BOTTOMRIGHT", map, "TOPRIGHT", 0, 5)
    f:SetHeight(22)
    f:Hide()
    local name = Style.Text(f,16,Style.Color.text)
    name:SetPoint("LEFT")
    name:SetPoint("RIGHT",f,"RIGHT",-19,0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    local marker = Style.Text(f,12,Style.Color.gold)
    marker:SetPoint("RIGHT")
    caption, zone, north = f, name, marker
end

-- Align the visible top row, excluding native frame padding and the
-- collapse arrow. Keep custom placements and the native aura buttons.
local function alignBuffs(frame)
    local map = _G.Minimap
    if not map or not map.GetLeft or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    local ratio = frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local h = UIParent:GetHeight()
    local right,top = frame:GetRight(),frame:GetTop()
    local left,mapTop = map:GetLeft(),map:GetTop()
    if not (right and top and left and mapTop) then return end
    local r = map:GetEffectiveScale()/frame:GetEffectiveScale()
    if math.abs(right-left*r)*ratio>105 or h-top*ratio>130 or h-mapTop*r*ratio>130 then return end
    local insetX,insetY = 0,0
    local x,y
    for _,button in pairs(frame.auraFrames or {}) do
        local icon = button.Icon or button.icon
        if icon and icon.GetTop and icon:IsVisible() then
            local s = button:GetEffectiveScale()/frame:GetEffectiveScale()
            local ix,iy = icon:GetRight(),icon:GetTop()
            if ix and iy then
                x = math.max(x or 0,ix*s)
                y = math.max(y or 0,iy*s)
            end
        end
    end
    if x and right-x>=0 and right-x<32 then insetX=right-x end
    if y and top-y>=0 and top-y<12 then insetY=top-y end
    local gap = 20*math.max(.85,math.min(1.35,h/1080))/ratio
    local dx,dy = left*r-gap+insetX-right,mapTop*r+insetY-top
    if math.abs(dx)<.3 and math.abs(dy)<.3 then return end
    if frame:GetNumPoints()~=1 then return end
    local point,parent,relative,ox,oy = frame:GetPoint(1)
    -- Retail: the plain widget method, so that the snapping of the Edit Mode stays out of it.
    local put = RETAIL and frame.SetPointBase or frame.SetPoint
    if point then put(frame,point,parent,relative,ox+dx,oy+dy) end
end

local function positionBuffs()
    if not InCombatLockdown() then UI.Foreign(_G.BuffFrame,alignBuffs) end
end

-- Match the bag and chat glyphs. Draw on the dropdown itself, leaving its
-- hit area, menu and tooltip in Blizzard's hands.
local searchSkins = {}
local function skinSearch(button)
    if not button.CreateLine or not button.HookScript or not button.GetRegions then return end
    local art = searchSkins[button]
    if not art then
        art = {button:GetRegions()}
        local lines = {}
        local function tint(color)
            for _, line in ipairs(lines) do line:SetColorTexture(unpack(color)) end
        end
        if look then
            -- One drawn magnifier like the other symbols of the look, instead of single strokes on the pixel grid.
            local glass = look.Shape(button, "Search", 18, look.linen)
            glass:SetPoint("CENTER")
            tint = function(color) glass:SetVertexColor(unpack(color == Style.Color.accent and look.gold or look.linen)) end
        else
        local function stroke(x, y, dx, dy, width)
            local line = button:CreateLine(nil, "OVERLAY")
            line:SetStartPoint("CENTER", button, x, y)
            line:SetEndPoint("CENTER", button, dx, dy)
            line:SetThickness(width)
            lines[#lines+1] = line
        end
        for i = 0, 19 do
            local a, b = i*math.pi/10, (i+1)*math.pi/10
            stroke(-2+6*math.cos(a), 2+6*math.sin(a), -2+6*math.cos(b), 2+6*math.sin(b), 1.5)
        end
        stroke(2,-2,8,-8,2)
        end
        tint(Style.Color.text)
        button:HookScript("OnEnter", function() tint(Style.Color.accent) end)
        button:HookScript("OnLeave", function() tint(Style.Color.text) end)
        searchSkins[button] = art
    end
    for _, region in ipairs(art) do UI.Foreign(region, muteRing) end
    return true
end

local function styleTracking(frame)
    local ok, styled = UI.Foreign(frame.Button or _G.MiniMapTrackingButton or frame, skinSearch)
    if ok and styled then UI.Foreign(frame.Background, muteRing) end
end

-- Move the native tracking dropdown and the whole indicator stack. Mail
-- visibility, tooltips and the layout of individual alerts stay with WoW.
local function dockTools(map)
    if not UIParent or not map.GetRight then return end
    local cluster = _G.MinimapCluster
    local scale = map:GetEffectiveScale()
    local right = map:GetRight()
    if not UI.Public(right) or not right then return end
    local room = UIParent:GetWidth()*UIParent:GetEffectiveScale()/scale - right
    local x = 18 * textScale
    -- A custom layout may put the map flush against the screen edge.
    if room < 2*x-1 then x = -x end
    local function dock(frame, point, offset)
        UI.Foreign(frame, function(f)
            local ratio = scale/f:GetEffectiveScale()
            f:ClearAllPoints()
            f:SetPoint(point, map, "TOPRIGHT", x*ratio, -offset*textScale*ratio)
        end)
    end
    local tracking = (cluster and cluster.Tracking) or _G.MiniMapTracking or _G.MiniMapTrackingButton
    dock(tracking, "CENTER", 13)
    UI.Foreign(tracking, styleTracking)
    local indicators = cluster and (cluster.IndicatorFrame or cluster.MailFrame)
    dock(indicators or _G.MiniMapMailFrame, "TOP", 29)
end

-- The micro menu of our layout stands on the shared left axis. Only the delivered place is moved: a menu the player has put
-- somewhere else stays there. The plain widget method leaves the bookkeeping of the Edit Mode alone.
local function alignMenu(bar)
    if bar:GetNumPoints() ~= 1 then return end
    local point, parent, relative, x, y = bar:GetPoint(1)
    if not UI.Public(point) or not UI.Public(x) or not UI.Public(y) or point ~= "TOPLEFT" or relative ~= "TOPLEFT"
        or parent ~= UIParent or math.abs(x-11) > .6 or math.abs(y+4) > .6 then return end
    local place = bar.SetPointBase or bar.SetPoint
    place(bar, point, parent, relative, UI.AXIS+6, y)
end

-- Retail: the quest tracker of our layout on the same axis. Only the delivered place (54, -52) is moved (zentrale #52).
local function alignTracker(tracker)
    if tracker:GetNumPoints() ~= 1 then return end
    local point, parent, relative, x, y = tracker:GetPoint(1)
    if not UI.Public(point) or not UI.Public(x) or not UI.Public(y) or point ~= "TOPLEFT" or relative ~= "TOPLEFT"
        or parent ~= UIParent or math.abs(x-54) > .6 or math.abs(y+52) > .6 then return end
    local place = tracker.SetPointBase or tracker.SetPoint
    place(tracker, point, parent, relative, UI.AXIS, y)
end

-- Retail: Blizzard's coordinates hang below the map, where the button strip stands. Inside the map, at its lower left
-- corner, they are free of the strip, the clock and the transmog badge (zentrale #52).
local function placeCoords(coords)
    local text, map = coords.CoordText, _G.Minimap
    if not text or not map then return end
    coords:ClearAllPoints()
    coords:SetPoint("BOTTOMLEFT", map, "BOTTOMLEFT", 6, 6)
    text:SetJustifyH("LEFT")
    Style.Font(text, 11, "OUTLINE", Style.Color.text)
end

-- Retail: the dungeon difficulty is a banner with a pale ground above the map. It becomes a small dark badge in the upper left
-- corner of the map. Symbol, number, tooltip and which of the three modes shows stay Blizzard's (zentrale #52).
local badges = setmetatable({}, {__mode = "k"})
local function placeDifficulty(badge)
    local map = _G.Minimap
    if not map then return end
    local ratio = map:GetEffectiveScale()/badge:GetEffectiveScale()
    badge:ClearAllPoints()
    badge:SetPoint("TOPLEFT", map, "TOPLEFT", 6*ratio, -6*ratio)
    local level = map:GetFrameLevel()
    if UI.Public(level) then badge:SetFrameLevel(level+6) end
    for _, key in ipairs({"Default", "Guild", "ChallengeMode"}) do
        UI.Foreign(badge[key], function(mode)
            if mode.Background then mode.Background:SetAlpha(0) end
            if mode.Border then mode.Border:SetAlpha(0) end
            local text = mode.Text or mode.Instance and mode.Instance.Text
            if text then Style.Font(text, 11, "OUTLINE", Style.Color.text) end
            if badges[mode] then return end
            badges[mode] = true
            local ground = mode:CreateTexture(nil, "BACKGROUND", nil, -6)
            ground:SetAllPoints(mode)
            ground:SetColorTexture(.055, .059, .047, .82)
            for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
                local edge = mode:CreateTexture(nil, "BORDER")
                local flat = side == "TOP" or side == "BOTTOM"
                edge:SetPoint(flat and side.."LEFT" or "TOP"..side)
                edge:SetPoint(flat and side.."RIGHT" or "BOTTOM"..side)
                if flat then edge:SetHeight(1) else edge:SetWidth(1) end
                edge:SetColorTexture(unpack(look and look.edge or Style.Color.border))
            end
        end)
    end
end

local positionTools
local headerHooked
local function hookHeader(cluster)
    if headerHooked or not hooksecurefunc or type(cluster.SetHeaderUnderneath) ~= "function" then return end
    headerHooked = true
    -- Blizzard puts the badge back whenever it lays out the map.
    hooksecurefunc(cluster, "SetHeaderUnderneath", function() C_Timer.After(0, function() positionTools() end) end)
end

function positionTools()
    if InCombatLockdown() or (_G.EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    if UI.AXIS then UI.Foreign(_G.MicroMenuContainer, alignMenu) end
    if RETAIL then
        if UI.AXIS then UI.Foreign(_G.ObjectiveTrackerFrame, alignTracker) end
        local cluster = _G.MinimapCluster
        local container = cluster and cluster.MinimapContainer
        UI.Foreign(container and container.PlayerCoords or cluster and cluster.PlayerCoords, placeCoords)
        if look then
            UI.Foreign(cluster and cluster.InstanceDifficulty, placeDifficulty)
            UI.Foreign(cluster, hookHeader)
        end
    end
    UI.Foreign(_G.Minimap, dockTools)
end

local function refreshMap(_,event,key)
    if event == "UPDATE_PENDING_MAIL" then
        if C_Timer and C_Timer.After then C_Timer.After(0,positionTools) else positionTools() end
        return
    end
    if event == "CVAR_UPDATE" and key ~= "rotateMinimap" and key ~= "ROTATE_MINIMAP" then return end
    if not InCombatLockdown() and (event == nil or event == "PLAYER_REGEN_ENABLED"
        or event == "PLAYER_ENTERING_WORLD" or event == "MINIMAP_UPDATE_ZOOM"
        or event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" or event == "EDIT_MODE_LAYOUTS_UPDATED") then
        UI.Foreign(_G.Minimap, square)
        UI.Foreign(_G.Minimap, createCaption)
        positionBuffs()
        positionTools()
        if C_Timer and C_Timer.After then
            C_Timer.After(.15,function() positionBuffs(); positionTools() end)
        end
    end
    writeZone()
end
UI.RefreshMinimap = refreshMap

-- A small menu glyph follows its bar even if the player moves it. No extra
-- button, mouse listener, reparenting or replacement of secure menu scripts.
local function makeHandle(bar)
    local handle = CreateFrame("Frame", nil, bar)
    handle:EnableMouse(false)
    handle:SetIgnoreParentAlpha(true)
    handle:SetSize(16, 12)
    handle:SetPoint("LEFT", bar, "LEFT", look and 6 or 12, 0)
    -- The closed menu is the first piece of the open one: same ground, same edge, same place.
    if look then UI.MenuGround(handle, bar, 40) end
    for i = -1, 1 do
        local line = handle:CreateTexture(nil, "OVERLAY")
        line:SetPoint("LEFT", handle, "LEFT", 0, i * 5)
        line:SetSize(i == 0 and 11 or 16, 2)
        line:SetColorTexture(unpack(look and look.linen or Style.Color.muted))
    end
    handle:SetAlpha(0)
    handles[bar] = handle
    return handle
end

local function hovered(frame)
    local over = frame:IsMouseOver(10, -10, -10, 10)
    return not UI.Public(over) or over
end

local function updateMenu(bar, open)
    local handle, alpha = handles[bar], bar:GetAlpha()
    -- Leave another add-on's fade alone. Alpha is quantized on some builds.
    if not UI.Public(alpha) or type(alpha) ~= "number"
        or math.abs(alpha - (handle and handle.dim and DIM or 1)) > .005 then
        if handle and handle.dim then
            handle:SetAlpha(0)
            handle.dim = false
        end
        return
    end
    if open or hovered(bar) then
        if handle and handle.dim then
            bar:SetAlpha(1)
            handle:SetAlpha(0)
            handle.dim = false
        end
    elseif not (handle and handle.dim) then
        if not handle then
            if InCombatLockdown() then return end
            handle = makeHandle(bar)
        end
        bar:SetAlpha(DIM)
        handle:SetAlpha(1)
        handle.dim = true
    end
end

-- Show native controls together as the cursor crosses the map or the gap
-- to the tools. Never dim the cluster itself (mail, pins and queue alerts).
local disabled = {}
local function quietControl(f)
    if not InCombatLockdown() and f.IsMouseEnabled and f.EnableMouse and f:IsMouseEnabled() then
        f:EnableMouse(false)
        disabled[f] = true
    end
end

local function mute(f)
    local alpha = f:GetAlpha()
    if UI.Public(alpha) and type(alpha) == "number" and alpha > 0 then
        muted[f] = alpha
        f:SetAlpha(0)
    end
end

local function restore(f)
    if f:GetAlpha() == 0 then f:SetAlpha(muted[f]) end
    muted[f] = nil
end

local function nativeControl(f)
    mute(f)
    quietControl(f)
    if f.Button then UI.Foreign(f.Button,quietControl) end
end

local function enable(f)
    if not f:IsMouseEnabled() then f:EnableMouse(true) end
    disabled[f] = nil
end

local function near(f)
    local ok, over = UI.Foreign(f,hovered)
    return ok and over
end

local function mapTools(open)
    local cluster, strip = _G.MinimapCluster, _G.NoRushFlowMinimapBar
    local header = cluster and cluster.ZoneTextButton
    local ready = caption and header and zone:GetText() and zone:GetText() ~= ""
    local hover = near(_G.Minimap) or near(strip) or near(cluster) or near(caption) or near(header)
    -- Plain hover keeps the same name, north marker and map bounds. Only
    -- an explicit Shift-hover reveals the original control strip.
    local native = open or not ready or (hover and IsShiftKeyDown and IsShiftKeyDown() and not InCombatLockdown())
    if caption then caption:SetShown(not native) end
    if native then
        for f in pairs(muted) do
            UI.Foreign(f,restore)
        end
        if not InCombatLockdown() then
            for f in pairs(disabled) do UI.Foreign(f,enable) end
        end
    else
        UI.Foreign(header,nativeControl)
        UI.Foreign(cluster.BorderTop,mute)
        UI.Foreign(cluster.DielFrame,nativeControl)
        UI.Foreign(_G.TimeManagerClockButton,nativeControl)
        UI.Foreign(_G.GameTimeFrame,nativeControl)
        UI.Foreign(_G.AddonCompartmentFrame,nativeControl)
        local map = _G.Minimap
        UI.Foreign(map and map.ZoomIn or _G.MinimapZoomIn,nativeControl)
        UI.Foreign(map and map.ZoomOut or _G.MinimapZoomOut,nativeControl)
    end
    -- The own button strip stays visible. Hiding it on mouse out was a fixed behaviour, never a saved choice;
    -- players who do not want it switch the minimap bar off.
end

local function editing(frame)
    local shown = frame:IsShown()
    return not UI.Public(shown) or shown
end

local function update(_, elapsed)
    poll = poll + elapsed
    if poll < .03 then return end
    poll = 0
    local cursor = GetCursorInfo and GetCursorInfo()
    local open = settings.quietMode == false or not UI.Public(cursor) or cursor
    if not open and _G.EditModeManagerFrame then
        local ok, active = UI.Foreign(_G.EditModeManagerFrame, editing)
        open = not ok or active
    end
    UI.Foreign(_G.MicroMenuContainer, function(bar) updateMenu(bar, open or RETAIL and settings.alwaysShowSideBars) end)
    mapTools(open)
end

function UI.StartEdges()
    if watcher then return end
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
    watcher:RegisterEvent("UPDATE_PENDING_MAIL")
    for _, event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","EDIT_MODE_LAYOUTS_UPDATED","ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "MINIMAP_UPDATE_ZOOM", "CVAR_UPDATE"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    watcher:SetScript("OnUpdate", update)
    watcher:SetScript("OnEvent", refreshMap)
    refreshMap()
    if UI.StartNativeLook and not (RETAIL and settings.blizzardSkin == false) then UI.StartNativeLook() end
end
end)
