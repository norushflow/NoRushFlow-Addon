-- Umstieg von 1.5.0 (zentrale #21): Makros, die 1.5.0 geschrieben hat, müssen weiterlaufen.
-- 432 Fälle: Zu jedem Text aus 1.5.0 muss der heutige Compiler ihn normal oder mit byteLimit genau so bauen.
local current = {Forever = "Shared/Modules/NRFRotationCompiler.lua", Retail = "Retail/Modules/ActionBars/NRFRotationCompiler.lua"}
local function load(client, path)
    local NRF = {}
    local Project = {client = client, Inline = function(german) return german end}
    function Project.Register(target, _, start) if target == "Both" or target == client then start("NoRushFlow", NRF) end end
    assert(loadfile(path))("NoRushFlow", Project)
    return NRF.RotationCompiler
end
local names = {[12] = "Gamma", [75] = "Automatischer Schuss"}
local function game(mode)
    return {tr = function(german) return german end, spellName = function(id) return names[id] end,
        channeled = function(name) return mode == "kanal" and name == "Beta" end,
        ground = function(name) return mode == "boden" and name == "Beta" and "cursor" or nil end,
        helpful = function() return mode == "heil" end, harmful = function() return mode ~= "heil" end}
end
local function step(name, id, repeats, once)
    return {name = name, castName = name, spellID = id, id = id, icon = 1, repeats = repeats or 1, oncePerTarget = once}
end
local sets = {
    ein = {step("Alpha", 10)}, zwei = {step("Alpha", 10, 2), step("Beta", 11)},
    eroeffnung = {step("Gamma", 12, 1, true), step("Alpha", 10, 2), step("Beta", 11)},
    makro = {{name = "M", macro = "/cast [harm] Alpha", icon = 1, repeats = 1}, step("Beta", 11)}, lang = {}, umlaut = {},
}
for i = 1, 14 do sets.lang[i] = step("Zauberspruch Nummer " .. i, 100 + i) end
for i = 1, 9 do sets.umlaut[i] = step("Großer Überzauber Ä" .. i, 200 + i) end

local cases, changed = 0, 0
for client, path in pairs(current) do
    local old, new = load(client, "tests/data/rotation_compiler_1.5.0.lua"), load(client, path)
    for _, mode in ipairs({"normal", "kanal", "boden", "heil"}) do
        for _, reset in ipairs({"target", "combat", "none"}) do
            for name, steps in pairs(sets) do
                for _, extra in ipairs({"", "prio", "attack"}) do
                    local record = {key = "BuddyRot1", label = "x", steps = steps, resetMode = reset,
                        priority = extra == "prio" and {12} or nil, attack = extra == "attack" and "melee" or nil}
                    local where = table.concat({client, mode, reset, name, extra}, " ")
                    local before = old.Compile(record, {game = game(mode)})
                    local now = new.Compile(record, {game = game(mode)})
                    local bytes = new.Compile(record, {game = game(mode), byteLimit = true})
                    cases = cases + 1
                    assert((before and before.body) == (bytes and bytes.body), where .. ": byteLimit must build the text of 1.5.0")
                    if (before and before.body) ~= (now and now.body) then
                        changed = changed + 1
                        assert(name == "umlaut", where .. ": only long sequences with umlauts may differ")
                    end
                    if before then
                        assert(now, where .. ": was possible before")
                        assert((before.runner and before.runner.count) == (bytes.runner and bytes.runner.count), where)
                    end
                end
            end
        end
    end
end
assert(cases == 432 and changed == 24, cases .. " / " .. changed)

-- Jede Länge rund um die Grenze, alle drei Rücksetzungen.
local clicks = {}
for client, path in pairs(current) do
    local old, new = load(client, "tests/data/rotation_compiler_1.5.0.lua"), load(client, path)
    for _, reset in ipairs({"target", "combat", "none"}) do
        for _, opener in ipairs({false, true}) do for count = 1, 9 do
            for pad = 0, 40 do
                local steps = {}
                for i = 1, count do steps[i] = step("Großer Überzauber Ä" .. i, 200 + i, 1, opener) end
                steps[count].name = steps[count].name .. ("x"):rep(pad)
                steps[count].castName = steps[count].name
                if opener then steps[count + 1] = step("Alpha", 10, 3) end
                local record = {key = "BuddyRot1", label = "x", steps = steps, resetMode = reset}
                local before, bytes = old.Compile(record, {game = game("normal")}), new.Compile(record, {game = game("normal"), byteLimit = true})
                assert((before and before.body) == (bytes and bytes.body), client .. reset .. count .. "/" .. pad)
                local now = new.Compile(record, {game = game("normal")})
                if reset == "none" and before and now.body ~= before.body and before.body:find("/click", 1, true) then clicks[client] = steps end
            end
        end end
    end
end

-- Anmeldung mit so einem alten Makro in beiden Clients: Der Knopf dahinter wird wieder belegt, Makro und Folge bleiben gleich.
local file = assert(io.open("tests/retail/retail_rotation_restore.lua"))
local source = file:read("*a"):match("^(.-)\nlocal function play")
file:close()
local widget, run = assert((loadstring or load)(source .. "\nreturn widget, run"))()
local function login(interface, client, macroText, savedText)
    local key, writes, shown = "BuddyRot1", 0, nil
    local record = {key = key, label = "Lang", steps = clicks[client], resetMode = "none", body = savedText, macroFormat = 2}
    local spec = client == "Retail" and 62 or 1
    local function write() writes = writes + 1 end
    local db = {
        NoRushFlowDB = {[client] = {buddy = {enabled = {characters = false, delves = false, omnium = false, transmog = false, meters = false,
            bars = false, mail = false, consumables = false, rings = false}, rotationStore = {MAGE = {serial = 1, specs = {[spec] = {record}}}}}}},
        NoRushFlowCharDB = {[client] = {buddy = {rotationPresetsOff = true}}},
        EditMacro = write, CreateMacro = write, DeleteMacro = write, MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30,
        GetNumMacros = function() return 0, 1 end,
        GetMacroInfo = function(index) if index == 121 then return key, 134400, macroText end end,
        GetMacroIndexByName = function(name) return name == key and 121 or 0 end,
        C_Macro = {GetMacroName = function(index) return index == 121 and key or nil end},
        IsLoggedIn = function() return true end, GetTime = function() return 10 end,
    }
    local env, spaces, fire = run(interface, {storage = db, active = {AzerothBuddyUI = client == "Retail", Foreverbuddyui = client == "Forever"}})
    spaces.NRF.CreateMinimap, spaces.NRF.InitializeGatherHighlight = function() end, nil
    env.UIParent = widget("Frame")
    env.CreateFrame = function(kind, name)
        local frame = widget(kind)
        frame.attrs = {}
        function frame:SetAttribute(field, value) self.attrs[field] = value end
        function frame:GetAttribute(field) return self.attrs[field] end
        if name then env[name] = frame end
        return frame
    end
    env.SecureHandlerWrapScript = function() end
    fire("PLAYER_LOGIN")
    shown = env["ForeverBuddySequence" .. key]
    assert(writes == 0 and record.body == savedText, client .. ": macro and sequence must stay untouched")
    return shown and shown.attrs.type and shown.attrs.count or 0
end
for client, interface in pairs({Retail = 120107, Forever = 16001}) do
    local record = {key = "BuddyRot1", label = "Lang", steps = assert(clicks[client], client), resetMode = "none"}
    local text = load(client, "tests/data/rotation_compiler_1.5.0.lua").Compile(record, {game = {}}).body
    assert(text ~= load(client, current[client]).Compile(record, {game = {}}).body)
    assert(login(interface, client, text, text) == 3, client .. ": the old macro must keep casting")
    assert(login(interface, client, text .. "\n/dance", text) == 0, client .. ": a macro changed by hand is not ours")
end
print("test_rotation_upgrade: ok (" .. cases .. " Fälle, " .. changed .. " mit altem Text, Anmeldung in beiden Clients)")
