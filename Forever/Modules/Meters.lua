local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local L = NRF.L
local Style = NRF.Style.menu or NRF.Style
local Color = Style.Color
local look = Style.look
local M={windows={}, generation=0}
NRF.Meters=M
local ROWS=5
local function public(v) return not (issecretvalue and issecretvalue(v)) end
local function record(v) return public(v) and type(v)=="table" end
local function number(v) return public(v) and type(v)=="number" end
-- Geheime Zahlen unverändert an Widgets geben, nie in Lua vergleichen/rechnen.
local function widgetNumber(v)
    if public(v) and type(v)~="number" then return 0 end
    return v
end
local function setMeterValue(text,value,compactFormat,fullFormat)
    value=widgetNumber(value)
    if public(value) and type(AbbreviateLargeNumbers)=="function" then
        text:SetFormattedText(compactFormat,AbbreviateLargeNumbers(value))
    else
        text:SetFormattedText(fullFormat,value)
    end
end
local function report(message) if NRF.Message then NRF.Message(message) end end
local function nativeEnabled()
    if not C_CVar or type(C_CVar.GetCVarBool)~="function" then return nil end
    local ok,value=pcall(C_CVar.GetCVarBool,"damageMeterEnabled")
    if ok and public(value) and type(value)=="boolean" then return value end
end
local function available()
    return C_DamageMeter and type(C_DamageMeter.GetCombatSessionFromType)=="function"
        and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType
end
-- A native total, even if secret, can go straight to a font string. Otherwise only
-- add public amounts. Never turn a partial sum into a misleading group total.
local function summary(session)
    if not record(session) or not record(session.combatSources) then return end
    local sources=session.combatSources
    local count=#sources
    if not number(count) or count==0 then return end
    local amount=session.totalAmount
    if not public(amount) or number(amount) then return true,amount end
    local total=0
    for i=1,count do
        local source=sources[i]
        if not record(source) or not number(source.totalAmount) then return true end
        total=total+source.totalAmount
    end
    return true,total
end
function M.Clear(window,message)
    for _,row in ipairs(window.rows) do row:Hide() end
    window.note:SetText(message);window.note:Show()
end
function M.Paint(window,session)
    if not record(session) or not record(session.combatSources) then
        M.Clear(window,L["Daten derzeit nicht verfügbar"]);return
    end
    local sources=session.combatSources
    local count=#sources
    if not number(count) then M.Clear(window,L["Daten derzeit nicht verfügbar"]);return end
    window.offset=math.max(0,math.min(window.offset,math.max(0,count-ROWS)))
    if count==0 then M.Clear(window,L["Noch keine Kampfdaten"]);return end
    window.note:Hide()
    local maximum=widgetNumber(session.maxAmount)
    if number(maximum) and maximum<=0 then maximum=1 end
    for i,row in ipairs(window.rows) do
        local index=window.offset+i
        local source=sources[index]
        if record(source) then
            row:SetMinMaxValues(0,maximum)
            row:SetValue(widgetNumber(source.totalAmount))
            row.rank:SetText(index..".")
            -- Namen dürfen secret sein; keine Namensvergleiche, Verkettung oder Sortierung.
            row.name:SetText(source.name)
            setMeterValue(row.amount,source.totalAmount,"%s","%.0f")
            setMeterValue(row.rate,source.amountPerSecond,"%s/s","%.0f/s")
            local class=source.classFilename
            local color
            if public(class) and type(class)=="string" and RAID_CLASS_COLORS then color=RAID_CLASS_COLORS[class] end
            -- The Forever look shows the share as a thin line, so it takes the full colour.
            if look then color=public(class) and type(class)=="string" and look.Class[class] or color or {r=look.other[1],g=look.other[2],b=look.other[3]} end
            if color then row:SetStatusBarColor(color.r,color.g,color.b,look and 1 or .38)
            else row:SetStatusBarColor(Color.bronze[1],Color.bronze[2],Color.bronze[3],.38) end
            row:Show()
        else row:Hide() end
    end
end
-- What the meters did, for the character (meterLog), without names and values, nothing is sent (zentrale #80): why a line has nothing to
-- show in a fight, every click that opens or closes a window, and at the start of a fight whether Blizzard's own meter is on as well.
local function log(entry)
    if type(NRF.char)~="table" then return end
    local list=type(NRF.char.meterLog)=="table" and NRF.char.meterLog or {}
    NRF.char.meterLog=list
    entry.time=GetServerTime and GetServerTime() or nil
    list[#list+1]=entry
    while #list>30 do table.remove(list,1) end
end
local function note(w,index,why)
    if w.why==why then return end
    w.why=why
    if M.fighting then log({line=index,why=why}) end
end
local function shownNow()
    local parts={}
    for index,w in ipairs(M.windows) do parts[index]=w:IsShown() and "window" or w.summary:IsShown() and "line" or "off" end
    return table.concat(parts," ")
end
local function fightNote()
    local frame=DamageMeter -- Blizzard_DamageMeter
    local ok,shown=pcall(function() return frame and frame:IsShown() end)
    log({fight=shownNow(),blizzard=ok and public(shown) and tostring(shown) or "?",native=tostring(nativeEnabled())})
end
-- Only the player opens and closes a window, each one for itself, and the choice stays (zentrale #80).
local function open(index) return M.db.open[index]==true end
local function choose(index,value,by)
    M.db.open[index]=value or nil
    log({[value and "open" or "close"]=index,by=by})
end
-- Never in combat: the bag window hangs on the two places, so they keep still. The windows and lines are free frames.
function M.Place()
    local damage,healing=M.anchors and M.anchors[1],M.anchors and M.anchors[2]
    if not damage or not healing or InCombatLockdown() then return end
    local inset=Project.EdgeInset or function(usual) return usual end
    M.edge,M.lineEdge=inset(2),inset(36)
    healing:ClearAllPoints()
    healing:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-M.edge,47)
    damage:ClearAllPoints()
    damage:SetPoint("BOTTOMRIGHT",healing,"BOTTOMLEFT",-8,0)
    M.PlaceLines()
end
-- The line of damage moves beside an open healing window, so nothing lies on it.
function M.PlaceLines()
    for index,w in ipairs(M.windows) do
        local beside=index==1 and open(2)
        w.summary:ClearAllPoints()
        w.summary:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",beside and -((M.edge or 2)+268) or -(M.lineEdge or 36),54+(beside and 0 or index-1)*27)
    end
end
Project.PlaceMeters=M.Place
-- What the bag window stands on: the open windows, or the place of the two lines. That place counts as soon as the meters are on, so
-- the bag window does not jump when a fight fills them. It never hangs on a line itself: what carries item buttons can be locked in combat.
function Project.MeterTop()
    if not M.running or not M.windows[2] then return end
    if open(1) or open(2) then return M.anchors[2],"TOPRIGHT",0,8 end
    return UIParent,"BOTTOMRIGHT",-(M.lineEdge or 36),114
end
local function settle()
    local now=M.running and ((open(1) or open(2)) and "open" or "lines") or "off"
    if now==M.placed or InCombatLockdown() then return end
    M.placed=now
    if Project.RefreshBagAnchor then Project.RefreshBagAnchor() end
end
function M.Refresh()
    if not M.running then return end
    local api=available()
    local sessions={}
    local sessionType=api and (M.db.overall and Enum.DamageMeterSessionType.Overall or Enum.DamageMeterSessionType.Current)
    for i,w in ipairs(M.windows) do
        if api then
            local ok,data=pcall(C_DamageMeter.GetCombatSessionFromType,sessionType,w.kind)
            if ok and record(data) then sessions[i]=data end
        end
        local filled,total=summary(sessions[i])
        w.filled=filled
        note(w,i,filled and "shown" or not api and "api" or not sessions[i] and "nosession"
            or not record(sessions[i].combatSources) and "unreadable" or "empty")
        -- A new fight starts with an empty session. A line that was there, and both lines in a fight, stay and count from zero.
        w.kept=filled or M.fighting or w.kept
        if not filled then w.total:SetText(w.why=="empty" and "0" or "–") end
        if filled then
            if not public(total) or number(total) then
                setMeterValue(w.total,total,"%s","%.0f")
            else
                w.total:SetText("–") -- No sum from the client: the window behind the line has the rows.
            end
        end
    end
    M.PlaceLines()
    for i,w in ipairs(M.windows) do
        local wide=open(i)
        w.summary:SetShown(w.kept and not wide or false)
        if wide then
            w.segment:SetText(M.db.overall and L["Gesamt"] or L["Aktuell"])
            Style.Select(w.segment,M.db.overall)
            if api then M.Paint(w,sessions[i]) else M.Clear(w,L["Schadensdaten-API nicht verfügbar"]) end
            w:Show()
        else
            w:Hide()
        end
    end
    settle()
end
local function hideWindows()
    M.generation=M.generation+1
    M.running,M.queued=nil,nil
    for _,w in ipairs(M.windows) do
        w:Hide()
        w.summary:Hide()
    end
    if M.windows[2] then settle() end
end
function M.Schedule()
    if not M.running or M.queued then return end
    M.queued=true
    local generation=M.generation
    C_Timer.After(.2,function()
        if generation~=M.generation then return end
        M.queued=nil;M.Refresh()
    end)
end
local function chevron(button,direction)
    for index=1,2 do
        local side=index==1 and 1 or -1
        local edge=button:CreateTexture(nil,"ARTWORK")
        edge:SetColorTexture(unpack(Color.muted))
        edge:SetSize(7,1.5)
        edge:SetPoint("RIGHT",-6-side*2.25,0)
        edge:SetRotation(direction*side*math.pi/4)
    end
    local hover=button:CreateTexture(nil,"HIGHLIGHT")
    hover:SetAllPoints(button)
    hover:SetColorTexture(unpack(Color.highlight))
end
function M.Create()
    if M.windows[1] then return end
    local headerHeight = 27
    for index,title in ipairs({L["Schaden"],L["Heilung"]}) do
        -- The bag window anchors to these names, even while the meters are hidden.
        -- Keep their geometry fixed. Only our independent, non-secure widgets toggle.
        local anchor=CreateFrame("Frame","ForeverbuddyMeter"..index,UIParent)
        M.anchors=M.anchors or {}
        M.anchors[index]=anchor
        anchor:Hide()
        anchor:SetSize(260,headerHeight+ROWS*31+13)
        anchor:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",index==1 and -272 or -2,47)
        anchor:SetClampedToScreen(true)
        local w=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
        M.windows[index]=w;w:Hide();w:SetAllPoints(anchor);w:SetFrameStrata("MEDIUM")
        local line=CreateFrame("Button",nil,UIParent)
        w.summary=line
        line:Hide();line:SetSize(188,25);line:SetFrameStrata("MEDIUM")
        line:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-36,54+(index-1)*27)
        local label=Style.Text(line,"body",Color.gold)
        label:SetPoint("LEFT",6,0);label:SetWidth(76);label:SetWordWrap(false)
        label:SetJustifyH("LEFT");label:SetText(title)
        w.total=Style.Text(line,"body",Color.text)
        w.total:SetPoint("RIGHT",-21,0);w.total:SetWidth(82);w.total:SetWordWrap(false)
        w.total:SetJustifyH("RIGHT")
        if look then look.Ground(line,"Shade",look.shade,14,6) end
        chevron(line,1)
        line:SetScript("OnClick",function() choose(index,true,"click");M.Refresh() end)
        Style.Window(w,headerHeight)
        local collapse=CreateFrame("Button",nil,w)
        collapse:SetPoint("TOPLEFT",5,-2);collapse:SetHeight(22)
        w.title=Style.Text(collapse,"hud",Color.gold);w.title:SetPoint("LEFT",5,0);w.title:SetText(title)
        w.title:SetPoint("RIGHT",collapse,"RIGHT",-19,0);w.title:SetJustifyH("LEFT");w.title:SetWordWrap(false)
        chevron(collapse,-1)
        collapse:SetScript("OnClick",function() choose(index,false,"click");M.Refresh() end)
        w.collapse=collapse
        local switch=Style.Button(CreateFrame("Button",nil,w,"UIPanelButtonTemplate"))
        switch:SetSize(78,16);switch:SetPoint("TOPRIGHT",-6,-4);w.segment=switch
        local combat=Style.Button(CreateFrame("Button",nil,w,"UIPanelButtonTemplate"))
        combat:SetSize(58,16);combat:SetPoint("RIGHT",switch,"LEFT",-4,0);w.combat=combat
        collapse:SetPoint("TOPRIGHT",combat,"TOPLEFT",-4,2)
        if look then switch:SetHeight(21);switch:SetPoint("TOPRIGHT",-6,-2);combat:SetHeight(21) end
        combat:SetScript("OnClick",function() M.SetCombatOnly(not M.db.combatOnly) end)
        combat:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(L["Nur im Kampf"])
            GameTooltip:AddLine(L["Fenster nur im Kampf und kurz danach zeigen."],1,1,1,true)
            GameTooltip:AddLine(L["Klicken: umschalten (auch /nrf meter kampf)."],.7,.7,.7,true)
            GameTooltip:Show()
        end)
        combat:SetScript("OnLeave",function() GameTooltip:Hide() end)
        switch:SetScript("OnClick",function()
            M.db.overall=not M.db.overall
            for _,other in ipairs(M.windows) do other.offset=0 end
            M.Refresh()
        end)
        w.note=Style.Text(w,"hud",Color.muted);w.note:SetPoint("CENTER");w.note:SetWidth(240)
        w.note:SetJustifyH("CENTER")
        w.rows={};w.offset=0
        for i=1,ROWS do
            local row=CreateFrame("StatusBar",nil,w)
            -- Keep both meter rows inside the decorative window rim.
            row:SetSize(240,30);row:SetPoint("TOPLEFT",10,-headerHeight-2-(i-1)*31)
            Style.Bar(row)
            local background=row:CreateTexture(nil,"BACKGROUND")
            background:SetAllPoints(row);background:SetColorTexture(unpack(look and look.track or Color.inset))
            local line=Style.Divider(row)
            line:SetPoint("BOTTOMLEFT");line:SetPoint("BOTTOMRIGHT")
            row.rank=Style.Text(row,"hud",Color.gold);row.rank:SetPoint("LEFT",3,0);row.rank:SetWidth(20)
            row.name=Style.Text(row,"body");row.name:SetPoint("LEFT",24,0);row.name:SetWidth(112)
            row.name:SetJustifyH("LEFT");row.name:SetWordWrap(false)
            row.amount=Style.Text(row,"heading",Color.gold)
            row.amount:SetPoint("TOPRIGHT",-6,-1);row.amount:SetWidth(100);row.amount:SetJustifyH("RIGHT")
            row.rate=Style.Text(row,"small",Color.muted);row.rate:SetPoint("BOTTOMRIGHT",-6,2);row.rate:SetWidth(100);row.rate:SetJustifyH("RIGHT")
            if look then
                -- Name and values stand free over a thin line, like the units of the look. The room of a row stays the same.
                row:SetHeight(3);row:SetPoint("TOPLEFT",10,-headerHeight-2-(i-1)*31-25)
                line:Hide()
                row.rank:ClearAllPoints();row.rank:SetPoint("BOTTOMLEFT",row,"TOPLEFT",0,4)
                row.name:ClearAllPoints();row.name:SetPoint("BOTTOMLEFT",row,"TOPLEFT",22,3);row.name:SetWidth(104)
                row.rate:ClearAllPoints();row.rate:SetPoint("BOTTOMRIGHT",row,"TOPRIGHT",-52,3);row.rate:SetWidth(62)
                row.amount:ClearAllPoints();row.amount:SetPoint("BOTTOMRIGHT",row,"TOPRIGHT",0,3);row.amount:SetWidth(50)
                Style.Font(row.amount,"body","",look.ink)
            end
            row:Hide();w.rows[i]=row
        end
        w:EnableMouseWheel(true)
        w:SetScript("OnMouseWheel",function(_,delta)
            w.offset=math.max(0,w.offset-delta*3);M.Refresh()
        end)
    end
    M.Place()
    if Project.RefreshBagAnchor and not InCombatLockdown() then Project.RefreshBagAnchor() end
end
function M.SyncVisibility(silent)
    -- Keine CVar-Schreibzugriffe bei Login, Ereignissen oder gespeicherter Aktivierung.
    local active, native = M.db.active, nativeEnabled()
    local enable=active and native==false and available()
    -- Nur im Kampf: außerhalb nur kurz nach dem Kampf oder nach dem Umschalten zeigen.
    local wanted=not M.db.combatOnly or M.fighting or M.peek
    if enable then M.Create() end
    if enable and not wanted then
        hideWindows()
    elseif enable then
        M.running=true
        M.windows[1].kind=Enum.DamageMeterType.DamageDone
        M.windows[2].kind=Enum.DamageMeterType.HealingDone
        M.PaintCombatButtons()
        M.Schedule()
    else
        hideWindows()
        -- Hat der Benutzer Blizzards Anzeige wieder eingeschaltet, gilt das eigene
        -- Modul als aus. Sonst würde der nächste /nrf meter ausschalten statt einschalten.
        if active and native==true then
            M.db.active=false
            if not silent then report(L["Blizzards Anzeige ist wieder aktiv; /nrf meter schaltet sie erneut aus."]) end
        end
    end
end
-- The label names the current mode, so one click visibly changes it.
function M.PaintCombatButtons()
    for _,w in ipairs(M.windows) do
        if w.combat then
            w.combat:SetText(M.db.combatOnly and L["Nur Kampf"] or L["Immer"])
            -- Widen the button to its label (the text must not run over the border).
            local label=w.combat.GetFontString and w.combat:GetFontString()
            local width=label and label:GetStringWidth()
            if type(width)=="number" then w.combat:SetWidth(math.max(58,math.ceil(width)+18)) end
            Style.Select(w.combat,M.db.combatOnly)
        end
    end
end
function M.Peek()
    local token={}
    M.peek=token
    C_Timer.After(8,function()
        if M.peek~=token then return end
        M.peek=nil;M.SyncVisibility(true)
    end)
    M.SyncVisibility(true)
end
function M.SetCombatOnly(value)
    M.db.combatOnly=value and true or false
    report(M.db.combatOnly and L["Schaden und Heilung: nur im Kampf."] or L["Schaden und Heilung: immer sichtbar."])
    M.PaintCombatButtons()
    M.Peek()
end
function M.Toggle(args)
    local option=type(args)=="string" and args:lower():match("^%s*(%S+)") or nil
    if option=="details" then
        if not M.db.active then return end
        local all=not (open(1) or open(2))
        for index=1,2 do choose(index,all,"command") end
        if all and M.db.combatOnly and not M.fighting then M.Peek() end
        M.Refresh()
        return
    end
    if option=="kampf" or option=="combat" then M.SetCombatOnly(not M.db.combatOnly);return end
    if InCombatLockdown() then report(L["Bitte zum Umschalten das Kampfende abwarten."]);return end
    if not available() then report(L["Blizzards Schadensdaten-API ist nicht verfügbar."]);return end
    if not C_CVar or type(C_CVar.SetCVar)~="function" or nativeEnabled()==nil then
        report(L["Blizzard-Systemeinstellung nicht verfügbar."]);return
    end
    local target=not M.db.active
    -- Wie bei EUI: eigene Fenster, Blizzards Daten-API bleibt bei ausgeschalteter nativer UI nutzbar.
    -- Nur diese ausdrückliche Bedienung darf die native Anzeige ausschalten.
    local ok=pcall(C_CVar.SetCVar,"damageMeterEnabled","0")
    if not ok or nativeEnabled()~=false then report(L["Blizzard hat die Änderung nicht übernommen."]);return end
    M.db.active=target
    M.SyncVisibility()
    if target and M.db.combatOnly then M.Peek() end
    report(target and L["Schaden und Heilung eingeschaltet: unten rechts. Mausrad: weitere Spieler."]
        or L["Schaden und Heilung ausgeschaltet."])
end
local function anchorTooltipAboveMeters(tooltip)
    if Project.IsMenuTooltip and Project.IsMenuTooltip(tooltip) then return end
    if tooltip~=GameTooltip or not M.running or (NRFBagWindow and NRFBagWindow:IsShown()) then return end
    local window
    for i=2,1,-1 do
        local w=M.windows[i]
        if w:IsVisible() then window=w;break end
        if w.summary:IsVisible() then window=w.summary;break end
    end
    if not window then return end
    NRF.Foreign(tooltip, function(frame)
        if frame:GetAnchorType()~="ANCHOR_NONE" then return end
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMRIGHT",window,"TOPRIGHT",0,8)
    end)
end
function NRF.LoadMeters()
    if type(hooksecurefunc)=="function" and type(GameTooltip_SetDefaultAnchor)=="function" then
        hooksecurefunc("GameTooltip_SetDefaultAnchor",anchorTooltipAboveMeters)
    end
    M.db=NRF.db.meters;M.db.arrange=nil
    M.db.active=M.db.active==true
    M.db.overall=M.db.overall==true
    M.db.combatOnly=M.db.combatOnly==true
    M.db.open=type(M.db.open)=="table" and M.db.open or {}
    local combat=UnitAffectingCombat and UnitAffectingCombat("player")
    M.fighting=(public(combat) and combat) or InCombatLockdown()
    local e=CreateFrame("Frame");M.events=e
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","DAMAGE_METER_COMBAT_SESSION_UPDATED",
        "DAMAGE_METER_CURRENT_SESSION_UPDATED","DAMAGE_METER_RESET","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","CVAR_UPDATE"}) do e:RegisterEvent(event) end
    e:SetScript("OnEvent",function(_,event,name)
        if event=="PLAYER_ENTERING_WORLD" then M.SyncVisibility(true);M.Place()
        elseif event=="PLAYER_REGEN_DISABLED" then
            M.fighting=true;M.peek=nil
            if M.db.combatOnly then M.SyncVisibility(true) else M.Schedule() end
            if M.db.active then C_Timer.After(1,fightNote) end
        elseif event=="PLAYER_REGEN_ENABLED" then
            M.fighting=false
            if M.db.combatOnly and M.db.active then M.Peek() else M.Schedule() end
        elseif event=="CVAR_UPDATE" then
            if public(name) and name=="damageMeterEnabled" then M.SyncVisibility() end
        else
            if event=="DAMAGE_METER_CURRENT_SESSION_UPDATED" or event=="DAMAGE_METER_RESET" then
                for _,w in ipairs(M.windows) do
                    w.offset=0
                    if event=="DAMAGE_METER_RESET" then w.kept=nil end
                end
            end
            M.Schedule()
        end
    end)
    SlashCmdList.NRFMETERS=M.Toggle
end
end)
