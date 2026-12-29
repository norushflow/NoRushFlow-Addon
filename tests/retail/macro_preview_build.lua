-- zentrale #77: the macro preview of Retail measures the gamepad storage on the running client. A new build number alone never
-- turns it off, and a storage of another shape is never taken for a known one.
if ONLY and not ONLY({"Retail"})[1] then return end
local source="Retail/Modules/ActionBars/MacroPreview.lua"
local function load(build,first,last)
    local env=setmetatable({},{__index=_G})
    env.GetBuildInfo=function() return "12.1.9",build,"",120109 end
    env.GetLocale=function() return "enUS" end
    env.InCombatLockdown=function() return false end
    env.CreateFrame=function() return setmetatable({},{__index=function() return function() end end}) end
    env.Constants={MacroConsts={MAX_ACCOUNT_MACROS=120,MAX_CHARACTER_MACROS=30},GamepadActionBarConstants={
        NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=96,NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=3,
        NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=4,NUM_SLOTS_PER_GAMEPAD_ACTION_BAR=8,NUM_GAMEPAD_STANCE_ACTION_BARS=5}}
    env.C_GamepadUI={GetFirstGamepadActionStorageSlotIndex=function() return first end,
        IsValidGamepadActionStorageSlotIndex=function(i) return i>=first and i<=last end}
    env.MacroFrame={IsForbidden=function() return false end,IsProtected=function() return false end,macroBase=120,macroMax=30,
        MacroSelector={buttonTemplate="MacroButtonTemplate"},GetMacroDataIndex=function(_,i) return 120+i end}
    local B={Public=function() return true end,Table=function(v) return type(v)=="table" end,Number=function(v) return type(v)=="number" end,
        Text=function(v) return type(v)=="string" end,MacroBase=function() return 120 end,offsets={0,60,48,24,36,144,156,168}}
    B.Call=function(fn,...) if type(fn)~="function" then return end local r={pcall(fn,...)} if r[1] then return unpack(r,2) end end
    local M={Text={},CharacterTab=function() return true end}
    -- The local functions of the module are read from its own text, nothing is exported for the test.
    local file=assert(io.open(source)) local text=file:read("*a") file:close()
    local head=assert(text:match("^(.-)\nlocal function pages%("))
    local chunk=assert(loadstring(head.."\nNRF.test={range=gamepadRange,probe=probe,at=revision} end)"))
    setfenv(chunk,env)
    local NRF={Bars=B,MacroTools=M}
    chunk(nil,{Inline=function(_,e) return e end,Register=function(_,_,run) run(nil,NRF) end})
    return NRF.test
end
for _,build in ipairs({"71535","71586","99999"}) do
    local t=load(build,181,304)
    local first,last=t.range(180)
    assert(first==181 and last==304,build.." range")
    -- A longer storage is not the known range: then the slots are checked one by one from 181 on.
    t=load(build,181,360)
    assert(t.range(180)==nil,build.." longer storage")
    local info,_,start=t.probe({slotCheck="END/true #181"},t.at)
    assert(start==181 and info:find(build,1,true),build.." start of the gamepad slots")
    t=load(build,182,305)
    assert(select(3,t.probe({slotCheck="END/true #181"},t.at))==nil,build.." another start")
end
print("macro preview: measured on every build OK")
