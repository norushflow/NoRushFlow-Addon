-- Zentrale #80, 28.12.2026: the guided setup of both clients on the layout engine: five pages, one main action, nothing without a click,
-- combat, closing, reopening, the reload of Retail, and every page in every language. Computed, not seen in the game.
local _, foreverOpen = dofile("tests/forever_scenes.lua")
local retailOpen = dofile("tests/retail_screen.lua")
local LOCALES = {"deDE", "enUS", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"}

-- Width by letters, not by bytes: a full square for Chinese and Korean, a little more than Latin for Cyrillic.
local function measure(_, size, text)
    local width = 0
    for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do width = width + (#c > 2 and 1 or c:byte() >= 208 and .6 or .55) end
    return width * size
end
local function open(client, options)
    options = options or {}
    options.measure = measure
    options.env = options.env or {}
    local x = {combat = false, log = {}, reloads = 0, timers = {}}
    options.env.ReloadUI = function() x.reloads = x.reloads + 1 end
    local w
    if client == "Retail" then
        options.screen, options.pixels = options.screen or {1920, 1200}, {3440, 1440}
        w = retailOpen(options)
        w.begin()
    else w = foreverOpen("menu", options) end
    x.w, x.UI, x.N, x.project = w, w.spaces.UI, w.spaces.NRF, w.project
    w.env.InCombatLockdown = function() return x.combat end -- the Retail screen brings its own
    w.env.C_Timer.After = function(_, fn) x.timers[#x.timers + 1] = fn end
    function x.later() for _ = 1, 40 do local fn = table.remove(x.timers, 1) if not fn then return end fn() end end
    -- What the steps do is tested elsewhere (test_class_clear_all, test_class_stealth, test_bootstrap). Here only the order of the calls.
    local B = x.N.Bars if options.bars == nil then x.N.db.enabled.bars, x.N.loaded.bars = true, true end
    x.filled, x.can, x.layoutOK, x.presets = 34, false, true, 0
    local function plan(four) return {list = {}, kept = x.kept or {}, free = {}, locks = x.locks or 0, four = four, place = 1} end
    B.Clear.Look = function(four)
        if x.combat then return nil, "combat" end
        local p = plan(four) for i = 1, x.filled + (four and 3 or 0) do p.list[i] = {slot = i, content = {kind = "empty"}} end return p
    end
    B.Clear.Take = function(p)
        if x.refuse then p.refused, x.refuse = {}, nil return false, 0, "named" end
        x.log[#x.log + 1] = "clear " .. (p.four and "4 " or "") .. #p.list x.can, x.filled = true, 0 return true, #p.list
    end
    B.Clear.CanUndo = function() return x.can end
    B.Clear.Undo = function() x.log[#x.log + 1] = "undo" x.can, x.filled = false, 34 return true end
    B.Clear.Slot, B.Clear.Name = function(slot) return "Bar 2 · slot " .. slot end, function() return "Some macro" end
    B.Keypad.RunSetup = function(done) x.log[#x.log + 1] = "bars" x.answer = done end
    x.UI.ApplySetupLayout = function(finish) x.log[#x.log + 1] = "layout" if x.layoutOK then finish(true) else finish(false, "Edit Mode is open") end end
    x.UI.UseCooldownLayout = function() end
    w.env.C_CVar = {GetCVar = function() return "0" end, SetCVar = function() x.presets = x.presets + 1 end}
    x.char = x.UI.GetCharacterSettings()
    x.UI.ShowWelcome(true)
    x.p = assert(x.UI.welcome)
    x.flow = x.p.flow
    function x.did(want) local got = table.concat(x.log, ", ") assert(got == want, client .. ": " .. got .. " instead of " .. want) end
    function x.says(text) for _, r in ipairs(x.p.rows) do if r.text.shown and r.text.text:find(text, 1, true) then return true end end return false end
    return x
end
local function click(b) assert(b.enabled ~= false and b:IsVisible(), "cannot be clicked: " .. tostring(b.text0)) b.scripts.OnClick(b, "LeftButton") end

for _, client in ipairs({"Forever", "Retail"}) do for _, design in ipairs({"shared", "classic"}) do
    local setting = design == "classic" and design or nil
    -- Page by page.
    local x = open(client, {design = setting})
    local p, flow = x.p, x.flow
    assert(flow.Step() == "welcome" and p.count.text == "Step 1 of 5" and p.checks.preset.checked and not p.back:IsShown() and not p.skip:IsShown())
    click(p.next) assert(flow.Step() == "clear" and p.main.text0 == "Clear the bars, except bar 4" and p.sub.text:find("^34 ") and not p.checks.four.checked and not p.next.enabled)
    click(p.back) click(p.next)
    x.did("")
    p.checks.four:SetChecked(true) click(p.checks.four)
    assert(p.main.text0 == "Clear all bars, bar 4 as well" and p.sub.text:find("^37 "), "the count follows the tick")
    p.checks.four:SetChecked(false) click(p.checks.four)
    click(p.main) x.did("clear 34") assert(flow.State("clear") == "done" and p.main.text0 == "Undo" and x.says("34 slots cleared") and p.next.enabled and not p.skip:IsShown())
    click(p.main) x.did("clear 34, undo") assert(flow.State("clear") == nil and p.main.text0 == "Clear the bars, except bar 4" and not p.next.enabled)
    -- WoW refuses a part of "Undo": the page stays there and names what is missing (Astra review B4).
    if setting == nil then
        local y = open(client) click(y.p.next) click(y.p.main)
        local C, left = y.N.Bars.Clear, {{slot = 7, content = {}}}
        C.Undo, C.Left = function() return false, 0 end, function() return {} end
        click(y.p.main) assert(y.flow.State("clear") == "done" and y.p.main.text0 == "Undo", "refused as a whole")
        C.Undo = function() return false, 1 end C.Left = function() return left end
        click(y.p.main) assert(y.flow.State("clear") == "done" and y.p.main.text0 == "Undo" and y.says("Not put back yet: Bar 2 · slot 7"), "the way back is gone")
        C.Undo = function() y.can, left = false, {} return true, 1 end
        click(y.p.main) assert(y.flow.State("clear") == nil and y.p.main.text0 ~= "Undo")
    end
    -- Options that cannot be read or set are never "applied" (Astra review R5). Retail says so before its check after the reload,
    -- and names what the check found.
    if setting == nil then
        local y = open(client)
        y.w.env.C_CVar = {GetCVar = function() end, SetCVar = function() error("unavailable") end}
        click(y.p.main) y.answer("filled")
        assert(y.flow.Step() == "done" and not y.says("Preset applied"), "applied without a proof")
        if client == "Retail" then
            assert(y.says("Preset: checked after the reload"))
            local applied, all, notes = y.UI.PrintPresetStatus()
            assert(applied == 0 and all > 100 and #notes == 1 and #notes[1] < 120)
            y.project.SetupSteps.Preset(applied, all, notes)
            assert(y.says("Preset: 0 of " .. all .. " options applied") and y.says(notes[1]))
            y.project.SetupSteps.Preset(all, all, {}) assert(y.says("Preset applied") and not y.says(notes[1]), "control")
        else assert(y.says("Preset: 0 of")) end
    end
    x.kept, x.refuse = {{slot = 5, content = {}}}, true
    click(p.main) x.did("clear 34, undo") assert(x.says("Bar 2 · slot 5: Some macro") and x.says("Nothing has been cleared yet"))
    click(p.main) x.did("clear 34, undo, clear 34")
    click(p.next) assert(flow.Step() == "layout" and p.main.text0 == "Apply layout" and x.presets == 0)
    x.layoutOK = false click(p.main) assert(x.says("Edit Mode is open") and flow.State("layout") == "failed" and not p.next.enabled and x.presets == 0)
    x.layoutOK = true p.checks.preset:SetChecked(false) click(p.checks.preset) click(p.main) assert(flow.State("layout") == "done" and x.presets == 0, "without the preset")
    p.checks.preset:SetChecked(true) click(p.checks.preset) click(p.main) assert(x.presets > 100, "with the preset")
    click(p.next) x.log = {}
    click(p.main) x.did("bars") assert(flow.Busy() and not p.main.enabled and not p.back.enabled and not p.next.enabled)
    x.answer("filled") assert(x.says("Bars 1 to 3 are filled"))
    click(p.main) x.answer("filled") x.did("bars, bars") -- every click counts
    click(p.next) assert(flow.Step() == "done" and p.main.text0 == "Reload UI" and p.next.text0 == "Close" and x.says("34 slots cleared") and x.says("/nrf bars") and not x.says("/nrf setup"))
    assert(x.char.setup.complete and x.reloads == 0)
    -- The reload.
    if client == "Forever" then click(p.main) assert(x.reloads == 1)
    else
        local cover = assert(x.w.env.NoRushFlowSetupReloadButton)
        local a, b, c, d = x.w.rect(cover) local e, f, g, h = x.w.rect(p.main)
        assert(cover:IsShown() and math.abs(a - e) + math.abs(b - f) + math.abs(c - g) + math.abs(d - h) < .1, "the secure button lies on ours")
        assert(cover.template == "SecureActionButtonTemplate" and rawget(cover, "parent") == x.w.screen and not (cover.scripts and cover.scripts.OnClick))
        -- Gone before the fight, so the window can be closed in it.
        x.w.fire("PLAYER_REGEN_DISABLED") x.combat = true assert(not cover:IsShown())
        cover.Show, cover.Hide = function() error("shown in combat") end, function() error("hidden in combat") end
        click(p.closeButton) assert(not p:IsShown()) cover.Show, cover.Hide = nil, nil
        x.combat = false x.w.fire("PLAYER_REGEN_ENABLED") assert(not cover:IsShown())
        x.UI.ShowWelcome(true) flow.Next() for _ = 1, 3 do flow.Skip() end assert(flow.Step() == "done" and cover:IsShown())
        click(p.next) assert(not p:IsShown() and not cover:IsShown() and x.reloads == 0)
    end

    -- One Button Setup: 3 and 4 in one click, never the clearing. Preset off stays off.
    x = open(client, {design = setting}) p, flow = x.p, x.flow
    p.checks.preset:SetChecked(false) click(p.checks.preset)
    click(p.main) x.did("layout, bars") assert(flow.Busy())
    click(p.closeButton) x.answer("partly") assert(not p:IsShown() and flow.Step() == "done")
    x.UI.ShowWelcome(true) assert(flow.Step() == "bars" and x.presets == 0 and x.char.setup.steps.clear.state == "skipped", "back to what did not work")
    click(p.main) x.answer("filled") click(p.next) assert(flow.Step() == "done" and x.says("Without the preset") and x.says("Clearing the bars skipped"))

    -- Combat: the page says so, nothing starts, and what was started goes on afterwards.
    x = open(client, {design = setting}) p, flow = x.p, x.flow
    x.UI.ApplySetupLayout = function(finish) x.log[#x.log + 1] = "layout" x.fight() finish(true) end
    x.fight = function() x.w.fire("PLAYER_REGEN_DISABLED") x.combat = true end
    click(p.main) x.did("layout") assert(x.says("You are in combat") and not p.main.enabled)
    x.combat = false x.w.fire("PLAYER_REGEN_ENABLED") x.did("layout, bars") x.answer("later") assert(flow.Step() == "done" and x.says("after combat"))
    x.fight() assert(not p.main.enabled and p.next.enabled) click(p.next) assert(not p:IsShown())

    -- A reason comes with a failure; "after combat" turns into "filled" once it has happened; what stays is named with its own reason.
    x.combat = false x.w.fire("PLAYER_REGEN_ENABLED") x.UI.ShowWelcome(true)
    while flow.Step() ~= "bars" do if not flow.Next() then flow.Skip() end end
    flow.Run() x.answer("failed", "special") assert(x.says("another action page is active") and flow.State("bars") == "failed")
    flow.Run() x.answer("later") assert(x.says("after combat"))
    local K = x.N.Bars.Keypad
    K.Late("filled") assert(x.says("Bars 1 to 3 are filled") and not x.says("after combat"))
    K.Late("partly") assert(flow.State("bars") == "done", "only what was promised for later")
    flow.Run() x.answer("later") K.Late("partly") assert(flow.State("bars") == "failed" and x.says("could not be filled completely"))
    flow.Back() flow.Back() flow.Reopen("clear")
    x.kept = {{slot = 5, content = {}, why = "locked"}, {slot = 6, content = {}, why = "fixed"}} p.Paint()
    assert(x.says("locked or not readable: Bar 2 · slot 5") and x.says("put back: Bar 2 · slot 6"))
    assert(not x.says("Call Pet")) x.N.RotationStore.Class = function() return "HUNTER" end
    while flow.Step() ~= "bars" do if not flow.Next() then flow.Skip() end end assert(flow.Step() == "bars" and x.says("Call Pet") == (client == "Retail"), "bar 4 of the hunter")
    click(p.closeButton)

    -- Who has been asked or set up once is left alone, whatever the version.
    x.combat = false x.w.fire("PLAYER_REGEN_ENABLED")
    assert(not p:IsShown() and x.char.welcomeVersion)
end end

-- Every page in every language: nothing overlaps, nothing is cut off, the window fits on the smallest screen.
local function check(x, label)
    local p, last = x.p, nil
    local function box(f) local a, b, c, d = x.w.rect(f) return {a, b, c, d} end
    local frame = box(p)
    local top = box(p.heading)[2]
    for i, r in ipairs(p.rows) do
        if r.text.shown then
            local a, b, c = x.w.rect(r.text)
            local bottom = b + r.text:GetStringHeight()
            assert(b >= (last or top + 14) - .5, label .. ": row " .. i .. " overlaps " .. r.text.text)
            assert(a >= frame[1] + 20 and c <= frame[3] - 20, label .. ": row " .. i .. " too wide")
            last = bottom
        end
    end
    local main, foot = box(p.main), box(p.next)
    assert(last <= main[2], label .. ": the text runs into the button")
    if (p.sub.text or "") ~= "" then
        local sub = box(p.sub)
        assert(sub[4] - p.sub:GetStringHeight() >= main[4] - .5 and sub[4] <= foot[2], label .. ": remark")
    end
    for _, b in ipairs({p.main, p.back, p.skip, p.next}) do
        if b:IsShown() then
            local text = b:GetFontString()
            assert(text:GetStringWidth() <= b:GetWidth(), label .. ": button " .. b.text0 .. " " .. text:GetStringWidth() .. " > " .. b:GetWidth())
        end
    end
    local title, count = box(p.title)[1] + p.title:GetStringWidth(), box(p.count)[3] - p.count:GetStringWidth()
    assert(title + 8 <= count, label .. ": title " .. title .. " / step " .. count)
    for _, f in ipairs(x.w.all) do
        local file = f.kind == "Texture" and type(f.texture) == "string" and rawget(f, "parent") == p and f.texture:match("NoRushFlow\\(.+)$")
        if file then assert(io.open((file:gsub("\\", "/"))), label .. ": no file " .. file):close() end
    end
    assert((p:GetHeight() + 60) * p:GetScale() <= 768, label .. ": higher than the screen")
end
for _, client in ipairs({"Forever", "Retail"}) do for _, design in ipairs({"shared", "classic"}) do for _, locale in ipairs(LOCALES) do
    local x = open(client, {design = design == "classic" and design or nil, locale = locale, screen = {1366, 768}})
    local flow, label = x.flow, client .. " " .. design .. " " .. locale
    local function look(what)
        check(x, label .. " " .. what)
        x.w.fire("PLAYER_REGEN_DISABLED") check(x, label .. " " .. what .. " in combat") x.w.fire("PLAYER_REGEN_ENABLED")
    end
    if design == "classic" then x.N.RotationStore.Class = function() return "HUNTER" end end -- its line about bar 4 is the longest
    look("welcome") flow.Next()
    x.kept, x.locks = {{slot = 5, content = {}}, {slot = 6, content = {}}, {slot = 7, content = {}, why = "locked"}, {slot = 8, content = {}, why = "unread"}}, 4
    x.refuse = true flow.Run() look("clear refused") flow.Run() look("cleared") flow.Next()
    x.layoutOK = false flow.Run() look("layout failed") x.layoutOK = true flow.Run() look("layout") flow.Next()
    flow.Run() check(x, label .. " filling") x.answer("failed") look("bars failed") flow.Skip() look("done with a failure")
    flow.Back() flow.Run() x.answer("filled") look("bars") flow.Next() look("done")
    -- The lines of the Astra review: everything open at once, a preset with exceptions, a partial "Undo", the module switched off.
    local steps, notes = x.char.setup.steps, {"Unreadable: SomeOptionOfTheClient, AnotherOptionOfTheClient (+12)", "Different value: SomeOption (0 → 1), AnotherOption (0 → 1) (+34)"}
    local bars = {bars = "partly", why = "macroRoom", keys = "Q, E, R, T, F, G, Z, X, C, V", flight = client == "Retail" and "open" or nil}
    steps.clear, steps.layout, steps.bars = {state = "done", result = 34}, {state = "done", result = {preset = 212, of = 403, notes = notes}}, {state = "failed", result = bars}
    x.p.Paint() look("done, everything open")
    steps.layout.result, bars.why = {preset = "check"}, "book" x.p.Paint() look("done, preset not checked") assert(locale ~= "enUS" or x.says("checked after the reload"))
    bars.why = "noTarget" x.p.Paint() look("done, no usable spell")
    flow.Back() look("bars, partly") bars.bars = "stopped" x.p.Paint() look("bars, stopped")
    x.N.loaded.bars, x.N.db.enabled.bars = nil, false x.p.Paint() look("bars, module off") assert(locale ~= "enUS" or x.says("switched off in NoRushFlow"))
    flow.Back() flow.Back() steps.clear = nil x.p.Paint() look("clear, module off")
    x.N.loaded.bars, x.N.db.enabled.bars, steps.clear, x.can = true, true, {state = "done", result = 34}, true
    x.N.Bars.Clear.Left = function() return {{slot = 7, content = {}}, {slot = 8, content = {}}, {slot = 9, content = {}}} end
    x.p.Paint() look("clear, partly back") assert(locale ~= "enUS" or x.says("Not put back yet"))
end end end
print("setup window ok")
