-- Zentrale #80, play test of 27.12.2026: change of specialization without a click, healers, Moonkin. Counter-cases of the class card chat.
-- luajit tests/run.lua <Retail|Forever> tests/test_class_wechsel.lua <fall>
-- Faelle: spez kampf neuladen zurueck rueckwechsel talentpunkt gleichstand undo still modus heiler mondkin bestand sonder
-- Spieltest vom 28.12.2026: login altschema pause spaet rolle warten
-- Kern: Nach dem Wechsel muessen Leiste 1 bis 3 aussehen wie bei einer neuen Figur dieser Spezialisierung nach "Automatisch".
local client=ONLY({"Retail","Forever"})[1]
local case,part,parts=arg[1] or "spez",tonumber(arg[2] or 1),tonumber(arg[3] or 1)
local F=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=F.X local spell=X.spell
local retail,top=client=="Retail",client=="Retail" and 80 or 60
local bad,said=0,{}
local function fail(kind,text) bad=bad+1 said[kind]=(said[kind] or 0)+1 if said[kind]<=6 then print("FEHLER "..kind.."  "..text) end end
local function profile(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local managed={} for s=1,12 do managed[s]=true managed[48+s]=true managed[60+s]=true end
local cat,bear={},{} for s=73,84 do cat[s]=true end for s=97,108 do bear[s]=true end

local function start(p,level,spec)
    local f,B,K=F.start(client,p.class,level,nil,spec or p.spec) f.B,f.K=B,K
    -- These cases are about the question itself. It only comes where the last version changed keys, so here every specialization counts as changed.
    B.gridBefore[B.gridVersion-1][p.class]=setmetatable(B.gridBefore[B.gridVersion-1][p.class] or {},{__index=function() return {} end})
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
local healer=retail and {[65]=true,[256]=true,[257]=true,[264]=true,[270]=true,[105]=true,[1468]=true} or {PALADIN1=true,PRIEST1=true,PRIEST2=true,SHAMAN3=true,DRUID3=true}
-- The same spell of another specialization can come back under its other number (Wrath, Judgment): the name decides.
local function back(f,who,kind,before,names) for s=1,180 do local a=f.bar[s] local now=word(a) local n=a and a.kind=="spell" and f.env.C_Spell.GetSpellName(a.id)
    if now~=before[s] and not (n and n==names[s]) then fail(kind,who.." Platz "..s..": vorher "..before[s]..", jetzt "..now) end end end
local function called(f) local t={} for s,a in pairs(f.bar) do if a.kind=="spell" then t[s]=f.env.C_Spell.GetSpellName(a.id) end end return t end
local function heals(p) return healer[p.spec] or healer[p.class..p.spec] or false end
local pairsOf=retail and {{"DRUID",103,105},{"DRUID",105,102},{"PALADIN",70,65},{"PRIEST",258,257},{"MAGE",62,64},{"WARRIOR",71,73}}
    or {{"DRUID",2,3},{"PALADIN",3,1},{"PRIEST",3,2},{"SHAMAN",2,3},{"MAGE",1,3}}
local function field(p) return merge(managed,retail and p.class=="DRUID" and merge(cat,bear) or {}) end
local function goal(p,level) local a=start(p,level) assert(a.K.Automatic(),report(a.K)) visit(a) a.K.Automatic() local t={} for s=1,180 do t[s]=role(a,s) end return t end
local function book(f,p,level) f.spells={} for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" then f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil) end end end
local function number(f) for _,a in pairs(f.bar) do for i,m in ipairs(f.list) do if a.name==m.name then a.id=120+i end end end end
-- Retail has own bars per specialization, WoW copies the old ones into a new one (seen in the game, pictures of 27.12.2026). Forever has one set.
-- order 1: bars, then specialization, then spells. 2: specialization first, the spells last and later. 3: spells first.
local function turn(f,p,level,order,bar,hold)
    if retail then f.bar=bar or f.clone(f.bar) end number(f)
    local function spec() f.spec=p.spec f.N.RotationStore.SetSpecKey(p.spec) f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.tell("ACTIVE_TALENT_GROUP_CHANGED") end
    if order==3 then book(f,p,level) f.tell("SPELLS_CHANGED") end
    if order==1 and retail then f.event("ACTIONBAR_SLOT_CHANGED",0) end
    spec()
    if order==2 then if not hold then f.wait() end if retail then f.event("ACTIONBAR_SLOT_CHANGED",0) end end
    if order~=3 then book(f,p,level) f.tell("SPELLS_CHANGED") end
    f.tell("PLAYER_TALENT_UPDATE") if not hold then f.wait() f.wait() end
end
-- The same character in a new session: what the client saves is handed over, everything else starts again.
local function relog(old,p,level)
    old.flushes=nil local g=start(p,level)
    for _,k in ipairs({"db","char"}) do for n in pairs(g.N[k]) do g.N[k][n]=nil end for n,v in pairs(old.N[k]) do g.N[k][n]=g.clone(v) end end
    g.bar,g.list,g.items=g.clone(old.bar),g.clone(old.list),g.clone(old.items) number(g)
    for k in pairs(g.B.state) do g.B.state[k]=nil end for k,v in pairs(old.B.state) do g.B.state[k]=g.clone(v) end
    g.asked=0 g.env.StaticPopupDialogs={} g.env.StaticPopup_Show=function(name) g.asked=g.asked+1 g.dialog,g.open=g.env.StaticPopupDialogs[name],true
        g.said=g.dialog.text return {IsShown=function() return g.open end,text={GetText=function() return g.said end},Hide=function() g.open=false end} end
    return g
end
local function login(g) g.tell("PLAYER_ENTERING_WORLD") g.tell("SPELLS_CHANGED") g.wait() g.wait() end
-- The saved state of the play test: specialization already right, bars from an older layout, almost no receipt left, nothing pending.
local function aged(f)
    local keypad=f.B.state.keypad keypad.matrix,keypad.built,keypad.first,keypad.resume=(f.B.gridVersion or 1)-1,nil,nil,nil
    for s in pairs(f.B.state.managed) do if s~=63 then f.B.state.managed[s]=nil end end
    f.N.char.rotationFollowV2=nil
end
local function foreign(f,round) -- Something own on four used and free places of bars 1 to 3, all of bar 4.
    local names,places={}, {2,10,12,54,56,63,68,72} for i,s in ipairs(places) do names[s]=seed(f,s,kinds[(i+round)%3+1]) f.event("ACTIONBAR_SLOT_CHANGED",s) end
    for s in pairs(bar4) do seed(f,s,s%2==0 and "item" or "spell") end return names
end
local function kept(f,who,own,items,b) -- Macros, items and bar 4 are never touched.
    if mine(f)~=own then fail("MAKRO",who.." eigenes Makro geloescht oder geaendert") end
    for id,n in pairs(items) do if f.items[id]~=n then fail("GEGENSTAND",who.." "..id) end end
    for s in pairs(merge(bar4,rest)) do if word(f.bar[s])~=b[s] then fail("LEISTE 4/ANDERE",who.." Platz "..s..": "..b[s].." -> "..word(f.bar[s])) end end
end
local function kindOnKey(f,s) local a=f.bar[s] if not a then return "-" end if (a.kind or "macro")~="macro" then return a.kind end
    for _,r in ipairs(f.N.ReadDPSSequences() or {}) do if r.key==a.name then return r.preset or r.templateKind or "?" end end return "fremdes Makro" end
if case=="spez" then
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) for _,level in ipairs({20,top}) do local want=goal(q,level) for order=1,3 do
        local who=c[1].." "..c[2].."->"..c[3].." L"..level.." Folge "..order
        local f=start(p,level) assert(f.K.Automatic(),report(f.K)) visit(f) foreign(f,order)
        local own,items,b=mine(f),f.clone(f.items),shot(f)
        turn(f,q,level,order) clean(f,who,field(q),want,b) kept(f,who,own,items,b)
        if f.K.CanUndo and not f.K.CanUndo() then fail("RUECKGAENGIG FEHLT",who) end
        done=done+1 end end end
elseif case=="kampf" then
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) local b=shot(f) local writes=f.writes
        f.combat=true turn(f,q,top,1) if f.writes~=writes then fail("KAMPF",who.." schreibt im Kampf") end same(f,who.." im Kampf","KAMPF",b)
        f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() f.wait() clean(f,who.." nach dem Kampf",field(q),want,b)
        -- The fight begins in the middle of it: nothing is lost, afterwards it is finished.
        f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) b=shot(f) local own=mine(f)
        local pick,n=f.env.PickupAction,0 f.env.PickupAction=function(s) n=n+1 if n==4 then f.combat=true end if f.combat then return end return pick(s) end
        turn(f,q,top,1) f.env.PickupAction=pick f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() f.wait()
        clean(f,who.." Kampf mittendrin",field(q),want,b) if mine(f)~=own then fail("MAKRO",who) end done=done+1 end
elseif case=="neuladen" then
    -- The layout dialog offers a reload right after the change. The bars still have to follow once after the login.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        for _,late in ipairs({false,true}) do local f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,2) local b=shot(f)
            turn(f,q,top,1,nil,true) f.flushes=nil local old=f
            local g=start(q,top) -- Same saved data, new session: tables of the account and the character are handed over as the client does.
            for k in pairs(g.N.db) do g.N.db[k]=nil end for k,v in pairs(old.N.db) do g.N.db[k]=g.clone(v) end
            for k in pairs(g.N.char) do g.N.char[k]=nil end for k,v in pairs(old.N.char) do g.N.char[k]=g.clone(v) end
            g.bar,g.list,g.items=g.clone(old.bar),g.clone(old.list),g.clone(old.items) number(g)
            for k in pairs(g.B.state) do g.B.state[k]=nil end for k,v in pairs(old.B.state) do g.B.state[k]=g.clone(v) end
            if late then g.spells={} g.tell("PLAYER_ENTERING_WORLD") g.wait() book(g,q,top) else g.tell("PLAYER_ENTERING_WORLD") end
            g.tell("SPELLS_CHANGED") g.wait() g.wait() clean(g,who..(late and " Zauberbuch spaet" or ""),field(q),want,b) done=done+1 end end
elseif case=="zurueck" then
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local who=c[1].." "..c[2].."->"..c[3].."->"..c[2]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) f.K.Automatic() local first={} for s=1,180 do first[s]=role(f,s) end local old=f.clone(f.bar)
        turn(f,q,top,1) local there=f.clone(f.bar) turn(f,p,top,1,old) for s in pairs(field(p)) do if role(f,s)~=first[s] then fail("ZURUECK",who.." Platz "..s..": "..first[s].." -> "..role(f,s)) end end
        local writes=f.writes turn(f,q,top,1,there) if retail and f.writes~=writes then fail("ZURUECK",who.." bekannte Leisten werden neu geschrieben") end done=done+1 end
elseif case=="rueckwechsel" then
    -- 27.12.2026: "Ja, raeumen". Something own put down in a known specialization leaves bars 1 to 3 when the player comes back.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(p,top),c[1].." "..c[2].."->"..c[3].."->"..c[2]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) f.K.Automatic() foreign(f,1) local old,own,items=f.clone(f.bar),mine(f),f.clone(f.items)
        turn(f,q,top,1) if retail then f.bar=old end number(f) local b,n=shot(f),called(f) turn(f,p,top,1,f.bar)
        clean(f,who,field(p),want,b) kept(f,who,own,items,b)
        f.K.Undo() back(f,who.." Rueckgaengig","RUECKGAENGIG",b,n)
        -- Bars the player took back with undo stay like that on the next visit. Retail only, Forever has one set of bars.
        if retail then local mineAgain=f.clone(f.bar) turn(f,q,top,1) f.bar=mineAgain number(f) b,n=shot(f),called(f) turn(f,p,top,1,f.bar) back(f,who.." nach Rueckgaengig wieder da","NACH RUECKGAENGIG",b,n) end
        done=done+1 end
elseif case=="talentpunkt" then
    -- 27.12.2026: "Ja, umbauen". Forever: a talent point that moves the main tree counts as a change. A point that does not, changes nothing.
    if not retail then for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) for _,level in ipairs({20,top}) do local want,who=goal(q,level),c[1].." "..c[2].."->"..c[3].." L"..level
        local function begin() local f=start(p,level) assert(f.K.Automatic()) visit(f) foreign(f,1) return f,shot(f),called(f),mine(f),f.clone(f.items) end
        local function point(f,x) f.spec=x.spec f.N.RotationStore.SetSpecKey(x.spec) book(f,x,level) f.tell("CHARACTER_POINTS_CHANGED",-1) f.tell("PLAYER_TALENT_UPDATE") f.tell("SPELLS_CHANGED") end
        local f,b,n,own,items=begin() point(f,p) f.wait() for s in pairs(merge(managed,bar4)) do if b[s]:find("99%d%d%d%d") or b[s]:find("Mein") or b[s]:find("item:") then if word(f.bar[s])~=b[s] then fail("STILL",who.." Punkt im selben Baum, Platz "..s) end end end
        f,b,n,own,items=begin() point(f,q) f.wait() f.wait() clean(f,who,field(q),want,b) kept(f,who,own,items,b)
        f.K.Undo() back(f,who.." Rueckgaengig","RUECKGAENGIG",b,n)
        f,b=begin() f.combat=true point(f,q) f.wait() same(f,who.." im Kampf","KAMPF",b) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() f.wait() clean(f,who.." nach dem Kampf",field(q),want,b)
        done=done+1 end end end
elseif case=="gleichstand" then
    -- Forever, the real way to read the main tree: points per tree, from both sources. Equal points, no points and data that comes late are no change.
    if not retail then for _,source in ipairs({"traits","tabs"}) do for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),source.." "..c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) local points={0,0,0} points[p.spec]=10
        f.env.GetPrimaryTalentTree=function() end
        if source=="tabs" then f.env.C_Traits=nil f.env.GetTalentTabInfo=function(i) return "Tree"..i,1,points and points[i] end
        else
            f.env.C_ClassTalents={GetActiveConfigID=function() return 7 end}
            f.env.C_Traits={GetConfigInfo=function() return {treeIDs={9}} end,ConfigHasStagedChanges=function() return f.staged==true end,
                GetGroupDisplayInfoByTreeID=function() return {{groupID=31,displayName="A"},{groupID=32,displayName="B"},{groupID=33,displayName="C"}} end,
                GetGroupCurrencyInfo=function() local t={} for i=1,3 do t[i]={traitNodeGroupID=30+i,currencyInfos={{spent=points and points[i]}}} end return t end}
        end
        local Store=f.N.RotationStore assert(Store.Spec()==p.spec,who) assert(f.K.Automatic(),report(f.K)) foreign(f,1) local b,n=shot(f),called(f)
        local function tell() f.tell("CHARACTER_POINTS_CHANGED",-1) f.tell("PLAYER_TALENT_UPDATE") f.tell("SPELLS_CHANGED") f.wait() f.wait() end
        local function quiet(what) for s in pairs(merge(managed,bar4)) do if (b[s]:find("99%d%d%d%d") or b[s]:find("Mein") or b[s]:find("item:")) and word(f.bar[s])~=b[s] then fail("STILL",who.." "..what..", Platz "..s) end end end
        points[q.spec]=10 tell() quiet("Gleichstand") assert(Store.Spec()==p.spec,who.." the tree of the bars wins a tie")
        f.tell("PLAYER_ENTERING_WORLD") f.wait() quiet("Login bei Gleichstand")
        local kept=points points=nil tell() quiet("Talente noch nicht geladen") points={0,0,0} tell() quiet("alle Punkte zurueck") points=kept tell() quiet("wieder da")
        if source=="traits" then points[q.spec]=11 f.staged=true tell() quiet("noch nicht bestaetigt") f.staged=nil end
        points[q.spec]=11 Store.SetSpecKey(q.spec) f.spec=q.spec book(f,q,top) tell() clean(f,who,field(q),want,b)
        f.K.Undo() back(f,who.." Rueckgaengig","RUECKGAENGIG",b,n)
        -- The very first point: there was no tree before.
        local g=start(p,top) local tree g.env.GetPrimaryTalentTree=function() return tree end g.env.GetTalentTabInfo=function(i) return "Tree"..i,1,0 end
        assert(g.N.RotationStore.Spec()=="none") g.N.RotationStore.SetSpecKey("none") assert(g.K.Automatic(),report(g.K)) foreign(g,1) f,b=g,shot(g)
        tree=q.spec Store=g.N.RotationStore Store.SetSpecKey(tree) tell() quiet("erster Punkt") done=done+1 end end end
elseif case=="undo" then
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local who=c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) local b,n=shot(f),called(f)
        turn(f,q,top,1) f.K.Undo() back(f,who,"RUECKGAENGIG",b,n)
        for _,e in ipairs({"PLAYER_ENTERING_WORLD","SPELLS_CHANGED","PLAYER_TALENT_UPDATE"}) do f.tell(e) f.wait() end back(f,who.." Ereignisse danach","NACH RUECKGAENGIG",b,n)
        done=done+1 end
elseif case=="still" then
    -- Without a change of specialization nothing of the player moves.
    for _,c in ipairs(pairsOf) do local p,who=profile(c[1],c[2]),c[1].." "..c[2]
        local f=start(p,20) assert(f.K.Automatic()) visit(f) local names=foreign(f,1) local b=shot(f) f.rest()
        local function step(what) f.wait() for s in pairs(merge(names,bar4)) do if word(f.bar[s])~=b[s] then fail("STILL",who.." "..what.." Platz "..s..": "..b[s].." -> "..word(f.bar[s])) end end end
        f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") step("Login")
        f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.tell("ACTIVE_TALENT_GROUP_CHANGED") step("Meldung ohne Wechsel")
        f.tell("PLAYER_SPECIALIZATION_CHANGED","party1") step("Wechsel eines Mitspielers")
        f.tell("PLAYER_TALENT_UPDATE") f.tell("TRAIT_CONFIG_UPDATED") step("Talent")
        f.level=22 book(f,p,22) f.tell("PLAYER_LEVEL_UP",22) f.tell("SPELLS_CHANGED") step("Stufe") done=done+1 end
    -- A character who never used the keypad stays as it is, also with a change.
    for _,c in ipairs(pairsOf) do local f=start(profile(c[1],c[2]),top) fill(f,managed,1) local b=shot(f) turn(f,profile(c[1],c[3]),top,1) same(f,c[1].." Keypad nie benutzt","STILL",b) done=done+1 end
elseif case=="modus" then
    for _,c in ipairs(pairsOf) do local f,B=start(profile(c[1],c[2]),top) fill(f,merge(managed,bar4,rest),1) B.state.enabled,B.state.profile=true,nil
        local b=shot(f) turn(f,profile(c[1],c[3]),top,1) same(f,c[1].." Standardmodus","MODUS",b) done=done+1 end
elseif case=="heiler" then
    for _,p in ipairs(X.profiles) do if p.client==client and p.spec~=1447 then for _,level in ipairs({10,20,top}) do
        local who=p.class.."/"..p.spec.."/"..level local f=start(p,level) assert(f.K.Automatic(),who) local F1,G1=kindOnKey(f,49),kindOnKey(f,50) local drafts=f.N.RotationDrafts()
        if heals(p) then
            local early=not retail and p.class=="DRUID" and level<20
            if drafts.heal and not early and G1~="heal" then fail("G OHNE HEILUNG",who..": F "..F1..", G "..G1) end
            if early and (F1~="bear" or G1~="caster") then fail("BAER/ZAUBER",who..": F "..F1..", G "..G1) end
            if F1=="heal" then fail("F HEILT",who) end
            if drafts.damage and not early and F1~="damage" then fail("F OHNE SCHADEN",who..": "..F1) end
        elseif G1=="heal" or F1=="heal" then fail("HEILUNG BEI NICHTHEILER",who) end
        done=done+1 end end end
elseif case=="mondkin" then
    if retail then for _,spec in ipairs({102,103,104,105}) do for _,level in ipairs({10,20,top}) do local p=profile("DRUID",spec) local who="Mondkin "..spec.."/"..level local f=start(p,level)
        -- Moonkin Form is known, its page is 10 (offset 4).
        f.env.GetNumShapeshiftForms=function() return 3 end f.env.GetShapeshiftFormInfo=function(i) return 1,f.shape==i,true,({5487,768,24858})[i] end
        assert(f.K.Automatic(),who) local caster=spec==102 or spec==105
        for i=1,12 do local s=108+i local want
            if caster or i>=8 then want=role(f,i) else want=({[1]="Wrath",[2]="Starfire"})[i] end
            if caster or i>=8 then if role(f,s)~=want then fail("MONDKIN",who.." Platz "..i..": soll "..want..", ist "..role(f,s)) end
            else local a,n=f.bar[s],nil for _,x in ipairs(f.spells) do if a and x.spellID==a.id then n=x.name end end if n~=want then fail("MONDKIN",who.." Platz "..i..": soll "..tostring(want)..", ist "..tostring(n)) end end end
        done=done+1 end end end
elseif case=="bestand" then
    -- A character with a history: the default of F is stored with preset="damage" and two specializations share its key. test.53 could not
    -- connect it in Retail. F failed, and with it every other key: after the confirmed click the old spells lay there as before.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic(),report(f.K)) visit(f)
        local list,data=f.N.RotationStore.Records() local own
        for _,r in ipairs(list) do if (r.preset or r.templateKind)=="damage" then own=r end end
        if own then
            own.preset="damage" for _,k in ipairs({"followOwner","followLevel","followSignature","presetSig"}) do own[k]=nil end
            local key=f.N.RotationStore.SpecKey() f.N.RotationStore.SetSpecKey(q.spec) f.spec=q.spec
            local other=f.N.RotationStore.Records() for i=#other,1,-1 do other[i]=nil end other[1]=f.clone(own)
            f.N.RotationStore.SetSpecKey(key) f.spec=p.spec
        end
        turn(f,q,top,1) foreign(f,1) click(f,who) clean(f,who,merge(managed),want,shot(f),{[49]=true,[50]=not heals(q)})
        if own and kindOnKey(f,49)~="damage" then fail("F OHNE FOLGE",who..": "..kindOnKey(f,49)) end
        -- F refuses, here for good: every other key still gets its spell, and the report names F.
        local g=start(p,top) assert(g.K.Automatic()) visit(g) foreign(g,1) local prepare=g.N.PrepareDPSSequence
        turn(g,q,top,1,nil,true) g.N.PrepareDPSSequence=function() end g.wait() g.wait() foreign(g,2) g.K.Preview() g.K.Confirm() g.N.PrepareDPSSequence=prepare
        if not report(g.K):find("!  F",1,true) then fail("F UNGENANNT",who) end
        clean(g,who.." F verweigert",merge(managed),want,shot(g),FG) done=done+1 end
elseif case=="login" then
    -- Play test of 28.12.2026: the druid was in Restoration already at login. Nothing changed, so nothing was rebuilt, and the update never said so.
    for _,c in ipairs(pairsOf) do local p,who=profile(c[1],c[3]),c[1].." "..c[3] local want=goal(p,top)
        local f=start(p,top) assert(f.K.Automatic()) visit(f) f.K.Automatic() foreign(f,1) aged(f) local own,items=mine(f),f.clone(f.items)
        local g=relog(f,p,top) local b=shot(g) login(g)
        if g.asked~=1 then fail("HINWEIS FEHLT",who.." gezeigt: "..g.asked) end
        for s in pairs(merge(managed,bar4)) do if (b[s]:find("99%d%d%d%d") or b[s]:find("Mein") or b[s]:find("item:")) and word(g.bar[s])~=b[s] then fail("STILL",who.." vor dem Knopf, Platz "..s) end end
        g.tell("PLAYER_ENTERING_WORLD") g.wait() if g.asked>1 then fail("HINWEIS DOPPELT",who) end
        if g.dialog then
            -- Closed without the button: asked again at the next login, and only then.
            local again=relog(g,p,top) login(again) if again.asked~=1 then fail("HINWEIS FEHLT",who.." nach Spaeter") end
            b=shot(g) g.dialog.OnAccept() clean(g,who,field(p),want,b) kept(g,who,own,items,b)
            local after=relog(g,p,top) local writes=after.writes login(after)
            if after.asked~=0 then fail("HINWEIS NACH UMBAU",who) end if after.writes~=writes then fail("SCHREIBT NOCH",who) end
            -- Taken back on purpose: the old bars stay, and nobody asks again.
            g.K.Undo() for s in pairs(managed) do if word(g.bar[s])~=b[s] then fail("RUECKGAENGIG",who.." Platz "..s) end end
            after=relog(g,p,top) login(after) if after.asked~=0 then fail("HINWEIS NACH RUECKGAENGIG",who) end
            -- In combat the button is noted and done afterwards.
            f=relog(again,p,top) login(f) b=shot(f) f.combat=true f.dialog.OnAccept() same(f,who,"KAMPF",b) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() clean(f,who.." nach dem Kampf",field(p),want,b)
        end
        done=done+1 end
elseif case=="altschema" then
    -- Never both: a change rebuilds by itself and settles the question. The same layout asks nothing.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) local g=relog(f,p,top) login(g) if g.asked~=0 then fail("HINWEIS OHNE GRUND",who) end
        foreign(f,1) aged(f) g=relog(f,p,top) local b=shot(g) turn(g,q,top,1) login(g)
        if g.asked~=0 then fail("BEIDES",who) end clean(g,who,field(q),want,b)
        if g.B.state.keypad.matrix~=g.B.gridVersion then fail("MARKE",who) end
        -- The window is open while the specialization changes: its button has nothing left to do.
        g=relog(f,p,top) login(g) turn(g,q,top,1) if g.open then fail("FENSTER BLEIBT",who.." nach dem Wechsel") end local writes=g.writes if g.dialog then g.dialog.OnAccept() end if g.writes~=writes then fail("BEIDES",who.." Knopf nach dem Wechsel") end
        if not g.dialog then fail("HINWEIS FEHLT",who) end
        -- The same, but in q the player took the rebuild back before (automatic paused there).
        g=start(p,top) assert(g.K.Automatic()) visit(g) turn(g,q,top,1) g.K.Undo() if not g.B.state.keypad.paused then fail("KEINE PAUSE",who) end
        turn(g,p,top,1) aged(g) g=relog(g,p,top) login(g) if not g.open then fail("HINWEIS FEHLT",who.." vor der Pause") end
        turn(g,q,top,1) if g.open then fail("FENSTER BLEIBT",who.." pausiert") end b=shot(g) if g.dialog then g.dialog.OnAccept() end g.wait() same(g,who.." pausiert","PAUSE",b)
        done=done+1 end
elseif case=="pause" then
    -- "Clear bars" pauses the automatic on purpose: no rebuild and no question, also after a change and a login.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local who=c[1].." "..c[2]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) aged(f) local g=relog(f,p,top) g.K.Stop() local b=shot(g) login(g)
        g=relog(f,p,top) login(g) g.K.Stop() if g.open then fail("FENSTER BLEIBT",who.." nach dem Leeren") end g=relog(f,p,top) login(g) g.said="another question" g.K.Stop() if not g.open then fail("FREMDES FENSTER",who) end g=relog(g,p,top) b=shot(g) login(g)
        same(g,who.." Login","PAUSE",b) turn(g,q,top,1) same(g,who.." Wechsel","PAUSE",b) if g.asked~=0 then fail("HINWEIS IN PAUSE",who) end done=done+1 end
elseif case=="spaet" then
    -- Retail: the client puts the bars of the new specialization in place after they were already filled.
    if retail then for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic()) foreign(f,1) local old,own,items=f.clone(f.bar),mine(f),f.clone(f.items)
        f.time=20 turn(f,q,top,1) f.time=23 f.bar=old number(f) local b=shot(f) f.event("ACTIONBAR_SLOT_CHANGED",0) f.wait() f.wait()
        clean(f,who,field(q),want,b) kept(f,who,own,items,b)
        -- One slot changed by hand right after it is the player.
        f.time=25 local name=seed(f,2,"item") f.event("ACTIONBAR_SLOT_CHANGED",2) f.tell("SPELLS_CHANGED") f.wait() if word(f.bar[2])~="item:5002" then fail("STILL",who.." "..name) end
        done=done+1 end end
elseif case=="rolle" then
    -- The role chosen in the keypad: once the last click has settled, bars 1 to 3 follow. The same role again changes nothing.
    for _,c in ipairs(pairsOf) do local p,who=profile(c[1],c[2]),c[1].." "..c[2]
        local x=start(p,top) x.B.Layout().role="tank" assert(x.K.Automatic()) visit(x) x.K.Automatic() local want={} for s=1,180 do want[s]=role(x,s) end
        local f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) f.wait() local b=shot(f)
        if not f.K.Rethink then fail("KEIN AUSLOESER",who) else
            f.K.Rethink() f.wait() for s in pairs(managed) do if b[s]:find("99%d%d%d%d") and word(f.bar[s])~=b[s] then fail("STILL",who.." gleiche Rolle") end end
            f.B.Layout().role="tank" f.K.Rethink() f.wait() clean(f,who,field(p),want,b) end
        done=done+1 end
elseif case=="warten" then
    -- A reason that ends without an event of its own (something on the cursor, a talent change) must not swallow the change.
    for _,c in ipairs(pairsOf) do local p,q=profile(c[1],c[2]),profile(c[1],c[3]) local want,who=goal(q,top),c[1].." "..c[2].."->"..c[3]
        local f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) local b=shot(f)
        local free,n=f.B.CursorFree,0 f.B.CursorFree=function() n=n+1 if n<=2 then return false end return free() end
        turn(f,q,top,1,nil,true) for _=1,6 do f.wait() end clean(f,who,field(q),want,b)
        -- A long retry is running when a fight ends: the bars follow at once, not after the retry. A clock of its own.
        f=start(p,top) assert(f.K.Automatic()) visit(f) foreign(f,1) b=shot(f) local due={} f.time=100
        f.env.C_Timer.After=function(t,fn) due[#due+1]={at=f.time+t,fn=fn} end
        local function pass(to) while true do local best for i,d in ipairs(due) do if d.at<=to and (not best or d.at<due[best].at) then best=i end end
            if not best then break end local d=table.remove(due,best) f.time=math.max(f.time,d.at) d.fn() end f.time=to end
        free=f.B.CursorFree f.B.CursorFree=function() return false end turn(f,q,top,1,nil,true) pass(116)
        f.B.CursorFree=free f.combat=true pass(117) f.combat=false f.tell("PLAYER_REGEN_ENABLED") pass(119) clean(f,who.." kurz nach dem Kampf",field(q),want,b)
        done=done+1 end
elseif case=="sonder" then
    local c=pairsOf[1] local p,q=profile(c[1],c[2]),profile(c[1],c[3])
    local f=start(p,top) f.K.Automatic() visit(f) local old=f.clone(f.bar) turn(f,q,top,1) seed(f,72,"item") f.event("ACTIONBAR_SLOT_CHANGED",72) local there=f.clone(f.bar) turn(f,p,top,1,old) turn(f,q,top,1,there)
    print("SONDER","Eigenes nach der Anpassung gelegt, weg und wieder hin",word(f.bar[72]))
    f=start(p,top) f.K.Automatic() visit(f) seed(f,72,"item") f.B.state.protected[72]=true turn(f,q,top,1) print("SONDER","gesperrter Platz beim Wechsel",word(f.bar[72]))
    if not retail then f=start(p,top) f.K.Automatic() visit(f) seed(f,72,"item") f.event("ACTIONBAR_SLOT_CHANGED",72) f.spec=q.spec f.N.RotationStore.SetSpecKey(q.spec) book(f,q,top) f.tell("PLAYER_TALENT_UPDATE") f.tell("SPELLS_CHANGED") f.wait() print("SONDER","Talentpunkt kippt den Baum, keine Umschaltung",word(f.bar[72])) end
    done=3
else error("unbekannter Fall "..case) end
local list={} for k,n in pairs(said) do list[#list+1]=k.." "..n end table.sort(list)
print(client,case,part.."/"..parts,done.." Laeufe",bad==0 and "GRUEN" or "ROT: "..table.concat(list,", ")) assert(bad==0,bad.." Abweichungen")
