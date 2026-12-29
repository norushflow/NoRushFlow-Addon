-- Smoke test for Retail/Modules/Skin/Blizzard.lua with permissive frame mocks:
-- skinning must not raise, and the merchant must switch to 20 items per page with widened frame.
local unpack = unpack or table.unpack
local function mock(name, props)
    local obj = props or {}
    obj.name = name
    local methods = {
        GetName = function(self) return self.name end,
        GetChildren = function(self) return unpack(self.children or {}) end,
        GetRegions = function() return end,
        IsObjectType = function(self, t) return self.types and self.types[t] or t == "Frame" end,
        IsForbidden = function() return false end, IsProtected = function() return false end,
        IsShown = function() return true end, GetWidth = function(self) return self.width or 100 end,
        SetWidth = function(self, w) self.width = w end,
        GetLeft = function() return 10 end, GetRight = function(self) return self.right or 170 end,
        GetPoint = function() return "TOPLEFT", nil, "BOTTOMLEFT", 0, -8 end,
        SetPoint = function(self, ...) self.points = (self.points or 0) + 1 end,
        HookScript = function(self, event, fn) self.scripts = self.scripts or {}; self.scripts[event] = fn end,
        GetNormalTexture = function() end, GetCheckedTexture = function() end,
        CreateTexture = function() return mock("tex") end, CreateLine = function() return mock("line") end, CreateFontString = function() return mock("fs") end,
        Hide = function(self) self.hidden = true end, Show = function(self) self.hidden = false end,
    }
    return setmetatable(obj, {__index = function(_, key)
        if methods[key] then return methods[key] end
        for _, verb in ipairs({"Set", "Get", "Register", "Unregister", "Clear", "Create", "Add", "Enable", "Is", "Disable"}) do
            if type(key) == "string" and key:sub(1, #verb) == verb then return function() end end
        end
        return nil
    end})
end

local env = setmetatable({}, {__index = _G})
env._G, env.unpack = env, unpack
env.InCombatLockdown = function() return false end
env.CreateFrame = function(_, name, parent)
    local f = mock(name); if name then env[name] = f end; return f
end
env.hooksecurefunc = function(name, fn) env["hook_" .. name] = fn end
env.CreateFont = function() return mock("font") end
env.GetLocale = function() return "deDE" end
env.MERCHANT_ITEMS_PER_PAGE = 10
local merchantItems = 18
env.GetMerchantNumItems = function() return merchantItems end
env.MerchantFrame = mock("MerchantFrame", {width = 336, selectedTab = 1, children = {}})
for i = 1, 12 do env["MerchantItem" .. i] = mock("MerchantItem" .. i) end
env.MerchantFrame_Update = function() end
env.CharacterFrame = mock("CharacterFrame", {children = {mock("CharacterFrameCloseButton", {types = {Button = true}}),
    mock("Tab", {types = {Button = true}, Left = mock("l"), Middle = mock("m"), Right = mock("r")})}})

local loader
local NRF = {Register = function(_, _, fn) loader = fn end}
local function load(path)
    local chunk = assert(loadfile(path, "t", env) or loadfile(path))
    if setfenv then setfenv(chunk, env) end
    chunk("NoRushFlow", NRF)
end
load("Shared/Aurora.lua")
assert(NRF.SetAuroraVariant("gold") == "gold" and NRF.SetAuroraVariant("dark") == "dark" and NRF.SetAuroraVariant("nonsense") == "aurora")

local base = {Spacing = {inset = 12}, Color = {}, WHITE = "x"}
local function pass() return mock("r") end
for _, key in ipairs({"Border", "Divider", "Text", "Font", "Button", "Window", "Inset", "Close", "Check", "Select"}) do
    base[key] = function(a) return a end
end
base.Border = function() return {} end
-- Errors inside foreign-frame calls must fail the test: a swallowed error means "nothing is skinned".
base.Window = function(frame) frame.windowed = true; return frame end
local UI = {Style = base, Public = function() return true end,
    Foreign = function(frame, fn)
        local ok, err = pcall(fn, frame)
        if not ok then error(err, 0) end
        return true
    end}
local config = {account = {ui = {}}}
env.hooksecurefunc = env.hooksecurefunc
local chunk = loadfile("Retail/Modules/Skin/Blizzard.lua")
if setfenv then setfenv(chunk, env) end
chunk("NoRushFlow", NRF)
loader("NoRushFlow", UI, config)
assert(UI.BlizzardSkin, "module did not load")
UI.BlizzardSkin.Apply()
UI.BlizzardSkin.SetupMerchant()
assert(env.MERCHANT_ITEMS_PER_PAGE == 20, "merchant page size")
assert(env.MerchantItem20)
env.hook_MerchantFrame_Update()
assert(env.MerchantItem11.points and env.MerchantItem11.points > 0)
assert(env.MerchantFrame.width > 336, "merchant frame widened")
merchantItems = 8
env.MerchantFrame.selectedTab = 1
env.hook_MerchantFrame_Update()
assert(env.MerchantFrame.width == 336, "few items keep the normal width")
env.MerchantFrame.selectedTab = 2
env.hook_MerchantFrame_Update()
assert(env.MerchantFrame.width == 336 and env.MerchantItem20.hidden, "buyback restores layout")
env.CharacterFrame.scripts.OnShow(env.CharacterFrame)
assert(env.CharacterFrame.auroraWindow, "CharacterFrame was not skinned")
-- The talent window gets no fills behind its art; other deep windows keep them.
do
    local backed, faded = {}, {}
    local function window(name)
        local texture = mock("art", {types = {Texture = true}, width = 800})
        texture.IsObjectType = function(_, kind) return kind == "Texture" end
        texture.GetAtlas = function() return "spec-background" end
        texture.GetHeight = function() return 400 end
        texture.SetAlpha = function(_, value) if value == 0 then faded[name] = true end end
        texture.GetDrawLayer = function() return "BACKGROUND", 0 end
        texture.GetParent = function() return {CreateTexture = function() backed[name] = true; return mock("fill") end} end
        env[name] = mock(name, {children = {}, GetRegions = function() return texture end})
    end
    window("PlayerSpellsFrame")
    window("ProfessionsFrame")
    UI.BlizzardSkin.Apply()
    assert(faded.PlayerSpellsFrame and faded.ProfessionsFrame, "art must still be hidden")
    assert(not backed.PlayerSpellsFrame, "no fills around the talent window")
    assert(backed.ProfessionsFrame, "other windows keep their fills")
end
-- Icon CheckButtons (side tabs, profession buttons) must not get the small check box.
do
    local function iconButton(name, key)
        local checkedTexture = {SetAlpha = function() end, GetAtlas = function() return "checkbuttonhilight" end}
        return mock(name, {types = {Button = true, CheckButton = true}, [key] = mock("icon"),
            GetCheckedTexture = function() return checkedTexture end})
    end
    local tab, profession = iconButton("Tab", "Icon"), iconButton("Profession", "IconTexture")
    local faded
    local bevel = {SetAlpha = function(_, value) faded = value == 0 end,
        GetAtlas = function() return "spellbook-skilllinetab" end}
    tab.GetRegions = function() return bevel end
    local box = iconButton("CheckBox", "Text")
    local checks, icons = {}, {}
    local style = NRF.AuroraMenu(base)
    local ownCheck, ownIcon = style.Check, style.Icon
    style.Check = function(button) checks[button.name] = true; return button end
    style.Icon = function(button) icons[button.name] = true; return button end
    env.TaxiFrame = mock("TaxiFrame", {children = {tab, profession, box}})
    UI.BlizzardSkin.Apply()
    style.Check, style.Icon = ownCheck, ownIcon
    assert(icons.Tab and icons.Profession, "icon buttons get the icon plate")
    assert(not checks.Tab and not checks.Profession, "icon buttons are not check boxes")
    assert(checks.CheckBox, "real check boxes stay check boxes")
    assert(faded, "side tab bevel is hidden")
end
print("blizzard skin smoke test pass")
-- zentrale #52: themed quest parchment, Adventure Guide tutorials, dungeon invitation.
do
    local function fontString(r, g, b)
        local s = mock("fs", {color = {r, g, b, 1}})
        s.IsObjectType = function(_, kind) return kind == "FontString" end
        s.GetTextColor = function(self) return unpack(self.color) end
        s.SetTextColor = function(self, ...) self.color = {...} end
        return s
    end
    local function art(atlas)
        local t = mock("art", {width = 300, atlas = atlas, alpha = 1})
        t.IsObjectType = function(_, kind) return kind == "Texture" end
        t.GetAtlas = function(self) return self.atlas end
        t.GetHeight = function() return 400 end
        t.GetDrawLayer = function() return "BACKGROUND", 0 end
        t.GetParent = function() return mock("parent") end
        t.SetAlpha = function(self, value) self.alpha = value end
        t.SetVertexColor = function(self, ...) self.tint = {...} end
        return t
    end
    local seal = art(nil)
    env.QuestFrame = mock("QuestFrame", {children = {}, GetRegions = function() return seal end})
    UI.BlizzardSkin.Apply()
    assert(seal.alpha == 1, "a texture without a picture stays untouched")
    seal.atlas = "QuestBG-Primal"
    env.QuestFrame.scripts.OnShow(env.QuestFrame)
    assert(seal.alpha == 0, "the parchment of a themed quest is faded once it has its picture")

    local page = {Header = fontString(.28, .02, .02), Description = fontString(.28, .02, .02), Divider = art("divider")}
    local start = mock("Start", {types = {Button = true}, Left = art("l"), Center = art("c"), Right = art("r")})
    local tab = mock(nil, {types = {Button = true}, Left = art("l"), Middle = art("m"), Right = art("r"), LeftActive = art("la")})
    page = mock("Contents", {Header = page.Header, Description = page.Description, Divider = page.Divider, children = {start}})
    env.EncounterJournal = mock("EncounterJournal", {children = {page, tab}, Tabs = {tab}, selectedTab = 7, TutorialsFrame = mock("Tutorials", {Contents = page})})
    tab.GetID = function() return 7 end
    local style, marked = NRF.AuroraMenu(base), nil
    local select = style.Select
    style.Select = function(button, on) if button == tab then marked = on end end
    UI.BlizzardSkin.Apply()
    env.EncounterJournal.scripts.OnShow(env.EncounterJournal)
    style.Select = select
    assert(marked == true, "the open page is marked on its tab")
    for _, key in ipairs({"Header", "Description"}) do
        local c = page[key].color
        assert(.299 * c[1] + .587 * c[2] + .114 * c[3] > .5, "tutorial " .. key .. " is readable on dark")
    end
    assert(start.Left.alpha == 0 and start.Center.alpha == 0 and start.Right.alpha == 0, "red art of the start button")
    assert(tab.Left.alpha == 0 and tab.LeftActive.alpha == 0, "tab art without a name")

    local clicks = 0
    local function click() clicks = clicks + 1 end
    local enter = mock("LFGDungeonReadyDialogEnterDungeonButton", {types = {Button = true}, Left = art("l"), Middle = art("m"), Right = art("r")})
    local minus = mock("LFGDungeonReadyDialogCloseButton", {types = {Button = true}})
    enter.SetScript, minus.SetScript = click, click
    env.LFGDungeonReadyDialogCloseButton = minus
    env.LFGDungeonReadyDialog = mock("LFGDungeonReadyDialog", {children = {enter, minus}, background = art("dungeon"), bottomArt = art("line")})
    local closed
    local style = NRF.AuroraMenu(base)
    local own = style.Close
    style.Close = function(button) if button == minus then closed = true end return button end
    UI.BlizzardSkin.Apply()
    env.LFGDungeonReadyDialog.scripts.OnShow(env.LFGDungeonReadyDialog)
    style.Close = own
    assert(enter.Left.alpha == 0, "invitation button is not skinned")
    assert(env.LFGDungeonReadyDialog.background.alpha == 1 and env.LFGDungeonReadyDialog.background.tint, "the dungeon picture stays")
    assert(not closed and clicks == 0, "hiding is not closing, no click handler is touched")
end
print("blizzard skin: quest theme, tutorials, invitation ok")
