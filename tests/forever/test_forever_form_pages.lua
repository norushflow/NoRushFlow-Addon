-- Zentrale #80, played with test.54: a druid of level 10 without a talent tree. The saved data of the real client shows that Maul, Growl
-- and Demoralizing Roar were planned for 97, 101 and 102 and refused. The earlier model accepted every slot at once. Here it refuses in
-- the two ways that leave the same traces. test.54 leaves the bear page empty in both.
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local want={[97]=6807,[101]=6795,[102]=99}
local bear={[6807]=true,[6795]=true,[99]=true}
local base for _,p in ipairs(X.profiles) do if p.client=="Forever" and p.class=="DRUID" and p.spec==1 then base=p end end
local none={} for k,v in pairs(base) do none[k]=v end
none.spec,none.role="none","NONE" X.profiles[#X.profiles+1]=none
local function page(f) local t={} for slot in pairs(want) do local a=f.bar[slot] t[slot]=a and a.id end return t end
local function full(f) local now=page(f) for slot,id in pairs(want) do if now[slot]~=id then return false end end return true end
local function begin(break_)
    local f,B,K=F.start("Forever","DRUID",10,nil,"none")
    local env=f.env
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do env[b].numButtonsShowable=12 end
    f.spells={}
    for _,s in ipairs(base.spells) do if s.source~="?" and s.source~="T" and s.level<=10 then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    env.GetNumShapeshiftForms=function() return 1 end
    env.GetShapeshiftFormInfo=function(i) if i==1 then return 1,f.shape==1,true,5487 end end
    local pick,put=env.C_Spell.PickupSpell,env.PlaceAction
    env.C_SpellBook=env.C_SpellBook or {}
    env.C_SpellBook.FindSpellBookSlotForSpell=function(id) return id,0 end
    env.C_SpellBook.PickupSpellBookItem=function(id) if break_.book~=false then pick(id) end end
    if break_.pickup then env.C_Spell.PickupSpell=function(id) if not bear[id] then pick(id) end end end
    if break_.page then env.PlaceAction=function(slot) if slot<97 or slot>108 or f.shape==1 then put(slot) end end end
    if break_.has~=nil or break_.unread then -- The client says "no action", but HasAction does not agree.
        local api=env.C_ActionBar local has=api.HasAction or env.HasAction
        api.HasAction=function(slot)
            local answer=break_.has and break_.has[slot]
            if answer~=nil and not f.bar[slot] then if answer=="none" then return nil end return answer end
            return has(slot)
        end
        env.HasAction=api.HasAction
        local text=api.GetActionText or env.GetActionText
        api.GetActionText=function(slot) return f.bar[slot] and f.bar[slot].kind=="macro" and text(slot) or nil end -- No error on an empty slot, like the client.
    end
    local made=B.FormPages
    function f.go(form) f.form(form) for _,e in ipairs({"UPDATE_SHAPESHIFT_FORM","UPDATE_BONUS_ACTIONBAR"}) do f.tell(e) end f.wait() if made then made.Look() end f.wait() end
    assert(f.N.RotationStore.Spec()=="none")
    return f,B,K
end
local function noted(f,field) local n=0 for _,e in ipairs(f.N.char.formPageLog or {}) do if e[field] then n=n+1 end end return n end

-- Nothing refused: as before, without a second attempt.
local f,B,K=begin({}) K.Automatic() f.wait()
assert(full(f) and noted(f,"done")==0 and noted(f,"click")==1)

-- The spell does not come to the cursor by its number: its place in the spellbook gives it.
f,B,K=begin({pickup=true}) K.Automatic() f.wait()
assert(full(f),"bear page empty: the spell was not picked up")
assert(noted(f,"book")==3 and noted(f,"done")==3)
for slot in pairs(want) do assert(B.state.managed[slot] and B.state.keypad.undo[slot]) end
K.Automatic() f.wait() assert(full(f),"second click")

-- The slot refuses outside the form. The spells follow in the form, never in combat, and only into empty slots.
f,B,K=begin({page=true}) K.Automatic() f.wait()
assert(not full(f))
f.combat=true f.go(1) assert(not next(page(f)),"never in combat")
f.combat=false f.bar[102]={kind="item",id=7} f.tell("PLAYER_REGEN_ENABLED") f.go(1)
assert(page(f)[97]==6807 and page(f)[101]==6795 and f.bar[102].kind=="item","in the form")
assert(B.state.managed[97] and B.state.keypad.undo[97].before.kind=="empty" and not f.cursor)
f.go(0) K.Automatic() f.wait() assert(page(f)[97]==6807 and page(f)[101]==6795,"back and a second click")

-- Neither way works: nothing is claimed, the note names every attempt and what the form shows.
f,B,K=begin({pickup=true,book=false}) local ok=K.Automatic() f.wait() f.go(1)
assert(not ok and not next(page(f)) and not B.state.managed[97])
assert(noted(f,"id")>=3 and noted(f,"book")>=3 and noted(f,"done")==0 and noted(f,"seen")==1)
for _=1,30 do f.go(0) K.Automatic() f.go(1) end
assert(#f.N.char.formPageLog<=40)

-- 28.12.2026, played with test.58: the log named the three spells and twelve empty slots, no attempt at all, and the click still said
-- it had worked. One slot of the page without a clear answer took the whole page out of the plan.
for name,has in pairs({all={},one={[97]=true},other={[108]=true},silent={[97]="none",[104]="none"}}) do
    if name=="all" then for slot=97,108 do has[slot]=true end end
    f,B,K=begin({has=has}) ok=K.Automatic() f.wait()
    assert(ok and full(f),"bear page empty: "..name)
    for slot in pairs(want) do assert(B.state.managed[slot] and B.state.keypad.undo[slot],name) end
    local log=f.N.char.formPageLog[#f.N.char.formPageLog]
    assert(log.click and log.plan:find("9 1 6807 planned 97",1,true) and log.plan:find("9 7 6795 planned 101",1,true),tostring(log.plan))
    f.go(1) f.go(0) assert(full(f),name) K.Automatic() f.wait() assert(full(f),name..", second click")
    K.Undo() assert(not next(page(f)),name..", undo")
end

-- A picture on the slot: something of the player that the client does not name. It stays, is named, and the other keys are filled.
f,B,K=begin({has={[97]=true}})
f.env.C_ActionBar.GetActionTexture=function(slot) return slot==97 and not f.bar[97] and 136 or nil end
K.Automatic() f.wait() local now=page(f)
assert(not now[97] and now[101]==6795 and now[102]==99,"one unreadable key holds up the page")
local log=f.N.char.formPageLog[#f.N.char.formPageLog] assert(log.plan:find("9 1 6807 unread 97",1,true) and log.slots:find("has true",1,true),log.plan)
local told for _,row in ipairs(K.report.rows) do told=told or row:find("Bear · 1",1,true) end assert(told,"the result has to name the key")

-- Something real came off a slot that looked blank: it goes back, nothing is claimed.
f,B,K=begin({has={[97]=true}})
local put=f.env.PlaceAction local hidden={kind="item",id=7}
f.env.PlaceAction=function(slot) if slot==97 and hidden then local held=f.cursor put(slot) f.cursor=hidden hidden=nil elseif slot==97 then f.bar[97]=f.cursor f.cursor=nil else put(slot) end end
K.Automatic() f.wait() assert(f.bar[97] and f.bar[97].kind=="item" and not B.state.managed[97] and not f.cursor,"foreign action lost")
assert(f.bar[101] and f.bar[102])

-- A key of the Shift row that cannot be read says nothing about the bear page either.
f,B,K=begin({has={[65]=true,[66]=true}}) K.Automatic() f.wait() assert(full(f),"bear page empty: Shift row")

-- 28.12.2026: a rebuild without a click notes its own plan, not the one of the click before.
f,B,K=begin({}) K.Automatic() f.wait()
local before=#f.N.char.formPageLog
f.bar[97]=nil B.state.managed[97]=nil f.tell("SPELLS_CHANGED") f.wait()
local entry=f.N.char.formPageLog[#f.N.char.formPageLog]
assert(full(f) and #f.N.char.formPageLog>before and entry.click:find("^Follow"),"rebuild without a note")
assert(entry.plan:find("9 1 6807 planned 97",1,true) and entry.plan:find("9 7 6795 occupied 101",1,true),entry.plan)

-- 28.12.2026: the buff key 9 also in Bear Form. The client refuses the spell there, so the key has a macro that leaves the form first.
local function text(f,slot) local a=f.bar[slot] for _,m in ipairs(f.list) do if a and a.kind=="macro" and m.name==a.name then return m.body,m.name end end end
f,B,K=begin({}) K.Automatic() f.wait()
local normal,first=text(f,11) local body,second=text(f,107)
assert(body=="#showtooltip\n/cancelform\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Mark of the Wild","key 9 of the bear page: "..tostring(body))
assert(normal and not normal:find("cancelform") and first~=second,"the normal key stays as it is")
local count=#f.list f.go(1) f.go(0) K.Automatic() f.wait() assert(#f.list==count and text(f,107)==body,"a second macro")
f.bar[107]=nil f.tell("SPELLS_CHANGED") f.wait() assert(not f.bar[107],"taken away by hand: only the next click fills it")
K.Automatic() f.wait() assert(text(f,107)==body)
K.Undo() assert(not f.bar[107],"undo")
-- It comes by itself on a character that already uses the grid, but never onto something of the player.
f,B,K=begin({}) K.Automatic() f.wait() f.bar[107]=nil B.state.keypad.supply["form:9:buff"]=nil f.tell("SPELLS_CHANGED") f.wait() assert(text(f,107)==body,"follows")
assert(B.state.keypad.matrix==B.gridVersion and not K.Outdated(),"a filled empty slot is no reason to ask at login")
f.bar[107]={kind="item",id=7} B.state.keypad.supply["form:9:buff"]=nil f.tell("SPELLS_CHANGED") f.wait() assert(f.bar[107].kind=="item","foreign action replaced")
-- The click treats the slot like the rest of the page: replaced, named, and back with undo. A second click writes nothing.
f,B,K=begin({}) f.bar[107]={kind="spell",id=5176} K.Automatic() f.wait()
assert(text(f,107)==body,"a foreign action holds the key back after the click")
local writes,put=0,f.env.PlaceAction f.env.PlaceAction=function(slot) if slot>=97 and slot<=108 then writes=writes+1 end return put(slot) end
K.Automatic() f.wait() assert(writes==0 and text(f,107)==body,"the second click writes "..writes)
K.Undo() assert(f.bar[107] and f.bar[107].id==5176,"undo loses the action of the player")
-- Locked by the player: stays.
f,B,K=begin({}) f.bar[107]={kind="item",id=7} B.state.protected[107]=true K.Automatic() f.wait() assert(f.bar[107].kind=="item","locked slot")
-- Cat Form, once its page is known: the same key and the same macro.
f,B,K=begin({}) f.env.GetNumShapeshiftForms=function() return 2 end
f.env.GetShapeshiftFormInfo=function(i) if i==1 or i==2 then return 1,f.shape==i,true,i==1 and 5487 or 768 end end
B.state.tartarus=B.state.tartarus or {} K.Automatic() f.wait() assert(not f.bar[83],"unknown page")
B.state.tartarus.formPages={[7]=7,[9]=9} K.Automatic() f.wait()
assert(text(f,83)==body and text(f,107)==body and select(2,text(f,83))==select(2,text(f,107)),"key 9 of the cat page")
-- No macro slot left: the key stays empty and nothing else is lost.
f,B,K=begin({})
local max=f.env.Constants.MacroConsts.MAX_CHARACTER_MACROS
for i=1,max-count+1 do table.insert(f.list,{name="Own"..i,icon=1,body="/wave"..i}) end
K.Automatic() f.wait()
assert(#f.list==max and full(f) and f.bar[11] and not f.bar[107],"its macro takes the room of another one: "..#f.list)
print("forever form pages in the refusing client ok")
