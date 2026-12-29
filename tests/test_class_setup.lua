-- Zentrale #80, 8144770899: "One Button Setup" of Forever laid out the bars and never filled them. One click fills bars 1 to 3, also for a
-- character that is set up already, with a reload in between, and "Undo" brings everything back.
ONLY({"Forever"})
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local function start(state,bar,level)
    local f,B,K=L.start("Forever","ROGUE",level or 60,nil,3)
    for _,p in ipairs(X.profiles) do if p.client=="Forever" and p.class=="ROGUE" and p.spec==3 then
        f.spells={} for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=f.level then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    end end
    if state then for k in pairs(B.state) do B.state[k]=nil end for k,v in pairs(f.clone(state)) do B.state[k]=v end end
    for s,a in pairs(bar or {}) do f.bar[s]=f.clone(a) end
    f.items[7]=1 f.env.print=function() end
    f.tell("PLAYER_ENTERING_WORLD") f.wait()
    return f,B,K
end
local function setup(f,K) local result K.RunSetup(function(r) result=r end) for _=1,6 do f.wait() end return result end
local function content(a) return a and (a.kind=="macro" and "macro "..tostring(a.name) or a.kind.." "..tostring(a.id)) or "-" end
local function row(f,from,to) local list={} for s=from,to do list[#list+1]=content(f.bar[s]) end return table.concat(list,"|") end
local function bars(f) return row(f,1,12).."\n"..row(f,61,72).."\n"..row(f,49,60) end
local function filled(f,what)
    for _,s in ipairs({1,2,5,49,61}) do assert(f.bar[s],what..": slot "..s.." is empty\n"..bars(f)) end
    assert(f.bar[49].kind=="macro",what..": F has no rotation")
end

-- What "Automatic" makes of a new character is the measure.
local want,_,WK=start() assert(WK.Automatic()) want=bars(want)
-- A new character.
local f,B,K=start() assert(K.RunSetup,"the setup of Forever has no step for the bars")
assert(setup(f,K)=="filled") filled(f,"new") assert(bars(f)==want,"new character\n"..bars(f).."\nwants\n"..want) assert(K.Active() and not B.state.setupOpen)

-- The rogue of the play test: receipts of empty keys, the links of an older version, and an old lock on the empty F.
local old={auto=false,classAuto=false,confirmed=true,enabled=true,profile="tartarus",protected={[49]=true},
    managed={[4]={key="6",kind="empty"},[6]={key="Q",kind="empty"},[7]={key="E",kind="empty"},[61]={extra=true,key="SHIFT-1",kind="empty"},
        [62]={extra=true,key="SHIFT-2",kind="empty"},[65]={key="SHIFT-7",kind="empty"},[66]={key="SHIFT-Q",kind="empty"},[67]={key="SHIFT-E",kind="empty"}},
    slots={"general","general","general","general","general","general","general","general","heal","heal","cd","rotation"},
    tartarus={["SHIFT-1"]="free",["SHIFT-2"]="free",click=false,links={},role="other"}}
f,B,K=start(old) assert(setup(f,K)=="filled") assert(f.bar[49] and f.bar[49].kind=="macro","the old lock keeps F empty") assert(f.bar[1] and f.bar[2] and f.bar[5])
assert(K.Undo() and not next(f.bar) and B.state.protected[49]==true,"undo brings back the lock as well")
-- The same rule for "Automatic". A lock on something of the player's own still holds.
f,B,K=start(old) assert(K.Automatic() and f.bar[49])
f,B,K=start(old,{[49]={kind="item",id=7}}) setup(f,K) assert(f.bar[49].id==7 and B.state.protected[49]==true,"locked content stays")

-- A character that follows the keypad already, with something of its own on the bars. Bar 4 is not touched.
local own={[3]={kind="item",id=7},[26]={kind="item",id=7}}
f,B,K=start() assert(K.Automatic()) local saved=f.clone(B.state)
f,B,K=start(saved,own) local before=bars(f)
assert(K.Active() and not f.bar[1] and setup(f,K)=="filled") filled(f,"old") assert(content(f.bar[26])=="item 7","bar 4")
assert(K.CanUndo() and K.Undo() and bars(f)==before and content(f.bar[26])=="item 7","undo\n"..bars(f).."\nwants\n"..before)

-- Twice in a row: nothing is written, and "Undo" still leads back to the bars before the first click.
f,B,K=start(nil,own) before=bars(f) assert(setup(f,K)=="filled") local once,writes=bars(f),f.writes
assert(setup(f,K)=="filled" and f.writes==writes and bars(f)==once,"second setup") assert(K.Undo() and bars(f)==before)

-- With a reload in between: the bars and their owner stay, the next setup changes nothing.
f,B,K=start() setup(f,K) once,saved=bars(f),f.clone(B.state) local bar,list=f.clone(f.bar),f.clone(f.list)
f,B,K=start(saved,bar) for i,m in ipairs(list) do f.list[i]=m end writes=f.writes f.wait()
assert(bars(f)==once and K.Active() and setup(f,K)=="filled" and f.writes==writes and bars(f)==once,"setup after the reload")

-- Reloaded before the bars were ready: made up for once, by itself.
f,B,K=start() K.Grid.Ready=function() return false end f.env.C_Timer.After=function() end
local answered K.RunSetup(function() answered=true end) assert(not answered and B.state.setupOpen and not next(f.bar)) saved=f.clone(B.state)
f,B,K=start(saved) f.wait() filled(f,"made up for after the reload") assert(not B.state.setupOpen)
-- Cleared on purpose in the meantime: nothing comes back by itself.
f,B,K=start() B.state.setupOpen=true K.Stop() K.ResumeSetup() f.wait() assert(not next(f.bar) and not B.state.setupOpen)
-- In combat: named, and done after the fight. Bars that never get ready are named as well, a second click asks no second time.
f,B,K=start() f.combat=true assert(setup(f,K)=="later" and f.writes==0) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() filled(f,"after combat")
-- The setup hears once what came of it, also when nothing had to be written, and nothing about later clicks.
for _,before in ipairs({"empty","filled","refused"}) do
    f,B,K=start() local heard={} K.Late=function(r) heard[#heard+1]=r end
    if before=="filled" then setup(f,K) end
    f.combat=true assert(setup(f,K)=="later" and #heard==0) f.combat=false
    if before=="refused" then local place=f.env.PlaceAction f.env.PlaceAction=function(slot) if slot~=2 then return place(slot) end end end
    f.tell("PLAYER_REGEN_ENABLED") f.wait() assert(#heard==1 and heard[1]==(before=="refused" and "partly" or "filled"),before.." "..tostring(heard[1]))
    K.Undo() K.Automatic() assert(#heard==1)
end
f,B,K=start() K.Grid.Ready=function() return false end local due,said={},0 f.env.C_Timer.After=function(_,fn) due[#due+1]=fn end
K.RunSetup(function() error("the first answer goes to the second click") end) K.RunSetup(function(r) assert(r=="failed") said=said+1 end)
for _=1,60 do local fn=table.remove(due,1) if fn then fn() end end assert(said==1 and f.writes==0)
print("setup fills the bars ok")
