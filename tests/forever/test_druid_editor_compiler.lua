local root=assert(arg[1]).."/Shared/Modules/"
local NRF={char={}}
local P={client="Forever",Inline=function(_,en)return en end,Register=function(_,_,cb)cb(nil,NRF)end}
assert(loadfile(root.."NRFRotationCompiler.lua"))(nil,P)
local C=NRF.RotationCompiler
local bear={label="Druid · Bear",key="NRFRot11",templateKind="bear",formRoute="bear",requiredForm=1,
 enterForm="Bear Form",resetMode="target",steps={{name="Maul",rankCastName="Maul(Rank 1)"}}}
local caster={label="Druid · Caster",key="NRFRot12",templateKind="caster",formRoute="caster",resetMode="target",
 steps={{name="Moonfire",rankCastName="Moonfire(Rank 2)",oncePerTarget=true},{name="Wrath",rankCastName="Wrath(Rank 2)"}}}
local b=assert(C.Compile(bear)); local g=assert(C.Compile(caster))
assert(not b.runner and not g.runner)
assert(b.body:find("/cast [form:1,harm,nodead] Maul(Rank 1)",1,true))
assert(b.body:match("/cast %[%s*noform%] Bear Form$") and not b.body:find("Wrath"))
assert(g.body:find("Moonfire(Rank 2), null",1,true))
assert(g.body:find("/cast [noform,harm,nodead] Wrath(Rank 2)",1,true) and not g.body:find("Bear Form"))
bear.steps[2]={name="Swipe",rankCastName="Swipe(Rank 1)"}
assert(assert(C.Compile(bear)).body:find("Maul(Rank 1), Swipe(Rank 1)",1,true))
bear.steps[2]={name="Swipe",macro="/cast Wrath"};assert(not C.Compile(bear))
bear.steps[2]=nil;bear.requiredForm=0;assert(not C.Compile(bear));bear.requiredForm=1
P.client="Retail";assert(not C.Compile(bear));P.client="Forever"
assert(C.Compile({key="NRFRot10",resetMode="target",steps={{name="Wrath"}}}))
print("PASS: common rotation compiler, ranked editable steps, explicit form guards, first-press Bear Form, core unchanged")

local slots,macros,records,counter={}, {}, {},10
local B={state={enabled=true,profile="tartarus",protected={},managed={}},Tartarus={}}
local links={F={},G={}}
NRF.Bars=B
NRF.RotationBrand={keyPrefix="NRFRot"}
local function clone(v)if type(v)~="table"then return v end local t={} for k,s in pairs(v)do t[k]=clone(s)end return t end
NRF.RotationStore={Class=function()return "DRUID"end,Spec=function()return 0 end,SpecKey=function()return 0 end,
 TalentChangePending=function()return false end,Clone=clone}
local function Drafts()
 local d,c=clone(bear),clone(caster)
 d.key,d.templateKind,c.key,c.templateKind=nil,nil,nil,nil
 return {bear=d,caster=c}
end
NRF.RotationDrafts=Drafts
NRF.ReadDPSSequences=function()
 local used={}
 for _,v in ipairs(records)do used[v.key:lower()]=true end
 return records,used,counter
end
GetLocale=function()return "enUS"end
UnitGUID=function()return "p"end
B.Call=function(fn,...)if fn then return fn(...)end end
B.Table=function(v)return type(v)=="table"end
B.Text=function(v)return type(v)=="string"and v~=""end
B.Number=function(v)return type(v)=="number"end
B.Blocked=function()return false end
B.CursorFree=function()return true end
B.CanPlace=function()return true end
B.ValidSlot=function(s)return s==49 or s==50 end
B.Layout=function()return {links=links}end
B.Read=function(s)return slots[s] or {kind="empty"}end
B.Same=function(a,b)return a and b and a.kind==b.kind and a.id==b.id end
B.RouteBody=function(s)return s end
B.VerifiedMacro=function(a)return NRF.VerifyDPSBarMacro(a)end
B.MacroLookup=function(name)
 for id,m in pairs(macros)do if m.key==name then return id,"character" end end
 return nil,"missing"
end
GetMacroInfo=function(i)local m=macros[i] if m then return m.key,134400,m.body end end
local T=B.Tartarus
T.Resolve=function(k)return k=="F" and 49 or 50 end
T.UniqueKey=function()return true end
T.Reserved=function()return false end
NRF.MacroTools={
 Ready=function()return true end,
 Library=function()
  local names={}; for i,m in pairs(macros)do names[m.key:lower()]=i end
  return {owner={guid="p"},max=20,names=names,entries=records}
 end,
 Equal=function(a,b)
  local function equal(x,y)
   if x==y then return true end
   if type(x)~="table"or type(y)~="table" then return false end
   for k,v in pairs(x)do if not equal(v,y[k])then return false end end
   for k in pairs(y)do if x[k]==nil then return false end end
   return true
  end
  return equal(a,b)
 end,
}
NRF.PrepareDPSSequence=function(o)
 local src=assert(Drafts()[o.role]);src.key,src.templateKind=o.name,o.role
 assert(NRF.MacroTools.Equal(src,o.record))
 assert(o.serial>counter)
 counter=o.serial
 src.body=assert(C.Compile(src)).body
 records[#records+1]=src
 macros[120+#records]=src
 return true
end
B.ApplyDPSPlacement=function(changes)
 for _,c in ipairs(changes)do
  assert(B.Same(B.Read(c.slot),c.before) and B.VerifiedMacro(c.after))
  slots[c.slot],B.state.managed[c.slot]=c.after,c.after
 end
 return true
end
assert(loadfile(root.."BarDPSPlacement.lua"))(nil,P)
local D=B.DPSPlacement
local p=assert(D.Preview(true))
assert(#p.actions==2 and #records==0 and not next(macros))
assert(p.actions[1].role=="bear" and p.actions[2].role=="caster" and p.actions[1].name~=p.actions[2].name)
slots[50]={kind="spell",id=777}
assert(not D.Apply(p) and #records==0)
p=assert(D.Preview(true)); assert(#p.actions==1 and D.Apply(p))
assert(#records==1 and records[1].formRoute=="bear" and slots[50].id==777)
slots[50]=nil
p=assert(D.Preview(true));assert(#p.actions==1 and p.actions[1].role=="caster" and D.Apply(p))
assert(#records==2 and records[2].formRoute=="caster" and slots[49].dpsRole=="bear")
assert(#D.Preview(true).actions==0)
print("PASS: Keypad preview/confirm uses shared draft records and compiler; preserves occupied G; reuses F and adds G later")
