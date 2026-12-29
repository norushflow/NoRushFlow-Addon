-- Play test 89/90 (29.12.2026): NoRushFlow stands on its own. The TOC names no other add-on, neither as a dependency nor as a load order, the
-- package holds only its own files, and both clients start with nothing else installed.
local FIELDS = {Interface = true, Title = true, IconTexture = true, Notes = true, Author = true, Version = true, SavedVariables = true,
    SavedVariablesPerCharacter = true, ["X-Curse-Project-ID"] = true, ["X-Wago-ID"] = true}
local OTHERS = {"azerothbuddy", "foreverbuddy", "buddyrotation", "buddyreport", "keytutor", "screenshotui"}
local fields = 0
for line in io.lines("NoRushFlow.toc") do
    local field = line:match("^##%s*([^:]+):")
    if field then
        fields = fields + 1
        assert(FIELDS[field] or field:match("^Notes%-%a%a%a%a$"), "TOC field " .. field .. " needs a reason")
    end
    for _, name in ipairs(OTHERS) do assert(not line:lower():find(name, 1, true), "the TOC names " .. name .. ": " .. line) end
end
assert(fields >= 10, "the TOC cannot be read")
local pipe = assert(io.popen([==[python3 -B -c "import sys; sys.path.insert(0,'tools'); from package import manifest; print(*[p.as_posix() for p in manifest()[1]], sep='\n')"]==]))
local files = 0
for path in pipe:lines() do
    files = files + 1
    for _, name in ipairs(OTHERS) do assert(not path:lower():find(name, 1, true), "the package holds " .. path) end
    assert(not path:find("%.toc$") or path == "NoRushFlow.toc", "a second add-on: " .. path)
end
pipe:close()
assert(files > 300, "the manifest cannot be read")
-- The whole TOC in both clients, no other add-on loaded.
for _, client in ipairs(ONLY and ONLY({"Retail", "Forever"}) or {"Retail", "Forever"}) do
    local printed, options = {}, {env = {}}
    options.env.print = function(...) printed[#printed + 1] = tostring((...)) end
    local w
    if client == "Retail" then options.screen, options.pixels = {1920, 1200}, {3440, 1440} w = dofile("tests/retail_screen.lua")(options) w.begin()
    else local _, open = dofile("tests/forever_scenes.lua") w = open("menu", options) end
    local env = w.env
    local loaded = env.C_AddOns and env.C_AddOns.IsAddOnLoaded or env.IsAddOnLoaded
    for _, name in ipairs({"AzerothBuddy", "AzerothBuddyUI", "Foreverbuddy", "Foreverbuddyui", "BuddyRotation", "BuddyReport", "KeyTutor"}) do
        assert(not (loaded and loaded(name)), name .. " is loaded in the model")
    end
    assert(w.spaces.NRF and w.spaces.UI and env.SlashCmdList.NORUSHFLOW and type(env.NoRushFlowDB[client]) == "table", client .. " did not start alone")
    env.SlashCmdList.NORUSHFLOW("setup")
    assert(w.spaces.UI.welcome and w.spaces.UI.welcome:IsShown(), client .. ": the setup does not open")
    for _, text in ipairs(printed) do assert(not text:find("[Bb]uddy"), text) end
end
print("NoRushFlow alone ok")
