-- The question "clear the bars" in our own window on Forever (zentrale #52), never in Blizzard's shared dialog.
local frames, log = {}, {}
local function widget(_, name)
    local f = {shown=true, scripts={}, name=name}
    f.Show=function(s) s.shown=true end
    f.Hide=function(s) local was=s.shown s.shown=false if was and s.scripts.OnHide then s.scripts.OnHide(s) end end
    f.IsShown=function(s) return s.shown end
    f.SetScript=function(s,k,v) s.scripts[k]=v end
    f.SetText=function(s,t) s.text=t end
    f.GetStringHeight=function() return 48 end
    f.SetHeight=function(s,h) s.height=h end
    frames[#frames+1]=f
    return setmetatable(f,{__index=function() return function() end end})
end
local dead=false
local windows=0
local env=setmetatable({CreateFrame=widget, UIParent={}, UISpecialFrames={}, StaticPopupDialogs={},
    UnitIsDeadOrGhost=function() return dead end, StaticPopup_Show=function() error("Blizzard's dialog") end},{__index=_G})
local project={}
local nrf={Style={menu={Window=function() windows=windows+1 end, Text=function() return widget() end, Button=function(b) return b end}}}
project.Register=function(client,space,fn) assert(client=="Forever" and space=="NRF") fn("NoRushFlow",nrf) end
local chunk=setfenv and setfenv(assert(loadfile("Forever/Modules/HUD/Dialog.lua")),env) or assert(loadfile("Forever/Modules/HUD/Dialog.lua","t",env))
chunk("NoRushFlow",project)
env.StaticPopupDialogs.A={text="%s",button1="Clear bars",button2="Cancel",
    OnAccept=function(_,d) log[#log+1]="yes"..d end, OnCancel=function(_,d,why) log[#log+1]="no"..d..why end}
local function said(want) assert(table.concat(log,",")==want,table.concat(log,",")) log={} end
local f=assert(project.ShowDialog("A","Clear 5?",nil,1))
assert(f:IsShown() and f.text.text=="Clear 5?" and f.accept.text=="Clear bars" and f.cancel.text=="Cancel" and f.height==134)
f.accept.scripts.OnClick() assert(not f:IsShown()) said("yes1")
project.ShowDialog("A","x",nil,2) f.cancel.scripts.OnClick() said("no2clicked")
project.ShowDialog("A","x",nil,3) f:Hide() said("no3clicked") -- Escape
project.ShowDialog("A","x",nil,4) project.ShowDialog("A","y",nil,5) said("no4override")
assert(f:IsShown() and f.text.text=="y") f.accept.scripts.OnClick() said("yes5")
f.accept.scripts.OnClick() said("")
dead=true assert(not project.ShowDialog("A","x",nil,6)) said("")
assert(windows==1 and env.UISpecialFrames[1]=="NoRushFlowForeverDialog" and #env.UISpecialFrames==1)
print("forever dialog OK")
