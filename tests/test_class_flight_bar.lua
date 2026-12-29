-- The skyriding bar: the NoRushFlow pattern with the first setup of a character (zentrale #80), or the arrangement a player stored by
-- command, placed on the others by itself (zentrale #52).
if not ONLY or not ONLY({"Retail"})[1] then print("flight bar: Retail only, through tests/run.lua") return end
local F=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=F.X
-- Buttons 1, 4, 5 and 7 as in the report. The IDs here are only test values, the add-on reads the real slots.
local own={[121]=372608,[124]=425782,[125]=361584,[127]=403092}
local function world(class,db)
    local f,B,K=F.start("Retail",class,80)
    for _,s in ipairs({{372608,"Surge Forward"},{372610,"Skyward Ascent"},{425782,"Second Wind"},{361584,"Whirling Surge"},{403092,"Aerial Halt"}}) do
        f.spells[#f.spells+1]=X.spell(s[1],s[2])
    end
    f.N.db.flightBar=db
    return f,B,B.Flight
end
local function flight(f) local out={} for slot=121,132 do if f.bar[slot] then out[slot]=f.bar[slot].id end end return out end
local function normal(f) local out={} for slot,a in pairs(f.bar) do if slot<121 or slot>132 then out[slot]=a end end return X.show(X.copy(out)) end
local function is(f,want) local now=flight(f) for slot=121,132 do if now[slot]~=want[slot] then return false end end return true end

-- Without a setup and without the command nothing happens.
local f,B,A=world("MAGE")
f.bar[121]={kind="spell",id=372610}
assert(A.Apply() and f.writes==0 and f.bar[121].id==372610)
f.bar[121]=nil
assert(not A.Store() and not f.N.db.flightBar,"an empty bar was stored")
for slot,id in pairs(own) do f.bar[slot]={kind="spell",id=id} end
f.combat=true
assert(not A.Store())
f.combat=false
assert(A.Store() and f.writes==0)
local db=f.N.db.flightBar
assert(db.slots[1].id==372608 and db.slots[4].id==425782 and db.slots[5].id==361584 and db.slots[7].id==403092 and not db.slots[2])

-- Another character with the default bar and normal actions.
local g,_,C=world("PALADIN",db)
g.bar={[1]={kind="spell",id=99901},[7]={kind="item",id=9},[121]={kind="spell",id=372610},[122]={kind="spell",id=372608},[128]={kind="item",id=77}}
local before,start=normal(g),flight(g)
g.combat=true
assert(not C.Apply() and g.writes==0,"written in combat")
g.combat=false
g.env.C_ActionBar.HasBonusActionBar=function() return true end
assert(not C.Apply() and g.writes==0,"written while skyriding")
g.env.C_ActionBar.HasBonusActionBar=function() return false end
assert(C.Apply(),X.show(X.copy(g.bar)))
local want={[128]=77} for slot,id in pairs(own) do want[slot]=id end
assert(is(g,want),X.show(X.copy(g.bar)))
assert(normal(g)==before,"a normal slot changed")
-- What the player changes afterwards stays.
g.bar[124]=nil
local writes=g.writes
assert(C.Apply() and g.writes==writes and not g.bar[124])
g.bar[124]={kind="spell",id=425782}
assert(C.Undo() and is(g,start),X.show(X.copy(g.bar)))
assert(normal(g)==before and C.Apply() and is(g,start),"came back after undo")
-- A spell not learned yet waits, the rest is placed.
local h,_,D=world("PALADIN",db)
h.env.C_SpellBook.IsSpellKnown=function(id) return id~=403092 end
assert(not D.Apply() and h.bar[121].id==372608 and not h.bar[127])
h.env.C_SpellBook.IsSpellKnown=function() return true end
assert(D.Apply() and is(h,own))

-- A new character: the first setup is enough, nothing was stored before. Foreign content, bar 4 and general keys stay.
local function setup(f,K) local result f.env.C_Timer.After=function(_,fn) f.timers[#f.timers+1]=fn end K.RunSetup(function(r) result=r end) f.wait() return result end
local n,NB,N=world("MONK")
for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do n.env[name].numButtonsShowable=12 end
n.bar[122]={kind="spell",id=403092} n.bar[125]={kind="spell",id=372608} n.bar[126]={kind="spell",id=361584} n.bar[130]={kind="item",id=77}
n.bar[26]={kind="item",id=9}
local NK=NB.Keypad
assert(setup(n,NK)=="filled",table.concat(NK.report and NK.report.rows or {tostring(NK.reason)},"\n"))
local mine={[130]=77} for slot,id in pairs(own) do mine[slot]=id end
assert(is(n,mine),"first setup: "..X.show(X.copy(n.bar)))
assert(n.bar[26].id==9 and not n.N.db.flightBar,"bar 4 or the account store changed")
-- Setup, "Automatic" and the login again: nothing is written, and what the player changed stays.
writes=n.writes setup(n,NK) assert(NK.Automatic()) n.tell("PLAYER_ENTERING_WORLD") n.wait() assert(n.writes==writes and is(n,mine))
n.bar[124]=nil n.bar[121]={kind="spell",id=372610}
mine[124],mine[121]=nil,372610
assert(NK.Automatic()) n.tell("PLAYER_ENTERING_WORLD") N.events:handler("PLAYER_ENTERING_WORLD") n.wait() assert(is(n,mine),"an own change was replaced")
assert(table.concat(NK.report.rows,"\n"):find("Skyriding bar stays as it is",1,true),"Automatic does not say that it leaves the bar alone")
-- "Undo" back to before the first setup takes the pattern along, but not the own change.
while NK.CanUndo() do assert(NK.Undo()) end
assert(n.bar[121].id==372610 and n.bar[122].id==403092 and n.bar[125].id==372608 and n.bar[126].id==361584 and not n.bar[127],X.show(X.copy(n.bar)))

-- An existing character that never runs the setup keeps its bar, also after a login.
local e,EB,E=world("PRIEST")
e.bar[122]={kind="spell",id=372608}
e.tell("PLAYER_ENTERING_WORLD") e.wait() assert(E.Apply() and e.writes==0 and is(e,{[122]=372608}))
-- Skyriding learned after the setup: the pattern follows by itself.
for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do e.env[name].numButtonsShowable=12 end
e.bar[122]=nil e.env.C_SpellBook.IsSpellKnown=function() return false end
setup(e,EB.Keypad) assert(not next(flight(e)))
e.env.C_SpellBook.IsSpellKnown=function() return true end
e.env.C_Timer.After=function(_,fn) fn() end
E.events:handler("SPELLS_CHANGED") assert(is(e,own),"did not follow: "..X.show(X.copy(e.bar)))
-- A stored arrangement of the player counts instead of the pattern.
local s,SB,S=world("ROGUE",{version=3,slots={[2]={id=372608}}})
for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do s.env[name].numButtonsShowable=12 end
setup(s,SB.Keypad) assert(is(s,{[122]=372608}),X.show(X.copy(s.bar)))

-- Zentrale #80, 8146385480: the setup is a click of its own, also for a character that had the bar long ago.
local function wide(f) for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=12 end
    f.said={} f.env.print=function(line) f.said[#f.said+1]=line end return f end
local function login(f,A) for _,event in ipairs({"PLAYER_ENTERING_WORLD","SPELLS_CHANGED","UPDATE_BONUS_ACTIONBAR","PLAYER_REGEN_ENABLED"}) do f.tell(event) A.events:handler(event) f.wait() end end
local function said(f,text) return table.concat(f.said,"\n"):find(text,1,true)~=nil end
local account={version=1,slots={[1]={id=372608},[4]={id=425782},[5]={id=361584},[7]={id=403092}}}
local function relic(version) return {version=version,undo={[2]={kind="spell",id=403092},[5]={kind="spell",id=372608},[6]={kind="spell",id=361584},[7]={kind="empty"}}} end
-- (a) New character, nothing stored for the account. (b) The monk: settled long ago, emptied by hand, then the setup. With and without
-- the version, from an account with and without a stored bar, and after "zurück".
for _,case in ipairs({{"new"},{"old",relic(1),account},{"no version",relic(),account},{"no account",relic(1)},{"off",{off=true},account}}) do
    local who,rec,db=case[1],case[2],case[3]
    local c,CB,C=world("MONK",db) wide(c) local K=CB.Keypad
    c.env.C_Timer.After=function(_,fn) c.timers[#c.timers+1]=fn end
    c.bar[26]={kind="item",id=9}
    if rec then
        assert(K.Automatic()) for slot=121,132 do c.bar[slot]=nil end c.N.char.flightBar=c.clone(rec)
        if who~="no version" then login(c,C) assert(is(c,{}),who..": a login filled the empty bar") end
        assert(K.Automatic()) assert(is(c,{}),who..": Automatic filled the empty bar")
    end
    assert(setup(c,K)=="filled") assert(is(c,own),who..": "..X.show(X.copy(c.bar)))
    assert(said(c,"Skyriding bar arranged"),who.." not said") assert(c.bar[26].id==9)
    local w=c.writes setup(c,K) login(c,C) assert(c.writes==w,who.." written again")
    -- (d) An own change after that: login, level and "Automatic" leave it.
    c.bar[121]=nil c.bar[124]={kind="spell",id=372610} local changed=flight(c)
    login(c,C) c.tell("PLAYER_LEVEL_UP",80) c.wait() K.Automatic() login(c,C) assert(is(c,changed),who..": the login replaced an own change")
    -- The next setup is a click again, and "zurück" leads to right before it.
    setup(c,K) assert(is(c,own),who.." second setup") assert(C.Undo() and is(c,changed),who.." undo "..X.show(X.copy(c.bar)))
    login(c,C) assert(is(c,changed),who.." came back after undo")
end
-- (c) A slot that is refused, a bar in use, combat or an open macro window: not settled, said, and made up for later, also after a reload.
for _,case in ipairs({"slot","riding","combat","window"}) do for _,reload in ipairs({false,true}) do
    local who=case..(reload and " reload" or "")
    local c,CB,C=world("MONK",account) wide(c) local K=CB.Keypad
    c.env.C_Timer.After=function(_,fn) c.timers[#c.timers+1]=fn end
    assert(K.Automatic()) for slot=121,132 do c.bar[slot]=nil end c.N.char.flightBar=relic(1)
    local place,riding,shut=c.env.PlaceAction,c.env.C_ActionBar.HasBonusActionBar,true
    if case=="slot" then c.env.PlaceAction=function(slot) if shut and slot==124 then return end return place(slot) end
    elseif case=="riding" then c.env.C_ActionBar.HasBonusActionBar=function() return shut end
    elseif case=="combat" then c.combat=true
    else c.env.MacroFrame:Show() end
    K.RunSetup(function() end)
    for _=1,30 do if not said(c,"follows by itself") and c.timers[1] then table.remove(c.timers,1)() end end -- The setup waits up to ten seconds for the bars.
    assert(not c.bar[124] and (case~="slot" or c.bar[121].id==372608),who) assert(c.N.char.flightBar.left and not c.N.char.flightBar.version,who.." counts as done")
    assert(said(c,"follows by itself"),who.." not said: "..table.concat(c.said,"\n"))
    local gone=case=="slot" and not reload if gone then c.bar[121]=nil end -- Emptied by the player in the meantime.
    if reload then -- A new session: only the bar and what is saved are handed over.
        local d,_,D=world("MONK",account) wide(d) d.bar,d.N.char.flightBar=d.clone(c.bar),d.clone(c.N.char.flightBar)
        d.env.C_Timer.After=function(_,fn) d.timers[#d.timers+1]=fn end
        c,C,riding=d,D,d.env.C_ActionBar.HasBonusActionBar
    end
    shut=false c.combat=false c.env.C_ActionBar.HasBonusActionBar=riding
    if case=="window" and not reload then for _=1,3 do c.wait() end c.env.MacroFrame:Hide() local hide=c.env.MacroFrame.scripts.OnHide if hide then hide(c.env.MacroFrame) end end
    if case=="window" and not reload then for _=1,3 do c.wait() end else C.events:handler(reload and "PLAYER_ENTERING_WORLD" or case=="combat" and "PLAYER_REGEN_ENABLED" or "UPDATE_BONUS_ACTIONBAR") c.wait() end
    local want=c.clone(own) if gone then want[121]=nil end
    assert(is(c,want),who.." not made up for: "..X.show(X.copy(c.bar))) assert(c.N.char.flightBar.version==1 and not c.N.char.flightBar.left,who)
end end

-- Counter-cases of the Forever chat (28.12.2026): nothing the player had or has put there gets lost.
local function fresh(bar) local c,CB,C=world("MONK") wide(c) c.items[77]=1 c.env.C_Timer.After=function(_,fn) c.timers[#c.timers+1]=fn end
    for i,id in pairs(bar) do c.bar[120+i]={kind="spell",id=id} end return c,CB.Keypad,C end
local function refuse(c,slot) local place=c.env.PlaceAction c.env.PlaceAction=function(s) if s==slot then return end return place(s) end return function() c.env.PlaceAction=place end end
-- 1. The first click came only halfway: after the second one "zurück" still leads to the state before the first.
do
    local c,K,C=fresh({[1]=372610,[2]=403092}) local before=flight(c) local free=refuse(c,124)
    setup(c,K) assert(not c.bar[124]) free() setup(c,K) assert(is(c,own)) assert(C.Undo() and is(c,before),X.show(X.copy(c.bar)))
end
-- The same where WoW took the old spell off, but put neither the new nor the old one there.
do
    local c,K,C=fresh({[4]=372610}) local before=flight(c)
    local place=c.env.PlaceAction c.env.PlaceAction=function(s) if s==124 then c.bar[124]=nil return end return place(s) end
    setup(c,K) assert(not c.bar[124]) c.env.PlaceAction=place setup(c,K) assert(is(c,own)) assert(C.Undo() and is(c,before),X.show(X.copy(c.bar)))
end
-- 2. and 4. Changed by the player while a slot waits, for the end of combat or for a spell not learned yet: that stays.
do
    local c,K,C=fresh({[1]=361584}) c.combat=true setup(c,K) c.bar[121]={kind="spell",id=372610} c.bar[122]={kind="spell",id=372610}
    c.combat=false login(c,C) assert(is(c,{[121]=372610,[122]=372610,[124]=425782,[125]=361584,[127]=403092}),X.show(X.copy(c.bar)))
    c,K,C=fresh({}) c.env.C_SpellBook.IsSpellKnown=function(id) return id~=425782 end setup(c,K) c.bar[124]={kind="spell",id=372610} login(c,C)
    c.env.C_SpellBook.IsSpellKnown=function() return true end login(c,C) assert(c.bar[124].id==372610 and c.N.char.flightBar.version)
end
-- 3. "zurück" leaves what the player has put there since then. An emptied slot gets its old content.
do
    local c,K,C=fresh({[5]=372608,[7]=361584}) setup(c,K) c.bar[125]={kind="item",id=77} c.bar[124]={kind="spell",id=372610} c.bar[127]=nil
    assert(C.Undo() and is(c,{[125]=77,[124]=372610,[127]=361584}),X.show(X.copy(c.bar)))
end
-- 5. A slot WoW refuses on the way back is not forgotten: said, and "zurück" does the rest.
for _,way in ipairs({"keypad","command"}) do
    local c,K,C=fresh({[2]=403092,[5]=372608}) local before=flight(c) setup(c,K) local free=refuse(c,122)
    if way=="keypad" then assert(K.Undo()) else assert(not C.Undo()) end
    assert(not c.bar[122] and said(c,"not fully put back"),way) login(c,C) assert(not c.bar[121]) free()
    assert(C.Undo() and is(c,before),way..X.show(X.copy(c.bar)))
end
-- 6. "Load" after a clearing: that click owns the skyriding bar, the older keypad step behind the clearing does not take it along.
do
    local c,K,C=fresh({}) setup(c,K) local full,clear=flight(c),c.N.Bars.Clear
    assert(clear.Take(clear.Look(false)) and is(c,full)) c.bar[121]=nil c.bar[122]={kind="spell",id=372608}
    C.Command("laden") local loaded=flight(c) assert(clear.Undo() and K.Undo() and is(c,loaded),X.show(X.copy(c.bar)))
end
print("flight bar pass")
