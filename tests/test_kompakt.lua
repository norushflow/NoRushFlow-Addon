-- Aurora Kompakt: settings model (additive, reversible), colours, fonts, command and skin robustness.
local addon = {}
local function load(path, env, ...)
    local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    return chunk(...)
end

-- Model -----------------------------------------------------------------------------------------
load("Shared/Design.lua", setmetatable({}, {__index = _G}), "NoRushFlow", addon)
load("Retail/Modules/Kompakt/Model.lua", setmetatable({}, {__index = _G}), "NoRushFlow", addon)
local Model = assert(addon.KompaktModel)

local ui = {enabled = true, auroraVariant = "dark", blizzardSkin = true, positions = {player = {x = 1, y = 2}},
    groupFrames = false}
local before = {}
for key, value in pairs(ui) do before[key] = value end
-- The compact UI is the only Retail UI: always on, whatever an older version saved.
assert(Model.IsEnabled(ui) and Model.IsEnabled(nil) and Model.IsEnabled({kompakt = "x"}) and Model.IsEnabled({kompakt = {enabled = false}}))
assert(Model.Look(ui) == "kompakt" and Model.Look(nil) == "kompakt" and #Model.LOOKS == 1)
-- Old switch values are only written by SetEnabled and never change any other key.
assert(Model.SetEnabled(ui, true) == true)
assert(ui.kompakt.version == Model.SETTINGS_VERSION)
Model.SetEnabled(ui, false)
assert(Model.IsEnabled(ui), "a saved off switch no longer turns the UI off")
for key, value in pairs(before) do assert(ui[key] == value, "changed: " .. key) end
for key in pairs(ui) do assert(before[key] ~= nil or key == "kompakt", "new key: " .. key) end
assert(Model.SetEnabled(nil, true) == false)

-- Font size: default, clamp, rounding, derived sizes.
assert(Model.FontSize(nil) == 16 and Model.FontSize({}) == 16 and Model.FontSize({kompakt = {fontSize = "x"}}) == 16)
assert(Model.SetFontSize(ui, 3) == 10 and Model.SetFontSize(ui, 99) == 20 and Model.SetFontSize(ui, "13.4") == 13)
assert(Model.SetFontSize(ui, "abc") == nil and Model.FontSize(ui) == 13)
assert(Model.Size(ui, "name") == 13 and Model.Size(ui, "group") == 10 and Model.Size(ui, "cooldown") == 13)
assert(Model.Size(ui, "unknown") == 13)
ui.kompakt = nil

-- Layout builder: derives "Aurora Kompakt" from both shipped layout strings and changes only what the rules say.
local source = assert(io.open("Retail/Modules/Setup/EditLayout.lua")):read("*a")
for _, name in ipairs({"layoutString", "layoutString16x9"}) do
    local template = assert(source:match("local " .. name .. " = %[=%[(.-)%]=%]"), name)
    local built, reason = Model.KompaktLayout(template)
    assert(built, reason)
    local old, new = Model.ParseLayout(template), Model.ParseLayout(built)
    assert(#old.entries == #new.entries and old.version == new.version)
    local touched = {}
    for _, rule in ipairs(Model.Rules) do touched[rule[1] .. "/" .. rule[2]] = rule end
    local changed = 0
    for index, entry in ipairs(old.entries) do
        local rule = touched[entry[1] .. "/" .. entry[2]]
        local different = false
        for field = 1, 10 do
            if entry[field] ~= new.entries[index][field] then different = true end
        end
        if rule then
            changed = changed + 1
            if rule.anchor then
                local result = new.entries[index]
                assert(tonumber(result[4]) == rule.anchor[1] and tonumber(result[5]) == rule.anchor[2]
                    and result[6] == rule.anchor[3] and tonumber(result[7]) == rule.anchor[4] - (rule.alignRight and Model.MINIMAP_RIGHT or 0)
                    and tonumber(result[8]) == rule.anchor[5], "anchor of " .. entry[1] .. "/" .. entry[2])
            end
            for id, value in pairs(rule.settings or {}) do
                assert(Model.GetSetting(new.entries[index], id) == value)
            end
        else
            assert(not different, "untouched record changed: " .. entry[1] .. "/" .. entry[2])
        end
    end
    assert(changed == #Model.Rules, "every rule found its record")
    -- The result is a valid layout of its own and building twice gives the same text.
    assert(Model.KompaktLayout(template) == built)
    assert(Model.ParseLayout(built) and not Model.KompaktLayout("nonsense"))
    -- Other settings of a changed bar stay (here: orientation, rows, icon size, padding).
    for _, id in ipairs({0, 1, 3, 4}) do
        local before = Model.GetSetting(old.entries[1], id)
        assert(before ~= nil and Model.GetSetting(new.entries[1], id) == before, "setting " .. id)
    end
end
-- Keypad order in both shipped Retail layouts, as in Forever: bar 2 above, bar 3 (F and G) below the main bar.
for text in source:gmatch("local layoutString[%w]* = %[=%[(.-)%]=%]") do
    assert(text:find(" 0 1 0 6 0 MainActionBar 0.0 4.0 -1 ", 1, true) and text:find(" 0 2 0 0 6 MainActionBar 0.0 -4.0 -1 ", 1, true))
end
-- The ultrawide layout equals the one adjusted by hand in Edit Mode (export of the current game, header
-- "5 0 51"): every record of that export is reproduced by the rules, only the obsolete system 26 of the
-- shipped string is not in the export.
do
    local export = assert(io.open("tests/data/kompakt-layout-edit-mode.txt")):read("*a"):gsub("%s+$", "")
    local tokens = {}
    for token in export:gmatch("%S+") do tokens[#tokens + 1] = token end
    assert(tokens[1] == "5" and tokens[3] == "51" and (#tokens - 3) % 10 == 0)
    local template = source:match("local layoutString = %[=%[(.-)%]=%]")
    local built = assert(Model.KompaktLayout(template, "ultrawide"))
    local made = {}
    for _, entry in ipairs(Model.ParseLayout(built).entries) do made[entry[1] .. "/" .. entry[2]] = entry end
    local compared = 0
    for slot = 0, 50 do
        local first = 4 + slot * 10
        local key = tokens[first] .. "/" .. tokens[first + 1]
        local ours = made[key]
        assert(ours, "record " .. key)
        for field = 1, 10 do
            local expected = tokens[first + field - 1]
            -- Only difference left: one option of the third cooldown viewer (not part of this preset, and its
            -- settings do not follow the simple key/value pairs of Model.SetSetting), so it keeps the shipped value.
            if key == "20/2" and field == 10 then expected = ours[field] end
            -- The quest tracker is moved in by the minimap's distance from the right edge (deliberate: its right
            -- edge lines up with the minimap's): ultrawide x 1301.3 -> 1285.3.
            if key == "12/-1" and field == 7 then expected = "1285.3" end
            -- Keypad order since 23.12.2026 (zentrale #29): bar 2 above the main bar, bar 3 below it, stance and pet
            -- bar above bar 2. The export still has the older order.
            local place = ({["0/1"] = {"6", "0", "MainActionBar", "0.0", "4.0"}, ["0/2"] = {"0", "6", "MainActionBar", "0.0", "-4.0"},
                ["0/10"] = {"6", "0", "MultiBarBottomLeft", "0.0", "4.0"}, ["0/11"] = {"8", "2", "MultiBarBottomLeft", "0.0", "4.0"}})[key]
            if place and field >= 4 and field <= 8 then expected = place[field - 3] end
            -- Since 26.12.2026 (zentrale #77): bars 1 to 3 with twelve icons, bar 4 upright at the right edge, bar 5 in its former place.
            if key == "0/3" or key == "0/4" then
                expected = ({["0/3"] = {"5", "5", "UIParent", "-5.0", "-77.0", "-1", "#$$$%/&''%(#,$"},
                    ["0/4"] = {"8", "6", "MicroMenuContainer", "-4.0", "0.0", "-1", "##$$%/&%'%(#,$"}})[key][field - 3] or expected
            elseif (key == "0/0" or key == "0/1" or key == "0/2") and field == 10 then expected = expected:gsub("%%%-", "%%/", 1) end
            assert(ours[field] == expected, key .. " field " .. field .. ": " .. tostring(ours[field])
                .. " vs " .. tostring(expected))
        end
        compared = compared + 1
    end
    assert(compared == 51)
    -- Other screens: the same places as edge anchors (no offsets from the centre of an ultrawide).
    local plain = Model.ParseLayout(assert(Model.KompaktLayout(source:match("local layoutString16x9 = %[=%[(.-)%]=%]"))))
    for _, entry in ipairs(plain.entries) do
        if entry[1] == "13" then assert(entry[4] == "8" and entry[7] == "0.0" and entry[8] == "2.0") end
        if entry[1] == "12" then assert(entry[4] == "2" and entry[7] == "-16.0", "tracker in line with the minimap: " .. entry[7]) end
        if entry[1] == "11" then assert(entry[3] == "0" and entry[4] == "5" and entry[7] == "-420.0", "tooltip place on other screens") end
    end
end
-- Tracker: the measured gap between the minimap and its column is added; nonsense values are ignored.
do
    local template = source:match("local layoutString16x9 = %[=%[(.-)%]=%]")
    local function trackerX(opts, kind)
        for _, entry in ipairs(Model.ParseLayout(assert(Model.KompaktLayout(template, kind, opts))).entries) do
            if entry[1] == "12" then return entry[7], entry[8] end
        end
    end
    assert(trackerX({minimapInset = 10}) == "-26.0" and trackerX({minimapInset = 10}, "ultrawide") == "1275.3")
    assert(trackerX({minimapInset = -3}) == "-16.0" and trackerX({minimapInset = 500}) == "-16.0" and trackerX("x") == "-16.0")
    assert(select(2, trackerX({minimapInset = 10})) == "-2.0", "height unchanged")
end
-- Blizzard only rescales right action bars that are in their default position (to the space between minimap
-- and micro menu, which is empty in this layout): none of the right bars, the minimap and the micro menu
-- may be flagged as default, on any screen.
for _, name in ipairs({"layoutString", "layoutString16x9"}) do
    for _, kind in ipairs({"ultrawide", "16x9", nil}) do
        local built = assert(Model.KompaktLayout(source:match("local " .. name .. " = %[=%[(.-)%]=%]"), kind))
        for _, entry in ipairs(Model.ParseLayout(built).entries) do
            local key = entry[1] .. "/" .. entry[2]
            if key == "0/3" or key == "0/4" or key == "2/-1" or key == "13/-1" then
                assert(entry[3] == "0", "not default: " .. key)
            end
        end
    end
end
-- Blizzard's right bar scale (EditModeManager.lua, UpdateRightActionBarPositions): available = top - bottom, where top =
-- (minimap flagged default and its bottom - 10) or the top of the screen, bottom = micro menu top + 24. Default bars get
-- SetScale(available / height) when higher than the space: <= 0 is the "Scale must be > 0" error.
do
    local rightBarHeight = 12 * 45 -- a full bar of 12 icons at the largest size, vertical
    local microTop = 2 + 40       -- micro menu at the bottom edge (bottom right, offset 2) and its height
    for _, screenHeight in ipairs({540, 720, 900, 1080, 1440}) do
        -- Our layout: the minimap is not flagged default, so the top limit is the top of the screen.
        local scale = Model.RightBarScale(screenHeight, microTop + 24, rightBarHeight)
        assert(scale > 0, "scale with the Kompakt layout at " .. screenHeight)
        -- The same space measured as if the minimap stood in its default position but sat at the bottom (an old layout
        -- that flagged it default): the top limit is its bottom edge (56 + 0) - 10.
        local broken = Model.RightBarScale(56 - 10, microTop + 24, rightBarHeight)
        assert(broken <= 0, "an old default flag on the minimap gives a scale <= 0: " .. broken)
    end
    -- The layout built now never carries those default flags (checked per screen kind above); stale copies are found.
    local stale = Model.StaleDefaults({{system = 2, isInDefaultPosition = true}, {system = 0, systemIndex = 3, isInDefaultPosition = false},
        {system = 0, systemIndex = 4, isInDefaultPosition = true}, {system = 12, isInDefaultPosition = true}})
    assert(#stale == 2 and stale[1] == "2/-1" and stale[2] == "0/4", table.concat(stale, ","))
    assert(#Model.StaleDefaults(nil) == 0 and #Model.StaleDefaults({}) == 0)
end
-- A template that lacks a record never gives a half-moved layout.
do
    local template = source:match("local layoutString16x9 = %[=%[(.-)%]=%]")
    local parsed = Model.ParseLayout(template)
    for index, entry in ipairs(parsed.entries) do
        if entry[1] == "13" then table.remove(parsed.entries, index); break end
    end
    local broken = Model.KompaktLayout(Model.FormatLayout(parsed))
    assert(broken == nil, "missing record is refused")
end
assert(Model.Previous(nil) == nil and Model.Previous({}) == nil)
Model.SetPrevious(ui, "Modern")
assert(Model.Previous(ui) == "Modern" and ui.kompakt.previousLayout == "Modern")
ui.kompakt = nil
assert(Model.UnitHeight(16) == Model.RowHeight(16) + 3 + Model.BAR_HEIGHT + 1 + Model.POWER_HEIGHT)

-- Fonts: Fira for Latin and Cyrillic, game font for Korean and Chinese.
assert(Model.UsesFira("roman") and Model.UsesFira("russian"))
assert(not Model.UsesFira("korean") and not Model.UsesFira("simplifiedchinese") and not Model.UsesFira("traditionalchinese"))
assert(Model.AlphabetFor("deDE") == "roman" and Model.AlphabetFor("enGB") == "roman" and Model.AlphabetFor("ruRU") == "russian")
assert(Model.AlphabetFor("koKR") == "korean" and Model.AlphabetFor("zhCN") == "simplifiedchinese"
    and Model.AlphabetFor("zhTW") == "traditionalchinese")
assert(#Model.ALPHABETS == 5)

-- Palette: every accent, rim and text colour is the one of Aurora Gold, also without the skin.
load("Shared/Aurora.lua", setmetatable({}, {__index = _G}), "NoRushFlow", addon)
local gold = addon.AuroraColors("gold")
local function same(a, b) for i = 1, 4 do assert(math.abs(a[i] - b[i]) < 1e-9) end end
local plain, tinted = Model.Palette(nil), Model.Palette(gold)
for _, pal in ipairs({plain, tinted}) do
    same(pal.accent, gold.mint); same(pal.violet, gold.mint); same(pal.channel, gold.info)
    same(pal.empower, gold.amber); same(pal.rim, gold.rim); same(pal.ink, gold.ink); same(pal.muted, gold.muted)
end
assert(gold.mint[1] == 1 and gold.mint[2] == .70 and gold.mint[3] == 0, "Aurora Gold accent")
local red = Model.Palette({mint = {1, 0, 0, 1}, info = {0, 1, 0, 1}, amber = {0, 0, 1, 1}})
assert(red.accent[1] == 1 and red.channel[2] == 1 and red.empower[3] == 1)
for _, key in ipairs({"plate", "bodyFill", "track", "rim", "rimHarm", "ink", "muted", "accent", "violet", "channel", "empower",
    "hostile", "pet", "spark"}) do
    assert(#plain[key] == 4, key)
end
tinted.accent[1] = 0
assert(Model.Palette({mint = {1, 0, 0, 1}}).accent[1] == 1, "palette copies the aurora colours")
local gold2 = Model.Palette(gold)
gold2.accent[1] = 0
assert(gold.mint[1] == 1, "palette is a copy")

-- Core: switch, command, fonts ---------------------------------------------------------------------
local function stub()
    local object
    object = setmetatable({}, {__index = function(_, key)
        if key == "GetFont" then return function() return "Fonts\\x.ttf", 12, "" end end
        if key == "IsShown" then return function() return false end end
        if key == "CreateTexture" or key == "CreateLine" then
            -- Like the client: sublevels outside -8..7 raise an error.
            return function(self, _, _, _, sub)
                assert(sub == nil or (sub >= -8 and sub <= 7), "sublevel must be between -8 and 7: " .. tostring(sub))
                return self
            end
        end
        return function(self, ...) return self end
    end})
    return object
end
local function run(locale, options)
    options = options or {}
    local reloads, messages, families, updates = 0, {}, {}, {}
    local env = setmetatable({
        GetLocale = function() return locale end,
        ReloadUI = function() reloads = reloads + 1 end,
        CreateFont = function() return {SetFont = function() return not options.noFira end} end,
        CreateFontFamily = not options.noFamily and function(name, members) families[name] = members; return stub() end or nil,
        GameFontNormal = {GetFontObjectForAlphabet = function(_, alphabet)
            return {GetFont = function() return "Fonts\\" .. alphabet .. ".ttf", 12, "" end}
        end},
        CreateFrame = function()
            local frame = stub()
            frame.SetScript = function(self, kind, fn)
                if kind == "OnUpdate" then updates[#updates + 1] = fn end
                if kind == "OnEvent" then options.eventHandlers = options.eventHandlers or {}; options.eventHandlers[#options.eventHandlers + 1] = fn end
                return self
            end
            return frame
        end,
        Minimap = options.minimap, MultiBarRight = options.bar4,
        PlayerCastingBarFrame = options.cast, ExpansionLandingPageMinimapButton = options.orb,
        hooksecurefunc = function(object, method, after)
            local original = object[method]
            object[method] = function(self, ...) original(self, ...); after(self, ...) end
        end,
        C_Timer = {After = function(_, fn) options.timers = options.timers or {}; options.timers[#options.timers + 1] = fn end},
        StaticPopupDialogs = {}, StaticPopup_Show = function() end,
        InCombatLockdown = function() return options.combat == true end,
    }, {__index = _G})
    env._G = env -- the code under test looks frames up by name
    for key, value in pairs(options.globals or {}) do env[key] = value end
    local registered = {}
    local nrf = setmetatable({client = "Retail", Register = function(_, component, fn) if component == "UI" then registered[#registered + 1] = fn end end,
        Inline = function(_, english) return english end}, {__index = addon})
    nrf.Inline = function(german, english) return english end
    nrf.KompaktModel = Model
    local asked = {layout = 0}
    nrf.AskReload = function() asked.layout = asked.layout + 1 end
    nrf.ShowDialog = function(...) return env.StaticPopup_Show(...) end
    load("Shared/Aurora.lua", env, "NoRushFlow", nrf)
    load("Retail/Modules/Kompakt/Mondstahl.lua", env, "NoRushFlow", nrf)
    for _, path in ipairs({"Retail/Modules/Kompakt/Core.lua", "Retail/Modules/Kompakt/Shape.lua", "Retail/Modules/Kompakt/Skin.lua"}) do
        load(path, env, "NoRushFlow", nrf)
    end
    local account = {ui = options.ui or {}}
    local fonts = {}
    local calls = {specs = {}, selected = {}, completed = 0}
    local layoutText = not options.noTemplate and assert(io.open("Retail/Modules/Setup/EditLayout.lua")):read("*a")
        :match("local layoutString16x9 = %[=%[(.-)%]=%]") or nil
    local UI = {
        GetEditLayoutTemplate = function() return layoutText end,
        EnableEditLayout = function(spec)
            calls.specs[#calls.specs + 1] = spec
            if options.enableFails then return false end
            if options.previous and spec.remember then spec.remember(options.previous) end
            return true
        end,
        CompleteEditLayoutSetup = function(done) calls.completed = calls.completed + 1; done() end,
        ActiveEditLayoutName = function() return options.activeLayout end,
        SelectEditLayout = function(name) calls.selected[#calls.selected + 1] = name; return true end,
        GetCharacterSettings = function() return calls.character end,
        Style = {Font = function(region) region.styleFallback = true; return region end, Border = function() return {} end,
        WHITE = "white", SetFontFile = function(path) fonts[#fonts + 1] = path end,
        Color = {background = {.075, .075, .075, .94}, border = {.32, .32, .32, .85}, gold = {.94, .94, .94, 1}}}, Public = function() return true end, Message = function(text) messages[#messages + 1] = text end,
        Foreign = function(frame, action) local ok, err = pcall(action, frame); if not ok and os.getenv("NRF_DBG") then print("foreign:", err) end; return ok, err end}
    for _, fn in ipairs(registered) do fn("NoRushFlow", UI, {account = account, character = {}}) end
    calls.character = {}
    return UI, account.ui, {calls = calls, fonts = fonts, asked = asked, reloads = function() return reloads end, messages = messages, families = families, nrf = nrf, popups = env.StaticPopupDialogs, updates = updates, env = env}
end

local UI, saved, probe = run("deDE", {previous = "Modern"})
local K = UI.Kompakt
-- The compact UI is the only Retail UI: always active, even with an old saved "off" or nothing saved.
assert(K and K.active == true and K.ApplySkin ~= nil, "always on: skin installed")
assert(#probe.fonts >= 0 and Model.IsEnabled(saved))
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = false, previousLayout = "Modern"}, auroraVariant = "dark"}})
assert(UI.Kompakt.active == true, "an old saved switch off does not turn the UI off")
assert(saved.kompakt.enabled == false and saved.auroraVariant == "dark" and saved.kompakt.previousLayout == "Modern",
    "old saved values stay as they are")
-- The switch and the look choice are gone.
assert(UI.Kompakt.Switch == nil and UI.Kompakt.ChooseLook == nil and probe.nrf.KompaktSwitch == nil
    and probe.nrf.KompaktChooseLook == nil)
-- `/nrf ui kompakt on` (and `layout`) rebuilds the own layout from the shipped one, then asks for /reload.
UI, saved, probe = run("deDE", {previous = "Modern"})
K = UI.Kompakt
K.Command("layout")
local spec = probe.calls.specs[1]
assert(spec and spec.name == "NoRushFlow" and spec.match("NoRushFlow") and not spec.match("Aurora Kompakt")
    and not spec.match("Modern") and not spec.match("AzerothBuddyUI"), "own layout only: the old setup layout of that name is replaced")
assert(spec.template() and spec.template() == Model.KompaktLayout(UI.GetEditLayoutTemplate()))
assert(probe.calls.completed == 1)
assert(K.LayoutSpec().name == "NoRushFlow")
assert(Model.LAYOUT_NAME == "NoRushFlow" and Model.IsLegacyLayout("Aurora Kompakt") and not Model.IsLegacyLayout("NoRushFlow"))
-- No reload of our own at all (blocked by the client, zentrale #80): the player gets the one button.
assert(probe.reloads() == 0 and probe.asked.layout == 1 and probe.popups.NORUSHFLOW_KOMPAKT_RELOAD == nil)
-- `off` no longer exists: it only prints the help.
UI, saved, probe = run("deDE", {activeLayout = "Aurora Kompakt"})
local before = #probe.messages
UI.Kompakt.Command("off")
assert(#probe.messages == before + 1 and #probe.calls.selected == 0 and #probe.calls.specs == 0 and probe.reloads() == 0)
-- Combat: nothing changes. A layout that cannot be created: no reload.
UI, saved, probe = run("deDE", {combat = true})
local failedCalls = 0
UI.Kompakt.Apply(true, function() failedCalls = failedCalls + 1 end)
assert(failedCalls == 1 and probe.reloads() == 0 and #probe.calls.specs == 0)
UI, saved, probe = run("deDE", {enableFails = true})
UI.Kompakt.Apply(true, function() failedCalls = failedCalls + 1 end)
assert(failedCalls == 2 and probe.reloads() == 0)
-- Unknown screen: the UI still loads, without a layout of its own.
UI, saved, probe = run("deDE", {noTemplate = true})
UI.Kompakt.Apply(true)
assert(probe.reloads() == 0 and #probe.calls.specs == 0 and probe.asked.layout == 1)
UI, saved, probe = run("deDE")
K = UI.Kompakt
K.Command("font 16")
assert(saved.kompakt.fontSize == 16 and probe.reloads() == 0, "font size applies after /reload, no reload by itself")
K.Command("schrift 12")
assert(saved.kompakt.fontSize == 12)
local count = #probe.messages
K.Command("status")
K.Command("unsinn")
assert(#probe.messages == count + 3)
-- Setup builds the same layout spec as the command (the old setup layout is gone).
assert(Model.VariantFor("kompakt") == nil and Model.Look(nil) == "kompakt")

-- Preview with placeholders: only when the preset is on; hides itself again after the timer.
do
    local shown = {}
    local options = {ui = {kompakt = {enabled = true}}}
    UI, saved, probe = run("deDE", options)
    UI.KompaktCastDemo = function(on) shown[#shown + 1] = on and "cast on" or "cast off" end
    UI.RaidTest = function(argument) shown[#shown + 1] = "raid " .. argument end
    UI.Kompakt.Command("test")
    assert(shown[1] == "cast on" and shown[2] == "raid 5" and #options.timers >= 1)
    options.timers[#options.timers]()
    assert(shown[3] == "cast off" and shown[4] == "raid off")
end

-- Active: bar 4 fades with the mouse, the Transmog badge goes under the minimap.
do
    local alpha, over, points = 1, false, {}
    local pointerX, focus, pad = 0, nil, false
    local bar4 = {IsForbidden = function() return false end, IsMouseOver = function() return over end,
        GetAlpha = function() return alpha end, SetAlpha = function(_, value) alpha = value end}
    local badge = {ClearAllPoints = function() points = {} end, SetPoint = function(_, ...) points[#points + 1] = {...} end,
        SetHeight = function() end, SetScale = function() end, GetRegions = function() return end}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, bar4 = bar4, minimap = stub(), globals = {UIParent = stub(),
        GetCursorPosition = function() return pointerX, 0 end,
        GetCurrentKeyBoardFocus = function() return focus end,
        C_GamePad = {IsEnabled = function() return pad end}}})
    probe.nrf.Transmog = {badge = badge}
    assert(probe.nrf.PlaceTransmogBadge == UI.Kompakt.PlaceTransmog)
    UI.Kompakt.PlaceTransmog()
    assert(points[1] and points[1][1] == "TOPLEFT" and points[1][3] == "BOTTOMLEFT" and points[2][1] == "TOPRIGHT"
        and points[2][3] == "BOTTOMRIGHT" and points[1][5] == points[2][5] and points[1][2] == points[2][2],
        "badge as wide as the map, under it, edges in line")
    for _ = 1, 20 do for _, update in ipairs(probe.updates) do update(nil, .06) end end
    assert(alpha == 1, "keyboard only: leave visible until mouse movement")
    local function advance()
        for _=1,20 do for _,update in ipairs(probe.updates) do update(nil, .06) end end
    end
    pointerX = 10
    advance()
    assert(alpha == 0, "faded out away from the bar")
    focus = {}
    advance()
    assert(alpha == 1, "keyboard focus")
    focus, pad = nil, true
    advance()
    assert(alpha == 1, "gamepad")
    pad, saved.alwaysShowSideBars = false, true
    advance()
    assert(alpha == 1, "always visible setting")
    saved.alwaysShowSideBars = nil
    advance()
    assert(alpha == 0, "option can be reversed")
    over = true
    for _ = 1, 10 do for _, update in ipairs(probe.updates) do update(nil, .06) end end
    assert(alpha == 1, "visible under the mouse")
    alpha, over = .65, false
    advance()
    assert(alpha == 0)
    probe.env.GetCursorPosition=nil
    advance()
    assert(alpha == .65, "missing input API restores the original opacity")
    probe.env.GetCursorPosition=function() return 91,0 end
    bar4.IsProtected=function() return true end
    advance()
    assert(alpha == .65, "no changes to protected bars")
end

-- Only the hairline is ours. Keep the native icon, timer and harmful border.
do
    local function part()
        local f={made={}, IsForbidden=function() return false end, IsProtected=function() return false end}
        function f:CreateTexture()
            local t={SetPoint=function() end, SetWidth=function() end, SetHeight=function() end,
                SetColorTexture=function(self,...) self.rgba={...} end}
            self.made[#self.made+1]=t
            return t
        end
        return f
    end
    local micro, buff, harm, secure=part(),part(),part(),part()
    secure.IsProtected=function() return true end
    local icon={SetTexCoord=function() end, SetTexture=function() error("icon replaced") end}
    buff.Icon, harm.Icon, micro.Icon=icon,icon,icon
    local border={SetAlpha=function() error("dispel colour replaced") end}
    harm.Border=border
    UI, saved, probe=run("deDE",{ui={},globals={
        BuffFrame={auraFrames={buff}},DebuffFrame={auraFrames={harm}},
        CharacterMicroButton=micro,AchievementMicroButton=secure}})
    UI.Kompakt.ApplySkin()
    UI.Kompakt.ApplySkin()
    assert(#buff.made==4 and #micro.made==4 and #harm.made==0 and #secure.made==0)
    assert(micro.Icon==icon and buff.Icon==icon and harm.Border==border)
    same(micro.made[1].rgba, UI.Kompakt.pal.rim)
end

-- Active: the tooltip health bar is a thin line inside the lower edge, only for unit tooltips.
do
    local scripts, postCalls = {}, {}
    local function bar()
        local b = {points = {}, alpha = 1, height = nil, Background = stub()}
        b.IsForbidden = function() return false end
        b.ClearAllPoints = function(self) self.points = {} end
        b.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
        b.SetHeight = function(self, h) self.height = h end
        b.SetAlpha = function(self, a) self.alpha = a end
        b.SetFrameLevel = function() end
        return b
    end
    local unit, shown = "mouseover", true
    local tip = {StatusBar = bar()}
    tip.IsForbidden = function() return false end
    tip.GetName = function() return "GameTooltip" end
    tip.IsShown = function() return shown end
    tip.GetUnit = function() if unit then return "Badreal", unit, "guid" end end
    tip.GetFrameLevel = function() return 5 end
    tip.HookScript = function(_, script, fn) scripts[script] = fn end
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, globals = {GameTooltip = tip,
        Enum = {TooltipDataType = {Unit = 2}},
        TooltipDataProcessor = {AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end}}})
    UI.Kompakt.ApplySkin()
    assert(scripts.OnShow and scripts.OnHide and scripts.OnTooltipCleared and postCalls[2], "hooks installed")
    scripts.OnShow(tip)
    local strip = tip.StatusBar
    local a, b = strip.points[1], strip.points[2]
    assert(strip.height == UI.Kompakt.TOOLTIP_BAR_HEIGHT and UI.Kompakt.TOOLTIP_BAR_HEIGHT <= 3, "thin line")
    assert(a[1] == "BOTTOMLEFT" and a[2] == tip and a[3] == "BOTTOMLEFT" and a[4] > 0 and a[5] > 0
        and b[1] == "BOTTOMRIGHT" and b[2] == tip and b[3] == "BOTTOMRIGHT" and b[4] < 0 and b[5] > 0, "inside the tooltip")
    assert(strip.alpha == 1, "visible for a unit")
    -- Item/bag tooltip: no unit, the bar is gone.
    unit = nil
    scripts.OnTooltipCleared(tip)
    assert(strip.alpha == 0, "hidden for item tooltips")
    unit = "mouseover"
    postCalls[2](tip)
    assert(strip.alpha == 1, "unit data shows it again")
    shown = false
    scripts.OnHide(tip)
    assert(strip.alpha == 0, "hidden with the tooltip")
end

-- Active: healing (right) is next to the minimap, damage left of it, bottom-aligned; never moved in combat.
do
    local function meter(shown)
        local m = {points = {}, shown = shown}
        m.ClearAllPoints = function(self) self.points = {} end
        m.SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end
        m.IsShown = function(self) return self.shown end
        return m
    end
    local map, damage, healing = stub(), meter(), meter()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map,
        globals = {AzerothBuddyMeter1 = damage, AzerothBuddyMeter2 = healing}})
    UI.Kompakt.PlaceMeters()
    local h, d = healing.points[1], damage.points[1]
    assert(#healing.points == 1 and h[1] == "BOTTOMRIGHT" and h[2] == map and h[3] == "BOTTOMLEFT" and h[4] == -14 and h[5] == 0,
        "healing: bottom edge on the minimap's bottom edge, 14 px to its left")
    assert(#damage.points == 1 and d[1] == "BOTTOMRIGHT" and d[2] == healing and d[3] == "BOTTOMLEFT" and d[5] == 0,
        "damage left of healing")
    assert(probe.nrf.PlaceMeters == UI.Kompakt.PlaceMeters)
    local c1, c2 = meter(), meter()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map, combat = true,
        globals = {AzerothBuddyMeter1 = c1, AzerothBuddyMeter2 = c2}})
    UI.Kompakt.PlaceMeters()
    assert(#c1.points == 0 and #c2.points == 0, "no anchor change in combat")
end

-- Active: the bag window stands directly left of the minimap; with a meter window open it hangs 8 px above
-- the right (healing) meter window, right edges flush.
do
    local function meter(shown) return {IsShown = function() return shown end} end
    local map = stub()
    local damage, healing = meter(false), meter(false)
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map,
        globals = {AzerothBuddyMeter1 = damage, AzerothBuddyMeter2 = healing}})
    local frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == map and point == "BOTTOMLEFT" and x == -14 and y == 0, "no meter open: left of the minimap")
    damage = meter(true)
    probe.env.AzerothBuddyMeter1 = damage
    frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == healing and point == "TOPRIGHT" and x == 0 and y == 8, "meter open: above the right meter window")
    healing = meter(true)
    probe.env.AzerothBuddyMeter2 = healing
    frame = probe.nrf.KompaktBagAnchor()
    assert(frame == healing)
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, minimap = map})
    frame, point, x, y = probe.nrf.KompaktBagAnchor()
    assert(frame == map and y == 0, "meters not loaded: left of the minimap")
end

-- Chat coverage runs through the real TOC in retail_chat_probe.lua.

-- Active: action slots: icon, selection, highlight, pressed and cooldown all sit on exactly the slot area, the selection is
-- gold; nothing is anchored in combat.
do
    local function texture(atlas)
        local t = {atlas = atlas, points = {}}
        t.IsForbidden = function() return false end
        t.CanChangeProtectedState = function() return true end
        t.GetAtlas = function(self) return self.atlas end
        t.SetAllPoints = function(self, target) self.points = {all = target} end
        t.SetTexture = function(self, file) self.file = file; self.atlas = nil end
        t.SetTexCoord = function() end
        t.SetVertexColor = function() end
        t.SetBlendMode = function(self, mode) self.blend = mode end
        t.SetAlpha = function(self, value) self.alpha = value end
        t.SetColorTexture = function(self, ...) self.color = {...}; self.atlas = nil end
        return t
    end
    local function slotFrame()
        local slot = stub()
        slot.HotKey, slot.Count, slot.Name, slot.SlotArt, slot.SlotBackground, slot.NormalTexture = false, false, false, false, false, false
        slot.SpellHighlightTexture, slot.NewActionTexture, slot.IconMask, slot.chargeCooldown, slot.Cooldown = false, false, false, false, false
        slot.icon, slot.Flash = texture(), texture("flash")
        slot.checked, slot.highlight, slot.pushed = texture("checked"), texture("highlight"), texture("pushed")
        slot.GetCheckedTexture = function(self) return self.checked end
        slot.GetHighlightTexture = function(self) return self.highlight end
        slot.GetPushedTexture = function(self) return self.pushed end
        slot.GetNormalTexture = function() return nil end
        slot.IsForbidden = function() return false end
        slot.CanChangeProtectedState = function() return true end
        slot.cooldown = stub()
        slot.cooldown.points = {}
        slot.cooldown.SetAllPoints = function(self, target) self.points = {all = target} end
        slot.cooldown.SetSwipeTexture = function(self, file) self.swipe = file end
        slot.cooldown.SetUseCircularEdge = function(self, value) self.circular = value end
        slot.GetChecked = function(self) return self.on end
        slot.UpdateState = function() end
        slot.CreateTexture = function() return texture() end
        return slot
    end
    local slot, combatSlot, extra = slotFrame(), slotFrame(), slotFrame()
    extra.style = texture("style")
    -- The riveted frame can also be a plain picture of the button whose file name tells (override skins of the game).
    local rivets = texture()
    rivets.GetObjectType = function() return "Texture" end
    rivets.GetTexture = function() return "Interface\\ExtraButton\\Default" end
    extra.GetRegions = function() return rivets end
    local zoneButton = slotFrame()
    local zone = {Style = texture("style"), IsForbidden = function() return false end}
    zone.SpellButtonContainer = {EnumerateActive = function()
        local done
        return function() if not done then done = true; return zoneButton end end
    end}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, globals = {ActionButton1 = slot, ActionButton2 = combatSlot,
        ExtraActionButton1 = extra, ZoneAbilityFrame = zone}})
    UI.Kompakt.ApplySkin()
    assert(rivets.alpha == 0, "extra button: a picture with ExtraButton in its file name is hidden")
    assert(zone.Style.alpha == 0, "zone ability: the banner of the frame is hidden")
    zone.Style:SetAlpha(1)
    assert(zone.Style.alpha == 0, "zone banner stays hidden")
    assert(zoneButton.icon.points.all == zoneButton and zoneButton.checked.points.all == zoneButton, "zone button: icon and selection fill the slot")
    local lines = {}
    UI.Kompakt.DebugButtons(function(text) lines[#lines + 1] = text end)
    local report = table.concat(lines, "\n")
    assert(report:find("ActionButton: 2 gefunden, 2 mit Skin", 1, true) and report:find("ExtraActionButton1: Skin ja", 1, true)
        and report:find("Skin-Fehler", 1, true), "debug report: " .. report)
    for _, line in ipairs(UI.Kompakt.skinErrors) do
        assert(not (line:find("slot ", 1, true) or line:find("bar ", 1, true) or line:find("extra", 1, true) or line:find("zone", 1, true)),
            "action buttons without skin errors: " .. line)
    end
    -- Extra action button: the riveted frame picture is gone for good, icon and selection fill the slot.
    assert(extra.style.alpha == 0, "extra button frame picture hidden")
    extra.style:SetAlpha(1)
    assert(extra.style.alpha == 0, "stays hidden")
    assert(extra.icon.points.all == extra and extra.checked.points.all == extra, "extra button: icon and selection fill the slot")
    assert(slot.icon.points.all == slot and slot.cooldown.points.all == slot, "icon and cooldown on the slot area")
    assert(slot.cooldown.circular == false and slot.cooldown.swipe and slot.cooldown.swipe:find("WHITE8X8"), "square swipe")
    assert(slot.checked.atlas == nil and slot.checked.points.all == slot and slot.checked.color[1] == 1 and slot.checked.color[2] == 1 and slot.checked.color[3] == 1
        and slot.checked.color[4] <= .2, "selection: quiet neutral lightening on the slot, no gold")
    assert(slot.highlight.points.all == slot and slot.highlight.blend == "ADD" and slot.pushed.points.all == slot, "highlight and pressed fill the slot")
    -- The pet bar sets the selection to full alpha; the faintness must survive that.
    slot.checked:SetAlpha(1)
    assert(slot.checked.color[4] <= .2, "pet bar: selection stays faint at alpha 1")
    -- Blizzard puts its picture back: the next state update fixes it (out of combat only).
    slot.checked.atlas = "checked"; slot.checked.points = {}
    slot.on = true
    slot:UpdateState()
    assert(slot.checked.points.all == slot, "refitted after a state update")
    -- Zentrale #13: the client updates the state of all 96 buttons several times a second. No new tables per button.
    do
        local function quiet() end
        for _, part in ipairs({slot.icon, slot.checked, slot.highlight, slot.pushed, slot.Flash, slot.cooldown}) do
            part.SetAllPoints, part.SetColorTexture, part.SetBlendMode = quiet, quiet, quiet
        end
        if jit then jit.off() end
        slot:UpdateState()
        collectgarbage() collectgarbage("stop")
        local size = collectgarbage("count")
        for _ = 1, 1000 do slot:UpdateState() end
        local grown = collectgarbage("count") - size
        collectgarbage("restart")
        assert(grown < 20, "state update leaves memory behind: " .. grown .. " KB for 1,000 updates")
        for _, part in ipairs({slot.icon, slot.checked, slot.highlight, slot.pushed, slot.Flash}) do
            part.SetAllPoints = function(self, target) self.points = {all = target} end
        end
    end
    probe.env.InCombatLockdown = function() return true end
    slot.checked.atlas = "checked"; slot.checked.points = {}
    slot:UpdateState()
    assert(slot.checked.points.all == nil, "nothing anchored in combat")
end

-- A blank role must keep the same height as a visible tank or healer mark.
-- Scope the source check to the shared builder for real and preview cards.
do
    local file = assert(io.open("Retail/Modules/UnitFrames/Units.lua", "r"))
    local source = file:read("*a")
    file:close()
    local block = source:match("function UI%.CreateRaidCard%(.-\nend")
    assert(block and block:find('frame.role:SetHeight(row)', 1, true) and block:find('frame.name:SetHeight(row)', 1, true)
        and block:find('frame.role:SetJustifyV("MIDDLE")', 1, true) and block:find('frame.name:SetJustifyV("MIDDLE")', 1, true)
        and block:find('SetPoint("LEFT", frame.role, "RIGHT"', 1, true), "raid card: name row has a fixed height")
end

-- Hand offset of the group column and the raid grid: `/nrf ui kompakt gruppe`. Parsing, storing, combat lock.
do
    local P = Model.ParseGroupCommand
    local function same(action, x, y) return action and action.x == x and action.y == y end
    assert(P("", 5, 6).show, "no argument shows the numbers")
    assert(same(P("reset", 5, 6), -60, 0) and same(P("auto", 5, 6), -60, 0), "reset goes back to the default (60 left)")
    assert(same(P("20 -5", 0, 0), 20, -5), "absolute x y, negative stays absolute")
    assert(same(P("+20 +5", 10, 10), 30, 15) and same(P("+20 0", 10, 10), 30, 0), "+ adds to the current offset, plain numbers set")
    assert(same(P("links 20", 0, 0), -20, 0) and same(P("rechts", 0, 0), 10, 0) and same(P("hoch 7", 3, 3), 3, 10)
        and same(P("runter 4", 3, 3), 3, -1) and same(P("left 5", 0, 0), -5, 0), "nudges: left/right/up/down")
    assert(same(P("99999 0", 0, 0), Model.GROUP_OFFSET_LIMIT, 0), "limited")
    assert(P("viel zu viel", 0, 0) == nil and P("links x", 0, 0) == nil, "bad input is not understood")
    local ui = {}
    local dx, dy = Model.GroupOffset(ui)
    assert(dx == -60 and dy == 0, "default: 60 to the left, as fine-tuned in the game")
    -- Anchor x of the column = one card step left of the player bar plus the offset: -87 - 60 = -147 by default, and
    -- the same position for a stored -60 (no double effect, no migration needed), shifted exactly for others.
    local step = Model.CARD_WIDTH + Model.CARD_GAP
    local function anchorX(settings) return -step + (Model.GroupOffset(settings)) end
    assert(anchorX({}) == -147 and anchorX({kompakt = {groupOffsetX = -60, groupOffsetY = 0}}) == -147, "stored -60 = default: same place")
    assert(anchorX({kompakt = {groupOffsetX = -30}}) == -117 and anchorX({kompakt = {groupOffsetX = 0}}) == -87, "other values keep their place")
    Model.SetGroupOffset(ui, 12.4, -3)
    local x, y = Model.GroupOffset(ui)
    assert(x == 12 and y == -3 and ui.kompakt.groupOffsetX == 12, "stored additively")
    Model.SetGroupOffset(ui, -60, 0)
    assert(ui.kompakt.groupOffsetX == nil and ui.kompakt.groupOffsetY == nil, "the default is not stored")
    -- The command: applied at once outside combat, right after combat otherwise.
    local options = {ui = {kompakt = {enabled = true}}}
    local UI2, saved2, probe2 = run("deDE", options)
    local applied = 0
    UI2.ApplyLayout = function() applied = applied + 1 end
    UI2.started = true
    UI2.Kompakt.Command("gruppe rechts 80")
    assert(saved2.kompakt.groupOffsetX == 20 and applied == 1, "right 80 from the default -60 = 20, applied")
    UI2.Kompakt.Command("gruppe hoch 5")
    assert(saved2.kompakt.groupOffsetX == 20 and saved2.kompakt.groupOffsetY == 5 and applied == 2, "up 5 on top")
    UI2.Kompakt.Command("gruppe +10 +5")
    assert(saved2.kompakt.groupOffsetX == 30 and saved2.kompakt.groupOffsetY == 10 and applied == 3, "relative")
    options.combat = true
    UI2.Kompakt.Command("gruppe 15 0")
    assert(saved2.kompakt.groupOffsetX == 15 and applied == 3, "in combat: stored, not applied")
    options.combat = false
    for _, handler in ipairs(options.eventHandlers or {}) do pcall(handler) end
    assert(applied == 4, "after combat: applied once (" .. applied .. ")")
    for _, handler in ipairs(options.eventHandlers or {}) do pcall(handler) end
    assert(applied == 4, "not applied twice")
    UI2.Kompakt.Command("gruppe reset")
    assert(saved2.kompakt.groupOffsetX == nil and saved2.kompakt.groupOffsetY == nil and applied == 5, "reset applied, back to the default")
    -- The raid grid hangs from the group column's corner, so it uses the same offset.
    local file = assert(io.open("Retail/Modules/UnitFrames/Units.lua", "r"))
    local source = file:read("*a")
    file:close()
    assert(source:find("GroupOffset(uiDB)", 1, true) and source:find('UI.raidAnchor:SetPoint("TOPRIGHT", UI.group, "BOTTOMLEFT", UI.GroupCell.width', 1, true),
        "group and raid share the anchor")
    -- Without an offset the anchor is the one of v1.3.0-beta.2: one card column left of the player bar, 66 above it.
    assert(source:find('"BOTTOMLEFT", -UI.GroupCell.stepX + offsetX, 66 + offsetY, UI.player, "TOPLEFT"', 1, true), "anchor of beta.2 plus offset")
    assert(not source:find("BossStrip", 1, true) and not Model.GroupShift, "no boss timeline measurement any more")
end

-- Active: the fold marks of the quest tracker (container and sections): the game's pictures stay invisible, a drawn
-- minus/plus takes their place and follows the folded state.
do
    local function picture()
        local t = {alpha = 1}
        t.SetAlpha = function(self, value) self.alpha = value end
        t.SetVertexColor = function(self, ...) self.color = {...} end
        t.SetTexture = function(self, file) self.file = file end
        t.SetSize, t.SetPoint = function() end, function() end
        t.SetColorTexture = function(self, ...) self.rgb = {...} end
        t.SetHeight, t.SetAllPoints = function() end, function() end
        t.SetWidth = t.SetHeight
        t.GetAtlas = function(self) return self.atlas end
        t.SetSnapToPixelGrid, t.SetTexelSnappingBias = function() end, function() end
        return t
    end
    local function toggleButton(atlas)
        local button = {normal = picture(), pushed = picture(), highlight = picture(), made = {}, scripts = {}}
        button.normal.atlas = atlas
        button.GetNormalTexture = function(self) return self.normal end
        button.GetPushedTexture = function(self) return self.pushed end
        button.GetHighlightTexture = function(self) return self.highlight end
        button.CreateTexture = function(self) local t = picture(); self.made[#self.made + 1] = t; return t end
        button.HookScript = function(self, script, fn) self.scripts[script] = fn end
        button.IsForbidden = function() return false end
        return button
    end
    local function header(button)
        local head = {MinimizeButton = button, IsForbidden = function() return false end}
        head.layers = {}
        head.CreateTexture = function(self)
            self.layers[#self.layers+1]=picture()
            return self.layers[#self.layers]
        end
        head.SetCollapsed = function() end
        return head
    end
    local containerButton, moduleButton = toggleButton("ui-questtrackerbutton-collapse-all"), toggleButton("ui-questtrackerbutton-secondary-expand")
    local containerHead, moduleHead = header(containerButton), header(moduleButton)
    local tracker = {Header = containerHead, modules = {{Header = moduleHead}}, IsForbidden = function() return false end}
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, globals = {ObjectiveTrackerFrame = tracker}})
    UI.Kompakt.ApplySkin()
    local function glyphOf(button)
        for _, t in ipairs(button.made) do if t.file and t.file:find("Glyph-", 1, true) then return t end end
    end
    for _, button in ipairs({containerButton, moduleButton}) do
        assert(button.normal.alpha == 0 and button.pushed.alpha == 0 and button.highlight.alpha == 0, "the game's fold pictures are invisible")
    end
    UI.Kompakt.ApplySkin()
    assert(#containerHead.layers==5 and #moduleHead.layers==2, "outer cap once; one plate and rule for each heading")
    same(moduleHead.layers[1].rgb, UI.Kompakt.pal.section)
    same(containerHead.layers[1].rgb, UI.Kompakt.pal.header)
    same(moduleHead.layers[2].rgb, UI.Kompakt.pal.rim)
    local containerGlyph, moduleGlyph = glyphOf(containerButton), glyphOf(moduleButton)
    assert(containerGlyph and containerGlyph.file:find("Glyph-minus", 1, true), "container: open -> minus")
    assert(moduleGlyph and moduleGlyph.file:find("Glyph-plus", 1, true), "section starting folded -> plus")
    containerHead:SetCollapsed(true)
    assert(containerGlyph.file:find("Glyph-plus", 1, true), "folding switches to plus")
    containerHead:SetCollapsed(false)
    assert(containerGlyph.file:find("Glyph-minus", 1, true), "unfolding switches back to minus")
    containerButton.scripts.OnEnter()
    assert(containerGlyph.color[4] == 1, "brighter under the mouse")
    containerButton.scripts.OnLeave()
    assert(containerGlyph.color[4] < 1, "back to normal")
    UI.Kompakt.ApplySkin()
    local count = 0
    for _, t in ipairs(containerButton.made) do if t.file then count = count + 1 end end
    assert(count == 1, "the glyph is built once")
end

-- Chat coverage runs through the real TOC in retail_chat_probe.lua.

-- Active: Blizzard's own cast bar and the landing page orb stay invisible (alpha locked), and come
-- back untouched when the preset is off.
do
    local function frame()
        local object = {alpha = 1, mouse = true}
        object.IsForbidden = function() return false end
        object.SetAlpha = function(self, value) self.alpha = value end
        object.EnableMouse = function(self, value) self.mouse = value end
        return object
    end
    local cast, orb = frame(), frame()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, cast = cast, orb = orb})
    UI.MinimapBar = {IsEnabled = function() return true end}
    UI.Kompakt.ApplySkin()
    assert(cast.alpha == 0 and orb.alpha == 0 and orb.mouse == false and cast.mouse == true)
    cast:SetAlpha(1) -- the game fades its bar in during a cast
    assert(cast.alpha == 0, "alpha locked")
    -- Without the button bar the orb is the only way to the landing page: left alone.
    orb = frame()
    UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, orb = orb})
    UI.MinimapBar = {IsEnabled = function() return false end}
    UI.Kompakt.ApplySkin()
    assert(orb.alpha == 1 and orb.mouse == true)
end

-- Active: font family per alphabet, plain fallbacks, skin survives missing Blizzard frames.
UI, saved, probe = run("ruRU", {ui = {kompakt = {enabled = true}}})
K = UI.Kompakt
same(K.pal.accent, {181/255,197/255,210/255,1})
same(K.pal.rim, {65/255,76/255,89/255,1})
same(UI.Style.Color.border, K.pal.rim)
same(K.pal.violet, gold.mint); same(K.pal.channel, gold.info); same(K.pal.empower, gold.amber)
assert(K.active and K.Size("name") == 16 and K.Size("group") == 13)
local region = stub()
assert(K.Font(region, 14, "") == region)
assert(K.FontName(14, "OUTLINE") == "NoRushFlowKompakt14OUTLINE" and K.FontName(14, "OUTLINE") == K.FontName(14, "OUTLINE"))
local members = probe.families.NoRushFlowKompakt14OUTLINE
assert(#members == 5)
for _, member in ipairs(members) do
    assert(member.height == 14 and member.flags == "OUTLINE")
    if member.alphabet == "roman" or member.alphabet == "russian" then
        assert(member.file:find("FiraSansCondensed", 1, true), member.alphabet)
    else
        assert(member.file == "Fonts\\" .. member.alphabet .. ".ttf", "stock font for " .. member.alphabet)
    end
end
assert(K.FontFile() and K.FontFile():find("Fira", 1, true))
assert(#probe.fonts == 1 and probe.fonts[1] == K.FontFile(), "HUD font follows the preset")
same(UI.Style.Color.background, {18/255, 25/255, 34/255, .94})
same(UI.Style.Color.gold, K.pal.ink)
same(UI.Style.Color.danger, K.pal.danger)
same(UI.Style.Color.warning, K.pal.warning)
K.ApplySkin() -- no Blizzard frames in this environment: must neither raise nor change anything
K.StyleLayout()

UI, saved, probe = run("koKR", {ui = {kompakt = {enabled = true}}})
assert(UI.Kompakt.FontFile() == nil and #probe.fonts == 0, "Korean client keeps its own font for plain texts")

-- No font family API, or Fira missing: central HUD font, never an error.
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, noFamily = true})
local text = stub()
UI.Kompakt.Font(text, 12, "")
assert(UI.Kompakt.FontName(12, "") == nil)
UI, saved, probe = run("deDE", {ui = {kompakt = {enabled = true}}, noFira = true})
text = stub()
UI.Kompakt.Font(text, 12, "")
assert(text.styleFallback and UI.Kompakt.FontFile() == nil and UI.Kompakt.FontName(12, "") == nil)

print("test_kompakt: ok")

-- Zentrale #28: the target's cast bar and the target of target keep a clear gap.
do
    local function text(path) local file=assert(io.open(path,"r")) local body=file:read("*a") file:close() return body end
    local height=tonumber(text("Retail/Modules/Castbars.lua"):match("KOMPAKT_HEIGHT, KOMPAKT_TRACK = (%d+)"))
    local gap=tonumber(text("Retail/Modules/HUD/Layout.lua"):match('UI%.targetCast, "BOTTOM", UI%.target, "TOP", 0, (%d+)'))
    local tot=tonumber(text("Retail/Modules/UnitFrames/Units.lua"):match('UI%.targettarget:SetPoint%("BOTTOMRIGHT", UI%.target, "TOPRIGHT", 0, (%d+)'))
    assert(tot-gap-height>=6,"target of target overlaps the cast bar")
end
