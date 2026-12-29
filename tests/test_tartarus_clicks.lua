local setup, spell = assert(loadfile("tests/test_class_macros.lua"))("fixture")
local _, _, _, _, click, entry = assert(loadfile("tests/test_macro_tools.lua"))("fixture")

-- The third visible button is deliberately neither action 3 nor the third frame.
local function row(f, main)
    local env, api = f.env, f.env.C_ActionBar
    local prefix = main and "ActionButton" or "MultiBarBottomLeftButton"
    local command = main and "ACTIONBUTTON" or "MULTIACTIONBAR1BUTTON"
    local bar = {actionButtons={}, numButtonsShowable=7, IsForbidden=function() return false end}
    function bar:GetName() return main and "MainActionBar" or "MultiBarBottomLeft" end
    env[main and "MainActionBar" or "MultiBarBottomLeft"] = bar
    f.row, f.cells, f.secret = bar, bar.actionButtons, {}
    env.issecretvalue = function(value) return value == f.secret end
    api.GetActionBarPage = function() return f.page or 1 end
    for _, name in ipairs({"HasBonusActionBar","HasVehicleActionBar","HasOverrideActionBar",
        "HasTempShapeshiftActionBar","IsPossessBarVisible","HasExtraActionBar"}) do
        api[name] = function() return f.special == name end
    end
    env.EditModeManagerFrame = {
        IsEditModeActive=function() return f.edit end, IsShown=function() return f.editShown == true end,
    }
    local indices = {}
    local order = {1,2,4,5,3,6,7,8,9,10,11,12}
    for i=1,12 do
        local name, cmd = prefix..i, command..i
        local b = {index=i, bar=bar, bindingAction=cmd, name=name, action=(main and 0 or 60)+i,
            x=300+order[i]*50, y=100}
        function b:IsForbidden() return self.forbidden or false end
        function b:IsVisible() return not self.hidden end
        function b:GetAttribute(a) assert(a=="statehidden") return self.statehidden end
        function b:GetEffectiveAlpha() return self.alpha or 1 end
        function b:GetEffectiveScale() return self.scale or 1 end
        function b:GetRect() return self.x,self.y,44,44 end
        function b:GetID() return self.index end
        function b:GetName() return self.name end
        function b:CalculateAction(mouse) return mouse=="LeftButton" and self.left or self.override or self.action end
        function b:IsMouseClickEnabled() return not self.disabled end
        env[name], f.cells[i], indices[cmd] = b, b, 500+i
        local key = ({"F","G","H"})[i]
        if key then f.buttons[key], f.commands[key], f.keys[cmd] = b,cmd,key end
    end
    env.C_KeyBindings = {GetBindingIndex=function(cmd) return indices[cmd] end}
    env.GetBinding = function(index, gamepad)
        assert(gamepad==true)
        local b=f.cells[index-500]
        local cmd=b.bindingAction
        return cmd,"TEST",f.keys[cmd],nil,b.gamepad
    end
    function f.link(key)
        local link, _, reason = f.T.Find(key)
        assert(link,reason)
        f.T.Calibrate(key,false,link)
        assert(f.T.Resolve(key)==link.slot)
        return link.slot
    end
    f.target = f.cells[5].action
end

local function model(client, saved, locale, trace, main)
    local f,B=setup(client,saved,locale,trace)
    row(f,main)
    if not saved then f.enable() end
    return f,B,f.T
end
if ...=="fixture" then return model,row end

-- Confirm also puts a learned mage buff on the last free, unlinked position of the row (KeypadGestaltenBuffs).
-- The model monk has none.
local function buffs(client) return client=="Forever" and 1 or 0 end

local function manual(client, main)
    local marker
    local f,B,T=model(client,nil,"enUS",function(env)
        local make=env.CreateFrame
        env.CreateFrame=function(kind,name,parent,template)
            local w=make(kind,name,parent,template)
            if kind=="Frame" and not name and parent==env.UIParent and template=="BackdropTemplate" then
                function w:SetPoint(...) self.point={...} end
                function w:SetSize(width,height) self.w,self.h=width,height end
                marker=w
            end
            return w
        end
    end,main)
    local slot, taken=f.target,f.cells[4].action
    f.bar[taken]={kind="spell",id=111}
    f.spells={f.first,f.second}
    f.cells[7].hidden=true
    f.env.UIParent.GetEffectiveScale=function() return .8 end
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local w=B.window
    local buttons=w.tartarus.clicks
    local b=buttons.click3
    assert(b.label=="3+" and b.displayed.slot==slot and b.allowed)
    assert(buttons.click4.label=="4X" and buttons.click5.label=="5X")
    assert(buttons.click6.label=="6+" and buttons.click7.label=="7" and not buttons.click7.allowed)
    assert(not next(B.Layout().links) and B.ClassProposal(1).reason=="classSpace")
    for _,k in ipairs({"click4","click5"}) do
        assert(not buttons[k].allowed)
        click(buttons[k])
        T.Calibrate(k)
        assert(not B.Layout().links[k])
    end
    b.scripts.OnEnter(b)
    assert(marker:IsShown() and marker.point[4]==f.cells[5].x/.8-2 and marker.w==59)
    assert(w.info.label:find("Click slot 3",1,true))
    b.scripts.OnLeave(b)
    assert(not marker:IsShown())
    click(b)
    assert(b.label=="3M" and T.Resolve("click3")==slot and not B.Layout().links.F and not B.Layout().links.G)
    local preview=B.Preview()
    assert(#preview.changes==buffs(client) and #preview.empty==1 and preview.empty[1]==slot and #preview.issues==0)
    if client=="Forever" then
        assert(preview.changes[1].purpose=="buff" and preview.changes[1].key=="click6" and w.rows[1].label:find("Buff",1,true))
    end
    assert(w.rows[1+buffs(client)].label:find("Click slot 3",1,true))
    assert(not B.state.auto and not B.SetClassAutomatic(true))
    click(w.classMacros)
    local p=w.suggestions
    click(p.choices[1])
    local expected=client=="Retail" and "Ring of Peace" or "[@target,help,nodead][@player] Arcane Intellect"
    local body="#showtooltip\n/cast "..expected
    assert(p.slot.label=="Click slot 3" and p.body.label==body)
    assert(p.hint.label:find(client=="Retail" and "circle" or "selected",1,true))
    local first=B.ClassProposal(1)
    assert(first.click and first.entry.name:match("^NRFTap") and f.M.Equal(first,B.ClassProposal(1)))
    assert(f.writes==0 and not B.state.managed[slot] and not f.bar[slot])
    f.check(0,0)
    click(p.create)
    assert(f.bar[slot].id==121 and f.list[1].body==body and f.writes==1)
    assert(not B.ConfirmClass(first) and #B.Preview().changes==0 and #B.Preview().changes==0)
    assert(b.label=="3X" and not b.allowed and f.bar[taken].id==111)
    assert(not f.bar[f.slot("F")] and not f.bar[f.slot("G")])
    f.check(0,1)

    local g,C=model(client,f,"enUS",nil,main)
    g.event("PLAYER_ENTERING_WORLD")
    g.flush()
    C.Keypad=nil
    C.Open()
    local undo=C.window.undo
    local leaves=0
    function undo:SetEnabled(on)
        if not on then
            leaves=leaves+1
            assert(leaves==1,"recursive undo")
            self.scripts.OnLeave(self)
        end
    end
    undo.scripts.OnEnter(undo)
    click(undo)
    assert(leaves==1 and not g.bar[slot] and g.bar[taken].id==111 and #g.list==1)
    local reuse=assert(C.ClassProposal(1))
    assert(reuse.id==121 and reuse.body==body and C.ConfirmClass(reuse))
    assert(g.writes==2 and #g.list==1 and g.bar[slot].id==121)
    g.list[1].body="/say user edit"
    g.event("UPDATE_MACROS")
    assert(C.state.protected[slot] and not C.Undo() and g.bar[slot] and g.writes==2)
    g.check(0,0)
end

local function toggle(client)
    local f,B,T=model(client)
    f.spells={f.first,f.second}
    f.extra("SHIFT-1")
    f.link("click3")
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    click(B.window.classMacros)
    local p=B.window.suggestions
    click(p.choices[1])
    local hot=B.ClassProposal(1)
    assert(not hot.click and hot.body:find(client=="Retail" and "@cursor" or "@mouseover",1,true))
    click(p.slot)
    assert(p.body.label~=hot.body and not p.body.label:find("@cursor") and not p.body.label:find("@mouseover"))
    click(p.choices[2])
    local condition=client=="Retail" and "[@target,harm,nodead]" or "[@target,help,nodead]"
    assert(p.body.label:find(condition,1,true))
    click(p.slot)
    assert(p.body.label:find("@mouseover",1,true))
    assert(B.ConfirmClass(hot))
    local other=B.ClassProposal(1,f.target)
    assert(other.click and other.entry.name~=hot.entry.name and B.ConfirmClass(other))
    assert(f.list[1].body==hot.body and f.list[2].body==other.body)
    assert(B.Undo() and f.bar[hot.slot] and not f.bar[f.target])
    assert(T.Resolve("click3")==f.target and not B.state.protected[f.target])
    local records=B.state.classMacros
    local base=client=="Retail" and hot.base or hot.base..":"..hot.kind
    local key="click:"..base
    local tap=records[key]
    assert(B.ClassProposal(1,f.target).id==122)
    records[key]=assert(records[base])
    assert(B.ClassProposal(1,f.target).reason=="edited")
    records[key]=tap
    f.list[2].body=hot.body
    assert(B.ClassProposal(1,f.target).reason=="edited" and not B.ConfirmClass(other))
    f.list[2].body=other.body
    f.list[1].icon=4321
    f.event("UPDATE_MACROS")
    assert(B.state.protected[hot.slot] and f.bar[hot.slot].id==121)
    assert(B.ClassProposal(1,f.target).id==122 and #f.list==2 and f.writes==3)
    f.check(0,2)
end

local function swap(f)
    local a,b=f.cells[5],f.cells[6]
    a.x,b.x=b.x,a.x
end

local function rejection(client)
    local cases={
        {"hidden",function(f,b) b.hidden=true end},
        {"transparent",function(f,b) b.alpha=0 end},
        {"forbidden",function(f,b) b.forbidden=true end},
        {"mouse disabled",function(f,b) b.disabled=true end},
        {"attribute",function(f,b) b.statehidden=true end},
        {"unreadable visibility",function(f,b) b.IsVisible=function() error("unknown") end end},
        {"private",function(f,b) b.action=f.secret end},
        {"inconsistent",function(f,b) b.override=49 end},
        {"left-click override",function(f,b) b.left=47 end},
        {"renamed bar",function(f) f.row.GetName=function() return "PetActionBar" end end},
        {"other bar",function(f,b) b.bar={} end},
        {"other frame",function(f,b) f.env[b.name]={} end},
        {"command",function(f,b) b.bindingAction="ACTIONBUTTON5" end},
        {"name",function(f,b) b.name="ActionButton7" end},
        {"alias",function(f,b) b.action=f.cells[4].action end},
        {"moved",swap},
        {"overlap",function(f,b) b.x=f.cells[2].x+5 end},
        {"offscreen",function(f,b) b.x=1910 end},
        {"wrong row",function(f,b) b.y=240 end},
        {"cropped",function(f,b) b.y=110 end},
        {"bar size",function(f) f.row.numButtonsShowable=4 end},
        {"special slot",function(f,b) b.action=73 end},
        {"anchor changed",function(f) f.cells[1].action=49 end},
        {"G remapped",function(f) f.effective.G="CLICK Foreign:LeftButton" end},
        {"F hidden",function(f) f.cells[1].hidden=true end},
        {"G missing",function(f) f.commands.G=nil end},
        {"G ambiguous",function(f) f.cells[2].gamepad="PAD1" end},
        {"new key",function(f,b) f.keys[b.bindingAction]="SHIFT-A" end},
        {"third key",function(f,b) b.gamepad="PAD2" end},
        {"click",function(f,b) f.keys["CLICK "..b.name..":LeftButton"]="A" end},
        {"other click",function(f,b) f.keys["CLICK "..b.name..":Button5"]="B" end},
        {"private key",function(f,b) b.gamepad=f.secret end},
        {"no index",function(f) f.env.C_KeyBindings=nil end},
        {"index conflict",function(f) f.env.GetBinding=function() return "OTHER","TEST" end end},
        {"key API error",function(f) f.env.GetBindingKey=function() error("denied") end end},
        {"missing API",function(f) f.env.C_ActionBar.HasVehicleActionBar=nil end},
        {"edit mode",function(f) f.edit=true end},
        {"quick keybind",function(f) f.env.QuickKeybindFrame={IsShown=function() return true end} end},
        {"unknown mode",function(f) f.env.EditModeManagerFrame.IsEditModeActive=nil end},
        {"page",function(f) f.page=2 end},
        {"combat",function(f) f.combat=true end},
        {"cursor",function(f) f.cursor="item" end},
        {"no pickup",function(f) f.env.PickupMacro=nil end},
        {"reserved",function(f) f.B.state.slots[f.target]="keep" end},
        {"locked",function(f) f.B.state.slots[f.target]="lock" end},
        {"occupied",function(f) f.bar[f.target]={id=1,kind="macro"} end},
        {"unreadable",function(f) f.env.GetActionInfo=function() return f.secret end end},
    }
    for _,name in ipairs({"HasBonusActionBar","HasVehicleActionBar","HasOverrideActionBar",
        "HasTempShapeshiftActionBar","IsPossessBarVisible","HasExtraActionBar"}) do
        cases[#cases+1]={name,function(f) f.special=name end}
    end
    for _,case in ipairs(cases) do
        local f,B,T=model(client)
        f.spells={f.first}
        f.link("click3")
        local option=B.ClassProposal(1)
        assert(option.entry)
        case[2](f,f.cells[5])
        assert(not B.ConfirmClass(option) and f.writes==0,case[1])
        f.check(0,0)
    end
    print(client,"click slot guards",#cases)
end

local function changes(client)
    local f,B,T=model(client)
    f.spells={f.first}
    f.row.numButtonsShowable=12
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local buttons=B.window.tartarus.clicks
    assert(buttons.click12.allowed and buttons.click12.displayed.slot==72)
    local b=buttons.click3
    b.scripts.OnEnter(b)
    swap(f)
    f.event("EDIT_MODE_LAYOUTS_UPDATED")
    f.flush()
    assert(b.displayed.slot~=f.target and b.allowed)
    click(b)
    assert(not B.Layout().links.click3 and B.status=="changedSlot")
    b.scripts.OnLeave(b)
    swap(f)
    B.RefreshMenu()
    swap(f)
    click(b)
    assert(not B.Layout().links.click3 and B.status=="changedSlot")
    swap(f)
    f.event("EDIT_MODE_LAYOUTS_UPDATED")
    for i=1,100 do f.event("ACTIONBAR_SLOT_CHANGED",11) end
    assert(#f.timers==1)
    f.flush()
    assert(b.displayed.slot==f.target)
    click(b)
    local slot=f.target
    B.Preview()
    swap(f)
    assert(not B.Confirm() and not B.state.managed[slot] and not T.Resolve("click3"))
    assert(B.Preview().issues[1].reason=="changedSlot" and not B.ClassProposal(1).entry)
    swap(f)
    -- On Forever the confirmed buff right of G may offer its own macro, never this slot.
    local function offered()
        local o=B.ClassProposal(1)
        return o.entry and o.slot==slot
    end
    for i=1,2 do
        if i==2 then B.Preview() assert(B.Confirm()) end
        f.bar[slot]={kind="item",id=4}
        f.event("ACTIONBAR_SLOT_CHANGED",i==1 and 0 or slot)
        f.flush()
        assert(B.state.protected[slot] and not b.allowed and not offered())
        f.bar[slot]=nil
        f.event("ACTIONBAR_SLOT_CHANGED",slot)
        f.flush()
        assert(not offered() and b.label=="3X")
        click(b)
        assert(B.state.protected[slot] and T.Resolve("click3")==slot)
        b.scripts.OnClick(b,"RightButton")
        assert(not B.state.protected[slot] and b.label=="3M")
    end
    click(b)
    assert(not T.Resolve("click3") and b.label=="3+" and #B.ClassSlots(false)==0)
    f.check(0,0)
    assert(f.writes==buffs(client))
end

local function automatic(client)
    if client=="Retail" then
        -- Manual client: no opt-in, linked positions stay empty until a class macro is confirmed.
        local f,B=model(client)
        f.link("click3") f.link("click6")
        f.spells={f.first}
        assert(#B.Preview().empty==2 and B.Confirm() and not B.SetAutomatic(true) and not B.SetClassAutomatic(true))
        f.transmit() f.flush()
        assert(f.writes==0 and not next(f.bar))
        f.check(0,0)
        -- Extra click slots fill from the right: click6 before click3.
        assert(B.ConfirmClass(B.ClassProposal(1)) and f.bar[f.cells[6].action].id==121 and not f.bar[f.target])
        f.check(0,1)
        return
    end
    local f,B,T=model(client)
    -- Extra click slots fill from the right: click6 first, then click3.
    local second=f.link("click3")
    local slot=f.link("click6")
    f.spells={f.first}
    f.transmit()
    f.flush()
    assert(f.writes==0 and not B.state.auto and not B.state.classAuto)
    assert(#B.Preview().empty==2 and B.Confirm() and B.SetAutomatic(true))
    f.transmit()
    f.flush()
    f.check(0,0)
    assert(B.SetClassAutomatic(true))
    f.combat=true
    f.transmit()
    f.flush()
    f.check(0,0)
    f.combat=false
    f.special="HasVehicleActionBar"
    f.event("PLAYER_REGEN_ENABLED")
    f.flush()
    f.check(0,0)
    f.special=nil
    f.event("UPDATE_VEHICLE_ACTIONBAR")
    f.flush()
    assert(f.writes==1+buffs(client) and f.bar[slot].id==121 and not f.bar[second])
    local original=f.list[1].body
    for i=1,4 do
        if client=="Forever" then
            f.spells[2]=spell(1460,"Arcane Intellect",2)
            assert(B.ClassChoices()[1].rank==1460)
        end
        f.spec=i%2==1 and f.nextSpec or (client=="Retail" and 268 or 1)
        f.transmit()
        f.event("PLAYER_SPECIALIZATION_CHANGED","player")
        f.event("PLAYER_TALENT_UPDATE")
        f.flush()
        assert(f.writes==1+buffs(client) and f.list[1].body==original)
    end
    f.check(0,1)
    local g,C=model(client,f)
    g.spells={g.second}
    g.event("PLAYER_ENTERING_WORLD")
    g.transmit()
    g.flush()
    assert(C.state.classAuto and g.bar[slot] and g.bar[second] and g.writes==1)
    assert(g.list[g.bar[slot].id-120].body==original and not C.state.protected[slot])
    assert(C.Undo() and not g.bar[second] and not C.state.classAuto and not C.state.auto)
    g.transmit()
    g.flush()
    assert(g.bar[slot] and not g.bar[second] and g.writes==2)
    g.check(0,1)
end

local function cancel(client)
    for _,mode in ipairs({"cancel","hidden","binding","manual","revoke","unmanaged","switch","off","moved"}) do
        local f,B,T=model(client)
        local slot=f.link("click3")
        f.grant()
        f.combat=true
        f.spells={f.first}
        f.transmit()
        f.flush()
        f.combat=false
        if mode=="cancel" then B.SetClassAutomatic(false)
        elseif mode=="hidden" then f.cells[5].hidden=true
        elseif mode=="binding" then f.keys[f.cells[5].bindingAction]="B" f.event("UPDATE_BINDINGS")
        elseif mode=="manual" then
            f.bar[slot]={kind="spell",id=777}
            f.event("ACTIONBAR_SLOT_CHANGED",slot)
            f.bar[slot]=nil
            assert(B.state.protected[slot])
        elseif mode=="revoke" then T.Calibrate("click3",true)
        elseif mode=="unmanaged" then B.state.managed[slot]=nil
        elseif mode=="switch" then T.Select(false)
        elseif mode=="off" then B.Enable(false)
        elseif mode=="moved" then swap(f) end
        f.event("PLAYER_REGEN_ENABLED")
        f.flush()
        assert(f.writes==0 and not next(f.bar),mode)
        f.check(0,0)
    end
end

local function races(client)
    for _,stage in ipairs({"create","pickup","denied","undo","foreign","copy","hotkey"}) do
        local f,B,T=model(client)
        local slot=f.link("click3")
        local b=f.cells[5]
        f.spells={f.first}
        local option=B.ClassProposal(1)
        if stage=="foreign" then
            f.list={entry(option.entry.name,"/say protected")}
            assert(not B.ConfirmClass(option))
            local new=B.ClassProposal(1)
            assert(new.entry.name~=option.entry.name and B.ConfirmClass(new))
            assert(f.list[1].body=="/say protected" and f.bar[slot].name==new.entry.name)
        elseif stage=="copy" then
            f.list={entry("Other",option.body)}
            assert(B.ClassProposal(1).reason=="present" and not B.ConfirmClass(option))
            f.check(0,0)
        elseif stage=="hotkey" then
            f.extra("SHIFT-1")
            local hot=B.ClassProposal(1,f.slot("SHIFT-1"))
            assert(B.ConfirmClass(hot))
            f.grant()
            f.flush()
            assert(not f.bar[slot] and f.writes==1)
        elseif stage=="undo" then
            assert(B.ConfirmClass(option))
            b.gamepad="PAD3"
            assert(not B.Undo() and f.bar[slot])
            b.gamepad=nil
            swap(f)
            T.Calibrate("click3")
            assert(B.Layout().links.click3 and B.state.managed[slot])
            assert(not B.Undo() and f.bar[slot])
            swap(f)
            assert(B.Undo() and not f.bar[slot])
        else
            if stage=="create" then f.afterCreate=function() b.hidden=true end
            elseif stage=="pickup" then f.afterPickup=function() b.gamepad="PAD3" end
            else f.rejectPlace=true end
            local ok,reason=B.ConfirmClass(option)
            assert(not ok and reason=="classUnplaced" and not f.cursor and not next(f.bar) and f.writes==0)
            local g,C=model(client,f)
            local retry=C.ClassProposal(1)
            assert(retry.id==121 and C.ConfirmClass(retry) and g.bar[slot] and #g.list==1)
            g.check(0,0)
        end
        f.check(0,stage=="copy" and 0 or 1)
    end
end

local function visibility(client)
    local f,B,T=model(client)
    local cells,slot=f.cells,f.target
    f.spells={f.first}
    cells[1].alpha=0
    B.Keypad=nil -- The older page with single slots. It drives the functions the keypad builds on.
    B.Open()
    local w=B.window
    local btn=w.tartarus.clicks.click3
    assert(btn.shown and not btn.allowed and btn.label=="3")
    cells[1].alpha=1
    f.flush()
    assert(btn.allowed and btn.displayed.slot==slot)
    click(btn)
    click(w.classMacros)
    local p=w.suggestions
    click(p.choices[1])
    assert(p.body.label~="")
    f.keys[cells[5].bindingAction]="C"
    f.event("UPDATE_BINDINGS")
    f.flush()
    assert(not btn.allowed and btn.label=="3X" and p.body.label=="" and p.status.label:find("Refresh"))
    click(p.create)
    f.keys[cells[5].bindingAction]=nil
    f.event("UPDATE_BINDINGS")
    f.flush()
    assert(btn.allowed and btn.label=="3M" and p.body.label=="")
    click(p.choices[1])
    f.combat=true
    f.event("PLAYER_REGEN_DISABLED")
    f.flush()
    assert(btn.shown and not btn.allowed and btn.label=="3" and p.body.label=="")
    f.combat=false
    f.event("PLAYER_REGEN_ENABLED")
    f.flush()
    assert(btn.allowed and T.Resolve("click3")==slot)
    p:Hide()
    local plan=B.Preview()
    assert(plan.empty[1]==slot and B.Confirm() and B.state.managed[slot].extra)
    click(btn)
    assert(not B.state.managed[slot] and not T.Resolve("click3"))
    click(btn)
    assert(not B.SetAutomatic(true) and not B.state.managed[slot])
    w:Hide()
    for i=1,100 do f.event("ACTIONBAR_SLOT_CHANGED",11) end
    assert(#f.timers==0 and f.writes==buffs(client))
    f.check(0,0)
end

for _,client in ipairs(ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}) do
    manual(client,false)
    manual(client,true)
    toggle(client)
    rejection(client)
    changes(client)
    automatic(client)
    cancel(client)
    races(client)
    visibility(client)
    print("Tartarus click slots: "..client.." pass")
end
