-- Keypad test of 22.12.2026 with build 7ea227a (zentrale #10). The earlier model kept every button visible, accepted
-- every event name, closed the macro window without leftovers and never had receipts for empty form slots.
-- This one behaves like the client: Blizzard hides empty buttons, the quiet mode fades the bars to zero outside
-- combat, unknown events are refused, a hidden macro window keeps textChanged when no macro is selected.
local X=assert(loadfile("tests/test_class_keypad.lua"))("fixture")
local copy,count,show,spell=X.copy,X.count,X.show,X.spell
-- Events of the mainline based Forever client and of Retail (Blizzard API documentation).
local known={}
for name in ([[PLAYER_LEVEL_UP SPELLS_CHANGED LEARNED_SPELL_IN_SKILL_LINE PLAYER_TALENT_UPDATE TRAINER_SHOW TRAINER_UPDATE
    TRAINER_CLOSED PLAYER_SPECIALIZATION_CHANGED ACTIVE_TALENT_GROUP_CHANGED TRAIT_CONFIG_UPDATED CHARACTER_POINTS_CHANGED
    PLAYER_ROLES_ASSIGNED ROLE_CHANGED_INFORM PLAYER_ENTERING_WORLD PLAYER_LEAVING_WORLD PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED
    UPDATE_SHAPESHIFT_FORM UPDATE_SHAPESHIFT_FORMS UPDATE_BONUS_ACTIONBAR CURSOR_CHANGED ACTIONBAR_PAGE_CHANGED UPDATE_VEHICLE_ACTIONBAR
    UPDATE_OVERRIDE_ACTIONBAR PET_BATTLE_CLOSE BAG_UPDATE_DELAYED EDIT_MODE_LAYOUTS_UPDATED]]):gmatch("%S+") do known[name]=true end

local bars={
    {"MainActionBar","ActionButton","ACTIONBUTTON",0,2,100},
    {"MultiBarBottomLeft","MultiBarBottomLeftButton","MULTIACTIONBAR1BUTTON",60,1,150},
    {"MultiBarBottomRight","MultiBarBottomRightButton","MULTIACTIONBAR2BUTTON",48,3,200},
    {"MultiBarRight","MultiBarRightButton","MULTIACTIONBAR3BUTTON",24,nil,250},
}
local function profile(client,class,spec)
    for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and (not spec or p.spec==spec) then return p end end
end

local function start(client,class,level,saved,spec)
    local f,B=X.druid(client,profile(client,class,spec),level,saved,true)
    X.live(f)
    local env,T=f.env,f.T
    if saved then f.env.NRFExtraItems=nil end
    f.items=saved and f.clone(saved.items) or {}
    env.UIParent.GetWidth,env.UIParent.GetHeight=function() return 1920 end,function() return 1080 end
    env.UIParent.GetEffectiveScale=function() return 1 end
    env.EditModeManagerFrame={IsEditModeActive=function() return false end,IsShown=function() return false end}
    local index={}
    for _,def in ipairs(bars) do
        local barName,prefix,command,offset,row,y=unpack(def)
        local bar={actionButtons={},numButtonsShowable=12}
        function bar:GetName() return barName end
        function bar:IsForbidden() return false end
        function bar:IsShown() return f.hiddenBar~=barName end
        env[barName]=bar
        for i=1,12 do
            local name,cmd=prefix..i,command..i
            local b={index=i,bar=bar,bindingAction=cmd,action=offset+i}
            function b:IsForbidden() return false end
            function b:IsVisible() return bar:IsShown() and (f.grid or f.bar[self.action]~=nil) or false end
            function b:GetEffectiveAlpha() return f.quiet and not f.combat and 0 or 1 end
            function b:GetEffectiveScale() return 1 end
            function b:GetRect() return 300+i*50,y,44,44 end
            function b:GetID() return i end
            function b:GetName() return name end
            function b:GetAttribute() end
            function b:CalculateAction() return self.action end
            function b:IsMouseClickEnabled() return true end
            env[name],bar.actionButtons[i]=b,b
            f.keys[cmd]=nil
            local key=row and T.rows[row][i]
            if key then f.buttons[key],f.commands[key],f.keys[cmd]=b,cmd,key end
            index[#index+1]=cmd
        end
    end
    env.C_KeyBindings={GetBindingIndex=function(cmd) for i,v in ipairs(index) do if v==cmd then return i end end end}
    env.GetBinding=function(i) return index[i],"TEST",f.keys[index[i]] end
    local cat=7
    function f.form(form)
        f.shape=form
        local page=({[0]=1,9,cat})[form]
        for i=1,12 do env["ActionButton"..i].action=(page-1)*12+i end
    end
    env.GetShapeshiftFormInfo=function(i) return 1,f.shape==i,true,i==1 and 5487 or 768 end
    env.C_ActionBar.HasBonusActionBar=function() return (f.shape or 0)~=0 end
    env.C_ActionBar.GetBonusBarOffset=function() return ({[0]=0,3,1})[f.shape or 0] end
    f.form(0)
    local pick=env.C_Item.PickupItem
    env.C_Item.PickupItem=function(id) assert((f.items[id] or 0)>0,"item is not in the bags") pick(id) end
    env.C_Item.GetItemCount=function(id) return f.items[id] or 0 end
    env.C_Item.GetItemNameByID=function(id) return "Item "..id end
    f.grid=true
    f.level=level
    env.UnitLevel=function() return f.level end
    local K=B.Keypad
    -- Only what the client knows reaches the addon.
    local heard={}
    for event in pairs(K.events.events or {}) do if known[event] then heard[event]=true end end
    for event in pairs(K.events.registered or {}) do if known[event] then heard[event]=true end end
    function f.tell(event,...)
        assert(known[event],event)
        if heard[event] then K.OnEvent(event,...) end
        f.event(event,...)
    end
    function f.wait() for _=1,4 do f.flush() end end
    function f.learn(id,name,rank) f.spells[#f.spells+1]=spell(id,name,rank) end
    -- The window is closed, nothing happens for a while: empty buttons are hidden, the rest is transparent.
    function f.rest() f.grid,f.quiet=false,client=="Forever" end
    function f.menu() f.grid,f.quiet=true,false end
    return f,B,K
end
if ...=="fixture" then return {start=start,X=X} end
local function has(f,id) for slot,a in pairs(f.bar) do if a.kind~="macro" and a.id==id then return slot end end end
local function macro(f,text)
    for slot,a in pairs(f.bar) do if a.kind=="macro" then
        for _,m in ipairs(f.list) do if m.name==a.name and m.body:find(text,1,true) then return slot end end
    end end
end
local function run(K) local ok,report=K.Automatic() assert(ok,table.concat(K.report and K.report.rows or {tostring(K.reason)},"\n")) return report end

-- 2 / 10: a spell bought at the trainer (Forever) or learned with the level (Retail) shows up by itself.
local function grow(client)
    if client=="Forever" then
        local f,B,K=start(client,"MAGE",1)
        f.spells={spell(133,"Fireball",1),spell(168,"Frost Armor",1)}
        run(K)
        assert(has(f,168),show(copy(f.bar)))
        f.rest()
        -- Arcane Intellect, a buff on a click slot. The trainer window reports it in any order.
        f.level=2
        f.tell("PLAYER_LEVEL_UP",2) f.wait()
        f.tell("TRAINER_SHOW")
        f.learn(1459,"Arcane Intellect",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",1459) f.tell("SPELLS_CHANGED") f.wait()
        assert(macro(f,"Arcane Intellect") or has(f,1459),"bought buff is missing\n"..show(copy(f.bar)))
        -- Frostbolt, a normal key.
        f.level=4
        f.learn(116,"Frostbolt",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",116) f.wait()
        assert(has(f,116),"bought spell is missing\n"..show(copy(f.bar)))
        -- A higher rank of a buff that is no macro.
        f.learn(7300,"Frost Armor",2)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",7300) f.wait()
        assert(has(f,7300) and not has(f,168),"old rank stays\n"..show(copy(f.bar)))
        -- In combat nothing moves, directly afterwards it does.
        f.combat=true
        f.learn(118,"Polymorph",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",118) f.wait()
        assert(not has(f,118) and not macro(f,"Polymorph"))
        f.combat=false
        f.tell("PLAYER_REGEN_ENABLED") f.wait()
        assert((has(f,118) or macro(f,"Polymorph")),"nothing after combat\n"..show(copy(f.bar)))
        -- An open macro window only delays it until it is closed.
        f.env.MacroFrame:Show()
        f.learn(1953,"Blink",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",1953) f.wait()
        assert(not has(f,1953))
        f.env.MacroFrame:Hide()
        f.env.MacroFrame.scripts.OnHide(f.env.MacroFrame) -- the client calls it, the widget model does not
        f.wait()
        assert(has(f,1953),"nothing after the macro window")
    else
        local f,B,K=start(client,"DRUID",89,nil,102)
        local held
        for i=#f.spells,1,-1 do if f.spells[i].spellID==22812 then held=table.remove(f.spells,i) end end
        assert(held)
        run(K)
        f.rest()
        local before=copy(f.bar)
        f.combat=true
        f.level=90
        f.spells[#f.spells+1]=held
        f.tell("PLAYER_LEVEL_UP",90) f.tell("SPELLS_CHANGED") f.tell("LEARNED_SPELL_IN_SKILL_LINE",22812) f.wait()
        assert(not has(f,22812))
        f.combat=false
        f.tell("PLAYER_REGEN_ENABLED") f.wait()
        assert(has(f,22812),"level spell is missing\n"..show(copy(f.bar)))
        for slot,v in pairs(before) do assert(copy(f.bar)[slot]==v,slot) end
    end
end

-- 1: the bear page.
local function bear(client)
    if client~="Forever" then return end
    local function page(f) local n=0 for slot in pairs(f.bar) do if slot>=97 and slot<=108 then n=n+1 end end return n end
    -- Entered for the first time in combat, then the fight ends in caster form.
    local f,B,K=start(client,"DRUID",12)
    run(K)
    f.rest()
    f.combat=true
    f.form(1)
    f.tell("UPDATE_SHAPESHIFT_FORM") f.tell("UPDATE_BONUS_ACTIONBAR") f.wait()
    f.form(0)
    f.tell("UPDATE_SHAPESHIFT_FORM") f.wait()
    f.combat=false
    f.tell("PLAYER_REGEN_ENABLED") f.wait()
    assert(page(f)>0,"bear page is empty\n"..show(copy(f.bar)))
    -- Leaving the form after the fight is enough too.
    -- Receipts of an earlier run for slots that are really empty, then a relog and one Automatic.
    local ids=copy(f.bar)
    for slot in pairs(ids) do if slot>=97 and slot<=108 then f.bar[slot]=nil end end
    B.state.tartarus.formPages,B.state.keypad.forms=nil,nil
    B.state.keypad.supply["form:9:buff"]=nil -- The buff key has the rule of the grid: emptied by hand it waits for the next click.
    local g,C,A=start(client,"DRUID",12,f)
    g.tell("PLAYER_ENTERING_WORLD") g.wait()
    g.form(1) g.tell("UPDATE_SHAPESHIFT_FORM") g.wait()
    g.form(0) g.tell("UPDATE_SHAPESHIFT_FORM") g.wait()
    assert(page(g)==page({bar=ids}),"receipts for empty slots block the bear page\n"..show(copy(g.bar)))
    g.menu()
    run(A)
    assert(page(g)>0 and count(C.state.protected)==0)
    -- A spell the player takes off the bear page stays away.
    local slot
    for s in pairs(g.bar) do if s>=97 and s<=108 then slot=s end end
    g.bar[slot]=nil
    g.tell("ACTIONBAR_PAGE_CHANGED")
    g.event("ACTIONBAR_SLOT_CHANGED",slot)
    g.tell("SPELLS_CHANGED") g.wait()
    assert(not g.bar[slot] and C.state.protected[slot]=="changed")
    -- Cat stays unknown until it was entered.
    local h,D,H=start(client,"DRUID",20)
    run(H)
    for s in pairs(h.bar) do assert(s<73 or s>84,"cat page guessed") end
    h.form(2) h.tell("UPDATE_SHAPESHIFT_FORM") h.wait()
    h.form(0) h.tell("UPDATE_SHAPESHIFT_FORM") h.wait()
    local cat=0
    for s in pairs(h.bar) do if s>=73 and s<=84 then cat=cat+1 end end
    assert(cat>0,"cat page\n"..show(copy(h.bar)))
end

-- 3 / 4: every macro deleted, window closed without a selection, then Automatic in the same session.
local function again(client)
    local f,B,K=start(client,"DRUID",client=="Forever" and 24 or 90,nil,client=="Retail" and 104 or nil)
    run(K)
    local before=#f.list
    f.list={}
    for slot,a in pairs(f.bar) do if a.kind=="macro" then f.bar[slot]=nil end end
    f.event("UPDATE_MACROS")
    K.Cleared()
    f.env.MacroFrame.textChanged=1
    f.N.MacroTools.createDenied=true
    f.env.MacroFrame:Hide()
    run(K)
    assert(f.bar[49] and f.bar[49].name:match("^NRFRot"),"F is missing\n"..show(copy(f.bar)))
    assert(#f.list==before,#f.list.."/"..before)
    if client=="Forever" then
        -- The approved macros of what a level 24 druid knows and the layout places.
        assert(macro(f,"Regrowth") and macro(f,"Mark of the Wild")==11,show(copy(f.bar))) -- 9 of the key matrix, as the macro for one friend (zentrale #80).
        for _,m in ipairs(f.list) do assert(not m.body:find("Entangling",1,true)) end
        -- Before Regrowth the healing key holds Healing Touch, before Nature's Grasp Rejuvenation has its key.
        local g,_,A=start(client,"DRUID",8)
        run(A)
        for _,name in ipairs({"Healing Touch","Rejuvenation"}) do assert(macro(g,name),name.."\n"..show(copy(g.bar))) end
    end
end

-- Without twelve slots per bar there is no key matrix. Bar 4 and the click row are used as before then (zentrale #80).
local function short(f) for _,name in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[name].numButtonsShowable=10 end end

-- 5: the mage's conjuring spells. Bar 4 belongs to the player (Astra review B1): nothing is put there and nothing there is changed, not by
-- a new spell, not by the click. The click names them instead.
local function supplies(client)
    if client~="Forever" then return end
    local f,B,K=start(client,"MAGE",1) short(f)
    f.spells={spell(133,"Fireball",1),spell(168,"Frost Armor",1)}
    run(K)
    f.rest()
    f.level=4
    f.learn(5504,"Conjure Water",1) f.learn(587,"Conjure Food",1)
    f.tell("LEARNED_SPELL_IN_SKILL_LINE",5504) f.tell("SPELLS_CHANGED") f.wait()
    for slot=25,36 do assert(not f.bar[slot],"bar 4 "..slot) end
    -- What an older version put there stays as well, with its old rank.
    f.bar[26],f.bar[29],f.bar[30]={kind="spell",id=5504},{kind="item",id=5350},{kind="item",id=5349}
    B.state.keypad.supply=B.state.keypad.supply or {}
    B.state.keypad.supply.water={slot=26,key="Bar 4",kind="spell",id=5504}
    B.state.keypad.supply.drink={slot=29,key="Bar 4",kind="item",id=5350}
    f.items[5350],f.items[5349]=2,2
    f.learn(5505,"Conjure Water",2)
    f.tell("LEARNED_SPELL_IN_SKILL_LINE",5505) f.tell("PLAYER_ENTERING_WORLD") f.tell("BAG_UPDATE_DELAYED") f.wait()
    f.menu() run(K)
    assert(f.bar[26].id==5504 and f.bar[29].id==5350 and f.bar[30].id==5349 and not f.bar[25],show(copy(f.bar)))
    assert(table.concat(K.report.rows,"\n"):find("Conjure Food  ·  Key belongs to another bar",1,true),table.concat(K.report.rows,"\n"))
end

-- 6: a sequence never holds a spell that is not learned.
local function unlearned(client)
    if client~="Forever" then return end
    local f,B,K=start(client,"MAGE",4)
    f.spells={spell(133,"Fireball",1),spell(168,"Frost Armor",1)}
    f.env.C_Spell.GetSpellLevelLearned=function(id) return id==2136 and 6 or 1 end
    local info=f.env.C_Spell.GetSpellInfo
    f.env.C_Spell.GetSpellInfo=function(id) if id==2136 then return {name="Fire Blast",spellID=2136} end return info(id) end
    run(K)
    for _,m in ipairs(f.list) do assert(not m.body:find("Fire Blast",1,true),m.body) end
    for _,record in ipairs(f.N.ReadDPSSequences()) do
        for _,step in ipairs(record.steps) do assert(step.name~="Fire Blast","unlearned step") end
    end
    local function later()
        for _,s in ipairs(f.N.UpcomingRotationSpells(f.N.GetRotationSpells(true),"damage")) do if s.name=="Fire Blast" then return s end end
    end
    assert(later() and later().level==6 and not later().trainer)
    f.level=6
    assert(later() and later().trainer,"level reached, not bought: disappears from the list")
    f.learn(2136,"Fire Blast",1)
    assert(not later())
end

-- 7: a click slot that was changed and is empty again.
local function mark(client)
    if client~="Forever" then return end
    local f,B,K=start(client,"MAGE",1) short(f)
    f.spells={spell(133,"Fireball",1),spell(168,"Frost Armor",1)}
    run(K)
    B.state.protected[51]="changed"
    B.state.protected[52]=true
    B.Open()
    local clicks=B.window.tartarus.clicks
    assert(clicks.click3.label=="3X" and clicks.click6.label=="6+",clicks.click3.label..clicks.click6.label)
    clicks.click3.scripts.OnEnter(clicks.click3)
    assert(B.window.info.label:find("Changed by hand",1,true),B.window.info.label)
    run(K)
    assert(not B.state.protected[51] and B.state.protected[52]==true and clicks.click3.label=="3+",clicks.click3.label)
end

-- 8: an own, working F is shown as filled, not as locked.
local function status(client)
    local f,B,K=start(client,client=="Forever" and "MAGE" or "DRUID",client=="Forever" and 10 or 90,nil,client=="Retail" and 104 or nil)
    run(K)
    B.Open()
    local w=B.window
    local b=w.tartarus.keys.F
    assert(b.label=="F =",b.label)
    b.scripts.OnEnter(b)
    assert(w.info.label:find("Filled by NoRushFlow",1,true) and not w.info.label:find("rotected",1,true),w.info.label)
    B.state.protected[49]=true
    -- The setup counts it as an own lock, nothing stays behind.
    local plan=B.Clear.Look(true)
    assert(plan.locks>=1 and #plan.kept==0)
end

-- 9: Guardian, key 7 without a form and key 3 as a cat.
local function shapes(client)
    if client~="Retail" then return end
    for _,p in ipairs(X.profiles) do if p.client=="Retail" and p.class=="DRUID" then
        local f,B,K=start(client,"DRUID",90,nil,p.spec)
        if not has({bar={}},5215) then
            local listed for _,s in ipairs(f.spells) do listed=listed or s.spellID==5215 end
            if not listed then f.learn(5215,"Prowl") end
        end
        run(K)
        local seven,bearSeven,catThree=f.bar[5],f.bar[(9-1)*12+5],f.bar[(7-1)*12+3]
        -- Every key keeps its role (zentrale #77): 3 is the own defence, Prowl has 4 and only the Feral has it in the matrix.
        assert((catThree and catThree.id)==(p.spec==103 and 22812 or nil),p.spec.." cat 3 "..show(copy(f.bar)))
        assert((f.bar[51] and f.bar[51].id==5215 or false)==(p.spec==103),p.spec.." Prowl")
        for slot=73,84 do assert(not (f.bar[slot] and f.bar[slot].id==8936),"Regrowth on cat "..slot) end
        -- What the last build put there goes, by itself. The player's own Regrowth stays.
        if p.spec==103 then
            f.bar[75]={kind="spell",id=8936,name="Regrowth"}
            B.state.managed[75]={kind="spell",id=8936,name="Regrowth",key="3",category="heal",formPage=7,formSpec=103}
            f.tell("PLAYER_ENTERING_WORLD") f.wait() f.wait()
            assert(f.bar[75] and f.bar[75].id==22812,"cat 3 of the last build "..show(copy(f.bar)))
            f.bar[75]={kind="spell",id=8936,name="Regrowth"}
            B.state.managed[75]=nil
            f.tell("PLAYER_ENTERING_WORLD") f.wait() f.wait()
            assert(f.bar[75].id==8936,"own Regrowth replaced")
            f.bar[75]=catThree
            run(K)
        end
        assert(bearSeven and bearSeven.id==6795,p.spec.." bear 7")
        assert(f.bar[(9-1)*12+3] and f.bar[(9-1)*12+3].id==22842)
        if p.spec==104 then assert(seven and (seven.id==1850 or seven.id==252216),"7 "..show(copy(f.bar))) end
        local writes=f.writes
        run(K)
        assert(f.writes==writes,p.spec.." again")
        -- Not learned: nothing is invented.
        f,B,K=start(client,"DRUID",90,nil,p.spec)
        for i=#f.spells,1,-1 do local id=f.spells[i].spellID if id==5215 or id==1850 or id==252216 then table.remove(f.spells,i) end end
        run(K)
        assert(not has(f,5215) and not has(f,1850))
    end end
end

-- 10: Feral at level 10. Frenzied Regeneration belongs to the bear: never on the cat page, never twice (zentrale #52).
local function regeneration(client)
    if client~="Retail" then return end
    local f,B,K=start(client,"DRUID",10,nil,103)
    f.spells={spell(5176,"Wrath"),spell(8921,"Moonfire"),spell(8936,"Regrowth"),spell(5221,"Shred"),spell(22568,"Ferocious Bite"),
        spell(33917,"Mangle"),spell(1850,"Dash"),spell(6795,"Growl"),spell(22812,"Barkskin"),spell(339,"Entangling Roots"),
        spell(1126,"Mark of the Wild"),spell(22842,"Frenzied Regeneration")}
    local function at() local list={} for slot,v in pairs(f.bar) do if v.id==22842 then list[#list+1]=slot end end table.sort(list) return table.concat(list," ") end
    run(K)
    assert(at()=="99","regeneration on "..at().."\n"..show(copy(f.bar)))
    -- What an earlier build left on cat key 1 and on Q goes with the next run.
    local cat,normal=(7-1)*12+1,6
    local function left(own)
        f.bar[cat],f.bar[normal]={kind="spell",id=22842,name="Frenzied Regeneration"},{kind="spell",id=22842,name="Frenzied Regeneration"}
        B.state.managed[cat]=own and {kind="spell",id=22842,name="Frenzied Regeneration",key="1",category="core",formPage=7,formSpec=103} or nil
        B.state.managed[normal]=own and {kind="spell",id=22842,name="Frenzied Regeneration",key="Q",category="cd"} or nil
    end
    left(true)
    local rest=copy(f.bar)
    run(K)
    assert(at()=="99","leftover on "..at().."\n"..show(copy(f.bar)))
    for slot,v in pairs(rest) do if slot~=cat and slot~=normal then assert(copy(f.bar)[slot]==v,slot.." changed") end end
    local writes=f.writes
    run(K)
    assert(at()=="99" and f.writes==writes,"again "..at())
    -- The same with preview and confirm, then undo.
    left(true)
    B.state.tartarus.undo=nil
    assert(B.Preview() and B.Confirm(true),tostring(B.status))
    assert(at()=="99","confirm leaves "..at())
    assert(B.Undo(),"undo "..tostring(B.status))
    assert(at()=="6 73 99","undo gives "..at())
    -- The click leaves no copy of the player on the rows (zentrale #80). Cat key 1 belongs to Shred.
    left(false)
    run(K)
    assert(at()=="99" and f.bar[cat].id==5221,"own choice "..at())
end

-- 11: G holds area damage, but only with a reviewed template and a learned area ability (zentrale #52).
local function area(client)
    local function body(f,slot) local a=f.bar[slot] if a and a.kind=="macro" then for _,m in ipairs(f.list) do if m.name==a.name then return m.body end end end end
    local function sequence(f,kind) for _,r in ipairs(f.N.ReadDPSSequences() or {}) do if (r.preset or r.templateKind)==kind then return r end end end
    local function text(r) local out={} for _,s in ipairs(r and r.steps or {}) do out[#out+1]=s.macro or s.name end return table.concat(out,"\n") end
    for _,p in ipairs(X.profiles) do if p.client==client then
        local f=start(client,p.class,90,nil,p.spec)
        local drafts=assert(f.N.RotationDrafts())
        local has=f.N.RotationAreaPresets[p.class] and f.N.RotationAreaPresets[p.class][p.spec]
        assert((drafts.area~=nil)==(has~=nil),client.." "..p.class.." "..p.spec.." area template")
        for _,step in ipairs(drafts.area and drafts.area.steps or {}) do
            assert(step.name and #(step.macro or "")<=255,p.class.." "..p.spec.." step")
        end
        -- Without its area ability the build has none.
        if has then
            for _,id in ipairs(type(has.needs)=="table" and has.needs or {has.needs}) do
                local name
                for _,v in ipairs(f.spells) do if v.spellID==id then name=v.name end end
                for i=#f.spells,1,-1 do if f.spells[i].name==name then table.remove(f.spells,i) end end
            end
            assert(not f.N.RotationDrafts().area,p.class.." "..p.spec.." area without its ability")
        end
    end end
    if client=="Forever" then
        -- Arcane Explosion at the trainer: G follows by itself, F stays, an own G stays.
        local base={spell(133,"Fireball",1),spell(116,"Frostbolt",1),spell(2136,"Fire Blast",1)}
        local f,B,K=start(client,"MAGE",14,nil,3)
        f.spells=f.clone(base)
        run(K)
        assert(f.bar[f.slot("F")] and not f.bar[f.slot("G")],"G without an area ability\n"..show(copy(f.bar)))
        f.rest()
        f.tell("SPELLS_CHANGED") f.wait()
        local single=text(sequence(f,"damage"))
        f.learn(1449,"Arcane Explosion",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",1449) f.tell("SPELLS_CHANGED") f.wait()
        local g=f.bar[f.slot("G")]
        assert(g and g.kind=="macro","G stays empty\n"..show(copy(f.bar)))
        assert(text(sequence(f,"area"))=="Arcane Explosion",text(sequence(f,"area")))
        assert(text(sequence(f,"damage"))==single,"F changed")
        -- A later cooldown joins the sequence.
        f.level=26
        f.learn(120,"Cone of Cold",1)
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",120) f.tell("SPELLS_CHANGED") f.wait()
        f.N.RefreshRotationPresets() f.wait() -- the module's own event frame is not part of this model
        assert(text(sequence(f,"area"))=="Arcane Explosion\nCone of Cold",text(sequence(f,"area")))
        f.menu()
        local writes=f.writes
        run(K)
        assert(f.writes==writes,"G again")
        local h,_,H=start(client,"MAGE",14,nil,3)
        h.spells=f.clone(base) h.learn(1449,"Arcane Explosion",1)
        h.bar[h.slot("G")]={kind="item",id=9} h.items[9]=1
        run(H)
        assert(h.bar[h.slot("G")].kind=="macro","the click fills G")
        return
    end
    -- Frost: Blizzard falls at the mouse cursor. The talent that aims it at the target drops the condition.
    for _,known in ipairs({190356,1248829}) do
        local f,B,K=start(client,"MAGE",20,nil,64)
        f.spells={spell(116,"Frostbolt"),spell(30455,"Ice Lance"),spell(44614,"Flurry"),spell(known,"Blizzard")}
        local names=f.env.C_Spell.GetSpellInfo
        f.env.C_Spell.GetSpellInfo=function(id)
            if id=="Blizzard" then return {name="Blizzard",spellID=known,iconID=1} end
            return names(id)
        end
        f.env.C_SpellBook.IsSpellKnown=function(id) for _,s in ipairs(f.spells) do if s.spellID==id then return true end end return false end
        run(K)
        assert(f.bar[49] and f.bar[50] and f.bar[50].kind=="macro","Frost G\n"..show(copy(f.bar)))
        local g,single=text(sequence(f,"area")),text(sequence(f,"damage"))
        assert((g:find("/cast [@cursor] Blizzard",1,true)~=nil)==(known==190356),g)
        assert(g:find("Blizzard",1,true) and g:find("Frostbolt",1,true) and not single:find("Blizzard",1,true),g)
        if known==190356 then print("area G Frost:\n"..g) end
    end
    local base={spell(5176,"Wrath"),spell(8921,"Moonfire"),spell(8936,"Regrowth"),spell(5221,"Shred"),spell(22568,"Ferocious Bite"),
        spell(33917,"Mangle"),spell(1850,"Dash"),spell(77758,"Thrash")}
    local f,B,K=start(client,"DRUID",12,nil,103)
    f.spells=f.clone(base)
    run(K)
    assert(f.bar[49] and not f.bar[50],"G without an area ability\n"..show(copy(f.bar)))
    f.rest()
    -- The followed default of F settles with the first spellbook event, with or without an area ability.
    f.tell("SPELLS_CHANGED") f.wait()
    assert(not f.bar[50])
    local single=text(sequence(f,"damage"))
    -- Learned later: G follows by itself, F stays exactly as it is.
    f.learn(213764,"Swipe")
    f.tell("SPELLS_CHANGED") f.wait()
    assert(f.bar[50] and f.bar[50].kind=="macro","G stays empty\n"..show(copy(f.bar)))
    local g=text(sequence(f,"area"))
    assert(g:find("Swipe",1,true) and g:find("Ferocious Bite",1,true) and not g:find("Primal Wrath",1,true),g)
    for _,word in ipairs({"Regrowth","Moonfire","Wrath\n","Mangle","Thrash","Shred"}) do assert(not g:find(word,1,true),word.." in "..g) end
    assert(text(sequence(f,"damage"))==single,"F changed\n"..single.."\n->\n"..text(sequence(f,"damage")))
    assert(body(f,50) and body(f,50)~=body(f,49))
    -- The key has to reach the sequence itself: WoW runs no macro block behind a bar macro. In cat and bear the
    -- client reports a bonus bar, where only F used to be forwarded and G did nothing (test.29).
    local api=f.env.C_ActionBar
    api.GetBonusBarIndex=function() return ({[0]=0,9,7})[f.shape or 0] end
    api.GetActionBarPage=function() return 1 end
    api.HasPossessBar=function() return false end
    f.env.GetShapeshiftForm=function() return f.shape or 0 end
    f.env.C_PetBattles=f.env.C_PetBattles or {} f.env.C_PetBattles.IsInBattle=function() return false end
    local names={damage=sequence(f,"damage").key,area=sequence(f,"area").key}
    local function route(key,kind) return f.effective[key]=="CLICK NRFSequence"..names[kind]..":LeftButton" end
    for _,form in ipairs({0,2,1,2,0}) do
        f.form(form)
        f.N.BindBlockKeys()
        assert(route("F","damage"),"F in form "..form..": "..tostring((f.N.KeyRouteReason("F",names.damage))))
        assert(route("G","area"),"G in form "..form..": "..tostring(f.effective.G))
        assert(not f.N.KeyRouteReason("G",names.area),"G reason in form "..form)
    end
    -- A fight that starts in cat keeps both keys.
    f.form(2) f.N.BindBlockKeys() f.combat=true f.N.BindBlockKeys()
    assert(route("G","area"),"G in combat")
    f.combat=false
    -- Healing on G would leave the form: it stays off there.
    local own=f.env["NRFSequence"..names.area].validRecord
    own.templateKind="heal"
    f.N.BindBlockKeys()
    assert(not (f.effective.G or ""):find("NRFSequence",1,true),"healing G in cat")
    own.templateKind="area"
    f.form(0) f.N.BindBlockKeys()
    f.menu()
    local writes=f.writes
    run(K)
    assert(f.writes==writes,"G again")
    -- A G the player filled makes room with the click.
    local h,_,H=start(client,"DRUID",12,nil,103)
    h.spells=f.clone(base) h.learn(213764,"Swipe")
    h.bar[50]={kind="item",id=9} h.items[9]=1
    run(H)
    assert(h.bar[50].kind=="macro","the click fills G")
    -- With Primal Wrath in the spellbook the spender is the area one.
    local w,_,W=start(client,"DRUID",40,nil,103)
    w.spells=f.clone(base) w.learn(213764,"Swipe") w.learn(285381,"Primal Wrath")
    run(W)
    g=text(sequence(w,"area"))
    assert(g:find("Primal Wrath",1,true) and not g:find("Ferocious Bite",1,true),g)
    print("area G Feral:\n"..g)
end

-- X is the random favorite mount, Shift-X is free (zentrale #52). A druid with Travel Form has the form on X. With keys on bar 4 and
-- without the matrix nothing is put there (Astra review B1).
local function mounts(client,grid)
    local x,y=59,60 -- X and Shift-X: end of bar 3
    local function world(class,level,spec,keys)
        local f,B,K=start(client,class,level,nil,spec) if not grid then short(f) end
        for i=#f.spells,1,-1 do if f.spells[i].spellID==783 then table.remove(f.spells,i) end end
        for key,n in pairs(keys or (grid==nil and {X=11,["SHIFT-X"]=12}) or {X=12,["SHIFT-X"]=11,F2=10}) do
            local bar=grid==nil and "MULTIACTIONBAR2BUTTON" or "MULTIACTIONBAR3BUTTON" f.commands[key]=bar..n f.keys[bar..n]=key
        end
        f.mount=true
        f.env.C_MountJournal={GetMountIDs=function() return {6} end,
            GetMountInfoByID=function(id) if id==6 then return "Horse",458,1,false,true,1,false,false,nil,false,f.mount,6 end end,
            Pickup=function(index) assert(index==0 and not f.combat and not f.cursor) f.cursor={kind="summonmount",id=268435455} end}
        return f,B,K
    end
    local function isMount(f,slot) local a=f.bar[slot] return a and a.kind=="summonmount" and a.id==268435455 end
    local f,B,K=world("WARRIOR",20,client=="Retail" and 72 or nil)
    if grid==false then
        f.bar[34]={kind="item",id=7} f.items[7]=1
        run(K)
        for slot=25,36 do assert(slot==34 and f.bar[34].id==7 or not f.bar[slot],"bar 4\n"..show(copy(f.bar))) end
        assert(table.concat(K.report.rows,"\n"):find("another bar, nothing changes there",1,true),table.concat(K.report.rows,"\n"))
        return
    end
    run(K)
    assert(isMount(f,x) and not f.bar[y],"mount\n"..show(copy(f.bar)))
    local writes=f.writes
    run(K)
    assert(f.writes==writes,"mount again")
    -- Taken away by hand: nothing comes back by itself, only with the next explicit use.
    f.bar[x]=nil
    f.tell("PLAYER_LEVEL_UP",21) f.tell("SPELLS_CHANGED") f.wait()
    assert(not f.bar[x],"mount came back")
    run(K)
    assert(isMount(f,x))
    f.menu()
    while K.CanUndo() do assert(K.Undo()) end assert(not f.bar[x],"undo leaves the mount")
    -- Own content, a key elsewhere and a character without a mount: nothing happens.
    f,B,K=world("WARRIOR",20,client=="Retail" and 72 or nil)
    f.bar[x]={kind="item",id=9} f.items[9]=1
    run(K)
    if grid then assert(isMount(f,x) and table.concat(K.report.rows,"\n"):find("Item 9",1,true),"own content makes room")
    else assert(f.bar[x].id==9 and not f.bar[y] and table.concat(K.report.rows,"\n"):find("slot in use, stays",1,true),"own content") end
    f,B,K=world("WARRIOR",20,client=="Retail" and 72 or nil,{})
    f.commands.X="SITORSTAND"
    run(K)
    for slot=35,36 do assert(not f.bar[slot],"key not on bar 4") end
    f,B,K=world("WARRIOR",20,client=="Retail" and 72 or nil)
    f.mount=false
    run(K)
    assert(not f.bar[x],"no mount collected")
    -- Druid: the form arrives with its level, in combat it waits.
    f,B,K=world("DRUID",9,client=="Retail" and 103 or nil)
    f.bar[34]={kind="item",id=7} f.items[7]=1
    run(K)
    assert(isMount(f,x) and not f.bar[y],"druid without the form")
    f.rest()
    f.learn(783,"Travel Form")
    f.combat=true
    f.tell("LEARNED_SPELL_IN_SKILL_LINE",783) f.tell("SPELLS_CHANGED") f.wait()
    assert(isMount(f,x))
    f.combat=false
    f.tell("PLAYER_REGEN_ENABLED") f.wait()
    assert(f.bar[x] and f.bar[x].id==783 and isMount(f,y) and f.bar[34].id==7,"druid with the form\n"..show(copy(f.bar)))
    writes=f.writes
    f.menu() run(K)
    assert(f.writes==writes,"form again")
    -- Travel Form does not depend on a mount. The first mount follows on Shift-X.
    f,B,K=world("DRUID",30,client=="Retail" and 103 or nil)
    f.mount=false
    f.learn(783,"Travel Form")
    run(K)
    assert(f.bar[x] and f.bar[x].id==783 and not f.bar[y],"form without a mount")
    f.mount=true
    f.tell("PLAYER_LEVEL_UP",31) f.wait()
    assert(isMount(f,y) and f.bar[x].id==783,"first mount")
    -- Used before the form was learned: it still arrives by itself. Never used with this rule: nothing comes.
    for _,used in ipairs({true,false}) do
        f,B,K=world("DRUID",9,client=="Retail" and 103 or nil)
        f.mount=false
        run(K)
        assert(not f.bar[x])
        if not used then B.state.keypad.extras=nil end
        f.learn(783,"Travel Form")
        f.tell("LEARNED_SPELL_IN_SKILL_LINE",783) f.wait()
        assert((f.bar[x] and f.bar[x].id==783 or false)==used,"form after the use "..tostring(used))
    end
    -- The player's own mount on X makes room only with the explicit use.
    f,B,K=world("DRUID",30,client=="Retail" and 103 or nil)
    f.learn(783,"Travel Form")
    f.bar[x]={kind="summonmount",id=268435455}
    run(K)
    assert(f.bar[x].id==783 and isMount(f,y),"mount moved to Shift-X")
    assert(K.Undo()) assert(isMount(f,x) and not f.bar[y],"undo\n"..show(copy(f.bar)))
end

for _,client in ipairs(X.clients) do
    local failed
    for _,t in ipairs({{"grow",grow},{"bear",bear},{"again",again},{"supplies",supplies},{"unlearned",unlearned},{"mark",mark},{"status",status},{"shapes",shapes},{"regeneration",regeneration},{"area",area},{"mounts",mounts},{"mounts on the grid",function(c) mounts(c,true) end},{"mount keys on bar 4",function(c) mounts(c,false) end}}) do
        local ok,err=xpcall(function() t[2](client) end,debug.traceback)
        if not ok then print("FEHLT "..client.." "..t[1]..": "..err:gsub("\n[^\n]*xpcall.*$","")) failed=true end
    end
    assert(not failed,"live")
    print("live: "..client.." pass")
end
