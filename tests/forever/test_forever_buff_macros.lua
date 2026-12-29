-- Zentrale #80: a buff for one friend lies on the grid as a macro in every class: living friend under the mouse, living friendly
-- target, then self. Group buffs stay plain spells, the key stays, and nothing of the player is replaced or moved.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local units={["@mouseover"]="mouse",["@target"]="target",["@player"]="player"}
local function lands(body,world)
    for condition in assert(body:match("\n/cast (.+)$")):gmatch("%[(.-)%]") do
        local at,rest=condition:match("^(@%a+),?(.*)$")
        local unit,ok=assert(units[at],condition),true
        local state=unit=="player" and "help" or world[unit]
        for word in rest:gmatch("%a+") do if word=="nodead" then ok=ok and state~=nil and state~="dead" else ok=ok and (state==word or state=="dead" and word=="help") end end
        if ok then return unit end
    end
end
local group={[21849]=true,[21562]=true,[23028]=true}
local function text(f,slot) local a=f.bar[slot] if not a or a.kind~="macro" then return end
    for _,m in ipairs(f.list) do if m.name==a.name then return m.body end end end
local function describe(a) return a and tostring(a.kind).." "..tostring(a.name or a.id) or "empty" end
local function begin(class,spec,level,o)
    o=o or {}
    local profile for _,x in ipairs(X.profiles) do if x.client=="Forever" and x.class==class and x.spec==spec then profile=x end end
    local f,B,K=F.start("Forever",class,level,nil,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    function f.learn(top,skip) f.spells={} for _,s in ipairs(profile.spells) do if s.source~="?" and s.level<=top and not (skip and (s.id==skip or s.id==1126)) then
        f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end end
    f.learn(level,o.skip)
    if o.before then o.before(f,B,K) end
    function f.relog() f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait() end
    if not o.idle then f.ok,f.report=K.Automatic() f.wait() end
    return f,B,K
end

-- Every class at three levels: the rule, the length, the group spells, and a second click or a reload changes nothing.
local seen={}
for _,x in ipairs(X.profiles) do if x.client=="Forever" and x.spec~="none" then for _,level in ipairs({10,40,60}) do
    local f,B,K=begin(x.class,x.spec,level)
    local family,buffs=B.Tartarus.KeypadSpellFamily,{}
    for _,v in ipairs(B.ClassVariants() or {}) do if v.kind=="BF" then buffs[v.id]=v end end
    local function look(when)
        local state={}
        for _,offset in ipairs({0,48,60}) do for slot=offset+1,offset+12 do
            local a,body=f.bar[slot],text(f,slot)
            local where=x.class.." "..tostring(x.spec).." L"..level.." "..when.." slot "..slot..": "
            state[slot]=describe(a)
            if B.state.keypad.supply["grid:"..slot] and a then
                if a.kind=="spell" then assert(not buffs[family(a.id)],where.."single buff without its macro "..describe(a)) end
                if a.kind=="macro" then
                    local v=B.state.keypad.supply["grid:"..slot]
                    assert(v.kind=="macro" and v.name==a.name and body and #body<=255,where..describe(a))
                    for id in pairs(group) do assert(not (B.SpellName(id) and body:find(B.SpellName(id).."$")),where.."group buff") end
                    assert(lands(body,{mouse="help",target="help"})=="mouse" and lands(body,{target="help"})=="target"
                        and lands(body,{mouse="harm",target="help"})=="target" and lands(body,{mouse="dead",target="help"})=="target"
                        and lands(body,{mouse="harm",target="harm"})=="player" and lands(body,{})=="player" and lands(body,{mouse="dead",target="dead"})=="player",where..body)
                    seen[x.class]=(seen[x.class] or 0)+1
                end
            end
        end end
        return state
    end
    assert(f.ok,x.class.." "..level.." "..table.concat(f.report and f.report.rows or {},"\n"))
    local first,macros=look("click"),#f.list
    f.relog() local later=look("reload") for slot,a in pairs(first) do assert(later[slot]==a,x.class.." reload moved "..slot..": "..a.." -> "..later[slot]) end
    local writes=f.writes f.tell("SPELLS_CHANGED") f.wait() assert(f.writes==writes,x.class.." keeps writing")
    f.menu() assert(K.Automatic()) f.wait() later=look("second click")
    for slot,a in pairs(first) do assert(later[slot]==a,x.class.." second click moved "..slot..": "..a.." -> "..later[slot]) end
    assert(#f.list==macros,x.class.." makes copies of its macros")
end end end
for _,class in ipairs({"DRUID","MAGE","PRIEST","PALADIN"}) do assert((seen[class] or 0)>0,class.." has no buff macro") end

-- Mark of the Wild on 9, level 10. "Undo" brings the bar back.
local nine,mark=11,5232 -- Rank 2 of level 10. The macro has the name without a rank.
local function plain(a) return a and a.kind=="spell" and a.id end
local f,B,K=begin("DRUID",2,10,{before=function(f) f.bar[nine]={kind="spell",id=5176} end})
assert(text(f,nine) and text(f,nine):find(B.SpellName(mark),1,true),"9 "..describe(f.bar[nine]))
f.menu() assert(K.Undo()) assert(plain(f.bar[nine])==5176,"undo: "..describe(f.bar[nine]))

-- Learned later: it comes as a macro by itself.
f,B,K=begin("DRUID",2,10,{skip=mark})
assert(not text(f,nine)) f.relog() f.learn(10) f.tell("LEARNED_SPELL_IN_SKILL_LINE",mark) f.tell("SPELLS_CHANGED") f.wait()
assert(text(f,nine),"learned later: "..describe(f.bar[nine]))

-- A character of test.52 has the plain spell. Login and new spells leave it, the next click makes the macro.
f,B,K=begin("DRUID",2,10)
f.bar[nine]={kind="spell",id=mark} B.state.keypad.supply["grid:11"]={slot=nine,key="9",kind="spell",id=mark}
B.state.classMacros=nil for i=#f.list,1,-1 do if f.list[i].name:find("^NRFMark") then table.remove(f.list,i) end end
local count=#f.list
f.relog() f.relog() assert(plain(f.bar[nine])==mark and #f.list==count,"update without a click: "..describe(f.bar[nine]))
f.menu() assert(K.Automatic()) f.wait() assert(text(f,nine),"update and click: "..describe(f.bar[nine]))

-- No free macro slot: the spell stays, the list says so, no macro of the player is touched.
f,B,K=begin("DRUID",2,10,{idle=true,before=function(f) for i=#f.list+1,30 do f.list[i]={name="Own"..i,icon=134400,body="/wave"..i} end
    local create=f.env.CreateMacro f.env.CreateMacro=function(...) if #f.list<30 then return create(...) end end end}) -- WoW refuses a 31st.
K.Automatic() f.wait()
assert(plain(f.bar[nine])==mark and #f.list==30,"full macro list: "..#f.list.." "..describe(f.bar[nine]))
for _,m in ipairs(f.list) do assert(m.name:find("^NRFRot") or m.body=="/wave"..m.name:match("%d+$"),m.name.." "..m.body) end
f.menu() assert(K.Preview())
local said for _,line in ipairs(K.shown.rows) do said=said or line:sub(1,1)=="!" and line:find(B.SpellName(mark),1,true) end
assert(said,"the list names the missing macro slot\n"..table.concat(K.shown.rows,"\n"))

-- A macro the player edited belongs to the player: neither the reload nor a new spell takes or rewrites it.
f,B,K=begin("DRUID",2,10)
local own=f.bar[nine].name
for _,m in ipairs(f.list) do if m.name==own then m.body=m.body.."\n/wave" end end
f.relog() f.learn(20) f.tell("SPELLS_CHANGED") f.wait()
assert(f.bar[nine] and f.bar[nine].name==own and text(f,nine):find("/wave",1,true),"edited macro: "..describe(f.bar[nine]))
print("forever buff macros ok")
