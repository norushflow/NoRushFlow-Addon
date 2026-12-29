-- The expectations are reviewed DB2 skill lines, specialization grants and talent nodes.
-- Never use the addon's candidates to construct the spellbook or to decide what should fit.
local setup=assert(loadfile("tests/test_tartarus.lua"))("fixture")
local profiles={}
local classes
for line in io.lines("tests/data/tartarus-abilities.tsv") do
    local fields={}
    for field in line:gmatch("[^\t]+") do fields[#fields+1]=field end
    local first=fields[1]
    if first=="Retail" or first=="Forever" then
        local class=fields[2]
        if not classes or classes.client~=first then classes={client=first} end
        classes[class]={}
        for j=3,#fields do
            local spec,role=fields[j]:match("^(%d+):(%u+)$")
            local profile={client=first,class=class,spec=tonumber(spec),role=role,spells={}}
            profiles[#profiles+1]=profile
            classes[class][spec]=profile
        end
    elseif first:sub(1,1)~="#" then
        for spec,p in pairs(classes[first]) do
            -- Tiger's Fury 5217 is no longer placed on Forever, the talent 1322605 replaces it (Klassenlauf 20.12.2026).
            if not (p.client=="Forever" and fields[6]:match("^5217:")) and (fields[3]=="-" or (","..fields[3]..","):find(","..spec..",",1,true)) then
                for j=6,#fields do
                    local id,level,rank,bases=fields[j]:match("^(%d+):(%d+):(%d+):?([%d,]*)$")
                    p.spells[#p.spells+1]={id=assert(tonumber(id)),level=tonumber(level),rank=tonumber(rank),
                        category=fields[2],source=fields[4],name=fields[5],bases=bases}
                end
            end
        end
    end
end

if ...=="profiles" then return profiles end

local function prepare(p)
    local f=setup(p.client)
    f.class,f.spec=p.class,p.spec
    -- Forever: Mortal Strike needs the active talent node, a visible higher rank is not enough (Klassenlauf 20.12.2026).
    f.env.C_ClassTalents={GetActiveConfigID=function()return 1 end}
    f.env.C_Traits={GetNodeInfo=function(_,node)assert(node==105941) return {activeRank=1,activeEntry={entryID=130671}} end}
    -- Forever has no inferred tree role. Supply an explicit non-tank group role.
    f.role=p.role=="NONE" and "DAMAGER" or p.role
    f.addon.char.rotationPresetsOff=true
    for _,s in ipairs(p.spells) do f.names[s.id]=s.name end
    f.bindAll()
    f.T.Cycle("click")
    return f
end

local function learn(f,s)
    return f.ability(s.id,s.name,s.rank>0 and s.rank or nil)
end

-- Retail Arms and Fury get no taunt filler outside the tank role, Arms keeps Shift+7 for its own Heroic Leap
-- macro (confirmed only through the separate class macro step). "Retail einrichten", Klassencheck 20.12.2026.
local function open(p,category,role)
    return p.client=="Retail" and p.class=="WARRIOR" and p.spec~=73 and role~="TANK" and category=="taunt"
end
local function leap(p,s) return p.client=="Retail" and p.class=="WARRIOR" and p.spec==71 and s.id==6544 end

-- Classes without a taunt use that key for their first situational spell (zentrale #52).
local taunts={}
for _,p in ipairs(profiles) do for _,s in ipairs(p.spells) do
    if s.category=="taunt" then taunts[p.client..p.class]=true end
end end
local function utility(p) return not taunts[p.client..p.class] or p.client=="Retail" and p.spec==72 end
local function useful(p,s,changes,change)
    return utility(p) and p.role~="TANK" and s.category~="cleanse" and s.category~="calm" and s.category~="click"
        and #changes==1 and change.key=="SHIFT-7" and change.after.id==s.id and change.after.category=="util"
end
local keys={kick="6",stun="SHIFT-6",control="SHIFT-6",def="3",direct="3",heal="3",core="1",cd="Q"}
local function keyFor(category,role)
    if category=="move" then return role=="TANK" and "SHIFT-7" or "7" end
    if category=="util" or category=="taunt" then return role=="TANK" and "7" or "SHIFT-7" end
    return keys[category]
end

local function isolated(p,report)
    local f=prepare(p)
    for _,s in ipairs(p.spells) do
        f.level=s.level>0 and s.level or 90
        f.book={}
        learn(f,s)
        local plan=assert(f.B.Preview())
        local key=keyFor(s.category,p.role)
        local change=plan.changes[1]
        local pass
        if open(p,s.category,p.role) then
            pass=#plan.changes==0 and f.item(plan,"SHIFT-7").reason=="missing"
        elseif leap(p,s) then
            local item=f.item(plan,"SHIFT-7")
            pass=#plan.changes==0 and item.purpose=="move" and item.reason=="manual" and not item.after
                and item.shortcut=="Heroic Leap [@cursor]"
        elseif s.category=="calm" or s.category=="util" and (not utility(p) or p.role=="TANK") then
            pass=#plan.changes==0
        elseif key then
            pass=#plan.changes==1 and change.key==key and change.after.id==s.id
                and change.after.category==s.category
        elseif s.category=="cleanse" then
            pass=#plan.changes==0 and #plan.clicks==0 and not plan.macro
        else
            pass=s.category=="click" and #plan.changes==0 and plan.clicks[1]==s.name
        end
        -- A utility spell of another group may use the utility key when it is the only one.
        pass=pass or useful(p,s,plan.changes,change)
        assert(f.writes==0 and not next(f.B.state.managed))
        if report then report(p,s,pass,change)
        else assert(pass,p.client.." "..p.class.." "..p.spec.." "..s.id.." "..s.name.." "..s.category) end
    end
    for _,flag in ipairs({"future","isPassive","isOffSpec"}) do
        f.book={}
        for _,s in ipairs(p.spells) do
            local entry=learn(f,s)
            if flag=="future" then entry.itemType=2 else entry[flag]=true end
        end
        local plan=assert(f.B.Preview())
        assert(#plan.changes==0 and #plan.clicks==0 and f.writes==0,flag)
    end
    f.verify()
end

if ...=="fixture" then return profiles,isolated,prepare,learn end

local retailCategory={}
for _,p in ipairs(profiles) do
    if p.client=="Retail" then
        for _,s in ipairs(p.spells) do retailCategory[s.id]=s.category end
    end
end
local function replacements(p,count)
    if p.client~="Retail" then return end
    for _,s in ipairs(p.spells) do
        for id in s.bases:gmatch("%d+") do
            local base=tonumber(id)
            local f=prepare(p)
            f.level=s.level
            learn(f,s).actionID=base
            local B=f.B
            f.env.C_Spell.GetOverrideSpell=function(action,spec,known)
                if action==base and spec==0 and known then return s.id end
            end
            local plan=assert(B.Preview())
            local key=keyFor(s.category,p.role)
            local item=key and f.item(plan,key)
            assert(f.writes==0)
            if s.category=="cleanse" then
                assert(retailCategory[base]=="cleanse" and #plan.changes==0 and #plan.clicks==0,s.name)
                assert(B.Confirm() and #B.Plan(true).changes==0 and f.writes==0)
                count.excluded=count.excluded+1
            elseif s.category=="calm" then
                assert(#plan.changes==0,s.name)
                count.calm=count.calm+1
            elseif #plan.changes==1 and plan.changes[1].key=="SHIFT-7" and utility(p) then
                -- Both serve the utility key, whichever of the two the talent leaves (zentrale #52).
                local change=plan.changes[1]
                assert(change.after.id==base and change.after.override==s.id and change.after.category=="util",s.name)
                assert(B.Confirm() and f.action("SHIFT-7")==base and f.writes==1)
                f.idempotent()
                assert(B.Undo() and not f.action("SHIFT-7"))
                count.utility=count.utility+1
            elseif retailCategory[base]~=s.category then
                assert(item.reason=="suggest" and item.suggestion.override==s.id and #plan.changes==0,s.name)
                assert(B.Confirm() and not B.state.managed[f.slot(key)])
                local auto=B.Plan(true)
                assert(not f.item(auto,key).suggestion and #auto.changes==0 and f.writes==0)
                f.env.C_Spell.GetOverrideSpell=function() return base end
                assert(not f.item(B.Preview(),key).suggestion and #B.preview.changes==0)
                count.manual=count.manual+1
            else
                assert(#plan.changes==1 and item.after.id==base and item.after.override==s.id,s.name)
                assert(B.Confirm() and f.action(key)==base and f.writes==1)
                f.idempotent()
                assert(B.Undo() and not f.action(key))
                count.overrides=count.overrides+1
            end
            f.verify()
        end
    end
end

-- Walk both sides of each documented boundary. A complete talent pool is a stress case,
-- not a claim that every optional node is selectable at once. Isolated cases cover alternatives.
local function progression(p,talents,count)
    local f=prepare(p)
    local B=f.B
    local cap=p.client=="Retail" and 90 or 60
    local levels={[1]=true,[10]=true,[cap]=true}
    for _,s in ipairs(p.spells) do
        if s.level>0 then
            assert(s.level<=cap,s.name.." exceeds cap")
            levels[s.level],levels[s.level-1]=true,true
        end
    end
    local health={heal=true,def=true,direct=true}
    for level=1,cap do
        if levels[level] then
            local context=table.concat({p.client,p.class,p.spec,level},"/")
            f.level,f.book=level,{}
            local known,best,names,totals={},{},{},{}
            for i=#p.spells,1,-1 do
                local s=p.spells[i]
                local entry=learn(f,s)
                if s.source=="?" or s.level>level then entry.itemType=2
                elseif s.source=="T" and not talents then entry.isOffSpec=true
                else
                    known[s.id]=s
                    best[s.name]=math.max(best[s.name] or 0,s.rank)
                    if not names[s.name] and s.category~="cleanse" and not open(p,s.category,p.role) then
                        names[s.name]=true
                        local group=health[s.category] and "health" or s.category
                        totals[group]=(totals[group] or 0)+1
                    end
                end
            end
            local before=f.writes
            local plan=assert(B.Preview(),context)
            local used,filled={},{}
            for _,item in ipairs(plan.items) do
                local a=item.after
                if a then
                    local s=assert(known[a.id],context.." unlearned")
                    local util=a.category=="util" and item.key=="SHIFT-7" and utility(p)
                    assert((util or a.category==s.category) and a.name==s.name and best[a.name]==s.rank,context.." "..a.name)
                    assert(not used[a.name] and item.slot==f.slot(item.key),context.." duplicate "..a.name)
                    used[a.name]=true
                    local group=health[s.category] and "health" or s.category
                    if util then
                        if s.category~="util" and totals[group] then totals[group]=totals[group]-1 end
                        group="util"
                    end
                    local intended=item.purpose
                    assert(intended==group or (group=="health" and health[intended])
                        or (group=="control" and intended=="stun" and not totals.stun),context.." wrong key "..item.key)
                    filled[group]=(filled[group] or 0)+1
                end
            end
            for group,total in pairs(totals) do
                if group=="calm" or group=="util" and not utility(p) then -- Only next to the keypad, see test_tartarus_utility.
                elseif group=="click" then assert(#plan.clicks==total,context)
                elseif group~="control" or not totals.stun then
                    local capacity=group=="cd" and 4 or (group=="health" or group=="core") and 2 or 1
                    assert(filled[group]==math.min(total,capacity),context.." unused "..group)
                end
            end
            for _,change in ipairs(plan.changes) do
                if change.before.kind=="spell" then
                    local a,b=known[change.before.id],known[change.after.id]
                    if a.category=="control" and b.category=="stun" then
                        assert(change.key=="SHIFT-6",context)
                        count.promotions=count.promotions+1
                    elseif a.id==1833 and b.id==408 then
                        assert(change.key=="SHIFT-6" and change.before.stealth and not change.after.stealth,context)
                    else
                        assert(a.name==b.name and a.rank<b.rank,context.." reordered "..a.name.." to "..b.name)
                        count.ranks=count.ranks+1
                    end
                end
            end
            assert(f.writes==before and B.Confirm() and f.writes==before+#plan.changes,context)
            assert(not f.action("SHIFT-1") and not f.action("SHIFT-2") and not f.action("H"),context)
            assert(#B.Preview().changes==0,context.." second change")
            count.boundaries=count.boundaries+1
        end
    end
    -- Exercise the explicit role switch even on classes with no taunt.
    local move,taunt=f.action("7"),f.action("SHIFT-7")
    f.T.Cycle("role")
    if p.role=="TANK" then f.T.Cycle("role") end
    local plan=B.Preview()
    for _,change in ipairs(plan.changes) do assert(change.key=="7" or change.key=="SHIFT-7") end
    -- The tank role brings the taunt back.
    local wanted=open(p,"taunt",p.role) and 355 or taunt
    assert(B.Confirm() and f.action("7")==wanted and f.action("SHIFT-7")==move)
    f.idempotent()
    if #plan.changes>0 then
        assert(B.Undo() and f.action("7")==move and f.action("SHIFT-7")==taunt)
    end
    f.verify()
end

for _,client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    local count={boundaries=0,ranks=0,promotions=0,overrides=0,manual=0,excluded=0,calm=0,utility=0}
    local builds,tests=0,0
    for _,p in ipairs(profiles) do
        if p.client==client then
            isolated(p)
            replacements(p,count)
            progression(p,false,count)
            progression(p,true,count)
            builds,tests=builds+1,tests+#p.spells
        end
    end
    assert(count.promotions>0)
    if client=="Forever" then
        assert(builds==27 and tests==3463 and count.ranks>0)
    else
        assert(builds==40 and tests==1416 and count.overrides==103 and count.excluded==6 and count.manual==1
            and count.utility==6 and count.calm==1)
    end
    print("Tartarus",client,"builds",builds,"isolated",tests,"boundaries",count.boundaries,
        "role switches",builds*2,"rank changes",count.ranks,"control to stun",count.promotions,
        "overrides",count.overrides,"excluded cleanses",count.excluded,"manual",count.manual)
end
