-- Loaded by test_bootstrap after TOC registration. Only synthetic frames
-- and values: no profiles, saved settings, chat, macros, guide or client.
local env, ui, listeners, widget = ...
local function deliver(path, event, ...)
    local found = 0
    for _, f in ipairs(listeners) do
        if f.events[event] and f.handler and debug.getinfo(f.handler,"S").source:find(path,1,true) then
            found = found + 1
            f.handler(f,event,...)
        end
    end
    assert(found == 1, path.." listener for "..event.." missing or duplicated")
end
local function equal(a,b)
    assert(a and b)
    for i=1,4 do assert(a[i]==b[i],"different HUD material") end
end
-- What the player sees of a flat texture: its colour, weakened by the alpha of the texture.
local function seen(texture,color)
    local c=texture.color
    equal({c[1],c[2],c[3],(c[4] or 1)*(texture.a or 1)},color)
end
local function visible(texture) return texture.shown and (texture.a or 1)>0 end

local combat=false
-- The client refuses changes to a protected button and its regions in combat.
local function outOfCombat() return not combat end
local function paintable(kind)
    local f = widget(kind)
    f.regions = {}
    function f:CreateTexture(_,layer,_,priority)
        local t = widget("Texture")
        t.layer, t.priority, t.points = layer, priority, {}
        t.CanChangeProtectedState = outOfCombat
        local function calm() assert(not (combat and f.guarded),"texture of a protected button changed in combat") end
        function t:SetColorTexture(...) calm(); self.color={...} end
        function t:SetAlpha(v) self.a=v end
        function t:SetPoint(...) calm(); self.points[#self.points+1]={...} end
        function t:ClearAllPoints() calm(); self.points={} end
        function t:SetWidth(w) calm(); self.w=w end
        function t:SetSize(w,h) calm(); self.w,self.h=w,h end
        self.regions[#self.regions+1] = t
        return t
    end
    function f:SetPoint(...) self.point={...} end
    function f:SetSize(w,h) self.w,self.h=w,h end
    function f:GetWidth() return self.w or 1920 end
    function f:SetFrameLevel(v) self.level=v end
    function f:EnableMouse(v) self.mouse=v end
    function f:SetValue(v) self.value=v end
    function f:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
    function f:SetStatusBarTexture(v) self.material=v end
    function f:SetStatusBarColor(...) self.tint={...} end
    function f:CreateMaskTexture() self.mask=true; return widget("Mask") end
    return f
end
env.CreateFrame=function(kind,_,parent)
    local f=paintable(kind)
    f.parent=parent
    return f
end
local pending={}
env.C_Timer.After=function(_,fn) pending[#pending+1]=fn end
local function dispatch(path,event,...)
    pending={}
    deliver(path,event,...)
    local jobs=pending
    pending={}
    for _,fn in ipairs(jobs) do fn() end
end
env.InCombatLockdown=function() return combat end
env.GetPhysicalScreenSize=function() return 3440,1440 end
env.UIParent.GetWidth=function() return 3440 end
env.UIParent.GetHeight=function() return 1440 end
local value = {}
env.issecretvalue=function(v) return v==value end
env.UnitClass=function() return "Monk","MONK" end
env.UnitPowerType=function() return 3,"ENERGY" end
env.Enum.PowerType={Energy=3,ComboPoints=4,Chi=12}
env.PowerBarColor.ENERGY={r=1,g=1,b=0}
env.RAID_CLASS_COLORS.MONK={r=0,g=1,b=.59}
env.UnitHealthMax=function() return 1000 end
env.UnitHealth=function() return 520 end
env.UnitPowerMax=function() return 100 end
env.UnitPower=function() return 76 end
local stagger=0
env.UnitStagger=function() return stagger end

local buttons,occupied={},{}
-- Same distribution as the supplied gameplay capture: 11 of 30 central
-- actions and 1 of 12 in the side row. The actual actions remain unknown.
for row,prefix in ipairs({"ActionButton","MultiBarBottomLeftButton","MultiBarBottomRightButton","MultiBarRightButton"}) do
    local mask=({"1011100000","1101111000","1000000000","000000000001"})[row]
    for n=1,#mask do
        local slot=paintable("Button")
        slot.guarded=true
        slot.action=#buttons+1
        slot.icon=widget("Texture")
        slot.HotKey=widget("FontString")
        slot.HotKey.GetStringWidth=function() return slot.action==2 and 12 or 0 end
        slot.HotKey.GetStringHeight=function() return 13 end
        slot.GetWidth=function() return 40 end
        slot.GetHeight=function() return 40 end
        slot.IsProtected=function() return true end
        slot.CanChangeProtectedState=outOfCombat
        local function noChange() slot.changed=true; error("button mutation") end
        for _,method in ipairs({"SetPoint","SetSize","SetParent","Show","Hide","SetAlpha","SetAttribute",
            "RegisterForClicks","EnableMouse","SetScript"}) do slot[method]=noChange end
        env[prefix..n]=slot
        buttons[#buttons+1]=slot
        occupied[#buttons]=mask:sub(n,n)=="1"
    end
end
env.HasAction=function(id) return occupied[id] end
local tracker,section=paintable("Frame"),paintable("Frame")
tracker.Header,section.Header=paintable("Frame"),paintable("Frame")
local dungeon=paintable("Frame")
dungeon.Header=paintable("Frame")
dungeon.GetLeft=function() return 1900 end
dungeon.Header.GetLeft=function() return 1920 end
dungeon.GetHeight=function() return 158 end
dungeon.SetPoint=function() error("do not move the scenario") end
env.ScenarioObjectiveTracker=dungeon
tracker.modules={section,dungeon}
local buff=paintable("Frame")
buff.Icon=widget("Texture")
buff.Icon.GetWidth=function() return 30 end
buff.Duration=widget("FontString")
buff.Duration.SetJustifyH=function(_,v) buff.align=v end
buff.Duration.GetText=function() error("no timer values") end
buff.Count=false
env.BuffFrame=widget("Frame")
env.BuffFrame.auraFrames={buff}
local height=72
section.GetHeight=function() return height end
env.ObjectiveTrackerFrame=tracker
local editing=false
env.EditModeManagerFrame={IsShown=function() return editing end,IsForbidden=function() return false end}
local hud="Retail/Modules/HUD/Core.lua"
local skin="Retail/Modules/Kompakt/Skin.lua"
local welcome="Retail/Modules/Setup/Welcome.lua"
ui.ApplySetupLayout=function() error("setup must never be applied") end
local positions=env.NoRushFlowDB.Retail.ui.positions
positions.minimap={x=3050,y=220}
env.NoRushFlowDB.Retail.ui.rightEdge046=true
local keep=positions.minimap
-- The real login handler creates the full HUD and applies its layout.
deliver(hud,"PLAYER_LOGIN")
assert(ui.started and ui.player and ui.target and ui.classPower)
local k=ui.Kompakt
local colors=k.pal
assert(positions.minimap==keep and keep.x==3050 and keep.y==220)
assert(#buttons==42 and #k.skinErrors==0,table.concat(k.skinErrors,", "))
local count=0
for n,b in ipairs(buttons) do
    assert(not b.changed and b.action==n and #b.regions==(n==2 and 6 or 5))
    seen(b.regions[1],occupied[n] and colors.slot or colors.vacant)
    for j=2,5 do seen(b.regions[j],occupied[n] and colors.rim or colors.vacantRim) end
    if not occupied[n] then count=count+1 end
end
assert(count==30 and colors.vacant[4] <= .25 and colors.vacantRim[4] < .3)
local empty,tag=buttons[2].regions[1],buttons[2].regions[6]
assert(visible(tag) and tag.w==17 and tag.h==15)
equal(tag.color,colors.plate)
dispatch(skin,"ACTIONBAR_SHOWGRID")
seen(empty,colors.slotGrid)
assert(visible(tag) and colors.slotGrid[4]>=.85)
seen(buttons[1].regions[1],colors.slot)
dispatch(skin,"ACTIONBAR_HIDEGRID")
seen(empty,colors.vacant)
editing=true
dispatch(skin,"EDIT_MODE_LAYOUTS_UPDATED")
seen(empty,colors.slotGrid)
editing=false
dispatch(skin,"EDIT_MODE_LAYOUTS_UPDATED")
seen(empty,colors.vacant)
occupied[2]=true
combat=true
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.slot)
assert(not visible(tag))
-- Changing form swaps the page: slots 1, 3 and 4 become empty, 2 becomes filled, and back. The surfaces
-- follow in the event itself (no delayed pass), in and out of combat, with nothing but alpha in combat.
local function page(cat)
    occupied[1],occupied[3],occupied[4],occupied[2]=not cat,not cat,not cat,cat
    pending={}
    deliver(skin,"UPDATE_BONUS_ACTIONBAR")
    for n=1,4 do
        seen(buttons[n].regions[1],occupied[n] and colors.slot or colors.vacant)
        seen(buttons[n].regions[2],occupied[n] and colors.rim or colors.vacantRim)
    end
    assert(visible(tag)==not cat)
    local jobs=pending
    pending={}
    for _,fn in ipairs(jobs) do fn() end
end
page(true); page(false); page(true)
-- Blizzard names every button that took over another action, without any page event.
occupied[2]=false
env.EventRegistry:TriggerEvent("ActionButton.OnActionChanged",buttons[2])
seen(empty,colors.vacant)
occupied[2]=true
env.EventRegistry:TriggerEvent("ActionButton.OnActionChanged",buttons[2])
seen(empty,colors.slot)
env.EventRegistry:TriggerEvent("ActionButton.OnActionChanged",paintable("Button"))
combat=false
page(false); page(true)
dispatch(skin,"PLAYER_REGEN_ENABLED")
seen(empty,colors.slot)
assert(not visible(tag))
occupied[2]=false
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.vacant)
assert(visible(tag))
buttons[2].HotKey:Hide()
dispatch(skin,"UPDATE_BINDINGS")
assert(not visible(tag))
buttons[2].HotKey:Show()
dispatch(skin,"UPDATE_BINDINGS")
assert(visible(tag))
buttons[2].action=value
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.slot)
buttons[2].action=2
local has=env.HasAction
env.HasAction=nil
buttons[2].icon:Hide()
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.vacant)
env.HasAction=function() return value end
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.slot)
env.HasAction=function() error("restricted") end
dispatch(skin,"ACTIONBAR_SLOT_CHANGED",2)
seen(empty,colors.slot)
env.HasAction=has
buttons[2].icon:Show()
assert(#tracker.regions==0 and #tracker.Header.regions==5 and #section.regions==4)
assert(#section.Header.regions==2)
assert(dungeon.regions[1].points[1][4]==20 and #dungeon.regions==4)
dungeon.Header.GetLeft=function() return 1900 end
dispatch(skin,"SCENARIO_UPDATE")
assert(dungeon.regions[1].points[1][4]==0 and #dungeon.regions==4)
assert(buff.align=="CENTER" and buff.regions[5].w==30 and buff.regions[5].shown)
buff.Duration:Hide()
dispatch(skin,"UNIT_AURA","player")
assert(not buff.regions[5].shown and #buff.regions==5)
assert(ui.clockButton.regions[1].w==54 and ui.clockButton.regions[1].h==20)
equal(tracker.Header.regions[1].color,colors.header)
equal(section.Header.regions[1].color,colors.section)
assert(section.regions[1].points[1][5]==6 and section.regions[1].points[2][5]==-4)
height=0
dispatch(skin,"QUEST_LOG_UPDATE")
for _,part in ipairs(section.regions) do assert(not part.shown) end
height=72
dispatch(skin,"QUEST_LOG_UPDATE")
for _,part in ipairs(section.regions) do assert(part.shown) end
assert(ui.mapBorder.mouse==false and ui.mapBorder.level==env.Minimap:GetFrameLevel()+1)
assert(#ui.mapBorder.regions==8 and #ui.header.regions==5 and #ui.clockButton.regions==5)
assert(ui.clockButton.w==64 and ui.clockButton.h==22 and ui.header.regions[1].w==120)
ui.info.GetStringWidth=function() return 240 end
ui.header.scripts.OnEvent()
assert(ui.header.regions[1].w==186)
-- The live-approved primary/HP display is a separate pair of meters.
local player=ui.player
assert(player.health.value==520 and player.health.maximum==1000)
assert(player.power.value==76 and player.power.maximum==100 and player.power.h==2)
assert(player.power.tint[1]==1 and player.power.tint[2]==1 and player.power.tint[3]==0)
local holder=ui.classPower
local seg=holder.segments[1]
assert(holder.mode=="stagger" and holder.count==1 and holder.w==player.w and holder.w==360 and holder.h==5)
assert(holder.point[1]=="BOTTOMLEFT" and holder.point[2]==ui.player and holder.point[3]=="TOPLEFT")
assert(holder.point[4]==0 and holder.point[5]==0)
assert(seg.w==player.w and seg.h==5 and not seg.mask and seg.material==ui.Style.WHITE)
assert(seg.value==0 and seg.maximum==1000 and seg.tint[1]==.35 and seg.tint[2]==.8 and seg.tint[3]==.3)
equal(seg.regions[1].color,colors.gauge)
for i=2,5 do equal(seg.regions[i].color,colors.rim) end
for _,v in ipairs({180,600,1000,value,0}) do
    stagger=v
    holder.scripts.OnEvent(holder,"UNIT_HEALTH","player")
    assert(seg.value==v and seg.maximum==1000 and #seg.regions==5)
    assert(player.power.value==76 and player.health.value==520)
end
local originalSpec=env.C_SpecializationInfo.GetSpecialization
env.C_SpecializationInfo.GetSpecialization=function() return 3 end
env.PowerBarColor[12]={r=.4,g=.5,b=1}
holder.Poll()
assert(holder.mode=="points" and holder.h==10 and holder.w==148 and seg.h==8 and seg.tint[3]==1)
env.C_SpecializationInfo.GetSpecialization=function() return 2 end
holder.Poll()
assert(not holder.shown)
env.C_SpecializationInfo.GetSpecialization=originalSpec
holder.Poll()
assert(holder.shown and holder.mode=="stagger" and seg.w==player.w and seg.h==5 and seg.tint[3]==.3)
assert(player.health.value==520 and player.power.value==76)
ui.ApplyLayout()
k.StyleLayout()
assert(#ui.mapBorder.regions==8 and #ui.header.regions==5 and #section.regions==4)
for n,b in ipairs(buttons) do assert(not b.changed and b.action==n and #b.regions==(n==2 and 6 or 5)) end
assert(#k.skinErrors==0,table.concat(k.skinErrors,", "))
-- Real XP event, summary and mouse entry. Compare all three layers.
do
    local original=env.CreateFrame
    local xp
    env.CreateFrame=function(kind,name,parent)
        local f=original(kind,name,parent)
        if name=="NoRushFlowXPBar" then xp=f end
        return f
    end
    env.UnitLevel=function() return 80 end
    env.UnitXP=function() return 100 end
    env.UnitXPMax=function() return 1000 end
    env.GetXPExhaustion=function() return 300 end
    env.C_QuestLog=nil
    local tip=widget("GameTooltip")
    env.GameTooltip=tip
    dispatch("Retail/Modules/XPBar.lua","PLAYER_ENTERING_WORLD")
    assert(xp and xp.xp.value==100 and xp.rested.value==400 and xp.quests.value==100)
    assert(xp.text.label:find("10.0 %%") and #xp.ticks==19 and xp.label.w==120)
    assert(xp.ticks[1].color[4]==.28 and xp.spark.w==1)
    local lines=0
    function tip:AddDoubleLine() lines=lines+1 end
    xp.scripts.OnEnter(xp)
    assert(lines==4)
    xp.scripts.OnLeave(xp)
    assert(not tip.shown)
    env.IsPlayerAtEffectiveMaxLevel=function() return true end
    dispatch("Retail/Modules/XPBar.lua","PLAYER_LEVEL_UP")
    assert(not xp.shown)
    env.CreateFrame=original
end
-- No setup application here. Distinguish prompt-on-login, same-version,
-- deferred combat and explicit user opening through the real slash command.
local character=ui.GetCharacterSettings()
character.welcomeVersion=nil
dispatch(welcome,"PLAYER_LOGIN")
assert(ui.welcome and ui.welcome.shown and character.welcomeVersion==nil,"offered to a new character")
ui.welcome.closeButton.scripts.OnClick()
assert(not ui.welcome.shown and character.welcomeVersion==ui.RELEASE)
dispatch(welcome,"PLAYER_LOGIN")
dispatch(welcome,"PLAYER_REGEN_ENABLED")
assert(not ui.welcome.shown)
character.welcomeVersion="old"
dispatch(welcome,"PLAYER_LOGIN")
dispatch(welcome,"PLAYER_REGEN_ENABLED")
assert(not ui.welcome.shown,"no window after an update")
env.SlashCmdList.NORUSHFLOW("setup")
assert(ui.welcome.shown and positions.minimap==keep)
print("Retail HUD 120107: TOC login, 42 buttons, tracker, map, stagger, setup trigger paths OK")
