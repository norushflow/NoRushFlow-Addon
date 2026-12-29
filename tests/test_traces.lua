-- Zentrale #28 and #13: the quest event recorder and the memory recorder. Both only read.
if jit then jit.off() end -- compiled traces would count as memory
local secret = {}
for _, client in ipairs({"Retail", "Forever"}) do
local function start()
    local env = {now = 100, combat = false, timers = {}, said = {}, frames = {}, collected = 0}
    local function widget()
        local w = {scripts = {}, events = {}}
        function w:SetScript(name, fn) self.scripts[name] = fn end
        function w:RegisterEvent(name) self.events[name] = true end
        function w:SetText(text) self.text = text end
        return setmetatable(w, {__index = function(_, key)
            if type(key) == "string" and key:match("^%u") then return function() end end
        end})
    end
    local style = {Color = {}, Text = widget, Window = function() end, Close = function(b) return b end}
    local g = setmetatable({
        GetLocale = function() return "enUS" end,
        GetTime = function() return env.now end,
        InCombatLockdown = function() return env.combat end,
        issecretvalue = function(v) return v == secret end,
        CreateFrame = function() local w = widget() env.frames[#env.frames + 1] = w return w end,
        UIParent = widget(),
        GetBuildInfo = function() return "12.1.7", "71586" end,
        C_AddOns = {GetAddOnMetadata = function() return "1.5.0-test" end},
        SlashCmdList = {},
        debugstack = function() return '[C]: ?\nInterface/AddOns/ZygorGuidesViewer/Goal.lua:12: in function <x>\n[string "/say Somebody"]:1: in main chunk' end,
        GetQuestID = function() return 4711 end,
        collectgarbage = function() env.collected = env.collected + 1 end,
        C_Timer = {
            After = function(delay, fn) env.timers[#env.timers + 1] = {at = env.now + delay, fn = fn} end,
            NewTicker = function(every, fn)
                local t = {every = every, fn = fn, Cancel = function(self) self.dead = true end}
                env.ticker = t
                return t
            end,
        },
    }, {__index = _G})
    g._G = g
    env.g = g
    env.nrf = {Style = style, Message = function(text) env.said[#env.said + 1] = text end}
    env.project = {client = client, Inline = function(_, en) return en end,
        AuroraMenu = function(s) return s end, NativeMenu = function(s) return s end,
        Register = function(target, component, load) assert(target == "Both" and component == "NRF") load("NoRushFlow", env.nrf) end}
    for _, file in ipairs({"QuestTrace", "MemoryTrace"}) do
        local path = "Shared/Modules/" .. file .. ".lua"
        setfenv(assert(loadfile(path)), g)("NoRushFlow", env.project)
    end
    function env.pass(seconds)
        env.now = env.now + seconds
        local due = env.timers
        env.timers = {}
        for _, t in ipairs(due) do if t.at <= env.now then t.fn() else env.timers[#env.timers + 1] = t end end
    end
    function env.fire(event, ...)
        assert(env.frames[1].events[event], event .. " not registered")
        env.frames[1].scripts.OnEvent(env.frames[1], event, ...)
    end
    return env
end

-- Quest events, Zygor's step change and the blocked call with its stack.
local e = start()
assert(not e.project.reportWindow and #e.frames == 1, "nothing is built before the report is opened")
e.g.ZGV = setmetatable({CurrentStep = {num = 7}, db = {profile = {autoacceptturnin = true}}},
    {__newindex = function() error("Zygor must not be changed") end})
e.fire("QUEST_COMPLETE")
e.pass(1)
e.combat = true
e.fire("ADDON_ACTION_BLOCKED", "ZygorGuidesViewer", "UNKNOWN()")
e.fire("ADDON_ACTION_BLOCKED", "ZygorGuidesViewer", "UNKNOWN()")
e.combat = false
e.fire("QUEST_TURNED_IN", 4711, 100, 5)
e.g.ZGV.CurrentStep.num = 8
e.pass(1)
e.pass(3)
assert(#e.said == 1 and e.said[1]:find("/nrfquest", 1, true))
for i = 1, 60 do e.fire("QUEST_REMOVED", i) e.pass(2) end
local text = e.nrf.QuestTrace.Report()
assert(text:find("Blocked action 1: ZygorGuidesViewer: UNKNOWN() *", 1, true) and not text:find("Blocked action 2", 1, true), text)
assert(text:find("Goal.lua:12", 1, true) and not text:find("Somebody", 1, true), "file lines stay, snippet text does not")
assert(text:find("QUEST_COMPLETE 4711", 1, true) and text:find("QUEST_TURNED_IN 4711", 1, true), "kept although 60 events followed")
assert(text:find("Zygor 7 > 8", 1, true) and text:find("autoacceptturnin=1", 1, true) and text:find("autoturnin=0", 1, true))
assert(select(2, text:gsub("QUEST_REMOVED", "")) == 20, "the ring holds 20 events")
for _ = 1, 5 do e.fire("ADDON_ACTION_FORBIDDEN", "Other", secret) e.pass(4) end
text = e.nrf.QuestTrace.Report()
assert(text:find("Blocked action 3", 1, true) and not text:find("Blocked action 4", 1, true) and #e.said == 1)
e.fire("QUEST_ACCEPTED", secret)
e.g.SlashCmdList.NRFQUEST("")
assert(e.project.reportWindow.box.text == e.project.reportWindow.source and e.project.reportWindow.source:find("Other: ?", 1, true))
e.g.ZGV = nil
assert(e.nrf.QuestTrace.Report():find("Zygor: -", 1, true))

-- Memory: off by default, 91 readings at most, saw tooth with a rising floor.
local m = start()
local memory, value, updates = m.nrf.MemoryTrace, 10000, 0
m.g.UpdateAddOnMemoryUsage = function() updates = updates + 1 end
m.g.GetAddOnMemoryUsage = function(name) assert(name == "NoRushFlow") return value end
assert(not m.ticker and not memory.Running() and not memory.Report() and updates == 0)
m.g.SlashCmdList.NRFMEM("")
assert(m.said[1]:find("start", 1, true) and not m.ticker)
m.g.SlashCmdList.NRFMEM(" START ")
assert(memory.Running() and m.ticker.every == 10 and updates == 1)
local n = 0
while memory.Running() do
    n = n + 1
    assert(n < 200, "the recording must end by itself")
    m.now = m.now + 10
    m.combat = n >= 18 and n < 36
    value = 10000 + n * 10 + (n % 6) * (m.combat and 600 or 300)
    m.ticker.fn()
end
assert(n == 90 and updates == 91 and m.ticker.dead and m.collected == 0)
m.ticker.fn()
assert(updates == 91, "no reading beyond the limit")
text = memory.Report()
assert(text:find("Section 1 (0:00 to 2:50)", 1, true) and text:find("Section 6 (15:00 to 15:00)", 1, true), text)
assert(text:find("Section 1[^\n]*combat: no") and text:find("Section 2[^\n]*combat: yes"))
assert(text:find("Trend of the low points: +60.0 KB per minute", 1, true), text)
assert(text:find("31.0 KB/s out of combat, 61.0 KB/s in combat", 1, true), text)
m.g.SlashCmdList.NRFMEM("start")
m.g.SlashCmdList.NRFMEM("stop")
assert(not memory.Running() and memory.Report():find("too few", 1, true))
m.g.SlashCmdList.NRFMEM("")
assert(m.project.reportWindow.source == memory.Report())
m.g.GetAddOnMemoryUsage = function() return secret end
m.g.SlashCmdList.NRFMEM("start")
assert(not memory.Running() and not memory.Report())
-- A reading itself leaves nothing behind.
local quiet = start()
quiet.g.UpdateAddOnMemoryUsage = function() end
quiet.g.GetAddOnMemoryUsage = function() return 5000 end
quiet.nrf.MemoryTrace.Start()
collectgarbage() collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 80 do quiet.now = quiet.now + 10 quiet.ticker.fn() end
local used = collectgarbage("count") - before
collectgarbage("restart")
assert(used < 2, "80 readings used " .. used .. " KB")
end
print("test_traces: ok")
