-- Decision table of zentrale #10: every one of the 232 rows against the data and the finished macro text, then
-- replacing on main keys, extras, full and unreadable slots, records of earlier versions, undo and cleanup.
local setup, spell = assert(loadfile("tests/test_class_macros.lua"))("fixture")
local clients = ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local fallback = {MO="[@target,harm,nodead]", FH="[@target,help,nodead]", TOT="[@target,help,dead]",
    BF="[@target,help,nodead][@player]"}
-- Spieltest 22.12.: buffs that allow the player end on the player. The table keeps its original kind FH.
-- 26.12. (zentrale #77): in Retail every friendly spell does, except those that cannot or need not hit the player.
local buffs = {Retail=setmetatable({[3411]=false,[6940]=false,[409311]=false},{__index=function() return true end}),
    Forever={[1044]=true,[10060]=true,[29166]=true,[1126]=true,[1243]=true,[1459]=true,[19740]=true}}

local rows, count = {}, {}
for line in io.lines("tests/data/klassenmakros.tsv") do
    local client,id,class,name,action,pattern=line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
    if client~="Client" then
        local number,kind=id:match("^%u%-(%d+)%-(%u+)$")
        if kind=="FH" and buffs[client][tonumber(number)] then kind="BF" end
        rows[#rows+1]={client=client,id=tonumber(number),kind=kind,class=class,name=name,action=action,pattern=pattern}
        count[client..action]=(count[client..action] or 0)+1
        count[action]=(count[action] or 0)+1
        if action=="Ersetzen" and fallback[kind] then count.target=(count.target or 0)+1 end
    end
end
assert(#rows==232 and count.Ersetzen==147 and count["Nur Extra"]==13 and count["Kein Einbau"]==72)
assert(count.RetailErsetzen==100 and count["RetailNur Extra"]==12 and count["RetailKein Einbau"]==41)
assert(count.ForeverErsetzen==47 and count["ForeverNur Extra"]==1 and count["ForeverKein Einbau"]==31)
assert(count.target==81)

local function start(client, class, spec, spells)
    local f,B=setup(client)
    f.class,f.spec=class,spec
    f.spells=spells
    f.enable()
    return f,B
end

local function specOf(f, class, id)
    local only=({[185245]=581,[191427]=577})[id]
    if only and class=="DEMONHUNTER" then return only end
    local list={}
    for spec in pairs(f.N.RotationPresets[f.client][class]) do if type(spec)=="number" then list[#list+1]=spec end end
    table.sort(list)
    return list[1] or 1
end

local function find(B, id, kind)
    for i,v in ipairs(B.ClassVariants()) do if v.id==id and v.kind==kind then return i,v end end
end

local function option(B, id, kind)
    local i=find(B,id,kind)
    return i and B.ClassProposal(i)
end

local function table232(client)
    local f,B=setup(client)
    f.client=client
    local seen,offered,targets=0,0,0
    local total,added={replace=0,extra=0,none=0},0
    for _,list in pairs(B.classVariants) do
        local prefixes={}
        for _,v in ipairs(list) do
            -- zentrale #80: single buffs added for the grid are no rows of the table. They follow one rule, see test_forever_buff_macros and test_retail_buff_macros.
            if v.asked then assert(v.use=="replace" and not v.auto and (v.kind=="BF" or client=="Retail" and v.kind=="FH" and v.grid==true)) added=added+1
            else total[v.use]=total[v.use]+1 end
            assert(v.prefix:match("^NRF%a+$") and #v.prefix<=11 and not v.prefix:find("^NRFRot") and not v.prefix:find("^NRFHeal")
                and not v.prefix:find("^NRFTap"),v.prefix)
            for _,other in ipairs(prefixes) do
                assert(v.prefix:sub(1,#other)~=other and other:sub(1,#v.prefix)~=v.prefix,v.prefix.." / "..other)
            end
            prefixes[#prefixes+1]=v.prefix
        end
    end
    f.enable()
    f.extra("SHIFT-1")
    for _,row in ipairs(rows) do if row.client==client then
        seen=seen+1
        if row.action=="Kein Einbau" then
            for class,list in pairs(B.classVariants) do for _,v in ipairs(list) do
                assert(v.id~=row.id or v.kind~=row.kind or v.use=="none",client.." "..class.." "..row.id..row.kind)
            end end
        else
            f.class,f.spec=row.class,specOf(f,row.class,row.id)
            -- Short, long and multi-byte names: the text always comes from the client's spell name.
            for _,name in ipairs({row.name,"Тотем "..("ж"):rep(50),("魔"):rep(40)}) do
                f.spells={spell(row.id,name,client=="Forever" and 1 or nil)}
                local i,v=find(B,row.id,row.kind)
                assert(v and v.use==(row.action=="Ersetzen" and "replace" or "extra"),row.id..row.kind)
                local o=B.ClassChoices()[i]
                local add=v.use=="replace" and fallback[row.kind] or ""
                assert(o and o.body=="#showtooltip\n/cast "..row.pattern:gsub(" <S>$",add).." "..name,row.id..row.kind)
                assert(#o.body<=255 and o.rank==row.id)
                local proposal=B.ClassProposal(i)
                assert(proposal.reason=="classRank" or proposal.entry and proposal.entry.body==o.body,tostring(proposal.reason))
            end
            f.spells={spell(row.id,("ж"):rep(120),client=="Forever" and 1 or nil)}
            assert(not next(B.ClassChoices()))
            offered=offered+1
            if row.action=="Ersetzen" and fallback[row.kind] then targets=targets+1 end
            -- Another ID with the same name is not this spell.
            f.spells={spell(999999,row.name,1)}
            assert(not next(B.ClassChoices()))
        end
    end end
    local retail=client=="Retail"
    assert(seen==(retail and 153 or 79) and offered==(retail and 112 or 48) and targets==(retail and 49 or 32))
    assert(total.replace==(retail and 100 or 47) and total.extra==(retail and 12 or 1) and total.none==(retail and 2 or 1) and added==(retail and 15 or 10))
    f.check(0,0)
end

-- Normal spells first, then the macros in their place.
local function placed(client, key)
    local retail=client=="Retail"
    local f,B
    if retail then f,B=start(client,"PRIEST",256,{spell(17,"Shield"),spell(2061,"Flash"),spell(62618,"Barrier"),spell(33206,"Suppression")})
    else f,B=start(client,"PRIEST",1,{spell(2061,"Flash",1),spell(139,"Renew",1),spell(10060,"Infusion",1),spell(17,"Shield",1)}) end
    for _,k in ipairs({"3","SHIFT-3","Q","E","SHIFT-Q"}) do B.Tartarus.Calibrate(k) end
    f.extra("SHIFT-1")
    assert(B.Preview() and #B.preview.changes>=2 and B.Confirm())
    return f,B
end

local function same(a,b) return a and b and a.kind==b.kind and a.id==b.id end

local function replacing(client)
    local f,B=placed(client)
    local before={}
    for slot,a in pairs(f.bar) do assert(a.kind=="spell") before[slot]={kind=a.kind,id=a.id} end
    local writes=f.writes
    local batch=B.ClassBatch()
    local n=#batch.list
    assert(n>=2 and batch.need==n and batch.free==30 and not batch.reason and f.writes==writes and #f.list==0)
    for _,o in ipairs(batch.list) do
        assert(o.use=="replace" and before[o.slot] and o.before.id==before[o.slot].id and not o.click and o.key~="F" and o.key~="G")
    end
    -- One macro: exactly one slot changes, undo restores the spell and keeps the macro.
    local one=batch.list[1]
    assert(B.ConfirmClass(one) and f.bar[one.slot].kind=="macro" and #f.list==1)
    for slot,a in pairs(before) do assert(slot==one.slot or same(f.bar[slot],a)) end
    assert(B.VerifyClass(B.state.managed[one.slot],one.slot) and #B.Preview().changes==0)
    local records=B.state.classMacros
    assert(records[one.base..":"..one.kind].slot==one.slot and not records[one.base])
    assert(B.Undo() and same(f.bar[one.slot],before[one.slot]) and #f.list==1 and not records[one.base..":"..one.kind].slot)
    -- The macro is found again, not created twice.
    batch=B.ClassBatch()
    assert(batch.need==n-1 and #batch.list==n and batch.list[1].id)
    local ok,done=B.ConfirmClassBatch(batch)
    assert(ok and done==n and #f.list==n)
    for _,o in ipairs(batch.list) do assert(f.bar[o.slot].kind=="macro" and B.VerifyClass(B.state.managed[o.slot],o.slot)) end
    assert(#B.ClassBatch().list==0 and not B.ConfirmClassBatch(batch))
    -- The planner neither moves the macros nor offers the same spells again.
    writes=f.writes
    local plan=B.Preview()
    for _,issue in ipairs(plan.issues) do for _,o in ipairs(batch.list) do assert(issue.key~=o.key,"reported as occupied") end end
    assert(#plan.changes==0 and B.Confirm() and f.writes==writes)
    -- Same after a reload with the saved data.
    local g,C=setup(client,f)
    assert(#C.Preview().changes==0)
    for _,o in ipairs(batch.list) do assert(not C.state.protected[o.slot] and C.VerifyClass(C.state.managed[o.slot],o.slot)) end
    assert(C.Undo())
    for slot,a in pairs(before) do assert(same(g.bar[slot],a),slot) end
    assert(#g.list==n and #C.Preview().changes==0)
    f.check(0,n)
end

local function refusals(client)
    -- Not enough macro slots: reported before the first write.
    local f,B=placed(client)
    local n=#B.ClassBatch().list
    for i=1,31-n do f.list[i]={name="Own"..i,icon=134400,body="/say "..i} end
    local batch=B.ClassBatch()
    assert(batch.reason=="classFull" and batch.free==n-1 and batch.need==n and B.ClassNotice("classFull"))
    local writes=f.writes
    assert(not B.ConfirmClassBatch(batch) and f.writes==writes)
    f.check(0,0)
    -- An unreadable macro list, a changed slot, a protected slot and combat stop it as well.
    for reason,change in pairs({
        library=function(f) f.env.C_Macro.GetSelectedMacroIcon=nil end,
        foreign=function(f,o) f.bar[o.slot]={kind="item",id=45} end,
        other=function(f,o) f.bar[o.slot]={kind="spell",id=777} end,
        unreadable=function(f,o) local read=f.env.GetActionInfo
            f.env.GetActionInfo=function(s) if s==o.slot then error("secret") end return read(s) end end,
        protected=function(f,o) f.B.Tartarus.Calibrate(o.key,true) end,
        combat=function(f) f.combat=true end,
        cursor=function(f) f.cursor="item" end,
        binding=function(f,o) f.effective[o.key]="OTHER" end,
        unlearned=function(f) f.spells={} end,
    }) do
        local g,C=placed(client)
        local shown=C.ClassBatch()
        local o=shown.list[1]
        change(g,o)
        local old,count=g.bar[o.slot],g.writes
        assert(not C.ConfirmClass(o),reason)
        local ok,done=C.ConfirmClassBatch(shown)
        assert(not ok and done==0 and g.writes==count and g.bar[o.slot]==old and #g.list==0,reason)
    end
    -- A spell the player put there is never replaced, even if it is the right one.
    local g,C=placed(client)
    local o=C.ClassBatch().list[1]
    C.state.managed[o.slot]=nil
    for _,other in ipairs(C.ClassBatch().list) do assert(other.slot~=o.slot) end
    -- Macro edited by the player: no undo, no reuse.
    g,C=placed(client)
    o=C.ClassBatch().list[1]
    assert(C.ConfirmClass(o))
    g.list[1].body=g.list[1].body.."\n/say mine"
    g.event("UPDATE_MACROS")
    assert(C.state.protected[o.slot] and not C.Undo() and g.bar[o.slot].kind=="macro")
    -- A failed placement in the middle: the finished part stays undoable.
    g,C=placed(client)
    local old={}
    for slot,a in pairs(g.bar) do old[slot]={kind=a.kind,id=a.id} end
    local shown=C.ClassBatch()
    g.afterPlace=function() g.afterPlace=nil g.rejectPlace=true end
    local ok,done=C.ConfirmClassBatch(shown)
    assert(not ok and done==1 and g.bar[shown.list[1].slot].kind=="macro" and same(g.bar[shown.list[2].slot],old[shown.list[2].slot]))
end

local function extras(client)
    local retail=client=="Retail"
    local id,kind=17,"FH"
    local f,B
    if retail then
        id,kind=115078,"P"
        f,B=start(client,"MONK",268,{spell(id,"Paralysis")})
        B.Tartarus.Calibrate("SHIFT-6")
    else
        f,B=start(client,"PRIEST",1,{spell(id,"Shield",1)})
        B.Tartarus.Calibrate("SHIFT-3")
    end
    assert(B.Preview() and B.Confirm())
    local main=next(f.bar)
    assert(main and f.bar[main].id==id)
    -- No free extra: the spell stays, nothing is replaced.
    local o=option(B,id,kind)
    assert(o.reason=="classSpace" and not o.entry)
    f.extra("SHIFT-1")
    o=option(B,id,kind)
    assert(o.entry and not o.before and B.ConfirmClass(o) and f.bar[main].id==id and f.bar[f.slot("SHIFT-1")].kind=="macro")
    assert(#B.Preview().changes==0 and B.Confirm() and f.bar[main].kind=="spell")
    if retail then
        -- Three macros of one spell, three records. The old key belongs to the unchanged text.
        f.extra("SHIFT-2")
        assert(B.ConfirmClass(option(B,id,"MO")))
        local swap=option(B,id,"Z")
        assert(swap.slot==main and B.ConfirmClass(swap) and f.bar[main].kind=="macro" and #f.list==3)
        local r=B.state.classMacros
        assert(r[id] and r[id..":P"] and r[id..":Z"] and r[id].entry.name=="NRFPara1")
        for slot,a in pairs(B.state.managed) do if a.kind=="macro" then assert(B.VerifyClass(a,slot)) end end
        assert(#B.Preview().changes==0 and B.Undo() and f.bar[main].id==id)
    end
end

local function earlier(client)
    local retail=client=="Retail"
    local id,name,class,kind=475,"Remove Curse","MAGE",retail and "BF" or "FH"
    local f,B=start(client,class,retail and 62 or 1,{spell(id,name,not retail and 1 or nil)})
    f.extra("SHIFT-1")
    f.extra("SHIFT-2")
    assert(B.Preview() and B.Confirm())
    -- State as the version before wrote it: bare ID, no kind, no target fallback.
    local slot=f.slot("SHIFT-1")
    local text="#showtooltip\n/cast [@mouseover,help,nodead] "..name
    f.list={{name="NRFCurse1",icon=134400,body=text}}
    f.bar[slot]={kind="macro",id=121,name="NRFCurse1"}
    local owner=assert(f.M.Library()).owner
    B.state.classMacros={[id]={entry={name="NRFCurse1",icon=134400,body=text},owner=owner,slot=slot}}
    B.state.managed[slot]={kind="macro",id=121,name="NRFCurse1",category="extra",classSpell=id,key="SHIFT-1"}
    B.Layout().undo={{slot=slot,key="SHIFT-1",applied=true,before=B.state.managed[slot],after={kind="empty",key="SHIFT-1",extra=true}}}
    local g,C=setup(client,f)
    g.event("PLAYER_ENTERING_WORLD")
    g.event("UPDATE_MACROS")
    assert(C.VerifyClass(C.state.managed[slot],slot) and not C.state.protected[slot] and #C.Preview().changes==0)
    if not retail then
        -- The automatic does not put a second macro next to the old one.
        assert(C.Confirm() and C.SetAutomatic(true) and C.SetClassAutomatic(true))
        g.flush()
        assert(#g.list==1 and g.writes==0)
        C.SetAutomatic(false)
    end
    local o=option(C,id,kind)
    assert(o.slot==g.slot("SHIFT-2") and o.entry.name=="NRFCurse2" and C.ConfirmClass(o))
    assert(#g.list==2 and g.list[1].body==text and C.state.classMacros[id].slot==slot and C.state.classMacros[id..":"..kind])
    assert(C.VerifyClass(C.state.managed[slot],slot) and C.Undo() and g.bar[slot] and not g.bar[o.slot])
    -- Undo of the old step still works from the saved data.
    g,C=setup(client,f)
    assert(C.Undo() and not g.bar[slot] and #g.list==1 and not C.state.classMacros[id].slot)
end

local function retired(client)
    local retail=client=="Retail"
    local id,name,prefix=retail and 370 or 1766,retail and "Purge" or "Kick",retail and "NRFPurge1" or "NRFKick1"
    local f,B=start(client,retail and "SHAMAN" or "ROGUE",retail and 262 or 1,{spell(id,name,not retail and 1 or nil)})
    f.extra("SHIFT-1")
    assert(B.Preview() and B.Confirm() and not next(B.ClassChoices()))
    local slot=f.slot("SHIFT-1")
    local entry={name=prefix,icon=134400,body="#showtooltip\n/cast [@mouseover,harm,nodead] "..name}
    f.list={entry}
    f.bar[slot]={kind="macro",id=121,name=prefix}
    B.state.classMacros={[id]={entry={name=entry.name,icon=entry.icon,body=entry.body},owner=f.M.Library().owner,slot=slot}}
    B.state.managed[slot]={kind="macro",id=121,name=prefix,category="extra",classSpell=id,key="SHIFT-1"}
    f.event("UPDATE_MACROS")
    assert(not B.state.protected[slot] and B.VerifyClass(B.state.managed[slot],slot) and #B.Preview().changes==0)
end

-- Healing Wave takes the slot of Healing Surge. Only the active spell counts.
local function overrides()
    local f,B=start("Retail","SHAMAN",264,{{spellID=77472,actionID=8004,itemType=1,name="Healing Wave"}})
    f.env.C_Spell.GetOverrideSpell=function(id) return id==8004 and 77472 or id end
    B.Tartarus.Calibrate("3")
    assert(B.Preview() and B.Confirm())
    local slot=f.slot("3")
    assert(f.bar[slot].kind=="spell" and not option(B,8004,"H"))
    local o=option(B,77472,"H")
    assert(o.slot==slot and o.body:find("[@player] Healing Wave",1,true) and B.ConfirmClass(o) and f.bar[slot].kind=="macro")
    assert(#B.Preview().changes==0 and B.Undo() and f.bar[slot].kind=="spell")
    f.env.C_Spell.GetOverrideSpell=function(id) return id==8004 and 77472 or 440012 end
    assert(not option(B,77472,"H"))
    -- Same name, other ID: the variant that follows the enemy is not the ground spell.
    for id,twin in pairs({[190356]={"MAGE",64,1248829},[2120]={"MAGE",63,1254851},[5740]={"WARLOCK",267,1214467},[115450]={"MONK",270,218164}}) do
        local kind=id==115450 and "BF" or "B"
        f,B=start("Retail",twin[1],twin[2],{spell(id,"Same")})
        assert(option(B,id,kind))
        f.spells={spell(twin[3],"Same")}
        assert(not option(B,id,kind))
        f.spells={spell(id,"Same"),spell(twin[3],"Same")}
        assert(not option(B,id,kind))
    end
end

-- Ground spells: the key uses the cursor, a click slot opens the game's targeting circle.
local function clicks(client)
    local f,B
    if client=="Retail" then f,B=start(client,"MAGE",63,{spell(153561,"Meteor")})
    else f,B=start(client,"MAGE",1,{spell(10,"Blizzard",1)}) end
    f.extra("SHIFT-1")
    local i,v=find(B,client=="Retail" and 153561 or 10,"B")
    local resolve,links=B.Tartarus.Resolve,B.Layout().links
    assert(v.kind=="B" and B.ClassProposal(i).body:find("[@cursor]",1,true))
    local slots=B.ClassSlots
    B.ClassSlots=function() return {{slot=70,key="click3"}} end
    assert(not B.ClassProposal(i).body:find("@",1,true) and resolve and links)
    B.ClassSlots=slots
end

local function cleanup(client)
    local f,B=placed(client)
    local batch=B.ClassBatch()
    assert(B.ConfirmClassBatch(batch))
    if client=="Forever" then
        -- The orphan search never offers a class macro for deletion, on the bar or not.
        f.env.MacroFrame:Show()
        for _=1,2 do
            local plan=f.M.Preview("clean")
            assert(#plan.rows==#batch.list and #plan.targets==0)
            for _,row in ipairs(plan.rows) do assert(row.reason~="orphan") end
            assert(B.Undo() or _==2)
        end
    else
        -- MacroPreview refuses every macro that is still named in the records, whatever the key looks like.
        local file=assert(io.open("Retail/Modules/ActionBars/MacroPreview.lua"))
        local source=file:read("*a")
        file:close()
        assert(source:find("state and state.classMacros}",1,true))
        local first=assert(source:find("local function matchesRef",1,true))
        local last=assert(source:find("\nend\n",first,true))
        local matches=assert((loadstring or load)("local B=... "..source:sub(first,last+4).." return matchesRef"))(B)
        for _,o in ipairs(batch.list) do
            local entry=B.state.classMacros[o.base..":"..o.kind].entry
            assert(matches(B.state.classMacros,entry.name:lower(),{}))
        end
        assert(not matches(B.state.classMacros,"other",{}))
    end
    -- Without macro list permission nothing is guessed.
    assert(B.ClassHeld(B.ClassVariants()[batch.list[1].index]))
end

local function window(client)
    local f,B=placed(client)
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local function click(b) assert(b and b:IsShown() and b.scripts.OnClick) b.scripts.OnClick(b) end
    click(B.window.classMacros)
    local p=B.window.suggestions
    local batch=B.ClassBatch()
    local writes=f.writes
    click(p.batch)
    assert(#f.list==0 and f.writes==writes and p.status.label:find("30",1,true))
    for _,o in ipairs(batch.list) do assert(p.body.label:find(o.spell,1,true)) end
    click(p.create)
    assert(#f.list==#batch.list and p.status.label:find(B.ClassNotice("classBatchDone"),1,true))
    assert(B.Undo())
    click(p.choices[batch.list[1].index])
    assert(p.status.label:find(B.ClassNotice("classSwap"),1,true) and p.body.label==batch.list[1].body)
    click(p.create)
    assert(f.bar[batch.list[1].slot].kind=="macro")
end

for _,client in ipairs(clients) do
    table232(client)
    replacing(client)
    refusals(client)
    extras(client)
    earlier(client)
    retired(client)
    clicks(client)
    cleanup(client)
    window(client)
    if client=="Retail" then overrides() end
    print("class decisions: "..client.." pass")
end
