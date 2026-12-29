-- Zentrale #29, optional: the keypad key bindings. Two real accounts look like the two cases below: WoW defaults, and an
-- older Retail layout with Shift on bar 3 and F, G on bar 2. The model behaves like the client: SetBinding only changes
-- the loaded set, SaveBindings keeps it, LoadBindings drops what was not saved.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,show,copy=L.start,L.X.show,L.X.copy
local clients=ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local function model(client,saved,set,class,level,spec)
    local f,B,K=start(client,class or "MAGE",level or client=="Retail" and 90 or 20,nil,spec)
    local env=f.env
    local bound,writes={},0
    local function load() bound={} for k,v in pairs(saved) do bound[k]=v end end
    load()
    env.Enum.BindingSet={Default=0,Account=1,Character=2}
    env.GetCurrentBindingSet=function() return set end
    env.GetBindingAction=function(key) return bound[key] or "" end
    env.GetBindingKey=function(cmd)
        local list={} for k,v in pairs(bound) do if v==cmd then list[#list+1]=k end end
        table.sort(list) return unpack(list)
    end
    local index=env.C_KeyBindings.GetBindingIndex
    env.C_KeyBindings.GetBindingContextForAction=function() return 1 end
    env.GetBinding=function(i)
        for bar,def in pairs({ACTIONBUTTON=1,MULTIACTIONBAR1BUTTON=1,MULTIACTIONBAR2BUTTON=1,MULTIACTIONBAR3BUTTON=1}) do for n=1,12 do
            if index(bar..n)==i then return bar..n,"TEST",env.GetBindingKey(bar..n) end
        end end
    end
    env.GetBindingName=function(cmd) return "<"..cmd..">" end
    env.SetBinding=function(key,cmd)
        assert(not f.combat,"binding in combat") writes=writes+1
        if f.refuse==key and cmd then return false end
        bound[key]=cmd return true
    end
    env.SaveBindings=function(which) assert(which==set) saved={} for k,v in pairs(bound) do saved[k]=v end f.saves=(f.saves or 0)+1 end
    env.LoadBindings=function(which) assert(which==set) load() end
    B.state.enabled=true B.Tartarus.Select(true)
    return f,B,K,function() return bound,saved,writes end
end
if ...=="fixture" then return {model=model,L=L} end
local function same(a,b) return show(copy(a))==show(copy(b)) end
local function text(t) local l={} for k,v in pairs(t) do l[#l+1]=k.."="..v end table.sort(l) return table.concat(l," ") end
local function defaults()
    local t={Q="STRAFELEFT",E="STRAFERIGHT",F="INTERACTTARGET",["SHIFT-1"]="ACTIONPAGE1",["CTRL-X"]="OTHER"}
    for i=1,7 do t[tostring(i)]="ACTIONBUTTON"..i end
    return t
end
local function older()
    local t={["CTRL-X"]="OTHER",["CTRL-2"]=clients[1]=="Retail" and "MULTIACTIONBAR2BUTTON8" or nil,F="MULTIACTIONBAR1BUTTON1",G="MULTIACTIONBAR1BUTTON2"}
    for i,k in ipairs({"1","2","3","6","7","Q","E"}) do t[k]="ACTIONBUTTON"..i t["SHIFT-"..k]="MULTIACTIONBAR2BUTTON"..i end
    return t
end
local want=older() want["CTRL-2"]=nil
want.F,want.G="MULTIACTIONBAR2BUTTON1","MULTIACTIONBAR2BUTTON2"
for i,k in ipairs({"1","2","3","6","7","Q","E"}) do want["SHIFT-"..k]="MULTIACTIONBAR1BUTTON"..i end
-- The rest of the 3 x 12 grid, the same in both clients. A key with another use of the player stays (CTRL-X above).
do
    for n,k in ipairs({"F8","F10","8","9","0"}) do want[k]="ACTIONBUTTON"..(n+7) want["SHIFT-"..k]="MULTIACTIONBAR1BUTTON"..(n+7) end
    for n,k in ipairs({"4","SHIFT-4","CTRL-Q","CTRL-X","CTRL-E","CTRL-2","CTRL-3","CTRL-4","X","SHIFT-X"}) do
        if k~="CTRL-X" then want[k]="MULTIACTIONBAR2BUTTON"..(n+2) end
    end
end
local plain=want
local function goal(client)
    local t={} for k,v in pairs(plain) do t[k]=v end
    if client=="Retail" then t["SHIFT-M"],t.F11="OPENALLBAGS","TOGGLEFPS" end
    return t
end
for _,client in ipairs(clients) do
    for number,case in ipairs({defaults,older}) do
        local set=number
        -- CTRL-X has another use, stays and is named.
        want=goal(client)
        local before=case()
        local f,B,K,look=model(client,case(),set)
        -- Automatic and preview never touch a key.
        K.Preview() K.Automatic() f.wait()
        assert(select(3,look())==0,"automatic wrote a key")
        local p=assert(K.Keys.Preview())
        assert(select(3,look())==0,"preview wrote a key")
        local list=table.concat(p.rows,"\n")
        assert(list:find(set==1 and "all characters" or "this character only",1,true),list)
        if number==1 then
            assert(list:find("<STRAFELEFT>  ·  has no key left",1,true) and list:find("4  ·  <ACTIONBUTTON4>  →  <MULTIACTIONBAR2BUTTON3>",1,true),list)
        else assert(not list:find("no key left",1,true),list) end
        assert(list:find("<OTHER>  ·  stays, in use",1,true),list)
        assert(K.Keys.Confirm())
        local bound,saved=look()
        assert(text(bound)==text(want) and text(saved)==text(want) and f.saves==1,text(bound))
        -- The keypad finds all its places afterwards.
        assert(K.Automatic(),table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n")) f.wait()
        assert(f.bar[49] and f.bar[49].name:find("^NRFRot"),show(copy(f.bar)))
        for _,line in ipairs(K.RouteLines()) do assert(line.key~="F" or line.reason~="key",line.text) end
        -- Nothing left to do: no further write.
        local writes=select(3,look())
        p=assert(K.Keys.Preview())
        assert(#p.changes==0 and K.Keys.Confirm() and select(3,look())==writes)
        -- A key changed by the player stays, the rest goes back.
        f.env.SetBinding("G","JUMP") f.env.SaveBindings(set)
        assert(K.Keys.CanUndo() and K.Keys.Undo() and not K.Keys.CanUndo())
        before.G="JUMP"
        assert(text(select(2,look()))==text(before),text(select(2,look())))
    end
    -- Combat, an open options window and a refused key change nothing.
    local f,B,K,look=model(client,defaults(),1)
    f.combat=true
    assert(not K.Keys.Preview()) f.combat=false
    f.env.SettingsPanel={IsShown=function() return true end}
    local _,reason=K.Keys.Preview() assert(reason=="keysOpen") f.env.SettingsPanel=nil
    assert(K.Keys.Preview()) f.combat=true
    local ok,why=K.Keys.Confirm() assert(not ok and why=="combat" and select(3,look())==0) f.combat=false
    assert(K.Keys.Preview()) f.env.SetBinding("X","ACTIONBUTTON2")
    ok,why=K.Keys.Confirm() assert(not ok and why=="stale","a changed list needs a new look") f.env.SetBinding("X",nil)
    assert(K.Keys.Preview()) f.refuse="E"
    ok,why=K.Keys.Confirm() assert(not ok and why=="keysFailed" and not f.saves and not K.Keys.CanUndo())
    assert(text((look()))==text(defaults()),text((look())))
end
-- The page: hidden behind "Advanced", its own confirmation, every other button drops the list.
for _,client in ipairs(clients) do
    want=goal(client)
    local f,B,K,look=model(client,defaults(),2)
    B.Open()
    local w=B.window
    local m=w.keypad
    local function click(b) b.scripts.OnClick(b) end
    assert(not m.keys.shown and not m.keysConfirm.shown and not m.keysUndo.shown and m.advanced.shown)
    click(m.advanced) assert(m.keys.shown and m.keysUndo.shown and not m.keysConfirm.shown)
    click(m.keys) assert(m.keysConfirm.shown and not m.keys.shown and select(3,look())==0)
    click(m.preview) assert(not m.keysConfirm.shown and not K.Keys.shown and m.confirm.shown and not m.advanced.shown)
    click(m.automatic) assert(select(3,look())==0)
    click(m.advanced) click(m.keys) click(m.keysConfirm)
    assert(text((look()))==text(want) and not m.keysConfirm.shown and m.keysUndo.shown)
    click(m.keysUndo) assert(text((look()))==text(defaults()))
end
-- WoW's second key on the places of 9 and 0 goes in both clients, Shift-M and F11 are offered in Retail. A use of the player stays.
for _,client in ipairs(clients) do
    local retail=client=="Retail"
    local function saved()
        local t=older()
        t["-"],t["="],t["SHIFT-M"],t.F11,t.B="ACTIONBUTTON11","ACTIONBUTTON12","TOGGLEBATTLEFIELDMINIMAP","TOGGLEBAG3","OPENALLBAGS"
        return t
    end
    local f,B,K,look=model(client,saved(),1)
    local list=table.concat(assert(K.Keys.Preview()).rows,"\n")
    for i,line in ipairs({"-  ·  <ACTIONBUTTON11>  →  not bound","=  ·  <ACTIONBUTTON12>  →  not bound","<TOGGLEBATTLEFIELDMINIMAP>  →  <OPENALLBAGS>",
        "F11  ·  <TOGGLEBAG3>  →  <TOGGLEFPS>"}) do assert((list:find(line,1,true)~=nil)==(retail or i<3),line.."\n"..list) end
    assert(select(3,look())==0 and K.Keys.Confirm())
    local bound=look()
    assert(not bound["-"] and not bound["="] and bound["9"]=="ACTIONBUTTON11" and bound["0"]=="ACTIONBUTTON12"
        and bound["SHIFT-M"]==(retail and "OPENALLBAGS" or "TOGGLEBATTLEFIELDMINIMAP") and bound.F11==(retail and "TOGGLEFPS" or "TOGGLEBAG3") and bound.B=="OPENALLBAGS",text(bound))
    assert(#assert(K.Keys.Preview()).changes==0)
    assert(K.Keys.Undo() and text(select(2,look()))==text(saved()),text(select(2,look())))
    -- Own uses, also of 9 itself: then the second key is the only way to that place and stays.
    local own=saved() own["-"],own["9"],own["SHIFT-M"],own.F11="ACTIONBUTTON11","INTERACTTARGET","TOGGLEMOUNT","CLICK Mine:LeftButton"
    f,B,K,look=model(client,own,1)
    list=table.concat(assert(K.Keys.Preview()).rows,"\n")
    assert(not retail or list:find("<TOGGLEMOUNT>  ·  stays, in use",1,true) and list:find("<CLICK Mine:LeftButton>  ·  stays, in use",1,true),list)
    assert(K.Keys.Confirm()) bound=look()
    assert(bound["-"]=="ACTIONBUTTON11" and bound["9"]=="INTERACTTARGET" and bound["SHIFT-M"]=="TOGGLEMOUNT" and bound.F11=="CLICK Mine:LeftButton",text(bound))
end
-- WoW's own defaults on the grid keys move and are named, an own use and a slot with an own macro stay.
for _,client in ipairs(clients) do
    local function saved()
        local t=older()
        for i,k in ipairs({"8","9","0"}) do t[k]="ACTIONBUTTON"..(i+7) end
        t.F8,t.F10,t["SHIFT-4"],t["CTRL-2"],t.X="TOGGLEBAG4","TOGGLEBAG2","ACTIONPAGE4","BONUSACTIONBUTTON2","SITORSTAND"
        t["CTRL-3"],t["SHIFT-8"]="INTERACTTARGET","MULTIACTIONBAR1BUTTON8"
        return t
    end
    local f,B,K,look=model(client,saved(),1)
    f.list={{name="Mine",icon=1,body="/say mine"}}
    f.bar[9]={kind="macro",id=121,name="Mine"}
    f.bar[68]={kind="item",id=9} if f.items then f.items[9]=1 else f.env.C_Item.GetItemCount=function() return 1 end end
    local list=table.concat(assert(K.Keys.Preview()).rows,"\n")
    for _,line in ipairs({"9  ·  <ACTIONBUTTON9>  ·  stays, in use","Shift+8  ·  <MULTIACTIONBAR1BUTTON8>  ·  stays, in use",
        "CTRL-3  ·  <INTERACTTARGET>  ·  stays, in use","F8  ·  <TOGGLEBAG4>  →  <ACTIONBUTTON8>","<TOGGLEBAG4>  ·  has no key left","8  ·  <ACTIONBUTTON8>  →  <ACTIONBUTTON10>"}) do
        assert(list:find(line,1,true),line.."\n"..list)
    end
    assert(K.Keys.Confirm())
    local bound=look()
    assert(bound["9"]=="ACTIONBUTTON9" and bound["SHIFT-8"]=="MULTIACTIONBAR1BUTTON8" and bound["CTRL-3"]=="INTERACTTARGET")
    assert(bound["8"]=="ACTIONBUTTON10" and bound["0"]=="ACTIONBUTTON12" and bound.X=="MULTIACTIONBAR2BUTTON11")
    assert(f.bar[9].name=="Mine" and f.bar[68].id==9)
    -- After Automatic the keys still do what the list said, nothing is left to change.
    assert(K.Automatic(),table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n")) f.wait()
    -- The click has cleared the two slots, their keys can follow now.
    assert(not (f.bar[9] and f.bar[9].name=="Mine") and not (f.bar[68] and f.bar[68].kind=="item"))
    if #assert(K.Keys.Preview()).changes>0 then assert(K.Keys.Confirm()) f.wait() assert(#assert(K.Keys.Preview()).changes==0) end
    assert(K.Keys.Undo() and text(select(2,look()))==text(saved()),text(select(2,look())))
end
print("test_class_keypad_keys: ok")
