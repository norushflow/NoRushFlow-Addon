-- Only synthetic characters, a sorted macro list and the existing two-client UI model.
local run, widgets = assert(loadfile("tests/test_bootstrap.lua"))("ui")
local function entry(name, body, icon)
    return {name=name, body=body or "/say test", icon=icon or 134400}
end
local function clone(data)
    if type(data) ~= "table" then return data end
    local out = {}
    for k,v in pairs(data) do out[k] = clone(v) end
    return out
end
local function click(b)
    assert(b and b:IsShown() and b.scripts.OnClick, "missing button")
    b.scripts.OnClick(b)
end

local function model(interface, locale, early, trace, character)
    local f = {account={entry("Shared")}, list={}, bar={}, keys={}, clicks={}, selected=1, tab=2,
        deletes={}, creates={}, reads=0, guid="Player-0-Test", base=120, class="MONK", spec=268}
    local loaded = early=="loaded"
    local storage = loaded and {MacroFrame={}, InCombatLockdown=function() return true end} or {}
    if character then storage.NoRushFlowCharDB={[interface==16001 and "Forever" or "Retail"]={buddy=character}} end
    local env, spaces, fire, _, project = run(interface, {locale=locale, project=interface==16001 and 18 or 1,storage=storage})
    local made = widgets(env)
    if trace then trace(env) end
    local N = spaces.NRF
    f.project = project
    local M = N.MacroTools
    local bootstrap = fire
    fire = function(event, ...)
        bootstrap(event, ...)
        if f.event then f.event(event, ...) end
    end
    f.M, f.N, f.env, f.fire = M, N, env, fire
    env.InCombatLockdown = function() return f.combat == true end
    env.GetTime = env.GetTime or function() return 1 end
    env.UnitGUID = function() return f.guid end
    env.UnitFullName = function() return "Test", "Model" end
    env.UnitClass = function() return "Test", f.class end
    env.GetSpecializationInfo = function() return f.spec, "Spec" end
    env.GetCursorInfo = function() return f.cursor end
    env.Constants = {MacroConsts={MAX_ACCOUNT_MACROS=f.base,MAX_CHARACTER_MACROS=30}}
    env.GetNumMacros = function() f.reads=f.reads+1 return #f.account, #f.list end
    env.C_Macro = {}
    local function get(id)
        assert(type(id)=="number")
        return id <= f.base and f.account[id] or f.list[id-f.base]
    end
    env.C_Macro.GetMacroName = function(id) return get(id).name end
    env.C_Macro.GetSelectedMacroIcon = function(id) assert(id>f.base) return get(id).icon end
    -- The client ends a macro text with a line break once it has read the macro from disk (after a login or /reload).
    f.disk = {}
    local function text(info) return f.disk[info] and info.body.."\n" or info.body end
    env.GetMacroInfo = function(id)
        assert(id>f.base, "account body read")
        local info = get(id)
        return info.name, 999999, text(info)
    end
    -- Forever 1.60.1 stores 181..360 (seen in the game, Privat-Forever-Cleanupgrenze), Retail 181..304.
    f.limit=interface==16001 and 360 or 304
    env.GetBuildInfo=function()
        if interface==16001 then return "1.60.1","71619","",interface end
        return "12.1.7","71535","",interface
    end
    env.Constants.GamepadActionBarConstants={
        NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=96,
        NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=3,
        NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=4,
        NUM_SLOTS_PER_GAMEPAD_ACTION_BAR=8,
        NUM_GAMEPAD_STANCE_ACTION_BARS=5,
    }
    env.C_GamepadUI={
        GetFirstGamepadActionStorageSlotIndex=function() return 181 end,
        IsValidGamepadActionStorageSlotIndex=function(i) return i>=181 and i<=f.limit end,
    }
    env.C_ActionBar = {HasAction=function(slot)
        if slot<=f.limit then return f.bar[slot] ~= nil end
    end, GetActionText=function(slot) return f.bar[slot].name end}
    env.GetActionInfo = function(slot)
        local a = f.bar[slot]
        if a then return a.kind or "macro", a.id, a.sub end
    end
    env.GetBindingKey = function(command) return f.keys[command] end
    env.C_ClickBindings = {GetProfileInfo=function() return f.clicks end}
    env.Enum = {ClickBindingType={Macro=2}, SpellBookSpellBank={Player=0}, SpellBookItemType={Spell=1,FutureSpell=2}}
    for _, key in ipairs({"EditMacro","SetBinding","SetOverrideBindingClick","PickupMacro","PickupAction","PlaceAction",
        "RunMacro","RunMacroText","ClearCursor","SetBindingMacro","SaveBindings"}) do
        env[key] = function() f.forbidden=key error("unexpected write") end
    end
    env.DeleteMacro = function(id)
        f.deletes[#f.deletes+1] = id
        assert(id > f.base and not f.combat and f.tab==2)
        local item = get(id)
        local stack = N.char.macroBackups
        local saved = false
        for _, record in ipairs(stack[#stack].entries) do if M.Equal(record, item) then saved=true end end
        assert(saved, "write before backup")
        if f.beforeDelete then f.beforeDelete(id) end
        table.remove(f.list,id-f.base)
        for slot,v in pairs(f.bar) do
            if v.name==item.name then f.bar[slot]=nil
            elseif v.id and v.id>id and not v.sub and (v.kind or "macro")=="macro" then v.id=v.id-1 end -- Spells keep their number.
        end
        f.selected=math.min(f.selected,#f.list)
        fire("UPDATE_MACROS")
        if f.afterDelete then f.afterDelete(id) end
    end
    env.CreateMacro = function(name,icon,body,perCharacter)
        f.creates[#f.creates+1] = name
        assert(perCharacter==true and not f.combat)
        if f.beforeCreate then f.beforeCreate(name) end
        local item = entry(name,body,icon)
        f.list[#f.list+1]=item
        table.sort(f.list, function(a,b) return a.name < b.name end)
        for _,action in pairs(f.bar) do
            if action.name and not action.sub and action.id>f.base then
                for i,v in ipairs(f.list) do if v.name==action.name then action.id=f.base+i end end
            end
        end
        f.selected=1
        fire("UPDATE_MACROS")
        if f.afterCreate then f.afterCreate(item) end
        for i,v in ipairs(f.list) do if v==item then return f.base+i end end
    end
    env.MacroFrame = env.CreateFrame("Frame")
    local frame = env.MacroFrame
    frame.macroBase, frame.macroMax = f.base,30
    frame.GetSelectedIndex = function() if #f.list>0 then return f.selected end end
    frame.GetMacroDataIndex = function(_,i) return frame.macroBase+i end
    env.MacroFrameSelectedMacroName = {GetText=function() return f.list[f.selected].name end}
    env.MacroFrameText = {
        GetText=function() return f.draft or text(f.list[f.selected]) end,
        IsShown=function() return #f.list>0 end,
    }
    env.MacroPopupFrame = env.CreateFrame("Frame")
    env.MacroPopupFrame:Hide()
    env.PanelTemplates_GetSelectedTab=function() return f.tab end
    env.InClickBindingMode=function() return f.bindingMode or false end
    f.combat = early and true or false
    if not loaded then fire("ADDON_LOADED", "Blizzard_MacroUI") end
    function f.check(deletes, creates)
        assert(not f.forbidden and #f.deletes==deletes and #f.creates==creates and f.account[1].name=="Shared")
    end
    if interface~=16001 then
        -- Retail attaches its own cleanup button (MacroPreview) between Delete and New. This frame has neither.
        assert(not M.button and not M.Preview)
        f.combat = false
        return f
    end
    if early then
        assert(not M.button)
        f.combat = false
        fire("PLAYER_REGEN_ENABLED")
    end
    assert(M.button and M.button.parent==frame and f.reads==0)
    assert(character and N.char==character or not N.char.macroBackups)
    function f.open()
        click(M.button)
        assert(f.reads==0)
        for _, obj in ipairs(made) do
            if obj.clean and obj.restore and obj.confirm then obj.scripts.OnShow(obj) return obj end
        end
        error("no menu")
    end
    return f
end

local function standard(f)
    f.list = {entry("A", "/say a", 155),entry("NRFRot1","/nq\n/click NRFSequenceNRFRot1",233),entry("Z","")}
    f.bar = {[13]={id=121,name="A"}, [24]={id=1,name="Shared"}, [61]={id=122,name="NRFRot1"},
        [180]={id=14520,sub="spell",name="A"},[2]={kind="spell",id=17}}
end

local function window(interface)
    local f = model(interface, "enUS", true)
    standard(f)
    local original, account, char = clone(f.list), clone(f.account), clone(f.N.char)
    local p = f.open()
    -- The button says before the click what it deletes. Every obstacle is named, nothing is touched.
    assert(p.all.label:find("Delete all macros for this character  ·  3",1,true) and p.notice.label==f.M.Reset.what)
    f.tab=1
    click(p.all)
    assert(p.notice.label:find("Nothing deleted. Please open the character macros tab.",1,true),p.notice.label)
    f.tab=2
    f.combat=true
    click(p.all)
    assert(p.notice.label:find("Not possible in combat.",1,true))
    f.combat=false
    assert(f.M.Equal(char,f.N.char))
    f.check(0,0)
    click(p.all)
    assert(p.notice.label:find("Deleted: 3.",1,true) and p.all.label:find("·  0",1,true),p.notice.label)
    f.check(3,0)
    assert(#f.list==0 and f.M.Equal(f.account, account) and f.bar[24].name=="Shared" and f.bar[2].id==17)
    assert(f.M.Equal(f.deletes,{123,122,121}))
    local backup = f.N.char.macroBackups[1]
    assert(backup.owner.scope=="character" and backup.owner.guid==f.guid and f.M.Equal(backup.entries,original))
    assert(select(2,f.N.Bars.MacroLookup("NRFRot1"))=="removed")
    click(p.restore)
    assert(p.notice.label:find("Restored: 3.",1,true),p.notice.label)
    f.check(3,3)
    assert(f.M.Equal(f.list,original) and #f.N.char.macroBackups==0 and f.M.Equal(f.account,account))
    assert(not f.bar[13] and not f.bar[61] and not f.bar[180])
    assert(f.N.Bars.MacroLookup("NRFRot1")==122)
    click(p.restore)
    assert(not p.confirm.shown)
end

local healText = "#showtooltip\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Testheal"
local function orphans(f)
    local char = f.N.char
    char.barAssistant={tartarus={heals={NRFHeal1=healText,NRFHeal3=healText}}}
    local old = {key="NRFRot5",preset="damage",label="Default",presetSig="Default|Attack:1",
        steps={{name="Attack",icon=155,repeats=1}},resetMode="combat"}
    old.body="/nq\n/click NRFSequenceNRFRot5"
    char.rotations, char.rotationsMigrated, char.rotationSerial = {old}, true, 5
    char.presetKeys={damage="NRFRot7"}
    f.N.db.rotationStore={MONK={specs={[268]={{key="NRFRot7",preset="damage",body="/nq\n/click NRFSequenceNRFRot7"}}}}}
    f.list={entry("BuddyReport1"),entry("BuddyRot1","/nq\n/click ForeverBuddySequenceBuddyRot1"),entry("NRFHeal1",healText),entry("NRFHeal2",healText),
        entry("NRFHeal3",healText.."!"),entry("NRFRot5",old.body,155),
        entry("NRFRot7","/nq\n/click NRFSequenceNRFRot7"),entry("Other")}
end

local function cleanup(interface)
    local f = model(interface)
    local M = f.M
    orphans(f)
    local original, char = clone(f.list), clone(f.N.char)
    local p = M.Preview("clean")
    assert(not p.error and #p.targets==2 and #p.rows==8)
    for i,reason in ipairs({"unknown","unknown","orphan","unknown","edited","orphan","linked","unknown"}) do
        assert(p.rows[i].reason==reason, p.rows[i].reason)
    end
    assert(M.Equal(char,f.N.char))
    f.check(0,0)
    local status,n = M.Confirm(p)
    assert(status=="done" and n==2 and M.Equal(f.deletes,{126,123}))
    assert(#M.Preview("clean").targets==0 and M.Confirm(p)=="stale")
    local saved = f.N.char.macroBackups[1].entries
    assert(#saved==2 and saved[1].name=="NRFHeal1" and saved[2].name=="NRFRot5")
    f.N.char.barAssistant.profile="tartarus"
    f.N.char.barAssistant.tartarus.links={}
    f.N.LoadBars()
    assert(f.N.Bars.Tartarus.HealProposal({name="Other heal"}).name=="NRFHeal4")
    assert(M.Confirm(M.Preview("restore"))=="done" and M.Equal(original,f.list))
    f.check(2,2)
    for reason, changes in pairs({
        edited={
            function() f.list[3].icon=43 end,
            function() f.list[6].body="/changed" end,
            function() f.list[6].icon=129 end,
            function() f.N.char.rotations[1].body="unrelated" end,
        },
        linked={
            function() f.N.char.barAssistant.tartarus.macro=true end,
            function() f.N.char.barAssistant.managed={[1]={kind="macro",name="NRFHeal1"}} end,
            function() f.N.char.barAssistant.tartarus.undo={{after={kind="macro",id=123}}} end,
            function() f.N.db.rings={list={{kind="macro",id="NRFHeal1"}}} end,
            function() f.N.db.rings={list={{kind="macro",text="/click NRFSequenceNRFRot5"}}} end,
            function() f.list[8].body="/click NRFSequenceNRFRot5" end,
            function() f.N.db.bars={library={X={{type=2,actionID=123}}}} end,
            function() f.N.db.bars={library={X={{action="macro",value="NRFHeal1"}}}} end,
            function() f.N.db.rotationStore.MONK.specs[270]={{key="NRFRot5",presetCustom=true}} end,
        },
        unknown={
            function() f.N.char.rotationsMigrated=false end,
            function() f.N.char.rotations[1].presetCustom=true end,
            function() f.N.char.rotations[1].presetSig=nil end,
            function() f.N.char.rotations[1].presetSig="Other|Attack:1" end,
            function() f.N.char.rotationSerial=1 end,
            function() f.N.char.presetKeys=nil end,
            function() f.list[7].body="/changed" end,
            function() f.N.char.rotations[1].macroFormat=1 end,
            function() f.N.char.barAssistant.tartarus.heals=nil end,
            function() f.env.NoRushFlowCharDB[interface==16001 and "Forever" or "Retail"].rotationImported={NRFRot5=true} end,
        },
        used={function() f.bar[97]={id=123,name="NRFHeal1"} end},
        bound={function() f.keys["MACRO NRFHeal1"]="F9" end},
    }) do
        for _, change in ipairs(changes) do
            f = model(interface)
            orphans(f)
            local before=f.M.Preview("clean")
            change()
            local after=f.M.Preview("clean")
            assert(#after.targets==1 and (after.rows[3].reason==reason or after.rows[6].reason==reason),reason)
            assert(f.M.Confirm(before)=="stale" and not f.N.char.macroBackups)
            f.check(0,0)
        end
    end
end

local function previewGuards(interface)
    local f = model(interface, "enUS")
    orphans(f)
    local env, M, panel = f.env, f.M, f.open()
    local char, list = clone(f.N.char), clone(f.list)
    -- Blizzard SelectMacro sets the edit box even for a simple selection.
    f.selected = 3
    env.MacroFrame.textChanged = 1
    env.InClickBindingMode = function() return env.ClickBindingFrame and env.ClickBindingFrame:IsShown() end
    local function preview(reason)
        click(panel.clean)
        local plan = M.Preview("clean")
        assert(#plan.rows==8 and panel.rows[1].label~="" and plan.error==reason, reason or "selection")
        assert(panel.confirm.shown==(not reason))
        if reason then
            assert(panel.notice.label==M.Text[reason] and M.Confirm(plan)=="blocked")
            if reason=="editing" then assert(panel.rows[3].label=="NRFHeal1   ·   Orphaned") end
        else
            assert(#plan.targets==2 and plan.selection==3)
        end
        assert(M.Equal(char,f.N.char) and M.Equal(list,f.list) and env.MacroFrame.textChanged==1)
        f.check(0,0)
        return plan
    end
    local selected = preview()
    f.draft = f.list[3].body.." "
    assert(M.Confirm(selected)=="stale")
    preview("editing")
    f.draft = ""
    preview("editing")
    f.draft = nil -- Stored text visible again, flag still set.
    preview()
    env.ClickBindingFrame = env.CreateFrame("Frame")
    preview("clickMode")
    env.ClickBindingFrame:Hide()
    preview()
    env.InClickBindingMode = function() return nil end
    preview("bindings")
    env.ClickBindingFrame = nil
    env.InClickBindingMode = function() error("unavailable") end
    preview("bindings")
    env.InClickBindingMode = function() return "hidden" end
    env.issecretvalue = function(value) return value=="hidden" end
    preview("bindings")
    env.issecretvalue = nil
    env.InClickBindingMode = function() return false end
    f.cursor = "item"
    preview("cursor")
    f.cursor, f.combat = nil, true
    preview("combat")
    f.combat = false
    env.C_ActionBar.HasVehicleActionBar = function() return true end
    preview("special")
    env.C_ActionBar.HasVehicleActionBar = nil
    env.C_ActionBar.GetActionBarPage = function() return 2 end
    preview("special")
    env.C_ActionBar.GetActionBarPage = nil
    env.MacroPopupFrame:Show()
    preview("popup")
    env.MacroPopupFrame:Hide()
    local editor = env.MacroFrameText
    env.MacroFrameText = nil
    preview("editor")
    env.MacroFrameText = editor
    env.MacroFrameSelectedMacroName.GetText = function() return "Other" end
    preview("editor")
end

local function slotDiagnostics(interface)
    local f = model(interface, "enUS")
    orphans(f)
    local env, M, panel = f.env, f.M, f.open()
    local char, db, list = clone(f.N.char), clone(f.N.db), clone(f.list)
    f.bar[61] = {name=f.list[7].name,id=127}
    local api, info = env.C_ActionBar, env.GetActionInfo
    env.NUM_ACTIONBAR_SLOTS=nil
    env.C_GamepadUI=nil
    local has, last, lastInfo, edge, fail, unknown = api.HasAction
    env.issecretvalue = function(value) return value=="private" end
    api.HasAction = function(slot)
        assert(slot==last+1 and last==lastInfo)
        last = slot
        if slot==181 then
            if edge=="error" then error("private error") end
            return edge
        end
        if slot==unknown then return nil end
        return has(slot)
    end
    env.GetActionInfo = function(slot)
        assert(slot==last and slot<=180)
        lastInfo = slot
        if slot==fail then error("private error") end
        return info(slot)
    end
    local function check(mode, expected, stop)
        last, lastInfo = 0, 0
        click(panel[mode])
        assert(last==stop and lastInfo==(unknown and stop-1 or math.min(stop,180)))
        assert(panel.notice.label==M.Text.slots.."  ·  "..expected)
        assert(not panel.confirm.shown)
        last, lastInfo = 0, 0
        local plan = M.Preview(mode)
        assert(plan.error=="slots" and plan.slotCheck==expected and #plan.targets==0)
        assert(M.Confirm(plan,true)=="blocked" and last==stop)
        assert(M.Equal(char,f.N.char) and M.Equal(db,f.N.db) and M.Equal(list,f.list))
        f.check(0,0)
    end
    edge, fail = false, 1
    check("clean","INFO/API #1",1)
    unknown = 1
    check("clean","HAS #1",1)
    unknown = nil
    fail = 180
    check("clean","INFO/API #180",180)
    assert(panel.rows[1].label~="")
    f.bar[97] = {name="private name",id=987654}
    check("clean","LOOKUP #97",97)
    f.bar[97] = nil
    fail = nil
    check("clean","END/false #181",181)
    edge = "error"
    check("clean","END/API #181",181)
    edge = "private"
    check("clean","END/SECRET #181",181)
    edge = "private payload"
    check("clean","END/OTHER #181",181)
    edge = true
    check("clean","END/true #181",181)
    edge = nil
    check("clean","END/nil #181",181)
    env.NUM_ACTIONBAR_SLOTS = 180
    last, lastInfo = 0, 0
    click(panel.clean)
    assert(last==180 and lastInfo==180)
    assert(not panel.confirm.shown and panel.notice.label==M.Text.slots.."  ·  LIMIT/API")
    f.check(0,0)
end

local function extendedSlots(interface)
    local f=model(interface)
    orphans(f)
    local env,M=f.env,f.M
    local build=interface==16001 and "71542" or "71535"
    env.GetBuildInfo=function() return interface==16001 and "1.60.1" or "12.1.7",build,"",interface end
    env.NUM_ACTIONBAR_SLOTS=nil
    local first,last,edge,bad,missing,largest=181,360,nil,nil,nil,0
    local pad=env.Constants.GamepadActionBarConstants
    env.C_GamepadUI={
        GetFirstGamepadActionStorageSlotIndex=function() return first end,
        IsValidGamepadActionStorageSlotIndex=function(i)
            if i==bad then return nil end
            return i>=first and i<=last
        end,
    }
    local info=env.GetActionInfo
    env.GetActionInfo=function(i)
        largest=math.max(largest,i)
        if i<=last then return info(i) end
    end
    env.C_ActionBar.HasAction=function(i)
        if i==missing then return nil end
        if i<=last then return f.bar[i]~=nil end
        assert(i==last+1)
        if edge=="api" then error("unavailable") end
        if edge=="nil" then return nil end
        if edge~=nil then return edge end
        -- The invalid-slot predicate returns no values, distinct from a nil result.
    end
    local function blocked(expected,top)
        largest=0
        local plan=M.Preview("clean")
        assert(plan.error=="slots" and plan.slotCheck==expected and #plan.targets==0,plan.slotCheck)
        assert(largest==top and M.Confirm(plan)=="blocked")
        f.check(0,0)
    end
    bad=181
    blocked("PAD #181",180)
    bad=360
    blocked("PAD #360",359)
    bad=nil
    missing=237
    blocked("HAS #237",236)
    missing=nil
    local read=env.GetActionInfo
    env.issecretvalue=function(x) return x=="opaque" end
    for _,v in ipairs({{"opaque",nil,"INFO/SECRET"},{nil,"opaque","SUB/SECRET"},{17,nil,"EMPTY"}}) do
        env.GetActionInfo=function(i)
            if i==302 then largest=i return nil,v[1],v[2] end
            return read(i)
        end
        blocked(v[3].." #302",302)
    end
    env.issecretvalue,env.GetActionInfo=nil,read
    for _,value in ipairs({false,true,"nil","api"}) do
        edge=value
        -- The client answers false or nothing behind the last slot. Anything else keeps the plan closed.
        if value==false then assert(not M.Preview("clean").error) else blocked("END/HAS #361",360) end
    end
    edge=nil
    last=361
    blocked("END/false #181",180)
    last=360
    local supported=build
    -- The build number alone decides nothing (zentrale #52), another start of the storage does.
    build="other"
    assert(not M.Preview("clean").error)
    first=182
    blocked("END/false #181",180)
    env.NUM_ACTIONBAR_SLOTS=304
    blocked("LIMIT/API",180)
    env.NUM_ACTIONBAR_SLOTS=nil
    build,first=supported,181
    pad.NUM_GAMEPAD_STANCE_ACTION_BARS=4
    blocked("END/false #181",180)
    pad.NUM_GAMEPAD_STANCE_ACTION_BARS=5
    env.NUM_ACTIONBAR_SLOTS=180
    blocked("LIMIT/CONFLICT",0)
    env.NUM_ACTIONBAR_SLOTS=nil
        local before=M.Preview("clean")
    assert(not before.error and #before.targets==2 and largest==361)
    f.bar[181]={id=123,name="NRFHeal1"}
    f.bar[360]={id=126,name="NRFRot5"}
    assert(M.Confirm(before)=="stale")
    local plan=M.Preview("clean")
    assert(not plan.error and #plan.targets==0 and plan.rows[3].reason=="used" and plan.rows[6].reason=="used")
    assert(plan.rows[3].slots[1]==181 and plan.rows[6].slots[1]==360)
    f.bar[360]=nil
    f.keys["MACRO NRFRot5"]="T"
    assert(#M.Preview("clean").targets==0 and M.Preview("all").error=="bound")
    f.keys["MACRO NRFRot5"]=nil
    plan=M.Preview("clean")
    assert(#plan.targets==1 and plan.targets[1].name=="NRFRot5")
    missing=360
    assert(M.Confirm(plan)=="stale")
    f.check(0,0)
    missing=nil
    local original=clone(f.list)
    assert(M.Confirm(M.Preview("clean"))=="done" and f.bar[181].name=="NRFHeal1")
    assert(M.Confirm(M.Preview("restore"))=="done" and M.Equal(original,f.list))
    f.check(1,1)
end

local function editorChanges(interface)
    local f = model(interface, "enUS")
    standard(f)
    local env, panel, original = f.env, f.open(), clone(f.list)
    env.MacroFrame.textChanged = 1
    env.InClickBindingMode = function() return nil end
    f.draft = "/say unsaved"
    click(panel.all)
    assert(not f.N.char.macroBackups and panel.notice.label:find("The macro text is not saved",1,true),panel.notice.label)
    f.check(0,0)
    f.draft = nil
    click(panel.all)
    f.check(3,0)
    assert(#f.list==0 and f.M.Equal(f.N.char.macroBackups[1].entries, original))
    -- What cannot come back now stays in the backup, the next click brings the rest.
    f.afterCreate = function() f.draft = "/say new draft" end
    click(panel.restore)
    f.check(3,1)
    assert(#f.N.char.macroBackups==1 and #f.N.char.macroBackups[1].entries==2 and f.draft=="/say new draft")
    f.draft, f.afterCreate = nil, nil
    click(panel.restore)
    f.check(3,3)
    assert(f.M.Equal(original, f.list) and #f.N.char.macroBackups==0)
end

local function guards(interface)
    local changes = {
        tab=function(f) f.tab=1 end,
        macroBase=function(f) f.env.MacroFrame.macroBase=0 end,
        macroMax=function(f) f.env.MacroFrame.macroMax=18 end,
        selected=function(f) f.selected=2 end,
        name=function(f) f.list[2].name="New" end,
        icon=function(f) f.list[2].icon=77 end,
        body=function(f) f.list[2].body="/edited" end,
        account=function(f) f.account[1].name="Account" end,
        guid=function(f) f.guid="Player-0-Other" end,
        realm=function(f) f.env.UnitFullName=function() return "Test","Other" end end,
        slots=function(f) f.bar[61]=nil end,
        selectionAPI=function(f) f.env.MacroFrame.GetSelectedIndex=nil end,
        indexAPI=function(f) f.env.MacroFrame.GetMacroDataIndex=function() return 1 end end,
        editor=function(f) f.env.MacroFrame.textChanged=1 f.draft="/say draft" end,
        draftWithoutFlag=function(f) f.draft="/say draft" end,
        missingText=function(f) f.env.MacroFrameText=nil end,
        secretDraft=function(f)
            f.draft = "/say hidden"
            f.env.issecretvalue=function(v) return v==f.draft end
        end,
        popup=function(f) f.env.MacroPopupFrame:Show() end,
        missingPopup=function(f) f.env.MacroPopupFrame=nil end,
        missingClickMode=function(f) f.env.InClickBindingMode=nil end,
        popupPending=function(f) f.env.StaticPopup_Visible=function() return true end end,
        cursor=function(f) f.cursor="item" end,
        hidden=function(f) f.env.MacroFrame:Hide() end,
        combat=function(f) f.combat=true end,
        clickMode=function(f) f.bindingMode=true end,
        page=function(f) f.env.C_ActionBar.GetActionBarPage=function() return 2 end end,
        special=function(f) f.env.C_ActionBar.HasVehicleActionBar=function() return true end end,
        bound=function(f) f.keys["MACRO A"]="K" end,
        click=function(f) f.clicks={{type=2,actionID=121}} end,
        noProfile=function(f) f.env.C_ClickBindings=nil end,
        noBindingAPI=function(f) f.env.GetBindingKey=nil end,
        noActionAPI=function(f) f.env.C_ActionBar.HasAction=nil end,
        nameAPI=function(f) f.env.C_Macro.GetMacroName=function() error("unreadable") end end,
        iconAPI=function(f) f.env.C_Macro.GetSelectedMacroIcon=nil end,
        missingID=function(f) f.bar[129]={id=123,name="unknown"} end,
        mismatchedID=function(f) f.bar[61].id=121 end,
        opaqueSlot=function(f) f.env.C_ActionBar.HasAction=function(i) if i~=109 then return false end end end,
        secret=function(f) f.env.issecretvalue=function(x) return x==233 end end,
        duplicate=function(f) f.list[3].name="a" end,
        conflict=function(f) f.account[2]=entry("Z") end,
        unsafeBody=function(f) f.list[1].body=string.rep("x",256) end,
        unsafeName=function(f) f.list[1].name=string.rep("x",17) end,
        unsafeIcon=function(f) f.list[1].icon=-5 end,
        corruptStack=function(f) f.N.char.macroBackups={unknown=true} end,
        noDelete=function(f) f.env.DeleteMacro=nil end,
        noCreate=function(f) f.env.CreateMacro=nil end,
        missingLimits=function(f) f.env.Constants=nil end,
        pastLimit=function(f) f.env.GetNumMacros=function() return 0,31 end end,
    }
    for key, change in pairs(changes) do
        local f = model(interface)
        standard(f)
        local before=f.M.Preview("all")
        assert(not before.error and f.M.Confirm(before,false)=="blocked")
        change(f)
        local char=clone(f.N.char)
        assert(f.M.Confirm(before,true)=="stale",key)
        if key~="name" and key~="body" and key~="icon" and key~="account" and key~="slots" and key~="realm"
            and key~="guid" and key~="selected" then
            local unsafe=f.M.Preview("all")
            assert(unsafe.error and f.M.Confirm(unsafe,true)=="blocked",key)
        end
        assert(f.M.Equal(char,f.N.char) and not f.forbidden and #f.deletes+#f.creates==0,key)
    end
    local f=model(interface)
    f.list={entry("NRFRot1")}
    f.env.C_Macro.GetMacroName=function() error("hidden") end
    f.env.GetMacroInfo=function() error("hidden") end
    assert(select(2,f.N.Bars.MacroLookup("NRFRot1"))=="api")
end

local function maximum(interface)
    local f=model(interface)
    local p=f.open()
    for i=2,120 do f.account[i]=entry("Global"..i) end
    for i=1,30 do f.list[i]=entry(("Char%02d"):format(i),string.rep("界",255),i*2) end
    for i=1,180 do
        local id=(i-1)%30+1
        f.bar[i]={name=f.list[id].name,id=f.base+id}
    end
    local entries, account=clone(f.list),clone(f.account)
    f.check(0,0)
    click(p.all)
    assert(#f.list==0 and not next(f.bar))
    click(p.restore)
    f.check(30,30)
    assert(f.M.Equal(f.list,entries) and f.M.Equal(f.account,account) and not next(f.bar))
end

local function renumber(interface)
    for _,change in ipairs({"inline","delayed","manual","protected"}) do
        local f=model(interface)
        orphans(f)
        local N, B, M=f.N, f.N.Bars, f.M
        N.LoadBars()
        B.Enable(true)
        local owned={kind="macro",name="NRFRot7",id=127,preset="damage",key="F"}
        f.bar[61]={name="NRFRot7",id=127}
        B.state.managed[61]=owned
        B.state.tartarus.links={}
        B.state.profile="tartarus"
        local undo={slot=61,key="F",before=clone(owned),after={kind="empty"},applied=true}
        B.Layout().undo={undo}
        if change=="protected" then B.state.protected[61], B.state.managed[61]=true,nil end
        local function event()
            B.events.scripts.OnEvent(B.events,"ACTIONBAR_SLOT_CHANGED",0)
            B.events.scripts.OnEvent(B.events,"UPDATE_MACROS")
        end
        f.afterDelete=function()
            if change=="manual" then f.bar[61]={kind="spell",id=17} end
            if change~="delayed" then event() end
        end
        f.afterCreate=function() if change~="delayed" then event() end end
        local status,n=M.Confirm(M.Preview("clean"))
        assert(status=="done" and n==2)
        event()
        if change=="manual" or change=="protected" then
            assert(B.state.protected[61] and not B.state.managed[61] and undo.before.id==127)
            if change=="manual" then assert(f.bar[61].id==17) end
        else
            assert(not B.state.protected[61] and owned.id==125 and undo.before.id==125)
            assert(B.state.managed[61]==owned and f.bar[61].id==125)
        end
        assert(M.Confirm(M.Preview("restore"))=="done")
        event()
        if change=="manual" or change=="protected" then
            assert(B.state.protected[61] and not B.state.managed[61])
        else
            assert(not B.state.protected[61] and B.state.managed[61]==owned)
            assert(owned.id==127 and undo.before.id==127 and f.bar[61].id==127)
        end
        f.check(2,2)
    end
end

local function interruptions(interface)
    local f = model(interface)
    standard(f)
    local original=clone(f.list)
    f.afterDelete=function()
        if #f.deletes==1 then
            f.list[1], f.list[2] = f.list[2], f.list[1]
            f.bar[13].id, f.bar[61].id=122,121
        end
    end
    assert(f.M.Confirm(f.M.Preview("all"),true)=="done")
    assert(f.M.Equal(f.deletes,{123,121,121}))
    assert(f.M.Confirm(f.M.Preview("restore"))=="done" and f.M.Equal(f.list,original))
    for _,mode in ipairs({"error","silent","errorAfter","mutation","newSlot","combat","corrupt","scope","ui"}) do
        f = model(interface)
        standard(f)
        f.afterDelete=function()
            if mode=="errorAfter" then error("post hook")
            elseif mode=="mutation" then f.list[1].body="/changed"
            elseif mode=="newSlot" then f.bar[14]={name="NRFRot1",id=122}
            elseif mode=="combat" then f.combat=true
            elseif mode=="corrupt" then f.N.char.macroBackups[1].entries[2].body="/altered"
            elseif mode=="scope" then f.guid="Other"
            elseif mode=="ui" then f.tab=1 end
        end
        if mode=="error" then
            f.beforeDelete=function() if #f.deletes==2 then error("blocked") end end
        elseif mode=="silent" then
            local del=f.env.DeleteMacro
            f.env.DeleteMacro=function(id)
                if #f.deletes==1 then f.deletes[2]=id return end
                del(id)
            end
        end
        local status,n=f.M.Confirm(f.M.Preview("all"),true)
        assert(status=="stopped" and #f.list==2 and #f.N.char.macroBackups==1,mode)
        assert(#f.deletes==((mode=="silent" or mode=="error") and 2 or 1) and not f.forbidden,mode)
        assert(n==1 or (n==0 and (mode=="mutation" or mode=="scope")),mode)
        if mode=="silent" or mode=="error" or mode=="errorAfter" then
            assert(f.M.Preview("all").error=="api")
            local restore=f.M.Preview("restore")
            assert(#restore.targets==1 and restore.targets[1].name=="Z")
            assert(f.M.Confirm(restore)=="done" and f.M.Equal(f.list,original))
        end
    end
    -- A new client session sees only the synthetic per-character snapshot.
    f = model(interface)
    standard(f)
    local function restart(old)
        local fresh = model(interface,nil,nil,nil,clone(old.N.char))
        assert(fresh.M.Equal(fresh.N.char.macroBackups,old.N.char.macroBackups))
        fresh.list=clone(old.list)
        fresh.check(0,0)
        return fresh
    end
    assert(f.M.Confirm(f.M.Preview("all"),true)=="done")
    f=restart(f)
    local restore=f.M.Preview("restore")
    local icon=f.env.C_Macro.GetSelectedMacroIcon
    f.env.C_Macro.GetSelectedMacroIcon=nil
    assert(f.M.Preview("restore").error=="capture" and f.M.Confirm(restore)=="stale")
    f.env.C_Macro.GetSelectedMacroIcon=icon
    f.list={entry("Z","/other")}
    assert(f.M.Confirm(restore)=="stale" and f.M.Preview("restore").error=="duplicate")
    f.list={}
    f.account[2]=entry("A")
    assert(f.M.Preview("restore").error=="duplicate")
    f.account[2]=nil
    f.guid="Other"
    assert(f.M.Preview("restore").error=="identity")
    f.guid="Player-0-Test"
    local saved=f.N.char.macroBackups[1]
    saved.owner.scope="account"
    assert(f.M.Preview("restore").error=="identity")
    saved.owner.scope="character"
    saved.entries[3].icon=0
    assert(f.M.Preview("restore").error=="capture")
    saved.entries[3].icon=134400
    for i=1,28 do f.list[i]=entry("Test"..i) end
    assert(f.M.Preview("restore").error=="full")
    f.list={}
    f.check(0,0)
    f.beforeCreate=function() if #f.creates==2 then error("denied") end end
    local status,n=f.M.Confirm(f.M.Preview("restore"))
    assert(status=="stopped" and n==1 and #f.list==1 and f.M.Preview("restore").error=="api")
    f=restart(f)
    local remaining=f.M.Preview("restore")
    assert(#remaining.targets==2 and f.M.Confirm(remaining)=="done" and f.M.Equal(f.list,original))
    f.check(0,2)
    assert(#f.N.char.macroBackups==0)

    -- Two different operations keep separate backups, latest first.
    f=model(interface)
    orphans(f)
    original=clone(f.list)
    assert(f.M.Confirm(f.M.Preview("clean"))=="done")
    assert(f.M.Confirm(f.M.Preview("all"),true)=="done" and #f.N.char.macroBackups==2)
    assert(f.M.Confirm(f.M.Preview("restore"))=="done" and #f.list==6)
    assert(f.M.Confirm(f.M.Preview("restore"))=="done" and f.M.Equal(f.list,original))
    f.check(8,8)
end

local function assistant(f)
    local env = f.env
    f.B, f.spells, f.timers, f.writes = f.N.Bars, {}, {}, 0
    env.C_Timer={After=function(_,fn) f.timers[#f.timers+1]=fn end}
    function f.flush()
        local count=0
        while #f.timers>0 do
            count=count+1
            assert(count<20, "timer loop")
            table.remove(f.timers,1)()
        end
    end
    env.GetPrimaryTalentTree=function() return f.spec end
    env.UnitLevel=function() return f.level or 80 end
    env.GetCursorInfo=function()
        if type(f.cursor)=="table" then
            if f.cursor.kind=="spell" then return "spell",1,"spell",f.cursor.id end
            return f.cursor.kind,f.cursor.id
        end
        return f.cursor
    end
    env.ClearCursor=function() assert(not f.combat) f.cursor=nil end
    env.PickupMacro=function(id)
        assert(not f.cursor and not f.combat and id>f.base)
        local item=assert(f.list[id-f.base])
        f.cursor={kind="macro",id=id,name=item.name}
        if f.afterPickup then f.afterPickup(id) end
    end
    local function swap(slot)
        assert(not f.combat)
        f.writes=f.writes+1
        f.bar[slot],f.cursor=f.cursor,f.bar[slot]
        f.fire("ACTIONBAR_SLOT_CHANGED",slot)
    end
    env.PickupAction=swap
    env.PlaceAction=function(slot)
        if f.rejectPlace then error("denied") end
        swap(slot)
        if f.afterPlace then f.afterPlace(slot) end
    end
    env.C_SpellBook = {
        IsSpellKnown=function(id) return id~=f.unknown end,
        GetNumSpellBookSkillLines=function() return 1 end,
        GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=#f.spells} end,
        GetSpellBookItemInfo=function(i) return f.spells[i] end,
    }
    env.C_Spell = {GetSpellInfo=function(id)
        for _, v in ipairs(f.spells) do if v.spellID==id then return v end end
    end, IsSpellPassive=function() return f.passive==true end,
        GetOverrideSpell=function(id) return f.override or id end,
        PickupSpell=function(id) assert(not f.combat and not f.cursor) f.cursor={kind="spell",id=id} end}
    f.N.LoadBars()
    function f.event(event,arg)
        local events=f.B.events
        events.scripts.OnEvent(events,event,arg)
    end
    return f.B
end

local function monk(f, names)
    local B, env = assistant(f), f.env
    local de = env.GetLocale()=="deDE"
    local ring = names and names[116844] or de and "Ring des Friedens" or "Ring of Peace"
    local paralysis = names and names[115078] or de and "Paralyse" or "Paralysis"
    f.spells={{itemType=1,spellID=116844,name=ring}, {itemType=1,spellID=115078,name=paralysis}}
    B.Open()
    local frame = B.window
    if not B.ClassVariants() then
        assert(not frame.classMacros)
        return
    end
    click(frame.classMacros)
    assert(not frame.suggestions)
    B.Enable(true)
    -- Two free keys for class macros. Which key is free has its own tests (test_tartarus_clicks.lua, test_class_macros.lua).
    B.state.tartarus.links={["SHIFT-1"]={slot=61},["SHIFT-2"]={slot=62}}
    B.IsExtra=function(slot,key) return B.state.enabled and not B.state.protected[slot] and (key=="SHIFT-1" and slot==61 or key=="SHIFT-2" and slot==62) end
    B.Tartarus.LinkedClicks=function() return {} end
    B.Tartarus.Allowed=function(change) return B.IsExtra(change.slot,change.key) end
    click(frame.classMacros)
    return frame.suggestions
end

local function suggestions()
    monk(model(16001))
    local other=model(120107)
    other.class="WARRIOR"
    monk(other)
    for _, spec in ipairs({268,269,270}) do
        for _,locale in ipairs({"deDE","enUS"}) do
            local f=model(120107,locale)
            f.spec=spec
            f.account[2]=entry("nrfring1")
            f.list={entry("NRFPara1"),entry("NRFRing2")}
            local p=monk(f)
            assert(p.choices[1].shown and p.choices[2].shown and p.body.label=="")
            p.create.scripts.OnClick()
            f.check(0,0)
            for i,expected in ipairs({"NRFRing3","NRFPara2"}) do
                local body="#showtooltip\n/cast "..(i==1 and "[@cursor] " or "[@mouseover,harm,nodead] ")..f.spells[i].name
                click(p.choices[i])
                assert(p.body.label==body and p.status.label:find(expected,1,true) and #f.creates==i-1)
                click(p.create)
                assert(f.creates[i]==expected and f.bar[60+i].name==expected)
                assert(f.M.Equal(f.list[f.N.Bars.MacroLookup(expected)-120],entry(expected,body)))
                click(p.choices[i])
                assert(p.status.label==f.M.Text.used or p.status.label==f.B.ClassNotice("classSpace"))
                click(p.create)
                f.check(0,i)
            end
            assert(f.account[2].body=="/say test" and f.writes==2 and f.bar[61].id==f.B.MacroLookup("NRFRing3"))
            local spells=f.N.GetRotationSpells(true)
            assert(#spells==2 and f.N.Bars.Spellbook()(116844,nil,true).kind=="spell")
        end
    end
    local f=model(120200)
    local p=monk(f)
    f.unknown=116844
    p:Refresh()
    assert(not p.choices[1].shown and p.choices[2].shown)
    f.unknown=nil
    f.spells[1].isPassive=true
    f.spells[2].itemType=2
    p:Refresh()
    assert(not p.choices[1].shown and not p.choices[2].shown)
    f.spells[1].isPassive=nil
    f.spells[1].actionID=789
    f.spells[2].itemType=1
    f.spells[2].isOffSpec=true
    p:Refresh()
    assert(not p.choices[1].shown and not p.choices[2].shown)
    f.spells[1].actionID=nil
    f.spells[2].isOffSpec=nil
    f.spells[2].name="Paralysis\n/run bad"
    p:Refresh()
    assert(p.choices[1].shown and not p.choices[2].shown)
    click(p.choices[1])
    f.spec=269
    click(p.create)
    f.check(0,0)
    click(p.choices[1])
    f.combat=true
    click(p.create)
    f.check(0,0)
    f.combat=false
    p:Refresh()
    click(p.choices[1])
    f.spells={}
    click(p.create)
    f.check(0,0)
    f=model(120107)
    p=monk(f)
    click(p.choices[1])
    f.list={entry("NRFRing1","/say mine")}
    click(p.create)
    f.check(0,0)
    assert(f.list[1].body=="/say mine")
    click(p.choices[2])
    f.beforeCreate=function() error("protected") end
    click(p.create)
    assert(p.body.label:find("@mouseover",1,true))
    click(p.choices[2])
    click(p.create)
    f.check(0,1)
    f=model(120107)
    p=monk(f)
    f.env.C_Macro.GetSelectedMacroIcon=nil
    click(p.choices[1])
    click(p.create)
    assert(p.status.label==f.M.Text.capture)
    f.check(0,0)
    f=model(120107)
    p=monk(f)
    f.env.CreateMacro=nil
    click(p.choices[1])
    click(p.create)
    assert(p.body.label:find("@cursor") and p.status.label==f.B.ClassNotice("classCreate"))
    f.check(0,0)
end

if ...=="fixture" then return model, standard, orphans, monk, click, entry, assistant, clone end
-- The monk window exists on Retail only.
if not ONLY or ONLY({"Retail"})[1] then suggestions() end

for _, interface in ipairs(ONLY and ONLY({16001}) or {16001}) do
    model(interface, "deDE", "loaded").check(0,0)
    window(interface)
    maximum(interface)
    renumber(interface)
    interruptions(interface)
    cleanup(interface)
    previewGuards(interface)
    slotDiagnostics(interface)
    extendedSlots(interface)
    editorChanges(interface)
    guards(interface)
end
print("macro tools: pass")
