-- Astra review of 28.12.2026, B2, B3 and B4: "Undo" brings back exactly what was there, loses no backup on a partial failure, and takes neither
-- a macro that only has the same name nor an unreadable slot for something else. What the player changed since then stays.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local function at(f,slot) local a=f.bar[slot] return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function fresh(class)
    local f,B,K=L.start(client,class or retail and "PALADIN" or "ROGUE",class=="DRUID" and (retail and 80 or 24) or retail and 90 or 60,nil,
        class=="DRUID" and (retail and 104 or nil) or class~="DRUID" and (retail and 70 or 3) or nil)
    f.env.print=function() end
    f.items[7],f.items[8]=1,1
    f.tell("PLAYER_ENTERING_WORLD") f.wait()
    f.bar={} f.tab=2
    return f,B,K,B.Clear,f.N.MacroTools.Reset
end
local function item(id) return {kind="item",id=id or 7} end
local function setup(f,K) local r K.RunSetup(function(result) r=result end) f.wait() return r end
local function open(f) f.env.MacroFrame:Show() f.selected=#f.list>0 and 1 or nil end
local function close(f) f.wait() f.env.MacroFrame:Hide() local hide=f.env.MacroFrame.scripts.OnHide if hide then hide(f.env.MacroFrame) end f.wait() f.wait() end
local function stack(f) return #(f.N.char.macroBackups or {}) end
local function count(f,name,icon) local n=0 for _,m in ipairs(f.list) do if m.name==name and (not icon or m.icon==icon) then n=n+1 end end return n end

-- B2. A class macro twice, the second one with an icon of its own. The keypad makes one again by itself, "Undo" still brings back both.
do
    local f,B,K,C,R=fresh("DRUID")
    assert(K.Automatic())
    local name=retail and "NRFSymbio1" or "NRFMark1"
    local copy for _,m in ipairs(f.list) do if m.name==name then copy={name=name,icon=999999,body=m.body} end end
    f.list[#f.list+1]=assert(copy)
    local total=#f.list
    open(f) R.Click() assert(#f.list==0 and stack(f)==1)
    close(f) assert(count(f,name)==1,"made again by itself: "..count(f,name))
    open(f) R.Undo()
    assert(count(f,name)==2 and count(f,name,999999)==1 and #f.list==total and stack(f)==0,"back: "..count(f,name).." with its icon "..count(f,name,999999).." of "..#f.list.."/"..total)
end
-- B2. Two macros of one name, WoW carries out only the first call. The next "Undo" brings back the other one, whatever its text.
for _,api in ipairs({"DeleteMacro","CreateMacro","none"}) do for _,body in ipairs({"/dance","/wave"}) do
    local f,B,K,C,R=fresh("DRUID")
    f.list={{name="Test",icon=1,body="/dance"},{name="Test",icon=1,body=body}}
    open(f)
    local run,n=f.env[api],0
    if run then f.env[api]=function(...) n=n+1 if n==1 then return run(...) end end end
    R.Click()
    if api=="CreateMacro" then open(f) R.Undo() end
    if run then assert(#f.list==1 and stack(f)==1,api.." "..body..": the backup is gone") f.env[api]=run end
    open(f) R.Undo()
    local texts={} for i,m in ipairs(f.list) do texts[i]=m.body end table.sort(texts)
    assert(#f.list==2 and table.concat(texts," ")=="/dance "..body and stack(f)==0,api.." "..body..": "..table.concat(texts," ").." backups "..stack(f))
end end
-- B2. Deleted, but WoW does not list the macros any more: nothing is known, so the backup keeps everything.
do
    local f,B,K,C,R=fresh("DRUID")
    f.list={{name="Test",icon=1,body="/dance"},{name="Z",icon=1,body="/wave"}}
    open(f)
    local run,read=f.env.DeleteMacro,f.env.GetNumMacros
    f.env.DeleteMacro=function(i) run(i) f.env.GetNumMacros=function() return nil end end
    local text=R.Click() f.env.GetNumMacros=read
    assert(stack(f)==1 and text:find("backup stays complete",1,true),text)
    open(f) R.Undo() assert(#f.list==2 and stack(f)==0,"back "..#f.list)
end
-- Control: a name the player has used for something else since then is not overwritten, and the backup waits.
do
    local f,B,K,C,R=fresh("DRUID")
    f.list={{name="Test",icon=1,body="/dance"}}
    open(f) R.Click() f.list={{name="Test",icon=1,body="/new"}}
    open(f) R.Undo() assert(#f.list==1 and f.list[1].body=="/new" and stack(f)==1)
end

-- B3. An own item on F, setup, all macros deleted, F made again by itself. Both steps of "Undo" lead back to the item.
for _,change in ipairs({"none","hand","macros back"}) do
    local f,B,K,C,R=fresh()
    f.bar[49]=item()
    assert(setup(f,K)=="filled" and f.bar[49].kind=="macro")
    open(f) R.Click() assert(#f.list==0) close(f)
    assert(f.bar[49] and f.bar[49].kind=="macro","F came back")
    if change=="macros back" then open(f) R.Undo() close(f) end
    if change=="hand" then f.bar[49]=item(8) f.event("ACTIONBAR_SLOT_CHANGED",49) f.wait() end
    local n=0 while K.CanUndo() and n<5 do n=n+1 if not K.Undo() then break end end
    assert(at(f,49)==(change=="hand" and "item 8" or "item 7") and not K.CanUndo(),change..": F holds "..at(f,49).." after "..n)
end

-- B4a. The macro was renamed, another one has its name now. It never takes the slot, and the way back stays open.
-- A name like those of the add-on makes no macro one of the add-on.
for _,own in ipairs({"Own","NRFMine1","NRFRot8"}) do for _,way in ipairs({"clear","automatic"}) do for _,case in ipairs({"renamed","same"}) do
    local f,B,K,C=fresh()
    local slot=way=="clear" and 25 or 2
    f.list[#f.list+1]={name=own,icon=1,body="/dance"} f.bar[slot]={kind="macro",id=f.base+#f.list,name=own}
    assert(not K.Own(slot) and not B.state.managed[slot])
    if way=="clear" then assert(C.Take(C.Look(true))) else assert(K.Automatic()) end
    assert(at(f,slot)~="macro "..own)
    if case=="renamed" then
        for _,m in ipairs(f.list) do if m.name==own then m.name="Renamed" end end
        f.list[#f.list+1]={name=own,icon=1,body="/wave"}
    end
    local undo=way=="clear" and C or K
    undo.Undo()
    local m=f.bar[slot] and f.bar[slot].kind=="macro" and f.list[f.bar[slot].id-f.base]
    if case=="same" then assert(m and m.body=="/dance" and not undo.CanUndo(),way.." control "..at(f,slot))
    else
        assert(not (m and m.body=="/wave"),way..": the wrong macro was placed")
        assert(undo.CanUndo(),way..": the way back is gone")
        -- Named as before: the next try finds it.
        for i=#f.list,1,-1 do if f.list[i].body=="/wave" then table.remove(f.list,i) end end
        for _,x in ipairs(f.list) do if x.name=="Renamed" then x.name=own end end
        assert(undo.Undo() and at(f,slot)=="macro "..own,way.." second try "..at(f,slot))
    end
end end end
-- B4a. Two macros of that name and text now: only the one with the saved icon counts, without it the way back stays open. Of two scopes the
-- saved one. A text WoW does not tell for the moment is no match either.
for _,way in ipairs({"clear","automatic"}) do for _,case in ipairs({"icon","no icon","scope","unreadable"}) do
    local f,B,K,C=fresh()
    local slot,read=way=="clear" and 25 or 2,f.env.GetMacroInfo
    local icon=f.env.C_Macro.GetSelectedMacroIcon f.env.C_Macro.GetSelectedMacroIcon=function(id) if id<=f.base then return f.account[id].icon end return icon(id) end
    f.env.GetMacroInfo=function(id) if id<=f.base then local m=f.account[id] return m.name,1,m.body end return read(id) end
    f.list[#f.list+1]={name="NRFMine1",icon=5,body="/dance"} f.bar[slot]={kind="macro",id=f.base+#f.list,name="NRFMine1"}
    if way=="clear" then assert(C.Take(C.Look(true))) else assert(K.Automatic()) end
    local mine for _,m in ipairs(f.list) do if m.name=="NRFMine1" then mine=m end end
    if case=="icon" then table.insert(f.list,1,{name="NRFMine1",icon=6,body="/dance"})
    elseif case=="no icon" then mine.icon=7 table.insert(f.list,1,{name="NRFMine1",icon=6,body="/dance"})
    elseif case=="scope" then f.account[#f.account+1]={name="NRFMine1",icon=5,body="/dance"} mine.name="Renamed"
    else local tell=f.env.GetMacroInfo f.env.GetMacroInfo=function(id) local n,i,b=tell(id) if n=="NRFMine1" then b=nil end return n,i,b end end
    local undo=way=="clear" and C or K
    local ok=undo.Undo()
    local a=f.bar[slot]
    if case=="icon" then assert(ok and a and a.id>f.base and f.list[a.id-f.base]==mine and not undo.CanUndo(),way..": the other copy, "..at(f,slot))
    else assert(not ok and at(f,slot)~="macro NRFMine1" and undo.CanUndo(),way.." "..case..": "..at(f,slot)) end
end end
-- B4a. The macros of the add-on itself, also where the player moved one by hand (third review of 28.12.2026). Their name proves as little:
-- only the saved text comes back, or one NoRushFlow has written since. Anything else of that name keeps the step open, named and complete.
local OLD="old backup without the macro text"
local function class(retail_) return retail_ and "NRFSymbio1" or "NRFMark1" end
local function texts(f) -- The model tells nothing about macros of the account otherwise.
    local env=f.env local read,icon=env.GetMacroInfo,env.C_Macro.GetSelectedMacroIcon
    env.GetMacroInfo=function(id) if id<=f.base then local m=f.account[id] if m then return m.name,1,m.body end return end return read(id) end
    env.C_Macro.GetSelectedMacroIcon=function(id) if id<=f.base then return f.account[id] and f.account[id].icon end return icon(id) end
end
local function relog(f)
    local g,B,K=L.start(client,f.class or "DRUID",retail and 80 or 24,f,retail and 104 or nil)
    g.env.print=function() end g.tell("PLAYER_ENTERING_WORLD") g.wait() texts(g)
    return g,B,K,B.Clear
end
local function taken(way) -- A macro of the add-on leaves its slot, "Undo" owes it.
    local f,B,K,C=fresh("DRUID") f.class="DRUID"
    assert(K.Automatic()) texts(f)
    local slot,name=way=="F" and 49 or way=="clear" and 25 or 2,class(retail)
    if way=="F" then name=f.bar[49].name assert(name:match("^NRFRot%d") and K.Own(49))
    else
        local own for n,a in pairs(f.bar) do if a.name==name and K.Own(n) then own=a end end
        f.bar[slot]={kind="macro",id=assert(own,"no macro of the add-on").id,name=name} f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait()
    end
    if way=="automatic" then assert(K.Automatic()) else assert(C.Take(C.Look(way=="clear"))) end
    assert(at(f,slot)~="macro "..name)
    local mine for _,m in ipairs(f.list) do if m.name==name then mine=m end end
    return f,B,K,C,slot,name,assert(mine)
end
local function step(way,B) return way=="automatic" and B.Keypad or B.Clear end
local function text(f,slot) local a=f.bar[slot] if not a or a.kind~="macro" then return end
    local m=a.id>f.base and f.list[a.id-f.base] or f.account[a.id] return m and m.body,m end
local function told(way,B) return table.concat(way=="automatic" and B.Keypad.report.rows or B.Clear.rows or {},"\n") end
local function entries(way,B) -- Every step that is kept, for saved states of earlier versions.
    local list,keypad={},B.state.keypad or {}
    local function add(undo,field) for _,e in pairs(undo or {}) do list[#list+1]=e[field] end end
    add(keypad.undo,"before") add(keypad.older and keypad.older.undo,"before")
    for _,c in pairs(B.state.cleared or {}) do add(c.slots,"content") add(c.undo,"before") end
    return list
end
local function remove(f,macro) for i,m in ipairs(f.list) do if m==macro then table.remove(f.list,i)
    for _,a in pairs(f.bar) do if a.kind=="macro" and a.id>f.base+i then a.id=a.id-1 end end return end end end
for _,way in ipairs({"F","clear","automatic"}) do
    for _,case in ipairs({"same","relog","old","account too","renamed","renamed relog","renamed old","deleted","filled","account","edited"}) do
        local f,B,K,C,slot,name,mine=taken(way)
        local body,what=mine.body,way.." "..case
        local good=case=="same" or case=="relog" or case=="account too"
        local other={name=name,icon=4,body="/wave"}
        if case:find("old") then for _,e in ipairs(entries(way,B)) do e.scope,e.body,e.icon,e.ours,e.unsure=nil end end
        if case:find("renamed") or case=="filled" or case=="account" then mine.name="Renamed" end
        if case=="deleted" then remove(f,mine) end
        if case=="account" or case=="account too" then other.body=body f.account[#f.account+1]=other
        elseif case=="edited" then mine.body=body.."\n/say other"
        elseif not good then f.list[#f.list+1]=other end
        if case=="filled" then f.bar[slot]={kind="macro",id=f.base+#f.list,name=name} f.event("ACTIONBAR_SLOT_CHANGED",slot) end
        f.event("UPDATE_MACROS") f.wait()
        if case:find("relog") then f,B,K,C=relog(f) end
        local undo=step(way,B)
        local ok=undo.Undo()
        local now,which=text(f,slot)
        if case=="old" then -- Without its text nothing proves the macro, not even an untouched one (fifth review below).
            assert(not ok and undo.CanUndo() and at(f,slot)~="macro "..name and told(way,B):find(OLD,1,true),what..": "..at(f,slot).." "..told(way,B))
        elseif good then
            assert(ok and now==body and f.bar[slot].id>f.base and (way=="automatic" or not undo.CanUndo()),what..": "..at(f,slot).." "..told(way,B))
        else
            local before=at(f,slot)
            assert(not ok and undo.CanUndo(),what..": the way back is gone")
            assert(case=="filled" and now=="/wave" or case~="filled" and before~="macro "..name,what..": the wrong macro was placed")
            assert(told(way,B):find(case:find("old") and OLD or "another macro has this name now",1,true),what..": not named\n"..told(way,B))
            assert(not undo.Undo() and at(f,slot)==before and undo.CanUndo(),what..": again")
            assert(not B.state.managed[slot] or B.state.managed[slot].name~=name,what..": taken for our own")
            -- The original is there again under its name: the same step ends.
            for i=#f.list,1,-1 do if f.list[i].body=="/wave" then remove(f,f.list[i]) end end
            if case=="filled" then f.bar[slot]=nil end
            if case=="account" then f.account[#f.account]=nil end
            if case=="deleted" then f.list[#f.list+1]={name=name,icon=mine.icon,body=body}
            else for _,m in ipairs(f.list) do if m.name=="Renamed" then m.name=name end end end
            if case=="edited" then mine.body=body end
            f.event("UPDATE_MACROS") f.wait()
            if case=="renamed old" then assert(not undo.Undo() and undo.CanUndo() and at(f,slot)==before,what..": "..at(f,slot))
            elseif case=="filled" and way=="automatic" then -- Emptied by hand is an answer of the player as well.
                undo.Undo() assert(text(f,slot)~="/wave",what)
            else assert(undo.Undo() and text(f,slot)==body,what.." second try "..at(f,slot).." "..told(way,B)) end
        end
    end
end
-- B4a. Several steps: a macro of the add-on twice in a row. Each one waits for its own, and all of them lead back.
do
    local f,B,K,C,slot,name,mine=taken("automatic")
    local body=mine.body
    assert(C.Take(C.Look(false)))
    mine.name="Renamed" f.list[#f.list+1]={name=name,icon=4,body="/wave"} f.event("UPDATE_MACROS") f.wait()
    local own local function wrong() for n in pairs(f.bar) do if text(f,n)=="/wave" then return n end end return nil end
    assert(not C.Undo() and C.CanUndo() and not wrong(),"cleared: "..tostring(wrong()))
    assert(not K.CanUndo(),"the earlier step waits behind the open one")
    remove(f,f.list[#f.list]) mine.name=name f.event("UPDATE_MACROS") f.wait()
    assert(C.Undo() and K.CanUndo() and K.Undo() and text(f,slot)==body,"both steps "..at(f,slot))
end
-- B4a. A sequence NoRushFlow itself has continued since, with a new spell. This text it wrote itself, so it comes back and keeps following.
for _,way in ipairs({"F","moved"}) do for _,case in ipairs({"own","foreign"}) do
    local spec,from,to=retail and 250 or 1,8,14
    local p for _,x in ipairs(L.X.profiles) do if x.client==client and x.class==(retail and "DEATHKNIGHT" or "WARRIOR") and x.spec==spec then p=x end end
    local f,B,K=L.start(client,p.class,from,nil,spec) f.env.print=function() end
    f.env.EditMacro=function(i,_,_,body) f.list[i-f.base].body=body return i end
    local function book(level) f.spells={} for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=level then
        f.spells[#f.spells+1]=L.X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end f.level=level end
    book(from) assert(K.Automatic()) f.wait() f.N.RefreshRotationPresets() f.wait()
    local slot=way=="moved" and 25 or 49
    local m=f.list[f.bar[49].id-f.base] local old,name=m.body,m.name
    if way=="moved" then f.bar[25]={kind="macro",id=f.bar[49].id,name=name} end
    assert(B.Clear.Take(B.Clear.Look(way=="moved")))
    book(to) f.tell("PLAYER_LEVEL_UP",to) f.tell("SPELLS_CHANGED") f.N.RefreshRotationPresets() f.wait() f.wait()
    assert(m.body~=old and m.name==name,"the model did not continue the sequence")
    if case=="foreign" then m.name="Renamed" f.list[#f.list+1]={name=name,icon=4,body="/wave"} f.event("UPDATE_MACROS") f.wait() end
    local ok=B.Clear.Undo() f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait()
    if case=="own" then
        assert(ok and text(f,slot)==m.body and not B.Clear.CanUndo(),way.." continued: "..at(f,slot))
        assert(slot==25 or K.Own(49) and not B.state.protected[49],"F does not follow any more")
    else assert(not ok and text(f,slot)~="/wave" and B.Clear.CanUndo(),way.." continued, foreign: "..at(f,slot)) end
end end
-- B4a. A step of an earlier version about a macro of the player has only a name. It does not decide, whatever carries it now.
for _,way in ipairs({"clear","automatic"}) do
    local f,B,K,C=fresh()
    local slot=way=="clear" and 25 or 2
    f.list[#f.list+1]={name="Own",icon=1,body="/dance"} f.bar[slot]={kind="macro",id=f.base+#f.list,name="Own"}
    if way=="clear" then assert(C.Take(C.Look(true))) else assert(K.Automatic()) end
    for _,e in ipairs(entries(way,B)) do e.scope,e.body,e.icon,e.ours,e.unsure=nil end
    local undo=step(way,B)
    assert(not undo.Undo() and at(f,slot)~="macro Own" and undo.CanUndo(),way.." old: "..at(f,slot))
end
-- Fourth review of B4, 1. A second macro gets the name of the one NoRushFlow has put on a slot. That is no change by hand: with the number of
-- the macro its scope and text decide, without it the step stays open, named and complete until the name is clear again.
local KEY=retail and 57 or 11
local function mine(f,slot) f.list[#f.list+1]={name="Meins",icon=4,body="/dance"} f.bar[slot]={kind="macro",id=f.base+#f.list,name="Meins"} end
local function private(slot)
    local f,B,K,C=fresh("DRUID") texts(f)
    mine(f,slot) assert(K.Automatic())
    local _,m=text(f,slot) assert(m and m.name~="Meins" and K.Own(slot),"nothing of the add-on on "..slot)
    return f,B,K,C,m
end
local function back(f,slot) return text(f,slot)=="/dance" and f.bar[slot].id>f.base end
for _,slot in ipairs({KEY,49}) do for _,spell in ipairs({true,false}) do
    for _,case in ipairs({"alone","account, same text","account, other text","character, other text","character, same text","resolved","other name"}) do
        local f,B,K,C,m=private(slot)
        local what=slot.." "..case..(spell and " spell" or " number")
        -- WoW names the spell of the macro, or its number.
        local info=f.env.GetActionInfo f.env.GetActionInfo=function(n)
            local a=f.bar[n] if a and a.kind=="macro" then if spell then return "macro",774,"spell" end return "macro",a.id end return info(n) end
        local other={name=case=="other name" and "Else" or m.name,icon=3,body=case:find("same") and m.body or "/wave"}
        local list=case:find("character") and f.list or f.account
        if case~="alone" then list[#list+1]=other f.event("UPDATE_MACROS") f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait() end
        if case=="resolved" then list[#list]=nil f.event("UPDATE_MACROS") f.wait() end
        local ok=K.Undo()
        local rows=table.concat(K.report.rows,"\n")
        assert(not rows:find("changed by hand",1,true),what..": taken for a change by hand\n"..rows)
        local clear=case=="alone" or case=="resolved" or case=="other name" or not spell and case~="character, same text"
        if clear then assert(ok and back(f,slot) and not K.CanUndo(),what..": "..at(f,slot).." "..rows)
        else
            assert(not ok and K.CanUndo() and B.state.keypad.undo[slot] and select(2,text(f,slot))==m,what..": the way back is gone, "..at(f,slot))
            assert(rows:find("several macros have this name",1,true),what..": not named\n"..rows)
            assert(not K.Undo() and K.CanUndo(),what..": again")
            if case=="character, same text" then for i=#f.list,1,-1 do if f.list[i]==other then remove(f,other) break end end else list[#list]=nil end
            f.event("UPDATE_MACROS") f.wait()
            assert(K.Undo() and back(f,slot) and not K.CanUndo(),what.." second try: "..at(f,slot).." "..table.concat(K.report.rows,"\n"))
        end
    end
    -- Controls: what the player really did stays, and the step is settled.
    for _,case in ipairs({"account macro","own macro","text","item","taken off"}) do
        local f,B,K,C,m=private(slot)
        local what=slot.." by hand, "..case
        f.env.GetActionInfo=(function(info) return function(n) local a=f.bar[n] if a and a.kind=="macro" then
            if spell and case~="account macro" then return "macro",774,"spell" end return "macro",a.id end return info(n) end end)(f.env.GetActionInfo)
        if case=="account macro" then f.account[#f.account+1]={name=m.name,icon=3,body=m.body} f.bar[slot]={kind="macro",id=#f.account,name=m.name}
        elseif case=="own macro" then f.list[#f.list+1]={name="Zzz",icon=3,body="/wave"} f.bar[slot]={kind="macro",id=f.base+#f.list,name="Zzz"}
        elseif case=="text" then m.body="/wave"
        elseif case=="item" then f.bar[slot]=item(8) else f.bar[slot]=nil end
        f.event("UPDATE_MACROS") f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait()
        local before,id=at(f,slot),f.bar[slot] and f.bar[slot].id
        K.Undo()
        assert(at(f,slot)==before and (f.bar[slot] and f.bar[slot].id)==id and not K.CanUndo(),what..": "..at(f,slot).." instead of "..before)
        assert(table.concat(K.report.rows,"\n"):find("changed by hand",1,true),what..": not named")
    end
end end
-- Fourth review of B4, 2. NoRushFlow takes its own macro off again and puts it back with later clicks. All of them join the first step.
for _,clicks in ipairs({3,4,5}) do for _,case in ipairs({"none","event","hand","text"}) do
    local f,B,K,C,m=private(KEY)
    local what=clicks.." clicks, "..case
    local all,less=f.spells,{} for _,x in ipairs(all) do if not m.body:find(x.name,1,true) then less[#less+1]=x end end
    assert(#less<#all)
    for n=2,clicks do
        f.spells=n%2==0 and less or all
        if case=="event" then f.tell("SPELLS_CHANGED") end
        if case=="text" and n==2 then m.body="/wave" f.event("UPDATE_MACROS") f.wait() end
        if case=="hand" and n==3 then f.bar[KEY]=item(8) f.event("ACTIONBAR_SLOT_CHANGED",KEY) f.wait() end
        assert(K.Automatic()) if case=="event" then f.wait() end
        assert((f.bar[KEY]~=nil)==(n%2==1),what..": click "..n.." "..at(f,KEY))
    end
    assert(K.Undo() and K.CanUndo(),what..": first step back") assert(K.Undo() and not K.CanUndo(),what..": second step back")
    if case=="hand" then assert(at(f,KEY)=="item 8",what..": "..at(f,KEY))
    elseif case=="text" then assert(text(f,KEY)=="/wave" and select(2,text(f,KEY))==m,what..": "..at(f,KEY))
    else assert(back(f,KEY),what..": "..at(f,KEY)) end
end end
-- Fourth review of B4, 3. A step of an earlier version without a text. A macro of that name NoRushFlow has made since then is no proof, neither
-- for an empty slot nor for one it already lies on.
local function strip(way,B) for _,e in ipairs(entries(way,B)) do e.scope,e.body,e.icon,e.ours,e.unsure=nil end end
for _,filled in ipairs({false,true}) do
    local f,B,K,C=fresh("DRUID") texts(f)
    local name=class(retail)
    f.list[#f.list+1]={name=name,icon=3,body="/dance"} local old=f.list[#f.list]
    f.bar[25]={kind="macro",id=f.base+#f.list,name=name}
    assert(C.Take(C.Look(true)) and not f.bar[25]) strip("clear",B)
    old.name="Renamed" f.event("UPDATE_MACROS")
    assert(K.Automatic() and f.bar[KEY].name==name)
    local made=f.clone(f.bar[KEY]) assert(K.Undo() and not K.CanUndo())
    if filled then f.bar[25]=made f.event("ACTIONBAR_SLOT_CHANGED",25) f.wait() end
    for try=1,2 do
        assert(not C.Undo() and C.CanUndo() and at(f,25)==(filled and "macro "..name or "-"),"old, made since then"..(filled and ", filled" or "")..": "..at(f,25).." try "..try)
        assert(told("clear",B):find(OLD,1,true),told("clear",B))
    end
end
for _,filled in ipairs({false,true}) do -- The same for "Automatic": the macro of that name is only in the notes of today.
    local f,B,K,C=fresh("DRUID") texts(f)
    local name=class(retail)
    f.list[#f.list+1]={name=name,icon=3,body="/dance"} local old=f.list[#f.list]
    f.bar[2]={kind="macro",id=f.base+#f.list,name=name}
    assert(K.Automatic()) strip("automatic",B)
    local own=assert(select(2,text(f,KEY))) local was=own.name assert(was~=name)
    old.name="Renamed" own.name=name
    for _,a in pairs(f.bar) do if a.name==was then a.name=name end end
    for _,list in ipairs({B.state.classMacros,B.state.keypad.supply}) do for _,saved in pairs(list) do
        local e=saved.entry or saved if e.name==was then e.name=name end end end
    if filled then f.bar[2]=f.clone(f.bar[KEY]) f.event("ACTIONBAR_SLOT_CHANGED",2) end
    f.event("UPDATE_MACROS") f.wait()
    assert(not K.Undo() and K.CanUndo() and (filled or at(f,2)~="macro "..name),"automatic, made since then: "..at(f,2))
end
-- Fifth review of B4. The player changed a macro of the add-on before or after it left its slot, renamed it, and NoRushFlow made its own again.
-- A step without a text looks the same both ways, whatever the notes about the slot, the class macro or the keypad say. It always waits, also
-- for an untouched macro, until something else lies there. A step with its text still brings back exactly that.
local function rewrite(f,m,name,body) -- As in the macro window: the list is sorted again, WoW may tell nothing about the slots.
    local on={} for n,a in pairs(f.bar) do if a.kind=="macro" and a.id>f.base then on[n]=f.list[a.id-f.base] end end
    f.env.MacroFrame:Show() f.selected,f.tab=1,2
    m.name,m.body=name or m.name,body or m.body
    table.sort(f.list,function(a,b) return a.name<b.name end)
    for i,x in ipairs(f.list) do for n,o in pairs(on) do if o==x then f.bar[n].id,f.bar[n].name=f.base+i,x.name end end end
    f.fire("UPDATE_MACROS") close(f)
end
for _,slot in ipairs(retail and {57,25,49} or {11,107,25,49}) do for _,old in ipairs({true,false}) do
    for _,case in ipairs({"untouched","before","after","before, kept","before, late"}) do
        local f,B,K,C=fresh("DRUID") f.class="DRUID" texts(f)
        assert(K.Automatic()) f.wait()
        local home=slot==25 and KEY or slot
        local what=slot.." "..case..(old and " old" or "")
        local _,m=text(f,home) assert(m and m.name:match("^NRF"),what..": nothing of the add-on")
        local name,body=m.name,m.body
        if case:find("before") then rewrite(f,m,nil,"/dance") end
        if slot==25 then f.bar[25],f.bar[home]=f.bar[home],nil f.event("ACTIONBAR_SLOT_CHANGED",home) f.event("ACTIONBAR_SLOT_CHANGED",25) f.wait() end
        local was=m.body
        assert(C.Take(C.Look(true)) and not f.bar[slot],what)
        if old then strip("clear",B) end
        if case=="after" then rewrite(f,m,nil,"/dance") end
        if case=="before" or case=="after" then rewrite(f,m,"Zprivat") end
        f,B,K,C=relog(f)
        if case=="before, late" then for _,x in ipairs(f.list) do if x.name==name then rewrite(f,x,"Zprivat") break end end end
        if case~="untouched" and case~="before, kept" then
            assert(K.Automatic()) f.wait()
            local own for _,x in ipairs(f.list) do if x.name==name and x.body==body then own=x end end
            assert(own,what..": not made again")
            assert(K.Undo() and not K.CanUndo(),what..": the later step") f.wait()
        end
        local function private() for _,x in ipairs(f.list) do if x.body=="/dance" then return x.name end end end
        local kept=private()
        local good=not old and (case=="untouched" or case=="before, kept" or case=="after")
        for try=1,2 do
            local ok=C.Undo() f.wait()
            if good then assert(ok and text(f,slot)==was and not C.CanUndo(),what..": "..at(f,slot).." "..told("clear",B)) break end
            assert(not ok and C.CanUndo() and not f.bar[slot],what..": "..at(f,slot).." try "..try)
            assert(told("clear",B):find(old and OLD or "another macro has this name now",1,true),what..": not named\n"..told("clear",B))
            assert(not B.state.managed[slot],what..": taken for our own")
            if try==1 then f,B,K,C=relog(f) end
        end
        assert(private()==kept,what..": the player's macro was touched")
        if old then -- Something else on the slot is the player's answer. It stays, and the step ends.
            f.bar[slot]=item() f.event("ACTIONBAR_SLOT_CHANGED",slot) f.wait()
            C.Undo() assert(at(f,slot)=="item 7",what..": "..at(f,slot))
            for _,e in ipairs(C.Left()) do assert(e.slot~=slot,what..": still open") end
        end
    end
end end
-- The same for "Automatic": neither the sequence on F, which its click left alone, nor any other note proves a copy without its text.
do
    local f,B,K=fresh("DRUID") texts(f)
    assert(K.Automatic())
    local name=f.bar[49].name
    f.bar[2]=f.clone(f.bar[49]) f.event("ACTIONBAR_SLOT_CHANGED",2) f.wait()
    assert(K.Automatic() and at(f,2)~="macro "..name) strip("automatic",B)
    local lies=at(f,2)
    assert(not K.Undo() and K.CanUndo() and at(f,2)==lies and told("automatic",B):find(OLD,1,true),"old copy of F: "..at(f,2).." "..told("automatic",B))
    f.bar[2]=item() f.event("ACTIONBAR_SLOT_CHANGED",2) f.wait()
    assert(K.Undo() and at(f,2)=="item 7","old copy of F, answered: "..at(f,2).." "..told("automatic",B)) -- The step before it is next.
end
-- B4b. A slot WoW does not let read is neither empty nor changed by hand. Nothing is written, the next try asks again.
for _,way in ipairs({"clear","automatic"}) do
    local f,B,K,C=fresh()
    f.bar[2]=item()
    if way=="clear" then assert(C.Take(C.Look(false))) f.bar[2]=item(8) else assert(K.Automatic()) end
    local before,read=at(f,2),f.env.GetActionInfo
    f.env.GetActionInfo=function(n) if n==2 then error("not readable") end return read(n) end
    local undo=way=="clear" and C or K
    local ok=undo.Undo()
    f.env.GetActionInfo=read
    assert(not ok and at(f,2)==before and undo.CanUndo(),way..": "..at(f,2).." "..tostring(ok))
    assert(undo.Undo() and at(f,2)==(way=="clear" and "item 8" or "item 7"),way.." second try "..at(f,2))
end
-- B4c. WoW refuses once to put something back. The slot stays recognized as our own, the second try works, also after a relog.
for _,relog in ipairs({false,true}) do
    local f,B,K=fresh()
    f.bar[9]=item()
    assert(setup(f,K)=="filled" and at(f,9)~="item 7")
    local pick=f.env.C_Item.PickupItem f.env.C_Item.PickupItem=function() end
    assert(not K.Undo() and K.CanUndo()) f.env.C_Item.PickupItem=pick
    if relog then
        local g,C2,K2=L.start(client,retail and "PALADIN" or "ROGUE",retail and 90 or 60,f,retail and 70 or 3)
        f,B,K=g,C2,K2 f.env.print=function() end f.items[7]=1
    end
    assert(K.Undo() and at(f,9)=="item 7" and not K.CanUndo(),"second try "..at(f,9))
end
print("rueckweg ok "..client)
