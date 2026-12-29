-- Out-of-combat maintenance reminders. Nothing here casts, targets or changes a Blizzard frame.
local _, NRF = ...
if not NRF.client then return end
local M = {}
NRF.MaintenanceBuffs = M
local rules = {
    Retail = {
        MAGE = {{ids={1459}, stat="int"}},
        PRIEST = {{ids={21562}}},
        DRUID = {{ids={1126}}},
        WARRIOR = {{ids={6673}, stat="ap"}},
    },
    Forever = {
        MAGE = {{ids={1459,1460,1461,10156,10157}, aliases={23028}, stat="mana"},
            {ids={168,7300,7301,7302,7320,10219,10220,6117,22782,22783}, self=true}},
        PRIEST = {{ids={1243,1244,1245,2791,10937,10938}, aliases={21562}},
            {ids={588,7128,602,1006,10951,10952}, self=true}},
        DRUID = {{ids={1126,5232,6756,5234,8907,9884,9885}, aliases={21849}}},
    },
}
local intellect = { MAGE=true, WARLOCK=true, PRIEST=true, EVOKER=true }
local attack = { WARRIOR=true, ROGUE=true, HUNTER=true, DEATHKNIGHT=true, DEMONHUNTER=true }
local tokens = {"player","party1","party2","party3","party4"}
local interested = {player=true,party1=true,party2=true,party3=true,party4=true}
local function public(v)
    return type(issecretvalue) == "function" and not issecretvalue(v)
end
-- First result is success, distinct from a public nil (e.g. empty aura slot).
local function read(fn,...)
    if type(fn) ~= "function" then return false end
    local ok,x,y = pcall(fn,...)
    if not ok or not public(x) or not public(y) then return false end
    return true,x,y
end
local function equal(fn,expected,...)
    local ok,v=read(fn,...)
    return ok and v==expected
end
local function allowed(t)
    return public(t) and type(t)=="table" and (not canaccesstable or canaccesstable(t))
end
local function peace()
    local ok,v=read(InCombatLockdown)
    return ok and not v and equal(C_Secrets and C_Secrets.ShouldAurasBeSecret,false)
end
local function identity(unit)
    return equal(C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret,false,unit)
end
local function unitClass(unit)
    if not identity(unit) then return end
    local ok,_,class=read(UnitClass,unit)
    if ok then return class end
end
local catalog={}
local function describe(rule)
    local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
    local spell=C_Spell
    if not spell then return end
    local names,ids,candidates={},{},{}
    -- Any rank of a family (or its group variant) satisfies it, regardless of caster.
    for lane=1,2 do
        local list=lane==1 and rule.ids or rule.aliases or {}
        for _,id in ipairs(list) do
            local ok,info=read(spell.GetSpellInfo,id)
            if ok and allowed(info) and public(info.name) and type(info.name)=="string" then
                names[info.name]=true
                ids[id]=true
                if lane==1 and equal(known,true,id)
                    and public(info.iconID) and type(info.iconID)=="number" then
                    candidates[#candidates+1]={id=id,texture=info.iconID}
                end
            end
        end
    end
    return {known=candidates,ids=ids,names=names}
end
local function actionable(rule)
    local c=catalog[rule] or describe(rule)
    if not c then return end
    catalog[rule]=c
    if #c.known==0 then return end
    for id in pairs(c.ids) do if not equal(C_Secrets.ShouldSpellAuraBeSecret,false,id) then return end end
    for i=#c.known,1,-1 do
        local k=c.known[i]
        if equal(C_Spell.IsSpellUsable,true,k.id) then return {rule=rule,id=k.id,texture=k.texture,ids=c.ids,names=c.names} end
    end
end
local function eligible(unit,entry)
    local rule=entry.rule
    if unit~="player" and rule.self then return false end
    if not identity(unit) or not equal(UnitExists,true,unit) or not equal(UnitIsConnected,true,unit)
        or not equal(UnitIsDeadOrGhost,false,unit) then return false end
    if unit~="player" then
        local ok,near,checked=read(UnitInRange,unit)
        if not (ok and near and checked and equal(UnitIsVisible,true,unit) and equal(UnitCanAssist,true,"player",unit)) then return false end
        if NRF.client=="Forever" and not equal(C_Spell.IsSpellInRange,true,entry.id,unit) then return false end
    end
    if rule.stat=="mana" then return equal(UnitPowerType,0,unit) end
    if rule.stat=="int" then return intellect[unitClass(unit)]==true end
    if rule.stat=="ap" then return attack[unitClass(unit)]==true end
    return true
end
local function observe(unit)
    local names,ids={},{}
    local fetch=C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not fetch then return end
    for i=1,41 do
        if not equal(C_Secrets.ShouldUnitAuraIndexBeSecret,false,unit,i,"HELPFUL") then return end
        local ok,a=read(fetch,unit,i,"HELPFUL")
        if not ok then return end
        if a==nil then return names,ids end
        if i==41 or not allowed(a) or not public(a.name) or not public(a.spellId)
            or type(a.name)~="string" or type(a.spellId)~="number" then return end
        names[a.name],ids[a.spellId]=true,true
    end
end
local function missing(entry,names,ids)
    for id in pairs(entry.ids) do if ids[id] then return false end end
    for name in pairs(entry.names) do if names[name] then return false end end
    return true
end
local function evaluate()
    local class=unitClass("player")
    local policy=rules[NRF.client] and rules[NRF.client][class]
    if not policy or not equal(UnitIsDeadOrGhost,false,"player") then return {} end
    local active={}
    for _,rule in ipairs(policy) do
        local e=actionable(rule)
        if e then e.count,e.group=0,false; active[#active+1]=e end
    end
    if #active==0 then return active end
    -- No raid scans, names, world buffs, spec guessing or invisible members in denominators.
    local limit=equal(IsInRaid,false) and equal(IsInGroup,true) and #tokens or 1
    for i=1,limit do
        local u=tokens[i]
        local observed,names,ids
        for _,e in ipairs(active) do
            if eligible(u,e) then
                local absent
                if NRF.client=="Retail" then
                    -- Retail families each have one fixed ID. One public lookup per eligible unit.
                    local ok,a=read(C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID,u,e.id)
                    absent=ok and a==nil
                else
                    if not observed then names,ids=observe(u); observed=true end
                    absent=names and missing(e,names,ids)
                end
                if absent then
                    e.count=e.count+1
                    if i>1 then e.group=true end
                end
            end
        end
    end
    return active
end

NRF.Register("Both","NRF",function(_,buddy)
    local db=buddy.db
    local host,slots
    local function initDisplay()
        host=CreateFrame("Frame",nil,UIParent)
        host:SetSize(64,22); host:SetPoint("TOP",UIParent,"TOP",0,-82)
        host:EnableMouse(false); host:Hide()
        slots={}
        for i=1,2 do
            local slot=CreateFrame("Frame",nil,host)
            slot:SetSize(20,20); slot:EnableMouse(false)
            local pic=slot:CreateTexture(nil,"ARTWORK")
            pic:SetAllPoints(); pic:SetTexCoord(.07,.93,.07,.93); pic:SetAlpha(.8)
            local count=slot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            count:SetPoint("BOTTOMRIGHT",slot,"BOTTOMRIGHT",2,-1)
            slots[i]={slot=slot,pic=pic,count=count}
        end
    end
    local function hide() if host and host:IsShown() then host:Hide() end end
    local function render(active)
        local total=0
        for _,e in ipairs(active) do if e.count>0 then total=total+1 end end
        if total==0 then hide(); return end
        if not host then initDisplay() end
        local idx=0
        for _,e in ipairs(active) do
            if e.count>0 then
                idx=idx+1
                local s=slots[idx]; if not s then break end
                local x=(idx-(total+1)/2)*25
                if x~=s.x then s.slot:ClearAllPoints(); s.slot:SetPoint("CENTER",host,"CENTER",x,0); s.x=x end
                if s.id~=e.texture then s.pic:SetTexture(e.texture); s.id=e.texture end
                local label=e.group and tostring(e.count) or ""
                if label~=s.label then s.count:SetText(label); s.label=label end
                if not s.slot:IsShown() then s.slot:Show() end
            end
        end
        for i=idx+1,#slots do if slots[i].slot:IsShown() then slots[i].slot:Hide() end end
        if not host:IsShown() then host:Show() end
    end
    local pending,combat,encounter,away=false,false,false,false
    function M.IsEnabled() return db.maintenanceBuffHints~=false end
    local function queue()
        if pending or combat or encounter or away or not M.IsEnabled() then return end
        pending=true
        C_Timer.After(.18,function()
            pending=false
            if combat or encounter or away or not M.IsEnabled() or not peace() then hide(); return end
            local ok,active=pcall(evaluate)
            if ok then render(active) else hide() end
        end)
    end
    function M.SetEnabled(value)
        if type(value)~="boolean" then return end
        db.maintenanceBuffHints=value        -- only written by explicit user choice
        if value then queue() else hide() end
    end
    SLASH_NRFMAINTBUFFS1="/nrfbuffs"
    SlashCmdList.NRFMAINTBUFFS=function(text)
        local arg=(text or ""):lower():match("^%s*(%S*)%s*$")
        if arg=="on" or arg=="an" then M.SetEnabled(true)
        elseif arg=="off" or arg=="aus" then M.SetEnabled(false) end
        print("/nrfbuffs on|off: "..(M.IsEnabled() and (ENABLE or "on") or (DISABLE or "off")))
    end
    local driver=CreateFrame("Frame")
    for _,evt in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_ALIVE","PLAYER_DEAD","PLAYER_UNGHOST",
        "GROUP_ROSTER_UPDATE","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","ENCOUNTER_START","ENCOUNTER_END",
        "ZONE_CHANGED_NEW_AREA","SPELLS_CHANGED","SPELL_UPDATE_USABLE","PLAYER_STOPPED_MOVING","UNIT_AURA",
        "UNIT_CONNECTION","UNIT_FLAGS","UNIT_IN_RANGE_UPDATE","UNIT_PHASE","ADDON_RESTRICTION_STATE_CHANGED"}) do
        -- A flavor may not implement every optional event.
        pcall(driver.RegisterEvent,driver,evt)
    end
    driver:SetScript("OnEvent",function(_,event,unit)
        -- The restriction event is dispatched before activation: hide first, inspect only after the edge.
        if event=="ADDON_RESTRICTION_STATE_CHANGED" then hide(); queue(); return end
        if event=="PLAYER_REGEN_DISABLED" then combat=true; hide(); return end
        if event=="ENCOUNTER_START" then encounter=true; hide(); return end
        if event=="PLAYER_LEAVING_WORLD" then away=true; hide(); return end
        if event=="PLAYER_DEAD" then hide(); return end
        if event=="PLAYER_ENTERING_WORLD" then combat=false; encounter=false; away=false end
        if event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then catalog={} end
        if event=="PLAYER_REGEN_ENABLED" then combat=false end
        if event=="ENCOUNTER_END" then encounter=false end
        if event:sub(1,5)=="UNIT_" and (not public(unit) or not interested[unit]) then return end
        queue()
    end)
    queue()
end)
