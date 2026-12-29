-- Zentrale #52: MultiBar...:SetShown() blocked in combat. A small model of the client: whatever a Blizzard handler writes
-- while add-on code runs belongs to the add-on, and reading it later makes a secure update insecure.
local insecure, combat, blocked, quiet = false, false, {}, 0
local kept = {} -- fields written under the add-on's name
local slots, listeners, frames = {}, {}, {}
local gridEvents = {ACTIONBAR_SHOWGRID=true, ACTIONBAR_HIDEGRID=true}
local function native(name)
    local f = {events={}, shown=true}
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil quiet = quiet+1 end
    function f:IsEventRegistered(e) return self.events[e] or false end
    function f:IsShown() return self.shown end
    listeners[#listeners+1] = f
    if name then _G[name] = f end
    return f
end
local function fire(event, slot)
    for _, f in ipairs(listeners) do if f.events[event] and f.handler then f.handler(f, event, slot) end end
end
local function secure(fn, ...) local before = insecure insecure = false fn(...) insecure = before end
UIParent = native()
function InCombatLockdown() return combat end
function CreateFrame() local f = native() f.SetScript = function(self, _, fn) self.handler = fn end return f end
C_ActionBar = {GetActionTexture=function(slot) return slots[slot] end, ForceUpdateAction=function(slot) fire("ACTIONBAR_SLOT_CHANGED", slot) end}
local function draw(button)
    local texture = slots[button.action]
    button.icon.texture = texture
end
local function shownButtons(bar) -- ActionBarMixin:UpdateShownButtons
    for _, button in ipairs(bar.buttons) do if insecure and combat then blocked[#blocked+1] = button.name end end
end
local events = native("ActionBarButtonEventsFrame")
events.events.ACTIONBAR_SLOT_CHANGED = true
local bars = {MainActionBar={"ActionButton",0}, MultiBarBottomLeft={"MultiBarBottomLeftButton",60},
    MultiBarBottomRight={"MultiBarBottomRightButton",48}, MultiBarRight={"MultiBarRightButton",24}}
for name, def in pairs(bars) do
    local bar = native(name)
    bar.buttons = {}
    for e in pairs(gridEvents) do bar.events[e] = true end
    bar.handler = function(self)
        for _, b in ipairs(self.buttons) do if insecure then kept[b] = true end end
        shownButtons(self)
    end
    for i=1,12 do
        local b = {action=def[2]+i, name=def[1]..i, shown=true, icon={}}
        function b.icon:IsShown() return self.texture ~= nil end
        function b.icon:GetTexture() return self.texture end
        function b:IsShown() return self.shown end
        function b:Hide() self.shown = false end
        function b:Show() self.shown = true draw(self) end
        bar.buttons[i], _G[def[1]..i] = b, b
        frames[#frames+1] = {b, bar}
    end
end
events.handler = function(_, _, slot)
    for _, entry in ipairs(frames) do
        local b, bar = entry[1], entry[2]
        if b.action == slot then
            if insecure then kept[b] = true elseif kept[b] then insecure = true end
            draw(b)
            shownButtons(bar)
        end
    end
end
-- Blizzard's handler runs the body under its own name.
local refs = {}
local noRefresh
function SecureHandlerSetFrameRef(_, name, f) refs[name] = f end
function SecureHandlerExecute(_, body)
    if noRefresh then error("refused") end
    assert(not combat)
    secure(function() assert(loadstring("local self=... "..body))({GetFrameRef=function(_, name) return refs[name] end}) end)
end
local function write(slot, texture)
    fire("ACTIONBAR_SHOWGRID") slots[slot] = texture fire("ACTIONBAR_SLOT_CHANGED", slot) fire("ACTIONBAR_HIDEGRID")
end
local function run()
    local all = {}
    for _, slot in ipairs({1, 25, 49, 61}) do all[#all+1] = slot end
    return all
end
local function fight() -- a macro icon or an item count changes in combat, sent by the client itself
    combat, blocked = true, {}
    for _, slot in ipairs(run()) do secure(fire, "ACTIONBAR_SLOT_CHANGED", slot) end
    combat = false
    return #blocked
end
local function load()
    kept = {}
    local place = function(slot, texture) write(slot, texture) return "placed", nil, 3 end
    local NRF = {Bars={Table=function(v) return type(v)=="table" end, Number=function(v) return type(v)=="number" end,
        Public=function() return true end, Call=function(fn, ...) return fn(...) end, Place=place, Keypad={}, Tartarus={},
        Undo=function() error("undo failed", 0) end}, MacroTools={}}
    NRF.Bars.Keypad.Automatic = function() for i, slot in ipairs(run()) do NRF.Bars.Place(slot, i*100) end end
    assert(loadfile("Forever/Modules/ActionBars/Quiet.lua"))("NoRushFlow", {Register=function(client, _, fn)
        assert(client == "Forever") fn("NoRushFlow", NRF) end})
    return NRF.Bars
end
local function drawn() for _, slot in ipairs(run()) do
    for _, entry in ipairs(frames) do if entry[1].action == slot then assert(entry[1].icon.texture == slots[slot], slot.." picture") end end end end

-- The model shows the fault when the add-on writes directly.
insecure = true for _, slot in ipairs(run()) do write(slot, 1) end insecure = false
assert(fight() == 48, #blocked)
-- With the shield nothing is blocked on any bar, and the pictures are right.
local B = load()
insecure = true B.Keypad.Automatic() insecure = false
drawn()
assert(fight() == 0, blocked[1])
-- One pass per run, results and errors come through, the events are back.
quiet = 0
insecure = true
local a, b, c = B.Place(49, 7)
assert(a == "placed" and b == nil and c == 3 and quiet == 10, quiet)
local ok, why = pcall(B.Undo) assert(not ok and why == "undo failed")
insecure = false
assert(events.events.ACTIONBAR_SLOT_CHANGED and MainActionBar.events.ACTIONBAR_SHOWGRID and MultiBarRight.events.ACTIONBAR_HIDEGRID)
assert(fight() == 0)
-- Emptying a slot, and a refused refresh: the picture still follows.
insecure = true B.Place(49, nil) insecure = false
drawn()
noRefresh = true
insecure = true B.Place(61, 9) insecure = false
drawn()
noRefresh = nil
-- In combat and with the gamepad bars nothing is touched.
quiet, combat = 0, true B.Quiet(function() end) combat = false
InputUtil = {IsGamepadUIEnabled=function() return true end} B.Quiet(function() end)
assert(quiet == 0)
print("Forever quiet slots: no blocked buttons on any bar, pictures, nesting, errors, combat, gamepad OK")
