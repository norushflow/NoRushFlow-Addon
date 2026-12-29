-- Spieltest of 22.12.2026 (zentrale #10), one block per finding, for the client this run belongs to:
-- 1 macros straight from the keypad preview, 2 slots locked after a cleanup, 3 bear-only spells on normal keys,
-- 4 Forever bear rotation on F after a form change, 5 extra click slots from the right, 6 macros with the old buff text.
local setup, spell = assert(loadfile("tests/test_class_macros.lua"))("fixture")
local profiles = assert(loadfile("tests/test_tartarus_coverage.lua"))("profiles")
local row = select(2, assert(loadfile("tests/test_tartarus_clicks.lua"))("fixture"))
local failed
local clients = ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}

local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function copy(bar) local out={} for slot,a in pairs(bar) do out[slot]=a.kind..":"..tostring(a.name or a.id) end return out end
local function equal(a,b) if count(a)~=count(b) then return false end for k,v in pairs(a) do if b[k]~=v then return false end end return true end

local function start(client, saved)
    local f,B=setup(client,saved)
    f.env.C_ActionBar.GetBonusBarIndexForSlot=nil
    f.env.StaticPopupDialogs,f.env.CANCEL={},"Cancel"
    f.env.StaticPopup_Show=function(name,text,_,data) f.popup={dialog=f.env.StaticPopupDialogs[name],text=text,data=data} end
    local pickup=f.env.PickupAction
    f.env.PickupAction=function(slot) local result=pickup(slot) f.event("ACTIONBAR_SLOT_CHANGED",slot) return result end
    function f.clear()
        local C=f.N.Bars.Clear
        local plan=assert(C.Look(true))
        return (#plan.list>0 or #plan.free>0) and C.Take(plan) and plan or nil
    end
    return f,B
end

local function priest(client)
    local f,B=start(client)
    f.class,f.spec="PRIEST",client=="Retail" and 256 or 1
    f.spells=client=="Retail"
        and {spell(17,"Shield"),spell(2061,"Flash"),spell(62618,"Barrier"),spell(33206,"Suppression")}
        or {spell(2061,"Flash",1),spell(139,"Renew",1),spell(10060,"Infusion",1),spell(17,"Shield",1)}
    f.enable()
    for _,k in ipairs({"3","SHIFT-3","Q","E","SHIFT-Q"}) do B.Tartarus.Calibrate(k) end
    return f,B
end

local function direct(client)
    local f,B=priest(client)
    local foreign=f.slot("Q")
    f.bar[foreign]={kind="item",id=9}
    local plan=B.Preview()
    local n=#plan.classes
    assert(n>=2 and #f.list==0 and f.writes==0 and count(f.bar)==1)
    local lines=table.concat(B.Tartarus.Lines(plan,function(a) return a.name or a.kind end),"\n")
    for _,m in ipairs(plan.classes) do assert(m.create and lines:find(m.name,1,true),lines) end
    assert(B.Confirm(true) and #f.list==n and B.status=="done")
    for _,m in ipairs(plan.classes) do
        assert(f.bar[m.slot].kind=="macro" and f.bar[m.slot].name==m.name and B.VerifyClass(B.state.managed[m.slot],m.slot))
    end
    assert(f.bar[foreign].id==9)
    -- Nothing left to do, also after a reload.
    local again=B.Preview()
    assert(#again.changes==0 and #again.classes==0)
    local g,C=start(client,f)
    assert(#C.Preview().changes==0 and #C.preview.classes==0)
    -- One undo takes the whole confirmation back. The macros stay in the list and are found again.
    assert(C.Undo() and count(g.bar)==1 and g.bar[foreign].id==9 and #g.list==n)
    plan=C.Preview()
    assert(#plan.classes==n and not plan.classes[1].create and C.Confirm(true) and #g.list==n and g.bar[plan.classes[1].slot].kind=="macro")

    -- Room for one macro: the first one is created, the others stay normal spells and say why.
    f,B=priest(client)
    for i=1,29 do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
    plan=B.Preview()
    local noted=0
    for _,item in ipairs(plan.items) do if item.macroNote=="classRoom" then noted=noted+1 end end
    assert(#plan.classes==1 and noted>=1 and B.ClassNotice("classRoom") and B.Confirm(true) and #f.list==30)
    local macros,spells=0,0
    for _,a in pairs(f.bar) do if a.kind=="macro" then macros=macros+1 else spells=spells+1 end end
    assert(macros==1 and spells>=noted)
    for i=1,29 do assert(f.list[i].name:find("^Own") or f.list[i].name:find("^NRF")) end

    -- Without the consent of the create button only the normal spells are placed.
    f,B=priest(client)
    assert(#B.Preview().classes>=2 and B.Confirm() and #f.list==0)
    for _,a in pairs(f.bar) do assert(a.kind=="spell") end
end

local function cleanup(client)
    local f,B=priest(client)
    local first=#B.Preview().changes
    assert(B.Confirm(true))
    local before=copy(f.bar)
    assert(f.clear() and count(f.bar)==0 and count(B.state.protected)==0)
    assert(#B.Preview().changes==first and B.Supported(B.preview) and B.Confirm(true) and equal(copy(f.bar),before))
    -- The same after a reload in between.
    f.clear()
    local g,C=start(client,f)
    g.event("PLAYER_ENTERING_WORLD")
    assert(#C.Preview().changes==first and C.Confirm(true) and equal(copy(g.bar),before))
    -- Locks an older version left on empty slots look like the player's own. The dialog names and releases them.
    f,B=priest(client)
    B.Tartarus.Calibrate("F")
    local fixed=f.slot("F")
    for _,k in ipairs({"3","SHIFT-3","E"}) do B.state.protected[f.slot(k)]=true end
    B.state.protected[fixed]=true
    assert(#B.Preview().changes<first)
    assert(f.clear().locks==3)
    assert(#B.Preview().changes==first and B.state.protected[fixed]==true and count(B.state.protected)==1)
    -- A change by the player or another addon still locks the slot.
    assert(B.Confirm(true))
    local slot=f.slot("3")
    f.bar[slot]={kind="item",id=7}
    f.event("ACTIONBAR_SLOT_CHANGED",slot)
    assert(B.state.protected[slot] and not B.state.managed[slot])
    -- A rejected placement does not block the next preview until a reload.
    f,B=priest(client)
    B.Preview()
    f.rejectPlace=true
    B.Confirm(true)
    f.rejectPlace=nil
    assert(#B.Preview().changes>0 and B.Supported(B.preview) and B.Confirm(true) and count(f.bar)>=2)
end

-- A druid with the real spell list, the second row on the main bar and separate form pages.
local function druid(client, p, level, saved, fresh)
    local f,B=start(client,saved)
    local T,env=f.T,f.env
    f.class,f.spec,f.role=p.class,p.spec,p.role=="NONE" and "DAMAGER" or p.role
    local active=0
    local cat=client=="Retail" or level>=20
    env.UnitLevel=function() return level end
    env.UnitClass=function() return p.class,p.class end
    env.GetNumShapeshiftForms=function() return p.class~="DRUID" and 0 or cat and 2 or 1 end
    env.GetShapeshiftFormInfo=function(i) return 1,active==i,true,i==1 and 5487 or 768 end
    env.NUM_ACTIONBAR_PAGES,env.NUM_ACTIONBAR_BUTTONS,env.NUM_ACTIONBAR_SLOTS=6,12,client=="Forever" and 304 or 180
    env.RegisterStateDriver,env.SecureHandlerWrapScript=function() end,function() end
    local create=env.CreateFrame
    env.CreateFrame=function(kind,name,...)
        local w=create(kind,name,...)
        if name then env[name]=w end
        -- Real attributes. Without them no sequence ever counts as one that needs its key redirected.
        local attributes={}
        w.SetAttribute=function(_,key,value) attributes[key]=value end
        w.GetAttribute=function(_,key) return attributes[key] end
        w.IsForbidden=function() return false end
        w.SetEnabled=function(_,on) w.enabled=on and true or false end
        w.IsEnabled=function() return w.enabled~=false end
        return w
    end
    local api=env.C_ActionBar
    api.HasBonusActionBar=function() return active~=0 end
    api.HasExtraActionBar=function() return false end
    api.IsPossessBarVisible=function() return false end
    api.GetActionBarPage=function() return 1 end
    api.GetBonusBarIndexForSlot=function(s) return math.floor((s-1)/12)+1 end
    env.C_Spell=env.C_Spell or {}
    local info=env.C_Spell.GetSpellInfo
    env.C_Spell.GetSpellInfo=function(id)
        if id==5487 then return {name="Bear Form"} end
        if info then return info(id) end
    end
    local commands={}
    env.C_KeyBindings={GetBindingIndex=function(c)
        for i,v in ipairs(commands) do if v==c then return i end end
        commands[#commands+1]=c
        return #commands
    end}
    env.GetBinding=function(i) return commands[i],"Test",f.keys[commands[i]] end
    local function map(key,frame,command,i,slot)
        local b=f.buttons[key]
        b.action,b.bindingAction=slot,command..i
        env[frame..i],f.commands[key],f.keys[command..i]=b,command..i,key
    end
    for i=1,12 do env["ActionButton"..i]=nil end
    for i,k in ipairs(T.rows[2]) do map(k,"ActionButton","ACTIONBUTTON",i,i) end
    for i,k in ipairs({"F","G"}) do map(k,"MultiBarBottomLeftButton","MULTIACTIONBAR1BUTTON",i,60+i) end
    function f.shift(form)
        active=form
        local page=({[0]=1,9,8})[form]
        for i=1,#T.rows[2] do env["ActionButton"..i].action=(page-1)*12+i end
        if form>0 and client=="Forever" and B.state.profile then assert(T.ObserveFormPage()==page) end
    end
    -- The sequences are stored for the account, not for the character.
    if saved then f.N.db.rotationStore=f.clone(saved.N.db.rotationStore) end
    if not saved then
        f.spells={}
        for _,s in ipairs(p.spells) do if s.level<=level then
            f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil)
        end end
        if fresh then f.N.InitializeRotation() f.shift(0) return f,B end
        f.enable()
        for _,keys in ipairs(T.rows) do for _,k in ipairs(keys) do if k~="H" then T.Calibrate(k) end end end
        for _=1,8 do if T.Purpose("SHIFT-1")~="def" then T.Cycle("SHIFT-1") end end
        assert(T.Purpose("SHIFT-1")=="def" and T.Resolve("F")==61 and T.Resolve("G")==62)
    end
    f.N.InitializeRotation()
    if p.class=="DRUID" then
        f.shift(1)
        if cat then f.shift(2) end
    end
    f.shift(0)
    return f,B
end

if ...=="fixture" then return druid,profiles,spell,start end

local function forms(client)
    local retail=client=="Retail"
    -- Every rank a bear needs its form for.
    local bear=retail and {[22842]=1,[192081]=1,[6795]=1} or {[22842]=1,[22895]=1,[22896]=1,[6795]=1,[5211]=1,[6798]=1,[8983]=1}
    local seen=0
    for _,p in ipairs(profiles) do if p.client==client and p.class=="DRUID" then
        for _,level in ipairs(retail and {90} or {40,60}) do
            local f,B=druid(client,p,level)
            local plan=assert(B.Preview())
            local three
            for _,item in ipairs(plan.items) do
                local a=item.after
                if a and a.kind=="spell" and bear[a.id] then
                    assert(item.formPage==9,client.." "..p.spec.." "..item.key.." "..a.name)
                    if item.key=="3" then three=a.name end
                end
            end
            assert(three=="Frenzied Regeneration",client.." "..p.spec.." "..level.." "..tostring(three))
            seen=seen+1
            -- Without a free bear slot the spell may still use a normal key.
            f,B=druid(client,p,level)
            B.state.protected[99]=true
            B.Preview()
            for _,item in ipairs(B.preview.items) do assert(not (item.formPage==9 and item.key=="3")) end
        end
    end end
    assert(seen>=3)
end

local function rotation(client)
    local p
    if client=="Retail" then
        -- Retail has its own cleanup window. Here only its result: macro gone, backup kept, name held.
        for _,v in ipairs(profiles) do if v.client==client and v.spec==104 then p=v end end
        local f,B=druid(client,p,90)
        assert(#B.Preview().dps.actions==1 and B.Confirm(true) and f.bar[61])
        local name,index=f.bar[61].name,nil
        for i,m in ipairs(f.list) do if m.name==name then index=i end end
        local entry=f.list[index]
        for _,line in ipairs(B.Tartarus.Lines(B.Preview(),function(a) return a.name or a.kind end)) do
            assert(not (line:find("^F ") and line:find("No suitable ability",1,true)),line)
        end
        f.N.char.macroBackups={{owner=f.M.Library().owner,entries={{name=entry.name,icon=entry.icon,body=entry.body}}}}
        table.remove(f.list,index)
        for _,a in pairs(f.bar) do if a.kind=="macro" and a.id>120+index then a.id=a.id-1 end end
        f.bar[61]=nil
        for slot,owned in pairs(B.state.managed) do if owned.kind=="macro" and f.bar[slot] then owned.id=f.bar[slot].id end end
        B.ReleaseSlot(61)
        assert(f.M.Held(name) and #B.Preview().dps.actions==1 and B.preview.dps.actions[1].name==name)
        assert(B.Confirm(true) and f.bar[61].name==name and not f.M.Held(name))
        return
    end
    for _,v in ipairs(profiles) do if v.client==client and v.class=="DRUID" then p=p or v end end
    local f,B=druid(client,p,12)
    local plan=B.Preview()
    assert(#plan.dps.actions==2 and plan.dps.actions[1].role=="bear" and plan.dps.actions[2].role=="caster" and B.Confirm(true))
    local name,body=f.bar[61].name,nil
    for _,m in ipairs(f.list) do if m.name==name then body=m.body end end
    assert(name and body:find("[form:1",1,true) and f.bar[62])
    local function shown(C)
        local lines={}
        for _,line in ipairs(C.Tartarus.Lines(C.Preview(),function(a) return a.name or a.kind end)) do
            if line:find("^F ") or line:find("^G ") then lines[#lines+1]=line end
        end
        local text=table.concat(lines,"\n")
        assert(text:find("Bear rotation",1,true) and not text:find("No suitable ability",1,true)
            and not text:find("No healing rotation",1,true),text)
    end
    shown(B)
    f.shift(1)
    f.event("UPDATE_SHAPESHIFT_FORM")
    f.shift(0)
    f.event("UPDATE_SHAPESHIFT_FORM")
    f.flush()
    shown(B)
    assert(f.bar[61].name==name and not B.state.protected[61])
    -- Everything deleted through the addon's own double confirmation. An explicit preview brings the rotation back.
    f.env.MacroFrame:Show()
    -- The game reports the emptied slots while the deletion is still running.
    f.afterDelete=function() for _,s in ipairs({0,61,62}) do f.event("ACTIONBAR_SLOT_CHANGED",s) end end
    local all=f.M.Preview("all")
    f.shift(0)
    assert(all and #all.targets==#f.list and f.M.Confirm(all,true)=="done" and #f.list==0 and not f.bar[61])
    f.env.MacroFrame:Hide()
    f.flush()
    assert(#f.list==0 and not B.state.protected[61] and not B.state.protected[62])
    local held=B.Preview()
    assert(#held.dps.actions==2 and held.dps.actions[1].name==name and #f.list==0)
    assert(B.Confirm(true) and f.bar[61].name==name and f.bar[62] and not f.M.Held(name))
    for _,m in ipairs(f.list) do if m.name==name then assert(m.body==body) end end
    shown(B)
end

local function clicks(client)
    local f,B=setup(client)
    row(f)
    f.enable()
    f.spells={f.first}
    for _,k in ipairs({"click3","click5","click6"}) do f.link(k) end
    f.bar[f.cells[6].action]={kind="item",id=3}
    local places=B.ClassSlots(false)
    assert(#places==2 and places[1].key=="click5" and places[2].key=="click3")
end

-- A buff macro of the installed version keeps its text and stays managed. A new one has the player at the end.
local function buffs(client)
    local retail=client=="Retail"
    local f,B=setup(client)
    f.class,f.spec="PALADIN",retail and 65 or 1
    f.spells={spell(1044,"Freedom",not retail and 1 or nil)}
    f.enable()
    f.extra("SHIFT-1")
    f.extra("SHIFT-2")
    assert(B.Preview() and B.Confirm())
    local slot=f.slot("SHIFT-1")
    local text="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead] Freedom"
    f.list={{name="NRFFreedom1",icon=134400,body=text}}
    f.bar[slot]={kind="macro",id=121,name="NRFFreedom1"}
    B.state.classMacros={["1044:FH"]={entry={name="NRFFreedom1",icon=134400,body=text},owner=f.M.Library().owner,slot=slot}}
    B.state.managed[slot]={kind="macro",id=121,name="NRFFreedom1",category="extra",classSpell=1044,classKind="FH",key="SHIFT-1"}
    f.event("UPDATE_MACROS")
    assert(not B.state.protected[slot] and B.VerifyClass(B.state.managed[slot],slot))
    local option
    for i,v in ipairs(B.ClassVariants()) do if v.id==1044 then option=B.ClassProposal(i,f.slot("SHIFT-2")) end end
    assert(option.body=="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Freedom")
    assert(option.entry.name=="NRFFreedom2" and B.ConfirmClass(option) and f.list[1].body==text and f.bar[slot].id==121)
end

for _,client in ipairs(clients) do
    for name,test in pairs({direct=direct,cleanup=cleanup,forms=forms,rotation=rotation,clicks=clicks,buffs=buffs}) do
        local ok,err=xpcall(function() test(client) end,debug.traceback)
        if not ok then print("FEHLT "..client.." "..name..": "..err:gsub("\n.*xpcall.*$","")) failed=true end
    end
    assert(not failed,"findings")
    print("findings: "..client.." pass")
end
