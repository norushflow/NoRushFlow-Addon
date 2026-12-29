-- Zygor's action bar as far as the guide card touches it: one row of secure buttons with an overlay each.
-- Every change in combat, every anchor to an own frame and every new parent fails.
local unpack = unpack or table.unpack
return function(env, combat, snapped)
    local root = env.UIParent
    local M = {}
    local function frame(kind, parent, level)
        return setmetatable({kind=kind, parent=parent, shown=true, mouse=true, alpha=1, level=level, strata="MEDIUM",
            points={}, writes=0, native=true, lines={}}, {__index=M})
    end
    local function write(f) assert(not combat(), "protected change in combat"); f.writes = f.writes+1 end
    function M:IsForbidden() return false end
    function M:IsProtected() return self.kind ~= "overlay" end
    function M:IsShown() return self.shown end
    function M:IsVisible() return self.shown and (not self.parent or self.parent == root or self.parent:IsVisible()) end
    function M:Show() write(self) self.shown = true end
    function M:Hide() write(self) self.shown = false end
    function M:SetShown(v) if v then self:Show() else self:Hide() end end
    function M:GetWidth() return self.kind == "bar" and self.width or 30 end
    function M:GetEffectiveScale() return .8 end
    function M:GetNumPoints() return #self.points end
    function M:GetPoint(i) if self.points[i or 1] then return unpack(self.points[i or 1], 1, 5) end end
    function M:ClearAllPoints() write(self) self.points = {} end
    function M:SetPoint(...)
        write(self)
        local p = {...}
        assert(p[2] == root or p[2] and p[2].native, "anchored to an own frame")
        self.points[1] = p
    end
    function M:SetParent() error("new parent") end
    function M:GetFrameStrata() return self.strata end
    function M:SetFrameStrata(v) write(self) self.strata = v end
    function M:GetFrameLevel() return self.level end
    function M:SetFrameLevel(v)
        write(self)
        for _, child in ipairs(self.children or {}) do child.level = child.level+v-self.level end
        self.level = v
    end
    function M:GetAlpha() return self.alpha end
    function M:SetAlpha(v) write(self) self.alpha = v end
    function M:IsMouseEnabled() return self.mouse end
    function M:EnableMouse(v) write(self) self.mouse = v end
    function M:GetChildren() return unpack(self.children or {}) end
    function M:GetBackdropColor() return unpack(self.fill) end
    function M:SetBackdropColor(...) write(self) self.fill = {...} end
    function M:GetBackdropBorderColor() return unpack(self.edge) end
    function M:SetBackdropBorderColor(...) write(self) self.edge = {...} end
    function M:GetAttribute(k) return self.data and self.data[k] end
    function M:CreateTexture()
        assert(self.kind == "overlay", "texture on a secure frame")
        local t = {shown=true, SetPoint=function() end, SetHeight=function() end, SetWidth=function() end,
            SetColorTexture=function() end}
        function t:Show() self.shown = true end
        function t:Hide() self.shown = false end
        self.lines[#self.lines+1] = t
        return t
    end
    local f = frame("bar", root, 10)
    f.strata, f.snapped, f.width, f.fill, f.edge = "LOW", snapped, 40, {.1,.1,.1,1}, {.5,.5,.5,1}
    f.points = {{"BOTTOMLEFT", root, "BOTTOMLEFT", 458, 597}}
    f.close = frame("close", f, 11)
    f.children = {f.close}
    local bar = {Frame=f, Buttons={}, Active=false, stored=458, pool={}}
    function bar:ReanchorButtons()
        local last
        for _, b in ipairs(self.Buttons) do
            b.points = {}
            if last then b:SetPoint("TOPLEFT", last, "TOPRIGHT", 5, 0) else b:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -5) end
            last = b
        end
        self.Active = last ~= nil
        f.width = #self.Buttons*35+30
        f:SetShown(self.Active)
    end
    function bar:SavePosition()
        if combat() then return end
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 500, 600)
        self.stored = f.points[1][4]
    end
    function bar:Set(...)
        assert(not combat())
        for _, b in ipairs(self.pool) do b.shown, b.overlay.shown, b.overlay.button, b.points = false, false, nil, {} end
        self.Buttons = {}
        for i, data in ipairs({...}) do
            local b = self.pool[i]
            if not b then
                b = frame("key", f, f.level+1)
                b.overlay = frame("overlay", f, f.level+1)
                self.pool[i] = b
                f.children[#f.children+1] = b
                f.children[#f.children+1] = b.overlay
            end
            b.shown, b.overlay.shown, b.overlay.button, b.data = true, true, b, data
            self.Buttons[i] = b
        end
        self:ReanchorButtons()
    end
    -- Is every button inside the row of the card, and nowhere else? Returns lines and columns.
    function bar:Inside(card, top, height, width)
        local p, s = f.points[1], .8/card:GetEffectiveScale()
        assert(p[1] == "TOPLEFT" and p[2] == root and p[3] == "BOTTOMLEFT", "bar not in the card")
        local left, up, rows, columns = p[4]*s-card:GetLeft(), card:GetTop()-p[5]*s, {}, 0
        assert(math.abs(up-top) < .01 and left > 0, "row at the wrong place")
        for _, b in ipairs(self.Buttons) do
            local q = b.points[1]
            assert(q[1] == "TOPLEFT" and q[2] == f and q[3] == "TOPLEFT")
            assert(q[4] >= 5 and left+(q[4]+30)*s <= width+.01, "button beside the card")
            assert(q[5] <= -5 and (30-q[5])*s <= height+.01, "button below its row")
            assert(b.strata == card:GetFrameStrata() and b.level > card:GetFrameLevel()+2 and b.overlay.level > b.level)
            assert(b.mouse and #b.overlay.lines == 4 and b.overlay.lines[1].shown)
            rows[q[5]] = (rows[q[5]] or 0)+1
            columns = math.max(columns, rows[q[5]])
        end
        local n = 0 for _ in pairs(rows) do n = n+1 end
        assert(f.fill[4] == 0 and f.edge[4] == 0 and f.close.alpha == 0 and not f.mouse and not f.close.mouse)
        return n, columns
    end
    -- Everything exactly as Zygor had it?
    function bar:Native(x)
        assert(f.points[1][1] == "BOTTOMLEFT" and f.points[1][4] == x, "not at Zygor's place")
        assert(f.fill[4] == 1 and f.edge[4] == 1 and f.close.alpha == 1 and f.mouse and f.close.mouse)
        assert(f.strata == "LOW" and f.level == 10, "layer not restored")
        for i, b in ipairs(self.Buttons) do
            assert(b.level == 11 and b.overlay.level == 11 and not b.overlay.lines[1].shown, "button not restored")
            assert(b.points[1][2] == (i == 1 and f or self.Buttons[i-1]), "order not restored")
        end
    end
    return bar, f
end
