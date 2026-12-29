-- Astra review of 28.12.2026, B1: "fill the bars" never writes to bar 4 and never to a locked slot, whatever the keys are bound to,
-- in both clients. What would have its place there is named instead.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local function start(class,saved) return L.start(client,class or "MAGE",retail and 80 or 60,saved,class=="HUNTER" and (retail and 253 or 1) or retail and 62 or 1) end
local function item(f,slot,id) id=id or 77 f.items[id]=1 f.bar[slot]={kind="item",id=id} end
local function at(f,slot) local a=f.bar[slot] return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function setup(f,K) local r,why K.RunSetup(function(a,b) r,why=a,b end) for _=1,8 do f.wait() end return r,why end
local function rows(K) return table.concat(K.report and K.report.rows or {},"\n") end
local function bind(f,key,command) if f.commands[key] then f.keys[f.commands[key]]=nil end f.commands[key]=command f.keys[command]=key end
-- Bar 4 stands upright at the right edge.
local function upright(f) for i=1,12 do local n=i f.env["MultiBarRightButton"..n].GetRect=function() return 1400,600-n*44,44,44 end end end
local function four(f) local t={} for s=25,36 do t[#t+1]=at(f,s) end return table.concat(t,"|") end

-- B1: F bound to the top button of bar 4. An item, an empty slot and a lock there all stay, and the lock on slot 1 as well.
for _,what in ipairs({"item","locked","empty"}) do
    local f,B,K=start()
    bind(f,"F","MULTIACTIONBAR3BUTTON1") upright(f)
    if what~="empty" then item(f,25) end
    if what=="locked" then B.state.protected[25]=true end
    item(f,1) B.state.protected[1]=true
    local before=four(f)
    setup(f,K)
    assert(four(f)==before,what..": bar 4 was "..before.." and is "..four(f))
    assert(at(f,1)=="item 77" and B.state.protected[1]==true,what..": locked slot 1 "..at(f,1))
    assert((B.state.protected[25]==true)==(what=="locked"),what..": lock on 25")
    assert(f.bar[2] and rows(K):find("another bar, nothing changes there",1,true),what..": the reason is not named\n"..rows(K))
    -- Following and the way back keep it that way.
    f.learn(990001,"Something new") f.tell("SPELLS_CHANGED") f.wait()
    assert(four(f)==before and at(f,1)=="item 77",what.." following")
    while K.CanUndo() do assert(K.Undo()) end
    assert(four(f)==before and at(f,1)=="item 77" and not f.bar[2],what.." undo")
end
-- A link to bar 4 that an older version stored, with its own sequence there: neither the click nor another specialization changes it.
do
    local f,B,K=start()
    assert(K.Automatic())
    bind(f,"F","MULTIACTIONBAR3BUTTON1") upright(f)
    f.bar[25]=f.bar[49] f.bar[49]=nil
    B.state.tartarus.links.F={slot=25,command="MULTIACTIONBAR3BUTTON1",bar="MultiBarRightButton"}
    B.state.managed[25],B.state.managed[49]=B.state.managed[49],nil
    local before=four(f)
    f.tell("SPELLS_CHANGED") f.wait() assert(four(f)==before,"following")
    B.state.managed[25].dpsSpec=99
    f.tell("SPELLS_CHANGED") f.wait() assert(four(f)==before,"another specialization")
    setup(f,K) assert(four(f)==before,"click: "..four(f))
end
-- Rows of fewer than twelve buttons: the same locks, and no spare place on bar 4.
do
    local f,B,K=start()
    for _,n in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[n].numButtonsShowable=10 end
    item(f,1) item(f,49) B.state.protected[1],B.state.slots[49]=true,"lock"
    K.Automatic()
    assert(at(f,1)=="item 77" and at(f,49)=="item 77" and B.state.protected[1]==true,at(f,1).." "..at(f,49))
    assert(four(f):gsub("[-|]","")=="",four(f))
end
-- Control: nothing in the way, F on its own place. All three rows are filled, bar 4 is not.
do
    local f,B,K=start()
    item(f,30)
    assert(setup(f,K)=="filled" and f.bar[1] and f.bar[49].kind=="macro" and f.bar[61] and at(f,30)=="item 77")
end
-- Control: the narrow exception of the Retail hunter and the ticked clearing of bar 4 go on working.
do
    local f,B,K=start("HUNTER") f.learn(883,"Call Pet 1")
    f.env.MultiBarRightButton1.GetTop,f.env.MultiBarRightButton12.GetTop=function() return 600 end,function() return 100 end
    setup(f,K) assert((at(f,25)=="spell 883")==retail,at(f,25))
    f,B,K=start() item(f,25) item(f,36)
    assert(B.Clear.Take(B.Clear.Look(false)) and at(f,25)=="item 77")
    assert(B.Clear.Take(B.Clear.Look(true)) and not f.bar[25] and not f.bar[36] and B.Clear.Undo() and at(f,25)=="item 77")
end
print("schutz ok "..client)
