local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
local B,T,M,Store=NRF.Bars,NRF.Bars.Tartarus,NRF.MacroTools,NRF.RotationStore
local D={}
B.DPSPlacement=D
local function tr(de,en) return GetLocale()=="deDE" and de or Project.Inline(de,en) end
local function roleOf(record)
    local role=record.preset or record.templateKind
    if role=="area" or role=="aoe" or role=="ae" then return "area" end
    if role=="heal" then return "heal" end
    if B.Text(record.label) then
        local label=record.label:lower()
        if label:match("%[aoe%]%s*$") or label:match("%[ae%]%s*$")
            or label:match("%[fläche%]%s*$") then return "area" end
    end
    if role=="damage" or role=="single" then return "damage" end
    if (role=="bear" or role=="caster") and record.formRoute==role then return role end
end
local function ready()
    return B.state and B.state.enabled and not B.Blocked() and B.CursorFree() and B.CanPlace()
        and not NRF.char.rotationPresetsOff and not Store.TalentChangePending()
        and Store.SpecKey()==Store.Spec() and type(NRF.ReadDPSSequences)=="function"
end
local function liveTarget(slot,key)
    if not B.ValidSlot(slot) or B.state.protected[slot] then return end
    local links=B.Layout().links
    if B.state.profile~="tartarus" or not B.Table(links) or not B.Table(links[key])
        or type(T.UniqueKey)~="function" or not T.UniqueKey(key,links[key]) or T.Resolve(key)~=slot or T.Reserved(slot,key,true) then return end
    local actual=B.Read(slot)
    if actual and actual.kind=="empty" then
        local owned=B.state.managed[slot]
        if not owned or (owned.kind=="empty" and owned.key==key) then return actual end
    end
end
-- The keypad takes the followed default first, then the oldest sequence whose macro is untouched or missing.
local function usable(record)
    if not B.Text(record.key) or not B.Text(record.body) then return false end
    local index,scope=B.MacroLookup(record.key,true)
    if not index then return scope=="missing" or scope=="removed" end
    local name,_,body=B.Call(GetMacroInfo,index)
    return scope=="character" and name==record.key and B.RouteBody(body)==B.RouteBody(record.body)
end
local function makeChoice(records,role)
    local chosen
    if B.keypadRun then
        local list={}
        for _,record in ipairs(records) do
            if B.Table(record) and roleOf(record)==role and usable(record) and not (NRF.IdleRotation and NRF.IdleRotation(record,true)) then
                if record.followOwner~=nil then table.insert(list,1,record) else list[#list+1]=record end
            end
        end
        records={list[1]}
    end
    for _,record in ipairs(records) do
        if B.Table(record) and roleOf(record)==role then
            if chosen then return nil,"ambiguous" end
            chosen=record
        end
    end
    if not chosen then return nil,"missing" end
    if not B.Text(chosen.key) or not NRF.RotationCompiler.IsAddonMacro(chosen.key)
        or not B.Table(chosen.steps) or #chosen.steps==0 or not B.Text(chosen.body) then return nil,"unverified" end
    return chosen
end
local function candidate(slot,key,role,records,used,serial,book,reserved,drafts)
    if not liveTarget(slot,key) then return end
    local record, reason = makeChoice(records,role)
    if not record and reason=="missing" and (role=="damage" or role=="area" or role=="heal" or role=="bear" or role=="caster") then
        local wants=drafts or NRF.RotationDrafts and NRF.RotationDrafts()
        local draft=wants and wants[role]
        -- The keypad plans as if replaceable buttons were empty. What the player put on G stays there.
        if (role=="area" or role=="heal") and type(GetActionInfo)=="function" then
            local ok,held=pcall(GetActionInfo,slot)
            if not ok or not B.Public(held) or held~=nil then return end
        end
        if not draft or not B.Table(draft.steps) or #draft.steps==0 or not B.Number(serial)
            or serial<0 or serial%1~=0 then return end
        for offset=1,512 do
            local name=NRF.RotationBrand.keyPrefix..(serial+offset)
            if #name>16 then return end
            if not used[name:lower()] and not book.names[name:lower()] and not reserved[name]
                and not (M.Held and M.Held(name)) and not _G[NRF.RotationCompiler.ButtonName(name)] then
                local row=Store.Clone(draft)
                row.key,row.templateKind,row.preset=name,role,nil
                return {slot=slot,key=key,role=role,record=row,name=name,create=true,new=true,serial=serial+offset}
            end
        end
        return
    end
    if not record or reserved[record.key] then return end
    local index,scope=B.MacroLookup(record.key,true)
    if index and scope=="character" then
        local name,_,body=B.Call(GetMacroInfo,index)
        if name~=record.key or not B.Text(body) or B.RouteBody(body)~=B.RouteBody(record.body) then return end
    elseif not index and (scope=="missing" or scope=="removed") then
        -- Recreate only a compiled saved sequence. The write path confirms the old body.
    else return end
    -- The default of another character: the own version of it, or nothing while none of its spells is learned.
    local own
    if NRF.OwnRotation then
        local wants=drafts or NRF.RotationDrafts and NRF.RotationDrafts()
        own=NRF.OwnRotation(record,role,wants and wants[role],index~=nil)
        if own==false then return end
    end
    return {slot=slot,key=key,role=role,record=own or Store.Clone(record),name=record.key,create=not index,own=own and true or nil}
end

function D.Preview()
    if not ready() or B.state.profile~="tartarus" then return end
    local records,used,serial=NRF.ReadDPSSequences()
    local book=M.Library()
    if not B.Table(records) or not B.Table(used) or not book
        or not M.Ready(book) then return end
    if M.CharacterTab and M.CharacterTab() then return nil,"macroTab" end
    local owner=B.Call(UnitGUID,"player")
    if not B.Text(owner) or not B.Table(book.owner) or book.owner.guid~=owner then return end
    local single,area=T.Resolve("F"),T.Resolve("G")
    local p={owner=owner,spec=Store.Spec(),class=Store.Class(),
        single=single,area=area,actions={}}
    if single==area then return p end
    local drafts=Project.client=="Forever" and p.class=="DRUID" and NRF.RotationDrafts and NRF.RotationDrafts()
    local druid=drafts and drafts.bear~=nil
    local room=book.max-#book.entries
    local healer=NRF.HealerSpec and NRF.HealerSpec()
    local reserved={}
    local first
    local function managedBear()
        local own=single and B.state.managed[single]
        return own and own.dpsRole=="bear" and B.Same(B.Read(single),own) and B.VerifiedMacro(own)
    end
    for i,role in ipairs(druid and {"bear","caster"} or {"damage",healer and "heal" or "area"}) do
        local slot=i==1 and single or i==2 and area or nil
        local key=i==1 and "F" or "G"
        local row=slot and (role~="caster" or first or managedBear())
            and candidate(slot,key,role,records,used,serial,book,reserved,drafts)
        if i==1 and row and (not row.create or room>0) then first=true end
        if row and row.create and room<1 then
            p.full, p.short = true, p.short or {}
            p.short[key] = true
        end
        if row and (not row.create or room>0) then
            if row.create then room=room-1 end
            reserved[row.name]=true
            p.actions[#p.actions+1]=row
        end
    end
    return p
end
function D.Match(p)
    return p and M.Equal(p,D.Preview())
end
function D.RoleName(role)
    return role=="bear" and tr("Bärenrotation","Bear rotation")
        or role=="caster" and tr("Zauberrotation (Normalgestalt)","Caster rotation (normal form)")
        or role=="heal" and tr("Heilrotation","Healing rotation") or role=="area" and tr("Flächenschaden","Area damage") or tr("Einzelziel","Single target")
end
function D.Rows(plan)
    local rows={}
    for _,o in ipairs(plan and plan.actions or {}) do
        local label=D.RoleName(o.role)
        rows[#rows+1]=o.key.." · "..label.." · "..(o.record.label or o.name)
            ..(o.create and tr(" · Makro anlegen"," · Create macro") or "")
    end
    return rows
end

function NRF.VerifyDPSBarMacro(action)
    if not B.Table(action) or not B.Text(action.name) or not B.Text(action.dpsBody)
        or not NRF.RotationCompiler.IsAddonMacro(action.name) or Store.TalentChangePending()
        or action.dpsSpec~=Store.Spec() or action.dpsClass~=Store.Class() then return false end
    local index,scope=B.MacroLookup(action.name,true)
    if index~=action.id or scope~="character" then return false end
    local name,_,body=B.Call(GetMacroInfo,index)
    local records=NRF.ReadDPSSequences and NRF.ReadDPSSequences()
    local found
    for _,record in ipairs(records or {}) do
        if record.key==name and roleOf(record)==action.dpsRole and B.RouteBody(record.body)==action.dpsBody then
            if found then return false end
            found=true
        end
    end
    return found and name==action.name and B.Text(body) and B.RouteBody(body)==action.dpsBody
end

local function apply(p, append)
    if not D.Match(p) or #p.actions==0 then return false end
    local correct=B.Call(UnitGUID,"player")==p.owner
    if not correct then return false end
    local changes={}
    for _,o in ipairs(p.actions) do
        if not ready() or not liveTarget(o.slot,o.key) or Store.Spec()~=p.spec or Store.Class()~=p.class
            or B.Call(UnitGUID,"player")~=p.owner then return false end
        if not NRF.PrepareDPSSequence(o) then return false end
    end
    for _,o in ipairs(p.actions) do
        local index,scope=B.MacroLookup(o.name,true)
        if not index or scope~="character" then return false end
        local _,_,body=B.Call(GetMacroInfo,index)
        if not B.Text(body) then return false end
        local after={kind="macro",id=index,name=o.name,key=o.key,dpsBody=B.RouteBody(body),
            dpsRole=o.role,dpsClass=p.class,dpsSpec=p.spec,category=(o.role=="area" or o.role=="heal" or o.role=="caster") and "second" or "rotation"}
        if not NRF.VerifyDPSBarMacro(after) then return false end
        changes[#changes+1]={slot=o.slot,key=o.key,before={kind="empty",key=o.key},after=after}
    end
    return B.ApplyDPSPlacement(changes,append==true)
end
D.Apply=apply
end)
