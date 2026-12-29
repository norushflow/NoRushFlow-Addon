-- Zentrale #33, 23.12.2026, Forever paladin level 5. At a login the client can tell the macros a moment later than the
-- addon asks. The untouched macros were then taken for edited, their slots locked and the same buff placed on the next
-- free slot, once per login (55, then 54, then 53). The sequence on F was restored only once, too early: its hidden
-- button stayed without an action, so only the seal in the macro text worked and Judgement never fired.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,spell,show,copy=L.start,L.X.spell,L.X.show,L.X.copy
local clients=ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local function nothing() end
local function need(ok,text) if not ok then error(text or "not fulfilled",2) end return ok end -- ends this case only
-- The cases below are about buffs on the click row. Forever has it only without the grid of twelve slots (zentrale #52).
local function narrow(f) if clients[1]=="Forever" then
    for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=7 end end end
local function edit(f) narrow(f) f.env.EditMacro=function(i,_,_,body) f.list[i-120].body=body return i end end
-- Every way the macro list or the bars can be incomplete. What the client really answers then is not known.
local late={
    list=function(env,f) local get=env.GetNumMacros env.GetNumMacros=function() if f.loading then return 0,0 end return get() end end,
    character=function(env,f) local get=env.GetNumMacros env.GetNumMacros=function() local a,n=get() return a,f.loading and 0 or n end end,
    names=function(env,f) local get=env.C_Macro.GetMacroName env.C_Macro.GetMacroName=function(i) if not f.loading then return get(i) end end
        local info=env.GetMacroInfo env.GetMacroInfo=function(i) if not f.loading then return info(i) end end end,
    text=function(env,f) local info=env.GetMacroInfo
        env.GetMacroInfo=function(i) local name,icon,body=info(i) return name,icon,not f.loading and body or "" end end,
    icon=function(env,f) local get=env.C_Macro.GetSelectedMacroIcon
        env.C_Macro.GetSelectedMacroIcon=function(i) if not f.loading then return get(i) end end end,
    slots=function(env,f)
        local info,has=env.GetActionInfo,env.C_ActionBar.HasAction
        env.GetActionInfo=function(slot) if not f.loading then return info(slot) end end
        env.C_ActionBar.HasAction=function(slot) if f.loading then return false end return has(slot) end
    end,
    ready=nothing,
}
-- The rotation listens with its own frame.
local function listen(f)
    local create=f.env.CreateFrame
    local frames={}
    f.env.CreateFrame=function(...)
        local w=create(...)
        local script=w.SetScript
        w.RegisterEvent=function(_,event) frames[w]=frames[w] or {} frames[w][event]=true end
        w.RegisterUnitEvent=w.RegisterEvent
        w.SetScript=function(self,name,fn) if name=="OnEvent" then w.heard=fn end return script(self,name,fn) end
        return w
    end
    function f.rotation(event)
        local n=0
        for w,events in pairs(frames) do if events[event] and events.PLAYER_TARGET_CHANGED and w.heard then n=n+1 w.heard(w,event) end end
        need(n==1,"the rotation does not listen to "..event)
    end
end
local function login(client,old,kind,level,order)
    old.late=function(f) f.loading=true listen(f) late[kind](f.env,f) end
    local f,B,K=start(client,old.class,level or old.level,old,client=="Retail" and old.spec or nil)
    f.report=false
    edit(f)
    f.N.RefreshRotationPresets=f.N.RefreshRotationPresets or nothing
    f.rotation("PLAYER_ENTERING_WORLD")
    f.tell("PLAYER_ENTERING_WORLD") f.event("ACTIONBAR_SLOT_CHANGED",0) f.tell("SPELLS_CHANGED")
    local function ready() f.loading,f.report=false,true f.event("UPDATE_MACROS") f.rotation("UPDATE_MACROS") f.event("ACTIONBAR_SLOT_CHANGED",0) end
    if order=="soon" then ready() end -- before the first timer runs
    if order~="soon" then -- after everything that was waiting at that time, once
        for _=1,#f.timers do table.remove(f.timers,1)() end
        ready()
    end
    f.wait() f.tell("SPELLS_CHANGED") f.wait() f.wait()
    return f,B,K
end
local function locked(B) local l={} for slot,mark in pairs(B.state.protected) do l[#l+1]=slot.."="..tostring(mark) end table.sort(l) return table.concat(l," ") end
-- The step the hidden button of F would cast. Macros that run without it have none.
local function sequence(f)
    local a=f.bar[f.slot("F")]
    for _,m in ipairs(f.list) do if a and m.name==a.name then
        if not m.body:find("/click ",1,true) then return "macro" end
        local b=f.env["NRFSequence"..a.name]
        local step=b and (b:GetAttribute("count") or 0)>0 and (b:GetAttribute("step1") or b:GetAttribute("block1"))
        return b and b:GetAttribute("type") and step or nil
    end end
end
local failed=0
local function check(name,fn) local ok,err=xpcall(fn,debug.traceback) if not ok then failed=failed+1 print("FEHLT "..name..": "..err) end end

local function paladin()
    local f,B,K=start("Forever","PALADIN",1)
    edit(f)
    f.spells={spell(21084,"Seal of Righteousness",1),spell(635,"Holy Light",1)}
    need(K.Automatic()) f.wait() f.rest()
    f.level=4
    for _,s in ipairs({{20271,"Judgement"},{19740,"Blessing of Might"}}) do
        f.learn(s[1],s[2],1) f.tell("LEARNED_SPELL_IN_SKILL_LINE",s[1]) f.tell("SPELLS_CHANGED") f.N.RefreshRotationPresets() f.wait()
    end
    return f,B,K
end
local function same(kind,f,B,want,label)
    need(show(copy(f.bar))==want,label.." bars\n"..want.."\n--\n"..show(copy(f.bar)).."\nlocked "..locked(B))
    need(locked(B)=="",label.." locked "..locked(B))
end

for kind in pairs(late) do for _,order in ipairs({"soon","later"}) do
    for _,client in ipairs(clients) do if client=="Forever" then check("paladin "..kind.." "..order,function()
        local f,B=paladin()
        local want,macros=show(copy(f.bar)),#f.list
        need(want:find("NRFTapMight1") and sequence(f)=="Judgement",tostring(sequence(f)).."\n"..want)
        for n=1,4 do
            f.level=5
            f,B=login(client,f,kind,5,order)
            same(kind,f,B,want,"login "..n)
            need(#f.list==macros,"macros "..#f.list)
            need(sequence(f)=="Judgement" or sequence(f)==20271,"login "..n..": F has no Judgement, "..tostring(sequence(f)))
        end
    end) end end
end end
-- A character that already has the copies: the state of the real one after test 12.
local function damaged(change)
    local f,B=paladin()
    local s=B.state
    local might,holy=s.managed[55],s.managed[3]
    local empty=function(slot,key,own) s.keypad.undo[slot]={slot=slot,key=key,before={kind="empty"},managed=own and {key=key,kind="empty"} or nil,category=own and "general" or nil} end
    for i,slot in ipairs({53,54}) do
        f.bar[slot]=L.X.copy and f.clone(f.bar[55]) empty(slot,"click"..(4+i))
    end
    s.managed[53]=f.clone(might) s.managed[53].key="click5"
    local link=s.managed[53].buffLink link.slot,link.command=53,"MULTIACTIONBAR2BUTTON5"
    f.bar[63]=f.clone(f.bar[3]) empty(63,"SHIFT-3",true)
    for _,slot in ipairs({3,54,55,63}) do s.managed[slot],s.protected[slot]=nil,"changed" end
    s.classMacros["click:19740:BF"].slot,s.classMacros["635:H"].slot=53,63
    need(s.keypad.undo[55] and s.keypad.undo[3])
    if change then change(f,s) end
    f.level=5
    f,B=login("Forever",f,"list",5,"later")
    f,B=login("Forever",f,"list",5,"later")
    return f,B
end
for _,client in ipairs(clients) do if client=="Forever" then
    check("copies",function()
        local f,B=damaged()
        need(show(copy(f.bar))=="1=spell:20271\n3=macro:NRFHoly1\n49=macro:NRFRot1\n53=macro:NRFTapMight1",show(copy(f.bar)).."\n"..locked(B))
        need(locked(B)=="" and B.state.managed[3].name=="NRFHoly1" and B.state.managed[63].kind=="empty",locked(B))
        need(B.state.classMacros["635:H"].slot==3 and B.state.classMacros["click:19740:BF"].slot==53)
        need(B.Keypad.CanUndo() and B.Keypad.Undo() and not next(f.bar),show(copy(f.bar)))
    end)
    -- No record, locked by the player, or something else on the slot: it stays.
    for name,change in pairs({
        record=function(f,s) s.keypad.undo[54]=nil end,
        player=function(f,s) s.protected[54]=true end,
        filled=function(f,s) s.keypad.undo[54].before={kind="spell",id=635} end,
        other=function(f,s) f.bar[54]={kind="spell",id=19740} end,
    }) do check("stays "..name,function()
        local f,B=damaged(change)
        need(f.bar[54] and f.bar[53] and not f.bar[55] and B.state.protected[54],show(copy(f.bar)).."\n"..locked(B))
    end) end
    -- An edit by the player during the login is still found.
    check("edit",function()
        local f,B=paladin()
        f,B=login("Forever",f,"list",5,"later")
        f.bar[55]={kind="spell",id=635} f.event("ACTIONBAR_SLOT_CHANGED",55) f.wait()
        need(B.state.protected[55]=="changed" and f.bar[55].id==635)
    end)
end end
-- Every class of both clients.
for _,client in ipairs(clients) do for _,p in ipairs(L.X.profiles) do if p.client==client then
    for kind in pairs(late) do check(client.." "..p.class.." "..tostring(p.spec).." "..kind,function()
        local f,B,K=start(client,p.class,client=="Retail" and 90 or 20,nil,client=="Retail" and p.spec or nil)
        edit(f)
        need(K.Automatic()) f.wait() f.rest() f.tell("SPELLS_CHANGED") f.wait()
        local want,macros,step=show(copy(f.bar)),#f.list,sequence(f)
        f.level=client=="Retail" and 90 or 20
        -- The model visits every form at a login. That is where a druid ends up without any trouble.
        if p.class=="DRUID" then f=login(client,f,"ready",f.level,"later") want,macros,step=show(copy(f.bar)),#f.list,sequence(f) end
        for n=1,2 do
            f,B=login(client,f,kind,client=="Retail" and 90 or 20,"later")
            same(kind,f,B,want,"login "..n)
            need(#f.list==macros and sequence(f)==step,"F "..tostring(sequence(f)).." / "..tostring(step))
        end
    end) end
end end end
assert(failed==0,failed.." failed")
print("test_class_relogin: ok")
