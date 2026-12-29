-- zentrale #77, called by tests/test_class_grid.lua: the required cases of the Retail setup on the bars and keys.
return function(start,profile,run,report,equal,copy,show,spell,wide,cases,filled)
local rowSlots={{0,"ACTIONBUTTON"},{60,"MULTIACTIONBAR1BUTTON"},{48,"MULTIACTIONBAR2BUTTON"}}
local grid={["1"]={1,1},["2"]={1,2},["3"]={1,3},["6"]={1,4},["7"]={1,5},Q={1,6},E={1,7},F8={1,8},F10={1,9},["8"]={1,10},["9"]={1,11},["0"]={1,12},
    F={3,1},G={3,2},["4"]={3,3},["SHIFT-4"]={3,4},["CTRL-Q"]={3,5},["CTRL-X"]={3,6},["CTRL-E"]={3,7},["CTRL-2"]={3,8},["CTRL-3"]={3,9},["CTRL-4"]={3,10},
    X={3,11},["SHIFT-X"]={3,12}}
for key,at in pairs({["1"]=1,["2"]=2,["3"]=3,["6"]=4,["7"]=5,Q=6,E=7,F8=8,F10=9,["8"]=10,["9"]=11,["0"]=12}) do grid["SHIFT-"..key]={2,at} end
local function sameForms(f,who)
    for n=8,12 do for _,page in ipairs({7,9}) do
        local base,form=f.bar[n],f.bar[(page-1)*12+n]
        assert((base and base.kind=="spell" and base.id or 0)==(form and form.id or 0),who.." page "..page.." slot "..n.."\n"..show(copy(f.bar)))
    end end
end

-- An empty Feral of level 80: one click fills the rows, F8 to 0 are the same without form, as a cat and as a bear.
for _,spec in ipairs({102,103,104,105}) do
    local who="DRUID "..spec
    local f,B,K=start(profile("DRUID",spec),80)
    f.spells[#f.spells+1]=spell(5215,"Prowl")
    run(K)
    sameForms(f,who)
    if spec==103 then
        assert(f.bar[8].id==339 and f.bar[10].id==61336 and f.bar[11].id==1126 and f.bar[52].id==213764 and f.bar[51].id==5215 and f.bar[3].id==22812,show(copy(f.bar)))
    end
    local filled=copy(f.bar)
    local writes=f.writes
    -- Changing the form, a reload and a further click write nothing.
    for _,shape in ipairs({2,0,1,0}) do f.form(shape) f.tell("UPDATE_SHAPESHIFT_FORM") f.tell("UPDATE_BONUS_ACTIONBAR") f.wait() end
    assert(f.writes==writes and equal(filled,copy(f.bar)),who.." form change")
    f.form(2)
    assert(not K.Automatic() and f.writes==writes,who.." written in a form")
    f.form(0)
    for n=1,3 do run(K) assert(f.writes==writes and equal(filled,copy(f.bar)),who.." run "..n) end
    local g,_,A=start(profile("DRUID",spec),80,f)
    g.tell("PLAYER_ENTERING_WORLD") g.tell("SPELLS_CHANGED") g.wait()
    writes=g.writes
    run(A) assert(g.writes==writes,who.." after a relog") sameForms(g,who.." relog")
    assert(A.Undo() and next(g.bar)==nil,who.." undo\n"..show(copy(g.bar)))
end

-- A leftover of an older version: the starter sequence of a druid without a specialization, saved for the Feral. "Automatic" put
-- it on F again, so F cast Moonfire and Wrath and never the Feral sequence. An edited sequence stays as it is.
do
    local function store(edit)
        local steps={{name="Moonfire",icon=1,macro="/castsequence reset=target Moonfire, null\n/cast Wrath"},{name="Wrath",icon=2,macro="/cast Wrath"}}
        local record={key="NRFRot5",preset="damage",label="Druid",macroFormat=2,resetMode="combat",steps=steps,
            body="/nq\n/click NRFSequenceNRFRot5",
            presetSig="Druid|Moonfire:1:block:"..steps[1].macro.."|Wrath:1:block:"..steps[2].macro}
        if edit then edit(record) end
        return {DRUID={serial=10,specs={[103]={record}}}}
    end
    local function onF(f)
        for _,r in ipairs(f.N.ReadDPSSequences()) do if r.key==f.bar[49].name then
            local names={} for _,s in ipairs(r.steps) do names[#names+1]=s.name end return table.concat(names,">"),r
        end end
    end
    local f,B,K=start(profile("DRUID",103),80)
    f.N.db.rotationStore=store()
    run(K)
    local names,r=onF(f)
    assert(f.bar[49].name=="NRFRot5" and names:find("Rake",1,true) and names:find("Rip",1,true) and not names:find("Moonfire",1,true)
        and r.followOwner,names)
    -- F casts both as well. Their keys keep the role of the matrix all the same (zentrale #77).
    assert(f.bar[61].id==22568 and f.bar[62].id==1079,show(copy(f.bar)))
    assert(not report(K):find("Ferocious Bite",1,true),report(K))
    local writes=f.writes
    run(K) assert(f.writes==writes and onF(f)==names,"second run")
    for _,edit in ipairs({function(x) x.presetCustom=true end,function(x) x.presetSig=nil end,function(x) x.steps[2].macro="/cast Starfire" end}) do
        local g,_,A=start(profile("DRUID",103),80)
        g.N.db.rotationStore=store(edit)
        run(A)
        for _,x in ipairs(g.N.ReadDPSSequences()) do if x.key=="NRFRot5" then
            assert(x.steps[1].name=="Moonfire" and x.followOwner==nil,"edited sequence changed")
        end end
    end
end

-- A slot whose spell is not learned stays empty and gets it as soon as it is learned, without a further click. A spare spell of
-- test.41 there makes room in the same moment, and "Automatic" takes it away.
do
    local f,B,K=start(profile("DRUID",103),80)
    local all,late=f.spells,nil
    f.spells={} for _,s in ipairs(all) do if (s.id or s.spellID)==22570 then late=s else f.spells[#f.spells+1]=s end end
    assert(late)
    run(K)
    assert(not f.bar[68] and report(K):find("Maim",1,true)==nil,show(copy(f.bar)))
    local function spare() f.bar[68]={kind="spell",id=2782} B.state.keypad.supply["util:2782"]={slot=68,key="SHIFT-F8",kind="spell",id=2782} end
    spare() run(K) assert(not f.bar[68],show(copy(f.bar)))
    spare()
    f.spells=all
    f.tell("LEARNED_SPELL_IN_SKILL_LINE",22570) f.tell("SPELLS_CHANGED") f.wait()
    assert(f.bar[68].id==22570,show(copy(f.bar)))
    for slot,a in pairs(f.bar) do assert(slot<25 or slot>36,"bar 4 "..slot) end
    sameForms(f,"learned later")
end

-- Nothing left over goes to bar 4, and the click takes nothing away there (zentrale #80).
do
    local f,B,K=start(profile("DRUID",103),80)
    run(K)
    for slot=25,36 do assert(not f.bar[slot],"bar 4 "..slot.."\n"..show(copy(f.bar))) end
    B.state.keypad.supply["util:2637"]={slot=26,id=2637,kind="spell",key="Bar 4"}
    f.bar[26]={kind="spell",id=2637}
    f.bar[27]={kind="item",id=9}
    run(K)
    assert(f.bar[26].id==2637 and f.bar[27].id==9,show(copy(f.bar)))
end

-- An older character: filled with the ten slots of test.35, own macro, item and spell on the bars and on a form page.
for _,who in ipairs({{"DRUID",103},{"MAGE",64},{"PALADIN",70},{"WARRIOR",73},{"ROGUE",259},{"SHAMAN",264}}) do
    local name=who[1]
    local f,B,K=start(profile(who[1],who[2]),80)
    f.list={{name="Mine",icon=1,body="/say mine"}}
    f.bar[12]={kind="macro",id=121,name="Mine"}
    f.bar[70]={kind="item",id=9} f.items[9],f.items[11]=1,1
    if name=="DRUID" then f.bar[82]={kind="item",id=11} end
    local empty=copy(f.bar)
    wide(f,10)
    run(K)
    assert(not B.state.keypad.grid and report(K):find("twelve slots",1,true),report(K))
    local old,writes={},f.writes
    for slot,a in pairs(f.bar) do old[slot]=a.name or a.id end
    wide(f,12)
    f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.tell("EDIT_MODE_LAYOUTS_UPDATED") f.wait()
    for slot,id in pairs(old) do assert(f.bar[slot] and (f.bar[slot].name or f.bar[slot].id)==id,name.." moved without a click") end
    f.menu() writes=f.writes
    assert(K.Preview() and f.writes==writes)
    run(K)
    assert(B.state.keypad.grid==true and not (f.bar[12] and f.bar[12].name=="Mine") and not (f.bar[70] and f.bar[70].kind=="item"),name.." own things")
    if name=="DRUID" then assert(not (f.bar[82] and f.bar[82].kind=="item") and f.bar[94]==nil,"own item on the cat page") end
    local done=f.writes
    run(K) assert(f.writes==done,name.." again")
    local g,_,A=start(profile(who[1],who[2]),80,f)
    g.tell("PLAYER_ENTERING_WORLD") g.wait()
    done=g.writes
    run(A) assert(g.writes==done,name.." after a relog")
    assert(A.Undo() and A.CanUndo() and A.Undo() and equal(copy(g.bar),empty),name.." undo\n"..show(copy(g.bar)))
end

-- One spell with two numbers: the client shows another one than the add-on placed. That is no deviation and stays its own.
do
    local f,B,K=start(profile("DRUID",103),80)
    run(K)
    local slot for n,a in pairs(f.bar) do if n>=61 and n<=72 and a.kind=="spell" then slot=n end end
    local id=f.bar[slot].id
    local name,info=f.env.C_Spell.GetSpellInfo,f.env.GetActionInfo
    f.env.C_Spell.GetSpellInfo=function(n) return name(n==9000001 and id or n) end
    f.env.GetActionInfo=function(n) local k,i,s=info(n) return k,i==id and 9000001 or i,s end
    local ok=K.Automatic()
    assert(ok and not report(K):find("expected",1,true),report(K))
end

-- The keys: the list names every change, own keys stay, afterwards each key of the grid is on its place in every form.
local model=assert(loadfile("tests/test_class_keypad_keys.lua"))("fixture").model
for set=1,2 do
    local saved={U="TOGGLEQUESTLOG",F6="OWN",["SHIFT-R"]="OWN2",BUTTON3="TOGGLEAUTORUN",F2="MULTIACTIONBAR3BUTTON10",
        F="MULTIACTIONBAR2BUTTON1",G="MULTIACTIONBAR2BUTTON2",X="MULTIACTIONBAR3BUTTON12",["SHIFT-X"]="MULTIACTIONBAR3BUTTON11"}
    for i,k in ipairs({"1","2","3","6","7","Q","E"}) do saved[k]="ACTIONBUTTON"..i saved["SHIFT-"..k]="MULTIACTIONBAR1BUTTON"..i end
    for i,k in ipairs({"Q","X","E"}) do saved["CTRL-"..k]="ACTIONBUTTON"..(i+7) end
    for i=2,4 do saved["CTRL-"..i]="MULTIACTIONBAR1BUTTON"..(i+6) end
    local own={} for k,v in pairs(saved) do if not grid[k] then own[k]=v end end
    local f,B,K,look=model("Retail",saved,set,"DRUID",80,103)
    assert(K.Automatic(),report(K))
    assert(select(3,look())==0 and K.report.keys==22 and report(K):find("do not fit the grid yet: 22",1,true),report(K)..tostring(K.report.keys))
    local p=assert(K.Keys.Preview())
    assert(#p.changes==22 and p.rows[1]:find(set==1 and "all characters" or "this character only",1,true))
    assert(K.Keys.Confirm())
    local bound=look()
    for key,at in pairs(grid) do assert(bound[key]==rowSlots[at[1]][2]..at[2],key.." "..tostring(bound[key])) end
    for key,command in pairs(own) do assert(bound[key]==command,"own key "..key) end
    assert(K.Automatic() and not K.report.keys,report(K)) f.wait()
    local writes=select(3,look())
    assert(#assert(K.Keys.Preview()).changes==0 and select(3,look())==writes)
    sameForms(f,"keys")
end
print("grid: Retail "..cases.." cases, "..filled.." matrix slots filled, druid forms, older characters, keys, undo OK")
end
