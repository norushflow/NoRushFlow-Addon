-- Bag window smoke test with stub frames: dormant switch, layout from a fake bag, combat rule, hooks.
local combat, now = false, 1
local timers, hooks, created = {}, {}, {}
local function stub(extra)
    local o = {shown = false}
    return setmetatable(o, {__index = function(t, k)
        if extra and extra[k] then return extra[k] end
        if type(k) == "string" and (k:sub(1, 3) == "nrf" or k == "NewItemTexture" or k == "BattlepayItemTexture" or k == "flashAnim" or k == "newitemglowAnim") then return nil end
        if k == "Show" then return function(self) self.shown = true if rawget(self,"scripts") and self.scripts.OnShow then self.scripts.OnShow(self) end end end
        if k == "Hide" then return function(self) local was = self.shown self.shown = false if was and rawget(self,"scripts") and self.scripts.OnHide then self.scripts.OnHide(self) end end end
        if k == "SetShown" then return function(self, on) self.visibility = on and true or false end end -- noted only, the rest of this test counts Show
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetScript" then return function(self, n, f) rawset(self,"scripts", rawget(self,"scripts") or {}) self.scripts[n] = f end end
        if k == "GetText" then return function(self) return rawget(self,"text") or "" end end
        if k == "SetText" then return function(self, v) rawset(self, "text", v) end end
        if k == "CreateTexture" or k == "CreateLine" then
            -- Like the client: sublevels outside -8..7 raise an error.
            return function(_, _, _, _, sub)
                assert(sub == nil or (sub >= -8 and sub <= 7), "sublevel must be between -8 and 7: " .. tostring(sub))
                return stub()
            end
        end
        if k == "CreateFontString" then return function() return stub() end end
        if k == "GetNumPoints" then return function() return 0 end end
        -- Geometry for the layout test: anchors and sizes are recorded.
        if k == "SetPoint" then return function(self, ...) rawset(self, "pts", rawget(self, "pts") or {}); table.insert(self.pts, {...}) end end
        if k == "ClearAllPoints" then return function(self) rawset(self, "pts", {}) end end
        if k == "SetSize" then return function(self, w, h) rawset(self, "w", w); rawset(self, "h", h) end end
        if k == "SetWidth" then return function(self, w) rawset(self, "w", w) end end
        if k == "SetHeight" then return function(self, h) rawset(self, "h", h) end end
        if k == "GetWidth" then return function(self) return rawget(self, "w") end end
        return function() return nil end
    end})
end
local items = {
    [1] = {itemID = 10, stackCount = 5, quality = 1, iconFileID = 1, hyperlink = "a"},
    [2] = {itemID = 11, stackCount = 1, quality = 4, iconFileID = 2, hyperlink = "b"},
    [3] = {itemID = 12, stackCount = 1, quality = 0, iconFileID = 3, hyperlink = "c"},
}
local classes = {[10] = 0, [11] = 2, [12] = 15}
local tooltipPost
local env = setmetatable({
    C_Bank = {FetchPurchasedBankTabData = function() return {{}, {}} end, FetchBankLockedReason = function() return nil end},
    TooltipDataProcessor = {AddTooltipPostCall = function(_, fn) tooltipPost = fn end},
    Enum = {TooltipDataType = {Item = 0}, PlayerInteractionType = {GuildBanker = 10}, BankType = {Character = 1, Account = 2}, BagIndex = {CharacterBankTab_1 = 6, CharacterBankTab_2 = 7,
        AccountBankTab_1 = 12, AccountBankTab_2 = 13, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5}},
    GetLocale = function() return "enUS" end,
    C_AddOns = {IsAddOnLoaded = function() return false end},
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end,
        GetContainerItemInfo = function(bag, slot) return bag == 0 and items[slot] or nil end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and 2 or 0 end,
    },
    C_Item = {IsEquippableItem = function(l) return l == "b" end, GetDetailedItemLevelInfo = function() return 500 end, GetItemInfoInstant = function(id) if type(id) == "string" then id = ({a = 10, b = 11, c = 12})[id] end return id, nil, nil, nil, nil, classes[id] end,
        GetItemNameByID = function(id) return "Item" .. id end},
    C_NewItems = {IsNewItem = function() return false end, ClearAll = function() end},
    C_Timer = {After = function(_, f) timers[#timers + 1] = f end},
    CreateFrame = function(kind, name, _, template) local f = stub() f.kind = kind f.name = name created[#created + 1] = f
        if name then _G_NAMED = f end return f end,
    InCombatLockdown = function() return combat end,
    GetTime = function() return now end,
    hooksecurefunc = function(name, fn) hooks[name] = fn end,
    UnitName = function() return "Ann" end, GetRealmName = function() return "R1" end,
    GetNormalizedRealmName = function() return "R1" end, UnitClass = function() return "Mage", "MAGE" end,
    UnitFactionGroup = function() return "Alliance" end, GetMoney = function() return 100 end,
    C_CurrencyInfo = {GetCoinTextureString = function() return "1s" end}, time = os.time, tinsert = table.insert, UISpecialFrames = {},
    SetItemButtonTexture = function() end, SetItemButtonCount = function() end, SetItemButtonQuality = function() end,
    SetItemButtonDesaturated = function() end, SlashCmdList = {},
    GetNumGuildBankTabs = function() return 1 end, GetGuildBankTabInfo = function() return "T", 1, true end,
    GetGuildBankItemInfo = function(_, slot) if slot == 1 then return 1234, 4, false, false, 1 end end,
    GetGuildBankItemLink = function(_, slot) return slot == 1 and "b" or nil end,
    QueryGuildBankTab = function() end, GetGuildBankMoney = function() return 77 end, GetGuildInfo = function() return "Gilde" end,
    PickupGuildBankItem = function(t, s) _G_PICKED = t .. ":" .. s end, AutoStoreGuildBankItem = function() end,
    ToggleAllBags = function() end, ToggleBackpack = function() end, OpenAllBags = function() end, CloseAllBags = function() end,
    ContainerFrameCombinedBags = stub(),
}, {__index = _G})
env._G = env
local function load(path)
    return setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
end
-- NRF_BAGS_FOREVER=1: the Forever adapter (same window, Forever look).
local forever = os.getenv("NRF_BAGS_FOREVER")
local nrf = {client = os.getenv("NRF_BAGS_FOREVER") and "Forever" or "Retail"}
load("Shared/Modules/Bags.lua")("NoRushFlow", nrf)
local chunk = load(forever and "Forever/Modules/Bags.lua" or "Retail/Modules/Bags.lua")
assert(loadfile("Shared/Modules/NRFBagStore.lua"))("NoRushFlow", nrf)
assert(loadfile("Shared/Modules/NRFBagLayout.lua"))("NoRushFlow", nrf)
local loader
nrf.Register = function(_, _, load) loader = load end
chunk("NoRushFlow", nrf)
local UI = {Style = {Button = function() end, Panel = function() end, Close = function() end, Color = setmetatable({}, {__index = function() return {1, 1, 1, 1} end})},
    Text = function() return stub() end, Foreign = function(f, fn) return pcall(fn, f) end, Message = function(m) if os.getenv("NRF_BAGS_DEBUG") then print(m) end end}
local config = {account = {}}
local drawn = {}
if forever then
    UI.Style.Window = function() drawn.window = true end
    UI.Style.Divider = function() drawn.divider = true return stub() end
    UI.Style.Font = function() end
    env.CreateFont = function() return stub() end
    env.ContainerFrame2 = stub({GetID = function() return -1 end, SetAlpha = function() drawn.keyringHidden = true end})
end
-- NRF_BAGS_PRESET=1: the same walk-through with the Aurora Kompakt look (cut-corner window, octagon slots).
if os.getenv("NRF_BAGS_PRESET") then
    local color = {.5, .5, .5, 1}
    local palette = setmetatable({}, {__index = function() return color end})
    nrf.AuroraMenu = function() return {Palette = palette} end
    UI.Kompakt = {active = true}
    UI.Style.Font = function() end
    env.CreateFont = function() return stub() end
    env.ITEM_QUALITY_COLORS = {[4] = {r = .6, g = .2, b = .9}}
    local shape
    local shapeLoader
    local shapeEnv = setmetatable({CreateFrame = env.CreateFrame}, {__index = _G})
    local shapeNrf = {Register = function(_, _, fn) shapeLoader = fn end}
    assert(loadfile("Retail/Modules/Kompakt/Shape.lua"))
    local chunkShape = setfenv and setfenv(assert(loadfile("Retail/Modules/Kompakt/Shape.lua")), shapeEnv)
        or assert(loadfile("Retail/Modules/Kompakt/Shape.lua", "t", shapeEnv))
    chunkShape("NoRushFlow", shapeNrf)
    shapeLoader("NoRushFlow", UI)
    nrf.KompaktShape = assert(shapeNrf.KompaktShape)
end
-- NRF_BAGS_FAIL_SKIN=1 (with the preset): every decoration call fails on purpose, the window must work anyway.
if os.getenv("NRF_BAGS_FAIL_SKIN") then
    env.NRF_BAGS_FAIL_SKIN = true
    local shape = nrf.KompaktShape
    for _, key in ipairs({"Plate", "Button", "Glyph", "Octagon", "Line"}) do shape[key] = function() error("boom " .. key) end end
end
loader("NoRushFlow", UI, config)
assert(nrf.ToggleBags and hooks.ToggleAllBags and hooks.OpenAllBags and hooks.CloseAllBags)
local function flush() local list = timers timers = {} for _, f in ipairs(list) do f() end end

-- First B press after login, with no earlier user action outside combat.
local function event(name)
    for _, f in ipairs(created) do
        if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, name) end
    end
end
local function slotCount()
    local count = 0
    for _, f in ipairs(created) do
        if f.kind == "ItemButton" and f.shown then count = count + 1 end
    end
    return count
end
local combined, split, cleared = 1, 1, 0
env.ContainerFrameCombinedBags.SetAlpha = function(_, value) combined = value end
env.ContainerFrame1 = stub({SetAlpha = function(_, value) split = value end})
env.C_NewItems.ClearAll = function() cleared = cleared + 1 end
if os.getenv("NRF_BAGS_TUTORIAL") then
    -- Zentrale #30: Blizzard's bag functions (live 12.1.7, separate bags) and the equipment tutorial of
    -- Exile's Reach, which reopens and resets the bags whenever one of them opens or closes.
    local chunk = assert(loadstring([[
        local env, hooks, state, after = ...
        local function hook(name) if hooks[name] then hooks[name]() end end
        function env.IsAnyBagOpen() return state.open end
        local function show() state.open = true if state.tutorial then state.tutorial.BagOpened() end end
        local function OpenBackpack() if not state.open then env.ToggleBackpack() end end
        local function OpenAllBagsInternal() OpenBackpack() local _ = 1 end
        local close = {} -- called as CloseAllBags so the name is in the stack like in the client
        function close.CloseAllBags()
            if state.open then state.open = false if state.tutorial then state.tutorial.BagClosed() end end
            hook("CloseAllBags")
        end
        function env.CloseAllBags() close.CloseAllBags() return true end
        function env.ToggleBackpack()
            if state.open then env.CloseAllBags() else show() end
            hook("ToggleBackpack")
            local _ = 1
        end
        function env.OpenAllBags() if not state.open then OpenAllBagsInternal() end hook("OpenAllBags") local _ = 1 end
        function env.ToggleAllBags()
            if state.open then env.CloseAllBags() else OpenAllBagsInternal() end
            hook("ToggleAllBags")
            local _ = 1
        end
    ]], "@ContainerFrame.lua"))
    local state = {open = false}
    env.debugstack = function(level) return (debug.traceback("", level + 1)) end
    chunk(env, hooks, state)
    local function shown() return _G_NAMED and _G_NAMED.name == "NRFBagWindow" and _G_NAMED.shown or false end
    local function press(name, expected, label)
        now = now + 1
        env[name]()
        for _ = 1, 6 do now = now + .1 flush() assert(shown() == expected, name .. ": " .. label) end
        assert(not state.open, "Blizzard's bags stay closed")
    end
    now = 20
    press("ToggleAllBags", true, "B opens") press("ToggleAllBags", false, "B closes")
    press("ToggleBackpack", true, "backpack key opens") press("ToggleBackpack", false, "backpack key closes")
    press("ToggleAllBags", true, "B opens")
    press("OpenAllBags", true, "a window that opens all bags must not close the own one")
    press("ToggleAllBags", false, "B closes")
    local helper = assert(loadstring([[
        local env = ...
        return {CloseAllBags = function() env.CloseAllBags() local _ = 1 end, OpenAllBags = function() env.OpenAllBags() local _ = 1 end}
    ]], "@Blizzard_TutorialHelper.lua"))(env)
    local T = {}
    function T.Reset() helper.CloseAllBags() T.all = false end
    function T.BagClosed() T.Reset() end
    function T.BagOpened()
        if T.all then return end
        T.all = true
        env.C_Timer.After(.1, function() T.all = true helper.OpenAllBags() end)
    end
    state.tutorial = T
    press("ToggleAllBags", true, "B opens during the tutorial and the window stays")
    now = now + 1 T.Reset() flush()
    assert(shown(), "opening the character window during the tutorial keeps the bags")
    press("ToggleAllBags", false, "the next B closes")
    press("ToggleAllBags", true, "and opens again")
    -- Retail, "You found a new piece of gear! Press B": the tutorial asks for open bags and starts over when one closes. With
    -- Blizzard's bags closed below the window it came back forever and blocked every later hint (zentrale #52).
    if shown() then press("ToggleAllBags", false, "closed again") end
    local gear, restarts = {IsActive = true}, 0
    function T.Reset() restarts = restarts + 1 helper.CloseAllBags() T.all = false end
    env.TutorialManager = {GetTutorial = function(_, name) return name == "ChangeEquipment" and gear or nil end}
    T.Reset() for _ = 1, 3 do now = now + .1 flush() end
    restarts, now = 0, now + 1
    env.ToggleAllBags() for _ = 1, 6 do now = now + .1 flush() end
    if not os.getenv("NRF_BAGS_FOREVER") then
        assert(shown() and state.open and restarts == 0, "the gear tutorial finds open bags and moves on")
        now = now + 1 env.ToggleAllBags() for _ = 1, 6 do now = now + .1 flush() end
        assert(not shown() and not state.open, "B closes both")
    else
        assert(shown() and not state.open, "Forever as before")
        press("ToggleAllBags", false, "B closes")
    end
    gear.IsActive = false
    press("ToggleAllBags", true, "after the tutorial Blizzard's bags are closed as before")
    assert(not config.account.bags.lastError, config.account.bags.lastError)
    print("test_bags_window: tutorial ok")
    return
end
if os.getenv("NRF_BAGS_LOGIN_COMBAT") then
    -- Loading the UI during combat must not create protected buttons.
    combat, now = true, 10
    event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD")
    hooks.ToggleAllBags()
    flush()
    assert(not _G_NAMED and combined == 1 and split == 1, "unsafe combat initialization")
    combat = false
    event("PLAYER_REGEN_ENABLED")
elseif os.getenv("NRF_BAGS_LATE_SLOTS") then
    local getSlots = env.C_Container.GetContainerNumSlots
    env.C_Container.GetContainerNumSlots = function() return 0 end
    event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD")
    flush()
    assert(not _G_NAMED, "zero slots should not mark the inventory ready")
    env.C_Container.GetContainerNumSlots = getSlots
    event("BAG_UPDATE_DELAYED")
else
    event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD")
end
flush(); flush()
assert(not (_G_NAMED and _G_NAMED:IsShown()), "window flashed during preparation")
assert(combined == 1 and split == 1 and cleared == 0, "preparation changed Blizzard bags or new items")
local before = #created
local moved = false
for _, f in ipairs(created) do
    for _, key in ipairs({"SetPoint","ClearAllPoints","SetSize","SetWidth","SetHeight","SetAllPoints"}) do
        local original = f[key]
        f[key] = function(...)
            if combat then moved = true end
            return original(...)
        end
    end
end
combat, now = true, 12
hooks.ToggleAllBags()
flush()
assert(_G_NAMED and _G_NAMED:IsShown(), "first B in combat fell back to Blizzard")
assert(slotCount() == 4, "expected three items and a free slot")
assert(combined == 0 and split == 0, "native bags still visible")
now = 13
hooks.ToggleAllBags()
flush()
assert(not _G_NAMED:IsShown(), "second B did not close the window")
assert(#created == before and not moved, "frames created or moved in combat")
combat = false
event("PLAYER_REGEN_ENABLED")
flush(); flush()
assert(combined == 1 and split == 1, "native alpha not restored after combat")
assert(not config.account.bags.lastError, config.account.bags.lastError)
-- Transmog status on gear: missing, collected, no use for this character.
do
    local record = {appearanceIsCollected = false}
    env.C_TransmogCollection = {GetItemInfo = function() return 1, 2 end,
        GetAppearanceInfoBySource = function() return record end}
    local function show()
        -- Twice: opening repaints every button, and the window ends as it was.
        for _ = 1, 2 do nrf.ToggleBags(); flush(); flush() end
        for _, f in ipairs(created) do
            local mark = rawget(f, "nrfMog")
            if mark and rawget(mark, "state") then return mark.state end
        end
    end
    assert(show() == "missing", "unknown look")
    record = {appearanceIsCollected = true}
    assert(show() == "collected", "known look")
    record = {appearanceIsCollected = false, canDisplayOnPlayer = false}
    assert(show() == "foreign", "no use for this character")
    -- Mail on a rogue: the account can learn it, so it is missing; learning it repaints without reopening.
    env.C_TransmogCollection.AccountCanCollectSource = function() return true, true end
    record = {appearanceIsCollected = false, isAnySourceValidForPlayer = false}
    assert(show() == "missing", "learnable by using it")
    record = {appearanceIsCollected = true}
    for _, f in ipairs(created) do
        if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "TRANSMOG_COLLECTION_SOURCE_ADDED", 2) end
    end
    flush()
    local repainted
    for _, f in ipairs(created) do
        local mark = rawget(f, "nrfMog")
        if mark and rawget(mark, "state") then repainted = mark.state; break end
    end
    assert(repainted == "collected", "repainted after learning: " .. tostring(repainted))
    do
        local lines = {}
        nrf.Inline = nrf.Inline or function(_, english) return english end
        local previous, tip = env.GameTooltip, {}
        env.GameTooltip = tip
        tip.GetPrimaryTooltipData = function() return {hyperlink = "item:1", id = 1} end
        tip.AddLine = function(_, text) lines[#lines + 1] = text end
        tip.AddDoubleLine = function() end
        tooltipPost(tip)
        assert(lines[1] == "Transmog: gesammelt" or lines[1] == "Transmog: collected", "tooltip line: " .. tostring(lines[1]))
        env.GameTooltip = previous
    end
    env.C_TransmogCollection = nil
end
-- A hidden inventory update uses the existing snapshot scan. Changed slots update the layout.
local reads, getItem = 0, env.C_Container.GetContainerItemInfo
env.C_Container.GetContainerItemInfo = function(...) reads = reads + 1; return getItem(...) end
event("BAG_UPDATE_DELAYED")
event("BAG_UPDATE_DELAYED")
flush(); flush()
assert(reads == 5, "unexpected scans of the closed inventory: " .. reads)
env.C_Container.GetContainerItemInfo = getItem
items[4] = items[1]
event("BAG_UPDATE_DELAYED")
flush(); flush()
assert(slotCount() == 5 and not _G_NAMED:IsShown(), "hidden loot update missed")
items[4] = nil
event("BAG_UPDATE_DELAYED")
flush(); flush()
now = 1

hooks.ToggleAllBags()
flush()
local win = _G_NAMED
assert(win and win:IsShown(), "window opens")
-- Window geometry (preset): header row, tab row and content never overlap and everything lies inside the window.
if os.getenv("NRF_BAGS_PRESET") then
    local W = rawget(win, "w")
    assert(type(W) == "number" and W >= 400, "window width " .. tostring(W))
    local function box(f)
        local pts = rawget(f, "pts")
        local p = pts and pts[1]
        assert(p and p[1] == "TOPLEFT" or p[1] == "TOPRIGHT", "anchored from the top")
        local w, h = rawget(f, "w") or 0, rawget(f, "h") or 0
        local x = p[1] == "TOPLEFT" and p[4] or W + p[4] - w
        return {l = x, r = x + w, t = p[5], b = p[5] - h}
    end
    local search, close, content, tabsBox = nil, nil, nil, {}
    for _, f in ipairs(created) do
        if f.kind == "EditBox" then search = box(f) end
        if f.kind == "Button" and rawget(f, "w") == 24 then close = box(f) end
        if f.kind == "Frame" and rawget(f, "pts") and rawget(f, "pts")[1] and rawget(f, "pts")[1][5] and rawget(f, "pts")[1][5] < -60 and rawget(f, "pts")[1][1] == "TOPLEFT" then content = rawget(f, "pts")[1][5] end
        if f.kind == "Button" and (rawget(f, "text") == "Bags" or rawget(f, "text") == "Characters") and rawget(f, "w") and rawget(f, "w") >= 70 and rawget(f, "h") == 22 then tabsBox[#tabsBox + 1] = box(f) end
    end
    assert(search and close and content and #tabsBox >= 2, "header elements found: " .. tostring(search) .. tostring(close) .. tostring(content) .. #tabsBox)
    local titleRight = 12 + 6 + 120 -- left edge of the title plus a generous text width
    assert(search.l > titleRight + 8, "search clear of the title")
    assert(close.l >= search.r + 6 and close.r <= W - 4 and close.t <= -4, "close button clear of the search and inside")
    assert(search.t <= -4 and search.b >= -36, "search inside the header band (36 px)")
    table.sort(tabsBox, function(a, b) return a.l < b.l end)
    assert(tabsBox[1].l == 12 and tabsBox[1].t <= -40, "first tab at the left padding, below the header")
    for i = 2, #tabsBox do assert(tabsBox[i].l >= tabsBox[i - 1].r + 4, "tabs do not overlap and leave no gap bigger than the visible ones") end
    assert(tabsBox[#tabsBox].r <= W - 12, "tabs inside the window")
    for _, t in ipairs(tabsBox) do assert(t.b >= content + 6, "tab row clear of the content: " .. t.b .. " vs " .. content) end
end
-- Three items plus one reachable empty slot become buttons: consumable, equipment, junk sections.
local shown = 0
for _, f in ipairs(created) do if f.kind == "ItemButton" and f.shown then shown = shown + 1 end end
assert(shown == 4, shown)
-- Same keypress, second hook: no double toggle.
hooks.ToggleAllBags()
assert(win:IsShown())
-- A closed search with no results must not leave the next combat window empty.
for _, f in ipairs(created) do
    if f.kind == "EditBox" then
        f:SetText("no match here")
        f.scripts.OnTextChanged(f, true)
    end
end
flush()
assert(slotCount() == 0)
-- A place that asks for a width (Retail: both meters below the window) gets exactly that width; the gaps take up the rest.
do
    local ns = nrf
    for _, f in ipairs(created) do if f.kind == "EditBox" then f:SetText("") f.scripts.OnTextChanged(f, true) end end
    flush()
    local natural = rawget(win, "w")
    local meters = natural + 27
    ns.KompaktBagWidth = function() return meters end
    ns.RefreshBagAnchor() flush()
    assert(rawget(win, "w") == meters, "window " .. tostring(rawget(win, "w")))
    -- Meters far wider than twelve tiles allow: the window keeps its own width.
    ns.KompaktBagWidth = function() return natural + 400 end
    ns.RefreshBagAnchor() flush()
    assert(rawget(win, "w") == natural)
    ns.KompaktBagWidth = nil
    ns.RefreshBagAnchor() flush()
    for _, f in ipairs(created) do if f.kind == "EditBox" then f:SetText("no match here") f.scripts.OnTextChanged(f, true) end end
    flush()
end
now = 2
hooks.CloseAllBags()
flush()
assert(not win:IsShown() and slotCount() == 4, "closed search left a filtered combat layout")
-- In combat with a built layout the window opens and only repaints.
now = 3
hooks.OpenAllBags(); flush()
combat = true
items[4] = {itemID = 10, stackCount = 1, quality = 1, iconFileID = 1, hyperlink = "a"}
env.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end
local before = shown
hooks.OpenAllBags(); flush()
combat = false
flush()
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BAG_UPDATE_DELAYED") end end
flush()
assert(config.account.bags.chars["Ann-R1"].locations.bags, "bags snapshot stored")
-- Bank: opening the banker switches to the bank view and stores bank and warband.
env.C_Container.GetContainerNumSlots = function(bag) return (bag == 0 or bag == 6 or bag == 12) and 5 or 0 end
env.C_Container.GetContainerItemInfo = function(bag, slot)
    if bag == 6 and slot == 1 then return {itemID = 50, stackCount = 3, quality = 1, iconFileID = 5} end
    if bag == 12 and slot == 1 then return {itemID = 60, stackCount = 2, quality = 1, iconFileID = 6} end
    return bag == 0 and items[slot] or nil
end
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BANKFRAME_OPENED") end end
flush()
local data = config.account.bags
assert(data.chars["Ann-R1"].locations.bank.items[1].id == 50, "bank stored")
assert(data.shared.warband.items[1].id == 60, "warband stored once, shared")
assert(select(1, nrf.BagStoreInstance:Count(50)) == 3)
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "BANKFRAME_CLOSED") end end
-- Character view: another character's stored items show on plain buttons.
nrf.BagStoreInstance:SetCharacter("Bob-R1", {name = "Bob", realm = "R1", class = "WARRIOR", money = 5})
nrf.BagStoreInstance:Snapshot("Bob-R1", "bags", {{id = 10, count = 4, quality = 1}, {id = 11, count = 1, quality = 4}}, 10)
local tab
for _, f in ipairs(created) do if rawget(f, "text") == "Characters" then tab = f end end
assert(tab, "characters tab exists")
tab.scripts.OnClick(tab)
flush()
local plainShown = 0
for _, f in ipairs(created) do if f.kind == "Button" and f.itemID and f.shown then plainShown = plainShown + 1 end end
assert(plainShown == 2, plainShown)
-- Tooltip counts come from the store across characters.
local total = nrf.BagStoreInstance:Count(10)
assert(total >= 4)
-- Guild bank: opens in the window, one tile per item plus a free slot, clicks go to the real slot.
for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10) end end
flush()
local guildTiles = {}
for _, f in ipairs(created) do if f.kind == "Button" and f.gtab and f.shown then guildTiles[#guildTiles + 1] = f end end
assert(#guildTiles == 2, #guildTiles)
guildTiles[1].scripts.OnClick(guildTiles[1], "LeftButton")
assert(_G_PICKED == "1:1")
assert(config.account.bags.shared["guild:Gilde"], "guild bank stored")
-- Astra review B9 and B10. The tab of the guild bank leads back to it.
do
    local function event(...) for _, f in ipairs(created) do if rawget(f, "scripts") and f.scripts.OnEvent then f.scripts.OnEvent(f, ...) end end flush() end
    local function tab(text) for _, f in ipairs(created) do if rawget(f, "text") == text and f.scripts.OnClick then return f end end error(text) end
    local guild = tab("Guild Bank")
    assert(guild.visibility == true, "the tab of the guild bank is hidden")
    tab("Bags").scripts.OnClick(tab("Bags")) flush() assert(guild.visibility == true, "no way back from the bags")
    guild.scripts.OnClick(guild) flush()
    local function kept() local n = 0 for _ in ipairs(config.account.bags.shared["guild:Gilde"].items) do n = n + 1 end return n end
    assert(kept() == 1)
    -- Nothing answered yet: an empty view proves nothing. Answered: the last stack is gone.
    local item, tabs, rights = env.GetGuildBankItemInfo, 1, {true, true}
    env.GetNumGuildBankTabs = function() return tabs end
    env.GetGuildBankTabInfo = function(i) return "T", 1, rights[i] end
    env.GetGuildBankItemInfo = function() end
    local function visit() event("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10) event("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 10) end
    visit() assert(kept() == 1, "an answer still to come counts as empty")
    event("GUILDBANKBAGSLOTS_CHANGED") assert(kept() == 0, "the last stack stays in the stored contents")
    -- WoW shows a stack but does not tell its link yet: the last certain contents of that tab stay, whole and only once. Another tab is stored
    -- all the same, a tab that is really empty as well, and the link ends it. Without stored contents nothing incomplete is stored.
    do
        local link = env.GetGuildBankItemLink
        local function stored(bag) local n = 0 for _, i in ipairs(config.account.bags.shared["guild:Gilde"].items) do if i.bag == bag then n = n + 1 end end return n end
        local function answer(n) for _ = 1, n do event("GUILDBANKBAGSLOTS_CHANGED") end end
        env.GetGuildBankItemInfo = item visit() assert(kept() == 1)
        env.GetGuildBankItemLink = function() end visit() answer(1) assert(kept() == 1, "a stack without its link counts as gone")
        env.GetGuildBankItemLink = link answer(1) assert(kept() == 1)
        local full = {{1, 2}, {1}}
        env.GetGuildBankItemInfo = function(t, slot) for _, s in ipairs(full[t]) do if s == slot then return 1234, 4, false, false, 1 end end end
        env.GetGuildBankItemLink, tabs = function(_, slot) return slot <= 3 and "b" or nil end, 2
        visit() answer(2) assert(stored(1) == 2 and stored(2) == 1, "both tabs")
        local all = env.GetGuildBankItemLink
        env.GetGuildBankItemLink, full[2] = function(t, slot) if t == 2 or slot ~= 2 then return all(t, slot) end end, {}
        visit() answer(2) assert(stored(1) == 2, "one link missing: tab 1 holds " .. stored(1)) assert(stored(2) == 0, "the empty tab next to it")
        full[1] = {1} answer(1) assert(stored(1) == 1, "the unnamed stack was taken out")
        -- A caged pet never becomes an item and does not hold up its tab.
        full[1] = {1, 5} env.GetGuildBankItemLink = function(_, slot) return slot == 5 and "|Hbattlepet:868:1|h[Pet]|h" or "b" end
        local instant = env.C_Item.GetItemInfoInstant env.C_Item.GetItemInfoInstant = function(l) if not l:find("battlepet") then return instant(l) end end
        full[1] = {5} answer(1) assert(stored(1) == 0, "a pet keeps an old stack alive")
        env.C_Item.GetItemInfoInstant = instant
        config.account.bags.shared["guild:Gilde"], full[1] = nil, {1}
        env.GetGuildBankItemLink = function() end visit() answer(2) assert(stored(1) == 0)
        env.GetGuildBankItemLink = link answer(1) assert(stored(1) == 1, "read in the end")
        full[1] = {} answer(1) assert(kept() == 0)
    end
    -- A tab this character may not look into keeps what another one has seen, also when the other tab is empty.
    env.GetGuildBankItemInfo, tabs = function(i, slot) if slot == 1 then return 1234, 4, false, false, 1 end end, 2
    visit() assert(kept() == 2)
    rights[2], env.GetGuildBankItemInfo = false, function() end
    visit() event("GUILDBANKBAGSLOTS_CHANGED") assert(kept() == 1 and config.account.bags.shared["guild:Gilde"].items[1].bag == 2, "missing rights")
    rights[1] = false visit() event("GUILDBANKBAGSLOTS_CHANGED") assert(kept() == 1, "no rights at all")
    event("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 10) assert(guild.visibility == false, "away from the banker")
    env.GetGuildBankItemInfo = item
    -- Without Blizzard's menu the button goes through all the other characters, one after the other.
    local chars, menu, asked = tab("Characters"), env.MenuUtil, {}
    env.MenuUtil = nil
    local store, items = nrf.BagStoreInstance
    items = store.CharacterItems store.CharacterItems = function(self, key) asked[#asked + 1] = key return items(self, key) end
    for _, count in ipairs({1, 2}) do
        if count == 2 then store:SetCharacter("Zweiter-Test", {name = "Zweiter", realm = "Test"}) end
        asked = {} for _ = 1, 4 do chars.scripts.OnClick(chars) flush() end
        local seen, n = {}, 0 for _, key in ipairs(asked) do if not seen[key] then seen[key] = true n = n + 1 end end
        assert(n == count, count .. " characters, seen " .. n)
    end
    env.MenuUtil, store.CharacterItems = menu, items
    -- As before this part: the guild bank with one tab is open.
    tabs, rights = 1, {true} visit()
end
-- Dormant while Baganator is loaded.
env.C_AddOns.IsAddOnLoaded = function(n) return n == "Baganator" end
hooks = {}
loader("NoRushFlow", UI, {account = {}})
assert(not hooks.ToggleAllBags, "dormant next to Baganator")
if os.getenv("NRF_BAGS_FAIL_SKIN") then
    assert(type(nrf.bagSkinErrors) == "table" and #nrf.bagSkinErrors >= 3, "skin errors are recorded, not raised")
end
if forever then
    assert(drawn.window and drawn.divider, "Forever look drawn")
    assert(not drawn.keyringHidden, "the key ring stays visible")
    assert(#nrf.bagSkinErrors == 0, tostring(nrf.bagSkinErrors[1]))
end
print("test_bags_window: ok")
