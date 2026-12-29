-- Only synthetic viewer widgets. No guides, client, profiles, or vendor code.
local unpack=unpack or table.unpack
local combat,installed,version,loader,events,card,back,env,z,settings,actions
local secret=setmetatable({},{__tostring=function() error("private") end})
local W={}
local function widget(id,parent,native)
    return setmetatable({id=id,parent=parent,shown=true,mouse=true,wheel=true,enabled=true,alpha=.71,
        width=320,height=28,regions={},scripts={},native=native,writes=0},{__index=W})
end
local function native(id,parent) return widget(id,parent,true) end
local function change(f)
    if f.native then
        assert(not combat and not f.protected and not f.forbidden,"restricted native change")
        f.writes=f.writes+1
    end
end
function W:IsProtected() return self.protected or false end
function W:IsForbidden() return self.forbidden or false end
function W:IsObjectType(t) return self.kind==t end
function W:GetParent() return self.parent end
function W:CreateTexture() assert(not self.native); return widget("plate",self) end
function W:SetColorTexture() assert(not self.native) end
function W:GetChildren() return unpack(self.children or {}) end
function W:GetRegions() return unpack(self.regions) end
function W:GetText() return self.text end
function W:GetStringHeight() return self.text=="" and 0 or 16 end
function W:GetTop() return 1368 end
function W:GetLeft() return 3104 end
function W:GetEffectiveScale() return 1 end
function W:GetRight() return 3424 end
function W:GetFrameStrata() return "MEDIUM" end
function W:GetFrameLevel() return 2 end
function W:GetWidth() return self.width end
function W:GetHeight() return self.height end
function W:IsShown() return self.shown end
function W:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function W:IsMouseEnabled() return self.mouse end
function W:IsMouseWheelEnabled() return self.wheel end
function W:GetAlpha() return self.alpha end
function W:IsEnabled() return self.enabled end
function W:HookScript(script,fn)
    assert(self.native and script=="OnShow" and not self.scripts[script], "duplicate observer")
    self.scripts[script]=fn
end
function W:Show()
    local was=self.shown
    change(self); self.shown=true
    if self.native and not was and self.scripts.OnShow then
        local before=self.writes
        self.scripts.OnShow(self)
        assert(before==self.writes, "observer wrote inside viewer hook")
    end
end
function W:Hide()
    change(self)
    if not self.reject then self.shown=false end
    if self.failHide then error("hide") end
end
function W:SetShown(v) if v then self:Show() else self:Hide() end end
function W:SetAlpha(v) change(self); self.alpha=v end
function W:EnableMouse(v) change(self); self.mouse=v end
function W:EnableMouseWheel(v) change(self); self.wheel=v end
function W:SetSize(w,h) change(self); self.width,self.height=w,h end
function W:SetWidth(v) change(self); self.width=v end
function W:SetText(v) change(self); self.text=v end
function W:SetEnabled(v) change(self); self.enabled=v end
function W:SetPoint(...) assert(not self.native); self.anchor={...} end
function W:ClearAllPoints() assert(not self.native); self.anchor=nil end
function W:SetScript(name,fn) assert(not self.native); self.scripts[name]=fn end
for _,k in ipairs({"SetAllPoints","SetHeight","SetMaxLines","SetFrameLevel","RegisterForClicks","SetFrameStrata","SetClampedToScreen","SetJustifyH","SetWordWrap","RegisterEvent"}) do
    W[k]=function(self) assert(not self.native) end
end
local function scenario(kind)
    installed,version,combat,events,card,back,actions=true,"9.6",false,nil,nil,nil,{}
    local root=native("UIParent")
    root.width,root.height=3440,1440
    local tracker=native("Tracker",root)
    local f=native("Viewer",root)
    local border,c=native("Border",f),{}
    f.Border,f.Controls=border,c
    border.Back=native("Back",border)
    border.regions[1]=native("Rim",border)
    border.regions[1].kind="Texture"
    for _,k in ipairs({"Toolbar","ProgressBar","MenuSettingsButton","TitleBar","TabContainer","Scroll"}) do c[k]=native(k,border) end
    for _,k in ipairs({"PrevButton","NextButton"}) do
        c[k]=native(k,c.Toolbar)
        f[k.."_OnClick"]=function(button,mouse)
            assert(not combat and button==c[k] and button.enabled)
            actions[#actions+1]=k..mouse
        end
    end
    for _,k in ipairs({"ResizerLeft","ResizerBottom","ThinFlash"}) do f[k]=native(k,f) end
    c.PrevButton.enabled=false
    c.ProgressBar.shown=false
    border.mouse=false
    f.wheel=false
    z={name="ZygorGuidesViewer",IsRetail=true,CurrentGuide={},CurrentStep={num=4},Frame=f}
    local row=native("row",c.Scroll)
    c.Scroll.children={row}
    f.ThinFlash.regions[1]=native("Glow",f.ThinFlash)
    f.ThinFlash.regions[1].kind="Texture"
    row.step=z.CurrentStep
    f.stepframes={row}
    local line=native("line",row)
    line.goal={action="get",status="incomplete"}
    line.label=native("label",line)
    line.label.text="|cff000000Test|r |Texample:12|t 2/3"
    row.lines,row.children={line},{line}
    local style={WHITE="white",Color={text={},muted={},warning={},gold={1,.8,.4},border={1,1,1,1},success={.5,.9,.6,1}},Hex=function() return "" end,
        Text=function(parent) return widget("text",parent) end,Button=function(b) return b end}
    local project={client="Retail",Register=function(client,id,fn) assert((client=="Retail" or client=="Both") and id=="UI"); loader=fn end,
        AuroraMenu=function() return style end,Inline=function(_,s) return s end}
    local ui={L={["Bitte nach dem Kampf erneut versuchen."]="locked"},Message=function() end,Style=style,
        Kompakt={Font=function() end,Size=function() return 16 end,pal={plate={.1,.12,.14,.97}}}}
    settings={}
    env=setmetatable({UIParent=root,
        hooksecurefunc=function(object,name,hook)
            local before=object[name]
            object[name]=function(...) before(...); hook(...) end
        end,unpack=unpack,ZGV=z,ObjectiveTrackerFrame=tracker,
        SlashCmdList={}, C_AddOns={IsAddOnLoaded=function(name) return installed and name==z.name end,
            GetAddOnMetadata=function(name,field)
                assert(field=="Version")
                if name=="NoRushFlow" then return "1.5.0" end
                assert(name==z.name); return version
            end},
        InCombatLockdown=function() return combat end,issecretvalue=function(value) return value==secret end,
        IsShiftKeyDown=function() return false end,GetLocale=function() return "deDE" end,
        CreateFrame=function(_,name,p)
            local w=widget(name,p)
            if not p then events=w elseif name=="NoRushFlowRetailGuide" then card=w elseif name=="NoRushFlowRetailGuideBack" then back=w end
            return w
        end}, {__index=_G})
    env._G=env
    local core="Retail/Modules/HUD/Core.lua"
    local coreChunk=setfenv and setfenv(assert(loadfile(core)),env) or assert(loadfile(core,"t",env))
    coreChunk("NoRushFlow",project)
    loader("NoRushFlow",ui,{account={ui=settings},character={ui={}}})
    ui.Message=function() end
    for _,file in ipairs({"GuideBar","GuideGoals","GuideCard","GuideArrow","GuideViewer","Guide"}) do
        local path=(file~="GuideViewer" and file~="Guide" and "Shared/Modules/" or "Retail/Modules/HUD/")..file..".lua"
        local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
        chunk("NoRushFlow",project)
        if file~="GuideViewer" then loader("NoRushFlow",ui,{account={ui=settings}}) end
    end
    if kind=="missing" then installed=false; env.ZGV=nil
    elseif kind=="future" then version="10.0"
    elseif kind=="off" then settings.compactGuide=false
    elseif kind=="protected" then c.Scroll.protected=true
    elseif kind=="tracker" then tracker.protected=true
    elseif kind=="owner" then tracker.parent=native("private",root)
    elseif kind=="blocked" then border.forbidden=true
    elseif kind=="unknown" then f.PrevButton_OnClick=nil
    elseif kind=="broken" then c.MenuSettingsButton=nil
    elseif kind=="private" then line.label.text=secret
    elseif kind=="hidden" then f.shown=false
    elseif kind=="paused" then combat=true
    elseif kind=="error" then tracker.failHide=true
    elseif kind=="denied" then tracker.reject=true
    elseif kind=="inactive" then settings.enabled=false
    elseif kind=="legacy" then z.IsForever=true
    elseif kind=="custom" then c.NextButtonSpecial=native("active",c.Toolbar)
    elseif kind=="notrack" then tracker.shown=false
    end
    ui.StartGuide()
    return ui,f,c,tracker,line,project
end
local function event(name,id) events.scripts.OnEvent(events,name,id) end
local function tick() assert(events.scripts.OnUpdate,"no active ticker"); events.scripts.OnUpdate(events,.4) end
local function click(b,mouse) b.scripts.OnClick(b,mouse or "LeftButton") end
local function normal(f,c,t)
    assert(f.mouse and not f.wheel and not f.Border.mouse and f.Border.wheel)
    assert(f.Border.regions[1].alpha==.71 and f.Border.Back.shown)
    assert(c.Toolbar.shown and c.Scroll.shown and not c.ProgressBar.shown and t.shown)
    for _,part in ipairs({c.Toolbar,c.Scroll,c.TitleBar,c.TabContainer,c.MenuSettingsButton,c.ProgressBar,f.Border.Back,
        f.ThinFlash.regions[1]}) do assert(part.alpha==.71 and part.mouse and part.wheel,part.id.." not restored") end
    assert(t.alpha==.71,"tracker stays transparent")
    assert(f.stepframes[1].mouse and f.stepframes[1].lines[1].mouse,"rows not restored")
    assert(not card or not card.shown)
end
local function compact(f,c,t)
    assert(card and card:IsVisible() and not t.shown and f:IsVisible() and f.Border:IsVisible())
    assert(t.alpha==0,"tracker would flash")
    -- What the viewer shows again on its own stays unseen and takes no clicks (zentrale #28).
    for _,part in ipairs({c.Toolbar,c.Scroll,c.TitleBar,c.TabContainer,c.MenuSettingsButton,c.ProgressBar,f.Border.Back}) do
        assert(part.alpha==0 and not part.mouse and not part.wheel,part.id.." would flash")
    end
    assert(f.ThinFlash.regions[1].alpha==0 and not f.stepframes[1].mouse and not f.stepframes[1].lines[1].mouse)
    assert(f.alpha>=.1 and f.Border.alpha==.71,"the viewer stops updating when its own frame is transparent")
    assert(not f.mouse and not f.Border.mouse and not f.Border.wheel)
    assert(not c.Scroll.shown and not c.Toolbar.shown and not c.ProgressBar.shown)
    assert(f.Border.regions[1].alpha==0 and not f.Border.Back.shown)
    assert(card.anchor[1]=="TOPRIGHT" and card.anchor[2]==t and card.anchor[3]=="TOPRIGHT")
end
for _,kind in ipairs({"missing","future","off","protected","tracker","owner","blocked","unknown","broken",
    "private","hidden","paused","error","denied","inactive","legacy","custom"}) do
    local ui,f,c,t=scenario(kind)
    normal(f,c,t)
    if kind=="denied" or kind=="error" then
        local before=t.writes
        assert(not events.scripts.OnUpdate)
        event("QUEST_WATCH_UPDATE")
        assert(t.writes==before and t.shown, "no retry loop after unsuccessful fold")
        t.failHide,t.reject=false,false
        assert(ui.SetGuideMode(true))
        compact(f,c,t)
        ui.SetGuideMode(false)
        normal(f,c,t)
    end
    if kind=="missing" or kind=="future" or kind=="off" or kind=="inactive" then assert(not events.scripts.OnUpdate) end
    if kind~="error" and kind~="denied" then assert(f.writes==0 and t.writes==0 and c.Scroll.writes==0) end
end
local ui,f,c,t,line,project=scenario("missing")
env.ZGV,installed=z,true
event("ADDON_LOADED",z.name)
compact(f,c,t)
assert(card.title.text=="Test 2/3|r" and card.number.text=="4" and not card.prev.enabled and card.next.enabled)
-- Another guide chosen (zentrale #72): everything back, no poll. "zygor on" chooses Zygor again.
do
    local other=false
    project.GuideChoice={UsesZygor=function() return not other end,Set=function() other=false return true end}
    other=true
    event("QUEST_WATCH_UPDATE")
    normal(f,c,t)
    assert(not events.scripts.OnUpdate and ui.GuideStatus()=="Zygor · anderer Guide gewählt",ui.GuideStatus())
    ui.ToggleGuide()
    assert(other)
    normal(f,c,t)
    assert(ui.SetGuideMode(true) and not other)
    compact(f,c,t)
    project.GuideChoice=nil
end
local count=f.writes+t.writes
for _=1,10 do tick() end
assert(count==f.writes+t.writes,"same step: no repeated native writes")
click(card.prev)
assert(#actions==0)
click(card.next)
assert(#actions==1 and actions[1]=="NextButtonLeftButton")
c.PrevButton.enabled=true
line.label.text="Test 3/3"
tick()
assert(card.title.text=="Test 3/3|r" and card.prev.enabled)
click(card.prev,"RightButton")
assert(actions[2]=="PrevButtonRightButton")
click(card.fold)
assert(not card.body.shown and card.height==30)
click(card.fold)
assert(card.body.shown and card.height>30)
click(card.body)
assert(not card.shown and t.shown and back.shown and not c.Toolbar.shown)
click(back)
compact(f,c,t)
click(card.body,"RightButton")
normal(f,c,t)
assert(back.shown)
tick()
normal(f,c,t)
click(back)
compact(f,c,t)
assert(project.SetRetailGuide(false))
normal(f,c,t)
assert(not events.scripts.OnUpdate and not settings.compactGuide)
assert(ui.SetGuideMode(true))
compact(f,c,t)
z.CurrentStep={num=5}
click(card.next)
assert(#actions==2)
compact(f,c,t)
assert(not card.next.enabled and not card.prev.enabled and card.number.text=="…")
f.stepframes[1].step=z.CurrentStep
tick()
compact(f,c,t)
assert(card.number.text=="5")
combat=true
event("PLAYER_REGEN_DISABLED")
assert(not ui.SetGuideMode(false) and settings.compactGuide)
click(card.next)
tick()
assert(card.notice.shown and card.noticePlate.shown and #actions==2 and card.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
assert(not card.notice.shown and not card.noticePlate.shown)
-- Every kind of line is text in the card, with or without a button on Zygor's bar.
for _,action in ipairs({"use","buy","confirm","somethingnew"}) do line.goal.action=action tick() compact(f,c,t) end
line.goal.action="talk"
tick()
compact(f,c,t)
env.EditModeManagerFrame=native("editor")
tick()
normal(f,c,t)
env.EditModeManagerFrame.shown=false
tick()
compact(f,c,t)
c.Toolbar.protected=true
tick()
assert(t.shown and c.Scroll.shown and f.mouse and ui.GuideStatus():find("ausstehend"))
c.Toolbar.protected=false
tick()
normal(f,c,t)
tick()
compact(f,c,t)
env.ZGV=nil
tick()
normal(f,c,t)
env.ZGV=z
tick()
compact(f,c,t)
event("PLAYER_LOGOUT")
normal(f,c,t)
assert(not events.scripts.OnUpdate)
ui,f,c,t=scenario("notrack")
compact(f,c,t)
assert(not card.quests.enabled)
ui.SetGuideMode(false)
assert(not t.shown and c.Toolbar.shown and not card.shown)
-- Regressions from live feedback. Drive the registered HUD slash command,
-- the actual buttons, the viewer's own show script and the update event.
ui,f,c,t,line,project=scenario()
local function frame(dt) events.scripts.OnUpdate(events,dt or .016) end
local function command(s) env.SlashCmdList.NRFUI(s) end
local writes=c.Scroll.writes+c.Toolbar.writes
for n=1,10 do
    z.loading="refresh"
    event("QUEST_WATCH_UPDATE")
    compact(f,c,t)
    assert(not card.next.enabled and ui.GuideStatus():find("aktualisiert"))
    click(card.next)
    assert(#actions==0)
    frame(.10)
    z.loading=""
    z.CurrentStep={num=n+4}
    event("QUEST_WATCH_UPDATE")
    compact(f,c,t)
    f.stepframes[1].step=z.CurrentStep
    line.label.text=""
    event("QUEST_WATCH_UPDATE")
    compact(f,c,t)
    line.label.text="Test "..n
    tick()
    compact(f,c,t)
    assert(card.title.text=="Test "..n and card.next.enabled)
end
assert(writes==c.Scroll.writes+c.Toolbar.writes, "transient rows must not unroll the viewer")
command("quests")
assert(back.shown and t.shown and not card.shown and not c.Scroll.shown)
z.loading="refresh"
event("QUEST_WATCH_UPDATE")
assert(t.shown and not c.Toolbar.shown and back.shown)
click(back)
compact(f,c,t)
assert(not card.next.enabled)
click(card.quests)
assert(t.shown and not c.Toolbar.shown and back.shown)
z.loading=nil
click(back)
compact(f,c,t)
assert(writes==c.Scroll.writes+c.Toolbar.writes, "quests only toggle the tracker")
for _=1,8 do
    c.Scroll:Show(); c.TitleBar:Show()
    frame()
    compact(f,c,t)
    assert(not c.TitleBar.shown and not c.Toolbar.shown)
end
-- A deliberate request must work even within the grace period.
z.loading="updating"
event("QUEST_WATCH_UPDATE")
command("zygor")
normal(f,c,t)
frame()
normal(f,c,t)
z.loading=""
command("zygor")
compact(f,c,t)
line.label.text="?"
event("QUEST_WATCH_UPDATE")
compact(f,c,t)
for i=1,9 do event("QUEST_WATCH_UPDATE"); frame(.1) end
normal(f,c,t)
assert(not back.shown,"no indefinite wait for missing labels")
line.label.text="restored"
tick()
compact(f,c,t)
-- Late native actions, internal guide menus and protected widgets never
-- wait behind an old step or behind a loading marker.
f.Menu=native("guide menu",f)
tick()
normal(f,c,t)
f.Menu=nil
tick()
compact(f,c,t)
-- Re-created controls must be folded, not just their detached predecessors.
local replaced=c.TitleBar
local unchanged=t.writes+c.Toolbar.writes+c.Scroll.writes
z.loading="refresh"
c.TitleBar=native("new title",f.Border)
tick()
assert(not c.TitleBar.shown and replaced.shown)
z.loading=nil
tick()
assert(t.writes+c.Toolbar.writes+c.Scroll.writes==unchanged, "other controls stayed folded")
compact(f,c,t)
combat=true
c.Scroll.shown=true
c.Scroll.scripts.OnShow(c.Scroll)
frame(.05)
assert(c.Scroll.shown and card.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
compact(f,c,t)
z.loading="update"
event("QUEST_WATCH_UPDATE")
command("zygor aus")
normal(f,c,t)
assert(not settings.compactGuide and not events.scripts.OnUpdate)
z.loading=nil
c.Scroll:Hide(); c.Scroll:Show()
event("QUEST_WATCH_UPDATE")
normal(f,c,t)
command("zygor an")
compact(f,c,t)
command("zygor status")
compact(f,c,t)
event("PLAYER_LOGOUT")
normal(f,c,t)
-- Losing write access to a retired part must not drop its restore record.
ui,f,c,t=scenario()
local old=c.TitleBar
old.protected=true
c.TitleBar=native("new title",f.Border)
tick()
assert(t.shown and c.Toolbar.shown and c.Scroll.shown and ui.GuideStatus():find("ausstehend"))
old.protected=false
tick()
assert(old.shown)
normal(f,c,t)
ui.SetGuideMode(true)
compact(f,c,t)
ui.SetGuideMode(false)
normal(f,c,t)
-- Zentrale #28: a redraw in combat shows every part again. Nothing is written, nothing gets visible.
ui,f,c,t=scenario()
compact(f,c,t)
combat=true
event("PLAYER_REGEN_DISABLED")
local parts={c.MenuSettingsButton,c.TabContainer,c.Toolbar,c.Scroll,c.ProgressBar,f.Border.Back,f.ThinFlash}
for _,part in ipairs(parts) do part.shown=true if part.scripts.OnShow then part.scripts.OnShow(part) end end
frame() tick()
for _,part in ipairs(parts) do assert(part.shown and (part.alpha==0 or part.regions[1].alpha==0) and (part==f.ThinFlash or not part.mouse)) end
assert(card.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
compact(f,c,t)
ui.SetGuideMode(false)
c.ProgressBar.shown=false
normal(f,c,t)
-- Zentrale #28, second round: Blizzard's tracker shows itself after each update, while walking with every new path point.
ui,f,c,t=scenario()
compact(f,c,t)
for _=1,5 do
    t:Show()
    assert(t.alpha==0,"tracker flashes under the card")
    frame(.016)
    compact(f,c,t)
end
combat=true
event("PLAYER_REGEN_DISABLED")
t.shown=true t.scripts.OnShow(t)
frame() tick()
assert(t.shown and t.alpha==0 and card.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
compact(f,c,t)
click(card.body)
assert(t.shown and t.alpha==.71 and back.shown and not card.shown)
t:Hide() t:Show()
local calm=t.writes
frame() frame()
assert(t.shown and t.alpha==.71 and t.writes==calm,"quest view keeps the tracker")
click(back)
compact(f,c,t)
-- Step 22 of Exile's Reach: plain instructions next to an ordinary goal.
ui,f,c,t,line=scenario()
line.goal.action="text"
tick()
compact(f,c,t)
line.goal.script=true
tick()
compact(f,c,t)
-- Step 162 of Exile's Reach (rescue event): the line that names the dialogue choice has no click action of its own.
ui,f,c,t,line=scenario()
do
    local row=line.parent
    local function add(action,text)
        local l=setmetatable({},{__index=line})
        for k,v in pairs(line) do l[k]=v end
        l.goal={action=action,status="incomplete"}
        l.label=setmetatable({text=text},{__index=line.label})
        row.lines[#row.lines+1]=l
        return l
    end
    line.goal.action="talk"
    line.label.text="Talk to Meredy"
    local choice=add("gossip","Select \"I'll fight\"")
    add("text","Kill the enemies that attack in waves")
    add("kill","Kill Bloodbeak")
    add("q","Rescue Meredy")
    tick()
    compact(f,c,t)
    assert(card.title.text=="Talk to Meredy" and card.detail.text:find("I'll fight",1,true) and card.detail.text:find("Rescue Meredy",1,true))
    -- A line the player confirms with a click gets a button of its own that uses Zygor's click.
    choice.goal.action="confirm"
    local clicked=0
    choice.clicker={IsForbidden=function() return false end,OnClick=function(_,mouse) assert(mouse=="LeftButton") clicked=clicked+1 end}
    tick()
    compact(f,c,t)
    local yes=card.choices[1]
    assert(yes.shown and yes.label.text:find("I'll fight",1,true) and not card.detail.text:find("I'll fight",1,true))
    click(yes) assert(clicked==1)
    combat=true click(yes) assert(clicked==1,"click in combat") combat=false
    choice.goal.status="complete" tick() compact(f,c,t) assert(not yes.shown)
end
-- Zygor's bar is a row inside the card. Step 196 of Exile's Reach, the emote stands in a tip line.
local newBar=dofile("tests/zygor_bar.lua")
local function bar(snapped)
    local b,fb=newBar(env,function() return combat end,snapped)
    z.ActionBar,z.db=b,{profile={}}
    return b,fb
end
local function inside(b) return b:Inside(card,30,card.row,card.width) end
local WAVE={macrotext1='/run DoEmote("WAVE")'}
local KILL={macrotext1="/cleartarget\n/target Boar\n/cleartarget [dead]\n/tm 8"}
local TALK={macrotext1="/cleartarget\n/target Kee-La\n/tm 1"}
local ITEM={itemid=168410,macrotext1="/use item:168410"}
local function wave(snapped)
    ui,f,c,t,line=scenario()
    local b,fb=bar(snapped)
    line.goal.action="q" line.label.text="Wave to Gor'groth"
    local tip=setmetatable({},{__index=line})
    for k,v in pairs(line) do tip[k]=v end
    tip.goal=nil
    tip.tipgoal={status="incomplete",script='DoEmote("WAVE")'}
    tip.label=setmetatable({text="Perform the /wave emote."},{__index=line.label})
    line.parent.lines[2]=tip
    return b,fb
end
local b,fb=wave(false)
tick() compact(f,c,t)
local bare=card.height
assert(card.row==0 and b.stored==458,"no buttons, no row")
-- Any kind and number of buttons: the card grows and shrinks, the text starts below the row.
b:Set(WAVE,TALK) frame(.016) compact(f,c,t)
assert(inside(b)==1 and card.height==math.ceil(bare+card.row) and card.row>=30*.8 and card.title.anchor[5]==-34-card.row)
assert(card.detail.text:find("/wave",1,true) and b.stored==458,"Zygor's stored position changed")
local one=card.height
local calm=fb.writes+b.Buttons[1].writes+b.Buttons[1].overlay.writes
tick() tick() assert(fb.writes+b.Buttons[1].writes+b.Buttons[1].overlay.writes==calm,"writes without a change")
b:Set(WAVE,KILL,TALK) frame(.016) compact(f,c,t) assert(inside(b)==1 and card.height==one)
local many={} for i=1,26 do many[i]=i%2==0 and KILL or TALK end
b:Set(unpack(many)) frame(.016) compact(f,c,t)
do local rows,columns=inside(b) assert(rows==3 and columns==10 and card.height>one) end
b:Set(KILL) frame(.016) assert(inside(b)==1 and card.height==one)
b:Set() frame(.016) compact(f,c,t) assert(card.row==0 and card.height==bare)
b:Set(WAVE) frame(.016) inside(b)
-- Long text and the folded card leave the row where it is.
local place=fb.points[1][5]
line.parent.lines[2].label.text=("Perform the /wave emote. "):rep(8) tick() inside(b) assert(fb.points[1][5]==place)
click(card.fold) assert(card.height==math.ceil(30+card.row) and fb.points[1][5]==place) inside(b)
click(card.fold) inside(b)
-- In combat neither the bar nor the row changes, also when the step does.
combat=true event("PLAYER_REGEN_DISABLED")
local row,height=card.row,card.height
line.label.text="Next step" tick() tick() inside(b) assert(card.row==row and card.height==height)
combat=false event("PLAYER_REGEN_ENABLED") tick() compact(f,c,t) assert(card.title.text=="Next step") inside(b)
-- The card moves with its host, the bar follows.
card.GetLeft=function() return 1200 end card.GetTop=function() return 900 end
combat=true tick() assert(fb.points[1][5]==place) combat=false tick() inside(b)
card.GetLeft,card.GetTop=nil,nil tick() inside(b)
-- Zygor places and stores its bar again after a step change; the row wins, the stored spot is Zygor's.
fb.snapped=true b:SavePosition() assert(b.stored==500) inside(b)
click(card.quests) b:Native(500)
click(back) inside(b)
click(card.details) b:Native(500)
click(back) inside(b) assert(b.stored==500)
-- Items and emotes of the step itself: compact only when their button is really there.
ui,f,c,t,line=scenario()
b,fb=bar(true)
tick() compact(f,c,t)
line.goal={action="use",itemid=168410,status="incomplete"}
tick() assert(card.shown,"short wait for Zygor's button")
b:Set(ITEM) tick() compact(f,c,t) inside(b)
b:Set(ITEM,KILL) tick() compact(f,c,t) inside(b)
b:Set() for _=1,4 do tick() end compact(f,c,t) assert(fb.points[1][4]==458 and card.row==0,"text stays without a button")
b:Set(WAVE) line.goal={action="text",script='DoEmote("WAVE")',status="incomplete"} tick() compact(f,c,t)
line.goal.script="SomeAddonCall()" tick() compact(f,c,t) inside(b)
-- Bar switched off in Zygor: no row. Zygor's window has no button for it either, so the text stays in the card.
line.goal.script='DoEmote("WAVE")' z.db.profile.enable_actionbar=false tick() compact(f,c,t) b:Native(458)
line.goal={action="get",status="incomplete"} tick() compact(f,c,t) assert(card.row==0) b:Native(458)
z.db.profile.enable_actionbar=nil tick() compact(f,c,t) inside(b)
settings.compactGuide=false tick() normal(f,c,t) b:Native(458)

-- Zentrale #28: arrow and arrival marker. Only textures and fonts, also in combat.
ui,f,c,t,line=scenario()
do
    local function tex() return {alpha=1,shown=true,IsForbidden=function() return false end,SetAlpha=function(s,v) s.alpha=v end,
        SetTexture=function(s,v) s.file=v end,SetTexCoord=function(s,...) s.crop={...} end,SetSize=function(s,v) s.size=v end,
        SetVertexColor=function(s,...) s.color={...} end,SetPoint=function() end,Show=function(s) s.shown=true end,
        Hide=function(s) s.shown=false end,SetRotation=function(s,v) s.angle=v end} end
    local made={}
    local function text() return {GetFont=function() return "zygor",11,"" end,SetFont=function(s,v) s.file=v end} end
    local arrow={IsForbidden=function() return false end,special=tex(),title=text(),desc=text(),
        arrow={arr=tex(),arrspecular=tex(),IsForbidden=function() return false end,
            CreateTexture=function() local x=tex() made[#made+1]=x return x end}}
    function arrow:ShowTraveling() self.specialmode=nil self.arrow.arrspecular:SetAlpha(.7) end
    function arrow:ShowSpecial(kind) self.specialmode=kind self.special:SetTexture("specials") self.special:SetSize(50) end
    z.Pointer={ArrowFrame=arrow}
    tick()
    local needle=made[1]
    arrow:ShowTraveling(0,1.5,20)
    assert(needle.shown and needle.angle==1.5 and arrow.arrow.arr.alpha==0 and arrow.arrow.arrspecular.alpha==0)
    combat=true arrow:ShowTraveling(0,2.5,20) assert(needle.angle==2.5) combat=false
    arrow:ShowSpecial("here") assert(arrow.special.file:find("BeaconDiamond",1,true) and arrow.special.color[1]==.5)
    arrow:ShowSpecial("taxi") assert(arrow.special.file=="specials" and arrow.special.size==50 and arrow.special.color[1]==1)
    arrow:ShowTraveling(0,1,20)
    settings.compactGuide=false tick() event("PLAYER_ENTERING_WORLD")
    assert(not needle.shown and arrow.arrow.arr.alpha==1 and arrow.title.file=="zygor")
    arrow:ShowTraveling(0,1,20) assert(not needle.shown and arrow.arrow.arr.alpha==1)
    arrow:ShowSpecial("here") assert(arrow.special.file=="specials")
    settings.compactGuide=nil event("PLAYER_ENTERING_WORLD") arrow:ShowTraveling(0,1,20) assert(needle.shown and #made==2)
end
-- The arrow belongs to the card, not to the quest list, the original or the switched off view.
ui,f,c,t,line,project=scenario()
do
    local at
    project.GuideArrow.Place=function(viewer,host) assert(viewer==z and host==card and not combat) at="card" end
    project.GuideArrow.Release=function() at="zygor" return true end
    tick() assert(at=="card")
    click(card.details) assert(at=="zygor" and back.shown and back.label.text=="‹ Kompakt") click(back) assert(at=="card")
    click(card.quests) assert(at=="zygor") click(back) assert(at=="card")
    combat=true at=nil tick() assert(not at) combat=false
    ui.SetGuideMode(false) assert(at=="zygor") ui.SetGuideMode(true) assert(at=="card")
end
-- Forever arrangement (zentrale #52): card and way back share the left edge of the tracker, the way back stands below its last
-- visible part. A longer list, a folded one and an indented module keep it there.
do
    local ui,f,c,t=scenario("missing")
    ui.LookPlaced=function() return true end
    t.GetLeft=function() return 20 end
    local function part(left,bottom)
        local w=native("part",t)
        w.GetLeft=function() return left end w.GetBottom=function() return bottom end
        return w
    end
    t.Header=part(20,1300)
    local quests,world=part(20,1100),part(26,900)
    world.shown=false
    t.modules={quests,world}
    env.ZGV,installed=z,true
    event("ADDON_LOADED",z.name)
    assert(card:IsVisible() and card.anchor[1]=="TOPLEFT" and card.anchor[2]==t and card.anchor[3]=="TOPLEFT" and card.anchor[4]==0)
    ui.ToggleGuideQuests()
    local function below(p,x) local a=back.anchor
        assert(back:IsVisible() and a[1]=="TOPLEFT" and a[2]==p and a[3]=="BOTTOMLEFT" and a[4]==x and a[5]==-10) end
    below(quests,0)
    world.shown=true tick() below(world,-6)
    quests.shown,world.shown=false,false tick() below(t.Header,0)
    click(back)
    assert(card:IsVisible() and not back:IsVisible())
end
print("Retail guide: simulated 9.6 UI, redraws, bounded grace, no quest flash, slash, navigation, combat + rollback OK")
