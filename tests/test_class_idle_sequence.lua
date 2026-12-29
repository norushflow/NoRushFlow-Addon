-- Zentrale #80: a talent or a stance goes away and with it the last spell of the sequence on F or G. The new draft is empty, so the
-- sequence was never updated and kept a spell nobody has any more. Now the key gets empty, says so, and fills again with the spell.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=L.X
local client=ONLY({"Retail","Forever"})[1]
local function begin(class,spec,level,lost)
    local p for _,x in ipairs(X.profiles) do if x.client==client and x.class==class and x.spec==spec then p=x end end
    local f,B,K=L.start(client,class,level,nil,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.env.EditMacro=function(i,_,_,body) f.list[i-120].body=body return i end
    f.said={} f.env.print=function(t) f.said[#f.said+1]=tostring(t) end
    function f.book(without) f.spells={}
        local there
        for _,s in ipairs(p.spells) do if s.id==lost and not without or s.id~=lost and s.level<=level and s.source~="?" and s.source~="T" then
            f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) there=there or s.id==lost end end
        if not there and not without then f.spells[#f.spells+1]=X.spell(lost,"Lost spell") end
    end
    function f.news() f.tell("SPELLS_CHANGED") f.tell("PLAYER_TALENT_UPDATE") f.wait() f.wait() end
    return f,B,K
end
local function told(f) for _,t in ipairs(f.said) do if t:find("sequence without a learned spell",1,true) then return true end end return false end
for _,c in ipairs(client=="Retail" and {{"PALADIN",70,19,53385,50},{"MAGE",64,13,190356,50},{"SHAMAN",263,24,188443,50},{"EVOKER",1467,15,359073,49}}
    or {{"ROGUE",2,30,13877,50}}) do
    local class,spec,level,lost,slot=unpack(c) local who=client.." "..class.." "..spec
    -- The spell goes.
    local f,B,K=begin(class,spec,level,lost)
    f.book() local empty=X.show(X.copy(f.bar)) assert(K.Automatic(),who) f.rest()
    local old=f.bar[slot] and f.bar[slot].name
    assert(old,who.." has a sequence to begin with")
    f.combat=true f.book(true) f.news()
    assert(f.bar[slot] and f.bar[slot].name==old,who.." nothing in combat")
    f.combat=false
    -- An empty spellbook is no answer.
    f.spells={} f.news()
    assert(f.bar[slot] and f.bar[slot].name==old and not told(f),who.." nothing with an empty spellbook")
    f.book(true) f.news()
    assert(not f.bar[slot],who.." key is free\n"..X.show(X.copy(f.bar))) assert(told(f),who.." says so")
    local writes=f.writes f.news() f.tell("PLAYER_ENTERING_WORLD") f.wait() f.wait() assert(f.writes==writes and not f.bar[slot],who.." rests")
    f.menu() K.Automatic() f.rest() assert(not f.bar[slot],who.." Automatic does not bring it back")
    f.spells={} f.news() assert(not f.bar[slot],who.." an empty spellbook does not bring it back")
    -- It comes back.
    f.book() f.news() assert(f.bar[slot] and f.bar[slot].name==old,who.." comes back\n"..X.show(X.copy(f.bar)))
    f.book(true) f.news() assert(not f.bar[slot],who.." again")
    f.menu() while K.CanUndo() do assert(K.Undo(),who.." undo") end assert(X.show(X.copy(f.bar))==empty,who.." undo gives the first bars back\n"..X.show(X.copy(f.bar)))
    -- Automatic finds it as well, without an event before.
    f,B,K=begin(class,spec,level,lost) f.book() assert(K.Automatic()) f.book(true) assert(K.Automatic()) assert(not f.bar[slot],who.." Automatic")
    assert(table.concat(K.report.rows,"\n"):find("sequence without a learned spell",1,true),who.." report")
    -- An edited sequence stays, an own macro only until the click (zentrale #80).
    f,B,K=begin(class,spec,level,lost) f.book() assert(K.Automatic()) f.rest()
    for _,r in ipairs(f.N.ReadDPSSequences()) do if r.key==f.bar[slot].name then r.presetCustom=true end end
    local name=f.bar[slot].name f.book(true) f.news() assert(f.bar[slot] and f.bar[slot].name==name,who.." edited sequence stays")
    f.menu() K.Automatic() assert(f.bar[slot] and f.bar[slot].name==name,who.." edited sequence stays with Automatic")
    f,B,K=begin(class,spec,level,lost) f.list={{name="Mine",icon=1,body="/say mine"}} f.bar[slot]={kind="macro",id=121,name="Mine"}
    f.book(true) f.news() assert(f.bar[slot].name=="Mine",who.." own macro stays without a click")
    f.book() K.Automatic() assert(f.bar[slot] and f.bar[slot].name~="Mine" and f.list[1].name=="Mine",who.." own macro makes room")
end
print("ok",client)
