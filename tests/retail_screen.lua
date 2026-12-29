-- The whole Retail screen for tests and picture comparisons: the real modules through the TOC, Blizzard's frames in the sizes of
-- wow-ui-source (branch live), placed by an Edit Mode layout as ApplySystemAnchor does it. Computed, not seen in the game.
local unpack0 = unpack or table.unpack
local open = dofile("tests/forever_native.lua")
local POINT = {[0] = "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT"}
local BARS = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7",
    [11] = "StanceBar", [12] = "PetActionBar", [13] = "PossessActionBar"}
local SINGLE = {[2] = "MinimapCluster", [9] = "MainMenuBarVehicleLeaveButton", [11] = "GameTooltipDefaultContainer",
    [12] = "ObjectiveTrackerFrame", [13] = "MicroMenuContainer", [14] = "BagsBar", [16] = "DurabilityFrame"}
local AURAS = {"BuffFrame", "DebuffFrame", "ExternalDefensivesFrame"}

return function(options)
    options.client = "Retail"
    options.env = options.env or {}
    local toggles = {showOwned = true}
    options.env.GetPhysicalScreenSize = function() return unpack0(options.pixels or {3440, 1440}) end
    options.env.SecureHandlerWrapScript = function() end
    options.env.GetCursorPosition = function() return 0, 0 end
    options.env.UnitHealth = function() return 70 end
    options.env.UnitHealthMax = function() return 100 end
    options.env.UnitPower = function() return 40 end
    options.env.UnitPowerMax = function() return 100 end
    options.env.UnitPowerType = function() return 0, "MANA" end
    options.env.UnitExists = function(unit) return unit == "player" or unit == "target" or unit == "pet" end
    options.env.UnitIsPlayer = function() return true end
    options.env.PowerBarColor = {}
    options.env.GetZoneText = function() return "Zone" end
    options.env.GetMinimapZoneText = function() return "Zone" end
    options.env.GetGameTime = function() return 20, 15 end
    options.env.RegisterUnitWatch = function() end
    options.env.UnregisterUnitWatch = function() end
    options.env.UnregisterStateDriver = function() end
    options.env.GetNumGroupMembers = function() return 0 end
    options.env.IsInRaid = function() return false end
    options.env.IsInGroup = function() return false end
    options.env.UnitGroupRolesAssigned = function() return "NONE" end
    options.env.UnitCastingInfo = function() end
    options.env.UnitChannelInfo = function() end
    options.env.UnitHealthPercent = function() return 70 end
    options.env.UnitIsUnit = function(a, b) return a == b end
    options.env.UnitCanAttack = function(_, unit) return unit == "target" end
    options.env.UnitIsDeadOrGhost = function() return false end
    options.env.UnitIsConnected = function() return true end
    local w = open(options)
    local env, screen = w.env, w.screen
    env.NoRushFlowDB.Retail.ui.positions = env.NoRushFlowDB.Retail.ui.positions or {}
    env.NoRushFlowDB.Retail.ui.groupFrames = true
    local function frame(name, kind)
        local f = env[name]
        if type(f) ~= "table" or not f.kids then f = w.widget(kind or "Frame", screen, nil, name) end
        function f:SetPointBase(...) self:SetPoint(...) end
        function f:GetNumPoints() return #self.points end
        function f:GetPoint(i) if self.points[i or 1] then return unpack0(self.points[i or 1]) end end
        return f
    end
    local function paint(parent, layer, color)
        local t = parent:CreateTexture(nil, layer)
        t:SetTexture("Blizzard") t:SetVertexColor(1, 1, 1, 1) t.sample = color
        return t
    end
    -- Action bars with buttons.
    for index, name in pairs(BARS) do
        local bar = frame(name)
        bar.index = index
        bar.buttons = {}
        local prefix = ({[1] = "ActionButton", [2] = "MultiBarBottomLeftButton", [3] = "MultiBarBottomRightButton", [4] = "MultiBarRightButton",
            [5] = "MultiBarLeftButton"})[index]
        for i = 1, prefix and 12 or 0 do
            local b = w.widget("CheckButton", bar, nil, prefix .. i)
            b:SetSize(45, 45)
            b.icon = paint(b, "BACKGROUND", {.30 + .05 * (i % 5), .28, .22 + .06 * (i % 4), 1}) b.icon:SetAllPoints()
            b.HotKey = b:CreateFontString() b.HotKey:SetPoint("TOPRIGHT", -2, -4) b.HotKey:SetText(tostring(i))
            bar.buttons[i] = b
        end
        if index > 5 then bar.shown = false end
    end
    frame("BuffFrame") frame("DebuffFrame")
    frame("BagsBar"):SetSize(200, 40) frame("DurabilityFrame"):SetSize(60, 75) frame("MainMenuBarVehicleLeaveButton"):SetSize(32, 32)
    frame("GameTooltipDefaultContainer"):SetSize(10, 10) frame("ExternalDefensivesFrame"):SetSize(35, 40)
    env.MainMenuBarVehicleLeaveButton.shown, env.DurabilityFrame.shown = false, true
    paint(env.DurabilityFrame, "ARTWORK", {.75, .55, .15, .6}):SetAllPoints()
    -- The tooltip with its owner and anchor type.
    local tip = env.GameTooltip
    function tip:SetOwner(owner, anchor) self.owner, self.anchor = owner, anchor self:Hide() self.owner = owner end
    function tip:SetAnchorType(anchor) self.anchor = anchor end
    function tip:IsOwned(owner) return self.owner == owner end
    env.GameTooltip_SetDefaultAnchor = function(t, parent) -- a new owner, then the corner, without clearing
        t:SetOwner(parent, "ANCHOR_NONE")
        t:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT", -20, 90)
    end
    env.MinimapCluster:SetSize(215, 215)
    env.MinimapCluster.BorderTop = w.widget("Frame", env.MinimapCluster)
    local cluster = env.MinimapCluster
    cluster.MinimapContainer = w.widget("Frame", cluster) cluster.MinimapContainer:SetSize(198, 198) cluster.MinimapContainer:SetPoint("TOP", 0, -20)
    cluster.ZoneTextButton = w.widget("Button", cluster) cluster.ZoneTextButton:SetSize(135, 12)
    env.MinimapZoneText = cluster.ZoneTextButton:CreateFontString() env.MinimapZoneText:SetText("Zone")
    env.Minimap.parent = cluster.MinimapContainer
    local coords = w.widget("Frame", cluster.MinimapContainer) coords:SetSize(90, 10) coords:SetPoint("BOTTOM", env.Minimap, "BOTTOM", 0, -18)
    coords.CoordText = coords:CreateFontString() coords.CoordText:SetAllPoints() coords.CoordText:SetText("45.2, 61.8")
    cluster.MinimapContainer.PlayerCoords = coords
    env.Minimap:SetSize(198, 198) env.Minimap:SetPoint("CENTER", cluster.MinimapContainer)
    paint(env.Minimap, "BACKGROUND", {.23, .27, .17, 1}):SetAllPoints()
    -- The quest tracker with two quests.
    local tracker = frame("ObjectiveTrackerFrame")
    tracker.parent = screen
    tracker:SetSize(260, 400)
    tracker.Header = w.widget("Frame", tracker) tracker.Header:SetSize(260, 26) tracker.Header:SetPoint("TOP")
    tracker.Header.Text = tracker.Header:CreateFontString() tracker.Header.Text:SetPoint("LEFT", 7, 0) tracker.Header.Text:SetText("All Objectives") tracker.Header.Text.color = {1, .82, 0, 1}
    tracker.Header.MinimizeButton = w.widget("Button", tracker.Header) tracker.Header.MinimizeButton:SetSize(16, 16) tracker.Header.MinimizeButton:SetPoint("RIGHT")
    local quests = w.widget("Frame", tracker, nil, "QuestObjectiveTracker")
    quests:SetSize(260, 130) quests:SetPoint("TOP", 0, -28)
    quests.Header = w.widget("Frame", quests) quests.Header:SetSize(260, 26) quests.Header:SetPoint("TOP")
    quests.Header.Text = quests.Header:CreateFontString() quests.Header.Text:SetPoint("LEFT", 7, 0) quests.Header.Text:SetText("Quests") quests.Header.Text.color = {1, .82, 0, 1}
    quests.Header.MinimizeButton = w.widget("Button", quests.Header) quests.Header.MinimizeButton:SetSize(16, 16) quests.Header.MinimizeButton:SetPoint("RIGHT")
    for i, line in ipairs({"The Horn of the Watch", "- 0/1 Horn sounded", "Wolves at the Gate", "- 3/8 Wolves slain"}) do
        local s = quests:CreateFontString() s:SetPoint("TOPLEFT", i % 2 == 0 and 24 or 14, -10 - i * 22) s:SetText(line) s.color = i % 2 == 1 and {.75, .61, 0, 1} or {.8, .8, .8, 1}
        function s:GetTextColor() return unpack0(self.color) end
        -- Blocks and lines as the tracker keeps them.
        local id, blocks = math.floor((i + 1) / 2), quests.usedBlocks or {Template = {}}
        quests.usedBlocks = blocks
        local block = blocks.Template[id] or w.widget("Frame", quests)
        blocks.Template[id] = block
        block.usedLines = block.usedLines or {}
        if i % 2 == 1 then block.HeaderText = s else
            local l = w.widget("Frame", block) l.Text = s block.usedLines[1] = l
        end
    end
    -- The second quest has a progress bar and a usable item, built like Blizzard's templates.
    do
        local progress = w.widget("Frame", quests) progress:SetSize(192, 25) progress:SetPoint("TOPLEFT", 10, -112)
        local bar = w.widget("StatusBar", progress) bar:SetSize(180, 15) bar:SetPoint("RIGHT", 15, 0)
        progress.Bar = bar
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar") bar:SetStatusBarColor(.26, .42, 1) bar:SetMinMaxValues(0, 100) bar:SetValue(40)
        for _, key in ipairs({"BorderLeft", "BorderMid", "BorderRight"}) do bar[key] = paint(bar, "ARTWORK", {.6, .6, .6, 1}) end
        bar.BorderLeft:SetSize(9, 22) bar.BorderLeft:SetPoint("LEFT", -3, 0) bar.BorderRight:SetSize(9, 22) bar.BorderRight:SetPoint("RIGHT", 3, 0)
        bar.BorderMid:SetPoint("TOPLEFT", bar.BorderLeft, "TOPRIGHT") bar.BorderMid:SetPoint("BOTTOMRIGHT", bar.BorderRight, "BOTTOMLEFT")
        bar.ground = paint(bar, "BACKGROUND", {.04, .07, .18, 1}) bar.ground:SetAllPoints()
        bar.Label = bar:CreateFontString() bar.Label:SetPoint("CENTER", 0, -1) bar.Label:SetText("40%")
        function bar:GetValue() return self.value end
        function bar:GetRegions() return self.BorderLeft, self.BorderMid, self.BorderRight, self.Label, self.ground end
        for _, region in ipairs({bar:GetRegions()}) do function region:GetDrawLayer() return self.layer end end
        quests.usedProgressBars = {[2] = progress}
        local item = w.widget("Button", quests) item:SetSize(26, 26) item:SetPoint("TOPRIGHT", -2, -72)
        item.icon = paint(item, "BORDER", {.45, .2, .5, 1}) item.icon:SetAllPoints()
        item.NormalTexture = paint(item, "ARTWORK", {.9, .7, .1, .4}) item.NormalTexture:SetSize(42, 42) item.NormalTexture:SetPoint("CENTER")
        quests.usedRightEdgeFrames = {item2 = item}
    end
    -- The difficulty banner of a dungeon with five players.
    do
        local badge = w.widget("Frame", cluster) badge:SetSize(35.5, 36.5) badge:SetPoint("TOPRIGHT", cluster, "TOPRIGHT", 0, -20)
        cluster.InstanceDifficulty = badge
        for _, key in ipairs({"Default", "Guild", "ChallengeMode"}) do
            local mode = w.widget("Frame", badge) mode:SetAllPoints() badge[key] = mode
            mode.Background = paint(mode, "BACKGROUND", {.9, .9, .9, 1}) mode.Background:SetAllPoints()
            mode.Border = paint(mode, "ARTWORK", {1, 1, 1, .3}) mode.Border:SetAllPoints()
            mode:SetShown(key == "Default")
        end
        local mode = badge.Default
        mode.NormalTexture = paint(mode, "ARTWORK", {.8, .8, .8, 1}) mode.NormalTexture:SetSize(18, 18) mode.NormalTexture:SetPoint("TOP", 0, -4)
        mode.Text = mode:CreateFontString() mode.Text:SetPoint("BOTTOM", 0, 3) mode.Text:SetText("5")
        badge.Guild.Instance = w.widget("Frame", badge.Guild) badge.Guild.Instance.Text = badge.Guild.Instance:CreateFontString()
        function cluster:SetHeaderUnderneath() badge:ClearAllPoints() badge:SetPoint("TOPRIGHT", cluster, "TOPRIGHT", 0, -20) end
    end
    env.OBJECTIVE_TRACKER_COLOR = {Normal = {r = .8, g = .8, b = .8}, NormalHighlight = {r = 1, g = 1, b = 1}, Failed = {r = .7, g = 0, b = 0}, FailedHighlight = {r = 1, g = .1, b = .1},
        Header = {r = .75, g = .61, b = 0}, HeaderHighlight = {r = 1, g = .82, b = 0}, Complete = {r = .6, g = .6, b = .6}, TimeLeft = {r = .7, g = 0, b = 0}}
    tracker.modules = {quests}
    function tracker:SetPointBase(...) self:SetPoint(...) end
    -- Chat at the lower left, as Blizzard places it.
    env.ChatFrame1:ClearAllPoints() env.ChatFrame1:SetPoint("BOTTOMLEFT", 35, 50) env.ChatFrame1:SetSize(430, 190)
    env.ChatFrame1EditBox:ClearAllPoints() env.ChatFrame1EditBox:SetPoint("TOPLEFT", env.ChatFrame1, "BOTTOMLEFT", -5, -2)

    -- The Edit Mode with the shipped layout.
    local Model, UI = w.project.KompaktModel, w.spaces.UI
    local function systems(text)
        local list = {}
        for _, entry in ipairs(assert(Model.ParseLayout(text)).entries) do
            local record = {system = tonumber(entry[1]), systemIndex = tonumber(entry[2]) >= 0 and tonumber(entry[2]) + 1 or nil,
                isInDefaultPosition = entry[3] == "1", settings = {},
                anchorInfo = {point = POINT[tonumber(entry[4])], relativePoint = POINT[tonumber(entry[5])], relativeTo = entry[6], offsetX = tonumber(entry[7]), offsetY = tonumber(entry[8])}}
            for i = 1, #entry[10] - 1, 2 do record.settings[#record.settings + 1] = {setting = entry[10]:byte(i) - 35, value = entry[10]:byte(i + 1) - 35} end
            list[#list + 1] = record
        end
        return list
    end
    local manager = frame("EditModeManagerFrame")
    manager.shown = false
    local function find(system, index)
        if system == 0 then return env[BARS[index] or ""] end
        if system == 6 then return env[AURAS[index] or ""] end
        return env[SINGLE[system] or ""]
    end
    function manager:GetRegisteredSystemFrame(system, index) return find(system, index) end
    local function value(record, id, default) for _, s in ipairs(record.settings) do if s.setting == id then return s.value end end return default end
    function w.applyLayout(list)
        for _, record in ipairs(list) do
            local f = find(record.system, record.systemIndex)
            if f then
                if record.system == 0 then
                    local vertical, rows, icons, size, gap = value(record, 0, 0) == 1, value(record, 1, 1), value(record, 2, 12), 45 * (.5 + .1 * value(record, 3, 5)), value(record, 4, 2)
                    local per = math.ceil(icons / rows)
                    for i, b in ipairs(f.buttons) do
                        local line, slot = math.floor((i - 1) / per), (i - 1) % per
                        b.shown = i <= icons
                        b:SetSize(size, size) b:ClearAllPoints()
                        if vertical then b:SetPoint("TOPRIGHT", -line * (size + gap), -slot * (size + gap)) else b:SetPoint("BOTTOMLEFT", slot * (size + gap), line * (size + gap)) end
                    end
                    local long, short = per * (size + gap) - gap, rows * (size + gap) - gap
                    if vertical then f:SetSize(short, long) else f:SetSize(long, short) end
                elseif record.system == 13 then f:SetSize(303, 40) f.scale = .7 + .05 * value(record, 2, 6)
                elseif record.system == 12 then f:SetSize(260, 400 + 10 * value(record, 0, 40)) end
                local a, s = record.anchorInfo, f.scale or 1
                f:ClearAllPoints()
                f:SetPoint(a.point, assert(env[a.relativeTo], a.relativeTo), a.relativePoint, a.offsetX / s, a.offsetY / s)
            end
        end
    end
    env.Enum.PowerType = {Mana = 0, HolyPower = 9}
    env.Enum.EditModeSystem = {ChatFrame = 7}
    env.Enum.EditModePresetLayoutsMeta = {NumValues = 2}
    env.Enum.EditModeLayoutType = {Account = 1, Character = 2}
    local store = {activeLayout = 3, layouts = {}}
    manager.layoutInfo = {layouts = {{layoutName = "Modern", systems = {}}, {layoutName = "Classic", systems = {}}}}
    w.store = store
    env.C_EditMode = {
        GetLayouts = function() return store end,
        SaveLayouts = function(info) store.layouts = info.layouts end,
        SetActiveLayout = function(index) store.activeLayout = index end,
        ConvertStringToLayoutInfo = function(text) return {systems = systems(text)} end,
    }
    env.Constants = {EditModeConsts = {EditModeMaxLayoutsPerType = 5, EditModeMaxGridSpacing = 300}}
    store.layouts[1] = {layoutName = "NoRushFlow", layoutType = 1, systems = systems(assert(Model.KompaktLayout(UI.GetEditLayoutTemplate(), UI.GetEditLayoutKind())))}
    -- options.store: the saved layouts of the session before, as after a reload.
    if options.store then store.layouts, store.activeLayout = options.store.layouts, options.store.activeLayout end
    w.applyLayout(store.layouts[store.activeLayout - 2].systems)
    -- The offer of the setup, pressed: writes "NoRushFlow Astra" from the active layout, then a reload with it.
    function w.arrange(change)
        if change then change(store.layouts[1].systems) w.applyLayout(store.layouts[1].systems) end
        local before = {}
        for index, name in pairs(BARS) do before[name] = {w.rect(env[name])} end
        local ok, why = UI.EnableEditLayout(UI.Kompakt.LayoutSpec(), true)
        if ok then UI.CompleteEditLayoutSetup(function() w.reload = true end) for _ = 1, 4 do w.flush() end end
        return ok, why, before
    end
    w.problems = {}
    function w.begin()
        w.fire("PLAYER_LOGIN")
        assert(UI.started, "HUD did not start")
        UI.InstallTooltips()
        w.fire("PLAYER_ENTERING_WORLD")
        for _ = 1, 4 do w.flush() end
        UI.ApplyLayout()
        for _ = 1, 3 do
            for _, f in ipairs(w.all) do if f.scripts.OnUpdate and f:IsVisible() then
                local ok, why = pcall(f.scripts.OnUpdate, f, .3)
                if not ok then w.problems[tostring(why)] = true end
            end end
            w.flush()
        end
        return UI
    end
    w.bars, w.find = BARS, find
    return w
end
