local env = setmetatable({unpack=unpack or table.unpack},{__index=_G})
env._G=env
local events,strip,win,client,combat
local function widget()
    local f={shown=true,alpha=1,mouse=true}
    function f:GetHeight() return 1200 end
    function f:GetStringWidth() return #self.text*8 end
    function f:SetText(s) self.text=s end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) assert(not combat); self.alpha=a end
    function f:IsMouseEnabled() return self.mouse end
    function f:EnableMouse(b) assert(not combat); self.mouse=b end
    function f:Hide() self.shown=false end
    function f:SetShown(b) self.shown=b end
    function f:IsShown() return self.shown end
    function f:SetScript(k,fn) self[k]=fn end
    f.HookScript=f.SetScript
    f.CreateTexture,f.CreateLine=widget,widget
    return setmetatable(f,{__index=function(_,k)
        if k:match("^Set") or k:match("^Register") or k=="ClearAllPoints" then return function() end end
    end})
end
env.GetLocale=function() return "deDE" end
env.InCombatLockdown=function() return combat end
env.UIParent,env.BagsBar,env.EditModeManagerFrame=widget(),widget(),widget()
env.EditModeManagerFrame:Hide()
local slot=widget()
env.BagsBar.GetChildren=function() return slot end
local free={0,1,4,6,1,0}
local size={20,6,6,6,6,4}
env.Enum={BagIndex={ReagentBag=5}}
env.C_Container={
    GetContainerNumSlots=function(i) return size[i+1] end,
    GetContainerNumFreeSlots=function(i) return free[i+1],i==4 and 1 or 0 end,
}
env.CreateFrame=function(kind,name,parent)
    local f=widget()
    if name then env[name]=f
    elseif kind=="Frame" and parent==win and win then strip=f
    elseif kind=="Frame" and not parent then events=f end
    return f
end
local UI={Style={Color={text={1},gold={1}},Window=function() end,Divider=widget},
    Text=widget,Public=function() return true end,
    Foreign=function(f,fn) if f then return pcall(fn,f) end return false end}
local NRF={}
local config={account={ui={}}}
function NRF.Register(_,_,fn) fn("NoRushFlow",UI,config) end
function NRF.CreateBagWindow(_,_,adapter) client=adapter end
local path="Forever/Modules/Bags.lua"
local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
chunk("NoRushFlow",NRF)
assert(not UI.StartPack() and env.BagsBar.alpha==1)
function NRF.ToggleBags()
    if not win then
        win=widget()
        env.NRFBagWindow=win
        client.window(win)
        strip:OnShow()
    else
        win:Hide()
        strip:OnHide()
    end
end
assert(UI.StartPack())
local pack=env.NoRushFlowForeverPack
assert(pack.shown and pack.label.text=="12 frei" and #pack.lines>10)
assert(not slot.mouse and env.BagsBar.alpha==0)
pack:OnClick("LeftButton")
assert(win.shown)
for i,n in ipairs(free) do assert(strip.cells[i].label.text==n.."/"..size[i]) end
free[5]=0
events:OnEvent("BAG_UPDATE_DELAYED")
assert(pack.label.text=="11 frei" and strip.cells[5].label.text=="0/6")
for i in ipairs(free) do free[i]=0 end
events:OnEvent("BAG_UPDATE_DELAYED")
assert(pack.label.text=="0 frei" and strip.cells[1].label.text=="0/20")
pack:OnClick("RightButton")
assert(slot.mouse and env.BagsBar.alpha==1)
pack:OnClick("LeftButton")
assert(not win.shown and not slot.mouse and env.BagsBar.alpha==0)
env.EditModeManagerFrame.shown=true
env.EditModeManagerFrame:OnShow()
assert(not pack.shown and slot.mouse and env.BagsBar.alpha==1)
env.EditModeManagerFrame:Hide()
env.EditModeManagerFrame:OnHide()
assert(pack.shown and not slot.mouse)
combat=true
local calls=0
env.ToggleAllBags=function() calls=calls+1 end
pack:OnClick("LeftButton")
assert(calls==1)
combat=false

-- 28.12.2026: bag button and bag window lay on bar 4, which stands upright at the right edge. As in Retail they end 10 units before it.
local function anchored(f) f.SetPoint=function(self,...) self.at={...} end return f end
anchored(pack)
env.UIParent.GetWidth=function() return 2000 end
env.UIParent.GetEffectiveScale=function() return 1 end
pack.GetScale=function() return 1.11 end
local bar=widget() env.MultiBarRight=bar
function bar:GetEffectiveScale() return 1 end
function bar:GetLeft() return 1952 end
events:OnEvent("EDIT_MODE_LAYOUTS_UPDATED")
assert(math.abs(pack.at[4]*math.max(.85,math.min(1.35,1200/1080))+58)<.1,"bag button on bar 4: "..pack.at[4])
local frame,point,x,y=NRF.KompaktBagAnchor()
assert(frame==env.UIParent and point=="BOTTOMRIGHT" and x==-58 and y==47,"bag window on bar 4")
-- 28.12.2026, played with test.64: the free slots reached into the meters (47). They end 8 units below them on every screen.
for _,height in ipairs({768,1080,1200,1440,2160}) do
    env.UIParent.GetHeight=function() return height end events:OnEvent("UI_SCALE_CHANGED")
    local scale=math.max(.85,math.min(1.35,height/1080)) local bottom=pack.at[5]*scale
    assert(bottom>=0 and math.abs(bottom+24*scale-39)<.1,"free slots in the meters at "..height..": "..bottom+24*scale)
end
env.UIParent.GetHeight=function() return 1200 end events:OnEvent("UI_SCALE_CHANGED")
-- Blizzard's bag bar is shown: the button stands left of it.
env.BagsBar.GetLeft=function() return 1700 end env.BagsBar.GetEffectiveScale=function() return 1 end
pack:OnClick("RightButton") assert(math.abs(pack.at[4]*1200/1080+310)<.1,"button on the bag bar") pack:OnClick("RightButton")
local top=widget() NRF.MeterTop=function() return top,"TOPRIGHT",0,8 end
frame,point,x,y=NRF.KompaktBagAnchor() assert(frame==top and point=="TOPRIGHT" and x==0 and y==8)
config.account.bags={rx=900,ry=300} -- Moved by hand: stays.
frame,point,x,y=NRF.KompaktBagAnchor() assert(frame==env.UIParent and point=="BOTTOMLEFT" and x==900 and y==300)
config.account.bags,NRF.MeterTop=nil,nil
bar:Hide() events:OnEvent("EDIT_MODE_LAYOUTS_UPDATED") assert(math.abs(pack.at[4]+36)<.01 and select(3,NRF.KompaktBagAnchor())==-36)
bar.shown=true bar.GetLeft=function() return 900 end assert(NRF.EdgeInset(36)==36,"a bar in the middle does not count")
print("Forever: pack toggle, bag capacities, specialty slots, edit mode and combat OK")
