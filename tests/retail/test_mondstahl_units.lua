-- Execute the actual Retail unit builder. No WoW process, saved settings or real names.
local unpack=unpack or table.unpack
local function nothing() end
local function fail() error("a protected value was used in Lua") end
local sealed = setmetatable({}, {__index=fail, __tostring=fail, __concat=fail, __lt=fail,
    __le=fail, __mul=fail, __div=fail, __add=fail, __sub=fail})
local function rgb(hex)
    return math.floor(hex/65536)/255, math.floor(hex/256)%256/255, hex%256/255
end
local function luminance(r, g, b)
    local function linear(c)
        assert(c >= 0 and c <= 1)
        if c <= .04045 then return c/12.92 end
        return ((c+.055)/1.055)^2.4
    end
    return .2126*linear(r)+.7152*linear(g)+.0722*linear(b)
end
local function contrast(light, dark)
    return (luminance(unpack(light))+.05)/(luminance(unpack(dark))+.05)
end
local function mix(surface, world)
    local result = {}
    for i=1,3 do result[i]=surface[i]*surface[4]+world[i]*(1-surface[4]) end
    return result
end
local methods = {}
local function frame(kind, name, parent, template)
    return setmetatable({kind=kind,nameID=name,parent=parent,template=template,
        children={},tex={},anchors={},scripts={},attributes={},levelID=(parent and parent.levelID or 0)+1},
        {__index=methods})
end
function methods:CreateTexture(_, layer, _, index)
    local tex = frame("Texture",nil,self)
    tex.layer,tex.sublevel=layer,index
    self.tex[#self.tex+1]=tex
    return tex
end
function methods:CreateFontString() return frame("Text",nil,self) end
function methods:SetScript(key, fn) self.scripts[key]=fn end
function methods:SetAttribute(key,v) self.attributes[key]=v end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:SetPoint(...) self.anchors[#self.anchors+1]={...} end
function methods:ClearAllPoints() self.anchors={} end
function methods:SetText(v) self.text=v end
function methods:SetFormattedText(fmt,v) self.format,self.value=fmt,v end
function methods:SetMinMaxValues(_,v) self.maximum=v end
function methods:GetFrameLevel() return self.levelID end
function methods:SetFrameLevel(n) self.levelID=n end
function methods:SetValue(v) self.value=v end
function methods:SetAlpha(v) self.alpha=v end
function methods:SetScale(v) self.scale=v end
function methods:SetColorTexture(...) self.rgb={...} end
methods.SetTextColor=methods.SetColorTexture
methods.SetStatusBarColor=methods.SetColorTexture
function methods:SetOrientation(v) self.orientation=v end
function methods:SetReverseFill(v) self.reverse=v end
function methods:RegisterForClicks(v) self.click=v end
function methods:Hide() self.hidden=true end
function methods:Show() self.hidden=false end
function methods:SetShown(v) self.hidden=not v end
function methods:SetShadowColor(...) self.shadow={...} end
function methods:SetShadowOffset(x,y) self.dx,self.dy=x,y end
function methods:SetTexture(file) self.file=file end
for _,name in ipairs({"SetTexCoord","SetFrameStrata","SetStatusBarTexture","SetAllPoints",
    "SetWordWrap","SetJustifyH","SetJustifyV","RegisterUnitEvent","RegisterEvent"}) do methods[name]=nothing end
local function suite(base, screenWidth, screenHeight, curves, settings)
    local register, hp, class, anchors, named, restricted = {}, 100, "DRUID", {}, {}, false
    local addon={client="Retail",Register=function(c,type,fn) assert(c=="Retail"); register[type]=fn end}
    local root=frame("Parent")
    root:SetSize(screenWidth,screenHeight)
    local env=setmetatable({
        UIParent=root, MAX_BOSS_FRAMES=5, UnitHealthMax=function() return restricted and sealed or 100 end,
        UnitHealth=function() return restricted and sealed or hp end,
        UnitPowerMax=function() return 20 end, UnitPower=function() return 14 end,
        UnitClass=function() return "", class end, UnitCanAttack=function(_,unit) return unit=='target' end,
        UnitName=function(u) return restricted and sealed or ("Unit "..u) end,
        UnitLevel=function() return restricted and sealed or 80 end, UnitPowerType=function() return 0,"MANA" end,
        UnitGroupRolesAssigned=function() return restricted and sealed or "HEALER" end,
        PowerBarColor={MANA={r=.12,g=.3,b=.9}}, RAID_CLASS_COLORS={},
        InCombatLockdown=function() return false end, GetNumGroupMembers=function() return 5 end,
        RegisterStateDriver=function(item,_,driver) item.driver=driver end,
        CreateFrame=function(...)
            local f=frame(...)
            if f.nameID then named[f.nameID]=f end
            return f
        end,
        CurveConstants={ScaleTo100="percent"}, Enum={LuaCurveType={Step=1}},
        C_CurveUtil=curves and {CreateCurve=function()
            return {SetType=nothing,AddPoint=function(self,x,y) self[#self+1]={x,y} end}
        end} or nil,
        UnitHealthPercent=function(_,_,curve)
            if restricted then return sealed end
            if curve=="percent" then return hp end
            local v
            for _,p in ipairs(curve) do if hp>=100*p[1] then v=p[2] end end
            return v
        end,
    },{__index=_G})
    for name,hex in pairs({DRUID=0xFF7C0A,MAGE=0x3FC7EB,PRIEST=0xFFFFFF,SHAMAN=0x0070DD,
        DEATHKNIGHT=0xC41E3A,DEMONHUNTER=0xA330C9,EVOKER=0x33937F,HUNTER=0xAAD372,
        MONK=0x00FF98,PALADIN=0xF48CBA,ROGUE=0xFFF468,WARLOCK=0x8788EE,WARRIOR=0xC69B6D}) do
        local r,g,b=rgb(hex)
        env.RAID_CLASS_COLORS[name]={r=r,g=g,b=b}
    end
    local function include(path)
        local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
        chunk("NoRushFlow",addon)
    end
    include("Shared/Design.lua")
    include("Retail/Modules/Kompakt/Mondstahl.lua")
    include("Retail/Modules/Kompakt/Model.lua")
    local M, Model=addon.Mondstahl,addon.KompaktModel
    local p=M.Colors()
    local db={positions={},kompakt={fontSize=base},groupFrames=settings}
    local UI={Style={Color={},WHITE="white"},Kompakt={pal=Model.Palette(p),
        Font=function(t,n) t.size=n end,Size=function(role) return Model.Size(db,role) end},
        Public=function(value) return value~=sealed end,
        CreateGroupDebuffs=function(f) f.privateHost=true end,
        Anchor=function(f,key,point,x,y,parent,relative) anchors[key]={f,point,x,y,parent,relative} end}
    include("Retail/Modules/UnitFrames/Units.lua")
    register.UI("NoRushFlow",UI,{account={ui=db}})
    UI.CreateUnits()
    UI.PositionUnits()
    include("Retail/Modules/UnitFrames/RaidTest.lua")
    register.UI("NoRushFlow",UI,{account={ui=db}})
    local frames={UI.player,UI.target}
    if settings==false then
        assert(not UI.group and not UI.raid)
    else
        for i=1,5 do
            local u=i==5 and "player" or "party"..i
            local f=assert(named["AzerothBuddyUI_"..u.."Group"])
            assert(f.unit==u and f.privateHost and f.scale==1.1 and f.driver:find("group:party",1,true))
            assert(f.anchors[1][5]==-(i-1)*49 and f.w==84 and f.h==46)
            assert(f.role and not f.level and f.name.size<=14 and f.percent.size<=13)
            frames[#frames+1]=f
        end
        assert(#UI.raid==40)
        -- Compare every visible position with the actual secure slots, including
        -- incomplete columns. The preview never binds private auras or units.
        for n=1,40 do
            UI.RaidTest(tostring(n))
            local panel=UI.raidPreview
            assert(panel.anchors[1][2]==UI.raidAnchor and not panel.hidden and #panel.cells==40)
            assert(panel.w==math.ceil(n/5)*87-3 and panel.h==math.min(n,5)*49-3)
            for i,c in ipairs(panel.cells) do
                local f=UI.raid[i]
                local a,b=f.anchors[1],c.anchors[1]
                assert(c.hidden==(i>n) and f.scale==1 and f.scale==c.scale)
                assert(a[2]==UI.raidAnchor and b[2]==panel and a[1]=="TOPRIGHT" and b[1]==a[1])
                assert(a[4]==b[4] and a[5]==b[5] and b[4]==-87*math.floor((i-1)/5) and b[5]==-49*((i-1)%5))
            end
        end
        for i,f in ipairs(UI.raid) do
            local c=UI.raidPreview.cells[i]
            assert(f.privateHost and f.unit=="raid"..i and f.driver:find("group:raid",1,true))
            assert(c.kind=="Frame" and not c.template and not c.unit and not c.privateHost and #c.debuffIcons==3)
            assert(f.w==84 and f.h==46 and c.w==f.w and c.h==f.h)
            assert(c.health.h==46 and c.health.w==84 and c.health.value==100-(i*7)%45)
            assert(c.health.value==c.percent.value and not c.bodyFill and not c.percentWarn)
            assert(c.classRail.w==3 and f.classRail.w==3 and c.power.h==2 and f.power.h==2)
            assert(c.role.size==f.role.size and c.name.size==f.name.size and c.percent.size==f.percent.size)
            assert(f.name.size<=14 and f.percent.size<=13 and f.name.h+5 < f.h-6-f.percent.size)
            assert(f.role.h==f.name.h and c.role.h==c.name.h and f.role.h==c.role.h)
            assert(f.name.anchors[1][2]==f.role and c.name.anchors[1][2]==c.role)
            for _,label in ipairs({"name","role","percent"}) do
                local a,b=f[label].anchors[1],c[label].anchors[1]
                assert(a[1]==b[1] and a[3]==b[3] and a[4]==b[4] and a[5]==b[5])
            end
            local rail=c.classRail.rgb
            local tint={M.HealthTint(unpack(rail))}
            for j=1,3 do
                assert(c.health.rgb[j]==tint[j] and f.percent.rgb[j]==p.ink[j])
                assert(c.health.tex[1].rgb[j]==p.track[j] and f.health.tex[1].rgb[j]==p.track[j])
            end
            assert(not f.warnBack and not f.lowBack and not f.percentWarn and not f.percentLow)
            frames[#frames+1]=f
        end
        assert(UI.raidPreview.cells[1].role.text=="T" and UI.raidPreview.cells[2].role.text=="+")
        assert(UI.raidPreview.cells[3].role.text=="")
        UI.raidPreview.scripts.OnEvent(UI.raidPreview,"PLAYER_REGEN_DISABLED")
        assert(UI.raidPreview.hidden)
        UI.RaidTest("20")
        UI.RaidTest("off")
        assert(UI.raidPreview.hidden)
        assert(anchors.group[3]==-147 and anchors.group[4]==66 and anchors.group[5]==UI.player)
    end
    assert(not UI.pet.classRail and not UI.focus.classRail and not UI.bosses[1].classRail)
    for _,world in ipairs({{0,0,0},{1,1,1}}) do
        for _,bg in ipairs({p.night,p.plate,p.header,p.inset}) do
            for _,fg in ipairs({p.ink,p.muted,p.success,p.danger,p.warning,p.info}) do
                assert(contrast(fg,mix(bg,world))>=4.5)
            end
        end
        for _,bg in ipairs({p.button,p.hover,p.active}) do
            assert(contrast(p.ink,mix(bg,world))>=4.5)
        end
    end
    for _,f in ipairs(frames) do
        assert(f.template=="SecureUnitButtonTemplate" and f.click=="AnyUp")
        assert(f.attributes.unit==f.unit and f.attributes.type1=="target" and f.attributes.type2=="togglemenu")
        assert(f.health.w==f.w and f.health.h==f.h and not f.bodyFill)
        assert(f.health.orientation=="HORIZONTAL" and f.health.reverse==false)
        assert(f.health.anchors[1][1]=="TOPLEFT" and f.health.anchors[1][4]==0 and f.health.anchors[1][5]==0)
        local track=f.health.tex[1]
        assert(track.layer=="BACKGROUND" and track.rgb[4]==1)
        local anchor=f.name.anchors[1]
        local percent=f.percent.anchors[1]
        assert(anchor[2]~=f.health and anchor[2].levelID>f.health.levelID)
        for token,c in pairs(env.RAID_CLASS_COLORS) do
            class=token
            for _,v in ipairs({100,90,76,75,60,41,40,25,0}) do
                hp=v
                f.scripts.OnEvent(f,"UNIT_HEALTH")
                assert(f.health.maximum==100 and f.health.value==hp and f.percent.value==hp)
                assert(f.name.anchors[1]==anchor and #f.name.anchors==(f.raidCard and 2 or 1) and f.percent.anchors[1]==percent)
                assert(f.name.text=="Unit "..f.unit and (not f.level or f.level.text=="80"))
                assert(f.classRail.rgb[1]==c.r and f.classRail.rgb[2]==c.g and f.classRail.rgb[3]==c.b)
                assert(contrast(f.name.rgb,f.health.rgb)>=4.5 and contrast(f.name.rgb,track.rgb)>=4.5)
                assert(contrast(f.health.rgb,track.rgb)>=3)
                local tint={M.HealthTint(c.r,c.g,c.b)}
                for j=1,3 do assert(f.health.rgb[j]==tint[j]) end
                if f.raidCard then
                    if curves then assert(f.percent.alpha==(v<100 and 1 or 0)) end
                    assert(f.role.text=="+" and not f.percentLow and not f.percentWarn)
                elseif curves then
                    assert(f.percentWarn.alpha==(v>=41 and v<=75 and 1 or 0))
                    assert(f.percentLow.alpha==(v<=40 and 1 or 0))
                    assert(f.percentWarn.format:find("! ",1,true) and f.percentLow.format:find("!! ",1,true))
                    assert(f.warnBack.alpha==f.percentWarn.alpha and f.lowBack.alpha==f.percentLow.alpha)
                    assert(not f.lowBack.hidden and contrast(f.percentLow.rgb,f.lowBack.rgb)>4.5)
                    assert(f.percentWarn.value==v and f.percentLow.value==v)
                    if f.role then
                        assert(f.warnBack.hidden and f.percentWarn.shadow[4]==.85 and f.percentWarn.dx==1 and f.percentWarn.dy==-1)
                        for j=1,3 do assert(f.percentWarn.rgb[j]==p.warning[j]) end
                        assert(contrast(f.percentWarn.rgb,f.health.rgb)>3.5)
                    else
                        assert(not f.warnBack.hidden and contrast(f.percentWarn.rgb,f.warnBack.rgb)>4.5)
                    end
                    assert(f.percent.alpha==(v>=76 and (v<100 or not f.role) and 1 or 0))
                else assert(not f.percentWarn and not f.warnBack) end
            end
        end
        class=nil
        f.scripts.OnEvent(f,"UNIT_NAME_UPDATE")
        assert(f.classRail.rgb[1]==(f.unit=="target" and p.hostile[1] or p.focus[1]))
        restricted=true
        class=sealed
        f.scripts.OnEvent(f,"UNIT_HEALTH")
        assert(f.health.value==sealed and f.health.maximum==sealed and f.name.text==sealed)
        if curves then
            if f.raidCard then assert(f.percent.alpha==sealed and f.role.text=="")
            else assert(f.percentLow.alpha==sealed and f.warnBack.alpha==sealed) end
        end
        f.scripts.OnEvent(f,"UNIT_POWER_UPDATE")
        assert(f.health.value==sealed)
        restricted=false
    end
    return UI
end
local reference=suite(16,3440,1440,true)
assert(reference.player.w==360 and reference.player.h==32)
suite(20,1920,1080,true)
suite(10,1280,720,false)
suite(16,2560,1440,true,false)
print("Mondstahl: native HP widgets, 13 classes, 5 party shadows, Raid B / preview 1-40, secret values, curves, contrast OK")
