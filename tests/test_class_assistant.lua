-- Zentrale #80, 8119856797: the page of the assistant and "Clear bars". Runs through the real windows, both clients.
local L=assert(loadfile("tests/test_class_live.lua"))("fixture") local X=L.X
local client=ONLY({"Retail","Forever"})[1] local retail=client=="Retail"
local function profileOf(class,spec) for _,p in ipairs(X.profiles) do if p.client==client and p.class==class and p.spec==spec then return p end end end
local function begin(class,spec,level)
    local f,B,K=L.start(client,class,level,nil,spec)
    for _,b in ipairs({"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight"}) do f.env[b].numButtonsShowable=12 end
    f.spells={} for _,s in ipairs(profileOf(class,spec).spells) do if s.source~="?" and s.level<=level then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    f.items[5512],f.items[5],f.items[77]=1,1,1
    B.Open()
    return f,B,K,B.window
end
local function click(b,mouse) assert(b and b:IsShown() and b.enabled~=false,"not clickable: "..tostring(b and b.label)) b.scripts.OnClick(b,mouse) end
local function look(f) local t={} for s,a in pairs(f.bar) do t[#t+1]=s..":"..tostring(a.kind or "macro")..":"..tostring(a.name or a.id) end table.sort(t) return table.concat(t,"\n") end
local function text(w) local t={} for _,r in ipairs(w.rows) do t[#t+1]=r.label or "" end return table.concat(t,"\n") end
-- Saved state as paths, so that a difference has a name. Empty tables count as nothing.
local function flat(v,path,out) out=out or {} for k,x in pairs(v) do local at=(path or "").."/"..tostring(k) if at~="/cleared" then
    if type(x)=="table" then flat(x,at,out) else out[at]=tostring(x) end end end return out end
local function diff(a,b) local t={} for k,v in pairs(a) do if b[k]~=v then t[#t+1]=k..": "..v.." -> "..tostring(b[k]) end end for k,v in pairs(b) do if a[k]==nil then t[#t+1]=k..": nil -> "..v end end table.sort(t) return table.concat(t,"\n",1,math.min(8,#t)) end
local spec=retail and 62 or 1
local a,b=profileOf("MAGE",spec)
local level=retail and 80 or 60

-- Keypad: four things and the small extras. The big picture of the bars is gone.
do
    local f,B,K,w=begin("MAGE",spec,level)
    click(w.enable)
    assert(w.tartarus:IsShown() and not w.tartarus:GetParent():IsShown() and not w.profile:IsShown() and not w.leave:IsShown())
    for _,b in ipairs({w.keypad.automatic,w.keypad.preview,w.keypad.undo,w.loose,w.clear}) do assert(b:IsShown(),b.label) end
    local before=f.writes
    click(w.loose)
    assert(f.writes==before and text(w)~="" and not K.shown)
    -- Own things on bars 1 to 4: an item, a macro, a spell. Everything of bars 1 to 3 goes and comes back, bar 4 never moves.
    click(w.keypad.automatic) if K.shown then click(w.keypad.confirm) end f.rest()
    f.list[#f.list+1]={name="Meins",icon=1,body="/dance"}
    f.bar[1],f.bar[3]={kind="item",id=5512},{kind="macro",name="Meins"} f.bar[25]={kind="item",id=5512} f.event("ACTIONBAR_SLOT_CHANGED",1) f.event("ACTIONBAR_SLOT_CHANGED",3)
    f.bar[2]={kind="item",id=5512} f.event("ACTIONBAR_SLOT_CHANGED",2) B.state.protected[2]=true
    f.rest()
    local bars,macros,state=look(f),#f.list,flat(B.state)
    click(w.clear)
    assert(look(f)==bars and w.clearNow:IsShown() and not w.clear:IsShown(),"the list comes first")
    click(w.clearStop) assert(look(f)==bars and not w.clearNow:IsShown())
    click(w.clear) click(w.clearNow)
    for slot in pairs(f.bar) do local grid=slot<=12 or slot>=49 and slot<=72 assert(not grid or slot==2,"left on "..slot) end
    assert(f.bar[2] and f.bar[25] and #f.list==macros,"locked slot, bar 4 and macros stay")
    f.tell("SPELLS_CHANGED") f.tell("PLAYER_ENTERING_WORLD") f.wait() f.wait()
    assert(not f.bar[4] and not f.bar[49],"nothing fills by itself afterwards")
    click(w.keypad.undo)
    assert(look(f)==bars,"undo\n"..look(f).."\n---\n"..bars)
    assert(diff(state,flat(B.state))=="","saved state\n"..diff(state,flat(B.state)))
    -- A later "Automatic" is undone first, then the clearing.
    click(w.clear) click(w.clearNow)
    local cleared=look(f)
    click(w.keypad.automatic) if K.shown then click(w.keypad.confirm) end
    assert(look(f)~=cleared) click(w.keypad.undo) assert(look(f)==cleared,"first the later step") click(w.keypad.undo) assert(look(f)==bars,"then the clearing")
    -- What was put on a cleared slot since then stays.
    click(w.clear) click(w.clearNow) f.bar[1]={kind="item",id=77} click(w.keypad.undo)
    assert(f.bar[1].id==77 and f.bar[3].name=="Meins")
    -- A changed bar needs a new look, combat and a full cursor stop it.
    click(w.clear) f.bar[4]={kind="item",id=5} local now=look(f) click(w.clearNow) assert(look(f)==now,"stale list")
    click(w.clear) f.combat=true w.clearNow.scripts.OnClick() assert(look(f)==now,"combat") f.combat=false
end

-- Forever has one set of bars. Another main tree fills nothing on cleared bars, and what "Undo" puts back stays as it was.
if not retail then
    local f,B,K,w=begin("MAGE",1,60)
    click(w.enable) click(w.keypad.automatic) if K.shown then click(w.keypad.confirm) end f.rest()
    f.bar[1]={kind="item",id=5512} f.event("ACTIONBAR_SLOT_CHANGED",1)
    local bars=look(f)
    click(w.clear) click(w.clearNow)
    f.spec=3 f.N.RotationStore.SetSpecKey(3)
    f.spells={} for _,s in ipairs(profileOf("MAGE",3).spells) do if s.source~="?" then f.spells[#f.spells+1]=X.spell(s.id,s.name,s.rank>0 and s.rank or nil) end end
    local function tell() f.tell("CHARACTER_POINTS_CHANGED",-1) f.tell("PLAYER_TALENT_UPDATE") f.tell("SPELLS_CHANGED") f.wait() f.wait() end
    tell() for slot in pairs(f.bar) do assert(not (slot<=12 or slot>=49 and slot<=72),"filled without a click: "..slot) end
    click(w.keypad.undo) local back=look(f) assert(f.bar[1].id==5512 and not K.Active(),back)
    tell() assert(look(f)==back,"rebuilt right after the undo")
end
print("assistant ok",client)
