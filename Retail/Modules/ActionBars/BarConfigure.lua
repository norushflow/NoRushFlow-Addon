-- A single, explicit operation. The existing Keypad planner owns spell
-- priorities. The class module owns its macros. No timers or login writes.
local _, Project = ...
Project.Register("Retail","NRF",function(_, NRF)
local B, M, R = NRF.Bars, NRF.MacroTools, NRF.CharacterRotation
local T, Store = B.Tartarus, NRF.RotationStore
local function tr(de,en) return GetLocale()=="deDE" and de or Project.Inline(de,en) end
local C = {}
B.Configure = C
local function layout()
    local s = B.state
    if s.profile ~= "tartarus" then return end
    local old=s.tartarus or {}
    local view={links=Store.Clone(old.links or {}), role=old.role, macro=old.macro,
        ["SHIFT-1"]=old["SHIFT-1"], ["SHIFT-2"]=old["SHIFT-2"]}
    if Project.client=="Retail" then view.click=old.click end
    if not next(view.links) then
        -- Detection reads only existing, unique bindings on visible regular
        -- bars. Check F/G first. A partially calibrated layout is authoritative.
        for _,row in ipairs({3,2,1}) do
            for _,key in ipairs(T.rows[row]) do
                local link = T.Find(key,nil,view.links)
                if link and T.UniqueKey(key,link) then
                    view.links[key] = link
                end
            end
        end
        if Project.client=="Forever" and view.links["SHIFT-1"] and not view["SHIFT-1"] then
            view["SHIFT-1"]="extra"
        end
    end
    return view
end

local function resolve(plan,key)
    local links=plan.layout.links
    if T.UniqueKey(key,links[key]) then return T.Resolve(key,nil,links) end
end

local function open(plan,key)
    local slot=resolve(plan,key)
    if not slot or T.Reserved(slot,key,true) or B.state.protected[slot] then return end
    local owned=B.state.managed[slot]
    if owned and (owned.kind~="empty" or owned.key~=key) then return end
    local live=B.Read(slot)
    if live and live.kind=="empty" then return slot end
end

local function classOffer(plan)
    local choice,key
    if Project.client=="Retail" then
        key="SHIFT-7"
        choice=B.ClassShortcut(key,plan.role,true)
    else
        choice=B.ClassChoices(true)[1]
        for _,k in ipairs({"SHIFT-1","SHIFT-2"}) do
            if plan.layout[k]=="extra" then
                key=key or k
                if open(plan,k) then key=k break end
            end
        end
    end
    if not choice or choice.reason or not R.Eligible({id=choice.rank,name=choice.spell}) then return end
    local slot=key and open(plan,key)
    if not slot then
        local dest=key and resolve(plan,key)
        local own=dest and B.state.managed[dest]
        local live=dest and B.Read(dest)
        local why
        if not dest then why=tr("nicht verknüpft oder uneindeutig","not linked or ambiguous")
        elseif Project.client=="Retail" and B.state.protected[dest] and live and live.kind=="empty"
            and B.state.profile=="tartarus" and B.state.enabled and not T.Reserved(dest,key,true)
            and B.Table(B.Layout().links) and B.Layout().links[key] then
            why=tr("geschützt · Rechtsklick zum Freigeben","protected · Right-click key to release")
        elseif B.state.protected[dest] or T.Reserved(dest,key,true) then why=tr("geschützt","protected")
        elseif own and live and own.key==key and own.classSpell==choice.base and live.kind=="macro"
            and B.Same(own,live) and B.VerifyClass(own,dest,live.id)
            and select(3,B.Call(GetMacroInfo,live.id))==choice.body then why=tr("beibehalten","keep")
        else why=tr("belegt","occupied") end
        return nil, key or "Extra", choice.spell,why
    end
    local option=B.ClassProposal(choice.index,slot,false,key)
    if not option or not option.entry or option.click or option.key~=key or option.body~=choice.body
        or (not option.id and plan.capacity<1) then return nil,key,choice.spell end
    return option
end

-- Keep an unavailable F visible without guessing at the player's profile.
local function damageNotice(plan)
    if NRF.char.rotationPresetsOff then return tr("Vorlagen ausgeschaltet","Presets disabled") end
    if not plan.wants.damage then return tr("Keine passende gelernte Folge","No matching learned sequence") end
    local slot=resolve(plan,"F")
    if not slot then return tr("Verknüpfung fehlt oder ist mehrdeutig","Binding missing or ambiguous") end
    if B.state.protected[slot] or T.Reserved(slot,"F",true) then return tr("Geschützt","Protected") end
    local live=B.Read(slot)
    if live and live.kind~="empty" then return tr("Belegt, bleibt erhalten","Occupied, kept") end
    if B.Table(NRF.char.presetKeys) and NRF.char.presetKeys.damage then
        local _,_,reason,stage=B.Rotation(plan.spec,nil,"damage")
        if reason=="macroMissing" then return tr("Verknüpftes Makro fehlt","Linked macro missing") end
        if stage=="CUSTOM" then return tr("Eigene Folge bleibt erhalten","Custom sequence kept") end
        return tr("Verknüpfte Folge oder Makro prüfen","Check linked sequence or macro")
    end
    if plan.capacity<1 then return tr("Kein Platz für ein Charaktermakro","Character macros full") end
    return tr("Platz oder Makro prüfen","Check slot or macro")
end

local function summarize(plan)
    local rows={}
    local function detail(key, offer, reason)
        if offer then
            local names,seen={},{}
            for _,step in ipairs(offer.record.steps) do
                if not seen[step.name] then names[#names+1]=step.name;seen[step.name]=true end
            end
            local title=key=="F" and tr("Schaden","Damage") or tr("Heilung","Healing")
            local mode=offer.retained and tr("Text bleibt","keep text") or offer.update and tr("Folge auffrischen","Refresh steps")
                or offer.placed and tr("beibehalten","keep") or offer.create and tr("neues Makro","new macro")
                or tr("verwenden","use")
            rows[#rows+1]=key.." · "..title.." · "..mode.." · "..table.concat(names,", ")
        elseif reason then
            local why=reason=="different" and tr("Makrotext geändert, Bestand bleibt","Different text, keep current")
                or tr("Platz oder Makro prüfen","Check slot or macro")
            rows[#rows+1]=key.." · "..why
        end
    end
    if plan.damageReason=="unavailable" then
        rows[#rows+1]="F · "..damageNotice(plan)
    else
        detail("F",plan.damage,plan.damageReason)
    end
    detail("G",plan.heal,plan.healReason)
    if Project.client=="Retail" and not plan.wants.heal and open(plan,"G") then
        rows[#rows+1]=tr("G · Keine zweite NRF-Folge für diese Spezialisierung",
            "G · No second NRF sequence for this specialization")
    end
    if plan.extra then
        local restore=plan.extra.recreate and tr("Neu anlegen · ","Recreate · ") or ""
        rows[#rows+1]=T.Caption(plan.extra.key).." · "..restore..plan.extra.body:match("\n(.+)$")
    elseif plan.extraReason then
        local name=T.Caption(plan.extraReason)
        rows[#rows+1]=name.." · "..plan.extraSpell.." · "..(plan.why or tr("Makro prüfen","Check macro"))
    end
    for _,v in ipairs(plan.spells) do rows[#rows+1]=T.Caption(v.key).." · "..v.after.name end
    for _,name in ipairs(plan.clicks or {}) do
        rows[#rows+1]=tr("Klickleiste · Nur Vorschlag · ","Click bar · Suggestion only · ")..name
    end
    if #rows==0 then rows[1]=tr("Keine passende freie Taste.","No matching free key.") end
    return rows
end

local function proposal()
    local level=B.Call(UnitLevel,"player")
    if not B.state or not R.Pilot() or B.Blocked() or not B.CursorFree() or not B.Supported()
        or not B.Number(level) or level<1 or Store.TalentChangePending() or not NRF.char
        or Store.SpecKey()~=Store.Spec() then return end
    local view=layout()
    if not view then return end
    local wants=NRF.SetupRotationWants()
    if not wants then return end
    local book=M.Library()
    if not book or not M.Ready(book) or M.CharacterTab() or type(PickupMacro)~="function" then return end
    if B.state.profile~="tartarus" and not (view.links.F and view.links.G and view.links["7"] and view.links["SHIFT-7"]) then return end
    local p={layout=view,class=Store.Class(),spec=Store.Spec(),level=level,role=T.Role(view),
        book=book,capacity=book.max-#book.entries,wants=wants,reserved={},count=0}
    local f=resolve(p,"F")
    local g=resolve(p,"G")
    if wants.damage and not NRF.char.rotationPresetsOff then
        p.damage,p.damageReason=R.Offer(p,"damage","F",f,wants.damage)
        if not p.damage then p.damageReason=p.damageReason or "slot" end
        if p.damage and wants.heal then
            p.heal,p.healReason=R.Offer(p,"heal","G",g,wants.heal)
            if not p.heal then p.healReason=p.healReason or "slot" end
        end
    end
    if Project.client=="Retail" and not p.damage and (not p.damageReason or p.damageReason=="slot") then
        p.damageReason="unavailable"
    end
    for _,slot in ipairs({"damage","heal"})do
        local o=p[slot]
        if o and (not o.placed or o.update) then p.count=p.count+1 end
    end
    p.extra,p.extraReason,p.extraSpell,p.why=classOffer(p)
    if p.extra then p.count=p.count+1 end
    local bar=T.Plan(false,p)
    if not bar then return end
    if Project.client=="Retail" then p.label,p.clicks=bar.label,bar.clicks end
    p.spells={}
    for _,v in ipairs(bar.changes) do
        if v.after.kind=="spell" and v.before.kind=="empty" and open(p,v.key)==v.slot and R.Eligible(v.after) then
            p.spells[#p.spells+1]=v
        end
    end
    p.count=p.count+#p.spells
    p.rows=summarize(p)
    return p
end

function C.Preview()
    if C.busy then return end
    local ok,p=pcall(proposal)
    if ok then return p end
end

local function current(p)
    return not B.Blocked() and B.CursorFree() and Store.Class()==p.class and Store.Spec()==p.spec
        and Store.SpecKey()==p.spec and not Store.TalentChangePending() and B.Call(UnitLevel,"player")==p.level
        and T.Role(p.layout)==p.role and M.Equal(NRF.SetupRotationWants(),p.wants)
end

-- Called by the regular placement path, including after cursor pickup.
function C.ValidChange(change)
    local p=C.applying
    local o=change.after
    return p and T.UniqueKey(change.key,B.Layout().links[change.key])
        and B.Call(UnitGUID,"player")==p.book.owner.guid and Store.Class()==p.class
        and Store.Spec()==p.spec and Store.SpecKey()==p.spec and not Store.TalentChangePending()
        and B.Call(UnitLevel,"player")==p.level and T.Role()==p.role
        and (o.kind~="spell" or R.Eligible(o))
        and M.Equal(NRF.SetupRotationWants(),p.wants)
end

local function configure(preview)
    if not preview or preview.count==0 then return end
    local p=proposal()
    if not M.Equal(preview,p) or not current(p) then return end
    local s=B.state
    if not s.tartarus then s.tartarus={} end
    if not s.tartarus.links or not next(s.tartarus.links) then
        s.tartarus.links=Store.Clone(p.layout.links)
        s.tartarus["SHIFT-1"]=p.layout["SHIFT-1"]
    end
    s.enabled,s.profile,s.auto,s.classAuto=true,"tartarus",false,false
    B.preview=nil
    local book=p.book
    local function allowed(key,slot)
        return current(p) and T.Resolve(key)==slot and open(p,key)==slot
            and M.Equal(book,M.Library()) and M.Ready(book) and not M.CharacterTab()
    end
    for _,slot in ipairs({"damage","heal"}) do
        local o=p[slot]
        if o then
            if not o.placed and not allowed(o.key,o.slot) then return end
            if o.placed and (not current(p) or resolve(p,o.key)~=o.slot or T.Resolve(o.key)~=o.slot
                or not B.Same(B.Read(o.slot),B.Rotation(p.spec,o.entry.name,o.preset))) then return end
            book=R.Prepare(p,o,book)
            if not book or not current(p) then return end
        end
    end
    local extra
    if p.extra then
        local x=p.extra
        if not allowed(x.key,x.slot) then return end
        local live=B.ClassProposal(x.index,x.slot,false)
        if not live or live.key~=x.key or live.body~=x.body or live.rank~=x.rank
            or not M.Equal(live.entry,x.entry) or not M.Equal(live.recreate,x.recreate)
            or (not live.id)~=(not x.id) then return end
        extra=B.PrepareClass(live,false)
        if not extra or not current(p) or not B.ClassStillAllowed(extra) then return end
        book=M.Library()
        if not book then return end
    end
    local batch={changes={},keys={},empty={}}
    local function append(v)
        if not allowed(v.key,v.slot) or batch.keys[v.slot] or v.before.kind~="empty" then return end
        batch.keys[v.slot]=v.key
        batch.changes[#batch.changes+1]=v
        return true
    end
    -- Re-read after all insertions. Blizzard may have sorted the macro list.
    for _,slot in ipairs({"damage","heal"}) do
        local o=p[slot]
        if o then
            local action,record=B.Rotation(p.spec,nil,slot)
            if not action or action.name~=o.entry.name or record.body~=o.entry.body then return end
            if o.placed then
                if not B.Same(B.Read(o.slot),action) then return end
            else
                action.key,action.category=o.key,slot=="damage" and "rotation" or "second"
                if not append({key=o.key,slot=o.slot,before={kind="empty",key=o.key},after=action}) then return end
            end
        end
    end
    local actual=T.Plan(false,p)
    if not actual or not M.Equal(actual.changes,p.spells) then return end
    for _,v in ipairs(p.spells) do
        if not R.Eligible(v.after) or not append(v) then return end
    end
    if extra and not append(extra) then return end
    if #batch.changes==0 then return true end
    C.applying=p
    return B.ApplyConfigured(batch)
end

function C.Click(preview)
    if C.busy then return end
    C.busy=true
    local ok,done=pcall(configure,preview)
    C.busy,C.applying=nil,nil
    B.preview=nil
    B.status=ok and done and "done" or "stale"
    B.RefreshMenu()
    return ok and done
end
end)
