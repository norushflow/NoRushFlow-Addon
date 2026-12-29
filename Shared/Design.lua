local _, Project = ...
-- One source for both clients (zentrale #42): the colours, the frame colour and the font of the NoRushFlow look.
-- Retail draws with them (Kompakt/Mondstahl.lua), Forever with its design set to "gemeinsam" (Forever/Modules/Menu/Design.lua).
local Design = {FONT = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\FiraSansCondensed-Medium.ttf"}
Project.Design = Design

local function rgba(hex, alpha)
    return {math.floor(hex / 65536) / 255, math.floor(hex / 256) % 256 / 255, hex % 256 / 255, alpha or 1}
end

-- Stable public roles, new tables on every call. Historical names are aliases for decoration only.
-- Use the semantic roles explicitly for a warning, a buff or a spell.
function Design.Roles()
    local T = {
        night = rgba(0x121922, .94), petrol = rgba(0x121922, .94), plate = rgba(0x121922, .97),
        header = rgba(0x1D2732), surface = rgba(0x232F3B), raised = rgba(0x2D3B4A), active = rgba(0x38495B),
        inset = rgba(0x101720, .97), insetTop = rgba(0x101720, .97), sunken = rgba(0x0B0D10),
        rim = rgba(0x414C59), rimSoft = rgba(0x414C59, .74), rimBright = rgba(0xB5C5D2),
        ink = rgba(0xE8EBEE), muted = rgba(0xB6C0CA), glyph = rgba(0xB6C0CA), disabled = rgba(0x929FAA),
        focus = rgba(0xB5C5D2), shadow = rgba(0x0B0D10, .48), highlight = rgba(0xB5C5D2, .12),
        success = rgba(0xADD873), warning = rgba(0xF8BE59), danger = rgba(0xFF8D85), info = rgba(0x7CC3FF),
        debuff = rgba(0xF59D7A), offline = rgba(0xABB0B8), hostile = {.86, .34, .32, 1},
        neutral = {1, .70, 0, 1}, cast = {1, .70, 0, 1}, channel = {.86, .78, .55, 1}, empower = {1, .70, 0, 1},
    }
    T.mint, T.amber, T.ember, T.frost = T.focus, T.ink, T.muted, T.focus
    T.button, T.hover, T.selected, T.track = T.surface, T.raised, T.active, T.sunken
    return T
end
