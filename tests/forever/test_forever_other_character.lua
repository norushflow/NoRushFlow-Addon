-- Play test 90 (29.12.2026): a new druid of level 1 got the damage sequence of a higher druid of the same account on F, "Moonfire(Rank 2)"
-- and "Wrath(Rank 2)". It knew neither, so the key did nothing, and nothing ever changed that. The saved sequences belong to the account.
-- An untouched default another character left there becomes this character's own version, kept with the character. Computed, not seen in the game.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local names
local function start(class,spec,level,account)
    local f,B,K=L.start("Forever",class,level,nil,spec)
    f.env.print=function(t) f.said=(f.said or "")..tostring(t).."\n" end
    if account then f.N.db.rotationStore=f.clone(account) end
    f.items[7]=1
    f.env.EditMacro=function(i,_,_,body) f.list[i-f.base].body=body return i end
    local info=f.env.C_Spell.GetSpellInfo
    f.env.C_Spell.GetSpellInfo=function(id) return info(id) or names[id] and {name=names[id],spellID=id} or nil end
    return f,B,K
end
local function known(p,level) local list={} for _,s in ipairs(p.spells) do if s.source~="?" and s.source~="T" and s.level<=level then list[#list+1]=s end end return list end
local function teach(f,p,level) f.level=level f.spells={} for _,s in ipairs(known(p,level)) do f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
-- WoW names every spell, learned or not. The fixture names only the learned ones.
names={} for _,p in ipairs(X.profiles) do if p.client=="Forever" then for _,s in ipairs(p.spells) do names[s.id]=s.name end end end
local function macro(f,slot) local a=f.bar[slot] if a and a.kind=="macro" then for _,m in ipairs(f.list) do if m.name==a.name then return m.body,m.name end end end return nil,nil end
local function row(f,slot) local _,name=macro(f,slot) for _,r in ipairs(f.N.ReadDPSSequences() or {}) do if r.key==name then return r end end end
local function text(r) local t={} for _,s in ipairs(r and r.steps or {}) do t[#t+1]=(s.rankCastName or s.name)..(s.oncePerTarget and " once" or "") end return table.concat(t,", ") end
local function neutral(body) return body and (body:gsub("NRFRot%d+","NRFRotN")) end
local function dead(f,r) -- a step this character has not learned
    for _,s in ipairs(r and r.steps or {}) do
        local ok for _,v in ipairs(f.spells) do if s.rankID and v.spellID==s.rankID or not s.rankID and v.name==s.name then ok=true end end
        if not ok then return s.rankCastName or s.name end
    end
end
-- The frame that listens for the rotation is not part of the fixture, its answer to the event is.
local function learned(f) f.tell("SPELLS_CHANGED") f.N.RefreshRotationPresets() f.wait() f.wait() f.wait() end
local function same(a,b) return X.show(X.copy(a))==X.show(X.copy(b)) end
local function plain(v) if type(v)~="table" then return tostring(v) end local t={} for k,x in pairs(v) do t[#t+1]=tostring(k).."="..plain(x) end table.sort(t) return "{"..table.concat(t,",").."}" end

-- Every class and main tree: a level 60 character fills its bars, then a new one of the same account. It gets what it would get
-- on an account of its own, and it goes on learning like that one. With the receipt of the default and without it: rows made at the login
-- have none.
local seen=0
for _,p in ipairs(X.profiles) do if p.client=="Forever" then for _,bare in ipairs({false,true}) do
    local who=p.class.." "..tostring(p.spec)..(bare and " without receipt" or "")
    local main,_,MK=start(p.class,p.spec,60) teach(main,p,60) assert(MK.Automatic(),who)
    local account=main.clone(main.N.db.rotationStore)
    if bare then for _,list in pairs(account[p.class].specs) do for _,r in ipairs(list) do if not r.formRoute then r.presetSig=nil end end end end
    local before=plain(account)
    local f,_,K=start(p.class,p.spec,1,account) teach(f,p,1)
    local own,_,OK=start(p.class,p.spec,1) teach(own,p,1)
    local a,b=K.Automatic(),OK.Automatic()
    assert(a==b,who.." result "..tostring(a).." "..tostring(b))
    if b then
        for _,level in ipairs({1,2,4,6,8,10,12,14,20}) do
            if level>1 then for _,g in ipairs({f,own}) do teach(g,p,level) learned(g) end end
            for _,slot in ipairs({49,50}) do
                local r=row(f,slot)
                local gone=dead(f,r) assert(not gone,who.." level "..level.." slot "..slot.." casts "..tostring(gone))
                assert(neutral(macro(f,slot))==neutral(macro(own,slot)) and text(r)==text(row(own,slot)),
                    who.." level "..level.." slot "..slot..": "..text(r).." | "..tostring((macro(f,slot))).."\nwants "..text(row(own,slot)).." | "..tostring((macro(own,slot))))
            end
        end
        seen=seen+1
    end
    -- What the account had stays as it is, for the character it belongs to.
    local now=f.N.db.rotationStore[p.class].specs
    for spec,list in pairs(account[p.class].specs) do for i,r in ipairs(list) do assert(plain(now[spec][i])==plain(r),who..": the row of the account changed") end end
    assert(plain(account)==before)
end end end
assert(seen>=20,seen)

-- The rows of the play test, without a receipt, and the forms.
local D for _,p in ipairs(X.profiles) do if p.client=="Forever" and p.class=="DRUID" and p.spec==1 then D=p end end
local function step(name,rank,id,once,mouse) return {name=name,icon=1,rankID=id,rankCastName=id and name.."(Rank "..rank..")" or nil,oncePerTarget=once,mouseover=mouse} end
local function rows(label)
    return {DRUID={serial=6,specs={[1]={
        {key="NRFRot3",templateKind="damage",label=label,resetMode="combat",macroFormat=2,steps={step("Moonfire",2,8924,true),step("Wrath",2,5177)},
            body="#showtooltip\n/nq\n/castsequence reset=target Moonfire(Rank 2), null\n/click NRFSequenceNRFRot3"},
        {key="NRFRot4",templateKind="heal",label=label.." – Healing",resetMode="combat",macroFormat=2,steps={step("Rejuvenation",2,1058,nil,true),step("Healing Touch",2,5186,nil,true)},
            body="/nq\n/click NRFSequenceNRFRot4"},
    }}}}
end
local function druid(level,account) local f,B,K=start("DRUID",1,level,account) teach(f,D,level) return f,B,K end
local own,_,OK=druid(1) assert(OK.Automatic())
local label,want=row(own,49).label,neutral(macro(own,49))
assert(text(row(own,49))=="Wrath" and want:find("/click NRFSequence",1,true),"level 1 alone: "..text(row(own,49)))
local function plays(f,what) local gone=dead(f,row(f,49)) assert(macro(f,49) and not gone,what..": "..tostring(gone).." in "..tostring((macro(f,49)))) end

-- 1. The way of the play test: new, cleared, macros deleted, "Automatic" again.
do
    local f,B,K=druid(1,rows(label)) assert(K.Automatic()) plays(f,"new") assert(text(row(f,49))=="Wrath")
    f.list={} f.bar={} learned(f) assert(K.Automatic()) plays(f,"macros deleted") assert(text(row(f,49))=="Wrath")
    -- 2. It learns: Moonfire at 4, rank 2 of Wrath at 6, the bear at 10, there and back.
    local last
    for _,level in ipairs({2,4,6,8,10,12}) do
        teach(f,D,level) learned(f) plays(f,"level "..level)
        if level==4 then assert(text(row(f,49))=="Moonfire once, Wrath",text(row(f,49))) end
        if level==6 then assert(text(row(f,49)):find("Wrath(Rank 2)",1,true),text(row(f,49))) end
    end
    -- F keeps the sequence it follows. After "Clear" the click takes the bear for F and the spells for G, as for a druid of its own account.
    assert(B.Clear.Take(B.Clear.Look(false)) and K.Automatic()) plays(f,"level 12")
    local bear=row(f,49) assert(bear.templateKind=="bear" and macro(f,49):find("Maul",1,true) and macro(f,49):find("[noform] Bear Form",1,true),tostring((macro(f,49))))
    local before,caster=macro(f,49),macro(f,50)
    for _,form in ipairs({1,0,1,0}) do f.form(form) f.tell("UPDATE_SHAPESHIFT_FORM") f.tell("UPDATE_BONUS_ACTIONBAR") f.wait() f.wait()
        assert(macro(f,49)==before and macro(f,50)==caster,"form "..form.." changes the macros") end
end
-- 3. The dead macro lies on F already, put there by the version before. It is put right by itself after the login, or by the click that
-- fills cleared bars.
for _,way in ipairs({"login","click"}) do
    local f,B,K=druid(1,rows(label))
    local fix=f.N.OwnRotation f.N.OwnRotation=nil assert(K.Automatic()) f.N.OwnRotation=fix
    assert(macro(f,49):find("Moonfire(Rank 2)",1,true) and dead(f,row(f,49)),"the state of the play test")
    if way=="login" then learned(f) else assert(B.Clear.Take(B.Clear.Look(false)) and not f.bar[49] and K.Automatic()) end
    plays(f,way) assert(neutral(macro(f,49))==want,way..": "..macro(f,49)) local n=0 for _,m in ipairs(f.list) do if m.name:find("^NRFRot") then n=n+1 end end assert(n==1,way..": "..n.." sequences")
end
-- 4. Edited sequences are the player's: another order, one more spell, or marked as edited. Nothing about them changes.
for _,edit in ipairs({function(r) r.steps[1],r.steps[2]=r.steps[2],r.steps[1] end,function(r) r.steps[3]=step("Starfire",1,2912) end,
    function(r) r.presetCustom=true end,function(r) r.resetMode="target" end,function(r) r.label="Mine" end}) do
    local account=rows(label) edit(account.DRUID.specs[1][1]) local r=account.DRUID.specs[1][1]
    local f=druid(1,account) local d=f.N.RotationDrafts()
    local mine=f.N.db.rotationStore.DRUID.specs[1][1]
    assert(f.N.OwnRotation(mine,"damage",d.damage,false)==nil and f.N.OwnRotation(mine,"damage",d.damage,true)==nil and plain(mine)==plain(r),"edited")
end
-- 5. A macro that works here stays as it is, also with a lower rank than the character knows, and with an empty spellbook nothing is judged.
do
    local f,B,K=druid(12,rows(label)) local d=f.N.RotationDrafts(true) local r=f.N.db.rotationStore.DRUID.specs[1][1]
    assert(not dead(f,r) and f.N.OwnRotation(r,"damage",d.damage,true)==nil)
    f.spells={} assert(f.N.OwnRotation(r,"damage",d.damage,true)==nil and f.N.OwnRotation(r,"damage",d.damage,false)==nil)
end
-- 6. The druid that was there first: its macros are the same before and after the new one.
do
    local main,_,K=druid(12) assert(K.Automatic()) learned(main)
    local f1,g1=macro(main,49),macro(main,50) assert(f1:find("Maul",1,true))
    local f,_,K2=druid(1,main.clone(main.N.db.rotationStore)) assert(K2.Automatic()) plays(f,"beside a druid with a bear")
    main.N.db.rotationStore=main.clone(f.N.db.rotationStore)
    learned(main) assert(macro(main,49)==f1 and macro(main,50)==g1) assert(K.Automatic()) assert(macro(main,49)==f1 and macro(main,50)==g1,"the druid with the bear changed")
end
print("other character ok")
