-- Zentrale #80, 28.12.2026: "clear bars" of the setup. Every bar, bar 4 only when asked, and one "Undo" for everything, also after
-- "fill bars" was clicked in between.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local class,spec=retail and "PALADIN" or "ROGUE",retail and 70 or 3
local function start()
    local f,B,K=L.start(client,class,retail and 90 or 60,nil,spec)
    for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then
        f.spells={} for _,s in ipairs(p.spells) do if s.source~="?" and s.level<=f.level then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    end end
    f.items[7],f.items[8]=1,0 f.env.print=function() end
    f.list[#f.list+1]={name="Own",icon=1,body="/dance"}
    f.tell("PLAYER_ENTERING_WORLD") f.wait()
    f.bar={}
    return f,B,K,B.Clear
end
local function content(a) return a and a.kind.." "..tostring(a.name or a.id) or "-" end
local function look(f) local t={} for s,a in pairs(f.bar) do if s<121 or s>144 then t[#t+1]=("%03d "):format(s)..content(a) end end table.sort(t) return table.concat(t,"\n") end
local function item() return {kind="item",id=7} end
local own={[1]=item,[3]=function() return {kind="macro",name="Own"} end,[26]=item,[38]=item,[49]=item,[74]=item,[100]=item,[146]=item,[180]=item}
local function lay(f) for s,make in pairs(own) do f.bar[s]=make() end end
local function setup(f,K) local result K.RunSetup(function(r) result=r end) for _=1,6 do f.wait() end return result end

for _,four in ipairs({false,true}) do
    local f,B,K,C=start() lay(f)
    f.bar[125]=item()
    B.state.protected[38],B.state.protected[40]=true,true
    local before,writes,macros=look(f),f.writes,#f.list
    local p=assert(C.Look(four))
    assert(#p.list==(four and 9 or 8) and #p.kept==0 and f.writes==writes and look(f)==before,"the look writes nothing, "..#p.list)
    local ok,count=C.Take(p)
    assert(ok and count==#p.list,"cleared "..tostring(count))
    assert(look(f)==(four and "" or "026 item 7"),"left:\n"..look(f)) assert(f.bar[125],"the skyriding bar is not ours")
    assert(not B.state.protected[38] and not B.state.protected[40] and #f.list==macros,"locks "..tostring(B.state.protected[38])..tostring(B.state.protected[40])..", macros "..#f.list)
    -- Straight back.
    assert(C.CanUndo() and C.Undo() and look(f)==before,"undo:\n"..look(f)) assert(B.state.protected[38] and B.state.protected[40] and not C.CanUndo())
    -- With "fill bars" in between: the first undo takes the filling back, the second one the clearing.
    assert(C.Take(C.Look(four))) assert(setup(f,K)=="filled" and f.bar[1] and f.bar[49].kind=="macro")
    assert(K.CanUndo() and not C.CanUndo() and K.Undo()) assert(look(f)==(four and "" or "026 item 7"),"first undo:\n"..look(f))
    assert(not K.CanUndo() and C.CanUndo() and C.Undo()) assert(look(f)==before,"second undo:\n"..look(f)) assert(B.state.protected[38])
    -- Twice filled, still two steps back, also with the state from the saved file.
    assert(C.Take(C.Look(four))) setup(f,K) setup(f,K) for k,v in pairs(f.clone(B.state)) do B.state[k]=v end
    while K.CanUndo() do assert(K.Undo()) end assert(C.Undo() and look(f)==before,"after two fillings:\n"..look(f))
end

-- What cannot come back stays and is named before: an item that is gone, a kind WoW never hands out.
do
    local f,B,K,C=start() lay(f) f.bar[62],f.bar[63]={kind="item",id=8},{kind="flyout",id=3}
    local p=C.Look(false) assert(#p.kept==2 and p.kept[1].slot==62 and p.kept[2].slot==63 and p.kept[1].why=="fixed")
    assert(C.Take(p) and f.bar[62] and f.bar[63] and not f.bar[1] and f.bar[26])
    -- WoW refuses it only when asked: nothing is taken, it is named, the next click takes the rest.
    f,B,K,C=start() lay(f) f.bar[64]={kind="spell",id=999001}
    local pick=f.env.C_Spell.PickupSpell f.env.C_Spell.PickupSpell=function(id) if id~=999001 then return pick(id) end end
    local before=look(f) p=C.Look(false) assert(#p.kept==0)
    local ok,count,why=C.Take(p) assert(not ok and count==0 and why=="named" and look(f)==before,tostring(why)) assert(#p.kept==1 and p.kept[1].slot==64)
    ok,count=C.Take(p) assert(ok and count==8 and f.bar[64] and not f.bar[1],tostring(count)) assert(C.Undo() and look(f)==before)
    -- Something changes in between: the page looks again, the refused one stays named, and the click works.
    p=C.Look(false) assert(select(3,C.Take(p))=="named") f.bar[5]=item()
    assert(select(3,C.Take(p))=="stale")
    p=C.Look(false,p.refused) assert(#p.kept==1 and p.kept[1].slot==64 and #p.list>0)
    ok,count=C.Take(p) assert(ok and count==#p.list and f.bar[64] and not f.bar[5]) assert(C.Undo())
end
-- The bars changed after the look, or combat began: nothing is taken.
do
    local f,B,K,C=start() lay(f) local p=C.Look(false) f.bar[5]=item()
    local before=look(f) local ok,_,why=C.Take(p) assert(not ok and why=="stale" and look(f)==before)
    p=C.Look(false) f.combat=true ok,_,why=C.Take(p) assert(not ok and why=="combat" and look(f)==before) assert(not C.Look(false))
    -- Changed by hand after the clearing: that stays, the rest comes back.
    f.combat=false assert(C.Take(C.Look(false))) f.bar[38]={kind="macro",name="Own"} C.Undo() assert(content(f.bar[38])=="macro Own" and content(f.bar[1])=="item 7")
end
print("clear all bars ok "..client)
