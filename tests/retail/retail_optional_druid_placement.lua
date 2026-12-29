local p=assert(arg[1]).."/Shared/Modules/"
local function get(n)local f=assert(io.open(p..n));local s=f:read("*a");f:close();return s end
local function equal(a,b)
 if a==b then return true end
 if type(a)~="table"or type(b)~="table"then return false end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local keys={F={command="MULTIACTIONBAR2BUTTON1",bar="MultiBarBottomRightButton",slot=49},
 G={command="MULTIACTIONBAR2BUTTON2",bar="MultiBarBottomRightButton",slot=50}}
local T={Resolve=function(k)return keys[k] and keys[k].slot end,Reserved=function()return false end,
 Visible=function()return true end,UniqueKey=function()return true end,Keyless=function()end}
local B={Tartarus=T,state={enabled=true,profile="tartarus",managed={},protected={}}}
local NRF={Bars=B,char={},RotationCompiler={IsAddonMacro=function(s)return s:match("^NRFRot%d+$")~=nil end},
 RotationStore={Class=function()return "DRUID"end,Spec=function()return 104 end,SpecKey=function()return 104 end,
 TalentChangePending=function()return false end,Clone=function(r)return r end}}
local P={client="Retail",Inline=function(_,e)return e end,Register=function(_,_,cb)cb(nil,NRF)end}
local original={key="NRFRot1",label="Guardian",templateKind="damage",body="/click NRFSequenceNRFRot1",
 steps={{name="Mangle"},{name="Assistant",macro="/cast Single-Button Assistant"}}}
local optional={key="NRFRot2",label="Guardian · Caster",templateKind="caster",retailCaster=true,
 body="/cast [noform,harm,nodead] Wrath",steps={{name="Wrath"}}}
local slots={[49]={kind="macro",id=121}}
local defs={original,optional}
local active={original}
GetLocale=function()return "enUS"end
GetBindingAction=function(k)return keys[k] and keys[k].command end
UnitGUID=function()return "p"end
GetMacroInfo=function(i)local m=defs[i-120] if m then return m.key,1,m.body end end
MultiBarBottomRightButton1={bindingAction=keys.F.command,action=49,CalculateAction=function()return 49 end}
local free,starter=true,false
function B.Rotation()if starter then return {kind="macro",id=121},original end end
B.Call=function(f,...)if f then return f(...)end end;B.Table=function(v)return type(v)=="table"end
B.Text=function(v)return type(v)=="string"and v~=""end;B.Number=function(v)return type(v)=="number"end
B.Blocked=function()return false end;B.CanPlace=function()return true end;B.CursorFree=function()return free end
B.Layout=function()return {links=keys}end;B.ValidSlot=function(i)return i==49 or i==50 end
B.Read=function(i)return slots[i] or {kind="empty"}end;B.Same=function(a,b)return a and b and a.kind==b.kind and a.id==b.id end
B.RouteBody=function(s)return s end
B.VerifiedMacro=function(a)return NRF.VerifyDPSBarMacro(a)end
function B.MacroLookup(n)for i,r in ipairs(defs)do if r.key==n then return 120+i,"character" end end return nil,"missing"end
NRF.ReadDPSSequences=function()return active,{},2 end
NRF.MacroTools={Ready=function()return true end,Equal=equal,Library=function()
 return {owner={guid="p"},max=20,names={nrfrot1=121,nrfrot2=122},entries=defs}
end}
NRF.PrepareDPSSequence=function(o)assert(not o.create and o.role=="caster" and o.record==optional);return true end
assert(loadfile(p.."BarDPSPlacement.lua"))(nil,P)
local D=B.DPSPlacement
-- Run the actual G recheck in isolation, including the second call once PickupMacro occupied the cursor.
local src=get("BarTartarus.lua");local a=assert(src:find("function T.Allowed",1,true))
local z=assert(src:find("\nend)",a,true))
assert(loadstring("local T,B,NRF,Project,row=...\n"..src:sub(a,z-1)))(T,B,NRF,P,{F=3,G=3})
B.ApplyDPSPlacement=function(changes)
 assert(#changes==1 and changes[1].key=="G" and B.VerifiedMacro(changes[1].after))
 free=false;assert(T.Allowed(changes[1],true));free=true
 slots[50]=changes[1].after;return true
end
assert(#D.Preview(true).actions==0)
active[2]=optional
local spot=D.Preview(true);assert(#spot.actions==1 and spot.actions[1].role=="caster")
slots[50]={kind="spell",id=919};assert(#D.Preview(true).actions==0 and not D.Apply(spot))
slots[50]=nil;assert(D.Apply(D.Preview(true)) and slots[49].id==121 and slots[50].id==122)
slots[50]=nil;active={optional};assert(#D.Preview(true).actions==0)
starter=true;assert(#D.Preview(true).actions==1)
B.state.protected[49]=true;assert(#D.Preview(true).actions==0);B.state.protected[49]=nil
-- Ambiguous existing area configuration isn't interpreted as permission for a caster replacement.
active[2]={templateKind="area"};active[3]={templateKind="area"};assert(#D.Preview(true).actions==0)
print("PASS: optional Guardian G only after saved template and proven F; occupied G, stale preview, separate setup F, ambiguous area and cursor recheck")
