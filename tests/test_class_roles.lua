-- Zentrale #77 and #52: one fixed role per key in all 67 profiles. A learned spell of the matrix lies on its own key, a key
-- without a learned one stays empty, nothing else ever fills it. Levels, talents, an unknown specialization, learning, losing a
-- talent, F and G and the player's own things. Prints the measured rate.
local client=ONLY and ONLY({"Retail","Forever"})[1] or "Forever"
local F=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=F.X
local copy,show,spell=X.copy,X.show,X.spell
-- A Retail druid below level 10 has the starter specialization, which the matrix does not know.
for _,p in ipairs(X.profiles) do if client=="Retail" and p.client==client and p.class=="DRUID" then
    local row={} for k,v in pairs(p) do row[k]=v end
    row.spec,row.role,row.client=1447,"DAMAGER",client
    row.starter=true
    X.profiles[#X.profiles+1]=row
    break
end end
local main={"1","2","3","6","7","Q","E"}
local cells={8,9,10,11,12,68,69,70,71,72,51,52,53,54,55,56,57,58}
local core={} for i,k in ipairs(main) do core[k]=i core["SHIFT-"..k]=60+i end
local function wide(f) for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=12 end end
local function book(p,level,talents,skip)
    local list={}
    for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" and (talents or s.source~="T") and not (skip and skip[s.id]) then
        list[#list+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil)
    end end
    if #list==0 then list[1]=spell(6603,"Auto Attack") end -- An empty spellbook is refused now (Astra review B6).
    return list
end
local function start(p,level,talents,spec,saved)
    local f,B,K=F.start(client,p.class,level,saved,spec or p.spec)
    wide(f)
    f.spells=book(p,level,talents)
    return f,B,K
end
local function run(K) assert(K.Automatic(),table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n")) end

-- What every one of the 32 keys must hold, from the table alone.
local function expected(B,class,entry,f)
    local ranks,known,want=B.gridSpells[class].ranks,{},{}
    for _,s in ipairs(f.spells) do known[s.spellID]=true end
    known[12294]=client=="Retail" and known[12294] or nil -- Forever asks the talent itself, the fixture has none.
    local function top(ids,stealth)
        for _,id in ipairs(ids or {}) do
            local list=ranks[id] or {id}
            for i=#list,1,-1 do if known[list[i]] and not (stealth and id==6770) then return list[i] end end
        end
    end
    for i,slot in ipairs(cells) do want[slot]=top(entry[i],slot<=12) or false end
    for key,slot in pairs(core) do want[slot]=top(entry.core[key]) or false end
    return want
end
local function holds(B,f,slot,id)
    local a=f.bar[slot]
    if not id then return a==nil end
    if not a then return false end
    if a.kind=="spell" then return a.id==id or B.SpellName(a.id)==B.SpellName(id) end
    -- A class or heal macro of NoRushFlow casts the same spell.
    for _,m in ipairs(f.list) do if m.name==a.name then return m.body:find(B.SpellName(id),1,true)~=nil end end
    return false
end
-- A spellbook without a single spell of the table is refused: nothing written, the reason said (Astra review B6). Otherwise as before.
local refused=0
local function click(B,K,f,p,who)
    for _,id in pairs(expected(B,p.class,B.gridSpells[p.class][p.spec],f)) do if id then run(K) return true end end
    if K.Automatic() then return true end -- Something else fits, like an own buff.
    assert(K.report and K.report.why=="noTarget" and f.writes==0 and not next(f.bar) and not K.CanUndo() and not K.Active(),who.." refused")
    refused=refused+1
    return false
end
local total,right,empty,cases,wrong=0,0,0,0,{}
local where={}
local function check(B,f,p,entry,who)
    for slot,id in pairs(expected(B,p.class,entry,f)) do
        total=total+1
        local dash=client=="Retail" and p.spec==104 and slot==5
        if dash then for _,s in ipairs(f.spells) do if s.spellID==1850 and id~=252216 then id=1850 end if s.spellID==252216 then id=252216 end end if id==6795 then id=false end end
        if holds(B,f,slot,id) then right=right+1 if not id then empty=empty+1 end
        else wrong[#wrong+1]=who.." slot "..slot.." wants "..tostring(id).." has "..tostring(f.bar[slot] and (f.bar[slot].name or f.bar[slot].id)) end
    end
    cases=cases+1
end
local part,parts=tonumber(arg and arg[1]),tonumber(arg and arg[2])
local n=0
for _,p in ipairs(X.profiles) do if p.client==client and not p.starter then
    n=n+1
    if not parts or n%parts==part%parts then
    for _,level in ipairs(client=="Retail" and {1,10,14,30,60,80,90} or {1,10,14,30,45,60}) do for _,talents in ipairs({true,false}) do
        local who=table.concat({client,p.class,p.spec,level,talents and "talents" or "base"},"/")
        local f,B,K=start(p,level,talents)
        local ok=click(B,K,f,p,who)
        check(B,f,p,B.gridSpells[p.class][p.spec],who)
        -- The same function on the same key over all levels: every spell of the grid has exactly one.
        local a49,a50=f.bar[49],f.bar[50]
        assert(not a49 or a49.kind=="macro" and a49.name:find("^NRFRot"),who.." F") assert(not a50 or a50.kind=="macro" and a50.name:find("^NRFRot"),who.." G")
        for slot,a in pairs(f.bar) do if a.kind=="spell" and slot<=72 and (slot<=12 or slot>=49) then
            local id=B.Tartarus.KeypadSpellFamily and B.Tartarus.KeypadSpellFamily(a.id) or a.id
            local key=p.class.."/"..p.spec.."/"..id
            assert(not where[key] or where[key]==slot or p.spec==104,who.." "..id.." moved from "..tostring(where[key]).." to "..slot)
            where[key]=slot
        end end
        local writes=f.writes
        if ok then run(K) end assert(f.writes==writes,who.." again")
    end end
    -- Growing from level 1 to the cap ends on the same keys as a new character of that level.
    local f,B,K=start(p,client=="Retail" and 10 or 1,true)
    local ok=click(B,K,f,p,p.class.."/"..p.spec.."/first")
    f.level=client=="Retail" and 90 or 60 f.spells=book(p,f.level,true) f.rest()
    f.tell("PLAYER_LEVEL_UP",f.level) f.tell("SPELLS_CHANGED") f.wait()
    if not ok then f.menu() run(K) f.rest() end -- Refused before: nothing follows until the next click.
    check(B,f,p,B.gridSpells[p.class][p.spec],p.class.."/"..p.spec.."/grown")
    -- Talents taken away: those keys are empty again, the others do not move.
    f.spells=book(p,f.level,false)
    f.tell("SPELLS_CHANGED") f.tell("PLAYER_TALENT_UPDATE") f.wait()
    check(B,f,p,B.gridSpells[p.class][p.spec],p.class.."/"..p.spec.."/talents gone")
    -- The spellbook is empty for a moment: nothing is taken away.
    local before=show(copy(f.bar))
    f.spells={} f.tell("SPELLS_CHANGED") f.wait()
    assert(show(copy(f.bar))==before,p.class.."/"..p.spec.." emptied without a spellbook")
    -- Own things on the rows make room with the click, F and G included. The macros themselves stay (zentrale #80).
    local b,_,KB=start(p,60,true) run(KB)
    f,B,K=start(p,60,true)
    f.list={{name="Mine",icon=1,body="/say mine"},{name="Mine2",icon=1,body="/say mine"}}
    f.bar[49]={kind="macro",id=121,name="Mine"} f.bar[50]={kind="macro",id=122,name="Mine2"}
    f.bar[11],f.bar[68],f.bar[58]={kind="item",id=7},{kind="item",id=8},{kind="item",id=9} for id=7,9 do f.items[id]=1 end
    run(K)
    local function what(a) return a and (a.kind=="macro" and tostring(a.name):gsub("%d+$","") or a.id) or "empty" end
    for _,s in ipairs({49,50,11,68,58}) do assert(what(f.bar[s])==what(b.bar[s]),p.class.."/"..p.spec.." own things on "..s..": "..what(f.bar[s])) end
    assert(f.list[1].name=="Mine" and f.list[2].name=="Mine2",p.class.."/"..p.spec.." own macros")
    end
end end
-- Mark of the Wild: 9 in every specialization, without one and at every level.
if not parts or part==1 then
    for _,p in ipairs(X.profiles) do if p.client==client and p.class=="DRUID" and not p.starter then
        for _,spec in ipairs(client=="Retail" and {p.spec,1447} or {p.spec}) do for _,level in ipairs({10,40,80}) do
            local f,B,K=start(p,level,true,spec)
            local listed for _,s in ipairs(f.spells) do listed=listed or s.name=="Mark of the Wild" end
            if not listed then f.spells[#f.spells+1]=spell(1126,"Mark of the Wild") end
            run(K)
            assert(holds(B,f,11,1126) and (f.bar[11].kind=="macro")==(client=="Forever"),spec.." level "..level.."\n"..show(copy(f.bar)))
        end end
    end end
end
for i=1,math.min(#wrong,25) do io.stderr:write(wrong[i],"\n") end
print(("roles %s: %d cases, %d of %d keys right (%.2f %%), %d of them empty on purpose"):format(client,cases,right,total,100*right/total,empty))
if refused>0 then print("refused without a usable spell: "..refused) end
assert(#wrong==0,#wrong.." keys with another role")
