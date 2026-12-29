local addonName, Project = ...
-- Diagnosis for zentrale #28: which quest step was running when the client blocked an addon.
-- Only listens. The last 20 quest, gossip and combat events stay in memory (never saved), Zygor is only read,
-- no function is hooked. The client sends ADDON_ACTION_BLOCKED while the blocked call is still running, so the
-- call stack of that moment names the place. Quest numbers and file lines only, no names and no quest texts.
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

-- A plain window with selectable text, shared by the reports.
function Project.ShowReport(title, text)
    local NRF = Project.NRF
    local f = Project.reportWindow
    if not f then
        local style = (Project.client == "Forever" and Project.NativeMenu or Project.AuroraMenu)(NRF.Style)
        f = CreateFrame("Frame", "NoRushFlowReport", UIParent, "BackdropTemplate")
        f:SetSize(620, 420)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        style.Window(f, 40)
        f.title = style.Text(f, "heading")
        f.title:SetPoint("TOPLEFT", 16, -14)
        f.hint = style.Text(f, "small", style.Color.muted)
        f.hint:SetPoint("BOTTOMLEFT", 16, 12)
        f.hint:SetText(tr("Strg+C kopiert den markierten Text.", "Ctrl+C copies the selected text."))
        local close = style.Close(CreateFrame("Button", nil, f, "UIPanelCloseButton"))
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", -5, -5)
        close:SetScript("OnClick", function() f:Hide() end)
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 16, -44)
        scroll:SetPoint("BOTTOMRIGHT", -34, 34)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetWidth(560)
        box:SetAutoFocus(false)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.source) self:HighlightText() end end)
        scroll:SetScrollChild(box)
        f.box = box
        Project.reportWindow = f
    end
    f.source = text
    f.title:SetText(title)
    f.box:SetText(text)
    f:Show()
    f.box:SetFocus()
    f.box:HighlightText()
end

-- First line of every report: addon build and client.
function Project.ReportHead()
    local version, build = GetBuildInfo()
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local own = meta and meta(addonName, "Version")
    return ("NoRushFlow %s · %s %s.%s"):format(tostring(own or "?"), tostring(Project.client), tostring(version), tostring(build))
end

Project.Register("Both", "NRF", function(...)
local _, NRF = ...
Project.NRF = NRF
local SIZE, KEEP = 20, 3
local EVENTS = {
    QUEST_GREETING = true, QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true, QUEST_FINISHED = true,
    QUEST_ACCEPTED = true, QUEST_TURNED_IN = true, QUEST_REMOVED = true, QUEST_AUTOCOMPLETE = true,
    QUEST_ITEM_UPDATE = true, GOSSIP_SHOW = true, GOSSIP_CLOSED = true, GOSSIP_CONFIRM = true,
    PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, PLAYER_EQUIPMENT_CHANGED = true,
    USER_WAYPOINT_UPDATED = true, SUPER_TRACKING_CHANGED = true, PLAYER_CHOICE_UPDATE = true,
    ADDON_ACTION_BLOCKED = true, ADDON_ACTION_FORBIDDEN = true, MACRO_ACTION_BLOCKED = true,
}
local ASKS_QUEST = {QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true}
local HAS_NUMBER = {QUEST_ACCEPTED = true, QUEST_TURNED_IN = true, QUEST_REMOVED = true, QUEST_AUTOCOMPLETE = true,
    PLAYER_EQUIPMENT_CHANGED = true}

local ring, at, count = {}, 0, 0
for i = 1, SIZE do ring[i] = {time = 0, name = "", detail = false, combat = false} end
local blocks, waiting, told = {}, nil, false
local lastStep

local function public(value) return not (issecretvalue and issecretvalue(value)) end
local function add(name, detail)
    at = at % SIZE + 1
    count = math.min(SIZE, count + 1)
    local entry = ring[at]
    entry.time, entry.name, entry.detail = GetTime(), name, detail or false
    entry.combat = InCombatLockdown() and true or false
end

local function readStep()
    local step = type(ZGV) == "table" and ZGV.CurrentStep
    local number = type(step) == "table" and step.num
    return public(number) and type(number) == "number" and number or nil
end
-- Zygor moves on shortly after a quest event; its step is compared then instead of hooking Zygor.
local function checkStep()
    local ok, step = pcall(readStep)
    step = ok and step or nil
    if step ~= lastStep then
        add("Zygor", tostring(lastStep or "-") .. " > " .. tostring(step or "-"))
        lastStep = step
    end
end
local soon, late
local function checkSoon() soon = nil checkStep() end
local function checkLate() late = nil checkStep() end

local function lines(into)
    for i = count - 1, 0, -1 do
        local entry = ring[(at - 1 - i) % SIZE + 1]
        into[#into + 1] = {time = entry.time, combat = entry.combat,
            text = entry.name .. (entry.detail and " " .. entry.detail or "")}
    end
    return into
end

-- File lines only: the text of loaded snippets can be anything.
local function cleanStack(text)
    if not public(text) or type(text) ~= "string" then return "-" end
    return (text:gsub('%[string ".-"%]', "[string]"):gsub("%[string '.-'%]", "[string]"):sub(1, 1500))
end

local function blocked(event, who, what, stack)
    who = public(who) and type(who) == "string" and who or "?"
    what = public(what) and type(what) == "string" and what or "?"
    add(event, who .. ": " .. what)
    if waiting then return end -- a burst belongs to one report
    waiting = {time = GetTime(), who = who, what = what, combat = InCombatLockdown() and true or false,
        stack = cleanStack(stack)}
    C_Timer.After(3, function()
        local block = waiting
        waiting = nil
        block.events = lines({})
        if #blocks == KEEP then table.remove(blocks, 1) end
        blocks[#blocks + 1] = block
        if not told then
            told = true
            NRF.Message(tr("Blockierte Aktion aufgezeichnet. Bericht mit /nrfquest.", "Blocked action recorded. Report with /nrfquest."))
        end
    end)
end

local frame = CreateFrame("Frame")
for event in pairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, first, second)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        return blocked(event, first, second, debugstack and debugstack(2, 14, 0))
    elseif event == "MACRO_ACTION_BLOCKED" then
        return blocked(event, "-", first, debugstack and debugstack(2, 14, 0))
    end
    local detail
    if ASKS_QUEST[event] and GetQuestID then
        local ok, id = pcall(GetQuestID)
        detail = ok and public(id) and type(id) == "number" and tostring(id) or nil
    elseif HAS_NUMBER[event] and public(first) and type(first) == "number" then
        detail = tostring(first)
    end
    if ring[at] and ring[at].name == event and ring[at].detail == (detail or false) and GetTime() - ring[at].time < 1 then return end
    checkStep()
    add(event, detail)
    if not soon then soon = true C_Timer.After(.2, checkSoon) end
    if not late then late = true C_Timer.After(1.5, checkLate) end
end)

local function flags()
    local profile = type(ZGV) == "table" and type(ZGV.db) == "table" and ZGV.db.profile
    if type(profile) ~= "table" then return "Zygor: -" end
    local list = {}
    for _, key in ipairs({"autoacceptturnin", "autoacceptturninall", "autoturnin", "questitemselector", "autoselectitem", "enable_actionbar"}) do
        list[#list + 1] = key .. "=" .. (profile[key] and "1" or "0")
    end
    return "Zygor: " .. table.concat(list, " ")
end

local Trace = {}
NRF.QuestTrace = Trace
function Trace.Report()
    local out = {Project.ReportHead()}
    local ok, text = pcall(flags)
    out[#out + 1] = ok and text or "Zygor: ?"
    local function list(events, zero)
        for _, entry in ipairs(events) do
            out[#out + 1] = ("%+8.2f%s %s"):format(entry.time - zero, entry.combat and " *" or "  ", entry.text)
        end
    end
    if #blocks == 0 then out[#out + 1] = tr("Keine blockierte Aktion seit dem Einloggen.", "No blocked action since login.") end
    for i, block in ipairs(blocks) do
        out[#out + 1] = ""
        out[#out + 1] = tr("Blockierte Aktion %d:", "Blocked action %d:"):format(i) .. " " .. block.who .. ": " .. block.what .. (block.combat and " *" or "")
        out[#out + 1] = block.stack
        list(block.events, block.time)
    end
    out[#out + 1] = ""
    out[#out + 1] = tr("Letzte Ereignisse (Sekunden, * = im Kampf):", "Latest events (seconds, * = in combat):")
    list(lines({}), GetTime())
    return table.concat(out, "\n")
end

SLASH_NRFQUEST1 = "/nrfquest"
SlashCmdList.NRFQUEST = function()
    Project.ShowReport(tr("Questereignisse und blockierte Aktionen", "Quest events and blocked actions"), Trace.Report())
end
end)
