-- Zentrale #29, 23.12.2026: a fresh account has nothing bound to action bar 3. The sequence existed but was never
-- placed, because its place was only found through the key. It lies there now, the missing key is named and never set.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,show,copy=L.start,L.X.show,L.X.copy
local clients=ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local F1,F2="MULTIACTIONBAR2BUTTON1","MULTIACTIONBAR2BUTTON2"
local function fresh(client,class,level,spec)
    local f,B,K=start(client,class,level,nil,spec)
    f.commands.F,f.commands.G="INTERACTTARGET",nil
    f.keys[F1],f.keys[F2]=nil,nil
    for _,name in ipairs({"SetBinding","SaveBindings","SetBindingMacro"}) do f.env[name]=function() error("binding written") end end
    return f,B,K
end
local function route(K,key) for _,line in ipairs(K.RouteLines()) do if line.key==key then return line end end end
for _,client in ipairs(clients) do
    for _,case in ipairs(client=="Retail" and {{"DRUID",90,104},{"MAGE",90}} or {{"PALADIN",20},{"MAGE",20}}) do
        local class,level,spec=unpack(case)
        -- With keys, for comparison.
        local g,C,A=start(client,class,level,nil,spec)
        assert(A.Automatic()) g.wait()
        local f,B,K=fresh(client,class,level,spec)
        local plan=assert(K.Preview())
        assert(not f.bar[49] and #plan.rows>0)
        assert(K.Automatic()) f.wait()
        assert(f.bar[49] and f.bar[49].name:find("^NRFRot%d+$"),client.." "..class.." F stays empty\n"..show(copy(f.bar)))
        assert(show(copy(f.bar))==show(copy(g.bar)),"same layout as with keys\n"..show(copy(f.bar)).."\n--\n"..show(copy(g.bar)))
        local line=route(K,"F")
        assert(line.reason=="key" and line.text:find("Action Bar 3, button 1",1,true) and line.text:find("INTERACTTARGET",1,true),line.text)
        -- It stays there after the next events and a new spell.
        local writes=f.writes
        f.event("ACTIONBAR_SLOT_CHANGED",0) f.tell("SPELLS_CHANGED") f.wait()
        assert(f.writes==writes and next(B.state.protected)==nil and B.state.managed[49])
        -- The player binds the key: same place, now it starts the sequence.
        f.commands.F,f.keys[F1]=F1,"F"
        f.event("UPDATE_BINDINGS") f.wait()
        line=route(K,"F")
        assert(line.reason~="key",line.text)
        assert(K.Automatic() and f.bar[49].name:find("^NRFRot") and next(B.state.protected)==nil)
    end
    -- A button that already belongs to another key is not used, a foreign action there stays without a click.
    local f,B,K=fresh(client,"MAGE",client=="Retail" and 90 or 20)
    f.keys[F1]="T"
    K.Automatic() f.wait()
    assert(not f.bar[49],"button with another key was used")
end
print("test_class_keyless: ok")
