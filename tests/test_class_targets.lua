-- zentrale #77: where a class macro of Retail lands, by kind of spell. The conditions are played through like the game does it.
if ONLY and #ONLY({"Retail"})==0 then return end
local setup, spell = assert(loadfile("tests/test_class_macros.lua"))("fixture")
local units = {["@mouseover"]="mouse", ["@target"]="target", ["@player"]="player", ["@focus"]="focus", ["@cursor"]="ground"}
-- The unit the first true condition names. "plain": the spell without a condition. nil: the key does nothing.
local function lands(body, world)
    local line = assert(body:match("\n/cast (.+)$"))
    if not line:find("^%[") then return "plain" end
    for condition in line:gmatch("%[(.-)%]") do
        local at, rest = condition:match("^(@%a+),?(.*)$")
        local unit, ok = assert(units[at], condition), true
        local state = unit=="player" and "help" or world[unit]
        for word in rest:gmatch("%a+") do
            if word=="nodead" then ok = ok and state~=nil and state~="dead" else ok = ok and (state==word or word=="help" and state=="dead") end
        end
        if ok then return unit end
    end
end
local friend, foe = {mouse="help",target="help"}, {mouse="harm",target="harm"}

local f,B = setup("Retail")
-- Cannot be cast on oneself (SpellMisc of 12.1.7: Intervene, Blessing of Sacrifice) or picks an ally on its own (Prescience).
local others = {[3411]=true,[6940]=true,[409311]=true,[474750]=true,[369459]=true} -- The last two: Symbiotic Relationship, Source of Magic.
-- One cast reaches the whole group whoever is the target, Battle Shout needs none: no macro, no macro slot.
local group = {[1126]="Mark of the Wild",[1459]="Arcane Intellect",[21562]="Power Word: Fortitude",[462854]="Skyfury",
    [364342]="Blessing of the Bronze",[6673]="Battle Shout"}
local n = {}
for class,list in pairs(B.classVariants) do for _,v in ipairs(list) do
    assert(not group[v.id],class.." "..tostring(group[v.id]).." needs no macro")
    if v.use=="replace" then
        assert(v.kind~="FH" or others[v.id],class.." "..v.id.." does nothing without a friendly target")
        assert(not others[v.id] or v.kind=="FH",v.id)
        n[v.kind]=(n[v.kind] or 0)+1
    end
end end
assert(n.BF==45 and n.H==7 and n.FH==5,("BF %s H %s FH %s"):format(tostring(n.BF),tostring(n.H),tostring(n.FH)))

local function body(class, spec, id, name)
    local g,C = setup("Retail")
    g.class,g.spec,g.spells = class,spec,{spell(id,name)}
    g.enable()
    for i,v in ipairs(C.ClassVariants()) do if v.id==id and v.use=="replace" then return C.ClassChoices()[i].body end end
    assert(not next(C.ClassChoices()))
end
for _,case in ipairs({{"PRIEST",256,17,"Shield"},{"DRUID",105,774,"Rejuvenation"},{"PALADIN",65,633,"Lay on Hands"},{"MAGE",62,475,"Remove Curse"},{"DRUID",105,8936,"Regrowth"}}) do
    local text = body(unpack(case))
    assert(lands(text,friend)=="mouse" and lands(text,{target="help"})=="target" and lands(text,{mouse="harm",target="help"})=="target",case[4])
    assert(lands(text,foe)=="player" and lands(text,{})=="player" and lands(text,{mouse="dead",target="dead"})=="player",case[4].." is lost")
end
local text = body("WARRIOR",71,3411,"Intervene")
assert(lands(text,friend)=="mouse" and lands(text,{target="help"})=="target" and not lands(text,foe))
text = body("DRUID",105,339,"Entangling Roots")
assert(lands(text,foe)=="mouse" and lands(text,{mouse="help",target="harm"})=="target" and not lands(text,friend))
assert(not body("DRUID",103,1126,"Mark of the Wild"))

-- A character with the macro of test.46: the plan alone changes nothing.
do
    local g,C = setup("Retail")
    g.class,g.spec,g.spells = "PRIEST",256,{spell(17,"Shield")}
    g.enable()
    for _,v in ipairs(C.ClassVariants()) do if v.id==17 then v.kind,v.was = "FH",nil end end
    for _,k in ipairs({"3","SHIFT-3"}) do C.Tartarus.Calibrate(k) end
    assert(C.Preview() and C.Confirm())
    local batch = C.ClassBatch()
    assert(#batch.list==1 and C.ConfirmClassBatch(batch) and #g.list==1)
    local slot, old = batch.list[1].slot, g.list[1].body
    assert(not old:find("@player",1,true))
    local h,D = setup("Retail",g)
    h.event("PLAYER_ENTERING_WORLD") h.event("UPDATE_MACROS")
    assert(D.VerifyClass(D.state.managed[slot],slot) and not D.state.protected[slot] and #D.Preview().changes==0 and #D.ClassBatch().list==0)
    assert(D.Confirm() and #h.list==1 and h.list[1].body==old and h.bar[slot].kind=="macro")
end
-- "Automatic" puts the new text on the same key. The old macro stays in the list, unchanged and on no key, and no third appears.
do
    local F = assert(loadfile("tests/test_class_live.lua"))("fixture")
    local p for _,x in ipairs(F.X.profiles) do if x.client=="Retail" and x.class=="DRUID" and x.spec==105 then p = x end end
    local g,C,K = F.start("Retail",p.class,80,nil,p.spec)
    for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do g.env[name].numButtonsShowable = 12 end
    g.spells = {}
    for _,s in ipairs(p.spells) do if s.level<=80 and s.source~="?" then g.spells[#g.spells+1] = F.X.spell(s.id,s.name) end end
    local rejuvenation for _,v in ipairs(C.classVariants.DRUID) do if v.id==774 then rejuvenation = v end end
    local function macro(name) for _,m in ipairs(g.list) do if m.name==name then return m.body end end end
    rejuvenation.kind,rejuvenation.was = "FH",nil
    assert(K.Automatic())
    local slot for s,a in pairs(g.bar) do if a.name=="NRFRejuv1" then slot = s end end
    local old,count = assert(slot and macro("NRFRejuv1")),#g.list
    rejuvenation.kind,rejuvenation.was = "BF","FH"
    for _=1,2 do
        assert(K.Automatic() and g.bar[slot].name=="NRFRejuv2" and #g.list==count+1)
        assert(macro("NRFRejuv1")==old and macro("NRFRejuv2"):find("[@player] Rejuvenation",1,true))
        for s,a in pairs(g.bar) do assert(a.name~="NRFRejuv1",s) end
    end
end
print("macro targets Retail OK")
