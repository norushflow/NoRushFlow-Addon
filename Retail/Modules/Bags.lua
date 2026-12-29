local _, NRF = ...
-- The Retail bag window is the shared one with its default look (see Shared/Modules/Bags.lua).
NRF.Register("Retail", "UI", function(...)
local _, UI, config = ...
if UI.LookStyle then return end -- Forever/Modules/Bags.lua draws it in the Forever look (zentrale #52)
NRF.CreateBagWindow(UI, config)
end)
