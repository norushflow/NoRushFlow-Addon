-- The setup fills bars 1 to 3 itself, the same step as "Automatic" in the keypad (28.12.2026, zentrale #80). A new character
-- had only a part of its keys until that click. In Forever the setup never did this at all (zentrale #80, 8144770899).
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B = NRF.Bars
local K, C = B.Keypad, B.Clear

-- The click on the setup means the bars as well, on both clients, also for a character whose bars follow the keypad already or
-- still have the earlier default mode (28.12.2026). "Undo" is the way back.
function K.SetupWanted() return K.Grid ~= nil end

-- One job per character. `done(result)` hears once what came of it: "filled", "partly", "later" (after the fight), "failed", "stopped"
-- (taken back, cleared or switched off in the meantime), or "kept" when there was nothing to do. After "later" the final result goes
-- to K.Late. `B.state.setupOpen` notes the job for the next login. Whatever still waits asks first whether its job is the current one.
local job
function K.SetupWaiting() return job ~= nil or B.Table(B.state) and B.state.setupOpen ~= nil or false end
local function note(open) if B.Table(B.state) then B.state.setupOpen = open end end
local function finish(mine, result, reason)
    if job ~= mine then return end
    job = nil
    -- Bars that did not get ready may be so after the reload the setup ends with. That is tried once more, everything else is settled.
    note(result == "failed" and not mine.resumed and reason ~= "book" and reason ~= "noTarget" and true or nil)
    if B.Flight and result == "failed" then B.Flight.Setup() end
    if not mine.late then return mine.done(result, reason) end
    local late = K.Late or Project.SetupSteps and Project.SetupSteps.Settle
    if late then late(result, reason) end
    if mine.resumed and Project.SetupSteps then Project.SetupSteps.Say(result, reason) end
end
-- The rest comes by itself after the fight. That is said once.
local function wait(mine)
    if mine.late then return end
    mine.late = true
    if B.Flight then B.Flight.Setup() end
    mine.done("later")
end
local function attempt(mine)
    if job ~= mine then return end
    mine.tries = mine.tries+1
    if B.Call(InCombatLockdown) == false then
        -- The new layout gives the bars their twelve buttons a moment later, talents, spells and macros may need one as well.
        local ready = not K.busy and not K.Why() and K.Grid.Ready() and B.BookRead()
        if not ready and mine.tries < 20 then return C_Timer.After(.5, function() attempt(mine) end) end
        if not ready then return finish(mine, "failed", K.Why() or not B.BookRead() and "book" or K.Grid.Hidden() and "bars" or nil) end
    end
    mine.running = true
    local called, ok, reason = pcall(K.Automatic)
    mine.running = nil
    if not called then return finish(mine, "failed") end
    if ok then return finish(mine, "filled") end
    if reason == "combat" or K.report and K.report.stopped then return wait(mine) end
    finish(mine, K.report and not K.report.untouched and "partly" or "failed", reason)
end
function K.RunSetup(done)
    if job and not job.late then job.done = done return end -- Still waiting for the bars: one run, the last one who asked gets the answer.
    if B.Flight then B.Flight.Ask() end -- Retail: the skyriding bar belongs to this click, also where bars 1 to 3 cannot be filled.
    if not K.SetupWanted() then
        if B.Flight then B.Flight.Setup() end
        return done("kept")
    end
    job = {done=done, tries=0}
    note(true) -- A reload before the bars were filled must not lose the click.
    attempt(job)
end
-- The end of the fight (K.Follow). Says whether there was a job to go on with.
function K.GoOn()
    if not job or not job.late then return false end
    job.tries = 0
    attempt(job)
    return true
end
-- "Automatic" by hand, or the rest of a click that a fight had cut off, has done what the job was for.
function K.Finished(report)
    if job and not job.running and report and not report.stopped then
        finish(job, report.ok and "filled" or report.untouched and "failed" or "partly", report.why)
    end
end
local automatic = K.Automatic
function K.Automatic(...)
    local ok, reason = automatic(...)
    if job then K.Finished(K.report) elseif ok then note(nil) end
    return ok, reason
end

-- "Undo", "Clear" and switching off are the later wish: nothing that still waits may write after them.
local function revoke()
    local mine, keypad = job, B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad
    K.wanted = nil
    if keypad and keypad.resume == "click" then keypad.first, keypad.resume = nil, nil end
    if mine then finish(mine, "stopped")
    elseif K.SetupWaiting() then
        note(nil)
        if Project.SetupSteps and Project.SetupSteps.Settle then Project.SetupSteps.Settle("stopped") end
    end
end
local function drop() if B.Flight then B.Flight.Drop() end end
local undo, stop, back, enable = K.Undo, K.Stop, C and C.Undo, B.Enable
function K.Undo(...)
    if K.busy or not K.CanUndo() then return undo(...) end
    revoke()
    local ok, result = undo(...)
    drop()
    return ok, result
end
function K.Stop(...)
    revoke()
    drop()
    return stop(...)
end
if back then function C.Undo(...)
    if not C.busy and not K.busy and C.CanUndo() then revoke() drop() end
    return back(...)
end end
function B.Enable(on, ...)
    if not on then revoke() drop() end
    return enable(on, ...)
end

-- After the login: what the setup could not finish before, once.
function K.ResumeSetup()
    local state = B.state
    if job or not B.Table(state) or not state.setupOpen then return end
    if not K.SetupWanted() then return note(nil) end
    job = {tries=0, late=true, resumed=true}
    attempt(job)
end
local onEvent = K.OnEvent
function K.OnEvent(event, ...)
    if event == "PLAYER_ENTERING_WORLD" and B.Table(B.state) and B.state.setupOpen then C_Timer.After(3, K.ResumeSetup) end
    return onEvent(event, ...)
end
end)
