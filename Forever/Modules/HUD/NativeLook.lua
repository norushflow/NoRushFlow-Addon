local _, Project = ...
Project.Register("Both", "UI", function(_, UI)
-- Blizzard's own buffs, debuffs and micro menu in the Forever look (zentrale #42). They keep their frames, places, clicks,
-- tooltips and updates: only regions are tinted, faded or added, and hooks run after Blizzard's own code.
-- "bisher" has no look and stays as it was.
local Style = UI.LookStyle or UI.Style -- Retail keeps the look apart from its own style (zentrale #52)
local look = Style.look
local watcher, pending

---------------------------------------------------------------------------------------------------
-- Buffs and debuffs: the fine dark edge of the minimap around the cropped icon, the time below it on the soft shade that
-- carries the other texts of the HUD. Debuffs and weapon enchants show their kind in the same fine edge.
local EDGE = Style.Color.mapEdge
local KINDS = {Magic = {.40, .62, .90}, Curse = {.66, .47, .88}, Disease = {.76, .57, .32}, Poison = {.47, .76, .44}}
local HARM, ENCHANT = {.80, .35, .28}, {.66, .47, .88}
local auras = setmetatable({}, {__mode = "k"})
local function show(region, on)
    if region then region:SetAlpha(on and 1 or 0) end
end
local function follow(aura)
    local parts = auras[aura]
    if not parts then return end
    local time = aura.Duration
    if time then
        local shown = time:IsShown()
        -- An unreadable state keeps the shade: a time without it would be harder to read than the reverse.
        if not UI.Public(shown) then shown = true end
        parts.shade:SetShown(shown and true or false)
    end
    local kind, color = aura.auraType, EDGE
    if not UI.Public(kind) then kind = nil end
    local known = true
    if kind == "Debuff" or kind == "DeadlyDebuff" then
        local info = aura.buttonInfo
        local dispel = info and info.debuffType
        -- A protected kind cannot be read here: then Blizzard's own border goes on showing it.
        known = UI.Public(dispel)
        if known then color = dispel and KINDS[dispel] or HARM end
    elseif kind == "TempEnchant" then color = ENCHANT end
    show(aura.DebuffBorder, not known)
    show(aura.TempEnchantBorder, false)
    parts.edge:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

local function dressAura(aura)
    local icon, time = aura.Icon, aura.Duration
    if aura.isAuraAnchor or not icon or not icon.SetTexCoord then return end
    if not auras[aura] then
        icon:SetTexCoord(.07, .93, .07, .93)
        local parts = {}
        parts.edge = aura:CreateTexture(nil, "BACKGROUND", nil, -6)
        parts.edge:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
        parts.edge:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
        if time then
            local shade = aura:CreateTexture(nil, "BACKGROUND", nil, -7)
            shade:SetTexture(look.MEDIA .. "LookShade.tga")
            shade:SetVertexColor(unpack(look.shade))
            shade:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", -4, 1)
            shade:SetPoint("TOPRIGHT", icon, "BOTTOMRIGHT", 4, 1)
            shade:SetHeight(18)
            parts.shade = shade
            -- Blizzard paints the running time yellow and its last moments white, on every frame. The same method paints it
            -- again right after: linen, and the warning tone at the end.
            local paint = time.SetVertexColor
            if paint and hooksecurefunc then
                hooksecurefunc(time, "SetVertexColor", function(self, _, _, blue)
                    local color = UI.Public(blue) and type(blue) == "number" and blue > .5 and look.warn or look.linen
                    paint(self, color[1], color[2], color[3])
                end)
                paint(time, look.linen[1], look.linen[2], look.linen[3])
            end
        end
        auras[aura] = parts
    end
    -- Leaving the Edit Mode sets the font object again.
    if time then Style.Face(time, 12, nil, "OUTLINE") end
    if aura.Count then Style.Face(aura.Count, 13, look.ink, "OUTLINE") end
end

local groups = {"BuffFrame", "DebuffFrame", "ExternalDefensivesFrame"}
local function eachAura(action)
    for _, name in ipairs(groups) do
        UI.Foreign(_G[name], function(frame)
            for _, aura in ipairs(type(frame.auraFrames) == "table" and frame.auraFrames or {}) do UI.Foreign(aura, action) end
        end)
    end
end

---------------------------------------------------------------------------------------------------
-- Micro menu: one ground with the handle that opens it (UI.MenuGround), and one drawn set of symbols. Blizzard's buttons keep
-- their clicks, tooltips, states, hints, notification marks and the latency bar; only their pictures give way to ours.
local GLYPH = {Character = "Character", Profession = "Profession", PlayerSpells = "Talent", Talent = "Talent", Spellbook = "Book",
    Achievement = "Star", Legacy = "Legacy", QuestLog = "Quest", Housing = "House", Guild = "Banner", LFD = "Eye",
    Collections = "Horseshoe", EJ = "Journal", Help = "Help", Store = "Coin", MainMenu = "Help"}
local PICTURES = {"Background", "PushedBackground", "Portrait", "Shadow", "PushedShadow", "Emblem", "HighlightEmblem"}
local buttons = setmetatable({}, {__mode = "k"})
local bar, texturesHooked
local function fade(texture) texture:SetAlpha(0) end

-- The ground of both states: the values of the setup, lighter because it lies on the open game.
local GROUND = {{.055, .059, .047, .64}, {.118, .11, .08, .56}}
function UI.MenuGround(parent, anchor, width)
    local area = parent:CreateTexture(nil, "BACKGROUND", nil, -6)
    area:SetPoint("TOPLEFT", anchor, "TOPLEFT", -6, 2)
    if width then
        area:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", -6, -2)
        area:SetWidth(width)
    else area:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 6, -2) end
    look.Gradient(area, "VERTICAL", GROUND[1], GROUND[2])
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line = parent:CreateTexture(nil, "BACKGROUND", nil, -5)
        local flat = side == "TOP" or side == "BOTTOM"
        line:SetPoint(flat and side .. "LEFT" or "TOP" .. side, area)
        line:SetPoint(flat and side .. "RIGHT" or "BOTTOM" .. side, area)
        if flat then line:SetHeight(1) else line:SetWidth(1) end
        line:SetColorTexture(unpack(EDGE))
    end
    local gold = parent:CreateTexture(nil, "BACKGROUND", nil, -4)
    gold:SetPoint("TOPLEFT", area, "TOPLEFT", 1, -1)
    gold:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 1, 1)
    gold:SetWidth(1)
    gold:SetColorTexture(.91, .8, .553, .33)
    return area
end

local function dressMenu(menu)
    UI.Foreign(menu.BorderArt, fade)
    UI.Foreign(menu.BackgroundArt, fade)
    if bar ~= menu then
        bar = menu
        UI.MenuGround(menu, menu)
    end
end
-- Off: dim. Window open: gold with the line of a choice below. Under the mouse: gold. Otherwise linen.
local function paint(button)
    local parts = buttons[button]
    if not parts then return end
    for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
        if button[method] then UI.Foreign(button[method](button), fade) end
    end
    for _, key in ipairs(PICTURES) do UI.Foreign(button[key], fade) end
    local on, open = button:IsEnabled(), button:GetButtonState()
    on = not UI.Public(on) or on
    open = on and UI.Public(open) and open == "PUSHED"
    local color = not on and look.dim or (open or parts.hover) and look.gold or look.linen
    parts.glyph:SetVertexColor(color[1], color[2], color[3])
    parts.line:SetShown(open and true or false)
end
local function repaint(button) if buttons[button] then UI.Foreign(button, paint) end end
local function dressButton(name)
    return function(button)
        if not buttons[button] then
            local file = look.MEDIA .. "LookMicro" .. GLYPH[name] .. ".tga"
            local parts = {}
            parts.glyph = button:CreateTexture(nil, "ARTWORK", nil, 3)
            parts.glyph:SetTexture(file)
            parts.glyph:SetSize(19, 19)
            parts.glyph:SetPoint("CENTER")
            parts.line = button:CreateTexture(nil, "ARTWORK", nil, 4)
            parts.line:SetSize(17, 1.5)
            parts.line:SetPoint("CENTER", button, "CENTER", 0, -14)
            parts.line:SetColorTexture(look.gold[1], look.gold[2], look.gold[3], 1)
            buttons[button] = parts
            -- The hint that flashes shows the same symbol.
            UI.Foreign(button.FlashContent, function(flash)
                flash:SetTexture(file)
                flash:SetTexCoord(0, 1, 0, 1)
                flash:SetVertexColor(look.gold[1], look.gold[2], look.gold[3])
                flash:ClearAllPoints()
                flash:SetPoint("CENTER", button)
                flash:SetSize(19, 19)
            end)
            for _, method in ipairs({"SetPushed", "SetNormal"}) do
                if type(button[method]) == "function" then hooksecurefunc(button, method, repaint) end
            end
            for event, hover in pairs({OnEnter = true, OnLeave = false}) do
                button:HookScript(event, function(self) parts.hover = hover repaint(self) end)
            end
            for _, event in ipairs({"OnEnable", "OnDisable"}) do button:HookScript(event, repaint) end
        end
        paint(button)
    end
end

local function dress()
    pending = nil
    if InCombatLockdown() then return end -- the end of combat comes back here
    eachAura(dressAura)
    eachAura(follow)
    UI.Foreign(_G.MicroMenu, dressMenu)
    for name in pairs(GLYPH) do UI.Foreign(_G[name .. "MicroButton"], dressButton(name)) end
    if not texturesHooked and type(_G.LoadMicroButtonTextures) == "function" then
        texturesHooked = true
        hooksecurefunc("LoadMicroButtonTextures", repaint)
    end
end

function UI.StartNativeLook()
    if watcher or not look then return end
    watcher = CreateFrame("Frame")
    if UI.StartMenuLook then UI.StartMenuLook() end
    if UI.StartGameLook then UI.StartGameLook() end
    if UI.StartLogoutLook then UI.StartLogoutLook() end
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_BINDINGS", "WEAPON_ENCHANT_CHANGED"}) do
        pcall(watcher.RegisterEvent, watcher, event)
    end
    pcall(watcher.RegisterUnitEvent, watcher, "UNIT_AURA", "player", "vehicle")
    local waiting
    watcher:SetScript("OnEvent", function(_, event)
        if event == "UNIT_AURA" or event == "WEAPON_ENCHANT_CHANGED" then
            -- One frame later Blizzard has shown or hidden its times. Showing our own textures is allowed in combat.
            if waiting then return end
            waiting = true
            C_Timer.After(0, function() waiting = nil eachAura(follow) end)
        elseif not pending then
            pending = true
            C_Timer.After(.1, dress)
        end
    end)
    if _G.EditModeManagerFrame then
        UI.Foreign(_G.EditModeManagerFrame, function(frame) frame:HookScript("OnHide", dress) end)
    end
    dress()
end
end)
