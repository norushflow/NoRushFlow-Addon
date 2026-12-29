local _, Project = ...
-- Personal master volume of the NoRushFlow preset (zentrale #32), in whole percent in account.ui.presetVolume.
-- Without a value the preset keeps its own number. Nothing here writes a WoW option, only the preset does.
local function tr(de, en) return GetLocale() == "deDE" and de or Project.Inline(de, en) end
local shipped = 65

local function own(ui)
    local value = type(ui) == "table" and ui.presetVolume
    if type(value) == "number" and value >= 0 and value <= 100 and value % 1 == 0 then return value end
end

function Project.PresetValue(ui, name, wanted)
    local value = name == "Sound_MasterVolume" and own(ui)
    return value and ("%.2f"):format(value / 100) or wanted
end

-- Two lines in the UI options: the value, below it the steps. Returns the height.
function Project.BuildPresetVolume(section, style, ui, y)
    local label = style.Text(section, "body")
    label:SetPoint("TOPLEFT", 0, -y - 6)
    label:SetWidth(346)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    local function show()
        label:SetText(tr("Gesamtlautstärke im NoRushFlow-Preset: %d %%", "Master volume in the NoRushFlow preset: %d %%")
            :format(own(ui) or shipped))
    end
    show()
    local top = 6 + math.max(16, math.ceil(label.GetStringHeight and label:GetStringHeight() or 0)) + 4
    local function button(text, x, width, click)
        local b = style.Button(CreateFrame("Button", nil, section, "UIPanelButtonTemplate"))
        b:SetSize(width, 24)
        b:SetPoint("TOPLEFT", x, -y - top)
        b:SetText(text)
        b:SetScript("OnClick", function() click() show() end)
        return b
    end
    local function step(by) ui.presetVolume = math.max(0, math.min(100, (own(ui) or shipped) + by)) end
    local hint = style.Text(section, "small", style.Color.muted)
    hint:SetPoint("TOPLEFT", 176, -y - top)
    hint:SetWidth(170)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(tr("Wirkt, wenn du das Preset übernimmst.", "Takes effect when you apply the preset."))
    section.presetVolume = {
        label = label,
        minus = button("-", 0, 30, function() step(-5) end),
        plus = button("+", 34, 30, function() step(5) end),
        reset = button(tr("Standard", "Default"), 68, 100, function() ui.presetVolume = nil end),
    }
    return top + math.max(28, math.ceil(hint.GetStringHeight and hint:GetStringHeight() or 0) + 4)
end
