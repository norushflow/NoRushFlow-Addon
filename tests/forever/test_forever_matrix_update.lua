-- Zentrale #80: the real steps from the matrix of test.50 (1) and of test.54 (2) to the current one. "Automatic" with the old places and no number saved, then the
-- update: login, level and talents move nothing. The next click moves exactly the reviewed spells.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local moves={MAGE={[1008]={57,58}},PRIEST={[976]={57,58}},SHAMAN={[16190]={11,71},[5675]={71,11}}}
-- Version 3: 1 big heal, 2 instant or over time, 3 fast heal. 
local heal={PALADIN={[1]={["1"]=635,["2"]=1311606,["3"]=19750}},PRIEST={[1]={["1"]=2060,["2"]=402174,["3"]=2061}},DRUID={[3]={["1"]=5185,["2"]=774,["3"]=8936}}}
local function look(f) local t={} for s,a in pairs(f.bar) do t[s]=tostring(a.kind)..":"..tostring(a.name or a.id) end return t end
local function diff(a,b) local t={} for s=1,180 do if a[s]~=b[s] then t[#t+1]=s..":"..tostring(a[s]).."->"..tostring(b[s]) end end return t end
local clicked,healed,rogues=0,0,0
for from=1,3 do for _,p in ipairs(X.profiles) do if p.client=="Forever" then
    local who=p.class..p.spec.." from "..from
    local f,B,K=F.start("Forever",p.class,60,nil,p.spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.spells={} for _,s in ipairs(p.spells) do if s.source~="?" then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    local new,newest=B.gridSpells[p.class],B.gridVersion
    assert(newest==4)
    local old={ranks=new.ranks}
    for tree=1,3 do
        old[tree]={core={}}
        for i,ids in ipairs(new[tree]) do old[tree][i]=ids end
        for key,ids in pairs(new[tree].core) do old[tree].core[key]=ids end
        for n=newest-1,from,-1 do
            local before=B.gridBefore[n][p.class]
            for key,ids in pairs(before and before[tree] or {}) do
                if key=="core" then for k,list in pairs(ids) do old[tree].core[k]=list end else old[tree][key]=ids end
            end
        end
    end
    B.gridSpells[p.class],B.gridVersion=old,nil
    assert(K.Automatic(),who) f.rest()
    B.gridSpells[p.class],B.gridVersion,B.state.keypad.matrix=new,newest,from>1 and from or nil
    local placed=look(f)
    f.tell("PLAYER_ENTERING_WORLD") f.tell("PLAYER_LEVEL_UP",60) f.tell("PLAYER_TALENT_UPDATE") f.tell("SPELLS_CHANGED") f.wait() f.wait()
    assert(#diff(placed,look(f))==0,who.." moved without a click: "..table.concat(diff(placed,look(f)),", "))
    f.menu() assert(K.Automatic(),who.." click")
    assert(B.state.keypad.matrix==newest,who)
    local changes,wanted=diff(placed,look(f)),0
    local function holds(slot,id)
        local now=f.bar[slot]
        local body for _,m in ipairs(f.list) do if now and now.kind=="macro" and m.name==now.name then body=m.body end end
        assert(now and (body and body:find(B.SpellName(id),1,true) or not body and B.SpellName(now.id)==B.SpellName(id)),who..": "..id.." is not on slot "..tostring(slot))
    end
    local before=from==1 and B.gridBefore[1][p.class]
    if before and before[p.spec] then
        for id,way in pairs(moves[p.class]) do holds(way[2],id) end
        wanted=2 clicked=clicked+1
    end
    if p.class=="ROGUE" then -- Version 4: Cheap Shot leaves bar 2 for the page of stealth, Garrote lies on bar 3 in every tree.
        assert(not f.bar[68],who) holds(52,703) holds(81,1833) holds(80,6770)
        wanted=1+(p.spec==1 and 1 or 0) rogues=rogues+1
        for s=73,84 do if f.bar[s] then wanted=wanted+1 end end
    end
    local keys=from<3 and heal[p.class] and heal[p.class][p.spec]
    if keys then
        for key,id in pairs(keys) do holds(B.Tartarus.Resolve(key),id) end
        wanted=wanted+(p.class=="PRIEST" and 2 or 3) healed=healed+1
    end
    assert(#changes==wanted,who.." "..wanted..": "..table.concat(changes,", "))
end end end
assert(clicked==7 and healed==6 and rogues==9,"clicked "..clicked.." healed "..healed)
print("forever matrix update ok",clicked,healed)
