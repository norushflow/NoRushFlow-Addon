local fixture = assert(loadfile("tests/test_bar_assistant.lua"))("fixture")
local function bindings(f)
    local B, env = f.B, f.env
    local T = B.Tartarus
    local commands, effective, keys, buttons = {}, {}, {}, {}
    f.buttons, f.commands, f.effective, f.keys = buttons, commands, effective, keys
    f.T, f.role = T, "DAMAGER"
    env.GetSpecializationInfo = function() return f.spec,"Test",nil,nil,f.role end
    env.UnitGroupRolesAssigned = function() return f.role or "NONE" end
    env.GetBindingAction = function(key, overrides) return overrides and effective[key] or commands[key] or "" end
    env.GetBindingKey = function(command) return keys[command], f.duplicate end
    local function bar(row, prefix, command, first, y)
        for i, key in ipairs(row) do
            local binding = command..i
            local b = {action=first+i-1, bindingAction=binding, x=400+50*i, y=y}
            function b:IsForbidden() return self.forbidden or false end
            function b:IsVisible() return not self.hidden end
            function b:GetEffectiveAlpha() return self.alpha or 1 end
            function b:GetEffectiveScale() return 1 end
            function b:GetRect() return self.x,self.y,44,44 end
            function b:CalculateAction() return self.override or self.action end
            env[prefix..i], commands[key], keys[binding], buttons[key] = b,binding,key,b
        end
    end
    -- Intentionally different from the generic first three pages.
    bar(T.rows[1], "MultiBarRightButton","MULTIACTIONBAR3BUTTON",25,200)
    bar(T.rows[2], "MultiBarBottomRightButton","MULTIACTIONBAR2BUTTON",49,150)
    bar({"F","G","H"}, "ActionButton","ACTIONBUTTON",1,100)
    function f.slot(key) return buttons[key].action end
    function f.action(key)
        local entry = f.slots[f.slot(key)]
        return entry and entry[2]
    end
end

local function setup(client, saved)
    local f = fixture(client, saved)
    local B, T = f.B, f.B.Tartarus
    bindings(f)
    function f.bind(...)
        if not B.state.enabled then B.Enable(true) end
        if not B.state.profile then T.Select(true) end
        for _, key in ipairs({...}) do
            T.Calibrate(key)
            assert(T.Resolve(key) == f.slot(key), client.." calibration "..key)
        end
    end
    function f.bindAll()
        for _, row in ipairs(T.rows) do f.bind(unpack(row)) end
    end
    function f.ability(id, name, rank)
        f.names[id] = name
        return f.learn(id,rank)
    end
    function f.item(plan, key)
        for _, item in ipairs(plan.items) do if item.key == key then return item end end
        error(key)
    end
    f.auto = client=="Forever"
    -- Retail is manual: nothing happens on its own, one confirmation leads to the same result.
    function f.settle()
        local B, before = f.B, f.writes
        f.flush()
        if f.auto then return end
        assert(f.writes==before and not B.state.auto)
        if B.Preview() then assert(B.Confirm()) end
    end
    function f.idempotent()
        local B=f.B
        local before, undo = f.writes, B.Layout().undo
        assert(#B.Preview().changes == 0 and #B.Preview().changes == 0)
        assert(B.Confirm() and f.writes == before and B.Layout().undo == undo)
    end
    return f
end

local function macros(f, heal)
    local env = f.env
    local account, personal = {{"Other",1,"/test"}}, {{"NRFRot1",1,"/click test"}}
    if heal then personal[2] = {"NRFRot2",1,"/click heal"} end
    env.MAX_CHARACTER_MACROS = 18
    env.GetNumMacros = function() return #account, #personal end
    env.GetMacroInfo = function(index)
        local m = index>120 and personal[index-120] or account[index]
        if m then return unpack(m) end
    end
    env.PickupMacro = function(id)
        assert(not f.combat and personal[id-120])
        f.cursor = {"macro",id}
    end
    f.created = 0
    env.CreateMacro = function(name, icon, body, character)
        assert(not f.combat and not f.cursor and character == true)
        assert(name:match("^NRFHeal[1-9]%d?$") and #body <= 255)
        f.created = f.created+1
        if f.reject then error("API denied") end
        table.insert(personal,{name,icon,body})
        return 120+#personal
    end
    return account, personal
end

-- Render the actual menu from the TOC, using the existing bootstrap widgets and the same synthetic bars.
local function model(client, locale, interface, trace)
    local run, widgets = assert(loadfile("tests/test_bootstrap.lua"))("ui")
    local f = setup(client)
    local env, spaces, _, _, project = run(interface or (client=="Retail" and 120107 or 16001), {locale=locale,storage={
        NoRushFlowDB={[client]={buddy={enabled={bars=true,characters=false,delves=false,omnium=false,
            transmog=false,meters=false,mail=false,consumables=false,rings=false}}}}
    }})
    for k,v in pairs(f.env) do
        if k~="_G" and k~="GetLocale" and k~="CreateFrame" and k~="SlashCmdList" then env[k]=v end
    end
    env.GetPrimaryTalentTree=function() return f.spec end
    f.widgets, f.project = widgets(env), project
    f.env, f.addon, f.B = env, spaces.NRF, spaces.NRF.Bars
    f.T=f.B.Tartarus
    function f.event(event, arg) f.B.events:handler(event,arg) end
    if trace then trace(env, f) end
    -- These tests check the menu of the single steps underneath. The keypad page has its own (test_class_keypad.lua).
    if not trace then f.B.Keypad=nil end
    env.SlashCmdList.NRFBARS("")
    local function click(button, mouse) return button.scripts.OnClick(button, mouse or "LeftButton") end
    local w=f.B.window
    click(w.enable)
    assert(w.tartarus.shown and f.B.state.profile=="tartarus" and not f.B.state.auto)
    return f,w,click
end

if ... == "fixture" then return setup, macros, model, bindings end

local function calibration(client)
    local f = setup(client)
    local B, T = f.B, f.T
    f.learn(2139)
    T.Select(true)
    assert(not B.state.profile and not B.state.tartarus and not B.Preview())
    f.bind()
    assert(B.state.profile=="tartarus" and not next(B.Layout().links))
    assert(#B.Preview().changes==0 and not B.Confirm() and f.writes==0)
    local b = f.buttons["6"]
    local function refused()
        T.Calibrate("6")
        assert(not B.Layout().links["6"] and f.writes==0)
    end
    f.duplicate="K" refused() f.duplicate=nil
    b.hidden=true refused() b.hidden=false
    b.forbidden=true refused() b.forbidden=false
    b.alpha=0 refused() b.alpha=1
    b.override=12 refused() b.override=nil
    b.action=75 refused() b.action=52
    f.effective["6"]="CLICK Other:LeftButton" refused() f.effective["6"]=nil
    local command = f.commands["6"]
    f.commands["6"]="" refused() f.commands["6"]=command
    f.keys[command]="X" refused() f.keys[command]="6"
    f.buttons.F.x=800
    T.Calibrate("F") T.Calibrate("G")
    assert(not next(B.Layout().links))
    f.buttons.F.x=450
    T.Calibrate("H")
    assert(not next(B.Layout().links))
    f.bind("6")
    f.duplicate="K"
    assert(f.item(B.Preview(),"6").reason=="ambiguous")
    f.duplicate=nil
    f.buttons["7"].action=b.action
    T.Calibrate("7")
    assert(not B.Layout().links["7"] and B.status=="duplicate")
    f.buttons["7"].action=53
    assert(#B.Preview().changes==1 and f.writes==0 and not next(B.state.managed))
    b.action=56
    assert(not B.Confirm() and f.writes==0 and f.item(B.Preview(),"6").reason=="changedSlot")
    b.action=52
    B.Preview()
    f.event("UPDATE_BINDINGS")
    assert(not B.preview and not B.Confirm())
    assert(B.Preview() and B.Confirm() and f.action("6")==2139 and not f.slots[6])
    f.idempotent()
    b.hidden=true
    assert(not B.Undo() and f.action("6")==2139)
    b.hidden=false
    assert(B.Undo() and not f.action("6"))
    f.verify()
end

local function roles(client)
    local f = setup(client)
    local B,T = f.B,f.T
    f.class,f.spec = "WARRIOR",client=="Retail" and 71 or 1
    local stun = client=="Retail" and 107570 or 12809
    local cd = client=="Retail" and 107574 or 1329555
    local cd2 = client=="Retail" and 1719 or 12328
    local core = client=="Retail" and 1464 or 78
    f.ability(6552,"Pummel")
    f.ability(stun,"Stun")
    f.ability(100,"Charge")
    f.ability(355,"Taunt")
    f.ability(871,"Shield Wall")
    f.ability(cd,"Cooldown A")
    f.ability(cd2,"Cooldown B")
    f.ability(core,"Strike")
    f.ability(6673,"Battle Shout")
    f.bindAll()
    T.Cycle("click")
    local p=B.Preview()
    -- Arms has no taunt filler on Shift+7 (Retail, see test_tartarus_coverage.lua).
    local taunt=f.auto and 355 or nil
    assert(#p.changes==(f.auto and 8 or 7) and p.clicks[1]=="Battle Shout" and f.writes==0)
    assert(f.item(p,"SHIFT-1").reason=="free" and f.item(p,"SHIFT-2").reason=="free")
    assert(B.Confirm() and f.action("6")==6552 and f.action("SHIFT-6")==stun)
    assert(f.action("7")==100 and f.action("SHIFT-7")==taunt and f.action("3")==871)
    assert(f.action("Q")==cd and f.action("E")==cd2 and f.action("1")==core)
    assert(not f.action("SHIFT-1") and not f.action("SHIFT-2") and not f.action("H"))
    f.idempotent()
    assert(B.SetAutomatic(true)==f.auto)
    f.role="TANK"
    f.event("PLAYER_ROLES_ASSIGNED")
    f.event("PLAYER_SPECIALIZATION_CHANGED","player")
    assert(#f.timers==(f.auto and 1 or 0))
    f.settle()
    assert(f.action("7")==355 and f.action("SHIFT-7")==100 and f.writes==(f.auto and 10 or 9))
    f.idempotent()
    assert(B.Undo() and f.action("7")==100 and f.action("SHIFT-7")==taunt)
    f.role=nil
    p=B.Preview()
    assert(p.role=="unknown" and #p.changes==0 and f.item(p,"7").reason=="unknown")
    T.Cycle("role")
    assert(B.Preview().role=="tank" and B.Confirm() and f.action("7")==355)
    T.Cycle("role")
    assert(B.Preview().role=="other" and B.Confirm() and f.action("7")==100)
    f.ability(12975,"Last Stand")
    T.Cycle("SHIFT-1") T.Cycle("SHIFT-1") T.Cycle("SHIFT-1")
    assert(T.Purpose("SHIFT-1","other")=="def")
    T.Calibrate("SHIFT-3")
    p=B.Preview()
    assert(#p.changes==1 and B.Confirm() and f.action("SHIFT-1")==12975)
    assert(not f.action("SHIFT-2") and not f.action("H"))
    f.verify()
end

local function rotations(client)
    local f=setup(client)
    local B=f.B
    f.class,f.spec="PRIEST",client=="Retail" and 256 or 1
    f.learn(2061)
    f.learn(585)
    local _, saved=macros(f,true)
    f.addon.char.presetKeys.heal="NRFRot2"
    local main={preset="damage",key="NRFRot1",body="/nq\n/click NRFSequenceNRFRot1",steps={{name="Smite",macro="/cast Smite"}}}
    saved[1][3]=main.body
    local heal={preset="heal",key="NRFRot2",body="/click heal",steps={{name="Flash Heal",mouseover=true}}}
    f.addon.db.rotationStore.PRIEST={specs={[f.spec]={main,heal}}}
    f.bind("G")
    assert(#B.Preview().changes==0)
    f.bind("F")
    -- The plain plan no longer fills F and G (own rotation preview, tests/test_dps_placement.lua).
    local plan=B.Preview()
    assert(f.item(plan,"F").reason=="missing" and f.item(plan,"G").reason=="noSecond")
    -- Launchers placed by an earlier version stay managed with their preset.
    for key,id in pairs({F=121,G=122}) do
        local preset=key=="F" and "damage" or "heal"
        f.slots[f.slot(key)]={"macro",id}
        B.state.managed[f.slot(key)]={kind="macro",id=id,name=saved[id-120][1],key=key,preset=preset,
            category=key=="F" and "rotation" or "second"}
    end
    assert(#B.Preview().changes==0 and f.writes==0 and f.action("F")==121 and f.action("G")==122)
    f.effective.F="CLICK NRFSequenceNRFRot1:LeftButton"
    f.env.NRFSequenceNRFRot1={usesBlocks=true,rotationBody=main.body,GetAttribute=function() return "/cast Smite" end}
    f.env.C_ActionBar.GetActionText=function(slot)
        local kind,id=f.env.GetActionInfo(slot)
        if kind=="macro" then return f.env.GetMacroInfo(id) end
    end
    -- EditMacro can notify the bar before the rotation stores its verified new text.
    for _, slot in ipairs({f.slot("F"), 0}) do
        saved[1][3]="/nq\n"..(slot==0 and "" or "/startattack [harm,nodead]\n").."/click NRFSequenceNRFRot1"
        f.event("ACTIONBAR_SLOT_CHANGED",slot)
        f.event("UPDATE_MACROS")
        main.body=saved[1][3]
        f.env.NRFSequenceNRFRot1.rotationBody=main.body
        f.flush()
        assert(B.state.managed[f.slot("F")] and not B.state.protected[f.slot("F")])
        assert(#B.Preview().changes==0 and f.writes==0 and f.created==0)
    end
    f.idempotent()
    saved[1][3]="/say changed by player"
    f.event("UPDATE_MACROS")
    f.flush()
    assert(B.state.protected[f.slot("F")] and not B.Undo() and f.action("F")==121 and f.writes==0)
    f.verify()
    -- Decided 22.12.2026 (ABGLEICH.md): key 1 may offer a spell that is also a step of the sequence on F.
    f.bind("1")
    local first=f.item(B.Preview(),"1").after
    assert(first and first.kind=="spell","key 1 offers its spell although F contains it")
end

local function healing(client)
    local function priest(saved)
        local f=setup(client,saved)
        f.class,f.spec="PRIEST",client=="Retail" and 256 or 1
        f.learn(2061,1)
        local account, personal=macros(f)
        account[2]={"nRFheaL1",1,"/personal"}
        personal[2]={"NRFHeal2",1,"/other"}
        if not saved then
            f.bind("3")
            f.T.Cycle("macro")
        end
        return f,account,personal
    end
    local f,account,personal=priest()
    local B=f.B
    local proposal=B.Preview().macro
    assert(proposal.name=="NRFHeal3" and proposal.create and f.created==0 and f.writes==0)
    assert(proposal.healBody=="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Flash Heal")
    assert(not B.Confirm() and not B.Layout().heals and not B.Layout().undo and f.created==0)
    assert(B.Preview().macro.name==proposal.name)
    account[3]={"NRFHeal3",1,"/collision"}
    assert(not B.Confirm(true) and f.created==0)
    account[3]=nil
    B.Preview()
    f.combat=true
    assert(not B.Confirm(true) and f.created==0)
    f.combat=false
    assert(B.Preview() and B.Confirm(true) and f.action("3")==123 and f.created==1)
    assert(personal[3][3]==proposal.healBody and personal[2][3]=="/other" and account[2][3]=="/personal")
    f.idempotent()
    assert(f.created==1 and B.SetAutomatic(true)==f.auto)
    if client=="Forever" then f.ability(9472,"Flash Heal",2) end
    f.event("SPELLS_CHANGED") f.flush()
    assert(f.created==1 and f.writes==1)
    local g,_,reloaded = priest(B.state)
    reloaded[3]=personal[3]
    g.slots=f.slots
    g.event("PLAYER_ENTERING_WORLD") for _=1,6 do g.flush() end -- this model has no macro limits, the login check gives up waiting
    B=g.B
    assert(B.state.profile=="tartarus" and B.state.auto==f.auto and g.writes==0 and g.created==0)
    g.idempotent()
    assert(B.Undo() and #reloaded==3 and not g.action("3") and g.created==0)
    assert(B.Preview().macro.id==123 and B.Confirm() and g.created==0)
    reloaded[3][3]="/edited"
    g.event("UPDATE_MACROS")
    assert(B.state.protected[g.slot("3")] and not B.Undo() and g.action("3")==123)
    f.verify() g.verify()

    for _, mode in ipairs({"denied","full","noAPI","unknown","partial","placeDenied"}) do
        local h,_,chars=priest()
        B=h.B
        if mode=="denied" then h.reject=true end
        if mode=="full" then h.env.MAX_CHARACTER_MACROS=2 end
        if mode=="noAPI" then h.env.CreateMacro=nil end
        if mode=="unknown" then h.env.GetMacroInfo=function() error("private") end end
        if mode=="partial" then
            local create=h.env.CreateMacro
            h.env.CreateMacro=function(...) create(...) return nil end
        end
        if mode=="placeDenied" then h.env.PlaceAction=function() error("rejected") end end
        local p=B.Preview()
        assert(h.created==0 and p.macro.healBody==proposal.healBody)
        if mode=="denied" or mode=="partial" or mode=="placeDenied" then
            assert(p.macro.create and not B.Confirm(true) and h.created==1)
            -- A refused creation stays manual. A refused placement is tried again with the same macro, never a second one.
            local n=B.Preview().macro
            if mode=="placeDenied" then assert(n.id==123 and not n.create and not n.manual) else assert(n.manual) end
            assert(not B.Confirm(true) and h.created==1)
        else
            assert(p.macro.manual and not p.macro.create and not B.Confirm(true) and h.created==0)
        end
        assert(h.writes==0 and not h.cursor and not B.Layout().undo and not B.state.auto)
        assert(chars[2][3]=="/other" and #chars==((mode=="partial" or mode=="placeDenied") and 3 or 2))
        h.verify()
    end
    local h=priest()
    h.book[1].isPassive=true
    assert(not h.B.Preview().macro and h.created==0)
    h.book[1].isPassive=false
    h.book[1].name="Heal\n/cast Other"
    assert(not h.B.Preview().macro and h.created==0)
    h.verify()
    local k=priest()
    k.bind("SHIFT-3")
    assert(k.B.Preview().macro.create and k.B.Confirm(true) and k.B.SetAutomatic(true)==k.auto)
    k.event("SPELLS_CHANGED") k.flush()
    assert(k.writes==1 and not k.action("SHIFT-3") and k.created==1,"duplicate heal under maintenance")
    k.verify()
    local l,_,library=priest()
    library[3]={"NRFHeal3",1,proposal.healBody}
    assert(l.B.Preview().macro.manual and not l.B.Confirm(true) and l.created==0 and l.writes==0)
    l.verify()
end

local function maintenance(client)
    local f=setup(client)
    local B=f.B
    f.level=4
    local old=f.learn(116,1)
    f.learn(2139).itemType=2
    f.learn(1953).isOffSpec=true
    f.bind("1","6","7")
    local initial=B.Preview()
    assert(#initial.changes==1 and #initial.empty==2 and f.writes==0)
    assert(B.Confirm() and f.action("1")==116 and B.SetAutomatic(true)==f.auto)
    f.book[2].itemType=1
    f.book[3].isOffSpec=false
    f.level=8
    if client=="Forever" then
        f.learn(205,2)
        f.ability(837,"Frostbolt",3).itemType=2
    else
        old.isOffSpec=true
        f.ability(431044,"Frostfire Bolt").actionID=116
    end
    f.combat=true
    for _, event in ipairs({"PLAYER_LEVEL_UP","LEARNED_SPELL_IN_TAB","SPELLS_CHANGED","PLAYER_TALENT_UPDATE"}) do
        f.event(event)
    end
    assert(#f.timers==(f.auto and 1 or 0))
    f.flush()
    assert(f.writes==1 and not B.Preview() and not B.Undo())
    f.combat=false
    f.special=true
    f.event("PLAYER_REGEN_ENABLED") f.flush()
    assert(f.writes==1 and not B.Preview())
    f.special=false
    f.page=2
    f.event("UPDATE_OVERRIDE_ACTIONBAR") f.flush()
    assert(f.writes==1 and not B.Preview())
    f.page=1
    f.event("ACTIONBAR_PAGE_CHANGED") f.settle()
    assert(f.action("1")== (client=="Forever" and 205 or 116) and f.action("6")==2139 and f.action("7")==1953)
    assert(f.writes==(client=="Forever" and 4 or 3))
    f.idempotent()
    assert(B.Undo() and f.action("1")==116 and not f.action("6") and not f.action("7"))
    local p=B.Preview()
    if client=="Retail" then
        assert(f.item(p,"1").after.override==431044 and #p.changes==2)
    else
        assert(f.item(p,"1").after.id==205)
    end
    assert(B.Confirm())
    local slot=f.slot("6")
    f.slots[slot]={"macro",1}
    f.event("ACTIONBAR_SLOT_CHANGED",slot)
    assert(B.state.protected[slot] and not B.state.managed[slot])
    assert(not B.Undo() and f.action("6")==1)
    f.T.Calibrate("6",true)
    assert(B.state.protected[slot] and B.status=="occupied")
    f.slots[slot]=nil
    f.event("ACTIONBAR_SLOT_CHANGED",slot)
    assert(f.item(B.Preview(),"6").reason=="protected")
    f.T.Calibrate("6",true)
    assert(not B.state.protected[slot] and f.item(B.Preview(),"6").after.id==2139)
    f.T.Calibrate("6",true)
    assert(B.state.protected[slot] and not B.preview)
    f.verify()
end

local function deny(client)
    local f=setup(client)
    local B=f.B
    f.learn(116)
    f.learn(2139)
    f.bind("1","6")
    local place=f.env.PlaceAction
    f.env.PlaceAction=function(slot)
        if slot==f.slot("1") then error("rejected") end
        place(slot)
    end
    assert(B.Preview() and not B.Confirm() and not B.Supported() and f.writes==1 and not f.cursor)
    assert(f.action("6")==2139 and not f.action("1"))
    assert(B.Undo() and not f.action("6") and not B.Layout().undo)
    f.verify()

    local g=setup(client)
    B=g.B
    g.learn(2139)
    g.bind("6")
    local pickup=g.env.C_Spell.PickupSpell
    g.env.C_Spell.PickupSpell=function(id) pickup(id) g.effective["6"]="OTHER" end
    assert(B.Preview() and not B.Confirm() and g.writes==0 and not g.cursor and not B.Layout().undo)
    g.verify()

    local h=setup(client)
    B=h.B
    B.Enable(true)
    B.state.protected[h.slot("1")],B.state.slots[h.slot("1")],B.state.slots[h.slot("2")]=true,"lock","keep" -- Saved by the earlier default mode.
    for _,key in ipairs({"1","2"}) do
        h.T.Calibrate(key)
        assert(B.status=="protected" and not B.Layout().links[key])
    end
    h.bind("Q","E","6","7","SHIFT-6")
    h.learn(2139)
    h.learn(client=="Retail" and 190319 or 11129)
    h.slots[h.slot("Q")]={"macro",1}
    h.slots[h.slot("6")]={"item",123}
    h.private=h.slot("E")
    local p=B.Preview()
    assert(#p.changes==0 and h.item(p,"6").reason=="occupied" and h.item(p,"E").reason=="unreadable")
    assert(B.Confirm() and h.writes==0 and not h.action("SHIFT-6"))
    assert(B.SetAutomatic(true)==h.auto)
    h.learn(1953)
    h.buttons["7"].hidden=true
    h.event("SPELLS_CHANGED") h.flush()
    assert(h.writes==0)
    h.buttons["7"].hidden=false
    h.event("PLAYER_SPECIALIZATION_CHANGED","party1") h.flush()
    assert(h.writes==0)
    h.event("PLAYER_SPECIALIZATION_CHANGED","player") h.settle()
    assert(h.writes==1 and h.action("7")==1953 and h.action("6")==123 and h.action("Q")==1)
    local re=setup(client,B.state)
    re.slots[h.slot("7")]={"spell",133}
    re.learn(1953)
    assert(not re.B.Preview())
    re.event("PLAYER_ENTERING_WORLD") re.flush()
    assert(re.B.state.protected[re.slot("7")] and re.writes==0 and re.action("7")==133)
    h.verify() re.verify()
end

-- The write itself goes wrong: an error after placing, combat between two slots.
local function interruptedWrites(client)
    local f=setup(client)
    f.learn(2139) f.bind("6")
    local place=f.env.PlaceAction
    f.env.PlaceAction=function(slot) place(slot) error("post hook") end
    assert(f.B.Preview() and not f.B.Confirm() and not f.B.Supported() and f.action("6")==2139)
    f.env.PlaceAction=place
    assert(f.B.Undo() and not f.action("6") and not f.cursor)
    f.verify()
    f=setup(client)
    f.learn(2139) f.learn(1953) f.bind("6","7")
    place=f.env.PlaceAction
    f.env.PlaceAction=function(slot) place(slot) f.combat=true end
    assert(#f.B.Preview().changes==2 and not f.B.Confirm() and f.B.Supported() and f.writes==1 and not f.B.Undo())
    f.combat=false f.env.PlaceAction=place
    assert(f.B.Undo() and not f.action("6") and not f.action("7"))
    f.verify()
end

local function ui(client)
    local f,w,click=model(client,"enUS")
    local B=f.B
    f.learn(116) f.learn(133) f.learn(1953) f.learn(2139)
    f.ability(client=="Retail" and 45438 or 11958,"Ice Block")
    f.learn(client=="Retail" and 190319 or 11129)
    local panel=w.tartarus
    local help=w.info.label
    for _, key in ipairs({"1","2","3","6","7","Q"}) do
        local b=panel.keys[key]
        b.scripts.OnEnter(b)
        assert(help~=w.info.label and w.info.label:find(key,1,true))
        b.scripts.OnLeave(b)
        assert(help==w.info.label)
        click(b)
    end
    click(panel.keys["1"],"RightButton")
    assert(B.state.protected[f.slot("1")])
    click(panel.keys["1"],"RightButton")
    assert(not B.state.protected[f.slot("1")])
    assert(not panel.keys.H and panel.options["SHIFT-1"].label:find("Configurable"))
    local undo=w.undo
    local leaves=0
    function undo:SetEnabled(enabled)
        if self.hovered and not enabled then
            leaves=leaves+1
            assert(leaves==1,"Undo recursion")
            self.scripts.OnLeave(self)
            self.hovered=false
        end
        self.enabled=enabled
    end
    click(w.preview)
    assert(#B.preview.changes==6 and f.writes==0)
    assert(click(w.confirm) and undo.enabled and f.writes==6)
    undo.hovered=true
    undo.scripts.OnEnter(undo)
    assert(click(undo) and leaves==1 and not undo.enabled and w.info.label==help)
    assert(f.writes==12 and not next(f.slots) and not B.Layout().undo)
    f.verify()

    local g,window,press=model(client,"enUS")
    g.class,g.spec="PRIEST",client=="Retail" and 256 or 1
    macros(g)
    g.learn(2061)
    local p=window.tartarus
    press(p.keys["3"])
    press(p.options.macro)
    press(window.preview)
    assert(g.created==0 and g.writes==0 and p.body.shown and p.body.label==g.B.preview.macro.healBody)
    assert(window.confirm.label=="Confirm + macro" and p.summary.label:find("Flash Heal"))
    assert(p.target.label:find("standing still") and p.target.label:find("friendly target"))
    assert(press(window.confirm) and g.created==1 and not p.body.shown and window.confirm.label=="Confirm")
    assert(press(window.undo) and g.writes==2 and not next(g.slots))
    g.verify()
end

local function replacements(client)
    local f=setup(client)
    if client=="Retail" then
        f.ability(212653,"Shimmer").actionID=1953
        f.ability(414658,"Ice Cold").actionID=45438
        f.bind("7","3")
        local p=f.B.Preview()
        assert(f.item(p,"7").after.override==212653 and f.item(p,"3").after.override==414658)
        assert(f.B.Confirm() and f.action("7")==1953 and f.action("3")==45438)
        f.idempotent()
        assert(f.B.Undo())
        f.book={}
        f.learn(319836).actionID=1953
        f.bind("1")
        assert(#f.B.Preview().changes==0)
        f.book={}
        f.learn(116) f.learn(133)
        f.spec=63
        assert(f.item(f.B.Preview(),"1").after.id==133)
        f.spec=64
        assert(not f.B.Confirm() and f.item(f.B.Preview(),"1").after.id==116)
    else
        f.class,f.spec="DRUID",2
        f.ability(414924,"Feral Charge (Cat)").actionID=1238122
        f.bind("6","SHIFT-6")
        assert(#f.B.Preview().changes==0)
        f.ability(16979,"Feral Charge (Bear)")
        f.ability(5211,"Bash")
        assert(f.B.Preview() and f.B.Confirm() and f.action("6")==16979 and f.action("SHIFT-6")==5211)
        local g=setup(client)
        g.class,g.spec="HUNTER",3
        g.ability(1317257,"Strider Kick")
        g.ability(781,"Disengage")
        g.ability(5116,"Concussive Shot")
        g.bind("6","SHIFT-6","7")
        assert(#g.B.Preview().changes==1 and g.B.Confirm() and g.action("7")==1317257)
        assert(not g.action("6") and not g.action("SHIFT-6"))
        g.verify()
        local h=setup(client)
        h.learn(116,1)
        h.learn(205,2).actionID=116
        h.bind("1")
        assert(h.B.Preview() and h.B.Confirm() and h.action("1")==205)
        h.verify()
    end
    f.verify()
end

local function generatedRotations(client)
    if client=="Retail" then return end -- Retail stores drafts through createRelease, see tests/retail/test_rotation_presets.lua.
    local f=setup(client)
    local B,N=f.B,f.addon
    f.class,f.spec="PRIEST",client=="Retail" and 256 or 1
    f.learn(585) f.learn(17) f.learn(2061)
    local _,personal=macros(f)
    local records={}
    N.char.presetKeys={}
    N.db.rotationStore.PRIEST={specs={[f.spec]=records}}
    N.StartRotationPresets({
        records=N.RotationStore.Records, serial=N.RotationStore.Serial, setSerial=N.RotationStore.SetSerial,
        sync=function(record)
            local plan=assert(N.RotationCompiler.Compile(record))
            record.body=plan.body
            personal[#personal+1]={record.key,1,record.body}
        end,
    })
    f.flush()
    assert(#records==2 and #personal==3 and records[2].preset=="heal")
    assert(client=="Retail" and records[2].steps[1].macro or records[2].steps[1].mouseover)
    f.bind("F","G")
    -- F and G stay empty in the plain plan. They have their own preview (tests/test_dps_placement.lua).
    local preview=B.Preview()
    assert(#preview.changes==0 and not f.item(preview,"F").after and not f.item(preview,"G").after)
    f.bind("3")
    f.T.Cycle("macro")
    f.env.CreateMacro=function(name,icon,body,character)
        assert(character and not next(f.slots),"create before placing numbered launchers")
        table.insert(personal,1,{name,icon,body})
        return 121
    end
    assert(B.Preview().macro.create and B.Confirm(true))
    assert(f.action("3")==121 and not f.action("F") and not f.action("G"))
    f.idempotent()
    assert(B.Undo() and #personal==4 and not next(f.slots))
    -- If a macro hook changes a destination during creation, no placements are allowed.
    table.remove(personal,1)
    B.Layout().heals=nil
    local before=f.writes
    f.env.CreateMacro=function(name,icon,body)
        table.insert(personal,{name,icon,body})
        f.slots[f.slot("3")]={"item",12}
        return 124
    end
    assert(B.Preview().macro.create and not B.Confirm(true) and f.writes==before and not B.Layout().undo)
    assert(f.action("3")==12 and not f.action("F") and not f.action("G"))
    f.verify()
end

local function movementPreview(client)
    local f,w,click=model(client,"enUS")
    local B, key = f.B, w.tartarus.keys["7"]
    local visible = f.buttons["7"]
    local marker
    for _, widget in ipairs(f.widgets) do
        if widget.parent == f.env.UIParent and widget ~= w and widget.kind == "Frame" then marker=widget end
    end
    assert(marker and not marker.shown)
    f.class, f.spec, f.level = "ROGUE", client=="Forever" and 3 or 261, client=="Forever" and 16 or 80
    f.env.GetTalentTabInfo=nil
    f.ability(2983,"Sprint",client=="Forever" and 1 or nil)
    f.ability(5277,"Evasion")
    click(w.tartarus.options.role)
    click(w.tartarus.options.role)
    assert(f.T.Role()=="other" and f.project.TartarusOpen())
    local hud, wait
    if client=="Forever" then
        local project
        hud,project,wait=assert(loadfile("tests/test_forever_visibility.lua"))("fixture")
        project.TartarusOpen=f.project.TartarusOpen
        function visible:GetEffectiveAlpha() return (self.alpha or 1)*hud.MultiBarBottomRight.alpha end
    end
    key.scripts.OnEnter(key)
    assert(marker.shown and w.info.label:find("Movement") and w.info.label:find("Empty"))
    click(key)
    key.scripts.OnLeave(key)
    local link=assert(B.Layout().links["7"])
    assert(not marker.shown and link.slot==visible.action)
    if wait then wait(2.95) wait(.13) wait(.1) end
    local function sprint()
        click(w.preview)
        local p=B.preview
        assert(#p.changes==1 and p.changes[1].key=="7" and p.changes[1].after.id==2983)
        assert(#p.issues==0 and key.label=="7" and w.rows[1].label:find("Sprint"))
        assert(f.writes==0 and not next(B.state.managed) and B.Layout().links["7"]==link)
    end
    sprint()
    sprint()
    local function reject(reason,text)
        click(w.preview)
        local p=B.preview
        assert(#p.changes==0 and #p.issues==1 and p.issues[1].reason==reason,reason)
        assert(w.rows[1].label:find(text,1,true) and key.label=="7 !")
        key.scripts.OnEnter(key)
        assert(not marker.shown and w.info.label:find(text,1,true))
        key.scripts.OnLeave(key)
        assert(f.writes==0 and B.Layout().links["7"]==link and not next(B.state.managed))
    end
    visible.alpha=0
    reject("faded","Bar faded out")
    visible.alpha,visible.hidden=1,true
    reject("hidden","Slot is not visible")
    visible.hidden,visible.override=false,12
    reject("mismatch","Key and slot do not match")
    visible.override=nil
    f.effective["7"]="CLICK Other:LeftButton"
    reject("redirected","Key is redirected")
    f.effective["7"]=nil
    visible.action=link.slot+1
    reject("changedSlot","Slot changed")
    visible.action=link.slot
    sprint()
    f.book[1].isPassive=true
    click(w.preview)
    assert(f.item(B.preview,"7").reason=="missing" and key.label=="7" and #B.preview.changes==0)
    w:Hide()
    assert(not f.project.TartarusOpen())
    if wait then
        wait(4)
        assert(hud.MultiBarBottomRight.alpha==0,"normal idle fade after closing Tartarus")
        w:Show()
        wait(.05)
        assert(hud.MultiBarBottomRight.alpha>0,"opening the assistant wakes its own idle fade")
    end
    assert(f.writes==0)
    f.verify()
end

local function launcherHints(client)
    local f,w,click=model(client,"enUS")
    local B=f.B
    f.class,f.spec,f.level,f.role=client=="Retail" and "MONK" or "WARRIOR",client=="Retail" and 268 or 3,client=="Retail" and 80 or 60,"TANK"
    local account, saved=macros(f)
    local key="NRFRot1"
    f.addon.char.presetKeys={damage=key}
    local record={preset="damage",key=key,body="/click test"}
    f.addon.db.rotationStore={[f.class]={specs={[f.spec]={record}}}}
    click(w.tartarus.keys.F)
    if client=="Retail" then
        f.ability(119381,"Leg Sweep")
        f.ability(100780,"Tiger Palm")
        f.ability(116670,"Vivify")
        for _,k in ipairs({"SHIFT-6","1","3"}) do click(w.tartarus.keys[k]) end
    end
    -- Whatever state the launcher is in: the plain plan leaves F alone (own preview, tests/test_dps_placement.lua).
    local function preview()
        click(w.preview)
        local p=B.preview
        assert(f.item(p,"F").reason=="missing" and not f.item(p,"F").after)
        if client=="Retail" then
            local stun=f.item(p,"SHIFT-6").after
            assert(stun.id==119381 and stun.category=="stun" and stun.area)
            assert(f.item(p,"1").after.id==100780 and f.item(p,"3").after.id==116670)
            assert(w.rows[1].label:find("Vivify") and w.rows[2].label:find("Leg Sweep  ·  Area")
                and w.rows[3].label:find("Tiger Palm"))
            assert(#p.changes==3)
        end
        assert(f.writes==0 and f.created==0 and not next(B.state.managed))
    end
    local original=table.remove(saved)
    preview()
    account[1][1]=key
    preview()
    account[1][1]="Other"
    local getCounts=f.env.GetNumMacros
    f.env.GetNumMacros=function() error("unavailable") end
    preview()
    f.env.GetNumMacros=getCounts
    saved[1]=original
    original[3]="/edited"
    preview()
    original[3]=nil
    preview()
    original[3]="/click test"
    saved[2]={nil,1,"/test"}
    preview()
    saved[2]={key,1,"/duplicate"}
    preview()
    saved[2]=nil
    record.presetCustom=true
    preview()
    record.presetCustom=nil
    preview()
    assert(#saved==1 and saved[1]==original and original[3]=="/click test")
    f.verify()
end

local function controlFallback(client)
    local f,w,click=model(client,"enUS")
    local B=f.B
    local forever=client=="Forever"
    f.class,f.spec,f.level="ROGUE",forever and 3 or 261,forever and 16 or 80
    f.ability(1766,"Kick",forever and 1 or nil)
    f.ability(1776,"Gouge",forever and 1 or nil)
    f.ability(5277,"Evasion")
    f.ability(2983,"Sprint",forever and 1 or nil)
    local stun=f.ability(408,"Kidney Shot",forever and 1 or nil)
    stun.itemType=2
    for _,key in ipairs({"6","SHIFT-6","3","7","1"}) do click(w.tartarus.keys[key]) end
    click(w.preview)
    local p=B.preview
    assert(#p.changes==4 and not next(B.state.managed) and f.writes==0)
    assert(f.item(p,"SHIFT-6").after.category=="control" and f.item(p,"SHIFT-6").after.id==1776)
    assert(f.item(p,"6").after.id==1766 and f.item(p,"7").after.id==2983 and f.item(p,"3").after.id==5277)
    assert(w.rows[3].label:find("Control (fallback)",1,true) and w.rows[3].label:find("Gouge"))
    local key=w.tartarus.keys["SHIFT-6"]
    key.scripts.OnEnter(key)
    assert(w.info.label:find("Control (fallback)",1,true))
    key.scripts.OnLeave(key)
    assert(click(w.confirm) and f.writes==4 and not B.state.auto)
    stun.itemType,stun.isPassive=1,true
    f.idempotent()
    stun.isPassive,stun.isOffSpec=false,true
    f.idempotent()
    stun.isOffSpec=false
    f.level=forever and 30 or 80
    f.event("LEARNED_SPELL_IN_TAB") f.flush()
    assert(f.writes==4 and f.action("SHIFT-6")==1776)
    local slot=f.slot("SHIFT-6")
    for _=1,2 do
        click(w.preview)
        local c=B.preview.changes[1]
        assert(#B.preview.changes==1 and c.slot==slot and c.key=="SHIFT-6" and c.before.id==1776)
        assert(c.after.category=="stun" and c.after.id==408 and f.writes==4)
        assert(w.rows[1].label:find("Stun") and w.rows[1].label:find("Gouge  →  Kidney Shot"))
    end
    assert(click(w.confirm) and f.action("6")==1766 and f.action("SHIFT-6")==408 and f.writes==5)
    f.idempotent()
    assert(B.Undo() and f.action("SHIFT-6")==1776 and f.writes==6 and f.action("6")==1766)
    assert(B.SetAutomatic(true)==forever)
    f.combat=true
    f.event("SPELLS_CHANGED") f.flush()
    assert(f.writes==6 and f.action("SHIFT-6")==1776)
    f.combat=false
    f.event("PLAYER_REGEN_ENABLED") f.flush()
    if not forever then assert(f.writes==6 and B.Preview() and B.Confirm()) end
    assert(f.writes==7 and f.action("SHIFT-6")==408 and f.action("6")==1766)
    assert(B.Undo() and f.action("SHIFT-6")==1776 and B.SetAutomatic(true)==forever)
    f.slots[slot]={"macro",1}
    f.event("ACTIONBAR_SLOT_CHANGED",slot)
    f.event("PLAYER_TALENT_UPDATE") f.flush()
    assert(B.state.protected[slot] and f.item(B.Preview(),"SHIFT-6").reason=="protected")
    assert(f.writes==8 and f.action("SHIFT-6")==1 and f.action("6")==1766 and not f.action("1"))
    f.verify()
end

local function conditionalAbilities(client)
    local f,w,click=model(client,"deDE")
    local B=f.B
    f.class,f.spec="ROGUE",client=="Retail" and 260 or 3
    f.level=client=="Retail" and 80 or 26
    f.ability(1776,"Solarplexus",client=="Forever" and 1 or nil)
    click(w.tartarus.keys["SHIFT-6"])
    click(w.preview)
    assert(w.rows[1].label:find("Kontrolle (Ersatz)",1,true) and w.rows[1].label:find("Solarplexus"))
    f.ability(1833,"Fieser Trick")
    assert(not B.Confirm() and f.writes==0)
    click(w.preview)
    assert(w.rows[1].label:find("Aus Verstohlenheit") and w.rows[1].label:find("Fieser Trick"))
    assert(B.Confirm() and f.action("SHIFT-6")==1833)
    f.level=client=="Retail" and 80 or 30
    f.ability(408,"Nierenhieb",client=="Forever" and 1 or nil)
    local c=B.Preview().changes[1]
    assert(c.key=="SHIFT-6" and c.after.id==408 and not c.after.stealth and f.writes==1)
    click(w.tartarus.keys["SHIFT-6"],"RightButton")
    assert(not B.Confirm() and f.item(B.Preview(),"SHIFT-6").reason=="protected" and f.writes==1)
    f.verify()

    local g=setup(client)
    if client=="Retail" then
        g.class,g.spec="PRIEST",257
        g.ability(88625,"Holy Word: Chastise")
        g.ability(200199,"Censure").isPassive=true
        g.bind("SHIFT-6","6")
        assert(g.B.Preview().changes[1].after.category=="control")
        g.env.C_SpellBook.IsSpellKnown=function(id) return id==200199 end
        assert(not g.B.Confirm() and g.writes==0)
        local p=g.B.Preview()
        assert(#p.changes==1 and p.changes[1].after.category=="stun" and p.changes[1].after.id==88625)
        g.env.C_SpellBook.IsSpellKnown=function() error("unknown") end
        assert(g.B.Preview().changes[1].after.category=="control")
    else
        g.class,g.spec="HUNTER",1
        g.ability(1317257,"Strider Kick")
        g.ability(781,"Disengage")
        g.bind()
        assert(#g.B.Preview().issues==0 and #g.B.preview.changes==0)
        g.bind("6","SHIFT-6")
        assert(#g.B.Preview().issues==2 and #g.B.preview.changes==0)
        g.ability(1499,"Freezing Trap")
        assert(g.B.Preview().changes[1].after.category=="control" and g.B.Confirm())
        g.ability(19577,"Intimidation")
        local p=g.B.Preview()
        assert(#p.changes==1 and p.changes[1].key=="SHIFT-6" and p.changes[1].after.id==19577)
        assert(g.item(p,"6").reason=="missing" and not g.action("6"))
    end
    g.verify()
end

local function learnedIDs(client)
    local f=setup(client)
    local B=f.B
    f.class,f.spec="ROGUE",client=="Retail" and 260 or 3
    f.bind("7","3","SHIFT-3","1","2","SHIFT-6")
    if client=="Forever" then
        f.level=34
        f.ability(8696,"Sprinten").actionID=2983
        f.ability(2983,"Sprinten",1)
        local later=f.ability(11305,"Sprinten",3)
        later.itemType=2
        f.ability(9999999,"Sprinten",9)
        f.ability(5277,"Entrinnen")
        assert(#B.Preview().changes==2 and B.Confirm() and f.action("7")==8696 and f.action("3")==5277)
        assert(B.SetAutomatic(true))
        local g=setup(client,B.state)
        g.level,g.class,g.spec=58,"ROGUE",3
        g.slots=f.slots
        g.ability(11305,"Sprinten").actionID=8696
        g.ability(5277,"Entrinnen")
        assert(not g.B.Preview() and g.writes==0)
        g.event("PLAYER_ENTERING_WORLD") g.flush()
        assert(g.writes==1 and g.action("7")==11305 and g.action("3")==5277)
        g.idempotent()
        assert(g.B.Undo() and g.action("7")==8696 and g.action("3")==5277)
        g.verify()
        local h=setup(client)
        h.class,h.spec="PRIEST",1
        h.names[402174]="Penance"
        h.ability(1316993,"Penance",4)
        h.bind("1")
        assert(#h.B.Preview().changes==0,"triggered spell with same name and rank")
        h.ability(1240720,"Penance",2)
        assert(h.B.Preview().changes[1].after.id==1240720)
        h.verify()
    else
        f.ability(36554,"Shadowstep")
        f.ability(2983,"Sprint")
        f.ability(185311,"Crimson Vial")
        f.ability(5277,"Evasion")
        f.ability(1856,"Vanish")
        f.ability(1752,"Sinister Strike")
        f.ability(408,"Kidney Shot")
        f.ability(1776,"Gouge")
        local p=B.Preview()
        assert(f.item(p,"3").after.id==185311 and f.item(p,"SHIFT-3").after.id==5277)
        assert(f.item(p,"7").after.id==2983 and f.item(p,"SHIFT-6").after.id==408)
        assert(B.Confirm() and f.action("1")==1752)
        f.ability(193315,"Sinister Strike")
        f.idempotent()
        assert(f.action("1")==1752 and not f.action("2"))
        local h=setup(client)
        h.class,h.spec="PALADIN",66
        h.bind("3","Q")
        h.ability(389539,"Sentinel")
        assert(h.B.Preview().changes[1].key=="Q")
        local slot=h.slot("3")
        h.slots[slot]={"spell",389539}
        h.B.state.managed[slot]={kind="spell",key="3",id=389539,name="Sentinel",category="def"}
        assert(#h.B.Preview().changes==0 and h.writes==0)
        h.verify()
    end
    f.verify()
end

local function localizedRanks(client)
    if client~="Forever" then return end
    local f=setup(client)
    f.class,f.spec,f.level="PRIEST",1,20
    f.bind("SHIFT-6","1","2")
    f.ability(598,"Châtiment",3)
    f.ability(1277331,"Châtiment",1)
    local p=f.B.Preview()
    assert(#p.changes==2 and f.item(p,"SHIFT-6").after.id==1277331 and f.item(p,"1").after.id==598)
    assert(f.B.Confirm())
    f.idempotent()
    f.verify()

    local g=setup(client)
    g.class,g.spec,g.level="PRIEST",1,1
    g.bind("1","2")
    g.ability(585,"Heilige Pein",1)
    assert(g.B.Preview() and g.B.Confirm() and g.action("1")==585)
    g.level=10
    g.ability(591,"Göttliche Pein")
    g.ability(8092,"Gedankenschlag",1)
    g.ability(598,"Göttliche Pein",3).itemType=2
    assert(g.B.Preview() and g.B.Confirm() and g.action("1")==591 and g.action("2")==8092)
    g.idempotent()
    assert(g.B.Undo() and g.action("1")==585)
    g.T.Calibrate("1",true)
    local nextPlan=g.B.Preview()
    assert(#nextPlan.changes==1 and nextPlan.changes[1].after.id==8092)
    assert(g.item(nextPlan,"1").reason=="protected" and g.action("1")==585)
    g.verify()
end

local function scarceKeys(client)
    local f=setup(client)
    local B=f.B
    local retail=client=="Retail"
    f.class,f.spec,f.level="ROGUE",retail and 259 or 1,retail and 80 or 60
    local builder=retail and 1329 or 399956
    local finisher=retail and 32645 or 2098
    f.ability(1752,"Sinister Strike")
    f.ability(builder,"Mutilate")
    f.ability(finisher,retail and "Envenom" or "Eviscerate")
    f.bind("1","2")
    local p=B.Preview()
    assert(f.item(p,"1").after.id==builder and f.item(p,"2").after.id==finisher)
    f.book[2].isOffSpec=true
    assert(not B.Confirm() and f.writes==0)
    assert(B.Preview() and B.Confirm() and f.action("1")==1752 and f.action("2")==finisher)
    f.book[2].isOffSpec=false
    f.idempotent()
    assert(f.action("1")==1752 and f.action("2")==finisher)
    f.verify()
end

for _, client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    scarceKeys(client)
    localizedRanks(client)
    learnedIDs(client)
    conditionalAbilities(client)
    controlFallback(client)
    launcherHints(client)
    movementPreview(client)
    generatedRotations(client)
    replacements(client)
    interruptedWrites(client)
    ui(client)
    maintenance(client)
    deny(client)
    healing(client)
    calibration(client)
    roles(client)
    rotations(client)
end
print("Tartarus: Retail and Forever pass")
