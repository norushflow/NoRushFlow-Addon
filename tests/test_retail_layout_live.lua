-- Zentrale #80, play test 63/64 (28.12.2026): after a change of layout or specialization every frame has to stand where a fresh login puts
-- it, without a reload and without opening the Edit Mode. The buffs of a death knight did not.
-- Modelled: Blizzard's own handler places the systems of the layout after ours has seen the event.
local open = dofile("tests/retail_screen.lua")
local function copy(v) if type(v) ~= "table" then return v end local r = {} for k, x in pairs(v) do r[k] = copy(x) end return r end
local function options(store) return {screen = {2560, 1080}, pixels = {3440, 1440}, store = store} end
local function rects(w)
    local r = {}
    for name, f in pairs(w.env) do
        if type(name) == "string" and type(f) == "table" and rawget(f, "points") and rawget(f, "kids") then
            local ok, a, b, c, d = pcall(w.rect, f)
            if ok and a then r[name] = ("%.1f %.1f %.1f %.1f"):format(a, b, c, d) end
        end
    end
    return r
end
local seed = open(options()) seed.begin() assert(seed.arrange())
local store = copy(seed.store)
local target = store.activeLayout
local fresh = open(options(copy(store))) fresh.begin()
local want, count = rects(fresh), 0
for _ in pairs(want) do count = count + 1 end
assert(count > 40 and want.BuffFrame and want.Minimap and want.MicroMenu, "nothing measured")
for _, event in ipairs({"EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_SPECIALIZATION_CHANGED"}) do
    for _, login in ipairs({"own", "other"}) do
        local saved, other = copy(store), copy(store.layouts[1])
        other.layoutName = "Other"
        for _, s in ipairs(other.systems) do if s.system == 6 or s.system == 2 then
            s.anchorInfo, s.isInDefaultPosition = {point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 0, offsetY = 0}, false
        end end
        saved.layouts[#saved.layouts + 1] = other
        local away = 2 + #saved.layouts
        if login == "other" then saved.activeLayout = away end
        local w = open(options(saved)) w.begin()
        local function switch(index)
            w.store.activeLayout = index
            w.fire(event, "player")
            w.applyLayout(w.store.layouts[index - 2].systems)
        end
        if login == "own" then switch(away) for _ = 1, 4 do w.flush() end end
        switch(target) for _ = 1, 8 do w.flush() end
        local live = rects(w)
        for name, place in pairs(want) do
            assert(live[name] == place, event .. ", logged in with " .. login .. ": " .. name .. " fresh " .. place .. ", live " .. tostring(live[name]))
        end
    end
end
print("layout change without reload: same places as after a login (" .. count .. " frames)")
