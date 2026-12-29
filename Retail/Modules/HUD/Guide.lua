local _, Project = ...
Project.Register("Retail", "UI", function(_, UI, config)
local Viewer = Project.RetailGuideViewer
local Card, Arrow = Project.GuideCard, Project.GuideArrow
local K, Style = UI.Kompakt, UI.Style
local settings, colors = config.account.ui, Style.Color
local card, back, events, view, lease
local mode, reason, collapsed = "compact", "init", false
local busy, recovering, failed, elapsed = false, false, false, 0
local refresh, navigate
-- Allow up to two ordinary polls for a replacement row. Events cannot
-- restart this deadline; an unsupported or interactive step never waits.
local clock, pendingSince = 0, nil
local REBUILD_LIMIT = .75
local function tr(de, en) return GetLocale()=="deDE" and de or Project.Inline(de,en) end
-- Off by its own switch, or because the player chose another guide (GuideChoice.lua).
local function chosen()
    local choice = Project.GuideChoice
    return not choice or choice.UsesZygor()
end
local function wanted() return settings.compactGuide ~= false and chosen() end
local function locked() return busy or InCombatLockdown() end

local function switch(nextMode)
    if locked() or not wanted() then return end
    mode = nextMode
    refresh()
end

local function click(b, fn)
    b:SetScript("OnClick",function(_, mouse) if not locked() then fn(mouse) end end)
end
local function build()
    if card then return end
    local f = CreateFrame("Frame","NoRushFlowRetailGuide",UIParent)
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f.shade = Card.Surface(f)
    Card.Head(f)
    click(f.prev,function(mouse) navigate("PrevButton",mouse) end)
    click(f.next,function(mouse) navigate("NextButton",mouse) end)
    click(f.fold,function() collapsed=not collapsed; refresh() end)
    click(f.quests,function() switch("quests") end)
    click(f.details,function() switch("details") end)
    local body = CreateFrame("Button",nil,f)
    body:SetPoint("TOPLEFT",0,-Card.HEAD)
    body:SetPoint("BOTTOMRIGHT",0,0)
    body:RegisterForClicks("LeftButtonUp","RightButtonUp")
    body:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" or IsShiftKeyDown() then switch("details") else switch("quests") end
    end)
    body:SetScript("OnEnter",function(self)
        if locked() or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(Card.Hint())
        GameTooltip:Show()
    end)
    local function leave(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end
    body:SetScript("OnLeave",leave)
    body:SetScript("OnHide",leave)
    f.body = body
    f.title = Style.Text(body,"heading",colors.text)
    f.detail = Style.Text(body,"body",colors.muted)
    K.Font(f.title,K.Size("header"),"",colors.text)
    K.Font(f.detail,K.Size("tracker"),"",colors.muted)
    for _, line in ipairs({f.title,f.detail}) do
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
    end
    function f.Choose(entry)
        if locked() or not view or pendingSince then return end
        pcall(Project.GuideGoals.Run,view.viewer,entry)
        refresh()
    end
    -- Below the surface, so it never covers an arrow that stands under the text.
    f.notice = Card.Text(f,12,colors.warning)
    f.notice:SetPoint("TOP",f.shade,"BOTTOM",0,-3)
    f.notice:SetText(tr("Kampf · letzter Stand","Combat · last update"))
    f.notice:Hide()
    f.noticePlate = f:CreateTexture(nil,"BACKGROUND")
    f.noticePlate:SetPoint("TOPLEFT",f.notice,"TOPLEFT",-4,1)
    f.noticePlate:SetPoint("BOTTOMRIGHT",f.notice,"BOTTOMRIGHT",4,-1)
    f.noticePlate:SetColorTexture((unpack or table.unpack)(Card.FILL))
    f.noticePlate:Hide()
    back = Card.Back("NoRushFlowRetailGuideBack")
    click(back,function() switch("compact") end)
    card = f
end

local function draw(v)
    local f = card
    -- Forever arrangement: the card is wider than the tracker and shares its left edge with it and the micro menu.
    local side = UI.LookPlaced and UI.LookPlaced() and "TOPLEFT" or "TOPRIGHT"
    if not view or v.tracker ~= view.tracker or not f:IsShown() or f.side ~= side then
        f.side = side
        f:ClearAllPoints()
        f:SetPoint(side,v.tracker,side,0,0)
    end
    -- Zygor's buttons get the row right below the head, also while the text is folded. Text below it can change
    -- its length without moving them.
    v.row = Project.GuideBar.Row(v.viewer,v.width-10,f:GetEffectiveScale())
    v.collapsed = collapsed
    Card.Fill(f,v)
    f.body:SetShown(not collapsed)
    f.number:SetText(v.number)
    Card.Enable(f.prev,v.back)
    Card.Enable(f.next,v.forward)
    Card.Enable(f.quests,lease.hadTracker)
    f.notice:Hide()
    f.noticePlate:Hide()
    f:Show()
    if not f:IsVisible() then error("host") end
end

-- The lowest visible part of the tracker (its frame is much higher than its content) and how far that part is indented.
local function lowest(tracker)
    local last, bottom, left = nil, nil, tracker:GetLeft()
    local parts = {tracker.Header}
    for _, module in pairs(tracker.modules or {}) do parts[#parts+1] = module end
    for _, part in ipairs(parts) do
        if type(part) == "table" and part.GetBottom and part:IsVisible() and part:GetHeight() > 1 then
            local y = part:GetBottom()
            if y and (not bottom or y < bottom) then last, bottom = part, y end
        end
    end
    return last, last and (left or 0) - (last:GetLeft() or left or 0) or 0
end

local function returnButton(tracker)
    if UI.LookPlaced and UI.LookPlaced() then
        -- Below the last block, on the same left edge as in Forever.
        local ok, part, shift = pcall(lowest,tracker)
        if not ok or not part then part, shift = tracker.Header or tracker, 0 end
        if back.target ~= part or math.abs((back.shift or 0)-shift) > .5 then
            back:ClearAllPoints()
            back:SetPoint("TOPLEFT",part,"BOTTOMLEFT",shift,-10)
            back.target, back.shift = part, shift
        end
    elseif not back:IsShown() or back.target ~= tracker then
        -- Leave the existing queue eye at the tracker's upper left free.
        back:ClearAllPoints()
        back:SetPoint("TOPRIGHT",tracker,"TOPLEFT",-8,-50)
        back.target = tracker
    end
    back:Show()
    if not back:IsVisible() then error("return") end
end

local function changed() if lease then lease.dirty = true else elapsed = 1 end end
local function release()
    pcall(Project.GuideBar.Release)
    pcall(Arrow.Release)
    if not Viewer.Restore(lease) then
        recovering, reason = true, "restore"
        return false
    end
    recovering, lease = false, nil
    return true
end
local function original(why)
    if not release() then return end
    mode, reason, view, pendingSince = "compact", why, nil, nil
    if card then
        card:Hide()
        card.title:SetText("")
        card.detail:SetText("")
        back:Hide()
    end
end
local function update()
    if recovering then return original("restore") end
    if settings.compactGuide == false or settings.enabled == false then return original("off") end
    if not chosen() then return original("other") end
    if failed then return original("api") end
    if not Viewer.Supported() then return original("init") end
    if EditModeManagerFrame and EditModeManagerFrame:IsShown() then return original("editor") end
    if mode=="details" and view then
        -- Do not immediately recapture the viewer while choosing a guide.
        if not release() then return end
        if _G.ZGV ~= view.viewer or view.frame ~= view.viewer.Frame or not view.frame:IsShown()
            or view.tracker ~= _G.ObjectiveTrackerFrame then return original("viewer") end
        returnButton(view.tracker)
        card:Hide()
        reason, pendingSince = mode, nil
        return
    end
    local quests = mode=="quests"
    local v, why, host = Viewer.Inspect()
    local waiting = false
    if why=="pending" and lease and view and host and Viewer.SameHost(lease,host)
        and ((lease.quests and host.tracker:IsVisible() and back:IsVisible())
            or (not lease.quests and card:IsVisible())) then
        pendingSince = pendingSince or clock
        if clock-pendingSince < REBUILD_LIMIT then v, waiting = view, true end
    end
    if not v then return original(why=="pending" and "viewer" or why) end
    if not waiting then pendingSince = nil end
    build()
    local current = waiting and host or v
    if lease and not Viewer.SameHost(lease,current) and not release() then return end
    if lease then lease = Viewer.Reconcile(lease,current)
    else lease = Viewer.Prepare(current,quests) end
    if quests and not lease.hadTracker then return original("tracker") end
    Viewer.SetQuests(lease, quests)
    -- Host first. If its creation or painting fails, neither native surface
    -- has been suppressed; if the fold fails, restore every changed widget.
    if quests then
        returnButton(v.tracker)
        if not v.tracker:IsVisible() then return original("tracker") end
    else
        draw(v)
        if waiting then
            card.number:SetText("…")
            Card.Enable(card.prev,false)
            Card.Enable(card.next,false)
        end
    end
    Viewer.Fold(lease)
    if quests then card:Hide() else back:Hide() end
    -- The optional bar and arrow must never take the card down.
    if quests then
        pcall(Project.GuideBar.Release)
        pcall(Arrow.Release)
    else
        pcall(Project.GuideBar.Place, v.viewer, card, 5, Card.HEAD, changed)
        if not pcall(Arrow.Place, v.viewer, card) then pcall(Arrow.Release) end
    end
    view, reason = v, waiting and "pending" or mode
end

local function tick(_,dt)
    clock, elapsed = clock + dt, elapsed + dt
    if elapsed >= .35 or (lease and lease.dirty and not InCombatLockdown())
        or (pendingSince and clock-pendingSince >= REBUILD_LIMIT and not InCombatLockdown()) then
        elapsed = 0
        refresh()
    end
end
local function watch()
    -- No active poll with the viewer absent, disabled or unsupported.
    local ok, supported = pcall(Viewer.Supported)
    local active = lease or (not failed and wanted() and settings.enabled ~= false and ok and supported)
    if events and events.polling ~= not not active then
        events.polling = not not active
        events:SetScript("OnUpdate",active and tick or nil)
    end
end
refresh = function()
    if busy then return end
    if InCombatLockdown() then
        -- Keep the last usable card visible; never touch native frames in combat.
        if card and card:IsShown() then card.noticePlate:Show(); card.notice:Show() end
        return
    end
    busy = true
    pcall(Arrow.Skin, _G.ZGV, wanted() and settings.enabled ~= false)
    local ok = pcall(update)
    if not ok then
        -- A throwing UI hook can fail after changing state. Keep a pending
        -- restore for the next safe event instead of discarding its record.
        -- A permanent refusal must not cause a fold/unfold loop. A failed
        -- change waits for an explicit retry; pending restore still runs.
        failed = lease ~= nil
        if not pcall(original,"api") then recovering,reason=true,"restore" end
    end
    busy = false
    watch()
end

navigate = function(key,mouse)
    if locked() or mode~="compact" or not view or not lease or recovering or pendingSince then return end
    busy = true
    local ok = pcall(Viewer.Navigate,view,key,mouse)
    busy = false
    if not ok then
        failed=true
        if not pcall(original,"api") then recovering=true end
        watch()
        return
    end
    refresh()
end

function UI.SetGuideMode(enabled)
    if locked() then
        UI.Message(UI.L["Bitte nach dem Kampf erneut versuchen."])
        return false
    end
    settings.compactGuide = enabled == true
    if enabled and not chosen() then Project.GuideChoice.Set("zygor") end
    failed, mode = false, "compact"
    if events then refresh() end
    return true
end
Project.SetRetailGuide = UI.SetGuideMode
function UI.ToggleGuide()
    if locked() then return end
    if not chosen() then return UI.Message(UI.GuideStatus()) end
    failed = false
    if settings.compactGuide == false then UI.SetGuideMode(true)
    elseif view then switch(mode=="compact" and "details" or "compact")
    elseif events then refresh() end
end
function UI.ToggleGuideQuests()
    if view then switch(mode=="compact" and "quests" or "compact") end
end
function UI.GuideStatus()
    local labels = {
        init=tr("kein kompatibler Viewer","no compatible viewer"), off=tr("aus","off"),
        other=tr("anderer Guide gewählt","another guide chosen"),
        pending=tr("Schritt wird aktualisiert","updating step"),
        viewer=tr("Originalfenster","original window"), action=tr("Schritt im Original","step in viewer"),
        editor=tr("Bearbeitung","editing"), tracker=tr("Tracker nicht verfügbar","tracker unavailable"),
        compact=tr("im Questtracker","in quest tracker"), details=tr("Details","details"), quests=tr("Quests","quests"),
        api=tr("Original · Oberfläche nicht kompatibel","original · incompatible UI"),
        restore=tr("Wiederherstellung ausstehend","restoration pending"),
    }
    return "Zygor · "..(labels[reason] or labels.init)
end
function UI.StartGuide()
    if events then return end
    events = CreateFrame("Frame")
    if Project.GuideChoice then Project.GuideChoice.OnChange(function() failed = false; refresh() end) end
    for _, name in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
        "DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","QUEST_WATCH_UPDATE","PLAYER_LOGOUT"}) do events:RegisterEvent(name) end
    events:SetScript("OnEvent",function(_,event,name)
        if event=="PLAYER_LOGOUT" then
            if not locked() then pcall(original,"off") end
            events:SetScript("OnUpdate",nil)
        elseif event~="ADDON_LOADED" or name==Viewer.name or name=="Blizzard_ObjectiveTracker" then
            refresh()
        end
    end)
    refresh()
end
end)
