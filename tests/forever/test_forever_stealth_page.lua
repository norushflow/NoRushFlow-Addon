-- Zentrale #80: the bar of a rogue in stealth on Forever, page 7 of the main bar. luajit tests/run.lua Forever tests/forever/test_forever_stealth_page.lua
local F=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=F.X local spell=X.spell
local names={[1784]="Stealth",[6770]="Sap",[2070]="Sap",[1833]="Cheap Shot",[8676]="Ambush",[8724]="Ambush",[703]="Garrote",[8631]="Garrote",[399985]="Shadowstrike",[1766]="Kick",[2983]="Sprint",[2094]="Blind",[1776]="Gouge",[921]="Pick Pocket"}
local hidden={1784,6770,2070,1833,8676,8724,703,8631}
local function start(tree,add,without,level)
    local p for _,x in ipairs(X.profiles) do if x.client=="Forever" and x.class=="ROGUE" and x.spec==tree then p=x end end
    local f,B,K=F.start("Forever","ROGUE",level or 60,nil,tree) f.B,f.K=B,K
    for _,n in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[n].numButtonsShowable=12 end
    f.env.C_ActionBar.GetBonusBarIndexForSlot=function(s) return math.floor((s-1)/12)+1 end
    f.spells={} local seen,off={}, {}
    for _,id in ipairs(hidden) do off[names[id]]=true end off.Shadowstrike=true
    for _,s in ipairs(p.spells) do if not off[s.name] and s.source~="?" and s.level<=(level or 60) then f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil) seen[s.id]=true end end
    function f.learn(id) if not seen[id] then f.spells[#f.spells+1]=spell(id,names[id]) seen[id]=true end end
    for _,id in ipairs(add or hidden) do if not (without and without[id]) then f.learn(id) end end
    if (level or 60)>=60 then f.learn(921) end
    return f,B,K
end
local function at(f,s) local a=f.bar[s] return a and (a.kind=="spell" and a.id or a.name or a.kind) or nil end
local function text(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local function go(f) assert(f.K.Automatic(),text(f.K)) f.rest() return text(f.K) end
for tree=1,3 do
    local f,B,K=start(tree)
    f.bar[13]={kind="spell",id=990001} f.bar[75]={kind="spell",id=1766}
    local before={} for s=1,180 do before[s]=at(f,s) or false end
    local loose=go(f):match("No fixed key[^\n]*") or ""
    for _,name in ipairs({"Sap","Cheap Shot"}) do assert(not loose:find(name,1,true),tree.." "..loose) end
    local want={[73]=8724,[80]=2070,[81]=1833}
    for slot,id in pairs(want) do assert(at(f,slot)==id,tree.." "..slot.." "..tostring(at(f,slot))) end
    for i=1,12 do if not want[72+i] then assert(at(f,72+i)==at(f,i),tree.." mirror "..i.." "..tostring(at(f,i)).." "..tostring(at(f,72+i))) end end
    assert(at(f,76) and at(f,75)==at(f,3),"kick and heal key")
    assert(at(f,68)==nil and at(f,52)==8631 and at(f,53)==921,tree.." "..tostring(at(f,68)).." "..tostring(at(f,52)).." "..tostring(at(f,53)))
    assert(at(f,8)==nil,"Sap on the normal page") assert(at(f,13)==990001 and at(f,85)==nil and at(f,97)==nil)
    assert(B.gridVersion==4 and B.state.keypad.matrix==4 and not K.Outdated())
    local writes=f.writes assert(K.Automatic() and f.writes==writes,"second click writes")
    f.tell("PLAYER_ENTERING_WORLD") f.wait() assert(at(f,80)==2070 and f.writes==writes)
    -- Shadowstrike learned later: comes by itself.
    f.learn(399985) f.tell("SPELLS_CHANGED") f.wait() f.wait() assert(at(f,73)==399985,"later "..tostring(at(f,73)))
    -- "Clear bars" and its undo take the page along.
    local full={} for s=73,84 do full[s]=at(f,s) or false end
    assert(B.Clear.Preview() and B.Clear.Confirm(),table.concat(B.Clear.rows or {},"\n"))
    for s=73,84 do assert(at(f,s)==nil,"not cleared "..s) end
    assert(B.Clear.Undo()) for s=73,84 do assert((at(f,s) or false)==full[s],"clear undo "..s) end
    f,B,K=start(tree) f.bar[75]={kind="spell",id=1766} go(f) assert(K.Undo(),text(K))
    assert(at(f,75)==1766) for s=73,84 do if s~=75 then assert(at(f,s)==nil,"undo "..s) end end
end
do -- Only what is learned: Garrote, else the same as bar 1. Without stealth nothing.
    local f=start(2,{1784,703}) go(f) assert(at(f,73)==703 and at(f,80)==at(f,8) and at(f,81)==at(f,9))
    f=start(2,{1784}) go(f) for i=1,12 do assert(at(f,72+i)==at(f,i),"plain mirror "..i) end
    f=start(2,{},nil,5) go(f) for s=73,84 do assert(at(f,s)==nil,"without stealth "..s) end
    -- Another page seen in stealth, or named by the client: nothing is written.
    local g,B=start(2) g.K.Active() g.B.state.keypad={stealthPage=8} go(g) for s=73,96 do assert(at(g,s)==nil) end
    g=start(2) g.env.C_ActionBar.GetBonusBarIndexForSlot=function() return 8 end go(g) for s=73,96 do assert(at(g,s)==nil) end
    -- The page is noted in stealth and nothing is placed there.
    g,B=start(2) go(g) local writes=g.writes
    g.env.IsStealthed=function() return true end g.env.C_ActionBar.HasBonusActionBar=function() return true end g.env.C_ActionBar.GetBonusBarOffset=function() return 1 end
    B.StealthLook() assert(B.state.keypad.stealthPage==7 and g.writes==writes)
    local ok=g.K.Automatic() assert(not ok and g.writes==writes,"a click in stealth writes")
end
do -- Keys placed by version 3 stay until the click, the question comes once.
    local f,B,K=start(1) local T=B.Tartarus local version=T.GridVersion T.GridVersion=function() return 3 end
    go(f) assert(at(f,68)==1833 and at(f,52)==8724 and at(f,80)==nil,tostring(at(f,68)).." "..tostring(at(f,52)))
    T.GridVersion,B.state.keypad.matrix=version,3 f.tell("PLAYER_ENTERING_WORLD") f.wait()
    assert(at(f,68)==1833 and at(f,80)==nil and K.Outdated())
    go(f) assert(at(f,68)==nil and at(f,52)==8631 and at(f,81)==1833 and not K.Outdated())
end
print("forever stealth page ok")
