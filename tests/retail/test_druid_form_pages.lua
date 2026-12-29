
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


if arg[2]=="integrated" then
    B.ClassNotice=function()return "Unavailable class spell" end
    loadmod("BarTartarusMenu")
    loadmod("BarMenu")
    B.RefreshMenu=nil -- synthetic model has no visual frame; render its exact preview text.
    local buff={id=1126,name="Mark of the Wild"}
    spells[#spells+1]=buff; byID[buff.id]=buff
    names[buff.id]=buff.name
    local clicks={}
    for i=1,5 do
        local key=T.clickKeys[i]
        clicks[key]={link={slot=62+i,command="MULTIACTIONBAR1BUTTON"..(2+i),bar="MultiBarBottomLeftButton"}}
    end
    T.ClickRow=function()return clicks end
    T.FindClick=function(key,known)
        local entry=(known or clicks)[key]; return entry and entry.link
    end
    slots[61]={kind="macro",id=121}
    slots[67]={kind="spell",id=55555} -- Rightmost occupied: choose next from the right.
    local prev=B.Preview()
    local lines=table.concat(T.Lines(prev,function(v)return v.name or "Empty" end),"\n")
    assert(lines:find("Bear · 1",1,true) and lines:find("Cat · 1",1,true),lines)
    assert(lines:find("Click slot 6  ·  Buff",1,true),lines)
    assert(B.Confirm(true)); assert(slots[66].id==1126 and slots[67].id==55555 and slots[61].id==121)
    assert(slots[100].id==106839 and slots[73].id==5221)
    assert(B.Undo()); assert(not slots[66] and not slots[100] and not slots[73] and slots[67].id==55555 and slots[61].id==121)
    print("PASS: real T.Labels/T.Lines render Bear/Cat/Buff; combined Confirm/Undo preserves rightmost occupied and F")
end

