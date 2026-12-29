local p=assert(arg[1]).."/Shared/Modules/"
local function get(path)local f=assert(io.open(path));local s=f:read("*a");f:close();return s end
local function copy(t)if type(t)~="table"then return t end local o={}for k,v in pairs(t)do o[k]=copy(v)end return o end
local function oktext(t)return type(t)=="string"and t~=""end
local known={};local names={[6807]="Maul",[779]="Swipe",[5487]="Bear Form",[8921]="Moonfire",[5176]="Wrath"}
local function learn(base,rank,id)
 local n=names[base]
 known[base]={id=id,name=n,rankID=id,rankText="Rank "..rank};names[id]=n
end
learn(6807,1,6807);learn(8921,2,8924);learn(5176,2,5177)
local role,level,owner,combat,shifted,cat="DRUID",10,"player",false,false,false
local action,macros,forms,queue={}, {}, {}, {}
local updates,puts=0,0
local refuse=false
local base={{key="NRFRot8",templateKind="damage"},{key="NRFRot9",templateKind="heal"}}
local data={specs={[2]=base}}
local store
local NRF={RotationBrand={name="NRF",keyPrefix="NRFRot"},char={}}
local P={client="Forever",Inline=function(_,e)return e end,Register=function(_,_,cb)cb(nil,NRF)end}
GetLocale=function()return "enUS"end
UnitClass=function()return "Druid",role end
UnitLevel=function()return level end
UnitGUID=function()return owner end
GetNumShapeshiftForms=function()return cat and 2 or 1 end
GetShapeshiftFormInfo=function(i)return 1,false,true,cat and (i==1 and 768 or 5487) or 5487 end
InCombatLockdown=function()return combat end
GetMacroInfo=function(i)local m=macros[i]if m then return m.name,134400,m.body end end
EditMacro=function(i,_,_,body)updates=updates+1;macros[i].body=body;return i end
C_Timer={After=function(t,f)queue[#queue+1]={t,f}end}
local onEvent
CreateFrame=function()return {RegisterEvent=function()end,SetScript=function(_,_,f)onEvent=f end}end
local function drain()
 local q=queue;queue={}
 for _,v in ipairs(q)do v[2]()end
end
local function fire(name)onEvent(nil,name);drain()end
local layout={links={F={slot=49},G={slot=50}},undo={}}
local B={}
NRF.Bars=B
B.state={profile="tartarus",tartarus=layout,managed=action,protected={}}
B.Text=oktext;B.Table=function(v)return type(v)=="table"end;B.Number=function(v)return type(v)=="number"end
B.Call=function(f,...)if f then return f(...)end end;B.Public=function()return true end
B.SpellName=function(n)return names[n]end
B.CanMacroSpell=function(x)return x~=nil end
B.Spellbook=function()return function(id)return known[id]end end
B.RouteBody=function(s)if type(s)=="string"then return s:gsub("\r\n","\n"):gsub("\n$","")end end
B.Blocked=function()return combat or shifted end
B.MacroLookup=function(name)
 for id,m in pairs(macros)do if m.name==name then return id,"character" end end
 return nil,"missing"
end
B.Read=function(i) return action[i] and {kind="macro",id=action[i].id} or {kind="empty"} end
B.Same=function(a,b)return a and b and a.kind==b.kind and a.id==b.id end
B.Layout=function()return layout end
B.Tartarus={Resolve=function(k)return layout.links[k] and layout.links[k].slot end}
B.VerifiedMacro=function(a)
 local m=macros[a.id]
 if not m or m.name~=a.name or m.body~=a.dpsBody then return false end
 for _,original in ipairs(base)do
  local rec=forms[original.key] or original
  if rec.key==a.name and rec.body==a.dpsBody and rec.formRoute==a.dpsRole then return true end
 end
 return false
end
NRF.MacroTools={}
NRF.RotationStore={
 Class=function()return role end, Spec=function()return 2,"Druid"end, SpecKey=function()return 2 end,
 TalentChangePending=function()return false end, Clone=copy,
 FollowReady=function()return true end,
 PutFollow=function(prior,row)
  if refuse then return false end
  assert(row.key==prior.key and owner==row.followOwner)
  forms[prior.key]=row;puts=puts+1;return true
 end,
}
store=NRF.RotationStore
NRF.GetRotationSpells=function()return {},{}end
for _,mod in ipairs({"NRFRotationCompiler","NRFRotationPresets"})do assert(loadfile(p..mod..".lua"))(nil,P)end
local file=get(p.."NRFRotation.lua")
local start=assert(file:find("    local function followMacro(",1,true))
local finish=assert(file:find("    if NRF.StartRotationPresets then",start,true))
-- Keep the actual game transaction block; stub only the game / store APIs that surround it.
local core=[[
local NRF,Store,Bars,Compiler,currentSpec,sync=...
local game={}
local function normalizedMacroBody(s) return (s:gsub("\r\n","\n"):gsub("%s+$","")) end
local function macroBody(i) return normalizedMacroBody(select(3,GetMacroInfo(i))) end
]]
local function sync(record,body)
 local m=macros[assert(B.MacroLookup(record.key))]
 assert(m.body==(body or record.body))
end
local followMacro,refresh=assert(loadstring(core..file:sub(start,finish-1).."\nreturn followMacro, refreshOwnedRelease"))(NRF,store,B,NRF.RotationCompiler,store.Spec,sync)
local cfg={
 records=function() local t={} for i,r in ipairs(base)do t[i]=forms[r.key] or r end return t,data end,
 baseRecords=function()return base end, sameSpec=function()return true end, ready=function()return true end,
 createRelease=function()error("unexpected macro creation")end, serial=function()return 11 end,
 refreshRelease=refresh,followMacro=followMacro,putFollow=store.PutFollow,
 managedForm=function(r,k)local _,_,_,_,slots=followMacro(r,k,false);return slots and next(slots)~=nil end,
}
NRF.StartRotationPresets(cfg)
local drafts=assert(NRF.RotationDrafts());assert(drafts.bear and drafts.caster)
for i,k in ipairs({"bear","caster"})do
 local r=copy(drafts[k]);r.key="NRFRot"..(9+i);r.templateKind=k;r.body=assert(NRF.RotationCompiler.Compile(r)).body
 local slot,id=48+i,120+i
 base[#base+1]=r;macros[id]={name=r.key,body=r.body}
 action[slot]={kind="macro",id=id,name=r.key,key=i==1 and "F" or "G",dpsRole=k,dpsBody=r.body}
 layout.undo[i]={slot=slot,applied=true,before=copy(action[slot]),after={kind="empty"}}
end
-- First startup adopts only the default receipts; no macro rewrite.
drain()
local f,g=action[49],action[50]
assert(puts==2 and updates==0 and forms.NRFRot10.followOwner==owner and forms.NRFRot11.followOwner==owner)
-- A trainer rank and new compatible spell update the same F/G macros and Undo receipts.
learn(6807,2,6808);learn(779,1,779);learn(5176,3,5178);level=16
combat=true;fire("LEARNED_SPELL_IN_TAB");assert(updates==0)
combat=false;shifted=true;fire("PLAYER_REGEN_ENABLED");assert(updates==0)
shifted=false;fire("UPDATE_SHAPESHIFT_FORM")
assert(updates==2 and action[49]==f and action[50]==g and f.id==121 and g.id==122)
assert(f.dpsBody:find("Maul(Rank 2), Swipe(Rank 1)",1,true) and g.dpsBody:find("Wrath(Rank 3)",1,true))
assert(layout.undo[1].before.dpsBody==f.dpsBody and layout.undo[2].before.dpsBody==g.dpsBody)
assert(B.VerifiedMacro(f) and B.VerifiedMacro(g))
fire("SPELLS_CHANGED");assert(updates==2)
-- Another character, edited body, and a protected link never trigger a rewrite.
owner="other";learn(6807,3,6809);fire("SPELLS_CHANGED");assert(updates==2);owner="player"
local baseline=f.dpsBody
macros[121].body="/say manual";fire("SPELLS_CHANGED");assert(updates==2 and macros[121].body=="/say manual")
macros[121].body=baseline
B.state.protected[49]=true;fire("SPELLS_CHANGED");assert(updates==2);B.state.protected[49]=nil
-- A failed Store write rolls the macro back, without changing its receipts.
refuse=true;fire("SPELLS_CHANGED")
assert(updates==4 and macros[121].body==baseline and f.dpsBody==baseline and layout.undo[1].before.dpsBody==baseline)
refuse=false
-- No new early Keypad defaults after Cat. Already tracked old Bear follows certified form/rank.
cat=true;level=21;assert(not NRF.RotationDrafts().bear)
fire("PLAYER_LEVEL_UP")
assert(f.dpsBody:find("[form:2,harm,nodead]",1,true) and f.dpsBody:find("Maul(Rank 3)",1,true))
-- Editing the actual editor record opts out; stale tracked ownership doesn't reappear.
local edited=copy(forms.NRFRot10);edited.steps[1].repeats=3
edited.followOwner,edited.followSignature,edited.followLevel=nil,nil,nil
forms.NRFRot10=edited
learn(6807,4,6810);local before=updates;fire("SPELLS_CHANGED");assert(updates==before)
assert(NRF.MacroTools.busy==nil)
print("PASS: actual Forever events + real transactional macro updater, adoption and ranks, immutable F/G, Undo receipts, conflict/manual/combat/owner/rollback guards, already tracked after Cat")
