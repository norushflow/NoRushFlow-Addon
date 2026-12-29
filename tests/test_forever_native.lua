-- Zentrale #42 after test.22: Blizzard's own frames in the Forever look, in and out of combat, and untouched with "bisher".
local open = dofile("tests/forever_native.lua")
local GROUND = {.64, .56} -- lies on the open game: lighter than a window
local function ground(root)
    for _, f in ipairs(root.kids) do
        if f.gradient and f.gradient[2][4] == GROUND[1] and f.gradient[3][4] == GROUND[2] then return f end
    end
end
local function same(color, want) for i = 1, 3 do if math.abs(color[i] - want[i]) > .001 then return false end end return true end
local function openSans(f) return (f.font or ""):find("OpenSans-Semibold", 1, true) ~= nil end

local w = open()
local UI, env = w.start(), w.env
-- Buffs and debuffs: the fine dark edge of the minimap, a soft shade under the time, linen instead of yellow.
local look, EDGE = UI.Style.look, UI.Style.Color.mapEdge
local want = {BuffFrame = {EDGE, EDGE, EDGE, {.66, .47, .88}, EDGE}, DebuffFrame = {{.40, .62, .90}, {.80, .35, .28}, {.47, .76, .44}}}
for _, name in ipairs({"BuffFrame", "DebuffFrame"}) do
    for i, aura in ipairs(env[name].auraFrames) do
        if not aura.isAuraAnchor then
            assert(openSans(aura.Duration) and aura.Duration.size == 12 and aura.Duration.flags == "OUTLINE")
            assert(same(aura.Duration.color, look.linen), "time")
            local x0, y0, x1, y1 = w.rect(aura.Icon)
            for _, t in ipairs(aura.kids) do
                if t.kind == "Texture" and t.layer == "BACKGROUND" and t ~= aura.Icon then
                    local a, b, c, d = w.rect(t)
                    if b < y0 then
                        assert(x0 - a == 1 and c - x1 == 1 and y0 - b == 1 and d - y1 == 1, "edge of one unit")
                        aura.edge = t
                    else aura.shade = t assert(t.texture:find("LookShade", 1, true) and t.shown == aura.Duration.shown) end
                end
            end
            assert(same(aura.edge.color, want[name][i]), name .. i .. ": colour of the edge")
            assert(aura.DebuffBorder == nil or aura.DebuffBorder.alpha == 0)
            assert(aura.TempEnchantBorder.alpha == 0)
            assert(aura.points[1][1] == "TOPRIGHT" and #aura.points == 1 and aura.width == 30)
        end
    end
end
-- Blizzard paints the time on every frame: yellow becomes linen, its white for the last moments the warning tone.
local first = env.BuffFrame.auraFrames[1]
first.Duration:SetVertexColor(1, 1, 1) assert(same(first.Duration.color, look.warn))
first.Duration:SetVertexColor(1, .82, 0) assert(same(first.Duration.color, look.linen))
-- The time comes and goes in combat: the field follows, nothing new is built.
local function parts()
    local n = 0
    for _, f in ipairs(w.all) do
        local q = f
        while q do
            if q == env.BuffFrame or q == env.DebuffFrame or q == env.MicroMenu or q == env.ChatFrame1EditBox then n = n + 1 break end
            q = rawget(q, "parent")
        end
    end
    return n
end
local buff, count = env.BuffFrame.auraFrames[1], parts()
w.combat(true)
buff.Duration:Hide() w.fire("UNIT_AURA", "player") w.flush()
assert(not buff.shade.shown)
buff.Duration:Show() w.fire("UNIT_AURA", "player") w.flush()
assert(buff.shade.shown and parts() == count)
w.fire("PLAYER_ENTERING_WORLD") w.flush()
assert(parts() == count, "combat adds nothing")
w.combat(false)
w.fire("PLAYER_REGEN_ENABLED") w.flush() w.flush()
assert(parts() == count, "a second pass adds nothing")

-- A kind the client protects in combat: Blizzard's own border shows it, ours goes back to the plain edge.
do
    local mark = {}
    local h = open({secret = mark})
    h.start()
    local aura = h.env.DebuffFrame.auraFrames[1]
    h.combat(true)
    aura.buttonInfo = {debuffType = mark}
    h.fire("UNIT_AURA", "player") h.flush()
    assert(aura.DebuffBorder.alpha == 1)
    aura.buttonInfo = {debuffType = "Curse"}
    h.fire("UNIT_AURA", "player") h.flush()
    assert(aura.DebuffBorder.alpha == 0)
end

-- Micro menu: one ground with the closed handle, one set of symbols, clear states; places and Blizzard's marks stay.
assert(env.MicroMenu.BorderArt.alpha == 0 and env.MicroMenu.BackgroundArt.alpha == 0)
local area = ground(env.MicroMenu)
local natives = {"normalArt", "pushedArt", "disabledArt", "highlightArt", "Background", "PushedBackground"}
local function state(b, color, line, text)
    for _, key in ipairs(natives) do assert(b[key].alpha == 0, text .. ": Blizzard's " .. key) end
    assert(same(b.glyph.color, color) and b.line.shown == line, text)
end
for _, name in ipairs({"Character", "QuestLog", "Guild", "LFD", "MainMenu"}) do
    local b = env[name .. "MicroButton"]
    for _, t in ipairs(b.kids) do
        if (t.texture or ""):find("LookMicro", 1, true) then
            b.glyph = t
            assert(io.open((t.texture:gsub("Interface\\AddOns\\NoRushFlow\\", ""):gsub("\\", "/")), "rb"), t.texture):close()
        elseif t.width == 17 then b.line = t end
    end
    state(b, look.linen, false, name)
    assert(b.parent == env.MicroMenu and #b.points == 1 and not b.scripts.OnClick and b.FlashBorder.alpha == 1)
    for _, fight in ipairs({false, true}) do
        w.combat(fight)
        b.scripts.OnEnter(b) state(b, look.gold, false, name .. ": hover")
        b.scripts.OnLeave(b) state(b, look.linen, false, name .. ": left")
        b:SetPushed() state(b, look.gold, true, name .. ": open")
        b:SetNormal() state(b, look.linen, false, name .. ": closed")
        b.enabled = false b.scripts.OnDisable(b) state(b, look.dim, false, name .. ": off")
        b.enabled = true b.scripts.OnEnable(b) state(b, look.linen, false, name .. ": on")
    end
    w.combat(false)
end
assert(env.CharacterMicroButton.Portrait.alpha == 0)
-- The handle: out of reach of the mouse the bar gives way to a tile on the same ground at the same corner.
local bar = env.MicroMenuContainer
function bar:IsMouseOver() return self.over end
local function tick() for _, f in ipairs(w.all) do if f.scripts.OnUpdate then pcall(f.scripts.OnUpdate, f, .2) end end end
tick()
local handle for _, f in ipairs(bar.kids) do if f.kind == "Frame" and f ~= env.MicroMenu then handle = f end end
local tile = ground(handle)
local ax, ay, _, ad = w.rect(area) local tx, ty, tc, td = w.rect(tile)
assert(bar.alpha == 0 and handle.alpha == 1 and ax == tx and ay == ty and ad == td and tc - tx == 40)
bar.over = true tick()
assert(bar.alpha == 1 and handle.alpha == 0)

-- Tracking: one drawn magnifier, no strokes, gold under the mouse.
local glass
for _, t in ipairs(env.MinimapCluster.Tracking.Button.kids) do
    assert(t.kind ~= "Line")
    if (t.texture or ""):find("LookSearch", 1, true) then glass = t end
end
assert(glass and same(glass.color, look.linen))
env.MinimapCluster.Tracking.Button.scripts.OnEnter() assert(same(glass.color, look.gold))
env.MinimapCluster.Tracking.Button.scripts.OnLeave() assert(same(glass.color, look.linen))

-- Menus: Blizzard builds them, we only change pictures and font. The same in combat.
local ENTRIES = {{"button", "Uncheck All"}, {"check", "Auctioneer", false}, {"check", "Innkeeper", true}, {"radio", "|cff8788eeDrinta|r", false},
    {"radio", "Torma", true, true}, {"divider"}, {"sub", "More"}}
local KIDS = {2, 3, 4, 3, 4, 1, 3}
local KEYS = {highlight = 1, arrow = 1, fontString = 1, leftTexture1 = 1, leftTexture2 = 1, pending = 1, text2 = 1, GetRegions = 1, points = 1}
for _, fight in ipairs({false, true}) do
    w.combat(fight)
    local plain = w.widget("Button", w.screen)
    plain:SetSize(1, 1)
    local menu, rows = w.menu(700, -300, 180, ENTRIES)
    w.combat(false)
    local back = menu.kids[#menu.kids]
    assert(back.texture:find("LookMenu", 1, true) and back.slices[1] == 4 and #menu.kids == #ENTRIES + 1)
    local a, b, c, d = w.rect(back) local x, y, r, u = w.rect(rows[1]) local _, _, _, last = w.rect(rows[#rows])
    assert(a < x and b < y and c > r and d > last, "ground behind every entry")
    for i, row in ipairs(rows) do
        assert(#row.kids == KIDS[i], "something added to entry " .. i)
        for key in pairs(row) do assert(KEYS[key] or rawget(plain, key) ~= nil or key == "shown", "written into an entry: " .. tostring(key)) end
        if row.fontString then
            assert(openSans(row.fontString) and row.fontString.size == 14 and row.fontString.text == ENTRIES[i][2])
            assert(same(row.fontString.color, ENTRIES[i][3] and look.ink or look.linen))
        end
        if row.highlight then assert(same(row.highlight.color, look.gold) and row.highlight.shown == (ENTRIES[i][4] or false)) end
    end
    assert(rows[2].leftTexture1.texture:find("LookBox", 1, true) and not rows[2].leftTexture2)
    assert(rows[3].leftTexture2.texture:find("LookCheck", 1, true) and same(rows[3].leftTexture2.color, look.gold))
    assert(rows[4].leftTexture1.texture:find("LookRing", 1, true) and rows[5].leftTexture2.texture:find("LookDot", 1, true))
    assert(rows[6].kids[1].texture:find("LookRule", 1, true) and rows[7].arrow.texture:find("LookOpen", 1, true))
end
-- A protected name stays as Blizzard wrote it.
do
    local h = open({secret = "hidden"})
    h.start()
    local _, rows = h.menu(700, -300, 180, {{"radio", "hidden", true}})
    assert(not openSans(rows[1].fontString) and rows[1].leftTexture1.texture:find("LookRing", 1, true))
end

-- Chat input: no ground, only the fine line below the text, own face, Blizzard's channel colour, no keys written into the box.
local box = env.ChatFrame1EditBox
assert(openSans(box) and openSans(box.header) and openSans(box.headerSuffix) and not ground(box))
local drawn = 0
for _, t in ipairs(box.kids) do
    if t.kind == "Texture" and t.shown ~= false and t.alpha ~= 0 then
        drawn = drawn + 1
        assert(t.height == 1 and t.color[1] == .843, "only the line is left")
    end
end
assert(drawn == 1)
for _, key in ipairs({"Left", "Right", "Mid"}) do
    assert(env["ChatFrame1EditBox" .. key].alpha == 0 and box["focus" .. key].alpha == 0)
end
assert(box.header.color[1] == 1 and box.header.color[2] == 1 and rawget(box, "lookFoot") == nil and rawget(box, "lookGround") == nil)

-- Shared left edge: the micro menu of our layout, its closed handle and the quest list. A moved menu stays where it is.
do
    local function near(a, b) return math.abs(a - b) < .01 end
    local ax0 = w.rect(env.MicroMenuContainer)
    assert(ax0 == 640, "a moved menu stays")
    local h = open({micro = {11, -4}})
    local hui = h.start()
    assert(hui.AXIS == 20)
    local bar = h.env.MicroMenuContainer
    local x, y = h.rect(bar)
    assert(x == 26 and y == 4 and near((h.rect(ground(h.env.MicroMenu))), 20))
    hui.RefreshMinimap(nil, "PLAYER_ENTERING_WORLD") h.flush()
    assert(h.rect(bar) == 26, "moved once")
    local list = hui.QuestSummaryFrame()
    assert(near((h.rect(list.back)), 20) and near((h.rect(list.rule)), 20), "quest list")
    h.combat(true)
    bar:ClearAllPoints() bar:SetPoint("TOPLEFT", h.screen, "TOPLEFT", 11, -4)
    hui.RefreshMinimap(nil, "PLAYER_REGEN_ENABLED")
    assert(h.rect(bar) == 11, "nothing moves in combat")
    h.combat(false)
    hui.RefreshMinimap(nil, "PLAYER_REGEN_ENABLED")
    assert(h.rect(bar) == 26)
end

-- Game menu: every entry keeps its text, place and click. The first opening may be in combat.
local ALL = {"Options", "Shop", "", "AddOns", "Edit Mode", "Support", "Macros", "", "Log Out", "Exit Game", "", "Return to Game"}
local ENTRIES2 = {"Options", "", "AddOns", "Log Out", "Exit Game", "Return to Game"}
local function keys(t) local n = {} for k in pairs(t) do n[k] = true end return n end
for _, fight in ipairs({false, true}) do
    local h = open({}) h.start()
    local game = h.env.GameMenuFrame
    local before, border = keys(game), keys(game.Border)
    h.combat(fight)
    h.gameMenu(ALL)
    for k in pairs(game) do assert(before[k], "written into the game menu: " .. tostring(k)) end
    for k in pairs(game.Border) do assert(border[k], "written into its border: " .. tostring(k)) end
    assert(game.Border.Bg.alpha == 0 and game.Header.LeftBG.alpha == 0 and openSans(game.Header.Text) and game.Header.Text.text == "Game Menu")
    assert(#({game:GetChildren()}) == 2 + 9, "no new children: the layout of the menu measures them")
    local function check(list)
        local n = 0
        for _, text in ipairs(list) do
            if text ~= "" then
                n = n + 1
                local b = game.pool[n]
                local leave, back = text == "Log Out" or text == "Exit Game", text == "Return to Game"
                assert(b.text0 == text and b.shown ~= false and openSans(b:GetFontString()))
                assert(same(b:GetFontString().color, leave and look.urgent or back and look.gold or look.linen), text)
                for _, side in ipairs({"Left", "Center", "Right"}) do assert(b[side].alpha == 0) end
                for _, state in ipairs({"Normal", "Pushed", "Disabled", "Highlight"}) do
                    assert(b["Get" .. state .. "Texture"](b).texture:find("LookButton", 1, true), state)
                end
                assert(not b.scripts.OnMouseDown and not b.scripts.OnEnter and b.highlightFont and b.disabledFont)
                b:Click() assert(game.clicks[#game.clicks] == text)
            end
        end
    end
    check(ALL)
    game.pool[1]:Disable() assert(same(game.pool[1]:GetFontString().color, look.dim)) game.pool[1]:Enable()
    local count = #h.all
    h.gameMenu(ENTRIES2, true) check(ENTRIES2)
    h.gameMenu(ALL) check(ALL)
    assert(#h.all == count, "opening again adds nothing")
end

-- Loss of control: Blizzard's own regions with our pictures. Size, place, icon, name and time stay.
do
    local loss = env.LossOfControlFrame
    for _, key in ipairs({"RedLineTop", "RedLineBottom"}) do
        local line = loss[key]
        assert(line.texture:find("LookAlarm", 1, true) and line.color[1] == 1 and line.color[2] < .3 and line.width == 236 and line.height == 27)
    end
    assert(loss.blackBg.texture:find("LookBand", 1, true) and loss.Icon.width == 48 and loss.Icon.texture == "Blizzard")
    assert(loss.AbilityName.font == "Blizzard" and loss.AbilityName.size == 20 and loss.time.text == "1.6  seconds" and not next(loss.scripts))
    for _, name in ipairs({"LookAlarm", "LookBand", "LookButton"}) do assert(io.open("Forever/Media/" .. name .. ".tga", "rb")):close() end
end

-- Tooltips: the same ground, edge and face everywhere, also when Blizzard styles them again or restricts them in combat.
local function skinned(tip)
    for _, f in ipairs(tip.kids) do
        if f.borders and f.background then
            assert(f.background.color[1] == .055 and f.background.color[4] == .96 and f.borders[1].color[1] == .91)
            return f
        end
    end
end
assert(openSans(env.GameTooltipHeaderText) and openSans(env.GameTooltipText) and env.GameTooltipText.size == 14)
assert(env.GameTooltipStatusBar.height == 3 and env.GameTooltipStatusBar.barColor[2] == .8)
for _, name in ipairs({"GameTooltip", "FriendsTooltip"}) do
    local tip = env[name]
    assert(skinned(tip) and tip.NineSlice.alpha == 0, name)
    w.combat(true)
    local level = tip.GetFrameLevel
    tip.GetFrameLevel = function() error("restricted") end
    tip.NineSlice.alpha = 1
    tip:Hide() tip:Show()
    assert(tip.NineSlice.alpha == 0, name .. ": combat")
    tip.GetFrameLevel = level
    w.combat(false)
end
assert(env.GameTooltipEmbedded.NineSlice.alpha == 1, "only the named tooltips")

-- The first ticks after combat give the guide free again.
for _, f in ipairs(w.all) do if f.scripts.OnUpdate then pcall(f.scripts.OnUpdate, f, .2) end end
-- Quest list without Zygor: Blizzard's tracker leaves its column, the item gets a button, the menu switches both ways.
local list, item = UI.QuestSummaryFrame(), env.NoRushFlowForeverQuestItem1
assert(env.ZGV == nil and list and not env.ObjectiveTrackerFrame.shown and env.ObjectiveTrackerFrame.parent ~= env.RightManagedFrameContainer)
local _, _, right = w.rect(list)
assert(item.shown and item.attributes.item1 == "item:4711" and item.parent == w.screen and w.rect(item) >= right)
w.spaces.NRF.Toggle("ui")
local quests
for _, f in ipairs(w.all) do if type(rawget(f, "quests")) == "table" and f.quests.label then quests = f.quests end end
assert(quests and quests.label.text == "Quest tracker" and quests[1].chosen and not quests[2].chosen)
quests[2].scripts.OnClick()
assert(env.NoRushFlowDB.Forever.ui.questTracker == "blizzard" and quests[2].chosen and not quests[1].chosen)
assert(not UI.QuestSummaryFrame() and env.ObjectiveTrackerFrame.shown and env.ObjectiveTrackerFrame.parent == env.RightManagedFrameContainer and not item.shown)
w.combat(true) quests[1].scripts.OnClick() w.combat(false)
assert(quests[2].chosen and not UI.QuestSummaryFrame(), "no switch in combat")
quests[1].scripts.OnClick()
assert(env.NoRushFlowDB.Forever.ui.questTracker == nil and quests[1].chosen and UI.QuestSummaryFrame() and item.shown)

-- "bisher" keeps Blizzard's look for all of it; the quest list works there too.
local old = open({design = "classic"})
local before = old.start()
assert(old.env.BuffFrame.auraFrames[1].Duration.font == "Blizzard" and old.env.MicroMenu.BorderArt.alpha == 1)
assert(old.env.CharacterMicroButton.Background.alpha == 1 and old.env.CharacterMicroButton.normalArt.alpha == 1)
assert(old.env.DebuffFrame.auraFrames[1].DebuffBorder.alpha == 1 and old.env.BuffFrame.auraFrames[1].Duration.color[3] == 0)
old.gameMenu(ALL)
assert(old.env.GameMenuFrame.Border.Bg.alpha == 1 and old.env.GameMenuFrame.pool[1].Left.alpha == 1 and not old.env.GameMenuFrame.pool[1]:GetNormalTexture())
assert(old.env.LossOfControlFrame.RedLineTop.texture == "Blizzard" and old.spaces.UI.AXIS == nil)
local plainMenu, plainRows = old.menu(700, -300, 180, {{"radio", "Torma", true}})
assert(plainMenu.kids[2].atlas == "common-dropdown-bg" and plainRows[1].leftTexture1.texture == "Blizzard" and plainRows[1].fontString.font == "Blizzard")
assert(old.env.ChatFrame1EditBoxLeft.alpha == 1 and old.env.ChatFrame1EditBox.font == "Blizzard")
assert(old.env.GameTooltipStatusBar.height == 8 and old.env.FriendsTooltip.NineSlice.alpha == 1 and old.env.GameTooltip.NineSlice.alpha == 0)
assert(before.QuestSummaryFrame() and old.env.NoRushFlowForeverQuestItem1.shown)
print("test_forever_native: ok")
