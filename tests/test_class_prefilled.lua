-- Zentrale #77, test.42: a real level 10 druid kept Mark of the Wild on Shift-F8. WoW copies the bars of the starter
-- specialization to the first real one, the receipts stayed behind, and the own copy counted as a foreign spell that is "there".
-- The other tests start with empty bars and one specialization. Here the bars are full: WoW's starter spells, racials,
-- role spells on wrong keys, copies of an earlier specialization. A learned role lies on its key all the same.
local client=ONLY and ONLY({"Retail","Forever"})[1] or "Forever"
local F=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=F.X
local copy,show,spell=X.copy,X.show,X.spell
local main={"1","2","3","6","7","Q","E"}
local cells={8,9,10,11,12,68,69,70,71,72,51,52,53,54,55,56,57,58}
local core={} for i,k in ipairs(main) do core[k]=i core["SHIFT-"..k]=60+i end
local slots={} for _,s in ipairs(cells) do slots[#slots+1]=s end for _,s in pairs(core) do slots[#slots+1]=s end table.sort(slots)
local function report(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local function start(p,level,spec)
    local f,B,K=F.start(client,p.class,level,nil,spec or p.spec)
    for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=12 end
    f.spells={}
    for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" then f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    return f,B,K
end
local function roles(f) local t={} for _,s in ipairs(slots) do local a=f.bar[s] t[s]=a and (a.name or a.id) or false end return t end
local function differ(want,got,skip)
    local n,text=0,{}
    for _,s in ipairs(slots) do if not (skip and skip[s]) and want[s]~=got[s] then n=n+1 text[#text+1]=s.." wants "..tostring(want[s]).." has "..tostring(got[s]) end end
    return n,table.concat(text,"\n")
end
local total,cases=0,0
for _,p in ipairs(X.profiles) do if p.client==client and p.spec~=1447 then
    for _,level in ipairs(client=="Retail" and {10,80} or {10,60}) do
        local who=p.class.."/"..p.spec.."/"..level
        local a,_,A=start(p,level) assert(A.Automatic(),report(A))
        local want=roles(a)
        -- Every role spell one key further, racials on 8, 9 and 0, one more copy on bar 4.
        local f,B,K=start(p,level)
        local list={} for _,s in ipairs(slots) do local v=a.bar[s] if v and v.kind=="spell" then list[#list+1]={s,v} end end
        for i,e in ipairs(list) do local to=list[i%#list+1][1] if to~=e[1] then f.bar[to]={kind="spell",id=e[2].id} end end
        for i,s in ipairs({10,11,12}) do f.bar[s]={kind="spell",id=990000+i} f.spells[#f.spells+1]=spell(990000+i,"Racial "..i) end
        if list[1] then f.bar[36]={kind="spell",id=list[1][2].id} end
        local before=show(copy(f.bar))
        assert(K.Automatic(),who.."\n"..report(K))
        -- The click leaves no foreign spell on the rows, also where the role has no learned spell, and names each one (zentrale #80).
        for i=1,3 do assert(report(K):find("Racial "..i,1,true),who.." silent about racial "..i.."\n"..report(K)) end
        local n,text=differ(want,roles(f))
        assert(n==0,who.."\n"..text)
        assert(not list[1] or f.bar[36] and f.bar[36].id==list[1][2].id,who.." copy on bar 4")
        local writes=f.writes f.rest()
        f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait()
        assert(K.Automatic() and f.writes==writes,who.." again")
        assert(K.Undo() and show(copy(f.bar))==before,who.." undo\n"..before.."\n--\n"..show(copy(f.bar)))
        total=total+#slots cases=cases+1
    end
end end
-- Items and macros make room for the role with the click and are named, also with the role spell elsewhere on the bars.
do
    local p for _,x in ipairs(X.profiles) do if x.client==client and x.class=="DRUID" and x.spec==(client=="Retail" and 103 or 2) then p=x end end
    local f,B,K=start(p,60)
    local motw=client=="Retail" and 1126 or nil
    for _,s in ipairs(f.spells) do if s.name=="Mark of the Wild" then motw=s.spellID end end
    f.items[7]=1 f.bar[11],f.bar[68]={kind="item",id=7},{kind="spell",id=motw}
    f.list={{name="Mine",icon=1,body="/say mine"}} f.bar[12]={kind="macro",id=121,name="Mine"}
    assert(K.Automatic(),report(K))
    assert(f.bar[11] and B.SpellName(f.bar[11].id)=="Mark of the Wild" or f.bar[11] and f.bar[11].kind~="item" and client=="Forever",report(K).."\n"..show(copy(f.bar)))
    assert(not (f.bar[12] and f.bar[12].name=="Mine") and report(K):find("Item 7",1,true) and report(K):find("Mine",1,true) and f.list[1].name=="Mine",report(K))
end
-- The character of the report: starter specialization first, its spare copy on Shift-F8, then level 10.
if client=="Retail" then
    local base for _,x in ipairs(X.profiles) do if x.client==client and x.class=="DRUID" and x.spec==103 then base=x end end
    local row={} for k,v in pairs(base) do row[k]=v end row.spec,row.role=1447,"DAMAGER" X.profiles[#X.profiles+1]=row
    local f,B,K=start(row,9,1447)
    f.spells={spell(5176,"Wrath"),spell(8921,"Moonfire"),spell(8936,"Regrowth"),spell(5221,"Shred"),spell(33917,"Mangle"),spell(22568,"Ferocious Bite"),
        spell(1850,"Dash"),spell(6795,"Growl"),spell(22812,"Barkskin"),spell(339,"Entangling Roots"),spell(1126,"Mark of the Wild"),spell(990001,"Racial 1"),spell(990002,"Racial 2")}
    f.bar[4],f.bar[5],f.bar[11],f.bar[12]={kind="spell",id=1850},{kind="spell",id=8936},{kind="spell",id=990001},{kind="spell",id=990002}
    assert(K.Automatic(),report(K))
    -- As test.41 left it: the buff on the next free slot, Barkskin on Shift-3, the heal macro on 3.
    local state=B.state
    for _,s in ipairs({3,10,11,63,68}) do f.bar[s]=nil state.managed[s]=nil state.keypad.supply["grid:"..s]=nil end
    local heal,body for i,m in ipairs(f.list) do if m.name=="NRFHeal1" then heal,body=120+i,m.body end end
    if not heal then
        body="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Regrowth"
        f.list[#f.list+1]={name="NRFHeal1",icon=1,body=body} heal=120+#f.list
    end
    f.bar[3]={kind="macro",id=heal,name="NRFHeal1"}
    state.managed[3]={kind="macro",id=heal,name="NRFHeal1",key="3",category="heal",spell="Regrowth",healBody=body}
    f.event("UPDATE_MACROS")
    f.bar[4],f.bar[5],f.bar[11]={kind="spell",id=1850},{kind="spell",id=8936},{kind="spell",id=990001}
    state.managed[4],state.managed[5]=nil,nil
    f.bar[63]={kind="spell",id=22812} state.managed[63]={kind="spell",id=22812,name="Barkskin",key="SHIFT-3",category="def"}
    f.bar[68]={kind="spell",id=1126} state.keypad.supply["util:1126"]={slot=68,key="SHIFT-8",kind="spell",id=1126}
    -- Level 10: the client copies the bars, then reports the specialization.
    f.level=10 f.spells[#f.spells+1]=spell(1822,"Rake") f.spells[#f.spells+1]=spell(1079,"Rip") f.spells[#f.spells+1]=spell(213764,"Swipe")
    f.spec=103 f.N.RotationStore.SetSpecKey(103)
    f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.wait() f.wait()
    local function check(when)
        assert(f.bar[11] and f.bar[11].id==1126 and not f.bar[68],when..": Mark of the Wild\n"..show(copy(f.bar)).."\n"..report(K))
        assert(f.bar[3] and f.bar[3].id==22812 and f.bar[5] and f.bar[5].id==1850 and not f.bar[4] and not f.bar[63],when..": 3, 6 and 7\n"..show(copy(f.bar)))
    end
    assert(K.Automatic(),report(K)) check("Automatic")
    local writes=f.writes
    f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() assert(K.Automatic() and f.writes==writes) check("again")
end
print(("prefilled bars %s: %d cases, %d keys right"):format(client,cases,total))
