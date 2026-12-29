local _, Project = ...
-- Zygor chooses the current step and route. No guide files or saved data are read.
Project.Register("Forever", "UI", function(_, UI, config)
local Style, settings = Project.GuideStyle, config.account.ui
local color = Style.Color
local viewerName = "ZygorGuidesViewerForever"
local Card, Goals, Bar, Arrow = Project.GuideCard, Project.GuideGoals, Project.GuideBar, Project.GuideArrow
local WIDTH, LEFT, TOP = 330, UI.AXIS or 36, -68
local diagnostic = "start"
local controls = {"TitleBar", "MenuSettingsButton", "TabContainer", "Toolbar", "ProgressBar", "Scroll"}
local resizers = {"ResizerLeft", "ResizerRight", "ResizerBottom", "ResizerBottomLeft", "ResizerBottomRight"}
local observed = setmetatable({}, {__mode="k"})
local button, back, nav, expanded, collapsed, events, busy, pending, editor
local owner, hidden, dimmed, input, faded
local refresh
-- What the card shows: v, step, pause, actions, travel, objective. Nil while the original or nothing is shown.
local active
-- Zygor rebuilds its rows after a step change. Keep the card that long instead of flashing the window.
local clock, waitingSince, REBUILD_LIMIT = 0, nil, .75

-- Off by its own switch, or because the player chose another guide (GuideChoice.lua).
local function chosen()
    local choice = Project.GuideChoice
    return not choice or choice.UsesZygor()
end
local function wanted() return settings.compactGuide ~= false and chosen() end

local function safe(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    if not UI.Public(forbidden) or forbidden then return false end
    local protected = f.IsProtected and f:IsProtected()
    return UI.Public(protected) and not protected
end

-- The guide can pair a passive "use" with a separate arrival condition.
-- A hidden viewer stops rendering rows, so use only its current live goals.
local function hearthGoal(z)
    local step = z.CurrentGuide and z.CurrentStep
    if not step or step.score or (z.loading and z.loading ~= "") then return end
    local hearth, arrival
    for _, goal in ipairs(step.goals or {}) do
        if goal.action == "hearth" or (goal.action == "use" and goal.itemid == 6948) then
            if not goal.script and not goal.macrosrc and not goal.hidden and goal.status ~= "hidden" and goal.status ~= "complete" then
                hearth = goal
            end
        elseif goal.condition_complete and (goal.action == "complete" or goal.action == "text") then
            arrival = goal
        end
    end
    if not hearth or (arrival and arrival.status == "complete") then return end
    -- Zygor stops updating the step's cached status with its window closed.
    -- Ask only about the destination, never advance or reopen the viewer.
    local target = arrival or hearth
    if not z.Frame:IsVisible() and not InCombatLockdown() and target.GetStatus then
        local status = target:GetStatus()
        if status == "complete" or status == "hidden" then return end
    end
    return hearth
end

-- The line on top of the card: the routed objective, then the first task, then the item, person, place or note.
local rank = {use=2, useany=2, hearth=2, talk=3, ["from"]=3, ["goto"]=4, travel=4, arrive=4, info=5}
local function headline(list, target)
    local best, value
    for _, entry in ipairs(list) do
        local goal = entry.goal
        if goal and not entry.done and not entry.click then
            local r = rank[goal.action] or goal == target and 0 or 1
            if not value or r < value then best, value = entry, r end
        end
    end
    return best, best and value < 2 and best.goal or nil
end

-- The rendered current step: text for the card, the objective on top and what stands in the row of buttons.
local function current(z, frame, hearth)
    local profile = z.db and z.db.profile
    if not profile or (z.loading and z.loading ~= "") or z.framemoving or profile.enable_viewer == false then
        diagnostic = "pause"
        return
    end
    -- The route is not read in combat. Keep following the objective chosen before.
    local target = UI.GuideDestination(z) or (UI.GuideLocked() and active and active.objective) or nil
    local list, why = Goals.Read(z, frame, WIDTH-20)
    if not list then
        diagnostic = why == "private" and "action" or "step"
        return
    end
    local top, objective = headline(list, target)
    return Goals.Compose(list, top), objective, hearth and "hearth" or Bar.Buttons(z) and "item" or nil
end

local function restore(special)
    if not owner then return end
    -- Restore only surfaces this adapter took. On a special screen the add-on
    -- has already selected a different set of buttons, so respect that choice.
    for f, key in pairs(hidden) do
        if safe(f) and not f:IsShown() and (not special or key == "TitleBar" or key == "resize") then
            if key ~= "ProgressBar" or not (_G.ZGV and ZGV.db and ZGV.db.profile.progress == false) then f:Show() end
        end
    end
    -- The surfaces themselves become opaque again in every case, also on a special screen.
    for f, alpha in pairs(faded) do
        -- Only runs outside combat. A surface that became protected meanwhile must not stay invisible.
        if UI.Public(f:IsForbidden()) and not f:IsForbidden() and f:GetAlpha() == 0 then f:SetAlpha(alpha) end
    end
    for region, alpha in pairs(dimmed) do
        if safe(region) and region:GetAlpha() == 0 then region:SetAlpha(alpha) end
    end
    for f, previous in pairs(input) do
        if safe(f) then
            local profile = _G.ZGV and ZGV.db and ZGV.db.profile
            if previous.mouse and not (previous.lock and profile and profile.windowlocked) then
                f:EnableMouse(true)
            end
            if previous.wheel then f:EnableMouseWheel(true) end
        end
    end
    owner, hidden, dimmed, input, faded = nil, nil, nil, nil, nil
end

local function release(f, lock)
    local state = input[f]
    if f:IsMouseEnabled() then
        state = state or {}
        state.mouse, state.lock = true, lock
        f:EnableMouse(false)
    end
    if f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() then
        state = state or {}
        state.wheel = true
        f:EnableMouseWheel(false)
    end
    input[f] = state
end

-- Rows and buttons of a surface that is only transparent would still take clicks meant for the world.
local function releaseChildren(f)
    if not f.GetChildren then return end
    for _, child in ipairs({f:GetChildren()}) do
        if safe(child) then release(child) releaseChildren(child) end
    end
end

-- In combat Zygor shows its surfaces again with every quest progress (DoUpdateFrame, ShowSpecialState) and nothing
-- may be written to them then. So they already get transparent and click-through while they are folded.
local function suppress(f, key)
    if f:GetAlpha() > 0 then
        faded[f] = f:GetAlpha()
        f:SetAlpha(0)
    end
    release(f, true)
    releaseChildren(f)
    if f:IsShown() then
        hidden[f] = key
        f:Hide()
    end
end

-- The viewer and its parent must remain shown: Zygor uses visibility to
-- advance steps. Its border is also the parent of the guide controls.
local function fold(frame)
    local c, border = frame.Controls, frame.Border
    if not safe(frame) or not safe(border) or not safe(border.Back) then return false end
    for _, key in ipairs(controls) do if not safe(c[key]) then return false end end
    for _, key in ipairs(resizers) do if frame[key] and not safe(frame[key]) then return false end end
    if not owner then owner, hidden, dimmed, input, faded = frame, {}, {}, {}, {} end
    release(frame)
    release(border, true)
    -- Zygor sets the alpha of the border and of the step flash itself, so their textures get transparent instead.
    for _, f in ipairs({border, frame.ThinFlash and safe(frame.ThinFlash) and frame.ThinFlash or nil}) do
        for _, region in ipairs({f:GetRegions()}) do
            if region:IsObjectType("Texture") and safe(region) and region:GetAlpha() > 0 then
                dimmed[region] = region:GetAlpha()
                region:SetAlpha(0)
            end
        end
    end
    for _, key in ipairs(controls) do suppress(c[key], key) end
    for _, key in ipairs(resizers) do if frame[key] then suppress(frame[key], "resize") end end
    suppress(border.Back, "Back")
    if frame.ThinFlash and safe(frame.ThinFlash) and frame.ThinFlash:IsShown() then frame.ThinFlash:Hide() end
    return true
end

local function tooltip(b, text)
    b:SetScript("OnEnter", function()
        local value = text()
        if not value or not GameTooltip or UI.GuideLocked() then return end
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(value)
        GameTooltip:Show()
    end)
    local function leave() if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end end
    b:SetScript("OnLeave", leave)
    b:SetScript("OnHide", leave)
end

local wire
local function makeButton()
    local b = CreateFrame("Button", "NoRushFlowForeverGuide", UIParent)
    b:Hide()
    b:SetClampedToScreen(true)
    b:SetFrameStrata("MEDIUM")
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", LEFT, TOP)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b.shade = Card.Surface(b)
    Card.Head(b, {"NoRushFlowForeverPrevButton", "NoRushFlowForeverNextButton"})
    wire(b)
    b.title = Style.Text(b, 19, color.text)
    b.detail = Style.Text(b, 15, color.muted)
    for _, line in ipairs({b.title, b.detail}) do
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
    end
    b.details:SetScript("OnClick", function() UI.ToggleGuide() end)
    b.quests:SetScript("OnClick", function() UI.ToggleGuideQuests() end)
    b.fold:SetScript("OnClick", function()
        if UI.GuideLocked() then return end
        collapsed = not collapsed
        refresh()
    end)
    function b.Choose(entry)
        if UI.GuideLocked() or busy or waitingSince then return end
        pcall(Goals.Run, _G.ZGV, entry)
        refresh()
    end
    tooltip(b, Card.Hint)
    b:SetScript("OnClick", function(_,mouse)
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
        if mouse=="LeftButton" and not (IsShiftKeyDown and IsShiftKeyDown()) then UI.ToggleGuideQuests()
        else UI.ToggleGuide() end
    end)
    return b
end

-- Zygor's own window is open: the way back stands right at it.
local function placeBack()
    if not back then
        back = Card.Back("NoRushFlowForeverGuideBack")
        back:SetScript("OnClick", function() UI.ToggleGuide() end)
    end
    local viewer = _G.ZGV.Frame
    local top = viewer:GetTop()
    local room = top and UIParent:GetHeight()*UIParent:GetEffectiveScale()-top*viewer:GetEffectiveScale()
    local above = not room or room >= 34*back:GetEffectiveScale()
    back:SetFrameStrata("HIGH")
    back:ClearAllPoints()
    back:SetPoint(above and "BOTTOMLEFT" or "TOPLEFT", viewer, above and "TOPLEFT" or "BOTTOMLEFT", 0, above and 5 or -5)
    back:Show()
end

-- Text, row of buttons and arrow. In combat only the text of our own card changes.
local function place(b, v, actions, travel)
    local locked, row = UI.GuideLocked(), 0
    if locked then row = Bar.Docked()
    elseif UI.guideQuests then actions = nil
    elseif actions == "item" then row = Bar.Row(_G.ZGV, WIDTH-10, b:GetEffectiveScale())
    -- The native travel button already covers this exact action.
    elseif actions == "hearth" and not travel then row = 46 end
    Card.Fill(b, {width=WIDTH, title=v.title, detail=v.detail, clicks=v.clicks, row=row, collapsed=collapsed})
    if locked then return end
    if actions == "item" then Bar.Place(_G.ZGV, b, 5, Card.HEAD)
    elseif actions == "hearth" and not travel then
        UI.PositionHearth(LEFT+10, TOP-Card.HEAD-23, b:GetFrameLevel()+10)
    else UI.PositionHearth() end
end

local function dockArrow()
    if UI.guideQuests or not pcall(Arrow.Place, _G.ZGV, button) then pcall(Arrow.Release) end
end

local function closeQuests()
    if not UI.guideQuests then return end
    UI.guideQuests = false
    UI.ShowQuestSummary(false)
end

local function openViewer()
    local z = _G.ZGV
    if not z or z.name ~= viewerName or not z.IsForever or not safe(z.Frame) then return end
    local profile = z.db and z.db.profile
    if not z.Frame:IsShown() or (profile and profile.enable_viewer == false) then
        if not z.SetVisible or not pcall(z.SetVisible,z,nil,true) then return end
    end
    return z.Frame:IsShown()
end

-- Mirror Zygor's own navigation without moving its toolbar.
local function stepControl(z, key)
    if not z or not z.CurrentGuide or not z.CurrentStep or z.CurrentStep.score
        or (z.loading and z.loading ~= "") or not safe(z.Frame) then return end
    local frame = z.Frame
    local control = frame.Controls and frame.Controls[key]
    local handler = frame[key.."_OnClick"]
    if safe(control) and control:IsEnabled() and type(handler) == "function" then
        return control, handler
    end
end

wire = function(host)
    for key, field in pairs({PrevButton="prev", NextButton="next"}) do
        local b = host[field]
        tooltip(b, function()
            local labels = _G.ZGV and _G.ZGV.L
            return labels and labels[field == "prev" and "frame_stepnav_prev" or "frame_stepnav_next"]
        end)
        b:SetScript("OnClick", function(_, mouse)
            local z = _G.ZGV
            if UI.GuideLocked() or not host:IsVisible() or not wanted()
                or not stepControl(z, key) then return end
            local step = z.CurrentStep
            if not openViewer() then return end
            closeQuests()
            local control, handler = stepControl(z, key)
            if control and z.CurrentStep == step then handler(control, mouse) end
            refresh()
        end)
    end
end

local function syncSteps(z)
    -- Zygor may apply step boundaries and group sync after drawing a row.
    for _, host in ipairs({button or false, nav or false}) do
        if host then
            Card.Enable(host.prev, not UI.GuideLocked() and stepControl(z, "PrevButton") ~= nil)
            Card.Enable(host.next, not UI.GuideLocked() and stepControl(z, "NextButton") ~= nil)
            local step = z and z.CurrentStep
            host.number:SetText(tostring(step and (step.num or z.CurrentStepNum) or ""))
        end
    end
end

-- The quest list replaces the card, so the steps get their own small surface below it.
local function updateSteps(z)
    local list = UI.QuestSummaryFrame()
    local visible = list and (diagnostic == "quests" or (diagnostic == "viewer" and z and safe(z.Frame) and not z.Frame:IsVisible()))
    if not visible or InCombatLockdown() or (editor and editor:IsShown())
        or not z.CurrentGuide or not z.CurrentStep or z.CurrentStep.score or (z.loading and z.loading ~= "")
        or not z.Frame.Controls or not z.Frame.Controls.PrevButton or not z.Frame.Controls.NextButton then
        if nav then nav:Hide() end
    else
        if not nav then
            nav = CreateFrame("Frame", "NoRushFlowForeverGuideSteps", UIParent)
            nav:SetFrameStrata("MEDIUM")
            nav:SetSize(108, Card.HEAD)
            local background = nav:CreateTexture(nil, "BACKGROUND")
            background:SetAllPoints()
            background:SetColorTexture(unpack(Card.FILL))
            Card.Steps(nav)
            wire(nav)
        end
        nav:ClearAllPoints()
        nav:SetPoint("TOPLEFT", list, "BOTTOMLEFT", UI.AXIS and 6*list:GetScale() or 0, -10)
        nav:Show()
    end
    syncSteps(z)
end

-- During combat only read Zygor's rendered rows and write our own card.
-- Keep the saved viewer state, anchors and input settings intact until the
-- first unlocked update.
local resumePending
local function combatText()
    local z = _G.ZGV
    local frame = z and z.Frame
    if not active or expanded or not owner or frame ~= owner or not safe(frame) or not frame:IsVisible()
        or not wanted() or not z.CurrentGuide or not z.CurrentStep or z.CurrentStep.score
        or (frame.specialstate and frame.specialstate ~= "normal") or frame.Controls.DefaultStateButton:IsShown()
        or not z.db or z.db.profile.enable_viewer == false or z.db.profile.hideincombat then return false end
    local v, objective = current(z, frame, hearthGoal(z))
    -- A row can be missing while Zygor redraws. Never keep another step's text.
    if not v then return active.step == z.CurrentStep end
    place(button, v)
    active.v, active.objective, active.step = v, objective, z.CurrentStep
    return true
end

local function suspend()
    closeQuests()
    waitingSince = nil
    if nav and nav:IsShown() then nav:Hide() end
    local ok, visible = pcall(combatText)
    -- The next step has no readable text yet, but the buttons cannot leave now: keep the plain row under them.
    if ok and not visible and active and not expanded and Bar.Docked() > 0 then
        visible = pcall(place, button, {})
    end
    diagnostic = "combat"
    pcall(syncSteps, _G.ZGV)
    if button then button:SetShown(ok and visible or false) end
end

local function original(special)
    closeQuests()
    if nav and diagnostic ~= "viewer" then nav:Hide() end
    if button then button:Hide() end
    if back then back:Hide() end
    active, waitingSince = nil, nil
    UI.GuideNavigation(_G.ZGV, false)
    restore(special)
end

local function draw(z, frame, hearth)
    if owner and owner ~= frame then original() end
    diagnostic = "viewer"
    if not frame or not safe(frame) or not frame:IsVisible() or not frame.Controls then
        expanded = false
        return original()
    end
    if editor and editor:IsShown() then
        diagnostic = "edit"
        return original()
    end
    local special = (frame.specialstate and frame.specialstate ~= "normal") or not z.CurrentGuide or not z.CurrentStep
        or z.CurrentStep.score or frame.Controls.DefaultStateButton:IsShown()
    if expanded then
        diagnostic = "details"
        UI.guideDetails = true
        original(frame.specialstate == "select" or frame.specialstate == "loading")
        placeBack()
        if UI.PlaceQuestSummary then UI.PlaceQuestSummary() end
        return
    end
    if special then return original(frame.specialstate == "select" or frame.specialstate == "loading") end
    local v, objective, actions = current(z, frame, hearth)
    if not v then
        -- Zygor is still writing the rows of the next step.
        if not active or diagnostic == "action" or UI.guideQuests then return original() end
        waitingSince = waitingSince or clock
        if clock-waitingSince >= REBUILD_LIMIT or not fold(frame) then return original() end
        diagnostic = "compact"
        button:Show()
        return
    end
    waitingSince = nil
    diagnostic = "controls"
    button = button or makeButton()
    if not fold(frame) then return original() end
    if back then back:Hide() end
    if UI.guideQuests and actions == "hearth" and (active and active.step) ~= z.CurrentStep then closeQuests() end
    local travel = UI.GuideNavigation(z, true, actions)
    diagnostic = "text"
    place(button, v, actions, travel)
    active = {v=v, step=z.CurrentStep, pause=not not z.pause, actions=actions, travel=travel, objective=objective}
    diagnostic = "compact"
    if UI.guideQuests then
        if UI.ShowQuestSummary(true,true) then
            diagnostic = "quests"
        else
            closeQuests()
        end
    end
    button:SetShown(not UI.guideQuests)
    dockArrow()
end

-- The arrow and Blizzard's tracker can change between step events. After login and while Zygor still prepares a step
-- there is no further callback once it is done, so the original is looked at again until the card can take over.
local elapsed, retry, lastStep = 0, 0, nil
local unfinished = {init=true, pause=true, step=true}
local moved = 0
local function tick(_, dt)
    clock = clock + dt
    if resumePending and not InCombatLockdown() then
        resumePending, UI.guideSuspended = nil, nil
        return refresh()
    end
    if UI.GuideLocked() then
        -- Quest rows can change without another viewer callback.
        elapsed = elapsed + dt
        if elapsed >= .5 then elapsed = 0; suspend() end
        return
    end
    if diagnostic == "details" then
        -- The window can be moved or resized while it is open.
        moved = moved + dt
        if moved >= .25 and UI.PlaceQuestSummary then moved = 0; UI.PlaceQuestSummary() end
    end
    if busy or (not active and diagnostic ~= "viewer" and not unfinished[diagnostic]) then return end
    elapsed = elapsed + dt
    if elapsed < .15 then return end
    retry = retry + elapsed
    elapsed = 0
    local z = _G.ZGV
    if not pcall(syncSteps, z) and nav then nav:Hide() end
    if not active then
        if not z or z.CurrentStep ~= lastStep or (diagnostic ~= "viewer" and retry >= .5) then retry = 0; refresh() end
        return
    end
    if not z or waitingSince or z.Frame ~= owner or z.CurrentStep ~= active.step or active.pause ~= (not not z.pause)
        or not wanted() then return refresh() end
    local travel = UI.GuideNavigation(z, true, active.actions)
    if active.travel ~= travel then
        active.travel = travel
        place(button, active.v, active.actions, travel)
    end
    dockArrow()
end

function UI.GuideStatus()
    local de = GetLocale()=="deDE"
    local status = de and ({start="Start", off=chosen() and "Guide aus" or "anderer Guide gewählt", init="Viewer fehlt", viewer="Viewer inaktiv",
        pause="Guide pausiert", step="Kein lesbarer Schritt", action="Originalaktion", controls="Rahmen geschützt",
        text="Text zu lang", details="Details", quests="Quests", combat="Kampf", compact="Kurzansicht"})[diagnostic] or diagnostic
    local mode = settings.quietMode == false and (de and "Ruhe aus" or "Quiet off")
        or (de and "Ruhe an" or "Quiet on")
    return "Flow 19  ·  "..status.."  ·  "..mode..(UI.GuideNavState or "")..(UI.PlateStatus and UI.PlateStatus() or "")
end

local function watch(frame)
    if not frame or observed[frame] or not safe(frame) or not frame.Controls then return end
    if type(frame.ShowSpecialState) ~= "function" or type(frame.HookScript) ~= "function" then return end
    observed[frame] = true
    frame:HookScript("OnShow", refresh)
    frame:HookScript("OnHide", refresh)
    if frame.ThinFlash and safe(frame.ThinFlash) then
        frame.ThinFlash:HookScript("OnShow", function(f)
            if not UI.GuideLocked() and owner == frame and safe(f) then f:Hide() end
        end)
    end
    for _, method in ipairs({"ShowSpecialState", "ApplySkin", "AlignFrame", "UpdateLocking"}) do
        if type(frame[method]) == "function" then hooksecurefunc(frame, method, refresh) end
    end
end

refresh = function()
    if busy then return end
    if UI.GuideLocked() then return suspend() end
    busy = true
    local showHearth = false
    local ok = pcall(function()
        diagnostic = "off"
        UI.guideDetails = nil
        local z = _G.ZGV
        if z and z.name == viewerName and z.IsForever and UI.GuideTheme then
            pcall(UI.GuideTheme, z, wanted())
        end
        if not (z and z.name == viewerName and z.IsForever and wanted()) then
            expanded = false
            return original()
        end
        if not observed[z] and not InCombatLockdown() and type(z.DoUpdateFrame) == "function" then
            -- A skin can create or replace the viewer well after login.
            observed[z] = true
            hooksecurefunc(z, "DoUpdateFrame", function()
                -- Step rows can be rendered after the first OnShow.
                if UI.GuideLocked() then return suspend() end
                if expanded or not wanted() then return end
                -- Zygor can show the toolbar and scroll area again even
                -- when updating the same step. Reconcile after rendering.
                local c = owner and owner.Controls
                if owner ~= z.Frame or not c or not active or active.step ~= z.CurrentStep or active.actions
                    or active.pause ~= (not not z.pause) or c.Scroll:IsShown() or c.Toolbar:IsShown() then refresh() end
            end)
        end
        diagnostic = "init"
        -- The action bar can finish building after the step text.
        local bar = z.ActionBar
        if bar and not observed[bar] and not InCombatLockdown() and type(bar.ReanchorButtons) == "function" then
            observed[bar] = true
            hooksecurefunc(bar, "ReanchorButtons", function()
                if not expanded and wanted() and ((active and active.actions) or Bar.Buttons(z)) then refresh() end
            end)
        end
        if not editor and not InCombatLockdown() and safe(_G.EditModeManagerFrame) then
            editor = _G.EditModeManagerFrame
            editor:HookScript("OnShow", refresh)
            editor:HookScript("OnHide", refresh)
        end
        local frame = z.Frame
        if not observed[frame] and not InCombatLockdown() then watch(frame) end
        if not observed[frame] then return original() end
        lastStep = z.CurrentStep
        local hearth = hearthGoal(z)
        draw(z, frame, hearth)
        if hearth and diagnostic == "viewer" and safe(frame) and not frame:IsVisible()
            and not (editor and editor:IsShown()) and not InCombatLockdown() then
            UI.PositionHearth(UI.QuestItemPosition())
            showHearth = true
        elseif hearth and diagnostic == "compact" and active and active.actions == "hearth" then
            showHearth = true
        end
    end)
    if not ok or not showHearth then UI.PositionHearth() end
    if not ok then
        -- A changed viewer API must never leave the player with an empty guide.
        expanded = false
        diagnostic = diagnostic.." / API"
        pcall(original)
    end
    if ok and not pcall(updateSteps, _G.ZGV) and nav then nav:Hide() end
    busy = false
end

function UI.ToggleGuideQuests()
    if UI.GuideLocked() then return end
    if UI.guideQuests then
        closeQuests()
    elseif owner and UI.ShowQuestSummary then
        UI.guideQuests = true
    else
        return UI.ToggleGuide()
    end
    refresh()
end

function UI.OpenGuideDetails()
    if UI.GuideLocked() or not chosen() or not openViewer() then return end
    settings.compactGuide = true
    expanded = true
    refresh()
end

function UI.ToggleGuide()
    if UI.GuideLocked() then return end
    if not owner and not expanded and _G.ZGV and chosen() then
        UI.SetGuideMode(true)
        if owner then return end
    end
    if not owner and not expanded then
        if UI.Message then UI.Message(UI.GuideStatus()) end
        return
    end
    expanded = not expanded
    refresh()
end

function UI.SetGuideMode(enabled)
    if UI.GuideLocked() then return end
    settings.compactGuide = enabled == true
    if enabled and not chosen() then Project.GuideChoice.Set("zygor") end
    if enabled then openViewer() end
    expanded = false
    refresh()
end

function UI.StartGuide()
    if events then return end
    events = CreateFrame("Frame")
    if Project.GuideChoice then Project.GuideChoice.OnChange(function() refresh() end) end
    for _, name in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "QUEST_WATCH_UPDATE",
        "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA"}) do
        pcall(events.RegisterEvent, events, name)
    end
    events:SetScript("OnUpdate", tick)
    events:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" and name ~= viewerName and name ~= "ZygorForeverSkin" and name ~= "Blizzard_EditMode" then return end
        if event == "PLAYER_REGEN_DISABLED" then
            UI.guideSuspended, resumePending = true, nil
            return suspend()
        end
        if event == "PLAYER_REGEN_ENABLED" or (event == "PLAYER_ENTERING_WORLD" and UI.guideSuspended and not InCombatLockdown()) then
            -- Let all combat-end handlers finish. Re-read the current step
            -- once, never replay clicks or stale intermediate guide updates.
            UI.guideSuspended, resumePending = true, true
            return
        end
        refresh()
        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
            -- The skin and its viewer may be built after ADDON_LOADED.
            if not pending and C_Timer and _G.ZGV then
                pending = true
                C_Timer.After(1, function() pending = nil; refresh() end)
            end
        end
    end)
    if UI.StartQuests then
        UI.StartQuests(function() if UI.guideQuests or not wanted() or not owner then refresh() end end)
    end
    UI.OnTargetQuestProgressChanged = refresh
    refresh()
end
end)
