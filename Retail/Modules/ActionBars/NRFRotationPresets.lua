local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _, NRF = ...
local Brand = NRF.RotationBrand

-- Leveling defaults: a short cycle plus an optional opener or cooldown steps.
-- Each press advances through the cycle. Repeating a core spell gives it more attempts.
-- Entries are spell IDs (Forever: first rank, or the first trainer rank of talent spells), or ordered alternatives with optional x repeats.
-- Only learned spells get compiled. Each class has a starter cycle before specializing.
local Presets = {
Retail = {
    WARRIOR = {
        start = {cycle = {1464, 23922}},
        [71] = {cd = {107574, {262161, 167105}}, cycle = {12294, 7384, 1464}},
        [72] = {cd = {1719}, cycle = {23881, 85288, 184367}},
        -- Reserve Rage for manual mitigation. Devastator can replace the active filler.
        [73] = {cycle = {23922, 6343, {20243, bookOnly = true}},
            blocks = {attack = "melee", assisted = true, {23922, 6343, {20243, bookOnly = true}}}},
    },
    PALADIN = {
        heal = 65,
        start = {cycle = {{1279187, 35395}, 20271}},
        [65] = {cd = {375576}, cycle = {20473, {275773, 20271}, {1279187, 35395}},
            heal = {cycle = {20473, {156322, 85673}, 19750}}},
        [66] = {
            -- The hammer is the repeatable Holy Power generator. Fall back to the starter strike.
            cycle = {{275779, 20271}, {204019, 53595, 1279187, 35395, x = 2}, 31935, 375576, 26573},
        },
        [70] = {
            attack = "melee",
            -- Each cooldown and the assistant get their own press. Wings may be passive.
            cycle = {184575, {31884, 231895, bookOnly = true}, 343527, 20271, 255937,
                {383328, 85256}, 375576, {407480, 184575, 1279187, 35395}, {383328, 85256}},
        },
    },
    HUNTER = {
        start = {cycle = {56641, 185358}},
        [253] = {cycle = {{217200, 56641}, 34026, {193455, 185358}}, cd = {19574}},
        [254] = {cd = {288613}, cycle = {19434, {466930, bookOnly = true}, 257044, 185358, 56641}},
        [255] = {cd = {1250646}, cycle = {259489, 259495, {1261193, bookOnly = true}, {259387, 186270}}},
    },
    ROGUE = {
        start = {cycle = {{1752, x = 2}, 196819}},
        [259] = {cd = {360194}, once = {703}, cycle = {{1329, 1752, x = 2}, 1943, {1329, 1752, x = 2}, {32645, 196819}}},
        [260] = {cd = {13750, 51690}, cycle = {{193315, 1752, x = 2}, 185763, {2098, 196819}}},
        [261] = {cd = {185313, 280719}, cycle = {{200758, 53, x = 2}, 196819, 185438}},
    },
    PRIEST = {
        heal = 256,
        start = {cycle = {585, 589}},
        [256] = {once = {589}, cycle = {47540, 8092, 585}, heal = {cycle = {17, 47540, 2061}}},
        [257] = {cd = {88625}, mouseover = true, cycle = {14914, {585, x = 2}},
            heal = {cycle = {2050, 33076, 2061}}},
        -- Keep the filler behind learned leads; the Retail Assistant has its own final step.
        [258] = {cd = {228260, 263165}, once = {34914, 589}, cycle = {335467, 8092, 1227280, {15407, 585}},
            blocks = {channel = {15407, 263165}, assisted = true,
                {{spell = 34914, once = true}, {spell = 589, once = true}, "assistant", 8092, {15407, 585}, lead = 4},
                {"assistant", 8092, {15407, 585}},
                {228260, 120644, "assistant", 8092, {15407, 585}, lead = 4},
                {335467, "assistant", 8092, {15407, 585}, lead = 3},
                {"assistant", 8092, {15407, 585}},
                {1242173, 263165, "assistant", 1227280, {15407, 585}, lead = 4},
                {"assistant", 8092, {15407, 585}},
                {1227280, 8092, "assistant", {15407, 585}},
            }},
    },
    DEATHKNIGHT = {
        start = {cycle = {316239, 49998, 47541}},
        -- Blood: build Bone Shield first. Death Strike needs a lead of its own to spend Runic Power.
        [250] = {attack = "melee", cd = {49028}, cycle = {195182, 206930, 49998, 50842},
            blocks = {
                {195182, 206930},
                {50842, 206930},
                {49028, 206930},
                {49998, 206930, 50842},
            }},
        [251] = {cd = {51271, 279302}, cycle = {49020, 49143, 49184}},
        [252] = {cd = {42650}, once = {77575}, cycle = {85948, {55090, x = 2}, 47541}},
    },
    SHAMAN = {
        heal = 264,
        start = {cycle = {188196, 470411}},
        [262] = {cd = {{191634, 383009}}, once = {470411}, cycle = {51505, {117014, 8042}, 188196}},
        [263] = {cd = {{384352, 466772, 114051}}, cycle = {{17364, 73899}, 60103, 187874}},
        [264] = {once = {470411}, cycle = {51505, 188196},
            heal = {cycle = {61295, {77472, 8004}}}},
    },
    MAGE = {
        start = {cycle = {{116, 133, 30451}, 319836}},
        [62] = {cd = {365350, 321507}, cycle = {{30451, x = 3}, 5143, 44425}},
        -- Fire: Pyroblast depends on procs a macro cannot see (hard cast otherwise), so the assistant picks it.
        [63] = {cd = {190319}, cycle = {{431044, 133}, 108853, 11366},
            blocks = {assisted = true,
                {"assistant", {431044, 133}},
                {190319, "assistant", {431044, 133}},
                {"assistant", {431044, 133}},
                {108853, "assistant", {431044, 133}},
            }},
        -- Frost, built from macro blocks: every press runs one block and tries its lines top to bottom, so a
        -- spell on cooldown falls through to the next line. x = weight (presses during a cast are lost). An
        -- instant needs its own block, a cast-time line above it would always win. cycle only lists the spells.
        -- Frostbolt comes first in the blocks: casting the base spell fires its replacement Frostfire Bolt.
        [64] = {cycle = {{431044, 116}, 44614, 30455, 199786, 84714, 205021},
            blocks = {channel = 205021,
                {x = 3, 199786, {116, 431044}},
                {44614, {116, 431044}},
                {30455},
                {x = 2, 205021, {116, 431044}},
                {84714, {116, 431044}}}},
    },
    WARLOCK = {
        start = {cycle = {686, 172}},
        [265] = {cd = {205180}, once = {980, {445468, 172}}, cycle = {{1259790, 30108}, {198590, 686}, 48181}},
        -- Demonology: Demonbolt is only worth it as a proc (instant), so no block casts it; the assistant does.
        [266] = {cd = {265187}, cycle = {686, 105174, 264178},
            blocks = {assisted = true,
                {"assistant", 686},
                {104316, "assistant", 686},
                {"assistant", 686},
                {105174, "assistant", 686},
                {265187, "assistant", 686},
            }},
        [267] = {once = {{445468, 348}}, cycle = {17962, 29722, 116858}},
    },
    MONK = {
        heal = 270,
        start = {cycle = {100780, 100784}},
        [268] = {cd = {132578}, cycle = {{205523, 100784}, 121253, 115181, 100780}},
        [269] = {cd = {{1249625, 123904}, 443028}, cycle = {100780, 113656, 107428, 100784}},
        [270] = {cycle = {100780, 100784, 107428}, heal = {cycle = {115151, 116670, 124682}}},
    },
    DRUID = {
        heal = 105,
        start = {once = {8921}, cycle = {{190984, 5176}}},
        [102] = {cd = {{102560, 194223}, {274281, 202770}}, once = {8921, 93402},
            cycle = {{190984, 5176}, 194153, 78674}},
        [103] = {cd = {5217, {102543, 106951}}, once = {1822}, cycle = {{5221, x = 3}, 1079, {5221, x = 3}, 22568}},
        [104] = {cycle = {33917, 77758, 6807}},
        [105] = {once = {8921}, cycle = {{190984, 5176}},
            heal = {cycle = {33763, 774, 18562, 8936, {48438, bookOnly = true}}}},
    },
    DEMONHUNTER = {
        start = {cycle = {{162243, 344859}, {162794, 344862}}},
        [577] = {cd = {370965}, cycle = {{198013, bookOnly = true}, 188499,
            {232893, 162243, 344859, bookOnly = true}, {258860, bookOnly = true}, {162794, 344862}}},
        -- Vengeance builds fragments before the first dedicated spender block.
        [581] = {attack = "melee", cd = {212084}, cycle = {{263642, 203782}, 228477, 258920, 204596},
            blocks = {assisted = true, channel = 212084,
                {258920, {spell = 204596, at = "player"}, {263642, 203782}},
                {{263642, 203782}, 228477},
                {212084, {263642, 203782}},
                {{247454, 228477}, 258920, {263642, 203782}, 232893},
                {{263642, 203782}, 204157, 228477},
            }},
        [1480] = {cd = {1217605}, cycle = {473662, 1226019, 473728, 1221150},
            blocks = {assisted = true, channel = {473728, 1221150},
                {1217605, 1221150, 473662},
                {1226019, 473662},
                {473728, 473662},
                {1245412, 1241937, 473662},
                {473728, 1226019, 473662},
                {473662},
            }},
    },
    EVOKER = {
        heal = 1468,
        start = {cycle = {361469, 356995}},
        -- Empower spells (Fire Breath, Eternity Surge) get their own block; a key press only taps them, so they
        -- come out at the lowest rank unless the key is held.
        [1467] = {cd = {375087}, cycle = {{382266, 357208}, {382411, 359073}, 356995, 361469, 362969}},
        [1468] = {cycle = {361469, 356995}, heal = {cycle = {364343, 366155, {382614, 355936}, 367226, 361469}}},
        [1473] = {cycle = {{408092, 396286}, 395160, 361469}, cd = {395152, 404977}},
    },
},
Forever = {
    WARRIOR = {
        attack = "melee",
        -- Reactive attacks should not consume a full step when their condition is missing.
        start = {once = {772}, priority = {402927, 5308}, cycle = {78}},
        -- Spearing Strike generates Rage. On cooldown the same press can still try a spender.
        {once = {772}, priority = {402927, 5308, 7384, 1310222}, cycle = {12294, 78}},
        {priority = {402927, 5308}, cycle = {23881, 78}},
        {priority = {6572}, cycle = {23922, 7386}, cd = {2565}},
    },
    PALADIN = {
        attack = "melee",
        heal = 1,
        start = {once = {{21084, 20287}}, priority = {24275, 879}, cycle = {20271, 679}},
        {once = {{21084, 20287}}, priority = {24275, 879}, cycle = {20271, 679, 1311606},
            heal = {cd = {20216}, cycle = {1311606, 19750, 635}}},
        {once = {{1311649, 21084, 20287}}, priority = {24275, 879}, cycle = {679, 20271, 26573}, cd = {20925}},
        {once = {{20375, 21084, 20287}}, priority = {24275, 879}, cycle = {20271, 679}},
    },
    HUNTER = {
        attack = "ranged",
        -- Extra attempts on the same press, in order. Wing Clip stays manual.
        melee = {2973, 1495, 19306, 1317257},
        -- Hawk shares Arcane Shot's cooldown. Keep Multi-Shot (shares Aimed Shot) on a separate key.
        start = {once = {1130, 1978}, cycle = {{3044, 2973}}},
        {once = {1130, 1978}, cycle = {{1293241, 3044, 2973}, 19434}, cd = {19574}},
        {cd = {3045}, once = {1130, 1978}, cycle = {19434, {3044, 2973}}},
        {cd = {3045}, once = {1130, 1978}, cycle = {{3044, 2973}}},
    },
    ROGUE = {
        attack = "melee",
        start = {cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        {cd = {14177}, cycle = {{399956, 1752, x = 2}, 5171, {399956, 1752, x = 2}, 2098}},
        {cd = {13750}, priority = {14251}, cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        -- Hemorrhage strengthens Rupture. Death Mark also benefits from those bleed ticks.
        {cycle = {{16511, 1752, x = 2}, 5171, {16511, 1752, x = 2}, {1943, 2098},
            {16511, 1752, x = 2}, {1316709, 2098, bookOnly = true}}},
    },
    PRIEST = {
        -- Keep the shared starter/Shadow fallback separate from Discipline.
        heal = "basic",
        basic = {heal = {cd = {10060}, cycle = {17, {2061, 2050, 2052}, 139}}},
        start = {once = {589}, cycle = {585, 8092, 14914}},
        -- Power in Light rewards casting Holy Fire before Penance and Smite.
        {once = {589}, cycle = {14914, {402174, 1240720, 1240721, 1316995, bookOnly = true}, 585, 8092},
            heal = {cd = {10060}, cycle = {17,
                {402174, 1240720, 1240721, 1316995, bookOnly = true},
                {2061, 2050, 2052}, 139}}},
        {cycle = {14914, 585, 8092}, heal = {cycle = {139, 401859, {2060, 2054, 2050, 2052}, 2061}}},
        {once = {589, 2944}, cycle = {8092, {15407, 17311, 585}}},
    },
    SHAMAN = {
        heal = 3,
        -- Earth Shock is the interrupt and shares Flame Shock's cooldown.
        start = {once = {8050}, cycle = {{403, 8042}}},
        {cd = {16166}, once = {8050}, cycle = {408490, {403, x = 2}}},
        {attack = "melee", cd = {425336}, once = {8050}, cycle = {17364, 403}},
        {once = {8050}, cycle = {403}, heal = {cd = {16188}, cycle = {408521, {8004, 331}}}},
    },
    MAGE = {
        start = {cycle = {133, 2136}},
        {cd = {12042}, cycle = {{400574, 133}, 5143, {1326079, 2136}}},
        {cd = {11129}, cycle = {{133, x = 2}, 2136}},
        {cycle = {{116, x = 2}, {1312002, 2136}}},
    },
    WARLOCK = {
        start = {once = {348, 172, 980}, cycle = {686}},
        {once = {172, 980, 18265}, cycle = {{1316697, 686}}},
        {once = {172, 980}, cycle = {686}},
        {once = {348, 172, 980}, cycle = {{412758, 686}}},
    },
    DRUID = {
        heal = 3,
        start = {once = {8921}, cycle = {5176}},
        {once = {8921, 5570}, cycle = {{5176, x = 2}, 2912}},
        bear = {attack = "melee", cycle = {1328617, 407995, 6807}},
        {attack = "melee", cd = {5217}, once = {1822}, cycle = {{1082, x = 3}, 1079, {1082, x = 3}, 1328618}},
        {once = {8921}, cycle = {5176}, heal = {cd = {17116, 408120}, cycle = {774, {8936, 5185}, 18562}}},
    },
},
}
NRF.RotationPresets = Presets

-- Spells worth an own key next to the sequence: interrupt, protection, control, movement and
-- support. The editor lists the first six that are learned and not part of the sequence.
NRF.RotationExtras = {
Retail = {
    WARRIOR = {{6552, "kick"}, {2565, "def"}, {190456, "def"}, {6572, "util"}, {118038, "def"}, {184364, "def"}, {871, "def"}, {107570, "cc"}, {100, "move"}, {97462, "def"}, {6544, "move"}, {5246, "cc"}},
    PALADIN = {{96231, "kick"}, {53600, "def"}, {642, "def"}, {633, "def"}, {213644, "util"}, {4987, "util"}, {853, "cc"}, {190784, "move"}, {498, "def"}, {1044, "util"}},
    HUNTER = {{147362, "kick"}, {187707, "kick"}, {109304, "def"}, {186265, "def"}, {187650, "cc"}, {781, "move"}, {5384, "def"}, {186257, "move"}},
    ROGUE = {{1766, "kick"}, {185311, "def"}, {5277, "def"}, {408, "cc"}, {2983, "move"}, {1856, "move"}, {31224, "def"}, {2094, "cc"}},
    PRIEST = {{15487, "kick"}, {19236, "def"}, {527, "util"}, {213634, "util"}, {8122, "cc"}, {586, "def"}, {73325, "util"}, {528, "util"}},
    DEATHKNIGHT = {{47528, "kick"}, {48707, "def"}, {48792, "def"}, {49576, "util"}, {221562, "cc"}, {48265, "move"}},
    SHAMAN = {{57994, "kick"}, {108271, "def"}, {77130, "util"}, {51886, "util"}, {192058, "cc"}, {2645, "move"}, {51514, "cc"}},
    MAGE = {{2139, "kick"}, {45438, "def"}, {475, "util"}, {118, "cc"}, {1953, "move"}, {212653, "move"}, {122, "cc"}},
    WARLOCK = {{104773, "def"}, {108416, "def"}, {6789, "cc"}, {30283, "cc"}, {5782, "cc"}, {48020, "move"}},
    MONK = {{116705, "kick"}, {115203, "def"}, {322101, "def"}, {218164, "util"}, {115450, "util"}, {119381, "cc"}, {109132, "move"}, {115078, "cc"}},
    DRUID = {{106839, "kick"}, {78675, "kick"}, {192081, "def"}, {22812, "def"}, {88423, "util"}, {2782, "util"}, {5211, "cc"}, {1850, "move"}, {61336, "def"}},
    DEMONHUNTER = {{183752, "kick"}, {198589, "def"}, {179057, "cc"}, {217832, "cc"}, {195072, "move"}, {196718, "def"}},
    EVOKER = {{351338, "kick"}, {363916, "def"}, {365585, "util"}, {360823, "util"}, {358267, "move"}, {368970, "cc"}, {360806, "cc"}},
},
Forever = {
    WARRIOR = {{72, "kick"}, {6552, "kick"}, {20230, "def"}, {871, "def"}, {12975, "def"}, {1715, "cc"}, {100, "move"}, {355, "util"}, {5246, "cc"}},
    PALADIN = {{498, "def"}, {1311015, "def"}, {642, "def"}, {633, "def"}, {853, "cc"}, {1152, "util"}, {4987, "util"}, {1022, "util"}},
    HUNTER = {{5116, "cc"}, {2643, "util"}, {1310687, "util"}, {2974, "cc"}, {19263, "def"}, {5384, "def"}, {781, "move"}, {1499, "cc"}, {5118, "move"}},
    ROGUE = {{1766, "kick"}, {5277, "def"}, {2983, "move"}, {1856, "move"}, {1776, "cc"}, {408, "cc"}, {6770, "cc"}, {2094, "cc"}},
    PRIEST = {{15487, "kick"}, {17, "def"}, {586, "def"}, {8122, "cc"}, {527, "util"}, {528, "util"}, {552, "util"}},
    MAGE = {{2139, "kick"}, {11426, "def"}, {11958, "def"}, {11366, "util"}, {118, "cc"}, {122, "cc"}, {1953, "move"}, {1463, "def"}, {475, "util"}},
    WARLOCK = {{5782, "cc"}, {1293817, "util"}, {6789, "def"}, {1454, "util"}, {755, "util"}, {5484, "cc"}, {6229, "def"}},
    SHAMAN = {{8042, "kick"}, {421, "util"}, {8056, "cc"}, {2484, "cc"}, {2645, "move"}, {370, "util"}, {526, "util"}, {8177, "def"}},
    DRUID = {{1238122, "kick"}, {22812, "def"}, {339, "cc"}, {2782, "util"}, {2893, "util"}, {783, "move"}, {20484, "util"}, {2637, "cc"}},
},
}

local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end
local call = NRF.Bars.Call

local spellName = NRF.Bars.SpellName

-- Match an active spellbook slot first, including slots replaced by talents.
local known, knownByID = {}, {}
-- No confirmed class path in 71586. A matching name or a known-only flag is insufficient.
local needsActiveSlot = {[199786]=true, [203782]=true, [1221150]=true, [367226]=true, [382614]=true}
local strictBook
local function knownSpell(id, activeOnly)
    if strictBook then
        local spell = strictBook(id, nil, true)
        if id == 77472 and spell then
            local heal = NRF.Bars.Tartarus.RestorationHeal(spell)
            if heal then return heal.name, select(2,spellName(heal.id)) end
            return
        end
        if NRF.CharacterRotation.Eligible(spell) then return spell.name, select(2,spellName(spell.id)) end
        return
    end
    local slot = knownByID[id]
    if slot == nil and C_Spell and not needsActiveSlot[id] then
        local override = call(C_Spell.GetOverrideSpell, id, 0, true)
        if type(override) == "number" and override ~= id then slot = knownByID[override] end
    end
    if slot == false then return end
    local name, icon = spellName(id)
    if slot then
        -- Cast via the base spell so WoW follows replacement procs inside combat.
        return slot.name, slot.icon or icon, name ~= slot.name and name or nil
    end
    if not name or activeOnly or needsActiveSlot[id] then return end
    local book = known[name]
    if book then return name, book ~= true and book or icon end
    if C_Spell and call(C_Spell.IsSpellPassive, id) then return end
    local level = call(UnitLevel, "player")
    local required = call(C_Spell and C_Spell.GetSpellLevelLearned or GetSpellLevelLearned, id)
    if type(level) == "number" and type(required) == "number" and required > level then return end
    if call(IsPlayerSpell, id) or call(IsSpellKnownOrOverridesKnown, id)
        or (C_SpellBook and call(C_SpellBook.IsSpellKnown, id)) then
        return name, icon
    end
end

local function firstKnown(entry, activeOnly)
    local alternatives = type(entry) == "table" and entry or {entry}
    local needsSpellbook = activeOnly or alternatives.bookOnly
    for _, id in ipairs(alternatives) do
        local name, icon, castName = knownSpell(id, needsSpellbook)
        if name then
            return id, name, icon, castName
        end
    end
end

-- Returns the template for the current character, a readable label and the heal template.
local recoverySource
local function currentTemplate()
    local class = NRF.RotationStore.Class()
    local data = (recoverySource or NRF.RotationPresets)[Project.client][class]
    if not data then return end
    local key, label = NRF.RotationStore.Spec()
    local template = data[key]
    if data.bear and key == 2 then
        local form = call(GetShapeshiftFormID)
        if form == 5 or form == 8 then template = data.bear end
    end
    if not template then
        template = data.start
        label = call(UnitClass, "player")
    end
    -- Classes with healing spells also have a small Mouseover sequence while levelling.
    local heal = template.heal or (data.heal and data[data.heal].heal)
    return template, type(label) == "string" and label or tr("Standard", "Default"), heal, data, key
end

NRF.RotationTemplate = currentTemplate

-- A specialization with a healing template of its own. A sequence borrowed from the healer of the class does not count: on G lies
-- healing for healers and area damage for everyone else (zentrale #80).
function NRF.HealerSpec()
    local template = currentTemplate()
    return template ~= nil and template.heal ~= nil
end

local function buildSteps(template, mouseover, attack)
    local steps = {}
    local function add(entry, once, activeOnly)
        local id, name, icon, castName = firstKnown(entry, activeOnly)
        if name then
            local x = type(entry) == "table" and entry.x or 1
            steps[#steps + 1] = {
                name = name, icon = icon, castName = castName,
                repeats = not once and x > 1 and x or nil,
                oncePerTarget = once or nil, mouseover = mouseover or nil,
                channeled = NRF.RotationCompiler.CHANNELED[id],
            }
            return true
        end
    end
    for _, entry in ipairs(template.once or {}) do add(entry, true) end
    local hasCycle
    for _, entry in ipairs(template.cycle) do
        if add(entry, false) and not hasCycle then
            hasCycle = true
            -- Open with a core action, then give each learned cooldown its own press.
            for _, cooldown in ipairs(template.cd or {}) do add(cooldown, false, true) end
        end
    end
    if #steps > 0 and (attack or hasCycle) then return steps end
end

-- A cooldown or opener alone cannot replace a repeatable starter attack.
local function deriveBlocks(template)
    local core, blocks = {}, {}
    for _, entry in ipairs(template.cycle) do
        if firstKnown(entry) then core[#core + 1] = entry end
    end
    if #core == 0 then return blocks end
    local function with(lead, from)
        local block = {}
        for _, line in ipairs(lead) do block[#block + 1] = line end
        for offset = 0, #core - 1 do
            block[#block + 1] = {spell = core[(from - 1 + offset) % #core + 1]}
        end
        block.lead = #lead
        return block
    end
    local openers, cooldowns = {}, {}
    for _, entry in ipairs(template.once or {}) do openers[#openers + 1] = {spell = entry, once = true} end
    for _, entry in ipairs(template.cd or {}) do cooldowns[#cooldowns + 1] = {spell = entry, activeOnly = true} end
    if #openers > 0 then blocks[#blocks + 1] = with(openers, 1) end
    for index, entry in ipairs(core) do
        local block = with({}, index)
        block.lead, block.x = 1, type(entry) == "table" and entry.x or nil
        blocks[#blocks + 1] = block
        if index == 1 and #cooldowns > 0 then blocks[#blocks + 1] = with(cooldowns, 1) end
    end
    return blocks
end

-- Skip blocks whose leading abilities have not been learned.
local function buildBlocks(blocks, assistant, options)
    options = options or {}
    local helpers = NRF.BlockHelpers or {}
    local resolved, channels, seenChannel = {}, {}, {}
    for _, block in ipairs(blocks) do
        local lines, name, icon, seen, led = {}, nil, nil, {}, false
        for position, item in ipairs(block) do
            if item == "assistant" then
                if assistant then
                    led = led or position <= (block.lead or #block)
                    name, icon = name or assistant.name, icon or assistant.icon
                    lines[#lines + 1] = "/cast [harm] " .. assistant.name
                end
            else
                local wrapped = type(item) == "table" and item.spell ~= nil
                local id, found, foundIcon, castName = firstKnown(wrapped and item.spell or item,
                    wrapped and item.activeOnly or false)
                local cast = castName or found
                if found and not seen[cast] then
                    seen[cast] = true
                    led = led or position <= (block.lead or #block)
                    name, icon = name or found, icon or foundIcon
                    if not seenChannel[cast] and (NRF.RotationCompiler.CHANNELED[id]
                        or (helpers.channeled and helpers.channeled(cast))) then
                        seenChannel[cast] = true
                        channels[#channels + 1] = cast
                    end
                    local ground = helpers.ground and helpers.ground(cast, id)
                    if wrapped and item.once then
                        lines[#lines + 1] = "/castsequence reset=target " .. cast .. ", null"
                    elseif wrapped and item.at then
                        lines[#lines + 1] = "/cast [@" .. item.at .. "] " .. cast
                    elseif ground then
                        lines[#lines + 1] = "/cast [@" .. ground .. "] " .. cast
                    else
                        lines[#lines + 1] = "/cast " .. (options.condition or "") .. cast
                    end
                end
            end
        end
        if led and #lines > 0 then resolved[#resolved + 1] = {lines = lines, name = name, icon = icon, x = block.x or 1} end
    end
    -- Channels the blocks may not cast themselves (the assistant can): one id or a list of them.
    local extra = blocks.channel
    for _, id in ipairs(type(extra) == "table" and extra or {extra}) do
        local _, name = firstKnown(id)
        if name and not seenChannel[name] then
            seenChannel[name] = true
            channels[#channels + 1] = name
        end
    end
    if #resolved == 0 then return end
    local guard
    if #channels > 0 then
        local conditions = {}
        for _, name in ipairs(channels) do conditions[#conditions + 1] = "[channeling:" .. name .. "]" end
        guard = "/stopmacro " .. table.concat(conditions)
    end
    local built = {}
    local function add(lines, name, icon, weight)
        local prefix = options.attack == "melee" and "/startattack [harm,nodead]\n" or ""
        if guard then
            local compact = "/stopmacro [channeling]"
            local bytes = #prefix + 1 + #table.concat(lines, "\n")
            local keepAll = bytes + #guard > 255 and bytes + #compact <= 255
            local needShort = keepAll or #guard + 1 + #prefix + #lines[1] > 255
            prefix = (needShort and compact or guard) .. "\n" .. prefix
        end
        local text = prefix .. table.concat(lines, "\n")
        while #text > 255 and #lines > 1 do
            table.remove(lines)
            text = prefix .. table.concat(lines, "\n")
        end
        if #text <= 255 then
            built[#built + 1] = {name = name, icon = icon, macro = text, repeats = weight > 1 and weight or nil}
        end
    end
    for _, block in ipairs(resolved) do add(block.lines, block.name, block.icon, block.x) end
    if assistant and not blocks.assisted then add({"/cast [harm] " .. assistant.name}, assistant.name, assistant.icon, 1) end
    if #built > 0 then return built end
end

local function signature(want)
    local parts = {want.label}
    for _, s in ipairs(want.steps) do
        parts[#parts + 1] = s.name .. ":" .. (s.repeats or 1) .. (s.oncePerTarget and "o" or "")
            .. (s.mouseover and "m" or "") .. (s.assistant and ":assistant:" .. s.assistant or "")
            .. (s.castName and ":cast:" .. s.castName or "")
            .. (s.channeled and ":channel" or "")
            .. (s.macro and ":block:" .. s.macro or "")
    end
    if want.attack then parts[#parts + 1] = want.attack end
    if want.priority then parts[#parts + 1] = "melee:" .. table.concat(want.priority, ",") end
    return table.concat(parts, "|")
end

local function scanSpellbook()
    known = {}
    local spells, byID = NRF.GetRotationSpells(true)
    knownByID = byID or {}
    local assistant
    for _, spell in ipairs(spells) do
        if spell.assistant then
            assistant = spell
        else
            known[spell.name] = spell.icon or true
        end
    end
    return Project.client == "Retail" and assistant or nil
end

-- These attempts share the current press. Raptor Strike remains a step only before the first shot.
local function extraAttempts(steps, ids)
    local priority = {}
    for _, id in ipairs(ids) do
        local name = knownSpell(id, true)
        if name then
            local slot, other
            for i, step in ipairs(steps) do
                if step.name == name then slot = i
                elseif not step.oncePerTarget then other = true end
            end
            -- At level one Raptor Strike itself may be the only cycle step.
            if not slot or other then
                if slot then table.remove(steps, slot) end
                priority[#priority + 1] = id
            end
        end
    end
    return #priority > 0 and priority or nil
end

local function resolveDamageAssistant(collected, report)
    local bars, assisted = NRF.Bars, C_AssistedCombat
    if not assisted or type(assisted.IsAvailable) ~= "function" or type(assisted.GetActionSpell) ~= "function" then
        report.status = "no-api"
        return
    end
    -- The second IsAvailable return is a failure reason we do not need. Keep
    -- only the first result before Bars.Call checks the public-value boundary.
    local available = call(function() return (assisted.IsAvailable()) end)
    if available ~= true then
        report.status = available == false and "unavailable" or "availability-unverified"
        return
    end
    report.available = true
    local id = call(assisted.GetActionSpell)
    if not bars.Number(id) or id <= 0 then
        report.status = "no-action"
        return
    end
    report.spellID = id
    local name = spellName(id)
    if not bars.Text(name) then name = call(C_Spell and C_Spell.GetSpellName, id) end
    if not bars.Text(name) and collected and collected.assistant == id then name = collected.name end
    if not bars.Text(name) or name:find("[%c;]") then
        report.status = "no-name"
        return
    end
    report.spellName, report.status = name, "no-damage-steps"
    local info = call(C_Spell and C_Spell.GetSpellInfo, id)
    local icon = bars.Table(info) and info.iconID
    if not bars.Number(icon) and collected and collected.assistant == id then icon = collected.icon end
    local macro = "/cast [harm,nodead,nochanneling] " .. name
    if #macro > 255 then
        report.status = "assistant-too-long"
        return
    end
    return {name = name, icon = bars.Number(icon) and icon or 134400, macro = macro}
end

-- Builds the damage and optional mouseover heal sequence for the current specialization.
local function wanted(diagnostics)
    local assistant = scanSpellbook()
    local assistantStep, report
    if strictBook then
        report = diagnostics or {assistantSteps=0}
        assistantStep = resolveDamageAssistant(assistant, report)
        assistant = nil
    end
    local template, label, heal, data = currentTemplate()
    if not template then return {} end
    local result = {}
    local attack = template.attack or data.attack
    -- Retail builds every sequence from macro blocks; Forever keeps single-spell steps for now.
    local derive = Project.client == "Retail" and NRF.BlockHelpers ~= nil
    local own = template.blocks or derive and deriveBlocks(template)
    local blocks = own and buildBlocks(own, assistant, {attack = own.attack or attack,
        condition = template.mouseover and "[@mouseover,harm,nodead][] " or nil})
    local steps = blocks or buildSteps(template, template.mouseover, attack)
    if not steps and template ~= data.start then
        template = data.start
        attack = data.start.attack or data.attack
        blocks = derive and buildBlocks(deriveBlocks(data.start), assistant, {attack = attack})
        steps = blocks or buildSteps(data.start, template.mouseover, attack)
    end
    if not steps and assistant then steps = {} end
    if steps then
        if assistant and not blocks then
            steps[#steps + 1] = {name = assistant.name, icon = assistant.icon, assistant = assistant.assistant,
                mouseover = template.mouseover}
        end
        result.damage = {label = label, steps = steps, resetMode = "combat", attack = attack}
        local attempts = template.priority or data.melee
        if attempts then result.damage.priority = extraAttempts(steps, attempts) end
        if assistantStep and #steps > 0 then
            steps[#steps + 1] = assistantStep
            report.assistantSteps, report.status = 1, "ready"
        end
    end
    if heal then
        -- Healing: friendly mouseover, then friendly target, then the player.
        steps = derive and buildBlocks(deriveBlocks(heal), nil,
            {condition = "[@mouseover,help,nodead][help,nodead][@player] "}) or buildSteps(heal, true)
        if steps then
            -- Move to the next heal on the next press even if the current one is on cooldown.
            result.heal = {label = label .. tr(" – Heilung", " – Healing"), steps = steps, resetMode = "combat"}
        end
    end
    return result
end

-- Only the manual character preview consumes this comparison copy.
-- Preserve the preset report's lookup tables even if an API fails.
function NRF.CleanupTemplates()
    local previous, previousIDs = known, knownByID
    local ok, result = pcall(wanted)
    known, knownByID = previous, previousIDs
    if ok then return result end
end

-- Level at which the spell is learned, if that is still ahead. Talents report no level.
local function laterLevel(ids)
    local level = call(UnitLevel, "player")
    if type(level) ~= "number" then return end
    local lowest
    for _, id in ipairs(ids) do
        local required = spellName(id) and (call(C_Spell and C_Spell.GetSpellLevelLearned, id)
            or call(GetSpellLevelLearned, id))
        if type(required) == "number" and required > 0 then
            if required <= level then return end
            lowest = math.min(lowest or required, required)
        end
    end
    return lowest
end

-- the vorlage command check: lists the template spells this character cannot use yet.
local function report()
    scanSpellbook()
    local template, label, heal = currentTemplate()
    if not template then return print(Brand.name .. ": " .. tr("Keine Vorlage für diese Klasse.", "No template for this class.")) end
    -- A healing sequence borrowed from the healer specialization only uses what is already known,
    -- so its spells are not missing for the current one.
    local own = {template}
    if template.heal then own[2] = heal end
    local missing, later, invalid, seen = {}, {}, {}, {}
    for _, t in ipairs(own) do
        for _, group in ipairs({"once", "cycle", "cd", "priority"}) do
            for _, entry in ipairs(t[group] or {}) do
                local ids = type(entry) == "table" and entry or {entry}
                local key = table.concat(ids, "/")
                if not seen[key] and not firstKnown(entry, group == "cd") then
                    local name
                    for _, id in ipairs(ids) do name = name or spellName(id) end
                    local level = name and laterLevel(ids)
                    local list = not name and invalid or level and later or missing
                    list[#list + 1] = (name or "?") .. "(" .. key .. ")"
                        .. (level and tr(" ab Stufe ", " at level ") .. level or "")
                end
                seen[key] = true
            end
        end
    end
    local parts = {}
    local function part(list, german, english)
        if #list > 0 then parts[#parts + 1] = tr(german, english) .. table.concat(list, ", ") end
    end
    part(invalid, "unbekannte Zauber-ID: ", "unknown spell ID: ")
    part(missing, "nicht gelernt (Talent oder Lehrer): ", "not learned (talent or trainer): ")
    part(later, "kommt später: ", "coming later: ")
    if #missing == 0 and #invalid == 0 then
        table.insert(parts, 1, #later == 0 and tr("alle Zauber bekannt.", "all spells known.")
            or tr("alle bisher erlernbaren Zauber bekannt.", "all spells learnable so far are known."))
    end
    print((Brand.name .. " %s: %s"):format(label, table.concat(parts, " · ")))
end

local api
-- The assistant asks for exactly the same preset in strict active-book mode.
-- No fallback to a same-name spell, a future row or a known-only talent.
local function optionalGuardianCaster(result)
    if NRF.RotationStore.Class()~="DRUID" or NRF.RotationStore.Spec()~=104 then return end
    -- Do not use the Guardian assisted spell out of form: it can route back to Bear.
    -- The unmodified Guardian damage sequence still owns the single terminal Assistant step.
    local steps=buildSteps({once={8921},cycle={{190984,5176}}})
    if steps then
        result.caster={label=tr("Wächter · Zauber","Guardian · Caster"),steps=steps,
            resetMode="target",retailCaster=true}
    end
end

-- G: area damage. Only builds with a reviewed template get one, and only once the ability that makes it an area
-- sequence (`needs`) is in the active spellbook. The order follows the 12.1.7 guides, the IDs the DB2 data. Everything
-- else is listed in docs/agent-aoe-audit.md.
local areaPresets = {
    WARRIOR = {
        -- Fury: Whirlwind first, so that Rampage and the strikes hit everything around.
        [72] = {needs = 190411, attack = "melee", cd = {1719, 385059}, cycle = {190411, 184367, 23881, 85288}},
    },
    PALADIN = {
        -- Retribution: the F sequence with Divine Storm as the only spender.
        [70] = {needs = 53385, attack = "melee",
            cycle = {184575, {31884, 231895, bookOnly = true}, 343527, 53385, 255937, 20271, 53385, 375576,
                {407480, 184575, 1279187, 35395}}},
    },
    HUNTER = {
        -- Marksmanship: Multi-Shot opens Trick Shots for Rapid Fire and Aimed Shot.
        [254] = {needs = 257620, cd = {288613}, cycle = {257620, 257044, 19434, 56641}},
    },
    ROGUE = {
        [259] = {needs = 51723, cd = {360194, 385627}, once = {703}, cycle = {{51723, x = 3}, {32645, 196819}}},
        -- Outlaw has no area builder: Blade Flurry carries the normal sequence.
        [260] = {needs = 13877, cd = {13877, 13750, 51690}, cycle = {{193315, 1752, x = 2}, 185763, {2098, 196819}}},
    },
    SHAMAN = {
        [262] = {needs = 188443, cd = {{191634, 383009}}, cycle = {{188443, x = 3}, 117014}},
        [263] = {needs = 188443, cd = {{384352, 466772, 114051}}, cycle = {187874, 17364, 60103, 188443}},
    },
    MAGE = {
        -- Frost: Blizzard at the mouse cursor (at the target with the talent for it), the F steps between two of them.
        [64] = {needs = {190356, 1248829}, blocks = {channel = 205021,
            {{190356, 1248829}, {116, 431044}},
            {84714, {190356, 1248829}, {116, 431044}},
            {44614, {116, 431044}},
            {x = 2, 30455},
            {x = 2, 199786, {116, 431044}}}},
    },
    MONK = {
        [268] = {needs = 322729, cycle = {121253, 115181, {205523, 100784}, {322729, x = 2}}},
        [269] = {needs = 101546, cd = {{1249625, 123904}}, cycle = {113656, 392983, 100780, 101546, 107428, 101546}},
    },
    DRUID = {
        -- Feral: Swipe builds, Primal Wrath spends (Ferocious Bite until it is learned). Both stay in cat form and
        -- never change it. Thrash is left out: the guides for 12.1 disagree whether Feral still has it.
        [103] = {needs = 213764, attack = "melee", cd = {1243807},
            cycle = {{213764, x = 3}, {285381, 22568, bookOnly = true}}},
    },
}
NRF.RotationAreaPresets = areaPresets
local function optionalArea(result)
    local data = areaPresets[NRF.RotationStore.Class()]
    local key, label = NRF.RotationStore.Spec()
    local template = data and data[key]
    if not template or not firstKnown(template.needs, true) then return end
    local steps = NRF.BlockHelpers and buildBlocks(template.blocks or deriveBlocks(template), nil, {attack = template.attack})
    if steps then
        result.area = {label = (type(label) == "string" and label or tr("Standard", "Default")) .. tr(" – Fläche", " – Area"),
            steps = steps, resetMode = "combat", attack = template.attack}
    end
end

function NRF.RotationDrafts(diagnostics)
    if not api or strictBook or not NRF.CharacterRotation
        or NRF.RotationStore.TalentChangePending() then return end
    local old,oldIDs=known,knownByID
    strictBook = NRF.Bars.Spellbook(NRF.CharacterRotation.Eligible)
    local ok,result=pcall(function()
        local drafts=wanted(diagnostics)
        optionalGuardianCaster(drafts)
        optionalArea(drafts)
        return drafts
    end)
    strictBook,known,knownByID = nil,old,oldIDs
    if ok then
        for _, want in pairs(result) do want.presetSig = signature(want) end
        return result
    end
end
-- Read-only feedback for the actual strict spellbook draft requested here.
-- This does not inspect or change a saved rotation, macro or key binding.
function NRF.RetailAssistantReport()
    local report = {status="draft-unavailable", assistantSteps=0}
    if InCombatLockdown() then return report end
    if not NRF.RotationDrafts(report) then
        report.status, report.assistantSteps = "draft-unavailable", 0
    end
    return report
end

function NRF.PrintRetailAssistantReport()
    local report = NRF.RetailAssistantReport()
    local status = report.status
    local detail
    if status == "ready" then
        detail = tr("Entwurf mit eigenem Schritt am Ende", "draft with a separate final step")
    elseif status == "assistant-too-long" then
        detail = tr("Assistenten-Makro zu lang", "Assistant macro is too long")
    elseif status == "no-damage-steps" then
        detail = tr("keine passende gelernte Schadensfolge", "no matching learned damage sequence")
    elseif status == "no-name" then
        detail = tr("Zaubername nicht ermittelbar", "spell name could not be resolved")
    elseif status == "no-action" then
        detail = tr("kein Zauber für den Assistenten gefunden", "no Assistant action spell found")
    elseif status == "unavailable" or status == "no-api" then
        detail = tr("Assistent nicht verfügbar", "Assistant unavailable")
    elseif status == "availability-unverified" then
        detail = tr("Verfügbarkeit nicht sicher ermittelbar", "Assistant availability could not be verified")
    else
        detail = tr("keine Entwurfsprüfung möglich", "draft check unavailable")
    end
    local spell = report.spellID and (" (" .. (report.spellName or "?") .. ", #" .. report.spellID .. ")") or ""
    print((tr("Retail-Assistent: %s%s.", "Retail Assistant: %s%s.")):format(detail, spell))
    return report
end

function NRF.SetupRotationWants()
    if NRF.CharacterRotation.Pilot() then return NRF.RotationDrafts() end
end
-- This build keeps the complete template data for the assistant and
-- read-only checks. No login/skill/level event can install a macro.
-- Release 1.5.0 recovery: append only, using the active spellbook and current compiler.
local releasePresets = {
Retail = {
    WARRIOR = {
        start = {cycle = {1464, 23922}},
        [71] = {cd = {107574, {262161, 167105}}, cycle = {12294, 7384, 1464}},
        [72] = {cd = {1719}, cycle = {23881, 85288, 184367}},
        [73] = {cycle = {23922, 6343, 6572}, cd = {2565}},
    },
    PALADIN = {
        heal = 65,
        start = {cycle = {{1279187, 35395}, 20271}},
        [65] = {cd = {375576}, cycle = {20473, {275773, 20271}, {1279187, 35395}},
            heal = {cd = {{31884, 231895}}, cycle = {20473, {156322, 85673}, 19750}}},
        [66] = {
            -- The hammer is the repeatable Holy Power generator. Fall back to the starter strike.
            cycle = {{275779, 20271}, {204019, 53595, 1279187, 35395, x = 2}, 31935, 375576, 26573},
            cd = {53600},
        },
        [70] = {
            attack = "melee",
            -- Each cooldown and the assistant get their own press. Wings may be passive.
            cycle = {184575, {31884, 231895, bookOnly = true}, 343527, 20271, 255937,
                {383328, 85256}, 375576, {407480, 184575, 1279187, 35395}, {383328, 85256}},
        },
    },
    HUNTER = {
        start = {cycle = {56641, 185358}},
        [253] = {cycle = {34026, 217200, 34026, {193455, 185358}}, cd = {19574}},
        [254] = {cd = {288613}, cycle = {19434, {466930, 185358}, 257044}},
        [255] = {cd = {1250646}, cycle = {259489, 259495, {1261193, bookOnly = true}, {259387, 186270}}},
    },
    ROGUE = {
        start = {cycle = {{1752, x = 2}, 196819}},
        [259] = {cd = {360194}, once = {703}, cycle = {{1329, x = 2}, 32645, 1943}},
        [260] = {cd = {13750, 51690}, cycle = {{193315, 1752, x = 2}, 185763, 2098}},
        [261] = {cd = {185313, 280719}, cycle = {{200758, 53, x = 2}, 196819, 185438}},
    },
    PRIEST = {
        heal = 256,
        start = {cycle = {585, 589}},
        [256] = {cd = {10060}, cycle = {47540, {450405, 585}}, heal = {cd = {10060}, cycle = {17, 47540, 2061}}},
        [257] = {cd = {88625}, mouseover = true, cycle = {14914, {585, x = 2}},
            heal = {cd = {64843}, cycle = {2050, 33076, 2061}}},
        -- Shadow: a macro sees no procs or debuffs, so the assistant is the main path and also the fallback
        -- of every block. Fixed blocks only pull the cooldowns and spenders forward (method.gg 12.1.7).
        [258] = {cd = {228260, 263165}, once = {34914, 589}, cycle = {335467, 8092, 1227280, {15407, 585}},
            blocks = {channel = {15407, 263165}, assisted = true,
                {{spell = 34914, once = true}, {spell = 589, once = true}, "assistant", 8092},
                {"assistant", 8092, {15407, 585}},
                {228260, 120644, "assistant", 8092},
                {335467, "assistant", 8092},
                {"assistant", 8092, {15407, 585}},
                {1242173, 263165, "assistant", 1227280},
                {"assistant", 8092, {15407, 585}},
                {1227280, 8092, "assistant", {15407, 585}},
            }},
    },
    DEATHKNIGHT = {
        start = {cycle = {316239, 49998, 47541}},
        -- Blood: Heart Strike is the main filler, Marrowrend keeps Bone Shield, Blood Boil adds area threat,
        -- Death Strike only as the last line of a block. The assistant gets one block at the end.
        [250] = {attack = "melee", cd = {49028}, cycle = {195182, 206930, 49998, 50842},
            blocks = {
                {206930, 195182},
                {50842, 206930},
                {195182, 206930},
                {206930, 50842, 49998},
            }},
        [251] = {cd = {51271, 279302}, cycle = {49020, 49143, 49184}},
        [252] = {cd = {42650}, once = {77575}, cycle = {55090, 47541, 85948}},
    },
    SHAMAN = {
        heal = 264,
        start = {cycle = {{188196, 403}, 188389}},
        [262] = {cd = {{191634, 383009}}, once = {188389}, cycle = {51505, {117014, 8042}, {188196, 403}}},
        [263] = {cd = {{384352, 466772, 114051}}, cycle = {17364, 60103, {187874, 188196}}},
        [264] = {cd = {444995}, once = {188389}, cycle = {51505, {188196, 403}},
            heal = {cd = {108280}, cycle = {61295, {77472, 8004}, 1064}}},
    },
    MAGE = {
        start = {cycle = {{116, 133, 30451}, 319836}},
        [62] = {cd = {365350, 321507}, cycle = {30451, 5143, 44425}},
        -- Fire: Pyroblast depends on procs a macro cannot see (hard cast otherwise), so the assistant picks it.
        [63] = {cd = {190319}, cycle = {{431044, 133}, 108853, 11366},
            blocks = {assisted = true,
                {"assistant", {431044, 133}},
                {190319, "assistant", {431044, 133}},
                {"assistant", {431044, 133}},
                {108853, "assistant", {431044, 133}},
            }},
        -- Frost, built from macro blocks: every press runs one block and tries its lines top to bottom, so a
        -- spell on cooldown falls through to the next line. x = weight (presses during a cast are lost). An
        -- instant needs its own block, a cast-time line above it would always win. cycle only lists the spells.
        -- Frostbolt comes first in the blocks: casting the base spell fires its replacement Frostfire Bolt.
        [64] = {cycle = {{431044, 116}, 44614, 30455, 199786, 84714, 205021},
            blocks = {channel = 205021,
                {x = 3, 199786, {116, 431044}},
                {44614, {116, 431044}},
                {x = 2, 30455},
                {x = 2, 205021, {116, 431044}},
                {84714, {116, 431044}}}},
    },
    WARLOCK = {
        start = {cycle = {686, 172}},
        [265] = {cd = {205180}, once = {980, {445465, 172}}, cycle = {{1259790, 30108}, {198590, 686}, 48181}},
        -- Demonology: Demonbolt is only worth it as a proc (instant), so no block casts it; the assistant does.
        [266] = {cd = {265187}, cycle = {686, 105174, 264178},
            blocks = {assisted = true,
                {"assistant", 686},
                {104316, "assistant", 686},
                {"assistant", 686},
                {105174, "assistant", 686},
                {265187, "assistant", 686},
            }},
        [267] = {cd = {1122}, once = {{445465, 348}}, cycle = {17962, 29722, 116858}},
    },
    MONK = {
        heal = 270,
        start = {cycle = {100780, 100784}},
        [268] = {cd = {132578}, cycle = {121253, 100784, 115181, 100780}},
        [269] = {cd = {{1249625, 123904}, 443028}, cycle = {100780, {1250566, 107428}, 113656, 100784}},
        [270] = {cycle = {100780, 100784, 107428}, heal = {cd = {116680, 443028}, cycle = {115151, 116670, 124682}}},
    },
    DRUID = {
        heal = 105,
        start = {once = {8921}, cycle = {{190984, 5176}}},
        [102] = {cd = {{102560, 194223}, {274281, 202770}}, once = {8921, 93402},
            cycle = {{190984, 5176}, 194153, 78674}},
        [103] = {cd = {5217, {102543, 106951}}, once = {1822}, cycle = {{5221, x = 2}, 1079, 22568}},
        [104] = {cycle = {33917, 77758, 6807}, cd = {192081}},
        [105] = {once = {8921}, cycle = {{190984, 5176}},
            heal = {cd = {391528}, cycle = {33763, 774, 18562, 8936, {48438, bookOnly = true}}}},
    },
    DEMONHUNTER = {
        start = {cycle = {162243, 162794}},
        [577] = {cd = {191427, 370965}, cycle = {188499, {232893, 162243}, {258860, bookOnly = true}, 162794}},
        -- Vengeance: threat first in the opening block (aura, sigil at the feet, Spirit Bomb or Soul Cleave),
        -- then blocks that lead with the builder, so Fracture comes up most. All instants except the
        -- channel. Demon Spikes and Torment stay manual.
        [581] = {attack = "melee", cd = {212084}, cycle = {{263642, 203782}, 228477, 258920, 204596},
            blocks = {assisted = true, channel = 212084,
                {258920, {spell = 204596, at = "player"}, {247454, 228477}, {263642, 203782}},
                {{263642, 203782}, 228477},
                {212084, {263642, 203782}},
                {258920, {263642, 203782}, 232893},
                {{263642, 203782}, 204157, 228477},
            }},
        [1480] = {cd = {471306}, cycle = {473662, 1226019, 473728, 1221167},
            blocks = {assisted = true, channel = 473728,
                {{471306, 1221167}, 473662},
                {1226019, 473662},
                {473728, 473662},
                {1245412, 1241937, 473662},
                {473728, 1226019, 473662},
                {473662},
            }},
    },
    EVOKER = {
        heal = 1468,
        start = {cycle = {361469, 356995}},
        -- Empower spells (Fire Breath, Eternity Surge) get their own block; a key press only taps them, so they
        -- come out at the lowest rank unless the key is held.
        [1467] = {cd = {375087}, cycle = {{382266, 357208}, {382411, 359073}, 356995, 361469, 362969}},
        [1468] = {cycle = {361469, 356995}, heal = {cd = {363534}, cycle = {{382614, 355936}, 367226, 366155, 364343, 361469}}},
        [1473] = {cycle = {{408092, 396286}, 395160, 361469, 409311}, cd = {395152, 404977}},
    },
},
Forever = {
    WARRIOR = {
        start = {cycle = {78, 772, 402927, 5308}},
        {cd = {1310222, 2687}, once = {772}, cycle = {21551, 7384, 78, 402927, 5308}},
        {cd = {12292, 2687}, cycle = {23892, 1680, 78, 402927, 5308}},
        {cycle = {23922, 6572, 7405}, cd = {2565, 2687}},
    },
    PALADIN = {
        attack = "melee",
        heal = 1,
        start = {once = {{21084, 20287}}, cycle = {20271, 679, 879, 24275}},
        {once = {{21084, 20287}}, cycle = {20271, 679, 879, 24275},
            heal = {cd = {20216}, cycle = {20473, 19750, 635}}},
        {once = {{1311649, 21084, 20287}}, cycle = {679, 26573, 879, 24275}, cd = {20925}},
        {once = {{20375, 21084, 20287}}, cycle = {20271, 679, 24275, 879}},
    },
    HUNTER = {
        attack = "ranged",
        -- Extra attempts on the same press, in order. Wing Clip stays manual.
        melee = {2973, 1495, 19306, 1317257},
        start = {once = {1130, 1978}, cycle = {{3044, 2973}, 2643}},
        {once = {1130, 1978}, cycle = {1293241, 19434, 3044, 2643}, cd = {19574}},
        {cd = {3045}, once = {1130, 1978}, cycle = {1310687, 19434, 3044, 2643}},
        {cd = {3045}, once = {1130, 1978}, cycle = {3044, 2973, 2643}},
    },
    ROGUE = {
        start = {cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        {cd = {14177}, cycle = {{399956, 1752, x = 2}, 5171, {399956, 1752, x = 2}, 2098}},
        {cd = {13750}, cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        {cycle = {{1752, x = 2}, 5171, {1752, x = 2}, {1316709, bookOnly = true}, 2098}},
    },
    PRIEST = {
        -- Keep the shared starter/Shadow fallback separate from Discipline.
        heal = "basic",
        basic = {heal = {cd = {10060}, cycle = {17, {2061, 2052}, 139}}},
        start = {once = {589}, cycle = {585, 8092, 14914}},
        -- Penance has one name for all ranks. Rank 1 can resolve by name even on the damage path.
        {once = {589}, cycle = {{1240720, channeled = true}, 585, 8092, 14914},
            heal = {cd = {10060}, cycle = {17,
                {402174, 1240720, 1240721, 1316995, bookOnly = true, channeled = true, helpful = true},
                {2061, 2052}, 139}}},
        {cycle = {14914, 585, 8092}, heal = {cd = {401859}, cycle = {139, 1240826, {2060, 2054, 2052}, 2061}}},
        {once = {589, 2944}, cycle = {8092, {15407, 17311, 585}}},
    },
    SHAMAN = {
        heal = 3,
        start = {once = {8050}, cycle = {403, 8042}},
        {cd = {16166}, once = {8050}, cycle = {1238299, 421, 403, 8042}},
        {once = {8050}, cycle = {17364, 8042, 403}},
        {once = {8050}, cycle = {403, 8042}, heal = {cd = {16188}, cycle = {1239242, {8004, 331}, 1064}}},
    },
    MAGE = {
        start = {cycle = {133, 2136}},
        {cd = {12042}, cycle = {{1239696, 133}, 5143, 2136}},
        {cd = {11129}, cycle = {133, 2136, 11366}},
        {cycle = {116, 400640, 2136}},
    },
    WARLOCK = {
        start = {once = {348, 172, 980}, cycle = {686}},
        {cd = {18288}, once = {172, 980}, cycle = {686, 18879}},
        {once = {172, 980}, cycle = {686}},
        {once = {348, 172, 980}, cycle = {1293818, {1293812, 686}}},
    },
    DRUID = {
        heal = 3,
        start = {once = {8921}, cycle = {5176}},
        {once = {8921, 5570}, cycle = {5176, {2912, x = 2}}},
        {cd = {5217}, once = {1822}, cycle = {{1082, 3029, x = 3}, 1079, 22568}},
        {once = {8921}, cycle = {5176}, heal = {cd = {17116, 408120}, cycle = {774, {8936, 5185}, 18562}}},
    },
},
}

local recovering, recoveryQueued
local function releaseWants()
    recoverySource = releasePresets
    local ok, wants = pcall(NRF.RotationDrafts)
    recoverySource = nil
    if ok then return wants end
end

local Bars=NRF.Bars
local followFields={"label","steps","resetMode","priority","attack","noAutoShot"}
local adoption,failedFollow=nil,setmetatable({},{__mode="k"})
local function followSignature(record)
    return tostring(record.resetMode).."|"..tostring(record.noAutoShot).."|"..tostring(record.fallback)
        .."|"..tostring(record.combatPriority).."|"..signature(record)
end
local function roleOf(record)
    return record.preset or record.templateKind
end
local function eligibleKey(record,role,base,data)
    if not Bars.Table(record) or not Bars.Text(record.key) or record.presetCustom or not api.sameSpec()
        or not Bars.Table(base) or not Bars.Table(data) or not Bars.Table(data.specs) then return end
    local seen,shared=0,false
    for _,list in pairs(data.specs) do
        if not Bars.Table(list) then return end
        for _,raw in pairs(list) do
            if not Bars.Table(raw) or not Bars.Text(raw.key) then return end
            if raw.key:lower()==record.key:lower() then
                if raw.key~=record.key then return end
                if list==base then
                    seen=seen+1
                elseif not raw.presetCustom and raw.preset==role and raw.body==record.body then
                    shared=true
                else
                    return
                end
            end
        end
    end
    if seen==1 then return true,shared end
end
local function context()
    if not api or not api.createRelease or not NRF.char or NRF.char.rotationPresetsOff
        or InCombatLockdown() or not api.ready() or not api.sameSpec()
        or NRF.RotationStore.TalentChangePending() then return end
    local owner,level=call(UnitGUID,"player"),call(UnitLevel,"player")
    if not Bars.Text(owner) or not Bars.Number(level) or level<1 then return end
    local entries,data=api.records()
    local base=api.baseRecords()
    if not Bars.Table(entries) or not Bars.Table(data) or not Bars.Table(data.specs) or not Bars.Table(base) then return end
    return entries,base,data,owner,level
end
local function wantedRecord(old,want,kind,owner,level)
    local record=NRF.RotationStore.Clone(old)
    for _,key in ipairs(followFields) do record[key]=NRF.RotationStore.Clone(want[key]) end
    record.templateKind=kind
    record.followOwner,record.followLevel=owner,level
    record.followSignature=followSignature(record)
    if record.preset then record.presetSig=signature(record) end
    return record
end
local function advanceManaged(record,want,owner,level,base,data)
    local kind=roleOf(record)
    if not want or not Bars.Table(want.steps) or #want.steps==0 or record.presetCustom
        or record.followOwner~=owner or not Bars.Number(record.followLevel) or level<record.followLevel
        or not Bars.Text(record.followSignature) then return end
    local ok,previous=pcall(followSignature,record)
    if not ok or previous~=record.followSignature then return end
    local desired=followSignature(want)
    if previous==desired then return end
    local allowed,shared=eligibleKey(record,kind,base,data)
    if not allowed then return end
    local blocked=failedFollow[record]
    if blocked==desired then return end
    local accepted,reason=api.refreshRelease(record,wantedRecord(record,want,kind,owner,level),kind,shared)
    if reason=="write" or reason=="runner" or reason=="rollback" then failedFollow[record]=desired end
    return accepted,reason
end
-- A default the keypad saved for F or G follows new spells like the forms do. Only while it is exactly that default, or a
-- default of an older version or a lower level that still carries its own signature. Such a leftover kept a level 80 Feral
-- on the starter sequence of a druid without a specialization (zentrale #77). An edited sequence loses the signature.
function NRF.TrackRotation(record, want)
    local role=Bars.Table(record) and roleOf(record)
    if role~="damage" and role~="area" and role~="heal" or record.presetCustom or record.followOwner~=nil
        or not want or not Bars.Table(want.steps) or #want.steps==0 then return end
    local _,base,data,owner,level=context()
    if followSignature(record)~=followSignature(want) then
        if not base or not Bars.Text(record.presetSig) or record.presetSig~=signature(record) then return end
        local allowed,shared=eligibleKey(record,role,base,data)
        return allowed and api.refreshRelease(record,wantedRecord(record,want,role,owner,level),role,shared)
    end
    if base and api.followMacro(record,role,false) then
        return api.putFollow(record,wantedRecord(record,want,role,owner,level))
    end
end

-- The current default that replaces such a leftover with the next click. The free places are planned with it.
function NRF.PendingDefault(record)
    local role=Bars.Table(record) and roleOf(record)
    if role~="damage" and role~="area" and role~="heal" or record.presetCustom or record.followOwner~=nil
        or not Bars.Text(record.presetSig) or record.presetSig~=signature(record) then return end
    local wants=NRF.RotationDrafts()
    local want=wants and wants[role]
    if want and Bars.Table(want.steps) and #want.steps>0 and followSignature(record)~=followSignature(want) then return want end
end

-- An untouched default of its own without a single learned spell left: the talent or the specialization is gone and there is no
-- new draft either (zentrale #80). Such a sequence leaves F or G and stays stored, a new draft brings it back. Never while the
-- spellbook is empty, never an edited sequence or a macro of the player. placing: it does not go back on a key either, and there an
-- empty spellbook is no reason to do so.
function NRF.IdleRotation(record, placing)
    local role=Bars.Table(record) and roleOf(record)
    if role~="damage" and role~="area" and role~="heal" or record.presetCustom then return false end
    local _,_,_,owner=context()
    if not owner then return false end
    local ok,now=pcall(followSignature,record)
    if not ok or record.followOwner~=owner or record.followSignature~=now then return false end
    local T=Bars.Tartarus
    if not placing and (not T or not T.GridAlive or not T.GridAlive(NRF.RotationStore.Spec(),(Bars.Spellbook()))) then return false end
    local function empty(wants)
        local want=Bars.Table(wants) and wants[role]
        return Bars.Table(wants) and not (Bars.Table(want) and Bars.Table(want.steps) and #want.steps>0)
    end
    return empty(NRF.RotationDrafts()) and empty(releaseWants())
end

-- The saved sequences belong to the account. An untouched default another character left there, of which this one has not learned a single
-- spell and has no default of its own yet, would only be a dead key (play test 89/90). It stays stored and comes with the first spell.
function NRF.UnlearnedDefault(record)
    local role=Bars.Table(record) and roleOf(record)
    if role~="damage" and role~="area" and role~="heal" or record.presetCustom or record.followOwner~=nil
        or not Bars.Text(record.presetSig) or record.presetSig~=signature(record) or not Bars.Table(record.steps) then return false end
    local wants=NRF.RotationDrafts()
    local want=Bars.Table(wants) and wants[role]
    if not Bars.Table(wants) or Bars.Table(want) and Bars.Table(want.steps) and #want.steps>0 then return false end
    local list=NRF.GetRotationSpells(true)
    if not Bars.Table(list) or #list==0 then return false end
    local names={}
    for _,spell in ipairs(list) do names[spell.name]=true end
    for _,step in ipairs(record.steps) do if step.assistant or names[step.name] then return false end end
    return true
end

local function recoverRelease()
    if recovering then return 0 end
    local entries,base,data,owner,level=context()
    if not entries then return 0 end
    local wants=releaseWants()
    if not Bars.Table(wants) then return 0 end
    local used,existing={},{}
    for _,list in pairs(data.specs) do
        if not Bars.Table(list) then return 0 end
        for _,record in pairs(list) do
            if not Bars.Table(record) or not Bars.Text(record.key) then return 0 end
            used[record.key:lower()]=true
            if list==base then existing[roleOf(record) or "damage"]=true end
        end
    end
    for _,record in ipairs(entries) do
        if not Bars.Table(record) or not Bars.Text(record.key) then return 0 end
        existing[roleOf(record) or "damage"]=true
    end
    if NRF.char.presetKeys~=nil and not Bars.Table(NRF.char.presetKeys) then return 0 end
    for _,key in pairs(NRF.char.presetKeys or {}) do
        if not Bars.Text(key) then return 0 end
        used[key:lower()]=true
    end
    local n, serial=0,api.serial()
    if not Bars.Number(serial) or serial<0 or serial%1~=0 then return 0 end
    recovering=true
    local ok,problem=pcall(function()
        for _,record in ipairs(entries) do
            if Bars.Keypad and Bars.Keypad.Active() then NRF.TrackRotation(record,wants[roleOf(record)]) end
            local _,reason=advanceManaged(record,wants[roleOf(record)],owner,level,base,data)
            if reason=="rollback" then
                print(tr("NoRushFlow: Rotationsmakro prüfen; automatische Wiederherstellung nicht verifiziert.",
                    "NoRushFlow: Check the rotation macro; automatic rollback could not be verified."))
                return
            end
        end
        for _,kind in ipairs({"damage","heal"}) do
            local want=wants[kind]
            -- After an explicit deletion of all macros nothing is created until the player asks for it.
            if not existing[kind] and not NRF.char.macrosCleared and Bars.Table(want) and Bars.Table(want.steps) and #want.steps>0 then
                for _=1,512 do
                    serial=serial+1
                    local key=Brand.keyPrefix..serial
                    if #key>16 then break end
                    local _,scope=NRF.Bars.MacroLookup(key,true)
                    if not scope or scope=="api" then break end
                    if scope=="missing" and not used[key:lower()] and not api.runnerExists(key) then
                        local record={key=key,label=want.label,steps=want.steps,resetMode=want.resetMode,
                            templateKind=kind,priority=want.priority,attack=want.attack,noAutoShot=want.noAutoShot,
                            presetSig=want.presetSig}
                        if api.createRelease(record,kind) then
                            api.append(record)
                            used[key:lower()]=true
                            api.setSerial(serial)
                            api.putFollow(record,wantedRecord(record,want,kind,owner,level))
                            n=n+1
                        end
                        break
                    end
                end
            end
        end
    end)
    recovering=nil
    return n,ok,problem
end
local function showAdoption(kind)
    adoption=nil
    local entries,base,data,owner,level=context()
    local wants=entries and releaseWants()
    local want=wants and wants[kind]
    local choice,shared
    if want then
        for _,record in ipairs(entries) do
            if roleOf(record)==kind then
                if choice or record.presetCustom or record.followOwner then
                    choice=nil
                    break
                end
                local ok,cross=eligibleKey(record,kind,base,data)
                if not ok or not api.followMacro(record,kind,cross) then
                    choice=nil
                    break
                end
                choice,shared=record,cross
            end
        end
    end
    if not choice then
        return print(tr("NoRushFlow: Keine eindeutig zuordenbare gespeicherte Folge für das Mitleveln.",
            "NoRushFlow: No unambiguous saved sequence can follow leveling."))
    end
    local ok,sig=pcall(followSignature,choice)
    if not ok then return end
    local function names(row)
        local spells={}
        for _,step in ipairs(row.steps) do spells[#spells+1]=step.name end
        return table.concat(spells," > ")
    end
    local nextRecord=wantedRecord(choice,want,kind,owner,level)
    adoption={source=choice,old=sig,next=nextRecord.followSignature,kind=kind,owner=owner,level=level,shared=shared}
    print(tr("Mitleveln: Vorschau ", "Level-following preview: ")..choice.label.." ("..choice.key..")")
    print(tr("Bisher: ", "Before: ")..names(choice))
    print(tr("Standard danach: ", "Default after: ")..names(nextRecord))
    print(tr("Nur für diese Figur übernehmen: ", "Apply to this character only: ").."/nrfrotation vorlage mitlernen-ok")
end
local function confirmAdoption()
    local offer=adoption
    adoption=nil
    local entries,base,data,owner,level=context()
    if not offer or not entries or owner~=offer.owner or level~=offer.level then
        return print(tr("NoRushFlow: Bitte neue Mitlevel-Vorschau öffnen.", "NoRushFlow: Open a fresh leveling preview."))
    end
    local source
    for _,record in ipairs(entries) do
        if roleOf(record)==offer.kind then
            if record~=offer.source then return end
            source=record
        end
    end
    local wants=source and releaseWants()
    local want=wants and wants[offer.kind]
    local allowed,shared
    if source then allowed,shared=eligibleKey(source,offer.kind,base,data) end
    if not allowed or shared~=offer.shared or not want or followSignature(source)~=offer.old then return end
    local record=wantedRecord(source,want,offer.kind,owner,level)
    if record.followSignature~=offer.next then
        return print(tr("NoRushFlow: Zauberbuch geändert; neue Vorschau nötig.",
            "NoRushFlow: Spellbook changed; run the preview again."))
    end
    local ok,reason=api.refreshRelease(source,record,offer.kind,shared)
    if ok then
        print(tr("Mitleveln aktiv: ", "Level-following enabled: ")..source.label)
    elseif reason=="rollback" then
        print(tr("NoRushFlow: Bitte Rotationsmakro prüfen; Rückgängig nicht verifiziert.",
            "NoRushFlow: Check the rotation macro; rollback could not be verified."))
    else
        print(tr("NoRushFlow: Makro nicht sicher anpassbar; bisherige Folge bleibt.",
            "NoRushFlow: Can't update this macro safely; previous sequence kept."))
    end
end
local function scheduleRelease()
    if recoveryQueued or not (C_Timer and C_Timer.After) then return end
    recoveryQueued = true
    C_Timer.After(2, function()
        recoveryQueued = nil
        recoverRelease()
    end)
end

local function watchReleaseProgress()
    if not CreateFrame then return end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_LEVEL_UP", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB",
        "PLAYER_REGEN_ENABLED","PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED",
        "ACTIVE_COMBAT_CONFIG_CHANGED","TRAIT_CONFIG_UPDATED","TRAIT_TREE_CURRENCY_INFO_UPDATED",
        "PLAYER_TALENT_UPDATE","CHARACTER_POINTS_CHANGED"}) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_,event,unit)
        if event=="PLAYER_SPECIALIZATION_CHANGED" and (not Bars.Public(unit) or (unit and unit~="player")) then return end
        adoption=nil
        scheduleRelease()
    end)
end
function NRF.RefreshRotationPresets() scheduleRelease() end
function NRF.StartRotationPresets(access)
    api = access
    watchReleaseProgress()
    scheduleRelease()
    if C_Timer and C_Timer.After then C_Timer.After(9, scheduleRelease) end
end

function NRF.ImportRotationPresets(option)
    if not api or not NRF.char then return end
    if InCombatLockdown() then
        print(tr(Brand.name .. ": Vorlagen nach dem Kampf erneut versuchen.", Brand.name .. ": Try again after combat."))
        return
    end
    if option == "check" or option == "prüfen" then return report() end
    if option == "assistant" then return NRF.PrintRetailAssistantReport() end
    if option == "mitleveln-schaden" or option == "follow-damage" then return showAdoption("damage") end
    if option == "mitleveln-heilung" or option == "follow-heal" then return showAdoption("heal") end
    if option == "mitleveln-ok" or option == "follow-confirm" then return confirmAdoption() end
    if option == "release" then
        NRF.char.macrosCleared = nil
        local n = recoverRelease()
        print(tr("Fehlende Release-Folgen ergänzt: ", "Missing release sequences added: ") .. n)
        return
    end
    if option == "aus" or option == "off" then
        NRF.char.rotationPresetsOff = true
        print(tr(Brand.name .. ": Standardfolgen werden nicht mehr automatisch angelegt.",
            Brand.name .. ": Default sequences are no longer added automatically."))
        return
    end
    print(tr("Vorlage mit /nrfrotation vorlage schaden oder heilung öffnen.",
        "Open a draft with /nrfrotation defaults damage or heal."))
end
end)
