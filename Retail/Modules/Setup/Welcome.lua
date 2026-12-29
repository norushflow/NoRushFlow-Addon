local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local L = UI.L
local function tr(german, english) return GetLocale() == "deDE" and german or NRF.Inline(german, english) end

-- Keep the export order so quality presets are set before their individual options.
-- UI scaling is intentionally excluded.
local preset = {
    -- Gameplay > Controls > General
    {"deselectOnClick", "0"},
    {"autoDismountFlying", "0"},
    {"autoClearAFK", "1"},
    {"interactOnLeftClick", "1"},
    {"lootUnderMouse", "1"},
    {"autoLootDefault", "1"},
    {"combinedBags", "0"},
    {"SoftTargetInteract", "1"},
    {"softTargettingInteractKeySound", "0"},

    -- Gameplay > Controls > Mouse
    {"ClipCursor", "0"},
    {"mouseInvertPitch", "0"},
    {"cameraYawMoveSpeed", "180"},
    {"cameraPitchMoveSpeed", "90"},
    {"enableMouseSpeed", "0"},
    {"autoInteract", "0"},

    -- Gameplay > Controls > Camera
    {"cameraWaterCollision", "0"},
    {"cameraYawSmoothSpeed", "180"},
    {"cameraPitchSmoothSpeed", "45"},
    {"cameraSmoothStyle", "0"},

    -- Gameplay > Interface > Display
    {"showInGameNavigation", "1"},
    {"Outline", "2"},
    {"statusTextDisplay", "NONE"},
    {"statusText", "0"},
    {"chatBubbles", "1"},
    {"chatBubblesParty", "1"},
    {"chatBubblesRaid", "0"},
    {"ReplaceOtherPlayerPortraits", "0"},
    {"ReplaceMyPlayerPortrait", "0"},

    -- Gameplay > Combat > General
    {"findYourselfModeIcon", "0"},
    {"findYourselfModeOutline", "0"},
    {"occludedSilhouettePlayer", "0"},
    {"showTargetOfTarget", "0"},
    {"doNotFlashLowHealthWarning", "0"},
    {"lossOfControl", "1"},
    {"enableFloatingCombatText", "0"},
    {"enableMouseoverCast", "0"},
    {"autoSelfCast", "1"},
    {"empowerTapControls", "1"},
    {"spellActivationOverlayOpacity", "0.65"},
    {"displaySpellActivationOverlays", "0"},
    {"ActionButtonUseKeyHeldSpell", "0"},
    {"SoftTargetEnemy", "3"},

    -- Gameplay > Social > General
    {"excludedCensorSources", "1"},
    {"profanityFilter", "1"},
    {"guildMemberNotify", "1"},
    {"blockTrades", "0"},
    {"restrictCalendarInvites", "1"},
    {"blockChannelInvites", "1"},
    {"showToastOnline", "1"},
    {"showToastOffline", "1"},
    {"showToastBroadcast", "0"},
    {"showToastFriendRequest", "1"},
    {"showToastWindow", "1"},
    {"autoAcceptQuickJoinRequests", "0"},

    -- Gameplay > Ping System > General
    {"enablePings", "1"},
    {"pingMode", "0"},
    {"Sound_EnablePingSounds", "1"},
    {"Sound_PingVolume", "1"},
    {"showPingsInChat", "1"},

    -- Gameplay > Gameplay Enhancements
    {"assistedCombatHighlight", "0"},
    {"combatWarningsEnabled", "1"},
    {"encounterWarningsEnabled", "1"},
    {"encounterTimelineEnabled", "1"},
    {"cooldownViewerEnabled", "0"},
    {"externalDefensivesEnabled", "1"},
    {"spellDiminishPVPEnemiesEnabled", "0"},

    -- Nameplates
    {"nameplateShowAll", "1"},
    {"nameplateForceShowUnitName", "1"},
    {"nameplateShowEnemies", "1"},
    -- Friendly players: only the name in the class colour, no health bar. NPCs and minions: nothing (zentrale #77).
    {"nameplateShowFriendlyPlayers", "1"},
    {"nameplateShowFriendlyPlayerMinions", "0"},
    {"nameplateShowFriendlyNpcs", "0"},
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", "1"},
    {"nameplateSize", "3"},
    {"nameplateStackingTypes", "AA"}, -- only enemy plates stack: version byte, then the bits (enemy 1, friendly 2) + 0x40
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", "1"},

    -- Accessibility > Interface
    {"userFontScale", "1"},
    {"questTextContrast", "0"},

    -- Accessibility > General
    {"enableMovePad", "0"},
    {"overrideScreenFlash", "0"},
    {"WorldTextMinSize", "0"},
    {"CameraKeepCharacterCentered", "1"},
    {"CameraReduceUnexpectedMovement", "0"},
    {"ShakeStrengthCamera", "1"},
    {"ShakeStrengthUI", "1"},
    {"cursorSizePreferred", "2"},
    {"SoftTargetTooltipEnemy", "0"},
    {"SoftTargetTooltipInteract", "0"},
    {"SoftTargetIconEnemy", "0"},
    {"SoftTargetIconGameObject", "0"},
    {"SoftTargetLowPriorityIcons", "0"},

    -- Accessibility > Colors
    {"colorblindMode", "0"},
    {"colorblindSimulator", "0"},

    -- Accessibility > Audio Assist > Chat Text to Speech
    {"remoteTextToSpeech", "0"},

    -- Accessibility > Audio Assist > Combat Audio Alerts
    {"CAAEnabled", "0"},

    -- Accessibility > Mounts
    {"motionSicknessLandscapeDarkening", "0"},
    {"DisableAdvancedFlyingFullScreenEffects", "0"},
    {"DisableAdvancedFlyingVelocityVFX", "0"},
    {"advFlyPitchControl", "3"},
    {"advFlyPitchControlGroundDebounce", "0"},
    {"advFlyPitchControlCameraChase", "20"},
    {"advFlyKeyboardMinPitchFactor", "2.5"},
    {"advFlyKeyboardMaxPitchFactor", "5"},
    {"advFlyKeyboardMinTurnFactor", "5"},
    {"advFlyKeyboardMaxTurnFactor", "8"},

    -- Accessibility > Subtitles
    {"movieSubtitle", "1"},
    {"movieSubtitleBackground", "2"},

    -- System > Graphics > General
    {"GxMonitor", "0"},
    {"GxMaximize", "1"},
    {"GxNewResolution", "0x0"},
    {"vsync", "0"},
    {"ffxAntiAliasingMode", "0"},
    {"cameraFov", "90"},

    -- System > Graphics > Quality Base
    {"graphicsQuality", "2"},
    {"shadowMode", "0"},
    {"shadowTextureSize", "1024"},
    {"shadowSoft", "0"},
    {"shadowBlendCascades", "0"},
    {"shadowNumCascades", "1"},
    {"graphicsShadowQuality", "0"},
    {"waterDetail", "1"},
    {"reflectionMode", "2"},
    {"rippleDetail", "0"},
    {"graphicsLiquidDetail", "1"},
    {"particleDensity", "10"},
    {"particleMTDensity", "20"},
    {"weatherDensity", "0"},
    {"graphicsParticleDensity", "1"},
    {"SSAO", "0"},
    {"graphicsSSAO", "0"},
    {"sunShafts", "0"},
    {"refraction", "0"},
    {"DepthBasedOpacity", "0"},
    {"graphicsDepthEffects", "0"},
    {"volumeFog", "1"},
    {"volumeFogLevel", "1"},
    {"particulatesEnabled", "1"},
    {"clusteredShading", "1"},
    {"graphicsComputeEffects", "1"},
    {"OutlineEngineMode", "1"},
    {"graphicsOutlineMode", "1"},
    {"terrainMipLevel", "0"},
    {"componentTextureLevel", "0"},
    {"worldBaseMip", "0"},
    {"graphicsTextureResolution", "2"},
    {"spellVisualDensityFilterSetting", "1"},
    {"spellClutter", "1"},
    {"graphicsSpellDensity", "0"},
    {"projectedTextures", "1"},
    {"graphicsProjectedTextures", "1"},
    {"farclip", "6000"},
    {"horizonClip", "6000"},
    {"horizonStart", "1700"},
    {"wmoLodDist", "350"},
    {"terrainLodDist", "500"},
    {"TerrainLodDiv", "512"},
    {"entityLodDist", "8"},
    {"entityShadowFadeScale", "20"},
    {"graphicsViewDistance", "5"},
    {"lodObjectFadeScale", "90"},
    {"lodObjectCullSize", "19"},
    {"doodadLodScale", "100"},
    {"graphicsEnvironmentDetail", "5"},
    {"groundEffectDist", "185"},
    {"groundEffectDensity", "80"},
    {"graphicsGroundClutter", "5"},

    -- System > Graphics > Quality Raid and Battleground
    {"RAIDsettingsEnabled", "0"},
    {"RAIDgraphicsQuality", "6"},
    {"RAIDshadowMode", "3"},
    {"RAIDshadowTextureSize", "2048"},
    {"RAIDshadowBlendCascades", "1"},
    {"RAIDshadowNumCascades", "3"},
    {"raidGraphicsShadowQuality", "3"},
    {"RAIDWaterDetail", "2"},
    {"RAIDreflectionMode", "0"},
    {"RAIDrippleDetail", "1"},
    {"raidGraphicsLiquidDetail", "2"},
    {"RAIDparticleDensity", "80"},
    {"RAIDparticleMTDensity", "100"},
    {"raidGraphicsParticleDensity", "4"},
    {"RAIDSSAO", "3"},
    {"raidGraphicsSSAO", "3"},
    {"RAIDsunShafts", "2"},
    {"RAIDrefraction", "2"},
    {"RAIDDepthBasedOpacity", "1"},
    {"raidGraphicsDepthEffects", "3"},
    {"RAIDVolumeFog", "1"},
    {"RAIDVolumeFogLevel", "3"},
    {"RAIDParticulatesEnabled", "1"},
    {"RAIDclusteredShading", "1"},
    {"raidGraphicsComputeEffects", "3"},
    {"RAIDOutlineEngineMode", "2"},
    {"raidGraphicsOutlineMode", "2"},
    {"RAIDterrainMipLevel", "0"},
    {"RAIDcomponentTextureLevel", "0"},
    {"RAIDworldBaseMip", "0"},
    {"raidGraphicsTextureResolution", "2"},
    {"RAIDspellClutter", "2"},
    {"raidGraphicsSpellDensity", "1"},
    {"RAIDprojectedTextures", "1"},
    {"raidGraphicsProjectedTextures", "1"},
    {"RAIDfarclip", "7000"},
    {"RAIDhorizonClip", "7000"},
    {"RAIDhorizonStart", "1900"},
    {"RAIDwmoLodDist", "400"},
    {"RAIDterrainLodDist", "500"},
    {"RAIDterrainLodDiv", "512"},
    {"RAIDentityLodDist", "10"},
    {"RAIDentityShadowFadeScale", "25"},
    {"raidGraphicsViewDistance", "6"},
    {"RAIDlodObjectFadeScale", "100"},
    {"RAIDlodObjectCullSize", "18"},
    {"RAIDlodObjectMinSize", "0"},
    {"RAIDdoodadLodScale", "100"},
    {"raidGraphicsEnvironmentDetail", "6"},
    {"RAIDgroundEffectDist", "200"},
    {"RAIDgroundEffectDensity", "80"},
    {"raidGraphicsGroundClutter", "6"},

    -- System > Graphics > Advanced
    {"RenderScale", "0.83333331346512"},
    {"GxMaxFrameLatency", "3"},
    {"textureFilteringMode", "5"},
    {"shadowRt", "0"},
    {"ResampleQuality", "3"},
    {"vrsValar", "0"},
    {"GxApi", "D3D12"},
    {"physicsLevel", "1"},
    {"GxAdapter", ""},
    {"useMaxFPS", "1"},
    {"maxFPS", "144"},
    {"useMaxFPSBk", "1"},
    {"maxFPSBk", "30"},
    {"useTargetFPS", "0"},
    {"targetFPS", "60"},
    {"ResampleSharpness", "0.19999992847443"},
    {"Contrast", "75"},
    {"Brightness", "50"},
    {"Gamma", "1.1000000238419"},

    -- System > Audio > General
    {"Sound_EnableAllSound", "1"},
    {"Sound_MasterVolume", "0.65000003576279"},
    {"Sound_MusicVolume", "0.4"},
    {"Sound_SFXVolume", "0.5"},
    {"Sound_AmbienceVolume", "0.34999999403954"},
    {"Sound_DialogVolume", "0.75"},
    {"Sound_EnableMusic", "0"},
    {"Sound_ZoneMusicNoDelay", "0"},
    {"Sound_EnablePetBattleMusic", "1"},
    {"Sound_EnableSFX", "1"},
    {"Sound_EnablePetSounds", "1"},
    {"Sound_EnableEmoteSounds", "1"},
    {"Sound_GameplaySFX", "1"},
    {"Sound_EnableDialog", "1"},
    {"Sound_EnableErrorSpeech", "1"},
    {"Sound_EnableAmbience", "1"},
    {"Sound_EnableSoundWhenGameIsInBG", "0"},
    {"Sound_EnableReverb", "1"},
    {"Sound_EnablePositionalLowPassFilter", "1"},
    {"Sound_NumChannels", "64"},
    {"Sound_MaxCacheSizeInBytes", "134217728"},

    -- System > Audio > Voice Chat
    {"VoiceOutputVolume", "50"},
    {"VoiceChatMasterVolumeScale", "1"},
    {"VoiceInputVolume", "50"},
    {"VoiceVADSensitivity", "43"},
    {"VoiceCommunicationMode", "0"},

    -- System > Network
    {"disableServerNagle", "1"},
    {"useIPv6", "0"},
    {"advancedCombatLogging", "0"},

    -- Hidden & Unlisted
    {"assaoSharpness", "0.98"},
    {"cameraIndirectOffset", "6"},
    {"checkAddonVersion", "0"},
    {"ffxDeath", "1"},
    {"ffxGlow", "1"},
    {"ffxNether", "1"},
    {"ffxVenari", "1"},
    {"ffxLingeringVenari", "1"},
    {"GxAllowCachelessShaderMode", "0"},
    {"maxFPSLoading", "10"},
    {"RAIDweatherDensity", "3"},
    {"rawMouseEnable", "1"},
    {"ResampleAlwaysSharpen", "1"},
    {"showPhotosensitivityWarning", "11"},
    {"SpellQueueWindow", "400"},
    {"threatPlaySounds", "1"},
    {"timeMgrUseLocalTime", "0"},

    -- General CVars
    {"AutoPushSpellToActionBar", "0"},
    {"cameraDistanceMaxZoomFactor", "1.9"},
    {"countdownForCooldowns", "1"},
    {"fstack_preferParentKeys", "0"},
    {"lockActionBars", "1"},
    {"minimapTrackingShowAll", "0"},
    {"screenshotQuality", "3"},
    {"showNPETutorials", "0"},
    {"showTutorials", "0"},
    {"threatWarning", "3"},
    {"UberTooltips", "1"},
    {"floatingCombatTextCombatDamage_v2", "0"},
    {"floatingCombatTextCombatHealing_v2", "0"},

    -- Further options from the current main settings
    {"accessibilityScreenNarrationEnabled", "0"},
    {"showScreenNarrationDialog", "0"},
    {"scriptErrors", "0"},
    {"mouseSpeed", "1"},
    {"expandBagBar", "0"},
    {"enableMultiActionBars", "7"},
    {"missingTransmogSourceInItemTooltips", "1"},
    {"damageMeterResetOnNewInstance", "1"},
    {"raidFramesDisplayClassColor", "1"},
    {"raidFramesDisplayPowerBars", "1"},
    {"lodObjectMinSize", "0"},
    {"nameplateMaxDistance", "100"},
    {"nameplateTargetBehindMaxDistance", "30"},
    {"nameplateMinScale", "1"},
    {"nameplateSelectedScale", "1"},
    {"nameplateMinAlphaDistance", "-100000"},
    {"nameplateOccludedAlphaMult", "1"},
}

local function getPresetValue(name)
    if name == "VoiceVADSensitivity" and C_VoiceChat and C_VoiceChat.GetVADSensitivity then
        return C_VoiceChat.GetVADSensitivity()
    end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    return get(name)
end

local function setPresetValue(name, wanted)
    if name == "VoiceVADSensitivity" and C_VoiceChat and C_VoiceChat.SetVADSensitivity then
        return C_VoiceChat.SetVADSensitivity(tonumber(wanted))
    end
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    return set(name, wanted)
end

local function readable(value)
    return UI.Public(value) and (type(value) == "string" or type(value) == "number")
end

local function matches(current, wanted)
    if current == wanted then return true end
    local actual, expected = tonumber(current), tonumber(wanted)
    if not actual or not expected then return false end
    return actual == expected or (expected % 1 ~= 0 and math.abs(actual - expected) < 0.000001)
end

function UI.PrintPresetStatus()
    local applied = 0
    local unreadable, different = {}, {}
    for _, entry in ipairs(preset) do
        local name, wanted = entry[1], NRF.PresetValue(uiDB, unpack(entry))
        local ok, current = pcall(getPresetValue, name)
        if not ok or not readable(current) then
            unreadable[#unreadable + 1] = name
        elseif matches(current, wanted) then
            applied = applied + 1
        else
            different[#different + 1] = ("%s (%s → %s)"):format(name, tostring(current), wanted)
        end
    end

    UI.Message(L["Norushflow-Preset: %d von %d Optionen bestätigt."]:format(applied, #preset))
    local function summary(names, most)
        local text = table.concat(names, ", ", 1, math.min(most, #names))
        return #names > most and text .. L[" (+%d weitere)"]:format(#names - most) or text
    end
    local notes = {}
    for _, group in ipairs({{L["Nicht lesbar: "], unreadable}, {L["Abweichender Wert: "], different}}) do
        if #group[2] > 0 then
            UI.Message(group[1] .. summary(group[2], 12))
            notes[#notes + 1] = group[1] .. summary(group[2], 2) -- the setup page has room for a few
        end
    end
    return applied, #preset, notes
end

local function applyPreset()
    for _, entry in ipairs(preset) do
        local name, wanted = entry[1], NRF.PresetValue(uiDB, unpack(entry))
        pcall(function()
            local current = getPresetValue(name)
            if readable(current) and not matches(current, wanted) then
                setPresetValue(name, wanted)
            end
        end)
    end

    -- Options written by addon code (action bars among them) stay tainted until a reload, and
    -- Blizzard then blocks their action bar updates in combat. The setup ends with its reload button;
    -- the preset status is read back after login, when graphics options that affect one another have
    -- settled. One reload covers the preset and the layout.
    UI.GetCharacterSettings().presetCheck = true
end

-- These two preferences stay accessible without running or opening layout setup.
function NRF.RetailUtilityOptions(add, section)
    local bar, space = UI.MinimapBar, UI.QuestSpace
    if bar then
        local conflict = bar.Conflict()
        local title = L["Minimap-Knopfleiste"] .. " (" .. (conflict or "/reload") .. ")"
        add("minimapBar", title, bar.IsEnabled(), function(on)
            if bar.Conflict() then return false end
            bar.SetEnabled(on)
            return true
        end)
        if conflict then section.minimapBar:SetEnabled(false) end
    end
    if space then
        add("questSpace", L["Leertaste bestätigt Quest- und Gesprächsfenster"], space.IsEnabled(), function(on)
            space.SetEnabled(on)
            return true
        end)
    end
end

-- What Retail adds to the guided setup (Shared/Modules/SetupSteps.lua).
local client = {style = NRF.LookMenu(UI.Style), title = L["NoRushFlow einrichten"], place = NRF.PlaceReload}
-- Set up or asked once: from then on only `/nrf setup` opens the window.
function client.acknowledge() UI.GetCharacterSettings().welcomeVersion = UI.RELEASE end
function client.store()
    local character = UI.GetCharacterSettings()
    if type(character.setup) ~= "table" then character.setup = {} end
    return character.setup
end
function client.wanted() return uiDB.enabled ~= false and UI.GetCharacterSettings().welcomeVersion == nil end
function client.opened() end
function client.layoutRows(rows)
    if not UI.GetEditLayoutTemplate() then
        rows[#rows+1] = {"warn", (L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]:gsub("^%s+", ""))}
        return
    end
    rows[#rows+1] = {"text", tr("Baut das Layout NoRushFlow passend zu deinem Bildschirm auf.", "Builds the NoRushFlow layout to fit your screen.")}
    rows[#rows+1] = {"warn", tr("Eigene Änderungen an diesem Layout werden ersetzt, andere Layouts bleiben.", "Your own changes to this layout are replaced, other layouts stay.")}
end
function client.layout(finish, withPreset)
    UI.ApplySetupLayout(function(ok, why)
        if not ok then
            if InCombatLockdown() then return finish(nil) end -- again after the fight
            return finish(false, {why = why})
        end
        if withPreset then applyPreset() end
        finish(true, {preset = withPreset and "check" or nil}) -- Nothing is confirmed before the check after the reload.
    end)
end
function client.reload() NRF.AskReload() end -- the click itself lands on the secure button above it (NRF.PlaceReload)
if NRF.SetupSteps then NRF.SetupSteps.client = client end
function UI.ShowWelcome(force)
    if NRF.SetupSteps then UI.welcome = NRF.SetupSteps.Show(client, force) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return UI.ShowWelcome() end
    C_Timer.After(0, function() UI.ShowWelcome() end)
    local character = UI.GetCharacterSettings()
    if character.presetCheck then
        character.presetCheck = nil
        C_Timer.After(1, function()
            local applied, all, notes = UI.PrintPresetStatus()
            if NRF.SetupSteps then NRF.SetupSteps.Preset(applied, all, notes) end
        end)
    end
end)
end)
