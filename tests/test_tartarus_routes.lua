local model=assert(loadfile("tests/test_tartarus_clicks.lua"))("fixture")
local _,spell=assert(loadfile("tests/test_class_macros.lua"))("fixture")
local _,_,_,_,click,entry=assert(loadfile("tests/test_macro_tools.lua"))("fixture")

local function routed(client)
    local f,B,T=model(client,nil,"enUS")
    local N,E=f.N,f.env
    local name,button="NRFRot3","NRFSequenceNRFRot3"
    local body="/nq\n/click "..button
    local record={key=name,preset="damage",body=body,steps={{name="Tiger Palm",macro="/cast Tiger Palm"}}}
    local runner={rotationBody=body,usesBlocks=true,block="/cast Tiger Palm"}
    function runner:GetAttribute(attr) assert(attr=="block1") return self.block end
    local cmd="CLICK "..button..":LeftButton"
    local slot=f.link("F")
    local bar={kind="macro",id=123,name=name}
    local macro=entry(name,body)
    f.list={entry("Other"),entry("Before"),macro}
    N.char.presetKeys={damage=name}
    N.db.rotationStore={[f.class]={specs={[f.spec]={record}}}}
    f.bar[slot]=bar
    assert(E.GetBindingAction("F",false)=="MULTIACTIONBAR1BUTTON1")
    assert(E.GetBindingAction("G",true)=="MULTIACTIONBAR1BUTTON2")
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local w=B.window
    local p=w.tartarus
    -- row: Retail still locates the click row when only the preset of a routed F is missing (physicalAnchor).
    -- The route itself stays refused.
    local function expect(stage,valid,key,row_only)
        key=key or "F"
        row_only=row_only and client=="Retail"
        local link,rect,why,code=T.Find(key)
        local row,reason,failed,detail=T.ClickRow()
        assert(code==stage and (row_only or reason==why) and (link~=nil)==valid,tostring(code).."/"..tostring(stage))
        B.RefreshMenu()
        local b=p.keys[key]
        b.scripts.OnEnter(b)
        if valid then
            assert(rect and row.click3 and p.clicks.click3.allowed and not why)
            assert(p.lower.label=="" and not b.label:find("!"))
        elseif row_only then
            assert(not rect and row.click3 and p.clicks.click3.allowed and not reason and b.label:find("!"))
        else
            assert(not rect and not next(row) and not p.clicks.click3.allowed)
            assert(detail==stage and failed==key and p.lower.label:find(key.." ["..stage.."]",1,true))
        end
        if stage then assert(w.info.label:find("["..stage.."]",1,true)) end
        b.scripts.OnLeave(b)
        assert(f.writes==0 and not next(B.state.managed) and not B.Layout().undo)
        f.check(0,0)
    end
    expect(nil,true)
    f.effective.G=cmd
    expect("KEY",false,"G")
    f.effective.G=nil
    f.effective.F="CLICK Foreign:LeftButton"
    expect("ROUTE",false)
    f.effective.F=cmd
    expect("RUNNER",false)
    if client=="Forever" then return end
    E[button]=runner
    expect(nil,true)
    local other="NRFRot4"
    local second="/nq\n/click NRFSequenceNRFRot4"
    N.char.presetKeys.heal=other
    N.db.rotationStore.MONK.specs[268][2]={key=other,preset="heal",body=second,steps={{macro="/cast Vivify"}}}
    f.list[4]=entry(other,second)
    f.bar[f.slot("G")]={kind="macro",id=124,name=other}
    E.NRFSequenceNRFRot4={rotationBody=second,usesBlocks=true,GetAttribute=function() return "/cast Vivify" end}
    f.effective.G="CLICK NRFSequenceNRFRot4:LeftButton"
    expect(nil,true,"G")
    f.list[4].body=second.."\n/say extra"
    expect("TEXT",false,"G")
    f.effective.G,f.list[4],f.bar[f.slot("G")]=nil,nil,nil
    for _,text in ipairs({body.."\n",body:gsub("\n","\r\n"),body:gsub("\n","\r\n").."\r\n"}) do
        macro.body=text
        expect("EOL",true)
        -- The client's own line endings are not an edit.
        assert(B.Rotation() and B.VerifiedMacro({kind="macro",id=123,name=name,preset="damage"}))
        assert(#B.Preview().changes==0 and not B.Confirm() and not B.Undo() and f.bar[slot]==bar)
    end
    for _,text in ipairs({body.." ",body.."\n\n",body.."\n/say extra","/click "..button}) do
        macro.body=text
        expect("TEXT",false)
    end
    macro.body=body
    record.presetCustom=true expect("CUSTOM",false,nil,true) record.presetCustom=nil
    f.spec=269 expect("SPEC",false,nil,true) f.spec=268
    f.effective.F="CLICK NRFSequenceNRFRot4:LeftButton" expect("KEY",false) f.effective.F=cmd
    f.list[4]=entry(name,body) expect("DUP",false) f.list[4]=nil
    runner.usesBlocks=false expect("RUNNER",false) runner.usesBlocks=true
    runner.rotationBody="stale" expect("RUNNER",false) runner.rotationBody=body
    runner.block="/cast Other" expect("BLOCK",false) runner.block="/cast Tiger Palm"
    f.cells[1]._state_action=62 expect("STATE",false) f.cells[1]._state_action=nil
    bar.kind="spell" expect("TYPE",false) bar.kind="macro"
    bar.id=122 expect("INDEX",false) bar.id=123
    bar.sub="spell" expect(nil,true)
    -- A macro that shows a spell: the client reports the spell's ID. The label on the bar names the macro.
    bar.id=100780 expect(nil,true) bar.id,bar.sub=123,nil
    bar.id=122 bar.sub="other" expect("INDEX",false) bar.id,bar.sub=123,nil
    bar.name="Other" expect("LABEL",false) bar.name=name
    bar.id=f.secret expect("SLOT",false) bar.id=123
    expect(nil,true)
    -- Recheck the anchor on the confirmation click, including when it was valid at preview time.
    f.spells={f.first}
    f.link("click3")
    local extra=B.ClassProposal(1)
    assert(extra.entry and extra.click)
    f.effective.F="CLICK Foreign:LeftButton"
    assert(not B.ConfirmClass(extra) and f.writes==0 and not f.bar[f.target])
    f.check(0,0)
end

local function cleanse(client)
    local f,B,T=model(client)
    local retail=client=="Retail"
    if not retail then f.class,f.spec="PRIEST",1 end
    local dispel=retail and spell(218164,"Detox") or spell(988,"Dispel Magic",2)
    local core=retail and spell(100780,"Tiger Palm") or spell(585,"Smite",1)
    local one,two=f.link("1"),f.link("2")
    for _,k in ipairs({"SHIFT-1","SHIFT-2"}) do f.link(k) T.Cycle(k) end
    f.spells={dispel}
    assert(#B.Preview().changes==0 and #B.Preview().clicks==0 and B.Confirm())
    local old={kind="spell",key="1",id=dispel.spellID,name=dispel.name,category="core"}
    B.state.managed[one]=old
    f.bar[one]={kind="spell",id=old.id}
    f.spells[2]=core
    local plan=B.Preview()
    assert(#plan.changes==1 and plan.changes[1].slot==two and plan.changes[1].after.id==core.spellID)
    assert(B.SetAutomatic(true)==not retail)
    f.transmit() f.flush()
    if retail then assert(f.writes==0 and B.Preview() and B.Confirm()) end
    assert(f.writes==1 and f.bar[two].id==core.spellID and f.bar[one].id==old.id)
    assert(#B.Preview().changes==0 and B.Undo() and f.bar[one].id==old.id and not f.bar[two])
    f.check(0,0)
end

local function vivify(locale)
    local f,B,T=model("Retail",nil,locale)
    local slot=f.link("3")
    local name=locale=="deDE" and "Beleben" or "Vivify"
    local heal=spell(116670,name)
    f.spells={spell(218164,"Detox"),heal}
    f.role="TANK"
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local w=B.window
    assert(B.Preview().changes[1].after.id==116670 and not B.preview.macro)
    click(w.tartarus.options.macro)
    local function refuse(reason)
        local before=f.bar[slot]
        local plan=B.Preview()
        assert(not plan.macro and #plan.changes==0 and plan.issues[1].reason==reason)
        assert(not B.Confirm(true) and f.writes==0 and f.bar[slot]==before)
        f.check(0,0)
    end
    f.spells[2]=nil refuse("noHeal")
    f.spells[2]=heal
    heal.isPassive=true refuse("noHeal") heal.isPassive=nil
    heal.itemType=2 refuse("noHeal") heal.itemType=1
    heal.isOffSpec=true refuse("noHeal") heal.isOffSpec=nil
    f.unknown=116670 refuse("classBook") f.unknown=nil
    f.passive=true refuse("classBook") f.passive=nil
    f.override=399491 refuse("classBook") f.override=nil
    f.spec=270
    local replacement=spell(399491,"Sheilun's Gift")
    replacement.actionID=116670
    f.spells={replacement} refuse("noHeal")
    T.Cycle("macro")
    assert(B.Preview().changes[1].after.override==399491)
    T.Cycle("macro")
    f.spec,f.spells=268,{heal}
    f.bar[slot]={kind="spell",id=218164} refuse("occupied")
    f.bar[slot]=nil
    local body="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..name
    click(w.preview)
    assert(B.preview.macro.create and w.tartarus.body.label==body and not B.Confirm())
    assert(B.Preview().macro.healBody==body and f.writes==0 and #f.list==0)
    f.unknown=116670
    assert(not B.Confirm(true) and f.writes==0 and #f.list==0)
    f.unknown=nil
    click(w.preview) click(w.confirm)
    assert(f.writes==1 and f.list[1].body==body and f.bar[slot].id==121)
    assert(#B.Preview().changes==0 and B.Undo() and not f.bar[slot] and #f.list==1)
    assert(B.Preview().macro.id==121 and B.Confirm() and f.bar[slot].id==121)
    f.list[1].body="/say edited"
    f.event("UPDATE_MACROS")
    assert(B.state.protected[slot] and not B.Undo() and f.bar[slot].id==121)
    f.check(0,1)
end

for _,client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    routed(client)
    cleanse(client)
    print(client,"Tartarus anchors and dispel protection pass")
end
if not ONLY or ONLY({"Retail"})[1] then
    for _,locale in ipairs({"enUS","deDE"}) do vivify(locale) end
    print("Retail Vivify opt-in passes")
end
