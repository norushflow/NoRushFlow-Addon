-- From NoRushFlow-Privat-DPSBelegung: F gets the damage sequence through its own preview, G only an area sequence.
-- A healing sequence is never placed on G.
local files={Retail="Retail/Modules/ActionBars/",Forever="Shared/Modules/"}
local function clone(x)
 if type(x)~="table" then return x end
 local r={} for k,v in pairs(x) do r[k]=clone(v) end return r
end
local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function read(p)
 local f=assert(io.open(p));local s=f:read("*a");f:close();return s
end
for _,client in ipairs({"Retail","Forever"}) do
 local class,spec,owner="SHAMAN",262,"char1"
 local records,macros,placed,prepared,limit={},{},{},{},4
 local auras={}
 local dialogs,popup,blocked={},nil,false
 local function row(key,typename,label)
   return {key=key,templateKind=typename,label=label or key,steps={{name="Spell"}},body="/click "..key}
 end
 local links={F={slot=61},G={slot=62}}
 local T={Resolve=function(k)return links[k] and links[k].slot end,UniqueKey=function(k,l)return links[k]==l end,Reserved=function()return false end}
 local state={enabled=true,profile="tartarus",managed={},protected={}}
 local B={Tartarus=T,state=state,Blocked=function()return blocked end,CursorFree=function()return true end,
     CanPlace=function()return true end,ValidSlot=function(i)return type(i)=="number" and i>0 and i<=180 end,
     Text=function(s)return type(s)=="string" and #s>0 end,Number=function(s)return type(s)=="number" end,
     Table=function(s)return type(s)=="table" end,RefreshMenu=function()end,
     Call=function(f,...)if f then return f(...) end end,RouteBody=function(x)if type(x)=="string" then return x end end,
     Read=function(s)return placed[s] or {kind="empty"} end,Layout=function()return {links=links} end}
 local function names()
   local x,y={},{}
   for i,r in ipairs(macros) do x[r.key:lower()]=120+i;y[i]=r end
   return {max=limit,entries=y,names=x,owner={guid=owner}}
 end
 function B.MacroLookup(k)
   local x=names().names[k:lower()]
   return x,x and "character" or "missing"
 end
 local nr={Bars=B,MacroTools={Equal=equal,Library=names,Ready=function()return true end},char={},
   RotationCompiler={IsAddonMacro=function(k)return k:match("^NRFRot%d+$") end,ButtonName=function(k)return "Runner"..k end},
   RotationBrand={keyPrefix="NRFRot"},
   RotationStore={Class=function()return class end,Spec=function()return spec end,SpecKey=function()return spec end,
     TalentChangePending=function()return false end,Clone=clone},
   RotationDrafts=function()return {damage={label="Learned damage",steps={{name="Spell"}}}}end}
 function nr.ReadDPSSequences()
   local u={} for _,r in ipairs(records) do u[r.key:lower()]=true end return records,u,0
 end
 function nr.PrepareDPSSequence(o)
   prepared[#prepared+1]=o
   if o.new then local c=clone(o.record);c.body="/click "..o.name;records[#records+1]=c end
   if o.create then
      local item
      for _,r in ipairs(records) do if r.key==o.name then item=r end end
      assert(item); table.insert(macros,1,item)
   end
   return true
 end
 function B.VerifiedMacro(a) return nr.VerifyDPSBarMacro(a) end
 function B.Plan()
   return {tartarus=state.profile=="tartarus",changes={},empty={},keys={},spec=spec,issues={}}
 end
 local env=setmetatable({NRF=nr,B=B,GetLocale=function()return "enUS" end,UnitGUID=function()return owner end,
   GetMacroInfo=function(i)local r=macros[i-120]; if r then return r.key,1,r.body end end,
   M=nr.MacroTools,StaticPopupDialogs=dialogs,CANCEL="Cancel",
   StaticPopup_Show=function(id,desc,_,data)popup={id=id,dialog=dialogs[id],desc=desc,data=data}end,
   samePlan=function(a,b)return a.spec==b.spec and a.tartarus==b.tartarus and #a.changes==#b.changes end,
   apply=function(plan)
     for _,change in ipairs(plan.changes) do
       assert(not placed[change.slot]);assert(B.VerifiedMacro(change.after))
       placed[change.slot]=change.after
     end
     return true
   end,
   changed=function()end,
   print=function()end
 },{__index=_G})
 assert(loadfile(files[client].."BarDPSPlacement.lua","t",env))("NoRushFlow",{client=client,Inline=function(_,en)return en end,
   Register=function(cl,ns,cb)assert(cl==client and ns=="NRF");cb("NoRushFlow",nr)end})
 local s=read(files[client].."BarAssistant.lua")
 local v=assert(s:find("function B.Preview()",1,true));local w=assert(s:find("local function samePlan",v,true))
 local j=assert(s:find("function B.ApplyDPSPlacement",w,true));local k=assert(s:find("return apply(fresh)\nend",j,true))
 assert(load(s:sub(v,w-1)..s:sub(j,k+#"return apply(fresh)\nend"-1).."\nB.Confirm=confirmPlan",nil,"t",env))()
 -- The real Preview/Confirm entry points, no records/macros on a fresh character.
 assert(#B.Preview().dps.actions==1 and #prepared==0 and not placed[61])
 assert(B.Confirm() and placed[61].dpsRole=="damage" and not placed[62] and #prepared==1)
 -- Existing exact AE, missing character launcher. A heal must not be used.
 records[2]=row("NRFRot2","heal")
 records[3]=row("NRFRot3",nil,"Storm burst [AoE]")
 assert(#B.Preview().dps.actions==1 and #prepared==1)
 assert(B.Confirm() and placed[62].dpsRole=="area" and #prepared==2)
 -- Existing placements and explicitly protected slots are never replaced.
 placed[61]=nil;state.protected[61]=true
 assert(#B.Preview().dps.actions==0)
 state.protected[61]=nil;placed[62]=nil
 records[4]=row("NRFRot4","area")
 local p=B.Preview()
 assert(#p.dps.actions==1 and p.dps.actions[1].key=="F")
 state.protected[61]=true;assert(not B.Confirm() and #prepared==2)
 state.protected[61]=nil;state.profile=nil
 local D=B.DPSPlacement
 assert(not D.Preview() and not D.OpenNormal,"placing outside the keypad is gone")
 -- Missing template and full/unknown cases cannot invent an area macro.
 state.profile="tartarus";records={records[2]};macros={};placed={};limit=0
 assert(#D.Preview().actions==0)
 print(client..": fresh F creation, explicit AE on G, no heals on G, stale/protected/occupied")
end
