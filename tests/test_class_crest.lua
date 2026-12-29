-- Zentrale #80, 28.12.2026: the crest replaces the old mark. Files, proportions and the order inside the minimap button.
local function texture(layer,sub)
    local t={layer=layer,sub=sub or 0}
    function t:SetTexture(v) self.file=v end function t:SetColorTexture(...) self.color={...} end
    function t:SetSize(w,h) self.w,self.h=w,h end function t:SetPoint() end function t:SetAllPoints() end
    function t:AddMaskTexture(m) self.mask=m end
    return t
end
local function frame() local f={made={}} function f:CreateTexture(_,layer,_,sub) local t=texture(layer,sub) f.made[#f.made+1]=t return t end
    function f:CreateMaskTexture() return texture() end return f end
local NRF={}
pcall(assert(loadfile("Bootstrap.lua")),"NoRushFlow",NRF) -- the two functions come before the client check
local button,icon=frame(),texture("ARTWORK")
NRF.SetMinimapLogo(button,icon)
local mark=button.made[1]
assert(button.icon==icon and icon.color and icon.mask and mark.file:find("NoRushFlowMark.tga",1,true) and mark.w==mark.h)
local lift=tonumber(io.open("Shared/Modules/MinimapBar.lua"):read("*a"):match('icon:SetDrawLayer%("ARTWORK", (%d)%)'))
assert(lift and mark.layer=="ARTWORK" and mark.sub>lift,"the strip lifts its icon over the crest")
local logo=NRF.SetMenuLogo(frame(),30) assert(logo.w==30 and logo.h==30)
for _,name in ipairs({"NoRushFlow","NoRushFlowMark"}) do
    local data=io.open("Shared/Media/"..name..".tga","rb"):read("*a")
    local w,h=data:byte(13)+256*data:byte(14),data:byte(15)+256*data:byte(16)
    assert(w==64 and h==64 and data:byte(17)==32 and #data==18+64*64*4,name)
    assert(data:byte(18+4)==0,name..": the corner is clear")
end
print("crest ok")
