-- Synthetic Retail TOC login. The widget and run helpers below come from R6 tests/test_bootstrap.lua:1-119.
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
        GetLocale = function() return "enUS" end,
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

unpack=unpack or table.unpack
local function packed(t)
    if type(t)~="table" then return type(t).."="..tostring(t) end
    local items={}
    for k,v in pairs(t) do items[#items+1]=packed(k).."/"..packed(v) end
    table.sort(items)
    return "{"..table.concat(items,";").."}"
end

local function play(code,environment)
    -- Execute only the synthetic snippet provided to the mock secure button.
    -- This checks control flow, never the WoW protected-action environment.
    local chunk
    if setfenv then
        chunk=setfenv(assert(loadstring(code)),environment)
    else
        chunk=assert(load(code,"synthetic button","t",environment))
    end
    return chunk()
end
local function test(o)
    -- Real character macro, synthetic game state. No file contains character data.
    local key = o.key or "F"
    local column = key=="G" and 2 or 1
    local slot=60+column
    local command="MULTIACTIONBAR1BUTTON"..column
    local bar="MultiBarBottomLeftButton"
    local macro="NRFRot1"
    local runner="NRFSequence"..macro
    local launcher="/nq\n/click "..runner
    local preset=key=="G" and "heal" or "damage"
    local step={name="Frostbolt",id=116,icon=135846}
    if not o.spell then step.macro="/cast Frostbolt" end
    local rec={key=macro,label="Frost",steps={step},resetMode="combat",body=o.saved or launcher,macroFormat=o.format or 2}
    if not o.personal then rec.preset=preset end
    if o.suffix then rec.body=assert(o.actual) end
    local specs={[62]={rec}}
    local store={MAGE={specs=specs,serial=1}}
    if o.missingStore then store=nil end
    if o.missingSpec then specs[62]=nil end
    if o.bad then specs[62][2]="junk";specs[62][3]=13 end
    if o.doubleRecord then specs[62][2]=rec end
    local imported={key="BuddyRot99",steps={{name="Legacy"}},label="Legacy"}
    local char={presetKeys={[preset]=macro},barAssistant={enabled=true,confirmed=true,profile="tartarus",
         managed={},protected={},slots={},tartarus={links={[key]={command=command,slot=slot,bar=bar}}}}}
    if o.presetsOff then char.rotationPresetsOff=true end
    if o.legacy then char.rotations={imported};char.rotationSerial=99 end
    local enabled={characters=false,delves=false,omnium=false,transmog=false,meters=false,bars=o.bars or false,
        mail=false,consumables=false,rings=false}
    local userdata={Retail={buddy=char}}
    local account={Retail={buddy={enabled=enabled,rotationStore=store}}}
    local db={NoRushFlowDB=account,NoRushFlowCharDB=userdata}
    if o.external then
        db.BuddyRotationCharDB={rotations={imported},rotationSerial=99}
        db.BuddyRotationDB={rotationStore={MAGE={serial=100,specs={[63]={{key="BuddyRot100",label="Ex",steps={{name="External"}}}}}}}}
    end
    local function state()
        return packed({store=account.Retail.buddy.rotationStore,rotations=char.rotations,serial=char.rotationSerial,
            migrated=char.rotationsMigrated,imported=userdata.Retail.rotationImported,presetKeys=char.presetKeys,
            off=char.rotationPresetsOff,standalone=db.BuddyRotationDB, standaloneChar=db.BuddyRotationCharDB})
    end
    local pristine=state()
    local calls,active,denied={},{},{}
    local function forbid(name)
        return function() denied[#denied+1]=name;error("unexpected call "..name) end
    end
    for _,name in ipairs({"EditMacro","CreateMacro","DeleteMacro","SetBinding","SetBindingClick","SaveBindings",
        "SetBindingSpell","SetBindingItem","SetBindingMacro","PickupMacro","PickupAction","PickupSpell","PlaceAction",
        "SetOverrideBinding","SetOverrideBindingSpell","SetOverrideBindingMacro","ClearCursor","ReloadUI"}) do
        db[name]=forbid(name)
    end
    local foreign=o.foreign
    local spec=62
    local hidden=o.missing or o.late
    local id=o.id or 121
    local body=o.actual or launcher
    local combat=o.combat
    local function currentMacro(index)
        if o.account and index==1 then return macro,134400,body end
        if not o.account and not hidden and (index==121 or (index==122 and o.duplicate)) then return macro,134400,body end
        if not hidden and index==122 and id==122 then return "Other",134400,"/cast Other" end
    end
    db.MAX_ACCOUNT_MACROS=120
    db.MAX_CHARACTER_MACROS=30
    db.GetNumMacros=function() if o.account then return 1,0 end; return 0,hidden and 0 or ((id==122 or o.duplicate) and 2 or 1) end
    db.GetMacroInfo=currentMacro
    db.C_Macro={GetMacroName=function(i) return (currentMacro(i)) end}
    db.GetMacroIndexByName=function(name) return name==macro and not hidden and 121 or 0 end
    db.GetBindingKey=function(c)
        if c==command then return key,o.alsoShift and "SHIFT-1" or nil end
    end
    db.GetBindingAction=function(k,check)
        if k~=key and not (k=="SHIFT-1" and o.alsoShift) then return "" end
        if check then
            if o.selfSpoof then return "CLICK "..runner..":LeftButton" end
            if foreign then return "CLICK External:LeftButton" end
            if active[k] then return "CLICK "..active[k].name..":LeftButton" end
        end
        return o.base or command
    end
    db.GetActionInfo=function(s) if s==slot then return o.kind or "macro",id end end
    db.GetActionText=function(s) if s==slot then return o.label or macro end end
    db.GetActionBarPage=function() return 1 end
    db.C_ActionBar={GetActionText=db.GetActionText,GetActionBarPage=db.GetActionBarPage,HasAction=function(s) return s==slot end}
    db.C_SpecializationInfo={GetSpecialization=function() return 1 end,
        GetSpecializationInfo=function() return spec,"Arcane",nil,nil,"DAMAGER" end}
    db.InCombatLockdown=function() return combat==true end
    db.IsLoggedIn=function() return true end
    db.GetTime=function() return 10 end
    db.SetOverrideBindingClick=function(owner,priority,k,name,mouse)
        calls[#calls+1]={key=k,name=name,priority=priority,combat=combat,mouse=mouse,owner=owner}
        active[k]=calls[#calls]
    end
    db.ClearOverrideBindings=function(owner)
        if combat then denied[#denied+1]="ClearOverrideBindings during combat" end
        for k,r in pairs(active) do if owner==r.owner then active[k]=nil end end
    end
    db.RegisterStateDriver=function(owner,name,cond)
        owner.drivers=owner.drivers or {}
        owner.drivers[name]=cond
    end
    db.SecureHandlerWrapScript=function(w,event,_,script)
        w.wrapped=w.wrapped or {};w.wrapped[event]=script
    end
    local env,ns,fire,timers,project,frames=run(tonumber(arg[2]) or 120107,{storage=db,active={AzerothBuddyUI=true,BuddyRotation=o.external}})
    assert(project.client=="Retail")
    local addon=assert(ns.NRF)
    addon.CreateMinimap=function() end
    addon.InitializeGatherHighlight=nil
    if o.newapi then env.GetSpecialization,env.GetSpecializationInfo=nil,nil end
    if o.external then env.SlashCmdList.BUDDYROTATION=function() end end
    env.UIParent=widget("Frame")
    local create=env.CreateFrame
    env.CreateFrame=function(kind,name,parent,template)
        local w=create(kind,name,parent,template)
        w.attrs={}
        function w:SetAttribute(k,v) self.attrs[k]=v end
        function w:GetAttribute(k) return self.attrs[k] end
        function w:IsForbidden() return false end
        function w:GetName() return name end
        function w:CallMethod(k,...) return self[k](self,...) end
        function w:ClearBindings() return db.ClearOverrideBindings(self) end
        function w:SetBindingClick(...) return db.SetOverrideBindingClick(self,...) end
        function w:IsVisible() return true end
        if name then env[name]=w end
        return w
    end
    for i=1,12 do
        local w=env.CreateFrame("Button",bar..i)
        w.action=60+i
        w._state_action=(i==column and o.fakeState) or w.action
        w.bindingAction=(i==column and o.command) or "MULTIACTIONBAR1BUTTON"..i
        w:SetAttribute("action",w.action)
        function w:CalculateAction() return (i==column and o.calc) or self.action end
        function w:GetRect() return (i-1)*32,10,30,30 end
        function w:GetEffectiveScale() return 1 end
        function w:GetEffectiveAlpha() return 1 end
    end

    local function verify()
        assert(#denied==0,"forbidden writes attempted: "..table.concat(denied,","))
        assert(state()==pristine,"stored rotation / serial / legacy flags changed")
        for _,r in ipairs(calls) do
            assert(r.priority==false and not r.combat,"unsafe override priority or combat")
            assert(r.key==key and r.key~="SHIFT-1" and r.name==runner,"unexpected key/runner "..tostring(r.key))
            assert(r.mouse==nil or r.mouse=="LeftButton","unexpected click")
        end
    end
    local function emit(event,arg)
        fire(event,arg)
        local rounds=0
        while #timers>0 do
            rounds=rounds+1;assert(rounds<100,"timer loop on "..event)
            table.remove(timers,1)()
        end
        verify()
    end
    emit("PLAYER_LOGIN")
    assert(env.SLASH_NRFROTATION1=="/nrfrotation","rotation not loaded")
    assert(addon.RotationStore and addon.RotationCompiler)
    if o.combat then
        assert(#calls==0,"combat override")
        combat=false
        emit("PLAYER_REGEN_ENABLED")
    end
    emit("PLAYER_ENTERING_WORLD")
    if o.late then
        assert(#calls==0,"installed before macro data")
        hidden=false
        emit("UPDATE_MACROS")
    end
    local w=env[runner]
    if o.none then
        assert(not w or not w:GetAttribute("type"),"unverified live runner")
        assert(#calls==0,"unverified route")
    elseif o.noRoute then
        assert(#calls==0,"wrong target or key was routed")
    else
        assert(w and w:GetAttribute("count")==1,"runner absent or empty")
        assert(w.rotationBody==launcher,"unexpected runtime launcher")
        assert(w.wrapped and w.wrapped.OnClick,"secure handler missing")
        play(w.wrapped.OnClick,{self=w,SecureCmdOptionParse=function() return "player" end})
        if o.spell then
            assert(w:GetAttribute("type")=="spell" and w:GetAttribute("spell")==step.name,"wrong spell")
            assert(#calls==0,"non-block override")
        else
            assert(w:GetAttribute("type")=="macro" and w:GetAttribute("block1")==step.macro
                and w:GetAttribute("macrotext")==step.macro,"wrong macro block")
            assert(active[key],"expected override absent")
            assert(env.GetBindingAction(key,true)=="CLICK "..runner..":LeftButton")
            if o.state then
                local owner=active[key].owner
                local handler=owner:GetAttribute("_onstate-bars")
                if handler then
                    play(handler,{self=owner,newstate="other"})
                    assert(not active[key],"state transition did not release override")
                    play(handler,{self=owner,newstate="own"})
                    verify()
                    assert(active[key],"expected override after state transition")
                end
            end
            if o.bars then
                local link,_,reason,stage=addon.Bars.Tartarus.Find(key)
                assert(link and link.slot==slot,"Tartarus.Find rejected route: "..tostring(reason).." "..tostring(stage))
            end
        end
    end
    local initial=#calls
    for _,event in ipairs({"UPDATE_BINDINGS","SPELLS_CHANGED","LEARNED_SPELL_IN_TAB","PLAYER_TALENT_UPDATE",
        "ACTIONBAR_SLOT_CHANGED","UPDATE_MACROS","PLAYER_REGEN_ENABLED"}) do
        emit(event,event=="ACTIONBAR_SLOT_CHANGED" and slot or nil)
    end
    if o.none or o.noRoute or o.spell then
        assert(#calls==0,"forbidden override after event")
    else
        assert(active[key],"own binding lost after refresh")
        assert(#calls==initial,"unchanged route reinstalled on event")
    end
    if o.replaced then
        body="/cast Other"
        emit("UPDATE_MACROS")
        assert(not active[key],"foreign macro kept override")
    end
    if o.slotChanged then
        id=122
        emit("ACTIONBAR_SLOT_CHANGED",slot)
        assert(not active[key],"foreign slot kept override")
    end
    if o.newOwner then
        foreign=true
        emit("UPDATE_BINDINGS")
        assert(not active[key],"external override not released")
    end
    if o.lost then
        active[key]=nil
        emit("UPDATE_BINDINGS")
        assert(active[key],"existing verified route lost after UPDATE_BINDINGS")
    end
    if o.spoofGlobal then
        env[runner]={}
        emit("UPDATE_BINDINGS")
        assert(not active[key],"foreign global kept override")
    end
    if o.swap then
        spec=63
        emit("PLAYER_SPECIALIZATION_CHANGED","player")
        assert(not active[key],"old specialization kept override")
    end
end

local cases={
    {"F exact launcher",{}},
    {"G exact launcher",{key="G"}},
    {"F plus real Tartarus resolver",{bars=true}},
    {"G plus real Tartarus resolver",{key="G",bars=true}},
    {"EOL CRLF",{actual="/nq\r\n/click NRFSequenceNRFRot1\r\n"}},
    {"non-block /click",{personal=true,spell=true}},
    {"C_SpecializationInfo only",{newapi=true}},
    {"SHIFT-1 protected",{key="SHIFT-1",noRoute=true}},
    {"external redirect",{foreign=true,noRoute=true}},
    {"base binding mismatch",{base="MULTIACTIONBAR1BUTTON2",noRoute=true}},
    {"macro ID mismatch",{id=122,noRoute=true}},
    {"action label mismatch",{label="Other",noRoute=true}},
    {"button state mismatch",{fakeState=62,noRoute=true}},
    {"calculated slot mismatch",{calc=62,noRoute=true}},
    {"foreign macro text",{actual="/cast Other",none=true}},
    {"foreign saved text",{saved="/cast Other",none=true}},
    {"duplicate character macro",{duplicate=true,none=true}},
    {"missing macro",{missing=true,none=true}},
    {"late macro data",{late=true}},
    {"character legacy unchanged",{legacy=true}},
    {"standalone legacy unchanged",{external=true}},
    {"old format unchanged",{format=1}},
    {"login in combat",{combat=true}},
    {"macro replaced",{replaced=true}},
    {"slot replaced",{slotChanged=true}},
    {"new external override",{newOwner=true}},
    {"specialization changed",{swap=true}},
    {"account macro only",{account=true,none=true}},
    {"action is spell",{kind="spell",noRoute=true}},
    {"secure state transition",{state=true}},
    {"button command mismatch",{command="MULTIACTIONBAR1BUTTON2",noRoute=true}},
    {"foreign extra line",{actual="/nq\n/click NRFSequenceNRFRot1\n/cast Other",none=true}},
    {"foreign saved and live text",{saved="/cast Other",actual="/cast Other",none=true}},
    {"same CRLF stored and live",{suffix=true,actual="/nq\r\n/click NRFSequenceNRFRot1\r\n"}},
}
if arg[1]=="--stress" then
    for _,extra in ipairs({
    {"no store",{missingStore=true,none=true}},
    {"missing spec",{missingSpec=true,none=true}},
    {"fallback label foreign",{actual="/nq\n/click NRFSequenceNRFRot1 ",none=true}},
    {"spoofed own route",{selfSpoof=true,noRoute=true}},
    {"two bindings",{alsoShift=true,noRoute=true}},
    {"owned redirect cleared outside",{lost=true}},
    {"same CRLF stored and live F resolver",{suffix=true,actual="/nq\r\n/click NRFSequenceNRFRot1\r\n",bars=true}},
    {"LF body plus CRLF ending, live CRLF F resolver",{saved="/nq\n/click NRFSequenceNRFRot1\r\n",actual="/nq\r\n/click NRFSequenceNRFRot1\r\n",bars=true}},
    {"unexpected data record",{bad=true}},
    {"duplicate stored key",{doubleRecord=true,none=true}},
    {"disabled presets",{presetsOff=true,none=true}},
    {"replaced owner at matching name",{spoofGlobal=true}},

    }) do cases[#cases+1]=extra end
end
local failures=0
for _,case in ipairs(cases) do
    local ok,err=xpcall(function() test(case[2]) end,debug.traceback)
    if not ok then
        failures=failures+1
        print("FAIL "..case[1].." | "..err:match("^[^\n]+"))
        if failures==1 then print(err) end
    else print("PASS "..case[1]) end
end
print(("%d/%d synthetic Retail regression cases passed"):format(#cases-failures,#cases))
if failures>0 then os.exit(1) end
