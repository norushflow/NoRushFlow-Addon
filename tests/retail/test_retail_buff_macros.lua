-- Zentrale #80: in Retail a buff for one friend lies on the grid as a macro: living friend under the mouse, living friendly target,
-- then self. Spells for the whole group (Mark of the Wild and so on) stay plain spells, and every key stays where it was.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local single={PALADIN={53563,156910,200025,204018,1044,1022},HUNTER={53480},PRIEST={1706},SHAMAN={546},MAGE={130},WARLOCK={5697},
    MONK={116841,116849},DRUID={474750,29166,102342},EVOKER={357170,360827,412710,369459}}
local noSelf={[474750]=true,[369459]=true}
local plain={[1126]=true,[1459]=true,[21562]=true,[6673]=true,[462854]=true,[364342]=true,[465]=true,[633]=true}
local buff={} for _,ids in pairs(single) do for _,id in ipairs(ids) do buff[id]=true end end
local seen,spells={},{}
local function text(f,a) for _,m in ipairs(f.list) do if a and m.name==a.name then return m.body end end end
local function show(a) return a and a.kind.." "..tostring(a.name or a.id) or "empty" end
local function begin(x)
    local f,B,K=F.start("Retail",x.class,80,nil,x.spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.spells={} for _,s in ipairs(x.spells) do if s.source~="?" and s.level<=80 then f.spells[#f.spells+1]=X.spell(s.id,s.name) end end
    return f,B,K
end
local function bars(f) local t={} for _,o in ipairs({0,48,60}) do for i=o+1,o+12 do t[i]=show(f.bar[i]) end end return t end
for _,x in ipairs(X.profiles) do if x.client=="Retail" and type(x.spec)=="number" then
    local f,B,K=begin(x)
    -- The same keys without the macros: the grid decides the place, the macro only the target.
    local g,C,L=begin(x) local rule=C.GridMacro C.GridMacro=nil
    assert(K.Automatic()) f.wait() assert(L.Automatic()) g.wait()
    for slot,a in pairs(bars(f)) do
        local where=x.class.." "..x.spec.." slot "..slot..": "
        local old=g.bar[slot]
        if B.state.keypad.supply["grid:"..slot] then
            local id=old and old.kind=="spell" and old.id
            if id and buff[id] then
                assert(f.bar[slot] and f.bar[slot].kind=="macro",where..a.." instead of a macro for "..id)
                assert(text(f,f.bar[slot])=="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead]"..(noSelf[id] and "" or "[@player]").." "..B.SpellName(id),where..tostring(text(f,f.bar[slot])))
                seen[id]=true
            else
                assert(a==show(old),where..show(old).." -> "..a)
                if id and plain[id] then spells[id]=true end
            end
        end
    end
    local first,macros=bars(f),#f.list
    f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait()
    for slot,a in pairs(bars(f)) do assert(a==first[slot],x.class.." "..x.spec.." reload "..slot..": "..first[slot].." -> "..a) end
    f.menu() assert(K.Automatic()) f.wait()
    for slot,a in pairs(bars(f)) do assert(a==first[slot],x.class.." "..x.spec.." second click "..slot..": "..first[slot].." -> "..a) end
    assert(#f.list==macros,x.class.." makes copies of its macros")
    -- An older character has the plain spells. Without a click they stay.
    local before=bars(g) C.GridMacro=rule
    g.rest() g.tell("PLAYER_ENTERING_WORLD") g.tell("SPELLS_CHANGED") g.wait()
    for slot,a in pairs(bars(g)) do assert(a==before[slot],x.class.." older character "..slot) end
    g.menu() assert(L.Automatic()) g.wait()
    for slot,a in pairs(bars(g)) do assert((a:match("^macro")~=nil)==(first[slot]:match("^macro")~=nil),x.class.." older character, click "..slot..": "..a.." / "..first[slot]) end
end end
local n=0
for class,ids in pairs(single) do for _,id in ipairs(ids) do if seen[id] then n=n+1 else print("not on a grid key at level 80",class,id) end end end
assert(n>=12,"macros on the grid: "..n)
for _,id in ipairs({1126,1459,21562,6673}) do assert(spells[id],"group spell "..id.." is no plain spell") end
print("retail buff macros ok",n)
