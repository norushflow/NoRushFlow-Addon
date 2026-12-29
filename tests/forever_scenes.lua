-- Opens one window of Forever with example data. Returns the harness and the frame of the window.
local unpack = unpack or table.unpack
local build = dofile("tests/forever_windows.lua")
local function info(id, name) return {id = id, name = name, icon = 1000 + id} end
local spells = {info(1, "Holy Light"), info(2, "Seal of Righteousness"), info(3, "Judgement"), info(4, "Blessing of Might"), info(5, "Divine Protection"), info(6, "Devotion Aura")}
local scenes = {}
local function click(frame) assert(frame.scripts.OnClick, "no click")(frame, "LeftButton") end
function scenes.setup(w) w.spaces.UI.ShowWelcome(true) return w.spaces.UI.welcome end
function scenes.menu(w) w.spaces.NRF.Toggle("modules") return w.spaces.NRF.panel end
local function editor(w)
    local N = w.spaces.NRF
    N.GetRotationSpells = function() local l = {} for i, s in ipairs(spells) do l[i] = s end return l end
    local list = N.RotationStore.Records()
    for i, name in ipairs({"Damage", "Healing", "Bear form"}) do
        list[i] = {key = "NRFRot" .. i, label = name, resetMode = i == 1 and "combat" or i == 2 and "target" or "none",
            steps = {{name = "Judgement", icon = 5, repeats = 1}, {name = "Seal of Righteousness", icon = 6, repeats = 2, mouseover = true}, {name = "Holy Light", icon = 7, oncePerTarget = true}}}
    end
    local book = w.widget("Frame", w.screen, nil, "SpellBookFrame")
    book:SetSize(620, 700) book:SetPoint("LEFT", 300, 0)
    w.env.SlashCmdList.NRFROTATION("")
    for _, f in ipairs(w.all) do if f.kind == "Button" and f.text0 == "Rotation" then w.tab = f end end
    for _, f in ipairs(w.all) do if f.text == "NoRushFlow · Rotation" then return f.parent end end
end
function scenes.rotation(w) return editor(w) end
function scenes.rotationedit(w)
    local panel = editor(w)
    for _, f in ipairs(w.all) do if f.kind == "Button" and f.label and f.label.text == "Damage" then click(f) break end end
    return panel
end
function scenes.keypad(w) local B = w.spaces.NRF.Bars B.Open() click(B.window.enable) return B.window end
function scenes.classes(w) local B = w.spaces.NRF.Bars B.Open() click(B.window.enable) B.ClassMacros(B.window) return B.window.suggestions end
function scenes.characters(w)
    local chars = w.spaces.NRF.db.characters.chars
    for i, c in ipairs({{"Elin", "PALADIN", "Horde", 6}, {"Taro", "MAGE", "Horde", 24}, {"Kael", "WARRIOR", "Alliance", 41}, {"Mira", "MAGE", "Horde", 60}, {"Aren", "WARRIOR", "Horde", 12}, {"Liora", "PALADIN", "Alliance", 33}}) do
        chars["k" .. i] = {name = c[1], realm = "Realm", class = c[2], faction = c[3], level = c[4], race = "Undead", ilvl = c[4] + 5, playtime_sec = c[4] * 9000,
            prof1_name = "Herbalism", prof1_lvl = 75, prof1_icon = 5, prof2_name = "Alchemy", prof2_lvl = 40, prof2_icon = 6}
    end
    w.env.SlashCmdList.NRFCHARS("") return w.named.ForeverbuddyCharactersFrame
end
function scenes.mail(w) w.spaces.NRF.Mail.Open() return w.spaces.NRF.Mail.panel end
function scenes.transmog(w)
    local T = w.spaces.NRF.Transmog
    T.CreateBadge()
    w.env.GetInstanceInfo = function() return "Shadowfang Keep", "party", 1, "Normal", 5, 0, false, 33 end
    w.env.IsInInstance = function() return true, "party" end
    T.result = {collected = 3, total = 9, unresolved = 0, pending = {}, items = {}}
    T.classes, T.groups = {}, {}
    for i = 1, 6 do T.result.items[i] = {row = {id = i, name = "Item of the Keep " .. i}, unresolved = i == 2} end
    T.context = {name = "Shadowfang Keep", difficultyName = "Normal", key = "x"}
    T.Toggle() return T.panel
end
function scenes.meters(w)
    local M = w.spaces.NRF.Meters
    w.env.C_DamageMeter = {GetCombatSessionFromType = function() end}
    M.db.active = true M.Create() M.running, M.db.open = true, {true, true}
    local list = {}
    for i, c in ipairs({{"Elin", "PALADIN", 9800}, {"Taro", "MAGE", 7400}, {"Kael", "WARRIOR", 5100}, {"Wolkenbrechersturm", "MAGE", 2200}, {"Mira", "PRIEST", 900}}) do
        list[i] = {name = c[1], classFilename = c[2], totalAmount = c[3], amountPerSecond = c[3] / 60}
    end
    w.env.C_DamageMeter.GetCombatSessionFromType = function() return {combatSources = list, maxAmount = 9800, totalAmount = 25400} end
    M.PaintCombatButtons() M.Refresh() return M.windows[2]
end
function scenes.ring(w)
    w.spaces.NRF.db.rings = {list = {{name = "Travel", entries = {{kind = "macro", text = "/sit", label = "Sit"}, {kind = "macro", text = "/dance", label = "Dance"}, {kind = "macro", text = "/wave", label = "Wave"}}}}}
    pcall(w.spaces.NRF.LoadRings)
    w.env.SlashCmdList.NRFRING("") return w.named.NoRushFlowRingEditor
end
function scenes.helper(w)
    local M = w.spaces.NRF.ForeverHelper
    M.Placeables = function() return {{group = "Lagerfeuer", id = 1, name = "Campfire Kit", icon = 5, item = true}, {group = "Lagerfeuer", id = 2, name = "Basic Campfire", icon = 5},
        {group = "Schlafsack", id = 3, name = "Bedroll", icon = 6, item = true}}, false end
    M.Open() return w.named.NoRushFlowForeverHelper
end
function scenes.bags(w)
    if not w.env.NRFBagWindow then w.project.ToggleBags() end
    w.flush() w.flush()
    return w.env.NRFBagWindow
end
function scenes.cleanup(w)
    w.widget("Frame", w.screen, nil, "MacroFrame"):SetSize(340, 420) w.env.MacroFrame:SetPoint("LEFT", 700, 0)
    w.fire("ADDON_LOADED", "Blizzard_MacroUI")
    local M = w.spaces.NRF.MacroTools
    if not M.button then return end
    click(M.button)
    for _, f in ipairs(w.all) do if f.clean and f.confirm then return f end end
end
return scenes, function(name, options)
    options = options or {}
    options.env = options.env or {}
    options.env.C_Container = {GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end, GetContainerNumFreeSlots = function() return 12 end, GetContainerItemInfo = function(b, s)
        if b == 0 and s < 5 then return {itemID = s, stackCount = s, iconFileID = 9, quality = 1, hyperlink = "item:" .. s} end end, GetContainerItemCooldown = function() return 0, 0 end}
    options.env.SecureHandlerWrapScript = function() end
    local w = build(options)
    w.fire("PLAYER_LOGIN")
    local frame = scenes[name](w)
    return w, frame
end
