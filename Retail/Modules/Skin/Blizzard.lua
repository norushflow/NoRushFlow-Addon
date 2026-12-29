local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
-- Aurora for the Blizzard interface: every listed frame is skinned once when it is first shown.
-- All work on foreign frames runs inside pcall (UI.Foreign): a missing key or a changed template
-- in a new patch skips that piece and never raises an error.
local settings = config and config.account and config.account.ui or {}
if settings.blizzardSkin == false then return end

local Style = NRF.LookMenu(UI.Style)
local P = Style.Palette
-- The game's windows are full of small text: with the Forever look their ground is nearly solid.
local GROUND = .95
local Skin = {}
UI.BlizzardSkin = Skin

local skinned = setmetatable({}, {__mode = "k"})
local hooked = setmetatable({}, {__mode = "k"})
local pages = setmetatable({}, {__mode = "k"})
local dialogs = setmetatable({}, {__mode = "k"})
local queue = {}

-- Window art that is hidden instead of hidden/shown, so Blizzard layout code stays untouched.
local artKeys = {"NineSlice", "Bg", "BG", "Background", "TitleBg", "TopTileStreaks", "PortraitContainer",
    "PortraitFrame", "Border", "BorderFrame", "TopBorderBar", "BotLeftCorner", "BotRightCorner",
    "TopLeftCorner", "TopRightCorner", "TopBorder", "BottomBorder", "LeftBorder", "RightBorder",
    "Shadows", "TitleContainerBg", "Parchment", "Stone"}
local artWords = {"ui%-frame", "framegeneral", "ui%-background", "dialogbox", "parchment", "marble",
    "paperdoll", "questframe", "ui%-panel%-", "ui%-frame%-", "metalborder", "uipanelbutton", "moneyframe", "merchant", "bankframe", "ui%-bag"}
local tabKeys = {"Left", "Middle", "Center", "Right", "LeftActive", "MiddleActive", "RightActive",
    "LeftDisabled", "MiddleDisabled", "RightDisabled", "LeftHighlight", "MiddleHighlight", "RightHighlight"}

local function isTable(value)
    return UI.Public(value) and type(value) == "table"
end

-- Never walk into a restricted subtree. A template may become protected
-- only after its parent window is opened, so check at the point of use.
local restrictions = {"IsForbidden", "IsProtected"}
local function styleable(frame)
    if not isTable(frame) or InCombatLockdown() then return false end
    for _, key in ipairs(restrictions) do
        if frame[key] then
            local ok, result = pcall(frame[key], frame)
            if not ok or not UI.Public(result) or result then return false end
        end
    end
    return true
end

local function fade(region)
    if styleable(region) and region.SetAlpha then pcall(region.SetAlpha, region, 0) end
end

local function nameOf(texture)
    local ok, atlas = pcall(texture.GetAtlas, texture)
    if ok and type(atlas) == "string" and atlas ~= "" then return atlas:lower() end
    local ok2, file = pcall(texture.GetTexture, texture)
    if ok2 and type(file) == "string" then return file:lower() end
    return ""
end

local function isArt(texture)
    local name = nameOf(texture)
    if name == "" or name:find("white8x8", 1, true) then return false end
    for _, word in ipairs(artWords) do
        if name:find(word) then return true end
    end
    return false
end

-- Art holders that also carry buttons (WorldMapFrame.BorderFrame holds the X and the maximize
-- button): only their textures fade, buttons and text stay. Plain art frames fade as a whole.
local function fadeArt(object, depth)
    if not styleable(object) then return end
    local children = object.GetChildren and {object:GetChildren()} or {}
    if depth > 3 or #children == 0 or not object.GetRegions then return fade(object) end
    for _, region in ipairs({object:GetRegions()}) do
        if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") then fade(region) end
    end
    for _, child in ipairs(children) do
        if UI.Public(child) and not (child.IsObjectType and child:IsObjectType("Button")) then
            fadeArt(child, depth + 1)
        end
    end
end

local function stripArt(frame)
    for _, key in ipairs(artKeys) do fadeArt(frame[key], 1) end
    if frame.GetRegions then
        for _, region in ipairs({frame:GetRegions()}) do
            if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") and isArt(region) then
                fade(region)
            end
        end
    end
end

-- CharacterFrame uses three different native content templates. Only remove
-- their named static ornaments. Never cover the 3D actor, a flyout or a
-- quality, disabled, paragon, currency or highlight layer with a new frame.
local ornamented = setmetatable({}, {__mode="k"})
local fitted = setmetatable({}, {__mode="k"})
local function decorateOnce(frame, draw)
    if not styleable(frame) or ornamented[frame] or not frame.CreateTexture then return end
    ornamented[frame] = true
    pcall(draw, frame)
end
local function fillPanel(frame, color)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints(frame)
    bg:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end
local function characterTrim(frame)
    fillPanel(frame, P.inset)
    UI.Style.Border(frame, P.rim, "BORDER")
end
local function paperArt()
    local stats = _G.CharacterStatsPane
    if styleable(stats) then
        fade(stats.ClassBackground)
        decorateOnce(stats, characterTrim)
        for _, key in ipairs({"ItemLevelCategory","AttributesCategory","EnhancementsCategory"}) do
            decorateOnce(stats[key], function(row)
                fade(row.Background)
                fillPanel(row, P.header or P.surface)
            end)
        end
    end
    local side = _G.PaperDollSidebarTabs
    if styleable(side) then fade(side.DecorLeft); fade(side.DecorRight) end
    local inset = CharacterFrame.InsetRight
    if styleable(inset) then fade(inset.Bg); fadeArt(inset.NineSlice, 1) end
    local model = _G.CharacterModelScene
    if styleable(model) then
        for _, endName in ipairs({"TopLeft","TopRight","BotLeft","BotRight","Overlay"}) do
            fade(model["Background"..endName] or _G["CharacterModelFrameBackground"..endName])
        end
        for _, key in ipairs({"TopLeft","TopRight","BottomLeft","BottomRight","Top","Bottom","Bottom2","Left","Right"}) do
            fade(_G["PaperDollInnerBorder"..key])
        end
    end
    local items = _G.PaperDollItemsFrame
    if not styleable(items) then return end
    for _, key in ipairs({"EquipmentSlots","WeaponSlots"}) do
        if isTable(items[key]) then
            for _, slot in ipairs(items[key]) do
                decorateOnce(slot, function(f)
                    local name = f:GetName()
                    if not UI.Public(name) or type(name) ~= "string" or not name:match("^Character%w+Slot$") then return end
                    local trim = _G[name.."Frame"]
                    if not styleable(trim) or not trim.IsObjectType or not trim:IsObjectType("Texture") then return end
                    UI.Style.Border(f, P.rim, "BORDER")
                    fade(trim)
                end)
            end
        end
    end
end

-- The current MinimalScrollBar has Track.Thumb. Earlier templates put
-- Thumb directly on the scroll bar. Preserve state atlases and hit insets.
local function coolTexture(t)
    if not styleable(t) or not t.SetVertexColor then return end
    if t.SetDesaturated then t:SetDesaturated(true) end
    t:SetVertexColor(P.frost[1], P.frost[2], P.frost[3])
end
local function characterScroll(scroll)
    if not styleable(scroll) or not styleable(scroll.Track) then return end
    local track = scroll.Track
    local thumb = track.Thumb or scroll.Thumb
    if not styleable(thumb) then return end
    decorateOnce(track, function(f)
        fillPanel(f, P.header or P.surface)
        for _, key in ipairs({"Begin","Middle","End"}) do fade(f[key]) end
    end)
    for _, key in ipairs({"Begin","Middle","End"}) do coolTexture(thumb[key]) end
    for _, key in ipairs({"Back","Forward"}) do
        local step = scroll[key]
        if styleable(step) then coolTexture(step.Texture) end
    end
end
local function characterRow(row)
    if not styleable(row) then return end
    local toggle = row.ToggleCollapseButton
    if styleable(toggle) then
        if toggle.GetNormalTexture then coolTexture(toggle:GetNormalTexture()) end
        if toggle.GetPushedTexture then coolTexture(toggle:GetPushedTexture()) end
    end
    if not styleable(row.Content) then return end
    decorateOnce(row.Content.ReputationBar, function(bar)
        if not bar.IsObjectType or not bar:IsObjectType("StatusBar") then return end
        -- Keep the existing fill object, range, client colour and bar text.
        -- The two end caps are decorative, unlike BonusIcon and ParagonIcon.
        local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
        if styleable(fill) and fill.SetTexture and UI.Style.WHITE then fill:SetTexture(UI.Style.WHITE) end
        if styleable(bar.Background) and bar.Background.SetColorTexture then
            bar.Background:SetColorTexture(P.inset[1], P.inset[2], P.inset[3], 1)
        end
        -- Quiet the field under the standing, retaining the client's hue.
        local veil = bar:CreateTexture(nil, "ARTWORK", nil, -8)
        veil:SetAllPoints(bar)
        veil:SetColorTexture(0, 0, 0, .42)
        UI.Style.Border(bar, P.rim, "ARTWORK", -7)
        fade(bar.LeftTexture); fade(bar.RightTexture)
    end)
end
local subscribed = setmetatable({}, {__mode="k"})
local function characterList(page)
    if not styleable(page) then return end
    characterScroll(page.ScrollBar)
    local filter = page.filterDropdown or page.FilterDropdown
    if styleable(filter) then
        local arrow = filter.Arrow or filter.Button
        if styleable(arrow) then coolTexture(arrow.Texture or arrow) end
    end
    local box = page.ScrollBox
    if not styleable(box) or not box.ForEachFrame then return end
    local function acquired(_, row)
        if styleable(page) and styleable(box) then pcall(characterRow, row) end
    end
    local event = ScrollBoxListMixin and ScrollBoxListMixin.Event and ScrollBoxListMixin.Event.OnAcquiredFrame
    if event and box.RegisterCallback and not subscribed[box] then
        subscribed[box] = pcall(box.RegisterCallback, box, event, acquired, Skin)
    end
    box:ForEachFrame(function(row) pcall(characterRow, row) end)
end

-- A tab's template can change the font or constrain Text after selection.
-- Measure the actual localized label, not its already ellipsized width.
-- Only the FontString may wrap. No button gets resized or re-anchored.
local function fitCharacterTab(tab)
    if not styleable(tab) or not fitted[tab] then return end
    local label = tab.Text or (tab.GetFontString and tab:GetFontString())
    if not styleable(label) or not label.GetFont or not label.GetUnboundedStringWidth then return end
    local w, h = tab:GetWidth(), tab:GetHeight()
    if not UI.Public(w) or not UI.Public(h) or type(w) ~= "number" or type(h) ~= "number"
        or w < 36 or h < 14 then return end
    local face, size, flags = label:GetFont()
    local width = label:GetUnboundedStringWidth()
    if not UI.Public(face) or not UI.Public(size) or not UI.Public(flags) or not UI.Public(width)
        or not face or type(size) ~= "number" or type(width) ~= "number" or width <= 0 or size <= 0 then return end
    local room = math.floor(w-6)
    local target = math.min(12, math.floor(size * (room-1) / width))
    local wrap = target < 10 and h >= 24
    label:SetWidth(room)
    if label.SetHeight then label:SetHeight(h-3) end
    if label.SetJustifyH then label:SetJustifyH("CENTER") end
    if label.SetJustifyV then label:SetJustifyV("MIDDLE") end
    if label.SetWordWrap then label:SetWordWrap(wrap) end
    if label.SetNonSpaceWrap then label:SetNonSpaceWrap(wrap) end
    if label.SetMaxLines then label:SetMaxLines(wrap and 2 or 1) end
    local px = wrap and math.min(12, math.floor((h-4)/2)) or math.max(9, target)
    for n=px,9,-1 do
        if not label:SetFont(face, n, flags or "") then break end
        if not label.IsTruncated then break end
        local cut = label:IsTruncated()
        if not UI.Public(cut) or not cut then break end
    end
end
local function characterTab(tab)
    if not styleable(tab) then return end
    if not fitted[tab] then
        fitted[tab] = true
        if tab.HookScript then
            local function refit(t) pcall(fitCharacterTab, t) end
            for _, event in ipairs({"OnShow","OnSizeChanged","OnEnter","OnLeave"}) do
                pcall(tab.HookScript, tab, event, refit)
            end
        end
    end
    fitCharacterTab(tab)
end
local paperWatched = setmetatable({}, {__mode="k"})
local function characterPass(frame)
    if not styleable(CharacterFrame) then return end
    if frame == CharacterFrame then
        pcall(paperArt)
        -- Returning from another page can rebuild decorations without a
        -- new CharacterFrame OnShow. Watch only the native paper doll.
        local paper = _G.PaperDollFrame
        if styleable(paper) and not paperWatched[paper] and paper.HookScript then
            paperWatched[paper] = pcall(paper.HookScript, paper, "OnShow", function(f)
                if styleable(f) and styleable(CharacterFrame) then pcall(paperArt) end
            end)
        end
        for i=1,5 do pcall(characterTab, _G["CharacterFrameTab"..i]) end
        if isTable(frame.Tabs) then
            for _, tab in ipairs(frame.Tabs) do pcall(characterTab, tab) end
        end
    elseif frame == _G.ReputationFrame or frame == _G.TokenFrame
        or frame == CharacterFrame.ReputationFrame or frame == CharacterFrame.TokenFrame then
        characterList(frame)
    end
end

-- MinimalScrollBar (quest text, journal) keeps its thumb in the track, earlier templates on the bar itself.
local function thumbOf(bar)
    return bar.Thumb or isTable(bar.Track) and bar.Track.Thumb or nil
end
local function tintThumb(bar)
    local thumb, track = thumbOf(bar), bar.Track
    for _, key in ipairs({"Back", "Forward"}) do
        if isTable(bar[key]) then coolTexture(bar[key].Texture) end
    end
    if isTable(thumb) then
        for _, key in ipairs({"Begin", "Middle", "End"}) do
            local piece = thumb[key]
            if isTable(piece) and piece.SetVertexColor then
                if piece.SetDesaturated then piece:SetDesaturated(true) end
                piece:SetVertexColor(P.frost[1], P.frost[2], P.frost[3], 1)
            end
        end
    end
    if isTable(track) then
        for _, key in ipairs({"Begin", "Middle", "End"}) do fade(track[key]) end
    end
end

local function textureName(button, getter)
    local texture = button[getter] and button[getter](button)
    return isTable(texture) and nameOf(texture) or ""
end

local function kind(child, parentKey)
    if not child.IsObjectType then return end
    local name = child.GetName and child:GetName() or ""
    if child:IsObjectType("Button") then
        local label = child.GetText and child:GetText()
        -- A labelled "Close" button (SettingsPanel.CloseButton) is a normal button, not the X.
        -- Parent keys vary: CloseButton, TopCloseButton (SplashFrame), ClosePanelButton.
        local key = type(parentKey) == "string" and parentKey or ""
        if (label == nil or label == "") and (key:find("CloseButton$") or key == "ClosePanelButton"
            or type(name) == "string" and name:find("CloseButton$")) then return "close" end
        if child:IsObjectType("CheckButton") and child.GetCheckedTexture and child:GetCheckedTexture() then
            -- Side tabs and profession buttons are CheckButtons too: with an icon they are not check boxes.
            return (isTable(child.Icon) or isTable(child.IconTexture)) and "slot" or "check"
        end
        if (label == nil or label == "") and (parentKey and tostring(parentKey):find("[Mm]ax") or parentKey and
            tostring(parentKey):find("[Mm]in") or type(name) == "string" and name:find("[Mm]aximize")
            or type(name) == "string" and name:find("[Mm]inimize")) then
            return "arrow"
        end
        if child.Left and (child.Middle or child.Center) and child.Right then
            -- The Tutorials tab of the Adventure Guide has no name, only the art of a tab.
            return (child.LeftActive or type(name) == "string" and name:find("Tab")) and "tab" or "button"
        end
        local normal = textureName(child, "GetNormalTexture")
        if normal:find("panel%-button") or normal:find("uipanelbutton") or normal:find("redbutton") then
            return "button"
        end
        if normal:find("quickslot") then return "slot" end
        if type(name) == "string" and name:find("Tab") and isTable(child.Icon) then return "slot" end
        if isTable(child.Icon) and (isTable(child.IconBorder) or isTable(child.Border)) then return "slot" end
    elseif child:IsObjectType("EditBox") then
        if child.Left or child.Middle or (type(name) == "string" and name:find("Box$")) then return "edit" end
    elseif isTable(child.Track) and isTable(thumbOf(child)) then
        return "scroll"
    elseif parentKey == "Inset" and child.IsObjectType and child:IsObjectType("Frame") then
        return "inset"
    end
end

-- Deep mode (spell book, professions, guild, ...): large Blizzard art such as parchment and row
-- backgrounds is replaced by an Aurora tone, and dark text is lightened. It repeats twice a second
-- while the window is open, because pooled rows and pages are created and recoloured later.
local deep = setmetatable({}, {__mode = "k"})
local checked = setmetatable({}, {__mode = "k"})

local function backing(texture)
    local parent = texture:GetParent()
    if not styleable(parent) or not parent.CreateTexture then return end
    local ok, drawLayer, sub = pcall(texture.GetDrawLayer, texture)
    local fill = parent:CreateTexture(nil, ok and drawLayer or "BACKGROUND", nil, math.max(-8, (sub or 0) - 1))
    fill:SetAllPoints(texture)
    fill:SetColorTexture(P.inset[1], P.inset[2], P.inset[3], .55)
end

-- Pictures that are content, not window art (warband campsite previews): never faded.
local function isContent(region)
    local frame = region:GetParent()
    for _ = 1, 8 do
        if not isTable(frame) then return false end
        local name = frame.GetName and frame:GetName()
        if type(name) == "string" and (name:find("WarbandScene") or name:find("Campsite")) then return true end
        frame = frame.GetParent and frame:GetParent()
    end
    return false
end

-- Suggested Content reuses its red parchment ink for reward captions.
-- Check the exact three description fields, never the contents of the text.
local function suggestionDescription(root, region)
    local page = root.suggestFrame
    if not styleable(page) then return end
    for i = 1, 3 do
        local card = page["Suggestion"..i]
        local center = styleable(card) and card.centerDisplay
        local box = styleable(center) and center.description
        if styleable(box) and box.text == region and region:GetParent() == box then return true end
    end
end

-- Dialogue windows: Blizzard writes for light parchment, which this skin fades. Two inks stay dark there:
-- the brown of greetings and options (.18, .12, .06), just outside the neutral rule in deepRegion, and the
-- colour codes inside the text itself (quest titles carry black, "(Quest)" dark blue). SetFixedColor drops
-- those codes, exactly like Blizzard's own dark mode. Red and other bright warnings keep their colour.
-- Only windows this skin has darkened: a dialogue first opened in combat still has its parchment.
local spoken = setmetatable({}, {__mode = "k"})
local function open(object)
    return isTable(object) and not (object.IsForbidden and object:IsForbidden())
end
local function lightText(text, title)
    if not open(text) or not text.IsObjectType or not text:IsObjectType("FontString") then return end
    if title and text.SetFixedColor then text:SetFixedColor(true) end
    local r, g, b = text:GetTextColor()
    if not UI.Public(r) or not UI.Public(g) or not UI.Public(b) or type(r) ~= "number"
        or type(g) ~= "number" or type(b) ~= "number" then return end
    if math.max(r, g, b) < .45 then text:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1) end
end
local function lightDialogue(root)
    if not spoken[root] or not skinned[root] then return end
    local left = 400
    local function visit(frame, depth)
        if left <= 0 or depth > 9 or not open(frame) then return end
        left = left - 1
        if frame.IsObjectType and frame:IsObjectType("StatusBar") then return end
        local label = frame.IsObjectType and frame:IsObjectType("Button") and frame.GetFontString and frame:GetFontString()
        for _, region in ipairs({frame:GetRegions()}) do
            if UI.Public(region) then pcall(lightText, region, region == label) end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            if UI.Public(child) then pcall(visit, child, depth + 1) end
        end
    end
    visit(root, 1)
end

-- Letters and books use the same parchment (ItemTextFramePageBg). Stone, metal and other materials keep their art and ink.
local function lightPage()
    local page, ground = _G.ItemTextPageText, _G.ItemTextFramePageBg
    if not skinned[_G.ItemTextFrame] or not open(page) or not open(ground) then return end
    if not ground:IsShown() or ground:GetAlpha() ~= 0 then return end
    for _, tag in ipairs({"P", "H1", "H2", "H3"}) do pcall(page.SetTextColor, page, tag, P.ink[1], P.ink[2], P.ink[3]) end
end

local function deepRegion(region, root)
    if checked[region] or not styleable(region) or not region.IsObjectType then return end
    if region:IsObjectType("Texture") then
        local name = nameOf(region)
        -- No picture yet: the parchment of a themed quest (SealMaterialBG) gets its own only with that quest.
        if name == "" then return end
        checked[region] = true
        if isContent(region) then return end
        local width, height = region:GetWidth(), region:GetHeight()
        local calendar = name:find("calendar", 1, true) and not name:find("holiday", 1, true)
        if type(width) == "number" and type(height) == "number" and name ~= ""
            and not name:find("white8x8", 1, true)
            and ((width >= 200 and height >= 24) or (width >= 120 and height >= 60)
                or (calendar and width >= 60 and height >= 20)) then
            fade(region)
            -- The talent and spellbook window keeps art far beyond its visible area. A fill behind
            -- each piece showed as shaded boxes around it; the window's own backdrop is enough.
            if root ~= PlayerSpellsFrame then backing(region) end
        end
    elseif region:IsObjectType("FontString") and region.GetTextColor then
        local r, g, b, a = region:GetTextColor()
        if not UI.Public(r) or not UI.Public(g) or not UI.Public(b)
            or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
        -- Keep the neutral parchment rule separate from the exact journal colour.
        if math.max(r,g,b) - math.min(r,g,b) < .12 and (.299 * r + .587 * g + .114 * b) < .45 then
            region:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1)
        elseif root == _G.EncounterJournal and UI.Public(a) and type(a) == "number"
            and math.abs(r - .2824) < .001 and math.abs(g - .0157) < .001 and math.abs(b - .0157) < .001
            and suggestionDescription(root, region) then
            region:SetTextColor(P.ink[1], P.ink[2], P.ink[3], a)
        end
    end
end

-- Status bars convey native state (e.g. progress, reputation and spells).
-- Leave their textures and colours entirely to the client.
local function deepPass(root)
    local left = 800
    local function visit(frame, depth)
        if left <= 0 or depth > 9 or not styleable(frame) then return end
        left = left - 1
        if frame.IsObjectType and frame:IsObjectType("StatusBar") then return end
        for _, region in ipairs({frame:GetRegions()}) do
            if UI.Public(region) then pcall(deepRegion, region, root) end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            if UI.Public(child) then pcall(visit, child, depth + 1) end
        end
    end
    visit(root, 1)
end

-- Runs only while a deep window is open: process() shows it, and it hides itself once none is.
-- Gossip and quest windows fill their scroll lists only after OnShow, and Blizzard writes the
-- text in its dark parchment colour: a short burst repaints every frame so it never shows dark.
local ticker, elapsed, burst = CreateFrame("Frame"), 0, 0
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    burst = burst - dt
    if elapsed < .5 and burst <= 0 then return end
    elapsed = 0
    local busy = false
    for frame in pairs(deep) do
        if frame:IsShown() then
            busy = true
            UI.Foreign(frame, deepPass)
            UI.Foreign(frame, lightDialogue)
        end
    end
    if not busy then self:Hide() end
end)

local walk
local function arrowGlyph(button, parentKey)
    if button.auroraArrow then return end
    for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
        local texture = button[getter] and button[getter](button)
        if isTable(texture) then fade(texture) end
    end
    if button.SetHighlightTexture then
        pcall(button.SetHighlightTexture, button, "Interface\\Buttons\\WHITE8x8", "ADD")
        local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
        if isTable(highlight) and highlight.SetVertexColor then highlight:SetVertexColor(P.mint[1], P.mint[2], P.mint[3], .16) end
    end
    local name = button.GetName and button:GetName() or ""
    local key = tostring(parentKey or "") .. tostring(name)
    local grow = key:find("[Mm]ax") ~= nil
    -- Maximize points to the top right, minimize to the bottom left.
    local tip, tail, sx, sy = "TOPRIGHT", "BOTTOMLEFT", -1, -1
    if not grow then tip, tail, sx, sy = "BOTTOMLEFT", "TOPRIGHT", 1, 1 end
    local lines = {}
    local function line(a, ax, ay, b, bx, by)
        local l = button:CreateLine(nil, "OVERLAY", nil, 3)
        l:SetThickness(1.6)
        l:SetColorTexture(P.ink[1], P.ink[2], P.ink[3], 1)
        l:SetStartPoint(a, button, ax, ay)
        l:SetEndPoint(b, button, bx, by)
        lines[#lines + 1] = l
    end
    local ox = tip == "TOPRIGHT" and -6 or 6
    local oy = tip == "TOPRIGHT" and -6 or 6
    local tx = tail == "BOTTOMLEFT" and 6 or -6
    local ty = tail == "BOTTOMLEFT" and 6 or -6
    line(tail, tx, ty, tip, ox, oy)
    line(tip, ox, oy, tip, ox + sx * 6, oy)
    line(tip, ox, oy, tip, ox, oy + sy * 6)
    button.auroraArrow = lines
end

-- MailItemTemplate and MerchantItemTemplate carry dynamic quality,
-- selection and usability states. A Quickslot path can classify a merchant
-- item as a menu slot even when the numeric file ID would not.
local function nativeItemSlot(button)
    if not isTable(button.IconBorder) or not button.GetParent then return end
    local row = button:GetParent()
    if not styleable(row) or not row.GetParent or not row.GetName then return end
    local owner, name = row:GetParent(), row:GetName()
    if not isTable(owner) or not UI.Public(name) or type(name) ~= "string" then return end
    if owner == _G.InboxFrame and row.Button == button and button:IsObjectType("CheckButton") then
        return name:match("^MailItem[1-7]$") and _G[name] == row
    end
    return owner == _G.MerchantFrame and row.ItemButton == button and button:IsObjectType("ItemButton")
        and (name == "MerchantBuyBackItem" or name:match("^MerchantItem%d+$")) and _G[name] == row
end

local function snapMacro(region)
    if styleable(region) and region.SetRoundLayoutToNearestPixel then
        pcall(region.SetRoundLayoutToNearestPixel, region, true)
    end
end

-- The base style and Aurora each draw four edges. In this template
-- the two sets occupy the same pixels. Keep the focus-aware edges and
-- let their endpoints share anchors even at fractional layout scales.
local function trimMacroEdges(tab, base)
    local rim = tab.auroraRim
    if not isTable(rim) or #rim ~= 4 or #base ~= 4 then return end
    for _, edge in ipairs(rim) do
        if not styleable(edge) or edge:GetParent() ~= tab or edge:GetDrawLayer() ~= "OVERLAY" then return end
    end
    local top, bottom, left, right = rim[1], rim[2], rim[3], rim[4]
    for i, edge in ipairs({left, right}) do
        local side = i == 1 and "LEFT" or "RIGHT"
        edge:SetPoint("TOP"..side, top, "BOTTOM"..side, 0, 0)
        edge:SetPoint("BOTTOM"..side, bottom, "TOP"..side, 0, 0)
    end
    for _, edge in ipairs(rim) do snapMacro(edge) end
    for _, edge in ipairs(base) do fade(edge) end
    return bottom
end

-- The 32-high hit area starts two units above the header rule. Fit only
-- the new Mondstahl paint between that rule and the inset (30 units).
local compactMacroTabs = setmetatable({}, {__mode = "k"})
local function skinMacroTab(tab)
    local h = tab:GetHeight()
    if not Style.mondstahl or not styleable(_G.MacroFrame) or tab:GetParent() ~= _G.MacroFrame
        or not tab.isTopTab or not UI.Public(h) or type(h) ~= "number" or math.abs(h - 32) > .5 then
        return Style.Button(tab, true)
    end
    local existing, base = {}, {}
    for _, region in ipairs({tab:GetRegions()}) do existing[region] = true end
    Style.Button(tab, true)
    -- Include both rims and all four button states. Leave Blizzard's
    -- textures, tooltip, label dimensions and click target alone.
    for _, t in ipairs({tab:GetRegions()}) do
        if not existing[t] and styleable(t) and t:IsObjectType("Texture") and t:GetNumPoints() == 2 then
            if t:GetDrawLayer() == "BORDER" and t:GetParent() == tab and not t:GetName() then
                base[#base+1] = t
            end
            for i = 2, 1, -1 do
                local point, owner, anchor, x, y = t:GetPoint(i)
                if owner == tab and point == anchor and (point == "TOPLEFT" or point == "TOPRIGHT")
                    and (y == 0 or y == -1) then
                    t:SetPoint(point, tab, anchor, x, y - 2)
                end
            end
        end
    end
    compactMacroTabs[tab] = trimMacroEdges(tab, base) or true
end

local function skinChild(child, parentKey)
    if skinned[child] or not styleable(child) then return end
    -- Preserve native equipment state. The generic slot style is for menu icons.
    if child.IsObjectType and child:IsObjectType("ItemButton") and child.GetParent
        and _G.PaperDollItemsFrame and child:GetParent() == _G.PaperDollItemsFrame then return end
    if child.BarText and child.LeftTexture and child.RightTexture and child.IsObjectType
        and child:IsObjectType("StatusBar") then return end
    local what = kind(child, parentKey)
    if what == "button" or what == "tab" then
        if what == "tab" or child.Center then for _, key in ipairs(tabKeys) do fade(child[key]) end end
        if child == _G.MacroFrameTab1 or child == _G.MacroFrameTab2 then
            skinMacroTab(child)
        else
            Style.Button(child, true)
        end
    elseif what == "close" then
        Style.Close(child)
    elseif what == "check" then
        Style.Check(child)
    elseif what == "edit" then
        for _, key in ipairs({"Left", "Middle", "Right"}) do fade(child[key]) end
        if Style.EditBox then Style.EditBox(child) else Style.Inset(child) end
        if child.SetTextColor then child:SetTextColor(P.ink[1], P.ink[2], P.ink[3], 1) end
    elseif what == "arrow" then
        -- The template art is a red plate with the glyph baked in: hide it and draw the arrow itself.
        for _, key in ipairs(tabKeys) do fade(child[key]) end
        Style.Icon(child)
        arrowGlyph(child, parentKey)
    elseif what == "slot" then
        if nativeItemSlot(child) then return end
        fade(child.IconBorder); fade(child.Border); fade(child.Background); fade(child.IconOverlay)
        local normal = child.GetNormalTexture and child:GetNormalTexture()
        if isTable(normal) and nameOf(normal) ~= "" then fade(normal) end
        fade(child.SelectedTexture); fade(child.Selected); fade(child.TabBg)
        -- Side tabs carry their bevel as an unnamed, oversized texture behind the icon.
        if child.GetRegions then
            for _, region in ipairs({child:GetRegions()}) do
                if isTable(region) and nameOf(region):find("skilllinetab") then fade(region) end
            end
        end
        -- Native checked/highlight frames have their own size and do not fit the Aurora plate.
        for _, getter in ipairs({"GetPushedTexture", "GetCheckedTexture", "GetHighlightTexture"}) do
            local texture = child[getter] and child[getter](child)
            if isTable(texture) and nameOf(texture) ~= "" then
                fade(texture)
                if getter == "GetHighlightTexture" and child.SetHighlightTexture then
                    pcall(child.SetHighlightTexture, child, "Interface\\Buttons\\WHITE8x8", "ADD")
                    local own = child:GetHighlightTexture()
                    if isTable(own) and own.SetVertexColor then own:SetVertexColor(P.mint[1], P.mint[2], P.mint[3], .16) end
                end
            end
        end
        Style.Icon(child)
        if child.SetChecked and child.GetChecked and not hooked[child] then
            hooked[child] = true
            pcall(hooksecurefunc, child, "SetChecked", function(self, checked) pcall(Style.Select, self, checked and true) end)
            pcall(Style.Select, child, child:GetChecked() and true)
        end
    elseif what == "scroll" then
        tintThumb(child)
    elseif what == "inset" then
        fade(child.Bg); fade(child.NineSlice)
        Style.Inset(child)
    end
    if what then
        skinned[child] = true
    elseif child.IsObjectType and child:IsObjectType("Frame") and not child:IsObjectType("ItemButton") then
        stripArt(child)
    end
end

-- Blizzard_MacroUI (Retail). The selector uses the normal texture as the
-- macro icon. Neither generic icon styling nor its highlight replacement
-- belongs in the scroll box. Use only this selector's initialized buttons.
local macroBoxes = setmetatable({}, {__mode = "k"})
local function macroChild(owner, child)
    return styleable(child) and child.GetParent and child:GetParent() == owner
end

local function macroSize(t, w, h)
    local width, height = t:GetSize()
    return UI.Public(width) and UI.Public(height) and type(width) == "number" and type(height) == "number"
        and math.abs(width - w) < 1.5 and math.abs(height - h) < 1.5
end

local function macroPlate(button)
    if not styleable(button) or not button.GetRegions then return end
    if ornamented[button] then return true end
    local icon = button.Icon
    if not macroChild(button, icon) or not button.SelectedTexture or not button.Highlight then return end
    -- SelectorButtonTemplate: the one anonymous 45x45 BACKGROUND under
    -- the 36x36 Icon. File IDs may be numeric. Leave unknown templates alone.
    local art
    for _, t in ipairs({button:GetRegions()}) do
        if t ~= icon and t ~= button.SelectedTexture and t ~= button.Highlight
            and styleable(t) and t:IsObjectType("Texture") and t:GetDrawLayer() == "BACKGROUND"
            and not t:GetName() then
            local point, parent, anchor = t:GetPoint(1)
            if point == "CENTER" and parent == button and anchor == "CENTER" and macroSize(t, 45, 45) then
                if art then return end
                art = t
            end
        end
    end
    if not art then return end
    for i, c in ipairs({P.rim, P.inset}) do
        local offset = 3 - i
        local panel = button:CreateTexture(nil, "BACKGROUND", nil, -1 - offset)
        panel:SetPoint("TOPLEFT", icon, "TOPLEFT", -offset, offset)
        panel:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", offset, -offset)
        panel:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
        snapMacro(panel)
    end
    fade(art)
    ornamented[button] = true
    return true
end

local function macroGrid(frame)
    local selector = frame.MacroSelector
    if not macroChild(frame, selector) or selector.buttonTemplate ~= "MacroButtonTemplate" then return end
    local box = selector.ScrollBox
    if not macroChild(selector, box) then return end
    local function paint(button)
        if styleable(frame) and macroChild(frame, selector) and macroChild(selector, box)
            and styleable(button) and button.selectorFrame == selector then macroPlate(button) end
    end
    local function initialized(_, button)
        if InCombatLockdown() then queue[frame] = true; return end
        -- A recycled row can arrive after the OnShow protection has returned.
        UI.Foreign(button, paint)
    end
    macroBoxes[box] = true
    if not subscribed[box] and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        subscribed[box] = pcall(ScrollUtil.AddInitializedFrameCallback, box, initialized, Skin, false)
    end
    if selector.initialized and box.ForEachFrame then
        box:ForEachFrame(function(button) initialized(Skin, button) end)
    end
    local detail = frame.SelectedMacroButton
    if macroChild(frame, detail) then
        skinned[detail] = true
        if macroPlate(detail) and macroChild(frame, _G.MacroFrameSelectedMacroBackground) then
            fade(_G.MacroFrameSelectedMacroBackground)
        end
    end
end

local function macroTab(tab)
    if (tab == _G.MacroFrameTab1 or tab == _G.MacroFrameTab2) and macroChild(_G.MacroFrame, tab)
        and macroChild(tab, tab.Text) then
        -- The native top tabs offset labels by -4 / -8 for their raised art.
        local bottom, marker = compactMacroTabs[tab], tab.auroraSelectMarker
        tab.Text:SetPoint("CENTER", tab, "CENTER", 0, bottom and -1 or 0)
        if isTable(bottom) and macroChild(tab, marker) and macroChild(tab, bottom) then
            -- Keep the 2-high indicator clear of the two vertical strokes.
            local inset = Style.Spacing.small
            marker:SetPoint("BOTTOMLEFT", bottom, "TOPLEFT", inset, 0)
            marker:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", -inset, 0)
            snapMacro(marker)
        end
    end
end

local function macroTrim(frame)
    if not macroChild(frame, frame.MacroSelector) or frame.MacroSelector.buttonTemplate ~= "MacroButtonTemplate" then return end
    for i = 1, 2 do
        local tab = _G["MacroFrameTab"..i]
        if macroChild(frame, tab) and skinned[tab] and UI.Public(frame.selectedTab) then
            Style.Select(tab, frame.selectedTab == i)
            macroTab(tab)
        end
    end
    local delete, new, exit = _G.MacroDeleteButton, _G.MacroNewButton, _G.MacroExitButton
    local function original(button, corner)
        if not macroChild(frame, button) or not macroSize(button, 80, 22) then return false end
        local point, relative, anchor = button:GetPoint(1)
        return point == corner and relative == frame and anchor == corner and button:GetNumPoints() == 1
    end
    if original(delete, "BOTTOMLEFT") and original(new, "BOTTOMRIGHT") and original(exit, "BOTTOMRIGHT")
        and macroChild(frame, frame.Inset) then
        -- Keep the destructive action separate. The stock 80-wide buttons
        -- are just 77 apart. Share a baseline and a gap, preserving sizes.
        local gap = Style.Spacing.small
        exit:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -gap, gap)
        new:SetPoint("BOTTOMRIGHT", exit, "BOTTOMLEFT", -gap, 0)
        -- Two units clear of both the 22-high buttons and the counter at y=30.
        frame.Inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -gap, 28)
        for _, item in ipairs({delete, new, exit, frame.Inset, frame}) do
            if item ~= frame then snapMacro(item) end
            for _, edge in ipairs(item.auroraRim or item.auroraBorder or {}) do snapMacro(edge) end
        end
    end
    -- The scroll portrait and both halves of the embossed divider are
    -- MacroFrame's own decorations, independent of the selected macro.
    if macroChild(frame, _G.MacroFramePortrait) then fade(_G.MacroFramePortrait) end
    local left = _G.MacroHorizontalBarLeft
    if not macroChild(frame, left) or ornamented[frame] then return end
    for _, t in ipairs({frame:GetRegions()}) do
        if styleable(t) and t:IsObjectType("Texture") and not t:GetName() and t:GetDrawLayer() == "ARTWORK" then
            local point, relative, anchor = t:GetPoint(1)
            if point == "LEFT" and relative == left and anchor == "RIGHT" and macroSize(t, 75, 16) then
                decorateOnce(frame, function()
                    local line = Style.Divider(frame, P.rim)
                    line:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -218)
                    line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -218)
                    snapMacro(line)
                    fade(left)
                    fade(t)
                end)
                break
            end
        end
    end
end

-- Direct children first; named keys give the template role (Inset, CloseButton).
function walk(frame, depth, budget)
    if depth > 4 or budget.left <= 0 or not styleable(frame) or macroBoxes[frame] then return end
    local named = {}
    for key, value in pairs(frame) do
        if type(key) == "string" and isTable(value) and value.GetObjectType then named[value] = key end
    end
    for _, child in ipairs({frame:GetChildren()}) do
        if UI.Public(child) and not skinned[child] then
            budget.left = budget.left - 1
            UI.Foreign(child, function(f) skinChild(f, named[f]) end)
        end
        if UI.Public(child) and budget.left > 0 then
            UI.Foreign(child, function(f)
                -- Item buttons and pooled rows carry no window art; their children are not walked.
                if not (f.IsObjectType and f:IsObjectType("ItemButton")) then walk(f, depth + 1, budget) end
            end)
        end
    end
end

-- The world map's events page has a plain yellow fill at the bottom (a colour, no file or atlas),
-- normally hidden under the parchment the skin fades. Only such unnamed BACKGROUND fills go.
local function fadeEventsFill()
    local events = isTable(QuestMapFrame) and QuestMapFrame.EventsFrame
    if not styleable(events) or not events.GetRegions then return end
    for _, region in ipairs({events:GetRegions()}) do
        if UI.Public(region) and region.IsObjectType and region:IsObjectType("Texture") and nameOf(region) == ""
            and region:GetDrawLayer() == "BACKGROUND" then
            fade(region)
        end
    end
end

local function skinWindow(frame)
    if skinned[frame] then return end
    skinned[frame] = true
    stripArt(frame)
    -- Dialogs (StaticPopup) have no title: a thin top strip instead of a header band over the text.
    Style.Window(frame, dialogs[frame] and 8 or 30, GROUND)
    -- SettingsPanel has both: ClosePanelButton is the X, CloseButton the labelled button below.
    local close = frame.ClosePanelButton or frame.CloseButton
    if isTable(close) then skinChild(close, "CloseButton") end
end

-- The game menu builds its buttons from a pool after the frame is shown; they are plain buttons
-- with red template art, so they are skinned as panel buttons whenever the menu opens.
local function skinMenuButtons(frame)
    if not styleable(frame) then return end
    -- Pool buttons sit directly on the menu; dialog buttons may sit in a ButtonContainer.
    local children = {frame:GetChildren()}
    if dialogs[frame] then
        for _, container in ipairs(children) do
            if styleable(container) and container.GetChildren and not (container.IsObjectType and container:IsObjectType("Button")) then
                for _, child in ipairs({container:GetChildren()}) do children[#children + 1] = child end
            end
        end
    end
    for _, child in ipairs(children) do
        if UI.Public(child) and not skinned[child] then
            UI.Foreign(child, function(button)
                if not styleable(button) or not button.IsObjectType or not button:IsObjectType("Button") then return end
                local label = button.GetText and button:GetText()
                if UI.Public(label) and type(label) == "string" and label ~= "" then
                    skinned[button] = true
                    for _, key in ipairs(tabKeys) do fade(button[key]) end
                    fade(button.Center); fade(button.Background); fade(button.BG)
                    Style.Button(button, true)
                end
            end)
        end
    end
end

-- Adventure Guide: the tutorial page writes dark red on parchment, and the bottom labels are cut off in the narrow tabs.
local function journalPass(frame)
    local page = styleable(frame.TutorialsFrame) and frame.TutorialsFrame.Contents
    if styleable(page) then
        for key, color in pairs({Header = P.accent or P.ink, Description = P.ink}) do
            if styleable(page[key]) then page[key]:SetTextColor(color[1], color[2], color[3], 1) end
        end
        coolTexture(page.Divider)
    end
    if isTable(frame.Tabs) then
        -- Blizzard selected the tab before the window was skinned: mark it now, later changes come through the hooks.
        local chosen = frame.selectedTab
        for _, tab in ipairs(frame.Tabs) do
            pcall(characterTab, tab)
            if styleable(tab) and skinned[tab] and Style.Select and UI.Public(chosen) then
                pcall(Style.Select, tab, chosen ~= nil and tab:GetID() == chosen)
            end
        end
    end
end

-- "An instance has been formed": the picture of the dungeon stays, a little darker. The small button only hides the window
-- (the queue goes on), so it keeps Blizzard's minus and never becomes an X. Widget methods only, no click is touched.
local function readyPass(frame)
    if styleable(frame.background) and frame.background.SetVertexColor then frame.background:SetVertexColor(.6, .6, .6) end
    coolTexture(frame.bottomArt)
    if styleable(frame.instanceInfo) then coolTexture(frame.instanceInfo.underline) end
end
local function keepMinus(frame)
    local name = frame.GetName and frame:GetName()
    local button = type(name) == "string" and name:find("^LFGDungeonReady") and _G[name .. "CloseButton"]
    if not styleable(button) then return end
    skinned[button] = true
    for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture"}) do
        if button[getter] then coolTexture(button[getter](button)) end
    end
end

local function process(frame)
    if InCombatLockdown() then
        queue[frame] = true
        return
    end
    UI.Foreign(frame, function(f)
        if not styleable(f) then return end
        if pages[f] then stripArt(f) else skinWindow(f) end
        if f == WorldMapFrame then fadeEventsFill() end
        keepMinus(f)
        if f == _G.LFGDungeonReadyDialog then pcall(readyPass, f) end
        if f == _G.MacroFrame then pcall(macroGrid, f) end
        walk(f, 1, {left = 400})
        if f == _G.MacroFrame then pcall(macroTrim, f) end
        pcall(characterPass, f)
        if f == _G.EncounterJournal then pcall(journalPass, f) end
        if deep[f] then
            deepPass(f)
            lightDialogue(f)
            burst = .6
            ticker:Show()
        end
        if f == _G.ItemTextFrame then lightPage() end
        if f == GameMenuFrame or dialogs[f] then
            skinMenuButtons(f)
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function() UI.Foreign(f, skinMenuButtons) end)
            end
        end
    end)
end

-- Frames that exist at login, and load-on-demand frames listed with their addon.
local frames = {
    {"CharacterFrame"}, {"ReputationFrame"}, {"CharacterFrame.ReputationFrame"}, {"ReputationDetailFrame"},
    {"ReputationFrame.ReputationDetailFrame"}, {"CharacterFrame.ReputationFrame.ReputationDetailFrame"},
    {"TokenFrame"}, {"CharacterFrame.TokenFrame"}, {"SpellBookFrame"}, {"PlayerSpellsFrame", "Blizzard_PlayerSpells"},
    {"GossipFrame"}, {"QuestFrame"}, {"MerchantFrame"}, {"MailFrame"}, {"OpenMailFrame"}, {"TradeFrame"},
    {"FriendsFrame"}, {"PVEFrame"}, {"ChannelFrame"}, {"HelpFrame"}, {"GameMenuFrame"}, {"DressUpFrame"},
    {"ItemTextFrame"}, {"PetStableFrame"}, {"TaxiFrame"}, {"BankFrame"}, {"ColorPickerFrame"},
    {"ChatConfigFrame"}, {"TimeManagerFrame"}, {"TokenFramePopup"}, {"QuestLogPopupDetailFrame"},
    {"LootFrame"}, {"ReadyCheckFrame"}, {"ContainerFrameCombinedBags"}, {"AddonList"}, {"SplashFrame"},
    {"LFGDungeonReadyDialog"}, {"LFGDungeonReadyStatus"},
    {"StaticPopup1"}, {"StaticPopup2"}, {"StaticPopup3"}, {"StaticPopup4"},
    {"WorldMapFrame", "Blizzard_WorldMap"}, {"EncounterJournal", "Blizzard_EncounterJournal"},
    {"CollectionsJournal", "Blizzard_Collections"}, {"AchievementFrame", "Blizzard_AchievementUI"},
    {"AuctionHouseFrame", "Blizzard_AuctionHouseUI"}, {"ProfessionsFrame", "Blizzard_Professions"},
    {"ProfessionsCustomerOrdersFrame", "Blizzard_ProfessionsCustomerOrders"},
    {"CommunitiesFrame", "Blizzard_Communities"}, {"InspectFrame", "Blizzard_InspectUI"},
    {"CalendarFrame", "Blizzard_Calendar"}, {"MacroFrame", "Blizzard_MacroUI"},
    {"ItemUpgradeFrame", "Blizzard_ItemUpgradeUI"}, {"GuildBankFrame", "Blizzard_GuildBankUI"},
    {"ProfessionsBookFrame", "Blizzard_ProfessionsBook"}, {"GuildFrame"},
    {"ItemSocketingFrame", "Blizzard_ItemSocketingUI"}, {"ClassTrainerFrame", "Blizzard_TrainerUI"},
    {"SettingsPanel", "Blizzard_Settings"}, {"ScrappingMachineFrame", "Blizzard_ScrappingMachineUI"},
    {"ItemInteractionFrame", "Blizzard_ItemInteractionUI"}, {"VoidStorageFrame", "Blizzard_VoidStorageUI"},
    {"PlayerChoiceFrame", "Blizzard_PlayerChoice"}, {"WeeklyRewardsFrame", "Blizzard_WeeklyRewards"},
    {"GenericTraitFrame", "Blizzard_GenericTraitUI"}, {"HousingDashboardFrame", "Blizzard_HousingDashboard"},
    {"QuestMapFrame.DetailsFrame", "Blizzard_WorldMap"},
}
for index = 1, 13 do frames[#frames + 1] = {"ContainerFrame" .. index} end

local deepNames = {PlayerSpellsFrame = true, SpellBookFrame = true, ProfessionsFrame = true,
    ProfessionsBookFrame = true, CommunitiesFrame = true, CollectionsJournal = true, EncounterJournal = true,
    AchievementFrame = true, MerchantFrame = true, CalendarFrame = true, ProfessionsCustomerOrdersFrame = true, FriendsFrame = true,
    QuestFrame = true, GossipFrame = true, GuildFrame = true, ReputationFrame = true, TokenFrame = true,
    ["CharacterFrame.ReputationFrame"] = true, ["CharacterFrame.TokenFrame"] = true,
    ["ReputationFrame.ReputationDetailFrame"] = true, ReputationDetailFrame = true,
    ["CharacterFrame.ReputationFrame.ReputationDetailFrame"] = true,
    -- Quest details in the world map's quest log only: the map itself must keep its large tiles.
    ["QuestMapFrame.DetailsFrame"] = true}

-- Content pages of a window (no window frame of their own): only their art and controls are skinned.
local pageNames = {["ReputationFrame"] = true, ["CharacterFrame.ReputationFrame"] = true,
    ["QuestMapFrame.DetailsFrame"] = true,
    ["TokenFrame"] = true, ["CharacterFrame.TokenFrame"] = true}

local function resolve(name)
    local object = _G
    for part in name:gmatch("[^.]+") do
        if not isTable(object) then return end
        object = object[part]
    end
    return object
end

local function hookFrame(name)
    local frame = resolve(name)
    if not styleable(frame) or hooked[frame] or not frame.HookScript then return end
    hooked[frame] = true
    if deepNames[name] then deep[frame] = true end
    if name == "GossipFrame" or name == "QuestFrame" then
        spoken[frame] = true
        -- Blizzard recolours the whole list with every quest log update: answer in the same frame.
        if type(frame.UpdateTheme) == "function" then
            hooksecurefunc(frame, "UpdateTheme", function() UI.Foreign(frame, lightDialogue) end)
        end
    end
    if pageNames[name] then pages[frame] = true end
    if name:find("^StaticPopup%d$") or name:find("^LFGDungeonReady") then dialogs[frame] = true end
    UI.Foreign(frame, function(f)
        f:HookScript("OnShow", process)
        if f:IsShown() then process(f) end
    end)
end

function Skin.Apply()
    for _, entry in ipairs(frames) do
        -- The game menu of the Forever look is drawn by GameLook.lua.
        if not (UI.LookStyle and entry[1] == "GameMenuFrame") then hookFrame(entry[1]) end
    end
end

-- New page in an open gossip or quest window (no new OnShow): repaint right away.
local pageEvents = CreateFrame("Frame")
for _, event in ipairs({"GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE"}) do
    pcall(pageEvents.RegisterEvent, pageEvents, event)
end
local function repaintSoon()
    for frame in pairs(deep) do
        if frame:IsShown() then
            burst = .6
            ticker:Show()
            return
        end
    end
end
-- Another quest in an open quest log or popup fills the same frames anew.
if type(QuestInfo_Display) == "function" then hooksecurefunc("QuestInfo_Display", repaintSoon) end
pcall(pageEvents.RegisterEvent, pageEvents, "ITEM_TEXT_READY")
pageEvents:SetScript("OnEvent", function(_, event)
    if event ~= "ITEM_TEXT_READY" then return repaintSoon() end
    lightPage()
    -- Blizzard's own handler may run after this one.
    if C_Timer and C_Timer.After then C_Timer.After(0, lightPage) end
end)

-- Dialog and menu buttons are created lazily by pools; skin them whenever the owner is shown again.
local function hookTabs()
    local function mark(tab, selected)
        if styleable(tab) and skinned[tab] and Style.Select then Style.Select(tab, selected) end
        fitCharacterTab(tab)
        if tab == _G.MacroFrameTab1 or tab == _G.MacroFrameTab2 then macroTab(tab) end
    end
    if type(PanelTemplates_TabResize) == "function" then
        hooksecurefunc("PanelTemplates_TabResize", function(tab) pcall(fitCharacterTab, tab) end)
    end
    if type(PanelTemplates_SelectTab) == "function" then
        hooksecurefunc("PanelTemplates_SelectTab", function(tab) pcall(mark, tab, true) end)
    end
    if type(PanelTemplates_DeselectTab) == "function" then
        hooksecurefunc("PanelTemplates_DeselectTab", function(tab) pcall(mark, tab, false) end)
    end
end

----------------------------------------------------------------------------------------------
-- Merchant: two pages side by side (items 1-10 left, 11-20 right).
----------------------------------------------------------------------------------------------
local merchant = {ready = false}
local PER_PAGE, GAP = 20, 24

local function itemButton(index) return _G["MerchantItem" .. index] end

local function capture()
    if merchant.captured then return true end
    local frame = MerchantFrame
    if not isTable(frame) or not itemButton(1) or not itemButton(2) or not itemButton(3) then return false end
    merchant.width = frame:GetWidth()
    merchant.second = {itemButton(2):GetPoint()}
    merchant.third = {itemButton(3):GetPoint()}
    merchant.buyback = {}
    for index = 11, 12 do
        local button = itemButton(index)
        if button then merchant.buyback[index] = {button:GetPoint()} end
    end
    merchant.captured = true
    return true
end

local function createButtons()
    for index = 1, PER_PAGE do
        if not itemButton(index) then
            local ok = pcall(CreateFrame, "Frame", "MerchantItem" .. index, MerchantFrame, "MerchantItemTemplate")
            if not ok or not itemButton(index) then return false end
        end
    end
    return true
end

local function layoutMerchant()
    if not merchant.ready or not styleable(MerchantFrame) then return end
    local frame = MerchantFrame
    local items = GetMerchantNumItems and GetMerchantNumItems() or 0
    local wide = (frame.selectedTab == nil or frame.selectedTab == 1) and type(items) == "number" and items > 10
    if wide then
        local first, second = itemButton(1), itemButton(2)
        local blockWidth = (second:GetRight() and first:GetLeft()) and (second:GetRight() - first:GetLeft()) or 316
        merchant.extent = merchant.extent or blockWidth + GAP
        frame:SetWidth(merchant.width + merchant.extent)
        for index = 11, PER_PAGE do
            local button = itemButton(index)
            button:ClearAllPoints()
            if index <= items - ((frame.page or 1) - 1) * PER_PAGE then button:Show() end
            local slot = index - 10
            if slot == 1 then
                button:SetPoint("TOPLEFT", second, "TOPRIGHT", GAP, 0)
            elseif slot % 2 == 0 then
                local p = merchant.second
                button:SetPoint(p[1], itemButton(index - 1), p[3], p[4], p[5])
            else
                local p = merchant.third
                button:SetPoint(p[1], itemButton(index - 2), p[3], p[4], p[5])
            end
        end
    else
        frame:SetWidth(merchant.width)
        for index, p in pairs(merchant.buyback) do
            local button = itemButton(index)
            button:ClearAllPoints()
            button:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
        for index = (BUYBACK_ITEMS_PER_PAGE or 12) + 1, PER_PAGE do
            local button = itemButton(index)
            if button then button:Hide() end
        end
    end
end

function Skin.SetupMerchant()
    if merchant.ready or settings.merchantWide == false then return end
    if not styleable(MerchantFrame) or type(MerchantFrame_Update) ~= "function" then return end
    if not capture() or not createButtons() then return end
    -- Only now is it safe to change the page size: all 20 buttons exist.
    MERCHANT_ITEMS_PER_PAGE = PER_PAGE
    merchant.ready = true
    hooksecurefunc("MerchantFrame_Update", layoutMerchant)
    for _, name in ipairs({"MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton",
        "MerchantSellAllJunkButton", "MerchantBuyBackItemItemButton"}) do
        local button = _G[name]
        if isTable(button) then UI.Foreign(button, function(f) skinChild(f, nil) end) end
    end
    if MerchantFrame:IsShown() then pcall(MerchantFrame_Update) end
end

----------------------------------------------------------------------------------------------
-- Baganator: registers an Aurora skin through its skin API when the addon is present.
----------------------------------------------------------------------------------------------
local function skinBaganatorRegion(details)
    if not isTable(details) or not isTable(details.region) then return end
    local region, regionType = details.region, details.regionType
    UI.Foreign(region, function(f)
        if not styleable(f) then return end
        if regionType == "ButtonFrame" then
            stripArt(f)
            if not skinned[f] then skinned[f] = true; Style.Window(f, 24, GROUND) end
            walk(f, 1, {left = 200})
            if not hooked[f] and f.HookScript then
                hooked[f] = true
                -- Baganator builds its toolbar buttons after the window; skin them on every show.
                f:HookScript("OnShow", function(self)
                    UI.Foreign(self, function(frame) walk(frame, 1, {left = 200}) end)
                end)
            end
        elseif type(regionType) == "string" and regionType:find("Button") and regionType ~= "ItemButton"
            and regionType ~= "ButtonFrame" then
            if not skinned[f] then
                skinned[f] = true
                for _, key in ipairs(tabKeys) do fade(f[key]) end
                Style.Button(f, true)
            end
        elseif regionType == "SearchBox" or regionType == "EditBox" then
            if not skinned[f] then
                skinned[f] = true
                for _, key in ipairs({"Left", "Middle", "Right"}) do fade(f[key]) end
                Style.Inset(f)
            end
        elseif regionType == "CheckBox" then
            if not skinned[f] then skinned[f] = true; Style.Check(f) end
        elseif regionType == "TrimScrollBar" or regionType == "ScrollBar" then
            tintThumb(f)
        end
    end)
end

function Skin.SetupBaganator()
    if settings.baganatorSkin == false or Skin.baganator then return end
    local skins = Baganator and Baganator.API and Baganator.API.Skins
    if not isTable(skins) then return end
    -- Baganator owns the choice. Register the existing stable skin ID only.
    -- A legacy global listener would decorate even when another skin is active.
    if type(skins.RegisterSkin) ~= "function" then return end
    local handler = function(details) pcall(skinBaganatorRegion, details) end
    local ok, registered = pcall(skins.RegisterSkin, "NoRushFlow Mondstahl", "norushflow", handler)
    Skin.baganator = ok and registered ~= false
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_ENABLED" then
        Skin.Apply()
        for frame in pairs(queue) do queue[frame] = nil; process(frame) end
        for _, frame in pairs({CharacterFrame, ReputationFrame, TokenFrame}) do
            if styleable(frame) and frame.IsShown and frame:IsShown() then pcall(characterPass, frame) end
        end
        Skin.SetupMerchant()
    elseif event == "PLAYER_LOGIN" then
        hookTabs()
        Skin.Apply()
        Skin.SetupMerchant()
        Skin.SetupBaganator()
    elseif name == "Baganator" then
        Skin.SetupBaganator()
    elseif type(name) == "string" and name:find("^Blizzard_") then
        Skin.Apply()
    end
end)
end)
