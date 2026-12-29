local _, Project = ...
-- Which leveling guide NoRushFlow works with (zentrale #72). Only NoRushFlow's own setting is stored. No guide is
-- switched on or off, none of its windows is moved and none of its saved data is written: RestedXP stores the place
-- of its window at logout from its anchors, and Azeroth Pilot puts its own window back by itself.
-- Part of "UI", which starts before "NRF": the card, the beacon and the menu all find it.
Project.Register("Both", "UI", function(_, UI, config)
local Choice = {}
Project.GuideChoice, UI.GuideChoice = Choice, Choice
local ui = config.account.ui
local listeners = {}
local FOREVER = Project.client == "Forever"
local GUIDES = {
    {id="zygor", name="Zygor", addon=FOREVER and "ZygorGuidesViewerForever" or "ZygorGuidesViewer"},
    {id="rxp", name="RestedXP", addon="RXPGuides"},
    {id="apr", name="Azeroth Pilot", addon="APR"},
}
if FOREVER then GUIDES[#GUIDES+1] = {id="fta", name="Follow The Arrow", addon="FollowTheArrow"} end
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

local function loaded(guide)
    local check = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not check then return false end
    local ok, on = pcall(check, guide.addon)
    return ok and on and true or false
end

local function find(id)
    for _, guide in ipairs(GUIDES) do if guide.id == id then return guide end end
end

function Choice.Loaded()
    local list = {}
    for _, guide in ipairs(GUIDES) do if loaded(guide) then list[#list+1] = guide end end
    return list
end

-- "auto", "none" or a guide, one choice for all characters. It holds until the player changes it: a chosen guide that this
-- character does not load is not replaced by Zygor. Only "auto" looks at what is loaded, on every character anew.
function Choice.Stored()
    local id = ui.guide
    return (id == "none" or find(id)) and id or "auto"
end

-- The guide in use. Without one the second value says why: "none", "absent", "missing" or "several".
function Choice.Current()
    local id = Choice.Stored()
    if id == "none" then return nil, "none" end
    if id ~= "auto" then
        local guide = find(id)
        if loaded(guide) then return guide end
        return nil, "absent"
    end
    local list = Choice.Loaded()
    if list[1] and list[1].id == "zygor" then return list[1] end
    if #list > 1 then return nil, "several" end
    return list[1], not list[1] and "missing" or nil
end

-- Zygor's card, arrow and beacon stay as they were unless the player chose something else.
function Choice.UsesZygor()
    local id = Choice.Stored()
    return id == "auto" or id == "zygor"
end

function Choice.OnChange(fn) listeners[#listeners+1] = fn end
local function tell() for _, fn in ipairs(listeners) do pcall(fn) end end

-- Worth showing: a guide is loaded, or a choice from another character holds here too.
function Choice.Offered() return #Choice.Loaded() > 0 or Choice.Stored() ~= "auto" end

function Choice.Set(id)
    if InCombatLockdown() then
        UI.Message(UI.L["Bitte nach dem Kampf erneut versuchen."])
        return false
    end
    if id ~= "auto" and id ~= "none" and not find(id) then return false end
    ui.guide = id ~= "auto" and id or nil
    tell()
    return true
end

function Choice.Next()
    local ids, now = {"auto"}, Choice.Stored()
    for _, guide in ipairs(Choice.Loaded()) do ids[#ids+1] = guide.id end
    ids[#ids+1] = "none"
    for i, id in ipairs(ids) do
        if id == now then return Choice.Set(ids[i % #ids + 1]) end
    end
    return Choice.Set("auto") -- The chosen guide is not loaded here.
end

function Choice.Text()
    local id = Choice.Stored()
    if id == "none" then return tr("Kein Guide", "No guide") end
    local guide, why = Choice.Current()
    if id ~= "auto" then return find(id).name .. (guide and "" or " · " .. tr("hier nicht geladen", "not loaded here")) end
    return tr("Automatisch", "Automatic") .. (guide and " · " .. guide.name
        or why == "several" and " · " .. tr("Bitte wählen", "Please choose") or "")
end

function Choice.Label() return tr("Guide für alle Charaktere", "Guide for all characters") .. ": " .. Choice.Text() end
function Choice.Announce() UI.Message(Choice.Label()) end

local function hint()
    local _, why = Choice.Current()
    if why ~= "several" then return end
    UI.Message(tr("Mehrere Guides sind aktiv. NoRushFlow nutzt keinen davon, bis du mit /nrf einen auswählst.",
        "Several guides are active. NoRushFlow uses none of them until you choose one with /nrf."))
end

function Choice.Command(value)
    local id = value == "" and "" or value:match("^%s*(%a+)%s*$")
    if id ~= "" and not (id and Choice.Set(id)) then
        local ids = {"auto", "none"}
        for _, guide in ipairs(GUIDES) do ids[#ids+1] = guide.id end
        return UI.Message("/nrf ui guide " .. table.concat(ids, " | "))
    end
    Choice.Announce()
end

-- One button in the UI options of the earlier menu, `y` below the top of the section. Returns the room it takes: none without a choice.
function Choice.Attach(section, style, y)
    if not Choice.Offered() then return 0 end
    local b = CreateFrame("Button", nil, section, "UIPanelButtonTemplate")
    b:SetSize(340, 24)
    b:SetPoint("TOPLEFT", 0, -y - 4)
    style.Button(b)
    local function show()
        b:SetText(Choice.Label())
        if b.NRFFitLabel then b:NRFFitLabel() end
    end
    b:SetScript("OnClick", function() Choice.Next() end)
    Choice.OnChange(show)
    show()
    section.guideChoice = b
    return 32
end

local events, ready = CreateFrame("Frame"), false
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" then
        ready = true
        return C_Timer.After(3, hint)
    end
    -- A guide loaded later on: only the display follows, the choice stays.
    if not ready then return end
    for _, guide in ipairs(GUIDES) do if guide.addon == name then return tell() end end
end)
end)
