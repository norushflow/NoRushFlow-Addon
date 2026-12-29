local staged, installed=assert(arg[1]),assert(arg[2])
local secret={}
local locale, class, spec, width, pending, combat="enUS", "SHAMAN", 262, 0, false, false
local availability, action, displayedName=true,1229376,"Single-Button Assistant"
local useInfo, useCollected, forceAPIMissing=false,false,false
local notices={}
local assistantAPI={IsAvailable=function() return availability, secret end, GetActionSpell=function() return action end}
local function slot(id)
    return {id=id, name=string.rep("x",width).."Spell"..id,icon=1}
end
local function noWrite() error("write attempted") end
local function mockEnvironment()
    return setmetatable({
        issecretvalue=function(x) return x==secret end,
        GetLocale=function()return locale end,
        InCombatLockdown=function()return combat end,
        print=function(s)notices[#notices+1]=s end,
        C_AssistedCombat=not forceAPIMissing and assistantAPI or false,
        C_Spell={
            GetSpellInfo=function(id)
                if id==1229376 then return useInfo and {name=displayedName,iconID=secret} or nil end
                return {name=slot(id).name, iconID=1}
            end,
            GetSpellName=function(id)assert(id==1229376);return displayedName end,
        },
        CreateMacro=noWrite, EditMacro=noWrite, DeleteMacro=noWrite,
        SetOverrideBindingClick=noWrite, ClearOverrideBindings=noWrite,
    },{__index=_G})
end
local function loadModules(filepath,compilerRoot)
    local nrf={
        RotationBrand={name="NRF",keyPrefix="NRFRot"},
        BlockHelpers={},
        CharacterRotation={Eligible=function(s)return s~=nil end},
        RotationStore={Class=function()return class end,Spec=function()return spec,"Selected" end,
            TalentChangePending=function()return pending end},
        GetRotationSpells=function()
            if useCollected then return {{name="Collected Assistant",assistant=1229376,icon=1}}, {} end
            return {},{}
        end,
    }
    local env=mockEnvironment()
    local project={client="Retail",Register=function(_,_,cb)cb("NoRushFlow",nrf)end,
        Inline=function(_,english)return english end}
    assert(loadfile(installed.."/Shared/Modules/ActionBarGame.lua","t",env))("NoRushFlow",project)
    nrf.Bars.Spellbook=function()return slot end
    nrf.Bars.Tartarus={RestorationHeal=function(s)return s end}
    assert(loadfile(compilerRoot.."/Retail/Modules/ActionBars/NRFRotationCompiler.lua","t",env))("NoRushFlow",project)
    assert(loadfile(filepath,"t",env))("NoRushFlow",project)
    nrf.StartRotationPresets({createRelease=noWrite, refreshRelease=noWrite, records=noWrite})
    return nrf
end
local nrf=loadModules(staged.."/Retail/Modules/ActionBars/NRFRotationPresets.lua",staged)
local old=loadModules(installed.."/Retail/Modules/ActionBars/NRFRotationPresets.lua",installed)
local function equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local profiles=0
for c,specs in pairs(nrf.RotationPresets.Retail) do
    for id in pairs(specs) do
        if type(id)=="number" then
            class,spec,availability=c,id,false
            local base=assert(nrf.RotationDrafts())
            local prior=assert(old.RotationDrafts())
            assert(equal(base.damage,prior.damage) and equal(base.heal,prior.heal))
            assert((base.caster~=nil)==(c=="DRUID" and id==104))
            if base.caster then
                local optional=base.caster
                optional.templateKind="caster"
                local caster=assert(nrf.RotationCompiler.Compile(optional))
                assert(not caster.runner and caster.body:find("[noform,harm,nodead]",1,true))
                assert(not caster.body:find("Single-Button Assistant",1,true))
                optional.templateKind=nil
            end
            availability=true
            local draft=assert(nrf.RotationDrafts())
            local report=nrf.RetailAssistantReport()
            assert(report.status=="ready" and report.assistantSteps==1)
            local incumbent=assert(old.RotationDrafts())
            assert(equal(draft.damage,incumbent.damage) and equal(draft.heal,incumbent.heal))
            assert(equal(draft.heal,base.heal))
            assert(#draft.damage.steps==#base.damage.steps+1)
            local compiler=nrf.RotationCompiler
            local plan=assert(compiler.Compile({key="NRFRot501",steps=draft.damage.steps,resetMode=draft.damage.resetMode,
                priority=draft.damage.priority,attack=draft.damage.attack}))
            assert(plan.body:find("/click NRFSequenceNRFRot501",1,true))
            local count=0
            for _, block in pairs(plan.runner.blocks) do
                assert(#block<=255)
                if block:find("Single-Button Assistant",1,true) then count=count+1 end
            end
            assert(count==1)
            local added=table.remove(draft.damage.steps)
            assert(added.name==displayedName and #added.macro<=255)
            assert(added.macro=="/cast [harm,nodead,nochanneling] "..displayedName)
            draft.damage.presetSig=base.damage.presetSig
            assert(equal(draft.damage,base.damage))
            profiles=profiles+1
        end
    end
end
assert(profiles==40)
class,spec="SHAMAN",262
availability=secret
assert(nrf.RetailAssistantReport().status=="availability-unverified")
availability=true
displayedName=string.rep("x",255)
assert(nrf.RetailAssistantReport().status=="assistant-too-long")
displayedName="Ein-Knopf-Assistent"
assert(nrf.RetailAssistantReport().spellName==displayedName)
combat=true
assert(nrf.RetailAssistantReport().status=="draft-unavailable")
print(profiles.." Retail profiles: one final step; base damage and healing unchanged")
