-- The skyriding bar. Every click on the setup places the NoRushFlow pattern, nothing has to be stored before, and so does the first
-- "Automatic" of a character (28.12.2026, zentrale #80). A login never fills what the player has emptied or changed. A player can still store an arrangement of their own with "/nrf bars flug merken" (zentrale #52),
-- the spell IDs come from the real slots of that bar. Every character of the account then gets that one instead, once per stored version.
-- WoW shows page 11 (slots 121-132) on bar 1 while skyriding and turns back on its own. Only these slots are written,
-- never while the bar is active and never in combat. Keys and macros are not touched.
local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
local K, Store = B.Keypad, NRF.RotationStore
local Flight = {}
B.Flight = Flight
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local function say(text) print("NoRushFlow: "..text) end
local raw, same, put = K.slots.raw, K.slots.same, K.slots.put
local FIRST, COUNT = 120, 12
-- Skyriding abilities a player can have on that bar (SpellName and SpellCooldowns, 12.1.7.71586).
local flight = {
    [372608]=true, -- Surge Forward
    [372610]=true, -- Skyward Ascent
    [361584]=true, [1227921]=true, -- Whirling Surge
    [418592]=true, -- Lightning Rush
    [425782]=true, -- Second Wind
    [403092]=true, -- Aerial Halt
}

-- The pattern on the keys 1, 6, 7 and E. Read from the real slots of the character it was made on, not guessed from icons.
local pattern = {version="nrf1", slots={
    [1]={id=372608}, -- Surge Forward
    [4]={id=425782}, -- Second Wind
    [5]={id=361584}, -- Whirling Surge
    [7]={id=403092}, -- Aerial Halt
}}

local function stored()
    local saved = B.Table(NRF.db) and NRF.db.flightBar
    return B.Table(saved) and B.Table(saved.slots) and B.Number(saved.version) and saved or nil
end

local function base(id)
    local value = B.Call(C_Spell and C_Spell.GetBaseSpell, id)
    return B.Number(value) and value > 0 and value or id
end

-- The arrangement stored by the player counts for every character, the pattern only after a setup of this one.
local function source()
    local mine = B.Table(NRF.char) and NRF.char.flightBar
    return stored() or B.Table(mine) and mine.pattern and pattern or nil
end

function Flight.Store()
    if not B.Table(NRF.db) or not B.Table(NRF.char) then return false end
    if B.Call(InCombatLockdown) ~= false then say(K.Label("combat")) return false end
    local slots, found, names = {}, 0, {}
    for i=1,COUNT do
        local content = raw(FIRST+i)
        if not content then say(K.Label("noPlan")) return false end
        if content.kind == "spell" and B.Number(content.id) then
            local id = base(content.id)
            slots[i], found = {id=id, override=content.id ~= id and content.id or nil}, found+1
            names[#names+1] = i..": "..(B.SpellName(content.id) or content.id).." ("..content.id..")"
        elseif content.kind ~= "empty" then
            names[#names+1] = i..": "..tr("kein Zauber, wird nicht übernommen", "not a spell, not stored")
        end
    end
    if found == 0 then
        say(tr("Die Flugleiste dieses Charakters ist leer. Nichts gespeichert.", "The skyriding bar of this character is empty. Nothing stored."))
        return false
    end
    local old = stored()
    NRF.db.flightBar = {version=(old and old.version or 0)+1, slots=slots}
    NRF.char.flightBar = {version=NRF.db.flightBar.version}
    say(tr("Flugleiste gespeichert, gilt für alle deine Charaktere: ", "Skyriding bar stored for all your characters: ")..table.concat(names, " · "))
    return true
end

local function wanted(saved, i)
    local want = saved.slots[i]
    return want and {kind="spell", id=want.id, override=want.override} or {kind="empty"}
end
-- Anything else on that bar is the player's and stays.
local function ours(content)
    return content.kind == "empty" or content.kind == "spell" and (flight[content.id] or flight[base(content.id)]) or false
end
local function record() return B.Table(NRF.char) and B.Table(NRF.char.flightBar) and NRF.char.flightBar or nil end

-- `left` notes the slots that still wait for their content, with what lay there at the click. A slot that was settled once, or that the
-- player has changed in the meantime, is never written again without a new click.
local function all()
    local left = {}
    for i=1,COUNT do
        local content = raw(FIRST+i)
        left[i] = content and {kind=content.kind, id=content.id} or true -- Not readable: noted with the first look.
    end
    return left
end
local function changed(note, content)
    if not B.Table(note) then return false end
    return note.kind ~= content.kind or note.id ~= content.id and base(note.id) ~= base(content.id)
end
-- Is there still something to place? Starts a stored arrangement of the account that this character has not got yet.
local function pending(saved)
    local mine = record()
    if not saved or not B.Table(NRF.char) or mine and mine.off then return end
    if mine and B.Table(mine.left) then return mine end
    if mine and mine.version == saved.version then return end
    local left = all()
    for i in pairs(mine and not mine.version and B.Table(mine.undo) and mine.undo or {}) do left[i] = nil end -- Placed before `left` existed.
    mine = mine or {}
    mine.left = left
    NRF.char.flightBar = mine
    return mine
end

-- Returns true when every slot is settled.
function Flight.Apply()
    local saved = source()
    local mine = pending(saved)
    if not mine then return true end
    if K.busy or K.Why() then return false end
    local undo, moved = B.Table(mine.undo) and mine.undo or {}, false
    for i=1,COUNT do
        local slot, note = FIRST+i, mine.left[i]
        local content = note and raw(slot)
        if content then
            local want, entry, done = saved.slots[i], wanted(saved, i), true
            if not B.Table(note) then mine.left[i] = {kind=content.kind, id=content.id} end
            if same(content, entry) or not ours(content) or changed(note, content) then -- Settled, by the player as well.
            elseif want and B.Call(C_SpellBook and C_SpellBook.IsSpellKnown, want.id) ~= true then done = false
            else
                local before = {kind=content.kind, id=content.id}
                if put(slot, entry) then undo[i], moved = undo[i] or before, true
                else
                    -- A refused spell must not leave a hole.
                    local now = raw(slot)
                    if now and now.kind == "empty" and before.kind ~= "empty" and not put(slot, before) then
                        undo[i], mine.left[i] = undo[i] or before, {kind="empty"}
                    end
                    done = false
                end
            end
            if done then mine.left[i] = nil end
        end
    end
    mine.undo = next(undo) and undo or nil
    local open = next(mine.left) ~= nil
    if not open then mine.left, mine.version, mine.former = nil, saved.version, nil end
    if moved then
        say(tr("Flugleiste angeordnet. Zurück: /nrf bars flug zurück", "Skyriding bar arranged. Back: /nrf bars flight undo"))
    end
    return not open
end

-- Puts back what lay there before. What the player has put on a slot since then stays. Returns what WoW refused.
local function restore(mine)
    local saved, rest = stored() or pattern, {}
    for i, before in pairs(mine and B.Table(mine.undo) and mine.undo or {}) do
        local now = raw(FIRST+i)
        if not now or (now.kind == "empty" or same(now, wanted(saved, i))) and not put(FIRST+i, before) then rest[i] = before end
    end
    return next(rest) and rest or nil
end
local function unfinished()
    say(tr("Flugleiste nicht ganz zurückgesetzt. Rest: /nrf bars flug zurück", "Skyriding bar not fully put back. For the rest: /nrf bars flight undo"))
end
function Flight.Undo()
    local why = K.Why()
    if why then say(K.Label(why)) return false end
    local rest = restore(record())
    NRF.char.flightBar = {off=true, undo=rest}
    if rest then unfinished() return false end
    say(tr("Flugleiste dieses Charakters zurückgesetzt. Sie bleibt ab jetzt unverändert.",
        "Skyriding bar of this character put back. It stays as it is from now on."))
    return true
end

local queue
function Flight.Command(input)
    if input == "merken" or input == "store" then return Flight.Store() end
    if input == "zurück" or input == "undo" then return Flight.Undo() end
    if input == "laden" or input == "apply" then
        local why = K.Why()
        if why then say(K.Label(why)) return false end
        Flight.Ask()
        NRF.char.flightBar.asked = nil
        local done = Flight.Apply()
        if not done then queue() end
        say(done and tr("Flugleiste angewendet.", "Skyriding bar applied.")
            or tr("Flugleiste noch nicht vollständig, folgt automatisch.", "Skyriding bar not complete yet, follows by itself."))
        return done
    end
    say("/nrf bars flug merken · laden · zurück")
end

-- Combat, the skyriding bar itself and a spell not learned yet end with an event, the macro window with its closing. The rest, like
-- something on the cursor, is asked again for a minute.
local queued, hooked
local evented = {combat=true, special=true, form=true, macroTab=true}
function queue(tries)
    tries = B.Number(tries) and tries or 0
    if queued or not C_Timer or not C_Timer.After or not pending(source()) then return end
    queued = true
    C_Timer.After(5, function()
        queued = nil
        if Flight.Apply() then return end
        local why = K.busy and "busy" or K.Why()
        if why == "macroTab" and not hooked and MacroFrame and MacroFrame.HookScript then
            hooked = true
            MacroFrame:HookScript("OnHide", function() queue() end)
        end
        if why and not evented[why] and tries < 11 then queue(tries+1) end
    end)
end

local function step()
    local keypad = B.Table(B.state) and B.state.keypad
    return B.Table(keypad) and B.Table(keypad.before) and keypad.before or nil
end
-- Does everything lie where it belongs?
local function fits(saved)
    for i=1,COUNT do
        local content = raw(FIRST+i)
        if not content or ours(content) and not same(content, wanted(saved, i)) then return false end
    end
    return true
end
-- The click on the setup: the whole bar again, whatever an earlier version, an own change or "zurück" has left in the notes. It is
-- saved before anything is placed, so that a refusal or the reload does not lose it.
local latest -- The newest step of the keypad before this click.
function Flight.Ask()
    if not B.Table(NRF.char) then return end
    latest = step()
    local mine, saved = record(), stored() or pattern
    if mine and not mine.off and not mine.left and mine.version == saved.version and fits(saved) then return end
    local former = mine and mine.former -- What counted before this click, for Flight.Drop.
    if former == nil then former = mine and not mine.left and Store.Clone(mine) or false end
    if mine then -- From now on "/nrf bars flug zurück" leads back to before this click, no older step of the keypad does.
        local keypad = B.Table(B.state) and B.Table(B.state.keypad) and B.state.keypad or {}
        local older = B.Table(keypad.older) and keypad.older or {}
        for _, note in ipairs({keypad.before or false, older.before or false}) do if B.Table(note) then note.flight = nil end end
        for _, entry in pairs(B.Table(keypad.specs) and keypad.specs or {}) do -- Put aside with the bars of another specialization.
            if B.Table(entry) then
                for _, note in ipairs({entry.before or false, B.Table(entry.older) and entry.older.before or false}) do if B.Table(note) then note.flight = nil end end
            end
        end
        -- The same steps, put aside by "clear the bars".
        for _, entry in pairs(B.Table(B.state) and B.Table(B.state.cleared) and B.state.cleared or {}) do
            while B.Table(entry) do
                for _, note in ipairs({entry.before or false, B.Table(entry.older) and entry.older.before or false}) do if B.Table(note) then note.flight = nil end end
                entry = entry.previous
            end
        end
    end
    -- A click that came only halfway, or a way back that did: the first state counts, not the half one.
    local undo = {}
    for i, before in pairs(mine and (mine.left or mine.off) and B.Table(mine.undo) and mine.undo or {}) do
        local now = raw(FIRST+i)
        if now and (now.kind == "empty" or same(now, wanted(saved, i))) then undo[i] = before end
    end
    NRF.char.flightBar = {pattern=true, left=all(), asked=true, again=mine and true or nil, undo=next(undo) and undo or nil,
        former=former, had=next(undo) and true or nil}
end
-- The click was taken back while the bar still waited for something: what is open stays open. Nothing placed yet: as before the click.
function Flight.Drop()
    local mine = record()
    if not mine or not mine.left or mine.former == nil then return end
    if mine.undo and not mine.had then mine.left, mine.asked, mine.former, mine.version = nil, nil, nil, (stored() or pattern).version
    else NRF.char.flightBar = mine.former or nil end
end
-- Places what was asked for. What cannot be placed yet follows by itself, and that is said once.
function Flight.Setup()
    local mine, why = record(), K.Why()
    local asked = mine and mine.asked
    if mine then mine.asked = nil end
    if Flight.Apply() then return end
    if asked then
        say((why and K.Label(why).." " or "")..tr("Flugleiste noch nicht vollständig, folgt automatisch.",
            "Skyriding bar not complete yet, follows by itself."))
    end
    queue()
end
-- After a click in the keypad. The step remembers that the pattern came with it, and "Undo" of that step takes it along. What the
-- player changed since then stays. Later clicks on "Automatic" leave the bar alone and say so where it differs.
function K.Placed()
    if not K.Active() or not B.Table(NRF.char) then return end
    local mine = record()
    if not mine then
        if not K.CanUndo() then return end
        Flight.Ask()
        latest = nil
    elseif not mine.asked then
        if not mine.left and not mine.off and not fits(stored() or pattern) and K.report and K.report.rows then
            K.report.rows[#K.report.rows+1] = tr("Flugleiste bleibt unverändert. „One Button Setup“ ordnet sie neu an.",
                "Skyriding bar stays as it is. \"One Button Setup\" arranges it again.")
        end
        return
    end
    Flight.Setup()
    -- Bars that lay right already made no step of their own: an older one must not take the skyriding bar along.
    if K.CanUndo() and step() and step() ~= latest then step().flight = true end
end
local back = K.Undo
function K.Undo(...)
    local before = step()
    local ok, result = back(...)
    local mine = record()
    if not before or not before.flight or step() == before or not mine or not mine.pattern or mine.off then return ok, result end
    local rest = restore(mine)
    if rest then unfinished() end
    -- Nothing may bring it back at the next login.
    NRF.char.flightBar = (rest or mine.again or stored()) and {off=true, undo=rest} or nil
    return ok, result
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "UPDATE_BONUS_ACTIONBAR"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function() queue() end)
Flight.events = events
end)
