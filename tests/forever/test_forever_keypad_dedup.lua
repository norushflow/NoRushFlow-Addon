local d=assert(arg[1]).."/Shared/Modules/"
local slots={[50]={kind="spell",id=202}}; local cfg={links={E={bar="ActionButton"},["SHIFT-E"]={bar="MultiBarBottomRightButton"}}}
local T={clickIndex={},skills={MAGE={cd={101,102}}},ranks={[101]={101,202},[1459]={1459,1460}},cleanse={},area={},stealth={},keepOnly={}}
local B={Tartarus=T,state={managed={},protected={[50]=true},enabled=true,profile="tartarus"}}
B.Table=function(v)return type(v)=="table" end; B.Number=function(v)return type(v)=="number" end; B.Text=function(v)return type(v)=="string" end
B.Same=function(a,b)return a and b and a.kind==b.kind and a.id==b.id end; B.Layout=function()return cfg end; B.ValidSlot=function()return true end
B.Read=function(s)return slots[s] or {kind="empty"} end; B.SpellName=function(i)return "spell"..i end
B.Spellbook=function()return function(i,c) if i==168 or i==6117 or i==7302 then return end;return {kind="spell",id=i,name=B.SpellName(i),category=c} end end
local good=true; B.VerifyClass=function()return good end; B.VerifiedMacro=function()return true end
B.StanceSpells=function()return {} end; B.OnStanceBar=function()return false end
T.LinkedClicks=function()end; T.Reserved=function()return false end; T.Role=function()return "other" end
T.Resolve=function(k)local s=({E=6,["SHIFT-E"]=50,F=61,G=62})[k];return s,s and nil or "unconfirmed" end
local N={Bars=B,RotationTemplate=function()return {cycle={},cd={}},"fixture",nil,nil,1 end,RotationStore={Class=function()return "MAGE" end,Spec=function()return 1 end}}
local P={client="Forever",Register=function(_,_,cb)cb(nil,N)end}
assert(loadfile(d.."BarTartarusPlan.lua"))(nil,P)
local function get(p,k)for _,ch in ipairs(p.changes)do if ch.key==k then return ch.after.id end end end
assert(get(T.Plan(false),"E")==102)
slots[50]={kind="macro",id=120};B.state.managed[50]={kind="macro",id=120,classSpell=101}
assert(get(T.Plan(false),"E")==102)
good=false;assert(get(T.Plan(false),"E")==101);good=true
slots[50].id=119;assert(get(T.Plan(false),"E")==101)
slots[50].id=120;B.state.protected[50]=nil;assert(get(T.Plan(false),"E")==102)
T.clickKeys={"click3","click4","click5","click6","click7"};local clicks={}
for i,k in ipairs(T.clickKeys)do T.clickIndex[k]=i+2;clicks[k]={link={slot=80+i}}end
T.ClickRow=function()return clicks end;T.FindClick=function(k)return clicks[k].link end
assert(loadfile(d.."BarTartarusMenu.lua"))(nil,P)
B.state.protected[50]=true; B.state.managed[50]=nil;slots[50]={kind="spell",id=1460}
assert(not get(T.Plan(false),"click7"))
slots[50]={kind="macro",id=120};B.state.managed[50]={kind="macro",id=120,classSpell=1459};assert(not get(T.Plan(false),"click7"))
good=false;assert(get(T.Plan(false),"click7")==1459);good=true
slots[50]=nil;B.state.managed[50]=nil;T.skills.MAGE.cd={1459};local p=T.Plan(false)
assert(get(p,"E")==1459 and not get(p,"click7"));assert(not get(T.Plan(true),"click7"))
print("PASS: class-agnostic macro/assisted buff dedup; verified live, ranks, stale/foreign and explicit preview")
