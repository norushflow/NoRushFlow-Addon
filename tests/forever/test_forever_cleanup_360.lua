local p=assert(arg[1]).."/Shared/Modules/MacroTools.lua"
local oldBear={name="NRF Druid Bear",icon=134400,
 body="#showtooltip Maul\n/startattack [form:1,harm,nodead]\n/cast [form:1,harm,nodead] Maul"}
local oldCaster={name="NRF Druid Cast",icon=134400,
 body="#showtooltip Wrath\n/castsequence [noform,harm,nodead] reset=target/combat Moonfire, null\n/cast [noform,harm,nodead] Wrath"}
local activeBear={name="NRFRot10",icon=1,body="/cast Bear Form"}
local activeCaster={name="NRFRot11",icon=1,body="/cast Wrath"}
local custom={name="My personal",icon=1,body="/say don't delete"}
local function copy(t)if type(t)~="table"then return t end local o={}for k,v in pairs(t)do o[k]=copy(v)end return o end
local function equal(a,b)
 if a==b then return true end
 if type(a)~="table"or type(b)~="table"then return false end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local bookEntries={copy(activeBear),copy(activeCaster),copy(custom),copy(oldBear),copy(oldCaster)}
local replacementBear={kind="macro",id=121,name=activeBear.name,key="F",dpsRole="bear"}
local replacementCaster={kind="macro",id=122,name=activeCaster.name,key="G",dpsRole="caster"}
local located={[49]=121,[50]=122}
local B={state={profile="tartarus",managed={[49]=replacementBear,[50]=replacementCaster},protected={}},
 Tartarus={Resolve=function(k)return k=="F" and 49 or 50 end}}
local char={barAssistant=B.state,rotations={}}
local M={}
local NRF={Bars=B,MacroTools=M,char=char,db={},RotationStore={Class=function()return "DRUID"end}}
local P={client="Forever",Register=function(_,_,cb)cb(nil,NRF,{character={}})end}
local accountBody="/say unrelated"
local accountRead=true
local padLimit=360
local extra,unsafeEnd
local endReturnsNothing=true
local bound
local deleted,created=0,0
B.Call=function(f,...)if f then return f(...)end end;B.Text=function(t)return type(t)=="string"and t~=""end
B.Table=function(v)return type(v)=="table"end;B.Number=function(v)return type(v)=="number"end
B.Public=function()return true end
B.RouteBody=function(s)return (s:gsub("\r\n","\n"):gsub("\n$","")) end
B.SpellName=function(n)return ({[6807]="Maul",[5176]="Wrath",[8921]="Moonfire"})[n]end
B.Read=function(i) return located[i] and {kind="macro",id=located[i]} or {kind="empty"} end
B.Same=function(a,b)return a and b and a.kind==b.kind and a.id==b.id end
B.VerifiedMacro=function(a)return a==replacementBear or a==replacementCaster end
function M.Library()
 local e=copy(bookEntries); local n={["general"]=1}
 for i,r in ipairs(e)do n[r.name:lower()]=120+i end
 return {owner={guid="X",client=P.client,scope="character"},base=120,max=18,account={[1]="General"},entries=e,names=n}
end
M.Equal=equal;M.Selection=function()return 1 end;M.CharacterTab=function()return true end
M.Captured=function()return true end;M.Ready=function()return true end;M.Watch=function()return true end
M.Finish=function()return M.Library(),true end
M.Create=function(_,entry)created=created+1;table.insert(bookEntries,copy(entry));return M.Library()end
local build="71542"
GetBuildInfo=function()return "1.60.1",build,nil,16001 end
Constants={GamepadActionBarConstants={NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=96,
 NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=3,NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=4,
 NUM_SLOTS_PER_GAMEPAD_ACTION_BAR=8,NUM_GAMEPAD_STANCE_ACTION_BARS=5}}
C_GamepadUI={GetFirstGamepadActionStorageSlotIndex=function()return 181 end,
 IsValidGamepadActionStorageSlotIndex=function(i)return (i>=181 and i<=padLimit) or i==extra end}
C_ActionBar={HasAction=function(i)if i<=360 then return located[i]~=nil end;if unsafeEnd then return true end;if not endReturnsNothing then return false end end,
 GetActionText=function(i) local e=bookEntries[located[i]-120];return e and e.name end}
GetActionInfo=function(i)if located[i]then return "macro",located[i]end end
C_ClickBindings={GetProfileInfo=function()return {}end};Enum={ClickBindingType={Macro=3}}
GetBindingKey=function(name)if name=="MACRO NRF Druid Bear" then return bound end end
GetMacroInfo=function(i)
 if i==1 and accountRead then return "General",1,accountBody end
 local entry=bookEntries[i-120]
 if entry then return entry.name,entry.icon,entry.body end
end
CreateMacro=function()error("Only simulated M.Create may run here")end
DeleteMacro=function(i)
 assert(i==124 or i==125)
 assert(char.macroBackups[1].entries[1].name==oldBear.name)
 assert(char.macroBackups[1].entries[2].name==oldCaster.name)
 table.remove(bookEntries,i-120);deleted=deleted+1
end
assert(loadfile(p))(nil,P)
local function preview()return M.Preview("clean")end
local plan=preview()
assert(not plan.error and #plan.targets==2 and deleted==0 and #bookEntries==5)
-- Read-only Preview is not an implicit cleanup. Each unrelated macro stays out.
assert(plan.targets[1].name==oldBear.name and plan.targets[2].name==oldCaster.name)
assert(M.Confirm(nil)=="blocked" and deleted==0)
-- Full slot and binding coverage stays fail closed.
endReturnsNothing=false;assert(not preview().error,"observed Forever false boundary")
unsafeEnd=true;assert(preview().error=="slots");unsafeEnd=nil
located[361]=121;assert(preview().error=="slots");located[361]=nil
extra=390;assert(preview().error=="slots");extra=nil
-- A later build with the same storage works too, one with another storage stays locked.
build="71619";located[181]=121;assert(not preview().error,"END/true #181 again");padLimit=364;assert(preview().error=="slots")
padLimit=360;located[181]=nil
local good=preview()
located[360]=good.book.names["nrf druid bear"]
local hidden=preview()
assert(#hidden.targets<#good.targets,"last gamepad slot protects its macro")
located[360]=nil
endReturnsNothing=true
padLimit=359;assert(preview().error=="slots");padLimit=360
located[200]=124;assert(#preview().targets==1);located[200]=nil
bound="SHIFT-F";assert(#preview().targets==1);bound=nil
accountBody="/click "..oldCaster.name;assert(#preview().targets==1);accountBody="/say unrelated"
accountRead=false;assert(#preview().targets==0);accountRead=true
located[49]=nil;assert(#preview().targets==1);located[49]=121
-- Any body edit or other reference drops the candidate and invalidates the plan.
bookEntries[4].body="/say edited";assert(#preview().targets==1)
assert(M.Confirm(plan)=="stale" and deleted==0)
bookEntries[4].body=oldBear.body
local status,count=M.Confirm(preview())
assert(status=="done" and count==2 and deleted==2 and #bookEntries==3)
assert(bookEntries[1].name==activeBear.name and bookEntries[2].name==activeCaster.name and bookEntries[3].name==custom.name)
assert(located[49]==121 and located[50]==122)
status,count=M.Confirm(M.Preview("restore"))
assert(status=="done" and count==2 and created==2 and #char.macroBackups==0)
print("PASS: actual Forever Cleanup Preview, stale-plan checks, backup-before-delete and restore; exact retired templates only; unverified coverage and referenced/edited entries protected")
