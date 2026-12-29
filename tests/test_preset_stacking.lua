-- zentrale #52: both presets stack enemy name plates and only those. The value is read as CVarCallbackRegistry:GetCVarBitfieldDefault
-- does it (Blizzard_SharedXMLBase/CvarUtil.lua, identical in 12.1.7 and 1.60.1): a version byte, then six bits per byte.
for _, client in ipairs({"Retail", "Forever"}) do
    local file = assert(io.open(client .. "/Modules/Setup/Welcome.lua"))
    local source = file:read("*a")
    file:close()
    local values = {}
    for value in source:gmatch('{"nameplateStackingTypes", "([^"]*)"}') do values[#values + 1] = value end
    assert(#values == 1, client .. ": one entry in the preset")
    local mask = 0
    for i = 2, #values[1] do mask = mask + (values[1]:byte(i) - 0x40) * 64 ^ (i - 2) end
    assert(mask == 1, client .. ": enemy units only, got " .. mask)
    -- The list is only written by applyPreset, and that only runs from the layout step of the setup, with its tick.
    local calls = 0
    for _ in source:gmatch("applyPreset") do calls = calls + 1 end
    assert(calls == 2 and source:find("if withPreset then [^\n]*applyPreset%(%)"), client .. ": applied elsewhere")
end
print("test_preset_stacking: ok")
