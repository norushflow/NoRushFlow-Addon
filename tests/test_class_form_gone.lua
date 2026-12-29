-- Zentrale #80: a talent is gone. The normal page of a druid lost its spell, the cat and the bear page kept it until the next "Automatic".
if not ONLY({"Retail"})[1] then return end
local L=assert(loadfile("tests/test_class_live.lua"))("fixture")
local X=L.X
for _,c in ipairs({{102,102359},{103,102793},{103,61336},{104,102359},{105,102793}}) do
    local spec,id=unpack(c) local who=spec.."/"..id
    local p for _,x in ipairs(X.profiles) do if x.client=="Retail" and x.class=="DRUID" and x.spec==spec then p=x end end
    local f,B,K=L.start("Retail","DRUID",80,nil,spec)
    local function book(without) f.spells={} for _,s in ipairs(p.spells) do
        if s.level<=80 and s.source~="?" and (s.source~="T" or s.id==id and not without) then f.spells[#f.spells+1]=X.spell(s.id,s.name) end end end
    local function where() local t={} for s,a in pairs(f.bar) do if a.kind=="spell" and a.id==id then t[#t+1]=s end end table.sort(t) return table.concat(t,",") end
    local function news() f.tell("SPELLS_CHANGED") f.tell("PLAYER_TALENT_UPDATE") f.wait() f.wait() end
    book() assert(K.Automatic()) f.rest()
    local first=where() assert(select(2,first:gsub(",",""))==2,who.." on three pages: "..first)
    f.spells={} news() assert(where()==first,who.." an empty spellbook takes nothing")
    book(true) news() assert(where()=="",who.." left on "..where())
    book() news() assert(where()==first,who.." back on all pages: "..where())
    -- The player's own copy on the cat page stays.
    local cat for s in first:gmatch("%d+") do s=tonumber(s) if s>=73 and s<=84 then cat=s end end
    f.bar[cat]={kind="item",id=7} news() book(true) news()
    assert(f.bar[cat] and f.bar[cat].id==7 and where()=="",who.." own item on the cat page")
end
print("ok")
