-- Blizzard's own frames as the client builds them (sizes and regions of wow-ui-source, branch forever, 1.60.1), around the real
-- modules of Forever. Used by test_forever_native.lua and for the picture comparison. Computed, not seen in the game.
local build = dofile("tests/forever_windows.lua")
local BLUE, STONE = {.16, .22, .34, 1}, {.34, .33, .31, 1}
local unpack0 = unpack or table.unpack
return function(options)
    options = options or {}
    options.env = options.env or {}
    local combat = false
    options.env.InCombatLockdown = function() return combat end
    options.env.issecretvalue = function(value) return value == options.secret and value ~= nil end
    options.env.C_QuestLog = {
        GetNumQuestWatches = function() return 2 end, GetQuestIDForQuestWatchIndex = function(i) return 10 + i end,
        GetLogIndexForQuestID = function(id) return id - 10 end,
        GetTitleForQuestID = function(id) return id == 11 and "The Horn of the Watch" or "Wolves at the Gate" end,
        GetQuestObjectives = function(id) return id == 11 and {{text = "0/1 Horn sounded"}} or {{text = "3/8 Wolves slain"}, {text = "2/2 Tracks found", finished = true}} end,
    }
    options.env.GetQuestLogSpecialItemInfo = function(i) if i == 1 then return "|Hitem:4711::|h[Horn]|h", 5, 1 end end
    options.env.NUM_CHAT_WINDOWS = 1
    local hooks, live = {}, nil
    options.env.hooksecurefunc = function(a, b, c)
        if type(a) == "string" then hooks[a] = b a, b, c = live or options.env, a, b end
        local original = a[b]
        if original then rawset(a, b, function(...) original(...) c(...) end) end
    end
    options.env.LoadMicroButtonTextures = function() end
    local w = build(options)
    w.hooks, live = hooks, w.env -- the addon sees this table, not the options
    function w.combat(on) combat = on end
    local env, screen = w.env, w.screen
    local function art(parent, layer, color, key, sub)
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetTexture("Blizzard") t:SetVertexColor(1, 1, 1, 1) t.sample = color
        function t:SetDesaturated(on) self.grey = on end
        if key then parent[key] = t end
        return t
    end
    -- Buffs, debuffs.
    local function group(name, x, y, harmful, count)
        local frame = w.widget("Frame", screen, nil, name)
        frame:SetSize(count * 35, 40) frame:SetPoint("TOPLEFT", x, y)
        frame.auraFrames = {}
        for i = 1, count do
            local aura = w.widget("Button", frame)
            aura:SetSize(30, 40) aura:SetPoint("TOPRIGHT", -(i - 1) * 35, 0)
            art(aura, "BACKGROUND", {.20 + .12 * (i % 4), .30, .46 - .08 * (i % 3), 1}, "Icon")
            aura.Icon:SetSize(30, 30) aura.Icon:SetPoint("TOP")
            aura.Duration = aura:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
            aura.Duration:SetPoint("TOP", aura.Icon, "BOTTOM") aura.Duration:SetText(({"59 m", "4 m", "28 s"})[(i - 1) % 3 + 1])
            function aura.Duration:SetVertexColor(r, g, b) self.color = {r, g, b, 1} end
            aura.Duration:SetVertexColor(1, .82, 0)
            aura.auraType = harmful and "Debuff" or i == 4 and "TempEnchant" or "Buff"
            aura.buttonInfo = {debuffType = harmful and ({"Magic", nil, "Poison"})[i] or nil}
            art(aura, "OVERLAY", {.5, .2, .8, .6}, "TempEnchantBorder"):SetSize(32, 32) aura.TempEnchantBorder:SetPoint("CENTER", aura.Icon)
            aura.TempEnchantBorder.shown = aura.auraType == "TempEnchant"
            aura.Count = aura:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            aura.Count:SetPoint("BOTTOMRIGHT", aura.Icon, "BOTTOMRIGHT", -2, 2)
            if i == 2 then aura.Count:SetText("3") end
            if harmful then art(aura, "OVERLAY", {.75, .1, .1, .55}, "DebuffBorder") aura.DebuffBorder:SetSize(40, 40) aura.DebuffBorder:SetPoint("CENTER", aura.Icon) end
            frame.auraFrames[i] = aura
        end
        -- A place for a private aura: a plain frame, not ours to dress.
        frame.auraFrames[count + 1] = setmetatable({isAuraAnchor = true, Icon = {}, Duration = {}, IsForbidden = function() return false end},
            {__index = function(_, key) error("private aura touched: " .. tostring(key)) end})
        frame.auraFrames[count + 1].CreateTexture = false
        return frame
    end
    group("BuffFrame", 700, -80, false, 5)
    env.BuffFrame.auraFrames[5].Duration:Hide()
    group("DebuffFrame", 700, -150, true, 3)
    -- Micro menu.
    local container = w.widget("Frame", screen, nil, "MicroMenuContainer")
    container:SetSize(275, 40) container:SetPoint("TOPLEFT", screen, "TOPLEFT", unpack0(options.micro or {640, -230}))
    function container:GetNumPoints() return #self.points end
    -- The plain method behind the Edit Mode's own SetPoint. The same point again replaces the old one.
    function container:SetPointBase(...) self:ClearAllPoints() self:SetPoint(...) end
    function container:GetPoint(i) return unpack0(self.points[i]) end
    local menu = w.widget("Frame", container, nil, "MicroMenu")
    menu:SetAllPoints(container)
    art(menu, "BACKGROUND", STONE, "BorderArt", -3):SetPoint("TOPLEFT", -8, 8) menu.BorderArt:SetPoint("BOTTOMRIGHT", 8, -8)
    art(menu, "BACKGROUND", {.10, .10, .11, 1}, "BackgroundArt", -3):SetPoint("TOPLEFT", -5, 5) menu.BackgroundArt:SetPoint("BOTTOMRIGHT", 5, -5)
    for i, name in ipairs({"Character", "Profession", "Spellbook", "Talent", "QuestLog", "Guild", "LFD", "Collections", "EJ", "MainMenu"}) do
        local b = w.widget("Button", menu, nil, name .. "MicroButton")
        b:SetSize(32, 40) b:SetPoint("TOPLEFT", (i - 1) * 27, 0)
        art(b, "BACKGROUND", BLUE, "Background"):SetPoint("TOPLEFT", 3, -4) b.Background:SetPoint("BOTTOMRIGHT", -3, 4)
        art(b, "BACKGROUND", {.09, .12, .20, 1}, "PushedBackground"):SetPoint("TOPLEFT", 3, -4) b.PushedBackground:SetPoint("BOTTOMRIGHT", -3, 4)
        b.PushedBackground.shown = false
        b.state = "NORMAL"
        function b:GetButtonState() return self.state end
        function b:SetPushed() self.state = "PUSHED" self:GetHighlightTexture():SetAlpha(.5) end
        function b:SetNormal() self.state = "NORMAL" self:GetHighlightTexture():SetAlpha(1) end
        b.scripts.OnEnter = function(self) self:GetNormalTexture():SetAlpha(0) end
        b.scripts.OnLeave = function(self) self:GetNormalTexture():SetAlpha(1) end
        if name == "Character" then art(b, "ARTWORK", {.6, .4, .3, 1}, "Portrait"):SetPoint("TOPLEFT", 7, -7) b.Portrait:SetPoint("BOTTOMRIGHT", -7, 7) end
        for _, state in ipairs({"Normal", "Pushed", "Disabled", "Highlight"}) do
            local t = art(b, "ARTWORK", {.80, .74, .56, 1})
            t:SetSize(14, 18) t:SetPoint("CENTER") t.shown = state == "Normal"
            b["Get" .. state .. "Texture"] = function() return t end
            b[state:lower() .. "Art"] = t
        end
        art(b, "OVERLAY", {1, 1, 0, 1}, "FlashBorder").shown = false
    end
    -- The menus: the functions Blizzard draws them with.
    local function region(frame, atlas, color)
        local t = frame:CreateTexture(nil, "ARTWORK") t.atlas, t.sample = atlas, color t:SetTexture("Blizzard")
        function t:GetAtlas() return self.atlas end
        function t:SetTexture(file) self.texture = file if file ~= "Blizzard" then self.atlas, self.sample = nil, nil end end
        function t:SetTextureSliceMargins(...) self.slices = {...} end
        function t:SetColorTexture(...) self.color, self.sample, self.texture = {...}, nil, nil end
        return t
    end
    local function label(frame, text)
        local s = frame:CreateFontString() s.size, s.color = 13, {1, 1, 1, 1} s:SetHeight(20) s.text = text
        function s:GetText() return self.text end
        return s
    end
    local V = {}
    env.MenuVariants = V
    function V.CreateFontString(f) local s = label(f) s:SetPoint("LEFT") f.pending = s end
    function V.CreateHighlight(f) f.highlight = region(f, nil, {.6, .45, 0, .6}) f.highlight:SetAllPoints() f.highlight.layer = "BACKGROUND" f.highlight:Hide() end
    function V.CreateSubmenuArrow(f) f.arrow = region(f, "arrow", {1, .8, .2, 1}) f.arrow:SetPoint("RIGHT") f.arrow:SetSize(16, 16) end
    function V.CreateDivider(f) local t = region(f, nil, {.5, .5, .5, .5}) t:SetPoint("LEFT") t:SetPoint("RIGHT") t:SetHeight(13) end
    local function select(kind)
        return function(text, f, isSelected, data)
            f.leftTexture1 = region(f, "common-dropdown-tick" .. kind, {.35, .33, .3, 1}) f.leftTexture1:SetSize(15, 15) f.leftTexture1:SetPoint("LEFT")
            if isSelected(data) then f.leftTexture2 = region(f, "tick", {1, .82, 0, 1}) f.leftTexture2:SetSize(13, 13) f.leftTexture2:SetPoint("CENTER", f.leftTexture1) end
            f.fontString = label(f, text) f.fontString:SetPoint("LEFT", f.leftTexture1, "RIGHT", 6, 0)
        end
    end
    V.CreateCheckbox, V.CreateRadio = select("square"), select("radial")
    env.MenuStyle1Mixin = {Generate = function(menu)
        local t = region(menu, "common-dropdown-bg", {.02, .02, .02, .92}) t.layer = "BACKGROUND" t:SetPoint("TOPLEFT", -10, 3) t:SetPoint("BOTTOMRIGHT", 10, -3)
    end}
    local fontMethods = {GetTextColor = function(self) return (options.env.unpack or unpack or table.unpack)(self.color or {1, 1, 1, 1}) end}
    env.CreateFont = function() local f = w.widget("Font") for k, v in pairs(fontMethods) do f[k] = v end return f end
    -- entries = {{kind, text, chosen, hover, icon}}. Blizzard's part draws, our hooks run on the guarded frames.
    function w.menu(x, y, width, entries)
        local menu = w.widget("Frame", screen)
        menu:SetSize(width, #entries * 20 + 23) menu:SetPoint("TOPLEFT", x, y)
        function menu:GetRegions() return (unpack or table.unpack)(self.kids) end
        local V2 = {}
        for i, entry in ipairs(entries) do
            local f = w.widget("Button", menu)
            f:SetSize(width - 16, 20) f:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 20)
            function f:GetRegions() return (unpack or table.unpack)(self.kids) end
            f.text2 = entry[2]
            V2[i] = f
            local kind = entry[1]
            if kind ~= "divider" then V.CreateHighlight(f) end
            if kind == "check" then V.CreateCheckbox(entry[2], f, function() return entry[3] end)
            elseif kind == "radio" then V.CreateRadio(entry[2], f, function() return entry[3] end)
            elseif kind == "divider" then V.CreateDivider(f)
            else V.CreateFontString(f) f.fontString = f.pending f.fontString.text = entry[2] if kind == "sub" then V.CreateSubmenuArrow(f) end end
            if entry[4] then f.highlight:Show() end
            if entry[5] then local t = region(f, nil, entry[5]) t:SetSize(16, 16) t:SetPoint("RIGHT") end
        end
        env.MenuStyle1Mixin.Generate(menu)
        return menu, V2
    end
    -- The tracking button beside the map.
    local cluster = w.widget("Frame", screen, nil, "MinimapCluster")
    cluster.Tracking = w.widget("Frame", cluster) cluster.Tracking:SetSize(17, 17) cluster.Tracking:SetPoint("TOPLEFT", 960, -80)
    cluster.Tracking.Button = w.widget("Button", cluster.Tracking) cluster.Tracking.Button:SetSize(17, 17) cluster.Tracking.Button:SetPoint("CENTER")
    local lens = art(cluster.Tracking.Button, "ARTWORK", {.7, .6, .4, 1}) lens:SetAllPoints()
    function cluster.Tracking.Button:GetRegions() return lens end
    -- Chat with its input line.
    local chat = w.widget("ScrollingMessageFrame", screen, nil, "ChatFrame1")
    chat:SetSize(430, 60) chat:SetPoint("TOPLEFT", 60, -230)
    function chat:IsMouseOver() return false end
    local box = w.widget("EditBox", screen, nil, "ChatFrame1EditBox")
    box:SetSize(430, 32) box:SetPoint("TOPLEFT", 60, -300)
    box.focus = true
    function box:HasFocus() return self.focus end
    for i, name in ipairs({"Left", "Right", "Mid"}) do
        for _, kind in ipairs({"", "Focus"}) do
            local t = art(box, kind == "" and "BACKGROUND" or "BORDER", kind == "" and {.05, .05, .05, .8} or {.40, .36, .30, .5}, kind ~= "" and "focus" .. name or nil)
            t:SetSize(32, 26)
            if i == 1 then t:SetPoint("LEFT") elseif i == 2 then t:SetPoint("RIGHT") else t:SetPoint("TOPLEFT", 32, -3) t:SetPoint("BOTTOMRIGHT", -32, 3) end
            env["ChatFrame1EditBox" .. kind .. name] = t
        end
    end
    box.header = box:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    box.header:SetPoint("LEFT", 15, 0) box.header:SetText("Say: Hello there") box.header.color = {1, 1, 1, 1}
    box.headerSuffix = box:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    box.headerSuffix:SetPoint("LEFT", box.header, "RIGHT")
    -- Tooltips: the one of the world and one of the friends list.
    env.GameTooltip = w.widget("GameTooltip", screen, nil, "GameTooltip")
    for i, name in ipairs({"GameTooltip", "FriendsTooltip", "GameTooltipEmbedded"}) do
        local tip = env[name] or w.widget("GameTooltip", screen, nil, name)
        tip:SetSize(230, 66) tip:SetPoint("TOPLEFT", 450 + (i - 1) * 250, -80)
        tip.NineSlice = w.widget("Frame", tip) tip.NineSlice:SetAllPoints(tip)
        art(tip.NineSlice, "BACKGROUND", {.02, .02, .05, .92}):SetAllPoints()
        function tip:IsOwned() return false end
        if i > 1 then tip:Hide() end
    end
    env.GameTooltipHeaderText, env.GameTooltipText, env.GameTooltipTextSmall = w.widget("Font"), w.widget("Font"), w.widget("Font")
    for name, size in pairs({GameTooltipHeaderText = 14, GameTooltipText = 12, GameTooltipTextSmall = 10}) do env[name]:SetFont("Blizzard", size, "") end
    w.widget("StatusBar", env.GameTooltip, nil, "GameTooltipStatusBar"):SetHeight(8)
    env.GameTooltipStatusBar:SetPoint("TOPLEFT", env.GameTooltip, "BOTTOMLEFT", 2, -1)
    env.GameTooltipStatusBar:SetPoint("TOPRIGHT", env.GameTooltip, "BOTTOMRIGHT", -2, -1)
    env.GameTooltipStatusBar.barColor, env.GameTooltipStatusBar.max, env.GameTooltipStatusBar.value = {.1, .8, .1, 1}, 100, 80
    function env.GameTooltipStatusBar:SetStatusBarTexture(file) self.file = file end
    -- Blizzard's tracker in its right column.
    local column = w.widget("Frame", screen, nil, "RightManagedFrameContainer")
    w.widget("Frame", column, nil, "ObjectiveTrackerFrame")
    -- The game menu: red three-part buttons from a pool, border and header with the title. Each opening hands them out anew.
    env.LOG_OUT, env.EXIT_GAME, env.RETURN_TO_GAME = "Log Out", "Exit Game", "Return to Game"
    local game = w.widget("Frame", screen, nil, "GameMenuFrame")
    game:SetSize(256, 550) game:SetPoint("TOPLEFT", 120, -560) game:Hide()
    local function regions(f) return function() local r = {} for _, k in ipairs(f.kids) do if k.kind == "Texture" or k.kind == "FontString" then r[#r + 1] = k end end return unpack0(r) end end
    game.Border = w.widget("Frame", game) game.Border:SetAllPoints(game)
    art(game.Border, "BACKGROUND", {.03, .03, .03, .8}, "Bg", -5):SetPoint("TOPLEFT", 7, -7) game.Border.Bg:SetPoint("BOTTOMRIGHT", -7, 7)
    for _, side in ipairs({{"TOPLEFT", "TOPRIGHT", 256, 7}, {"BOTTOMLEFT", "BOTTOMRIGHT", 256, 7}, {"TOPLEFT", "BOTTOMLEFT", 7, 550}, {"TOPRIGHT", "BOTTOMRIGHT", 7, 550}}) do
        local t = art(game.Border, "OVERLAY", {.36, .25, .15, 1}) t:SetSize(side[3], side[4]) t:SetPoint(side[1])
    end
    game.Border.GetRegions = regions(game.Border)
    game.Header = w.widget("Frame", game) game.Header:SetSize(130, 39) game.Header:SetPoint("TOP", 0, 11)
    art(game.Header, "ARTWORK", {.36, .25, .15, 1}, "LeftBG"):SetSize(32, 39) game.Header.LeftBG:SetPoint("LEFT")
    art(game.Header, "ARTWORK", {.36, .25, .15, 1}, "RightBG"):SetSize(32, 39) game.Header.RightBG:SetPoint("RIGHT")
    art(game.Header, "ARTWORK", {.12, .08, .05, 1}, "CenterBG"):SetSize(66, 33) game.Header.CenterBG:SetPoint("CENTER")
    game.Header.Text = game.Header:CreateFontString() game.Header.Text:SetPoint("TOP", 0, -13) game.Header.Text:SetText("Game Menu") game.Header.Text.color = {1, .82, 0, 1}
    game.pool, game.clicks = {}, {}
    function game:GetChildren() local r = {} for _, k in ipairs(self.kids) do if k.kind == "Frame" or k.kind == "Button" then r[#r + 1] = k end end return unpack0(r) end
    function w.gameMenu(entries, event)
        local y = -48
        for _, b in ipairs(game.pool) do b:Hide() end
        for i, entry in ipairs(entries) do
            if entry == "" then y = y - 20 else
                local n = 0 for k = 1, i do if entries[k] ~= "" then n = n + 1 end end
                local b = game.pool[n]
                if not b then
                    b = w.widget("Button", game) b:SetSize(200, 36)
                    for _, side in ipairs({"Left", "Center", "Right"}) do art(b, "BACKGROUND", {.45, .02, .02, 1}, side) end
                    b.Left:SetSize(20, 30) b.Left:SetPoint("LEFT") b.Right:SetSize(20, 30) b.Right:SetPoint("RIGHT") b.Center:SetSize(160, 30) b.Center:SetPoint("CENTER")
                    b:SetHighlightTexture("Blizzard")
                    game.pool[n] = b
                end
                b:ClearAllPoints() b:SetPoint("TOP", game, "TOP", 0, y) b:SetText(entry)
                b.scripts.OnClick = function() game.clicks[#game.clicks + 1] = entry end
                b:Show() y = y - 36
            end
        end
        if event then if game.scripts.OnEvent then game.scripts.OnEvent(game, "STORE_STATUS_CHANGED") end
        else game:Show() if game.scripts.OnShow then game.scripts.OnShow(game) end end
        return game
    end
    -- Loss of control.
    local loss = w.widget("Frame", screen, nil, "LossOfControlFrame")
    loss:SetSize(256, 58) loss:SetPoint("TOPLEFT", 460, -640)
    art(loss, "BACKGROUND", {0, 0, 0, .6}, "blackBg"):SetAllPoints()
    art(loss, "BACKGROUND", {.9, .05, .05, .8}, "RedLineTop"):SetSize(236, 27) loss.RedLineTop:SetPoint("BOTTOM", loss, "TOP")
    art(loss, "BACKGROUND", {.9, .05, .05, .8}, "RedLineBottom"):SetSize(236, 27) loss.RedLineBottom:SetPoint("TOP", loss, "BOTTOM")
    loss.RedLineBottom:SetTexCoord(0, 1, 1, 0)
    art(loss, "ARTWORK", {.35, .10, .08, 1}, "Icon"):SetSize(48, 48) loss.Icon:SetPoint("CENTER", -70, 0)
    loss.AbilityName = loss:CreateFontString() loss.AbilityName:SetPoint("LEFT", loss, "CENTER", -36, 11) loss.AbilityName:SetText("Stunned") loss.AbilityName.color = {1, .82, 0, 1} loss.AbilityName.size = 20
    loss.time = loss:CreateFontString() loss.time:SetPoint("LEFT", loss, "CENTER", -36, -12) loss.time:SetText("1.6  seconds") loss.time.color = {1, 1, 1, 1} loss.time.size = 18
    -- The parts of UI.Start that meet Blizzard's frames. Units and layout have their own harness (forever_layout.lua).
    function w.start()
        local UI = w.spaces.UI
        -- In the client the font objects exist before Shared/Modules/Fonts.lua loads. Here they came later: let it run first.
        w.fire("PLAYER_ENTERING_WORLD")
        UI.InstallTooltips() UI.StartChat() UI.StartEdges() UI.StartGuide()
        for _ = 1, 3 do w.flush() end
        return UI
    end
    return w
end
