-- Zentrale #80: a druid of level 10 has learned Growl, Maul and Demoralizing Roar, but the bear page stayed empty.
-- Two causes: a copy on another key of the normal bars counted as "already there", and Forever ignored a form that the client lists
-- only after its spells were reported.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local bear={[6795]=true,[99]=true,[6807]=true}
local one,seven,q=97,101,102 -- Maul, Growl, Demoralizing Roar on the bear page: keys 1, 7 and Q
local function id(f,slot) local a=f.bar[slot] return a and a.kind=="spell" and a.id or a and a.kind or nil end
local function begin(spec,o)
    local profile for _,x in ipairs(X.profiles) do if x.client=="Forever" and x.class=="DRUID" and x.spec==spec then profile=x end end
    local f,B,K=F.start("Forever","DRUID",10,nil,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    local form=not o.later
    function f.book(all) f.spells={} for _,s in ipairs(profile.spells) do
        if s.source~="?" and s.source~="T" and s.level<=10 and (all or not bear[s.id]) then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end end
    f.book(form)
    f.env.GetNumShapeshiftForms=function() return form and 1 or 0 end
    f.env.GetShapeshiftFormInfo=function(i) if i==1 and form then return 1,f.shape==1,true,5487 end end
    for slot,spell in pairs(o.bar or {}) do f.bar[slot]={kind="spell",id=spell} end
    assert(K.Automatic()) f.wait() f.wait()
    function f.form10() form=true end
    function f.shift() for _,s in ipairs({1,0}) do f.form(s) f.tell("UPDATE_SHAPESHIFT_FORM") f.tell("UPDATE_BONUS_ACTIONBAR") f.wait() end end
    function f.relog() f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() f.wait() end
    return f,B,K
end
local function full(f,when)
    assert(id(f,one)==6807 and id(f,seven)==6795 and id(f,q)==99,
        when..": 1 "..tostring(id(f,one)).." 7 "..tostring(id(f,seven)).." Q "..tostring(id(f,q)))
end
local function always(f,K,when)
    full(f,when) f.shift() full(f,when..", form and back") f.relog() full(f,when..", reload")
    f.menu() assert(K.Automatic()) f.wait() full(f,when..", second click")
end
for _,spec in ipairs({1,2,3}) do
    local f,B,K=begin(spec,{})
    always(f,K,"spec "..spec..", free bars")

    -- Copies on the Shift row, for example put there by the client. They stay, and the bear page is filled nevertheless.
    f,B,K=begin(spec,{later=true})
    f.relog()
    local free={} for slot=61,67 do if not f.bar[slot] and #free<3 then free[#free+1]=slot end end
    assert(#free==3,"three free slots on the Shift row")
    for i,spell in ipairs({6795,99,6807}) do f.bar[free[i]]={kind="spell",id=spell} f.event("ACTIONBAR_SLOT_CHANGED",free[i]) end
    f.book(true) f.form10() f.tell("LEARNED_SPELL_IN_SKILL_LINE",6795) f.tell("SPELLS_CHANGED") f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    full(f,"spec "..spec..", copies on the Shift row, learned later")
    for i,spell in ipairs({6795,99,6807}) do assert(id(f,free[i])==spell,"following never takes the player's copy") end
    always(f,K,"spec "..spec..", copies on the Shift row")

    -- The client lists the new form only after the spellbook was followed. No change of form is needed any more.
    f,B,K=begin(spec,{later=true})
    f.relog() assert(not id(f,seven),"nothing before it is learned")
    f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    f.book(true) f.tell("LEARNED_SPELL_IN_SKILL_LINE",6795) f.tell("SPELLS_CHANGED") f.wait()
    f.form10() f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    always(f,K,"spec "..spec..", form listed late")
end

-- What the player put on the bear page stays while following.
local f,B,K=begin(2,{later=true})
f.relog() f.bar[seven]={kind="item",id=7}
f.book(true) f.form10() f.tell("SPELLS_CHANGED") f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
assert(id(f,seven)=="item" and id(f,one)==6807,"the player's item on 7 stays, the other keys are filled")
print("forever bear page at level 10 ok")
