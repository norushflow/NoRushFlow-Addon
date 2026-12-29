
local root=assert(arg[1])
local NRF={char={}}
local P={client="Forever",Inline=function(_,en)return en end}
P.Register=function(_,_,cb) cb(nil,NRF) end
local function loadmod(n) assert(loadfile(root.."/Shared/Modules/"..n..".lua"))(nil,P) end
NUM_ACTIONBAR_PAGES=6; NUM_ACTIONBAR_BUTTONS=12; NUM_ACTIONBAR_SLOTS=180; MAX_ACCOUNT_MACROS=120
local names={
 [1082]="Claw",[99]="Roar",[779]="Swipe",[1328617]="Bear Skill",[407995]="Bear Area",[33917]="Mangle",[77758]="Thrash",[6807]="Maul",[192081]="Ironfur",[22842]="Frenzied Regeneration",
 [22812]="Barkskin",[106839]="Skull Bash",[6795]="Growl",[106898]="Stampeding Roar",
 [102401]="Wild Charge",[102793]="Ursol's Vortex",[132469]="Typhoon",[2908]="Soothe",[20484]="Rebirth",
 [5221]="Shred",[1822]="Rake",[22568]="Ferocious Bite",[1850]="Dash",[61336]="Survival Instincts",[5211]="Mighty Bash",
}
local spec,combat,wrongPage,qualifying=104,false,false,true
local activeForm=0
local spells,byID={},{}
for id,n in pairs(names) do local entry={id=id,name=n};spells[#spells+1]=entry;byID[id]=entry end
NRF.GetRotationSpells=function() return spells,byID end
NRF.RotationStore={Class=function()return "DRUID" end,Spec=function()return spec end,
    SpecKey=function()return spec end,TalentChangePending=function()return false end,Clone=function(v)return v end}
NRF.RotationTemplate=function()return {cycle={33917,77758,6807},cd={192081}},"Guardian",nil,nil,spec end
NRF.MacroTools={Library=function()return {max=18,entries={{}},owner={guid="Druid"},names={}} end,
    Ready=function()return true end,Equal=function(a,b)return a==b end}
NRF.RotationBrand={keyPrefix="NRFRot"}
NRF.RotationCompiler={IsAddonMacro=function(name)return name=="NRFRot7" end,ButtonName=function(name)return "NRFSequence"..name end}
local record={key="NRFRot7",templateKind="damage",label="Guardian",body="#showtooltip\n/click NRFSequenceNRFRot7",
    steps={{name="Mangle",macro="/cast Mangle\n/cast [combat] Ironfur"},{name="Thrash",id=77758},{name="SBA",assistant=1229376}}}
NRF.ReadDPSSequences=function()return {record},{},7 end
GetLocale=function()return "enUS" end
InCombatLockdown=function()return combat end
UnitClass=function()return "Druid","DRUID" end
UnitGUID=function()return "Druid" end
GetNumShapeshiftForms=function()return qualifying and 2 or 1 end
GetShapeshiftFormInfo=function(i)return 1,activeForm==i,true,i==1 and 5487 or 768 end
GetNumMacros=function()return 0,1 end
GetMacroInfo=function(i)if i==121 then return record.key,1,record.body end end
C_Macro={GetMacroName=function(i)return i==121 and record.key end}
local slots={[61]={kind="macro",id=121}}
local cursor
local function pickup(kind,id)cursor={kind=kind,id=id} end
ClearCursor=function()cursor=nil end
GetCursorInfo=function()
    if cursor then return cursor.kind,cursor.id,nil,cursor.id,cursor.id end
end
GetActionInfo=function(slot)if slots[slot] then return slots[slot].kind,slots[slot].id end end
PickupAction=function(slot)cursor=slots[slot]; slots[slot]=nil end
PlaceAction=function(slot)slots[slot],cursor=cursor,slots[slot] end
PickupMacro=function(id)pickup("macro",id) end
C_ActionBar={
    HasAction=function(slot)return slots[slot]~=nil end,GetActionBarPage=function()return 1 end,
    GetBonusBarOffset=function()return activeForm==1 and 3 or activeForm==2 and 2 or 0 end,
    HasBonusActionBar=function()return activeForm~=0 end,HasExtraActionBar=function()return false end,
    IsPossessBarVisible=function()return false end,
    GetBonusBarIndexForSlot=function(slot)
        if wrongPage and slot>=97 then return 8 end
        return math.floor((slot-1)/12)+1
    end
}
C_Spell={GetSpellInfo=function(id)return names[id] and {name=names[id]} end,PickupSpell=function(id)pickup("spell",id) end}
C_AssistedCombat={IsAvailable=function()return true end,GetRotationSpells=function()return {6807} end}
loadmod("ActionBarGame")
loadmod("BarTartarus")
loadmod("BarTartarusPlan")
loadmod("BarPlan")
loadmod("BarAssistant")

local B,T=NRF.Bars,NRF.Bars.Tartarus
T.LinkedClicks=function()return {} end
T.UniqueKey=function(key,link)return link.command and GetBindingKey(link.command)==key end
T.cleanse={};T.area={};T.keepOnly={};T.stealth={}
T.skills={DRUID={core={6807},def={22842},kick={5211},taunt={6795},move={1850}}}
B.ClassLocation=function()end
B.IsExtra=function()return false end
B.Configure={busy=false}
local links={}
B.state={enabled=true,profile="tartarus",slots={},managed={},protected={[98]=true},tartarus={role="tank",links=links}}
local binding={}
local function button(key,cmd,bar,i,slot,x)
    links[key]={slot=slot,bar=bar,command=cmd}
    binding[cmd]=key;binding[key]=cmd
    _G[bar..i]={bindingAction=cmd,action=slot,CalculateAction=function(self)return self.action end,
        IsForbidden=function()return false end,IsVisible=function()return true end,
        GetEffectiveScale=function()return 1 end,GetEffectiveAlpha=function()return 1 end,
        GetRect=function()return x,0,10,10 end}
end
GetBindingAction=function(key,active)return binding[key] end
GetBindingKey=function(key)return binding[key] end
for i,k in ipairs({"1","2","3","6","7","Q","E"})do button(k,"ACTIONBUTTON"..i,"ActionButton",i,i,i*12)end
button("F","MULTIACTIONBAR1BUTTON1","MultiBarBottomLeftButton",1,61,0)
button("G","MULTIACTIONBAR1BUTTON2","MultiBarBottomLeftButton",2,62,12)

B.state.managed={}
B.state.protected={}
B.state.tartarus.role="tank"
B.ClassStillAllowed=function()return true end
B.VerifyClass=function()return false end
NRF.MacroTools.Held=function()return false end
local function shape(form,page)
    activeForm=form
    for i=1,7 do _G["ActionButton"..i].action=(page-1)*12+i end
end
assert(T.KnowsForm(9,true) and T.KnowsForm(7,true))
-- Bear uses page 9 from the start, cat stays unknown until it was entered.
assert(T.SeenFormPage(9)==9 and T.FormSlot("E",9)==103 and not T.SeenFormPage(7) and not T.FormSlot("E",7))
shape(1,9)
local b1,b2=ActionButton1,ActionButton2
for i=1,7 do
    _G["ActionButton"..i].GetEffectiveAlpha=function()return activeForm==0 and 1 or 0 end
end
assert(b1.action==97 and b2.action==98 and not T.Visible(b1))
for i=2,7 do _G["ActionButton"..i].IsVisible=function()return false end end
assert(T.ObserveFormPage()==9, "empty buttons are hidden by Blizzard, their slots count")
b2.IsVisible=function()return true end
assert(T.ObserveFormPage()==9, "confirmed even at zero alpha")
assert(T.FormCell("1",9)==97 and not T.FormSlot("1",9), "view only while shifted")
for i=3,7 do _G["ActionButton"..i].IsVisible=function()return true end end
assert(T.FormCell("E",9)==103 and not T.FormSlot("E",9))
shape(2,8)
assert(T.ObserveFormPage()==8 and T.SeenFormPage(9)==9)
assert(T.FormCell("E",7)==91 and not T.FormSlot("E",7))
shape(0,1)
assert(T.FormSlot("E",9)==103 and T.FormSlot("E",7)==91)
assert(T.ToggleFormProtection("E",9,103,"empty"))
assert(B.state.protected[103] and not B.state.protected[91] and not B.state.protected[7])
assert(T.FormSlot("E",9)==nil)
assert(T.ToggleFormProtection("E",9,103,"protected"))
button("SHIFT-E","MULTIACTIONBAR2BUTTON1","MultiBarBottomRightButton",1,49,12)
slots[49]={kind="spell",id=1079}
local plan=assert(B.Preview())
local bear,cat
for _,c in ipairs(plan.changes) do
 if c.formPage==9 then bear=true;assert(c.after.id~=1079 and not c.after.assistant) end
 if c.formPage==7 then cat=true;assert(c.after.id~=1079 and not c.after.assistant) end
end
assert(bear and cat)
assert(B.Confirm(true)); assert(slots[97] and slots[85] and slots[49].id==1079 and slots[61].id==121)
assert(B.Undo()); assert(not slots[97] and not slots[85] and slots[49].id==1079 and slots[61].id==121)
shape(1,9); _G.ActionButton1.action=85
assert(not T.ObserveFormPage() and not T.SeenFormPage(9));shape(0,1)
assert(not T.FormSlot("E",9) and T.FormSlot("E",7)==91)
T.ClearFormPages();assert(T.FormSlot("E",7)==91) -- kept for the character
print("PASS: verified distinct Forever form pages; safe preview, confirm, undo, per-form protection, preserved F and fixed Shift-E")

local function widget()
    local w={}
    function w:SetText(value) self.label=value end
    function w:SetShown(value) self.visible=value end
    function w:SetEnabled(value) self.enabled=value end
    function w:Hide() self.visible=false end
    function w:SetScript(name,action) self[name]=action end
    function w:HookScript(name,action) self[name]=action end
    return setmetatable(w,{__index=function(_,k) if type(k)=="string" and k:match("^[A-Z]") then return function() end end end})
end
CreateFrame=widget
B.ClassNotice=function()return "Class notes" end
loadmod("BarTartarusMenu")
T.ClickRow=function()return {} end
T.Labels({unreadable="Unreadable",protected="Protected",empty="Empty",occupied="Occupied",extra="Extra"},function(_,en)return en end)
local frame={tartarus=widget(),info=widget(),style={Select=function()end,Divider=widget}}
T.CreateMenu(frame,function(_,_,_,label,fn)local o=widget();o.label=label;o.click=fn;return o end,widget,function()end)
B.RefreshMenu=function()T.Refresh(frame) end
T.Refresh(frame)
local panel=frame.tartarus
assert(panel.formTabs[7].visible and panel.formTabs[9].visible)
panel.formTabs[9].click()
assert(panel.keys.E.label=="E ?" and not panel.keys.E.enabled)
shape(1,9);T.Refresh(frame)
assert(panel.keys.E.label=="E +" and not panel.keys.E.enabled)
shape(0,1);T.Refresh(frame)
assert(panel.keys.E.label=="E +" and panel.keys.E.enabled)
panel.keys.E.click(panel.keys.E,"RightButton")
assert(panel.keys.E.label=="E X" and B.state.protected[103])
panel.formTabs[0].click();assert(panel.keys.E.formSlot==nil and not B.state.protected[7])
NRF.RotationStore.Class=function()return "ROGUE" end
T.Refresh(frame)
assert(not panel.formTabs[0].visible and not panel.formTabs[7].visible and not panel.formTabs[9].visible)
print("PASS: Keypad tabs, unverified/verified form states, read-only tabs while shifted, separate right-click, non-Druid hidden")
