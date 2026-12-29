-- Zentrale #25, 23.12.2026: macros are numbered alphabetically. A macro created later moves NRFRot1 on F. That is no
-- edit by the player, otherwise F is locked and its sequence never learns a new spell (paladin, Judgement at level 4).
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,spell,show,copy=L.start,L.X.spell,L.X.show,L.X.copy
local clients=ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local function edit(f)
    f.env.EditMacro=function(i,_,_,body) f.list[i-120].body=body f.edits=(f.edits or 0)+1 return i end
    -- The client reports the icon of the shown spell, not the chosen one. It can differ after every edit.
    local info=f.env.GetMacroInfo
    f.env.GetMacroInfo=function(i) local name,icon,body=info(i) return name,name and 5000+(f.edits or 0) or icon,body end
end
-- The slot keeps reporting the old number for a while (stale) or for good, or changes together with the list.
local function lag(f)
    local info,old=f.env.GetActionInfo,{}
    for slot in pairs(f.bar) do old[slot]={info(slot)} end
    f.env.GetActionInfo=function(slot) if old[slot] and f.stale then return unpack(old[slot]) end return info(slot) end
    f.stale=true
end
local function locked(B) local n=0 for slot,mark in pairs(B.state.protected) do n=n+1 end return n end
local function steps(f)
    for _,record in ipairs(f.N.ReadDPSSequences()) do if record.templateKind=="damage" then
        local names={} for _,step in ipairs(record.steps) do names[#names+1]=step.name end
        return table.concat(names,">"),record
    end end
end
local function learn(f,id,name)
    f.learn(id,name,1)
    f.tell("LEARNED_SPELL_IN_SKILL_LINE",id) f.tell("SPELLS_CHANGED") f.N.RefreshRotationPresets() f.wait()
    f.event("ACTIONBAR_SLOT_CHANGED",0) f.wait()
end

local function paladin(stale)
    local f,B,K=start("Forever","PALADIN",1)
    edit(f)
    f.spells={spell(20154,"Seal of Righteousness",1)}
    assert(K.Automatic()) f.wait() f.N.RefreshRotationPresets() f.wait() f.rest()
    local slot=f.slot("F")
    assert(f.bar[slot].name=="NRFRot1" and steps(f)=="Seal of Righteousness")
    if stale then lag(f) end
    learn(f,635,"Holy Light")
    assert(f.list[1].name=="NRFHoly1" and f.list[2].name=="NRFRot1","the new macro comes first")
    assert(locked(B)==0,"F locked by a moved macro number\n"..show(copy(f.bar)))
    assert(B.state.managed[slot].id==122)
    f.stale=nil
    f.level=4
    f.combat=true learn(f,20271,"Judgement") f.combat=false
    assert(steps(f)=="Seal of Righteousness","nothing is written in combat")
    f.tell("PLAYER_REGEN_ENABLED") f.N.RefreshRotationPresets() f.wait()
    assert(steps(f)=="Seal of Righteousness>Judgement",steps(f))
    local _,record=steps(f)
    assert(f.list[2].body==record.body and locked(B)==0)
    return f,B,K,slot
end

-- A character locked by test 9 gets its own, untouched sequence back. An edited one stays as it is.
local function repair(edited)
    local f,B,K=start("Forever","PALADIN",1)
    edit(f)
    f.spells={spell(20154,"Seal of Righteousness",1)}
    assert(K.Automatic()) f.wait() f.N.RefreshRotationPresets() f.wait() f.rest()
    local slot=f.slot("F")
    B.state.managed[slot],B.state.protected[slot]=nil,edited=="own" and true or "changed"
    if edited=="text" then f.list[1].body=f.list[1].body.."\n/say mine" end
    f.level=4
    learn(f,20271,"Judgement") f.wait()
    if edited then assert(B.state.protected[slot] and steps(f)=="Seal of Righteousness",edited)
    else assert(not B.state.protected[slot] and B.state.managed[slot] and steps(f)=="Seal of Righteousness>Judgement",steps(f)) end
end

local function other(client,class,level,spec,stale)
    local f,B,K=start(client,class,level,nil,spec)
    assert(K.Automatic()) f.wait() f.rest()
    if stale then lag(f) end
    f.env.CreateMacro("AAA",134400,"/say first",true)
    f.event("UPDATE_MACROS") f.event("ACTIONBAR_SLOT_CHANGED",0) f.wait()
    f.stale=nil
    f.event("ACTIONBAR_SLOT_CHANGED",0) f.wait()
    assert(locked(B)==0,client.." "..class.."\n"..show(copy(f.bar)))
    -- A different macro on the same place still is an edit.
    local slot=f.slot("F")
    if f.bar[slot] and f.bar[slot].name:find("^NRFRot") then
        f.bar[slot]={kind="macro",id=121,name="AAA"}
        f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait()
        assert(B.state.protected[slot]=="changed")
    end
end

for _,client in ipairs(clients) do
    if client=="Forever" then
        paladin() paladin(true)
        repair() repair("text") repair("own")
        for _,class in ipairs({"PRIEST","MAGE","DRUID","SHAMAN","WARLOCK"}) do other(client,class,20) other(client,class,20,nil,true) end
    else
        other(client,"DRUID",90,104) other(client,"DRUID",90,104,true) other(client,"MAGE",90) other(client,"MAGE",90,nil,true)
    end
end
print("test_class_macro_shift: ok")
