-- zentrale #25: a new Forever paladin got nothing at all. The earlier model started from the trainer list, which has no
-- seals, so nobody noticed that the template did not know Seal of Righteousness 20154, the rank every paladin starts with.
-- Here every class starts with what the client itself hands out (SkillLineAbility, AcquireMethod 2, 1.60.1.71619).
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local start,X=L.start,L.X
local copy,show,spell=X.copy,X.show,X.spell
local client=X.clients[1]

local forever={
    WARRIOR={{78,"Heroic Strike"},{2457,"Battle Stance"}},
    PALADIN={{20154,"Seal of Righteousness"},{635,"Holy Light"}},
    HUNTER={{2973,"Raptor Strike"},{75,"Auto Shot"}},
    ROGUE={{1752,"Sinister Strike"},{2098,"Eviscerate"}},
    PRIEST={{585,"Smite"},{2050,"Lesser Heal"}},
    SHAMAN={{403,"Lightning Bolt"},{331,"Healing Wave"}},
    MAGE={{133,"Fireball"},{168,"Frost Armor"}},
    WARLOCK={{686,"Shadow Bolt"},{687,"Demon Skin"}},
    DRUID={{5176,"Wrath"},{5185,"Healing Touch"}},
}
-- Specialization of a new Retail character before it has chosen one, and its first level.
local retail={WARRIOR={1446,1},PALADIN={1451,1},HUNTER={1448,1},ROGUE={1453,1},PRIEST={1452,1},DEATHKNIGHT={1455,8},
    SHAMAN={1444,1},MAGE={1449,1},WARLOCK={1454,1},MONK={1450,1},DRUID={1447,1},DEMONHUNTER={1456,8},EVOKER={1465,10}}

if client=="Retail" then
    for class,own in pairs(retail) do
        for _,p in ipairs(X.profiles) do if p.client==client and p.class==class then
            local row={}
            for k,v in pairs(p) do row[k]=v end
            row.spec,row.role=own[1],"DAMAGER"
            X.profiles[#X.profiles+1]=row
            break
        end end
    end
end

local function fresh(class,spells,saved)
    local own=client=="Retail" and retail[class]
    local f,B,K=start(client,class,own and own[2] or 1,saved,own and own[1])
    if spells then
        f.spells={}
        for _,s in ipairs(spells) do f.spells[#f.spells+1]=spell(s[1],s[2],client=="Forever" and (s[3] or 1) or nil) end
    end
    return f,B,K
end
-- Bars emptied by the setup, every character macro deleted.
local function cleanup(f,K)
    local C=f.N.Bars.Clear
    assert(C.Take(assert(C.Look(true))))
    assert(not next(f.bar),"cleanup\n"..show(copy(f.bar)))
    f.list={}
    f.event("UPDATE_MACROS")
    K.Cleared()
end
local function body(f,name) for _,m in ipairs(f.list) do if m.name==name then return m.body end end end
local function text(K) return table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n") end
-- Everything on the bars and in the macros is learned.
local function honest(f,label)
    local names,ids={},{}
    for _,s in ipairs(f.spells) do names[s.name],ids[s.spellID]=true,true end
    for slot,a in pairs(f.bar) do
        local flight=slot>=121 and slot<=132 -- The skyriding bar has its own test, this model knows no skyriding spells.
        if a.kind=="spell" and not flight then assert(ids[a.id],label.." not learned in "..slot..": "..tostring(a.id)) end
    end
    for _,record in ipairs(f.N.ReadDPSSequences()) do
        for _,step in ipairs(record.steps) do assert(names[step.name],label.." step "..tostring(step.name)) end
    end
end
local function placed(f,s)
    for _,a in pairs(f.bar) do
        if a.kind=="spell" and a.id==s.spellID then return true end
        if a.kind=="macro" and (body(f,a.name) or ""):find(s.name,1,true) then return true end
    end
    for _,record in ipairs(f.N.ReadDPSSequences()) do
        for _,step in ipairs(record.steps) do if step.name==s.name then return true end end
    end
end

local failed=0
local function check(name,fn)
    local ok,err=xpcall(fn,debug.traceback)
    if not ok then failed=failed+1 print("FEHLT "..client.." "..name..": "..err:gsub("\n[^\n]*xpcall.*$","")) end
end
local classes={}
for class in pairs(client=="Forever" and forever or retail) do classes[#classes+1]=class end
table.sort(classes)

for _,class in ipairs(classes) do
    check(class,function()
        local f,B,K=fresh(class,client=="Forever" and forever[class])
        -- What WoW puts on the bar of a new character.
        for i,s in ipairs(f.spells) do f.bar[i]={kind="spell",id=s.spellID} end
        cleanup(f,K)
        local ok,report=K.Automatic()
        assert(ok and report.placed>0,text(K))
        assert(f.bar[49] and f.bar[49].kind=="macro" and f.bar[49].name:match("^NRFRot"),"F\n"..text(K).."\n"..show(copy(f.bar)))
        assert(text(K):find("key starts the sequence",1,true),text(K))
        honest(f,class)
        -- Stances and Auto Shot belong to no key of the layout.
        for _,s in ipairs(f.spells) do
            if client=="Forever" and s.spellID~=2457 and s.spellID~=75 then assert(placed(f,s) or text(K):find(s.name,1,true),s.name.." is nowhere and not named\n"..show(copy(f.bar))) end
        end
        local writes=f.writes
        assert(K.Automatic() and f.writes==writes,"again")
        -- Preview and confirmation come to the same result.
        local g,_,P=fresh(class,client=="Forever" and forever[class])
        assert(P.Preview() and #P.shown.expect>0 and P.Confirm(),text(P))
        assert(show(copy(g.bar))==show(copy(f.bar)),show(copy(g.bar)))
    end)
end

if client=="Forever" then
    -- The rotation window of a new character has its sequence after the login, without the keypad.
    check("login",function()
        for _,class in ipairs(classes) do
            local f=fresh(class,forever[class])
            f.wait() f.event("SPELLS_CHANGED") f.wait()
            assert(#f.N.ReadDPSSequences()>0,class.." has no sequence after the login")
        end
    end)
    -- The live character knew nothing the layout could use besides the seal: exactly this left everything empty.
    check("seal only",function()
        local f,B,K=fresh("PALADIN",{{20154,"Seal of Righteousness"}})
        cleanup(f,K)
        assert(K.Automatic() and f.bar[49],text(K))
        assert(f.N.ReadDPSSequences()[1].steps[1].name=="Seal of Righteousness")
    end)
    -- Every rank keeps its place in the sequence.
    check("ranks",function()
        local function step(class,known,name)
            local f=fresh(class,known)
            local want=f.N.RotationDrafts().damage
            for _,s in ipairs(want and want.steps or {}) do if s.name==name then return true end end
        end
        for rank,id in ipairs({20154,20287,20288,20289,20290,20291,20292,20293}) do
            assert(step("PALADIN",{{id,"Seal of Righteousness",rank},{20271,"Judgement"}},"Seal of Righteousness"),id)
        end
        assert(step("PALADIN",{{21084,"Seal of Righteousness"},{20271,"Judgement"}},"Seal of Righteousness"))
        local f=fresh("PALADIN") f=f.N.Bars
        for id,list in pairs({[20375]={20915,20918,20919,20920},[1311649]={1311656,20163,20419,20421,20422,20423},
            [2944]={19276,19277,19278,19279,19280}}) do
            assert(table.concat(f.Tartarus.ranks[id],",")==table.concat(list,","),id)
        end
    end)
end

-- Nothing usable: the keypad says so and names what it recognized.
check("reason",function()
    for _,case in ipairs({{{{999001,"Unknown Strike"}},"Unknown Strike 999001"},{{},"no active spells"}}) do
        local f,B,K=fresh(client=="Forever" and "PALADIN" or "MAGE",case[1])
        cleanup(f,K)
        K.Automatic()
        assert(not next(f.bar) and K.report.placed==0)
        assert(text(K):find("No rotation possible",1,true) and text(K):find(case[2],1,true),text(K))
        B.Open()
        K.Automatic()
        assert(K.Refresh(B.window)=="Nothing placed",tostring(K.Refresh(B.window)))
        local said={}
        f.env.print=function(line) said[#said+1]=line end
        K.Diagnose()
        assert(table.concat(said,"\n"):find(case[2],1,true),table.concat(said,"\n"))
    end
end)
assert(failed==0,failed.." failed")
print("start characters: "..client.." "..#classes.." classes pass")
