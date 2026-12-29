-- Astra review of 28.12.2026, B6 and B11: nothing leaves the bars while nothing certain takes its place, and a result that is not complete says
-- so. Every new character of both clients is let through.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=L.X
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local function at(f,slot) local a=f.bar[slot] return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function start(class,level,spec,saved) local f,B,K=L.start(client,class or "MAGE",level or 60,saved,spec or retail and 62 or 1) f.env.print=function() end f.items[7]=1 return f,B,K end
local function item() return {kind="item",id=7} end
local function setup(f,K) local r,why K.RunSetup(function(a,b) r,why=a,b end) f.wait() return r,why end
local function rows(K) return table.concat(K.report and K.report.rows or {},"\n") end

-- B6. An empty spellbook: nothing is cleared, by no way, and it is said.
do
    local f,B,K=start() f.spells={} f.bar[1],f.bar[72],f.bar[49]=item(),item(),item()
    -- Counted by hand: the fixture allows fewer timers in one go than the setup waits (19 times half a second).
    local wait,r,why={} f.env.C_Timer.After=function(_,fn) wait[#wait+1]=fn end K.RunSetup(function(a,b) r,why=a,b end)
    for _=1,40 do local fn=table.remove(wait,1) if fn then fn() end end
    assert(r=="failed" and why=="book" and at(f,1)=="item 7" and at(f,72)=="item 7" and at(f,49)=="item 7" and not K.CanUndo(),"setup: "..tostring(r).." "..at(f,1))
    assert(not K.Automatic() and at(f,1)=="item 7" and rows(K):find("spellbook cannot be read",1,true),rows(K))
    -- The same bars, spells known a moment later: the waiting setup goes on by itself.
    f,B,K=start() local book=f.spells f.spells={} f.bar[1]=item()
    local due={} f.env.C_Timer.After=function(_,fn) due[#due+1]=fn end
    local got K.RunSetup(function(a) got=a end) table.remove(due,1)() assert(not got and at(f,1)=="item 7") f.spells=book
    for _=1,30 do local fn=table.remove(due,1) if fn then fn() end end assert(got=="filled" and at(f,1)~="item 7",tostring(got))
    -- Filled bars and a spellbook that is empty for a moment, as after a login: they stay.
    local before=X.show(X.copy(f.bar)) f.spells={} f.tell("SPELLS_CHANGED") for _=1,60 do local fn=table.remove(due,1) if fn then fn() end end
    assert(X.show(X.copy(f.bar))==before,"cleared while the spellbook was empty")
end
-- Every class as a new character with the spells the data name for its first level, and the least a character ever has.
do
    local first,seen={DEATHKNIGHT=8,DEMONHUNTER=8,EVOKER=10},0
    for _,p in ipairs(X.profiles) do if p.client==client then for _,least in ipairs({false,true}) do
        local level=retail and first[p.class] or 1
        local f,B,K=start(p.class,level,p.spec)
        f.spells={}
        if least then f.learn(6603,"Auto Attack")
        else for _,s in ipairs(p.spells) do if s.level<=level then f.learn(s.id,s.name,s.rank>0 and s.rank or nil) end end end
        assert(#f.spells>0,p.class.." has no spell in the data")
        if least then f.bar[1],f.bar[72]=item(),item() end
        local r,why=setup(f,K)
        local who=p.class.." "..p.spec.." level "..level..(least and " auto attack" or "")..": "..tostring(r).." "..tostring(why)
        if least then
            -- Only "Auto Attack": no key of the layout can use it. Nothing leaves the bars, nothing is called filled, the reason is said.
            assert(r=="failed" and why=="noTarget" and at(f,1)=="item 7" and at(f,72)=="item 7" and not K.CanUndo() and not K.Active(),who.." "..at(f,1).." "..at(f,72))
            assert(rows(K):find("No spell in the spellbook fits",1,true) and K.report.placed==0 and not B.state.setupOpen,rows(K))
            assert(K.Label(f.project.SetupSteps.Answer(r,why).why):find("Nothing was changed",1,true))
        else
            assert(why~="book" and (r=="filled" or r=="partly"),who)
            local n=0 for slot in pairs(f.bar) do if slot<=120 then n=n+1 end end assert(n>0,p.class.." "..p.spec..": nothing placed")
        end
        seen=seen+1
    end end end
    assert(seen>=(retail and 70 or 50),seen)
end

-- B6. Known spells that no key can use, on the same two slots. "Automatic", "Preview" and an own mount change nothing about it. One usable
-- spell is enough, also where it lies in its place already, and "Clear" stays what it is.
do
    for _,known in ipairs({{6603,"Auto Attack"},{990001,"Something new"}}) do
        local f,B,K=start() f.spells={} f.learn(unpack(known)) f.bar[1],f.bar[72]=item(),item()
        f.env.C_MountJournal={GetMountIDs=function() return {6} end,GetMountInfoByID=function(i) if i==6 then return "Horse",458,1,false,true,1,false,false,nil,false,true,6 end end,
            Pickup=function() f.cursor={kind="summonmount",id=268435455} end}
        local writes=f.writes
        assert(not K.Automatic() and K.report.why=="noTarget" and not K.Preview() and K.reason=="noTarget")
        assert(f.writes==writes and at(f,1)=="item 7" and at(f,72)=="item 7" and not K.CanUndo(),known[2]..": "..at(f,1).." "..at(f,72))
        f.spells[#f.spells+1]=L.X.spell(116,"Frostbolt",1)
        assert(setup(f,K)=="filled" and K.report.placed>0 and at(f,72)=="-",known[2].." with a spell: "..rows(K))
        local writes=f.writes assert(K.Automatic() and f.writes==writes,"already in place")
        while K.CanUndo() do assert(K.Undo()) end assert(at(f,1)=="item 7" and at(f,72)=="item 7","back")
        f.spells={} f.learn(unpack(known)) assert(B.Clear.Take(B.Clear.Look(false)) and at(f,1)=="-" and at(f,72)=="-","clear on purpose")
        assert(B.Clear.Undo() and at(f,1)=="item 7" and at(f,72)=="item 7")
    end
end

-- B6. No room for a character macro: what lies on F and G stays, and the setup does not say "filled".
do
    local f,B,K=start("DRUID",retail and 80 or 24,retail and 104 or nil)
    for i=1,30 do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
    local create=f.env.CreateMacro f.env.CreateMacro=function(...) if #f.list>=30 then error("WoW: no more macros") end return create(...) end
    f.bar[49]=item()
    local r=setup(f,K)
    assert(r=="partly" and at(f,49)=="item 7" and #f.list==30,"F holds "..at(f,49).." result "..tostring(r).." macros "..#f.list.." last "..f.list[#f.list].name)
    assert(K.report.why=="macroRoom" and K.report.open>0 and rows(K):find("No free character macro slot",1,true),rows(K))
    assert(f.bar[1],"the rest is filled all the same")
    local answer=f.project.SetupSteps.Answer("partly") assert(answer.why=="macroRoom" and K.Label(answer.why):find("What was there stays",1,true))
    while K.CanUndo() do assert(K.Undo()) end assert(at(f,49)=="item 7" and not f.bar[1])
    -- Control: one macro less, both sequences fit.
    f,B,K=start("DRUID",retail and 80 or 24,retail and 104 or nil) f.bar[49]=item()
    assert(setup(f,K)=="filled" and f.bar[49].kind=="macro")
end
-- B6. F belongs to something else in WoW. The key is not bound, the slot is filled as before, and the key is named on its own.
do
    local f,B,K=start() f.keys[f.commands.F]=nil f.commands.F="INTERACTTARGET"
    local r=setup(f,K)
    assert(f.commands.F=="INTERACTTARGET" and r=="filled",tostring(r))
    local answer=f.project.SetupSteps.Answer(r)
    assert(answer.keys=="F","named: "..tostring(answer.keys))
    f,B,K=start() setup(f,K) assert(f.project.SetupSteps.Answer("filled").keys==nil,"control")
end

-- B11. A rebuild for a new matrix that leaves a slot open is not done: the hint stays, also after the login, until it has worked.
do
    local class,level,spec=retail and "MONK" or "PRIEST",retail and 80 or 60,retail and 270 or 1
    for _,refuse in ipairs({true,false}) do
        local f,B,K=start(class,level,spec)
        assert(K.Automatic()) B.state.keypad.matrix=1 assert(K.Outdated(),"due")
        f.bar[1]=nil
        local put=f.env.PlaceAction
        if refuse then f.env.PlaceAction=function(i) if i~=1 then return put(i) end end end
        assert(K.Automatic()==not refuse and (K.Outdated()==true)==refuse,"refused "..tostring(refuse)..": due "..tostring(K.Outdated()))
        local g,_,K2=start(class,level,spec,f)
        if refuse then local place=g.env.PlaceAction g.env.PlaceAction=function(i) if i~=1 then return place(i) end end end
        local before=X.show(X.copy(g.bar))
        g.tell("PLAYER_ENTERING_WORLD") g.wait() g.wait()
        assert((K2.Outdated()==true)==refuse,"after the login: "..tostring(K2.Outdated()))
        for slot,v in pairs(X.copy(f.bar)) do assert(X.copy(g.bar)[slot]==v,"a finished slot moved: "..slot) end
        if refuse then
            -- Taken back on purpose: no reminder. Done at last: no reminder.
            local h,_,K3=start(class,level,spec,g) assert(K3.Automatic() and h.bar[1] and not K3.Outdated(),"done at last")
            assert(K2.Undo() and not (K2.Outdated() and g.N.Bars.state.keypad.declined~=g.N.Bars.gridVersion),"undo is no reason for a reminder")
        end
    end
end
-- B11. The macros of the layout have no room, so F and G stay open: the hint stays as well, also after a login, until one click has found
-- room. Taken back on purpose it is quiet. With room from the start nothing is left to say.
do
    local class,level,spec=retail and "MONK" or "PRIEST",retail and 80 or 60,retail and 270 or 1
    local function full(f) local make=f.env.CreateMacro f.env.CreateMacro=function(...) if #f.list>=30 then error("WoW: no more macros") end return make(...) end end
    for _,case in ipairs({"room later","undo","room"}) do
        local f,B,K=start(class,level,spec) full(f)
        assert(K.Automatic()) B.state.keypad.matrix=1 assert(K.Outdated(),"due")
        for slot,a in pairs(f.bar) do if a.kind=="macro" then f.bar[slot]=nil end end
        f.list={} for i=1,case=="room" and 1 or 30 do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
        f.bar[49]=item()
        local r=setup(f,K)
        if case=="room" then assert(r=="filled" and not K.Outdated() and B.state.keypad.unfinished==nil,"control: "..tostring(r))
        else
            assert(r=="partly" and K.report.why=="macroRoom" and at(f,49)=="item 7","result "..tostring(r))
            assert(K.Outdated(),"the hint is gone although F is open")
            assert(setup(f,K)=="partly" and K.Outdated(),"gone after the second click")
            local g,B2,K2=start(class,level,spec,f) full(g)
            g.tell("PLAYER_ENTERING_WORLD") g.wait() g.wait()
            assert(K2.Outdated(),"the hint is gone after the login")
            if case=="undo" then while K2.CanUndo() do assert(K2.Undo()) end assert(not K2.Outdated(),"offered again after undo")
            else
                for _=1,4 do table.remove(g.list) end
                assert(setup(g,K2)=="filled" and g.bar[49].kind=="macro" and not K2.Outdated() and B2.state.keypad.unfinished==nil,"done at last")
            end
        end
    end
end
print("teilergebnis ok "..client)
