-- Zentrale #52: twelve slots on bars 1 to 3 of the Forever layout, everything else as in the tested layout of test.34.
local file = assert(io.open("Forever/Modules/Setup/EditLayout.lua")):read("*a")
local layout = assert(file:match("%[=%[(5 0 59 .-)%]=%]"))
-- Edit Mode writes setting and value as one character each, starting at "#".
local function bar(index)
    local anchor, settings = layout:match(" ?0 "..index.." (%d %d %d %S+ %S+ %S+ %-1) (%S+)")
    local values = {}
    for i = 1, #settings, 2 do values[settings:byte(i) - 35] = settings:byte(i + 1) - 35 end
    return anchor, values
end
for index = 0, 2 do
    local _, v = bar(index)
    assert(v[0] == 0 and v[1] == 1 and v[2] == 12, "bar "..(index + 1))
    assert(50 + v[3] * 10 == 80 and v[4] == 2 and v[9] == 1)
end
-- Bars 1 to 3 start on the left above the chat, bar 4 stands upright on the right edge. The stance bar keeps its place.
assert(bar(0) == "0 6 6 UIParent 32.0 300.0 -1" and bar(1) == "0 6 0 MainActionBar 0.0 4.0 -1")
assert(bar(2) == "0 0 6 MainActionBar 0.0 -4.0 -1")
local place, v = bar(3)
assert(place == "0 5 5 UIParent -3.0 -77.0 -1" and v[0] == 1 and v[2] == 12, place)
assert(bar(11) == "0 8 6 BagsBar -407.5 0.5 -1")
-- Nothing else changed: with the old values put back the text is the one of test.34 (155201e).
local old, n = layout:gsub("##%$%$%%/&&'%%", "##$$%%*&''%%")
assert(n == 3)
for new, before in pairs({["0 0 0 6 6 UIParent 32.0 300.0 -1"]="0 0 0 4 4 UIParent 0.0 -236.6 -1",
    ["0 3 0 5 5 UIParent -3.0 -77.0 -1 #$$$"]="0 3 0 8 6 BagsBar -3.5 0.5 -1 ##$$",
    ["0 11 0 8 6 BagsBar -407.5 0.5 -1"]="0 11 0 8 6 MultiBarRight -4.0 0.0 -1"}) do
    local from, to = old:find(new, 1, true)
    assert(from, new)
    old = old:sub(1, from - 1)..before..old:sub(to + 1)
end
local sum = 5381
for i = 1, #old do sum = (sum * 33 + old:byte(i)) % 4294967296 end
assert(sum == 1113719448, sum)
print("Forever twelve slots in the tested layout OK")
