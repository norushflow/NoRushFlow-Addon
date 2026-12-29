-- Zentrale #80, C2: Dash never moves to thumb key 3 of the cat page. An item of the player on 7 of that page stays without a click.
-- The click on "Automatic" clears it like every other slot of the rows and names it.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local profile for _,x in ipairs(X.profiles) do if x.client=="Forever" and x.class=="DRUID" and x.spec==2 then profile=x end end
local three,seven=75,77
local function dash(a) return a and a.kind=="spell" and (a.id==1850 or a.id==9821) or false end
local function show(a) return a and tostring(a.kind).." "..tostring(a.name or a.id) or "empty" end
local function begin(level,seven_)
    local f,B,K=F.start("Forever","DRUID",level,nil,2)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    function f.learn(top) f.spells={} for _,s in ipairs(profile.spells) do if s.source~="?" and s.level<=top then
        f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end end
    f.learn(level) f.items[7]=1
    f.env.GetNumShapeshiftForms=function() return 2 end
    f.env.C_ActionBar.GetBonusBarIndex=function() return ({[0]=0,9,7})[f.shape or 0] end
    f.env.C_ActionBar.GetActionBarPage=function() return 1 end
    f.bar[seven]=seven_
    assert(K.Automatic()) f.wait()
    function f.forms() for _,s in ipairs({1,2}) do f.form(s) B.Tartarus.ObserveFormPage() end f.form(0) f.tell("SPELLS_CHANGED") f.wait() end
    f.forms()
    return f,B,K
end
local function named(K) for _,line in ipairs(K.shown.rows) do if line:sub(1,1)=="!" and line:find("7",1,true) and line:lower():find("item 7",1,true) then return true end end end

-- Free 7: Dash lies there, 3 stays without it.
local f,B,K=begin(60)
assert(dash(f.bar[seven]) and not dash(f.bar[three]),"free 7: "..show(f.bar[seven]).." / 3 "..show(f.bar[three]))
f.menu() assert(K.Automatic()) f.wait()
assert(dash(f.bar[seven]) and not dash(f.bar[three]),"free 7 after the click")

-- An item on 7: it stays at login, in the preview and after the click, and the preview names it.
f,B,K=begin(60,{kind="item",id=7})
local function item(when) assert(f.bar[seven] and f.bar[seven].kind=="item" and f.bar[seven].id==7,when..": 7 "..show(f.bar[seven]))
    assert(not dash(f.bar[three]),when..": Dash on 3") end
item("following")
f.menu() assert(K.Preview()) assert(named(K),"the item is named\n"..table.concat(K.shown.rows,"\n"))
item("preview") assert(K.Confirm()) f.wait()
local function freed(when) assert(dash(f.bar[seven]) and not dash(f.bar[three]),when..": 7 "..show(f.bar[seven]).." / 3 "..show(f.bar[three])) end
freed("click")
f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait() freed("login")
f.menu() assert(K.Undo()) item("undo")

-- A character that test.50 gave Dash on 3: nothing moves by itself, the next click frees 3, "Undo" brings it back.
f,B,K=begin(60,{kind="item",id=7})
f.bar[three]={kind="spell",id=9821}
B.state.managed[three]={kind="spell",id=9821,name=B.SpellName(9821),category="heal",key="3",formPage=7,formSpec=2}
B.state.keypad.matrix=nil
f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait()
assert(dash(f.bar[three]) and f.bar[seven].id==7,"update without a click: 3 "..show(f.bar[three]))
f.menu() assert(K.Automatic()) f.wait() freed("update and click")
f.menu() assert(K.Undo()) assert(dash(f.bar[three]) and f.bar[seven].id==7,"undo: 3 "..show(f.bar[three]))
-- The player's own Dash on 3 is not ours: it follows the general rule and is never taken without a click.
f,B,K=begin(60,{kind="item",id=7})
f.bar[three]={kind="spell",id=9821}
f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait()
assert(dash(f.bar[three]),"the player's own Dash stays without a click")
print("forever dash key ok")
