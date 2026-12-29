-- Zentrale #80, 28.12.2026: "Delete all macros for this character" with old, full and doubled macro lists, and the sequences for F and G
-- afterwards. A monk had "Heal" three times. WoW sorts such names anew with every change, and the check by name took that for a refusal:
-- nothing was deleted, nothing was created any more, F and G stayed empty until the next login and then again.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local class,level,spec="DRUID",retail and 80 or 24,retail and 104 or nil
local F,G=49,50
local function names(f) local out={} for _,m in ipairs(f.list) do out[#out+1]=m.name end return table.concat(out," ") end
local function count(f,name) local n=0 for _,m in ipairs(f.list) do if m.name==name then n=n+1 end end return n end
local function clone(list) local out={} for i,m in ipairs(list) do out[i]={name=m.name,icon=m.icon,body=m.body} end return out end
local function rotation(f,slot) local a=f.bar[slot] return a and a.kind=="macro" and a.name:match("^NRFRot%d+$") and a.name or nil end
local function show(f) return names(f).." F="..tostring(f.bar[F] and (f.bar[F].name or f.bar[F].id)).." G="..tostring(f.bar[G] and (f.bar[G].name or f.bar[G].id)) end

-- What a character brings along from BuddyRotation and other addons.
local old={{"BMS1","/castsequence reset=target Keg Smash"},{"BuddyRot1","/click ForeverBuddySequenceBuddyRot1"},
    {"Heal","/cast [@mouseover] Vivify"},{"Heal","/castsequence Soothing Mist, Vivify"},{"heal","/cast Healing Elixir"},{"Jump","/cast Roll"}}
local function start(stock)
    local f,B,K=L.start(client,class,level,nil,spec)
    f.said={} f.env.print=function(line) f.said[#f.said+1]=line end
    f.account[1]={name="Shared",icon=134400,body="/say all"} f.account[2]={name="Heal",icon=134400,body="/say account"}
    for i,m in ipairs(stock or {}) do f.list[i]={name=m[1],icon=134400,body=m[2]} end
    -- Macros of one name change their order with every change, as seen in the two backups of the report.
    local function shuffle(run)
        return function(...)
            local r={run(...)}
            local i=1
            while i<#f.list do
                local n=i
                while f.list[n+1] and f.list[n+1].name:lower()==f.list[i].name:lower() do n=n+1 end
                for k=0,math.floor((n-i+1)/2)-1 do f.list[i+k],f.list[n-k]=f.list[n-k],f.list[i+k] end
                i=n+1
            end
            return unpack(r)
        end
    end
    f.env.CreateMacro,f.env.DeleteMacro=shuffle(f.env.CreateMacro),shuffle(f.env.DeleteMacro)
    local general=clone(f.account)
    function f.general() for i,m in ipairs(general) do assert(f.account[i] and f.account[i].name==m.name and f.account[i].body==m.body,"general macro changed") end assert(#f.account==#general) end
    function f.window(on)
        if on then f.env.MacroFrame:Show() else 
            f.wait() -- Longer open than the keypad waits.
            f.env.MacroFrame:Hide()
            local hide=f.env.MacroFrame.scripts.OnHide if hide then hide(f.env.MacroFrame) end
        end
    end
    return f,B,K,f.N.MacroTools
end
local function delete(f) f.window(true) f.tab=2 f.selected=1 local text=f.N.MacroTools.Reset.Click() f.window(false) f.wait() f.wait() return text end

-- 1. "Automatic" with several macros of one name: F and G get their sequence, once.
do
    local f,B,K,M=start(old)
    assert(K.Automatic(),table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n"))
    assert(rotation(f,F),"F without a sequence: "..show(f)) assert(not M.createDenied)
    local n=#f.list
    for _=1,2 do assert(K.Automatic()) assert(#f.list==n and rotation(f,F),"repeated: "..show(f)) end
    f.general()
end

-- 2. The click deletes every macro of the character, whatever its origin. General macros stay. F and G come back with the window closed.
do
    local f,B,K,M=start(old)
    K.Automatic()
    local bars,before=f.clone(f.bar),clone(f.list)
    local text=delete(f)
    assert(text:find("Deleted: "..#before..".",1,true) and not text:find("Not deleted",1,true) and text:find("F and G",1,true),text)
    for _,m in ipairs(old) do assert(count(f,m[1])==0,m[1].." is still there") end
    assert(rotation(f,F),"F stayed empty: "..show(f)) f.general()
    assert(table.concat(f.said,"\n"):find("F  ·  NRFRot",1,true),table.concat(f.said,"\n"))
    for slot,a in pairs(bars) do
        local now=f.bar[slot]
        assert(now and now.kind==a.kind and (a.kind=="macro" or now.id==a.id),"slot "..slot.." "..tostring(a.name or a.id).." -> "..tostring(now and (now.name or now.id)))
    end
    -- "Undo" brings the player's macros back, each of the doubled names as well. The bars keep their sequence.
    f.window(true) f.selected=1
    text=M.Reset.Undo()
    f.window(false) f.wait()
    assert(text:find("Restored: ",1,true) and not text:find("Still in the backup",1,true),text)
    for _,m in ipairs(old) do
        local found for _,live in ipairs(f.list) do found=found or live.name==m[1] and live.body==m[2] end assert(found,m[1].." did not come back")
    end
    assert(count(f,"Heal")==2 and count(f,"heal")==1 and rotation(f,F) and #f.N.char.macroBackups==0,names(f)) f.general()
end

-- 3. A full list: no room for F and G, said plainly. After the click there is room.
do
    local stock={} for i=1,30 do stock[i]={i%7==0 and "Same" or "Own"..i,"/say "..i} end
    local f,B,K,M=start(stock)
    K.Automatic()
    assert(#f.list==30 and not rotation(f,F) and table.concat(K.report.rows,"\n"):find("No free character macro slot",1,true),table.concat(K.report.rows,"\n"))
    local text=delete(f)
    assert(text:find("Deleted: 30.",1,true),text)
    assert(rotation(f,F) and count(f,"Own1")==0 and count(f,"Same")==0,show(f)) f.general()
end

-- 4. WoW refuses in the middle: only what is really gone counts, the rest is named. The next click starts anew.
do
    local f,B,K,M=start(old)
    K.Automatic()
    local n,run,calls=#f.list,f.env.DeleteMacro,0
    f.env.DeleteMacro=function(...) calls=calls+1 if calls>2 then return end return run(...) end
    f.window(true) f.selected=1
    local text=M.Reset.Click()
    assert(calls==3 and #f.list==n-2 and text:find("Deleted: 2.",1,true) and text:find("Not deleted: ",1,true) and text:find("WoW did not carry out",1,true),text)
    assert(#f.N.char.macroBackups==1 and #f.N.char.macroBackups[1].entries==2,"the backup holds more than what is gone")
    for _,m in ipairs(f.list) do assert(text:find(m.name,1,true),m.name.." is not named") end
    f.env.DeleteMacro=run f.selected=1
    text=M.Reset.Click()
    assert(#f.list==0 and text:find("Deleted: "..(n-2),1,true),text)
    f.window(false) f.wait() f.wait() assert(rotation(f,F),show(f)) f.general()
end

-- 5. Nothing at all deleted: no backup, no claim. In combat the reason is combat, and never "WoW".
do
    local f,B,K,M=start(old)
    f.env.DeleteMacro=function() end
    f.window(true) f.selected=1
    local text=M.Reset.Click()
    assert(text:find("Deleted: 0.",1,true) and #f.list==#old and #(f.N.char.macroBackups or {})==0,text)
    f.combat=true text=M.Reset.Click() assert(text=="Nothing deleted. Not possible in combat.",text)
    f.combat=false f.window(false)
    assert(M.Reset.Label("bindings"):find("bindings",1,true) and M.Reset.Label("bindings"):find("NoRushFlow cannot check",1,true))
end

-- 6. A macro that could not be created once: said, and the next "Automatic" tries again.
do
    local f,B,K,M=start(old)
    local run=f.env.CreateMacro
    f.env.CreateMacro=function() end
    assert(not K.Automatic() and not rotation(f,F) and #f.list==#old)
    f.env.CreateMacro=run
    assert(K.Automatic() and rotation(f,F),show(f)) f.general()
end

-- 7. Bars the keypad does not take care of: the click deletes, nothing is created unasked.
do
    local f,B,K,M=start(old)
    local text=delete(f)
    assert(#f.list==0 and not K.Active() and not text:find("F and G",1,true) and not next(f.bar),text)
    f.tell("PLAYER_LEVEL_UP",f.level) f.wait() assert(#f.list==0)
end

-- 8. The state the monk was left in: sequences from earlier tries lie in the list, on no key. An old lock on the empty F changes nothing.
for _,lock in ipairs({false,true}) do
    local stock=clone({}) for i,m in ipairs(old) do stock[i]=m end
    for _,n in ipairs({"NRFRot3","NRFRot7"}) do stock[#stock+1]={n,"/click NRFSequence"..n} end
    local f,B,K=start(stock)
    if lock then B.state.protected[F]=true end
    assert(K.Automatic() and rotation(f,F),tostring(lock).." "..show(f))
    for _,m in ipairs(old) do assert(count(f,m[1])>0,m[1].." was deleted by Automatic") end
    f.general()
end
-- 9. A macro of the player on F, locked or noted as changed by hand: deleted with the others, F gets its sequence. The same with a
-- locked item, or a slot emptied by hand, somewhere else. Those stay as they are.
for _,mark in ipairs({true,"changed","lock",false}) do for _,other in ipairs({"none","item","empty"}) do
    local who=tostring(mark).." "..other
    local f,B,K=start(old) assert(K.Automatic())
    local free,bars=nil,f.clone(f.bar)
    for i,m in ipairs(f.list) do if m.name=="BMS1" then f.bar[F]={kind="macro",name="BMS1",id=120+i} end end
    B.state.managed[F]=nil
    if mark=="lock" then B.state.slots[F]="lock" elseif mark then B.state.protected[F]=mark end
    if other~="none" then
        for slot=1,12 do local a=f.bar[slot] if not free and a and a.kind=="spell" then free=slot end end
        B.state.managed[free],B.state.protected[free]=nil,other=="item" and true or "changed"
        if other=="item" then f.items[7]=1 f.bar[free]={kind="item",id=7} else f.bar[free]=nil end
    end
    local text=delete(f)
    assert(text:find("F and G",1,true) and rotation(f,F),who.." F stayed empty: "..show(f))
    for slot,a in pairs(bars) do
        local now=f.bar[slot]
        if slot==free then assert(other=="item" and now and now.id==7 or other=="empty" and not now,who.." slot "..slot)
        else assert(now and now.kind==a.kind,who.." slot "..slot.." "..tostring(a.name or a.id).." is empty") end
    end
    f.general()
end end
print("delete all macros: "..client.." pass")
