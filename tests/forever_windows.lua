-- Loads the whole add-on for Forever through the real TOC on the layout engine of forever_layout.lua and opens its windows.
-- Used by test_forever_windows.lua and for the picture comparison. Computed, not seen in the game.
local unpack = unpack or table.unpack
local layout = dofile("tests/forever_layout.lua")
return function(options)
    options = options or {}
    local client = options.client or "Forever" -- "Retail": the same harness for tests/retail_screen.lua
    local H = options.screen and options.screen[2] or 1200
    local t = layout({locale = options.locale or "enUS", measure = options.measure, screen = options.screen, bare = client == "Retail"})
    local base, screen, env = t.widget, t.screen, setmetatable({}, {__index = _G})
    local named, later = {}, {}
    local function widget(kind, parent, template, name)
        local f = base(kind, parent)
        template = template or ""
        f.template = template
        function f:GetParent() return rawget(self, "parent") end
        function f:SetParent(p) self.parent = p end
        function f:GetName() return name end
        function f:SetFrameLevel(level) -- children move along, as in the game
            local by = level - self.lvl
            local function shift(x) x.lvl = x.lvl + by for _, kid in ipairs(x.kids) do shift(kid) end end
            shift(self)
        end
        function f:HookScript(event, fn)
            local before = self.scripts[event]
            self.scripts[event] = before and function(...) before(...) return fn(...) end or fn
        end
        function f:GetScript(event) return self.scripts[event] end
        function f:IsVisible() local q = self while q do if q.shown == false then return false end q = rawget(q, "parent") end return true end
        function f:GetFont() return self.font, self.size, self.flags end
        function f:GetStringHeight()
            local room, lines, probe = self.width or 0, 0, {kind = "FontString", font = self.font, size = self.size}
            for line in ((self.text or "") .. "\n"):gmatch("(.-)\n") do
                probe.text = line
                lines = lines + (room > 0 and self.wrap ~= false and math.max(1, math.ceil(t.textWidth(probe) / room * 1.04)) or 1)
            end
            return (self.size or 12) * ((self.font or ""):find("OpenSans") and 1.36 or 1.25) * lines
        end
        function f:GetCenter() local a, b, c, d = t.rect(self) return (a + c) / 2, H - (b + d) / 2 end
        function f:GetLeft() return (t.rect(self)) end
        function f:GetTop() return H - select(2, t.rect(self)) end
        function f:GetRight() return (select(3, t.rect(self))) end
        function f:GetBottom() return H - select(4, t.rect(self)) end
        function f:GetRect() local a, b, c, d = t.rect(self) return a, H - d, c - a, d - b end
        function f:GetFrameStrata() return self.strata or (rawget(self, "parent") and self.parent.GetFrameStrata and self.parent:GetFrameStrata()) or "MEDIUM" end
        function f:GetAlpha() return self.alpha end
        function f:GetScale() return self.scale end
        function f:HasFocus() return false end
        for _, name in ipairs({"EnableMouseWheel", "StopMovingOrSizing", "StartMoving", "Raise", "ClearFocus", "UnlockHighlight", "LockHighlight",
            "AddMaskTexture", "ClearLines", "AddLine", "AddDoubleLine", "Clear", "HighlightText", "EnableKeyboard"}) do f[name] = function() end end
        function f:CreateMaskTexture() return base("Mask", self) end
        function f:CreateAnimationGroup() return setmetatable({}, {__index = function() return function() return setmetatable({}, {__index = function() return function() end end}) end end}) end
        function f:CreateTexture(_, layer, _, sub) local x = widget("Texture", self) x.layer, x.sub = layer, sub return x end
        function f:CreateFontString(_, _, object)
            local x = widget("FontString", self) x.layer, x.object = "OVERLAY", object x.font, x.size = "Blizzard", object and object:find("Large") and 16 or object and object:find("Small") and 10 or 12
            return x
        end
        function f:CreateLine() local x = widget("Line", self) x.layer = "OVERLAY" return x end
        function f:SetStartPoint(p, r, x, y) if type(r) == "number" then r, x, y = nil, r, x end self.from = {p, r or self.parent, x or 0, y or 0} end
        function f:SetEndPoint(p, r, x, y) if type(r) == "number" then r, x, y = nil, r, x end self.to = {p, r or self.parent, x or 0, y or 0} end
        function f:SetFontObject(o) if type(o) == "table" then self.font, self.size, self.color = o.font or "Blizzard", o.size or 12, o.color end end
        function f:SetTextToFit(v) self:SetText(v) end
        if kind == "FontString" then
            local set = f.SetTextColor
            function f:SetTextColor(...) set(self, ...) end
            function f:GetText() return self.text end
        end
        if kind == "Button" or kind == "CheckButton" or kind == "ItemButton" then
            f.enabled = true
            function f:IsEnabled() return self.enabled end
            function f:SetNormalFontObject(o) self.normalFont = o if self.enabled then self:GetFontString():SetFontObject(o) end end
            function f:SetDisabledFontObject(o) self.disabledFont = o if not self.enabled then self:GetFontString():SetFontObject(o) end end
            function f:SetHighlightFontObject(o) self.highlightFont = o end
            function f:SetFontString(s) self.caption0 = s end
            function f:GetFontString()
                if not rawget(self, "caption0") then
                    local s = self:CreateFontString() s:SetPoint("CENTER") s.caption = true rawset(self, "caption0", s)
                end
                return self.caption0
            end
            function f:SetText(v) self.text0 = v self:GetFontString():SetText(v) end
            function f:GetText() return self.text0 end
            function f:SetEnabled(on)
                on = on and true or false
                if on == self.enabled then return end
                self.enabled = on
                local object = on and self.normalFont or not on and self.disabledFont
                if object then self:GetFontString():SetFontObject(object) end
                local fn = self.scripts[on and "OnEnable" or "OnDisable"] if fn then fn(self) end
            end
            function f:Enable() self:SetEnabled(true) end
            function f:Disable() self:SetEnabled(false) end
            function f:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
            function f:SetChecked(on) self.checked = on and true or false if self.mark then self.mark.shown = self.checked end end
            function f:GetChecked() return self.checked end
            for _, state in ipairs({"Normal", "Pushed", "Disabled", "Highlight"}) do
                local key = "tex" .. state
                f["Set" .. state .. "Texture"] = function(self, file)
                    if not rawget(self, key) then
                        local x = self:CreateTexture(nil, "ARTWORK") x:SetAllPoints() x.state = state x.shown = state == "Normal"
                        rawset(self, key, x)
                    end
                    self[key]:SetTexture(file)
                end
                f["Get" .. state .. "Texture"] = function(self) return rawget(self, key) end
            end
            if template:find("UIPanel") or template:find("UICheck") then for _, s in ipairs({"Normal", "Pushed", "Disabled", "Highlight"}) do f["Set" .. s .. "Texture"](f, "Blizzard") end end
            if template:find("UIPanelButton") then for _, s in ipairs({"Left", "Middle", "Right"}) do f[s] = f:CreateTexture() f[s]:SetTexture("Blizzard") f[s]:SetAllPoints() end end
            if template:find("CloseButton") then f:SetSize(32, 32) end
            if template:find("UICheck") then
                f:SetSize(32, 32)
                f.Text = f:CreateFontString(nil, nil, "GameFontNormalSmall") f.Text:SetPoint("LEFT", f, "RIGHT", 0, 0)
                f.mark = f:CreateTexture() f.mark:SetTexture("Blizzard") f.mark.shown = false
                function f:GetCheckedTexture() return self.mark end
            end
        end
        if kind == "EditBox" then
            f.font, f.size = "Blizzard", 12
            function f:GetText() return self.text or "" end
            local show = f:CreateFontString()
            show:SetPoint("LEFT", 2, 0)
            local font = f.SetFont
            function f:SetFont(file, size, flags) self.font, self.size = file, size show.font, show.size = file, size return true end
            function f:SetTextColor(...) show.color = {...} end
            function f:SetText(v) self.text = v show.text = v if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
            if template:find("Box") then for _, s in ipairs({"Left", "Middle", "Right"}) do f[s] = f:CreateTexture() f[s]:SetTexture("Blizzard") f[s]:SetAllPoints() end end
        end
        if name then named[name] = f env[name] = f end
        return f
    end
    for key, value in pairs({
        _G = env, unpack = unpack, UIParent = screen, GetLocale = function() return options.locale or "enUS" end, GetTime = function() return 100 end,
        GetBuildInfo = function() return "1.16.1", "70000", "", client == "Retail" and 120107 or 16001 end, WOW_PROJECT_MAINLINE = 1, WOW_PROJECT_ID = client == "Retail" and 1 or 99,
        CreateFrame = function(kind, name, parent, template) return widget(kind, parent, template, name) end,
        CreateFont = function(name) return widget("Font", nil, nil, name) end, CreateColor = function(r, g, b, a) return {r, g, b, a} end,
        InCombatLockdown = function() return false end, hooksecurefunc = function() end, SlashCmdList = {}, UISpecialFrames = {}, StaticPopupDialogs = {},
        tinsert = table.insert, tremove = table.remove, wipe = function(x) for k in pairs(x) do x[k] = nil end return x end, date = os.date, time = os.time,
        strsplit = function(_, s) return s end, strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end, print = function() end,
        C_Timer = {After = function(_, fn) later[#later + 1] = fn end, NewTimer = function() return {Cancel = function() end} end, NewTicker = function() return {Cancel = function() end} end},
        C_AddOns = {GetAddOnMetadata = function() return "1.5.0" end, IsAddOnLoaded = function() return false end},
        GameFontNormal = widget("Font"), GameFontHighlight = widget("Font"), GameFontDisable = widget("Font"), GameFontHighlightSmall = widget("Font"),
        GameTooltip = widget("GameTooltip", screen), Minimap = widget("Minimap", screen), MinimapCluster = widget("Frame", screen),
        UnitName = function() return "Elin" end, UnitFullName = function() return "Elin" end, UnitClass = function() return "Paladin", "PALADIN", 2 end,
        UnitClassBase = function() return "PALADIN" end, UnitLevel = function() return 6 end, UnitFactionGroup = function() return "Horde", "Horde" end,
        UnitGUID = function() return "Player-1" end, GetRealmName = function() return "Realm" end, UnitRace = function() return "Undead", "Scourge" end,
        GetPhysicalScreenSize = function() return 3440, 1440 end, GetCVar = function() end, SetCVar = function() end, GetBindingKey = function() end,
        GetCursorInfo = function() end, ClearCursor = function() end, RAID_CLASS_COLORS = {PALADIN = {r = .96, g = .55, b = .73}, MAGE = {r = .25, g = .78, b = .92},
            WARRIOR = {r = .78, g = .61, b = .43}}, Enum = {DamageMeterType = {DamageDone = 1, HealingDone = 2}, DamageMeterSessionType = {Overall = 1, Current = 2}},
        FauxScrollFrame_SetOffset = function() end, FauxScrollFrame_GetOffset = function() return 0 end, FauxScrollFrame_Update = function() end,
        FauxScrollFrame_OnVerticalScroll = function() end, RegisterStateDriver = function() end, IsMouseButtonDown = function() return false end,
        RequestTimePlayed = function() end, UnitXP = function() return 5 end, UnitXPMax = function() return 100 end, GetXPExhaustion = function() end,
        GetNumMacros = function() return 0, 0 end, GetMacroInfo = function() end, IsPassiveSpell = function() return false end,
    }) do env[key] = value end
    screen.GetFrameStrata = function() return "MEDIUM" end
    for key, value in pairs(options.env or {}) do env[key] = value end
    env.NoRushFlowDB = {[client] = {ui = {design = options.design}, buddy = {enabled = {bars = true, characters = true, transmog = true, meters = true, mail = true,
        consumables = true, rings = true}}}}
    if options.saved then options.saved(env.NoRushFlowDB) end
    local spaces, project = {}, {}
    for line in io.lines("NoRushFlow.toc") do
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local path = line:gsub("\\", "/"):gsub("\r", "")
            local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
            chunk("NoRushFlow", project)
            if path == "Bootstrap.lua" then
                local register = project.Register
                project.Register = function(target, component, fn)
                    register(target, component, function(name, space, ...) spaces[component] = space return fn(name, space, ...) end)
                end
            end
        end
    end
    local function fire(event, ...)
        for _, f in ipairs(t.all) do
            if f.events[event] and f.scripts.OnEvent then
                local ok, why = pcall(f.scripts.OnEvent, f, event, ...)
                if not ok and options.verbose then io.stderr:write(event, ": ", tostring(why), "\n") end
            end
        end
    end
    fire("ADDON_LOADED", "NoRushFlow")
    return {env = env, spaces = spaces, project = project, all = t.all, rect = t.rect, screen = screen, flush = function() local now = later later = {} for _, fn in ipairs(now) do pcall(fn) end end, fire = fire, named = named, widget = widget, textWidth = t.textWidth}
end
