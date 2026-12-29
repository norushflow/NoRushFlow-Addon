-- zentrale #52, report of 24.12.2026: with a question of ours open, Blizzard's guild control ran into UpdateGuildLobby,
-- UpdateDiscordServers, GetGuildLinkStatus and IsUserOAuthed "forbidden, NoRushFlow". StaticPopup_Hide reads the fields of the
-- shared dialogs right before those calls (Blizzard_GuildControlUI.lua, SetSelected; StaticPopup.lua, 12.1.7.71586).
-- The model below knows one thing: a shared dialog opened by an add-on makes the reader tainted until it is closed.
local open = dofile("tests/retail_screen.lua")
local tainted, blocked, shared = false, {}, {}
local env = {}
local function start(design)
    tainted, blocked, shared = false, {}, {}
    env = {StaticPopup_Show = function(name) shared[#shared + 1] = {which = name, addon = true} return shared[#shared] end}
    local w = open({screen = {2560, 1080}, pixels = {3440, 1440}, design = design, env = env})
    w.begin()
    return w
end
local function hideShared(which)
    for i = #shared, 1, -1 do
        if shared[i].addon then tainted = true end
        if shared[i].which == which then table.remove(shared, i) end
    end
end
local function forbid(name) if tainted then blocked[#blocked + 1] = name end end
-- GuildControlUI_SetupSelected(4), also run by the event GUILD_RANKS_UPDATE_ACTIVE_PLAYER.
local function guildControl()
    tainted = false
    hideShared("CONFIRM_RANK_AUTHENTICATOR_REMOVE")
    for _, name in ipairs({"IsUserOAuthed", "GetGuildLinkStatus", "UpdateDiscordServers", "UpdateGuildLobby"}) do forbid(name) end
    assert(#blocked == 0, "blocked: " .. table.concat(blocked, ", "))
end
do -- the model itself reports the four names of the bug report
    shared = {{which = "NORUSHFLOW_LOOK_LAYOUT", addon = true}}
    local ok, problem = pcall(guildControl)
    assert(not ok and problem:find("IsUserOAuthed, GetGuildLinkStatus, UpdateDiscordServers, UpdateGuildLobby", 1, true))
end

for _, design in ipairs({"shared", "classic"}) do
    local w = start(design ~= "shared" and design or nil)
    local e, show = w.env, w.project.ShowDialog
    local timers = {}
    e.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    local function later() while timers[1] do table.remove(timers, 1)() end end
    local log = {}
    local function info(name, extra)
        local result = {text = name .. " %s", button1 = "Yes", button2 = "No", timeout = 0, whileDead = true, hideOnEscape = true,
            OnAccept = function(frame, data) log[#log + 1] = name .. " yes " .. tostring(data) .. (extra and " " .. frame.EditBox:GetText() or "") end,
            OnCancel = function(_, data, reason) log[#log + 1] = name .. " no " .. tostring(data) .. " " .. reason end}
        for key, value in pairs(extra or {}) do result[key] = value end
        return result
    end
    local function said(...) assert(table.concat(log, "|") == table.concat({...}, "|"), table.concat(log, "|")) log = {} end

    -- The real question of the login, and the guild control while it is open.
    if design == "shared" then
        w.spaces.UI.GetEditLayoutKind = function() return "wide" end
        e.C_EditMode.GetLayouts = function() return {activeLayout = 3, layouts = {{layoutName = "NoRushFlow"}}} end
        if w.spaces.UI.welcome then w.spaces.UI.welcome:Hide() end
        assert(w.spaces.UI.Kompakt.OfferArrangement())
        local frame = e.NoRushFlowDialog
        assert(frame and frame:IsShown() and #shared == 0, "the question must not use Blizzard's dialog")
        guildControl()
        frame.cancel.scripts.OnClick(frame.cancel)
        assert(not frame:IsShown()) later()
    end

    e.StaticPopupDialogs.A, e.StaticPopupDialogs.B = info("A"), info("B", {hasEditBox = true, hideOnEscape = false})
    e.StaticPopupDialogs.DEAD = info("DEAD", {whileDead = false})
    local frame = show("A", "one", nil, 1)
    assert(frame.text:GetText() == "A one" and frame:IsShown() and not frame.EditBox:IsShown() and e.NoRushFlowDialogEscape:IsShown())
    guildControl()
    -- A second question waits; asked again, the first one ends as in the client.
    show("B", "two", nil, 2)
    assert(frame.text:GetText() == "A one")
    show("A", "three", nil, 3)
    said("A no 1 override")
    assert(frame.text:GetText() == "A three")
    frame.accept.scripts.OnClick(frame.accept)
    said("A yes 3")
    assert(not frame:IsShown()) later()
    assert(frame:IsShown() and frame.text:GetText() == "B two" and frame.EditBox:IsShown() and not e.NoRushFlowDialogEscape:IsShown())
    frame.EditBox:SetText("61,62")
    frame.accept.scripts.OnClick(frame.accept)
    said("B yes 2 61,62") later()
    -- Escape: the client hides the listed frame. A hidden interface (Alt+Z) is no answer.
    local listed
    for _, name in ipairs(e.UISpecialFrames) do listed = listed or name == "NoRushFlowDialogEscape" end
    assert(listed)
    show("A", "four", nil, 4)
    local escape = e.NoRushFlowDialogEscape
    escape.scripts.OnHide(escape)
    said() assert(frame:IsShown())
    escape:Hide()
    if frame:IsShown() then escape.scripts.OnHide(escape) end -- the model does not run OnHide itself
    said("A no 4 clicked")
    assert(not frame:IsShown()) later()
    -- An answer that asks the next question itself.
    e.StaticPopupDialogs.A.OnAccept = function() show("B", "five", nil, 5) end
    show("A", "six")
    frame.accept.scripts.OnClick(frame.accept) later()
    assert(frame:IsShown() and frame.text:GetText() == "B five")
    frame.cancel.scripts.OnClick(frame.cancel) said("B no 5 clicked") later()
    e.UnitIsDeadOrGhost = function() return true end
    assert(not show("DEAD", "x") and not frame:IsShown())
    assert(#shared == 0)
end

-- Spieltest of 28.12.2026: the client blocked Reload() although the player clicked "Reload UI" in a window of its own, and typing /reload is
-- not wanted either. Without traces of ours in Blizzard's frames nothing reloads. Otherwise one button of Blizzard's secure template.
for _, case in ipairs({"clean", "traced", "unknown"}) do
    local w = start()
    local e, NRF, UI = w.env, w.project, w.spaces.UI
    local reloads, selected, timers, lines, active, combat = 0, 0, {}, {}, 4, false
    e.ReloadUI = function() reloads = reloads + 1 end
    e.InCombatLockdown = function() return combat end
    local create, given = e.CreateFrame, {}
    e.CreateFrame = function(kind, name, parent, template, ...)
        local f = create(kind, name, parent, template, ...)
        if name == "NoRushFlowReloadButton" then
            given.template = template
            rawset(f, "SetAttribute", function(_, key, value) given[key] = value end)
        end
        return f
    end
    e.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    e.C_EditMode.GetLayouts = function() return {activeLayout = active, layouts = {{layoutName = "Other", systems = {}}, {layoutName = "NoRushFlow", systems = {}}}} end
    e.C_EditMode.SetActiveLayout = function(index) selected, active = selected + 1, index end
    e.Enum.EditModePresetLayoutsMeta = {NumValues = 2}
    e.EditModeManagerFrame = e.EditModeManagerFrame or w.frame and w.frame() or {IsForbidden = function() return false end}
    e.EditModeManagerFrame.layoutInfo = {}
    e.issecurevariable = case ~= "unknown" and function(frame, key)
        assert(type(frame) == "table" and type(key) == "string")
        -- The button of another add-on is no reason, neither is what was there before.
        if key == "layoutInfo" and case == "traced" and selected > 0 then return false, "NoRushFlow" end
        return true
    end or nil
    UI.Message = function(text) lines[#lines + 1] = text end
    if UI.welcome then UI.welcome:Hide() end
    local function later() for _ = 1, 20 do local fn = table.remove(timers, 1) if fn then fn() end end end
    later() active = 3
    UI.RestoreEditLayout() later()
    local frame = assert(e.NoRushFlowDialog, "the layout question")
    assert(frame:IsShown() and frame.cancel:IsShown() and not frame.text:GetText():find("reload", 1, true), frame.text:GetText())
    lines = {}
    frame.accept.scripts.OnClick(frame.accept) later()
    assert(selected == 1 and active == 4 and reloads == 0 and not frame:IsShown())
    local ask = e.NoRushFlowReload
    if case == "clean" then
        assert(not (ask and ask:IsShown()) and #lines == 1 and lines[1]:find("active", 1, true), "clean: no reload, one line")
    else
        assert(ask and ask:IsShown() and #lines == 0, case .. ": the button is offered")
        local b = ask.reload
        assert(given.template == "SecureActionButtonTemplate" and given.type == "macro" and given.macrotext == "/reload" and given.useOnKeyDown == false)
        assert(not (b.scripts and b.scripts.OnClick), "nothing of ours runs in the secure click")
        -- Combat: away before the fight, back after it.
        do
            w.fire("PLAYER_REGEN_DISABLED") assert(not ask:IsShown(), "hidden before the fight")
            combat = true NRF.AskReload() assert(not ask:IsShown(), "not shown in combat")
            combat = false w.fire("PLAYER_REGEN_ENABLED") assert(ask:IsShown(), "back after the fight")
            -- The client refuses this way as well: the chat names the command, once.
            lines = {} w.fire("ADDON_ACTION_BLOCKED", "Other", "Reload()") assert(#lines == 0 and ask:IsShown())
            w.fire("ADDON_ACTION_BLOCKED", "NoRushFlow", "Reload()")
            local named = 0 for _, line in ipairs(lines) do if line:find("/reload", 1, true) then named = named + 1 end end -- the bag's own trace also writes a line
            assert(named == 1 and not ask:IsShown(), table.concat(lines, " // "))
            NRF.AskReload() assert(ask:IsShown())
        end
        ask.later.scripts.OnClick(ask.later) assert(not ask:IsShown() and reloads == 0)
        w.fire("PLAYER_REGEN_ENABLED") assert(not ask:IsShown(), "Later is Later")
    end
end

-- Astra review R6: neither the layout question nor the reload it leads to belongs in an instance, whenever it is entered. Outside it is
-- asked again, once, and only while the layout is still the active one.
for _, when in ipairs({"outside", "before the answer", "after the answer", "offered", "in a fight", "changed inside"}) do
    local case = "traced"
    local w = start()
    local e, NRF, UI = w.env, w.project, w.spaces.UI
    local reloads, selected, timers, lines, active, combat = 0, 0, {}, {}, 4, false
    e.ReloadUI = function() reloads = reloads + 1 end
    e.InCombatLockdown = function() return combat end
    local create, given = e.CreateFrame, {}
    e.CreateFrame = function(kind, name, parent, template, ...)
        local f = create(kind, name, parent, template, ...)
        if name == "NoRushFlowReloadButton" then
            given.template = template
            rawset(f, "SetAttribute", function(_, key, value) given[key] = value end)
        end
        return f
    end
    e.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    e.C_EditMode.GetLayouts = function() return {activeLayout = active, layouts = {{layoutName = "Other", systems = {}}, {layoutName = "NoRushFlow", systems = {}}}} end
    e.C_EditMode.SetActiveLayout = function(index) selected, active = selected + 1, index end
    e.Enum.EditModePresetLayoutsMeta = {NumValues = 2}
    e.EditModeManagerFrame = e.EditModeManagerFrame or w.frame and w.frame() or {IsForbidden = function() return false end}
    e.EditModeManagerFrame.layoutInfo = {}
    e.issecurevariable = case ~= "unknown" and function(frame, key)
        assert(type(frame) == "table" and type(key) == "string")
        -- The button of another add-on is no reason, neither is what was there before.
        if key == "layoutInfo" and case == "traced" and selected > 0 then return false, "NoRushFlow" end
        return true
    end or nil
    UI.Message = function(text) lines[#lines + 1] = text end
    if UI.welcome then UI.welcome:Hide() end
    local function later() for _ = 1, 20 do local fn = table.remove(timers, 1) if fn then fn() end end end
    later() active = 3
    UI.RestoreEditLayout() later()
    local frame = assert(e.NoRushFlowDialog, "the layout question")
    assert(frame:IsShown() and frame.cancel:IsShown() and not frame.text:GetText():find("reload", 1, true), frame.text:GetText())
    local inside = when == "before the answer"
    e.IsInInstance = function() return inside end
    local function offered() local ask = e.NoRushFlowReload return ask ~= nil and ask:IsShown() end
    frame.accept.scripts.OnClick(frame.accept)
    if when == "before the answer" then
        later() assert(selected == 0 and not offered() and not frame:IsShown(), "the layout is loaded in the instance")
        inside = false w.fire("PLAYER_ENTERING_WORLD") later()
        assert(frame:IsShown() and selected == 0, "the question does not come back outside")
        frame.accept.scripts.OnClick(frame.accept) later() assert(selected == 1 and offered())
    elseif when == "outside" then later() assert(offered(), "control")
    else
        if when == "after the answer" or when == "changed inside" then inside = true later()
        else
            later() assert(offered())
            if when == "in a fight" then w.fire("PLAYER_REGEN_DISABLED") combat = true end
            inside = true w.fire("PLAYER_ENTERING_WORLD")
            if when == "in a fight" then combat = false w.fire("PLAYER_REGEN_ENABLED") end
        end
        assert(selected == 1 and not offered(), when .. ": offered in the instance")
        if when == "changed inside" then active = 3 end
        inside = false w.fire("PLAYER_ENTERING_WORLD")
        assert(offered() == (when ~= "changed inside"), when .. ": outside")
        -- Other requests are not held back by it.
        inside = true NRF.AskReload() assert(offered())
    end
    assert(reloads == 0)
end

-- No Retail module reloads, or opens Blizzard's shared dialogs directly.
local toc = assert(io.open("NoRushFlow.toc", "rb")):read("*a")
for path in toc:gmatch("[^\r\n]+%.lua") do
    path = path:gsub("\\", "/")
    local text = assert(io.open(path, "rb")):read("*a")
    if path:find("^Retail/") or text:find('Register("Both"', 1, true) then
        local free = text:gsub("if not RETAIL then[^\n]*\n[^\n]*\n[^\n]*ReloadUI%(%)[^\n]*\n%s*end\n", "") -- the menu link of Forever
        for line in free:gmatch("[^\r\n]+") do
            if not line:find("^%s*%-%-") and (line:find("ReloadUI", 1, true) or line:find("C_UI.Reload", 1, true)
                or line:lower():find("consoleexec", 1, true)) then error(path .. " reloads: " .. line) end
        end
        for line in text:gmatch("[^\r\n]+") do
            if line:find("StaticPopup_Show(", 1, true) and not line:find("^%s*%-%-") then error(path .. ": " .. line) end
            if line:find("StaticPopup_Show", 1, true) and not line:find("Project.ShowDialog or StaticPopup_Show", 1, true)
                and not line:find("^%s*%-%-") and not line:find("not StaticPopup_Show", 1, true) and not line:find("type(StaticPopup_Show)", 1, true) then
                error(path .. ": " .. line)
            end
        end
    end
end
print("Retail dialog: guild control stays clean, answers, queue, escape OK")
