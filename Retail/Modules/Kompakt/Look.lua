local _, Project = ...
if Project.client ~= "Retail" then return end
-- The approved Forever look for Retail (zentrale #52). It is a style of its own next to the Retail style: windows, minimap, auras,
-- menus and tooltips ask for it, unit frames, cast bars, class resources and action bars never do and keep their colours.
-- "Design: bisher" (account.ui.design = "classic") or a client without the look leaves everything as it was.
local serial = 0
local function chain(first, second)
    return function(_, key)
        local value = first[key]
        if value == nil then value = second[key] end
        return value
    end
end

-- Builds the look for one Retail base style (menus or HUD), or nothing with the earlier design.
function Project.RetailLook(base)
    if not Project.ForeverLook or not Project.CreateForeverStyle then return end
    if base.lookStyle then return base.lookStyle end
    local aurora = Project.AuroraMenu(base)
    serial = serial + 1
    local style = Project.CreateForeverStyle("NoRushFlow", "Retail" .. serial)
    local menu = style.menu
    if not menu then return end
    -- Parts only the Retail windows know keep working.
    setmetatable(menu, {__index = chain(style, aurora)})
    setmetatable(menu.Color, {__index = chain(style.Color, aurora.Color)})
    menu.mondstahl = false
    base.lookStyle = style
    return style
end

---------------------------------------------------------------------------------------------------
-- The arrangement of Forever as the one Edit Mode layout "NoRushFlow" (zentrale #77). Bars 1 to 4, stance and pet bar always
-- come from the shipped layout, never from an older one: a copy of the old rows stayed swapped for good. Everything else the
-- player arranged is kept; a bar that hangs on a frame which moves away gets the same place as a fixed one first.
---------------------------------------------------------------------------------------------------
local Layout = {NAME = "NoRushFlow", OLD_NAME = "NoRushFlow Astra"}
Project.LookLayout = Layout
local ACTION_BAR = 0
-- system, Lua index (nil: the only one), point, relative frame, relative point, x, y (Forever test.25, minimap never "default").
Layout.Rules = {
    {2, nil, "TOPRIGHT", "UIParent", "TOPRIGHT", 0, 0},
    {6, 1, "TOPRIGHT", "MinimapCluster", "TOPLEFT", 11, 0, settings = {[0] = 0, [1] = 0, [2] = 0, [3] = 11, [5] = 5, [6] = 5}},
    -- Forever: -300, -120. Here the group column and the pet stand there: full rows fit between them on every screen.
    {6, 2, "CENTER", "UIParent", "CENTER", -240, -100, settings = {[0] = 0, [1] = 0, [2] = 0, [4] = 8, [5] = 5, [6] = 5}},
    {9, nil, "BOTTOMRIGHT", "MinimapCluster", "BOTTOMLEFT", -4, 0},
    -- Forever: -9. Retail keeps an action bar on the right edge, tooltips and the armour figure stand beside it.
    {11, nil, "BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -60, 85},
    {12, nil, "TOPLEFT", "UIParent", "TOPLEFT", 20, -52, settings = {[0] = 40, [1] = 0, [2] = 0}},
    {13, nil, "TOPLEFT", "UIParent", "TOPLEFT", 11, -4, settings = {[0] = 0, [1] = 0, [2] = 6}},
    {16, nil, "RIGHT", "UIParent", "RIGHT", -60, 0},
}
-- Without a NoRushFlow layout there is no earlier place to keep: the shipped neighbours of the old corner, fixed.
local SHIPPED = {[5] = {"BOTTOMRIGHT", "BOTTOMRIGHT", -337, 2}, [13] = {"RIGHT", "BOTTOMRIGHT", -270, 150}}
local MOVED = {MinimapCluster = true, Minimap = true, BuffFrame = true, DebuffFrame = true, ObjectiveTrackerFrame = true,
    MicroMenuContainer = true, MainMenuBarVehicleLeaveButton = true, DurabilityFrame = true, GameTooltipDefaultContainer = true}

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = copy(inner) end
    return result
end
local function record(layout, system, index)
    for _, entry in ipairs(type(layout) == "table" and type(layout.systems) == "table" and layout.systems or {}) do
        if entry.system == system and (index == nil or entry.systemIndex == index) then return entry end
    end
end
local function low(entry)
    local point = entry and entry.anchorInfo and entry.anchorInfo.point
    return type(point) == "string" and point:find("BOTTOM") ~= nil
end

-- Whether a saved layout is this arrangement. The earlier compact layout had the same name, with map and micro menu at the
-- bottom of the screen or the map in Blizzard's default place.
function Layout.Is(layout)
    if type(layout) ~= "table" then return false end
    if layout.layoutName == Layout.OLD_NAME then return true end
    if layout.layoutName ~= Layout.NAME then return false end
    local map = record(layout, 2)
    return map ~= nil and not map.isInDefaultPosition and not (low(map) and low(record(layout, 13)))
end

-- The one record the setup writes: the layout of this name, the active one first, otherwise the one with the old name.
function Layout.Slot(layouts, active)
    local slot, old
    for i, layout in ipairs(layouts) do
        if layout.layoutName == Layout.NAME and (not slot or i == active) then slot = i end
        if layout.layoutName == Layout.OLD_NAME and (not old or i == active) then old = i end
    end
    return slot or old
end

-- The rows as they were before zentrale #29: bar 2 below the main bar and bar 3 above it.
function Layout.Swapped(layout)
    local function side(index)
        local entry = record(layout, ACTION_BAR, index)
        local anchor = entry and entry.anchorInfo
        local relative = anchor and anchor.relativeTo
        if type(relative) == "table" and relative.GetName then relative = relative:GetName() end
        return relative == "MainActionBar" and tostring(anchor.point):match("^%u-(%u%u%u)LEFT$")
    end
    return side(2) == "TOP" and side(3) == "TOM"
end
local function round(value) return math.floor(value * 10 + .5) / 10 end
local function anchor(record, point, relative, relativePoint, x, y)
    record.isInDefaultPosition = false
    record.anchorInfo = {point = point, relativeTo = relative, relativePoint = relativePoint, offsetX = x, offsetY = y}
    record.anchorInfo2 = nil
end
local function relativeName(record)
    local relative = record.anchorInfo and record.anchorInfo.relativeTo
    if type(relative) == "table" and relative.GetName then relative = relative:GetName() end
    return relative
end

-- The place a frame has now, as an anchor to the same point of the screen. Nil when the client does not tell it.
function Layout.Place(frame, point)
    local ok, x, y = pcall(function()
        local screen = UIParent
        local ratio = frame:GetEffectiveScale() / screen:GetEffectiveScale()
        local left, right = frame:GetLeft() * ratio, frame:GetRight() * ratio
        local bottom, top = frame:GetBottom() * ratio, frame:GetTop() * ratio
        local w, h = screen:GetWidth(), screen:GetHeight()
        return round(point:find("LEFT") and left or point:find("RIGHT") and right - w or (left + right - w) / 2),
            round(point:find("BOTTOM") and bottom or point:find("TOP") and top - h or (bottom + top - h) / 2)
    end)
    if ok then return x, y end
end

-- `current`: the active layout, `shipped`: the systems of the delivered one, `find(record)`: the frame of a record.
-- Returns the systems of the new layout, or nil when an action bar could not keep its place.
-- Bars 1 to 4, stance and pet bar. Bar 5 only while it still stands at the right edge, where bar 4 is now.
local FIXED = {[1] = true, [2] = true, [3] = true, [4] = true, [11] = true, [12] = true}
local function fixed(entry)
    if entry.system ~= ACTION_BAR then return false end
    if FIXED[entry.systemIndex] then return true end
    local anchor = entry.anchorInfo
    return entry.systemIndex == 5 and (entry.isInDefaultPosition or anchor ~= nil and tostring(anchor.point):find("RIGHT") ~= nil
        and tostring(anchor.relativePoint) == "RIGHT" and (tonumber(anchor.offsetX) or 0) > -60) or false
end
function Layout.Build(current, shipped, own, find)
    local systems, template = copy(own and current.systems or shipped), {}
    if own then
        for i, entry in ipairs(systems) do
            local source = fixed(entry) and record({systems = shipped}, ACTION_BAR, entry.systemIndex)
            if source then systems[i] = copy(source) template[systems[i]] = true end
        end
        for index in pairs(FIXED) do -- A damaged layout may miss one.
            local source = not record({systems = systems}, ACTION_BAR, index) and record({systems = shipped}, ACTION_BAR, index)
            if source then systems[#systems + 1] = copy(source) template[systems[#systems]] = true end
        end
    end
    local ruled = {}
    for _, rule in ipairs(Layout.Rules) do
        for _, record in ipairs(systems) do
            if record.system == rule[1] and (rule[2] == nil or record.systemIndex == rule[2]) then ruled[record] = rule end
        end
    end
    for _, record in ipairs(systems) do
        local relative = relativeName(record)
        if not ruled[record] and MOVED[relative] then
            local point = record.anchorInfo.point
            local x, y
            if own and not template[record] then
                local frame = find(record)
                if frame then x, y = Layout.Place(frame, point) end
                if x and y then anchor(record, point, "UIParent", point, x, y) end
            elseif record.system == ACTION_BAR and SHIPPED[record.systemIndex] then
                local place = SHIPPED[record.systemIndex]
                x, y = place[3], place[4]
                anchor(record, place[1], "UIParent", place[2], x, y)
            end
            if record.system == ACTION_BAR and not (x and y) then return nil end
        end
    end
    for record, rule in pairs(ruled) do
        anchor(record, rule[3], rule[4], rule[5], rule[6], rule[7])
        for id, value in pairs(rule.settings or {}) do
            record.settings = record.settings or {}
            local known
            for _, setting in ipairs(record.settings) do
                if setting.setting == id then setting.value, known = value, true end
            end
            if not known then record.settings[#record.settings + 1] = {setting = id, value = value} end
        end
    end
    return systems
end
