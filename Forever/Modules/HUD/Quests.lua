local _, Project = ...
Project.Register("Forever", "UI", function(_, UI, config)
local Style, color = UI.Style, UI.Style.Color
local panel, expanded, refresh, pending
local first, selected = 1, 1
local rows, quests, titles = {}, {}, {}
local WIDTH = 338
-- The surface begins 6 units inside the list. On the shared axis its edge counts, whatever the scale of the list.
local AXIS = UI.AXIS
local HEADER, DIAMOND, LABEL = AXIS and 21 or 18, AXIS and 7.5 or 3, AXIS and 18 or 23
local function left(scale) return AXIS and AXIS/scale-6 or 36 end
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

-- The saved choice: our list (default) or Blizzard's tracker. Neither needs Zygor.
local function blizzard() return config.account.ui.questTracker == "blizzard" end

local function public(value)
    assert(UI.Public(value))
    return value
end

-- The usable item of a quest. Unreadable data only costs the button, not the list.
local function questItem(index, complete)
    local get = GetQuestLogSpecialItemInfo or (C_QuestLog and C_QuestLog.GetQuestLogSpecialItemInfo)
    if not index or not get then return end
    local ok, item = pcall(function()
        local link, icon, charges, always = get(index)
        link, icon, charges, always = public(link), public(icon), public(charges), public(always)
        local id = link and icon and (not complete or always) and tonumber(tostring(link):match("item:(%d+)"))
        return id and {id=id, icon=icon, charges=charges} or nil
    end)
    return ok and item or nil
end

-- Read only watched quests. Protected data needs the native tracker; a single quest without a title is left out.
local function read(fromGuide)
    local log = C_QuestLog or {}
    local watch = log.GetNumQuestWatches or GetNumQuestWatches
    local n = watch and public(watch())
    if fromGuide and n == 0 then return {},1 end
    if not n or n == 0 or (C_Scenario and C_Scenario.IsInScenario and C_Scenario.IsInScenario()) then return end
    local focus = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and public(C_SuperTrack.GetSuperTrackedQuestID())
    local result, active, watched = {}, 1, {}
    local ready = log.ReadyForTurnIn or log.IsComplete
    if not log.GetQuestIDForQuestWatchIndex and not GetQuestIndexForWatch and log.GetInfo then
        for index=1,public(log.GetNumQuestLogEntries()) do
            local info = public(log.GetInfo(index))
            if info and not public(info.isHeader) and public(info.questID)
                and public(log.GetQuestWatchType(info.questID)) then
                watched[#watched+1] = {index=index,id=info.questID}
            end
        end
        if #watched ~= n then return end
    end
    for i=1,n do
        local id = log.GetQuestIDForQuestWatchIndex and public(log.GetQuestIDForQuestWatchIndex(i))
        local index = id and log.GetLogIndexForQuestID and public(log.GetLogIndexForQuestID(id))
            or (GetQuestIndexForWatch and public(GetQuestIndexForWatch(i)))
        if watched[i] then id,index = watched[i].id,watched[i].index end
        local title, done, auto, header
        if index and GetQuestLogTitle and not log.GetInfo then
            local name, _, _, isHeader, _, complete, _, key = GetQuestLogTitle(index)
            header = public(isHeader)
            title, id, done = public(name), id or public(key), public(complete) == 1 or complete == true
        end
        if id and log.GetTitleForQuestID then title = public(log.GetTitleForQuestID(id)) or title end
        if index and log.GetInfo then
            local info = public(log.GetInfo(index))
            if info then
                id = id or public(info.questID)
                title = title or public(info.title)
                done = public(info.isComplete) == true or info.isComplete == 1
                auto = public(info.isAutoComplete)
            end
        end
        if title and title ~= "" and not header then
            done = done or (id and ready and public(ready(id))) and true or false
            local q = {title=title,id=id,done=done,auto=auto,item=not fromGuide and questItem(index,done) or nil}
            result[#result+1] = q
            if id and id == focus then active = #result end
            if done then
                q[1] = {text=READY_FOR_TURN_IN or QUEST_COMPLETE or title, finished=true}
            elseif index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
                for j=1,public(GetNumQuestLeaderBoards(index)) or 0 do
                    local text, _, finished = GetQuestLogLeaderBoard(j,index)
                    q[j] = {text=public(text),finished=public(finished)}
                end
            end
            if #q == 0 and id and log.GetQuestObjectives then
                for j,o in ipairs(public(log.GetQuestObjectives(id)) or {}) do
                    local text = public(o.text) or ""
                    local current, total = public(o.numFulfilled), public(o.numRequired)
                    if current and total and total>0 and not text:find("%d+%s*/%s*%d+") then
                        text = text.." "..current.."/"..total
                    end
                    q[j] = {text=text,finished=public(o.finished)}
                end
            end
        end
    end
    if #result == 0 and not fromGuide then return end
    return result,active
end

-- Edges of a visible frame in screen pixels.
local function edges(f)
    if not f or not UI.Public(f) or not f.IsVisible or not f:IsVisible() or not f.GetRight then return end
    local l,r,b,t,scale = f:GetLeft(),f:GetRight(),f:GetBottom(),f:GetTop(),f:GetEffectiveScale()
    for _,value in ipairs({l or false,r or false,b or false,t or false,scale or false}) do
        if not UI.Public(value) or not value then return end
    end
    return {l*scale,r*scale,b*scale,t*scale}
end

-- Usable quest items stand in a column beside the list at fixed places of the screen. A secure button may neither
-- be moved nor hidden in combat, so everything happens outside of it and the buttons stay usable during the fight.
local MAX_ITEMS, ITEM, STEP = 4, 36, 42
local itemButtons, itemCount = {}, 0
local function itemCooldown(b)
    if not b.item or not (C_Container and C_Container.GetItemCooldown) then return end
    local start, duration = C_Container.GetItemCooldown(b.item)
    if UI.Public(start) and UI.Public(duration) then b.cooldown:SetCooldown(start or 0, duration or 0) end
end

local function makeItem(i)
    local b = CreateFrame("Button", "NoRushFlowForeverQuestItem"..i, UIParent, "SecureActionButtonTemplate")
    b:Hide()
    Style.Icon(b)
    b:SetSize(ITEM, ITEM)
    b:SetFrameStrata("MEDIUM")
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b:SetAttribute("type1", "item")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    b.count = UI.Text(b, 12, "BOTTOMRIGHT", nil, -3, 2, nil, "OUTLINE")
    b:RegisterEvent("BAG_UPDATE_COOLDOWN")
    b:SetScript("OnEvent", function() pcall(itemCooldown, b) end)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:"..b.item)
        GameTooltip:Show()
    end)
    local function leave() if GameTooltip:IsOwned(b) then GameTooltip:Hide() end end
    b:SetScript("OnLeave", leave)
    b:SetScript("OnHide", leave)
    itemButtons[i] = b
    return b
end

-- The focused quest comes first, every item once.
local function wantedItems()
    local list, seen = {}, {}
    if panel.fromGuide then return list end
    for n=0,#quests do
        local q = quests[n == 0 and selected or n]
        local item = q and q.item
        if item and not seen[item.id] and #list < MAX_ITEMS then
            seen[item.id] = true
            list[#list+1] = item
        end
    end
    return list
end

local function placeItems(list)
    if InCombatLockdown() then return end
    itemCount = #list
    local scale = panel and panel:GetScale() or 1
    for i=1,math.max(#list,#itemButtons) do
        local item, b = list[i], itemButtons[i]
        if item then
            b = b or makeItem(i)
            if b.item ~= item.id then
                b.item = item.id
                b:SetAttribute("item1", "item:"..item.id)
            end
            b.icon:SetTexture(item.icon)
            b.count:SetText((tonumber(item.charges) or 0) > 1 and item.charges or "")
            local x, y = (panel.x+WIDTH)*scale+8, (panel.y-33)*scale-(i-1)*STEP
            if b.x ~= x or b.y ~= y then
                b.x, b.y = x, y
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
            end
            b:Show()
            pcall(itemCooldown, b)
        elseif b then
            b:Hide()
        end
    end
end

-- Upper left as always. Only when Zygor's own window is open there, the list goes beside or below it.
local ROOM = 40 -- the way back to the card stands above or below the window
local function place()
    local z = _G.ZGV
    local window = not panel.fromGuide and z and edges(z.Frame) or nil
    local items = not InCombatLockdown() and wantedItems() or nil
    local x,y = left(panel:GetScale()),-63
    if window then
        local scale,screen = panel:GetEffectiveScale(),UIParent:GetEffectiveScale()
        local width,height = panel:GetWidth()*scale,panel:GetHeight()*scale
        if items and #items>0 then width,height = width+(ITEM+8)*screen,math.max(height,33*scale+#items*STEP*screen) end
        local right,top = UIParent:GetWidth()*screen,UIParent:GetHeight()*screen
        local bar = edges(z.ActionBar and z.ActionBar.Frame)
        local function free(l,t)
            if l<0 or l+width>right or t-height<0 or t>top then return false end
            for i,e in ipairs({window,bar}) do
                local room = i==1 and ROOM*screen or 0
                if l<e[2] and l+width>e[1] and t>e[3]-room and t-height<e[4]+room then return false end
            end
            return true
        end
        local left,high,gap = x*scale,top+y*scale,12*screen
        for _,spot in ipairs({{left,high},{window[2]+gap,high},{left,window[3]-ROOM*screen},{window[1]-gap-width,high}}) do
            if free(spot[1],spot[2]) then x,y = spot[1]/scale,(spot[2]-top)/scale break end
        end
    end
    if panel.x~=x or panel.y~=y then
        panel.x,panel.y = x,y
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x,y)
    end
    if items then placeItems(items) end
end
function UI.PlaceQuestSummary() if panel and panel:IsShown() then pcall(place) end end

-- A click on a title belongs to that quest, with and without Zygor: details, tracking and focus as in Blizzard's list.
-- Everything beside the titles belongs to the list itself.
local function openQuest(q)
    if InCombatLockdown() then UI.Message(tr("Bitte das Kampfende abwarten.","Please wait until combat ends.")); return end
    if q.done and q.auto and ShowQuestComplete then return ShowQuestComplete(q.id) end
    if QuestMapFrame_OpenToQuestDetails then return QuestMapFrame_OpenToQuestDetails(q.id) end
    if QuestUtil and QuestUtil.OpenQuestDetails then return QuestUtil.OpenQuestDetails(q.id) end
    if ToggleQuestLog then ToggleQuestLog() end
end

local function titleClick(q, button)
    local log = C_QuestLog or {}
    if not q or not q.id then return end
    if button == "RightButton" then
        local track = C_SuperTrack
        if not track or not track.SetSuperTrackedQuestID then return end
        track.SetSuperTrackedQuestID(track.GetSuperTrackedQuestID() == q.id and 0 or q.id)
    else
        local chat = ChatFrameUtil
        if chat and chat.TryInsertQuestLinkForQuestID and chat.TryInsertQuestLinkForQuestID(q.id) then return end
        local shift = IsModifiedClick and IsModifiedClick("QUESTWATCHTOGGLE")
        if not shift or not log.RemoveQuestWatch then return openQuest(q) end
        if QuestUtil and QuestUtil.CanRemoveQuestWatch and not QuestUtil.CanRemoveQuestWatch() then return end
        log.RemoveQuestWatch(q.id)
    end
    if not InCombatLockdown() then refresh() end
end

local function titleButton(i)
    local b = titles[i]
    if b then return b end
    b = CreateFrame("Button",nil,panel)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(_,button)
        if not pcall(titleClick,b.quest,button) then
            UI.Message(tr("Die Quest konnte nicht geöffnet werden.","Could not open the quest."))
        end
    end)
    b:SetScript("OnEnter",function()
        b.label:SetTextColor(unpack(color.gold))
        local menu = Style.menu or Style
        if InCombatLockdown() or not menu.Tooltip then return end
        local tip = menu.Tooltip(b,"ANCHOR_BOTTOMRIGHT")
        tip:AddLine(b.quest.title,unpack(color.gold,1,3))
        for _,text in ipairs({tr("Klick: Questdetails öffnen","Click: open quest details"),
            tr("Umschalt-Klick: nicht mehr verfolgen","Shift-click: stop tracking"),
            tr("Rechtsklick: Fokus setzen oder lösen","Right-click: set or clear focus")}) do
            tip:AddLine(text,unpack(color.text,1,3))
        end
        menu.ShowTooltip()
    end)
    b:SetScript("OnLeave",function()
        b.label:SetTextColor(unpack(color.text))
        if Style.HideTooltip then Style.HideTooltip(b) end
    end)
    titles[i] = b
    return b
end

local draw
local function create()
    panel = CreateFrame("Button",nil,UIParent)
    panel:RegisterForClicks("LeftButtonUp","RightButtonUp")
    panel.header = UI.Text(panel,13,"TOPLEFT",nil,HEADER,-9,color.gold)
    panel.diamond = panel:CreateTexture(nil,"ARTWORK")
    panel.diamond:SetSize(7,7)
    panel.diamond:SetPoint("TOPLEFT",DIAMOND,-13)
    panel.diamond:SetColorTexture(unpack(color.gold))
    panel.diamond:SetRotation(math.pi/4)
    panel.rule = panel:CreateTexture(nil,"ARTWORK")
    panel.rule:SetPoint("TOPLEFT",6,-34)
    panel.rule:SetColorTexture(unpack(color.rule))
    panel.back = panel:CreateTexture(nil,"BACKGROUND")
    panel.back:SetPoint("TOPLEFT",6,-33)
    panel.back:SetPoint("BOTTOMRIGHT")
    panel:SetScript("OnClick",function(_,button)
        if button=="LeftButton" and IsShiftKeyDown and IsShiftKeyDown() and UI.OpenGuideDetails then
            UI.OpenGuideDetails()
            return
        end
        if panel.fromGuide then
            if button=="RightButton" then UI.ToggleGuide() else UI.ToggleGuideQuests() end
            return
        end
        if button == "RightButton" then UI.ToggleQuests(); return end
        expanded, first = not expanded, 1
        draw()
    end)
    panel:SetScript("OnMouseWheel",function(_,delta)
        first = math.max(1,math.min(#quests,first-delta))
        draw()
    end)
end

draw = function()
    for _,row in ipairs(rows) do row.label:Hide(); row.value:Hide() end
    for _,b in ipairs(titles) do b:Hide() end
    local scale = math.max(.85,math.min(1.35,UIParent:GetHeight()/1080))
    panel:SetScale(scale)
    local open = panel.fromGuide or expanded
    panel:EnableMouseWheel(open and #quests>0 or false)
    local y,used,named = 36,0,0
    local function line(text,value,title,done)
        used = used+1
        if not rows[used] then
            rows[used] = {label=Style.Text(panel,15),value=Style.Text(panel,15,color.gold)}
        end
        local label,number = rows[used].label,rows[used].value
        label:SetPoint("TOPLEFT",panel,"TOPLEFT",LABEL,-y)
        label:SetWidth((value and 244 or 326)-LABEL)
        label:SetJustifyH("LEFT")
        Style.Font(label,title and 18 or 15,nil,done and color.success or title and color.text or color.muted)
        label:SetText(text)
        label:Show()
        number:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-12,-y)
        number:SetTextColor(unpack(done and color.success or color.gold))
        number:SetText(value or "")
        number:Show()
        if title and title~=true and title.id then
            named = named+1
            local b = titleButton(named)
            b.quest,b.label = title,label
            b:SetPoint("TOPLEFT",panel,"TOPLEFT",LABEL-5,3-y)
            b:SetSize(WIDTH-30,math.max(20,label:GetStringHeight())+6)
            b:Show()
        end
        y = y+math.max(title and 20 or 17,label:GetStringHeight())+7
    end
    first = math.max(1,math.min(first,#quests))
    local last = open and first or selected
    if #quests==0 then
        line(GetLocale()=="deDE" and "Keine verfolgten Quests" or "No tracked quests")
    elseif open or not InCombatLockdown() then
        for i=last,open and #quests or selected do
            local q = quests[i]
            last = i
            line(q.title,nil,q)
            for _,o in ipairs(q) do
                local text = o.text or ""
                local a,b = text:match("(%d+)%s*/%s*(%d+)")
                local value = a and (a.." / "..b)
                if value then text = text:gsub("%d+%s*/%s*%d+","",1):gsub("^%s*[:%-]?%s*",""):gsub("[:%s]+$","") end
                if o.finished then value = (value or "").." |TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" end
                line(text,value,false,o.finished)
            end
            y = y+6
            if y > 410 then break end
        end
    end
    local range = open and (first.."-"..last) or selected
    local count = #quests>0 and (range.." / "..#quests) or "0"
    local action = panel.fromGuide and (GetLocale()=="deDE" and "Zurück zu Zygor" or "Back to Zygor") or (open and "-" or "+")
    panel.header:SetText((QUESTS or "Quests"):upper().."    |cffe0e4df"..count.."|r    "..action)
    panel.rule:SetSize(1,math.max(1,y-40))
    panel.rule:SetShown(used>0)
    panel.back:SetColorTexture(color.veil[1],color.veil[2],color.veil[3],open and .72 or .24)
    panel.back:SetShown(used>0)
    panel:SetSize(used>0 and WIDTH or 175,y)
    place()
end

function UI.ShowQuestSummary(wanted,fromGuide)
    if not wanted or (blizzard() and not fromGuide) or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        if panel then panel:Hide(); panel.fromGuide=nil end
        placeItems({})
        return false
    end
    local ok,shown = pcall(function()
        quests,selected = read(fromGuide)
        if not quests then return false end
        if not panel then create() end
        if fromGuide~=panel.fromGuide then first=1 end
        panel.fromGuide=fromGuide
        draw()
        panel:Show()
        return true
    end)
    if not ok or not shown then
        if panel then panel:Hide() end
        placeItems({})
    end
    return ok and shown
end

function UI.QuestSummaryFrame()
    if panel and panel:IsShown() then return panel end
end

-- Return UIParent coordinates without anchoring a secure button to the list.
function UI.QuestItemPosition()
    if not panel or not panel:IsShown() then return AXIS or 36, -86 end
    local scale = panel:GetScale()
    return (left(scale) + panel:GetWidth()) * scale + 8 + (itemCount > 0 and ITEM + 8 or 0), -81 * scale
end

-- Menu, /nrf ui quests and a right click on the list use the same saved choice.
function UI.SetQuestTracker(own)
    if InCombatLockdown() or not refresh then
        UI.Message(tr("Bitte das Kampfende abwarten.","Please wait until combat ends."))
        return
    end
    config.account.ui.questTracker = not own and "blizzard" or nil
    refresh()
    UI.Message(own and tr("Questtracker: NoRushFlow","Quest tracker: NoRushFlow")
        or tr("Questtracker: Blizzard. Zurück mit /nrf ui quests oder in den UI-Optionen.",
            "Quest tracker: Blizzard. Switch back with /nrf ui quests or in the UI options."))
    return true
end

function UI.ToggleQuests() UI.SetQuestTracker(blizzard()) end
Project.ForeverQuests = {own=function() return not blizzard() end,choose=UI.SetQuestTracker}

function UI.StartQuests(update)
    refresh = update
    local events = CreateFrame("Frame")
    for _,event in ipairs({"QUEST_LOG_UPDATE","QUEST_WATCH_LIST_CHANGED","SUPER_TRACKING_CHANGED",
        "PLAYER_REGEN_DISABLED","SCENARIO_UPDATE"}) do pcall(events.RegisterEvent,events,event) end
    events:SetScript("OnEvent",function(_,event)
        if event == "PLAYER_REGEN_DISABLED" then
            if panel and panel:IsShown() then draw() end
        elseif not pending and not InCombatLockdown() then
            pending = true
            C_Timer.After(.15,function() pending=nil; refresh() end)
        end
    end)
end
end)
