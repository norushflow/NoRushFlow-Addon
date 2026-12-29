-- Zentrale #29, 23.12.2026: a new Retail druid without a specialization. Automatic ran with WoW's own keys, then the
-- keypad keys were taken over. The links still named the old buttons: Entangling Roots found no key, and one unreadable
-- key stopped the form pages, so Shred never reached the cat page. Stored links of the real character looked like this.
local M=assert(loadfile("tests/test_class_keypad_keys.lua"))("fixture")
local X=M.L.X
local copy,show,spell=X.copy,X.show,X.spell
local client=X.clients[1]
local initial={WARRIOR=1446,PALADIN=1451,HUNTER=1448,ROGUE=1453,PRIEST=1452,SHAMAN=1444,MAGE=1449,WARLOCK=1454,MONK=1450,DRUID=1447}
for class,spec in pairs(client=="Retail" and initial or {}) do
    for _,p in ipairs(X.profiles) do if p.client==client and p.class==class then
        local row={} for k,v in pairs(p) do row[k]=v end
        row.spec,row.role=spec,"DAMAGER"
        X.profiles[#X.profiles+1]=row
        break
    end end
end
local function defaults()
    local t={E="EXTRAACTIONBUTTON1"}
    for i=1,12 do local k=({"1","2","3","4","5","6","7"})[i] if k then t[k]="ACTIONBUTTON"..i t["SHIFT-"..k]="MULTIACTIONBAR1BUTTON"..i end end
    return t
end
local function has(f,id) for slot,a in pairs(f.bar) do if a.kind=="spell" and a.id==id then return slot end end end
local function learn(f,level,...)
    f.level=level
    f.tell("PLAYER_LEVEL_UP",level)
    for _,s in ipairs({...}) do f.spells[#f.spells+1]=spell(s[1],s[2]) f.tell("LEARNED_SPELL_IN_SKILL_LINE",s[1]) end
    f.tell("SPELLS_CHANGED") f.wait()
end
local function druid(late,import)
    local f,B,K,look=M.model(client,defaults(),1,"DRUID",1,1447)
    local forms={}
    f.env.GetNumShapeshiftForms=function() return #forms end
    f.env.GetShapeshiftFormInfo=function(i) return 1,f.shape==i,true,forms[i] end
    f.spells={spell(5176,"Wrath")}
    assert(K.Automatic()) f.wait()
    learn(f,2,{8921,"Moonfire"}) learn(f,3,{8936,"Regrowth"})
    if import then
        assert(K.Keys.Preview() and K.Keys.Confirm()) f.wait()
    end
    local writes=select(3,look())
    learn(f,4,{339,"Entangling Roots"})
    local roots=has(f,339)
    assert(roots==8,"Entangling Roots "..tostring(roots).."\n"..show(copy(f.bar)))
    if not late then forms[1]=768 end
    learn(f,5,{768,"Cat Form"},{5221,"Shred"})
    if late then
        assert(not has(f,5221))
        forms[1]=768 f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    end
    assert(has(f,5221)==73,"Shred "..tostring(has(f,5221)).."\n"..show(copy(f.bar)))
    assert(select(3,look())==writes and next(B.state.protected)==nil,"a key was written or a slot locked")
    -- Nothing left to do, and one more Automatic keeps everything.
    local n,before=f.writes,show(copy(f.bar))
    f.tell("SPELLS_CHANGED") f.tell("UPDATE_SHAPESHIFT_FORMS") f.wait()
    assert(f.writes==n and show(copy(f.bar))==before)
    local ok=K.Automatic()
    assert(ok,table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n"))
    return f,B,K
end
local failed=0
local function check(name,fn) local ok,err=xpcall(fn,debug.traceback) if not ok then failed=failed+1 print("FEHLT "..name..": "..err) end end
for _,late in ipairs(client=="Retail" and {false,true} or {}) do for _,import in ipairs({false,true}) do
    check((late and "late forms " or "")..(import and "after key import" or "own keys"),function() druid(late,import) end)
end end
-- Every class: what grew before the import ends on the same places as with the keypad keys from the start, foreign
-- actions stay, and taking the keys back works as well.
for class,spec in pairs(initial) do if client=="Retail" or class~="MONK" then check(class,function()
    local f,B,K=M.model(client,defaults(),1,class,client=="Retail" and 10 or 20,client=="Retail" and spec or nil)
    f.bar[30]={kind="item",id=9} -- Bar 4 is the player's.
    assert(K.Automatic()) f.wait()
    local first=show(copy(f.bar))
    assert(K.Keys.Preview() and K.Keys.Confirm()) f.wait()
    assert(next(B.state.protected)==nil,"locked")
    for slot,own in pairs(B.state.managed) do if own.kind~="empty" and not own.key:find("^click") then
        assert(f.bar[slot],"receipt without action "..slot)
        local link=B.state.tartarus.links[own.key]
        assert(own.formPage or link and link.slot==slot,own.key.." lies on the wrong slot "..slot)
    end end
    assert(f.bar[30].id==9)
    local seen={}
    for slot,a in pairs(f.bar) do if slot<51 or slot>60 and slot<73 or slot>108 then
        local id=a.kind..tostring(a.name or a.id)
        assert(not seen[id],class.." "..id.." twice\n"..first.."\n--\n"..show(copy(f.bar))) seen[id]=true
    end end
    -- Forever: the click sorts by the key matrix, now that all keys are there (zentrale #52). From then on nothing moves.
    if client=="Forever" then assert(K.Automatic()) end
    local once=show(copy(f.bar))
    assert(K.Automatic()) assert(show(copy(f.bar))==once,"Automatic differs\n"..once.."\n--\n"..show(copy(f.bar)))
    assert(K.Keys.Undo()) f.wait()
    if client=="Forever" then assert(K.Automatic()) end
    -- Pyroblast is a step of G, which exists only since the first click: it needs no slot of its own any more.
    if client=="Forever" and class=="MAGE" then first=first:gsub("\n58=spell:11366","") end
    assert(show(copy(f.bar))==first,"after undo\n"..first.."\n--\n"..show(copy(f.bar)))
end) end end
assert(failed==0,failed.." failed")
print("test_class_growth_keys: ok")
