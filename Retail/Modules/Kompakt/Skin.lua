local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
local settings = config.account.ui
local K = UI.Kompakt
-- Aurora Kompakt, part two: the look of Blizzard's own frames (action buttons, player auras, chat,
-- quest tracker) and of the NoRushFlow strip and minimap. Everything here only changes how things are
-- drawn: no frame is moved, resized, hidden or re-parented, no setting or binding is written. Work
-- on foreign frames runs through UI.Foreign or guarded callbacks (pcall), so a changed template in a new patch skips that
-- piece instead of raising an error. Our own bookkeeping lives in weak tables, never on Blizzard frames.
-- The compact UI is always on (K.active is a constant true).
local Style = UI.Style
local pal = K.pal
local unpack = unpack or table.unpack
local weak = function() return setmetatable({}, {__mode = "k"}) end

local function fade(region)
    if not region or type(region) == "function" then return end
    if region.SetAlpha then region:SetAlpha(0) end
    if region.SetVertexColor then region:SetVertexColor(0, 0, 0, 0) end
end

-- One element of the skin must never stop the rest: every step runs under pcall, the first error of a
-- step is kept in K.skinErrors (for /nrf ui kompakt status and tests), the others carry on.
K.skinErrors = K.skinErrors or {}
local function try(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and #K.skinErrors < 20 then
        local line = label .. ": " .. tostring(err)
        for _, known in ipairs(K.skinErrors) do if known == line then return ok end end
        K.skinErrors[#K.skinErrors + 1] = line
    end
    return ok
end
-- A plate is built once per frame: the slot is claimed (false) before the build, so a failing build is
-- not retried at every skin pass (no half plates piling up) and a second pass never adds a duplicate.
local function plateOnce(store, key, label, build)
    if store[key] ~= nil then return store[key] or nil end
    store[key] = false
    local ok, plate = pcall(build)
    if ok then store[key] = plate
    elseif #K.skinErrors < 20 then K.skinErrors[#K.skinErrors + 1] = label .. ": " .. tostring(plate) end
    return ok and plate or nil
end
-- Plain SetFont (colour, shadow and flags stay) for Blizzard texts; only where Fira has the glyphs.
local function plainFont(region, size, flags)
    local file = K.FontFile()
    if not file or not region or type(region) == "function" or not region.SetFont then return end
    local _, current, currentFlags = region:GetFont()
    if not UI.Public(current) or type(current) ~= "number" then return end
    region:SetFont(file, size or current, flags or currentFlags or "")
end

---------------------------------------------------------------------------------------------------
-- Action buttons: dark square slot, thin rim, real icon cropped to the edge, readable key,
-- count and cooldown numbers. Size and position stay whatever the layout (Edit Mode) says.
---------------------------------------------------------------------------------------------------
local buttons = {
    {"ActionButton", 12}, {"MultiBarBottomLeftButton", 12}, {"MultiBarBottomRightButton", 12},
    {"MultiBarRightButton", 12}, {"MultiBarLeftButton", 12}, {"MultiBar5Button", 12},
    {"MultiBar6Button", 12}, {"MultiBar7Button", 12},
    {"StanceButton", NUM_STANCE_SLOTS or 10}, {"PetActionButton", NUM_PET_ACTION_SLOTS or 10},
}
local slotStyled = weak()
local gridVisible = false
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- Recheck at the point of use: a queued repaint or a post-hook can run
-- after the button stops accepting protected changes.
local function changeAllowed(frame) return frame:CanChangeProtectedState() end
local function canPaintSlot(frame)
    if inCombat() then return false end
    local ok, allowed = UI.Foreign(frame, changeAllowed)
    return ok and UI.Public(allowed) and allowed == true
end

-- A state picture of the slot (selection, mouse over, pressed, attack flash) as a flat colour over exactly the
-- slot: Blizzard's pictures are frames with their own, larger size and left gaps. Only textures; never in combat
-- (a texture of a secure button is anchored there), only while Blizzard's atlas is still on it.
local function flat(texture, slot, color, blend)
    if type(texture) ~= "table" or not texture.SetColorTexture then return end
    if texture.GetAtlas and not texture:GetAtlas() and texture.nrfFlat then return end
    texture.nrfFlat = true
    if texture.SetAllPoints then texture:SetAllPoints(slot) end
    -- The alpha belongs to the colour itself: the pet bar calls SetAlpha(1) on its checked texture,
    -- which would turn a white picture with a faint vertex alpha into a solid white square.
    if texture.SetTexCoord then texture:SetTexCoord(0, 1, 0, 1) end
    if texture.SetVertexColor then texture:SetVertexColor(1, 1, 1, 1) end
    texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    if blend and texture.SetBlendMode then texture:SetBlendMode(blend) end
end
local COOLDOWN_KEYS = {"cooldown", "Cooldown", "chargeCooldown"}
local MARK_KEYS = {"SpellHighlightTexture", "NewActionTexture"}
-- Shared tables: fitSlot follows every state update of every button. New ones per call were the largest source of
-- short-lived memory outside combat (#13).
local CHECKED, OVER, PUSHED, FLASH = {1, 1, 1, .14}, {1, 1, 1, .16}, {0, 0, 0, .40}, {.85, .15, .12, .38}
-- Icon, state pictures and cooldowns on exactly the slot area (no gaps between icon and rim).
local function fitSlot(slot)
    if not canPaintSlot(slot) then return end
    local icon = slot.icon or slot.Icon
    if type(icon) == "table" and icon.SetAllPoints then icon:SetAllPoints(slot) end
    -- Selected / active slot: only a quiet neutral lightening inside the slot, no line and no gold.
    flat(slot.GetCheckedTexture and slot:GetCheckedTexture(), slot, CHECKED)
    flat(slot.GetHighlightTexture and slot:GetHighlightTexture(), slot, OVER, "ADD")
    flat(slot.GetPushedTexture and slot:GetPushedTexture(), slot, PUSHED)
    flat(slot.Flash, slot, FLASH)
    for _, key in ipairs(MARK_KEYS) do
        local texture = slot[key]
        if type(texture) == "table" and texture.SetAllPoints then texture:SetAllPoints(slot) end
    end
    for _, key in ipairs(COOLDOWN_KEYS) do
        local cooldown = slot[key]
        if type(cooldown) == "table" and cooldown.SetAllPoints then cooldown:SetAllPoints(slot) end
    end
end
-- A picture of the game that stays invisible: alpha 0, and 0 again right after any later SetAlpha of the game.
local heldHidden = weak()
local function holdHidden(region, slot)
    if type(region) ~= "table" or not region.SetAlpha then return end
    if slot and not canPaintSlot(region) then return end
    fade(region)
    if heldHidden[region] then return end
    heldHidden[region] = true
    if hooksecurefunc then
        local busy
        pcall(hooksecurefunc, region, "SetAlpha", function(self, alpha)
            if slot and (not canPaintSlot(slot) or not canPaintSlot(self)) then return end
            if busy or not UI.Public(alpha) or alpha == 0 then return end
            busy = true
            self:SetAlpha(0)
            busy = false
        end)
    end
end

-- Only ordinary action slots have an action-page index. Never inspect the
-- action contents, macro, key binding or cooldown. Unknown means occupied.
local function vacant(slot)
    local index = slot.action
    if not UI.Public(index) then return false end
    local has = HasAction or (C_ActionBar and C_ActionBar.HasAction)
    if type(index) == "number" and index > 0 and has then
        local ok, value = pcall(has, index)
        if not ok or not UI.Public(value) then return false end
        if type(value) == "boolean" then return not value end
    end
    if type(slot.HasAction) == "function" then
        local ok, value = pcall(slot.HasAction, slot)
        if not ok or not UI.Public(value) then return false end
        if type(value) == "boolean" then return not value end
    end
    -- Some builds only expose the currently displayed icon. A nil texture
    -- on a still-shown icon is ambiguous during a page or vehicle change.
    local icon = slot.icon or slot.Icon
    if type(icon) == "table" and type(icon.IsShown) == "function" then
        local ok, shown = pcall(icon.IsShown, icon)
        if ok and UI.Public(shown) and shown == false then return true end
    end
    return false
end

-- Our own surfaces carry a solid colour and show their strength through the alpha of the texture. In combat
-- only that alpha changes: no colour, size, anchor or visibility, and nothing of the button itself.
local function tint(texture, color, combat)
    if not combat then texture:SetColorTexture(color[1], color[2], color[3], 1) end
    texture:SetAlpha(color[4] or 1)
end

-- Keep an existing shortcut legible over bright ground without turning
-- its entire empty slot opaque. Measure the rendered glyph box only; never
-- request key bindings or set a hotkey's text, position or visibility.
-- The plate is prepared outside combat for every slot with a key, so a page change in combat can show it.
local function keyPlate(slot, art, quiet, combat)
    local key = slot.HotKey
    local visible = false
    if type(key)=="table" and key.IsShown then
        local shown = key:IsShown()
        visible = UI.Public(shown) and shown and true or false
    end
    if visible and not combat and key.GetStringWidth and key.GetStringHeight then
        local w, h, sw, sh = key:GetStringWidth(), key:GetStringHeight(), slot:GetWidth(), slot:GetHeight()
        if UI.Public(w) and UI.Public(h) and UI.Public(sw) and UI.Public(sh)
            and type(w)=="number" and type(h)=="number" and type(sw)=="number" and type(sh)=="number"
            and w>0 and h>0 and sw>4 and sh>4 then
            if not art.tag then
                art.tag = slot:CreateTexture(nil,"BACKGROUND",nil,-6)
                art.tag:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -1, -1)
                art.tag:SetColorTexture(unpack(pal.plate))
            end
            art.tag:SetSize(math.min(math.ceil(w)+5, sw-2), math.min(math.ceil(h)+2, sh*.56))
        else visible = false end
    end
    if art.tag then art.tag:SetAlpha(quiet and visible and 1 or 0) end
end

local function paintSlot(slot, editing)
    local art = slotStyled[slot]
    local combat = inCombat()
    if not art or (combat and not art.ordinary) or (not combat and not canPaintSlot(slot)) then return end
    local fill, edge = pal.slot or pal.plate, pal.rim
    if art.ordinary and pal.vacant and vacant(slot) then
        if gridVisible or editing then fill, edge = pal.slotGrid, pal.gridRim
        else fill, edge = pal.vacant, pal.vacantRim end
    end
    if fill ~= art.fill or (art.alphaOnly and not combat) then
        tint(art.back, fill, combat)
        for _, line in ipairs(art.lines) do tint(line, edge, combat) end
        art.fill, art.alphaOnly = fill, combat and true or nil
    end
    if art.ordinary then pcall(keyPlate, slot, art, fill == pal.vacant or fill == pal.slotGrid, combat) end
end

local function editingBars()
    local editor = EditModeManagerFrame
    if not editor or not editor.IsShown then return false end
    local ok, shown = UI.Foreign(editor, function(f) return f:IsShown() end)
    return ok and UI.Public(shown) and shown == true
end

-- Also in combat: a page change (cat form, stealth, vehicle) swaps which slots are empty.
local function paintSlots()
    local editing = editingBars()
    local function paint(slot) paintSlot(slot, editing) end
    for slot, art in pairs(slotStyled) do
        if art.ordinary then UI.Foreign(slot, paint) end
    end
end

local function styleSlotBody(slot, ordinary)
        if not canPaintSlot(slot) then return end
        if not slotStyled[slot] then
            local back = slot:CreateTexture(nil, "BACKGROUND", nil, -7)
            back:SetAllPoints(slot)
            slotStyled[slot] = {back = back, ordinary = ordinary,
                lines = K.Rim(slot, pal.rim, "OVERLAY", 6) or {}}
            -- Square icon: take the rounded mask off once.
            local icon = slot.icon or slot.Icon
            if icon and slot.IconMask and icon.RemoveMaskTexture then pcall(icon.RemoveMaskTexture, icon, slot.IconMask) end
            -- Blizzard re-applies its pictures when the state changes: put ours back (never in combat).
            if hooksecurefunc then
                for _, method in ipairs({"UpdateState", "SetChecked"}) do
                    if type(slot[method]) == "function" then
                        pcall(hooksecurefunc, slot, method, function(self)
                            if not inCombat() then fitSlot(self) end
                        end)
                    end
                end
            end
        end
        fade(slot.SlotArt)
        fade(slot.SlotBackground)
        -- Extra action / zone ability buttons: the riveted frame and banner picture.
        holdHidden(slot.style, slot)
        holdHidden(slot.Style, slot)
        fade(slot.NormalTexture)
        if slot.GetNormalTexture then fade(slot:GetNormalTexture()) end
        local icon = slot.icon or slot.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if slot.HotKey then K.Font(slot.HotKey, K.Size("key"), "OUTLINE") end
        if slot.Count then K.Font(slot.Count, K.Size("count"), "OUTLINE") end
        if slot.Name then K.Font(slot.Name, K.Size("small"), "OUTLINE") end
        for _, key in ipairs(COOLDOWN_KEYS) do
            local cooldown = slot[key]
            if type(cooldown) == "table" then
                if cooldown.SetUseCircularEdge then cooldown:SetUseCircularEdge(false) end
                if key ~= "chargeCooldown" then
                    local name = K.FontName(K.Size("cooldown"), "OUTLINE")
                    if name and cooldown.SetCountdownFont then cooldown:SetCountdownFont(name) end
                    -- Square swipe over the whole slot (the game's swipe picture is the rounded icon shape).
                    if cooldown.SetSwipeTexture then cooldown:SetSwipeTexture(WHITE) end
                    if cooldown.SetSwipeColor then cooldown:SetSwipeColor(0, 0, 0, .72) end
                end
            end
        end
        fitSlot(slot)
        paintSlot(slot, editingBars())
end
local function styleSlot(button, ordinary)
    UI.Foreign(button, function(slot)
        local name = slot.GetName and slot:GetName()
        try("slot " .. tostring(UI.Public(name) and name or "?"), styleSlotBody, slot, ordinary)
    end)
end

-- Extra action button and the zone ability buttons (the pool of ZoneAbilityFrame's container) get the same look.
-- Only textures; changed outside combat, afterwards when the game re-sets them.
local zoneHooked
-- Textures of the game that belong to the riveted frame / banner of these buttons (the file name tells).
local FRAME_PICTURES = {"extrabutton", "spellpush", "unitpoweralt", "quickslot"}
local function holdFramePictures(slot)
    if type(slot) ~= "table" or not slot.GetRegions then return end
    for _, region in ipairs({slot:GetRegions()}) do
        if type(region) == "table" and region.GetObjectType and region:GetObjectType() == "Texture" and region.GetTexture then
            local file = region:GetTexture()
            if type(file) == "string" then
                file = file:lower()
                for _, word in ipairs(FRAME_PICTURES) do
                    if file:find(word, 1, true) then holdHidden(region) break end
                end
            end
        end
    end
end
local function styleSpecialButtons()
    if inCombat() then return end
    try("extra button", function()
        local extra = _G.ExtraActionButton1
        styleSlot(extra)
        UI.Foreign(extra, holdFramePictures)
    end)
    try("zone ability", function()
        UI.Foreign(_G.ZoneAbilityFrame, function(frame)
            -- The banner / riveted frame of the whole frame (not of a button): Blizzard sets it again at each update.
            holdHidden(frame.Style)
            local container = frame.SpellButtonContainer
            if type(container) == "table" and container.EnumerateActive then
                for spell in container:EnumerateActive() do
                    styleSlot(spell)
                    UI.Foreign(spell, holdFramePictures)
                end
            end
            if not zoneHooked and hooksecurefunc and type(frame.UpdateDisplayedZoneAbilities) == "function" then
                zoneHooked = true
                pcall(hooksecurefunc, frame, "UpdateDisplayedZoneAbilities", function()
                    if not inCombat() then try("zone ability update", styleSpecialButtons) end
                end)
            end
        end)
    end)
end

local function styleActionButtons()
    if inCombat() then return end
    for _, entry in ipairs(buttons) do
        try("bar " .. entry[1], function()
            local ordinary = entry[1] ~= "PetActionButton" and entry[1] ~= "StanceButton"
            for index = 1, entry[2] do styleSlot(_G[entry[1] .. index], ordinary) end
        end)
    end
    try("special buttons", styleSpecialButtons)
end

---------------------------------------------------------------------------------------------------
-- Player buffs and debuffs (Blizzard's own frames, kept where they are).
---------------------------------------------------------------------------------------------------
-- New decoration never needs to touch a protected frame. A missing method
-- on an older *own* object is fine; unreadable foreign state is not.
-- Everything below belongs to the rest of the screen, never to the action bars above. With the Forever look (zentrale #52) it
-- gets the tones and the face of that look; the names above keep the ones of the action bars.
local look = UI.LookStyle
local tones = look and look.look
local pal = not look and pal or setmetatable({
    plate = {.055, .059, .047, .40}, header = {.118, .11, .08, .52}, section = {.118, .11, .08, .34},
    rim = tones.edge, ink = tones.ink, muted = tones.dim, accent = tones.gold, track = look.Color.mapEdge,
}, {__index = pal})
local function write(region, size, flags, color)
    if look then return look.Face(region, size, color, flags) end
    return K.Font(region, size, flags, color)
end

local function protected(f)
    if type(f.IsProtected) == "function" then
        local value = f:IsProtected()
        if not UI.Public(value) or value then return true end
    end
    return false
end
local function locked(f) return inCombat() or protected(f) end
local plates, outlines = weak(), weak()
local function backdrop(f, role, relative, bleed)
    if not f or not f.CreateTexture or locked(f) then return end
    if plates[f] then return plates[f] end
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    if bleed then
        -- Paint across the narrow spacer above an occupied module. Never
        -- resize the quest block or stretch across the empty tracker column.
        bg:SetPoint("TOPLEFT", relative or f, "TOPLEFT", 0, bleed)
        bg:SetPoint("BOTTOMRIGHT", relative or f, "BOTTOMRIGHT", 0, -4)
    else
        bg:SetAllPoints(relative or f)
    end
    bg:SetColorTexture(unpack(role))
    plates[f] = bg
    return bg
end
-- A single one-point seam around the *painted* rectangle. One set of
-- textures per host, including on repeated layout and quest updates.
local function hairline(f, icon, role, inset, sides)
    if outlines[f] or not f.CreateTexture or locked(f) then return end
    local edges, d = {}, inset or 0
    for _, side in ipairs(sides or {"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = f:CreateTexture(nil, "OVERLAY", nil, -7)
        local horizontal = side == "TOP" or side == "BOTTOM"
        local a = horizontal and side.."LEFT" or "TOP"..side
        local b = horizontal and side.."RIGHT" or "BOTTOM"..side
        local x, y = side == "RIGHT" and -d or d, side == "BOTTOM" and d or -d
        edge:SetPoint(a, icon, a, horizontal and d or x, horizontal and y or -d)
        edge:SetPoint(b, icon, b, horizontal and -d or x, horizontal and y or d)
        if horizontal then edge:SetHeight(1) else edge:SetWidth(1) end
        edge:SetColorTexture(unpack(role or pal.rim))
        edges[#edges+1] = edge
    end
    outlines[f] = edges
end
local function styleMicroMenu()
    if look or inCombat() then return end -- NativeLook.lua draws the symbols
    -- Keep Blizzard's actual icons, flashes, tooltips and hit targets.
    for _, name in ipairs({"CharacterMicroButton", "ProfessionMicroButton", "PlayerSpellsMicroButton",
        "SpellbookMicroButton", "TalentMicroButton", "AchievementMicroButton", "QuestLogMicroButton",
        "GuildMicroButton", "LFDMicroButton", "CollectionsMicroButton", "EJMicroButton", "StoreMicroButton",
        "MainMenuMicroButton", "HousingMicroButton", "HelpMicroButton"}) do
        UI.Foreign(_G[name], function(f) hairline(f, f) end)
    end
end

-- Tooltips of the micro menu: Shared/Modules/MenuTooltip.lua. What a high one must not cover:
local function hookMenuTooltip()
    if not look then return end
    NRF.InstallMenuTooltip(UI.Public, function()
        local list, tracker = {}, _G.ObjectiveTrackerFrame
        for _, module in pairs(tracker and type(tracker.modules) == "table" and tracker.modules or {}) do
            if type(module) == "table" then list[#list + 1] = module end
        end
        for _, frame in ipairs({tracker and tracker.Header or false, _G.ZygorGuidesViewerFrame or false,
            _G.NoRushFlowRetailGuide or false, _G.NoRushFlowForeverGuide or false}) do list[#list + 1] = frame end
        return list
    end)
end

local durationPlates = weak()
local function durationBacking(f)
    local duration = f.Duration
    if not duration or type(duration.IsShown) ~= "function" or not f.CreateTexture then return end
    local visible = duration:IsShown()
    if not UI.Public(visible) then return end
    local plate = durationPlates[f]
    if visible and not plate then
        plate = f:CreateTexture(nil, "BACKGROUND", nil, -4)
        -- Follow the native icon horizontally, the native timer vertically.
        -- Do not measure or reformat the remaining (possibly secret) time.
        if f.Icon and f.Icon.GetWidth then
            plate:SetPoint("TOP", duration, "TOP", 0, 0)
            plate:SetPoint("BOTTOM", duration, "BOTTOM", 0, 0)
            local w = f.Icon:GetWidth()
            if UI.Public(w) and type(w)=="number" and w>0 then plate:SetWidth(w)
            else plate:SetAllPoints(duration) end
        else
            plate:SetAllPoints(duration)
        end
        plate:SetColorTexture(unpack(pal.plate))
        durationPlates[f] = plate
    end
    if plate then plate:SetShown(visible) end
end
local function styleAura(button, harmful)
    UI.Foreign(button, function(aura)
        if locked(aura) then return end
        local icon = aura.Icon
        if icon and icon.SetTexCoord then icon:SetTexCoord(.07, .93, .07, .93) end
        if aura.Duration then
            local size = K.Size("aura")
            if not harmful then
                size = math.max(10, size - 1)
                if aura.Duration.SetJustifyH then aura.Duration:SetJustifyH("CENTER") end
            end
            K.Font(aura.Duration, size, "OUTLINE")
        end
        if aura.Count then K.Font(aura.Count, K.Size("aura"), "OUTLINE") end
        -- Retain the native icon and timer colour. Harmful auras keep their dispel border.
        if not harmful then
            if icon then hairline(aura, icon) end
            durationBacking(aura)
            if aura.Border and type(aura.Border) ~= "function" then fade(aura.Border) end
            if aura.Duration and aura.Duration.SetShadowOffset then
                aura.Duration:SetShadowColor(0, 0, 0, .9)
                aura.Duration:SetShadowOffset(1, -1)
            end
        end
    end)
end

local function styleAuras()
    if look then return end -- NativeLook.lua dresses them
    for _, entry in ipairs({{"BuffFrame", false}, {"DebuffFrame", true}}) do
        UI.Foreign(_G[entry[1]], function(frame)
            local list = frame.auraFrames
            if type(list) ~= "table" then return end
            for _, button in ipairs(list) do styleAura(button, entry[2]) end
        end)
    end
end

---------------------------------------------------------------------------------------------------
-- Retail uses the dock's real scrolling frames. A small footer below them
-- mirrors Forever. Only the two glyphs and the text links have click areas.
local Shape = NRF.KompaktShape
local function dim(color, alpha) return {color[1], color[2], color[3], alpha} end
local styleChat, refreshChat
do
    local footer, anchor, countText, scale
    local links, windows, dimmed, inputs, visited = {}, weak(), weak(), weak(), weak()
    local hiddenArt, kept = weak(), weak()
    local lastPass, hold, pending = 0, 0, true
    local gold = {.98, .85, .56}
    local side = {"ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceMuteButton",
        "ChatFrameToggleVoiceDeafenButton", "QuickJoinToastButton"}
    local edges = {"Background","TopLeftTexture","TopRightTexture","BottomLeftTexture","BottomRightTexture",
        "TopTexture","BottomTexture","LeftTexture","RightTexture"}
    local editParts = {"Left","Mid","Right","FocusLeft","FocusMid","FocusRight"}
    local function safe(f)
        if not UI.Public(f) or type(f) ~= "table" then return false end
        if not f.IsForbidden then return true end
        local forbidden = f:IsForbidden()
        return UI.Public(forbidden) and not forbidden
    end
    local function shown(f)
        if not safe(f) then return false end
        local test = f.IsVisible or f.IsShown
        if not test then return false end
        local v = test(f)
        return UI.Public(v) and v == true
    end
    local function over(f, ...)
        if not shown(f) or not f.IsMouseOver then return false end
        local v = f:IsMouseOver(...)
        return UI.Public(v) and v == true
    end
    -- Keep native alpha changes made while the dock is folded. No global
    -- texture hooks, no alpha on the message frame or its scrolling lines.
    local function mute(f)
        if not safe(f) or not f.GetAlpha or not f.SetAlpha or (inCombat() and protected(f)) then return end
        visited[f] = lastPass
        local a = f:GetAlpha()
        if UI.Public(a) and type(a) == "number" and a > 0 then
            dimmed[f] = a
            f:SetAlpha(0)
        end
    end
    local function restore(f)
        if not safe(f) or (inCombat() and protected(f)) then return end
        local a = f:GetAlpha()
        if not UI.Public(a) then return end
        if a == 0 then f:SetAlpha(dimmed[f]) end
        dimmed[f], visited[f] = nil, nil
    end
    -- FCF fades shown textures on every frame, faster than our 50 ms refresh.
    -- Hide only dock art. Let Blizzard own its alpha and skip already hidden art.
    local function hideArt(region)
        if not safe(region) or protected(region) then return end
        if not hiddenArt[region] then
            local texture = region.IsObjectType and region:IsObjectType("Texture")
            if not UI.Public(texture) or not texture then return end
        end
        local visible = region:IsShown()
        if not UI.Public(visible) then return end
        if visible then region:Hide()
        elseif not hiddenArt[region] then return end
        hiddenArt[region] = lastPass
    end
    local function restoreArt(region)
        if not safe(region) or protected(region) then return end
        region:Show()
        hiddenArt[region] = nil
    end
    local function restoreWindow(f)
        if not safe(f) or (inCombat() and protected(f)) then return end
        local old = windows[f]
        if old.fading ~= nil then f:SetFading(old.fading) end
        if old.time then f:SetTimeVisible(old.time) end
        if old.file then f:SetFont(old.file, old.size, old.flags) end
        if old.spacing then f:SetSpacing(old.spacing) end
        if old.shadow then f:SetShadowColor(unpack(old.shadow)); f:SetShadowOffset(unpack(old.offset)) end
        windows[f] = nil
    end
    local function release(all)
        for region, pass in pairs(hiddenArt) do
            if all or pass ~= lastPass then pcall(restoreArt, region) end
        end
        for f in pairs(dimmed) do
            if all or visited[f] ~= lastPass then pcall(restore, f) end
        end
        for f, old in pairs(windows) do
            if all or old.pass ~= lastPass then pcall(restoreWindow, f) end
        end
        for _, art in pairs(inputs) do
            if all or art.pass ~= lastPass then art.fill:Hide(); art.line:Hide() end
        end
        if all and footer then footer:Hide() end
    end
    local function updateFriends()
        if not countText then return end
        local total = 0
        if BNGetNumFriends then
            local _, online = BNGetNumFriends()
            if UI.Public(online) and type(online) == "number" then total = online end
        end
        if C_FriendList and C_FriendList.GetNumOnlineFriends and
            (not C_FriendList.IsLegacyFriendSystemEnabled or C_FriendList.IsLegacyFriendSystemEnabled()) then
            local online = C_FriendList.GetNumOnlineFriends()
            if UI.Public(online) and type(online) == "number" then total = total + online end
        end
        countText:SetText(tostring(total))
    end
    local function glyph(parent, kind, x)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(23,22)
        b:SetPoint("LEFT", parent, "LEFT", x, 0)
        local art = Shape.Glyph(b, kind, pal.ink, 1.5, 27)
        if art then
            b:SetScript("OnEnter",function() art:SetColor(gold) end)
            b:SetScript("OnLeave",function() art:SetColor(pal.ink) end)
        end
        return b
    end
    local function build(frame)
        if not footer then
            footer = CreateFrame("Frame", nil, UIParent)
            footer:SetSize(80,22)
            footer:EnableMouse(false)
            footer:SetFrameStrata("HIGH")
            footer:Hide()
            local bubble = glyph(footer, "bubble", 0)
            bubble:SetScript("OnClick", function() refreshChat(0) end)
            if ToggleFriendsFrame then
                local friends = glyph(footer, "contacts", 30)
                countText = UI.UnitText(friends, 14, "LEFT", 23, 0, unpack(pal.ink))
                friends:SetScript("OnClick",function() ToggleFriendsFrame(FRIEND_TAB_FRIENDS) end)
                pcall(updateFriends)
            end
        end
        if anchor ~= frame then
            footer:ClearAllPoints()
            footer:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 4, -5)
            anchor = frame
        end
        scale = math.max(.85, math.min(1.15, UIParent:GetHeight()/1080))
        footer:SetScale(scale)
        pending = true
    end
    local function clickLink(b, button)
        local tab = b.tab
        if safe(tab) and tab.Click then
            -- Let the real tab own selection, alert clearing, chat target and menu.
            tab:Click(button)
        elseif b.chat and FCF_SelectDockFrame and button == "LeftButton" then
            FCF_SelectDockFrame(b.chat)
        end
        pending = true
        refreshChat(0)
    end
    local function navigation()
        local x, n = countText and 84 or 32, 0
        local width = anchor:GetWidth()/scale
        for i=1,NUM_CHAT_WINDOWS or 10 do
            local key = "ChatFrame"..i
            local chat, tab = _G[key], _G[key.."Tab"]
            if windows[chat] and windows[chat].pass == lastPass and safe(tab) then
                local label = GetChatWindowInfo and GetChatWindowInfo(i)
                if not UI.Public(label) then return false end
                if not label and tab.GetText then label = tab:GetText() end
                if not UI.Public(label) or type(label) ~= "string" or label == "" then return false end
                n = n+1
                local b = links[n]
                if not b then
                    b = CreateFrame("Button", nil, footer)
                    b.text = UI.UnitText(b, 14, "CENTER", 0, 0, unpack(gold))
                    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
                    b:SetScript("OnClick", clickLink)
                    b:SetScript("OnEnter",function(self) self.text:SetTextColor(unpack(pal.ink)) end)
                    b:SetScript("OnLeave",function(self) self.text:SetTextColor(unpack(gold)) end)
                    if n > 1 then
                        local dot = UI.UnitText(b, 14, "LEFT", -11, 0, unpack(gold))
                        dot:SetText("·")
                    end
                    links[n] = b
                end
                b.tab, b.chat = tab, chat
                b.text:SetText(label)
                local w = b.text:GetStringWidth()+6
                if x+w > width then return false end
                b:ClearAllPoints()
                b:SetSize(w,22)
                b:SetPoint("LEFT",footer,"LEFT",x,0)
                b:Show()
                x = x+w+18
            end
        end
        for i=n+1,#links do links[i]:Hide() end
        return n>0
    end
    -- Blizzard measures the channel name whenever it changes and starts the text behind it. So the face has to be there
    -- before the line opens for the first time, as on Forever. Set on the open line it made "Say:" wider than the room
    -- measured for it, and the cursor stood in the colon (zentrale #77). A line that is open already gets its room here.
    local dressed = weak()
    local function dress(text)
        look.Face(text,15*scale)
        text:SetShadowColor(0,0,0,1)
        text:SetShadowOffset(1,-1)
    end
    local function textRoom(box)
        local room = 15
        for _,name in ipairs({"header","headerSuffix","languageHeader"}) do
            local text = box[name]
            if text and (name == "header" or text:IsShown()) then room = room+text:GetWidth() end
        end
        local _, right, top, bottom = box:GetTextInsets()
        box:SetTextInsets(room,right,top,bottom)
    end
    local function dressEdit(box)
        if dressed[box] or inCombat() then return end
        dressed[box] = true
        pcall(dress,box)
        for _,name in ipairs({"header","headerSuffix","languageHeader","prompt","NewcomerHint"}) do
            if box[name] then UI.Foreign(box[name],dress) end
        end
        -- A name the client keeps secret cannot be measured. Blizzard does it at the next change.
        pcall(textRoom,box)
    end
    local function editLine(key, box, focused)
        for _, part in ipairs(editParts) do
            local field = part:sub(1,1):lower()..part:sub(2)
            mute(_G[key.."EditBox"..part] or box[field])
        end
        if look then dressEdit(box) end
        if not focused then
            -- Its alpha, header, focus and keyboard input remain Blizzard-owned.
            return
        end
        -- Attached to the actual edit box so moving or resizing the dock cannot
        -- separate the plate from the cursor. Leave every font string untouched.
        local art = inputs[box]
        if look then
            -- The line of the Forever input: no plate, a gold foot and a shadow that carries the text.
            if not art and not inCombat() then
                local line = box:CreateTexture(nil,"BORDER")
                line:SetPoint("BOTTOMLEFT",12,5)
                line:SetPoint("BOTTOMRIGHT",-12,5)
                line:SetHeight(1)
                line:SetColorTexture(.843,.725,.494,.75)
                art = {fill=line, line=line}
                inputs[box] = art
            end
            if art then art.pass = lastPass; art.line:Show() end
            return
        end
        if not art and not (inCombat() and protected(box)) then
            local fill = box:CreateTexture(nil,"BACKGROUND",nil,-7)
            fill:SetPoint("TOPLEFT",box,"TOPLEFT",5,-4)
            fill:SetPoint("BOTTOMRIGHT",box,"BOTTOMRIGHT",-5,4)
            fill:SetColorTexture(pal.plate[1],pal.plate[2],pal.plate[3],.73)
            local line = box:CreateTexture(nil,"BACKGROUND",nil,-6)
            line:SetPoint("BOTTOMLEFT",fill,"BOTTOMLEFT")
            line:SetPoint("BOTTOMRIGHT",fill,"BOTTOMRIGHT")
            line:SetHeight(1)
            line:SetColorTexture(pal.accent[1],pal.accent[2],pal.accent[3],.53)
            art = {fill=fill, line=line}
            inputs[box] = art
        end
        if art then art.pass = lastPass; art.fill:Show(); art.line:Show() end
    end
    local function styleWindow(f)
        local old = windows[f]
        if not old then
            old = {}
            windows[f] = old
            pending = true
            if f.GetFont and f.SetFont and K.FontFile() then
                local file,size,flags = f:GetFont()
                if UI.Public(file) and file and UI.Public(size) and type(size)=="number" and UI.Public(flags) then
                    old.file,old.size,old.flags = file,size,flags or ""
                    plainFont(f,15*scale)
                end
            end
            if f.GetSpacing and f.SetSpacing then
                local v=f:GetSpacing()
                if UI.Public(v) and type(v)=="number" then old.spacing=v; f:SetSpacing(5*scale) end
            end
            if f.GetShadowColor and f.GetShadowOffset and f.SetShadowColor and f.SetShadowOffset then
                old.shadow,old.offset={f:GetShadowColor()},{f:GetShadowOffset()}
                f:SetShadowColor(0,0,0,.95)
                f:SetShadowOffset(1,-1)
            end
            if f.GetFading and f.SetFading then
                local v=f:GetFading()
                if UI.Public(v) and type(v)=="boolean" then old.fading=v or kept[f]==true; kept[f]=nil end
            end
            if f.GetTimeVisible and f.SetTimeVisible then
                local v=f:GetTimeVisible()
                if UI.Public(v) and type(v)=="number" and v~=10 then old.time=v; f:SetTimeVisible(10) end
            end
        end
        old.pass = lastPass
        return old
    end
    local function focused(box)
        if not safe(box) or not box.HasFocus then return false end
        local value = box:HasFocus()
        if not UI.Public(value) then error("focus unavailable") end
        return value == true
    end
    local function near(f) return over(f,40,-44,-46,18) end
    -- Dungeons, raids, scenarios and PvP: messages stay readable all the time (zentrale #52). Outside, release and the
    -- normal pass bring the saved fading back by themselves.
    local function together()
        if not IsInInstance then return false end
        local inside, kind = IsInInstance()
        return UI.Public(inside) and inside == true and UI.Public(kind) and kind ~= "none" and kind ~= "neighborhood" and kind ~= "interior"
    end
    local function apply()
        if settings.enabled == false or settings.blizzardSkin == false or not safe(anchor)
            or anchor ~= _G.ChatFrame1 or shown(EditModeManagerFrame) or MOVING_CHATFRAME then return false end
        local typing, reading, active, native = false, false, false, false
        local getActive = ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
        local edit = getActive and getActive()
        if not UI.Public(edit) then return false end
        for i=1,NUM_CHAT_WINDOWS or 10 do
            local key = "ChatFrame"..i
            local f = _G[key]
            if safe(f) and (f==anchor or (UI.Public(f.isDocked) and f.isDocked)) then
                if inCombat() and protected(f) then return false end
                local old = styleWindow(f)
                old.key, old.tab, old.box = key, _G[key.."Tab"], f.editBox or _G[key.."EditBox"]
                old.typing = focused(old.box) or (edit and edit==old.box and shown(edit))
                typing = typing or old.typing
                if shown(f) then
                    active = true
                    local pad = f.HasGamepadFocus and f:HasGamepadFocus()
                    if not UI.Public(pad) or pad then return false end
                    local bottom = f.AtBottom or f.IsAtBottom
                    local scrolled = bottom and bottom(f)
                    local selecting = f.IsSelectingText and f:IsSelectingText()
                    if not UI.Public(scrolled) or not UI.Public(selecting) then return false end
                    reading = reading or near(f) or scrolled==false or selecting==true
                        or over(f.ScrollBar) or over(f.ScrollToBottomButton)
                end
                if over(old.tab) or over(f.buttonFrame or _G[key.."ButtonFrame"]) then native = true end
            end
        end
        if not active then return false end
        for _,name in ipairs(side) do if over(_G[name]) then native = true end end
        reading = reading or native or over(footer)
        if reading and not typing and IsShiftKeyDown and IsShiftKeyDown() then return false end
        local showLinks = reading and not native and not typing
        footer:SetShown(not typing and not native)
        if showLinks then
            if pending and not navigation() then native = true; footer:Hide() else pending = false end
        else
            for _,b in ipairs(links) do b:Hide() end
            pending = true
        end
        local stay = together()
        for f,old in pairs(windows) do
            if old.pass == lastPass then
                local open = reading or typing or hold>0 or stay
                -- Let Blizzard display new messages normally, even at rest. Never
                -- read the log, hook AddMessage, scroll or hide the frame.
                if old.open ~= open or (old.fading ~= nil and f:GetFading() == open) then
                    if old.fading ~= nil then f:SetFading(not open)
                    elseif open and f.ResetAllFadeTimes then f:ResetAllFadeTimes() end
                    old.open = open
                end
                for _,suffix in ipairs(edges) do
                    hideArt(_G[old.key..suffix] or f[suffix])
                    hideArt(_G[old.key.."ButtonFrame"..suffix])
                end
                if not native then
                    local tab = old.tab
                    local alert = safe(tab) and ChatFrameUtil and ChatFrameUtil.IsTabAlerting and ChatFrameUtil.IsTabAlerting(tab)
                    if UI.Public(alert) and not alert and not (safe(tab) and shown(tab.glow)) then mute(tab) end
                    mute(f.buttonFrame or _G[old.key.."ButtonFrame"])
                    mute(f.ResizeButton)
                    if not reading then mute(f.ScrollBar); mute(f.ScrollToBottomButton) end
                end
                if safe(old.box) then editLine(old.key,old.box,old.typing) end
            else pending = true end
        end
        if not native then
            for _,name in ipairs(side) do mute(_G[name]) end
        end
        return true
    end
    -- While the game's own chat shows (gamepad, narrow window, a value the client hides in a fight) the same rule holds.
    local function keepReadable()
        if settings.enabled == false or settings.blizzardSkin == false or not together() then
            for f in pairs(kept) do kept[f] = nil; if safe(f) then f:SetFading(true) end end
            return
        end
        for i=1,NUM_CHAT_WINDOWS or 10 do
            local f = _G["ChatFrame"..i]
            if safe(f) and not windows[f] and (i==1 or (UI.Public(f.isDocked) and f.isDocked)) and f.GetFading then
                local v = f:GetFading()
                if UI.Public(v) and v == true then f:SetFading(false); kept[f] = true end
            end
        end
    end
    function refreshChat(dt)
        if not footer then return end
        hold = math.max(0,hold-dt)
        lastPass = lastPass+1
        local ok, applied = pcall(apply)
        if not ok or not applied then pending = true end
        release(not ok or not applied)
        pcall(keepReadable)
    end
    local social = {FRIENDLIST_UPDATE=true, BN_FRIEND_INFO_CHANGED=true, BN_FRIEND_ACCOUNT_ONLINE=true,
        BN_FRIEND_ACCOUNT_OFFLINE=true, BN_CONNECTED=true, BN_DISCONNECTED=true, PLAYER_ENTERING_WORLD=true}
    local watch
    function styleChat()
        if not safe(_G.ChatFrame1) or inCombat() then return end
        build(_G.ChatFrame1)
        if not watch then
            watch = CreateFrame("Frame")
            for event in pairs(social) do pcall(watch.RegisterEvent,watch,event) end
            for _,event in ipairs({"UPDATE_CHAT_WINDOWS","UPDATE_FLOATING_CHAT_WINDOWS","CHAT_MSG_WHISPER",
                "CHAT_MSG_BN_WHISPER","CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER",
                "CHAT_MSG_RAID_WARNING","CHAT_MSG_INSTANCE_CHAT","CHAT_MSG_INSTANCE_CHAT_LEADER","PARTY_INVITE_REQUEST","READY_CHECK"}) do
                pcall(watch.RegisterEvent,watch,event)
            end
            watch:SetScript("OnEvent",function(_,event)
                if social[event] then pcall(updateFriends)
                elseif event=="UPDATE_CHAT_WINDOWS" or event=="UPDATE_FLOATING_CHAT_WINDOWS" then pending=true
                else hold=10 end
                refreshChat(0)
            end)
        end
        refreshChat(0)
    end
end

-- Quest tracker: no header banners, Fira text, accent coloured headers.
---------------------------------------------------------------------------------------------------
local headerLine = weak()
-- Fold marks (the red button next to "All objectives", the minus of every section): the game's pictures stay
-- invisible, a smooth drawn minus / plus in the accent colour takes their place (brighter under the mouse).
-- The container's button also sits on a small cut-corner plate. Clicks and states stay the game's.
local toggleStyled = weak()
local function styleToggle(head, isContainer)
    UI.Foreign(head and head.MinimizeButton, function(button)
        if toggleStyled[button] then return end
        toggleStyled[button] = true
        local atlas
        local normal = button.GetNormalTexture and button:GetNormalTexture()
        if type(normal) == "table" and normal.GetAtlas then atlas = normal:GetAtlas() end
        for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture"}) do
            if button[getter] then holdHidden(button[getter](button)) end
        end
        if isContainer and not look then
            Shape.Plate(button, {cut = 4, corners = "tl,br", fill = pal.plate, border = dim(pal.accent, .55)})
        end
        local collapsed = type(atlas) == "string" and atlas:find("expand", 1, true) ~= nil
        local glyph = Shape.Glyph(button, collapsed and "plus" or "minus", pal.accent, nil, isContainer and 16 or 13)
        if not glyph then return end
        local base, over = .85, 1
        glyph:SetColor(pal.accent, base)
        if button.HookScript then
            button:HookScript("OnEnter", function() glyph:SetColor(pal.ink, over) end)
            button:HookScript("OnLeave", function() glyph:SetColor(pal.accent, base) end)
            button:HookScript("OnMouseDown", function() glyph:SetColor(pal.accent, .6) end)
            button:HookScript("OnMouseUp", function() glyph:SetColor(pal.accent, base) end)
        end
        if hooksecurefunc and type(head.SetCollapsed) == "function" and glyph.texture then
            pcall(hooksecurefunc, head, "SetCollapsed", function(_, folded)
                glyph.texture:SetTexture(Shape.GlyphFile(folded and "plus" or "minus"))
            end)
        end
    end)
end
-- With the Forever look the tracker reads like the quest list of Forever (zentrale #52): a gold title with its mark, below it a
-- light ground with one thin line at the left, titles in ink, objectives quieter, finished ones green. Only paint: the places,
-- sizes, clicks, quest items and the text itself stay Blizzard's, with and without Zygor.
local rowPaint, trackerMarks, trackerRules = weak(), weak(), weak()
local function near(a, b) return math.abs(a - b) < .02 end
local function rowTone(r, g, b)
    if not (UI.Public(r) and UI.Public(g) and UI.Public(b)) or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
    local colors = _G.OBJECTIVE_TRACKER_COLOR
    if type(colors) ~= "table" then return end
    -- Everything else keeps its meaning: failed, running out of time, difficulty.
    for _, pair in ipairs({{"Header", tones.ink}, {"HeaderHighlight", tones.gold}, {"Normal", look.Color.muted}, {"NormalHighlight", tones.ink},
        {"Complete", look.Color.success}}) do
        local c = colors[pair[1]]
        if type(c) == "table" and near(c.r, r) and near(c.g, g) and near(c.b, b) then return pair[2] end
    end
end
local function paintRow(text)
    if not text or type(text) ~= "table" or rowPaint[text] or not text.SetTextColor or not hooksecurefunc then return end
    rowPaint[text] = true
    local paint = text.SetTextColor
    local function follow(self, r, g, b)
        local tone = rowTone(r, g, b)
        if tone then paint(self, tone[1], tone[2], tone[3]) end
    end
    hooksecurefunc(text, "SetTextColor", follow)
    follow(text, text:GetTextColor())
end
-- Progress bars: a flat ground with a thin edge and an amber fill instead of the heavy metal frame. Value, text and size stay
-- Blizzard's. Only pictures are touched, never a field of the frame.
local barParts = weak()
local function paintBar(progress)
    local bar = progress.Bar
    if not bar or barParts[bar] or locked(bar) or not bar.CreateTexture then return end
    for _, key in ipairs({"BorderLeft", "BorderMid", "BorderRight", "BarFrame", "BarBG"}) do
        if bar[key] and bar[key].SetAlpha then bar[key]:SetAlpha(0) end
    end
    -- The dark blue ground has no name.
    for _, region in ipairs({bar:GetRegions()}) do
        if region.GetDrawLayer and region.IsObjectType and region:IsObjectType("Texture") and region ~= bar:GetStatusBarTexture()
            and region ~= bar.Icon and region:GetDrawLayer() == "BACKGROUND" then region:SetAlpha(0) end
    end
    local ground = bar:CreateTexture(nil, "BACKGROUND", nil, -6)
    ground:SetAllPoints(bar)
    ground:SetColorTexture(unpack(dim(look.Color.veil, .72)))
    barParts[bar] = ground
    hairline(bar, bar, pal.rim)
    bar:SetStatusBarTexture(WHITE)
    bar:SetStatusBarColor(tones.gold[1], tones.gold[2], tones.gold[3], .55)
    if bar.Label then write(bar.Label, K.Size("tracker"), "OUTLINE", tones.ink) end
end
-- The usable quest item at the right edge: the plain square of the action bars. The click runs in Blizzard's own code, so the
-- button gets no field, no script and no other texture of its own.
local itemParts = weak()
local function paintItem(button)
    if itemParts[button] or locked(button) or not button.icon or not button.NormalTexture then return end
    itemParts[button] = true
    button.NormalTexture:SetAlpha(0)
    local pushed = button.GetPushedTexture and button:GetPushedTexture()
    if pushed then pushed:SetAlpha(0) end
    button.icon:SetTexCoord(.07, .93, .07, .93)
    hairline(button, button, pal.rim)
end
local function paintRows(module)
    UI.Foreign(module, function(f)
        for _, progress in pairs(type(f.usedProgressBars) == "table" and f.usedProgressBars or {}) do UI.Foreign(progress, paintBar) end
        for _, edge in pairs(type(f.usedRightEdgeFrames) == "table" and f.usedRightEdgeFrames or {}) do UI.Foreign(edge, paintItem) end
        for _, blocks in pairs(type(f.usedBlocks) == "table" and f.usedBlocks or {}) do
            for _, block in pairs(type(blocks) == "table" and blocks or {}) do
                UI.Foreign(block, function(b)
                    paintRow(b.HeaderText)
                    for _, line in pairs(type(b.usedLines) == "table" and b.usedLines or {}) do
                        UI.Foreign(line, function(l) paintRow(l.Text) paintRow(l.Dash) end)
                    end
                end)
            end
        end
    end)
end
local function markTitle(head)
    if trackerMarks[head] then return end
    local mark = head:CreateTexture(nil, "ARTWORK")
    trackerMarks[head] = mark
    mark:SetSize(7, 7)
    mark:SetPoint("CENTER", head, "LEFT", 5, 0)
    mark:SetColorTexture(unpack(tones.gold))
    mark:SetRotation(math.pi / 4)
    head.Text:ClearAllPoints()
    head.Text:SetPoint("LEFT", head, "LEFT", 16, 0)
end
local function styleTracker()
    if inCombat() then return end
    -- Apply only to the actual headings. Leave shared Blizzard font objects
    -- and the objective rows' own status/quality markup alone.
    local function header(module, isContainer)
        if not isContainer then
            -- Only occupied tracker modules get a quiet backing. Docks and
            -- anchors stay in Edit Mode. Never fill the tracker's empty height.
            UI.Foreign(module, function(f)
                if not f.GetHeight or not f.IsShown or locked(f) then return end
                local h, shown = f:GetHeight(), f:IsShown()
                local occupied = UI.Public(h) and type(h) == "number" and h > 1 and UI.Public(shown) and shown
                if occupied then
                    local bg = backdrop(f, look and dim(look.Color.veil, .24) or pal.plate, nil, 6)
                    if bg and f == _G.ScenarioObjectiveTracker and f.GetLeft and bg.ClearAllPoints then
                        -- The scenario host includes an extra left gutter.
                        -- Only pull in our paint, never the stage or its rows.
                        local head = f.Header or (_G.ObjectiveTrackerFrame and _G.ObjectiveTrackerFrame.Header)
                        local left, target = f:GetLeft(), head and head.GetLeft and head:GetLeft()
                        if UI.Public(left) and UI.Public(target) and type(left)=="number" and type(target)=="number" then
                            local dx = target-left
                            if dx >= 0 and dx < 64 then
                                bg:ClearAllPoints()
                                bg:SetPoint("TOPLEFT", f, "TOPLEFT", dx, 6)
                                bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -4)
                            end
                        end
                    end
                    if bg and look then
                        if not trackerRules[f] then
                            local rule = f:CreateTexture(nil, "ARTWORK")
                            trackerRules[f] = rule
                            rule:SetPoint("TOPLEFT", bg, "TOPLEFT")
                            rule:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT")
                            rule:SetWidth(1)
                            rule:SetColorTexture(unpack(look.Color.rule))
                        end
                    elseif bg then hairline(f, bg, pal.rim, 0, {"LEFT", "RIGHT", "BOTTOM"}) end
                end
                if plates[f] then plates[f]:SetShown(not not occupied) end
                if trackerRules[f] then trackerRules[f]:SetShown(not not occupied) end
                for _, edge in ipairs(outlines[f] or {}) do edge:SetShown(not not occupied) end
            end)
        end
        UI.Foreign(module and module.Header, function(head)
            if locked(head) then return end
            -- Only the top title gets the full header treatment. Lower
            -- sections read as part of the same panel, with their own toggle.
            if not look then backdrop(head, isContainer and pal.header or pal.section or pal.header) end
            try("tracker toggle", styleToggle, head, isContainer)
            fade(head.Background)
            if head.Text and head.Text.SetTextColor then
                write(head.Text, K.Size("tracker") + (look and isContainer and 2 or 0), "", look and isContainer and pal.accent or pal.ink)
            end
            if look then
                if isContainer and head.Text and head.CreateTexture then markTitle(head) end
                return
            end
            -- A thin line under the title instead of the banner.
            if not headerLine[head] then
                headerLine[head] = true
                local line = head:CreateTexture(nil, "OVERLAY")
                local inset = isContainer and 0 or 8
                line:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", inset, 0)
                line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", -inset, 0)
                line:SetHeight(1)
                line:SetColorTexture(unpack(pal.rim))
            end
            if isContainer then hairline(head, head, pal.rim, 0, {"LEFT","TOP","RIGHT"}) end
        end)
    end
    -- The scenario/dungeon block carries its own boxed banner: flat, text only.
    UI.Foreign(ScenarioObjectiveTracker, function(scenario)
        UI.Foreign(scenario.StageBlock, function(block)
            for _, key in ipairs({"NormalBG", "FinalBG", "GlowTexture"}) do fade(block[key]) end
        end)
    end)
    UI.Foreign(ObjectiveTrackerFrame, function(tracker)
        header(tracker, true)
        for _, module in pairs(tracker.modules or {}) do
            if type(module) == "table" then
                header(module)
                if look then paintRows(module) end
            end
        end
    end)
end

---------------------------------------------------------------------------------------------------
-- NoRushFlow's own strip and minimap frame.
---------------------------------------------------------------------------------------------------
-- A zone plate as wide as its label, within the existing 186-point
-- non-interactive title region. Never change zone text, map, or click areas.
function K.FitZonePlate()
    local frame, label = UI.header, UI.info
    if not frame or not label or not plates[frame] or locked(frame) then return end
    local plate = plates[frame]
    local ok, length = pcall(label.GetStringWidth, label)
    local width = ok and UI.Public(length) and type(length) == "number"
        and length > 0 and math.min(186, math.max(120, math.ceil(length) + 20)) or 186
    plate:ClearAllPoints()
    plate:SetPoint("CENTER", frame, "CENTER", 0, 0)
    plate:SetSize(width, 20)
    plate:SetColorTexture(unpack(dim(pal.plate, .90)))
    hairline(frame, plate)
end
function K.StyleLayout()
    if UI.footer then
        UI.footer:SetBackdropColor(0, 0, 0, 0)
        UI.footer:SetBackdropBorderColor(0, 0, 0, 0)
    end
    if UI.clock then write(UI.clock, K.Size("tracker"), "", pal.ink) end
    -- The clock moves from the bottom strip (where the action bars are now) onto the minimap.
    if UI.clockButton then
        pcall(function()
            if not Minimap or Minimap:IsForbidden() then return end
            UI.clockButton:SetFrameStrata("HIGH")
            UI.clockButton:SetSize(64, 22)
            -- The hit target remains 64 x 22. Only the visible label
            -- shrinks to match the title's height and inner map margin.
            local clockPlate = backdrop(UI.clockButton, dim(pal.plate, .90))
            if clockPlate then
                clockPlate:ClearAllPoints()
                clockPlate:SetPoint("CENTER", UI.clockButton, "CENTER", 0, 1)
                clockPlate:SetSize(54, 20)
                hairline(UI.clockButton, clockPlate)
            end
            UI.clockButton:ClearAllPoints()
            UI.clockButton:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 2)
        end)
    end
    if UI.info then
        write(UI.info, K.Size("tracker"), "", pal.ink)
        if UI.header then
            backdrop(UI.header, pal.plate)
            try("minimap label", K.FitZonePlate)
        end
    end
    if UI.mapBorder and UI.mapBorder.borders then
        for _, edge in ipairs(UI.mapBorder.borders) do edge:SetColorTexture(unpack(pal.track)) end
        try("minimap edge", hairline, UI.mapBorder, UI.mapBorder, dim(pal.rim,.64), 1)
    end
end

---------------------------------------------------------------------------------------------------
-- Blizzard frames that the preset replaces: only kept invisible (alpha locked to 0 by a post-hook that
-- re-applies it whenever the game fades them in), never hidden, reparented or changed otherwise.
-- The player/target/focus cast bars are replaced by the NoRushFlow cast bars, the expansion landing page
-- button (the blue orb) by the Omnium button in the minimap button bar.
---------------------------------------------------------------------------------------------------
local locked = weak()
local function lockHidden(name, mouse)
    UI.Foreign(_G[name], function(frame)
        if not locked[frame] then
            locked[frame] = true
            if hooksecurefunc and frame.SetAlpha then
                local busy
                hooksecurefunc(frame, "SetAlpha", function(self, alpha)
                    if busy or alpha == 0 then return end
                    busy = true
                    pcall(self.SetAlpha, self, 0)
                    busy = false
                end)
            end
        end
        frame:SetAlpha(0)
        if mouse and frame.EnableMouse then frame:EnableMouse(false) end
        -- Parts that ignore their parent's alpha (flash, spark, border) would stay visible: make them follow it.
        local function follow(part)
            if part.SetIgnoreParentAlpha then pcall(part.SetIgnoreParentAlpha, part, false) end
        end
        if frame.GetRegions then for _, region in ipairs({frame:GetRegions()}) do follow(region) end end
        if frame.GetChildren then
            for _, child in ipairs({frame:GetChildren()}) do
                follow(child)
                if child.GetRegions then for _, region in ipairs({child:GetRegions()}) do follow(region) end end
            end
        end
    end)
end
local function replaceNative()
    for _, name in ipairs({"PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "TargetFrameSpellBar",
        "FocusFrameSpellBar"}) do
        lockHidden(name, false)
    end
    -- Only while the button bar (and with it the Omnium button) exists.
    local strip = UI.MinimapBar
    if strip and strip.IsEnabled and strip.IsEnabled() then lockHidden("ExpansionLandingPageMinimapButton", true) end
end

---------------------------------------------------------------------------------------------------
-- Damage and healing meters: bottom-aligned with the minimap, slightly indented to its left. Healing
-- (window 2) is the right one, next to the minimap; damage (window 1) stands left of it. The chain only
-- runs one way (damage -> healing -> minimap), so no anchor can depend on the frame it hangs from.
-- Plain frames, set at load (never in combat).
---------------------------------------------------------------------------------------------------
-- Distance of the block (meters, bag) to the right edge of the screen with the Forever arrangement: flush with the map above
-- it, whatever its size (zentrale #52). A map the player moved away from that corner does not pull the block along. While an
-- action bar stands upright at the right edge, the block ends 10 units before it on every screen: the bag window and the
-- tooltip stand on the meters and reach up beside that bar (zentrale #77).
local function blockInset()
    local ok, inset = pcall(function()
        local right, width = Minimap:GetRight(), UIParent:GetWidth()
        if not UI.Public(right) or not UI.Public(width) then return end
        return width - right * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end)
    if not ok or type(inset) ~= "number" or inset < 0 or inset > 120 then return 60 end
    for _, name in ipairs({"MultiBarRight", "MultiBarLeft"}) do
        local _, need = UI.Foreign(_G[name], function(bar)
            if not bar:IsShown() then return end
            local ratio, width = bar:GetEffectiveScale() / UIParent:GetEffectiveScale(), UIParent:GetWidth()
            local left = bar:GetLeft() * ratio
            if width - left <= 120 then return width - left + 10 end
        end)
        if type(need) == "number" then inset = math.max(inset, need) end
    end
    return inset
end
function K.PlaceMeters()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    if not damage or not healing or not Minimap or InCombatLockdown() then return end
    if UI.LookPlaced and UI.LookPlaced() then
        -- The map stands at the top: the meters keep the lower right corner, between the action bars and the cast bar of boss 5.
        healing:ClearAllPoints()
        healing:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -blockInset(), 42)
        damage:ClearAllPoints()
        damage:SetPoint("BOTTOMRIGHT", healing, "BOTTOMLEFT", -8, 0)
        return
    end
    healing:ClearAllPoints()
    healing:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT", -14, 0)
    damage:ClearAllPoints()
    damage:SetPoint("BOTTOMRIGHT", healing, "BOTTOMLEFT", -8, 0)
end
-- The Meters module calls this when it creates its windows.
NRF.PlaceMeters = K.PlaceMeters

-- The bag window's BOTTOMRIGHT: with a meter window open it hangs 8 px above the right meter window (the
-- one next to the minimap, right edges flush; that also clears the left one, the bag grows leftwards).
-- With no meter window open it stands directly left of the minimap, bottom edges flush, 14 px apart.
-- Returns the frame, its point and the offsets, or nil without a minimap.
function K.BagAnchor()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    local open = (damage and damage:IsShown()) or (healing and healing:IsShown())
    if open and healing then return healing, "TOPRIGHT", 0, 8 end
    if open and damage then return damage, "TOPRIGHT", 0, 8 end
    if UI.LookPlaced and UI.LookPlaced() then return UIParent, "BOTTOMRIGHT", -blockInset(), 42 end
    if not Minimap then return nil end
    return Minimap, "BOTTOMLEFT", -14, 0
end
NRF.KompaktBagAnchor = K.BagAnchor
-- With the Forever arrangement the bag window is as wide as both meters with the gap between them.
function NRF.KompaktBagWidth()
    local damage, healing = _G.AzerothBuddyMeter1, _G.AzerothBuddyMeter2
    if not damage or not healing or not UI.LookPlaced() then return end
    local left, right = damage:GetLeft(), healing:GetRight()
    if UI.Public(left) and UI.Public(right) and left and right then return right - left end
end

---------------------------------------------------------------------------------------------------
-- Dungeon Transmog badge: sits under the minimap (below the lowest XP bar), where the minimap button bar
-- used to hang, right-aligned with the map.
---------------------------------------------------------------------------------------------------
local badgeSkinned = weak()
-- The badge as a plate in the shape language: cut corners, thin rim, flat dark surface, Fira text centred; the
-- grey box of the shared module (its border strips and button pictures) is hidden.
local function skinTransmogBadge(badge)
    if badgeSkinned[badge] ~= nil then return end
    badgeSkinned[badge] = false
    try("transmog badge", function()
        for _, region in ipairs({badge:GetRegions()}) do
            if type(region) == "table" and region.IsObjectType and region:IsObjectType("Texture") then fade(region) end
        end
        local fonts = {}
        for state, color in pairs({normal = pal.ink, highlight = pal.accent, disabled = {pal.ink[1], pal.ink[2], pal.ink[3], .5}}) do
            local font = CreateFont("NoRushFlowTransmog" .. state)
            Style.Font(font, "button", "", color)
            font:SetShadowColor(0, 0, 0, .9)
            font:SetShadowOffset(1, -1)
            fonts[state] = font
        end
        Shape.Button(badge, {cut = 6, corners = "tl,br", fonts = fonts, colors = {fill = pal.plate,
            hover = {.075, .082, .098, .96}, down = {.016, .018, .024, .96}, border = dim(pal.rim, .8), hoverBorder = pal.accent}})
        local text = badge.GetFontString and badge:GetFontString()
        if text and text.SetJustifyH then text:SetJustifyH("CENTER") end
        badgeSkinned[badge] = true
    end)
end

function K.PlaceTransmog()
    local transmog = NRF.Transmog
    local badge = transmog and transmog.badge
    if not badge or not Minimap or InCombatLockdown() then return end
    UI.Foreign(Minimap, function(map)
        skinTransmogBadge(badge)
        -- As wide as the minimap: left and right edges in line, right below it.
        local mine, parent = map:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if UI.Public(mine) and UI.Public(parent) and type(mine) == "number" and type(parent) == "number" and mine > 0 and parent > 0 then
            badge:SetScale(mine / parent)
        end
        badge:SetHeight(26)
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -5)
        badge:SetPoint("TOPRIGHT", map, "BOTTOMRIGHT", 0, -5)
    end)
end
-- The shared Transmog module calls this when it creates the badge (addon table, not a component).
NRF.PlaceTransmogBadge = K.PlaceTransmog

---------------------------------------------------------------------------------------------------
-- Existing fade targets only. Until mouse input is confirmed, leave the UI
-- visible. A disconnected mouse, gamepad, edit mode or keyboard focus must
-- not make the buttons disappear. Never register for keystrokes or move a bar.
local hoverTargets = {"MultiBarRight", "MicroMenuContainer"}
local hoverAlpha = weak()
local hoverFrame = CreateFrame("Frame")
local hoverClock = 0
local px, py, pointer
local function keepVisible()
    if settings.enabled == false or settings.alwaysShowSideBars or not GetCursorPosition then return true end
    local x, y = GetCursorPosition()
    if not UI.Public(x) or not UI.Public(y) or type(x) ~= "number" or type(y) ~= "number" then
        px, py, pointer = nil, nil, nil
        return true
    end
    if px and (px ~= x or py ~= y) then pointer = true end
    px, py = x, y
    if not pointer then return true end
    if (C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled())
        or (IsGamePadCursorControlEnabled and IsGamePadCursorControlEnabled())
        or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
        or (GetCursorInfo and GetCursorInfo() ~= nil)
        or (EditModeManagerFrame and EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown())
        then return true end
    return false
end
local function hoverFrameAlpha(frame, always)
    if protected(frame) then return end
    local current = frame:GetAlpha()
    if not UI.Public(current) or type(current) ~= "number" then return end
    local state = hoverAlpha[frame]
    if not state or math.abs(current-state.last) > .004 then
        -- Preserve external opacity and an intentional hidden state.
        state = {base=current, last=current}
        hoverAlpha[frame] = state
    end
    local ok, over = pcall(frame.IsMouseOver, frame, 8, -8, -8, 8)
    local show = always or not ok or not UI.Public(over) or type(over) ~= "boolean" or over
    local target = show and state.base or 0
    if current ~= target then
        local nextAlpha = show and math.min(target, current + .25) or math.max(0, current - .12)
        frame:SetAlpha(nextAlpha)
        state.last = nextAlpha
    end
end
hoverFrame:SetScript("OnUpdate", function(_, elapsed)
    hoverClock = hoverClock + elapsed
    if hoverClock < .05 then return end
    local elapsedChat = hoverClock
    hoverClock = 0
    refreshChat(elapsedChat)
    local ok, visible = pcall(keepVisible)
    for _, name in ipairs(hoverTargets) do
        -- With the Forever arrangement the micro menu folds into its handle (Edges.lua).
        if not (UI.edgesOn and name == "MicroMenuContainer") then
        UI.Foreign(_G[name], function(frame)
            local assist = name == "MultiBarRight" and NRF.TartarusOpen and NRF.TartarusOpen()
            hoverFrameAlpha(frame, not ok or visible or assist or inCombat())
        end)
        end
    end
end)

------------------------------------------------------------------------------------------------
-- Tooltip health bar: Blizzard hangs the unit health bar below the tooltip as a thick green strip. In the
-- preset it is a thin line inside the lower edge of the frame, and it is only visible while a unit
-- tooltip is shown (item, bag and spell tooltips and a hidden tooltip never leave it behind). Only the
-- drawing of the bar changes (anchor, height, alpha); health values and colours stay Blizzard's.
---------------------------------------------------------------------------------------------------
K.TOOLTIP_BAR_HEIGHT = 3
local tooltipHooked = weak()
local function tooltipBar(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    return tooltip.StatusBar or (type(name) == "string" and _G[name .. "StatusBar"]) or nil
end
local function showsUnit(tooltip)
    local shown = tooltip:IsShown()
    if not UI.Public(shown) or not shown then return false end
    local _, unit = tooltip:GetUnit()
    return UI.Public(unit) and type(unit) == "string" and unit ~= ""
end
local function styleTooltipBar(tooltip)
    UI.Foreign(tooltip, function(native)
        local bar = tooltipBar(native)
        if not bar or type(bar) == "function" then return end
        UI.Foreign(bar, function(strip)
            local visible = showsUnit(native)
            strip:SetAlpha(visible and 1 or 0)
            if not visible then return end
            strip:ClearAllPoints()
            strip:SetPoint("BOTTOMLEFT", native, "BOTTOMLEFT", 5, 4)
            strip:SetPoint("BOTTOMRIGHT", native, "BOTTOMRIGHT", -5, 4)
            strip:SetHeight(K.TOOLTIP_BAR_HEIGHT)
            strip:SetFrameLevel(native:GetFrameLevel() + 2)
            for _, key in ipairs({"Background", "BG", "bg", "TextString", "LeftText", "RightText", "Border"}) do fade(strip[key]) end
        end)
    end)
end
local function hookTooltipBars()
    for _, name in ipairs({"GameTooltip", "ItemRefTooltip", UI.TooltipName or "NoRushFlowUIDesignTooltip"}) do
        UI.Foreign(_G[name], function(tooltip)
            if tooltipHooked[tooltip] then return end
            tooltipHooked[tooltip] = true
            for _, script in ipairs({"OnShow", "OnHide", "OnTooltipCleared"}) do
                pcall(tooltip.HookScript, tooltip, script, styleTooltipBar)
            end
        end)
    end
    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if not K.tooltipDataHooked and unitType and TooltipDataProcessor
        and type(TooltipDataProcessor.AddTooltipPostCall) == "function" then
        K.tooltipDataHooked = true
        TooltipDataProcessor.AddTooltipPostCall(unitType, styleTooltipBar)
    end
end

local function run(fn)
    local ok = pcall(fn)
    return ok
end

function K.ApplySkin()
    if settings.enabled == false then refreshChat(0); return end
    if settings.blizzardSkin == false then
        refreshChat(0)
        try("native frames", replaceNative)
        return
    end
    try("action buttons", styleActionButtons)
    try("auras", styleAuras)
    try("micro menu", styleMicroMenu)
    try("micro menu tooltip", hookMenuTooltip)
    try("chat", styleChat)
    try("tracker", styleTracker)
    try("native frames", replaceNative)
    try("tooltip bars", hookTooltipBars)
end

-- Diagnosis for `/nrf ui kompakt debug buttons`: per bar how many buttons exist and carry our skin, then the
-- extra / zone buttons with every picture of the game that is still visible, and the errors the skin kept.
-- Reads only; `say` gets one line at a time.
local function visibleParts(slot)
    local list = {}
    if type(slot) ~= "table" or not slot.GetRegions then return list end
    for _, region in ipairs({slot:GetRegions()}) do
        if type(region) == "table" and region.GetObjectType and region:GetObjectType() == "Texture" then
            local alpha = region.GetAlpha and region:GetAlpha() or 1
            local shown = not region.IsShown or region:IsShown()
            if shown and type(alpha) == "number" and alpha > 0.01 then
                local file = region.GetAtlas and region:GetAtlas() or (region.GetTexture and region:GetTexture())
                list[#list + 1] = (region.GetParentKey and region:GetParentKey() or "?") .. "=" .. tostring(type(file) == "string" and file or "(farbe)")
            end
        end
    end
    return list
end
function K.DebugButtons(say)
    say = say or print
    for _, entry in ipairs(buttons) do
        local found, styled = 0, 0
        for index = 1, entry[2] do
            local slot = _G[entry[1] .. index]
            if type(slot) == "table" then
                found = found + 1
                if slotStyled[slot] then styled = styled + 1 end
            end
        end
        if found > 0 then say(entry[1] .. ": " .. found .. " gefunden, " .. styled .. " mit Skin") end
    end
    local function describe(label, slot)
        if type(slot) ~= "table" then say(label .. ": nicht vorhanden") return end
        local parts = visibleParts(slot)
        say(label .. ": Skin " .. (slotStyled[slot] and "ja" or "NEIN") .. ", sichtbar: " .. (#parts > 0 and table.concat(parts, ", ") or "nichts"))
    end
    describe("ExtraActionButton1", _G.ExtraActionButton1)
    describe("ActionButton1", _G.ActionButton1)
    local zone = _G.ZoneAbilityFrame
    if type(zone) == "table" and type(zone.SpellButtonContainer) == "table" and zone.SpellButtonContainer.EnumerateActive then
        local count = 0
        for spell in zone.SpellButtonContainer:EnumerateActive() do
            count = count + 1
            describe("Zonenfähigkeit " .. count, spell)
        end
        local style = zone.Style
        say("ZoneAbilityFrame.Style: Alpha " .. tostring(type(style) == "table" and style.GetAlpha and style:GetAlpha()))
    end
    say(#K.skinErrors == 0 and "Skin-Fehler: keine" or ("Skin-Fehler: " .. #K.skinErrors))
    for _, line in ipairs(K.skinErrors) do say("  " .. line) end
end

-- Bars change with stances, vehicles and specialisations; auras change all the time (one pass per
-- quarter second at most). Both only repaint.
local pending = {}
local function later(key, fn, delay)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        if UI.started and settings.enabled ~= false and settings.blizzardSkin ~= false then run(fn) end
    end)
end
local events = CreateFrame("Frame")
for _, event in ipairs({"UPDATE_SHAPESHIFT_FORMS", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_EXTRA_ACTIONBAR", "PLAYER_SPECIALIZATION_CHANGED", "QUEST_LOG_UPDATE",
    "SCENARIO_UPDATE", "PLAYER_ENTERING_WORLD",
    "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "ACTIONBAR_SLOT_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_BINDINGS"}) do
    pcall(events.RegisterEvent, events, event)
end
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
events:SetScript("OnEvent", function(_, event)
    if settings.blizzardSkin == false or settings.enabled == false then return end
    if event == "PLAYER_REGEN_ENABLED" then later("safe", K.ApplySkin, .1); later("mapLabel", K.FitZonePlate, .1)
    elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
        gridVisible = event == "ACTIONBAR_SHOWGRID"
        run(paintSlots)
    elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "EDIT_MODE_LAYOUTS_UPDATED" or event == "UPDATE_BINDINGS" then
        later("occupancy", paintSlots, 0)
    elseif event == "UNIT_AURA" then later("auras", styleAuras, .25)
    elseif event == "QUEST_LOG_UPDATE" or event == "SCENARIO_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        later("tracker", styleTracker, .25)
    else
        -- The page shows other slots at once: the surfaces follow now and, should the game set the
        -- buttons after this event, once more on the next frame. The full skin pass stays delayed.
        run(paintSlots)
        later("occupancy", paintSlots, 0)
        later("bars", styleActionButtons, .3)
    end
end)
if EventRegistry and EventRegistry.RegisterCallback then
    -- Blizzard announces each button right after it took over another action.
    pcall(EventRegistry.RegisterCallback, EventRegistry, "ActionButton.OnActionChanged", function(_, button)
        if not UI.started or settings.enabled == false or settings.blizzardSkin == false then return end
        if type(button) ~= "table" or not slotStyled[button] then return end
        local editing = editingBars()
        UI.Foreign(button, function(slot) paintSlot(slot, editing) end)
    end, events)
    for _, name in ipairs({"EditMode.Enter", "EditMode.Exit"}) do
        pcall(EventRegistry.RegisterCallback, EventRegistry, name, function()
            later("occupancy", paintSlots, 0)
        end, events)
    end
end
-- Slots could not be fitted during combat: do it right after.
pcall(events.RegisterEvent, events, "PLAYER_REGEN_ENABLED")
end)
