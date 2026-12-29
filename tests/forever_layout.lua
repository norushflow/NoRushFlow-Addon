-- The Forever HUD built by its real modules on a small layout engine (2867 x 1200 units, 3440 x 1440 pixels).
-- Used by test_forever_look.lua. Computed, not seen in the game. Returns the function that builds one HUD.
local unpack = unpack or table.unpack
local secret = {}
local HOT = {LEFT = {0}, RIGHT = {1}, TOP = {nil, 0}, BOTTOM = {nil, 1}, CENTER = {.5, .5}, TOPLEFT = {0, 0}, TOPRIGHT = {1, 0},
    BOTTOMLEFT = {0, 1}, BOTTOMRIGHT = {1, 1}}
HOT.LEFT[2], HOT.RIGHT[2], HOT.TOP[1], HOT.BOTTOM[1] = .5, .5, .5, .5

local function build(options)
    local combat, all, screen = false, {}, nil
    local W, H = 2867, 1200
    if options.screen then W, H = options.screen[1], options.screen[2] end
    local methods = {}
    local function widget(kind, parent)
        local f = {kind = kind, parent = parent, points = {}, scripts = {}, events = {}, attributes = {}, shown = true, alpha = 1, scale = 1,
            lvl = parent and (parent.lvl or 0) + 1 or 0, kids = {}}
        all[#all + 1] = f
        if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
        return setmetatable(f, {__index = function(_, key)
            if methods[key] then return methods[key] end
            if type(key) == "string" and (key:match("^Set") or key:match("^Register") or key:match("^Unregister")) then return function() end end
        end})
    end
    -- Rectangle in screen units, from the top left corner.
    local function textWidth(f)
        if f.kind ~= "FontString" then return 0 end
        local text = f.text or ""
        if f.args then
            for _, v in ipairs(f.args) do if v == secret then return 0 end end
            text = f.text:format(unpack(f.args))
        end
        return options.measure and options.measure(f.font or "", f.size or 12, text) or #text * (f.size or 12) * .55
    end
    local function rect(f)
        if f == screen then return 0, 0, W, H end
        local s, q = 1, f
        while q do s, q = s * (q.scale or 1), q.parent end
        local w, h = (f.width and f.width > 0 and f.width or textWidth(f)) * s, (f.height or f.size or 0) * s
        local x0, x1, y0, y1, cx, cy
        for _, p in ipairs(f.points) do
            local l, t, r, b = rect(p[2] or f.parent)
            local from, to = HOT[p[1]], HOT[p[3] or p[1]]
            local x, y = l + (r - l) * to[1] + (p[4] or 0) * s, t + (b - t) * to[2] - (p[5] or 0) * s
            if from[1] == 0 then x0 = x elseif from[1] == 1 then x1 = x else cx = x end
            if from[2] == 0 then y0 = y elseif from[2] == 1 then y1 = y else cy = y end
        end
        if not x0 then x0 = x1 and x1 - w or (cx or 0) - w / 2 end
        if not y0 then y0 = y1 and y1 - h or (cy or 0) - h / 2 end
        return x0, y0, x1 or x0 + w, y1 or y0 + h
    end
    function methods:SetPoint(point, relative, relativePoint, x, y)
        assert(not (combat and self.kind == "Button"), "moved in combat")
        if type(relative) == "number" then relative, relativePoint, x, y = nil, nil, relative, relativePoint end
        for i = #self.points, 1, -1 do if self.points[i][1] == point then table.remove(self.points, i) end end
        self.points[#self.points + 1] = {point, relative or self.parent, relativePoint or point, x or 0, y or 0}
    end
    function methods:ClearAllPoints() self.points = {} end
    function methods:SetAllPoints(other) self:ClearAllPoints() self:SetPoint("TOPLEFT", other or self.parent) self:SetPoint("BOTTOMRIGHT", other or self.parent) end
    function methods:SetSize(w, h) assert(not (combat and self.kind == "Button")) self.width, self.height = w, h end
    function methods:SetWidth(w) self.width = w end
    function methods:SetHeight(h) self.height = h end
    function methods:GetWidth() local l, _, r = rect(self) return r - l end
    function methods:GetHeight() local _, t, _, b = rect(self) return b - t end
    function methods:GetStringWidth()
        if self.text == secret then return secret end
        return textWidth(self)
    end
    function methods:SetScale(s) self.scale = s end
    function methods:GetEffectiveScale() return 1 end
    function methods:SetFrameLevel(l) self.lvl = l end
    function methods:SetFrameStrata(name) self.strata = name end
    function methods:GetFrameLevel() return self.lvl end
    function methods:SetScript(name, fn) self.scripts[name] = fn end
    function methods:HookScript(name, fn) self.scripts[name] = fn end
    function methods:RegisterEvent(e) self.events[e] = true end
    function methods:RegisterUnitEvent(e) self.events[e] = true end
    function methods:SetAttribute(k, v) self.attributes[k] = v end
    function methods:IsForbidden() return false end
    function methods:IsProtected() return false end
    function methods:IsShown() return self.shown end
    function methods:IsObjectType(k) return k == self.kind end
    function methods:SetShown(on) if on then self:Show() else self:Hide() end end
    function methods:Show() if not self.shown then self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
    function methods:Hide() if self.shown then self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end end
    function methods:SetAlpha(a) self.alpha = a end
    function methods:SetAlphaFromBoolean(value, yes, no) self.fromBoolean = {value, yes, no} end
    function methods:SetVertexColorFromBoolean(value, yes, no) self.fromBoolean = {value, yes, no} end
    function methods:CreateTexture(_, layer, _, sub) local t = widget("Texture", self) t.layer, t.sub = layer, sub return t end
    function methods:CreateFontString() local t = widget("FontString", self) t.layer = "OVERLAY" return t end
    function methods:CreateLine() return widget("Line", self) end
    function methods:SetColorTexture(...) self.color = {...} end
    function methods:SetVertexColor(...) self.color = {...} end
    function methods:SetTextColor(...) self.color = {...} end
    function methods:SetGradient(direction, a, b) self.gradient = {direction, a, b} end
    function methods:SetTexture(t) self.texture = t end
    function methods:SetFont(file, size, flags)
        if options.missing and file:find(options.missing, 1, true) then return false end
        self.font, self.size, self.flags = file, size, flags
        return true
    end
    function methods:SetText(t) self.text, self.args = t, nil end
    function methods:SetFormattedText(format, ...) self.text, self.args = format, {...} end
    function methods:SetWordWrap(on) self.wrap = on end
    function methods:SetJustifyH(side) self.justify = side end
    function methods:SetClipsChildren(on) self.clips = on end
    function methods:SetStatusBarColor(...) self.barColor = {...} end
    function methods:SetMinMaxValues(_, m) self.max = m end
    function methods:SetValue(v) self.value = v end
    function methods:GetStatusBarTexture()
        if not self.bar then self.bar = widget("Fill", self) self.bar:SetPoint("TOPLEFT") self.bar:SetPoint("BOTTOMLEFT") end
        return self.bar
    end
    function methods:GetHighlightTexture() self.high = self.high or widget("Texture", self) return self.high end
    function methods:EnableMouse() end
    function methods:IsTruncated() return false end
    function methods:GetNormalTexture() end
    function methods:GetRegions() end
    function methods:GetChildren() end
    screen = widget("Frame")
    local unit = {class = "PALADIN", attack = {target = true}, reaction = {}, locked = false, casting = {}, connected = true, dead = false,
        near = true, checked = true, threat = 0, incoming = 0, health = {}, same = {}, members = 0}
    for key, value in pairs(options.unit or {}) do unit[key] = value end
    local function health(u) return unit.health[u] or 70 end
    local env = setmetatable({
        unpack = unpack, UIParent = screen, GetLocale = function() return options.locale or "deDE" end,
        issecretvalue = function(v) return v == secret end, InCombatLockdown = function() return combat end,
        CreateFrame = function(kind, name, parent) local f = widget(kind, parent) f.name0 = name return f end,
        CreateColor = function(r, g, b, a) return {r, g, b, a} end, hooksecurefunc = function() end,
        C_AddOns = {GetAddOnMetadata = function() return "1.5.0" end}, SlashCmdList = {},
        C_Timer = {After = function(_, fn) fn() end, NewTicker = function() return {} end}, GetGameTime = function() return 1, 2 end,
        RegisterStateDriver = function() end, RegisterUnitWatch = function() end, GetNumGroupMembers = function() return unit.members end,
        UnitName = function(u) return unit.names and unit.names[u] or u end, UnitIsUnit = function(a) return unit.same[a] or false end, UnitLevel = function() return 12 end, UnitClass = function(u) return "x", unit.classes and unit.classes[u] or unit.class end,
        UnitIsPlayer = function(u) return u ~= "target" and u ~= "pet" end,
        UnitCanAttack = function(_, u) return unit.attack[u] or false end, UnitIsFriend = function() return true end,
        UnitReaction = function(u) return unit.reaction[u] end, UnitGroupRolesAssigned = function(u) return unit.roles and unit.roles[u] or "HEALER" end,
        UnitHealth = health, UnitHealthMax = function() return 100 end,
        UnitPower = function() return 40 end, UnitPowerMax = function() return 100 end, UnitPowerType = function() return 0, "MANA" end,
        UnitHealthPercent = function(u, _, curve)
            local value = health(u)
            if curve == "percent" then return value end
            if value == secret then return secret end
            local result = curve[1][2]
            for _, point in ipairs(curve) do if value / 100 >= point[1] then result = point[2] end end
            return result
        end, CurveConstants = {ScaleTo100 = "percent"},
        C_CurveUtil = {CreateCurve = function() return {SetType = function() end, AddPoint = function(self, x, y) self[#self + 1] = {x, y} end} end},
        UnitIsConnected = function() return unit.connected end, UnitIsDeadOrGhost = function() return unit.dead end,
        UnitInRange = function() return unit.near, unit.checked end, UnitThreatSituation = function() return unit.threat end,
        UnitGetIncomingHeals = function() return unit.incoming end, DEAD = "Tot", PLAYER_OFFLINE = "Offline",
        UnitCastingInfo = function(u)
            if unit.casting[u] then return "Heiliges Licht", nil, 135920, nil, nil, nil, nil, unit.locked, nil, 7 end
        end,
        UnitChannelInfo = function() end, UnitChannelDuration = function() end,
        UnitCastingDuration = function() return {GetRemainingDuration = function() return 1.2 end} end,
        Enum = {LuaCurveType = {Step = 1}, StatusBarTimerDirection = {ElapsedTime = 1, RemainingTime = 2}, StatusBarInterpolation = {Immediate = 1},
            PowerType = {HolyPower = 9}},
        C_UnitAuras = {GetAuraDataByIndex = function() end}, MAX_BOSS_FRAMES = 2, PowerBarColor = {}, UIErrorsFrame = false,
        ActionButton7 = widget("CheckButton", screen), ActionButton1 = widget("CheckButton", screen), ActionButton2 = widget("CheckButton", screen),
        Minimap = widget("Minimap", screen), MinimapCluster = widget("Frame", screen), GetMinimapZoneText = function() return "Tirisfal" end,
    }, {__index = _G})
    -- Only the engine: the caller loads the add-on itself.
    if options.bare then return {env = env, rect = rect, all = all, screen = screen, widget = widget, secret = secret, textWidth = textWidth} end
    env._G = env
    env.Minimap:SetSize(188, 188)
    env.Minimap:SetPoint("TOPRIGHT", screen, "TOPRIGHT", -40, -67)
    env.MinimapCluster.ZoneTextButton = widget("Button", env.MinimapCluster)
    for i = 1, 2 do
        env["ActionButton" .. i].icon = widget("Texture", env["ActionButton" .. i])
        env["ActionButton" .. i].icon.shown = i == 1
    end
    local project, loaders = {client = "Forever", L = setmetatable({}, {__index = function(_, k) return k end}), Inline = function(a) return a end}, {}
    project.Register = function(target, component, fn)
        if (target == "Forever" or target == "Both") and component == "UI" then loaders[#loaders + 1] = fn end
    end
    local UI = {L = project.L, InstallTooltips = function() end, CreateGroupDebuffs = function(f) f.debuffs = true end}
    local config = {account = {ui = {design = options.design, positions = {}, groupFrames = true}}, character = {ui = {}}}
    local function load(path)
        local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
        chunk("NoRushFlow", project)
    end
    load("Shared/Design.lua")
    load("Shared/Modules/MenuUIOptions.lua")
    project.AuroraMenu = function() return {Palette = {}} end
    load("Forever/Modules/Menu/Style.lua")
    load("Forever/Modules/Menu/Design.lua")
    project.ApplyForeverDesign(config.account.ui, options.locale or "deDE")
    for _, file in ipairs({"HUD/Style", "HUD/Core", "UnitFrames/Look", "UnitFrames/Units", "Castbars", "Progress", "HUD/Layout", "HUD/Edges", "UnitFrames/RaidTest"}) do
        load("Forever/Modules/" .. file .. ".lua")
    end
    for _, fn in ipairs(loaders) do fn("NoRushFlow", UI, config) end
    UI.CreateClassPower = function() end
    UI.CreateUnits()
    UI.combatAnchor.width = 296
    UI.CreateLayout()
    UI.ApplyLayout()
    UI.combatAnchor.width = 296 -- the measured action row
    UI.StartEdges()
    return {UI = UI, env = env, unit = unit, rect = rect, project = project, all = all, screen = screen,
        combat = function(on) combat = on end, config = config, widget = widget, load = load, secret = secret, textWidth = textWidth}
end
return build
