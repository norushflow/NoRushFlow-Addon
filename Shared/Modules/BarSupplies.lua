-- Slots the keypad looks after although they are not part of its layout. Rules give the wanted content; only empty slots are
-- used, only own, unchanged ones follow. One undo with the keypad takes them back.
-- Bar 4 belongs to the player, nothing here changes it (zentrale #80).
-- Rule for both clients (zentrale #52): X is Blizzard's random favorite mount. A druid with Travel Form has that on X
-- and the mount on Shift-X. The keys themselves are never bound here: a key that is not on bar 4 has no slot.
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, Store = NRF.Bars, NRF.RotationStore
local K = B.Keypad
local S = {rules={}}
K.Supplies = S
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local raw, same, put = K.slots.raw, K.slots.same, K.slots.put

function S.Receipts()
    local keypad = B.Table(B.state) and B.state.keypad
    return B.Table(keypad) and B.Table(keypad.supply) and keypad.supply or {}
end

function S.Owns(name, slot, content) return S.Fits(S.Receipts()[name], slot, content) end
function S.Fits(saved, slot, content)
    if not B.Table(saved) or saved.slot ~= slot then return false end
    if saved.kind == "macro" then return same(content, saved) and B.GridMacroIntact ~= nil and B.GridMacroIntact(saved) end
    if same(content, saved) then return true end
    -- The talent behind a replacement can change after placing.
    return saved.kind == "spell" and B.Table(content) and content.kind == "spell" and B.Number(content.id)
        and B.Call(C_Spell and C_Spell.GetOverrideSpell, saved.id, 0, true) == content.id or false
end

-- Slots of the layout, of a class macro or locked by the player are taken.
function S.Reserved(p, slot)
    if p.view.protected[slot] or p.view.managed[slot] or p.plan.keys[slot] then return true end
    if p.view.slots[slot] == "keep" or p.view.slots[slot] == "lock" then return true end
    for _, link in pairs(p.view.tartarus.links) do if B.Table(link) and link.slot == slot then return true end end
end

function S.Plan(p)
    local list = {}
    for _, rule in ipairs(S.rules) do rule.plan(p, list) end
    if B.GridMacro then S.Macros(p, list) end
    if K.Grid and K.Grid.Moon then K.Grid.Moon(p, list) K.Grid.Stealth(p, list) end
    return S.OwnBars(p, list)
end

-- Bar 4 belongs to the player, whatever rule asks for it. Only Call Pet may take its empty top slot (CallPet.lua).
function S.Open(entry)
    return entry.supply == "callPet" or entry.slot <= 24 or entry.slot > 36
end
function S.OwnBars(p, list)
    local open = {}
    for _, entry in ipairs(list) do
        if not entry.slot or S.Open(entry) then open[#open+1] = entry
        elseif p.mode == "full" and entry.kind ~= "empty" and not same(raw(entry.slot), entry) then
            open[#open+1] = {key=entry.key, note=tostring(entry.name).."  ·  "..K.Label("otherBar")}
        end
    end
    return open
end

-- Macros this plan is going to create.
function S.Creating(p, list)
    local plan, planned = p.plan, 0
    for _, rows in ipairs({plan.dps and plan.dps.actions or {}, plan.classes or {}, p.extras or {}, list or {}}) do
        for _, row in ipairs(rows) do if row.create then planned = planned+1 end end
    end
    if plan.macro and plan.macro.create then planned = planned+1 end
    if plan.shortcut and not plan.shortcut.id then planned = planned+1 end
    return planned
end

-- Buffs for one friend lie on the grid as their macro (zentrale #80). A plain spell that is already there only changes with
-- the player's own click. Without a free macro slot the spell stays and the list says so.
function S.Macros(p, list)
    local planned, notes = S.Creating(p), {}
    for i, entry in ipairs(list) do
        local content = entry.kind == "spell" and entry.supply:find("^grid:") and raw(entry.slot)
        local own = content and content.kind == "macro" and S.Owns(entry.supply, entry.slot, content)
        if content and (B.keypadAsked or own or content.kind == "empty") then
            local macro, reason = B.GridMacro(entry, planned)
            if macro then
                list[i] = macro
                if macro.create then planned = planned+1 end
            elseif reason then
                notes[#notes+1] = {key=entry.key, note=entry.name.."  ·  "..tr("bleibt Zauber: ", "stays a spell: ")..K.Label(reason)}
            end
        end
    end
    for _, note in ipairs(notes) do list[#list+1] = note end
end

local function record(entry)
    return {slot=entry.slot, key=entry.key, kind=entry.kind, id=entry.id, override=entry.override,
        name=entry.kind == "macro" and entry.name or nil, body=entry.kind == "macro" and entry.body or nil}
end

function S.Place(p, undo)
    local keypad = B.state.keypad
    if p.mode == "full" then keypad.extras = true end -- Used explicitly with these rules, from now on they may follow.
    if p.mode == "full" and K.Grid then keypad.grid, keypad.roles = p.grid or nil, p.grid or nil end
    for _, entry in ipairs(p.supplies) do
        local content = entry.slot and S.Open(entry) and raw(entry.slot)
        if content and same(content, entry) then
            -- Already there, also from the player's own hand: from now on it follows.
            if entry.adopt then
                if entry.drops then keypad.supply[entry.drops] = nil end
                if not B.Table(keypad.supply) then keypad.supply = {} end
                keypad.supply[entry.supply] = record(entry)
            end
        elseif content then
            if K.Why() then p.stopped = true return end
            if content.kind ~= "empty" and not S.Owns(entry.supply, entry.slot, content) and not same(content, entry.instead) then
                p.failed[entry.slot] = "stale"
            else
                if not undo[entry.slot] then
                    local before, mine = K.slots.keep(entry.slot, content)
                    undo[entry.slot] = {slot=entry.slot, key=entry.key, before=before, mine=mine, supply=entry.supply}
                end
                if K.Grid then undo[entry.slot].supply, undo[entry.slot].open = entry.supply, entry.kind == "empty" or nil end
                if entry.copy and entry.kind == "macro" then -- The same macro as on the normal page, created there before.
                    local index, scope = B.MacroLookup(entry.name, true)
                    entry.body = index and scope == "character" and select(3, B.Call(GetMacroInfo, index)) or nil
                elseif entry.kind == "macro" then -- Without its macro the key gets the plain spell, or nothing where that cannot work.
                    local ready, reason = (entry.ready or B.ReadyGridMacro)(entry)
                    if not ready then p.failed[entry.slot], entry = reason or "manual", entry.plain end
                end
                if not entry then -- Stays empty, the result names it.
                elseif put(entry.slot, entry) then
                    if not B.Table(keypad.supply) then keypad.supply = {} end
                    local old = entry.drops and keypad.supply[entry.drops]
                    if old and old.slot == entry.slot then keypad.supply[entry.drops] = nil end
                    keypad.supply[entry.supply] = entry.kind ~= "empty"
                        and record(entry) or nil
                else p.failed[entry.slot] = "manual" end
            end
        end
    end
end

function S.Due()
    for _, rule in ipairs(S.rules) do if rule.due and rule.due() then return true end end
    return false
end

-- Mounts ------------------------------------------------------------------------------------------------------------

local TRAVEL = 783
local collected
local function hasMount()
    local api = C_MountJournal
    if collected or not api or type(api.Pickup) ~= "function" then return collected end
    for _, id in ipairs(B.Call(api.GetMountIDs) or {}) do
        local info = {pcall(api.GetMountInfoByID, id)}
        if info[1] and B.Public(info[12]) and info[12] == true then collected = true break end
    end
    return collected
end

-- The slot on bar 4 the key really belongs to.
local function keySlot(key, mode)
    local command = B.Call(GetBindingAction, key, false)
    if K.Grid then -- Forever: X and Shift-X end bar 3 of the key matrix.
        local place = B.Text(command) and tonumber(command:match("^MULTIACTIONBAR2BUTTON(%d+)$"))
        local onBar4 = B.Text(command) and command:find("^MULTIACTIONBAR3BUTTON%d+$")
        -- A mount NoRushFlow once put on bar 4 follows there until the player's next click.
        local old = onBar4 and mode ~= "full" and S.Receipts().mountX
        if B.Table(old) and old.slot > 24 and old.slot <= 36 then place = nil
        elseif not place and K.Grid.On(mode) then place = key == "X" and 11 or 12 end
        if place and place > 10 then
            local button, bar = _G["MultiBarBottomRightButton"..place], _G.MultiBarBottomRight
            if B.Table(button) and B.Table(bar) and B.Call(bar.IsShown, bar) == true and button.action == 48+place then return button.action end
            return
        end
    end
    local n = B.Text(command) and tonumber(command:match("^MULTIACTIONBAR3BUTTON(%d+)$"))
    local button, bar = n and _G["MultiBarRightButton"..n], _G.MultiBarRight
    if not B.Table(button) or not B.Table(bar) or B.Call(bar.IsShown, bar) ~= true or button.action ~= 24+n then return end
    return button.action
end

local function mounts(p, list)
    -- Without a collected mount only the form of a druid has a place.
    local mount = hasMount() and {kind="summonmount", id=K.slots.random, name=B.Text(MOUNT_JOURNAL_SUMMON_RANDOM_FAVORITE_MOUNT)
        and MOUNT_JOURNAL_SUMMON_RANDOM_FAVORITE_MOUNT or tr("Zufälliges Lieblingsreittier", "Random favorite mount")} or nil
    local form = Store.Class() == "DRUID" and B.Spellbook()(TRAVEL, "move", true)
    local wanted = {{name="mountX", key="X", want=form and {kind="spell", id=form.id, name=form.name} or mount},
        {name="mountShiftX", key="SHIFT-X", want=form and mount}}
    local started = B.Table(B.state.keypad) and B.state.keypad.extras == true
    for _, place in ipairs(wanted) do
        local want, slot = place.want, keySlot(place.key, p.mode)
        if want and slot and not S.Reserved(p, slot) then
            local content, saved = raw(slot), S.Receipts()[place.name]
            local own = content and S.Owns(place.name, slot, content)
            local before = K.Grid and p.mode == "full" and S.Receipts()[place.name]
            if B.Table(before) and before.slot ~= slot and (before.slot < 25 or before.slot > 36) and S.Owns(place.name, before.slot, raw(before.slot)) then
                list[#list+1] = {supply=place.name, slot=before.slot, key=before.key, kind="empty"} -- The key moved, its mount too.
            end
            -- The first time needs the explicit use. What the player took away or replaced stays that way until then.
            if content and (own or p.mode == "full" or started and not saved) then
                local entry = {supply=place.name, slot=slot, key=place.key, kind=want.kind, id=want.id, name=want.name, adopt=true}
                if own or content.kind == "empty" or same(content, want) then list[#list+1] = entry
                elseif p.mode == "full" and mount and same(content, mount) then
                    entry.instead = content
                    list[#list+1] = entry
                elseif p.mode == "full" then
                    list[#list+1] = {key=place.key, note=want.name.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
                end
            end
        end
    end
end
S.rules[#S.rules+1] = {plan=mounts}
end)
