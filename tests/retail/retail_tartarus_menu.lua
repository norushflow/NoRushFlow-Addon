-- Run from the unpacked NoRushFlow directory, with no external fixtures.
-- No live client, saved variables or operating-system actions. All storage is synthetic.
-- The TOC loader and native widgets come from R6 tests/test_bootstrap.lua.
unpack = unpack or table.unpack
local interface = tonumber(arg[1]) or 120107
local locale = arg[2] or "enUS"
assert(interface==120107 or interface==120200)
assert(locale=="deDE" or locale=="enUS")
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
        GetLocale = function() return locale end,
        print = function() end,
        C_AddOns = {
            IsAddOnLoaded = function(name) return (opts.active or {})[name] == true end,
            GetAddOnMetadata = function() return "0.1.0" end,
        },
        C_Timer = { After = function(_, callback) deferred[#deferred + 1] = callback end },
        InCombatLockdown = function() return false end,
        UnitClass = function() return "Monk", "MONK" end,
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 268 end,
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
    return env, namespaces, fire, deferred, nrf, frames
end
-- R6 retail_ring_cases.lua, using the 8bf F/G row and original Blizzard API shapes.
-- The third visible button is deliberately neither action 3 nor the third frame.
local function row(f, main)
    local env, api = f.env, f.env.C_ActionBar
    local prefix = main and "ActionButton" or "MultiBarBottomLeftButton"
    local command = main and "ACTIONBUTTON" or "MULTIACTIONBAR1BUTTON"
    local bar = {actionButtons={}, numButtonsShowable=7, IsForbidden=function() return false end}
    function bar:GetName() return main and "MainActionBar" or "MultiBarBottomLeft" end
    env[main and "MainActionBar" or "MultiBarBottomLeft"] = bar
    f.row, f.cells, f.secret = bar, bar.actionButtons, {}
    env.issecretvalue = function(value) return value == f.secret end
    api.GetActionBarPage = function() return f.page or 1 end
    for _, name in ipairs({"HasBonusActionBar","HasVehicleActionBar","HasOverrideActionBar",
        "HasTempShapeshiftActionBar","IsPossessBarVisible","HasExtraActionBar"}) do
        api[name] = function() return f.special == name end
    end
    env.EditModeManagerFrame = {
        IsEditModeActive=function() return f.edit end, IsShown=function() return f.editShown == true end,
    }
    local indices = {}
    local order = {1,2,4,5,3,6,7,8,9,10,11,12}
    for i=1,12 do
        local name, cmd = prefix..i, command..i
        local b = {index=i, bar=bar, bindingAction=cmd, name=name, action=(main and 0 or 60)+i,
            x=300+order[i]*50, y=100}
        function b:IsForbidden() return self.forbidden or false end
        function b:IsVisible() return not self.hidden end
        function b:GetAttribute(a) assert(a=="statehidden") return self.statehidden end
        function b:GetEffectiveAlpha() return self.alpha or 1 end
        function b:GetEffectiveScale() return self.scale or 1 end
        function b:GetRect() return self.x,self.y,44,44 end
        function b:GetID() return self.index end
        function b:GetName() return self.name end
        function b:CalculateAction(mouse) return mouse=="LeftButton" and self.left or self.override or self.action end
        function b:IsMouseClickEnabled() return not self.disabled end
        env[name], f.cells[i], indices[cmd] = b, b, 500+i
        local key = ({"F","G","H"})[i]
        if key then f.buttons[key], f.commands[key], f.keys[cmd] = b,cmd,key end
    end
    env.C_KeyBindings = {GetBindingIndex=function(cmd) return indices[cmd] end}
    env.GetBinding = function(index, gamepad)
        assert(gamepad==true)
        local b=f.cells[index-500]
        local cmd=b.bindingAction
        return cmd,"TEST",f.keys[cmd],nil,b.gamepad
    end
    f.target = f.cells[5].action
end

local function fixture(env, N, main)
    env = env or setmetatable({}, {__index=_G})
    env._G = env
    N = N or {Bars={},char={},db={},RotationCompiler={ButtonName=function(s) return "NRFSequence"..s end}}
    local f = {env=env,N=N,B=N.Bars,keys={},buttons={},commands={},bar={},list={},account={},writes=0,removes=0,
        creates=0,bindings=0,spec=268,class="MONK",spell="Ring of Peace",effective={}}
    env.UIParent = env.UIParent or {GetWidth=function()return 3440 end,GetHeight=function()return 1440 end,
        GetEffectiveScale=function()return 1 end}
    env.InCombatLockdown = function()return f.combat==true end
    env.IsLoggedIn = function()return true end
    env.UnitClass = function()return "Monk",f.class end
    env.GetSpecialization = function()return 1 end
    env.GetSpecializationInfo = function()return f.spec end
    env.C_SpecializationInfo, env.C_ClassTalents, env.C_Traits = nil,nil,nil
    env.UnitGUID = function()return f.guid or "Player-SYNTHETIC" end
    env.UnitFullName = function()return "Test","Model" end
    env.Constants = env.Constants or {}
    env.Constants.MacroConsts = {MAX_ACCOUNT_MACROS=120, MAX_CHARACTER_MACROS=30}
    env.MAX_ACCOUNT_MACROS=120
    env.GetNumMacros = function()return #f.account,#f.list end
    local function entry(i) return i<=120 and f.account[i] or f.list[i-120] end
    env.C_Macro = {GetMacroName=function(i)return entry(i).name end,
        GetSelectedMacroIcon=function(i)return entry(i).icon end}
    env.GetMacroInfo=function(i)local e=entry(i); return e.name,99999,e.body end
    env.GetBindingAction=function(k,active)return active and f.effective[k] or f.commands[k] end
    env.GetBindingKey=function(c)return f.keys[c] end
    env.C_ActionBar={HasAction=function(s)return f.bar[s]~=nil end, GetActionText=function(s)return f.bar[s] and f.bar[s].name end}
    env.GetActionInfo=function(s)local a=f.bar[s]; if a then return a.kind,a.id,a.sub end end
    env.Enum=env.Enum or {}
    env.Enum.SpellBookSpellBank={Player=0}
    env.Enum.SpellBookItemType={Spell=1}
    local abilities = {116844,116705}
    local names = {[116844]=locale=="deDE" and "Ring des Friedens" or "Ring of Peace",
        [116705]=locale=="deDE" and "Speerhandstoß" or "Spear Hand Strike"}
    f.spell=names[116844]
    env.C_SpellBook={IsSpellKnown=function(id)return names[id]~=nil end,
        GetNumSpellBookSkillLines=function()return 1 end,
        GetSpellBookSkillLineInfo=function()return {itemIndexOffset=0,numSpellBookItems=#abilities} end,
        GetSpellBookItemInfo=function(i)local id=abilities[i]; return {itemType=1,spellID=id,name=names[id]} end}
    env.C_Spell={GetSpellInfo=function(id)if names[id] then return {name=names[id],iconID=123} end end,
        IsSpellPassive=function()return false end, GetOverrideSpell=function(id)return id end,
        PickupSpell=function(id)assert(not f.combat and not f.cursor and id==116705); f.cursor={kind="spell",id=id} end}
    env.GetCursorInfo=function()local c=f.cursor; if c then return c.kind,c.id,nil,c.id,c.id end end
    env.CreateMacro=function(name,icon,body,ch)
        f.creates=f.creates+1
        assert(ch and name:match("^NRFTapRing%d+$") and not f.combat)
        f.list[#f.list+1]={name=name,icon=icon,body=body}
        if f.hookCreate then f.hookCreate(f) end
        return 120+#f.list
    end
    env.PickupMacro=function(id)
        assert(not f.cursor and not f.combat)
        f.cursor={kind="macro",id=id,name=entry(id).name}
        if f.hookPickup then f.hookPickup(f) end
    end
    env.PlaceAction=function(s)
        f.writeAttempts=f.writeAttempts+1
        assert(not f.bar[s] and not f.combat and f.cursor)
        f.bar[s],f.cursor=f.cursor,nil
        f.writes=f.writes+1
    end
    env.PickupAction=function(s)
        f.removeAttempts=f.removeAttempts+1
        assert(f.bar[s] and not f.cursor and not f.combat)
        f.cursor,f.bar[s]=f.bar[s],nil
        f.removes=f.removes+1
    end
    env.ClearCursor=function() f.cursor=nil end
    for _,k in ipairs({"EditMacro","DeleteMacro","SetBinding","SetBindingClick","SetBindingMacro",
        "SetBindingSpell","SaveBindings","LoadBindings","SetOverrideBindingClick","SetOverrideBinding","ClearOverrideBindings"}) do
        env[k]=function() f.bindings=f.bindings+1; error("forbidden: "..k) end
    end
    row(f,main)
    f.writeAttempts,f.removeAttempts=0,0
    local function extraButton(key,command,name,slot,y)
        local b={action=slot,bindingAction=command,name=name,x=350,y=y}
        setmetatable(b,{__index=f.cells[1]})
        f.keys[command],f.commands[key],f.buttons[key],env[name]=key,command,b,b
    end
    extraButton("6","ACTIONBUTTON6","ActionButton6",6,40)
    extraButton("SHIFT-1","MULTIACTIONBAR2BUTTON1","MultiBarBottomRightButton1",49,160)
    if arg[3]=="shaman" then
        extraButton("3","ACTIONBUTTON3","ActionButton3",3,40)
    end
    if arg[3]=="heal" then
        -- Simulated Brewmaster. These are spellbook IDs, not a user's saved profile.
        local spells={
            [116670]="Vivify",[115203]="Fortifying Brew",[119381]="Leg Sweep",
            [115546]="Provoke",[109132]="Roll",[132578]="Invoke Niuzao, the Black Ox",
            [325153]="Exploding Keg",[100780]="Tiger Palm"
        }
        for id,name in pairs(spells) do
            abilities[#abilities+1]=id
            names[id]=locale=="deDE" and id==116670 and "Beleben" or name
        end
        env.GetSpecializationInfo=function()return 268,"Brewmaster",nil,nil,"TANK" end
        for rowIndex,keys in ipairs(N.Bars.Tartarus.rows) do
            if rowIndex<3 then
                local first=rowIndex==1
                local prefix=first and "MultiBarBottomRightButton" or "ActionButton"
                local cmd=first and "MULTIACTIONBAR2BUTTON" or "ACTIONBUTTON"
                for i,k in ipairs(keys) do
                    local n=tonumber(k:match("(%d)$")) or i+2
                    local slot=(first and 48 or 0)+n
                    extraButton(k,cmd..n,prefix..n,slot,first and 160 or 40)
                    f.buttons[k].x=300+i*50
                end
            end
        end
    end
    return f
end

local legacy={automatic=true,library={MONK={[268]={actions={}}}}}
local slots=legacy.library.MONK[268].actions
for _,s in ipairs({1,13,73,121}) do slots[s]={action="empty"} end
slots[12]={action="item",value=810018}
local enabled={bars=true,characters=false,delves=false,omnium=false,transmog=false,meters=false,rings=false}
local assistant={enabled=true,auto=true,classAuto=true,confirmed=true,profile="tartarus",
    managed={[49]={kind="empty",key="SHIFT-1",extra=true}},protected={},slots={},
    tartarus={["SHIFT-1"]="extra", links={["SHIFT-1"]={slot=49,bar="MultiBarBottomRightButton",command="MULTIACTIONBAR2BUTTON1"}}}}
local shaman=arg[3]=="shaman"
local fresh=arg[3]=="fresh" or shaman
if fresh then assistant=nil end
local env,ns,_,timers,project,listeners=run(interface,{storage=shaman and {
    NoRushFlowDB={Retail={buddy={enabled=enabled}}}
} or {
    NoRushFlowCharDB={Retail={buddy={barAssistant=assistant,rotationPresetsOff=true}}},
    NoRushFlowDB={Retail={buddy={enabled=enabled,bars=legacy}}}
}})
local addon=ns.NRF
assert(project.client=="Retail" and addon.Bars.Tartarus and addon.loaded.bars and env.SLASH_NORUSHFLOW1=="/nrf")
local f=fixture(env,addon)
for _,s in ipairs({1,13,73,121}) do f.bar[s]={kind=s==1 and "macro" or "item",id=s} end
f.account[1]={name="Existing",icon=1,body="/say manual"}
local shiftBody="#showtooltip\n/cast [@cursor] "..f.spell
f.list[1]={name="NRFRing1",icon=134400,body=shiftBody}
f.bar[49]={kind="macro",id=121,name="NRFRing1"}
if shaman then
    f.spec,f.class=264,"SHAMAN"
    f.list,f.bar,f.account={},{},{}
    env.UnitClass=function() return "Shaman",f.class,7 end
    env.GetSpecialization=function() return 3 end
    env.GetSpecializationInfo=function()return f.spec,"Restoration",nil,nil,"HEALER" end
    env.UnitLevel=function() return 90 end
    env.C_SpellBook.GetNumSpellBookSkillLines=function()return 0 end
end
local heal=arg[3]=="heal"
if heal then
    for _,row in ipairs(addon.Bars.Tartarus.rows) do
        for _,k in ipairs(row) do
            if k~="G" then
                local b=assert(f.buttons[k])
                assistant.tartarus.links[k]={bar=b.name:match("^(.-Button)%d+$"),slot=b.action,command=b.bindingAction}
            end
        end
    end
    f.list[2]={name="NRFRot3",icon=134400,body="/click NRFSequenceNRFRot3"}
    f.bar[61]={kind="macro",id=122,name="NRFRot3"}
    assistant.protected[61],assistant.protected[1]=true,true
    for _,row in ipairs({
        {"SHIFT-3",115203,"def"},{"6",116705,"kick"},{"SHIFT-6",119381,"stun"},
        {"7",115546,"taunt"},{"SHIFT-7",109132,"move"},{"Q",132578,"cd"},
        {"E",325153,"cd"},{"2",100780,"core"}
    }) do
        local k,id,category=unpack(row)
        local slot=f.buttons[k].action
        f.bar[slot]={kind="spell",id=id}
        assistant.managed[slot]={kind="spell",id=id,key=k,category=category}
    end
end
local forbidden=0
local function deny() forbidden=forbidden+1;error("unexpected setup, reload or binding call") end
ns.UI.ApplySetupLayout,env.ReloadUI,env.SetBindingItem,env.SetBindingMacro=deny,deny,deny,deny
local made={}
env.UIParent,env.UISpecialFrames=widget("Frame"),{}
env.CreateFont=function() return widget("Font") end
env.CreateFrame=function(kind,name,parent)
    local w=widget(kind)
    w.parent,w.enabled,w.events=parent,true,{}
    if name then env[name]=w end
    function w:RegisterEvent(e) self.events[e]=true end
    function w:UnregisterEvent(e) self.events[e]=nil end
    function w:GetScript(k) return self.scripts[k] end
    function w:HookScript(k,h)
        local old=self.scripts[k]
        self.scripts[k]=function(...) if old then old(...) end; h(...) end
    end
    function w:SetPoint(...) self.anchor={...} end
    function w:SetSize(x,y) self.width,self.height=x,y end
    function w:Show() self:SetShown(true) end
    function w:Hide() self:SetShown(false) end
    function w:SetEnabled(v) self.enabled=v end
    function w:CreateFontString()
        local l=widget("FontString")
        l.parent=w
        made[#made+1]=l
        return l
    end
    function w:SetShown(show)
        show=show and true or false
        if show~=self.shown then
            self.shown=show
            local key=show and "OnShow" or "OnHide"
            if self.scripts[key] then self.scripts[key](self) end
            for _,child in ipairs(made) do
                if child.parent==self and child.kind=="Frame" and child.scripts[key] then child.scripts[key](child) end
            end
        end
    end
    made[#made+1]=w
    return w
end
addon.CreateMinimap=function() end
local function send(event)
    for _,w in ipairs(listeners) do
        if w.events[event] and w.handler then
            local file=debug.getinfo(w.handler,"S").source
            if file:find("Retail/Modules/Menu/Initialize",1,true) or file:find("Retail/Modules/ActionBars/",1,true) or file:find("BarAssistant.lua",1,true) then
                w.handler(w,event,event=="ACTIONBAR_SLOT_CHANGED" and 0 or "player")
            end
        end
    end
    for _,w in ipairs(made) do
        local h=w.scripts and w.scripts.OnEvent
        if h and w.events[event] and debug.getinfo(h,"S").source:find("NRFRotation",1,true) then h(w,event,"player") end
    end
    local count=0
    while #timers>0 do
        count=count+1; assert(count<50)
        local job=table.remove(timers,1)
        job()
    end
end
send("PLAYER_LOGIN")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_SPECIALIZATION_CHANGED","UPDATE_MACROS",
    "ACTIONBAR_SLOT_CHANGED","SPELLS_CHANGED","PLAYER_REGEN_ENABLED"}) do send(event) end
if fresh then assistant=assert(addon.Bars.state) end
local function intact()
    if shaman then
        assert(forbidden==0 and f.bindings==0 and f.writeAttempts==f.writes and f.removeAttempts==f.removes and not f.cursor)
        assert(not assistant.auto and not assistant.classAuto)
        return
    end
    assert(forbidden==0 and f.bindings==0 and f.keys.MULTIACTIONBAR2BUTTON1=="SHIFT-1")
    assert(f.commands["SHIFT-1"]=="MULTIACTIONBAR2BUTTON1" and f.bar[49].id==121 and f.list[1].body==shiftBody)
    assert(f.writeAttempts==f.writes and f.removeAttempts==f.removes and not f.cursor)
    assert(not assistant.auto and not assistant.classAuto)
    assert(not f.bar[12] and slots[12].value==810018)
    assert(legacy.automatic and legacy.library.MONK[268].actions==slots and #f.account==1)
    for _,s in ipairs({1,13,73,121}) do assert(f.bar[s] and f.bar[s].id==s) end
end
local function click(w,btn)
    assert(w and w.kind=="Button" and w.shown and w.enabled and w.scripts.OnClick,
        "Button not actionable: "..tostring(w and w.label))
    local p=w.parent
    while p do assert(p.shown,"Button hidden via parent: "..tostring(w.label));p=p.parent end
    w.scripts.OnClick(w,btn or "LeftButton")
end
local function slash(args)
    env.SlashCmdList.NORUSHFLOW(args or "bars")
    local win=addon.Bars.window
    if not (win and win.shown) then click(addon.Bars.menuButton);win=addon.Bars.window end
    assert(win and win:IsShown() and win==env.NoRushFlowBarAssistant,"/nrf bars did not reach the assistant")
    return win
end
local B=addon.Bars
B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
local function counts(w,r,c)
    intact()
    assert(f.writes==w and f.removes==r and f.creates==c,
       ("expected %d / %d / %d, got %d / %d / %d"):format(w,r,c,f.writes,f.removes,f.creates))
end
counts(0,0,0)
local main=slash()
local t=main.tartarus
assert(not B.SetAutomatic(true) and not B.SetClassAutomatic(true))
assert(not assistant.auto and not assistant.classAuto and not B.preview)
if fresh then
    assert(not assistant.enabled)
    click(main.enable)
    if shaman then
        return assert(loadfile((arg[4] or ".").."/tests/retail/retail_shaman.lua"))(
            f,addon,B,main,t,click,counts,send,made,interface,locale)
    end
    assert(t.shown and main.classMacros and not main.confirm.enabled)
    assert(t.clicks.click3.label=="3+")
    counts(0,0,0)
    print(("PASS Retail %d %s /nrf bars | fresh, ON, Keypad, 3+, no writes"):format(interface,locale))
    return
end
assert(B.state==assistant and B.state.enabled and assistant.protected[49] and not assistant.managed[49])
assert(t.keys["SHIFT-1"].label:find(" X",1,true))
assert(main.classMacros and t.shown)
assert(not main.confirm.enabled and not main.undo.enabled)
if heal then
    -- Traverse the real list twice. The macro details remain visible even on
    -- the last page, where "Click slot 3" is a separate, unbound extra.
    local arrows={}
    for _,w in ipairs(made) do
        if w.kind=="Button" and w.parent==main and (w.label=="<" or w.label==">") then arrows[w.label]=w end
    end
    local spell=locale=="deDE" and "Beleben" or "Vivify"
    local heading=(locale=="deDE" and "Heilmakro" or "Heal macro").." (3)  ·  "..spell.."  ·  "
    local status=locale=="deDE" and "Änderungen 1  ·  Hinweise 5" or "Changes 1  ·  Notes 5"
    local function details(expected)
        assert(t.macroDivider and t.macroDivider.shown==expected)
        assert(t.summary.shown==expected and t.body.shown==expected and t.target.shown==expected)
    end
    details(false)
    click(t.options.macro)
    click(t.clicks.click3)
    for cycle=1,2 do
        click(main.preview)
        local plan=assert(B.preview)
        local hits,rows=0,0
        assert(main.status.label:find(status,1,true))
        for page=1,6 do
            assert(main.pages.label==page.." / 6" and B.preview==plan)
            assert(t.summary.label==heading.."NRFHeal1" and t.body.source==plan.macro.healBody)
            details(true)
            for i,row in ipairs(main.rows) do
                if row.label~="" then
                    rows=rows+1
                    assert(i<=3)
                    if row.label:find("NRFHeal1",1,true) then
                        assert(page==1 and i==1)
                        hits=hits+1
                    end
                end
            end
            if page==6 then
                assert(main.rows[1].label:find(locale=="deDE" and "Klickplatz 3" or "Click slot 3",1,true))
            end
            click(arrows[">"])
            counts(0,0,0)
        end
        assert(#plan.changes==1 and #plan.issues==5 and rows==16 and hits==1)
        assert(plan.changes[1].key=="3" and plan.changes[1].slot==3 and plan.changes[1].after==plan.macro)
        assert(plan.macro.create and main.confirm.enabled and not main.undo.enabled)
        assert(t.keys.F.label:find(" X",1,true) and t.keys["SHIFT-1"].label:find(" X",1,true))
        for page=6,1,-1 do
            assert(main.pages.label==page.." / 6" and t.summary.label==heading.."NRFHeal1")
            click(arrows["<"])
        end
        main:Hide()
        assert(not B.preview)
        counts(0,0,0)
        main=slash()
        details(false)
    end
    -- An unowned match stays manual. Turning off the macro frees all seven rows.
    f.list[3]={name="NRFHeal1",icon=134400,body="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..spell}
    click(main.preview)
    assert(B.preview.macro.manual and not B.preview.macro.create and #B.preview.changes==0)
    local manual=locale=="deDE" and "Nur Vorschau. Bitte selbst platzieren." or "Preview only. Place actions manually."
    assert(t.summary.label=="3  ·  "..spell.."  ·  "..manual)
    details(true)
    click(t.options.macro)
    click(main.preview)
    assert(not B.preview.macro and main.rows[7].label~="" and main.pages.label=="1 / 3")
    details(false)
    counts(0,0,0)
    print(("PASS Retail %d %s /nrf bars | Brewmaster 2 x 6 pages, 16 rows, 1 change, 5 notes, 1 fixed detail | manual / no macro, writes 0"):format(interface,locale))
    return
end
slash("bars restore")
assert(not t.shown and main.profile.shown and main.leave.shown)
click(main.profile)
assert(B.Profiles()[1].slots==slots and not main.confirm.enabled and main.rows[1].label:find("810018",1,true))
click(main.leave)
assert(t.shown and not main.profile.shown)
local function hover(button)
    button.scripts.OnEnter(button)
    local found=false
    for _,w in ipairs(made) do
        if w.shown and w.anchor and w.anchor[1]=="BOTTOMLEFT" and w.width==48 and w.height==48 then
            found=w.anchor[4]
        end
    end
    button.scripts.OnLeave(button)
    return found
end
assert(hover(t.keys.F)==348 and hover(t.keys.G)==398)
assert(t.clicks.click3.label=="3+" and hover(t.clicks.click3)==448)
assert(t.clicks.click4.label=="4X" and not t.clicks.click4.enabled)
click(t.keys.F)
click(t.keys.G)
click(t.clicks.click3)
click(t.keys["6"])
local links=assistant.tartarus.links
assert(links.F.slot==61 and links.G.slot==62 and links.click3.slot==65 and links["6"].slot==6)
assert(t.clicks.click3.label=="3M")
click(main.preview)
counts(0,0,0)
local function oneChange()
    local plan=assert(B.preview,"no actual preview")
    assert(plan.tartarus and #plan.changes==1 and main.confirm.enabled)
    local c=plan.changes[1]
    assert(c.key=="6" and c.slot==6 and c.before.kind=="empty" and c.after.id==116705)
    local protected=false
    for _,item in ipairs(plan.items) do
        if item.key=="SHIFT-1" then protected=item.slot==49 and item.reason=="protected" end
    end
    assert(protected and t.keys["SHIFT-1"].label:find(" X",1,true))
end
oneChange()
click(main.preview)
oneChange()
counts(0,0,0)

-- A manual edit between preview and confirmation must invalidate the plan.
f.bar[6]={kind="item",id=777}
click(main.confirm)
assert(B.status=="stale" and not main.confirm.enabled and f.bar[6].id==777)
counts(0,0,0)
f.bar[6]=nil
click(main.preview)
oneChange()
f.combat=true
click(main.confirm)
f.combat=false
assert(not f.bar[6])
counts(0,0,0)
click(main.preview)
oneChange()
click(main.confirm)
assert(main.undo.enabled and f.bar[6].kind=="spell" and f.bar[6].id==116705)
counts(1,0,0)
click(main.undo)
assert(not f.bar[6] and not main.undo.enabled and B.status=="undone")
counts(1,1,0)

-- A click slot uses the native class-macro dialog, never the existing Shift action.
click(main.classMacros)
local p=assert(main.suggestions,"class-macro dialog missing")
local close
for _,w in ipairs(made) do
    if w.parent==p and w.kind=="Button" and w.anchor and w.anchor[1]=="TOPRIGHT" then close=w end
end
assert(close and p.shown and p.choices[1].label==f.spell)
local clickBody="#showtooltip\n/cast "..f.spell
local function chooseRing()
    click(p.choices[1])
    assert(p.body.label==clickBody and p.create.enabled)
    assert(p.status.label:find("NRFTapRing1",1,true) and not p.auto.enabled)
end
chooseRing()
counts(1,1,0)
-- Changing the key on the selected slot must not authorize even macro creation.
f.cells[5].gamepad="PAD1"
click(p.create)
assert(not f.bar[65] and not p.create.enabled)
counts(1,1,0)
f.cells[5].gamepad=nil
click(close)
click(main.classMacros)
chooseRing()
click(p.create)
assert(f.bar[65] and f.bar[65].id==122 and main.undo.enabled)
assert(f.list[2].name=="NRFTapRing1" and f.list[2].body==clickBody)
counts(2,1,1)
click(close)
click(main.undo)
assert(not f.bar[65] and not main.undo.enabled and f.list[2].body==clickBody)
counts(2,2,1)
click(main.classMacros)
chooseRing()
click(p.create)
assert(f.bar[65] and f.bar[65].id==122 and main.undo.enabled)
counts(3,2,1)
click(close)
click(main.undo)
assert(not f.bar[65] and f.list[2].body==clickBody)
counts(3,3,1)

-- A modified class macro is never reused as if it were the original.
f.list[2].body="/say manually edited"
click(main.classMacros)
click(p.choices[1])
assert(not p.create.enabled and not f.bar[65] and #f.list==2)
click(close)
counts(3,3,1)

-- 8bf routing proof. A secure F block with normalized CRLF may be used for
-- highlighting. Changing the first block or the effective key denies it.
local key,step="NRFRot3","/cast Tiger Palm"
local target="NRFSequence"..key
local plain="#showtooltip\n/click "..target
addon.char.rotationPresetsOff=false
addon.char.presetKeys={damage=key}
addon.db.rotationStore={MONK={specs={[268]={{key=key,preset="damage",body=plain,steps={{macro=step}}}}}}}
f.list[3]={name=key,icon=134400,body=plain:gsub("\n","\r\n").."\r\n"}
f.bar[61]={kind="macro",id=123,name=key}
f.effective.F="CLICK "..target..":LeftButton"
env[target]={usesBlocks=true,rotationBody=plain,GetAttribute=function(_,a)if a=="block1" then return step end end}
-- The stored command determines the candidate button. The effective command
-- determines whether this route may actually be used. This is not a cast test.
local function trace(k,command,expected,slot,id,name)
    local raw,active=env.GetBindingAction(k,false),env.GetBindingAction(k,true)
    assert(raw==command and active==expected)
    local b=assert(f.buttons[k])
    assert(b.bindingAction==raw and b.action==slot and b:CalculateAction("LeftButton")==slot)
    local a=assert(B.Read(slot))
    assert(a.kind=="macro" and a.id==id and B.MacroName(id)==name and B.MacroLookup(name)==id)
    local link,_,reason=B.Tartarus.Find(k)
    if expected=="CLICK Unrelated:LeftButton" then
        assert(not link and reason)
    else
        assert(link and link.slot==slot and not reason)
    end
    print(k,raw,active,slot,id,name,reason or "routed")
end
local function ring(active)
    trace("SHIFT-1","MULTIACTIONBAR2BUTTON1",active or "MULTIACTIONBAR2BUTTON1",49,121,"NRFRing1")
end
local function first(active)
    trace("F","MULTIACTIONBAR1BUTTON1",active or "MULTIACTIONBAR1BUTTON1",61,123,key)
end
send("UPDATE_BINDINGS")
first("CLICK "..target..":LeftButton")
ring()
local action={name="NRFRing1",id=121,key="SHIFT-1",classSpell=116844}
local records=assert(B.state.classMacros)
assert(not records[116844] and not B.VerifyClass(action,49))
local book=assert(addon.MacroTools.Library())
assert(book.entries[1].body==B.ClassChoices()[1].body)
records[116844]={owner=book.owner,entry=book.entries[1],slot=49}
assert(B.VerifyClass(action,49))
-- Same text, stale icon in synthetic receipt. The user can still route
-- the same macro. The assistant may no longer treat it as its own.
records[116844].entry.icon=98765
assert(not B.VerifyClass(action,49))
ring()
f.bar[49].sub,f.bar[49].id="spell",116844
ring()
f.bar[49].sub,f.bar[49].id=nil,121
records[116844]=nil
f.effective["SHIFT-1"]="CLICK Unrelated:LeftButton"
send("UPDATE_BINDINGS")
ring(f.effective["SHIFT-1"])
f.effective["SHIFT-1"]=nil
send("UPDATE_BINDINGS")
assert(hover(t.keys.F)==348 and t.clicks.click3.shown and t.clicks.click3.label=="3M")
env[target].GetAttribute=function()return "/cast Changed" end
send("UPDATE_BINDINGS")
assert(not hover(t.keys.F) and not next((B.Tartarus.ClickRow())) and not t.clicks.click3.allowed and t.clicks.click3.label=="3")
f.effective.F="CLICK Unrelated:LeftButton"
send("UPDATE_BINDINGS")
first(f.effective.F)
assert(not hover(t.keys.F) and not next((B.Tartarus.ClickRow())) and not t.clicks.click3.allowed and t.clicks.click3.label=="3")
f.effective.F=nil
send("UPDATE_BINDINGS")
first()
ring()
assert(hover(t.keys.F)==348 and t.clicks.click3.shown)
counts(3,3,1)
print(("PASS Retail %d %s /nrf bars | TOC + old profile read-only + Shift+1 X | F/G incl. block + 3+/4X | Preview x2, stale, combat, Confirm, Undo | class macro Ring creation, reuse, Undo x2, conflict | binding writes 0"):format(interface,locale))
