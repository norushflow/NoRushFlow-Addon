-- Simulate the client contract at the two UI entry points. The secure action
-- itself and the targeting cursor still need a real Forever client.
local items, order = {}, {}
for line in io.lines("tests/data/forever-camping.tsv") do
    local id, use = line:match("^(%d+)\t(%d+)")
    if id then
        id = tonumber(id)
        assert(not items[id])
        items[id], order[#order+1] = tonumber(use), id
    end
end
assert(#order == 40)
local kit, candle, bag = 279981, 279962, 211527
local function run(locale)
    local inventory, uses, requests, timers = {}, {}, {}, {}
    local locked, learned, now, actionCount = false, false, 100, 0
    local panel, eventFrame, host, deadline, missingName
    local hidden = {}
    local env = setmetatable({
        SlashCmdList = {}, UIParent = {},
        GetLocale = function() return locale end,
        GetTime = function() return now end,
        InCombatLockdown = function() return locked end,
        issecretvalue = function(value) return value == hidden end,
        C_SpellBook = { IsSpellKnown = function(id) return id == 818 and learned end },
        C_Spell = { GetSpellInfo = function(id) return {name = "Legacy "..id, iconID = 5} end },
        C_Item = {
            GetItemCount = function(id, bank, charges, reagent, account)
                if bank or charges or reagent or account then return 99 end
                return inventory[id] or 0
            end,
            GetItemSpell = function(id) return "unrelated name", uses[id] end,
            GetItemNameByID = function(id) if id ~= missingName then return locale.." "..id end end,
            GetItemIconByID = function(id) return id end,
            RequestLoadItemDataByID = function(id) requests[id] = (requests[id] or 0) + 1 end,
            GetItemCooldown = function(id)
                if deadline and id == bag then return 95, deadline - 95, 1 end
                return 0, 0, 1
            end,
        },
        C_Timer = {
            After = function(_, f) timers[#timers+1] = f end,
            NewTimer = function(delay, f)
                local t = {delay=delay, fire=f, Cancel=function(self) self.cancelled=true end}
                timers.deadline = t
                return t
            end,
        },
        RegisterStateDriver = function(frame, state, rule)
            assert(state == "visibility" and rule == "[combat] hide; show")
            host = frame
        end,
    }, {__index=_G})
    env._G = env
    local methods = {}
    function methods:SetScript(event, fn)
        assert(not (self.secure and (event == "OnClick" or event == "PreClick")))
        self[event] = fn
    end
    methods.HookScript = methods.SetScript
    function methods:RegisterEvent(name) self.events[name] = true end
    function methods:RegisterForClicks(click) self.click = click end
    function methods:SetAttribute(key, value) assert(not locked); self.attrs[key] = value end
    function methods:GetAttribute(key) return self.attrs[key] end
    function methods:SetEnabled(value) assert(not locked); self.enabled = value end
    function methods:SetText(text) self.text = assert(text) end
    function methods:SetPoint(...) self.point = {...} end
    function methods:GetStringHeight() return 18 end
    function methods:SetHeight(h) assert(not locked); self.height = h end
    function methods:IsShown() return self.shown end
    function methods:Show() assert(not locked); self.shown = true end
    function methods:Hide()
        assert(not locked)
        self.shown = false
        if self.OnHide then self:OnHide() end
    end
    function methods:SetShown(v) if v then self:Show() else self:Hide() end end
    function methods:SetCooldown(start, duration) self.finish = start + duration end
    local function noop() end
    local function widget(kind, name, parent, template)
        local f = setmetatable({parent=parent, shown=true, attrs={}, events={},
            secure=template and template:find("SecureActionButtonTemplate",1,true)}, {__index=function(_, k)
                if methods[k] then return methods[k] end
                if k:match("^Set") or k:match("^Enable") or k == "ClearAllPoints" then return noop end
            end})
        if name == "NoRushFlowForeverHelper" then panel = f end
        if kind == "Frame" and not parent then eventFrame = f end
        return f
    end
    env.CreateFrame, methods.CreateTexture, methods.CreateFontString = widget, widget, widget
    local function fire(name, arg)
        assert(eventFrame.events[name], name)
        eventFrame:OnEvent(name, arg)
        while #timers > 0 do table.remove(timers, 1)() end
    end
    local nrf = {}
    local project = {client="Forever", Register=function(_, _, fn) fn("NoRushFlow", nrf) end}
    for line in io.lines("NoRushFlow.toc") do
        local path = line:gsub("\\","/"):gsub("\r","")
        if path:match("^Forever/Locales/Menu/") or path == "Shared/Locales/Inline.lua"
            or path == "Shared/Modules/Ring.lua" or path == "Forever/Modules/Helper.lua" then
            local chunk = setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
            chunk("NoRushFlow",project)
        end
    end
    local function open()
        assert(env.SLASH_NRFFOREVERHELPER1 == "/nrfhelfer" and env.SLASH_NRFFOREVERHELPER2 == "/nrfhelper")
        env.SlashCmdList.NRFFOREVERHELPER("")
    end
    local function ring()
        local _, _, command = nrf.RingModel.action({kind="system",id="foreverhelper"})
        assert(command == "/run NoRushFlow_OpenForeverHelper()")
        env.NoRushFlow_OpenForeverHelper()
    end
    local function click(row, value)
        local b = row.button
        assert(panel.shown and row.shown and b.enabled and b.secure)
        assert(b.click == "LeftButtonUp" and b.attrs.useOnKeyDown == false)
        b:PostClick("RightButton", false)
        b:PostClick("LeftButton", true)
        assert(panel.shown and b.attrs[b.attrs.type] == value)
        -- Client dispatch occurs here, with the panel and button still visible.
        actionCount = actionCount + 1
        b:PostClick("LeftButton", false)
        assert(not panel.shown)
    end
    assert(not panel)
    ring()
    local rows = panel.rows
    assert(panel.parent == host and panel.hint.shown and panel.detail.shown and panel.height <= 110)
    assert(#rows == 0 and not panel.pages.shown)
    inventory[kit], uses[kit] = 1, 1229737
    inventory[943210], uses[943210] = 1, items[kit]
    inventory[bag], uses[bag] = hidden, items[bag]
    inventory[candle], uses[candle] = 1, hidden
    fire("BAG_UPDATE_DELAYED")
    assert(#rows == 0, "recipe, event item, unknown count and secret use are not actions")
    uses[kit], uses[candle], inventory[bag] = items[kit], items[candle], 1
    fire("BAG_UPDATE_DELAYED")
    assert(not panel.hint.shown and not panel.detail.shown and #rows == 3)
    for i, key in ipairs({"Lagerfeuer","Am Lager · Berufsobjekte","Schlafsack"}) do
        assert(rows[i].shown and rows[i].heading.shown and rows[i].heading.text == nrf.L[key])
        assert(rows[i].name.text == locale.." "..({kit,candle,bag})[i])
        assert(-rows[i].point[3]+38 < panel.height)
    end
    assert(rows[1].button.text == nrf.L.Aufstellen and rows[2].button.text == nrf.L.Benutzen)
    click(rows[1], "item:279981")
    -- Escape cancels targeting in game without an inventory event.
    open()
    click(rows[1], "item:279981")
    ring()
    click(rows[2], "item:279962")
    open()
    deadline = 110
    fire("BAG_UPDATE_COOLDOWN")
    assert(not rows[3].button.enabled and rows[3].button.attrs.type == nil)
    assert(rows[3].cooldown.finish == deadline and timers.deadline.delay > 10)
    rows[3].button:PostClick("LeftButton", false)
    assert(panel.shown)
    now = 111
    timers.deadline.fire()
    click(rows[3], "item:211527")
    assert(actionCount == 4)
    missingName, inventory = kit, {[kit]=1}
    open()
    assert(#rows == 0 and requests[kit] == 1 and not panel.detail.shown)
    missingName = nil
    fire("ITEM_DATA_LOAD_RESULT", kit)
    assert(rows[1].name.text == locale.." "..kit)
    inventory, uses = {[candle]=1}, {}
    open()
    assert(panel.hint.shown and #rows == 0 and requests[candle] == 1)
    fire("ITEM_DATA_LOAD_RESULT", candle)
    assert(requests[candle] == 1 and #rows == 0)
    uses[candle] = items[candle]
    fire("GET_ITEM_INFO_RECEIVED", candle)
    assert(rows[1].button.attrs.item == "item:279962")
    local old = rows[1]
    inventory = {}
    fire("BAG_UPDATE_DELAYED")
    assert(#rows == 0 and not old.shown and not old.button.attrs.item)
    learned = true
    fire("SPELLS_CHANGED")
    assert(rows[1].button.attrs.spell == "Legacy 818" and rows[1].button.attrs.type == "spell")
    click(rows[1], "Legacy 818")
    learned = false
    for _, id in ipairs(order) do inventory[id], uses[id] = 1, items[id] end
    ring()
    assert(not rows[1].button.attrs.spell and panel.pages.shown)
    local seen = {}
    for page = 1, 7 do
        assert(panel.page == page and rows[1].heading.shown)
        local n = 0
        for _, row in ipairs(rows) do
            assert(row.shown)
            local id = tonumber(row.button.attrs.item:match("^item:(%d+)$"))
            assert(items[id] and not seen[id])
            seen[id], n = true, n+1
        end
        assert(n == (page < 7 and 6 or 4))
        if page < 7 then panel.next:OnClick() end
    end
    for id in pairs(items) do assert(seen[id]) end
    local held = rows[1].button
    panel:OnMouseWheel(1)
    assert(panel.page == 6 and rows[1].button ~= held)
    assert(not held.enabled and not held.attrs.type and not held.attrs.item)
    held:PostClick("LeftButton", false)
    assert(panel.shown, "a stale release must not dismiss the new page")
    panel.prev:OnClick()
    assert(panel.page == 5)
    inventory = {[bag]=1}
    fire("BAG_UPDATE_DELAYED")
    assert(panel.page == 1 and not panel.pages.shown and rows[1].button.attrs.item == "item:211527")
    local previous = rows[1].button
    inventory[kit] = 1
    fire("BAG_UPDATE_DELAYED")
    assert(rows[1].button ~= previous and rows[2].button == previous and previous.attrs.item == "item:211527")
    locked = true
    fire("PLAYER_REGEN_DISABLED")
    inventory = {}
    fire("BAG_UPDATE_DELAYED")
    open()
    locked = false
    fire("PLAYER_REGEN_ENABLED")
    assert(not panel.shown)
    open()
    assert(#rows == 0 and panel.detail.shown and actionCount == 5)
end
for _, locale in ipairs({"deDE","enUS","enGB","esES","esMX","frFR","itIT","ptBR","ruRU","zhCN","zhTW","koKR"}) do run(locale) end
print("Forever camping: slash, ring, click order, 40 pairs, 7 pages, bags, combat and 12 locales OK")
