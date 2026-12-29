-- Full addon login from the Retail TOC. Only synthetic UI objects, no client data.
local run,widget,interface=...
interface=interface or 120107
local env, ns, _, _, _, listeners = run(interface,{storage={NoRushFlowDB={Retail={ui={groupFrames=true,positions={},design="classic"}}}}})
local ui=ns.UI
env.CreateFrame = function(kind) return widget(kind) end
env.CreateFont = function() return widget("Font") end
for _, name in ipairs({ "UIParent", "Minimap", "MinimapCluster", "GameTooltip", "PlayerFrame",
    "TargetFrame", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }) do
    env[name] = widget(name)
end
env.RegisterStateDriver, env.RegisterUnitWatch, env.hooksecurefunc = function() end, function() end,
    function() end
env.C_Timer = { After = function() end, NewTicker = function() return widget("Ticker") end }
env.UnitHealth, env.UnitHealthMax = function() return 1 end, function() return 1 end
env.UnitPower, env.UnitPowerMax = function() return 1 end, function() return 1 end
env.UnitPowerType = function() return 0, "MANA" end
env.UnitClass = function() return "Druid", "DRUID" end
env.UnitName = function() return "Test" end
env.UnitLevel = function() return 80 end
env.UnitExists, env.UnitIsPlayer = function() return false end, function() return false end
env.UnitGroupRolesAssigned = function() return "NONE" end
env.GetNumGroupMembers, env.IsInRaid = function() return 0 end, function() return false end
env.GetGameTime = function() return 12, 0 end
env.C_SpecializationInfo = { GetSpecialization = function() return 1 end }
env.Enum = { PowerType = {} }
env.UnitCastingInfo, env.UnitChannelInfo = function() end, function() end
env.GetZoneText, env.GetSubZoneText = function() return "Zone" end, function() return "" end
env.PowerBarColor, env.RAID_CLASS_COLORS = {}, {}
local all, forbidden={},0
local function deny() forbidden=forbidden+1; error("unexpected native mutation or message read") end
local function make(kind,name,parent)
    local w=widget(kind)
    all[#all+1]=w
    w.parent,w.events,w.tex,w.a=parent,{},{},1
    function w:RegisterEvent(event) self.events[event]=true end
    function w:IsObjectType(t) return self.kind==t end
    function w:GetAlpha() return self.a end
    function w:SetAlpha(a) self.a=a end
    function w:SetSize(x,y) self.w,self.h=x,y end
    function w:SetPoint(...) self.point={...} end
    function w:SetColorTexture(...) self.tint={...} end
    function w:CreateTexture() local t=make("Texture",nil,self); self.tex[#self.tex+1]=t;return t end
    function w:IsForbidden() return self.blocked or false end
    function w:IsMouseOver() return self.over or false end
    return w
end
env.CreateFrame=make
local focus,shift,contact,nativeClicks,combat=false,false,0,{},false
local secret={}
env.issecretvalue=function(v) return v==secret end
env.InCombatLockdown=function() return combat end
env.NUM_CHAT_WINDOWS=3
env.IsShiftKeyDown=function() return shift end
env.GetChatWindowInfo=function(i) return ({"Allgemein","Kampflog","Privat"})[i] end
env.ChatFrameUtil={GetActiveWindow=function() return focus end, IsTabAlerting=function(tab) return tab.alert end}
env.ToggleFriendsFrame=function() contact=contact+1 end
env.BNGetNumFriends=function() return 12,4 end
env.ChatFrameMenuButton=make("Button")
env.EditModeManagerFrame=make("Frame")
env.EditModeManagerFrame:Hide()
env.SetChatWindowAlpha,env.SetChatWindowFontSize,env.ReloadUI=deny,deny,deny
local frames,boxes,tabs,backdrops,parts={},{},{},{},{}
local function click(tab,button)
    nativeClicks[#nativeClicks+1]={tab,button}
    if button=="LeftButton" then
        for i=1,2 do frames[i].shown=tabs[i]==tab end
    end
end
for i=1,3 do
    local base="ChatFrame"..i
    local f,box,tab,back=make("Frame"),make("EditBox"),make("Button"),make("Texture")
    frames[i],boxes[i],tabs[i],backdrops[i]=f,box,tab,back
    env[base],env[base.."EditBox"],env[base.."Tab"],env[base.."Background"]=f,box,tab,back
    back.a=.61
    f.TopTexture=make("Texture")
    f.LeftTexture=make("Texture")
    f.LeftTexture:Hide() -- already hidden by its owner
    f.RightTexture=make("Frame") -- a non-texture must never be touched
    env[base.."ButtonFrameBackground"]=make("Texture")
    f.BottomTexture=make("Texture")
    f.BottomTexture.IsProtected=function()return true end
    f.BottomTexture.Hide,f.BottomTexture.Show=deny,deny
    f.BottomLeftTexture=make("Texture")
    f.BottomLeftTexture.blocked=true
    f.BottomLeftTexture.Hide,f.BottomLeftTexture.Show=deny,deny
    f.isDocked=i<=2 and 1 or nil
    f.editBox,f.shown,f.bottom,f.width=box,i~=2,true,495
    f.fade,f.duration,f.spacing=true,28,2
    f.SetAlpha,f.SetScript,f.HookScript,f.GetMessageInfo,f.AddMessage,f.ScrollToBottom=deny,deny,deny,deny,deny,deny
    f.Hide,f.Show,f.SetShown=deny,deny,deny
    f.buttonFrame,f.ScrollBar=make("Frame"),make("Button")
    function f:GetWidth() return self.width end
    function f:GetFading() return self.fade end
    function f:SetFading(v) self.fade=v end
    function f:GetTimeVisible() return self.duration end
    function f:SetTimeVisible(v) self.duration=v end
    function f:AtBottom() return self.bottom end
    function f:GetSpacing() return self.spacing end
    function f:SetSpacing(v) self.spacing=v end
    function f:IsSelectingText() return self.selecting end
    tab.Click=click
    tab.SetScript,tab.HookScript=deny,deny
    function box:HasFocus() return focus==self end
    box.shown=false
    box.SetScript,box.HookScript,box.SetText,box.GetText,box.SetFocus,box.ClearFocus=deny,deny,deny,deny,deny,deny
    box.SetAttribute,box.SetPoint,box.ClearAllPoints,box.SetAlpha=deny,deny,deny,deny
    box.header=make("FontString")
    for _,s in ipairs({"Left","Mid","Right","FocusLeft","FocusMid","FocusRight"}) do
        local t=make("Texture")
        env[base.."EditBox"..s]=t
        if i==1 then parts[#parts+1]=t end
    end
end
local function source(fn,path) return fn and debug.getinfo(fn,"S").source:find(path,1,true) end
local tick
for _,w in ipairs(listeners) do
    if source(w.handler,"Kompakt/Skin.lua") and not next(w.events) then tick=function(dt) w.handler(w,dt or .1) end end
    if w.events.PLAYER_LOGIN and source(w.handler,"HUD/Core.lua") then w.handler(w,"PLAYER_LOGIN") end
end
assert(ui.started and tick,"login / skin tick")
local watch,footer,bubble,friends
for _,w in ipairs(all) do
    if w.events.CHAT_MSG_WHISPER then watch=w end
    if w.point and w.point[2]==frames[1] and w.point[3]=="BOTTOMLEFT" then footer=w end
end
assert(watch and footer and footer.shown, table.concat(ui.Kompakt.skinErrors," / "))
for _,w in ipairs(all) do
    if w.parent==footer and w.kind=="Button" and w.point then
        if w.point[4]==0 then bubble=w elseif w.point[4]==30 then friends=w end
    end
end
local function event(e) assert(watch.events[e]); watch.scripts.OnEvent(watch,e,secret) end
local function link(index)
    for _,w in ipairs(all) do if w.parent==footer and w.tab==tabs[index] then return w end end
end
local f,box,tab,back=frames[1],boxes[1],tabs[1],backdrops[1]
assert(bubble and friends and not link(1) and not back.shown and back.a==.61 and tab.a==0 and f.duration==10 and f.fade,"idle")
assert(backdrops[3].shown and backdrops[3].a==.61 and frames[3].duration==28 and env.ChatFrame3EditBoxLeft.a==1,"undocked")
friends.scripts.OnClick(friends)
assert(contact==1)
footer.over=true
bubble.scripts.OnClick(bubble)
local one,two=assert(link(1)),assert(link(2))
assert(one.shown and two.shown and one.text.label=="Allgemein" and two.text.label=="Kampflog" and not f.fade,"reading")
two.scripts.OnClick(two,"LeftButton")
two.scripts.OnClick(two,"RightButton")
assert(not f.shown and frames[2].shown and #nativeClicks==2 and nativeClicks[2][2]=="RightButton")
one.scripts.OnClick(one,"LeftButton")
assert(f.shown and not back.shown and back.a==.61 and not f.fade)
footer.over=false
f.over=true
tick()
assert(one.shown and not f.fade and tab.a==0)
f.over=false
f.bottom=false
tick()
assert(not f.fade and one.shown and f.ScrollBar.a==1,"scrolling")
f.bottom,f.selecting=true,true
tick()
assert(not f.fade)
f.selecting=false
tick()
assert(f.fade and not one.shown)
focus,box.shown=box,true
tick()
assert(not footer.shown and not f.fade and box.a==1 and box.header.a==1 and #box.tex==2 and box.tex[1].shown)
for _,t in ipairs(parts) do assert(t.a==0) end
tick()
assert(#box.tex==2,"no extra plate")
focus,box.shown=false,false
tick()
assert(footer.shown and not box.tex[1].shown and f.fade)
-- The keyboard opens the real edit box. Blizzard's simultaneous mouse fade
-- advances every rendered frame, even between skin passes. Also model a
-- running fade that started just before the skin took over.
for _,fps in ipairs({30,60,120,144}) do
    local dt=1/fps
    focus,box.shown,f.over=box,true,true
    local original=back.a
    for i=1,fps do
        if back.shown then back:SetAlpha(math.min(.25,i*dt*.25/.15)) end
        f.TopTexture:SetAlpha(i/fps)
        tick(dt)
        assert(not back.shown and not f.TopTexture.shown and not env.ChatFrame1ButtonFrameBackground.shown)
        assert(f.RightTexture.shown and not f.LeftTexture.shown)
        assert(back.a==original and f.TopTexture.a==i/fps,"native fade changed")
        if i>fps*.1 then assert(not footer.shown and box.tex[1].shown and box.a==1 and box.header.a==1) end
    end
    focus,box.shown,f.over=false,false,false
    tick()
end
-- Replaced texture, gamepad, and temporary native display must restore
-- only art the addon actually hid. Alpha changes belong to the client.
local replacement=make("Texture")
env.ChatFrame1Background=replacement
tick()
assert(back.shown and not replacement.shown)
replacement:SetAlpha(.37)
f.HasGamepadFocus=function() return true end
tick()
assert(replacement.shown and replacement.a==.37 and not footer.shown and not f.LeftTexture.shown)
f.HasGamepadFocus=nil
tick()
assert(not replacement.shown and replacement.a==.37 and footer.shown)
env.ChatFrame1Background=back
tick()
assert(replacement.shown and replacement.a==.37 and not back.shown)
event("CHAT_MSG_WHISPER")
tick(9.8)
assert(not f.fade and not one.shown)
tick(.3)
assert(f.fade)
tabs[2].alert=true
tick()
assert(tabs[2].a==1)
tabs[2].alert=false
tab.over=true
tick()
assert(tab.a==1 and not footer.shown)
tab.over=false
f.over,shift=true,true
tick()
assert(tab.a==1 and back.shown and back.a==.61 and f.duration==28 and f.spacing==2 and not footer.shown,"native fallback")
for _,t in ipairs(parts) do assert(t.a==1) end
assert(f.TopTexture.shown and env.ChatFrame1ButtonFrameBackground.shown and not f.LeftTexture.shown)
shift=false
f.width=120
tick()
assert(tab.a==1 and not footer.shown,"native tabs when narrow")
f.width=495
event("UPDATE_CHAT_WINDOWS")
assert(footer.shown and two.shown)
frames[2].isDocked=nil
event("UPDATE_FLOATING_CHAT_WINDOWS")
assert(not two.shown and backdrops[2].shown and backdrops[2].a==.61 and frames[2].duration==28)
f.over=false
env.EditModeManagerFrame:Show()
tick()
assert(not footer.shown and back.shown and back.a==.61)
env.EditModeManagerFrame:Hide()
tick()
assert(footer.shown)
f.bottom=secret
tick()
assert(not footer.shown and back.shown and back.a==.61)
f.bottom=true
combat=true
event("CHAT_MSG_RAID_WARNING")
assert(footer.shown and not f.fade)
tick(11)
assert(f.fade)
-- zentrale #52: messages never fade in a dungeon, whatever the state; outside the saved fading is back.
local before=f.fade
for _,kind in ipairs({"party","raid","scenario","pvp","arena"}) do
    env.IsInInstance=function() return true,kind end
    tick(20)
    assert(not f.fade,kind..": chat fades in an instance")
    f.HasGamepadFocus=function() return true end
    tick(20)
    assert(not footer.shown and not f.fade and frames[3].fade,kind..": the game's own chat fades")
    f.HasGamepadFocus=nil
    tick(20)
    assert(footer.shown and not f.fade)
    f.bottom=secret
    tick(20)
    assert(not f.fade,kind..": hidden scroll value")
    -- Leaving while the game's own chat shows.
    env.IsInInstance=function() return false,"none" end
    tick(20)
    assert(f.fade and f.duration==28,kind..": earlier setting after leaving")
    f.bottom=true
    tick(20)
    assert(f.fade==before and f.duration==10)
end
env.IsInInstance=function() return true,"neighborhood" end
tick(20)
assert(f.fade,"housing is no dungeon")
env.IsInInstance=function() return false,"none" end
combat=false
env.NoRushFlowDB.Retail.ui.blizzardSkin=false
tick()
assert(not footer.shown and f.fade and back.shown and back.a==.61 and tab.a==1 and f.duration==28)
assert(f.TopTexture.shown and not f.LeftTexture.shown and f.RightTexture.shown)
assert(forbidden==0 and tab.Click==click)
print("Retail chat "..interface..": TOC login, idle, contacts, read, real tabs, focus, scroll, alert, undock, restore OK")
