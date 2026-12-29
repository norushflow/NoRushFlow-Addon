-- zentrale #25: auras the client already keeps on its own bar (paladin auras) do not take a keypad slot as well.
-- Own ones placed by an earlier build leave with the next use or by themselves, hand-placed ones never.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,X=L.start,L.X
local copy,count,show,spell=X.copy,X.count,X.show,X.spell
local client=X.clients[1]
local failed=0
local function check(name,fn)
    local ok,err=xpcall(fn,debug.traceback)
    if not ok then failed=failed+1 print("FEHLT "..client.." "..name..": "..err:gsub("\n[^\n]*xpcall.*$","")) end
end
local function has(f,id) for slot,a in pairs(f.bar) do if a.kind=="spell" and a.id==id then return slot end end end
local function text(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local auras=client=="Forever" and {{465,"Devotion Aura",1},{19746,"Concentration Aura",1}}
    or {{465,"Devotion Aura"},{317920,"Concentration Aura"},{32223,"Crusader Aura"}}
local other=client=="Forever" and {{20154,"Seal of Righteousness",1},{635,"Holy Light",1},{19740,"Blessing of Might",1}}
    or {{35395,"Crusader Strike"},{19750,"Flash of Light"},{85256,"Templar's Verdict"},{20271,"Judgment"}}
local function paladin(saved,forms,grid)
    local f,B,K=start(client,"PALADIN",20,saved,client=="Retail" and 70 or nil)
    if not saved then
        f.spells={}
        for _,list in ipairs({other,auras}) do for _,s in ipairs(list) do f.spells[#f.spells+1]=spell(s[1],s[2],s[3]) end end
    end
    f.stances=forms or {}
    -- The click row exists only without the grid of twelve slots (zentrale #52).
    if not grid then for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do
        f.env[name].numButtonsShowable=7 end end
    f.env.GetNumShapeshiftForms=function() return #f.stances end
    f.env.GetShapeshiftFormInfo=function(i) if f.stances[i] then return 1,i==1,true,f.stances[i] end end
    return f,B,K
end
local bar={} for i,s in ipairs(auras) do bar[i]=s[1] end

check("new use",function()
    local f,_,K=paladin(nil,bar)
    assert(K.Automatic(),text(K))
    for _,s in ipairs(auras) do assert(not has(f,s[1]),s[2].." is on the keypad too\n"..show(copy(f.bar))) end
    if client=="Forever" then assert(has(f,19740) or show(copy(f.bar)):find("NRF"),"nothing else placed") end
    local writes=f.writes
    assert(K.Automatic() and f.writes==writes,"again")
end)
check("key matrix",function()
    -- The matrix gives the auras keys of their own, once each. The client's bar has none of these keys.
    local f,_,K=paladin(nil,bar,true)
    assert(K.Automatic(),text(K))
    -- The Retail matrix leaves out the aura for riding, it stays on the client's bar.
    for _,s in ipairs(auras) do assert(has(f,s[1]) or client=="Retail" and s[1]==32223,s[2].." has no key\n"..show(copy(f.bar))) end
    local writes=f.writes
    f.tell("SPELLS_CHANGED") f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    assert(K.Automatic() and f.writes==writes,"again")
end)
check("no such bar",function()
    -- Without the client's own bar nothing changes.
    local f,_,K=paladin(nil,{})
    assert(K.Automatic(),text(K))
    assert(has(f,465),show(copy(f.bar)))
end)
local function old()
    local f,B,K=paladin(nil,{})
    assert(K.Automatic(),text(K))
    local slots={}
    for _,s in ipairs(auras) do slots[s[1]]=has(f,s[1]) end
    assert(slots[465])
    f.stances=bar
    return f,B,K,slots
end
check("own ones leave by themselves",function()
    local f,B,K=old()
    f.rest()
    f.combat=true
    f.tell("SPELLS_CHANGED") f.wait()
    assert(has(f,465),"changed in combat")
    f.combat=false
    f.tell("PLAYER_REGEN_ENABLED") f.wait()
    for _,s in ipairs(auras) do assert(not has(f,s[1]),s[2].." stays\n"..show(copy(f.bar))) end
    assert(count(B.state.protected)==0,"the freed slot is locked")
    local writes=f.writes
    f.tell("SPELLS_CHANGED") f.wait()
    assert(f.writes==writes,"not at rest")
end)
check("the bar arrives after the spell",function()
    local f,_,K=old()
    f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    assert(not has(f,465),show(copy(f.bar)))
end)
check("next use",function()
    local f,_,K=old()
    assert(K.Preview(),text(K))
    assert(K.Confirm(),text(K))
    for _,s in ipairs(auras) do assert(not has(f,s[1]),s[2]) end
    while K.CanUndo() do assert(K.Undo(),text(K)) end -- One step for each click.
    f.tell("SPELLS_CHANGED") f.wait()
    assert(not next(f.bar),"undo does not lead back to the empty bars\n"..show(copy(f.bar)))
end)
check("hand-placed stays",function()
    local f,B,K,slots=old()
    -- Moved by the player: off its slot and onto another bar and onto another click slot.
    f.bar[slots[465]]=nil f.event("ACTIONBAR_SLOT_CHANGED",slots[465])
    f.bar[30]={kind="spell",id=465} f.event("ACTIONBAR_SLOT_CHANGED",30)
    f.tell("SPELLS_CHANGED") f.wait()
    assert(f.bar[30] and f.bar[30].id==465,"another bar")
    local g,_,A=paladin(nil,bar)
    g.bar[52]={kind="spell",id=465}
    assert(A.Automatic(),text(A))
    g.tell("SPELLS_CHANGED") g.wait()
    assert(g.bar[52] and g.bar[52].id==465,"click slot\n"..show(copy(g.bar)))
end)
check("druid",function()
    -- Forms keep their own logic, even if the client reports a buff there.
    local f,_,K=start(client,"DRUID",20,nil,client=="Retail" and 102 or nil)
    assert(K.Automatic(),text(K))
    local before=show(copy(f.bar))
    local info,forms=f.env.GetShapeshiftFormInfo,f.env.GetNumShapeshiftForms
    local n=forms and forms() or 0
    f.env.GetNumShapeshiftForms=function() return n+1 end
    f.env.GetShapeshiftFormInfo=function(i) if i>n then return 1,false,true,1126 end return info(i) end
    f.tell("UPDATE_SHAPESHIFT_FORMS") f.tell("SPELLS_CHANGED") f.wait()
    assert(show(copy(f.bar))==before,"druid changed")
end)
assert(failed==0,failed.." failed")
print("stance bar: "..client.." pass")
