-- Zentrale #32: the personal master volume of the preset, its limits and damaged stored values.
local project={Inline=function(_,en) return en end}
GetLocale=function() return "enUS" end
local function widget()
    local w={scripts={}}
    function w:SetText(v) self.text=v end
    function w:SetScript(n,f) self.scripts[n]=f end
    return setmetatable(w,{__index=function(_,k) if k:match("^Set") then return function() end end end})
end
CreateFrame=widget
local style={Color={},Text=widget,Button=function(b) return b end}
assert(loadfile("Shared/Modules/AudioPreset.lua"))("NoRushFlow",project)
local value=project.PresetValue
assert(value({},"Sound_MasterVolume","0.65")=="0.65" and value(nil,"Sound_MasterVolume","0.65")=="0.65")
assert(value({presetVolume=40},"Sound_MasterVolume","0.65")=="0.40" and value({presetVolume=40},"Sound_SFXVolume","0.5")=="0.5")
assert(value({presetVolume=0},"Sound_MasterVolume","0.65")=="0.00")
for _,bad in ipairs({"40",-5,105,0/0,1/0,40.5,{},true}) do
    assert(value({presetVolume=bad},"Sound_MasterVolume","0.65")=="0.65",tostring(bad))
end
local ui,section={},{}
assert(project.BuildPresetVolume(section,style,ui,100)>=54 and ui.presetVolume==nil)
local v=section.presetVolume
local function click(b,n) for _=1,n or 1 do b.scripts.OnClick(b) end end
assert(v.label.text=="Master volume in the NoRushFlow preset: 65 %")
click(v.minus,5) assert(ui.presetVolume==40 and v.label.text:find("40 %",1,true))
click(v.minus,20) assert(ui.presetVolume==0)
click(v.plus,30) assert(ui.presetVolume==100)
click(v.reset) assert(ui.presetVolume==nil and v.label.text:find("65 %",1,true))
print("test_audio_preset: ok")
