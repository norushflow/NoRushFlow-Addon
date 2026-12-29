-- Zentrale #28: one compact card on both clients. Every kind of guide line, the whole geometry with different fonts and
-- UI scales, and the arrow. Real modules, a small strict frame model with real positions. No vendor code.
local unpack = unpack or table.unpack
local W, H, combat, font = 1920, 1080, false, 1
local frames, env, root = {}, nil, nil
local M = {}
M.__index = M
local function frame(kind, name, parent)
    local f = setmetatable({kind=kind, name=name, parent=parent, shown=true, alpha=1, scale=1, points={}, scripts={},
        width=0, height=0, writes=0}, M)
    if name then env[name] = f end
    frames[#frames+1] = f
    return f
end
local function write(f)
    local p = f
    while p do assert(not (combat and p.secure), "protected frame changed in combat") p = p.parent end
    f.writes = f.writes+1
end
for _, k in ipairs({"RegisterForClicks", "SetClampedToScreen", "SetJustifyH", "SetWordWrap", "SetTexture", "SetVertexColor",
    "SetTexCoord", "SetRotation", "SetShadowColor", "SetShadowOffset", "SetTextColor", "SetMaxLines", "SetFrameLevel", "SetAllPoints"}) do
    M[k] = function() end
end
function M:IsForbidden() return false end
function M:IsProtected() return self.secure or false end
function M:GetFrameStrata() return self.strata or "MEDIUM" end
function M:SetFrameStrata(v) self.strata = v end
function M:GetFrameLevel() return 2 end
function M:IsShown() return self.shown end
function M:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function M:Show() write(self) self.shown = true end
function M:Hide() write(self) self.shown = false end
function M:SetShown(v) if v then self:Show() else self:Hide() end end
function M:SetScript(k, fn) self.scripts[k] = fn end
function M:SetParent(p) self.parent = p end
function M:CreateTexture() return frame("Texture", nil, self) end
function M:CreateFontString() local f = frame("Text", nil, self) f.size = 13 return f end
function M:SetColorTexture(...) self.fill = {...} end
function M:SetEnabled(v) self.enabled = v end
function M:GetAlpha() return self.alpha end
function M:SetAlpha(v) self.alpha = v end
function M:GetScale() return self.scale end
function M:SetScale(v) write(self) self.scale = v end
function M:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function M:SetFont(_, size) self.size = size end
function M:GetFont() return "font", self.size, "" end
function M:SetText(v) self.text = v end
function M:GetText() return self.text end
function M:SetWidth(v) self.width = v end
function M:SetHeight(v) self.height = v end
function M:SetSize(w, h) self.width, self.height = w, h end
function M:GetWidth() return self.width end
-- Text breaks at the width of its label, so bigger letters really need more lines.
function M:GetStringHeight()
    if not self.text or self.text == "" then return 0 end
    local lines, size = 0, self.size*font
    for part in (self.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "").."\n"):gmatch("(.-)\n") do
        lines = lines+math.max(1, math.ceil(#part*size*.55/math.max(1, self.width)))
    end
    return lines*size*1.2
end
function M:GetHeight() return self.kind == "Text" and self.height == 0 and self:GetStringHeight() or self.height end
function M:RegisterForDrag(v) self.drag = v or "none" end
function M:ClearAllPoints() write(self) self.points = {} end
function M:SetPoint(p, r, q, x, y)
    write(self)
    if type(r) == "number" then r, q, x, y = nil, nil, r, q end
    if self.secure or self.moves then assert((r or self.parent) == root or (r or self.parent).secure or r == self.parent, "protected frame on an own frame") end
    self.points[#self.points+1] = {p, r or self.parent, q or p, x or 0, y or 0}
end
function M:GetNumPoints() return #self.points end
function M:GetPoint(i) return unpack(self.points[i or 1]) end
-- Position in the own units of the frame, as in the game.
local function spot(p, l, b, w, h)
    return p:find("LEFT") and l or p:find("RIGHT") and l+w or l+w/2, p:find("BOTTOM") and b or p:find("TOP") and b+h or b+h/2
end
local function rect(f)
    if f == root then return 0, 0, f.width, f.height end
    local a = f.points[1]
    local s, rl, rb, rw, rh = f:GetEffectiveScale(), rect(a[2])
    local rs = a[2]:GetEffectiveScale()
    local x, y = spot(a[3], rl*rs, rb*rs, rw*rs, rh*rs)
    local w, h = f:GetWidth(), f:GetHeight()
    local ox, oy = spot(a[1], 0, 0, w, h)
    return x/s+a[4]-ox, y/s+a[5]-oy, w, h
end
function M:GetLeft() return (rect(self)) end
function M:GetBottom() return (select(2, rect(self))) end
function M:GetRight() local l, _, w = rect(self) return l+w end
function M:GetTop() local _, b, _, h = rect(self) return b+h end
local function screen(f)
    local s, l, b, w, h = f:GetEffectiveScale(), rect(f)
    return l*s, b*s, (l+w)*s, (b+h)*s
end
local function within(inner, outer, what)
    local a, b, c, d = screen(inner)
    local l, t, r, u = screen(outer)
    assert(a >= l-.6 and b >= t-.6 and c <= r+.6 and d <= u+.6, what)
end
local function apart(f, g, what)
    local a, b, c, d = screen(f)
    local l, t, r, u = screen(g)
    assert(c <= l+.6 or r <= a+.6 or d <= t+.6 or u <= b+.6, what)
end

local modules, UI = {}, nil
local function world(scale)
    frames, combat = {}, false
    local color = setmetatable({}, {__index=function() return {1, 1, 1, 1} end})
    env = setmetatable({unpack=unpack, InCombatLockdown=function() return combat end, GetLocale=function() return "deDE" end,
        hooksecurefunc=function(o, k, fn) local old = o[k] o[k] = function(...) old(...) fn(...) end end}, {__index=_G})
    env._G = env
    root = frame("Frame", "UIParent")
    root.scale, root.width, root.height = scale, W/scale, H/scale
    env.CreateFrame = function(kind, name, parent) return frame(kind, name, parent) end
    UI = {Public=function(v) return v ~= "SECRET" end, Style={Color=color, Hex=function() return "|cffffffff" end,
        Text=function(parent, size) local t = parent:CreateFontString() t.size = type(size) == "number" and size or 13 return t end}}
    modules = {Inline=function(_, en) return en end, GuideBar={Buttons=function() end}}
    function modules.Register(_, _, fn) fn("NoRushFlow", UI) end
    for _, file in ipairs({"GuideGoals", "GuideCard", "GuideArrow"}) do
        local path = "Shared/Modules/"..file..".lua"
        local chunk = setfenv and setfenv(assert(loadfile(path)), env) or assert(loadfile(path, "t", env))
        chunk("NoRushFlow", modules)
    end
end

-- Step -------------------------------------------------------------------------------------------------------------
local function step(list)
    local z = {CurrentStep={}, db={profile={}}}
    local row = frame("Frame", nil, root)
    row.step, row.lines = z.CurrentStep, {}
    for i, goal in ipairs(list) do
        local line = frame("Frame", nil, row)
        line.goal, line.label = goal, {GetText=function() return goal.text or "Line "..i end}
        line.clicker = frame("Button", nil, line)
        function line.clicker:OnClick(mouse) assert(mouse == "LeftButton") goal.clicked = (goal.clicked or 0)+1 end
        row.lines[i] = line
    end
    return z, {stepframes={row}}, row
end
world(1)
-- All kinds of lines in the installed Zygor 9.6 and its Forever edition, names only.
local kinds = [[abandon accept achieve arrive avail bank buff buy cast click clicknpc collect complete condition confirm
countexpr craft create debugevent debugvar ding discoverflightpath earn equipped extraaction extracollect firstcraft fpath
from get goal gossip goto grind guideflag havebuff hearth home image info invehicle item kill learn learnmount learnpet
learnspell level loadguide mapmarker noquest nobuff outvehicle petaction petbattle phase popuptext q quest rankspell reload
rep scenarioend scenariogoal scenariostage scenariostart sell skill skillmax talk text trainer trash travel turnin turnincollect
unequip use useany vendor walk wq somethingnew]]
local clicks = 0
for kind in kinds:gmatch("%S+") do
    for _, extra in ipairs({"none", "useitem", "script", "macrosrc", "castspell", "extraaction", "petaction", "button", "buttonicon"}) do
        local goal = {action=kind, status="incomplete", text="Buy Pick (0/1)", [extra]=true}
        local z, f = step({goal, {action="goto", text="Go there", status="incomplete"}})
        local v = modules.GuideGoals.Compose(assert(modules.GuideGoals.Read(z, f, 300), kind))
        if #v.clicks == 1 then
            if extra == "none" then clicks = clicks+1 end
            assert(v.clicks[1].text == "Buy Pick (0/1)" and v.title == "Go there")
            assert(modules.GuideGoals.Run(z, v.clicks[1]) and goal.clicked == 1)
            combat = true assert(not modules.GuideGoals.Run(z, v.clicks[1]) and goal.clicked == 1) combat = false
        else assert(v.title == "Buy Pick (0/1)" and v.detail == "Go there", kind.." is missing") end
    end
end
assert(clicks == 13, "kinds with a click of their own: "..clicks)
-- Step 64 of the Undead starter guide: two things to buy, first open, then one bought, then both.
do
    local pick, pack = {action="buy", status="incomplete", text="Mining Pick (0/1)"}, {action="buy", status="incomplete", text="Mining Pack (0/1)"}
    local z, f, row = step({{action="talk", text="Talk to the vendor", status="passive"}, pick, pack})
    local G = modules.GuideGoals
    local v = G.Compose(assert(G.Read(z, f, 300)))
    assert(v.title == "Talk to the vendor" and v.detail == "Mining Pick (0/1)\nMining Pack (0/1)")
    pick.status = "complete" v = G.Compose(G.Read(z, f, 300)) assert(v.detail == "Mining Pack (0/1)")
    row.lines[1].goal.status, pack.status = "complete", "complete"
    v = G.Compose(G.Read(z, f, 300)) assert(v.title == "Talk to the vendor" and v.detail:find("Erledigt", 1, true))
    pick.text = "SECRET" assert(select(2, G.Read(z, f, 300)) == "private")
    pick.text = "|TInterface\\x:12|t" local list, why = G.Read(z, f, 300) assert(#list == 2 and why == "pending", "one missing name does not hide the rest")
    -- Pictures in the text keep their crop and fit the card.
    pick.action, pick.status, pick.mode, pick.image = "image", "incomplete", "inline", "Pic"
    pick.show_w, pick.show_h, pick.full_w, pick.full_h = 600, 300, 1024, 512
    assert(G.Read(z, f, 300)[2].text == "|TPic:150:300:0:0:1024:512:0:600:0:300|t")
end

-- Geometry -----------------------------------------------------------------------------------------------------------
local function card(point, x, y, width)
    local f = frame("Frame", nil, root)
    f.shade = modules.GuideCard.Surface(f)
    modules.GuideCard.Head(f)
    f.title, f.detail = UI.Style.Text(f, 19), UI.Style.Text(f, 15)
    f:SetPoint(point, root, point, x, y)
    f.span = width
    return f
end
local function pointer(z, arrowscale)
    local ctrl = frame("Frame", nil, root)
    ctrl.moves, ctrl.width, ctrl.height = true, 1, 1
    ctrl:SetPoint("CENTER", root, "CENTER", 0, 200)
    local f = frame("Button", nil, ctrl)
    f.width, f.height, f.scale = 50, 50, arrowscale
    f:SetPoint("CENTER", ctrl, "CENTER", 0, 0)
    f.secure = true ctrl.secure = true
    f.arrow, f.special = frame("Frame", nil, f), frame("Texture", nil, f)
    f.arrow.arr = frame("Texture", nil, f.arrow)
    f.special.shown = false
    f.title, f.desc = f:CreateFontString(), f:CreateFontString()
    f.title.text, f.desc.text = "|cffffffffVendor in the village|r\n", "|cffff8844622 m|r  |cffffbb001:21|r"
    f.ShowTraveling, f.ShowSpecial = function() end, function() end
    z.Pointer = {ArrowFrame=f, ArrowFrameCtrl=ctrl}
    return f, ctrl
end
local long = ("A longer objective with many words 3/7. "):rep(6)
for _, scale in ipairs({.64, .8, 1, 1.15}) do for _, size in ipairs({.8, 1, 1.5}) do for _, arrowscale in ipairs({.8, 1.6}) do
for _, place in ipairs({"right", "below", "left"}) do
    world(scale) font = size
    local z = {db={profile={}}}
    local f = place == "right" and card("TOPLEFT", 36, -68, 330) or card("TOPRIGHT", -8, -260, 300)
    local bar = frame("Frame", "Minimap", root)
    bar.width, bar.height = 200, 200
    bar:SetPoint("TOPRIGHT", root, "TOPRIGHT", -8, -8)
    if place == "left" then
        local side = frame("Frame", "MultiBarRight", root)
        side.width, side.height = 40, H/scale
        side:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, 0)
        f:ClearAllPoints() f:SetPoint("TOPRIGHT", root, "TOPRIGHT", -48, -260)
        local below = frame("Frame", "MultiBarLeft", root)
        below.width, below.height = 300, H/scale-300
        below:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -48, 0)
    end
    local arrow, ctrl = pointer(z, arrowscale)
    local entries = {{text="Click here to confirm"}, {text="Another choice"}}
    for _, v in ipairs({{title="Short", detail=""}, {title=long, detail=long.."\n"..long, clicks=entries}, {title="", detail="", clicks=entries},
        {title="Short", detail=long, row=44}, {title="Short", collapsed=true, row=44, clicks=entries}}) do
        if place == "left" and v.detail ~= "" then v.title, v.detail, v.clicks = "Short", "", nil end
        v.width = f.span
        modules.GuideCard.Fill(f, v)
        modules.GuideArrow.Skin(z, true)
        modules.GuideArrow.Place(z, f) modules.GuideArrow.Place(z, f)
        local side = modules.GuideArrow.Side()
        -- No room left under a very long text: the arrow goes to the left side instead of leaving the screen.
        local full = place == "below" and side == "left" and select(2, screen(f)) < 90*scale
        assert(side == place or full, "arrow "..tostring(side).." instead of "..place.." at scale "..scale)
        local panel = env.NoRushFlowGuideArrowText
        for _, part in ipairs({f.prev, f.number, f.next, f.quests, f.details, f.fold}) do part.height = 26 within(part, f, "head line") end
        for _, pair in ipairs({{f.next, f.quests}, {f.quests, f.details}, {f.details, f.fold}, {f.prev, f.number}, {f.number, f.next}}) do apart(pair[1], pair[2], "head overlaps") end
        local last = f.quests
        for _, part in ipairs({f.title, f.detail, unpack(f.choices or {})}) do
            if part.shown and part.text ~= "" then
                within(part, f, "text leaves the card")
                assert(select(4, screen(part)) <= select(2, screen(last))+.6, "lines overlap")
                last = part
            end
        end
        if v.row then assert(f.high-(v.collapsed and 0 or 1) >= 30+44 and (v.collapsed or f.title:GetTop()*scale <= (f:GetTop()-74)*scale+.6)) end
        within(arrow, panel, "arrow outside its part") within(panel, f.shade, "one surface") within(f, f.shade, "one surface")
        within(panel, root, "leaves the screen")
        for _, text in ipairs({panel.title, panel.info}) do within(text, panel, "arrow text") apart(text, arrow, "text on the arrow") end
        apart(panel, f, "arrow covers the card") apart(panel, env.Minimap, "arrow covers the minimap")
        local l, b, r, t = screen(arrow) assert(math.abs((r-l)-36*scale) < .6 and math.abs((t-b)-36*scale) < .6, "arrow size")
        assert(panel.info.text == "622 m  1:21" and arrow.title.alpha == 0 and arrow.drag == "none")
        assert(f.shade.strata == "LOW")
    end
    -- Nothing to write while nothing changes; the card moves and the arrow follows, but never in combat.
    local calm, w1, w2 = ctrl.writes, f.writes, env.NoRushFlowGuideArrowText.writes
    local v = {title="Short", detail="", width=f.span}
    modules.GuideCard.Fill(f, v) modules.GuideArrow.Place(z, f) modules.GuideArrow.Place(z, f)
    calm, w1 = ctrl.writes, f.writes
    modules.GuideCard.Fill(f, v) modules.GuideArrow.Place(z, f)
    assert(ctrl.writes == calm and f.writes == w1, "writes without a change")
    if place == "right" then
        local x = arrow:GetLeft()
        f:ClearAllPoints() f:SetPoint("TOPLEFT", root, "TOPLEFT", 300, -200)
        combat = true modules.GuideArrow.Place(z, f)
        arrow.desc.text = "|cffff884415 m|r" env.NoRushFlowGuideArrowText.scripts.OnUpdate(nil, .2)
        assert(arrow:GetLeft() == x and env.NoRushFlowGuideArrowText.info.text == "15 m")
        assert(not modules.GuideArrow.Release()) combat = false
        modules.GuideArrow.Place(z, f) within(arrow, env.NoRushFlowGuideArrowText, "does not follow")
    end
    -- Back at the player's own place, which Zygor never had to store anew.
    assert(modules.GuideArrow.Release())
    local p = ctrl.points assert(#p == 1 and p[1][1] == "CENTER" and p[1][3] == "CENTER" and p[1][5] == 200 and ctrl.scale == 1)
    assert(arrow.title.alpha == 1 and arrow.desc.alpha == 1 and arrow.drag == "LeftButton" and f.shade.width == f.wide)
end end end end
font = 1
print("Guide card: all kinds of lines, clicks, step 64, geometry at 4 UI scales, 3 font sizes and 2 arrow sizes OK")
