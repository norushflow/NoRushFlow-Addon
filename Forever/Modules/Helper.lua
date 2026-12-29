local _, Project = ...
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end

Project.Register("Forever", "NRF", function(_, NRF)
    local M = {}
    NRF.ForeverHelper = M
    local FIRE_ICON = "Interface\\Icons\\Spell_Fire_Fire"
    local FEED_ICON = "Interface\\Icons\\Ability_Hunter_BeastTraining"
    local FEED_PET, FEED_AURA = 6991, 1539
    -- Item ID -> on-use spell (not the recipe). Order is also the display order.
    -- See https://zephras.com/forever/enUS/camping/ and /item/211527/.
    local FIRE_SPELL = 818 -- Legacy cooking fire, only if actually learned.
    local FIRE, CAMP, BED = "Lagerfeuer", "Am Lager · Berufsobjekte", "Schlafsack"
    local kits = {{279981,1307227}, {279961,1307252}, {279974,1307237}}
    local campItems = {
        {279957,1307257}, {279982,1307226},                   -- Cooking
        {279956,1307259}, {279970,1307242}, {279990,1307172}, -- Alchemy
        {279944,1307392}, {279988,1307175}, {279955,1307261}, -- Blacksmithing
        {279976,1307234}, {279985,1307223}, {279987,1307176}, -- Enchanting
        {279950,1307266}, {279949,1307385}, {279989,1307174}, -- Engineering
        {279962,1307251}, {279964,1307248}, {279947,1307387}, -- Herbalism
        {279978,1307230}, {279941,1307395}, {279945,1307391}, -- Leatherworking
        {279960,1307254}, {279948,1307386}, {279952,1307264}, -- Mining
        {279979,1307229}, {279969,1307243}, {279938,1307397}, -- Skinning
        {279972,1307240}, {279973,1307239},                   -- Tailoring, faction banners
        {279943,1307393}, {279959,1307255},
        {279968,1307244}, {279940,1307396}, {279951,1307265}, -- First Aid
        {279967,1307245}, {279965,1307247}, {279966,1307246}, -- Fishing
    }
    local sleepingBag = {{211527,429961}}
    local L = NRF.L
    local function public(value) return not (issecretvalue and issecretvalue(value)) end
    local function is(value, kind) return public(value) and type(value) == kind end
    local function call(func, ...)
        if type(func) ~= "function" then return end
        local ok, a, b, c, d, e = pcall(func, ...)
        if ok then return a, b, c, d, e end
    end
    local function safeTrue(v) return public(v) and v == true end
    local function combat() return safeTrue(call(InCombatLockdown)) end
    local function known(id)
        local yes = call(C_SpellBook and C_SpellBook.IsSpellKnown, id)
        if is(yes, "boolean") then return yes end
        yes = call(IsPlayerSpell, id)
        if is(yes, "boolean") then return yes end
    end
    local function spellName(id)
        local v = call(C_Spell and C_Spell.GetSpellInfo, id)
        if is(v, "table") and is(v.name, "string") and v.name ~= "" then return v.name, v.iconID end
    end
    local function itemName(id)
        local v = call(C_Item and C_Item.GetItemNameByID, id)
        if is(v, "string") and v ~= "" then return v end
    end
    -- Show only a running timer reported by the client. A missing timer says
    -- nothing about the location, profession, campsite or other requirements.
    local function cooldown(id, usesItem)
        local start, duration, enabled
        if usesItem then
            local read = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
            start, duration, enabled = call(read, id)
        else
            local cd = call(C_Spell and C_Spell.GetSpellCooldown, id)
            if is(cd, "table") then start, duration, enabled = cd.startTime, cd.duration, cd.isEnabled end
        end
        if not public(enabled) or enabled == false or enabled == 0 then return end
        if is(start, "number") and is(duration, "number") and start > 0 and duration > 0 and start + duration > GetTime() then
            return start, duration
        end
    end

    local requested = {}
    function M.Placeables()
        local result, loading = {}, false
        local function collect(group, pairsByItem)
            for _, pair in ipairs(pairsByItem) do
                local id, use = pair[1], pair[2]
                local count = call(C_Item and C_Item.GetItemCount, id, false, false, false, false)
                if is(count, "number") and count > 0 then
                    local _, actual = call(C_Item.GetItemSpell, id)
                    local name = itemName(id)
                    if is(actual, "number") and actual == use and name then
                        requested[id] = nil
                        result[#result + 1] = {group=group, id=id, item=true, name=name,
                            icon=call(C_Item.GetItemIconByID, id)}
                    elseif not name or (public(actual) and actual == nil) then
                        -- At most one explicit load per opening, even if a failed
                        -- lookup itself generates another item-info event.
                        if not requested[id] then
                            requested[id] = "pending"
                            if not C_Item.RequestLoadItemDataByID or not pcall(C_Item.RequestLoadItemDataByID, id) then
                                requested[id] = "done"
                            end
                        end
                        if requested[id] == "pending" then loading = true end
                    end
                end
            end
        end
        collect(FIRE, kits)
        if known(FIRE_SPELL) then
            local name, icon = spellName(FIRE_SPELL)
            if name then result[#result + 1] = {group=FIRE, id=FIRE_SPELL, name=name, icon=icon} end
        end
        collect(CAMP, campItems)
        collect(BED, sleepingBag)
        return result, loading
    end

    local frame, closeAfterFight, readyTimer
    local PAGE_SIZE = 6
    -- The Forever look (zentrale #42) draws window, texts and buttons like the menu; nil with "bisher".
    local function dress()
        local style = NRF.Style and Project.NativeMenu and Project.NativeMenu(NRF.Style)
        return style and style.look and style or nil
    end
    local roles = {GameFontNormalLarge = "title", GameFontNormal = "heading", GameFontHighlight = "body",
        GameFontNormalSmall = "body", GameFontHighlightSmall = "small"}
    local function fontString(parent, font)
        local style, role = dress(), roles[font]
        if not style then return parent:CreateFontString(nil, "OVERLAY", font) end
        return style.Text(parent, role, font == "GameFontNormalSmall" and style.look.linen or role == "small" and style.look.dim or nil)
    end
    local function backdrop(frame, alpha, r, g, b)
        local style = dress()
        if style then style.Window(frame, 0) return end
        frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1})
        frame:SetBackdropColor(.045, .032, .022, alpha)
        frame:SetBackdropBorderColor(r, g, b, 1)
    end
    local function button(b)
        local style = dress()
        return style and style.Button(b) or b
    end
    local function smallText(parent, x, y, width, font)
        local s = fontString(parent, font or "GameFontHighlightSmall")
        s:SetPoint("TOPLEFT", x, y)
        s:SetWidth(width)
        s:SetJustifyH("LEFT")
        return s
    end

    local function closePanel()
        if combat() then closeAfterFight = true; return end
        frame:Hide()
    end
    local function changePage(delta)
        if combat() then return end
        frame.page = frame.page + delta
        M.RefreshPlaceables()
    end
    local function createRow(parent)
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(380, 38)
        row.heading = smallText(row, 2, 18, 374, "GameFontNormalSmall")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetSize(30, 30)
        row.cooldown = CreateFrame("Cooldown", nil, row, "CooldownFrameTemplate")
        row.cooldown:SetAllPoints(row.icon)
        row.name = fontString(row, "GameFontHighlight")
        row.name:SetPoint("LEFT", 42, 0)
        row.name:SetWidth(222)
        row.name:SetJustifyH("LEFT")
        row.name:SetMaxLines(2)
        if RegisterStateDriver then
            local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate,SecureActionButtonTemplate")
            b:SetPoint("RIGHT", -2, 0)
            b:SetSize(108, 27)
            b:RegisterForClicks("LeftButtonUp")
            b:SetAttribute("useOnKeyDown", false)
            -- Blizzard owns OnClick. Only dismiss the panel AFTER the protected
            -- action, leaving any targeting cursor entirely under game control.
            b:HookScript("PostClick", function(self, button, down)
                if button == "LeftButton" and not down and self:GetAttribute("type") then closePanel() end
            end)
            row.button = button(b)
        end
        return row
    end

    local function createPanel()
        -- A separate secure visibility parent keeps combat transitions from
        -- reopening a panel already dismissed by the player.
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetAllPoints(UIParent)
        if RegisterStateDriver then RegisterStateDriver(host, "visibility", "[combat] hide; show") end
        local p = CreateFrame("Frame", "NoRushFlowForeverHelper", host, "BackdropTemplate")
        p:Hide()
        p:SetSize(404, 100)
        p:SetPoint("CENTER")
        p:SetClampedToScreen(true)
        p:SetFrameStrata("DIALOG")
        p:EnableMouse(true)
        backdrop(p, .97, .65, .49, .24)
        p.title = smallText(p, 14, -12, 340, "GameFontNormalLarge")
        p.title:SetText(L["Camping"])
        local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 1, 1)
        close:SetScript("OnClick", closePanel)
        if dress() then dress().Close(close) end

        p.hint = smallText(p, 14, -42, 376, "GameFontHighlight")
        p.detail = smallText(p, 14, -64, 376)
        p.rows, p.byID = {}, {}
        p.pages = CreateFrame("Frame", nil, p)
        p.pages:SetSize(160, 24)
        p.pages:SetPoint("BOTTOM", 0, 10)
        p.number = fontString(p.pages, "GameFontHighlightSmall")
        p.number:SetPoint("CENTER")
        local function arrow(side, label, step)
            local b = CreateFrame("Button", nil, p.pages, "UIPanelButtonTemplate")
            b:SetSize(36, 24)
            b:SetPoint(side)
            button(b)
            b:SetText(label)
            b:SetScript("OnClick", function() changePage(step) end)
            return b
        end
        p.prev, p.next = arrow("LEFT", "<", -1), arrow("RIGHT", ">", 1)
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel", function(_, delta)
            if p.pages:IsShown() then changePage(delta > 0 and -1 or 1) end
        end)
        p:SetScript("OnHide", function()
            if readyTimer then readyTimer:Cancel(); readyTimer = nil end
            requested = {}
        end)
        return p
    end

    local function clearAction(b)
        if not b then return end
        b:SetEnabled(false)
        b:SetAttribute("type", nil)
        b:SetAttribute("item", nil)
        b:SetAttribute("spell", nil)
    end

    function M.RefreshPlaceables()
        if not frame or not frame:IsShown() or combat() then return end
        if readyTimer then readyTimer:Cancel(); readyTimer = nil end
        local list, loading = M.Placeables()
        local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
        frame.page = math.max(1, math.min(frame.page, pages))
        frame.pages:SetShown(pages > 1)
        frame.number:SetText(frame.page .. " / " .. pages)
        frame.prev:SetEnabled(frame.page > 1)
        frame.next:SetEnabled(frame.page < pages)
        local top, lastGroup, deadline = 40
        frame.hint:SetShown(#list == 0 or not RegisterStateDriver)
        frame.detail:SetShown(#list == 0 and not loading)
        if #list == 0 then
            frame.hint:SetText(loading and L["Gegenstandsdaten werden geladen …"] or L["Kein Campinggegenstand im Beutel bestätigt."])
            frame.detail:SetText(L["Pack ein Feuerkit, einen Lagergegenstand oder einen Schlafsack ein."])
            top = 42 + frame.hint:GetStringHeight()
            if not loading then
                top = top + 6
                frame.detail:ClearAllPoints()
                frame.detail:SetPoint("TOPLEFT", 14, -top)
                top = top + frame.detail:GetStringHeight()
            end
        elseif not RegisterStateDriver then
            frame.hint:SetText(L["Im Beutel oder Zauberbuch benutzen."])
            top = 66
        end
        local offset = (frame.page - 1) * PAGE_SIZE
        -- A pressed secure button must never become another item before
        -- LeftButtonUp, even if a bag update reorders the page.
        for i, row in ipairs(frame.rows) do
            local entry = list[offset + i]
            if not entry or frame.byID[entry.id] ~= row then
                row:Hide()
                clearAction(row.button)
            end
            frame.rows[i] = nil
        end
        for i = 1, math.min(PAGE_SIZE, #list - offset) do
            local entry = list[offset + i]
            local row = frame.byID[entry.id] or createRow(frame)
            frame.byID[entry.id], frame.rows[i] = row, row
            row.heading:SetShown(entry.group ~= lastGroup)
            if entry.group ~= lastGroup then
                row.heading:SetText(L[entry.group])
                top = top + 20
                lastGroup = entry.group
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 12, -top)
            top = top + 38
            row.name:SetText(entry.name)
            row.icon:SetTexture(is(entry.icon, "number") and entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local start, duration = cooldown(entry.id, entry.item)
            row.cooldown:SetShown(start ~= nil)
            if start then
                row.cooldown:SetCooldown(start, duration)
                deadline = math.min(deadline or math.huge, start + duration)
            end
            local b = row.button
            if b then
                b:SetText(entry.group == FIRE and L["Aufstellen"] or L["Benutzen"])
                if start then
                    clearAction(b)
                else
                    if entry.item then b:SetAttribute("item", "item:" .. entry.id)
                    else b:SetAttribute("spell", entry.name) end
                    b:SetAttribute("type", entry.item and "item" or "spell")
                    b:SetEnabled(true)
                end
            end
            row:Show()
        end
        frame:SetHeight(top + (pages > 1 and 42 or 12))
        if deadline and C_Timer and C_Timer.NewTimer then
            readyTimer = C_Timer.NewTimer(math.max(0, deadline - GetTime()) + .05, function()
                readyTimer = nil
                M.RefreshPlaceables()
            end)
        end
    end

    function M.Open()
        if combat() then
            if NRF.Message then NRF.Message(L["Nach dem Kampf erneut öffnen."]) end
            return
        end
        frame = frame or createPanel()
        closeAfterFight = nil
        frame.page = 1
        frame:Show()
        M.RefreshPlaceables()
    end
    -- The ring's existing system-window action may open our non-gameplay panel. A second,
    -- separate hardware click on its secure button is required before anything is placed.
    function NoRushFlow_OpenForeverHelper() M.Open() end

    local function plate(name, y, height, icon)
        local p = CreateFrame("Button", name, UIParent, "BackdropTemplate")
        p:Hide()
        p:SetSize(338, height)
        p:SetFrameStrata("MEDIUM")
        p:SetPoint("TOP", 0, y)
        backdrop(p, .9, .54, .41, .21)
        p.icon = p:CreateTexture(nil, "ARTWORK")
        p.icon:SetSize(24, 24)
        p.icon:SetPoint("TOPLEFT", 8, -8)
        p.icon:SetTexture(icon)
        p.title = smallText(p, 40, -7, 288, "GameFontNormal")
        p.body = smallText(p, 40, -26, 288)
        p.body:SetMaxLines(height == 88 and 3 or 2)
        return p
    end

    -- LEVEL-UP: real trainer rows only. A future first-rank/unranked service may be
    -- remembered after a trainer visit, provided the game showed no other requirements.
    -- No existing storage keys are changed. Old observations expire or are discarded after
    -- a build/language/talent group change. An unknown first visit stays quiet.
    local levelFirst, levelLast, trainerOpen, trainerPlate, trainerTimer
    local announced = {}
    M.session = {}
    local function settings(write)
        if type(NRF.char) ~= "table" then return M.session end
        local state = NRF.char.foreverHelper
        if type(state) == "table" then return state end
        if not write then return M.session end
        state = {}
        NRF.char.foreverHelper = state
        return state
    end
    local function trainerKey()
        local _, build = GetBuildInfo()
        if not is(build, "string") or build == "" then return end
        local group = call(GetActiveTalentGroup) or (C_SpecializationInfo and call(C_SpecializationInfo.GetActiveSpecGroup))
        if not is(group, "number") then group = 0 end
        return table.concat({build, GetLocale(), group}, "/")
    end
    local function trainerDescription(id, index)
        local desc = index and call(GetTrainerServiceDescription, index)
        if not is(desc, "string") or desc == "" then desc = call(C_Spell and C_Spell.GetSpellDescription, id) end
        if is(desc, "string") and desc ~= "" then return desc end
    end
    local function serviceSpell(index, name, suffix)
        if not is(name, "string") or name == "" or not public(suffix) then return end
        -- Permit an explicitly first rank as well as an unranked spell, never rank 2+.
        -- Bad/unrecognized labels are not treated as rank 1, irrespective of locale.
        if suffix ~= nil and suffix ~= "" then
            if not is(suffix, "string") or tonumber(suffix:match("(%d+)%s*$")) ~= 1 then return end
        end
        local link = call(GetTrainerServiceItemLink, index)
        local id = is(link, "string") and tonumber(link:match("|Hspell:(%d+)"))
        if not id then
            local info = call(C_Spell and C_Spell.GetSpellInfo, name)
            id = is(info, "table") and info.spellID
        end
        if not is(id, "number") or announced[id] or known(id) ~= false then return end
        local localName, icon = spellName(id)
        if name ~= localName then return end
        local base = call(C_SpellBook and C_SpellBook.FindBaseSpellByID, id)
        if is(base, "number") and base ~= id and known(base) ~= false then return end
        return id, icon
    end
    local function trainerCandidate(minLevel, maxLevel, future)
        local general = Enum and Enum.TrainerType and Enum.TrainerType.General
        local kind = call(C_Trainer and C_Trainer.GetTrainerType)
        if general == nil or not is(kind, "number") or kind ~= general then return end
        local total = call(GetNumTrainerServices)
        if not is(total, "number") or total < 1 then return end
        local result = {}
        local money = call(GetMoney)
        for index = 1, math.min(total, 250) do
            local name, state, _, req, suffix = call(GetTrainerServiceInfo, index)
            if is(req, "number") and req >= minLevel and req <= maxLevel and is(state, "string")
                    and state == (future and "unavailable" or "available") then
                local id, icon = serviceSpell(index, name, suffix)
                local cost, profession = call(GetTrainerServiceCost, index)
                if id and public(profession) and profession ~= true and is(cost, "number") then
                    if future then
                        -- Record only when we can prove there is no non-level skill or ability requirement.
                        local abilities = call(GetTrainerServiceNumAbilityReq, index)
                        local skillOK, skill
                        if type(GetTrainerServiceSkillReq) == "function" then skillOK, skill = pcall(GetTrainerServiceSkillReq, index) end
                        if skillOK and is(abilities, "number")
                                and abilities == 0 and public(skill) and skill == nil and not result[req] and trainerDescription(id, index) then
                            result[req] = {id = id, cost = cost}
                        end
                    elseif is(money, "number") and money >= cost then
                        local desc = trainerDescription(id, index)
                        if desc then return id, name, desc, icon end
                    end
                end
            end
        end
        if future and next(result) then return result end
    end
    M.TrainerCandidate = trainerCandidate

    local function recordNext()
        local level = call(UnitLevel, "player")
        local key, now = trainerKey(), call(GetServerTime)
        if not key or not is(now, "number") or not is(level, "number") then return end
        local rows = trainerCandidate(level + 1, level + 4, true)
        if rows then settings(true).trainer = {key = key, time = now, rows = rows} end
    end

    local function showTrainer(id, name, desc, icon, observed)
        announced[id] = true
        levelFirst, levelLast = nil, nil
        trainerPlate = trainerPlate or plate("NoRushFlowForeverTrainerTip", -106, 88, FIRE_ICON)
        if is(icon, "number") then trainerPlate.icon:SetTexture(icon) else trainerPlate.icon:SetTexture(FIRE_ICON) end
        trainerPlate.title:SetText((observed and tr("Ab jetzt beim Lehrer prüfen: %s", "Check with your trainer: %s")
            or tr("Neu beim Lehrer: %s", "New at the trainer: %s")):format(name))
        trainerPlate.body:SetText(desc)
        trainerPlate:SetScript("OnClick", trainerPlate.Hide)
        trainerPlate:Show()
        if trainerTimer then trainerTimer:Cancel() end
        if C_Timer and C_Timer.NewTimer then
            trainerTimer = C_Timer.NewTimer(12, function() trainerPlate:Hide(); trainerTimer = nil end)
        end
    end

    local function trainerRefresh()
        if combat() or settings().trainerOff or trainerPlate and trainerPlate:IsShown() then return end
        if trainerOpen then
            if levelFirst then
                local id, name, desc, icon = trainerCandidate(levelFirst, levelLast)
                if id then showTrainer(id, name, desc, icon, false) end
            end
            recordNext()
        end
        if not levelFirst then return end
        local cache, now = settings().trainer, call(GetServerTime)
        if type(cache) ~= "table" or cache.key ~= trainerKey() or type(cache.time) ~= "number"
                or not is(now, "number") or now < cache.time or now - cache.time > 7*86400
                or type(cache.rows) ~= "table" then return end
        local money = call(GetMoney)
        if not is(money, "number") then return end
        for level = math.max(levelFirst, levelLast - 3), levelLast do
            local row = cache.rows[level]
            if type(row) == "table" and type(row.id) == "number" and type(row.cost) == "number"
                    and money >= row.cost and not announced[row.id] and known(row.id) == false then
                local name, icon = spellName(row.id)
                local desc = trainerDescription(row.id)
                if name and desc then showTrainer(row.id, name, desc, icon, true); return end
            end
        end
    end

    -- PET: Blizzard answers happiness and whether this pet can eat each bag item. We do not
    -- infer diets from item names, consume food, or pick an item ID supplied by chat/user input.
    local _, playerClass = call(UnitClass, "player")
    local isHunter = playerClass == "HUNTER"
    local petPlate, petFoodValid, petFood, lastPetGUID
    local waitingFood = {}
    local function compatibleFood()
        local bags, pet = C_Container, C_PetInfo
        waitingFood = {}
        if not (bags and pet and pet.CanPetEatItem) then return end
        local seen = {}
        for bag = 0, NUM_BAG_SLOTS or 4 do
            local slots = call(bags.GetContainerNumSlots, bag)
            if is(slots, "number") then
                for slot = 1, math.min(slots, 80) do
                    local id = call(bags.GetContainerItemID, bag, slot)
                    if is(id, "number") and id > 0 and not seen[id] then
                        seen[id] = true
                        if safeTrue(call(pet.CanPetEatItem, id)) then
                            local name = itemName(id)
                            if name then return name end
                            waitingFood[id] = true
                            call(C_Item and C_Item.RequestLoadItemDataByID, id)
                        end
                    end
                end
            end
        end
    end
    M.CompatibleFood = compatibleFood

    local function petNeedsFood()
        if not isHunter or not safeTrue(call(UnitExists, "pet"))
                or safeTrue(call(UnitIsDeadOrGhost, "pet")) or known(FEED_PET) ~= true then return false end
        local mood = call(C_PetInfo and C_PetInfo.GetPetHappiness)
        -- Only unhappy; no claim that content is starving or that unknown states need feeding.
        if not is(mood, "number") or mood ~= 1 then return false end
        local action = C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID
        if type(action) ~= "function" then return false end
        local ok, fed = pcall(action, "pet", FEED_AURA)
        return ok and public(fed) and fed == nil
    end
    M.PetNeedsFood = petNeedsFood

    local function petRefresh()
        if settings().petOff or combat() or not petNeedsFood() then
            if petPlate then petPlate:Hide() end
            return
        end
        local guid = call(UnitGUID, "pet")
        if not is(guid, "string") then guid = nil end
        if guid ~= lastPetGUID or not guid then petFoodValid = false end
        lastPetGUID = guid
        if not petFoodValid then petFood, petFoodValid = compatibleFood(), true end
        petPlate = petPlate or plate("NoRushFlowForeverPetTip", -279, 53, FEED_ICON)
        petPlate.title:SetText(tr("Begleiter unzufrieden", "Pet unhappy"))
        petPlate.body:SetText(petFood and tr("Passendes Futter: %s", "Suitable food: %s"):format(petFood)
            or tr("Futter im Beutel prüfen.", "Check your bags for food."))
        petPlate:Show()
    end

    local placeDirty, petDirty, trainerDirty, queued
    local function flush()
        queued = false
        if placeDirty then placeDirty = false; M.RefreshPlaceables() end
        if petDirty then petDirty = false; petRefresh() end
        if trainerDirty then trainerDirty = false; trainerRefresh() end
    end
    local function schedule(place, pet, trainer)
        placeDirty, petDirty, trainerDirty = placeDirty or place, petDirty or pet, trainerDirty or trainer
        if queued or not (placeDirty or petDirty or trainerDirty) then return end
        queued = true
        if C_Timer and C_Timer.After then C_Timer.After(0, flush) else flush() end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_LEVEL_UP", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED",
            "TRAINER_SERVICE_INFO_NAME_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN",
            "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "PLAYER_DEAD", "PLAYER_UNGHOST"}) do
        call(events.RegisterEvent, events, event)
    end
    if isHunter then
        call(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
        for _, event in ipairs({"UNIT_HAPPINESS", "UNIT_AURA", "UNIT_FLAGS", "UNIT_HEALTH", "UNIT_PET"}) do
            call(events.RegisterUnitEvent, events, event, event == "UNIT_PET" and "player" or "pet")
        end
    end
    events:SetScript("OnEvent", function(_, event, arg)
        local showing = frame and frame:IsShown()
        if event == "PLAYER_LEVEL_UP" and is(arg, "number") then
            levelFirst, levelLast = levelFirst or arg, arg
            schedule(false, false, true)
        elseif event == "TRAINER_SHOW" then
            trainerOpen = true
            schedule(false, false, true)
        elseif event == "TRAINER_CLOSED" then
            trainerOpen = false
        elseif event == "TRAINER_UPDATE" or event == "TRAINER_SERVICE_INFO_NAME_UPDATE" then
            schedule(false, false, trainerOpen)
        elseif event == "PLAYER_REGEN_DISABLED" then
            if trainerPlate then trainerPlate:Hide() end
            if showing then closeAfterFight = true end
            schedule(false, isHunter, false)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if closeAfterFight and frame then frame:Hide(); closeAfterFight = false end
            schedule(showing, isHunter, trainerOpen or levelFirst ~= nil)
        elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
            if event == "GET_ITEM_INFO_RECEIVED" and is(arg, "number") and waitingFood[arg] then
                petFoodValid = false
                schedule(false, isHunter, false)
            end
            if showing and is(arg, "number") and requested[arg] then
                requested[arg] = "done"
                schedule(true, false, false)
            end
        elseif event == "BAG_UPDATE_DELAYED" or event == "UNIT_PET" then
            petFoodValid = false
            schedule(showing and event ~= "UNIT_PET", isHunter, false)
        elseif event == "UNIT_HEALTH" then
            -- Normal pet health changes are frequent. Change eligibility only on death/revival.
            local dead = safeTrue(call(UnitIsDeadOrGhost, "pet"))
            if M.petDead ~= dead then M.petDead = dead; schedule(false, true, false) end
        elseif event == "UNIT_HAPPINESS" or event == "UNIT_AURA" or event == "UNIT_FLAGS" then
            schedule(false, true, false)
        elseif event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
            schedule(showing, isHunter, false)
        else
            schedule(showing, false, false)
        end
    end)

    SLASH_NRFFOREVERHELPER1, SLASH_NRFFOREVERHELPER2 = "/nrfhelfer", "/nrfhelper"
    SlashCmdList.NRFFOREVERHELPER = function(input)
        local arg = (input or ""):lower():match("^%s*(.-)%s*$")
        if arg == "pet off" or arg == "pet on" then
            settings(true).petOff = arg == "pet off"
            if NRF.Message then NRF.Message(settings().petOff and tr("Futterhinweis aus.", "Pet food hint off.")
                or tr("Futterhinweis an.", "Pet food hint on.")) end
            schedule(false, isHunter, false)
        elseif arg == "trainer off" or arg == "trainer on" then
            settings(true).trainerOff = arg == "trainer off"
            if NRF.Message then NRF.Message(settings().trainerOff and tr("Lehrerhinweis aus.", "Trainer hint off.")
                or tr("Lehrerhinweis an.", "Trainer hint on.")) end
            if settings().trainerOff and trainerPlate then trainerPlate:Hide() end
            schedule(false, false, trainerOpen and levelFirst ~= nil)
        else
            M.Open()
        end
    end
end)
