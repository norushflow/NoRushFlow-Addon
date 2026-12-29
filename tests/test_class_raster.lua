-- Zentrale #80 (8113140990, 8113149298): the cleaned grid. Counter-cases of the class card chat, taken over with two steps of undo.
-- luajit tests/run.lua <Retail|Forever> tests/test_class_raster.lua <fall> [teil] [teile]
-- Faelle: leisten formen niedrig rueck still kampf modus sonder. Wechsel der Spezialisierung: test_class_wechsel.lua
-- Kern: gleiche Figur einmal mit leeren und einmal mit voll belegten Leisten. Nach "Automatisch" muessen Leiste 1 bis 3 gleich aussehen.
local client=ONLY({"Retail","Forever"})[1]
local case,part,parts=arg[1] or "leisten",tonumber(arg[2] or 1),tonumber(arg[3] or 1)
local F=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=F.X local spell=X.spell
local retail,top=client=="Retail",client=="Retail" and 80 or 60
local bad,said=0,{}
local function fail(kind,text) bad=bad+1 said[kind]=(said[kind] or 0)+1 if said[kind]<=6 then print("FEHLER "..kind.."  "..text) end end
local function profile(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local managed={} for s=1,12 do managed[s]=true managed[48+s]=true managed[60+s]=true end
local cat,bear={},{} for s=73,84 do cat[s]=true end for s=97,108 do bear[s]=true end

local function start(p,level,spec)
    local f,B,K=F.start(client,p.class,level,nil,spec or p.spec) f.B,f.K=B,K
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.spells={} for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" then f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    -- Names of spells the character does not know (any more), like the client has them.
    local info=f.env.C_Spell.GetSpellInfo
    f.env.C_Spell.GetSpellInfo=function(id) if type(id)=="number" and id>=990000 and id<991000 then return {name="Alt"..(id-990000),spellID=id} end return info(id) end
    local name=f.env.C_Spell.GetSpellName
    f.env.C_Spell.GetSpellName=function(id) if type(id)=="number" and id>=990000 and id<991000 then return "Alt"..(id-990000) end if name then return name(id) end local i=f.env.C_Spell.GetSpellInfo(id) return i and i.name end
    if not retail and p.class=="DRUID" then
        f.env.GetNumShapeshiftForms=function() return f.level>=20 and 2 or f.level>=10 and 1 or 0 end
        f.env.C_ActionBar.GetBonusBarIndex=function() return ({[0]=0,9,7})[f.shape or 0] end
    end
    return f,B,K
end
local function visit(f) -- Forever only knows a form page once the player was in it.
    if retail or f.class~="DRUID" then return end
    for i=1,f.env.GetNumShapeshiftForms() do f.form(i) f.tell("UPDATE_SHAPESHIFT_FORM") f.wait() end
    f.form(0) f.tell("UPDATE_SHAPESHIFT_FORM") f.wait()
end
local function word(a) return a and (a.kind or "macro")..":"..tostring(a.name or a.id) or "-" end
local function shot(f) local t={} for s=1,180 do t[s]=word(f.bar[s]) end return t end
-- Own sequence and class macros are numbered as they are created. The text decides.
local function role(f,s) local a=f.bar[s] if a and (a.kind or "macro")=="macro" then for _,m in ipairs(f.list) do if m.name==a.name then return "macro:"..(a.name:match("^NRFRot") and "Folge" or m.body) end end end return word(a) end
local function rows(p) return table.concat(p and p.rows or {},"\n") end
local function report(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local kinds={"spell","macro","item"}
local tag,most="Mein",20 -- A character has room for 30 macros, the addon needs some of them.
local function seed(f,s,kind)
    if kind=="spell" then f.bar[s]={kind="spell",id=990000+s} return "Alt"..s
    elseif kind=="item" then f.items[5000+s]=1 f.bar[s]={kind="item",id=5000+s} return "Item "..(5000+s) end
    local name=tag..s f.list[#f.list+1]={name=name,icon=1,body="/say "..s} f.bar[s]={kind="macro",id=120+#f.list,name=name} return name
end
local function fill(f,set,round,skip) -- Three rounds: every slot once with an old spell, an own macro and an item.
    local names={} for s=1,180 do if set[s] and not (skip and skip[s]) then local kind=kinds[(s+round)%3+1]
        if kind=="macro" and (#f.list>=most or not managed[s] and not (s>=73 and s<=108) and s%12~=1) then kind="item" end names[s]=seed(f,s,kind) end end
    assert(#f.list<=30,"too many macros in the model") return names
end
local bar4={} for s=25,36 do bar4[s]=true end
local rest={} for s=13,24 do rest[s]=true end for s=37,48 do rest[s]=true end for s=145,150 do rest[s]=true end
local function merge(...) local t={} for _,set in ipairs({...}) do for k,v in pairs(set) do t[k]=v end end return t end
local function mine(f) local t={} for _,m in ipairs(f.list) do if m.name:find("^Mein") then t[#t+1]=m.name.."="..m.body end end table.sort(t) return table.concat(t,"|") end
local function where(f,s) local L=f.B.labels or {} return s>=73 and s<=84 and L.catPage or s>=97 and s<=108 and L.bearPage or nil end
local function line(text,name) for l in text:gmatch("[^\n]+") do local from,to=l:find(name,1,true) while from do if not l:sub(to+1,to+1):match("%d") then return l end from,to=l:find(name,to+1,true) end end end
-- Everything that left its slot has to be in the list that was shown before, for a form with the name of the form.
local function named(f,who,names,before,text)
    for s,name in pairs(names) do if word(f.bar[s])~=before[s] then
        local l=line(text,name)
        if not l then fail("VORSCHAU",who.." Platz "..s..": "..name.." verschwindet ungenannt")
        elseif where(f,s) and not l:find(where(f,s),1,true) then fail("VORSCHAU-GESTALT",who.." Platz "..s..": Gestalt fehlt in: "..l) end
    end end
end
local function clean(f,who,set,want,before,skip)
    for s in pairs(set) do if not (skip and skip[s]) and role(f,s)~=want[s] then
        fail(before and word(f.bar[s])==before[s] and "LIEGT NOCH" or "ANDERS",who.." Platz "..s..": soll "..want[s]..", ist "..role(f,s)) end end
end
local function click(f,who,names) -- Preview, then exactly this list.
    local before,writes=shot(f),f.writes
    local p,why=f.K.Preview() if not p then fail("ABLAUF",who.." keine Vorschau: "..tostring(why)) return before end
    if f.writes~=writes or table.concat(shot(f))~=table.concat(before) then fail("ABLAUF",who.." Vorschau aendert Leisten") end
    local text=rows(p) local ok=f.K.Confirm() if not ok then fail("ABLAUF",who.." "..report(f.K)) end
    if names then named(f,who,names,before,text) end
    return before
end
local function same(f,who,kind,before,skip) local now=shot(f) for s=1,180 do if now[s]~=before[s] and not (skip and skip[s]) then fail(kind,who.." Platz "..s..": vorher "..before[s]..", jetzt "..now[s]) end end end
local function run(who,p,level,round,set,skip)
    local a=start(p,level) assert(a.K.Automatic(),who.."\n"..report(a.K)) visit(a) a.K.Automatic()
    local want={} for s=1,180 do want[s]=role(a,s) end
    local f,B,K=start(p,level)
    if not retail and p.class=="DRUID" then K.Automatic() visit(f) K.Undo() for s in pairs(f.bar) do f.bar[s]=nil end end
    local names=fill(f,merge(set,bar4,rest),round,skip) local own,items=mine(f),f.clone(f.items)
    local before=click(f,who,names)
    clean(f,who,set,want,before,skip)
    for s in pairs(merge(bar4,rest)) do if word(f.bar[s])~=before[s] then fail("LEISTE 4/ANDERE",who.." Platz "..s..": "..before[s].." -> "..word(f.bar[s])) end end
    if mine(f)~=own then fail("MAKRO",who.." eigenes Makro geloescht oder geaendert") end
    for id,n in pairs(items) do if f.items[id]~=n then fail("GEGENSTAND",who.." "..id) end end
    local writes=f.writes K.Automatic() if f.writes~=writes then fail("ZWEITER KLICK",who.." schreibt noch einmal") end
    K.Undo() same(f,who,"RUECKGAENGIG",before) if mine(f)~=own then fail("MAKRO",who.." nach Rueckgaengig") end
    return f
end
-- 49 and 50 (F, G): own macros stay today by decision #52. Listed apart in "sonder".
local FG={[49]=true,[50]=true}
local done=0
if case=="leisten" then
    local n=0 for _,p in ipairs(X.profiles) do if p.client==client and p.spec~=1447 then n=n+1 if n%parts==part-1 then
        for round=0,2 do run(p.class.."/"..p.spec.."/R"..round,p,top,round,managed,FG) done=done+1 end end end end
elseif case=="formen" or case=="niedrig" then
    for _,spec in ipairs(retail and {102,103,104,105} or {1,2,3}) do for _,level in ipairs(case=="formen" and {top} or {10,12,20}) do for round=0,2 do
        local set=merge(managed,bear,(retail or level>=20) and cat or {})
        run("DRUID/"..spec.."/"..level.."/R"..round,profile("DRUID",spec),level,round,set,FG) done=done+1 end end end
    if not retail then -- The cat page nobody has seen yet (the bear page is known from the start): not guessed, not cleared by the visit, cleared by the next click.
        local f=start(profile("DRUID",2),20) local names=fill(f,cat,0) local b=shot(f) f.K.Automatic()
        for s in pairs(names) do if word(f.bar[s])~=b[s] then fail("UNGESEHEN","Platz "..s..": "..b[s].." -> "..word(f.bar[s])) end end
        visit(f) for s in pairs(names) do if word(f.bar[s])~=b[s] then fail("STILL","Gestaltwechsel Platz "..s..": "..b[s].." -> "..word(f.bar[s])) end end
        click(f,"nach Besuch",names) for s in pairs(names) do if word(f.bar[s])==b[s] then fail("LIEGT NOCH","nach Besuch Platz "..s.." "..names[s]) end end done=done+1
    end
elseif case=="rueck" then
    for _,c in ipairs(retail and {{"DRUID",103},{"MAGE",64},{"WARRIOR",71}} or {{"DRUID",2},{"MAGE",3},{"WARRIOR",1}}) do for round=0,2 do
        local p,who=profile(unpack(c)),c[1].."/R"..round
        local f=start(p,top) if not retail and c[1]=="DRUID" then f.K.Automatic() visit(f) f.K.Undo() for s in pairs(f.bar) do f.bar[s]=nil end end
        local set=merge(managed,c[1]=="DRUID" and merge(cat,bear) or {}) fill(f,set,round,FG) local first=shot(f)
        click(f,who) local after=shot(f)
        -- Something own on a filled and on an empty slot, one own action taken off. Second click.
        local full,empty for s in pairs(set) do if not FG[s] then if f.bar[s] and s<=12 then full=math.max(full or 0,s) elseif not f.bar[s] and s>12 then empty=math.max(empty or 0,s) end end end
        local names={} for _,s in ipairs({full,empty}) do names[s]=seed(f,s,"macro") f.list[#f.list].name="Neu"..s f.bar[s].name="Neu"..s names[s]="Neu"..s f.event("ACTIONBAR_SLOT_CHANGED",s) end
        local between=shot(f) click(f,who.." zweiter Klick",names)
        for s in pairs(names) do if word(f.bar[s])~=after[s] then fail("LIEGT NOCH",who.." zweiter Klick Platz "..s.." "..word(f.bar[s])) end end
        -- Undo: exactly the bars from before the last click. A second undo takes back the click before, what was put by hand stays.
        f.K.Undo() same(f,who.." nach zwei Klicks","RUECKGAENGIG 1",between)
        local want=f.clone(first) for s in pairs(names) do want[s]=between[s] end
        f.K.Undo() same(f,who.." zweites Rueckgaengig","RUECKGAENGIG 2",want)
        if f.K.CanUndo() then fail("RUECKGAENGIG 3",who.." bietet noch einen Schritt an") end
        -- Undo right after the click with something own put down since: that stays.
        local g=start(p,top) fill(g,managed,round,FG) local b=shot(g) click(g,who)
        local slot for s in pairs(managed) do if not FG[s] and not g.bar[s] then slot=math.max(slot or 0,s) end end
        if slot then g.items[7]=1 g.bar[slot]={kind="item",id=7} g.event("ACTIONBAR_SLOT_CHANGED",slot) b[slot]="item:7" end
        g.K.Undo() same(g,who.." eigenes nach dem Klick","RUECKGAENGIG HAND",b)
        -- WoW refuses to place: nothing is lost.
        local h=start(p,top) fill(h,managed,round,FG) b=shot(h) h.K.Preview() h.rejectPlace=true h.K.Confirm() h.rejectPlace=nil h.K.Undo() same(h,who.." Ablegen verweigert","ROLLBACK",b)
        done=done+1 end end
elseif case=="still" then
    for _,c in ipairs(retail and {{"DRUID",103},{"PRIEST",256},{"ROGUE",259}} or {{"DRUID",2},{"PRIEST",1},{"ROGUE",1}}) do for _,used in ipairs({true,false}) do for round=0,2 do
        local p,who=profile(unpack(c)),c[1]..(used and " benutzt" or " nie benutzt").."/R"..round
        local f=start(p,20) if used then assert(f.K.Automatic(),report(f.K)) visit(f) end
        local set=merge(managed,bar4,c[1]=="DRUID" and merge(cat,bear) or {}) fill(f,set,round,FG)
        for s in pairs(set) do if not FG[s] then f.event("ACTIONBAR_SLOT_CHANGED",s) end end
        local b=shot(f) f.rest()
        local function step(what) f.wait() for s in pairs(set) do if not FG[s] and word(f.bar[s])~=b[s] then fail("STILL",who.." "..what.." Platz "..s..": "..b[s].." -> "..word(f.bar[s])) end end end
        f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") step("Login")
        f.tell("PLAYER_TALENT_UPDATE") f.tell("TRAIT_CONFIG_UPDATED") step("Talent")
        table.remove(f.spells) f.tell("SPELLS_CHANGED") step("verlernt")
        f.combat=true f.level=21 for _,s in ipairs(p.spells) do if s.level==21 or s.level==22 then f.learn(s.id,s.name,s.rank>0 and s.rank or nil) end end
        f.tell("PLAYER_LEVEL_UP",21) f.tell("SPELLS_CHANGED") step("Stufe im Kampf") f.combat=false f.tell("PLAYER_REGEN_ENABLED") step("Kampfende")
        if c[1]=="DRUID" then for i=1,2 do f.form(i) f.tell("UPDATE_SHAPESHIFT_FORM") f.tell("UPDATE_BONUS_ACTIONBAR") step("Gestalt "..i) end f.form(0) f.tell("UPDATE_SHAPESHIFT_FORM") step("Normalgestalt") end
        done=done+1 end end end
elseif case=="kampf" then
    local p=profile("DRUID",retail and 103 or 2) local f=start(p,top) fill(f,merge(managed,cat,bear,bar4),1,FG) local b=shot(f)
    f.combat=true assert(not f.K.Automatic() and f.K.reason=="combat") f.tell("SPELLS_CHANGED") f.wait() same(f,"Klick im Kampf","KAMPF",b)
    -- Fight begins between preview and confirmation.
    f=start(p,top) fill(f,managed,1,FG) b=shot(f) f.K.Preview() f.combat=true f.K.Confirm() same(f,"Kampf nach Vorschau","KAMPF",b) f.combat=false
    -- Fight begins in the middle of clearing. Afterwards undo brings everything back.
    f=start(p,top) fill(f,managed,1,FG) b=shot(f) f.K.Preview() local pick,n=f.env.PickupAction,0
    f.env.PickupAction=function(s) n=n+1 if n==6 then f.combat=true end if f.combat then return end return pick(s) end
    f.K.Confirm() if n<6 then fail("ABLAUF","Kampf mitten im Raeumen nicht erreicht: "..n) end f.combat=false f.env.PickupAction=pick f.K.wanted=nil f.K.Undo() same(f,"Kampf mitten im Raeumen","ROLLBACK",b) done=3
elseif case=="modus" then
    for _,c in ipairs(retail and {{"DRUID",103},{"MAGE",64}} or {{"DRUID",2},{"MAGE",3}}) do for round=0,2 do
        local f,B,K=start(profile(unpack(c)),top) fill(f,merge(managed,bar4,rest,cat,bear),round) local b=shot(f)
        B.state.enabled,B.state.profile=true,nil
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","SPELLS_CHANGED","PLAYER_TALENT_UPDATE"}) do f.tell(e) f.wait() end
        same(f,c[1].." Standardmodus Ereignisse","MODUS",b)
        B.Preview() B.Confirm(true) f.wait() same(f,c[1].." Standardmodus bestaetigt","MODUS",b)
        done=done+1 end end
elseif case=="sonder" then
    local p=profile("DRUID",retail and 103 or 2)
    local function try(what,slot,put,before)
        local f=start(p,top) if before then before(f) end put(f,slot) local b=shot(f) local plan=f.K.Preview() local text=rows(plan) f.K.Confirm() local gone=word(f.bar[slot])~=b[slot]
        f.K.Undo() print("SONDER",what,"nach Klick "..(gone and "weg" or "liegt noch"),"nach Rueckgaengig "..(word(f.bar[slot])==b[slot] and "wieder da" or "VERLOREN: "..word(f.bar[slot])),
            "genannt: "..tostring(line(text,b[slot]:match("^(%w+):").." "..b[slot]:match(":(.*)$")) or line(text,"Mein"..slot) or line(text,"Alt"..slot) or line(text,"Item "..slot) or "nein")) done=done+1
    end
    try("eigenes Makro auf F",49,function(f,s) seed(f,s,"macro") end)
    try("Gegenstand auf F",49,function(f,s) seed(f,s,"item") end)
    try("eigenes Makro auf G",50,function(f,s) seed(f,s,"macro") end)
    try("eigenes Reittier auf X",59,function(f,s) f.bar[s]={kind="summonmount",id=6} end,function(f) f.env.C_MountJournal=f.env.C_MountJournal or {} f.env.C_MountJournal.GetMountInfoByID=function(id) if id==6 then return "Mount",990059 end end end)
    try("Flyout auf leerem Platz",72,function(f,s) f.bar[s]={kind="flyout",id=5} end)
    -- The client may refuse to pick up what is not learned or not in the bags any more. Then undo cannot bring it back.
    local function deaf(f) local pick=f.env.C_Spell.PickupSpell f.env.C_Spell.PickupSpell=function(id) if id>=990000 then return end return pick(id) end
        local item=f.env.C_Item.PickupItem f.env.C_Item.PickupItem=function(id) if (f.items[id] or 0)<1 then return end return item(id) end end
    try("verlernter Zauber, Client gibt ihn nicht her",72,function(f,s) seed(f,s,"spell") end,deaf)
    try("Gegenstand nicht mehr in der Tasche",72,function(f,s) seed(f,s,"item") f.items[5000+s]=nil end,deaf)
    try("vom Spieler gesperrter Platz",72,function(f,s) seed(f,s,"item") f.B.state.protected[s]=true end)
end
local list={} for k,n in pairs(said) do list[#list+1]=k.." "..n end table.sort(list)
print(client,case,part.."/"..parts,done.." Laeufe",bad==0 and "GRUEN" or "ROT: "..table.concat(list,", ")) assert(bad==0,bad.." Abweichungen")
