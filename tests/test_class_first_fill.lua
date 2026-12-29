-- Play test 89 (29.12.2026): the first "Fill the bars" of a new character. Bars that show up a moment late, a spellbook that is empty,
-- incomplete or late, spells learned afterwards, and bars that stay hidden. Computed, not seen in the game.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
-- A Retail druid below level 10 has the starter specialization.
if retail then for _,p in ipairs(L.X.profiles) do if p.client==client and p.class=="DRUID" then
    local row={} for k,v in pairs(p) do row[k]=v end row.spec,row.role=1447,"DAMAGER" L.X.profiles[#L.X.profiles+1]=row break
end end end
local function at(f,slot) local a=f.bar[slot] return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function start(level,saved)
    local f,B,K=L.start(client,"DRUID",level or 1,saved,retail and 1447 or nil)
    f.said={} f.env.print=function(t) f.said[#f.said+1]=t end f.items[7]=1 f.spells={}
    f.bar[26]={kind="item",id=7} -- bar 4
    f.env.EditMacro=function(i,_,_,body) f.list[i-f.base].body=body return i end
    f.wait() -- the first look of the rotation after the login
    local due={} f.env.C_Timer.After=function(_,fn) due[#due+1]=fn end
    function f.run(n) for _=1,n or 80 do local fn=table.remove(due,1) if not fn then return end fn() end end
    return f,B,K
end
local function wrath(f) if retail then f.learn(5176,"Wrath") else f.learn(5176,"Wrath",1) end end
local function setup(f,K) local r={} K.RunSetup(function(a,b) r[#r+1]=a r.why=b end) return r end
-- On a key of its own or in the sequence on F or G.
local function has(f,name) for s=1,72 do local a=(s<25 or s>36) and f.bar[s]
    if a and a.kind=="spell" then for _,v in ipairs(f.spells) do if v.spellID==a.id and v.name==name then return s end end end
    if a and a.kind=="macro" then for _,r in ipairs(f.N.ReadDPSSequences() or {}) do
        for _,step in ipairs(r.key==a.name and r.steps or {}) do if (step.name or ""):find(name,1,true) or (step.macro or ""):find(name,1,true) then return s end end end end
end end
local function bar4(f,what) assert(at(f,26)=="item 7",what..": bar 4") for s=25,36 do assert(s==26 or not f.bar[s],what..": bar 4, slot "..s) end end
local S

-- The spellbook is there and the bars as well: the first click is enough. What it gives is the measure for the rest.
local f,B,K=start() wrath(f)
local r=setup(f,K) f.run() S=f.project.SetupSteps
assert(#r==1 and r[1]=="filled" and has(f,"Wrath") and f.bar[49],"control "..tostring(r[1])) bar4(f,"control")
local first,slot=L.X.show(L.X.copy(f.bar)),has(f,"Wrath")

-- Bar 3 shows up while the setup waits, as after the layout step.
f,B,K=start() wrath(f) f.hiddenBar="MultiBarBottomRight"
r=setup(f,K) f.run(3) assert(#r==0 and not f.bar[1],"waits for the bar") f.hiddenBar=nil f.run()
assert(r[1]=="filled" and L.X.show(L.X.copy(f.bar))==first,"late bar\n"..L.X.show(L.X.copy(f.bar)).."\n"..first) bar4(f,"late bar")

-- The spellbook follows while the setup waits.
f,B,K=start() r=setup(f,K) f.run(4) assert(#r==0 and not f.bar[1]) wrath(f) f.run()
assert(r[1]=="filled" and L.X.show(L.X.copy(f.bar))==first,"late spellbook") bar4(f,"late spellbook")

-- It never comes: nothing is changed, and the reason is said instead of a success.
f,B,K=start() f.bar[1]={kind="item",id=7} r=setup(f,K) f.run()
assert(#r==1 and r[1]=="failed" and r.why=="book" and at(f,1)=="item 7" and not f.bar[49] and not f.bar[72],"no spellbook") bar4(f,"no spellbook")

-- Incomplete: what is known lies there, the rest comes by itself as soon as WoW names it. No second click.
f,B,K=start() wrath(f) r=setup(f,K) f.run() assert(r[1]=="filled" and not has(f,"Moonfire"))
if retail then f.level=2 f.learn(8921,"Moonfire") else f.level=4 f.learn(8921,"Moonfire",1) end
f.tell("SPELLS_CHANGED") f.N.RefreshRotationPresets() f.run() f.run()
assert(has(f,"Moonfire") and has(f,"Wrath")==slot,"a later spell: "..L.X.show(L.X.copy(f.bar))) bar4(f,"later spell")

-- Bar 2 or 3 stays hidden, because the layout step was skipped: nothing is changed, no success, and the way out is named, not "Automatic".
for _,name in ipairs({"MultiBarBottomLeft","MultiBarBottomRight"}) do
    f,B,K=start() wrath(f) f.bar[1]={kind="item",id=7} f.hiddenBar=name
    r=setup(f,K) f.run()
    assert(#r==1 and r[1]=="failed" and at(f,1)=="item 7" and not f.bar[49],name)
    local text=S.Result(r[1],r.why)
    assert(text:find("apply the layout in step 3",1,true) and not text:find("Automatic",1,true),name..": "..text)
    assert(f.project.SetupSteps.Answer(r[1],r.why).why=="bars") bar4(f,name)
    -- The bars are there after the reload: done by itself, once.
    assert(B.state.setupOpen)
    local g,B2,K2=start(1,f) wrath(g) g.tell("PLAYER_ENTERING_WORLD") g.run() assert(has(g,"Wrath") and not B2.state.setupOpen,name.." after the reload") bar4(g,name)
end
-- Other failures keep their words.
assert(S.Result("failed"):find("could not be filled completely",1,true) and S.Result("partly"):find("could not be filled completely",1,true))
print("first fill ok "..client)
