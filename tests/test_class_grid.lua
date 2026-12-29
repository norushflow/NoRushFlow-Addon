-- Zentrale #52 and #77: the 3 x 12 grid of the reviewed key matrix in both clients, only after an explicit "Automatic".
local client=ONLY and ONLY({"Retail","Forever"})[1] or "Forever"
local F=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=F.X
local copy,show,spell=X.copy,X.show,X.spell
local cells={}
for _,r in ipairs({{0,8,12},{60,8,12},{48,3,10}}) do for i=r[2],r[3] do cells[#cells+1]=r[1]+i end end
local function equal(a,b) return show(a)==show(b) end
local function report(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
local function run(K) assert(K.Automatic(),report(K)) end
local function start(p,level,saved,talents)
    local f,B,K=F.start(client,p.class,level,saved,p.spec)
    if not saved then
        f.spells={}
        for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" and (talents~=false or s.source~="T") then
            f.spells[#f.spells+1]=spell(s.id,s.name,s.rank>0 and s.rank or nil)
        end end
        if #f.spells==0 then f.learn(6603,"Auto Attack") end -- No character has an empty spellbook; that one is refused now (Astra review B6).
    end
    return f,B,K
end
local function profile(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local function wide(f,n) for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=n end end
local function where(f,ids)
    for slot,a in pairs(f.bar) do if a.kind=="spell" and ids[a.id] then return slot end end
end

-- Every tree: a learned spell of the matrix lies on its slot or already on a core key. No plain spell twice, a second
-- click writes nothing, a relog writes nothing, one undo empties everything.
local cases,filled=0,0
for _,p in ipairs(QUICK and {} or X.profiles) do if p.client==client then
    for _,case in ipairs(client=="Retail" and {{1},{12},{45},{80},{90,false},{90}} or {{1},{14},{30},{60,false},{60}}) do
        local who=p.class.." "..p.spec.." "..case[1]..tostring(case[2])
        local f,B,K=start(p,case[1],nil,case[2])
        local usable=not (#f.spells==1 and f.spells[1].spellID==6603)
        if usable then run(K) assert(B.state.keypad.grid==true,who)
        else assert(not K.Automatic() and K.report.why=="noTarget" and f.writes==0 and not (B.state.keypad and B.state.keypad.grid),who.." refused") end -- Astra review B6.
        local data,known=B.gridSpells[p.class],{}
        for _,s in ipairs(f.spells) do known[s.spellID]=true end
        for i,ids in ipairs(data[p.spec]) do
            local top,ranks
            for _,id in ipairs(ids) do
                ranks=data.ranks[id] or {id}
                for r=#ranks,1,-1 do if not top and known[ranks[r]] then top=ranks[r] end end
                if top then break end
            end
            if top and not (top==6770 or ids[1]==6770) then
                local slot,all=cells[i],{}
                for _,r in ipairs(ranks) do all[r]=true end
                local a=f.bar[slot]
                if a and a.kind=="spell" and a.id==top then filled=filled+1
                else
                    local other=where(f,all)
                    local core=other and (other<=7 or other>=61 and other<=67)
                    local macro=false
                    -- Two numbers with one name, like Metamorphosis: the other one is on a core key.
                    if client=="Retail" then for n=1,67 do
                        if (n<=7 or n>=61) and f.bar[n] and B.SpellName(f.bar[n].id)==B.SpellName(top) then core=true end
                    end end
                    for _,m in ipairs(f.list) do for _,s in ipairs(f.spells) do
                        if s.spellID==top and m.body:find("] "..s.name,1,true) then macro=true end
                    end end
                    assert(core or macro,who.." slot "..slot.." misses "..top.."\n"..show(copy(f.bar)))
                end
            end
        end
        local seen={}
        for slot,a in pairs(f.bar) do if a.kind=="spell" and (slot<=12 or slot>=25 and slot<=36 or slot>=49 and slot<=72) then
            assert(not seen[a.id],who.." twice "..a.id) seen[a.id]=slot
        end end
        local before,writes,ids=copy(f.bar),f.writes,{}
        for slot,a in pairs(f.bar) do ids[slot]=a.name or a.id end
        if usable then run(K) end assert(f.writes==writes and equal(before,copy(f.bar)),who.." again")
        f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait()
        if client=="Retail" and f.writes~=writes then
            -- F changes to the released template after the login (open decision, zentrale #74). A spell F no longer has gets
            -- an empty slot then, once. Nothing that lies on a bar moves.
            for slot,id in pairs(ids) do assert((f.bar[slot].name or f.bar[slot].id)==id,who.." login moved "..slot) end
            assert(f.writes==writes+1,who.." login")
            writes=f.writes
            run(K) f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait()
        end
        assert(f.writes==writes,who.." login")
        assert(not K.CanUndo() and not next(f.bar) or K.Undo() and next(f.bar)==nil and not (B.state.keypad and B.state.keypad.grid),who.." undo\n"..show(copy(f.bar)))
        cases=cases+1
    end
end end

if client=="Retail" then return dofile("tests/retail/grid_retail.lua")(start,profile,run,report,equal,copy,show,spell,wide,cases,filled) end
-- From test.36: buffs on the click row, extra spells on 8 to 12, food and water on bar 3. Update and login change
-- nothing. The click sorts it into the grid. The player's own things stay, one undo brings the old bars back.
for _,who in ipairs({{"MAGE",3},{"PALADIN",2},{"PRIEST",1},{"WARLOCK",1},{"DRUID",2},{"ROGUE",1},{"SHAMAN",2},{"WARRIOR",1},{"HUNTER",1}}) do
    local name=who[1]
    local f,B,K=start(profile(who[1],who[2]),60)
    f.spells[#f.spells+1]=spell(5504,"Conjure Water",1)
    f.items[5350]=3
    f.list={{name="Mine",icon=1,body="/say mine"}}
    f.bar[12]={kind="macro",id=121,name="Mine"}
    f.bar[70]={kind="item",id=9} f.items[9]=1
    local empty=copy(f.bar)
    wide(f,7)
    K.Plan("full")
    run(K)
    assert(not B.state.keypad.grid,name.." grid without twelve slots")
    assert(report(K):find("twelve slots",1,true),report(K))
    if name=="MAGE" then -- test.36 and 37 kept the conjured water on the bar.
        f.bar[27]={kind="item",id=5350}
        B.state.keypad.supply.drink={slot=27,key="Bar 4",kind="item",id=5350}
    end
    local old,writes=copy(f.bar),f.writes
    wide(f,12)
    f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.tell("EDIT_MODE_LAYOUTS_UPDATED") f.wait()
    assert(f.writes==writes and equal(old,copy(f.bar)),name.." moved without a click")
    -- Preview writes nothing either.
    f.menu()
    assert(K.Preview() and f.writes==writes)
    run(K)
    assert(B.state.keypad.grid==true and not equal(old,copy(f.bar)),name)
    assert(not (f.bar[12] and f.bar[12].name=="Mine") and not (f.bar[70] and f.bar[70].kind=="item") and f.list[1].name=="Mine",name.." own things")
    for slot,owned in pairs(B.state.managed) do assert(not owned.buffLink,name.." click row "..slot) end
    if name=="MAGE" then
        for s=1,72 do assert(not (f.bar[s] and f.bar[s].id==5350) or s==27,s.." water\n"..show(copy(f.bar))) end
        assert(f.bar[27].id==5350,"bar 4 is left alone")
        for s=25,36 do assert(s==27 or not f.bar[s],"bar 4 "..s) end -- Nothing of the add-on goes there (Astra review B1).
        local nine=f.bar[11] -- Forever: Arcane Intellect is for one friend and lies there as its macro (zentrale #80).
        local body for _,m in ipairs(f.list) do if nine.kind=="macro" and m.name==nine.name then body=m.body end end
        assert(body and body:find("%[@mouseover,help,nodead%]%[@target,help,nodead%]%[@player%]"),show(copy(f.bar)))
    end
    local done=f.writes
    run(K) assert(f.writes==done,name.." again")
    -- Relog with the saved state.
    local g,C,A=start(profile(who[1],who[2]),60,f)
    g.tell("PLAYER_ENTERING_WORLD") g.wait()
    done=g.writes
    run(A) assert(g.writes==done,name.." after a relog\n"..show(copy(f.bar)).."\n--\n"..show(copy(g.bar)))
    if name=="MAGE" then empty[27]=nil g.bar[27]=nil end
    assert(A.Undo() and A.CanUndo() and A.Undo() and equal(copy(g.bar),empty),name.." undo\n"..show(copy(g.bar)))
end

-- X and Shift-X: the grid has the mount at the end of bar 3, bar 4 stays as it is, also with X bound there (Astra review B1).
do
    local f,B,K=start(profile("WARRIOR",1),40)
    local function key(k,bar,n) if f.commands[k] then f.keys[f.commands[k]]=nil end f.commands[k]=bar..n f.keys[bar..n]=k end
    f.env.C_MountJournal={GetMountIDs=function() return {6} end,
        GetMountInfoByID=function(id) if id==6 then return "Horse",458,1,false,true,1,false,false,nil,false,true,6 end end,
        Pickup=function() f.cursor={kind="summonmount",id=268435455} end}
    key("X","MULTIACTIONBAR3BUTTON",12)
    wide(f,10) run(K) wide(f,12)
    assert(not f.bar[36] and not f.bar[59],show(copy(f.bar)))
    key("X","MULTIACTIONBAR2BUTTON",11)
    f.tell("PLAYER_ENTERING_WORLD") f.wait()
    f.menu() run(K)
    assert(f.bar[59] and f.bar[59].kind=="summonmount" and not f.bar[36],show(copy(f.bar)))
    local writes=f.writes
    run(K) assert(f.writes==writes)
    assert(K.Undo() and K.Undo() and next(f.bar)==nil,show(copy(f.bar)))
end

-- A higher rank follows on its own slot. What the player replaces or removes stays that way.
local f,B,K=start(profile("MAGE",3),20)
run(K)
local slot for _,s in ipairs(cells) do if f.bar[s] and f.bar[s].id==10 then slot=s end end
assert(slot==51,show(copy(f.bar)))
f.rest() f.learn(6141,"Blizzard",2)
f.tell("LEARNED_SPELL_IN_SKILL_LINE",6141) f.wait()
assert(f.bar[51].id==6141,show(copy(f.bar)))
f.bar[51]={kind="item",id=7} f.items[7]=1
f.bar[52]=nil
f.tell("SPELLS_CHANGED") f.wait()
assert(f.bar[51].id==7 and not f.bar[52])
f.menu() run(K)
assert(f.bar[51].kind~="item" and f.bar[52] and report(K):find("Item 7",1,true),report(K))
-- Combat blocks.
f.combat=true
local writes=f.writes
assert(not K.Automatic() and f.writes==writes)
print("grid: Forever "..cases.." cases, "..filled.." matrix slots filled, migration of nine classes, undo OK")
