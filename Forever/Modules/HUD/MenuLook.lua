local _, Project = ...
Project.Register("Both", "UI", function(_, UI)
-- The client's context and choice menus in the Forever look (zentrale #42): tracking, the characters of the bags, players,
-- dropdowns. Blizzard draws every one of them with the functions of MenuVariants. They run unchanged; afterwards the regions
-- they made get our pictures and our font. Nothing is written into menus, entries or their descriptions, and nothing is created
-- in them, so choice, clicks and protected actions stay Blizzard's, in combat too. "bisher" has no look and stays as it was.
local Style = UI.LookStyle or UI.Style -- Retail keeps the look apart from its own style (zentrale #52)
local look = Style.look
local installed

local function picture(texture, name, size, color)
    texture:SetTexture(look.MEDIA .. "Look" .. name .. ".tga")
    texture:SetTexCoord(0, 1, 0, 1) -- the atlas before had its own
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    if size then texture:SetSize(size, size) end
end

-- A calm ground with the fine dark edge of the minimap and the gold line of our windows on its left. The nine slices keep the
-- edge equally fine on every size of menu.
local function ground(atlas, left, top, right, bottom)
    return function(menu)
        for _, region in ipairs({menu:GetRegions()}) do
            if region:IsObjectType("Texture") and region.SetTextureSliceMargins and region:GetAtlas() == atlas then
                picture(region, "Menu", nil, {1, 1, 1, 1})
                region:SetTextureSliceMargins(4, 4, 4, 4)
                region:SetAlpha(1)
                region:ClearAllPoints()
                region:SetPoint("TOPLEFT", menu, "TOPLEFT", -left, top)
                region:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", right, -bottom)
                return
            end
        end
    end
end

function UI.StartMenuLook()
    local variants, one, two = _G.MenuVariants, _G.MenuStyle1Mixin, _G.MenuStyle2Mixin
    if installed or not look or type(variants) ~= "table" or not CreateFont then return end
    installed = true
    local fonts = {}
    for key, color in pairs({Entry = look.linen, Chosen = look.ink}) do
        local font = CreateFont("NoRushFlowLookMenu" .. key)
        Style.Face(font, 14, color, "")
        if font.SetShadowColor then
            font:SetShadowColor(.06, .055, .03, 1)
            font:SetShadowOffset(1, -1)
        end
        fonts[key] = font
    end
    local function after(owner, name, fn)
        if type(owner) == "table" and type(owner[name]) == "function" then
            hooksecurefunc(owner, name, function(...) pcall(fn, ...) end)
        end
    end
    -- The compositor of the menus allows font objects only. A colour the client or an add-on sets later wins, as before.
    local function write(frame, text, chosen)
        local label = frame.fontString
        -- A protected name keeps Blizzard's font: its width was measured with it.
        if not label or not UI.Public(text) or type(text) ~= "string" then return end
        local font = chosen and fonts.Chosen or fonts.Entry
        label:SetFontObject(font)
        label:SetTextColor(font:GetTextColor())
        label:SetTextToFit(text)
    end
    local function choice(box, mark)
        return function(text, frame)
            local empty, chosen = frame.leftTexture1, frame.leftTexture2
            if empty then picture(empty, box, 16, chosen and look.linen or look.dim) end
            if chosen then
                picture(chosen, mark, 16, look.gold)
                chosen:ClearAllPoints()
                chosen:SetPoint("CENTER", empty, "CENTER")
            end
            write(frame, text, chosen)
        end
    end
    after(variants, "CreateCheckbox", choice("Box", "Check"))
    after(variants, "CreateRadio", choice("Ring", "Dot"))
    after(variants, "CreateFontString", function(frame)
        -- The text follows after this and is measured with the new font.
        for _, region in ipairs({frame:GetRegions()}) do
            local text = region:IsObjectType("FontString") and region:GetText()
            if text ~= false and UI.Public(text) and (text == nil or text == "") then
                region:SetFontObject(fonts.Entry)
                region:SetTextColor(fonts.Entry:GetTextColor())
            end
        end
    end)
    after(variants, "CreateHighlight", function(frame)
        local glow = frame.highlight
        if glow then glow:SetColorTexture(look.gold[1], look.gold[2], look.gold[3], .15) end
    end)
    after(variants, "CreateSubmenuArrow", function(frame)
        if frame.arrow then picture(frame.arrow, "Open", 12, look.gold) end
    end)
    after(variants, "CreateDivider", function(frame)
        for _, region in ipairs({frame:GetRegions()}) do
            if region:IsObjectType("Texture") then picture(region, "Rule", nil, look.edge) end
        end
    end)
    after(one, "Generate", ground("common-dropdown-bg", 3, 1, 3, -4))
    after(two, "Generate", ground("common-dropdown-c-bg", 4, 2, 4, 4))
end
end)
