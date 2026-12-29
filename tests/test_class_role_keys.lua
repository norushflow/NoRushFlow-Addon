-- Zentrale #80: same role, same key in every class. The roles stand here on their own, not taken from the matrix, and are checked on the
-- bars after "Automatic". Second part: a spell with more than one key across the specializations has to be in docs/keypad-ausnahmen.tsv.
-- luajit tests/run.lua Retail tests/test_class_role_keys.lua ausnahmen   prints the rows of that list.
local client=ONLY({"Retail","Forever"})[1]
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=L.X
local names={"F8 (CC / Wurzel)","F10 (CC / Slow)","8 (Defensive I)","9 (Gruppenbuff)","0 (Kampfrez / Gruppenhilfe)","Umschalt-F8 (Kontrolle II)","Umschalt-F10 (Kontrolle III)",
    "Umschalt-8 (Defensive II)","Umschalt-9 (Gruppen-CD)","Umschalt-0 (Gruppenhilfe II)","4 (Flex I)","Umschalt-4 (Flex II)","Strg-Q (Rez)","Strg-X (Selten II)",
    "Strg-E (Selten III)","Strg-2 (Selten IV)","Strg-3 (Selten V)","Strg-4 (Selten VI)"}
local core={["1"]="1 (Kern I)",["2"]="2 (Kern II)",["3"]="3 (Selbsthilfe)",["6"]="6 (Unterbrechen)",["7"]="7 (Spurt / Spott)",Q="Q (Offensiv I)",E="E (Offensiv II)",
    ["SHIFT-1"]="Umschalt-1 (Ergänzung I)",["SHIFT-2"]="Umschalt-2 (Ergänzung II)",["SHIFT-3"]="Umschalt-3 (Heilung / Schutz)",["SHIFT-6"]="Umschalt-6 (Stun / Kontrolle)",
    ["SHIFT-7"]="Umschalt-7 (Mobilität II)",["SHIFT-Q"]="Umschalt-Q (Zusatz-CD I)",["SHIFT-E"]="Umschalt-E (Zusatz-CD II)"}
local rank={} for i,n in ipairs(names) do rank[n]=100+i end for i,k in ipairs({"1","2","3","6","7","Q","E","SHIFT-1","SHIFT-2","SHIFT-3","SHIFT-6","SHIFT-7","SHIFT-Q","SHIFT-E"}) do rank[core[k]]=i end
local N={Bars={}} assert(loadfile(client.."/Modules/ActionBars/GridSpells.lua"))(nil,{Register=function(_,_,f) f(nil,N) end})
local grid=N.Bars.gridSpells
local title={} for _,p in ipairs(X.profiles) do if p.client==client then for _,s in ipairs(p.spells) do title[s.id]=s.name end end end
for id,name in pairs({[18960]="Teleport: Moonglade",[1462]="Beast Lore"}) do title[id]=title[id] or name end

-- Exceptions --------------------------------------------------------------------------------------------------------
local rows={}
local classes={} for c in pairs(grid) do classes[#classes+1]=c end table.sort(classes)
for _,c in ipairs(classes) do
    local where={}
    for spec,e in pairs(grid[c]) do if type(spec)=="number" then
        local function add(key,ids) for _,id in ipairs(ids or {}) do where[id]=where[id] or {} where[id][key]=where[id][key] or {} table.insert(where[id][key],spec) end end
        for i,n in ipairs(names) do add(n,e[i]) end for k,n in pairs(core) do add(n,e.core[k]) end
    end end
    local ids={} for id,keys in pairs(where) do if next(keys,next(keys)) then ids[#ids+1]=id end end table.sort(ids)
    for _,id in ipairs(ids) do
        local keys,text={},{} for key,specs in pairs(where[id]) do table.sort(specs) keys[#keys+1]=key end
        table.sort(keys,function(a,b) return rank[a]<rank[b] end)
        for _,key in ipairs(keys) do text[#text+1]=key..": "..table.concat(where[id][key],",") end
        rows[#rows+1]=table.concat({client,c,id,title[id] or "?",table.concat(text,"; ")},"\t")
    end
end
if arg and arg[1]=="ausnahmen" then for _,r in ipairs(rows) do print(r) end return end
-- Compared without the words behind the keys and without the order.
local function plain(row)
    local c,class,id,_,text=row:match("^(%S+)\t(%S+)\t(%d+)\t([^\t]*)\t(.*)$") local t={}
    for key,specs in text:gmatch("(%S+) %b(): ([%d,]+)") do local s={} for n in specs:gmatch("%d+") do s[#s+1]=n end table.sort(s) t[#t+1]=key..":"..table.concat(s,",") end
    table.sort(t) return c.." "..class.." "..id.." "..table.concat(t," ")
end
local listed,n={},0
for line in io.lines("docs/keypad-ausnahmen.tsv") do if line:sub(1,#client+1)==client.."\t" then listed[plain(line)]=true n=n+1 end end
for _,r in ipairs(rows) do assert(listed[plain(r)],"not in docs/keypad-ausnahmen.tsv: "..r) end
assert(n==#rows,n.." exceptions listed, "..#rows.." in the matrix")

-- Roles -------------------------------------------------------------------------------------------------------------
if client~="Retail" then print("ok",client) return end
local slot={["9"]=11,["0"]=12,["Umschalt-9"]=71,["Umschalt-0"]=72,["Strg-Q"]=53,["Strg-X"]=54,["Strg-4"]=58}
local roles={
    {"group buff","9",{1126,6673,1459,364342,462854,21562}},
    {"group cooldown","Umschalt-9",{97462,51052,196718,98008,115310,388615,740,31821,64843,15286,363534,62618}},
    {"battle resurrection","0",{20484,61999,391054,20707}},
    {"resurrection","Strg-Q",{50769,7328,2008,2006,115178,361227}},
    {"group resurrection","Strg-X",{212040,212056,212048,212036,212051,361178}},
    {"bloodlust","Strg-4",{2825,32182,80353,390386,466904}},
}
local seen={}
for _,p in ipairs(X.profiles) do if p.client==client and not p.starter and grid[p.class] and grid[p.class][p.spec] then
    local who=p.class.."/"..p.spec
    local f,B,K=L.start(client,p.class,80,nil,p.spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.spells={} local known={}
    for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=80 then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) known[s.id]=true end end
    assert(K.Automatic(),who)
    -- A buff for one friend is there as its macro (zentrale #80). It counts as the spell it casts.
    local bar={}
    for s,a in pairs(f.bar) do bar[s]=a
        if a.kind=="macro" then for _,m in ipairs(f.list) do local spell=m.name==a.name and m.body:match("^#showtooltip\n/cast %[@mouseover,help,nodead%].*%] ([^\n]+)$")
            for id in pairs(spell and known or {}) do if B.SpellName(id)==spell then bar[s]={kind="spell",id=id} end end end end
    end
    for _,role in ipairs(roles) do local what,key,ids=unpack(role)
        for _,id in ipairs(ids) do if known[id] then
            local at={} for s,a in pairs(bar) do if a.kind=="spell" and a.id==id and s<=72 then at[#at+1]=s end end
            -- Two spells of one role: only the first one is on the key.
            local holds=bar[slot[key]] local same=false for _,other in ipairs(ids) do same=same or holds and holds.id==other end
            assert(#at==1 and at[1]==slot[key] or #at==0 and same,who.." "..what.." "..id.." belongs on "..key..", is on "..table.concat(at,","))
            seen[id]=true
        end end
    end
    -- The other way round: these three keys never hold anything of another role.
    local function only(key,allowed) local a=bar[slot[key]] if not a then return end local ok=false for _,id in ipairs(allowed) do ok=ok or a.id==id end
        assert(ok,who.." "..key.." holds "..tostring(a.id)) end
    only("9",{1126,6673,1459,364342,462854,21562,465,272651}) -- Devotion Aura; the hunter's pet waits for its own measurement.
    only("0",{20484,61999,391054,20707, -- Battle resurrection. Without one the key helps one friend or the group:
        3411,34477,57934,73325,116841,370665,8143,414664,278326}) -- Intervene, Misdirection, Tricks, Leap of Faith, Tiger's Lust, Rescue, Tremor Totem, Mass Invisibility, Consume Magic.
    only("Umschalt-9",{97462,51052,196718,98008,115310,388615,740,31821,64843,15286,363534,62618,374227, -- Group cooldowns. Allowed besides:
        111771,114018,106898,1022,204018,53480,257284}) -- Demonic Gateway, Shroud, Stampeding Roar, Blessings of Protection and Spellwarding, Roar of Sacrifice, Hunter's Mark (Marksmanship).
end end
for _,role in ipairs(roles) do local any=false for _,id in ipairs(role[3]) do any=any or seen[id] end assert(any,"no profile knows "..role[1]) end
for _,id in ipairs({80353,390386,20707,391054,50769,212040,196718,51052}) do assert(seen[id],id.." in no profile") end
print("ok",client)
