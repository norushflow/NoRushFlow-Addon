-- The 3 x 12 grid of the reviewed key matrix (zentrale #52, Retail since #77): slots 8 to 12 of bars 1 and 2, 3 to 10 of bar 3 and the
-- seven core keys of bars 1 and 2. Every key has one fixed role in every class, specialization and level. F and G stay as they are.
-- Only "Automatic" switches the grid on, a login or an update never does.
-- Without the player's click only empty slots and own, unchanged ones are filled. The click clears the rows first (zentrale #80).
local _, Project = ...
Project.Register("Both", "NRF", function(_, NRF)
local B, Store = NRF.Bars, NRF.RotationStore
local T, K = B.Tartarus, B.Keypad
local S = K.Supplies
local G = {}
K.Grid = G
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local raw, same = K.slots.raw, K.slots.same

-- bar number, frame, buttons, binding, slot offset, first and last button
local bars = {
    {1, "MainActionBar", "ActionButton", "ACTIONBUTTON", 0, 8, 12},
    {2, "MultiBarBottomLeft", "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON", 60, 8, 12},
    {3, "MultiBarBottomRight", "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON", 48, 3, 10},
}
local cells = {}
for _, def in ipairs(bars) do
    for i=def[6],def[7] do cells[#cells+1] = {bar=def[1], frame=def[2], button=def[3]..i, command=def[4]..i, slot=def[5]+i, n=i} end
end
-- All twelve slots of the three bars, of the form pages of a druid and of the page of stealth, for the click that clears them.
-- The main bar of a warrior's stance is not planned by NoRushFlow and stays out.
local function caption(command, bar, n)
    local bound = B.Call(GetBindingKey, command)
    return B.Text(bound) and bound ~= "" and bound or tr("Leiste ", "Bar ")..bar..tr(" · Platz ", " · slot ")..n
end
function G.Field()
    local list = {}
    for _, def in ipairs(bars) do
        for i=1,12 do list[#list+1] = {slot=def[5]+i, key=caption(def[4]..i, def[1], i)} end
    end
    for _, form in ipairs(Store.Class() == "DRUID" and T.KnowsForm and {9,7} or {}) do
        local page = T.KnowsForm(form) and form
        if page and T.SeenFormPage then page = T.SeenFormPage(form) end
        for i=1,page and 12 or 0 do list[#list+1] = {slot=(page-1)*12+i, page=form, key=caption("ACTIONBUTTON"..i, 1, i)} end
    end
    for _, page in ipairs({T.MoonPage and T.MoonPage() or false, T.StealthPage and T.StealthPage() or false}) do
        for i=1,page and 12 or 0 do list[#list+1] = {slot=(page-1)*12+i, page=page, key=caption("ACTIONBUTTON"..i, 1, i)} end
    end
    return list
end
-- Only possible in stealth, where the main bar shows another page.
local stealthOnly = {[6770]=true}

-- Twelve slots on each of the three bars, and the keypad keys on the rows the matrix is made for.
function G.Ready()
    local links = B.Layout().links
    for key, slot in pairs({["1"]=1, ["SHIFT-1"]=61, F=49, G=50}) do
        local link = B.Table(links) and links[key]
        if B.Table(link) and link.slot ~= slot then return false end
    end
    local short = false
    for _, def in ipairs(bars) do
        local bar = _G[def[2]]
        if not B.Table(bar) or B.Call(bar.IsShown, bar) ~= true then return false end
        if B.Number(bar.numButtonsShowable) and bar.numButtonsShowable < 12 then short = true end
    end
    return not short, short
end

-- Bar 2 or 3 is switched off: waiting does not help, only the layout step or WoW's options.
function G.Hidden()
    for _, def in ipairs(bars) do
        local bar = _G[def[2]]
        if def[1] > 1 and B.Table(bar) and B.Call(bar.IsShown, bar) == false then return true end
    end
    return false
end

function G.On(mode)
    if mode == "full" then return (G.Ready()) end
    return B.Table(B.state.keypad) and B.state.keypad.grid == true
end
function T.GridOn() return G.On(B.keypadRun) end

-- No specialization yet, or one the matrix does not know: every spell of the class goes to the key most specializations have it
-- on, so it lies there from the first level (zentrale #77). Lower specialization first where two keys are equally common.
local function common(class)
    local specs, votes, order = {}, {}, {}
    for id in pairs(class) do if B.Number(id) then specs[#specs+1] = id end end
    table.sort(specs)
    for _, spec in ipairs(specs) do
        local function vote(key, ids)
            for _, id in ipairs(ids) do
                if not votes[id] then votes[id] = {all=0, keys={}, n=#order+1} order[#order+1] = id end
                local v = votes[id]
                v.all, v[key] = v.all+1, (v[key] or 0)+1
                if v[key] == 1 then v.keys[#v.keys+1] = key end
            end
        end
        for i in ipairs(cells) do vote(i, class[spec][i]) end
        for _, keys in ipairs(T.rows) do for _, key in ipairs(keys) do vote(key, class[spec].core[key] or {}) end end
    end
    table.sort(order, function(a, b)
        if votes[a].all ~= votes[b].all then return votes[a].all > votes[b].all end
        return votes[a].n < votes[b].n
    end)
    local entry = {core={}}
    for i in ipairs(cells) do entry[i] = {} end
    for _, id in ipairs(order) do
        local v, best = votes[id], nil
        for _, key in ipairs(v.keys) do if not best or v[key] > v[best] then best = key end end
        local list = entry[best] or entry.core[best]
        if not list then list = {} entry.core[best] = list end
        list[#list+1] = id
    end
    return entry
end

-- A changed matrix only counts from the player's own click on "Automatic" (zentrale #80). Until then login, new spells, talents and
-- another specialization go on with the version the keys were placed by. No number means version 1, the packages up to test.50.
-- B.gridBefore[n] has only the keys version n had differently from n+1.
function T.GridVersion()
    local newest, keypad = B.gridVersion or 1, B.Table(B.state) and B.state.keypad
    if B.keypadAsked then return newest end
    local used = B.Table(keypad) and B.Number(keypad.matrix) and keypad.matrix or 1
    return math.min(used, newest)
end
-- Whether this class and specialization has other keys now than in the version they were placed by.
function T.GridChanged(used)
    for n=(B.gridVersion or 1)-1,used,-1 do
        local before = B.gridBefore and B.gridBefore[n] and B.gridBefore[n][Store.Class()]
        if before and (before[Store.Spec()] or not B.Number(Store.Spec())) then return true end
    end
    return false
end
local older = {}
local function matrix(name)
    local class, version = B.gridSpells[name], T.GridVersion()
    for n=(B.gridVersion or 1)-1,version,-1 do
        local before = class and B.gridBefore[n][name]
        if before then
            older[before] = older[before] or {}
            local made = older[before][class]
            if not made then
                made = {}
                for spec, entry in pairs(class) do
                    local changes = before[spec]
                    if changes then
                        local copy = {core={}}
                        for i in ipairs(entry) do copy[i] = changes[i] or entry[i] end
                        for key, ids in pairs(entry.core) do copy.core[key] = ids end
                        for key, ids in pairs(changes.core or {}) do copy.core[key] = ids end
                        entry = copy
                    end
                    made[spec] = entry
                end
                older[before][class] = made
            end
            class = made
        end
    end
    return class
end

local shared = {}
local function profile(spec)
    local class = matrix(Store.Class())
    if not class then return end
    if class[spec] then return class[spec], class.ranks end
    shared[class] = shared[class] or common(class)
    return shared[class], class.ranks
end

-- The slots of the grid. Every one has its fixed role: what the matrix has no learned spell for stays empty (zentrale #77).
function G.Slot(slot)
    for _, cell in ipairs(cells) do if cell.slot == slot then return true end end
    return false
end

local function learnedSpell(learned, ranks, id)
    local list = ranks[id] or {id}
    for i=#list,1,-1 do
        local spell = learned(list[i], "grid", true)
        if spell then return spell end
    end
    if B.flyoutSpells and B.flyoutSpells[id] and B.Call(C_SpellBook and C_SpellBook.IsSpellKnown, id) == true and B.SpellName(id) then
        return {kind="spell", id=id, name=B.SpellName(id), category="grid"}
    end
end
function G.Learned(id) return learnedSpell(B.Spellbook(), {}, id) end

-- The spell of the matrix for a core key, the first one that is learned. Nothing else goes there.
local coreKeys = {}
for _, keys in ipairs(T.rows) do for _, key in ipairs(keys) do if key ~= "F" and key ~= "G" then coreKeys[key] = true end end end
function T.GridKey(key) return coreKeys[key] == true end
-- The matrix decides about a key the layout has no purpose for yet. A key the player set to free stays free.
function T.GridPurpose(key, purpose)
    if (key == "7" or key == "SHIFT-7") and (purpose == "unknown" or purpose == "free") then return "move" end
    return purpose == "extra" and "core" or purpose
end
function T.GridList(key, spec)
    local spells = profile(spec)
    return spells and spells.core[key] or {}
end
function T.GridCore(key, spec, learned, taken)
    local spells, ranks = profile(spec)
    local list = T.GridList(key, spec)
    local needs = spells and spells.needs and spells.needs[key]
    if needs and not learnedSpell(learned, ranks, needs) then return end
    -- Guardian: Growl only works as a bear and has 7 on that page. Without a form the same key runs (role "sprint or taunt").
    if key == "7" and list[1] == 6795 and T.FormSlot("7", 9) then list = {252216,1850} end
    for _, id in ipairs(list) do
        local spell = learnedSpell(learned, ranks, id)
        if spell and not taken(spell) then return spell end
    end
end

-- The own keys were placed by these roles, with "Automatic". Only then they follow them: a character from an older version keeps its
-- keys until that click.
function T.GridRoles()
    return B.keypadRun == "full" or B.Table(B.state.keypad) and B.state.keypad.roles == true
end

-- Until then a spell that already has an own place on the bars does not come to an empty key by itself.
function T.GridTaken(taken, family)
    if T.GridRoles() then return taken end
    local placed = {}
    for name, saved in pairs(S.Receipts()) do
        if B.Table(saved) and saved.kind == "spell" and S.Owns(name, saved.slot, raw(saved.slot)) then placed[family(saved.id)] = true end
    end
    return function(spell) return taken(spell) or placed[family(spell.id)] end
end

-- What an own key of the grid has to hold now: the spell of the matrix, nothing, or no change.
function T.GridFollow(item, plan, learned, taken, family, alive)
    local old = item.before
    local owned = item.slot and B.state.managed[item.slot]
    if not old or old.kind == "empty" or item.reason or item.shortcut or not T.GridKey(item.key) or not B.Table(owned) then return end
    local id = old.kind == "spell" and old.id
    if old.kind == "macro" and B.ReplacedSpell and B.Same(B.Read(item.slot), owned) then id = B.ReplacedSpell(owned, item.slot) or nil end
    local text = old.healBody and old.spell
    if not id and not text then return end
    local function own(other)
        return id and family(other.id) == family(id) or id and other.override == id or (text or B.SpellName(id)) == other.name
    end
    if not T.GridRoles() then
        if not old.grid then return end
        local spell = T.GridCore(item.key, plan.spec, learned, function(other) return family(other.id) ~= family(old.id) end)
        return spell and spell.id ~= old.id and spell or nil, true
    end
    local spell = T.GridCore(item.key, plan.spec, learned, function(other) return not own(other) and taken(other) end)
    if not spell then return alive and {kind="empty"} or nil, true end
    if not own(spell) or old.kind == "spell" and spell.id ~= old.id then return spell, true end
    return nil, true
end

-- The spellbook is there. An own spell that is not in it any more may then leave its slot.
function T.GridAlive(spec, learned)
    local spells, ranks = profile(spec)
    local function any(ids) for _, id in ipairs(ids) do if learnedSpell(learned, ranks, id) then return true end end end
    for i in ipairs(cells) do if spells and any(spells[i]) then return true end end
    for _, ids in pairs(spells and spells.core or {}) do if any(ids) then return true end end
    return false
end

-- Whether the matrix still has this spell on the cell, in any rank.
local function listed(ids, ranks, spell)
    for _, id in ipairs(ids) do
        if id == spell then return true end
        for _, rank in ipairs(ranks[id] or {}) do if rank == spell then return true end end
        if B.Call(C_Spell and C_Spell.GetOverrideSpell, id, 0, true) == spell then return true end
    end
    return false
end

-- Where every learned spell of the matrix has its key in this plan, as far as that key can take it. A copy of such a spell on
-- another key of the grid is misplaced: WoW copies the bars of the starter specialization, older versions used other keys
-- (zentrale #77). Returns the slot of the right key.
function T.GridHomes(p, plan, links)
    local ids, names = {}, {}
    local family = T.KeypadSpellFamily or function(id) return id end
    local function home(spell, slot)
        if B.Number(spell.id) then ids[family(spell.id)] = ids[family(spell.id)] or slot end
        if B.Number(spell.override) then ids[family(spell.override)] = ids[family(spell.override)] or slot end
        if B.Text(spell.name) then names[spell.name] = names[spell.name] or slot end
    end
    for _, item in ipairs(plan.items) do
        local after = item.slot and not item.formPage and item.after
        if after and after.kind == "spell" then home(after, item.slot)
        elseif after and after.kind == "macro" then home({id=after.classSpell, name=after.spell}, item.slot) end
    end
    local spells, ranks = profile(plan.spec)
    local learned = B.Spellbook()
    for i, cell in ipairs(cells) do
        local content = raw(cell.slot)
        local free = content and (content.kind == "empty" or content.kind == "spell" or G.Owner(cell.slot, content) or p.drop[cell.slot])
        if spells and free and not S.Reserved({view=p.view, plan=plan}, cell.slot) then
            for _, id in ipairs(spells[i]) do
                local want = not (stealthOnly[id] and cell.bar == 1) and learnedSpell(learned, ranks, id)
                if want then home(want, cell.slot) break end
            end
        end
    end
    return function(content)
        if not content or content.kind ~= "spell" or not B.Number(content.id) then return end
        return ids[family(content.id)] or names[B.SpellName(content.id) or ""]
    end
end

-- The own receipt that holds this slot.
function G.Owner(slot, content)
    for name in pairs(S.Receipts()) do if S.Owns(name, slot, content) then return name end end
end

-- Retail: the bear and the cat page of a druid show the same five spells on F8, F10, 8, 9 and 0 as the normal page, so these keys
-- never change with the form (zentrale #77). The seven core keys of those pages have their own plan.
local retail = Project.client == "Retail"
local function forms(p, list, chosen, homes)
    if not retail or Store.Class() ~= "DRUID" then return end
    for _, page in ipairs({9,7}) do
        for i, cell in ipairs(T.KnowsForm(page) and cells or {}) do
            local slot = (page-1)*12+cell.n
            local content = cell.bar == 1 and not S.Reserved(p, slot) and raw(slot)
            if content then
                local want, name = chosen[i], "grid:"..slot
                local own = S.Owns(name, slot, content)
                local key = B.labels[page == 9 and "bearPage" or "catPage"].." · "..T.Caption(chosen.keys[i])
                if want and (own or content.kind == "empty" and (p.mode == "full" or not S.Receipts()[name])) then
                    list[#list+1] = {supply=name, slot=slot, key=key, kind="spell", id=want.id, override=want.override, name=want.name}
                elseif want and p.mode == "full" and content.kind == "spell" and not same(content, want)
                    and p.copied(slot, content) then
                    list[#list+1] = {supply=name, slot=slot, key=key, kind="spell", id=want.id, override=want.override, name=want.name,
                        instead=content, adopt=true}
                elseif want and p.mode == "full" and content.kind ~= "empty" and not same(content, want) then
                    list[#list+1] = {key=key, note=want.name.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
                elseif not want and own and (p.mode == "full" or chosen.gone[i]) then
                    list[#list+1] = {supply=name, slot=slot, key=key, kind="empty"}
                end
            end
        end
    end
end

-- A page of its own for the main bar that repeats the normal one, macros included. `other(i, learned)` gives what differs there:
-- a spell, false for nothing, nil for the same as on bar 1.
local function mirror(p, list, page, prefix, label, other)
    local learned, planned = B.Spellbook(), {}
    for _, item in ipairs(p.plan.items) do
        if item.slot and not item.formPage and item.after then
            local macro = item.macro or item.extra
            planned[item.slot] = macro and {kind="macro", name=macro.name} or item.after
        end
    end
    for _, entry in ipairs(list) do if entry.slot and entry.kind then planned[entry.slot] = entry end end
    for i=1,12 do
        local slot, name = (page-1)*12+i, prefix..i
        local content = not S.Reserved(p, slot) and raw(slot)
        local want = other(i, learned)
        if want then want = {kind="spell", id=want.id, override=want.override, name=want.name}
        elseif want == nil then
            want = planned[i]
            if not want and not p.drop[i] and K.Own(i) then want = raw(i) end
            if want and want.kind == "macro" and not B.Text(want.name) or want and want.kind == "empty" then want = nil end
        end
        if content then
            local own, key = S.Owns(name, slot, content), label.." · "..caption("ACTIONBUTTON"..i, 1, i)
            if want and (own or content.kind == "empty" and (p.mode == "full" or not S.Receipts()[name])) then
                list[#list+1] = {supply=name, slot=slot, key=key, kind=want.kind, id=want.id, override=want.override,
                    name=want.name or want.kind == "spell" and B.SpellName(want.id) or nil, spell=want.spell or want.name, copy=true}
            elseif not want and own then list[#list+1] = {supply=name, slot=slot, key=key, kind="empty"} end
        end
    end
end

-- Retail: Moonkin Form. The casters find their normal page there. Feral and Guardian get Wrath and Starfire, everything else of
-- theirs would leave the form. F8 to 0 are the same on every page.
local owl = {[102]=true, [105]=true}
local owlRole = {{5176}, {197628,194153}}
function G.Moon(p, list)
    local page = T.MoonPage and G.On(p.mode) and T.MoonPage()
    if not page then return end
    mirror(p, list, page, "moon:", B.labels.moonPage, function(i, learned)
        if owl[p.plan.spec] or i >= 8 then return end
        for _, id in ipairs(owlRole[i] or {}) do
            local spell = learned(id, "grid", true)
            if spell then return spell end
        end
        return false
    end)
end

-- True for a spell the page of stealth takes, so that no list calls it one without a key.
function G.StealthHome(p)
    local own = T.StealthPage and G.On(p.mode) and T.StealthPage() and B.stealthSpells
    own = own and (own[p.plan.spec] or own[retail and 259 or 1])
    local homes, _, ranks = {}, profile(p.plan.spec)
    local learned = own and B.Spellbook()
    for _, ids in pairs(own or {}) do
        for _, id in ipairs(ids) do
            local spell = learnedSpell(learned, ranks or {}, id)
            if spell then homes[spell.id] = true break end
        end
    end
    return function(spell) return homes[spell.id] == true end
end

-- Stealth shows a page of its own as well, in Retail also Shadow Dance (zentrale #80). The spells that only work there replace the
-- button of bar 1 they belong to, everything else stays where the hand expects it, also in the middle of a fight.
function G.Stealth(p, list)
    local page = T.StealthPage and G.On(p.mode) and T.StealthPage()
    if not page then return end
    local spells = B.stealthSpells or {}
    local own, _, ranks = spells[p.plan.spec] or spells[retail and 259 or 1] or {}, profile(p.plan.spec)
    mirror(p, list, page, "stealth:", B.labels.stealthPage, function(i, learned)
        for _, id in ipairs(own[i] or {}) do
            local spell = learnedSpell(learned, ranks or {}, id)
            if spell then return spell end
        end
    end)
end

local function plan(p, list)
    if p.mode == "full" then
        local ready, short = G.Ready()
        p.grid = ready
        if short then
            list[#list+1] = {key=tr("Raster", "Grid"), note=tr("braucht zwölf Plätze je Leiste. Zuerst /nrf setup ausführen",
                "needs twelve slots per bar. Run /nrf setup first")}
        end
    end
    if not G.On(p.mode) then return end
    local spells, ranks = profile(p.plan.spec)
    if not spells then return end
    local learned = B.Spellbook()
    local full, chosen = p.mode == "full", {keys={}, gone={}}
    local there, mark = K.Utility.Present(p, list, retail, full or T.GridRoles())
    local homes = full and T.GridHomes(p, p.plan) or function() end
    local alive = T.GridAlive(p.plan.spec, learned)
    local waits = T.GridTaken(function() return false end, T.KeypadSpellFamily or function(id) return id end)
    for i, cell in ipairs(cells) do
        local slot, button, frame, name = cell.slot, _G[cell.button], _G[cell.frame], "grid:"..cell.slot
        local content = B.Table(button) and button.action == slot and B.Table(frame) and B.Call(frame.IsShown, frame) == true
            and raw(slot)
        local locked = content and S.Reserved(p, slot)
        if content and (full or not locked) then
            local want
            for _, id in ipairs(spells[i]) do
                want = not (stealthOnly[id] and cell.bar == 1) and learnedSpell(learned, ranks, id)
                if want then break end
            end
            chosen.gone[i] = not want and alive and T.GridRoles() -- The form pages let go of it together with the normal page.
            local before = content.kind == "spell" and G.Owner(slot, content) == name and content.id
            if before and not T.GridRoles() and not listed(spells[i], ranks, before) then want = nil end
            if want and not before and waits(want) then want = nil end
            local double = want and there(want) or false
            if double then want = nil end
            local empty = content.kind == "empty" or p.drop[slot] ~= nil
            local owner = not empty and G.Owner(slot, content)
            local key = caption(cell.command, cell.bar, cell.n)
            local entry = want and {supply=name, slot=slot, key=key, kind="spell", id=want.id, override=want.override, name=want.name}
            chosen.keys[i] = key
            -- Everything foreign was taken off before. What is still here are own keys WoW copied from the bars before.
            local gives = full and not empty and not owner and p.copied(slot, content)
            if entry and not locked and (owner == name or empty or full and owner or gives) then chosen[i] = want end
            if locked then
                if entry and not same(content, want) then
                    list[#list+1] = {key=key, note=want.name.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
                end
            elseif entry and gives then
                mark(want)
                entry.instead, entry.adopt = content, true
                list[#list+1] = entry
            elseif not entry and gives then
                list[#list+1] = {supply=name, slot=slot, key=key, kind="empty", instead=content}
            elseif entry and (owner == name or empty and (full or not S.Receipts()[name])) then
                mark(want)
                list[#list+1] = entry
            -- An own spell or item from before the grid gives way, and so does a spare spell of an older version once the
            -- matrix spell of that slot is learned (zentrale #77).
            elseif entry and owner and (full or owner:find("^util:") and not S.Receipts()[name]) then
                mark(want)
                entry.instead, entry.drops, entry.adopt = content, owner, true
                list[#list+1] = entry
            elseif entry and not empty and full then
                list[#list+1] = {key=key, note=want.name.."  ·  "..tr("Platz belegt, bleibt so", "slot in use, stays")}
            elseif not want and owner == name and (full or double or alive and T.GridRoles()) then -- On a core key now, or not learned any more.
                list[#list+1] = {supply=name, slot=slot, key=key, kind="empty"}
            end
        end
    end
    forms(p, list, chosen, homes)
end
table.insert(S.rules, 1, {plan=plan})
end)
