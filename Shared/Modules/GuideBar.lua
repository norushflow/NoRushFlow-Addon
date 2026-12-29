local _, Project = ...
-- Zygor's own action bar as a row inside the compact guide card, the same for both clients (zentrale #28).
-- The buttons stay Zygor's secure ones: no attribute, parent or visibility is changed. A protected frame that hangs
-- on our card would lock the card in combat, so the bar stands on fixed screen coordinates over the row that the card
-- keeps free. Place, order and colours change only outside combat. Zygor stores its position only right after placing
-- the bar itself, so our place never gets into its settings.
Project.Register("Both", "UI", function(_, UI)
local Bar = {}
Project.GuideBar = Bar
local GAP = 5
local rims = setmetatable({}, {__mode="k"})
local hooked = setmetatable({}, {__mode="k"})
local plan = {columns=1, step=35, height=0, width=0}
local dock

local function usable(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    return UI.Public(forbidden) and not forbidden
end
local function number(value) return UI.Public(value) and type(value) == "number" and value or nil end
local function near(a, b) return number(a) and math.abs(a-b) < .1 end

-- All shown buttons in Zygor's order, nil while the bar is off, empty or not built.
function Bar.Buttons(z)
    local profile, bar = z and z.db and z.db.profile, z and z.ActionBar
    if not profile or profile.enable_actionbar == false or profile.enable_viewer == false then return end
    if not bar or not bar.Active or not usable(bar.Frame) or type(bar.Buttons) ~= "table" then return end
    local list
    for _, button in ipairs(bar.Buttons) do
        if usable(button) and button:IsShown() then
            list = list or {}
            list[#list+1] = button
        end
    end
    return list, bar.Frame
end

-- Is there a button for this item or this emote script?
function Bar.Has(z, item, script)
    for _, button in ipairs(Bar.Buttons(z) or {}) do
        local id, text = button:GetAttribute("itemid"), button:GetAttribute("macrotext1")
        if item and UI.Public(id) and id == item then return true end
        if script and UI.Public(text) and text == "/run "..script then return true end
    end
    return false
end

-- The row the card has to keep free now. In combat that is the row of the buttons that are still there.
function Bar.Docked()
    if not dock or not dock.frame:IsVisible() then return 0, 0 end
    return dock.height, dock.width
end

-- Height and width of the row in the units of the card. As many buttons side by side as fit, then the next line.
function Bar.Row(z, width, scale)
    if InCombatLockdown() then return Bar.Docked() end
    local list, f = Bar.Buttons(z)
    plan.height, plan.width = 0, 0
    if not list or not dock and f:GetNumPoints() ~= 1 then return 0, 0 end
    local own, size = number(f:GetEffectiveScale()), number(list[1]:GetWidth())
    if not own or own <= 0 or not size or size <= 0 then return 0, 0 end
    local ratio = own/scale
    plan.step = size+GAP
    plan.columns = math.max(1, math.floor((width/ratio-GAP)/plan.step))
    plan.height = (math.ceil(#list/plan.columns)*plan.step+GAP)*ratio
    plan.width = (math.min(#list, plan.columns)*plan.step+GAP)*ratio
    return plan.height, plan.width
end

local function ours(f)
    local point, parent, relative, x, y = f:GetPoint(1)
    return point == "TOPLEFT" and parent == UIParent and relative == "BOTTOMLEFT" and near(x, dock.x) and near(y, dock.y)
end

local function rim(overlay)
    if not rims[overlay] then
        local color, lines = (Project.GuideStyle or UI.Style).Color.border, {}
        for i, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
            local line = overlay:CreateTexture(nil, "OVERLAY")
            if i < 3 then
                line:SetPoint(side.."LEFT")
                line:SetPoint(side.."RIGHT")
                line:SetHeight(1)
            else
                line:SetPoint("TOP"..side)
                line:SetPoint("BOTTOM"..side)
                line:SetWidth(1)
            end
            line:SetColorTexture(color[1], color[2], color[3], 1)
            lines[i] = line
        end
        rims[overlay] = lines
    end
    return rims[overlay]
end

-- Same strata as the card, so windows opened over the card cover the buttons too, but above the card's own click area.
local function raise(f, level)
    local strata, old = f:GetFrameStrata(), f:GetFrameLevel()
    if not dock.layers[f] then
        dock.layers[f] = {strata, f == dock.frame and old or old-dock.frame:GetFrameLevel()}
    end
    if strata ~= dock.strata then f:SetFrameStrata(dock.strata) end
    if old ~= level then f:SetFrameLevel(level) end
end

local function arrange(z)
    local list, f = Bar.Buttons(z)
    if not list or f ~= dock.frame then return end
    local mine, level = {}, dock.level
    for i, button in ipairs(list) do
        mine[button] = true
        raise(button, level+1)
        local x = GAP+((i-1)%plan.columns)*plan.step
        local y = -GAP-math.floor((i-1)/plan.columns)*plan.step
        local point, parent, relative, left, top = button:GetPoint(1)
        if point ~= "TOPLEFT" or parent ~= f or relative ~= "TOPLEFT" or not near(left, x) or not near(top, y) then
            local saved = dock.buttons[button]
            local own = saved and point == "TOPLEFT" and parent == f and near(left, saved.x) and near(top, saved.y)
            dock.buttons[button] = {point=own and saved.point or {point, parent, relative, left, top}, x=x, y=y}
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        end
    end
    -- Picture, count and cooldown lie on a separate, unprotected frame over each button.
    for _, child in ipairs({f:GetChildren()}) do
        if usable(child) and child.button and mine[child.button] then
            raise(child, level+2)
            for _, line in ipairs(rim(child)) do line:Show() end
            dock.rims[child] = true
        end
    end
    raise(f, level)
    -- A level set on the bar moves its children along.
    for frame in pairs(dock.layers) do
        if frame ~= f and usable(frame) then raise(frame, level+(mine[frame] and 1 or 2)) end
    end
end

-- The card is the frame now: the bar's own surface and its close button turn transparent.
local function plain(f)
    if f.GetBackdropColor and f.SetBackdropColor then
        local r, g, b, a = f:GetBackdropColor()
        if number(a) and a > 0 then dock.fill = {r, g, b, a} f:SetBackdropColor(r, g, b, 0) end
        r, g, b, a = f:GetBackdropBorderColor()
        if number(a) and a > 0 then dock.edge = {r, g, b, a} f:SetBackdropBorderColor(r, g, b, 0) end
    end
    -- No dragging the row out of the card. The buttons themselves keep their clicks.
    if f:IsMouseEnabled() then dock.mouse = true f:EnableMouse(false) end
    local close = f.close
    if usable(close) then
        if close:GetAlpha() > 0 then dock.close = close:GetAlpha() close:SetAlpha(0) end
        if close:IsMouseEnabled() then dock.closeMouse = true close:EnableMouse(false) end
    end
end

local function put(f)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", dock.x, dock.y)
end

function Bar.Release()
    if not dock then return true end
    if InCombatLockdown() then return false end
    local old, f = dock, dock.frame
    for line in pairs(old.rims) do for _, part in ipairs(rims[line]) do part:Hide() end end
    if usable(f) then
        for button, saved in pairs(old.buttons) do
            local point, parent, relative, x, y = button:GetPoint(1)
            -- Buttons that Zygor has taken back or placed again meanwhile are left alone.
            if point == "TOPLEFT" and parent == f and relative == "TOPLEFT" and near(x, saved.x) and near(y, saved.y)
                and saved.point[1] then
                button:ClearAllPoints()
                button:SetPoint(unpack(saved.point))
            end
        end
        if old.x and ours(f) then
            f:ClearAllPoints()
            f:SetPoint(unpack(old.point))
        end
        local own = old.layers[f]
        if own then
            f:SetFrameStrata(own[1])
            f:SetFrameLevel(own[2])
            for frame, layer in pairs(old.layers) do
                if frame ~= f and usable(frame) then
                    frame:SetFrameStrata(layer[1])
                    frame:SetFrameLevel(math.max(0, own[2]+layer[2]))
                end
            end
        end
        if old.fill then f:SetBackdropColor(unpack(old.fill)) end
        if old.edge then f:SetBackdropBorderColor(unpack(old.edge)) end
        if old.mouse then f:EnableMouse(true) end
        if old.close then f.close:SetAlpha(old.close) end
        if old.closeMouse then f.close:EnableMouse(true) end
    end
    dock = nil
    return true
end

local function watch(z, changed)
    local bar = z.ActionBar
    if hooked[bar] or type(bar.SavePosition) ~= "function" or type(bar.ReanchorButtons) ~= "function" then return end
    hooked[bar] = true
    local function mine() return dock and dock.frame == bar.Frame and not InCombatLockdown() end
    hooksecurefunc(bar, "ReanchorButtons", function()
        if mine() then pcall(arrange, z) end
        if changed then changed() end
    end)
    hooksecurefunc(bar, "SavePosition", function()
        if not mine() or ours(bar.Frame) then return end
        -- Zygor has just placed and stored its own position. Remember it for later and take the row again.
        dock.point = {bar.Frame:GetPoint(1)}
        put(bar.Frame)
    end)
end

-- Put the bar on the free row of the card: "left" and "top" count from the card's upper left corner. Call Row first.
function Bar.Place(z, card, left, top, changed)
    if InCombatLockdown() then return end
    if z.ActionBar and usable(z.ActionBar.Frame) then watch(z, changed) end
    if plan.height == 0 then return Bar.Release() end
    local f = z.ActionBar.Frame
    if dock and dock.frame ~= f then Bar.Release() end
    local x, y, scale, own = number(card:GetLeft()), number(card:GetTop()), number(card:GetEffectiveScale()), number(f:GetEffectiveScale())
    if not x or not y or not scale or not own then return end
    if not dock then dock = {frame=f, point={f:GetPoint(1)}, layers={}, buttons={}, rims={}} end
    local kept = dock.x and ours(f)
    if dock.x and not kept and f:GetNumPoints() == 1 then dock.point = {f:GetPoint(1)} end
    x, y = (x+left)*scale/own, (y-top)*scale/own
    dock.strata, dock.level = card:GetFrameStrata(), card:GetFrameLevel()+10
    dock.height, dock.width = plan.height, plan.width
    if not kept or not near(dock.x, x) or not near(dock.y, y) then
        dock.x, dock.y = x, y
        put(f)
    end
    plain(f)
    arrange(z)
end
end)
