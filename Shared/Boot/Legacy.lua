local _, NRF = ...

-- Pure import of data from the old standalone add-ons. No WoW calls: the SavedVariables
-- globals are passed in, so the tests can feed their own tables.
local Legacy = {}
NRF.Legacy = Legacy

-- SavedVariables names and slash handler keys of the old add-ons, per client.
Legacy.Names = {
    Retail = {
        NRF = { "AzerothBuddy", "AzerothBuddyDB", "AzerothBuddyCharDB" },
        UI = { "AzerothBuddyUI", "AzerothBuddyUI", "AzerothBuddyUICharDB", "ScreenshotUIDB" },
        uiSlash = "NRFUI",
        menuSlash = "NRFMENU",
        commands = {
            chars = "NRFCHARS", bars = "NRFBARS", meter = "NRFMETERS",
            transmog = "NRFTRANSMOG", delves = "TIEFENBEGLEITER", omnium = "NRFOMNIUM",
            rotation = "NRFROTATION", rota = "NRFROTATION", ring = "NRFRING", rings = "NRFRING",
            beacon = "NRFBEACON",
        },
        help = "setup · ui · chars · bars · meter · transmog · delves · omnium · rotation · ring · beacon · taint",
    },
    Forever = {
        NRF = { "Foreverbuddy", "ForeverbuddyDB", "ForeverbuddyCharDB" },
        UI = { "Foreverbuddyui", "ForeverbuddyuiDB", "ForeverbuddyuiCharDB" },
        uiSlash = "NRFUI",
        menuSlash = "NRFMENU",
        commands = {
            chars = "NRFCHARS", bars = "NRFBARS", meter = "NRFMETERS",
            transmog = "NRFTRANSMOG", mail = "NRFMAIL",
            consumables = "NRFCONSUMABLES", rotation = "NRFROTATION", rota = "NRFROTATION", ring = "NRFRING", rings = "NRFRING",
            beacon = "NRFBEACON", lagerfeuer = "NRFCAMPFIRE", campfire = "NRFCAMPFIRE",
        },
        help = "setup · ui · chars · bars · meter · transmog · mail · consumables · rotation · ring · beacon · lagerfeuer · taint",
    },
}

function Legacy.Copy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, entry in pairs(value) do
        result[key] = Legacy.Copy(entry, seen)
    end
    return result
end

-- Copies source into section[key] unless that already holds a table. True if it copied.
function Legacy.Import(section, key, source)
    if type(section[key]) ~= "table" and type(source) == "table" then
        section[key] = Legacy.Copy(source)
        return true
    end
end

-- Imports the old add-on data (buddy and ui, account and character) from the globals table.
function Legacy.ImportData(config, previous, version, globals)
    Legacy.Import(config.account, "buddy", globals[previous.NRF[2]])
    Legacy.Import(config.character, "buddy", globals[previous.NRF[3]])
    local ui = globals[previous.UI[2]]
    if type(ui) ~= "table" and previous.UI[4] then ui = globals[previous.UI[4]] end
    Legacy.Import(config.account, "ui", ui)
    if Legacy.Import(config.character, "ui", globals[previous.UI[3]]) then
        local character = config.character.ui
        if type(character.welcomeVersion) == "string" then character.welcomeVersion = version end
    end
end

-- True if the standalone BuddyRotation holds sequences of this character or its class that NoRushFlow
-- does not have. Untouched defaults do not count. Nothing is copied or changed on either side.
function Legacy.MissingRotations(globals, own, class)
    local function steps(entry)
        local parts = {}
        for _, step in ipairs(entry.steps) do
            if type(step) == "table" then
                parts[#parts + 1] = tostring(step.name) .. ":" .. tostring(step.repeats or 1)
                    .. (step.oncePerTarget and "o" or "") .. (step.macro or "")
            end
        end
        return table.concat(parts, "|")
    end
    local function each(root, visit)
        local store = type(root) == "table" and root.rotationStore
        local data = type(store) == "table" and store[class]
        for _, list in pairs(type(data) == "table" and type(data.specs) == "table" and data.specs or {}) do visit(list) end
    end
    local known, missing = {}, false
    local function valid(entry) return type(entry) == "table" and type(entry.steps) == "table" and #entry.steps > 0 end
    local function name(entry) return tostring(entry.key) .. "\n" .. tostring(entry.label) end
    each(own, function(list)
        for _, entry in ipairs(type(list) == "table" and list or {}) do
            if valid(entry) then known[steps(entry)], known[name(entry)] = true, true end
        end
    end)
    local function check(list)
        for _, entry in ipairs(type(list) == "table" and list or {}) do
            if valid(entry) and (not entry.preset or entry.presetCustom)
                and not known[steps(entry)] and not known[name(entry)] then missing = true end
        end
    end
    each(globals.BuddyRotationDB, check)
    local character = globals.BuddyRotationCharDB
    -- BuddyRotation moved this older list into its store; what is left of it is only a remainder.
    if type(character) == "table" and not character.rotationsMigrated then check(character.rotations) end
    return missing
end
