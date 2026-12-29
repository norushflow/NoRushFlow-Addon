
local root=assert(arg[1])
local NRF={char={}}
local P={client="Retail",Inline=function(_,en)return en end}
P.Register=function(_,_,cb) cb(nil,NRF) end
local function loadmod(n) assert(loadfile(root.."/Shared/Modules/"..n..".lua"))(nil,P) end
NUM_ACTIONBAR_PAGES=6; NUM_ACTIONBAR_BUTTONS=12; NUM_ACTIONBAR_SLOTS=180; MAX_ACCOUNT_MACROS=120
local names={
 [33917]="Mangle",[77758]="Thrash",[6807]="Maul",[192081]="Ironfur",[22842]="Frenzied Regeneration",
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
local slots={[61]={kind="macro",id=121},[99]={kind="spell",id=123456},[75]={kind="spell",id=123457}}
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
loadmod("BarDPSPlacement")
local B,T=NRF.Bars,NRF.Bars.Tartarus
T.LinkedClicks=function()return {} end
T.UniqueKey=function(key,link)return link.command and GetBindingKey(link.command)==key end
T.cleanse={};T.area={};T.keepOnly={};T.stealth={}
T.skills={DRUID={core={33917,77758,6807},def={192081,22812},kick={106839},taunt={6795},move={1850,106898}}}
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
assert(B.DPSPlacement.ConfirmedF()==record)
assert(not B.ValidSlot(97))
local p=B.Preview()
local by={}
for _,c in ipairs(p.changes)do by[c.slot]=c end
assert(by[97] and by[97].after.id~=33917 and by[97].after.id~=6807)
assert(not by[98] and not by[99] and not by[75])
assert(by[100].after.id==106839 and by[101].after.id==6795)
assert(by[73].after.id==5221 and by[74].after.id==1822)
for _,c in ipairs(p.changes)do assert(c.after.id~=192081 and c.slot~=61 and c.slot~=62)end
assert(B.Confirm(true)); assert(slots[100].id==106839 and slots[61].id==121 and slots[99].id==123456)
assert(B.Undo()); assert(not slots[100] and not slots[73] and slots[61].id==121 and slots[99].id==123456)
assert(B.Preview()); slots[100]={kind="spell",id=55555};assert(not B.Confirm(true));assert(slots[100].id==55555);slots[100]=nil
combat=true; assert(not B.Preview()); combat=false
activeForm=1; assert(not B.Preview()); activeForm=0
wrongPage=true; local p2=B.Preview(); for _,c in ipairs(p2.changes)do assert(c.formPage~=9)end; wrongPage=false
qualifying=false; local p3=B.Preview(); for _,c in ipairs(p3.changes)do assert(c.formPage~=7)end; qualifying=true
slots[61]=nil;B.state.protected[61]=true
local p4=B.Preview(); local hasBearDamage,hasNormalDamage=false,false
for _,c in ipairs(p4.changes) do
    if c.slot==97 and c.after.id==33917 then hasBearDamage=true end
    if c.slot==1 and c.after.id==33917 then hasNormalDamage=true end
end
assert(hasBearDamage and hasNormalDamage and not p4.formsRequireF)
local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a)do if not equal(v,b[k]) then return false end end
    for k,v in pairs(b)do if not equal(v,a[k]) then return false end end
    return true
end
NRF.MacroTools.Equal=equal
B.state.protected[61]=nil
local prepare=false
NRF.PrepareDPSSequence=function()return prepare end
local pending=B.Preview()
assert(pending.formsRequireF and #pending.dps.actions==1 and pending.dps.actions[1].key=="F")
assert(not B.Confirm(true)); assert(not slots[61] and not slots[97] and not slots[73])
prepare=true
pending=B.Preview()
assert(pending.formsRequireF)
assert(B.Confirm(true)); assert(slots[61].id==121 and slots[97].id~=33917 and slots[73].id==5221)
assert(B.Undo()); assert(not slots[61] and not slots[97] and not slots[73])
print("PASS: proposed F commits before utility; failed F setup changes no bar; combined Undo restores both pages and F")
print("PASS: verified F, Bear/Cat placement, no F/G overwrite, DPS fallback, occupied/protected, stale/combat/active-form, page and known-form guards, undo")


local function resetDPS()
    slots[61]={kind="macro",id=121}
    B.state.protected[61]=nil
end
resetDPS()
button("SHIFT-E","MULTIACTIONBAR2BUTTON1","MultiBarBottomRightButton",1,49,12)
button("SHIFT-Q","MULTIACTIONBAR2BUTTON2","MultiBarBottomRightButton",2,50,24)
button("SHIFT-7","MULTIACTIONBAR2BUTTON3","MultiBarBottomRightButton",3,51,36)
slots[49]={kind="spell",id=102793}
B.state.protected[49]=true
slots[50]={kind="spell",id=132469}
local function bySlot(plan)
    local out={}
    for _,c in ipairs(plan.changes)do out[c.slot]=c end
    return out
end
local p=B.Preview()
local out=bySlot(p)
assert(out[102].after.id==106898 and out[78].after.id==106898) -- same Q role on mutually exclusive pages
assert(out[77].after.id==1850) -- Cat 7 keeps Dash without adding its fixed copy
for _,c in ipairs(p.changes)do
    assert(c.after.id~=102793 and c.after.id~=132469 and c.after.id~=192081)
    assert(c.slot~=49 and c.slot~=50 and c.slot~=51 and c.slot~=61 and c.slot~=62)
end
assert(B.Confirm(true)); assert(slots[102].id==106898 and slots[78].id==106898 and slots[77].id==1850)
assert(slots[49].id==102793 and slots[50].id==132469)
assert(B.Undo()); assert(not slots[102] and not slots[78] and not slots[77] and slots[49].id==102793)
B.state.protected[49]=nil;slots[49]=nil;slots[50]=nil
-- A fixed-row proposal and the two independently visible pages participate
-- in the same model; changing it after Preview must never silently Confirm.
T.skills.DRUID.cd={102793}
local plain=B.Preview(); local plainSlots=bySlot(plain)
assert(plainSlots[49] and plainSlots[49].after.id==102793)
for _,c in ipairs(plain.changes)do if c.formPage then assert(c.after.id~=102793)end end
slots[49]={kind="spell",id=102793}
assert(not B.Confirm(true));assert(not slots[102] and not slots[78]);slots[49]=nil
-- Unreadable Cat cell disables Cat proposals only. An unreadable calibrated
-- fixed cell conservatively disables form proposals entirely.
local get=GetActionInfo
GetActionInfo=function(slot)if slot==75 then error("unreadable Cat cell")end return get(slot)end
local partial=B.Preview(); assert(bySlot(partial)[102] and not bySlot(partial)[78])
GetActionInfo=function(slot)if slot==49 then error("unreadable fixed cell")end return get(slot)end
local blocked=B.Preview();for _,c in ipairs(blocked.changes)do assert(not c.formPage)end
GetActionInfo=get
-- An already occupied duplicate on the form is not retroactively cleared or
-- moved, even when manually linked, and Undo does not affect it.
slots[49]={kind="spell",id=102793};slots[79]={kind="spell",id=102793}
local duplicate=B.Preview();assert(not bySlot(duplicate)[79])
assert(B.Confirm(true));assert(slots[79].id==102793);assert(B.Undo());assert(slots[79].id==102793)
print("PASS: fixed protected/occupied spell dedup, proposed fixed utility, contextual Q Roar, Cat Dash 7, stale/partial read and no retroactive removal")
slots[7],slots[79],slots[103]=nil,nil,nil
B.state.protected[7],B.state.protected[79],B.state.protected[103]=true,nil,true
assert(T.FormSlot("E",9)==nil)
local bear,status,action,toggle=T.FormCell("E",9)
assert(bear==103 and status=="protected" and action.kind=="empty" and toggle)
assert(T.FormCell("E",7)==79)
assert(not T.ToggleFormProtection("E",9,79,"protected"))
B.Preview()
assert(T.ToggleFormProtection("E",9,bear,status))
assert(B.preview==nil and not B.state.protected[103] and B.state.protected[7] and not B.state.protected[79])
slots[103]={kind="spell",id=132469}
local _,os,_,ot=T.FormCell("E",9)
assert(os=="occupied" and not ot)
assert(not T.ToggleFormProtection("E",9,103,os))
assert(slots[103].id==132469 and slots[49].id==102793 and slots[61].id==121)
activeForm=1
_G.ActionButton7.action=103
local read,rs,_,rt=T.FormCell("E",9)
assert(read==103 and rs=="occupied" and not rt)
local cr,_,_,ct=T.FormCell("E",7)
assert(cr==79 and not ct)
assert(not T.ToggleFormProtection("E",7,79,"empty") and not B.state.protected[79])
_G.ActionButton7.action=7
assert(T.FormCell("E",9)==nil)
activeForm=0
wrongPage=true; assert(T.FormCell("E",9)==nil); wrongPage=false
combat=true; assert(T.FormCell("E",9)==nil); combat=false
assert(T.FormCell("SHIFT-E",9)==nil and T.FormCell("F",9)==nil)
print("PASS: E is isolated on three pages; safety guards, fixed Shift-E and F preserved")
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
loadmod("BarTartarusMenu")
T.ClickRow=function() return {} end
B.ClassNotice=function() return "Class notes" end
T.Labels({unreadable="Unreadable",protected="Protected",empty="Empty",occupied="Occupied",extra="Extra"},function(_,en)return en end)
local frame={tartarus=widget(),info=widget(),style={Select=function()end,Divider=widget}}
T.CreateMenu(frame,function(_,_,_,label,fn)local w=widget();w.label=label;w.click=fn;return w end,widget,function()end)
B.RefreshMenu=function() T.Refresh(frame) end
T.Refresh(frame)
local panel=frame.tartarus
assert(panel.formTabs[0].visible and panel.formTabs[9].visible and panel.formTabs[7].visible)
local fixed=panel.keys["SHIFT-E"].label
panel.formTabs[9].click()
assert(panel.keys["E"].label=="E =" and panel.keys["SHIFT-E"].label==fixed)
panel.formTabs[7].click()
assert(panel.keys.E.formSlot==79 and panel.keys.E.label=="E +")
panel.keys.E.click(panel.keys.E,"RightButton")
assert(B.state.protected[79] and panel.keys.E.label=="E X" and not B.state.protected[103])
panel.formTabs[0].click()
assert(panel.keys.E.formSlot==nil and panel.keys.E.label=="E X")
NRF.RotationStore.Class=function()return "SHAMAN" end
T.Refresh(frame)
assert(not panel.formTabs[0].visible and not panel.formTabs[7].visible and not panel.formTabs[9].visible)
print("PASS: Keypad tabs and individual protection in simulated UI; fixed rows unchanged; regular classes unaffected")
