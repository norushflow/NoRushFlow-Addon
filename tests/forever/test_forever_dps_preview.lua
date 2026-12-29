local root=assert(arg[1])
local B={Tartarus={},state={enabled=true,profile="tartarus",protected={},managed={}}}
local T=B.Tartarus
local f={command="MULTIACTIONBAR1BUTTON1",bar="MultiBarBottomLeftButton"}
local N={Bars=B,char={},MacroTools={Library=function()return {owner={guid="D"},entries={},names={},max=18}end,Ready=function()return true end},
 RotationStore={TalentChangePending=function()return false end,SpecKey=function()return 1 end,Spec=function()return 1 end,Class=function()return "DRUID" end,Clone=function(a)return a end},
 ReadDPSSequences=function()return {{preset="damage",key="NRFRot1",steps={{}},body="/cast Wrath"}},{},0 end,
 RotationCompiler={IsAddonMacro=function()return true end}}
local P={client="Forever",Register=function(_,_,cb)cb(nil,N)end}
B.Call=function(fn,...)if fn then return fn(...)end end
B.Public=function()return true end
B.Table=function(v)return type(v)=="table" end
B.Text=function(v)return type(v)=="string" end
B.Number=function(v)return type(v)=="number" end
B.Blocked=function()return false end
B.CursorFree=function()return true end
B.CanPlace=function()return true end
B.ValidSlot=function(s)return s==61 end
B.Layout=function()return {links={F=f}}end
B.Read=function()return {kind="empty"}end
B.MacroLookup=function()return nil,"missing"end
T.Resolve=function(k)return k=="F" and 61 or nil end
T.Reserved=function()return false end
T.Keyless=function()end
UnitGUID=function()return "D" end
local extra=nil
C_KeyBindings={GetBindingIndex=function()return 1 end}
GetBinding=function()return f.command,"Action Bar","F",nil,extra end
GetBindingKey=function()return nil end
assert(loadfile(root.."/Shared/Modules/BarTartarusClicks.lua"))(nil,P)
assert(loadfile(root.."/Shared/Modules/BarDPSPlacement.lua"))(nil,P)
local D=B.DPSPlacement
local p=assert(D.Preview(true)); assert(#p.actions==1 and p.actions[1].key=="F")
extra="PAD1";p=assert(D.Preview(true)); assert(#p.actions==0);extra=nil
C_KeyBindings=nil;p=assert(D.Preview(true));assert(#p.actions==0)
T.UniqueKey=nil;p=assert(D.Preview(true));assert(#p.actions==0)
print("PASS: real Forever F preview; duplicate gamepad, unavailable API/helper fail closed without Lua error")
