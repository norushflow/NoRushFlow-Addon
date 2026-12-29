-- Tooltips of the micro menu on Forever (zentrale #52): one fixed place right of the last symbol, middle to middle with the row, whatever
-- symbol the mouse is on, inside the screen, not on the quest list, and never stretched over the screen for a frame.
local open = dofile("tests/forever_native.lua")
local unpack0 = unpack or table.unpack
local function cross(a, b) return a[1] < b[3] and a[3] > b[1] and a[2] < b[4] and a[4] > b[2] end
local function world(x, y, old)
    local w = open({micro = {x, y}})
    local env = w.env
    local tip = env.GameTooltip
    function tip:SetOwner(owner, anchor) self.owner, self.anchor = owner, anchor self:Hide() self.owner = owner self:ClearAllPoints() end
    function tip:SetAnchorType(anchor) self.anchor = anchor end
    function tip:IsOwned(owner) return self.owner == owner end
    function tip:GetNumPoints() return #self.points end
    function tip:GetPoint(i) return unpack0(self.points[i or 1]) end
    -- SharedTooltipTemplates.lua: 25 stay free above every tooltip. The client moves it down until they fit on the screen.
    tip.insets = {0, 0, 25, 0}
    function tip:SetClampRectInsets(...) self.insets = {...} end
    function tip:GetClampRectInsets() return unpack0(self.insets) end
    local plain = w.rect
    function w.rect(f)
        local l, b, r, t = plain(f)
        if f ~= tip then return l, b, r, t end
        local down = math.max(0, t + tip.insets[3] - env.UIParent:GetHeight())
        return l, b - down, r, t - down
    end
    -- SharedTooltipTemplates.lua: a new owner, then the corner of the default place. Nothing is cleared.
    env.GameTooltip_SetDefaultAnchor = function(t, parent)
        t:SetOwner(parent, "ANCHOR_NONE")
        t:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", -20, 90)
    end
    for _, name in ipairs({"Character", "Spellbook", "EJ", "MainMenu"}) do
        env[name .. "MicroButton"].GetName = function() return name .. "MicroButton" end
    end
    env.GetCursorPosition = function() return 400, 400 end
    local UI = w.start()
    w.flush()
    return w, env, tip, UI
end
for _, spot in ipairs({{11, -4}, {640, -230}, {300, "low"}, {1e4, -4}}) do
    local w, env, tip, UI = world(11, -4)
    local W, H = env.UIParent:GetWidth(), env.UIParent:GetHeight()
    local menu = env.MicroMenuContainer
    local x, y = math.min(spot[1], W - 285), spot[2] == "low" and -(H - 44) or spot[2]
    menu:ClearAllPoints() menu:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", x, y)
    local row, list = {w.rect(env.MicroMenu)}, UI.QuestSummaryFrame()
    for _, size in ipairs({{120, 32}, {240, 260}}) do
        local first
        for _, name in ipairs({"Character", "Spellbook", "EJ", "MainMenu"}) do
            local button = env[name .. "MicroButton"]
            tip:SetSize(size[1], size[2])
            if name == "MainMenu" then env.GameTooltip_SetDefaultAnchor(tip, button) else tip:SetOwner(button, "ANCHOR_RIGHT") end
            tip:Show()
            local t = {w.rect(tip)}
            local where = table.concat({spot[1], name, size[1], t[1], t[2], t[3], t[4]}, " ")
            assert(tip.anchor == "ANCHOR_NONE", "still Blizzard's place")
            assert(#tip.points == 1 and t[3] - t[1] == size[1] and t[4] - t[2] == size[2], "stretched: " .. where)
            assert(not cross(t, row), "on the row: " .. where)
            assert(t[1] >= 0 and t[2] >= 0 and t[3] <= W and t[4] <= H, "outside: " .. where)
            if list then assert(not cross(t, {w.rect(list)}), "on the list: " .. where) end
            first = first or t
            assert(t[1] == first[1] and t[2] == first[2], "not fixed: " .. where)
            if x + 275 + 14 + size[1] < W and size[2] == 32 then assert(t[1] == row[3] + 14, "not beside the last symbol: " .. where) end
            if x + 275 + 14 + size[1] < W and size[2] == 32 and spot[2] ~= "low" then assert(math.abs(t[2] + t[4] - row[2] - row[4]) < .01, "not at the middle of the row: " .. where) end
        end
    end
    -- Another part of the interface moves it: back in the next frame, and alone.
    tip:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", -20, 90)
    for _, f in ipairs(w.all) do if f.scripts and f.scripts.OnUpdate and f.IsVisible and f:IsVisible() then pcall(f.scripts.OnUpdate, f, .02) end end
    assert(#tip.points == 1 and tip.points[1][1] == "TOPLEFT", "second corner stays")
    tip:Hide()
    tip:SetOwner(env.UIParent, "ANCHOR_RIGHT")
    assert(tip.anchor == "ANCHOR_RIGHT", "another tooltip moved")
    assert(tip.insets[3] == 25, "the room for a comparison is missing at other tooltips")
    env.GameTooltip_SetDefaultAnchor(tip, env.UIParent)
    assert(tip.points[1][1] == "BOTTOMRIGHT" and #tip.points == 1, "the default place of other tooltips moved")
end
-- A list that reaches past the row: a flat tooltip keeps the fixed place, a high one stands beside the list.
do
    local w, env, tip, UI = world(11, -4)
    local list = w.widget("Frame", env.UIParent)
    list:SetSize(338, 200) list:SetPoint("TOPLEFT", 36, -63)
    UI.QuestSummaryFrame = function() return list end
    tip:SetSize(120, 40) tip:SetOwner(env.SpellbookMicroButton, "ANCHOR_RIGHT")
    assert(w.rect(tip) == select(3, w.rect(env.MicroMenu)) + 14, "fixed place " .. w.rect(tip))
    tip:SetSize(120, 200) tip:SetOwner(env.MainMenuMicroButton, "ANCHOR_RIGHT")
    assert(w.rect(tip) == 36 + 338 + 14, "beside the list " .. w.rect(tip))
end
print("micro menu tooltip OK")
