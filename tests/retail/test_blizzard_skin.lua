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
-- A protected window, nested protected controls and semantic status bars
-- are excluded even if they advertise ordinary Blizzard widget methods.
env.FriendsFrame = mock("FriendsFrame",{IsProtected=function() return true end})
local restricted = mock("Restricted",{IsProtected=function() return true end,types={Button=true}})
env.CharacterFrame.children[#env.CharacterFrame.children+1]=restricted
local writes, registered, legacy = 0, 0, 0
env.Baganator={API={Skins={RegisterListener=function() legacy=legacy+1 end}},
    Config={Set=function() writes=writes+1 end}}
UI.BlizzardSkin.SetupBaganator()
assert(legacy==0 and writes==0 and not config.account.ui.baganatorSkinSelected)
env.Baganator.API.Skins.RegisterSkin=function(name,id,callback)
    assert(id=="norushflow" and name=="NoRushFlow Mondstahl" and type(callback)=="function")
    registered=registered+1
end
UI.BlizzardSkin.SetupBaganator()
UI.BlizzardSkin.SetupBaganator()
assert(registered==1 and writes==0 and not config.account.ui.baganatorSkinSelected)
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
assert(not env.FriendsFrame.scripts and not restricted.auroraRim, "protected frames left alone")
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
-- Bring up each native character page through its actual OnShow path.
-- Use only template geometry, no character, item or account data.
do
    local function art()
        local a=mock("ornament",{types={Texture=true}})
        function a:SetAlpha(v) self.alpha=v end
        function a:SetVertexColor(...) self.tint={...} end
        function a:SetTexture(v) self.file=v end
        return a
    end
    local function tab(i,em,w)
        local label=mock("label",{size=14})
        function label:GetFont() return "face",self.size,"" end
        function label:SetFont(_,n) self.size=n; return true end
        function label:GetUnboundedStringWidth() return self.size*em end
        function label:SetMaxLines(n) self.rows=n end
        function label:IsTruncated() return self:GetUnboundedStringWidth()>self.width*self.rows end
        local b=mock("CharacterFrameTab"..i,{Text=label,width=w,types={Button=true}})
        function b:GetHeight() return 32 end
        function b:SetWidth() error("button resized") end
        function b:SetPoint() error("button moved") end
        function b:SetText() error("original text replaced") end
        return b
    end
    local a,b=tab(1,5,72),tab(2,10.5,65)
    env.CharacterFrame.Tabs={a,b}
    env.CharacterFrameTab1,env.CharacterFrameTab2=a,b
    env.CharacterStatsPane=mock("stats",{ClassBackground=art(),ItemLevelCategory=mock("title",{Background=art()})})
    env.PaperDollFrame=mock("PaperDollFrame")
    env.CharacterModelScene=mock("scene",{BackgroundTopLeft=art()})
    env.CharacterModelScene.SetAlpha=function() error("model changed") end
    env.PaperDollInnerBorderBottom2=art()
    local slot=mock("CharacterFinger0Slot",{IconBorder=art(),Icon=art(),types={Button=true,ItemButton=true}})
    local slotFrame=art()
    env.CharacterFinger0SlotFrame=slotFrame
    env.PaperDollItemsFrame=mock("gear",{EquipmentSlots={slot}})
    slot.GetParent=function() return env.PaperDollItemsFrame end
    table.insert(env.CharacterFrame.children,slot)
    local function show(f) f.scripts.OnShow(f) end
    show(env.CharacterFrame)
    assert(env.CharacterStatsPane.ClassBackground.alpha==0 and env.CharacterStatsPane.ItemLevelCategory.Background.alpha==0)
    assert(env.CharacterModelScene.BackgroundTopLeft.alpha==0 and env.PaperDollInnerBorderBottom2.alpha==0)
    assert(slotFrame.alpha==0 and not slot.Icon.alpha and not slot.IconBorder.alpha)
    env.CharacterStatsPane.ClassBackground.alpha=1
    show(env.PaperDollFrame)
    assert(env.CharacterStatsPane.ClassBackground.alpha==0)
    assert(a.Text.rows==1 and b.Text.rows==2 and not b.Text:IsTruncated())
    b.width=135
    b.scripts.OnSizeChanged(b)
    assert(b.Text.rows==1 and not b.Text:IsTruncated() and b.width==135)
    b.width=65
    b.scripts.OnEnter(b)
    assert(b.Text.rows==2 and not b.Text:IsTruncated())
    local function entry()
        local bar=mock("bar",{types={StatusBar=true},LeftTexture=art(),RightTexture=art(),BarText=art(),fill=art(),BonusIcon=art()})
        function bar:GetStatusBarTexture() return self.fill end
        function bar:SetValue() error("value overwritten") end
        function bar:SetStatusBarColor() error("standing overwritten") end
        local row=mock("row",{Content=mock("data",{ReputationBar=bar,ParagonIcon=art()})})
        return row,bar
    end
    local first,bar=entry()
    local toggle=mock("collapse",{normal=art()})
    function toggle:GetNormalTexture() return self.normal end
    local header=mock("subheader",{ToggleCollapseButton=toggle})
    local function page()
        local scroll=mock("scroll",{Track=mock("track",{Begin=art(),Thumb=mock("thumb",{Middle=art()})})})
        local box=mock("scrollbox")
        function box:ForEachFrame(cb) cb(header); cb(first) end
        function box:RegisterCallback(_,cb,owner) self.dispatch=function(row) cb(owner,row) end end
        return mock("page",{ScrollBar=scroll,ScrollBox=box})
    end
    env.ScrollBoxListMixin={Event={OnAcquiredFrame="acquired"}}
    env.ReputationFrame,env.TokenFrame=page(),page()
    UI.BlizzardSkin.Apply()
    show(env.ReputationFrame); show(env.TokenFrame)
    assert(bar.fill.file=="x" and bar.LeftTexture.alpha==0 and bar.RightTexture.alpha==0)
    assert(not bar.BarText.alpha and not bar.BonusIcon.alpha and not first.Content.ParagonIcon.alpha)
    assert(toggle.normal.tint and env.ReputationFrame.ScrollBar.Track.Thumb.Middle.tint)
    assert(env.TokenFrame.ScrollBar.Track.Begin.alpha==0)
    local late,progress=entry()
    local acquire=env.ReputationFrame.ScrollBox.dispatch
    env.InCombatLockdown=function() return true end
    acquire(late)
    assert(not progress.LeftTexture.alpha)
    env.InCombatLockdown=function() return false end
    acquire(late); acquire(late)
    assert(progress.LeftTexture.alpha==0 and progress.fill.file=="x")
    local protected,skip=entry()
    protected.IsProtected=function() return true end
    acquire(protected)
    assert(not skip.LeftTexture.alpha)
end
print("Character pages: model, numeric slot, tab wrap, pooled reputation, currency and combat gates OK")

print("blizzard skin smoke test pass")

-- Cover every explicitly supported root/path with synthetic, unprotected
-- frames. These are registration checks, not guarantees about live templates.
do
    NRF.client="Retail"
    load("Shared/Design.lua")
    load("Retail/Modules/Kompakt/Mondstahl.lua")
    NRF.Mondstahl.Attach(base)
    local source=assert(io.open("Retail/Modules/Skin/Blizzard.lua")):read("*a")
    local list=assert(source:match("local frames = {(.-)for index = 1, 13"))
    local pages=assert(source:match("local pageNames = {(.-)}"))
    local names,roots,subjects={},{},{}
    for name in list:gmatch('{"([%w_%.]+)"') do names[#names+1]=name end
    for n=1,13 do names[#names+1]="ContainerFrame"..n end
    assert(#names==81)
    for _,name in ipairs(names) do
        local frame=env
        for part in name:gmatch("[^.]+") do
            if frame==env and not roots[part] then
                env[part]=mock(part,{children={}})
                roots[part]=true
            end
            if not frame[part] then frame[part]=mock(part,{children={}}) end
            frame=frame[part]
        end
        subjects[name]=frame
    end
    -- Keep the live-approved Escape window and a native menu click intact.
    local hits=0
    local function nativeClick() hits=hits+1 end
    local resume=mock("GameMenuButtonContinue", {types={Button=true},scripts={OnClick=nativeClick},
        GetText=function() return "Resume" end,IsEnabled=function() return true end})
    subjects.GameMenuFrame.children={resume}
    local combat=true
    env.InCombatLockdown=function() return combat end
    UI.BlizzardSkin.Apply()
    assert(not env.CharacterFrame.auroraWindow and not env.WorldMapFrame.scripts)
    combat=false
    UI.BlizzardSkin.Apply()
    UI.BlizzardSkin.Apply()
    for _,name in ipairs(names) do
        local f=subjects[name]
        assert(f.scripts and f.scripts.OnShow,"missing hook: "..name)
        f.scripts.OnShow(f)
        if pages:find('"'..name..'"',1,true) then
            assert(not f.auroraWindow,"second frame behind a page: "..name)
        else
            assert(f.auroraWindow and not f.auroraLine,"no Mondstahl frame: "..name)
        end
    end
    local esc=subjects.GameMenuFrame
    local rim=esc.auroraBorder
    esc.scripts.OnShow(esc)
    assert(esc.auroraBorder==rim and esc.auroraWindow and not esc.auroraLine)
    assert(resume.scripts.OnClick==nativeClick)
    resume.scripts.OnClick(resume)
    assert(hits==1 and not resume.hidden)
    print("Mondstahl: 79 Blizzard roots, pages and containers registered, native Escape click, no combat registration")
end
-- zentrale #52: dialogue text on the darkened ground. The colours are Blizzard's own (parchment text, black
-- codes inside quest titles); restored by every UpdateTheme, so the hook must answer at once, also in combat.
do
    local function fontString(r, g, b)
        local s = mock("fs", {color = {r, g, b, 1}})
        s.IsObjectType = function(_, kind) return kind == "FontString" end
        s.GetTextColor = function(self) return unpack(self.color) end
        s.SetTextColor = function(self, ...) self.color = {...} end
        s.SetFixedColor = function(self, on) self.fixed = on end
        return s
    end
    local function light(s) return .299 * s.color[1] + .587 * s.color[2] + .114 * s.color[3] > .5 end
    local function row(kind)
        local label = fontString(.18, .12, .06)
        local icon = mock("icon", {}); icon.SetVertexColor = function() error("quest status icon recoloured") end
        local button = mock(nil, {types = {Button = true}, Icon = icon, kind = kind, GetRegions = function() return label end})
        button.GetFontString = function() return label end
        button.SetScript = function() error("dialogue click replaced") end
        return button, label
    end
    local greeting, warning = fontString(.18, .12, .06), fontString(1, .1, .1)
    local text = mock(nil, {children = {}, GetRegions = function() return greeting, warning end})
    local vendor, vendorText = row("option")
    local offer, offerText = row("available")
    local active, activeText = row("active")
    local list = mock(nil, {children = {text, vendor, offer, active}})
    env.InCombatLockdown = function() return false end
    env.hooksecurefunc = function(object, name, fn)
        if type(object) ~= "table" then env["hook_" .. object] = name; return end
        local own = object[name]
        object[name] = function(...) own(...); fn(...) end
    end
    env.GossipFrame = mock("GossipFrame", {children = {list}})
    local labels = {greeting, vendorText, offerText, activeText}
    local function native()
        for _, s in ipairs(labels) do s.fixed = false; s:SetTextColor(.18, .12, .06) end
    end
    env.GossipFrame.UpdateTheme = native
    UI.BlizzardSkin.Apply()
    env.GossipFrame.scripts.OnShow(env.GossipFrame)
    local function check(when)
        for i, s in ipairs(labels) do
            assert(light(s), when .. ": dialogue text " .. i .. " is dark")
            assert(i == 1 or s.fixed, when .. ": colour codes inside row " .. i .. " still win")
        end
        assert(warning.color[1] == 1 and warning.color[2] == .1, when .. ": a red warning keeps its colour")
    end
    check("opened")
    env.GossipFrame:UpdateTheme(); check("quest log update")
    env.InCombatLockdown = function() return true end
    env.GossipFrame:UpdateTheme(); check("in combat")
    env.InCombatLockdown = function() return false end

    -- Books and letters: the same parchment, but only while it is faded.
    local colors, alpha = {}, 0
    env.ItemTextPageText = mock("ItemTextPageText"); env.ItemTextPageText.SetTextColor = function(_, tag, r) colors[tag] = r end
    env.ItemTextFramePageBg = mock("ItemTextFramePageBg"); env.ItemTextFramePageBg.GetAlpha = function() return alpha end
    env.ItemTextFrame = mock("ItemTextFrame", {children = {}})
    UI.BlizzardSkin.Apply()
    env.ItemTextFrame.scripts.OnShow(env.ItemTextFrame)
    assert(colors.P and colors.P > .5 and colors.H1 > .5, "book text is dark on the dark ground")
    colors, alpha = {}, 1
    env.ItemTextFrame.scripts.OnShow(env.ItemTextFrame)
    assert(not colors.P, "a page with visible parchment keeps its ink")
end
print("dialogue contrast pass")
