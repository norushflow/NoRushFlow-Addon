local _, Project = ...
-- What Zygor shows for the current step, for the compact card of both clients (zentrale #28). A line in Zygor's
-- window is text plus, at most, a plain click. Secure actions sit only on its action bar, and that stands in the
-- card. So every kind of line can be shown; no list of allowed kinds decides between the card and the window.
Project.Register("Both", "UI", function(_, UI)
local Goals = {}
Project.GuideGoals = Goals

-- These kinds wait for a click on the line itself or do nothing without one.
local clicks = {confirm=true, guideflag=true, phase=true, noquest=true, reload=true, abandon=true, grind=true,
    craft=true, firstcraft=true, popuptext=true, debugvar=true, debugevent=true}

local function number(value) return UI.Public(value) and type(value) == "number" and value > 0 and value or nil end
local function usable(f)
    if not UI.Public(f) or not f or not f.IsForbidden then return false end
    local forbidden = f:IsForbidden()
    return UI.Public(forbidden) and not forbidden
end

function Goals.Click(z, goal)
    if goal.status == "complete" then return false end
    if clicks[goal.action] then return true end
    -- Jumps to another step or guide. A goal with its own progress jumps by itself.
    if goal.next or goal.loadguide then return goal.status ~= "incomplete" end
    if goal.action == "image" then return goal.mode == "text" or goal.mode == "inlinepopup" end
    -- Crafting has a button on the bar as long as the bar is there.
    return goal.action == "create" and not Project.GuideBar.Buttons(z)
end

-- Text only: no pictures, no clickable links, no colours. "pending" while Zygor still waits for a name.
function Goals.Clean(text)
    if not UI.Public(text) then return nil, "private" end
    if type(text) ~= "string" then return nil, "pending" end
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|H.-|h", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""):gsub("|n", " "):gsub("|", "")
    text = text:gsub("%s+", " "):match("^%s*(.-)%s*$")
    if text == "" or text == "?" then return nil, "pending" end
    return text
end

-- A picture inside the text, scaled to the card. Same file and crop as in Zygor's window.
local function picture(goal, width)
    local w, h, fullW, fullH = number(goal.show_w), number(goal.show_h), number(goal.full_w), number(goal.full_h)
    if goal.action ~= "image" or goal.mode == "text" or type(goal.image) ~= "string"
        or not w or not h or not fullW or not fullH then return end
    local scale = math.min(1, width/w, 240/h)
    return ("|T%s:%d:%d:0:0:%d:%d:0:%d:0:%d|t"):format(goal.image, h*scale, w*scale, fullW, fullH, w, h)
end

-- All lines of the current step in Zygor's order: {text, goal, line, tip, done, click}. Steps that run in parallel
-- and later steps are left out. The second value is "pending" while a line or the whole step is still missing.
function Goals.Read(z, frame, width)
    local step, list, state = z.CurrentStep, {}, nil
    if type(frame.stepframes) ~= "table" then return nil, "pending" end
    for _, row in ipairs(frame.stepframes) do
        if usable(row) and row:IsShown() and row.step == step then
            for _, line in ipairs(row.lines or {}) do
                if usable(line) and line:IsShown() and not line.isheader and line.special ~= "stickyline" then
                    local goal = line.goal
                    if not (goal and goal.status == "hidden") then
                        local text, why = Goals.Clean(line.label and line.label:GetText())
                        if why == "private" then return nil, why end
                        text = goal and picture(goal, width) or text
                        if text then
                            list[#list+1] = {text=text, goal=goal, line=line, tip=not goal,
                                done=goal and goal.status == "complete" or false,
                                click=goal and Goals.Click(z, goal) or false}
                        else
                            state = why
                        end
                    end
                end
            end
        end
    end
    if #list == 0 then return nil, "pending" end
    return list, state
end

-- The text of the card: "main" or the first open line on top, every other open line below, then the first tip.
-- Lines with a click of their own become buttons. Finished lines only show when nothing else is left.
function Goals.Compose(list, main)
    local open, done, clicks, lines, tip = {}, {}, {}, {}, nil
    for _, entry in ipairs(list) do
        if entry.tip then tip = tip or entry.text
        elseif entry.done then done[#done+1] = entry
        elseif entry.click then clicks[#clicks+1] = entry
        else open[#open+1] = entry end
    end
    local finished = #open == 0 and #clicks == 0 and #done > 0
    if finished then open = done end
    local head = open[1]
    for _, entry in ipairs(open) do if entry == main then head = main end end
    for _, entry in ipairs(open) do
        if entry ~= head and entry.text ~= head.text then lines[#lines+1] = entry.text end
    end
    if finished then lines[#lines+1] = GetLocale() == "deDE" and "Erledigt" or Project.Inline("Erledigt", "Completed") end
    if tip then lines[#lines+1] = tip end
    local title = head and head.text or #clicks == 0 and table.remove(lines, 1) or ""
    return {title=title, detail=table.concat(lines, "\n"), clicks=clicks}
end

-- Do what a click on this line in Zygor's window does. Only for a click of the player, never in combat.
function Goals.Run(z, entry)
    local line, goal = entry.line, entry.goal
    if InCombatLockdown() or not usable(line) or line.goal ~= goal or not usable(line.clicker)
        or type(line.clicker.OnClick) ~= "function" then return false end
    line.clicker:OnClick("LeftButton")
    return true
end
end)
