local _, Project = ...
Project.Register("Forever", "NRF", function(...)
local _, NRF = ...
local Style = NRF.Style

Project.CreateTransmog(NRF, {
    foreign = NRF.Foreign,
    hideTooltip = function() NRF.HideTooltip() end,
    hideAllTooltips = function() NRF.HideTooltip() end,
    panelHide = NRF.HideTooltip,
    style = rawget(Style, "menu"), -- the windows of the Forever look (zentrale #42), nil with "bisher"
    styleBadge = Style.Button,
    badgeName = "ForeverbuddyTransmogBadge",
    frameName = "ForeverbuddyTransmogFrame",
    slashKey = "NRFTRANSMOG",
})
end)
