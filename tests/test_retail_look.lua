-- zentrale #52: the approved Forever look in Retail. Unit frames, cast bars and action bars stay exactly as they are, the rest
-- takes the place of Forever without covering them, the earlier layout stays saved and "Design: bisher" leads back.
local open = dofile("tests/retail_screen.lua")
local SCREENS = {{"3440x1440", {2867, 1200}, {3440, 1440}}, {"1920x1080", {1920, 1080}, {1920, 1080}}, {"2560x1440", {2133, 1200}, {2560, 1440}}}
local function same(a, b, path)
    path = path or ""
    if type(a) ~= type(b) then return false, path end
    if type(a) ~= "table" then return a == b, path end
    for k, v in pairs(a) do local ok, where = same(v, b[k], path .. "." .. tostring(k)) if not ok then return false, where end end
    for k in pairs(b) do if a[k] == nil then return false, path .. "." .. tostring(k) end end
    return true
end
local function copy(v) if type(v) ~= "table" then return v end local r = {} for k, x in pairs(v) do r[k] = copy(x) end return r end
local function text(v)
    if type(v) ~= "table" then return tostring(v) end
    local r = {} for i = 1, #v do r[i] = type(v[i]) == "table" and text(v[i]) or tostring(v[i]) end return "{" .. table.concat(r, ",") .. "}"
end
-- Everything the player sees of a frame and its children: place, size, colours, materials, fonts, texts, visibility.
local function picture(w, root)
    local out = {}
    local function visit(f, depth)
        local l, t, r, b = w.rect(f)
        out[#out + 1] = ("%d %s %.1f %.1f %.1f %.1f %s a%s s%s l%s c%s g%s x%s f%s/%s/%s t%s b%s/%s/%s"):format(depth, f.kind, l, t, r, b, tostring(f.shown), tostring(f.alpha), tostring(f.scale),
            tostring(f.lvl), text(f.color), f.gradient and text({f.gradient[1], f.gradient[2], f.gradient[3]}) or "", tostring(f.texture), tostring(f.font), tostring(f.size), tostring(f.flags),
            tostring(f.text), text(f.barColor), tostring(f.value), tostring(f.max))
        for _, kid in ipairs(f.kids) do visit(kid, depth + 1) end
    end
    visit(root, 0)
    return out
end
local UNITS = {"player", "target", "targettarget", "pet", "focus", "bossAnchor", "group", "raidAnchor", "combatAnchor", "playerCastAnchor", "playerCast",
    "targetCast", "focusCast", "holyPower", "classPower", "skyriding"}
local function protected(w)
    local UI, result = w.spaces.UI, {}
    for _, name in ipairs(UNITS) do if type(UI[name]) == "table" and rawget(UI[name], "kids") then result["unit " .. name] = UI[name] end end
    for _, name in pairs(w.bars) do result["bar " .. name] = w.env[name] end
    return result
end
local function cross(a, b) return a[1] < b[3] - .5 and b[1] < a[3] - .5 and a[2] < b[4] - .5 and b[2] < a[4] - .5 end

for _, screen in ipairs(SCREENS) do
    local size = {screen = screen[2], pixels = screen[3]}
    -- As installed today.
    local before = open({screen = size.screen, pixels = size.pixels, design = "classic"})
    before.begin()
    assert(not before.spaces.UI.LookStyle and not before.spaces.UI.LookPlaced())
    -- First login with the look: the places are the old ones until the arrangement is accepted.
    local first = open({screen = size.screen, pixels = size.pixels})
    first.begin()
    assert(first.spaces.UI.LookStyle and not first.spaces.UI.LookPlaced())
    assert(first.arrange(), "arrangement not written")
    -- One layout with one name (zentrale #77), no second one beside it.
    assert(first.reload and #first.store.layouts == 1 and first.store.activeLayout == 3)
    assert(first.store.layouts[1].layoutName == "NoRushFlow")
    -- After the reload.
    local after = open({screen = size.screen, pixels = size.pixels, store = first.store})
    local UI = after.begin()
    assert(UI.LookPlaced() and #(UI.Kompakt.skinErrors or {}) == 0)
    for why in pairs(after.problems) do error(why) end
    for _, stage in ipairs({first, after}) do
        local old, new = protected(before), protected(stage)
        for name, f in pairs(old) do
            local a, b = picture(before, f), picture(stage, assert(new[name], name))
            -- Bars the game hides may hang on the map: their place is checked below.
            assert(#a == #b, screen[1] .. " " .. name .. ": parts")
            for i = 1, #a do assert(a[i] == b[i], screen[1] .. " " .. name .. "\n" .. a[i] .. "\n" .. b[i]) end
        end
        for name in pairs(new) do assert(old[name], "new " .. name) end
    end
    -- The arrangement of Forever: the map at the top right, buffs beside it, micro menu, quests, debuffs.
    local env, rect, W, H = after.env, after.rect, screen[2][1], screen[2][2]
    local scale = math.max(.85, math.min(1.35, H / 1080))
    local ml, mt, mr = rect(env.Minimap)
    assert(math.abs(W - mr - 36 * scale) < 4.1 and math.abs(mt - 60 * scale) < .1 and math.abs(mr - ml - 188 * scale) < .1, screen[1] .. " map")
    -- Buffs in one line with the map, 20 units beside it.
    local _, bt, br = rect(env.BuffFrame)
    assert(math.abs(br - ml + 20 * scale) < 1.6 and math.abs(bt - mt) < 1.6, screen[1] .. " buffs " .. br .. " " .. bt)
    local tl, tt = rect(env.ObjectiveTrackerFrame)
    -- One left edge with the micro menu, the coordinates inside the map at its lower left corner.
    assert(tl == 20 and tt == 52 and UI.AXIS == 20, screen[1] .. " tracker " .. tl)
    local cl, ct, cr, cb = rect(env.MinimapCluster.MinimapContainer.PlayerCoords)
    local _, _, _, mb = rect(env.Minimap)
    assert(cl > ml and ct > mt and cr < mr and cb < mb, screen[1] .. " coordinates outside the map")
    local strip = env.NoRushFlowMinimapBar
    if strip and strip:IsVisible() then assert(not cross({cl, ct, cr, cb}, {rect(strip)}), screen[1] .. " coordinates under the strip") end
    -- Full rows: 11 buffs in three rows, 8 debuffs in two, both meters, the bag window, a tall tooltip.
    env.BuffFrame:SetSize(385, 135) env.DebuffFrame:SetSize(280, 85)
    local boxes = {map = {ml - 2, mt - 34 * scale, mr + 2, mt + 188 * scale + 30}}
    for name, f in pairs({buffs = env.BuffFrame, debuffs = env.DebuffFrame, micro = env.MicroMenuContainer, quests = env.ObjectiveTrackerFrame,
        armour = env.DurabilityFrame, chat = env.ChatFrame1}) do boxes[name] = {rect(f)} end
    boxes.quests[4] = math.min(boxes.quests[4], 450)
    -- Both meters end 10 units before the bar at the right edge, the bag window above them has their left and right edge.
    local project, NRF = after.project, after.spaces.NRF
    NRF.Meters.Create()
    for _, m in ipairs(NRF.Meters.windows) do m:Show() end
    UI.Kompakt.PlaceMeters()
    local dl, dt = rect(env.AzerothBuddyMeter1)
    local _, _, hr, hb = rect(env.AzerothBuddyMeter2)
    local right = rect(env.MultiBarRight) - 10
    assert(math.abs(W - right - 55.5) < .1, screen[1] .. " bar 4 " .. W - right)
    assert(math.abs(hr - right) < .1 and math.abs(hr - dl - 528) < .1, screen[1] .. " meters " .. hr .. " map " .. mr)
    do
        env.MultiBarRight:Hide() UI.Kompakt.PlaceMeters()
        assert(math.abs(select(3, rect(env.AzerothBuddyMeter2)) - mr) < .1, "flush without that bar")
        env.MultiBarRight:Show() UI.Kompakt.PlaceMeters()
    end
    boxes.meters = {dl, dt, hr, hb}
    assert(math.abs(project.KompaktBagWidth() - 528) < .1)
    local frame, point, x, y = project.KompaktBagAnchor()
    assert(frame == env.AzerothBuddyMeter2 and point == "TOPRIGHT" and x == 0 and y == 8)
    for _, m in ipairs(NRF.Meters.windows) do m:Hide() end
    frame, point, x = project.KompaktBagAnchor()
    assert(frame == env.UIParent and point == "BOTTOMRIGHT" and math.abs(W + x - right) < .1, "bag without meters")
    -- A map elsewhere keeps the block in its corner.
    local own = env.Minimap.GetRight
    env.Minimap.GetRight = function() return 500 end
    UI.Kompakt.PlaceMeters()
    assert(math.abs(select(3, rect(env.AzerothBuddyMeter2)) - (W - 60)) < .1)
    env.Minimap.GetRight = own
    UI.Kompakt.PlaceMeters()
    -- The quest tracker in the tones of the Forever list, at its place and with Blizzard's text and sizes.
    do
        local T, C = UI.LookStyle.look, UI.LookStyle.Color
        local function tone(s, c) return math.abs(s.color[1] - c[1]) + math.abs(s.color[2] - c[2]) + math.abs(s.color[3] - c[3]) < .01 end
        local quests = env.QuestObjectiveTracker
        local block = quests.usedBlocks.Template[2]
        local title, line = block.HeaderText, block.usedLines[1].Text
        assert(tone(title, T.ink) and tone(line, C.muted) and title.text == "Wolves at the Gate", screen[1] .. " tracker tones")
        title:SetTextColor(1, .82, 0) assert(tone(title, T.gold))
        title:SetTextColor(.75, .61, 0) assert(tone(title, T.ink))
        line:SetTextColor(.6, .6, .6) assert(tone(line, C.success))
        line:SetTextColor(.7, 0, 0) assert(tone(line, {.7, 0, 0}), "failed keeps its colour")
        line:SetTextColor(.8, .8, .8) assert(tone(line, C.muted))
        assert(tone(env.ObjectiveTrackerFrame.Header.Text, T.gold))
        local parts = #quests.kids
        UI.Kompakt.ApplySkin()
        assert(#quests.kids == parts and #(UI.Kompakt.skinErrors or {}) == 0, tostring(UI.Kompakt.skinErrors[1]))
        assert(env.QuestObjectiveTracker:GetHeight() == 130)
        -- Progress bar and quest item: Blizzard's metal and gold frames go, value, text, size and click stay.
        local bar, item = quests.usedProgressBars[2].Bar, quests.usedRightEdgeFrames.item2
        for _, key in ipairs({"BorderLeft", "BorderMid", "BorderRight", "ground"}) do assert(bar[key].alpha == 0, "bar " .. key) end
        assert(bar.Label.text == "40%" and bar:GetValue() == 40 and bar:GetWidth() == 180 and bar:GetHeight() == 15)
        assert(item.NormalTexture.alpha == 0 and item:GetWidth() == 26 and item.icon.alpha ~= 0)
        local kids, fields = #bar.kids, {} for k in pairs(item) do fields[k] = true end
        UI.Kompakt.ApplySkin()
        assert(#bar.kids == kids, "bar painted twice")
        local plain = before.env.QuestObjectiveTracker
        for k in pairs(fields) do
            assert(plain.usedRightEdgeFrames.item2[k] ~= nil, "own field on the item button: " .. tostring(k))
        end
        assert(not next(item.scripts or {}), "own script on the item button")
        assert(plain.usedProgressBars[2].Bar.BorderLeft.alpha ~= 0, "earlier design")
        local old = before.env.QuestObjectiveTracker.usedBlocks.Template[2]
        assert(tone(old.HeaderText, {.75, .61, 0}) and tone(old.usedLines[1].Text, {.8, .8, .8}), "earlier design")
    end
    -- The dungeon difficulty: a dark badge inside the map, clear of the coordinates and the clock.
    do
        local badge = env.MinimapCluster.InstanceDifficulty
        local function inside(when)
            local a, b, c, d = rect(badge)
            local l, t, r, m = rect(env.Minimap)
            assert(a > l and b > t and c < r and d < m and a - l < 20 and b - t < 20, screen[1] .. " badge " .. when)
        end
        inside("placed")
        for _, key in ipairs({"Default", "Guild", "ChallengeMode"}) do
            assert(badge[key].Background.alpha == 0 and badge[key].Border.alpha == 0, "pale ground " .. key)
        end
        assert(badge.Default.Text.text == "5" and badge.Default.NormalTexture.alpha ~= 0 and badge.Default:IsShown() and not badge.Guild:IsShown())
        env.MinimapCluster:SetHeaderUnderneath(false)
        after.flush()
        inside("after Blizzard's layout")
        assert(before.env.MinimapCluster.InstanceDifficulty.Default.Background.alpha ~= 0, "earlier design")
    end
    -- Tooltips of the micro menu: one fixed place right of the row, whatever symbol the mouse is on. Others stay where they are.
    do
        local tip, first = env.GameTooltip, nil
        env.GetCursorPosition = function() return 900, 300 end
        function tip:GetNumPoints() return #self.points end
        function tip:GetPoint(n) return (unpack or table.unpack)(self.points[n or 1]) end
        local plain = tip.SetOwner
        local row = {rect(env.MicroMenu or env.MicroMenuContainer)}
        local right = row[3]
        for _, high in ipairs({32, 260}) do
            first = nil
            for _, name in ipairs({"CharacterMicroButton", "MainMenuMicroButton"}) do
                local button = env[name] or env.CharacterMicroButton
                button.GetName = function() return name end
                tip:SetSize(150, high)
                tip:SetOwner(button, "ANCHOR_NONE")
                if name == "MainMenuMicroButton" then env.GameTooltip_SetDefaultAnchor(tip, button) end
                tip:Show()
                local box = {rect(tip)}
                assert(tip.anchor == "ANCHOR_NONE" and #tip.points == 1 and box[4] - box[2] == high, "tooltip stretched")
                assert(box[1] >= right + 14 and box[3] <= W and box[2] >= 0 and box[4] <= H, "tooltip " .. box[1] .. " " .. box[2])
                assert(not cross(box, {rect(env.QuestObjectiveTracker)}) and not cross(box, {rect(env.ObjectiveTrackerFrame.Header)}), "tooltip over the quests")
                first = first or box
                assert(box[1] == first[1] and box[2] == first[2], "tooltip not fixed")
                if high == 32 then assert(math.abs(box[2] + box[4] - row[2] - row[4]) < .01, "tooltip middle of the row " .. box[2] .. " " .. row[2]) end
            end
        end
        tip:Hide()
        tip:SetOwner(env.ChatFrame1, "ANCHOR_RIGHT")
        assert(tip.anchor == "ANCHOR_RIGHT", "another tooltip moved")
        tip:Hide()
    end
    boxes.tooltip = {W - 60 - 300, H - 85 - 400, W - 60, H - 85}
    local guard = {}
    for name, f in pairs(protected(after)) do
        local hidden = f.index and f.index > 5 or name == "unit combatAnchor"
        if not hidden then guard[name] = {rect(f)} end
    end
    -- The fifth boss with its cast bar ends above the height of the five slots.
    guard["unit bossAnchor"][4] = guard["unit bossAnchor"][2] + 4 * 88 + 80
    for name, box in pairs(boxes) do
        for who, other in pairs(guard) do assert(not cross(box, other), ("%s: %s covers %s"):format(screen[1], name, who)) end
        assert(box[1] >= 0 and box[2] >= -1 and box[3] <= W and box[4] <= H + 1, screen[1] .. " outside: " .. name)
    end
    for _, pair in ipairs({{"map", "buffs"}, {"micro", "quests"}, {"quests", "chat"}, {"map", "armour"}, {"buffs", "armour"}}) do
        assert(not cross(boxes[pair[1]], boxes[pair[2]]), screen[1] .. " " .. pair[1] .. "/" .. pair[2])
    end
    -- "Design: bisher" after the arrangement: the login finds the earlier layout again.
    local back = open({screen = size.screen, pixels = size.pixels, design = "classic", store = first.store})
    assert(not back.spaces.UI.LookStyle)
    assert(not back.spaces.UI.KompaktLayoutOffered() and not back.project.LookLayout.Is({layoutName = "Modern"}))
    assert(back.arrange() and #back.store.layouts == 1 and not back.project.LookLayout.Is(back.store.layouts[1]), "way back")
end

-- zentrale #77: bars 1 to 4 always come from the shipped layout. The saved "NoRushFlow Astra" of test.35 had the rows of before
-- #29 and bar 4 flat at the bottom; every setup copied them again. Now one setup puts them right, takes the old name over and
-- every further one, reload or relog changes nothing. Other layouts, bars 6 to 8 and everything else stay.
local function entry(systems, system, index)
    for _, r in ipairs(systems) do if r.system == system and r.systemIndex == index then return r end end
end
local function place(r) local a = r.anchorInfo return ("%s %s %s %s %s"):format(a.point, a.relativePoint, a.relativeTo, a.offsetX, a.offsetY) end
local function value(r, id) for _, s in ipairs(r.settings) do if s.setting == id then return s.value end end end
local function rows(w, who)
    local list = w.store.layouts[w.store.activeLayout - 2].systems
    assert(place(entry(list, 0, 2)) == "BOTTOMLEFT TOPLEFT MainActionBar 0 4", who .. " bar 2 " .. place(entry(list, 0, 2)))
    assert(place(entry(list, 0, 3)) == "TOPLEFT BOTTOMLEFT MainActionBar 0 -4", who .. " bar 3")
    assert(place(entry(list, 0, 4)) == "RIGHT RIGHT UIParent -5 -77", who .. " bar 4 " .. place(entry(list, 0, 4)))
    for i = 1, 3 do local r = entry(list, 0, i) assert(value(r, 0) == 0 and value(r, 1) == 1 and value(r, 2) == 12, who .. " bar " .. i) end
    local four = entry(list, 0, 4)
    assert(value(four, 0) == 1 and value(four, 1) == 1 and value(four, 2) == 12 and value(four, 3) == value(entry(list, 0, 1), 3), who .. " bar 4 upright")
    w.applyLayout(list)
    local _, t2 = w.rect(w.env.MultiBarBottomLeft) local _, t1 = w.rect(w.env.MainActionBar) local _, t3 = w.rect(w.env.MultiBarBottomRight)
    assert(t2 < t1 and t1 < t3, who .. " order on the screen")
end
for _, screen in ipairs(SCREENS) do
    local w = open({screen = screen[2], pixels = screen[3]})
    w.begin() assert(w.arrange())
    local layouts = w.store.layouts
    local astra = layouts[1]
    astra.layoutName = "NoRushFlow Astra"
    local function set(index, point, relativePoint, relative, x, y, flat)
        local r = entry(astra.systems, 0, index)
        r.anchorInfo = {point = point, relativePoint = relativePoint, relativeTo = relative, offsetX = x, offsetY = y}
        for _, s in ipairs(r.settings) do if s.setting == 2 then s.value = 10 elseif s.setting == 0 and flat ~= nil then s.value = flat end end
    end
    set(1, "BOTTOM", "BOTTOM", "UIParent", 0, 53.7) set(2, "TOPLEFT", "BOTTOMLEFT", "MainActionBar", 0, -4) set(3, "BOTTOMLEFT", "TOPLEFT", "MainActionBar", 0, 4)
    set(4, "BOTTOMRIGHT", "BOTTOMRIGHT", "UIParent", -335, 2, 0) set(5, "RIGHT", "RIGHT", "UIParent", -5, -77, 1)
    set(6, "CENTER", "CENTER", "UIParent", 111, 222)
    entry(astra.systems, 6, 1).anchorInfo.offsetY = 0
    layouts[2] = {layoutName = "Mine", layoutType = 1, systems = copy(astra.systems)}
    local mine = copy(layouts[2])
    local again = open({screen = screen[2], pixels = screen[3], store = w.store})
    local UI = again.begin()
    assert(UI.LookPlaced() and again.project.LookLayout.Swapped(astra), "old name and old rows are recognised")
    assert(UI.RestoredLayoutName() == "NoRushFlow Astra" and not UI.Kompakt.OfferArrangement())
    assert(again.arrange())
    assert(#again.store.layouts == 2 and again.store.layouts[1].layoutName == "NoRushFlow", "one own layout, no copy")
    assert(same(again.store.layouts[2], mine), "another layout changed")
    rows(again, screen[1] .. " repaired")
    assert(place(entry(again.store.layouts[1].systems, 0, 6)) == "CENTER CENTER UIParent 111 222", "bar 6 stays")
    assert(entry(again.store.layouts[1].systems, 0, 5).anchorInfo.point == "BOTTOMRIGHT", "bar 5 leaves the place of bar 4")
    -- Repeated, after a reload and from another character with another active layout: the same layout every time.
    local first = copy(again.store.layouts[1])
    for n = 1, 3 do
        local next = open({screen = screen[2], pixels = screen[3], store = again.store})
        next.begin() assert(next.spaces.UI.LookPlaced())
        rows(next, screen[1] .. " reload " .. n)
        assert(next.arrange() and #next.store.layouts == 2)
        local ok, where = same(next.store.layouts[1], first) assert(ok, screen[1] .. " run " .. n .. tostring(where))
    end
    -- Both names saved: the plain one is written, the other stays as it is and is never the one that loads.
    again.store.layouts[3] = copy(astra)
    again.store.activeLayout = 5
    local both = open({screen = screen[2], pixels = screen[3], store = again.store})
    both.begin()
    assert(both.spaces.UI.RestoredLayoutName() == "NoRushFlow" and both.arrange())
    assert(both.store.activeLayout == 3 and #both.store.layouts == 3 and same(both.store.layouts[3], astra))
    rows(both, screen[1] .. " both names")
end
-- A bar whose place the client does not tell: nothing is written.
do
    local w = open({screen = {2867, 1200}})
    w.begin()
    entry(w.store.layouts[1].systems, 0, 6).anchorInfo.relativeTo = "MicroMenuContainer"
    w.env.MultiBar5.GetLeft = function() return nil end
    local before = copy(w.store)
    assert(not w.arrange() and same(before, w.store))
end
-- In combat nothing is written either.
do
    local w = open({screen = {2867, 1200}})
    w.begin()
    w.combat(true)
    assert(not w.arrange() and #w.store.layouts == 1)
end
-- The menu of the look with the options of Retail: each word saves what the check box of the earlier menu saved.
do
    local _, scene = dofile("tests/forever_scenes.lua")
    local w, panel = scene("menu", {client = "Retail", env = {SecureHandlerWrapScript = function() end}})
    local saved, page = w.env.NoRushFlowDB.Retail
    assert(panel:GetName() == "AzerothBuddyPanel")
    panel.SelectTab("ui")
    for _, f in ipairs(w.all) do if rawget(f, "options") and f.options.design then page = f.options end end
    local function click(b) b.scripts.OnClick(b, "LeftButton") end
    for _, key in ipairs({"keepLayout", "hideBags", "alwaysShowSideBars", "minimapBar"}) do
        click(page[key][2]) assert(saved.ui[key] == false and page[key][2].chosen and not page[key][1].chosen, key)
        click(page[key][1]) assert(saved.ui[key] == true and page[key][1].chosen, key)
    end
    click(page.questSpace[2]) assert(page.questSpace[2].chosen)
    click(page.bags[2]) assert(saved.bags.enabled == false)
    click(page.design[2]) assert(saved.ui.design == "classic" and page.design[2].chosen)
    click(page.design[1]) assert(saved.ui.design == nil and page.design[1].chosen)
    assert(not page.classColor and not page.toasts and not page.center)
    -- The setup names the layout it writes.
    w.spaces.UI.ShowWelcome(true)
    local setup = w.spaces.UI.welcome
    setup.flow.Next() setup.flow.Skip()
    local named
    for _, r in ipairs(setup.rows) do named = named or r.text.shown and r.text.text:find("NoRushFlow layout", 1, true) end
    assert(setup.flow.Step() == "layout" and named)
    -- Colours for other add-ons (BuddyReport) stay the ones of Retail; so does the shared palette.
    local name, colors = w.env.NoRushFlow_GetDesign()
    assert(name == "mondstahl" and same(colors, w.project.Mondstahl.Colors()))
end
print("Retail look: protected groups identical, arrangement, overlap, way back OK")
