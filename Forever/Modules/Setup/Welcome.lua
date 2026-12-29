local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local addonName, UI = ...
local L = UI.L
local manualSetup
local function tr(german, english) return GetLocale() == "deDE" and german or NRF.Inline(german, english) end

-- Bump when a development patch changes the layout without changing the TOC
-- version. Client hotfix build numbers and ordinary reloads do not count.
local layoutRevision = 4 -- 4: bars 1 to 3 on the left above the chat, bar 4 upright on the right edge (zentrale #52)
local function setupKey()
    local patch = GetBuildInfo()
    return table.concat({UI.RELEASE, patch or "", layoutRevision}, "/")
end
-- Set up or asked once: from then on only `/nrf setup` opens the window.
local function acknowledge() UI.GetCharacterSettings().welcomeVersion = UI.RELEASE end
local function accountKey()
    return setupKey() .. "/" .. (NRF.Display.Kind(UI.GetDisplayInfo()) or "unknown")
end
function UI.ReuseSetupLayout()
    return not manualSetup and uiDB.appliedLayout == accountKey()
end

-- Only after the client confirmed the layout; LayoutBackup.lua has kept the positions. Other characters' item bars stay.
function UI.CommitSetupPositions(reuse)
    uiDB.layoutBackupOpen = nil -- complete: the next setup is one of its own
    if not reuse then
        local buddy = config.account.buddy or {}
        local bags, fire, map = config.account.bags, buddy.campfire, buddy.minimap
        uiDB.positions = {}
        if type(bags) == "table" then bags.rx, bags.ry = nil, nil end
        if type(fire) == "table" then fire.x, fire.y = nil, nil end
        if type(map) == "table" and map.angle then map.angle = 220 end
        uiDB.appliedLayout = accountKey()
    end
    local buddy = config.character.buddy
    local bars = buddy and buddy.consumables
    if type(bars) == "table" then bars.food, bars.usable = nil, nil end
    if NRF.ResetConsumableAnchors then NRF.ResetConsumableAnchors() end
    acknowledge()
end

-- Physical game-window dimensions and aspect ratio for layout selection (rules in Shared/Modules/Display.lua).
function UI.GetDisplayInfo() return NRF.Display.Read(GetPhysicalScreenSize) end
function UI.IsSupportedDisplay(display) return NRF.Display.IsSupported(display) end

-- Interface CVars from the reference character, in menu order: quality presets come before
-- their individual options. Generated with tools/nrfexport.py --client forever.
local preset = {
    -- Gameplay > Controls > General (aus Retail)
    {"autoDismountFlying", "0"},
    {"SoftTargetInteract", "3"},

    -- Gameplay > Controls > Mouse (aus Retail)
    {"cameraYawMoveSpeed", "180"},
    {"cameraPitchMoveSpeed", "90"},

    -- Gameplay > Controls > Camera (aus Retail)
    {"cameraYawSmoothSpeed", "180"},
    {"cameraPitchSmoothSpeed", "45"},

    -- Gameplay > Interface > Display (aus Retail)
    {"Outline", "3"},
    {"statusTextDisplay", "NONE"},
    {"statusText", "0"},

    -- Gameplay > Combat > General (aus Retail)
    {"findYourselfModeIcon", "0"},
    {"findYourselfModeOutline", "0"},
    {"autoSelfCast", "1"},
    {"displaySpellActivationOverlays", "1"},
    {"softTargetEnemy", "3"},

    -- Gameplay > Social > General (aus Retail)
    {"excludedCensorSources", "1"},
    {"showToastBroadcast", "0"},

    -- Gameplay > Gameplay Enhancements (aus Retail)
    {"assistedCombatHighlight", "0"},
    {"combatWarningsEnabled", "1"},
    {"encounterWarningsEnabled", "1"},
    {"externalDefensivesEnabled", "0"},
    {"spellDiminishPVPEnemiesEnabled", "1"},

    -- Accessibility > Interface (aus Retail)
    {"userFontScale", "1"},
    {"questTextContrast", "0"},

    -- Accessibility > General (aus Retail)
    {"WorldTextMinSize", "0"},
    {"CameraKeepCharacterCentered", "1"},
    {"CameraReduceUnexpectedMovement", "0"},
    {"ShakeStrengthCamera", "1"},
    {"ShakeStrengthUI", "1"},
    {"SoftTargetTooltipEnemy", "0"},
    {"SoftTargetTooltipInteract", "0"},
    {"SoftTargetIconEnemy", "0"},
    {"SoftTargetIconGameObject", "1"},
    {"SoftTargetLowPriorityIcons", "1"},

    -- Accessibility > Mounts (aus Retail)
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

    -- Accessibility > Subtitles (aus Retail)
    {"movieSubtitleBackground", "2"},

    -- System > Graphics > General (aus Retail)
    {"vsync", "1"},
    {"ffxAntiAliasingMode", "4"},
    {"cameraFov", "90"},

    -- System > Graphics > Quality Base (aus Retail)
    {"graphicsQuality", "6"},
    {"shadowMode", "3"},
    {"shadowTextureSize", "2048"},
    {"shadowSoft", "1"},
    {"shadowBlendCascades", "1"},
    {"shadowNumCascades", "3"},
    {"graphicsShadowQuality", "4"},
    {"waterDetail", "2"},
    {"reflectionMode", "2"},
    {"rippleDetail", "1"},
    {"graphicsLiquidDetail", "2"},
    {"particleDensity", "80"},
    {"particleMTDensity", "100"},
    {"weatherDensity", "3"},
    {"graphicsParticleDensity", "3"},
    {"SSAO", "3"},
    {"graphicsSSAO", "3"},
    {"sunShafts", "2"},
    {"refraction", "2"},
    {"DepthBasedOpacity", "1"},
    {"graphicsDepthEffects", "3"},
    {"volumeFog", "1"},
    {"volumeFogLevel", "3"},
    {"particulatesEnabled", "1"},
    {"clusteredShading", "1"},
    {"graphicsComputeEffects", "3"},
    {"OutlineEngineMode", "0"},
    {"graphicsOutlineMode", "0"},
    {"terrainMipLevel", "0"},
    {"componentTextureLevel", "0"},
    {"worldBaseMip", "0"},
    {"graphicsTextureResolution", "2"},
    {"spellVisualDensityFilterSetting", "2"},
    {"spellClutter", "2"},
    {"graphicsSpellDensity", "1"},
    {"projectedTextures", "1"},
    {"graphicsProjectedTextures", "1"},
    {"farclip", "7000"},
    {"horizonClip", "7000"},
    {"horizonStart", "1900"},
    {"wmoLodDist", "400"},
    {"terrainLodDist", "500"},
    {"TerrainLodDiv", "512"},
    {"entityLodDist", "10"},
    {"entityShadowFadeScale", "25"},
    {"graphicsViewDistance", "6"},
    {"lodObjectFadeScale", "150"},
    {"lodObjectCullSize", "14"},
    {"doodadLodScale", "150"},
    {"graphicsEnvironmentDetail", "9"},
    {"groundEffectDist", "320"},
    {"groundEffectDensity", "48"},
    {"graphicsGroundClutter", "9"},

    -- System > Graphics > Quality Raid and Battleground (aus Retail)
    {"RAIDsettingsEnabled", "0"},
    {"RAIDgraphicsQuality", "6"},
    {"RAIDshadowMode", "3"},
    {"RAIDshadowTextureSize", "2048"},
    {"RAIDshadowBlendCascades", "1"},
    {"RAIDshadowNumCascades", "3"},
    {"raidGraphicsShadowQuality", "4"},
    {"RAIDWaterDetail", "2"},
    {"RAIDreflectionMode", "2"},
    {"RAIDrippleDetail", "1"},
    {"raidGraphicsLiquidDetail", "2"},
    {"RAIDparticleDensity", "80"},
    {"RAIDparticleMTDensity", "100"},
    {"raidGraphicsParticleDensity", "3"},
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
    {"RAIDTerrainLodDiv", "512"},
    {"RAIDentityLodDist", "10"},
    {"RAIDentityShadowFadeScale", "25"},
    {"raidGraphicsViewDistance", "6"},
    {"RAIDlodObjectFadeScale", "100"},
    {"RAIDlodObjectCullSize", "18"},
    {"RAIDlodObjectMinSize", "0"},
    {"RAIDdoodadLodScale", "100"},
    {"raidGraphicsEnvironmentDetail", "6"},
    {"RAIDgroundEffectDist", "200"},
    {"RAIDgroundEffectDensity", "48"},
    {"raidGraphicsGroundClutter", "6"},

    -- System > Graphics > Advanced (aus Retail)
    {"shadowRt", "0"},
    {"physicsLevel", "1"},
    {"useMaxFPS", "1"},
    {"maxFPS", "120"},
    {"useMaxFPSBk", "1"},
    {"maxFPSBk", "30"},
    {"useTargetFPS", "1"},
    {"targetFPS", "60"},
    {"RenderScale", "0.83333331346512"},
    {"ResampleSharpness", "0.10000002384186"},

    -- System > Audio > General (aus Retail)
    {"Sound_EnablePetBattleMusic", "1"},

    -- Hidden & Unlisted (aus Retail)
    {"assaoSharpness", "0.98"},
    {"cameraIndirectOffset", "6"},
    {"checkAddonVersion", "1"},
    {"ffxDeath", "1"},
    {"ffxGlow", "1"},
    {"ffxNether", "1"},
    {"ffxVenari", "1"},
    {"ffxLingeringVenari", "1"},
    {"maxFPSLoading", "10"},
    {"RAIDweatherDensity", "3"},
    {"rawMouseEnable", "0"},
    {"ResampleAlwaysSharpen", "0"},
    {"showPhotosensitivityWarning", "0"},
    {"SpellQueueWindow", "400"},
    {"threatPlaySounds", "1"},
    {"timeMgrUseLocalTime", "0"},

    -- General CVars (aus Retail)
    {"AutoPushSpellToActionBar", "1"},
    {"fstack_preferParentKeys", "0"},
    {"minimapTrackingShowAll", "0"},
    {"screenshotQuality", "3"},
    {"showNPETutorials", "1"},
    {"threatWarning", "3"},
    {"UberTooltips", "1"},
    {"floatingCombatTextCombatDamage_v2", "1"},
    {"floatingCombatTextCombatHealing_v2", "1"},

    -- Further options from the current main settings (aus Retail)
    {"showScreenNarrationDialog", "0"},
    {"scriptErrors", "0"},
    {"expandBagBar", "1"},
    {"enableMultiActionBars", "7"},
    {"missingTransmogSourceInItemTooltips", "0"},
    {"lodObjectMinSize", "20"},
    {"nameplateMaxDistance", "45"},
    {"nameplateTargetBehindMaxDistance", "0.1"},
    {"nameplateMinScale", "0.8"},
    {"nameplateSelectedScale", "1.2"},
    {"nameplateMinAlphaDistance", "10"},
    {"nameplateOccludedAlphaMult", "0.4"},

    -- Steuerung
    {"deselectOnClick", "0"},
    {"autoClearAFK", "1"},
    {"interactOnLeftClick", "1"},
    {"lootUnderMouse", "1"},
    {"autoLootDefault", "1"},
    {"softTargettingInteractKeySound", "0"},
    {"ClipCursor", "0"},
    {"mouseInvertPitch", "0"},
    {"enableMouseSpeed", "0"},
    {"mouseSpeed", "1"},
    {"autoInteract", "0"},
    {"cameraSmoothTrackingStyle", "4"},
    {"cameraWaterCollision", "0"},
    {"cameraSmoothStyle", "0"},
    {"cameraDistanceMaxZoomFactor", "2.6"},
    {"cameraTerrainTilt", "0"},
    {"cameraBobbing", "0"},
    {"cameraPivot", "1"},

    -- Interface
    {"showTutorials", "0"},
    {"chatBubbles", "1"},
    {"chatBubblesParty", "1"},
    {"chatBubblesRaid", "0"},
    {"ReplaceOtherPlayerPortraits", "0"},
    {"ReplaceMyPlayerPortrait", "0"},
    {"showLoadingScreenTips", "1"},
    {"instantQuestText", "1"},
    {"displayFreeBagSlots", "1"},
    {"raidFramesDisplayIncomingHeals", "1"},
    {"raidFramesDisplayPowerBars", "0"},
    {"raidFramesDisplayOnlyHealerPowerBars", "0"},
    {"raidFramesDisplayAggroHighlight", "1"},
    {"raidFramesDisplayClassColor", "0"},
    {"raidFramesHealthBarColorBG", "FF141414"},
    {"raidOptionDisplayPets", "0"},
    {"raidOptionDisplayMainTankAndAssist", "1"},
    {"raidFramesDisplayDebuffs", "1"},
    {"raidFramesDisplayLargerRoleSpecificDebuffs", "1"},
    {"raidFramesDisplayOnlyDispellableDebuffs", "0"},
    {"raidFramesCenterBigDefensive", "1"},
    {"raidFramesDispelIndicatorType", "2"},
    {"raidFramesDispelIndicatorOverlay", "1"},
    {"raidFramesDispelIndicatorOverlayAnimation", "0"},
    {"raidFramesDispelIndicatorAnimatedBorder", "0"},
    {"raidFramesHealthText", "none"},
    {"worldMapShowPlayerCoords", "1"},
    {"worldMapShowCursorCoords", "1"},
    {"minimapShowPlayerCoords", "1"},
    {"coordsByTenths", "1"},

    -- Aktionsleisten
    {"lockActionBars", "1"},
    {"countdownForCooldowns", "1"},

    -- Kampf
    {"nameplateShowSelf", "0"},
    {"occludedSilhouettePlayer", "0"},
    {"showTargetOfTarget", "0"},
    {"doNotFlashLowHealthWarning", "0"},
    {"lossOfControl", "1"},
    {"enableFloatingCombatText", "0"},
    {"floatingCombatTextFloatMode_v2", "1"},
    {"enableMouseoverCast", "0"},
    {"empowerTapControls", "0"},
    {"spellActivationOverlayOpacity", "0.65"},
    {"ActionButtonUseKeyHeldSpell", "0"},
    {"autoRangedCombat", "1"},

    -- Kontakte
    {"profanityFilter", "1"},
    {"guildMemberNotify", "1"},
    {"blockTrades", "0"},
    {"restrictCalendarInvites", "1"},
    {"blockChannelInvites", "0"},
    {"showToastOnline", "1"},
    {"showToastOffline", "1"},
    {"showToastFriendRequest", "1"},
    {"autoAcceptQuickJoinRequests", "0"},
    {"chatStyle", "im"},
    {"whisperMode", "inline"},
    {"showTimestamps", "%I:%M "},
    {"discordDisplayName", "0"},

    -- Controller (Beta)
    {"GamepadShowPersistentInputLegend", "1"},
    {"gamepadInvertYaw", "0"},
    {"gamepadInvertPitch", "0"},
    {"GamePadFaceMovementMount", "1"},
    {"GamePadFaceMovementSwimming", "1"},
    {"GamePadFaceMovementFreeFlying", "1"},
    {"GamepadHudModifierUsesToggle", "0"},
    {"GamepadFocusStateColor", "1"},
    {"GamepadFocusStateOpacity", "0.5"},
    {"GamepadPossessBarOverride", "1"},
    {"GamepadStanceBarOverride", "3"},
    {"GamepadUsePartyTargeting", "1"},
    {"GamepadSwapTargetModifiers", "0"},
    {"GamepadSwapFriendlyTargetActions", "0"},
    {"GamepadSwapHostileTargetActions", "0"},
    {"GamepadRaidTargetingHoverMode", "0"},

    -- Ping-System
    {"enablePings", "1"},
    {"pingMode", "0"},
    {"Sound_EnablePingSounds", "1"},
    {"Sound_PingVolume", "1"},
    {"pingTarget", "0"},
    {"showPingsInChat", "1"},
    {"showPingsOnRaidFrames", "1"},

    -- Erweiterte Optionen
    {"showSwingTimer", "1"},
    {"damageMeterEnabled", "0"},
    {"damageMeterResetOnNewInstance", "0"},

    -- Namensplaketten
    {"UnitNameOwn", "0"},
    {"UnitSurnameOwn", "1"},
    {"UnitNameNonCombatCreatureName", "0"},
    {"UnitNameFriendlyPlayerName", "1"},
    {"unitNameFriendlyMinionName", "1"},
    {"UnitNameEnemyPlayerName", "1"},
    {"UnitNameEnemyMinionName", "1"},
    {"nameplateShowAll", "1"},
    {"nameplateShowEnemies", "1"},
    {"nameplateShowEnemyMinions", "0"},
    {"nameplateShowEnemyMinus", "1"},
    {"nameplateShowFriendlyPlayers", "1"}, -- with the next two: only the name in the class colour (zentrale #52)
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", "1"},
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", "1"},
    {"nameplateShowFriendlyPlayerMinions", "0"},
    {"nameplateShowFriendlyNpcs", "0"},
    {"nameplateShowOffscreen", "0"},
    {"nameplateSize", "3"},
    {"nameplateStackingTypes", "AA"}, -- only enemy plates stack: version byte, then the bits (enemy 1, friendly 2) + 0x40
    {"nameplateAuraScale", "1"},
    {"nameplateStyle", "0"},
    {"nameplateDebuffPadding", "0"},

    -- Audiounterstützung
    {"speechToText", "0"},
    {"textToSpeech", "0"},
    {"remoteTextToSpeech", "0"},
    {"remoteTextToSpeechVoice", "1"},
    {"accessibilityScreenNarrationEnabled", "0"},
    {"accessibilityScreenNarrationVoice", "1"},
    {"accessibilityScreenNarrationSpeechRate", "0"},
    {"accessibilityScreenNarrationSpeechVolume", "100"},
    {"CAAEnabled", "0"},
    {"CAAVoice", "0"},
    {"CAASayCombatStart", "1"},
    {"CAASayCombatEnd", "1"},
    {"CAAPulsePlayerHealthPercent", "0"},
    {"CAAPlayerHealthPercent", "0"},
    {"CAAPlayerHealthVoice", "0"},
    {"CAASayTargetName", "1"},
    {"CAATargetHealthPercent", "2"},
    {"CAATargetDeathBehavior", "0"},
    {"CAATargetHealthVoice", "0"},
    {"CAAPartyHealthPercent", "0"},
    {"CAAPartyHealthVoice", "0"},
    {"CAAPartyHealthFrequency", "0"},
    {"CAAPlayerCastMode", "0"},
    {"CAAPlayerCastVoice", "0"},
    {"CAAPlayerCastMinTime", "1.5"},
    {"CAATargetCastMode", "0"},
    {"CAATargetCastVoice", "0"},
    {"CAATargetCastMinTime", "1.5"},
    {"CAAInterruptCast", "0"},
    {"CAAInterruptCastSuccess", "0"},
    {"CAASayYourDebuffs", "1"},
    {"CAASayYourDebuffsFormat", "0"},
    {"CAASayYourDebuffsVoice", "0"},
    {"CAASayYourDebuffsMinDuration", "1.5"},
    {"CAADebuffSelfAlert", "0"},

    -- Untertitel
    {"movieSubtitle", "0"},

    -- Allgemein
    {"enableMovePad", "0"},
    {"overrideScreenFlash", "0"},
    {"cursorSizePreferred", "2"},

    -- Farben
    {"colorblindMode", "0"},
    {"colorblindSimulator", "0"},
    {"colorblindWeaknessFactor", "0.5"},

    -- Grafik
    {"LowLatencyMode", "0"},
    {"textureFilteringMode", "5"},
    {"vrsValar", "0"},
    {"Contrast", "50"},
    {"Brightness", "50"},
    {"Gamma", "1"},
    {"bloomUserMult", "1"},

    -- Voreinstellung
    {"combinedBags", "1"},
    {"questPOI", "1"},
    -- The Forever chat option owns showToastWindow across preset imports.

    -- Audio
    {"Sound_EnableAllSound", "1"},
    {"Sound_MasterVolume", "0.65000003576279"},
    {"Sound_MusicVolume", "0.15000000596046"},
    {"Sound_SFXVolume", "0.40000000596046"},
    {"Sound_AmbienceVolume", "0.60000002384186"},
    {"Sound_DialogVolume", "1"},
    {"Sound_EnableMusic", "0"},
    {"Sound_ZoneMusicNoDelay", "1"},
    {"Sound_EnableSFX", "1"},
    {"Sound_EnablePetSounds", "1"},
    {"Sound_EnableEmoteSounds", "1"},
    {"Sound_EnableGameplaySFX", "1"},
    {"Sound_GameplaySFX", "1"},
    {"Sound_EnableDialog", "1"},
    {"Sound_EnableErrorSpeech", "0"},
    {"Sound_EnableAmbience", "1"},
    {"Sound_EnableSoundWhenGameIsInBG", "1"},
    {"Sound_EnableReverb", "1"},
    {"Sound_EnablePositionalLowPassFilter", "1"},
    {"Sound_NumChannels", "64"},
    {"Sound_MaxCacheSizeInBytes", "134217728"},
    {"Sound_EnableEncounterWarningsSounds", "1"},
    {"Sound_EncounterWarningsVolume", "1"},
    {"voiceProvider", "0"},
    {"voiceUseDiscordSettings", "0"},

    -- Netzwerk
    {"advancedCombatLogging", "0"},
    {"disableServerNagle", "1"},
    {"useIPv6", "0"},

    -- Weitere Optionen
    {"showQuestLevel", "1"},
}

-- WoW reports numbers in its own format (0.650000); compare those numerically.
local function matches(current, wanted)
    if current == wanted then return true end
    local actual, expected = tonumber(current), tonumber(wanted)
    if not actual or not expected then return false end
    return actual == expected or (expected % 1 ~= 0 and math.abs(actual - expected) < 0.000001)
end

-- Returns how many options have the wanted value now, and how many there are.
local function applyPreset()
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local applied = 0
    for _, entry in ipairs(preset) do
        local name, wanted = entry[1], NRF.PresetValue(uiDB, entry[1], entry[2])
        local ok, confirmed = pcall(function()
            local current = get(name)
            if not UI.Public(current) or type(current) ~= "string" then return false end
            if matches(current, wanted) then return true end
            set(name, wanted)
            current = get(name)
            return UI.Public(current) and matches(current, wanted)
        end)
        if ok and confirmed then applied = applied + 1 end
    end
    return applied, #preset
end

-- What Forever adds to the guided setup (Shared/Modules/SetupSteps.lua).
local client = {style = NRF.NativeMenu(UI.Style), title = L["NoRushFlow einrichten"], acknowledge = acknowledge}
function client.store()
    local character = UI.GetCharacterSettings()
    if type(character.setup) ~= "table" then character.setup = {} end
    return character.setup
end
function client.wanted() return uiDB.enabled ~= false and UI.GetCharacterSettings().welcomeVersion == nil end
-- Opened by the player: the layout is replaced. Offered to a new character: it takes the one the account already has.
function client.opened(force) manualSetup = force end
function client.layoutRows(rows)
    if not UI.IsSupportedDisplay(UI.GetDisplayInfo()) then
        rows[#rows+1] = {"warn", (L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]:gsub("^%s+", ""))}
    elseif UI.ReuseSetupLayout() then
        rows[#rows+1] = {"text", tr("Das Konto ist schon eingerichtet. Dieser Charakter übernimmt das Layout NoRushFlow, eigene Änderungen daran bleiben.",
            "The account is already set up. This character takes the NoRushFlow layout, your own changes to it stay.")}
    else
        rows[#rows+1] = {"text", tr("Baut das Layout NoRushFlow passend zu deinem Bildschirm auf.", "Builds the NoRushFlow layout to fit your screen.")}
        rows[#rows+1] = {"warn", tr("Eigene Änderungen an diesem Layout werden ersetzt, andere Layouts bleiben.", "Your own changes to this layout are replaced, other layouts stay.")}
        rows[#rows+1] = {"dot", tr("Das bisherige Layout wird vorher gesichert.", "The present layout is backed up first.")}
    end
end
function client.layout(finish, withPreset)
    UI.ApplySetupLayout(function(ok, why)
        if not ok then
            if InCombatLockdown() then return finish(nil) end -- again after the fight
            return finish(false, {why = why})
        end
        local result = {}
        if withPreset then result.preset, result.of = applyPreset() end
        UI.UseCooldownLayout()
        finish(true, result)
    end)
end
function client.layoutBack()
    return UI.LayoutBackupCount() > 0 and tr("Vorheriges Layout zurückholen: /nrf ui layout zurück", "Restore the previous layout: /nrf ui layout back") or nil
end
function client.reload()
    if not InCombatLockdown() then ReloadUI() end
end
if NRF.SetupSteps then NRF.SetupSteps.client = client end
function UI.ShowWelcome(force)
    if NRF.SetupSteps then UI.welcome = NRF.SetupSteps.Show(client, force) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then C_Timer.After(0, function() UI.ShowWelcome() end) else UI.ShowWelcome() end
end)
end)
