-- Lua-only regression test. The optional argument points to an installed viewer;
-- check the four styles and native display states. No guide or profile is loaded.
local unpack = unpack or table.unpack
local function noop() end
local function widget()
    local f = {shown=true, scripts={}, alpha=1, wheel=false, mouse=false}
    function f:IsShown() return self.shown end
    function f:SetParent(v) self.parent=v end
    function f:SetEnabled(value) self.enabled=value end
    function f:IsEnabled() return self.enabled~=false end
    f.IsVisible = f.IsShown
    function f:Show()
        assert(not self.protected and not self.forbidden)
        if self.shown then return end
        self.shown=true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function f:Hide()
        assert(not self.protected and not self.forbidden)
        if not self.shown then return end
        self.shown=false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function f:SetShown(on) if on then self:Show() else self:Hide() end end
    function f:SetScript(name,fn) self.scripts[name]=fn end
    f.HookScript=f.SetScript
    function f:IsProtected() return self.protected or false end
    function f:IsForbidden() return self.forbidden or false end
    function f:GetFrameStrata() return self.strata or "MEDIUM" end
    function f:SetFrameStrata(v) self.strata=v end
    function f:GetFrameLevel() return self.level or 2 end
    function f:SetFrameLevel(v) self.level=v end
    function f:GetWidth() return self.width or 50 end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:IsMouseEnabled() return self.mouse end
    function f:IsMouseWheelEnabled() return self.wheel end
    function f:EnableMouse(v) self.mouse=v end
    function f:EnableMouseWheel(v) self.wheel=v end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha=a end
    function f:GetRegions() return self.region end
    function f:GetChildren() return unpack(self.children or {}) end
    function f:IsObjectType(k) return k=="Texture" end
    function f:GetStringHeight() return self.text and #self.text > 200 and 151 or 19 end
    function f:SetText(s) self.text=s end
    function f:GetText() return self.text end
    function f:SetFont(file) self.file=file end
    function f:GetFont() return self.file end
    function f:GetTop() return 750 end
    function f:GetHeight() return self.height or 1080 end
    function f:GetEffectiveScale() return (self.parent and self.parent:GetEffectiveScale() or 1) * (self.scale or 1) end
    function f:GetScale() return self.scale or 1 end
    function f:SetScale(s) self.scale=s end
    function f:GetNumPoints() return self.point and 1 or 0 end
    function f:GetPoint() return unpack(self.point) end
    function f:SetRotation(angle) self.angle=angle end
    f.SetTexture, f.SetVertexColor = noop, noop
    function f:SetPoint(...) self.point={...} end
    f.CreateTexture, f.CreateFontString = widget, widget
    for _,k in ipairs({"SetWidth","SetWordWrap","SetTextColor","SetJustifyH","ClearAllPoints","SetShadowColor",
        "SetShadowOffset","SetClampedToScreen","SetHeight","SetMaxLines","RegisterForDrag","SetAllPoints","SetColorTexture","RegisterEvent","RegisterForClicks"}) do
        f[k]=noop
    end
    return f
end

local combat, skinLoaded, separate, card, event, secret = false, false, false, nil, nil, {}
local env=setmetatable({UIParent=(function() local r=widget() r.width=1920 return r end)(),unpack=unpack,GetLocale=function() return "deDE" end,
    InCombatLockdown=function() return combat end, CreateFont=widget,
    C_AddOns={IsAddOnLoaded=function(id) return id=="ZygorForeverSkin" and separate end},
    C_Timer={After=function(_, fn) fn() end}}, {__index=_G})
env._G=env
function env.CreateFrame(kind, name, parent, template)
    local f=widget()
    if name=="NoRushFlowForeverHearth" then
        assert(not combat and not env.hearth and parent==env.UIParent and template=="SecureActionButtonTemplate")
        env.hearth=f
        f.GetHighlightTexture=widget
        function f:CreateTexture()
            local tex=widget()
            tex.SetHeight,tex.SetTexCoord=noop,noop
            return tex
        end
        function f:SetAttribute(key,value) assert(not combat);self[key]=value end
        function f:RegisterForClicks(...) self.clicks=table.concat({...},",") end
        function f:SetPoint(...) assert(not combat);self.point={...} end
    elseif kind=="Cooldown" then
        assert(parent==env.hearth and template=="CooldownFrameTemplate")
        function f:SetCooldown(start,duration) self.start,self.duration=start,duration end
    elseif name=="NoRushFlowForeverGuide" then
        card=f
        function f:SetSize(width,height) self.width,self.height=width,height end
        function f:GetHeight() return self.height end
        function f:GetLeft() return self.point[4] end
        function f:GetTop() return 1080+self.point[5] end
    elseif name then
        env[name]=f
        f.parent=parent
    elseif kind=="Button" and parent==env.UIParent then
        env.questPanel=f
    elseif not event and kind=="Frame" and not parent then event=f end
    return f
end
function env.RegisterStateDriver(b,state,rule)
    assert(not combat and state=="visibility" and rule=="[combat] hide; show")
    b.driver=true
    b:Show()
end
function env.UnregisterStateDriver(b,state)
    assert(not combat and state=="visibility")
    b.driver=false
end
env.GameTooltip={IsOwned=function() return false end}
env.C_Item={GetItemInfoInstant=function(id) assert(id==6948);return id,nil,nil,nil,134414 end}
env.C_Container={GetItemCooldown=function(id) assert(id==6948);return 0,0 end}
function env.hooksecurefunc(obj,k,fn)
    local orig=assert(obj[k])
    obj[k]=function(...) orig(...);fn(...) end
end
local function run(path,...)
    local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    chunk(...)
end
-- NRF_AXIS: the shared left edge of the look (zentrale #42). LIST is the place of the quest list, whose surface begins 6 further in.
local EDGE=tonumber(os.getenv("NRF_AXIS")) or 36
local LIST=os.getenv("NRF_AXIS") and EDGE-6 or 36
local db,UI={}, {Public=function(value) return value~=secret end,AXIS=tonumber(os.getenv("NRF_AXIS"))}
local Project={client="Forever"}
function Project.Register(client,component,loader)
    assert(client=="Forever" or client=="Both")
    if component=="UI" then loader("NoRushFlow", UI, {account={ui=db}}) end
end
function Project.Inline(_,en) return en end
for _,file in ipairs({"Menu/Style","Menu/Design","HUD/Style"}) do run("Forever/Modules/"..file..".lua","NoRushFlow",Project) end
for _,file in ipairs({"GuideBar","GuideGoals","GuideCard","GuideArrow"}) do run("Shared/Modules/"..file..".lua","NoRushFlow",Project) end
for _,file in ipairs({"HUD/GuideTheme","HUD/Quests","HUD/GuideNavigation","HUD/Guide"}) do
    run("Forever/Modules/"..file..".lua","NoRushFlow",Project)
end
-- Stand-in for Shared/Modules/GuideChoice.lua: another guide chosen or not (zentrale #72).
local other, changed=false,nil
Project.GuideChoice={UsesZygor=function() return not other end,OnChange=function(fn) changed=fn end,
    Set=function(id) other=id~="zygor" changed() return true end}
UI.StartGuide()
assert(not card)
local shift=false
env.IsShiftKeyDown=function() return shift end
local name="ZygorGuidesViewerForever"
local z={IsForever=true,name=name,CurrentStep={},CurrentGuide={},Font="before",FontBold="before-bold",
    db={profile={enable_viewer=true,showcountsteps=2}},DoUpdateFrame=noop}
local styles={}
if arg[1] then
    z.UI={SkinData=noop}
    z.DIR="Interface\\AddOns\\"..name
    z.SKINSDIR="Interface\\AddOns\\"..name.."\\Skins\\"
    z.F={HTMLColor=function(s)
        return tonumber(s:sub(2,3),16)/255,tonumber(s:sub(4,5),16)/255,tonumber(s:sub(6,7),16)/255,1
    end}
    run(arg[1].."/Skins.lua",name,z)
    local skin=z.Skins:AddSkin("default","Default")
    for _,dir in ipairs({"Starlight","Starlight-glass","Stealth","Stealth-glass"}) do
        run(arg[1].."/Skins/Default/"..dir.."/Style.lua",name,z)
        styles[#styles+1]=assert(skin:GetStyle(dir:lower()))
    end
    skinLoaded=true
else
    z.Skins={GetSkin=function() return {GetStyle=function(_,id)
        local entry={id=id,WindowBackdropColor="original"}
        styles[#styles+1]=entry
        return entry
    end} end}
end
local before=skinLoaded and styles[1].WindowBackdropColor or "original"
env.ZGV=z
local function fire(e,n)
    event.scripts.OnEvent(event,e,n)
    if e=="PLAYER_REGEN_ENABLED" then event.scripts.OnUpdate(event,.016) end
end
fire("ADDON_LOADED",name)
assert(not card and #styles==4)
for _,s in ipairs(styles) do assert(s.WindowBackdropColor==Project.GuideStyle.Color.background) end
assert(z.Font:find("Inter",1,true))
local viewer=widget()
local controls={}
for _,k in ipairs({"TitleBar","MenuSettingsButton","TabContainer","Toolbar","ProgressBar","Scroll","DefaultStateButton"}) do
    controls[k]=widget()
end
controls.DefaultStateButton:Hide()
viewer.Controls=controls
viewer.Border=widget()
viewer.Border.Back=widget()
viewer.Border.region=widget()
viewer.Border.region.alpha=.7
viewer.wheel,viewer.Border.mouse=true,true
viewer.specialstate="normal"
viewer.ResizerLeft,viewer.ThinFlash=widget(),widget()
viewer.ThinFlash:Hide()
viewer.ShowSpecialState=function(self)
    local normal=self.specialstate=="normal"
    controls.DefaultStateButton:SetShown(not normal)
    for _,k in ipairs({"MenuSettingsButton","TabContainer","Toolbar","ProgressBar","Scroll"}) do
        controls[k]:SetShown(normal)
    end
    self.Border.Back:Show()
end
if skinLoaded then
    z.UIFrameFade, z.L, z.CFG = {}, {}, {LINES_PER_STEP=20}
    z.ActionBar, z.BugReport = {}, {GuideRating={HideRatingWidgets=noop}}
    controls.StepContainer=widget()
    run(arg[1].."/Skins/Default/ViewerFrame.lua",name,z)
    viewer.ShowSpecialState=assert(env.ZGV_DefaultSkin_Frame_Mixin.ShowSpecialState)
end
viewer.ApplySkin=noop
local function line(action,text)
    local l=widget()
    l.goal={action=action,questid=3,objnum=1}
    l.label=widget()
    l.label:SetText(text)
    return l
end
local task=line("kill","|cff00aaaaTest|r 3/7")
local route=line("goto","Ort")
local row=widget()
row.step,row.lines=z.CurrentStep,{task,route}
viewer.stepframes={row}
z.Frame=viewer
z:DoUpdateFrame()
local function compact()
    assert(card and card.shown and viewer.shown and not controls.TitleBar.shown and not controls.Scroll.shown,UI.GuideStatus())
    assert(not viewer.Border.mouse and not viewer.wheel and not viewer.ResizerLeft.shown and viewer.Border.region.alpha==0)
end
-- A click on the card, or on the way back while Zygor's own window is open.
local function press(mouse)
    local back=env.NoRushFlowForeverGuideBack
    if back and back.shown then assert(not card.shown) back.scripts.OnClick(back,"LeftButton")
    else card.scripts.OnClick(card,mouse) end
end
local function zygor()
    local back=env.NoRushFlowForeverGuideBack
    assert(back.shown and back.label.text=="‹ Kompakt" and back.point[2]==viewer and controls.Scroll.shown and controls.TitleBar.shown and not card.shown)
    return back
end
local function settle() for _=1,6 do event.scripts.OnUpdate(event,.2) end end
local function original()
    assert(not card.shown and controls.TitleBar.shown and controls.Scroll.shown and viewer.wheel)
    assert(viewer.Border.mouse and viewer.Border.region.alpha==.7 and viewer.ResizerLeft.shown)
end
compact()
-- Another guide chosen: Zygor's own window comes back untouched. "zygor on" chooses Zygor again.
Project.GuideChoice.Set("rxp");original()
UI.ToggleGuide();original()
assert(other and db.compactGuide==nil)
UI.SetGuideMode(true)
assert(not other)
compact()
db.compactGuide=nil
shift=true
press("LeftButton")
assert(zygor().point[1]=="BOTTOMLEFT")
shift=false
viewer.GetTop=function() return 1079 end
viewer:ShowSpecialState()
assert(zygor().point[1]=="TOPLEFT" and zygor().point[3]=="BOTTOMLEFT")
press("LeftButton");compact()
assert(card.point[2]==env.UIParent)
-- Missing rows: a short wait with the last text, then the original, and back by itself without another callback.
viewer.stepframes={}
viewer:ShowSpecialState();compact()
settle();original()
viewer.stepframes={row}
settle();compact()
-- Zentrale #28, login: Zygor draws the first step while it is still loading and paused. Nothing follows afterwards.
z.loading,z.pause="Cleaning up...",true
UI.SetGuideMode(false);UI.SetGuideMode(true);original()
z:DoUpdateFrame();original()
z.loading=nil
settle();compact()
z.pause=nil
settle();compact()
controls.Toolbar:Show();controls.Scroll:Show();z:DoUpdateFrame();compact()
assert(not controls.Toolbar.shown)
function z:SetVisible(_,on)
    self.Frame:SetShown(on)
    self.db.profile.enable_viewer=on
    if self.ActionBar and self.ActionBar.Frame then self.ActionBar.Frame:SetShown(on) end
end
z:SetVisible(nil,false)
assert(not card.shown)
UI.SetGuideMode(true);compact()
assert(z.db.profile.enable_viewer)
assert(card.title.text=="Test |cffffda8b3/7|r" and card.detail.text=="Ort" and card.title.file==z.Font)
viewer:ShowSpecialState()
viewer.ThinFlash:Show()
assert(not viewer.ThinFlash.shown)
compact()
press()
zygor()
press()
compact()
-- Native previous/next can pause on a completed step and render rows late.
local nextStep=z.CurrentStep
local previous=widget()
previous.step,previous.lines={}, {line("kill","Wolf 7/7")}
previous.lines[1].goal.status="complete"
shift=true;press("LeftButton");shift=false
function z:PreviousStep(fast,forced)
    assert(forced)
    self.pause,self.CurrentStep,viewer.stepframes=not fast,previous.step,{previous}
    viewer:ShowSpecialState();self:DoUpdateFrame()
end
function z:SkipStep(fast,_,forced)
    assert(forced)
    self.pause,self.CurrentStep=not fast,nextStep
    self:DoUpdateFrame()
end
env.IsControlKeyDown=function() return false end
local mixin=env.ZGV_DefaultSkin_Frame_Mixin
controls.PrevButton,controls.NextButton=widget(),widget()
viewer.PrevButton_OnClick=mixin and mixin.PrevButton_OnClick or function(_,mouse)
    z:PreviousStep(mouse=="RightButton",true)
end
viewer.NextButton_OnClick=mixin and mixin.NextButton_OnClick or function(_,mouse)
    z:SkipStep(mouse=="RightButton",false,true)
end
previous.step.num,nextStep.num=1,2
if skinLoaded then mixin.PrevButton_OnClick(viewer,"LeftButton") else z:PreviousStep(false,true) end
zygor()
press("LeftButton");compact()
assert(z.pause and card.title.text:find("Wolf") and card.detail.text=="Erledigt")
if skinLoaded then mixin.NextButton_OnClick(viewer,"LeftButton") else z:SkipStep(false,false,true) end
compact();settle();original()
viewer.stepframes={row}
z:DoUpdateFrame();compact()
assert(z.pause and card.title.text:find("Test"))
local prev,forward=assert(env.NoRushFlowForeverPrevButton),assert(env.NoRushFlowForeverNextButton)
-- The steps are part of the card's head line. No bar of their own.
local nav=prev.parent
assert(nav==card and card.number.text=="2" and forward.parent==card and card.point[4]==EDGE)
local function click(b,mouse) b.scripts.OnClick(b,mouse or "LeftButton") end
click(prev);compact()
assert(card.number.text=="1" and z.CurrentStep==previous.step and z.pause)
assert(card.detail.text=="Erledigt")
controls.NextButton:SetEnabled(false);event.scripts.OnUpdate(event,.2)
assert(not forward:IsEnabled())
click(forward)
assert(z.CurrentStep==previous.step)
controls.NextButton:SetEnabled(true);event.scripts.OnUpdate(event,.2)
assert(forward:IsEnabled())
click(forward)
compact();assert(z.CurrentStep==nextStep)
viewer.stepframes={row};z:DoUpdateFrame();compact()
assert(card.number.text=="2")
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(card.shown and not prev:IsEnabled() and not forward:IsEnabled())
click(prev)
assert(z.CurrentStep==nextStep)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(prev:IsEnabled() and forward:IsEnabled())
-- The visible way to Zygor's own window, the same button as on Retail, and the right click that existed before.
assert(card.details.label.text=="Zygor" and card.quests.label.text=="Quests")
click(card.details);zygor();press();compact()
press("RightButton");zygor();press("LeftButton");compact()
click(card.fold);assert(card.shown and card.height==30 and not card.title.shown)
click(card.fold);compact();assert(card.height>30 and card.title.shown)
click(prev);compact()
assert(z.CurrentStep==previous.step and card.number.text=="1")
click(forward,"RightButton")
assert(z.CurrentStep==nextStep and not z.pause)
viewer.stepframes={row};z:DoUpdateFrame();compact()
z.pause=false; viewer:ShowSpecialState(); compact()
viewer.specialstate="select"; viewer:ShowSpecialState()
assert(not card.shown and not controls.Scroll.shown and controls.DefaultStateButton.shown)
viewer.specialstate="normal"; viewer:ShowSpecialState(); compact()
viewer:Hide()
assert(not card.shown and viewer.Border.mouse)
viewer:Show(); compact()
for _,key in ipairs({"useitem","macrosrc","castspellid","extraaction","buttonicon","loadguide","script","petaction"}) do
    task.goal[key]=true; viewer:ShowSpecialState(); compact(); task.goal[key]=nil
end
for _,value in ipairs({"|Hitem:1|hX",string.rep("A",250)}) do
    task.label.text=value;viewer:ShowSpecialState();compact()
end
row.lines={task};task.label.text=secret;viewer:ShowSpecialState();original()
task.label.text="";viewer:ShowSpecialState();settle();original()
task.label.text="Test 4/7"
row.lines={task,line("get","Y")}; viewer:ShowSpecialState();compact()
assert(card.title.text:match("^Test "))
task.goal.status="complete";viewer:ShowSpecialState();compact()
assert(card.title.text=="Y")
task.goal.status=nil
row.lines={line("talk","NPC"),line("turnin","Done")}; viewer:ShowSpecialState();compact()
assert(card.title.text=="Done" and card.detail.text=="NPC")
row.lines={task}
row.is_sticky=true;viewer:ShowSpecialState();compact()
row.is_sticky=nil

-- Reproduce the Goldshire screenshot with a live conversation, its tip,
-- a delivery, two parallel groups and a future row. Never open guide files.
local npc=line("talk","Talk to |cff88ff88Maybell Maclure|r")
local tip=line("info","Inside the building.")
tip.goal,tip.tipgoal=nil,npc.goal
local turnin=line("turnin","Turn in |cff9955ff'The Escape'|r")
local function extra(...)
    local r=widget()
    r.step,r.lines,r.is_sticky={},{...},true
    return r
end
local boars=extra(line("kill","Stonetusk Boars"),line("get","Vials (0/6)"))
local flowers=extra(line("click","Duskweed"),line("get","Petals (0/18)"))
local future=extra(line("use","Later"))
future.is_sticky=false
row.lines={npc,tip,turnin}
viewer.stepframes={boars,row,flowers,future}
local tracker,bar,ctrl,arrow=widget(),widget(),widget(),widget()
env.ObjectiveTrackerFrame=tracker
tracker.parent=env.UIParent
function tracker:GetParent() return self.parent end
function tracker:SetParent(parent) assert(not combat);self.parent=parent end
function tracker:IsVisible() return self.shown and self.parent.shown end
z.ActionBar={Frame=bar,Active=true,ReanchorButtons=noop}
ctrl:SetPoint("TOP",env.UIParent,"TOP",0,-120)
ctrl.scale=1.25
arrow.parent,arrow.scale,arrow.protected=ctrl,.8,true
arrow.arrow,arrow.title,arrow.desc,arrow.special=widget(),widget(),widget(),widget()
arrow.arrow.arr,arrow.arrow.arrspecular=widget(),widget()
arrow.arrow.arr.SetSpriteNum=noop
arrow.arrow.arrspecular.alpha=.7
arrow.desc.alpha=.8
local icons={}
function arrow.arrow:CreateTexture()
    icons[#icons+1]=widget()
    return icons[#icons]
end
arrow.waypoint={type="way",goal=turnin.goal}
z.Pointer={ArrowFrameCtrl=ctrl,ArrowFrame=arrow,current_waypoint=arrow.waypoint}
if skinLoaded then
    -- Real native formatting, real rotation updates and real ShowSpecialState.
    env.LibRover={}
    env.CreateFromMixins=function(mixin) return setmetatable({},{__index=mixin}) end
    env.math=setmetatable({round=function(n) return math.floor(n+.5) end},{__index=math})
    env.max,env.min,env.floor=math.max,math.min,math.floor
    z.FormatDistance=function(n) return n.." m" end
    z.gradient3=function() return 1,1,1 end
    run(arg[1].."/Arrows/Arrows.lua",name,z)
    run(arg[1].."/Arrows/ArrowSkin.lua",name,z)
    arrow.options={}
    setmetatable(arrow,{__index=env.ZygorGuidesViewerFrame_ArrowSkin_Mixin})
else
    function arrow:ShowText(_,dist,eta,status)
        self.desc:SetText("|cffff8844"..dist.." m|r  "..eta..(status and "|n"..status or ""))
    end
    arrow.ShowTraveling,arrow.ShowSpecial=noop,noop
end
local function move(dist,status)
    arrow:ShowText("Turn in 'The Escape'",dist,"1:21",status)
    event.scripts.OnUpdate(event,.2)
end
env.EditModeManagerFrame=widget()
env.EditModeManagerFrame:Hide()
-- Zentrale #28: the arrow with target and distance stands right of the card, on screen coordinates.
local function side() return env.NoRushFlowGuideArrowText end
local function docked(size)
    assert(ctrl.point[1]=="CENTER" and ctrl.point[2]==env.UIParent and ctrl.point[3]=="BOTTOMLEFT",UI.GuideStatus())
    assert(math.abs(ctrl.point[4]*ctrl.scale-(card.point[4]+330+28))<.01 and math.abs(ctrl.point[5]*ctrl.scale-(1080-68-28))<.01)
    local icon=arrow.ArrowIcon and arrow.ArrowIcon.shown and arrow.ArrowIcon or arrow
    assert(math.abs(icon:GetWidth()*icon:GetEffectiveScale()-36)<.5)
    assert(arrow.title.alpha==0 and arrow.desc.alpha==0 and side().parent==card and side().shown and side().point[1]=="TOPLEFT" and side().point[3]=="TOPRIGHT")
end
local function free()
    assert(ctrl.scale==1.25 and ctrl.point[3]=="TOP" and ctrl.point[5]==-120 and arrow.title.alpha==1 and arrow.desc.alpha==.8 and not side().shown)
end
move(622)
viewer:ShowSpecialState();compact();docked()
assert(UI.GuideStatus():find("Kurzansicht") and UI.GuideStatus():find("Pfeil an der Karte"))
env.EditModeManagerFrame:Show();original()
assert(tracker.shown and bar.shown and ctrl.point[3]=="TOP")
env.EditModeManagerFrame:Hide();compact()
assert(card.title.text=="Turn in 'The Escape'" and card.detail.text:find("Talk to Maybell Maclure",1,true))
move(622)
assert(card.detail.text:find("Inside the building.",1,true) and side().info.text:find("622 m") and side().info.text:find("1:21"))
docked()
assert(not tracker.shown and not bar.shown and arrow.title.alpha==0 and arrow.desc.alpha==0)
arrow:ShowTraveling(.01,math.pi/2,622)
assert(icons[1].angle==math.pi/2 and icons[2].shown and arrow.arrow.arr.alpha==0)
tracker:Show();bar:Show();move(519)
assert(not tracker.shown and not bar.shown and side().info.text:find("519 m"))
UI.Text=widget
env.C_QuestLog={GetNumQuestWatches=function() return 2 end,
    GetQuestIDForQuestWatchIndex=function(i) return i end,
    GetTitleForQuestID=function(i) return "Test "..i end}
press("LeftButton")
local list=assert(env.questPanel)
assert(list.shown and list.header.text:find("Zurück zu Zygor") and list.header.text:find("1%-2 / 2"))
assert(not card.shown and not controls.Scroll.shown and not tracker.shown)
nav=env.NoRushFlowForeverGuideSteps
assert(nav.shown and nav.point[2]==list and nav.point[3]=="BOTTOMLEFT" and nav.point[5]==-10 and nav.number.text==card.number.text)
free()
local guideRows=viewer.stepframes
click(nav.prev);compact()
assert(not list.shown and not nav.shown and z.CurrentStep==previous.step)
click(forward)
viewer.stepframes=guideRows;z.pause=false;z:DoUpdateFrame();compact()
press("LeftButton")
assert(list.shown and nav.shown)
move(510)
assert(list.shown and not card.shown)
shift=true
list.scripts.OnClick(list,"LeftButton")
zygor();assert(list.shown and not tracker.shown and not list.header.text:find("Zurück zu Zygor"))
shift=false
press("LeftButton");compact()
press("LeftButton")
assert(list.shown)
list.scripts.OnClick(list,"LeftButton")
compact()
move(510);docked();assert(not list.shown and side().info.text:find("510 m"))
-- The viewer may be closed on a passive use line with a separate arrival goal.
local oldLines=row.lines
local use,arrive=line("use","Use Hearthstone"),line("complete","Return to the inn")
use.goal.itemid,use.goal.status=6948,"passive"
arrive.goal.condition_complete,arrive.goal.status=noop,"incomplete"
press("LeftButton")
assert(list.shown)
local oldStep=row.step
row.step={};z.CurrentStep=row.step
row.lines,row.step.goals={use,arrive},{use.goal,arrive.goal}
viewer:ShowSpecialState();compact()
assert(not list.shown)
local hearth=assert(env.hearth)
assert(hearth.shown and hearth.driver and hearth.type1=="item" and hearth.item1=="item:6948")
assert(hearth.clicks=="LeftButtonDown,LeftButtonUp" and not bar.shown)
assert(card.title.text==arrive.label.text and card.detail.text:find(use.label.text))
assert(hearth.point[2]==env.UIParent and hearth.point[4]==EDGE+10 and hearth.point[5]==-68-30-23 and card.row==46)
assert(hearth.level>card:GetFrameLevel()+2 and card.title.point[5]==-30-46-4)
env.C_Container.GetItemCooldown=function() return 13,1800 end
hearth.scripts.OnEvent(hearth,"BAG_UPDATE_COOLDOWN")
assert(hearth.cooldown.start==13 and hearth.cooldown.duration==1800)
press("LeftButton")
assert(list.shown and not hearth.shown)
list.scripts.OnClick(list,"LeftButton")
assert(hearth.shown)
z:SetVisible(nil,false)
assert(not card.shown and list.shown and hearth.shown and hearth.point[4]==LIST+338+8)
assert(nav.shown and nav.point[2]==list and nav.point[3]=="BOTTOMLEFT" and nav.point[5]==-10)
assert(hearth.point[2]==env.UIParent)
assert(not z.db.profile.enable_viewer)
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(hearth.driver)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(hearth.shown)
z.CurrentStep={goals={{action="use",itemid=123}}}
event.scripts.OnUpdate(event,.2)
assert(not hearth.shown and not hearth.driver)
z.CurrentStep=row.step
event.scripts.OnUpdate(event,.2)
assert(hearth.shown)
-- Reaching the destination while hidden can leave the rendered status stale.
arrive.goal.GetStatus=function() return "complete" end
fire("ZONE_CHANGED")
assert(not hearth.shown)
arrive.goal.GetStatus=nil
fire("ZONE_CHANGED_INDOORS")
assert(hearth.shown)
arrive.goal.status="complete";fire("ZONE_CHANGED")
assert(not hearth.shown)
local direct=line("hearth","Return home")
row.lines,row.step.goals={direct},{direct.goal}
UI.SetGuideMode(true);compact()
assert(hearth.shown and card.title.text==direct.label.text)
press("RightButton")
assert(not hearth.shown and controls.Scroll.shown)
press("LeftButton");compact()
direct.goal.status="hidden";z:DoUpdateFrame()
assert(not hearth.shown)
direct.goal.status=nil
direct.goal.macrosrc="ignored";viewer:ShowSpecialState();compact()
assert(not hearth.shown)
direct.goal.macrosrc=nil
viewer:ShowSpecialState();compact()
assert(hearth.shown)
combat=true;fire("PLAYER_REGEN_DISABLED")
row.lines,row.step,z.CurrentStep=oldLines,oldStep,oldStep
z:DoUpdateFrame()
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(not hearth.shown and not hearth.driver)
viewer:ShowSpecialState();compact()
-- A route can suggest the hearthstone during a plain talk step. Zygor
-- hides its arrow sprite and shows a separate secure child of the controller.
do
    local originalWay=arrow.waypoint
    local travel=widget()
    travel.parent,travel.protected,travel.item,travel.kind=ctrl,true,6948,"item"
    function travel:GetParent() return self.parent end
    function travel:GetWidth() return 60.8 end
    function travel:GetAttribute(key) assert(not combat and key=="type"); return self.kind end
    arrow.ArrowIcon=travel
    local path={type="route",pathnode={link={item=6948},parentlink={mode="hearth"}}}
    local function routeTick() event.scripts.OnUpdate(event,.2) end
    local function onTravel() docked() assert(travel.shown and not hearth.shown) end
    row.lines={npc}
    viewer:ShowSpecialState();compact()
    arrow.waypoint=path
    if skinLoaded then
        env.LibRover.GetPlayerPosition=function() return 0,0,1 end
        z.GetMapContinent=function() return 1 end
        z.GetMapNameByID=function() return "Test zone" end
        arrow:ShowNothing()
        arrow:ShowText("Return to the inn")
    else
        arrow.arrow:Hide()
        arrow.title:SetText("Return to the inn")
        arrow.desc:SetText("|cffffff00Test zone|r")
    end
    routeTick();routeTick();onTravel()
    assert(card.title.text:find("Talk to") and side().title.text=="Return to the inn")
    arrow.desc:SetText(nil);routeTick();onTravel()
    arrow.title:SetText("Return to another inn");routeTick()
    assert(side().title.text=="Return to another inn")
    press("RightButton");free()
    press("LeftButton");compact();onTravel()
    -- A place the player has set is shown beside the card too, with its own name.
    for _,kind in ipairs({"manual","corpse"}) do
        z.Pointer.DestinationWaypoint={type=kind};routeTick();docked()
    end
    z.Pointer.DestinationWaypoint=nil
    travel.kind="toy";routeTick();docked()
    travel.kind="item";travel.item=123;routeTick();docked()
    travel.item=6948;path.pathnode.link=nil;path.pathnode.item=6948
    routeTick();onTravel()
    local point,scale=ctrl.point,ctrl.scale
    combat=true;fire("PLAYER_REGEN_DISABLED")
    travel.shown=false;routeTick()
    assert(ctrl.point==point and ctrl.scale==scale and card.shown)
    combat=false;fire("PLAYER_REGEN_ENABLED");docked()
    travel.shown=true;routeTick();onTravel()
    -- If the step also requests the same item, only one button is needed.
    row.lines,row.step.goals={direct},{direct.goal}
    viewer:ShowSpecialState();compact();onTravel()
    travel.shown=false;arrow.waypoint=originalWay
    arrow.arrow:Show();move(415)
    docked();assert(hearth.shown and card.row==46)
    arrow.ArrowIcon=nil
    row.lines,row.step.goals=oldLines,nil
    viewer:ShowSpecialState();compact()
    assert(not hearth.shown)
end
UI.SetGuideMode(false)
z:SetVisible(nil,false)
assert(list.shown and not nav.shown)
shift=true
list.scripts.OnClick(list,"LeftButton")
shift=false
zygor();assert(viewer.shown and list.shown and not tracker.shown and not nav.shown)
-- Quest list beside Zygor's own window (zentrale #28): never over it, back to its place without it.
do
    local oldRight,oldLeft,oldBottom,oldTop=viewer.GetRight,viewer.GetLeft,viewer.GetBottom,viewer.GetTop
    local screen=env.UIParent
    local function at(l,r,b,t)
        viewer.GetLeft=function() return l end;viewer.GetRight=function() return r end
        viewer.GetBottom=function() return b end;viewer.GetTop=function() return t end
        settle()
        local scale=list:GetScale()
        local x,y=list.point[4]*scale,screen:GetHeight()+list.point[5]*scale
        local w,h=list:GetWidth()*scale,list:GetHeight()*scale
        assert(list.shown and not (x<r and x+w>l and y>b and y-h<t),"overlap "..l)
        assert(x>=0 and x+w<=screen:GetWidth() and y<=screen:GetHeight() and y-h>=0,"off screen "..l)
        return list.point[4],list.point[5]
    end
    local x,y=at(1400,1800,300,800);assert(x==LIST and y==-63)
    x,y=at(20,420,500,1000);assert(x>420 and y==-63)
    x,y=at(20,1700,600,1070);assert(x==LIST and y<-480)
    z.db.profile.hidetracker=true;viewer:ShowSpecialState();assert(not list.shown,"Zygor's own switch wins")
    z.db.profile.hidetracker=nil;tracker:Show();viewer:ShowSpecialState();assert(list.shown)
    viewer.GetRight,viewer.GetLeft,viewer.GetBottom,viewer.GetTop=oldRight,oldLeft,oldBottom,oldTop
end
press("LeftButton");compact()
press("LeftButton")
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not list.shown and card.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
env.C_QuestLog=nil
press("RightButton")
zygor();assert(tracker.shown and bar.shown)
free()
press();compact()
arrow.specialmode="here";arrow.arrow:Hide();arrow.special:Show();move(0)
docked();assert(card.detail.text:find("Talk to Maybell Maclure",1,true))
arrow.specialmode=nil;arrow.arrow:Show()
move(420,"Travel warning");docked()
assert(side().info.text:find("420 m") and side().info.text:find("Travel warning"))
for _,way in ipairs({"manual","corpse"}) do arrow.waypoint.type=way;move(351);docked() end
arrow.waypoint.type="way";move(278);docked()
-- No waypoint: no empty space beside the card.
arrow.arrow:Hide();arrow.special:Hide();move(278);assert(side().info.text=="" and card.shade.width==330)
arrow.arrow:Show();move(278);docked();assert(card.shade.width==330+190)
-- The player's own place, also one chosen meanwhile in Zygor's options, comes back with the original.
ctrl:SetPoint("TOP",env.UIParent,"TOP",0,-200);move(278);docked()
press("RightButton");assert(ctrl.point[5]==-200);ctrl:SetPoint("TOP",env.UIParent,"TOP",0,-120);press("LeftButton");docked()
-- The event and the lockdown flag need not change together. Track every
-- attempted change even if the integration catches an API error via pcall.
do
    local writes,restore={},{}
    local function monitor(frame,method)
        local originalMethod=assert(frame[method])
        restore[#restore+1]=function() frame[method]=originalMethod end
        frame[method]=function(...)
            writes[#writes+1]=method
            return originalMethod(...)
        end
    end
    for _,f in ipairs({viewer,viewer.Border,viewer.Border.Back,viewer.ThinFlash,controls.Scroll,
        controls.Toolbar,controls.TitleBar,bar,ctrl,arrow.title,arrow.desc,arrow.arrow.arr}) do
        for _,k in ipairs({"Show","Hide","SetAlpha","EnableMouse","EnableMouseWheel","SetPoint","ClearAllPoints","SetScale"}) do
            monitor(f,k)
        end
    end
    local first=row.step
    fire("PLAYER_REGEN_DISABLED") -- event first, lockdown still false
    assert(UI.GuideLocked() and card.shown)
    controls.Scroll.shown,viewer.ThinFlash.shown=true,true
    viewer.ThinFlash.scripts.OnShow(viewer.ThinFlash)
    z:DoUpdateFrame()
    UI.OpenGuideDetails()
    UI.ToggleGuide()
    UI.GuideNavigation(z,false)
    UI.GuideTheme(z,false)
    UI.OnTargetQuestProgressChanged()
    assert(z.Font~="before")
    combat=true
    z.CurrentStep={num=71}
    viewer.stepframes={}
    z:DoUpdateFrame()
    fire("ZONE_CHANGED")
    fire("PLAYER_REGEN_ENABLED") -- a locked frame remains after the event
    assert(UI.GuideLocked() and not card.shown)
    combat=false
    fire("PLAYER_REGEN_DISABLED") -- no unlocked update between fights
    event.scripts.OnUpdate(event,.2)
    assert(UI.GuideLocked() and not card.shown)
    combat=true
    local last=widget()
    last.step,last.lines={num=72},{line("talk","Newest step")}
    z.CurrentStep,viewer.stepframes=last.step,{last}
    z:DoUpdateFrame()
    combat=false
    event.scripts.OnEvent(event,"PLAYER_REGEN_ENABLED")
    fire("QUEST_WATCH_UPDATE")
    assert(#writes==0,table.concat(writes,","))
    assert(card.shown and card.title.text=="Newest step" and card.number.text=="72")
    for _,reset in ipairs(restore) do reset() end
    event.scripts.OnUpdate(event,.016)
    compact()
    assert(not UI.GuideLocked() and card.title.text=="Newest step" and card.number.text=="72")
    assert(not viewer.ThinFlash.shown)
    z.CurrentStep,viewer.stepframes=first,{boars,row,flowers,future}
    z:DoUpdateFrame();compact()
end
combat=true;fire("PLAYER_REGEN_DISABLED")
tracker:Show()
assert(not tracker:IsVisible() and card.shown and not controls.Scroll.shown)
viewer:ShowSpecialState()
assert(not tracker:IsVisible() and card.shown and controls.Scroll.shown and controls.Scroll.alpha==0)
viewer.ThinFlash:Show()
assert(viewer.ThinFlash.shown)
arrow:ShowTraveling(.01,.37,278)
assert(icons[1].angle==.37)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
assert(not tracker:IsVisible() and not viewer.ThinFlash.shown)
arrow:ShowTraveling(.01,.65,278)
assert(icons[1].angle==.65)
press()
assert(tracker:IsVisible() and tracker.parent==env.UIParent)
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(tracker:IsVisible() and controls.Scroll.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");press();compact()
combat=true
arrow.waypoint.type="manual";move(194)
side().scripts.OnUpdate(side(),.2)
docked();assert(side().info.text:find("194 m"),"distance stands still in combat")
combat=false;fire("PLAYER_REGEN_ENABLED");docked()
arrow.waypoint.type="way";move(102)
-- The item bar is populated after the text. Keep its actual action while
-- switching automatically from the fallback to the compact objective.
local item=line("use","Use Lunar Pendant")
item.goal.itemid=123
local zbar,bar=dofile("tests/zygor_bar.lua")(env,function() return combat end,false)
z.ActionBar=zbar
function card:GetFrameStrata() return "MEDIUM" end
function card:GetFrameLevel() return 2 end
local function rowHeight() assert(card.title.point[5]==-34-card.row) return card.row end
local function inside() return zbar:Inside(card,30,rowHeight(),card.width) end
local ITEM,CHICKEN={itemid=123},{macrotext1='/run DoEmote("CHICKEN")'}
local KILL,TALK={macrotext1="/cleartarget\n/target Boar\n/tm 8"},{macrotext1="/target Maybell\n/tm 1"}
row.lines={item,line("goal","Place a Sentinel Owl")}
viewer:ShowSpecialState()
zbar:Set({itemid=456});compact();inside()
zbar:Set(ITEM);compact()
assert(not tracker:IsVisible() and card.title.text=="Place a Sentinel Owl")
assert(card.detail.text:find("Use Lunar Pendant",1,true))
assert(inside()==1 and rowHeight()>=30*.8 and zbar.stored==458)
local itemAnchor=bar.points[1]
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(card.shown and bar.points[1]==itemAnchor);inside()
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
press("RightButton");zbar:Native(458)
press("LeftButton");compact();inside()
zbar:Set({itemid=secret});compact();inside()
zbar:Set(ITEM);compact();inside()
-- Every kind and number of buttons stands in the card. It grows, shrinks and has no empty row.
row.lines={npc,tip,turnin}
zbar:Set();viewer:ShowSpecialState();compact()
assert(rowHeight()==0)
local bare=card.height
for _,set in ipairs({{CHICKEN},{KILL},{TALK,KILL,CHICKEN}}) do
    zbar:Set(unpack(set));compact()
    assert(inside()==1 and card.height==bare+rowHeight() and bar.shown)
end
local one=card.height
local many={} for i=1,26 do many[i]=i%2==0 and KILL or TALK end
zbar:Set(unpack(many));compact()
do local rows,columns=inside() assert(rows==3 and columns>=9 and card.height>one) end
zbar:Set(KILL);compact();assert(inside()==1 and card.height==one)
-- A step change in combat: new text, same row, nothing protected touched. Without readable text the row stays.
combat=true;fire("PLAYER_REGEN_DISABLED")
local calm,step=bar.writes,z.CurrentStep
assert(card.shown and card.height>=one-19);inside()
z.CurrentStep={num=77};z:DoUpdateFrame()
assert(card.shown and card.title.text=="" and card.height>=30+30*.8 and bar.writes==calm);inside()
z.CurrentStep=step;z:DoUpdateFrame()
assert(card.shown and card.title.text~="" and rowHeight()>0);inside()
combat=false;fire("PLAYER_REGEN_ENABLED");compact();inside()
-- Zygor stores its own spot, never ours.
bar.snapped=true;zbar:SavePosition();assert(zbar.stored==500);inside()
z.db.profile.enable_actionbar=false;viewer:ShowSpecialState();compact()
assert(rowHeight()==0 and card.height==bare);zbar:Native(500)
z.db.profile.enable_actionbar=nil;bar:Show();viewer:ShowSpecialState();compact();inside()
zbar:Set({macrotext1=secret});compact();inside()
flowers.lines[1].goal.useitem=true;viewer:ShowSpecialState();compact()
assert(bar.shown and not tracker.shown)
npc.goal.useitem=true;viewer:ShowSpecialState();compact();docked()
npc.goal.useitem=nil;flowers.lines[1].goal.useitem=nil
press("RightButton");tracker:Hide();press("LeftButton");compact()
UI.SetGuideMode(false);original()
free();assert(not tracker.shown and bar.shown)
tracker:Show();UI.SetGuideMode(true);compact()
viewer:Hide()
free();assert(not card.shown and tracker.shown);zbar:Native(500)
viewer:Show();compact()
UI.SetGuideMode(false)
env.ObjectiveTrackerFrame,z.Pointer,z.ActionBar=nil,nil,{}
row.lines,viewer.stepframes={task},{row}
UI.SetGuideMode(true);compact()
controls.Toolbar.protected=true;fire("PLAYER_ENTERING_WORLD");original()
controls.Toolbar.protected=nil
viewer:ShowSpecialState();compact()
UI.HasTargetQuestProgress=function(id,idx) return id==3 and idx==1 end
combat=true;fire("PLAYER_REGEN_DISABLED")
assert(card.shown and not controls.Scroll.shown)
task.goal.objnum=2;UI.OnTargetQuestProgressChanged();assert(card.shown)
press()
assert(card.shown and not controls.Scroll.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
combat=true
z.db.profile.hideincombat=true;viewer:ShowSpecialState();assert(not card.shown)
combat=false;fire("PLAYER_REGEN_ENABLED");compact()
z.db.profile.hideincombat=nil
-- The objective and its counter stay visible and current during combat.
do
    local gold="|cffffda8b"
    local wolves,bears=line("kill","Wolf 0/8"),line("kill","Bear 2/5")
    row.lines={wolves,bears}
    viewer:ShowSpecialState();compact()
    assert(card.title.text=="Wolf "..gold.."0/8|r")
    local viewerWrites=0
    local undo={}
    for _,f in ipairs({viewer,viewer.Border,viewer.Border.Back,controls.Scroll,controls.Toolbar,controls.TitleBar}) do
        for _,k in ipairs({"Hide","SetAlpha","EnableMouse","EnableMouseWheel","SetPoint","SetScale"}) do
            local old=f[k]
            undo[#undo+1]=function() f[k]=old end
            f[k]=function(...) viewerWrites=viewerWrites+1;return old(...) end
        end
    end
    combat=true;fire("PLAYER_REGEN_DISABLED")
    assert(card.shown and card.title.text=="Wolf "..gold.."0/8|r")
    wolves.label:SetText("Wolf 1/8");z:DoUpdateFrame()
    assert(card.shown and card.title.text=="Wolf "..gold.."1/8|r")
    wolves.label:SetText("Wolf 2/8");event.scripts.OnUpdate(event,.6) -- no callback
    assert(card.title.text=="Wolf "..gold.."2/8|r")
    wolves.label:SetText(secret);z:DoUpdateFrame() -- unreadable: keep the last text
    assert(card.shown and card.title.text=="Wolf "..gold.."2/8|r")
    wolves.label:SetText("Wolf 8/8");wolves.goal.status="complete";z:DoUpdateFrame()
    assert(card.title.text=="Bear "..gold.."2/5|r")
    viewer.specialstate="select";z:DoUpdateFrame();assert(not card.shown)
    viewer.specialstate="normal";z:DoUpdateFrame();assert(card.shown)
    local step=z.CurrentStep
    z.CurrentStep={num=99};z:DoUpdateFrame();assert(not card.shown) -- never an old step
    z.CurrentStep=step;z:DoUpdateFrame();assert(card.shown)
    viewer.shown=false;z:DoUpdateFrame();assert(not card.shown)
    viewer.shown=true
    assert(viewerWrites==0)
    for _,f in ipairs(undo) do f() end
    combat=false;fire("PLAYER_REGEN_ENABLED");compact()
    assert(card.title.text=="Bear "..gold.."2/5|r")
    -- The routed objective wins over the first row, also once the route is locked.
    wolves.goal.status=nil;wolves.label:SetText("Wolf 2/8")
    local destination=UI.GuideDestination
    UI.GuideDestination=function() if not UI.GuideLocked() then return bears.goal end end
    viewer:ShowSpecialState();compact()
    assert(card.title.text=="Bear "..gold.."2/5|r")
    combat=true;fire("PLAYER_REGEN_DISABLED")
    bears.label:SetText("Bear 3/5");z:DoUpdateFrame()
    assert(card.title.text=="Bear "..gold.."3/5|r")
    combat=false;fire("PLAYER_REGEN_ENABLED");compact()
    -- An opened original has no compact text to keep.
    press("RightButton")
    combat=true;fire("PLAYER_REGEN_DISABLED")
    assert(not card.shown and controls.Scroll.shown)
    combat=false;fire("PLAYER_REGEN_ENABLED")
    press("LeftButton");compact()
    UI.GuideDestination=destination
    row.lines={task};viewer:ShowSpecialState();compact()
end
-- zentrale #14: a class trainer step is a plain visit. Zygor's own text is shown, the original stays a choice.
do
    local rows=row.lines
    local trainer=line("trainer","Train Abilities")
    row.lines={trainer}
    viewer:ShowSpecialState();compact()
    assert(card.title.text=="Train Abilities","the trainer step opens the original")
    row.lines={trainer,line("goto","Go to the class trainer")}
    viewer:ShowSpecialState();compact()
    assert(card.title.text=="Train Abilities" and card.detail.text:find("Go to the class trainer",1,true))
    combat=true;fire("PLAYER_REGEN_DISABLED");assert(card.shown and card.title.text=="Train Abilities")
    combat=false;fire("PLAYER_REGEN_ENABLED");compact()
    press("RightButton");assert(controls.Scroll.shown and controls.Scroll.alpha==1)
    press("LeftButton");compact()
    trainer.label:SetText(secret);viewer:ShowSpecialState();original() -- unreadable
    trainer.label:SetText("Train Abilities");trainer.goal.castspell="Spell"
    viewer:ShowSpecialState();compact()
    row.lines=rows;viewer:ShowSpecialState();compact()
end
-- zentrale #14: collect quest, fold before the fight, progress and a new step in the fight. Zygor shows its surfaces
-- again. Nobody may see them or hit them, and nothing is written to them until the fight is over.
do
    local surfaces={controls.TitleBar,controls.Toolbar,controls.Scroll,controls.TabContainer,controls.MenuSettingsButton,
        controls.ProgressBar,viewer.Border.Back}
    local clicker=widget()
    clicker.mouse,controls.Scroll.mouse,controls.Scroll.wheel=true,true,true
    controls.Scroll.children={clicker}
    viewer.ThinFlash.region=widget()
    local function seen() for _,f in ipairs(surfaces) do if f.shown and f.alpha>0 then return true end end end
    viewer:ShowSpecialState();compact()
    assert(not seen() and not clicker.mouse and not controls.Scroll.wheel and viewer.ThinFlash.region.alpha==0)
    fire("PLAYER_REGEN_DISABLED")
    combat=true
    local set,writes={},0
    for _,f in ipairs({viewer,viewer.Border,viewer.ThinFlash,clicker,unpack(surfaces)}) do
        for _,k in ipairs({"SetAlpha","EnableMouse","EnableMouseWheel","Hide"}) do
            local old=f[k]
            set[#set+1]=function() f[k]=old end
            f[k]=function(...) writes=writes+1 return old(...) end
        end
    end
    local step,rows=z.CurrentStep,viewer.stepframes
    z:DoUpdateFrame();viewer:ShowSpecialState();viewer.ThinFlash:Show()
    assert(controls.Scroll.shown and controls.Toolbar.shown and not seen(),"progress in combat shows the original")
    local nextRow=widget()
    nextRow.step,nextRow.lines={num=73},{line("collect","New step")}
    z.CurrentStep,viewer.stepframes=nextRow.step,{nextRow}
    z:DoUpdateFrame();viewer:ShowSpecialState()
    for _,f in ipairs(surfaces) do f:Show() end
    assert(not seen() and not clicker.mouse and writes==0,"new step in combat shows the original")
    assert(card.shown and card.title.text=="New step","the compact view is missing in combat")
    for _,reset in ipairs(set) do reset() end
    combat=false;fire("PLAYER_REGEN_ENABLED");compact()
    assert(card.title.text=="New step" and not seen())
    z.CurrentStep,viewer.stepframes=step,rows
    z:DoUpdateFrame();compact()
    -- Details that were open before the fight stay visible and usable in it.
    press("RightButton")
    local function open() return controls.Scroll.shown and controls.Scroll.alpha==1 and controls.Toolbar.alpha==1
        and viewer.Border.Back.alpha==1 and clicker.mouse and controls.Scroll.wheel end
    assert(open() and viewer.ThinFlash.region.alpha==1)
    combat=true;fire("PLAYER_REGEN_DISABLED")
    z:DoUpdateFrame();viewer:ShowSpecialState()
    assert(open(),"details are lost in combat")
    combat=false;fire("PLAYER_REGEN_ENABLED")
    press();compact()
    -- A special screen and the original viewer, chosen before the fight.
    viewer.specialstate="select";viewer:ShowSpecialState()
    assert(controls.MenuSettingsButton.alpha==1 and viewer.Border.Back.alpha==1)
    combat=true;fire("PLAYER_REGEN_DISABLED");viewer:ShowSpecialState()
    assert(viewer.Border.Back.shown and viewer.Border.Back.alpha==1)
    combat=false;fire("PLAYER_REGEN_ENABLED")
    viewer.specialstate="normal";viewer:ShowSpecialState();compact()
    UI.SetGuideMode(false)
    combat=true;fire("PLAYER_REGEN_DISABLED");z:DoUpdateFrame()
    assert(open())
    combat=false;fire("PLAYER_REGEN_ENABLED")
    UI.SetGuideMode(true);compact()
    controls.Scroll.children,controls.Scroll.mouse=nil,false
end
z.db.profile.hideincombat=true
UI.SetGuideMode(false);original()
assert(z.Font=="before" and z.FontBold=="before-bold" and styles[1].WindowBackdropColor==before)
assert(z.db.profile.showcountsteps==2 and z.db.profile.hideincombat)
separate=true
UI.SetGuideMode(true);compact()
assert(z.Font=="before" and styles[1].WindowBackdropColor==before)
z.db.profile.windowlocked=true
viewer.Border:EnableMouse(false)
UI.SetGuideMode(false)
assert(not viewer.Border.mouse and not card.shown and controls.Scroll.shown)
print("Forever: active step, stickies, tracker, arrow, controls, combat and separate skin OK"..(skinLoaded and " (installed styles, viewer and arrow methods)" or ""))
