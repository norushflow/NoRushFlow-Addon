-- Permissive widget for tests that build real windows. Template regions such as
-- button.Left stay absent; visibility and parents are tracked.
local numbers = { GetWidth = 1920, GetHeight = 1080, GetStringHeight = 24, GetStringWidth = 100,
    GetFrameLevel = 1, GetEffectiveScale = 1, GetRight = 1000, NumLines = 0 }
local function widget(kind)
    local object = { kind = kind, scripts = {}, shown = true }
    return setmetatable(object, { __index = function(self, key)
        if type(key) ~= "string" or not key:match("^%u") then return nil end
        if key == "Text" and kind == "CheckButton" then
            local label = widget("FontString")
            rawset(self, key, label)
            return label
        end
        if numbers[key] then return function() return numbers[key] end end
        if key == "SetScript" then return function(_, name, handler) self.scripts[name] = handler end end
        if key == "SetText" then return function(_, text) rawset(self, "label", text) end end
        if key == "GetText" then return function() return rawget(self, "label") or "" end end
        if key == "Show" then return function() self.shown = true end end
        if key == "Hide" then return function() self.shown = false end end
        if key == "SetShown" then return function(_, value) self.shown = value and true or false end end
        if key == "IsShown" or key == "IsVisible" then return function() return self.shown end end
        if key == "SetParent" then return function(_, value) rawset(self, "parent", value) end end
        if key == "GetParent" then return function() return rawget(self, "parent") end end
        if key:match("^Create") then return function() return widget(key) end end
        if key:match("^Get.*Texture$") or key == "GetFontString" then
            return function() return widget(key) end
        end
        if key:match("^Get") or key:match("^Is") then return function() return nil end end
        if key:match("^Set") or key:match("^Clear") or key:match("^Register") or key:match("^Enable")
            or key:match("^Hook") or key:match("^Add") or key:match("^Start") or key:match("^Stop") then
            return function() return true end
        end
    end })
end

local function run(interface, opts)
    opts = opts or {}
    local frames, deferred, namespaces = {}, {}, {}
    local env = setmetatable({
        GetBuildInfo = function() return nil, nil, nil, interface end,
        GetLocale = function() return opts.locale or "enUS" end,
        print = function() end,
        C_AddOns = {
            IsAddOnLoaded = function(name) return (opts.active or {})[name] == true end,
            GetAddOnMetadata = function() return "0.1.0" end,
        },
        C_Timer = { After = function(_, callback) deferred[#deferred + 1] = callback end },
        InCombatLockdown = function() return false end,
        UnitClass = function() return "Mage", "MAGE" end,
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 62 end,
        GetPrimaryTalentTree = function() return 1 end,
        SlashCmdList = {},
        WOW_PROJECT_MAINLINE = 1,
        WOW_PROJECT_ID = opts.project or 1,
    }, { __index = _G })
    env._G = env
    function env.CreateFrame()
        local frame = { events = {} }
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:SetScript(_, handler) self.handler = handler end
        function frame:GetScript() return self.handler end
        function frame:RegisterForClicks() end
        function frame:RegisterUnitEvent(event) self.events[event] = true end
        function frame:Show() self.shown = true end
        function frame:Hide() self.shown = false end
        function frame:SetShown(shown) self.shown = shown and true or false end
        frames[#frames + 1] = frame
        return frame
    end
    local function fire(event, ...)
        for i = 1, #frames do
            local frame = frames[i]
            if frame.events[event] then frame.handler(frame, event, ...) end
        end
    end

    local nrf = {}
    for line in io.lines("NoRushFlow.toc") do
        if line:match("%.lua$") then
            local file = line:gsub("\\", "/")
            local chunk
            if setfenv then
                chunk = setfenv(assert(loadfile(file)), env)
            else
                chunk = assert(loadfile(file, "t", env))
            end
            chunk("NoRushFlow", nrf)
            if file == "Bootstrap.lua" then
                local register = nrf.Register
                nrf.Register = function(flavor, component, loader)
                    register(flavor, component, function(...)
                        local _, namespace = ...
                        loader(...)
                        namespaces[component] = namespace
                    end)
                end
            end
        end
    end

    -- WoW exposes the disk-backed variables when ADDON_LOADED fires.
    local storage = opts.storage or {}
    for key, value in pairs(storage) do env[key] = value end
    local profile = interface == 16001 and "Forever" or "Retail"
    local db = env.NoRushFlowDB or {}
    db[profile] = db[profile] or {}
    if not opts.legacyBuddy then
        db[profile].buddy = db[profile].buddy or { enabled = {
            characters = false, delves = false, omnium = false, transmog = false,
            meters = false, bars = false, mail = false, consumables = false, rings = false,
        } }
    end
    env.NoRushFlowDB = db
    fire("ADDON_LOADED", "AnotherAddon")
    assert(not namespaces.NRF and not namespaces.UI)
    fire("ADDON_LOADED", "NoRushFlow")
    -- Tests that hand in their own StaticPopup_Show get the questions there; the real window: tests/test_retail_dialog.lua.
    local own = nrf.ShowDialog
    if own then nrf.ShowDialog = function(...) return (env.StaticPopup_Show or own)(...) end end
    return env, namespaces, fire, deferred, nrf, frames
end

local function modelWidgets(env)
    local created = {}
    env.CreateFrame = function(kind, _, parent)
        local frame = widget(kind)
        frame.parent = parent
        function frame:HookScript(event, hook)
            local previous = self.scripts[event]
            self.scripts[event] = function(...)
                if previous then previous(...) end
                hook(...)
            end
        end
        created[#created + 1] = frame
        return frame
    end
    env.CreateFont = function() return widget("Font") end
    env.UIParent, env.UISpecialFrames = widget("Frame"), {}
    return created
end

if ... == "ui" then return run, modelWidgets end

if arg and arg[1]=="--retail-setup" then
    return assert(loadfile((arg[3] or ".").."/tests/retail/retail_welcome_probe.lua"))(run,widget,tonumber(arg[2]) or 120107)
end

-- Retail: build the actual menu panels against synthetic host widgets, with the earlier design and with the Forever look.
for _, design in ipairs({"classic", "shared"}) do
    local mark = design == "classic" and "auroraWindow" or "lookWindow"
    local env, namespaces, _, _, project=run(120107, {storage={NoRushFlowDB={Retail={ui={design=design == "classic" and design or nil}}}}})
    local a=namespaces.NRF
    env.CreateFrame=function(kind,name,parent)
        local w=widget(kind)
        w.parent=parent
        w.Raise=function() end
        if name then env[name]=w end
        return w
    end
    env.CreateFont=function() return widget("Font") end
    env.UIParent,env.UISpecialFrames=widget("Frame"),{}
    env.RAID_CLASS_COLORS={MAGE={r=.24,g=.78,b=.92}}
    env.GetInstanceInfo=function() return "Test","party",1,"",0,0,false,1 end
    env.IsInInstance=function() return true,"party" end
    env.GetRealmName=function() return "Test" end
    env.UnitName=function() return "Test" end
    env.UnitFullName=function() return "Test","Test" end
    env.UnitRace=function() return "Human","Human" end
    env.GetNormalizedRealmName=env.GetRealmName
    env.UnitFactionGroup=function() return "Horde" end
    env.UnitXPMax=function() return 100 end
    env.GetAverageItemLevel=function() return 555,555 end
    env.GetNumClasses=function() return 0 end
    env.LOCALIZED_CLASS_NAMES_MALE={MAGE="Mage"}
    env.GetProfessions=function() end
    env.date=os.date
    env.FauxScrollFrame_Update=function() end
    env.FauxScrollFrame_GetOffset=function() return 0 end
    env.FauxScrollFrame_SetOffset=function() end
    a.Omnium.db={}
    env.UnitLevel=function() return 80 end
    env.time=function() return 1 end
    env.GetTime=function() return 1 end
    env.GetMoney=function() return 0 end
    local function runPanel(key,fn)
        local ok,err=pcall(fn)
        assert(ok,key..": "..tostring(err))
    end
    runPanel("delves",function() a.Tiefen.CreateUI();assert(a.Tiefen.panel[mark]) end)
    runPanel("omnium",function() a.Omnium.Toggle();assert(a.Omnium.panel[mark]) end)
    runPanel("meters",function()
        a.Meters.Create()
        assert(#a.Meters.windows==2 and a.Meters.windows[1][mark])
        a.Meters.Paint(a.Meters.windows[1],{maxAmount=100,combatSources={{name="Test",classFilename="MAGE",totalAmount=60,amountPerSecond=6}}})
        assert(a.Meters.windows[1].rows[1].classMark)
    end)
    runPanel("no dungeon collector", function()
        assert(not a.LoadTransmog and not a.Transmog and not env.SlashCmdList.NRFTRANSMOG)
        assert(not project.Legacy.Names.Retail.help:find("transmog",1,true))
        assert(project.Legacy.Names.Forever.commands.transmog=="NRFTRANSMOG")
        local sentinel={retain=true}
        a.db.enabled.transmog,a.db.transmog=true,sentinel
        a.Initialize()
        assert(a.db.transmog==sentinel and a.db.enabled.transmog and not a.loaded.transmog)
        assert(not env.AzerothBuddyTransmogFrame and not env.AzerothBuddyTransmogBadge)
        assert(#a.modules==6)
        local create=env.CreateFrame
        local controls={}
        env.CreateFrame=function(kind,...)
            local w=create(kind,...)
            controls[#controls+1]=w
            return w
        end
        env.SlashCmdList.NORUSHFLOW("")
        env.CreateFrame=create
        local panel=assert(env.AzerothBuddyPanel)
        panel.SelectTab("bars")
        panel.SelectTab("ui")
        panel.SelectTab("modules")
        local visible=0
        for _,w in ipairs(controls) do
            assert(not (w.label or ""):lower():find("dungeon.transmog"))
            -- The look has a pair of words per module instead of a check box: count the ones for "off".
            if design=="shared" and w.label=="Off" and w.caption and w.parent and w.parent.parent==panel and w.parent.shown
                or w.kind=="CheckButton" and w.scripts.OnClick and w.parent and w.parent.parent==panel and w.parent.shown then
                visible=visible+1
            end
        end
        assert(visible==6,"module toggles "..visible)
        env.SlashCmdList.NORUSHFLOW("transmog")
        assert(not env.AzerothBuddyTransmogFrame and not env.AzerothBuddyTransmogBadge)
        for _,v in ipairs(a.modules) do assert(v.key~="transmog") end
        local open,toggle=a.OpenModule,a.Toggle
        local key
        a.OpenModule=function(entry) key=entry.key end
        a.Toggle=function(tab) key=tab end
        for word,id in pairs({chars="characters",tiefen="delves",omnium="omnium",meter="meters",leisten="bars",ring="rings"}) do
            env.SlashCmdList.NRFMENU(word)
            assert(key==id)
        end
        a.OpenModule,a.Toggle=open,toggle
    end)
    runPanel("characters",function() a.LoadCharacters();env.SlashCmdList.NRFCHARS("");assert(env.AzerothBuddyCharactersFrame[mark]) end)
end
print("Mondstahl: Retail 120107 panel builders (characters, delves, Omnium, no dungeon collector, meters) OK")

local retail, retailNS, _, _, project = run(120105)
assert(retailNS.NRF.LoadDelves and retailNS.NRF.LoadOmnium)
assert(retailNS.NRF.InitializeRotation)
assert(retail.SLASH_NORUSHFLOW1 == "/nrf" and retail.SLASH_AZEROTHBUDDY1 == nil)
assert(retailNS.UI.InstallEquipment and retailNS.UI.Style.Color.gold)
local menu = project.AuroraMenu(retailNS.UI.Style)
assert(menu.Color.gold)
assert(retailNS.UI.VERSION == "0.1.0")

do
    local env, namespaces = run(120105)
    local messages = {}
    namespaces.UI.Message = function(message) messages[#messages + 1] = message end
    env.C_CVar = {
        GetCVar = function(name)
            if name == "autoDismountFlying" then return "1" end
            if name == "RenderScale" then return "0.833333313" end
        end,
        SetCVar = function() error("Preset status is read-only") end,
    }
    env.C_VoiceChat = { GetVADSensitivity = function() return 43 end }
    env.SlashCmdList.NORUSHFLOW("ui presetstatus")
    assert(messages[1] == "Norushflow preset: 2 of 313 options confirmed.")
    assert(messages[2]:find("Could not read: deselectOnClick", 1, true))
    assert(messages[3] == "Different value: autoDismountFlying (1 → 0)")
end

do
    local function checkPower(class, spec)
        local env, namespaces = run(120105)
        local ui = namespaces.UI
        local power = { Energy = 3, Rage = 1, ComboPoints = 4, Chi = 12 }
        local formPower, inCombat = power.Energy, false
        env.Enum = { PowerType = power }
        env.UnitClass = function() return class, class end
        env.UnitPowerType = function() return formPower end
        env.UnitPowerMax = function() return 6 end
        env.UnitPower = function() return 3 end
        env.UnitHealthMax = function() return 100 end
        env.UnitStagger = function() return 20 end
        env.C_SpecializationInfo = { GetSpecialization = function() return spec end }
        env.PowerBarColor, env.RAID_CLASS_COLORS = {}, {}
        env.InCombatLockdown = function() return inCombat end
        env.C_NamePlate = { GetNamePlateForUnit = function() end }
        ui.player, ui.target = {}, { GetFrameLevel = function() return 1 end }
        ui.StyleFadedBar = function() end; ui.Style.WHITE = ui.Style.WHITE or "w"
        local create = env.CreateFrame
        env.CreateFrame = function(kind, name, parent)
            local frame = create(kind, name, parent)
            frame.parent = parent
            frame.level = 1
            function frame:GetFrameLevel() return self.level end
            function frame:SetFrameLevel(v) self.level = v end
            function frame:CreateMaskTexture() return { SetAllPoints = function() end, SetPoint = function() end, SetTexture = function() end } end
            function frame:GetStatusBarTexture() return { AddMaskTexture = function() end } end
            function frame:CreateTexture() return { SetAllPoints = function() end, SetPoint = function() end, SetColorTexture = function() end, AddMaskTexture = function() end } end
            for _, method in ipairs({ "SetStatusBarTexture", "SetFrameStrata", "Hide", "Show" }) do frame[method] = frame[method] or function() end end
            for _, method in ipairs({ "SetSize", "ClearAllPoints", "SetStatusBarColor", "SetMinMaxValues" }) do
                frame[method] = function() end
            end
            function frame:SetParent(value) assert(not inCombat); self.parent = value end
            function frame:SetPoint(...) self.point = { ... } end
            function frame:Show() self.shown = true end
            function frame:Hide() self.shown = false end
            function frame:SetShown(shown) self.shown = shown and true or false end
            function frame:IsShown() return self.shown end
            function frame:SetValue(value) self.value = value end
            return frame
        end
        ui.CreateClassPower()
        local holder = ui.classPower
        assert(holder.parent == ui.player and holder.point[2] == ui.player)
        assert(holder.shown and holder.count == 6 and holder.segments[1].value == 3)
        if class == "DRUID" then
            inCombat, formPower = true, power.Rage
            holder.Poll()
            assert(not holder.shown)
            formPower = power.Energy
            holder.Poll()
            assert(holder.shown and holder.parent == ui.player)
        elseif class == "MONK" then
            spec = 1
            holder.Poll()
            assert(holder.parent == ui.player and holder.mode == "stagger")
        end
    end
    checkPower("ROGUE")
    checkPower("DRUID")
    checkPower("MONK", 3)
end

for _, resolution in ipairs({ { 3440, 1440 }, { 2560, 1440 }, { 1920, 1080 } }) do
    retail.GetPhysicalScreenSize = function() return unpack(resolution) end
    local layout = retailNS.UI.GetEditLayoutTemplate()
    retail.GetBindingAction = function() return "MULTIACTIONBAR1BUTTON1" end
    assert(retailNS.UI.GetEditLayoutTemplate() == layout)
    assert(layout:find(" 0 1 0 6 0 MainActionBar 0.0 4.0 -1 ", 1, true))
    assert(layout:find(" 0 2 0 0 6 MainActionBar 0.0 -4.0 -1 ", 1, true))
end

local forever, foreverNS, _, _, foreverProject = run(16001, { project = 18 })
assert(foreverNS.NRF.LoadConsumables and foreverNS.NRF.InitializeRotation)
assert(forever.SLASH_NORUSHFLOW1 == "/nrf" and forever.SLASH_FOREVERBUDDY1 == nil)
assert(foreverNS.UI.ActionStorage and foreverNS.UI.InstallEquipment)
-- Zentrale #42: Forever shares Retail's font and has its own look unless "bisher" is chosen; other add-ons read the same as before.
do
    local function hue(ns) return table.concat(ns.UI.Style.Color.gold, " ") end
    local old, oldNS, _, _, oldProject = run(16001, {project = 18, storage = {NoRushFlowDB = {Forever = {ui = {design = "classic"}}}}})
    assert(hue(foreverNS) ~= hue(retailNS) and hue(oldNS) ~= hue(retailNS) and hue(foreverNS) ~= hue(oldNS)) -- warm tones since step 2
    assert(foreverProject.PresetFontFile == project.PresetFontFile and not oldProject.PresetFontFile)
    local name, palette = forever.NoRushFlow_GetDesign()
    local oldName, oldPalette = old.NoRushFlow_GetDesign()
    assert(name == "forever" and oldName == "forever")
    for key, c in pairs(oldPalette) do assert(table.concat(c, " ") == table.concat(palette[key], " "), key) end
end

do
    local function verify(env, menu, ui, module, command, args)
        assert(env.SLASH_NORUSHFLOW1 == "/nrf")
        local calls = {}
        for _, id in ipairs({ menu, ui, module }) do
            env.SlashCmdList[id] = function(argument) calls[#calls + 1] = id .. ":" .. argument end
        end
        env.SlashCmdList.NORUSHFLOW("")
        env.SlashCmdList.NORUSHFLOW("UI on")
        env.SlashCmdList.NORUSHFLOW("  " .. command .. "    " .. args .. "  ")
        env.SlashCmdList.NORUSHFLOW("setup")
        assert(calls[1] == menu .. ":" and calls[2] == ui .. ":on" and calls[3] == module .. ":" .. args)
        assert(calls[4] == ui .. ":on")
    end
    verify(run(120105), "NRFMENU", "NRFUI", "TIEFENBEGLEITER", "delves", "scale 1.1")
    -- /nrf taint switches Blizzard's taint log (level 2) on and off without touching other commands.
    do
        local env = run(120105)
        local cvars = {}
        env.SetCVar = function(name, value) cvars[#cvars + 1] = name .. "=" .. value end
        env.SlashCmdList.NORUSHFLOW("taint")
        env.SlashCmdList.NORUSHFLOW("taint off")
        assert(cvars[1] == "taintLog=2" and cvars[2] == "taintLog=0", table.concat(cvars, ","))
    end
    local env, foreverSpaces = run(16001)
    verify(env, "NRFMENU", "NRFUI", "NRFBARS", "bars", "save")
    foreverSpaces.NRF.InitializeRotation = nil
    local opened = false
    env.SlashCmdList.BUDDYROTATION = function() opened = true end
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened)
end

-- The early rotation command starts the rotation on demand and reports a failed start.
do
    local env, namespaces = run(120105)
    local addon = namespaces.NRF
    local opened, printed = false, nil
    env.print = function(text) printed = text end
    addon.InitializeRotation = function() error("boom") end
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(printed and printed:find("boom", 1, true), "a failed rotation start must be reported")
    addon.InitializeRotation = function() env.SlashCmdList.NRFROTATION = function() opened = true end end
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opened, "the early command must start the rotation and open it")
end

-- The setup wears the crest and opens on its first page.
do
    local logo
    local style = foreverProject.NativeMenu(foreverNS.UI.Style)
    local head
    style.Window = function(_, height) head = height end
    forever.CreateFrame = function(kind)
        local frame = widget(kind)
        function frame:CreateTexture()
            local texture = widget("Texture")
            function texture:SetTexture(file) if not file:find("Look", 1, true) then logo = file end end
            return texture
        end
        return frame
    end
    forever.CreateFont = function() return widget("Font") end
    forever.UIParent = widget()
    foreverNS.UI.ShowWelcome(true)
    local panel = foreverNS.UI.welcome
    assert(logo == "Interface\\AddOns\\NoRushFlow\\Shared\\Media\\NoRushFlowMark.tga")
    assert(panel.shown and head == 58 and panel.flow.Step() == "welcome")
end

-- The setup is offered to a new character once, never after an update. Only the first confirmation
-- updates the shared layout, and no positions change on open or failure.
do
    local account = {Forever={ui={quietMode=false, unitFrameStyle="class", positions={player={x=10,y=30}}},
        bags={rx=400,ry=50,overrides={test=true}}}}
    local function character()
        return {Forever={ui={cooldownMode="own",norushflowPreset=true,welcomeSetup="old"},
            buddy={consumables={food={x=8,y=30,bottom=true},usable={x=8,y=10,bottom=true}},actions={test=true}}}}
    end
    local saved = {layouts={{layoutName="NoRushFlow",layoutType=1,systems={{old=true}}},
        {layoutName="Other",layoutType=1,systems={{keep=true}}}},activeLayout=1}
    local writes = 0
    local viewer = "1"
    local function boot(char,patch)
        local env,ns,_,_,project = run(16001,{storage={NoRushFlowDB=account,NoRushFlowCharDB=char}})
        env.GetBuildInfo=function() return patch or "1.60.1", "71346", nil, 16001 end
        env.GetPhysicalScreenSize=function() return 2560,1440 end
        env.CreateFrame=widget
        env.UIParent=widget("Frame")
        env.Enum={EditModeLayoutType={Preset=0,Account=1}}
        env.EditModeManagerFrame=widget("Frame")
        env.EditModeManagerFrame:Hide()
        env.EditModeManagerFrame.layoutInfo=saved
        env.C_EditMode={
            GetLayouts=function() return saved end,
            SetActiveLayout=function(i) saved.activeLayout=i end,
            ConvertStringToLayoutInfo=function() return {systems={{updated=true}}} end,
            SaveLayouts=function(info)
                writes=writes+1
                saved=info
                env.EditModeManagerFrame.layoutInfo=info
            end,
        }
        env.Settings={GetValue=function() return true end,SetValue=function() error("unexpected option change") end}
        env.C_CVar={
            GetCVar=function(name) if name=="cooldownViewerEnabled" then return viewer end end,
            SetCVar=function(name,value) assert(name=="cooldownViewerEnabled"); viewer=value end,
        }
        env.C_Timer.After=function(_,fn) fn() end
        local ui=ns.UI
        ui.ShowWelcome()
        return ui,env,project,ns.NRF
    end
    local first=character()
    local ui,env,project,addon=boot(first)
    local shared=account.Forever
    local barPositions=first.Forever.buddy.consumables
    local listener
    env.CreateFrame=function(kind)
        local f=widget(kind)
        function f:SetPoint(...) self.point={...} end
        function f:GetScript(name) return self.scripts[name] end
        function f:SetSize(_,height) self.height=height end
        function f:GetHeight() return self.height end
        function f:RegisterEvent(event) if event=="BAG_UPDATE_DELAYED" then listener=self end end
        return f
    end
    env.Foreverbuddyui_player=widget("Button")
    env.C_Container={
        GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end,
        GetContainerItemInfo=function(_,slot) return {itemID=slot} end,
        GetItemCooldown=function() return 0,0,1 end,
    }
    env.GetItemInfoInstant=function(id) return nil,nil,nil,nil,1,0,id==1 and 5 or 1 end
    env.GetItemSpell=function() return "Use" end
    addon.Style.Border=function() return {} end
    addon.Style.Icon=function(button) return button end
    addon.Style.Text=function() return widget("FontString") end
    addon.LoadConsumables()
    listener.scripts.OnEvent(listener,"PLAYER_ENTERING_WORLD")
    local food,usable=unpack(project.foreverConsumableBars)
    assert(food.point[2]==env.UIParent and usable.point[2]==env.UIParent)
    shared.buddy.campfire={x=2,y=5,enabled=false}
    shared.buddy.minimap={angle=96}
    assert(ui.welcome and shared.ui.positions.player and barPositions.food and writes==0)
    env.EditModeManagerFrame:Show()
    ui.welcome.preset=false
    ui.welcome.flow.All()
    local state,why=ui.welcome.flow.State("layout")
    assert(state=="failed" and why.why:find("Edit Mode",1,true) and ui.welcome.flow.Step()=="done")
    assert(shared.ui.positions.player and barPositions.food)
    env.EditModeManagerFrame:Hide()
    ui.welcome:Hide()
    ui.ShowWelcome(true)
    assert(ui.welcome.flow.Step()=="layout","opens at the step that did not work")
    -- A new character takes the layout; the account had none of NoRushFlow's setup yet.
    ui.welcome.preset=false
    ui.welcome.main.scripts.OnClick()
    assert(ui.welcome.flow.State("layout")=="done")
    assert(writes==1 and saved.layouts[1].systems[1].updated and saved.layouts[2].systems[1].keep)
    assert(food.point[2]==env.Foreverbuddyui_player and food.point[3]=="BOTTOMLEFT")
    assert(usable.point[2]==food and usable.point[5]==-34)
    listener.scripts.OnEvent(listener,"BAG_UPDATE_DELAYED")
    assert(food.point[2]==env.Foreverbuddyui_player and usable.point[2]==food)
    -- One backup, the one "/nrf ui layout" restores. What only old versions saved is neither written nor removed.
    assert(shared.ui.layoutBackups[1] and not shared.ui.editLayoutBackup and not shared.ui.positionBackup)
    assert(first.Forever.ui.norushflowPreset==true and first.Forever.ui.welcomeSetup=="old")
    assert(not next(shared.ui.positions) and not barPositions.food and not barPositions.usable)
    assert(not first.Forever.buddy.consumablePositionBackup)
    assert(not shared.bags.rx and not shared.bags.ry and shared.bags.overrides.test)
    assert(not shared.buddy.campfire.x and shared.buddy.campfire.enabled==false and shared.buddy.minimap.angle==220)
    assert(first.Forever.buddy.actions.test and first.Forever.ui.cooldownMode=="own")
    assert(viewer=="1","setup must keep the selected cooldown layout")
    assert(shared.ui.quietMode==false and shared.ui.unitFrameStyle=="class")
    shared.ui.positions.target={x=43,y=77}
    barPositions.food={x=85,y=10}
    assert(not boot(first).welcome and barPositions.food.x==85)
    local alt=character()
    alt.Forever.ui.cooldownMode=nil
    local second,altEnv=boot(alt)
    assert(second.welcome and second.ReuseSetupLayout())
    assert(viewer=="1","opening setup must not change the manager")
    second.welcome.preset=false
    second.welcome.flow.All()
    -- Zentrale #52: the layout with cooldowns is the only one, also for who had picked the action bars.
    assert(viewer=="1" and alt.Forever.ui.cooldownMode=="auto","setup must select the cooldown layout")
    alt.Forever.ui.cooldownMode,alt.Forever.ui.cooldownOff=nil,true
    second.welcome.flow.Back() second.welcome.flow.Back()
    second.welcome.main.scripts.OnClick()
    assert(viewer=="1" and alt.Forever.ui.cooldownMode=="auto" and not alt.Forever.ui.cooldownOff,"the setup has one layout")
    assert(writes==1 and shared.ui.positions.target.x==43 and barPositions.food.x==85)
    assert(not alt.Forever.buddy.consumables.food and not boot(alt).welcome)
    local patched=boot(first,"1.60.2")
    assert(not patched.welcome and not patched.ReuseSetupLayout(),"a new version does not ask who is set up")
    assert(writes==1 and barPositions.food.x==85)
    -- Closed without a click: asked once is enough.
    local third=character()
    local closed=boot(third)
    assert(closed.welcome.shown)
    closed.welcome.closeButton.scripts.OnClick()
    assert(not closed.welcome.shown and not boot(third).welcome and writes==1)
    second.welcome:Hide()
    second.ShowWelcome(true)
    assert(not second.ReuseSetupLayout())
    viewer="1"

    -- Render scale belongs to the opt-in preset only. Leave UI scale alone.
    local values={RenderScale="1",useUiScale="1",uiScale="0.8",cooldownViewerEnabled="1"}
    altEnv.C_CVar={GetCVar=function(name) return values[name] end,
        SetCVar=function(name,value) values[name]=value end}
    altEnv.StaticPopup_Show=function() error("no further question") end
    while second.welcome.flow.Step()~="layout" do assert(second.welcome.flow.Back()) end
    assert(second.welcome.flow.Step()=="layout" and second.welcome.preset and values.RenderScale=="1","turning pages changes nothing")
    second.welcome.main.scripts.OnClick()
    assert(values.RenderScale=="0.83333331346512" and values.cooldownViewerEnabled=="1")
    assert(values.useUiScale=="1" and values.uiScale=="0.8")
end

-- Zentrale #52: the setup keeps what it replaces and "/nrf ui layout zurück" writes exactly that again, also after
-- repeated setups. The client is simulated with presets in front, a real template and saved variables on disk.
do
    local function clone(v) if type(v)~="table" then return v end local r={} for k,x in pairs(v) do r[k]=clone(x) end return r end
    local function equal(a,b)
        if type(a)~="table" or type(b)~="table" then return a==b end
        for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    local function disk(v)
        local function write(x)
            if type(x)=="string" then return ("%q"):format(x) end
            if type(x)=="number" then return ("%.17g"):format(x) end
            if type(x)~="table" then return tostring(x) end
            local r={} for k,y in pairs(x) do r[#r+1]="["..write(k).."]="..write(y) end
            return "{"..table.concat(r,",").."}"
        end
        return assert((loadstring or load)("return "..write(v)))()
    end
    local function parse(text)
        local systems={}
        text=text:gsub("^5 0 59 ","")
        for system,index,default,point,relative,to,x,y,settings in text:gmatch("(%d+) (%-?%d+) ([01]) (%d) (%d) (%S+) (%-?[%d.]+) (%-?[%d.]+) %-1 (%S*)") do
            local list={}
            for i=1,#settings-1,2 do list[#list+1]={setting=settings:byte(i)-35,value=settings:byte(i+1)-35} end
            systems[#systems+1]={system=tonumber(system),systemIndex=index~="-1" and tonumber(index)+1 or nil,isInDefaultPosition=default=="1",
                anchorInfo={point=point,relativePoint=relative,relativeTo=to,offsetX=tonumber(x),offsetY=tonumber(y)},settings=list}
        end
        assert(#systems==59)
        return {systems=systems}
    end
    local function own(x,kind,name)
        return {layoutName=name or "NoRushFlow",layoutType=kind or 1,systems={
            {system=0,systemIndex=1,isInDefaultPosition=false,settings={{setting=0,value=0},{setting=3,value=4}},
                anchorInfo={point="CENTER",relativePoint="CENTER",relativeTo="UIParent",offsetX=x,offsetY=-12.3},
                anchorInfo2={point="TOP",relativePoint="TOP",relativeTo="UIParent",offsetX=1,offsetY=2}},
            {system=12,isInDefaultPosition=false,settings={{setting=0,value=40}},
                anchorInfo={point="TOPLEFT",relativePoint="TOPLEFT",relativeTo="UIParent",offsetX=77.7,offsetY=-52}}}}
    end
    local function client(custom,active)
        local w={account={Forever={ui={positions={player={x=10,y=30}}},bags={rx=400,ry=50,overrides={keep=true}},
            buddy={minimap={angle=96},campfire={x=2,y=5,enabled=false},enabled={characters=false,delves=false,omnium=false,
            transmog=false,meters=false,bars=false,mail=false,consumables=false,rings=false}}}},
            char={Forever={ui={},buddy={consumables={food={x=8,y=30},usable={x=8,y=10}},actions={keep=true}}}},
            store={layouts=custom,activeLayout=active},viewer="1",bars={[2]=true,[3]=false,[4]=false},writes=0}
        function w.boot()
            w.account,w.char=disk(w.account),disk(w.char)
            local env,ns,fire=run(16001,{storage={NoRushFlowDB=w.account,NoRushFlowCharDB=w.char}})
            env.GetBuildInfo=function() return "1.60.1","71619",nil,16001 end
            env.GetPhysicalScreenSize=function() return 3440,1440 end
            env.GetLocale=function() return "deDE" end
            env.date=function() return "26.12.2026 12:00" end
            env.CreateFrame=widget env.UIParent=widget("Frame")
            env.Enum={EditModeLayoutType={Preset=0,Account=1,Character=2}}
            local manager=widget("Frame") manager:Hide() env.EditModeManagerFrame=manager
            local function refresh()
                local all={{layoutName="Modern",layoutType=0,systems={}},{layoutName="Classic",layoutType=0,systems={}}}
                for _,l in ipairs(w.store.layouts) do all[#all+1]=clone(l) end
                manager.layoutInfo={layouts=all,activeLayout=w.store.activeLayout}
            end
            refresh() manager.highestLayoutIndexByType={[1]=2+#w.store.layouts}
            env.C_EditMode={GetLayouts=function() return clone(w.store) end,
                SetActiveLayout=function(i) w.store.activeLayout=i refresh() end,
                ConvertStringToLayoutInfo=parse,
                SaveLayouts=function(info) w.writes=w.writes+1 w.store=clone(info) refresh() end}
            function manager:ImportLayout(layout,kind,name)
                layout.layoutType,layout.layoutName=kind,name w.store.layouts[#w.store.layouts+1]=clone(layout) w.writes=w.writes+1 refresh()
            end
            env.Settings={GetValue=function(n) return w.bars[tonumber(n:match("%d$"))] end,SetValue=function(n,v) w.bars[tonumber(n:match("%d$"))]=v end}
            env.C_CVar={GetCVar=function(n) return n=="cooldownViewerEnabled" and w.viewer or nil end,SetCVar=function(n,v) assert(n=="cooldownViewerEnabled") w.viewer=v end}
            env.C_Timer.After=function(_,fn) fn() end
            env.StaticPopupDialogs={} w.reloads=0
            env.ReloadUI=function() w.reloads=w.reloads+1 end
            env.StaticPopup_Show=function(n) env.StaticPopupDialogs[n].OnAccept() end
            w.ui,w.env,w.fire=ns.UI,env,fire
            w.said={} ns.UI.Message=function(m) w.said[#w.said+1]=m end
            return ns.UI
        end
        function w.setup() w.ui.ShowWelcome(true) w.ui.welcome.preset=false w.ui.welcome.flow.All() w.ui.welcome:Hide() end
        function w.back(n) w.env.SlashCmdList.NRFUI("layout zurück"..(n and " "..n or "")) end
        function w.state()
            local f,c=w.account.Forever,w.char.Forever
            return clone({store=w.store,positions=f.ui.positions,bags=f.bags,buddy=f.buddy,consumables=c.buddy.consumables,actions=c.buddy.actions,
                mode=c.ui.cooldownMode or false,off=c.ui.cooldownOff or false,viewer=w.viewer,bars=w.bars})
        end
        w.boot()
        return w
    end

    -- One setup and back: everything is as before, first in the session and then after the reload.
    local w=client({own(-333.3),own(5,1,"Other")},3)
    local before=w.state()
    w.setup()
    assert(#w.store.layouts[1].systems==59 and w.char.Forever.ui.cooldownMode=="auto" and w.bars[4] and not equal(before,w.state()))
    w.boot() w.back()
    assert(w.reloads==1 and equal(before,w.state()),"one setup must be fully reversible")
    w.boot() w.ui.CheckRestoredLayout()
    assert(w.ui.layoutRestoreConfirmed and equal(before,w.state()))
    w.ui.CheckRestoredLayout() assert(#w.said==1)

    -- Clicking the setup again and again keeps one backup: the original.
    w=client({own(-333.3)},3) before=w.state()
    for _=1,4 do w.setup() w.boot() end
    w.setup() w.setup()
    assert(#w.account.Forever.ui.layoutBackups==1)
    w.back() assert(equal(before,w.state()),"repeated setups must not replace the original")
    -- Restoring twice changes nothing, and a new setup after it can be undone again.
    w.boot() w.back() assert(equal(before,w.state()) and #w.account.Forever.ui.layoutBackups==1)
    w.boot() w.setup() w.boot() w.back() assert(equal(before,w.state()))

    -- A fight between saving and finishing: the layout step starts again by itself, and there is still one backup, the original.
    w=client({own(-333.3)},3) before=w.state()
    local fight,waiting=false,{}
    w.env.InCombatLockdown=function() return fight end
    w.env.C_Timer.After=function(_,fn) waiting[#waiting+1]=fn end
    local function tick() for _=1,20 do local fn=table.remove(waiting,1) if fn then fn() end end end
    w.ui.ShowWelcome(true) w.ui.welcome.preset=false
    local flow=w.ui.welcome.flow
    flow.Next() flow.Skip() flow.Run() fight=true tick()
    assert(w.writes==1 and flow.State("layout")==nil and flow.Waiting() and next(w.account.Forever.ui.positions) and #w.said==0)
    fight=false flow.Resume() tick()
    assert(flow.State("layout")=="done" and flow.Step()=="layout" and not next(w.account.Forever.ui.positions))
    assert(#w.account.Forever.ui.layoutBackups==1) w.boot() w.back() assert(equal(before,w.state()),"back after a fight in the setup")
    -- Only the consumable bars were moved: there is a way back for them as well.
    w=client({},1)
    local f=w.account.Forever
    f.ui.positions,f.bags.rx,f.bags.ry,f.buddy.minimap.angle,f.buddy.campfire.x,f.buddy.campfire.y={},nil,nil,220,nil,nil
    w.boot() w.setup() w.boot()
    w.account.Forever.ui.layoutBackups,w.account.Forever.ui.layoutBackupLast,w.char.Forever.ui.layoutBackups=nil,nil,nil
    w.char.Forever.buddy.consumables={food={x=8,y=30},usable={x=8,y=10}} w.boot() before=w.state()
    w.setup() assert(not w.char.Forever.buddy.consumables.food and w.ui.LayoutBackupCount()==1)
    w.boot() w.back() assert(equal(before.consumables,w.state().consumables),"consumable bars")
    -- A second character with such places: the original of the first stays the one "back" leads to, and its own places come back with it.
    w=client({own(-333.3)},3) before=w.state() w.setup() w.boot()
    local first=w.char w.char=disk({Forever={ui={},buddy={consumables={food={x=1,y=2}},actions={keep=true}}}})
    w.boot() w.setup() assert(w.account.Forever.ui.layoutBackupLast==1 and not w.char.Forever.buddy.consumables.food)
    w.boot() w.back() assert(w.char.Forever.buddy.consumables.food.x==1 and equal(before.store,w.store))
    w.boot() w.setup() w.char=first w.boot() w.back() assert(equal(before,w.state()),"the original of the first character")
    -- A fight while restoring is said: nothing tries that again by itself.
    w=client({own(-333.3)},3) w.setup() w.boot() fight,waiting=false,{}
    w.env.InCombatLockdown=function() return fight end w.env.C_Timer.After=function(_,fn) waiting[#waiting+1]=fn end
    w.back() fight=true tick() assert(#w.said>0,"a restore cut short must be named")
    -- An error after the layout ends the step.
    w=client({own(-333.3)},3) w.ui.CommitSetupPositions=function() error("late") end w.ui.ShowWelcome(true) w.ui.welcome.preset=false
    flow=w.ui.welcome.flow flow.Next() flow.Skip() flow.Run() assert(not flow.Busy() and flow.State("layout")=="failed")

    -- Own changes between setups are kept as well, the oldest state stays number 1 beyond the limit.
    w=client({own(-333.3)},3) before=w.state()
    w.setup() w.boot()
    local last
    for i=1,9 do
        w.store.layouts[1].systems[2].anchorInfo.offsetX=i*10 w.boot()
        last=clone(w.store) w.setup() w.boot()
    end
    assert(#w.account.Forever.ui.layoutBackups==6)
    w.back() assert(equal(last,w.store),"without a number the last setup is undone")
    w.boot() w.back(1) assert(equal(before.store,w.store) and equal(before.positions,w.account.Forever.ui.positions))
    w.boot() w.back(99) assert(equal(before.store,w.store))

    -- Another layout was active: it is selected again, ours gets its old content back.
    w=client({own(-333.3),own(5,1,"Other")},4) before=w.state()
    w.setup() assert(w.store.activeLayout==3)
    w.boot() w.back() assert(equal(before,w.state()))
    w.boot() w.ui.CheckRestoredLayout() assert(w.ui.layoutRestoreConfirmed)

    -- A preset was active and ours did not exist: the preset is active again, positions return, the new layout stays unused.
    w=client({},1) before=w.state()
    w.setup() assert(w.store.activeLayout==3)
    w.boot() w.back()
    assert(w.store.activeLayout==1 and equal(before.positions,w.account.Forever.ui.positions) and w.account.Forever.bags.rx==400)

    -- Ours was deleted after the setup: it is added again.
    w=client({own(-333.3)},3) before=w.state()
    w.setup() w.boot() w.store={layouts={},activeLayout=1} w.boot() w.back()
    assert(equal(before,w.state()))

    -- Astra review F3: what cannot succeed changes nothing, bars included, and only what WoW really stored counts as success.
    for _,case in ipairs({"capture","edit","display","saveNoOp","saveFalse","saveThrows","select","barRefused","normal"}) do for _,new in ipairs({false,true}) do
        if not (new and case:find("^save")) then
            w=client(new and {own(5,1,"Other")} or {own(-333.3)},new and 1 or 3) before=w.state()
            if case=="capture" then w.ui.CaptureLayout=function() end
            elseif case=="edit" then w.env.EditModeManagerFrame:Show()
            elseif case=="display" then w.ui.IsSupportedDisplay=function() return false end
            elseif case=="saveNoOp" then w.env.C_EditMode.SaveLayouts=function() end
            elseif case=="saveFalse" then w.env.C_EditMode.SaveLayouts=function() return false end
            elseif case=="saveThrows" then w.env.C_EditMode.SaveLayouts=function() error("refused") end
            elseif case=="select" then
                -- Written, but WoW keeps another layout active.
                if not new then w.store.layouts[2]=own(5,1,"Other") w.store.activeLayout=4 w.boot() before=w.state() end
                w.env.C_EditMode.SetActiveLayout=function() end
            elseif case=="barRefused" then
                local set=w.env.Settings.SetValue w.env.Settings.SetValue=function(n,v) if n:match("%d$")~="4" then set(n,v) end end
            end
            local n,ok,why=0
            w.ui.ApplySetupLayout(function(...) n=n+1 ok,why=... end)
            assert(n==1,case.." answers "..n)
            if case=="normal" then assert(ok and w.bars[3] and w.bars[4] and w.ui.SameEditLayout(w.ui.SetupLayoutTemplate(),w.store.layouts[#w.store.layouts]))
            else
                assert(not ok and type(why)=="string" and equal(before,w.state()),case..(new and " new" or "")..": "..tostring(ok).." bars "..tostring(w.bars[3])..tostring(w.bars[4]))
                assert(not w.ui.setupLayoutUndo and not w.ui.setupBarsUndo)
            end
        end
    end end
    -- A later change of the player is not taken back with it.
    w=client({own(-333.3)},3)
    do
        local fn w.env.C_Timer.After=function(_,f) fn=f end
        local ok w.ui.ApplySetupLayout(function(r) ok=r end)
        w.store.layouts[1].systems[1].anchorInfo.offsetX=777 for _=1,30 do local f=fn fn=nil if f then f() end end
        assert(ok==false and w.store.layouts[1].systems[1].anchorInfo.offsetX==777 and not w.bars[3],"a later change")
    end
    -- Another layout chosen by the player while the setup still waits stays chosen: where nothing was stored, where our layout gets its old
    -- content back, and where our new one leaves the list again and moves the numbers. The writes of the setup are taken back all the same.
    for _,case in ipairs({"saveNoOp","before","new","reuse"}) do for _,choice in ipairs({"none","preset","layout"}) do
        local list={own(5,1,"Other"),own(6,1,"Third")}
        if case~="new" then table.insert(list,1,own(-333.3)) end
        w=client(list,case=="new" and 3 or 4)
        local api,manager,fn=w.env.C_EditMode,w.env.EditModeManagerFrame
        if case=="saveNoOp" then api.SaveLayouts=function() end
        elseif case=="new" then
            function manager:ImportLayout(layout,kind,name) -- In front of the others, whose numbers move with the active one.
                layout.layoutType,layout.layoutName=kind,name table.insert(w.store.layouts,1,clone(layout)) w.store.activeLayout=w.store.activeLayout+1 api.SetActiveLayout(w.store.activeLayout)
            end
        elseif case=="reuse" then w.ui.ReuseSetupLayout=function() return true end end
        local lists=clone(w.store.layouts)
        local function name() return manager.layoutInfo.layouts[w.store.activeLayout].layoutName end
        w.env.C_Timer.After=function(_,f) fn=f end
        local result w.ui.ApplySetupLayout(function(r) result=r end)
        assert(name()=="NoRushFlow",case.." selected by the setup")
        -- What is stored and selected already, the last look still refuses. Without a stored layout the setup waits its two seconds.
        if case~="saveNoOp" then manager.IsForbidden=function() return true end end
        for n=1,30 do
            if n==(case=="saveNoOp" and 4 or 1) and choice~="none" then api.SetActiveLayout(choice=="preset" and 2 or #manager.layoutInfo.layouts) end
            local f=fn fn=nil if f then f() end
        end
        assert(result==false,case.." "..choice..": "..tostring(result))
        assert(name()==(choice=="preset" and "Classic" or choice=="layout" and "Third" or "Other"),case.." "..choice..": active is "..tostring(name()))
        assert(equal(lists,w.store.layouts) and not w.bars[3] and not w.bars[4],case.." "..choice..": the writes stay")
        assert(not w.ui.setupLayoutUndo)
    end end
    -- A fight in between: the setup starts again. If that fails, the layout chosen since the first try is the one to go back to.
    for _,later in ipairs({false,true}) do
        w=client({own(-333.3),own(5,1,"Other"),own(6,1,"Third")},4)
        local fn local fight=false
        w.env.InCombatLockdown=function() return fight end w.env.C_Timer.After=function(_,f) fn=f end
        local result w.ui.ApplySetupLayout(function(r) result=r end)
        fight=true local f=fn fn=nil f() assert(result==false and w.store.activeLayout==3)
        if later then w.env.C_EditMode.SetActiveLayout(5) end
        fight=false w.ui.ApplySetupLayout(function(r) result=r end) assert(w.store.activeLayout==(later and 5 or 3),"selected over the later choice")
        w.ui.SameEditLayout=function() return false end
        for _=1,30 do local f=fn fn=nil if f then f() end end
        assert(result==false and w.store.activeLayout==(later and 5 or 4),"after a fight: "..w.store.activeLayout)
    end
    -- Third review of F3: the choice of the setup counts once. From the moment it was seen active the setup never selects anything over
    -- another choice, in whichever look of its two seconds that falls, whether WoW stores the layout or not, and with Edit Mode free or not.
    local function watched(list,active,first) -- `first`: how WoW answers the first selection of the setup.
        local w=client(list or {own(-333),own(33,1,"Other"),own(21,1,"Third")},active or 4)
        local api=w.env.C_EditMode
        local set,calls=api.SetActiveLayout,0
        w.queue={} w.env.C_Timer.After=function(_,f) w.queue[#w.queue+1]=f end
        api.SetActiveLayout=function(i)
            calls=calls+1
            assert(not w.chosen or i==w.chosen,"the setup selects "..i.." over "..tostring(w.chosen))
            if calls==1 and first then return first(function() set(i) end) end
            set(i)
        end
        function w.choose(i) set(i) w.chosen=i end
        function w.start() w.ui.ApplySetupLayout(function(r) w.result=r end) end
        function w.run(n,at) for i=1,n or 60 do if at then at(i) end local f=table.remove(w.queue,1) if f then f() elseif not at then break end end end
        return w,api
    end
    for _,save in ipairs({true,false}) do for _,blocked in ipairs({false,true}) do for choice=0,20 do
        local w,api=watched()
        if not save then api.SaveLayouts=function() end end
        w.start() assert(w.store.activeLayout==3)
        w.run(25,function(i)
            if i==choice then w.choose(5) end
            if blocked and i==math.max(choice,1) then w.env.EditModeManagerFrame.IsForbidden=function() return true end end
        end)
        local want=choice>0 and 5 or save and not blocked and 3 or 4
        assert(w.result~=nil and w.store.activeLayout==want,("save %s blocked %s look %d: %s instead of %d"):format(tostring(save),tostring(blocked),choice,tostring(w.store.activeLayout),want))
        if choice==0 then assert(w.result==(save and not blocked)) end
        if not w.result then assert(not w.bars[3] and not w.ui.setupLayoutUndo and w.store.layouts[1].systems[1].anchorInfo.offsetX==-333) end
    end end end
    -- WoW did not take the first selection: one more try, but only while everything is still as it was before.
    for _,choice in ipairs({0,1,2,5}) do
        local w=watched(nil,nil,function() end)
        w.start() assert(w.store.activeLayout==4)
        w.run(40,function(i) if i==choice then w.choose(5) end end)
        assert(w.store.activeLayout==(choice>0 and 5 or 3) and w.result==(choice==0 or choice==5),"not confirmed, look "..choice..": "..w.store.activeLayout)
    end
    -- WoW confirms late, and the player goes back to the layout from before between two looks. That is a choice as well.
    do
        local late local w=watched(nil,nil,function(fn) late=fn end)
        w.start() late() w.fire("EDIT_MODE_LAYOUTS_UPDATED") w.choose(4) w.run()
        assert(w.store.activeLayout==4 and w.result==false,"back to the earlier one: "..w.store.activeLayout)
    end
    -- The setup starts again after a fight. Confirmed before it: every other choice stays, the earlier one too, and nothing is written over
    -- it. Not confirmed and unchanged: it selects as usual.
    for _,save in ipairs({true,false}) do for _,case in ipairs({"none","other","earlier","other later","not confirmed","not confirmed, other"}) do
        local open=case:find("^not confirmed")
        local w,api=watched(nil,nil,open and function() end or nil)
        if not save then api.SaveLayouts=function() end end
        local fight=false w.env.InCombatLockdown=function() return fight end
        w.start() fight=true w.run() assert(w.result==false and w.store.activeLayout==(open and 4 or 3))
        if case=="other" or case=="not confirmed, other" then w.choose(5) elseif case=="earlier" then w.choose(4) end
        fight=false w.start()
        if case=="other later" then w.choose(5) end
        w.run()
        local want=case:find("other") and 5 or case=="earlier" and 4 or save and 3 or 4
        assert(w.store.activeLayout==want and w.result==(want==3),case..(save and "" or ", not stored")..": "..w.store.activeLayout.." "..tostring(w.result))
        if want~=3 then assert(not w.bars[3] and not w.ui.setupLayoutUndo and w.store.layouts[1].systems[1].anchorInfo.offsetX==-333,case..": the writes stay")
            -- A new click is a new request.
            if save then w.chosen=nil w.start() w.run() assert(w.store.activeLayout==3 and w.result==true,case..": new click") end
        end
    end end
    -- Fourth review of F3: WoW takes only the second selection, and a fight begins before the next look. The setup has seen its choice active,
    -- with or without a message of WoW. Going back to the earlier layout is a choice then, for the whole time.
    for _,save in ipairs({true,false}) do for _,told in ipairs({true,false}) do for _,at in ipairs({"before the fight","after the fight"}) do
        for _,choice in ipairs({0,4,5}) do
            local w,api=watched(nil,nil,function() end)
            if not save then api.SaveLayouts=function() end end
            local fight=false w.env.InCombatLockdown=function() return fight end
            local what=("second try, save %s, told %s, %d %s: "):format(tostring(save),tostring(told),choice,at)
            w.start() assert(w.store.activeLayout==4,what.."first try")
            w.run(1) assert(w.store.activeLayout==3 and w.result==nil,what.."no final answer before the next look")
            if told then w.fire("EDIT_MODE_LAYOUTS_UPDATED") end
            if choice>0 and at=="before the fight" then w.choose(choice) end
            fight=true w.run() assert(w.result==false)
            if choice>0 and at=="after the fight" then w.choose(choice) end
            fight=false w.result=nil w.start()
            assert(choice==0 or w.store.activeLayout==choice,what.."selected over it at once")
            w.run()
            local want=choice>0 and choice or save and 3 or 4
            assert(w.store.activeLayout==want and w.result==(want==3),what..w.store.activeLayout.." "..tostring(w.result))
            if want~=3 then assert(not w.bars[3] and not w.ui.setupLayoutUndo and w.store.layouts[1].systems[1].anchorInfo.offsetX==-333,what.."the writes stay") end
        end
    end end end
    -- WoW refuses every selection: not seen active, so no success and nothing left behind.
    for _,fought in ipairs({true,false}) do
        local w,api=watched() local calls,fight=0,false
        api.SetActiveLayout=function() calls=calls+1 end w.env.InCombatLockdown=function() return fight end
        w.start() w.run(1)
        if fought then fight=true w.run() fight=false w.start() end
        w.run()
        assert(calls==(fought and 4 or 2) and w.result==false and w.store.activeLayout==4 and not w.bars[3] and not w.ui.setupLayoutUndo,"refused: "..calls)
    end
    -- A layout of its own that was not there before, put in front of the others: the same, with their numbers moved.
    for _,choice in ipairs({0,1}) do for _,save in ipairs({true,false}) do
        local w=watched({own(33,1,"Other"),own(21,1,"Third")},3) local manager=w.env.EditModeManagerFrame
        function manager:ImportLayout(layout,kind,name)
            layout.layoutType,layout.layoutName=kind,name table.insert(w.store.layouts,1,clone(layout)) w.store.activeLayout=w.store.activeLayout+1
            w.env.C_EditMode.SaveLayouts(clone(w.store))
        end
        w.start()
        local function active() return manager.layoutInfo.layouts[w.store.activeLayout].layoutName end
        assert(active()=="NoRushFlow")
        if not save then manager.IsForbidden=function() return true end end
        w.run(40,function(i) if i==choice then w.choose(5) end end)
        assert(active()==(choice>0 and "Third" or save and "NoRushFlow" or "Other") and w.result==(save and choice==0),"new layout, look "..choice..": "..active())
    end end
    -- No readable state, no write. Combat and an open Edit Mode refuse the way back.
    w=client({own(-333.3)},3) before=w.state()
    w.ui.CaptureLayout=function() end
    w.setup() assert(w.writes==0 and equal(before.store,w.store) and equal(before.positions,w.account.Forever.ui.positions))
    w=client({own(-333.3)},3) w.setup() w.boot()
    local after=clone(w.store)
    w.env.EditModeManagerFrame:Show() w.back() assert(equal(after,w.store)) w.env.EditModeManagerFrame:Hide()
    w.env.InCombatLockdown=function() return true end w.back() assert(equal(after,w.store) and not w.ui.RestoreLayoutBackup(1))
    w.env.InCombatLockdown=function() return false end
    -- WoW stored something else: the check says so and the backup stays.
    w.back() w.store.layouts[1].systems[1].anchorInfo.offsetX=0 w.boot() w.ui.CheckRestoredLayout()
    assert(not w.ui.layoutRestoreConfirmed and #w.account.Forever.ui.layoutBackups>=1)
    print("Forever layout backup and restore OK")
end

local rotationStarts = 0
-- An active old UI suppresses its replacement, including its event listeners.
local _, isolated, login = run(16001, { active = { Foreverbuddyui = true } })
isolated.NRF.InitializeRotation = function() rotationStarts = rotationStarts + 1 end
isolated.NRF.InitializeGatherHighlight = nil
isolated.NRF.CreateMinimap = function() end
login("PLAYER_LOGIN")
assert(rotationStarts == 1 and not isolated.UI)

-- Login activates rotation in both clients, including the macro update and error filter.
for _, client in ipairs(ONLY({ { 120105, "AzerothBuddyUI" }, { 16001, "Foreverbuddyui" } })) do
    local env, namespaces, fire = run(client[1], { active = { [client[2]] = true } })
    local addon = namespaces.NRF
    local now, displayed = 10, {}
    local oldBody = "#showtooltip\n/brq\n/castsequence reset=target Zorn"
    local currentBody = oldBody
    local key = client[1] == 120105 and "NRFRot4" or "BuddyRot4"
    local legacy = { key = key, label = "Zorn", steps = {{name = "Zorn"}}, resetMode = "target", body = oldBody }
    addon.char.rotations = { legacy }
    addon.Bars.MacroLookup = function(key)
        assert(key == legacy.key)
        return 121, "character"
    end
    env.GetMacroInfo = function() return legacy.key, 134400, currentBody end
    env.EditMacro = function(index, key, _, body)
        assert(index == 121 and key == legacy.key)
        currentBody = body
    end
    env.GetTime = function() return now end
    env.UIErrorsFrame = env.CreateFrame()
    env.UIErrorsFrame.IsForbidden = function() return false end
    env.UIErrorsFrame.IsProtected = function() return false end
    env.UIErrorsFrame:SetScript("OnEvent", function(_, _, _, message) displayed[#displayed + 1] = message end)
    addon.CreateMinimap = function() end
    addon.InitializeGatherHighlight = nil
    -- BuddyRotation's empty placeholder command must not keep NoRushFlow from starting.
    env.SlashCmdList.BUDDYROTATION = function() end
    fire("PLAYER_LOGIN")

    if client[1]==16001 then
        -- This private build neither imports nor rewrites the old per-character list (NRFRotationStore, migrateLegacy).
        assert(#addon.db.rotationStore.MAGE.specs[1]==0 and currentBody==oldBody and legacy.body==oldBody)
    else
        assert(currentBody==oldBody and not addon.db.rotationStore and not addon.char.rotationsMigrated)
    end
    assert(addon.char.rotations[1]==legacy)
    assert(env.SLASH_NRFROTATION1 == "/nrfrotation" and env.SLASH_NRFROTATION2 == "/buddyrotation")
    assert(env.SLASH_NRFROTATIONQUIET2 == "/brq")
    local opened = false
    env.PlayerSpellsUtil = { ToggleSpellBook = function() opened = true end }
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened)
    opened = false
    env.PlayerSpellsUtil = { OpenToSpellBookTab = function() opened = true end }
    env.SlashCmdList.NORUSHFLOW("rotation")
    assert(opened, "current Blizzard spellbook function must be used")
    local opens = 0
    env.PlayerSpellsUtil = { OpenToSpellBookTab = function() opens = opens + 1 end }
    env.SlashCmdList.NORUSHFLOW("rota")
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opens == 2, "every call must open the spellbook again")
    env.PlayerSpellsUtil = { ToggleSpellBook = function() opened = true end }
    opened = false
    env.SlashCmdList.NORUSHFLOW("rota")
    assert(opened, "/nrf rota must open the rotation editor")
    local frame = env.UIErrorsFrame
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Nicht genug Energie")
    env.SlashCmdList.NRFROTATIONQUIET()
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Nicht genug Energie")
    frame.handler(frame, "UI_INFO_MESSAGE", 2, "Info")
    now = now + .3
    frame.handler(frame, "UI_ERROR_MESSAGE", 1, "Außerhalb der Rotation")
    assert(#displayed == 3 and displayed[1] == "Nicht genug Energie"
        and displayed[2] == "Info" and displayed[3] == "Außerhalb der Rotation")
end

do
    local env, namespaces = run(120105)
    local addon = namespaces.NRF
    local assistantID = 1229376
    local assistantName = "Einzeltasten-Assistent"
    env.C_AssistedCombat = {
        IsAvailable = function() return true end,
        GetActionSpell = function() return assistantID end,
    }
    local totemID, totemName, rainID, rainName = 444995, "Wogendes Totem", 73920, "Heilender Regen"
    env.FindBaseSpellByID = function(id) return id == totemID and rainID or id end
    env.C_Spell = { GetSpellInfo = function(id)
        if id == totemID or id == totemName then return { name = totemName, iconID = 7, spellID = totemID } end
        if id == rainID then return { name = rainName, iconID = 8, spellID = rainID } end
        if id == "Gedankenschinden" or id == 15407 then return { name = "Gedankenschinden", iconID = 9, spellID = 15407 } end
        if id == assistantID then return { name = assistantName, iconID = 42 } end
    end }
    local assistant = addon.GetRotationSpells()[1]
    assert(assistant.name == assistantName and assistant.icon == 42 and assistant.assistant == assistantID)
    env.C_AssistedCombat.IsAvailable = function() return false end
    assert(#addon.GetRotationSpells() == 0)

    local macros, secureButtons = {}, {}
    addon.Bars.MacroLookup = function(key)
        return macros[key] and key or nil, macros[key] and "character" or "missing"
    end
    -- Supply a matching, pre-existing character macro for each valid plan.
    -- The launcher and runner contents below are still checked individually.
    local compile=addon.RotationCompiler.Compile
    addon.RotationCompiler.Compile=function(record,context)
        local plan,problem=compile(record,context)
        if plan then macros[record.key]={icon=134400,body=plan.body}; record.body=plan.body end
        return plan,problem
    end
    local writes=0
    env.CreateMacro=function() writes=writes+1 end
    env.EditMacro=env.CreateMacro
    env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, ...)
        local frame = create(kind, name, ...)
        if kind == "Button" then
            secureButtons[name] = frame
            frame.RegisterForClicks = function() end
            function frame:SetAttribute(key, value) self[key] = value end
            function frame:GetAttribute(key) return self[key] end
        end
        return frame
    end
    local mouseover, friendly, icons
    local function snippet(source)
        local chunk=assert(loadstring("return function(self,newstate)\n"..source.."\nend"))
        setfenv(chunk, {SecureCmdOptionParse=function(condition)
            if condition=="[@mouseover,help,nodead] mouseover" then return mouseover and "mouseover" or nil end
            assert(condition=="[help,nodead] target; player", condition)
            return friendly and "target" or "player"
        end})
        return chunk()
    end
    env.SecureHandlerWrapScript = function(frame, event, owner, source)
        assert(event=="OnClick" and owner==frame)
        frame.press=snippet(source)
        function frame:CallMethod(method)
            assert(method=="RefreshRotationIcon")
            icons=(icons or 0)+1
        end
    end
    env.RegisterStateDriver=function(frame, state, rule)
        assert(state=="rotationcombat" and rule=="[combat] in; out")
        frame.combat=snippet(frame["_onstate-rotationcombat"])
    end
    addon.char.rotations = {
        { key = "NRFRot1", label = "Assistant", resetMode = "target", steps = { assistant } },
        { key = "NRFRot2", label = "Mixed", resetMode = "none", steps = { {name = "Zorn"}, assistant } },
        { key = "NRFRot3", label = "Mixed target reset", resetMode = "target", steps = { assistant, {name = "Zorn"} } },
        { key = "NRFRot4", label = "Totem", resetMode = "none", combatPriority = true, priority = { totemID },
            steps = { {name = "Zorn"}, {name = totemName} } },
        { key = "NRFRot5", label = "Totem step", resetMode = "none", steps = { {name = totemName}, {name = "Zorn"} } },
        { key = "NRFRot8", label = "Blocks", resetMode = "combat",
            steps = { {name = "A", macro = "/cast A\n/cast B", repeats = 2}, {name = "C", macro = "/cast C"} } },
        { key = "NRFRot9", label = "Heal", preset = "heal", resetMode = "combat",
            steps = { {name = "Lesser Heal", mouseover = true}, {name = "Renew", mouseover = true} } },
        { key = "NRFRot6", label = "Channel", resetMode = "none", steps = { {name = "Zorn"}, {name = "Gedankenschinden"} } },
        { key = "NRFRot7", label = "Channel target reset", resetMode = "target", priority = { totemID },
            steps = { {name = "Zorn"}, {name = "Gedankenschinden", repeats = 2} } },
    }
    for _,record in ipairs(addon.char.rotations) do record.body="pending" end
    addon.db.rotationStore={MAGE={serial=8,specs={[62]=addon.char.rotations}}}
    addon.InitializeRotation()
    assert(macros.NRFRot1.body:find("/cast " .. assistantName, 1, true))
    assert(macros.NRFRot2.body:find("/click NRFSequenceNRFRot2", 1, true))
    assert(secureButtons.NRFSequenceNRFRot2.step2 == assistantID)
    assert(not macros.NRFRot3)
    -- Ground spells (Retail totems) go to the target or the player, never to the placement cursor.
    -- Ground spells get an own macro line: healing at the player's feet, via the base spell (the
    -- replacement's own name shows the placement cursor). The sequence button skips them.
    local body = macros.NRFRot4.body
    assert(body:find("/castsequence [combat,@player] reset=target/combat " .. rainName .. ", null", 1, true),
        "a healing ground cooldown goes to the player, once per target or fight")
    assert(select(2, body:gsub(rainName, "")) == 1, "a spell both cooldown and step gets one line")
    assert(macros.NRFRot5.body:find("/castsequence [@player] reset=target/combat " .. rainName .. ", null", 1, true),
        "a ground step gets its own line")
    -- Macro block steps: the button runs the block as macrotext and the visible macro only clicks it.
    local blockRunner = secureButtons.NRFSequenceNRFRot8
    assert(macros.NRFRot8.body == "/nq\n/click NRFSequenceNRFRot8", macros.NRFRot8.body)
    assert(blockRunner.count == 3 and blockRunner.type == "macro" and blockRunner.macrotext == "/cast A\n/cast B")
    assert(blockRunner.block2 == "/cast A\n/cast B" and blockRunner.block3 == "/cast C" and blockRunner.spell == nil)
    -- Execute the actual handler snippets with only the documented inputs mocked.
    blockRunner:press()
    assert(blockRunner.next==2 and blockRunner.macrotext==blockRunner.block1)
    blockRunner:combat("in")
    assert(blockRunner.next==2)
    blockRunner:press()
    blockRunner:press()
    assert(blockRunner.next==1 and blockRunner.macrotext=="/cast C")
    blockRunner:press()
    blockRunner:combat("out")
    assert(blockRunner.next==1 and icons==5)
    blockRunner.count=0
    blockRunner:press()
    assert(blockRunner.next==1 and icons==5)
    blockRunner.count=3
    local healer=secureButtons.NRFSequenceNRFRot9
    mouseover, friendly=true,true
    healer:press()
    assert(healer.unit=="mouseover" and healer.spell=="Lesser Heal")
    mouseover=false
    healer:press()
    assert(healer.unit=="target" and healer.spell=="Renew")
    friendly=false
    healer:press()
    assert(healer.unit=="player" and healer.spell=="Lesser Heal")
    healer:combat("out")
    assert(healer.next==1)
    -- Even block macros leave the original Retail bindings unchanged.
    do
        local bound, cleared = {}, 0
        env.MultiBarBottomLeftButton1, env.MultiBarBottomLeftButton2 = {action = 61}, {action = 62}
        env.GetActionText = function(slot) return slot == 61 and "NRFRot8" or "NRFRot5" end
        env.GetBindingKey = function(command) if command:find("MULTIACTIONBAR1BUTTON", 1, true) then return command:sub(-1) == "1" and "F" or "G" end end
        env.RegisterStateDriver = function() end
        env.ClearOverrideBindings = function() cleared = cleared + 1; bound = {} end
        env.SetOverrideBindingClick = function(_, _, key, button) bound[key] = button end
        local previous = env.CreateFrame
        env.CreateFrame = function(...)
            local frame = previous(...)
            frame.SetAttribute = function(self, key, value) rawset(self, key, value) end
            return frame
        end
        addon.BindBlockKeys()
        assert(not next(bound) and writes==0, "no automatic macro or binding writes")
        addon.BindBlockKeys()
        assert(cleared == 0, "unchanged bindings are left alone")
        -- Bar add-ons name their own binding; a macro without any key is reported once.
        env.MultiBarBottomLeftButton1, env.MultiBarBottomLeftButton2 = nil, nil
        env.ElvUI_Bar2Button3 = {_state_action = 61, keyBoundTarget = "ELVUIBAR2BUTTON3"}
        env.BT4Button5 = {action = 61}
        env.GetBindingKey = function(command)
            if command == "ELVUIBAR2BUTTON3" then return "SHIFT-F" end
            if command == "CLICK BT4Button5:Keybind" then return "BUTTON4" end
        end
        addon.BindBlockKeys()
        assert(not next(bound) and cleared==0, "bar add-on keys remain untouched")
        local notes, previousPrint = 0, env.print
        env.print = function() notes = notes + 1 end
        env.GetBindingKey = function() end
        addon.BindBlockKeys()
        addon.BindBlockKeys()
        assert(notes == 0, "no request to rebind keys")
        env.print = previousPrint
        env.GetActionText = function() return nil end
        addon.BindBlockKeys()
        assert(bound.F == nil and bound["SHIFT-F"] == nil, "binding released")
    end
    -- A channeled spell keeps its channel: every other line waits for it with [nochanneling].
    assert(macros.NRFRot6.body:find("/click [nochanneling] NRFSequenceNRFRot6", 1, true), macros.NRFRot6.body)
    assert(secureButtons.NRFSequenceNRFRot6.rotationBody == macros.NRFRot6.body)
    local channel = macros.NRFRot7.body
    assert(channel:find("[nochanneling] reset=target Zorn, Gedankenschinden, Gedankenschinden", 1, true), channel)
    assert(channel:find("/castsequence [nochanneling,@player] reset=target/combat " .. rainName, 1, true), channel)
    assert(not macros.NRFRot5.body:find("nochanneling", 1, true), "plain sequences stay unguarded")
    for _, key in ipairs({"NRFRot4", "NRFRot5"}) do
        local runner = secureButtons["NRFSequence" .. key]
        assert(runner.count == 1 and runner.step1 == "Zorn", "the sequence button skips ground steps")
    end
end

-- Outdated macros and hand-edited text stay unchanged on Retail. Macros are preserved whatever
-- their name or text resembles.
do
    local env, namespaces = run(120105, {})
    env.UnitClass = function() return "MAGE", "MAGE" end
    env.GetSpecializationInfo = function() return 62 end
    local addon = namespaces.NRF
    local macros, edits = {}, {}
    local function user(key, body) macros[key] = {icon = 1, body = body} end
    user("NRFRot1", "/stale old text")
    user("NRFRot2", "/hand edited")
    for key, body in pairs({NRFRotation1 = "/click NRFSequenceNRFRot1", MyNRFRot1 = "/nq", NRFRot = "/brq",
        NRFRot1x = "/click NRFSequenceNRFRot1", BuddyRot = "/nq", Buddy1 = "/click NRFSequenceNRFRot1",
        ["nrfrot1"] = "/nq"}) do user(key, body) end
    local untouched = {}
    for key, entry in pairs(macros) do untouched[key] = entry.body end
    addon.Bars.MacroLookup = function(key) return macros[key] and key or nil, macros[key] and "character" or "missing" end
    env.CreateMacro = function(key, icon, body) macros[key] = {icon = icon, body = body} end
    env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
    env.EditMacro = function(key, name, icon, body)
        edits[#edits + 1] = key
        assert(key == name and macros[key], "only the sequence's own macro is rewritten")
        macros[key].icon, macros[key].body = icon, body
    end
    env.DeleteMacro = function() error("macros are never deleted on load") end
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, ...)
        local frame = create(kind, name, ...)
        if kind == "Button" then
            frame.RegisterForClicks = function() end
            function frame:SetAttribute(key, value) self[key] = value end
            function frame:GetAttribute(key) return self[key] end
        end
        return frame
    end
    env.SecureHandlerWrapScript = function() end
    addon.char.rotations = {
        {key = "NRFRot1", label = "Alt", resetMode = "none", steps = {{name = "Zorn"}}, body = "/older still"},
        {key = "NRFRot2", label = "Neu", resetMode = "none", steps = {{name = "Zorn"}}, macroFormat = 2, body = "/something"},
    }
    addon.char.rotationSerial = 2
    addon.db.rotationStore={MAGE={serial=2,specs={[62]=addon.char.rotations}}}
    addon.InitializeRotation()
    assert(macros.NRFRot1.body=="/stale old text")
    assert(macros.NRFRot2.body == "/hand edited", "a current sequence keeps a hand-edited macro")
    assert(#edits == 0, table.concat(edits, ","))
    for key, body in pairs(untouched) do
        if key ~= "NRFRot1" then assert(macros[key].body == body, key .. " must stay as it is") end
    end
    local records = addon.db.rotationStore.MAGE.specs[62]
    assert(records[1].body=="/older still" and not records[1].macroFormat)
    local IsAddonMacro = addon.RotationCompiler.IsAddonMacro
    for _, key in ipairs({"NRFRot1", "NRFRot12", "BuddyRot7"}) do assert(IsAddonMacro(key), key) end
    for _, key in ipairs({"NRFRotation1", "MyNRFRot1", "NRFRot", "NRFRot1x", "BuddyRot", "nrfrot1", ""}) do
        assert(not IsAddonMacro(key), tostring(key))
    end
end

-- The Retail style is fixed and does not rewrite a saved legacy choice.
do
    local function variantOf(ui)
        local env, namespaces, _, _, project = run(120105, { storage = { NoRushFlowDB = { Retail = { ui = ui } }, NoRushFlowCharDB = {} } })
        return project.auroraVariant, env.NoRushFlowDB.Retail.ui.auroraVariant
    end
    local active, saved = variantOf({ auroraVariant = "dark", kompakt = { enabled = true } })
    assert(active == "mondstahl" and saved == "dark", "active style, saved variant untouched")
    active, saved = variantOf({ auroraVariant = "dark", kompakt = { enabled = false } })
    assert(active == "mondstahl" and saved == "dark", "legacy switch and variant untouched")
    assert(variantOf({ kompakt = { enabled = true } }) == "mondstahl")
    assert(variantOf({}) == "mondstahl", "the compact UI is always on")
    -- The compact font goes to every NoRushFlow font setting only while the preset is on.
    local function fontOf(ui)
        local _, _, _, _, project = run(120105, { storage = { NoRushFlowDB = { Retail = { ui = ui } }, NoRushFlowCharDB = {} } })
        return project.PresetFontFile
    end
    local file = fontOf({ kompakt = { enabled = true } })
    assert(file and file:find("FiraSansCondensed", 1, true), "preset on: Fira")
    assert(fontOf({ kompakt = { enabled = false } }) ~= nil and fontOf({}) ~= nil, "always on: Fira")
end

-- Rotations belong to class and specialization: a second character of the same class and spec
-- sees them. Retail login leaves legacy records untouched and does not create missing specs.
do
    local specID = 62
    local function login(account, character, class)
        local env, namespaces, fire = run(120105, { storage = { NoRushFlowDB = account, NoRushFlowCharDB = character } })
        env.UnitClass = function() return class, class end
        env.GetSpecializationInfo = function() return specID end
        local macros = {}
        local addon = namespaces.NRF
        addon.Bars.MacroLookup = function(key) return macros[key] and key or nil, macros[key] and "character" or "missing" end
        env.CreateMacro = function(key, icon, body) macros[key] = { icon = icon, body = body } end
        env.GetMacroInfo = function(key) return key, macros[key].icon, macros[key].body end
        local create = env.CreateFrame
        env.CreateFrame = function(kind, name, ...)
            local frame = create(kind, name, ...)
            if kind == "Button" then
                frame.RegisterForClicks = function() end
                function frame:SetAttribute(key, value) self[key] = value end
                function frame:GetAttribute(key) return self[key] end
            end
            return frame
        end
        env.SecureHandlerWrapScript = function() end
        return env, addon, macros, fire
    end
    local envA, addonA, macrosA = login(nil, nil, "MAGE")
    local oldList = {{ key = "NRFRot1", label = "Alt", resetMode = "none", steps = {{name = "Zorn"}} }}
    addonA.char.rotations, addonA.char.rotationSerial = oldList, 1
    addonA.InitializeRotation()
    assert(not addonA.db.rotationStore and not addonA.char.rotationsMigrated)
    addonA.db.rotationStore={MAGE={serial=1,specs={[62]=oldList}}}
    local store = addonA.db.rotationStore.MAGE
    assert(#store.specs[62] == 1 and store.specs[62][1].key == "NRFRot1" and store.serial >= 1)
    assert(not macrosA.NRFRot1 and #addonA.char.rotations == 1 and not addonA.char.rotationsMigrated)
    local accountA = envA.NoRushFlowDB

    -- Character B of the same class and spec sees A's sequence without automatic creation.
    local envB, addonB, macrosB = login(accountA, nil, "MAGE")
    addonB.InitializeRotation()
    assert(addonB.db.rotationStore.MAGE.specs[62][1].label == "Alt" and not macrosB.NRFRot1)
    assert(#addonB.db.rotationStore.MAGE.specs[62] == 1)

    -- A specialization switch swaps the list without errors and leaves the stored lists intact.
    local envS, addonS, _, fireS = login(accountA, nil, "MAGE")
    addonS.InitializeRotation()
    specID = 63
    fireS("PLAYER_SPECIALIZATION_CHANGED")
    assert(#addonS.db.rotationStore.MAGE.specs[62] == 1 and not addonS.db.rotationStore.MAGE.specs[63])
    specID = 62

    -- A different class does not see it.
    local _, addonC = login(accountA, nil, "WARRIOR")
    addonC.InitializeRotation()
    assert(not addonC.db.rotationStore.WARRIOR)

    -- Another character brings a conflicting macro name: the conflict is never silently resolved by renumbering.
    local _, addonD = login(accountA, nil, "MAGE")
    addonD.char.rotations = {{ key = "NRFRot1", label = "Anders", resetMode = "none", steps = {{name = "Frost"}} }}
    addonD.InitializeRotation()
    local list = addonD.db.rotationStore.MAGE.specs[62]
    assert(#list==1 and list[1].label=="Alt" and addonD.char.rotations[1].label=="Anders" and not addonD.char.rotationsMigrated)
end

local oldPosition = { x = 14, y = 15 }
local legacyChar = { actions = { slots = { [1] = { action = "spell", value = 5 } } } }
local oldUI = { positions = { player = oldPosition }, enabled = false }
local saved, skipped = run(16001, {
    active = { Foreverbuddy = true, Foreverbuddyui = true },
    legacyBuddy = true,
    storage = {
        ForeverbuddyDB = { mail = { recipient = "Valid" }, enabled = { mail = false } },
        ForeverbuddyCharDB = { rotations = { { key = "BuddyRot3" } } },
        ForeverbuddyuiDB = oldUI,
        ForeverbuddyuiCharDB = legacyChar,
        NoRushFlowDB = { Retail = { ui = { positions = { player = { x = 100 } } } } },
    },
})
assert(not skipped.NRF and not skipped.UI)
-- Nothing of the old add-ons is taken over, on no client and at neither time (Astra review F1). Own and old data stay as they are.
assert(saved.NoRushFlowDB.Retail.ui.positions.player.x == 100)
assert(not saved.NoRushFlowDB.Forever.ui and not saved.NoRushFlowDB.Forever.buddy and not next(saved.NoRushFlowCharDB.Forever))
assert(oldUI.positions.player == oldPosition and oldPosition.x == 14 and oldUI.enabled == false and legacyChar.actions.slots[1].value == 5)
for _, client in ipairs({ 16001, 120105 }) do
    local new = client == 16001
    local flavor, tools, look = new and "Forever" or "Retail", new and "Foreverbuddy" or "AzerothBuddy", new and "Foreverbuddyui" or "AzerothBuddyUI"
    for _, at in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN" }) do for _, own in ipairs({ false, true }) do
        local seed = { [tools .. "DB"] = { old = 1 }, [tools .. "CharDB"] = { old = 2, rotations = { { key = "BuddyRot3" } } },
            [new and look .. "DB" or look] = { old = 3, enabled = false }, [look .. "CharDB"] = { old = 4, welcomeVersion = "0.0.1" } }
        local storage = at == "ADDON_LOADED" and seed or {}
        if own then storage.NoRushFlowDB = { [flavor] = { ui = { mine = 5 }, buddy = { mine = 6, enabled = {} } } } end
        local said = 0
        local env, _, fire, timers = run(client, { legacyBuddy = true, active = { [tools] = true, [look] = true }, storage = storage })
        for key, value in pairs(seed) do env[key] = value end
        env.print = function(text) if tostring(text):find(tools, 1, true) then said = said + 1 end end
        fire("PLAYER_LOGIN")
        for _, callback in ipairs(timers) do callback() end
        local account, character = env.NoRushFlowDB[flavor], env.NoRushFlowCharDB[flavor]
        for _, section in ipairs({ account, character }) do for _, key in ipairs({ "buddy", "ui" }) do
            assert(not section[key] or not section[key].old and not section[key].rotations and section[key].enabled ~= false, flavor .. " " .. at .. " imported " .. key)
        end end
        if own then assert(account.ui.mine == 5 and account.buddy.mine == 6, "own data stays") end
        assert(said > 0, flavor .. " " .. at .. ": the note about the older add-ons stays")
        assert(seed[tools .. "CharDB"].rotations[1].key == "BuddyRot3" and seed[look .. "CharDB"].welcomeVersion == "0.0.1", "old data changed")
    end end
end

local fallback, _, fallbackEvent, fallbackTimers = run(120105, {
    active = { AzerothBuddy = true, AzerothBuddyUI = true },
    storage = { ScreenshotUIDB = { enabled = false, positions = { target = { x = 55 } } } },
})
assert(not fallback.NoRushFlowDB.Retail.ui, "Retail never imports legacy UI settings")
fallback.AzerothBuddyUICharDB = { welcomeVersion = "1.1.9" }
fallbackEvent("PLAYER_LOGIN")
for _, callback in ipairs(fallbackTimers) do callback() end
assert(not fallback.NoRushFlowCharDB.Retail.ui, "Retail never imports delayed settings")

-- NoRushFlow keeps priority over BuddyRotation. No client copies its sequences.
for _, client in ipairs(ONLY({ 16001, 120105 })) do
    local flavor = client == 16001 and "Forever" or "Retail"
    local standaloneData = { rotations = { { key = "BuddyRot5" } }, rotationSerial = 5 }
    local rotated, namespaces, fire, _, project = run(client, {
        active = { BuddyRotation = true },
        storage = {
            NoRushFlowDB = { [flavor] = { ui = { enabled = false } } },
            NoRushFlowCharDB = {},
            BuddyRotationCharDB = standaloneData,
        },
    })
    local addon = namespaces.NRF
    local mine = rotated.NoRushFlowCharDB[flavor].buddy
    assert(not mine.rotations and not mine.rotationSerial and #standaloneData.rotations == 1)
    assert(addon.rotationClaim and rotated.SlashCmdList.NRFROTATION == addon.rotationClaim,
        "NoRushFlow must claim the rotation before BuddyRotation's login handler runs")
    local disabled, disabledFor
    rotated.UnitName = function() return "Test" end
    rotated.C_AddOns.DisableAddOn = function(name, character) disabled, disabledFor = name, character end
    assert(addon.DisableOlderBuddy() and disabled == "BuddyRotation",
        "an older BuddyRotation that took the rotation must be switched off")
    -- Setup switches an active BuddyRotation off; without it nothing is touched.
    assert(disabledFor == "Test", "other characters keep BuddyRotation until they switch themselves")
    disabled, disabledFor = nil, nil
    assert(project.DisableBuddyRotation() and disabled == "BuddyRotation" and disabledFor == "Test")
    -- Without a readable name nothing is switched off, least of all for every character.
    disabled = nil
    rotated.UnitName = function() end
    assert(not addon.DisableOlderBuddy() and not project.DisableBuddyRotation() and not disabled)
    local touched
    local idleEnv, _, _, _, idleProject = run(client, { storage = { NoRushFlowDB = { [flavor] = { ui = { enabled = false } } }, NoRushFlowCharDB = {} } })
    idleEnv.C_AddOns.DisableAddOn = function() touched = true end
    assert(not idleProject.DisableBuddyRotation() and not touched)
    local started = 0
    addon.InitializeRotation = function() started = started + 1 end
    addon.InitializeGatherHighlight = nil
    addon.CreateMinimap = function() end
    addon.StartLayout = function() end
    fire("PLAYER_LOGIN")
    assert(started == 1, "NoRushFlow must start its rotation next to BuddyRotation")
end

-- One quiet note per character, only with own BuddyRotation sequences that are missing here, never in combat.
for _, client in ipairs(ONLY({ 16001, 120105 })) do
    local flavor = client == 16001 and "Forever" or "Retail"
    local function start(loaded, entry, noted, late)
        local data = { rotations = { entry } }
        local saved = { [flavor] = { buddySwitchNoted = noted } }
        local active = { BuddyRotation = loaded and not late }
        local env, spaces, fire, timers = run(client, { active = active, storage = {
            NoRushFlowDB = { [flavor] = { ui = { enabled = false } } }, NoRushFlowCharDB = saved, BuddyRotationCharDB = data } })
        active.BuddyRotation = loaded -- late: loaded after NoRushFlow. The TOC asks for no order.
        local addon, lines, combat = spaces.NRF, {}, false
        addon.InitializeRotation, addon.CreateMinimap, addon.StartLayout = function() end, function() end, function() end
        addon.InitializeGatherHighlight = nil
        env.print = function(text) if tostring(text):find("BuddyRotation", 1, true) then lines[#lines + 1] = text end end
        env.InCombatLockdown = function() return combat end
        env.GetTime = function() return 10 end
        local function login(fighting)
            combat = fighting
            fire("PLAYER_LOGIN")
            for _ = 1, 50 do
                if #timers == 0 then break end
                table.remove(timers, 1)()
            end
        end
        return lines, login, function() combat = false fire("PLAYER_REGEN_ENABLED") end, saved[flavor], data
    end
    local own = { key = "BuddyRot5", label = "Eigene", steps = { { name = "Fireball" } } }
    local lines, login, calm, saved, data = start(true, own)
    login(true)
    assert(#lines == 0 and not saved.buddySwitchNoted, flavor .. ": no note in combat")
    calm()
    assert(#lines == 1 and saved.buddySwitchNoted and lines[1]:find("/nrf rotation", 1, true) and lines[1]:find("/reload", 1, true))
    calm()
    assert(#lines == 1 and #data.rotations == 1 and data.rotations[1] == own and not own.preset, "said once, nothing changed")
    assert(not saved.rotationImported and not saved.buddy.rotations)
    local afterwards, enter = start(true, own, nil, true)
    enter(false)
    assert(#afterwards == 1, flavor .. ": BuddyRotation loaded after NoRushFlow is not noticed")
    for _, case in ipairs({ { true, own, true }, { false, own }, { true, { key = "A", label = "B", preset = "damage", steps = own.steps } }, { true } }) do
        local quiet, enter = start(case[1], case[2], case[3])
        enter(false)
        assert(#quiet == 0, flavor .. ": no reason for a note")
    end
end

local standaloneData = { rotations = { { key = "BuddyRot5" } }, rotationSerial = 5 }
local rotated = run(16001, {
    active = { BuddyRotation = true },
    storage = {
        NoRushFlowDB = { Forever = { ui = { enabled = false } } },
        NoRushFlowCharDB = { Forever = { buddy = { rotations = { { key = "BuddyRot3" } } } } },
        BuddyRotationCharDB = standaloneData,
    },
})
assert(#rotated.NoRushFlowCharDB.Forever.buddy.rotations == 1 and #standaloneData.rotations == 1, "the existing list stays, nothing is copied")
assert(rotated.NoRushFlowDB.Forever.ui.enabled == false)
rotated.SlashCmdList.NRFUI("off")

-- Open the whole /nrf menu through the real TOC load order. Locales load after
-- the shared files, so anything captured at load time would still be missing.

-- Open the whole /nrf menu through the real TOC load order. Locales load after
-- the shared files, so anything captured at load time would still be missing.
local function checkMenu(interface, enabled, design)
    local flavor = interface == 16001 and "Forever" or "Retail"
    local env, namespaces = run(interface, {storage={
        NoRushFlowDB={[flavor]={buddy={enabled={bars=enabled,characters=false,delves=false,omnium=false,
            transmog=false,meters=false,mail=false,consumables=false,rings=false}},ui=design and {design=design}}}
    }})
    -- Without a saved choice Retail starts with the action bars on, Forever with them off.
    if enabled == nil then enabled = flavor == "Retail" end
    local created = {}
    env.CreateFrame = function(kind, _, parent)
        local frame = widget(kind)
        frame.parent = parent
        function frame:HookScript(event, hook)
            local previous = self.scripts[event]
            self.scripts[event] = function(...)
                if previous then previous(...) end
                hook(...)
            end
        end
        -- FontStrings are regions, so collecting only CreateFrame misses
        -- the text of the option controls.
        function frame:CreateFontString()
            local label = widget("FontString")
            label.parent = self
            created[#created+1] = label
            return label
        end
        created[#created + 1] = frame
        return frame
    end
    env.CreateFont = function() return widget("Font") end
    env.UIParent, env.UISpecialFrames = widget("Frame"), {}
    -- One leveling guide besides Zygor is loaded (zentrale #72).
    local isLoaded = env.C_AddOns.IsAddOnLoaded
    env.C_AddOns.IsAddOnLoaded = function(name) return name=="APR" or isLoaded(name) end
    namespaces.NRF.Toggle()
    local addon, labels, buttons, content = namespaces.NRF, {}, {}, {}
    for _, frame in ipairs(created) do
        local label = rawget(frame, "label")
        if label then labels[label] = true end
        if label and frame.kind=="Button" then
            local group = frame.parent==addon.panel and buttons or content
            group[label]=frame
        end
    end
    for _, label in ipairs({ "5", "10", "20", "-", "+", "Off", "Open rotation" }) do
        assert(labels[label], interface .. " menu is missing " .. label)
    end
    assert((labels["Reload interface"] == true) == (flavor ~= "Retail"), "no reload button in Retail (zentrale #80)")
    assert(interface ~= 16001 or labels["Herbs / Ore: Off"])
    local modules
    for _,w in ipairs(created) do
        if w.kind=="Button" and w.label==(addon.Bars.title or "Action bar templates") and w~=addon.Bars.menuButton then
            modules=w.parent
        end
    end
    local bars = enabled and addon.Bars.menuButton.parent or content.Modules.parent
    local options = content["20"].parent
    local ui = options.parent
    if flavor=="Retail" then
        local db=env.NoRushFlowDB.Retail.ui
        assert(labels["Always show micro menu and side bar"] and labels["Show Zygor in the quest tracker"])
        assert(options.alwaysShowSideBars and options.compactGuide and not db.alwaysShowSideBars and db.compactGuide==nil)
        options.alwaysShowSideBars.GetChecked=function() return true end
        options.alwaysShowSideBars.scripts.OnClick(options.alwaysShowSideBars)
        assert(db.alwaysShowSideBars==true)
        options.compactGuide.GetChecked=function() return false end
        options.compactGuide.scripts.OnClick(options.compactGuide)
        assert(db.compactGuide==false)
        env.SlashCmdList.NORUSHFLOW("ui zygor an")
        assert(db.compactGuide==true)
        env.SlashCmdList.NORUSHFLOW("ui zygor aus")
        assert(db.compactGuide==false)
    else
        assert(not options.alwaysShowSideBars and not options.compactGuide and not namespaces.UI.SetRetailGuide)
    end
    assert(modules.shown and not bars.shown and not ui.shown)
    buttons["UI options"].scripts.OnClick()
    assert(ui.shown and not modules.shown and not bars.shown)
    buttons["Action bars"].scripts.OnClick()
    assert(bars.shown and not modules.shown and not ui.shown)
    assert(buttons["Open rotation"].shown and (flavor == "Retail" or buttons["Reload interface"].shown))
    buttons.Modules.scripts.OnClick()
    assert(modules.shown and not bars.shown and not ui.shown)
    env.SlashCmdList.NRFMENU("bars")
    assert(bars.shown and addon.panel.shown)
    if enabled and flavor=="Retail" then
        assert(not addon.Bars.state.enabled and not addon.Bars.state.auto)
        addon.Bars.menuButton.scripts.OnClick()
        local window=addon.Bars.window
        assert(window and window.shown and window.keypad and not addon.panel.shown)
        window.enable.scripts.OnClick()
        assert(window.tartarus.shown and addon.Bars.state.profile=="tartarus" and not addon.Bars.state.auto)
        window:Hide()
        env.SlashCmdList.NORUSHFLOW("bars")
        assert(window.shown and window.tartarus.shown)
        window:Hide()
        addon.Toggle()
    elseif enabled then
        local B = addon.Bars
        assert(not B.state.enabled and not B.state.auto and addon.db.bars.automatic == nil)
        B.menuButton.scripts.OnClick()
        assert(B.window.shown and not addon.panel.shown and not B.state.enabled)
        B.window.enable.scripts.OnClick()
        assert(B.state.enabled and not B.state.auto)
        assert(B.state.profile == "tartarus" and not next(B.state.slots) and B.window.keypad.automatic.shown, "a new character starts on the keypad")
        assert(not B.window.profile.shown and not B.window.leave.shown)
        B.window:Hide()
        env.SlashCmdList.NRFBARS("")
        assert(B.window.shown and not B.state.auto)
        env.SlashCmdList.NRFBARS("off")
        assert(not B.state.enabled)
        B.window:Hide()
        addon.Toggle("bars")
    else
        content.Modules.scripts.OnClick()
        assert(modules.shown and not bars.shown)
    end
    if ui.options then -- Zentrale #42: the menu of the Forever look saves the same values as the earlier one.
        assert(flavor == "Forever" and design ~= "classic")
        local page, saved = ui.options, env.NoRushFlowDB.Forever
        local function click(b) b.scripts.OnClick(b) end
        for _, case in ipairs({{"groups", "groupFrames"}, {"minimapBar", "minimapBar"}}) do
            local pair, key = page[case[1]], case[2]
            click(pair[2])
            assert(saved.ui[key] == false and pair[2].chosen and not pair[1].chosen, key)
            click(pair[1])
            assert(saved.ui[key] == true and pair[1].chosen and not pair[2].chosen, key)
        end
        click(page.bags[2]) assert(saved.bags.enabled == false and page.bags[2].chosen)
        click(page.bags[1]) assert(saved.bags.enabled == true and page.bags[1].chosen)
        click(page.design[2]) assert(saved.ui.design == "classic" and page.design[2].chosen)
        click(page.design[1]) assert(saved.ui.design == nil and page.design[1].chosen)
        for _ = 1, 5 do click(page.volume[1]) end
        assert(saved.ui.presetVolume == 40 and page.volume[2].caption.label == "40%")
        click(page.volume[3]) assert(saved.ui.presetVolume == 45)
        click(page.volume[4]) assert(saved.ui.presetVolume == nil and page.volume[2].caption.label == "65%")
        local abilities = page.abilities
        assert(not page.center and not abilities[1].chosen)
        click(abilities[1]) assert(namespaces.UI.GetCharacterSettings().cooldownMode == "auto" and abilities[1].chosen)
        click(abilities[1]) assert(namespaces.UI.GetCharacterSettings().cooldownMode == "own" and abilities[1].caption.label == "My layout")
        addon.db.enabled.mail = false
        addon.Toggle("modules")
    else assert(flavor == "Retail" or design == "classic") end
    local setup = buttons["Open setup"]
    env.InCombatLockdown = function() return true end
    setup.scripts.OnClick()
    assert(addon.panel.shown and not namespaces.UI.welcome)
    env.InCombatLockdown = function() return false end
    env.GetPhysicalScreenSize = function() return 2560, 1440 end
    namespaces.UI.ApplySetupLayout = function() error("opening setup must not apply it") end
    setup.scripts.OnClick()
    local welcome = namespaces.UI.welcome
    assert(not addon.panel.shown and welcome.shown and welcome.flow.Step() == "welcome" and not welcome.guideChoice)
    -- The guide is chosen in the menu now, in both looks; so is the space bar.
    local settings = env.NoRushFlowDB[flavor].ui
    local choice = options.guide and options.guide[1] or options.guideChoice
    local before = options.guide and "" or "Guide for all characters: "
    assert(choice.label==before.."Automatic · Azeroth Pilot" and settings.guide==nil, choice.label)
    choice.scripts.OnClick(choice)
    assert(choice.label==before.."Azeroth Pilot" and settings.guide=="apr", choice.label)
    choice.scripts.OnClick(choice)
    assert(choice.label==before.."No guide" and settings.guide=="none", choice.label)
    env.SlashCmdList.NORUSHFLOW("ui guide auto")
    assert(settings.guide==nil and choice.label==before.."Automatic · Azeroth Pilot", choice.label)
    for _, on in ipairs({false, true}) do
        local space = options.questSpace
        if options.guide then space[on and 1 or 2].scripts.OnClick(space[on and 1 or 2])
        else space.GetChecked = function() return on end space.scripts.OnClick(space) end
        assert(settings.questSpace == on and namespaces.UI.QuestSpace.IsEnabled() == on)
    end
    welcome:Hide()
    addon.Toggle()
    setup.scripts.OnClick()
    assert(welcome.shown and not addon.panel.shown)
end
for _, interface in ipairs(ONLY({ 120105, 120107, 120200, 16001 })) do
    -- Retail: the earlier menu here, the one of the Forever look in tests/test_retail_look.lua.
    local earlier = interface ~= 16001 and "classic" or nil
    checkMenu(interface, true, earlier)
    checkMenu(interface, false, earlier)
    if interface == 16001 then checkMenu(interface, true, "classic") checkMenu(interface, false, "classic") end
    if interface ~= 120200 then
        checkMenu(interface, nil, earlier)
        for _, locale in ipairs({"deDE","enUS","enGB","esES","esMX","frFR","itIT","ptBR","ruRU","koKR","zhCN","zhTW"}) do
            local flavor = interface == 16001 and "Forever" or "Retail"
            local library={MAGE={}}
            local profile={actions={[74]={action="spell",value=116},[180]={action="macro",value="Test"}}}
            library.MAGE[interface==16001 and "default" or 62]=profile
            local buddy={enabled={bars=true,characters=false,delves=false,omnium=false,
                transmog=false,meters=false,mail=false,consumables=false,rings=false},bars={library=library,automatic=true}}
            local env, ns, _, _, project=run(interface,{locale=locale,
                storage={NoRushFlowDB={[flavor]={buddy=buddy,ui={unitFrameStyle="obsolete"}}}}})
            env.CreateFrame=function(kind) return widget(kind) end
            env.CreateFont=function() return widget("Font") end
            env.UIParent,env.UISpecialFrames=widget("Frame"),{}
            local addon=ns.NRF
            local B=addon.Bars
            assert(B.title==(locale=="deDE" and "Leisten-Assistent" or project.InlineL["Leisten-Assistent"]),locale)
            local options=addon.BuildUIOptions(env.UIParent)
            assert((options.classColor ~= nil) == (flavor == "Forever")) -- Retail has no preview of the class colour
            assert(flavor == "Retail" or options.classColor.label.label==(locale=="deDE" and "Klassenfarbe" or project.InlineL["Klassenfarbe"]))
            env.SlashCmdList.NORUSHFLOW("bars restore")
            assert(B.window.shown and not B.state.enabled and not B.state.auto and not B.preview)
            assert(B.window.rows[1].label:find("74",1,true) and B.window.rows[2].label:find("Test",1,true))
            assert(buddy.bars.library==library and buddy.bars.automatic)
            assert(B.window.profile.shown and B.window.leave.shown and not B.window.keypad.automatic.shown)
            B.window.profile.scripts.OnClick() assert(B.window.profile.shown)
            B.window.leave.scripts.OnClick() assert(not B.window.profile.shown and B.window.keypad.automatic.shown)
            if flavor == "Forever" then -- project.UnitClassColor only exists there
                local hidden={}
                env.issecretvalue=function(x) return x==hidden end
                env.UnitIsPlayer=function() return true end
                env.UnitClass=function() return "Mage",hidden end
                env.C_ClassColor={GetClassColor=function(token) assert(token=="MAGE") return {r=.2,g=.4,b=.6} end}
                assert(not project.UnitClassColor("party1"))
                env.UnitClass=function() return "Mage","MAGE" end
                assert(project.UnitClassColor("player")==project.ForeverLook.Class.MAGE)
                project.ForeverLook=nil
                assert(project.UnitClassColor("player").r==.2)
            end
        end
    end
end

-- Start the whole HUD through the real TOC load order, with the group frames on
-- and off. A nil upvalue anywhere on this path leaves the player without frames.
for _, entry in ipairs(ONLY({ {120105}, {120107, "classic"}, {120107, "shared"}, {16001} })) do
    local interface, design = entry[1], entry[2]
    for _, groupFrames in ipairs({ true, false }) do
        local profile = interface == 16001 and "Forever" or "Retail"
        -- Present before the addon loads, like the game's own registry.
        local callbacks = {}
        local registry = { RegisterCallback = function(_, name, fn, owner)
            callbacks[name] = function(...) fn(owner, ...) end
        end, TriggerEvent = function(_, name, ...) if callbacks[name] then callbacks[name](...) end end }
        local env, namespaces, _, _, _, listeners = run(interface, {
            storage = { EventRegistry = registry,
                NoRushFlowDB = { [profile] = { ui = { groupFrames = groupFrames, positions = {}, design = design == "classic" and design or nil } } } },
        })
        local ui = namespaces.UI
        env.CreateFrame = function(kind) return widget(kind) end
        env.CreateFont = function() return widget("Font") end
        for _, name in ipairs({ "UIParent", "Minimap", "MinimapCluster", "GameTooltip", "PlayerFrame",
            "TargetFrame", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }) do
            env[name] = widget(name)
        end
        env.RegisterStateDriver, env.RegisterUnitWatch, env.hooksecurefunc = function() end, function() end,
            function() end
        env.C_Timer = { After = function() end, NewTicker = function() return widget("Ticker") end }
        env.UnitHealth, env.UnitHealthMax = function() return 1 end, function() return 1 end
        env.UnitPower, env.UnitPowerMax = function() return 1 end, function() return 1 end
        env.UnitPowerType = function() return 0, "MANA" end
        env.UnitClass = function() return "Druid", "DRUID" end
        env.UnitName = function() return "Test" end
        env.UnitLevel = function() return 80 end
        env.UnitExists, env.UnitIsPlayer = function() return false end, function() return false end
        env.UnitGroupRolesAssigned = function() return "NONE" end
        env.GetNumGroupMembers, env.IsInRaid = function() return 0 end, function() return false end
        env.GetGameTime = function() return 12, 0 end
        env.C_SpecializationInfo = { GetSpecialization = function() return 1 end }
        env.Enum = { PowerType = {} }
        env.UnitCastingInfo, env.UnitChannelInfo = function() end, function() end
        env.GetZoneText, env.GetSubZoneText = function() return "Zone" end, function() return "" end
        env.PowerBarColor, env.RAID_CLASS_COLORS = {}, {}
        local toast="1"
        if profile=="Forever" then
            env.C_CVar={GetCVar=function(name) if name=="showToastWindow" then return toast end end,
                SetCVar=function(name,value) if name=="showToastWindow" then toast=value end end}
        end
        if design=="classic" then
            assert(loadfile("tests/retail/retail_hud_probe.lua"))(env,ui,listeners,widget)
        else ui.Start() end
        assert(ui.started and ui.player and ui.target, profile .. " HUD did not start")
        assert((ui.group ~= nil) == groupFrames and (ui.raid ~= nil) == groupFrames)
        ui.ApplyLayout()
        env.SlashCmdList.NORUSHFLOW("ui raidtest 20")
        assert((ui.raidPreview ~= nil) == groupFrames, profile .. " raid preview")
        env.SlashCmdList.NORUSHFLOW("ui raidtest off")
        ui.ShowWelcome(true)
        assert(ui.welcome, profile .. " setup window")
        local options = namespaces.NRF.BuildUIOptions(widget("Frame"))
        do -- zentrale #32: only the personal value changes the master volume of the preset, every other option stays.
            local settings, api, setup = env.NoRushFlowDB[profile].ui, env.C_CVar, ui.ApplySetupLayout
            local message, character = ui.Message, ui.GetCharacterSettings()
            local check = character.presetCheck
            ui.Message = function() end
            ui.ApplySetupLayout = function(finish) finish(true) end
            local flow = ui.welcome.flow
            while flow.Step() ~= "layout" do flow.Next() flow.Skip() end
            local function apply()
                local values = {}
                env.C_CVar = {GetCVar=function(name) return values[name] or "none" end, SetCVar=function(name,value) values[name]=value end}
                ui.welcome.main.scripts.OnClick()
                return values
            end
            local function click(name) local b=options.presetVolume[name] b.scripts.OnClick(b) end
            assert(settings.presetVolume == nil)
            local first = apply()
            assert(first.Sound_MasterVolume == "0.65000003576279" and first.Sound_MusicVolume and first.Sound_SFXVolume)
            for _=1,5 do click("minus") end
            assert(settings.presetVolume == 40 and options.presetVolume.label.label:find("40",1,true))
            local second = apply()
            assert(second.Sound_MasterVolume == "0.40", tostring(second.Sound_MasterVolume))
            for name,value in pairs(first) do assert(name == "Sound_MasterVolume" or second[name] == value, name) end
            for name in pairs(second) do assert(first[name], name) end
            click("reset")
            assert(settings.presetVolume == nil and apply().Sound_MasterVolume == "0.65000003576279")
            env.C_CVar, ui.ApplySetupLayout, ui.Message, character.presetCheck = api, setup, message, check
        end
        if profile == "Forever" then
            local settings = env.NoRushFlowDB.Forever.ui
            assert(toast=="0" and options.toasts)
            for _, enabled in ipairs({true,false}) do
                options.toasts.GetChecked=function() return enabled end
                options.toasts.scripts.OnClick(options.toasts)
                assert(settings.blizzardToasts==enabled and toast==(enabled and "1" or "0"))
            end
            do -- Zentrale #42: the switch saves the choice and never reloads by itself.
                local reload, design = env.ReloadUI, options.design
                env.ReloadUI = function() error("reload without a click") end
                assert(settings.design == nil and design.shared.styleSelection and not design.classic.styleSelection)
                design.classic.scripts.OnClick()
                assert(settings.design == "classic" and design.classic.styleSelection.shown and not design.shared.styleSelection.shown)
                design.shared.scripts.OnClick()
                assert(settings.design == nil and design.shared.styleSelection.shown and not design.classic.styleSelection.shown)
                env.ReloadUI = reload
            end
            -- One fixed frame style: a class colour preview replaced the picker (test_forever_units.lua).
            assert(not options.framePicker and options.classColor)
            ui.GetCharacterSettings().cooldownMode = nil -- the setup above chose the layout with cooldowns
            options.cooldownPicker.buttons.fill.scripts.OnClick()
            assert(ui.GetCharacterSettings().cooldownMode == "auto")
            options.cooldownPicker.buttons.fill.scripts.OnClick()
            assert(ui.GetCharacterSettings().cooldownMode == "own")
            env.SlashCmdList.NORUSHFLOW("ui cdm off")
            assert(ui.GetCharacterSettings().cooldownMode == "own" and settings.unitFrameStyle == nil)
        else
            do -- zentrale #52: the way back of the Forever look, saved without a reload of its own.
                local settings, switch, reload = env.NoRushFlowDB.Retail.ui, assert(options.design), env.ReloadUI
                env.ReloadUI = function() error("reload without a click") end
                assert((ui.LookStyle ~= nil) == (design ~= "classic"), "look " .. tostring(design))
                switch.classic.scripts.OnClick()
                assert(settings.design == "classic")
                switch.shared.scripts.OnClick()
                assert(settings.design == nil)
                env.ReloadUI = reload
            end
            assert(not options.toasts)
            assert(not options.framePicker and not options.cooldownPicker)
        end
    end
end

assert(loadfile("tests/retail/retail_chat_probe.lua"))(run,widget)

-- The editor previews only what the edited default sequence still gets: a healing
-- sequence must not list damage spells.
do
    local env, namespaces = run(16001)
    namespaces.NRF.char = namespaces.NRF.char or {}
    namespaces.NRF.Bars = namespaces.NRF.Bars or {}
    namespaces.NRF.Bars.Number = function(value) return type(value) == "number" end
    namespaces.NRF.Bars.Text = function(value) return type(value) == "string" and value ~= "" end
    namespaces.NRF.Bars.Call = function(fn, ...) if fn then return fn(...) end end
    namespaces.NRF.RotationPresets = { Forever = { DRUID = {
        heal = 3, start = { once = { 1 }, cycle = { 2 } },
        { cycle = { 3 } }, { cycle = { 4 } },
        { cycle = { 5 }, heal = { cd = { 6 }, cycle = { 7 } } },
    } } }
    env.UnitClass = function() return "Druid", "DRUID" end
    env.UnitLevel = function() return 1 end
    env.GetSpellLevelLearned = function() return 20 end
    env.C_Spell = { GetSpellInfo = function(id) return { name = "S" .. id, iconID = id } end }
    env.GetTalentTabInfo = function(tree) return "Tree", "icon", tree == 1 and 5 or 0 end
    local function names(kind)
        local found = {}
        for _, spell in ipairs(namespaces.NRF.UpcomingRotationSpells({}, kind)) do found[#found + 1] = spell.name end
        return table.concat(found, " ")
    end
    assert(names("damage") == "S1 S2 S3", names("damage"))
    assert(names("heal") == "S6 S7", names("heal"))
    assert(names(nil) == "")
end

-- Extra action bar hints: only learned spells of the class, in list order.
do
    local env, namespaces = run(16001)
    namespaces.NRF.Bars = namespaces.NRF.Bars or {}
    namespaces.NRF.Bars.Text = function(value) return type(value) == "string" and value ~= "" end
    namespaces.NRF.RotationExtras = { Forever = { ROGUE = { { 1, "kick" }, { 2, "def" }, { 3, "move" } } } }
    env.UnitClass = function() return "Rogue", "ROGUE" end
    env.C_Spell = { GetSpellInfo = function(id) return { name = "S" .. id } end }
    local found = namespaces.NRF.ExtraRotationSpells({ { name = "S3", icon = 3 }, { name = "S1", icon = 1 }, { name = "X" } })
    assert(#found == 2 and found[1].name == "S1" and found[1].group == "kick" and found[2].name == "S3")
end

-- Tooltip font objects have no "Font" in their name and must still get the bundled font.
do
    local function font(path)
        local object = { path = path }
        function object:GetObjectType() return "Font" end
        function object:GetFont() return self.path, 12, "" end
        function object:SetFont(file) self.path = file return true end
        return object
    end
    for _, interface in ipairs(ONLY({ 120105, 16001 })) do
        local chunk = assert(loadfile("Shared/Modules/Fonts.lua"))
        local env = setmetatable({ GetLocale = function() return "deDE" end, SlashCmdList = {},
            CreateFont = function() return font("probe") end,
            CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
            GameTooltipText = font("Fonts\\SomethingNew.ttf"), GameTooltipHeaderText = font("Fonts\\FRIZQT__.TTF"),
        }, { __index = _G })
        env._G = env
        if setfenv then setfenv(chunk, env) end
        local loader
        chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end, ShowDialog = function(...) return env.StaticPopup_Show(...) end })
        loader("NoRushFlow", {}, { account = { ui = {} } })
        assert(env.GameTooltipText.path:find("Inter-SemiBold", 1, true), interface .. " tooltip text font")
        assert(env.GameTooltipHeaderText.path:find("Inter-SemiBold", 1, true), interface .. " tooltip header font")
    end
end

-- After a specialization switch the NoRushFlow layout is selected again, but only for characters
-- that used it, outside combat, and while the option is on.
do
    local activated, popups, reloads, combat, active, handler, timers = {}, 0, 0, false, 3, nil, {}
    local typed = 0
    local messages = {}
    local character, ui = {}, {}
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end } end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        InCombatLockdown = function() return combat end,
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = {
            GetLayouts = function() return { activeLayout = active, layouts = { { layoutName = "AzerothBuddyUI" }, { layoutName = "Other" } } } end,
            SetActiveLayout = function(index) activated[#activated + 1] = index; active = index end,
        },
        StaticPopupDialogs = {}, StaticPopup_Show = function() popups = popups + 1 end,
        ReloadUI = function() reloads = reloads + 1 end,
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end, AskReload = function() typed = typed + 1 end, ShowDialog = function(...) return env.StaticPopup_Show(...) end })
    local UI = { started = true, L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return character end, Message = function(text) messages[#messages + 1] = text end }
    loader("NoRushFlow", UI, { account = { ui = ui } })
    local function switch()
        handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
        active = 4
        handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
        while #timers > 0 do table.remove(timers, 1)() end
    end
    active = 4; switch()
    assert(#activated == 0, "a character that never used the layout stays untouched")
    active = 3; handler(nil, "PLAYER_ENTERING_WORLD")
    assert(character.usesLayout)
    -- The client blocks Reload() from our buttons, even in a click of its own (zentrale #80): the player types /reload.
    local function accept()
        local before = typed
        env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
        while #timers > 0 do table.remove(timers, 1)() end
        assert(reloads == 0, "Retail never reloads by itself")
        assert(typed == before + 1, "no proof that the selection left nothing behind: the reload button is offered")
    end
    switch()
    assert(#activated == 0 and popups == 1, "the popup asks before switching")
    accept()
    assert(#activated == 1 and activated[1] == 3 and typed == 1, "one click selects")
    active = 4
    combat = true; switch(); assert(popups == 1)
    combat = false; handler(nil, "PLAYER_REGEN_ENABLED"); assert(popups == 2)
    accept(); assert(#activated == 2 and typed == 2)
    active = 4
    ui.keepLayout = false; switch(); assert(popups == 2)
    ui.keepLayout = nil; handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "party1"); assert(#timers == 0)
    -- Late layout data (instance entry): the game applies the other layout only after the first look. One question.
    active = 3
    popups = 0
    handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
    table.remove(timers, 1)()            -- 1.5 s later the old layout still reads as active: nothing to ask
    assert(popups == 0)
    active = 4                           -- the game's switch arrives
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    assert(popups == 1, "asked as soon as the layout data changes")
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1, "one question per switch")
    -- Combat: a chat hint at once, the question only after the fight.
    messages = {}
    active = 3
    handler(nil, "PLAYER_SPECIALIZATION_CHANGED", "player")
    active = 4; combat = true
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1 and #messages == 1, "hint in combat, no question")
    combat = false; handler(nil, "PLAYER_REGEN_ENABLED")
    assert(popups == 2, "the question follows after combat")
end

-- Aurora Kompakt on: a character whose active layout is another one (login, specialization) is offered
-- the layout "Aurora Kompakt", even if it never used a NoRushFlow layout. One question, reload only on the click.
-- The HUD moves the minimap only when the active Edit Mode layout does not flag it "default position" (Blizzard then
-- measures the free space for the right bars from the minimap: a first login on the "Modern" preset raised
-- "MultiBarRight:SetScale(): Scale must be > 0" once the HUD had put the minimap at the bottom).
do
    local active, systems, preset = 3, {}, nil
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
        C_Timer = { After = function() end },
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = { GetLayouts = function() return { activeLayout = active, layouts = { { layoutName = "Mine", systems = systems } } } end },
        EditModeManagerFrame = { layoutInfo = { layouts = { preset or { layoutName = "Modern", systems = { { system = 2, systemIndex = nil, isInDefaultPosition = true } } } } } },
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    chunk("NoRushFlow", { Register = function(_, _, fn) loader = fn end, AskReload = function() typed = typed + 1 end, ShowDialog = function(...) return env.StaticPopup_Show(...) end })
    local UI = { L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return {} end, Message = function() end }
    loader("NoRushFlow", UI, { account = { ui = {} } })
    systems = { { system = 2, isInDefaultPosition = false }, { system = 13, isInDefaultPosition = true } }
    assert(UI.MinimapMayMove() == true, "own layout, minimap not default: the HUD may move it")
    systems[1].isInDefaultPosition = true
    assert(UI.MinimapMayMove() == false, "minimap flagged default: the HUD leaves it")
    active = 1
    assert(UI.MinimapMayMove() == false, "Blizzard preset (Modern): default flags, minimap stays")
    active = 9
    assert(UI.MinimapMayMove() == false, "unknown layout: nothing is moved")
end

do
    local rebuilt
    local activated, popups, reloads, combat, active, handler, timers = {}, 0, 0, false, 3, nil, {}
    local typed = 0
    local character, ui = {}, {}
    local env = setmetatable({
        CreateFrame = function() return { RegisterEvent = function() end, SetScript = function(_, _, fn) handler = fn end } end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        InCombatLockdown = function() return combat end,
        Enum = { EditModePresetLayoutsMeta = { NumValues = 2 } },
        C_EditMode = {
            GetLayouts = function() return { activeLayout = active, layouts = {
                { layoutName = "NoRushFlow", systems = { stale = rebuilt ~= true } }, { layoutName = "Aurora Kompakt", systems = {} } } } end,
            SetActiveLayout = function(index) activated[#activated + 1] = index; active = index end,
        },
        StaticPopupDialogs = {}, StaticPopup_Show = function() popups = popups + 1 end,
        ReloadUI = function() reloads = reloads + 1 end,
    }, { __index = _G })
    local chunk = assert(loadfile("Retail/Modules/Setup/EditLayout.lua"))
    if setfenv then setfenv(chunk, env) end
    local loader
    -- "NoRushFlow" is the old Aurora setup layout (flagged default) until the compact layout replaces it;
    -- an "Aurora Kompakt" layout of an earlier version stays the target meanwhile.
    local addon = { Register = function(_, _, fn) loader = fn end, AskReload = function() typed = typed + 1 end, ShowDialog = function(...) return env.StaticPopup_Show(...) end, KompaktModel = {
        LAYOUT_NAME = "NoRushFlow", IsLegacyLayout = function(name) return name == "Aurora Kompakt" end,
        StaleDefaults = function(systems) return systems and systems.stale and { "0/4" } or {} end } }
    chunk("NoRushFlow", addon)
    local UI = { started = true, L = setmetatable({}, { __index = function(_, key) return key end }),
        GetCharacterSettings = function() return character end, Message = function() end,
        Kompakt = { active = false } }
    loader("NoRushFlow", UI, { account = { ui = ui } })
    local function login()
        handler(nil, "PLAYER_ENTERING_WORLD")
        while #timers > 0 do table.remove(timers, 1)() end
    end
    -- Preset off: nothing happens for a character that never used the layout.
    login()
    assert(popups == 0 and not UI.KompaktLayoutOffered())
    -- Preset on, other layout active (never used one): the question comes, nothing is switched yet.
    UI.Kompakt.active = true
    assert(UI.KompaktLayoutOffered())
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    login()
    assert(popups == 1 and #activated == 0 and reloads == 0, "asks first, no switch without a click")
    -- In combat: no question and no switch.
    combat = true
    UI.RestoreEditLayout()
    assert(popups == 1 and #activated == 0)
    combat = false
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    assert(#activated == 1 and activated[1] == 4 and reloads == 0, "the first click only selects Aurora Kompakt")
    while #timers > 0 do table.remove(timers, 1)() end
    assert(typed == 1 and reloads == 0, "then the reload button is offered")
    assert(not UI.KompaktLayoutOffered(), "already active: nothing offered")
    -- Already on the right layout: no question.
    popups = 0
    login(); UI.RestoreEditLayout()
    assert(popups == 0)
    -- Dungeon entry / specialization: the game puts the other layout back, a loading screen follows: asked again.
    active = 3
    login()
    assert(popups == 1, "after a loading screen the wrong layout is offered again")
    login()
    assert(popups == 1, "one question while it stays unanswered")
    active = 4; login(); active = 3; handler(nil, "EDIT_MODE_LAYOUTS_UPDATED")
    while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 2, "a layout update alone also triggers the check")
    -- Inside an instance neither question nor reload; the question follows after the loading screen outside.
    active = 4; login(); active, popups, activated, reloads = 3, 0, {}, 0
    env.IsInInstance = function() return true, "party" end
    login(); handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 0 and #activated == 0 and reloads == 0, "no layout question inside an instance")
    env.IsInInstance = function() return false, "none" end
    login()
    assert(popups == 1 and reloads == 0, "the question follows outside")
    -- The old Aurora setup layout "NoRushFlow" (default flags) is never taken for the compact layout; once the
    -- compact layout was built under that name, characters on the legacy "Aurora Kompakt" are moved over.
    popups, activated = 0, {}
    active = 3                               -- the old stale "NoRushFlow": target is the legacy layout (index 4)
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    while #timers > 0 do table.remove(timers, 1)() end
    assert(activated[1] == 4, "stale NoRushFlow is not the target")
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end -- (the reload resets the state)
    rebuilt, activated, popups = true, {}, 0 -- the compact layout now carries the name "NoRushFlow"
    handler(nil, "EDIT_MODE_LAYOUTS_UPDATED"); while #timers > 0 do table.remove(timers, 1)() end
    assert(popups == 1, "a character on the legacy Aurora Kompakt is offered the new layout")
    env.StaticPopupDialogs.NORUSHFLOW_LAYOUT_RESTORED.OnAccept()
    assert(activated[1] == 3, "moved to NoRushFlow")
end

local _, unsupported = run(11508)
assert(not unsupported.UI and not unsupported.NRF)
print("NoRushFlow: Retail / Forever, UI off, legacy and standalone ownership, SavedVariables pass.")
