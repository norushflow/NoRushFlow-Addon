-- The guided setup of both clients (zentrale #80, 28.12.2026): five pages, one main action each, nothing runs without a click.
-- First the results of the bars, then the order of the steps (S.Flow, no frames), then the window (S.Show). What only one client
-- has, its layout, its preset, its way to reload, stays in its Welcome.lua and comes in as `client`.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local S = {}
Project.SetupSteps = S
local function tr(german, english) return GetLocale() == "deDE" and german or Project.Inline(german, english) end

-- What the setup did with bars 1 to 3 (KeypadSetup.lua).
local BARS = {
    filled = {"Leisten 1 bis 3 sind belegt. „Rückgängig“ im Keypad holt den Stand davor zurück.",
        "Bars 1 to 3 are filled. \"Undo\" in the keypad brings back the bars from before."},
    later = {"Die Leisten 1 bis 3 werden nach dem Kampf belegt.", "Bars 1 to 3 are filled after combat."},
    failed = {"Die Leisten 1 bis 3 konnten nicht vollständig belegt werden. Bitte im Keypad auf „Automatisch“ klicken.",
        "Bars 1 to 3 could not be filled completely. Please click \"Automatic\" in the keypad."},
    off = {"Die Aktionsleisten sind in NoRushFlow ausgeschaltet. Einschalten: /nrf, dann /reload.",
        "The action bars are switched off in NoRushFlow. Switch them on: /nrf, then /reload."},
    stopped = {"Das Belegen wurde abgebrochen.", "Filling the bars was cancelled."},
}
BARS.partly = BARS.failed
function S.Result(result, why)
    -- Hidden bars: "Automatic" is no way out there, the reason names the one that is.
    if result == "failed" and why == "bars" then return NRF.Bars.Keypad.Label(why) end
    local text = BARS[result]
    return text and tr(text[1], text[2]) or nil
end
function S.Say(result, why)
    local text = S.Result(result, why)
    if text then print("NoRushFlow: "..text) end
end

-- The guided setup (zentrale #80, 28.12.2026): which page is open, what is done and what waits. No frames, no texts.
-- `store` is the saved table of the character, `actions[step](finish, all)` does the work of a page and calls finish(ok, result),
-- (ok == nil: a fight came in between, the step starts again after it), `combat()` says whether the game allows nothing now, `changed()` repaints. Nothing runs without Run or All.
-- A result {bars = "later"} is a promise, not an end: the setup is complete only once flow.Settle has heard what came of it. `waiting()` says
-- whether somebody still works on it.
S.ORDER = {"welcome", "clear", "layout", "bars", "done"}
local FAST = {"layout", "bars"} -- "One Button Setup" never clears the bars
local function promised(entry) return type(entry) == "table" and entry.state == "done" and type(entry.result) == "table" and entry.result.bars == "later" end
-- The answer to a promise, with or without a window: kept in the saved steps of the character.
local function settle(store, step, ok, result)
    store.steps[step] = {state = ok and "done" or "failed", result = result}
    if not ok then store.complete, store.waits = nil, nil
    elseif store.waits then store.complete, store.waits = true, nil end
end
function S.Flow(store, actions, combat, changed, waiting)
    local flow, last = {}, #S.ORDER
    local index, queue, job = 1, nil, nil
    if type(store.steps) ~= "table" then store.steps = {} end
    local function settled(step)
        local entry = store.steps[step]
        return type(entry) == "table" and (entry.state == "done" or entry.state == "skipped")
    end
    local function set(step, state, result) store.steps[step] = {state = state, result = result} end
    local function paint() if changed then changed(flow) end end

    function flow.Step() return S.ORDER[index], index, last end
    function flow.State(step)
        local entry = store.steps[step]
        if type(entry) == "table" then return entry.state, entry.result end
    end
    function flow.Busy() return job ~= nil or queue ~= nil end
    function flow.Waiting() return job == nil and combat() == true end
    -- The first open page. Who has finished starts over; the bars and the layout themselves stay as they are.
    function flow.Open()
        if flow.Busy() then return flow.Step() end
        if store.complete then store.steps, store.complete = {}, nil end
        store.waits = nil
        for _, step in ipairs(S.ORDER) do -- Promised, but nobody is at it any more: open again.
            if promised(store.steps[step]) and waiting and not waiting() then store.steps[step] = nil end
        end
        index = last
        for i = 1, last - 1 do
            if not settled(S.ORDER[i]) then index = i break end
        end
        paint()
        return flow.Step()
    end
    function flow.CanBack() return index > 1 and not flow.Busy() end
    function flow.CanNext()
        return index < last and not flow.Busy() and (index == 1 or settled(S.ORDER[index]))
    end
    function flow.CanSkip() return index > 1 and index < last and not flow.Busy() and not settled(S.ORDER[index]) end
    function flow.CanRun() return actions[S.ORDER[index]] ~= nil and not flow.Busy() and combat() ~= true end
    local function go(to) index = to paint() return true end
    function flow.Back() return flow.CanBack() and go(index - 1) or false end
    function flow.Next()
        if not flow.CanNext() then return false end
        if index == 1 then set("welcome", "done") end
        return go(index + 1)
    end
    -- What failed keeps its name for the last page and is offered again by the next /nrf setup.
    function flow.Skip()
        if not flow.CanSkip() then return false end
        local step = S.ORDER[index]
        if flow.State(step) ~= "failed" then set(step, "skipped") end
        return go(index + 1)
    end

    -- Taken back: the page is open again.
    function flow.Reopen(step)
        if flow.Busy() then return end
        store.steps[step], store.complete, store.waits = nil, nil, nil
        paint()
    end

    local advance
    local function run(step, all)
        local mine = {}
        job = mine
        local function finish(ok, result)
            if job ~= mine then return end -- a second or late answer
            job = nil
            if ok == nil then
                queue = queue or {alone = true}
                table.insert(queue, 1, step)
                return advance()
            end
            set(step, ok and "done" or "failed", result)
            if queue then return advance() end
            paint()
        end
        paint()
        local ok, fault = pcall(actions[step], finish, all)
        if not ok then finish(false, "error") end
        return ok, fault
    end
    function flow.Run()
        if not flow.CanRun() then return false end
        return run(S.ORDER[index])
    end
    -- One click for everything. In combat it stops between two steps and goes on afterwards (flow.Resume).
    function advance()
        if job or not queue then return end
        if combat() == true then return paint() end
        local step = table.remove(queue, 1)
        local alone = queue.alone
        if step then return run(step, not alone) end
        queue = nil
        if alone then return paint() end
        if not settled("clear") then set("clear", "skipped") end
        go(last)
    end
    function flow.All()
        if flow.Busy() or combat() == true then return false end
        set("welcome", "done")
        queue = {}
        for i, step in ipairs(FAST) do queue[i] = step end
        advance()
        return true
    end
    function flow.Resume()
        if queue and not job then advance() else paint() end
    end
    -- What was promised for later has happened.
    function flow.Settle(step, ok, result)
        settle(store, step, ok, result)
        paint()
    end
    -- The last page: closed or reloaded. With an open or failed step the next /nrf setup leads back to it.
    function flow.Finish()
        if index ~= last or flow.Busy() then return false end
        for i = 1, last - 1 do if not settled(S.ORDER[i]) then return true end end
        for i = 1, last - 1 do if promised(store.steps[S.ORDER[i]]) then store.waits = true return true end end
        store.complete = true
        return true
    end
    return flow
end

-- For work that goes on in a timer: an error there still ends the step, otherwise the window would wait for ever.
function S.Guard(work, failed)
    return function(...)
        local ok, fault = pcall(work, ...)
        if ok then return end
        local handler = type(geterrorhandler) == "function" and geterrorhandler()
        if type(handler) == "function" then pcall(handler, fault) end
        failed()
    end
end

-- The two steps that are the same in both clients. ------------------------------------------------------------------------------
local RETAIL = Project.client == "Retail"
-- The module behind the bars. "Off" is the choice of the player and stays. No choice yet: a click in the setup starts it, and that is saved,
-- so that it is there after the reload as well (Astra review F2).
local function off()
    local enabled = type(NRF.db) == "table" and NRF.db.enabled
    return type(enabled) == "table" and enabled.bars == false
end
local function start()
    if off() then return false end
    if InCombatLockdown() == true then return true end -- The next click of the page does it.
    local enabled = type(NRF.db) == "table" and NRF.db.enabled
    if type(NRF.loaded) == "table" and type(enabled) == "table" and not NRF.loaded.bars and NRF.LoadBars then
        enabled.bars = true
        NRF.LoadBars()
        NRF.loaded.bars = true
    end
    return true
end
local function clearing() return NRF.Bars and NRF.Bars.Clear end
local function flight() -- "done" or "later" (it follows by itself), nil where nothing belongs to the setup
    local mine = RETAIL and NRF.Bars and NRF.Bars.Flight and type(NRF.char) == "table" and NRF.char.flightBar
    if type(mine) ~= "table" or mine.off then return end
    return type(mine.left) == "table" and "later" or "done"
end
local function fill(finish)
    if not start() then return finish(false, {bars = "off"}) end
    local keypad = NRF.Bars and NRF.Bars.Keypad
    if not keypad or not keypad.RunSetup then return finish(false, {bars = "failed"}) end
    keypad.RunSetup(function(result, why)
        if not BARS[result] then result = "failed" end
        finish(result == "filled" or result == "later", S.Answer(result, why))
    end)
end
-- What is known about the bars now, as the result of the step.
function S.Answer(result, why)
    local keypad = NRF.Bars and NRF.Bars.Keypad
    local report = keypad and keypad.report
    local keys = result ~= "later" and type(report) == "table" and type(report.unbound) == "table" and #report.unbound > 0 and table.concat(report.unbound, ", ") or nil
    if result == "partly" then why = type(report) == "table" and report.why or nil elseif result ~= "failed" then why = nil end
    return {bars = result, why = why, keys = keys, flight = flight()}
end
-- The bars were promised for later, or tried again after the login. Now it is known, also where the window was never opened since.
local window
function S.Settle(result, why)
    local client = S.client
    local store = window and window.store or client and client.store()
    if type(store) ~= "table" then return end
    if type(store.steps) ~= "table" then store.steps = {} end
    local entry = store.steps.bars
    local said = type(entry) == "table" and entry.result
    if not promised(entry) and not (type(said) == "table" and said.bars == "failed" and result ~= "stopped") then return end
    if not BARS[result] then result = "failed" end
    local answer = S.Answer(result, why)
    answer.flight = answer.flight or said.flight
    if window then window.flow.Settle("bars", result == "filled", answer) else settle(store, "bars", result == "filled", answer) end
end

-- What the check after the reload has confirmed of the preset (Retail). Until then the page only promises that check.
function S.Preset(applied, all, notes)
    local store = window and window.store or S.client and S.client.store()
    local entry = type(store) == "table" and type(store.steps) == "table" and store.steps.layout
    local result = type(entry) == "table" and entry.result
    if type(result) ~= "table" or result.preset == nil then return end
    result.preset, result.of, result.notes = applied, all, notes
    if window and window:IsShown() then window.Paint() end
end

-- Bar 4 stays, with one exception (Retail/Modules/ActionBars/CallPet.lua).
local function bar4(german, english)
    if RETAIL and NRF.RotationStore.Class() == "HUNTER" then
        return tr("Leiste 4 bleibt, nur ein leerer oberster Platz bekommt „Tier rufen“.", "Bar 4 stays, only an empty top slot gets \"Call Pet\".")
    end
    return tr(german, english)
end

-- The window ---------------------------------------------------------------------------------------------------------------------
local WIDTH, HEIGHT, EDGE, HEAD, FOOT = 520, 450, 28, 58, 52
local INNER = WIDTH - 2 * EDGE
local GOLD, LIT, RULE = {.843, .725, .494, 1}, {.953, .812, .525, 1}, {.902, .839, .698, .12}
local MARK = "Interface\\AddOns\\NoRushFlow\\Forever\\Media\\LookDiamond.tga"
local COMMAND = {undo = function() return tr("/nrf bars flug zurück", "/nrf bars flight undo") end}

-- What a page says: rows of {kind, text}. Kinds: "text", "dot" (a point of a list), "off" (one that did not happen), "warn", "dim".
local pages = {}
local function presetRow(rows, w)
    rows[#rows+1] = {"check", tr("Mit Norushflow-Preset", "With the Norushflow preset"), "preset", w.preset}
    rows[#rows+1] = {"note", tr("Überschreibt WoW-Optionen, manche auch für andere Charaktere.", "Overwrites WoW options, some of them for other characters as well.")}
end
function pages.welcome(w, rows)
    rows.title = tr("Willkommen", "Welcome")
    rows[1] = {"text", tr("NoRushFlow richtet diesen Charakter Schritt für Schritt ein: Leisten leeren, Layout und Einstellungen, Leisten belegen.",
        "NoRushFlow sets up this character step by step: clear the bars, layout and settings, fill the bars.")}
    rows[2] = {"dot", bar4("Leiste 4 bleibt, außer du leerst sie in Schritt 2.", "Bar 4 stays, unless you clear it in step 2.")}
    rows[3] = {"dot", tr("Schließen geht jederzeit. Weiter mit /nrf setup.", "Close at any time. Continue with /nrf setup.")}
    rows[4] = {"text", RETAIL and tr("Oder alles auf einmal: Layout, Leisten 1 bis 3 und Flugleiste. Was dort liegt, wird ersetzt.",
        "Or everything at once: layout, bars 1 to 3 and skyriding bar. What is there gets replaced.")
        or tr("Oder alles auf einmal: Layout und Leisten 1 bis 3. Was dort liegt, wird ersetzt.",
        "Or everything at once: layout and bars 1 to 3. What is there gets replaced.")}
    presetRow(rows, w)
    rows.main = "One Button Setup"
    rows.sub = tr("Erledigt Schritt 3 und 4, danach bist du bei Schritt 5.", "Does steps 3 and 4 and takes you to step 5.")
    rows.run = w.flow.All
end
local function names(kept)
    local C, list = clearing(), {}
    for i, entry in ipairs(kept) do
        if i > 3 then list[#list+1] = "+"..#kept-3 break end
        list[#list+1] = C.Slot(entry.slot)..(entry.content and ": "..C.Name(entry.content) or "")
    end
    return table.concat(list, ", ")
end
function pages.clear(w, rows, state, result)
    local C = clearing()
    rows.title = tr("Leisten leeren · freiwillig", "Clear the bars · optional")
    rows[1] = {"text", tr("Nur nötig, wenn auf anderen Leisten noch Altes liegt. Leiste 1 bis 3 belegt Schritt 4 ohnehin neu.",
        "Only needed if old content is left on other bars. Step 4 fills bars 1 to 3 again anyway.")}
    rows[2] = {"dot", RETAIL and tr("Flugleiste, Makros, Gegenstände und Tasten bleiben.", "Skyriding bar, macros, items and keys stay.")
        or tr("Makros, Gegenstände und Tasten bleiben.", "Macros, items and keys stay.")}
    rows[3] = {"dot", tr("„Rückgängig“ legt alles Geleerte zurück.", "\"Undo\" puts everything cleared back.")}
    if off() then
        rows[#rows+1] = {"warn", S.Result("off")}
        rows.main = tr("Leisten leeren, außer Leiste 4", "Clear the bars, except bar 4")
        return
    end
    if state == "done" and C and C.CanUndo() then
        local left = C.Left()
        if #left > 0 then
            rows[#rows+1] = {"warn", tr("Noch nicht zurückgelegt: %s", "Not put back yet: %s"):format(names(left))}
        else rows[#rows+1] = {"done", tr("%d Plätze geleert.", "%d slots cleared."):format(tonumber(result) or 0)} end
        rows.main, rows.sub = tr("Rückgängig", "Undo"), tr("Legt die geleerten Plätze zurück.", "Puts the cleared slots back.")
        rows.run = function() -- Only what is really back opens the page again.
            local back = C.Undo()
            if C.CanUndo() and (not back or #C.Left() > 0) then w.Paint() else w.flow.Reopen("clear") end
        end
        return
    end
    rows[#rows+1] = {"check", tr("Leiste 4 auch leeren", "Clear bar 4 as well"), "four", w.four}
    local plan, why
    -- Always the bars of this moment. What WoW refused in the last click stays named.
    if C then plan, why = C.Look(w.four, state == "failed" and w.plan and w.plan.refused or nil) end
    w.plan = plan
    if plan and plan.locks > 0 then
        rows[#rows+1] = {"dot", tr("Gesperrte Plätze, die danach wieder frei sind: %d", "Locked slots that are free afterwards: %d"):format(plan.locks)}
    end
    local fixed, others = {}, {}
    for _, entry in ipairs(plan and plan.kept or {}) do
        local list = (entry.why == "locked" or entry.why == "unread") and others or fixed
        list[#list+1] = entry
    end
    if #fixed > 0 then
        rows[#rows+1] = {"warn", tr("Bleibt liegen, weil es sich nicht zurücklegen lässt: %s", "Stays, because it could not be put back: %s"):format(names(fixed))}
    end
    if #others > 0 then
        rows[#rows+1] = {"warn", tr("Bleibt liegen, gesperrt oder nicht lesbar: %s", "Stays, locked or not readable: %s"):format(names(others))}
    end
    if state == "failed" then
        rows[#rows+1] = {"warn", result == "named" and tr("Es wurde noch nichts geleert. Ein weiterer Klick leert den Rest.", "Nothing has been cleared yet. Another click clears the rest.")
            or result == "stale" and tr("Die Leisten haben sich gerade geändert. Bitte noch einmal klicken.", "The bars have just changed. Please click once more.")
            or result ~= "partly" and NRF.Bars.Keypad.Label(result)
            or tr("Nicht alles wurde geleert. „Rückgängig“ unter /nrf bars legt zurück, was fehlt.", "Not everything was cleared. \"Undo\" in /nrf bars puts back what is gone.")}
    elseif not plan and why and why ~= "combat" then
        rows[#rows+1] = {"warn", NRF.Bars.Keypad.Label(why)}
    end
    rows[#rows+1] = {"dim", tr("Alte oder fremde Makros löschst du getrennt davon: /macro, Reiter deines Charakters, „Aufräumen“.",
        "Old or foreign macros are deleted separately: /macro, the tab of your character, \"Cleanup\".")}
    local count = plan and #plan.list or 0
    rows.main = w.four and tr("Alle Leisten leeren, auch Leiste 4", "Clear all bars, bar 4 as well") or tr("Leisten leeren, außer Leiste 4", "Clear the bars, except bar 4")
    rows.sub = count > 0 and tr("%d belegte Plätze, auch auf ausgeblendeten Leisten", "%d filled slots, hidden bars included"):format(count)
        or plan and tr("Hier liegt nichts, was geleert werden kann.", "There is nothing to clear here.") or nil
    rows.run = plan and (count > 0 or #plan.free > 0) and w.flow.Run or nil
    if type(NRF.loaded) == "table" and not NRF.loaded.bars then rows.run = function() start() w.Paint() end end
end
function pages.layout(w, rows, state, result)
    rows.title = tr("Layout und Einstellungen", "Layout and settings")
    w.client.layoutRows(rows)
    rows[#rows+1] = {"dot", tr("Bitte vorher den Bearbeitungsmodus schließen.", "Please close Edit Mode first.")}
    presetRow(rows, w)
    if state == "done" then rows[#rows+1] = {"done", tr("Layout angewendet.", "Layout applied.")}
    elseif state == "failed" then
        rows[#rows+1] = {"warn", tr("Layout nicht angewendet.", "Layout not applied.")..(type(result) == "table" and result.why and " "..result.why or "")}
    end
    rows.main, rows.run = tr("Layout anwenden", "Apply layout"), w.flow.Run
end
-- NoRushFlow never binds a key by itself. What lies there is reached only once the key points to the bar.
local function keysRow(keys) return tr("In WoW anders belegte Tasten, bleiben so: %s", "Keys with another binding in WoW, left as they are: %s"):format(keys) end
function pages.bars(w, rows, state, result)
    rows.title = tr("Leisten belegen", "Fill the bars")
    rows[1] = {"text", tr("Belegt die Leisten passend zu Klasse und Spezialisierung, auch wenn dort schon etwas liegt.",
        "Fills the bars to match class and specialization, even if something is there already.")}
    rows[2] = {"dot", tr("Leiste 1 bis 3 neu, Rotation auf F, wo vorhanden auch auf G", "Bars 1 to 3 anew, rotation on F and, where there is one, on G")}
    rows[#rows+1] = {"dot", tr("Von dir gesperrte Plätze und aufgebrauchte Gegenstände bleiben.", "Slots you locked and used-up items stay.")}
    if RETAIL then rows[#rows+1] = {"dot", tr("Flugleiste auf den Tasten 1, 6, 7 und E", "Skyriding bar on the keys 1, 6, 7 and E")} end
    rows[#rows+1] = {"dot", bar4("Leiste 4 bleibt, wie sie ist", "Bar 4 stays as it is")}
    rows[#rows+1] = {"text", tr("Was vorher auf Leiste 1 bis 3 lag, holt „Rückgängig“ im Keypad zurück.", "\"Undo\" in the keypad brings back what was on bars 1 to 3 before.")
        ..(RETAIL and " "..tr("Die Flugleiste: %s", "The skyriding bar: %s"):format(COMMAND.undo()) or "")}
    if off() then rows[#rows+1] = {"warn", S.Result("off")}
    elseif w.flow.Busy() then rows[#rows+1] = {"dim", tr("Einen Moment, die Leisten werden belegt.", "One moment, the bars are being filled.")}
    elseif state then
        local text = type(result) == "table" and S.Result(result.bars, result.why)
        if text and result.why and result.why ~= "bars" then text = NRF.Bars.Keypad.Label(result.why).." "..text end
        if state ~= "skipped" and text then rows[#rows+1] = {state == "done" and "done" or "warn", text} end
        if state ~= "skipped" and type(result) == "table" and result.keys then rows[#rows+1] = {"dim", keysRow(result.keys)} end
    end
    rows.main, rows.run = tr("Leisten belegen", "Fill the bars"), not off() and w.flow.Run or nil
end
function pages.done(w, rows)
    local function add(ok, text) rows[#rows+1] = {ok and "dot" or "off", text} end
    rows.title = tr("Fertig", "Done")
    local clear, count = w.flow.State("clear")
    add(clear == "done", clear == "done" and tr("%d Plätze geleert.", "%d slots cleared."):format(tonumber(count) or 0)
        or clear == "failed" and tr("Leisten nicht vollständig geleert", "Bars not cleared completely") or tr("Leisten leeren übersprungen", "Clearing the bars skipped"))
    local layout, got = w.flow.State("layout")
    got = type(got) == "table" and got or {}
    add(layout == "done", layout == "done" and tr("Layout angewendet.", "Layout applied.")
        or layout == "failed" and tr("Layout nicht angewendet.", "Layout not applied.")..(got.why and " "..got.why or "") or tr("Layout übersprungen", "Layout skipped"))
    if layout == "done" then
        local known = got.preset and got.of
        add(known and got.preset == got.of, not got.preset and tr("Ohne Preset", "Without the preset")
            or not known and tr("Preset: Prüfung nach dem Neuladen", "Preset: checked after the reload")
            or got.preset == got.of and tr("Preset übernommen", "Preset applied")
            or tr("Preset: %d von %d Optionen übernommen", "Preset: %d of %d options applied"):format(got.preset, got.of))
        for _, note in ipairs(known and got.notes or {}) do rows[#rows+1] = {"dim", note} end
    end
    local bars, filled = w.flow.State("bars")
    filled = type(filled) == "table" and filled or {}
    add(bars == "done" and filled.bars == "filled", bars == "done" and (filled.bars == "later" and S.Result("later") or tr("Leisten 1 bis 3 belegt", "Bars 1 to 3 filled"))
        or bars == "failed" and (filled.why and filled.bars == "partly" and NRF.Bars.Keypad.Label(filled.why) or S.Result(filled.bars, filled.why) or S.Result("failed")) or tr("Leisten belegen übersprungen", "Filling the bars skipped"))
    if bars and bars ~= "skipped" and filled.keys then add(false, keysRow(filled.keys)) end
    local now = filled.flight and flight() or filled.flight -- It may have followed in the meantime.
    if now then
        add(now == "done", now == "done" and tr("Flugleiste belegt", "Skyriding bar filled")
            or tr("Flugleiste noch nicht vollständig, folgt automatisch.", "Skyriding bar not complete yet, the rest follows by itself."))
    end
    local C, K = clearing(), NRF.Bars and NRF.Bars.Keypad
    if clear == "done" or bars == "done" then
        rows[#rows+1] = {"text", tr("Leisten zurückholen: /nrf bars, dort „Rückgängig“.", "To get the bars back: /nrf bars, then \"Undo\".")
            ..(clear == "done" and bars == "done" and K and C and K.CanUndo() and " "..tr("Der erste Klick nimmt das Belegen zurück, der zweite das Leeren.",
                "The first click takes back the filling, the second one the clearing.") or "")}
    end
    if filled.flight then rows[#rows+1] = {"text", tr("Die Flugleiste: %s", "The skyriding bar: %s"):format(COMMAND.undo())} end
    local note = layout == "done" and w.client.layoutBack and w.client.layoutBack()
    if note then rows[#rows+1] = {"text", note} end
    if clear == "failed" or layout == "failed" or bars == "failed" then
        rows[#rows+1] = {"warn", tr("Was nicht geklappt hat, holst du mit /nrf setup nach.", "/nrf setup leads back to what did not work.")}
    end
    rows.main = tr("UI neu laden", "Reload UI")
    rows.sub = tr("Damit gilt alles. Später geht auch: /reload", "This applies everything. Later works too: /reload")
    rows.run, rows.reload = w.client.reload, true
end

local function build(client)
    local style = client.style
    local look = style.look
    local w = CreateFrame("Frame", nil, UIParent)
    w.client, w.preset, w.four = client, true, false
    w:Hide()
    w:SetSize(WIDTH, HEIGHT)
    w:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    w:SetFrameStrata("DIALOG")
    w:EnableMouse(true)
    w:SetClampedToScreen(true)
    style.Window(w, HEAD)
    local function text(role, color)
        local t = style.Text(w, role, color)
        t:SetJustifyH("LEFT")
        if t.SetWordWrap then t:SetWordWrap(true) end
        return t
    end
    w.crest = Project.SetMenuLogo(w, 34, -HEAD / 2)
    w.crest:ClearAllPoints()
    w.crest:SetPoint("LEFT", w, "TOPLEFT", 16, -HEAD / 2)
    w.title = text("title")
    w.title:SetPoint("LEFT", w, "TOPLEFT", 62, -HEAD / 2)
    w.title:SetText(client.title)
    w.count = text("small", style.Color.muted)
    w.count:SetPoint("RIGHT", w, "TOPRIGHT", -52, -HEAD / 2)
    local close = style.Close(CreateFrame("Button", nil, w, "UIPanelCloseButton"))
    close:SetSize(24, 24)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", w, "TOPRIGHT", -16, -HEAD / 2)
    close:SetScript("OnClick", function() w.Close() end)
    w.closeButton = close
    -- One piece of the line below the head for every page.
    w.progress = {}
    local piece = (WIDTH - 32 - 16) / #S.ORDER
    for i = 1, #S.ORDER do
        local t = w:CreateTexture(nil, "ARTWORK")
        t:SetSize(piece, 2)
        t:SetPoint("TOPLEFT", w, "TOPLEFT", 16 + (i - 1) * (piece + 4), -HEAD)
        w.progress[i] = t
    end
    w.heading = text("heading")
    w.heading:SetPoint("TOPLEFT", w, "TOPLEFT", EDGE, -HEAD - 20)
    w.heading:SetWidth(INNER)
    w.rows, w.checks = {}, {}
    local function row(i)
        local r = w.rows[i]
        if not r then
            r = {text = text("body"), dot = w:CreateTexture(nil, "ARTWORK")}
            r.dot:SetSize(look and 9 or 5, look and 9 or 5)
            if look then r.dot:SetTexture(MARK) else r.dot:SetColorTexture(1, 1, 1, 1) end
            w.rows[i] = r
        end
        return r
    end
    local function check(key)
        local c = w.checks[key]
        if not c then
            c = CreateFrame("CheckButton", nil, w, "UICheckButtonTemplate")
            style.Check(c)
            c:SetSize(24, 24)
            if c.SetHitRectInsets then c:SetHitRectInsets(0, 30 - INNER, 0, 0) end -- the words react as well
            c:SetScript("OnClick", function(self)
                w[key] = self:GetChecked() and true or false
                w.Paint()
            end)
            w.checks[key] = c
        end
        return c
    end
    local function button(width, height, click)
        local b = style.Button(CreateFrame("Button", nil, w, "UIPanelButtonTemplate"))
        b:SetSize(width, height)
        b:SetScript("OnClick", click)
        return b
    end
    local run
    w.main = button(280, 30, function() if run then run() end end)
    w.sub = text("small", style.Color.muted)
    w.sub:SetJustifyH("CENTER")
    w.sub:SetWidth(INNER)
    local rule = style.Divider(w)
    rule:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 16, FOOT)
    rule:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -16, FOOT)
    w.back = button(140, 28, function() w.flow.Back() end)
    w.back:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 16, 12)
    w.back:SetText(tr("Zurück", "Back"))
    w.skip = button(150, 28, function() w.flow.Skip() end)
    w.skip:SetPoint("BOTTOM", w, "BOTTOM", 0, 12)
    w.skip:SetText(tr("Überspringen", "Skip"))
    w.next = button(140, 28, function()
        local _, index, last = w.flow.Step()
        if index == last then w.Close() else
            if index == 1 then start() end
            w.flow.Next()
        end
    end)
    w.next:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -16, 12)

    local COLOR = {dim = style.Color.muted, note = style.Color.muted, off = style.Color.muted, warn = style.Color.warning or style.Color.danger, done = look and look.gold or style.Color.gold}
    local plain = style.Color.text
    function w.Paint()
        if not w:IsShown() then return end
        local flow = w.flow
        local step, index, last = flow.Step()
        local rows = {}
        pages[step](w, rows, flow.State(step))
        if flow.Waiting() then
            rows[#rows+1] = {"warn", tr("Du bist im Kampf. Die Einrichtung wartet hier und geht danach weiter.", "You are in combat. The setup waits here and continues afterwards.")}
        end
        w.count:SetText(tr("Schritt %d von %d", "Step %d of %d"):format(index, last))
        for i, t in ipairs(w.progress) do t:SetColorTexture(unpack(i == index and LIT or i < index and GOLD or RULE)) end
        w.heading:SetText(rows.title)
        for _, c in pairs(w.checks) do c:Hide() end
        local y = HEAD + 20 + math.max(18, w.heading:GetStringHeight() or 0) + 10
        for i, entry in ipairs(rows) do
            local r, kind = row(i), entry[1]
            local point = kind == "dot" or kind == "off"
            local left = point and 18 or (kind == "check" or kind == "note") and 28 or 0
            local color = COLOR[kind] or plain
            if kind == "text" or kind == "check" and i > 1 or (kind == "done" or kind == "warn" or kind == "dim") and i > 1 then y = y + (i > 1 and 6 or 0) end
            r.text:ClearAllPoints()
            r.text:SetPoint("TOPLEFT", w, "TOPLEFT", EDGE + left, -y)
            r.text:SetWidth(INNER - left)
            r.text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
            r.text:SetText(entry[2])
            r.text:Show()
            r.dot:SetShown(point)
            if point then
                r.dot:ClearAllPoints()
                r.dot:SetPoint("TOPLEFT", w, "TOPLEFT", EDGE, look and -y - 5 or -y - 7)
                r.dot:SetVertexColor(unpack(kind == "dot" and LIT or {.6, .57, .49, .5}))
            end
            if kind == "check" then
                local c = check(entry[3])
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", w, "TOPLEFT", EDGE - 4, -y + 3)
                c:SetChecked(entry[4])
                c:SetEnabled(not flow.Busy())
                c:Show()
            end
            y = y + math.max(16, math.ceil(r.text:GetStringHeight() or 0)) + 4
        end
        for i = #rows + 1, #w.rows do w.rows[i].text:Hide() w.rows[i].dot:Hide() end
        -- The main action, its remark below, then the foot. Long translations make the window higher.
        w.sub:SetText(rows.sub or "")
        local below = FOOT + 14 + (rows.sub and math.max(14, math.ceil(w.sub:GetStringHeight() or 0)) + 6 or 8)
        w.sub:ClearAllPoints()
        w.sub:SetPoint("BOTTOM", w, "BOTTOM", 0, FOOT + 14)
        local height = math.max(HEIGHT, y + 14 + 30 + below)
        w:SetHeight(height)
        local room = UIParent:GetHeight()
        if type(room) == "number" and not (issecretvalue and issecretvalue(room)) and room > 0 then w:SetScale(math.min(1, room / (height + 80))) end
        w.main:ClearAllPoints()
        w.main:SetPoint("BOTTOM", w, "BOTTOM", 0, below)
        w.main:SetText(rows.main)
        local label = w.main.GetFontString and w.main:GetFontString()
        w.main:SetWidth(math.max(280, math.min(INNER, math.ceil(label and label:GetStringWidth() or 0) + 44)))
        if w.main.NRFFitLabel then w.main:NRFFitLabel() end
        local quiet = not flow.Busy() and not flow.Waiting()
        run = quiet and rows.run or nil
        w.main:SetEnabled(run ~= nil)
        local open = not (index > 1 and index < last and flow.State(step) == "done")
        style.Select(w.main, run ~= nil and open)
        w.back:SetShown(index > 1)
        w.back:SetEnabled(flow.CanBack())
        w.skip:SetShown(flow.CanSkip())
        w.next:SetText(index == last and tr("Schließen", "Close") or tr("Weiter", "Next"))
        w.next:SetEnabled(index == last or flow.CanNext())
        style.Select(w.next, not open and flow.CanNext())
        if client.place then client.place(rows.reload and run and w.main or nil) end
    end
    function w.Close()
        client.acknowledge()
        w:Hide()
    end
    w:SetScript("OnHide", function() if client.place then client.place(nil) end end)

    local fighting = false
    local function combat() return fighting or InCombatLockdown() == true end
    w.store = client.store()
    w.flow = S.Flow(w.store, {
        clear = function(finish)
            local C, plan = clearing(), w.plan
            local ok, count, why = C.Take(plan)
            finish(ok, ok and count or why or "partly")
        end,
        layout = function(finish) client.acknowledge() client.layout(finish, w.preset) end,
        bars = function(finish) client.acknowledge() fill(finish) end,
    }, combat, function(flow)
        if flow.Step() == "done" and not flow.Busy() then flow.Finish() end
        w.Paint()
    end, function()
        local K = NRF.Bars and NRF.Bars.Keypad
        return not K or not K.SetupWaiting or K.SetupWaiting()
    end)
    window = w
    -- "After combat" was the answer to the click. What came of it replaces that.
    if NRF.Bars and NRF.Bars.Keypad then NRF.Bars.Keypad.Late = S.Settle end
    local soon
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then fighting = true
        elseif event == "PLAYER_REGEN_ENABLED" then
            fighting = false
            return w.flow.Resume() -- also with the window closed: the click was made
        elseif event == "ACTIONBAR_SLOT_CHANGED" then
            -- The number of slots on the page follows the bars.
            if soon or not w:IsShown() or w.flow.Step() ~= "clear" then return end
            soon = true
            return C_Timer.After(.2, function() soon = nil w.Paint() end)
        end
        w.Paint()
    end)
    return w
end

-- `/nrf setup` (force) opens at the first step that is still open. Without a call of the player only a character that has never been
-- set up or asked gets the window, once, and never after an update.
local shown
function S.Show(client, force)
    if not force and (shown or not client.wanted()) or InCombatLockdown() then return client.window end
    client.opened(force == true)
    client.window = client.window or build(client)
    local w = client.window
    shown = true
    if not w:IsShown() then w.preset, w.four, w.plan = true, false, nil end
    w:Show()
    w.flow.Open()
    return w
end
end)
