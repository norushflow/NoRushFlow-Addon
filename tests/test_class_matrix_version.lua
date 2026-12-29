-- Zentrale #80: a changed key matrix must not move anything before the player clicks "Automatic". The way of a real character:
-- "Automatic" with a package that knows no matrix number (test.49, test.50), update, login, level, talents. Only a change of
-- specialization rebuilds the bars without a click since the play test of 27.12.2026. It takes the current matrix.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=L.X
local client=ONLY({"Retail","Forever"})[1]
local retail=client=="Retail"
local function profileOf(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local function book(f,p,level,without) f.spells={}
    for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=level and s.id~=without then
        f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end end
local function begin(class,spec,level,saved)
    local f,B,K=L.start(client,class,level,saved,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.env.EditMacro=function(i,_,_,body) f.list[i-120].body=body return i end
    f.time=0 f.env.GetTime=function() return f.time end
    return f,B,K
end
local function look(f) local t={} for s,a in pairs(f.bar) do t[s]=tostring(a.kind)..":"..tostring(a.name or a.id) end return t end
-- What lay on a slot stays there. New spells may come to empty slots.
local function moved(old,new) local t={} for s,v in pairs(old) do if new[s]~=v then t[#t+1]=s..":"..v.."->"..tostring(new[s]) end end table.sort(t) return t end
-- The next matrix of this class: the grid of every specialization turned by one key, and two core keys exchanged.
local function update(B,class)
    local version=B.gridVersion or 1
    local now,before={},{}
    for spec,entry in pairs(B.gridSpells[class]) do
        if type(spec)=="number" then
            local new,old={core={}},{core={Q=entry.core.Q or {},E=entry.core.E or {}}}
            for i in ipairs(entry) do new[i],old[i]=entry[i%#entry+1],entry[i] end
            for key,ids in pairs(entry.core) do new.core[key]=ids end
            new.core.Q,new.core.E=old.core.E,old.core.Q
            now[spec],before[spec]=new,old
        else now[spec]=entry end
    end
    B.gridSpells[class]=now
    B.gridBefore=B.gridBefore or {}
    B.gridBefore[version]=B.gridBefore[version] or {}
    B.gridBefore[version][class]=before
    B.gridVersion=version+1
end
local cases=retail and {{"WARRIOR",71,72},{"MAGE",62,63},{"SHAMAN",264,262},{"PALADIN",65,70},{"DRUID",105,103},{"DEATHKNIGHT",250,251}}
    or {{"MAGE",1,2},{"PRIEST",1,3},{"SHAMAN",3,1},{"DRUID",2,1}}
-- Every step runs twice, once with the update and once without. Both have to end with exactly the same bars.
for _,c in ipairs(cases) do
    local class,spec,second=unpack(c)
    local name=client.." "..class.." "..spec
    local top,low=retail and 80 or 60,retail and 40 or 30
    local pair={}
    for i=1,2 do
        local f,B,K=begin(class,spec,low)
        pair[i]={f=f,B=B,K=K,bars={}}
        book(f,profileOf(class,spec),low)
        assert(K.Automatic(),name.." Automatic")
        assert(B.state.keypad.matrix==(B.gridVersion or 1),name.." notes its matrix")
    end
    local plain,new=pair[1],pair[2]
    local newest=new.B.gridVersion or 1
    -- WoW: every specialization has bars of its own in Retail, the first visit starts with a copy.
    local function switch(x,to,level)
        local f=x.f
        if retail then x.bars[f.spec]=f.clone(f.bar) f.bar=x.bars[to] or f.clone(f.bar) end
        f.spec=to f.N.RotationStore.SetSpecKey(to) book(f,profileOf(class,to),level)
        f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.tell("SPELLS_CHANGED")
    end
    local function both(step,act)
        for _,x in ipairs(pair) do act(x) x.f.wait() x.f.wait() x.f.time=x.f.time+60 end
        local a,b=X.show(X.copy(plain.f.bar)),X.show(X.copy(new.f.bar))
        assert(a==b,name.." "..step.."\n"..table.concat(moved(look(plain.f),look(new.f)),", "))
    end
    local function tell(...) local list={...} return function(x) for _,event in ipairs(list) do x.f.tell(event) end end end
    -- The second specialization was placed with the old package too.
    both("second specialization",function(x) switch(x,second,low) end)
    both("its own click",function(x) x.f.menu() assert(x.K.Automatic()) end)
    both("back",function(x) switch(x,spec,low) end)
    update(new.B,class)
    for _,x in ipairs(pair) do x.f.rest() end
    both("login",tell("PLAYER_ENTERING_WORLD","SPELLS_CHANGED"))
    both("level up",function(x) x.f.level=top book(x.f,profileOf(class,spec),top) tell("PLAYER_LEVEL_UP","SPELLS_CHANGED")(x) end)
    for _,s in ipairs(profileOf(class,spec).spells) do if s.source=="T" then
        both("talent "..s.name.." gone",function(x) book(x.f,profileOf(class,spec),top,s.id) tell("PLAYER_TALENT_UPDATE","SPELLS_CHANGED")(x) end)
        both("talent "..s.name.." back",function(x) book(x.f,profileOf(class,spec),top) tell("PLAYER_TALENT_UPDATE","SPELLS_CHANGED")(x) end)
        break
    end end
    -- A look at the preview is no click either.
    both("preview",function(x) x.f.menu() assert(x.K.Preview()) x.f.rest() x.f.tell("SPELLS_CHANGED") end)
    assert(new.B.state.keypad.matrix==newest,name.." the update alone changes no number")
    -- The click.
    local before=look(new.f)
    new.f.menu() assert(new.K.Automatic(),name.." click") new.f.rest()
    assert(new.B.state.keypad.matrix==newest+1,name.." follows the new matrix from the click on")
    local placed=look(new.f)
    assert(#moved(before,placed)>0,name.." the click has to move something, otherwise this test proves nothing")
    new.f.tell("PLAYER_ENTERING_WORLD") new.f.tell("SPELLS_CHANGED") new.f.wait() new.f.wait()
    assert(#moved(placed,look(new.f))==0,name.." login after the click")
    assert(new.K.Undo(),name.." undo") new.f.wait() new.f.wait()
    assert(new.B.state.keypad.matrix==newest,name.." undo brings back the number")
    -- Another specialization: rebuilt with the current matrix, the one that never had the update stays on its own.
    local other=look(new.f)
    for _,x in ipairs(pair) do switch(x,second,top) x.f.wait() x.f.wait() end
    assert(new.B.state.keypad.matrix==newest+1 and plain.B.state.keypad.matrix==newest,name.." the change takes the current matrix")
    assert(#moved(other,look(new.f))>0 and #moved(look(plain.f),look(new.f))>0,name.." the change moves something")
    new.f.menu() assert(new.K.Undo(),name.." undo")
end
-- A package up to test.50 left no number at all.
do
    local class,spec=unpack(cases[1])
    local f,B,K=begin(class,spec,60)
    book(f,profileOf(class,spec),60)
    assert(K.Automatic())
    if (B.gridVersion or 1)==1 then
        B.state.keypad.matrix=nil
        update(B,class) f.rest()
        local old=look(f)
        f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait()
        assert(#moved(old,look(f))==0,"no number means the first matrix")
    end
end
print("ok",client)
