-- Astra review of 28.12.2026, B5, B7, R1 and R2: one waiting job per character. "Undo", "Clear" and switching off end it for good, a reload does
-- not lose it, it always ends, and its answer comes exactly once.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local class,level,spec=retail and "PALADIN" or "ROGUE",retail and 90 or 60,retail and 70 or 3
local function at(f,slot) local a=f.bar[slot] return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function start(saved)
    local f,B,K=L.start(client,class,level,saved,spec)
    f.env.print=function() end f.items[7]=1
    local late={} f.heard=late K.Late=function(r) late[#late+1]=r end
    if retail then for _,s in ipairs({{372608,"Surge Forward"},{425782,"Second Wind"},{361584,"Whirling Surge"},{403092,"Aerial Halt"}}) do f.learn(s[1],s[2]) end end
    return f,B,K,B.Clear
end
local function item() return {kind="item",id=7} end
local function ask(f,K) local said={} K.RunSetup(function(r) said[#said+1]=r end) return said end
local function bars(f) local t={} for s=1,132 do if (s<=24 or s>36) and f.bar[s] then t[#t+1]=s..at(f,s) end end return table.concat(t,",") end
local ends={
    undo=function(f,B,K) return K.Undo() end,
    clear=function(f,B,K,C) return C.Take(C.Look(false)) end,
    assistant=function(f,B,K,C) C.Preview() return C.Confirm() end,
    off=function(f,B) B.Enable(false) return true end,
    command=function(f) f.env.SlashCmdList.NRFBARS("off") return true end,
}

-- B5. The setup waits for the macro window. The later wish wins, and the setup hears exactly once that it was ended.
for name,act in pairs(ends) do
    local f,B,K,C=start()
    f.bar[1]=item()
    ask(f,K) f.wait() assert(f.bar[1].kind~="item",name)
    if retail then f.bar[121]=nil end
    f.env.MacroFrame:Show()
    local said=ask(f,K) assert(#said==0 and B.state.setupOpen,name.." waits")
    f.env.MacroFrame:Hide()
    assert(act(f,B,K,C),name)
    local before,flight=bars(f),at(f,121)
    f.wait() f.tell("SPELLS_CHANGED") f.tell("PLAYER_REGEN_ENABLED") f.wait()
    assert(bars(f)==before,name..": written afterwards\n"..before.."\n"..bars(f))
    assert(#said==1 and said[1]=="stopped" and #f.heard==0,name..": answers "..table.concat(said,","))
    assert(not B.state.setupOpen and not (K.SetupWaiting and K.SetupWaiting()) and not K.wanted,name.." is still noted")
    -- Neither does the next login bring it back.
    local g,_,K2=start(f) g.bar=f.clone(f.bar) before=bars(g)
    g.tell("PLAYER_ENTERING_WORLD") g.wait() g.wait() assert(bars(g)==before,name..": after the login")
end
-- B5. The same with "after the fight": the answer to the promise is "stopped", once.
for name,act in pairs(ends) do if name=="off" or name=="command" or name=="undo" then
    local f,B,K,C=start()
    f.bar[2]=item() assert(K.Automatic()) assert(at(f,2)~="item 7") f.bar[2]=item()
    f.combat=true
    local said=ask(f,K) assert(#said==1 and said[1]=="later",name)
    act(f,B,K,C) -- "Undo" itself is refused in the fight. The wish counts all the same.
    f.combat=false local before=bars(f)
    f.tell("PLAYER_REGEN_ENABLED") f.wait() f.wait()
    assert(bars(f)==before,name..": written after the fight") assert(#said==1 and #f.heard==1 and f.heard[1]=="stopped",name.." "..table.concat(f.heard,","))
end end
-- "Automatic" asked for in the fight and then switched off.
do
    local f,B,K=start() B.Enable(true) f.bar[2]=item() f.combat=true K.Automatic() f.env.SlashCmdList.NRFBARS("off") f.combat=false
    f.tell("PLAYER_REGEN_ENABLED") f.wait() assert(at(f,2)=="item 7" and not B.state.enabled and not K.Active(),"switched on again")
end
-- Control: without a later wish the waiting setup does its work. Looking at the list of "Clear" is no wish.
for _,look in ipairs({false,true}) do
    local f,B,K,C=start() f.env.MacroFrame:Show() local said=ask(f,K) f.env.MacroFrame:Hide()
    if look then C.Preview() end
    f.wait() assert(#said==1 and said[1]=="filled" and f.bar[1] and not B.state.setupOpen,"control "..table.concat(said,","))
    f,B,K=start() f.combat=true said=ask(f,K) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait()
    assert(said[1]=="later" and #said==1 and #f.heard==1 and f.heard[1]=="filled" and f.bar[1])
end

-- It always ends: bars that never get ready, a spellbook that stays empty, after the click and after the login. Counted in timers.
for _,what in ipairs({"grid","book"}) do for _,login in ipairs({false,true}) do
    local f,B,K=start()
    local due,seconds,n,said={},0,0,{}
    f.env.C_Timer.After=function(s,fn) due[#due+1]=fn seconds=seconds+s end
    if what=="grid" then K.Grid.Ready=function() return false end else f.spells={} end
    if login then B.state.setupOpen=true f.tell("PLAYER_ENTERING_WORLD") else said=ask(f,K) end
    while #due>0 and n<500 do n=n+1 table.remove(due,1)() end
    assert(n<=40 and seconds<=20,what..": "..n.." timers, "..seconds.." s")
    local answer=login and f.heard or said
    assert(#answer==1 and answer[1]=="failed" and not f.bar[1] and not f.bar[49],what.." says "..table.concat(answer,","))
    -- Bars that were not ready are tried once more after the reload of the setup, everything else waits for the next click.
    assert((B.state.setupOpen==true)==(what=="grid" and not login),what.." noted "..tostring(B.state.setupOpen))
end end

-- R1. The fight begins while the setup waits, then a reload. After the fight the job is done, once, and its answer is told.
do
    local f,B,K=start()
    local due={} f.env.C_Timer.After=function(_,fn) due[#due+1]=fn end K.Grid.Ready=function() return false end
    local said=ask(f,K) f.combat=true table.remove(due,1)() assert(said[1]=="later" and B.state.setupOpen)
    local g,B2,K2=start(f) g.combat=true
    g.tell("PLAYER_ENTERING_WORLD") g.wait() assert(not g.bar[1] and #g.heard==0,"nothing in the fight")
    g.combat=false g.tell("PLAYER_REGEN_ENABLED") g.wait()
    assert(K2.Active() and g.bar[1] and #g.heard==1 and g.heard[1]=="filled" and not B2.state.setupOpen,"the click was lost: "..table.concat(g.heard,","))
    -- Done is done: what the player takes away afterwards stays away.
    g.bar[1]=nil local h=start(g) h.tell("PLAYER_ENTERING_WORLD") h.wait() assert(not h.bar[1] and #h.heard==0,"done twice")
    -- A definite refusal is not repeated.
    local i,B3,K3=start() local place=i.env.PlaceAction i.env.PlaceAction=function(s) if s~=2 then return place(s) end end
    local r=ask(i,K3) i.wait() assert(r[1]=="partly" and not B3.state.setupOpen,"partly is an end: "..tostring(r[1]))
end

-- B7. The saved step follows the job, with no window at all. An old promise without a job is open again.
do
    local f,B,K=start()
    local S=f.project.SetupSteps
    do
        local store={steps={bars={state="done",result={bars="later"}}},waits=true}
        S.client={store=function() return store end}
        K.Late=nil B.state.setupOpen=true f.tell("PLAYER_ENTERING_WORLD") f.wait() f.wait()
        assert(store.steps.bars.state=="done" and store.steps.bars.result.bars=="filled" and store.complete,"the saved step still says "..tostring(store.steps.bars.result.bars))
        local flow=S.Flow({steps={welcome={state="done"},clear={state="skipped"},layout={state="done"},bars={state="done",result={bars="later"}}}},{},function() return false end,nil,function() return false end)
        assert(flow.Open()=="bars" and flow.State("bars")==nil,"an old promise counts as done")
        flow=S.Flow({steps={welcome={state="done"},clear={state="skipped"},layout={state="done"},bars={state="done",result={bars="later"}}}},{},function() return false end,nil,function() return true end)
        assert(flow.Open()=="done" and flow.State("bars")=="done" and flow.Finish(),"control: still waiting")
        flow.Settle("bars",false,{bars="partly"}) assert(flow.State("bars")=="failed" and flow.Open()=="bars")
    end
end

-- R2. The way back of a parked specialization no longer owns the skyriding bar once that was asked for anew.
if retail then for _,anew in ipairs({true,false}) do
    local f,B,K=L.start(client,"MAGE",60,nil,62) f.env.print=function() end
    for _,s in ipairs({{372608,"Surge Forward"},{425782,"Second Wind"},{361584,"Whirling Surge"},{403092,"Aerial Halt"}}) do f.learn(s[1],s[2]) end
    ask(f,K) f.wait() assert(at(f,121)=="spell 372608")
    local old=f.clone(f.bar)
    local function change(n) f.spec=n f.N.RotationStore.SetSpecKey(n) f.tell("PLAYER_SPECIALIZATION_CHANGED","player") f.tell("ACTIVE_TALENT_GROUP_CHANGED") f.tell("SPELLS_CHANGED") f.wait() f.wait() end
    change(64)
    if anew then f.bar[121]=nil B.Flight.Command("laden") assert(at(f,121)=="spell 372608") end
    f.bar=old for _,a in pairs(f.bar) do for i,m in ipairs(f.list) do if a.name==m.name then a.id=120+i end end end
    change(62) while K.CanUndo() do if not K.Undo() then break end end
    assert((at(f,121)=="spell 372608")==anew,(anew and "asked for anew" or "control: same click")..": 121 holds "..at(f,121))
end end
print("auftrag ok "..client)
