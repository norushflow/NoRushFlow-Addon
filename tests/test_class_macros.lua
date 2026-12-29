local model, _, _, _, click, entry, assistant, clone = assert(loadfile("tests/test_macro_tools.lua"))("fixture")
local _, _, _, bindings = assert(loadfile("tests/test_tartarus.lua"))("fixture")

local function spell(id, name, rank)
    return {spellID=id, itemType=1, name=name, subName=rank and ("Rank "..rank)}
end

local function setup(client, saved, locale, trace)
    local retail = client=="Retail"
    local f=model(retail and 120107 or 16001,locale,nil,trace,saved and clone(saved.N.char))
    f.env.MacroFrame:Hide()
    f.class,f.spec=retail and "MONK" or "MAGE",retail and 268 or 1
    f.first=retail and spell(116844,"Ring of Peace") or spell(1459,"Arcane Intellect",1)
    f.second=retail and spell(115078,"Paralysis") or spell(475,"Remove Lesser Curse")
    f.nextSpec=retail and 269 or 2
    if saved then
        f.list,f.bar=clone(saved.list),clone(saved.bar)
        f.class,f.spec=saved.class,saved.spec
        for _,item in ipairs(f.list) do f.disk[item]=true end
        if saved.late then saved.late(f) end -- What the client cannot tell yet while the character logs in.
    end
    f.clone=clone
    local B=assistant(f)
    bindings(f)
    if saved then f.spells=clone(saved.spells) end
    function f.enable()
        B.Enable(true)
        B.Tartarus.Select(true)
    end
    function f.extra(key)
        B.Tartarus.Calibrate(key)
        assert(B.Tartarus.Resolve(key)==f.slot(key))
        for _=1,4 do B.Tartarus.Cycle(key) end
        assert(B.Tartarus.Purpose(key)=="extra")
    end
    function f.transmit()
        f.event("SPELLS_CHANGED")
        f.event("LEARNED_SPELL_IN_TAB")
        f.event("PLAYER_LEVEL_UP",f.level)
    end
    function f.grant()
        local plan=assert(B.Preview())
        assert(B.Confirm())
        -- Retail is manual: the opt-in is refused (Retail BarAssistant.lua, SetAutomatic).
        assert(B.SetAutomatic(true)==not retail and B.SetClassAutomatic(true)==not retail)
        return plan
    end
    -- What the automatic does on Forever takes one explicit confirmation each on Retail.
    function f.settle(...)
        local before=f.writes
        f.flush()
        if not retail then return end
        assert(f.writes==before and not B.state.auto and not B.state.classAuto)
        if #assert(B.Preview()).changes>0 then assert(B.Confirm()) end
        for _,index in ipairs({...}) do assert(B.ConfirmClass(B.ClassProposal(index))) end
    end
    return f,B
end

if ...=="fixture" then return setup, spell end

local function manual(client)
    local f,B=setup(client)
    local a,b=f.slot("SHIFT-1"),f.slot("SHIFT-2")
    f.spells={f.first,f.second}
    assert(not B.state.auto and not B.state.classAuto and not next(B.ClassChoices()))
    f.enable()
    local T=B.Tartarus
    T.Calibrate("6")
    T.Calibrate("SHIFT-6")
    T.Calibrate("SHIFT-2")
    assert(B.ClassProposal(1).reason=="classSpace" and not B.SetClassAutomatic(true))
    f.bar[f.slot("6")]={kind="spell",id=client=="Retail" and 116705 or 2139}
    f.bar[f.slot("SHIFT-6")]={kind="spell",id=client=="Retail" and 119381 or 118}
    T.Calibrate("SHIFT-2")
    f.extra("SHIFT-1")
    f.extra("SHIFT-2")
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    click(B.window.classMacros)
    local p=B.window.suggestions
    click(p.choices[1])
    local expected=client=="Retail" and "[@cursor] Ring of Peace" or "[@mouseover,help,nodead][@target,help,nodead][@player] Arcane Intellect"
    assert(p.body.label=="#showtooltip\n/cast "..expected and p.status.label:find("Shift+1",1,true))
    click(p.slot)
    assert(p.status.label:find("Shift+2",1,true))
    assert(not B.state.classMacros and not f.bar[a] and not f.bar[b] and f.writes==0)
    f.check(0,0)
    local before=B.ClassProposal(1,b)
    click(p.create)
    assert(p.status.label==B.ClassNotice("classReady") and f.bar[b].id==121 and not f.bar[a])
    assert(not B.ConfirmClass(before) and not B.ClassProposal(1,a).entry)
    click(p.create)
    assert(#B.Preview().changes==0 and #B.Preview().changes==0)
    assert(f.bar[f.slot("6")].id==(client=="Retail" and 116705 or 2139))
    assert(f.bar[f.slot("SHIFT-6")].id==(client=="Retail" and 119381 or 118))
    assert(B.Confirm() and f.writes==1 and not B.state.auto and not B.state.classAuto)
    f.check(0,1)
    local g,C=setup(client,f)
    assert(C.state.managed[b].id==121 and not C.state.protected[b])
    assert(C.Undo() and #g.list==1 and not g.bar[b] and g.bar[g.slot("SHIFT-6")])
    local reuse=assert(C.ClassProposal(1,b))
    assert(reuse.id==121 and C.ConfirmClass(reuse) and g.bar[b].id==121)
    assert(C.ConfirmClass(C.ClassProposal(2,a)))
    assert(#g.list==2 and #C.Preview().changes==0)
    assert(g.bar[a].id==C.MacroLookup(g.bar[a].name) and g.bar[b].id==C.MacroLookup(g.bar[b].name))
    assert(C.Undo() and not g.bar[a] and g.bar[b] and #g.list==2)
    g.check(0,1)
end

local function automatic(client)
    local f,B=setup(client)
    local a,b=f.slot("SHIFT-1"),f.slot("SHIFT-2")
    f.enable()
    f.extra("SHIFT-1")
    f.extra("SHIFT-2")
    assert(B.Preview() and B.Confirm() and B.SetAutomatic(true))
    f.spells={f.first}
    f.transmit()
    f.flush()
    assert(f.writes==0 and not B.state.classAuto)
    f.check(0,0)
    f.combat=true
    assert(not B.SetClassAutomatic(true))
    f.combat=false
    assert(B.SetClassAutomatic(true))
    f.combat=true
    f.transmit()
    assert(#f.timers==1)
    f.flush()
    assert(not next(f.bar) and #f.list==0 and B.state.classAuto)
    f.combat=false
    f.cursor="item"
    f.event("PLAYER_REGEN_ENABLED")
    f.flush()
    assert(not next(f.bar) and f.cursor=="item")
    f.cursor=nil
    f.event("CURSOR_CHANGED")
    f.flush()
    assert(f.bar[a] and not f.bar[b] and f.writes==1 and #f.list==1)
    local original=f.list[1].body
    for step=1,4 do
        if client=="Forever" then
            f.spells[2]=spell(1460,"Arcane Intellect",2)
            assert(B.ClassChoices()[1].rank==1460)
        end
        f.spec=step%2==1 and f.nextSpec or (client=="Retail" and 268 or 1)
        f.event("PLAYER_SPECIALIZATION_CHANGED","player")
        f.event("PLAYER_TALENT_UPDATE")
        f.transmit()
        f.flush()
        assert(f.writes==1 and #f.list==1 and f.list[1].body==original and f.bar[a].id==121)
    end
    if client=="Retail" then
        f.spells={}
        f.event("TRAIT_CONFIG_UPDATED")
        f.flush()
        assert(not B.ClassChoices()[1] and f.writes==1 and f.bar[a])
    end
    local g,C=setup(client,f)
    g.spells={g.second}
    g.event("PLAYER_ENTERING_WORLD")
    g.event("TRAIT_CONFIG_UPDATED")
    g.flush()
    assert(C.state.classAuto and g.bar[a] and g.bar[b] and g.writes==1 and #g.list==2)
    assert(not C.state.protected[a] and C.state.managed[a].id==g.bar[a].id)
    assert(g.list[g.bar[a].id-120].body==original)
    g.check(0,1)
    assert(C.Undo() and g.bar[a] and not g.bar[b] and not C.state.classAuto and not C.state.auto)
    g.transmit()
    g.flush()
    assert(g.writes==2 and #g.list==2 and not g.bar[b])
end

local function automaticWindow(client)
    for _,reject in ipairs({true,false}) do
        local f,B=setup(client)
        f.enable()
        f.extra("SHIFT-1")
        f.spells={f.first}
        B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
        B.Open()
        assert(B.Preview() and B.Confirm() and B.SetAutomatic(true))
        click(B.window.classMacros)
        local p=B.window.suggestions
        local off=p.auto.label
        f.rejectPlace=reject
        click(p.auto)
        assert(B.state.classAuto and p.auto.label~=off and #f.list==0)
        f.flush()
        assert(B.state.classAuto==not reject and (p.auto.label==off)==reject)
        if reject then
            assert(p.status.label==B.ClassNotice("classUnplaced") and not next(f.bar))
        else
            assert(p.slot.label=="–" and f.bar[f.slot("SHIFT-1")].id==121)
            B.SetAutomatic(false)
            assert(p.auto.label==off)
        end
        f.check(0,1)
    end
end

local function interruptions(client)
    for _,mode in ipairs({"cancel","disable","edit","protect","rebind","hidden","leave","special","unconfirmed","talents"}) do
        local f,B=setup(client)
        f.enable()
        f.extra("SHIFT-1")
        local key="SHIFT-1"
        local slot=f.slot(key)
        f.grant()
        f.combat=true
        f.spells={f.first}
        f.transmit()
        f.flush()
        f.combat=false
        if mode=="cancel" then B.SetClassAutomatic(false)
        elseif mode=="disable" then B.Enable(false)
        elseif mode=="edit" then
            f.bar[slot]={kind="spell",id=777}
            f.event("ACTIONBAR_SLOT_CHANGED",slot)
            f.bar[slot]=nil
            assert(B.state.protected[slot])
        elseif mode=="protect" then f.T.Calibrate(key,true)
        elseif mode=="rebind" then f.effective[key]="OTHER"
        elseif mode=="hidden" then f.buttons[key].hidden=true
        elseif mode=="leave" then f.event("PLAYER_LEAVING_WORLD")
        elseif mode=="special" then f.env.C_ActionBar.HasVehicleActionBar=function() return true end
        elseif mode=="unconfirmed" then B.state.managed[slot]=nil
        elseif mode=="talents" then f.N.RotationStore.TalentChangePending=function() return true end end
        f.event("PLAYER_REGEN_ENABLED")
        f.flush()
        assert(f.writes==0 and not f.bar[slot],mode)
        f.check(0,0)
        if mode=="special" or mode=="talents" then
            f.env.C_ActionBar.HasVehicleActionBar=nil
            f.N.RotationStore.TalentChangePending=function() return false end
            f.event(mode=="special" and "UPDATE_VEHICLE_ACTIONBAR" or "TRAIT_CONFIG_UPDATED")
            f.flush()
            assert(f.bar[slot] and f.writes==1)
        end
    end
end

local function prepared(client)
    local f,B=setup(client)
    f.enable()
    f.extra("SHIFT-1")
    f.spells={f.first}
    local option=B.ClassProposal(1)
    assert(option and option.entry)
    return f,B,option,option.slot
end

-- The installed code reports every changed receipt with one reason ("edited"). What matters: nothing is written.
local function evidence(client)
    local f,B,first,slot=prepared(client)
    assert(B.ConfirmClass(first) and B.Undo() and #f.list==1)
    local g,C=setup(client,f,"enUS")
    C.Keypad=nil
    C.Open()
    click(C.window.classMacros)
    local panel=C.window.suggestions
    panel.create.SetEnabled=function(_,on) panel.enabled=on end
    local book=C.state.classMacros
    -- Unchanged macros keep the bare spell ID as their key, everything else adds the variant.
    local key=client=="Retail" and first.base or first.base..":"..first.kind
    local receipt=clone(book[key])
    local original=clone(g.list[1])
    local function blocked(reason, change)
        g.list={clone(original)}
        g.account[2]=nil
        book[key]=clone(receipt)
        change(g.list[1],book[key])
        local before,list=clone(g.N.char),clone(g.list)
        click(panel.choices[1])
        local preview=C.ClassProposal(1,slot)
        assert(preview.reason==reason and not preview.entry and not preview.id,tostring(preview.reason).." expected "..reason)
        assert(not panel.enabled and panel.status.label==C.ClassNotice(reason))
        assert(not C.ConfirmClass(preview))
        click(panel.create)
        assert(g.M.Equal(g.list,list) and g.M.Equal(g.N.char,before) and not next(g.bar) and g.writes==0)
        g.check(0,0)
    end
    local display=g.env.GetMacroInfo
    g.env.GetMacroInfo=function(id)
        local name,_,body=display(id)
        return name,4321,body
    end
    local reuse=assert(C.ClassProposal(1,slot))
    assert(reuse.id==121 and reuse.entry.icon==134400)
    g.disk={}
    -- Line endings the client adds itself are not an edit.
    for _,ending in ipairs({"\n","\r\n"}) do
        g.list[1].body=original.body:gsub("\n",ending)..ending
        assert(C.ClassProposal(1,slot).id==121)
    end
    g.list[1].body=original.body
    blocked("edited",function(m) m.body=m.body.."\n\n" end)
    blocked("edited",function(m) m.body=m.body.." " end)
    blocked("edited",function(m) m.body=m.body.."\n/stopcasting" end)
    blocked("edited",function(m) m.icon=4321 end)
    assert(not C.ConfirmClass(reuse))
    local noIndex={kind="macro",name=original.name,classSpell=first.base,key=first.key}
    assert(not C.VerifyClass(noIndex))
    blocked("edited",function(m) m.body,m.icon="/say edited",4321 end)
    blocked("edited",function(m,r) m.body=m.body.." old" r.entry.body=m.body end)
    blocked("edited",function(_,r) r.owner.guid="Other" end)
    blocked("edited",function(_,r) r.owner.client="Other" end)
    blocked("edited",function(_,r) r.entry.icon=nil end)
    blocked("edited",function(_,r) r.entry.extra=true end)
    blocked("edited",function(m) m.name=m.name:lower() end)
    blocked("edited",function() g.list={} end)
    blocked("edited",function(m) g.account[2]=m g.list={} end)
    blocked("duplicate",function(m) g.account[2]=clone(m) end)
    blocked("present",function() book[key]=nil end)
    book[key]=clone(receipt)
    assert(C.ConfirmClass(C.ClassProposal(1,slot)) and g.bar[slot].id==121 and C.Undo())
    g.bar[slot]={kind="macro",id=121,name=original.name}
    g.event("ACTIONBAR_SLOT_CHANGED",slot)
    g.flush()
    assert(C.state.protected[slot] and not C.ClassProposal(1,slot).entry and not C.Undo())
    assert(g.bar[slot].id==121 and g.writes==2 and #g.list==1)
    g.check(0,0)
end

local function release(client)
    local f,B,o,s=prepared(client)
    assert(B.ConfirmClass(o))
    f.bar[s]={kind="item",id=777}
    f.event("ACTIONBAR_SLOT_CHANGED",s)
    f.T.Calibrate("SHIFT-1",true)
    assert(B.state.protected[s] and f.bar[s].id==777)
    f.bar[s]=nil
    f.event("ACTIONBAR_SLOT_CHANGED",s)
    assert(not B.ClassProposal(1).entry and not B.Undo())
    f.T.Calibrate("SHIFT-1",true)
    local fresh=B.ClassProposal(1)
    assert(not B.state.protected[s] and fresh.id==121 and not B.state.auto)
    assert(B.ConfirmClass(fresh) and f.writes==2 and f.bar[s].id==121)
    f.check(0,1)
end

local function guards(client)
    for _,header in ipairs({"","#showtooltip Other\r\n","#showtooltip\n/say Personal\n"}) do
        local f,B,o=prepared(client)
        local line=o.body:match("\n(.+)")
        f.list={entry("Old",header..line:gsub("/cast "," /CAST  ").." \r\n/say custom")}
        assert(B.ClassProposal(1).reason=="present")
        f.grant()
        f.flush()
        assert(f.writes==0 and #f.list==1)
        f.check(0,0)
    end
    for reason,mutate in pairs({
        identity=function(f) f.guid="Other" end,
        spec=function(f) f.spec=f.nextSpec end,
        unknown=function(f) f.unknown=f.first.spellID end,
        replacement=function(f) f.override=777 end,
        offspec=function(f) f.spells[1].isOffSpec=true end,
        passive=function(f) f.passive=true end,
        secret=function(f) f.env.issecretvalue=function(x) return x==f.first.name end end,
        binding=function(f) f.commands["SHIFT-1"]="ACTIONBUTTON1" end,
        macro=function(f) f.list[1]=entry("Different") end,
        draft=function(f) f.env.MacroFrame:Show() f.env.MacroFrame.textChanged=true end,
        role=function(f) f.T.Cycle("SHIFT-1") end,
        protected=function(f) f.T.Calibrate("SHIFT-1",true) end,
        combat=function(f) f.combat=true end,
        cursor=function(f) f.cursor="item" end,
        blocked=function(f) f.env.C_ActionBar.HasOverrideActionBar=function() return true end end,
        occupied=function(f,s) f.bar[s]={kind="item",id=45} end,
        unsafe=function(f) f.first.name="Spell\n/run bad" end,
        stale=function(f) f.B.Enable(false) end,
    }) do
        local f,B,o,s=prepared(client)
        mutate(f,s)
        assert(not B.ConfirmClass(o) and f.writes==0,reason)
        f.check(0,0)
    end
    for reason,mutate in pairs({
        classPlace=function(f) f.env.PickupMacro=nil end,
        classCreate=function(f) f.env.CreateMacro=nil end,
        capture=function(f) f.env.C_Macro.GetSelectedMacroIcon=nil end,
        api=function(f) f.env.GetMacroInfo=nil end,
        full=function(f) for i=1,30 do f.list[i]=entry("Other"..i) end end,
        duplicate=function(f) f.list={entry("Twin"),entry("twin")} end,
        present=function(f,o) f.list={entry("Personal",o.body.."\n")} end,
        -- Account tab: the draft there cannot be checked.
        editor=function(f) f.tab=1 f.env.MacroFrame:Show() f.env.MacroFrame.textChanged=true end,
    }) do
        local f,B,o=prepared(client)
        mutate(f,o)
        local preview=B.ClassProposal(1)
        assert(preview.reason==reason and not preview.entry and preview.body==o.body,reason)
        assert(not B.ConfirmClass(preview) and f.writes==0)
        f.check(0,0)
    end
    -- A closed window that still carries the mark holds no draft (live finding 22.12.2026).
    local f,B=prepared(client)
    f.env.MacroFrame.textChanged=true
    f.env.MacroFrame:Hide()
    assert(B.ClassProposal(1).entry)
    for _,mode in ipairs({"text","icon","name","account","duplicate","deleted","manual","shift","protected"}) do
        local f,B,o,s=prepared(client)
        assert(B.ConfirmClass(o))
        if mode=="text" then f.list[1].body=o.body.."\n/say player"
        elseif mode=="icon" then f.list[1].icon=1
        elseif mode=="name" then f.list[1].name="Edited"
        elseif mode=="account" then f.account[2]=entry(o.entry.name)
        elseif mode=="duplicate" then f.list[2]=clone(f.list[1])
        elseif mode=="deleted" then f.list[1]=nil f.bar[s]=nil
        elseif mode=="manual" then f.bar[s]={kind="spell",id=91}
        elseif mode=="shift" then f.bar[s]={kind="macro",id=1}
        else f.T.Calibrate("SHIFT-1",true) end
        local old=clone(f.bar)
        f.event("UPDATE_MACROS")
        f.event("ACTIONBAR_SLOT_CHANGED",s)
        f.flush()
        assert(B.state.protected[s] and not B.Undo() and f.M.Equal(old,f.bar) and f.writes==1,mode)
        f.extra("SHIFT-2")
        assert(not B.ClassProposal(1).entry and not B.ConfirmClass(B.ClassProposal(1)),mode)
        f.check(0,1)
    end
end

local function refusals(client)
    if client=="Forever" then for _,mode in ipairs({"cancel","cancelPickup","respec","unlearn","full","noPlacement","slow","reject","sameBody"}) do
        local f,B=setup(client)
        f.enable()
        f.extra("SHIFT-1")
        f.grant()
        f.spells={f.first}
        if mode=="cancel" then f.afterCreate=function() B.SetClassAutomatic(false) end
        elseif mode=="cancelPickup" then f.afterPickup=function() B.SetAutomatic(false) end
        elseif mode=="respec" then f.afterPickup=function() f.spec=f.nextSpec end
        elseif mode=="unlearn" then f.afterPickup=function() f.spells={} end
        elseif mode=="full" then for i=1,30 do f.list[i]=entry("Full"..i) end
        elseif mode=="noPlacement" then f.env.PlaceAction=nil
        elseif mode=="slow" then f.beforeCreate=function() error("denied") end
        elseif mode=="reject" then f.rejectPlace=true
        else f.list[1]=entry("Existing",B.ClassChoices()[1].body) end
        f.transmit()
        f.flush()
        f.transmit()
        f.flush()
        assert(not next(f.bar) and f.writes==0 and not f.cursor,mode)
        f.check(0,(mode=="full" or mode=="noPlacement" or mode=="sameBody") and 0 or 1)
        assert(mode=="sameBody" or not B.state.classAuto,mode)
    end end
    for _,mode in ipairs({"create","late","denied","pickup","stolen","rebound","changed","combat","after","spec",
        "pickupFalse","pickedFalse","placeFalse","placedFalse"}) do
        local f,B,o,s=prepared(client)
        if mode=="create" then f.beforeCreate=function() error("protected") end
        elseif mode=="late" then f.afterCreate=function() error("late rejection") end
        elseif mode=="denied" then f.rejectPlace=true
        elseif mode=="pickup" then f.afterPickup=function() error("protected") end
        elseif mode=="pickupFalse" or mode=="pickedFalse" then
            local pickup=f.env.PickupMacro
            f.env.PickupMacro=function(id)
                if mode=="pickedFalse" then pickup(id) end
                return false
            end
        elseif mode=="placeFalse" or mode=="placedFalse" then
            local place=f.env.PlaceAction
            f.env.PlaceAction=function(slot)
                if mode=="placedFalse" then place(slot) end
                return false
            end
        elseif mode=="stolen" then f.afterPickup=function() f.bar[s]={kind="item",id=91} end
        elseif mode=="rebound" then f.afterPickup=function() f.effective["SHIFT-1"]="OTHER" end
        elseif mode=="changed" then f.afterCreate=function() f.list[1].body="/say edited" end
        elseif mode=="combat" then f.afterCreate=function() f.combat=true end
        elseif mode=="spec" then f.afterCreate=function() f.spec=f.nextSpec end
        else f.afterPlace=function() error("late rejection") end end
        local placed,why=B.ConfirmClass(o)
        assert(not placed and why and not B.state.auto,mode)
        assert(#f.list==(mode=="create" and 0 or 1) and not f.cursor,mode)
        if mode=="after" or mode=="placedFalse" then
            assert(f.writes==1 and f.bar[s].id==121 and B.Undo() and not f.bar[s] and #f.list==1)
        else
            assert(f.writes==0 and not B.Layout().undo,mode)
            if mode=="stolen" then assert(f.bar[s].id==91) else assert(not f.bar[s]) end
        end
        assert(not B.ConfirmClass(o))
        f.check(0,1)
        if mode=="denied" or mode=="pickup" or mode:find("False") and mode~="placedFalse" then
            assert(why=="classUnplaced")
            local g,C=setup(client,f)
            local reused=C.ClassProposal(1)
            assert(reused.id==121 and C.ConfirmClass(reused) and g.bar[s].id==121)
            g.check(0,0)
        end
    end
end

local function indices(client)
    local f,B,o,s=prepared(client)
    local read=f.env.GetActionInfo
    f.env.GetActionInfo=function(slot)
        if slot==s and f.bar[slot] then return "macro",f.first.spellID,"spell" end
        return read(slot)
    end
    assert(B.ConfirmClass(o) and B.Read(s).id==121)
    assert(B.Undo() and not f.bar[s] and #f.list==1)
    f.check(0,1)
end

local function launchers(client)
    for _,order in ipairs({"rotation","bars"}) do
        local f,B=setup(client)
        f.enable()
        f.extra("SHIFT-1")
        f.T.Calibrate("F")
        local key="NRFRot1"
        local preset={key=key,label="Test",body="/click TestRotation",preset="damage",steps={{name=f.first.name}}}
        f.list={entry(key,preset.body)}
        f.N.char.presetKeys={damage=key}
        f.N.db.rotationStore={[f.class]={specs={[f.spec]={preset}}}}
        f.grant()
        -- F is only filled through the separate rotation preview now. A launcher placed by an earlier version
        -- stays managed with its preset.
        local pos=f.slot("F")
        f.bar[pos]={kind="macro",id=121,name=key}
        B.state.managed[pos]={kind="macro",id=121,name=key,key="F",preset="damage",category="rotation"}
        assert(#B.Preview().changes==0 and B.state.managed[pos] and f.writes==0)
        local function sync()
            local launcher=assert(f.list[f.bar[pos].id-120])
            launcher.body=launcher.body.."\n/cast Test"
            f.event("UPDATE_MACROS")
            f.event("ACTIONBAR_SLOT_CHANGED",pos)
            f.event("ACTIONBAR_SLOT_CHANGED",0)
            preset.body=launcher.body
        end
        f.spells={f.first}
        if order=="rotation" then sync() end
        f.transmit()
        f.flush()
        if client=="Retail" and order=="rotation" then f.settle(1) end
        if order=="bars" then sync() end
        f.flush()
        if client=="Retail" and order=="bars" then f.settle(1) end
        assert(f.bar[pos].id==122 and B.state.managed[pos].id==122 and not B.state.protected[pos])
        assert(f.bar[f.slot("SHIFT-1")].id==121 and #B.Preview().changes==0 and f.writes==1)
        assert(B.Undo() and f.bar[pos].id==122 and not f.bar[f.slot("SHIFT-1")])
        assert(f.list[2].body==preset.body and #f.list==2)
        f.check(0,1)
    end
end

local function resort(client)
    local f,B=setup(client)
    local extra=f.slot("SHIFT-1")
    if client=="Forever" then
        f.class="DRUID"
        f.spells={spell(1126,"Mark of the Wild",1),spell(5185,"Healing Touch",1)}
    else
        f.class,f.spec="SHAMAN",264
        f.spells={spell(61295,"Riptide"),spell(8004,"Healing Surge")}
    end
    f.enable()
    f.extra("SHIFT-1")
    local first=next(B.ClassChoices())
    for i in pairs(B.ClassChoices()) do first=math.min(first,i) end
    -- Shaman lines 1 and 2 are retired. Riptide sorts behind the direct heal macro, which belongs to key 3.
    for i,o in pairs(B.ClassChoices()) do if o.base==61295 then first=i end end
    assert(B.ConfirmClass(B.ClassProposal(first)) and f.bar[extra].id==121)
    f.T.Calibrate("3")
    f.T.Cycle("macro")
    assert(B.Preview().macro.create and B.Confirm(true))
    assert(f.bar[extra].id==122 and B.state.managed[extra].id==122 and not B.state.protected[extra])
    assert(B.Undo() and #f.list==2 and f.bar[extra].id==122 and not f.bar[f.slot("3")])
    f.check(0,2)

    -- A new rotation launcher can also be sorted before an existing class macro.
    f,B=setup(client)
    f.class,f.spec=client=="Retail" and "HUNTER" or "ROGUE",client=="Retail" and 253 or 3
    f.spells={client=="Retail" and spell(19801,"Tranquilizing Shot") or spell(2094,"Blind")}
    f.enable()
    f.extra("SHIFT-1")
    assert(B.ConfirmClass(B.ClassProposal(1)))
    local g,C=setup(client,f)
    local id=g.env.CreateMacro("NRFRot1",134400,"/click Test",true)
    local moved=client=="Retail" and 122 or 121
    assert(id==(client=="Retail" and 121 or 122))
    assert(g.bar[extra].id==moved and C.state.managed[extra].id==moved and not C.state.protected[extra])
    assert(C.Undo() and not g.bar[extra] and #g.list==2)
    g.check(0,1)
end

-- The decision table of zentrale #10. test_class_decisions.lua checks the data itself, here the learned spells decide.
local function decisions()
    local rows={Retail={},Forever={}}
    for line in io.lines("tests/data/klassenmakros.tsv") do
        local client,id,kind,action,pattern=line:match("^(%a+)\t%u%-(%d+)%-(%u+)\t[^\t]*\t[^\t]*\t([^\t]*)\t(.*)$")
        if client and action~="Kein Einbau" then
            local add=action=="Ersetzen" and ({MO="[@target,harm,nodead]",FH="[@target,help,nodead]",TOT="[@target,help,dead]"})[kind] or ""
            id=tonumber(id)
            -- Buffs that allow the player end on the player (Spieltest 22.12.), in Retail every such friendly spell (zentrale #77).
            if kind=="FH" and (client=="Retail" and not ({[3411]=1,[6940]=1,[409311]=1})[id] or client=="Forever" and ({[1044]=1,[10060]=1,[29166]=1,[1126]=1,[1243]=1,[1459]=1,[19740]=1})[id]) then
                add=add.."[@player]"
            end
            rows[client][id]=rows[client][id] or {}
            table.insert(rows[client][id],{kind=kind,body="#showtooltip\n/cast "..pattern:gsub(" <S>$",add.." <S>")})
        end
    end
    -- zentrale #80: single buffs of Forever that came after the table.
    for _,id in ipairs({20217,19742,6346,976,14752,546,604,1008,5697,467}) do
        rows.Forever[id]={{kind="BF",body="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] <S>"}}
    end
    -- The same for Retail. The last two cannot hit the player.
    for _,id in ipairs({53563,156910,200025,204018,53480,1706,546,130,5697,116841,357170,360827,412710,474750,369459}) do
        local self=id~=474750 and id~=369459
        rows.Retail[id]={{kind=self and "BF" or "FH",body="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead]"..(self and "[@player]" or "").." <S>"}}
    end
    return rows
end

local function catalogue()
    local profiles=assert(loadfile("tests/test_tartarus_coverage.lua"))("profiles")
    local rows,total,offers=decisions(),0,0
    for _,p in ipairs(profiles) do if not ONLY or ONLY({p.client})[1] then
        local f,B=setup(p.client)
        f.class,f.spec=p.class,p.spec
        f.enable()
        local levels,byName={[1]=true},{}
        for _,s in ipairs(p.spells) do
            if rows[p.client][s.id] then byName[s.name]=s.id end
        end
        for _,s in ipairs(p.spells) do if byName[s.name] then levels[s.level]=true end end
        levels[p.client=="Forever" and 60 or 90]=true
        for lv in pairs(levels) do
            for _,talents in ipairs({true,false}) do
                f.spells,f.level={},lv
                local active={}
                for _,s in ipairs(p.spells) do
                    if s.level<=lv and (s.source~="T" or talents) then
                        f.spells[#f.spells+1]=spell(s.id,s.name,s.rank)
                        if byName[s.name] and (not active[s.name] or active[s.name].rank<s.rank) then active[s.name]=s end
                    end
                end
                function f.has(id) for _,s in ipairs(f.spells) do if s.spellID==id then return true end end end
                local expected={}
                for name,s in pairs(active) do
                    for _,row in ipairs(rows[p.client][byName[name]]) do
                        -- Torment is a taunt every demon hunter knows, the table only wants it for the tank.
                        -- Metamorphosis 191427 belongs to Havoc, the tank has its own spell of that name.
                        local id=byName[name]
                        local only=({[185245]=581,[191427]=577})[id]
                        local twin=({[5740]=1214467,[190356]=1248829,[2120]=1254851,[115450]=218164})[id]
                        if (not only or p.client~="Retail" or only==p.spec) and not (p.client=="Retail" and twin and f.has(twin)) then
                            expected[row.body:gsub("<S>",(name:gsub("%%","%%%%")))]=s.id
                        end
                    end
                end
                for _,choice in pairs(B.ClassChoices()) do
                    assert(expected[choice.body]==choice.rank,p.client.." "..p.class.." "..p.spec.." unexpected "..choice.body.." "..choice.rank)
                    expected[choice.body]=nil
                    offers=offers+1
                end
                assert(not next(expected),p.client.." "..p.class.." "..p.spec.." missing "..tostring(next(expected)))
                total=total+1
            end
        end
        f.check(0,0)
    end end
    assert(#profiles==67)
    print("class spellbooks",#profiles,"level/talent cases",total,"offers",offers)
end

local function localizedRanks()
    local f,B=setup("Forever",nil,"ptBR")
    f.enable()
    f.extra("SHIFT-1")
    f.grant()
    f.spells={spell(1459,"Inteligência Arcana",1)}
    assert(B.ClassProposal(1).reason=="classRank")
    f.transmit()
    f.flush()
    assert(not next(f.bar) and B.state.classAuto)
    f.spells[2]=spell(1460,"Intelecto Arcano",2)
    f.transmit()
    f.flush()
    assert(f.list[1].body=="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Intelecto Arcano")
    f.spells[3]=spell(1461,"Intelecto Arcano",3)
    f.transmit()
    f.flush()
    assert(f.writes==1)
    f.check(0,1)
end

catalogue()
if not ONLY or ONLY({"Forever"})[1] then localizedRanks() end

for _,client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    manual(client)
    if client=="Forever" then
        automatic(client)
        automaticWindow(client)
        interruptions(client)
    else
        local f,B=setup(client)
        f.enable()
        f.extra("SHIFT-1")
        f.grant()
        f.spells={f.first}
        f.transmit()
        f.flush()
        assert(f.writes==0 and not next(f.bar))
        f.check(0,0)
    end
    evidence(client)
    release(client)
    guards(client)
    refusals(client)
    indices(client)
    launchers(client)
    resort(client)
    print("class macros: "..client.." pass")
end
