-- The keypad as one flow (zentrale #10, 22.12.2026): Automatic and Preview place the same layout, read it back,
-- follow new spells and undo it. Macro texts come from the disk with the client's line break, macros that show a
-- spell report that spell, exactly what the earlier model did not do.
local druid, profiles, spell = assert(loadfile("tests/test_class_findings.lua"))("fixture")
local clients = ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function copy(bar) local out={} for slot,a in pairs(bar) do out[slot]=(a.kind or "macro")..":"..tostring(a.name or a.id) end return out end
local function equal(a,b) if count(a)~=count(b) then return false end for k,v in pairs(a) do if b[k]~=v then return false end end return true end
local function show(t) local r={} for k,v in pairs(t) do r[#r+1]=k.."="..tostring(v) end table.sort(r) return table.concat(r,"\n") end

local function profile(client)
    for _,p in ipairs(profiles) do
        if p.client==client and p.class=="DRUID" and (client=="Forever" or p.spec==104) then return p end
    end
end

-- Bindings that really redirect a key, and macros whose slot reports the shown spell.
local function live(f)
    local env,T=f.env,f.T
    env.ClearOverrideBindings=function() for k in pairs(f.effective) do f.effective[k]=nil end end
    env.SetOverrideBindingClick=function(_,_,key,button) f.effective[key]="CLICK "..button..":LeftButton" end
    env.GetTime=function() return f.time or 0 end
    f.env.C_ActionBar.HasVehicleActionBar=function() return false end
    f.env.C_ActionBar.HasOverrideActionBar=function() return false end
    f.env.C_ActionBar.HasTempShapeshiftActionBar=function() return false end
    local info=env.GetActionInfo
    env.GetActionInfo=function(slot)
        local kind,id,sub=info(slot)
        if kind=="macro" and f.report then
            for _,m in ipairs(f.list) do
                if m.name==f.bar[slot].name then
                    local name=m.body:match("/cast [^\n]*%] ?([^%[%]\n]+)$")
                    for _,s in ipairs(f.spells) do if s.name==name then return "macro",s.spellID,"spell" end end
                end
            end
        end
        return kind,id,sub
    end
    env.C_Item={PickupItem=function(id) assert(not f.combat and not f.cursor) f.cursor={kind="item",id=id} end}
    f.report=true
    return f
end

local function fresh(client, level)
    local f,B=druid(client,profile(client),level or (client=="Retail" and 90 or 12),nil,true)
    live(f)
    B.client=client
    return f,B,B.Keypad
end

-- /reload: same character, same macros, now read from the disk.
local function reload(client, f, level)
    local g,B=druid(client,profile(client),level or (client=="Retail" and 90 or 12),f)
    live(g)
    B.client=client
    g.event("PLAYER_ENTERING_WORLD")
    return g,B,B.Keypad
end

-- Forever only knows the page of a form once the player has been in it. Then the layout follows by itself.
local function visit(client, f, K)
    if client=="Retail" then return end
    for form=1,f.env.GetNumShapeshiftForms() do
        f.shift(form)
        K.OnEvent("UPDATE_SHAPESHIFT_FORM")
        f.flush()
    end
    f.shift(0)
    K.OnEvent("UPDATE_SHAPESHIFT_FORM")
    f.flush()
end

local function placed(f, B, report)
    assert(report.ok, table.concat(report.rows,"\n"))
    for _,key in ipairs({"F","G"}) do
        local a=f.bar[key=="F" and 61 or 62]
        if key=="F" or B.client=="Forever" then assert(a and a.name:match("^NRFRot%d+$"),key) end
    end
    local macros=0
    for slot,owned in pairs(B.state.managed) do
        if owned.classSpell then
            macros=macros+1
            assert(f.bar[slot].kind=="macro" and f.bar[slot].name==owned.name)
        end
    end
    for _,line in ipairs(B.Keypad.RouteLines()) do assert(not line.reason or line.key=="G",line.text) end
    assert(not B.Keypad.RouteLines()[1].reason,"F")
    if B.client=="Retail" then assert(f.effective.F and f.effective.F:match("NRFSequenceNRFRot"), "F is not redirected") end
    return macros
end

local function ways(client)
    local f,B,K=fresh(client)
    assert(not B.state.enabled and count(f.bar)==0 and #f.list==0)
    local plan=assert(K.Preview())
    assert(f.writes==0 and #f.list==0 and not B.state.enabled and not B.state.profile and #plan.rows>5)
    assert(K.Confirm(), table.concat(K.report and K.report.rows or {K.reason},"\n"))
    local macros=placed(f,B,K.report)
    if client=="Retail" then
        assert(macros>=1)
        local vortex
        for _,m in ipairs(f.list) do if m.body:find("[@cursor]",1,true) then vortex=true end end
        assert(vortex,"no ground macro")
    end
    -- One click ends in the same layout.
    local g,C,A=fresh(client)
    assert(A.Automatic())
    visit(client,f,K)
    visit(client,g,A)
    assert(equal(copy(f.bar),copy(g.bar)), show(copy(f.bar)).."\n---\n"..show(copy(g.bar)))
    assert(#f.list==#g.list)
    -- Again, and after a reload: nothing left to do, no copies of macros, F still works.
    local writes=g.writes
    assert(A.Automatic() and g.writes==writes and #g.list==#f.list, table.concat(A.report.rows,"\n"))
    local h,D,H=reload(client,g)
    assert(count(D.state.protected)==0)
    writes=h.writes
    assert(H.Automatic() and h.writes==writes and #h.list==#f.list, table.concat(H.report.rows,"\n"))
    placed(h,D,H.report)
    -- Undo right after the first use leaves a clean character.
    assert(H.Undo() and count(h.bar)==0, show(copy(h.bar)))
    assert(not H.CanUndo() and not H.Active() and #h.list==#f.list)
    -- And the kept macros are used again instead of new copies.
    assert(H.Automatic() and #h.list==#f.list and equal(copy(h.bar),copy(f.bar)))
end

local function replace(client)
    local f,B,K=fresh(client)
    local slots={}
    f.list={{name="Mine",icon=1,body="/say mine"}}
    f.bar={[1]={kind="spell",id=99901},[61]={kind="macro",id=121,name="Mine"},[62]={kind="item",id=77},
        [3]={kind="flyout",id=5},[70]={kind="spell",id=99902},[150]={kind="macro",id=121,name="Mine"}}
    local before=copy(f.bar)
    local plan=assert(K.Preview())
    local text=table.concat(plan.rows,"\n")
    assert(text:find("Mine",1,true),text)
    assert(equal(before,copy(f.bar)))
    K.Automatic()
    local now=copy(f.bar)
    -- Zentrale #52: an own macro on F stays, the list says so.
    assert(text:find("own sequence stays",1,true) and not plan.replace[61],text)
    assert(now[61]=="macro:Mine" and now[3]=="flyout:5" and now[70]=="spell:99902" and now[150]=="macro:Mine",show(now))
    assert(table.concat(K.report.rows,"\n"):find("could not put it back",1,true))
    -- A slot changed by hand afterwards stays, the rest comes back.
    f.bar[2]={kind="item",id=5}
    f.event("ACTIONBAR_SLOT_CHANGED",2)
    assert(B.state.protected[2]=="changed")
    before[2]="item:5"
    K.Undo()
    assert(equal(before,copy(f.bar)),show(copy(f.bar)))
    for _,m in ipairs(f.list) do if m.name=="Mine" then assert(m.body=="/say mine") end end
    -- With the key cleared the sequence gets its place. A sequence the player changed stays like an own macro.
    f.bar[61]=nil
    f.event("ACTIONBAR_SLOT_CHANGED",61)
    assert(K.Automatic() and copy(f.bar)[61]:find("NRFRot"),show(copy(f.bar)))
    local name=f.bar[61].name
    assert(K.Undo() and not f.bar[61])
    f.bar[61]={kind="macro",id=121,name=name}
    f.event("ACTIONBAR_SLOT_CHANGED",61)
    local read=f.N.ReadDPSSequences
    f.N.ReadDPSSequences=function() return {{key=name,preset="damage",presetCustom=true,steps={}}} end
    plan=assert(K.Preview())
    assert(table.concat(plan.rows,"\n"):find("own sequence stays",1,true) and not plan.replace[61])
    f.N.ReadDPSSequences=read
    plan=assert(K.Preview())
    assert(not table.concat(plan.rows,"\n"):find("own sequence stays",1,true))
end

local function growth(client)
    local p=profile(client)
    local low,high=client=="Retail" and 90 or 12,client=="Retail" and 90 or 40
    local f,B,K=fresh(client,low)
    local held={}
    if client=="Retail" then
        -- Take two spells away and learn them later.
        for i=#f.spells,1,-1 do
            local id=f.spells[i].spellID
            if id==102793 or id==22812 then held[#held+1]=table.remove(f.spells,i) end
        end
        assert(#held>0)
    end
    -- Before the first use nothing follows.
    f.fire("SPELLS_CHANGED")
    K.OnEvent("SPELLS_CHANGED")
    f.flush()
    assert(count(f.bar)==0)
    assert(K.Automatic(), table.concat(K.report and K.report.rows or {K.reason},"\n"))
    local before=copy(f.bar)
    f.bar[4]={kind="item",id=5}
    f.event("ACTIONBAR_SLOT_CHANGED",4)
    if client=="Retail" then for _,s in ipairs(held) do f.spells[#f.spells+1]=s end
    else
        f.env.UnitLevel=function() return high end
        f.spells={}
        for _,s in ipairs(p.spells) do if s.level<=high then f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
        f.env.GetNumShapeshiftForms=function() return 2 end
    end
    -- In combat it only takes a note.
    f.combat=true
    f.event("PLAYER_LEVEL_UP",high)
    K.OnEvent("PLAYER_LEVEL_UP",high)
    f.flush()
    assert(f.bar[4].id==5 and count(f.bar)==count(before)+(before[4] and 0 or 1))
    f.combat=false
    K.OnEvent("PLAYER_REGEN_ENABLED")
    f.flush()
    local after=copy(f.bar)
    assert(not equal(before,after) and after[4]=="item:5",show(after))
    if client=="Retail" then
        -- Known keys keep their place, the new spells take free ones.
        for slot,v in pairs(before) do assert(slot==4 or after[slot]==v) end
        -- Bar 4 is no spare place any more (Astra review B1): Barkskin finds its key on the cat page, Vortex waits for the next click.
        assert(show(after):find("spell:22812",1,true),show(after))
        for slot=25,36 do assert(not after[slot],"bar 4 "..slot) end
        -- The next explicit run arranges everything again, Vortex as a macro.
        f.bar[4]=nil
        assert(K.Automatic(), table.concat(K.report.rows,"\n"))
        assert(show(copy(f.bar)):find("NRFVortex",1,true))
        f.bar[4]={kind="item",id=5}
    else
        -- A form page is only known once the player has been in that form. It follows without a question.
        local pages=0
        visit(client,f,K)
        for slot in pairs(f.bar) do if slot>=73 and slot<=108 then pages=pages+1 end end
        assert(pages>0,"no form pages")
    end
    assert(#K.RouteLines()>=1 and not K.RouteLines()[1].reason,K.RouteLines()[1].text)
    while K.CanUndo() do assert(K.Undo()) end
    assert(count(f.bar)==1 and f.bar[4].id==5,show(copy(f.bar)))
end

local function clear(client)
    local f,B,K=fresh(client)
    K.Automatic()
    visit(client,f,K)
    local before=copy(f.bar)
    for _,again in ipairs({"same session","after /reload"}) do
        -- "Clear bars" is about the normal bars, the skyriding bar of Retail stays (zentrale #80).
        local function normal() local n=0 for slot in pairs(f.bar) do if slot<121 or slot>132 then n=n+1 end end return n end
        assert(f.clear() and normal()==0)
        f.flush()
        assert(normal()==0, "bars came back by themselves")
        if again=="after /reload" then f,B,K=reload(client,f) end
        assert(K.Automatic(), again.."\n"..table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n"))
        local seen={}
        for _,m in ipairs(f.list) do assert(not seen[m.body],"second copy of "..m.name) seen[m.body]=true end
        assert(equal(before,copy(f.bar)),again.."\n"..show(copy(f.bar)))
    end
end

local function room(client)
    local f,B,K=fresh(client)
    for i=1,29 do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
    K.Automatic()
    assert(f.bar[61] and f.bar[61].name:find("NRFRot") and #f.list==30)
    local text=table.concat(K.report.rows,"\n")
    assert(text:find("No free",1,true),text)
    local spells=0
    for _,a in pairs(f.bar) do if a.kind=="spell" then spells=spells+1 end end
    assert(spells>=2)
    f,B,K=fresh(client)
    for i=1,30 do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
    K.Automatic()
    assert(not f.bar[61] and #f.list==30 and count(f.bar)>=2)
    assert(table.concat(K.report.rows,"\n"):find("F/G",1,true))
end

local function blocked(client)
    local f,B,K=fresh(client)
    f.combat=true
    assert(not K.Automatic() and K.reason=="combat" and not K.Preview() and count(f.bar)==0)
    f.combat=false
    f.shift(1)
    assert(not K.Automatic() and K.reason=="form",tostring(K.reason))
    f.shift(0)
    local plan=assert(K.Preview())
    f.bar[1]={kind="item",id=3}
    -- Only the list that was shown is confirmed.
    assert(not K.Confirm() and K.reason=="stale" and f.bar[1].id==3 and K.shown)
    f.rejectPlace=true
    assert(not K.Confirm())
    f.rejectPlace=nil
    assert(K.Undo() and f.bar[1] and f.bar[1].id==3 and count(f.bar)==1,"replaced content lost")
    assert(K.Automatic(), table.concat(K.report and K.report.rows or {K.reason},"\n"))
end

-- A macro the player already has with the same commands is used, whatever its name.
local function reuse(client)
    if client~="Retail" then return end
    local f,B,K=fresh(client)
    local name
    for _,s in ipairs(f.spells) do if s.spellID==102793 then name=s.name end end
    f.list={{name="Wirbel",icon=5,body="#showtooltip "..name.."\n/cast [@cursor] "..name}}
    f.disk[f.list[1]]=true
    assert(K.Automatic(), table.concat(K.report and K.report.rows or {K.reason},"\n"))
    local used
    for _,a in pairs(f.bar) do if a.name=="Wirbel" then used=true end end
    assert(used,show(copy(f.bar)))
    local g,C,A=reload(client,f)
    local writes=g.writes
    assert(A.Automatic() and g.writes==writes and count(C.state.protected)==0)
end

-- Every class and specialization: complete, stable, and gone again with one undo.
local function everyone(client)
    local seen=0
    for _,p in ipairs(profiles) do if p.client==client then
        for _,level in ipairs(client=="Retail" and {90} or {1,14,60}) do
            local who=client.." "..p.class.." "..p.spec.." "..level
            local f,B=druid(client,p,level,nil,true)
            live(f)
            local K=B.Keypad
            K.Automatic()
            local report=K.report
            assert(report and report.ok,who.."\n"..table.concat(report and report.rows or {tostring(K.reason)},"\n"))
            local before,writes=copy(f.bar),f.writes
            assert(count(before)>=1,who)
            K.Automatic()
            assert(K.report.ok and f.writes==writes and equal(before,copy(f.bar)),who.." again\n"..show(before).."\n--\n"..show(copy(f.bar)))
            K.OnEvent("SPELLS_CHANGED")
            f.flush()
            assert(f.writes==writes and equal(before,copy(f.bar)),who.." follow\n"..show(before).."\n--\n"..show(copy(f.bar)))
            assert(K.Undo() and count(f.bar)==0,who.." undo\n"..show(copy(f.bar)))
            seen=seen+1
        end
    end end
    assert(seen>=(client=="Retail" and 36 or 27),seen)
end

-- Retail keeps bars per specialization.
local function specs(client)
    if client~="Retail" then return end
    local f,B,K=fresh(client)
    assert(K.Automatic())
    local bear=copy(f.bar)
    local saved=f.clone(f.bar)
    local other
    for _,p in ipairs(profiles) do if p.client==client and p.spec==102 then other=p end end
    local spells=f.spells
    local function turn(spec,bar,list)
        -- The bars arrive before the new specialization is reported.
        f.bar=bar
        for _,a in pairs(bar) do for i,m in ipairs(f.list) do if a.name==m.name then a.id=120+i end end end
        f.event("ACTIONBAR_SLOT_CHANGED",0)
        f.spec,f.spells=spec,list
        f.N.RotationStore.SetSpecKey(spec)
        K.OnEvent("PLAYER_SPECIALIZATION_CHANGED","player")
        f.flush()
    end
    local list={}
    for _,s in ipairs(other.spells) do list[#list+1]=spell(s.id,s.name) end
    turn(102,{[1]={kind="spell",id=99901}},list)
    assert(B.state.keypad.spec==102 and count(B.state.protected)==0 and count(f.bar)>10,show(copy(f.bar)))
    -- Since the play test of 27.12.2026 a change of specialization clears bars 1 to 3 without a click (zentrale #80).
    assert(f.bar[1] and f.bar[1].id~=99901 and B.state.keypad.undo[1],"a foreign spell gives way to the new specialization")
    local owl=f.clone(f.bar)
    local owls=copy(f.bar)
    local writes=f.writes
    turn(104,saved,spells)
    assert(f.writes==writes and count(B.state.protected)==0 and equal(bear,copy(f.bar)),show(copy(f.bar)))
    turn(102,owl,list)
    assert(f.writes==writes and equal(owls,copy(f.bar)))
    assert(K.Undo() and count(f.bar)==1 and f.bar[1].id==99901)
end

-- Slot events in combat, where no sequence can be read, are not an edit of F.
local function combat(client)
    local f,B,K=fresh(client)
    assert(K.Automatic())
    f.combat=true
    f.event("ACTIONBAR_SLOT_CHANGED",0)
    f.event("ACTIONBAR_SLOT_CHANGED",61)
    f.combat=false
    assert(count(B.state.protected)==0 and B.state.managed[61],"F locked in combat")
    f.bar[61]={kind="item",id=4}
    f.event("ACTIONBAR_SLOT_CHANGED",61)
    assert(B.state.protected[61]=="changed")
end

-- The page itself: two ways, one confirmation, nothing to switch for a single key.
local function page(client)
    local f,B,K=fresh(client)
    B.state.enabled,B.state.profile=false,nil
    B.Open()
    local w=B.window
    local function click(b)
        assert(b and b:IsShown() and b.enabled~=false and b.scripts.OnClick,"not clickable: "..tostring(b and b.label))
        b.scripts.OnClick(b)
    end
    click(w.enable)
    local pad=w.keypad
    assert(B.state.enabled and B.state.profile=="tartarus" and f.writes==0)
    for _,b in ipairs({w.preview,w.confirm,w.undo,w.classMacros or w.undo}) do assert(not b:GetParent():IsShown(),b.label) end assert(not pad.confirm:IsShown())
    for _,key in ipairs({"macro","click","SHIFT-1","SHIFT-2"}) do assert(w.tartarus.options[key]:GetParent()~=w,key) end
    for key,b in pairs(w.tartarus.keys) do assert(b.enabled==false,key) end
    assert(not w.tartarus.options.role:IsShown() and pad.undo.enabled==false)
    -- Preview: the full list, nothing written, exactly one confirmation.
    click(pad.preview)
    assert(K.shown and f.writes==0 and #f.list==0 and pad.confirm:IsShown() and w.rows[1].label~="")
    local pages=tonumber(w.pages.label:match("/ (%d+)"))
    assert(pages*7>=#K.shown.rows,w.pages.label)
    for _,row in ipairs(K.Lines()) do assert(#row<=110,row) end
    -- The role sits behind "Advanced", not beside an open list.
    assert(not pad.advanced:IsShown() and not w.tartarus.options.role:IsShown())
    w.tartarus.options.role.scripts.OnClick(w.tartarus.options.role)
    assert(not K.shown and not pad.confirm:IsShown())
    B.state.tartarus.role=nil
    click(pad.preview)
    click(pad.confirm)
    assert(K.report.ok and not pad.confirm:IsShown() and pad.undo.enabled and f.bar[61],table.concat(K.report.rows,"\n"))
    local placed=copy(f.bar)
    click(pad.undo)
    assert(count(f.bar)==0 and pad.undo.enabled==false)
    -- Automatic: one click, same result.
    click(pad.automatic)
    assert(K.report.ok and equal(placed,copy(f.bar)),show(copy(f.bar)))
    click(pad.undo)
    -- In combat it is noted and done once afterwards.
    f.combat=true
    click(pad.automatic)
    assert(K.wanted and count(f.bar)==0 and #K.Lines()==2)
    K.OnEvent("SPELLS_CHANGED")
    f.flush()
    assert(count(f.bar)==0)
    f.combat=false
    K.OnEvent("PLAYER_REGEN_ENABLED")
    f.flush()
    assert(not K.wanted and equal(placed,copy(f.bar)),show(copy(f.bar)))
    f.env.SlashCmdList.NRFBARS("check")
end

-- Every character macro deleted on purpose, then the keypad again without a relog. Restore brings the macros back.
local function erase(client)
    local f,B,K=fresh(client)
    local M,env=f.N.MacroTools,f.env
    f.list[#f.list+1]={name="Mine",icon=134400,body="/say mine"}
    f.bar[4]={kind="macro",id=121,name="Mine"}
    f.bar[5]={kind="item",id=9}
    assert(K.Automatic())
    visit(client,f,K)
    local before,macros=copy(f.bar),{}
    for i,m in ipairs(f.list) do macros[i]={name=m.name,icon=m.icon,body=m.body} end
    local general=#f.account
    local function window(on) if on then env.MacroFrame:Show() else env.MacroFrame:Hide() end end
    local follows
    local function remove()
        window(true)
        assert(#f.list>0)
        local done,reason=M.Reset.Delete()
        assert(done==#macros and not reason,tostring(done)..tostring(reason))
        follows=K.Cleared()
        window(false)
    end
    local function restore()
        window(true)
        local done,reason,names=M.Reset.Restore()
        assert(done and #names==0,tostring(reason)..table.concat(names or {},","))
        window(false)
    end
    -- Combat blocks with a reason, nothing is lost.
    window(true)
    f.combat=true
    local plan,reason=M.Reset.Plan()
    assert(not plan and reason=="combat" and M.Reset.Label(reason)=="Not possible in combat.")
    f.combat=false
    f.draft="unsaved"
    assert(select(2,M.Reset.Plan())=="editing")
    f.draft=nil
    window(false)
    remove()
    assert(#f.list==0 and #f.account==general and #f.N.char.macroBackups==1)
    for _,m in ipairs(macros) do
        local found
        for _,saved in ipairs(f.N.char.macroBackups[1].entries) do found=found or saved.name==m.name and saved.body==m.body end
        assert(found,m.name)
    end
    assert(f.bar[5] and not f.bar[4] and not f.bar[61])
    -- The keypad takes care of these bars: its own macros come back by themselves, F included (28.12.2026).
    assert(follows and K.Active())
    for _=1,4 do f.flush() end
    assert(f.bar[61] and f.bar[61].name:match("NRFRot"),show(copy(f.bar)))
    -- A click on top changes nothing about that: the same layout, F included, in the same session.
    assert(K.Automatic(),table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n"))
    visit(client,f,K)
    local after=copy(f.bar)
    before[4]=nil
    -- Without the full rows a key can change its place on the way, but nothing gets lost.
    local there={} for _,v in pairs(after) do there[v]=true end
    for slot,v in pairs(before) do
        if not v:match("NRFRot") then assert(there[v],slot.." "..v.." "..tostring(after[slot])) end
    end
    assert(after[61] and after[61]:match("NRFRot"),show(after))
    placed(f,B,K.report)
    -- And the player's own macro is still in the backup.
    restore()
    local mine
    for _,m in ipairs(f.list) do mine=mine or m.name=="Mine" end
    assert(mine and #(f.N.char.macroBackups or {})==0)
end

-- The Retail cleanup window with Blizzard's two buttons around it.
local function cleanup(client)
    if client~="Retail" then return end
    local f,B,K=fresh(client)
    local M,env=f.N.MacroTools,f.env
    f.list[#f.list+1]={name="Mine",icon=134400,body="/say mine"}
    assert(K.Automatic())
    local frame=env.MacroFrame
    local function box(b,left,right)
        b.GetParent=function() return frame end
        b.GetLeft,b.GetRight,b.GetBottom,b.GetHeight=function() return left end,function() return right end,
            function() return 10 end,function() return 22 end
        b:Show()
        return b
    end
    env.MacroDeleteButton=box(env.CreateFrame("Button"),0,80)
    env.MacroNewButton=box(env.CreateFrame("Button"),200,280)
    frame.IsForbidden,frame.IsProtected=function() return false end,function() return false end
    frame.ChangeTab=function() end
    frame.GetSize=function() return 338,424 end
    frame.MacroSelector={buttonTemplate="MacroButtonTemplate",numMacros=#f.list}
    env.Constants.MacroConsts={MAX_ACCOUNT_MACROS=120,MAX_CHARACTER_MACROS=30}
    env.hooksecurefunc=env.hooksecurefunc or function() end
    local made={}
    local create=env.CreateFrame
    env.CreateFrame=function(...)
        local w=create(...)
        made[#made+1]=w
        w.GetFontString=function() return {GetStringWidth=function() return 50 end,IsTruncated=function() return false end} end
        w.GetHeight=function() return w.height or 424 end
        w.GetWidth=function() return w.width or 338 end
        return w
    end
    frame:Show()
    f.fire("ADDON_LOADED","Blizzard_MacroUI")
    local button=assert(M.button,"no cleanup button")
    assert(button:IsShown())
    button.scripts.OnClick(button)
    local p
    for _,w in ipairs(made) do if w.all and w.restore and w.remove then p=w end end
    p.scripts.OnShow(p)
    assert(p.all.label:find("·  "..#f.list,1,true),p.all.label)
    -- Wide enough, and no text area overlaps the buttons above it.
    assert(p.panelWidth>=480,p.panelWidth)
    assert(p.noticeTop>=107+27)
    local function click(b) assert(b and b:IsShown()) b.scripts.OnClick(b) end
    -- The selected macro is used by the addon: the reason names it.
    for i,m in ipairs(f.list) do if m.name=="NRFVortex1" then f.selected=i end end
    click(p.remove)
    assert(p.message:find("NoRushFlow uses it",1,true) or p.message:find("action bar",1,true),p.message)
    local n=#f.list
    click(p.all)
    assert(#f.list==0 and p.message:find("Deleted: "..n..".",1,true) and p.message:find("F and G",1,true),p.message)
    -- WoW reports the change afterwards. The result stays readable.
    f.fire("UPDATE_MACROS")
    assert(p.message:find("Deleted: "..n..".",1,true),p.message)
    frame.MacroSelector.numMacros=0
    click(p.restore)
    assert(#f.list==n and p.message:find("Restored: "..n,1,true),p.message)
end

if ...=="fixture" then return {druid=druid,profiles=profiles,spell=spell,live=live,copy=copy,count=count,show=show,equal=equal,clients=clients} end

for _,client in ipairs(clients) do
    local failed
    for _,t in ipairs({{"ways",ways},{"replace",replace},{"growth",growth},{"clear",clear},{"room",room},{"blocked",blocked},{"reuse",reuse},{"specs",specs},{"combat",combat},{"page",page},{"erase",erase},{"cleanup",cleanup},{"everyone",everyone}}) do
        local ok,err=xpcall(function() t[2](client) end,debug.traceback)
        if not ok then print("FEHLT "..client.." "..t[1]..": "..err:gsub("\n[^\n]*xpcall.*$","")) failed=true end
    end
    assert(not failed,"keypad")
    print("keypad: "..client.." pass")
end
