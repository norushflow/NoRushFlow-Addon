-- Exercise login, /nrf setup and the UI options without ever running setup.
local run,widget,interface=...
local total=0
local function probe(locale, m, q, conflict)
    local settings={minimapBar=m,questSpace=q,auroraVariant="unchanged"}
    local env,ns,_,timers,project,listeners=run(interface,{locale=locale,active={HidingBar=conflict},
        storage={NoRushFlowDB={Retail={ui=settings}}}})
    local ui,menu=ns.UI,ns.NRF
    local created={}
    local function frame(kind,name,parent)
        local w=widget(kind)
        w.parent=parent
        if name then env[name]=w end
        created[#created+1]=w
        function w:CreateFontString()return frame("FontString",nil,self) end
        function w:SetChecked(v)self.checked=v==true end
        function w:GetChecked()return self.checked end
        function w:SetSize(x,y)self.width,self.height=x,y end
        function w:SetHeight(v)self.height=v end
        function w:SetEnabled(v)self.enabled=v end
        function w:SetPoint(...)self.point={...} end
        return w
    end
    env.CreateFrame,env.CreateFont=frame,function()return widget("Font")end
    env.UIParent,env.UISpecialFrames=widget("Frame"),{}
    local denied, combat=0,false
    local function deny() denied=denied+1;error("unexpected side effect") end
    ui.ApplySetupLayout,ui.EnableEditLayout,env.ReloadUI=deny,deny,deny
    env.EditMacro,env.CreateMacro,env.PlaceAction,env.SetCVar=deny,deny,deny,deny
    env.SetOverrideBindingClick,env.ClearOverrideBindings=deny,deny
    env.GetPhysicalScreenSize=function()return 2560,1440 end
    env.InCombatLockdown=function()return combat end
    env.C_EditMode={GetLayouts=function()return {activeLayout=3,layouts={{layoutName="NoRushFlow"}}} end,
        SaveLayouts=deny,SetActiveLayout=deny}
    env.C_Timer.After=function(_,cb)cb()end
    local function show(event)
        local n=0
        for _,w in ipairs(listeners)do
            if w.handler and w.events[event] and debug.getinfo(w.handler,"S").source:find("Retail/Modules/Setup/Welcome.lua",1,true) then
                w.handler(w,event)
                n=n+1
            end
        end
        assert(n==1)
    end
    local function check()
        assert(settings.minimapBar==m and settings.questSpace==q and settings.auroraVariant=="unchanged")
        assert(ui.QuestSpace.IsEnabled()==(q~=false))
        assert(ui.MinimapBar.IsEnabled()==(m~=false and not conflict))
        assert(denied==0)
    end
    check()
    combat=true
    show("PLAYER_LOGIN")
    assert(not ui.welcome)
    combat=false
    show("PLAYER_REGEN_ENABLED")
    local w=assert(ui.welcome)
    assert(w.shown and w.flow.Step()=="welcome")
    local function said(text)
        for _,v in ipairs(created)do if v.parent==w and v.shown and v.label==text then return true end end
    end
    for _,v in ipairs(created)do
        assert(v.parent~=w or v.label~=ui.L["Design"] and v.label~=ui.L["Leertaste bestätigt Quest- und Gesprächsfenster"])
    end
    -- Through every page without the main button: nothing is applied.
    for _=1,4 do if not w.flow.Next() then assert(w.flow.Skip()) end end
    assert(w.flow.Step()=="done" and w.flow.State("layout")=="skipped" and w.flow.State("clear")=="skipped" and w.flow.State("bars")=="skipped")
    check()
    w.closeButton.scripts.OnClick()
    show("PLAYER_LOGIN")
    assert(not w.shown)
    env.GetPhysicalScreenSize=function()return 555,333 end
    env.SlashCmdList.NORUSHFLOW("setup")
    assert(w.shown and w.flow.Step()=="welcome")
    w.flow.Next() w.flow.Skip()
    assert(w.flow.Step()=="layout" and said((ui.L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]:gsub("^%s+",""))))
    check()
    w:Hide()
    env.GetPhysicalScreenSize=function()return 3440,1440 end
    menu.Toggle()
    menu.panel.SelectTab("ui")
    local section
    for _,v in ipairs(created)do if v.minimapBar and v.questSpace then section=v end end
    assert(section and section.minimapBar.checked==(m~=false and not conflict))
    assert(section.questSpace.checked==(q~=false) and section.extraHeight>0)
    check()
    local function choose(key,value)
        local b=section[key]
        b:SetChecked(value)
        b.scripts.OnClick(b)
        assert(settings[key]==value and denied==0)
    end
    if conflict then assert(section.minimapBar.enabled==false)
    else choose("minimapBar",m==false) end
    choose("questSpace",q==false)
    assert(ui.QuestSpace.IsEnabled()==(q==false) and settings.auroraVariant=="unchanged")
    if conflict then assert(settings.minimapBar==m) else assert(ui.MinimapBar.IsEnabled()==(m==false)) end
    total=total+1
end
for _,lang in ipairs({"enUS","deDE","enGB","esES","esMX","frFR","itIT","ptBR","ruRU","koKR","zhCN","zhTW"})do
    probe(lang,nil,nil,false)
    probe(lang,false,true,false)
    probe(lang,true,false,false)
    probe(lang,true,true,true)
end
print("PASS",interface,total,"welcome / setup / UI states: defaults, prior settings, conflict, combat, pages, no application")
