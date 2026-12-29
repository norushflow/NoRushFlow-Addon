-- Zentrale #80, 28.12.2026: the assistant knows only the keypad. Bars of the earlier default mode stay as they are until a click.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local function click(b) assert(b and b:IsShown() and b.enabled~=false,"not clickable: "..tostring(b and b.label)) b.scripts.OnClick(b) end
local function flat(v,path,out) out=out or {} for k,x in pairs(v) do local at=(path or "").."/"..tostring(k)
    if type(x)=="table" then flat(x,at,out) else out[at]=tostring(x) end end return out end
local function same(a,b,what) a,b=flat(a),flat(b)
    for k,v in pairs(a) do assert(b[k]==v,what.." "..k..": "..v.." -> "..tostring(b[k])) end
    for k,v in pairs(b) do assert(a[k]==v,what.." "..k..": "..tostring(a[k]).." -> "..v) end end
local class,spec="MAGE",retail and 62 or 1
-- A character of the default mode: one own item, one own macro, two filled slots, both automatics on.
local function old(change,class2,spec2)
    local f,B,K=L.start(client,class2 or class,retail and 80 or 60,nil,spec2 or spec)
    for _,p in ipairs(X.profiles) do if p.client==client and p.class==(class2 or class) and p.spec==(spec2 or spec) then
        f.spells={} for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=f.level then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    end end
    f.list[#f.list+1]={name="Meins",icon=1,body="/dance"}
    f.bar[1],f.bar[2]={kind="item",id=5512},{kind="macro",name="Meins",id=120+#f.list} f.items[5512]=1
    local first,second=f.spells[1],f.spells[2]
    f.bar[5],f.bar[6]={kind="spell",id=first.spellID},{kind="spell",id=second.spellID}
    f.bar[26]={kind="item",id=5512}
    local s=B.state
    s.enabled,s.profile,s.auto,s.classAuto,s.confirmed=true,nil,true,true,true
    s.slots={[1]="keep",[5]="rotation",[6]="general",[7]="extra",[8]="lock"} s.protected={[8]=true}
    s.managed={[5]={kind="spell",id=first.spellID,category="rotation"},[6]={kind="spell",id=second.spellID,category="general"}}
    s.undo={{slot=6,before=f.clone(s.managed[6]),after={kind="empty",category="general"},applied=true}}
    if change then change(s) end
    local boxes,said={},{}
    f.env.StaticPopupDialogs=f.env.StaticPopupDialogs or {}
    f.env.StaticPopup_Show=function(name) boxes[#boxes+1]=f.env.StaticPopupDialogs[name] return {} end
    f.env.print=function(line) said[#said+1]=line end
    return f,B,K,boxes,said
end
local function events(f)
    f.tell("PLAYER_ENTERING_WORLD") f.wait() f.tell("SPELLS_CHANGED") f.tell("PLAYER_LEVEL_UP",f.level) f.tell("PLAYER_TALENT_UPDATE")
    f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.tell("CHARACTER_POINTS_CHANGED",-1) f.tell("BAG_UPDATE_DELAYED") f.wait() f.wait()
end
local pauses={
    plain=false,
    paused=function(s) s.keypad={paused=true,undo={}} end,
    stale=function(s) s.keypad={on=true,spec=spec,matrix=1,undo={}} s.tartarus={links={}} end,
}
for name,change in pairs(pauses) do
    -- Login and everything after it: no slot, no macro, no key, no saved role changes. One question.
    local f,B,K,boxes=old(change or nil)
    local bars,list,keys,state=f.clone(f.bar),f.clone(f.list),f.clone(f.keys),f.clone(B.state)
    events(f)
    same(bars,f.bar,name) same(list[1],f.list[1],name) same(keys,f.keys,name) assert(f.writes==0 and not K.Active() and B.OldMode())
    assert(#boxes==1 and boxes[1].text:find("keypad only",1,true),name.." questions: "..#boxes)
    assert(B.state.keypadOnly) state.keypadOnly=true
    if B.Table(state.keypad) and B.Table(B.state.keypad) then state.keypad=B.state.keypad end
    if not state.keypad then B.state.keypad=nil end
    same(state,B.state,name)
    if boxes[1].OnCancel then boxes[1].OnCancel() end
    events(f) assert(#boxes==1 and f.writes==0,"declined: nothing follows and nobody asks again")
    -- The next login asks no more.
    local again=f.clone(B.state)
    local g,C,_,more=old(function(s) for k in pairs(s) do s[k]=nil end for k,v in pairs(again) do s[k]=v end end)
    events(g) assert(#more==0 and g.writes==0 and C.OldMode())
    -- The window says it as well, and its button does the same as the question.
    B.Open() local w=B.window
    assert(w.keypad.automatic:IsShown() and w.info.label:find("keypad only",1,true),w.info.label)
    assert(K.Refresh(w)=="Earlier layout, unchanged",tostring(K.Refresh(w)))
    -- The click: keypad on bars 1 to 3, bar 4 stays. One undo brings back bars, keys and the saved mode.
    local before=f.clone(B.state)
    boxes[1].OnAccept()
    assert(B.state.profile=="tartarus" and K.Active() and K.report.ok and f.bar[26].id==5512,table.concat(K.report and K.report.rows or {"-"},"\n"))
    assert(not (f.bar[1] and f.bar[1].id==5512 and f.bar[2] and f.bar[2].name=="Meins" and f.bar[5].id==bars[5].id),"nothing was switched")
    boxes[1].OnAccept() assert(K.Active(),"a second click on the closed question does nothing")
    click(w.keypad.undo)
    same(bars,f.bar,name.." undo") same(keys,f.keys,name.." undo")
    assert(B.OldMode() and not K.Active())
    for _,key in ipairs({"slots","protected","managed","undo"}) do same(before[key],B.state[key],name.." "..key) end
    assert(B.state.auto and B.state.classAuto and B.state.confirmed)
    local writes=f.writes events(f) assert(f.writes==writes and #boxes==1,"quiet after the undo")
end
-- Switched, "Automatic" again, then undo twice: both steps, the second one leads back to the old mode.
do
    local f,B,K=old() local bars=f.clone(f.bar)
    assert(K.Automatic()) local first=f.clone(f.bar)
    f.bar[1]={kind="item",id=5512} assert(K.Automatic()) assert(K.Undo())
    if B.state.profile=="tartarus" then assert(K.CanUndo() and K.Undo()) end
    same(bars,f.bar,"two steps") assert(B.OldMode() and first)
end
-- Combat: the question waits, and a click in combat is done afterwards.
do
    local f,B,K,boxes,said=old() local bars=f.clone(f.bar)
    local after,later=f.env.C_Timer.After,{} -- The question looks again every five seconds.
    f.env.C_Timer.After=function(s,fn) if s==5 then later[#later+1]=fn else after(s,fn) end end
    f.combat=true events(f) assert(#later==1) assert(#boxes==0 and f.writes==0 and not B.state.keypadOnly)
    f.combat=false later[1]() assert(#boxes==1)
    f.combat=true boxes[1].OnAccept() same(bars,f.bar,"combat") assert(K.wanted and #said==1 and B.OldMode())
    f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() assert(K.Active() and B.state.profile=="tartarus" and not B.state.auto)
    assert(K.Undo()) same(bars,f.bar,"combat undo") assert(B.OldMode())
end
-- "Clear bars" protects and gives back the old bars as well, without switching anything.
do
    local f,B,K=old() local bars=f.clone(f.bar)
    B.Open() local w=B.window
    click(w.clear) click(w.clearNow) assert(not f.bar[1] and not f.bar[5] and f.bar[26].id==5512 and B.OldMode())
    click(w.keypad.undo) same(bars,f.bar,"clear") assert(B.OldMode())
end
-- Nothing usable: the click fills nothing, so the old mode stays, too.
do
    local f,B,K=old() local bars=f.clone(f.bar) f.spells={}
    for slot in pairs(f.bar) do if slot~=26 then f.bar[slot]=nil end end bars=f.clone(f.bar) B.state.managed,B.state.undo={},nil
    f.N.char.rotationPresetsOff=true f.N.CreateRelease=nil
    K.Automatic() if not K.CanUndo() then assert(B.OldMode() and not K.Active()) else assert(K.Undo()) end
    same(bars,f.bar,"nothing") assert(B.OldMode())
end
-- A slot changed by hand after the switch stays, everything else goes back.
do
    local f,B,K=old() local bars=f.clone(f.bar)
    assert(K.Automatic()) f.bar[1]={kind="item",id=77} assert(K.Undo())
    assert(f.bar[1].id==77 and f.bar[26].id==5512 and f.bar[5].id==bars[5].id and B.OldMode())
end
-- Old or broken values raise nothing and are not deleted.
for _,change in ipairs({
    function(s) s.slots,s.managed,s.protected,s.undo={},{},{},nil s.confirmed=nil end,
    function(s) s.keypad,s.tartarus,s.classMacros="x",7,"y" end,
    function(s) s.undo="x" s.slots[999]="nothing" s.slots.foo=4 s.managed[5]="x" end,
    function(s) s.profile="default" end,
    function(s) s.classMacros={[1]="x",["2:B"]={slot=7,entry={name="N",icon=1,body="/x"}}} s.tartarus={links="x"} end,
}) do
    local f,B,K=old(change) local bars=f.clone(f.bar)
    events(f) B.Open() B.RefreshMenu() same(bars,f.bar,"broken") assert(f.writes==0 and not K.Active())
    K.Automatic() local ok,r=K.Undo() assert(ok,table.concat(r and r.rows or {"nichts"},"\n")) same(bars,f.bar,"broken undo") assert(not K.Active())
end
-- A rogue of the default mode: the page of stealth comes with the switch, and what lay there comes back with "Undo".
do
    local f,B,K,boxes=old(nil,"ROGUE",retail and 260 or 2)
    f.env.C_ActionBar.GetBonusBarIndexForSlot=function(slot) return math.floor((slot-1)/12)+1 end
    local known={} for _,x in ipairs(f.spells) do known[x.spellID]=true end
    for id,name in pairs({[1784]="Stealth",[6770]="Sap",[1833]="Cheap Shot"}) do if not known[id] then f.spells[#f.spells+1]=X.spell(id,name) end end
    f.bar[75],f.bar[80]={kind="item",id=5512},{kind="spell",id=f.spells[1].spellID}
    local bars=f.clone(f.bar) events(f) same(bars,f.bar,"rogue login") assert(#boxes==1 and f.writes==0)
    boxes[1].OnAccept() assert(K.Active() and f.bar[81] and f.bar[81].id==1833 and f.bar[80].id~=bars[80].id and not f.bar[68],"rogue page")
    assert(K.Undo()) same(bars,f.bar,"rogue undo") assert(B.OldMode())
end
-- Off stays off and is asked nothing. Keypad users are asked nothing. A new character starts on the keypad.
do
    local f,B,K,boxes=old(function(s) s.enabled=false end) events(f) assert(#boxes==0 and f.writes==0)
    f,B,K,boxes=old(function(s) s.profile="tartarus" s.tartarus={links={}} s.managed,s.undo={},nil end) events(f) for _,b in ipairs(boxes) do assert(not b.text:find("keypad only",1,true)) end
    f,B,K,boxes=old(function(s) for k in pairs(s) do s[k]=nil end s.slots,s.managed,s.protected={},{},{} end)
    B.Open() click(B.window.enable) assert(B.state.profile=="tartarus" and not K.Active() and f.writes==0)
    events(f) assert(#boxes==0 and f.writes==0)
end
print("keypad only ok",client)
