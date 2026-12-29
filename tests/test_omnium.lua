-- Omniumfoliant 12.1.7: Profile decken den ganzen Baum ab (6 Reihen + Zusatzknoten).
local registered
local Project={Register=function(_,_,fn) registered=fn end}
local chunk=assert(loadfile("Retail/Modules/Omnium/Presets.lua"))
chunk("NoRushFlow",Project)
local B={L=setmetatable({},{__index=function(_,k) return k end})}
registered("NoRushFlow",B)
local O=assert(B.Omnium)
assert(#O.positions==7,"sieben Baumpositionen")
local slots={
 {fire=true,orbs=true},{shell=true,mend=true,lynx=true},{lingering=true},
 {crit=true,haste=true,mastery=true,versatility=true},{empowerment=true},
 {overload=true,residual=true,echoes=true},{critmass=true},
}
local ids={}
for key,id in pairs(O.runes) do
 assert(type(id)=="number" and id>0,key)
 assert(not ids[id],"doppelte Zauber-ID "..id);ids[id]=true
 assert(O.labels[key],"Bezeichnung fehlt: "..key)
end
for _,role in ipairs(O.roles) do
 local p=assert(O.profiles[role],role)
 assert(#p==#O.positions,role..": Anzahl")
 for i,key in ipairs(p) do
  assert(O.runes[key],role..": unbekannte Rune "..key)
  assert(slots[i][key],role..": "..key.." passt nicht auf Position "..O.positions[i])
 end
 local keys,source=O.Preset(nil,nil,role)
 assert(#keys==7 and source:find(O.roleLabels[role],1,true))
end
assert(O.runes.empowerment==1324888 and O.runes.critmass==1325089)

-- Astra review R3: "automatic" pauses as soon as the folio is open, also between two runes. What the player clicked goes on.
local function yes() return true end
local function run(first,later,click)
 local n={db={omnium={}},L=B.L} local timers,commits,entry,opened={},0,{100,200},first
 local env=setmetatable({SlashCmdList={},CreateFrame=function() return {RegisterEvent=function() end,SetScript=function(s,e,f) s[e]=f end} end,
  GetSpecialization=function() return 1 end,GetSpecializationInfo=function() return 123,"Spec",0,0,"DAMAGER" end,UnitClass=function() return "class","A" end,
  InCombatLockdown=function() return false end,GenericTraitFrame={IsShown=function() return opened end,IsForbidden=function() return false end},
  C_Timer={After=function(t,f) timers[t]=f end},
  C_Traits={GetConfigIDByTreeID=function() return 9 end,GetConfigInfo=function() return {treeIDs={1186}} end,GetTreeNodes=function() return {1,2} end,
   GetNodeInfo=function(_,i) return {entryIDs={i*100,i*100+1},activeRank=1,activeEntry={entryID=entry[i]},isAvailable=true,isVisible=true} end,
   GetEntryInfo=function(_,id) return {definitionID=id,isAvailable=true} end,GetDefinitionInfo=function(id) return {spellID=({[101]=1279599,[201]=1279604})[id] or id} end,
   ConfigHasStagedChanges=function() return false end,CanEditConfig=yes,IsReadyForCommit=yes,SetSelection=function(_,i,id) entry[i]=id return true end,
   CommitConfig=function() commits=commits+1 return true end}},{__index=_G})
 for _,f in ipairs({"Presets","Main"}) do setfenv(assert(loadfile("Retail/Modules/Omnium/"..f..".lua")),env)("NoRushFlow",{Register=function(_,_,fn) fn("NoRushFlow",n) end}) end
 n.LoadOmnium() local M=n.Omnium
 if click=="start" then M.Apply(true) else M.events:OnEvent("PLAYER_ENTERING_WORLD") timers[.5]() end
 if timers[.4] then timers[.4]() opened=later if click=="between" then M.Apply(true) end timers[.3]() end
 return commits,M
end
assert(run(true,true)==0 and run(false,false)==2)
local commits,M=run(false,true) assert(commits==1 and not M.running and not M.pending and M.status:find("pausiert",1,true),"automatic goes on in the open folio: "..commits)
assert(run(true,true,"start")==2 and run(false,true,"between")==2,"the click of the player")
print("test_omnium: ok")
