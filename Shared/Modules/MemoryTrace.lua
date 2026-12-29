local addonName, Project = ...
-- Diagnosis for zentrale #13: the memory of NoRushFlow over up to 15 minutes. Off until /nrfmem start.
-- One reading every 10 seconds into arrays that are filled in advance; no garbage collection is ever forced,
-- nothing is saved. Texts are only built for the report.
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end

Project.Register("Both", "NRF", function(...)
local _, NRF = ...
local EVERY, SECTION = 10, 18 -- seconds per reading, readings per section (3 minutes)
local LIMIT = 15 * 60 / EVERY + 1
local seconds, size, fight, count = {}, {}, {}, 0
local started, ticker

local function read()
    if count >= LIMIT then return end
    UpdateAddOnMemoryUsage()
    local value = GetAddOnMemoryUsage(addonName)
    if issecretvalue and issecretvalue(value) or type(value) ~= "number" then return false end
    count = count + 1
    seconds[count], size[count], fight[count] = GetTime() - started, value, InCombatLockdown() and true or false
    return true
end

local Memory = {}
NRF.MemoryTrace = Memory
function Memory.Running() return ticker ~= nil end
function Memory.Stop()
    if not ticker then return end
    ticker:Cancel()
    ticker = nil
    NRF.Message(tr("Speichermessung beendet. Bericht mit /nrfmem.", "Memory recording finished. Report with /nrfmem."))
end
local function tick()
    local ok, fine = pcall(read)
    if not ok or fine == false or count >= LIMIT then Memory.Stop() end
end
function Memory.Start()
    if ticker then ticker:Cancel() ticker = nil end
    for i = 1, LIMIT do seconds[i], size[i], fight[i] = 0, 0, false end
    count, started = 0, GetTime()
    local ok, fine = pcall(read)
    if not ok or not fine then
        NRF.Message(tr("Speicherwert nicht lesbar.", "The memory value cannot be read."))
        return
    end
    ticker = C_Timer.NewTicker(EVERY, tick)
    NRF.Message(tr("Speichermessung läuft: alle 10 Sekunden, höchstens 15 Minuten. Bericht mit /nrfmem.",
        "Memory recording is running: every 10 seconds, for up to 15 minutes. Report with /nrfmem."))
end

-- A low point is a reading below the one before that the next reading does not undercut: what stayed after the
-- client cleaned up by itself. Their slope tells growth from the normal up and down.
local function lows()
    local found = {}
    for i = 2, count - 1 do
        if size[i] < size[i - 1] and size[i] <= size[i + 1] then found[#found + 1] = i end
    end
    return found
end
local function slope(points)
    local n, sx, sy, sxx, sxy = #points, 0, 0, 0, 0
    for _, i in ipairs(points) do
        local x, y = seconds[i] / 60, size[i]
        sx, sy, sxx, sxy = sx + x, sy + y, sxx + x * x, sxy + x * y
    end
    local below = n * sxx - sx * sx
    return below > 0 and (n * sxy - sx * sy) / below or 0
end

function Memory.Report()
    if count == 0 then return end
    local out = {Project.ReportHead()}
    for from = 1, count, SECTION do
        local to = math.min(count, from + SECTION - 1)
        local low, high, combat = size[from], size[from], false
        for i = from, to do
            low, high = math.min(low, size[i]), math.max(high, size[i])
            combat = combat or fight[i]
        end
        out[#out + 1] = tr("Abschnitt %d (%s bis %s): Tiefpunkt %.2f MB, Spitze %.2f MB, Kampf: %s",
            "Section %d (%s to %s): low %.2f MB, peak %.2f MB, combat: %s"):format((from - 1) / SECTION + 1,
            Memory.Clock(seconds[from]), Memory.Clock(seconds[to]), low / 1024, high / 1024,
            combat and tr("ja", "yes") or tr("nein", "no"))
    end
    local points = lows()
    out[#out + 1] = #points >= 3 and tr("Trend der Tiefpunkte: %+.1f KB pro Minute (%d Tiefpunkte)",
        "Trend of the low points: %+.1f KB per minute (%d low points)"):format(slope(points), #points)
        or tr("Trend der Tiefpunkte: zu wenige für eine Aussage (%d)", "Trend of the low points: too few to tell (%d)"):format(#points)
    -- How fast memory is used up between two clean-ups, apart for quiet and combat.
    local grown, time = {[true] = 0, [false] = 0}, {[true] = 0, [false] = 0}
    for i = 2, count do
        local by = size[i] - size[i - 1]
        if by >= 0 and fight[i] == fight[i - 1] then
            grown[fight[i]] = grown[fight[i]] + by
            time[fight[i]] = time[fight[i]] + seconds[i] - seconds[i - 1]
        end
    end
    local function rate(combat) return time[combat] > 0 and ("%.1f KB/s"):format(grown[combat] / time[combat]) or "-" end
    out[#out + 1] = tr("Anstieg zwischen den Tiefpunkten: %s ohne Kampf, %s im Kampf",
        "Growth between the low points: %s out of combat, %s in combat"):format(rate(false), rate(true))
    out[#out + 1] = ""
    out[#out + 1] = tr("Messpunkte (Zeit, MB, * = im Kampf):", "Readings (time, MB, * = in combat):")
    local row = {}
    for i = 1, count do
        row[#row + 1] = ("%s %.2f%s"):format(Memory.Clock(seconds[i]), size[i] / 1024, fight[i] and "*" or "")
        if #row == 6 or i == count then
            out[#out + 1] = table.concat(row, "  ")
            row = {}
        end
    end
    return table.concat(out, "\n")
end
function Memory.Clock(value)
    value = math.floor(value + .5)
    return ("%d:%02d"):format(math.floor(value / 60), value % 60)
end

SLASH_NRFMEM1 = "/nrfmem"
SlashCmdList.NRFMEM = function(input)
    input = (input or ""):lower():match("^%s*(.-)%s*$")
    if input == "start" then return Memory.Start() end
    if input == "stop" then return Memory.Stop() end
    local text = Memory.Report()
    if text then
        Project.ShowReport(tr("Speicherverlauf von NoRushFlow", "Memory of NoRushFlow over time"), text)
    else
        NRF.Message(tr("Noch keine Speichermessung. Start mit /nrfmem start, Ende mit /nrfmem stop.",
            "No memory recording yet. Start with /nrfmem start, end with /nrfmem stop."))
    end
end
end)
