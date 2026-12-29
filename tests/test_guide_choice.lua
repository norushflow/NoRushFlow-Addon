-- The choice of the leveling guide (zentrale #72): detection per client, automatic rule, own setting only.
local function run(client, addons, stored)
    local on, messages, frames, timers, calls = {}, {}, {}, {}, 0
    for _, name in ipairs(addons) do on[name] = true end
    local combat = false
    local function widget()
        local w = {scripts = {}, shown = true}
        function w:SetScript(k, fn) self.scripts[k] = fn end
        function w:SetText(t) self.text = t end
        function w:SetShown(v) self.shown = v end
        function w:SetPoint(...) self.point = {...} end
        function w:SetSize() end
        function w:RegisterEvent() end
        return w
    end
    local env = setmetatable({
        C_AddOns = setmetatable({IsAddOnLoaded = function(name) return on[name] or false end},
            {__index = function(_, k) error("forbidden add-on call: " .. tostring(k)) end}),
        InCombatLockdown = function() return combat end, GetLocale = function() return "deDE" end,
        CreateFrame = function() local w = widget() frames[#frames + 1] = w return w end,
        C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end},
    }, {__index = _G, __newindex = function(_, k) error("global written: " .. tostring(k)) end})
    local ui = {guide = stored}
    local project = {client = client, Inline = function(_, en) return en end}
    function project.Register(target, component, load)
        assert(target == "Both" and component == "UI")
        load("NoRushFlow", {L = {["Bitte nach dem Kampf erneut versuchen."] = "Kampf"},
            Message = function(t) messages[#messages + 1] = t end}, {account = {ui = ui}})
    end
    local path = "Shared/Modules/GuideChoice.lua"
    local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
    chunk("NoRushFlow", project)
    local choice = project.GuideChoice
    choice.OnChange(function() calls = calls + 1 end)
    return {choice = choice, ui = ui, messages = messages, on = on, widget = widget,
        combat = function(v) combat = v end, calls = function() return calls end,
        load = function(name) on[name] = true frames[1].scripts.OnEvent(nil, "ADDON_LOADED", name) end,
        login = function() frames[1].scripts.OnEvent(nil, "PLAYER_LOGIN") for _, fn in ipairs(timers) do fn() end end}
end
local function current(t)
    local guide, why = t.choice.Current()
    return guide and guide.id or why
end
local ZYGOR = {Retail = "ZygorGuidesViewer", Forever = "ZygorGuidesViewerForever"}

for _, client in ipairs({"Retail", "Forever"}) do
    local z = ZYGOR[client]
    -- Automatic: Zygor first, a single guide next, never a guess between several others.
    for _, case in ipairs({{{}, "missing"}, {{z}, "zygor"}, {{"RXPGuides"}, "rxp"}, {{"APR"}, "apr"},
        {{z, "RXPGuides", "APR"}, "zygor"}, {{"RXPGuides", "APR"}, "several"}}) do
        local t = run(client, case[1])
        assert(current(t) == case[2], client .. ": " .. tostring(current(t)) .. " instead of " .. case[2])
        assert(t.choice.UsesZygor(), "automatic must never switch Zygor's card off")
        t.login()
        assert(#t.messages == (case[2] == "several" and 1 or 0), "note only without a clear guide")
        assert(t.ui.guide == nil, "nothing stored without a choice")
    end
    -- A choice, back to automatic, and no guide at all.
    local t = run(client, {z, "RXPGuides", "APR"})
    assert(t.choice.Set("rxp") and current(t) == "rxp" and not t.choice.UsesZygor() and t.calls() == 1)
    assert(t.choice.Set("none") and current(t) == "none" and not t.choice.UsesZygor())
    assert(t.choice.Set("auto") and t.ui.guide == nil and current(t) == "zygor")
    assert(not t.choice.Set("other") and t.ui.guide == nil)
    t.combat(true)
    assert(not t.choice.Set("apr") and t.ui.guide == nil, "no change in combat")
    t.combat(false)
    -- One button walks through automatic, the loaded guides and none.
    local seen = {}
    for i = 1, 5 do t.choice.Next() seen[i] = t.choice.Stored() end
    assert(table.concat(seen, " ") == "zygor rxp apr none auto", table.concat(seen, " "))
    -- A deliberate choice never falls back to Zygor: reload, another character, guides loaded later (zentrale #72).
    for _, pick in ipairs({"rxp", "apr", "none"}) do
        local empty = pick == "none" and "none" or "absent"
        for _, addons in ipairs({{z}, {}, {z, "FollowTheArrow"}}) do
            t = run(client, addons, pick)
            t.login()
            assert(current(t) == empty and not t.choice.UsesZygor() and t.ui.guide == pick, pick .. " at login")
            assert(#t.messages == 0 and t.choice.Offered())
            t.load(z)
            assert(t.calls() == 1, "the display follows a guide loaded later")
            t.load("Blizzard_Other")
            assert(t.calls() == 1 and current(t) == empty and not t.choice.UsesZygor() and t.ui.guide == pick)
            t.load("RXPGuides") t.load("APR")
            assert(current(t) == pick and not t.choice.UsesZygor() and t.ui.guide == pick)
        end
    end
    t = run(client, {z}, "rxp")
    assert(t.choice.Label() == "Guide für alle Charaktere: RestedXP · hier nicht geladen", t.choice.Label())
    t.choice.Next() -- only a click leaves it
    assert(t.ui.guide == nil and current(t) == "zygor")
    -- Automatic looks at each character anew and says so.
    assert(t.choice.Label() == "Guide für alle Charaktere: Automatisch · Zygor")
    t = run(client, {}, "damaged")
    assert(t.choice.Stored() == "auto" and not t.choice.Offered())
    -- Command.
    t.choice.Command("apr") assert(t.ui.guide == "apr")
    t.choice.Command("") assert(t.ui.guide == "apr")
    t.choice.Command("x") assert(t.messages[#t.messages]:find("auto | none | zygor | rxp | apr", 1, true))
    -- Button in the UI options of the earlier menu: current text, room only while there is something to choose.
    local section, style = {}, {Button = function() end}
    t = run(client, {z, "APR"})
    assert(t.choice.Attach(section, style, 100) == 32)
    local b = section.guideChoice
    assert(b.text == "Guide für alle Charaktere: Automatisch · Zygor" and b.point[3] == -104, b.text)
    b.scripts.OnClick()
    assert(b.text == "Guide für alle Charaktere: Zygor")
    t.on[z], t.on.APR = nil, nil
    assert(t.choice.Attach({}, style, 0) == 32, "a stored choice can still be changed without a guide")
    t.choice.Set("auto")
    section = {}
    assert(t.choice.Attach(section, style, 0) == 0 and not section.guideChoice)
end
-- Follow The Arrow is offered in Forever only.
assert(current(run("Forever", {"FollowTheArrow"})) == "fta" and current(run("Retail", {"FollowTheArrow"})) == "missing")
assert(current(run("Forever", {"FollowTheArrow", "APR"})) == "several")
print("test_guide_choice: ok")
