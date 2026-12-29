-- Zentrale #42, step 1: one source of colours and font. Retail keeps its values, Forever takes them or keeps the old look,
-- Zygor's card looks the same in both settings.
local unpack = unpack or table.unpack
local function same(a, b)
    for i = 1, 4 do if math.abs((a[i] or 1) - (b[i] or 1)) > 1e-9 then return false end end
    return true
end
local function region(fail)
    local f = {log = {}}
    setmetatable(f, {__index = function(_, key)
        if key == "SetFont" then return function(_, file, size, flags)
            if fail and file:find(fail, 1, true) then error("missing font") end
            f.file, f.size, f.flags = file, size, flags
            return true
        end end
        if key == "GetFont" then return function() return f.file, f.size, f.flags end end
        if key == "CreateTexture" or key == "CreateFontString" then return function()
            local child = region(fail)
            f.log[#f.log + 1] = child
            return child
        end end
        if key == "GetPushedTexture" or key == "GetDisabledTexture" or key == "GetNormalTexture" then return function()
            f[key .. "T"] = rawget(f, key .. "T") or region()
            return f[key .. "T"]
        end end
        if key == "GetHighlightTexture" then return function() return rawget(f, "high") end end
        if key == "SetHighlightTexture" then return function() f.high = region() end end
        if key == "SetColorTexture" or key == "SetVertexColor" or key == "SetTextColor" then
            return function(_, ...) f.color = {...} end
        end
        if key:match("^Set") or key:match("^Clear") then return function() end end
    end})
    return f
end
local function load(client, ui, locale)
    local project, loaders = {client = client}, {}
    local env = setmetatable({unpack = unpack, GetLocale = function() return locale or "deDE" end,
        GameFontNormal = {GetFont = function() return "game" end}}, {__index = _G})
    env._G = env
    project.Register = function(target, component, fn)
        if target == client then loaders[#loaders + 1] = {component, fn} end
    end
    local function run(path)
        local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
        chunk("NoRushFlow", project)
    end
    run("Shared/Aurora.lua")
    run("Shared/Design.lua")
    if client == "Retail" then run("Retail/Modules/Kompakt/Mondstahl.lua") return project end
    run("Forever/Modules/Menu/Style.lua")
    run("Forever/Modules/Menu/Design.lua")
    run("Forever/Modules/HUD/Style.lua")
    project.ApplyForeverDesign(ui, locale or "deDE")
    local spaces = {NRF = {}, UI = {}}
    for _, entry in ipairs(loaders) do entry[2]("NoRushFlow", spaces[entry[1]]) end
    return project, spaces.UI.Style, spaces.NRF.Style
end

-- Retail: the values of 1.5.0-test.17, written out here on purpose.
local retail = {
    night="121922 .94", petrol="121922 .94", plate="121922 .97", header="1D2732 1", surface="232F3B 1", raised="2D3B4A 1",
    active="38495B 1", inset="101720 .97", insetTop="101720 .97", sunken="0B0D10 1", rim="414C59 1", rimSoft="414C59 .74",
    rimBright="B5C5D2 1", ink="E8EBEE 1", muted="B6C0CA 1", glyph="B6C0CA 1", disabled="929FAA 1", focus="B5C5D2 1",
    shadow="0B0D10 .48", highlight="B5C5D2 .12", success="ADD873 1", warning="F8BE59 1", danger="FF8D85 1", info="7CC3FF 1",
    debuff="F59D7A 1", offline="ABB0B8 1", mint="B5C5D2 1", amber="E8EBEE 1", ember="B6C0CA 1", frost="B5C5D2 1",
    button="232F3B 1", hover="2D3B4A 1", selected="38495B 1", track="0B0D10 1",
    hostile={.86,.34,.32,1}, neutral={1,.70,0,1}, cast={1,.70,0,1}, channel={.86,.78,.55,1}, empower={1,.70,0,1},
}
local function value(v)
    if type(v) == "table" then return v end
    local r, g, b, a = v:match("^(%x%x)(%x%x)(%x%x) (.+)$")
    return {tonumber(r, 16)/255, tonumber(g, 16)/255, tonumber(b, 16)/255, tonumber(a)}
end
local colors, count = load("Retail").Mondstahl.Colors(), 0
for key, v in pairs(retail) do assert(same(colors[key], value(v)), "Retail " .. key) end
for key in pairs(colors) do count = count + 1 assert(retail[key], "new Retail role " .. key) end
assert(count == 39)

-- Forever "bisher": the colours and the font of before.
local before = {background={13/255,23/255,26/255,.97}, inset={.025,.055,.065,.94}, header={.10,.16,.17,.50}, border={.39,.44,.42,.86},
    bronze={.54,.65,.61,1}, gold={1,218/255,139/255,1}, text={250/255,246/255,233/255,1}, muted={192/255,203/255,200/255,1},
    disabled={.52,.57,.56,1}, button={.12,.20,.21,1}, highlight={146/255,224/255,195/255,.18}, selected={1,218/255,139/255,1},
    success={146/255,224/255,195/255,1}, danger={248/255,136/255,114/255,1}, info={130/255,189/255,1,1}}
before.amber, before.mint, before.warning, before.cast, before.neutral, before.xp =
    before.gold, before.success, before.gold, before.gold, before.gold, before.gold
local old, oldUI = load("Forever", {design = "classic"})
for key, c in pairs(before) do assert(same(oldUI.Color[key], c), "bisher " .. key) end
assert(oldUI.Font(region(), "body").file:find("Inter-SemiBold", 1, true) and not old.PresetFontFile)
local b = region()
oldUI.Button(b)
assert(same(b:GetPushedTexture().color, {.16,.27,.27}) and same(b:GetDisabledTexture().color, {.08,.12,.13}))

-- Forever "gemeinsam", also without any saved choice; both styles share the table that the modules already hold.
local new, ui, menu = load("Forever", {})
assert(load("Forever", nil).foreverDesign == "shared" and not old.foreverDesign)
-- Step 2: the same roles in the warm tones of the look; the meanings (success, warning, danger, cast) stay Retail's.
assert(ui.look == new.ForeverLook and menu.look == ui.look and not oldUI.look and not old.ForeverLook)
local palette = new.AuroraMenu(menu).Palette
assert(ui.Color == menu.Color and same(ui.Color.background, value("0A0A07 .94")) and same(ui.Color.border, value("6E6547 1")))
assert(same(ui.Color.text, value("FAF6E9 1")) and same(ui.Color.gold, ui.Color.text) and same(ui.Color.muted, value("D3CBB4 1")))
assert(same(ui.Color.mint, value("CDB070 1")) and same(ui.Color.xp, value("CDB070 1")) and same(ui.Color.slot, value("0A0A07 .38")))
for _, key in ipairs({"success", "warning", "danger", "cast", "neutral"}) do assert(same(ui.Color[key], colors[key]), key) end
for key, v in pairs({night="background", ink="text", muted="muted", rim="border", surface="button", header="header", success="success"}) do
    assert(same(palette[key], ui.Color[v]), "menu palette " .. key)
end
for key in pairs(oldUI.Color) do assert(ui.Color[key], "role missing in gemeinsam: " .. key) end
for key in pairs(colors) do assert(palette[key], "menu palette " .. key) end
for role, size in pairs({title=22, heading=15, body=13, small=11, button=13, hud=12, tooltip=13}) do
    local text = ui.Text(region(), role)
    assert(text.file == new.Design.FONT and text.size == size, role)
end
assert(ui.Text(region(), 19).size == 19 and new.PresetFontFile == new.Design.FONT)
b = region()
menu.Button(b)
assert(same(b:GetPushedTexture().color, {unpack(palette.active, 1, 3)}) and same(b:GetDisabledTexture().color, {unpack(palette.inset, 1, 3)}))
-- Without the file everything keeps the Forever font.
local _, broken = load("Forever", {})
assert(broken.Font(region("Fira"), "small").file:find("Inter", 1, true) and broken.Font(region("Fira"), 18).size == 18)
-- Korean and Chinese clients keep the game font, with the new colours.
for _, locale in ipairs({"koKR", "zhCN", "zhTW"}) do
    local project, style = load("Forever", {}, locale)
    assert(style.Font(region(), "body").file == "game" and not project.PresetFontFile and same(style.Color.text, ui.Color.text), locale)
end

-- Zygor's card and what other add-ons read: the same in both settings.
for _, project in ipairs({old, new}) do
    local guide = project.GuideStyle
    for key, c in pairs(guide.Color) do
        if key ~= "transparent" then assert(same(before[key], c), "Zygor " .. key) end
    end
    for _, key in ipairs({"background", "inset", "border", "bronze", "gold", "text", "muted", "success", "highlight", "button"}) do
        assert(guide.Color[key], "Zygor " .. key)
    end
    local text = guide.Text(region(), 19)
    assert(text.file:find("Inter-SemiBold", 1, true) and text.size == 19 and same(text.color, before.text))
    b = region()
    guide.Icon(b)
    assert(same(b.log[1].color, before.button) and same(b.log[2].color, before.bronze) and same(b.high.color, before.highlight))
    assert(same(project.ForeverColors.amber, before.gold) and same(project.ForeverColors.night, before.background))
    assert(same(project.ForeverColors.mint, before.success) and same(project.ForeverColors.surface, before.button))
end

-- Readable: text on every surface, and states that must never look alike.
local function light(c)
    local function l(v) return v <= .04045 and v/12.92 or ((v + .055)/1.055)^2.4 end
    return .2126*l(c[1]) + .7152*l(c[2]) + .0722*l(c[3])
end
local function contrast(a, c)
    a, c = light(a), light(c)
    return (math.max(a, c) + .05)/(math.min(a, c) + .05)
end
for _, text in ipairs({"text", "gold", "muted", "success", "warning", "danger", "info", "selected"}) do
    for _, surface in ipairs({"background", "inset", "header", "button", "pushed"}) do
        assert(contrast(ui.Color[text], ui.Color[surface]) >= 4, text .. " on " .. surface .. " " .. contrast(ui.Color[text], ui.Color[surface]))
    end
end
local states = {"text", "success", "warning", "danger", "info", "muted"}
for i = 1, #states do for j = i + 1, #states do
    local a, c, d = ui.Color[states[i]], ui.Color[states[j]], 0
    for n = 1, 3 do d = d + (a[n] - c[n])^2 end
    assert(d^.5 >= .2, states[i] .. " looks like " .. states[j] .. " " .. d^.5)
end end
