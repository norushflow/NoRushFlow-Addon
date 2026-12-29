local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF, config = ...
local RETAIL = Project.client == "Retail" -- the same menu with the options of Retail (zentrale #52)
-- The menu of the Forever look (zentrale #42): labels on the left, choices on the right, a gold line under the active one.
-- It saves the same values as the earlier menu (MenuTabs.lua, MenuUIOptions.lua), which "bisher" still opens.
local WIDTH, EDGE = 445, 25
local INNER = WIDTH - 2 * EDGE
local MUTED, TEXT = {.773, .737, .663, 1}, {.898, .867, .796, 1}
local RULE, GOLD = {.902, .839, .698, .16}, {.843, .725, .494, 1}
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

local function size(text)
    local width = text.GetStringWidth and text:GetStringWidth()
    return type(width) == "number" and math.ceil(width) or 0
end
-- Longer translations: smaller type first, then the text is cut off.
local function squeeze(style, text, points, room)
    while size(text) > room and points > 12 do
        points = points - 1
        style.Face(text, points)
    end
    if size(text) > room then text:SetWidth(room) end
end

local function rule(parent, y, color, width)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", EDGE, y)
    t:SetSize(width or INNER, 1)
    t:SetColorTexture(unpack(color))
    return t
end

-- A word that can be clicked. The whole height of its row reacts.
local function word(parent, style, text, points, height, click)
    local b = CreateFrame("Button", nil, parent)
    local label = style.Label(b, points, MUTED)
    label:SetPoint("CENTER")
    b.caption = label
    if b.SetFontString then b:SetFontString(label) end
    function b:Write(value)
        self:SetText(value)
        label:SetText(value)
    end
    b:Write(text)
    b:SetSize(math.max(18, size(label) + 4), height)
    local line = b:CreateTexture(nil, "OVERLAY")
    line:SetColorTexture(unpack(GOLD))
    line:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
    line:SetPoint("TOPRIGHT", label, "BOTTOMRIGHT", 0, -2)
    line:SetHeight(1.5)
    line:Hide()
    b.line = line
    function b:Choose(on)
        self.chosen = on and true or false
        line:SetShown(self.chosen)
        label:SetTextColor(unpack(self.chosen and style.look.ink or MUTED))
    end
    b:SetScript("OnEnter", function() label:SetTextColor(unpack(style.look.gold)) end)
    b:SetScript("OnLeave", function() label:SetTextColor(unpack(b.chosen and style.look.ink or MUTED)) end)
    b:SetScript("OnClick", click)
    return b
end

-- One row. choices: {text, click} from left to right. Returns the buttons; the label takes the room that is left.
local function row(parent, style, y, text, choices, options)
    options = options or {}
    local height = options.height or 33
    local points = options.points or 17
    local label = style.Label(parent, points, options.color or TEXT)
    label:SetPoint("LEFT", parent, "TOPLEFT", EDGE, y - height / 2)
    label:SetText(text)
    local buttons, x = {label = label}, WIDTH - EDGE
    for i = #choices, 1, -1 do
        local b = word(parent, style, choices[i][1], 17, height, choices[i][2])
        b:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + 2, y)
        x = x - b:GetWidth() + 4 - (options.gap or 25)
        buttons[i] = b
    end
    local room, note = x - EDGE, nil
    if options.note then
        note = style.Label(parent, 14.5, style.look.dim)
        note:SetText(options.note)
        note:SetPoint("LEFT", label, "RIGHT", 8, -1)
        -- No room for the remark: the tooltip-free short row matters more, the message after a click repeats it.
        if size(label) + size(note) + 8 > room then note:Hide() else room = room - size(note) - 8 end
    end
    squeeze(style, label, points, room)
    return buttons
end

local function switch(parent, style, y, text, get, set, note, points)
    local buttons
    local function show()
        local on = get()
        buttons[1]:Choose(on)
        buttons[2]:Choose(not on)
    end
    local function click(on) return function() set(on) show() end end
    buttons = row(parent, style, y, text, {{tr("An", "On"), click(true)}, {NRF.L["Aus"], click(false)}}, {note = note, points = points})
    show()
    return buttons
end

local function heading(parent, style, y, text)
    local label = style.Label(parent, 20)
    label:SetPoint("TOPLEFT", EDGE, y)
    label:SetText(text)
end

local function paragraph(parent, style, y, text)
    local label = style.Label(parent, 15, style.look.dim)
    label:SetPoint("TOPLEFT", EDGE, y)
    label:SetWidth(INNER)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetText(text)
    local height = label.GetStringHeight and label:GetStringHeight()
    return type(height) == "number" and height > 0 and math.ceil(height) or 18
end

-- A line of the menu that opens something: the whole row reacts.
local function link(parent, style, y, text, click, width, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or INNER, 32)
    b:SetPoint("TOPLEFT", EDGE, y)
    local label = style.Label(b, 17)
    label:SetPoint("LEFT")
    if b.SetFontString then b:SetFontString(label) end
    b:SetText(text)
    label:SetText(text)
    label:SetJustifyH("LEFT")
    squeeze(style, label, 17, (width or INNER) - 24)
    local sign = style.look.Shape(b, icon or "Open", icon and 15 or 12, {.792, .722, .569, 1})
    sign:SetPoint("RIGHT")
    b:SetScript("OnEnter", function() label:SetTextColor(unpack(style.look.gold)) end)
    b:SetScript("OnLeave", function() label:SetTextColor(unpack(style.look.ink)) end)
    b:SetScript("OnClick", click)
    return b
end

local function calm() -- false and a message in combat
    if not InCombatLockdown() then return true end
    NRF.Message(NRF.L["Bitte das Kampfende abwarten."])
end

local function buildOptions(page, style)
    local L, ui = NRF.L, config.account.ui
    local body = CreateFrame("Frame", nil, page)
    body:SetAllPoints(page)
    local after = tr("nach /reload", "after /reload")
    local y = -21
    heading(body, style, y, tr("Anzeige", "Display"))
    y = y - 32
    body.groups = switch(body, style, y, tr("Gruppen- und Raidfenster", "Group and raid frames"),
        function() return ui.groupFrames ~= false end, function(on)
            ui.groupFrames = on
            NRF.Message(L["Gruppenfenster gespeichert. Mit /reload anwenden."])
        end)
    y = y - 33
    -- Raid preview: the sizes, steps of five, off.
    local count, raid
    local function preview(wanted)
        SlashCmdList.NORUSHFLOW("ui raidtest " .. (wanted or "off"))
        if InCombatLockdown() then return end
        count = wanted
        for i, number in ipairs({5, 10, 20}) do raid[i]:Choose(count == number) end
        local other = count and count ~= 5 and count ~= 10 and count ~= 20
        raid.label:SetText(other and (L["Raidtest"] .. ": " .. count) or L["Raidtest"])
    end
    raid = row(body, style, y, L["Raidtest"], {
        {"5", function() preview(5) end}, {"10", function() preview(10) end}, {"20", function() preview(20) end},
        {"-", function() preview(math.max(5, (count or 10) - 5)) end}, {"+", function() preview(math.min(40, (count or 0) + 5)) end},
        {L["Aus"], function() preview(nil) end}}, {gap = 18})
    body.raid = raid
    y = y - 33
    -- Quest list: works without Zygor; its compact card stays a mode of its own while the guide is active.
    local tracker = Project.ForeverQuests
    if tracker then
        local choice
        local function show()
            choice[1]:Choose(tracker.own())
            choice[2]:Choose(not tracker.own())
        end
        local function choose(own) return function() tracker.choose(own) show() end end
        choice = row(body, style, y, tr("Questtracker", "Quest tracker"), {{"NoRushFlow", choose(true)}, {"Blizzard", choose(false)}})
        body:SetScript("OnShow", show)
        show()
        body.quests = choice
        y = y - 33
    end
    -- The guide NoRushFlow works with: every click takes the next loaded one.
    local guides = Project.GuideChoice
    if guides and guides.Offered() then
        local choice
        local function show()
            local b = choice[1]
            b:Write(guides.Text())
            b:SetWidth(math.max(18, size(b.caption) + 4))
        end
        choice = row(body, style, y, "Guide", {{guides.Text(), function()
            if guides.Next() then guides.Announce() end
        end}}, {note = tr("alle Charaktere", "all characters")})
        guides.OnChange(show)
        body.guide = choice
        y = y - 33
    end
    -- Own bag window: automatic, on unless Baganator or Syndicator is loaded.
    config.account.bags = type(config.account.bags) == "table" and config.account.bags or {}
    local bags = config.account.bags
    body.bags = switch(body, style, y, tr("Taschenfenster", "Bag window"), function()
        local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
        return bags.enabled == true or (bags.enabled == nil and not (loaded and (loaded("Baganator") or loaded("Syndicator"))))
    end, function(on) bags.enabled = on end, after)
    y = y - 33
    if not RETAIL then
    body.minimapBar = switch(body, style, y, tr("Minimap-Knopfleiste", "Minimap button bar"),
        function() return ui.minimapBar ~= false end, function(on) ui.minimapBar = on end, after)
    y = y - 33
    end
    -- Retail has this switch in its own list below.
    local space = not RETAIL and Project.QuestSpace
    if space then
        body.questSpace = switch(body, style, y, tr("Leertaste für Quests", "Space bar for quests"), space.IsEnabled, space.SetEnabled)
        y = y - 33
    end
    if RETAIL then
        -- The options only Retail has. Both ways of saving are the ones of the earlier menu (Retail/Modules/Menu/MenuUIOptions.lua).
        local function option(key, title, checked, apply)
            local state = checked and true or false
            body[key] = switch(body, style, y, title, function() return state end, function(on)
                if apply then
                    if not apply(on) then return end
                else ui[key] = on end
                state = on
            end, nil, 14)
            for _, b in ipairs(body[key]) do b.title = title end
            y = y - 33
        end
        option("keepLayout", L["Layout nach Spec-Wechsel wiederherstellen"], ui.keepLayout ~= false)
        option("hideBags", L["Taschenleiste unten rechts ausblenden"], ui.hideBags ~= false, function(on)
            ui.hideBags = on
            if NRF.RefreshBagBar then NRF.RefreshBagBar() end
            return true
        end)
        option("alwaysShowSideBars", L["Mikromenü und Seitenleiste immer zeigen"], ui.alwaysShowSideBars == true)
        if Project.SetRetailGuide then
            option("compactGuide", L["Zygor im Questtracker anzeigen"], ui.compactGuide ~= false, Project.SetRetailGuide)
        end
        if Project.RetailUtilityOptions then
            Project.RetailUtilityOptions(option, setmetatable({}, {__index = function(_, key)
                return {SetEnabled = function(_, on)
                    for _, b in ipairs(body[key]) do b:SetEnabled(on) end
                    body[key].label:SetAlpha(on and 1 or .45)
                end}
            end}))
        end
    end
    if Project.SetForeverToasts then
        body.toasts = switch(body, style, y, tr("Battle.net-Pop-ups", "Battle.net pop-ups"),
            function() return ui.blizzardToasts == true end, function(on)
                if not Project.SetForeverToasts(on) then
                    NRF.Message(GetLocale() == "deDE" and "Blizzard-Pop-ups konnten nicht geändert werden."
                        or "Could not change Blizzard pop-ups.")
                end
            end)
        y = y - 33
    end
    local design
    local function pick(kind)
        return function()
            ui.design = kind
            design[1]:Choose(kind ~= "classic")
            design[2]:Choose(kind == "classic")
            NRF.Message(tr("Design gespeichert. Mit /reload anwenden.", "Design saved. Apply it with /reload."))
        end
    end
    design = row(body, style, y, tr("Design", "Design"), {{tr("gemeinsam", "shared"), pick(nil)}, {tr("bisher", "previous"), pick("classic")}})
    design[1]:Choose(ui.design ~= "classic")
    design[2]:Choose(ui.design == "classic")
    body.design = design
    y = y - 33
    if Project.UnitClassColor then
    row(body, style, y, tr("Klassenfarbe", "Class color"), {})
    local color = Project.UnitClassColor("player")
    local sample = body:CreateTexture(nil, "ARTWORK")
    sample:SetSize(64, 5)
    sample:SetPoint("RIGHT", body, "TOPLEFT", WIDTH - EDGE, y - 17)
    if color then sample:SetColorTexture(color.r, color.g, color.b) else sample:Hide() end
    y = y - 33
    end

    local cooldowns = Project.ForeverCooldowns
    if cooldowns then
        heading(body, style, y - 16, tr("Abklingzeiten", "Cooldowns"))
        y = y - 48
        local choice = row(body, style, y, tr("Fähigkeiten", "Abilities"), {
            {tr("Automatisch", "Automatic"), function() cooldowns.choose(cooldowns.mode() == "auto" and "own" or "auto") end},
            {tr("Belegung anzeigen", "Show abilities"), function(self) if cooldowns.mode() ~= "off" then cooldowns.details(self) end end}})
        y = y - 33
        local function paint()
            local mode = cooldowns.mode()
            choice[1]:Write(mode == "own" and tr("Eigene Belegung", "My layout") or tr("Automatisch", "Automatic"))
            choice[1]:Choose(mode ~= "off")
            choice[2]:SetAlpha(mode == "off" and .45 or 1)
        end
        cooldowns.watch(paint)
        paint()
        body.abilities = choice
    end

    heading(body, style, y - 16, tr("Ton", "Sound"))
    y = y - 48
    local volume
    local function percent() return math.floor(tonumber(Project.PresetValue(ui, "Sound_MasterVolume", "0.65")) * 100 + .5) end
    local function set(value)
        ui.presetVolume = value
        volume[2]:Write(percent() .. "%")
    end
    volume = row(body, style, y, tr("Gesamtlautstärke", "Master volume"), {
        {"-", function() set(math.max(0, percent() - 5)) end}, {"100%", nil}, {"+", function() set(math.min(100, percent() + 5)) end},
        {tr("Standard", "Default"), function() set(nil) end}})
    volume[2]:EnableMouse(false)
    volume[2].caption:SetTextColor(unpack(style.look.ink))
    volume[2]:Write(percent() .. "%")
    body.volume = volume
    page.options = body
    y = y - 33
    y = y - 2 - paragraph(body, style, y - 2, tr("Wirkt, wenn du das Preset übernimmst.", "Takes effect when you apply the preset."))
    return -y
end

local function buildModules(page, style, panel)
    local L, y = NRF.L, -12
    for _, entry in ipairs(NRF.modules) do
        local function open()
            if entry.key == "bars" then panel.SelectTab("bars") else NRF.OpenModule(entry) end
        end
        local suffix = entry.key == "meters" and L[" ein / aus"] or ""
        local name = entry.key == "bars" and NRF.Bars.title or entry.name .. suffix
        local choice = switch(page, style, y, "", function() return NRF.db.enabled[entry.key] and true or false end, function(on)
            NRF.db.enabled[entry.key] = on
            if entry.key == "bars" and NRF.loaded.bars and not on then NRF.Bars.Enable(false) end
            NRF.Message(L["Modulauswahl gespeichert. Mit /reload anwenden."])
        end)
        local room = INNER - choice[1]:GetWidth() - choice[2]:GetWidth() - 25 - 20
        if entry.key == "consumables" then
            local lock = NRF.CreateConsumablesLock(page, NRF.consumablesEditing, function()
                if NRF.loaded.consumables then SlashCmdList.NRFCONSUMABLES() else open() end
            end)
            lock:SetPoint("TOPLEFT", EDGE + room - 26, y - 4)
            NRF.consumablesMenuLock = lock
            room = room - 34
        end
        link(page, style, y, name, open, room)
        y = y - 33
    end
    if NRF.BuildGatherMenu then
        local gather = NRF.BuildGatherMenu(page)
        gather:SetPoint("TOPLEFT", EDGE, y - 10)
        y = y - 46
    end
    return -y
end

local function buildBars(page, style, panel)
    local y = -12
    if NRF.loaded.bars then
        NRF.Bars.menuButton = link(page, style, y, NRF.Bars.title, function() NRF.Bars.Open() end)
        link(page, style, y - 33, NRF.Bars.legacyTitle, function() NRF.Bars.Open(true) end)
        y = y - 76
        return -y + paragraph(page, style, y, NRF.Bars.help)
    end
    local height = paragraph(page, style, y, NRF.L["Modul aktivieren und die Oberfläche neu laden."])
    link(page, style, y - height - 8, tr("Module", "Modules"), function() panel.SelectTab("modules") end)
    return -y + height + 41
end

-- Left of the minimap and its buffs, below the top edge; small screens keep the window inside.
local function corner(height, scale)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    return -math.min(449, math.max(20, w * .157)) / scale, -math.min(67, math.max(20, h - height * scale - 20)) / scale
end
-- Another page of the same menu: at the place where the menu stands, also after the player moved it.
function NRF.DockToMenu(frame, width, height)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = math.min(1, (w - 20) / width, (h - 20) / height)
    local x, y = corner(height, scale)
    local menu = NRF.panel
    local right, top = menu and menu.GetRight and menu:GetRight(), menu and menu.GetTop and menu:GetTop()
    if right and top then
        local by = menu:GetScale()
        right, top = math.max(width * scale + 10, right * by), math.max(height * scale + 10, top * by)
        x, y = (math.min(w - 10, right) - w) / scale, (math.min(h - 10, top) - h) / scale
    end
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)
end

function NRF.BuildLookPanel()
    local style, L = NRF.Style.lookStyle or NRF.Style, NRF.L
    local look = style.look
    local panel = CreateFrame("Frame", RETAIL and "AzerothBuddyPanel" or "ForeverbuddyPanel", UIParent, "BackdropTemplate")
    panel.lookWindow = true -- buttons inside need no ground of their own
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    local ground = panel:CreateTexture(nil, "BACKGROUND", nil, -6)
    ground:SetAllPoints(panel)
    look.Gradient(ground, "VERTICAL", {.055, .059, .047, .87}, {.118, .11, .08, .84})
    local side = panel:CreateTexture(nil, "BORDER")
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    side:SetWidth(1)
    side:SetColorTexture(.91, .8, .553, .33)

    local logo = Project.SetMenuLogo(panel, 30)
    logo:ClearAllPoints()
    logo:SetPoint("CENTER", panel, "TOPLEFT", EDGE + 13, -38)
    local title = style.Label(panel, 25)
    title:SetPoint("LEFT", panel, "TOPLEFT", EDGE + 38, -37)
    title:SetText("NoRushFlow")
    local client = style.Label(panel, 14, look.dim)
    client:SetPoint("LEFT", title, "RIGHT", 13, -4)
    client:SetText(RETAIL and "R E T A I L" or "F O R E V E R")
    local close = CreateFrame("Button", nil, panel)
    close:SetSize(34, 34)
    close:SetPoint("CENTER", panel, "TOPRIGHT", -EDGE - 7, -38)
    local cross = look.Shape(close, "Close", 18, look.linen)
    cross:SetPoint("CENTER")
    close:SetScript("OnEnter", function() cross:SetVertexColor(unpack(look.gold)) end)
    close:SetScript("OnLeave", function() cross:SetVertexColor(unpack(look.linen)) end)
    close:SetScript("OnClick", function() panel:Hide() end)

    -- A legacy UI owns the HUD settings: then there is no page for them.
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local options = type(config.account.ui) == "table" and not (loaded and loaded(RETAIL and "AzerothBuddyUI" or "Foreverbuddyui"))
    local tabs, order = {}, {"modules", "bars"}
    if options then order[3] = "ui" end
    local names = {modules = tr("Module", "Modules"), bars = L["Aktionsleisten"], ui = L["UI-Optionen"]}
    local total, points = 0, 18
    for _, key in ipairs(order) do
        local page = CreateFrame("Frame", nil, panel)
        page:SetPoint("TOPLEFT", 0, -112)
        page:SetPoint("RIGHT")
        tabs[key] = {page = page, button = word(panel, style, names[key], points, 38, function() panel.SelectTab(key) end)}
        total = total + tabs[key].button:GetWidth()
    end
    while total > INNER - 24 and points > 12 do
        points, total = points - 1, 0
        for _, key in ipairs(order) do
            local b = tabs[key].button
            style.Face(b.caption, points)
            b:SetWidth(size(b.caption) + 4)
            total = total + b:GetWidth()
        end
    end
    local x, gap = EDGE - 2, (INNER + 4 - total) / math.max(1, #order - 1)
    rule(panel, -112, RULE)
    for _, key in ipairs(order) do
        local b = tabs[key].button
        b:SetPoint("TOPLEFT", x, -74)
        b.line:ClearAllPoints()
        b.line:SetPoint("BOTTOMLEFT", 2, -1)
        b.line:SetPoint("BOTTOMRIGHT", -2, -1)
        b.line:SetHeight(2)
        x = x + b:GetWidth() + gap
    end
    function panel.SelectTab(key)
        if not tabs[key] then return end
        for name, tab in pairs(tabs) do
            tab.page:SetShown(name == key)
            tab.button:Choose(name == key)
        end
    end

    local height = math.max(buildModules(tabs.modules.page, style, panel), buildBars(tabs.bars.page, style, panel),
        options and buildOptions(tabs.ui.page, style) or 0)
    for _, tab in pairs(tabs) do tab.page:SetHeight(height) end
    local y = -112 - height - 17
    rule(panel, y, RULE)
    y = y - 11
    if options then
        link(panel, style, y, tr("Setup öffnen", "Open setup"), function()
            if not calm() then return end
            panel:Hide()
            SlashCmdList.NORUSHFLOW("setup")
        end)
        y = y - 32
    end
    -- Second entry point next to the spellbook tab: opens the spellbook with the rotation editor.
    link(panel, style, y, L["Rotation öffnen"], function()
        if not calm() then return end
        panel:Hide()
        local open = function() SlashCmdList.NORUSHFLOW("rotation") end
        -- Retail: let Blizzard finish closing the menu before the spellbook opens.
        if RETAIL and C_Timer and C_Timer.After then C_Timer.After(.1, open) else open() end
    end)
    if not RETAIL then -- Retail refuses a reload from our buttons (zentrale #80).
        y = y - 32
        link(panel, style, y, L["Oberfläche neu laden"], function() if calm() then ReloadUI() end end, nil, "Reload")
    end
    total = math.ceil(-y + 32 + 18)
    panel:SetSize(WIDTH, total)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = w > 40 and h > 40 and math.min(1, (w - 40) / WIDTH, (h - 40) / total) or 1
    panel:SetScale(scale)
    panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", corner(total, scale))
    panel.SelectTab("modules")
    return panel
end
end)
