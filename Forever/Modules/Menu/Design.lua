local _, Project = ...
local RETAIL = Project.client == "Retail" -- the same look, asked for by Retail/Modules/Kompakt/Look.lua (zentrale #52)
if not RETAIL and Project.client ~= "Forever" then return end
-- The design of Forever: "gemeinsam" shares the font and the colour roles of Shared/Design.lua in warm tones and draws
-- the HUD with Project.ForeverLook, "bisher" keeps the earlier Forever look (account.ui.design = "classic"). Menu/Style.lua stays as it is, BuddyRotation derives its style from it.
local unpack = unpack or table.unpack
local create, asian = Project.CreateForeverStyle, {koKR = true, zhCN = true, zhTW = true}
local function copy(c, alpha) return {c[1], c[2], c[3], alpha or c[4]} end

local base = create("NoRushFlow", "Guide")
local Color = base.Color
-- Other add-ons (NoRushFlow_GetDesign) keep reading the Forever values in both settings.
for key, c in pairs(Project.ForeverColors or {}) do Project.ForeverColors[key] = copy(c) end

-- Zygor's card, arrow and window were approved in the game: their own colours and font, independent of the design.
local Guide = setmetatable({Color = {}}, {__index = base})
if not RETAIL then Project.GuideStyle = Guide end
for key, c in pairs(Color) do Guide.Color[key] = copy(c) end
function Guide.Text(parent, role, color, flags)
    local heading = role == "title" or role == "heading"
    return base.Text(parent, role, color or (heading and Guide.Color.gold or Guide.Color.text), flags)
end
-- The factory's own Icon paints with the current design.
function Guide.Icon(button)
    button.styleSelection = false
    local background = button:CreateTexture(nil, "BACKGROUND", nil, -5)
    background:SetAllPoints(button)
    base.BarTexture(background)
    background:SetVertexColor(unpack(Guide.Color.button))
    base.Border(button, Guide.Color.bronze, "OVERLAY", 2)
    if not button:GetHighlightTexture() then
        button:SetHighlightTexture(base.WHITE, "ADD")
        local highlight = button:GetHighlightTexture()
        if highlight then highlight:SetVertexColor(unpack(Guide.Color.highlight)) end
    end
    return button
end

-- Roles whose meaning must stay visible when gold becomes plain text, and the fixed tones of the HUD.
local extra = {
    accent = copy(Color.gold), warning = copy(Color.gold), cast = copy(Color.gold), neutral = copy(Color.gold),
    xp = copy(Color.gold), xpStart = {.93, .66, .32, 1}, xpSpark = {1, .95, .80, .9},
    pushed = {.16, .27, .27, 1}, off = {.08, .12, .13, 1},
    mapEdge = {.043, .071, .078, .96}, rule = {1, .85, .55, .42}, veil = {.03, .07, .09, 1},
    plate = {.03, .07, .08, .84}, plateRim = {.025, .055, .065, .95},
    slot = {.025, .055, .065, .42}, slotEdge = {.39, .44, .42, .46}, cellEdge = {.75, .84, .83, .16},
}
for key, c in pairs(extra) do Color[key] = c end

local function rgb(hex, alpha)
    return {math.floor(hex / 65536) / 255, math.floor(hex / 256) % 256 / 255, hex % 256 / 255, alpha or 1}
end

-- The Forever look (zentrale #42, the approved draft "Spielansicht"): names and values float over a thin life line, gold only
-- for progress and choice. The HUD modules read it as Style.look; with "bisher" that is nil and they draw as before.
local GOLD = 0xF3CF86
local MEDIA = "Interface\\AddOns\\NoRushFlow\\Forever\\Media\\"
local Look = {
    FACE = MEDIA .. "OpenSans-Semibold.ttf", MEDIA = MEDIA,
    ink = rgb(0xFFF9ED), linen = rgb(0xE2D7BE), dim = rgb(0xBBAF99), gold = rgb(GOLD), readout = rgb(0xC1DFED),
    warn = rgb(0xFFCF74), urgent = rgb(0xFF9378), down = rgb(0xD4CBBD), sign = rgb(0xECD7A8),
    track = rgb(0x151510, .79), tick = rgb(0xFFF9E2, .42), shade = rgb(0x0D0D09, .59), field = rgb(0x0B0B09, .68),
    raidField = rgb(0x0E0E0B, .81), edge = rgb(0xE9D8BB, .24), base = rgb(0xEAE2C3, .14),
    -- The bars carry no text. The colours of the draft, and tones of the same strength for what it does not show.
    hostile = rgb(0xE0604F), neutral = rgb(0xF0B93E), friendly = rgb(0x6FCB9A), other = rgb(0xB9AE91),
    mana = rgb(0x87C5E0), heal = rgb(0xD9F0B8, .60),
    cast = rgb(0xF3C471), channel = rgb(0xA8D183), empower = rgb(0xF08C6C), locked = rgb(0x93A2AE), spark = rgb(0xFFDF97),
    Class = {
        WARRIOR = 0xD3AA7A, PALADIN = 0xED9FB5, HUNTER = 0xADCD87, ROGUE = 0xEADA83, PRIEST = 0xE7DFD0,
        SHAMAN = 0x7CAACC, MAGE = 0x89CCD9, WARLOCK = 0xA9A0D4, DRUID = 0xE2A56D,
    },
}
for token, hex in pairs(Look.Class) do
    local c = rgb(hex)
    Look.Class[token] = {r = c[1], g = c[2], b = c[3]}
end

function Look.Gradient(texture, direction, from, to)
    if texture.SetGradient and CreateColor then
        texture:SetColorTexture(1, 1, 1, 1)
        texture:SetGradient(direction, CreateColor(unpack(from)), CreateColor(unpack(to)))
    else
        texture:SetColorTexture(from[1], from[2], from[3], (from[4] + to[4]) / 2)
    end
end

-- One of the drawn shapes, tinted.
function Look.Shape(parent, name, size, color, layer, sub)
    local t = parent:CreateTexture(nil, layer or "OVERLAY", nil, sub)
    t:SetTexture(MEDIA .. "Look" .. name .. ".tga")
    t:SetVertexColor(unpack(color))
    t:SetSize(size, size)
    return t
end

-- The soft dark ground behind text. It reaches past the frame by x and y and lies below everything else.
function Look.Ground(parent, name, color, x, y, below)
    local t = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetTexture(MEDIA .. "Look" .. name .. ".tga")
    t:SetVertexColor(unpack(color))
    t:SetPoint("TOPLEFT", -x, y)
    t:SetPoint("BOTTOMRIGHT", x, -(below or y))
    return t
end

local function shared()
    local T = Project.Design.Roles()
    -- The menu palette: the shared roles in the warm tones.
    for key, c in pairs({
        night = rgb(0x0A0A07, .94), petrol = rgb(0x0A0A07, .94), plate = rgb(0x0A0A07, .97), header = rgb(0x1C1A12),
        surface = rgb(0x26231A), raised = rgb(0x332F22), active = rgb(0x443D2A), inset = rgb(0x0E0D09, .94),
        insetTop = rgb(0x0E0D09, .94), sunken = rgb(0x070705), rim = rgb(0x6E6547), rimSoft = rgb(0x6E6547, .74),
        rimBright = rgb(0xCDB070), ink = rgb(0xFAF6E9), muted = rgb(0xD3CBB4), glyph = rgb(0xD3CBB4),
        disabled = rgb(0x9A927C), focus = rgb(0xCDB070), shadow = rgb(0x070705, .48), highlight = rgb(0xCDB070, .14),
        info = rgb(0x5AA9E6),
    }) do T[key] = c end
    T.mint, T.amber, T.ember, T.frost = T.focus, T.ink, T.muted, T.focus
    T.button, T.hover, T.selected, T.track = T.surface, T.raised, T.active, T.sunken
    return {
        background = T.night, header = T.header, inset = T.inset, border = T.rim, bronze = T.rim,
        text = T.ink, muted = T.muted, gold = T.ink, disabled = T.disabled, button = T.button,
        highlight = T.highlight, selected = T.focus, success = T.success, danger = T.danger, info = T.info,
        accent = T.focus, warning = T.warning, cast = T.cast, neutral = T.neutral, xp = T.focus, xpStart = T.focus,
        xpSpark = copy(T.ink, .9), pushed = T.active, off = T.inset, mapEdge = copy(T.sunken, .96),
        rule = T.rimSoft, veil = copy(T.night, 1), plate = copy(T.night, .84), plateRim = copy(T.sunken, .95),
        slot = rgb(0x0A0A07, .38), slotEdge = copy(T.rim), cellEdge = copy(T.rim, .55),
    }, T
end

local function write(target, colors)
    for key, c in pairs(colors) do
        local t = target[key]
        if t then t[1], t[2], t[3], t[4] = unpack(c) else target[key] = copy(c) end
    end
end

-- Once, from Bootstrap: the saved choice is known and no window exists yet. Reads the settings only.
function Project.ApplyForeverDesign(ui, locale)
    if type(ui) == "table" and ui.design == "classic" then return end
    local colors, roles = shared()
    write(Color, colors)
    Color.mint, Color.amber = copy(roles.mint), copy(roles.amber) -- were the same tables as success and gold
    -- Retail keeps the shared palette for its unit frames, cast bars and action bars.
    local palette = RETAIL and Project.AuroraColors("aurora") or Project.AuroraMenu({Color = Color}).Palette
    write(palette, roles)
    Project.foreverPalette = palette
    -- Fira has no Korean or Chinese letters: these clients keep the game font.
    if not RETAIL and not asian[locale] then Project.PresetFontFile = Project.Design.FONT end
    Project.foreverDesign, Project.ForeverLook = "shared", Look
    Look.faceFile = not asian[locale] and Look.FACE or nil
    if Project.ForeverLookKit then Project.ForeverLookKit.Install() end
end

-- The factory for the HUD and the menu. The sizes stay; only the font file and the two fixed button tones change.
function Project.CreateForeverStyle(addonName, component)
    local style = create(addonName, component)
    if Project.foreverDesign ~= "shared" then return style end
    style.look = Look
    local font, button, file, checked = style.Font, style.Button, Project.PresetFontFile, false
    local sizes, probe = {}, {}
    function probe:SetFont(_, size) self.size = size return true end
    function style.Font(region, role, flags, color)
        if not region or not file then return font(region, role, flags, color) end
        role, flags = role or "body", flags or ""
        if not checked then
            -- Probe the font once. Without the file everything stays with the Forever font.
            local ok, loaded = pcall(region.SetFont, region, file, 13, flags)
            checked = true
            if not ok or loaded == false then
                file = nil
                return font(region, role, flags, color)
            end
        end
        if not sizes[role] then
            font(probe, role)
            sizes[role] = probe.size
        end
        region:SetFont(file, sizes[role], flags)
        if color then region:SetTextColor(unpack(color)) end
        return region
    end
    -- The face of the units, casts, groups and the menu. Without its file, or in Korean and Chinese, the normal face stays.
    local face, tried = Look.faceFile, false
    function style.Face(region, size, color, flags)
        if not region then return end
        if face then
            local ok, loaded = true, true
            if tried then region:SetFont(face, size, flags or "")
            else
                tried = true
                ok, loaded = pcall(region.SetFont, region, face, size, flags or "")
            end
            if ok and loaded ~= false then
                if color then region:SetTextColor(unpack(color)) end
                return region
            end
            face = nil
        end
        return style.Font(region, size, flags, color)
    end
    -- Light text without an outline: the shadow and the ground behind it keep it readable.
    function style.Label(parent, size, color)
        local text = style.Face(parent:CreateFontString(nil, "OVERLAY"), size, color or Look.ink)
        text:SetShadowColor(.06, .055, .03, 1)
        text:SetShadowOffset(1, -1)
        text:SetWordWrap(false)
        return text
    end
    -- Text that keeps its own width up to a limit, so that the next sign can follow it. A restricted width takes the limit.
    function style.Fit(text, limit)
        text:SetWidth(0)
        local width = text:GetStringWidth()
        if (issecretvalue and issecretvalue(width)) or type(width) ~= "number" or width > limit then width = limit end
        text:SetWidth(math.ceil(width))
    end
    function style.Button(b)
        button(b)
        for method, c in pairs({GetPushedTexture = Color.pushed, GetDisabledTexture = Color.off}) do
            local texture = b[method] and b[method](b)
            if texture and type(texture) ~= "function" then texture:SetVertexColor(c[1], c[2], c[3]) end
        end
        return b
    end
    style.lookName = component
    if Project.ForeverLookKit then Project.ForeverLookKit.Dress(style) end
    return style
end
