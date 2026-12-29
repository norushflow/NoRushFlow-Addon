-- Play test 89/90 (29.12.2026), the Retail side of tests/forever/test_forever_other_character.lua: the saved sequences belong to the account.
-- A new character without a default of its own got the untouched one of a higher character on F or G and knew none of its spells.
-- F and G never hold a sequence without a single learned spell. It comes by itself with the first one, edited sequences stay as they are.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local function teach(f,p,level) f.level=level f.spells={} for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" then f.spells[#f.spells+1]=X.spell(s.id,s.name) end end end
local function start(p,level,account)
    local f,_,K=L.start("Retail",p.class,level,nil,p.spec) f.env.print=function() end
    if account then f.N.db.rotationStore=f.clone(account) end
    f.env.EditMacro=function(i,_,_,body) f.list[i-f.base].body=body return i end
    teach(f,p,level) return f,K
end
local function fill(f,K) local r K.RunSetup(function(x) r=x end) f.wait() return r end
local function row(f,slot)
    local a=f.bar[slot] if not a or a.kind~="macro" then return end
    for _,r in ipairs(f.N.ReadDPSSequences() or {}) do if r.key==a.name then return r end end
end
local function knows(f,r) for _,s in ipairs(r.steps) do if s.assistant then return true end for _,v in ipairs(f.spells) do if v.name==s.name then return true end end end end
local function names(r) local t={} for _,s in ipairs(r and r.steps or {}) do t[#t+1]=s.name end return table.concat(t,", ") end
local function plain(v) if type(v)~="table" then return tostring(v) end local t={} for k,x in pairs(v) do t[#t+1]=tostring(k).."="..plain(x) end table.sort(t) return "{"..table.concat(t,",").."}" end
local rows,left,later,kept=0,0,0,0
for _,p in ipairs(X.profiles) do if p.client=="Retail" then
    local who=p.class.." "..p.spec
    local main,MK=start(p,80) assert(fill(main,MK)=="filled",who)
    local account=main.clone(main.N.db.rotationStore)
    -- Death Knights start at level 8: there is no empty spellbook to fill from.
    for _,level in ipairs(p.class=="DEATHKNIGHT" and {10,20} or {1,10,20}) do
        local f,K=start(p,level,account) local own,OK=start(p,level)
        local a,b=fill(f,K),fill(own,OK) assert(a==b,who.." "..level..": "..tostring(a).." "..tostring(b))
        for _,slot in ipairs({49,50}) do
            local r=row(f,slot)
            if r then rows=rows+1 assert(knows(f,r),who.." level "..level.." slot "..slot..": nothing learned of "..names(r)) end
            if row(own,slot) then assert(names(r)==names(row(own,slot)),who.." level "..level.." slot "..slot..": "..names(r).." wants "..names(row(own,slot))) end
            if not r and row(main,slot) then left=left+1 end
        end
        for spec,list in pairs(account[p.class].specs) do assert(#f.N.db.rotationStore[p.class].specs[spec]>=#list,who..": a saved sequence is gone") end
        if level==10 and not row(f,50) and row(main,50) then
            -- Everything learned: G follows without a click, as on an account of its own.
            teach(f,p,80) f.tell("SPELLS_CHANGED") f.wait() teach(own,p,80) own.tell("SPELLS_CHANGED") own.wait()
            local got,want=row(f,50),row(own,50)
            assert((got~=nil)==(want~=nil) and names(got)==names(want),who.." G later: "..names(got).." wants "..names(want))
            if got then later=later+1 end
        end
    end
    -- An edited sequence is the player's choice.
    local mine=main.clone(account) local edited
    for _,list in pairs(mine[p.class].specs) do for _,r in ipairs(list) do r.presetCustom=true edited=r end end
    if edited then local before=plain(edited) local f,K=start(p,10,mine) fill(f,K)
        for _,list in pairs(f.N.db.rotationStore[p.class].specs) do for _,r in ipairs(list) do if r.key==edited.key then assert(plain(r)==before,who..": edited sequence changed") kept=kept+1 end end end
    end
end end
assert(rows>0 and kept>0 and left>0 and later>0,rows.." "..left.." "..later.." "..kept)
print("other character ok Retail",rows,left,later,kept)
