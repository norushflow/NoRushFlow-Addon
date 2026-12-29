-- UI.Foreign runs in the chat, minimap, quiet-mode and action button loops up to 1,000 times a second (#13).
-- It must protect like before and must not create a new function per call.
if arg and arg[0] and jit then jit.off() end
local secret = {}
for _, client in ipairs(ONLY and ONLY({"Retail", "Forever"}) or {"Retail", "Forever"}) do
local source = assert(io.open(client .. "/Modules/HUD/Core.lua")):read("*a")
local first = source:find("local function shielded", 1, true) or assert(source:find("function UI.Foreign", 1, true))
local last = assert(source:find("\nfunction UI.Text", first, true))
local UI = {Public = function(value) return value ~= secret end}
assert(loadstring("local UI = ...\n" .. source:sub(first, last)))(UI)
local function frame(forbidden) return {IsForbidden = function() return forbidden end, value = 7} end
local function read(f) return f.value, "second" end

local ok, value, second = UI.Foreign(frame(false), read)
assert(ok == true and value == 7 and second == "second")
assert(UI.Foreign(nil, read) == false and UI.Foreign(secret, read) == false)
local called = false
local function mark() called = true end
assert(UI.Foreign(frame(true), mark) == false and UI.Foreign(frame(secret), mark) == false and not called)
assert(UI.Foreign({}, mark) == false and not called) -- a frame without the method
assert(UI.Foreign(frame(false), function() error("broken") end) == false)
-- Nested calls keep their own frame and action.
local outer, inner = frame(false), frame(false)
outer.value, inner.value = 1, 2
local _, a, b = UI.Foreign(outer, function(f)
    local _, nested = UI.Foreign(inner, read)
    return f.value, nested
end)
assert(a == 1 and b == 2)

local target = frame(false)
UI.Foreign(target, read)
collectgarbage() collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 10000 do UI.Foreign(target, read) end
local grown = collectgarbage("count") - before
collectgarbage("restart")
assert(grown < 20, "UI.Foreign leaves memory behind per call: " .. grown .. " KB for 10,000 calls")
print(client .. " foreign frames: ok")
end
