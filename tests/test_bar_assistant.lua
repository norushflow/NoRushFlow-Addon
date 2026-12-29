-- Real client loaders and spellbook adapter, entirely synthetic slots and SavedVariables.
local function fixture(client, saved)
    local f = {book={}, slots={}, timers={}, writes=0, combat=false, spec=client=="Retail" and 64 or 3}
    local secret = {}
    local function forbidden() f.unsafe=true error("unexpected macro or binding write") end
    local function set(slot)
        assert(not f.combat and (slot>=1 and slot<=12 or slot>=25 and slot<=72 or slot>=145 and slot<=180))
        f.writes = f.writes+1
        f.slots[slot], f.cursor = f.cursor, f.slots[slot]
    end
    local names = {[116]="Frostbolt",[205]="Frostbolt",[133]="Fireball",[2136]="Fire Blast",
        [319836]="Fire Blast",[2139]="Counterspell",[1953]="Blink",[45438]="Ice Block",[1463]="Mana Shield",[190319]="Combustion",
        [11129]="Combustion",[1312002]="Ice Lance",[30455]="Ice Lance",[2061]="Flash Heal",[17]="Shield",
        [585]="Smite",[139]="Renew",[2050]="Lesser Heal",[5143]="Missiles",[30451]="Arcane Blast",
        [400574]="Arcane Blast",[365350]="Arcane Surge",[12042]="Arcane Power",[64843]="Divine Hymn"}
    function f.learn(id, rank)
        f.book[#f.book+1] = {actionID=id, spellID=id, name=names[id], subName=rank and "Rank "..rank,
            itemType=1, isPassive=false, isOffSpec=false}
        return f.book[#f.book]
    end
    local env = setmetatable({
        SlashCmdList={}, GetLocale=function() return "enUS" end, issecretvalue=function(x) return x==secret end,
        UnitClass=function() return f.class or "Mage",f.class or "MAGE" end,
        UnitLevel=function() return f.level or 1 end,
        GetSpecialization=function() return 1 end, GetSpecializationInfo=function() return f.spec,"Test" end,
        GetTalentTabInfo=function(n) return "Tree "..n, "icon", n==f.spec and 10 or 0 end,
        CreateFrame=function()
            return {RegisterEvent=function() end, SetScript=function(self,k,v) self[k]=v end}
        end,
        C_Timer={After=function(_,fn) f.timers[#f.timers+1]=fn end},
        Enum={SpellBookSpellBank={Player=0},SpellBookItemType={Spell=1,FutureSpell=2}},
        C_SpellBook={
            IsSpellKnown=function(id)
                for _, item in ipairs(f.book) do
                    if item.spellID == id and item.itemType == 1 and not item.isOffSpec and not item.isPassive then return true end
                end
                return false
            end,
            GetNumSpellBookSkillLines=function() return 1 end,
            GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=#f.book} end,
            GetSpellBookItemInfo=function(i) return f.book[i] end,
        },
        C_Spell={
            IsSpellPassive=function(id)
                for _, item in ipairs(f.book) do if item.spellID == id then return item.isPassive end end
            end,
            GetOverrideSpell=function(id)
                for _, item in ipairs(f.book) do
                    if item.actionID == id and item.spellID ~= id and item.itemType == 1 and not item.isOffSpec then return item.spellID end
                end
                return id
            end,
            GetSpellInfo=function(id) if names[id] then return {name=names[id]} end end,
            PickupSpell=function(id) assert(not f.combat and not f.cursor) f.cursor={"spell",id} end,
        },
        InCombatLockdown=function() return f.combat end,
        IsLoggedIn=function() return saved==nil end,
        C_PetBattles={IsInBattle=function() return f.battle==true end},
        C_ActionBar={
            HasOverrideActionBar=function() return f.special==true end,
            HasAction=function(i) return f.slots[i]~=nil end,
            GetActionBarPage=function() return f.page or 1 end,
        },
        GetActionInfo=function(slot)
            if slot==f.private then return secret,secret end
            if f.slots[slot] then return unpack(f.slots[slot]) end
        end,
        GetCursorInfo=function()
            if f.cursor then
                if f.cursor[1]=="spell" then return "spell",17,"spell",f.cursor[2] end
                return unpack(f.cursor)
            end
        end,
        PlaceAction=set, PickupAction=set, ClearCursor=function() f.cursor=nil end,
        MAX_ACCOUNT_MACROS=120, GetNumMacros=function() return 1,1 end,
        GetMacroInfo=function(i)
            -- An unreadable account macro blocks every launcher on Retail.
            if i==1 then return "Other", 1, "/test" end
            if i==121 then return "NRFRot1", 1, f.body or "/click test" end end,
        PickupMacro=function(i) assert(i==121) f.cursor={"macro",i} end,
        CreateMacro=forbidden, EditMacro=forbidden, DeleteMacro=forbidden, SetBinding=forbidden,
        SetOverrideBindingClick=forbidden, C_ClickBindings={SetProfileByInfo=forbidden},
    },{__index=_G})
    env._G=env
    local legacy = {actions={[1]={action="spell",value=133}},clickBindings={{type=1}}}
    local shelf = {default=legacy, TANK=legacy, [64]=legacy}
    local bars = {automatic=true, library={MAGE=shelf}}
    local addon = {L=setmetatable({},{__index=function(_,k) return k end}),db={bars=bars},
        char={actions={MAGE=legacy},presetKeys={damage="NRFRot1"},barAssistant=saved}}
    local config = {character={ui={actions={slots=legacy.actions}}}}
    local function style() return {Color={}} end
    local project = {client=client, NativeMenu=style, AuroraMenu=style, Inline=function(_,en) return en end}
    project.Register=function(target, component, load)
        if component=="NRF" and (target=="Both" or client==target) then load("NoRushFlow",addon,config) end
    end
    for line in io.lines("NoRushFlow.toc") do
        if line:match("Modules\\ActionBar") or line:match("Modules\\Bar") or line:match("Modules\\NRFRotation")
            or line:match("Modules\\MacroLibrary") then
            local file = line:gsub("\\","/")
            setfenv(assert(loadfile(file)),env)("NoRushFlow",project)
        end
    end
    addon.db.rotationStore={MAGE={specs={[f.spec]={{key="NRFRot1",body="/click test",preset="damage"}}}}}
    addon.LoadBars()
    local B = addon.Bars
    f.B,f.env,f.addon,f.names=B,env,addon,names
    function f.event(event, arg) B.events:OnEvent(event,arg) end
    function f.flush()
        local q=f.timers
        f.timers={}
        for _, fn in ipairs(q) do fn() end
    end
    function f.verify()
        assert(not f.unsafe and bars.automatic and bars.library.MAGE==shelf)
        assert(legacy.actions[1].value==133 and legacy.clickBindings[1].type==1 and not legacy.actions[2])
    end
    return f
end

if ... == "fixture" then return fixture end

-- The default mode is gone (zentrale #80, 28.12.2026). What it saved stays readable, follows nothing and can still be undone once.
for _, client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    local fresh=fixture(client)
    assert(not next(fresh.B.state.slots) and not fresh.B.OldMode() and not fresh.B.Preview() and not fresh.B.SetSlot)
    for _, slot in ipairs({0,-1,1.5,13,24,73,120,121,144,181}) do assert(not fresh.B.ValidSlot(slot)) end
    fresh.B.Enable(true)
    assert(fresh.B.state.profile=="tartarus" and not fresh.B.OldMode() and fresh.writes==0)

    local receipt={kind="spell",id=116,category="rotation"}
    local saved={enabled=true,auto=true,classAuto=true,confirmed=true,slots={[1]="rotation",[2]="general",[3]="lock"},protected={[3]=true},
        managed={[1]=receipt},undo={{slot=1,before=receipt,after={kind="empty",category="rotation"},applied=true}}}
    local f=fixture(client,saved)
    local B=f.B
    f.slots[1]={"spell",116}
    f.learn(116) f.learn(1953)
    for _, event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LEVEL_UP","SPELLS_CHANGED","LEARNED_SPELL_IN_TAB","UPDATE_MACROS"}) do f.event(event) f.flush() end
    f.event("PLAYER_SPECIALIZATION_CHANGED","player") f.flush()
    assert(B.OldMode() and not B.Preview() and not B.Confirm() and f.writes==0)
    assert(f.slots[1][2]==116 and not f.slots[2] and B.state.managed[1] and B.state.slots[2]=="general")
    B.Enable(false) B.Enable(true)
    assert(B.OldMode(),"switching off and on is no change of the layout")
    assert(B.Undo() and not f.slots[1] and f.writes==1 and B.OldMode())
    f.verify()
end
print("bar assistant: Retail and Forever pass")
