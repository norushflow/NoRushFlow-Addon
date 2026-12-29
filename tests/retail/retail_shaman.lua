-- Retail TOC, native spellbook records and real Tartarus menu callbacks.
-- Executed by tests/retail_tartarus_menu.lua <interface> <locale> shaman [source root].
local f,N,B,main,t,click,counts,send,made,interface,locale=...
local env=f.env
local wave=locale=="deDE" and "Welle der Heilung" or "Healing Wave"
local surge=locale=="deDE" and "Heilende Woge" or "Healing Surge"
local names={[8004]=surge,[77472]=wave,[61295]="Riptide",[1064]="Chain Heal",[1297769]=wave}
local function record(base,active)
    active=active or base
    return {itemType=1,actionID=base,spellID=active,name=names[active],isOffSpec=false,isPassive=false}
end
local slots,overrides,known,passive,offSpec
local function book(...)
    slots,overrides,known,passive,offSpec={...},{},{},{},nil
    for _,s in ipairs(slots) do
        known[s.spellID]=true
        overrides[s.actionID]=s.spellID
    end
end
env.Enum.SpellBookItemType.FutureSpell=2
local api=env.C_SpellBook
api.GetNumSpellBookSkillLines=function() return 1 end
api.GetSpellBookSkillLineInfo=function(i)
    assert(i==1)
    return {itemIndexOffset=0,numSpellBookItems=#slots,offSpecID=offSpec}
end
api.GetSpellBookItemInfo=function(i,bank) assert(bank==0) return slots[i] end
api.IsSpellKnown=function(id) return known[id] or false end
env.C_Spell.GetSpellInfo=function(id) if names[id] then return {name=names[id],spellID=id,iconID=133} end end
env.C_Spell.IsSpellPassive=function(id) return passive[id] or false end
env.C_Spell.GetOverrideSpell=function(id,spec,onlyKnown)
    assert(spec==0 and onlyKnown)
    return overrides[id] or id
end
local function preview()
    click(main.preview)
    local p=assert(B.preview)
    assert(p.spec==f.spec and p.tartarus)
    for _,item in ipairs(p.items) do if item.key=="3" then return p,item end end
    error("No key 3")
end
local function expect(spell,tag)
    local p,item=preview()
    if spell then
        assert(p.macro and p.macro.spell==spell and not item.reason, tag..": "..tostring(item.reason))
        assert(p.macro.healBody=="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..spell,tag)
        assert(item.slot==3 and t.summary.label:find(spell,1,true))
    else
        assert(not p.macro and item.reason=="noHeal",tag..": "..tostring(item.reason))
    end
    return p,item
end
assert(#N.RotationStore.Records()==0 and #f.list==0 and #f.account==0)
assert(t.shown and not B.Layout().macro and not B.Layout().links["3"])
book(record(8004,77472),record(61295),record(1064))

-- Simulate Blizzard loading the player spellbook; click NRF's actual Rotation tab.
local player=env.CreateFrame("Frame","PlayerSpellsFrame",env.UIParent)
local tabBook=env.CreateFrame("Frame",nil,player)
player.SpellBookFrame=tabBook
send("ADDON_LOADED")
local function findText(label,kind)
    for _,w in ipairs(made) do
        if w.kind==kind and w.label==label then return w end
    end
end
local tab=assert(findText("Rotation","Button"),"no Rotation tab attached")
click(tab)
local empty=assert(findText(locale=="deDE" and "Noch keine Folge. Starte mit „+ Neue Folge“." or "No sequence yet. Start with “+ New sequence”.","FontString"),"empty state")
assert(empty.shown and #N.RotationStore.Records()==0 and #f.list==0)
local new=assert(findText(locale=="deDE" and "+ Neue Folge" or "+ New sequence","Button"))
click(new)
counts(0,0,0)
assert(#N.RotationStore.Records()==0 and #f.list==0)
click(tab)
local list=N.RotationStore.Records()
local sample={label="Synthetic shaman sequence",key="NRFRot2",steps={{name=wave,icon=133}},body="/click NRFSequenceNRFRot2"}
list[1]=sample
click(tab)
local existing=assert(findText(sample.label,"FontString"))
assert(existing.shown and not empty.shown and #list==1 and list[1]==sample)
click(tab)
counts(0,0,0)
assert(#f.list==0)
list[1]=nil
print("PASS spellbook -> Rotation: no saved sequence, new draft without saving, existing Restoration record visible")
click(t.options.macro)
click(t.keys["3"])
assert(B.Layout().macro and B.Layout().links["3"].slot==3)
local p,i=preview()
print("Resto 264 | actionID 8004 -> spellID 77472 | no F/G |",i.reason or p.macro.spell,main.rows[1].label)
counts(0,0,0)
assert(p.macro and p.macro.spell==wave and p.macro.create and #p.changes==1 and i.slot==3, "replacement not offered")

local function replace() book(record(8004,77472),record(61295),record(1064)) end
expect(wave,"replacement")
local function unchanged()
    assert(f.bindings==0 and f.commands["3"]=="ACTIONBUTTON3" and f.commands.F=="MULTIACTIONBAR1BUTTON1" and
        f.commands.G=="MULTIACTIONBAR1BUTTON2" and f.commands["SHIFT-1"]=="MULTIACTIONBAR2BUTTON1")
end
-- A confirmed spellbook replacement may report its learned status on the base.
known[77472],known[8004]=false,true
expect(wave,"known base, confirmed active replacement")
book(record(77472))
expect(wave,"standalone wave")
book(record(8004))
expect(surge,"only surge actually learned")
book(record(8004),record(77472))
overrides[8004]=77472
expect(wave,"old base and active direct item")
book(record(8004),record(77472))
passive[8004]=true
expect(wave,"next valid choice after passive first")
book(record(8004),record(77472))
known[8004]=false
expect(wave,"next valid choice after unlearned first")
for _,id in ipairs({61295,1064,1297769}) do
    book(record(id))
    expect(nil,"never a fallback "..id)
    book(record(8004,id))
    expect(nil,"foreign replacement "..id)
end
book(record(61295,77472))
expect(nil,"wrong base")
book(record(77472,8004))
expect(nil,"reverse override")
replace()
overrides[8004]=8004
expect(nil,"disagreement")
replace()
overrides[77472]=61295
expect(nil,"chained change")
replace()
slots[1].name="Other"
expect(nil,"wrong name")
replace()
known[77472]=false
expect(nil,"unknown")
replace()
passive[77472]=true
expect(nil,"passive")
replace()
slots[1].isPassive=true
expect(nil,"passive in book")
replace()
slots[1].isOffSpec=true
expect(nil,"other spec item")
replace()
offSpec=262
expect(nil,"other skill line")
replace()
slots[1].itemType=2
expect(nil,"future")
replace()
slots[1].name=f.secret
expect(nil,"secret name")
replace()
known[77472]=f.secret
known[8004]=true
expect(nil,"secret status")
replace()
local override=env.C_Spell.GetOverrideSpell
env.C_Spell.GetOverrideSpell=function()error("foreign API failed") end
expect(nil,"unreadable replacement")
env.C_Spell.GetOverrideSpell=override
local getKnown=api.IsSpellKnown
api.IsSpellKnown=nil
expect(nil,"no verification API")
api.IsSpellKnown=getKnown
-- Recompute upon every Preview and Confirm. Changing the slot, spec, binding,
-- or replacement after Preview must never create a macro.
for _,mode in ipairs({"slot","key","spec","spell","combat","cursor"}) do
    replace()
    local test=expect(wave,mode)
    assert(test.macro.create)
    if mode=="slot" then f.bar[3]={kind="item",id=128}
    elseif mode=="key" then f.effective['3']="CLICK Other:LeftButton"
    elseif mode=="spec" then f.spec=262
    elseif mode=="spell" then overrides[8004]=61295
    elseif mode=="combat" then f.combat=true
    elseif mode=="cursor" then f.cursor={kind="spell",id=123} end
    click(main.confirm)
    if mode=="slot" then assert(f.bar[3].id==128) else assert(not f.bar[3]) end
    f.cursor,f.combat,f.spec,f.bar[3],f.effective['3']=nil,false,264,nil,nil
    counts(0,0,0)
end
replace()
B.state.protected[3]=true
local _,blocked=preview()
assert(blocked.reason=="protected" and not B.preview.macro)
B.state.protected[3]=nil
f.bar[3]={kind="spell",id=61295}
local _,occupied=preview()
assert(occupied.reason=="occupied" and not B.preview.macro)
f.bar[3]=nil
-- Explicitly linked F and G, with zero, one, or both foreign launchers.
click(t.keys.F)
click(t.keys.G)
assert(B.Layout().links.F.slot==61 and B.Layout().links.G.slot==62)
for mask=0,3 do
    for slot=61,62 do
        local key=slot==61 and "NRFRot1" or "NRFRot2"
        f.list[slot-60]={name=key,icon=134400,body="/click NRFSequence"..key}
        local set=slot==61 and mask%2==1 or slot==62 and mask>=2
        f.bar[slot]=set and {kind="macro",id=slot+60,name=key} or nil
    end
    local plan=expect(wave,"F/G state "..mask)
    assert(#plan.changes==1 and plan.changes[1].slot==3)
    counts(0,0,0)
end
assert(not N.char.presetKeys and not f.bar[49])
-- Both launcher macros can be verified, even with the same spell in the G sequence.
local rotation=N.RotationStore.Records()
N.char.presetKeys={damage="NRFRot1",heal="NRFRot2"}
rotation[1]={preset="damage",key="NRFRot1",body=f.list[1].body,steps={{name="Lightning Bolt"}}}
rotation[2]={preset="heal",key="NRFRot2",body=f.list[2].body,steps={{name=wave,mouseover=true}}}
local primary,secondary=f.bar[61],f.bar[62]
for mask=0,3 do
    f.bar[61]=mask%2==1 and primary or nil
    f.bar[62]=mask>=2 and secondary or nil
    local verified,item=expect(wave,"verified F/G state "..mask)
    assert(item.slot==3 and verified.macro.create and #verified.changes==1
        -- F and G are offered in the separate rotation preview: damage on F, for a healer the healing sequence on G (zentrale #80).
        and #verified.dps.actions==1-mask%2+(mask>=2 and 0 or 1) and (mask%2==1 or verified.dps.actions[1].key=="F")
        and (mask>=2 or verified.dps.actions[#verified.dps.actions].key=="G" and verified.dps.actions[#verified.dps.actions].role=="heal"))
    assert(B.Rotation(264).id==121 and B.Rotation(264,nil,"heal").id==122)
    counts(0,0,0)
end
rotation[1],rotation[2],N.char.presetKeys=nil,nil,nil
local first,second=f.bar[61],f.bar[62]
local expected="#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] "..wave
-- Matching text alone cannot prove ownership. A distinct existing macro
-- is preserved too, and a full character macro list remains manual.
f.list[3]={name="NRFHeal1",body=expected,icon=134400}
local foreign,reason=preview()
assert(foreign.macro.manual and reason.reason=="manual" and #foreign.changes==0)
f.list[3].body="/say private placeholder"
assert(expect(wave,"occupied macro name").macro.name=="NRFHeal2")
f.list[3]=nil
env.Constants.MacroConsts.MAX_CHARACTER_MACROS=2
local full=preview()
assert(full.macro.manual and #full.changes==0)
env.Constants.MacroConsts.MAX_CHARACTER_MACROS=30
counts(0,0,0)
env.CreateMacro=function(key,icon,body,character)
    assert(key=="NRFHeal1" and character and body==expected and not f.combat)
    f.creates=f.creates+1
    f.list[#f.list+1]={name=key,icon=icon,body=body}
    return 120+#f.list
end
local plan=expect(wave,"confirm")
assert(plan.macro.create and main.confirm.enabled)
assert(not B.Confirm(false))
counts(0,0,0)
click(main.confirm)
assert(f.bar[3] and f.bar[3].id==123 and f.list[3].body==expected and main.undo.enabled)
counts(1,0,1)
click(main.undo)
counts(1,1,1)
assert(not f.bar[3] and #f.list==3)
plan=expect(wave,"verified reuse")
assert(plan.macro.id==123 and not plan.macro.create)
click(main.confirm)
counts(2,1,1)
click(main.undo)
counts(2,2,1)
assert(not f.bar[3] and f.bar[61]==first and f.bar[62]==second and #f.list==3 and not f.bar[49])
unchanged()
assert(#N.RotationStore.Records()==0)
print("PASS",interface,locale,"direct and replacement, negative cases, F/G absent, unrelated and verified x4, ownership, stale x6, confirm, reuse, undo x2, no binding writes")
