-- Zentrale #42: every window of Forever wears the approved look, and "bisher" keeps the earlier one. Real modules through the
-- real TOC, computed on the layout engine. Not seen in the game.
local scenes, open = dofile("tests/forever_scenes.lua")
local names = {}
for name in pairs(scenes) do names[#names + 1] = name end
table.sort(names)
assert(#names == 14)
local function parts(w, root)
    local list = {}
    for _, f in ipairs(w.all) do
        local q, inside, alpha = f, false, 1
        while q do
            if q == root then inside = true end
            if q.shown == false then alpha = 0 end
            alpha = alpha * (tonumber(q.alpha) or 1)
            q = rawget(q, "parent")
        end
        if inside and alpha > 0 then list[#list + 1] = f end
    end
    return list
end
local sizes = {}
for _, name in ipairs(names) do
    -- The new look: one face, no Blizzard plates, a ground with the gold line, buttons that still react.
    local w, root = open(name)
    assert(root and w.spaces.NRF.Style.look and root.lookWindow, name .. ": no window of the look")
    local texts, buttons = 0, 0
    for _, f in ipairs(parts(w, root)) do
        if f.kind == "FontString" and (f.text or "") ~= "" then
            texts = texts + 1
            assert(f.font:find("OpenSans-Semibold", 1, true), name .. ": other face at " .. tostring(f.text))
            assert(f.size >= 9, name .. ": too small " .. tostring(f.text))
        end
        assert(f.texture ~= "Blizzard" or f.state == "Highlight", name .. ": Blizzard plate " .. tostring(f.state))
        if f.kind == "Button" and f.lookFoot then buttons = buttons + 1 end
    end
    assert(texts > 2 and (buttons > 0 or name == "menu"), name .. ": empty")
    sizes[name] = {root:GetWidth()}
    -- The earlier look: nothing of the new one, the same width.
    local old, before = open(name, {design = "classic"})
    assert(before and not old.spaces.NRF.Style.look and not old.spaces.NRF.Style.menu, name .. ": bisher")
    for _, f in ipairs(parts(old, before)) do
        assert(not (f.font and f.font:find("OpenSans", 1, true)) and not f.lookFoot and not f.lookWindow
            and not (type(f.texture) == "string" and f.texture:find("\\Look", 1, true)), name .. ": bisher shows the new look")
    end
    assert(name == "menu" or math.abs(before:GetWidth() - sizes[name][1]) < .01, name .. ": width changed")
end

-- A choice is a gold line, and only one mode of the restart is chosen.
local w, panel = open("rotationedit")
local chosen, line = 0, nil
for _, f in ipairs(parts(w, panel)) do
    if f.kind == "Button" and f.lookLine and f.lookLine.shown then chosen, line = chosen + 1, f end
end
assert(chosen == 1 and line.text0 == "Combat", "restart mode")
-- The first step cannot move up, its arrow is drawn faint, not hidden.
local arrows = 0
for _, f in ipairs(parts(w, panel)) do if f.kind == "Button" and f.auroraGlyph then arrows = arrows + 1 assert(f.alpha == 1) end end
assert(arrows == 9)

-- A window on top of another one closes its ground.
w, panel = open("classes")
local ground
for _, f in ipairs(w.all) do if f.kind == "Texture" and f.parent == panel and f.gradient then ground = f end end
assert(ground.gradient[2][4] == .98)

-- Every other window has the ground of the setup, the rotation too, whatever lies behind it.
for _, name in ipairs(names) do
    if name ~= "classes" and name ~= "helper" then
        local h, root = open(name)
        local seen
        for _, f in ipairs(h.all) do
            if f.kind == "Texture" and f.parent == root and f.gradient then
                seen = true
                assert(f.gradient[2][4] == .87 and f.gradient[3][4] == .84, name .. ": other ground than the setup")
            end
        end
        assert(seen, name .. ": no ground")
    end
end

-- The macro cleanup stands in one row with Blizzard's window.
w, panel = open("cleanup")
local ax, ay, bx = w.rect(w.env.MacroFrame)
local cx, cy = w.rect(panel)
assert(math.abs(ay - cy) < .01 and cx - bx >= 0 and cx - bx <= 6, "cleanup not flush")
local _, _, _, low = w.rect(w.spaces.NRF.MacroTools.button)
assert(low <= cy, "the button covers the cleanup window")

-- The assistant is a page of the menu: same corner, the menu gives way, one button leads back. Also after moving the menu.
for _, moved in ipairs({false, true}) do
    w = open("menu")
    local N = w.spaces.NRF
    N.panel.SelectTab("bars")
    if moved then N.panel:ClearAllPoints() N.panel:SetPoint("TOPRIGHT", w.screen, "TOPRIGHT", -900, -150) end
    local _, top, edge = w.rect(N.panel)
    N.Bars.menuButton.scripts.OnClick()
    local page = N.Bars.window
    local _, y, x = w.rect(page)
    assert(page.shown and not N.panel.shown and math.abs(x - edge) < .01 and math.abs(y - top) < .01, "assistant elsewhere")
    page.back.scripts.OnClick()
    assert(N.panel.shown and not page.shown)
    local l, t, r, b = w.rect(page.back)
    local _, _, _, bottom = w.rect(page)
    assert(b <= bottom)
    for _, f in ipairs(parts(w, page)) do
        if f ~= page.back and f.kind == "Button" and f.parent == page and f.shown then
            local _, _, _, under = w.rect(f)
            assert(under <= t, "back button covers " .. tostring(f.text0))
        end
    end
end

-- The lock of the consumables is one of the drawn shapes; "bisher" keeps Blizzard's.
w = open("menu")
local lock = w.spaces.NRF.consumablesMenuLock
assert(lock.lookLock.texture:find("LookLock.tga", 1, true) and not lock:GetNormalTexture() and not lock:GetHighlightTexture())
w.spaces.NRF.SetConsumablesLockIcon(lock, true)
assert(lock.lookLock.texture:find("LookUnlock.tga", 1, true) and lock.lookLock.color[1] == w.spaces.NRF.Style.look.gold[1])
w = open("menu", {design = "classic"})
assert(w.spaces.NRF.consumablesMenuLock:GetNormalTexture().texture:find("LockButton-Locked-Up", 1, true))

-- The quest tracker and the HUD keep the texts they were approved with.
w = open("setup")
local text = w.spaces.UI.Style.Text(w.widget("Frame", w.screen), 15)
assert(text.font:find("FiraSansCondensed", 1, true) and w.project.GuideStyle.look == nil)
-- Korean and Chinese clients have no Open Sans letters.
w, panel = open("mail", {locale = "koKR"})
for _, f in ipairs(parts(w, panel)) do assert(not (f.font and f.font:find("OpenSans", 1, true)), "koKR") end
print("test_forever_windows: ok")
