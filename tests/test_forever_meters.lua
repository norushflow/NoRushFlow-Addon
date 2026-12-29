-- ForeverbuddyMeter anchors, empty sessions, native-only values and explicit details.
local combat, native, writes, anchored = false, false, 0, 0
local timers, sessions, named, secret = {}, {}, {}, {}
local function widget()
    local w = {shown=true}
    function w:SetScript(name,fn) self[name]=fn end
    function w:SetText(value) self.text=value end
    function w:SetFormattedText(format,value) self.format,self.text=format,value end
    function w:SetValue(value) self.value=value end
    function w:SetMinMaxValues(_,max) self.max=max end
    function w:SetPoint(...) self.anchor={...} end
    function w:SetSize(width,height) self.width,self.height=width,height end
    function w:SetAllPoints(target) self.relative=target end
    function w:IsVisible() return self.shown end
    function w:IsShown() return self.shown end
    function w:SetShown(value) self.shown=value end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    w.CreateTexture=widget
    return setmetatable(w,{__index=function(_,key)
        if key:match("^[A-Z]") then return function() end end
    end})
end
local env=setmetatable({
    CreateFrame=function(_,name)
        local w=widget()
        if name then
            assert(not combat and not named[name])
            named[name]=w
        end
        return w
    end,
    UIParent=widget(), SlashCmdList={}, unpack=unpack or table.unpack,
    InCombatLockdown=function() return combat end,
    issecretvalue=function(x) return x==secret end,
    AbbreviateLargeNumbers=function(x) assert(x~=secret);return tostring(x) end,
    C_Timer={After=function(seconds,fn) timers[seconds]=fn end},
    C_CVar={GetCVarBool=function() return native end,
        SetCVar=function() assert(not combat);writes=writes+1;native=false end},
    C_DamageMeter={GetCombatSessionFromType=function(_,kind) return sessions[kind] end},
    Enum={DamageMeterType={DamageDone=1,HealingDone=2}, DamageMeterSessionType={Current=1,Overall=2}},
},{__index=_G})
local noOp=function() end
local NRF={db={meters={}}, char={}, L=setmetatable({},{__index=function(_,key) return key end}),
    Style={Text=widget, Button=function(w) return w end, Window=noOp, Bar=noOp, Divider=widget,
        Select=noOp, Color=setmetatable({},{__index=function() return {1,1,1,1} end})}}
local project={Register=function(client,component,load)
    assert(client=="Forever" and component=="NRF")
    load("NoRushFlow",NRF)
end, RefreshBagAnchor=function() assert(not combat);anchored=anchored+1 end}
local file="Forever/Modules/Meters.lua"
local load=setfenv and setfenv(assert(loadfile(file)),env) or assert(loadfile(file,"t",env))
load("NoRushFlow",project)
NRF.LoadMeters()
local M=NRF.Meters
local function event(name,arg) M.events:OnEvent(name,arg) end
local function flush(seconds)
    local fn=assert(timers[seconds])
    timers[seconds]=nil
    fn()
end
event("PLAYER_ENTERING_WORLD")
M.Toggle("details")
assert(writes==0 and not M.running)
M.Toggle()
flush(.2)
local d,h=M.windows[1],M.windows[2]
local right=assert(named.ForeverbuddyMeter2)
assert(h.relative==right and d.relative==named.ForeverbuddyMeter1 and anchored>0)
assert(right.height==195 and right.anchor[4]==-2 and right.anchor[5]==47)
-- Left of a bar that stands upright at the right edge, the damage window 8 units before the healing window (zentrale #80).
project.EdgeInset=function(usual) return math.max(usual,58) end
project.PlaceMeters()
assert(right.anchor[4]==-58 and h.summary.anchor[4]==-58 and d.summary.anchor[4]==-58,"meters on bar 4")
assert(d.relative.anchor[2]==right and d.relative.anchor[4]==-8)
local on,_,x,gap=project.MeterTop() assert(on==env.UIParent and x==-58 and gap==114,"the bag window stands above the two lines, never on one of them")
assert(not d.shown and not h.shown and not d.summary.shown and not h.summary.shown)
M.Toggle("details")
assert(d.shown and h.shown and d.note.shown)
assert(project.MeterTop()==right,"the bag window stands on the open meters")
M.Toggle("details")
assert(project.MeterTop()==env.UIParent)
sessions[2]={combatSources={{totalAmount=17},{totalAmount=33}},maxAmount=33}
event("DAMAGE_METER_CURRENT_SESSION_UPDATED")
flush(.2)
assert(h.summary.shown and h.total.text=="50" and not d.summary.shown)
h.summary:OnClick()
assert(h.shown and not d.shown and h.rows[2].shown and not h.summary.shown)
h.segment:OnClick()
assert(M.db.overall)
h.collapse:OnClick()
assert(h.summary.shown and not h.shown)
combat=true
event("PLAYER_REGEN_DISABLED")
sessions[1]={totalAmount=secret,maxAmount=secret,combatSources={
    {name=secret,totalAmount=secret,amountPerSecond=secret,classFilename=secret}}}
event("DAMAGE_METER_COMBAT_SESSION_UPDATED")
flush(.2)
assert(d.summary.shown and d.total.text==secret and d.total.format=="%.0f")
d.summary:OnClick()
assert(d.rows[1].value==secret and d.rows[1].max==secret and d.rows[1].name.text==secret)
assert(d.rows[1].rate.text==secret and d.rows[1].rate.format=="%.0f/s")
sessions[1].totalAmount=nil
d.collapse:OnClick()
assert(not d.shown and d.summary.shown and d.total.text=="–","only the player opens a window")
sessions[1].combatSources={}
for i=1,7 do sessions[1].combatSources[i]={totalAmount=i} end
event("DAMAGE_METER_COMBAT_SESSION_UPDATED")
flush(.2)
assert(d.summary.shown and d.total.text=="28" and h.summary.shown)
d.summary:OnClick()
d:OnMouseWheel(-1)
assert(d.offset==2 and d.rows[5].value==7)
-- 28.12.2026, played with test.64: first the two lines, then "double". One click opened both windows.
assert(d.shown and not h.shown and h.summary.shown,"a click on damage also opens healing")
d.collapse:OnClick() h.summary:OnClick()
assert(h.shown and not d.shown and d.summary.shown and not h.summary.shown)
assert(d.summary.anchor[4]==-(58+268) and d.summary.anchor[5]==54,"the line of damage lies on the healing window")
h.collapse:OnClick() d.summary:OnClick()
assert(h.summary.anchor[4]==-58 and h.summary.anchor[5]==81)
d.combat:OnClick()
assert(M.db.combatOnly and writes==1)
combat=false
event("PLAYER_REGEN_ENABLED")
flush(.2)
flush(8)
assert(not M.running and not d.shown and not h.summary.shown)
assert(M.db.open[1] and not M.db.open[2],"the choice of the player is lost after the fight")
d.collapse:OnClick()
M.Toggle("details")
assert(d.shown and h.shown)
M.Toggle("details")
flush(.2)
flush(8)
combat=true
event("PLAYER_REGEN_DISABLED")
flush(.2)
assert(d.summary.shown and h.summary.shown)
combat=false
event("PLAYER_REGEN_ENABLED")
sessions={}
event("DAMAGE_METER_RESET")
flush(.2)
assert(d.offset==0 and not d.summary.shown and not h.summary.shown)
native=true
event("CVAR_UPDATE","damageMeterEnabled")
assert(not M.db.active and not M.running and writes==1)
assert(not project.MeterTop())

-- 28.12.2026, played with test.62: both lines were gone in a short fight. A fight begins with an empty session, and the client can
-- leave the session unreadable for a while. The lines stay, count from zero and take the numbers as soon as they are there.
native=false M.db.combatOnly=false M.Toggle() flush(.2)
sessions={[1]={combatSources={{totalAmount=40}},maxAmount=40},[2]={combatSources={{totalAmount=9}},maxAmount=9}}
event("DAMAGE_METER_COMBAT_SESSION_UPDATED") flush(.2)
assert(d.summary.shown and h.summary.shown)
NRF.char.meterLog=nil
combat=true event("PLAYER_REGEN_DISABLED")
sessions={[1]={combatSources={}},[2]={combatSources={}}}
event("DAMAGE_METER_CURRENT_SESSION_UPDATED") flush(.2)
assert(d.summary.shown and h.summary.shown and d.total.text=="0","meter gone at the start of a fight")
sessions={} event("DAMAGE_METER_COMBAT_SESSION_UPDATED") flush(.2)
assert(d.summary.shown and h.summary.shown and d.total.text=="–","meter gone without a session")
sessions={[1]={combatSources=secret},[2]={combatSources=secret}} event("DAMAGE_METER_COMBAT_SESSION_UPDATED") flush(.2)
assert(d.summary.shown and d.total.text=="–","meter gone with an unreadable session")
sessions={[1]={combatSources={{totalAmount=12}},maxAmount=12}} event("DAMAGE_METER_COMBAT_SESSION_UPDATED") flush(.2)
assert(d.summary.shown and d.total.text=="12" and h.summary.shown)
combat=false event("PLAYER_REGEN_ENABLED") flush(.2)
assert(d.summary.shown and h.summary.shown)
local seen={} for _,entry in ipairs(NRF.char.meterLog) do if entry.line==1 then seen[#seen+1]=entry.why end end
assert(table.concat(seen," ")=="empty nosession unreadable shown",table.concat(seen," "))
for _=1,30 do combat=true event("PLAYER_REGEN_DISABLED") sessions={} flush(.2) sessions={[1]={combatSources={}}} event("DAMAGE_METER_COMBAT_SESSION_UPDATED") flush(.2) end
assert(#NRF.char.meterLog<=30)
NRF.char.meterLog=nil env.DamageMeter=widget() event("PLAYER_REGEN_DISABLED") flush(1)
assert(NRF.char.meterLog[1].fight=="line line" and NRF.char.meterLog[1].blizzard=="true" and NRF.char.meterLog[1].native=="false","Blizzard's meter beside ours is not noted")
d.summary:OnClick() assert(NRF.char.meterLog[2].open==1 and NRF.char.meterLog[2].by=="click")
print("test_forever_meters: ok")
