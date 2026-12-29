-- Pure boot modules: client detection and legacy import, without the WoW API.
local function load(file)
    local NRF = {}
    assert(loadfile(file))("NoRushFlow", NRF)
    return NRF
end

local Client = load("Shared/Boot/Client.lua").Client
assert(Client.Detect(16001) == "Forever" and Client.Detect(19050) == "Forever")
assert(Client.Detect(120100) == "Retail" and Client.Detect(120100, 1, 1) == "Retail")
assert(Client.Detect(120100, 1, 2) == nil, "non-mainline project is not Retail")
assert(Client.Detect(110002) == nil and Client.Detect(20504) == nil and Client.Detect(200000) == "Retail")
assert(Client.Detect(nil) == nil and Client.Detect("12") == nil)

local Legacy = load("Shared/Boot/Legacy.lua").Legacy
local previous = Legacy.Names.Retail
local function config() return { account = {}, character = {} } end

-- Copy is deep and keeps shared references and cycles.
local source = { a = { b = 1 } }
source.self = source
local copy = Legacy.Copy(source)
assert(copy ~= source and copy.a ~= source.a and copy.a.b == 1 and copy.self == copy)

-- Import never overwrites an existing table.
local section = { keep = { x = 1 } }
assert(not Legacy.Import(section, "keep", { x = 2 }) and section.keep.x == 1)
assert(Legacy.Import(section, "new", { x = 3 }) and section.new.x == 3)
assert(not Legacy.Import(section, "none", nil))

-- Data import: old names, ScreenshotUIDB fallback, welcome version bump.
local cfg = config()
Legacy.ImportData(cfg, previous, "9.9.9", {
    AzerothBuddyDB = { v = 1 }, AzerothBuddyCharDB = { c = 1 },
    ScreenshotUIDB = { s = 1 }, AzerothBuddyUICharDB = { welcomeVersion = "0.1" },
})
assert(cfg.account.buddy.v == 1 and cfg.character.buddy.c == 1)
assert(cfg.account.ui.s == 1, "UI account data falls back to ScreenshotUIDB")
assert(cfg.character.ui.welcomeVersion == "9.9.9")
local again = config()
again.account.buddy = { own = true }
Legacy.ImportData(again, previous, "1", { AzerothBuddyDB = { v = 1 } })
assert(again.account.buddy.own and not again.account.buddy.v, "existing data is kept")
local forever = config()
Legacy.ImportData(forever, Legacy.Names.Forever, "1", { ForeverbuddyDB = { f = 1 }, ForeverbuddyuiDB = { u = 1 } })
assert(forever.account.buddy.f == 1 and forever.account.ui.u == 1)

-- BuddyRotation: nothing is copied. Only sequences of this character that NoRushFlow lacks count.
assert(not Legacy.ImportRotation, "the automatic import is gone")
local function sequence(key, label, spell, extra)
    local entry = { key = key, label = label, steps = { { name = spell, repeats = 2 } } }
    for name, value in pairs(extra or {}) do entry[name] = value end
    return entry
end
local function store(...) return { rotationStore = { MAGE = { serial = 3, specs = { [1] = { ... } } } } } end
local function missing(globals, own, class) return Legacy.MissingRotations(globals, own or {}, class or "MAGE") end
local fire = sequence("BuddyRot1", "Feuer", "Feuerball")
assert(missing({ BuddyRotationDB = store(fire) }))
assert(not missing({ BuddyRotationDB = store(fire) }, nil, "ROGUE"), "sequences of other classes are not this character's")
assert(not missing({ BuddyRotationDB = store(fire) }, store(sequence("NRFRot7", "Neu", "Feuerball"))), "same steps")
assert(not missing({ BuddyRotationDB = store(fire) }, store(sequence("BuddyRot1", "Feuer", "Frostblitz"))), "copied by 1.5.0, edited since")
assert(missing({ BuddyRotationDB = store(fire) }, store(sequence("BuddyRot1", "Frost", "Frostblitz"))), "same macro name, other sequence")
assert(not missing({ BuddyRotationDB = store(sequence("A", "S", "X", { preset = "damage" })) }), "untouched defaults do not count")
assert(missing({ BuddyRotationDB = store(sequence("A", "S", "X", { preset = "damage", presetCustom = true })) }))
assert(missing({ BuddyRotationCharDB = { rotations = { fire } } }))
assert(not missing({ BuddyRotationCharDB = { rotations = { fire }, rotationsMigrated = true } }))
for _, broken in ipairs({ {}, { BuddyRotationDB = 1, BuddyRotationCharDB = "x" }, { BuddyRotationDB = { rotationStore = { MAGE = 1 } } },
    { BuddyRotationDB = store(1, {}, { steps = {} }), BuddyRotationCharDB = { rotations = 3 } } }) do assert(not missing(broken)) end

print("test_boot: ok")
