-- Zentrale #80, play test 63/64 (28.12.2026): the bar of a rogue in stealth was empty, Call Pet for the hunter, Shift-Q of a fire mage.
-- luajit tests/run.lua Retail tests/test_class_stealth.lua
ONLY({"Retail"})
local F=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=F.X local spell=X.spell
local function text(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local function start(class,spec,without)
    local p for _,x in ipairs(X.profiles) do if x.client=="Retail" and x.class==class and x.spec==spec then p=x end end
    local f,B,K=F.start("Retail",class,80,nil,spec) f.B,f.K,f.known=B,K,{}
    for _,n in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[n].numButtonsShowable=12 end
    f.env.C_ActionBar.GetBonusBarIndexForSlot=function(s) return math.floor((s-1)/12)+1 end
    f.spells={} local seen={}
    for _,s in ipairs(p.spells) do if not (without and without[s.id]) then f.spells[#f.spells+1]=spell(s.id,s.name) seen[s.id]=true end end
    f.seen=seen
    function f.add(id,name) if not seen[id] then f.spells[#f.spells+1]=spell(id,name) seen[id]=true end end
    return f,B,K
end
local function at(f,s) local a=f.bar[s] return a and (a.kind=="spell" and a.id or a.name or a.kind) or nil end
local function go(f) assert(f.K.Automatic(),text(f.K)) return text(f.K) end

-- Rogue -------------------------------------------------------------------------------------------------------------
local only={{1784,"Stealth"},{6770,"Sap"},{1833,"Cheap Shot"},{114018,"Shroud of Concealment"},{8676,"Ambush"},{1766,"Kick"},{2983,"Sprint"},{2094,"Blind"},{1776,"Gouge"},{921,"Pick Pocket"}}
for _,spec in ipairs({259,260,261}) do
    local f,B,K=start("ROGUE",spec) for _,s in ipairs(only) do f.add(s[1],s[2]) end
    if spec==261 then f.add(185438,"Shadowstrike") end
    f.bar[75]={kind="spell",id=990001} f.add(990001,"Racial") f.bar[13]={kind="spell",id=990001}
    f.list={{name="Mine",icon=1,body="/say x"}} f.bar[76]={kind="macro",id=121,name="Mine"}
    local before={} for i=73,84 do before[i]=at(f,i) or false end
    local said=go(f)
    local want={[73]=spec==261 and 185438 or 8676,[80]=6770,[81]=1833,[83]=114018}
    for slot,id in pairs(want) do assert(at(f,slot)==id,spec.." "..slot.." has "..tostring(at(f,slot))) end
    for i=1,12 do if not want[72+i] then assert(at(f,72+i)==at(f,i),spec.." mirror "..i.." "..tostring(at(f,i)).." "..tostring(at(f,72+i))) end end
    assert(at(f,76)==1766 and at(f,77)==2983,spec.." kick and sprint")
    -- Not a second time on bar 2, those slots stay empty. Pick Pocket stays on bar 3, page two is never touched.
    for _,s in ipairs({68,69,71}) do assert(at(f,s)==nil,spec.." bar 2 "..s.." "..tostring(at(f,s))) end
    if spec==261 then assert(at(f,61)==nil,"Shift-1 "..tostring(at(f,61))) else assert(at(f,61)) end
    assert(at(f,54)==921 and at(f,13)==990001)
    assert(said:find("Racial",1,true) and said:find("Mine",1,true) and #f.list>=1,said)
    -- What lies on the page of stealth is not listed as a spell without a key.
    local loose=said:match("No fixed key[^\n]*") or ""
    for _,name in ipairs({"Sap","Cheap Shot","Shroud of Concealment"}) do assert(not loose:find(name,1,true),spec.." "..loose) end
    assert(B.gridVersion==4 and B.state.keypad.matrix==4)
    local writes=f.writes assert(K.Automatic() and f.writes==writes,"second click writes")
    -- The log in and a new spell keep it.
    f.tell("PLAYER_ENTERING_WORLD") f.wait() assert(at(f,80)==6770)
    -- "Clear bars" takes the page along and brings it back.
    if spec==260 then
        local full={} for i=73,84 do full[i]=at(f,i) or false end
        assert(B.Clear.Preview(),"clear preview") assert(B.Clear.Confirm(),table.concat(B.Clear.rows or {},"\n"))
        for i=73,84 do assert(at(f,i)==nil,"not cleared "..i) end
        assert(B.Clear.Undo(),table.concat(B.Clear.rows or {},"\n"))
        for i=73,84 do assert((at(f,i) or false)==full[i],"clear undo "..i) end
    end
    assert(K.Undo(),text(K)) for i=73,84 do assert((at(f,i) or false)==before[i],"undo "..i.." "..tostring(at(f,i))) end
end
-- Not learned: the same as on bar 1. Another page seen in stealth: nothing is written there.
do
    local f=start("ROGUE",260,{[6770]=true,[1833]=true,[114018]=true,[8676]=true}) f.add(1784,"Stealth")
    go(f) for i=1,12 do assert(at(f,72+i)==at(f,i),"plain mirror "..i) end
    local g=start("ROGUE",260) g.add(1784,"Stealth") g.K.Active() g.B.state.keypad={stealthPage=8}
    go(g) for i=73,84 do assert(at(g,i)==nil,"other page "..i) end
end
-- A character whose keys were placed by version 3 keeps bar 2 until the click, and is offered it once.
do
    local f,B,K=start("ROGUE",260) for _,s in ipairs(only) do f.add(s[1],s[2]) end
    local T=B.Tartarus local version=T.GridVersion T.GridVersion=function() return 3 end
    go(f) assert(at(f,68)==6770 and at(f,80)==nil,"version 3 "..tostring(at(f,68)))
    T.GridVersion,B.state.keypad.matrix=version,3 f.tell("PLAYER_ENTERING_WORLD") f.wait()
    assert(at(f,68)==6770 and at(f,80)==nil and K.Outdated())
    go(f) assert(at(f,68)==nil and at(f,80)==6770 and not K.Outdated())
end
-- Classes whose keys are the same in version 4 are not asked (zentrale #80, 8142488145).
do
    local f,B,K=start("PALADIN",70) go(f) B.state.keypad.matrix=3 assert(not K.Outdated(),"paladin asked")
    B.state.keypad.matrix=1 assert(K.Outdated(),"paladin from version 1")
    f,B,K=start("MAGE",62) go(f) B.state.keypad.matrix=3 assert(not K.Outdated(),"arcane asked")
    f,B,K=start("MAGE",63) go(f) B.state.keypad.matrix=3 assert(K.Outdated(),"fire not asked")
end

-- Fire mage ---------------------------------------------------------------------------------------------------------
local function body(f,s) local a=f.bar[s] for _,m in ipairs(f.list) do if a and m.name==a.name then return m.body end end return a and tostring(a.id) or "" end
for _,case in ipairs({{true,2120},{true,false},{false,2120},{false,1254851},{false,false}}) do
    local f=start("MAGE",63,{[153561]=true,[2120]=true,[1254851]=true})
    if case[1] then f.add(153561,"Meteor") end
    if case[2] then f.add(case[2],"Flamestrike") end
    go(f)
    local q,two=body(f,66),body(f,62)
    if case[1] then assert(q:find("@cursor",1,true) and q:find("Meteor",1,true),"Shift-Q "..q) assert(case[2] and two~="" or two=="","Shift-2 "..two)
    elseif case[2]==2120 then assert(q:find("@cursor",1,true) and q:find("Flamestrike",1,true) and two=="",q.." / "..two)
    elseif case[2] then assert(q=="1254851" and two=="",q.." / "..two)
    else assert(q=="" and two=="",q.." / "..two) end
end

-- Hunter ------------------------------------------------------------------------------------------------------------
local function hunter(spec,top,known)
    local f,B,K=start("HUNTER",spec,{[883]=true})
    local old=f.env.C_SpellBook.IsSpellKnown -- Only in a fly-out menu: known, but not in the list of the spellbook.
    f.env.C_SpellBook.IsSpellKnown=function(id,...) if id==883 then return known~=false end return old(id,...) end
    local info=f.env.C_Spell.GetSpellInfo f.env.C_Spell.GetSpellInfo=function(id) if id==883 then return {name="Call Pet 1",spellID=883} end return info(id) end
    local name=f.env.C_Spell.GetSpellName f.env.C_Spell.GetSpellName=function(id) if id==883 then return "Call Pet 1" end return name and name(id) or (info(id) or {}).name end
    f.env.MultiBarRight.IsShown=function() return true end
    f.env.MultiBarRightButton1.GetTop=function() return top or 700 end f.env.MultiBarRightButton12.GetTop=function() return 300 end
    return f,B,K
end
for _,spec in ipairs({253,254,255}) do
    local f,B,K=hunter(spec) go(f)
    assert(at(f,25)==883 and at(f,53)==883,spec.." "..tostring(at(f,25)).." "..tostring(at(f,53)))
    for i=26,36 do assert(at(f,i)==nil,"bar 4 "..i) end
    local writes=f.writes assert(K.Automatic() and f.writes==writes,"second click writes") assert(at(f,25)==883 and at(f,53)==883)
    f.bar[25]=nil f.tell("PLAYER_ENTERING_WORLD") f.wait() assert(at(f,25)==nil,"came back by itself")
    go(f) assert(at(f,25)==883) K.Undo() assert(at(f,25)==nil,"undo")
end
do
    local f=hunter(253) f.add(990002,"Own") f.bar[25]={kind="spell",id=990002} go(f) assert(at(f,25)==990002,"own content")
    f=hunter(253,100) go(f) assert(at(f,25)==nil,"button 1 is not on top")
    f=hunter(253,700,false) go(f) assert(at(f,25)==nil and at(f,53)==nil,"not learned")
    f=start("ROGUE",260) go(f) assert(at(f,25)==nil)
end
-- Setup and macros that cannot leave ----------------------------------------------------------------------------------
do
    -- A new hunter: the setup fills everything itself, once the bars have their twelve buttons.
    local want=hunter(255) go(want)
    local f,B,K=hunter(255) f.bar[2]={kind="spell",id=990003} f.add(990003,"Starter")
    local waits,result=3,nil local ready=K.Grid.Ready K.Grid.Ready=function() waits=waits-1 if waits>0 then return false end return ready() end
    K.RunSetup(function(r) result=r end) for _=1,6 do f.wait() end
    assert(result=="filled","setup "..tostring(result).."\n"..text(K))
    for s=1,72 do assert(at(f,s)==at(want,s),"setup slot "..s.." "..tostring(at(f,s)).." wants "..tostring(at(want,s))) end
    assert(K.Active() and K.CanUndo())
    -- Again: the click counts, but what already lies right is not written again. After "Clear bars" the setup fills them once more.
    local writes=f.writes K.RunSetup(function(r) result=r end) assert(result=="filled" and f.writes==writes)
    assert(B.Clear.Preview() and B.Clear.Confirm()) K.RunSetup(function(r) result=r end) f.wait() assert(result=="filled" and at(f,53)==883)
    -- In combat: noted and done afterwards.
    f,B,K=hunter(255) f.combat=true K.RunSetup(function(r) result=r end) assert(result=="later" and f.writes==0) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() assert(at(f,53)==883)
    -- The earlier default mode: a click on the setup fills these bars too, and "Undo" leads back. Bars that never get ready are named.
    f,B,K=hunter(255) B.state.enabled,B.state.profile,B.state.managed=true,"standard",{[1]={kind="spell",id=1}} K.RunSetup(function(r) result=r end) f.wait() assert(result=="filled" and at(f,53)==883) local back,report=K.Undo() assert(back,table.concat(report and report.rows or {},"/")) assert(B.OldMode()) for s in pairs(f.bar) do assert(s>120 and s<133,"undo left slot "..s) end
    f,B,K=hunter(255) K.Grid.Ready=function() return false end result=nil
    local due={} f.env.C_Timer.After=function(_,fn) due[#due+1]=fn end K.RunSetup(function(r) result=r end) for _=1,40 do local fn=table.remove(due,1) if fn then fn() end end assert(result=="failed",tostring(result)) for s in pairs(f.bar) do assert(s>120 and s<133,"setup wrote slot "..s) end -- The skyriding bar does not need them.
end
do
    -- The saved state of the rogue after test.63: two macros WoW no longer hands out lay on Shift-1 and slot 12 and stayed.
    local f,B,K=start("ROGUE",260) f.add(1784,"Stealth") f.bar[12],f.bar[61]={kind="macro",id=999},{kind="macro",id=998}
    local said=go(f) local first=K.report.rows[1]
    assert(at(f,12)=="macro" and at(f,61)=="macro","not removed silently")
    assert(first:find("Macro stays",1,true) and first:find("Shift+1",1,true) and first:find("slot 12",1,true) and first:find("macro cleanup",1,true),said)
    assert(B.Clear.Preview() and B.Clear.Confirm()~=nil)
    local rows=table.concat(B.Clear.rows,"\n") assert(rows:find("Macro stays",1,true) and at(f,12)=="macro",rows)
    f=start("ROGUE",260) assert(not go(f):find("Macro stays",1,true))
end
print("setup, stealth page, Call Pet, Flamestrike: ok")
