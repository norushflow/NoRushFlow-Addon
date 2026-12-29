-- zentrale #52: a level-up in combat makes Blizzard lay out its status bars again. The strip at the top must not jump to
-- Blizzard's place until the next fight, and nothing protected may be written in combat.
local file = assert(io.open("Retail/Modules/Progress.lua")):read("*a")
local function run(protected)
    local combat, writes, watchers = false, 0, {}
    local function frame(guarded)
        local f = {points = {}, scripts = {}}
        local function write(name, action)
            f[name] = function(self, ...)
                if combat and guarded then writes = writes + 1 end
                action(self, ...)
            end
        end
        write("ClearAllPoints", function(self) self.points = {} end)
        write("SetPoint", function(self, ...) self.points = {...} end)
        write("SetAllPoints", function() end)
        write("SetSize", function(self, w, h) self.w, self.h = w, h end)
        write("SetScale", function() end)
        function f:IsForbidden() return false end
        function f:IsProtected() return not not guarded end
        function f:SetScript(name, fn) self.scripts[name] = fn end
        function f:RegisterEvent(event) self[event] = true end
        function f:UnregisterEvent(event) self[event] = nil end
        return f
    end
    local main, second = frame(protected), frame(protected)
    local manager = frame()
    main.bars, second.bars = {frame(protected)}, {frame(protected)}
    manager.barContainers = {main, second}
    -- Blizzard's own place at the lower right, set without the hooked method, then the announced update.
    function manager:UpdateBarVisuals() end
    local function blizzard()
        for _, c in ipairs(manager.barContainers) do c.points, c.w, c.h = {"BOTTOMRIGHT", nil, "BOTTOMRIGHT", -10, 300}, 571, 17 end
        manager:UpdateBarVisuals()
    end
    local palette = setmetatable({}, {__index = function() return {1, 1, 1, 1} end})
    local UI = {Public = function() return true end, LookStyle = {}, Style = {Color = palette}, Panel = frame}
    local env = setmetatable({
        InCombatLockdown = function() return combat end, StatusTrackingBarManager = manager, UIParent = {},
        CreateFrame = function() local f = frame() watchers[#watchers + 1] = f return f end,
        hooksecurefunc = function(object, name, fn)
            local own = object[name]
            object[name] = function(...) own(...) fn(...) end
        end,
    }, {__index = _G})
    local NRF = {LookMenu = function() return {Palette = palette} end,
        Register = function(_, _, loader) setfenv(loader, env)(nil, UI, {account = {ui = {}}}) end}
    setfenv(assert(loadstring(file, "@Progress.lua")), env)(nil, NRF)
    local function ours() return main.points[1] == "TOP" and main.points[5] == -2 and main.w == 900 and main.h == 4 and second.points[5] == -12 end
    UI.PositionProgress()
    assert(ours(), "place before the fight")
    combat = true
    blizzard()
    assert(writes == 0, "protected frame written in combat")
    assert(ours() == not protected, "place after the level-up")
    combat = false
    for _, f in ipairs(watchers) do if f.PLAYER_REGEN_ENABLED then f.scripts.OnEvent(f, "PLAYER_REGEN_ENABLED") end end
    assert(ours(), "place after the fight")
    for _, f in ipairs(watchers) do assert(not f.PLAYER_REGEN_ENABLED, "still waiting") end
end
run(false)
run(true)
print("Retail progress bar: level-up in combat OK")
