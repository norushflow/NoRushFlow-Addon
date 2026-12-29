local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
-- Decisions of 22.12.2026 (zentrale #10). kind: B ground, S self, Z target, P enemy focus, PF friendly focus,
-- MO enemy and FH friend under the mouse, MT mouse then target, H heal chain, TOT dead friend,
-- BF friendly spell: friend under the mouse, friendly target, then self. was: kind of the text before that.
-- Rules by kind of spell (zentrale #77, 26.12.2026). A macro never does less than the plain spell with self cast:
--   heals, dispels, protection and buffs for one friend end on the player (H, BF). FH is only for spells the player cannot
--   be the target of (Intervene, Sacrifice) or that pick an ally on their own (Prescience).
--   buffs for the whole group (Mark of the Wild and so on) and buffs for oneself stay plain spells: any target gives the same.
--   control on one enemy: enemy under the mouse, then target (MO, MT). Ground spells: B or S. Nothing to aim at: plain spell.
-- use: "replace" takes the place of the normal spell, "extra" only fills a free slot, "none" is no longer offered.
-- asked: buffs for one friend added for the keys of the grid (zentrale #80). On other keys they only come with the player's click.
-- grid: on the keys of the grid only buffs for one friend become macros. That is kind BF, false takes a heal out,
-- true adds a buff the player cannot have (FH). Single target or group comes from the spell data of the client.
-- plain: the saved record keeps the spell ID as its key. earlier: such a record exists with the text before the
-- target fallback. New lines go to the end of a class. The names behind the lines are reference only.
NRF.Bars.classVariants = {
    WARRIOR = {
        {id=6544, kind="B", use="replace", prefix="NRFLeap", plain=true, hint="leap", shortcut={spec=71,role="other",key="SHIFT-7"}}, -- Heldenhafter Sprung
        {id=3411, kind="FH", use="replace", prefix="NRFInterv"}, -- Einschreiten
        {id=107570, kind="MO", use="extra", prefix="NRFBolt"}, -- Sturmblitz
    },
    PALADIN = {
        {id=1044, kind="BF", was="FH", use="replace", prefix="NRFFreedom", earlier=true, auto=true}, -- Segen der Freiheit
        {id=19750, kind="H", use="replace", prefix="NRFFlash"}, -- Lichtblitz
        {id=633, kind="BF", was="FH", use="replace", prefix="NRFHands", grid=false}, -- Handauflegung
        {id=82326, kind="BF", was="FH", use="replace", prefix="NRFHoly"}, -- Heiliges Licht
        {id=4987, kind="BF", was="FH", use="replace", prefix="NRFCleanse"}, -- Läuterung
        {id=6940, kind="FH", use="replace", prefix="NRFSacri"}, -- Segen der Aufopferung
        {id=1022, kind="BF", was="FH", use="replace", prefix="NRFProtect"}, -- Segen des Schutzes
        {id=213644, kind="BF", was="FH", use="replace", prefix="NRFToxins"}, -- Toxine läutern
        {id=96231, kind="MT", use="replace", prefix="NRFRebuke"}, -- Zurechtweisung
        {id=53563, kind="BF", use="replace", prefix="NRFBeacon", asked=true}, -- Flamme des Glaubens
        {id=156910, kind="BF", use="replace", prefix="NRFFaith", asked=true}, -- Glaubensflamme
        {id=200025, kind="BF", use="replace", prefix="NRFVirtue", asked=true}, -- Flamme der Tugend
        {id=204018, kind="BF", use="replace", prefix="NRFWarding", asked=true}, -- Segen des Zauberschutzes
    },
    HUNTER = {
        {id=19801, kind="MO", use="extra", prefix="NRFTranq", plain=true, auto=true}, -- Einlullender Schuss
        {id=19801, kind="Z", use="replace", prefix="NRFTgtTranq"}, -- Einlullender Schuss
        {id=109248, kind="B", use="replace", prefix="NRFBinding"}, -- Bindender Schuss
        {id=187650, kind="B", use="replace", prefix="NRFFreeze"}, -- Eiskältefalle
        {id=147362, kind="MT", use="extra", prefix="NRFCounter"}, -- Gegenschuss
        {id=34477, kind="PF", use="replace", prefix="NRFMisdir"}, -- Irreführung
        {id=187707, kind="MT", use="replace", prefix="NRFMuzzle"}, -- Maulkorb
        {id=260243, kind="B", use="replace", prefix="NRFVolley"}, -- Salve
        {id=187698, kind="B", use="replace", prefix="NRFTar"}, -- Teerfalle
        {id=53480, kind="BF", use="replace", prefix="NRFRoar", asked=true}, -- Gebrüll der Aufopferung
    },
    ROGUE = {
        {id=2094, kind="MO", use="replace", prefix="NRFBlind", earlier=true}, -- Blenden
        {id=195457, kind="B", use="replace", prefix="NRFHook"}, -- Greifhaken
        {id=57934, kind="PF", use="replace", prefix="NRFTricks"}, -- Schurkenhandel
    },
    PRIEST = {
        {id=528, kind="MO", use="replace", prefix="NRFDispel", earlier=true, auto=true}, -- Magiebannung
        {id=17, kind="BF", was="FH", use="replace", prefix="NRFShield", earlier=true}, -- Machtwort: Schild
        {id=2061, kind="H", use="replace", prefix="NRFFlash"}, -- Blitzheilung
        {id=121536, kind="S", use="replace", prefix="NRFFeather"}, -- Engelsfeder
        {id=33076, kind="BF", was="FH", use="replace", prefix="NRFMending"}, -- Gebet der Besserung
        {id=213634, kind="BF", was="FH", use="replace", prefix="NRFDisease"}, -- Krankheit läutern
        {id=527, kind="BF", was="FH", use="replace", prefix="NRFPurify"}, -- Läutern
        {id=62618, kind="B", use="replace", prefix="NRFBarrier"}, -- Machtwort: Barriere
        {id=32375, kind="B", use="replace", prefix="NRFMassDis"}, -- Massenbannung
        {id=33206, kind="BF", was="FH", use="replace", prefix="NRFSuppres"}, -- Schmerzunterdrückung
        {id=47788, kind="BF", was="FH", use="replace", prefix="NRFGuard"}, -- Schutzgeist
        {id=10060, kind="BF", was="FH", use="replace", prefix="NRFInfus"}, -- Seele der Macht
        {id=34861, kind="B", use="replace", prefix="NRFSanct"}, -- Segenswort: Heiligung
        {id=1706, kind="BF", use="replace", prefix="NRFLevit", asked=true}, -- Levitieren
    },
    DEATHKNIGHT = {
        {id=49576, kind="MO", use="extra", prefix="NRFGrip", plain=true}, -- Todesgriff
        {id=51052, kind="B", use="replace", prefix="NRFZone"}, -- Antimagisches Feld
        {id=43265, kind="S", use="replace", prefix="NRFDecay"}, -- Tod und Verfall
        {id=61999, kind="TOT", use="replace", prefix="NRFAlly"}, -- Verbündeten erwecken
    },
    SHAMAN = {
        {id=370, kind="MO", use="none", prefix="NRFPurge", plain=true}, -- Reinigen
        {id=57994, kind="MO", use="none", prefix="NRFWind", plain=true}, -- Windstoß
        {id=192058, kind="B", use="replace", prefix="NRFCapac"}, -- Totem der Energiespeicherung
        {id=378773, kind="MO", use="replace", prefix="NRFGrPurge"}, -- Großes Reinigen
        {id=8004, kind="H", use="replace", prefix="NRFSurge"}, -- Heilende Woge
        {id=77472, kind="H", use="replace", prefix="NRFHWave"}, -- Welle der Heilung
        {id=974, kind="PF", use="extra", prefix="NRFEarth"}, -- Erdschild
        {id=51886, kind="BF", was="FH", use="replace", prefix="NRFCleanse"}, -- Geistläuterung
        {id=77130, kind="BF", was="FH", use="replace", prefix="NRFSpirit"}, -- Geistreinigung
        {id=73920, kind="S", use="extra", prefix="NRFSelfRain"}, -- Heilender Regen
        {id=73920, kind="B", use="replace", prefix="NRFRain"}, -- Heilender Regen
        {id=1064, kind="BF", was="FH", use="replace", prefix="NRFChain"}, -- Kettenheilung
        {id=61295, kind="BF", was="FH", use="replace", prefix="NRFRiptide"}, -- Springflut
        {id=2484, kind="B", use="replace", prefix="NRFBind"}, -- Totem der Erdbindung
        {id=2484, kind="S", use="extra", prefix="NRFSelfBind"}, -- Totem der Erdbindung
        {id=98008, kind="B", use="replace", prefix="NRFLink"}, -- Totem der Geistverbindung
        {id=51485, kind="B", use="replace", prefix="NRFGrab"}, -- Totem des Erdgriffs
        {id=192077, kind="S", use="replace", prefix="NRFRush"}, -- Totem des Windsturms
        {id=51514, kind="MO", use="replace", prefix="NRFHex"}, -- Verhexen
        {id=444995, kind="B", use="replace", prefix="NRFTotRain"}, -- Wogendes Totem
        {id=546, kind="BF", use="replace", prefix="NRFWater", asked=true}, -- Wasserwandeln
    },
    MAGE = {
        {id=475, kind="BF", was="FH", use="replace", prefix="NRFCurse", earlier=true, auto=true}, -- Fluch aufheben
        {id=190356, kind="B", use="replace", prefix="NRFBlizz", twin=1248829}, -- Blizzard
        {id=2120, kind="B", use="replace", prefix="NRFFlame", twin=1254851}, -- Flammenstoß
        {id=153561, kind="B", use="replace", prefix="NRFMeteor"}, -- Meteor
        {id=113724, kind="B", use="replace", prefix="NRFFrostRng"}, -- Ring des Frosts
        {id=118, kind="MO", use="replace", prefix="NRFPoly"}, -- Verwandlung
        {id=30449, kind="MO", use="replace", prefix="NRFSteal"}, -- Zauberraub
        {id=130, kind="BF", use="replace", prefix="NRFSlowFall", asked=true}, -- Langsamer Fall
    },
    WARLOCK = {
        {id=5740, kind="B", use="replace", prefix="NRFRain", twin=1214467}, -- Feuerregen
        {id=5782, kind="MO", use="replace", prefix="NRFFear"}, -- Furcht
        {id=1122, kind="B", use="replace", prefix="NRFInfern"}, -- Höllenbestie beschwören
        {id=152108, kind="B", use="replace", prefix="NRFCata"}, -- Kataklysmus
        {id=30283, kind="B", use="replace", prefix="NRFFury"}, -- Schattenfuror
        {id=710, kind="MO", use="replace", prefix="NRFBanish"}, -- Verbannen
        {id=5697, kind="BF", use="replace", prefix="NRFBreath", asked=true}, -- Unendlicher Atem
    },
    MONK = {
        {id=116844, kind="B", use="replace", prefix="NRFRing", plain=true, auto=true}, -- Ring des Friedens
        {id=115078, kind="MO", use="extra", prefix="NRFPara", plain=true, auto=true}, -- Paralyse
        {id=115078, kind="Z", use="replace", prefix="NRFTgtPara"}, -- Paralyse
        {id=115078, kind="P", use="extra", prefix="NRFFocPara"}, -- Paralyse
        {id=116670, kind="H", use="replace", prefix="NRFVivify"}, -- Beleben
        {id=124682, kind="BF", was="FH", use="replace", prefix="NRFEnvelop"}, -- Einhüllender Nebel
        {id=115450, kind="BF", was="FH", use="replace", prefix="NRFDetox", twin=218164}, -- Entgiftung
        {id=115151, kind="BF", was="FH", use="replace", prefix="NRFRenew"}, -- Erneuernder Nebel
        {id=116849, kind="BF", was="FH", use="replace", prefix="NRFCocoon"}, -- Lebenskokon
        {id=116705, kind="P", use="extra", prefix="NRFFocKick"}, -- Speerhandstoß
        {id=115313, kind="B", use="replace", prefix="NRFJade"}, -- Statue der Jadeschlange beschwören
        {id=115315, kind="B", use="replace", prefix="NRFBlackOx"}, -- Statue des Schwarzen Ochsen beschwören
        {id=116841, kind="BF", use="replace", prefix="NRFLust", asked=true}, -- Tigerrausch
    },
    DRUID = {
        {id=8936, kind="H", use="replace", prefix="NRFRegrow"}, -- Nachwachsen
        {id=29166, kind="BF", was="FH", use="replace", prefix="NRFInnerv"}, -- Anregen
        {id=2908, kind="MO", use="replace", prefix="NRFSoothe"}, -- Besänftigen
        {id=33763, kind="BF", was="FH", use="replace", prefix="NRFBloom"}, -- Blühendes Leben
        {id=102342, kind="BF", was="FH", use="replace", prefix="NRFBark"}, -- Eisenborke
        {id=145205, kind="B", use="replace", prefix="NRFShroom"}, -- Erblühen
        {id=88423, kind="BF", was="FH", use="replace", prefix="NRFCure"}, -- Heilung der Natur
        {id=205636, kind="B", use="replace", prefix="NRFTreants"}, -- Naturgewalt
        {id=78675, kind="MT", use="extra", prefix="NRFBeam"}, -- Sonnenstrahl
        {id=102793, kind="B", use="replace", prefix="NRFVortex"}, -- Ursols Vortex
        {id=2782, kind="BF", was="FH", use="replace", prefix="NRFCorrupt"}, -- Verderbnis entfernen
        {id=774, kind="BF", was="FH", use="replace", prefix="NRFRejuv"}, -- Verjüngung
        {id=20484, kind="TOT", use="replace", prefix="NRFRebirth"}, -- Wiedergeburt
        {id=339, kind="MO", use="replace", prefix="NRFRoots"}, -- Wucherwurzeln
        {id=474750, kind="FH", use="replace", prefix="NRFSymbio", asked=true, grid=true}, -- Symbiotische Beziehung
    },
    DEMONHUNTER = {
        {id=217832, kind="MO", use="replace", prefix="NRFPrison", earlier=true, auto=true}, -- Einkerkern
        {id=185245, kind="MO", use="extra", prefix="NRFTorment", spec=581}, -- Folter
        {id=189110, kind="B", use="replace", prefix="NRFStrike"}, -- Infernoeinschlag
        {id=278326, kind="MO", use="replace", prefix="NRFConsume"}, -- Magie aufzehren
        {id=191427, kind="S", use="replace", prefix="NRFMeta", spec=577}, -- Metamorphose
        {id=204596, kind="B", use="replace", prefix="NRFFlame"}, -- Zeichen der Flamme
        {id=202137, kind="B", use="replace", prefix="NRFSilence"}, -- Zeichen der Stille
        {id=207684, kind="B", use="replace", prefix="NRFMisery"}, -- Zeichen des Elends
    },
    EVOKER = {
        {id=365585, kind="BF", was="FH", use="replace", prefix="NRFExpunge"}, -- Entgiften
        {id=361469, kind="H", use="replace", prefix="NRFLiving"}, -- Lebende Flamme
        {id=360823, kind="BF", was="FH", use="replace", prefix="NRFNatural"}, -- Naturalisieren
        {id=360995, kind="BF", was="FH", use="replace", prefix="NRFEmbrace"}, -- Tiefgrüne Umarmung
        {id=366155, kind="BF", was="FH", use="replace", prefix="NRFRevers"}, -- Umkehrung
        {id=409311, kind="FH", use="replace", prefix="NRFPresci"}, -- Voraussicht
        {id=357170, kind="BF", use="replace", prefix="NRFDilation", asked=true}, -- Zeitdilatation
        {id=360827, kind="BF", use="replace", prefix="NRFScales", asked=true}, -- Blasenbildende Schuppen
        {id=412710, kind="BF", use="replace", prefix="NRFTimeless", asked=true}, -- Zeitlosigkeit
        {id=369459, kind="FH", use="replace", prefix="NRFSource", asked=true, grid=true}, -- Quelle der Magie
    },
}
end)
