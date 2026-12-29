-- Zentrale #80: the click on "Automatic" with the full grid. Bars 1 to 3 belong to it, bar 4 to the player.
-- One click places at once, without a list (28.12.2026). The result names what lost its place, undo goes back exactly one click, and without a click nothing of the player moves.
local client=ONLY({"Retail","Forever"})[1]
local F=loadfile("tests/test_class_live.lua")("fixture") local X=F.X
local retail=client=="Retail"
local function profile(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local function begin(class,spec,level,saved)
    local p=profile(class,spec)
    local f,B,K=F.start(client,class,level,saved,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    for _,s in ipairs(p.spells) do if s.level<=level and s.source~="?" then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    return f,B,K
end
local function word(a) return a and (a.kind or "macro")..":"..tostring(a.name or a.id) or "-" end
local function shot(f) local t={} for s=1,180 do t[s]=word(f.bar[s]) end return table.concat(t,"\n") end
local function text(p) return table.concat(p and p.rows or {},"\n") end
local mage=retail and {"MAGE",64,80} or {"MAGE",3,60}
local function item(f,s,id) f.items[id]=1 f.bar[s]={kind="item",id=id} end
local function macro(f,s,name) f.list[#f.list+1]={name=name,icon=1,body="/say "..name} f.bar[s]={kind="macro",id=120+#f.list,name=name} end

-- 1. One click fills, with empty bars and with something of the player on them. "Preview" still shows the list first and writes nothing.
local f,B,K=begin(unpack(mage))
assert(K.Click() and f.writes>0 and not K.shown,"empty bars are filled at once")
local clean=shot(f)
local free,other for s=58,51,-1 do if not f.bar[s] then other=other or free and s free=free or s end end assert(free and other,"two keys without a spell")
f,B,K=begin(unpack(mage)) item(f,free,7) macro(f,12,"Mine")
local before=shot(f)
assert(K.Preview() and K.shown and f.writes==0 and shot(f)==before,"the preview writes nothing")
for _,name in ipairs({"Item 7","Mine"}) do assert(text(K.shown):find(name,1,true),name.." is not named\n"..text(K.shown)) end
assert(K.Click() and not K.shown and shot(f)==clean,"one click is enough\n"..text(K.report))
for _,name in ipairs({"Item 7","Mine"}) do assert(text(K.report):find(name,1,true),name.." is not named\n"..text(K.report)) end
local writes=f.writes assert(K.Click() and f.writes==writes,"nothing left to ask or write")
assert(K.Undo() and shot(f)==before and not K.CanUndo(),"undo\n"..shot(f)) assert(not K.Active(),"off again like before the click")

-- 2. A click in combat is noted. Afterwards it is done without another question.
f,B,K=begin(unpack(mage)) item(f,free,7) before=shot(f)
f.combat=true assert(not K.Click() and K.wanted) f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait()
assert(shot(f)==clean and not K.shown and not K.wanted,"after combat") assert(K.Undo() and shot(f)==before)
-- A fight that begins in the middle of the click: the rest follows by itself, as one step of undo.
f,B,K=begin(unpack(mage)) item(f,free,7) before=shot(f)
local place,n=f.env.PlaceAction,0 f.env.PlaceAction=function(s) n=n+1 if n==5 then f.combat=true end if not f.combat then return place(s) end end
K.Click() assert(shot(f)~=clean and K.report.stopped) f.env.PlaceAction=place f.combat=false f.env.ClearCursor() f.tell("PLAYER_REGEN_ENABLED") f.wait()
assert(shot(f)==clean and not B.state.keypad.first,"the rest of the click\n"..text(K.report)) assert(K.Undo() and shot(f)==before,"one step")
f,B,K=begin(unpack(mage)) f.combat=true K.Click() f.combat=false f.tell("PLAYER_REGEN_ENABLED") f.wait() assert(shot(f)==clean,"noted click on empty bars")

-- 3. Bar 4: nothing comes, nothing goes, with free and with own slots.
for _,c in ipairs(retail and {{"MAGE",64,80},{"DRUID",103,80},{"PRIEST",256,80}} or {{"MAGE",3,60},{"DRUID",2,60},{"PRIEST",1,60}}) do
    f,B,K=begin(unpack(c)) K.Click() f.wait() for s=25,36 do assert(not f.bar[s],c[1].." bar 4 slot "..s.." "..word(f.bar[s])) end
    f,B,K=begin(unpack(c)) item(f,27,8) macro(f,30,"Four") K.Click() f.wait()
    for s=25,36 do assert(word(f.bar[s])==(s==27 and "item:8" or s==30 and "macro:Four" or "-"),c[1].." bar 4 slot "..s.." "..word(f.bar[s])) end
end

-- 4. Undo: exactly before the last click, with the follow-up still on. The next undo takes the click before.
f,B,K=begin(unpack(mage)) item(f,free,7) local first=shot(f) K.Click()
item(f,70,9) f.event("ACTIONBAR_SLOT_CHANGED",70) local between=shot(f) K.Click()
assert(shot(f)==clean) assert(K.Undo() and shot(f)==between and K.CanUndo(),"before the last click") assert(K.Active() and B.state.keypad.grid,"the keypad is on as before the last click")
f.rest() f.tell("PLAYER_ENTERING_WORLD") f.tell("SPELLS_CHANGED") f.wait() assert(shot(f)==between,"nothing moves at login after undo")
f.menu() assert(K.Undo() and not K.CanUndo() and not K.Active()) f.bar[70]=nil assert(shot(f)==first,"before the first click")
-- Many clicks: the oldest step still leads to the first bars.
f,B,K=begin(unpack(mage)) item(f,free,7) first=shot(f) K.Click()
for i=1,6 do item(f,69+i%3,10+i) f.event("ACTIONBAR_SLOT_CHANGED",69+i%3) K.Click() assert(shot(f)==clean,"click "..i) end
local n=0 while K.CanUndo() and n<20 do n=n+1 assert(K.Undo()) end
assert(n>=2 and f.bar[free] and f.bar[free].id==7 and not f.bar[1],"back to the first bars after "..n.." steps")

-- 5. F and G: an own macro gives way, a sequence of NoRushFlow the player changed stays the rotation of that key.
f,B,K=begin(unpack(mage)) macro(f,49,"MyF") before=shot(f)
K.Click() assert(text(K.report):find("MyF",1,true)) assert(f.bar[49].name~="MyF" and f.bar[49].name:find("^NRF"),"own macro on F")
assert(K.Undo() and shot(f)==before) local still for _,m in ipairs(f.list) do still=still or m.name=="MyF" end assert(still,"the macro itself stays")
f,B,K=begin(unpack(mage)) K.Click() local name=f.bar[49].name
for _,record in ipairs(f.N.ReadDPSSequences()) do if record.key==name then record.presetCustom=true end end
if (function() for _,record in ipairs(f.N.ReadDPSSequences()) do if record.key==name then return record.presetCustom end end end)() then
    K.Click() assert(f.bar[49].name==name,"changed sequence") end

-- 6. What the client does not hand out again is named with that. Undo keeps it and tries again later.
f,B,K=begin(unpack(mage)) f.bar[free]={kind="spell",id=990054} f.bar[other]={kind="flyout",id=5}
local pick,deaf=f.env.C_Spell.PickupSpell,true
f.env.C_Spell.PickupSpell=function(id) if deaf and id==990054 then return end return pick(id) end
K.Click() assert(text(K.report):find("cannot put it back until it is learned",1,true),text(K.report)) assert(not f.bar[free] and f.bar[other].kind=="flyout")
assert(not K.Undo() and K.CanUndo() and not f.bar[free],"not lost silently") deaf=false assert(K.Undo() and f.bar[free].id==990054 and not K.CanUndo())
-- A slot the player has locked stays and is named, on every key. An item that is not in the bags stays as well: undo could not bring it back.
for _,s in ipairs({free,12,3}) do for _,how in ipairs({"protected","lock"}) do
    f,B,K=begin(unpack(mage)) item(f,s,7) if how=="lock" then B.state.slots[s]="lock" else B.state.protected[s]=true end
    assert(K.Preview()) assert(text(K.shown):find("Item 7  ·  locked by you, stays",1,true),s.." "..how.."\n"..text(K.shown)) K.Confirm()
    assert(f.bar[s].id==7 and (how=="lock" and B.state.slots[s]=="lock" or B.state.protected[s]==true),s.." "..how) end end
for _,s in ipairs({free,12,3}) do f,B,K=begin(unpack(mage)) f.bar[s]={kind="item",id=7}
    assert(K.Preview() and text(K.shown):find("Item 7  ·  stays, WoW could not put it back",1,true),text(K.shown)) K.Confirm() assert(f.bar[s].id==7,"item not in the bags "..s) end
-- "Changed by hand" is no lock.
f,B,K=begin(unpack(mage)) item(f,free,7) B.state.protected[free]="changed" K.Click() assert(not f.bar[free] and not B.state.protected[free])

-- 7. Undo from an older version has no notes about the click. It works as before.
f,B,K=begin(unpack(mage)) K.Click() B.state.keypad.before=nil assert(K.Undo() and not K.Active()) for s in pairs(f.bar) do assert(s>120 and s<133,"left on "..s) end -- The skyriding bar is newer than such notes.
-- Forever: what a mage conjures has no key on the rows and no longer goes to bar 4. The list says so.
if not retail then
    f,B,K=begin(unpack(mage)) f.learn(10140,"Conjure Water") f.learn(10145,"Conjure Food") assert(K.Preview())
    local said=text(K.shown) for _,name in ipairs({"Conjure Water","Conjure Food"}) do assert(said:find("No fixed key  ·  "..name,1,true),name.."\n"..said) end
    for slot=25,36 do assert(not f.bar[slot],"bar 4") end
end
print("click on Automatic ok",client)
