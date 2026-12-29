-- Key audit of all classes (zentrale #52), the gate before a build. For every specialization, with and without talents
-- and at several levels, every learned active spell of tests/data/tartarus-abilities.tsv must have an answer:
-- a slot (keypad or next to it), a step of F or G, or a line in the list the player sees. The rest are fillers of core.
-- luajit tests/run.lua Retail tests/test_tartarus_utility.lua matrix  prints the slot matrix instead.
if not ONLY then print("keypad utility: run through tests/run.lua, once per client") return end
local F=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=F.X
local client=ONLY({"Retail","Forever"})[1]
local matrix=arg[1]=="matrix"
local cap=client=="Retail" and 90 or 60

-- The client lists a replaced spell once: the replacement, with the base spell as its action.
local function book(f,p,level,talents)
    local known,gone={},{}
    for _,s in ipairs(p.spells) do
        if s.level<=level and s.source~="?" and (talents or s.source~="T") then known[#known+1]=s end
    end
    for _,s in ipairs(known) do for id in s.bases:gmatch("%d+") do gone[tonumber(id)]=s.id end end
    f.spells={}
    local list={}
    for _,s in ipairs(known) do if not gone[s.id] then
        local entry=X.spell(s.id,s.name,s.rank>0 and s.rank or nil)
        for id in s.bases:gmatch("%d+") do entry.actionID=entry.actionID or tonumber(id) end
        f.spells[#f.spells+1]=entry
        list[#list+1]=s
    end end
    return list
end

local function world(p,level,talents,keys)
    local f,B,K=F.start(client,p.class,level,nil,p.spec)
    local list=book(f,p,level,talents)
    local bound=keys or {}
    f.env.GetBindingKey=function(command) return bound[command] or f.keys[command] end
    return f,B,K,list
end

local function used(f)
    local at,twice={},nil
    for slot,a in pairs(f.bar) do if slot<=12 or slot>=25 and slot<=72 then
        local names={}
        if a.kind=="spell" then
            for _,s in ipairs(f.spells) do if s.spellID==a.id or s.actionID==a.id then names[1]=s.name end end
        elseif a.kind=="macro" and not a.name:find("^NRFRot") then
            for _,m in ipairs(f.list) do if m.name==a.name then
                local line=m.body:match("/cast ([^\n]+)") or ""
                names[1]=line:gsub("%b[]",""):match("^%s*(.-)%s*$")
            end end
        end
        for _,name in ipairs(names) do
            -- An extra macro is an addition to the normal spell by design, two plain copies are not.
            if at[name] and a.kind=="spell" and f.bar[at[name]].kind=="spell" then twice=name end
            at[name]=slot
        end
    elseif slot>=73 and slot<=108 and a.kind=="spell" then
        for _,s in ipairs(f.spells) do if s.spellID==a.id or s.actionID==a.id then at[s.name]=at[s.name] or slot end end
    end end
    return at,twice
end

local function steps(f)
    local names={}
    for _,record in ipairs(f.N.ReadDPSSequences() or {}) do
        for _,step in ipairs(record.steps or {}) do
            if step.name then names[step.name]=true end
            for name in tostring(step.macro or ""):gmatch("[^\n;%]]+") do names[name:gsub("^/%a+%s*",""):match("^%s*(.-)%s*$")]=true end
        end
    end
    return names
end

-- The six extra keys of the Retail layout: next to the Shift row and next to the main row (zentrale #52).
local shift=client=="Retail" and (function() local f=F.start(client,"MAGE",cap) return f.slot("SHIFT-1")-1 end)()
local function extra()
    if client~="Retail" then return end
    local row=shift==60 and "MULTIACTIONBAR1BUTTON" or "MULTIACTIONBAR2BUTTON"
    return {[row.."8"]="CTRL-2",[row.."9"]="CTRL-3",[row.."10"]="CTRL-4",ACTIONBUTTON8="CTRL-Q",ACTIONBUTTON9="CTRL-X",
        ACTIONBUTTON10="CTRL-E",MULTIACTIONBAR3BUTTON10="F2",MULTIACTIONBAR3BUTTON12="X",MULTIACTIONBAR3BUTTON11="SHIFT-X"}
end
local extraSlots=client=="Retail" and {[shift+8]="CTRL-2",[shift+9]="CTRL-3",[shift+10]="CTRL-4",[8]="CTRL-Q",[9]="CTRL-X",[10]="CTRL-E",[34]="F2"} or {}
local seen={cases=0,spells=0,slots=0,sequence=0,listed=0,filler=0}
local caption={click="Buffs"}
for _,p in ipairs(X.profiles) do if p.client==client then
    for _,case in ipairs(matrix and {{cap,true}} or client=="Retail" and {{10,false},{30,true},{cap,false},{cap,true},{cap,true,true}} or {{10,false},{30,true},{cap,false},{cap,true}}) do
        local level,talents=case[1],case[2]
        local where=table.concat({client,p.class,p.spec,level,talents and "talents" or "base"},"/")
        local f,B,K,list=world(p,level,talents,(matrix or case[3]) and extra() or nil)
        if #f.spells==0 then f.learn(6603,"Auto Attack") end -- An empty spellbook is refused now (Astra review B6).
        local ok=K.Automatic()
        local bare=not ok and #f.spells==1 and K.report and K.report.why=="noTarget" -- Astra review B6: refused, and the one spell is named.
        if bare then assert(f.writes==0 and not next(f.bar) and table.concat(K.report.rows,"\n"):find(f.spells[1].name,1,true),where.." refused") end
        assert(ok or bare,where.."\n"..table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n"))
        if ok then
            local at,twice=used(f)
            assert(not twice,where.." twice: "..tostring(twice))
            local cast,rows,done=steps(f),table.concat(K.report.rows,"\n"),{}
            for _,s in ipairs(list) do if not done[s.name] then
                done[s.name]=true
                local answer=at[s.name] and "slots" or cast[s.name] and "sequence" or rows:find(s.name,1,true) and "listed"
                    or (s.category=="core" or s.category=="click") and "filler"
                -- Taunts outside the tank role are a decision of 20.12.2026, forms have their own page or stance bar.
                if not answer and (s.category=="taunt" or s.category=="kick") then answer="filler" end
                assert(answer,where.." has no place and no hint: "..s.name.." "..s.id.." "..s.category)
                seen.spells=seen.spells+1
                if answer then seen[answer]=seen[answer]+1 end
                if matrix then
                    local slot=at[s.name]
                    local key
                    for k,b in pairs(f.buttons) do if b.action==slot then key=k end end
                    key=key or extraSlots[slot]
                    if slot and not key then
                        local bar=slot>=73 and slot<=108 and "Formseite" or slot<=12 and "Leiste 1" or slot<=36 and "Leiste 4" or slot<=60 and "Leiste 3" or "Leiste 2"
                        key=bar.." Platz "..((slot-1)%12+1)
                    end
                    print(table.concat({p.class,p.spec,s.category,s.source,s.level,s.id,s.name,
                        key or ({sequence="F/G",listed="Konflikt, kein freier Platz",filler="Alternative, nicht belegt"})[answer] or "?"},"\t"))
                end
            end end
            -- Using it again changes nothing.
            local before,writes=X.show(X.copy(f.bar)),f.writes
            assert(K.Automatic() and f.writes==writes and X.show(X.copy(f.bar))==before,where.." again")
            seen.cases=seen.cases+1
        end
    end
end end
if matrix then return end

local function profile(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and (not spec or p.spec==spec) then return p end end end
local function at(f,name) return (used(f))[name] end

-- The mage of the report, all three specializations.
for _,spec in ipairs(client=="Retail" and {62,63,64} or {1,2,3}) do
    local f,_,K=world(profile("MAGE",spec),cap,true)
    assert(K.Automatic())
    assert(not f.bar[f.slot("SHIFT-7")],"Shift-7 has no role spell of the mage") -- zentrale #77
    for _,name in ipairs(client=="Retail" and {"Frost Nova","Greater Invisibility","Time Warp","Dragon's Breath","Ice Nova"} or {"Frost Nova","Cone of Cold"}) do
        assert(at(f,name),spec.." "..name.."\n"..X.show(X.copy(f.bar)))
    end
    if client=="Retail" then
        -- Without the talents: the plain Invisibility and Cone of Cold on their own.
        f,_,K=world(profile("MAGE",spec),cap,false)
        f.spells[#f.spells+1]=X.spell(66,"Invisibility")
        assert(K.Automatic())
        for _,name in ipairs({"Frost Nova","Invisibility","Time Warp","Cone of Cold"}) do assert(at(f,name),spec.." base "..name) end
    end
end

-- Before the setup of the twelve slots (zentrale #77, #80) the extra keys keep their order.
local function short(f)
    do for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do
        f.env[name].numButtonsShowable=10 end end
end
-- Slots with a key of the player come first, everything the player has stays, and undo takes all of it back.
local class,spec="MAGE",client=="Retail" and 64 or 3
local f,B,K=world(profile(class,spec),cap,true,{MULTIACTIONBAR3BUTTON10="F2",MULTIACTIONBAR1BUTTON9="CTRL-3"})
f.bar[30]={kind="item",id=9}
f.list={{name="Mine",icon=1,body="#showtooltip\n/cast [@focus] "..(client=="Retail" and "Dragon's Breath" or "Cone of Cold")}}
f.bar[31]={kind="macro",id=121,name="Mine"}
local before=X.show(X.copy(f.bar))
short(f)
assert(K.Automatic())
assert(client=="Forever" or f.bar[69],"a slot with a key stays empty\n"..X.show(X.copy(f.bar)))
-- Bar 4 belongs to the player, also with a key on it (Astra review B1).
for slot=25,36 do assert(slot==30 or slot==31 or not f.bar[slot],"bar 4 "..slot) end
assert(f.bar[30].id==9 and f.bar[31].name=="Mine")
for slot,a in pairs(f.bar) do assert(a.kind~="spell" or a.id~=(client=="Retail" and 31661 or 120),"a copy of the own macro on "..slot) end
-- The extra keys fill in order of importance, bar 4 last, the seven core slots of each row stay what they were.
if client=="Retail" then
    local a,_,KA=world(profile("MAGE",64),cap,true)
    short(a) assert(KA.Automatic())
    local b,_,KB=world(profile("MAGE",64),cap,true,extra())
    short(b) assert(KB.Automatic())
    for _,offset in ipairs({0,shift}) do
        for i=1,7 do assert(X.show(a.bar[offset+i] or {})==X.show(b.bar[offset+i] or {}),"core slot "..offset+i.." moved") end
        for i=8,10 do assert(b.bar[offset+i] and b.bar[offset+i].kind=="spell","extra key without a spell "..offset+i) end
    end
    local first=(KB.report and KB.report.rows) and at(b,"Time Warp")
    assert(first and extraSlots[first],"Time Warp has no extra key")
end
-- Taken away by hand: it stays away until the next explicit use. Forever: a slot of the key matrix (zentrale #52).
local by=69
local gone=f.bar[by].id
f.bar[by]=nil
f.tell("SPELLS_CHANGED") f.wait()
assert(not f.bar[by],"came back by itself")
assert(K.Automatic() and f.bar[by] and gone)
-- Nothing is written in combat.
local writes=f.writes
f.combat=true
f.learn(99991,"Unknown")
f.tell("SPELLS_CHANGED") f.wait()
assert(f.writes==writes)
f.combat=false
f.menu()
while K.CanUndo() do assert(K.Undo()) end
assert(X.show(X.copy(f.bar))==before,"undo\n"..X.show(X.copy(f.bar)))

-- A spell learned later gets its slot by itself, the others keep theirs.
f,B,K=world(profile(class,spec),cap,true)
local late,id=client=="Retail" and "Time Warp" or "Slow Fall",client=="Retail" and 80353 or 130
for i=#f.spells,1,-1 do if f.spells[i].spellID==id then table.remove(f.spells,i) end end
assert(K.Automatic())
local old=X.copy(f.bar)
f.rest()
f.learn(id,late)
f.tell("SPELLS_CHANGED") f.wait()
assert(at(f,late),"learned later")
for slot,v in pairs(old) do assert(X.copy(f.bar)[slot]==v,"moved "..slot) end
print("keypad utility "..client..": "..seen.cases.." cases, "..seen.spells.." spells, "..seen.slots.." on slots, "
    ..seen.sequence.." in F or G, "..seen.listed.." listed without a slot, "..seen.filler.." alternatives")
