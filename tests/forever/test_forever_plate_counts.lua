-- zentrale #26: the quest count at every matching nameplate, without target or mouse. The unit's own tooltip decides.
local env,timers=setmetatable({},{__index=_G}),{}
local secret=setmetatable({},{__tostring=function() return "secret" end})
local made,reads=0,{}
local function region()
    local r={shown=true,alpha=1}
    local function noop() end
    for _,k in ipairs({"SetSize","SetScale","SetFrameStrata","EnableMouse","SetWordWrap","SetOwner","ClearLines"}) do r[k]=noop end
    function r:IsForbidden() return self.forbidden==true end
    function r:IsVisible() return self.shown end
    function r:GetEffectiveAlpha() return self.alpha end
    function r:Show() self.shown=true end
    function r:Hide() self.shown=false end
    function r:ClearAllPoints() self.point=nil end
    function r:SetPoint(...) self.point={...} end
    function r:SetText(t) self.text=t end
    function r:SetScript(k,fn) self[k]=fn end
    function r:RegisterEvent() end
    return r
end
local events
env._G=env
env.UIParent=region()
env.UIParent.GetHeight=function() return 1080 end
env.CreateFrame=function(_,name) local f=region() if name then events=f else made=made+1 end return f end
env.C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
local function flush() for _=1,20 do local now=timers timers={} for _,fn in ipairs(now) do fn() end if #timers==0 then return end end error("never at rest") end
local target,mouse,combat,place=nil,nil,false,"none"
env.InCombatLockdown=function() return combat end
env.IsInInstance=function() return place~="none",place end
env.UnitIsUnit=function(unit,key) return key=="target" and unit==target or key=="mouseover" and unit==mouse end
local mobs,plates={},{}
env.UnitName=function(unit) return unit=="player" and "Me" or mobs[unit] and mobs[unit].name end
env.UnitIsPlayer=function(unit) return mobs[unit] and mobs[unit].player or false end
env.UnitIsDead=function(unit) return mobs[unit] and mobs[unit].dead or false end
env.C_NamePlate={GetNamePlateForUnit=function(unit) return plates[unit] end}
env.Enum={TooltipDataLineType={QuestTitle=17,QuestObjective=8,QuestPlayer=18}}
env.C_TooltipInfo={GetUnit=function(unit)
    local mob=mobs[unit=="target" and target or unit=="mouseover" and mouse or unit]
    reads[unit]=(reads[unit] or 0)+1
    return mob and {lines=mob.lines}
end}
-- A creature's name in the quest log alone is a guess. It must never put a count at a plate at rest.
env.GetNumQuestLogEntries=function() return 1 end
env.GetQuestLogTitle=function() return "Wolves",nil,nil,false,nil,nil,nil,7 end
env.GetNumQuestLeaderBoards=function() return 1 end
env.GetQuestLogLeaderBoard=function() return "Wolf slain: 0/6",nil,false end
local UI={Public=function(v) return v~=secret end,Style={Color={gold={1,1,1}}},Text=function() return region() end}
setfenv(assert(loadfile("Forever/Modules/NameplateQuestProgress.lua")),env)("NoRushFlow",{Register=function(_,_,fn) fn("NoRushFlow",UI) end})
UI.CreateNameplateQuestProgress()
local function fire(event,unit) events.OnEvent(events,event,unit) end
local function wolf(n,extra)
    local mob={name="Wolf",lines={{type=0,leftText="Wolf"},{type=17,leftText="Wolves",questID=7},
        {type=8,leftText="Wolf slain: "..n.."/6",numFulfilled=n,numRequired=6}}}
    for k,v in pairs(extra or {}) do mob[k]=v end
    return mob
end
local function add(unit,mob)
    mobs[unit]=mob
    local plate=region() plate.UnitFrame=region()
    plates[unit]=plate
    fire("NAME_PLATE_UNIT_ADDED",unit)
end
local function remove(unit) fire("NAME_PLATE_UNIT_REMOVED",unit) plates[unit],mobs[unit]=nil,nil end
local function at(unit) local f=UI.nameplateQuestPlates[unit] return f and f.shown and f.text.text end
local function lead(unit) local f=UI.nameplateQuestProgressIndicators[unit] return f and f.shown and f.text.text end

-- Several equal mobs, one stranger.
for i=1,3 do add("nameplate"..i,wolf(0)) end
add("nameplate4",{name="Wolf",lines={{type=0,leftText="Wolf"}}})
flush()
for i=1,3 do assert(at("nameplate"..i)=="0 / 6",i) end
assert(not at("nameplate4"),"guessed by the name")
assert(UI.nameplateQuestPlates.nameplate2.point[2]==plates.nameplate2.UnitFrame)
-- Nothing polls: at rest no tooltip is read.
local before=reads.nameplate1
flush()
assert(reads.nameplate1==before and #timers==0)
-- Progress reaches every plate, also in combat. A burst is one read.
combat=true fire("PLAYER_REGEN_DISABLED")
for i=1,3 do mobs["nameplate"..i]=wolf(1) end
for _=1,5 do fire("QUEST_LOG_UPDATE") end
flush()
for i=1,3 do assert(at("nameplate"..i)=="1 / 6") end
assert(reads.nameplate1==before+1)
-- The target has the lead marker, never two at one plate. The wrong target shows nothing and leaves the others alone.
target="nameplate1" fire("PLAYER_TARGET_CHANGED")
assert(lead("nameplate1")=="1 / 6" and not at("nameplate1") and at("nameplate2")=="1 / 6")
target="nameplate2" fire("PLAYER_TARGET_CHANGED")
assert(lead("nameplate2")=="1 / 6" and not at("nameplate2") and at("nameplate1")=="1 / 6")
env.GetNumQuestLogEntries=function() return 0 end
target="nameplate4" fire("PLAYER_TARGET_CHANGED") flush()
assert(not lead("nameplate4") and not at("nameplate4") and at("nameplate1")=="1 / 6" and at("nameplate2")=="1 / 6")
target=nil fire("PLAYER_TARGET_CHANGED") combat=false fire("PLAYER_REGEN_ENABLED") flush()
mouse="nameplate3" fire("UPDATE_MOUSEOVER_UNIT")
assert(lead("nameplate3")=="1 / 6" and not at("nameplate3"))
mouse=nil fire("UPDATE_MOUSEOVER_UNIT") flush()
assert(at("nameplate3")=="1 / 6")
-- A plate goes, and its token comes back for another creature. The old count never sticks.
local frames=made
remove("nameplate1") assert(not at("nameplate1"))
add("nameplate1",{name="Rabbit",lines={{type=0,leftText="Rabbit"}}})
assert(not at("nameplate1")) flush() assert(not at("nameplate1"))
remove("nameplate1") add("nameplate1",wolf(1)) remove("nameplate1") flush() assert(not at("nameplate1"))
add("nameplate1",wolf(1)) flush()
assert(at("nameplate1")=="1 / 6" and made==frames,"markers are not reused")
-- Done, no quest, dead, a player, unreadable.
for i,mob in ipairs({wolf(6),{name="Wolf",lines={}},wolf(2,{dead=true}),wolf(2,{player=true}),wolf(2,{dead=secret}),
    wolf(2,{lines=secret}),wolf(2,{lines={{type=8,leftText=secret}}}),wolf(2,{lines={secret}})}) do
    mobs.nameplate1=mob
    fire("QUEST_LOG_UPDATE") flush()
    assert(not at("nameplate1"),"case "..i)
end
-- A group: the tooltip lists the others too.
mobs.nameplate1={name="Wolf",lines={{type=17,leftText="Wolves",questID=7},{type=18,leftText="Friend"},
    {type=8,leftText="Wolf slain: 5/6",numFulfilled=5,numRequired=6},{type=18,leftText="|cffffffffMe|r"},
    {type=8,leftText="Wolf slain: 2/6",numFulfilled=2,numRequired=6}}}
fire("QUEST_WATCH_UPDATE") flush()
assert(at("nameplate1")=="2 / 6",tostring(at("nameplate1")))
mobs.nameplate1.lines[5]=nil mobs.nameplate1.lines[4]=nil
fire("QUEST_WATCH_UPDATE") flush()
assert(not at("nameplate1"),"the count of a group member")
-- A drop whose text does not name the creature.
mobs.nameplate1={name="Thief",lines={{type=17,leftText="Bandanas",questID=9},{type=8,leftText="Red Bandana: 2/8"}}}
fire("QUEST_LOG_UPDATE") flush()
assert(at("nameplate1")=="2 / 8")
-- Many at once are read in small portions.
for i=5,34 do add("nameplate"..i,wolf(1)) end
local first=timers timers={}
for _,fn in ipairs(first) do fn() end
local read=0 for i=5,34 do read=read+(reads["nameplate"..i] or 0) end
assert(read<=8,read)
flush()
for i=5,34 do assert(at("nameplate"..i)=="1 / 6") end
-- Battlegrounds and arenas stay out, forbidden plates too.
place="pvp" fire("QUEST_LOG_UPDATE") flush() assert(not next(UI.nameplateQuestPlates))
place="none" plates.nameplate5.forbidden=true fire("QUEST_LOG_UPDATE") flush()
assert(not at("nameplate5") and at("nameplate6")=="1 / 6")
print("Forever: quest counts at every matching nameplate OK")
