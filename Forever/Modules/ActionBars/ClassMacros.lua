local _, Project = ...
Project.Register("Forever", "NRF", function(_, NRF)
-- Decisions of 22.12.2026 (zentrale #10). kind: B ground, S self, Z target, P enemy focus, PF friendly focus,
-- MO enemy and FH friend under the mouse, MT mouse then target, H heal chain, TOT dead friend,
-- BF buff: friend under the mouse, friendly target, then self. was: kind of the text before that.
-- use: "replace" takes the place of the normal spell, "extra" only fills a free slot, "none" is no longer offered.
-- asked: buffs for one friend added for the keys of the grid (zentrale #80). On other keys they only come with the player's click.
-- plain: the saved record keeps the spell ID as its key. earlier: such a record exists with the text before the
-- target fallback. New lines go to the end of a class. The names behind the lines are reference only.
NRF.Bars.classVariants = {
    PALADIN = {
        {id=19740, kind="BF", was="FH", use="replace", prefix="NRFMight", earlier=true, auto=true}, -- Segen der Macht
        {id=635, kind="H", use="replace", prefix="NRFHoly"}, -- Heiliges Licht
        {id=19750, kind="H", use="replace", prefix="NRFFlash"}, -- Lichtblitz
        {id=1152, kind="FH", use="replace", prefix="NRFPurify"}, -- Läutern
        {id=4987, kind="FH", use="replace", prefix="NRFCleanse"}, -- Reinigung des Glaubens
        {id=1044, kind="BF", was="FH", use="replace", prefix="NRFFreedom"}, -- Segen der Freiheit
        {id=1022, kind="FH", use="replace", prefix="NRFProtect"}, -- Segen des Schutzes
        {id=20217, kind="BF", use="replace", prefix="NRFKings", asked=true}, -- Segen der Könige
        {id=19742, kind="BF", use="replace", prefix="NRFWisdom", asked=true}, -- Segen der Weisheit
    },
    HUNTER = {
        {id=19801, kind="MO", use="replace", prefix="NRFTranq"}, -- Einlullender Schuss
        {id=5116, kind="MO", use="replace", prefix="NRFConc"}, -- Erschütternder Schuss
        {id=1130, kind="MO", use="replace", prefix="NRFMark"}, -- Mal des Jägers
        {id=1510, kind="B", use="replace", prefix="NRFVolley", ranks={14294,14295}}, -- Salve
    },
    ROGUE = {
        {id=2094, kind="MO", use="replace", prefix="NRFBlind", earlier=true, auto=true, reagent=true}, -- Blenden
        {id=1766, kind="MO", use="none", prefix="NRFKick", plain=true}, -- Tritt
        {id=6770, kind="MO", use="replace", prefix="NRFSap", ranks={2070,11297}}, -- Kopfnuss
    },
    PRIEST = {
        {id=1243, kind="BF", was="FH", use="replace", prefix="NRFFort", earlier=true, auto=true}, -- Machtwort: Seelenstärke
        {id=2061, kind="H", use="replace", prefix="NRFFlash"}, -- Blitzheilung
        {id=2050, kind="H", use="replace", prefix="NRFLesser"}, -- Geringes Heilen
        {id=2060, kind="H", use="replace", prefix="NRFGreater"}, -- Große Heilung
        {id=2054, kind="H", use="replace", prefix="NRFMidHeal"}, -- Heilen
        {id=139, kind="FH", use="replace", prefix="NRFRenew"}, -- Erneuerung
        {id=528, kind="FH", use="replace", prefix="NRFDisease"}, -- Krankheit heilen
        {id=17, kind="FH", use="extra", prefix="NRFShield"}, -- Machtwort: Schild
        {id=527, kind="FH", use="replace", prefix="NRFDispel"}, -- Magiebannung
        {id=10060, kind="BF", was="FH", use="replace", prefix="NRFInfus"}, -- Seele der Macht
        {id=6346, kind="BF", use="replace", prefix="NRFFearWard", asked=true}, -- Furchtzauberschutz
        {id=976, kind="BF", use="replace", prefix="NRFShadow", asked=true}, -- Schattenschutz
        {id=14752, kind="BF", use="replace", prefix="NRFSpirit", asked=true}, -- Göttlicher Willen
    },
    SHAMAN = {
        {id=526, kind="FH", use="replace", prefix="NRFCure", earlier=true, auto=true}, -- Vergiftung heilen
        {id=370, kind="MO", use="replace", prefix="NRFPurge"}, -- Reinigen
        {id=8004, kind="H", use="replace", prefix="NRFLesser"}, -- Geringe Welle der Heilung
        {id=331, kind="H", use="replace", prefix="NRFHWave"}, -- Welle der Heilung
        {id=1064, kind="FH", use="replace", prefix="NRFChain"}, -- Kettenheilung
        {id=2870, kind="FH", use="replace", prefix="NRFDisease"}, -- Krankheit heilen
        {id=408521, kind="FH", use="replace", prefix="NRFRiptide"}, -- Springflut
        {id=546, kind="BF", use="replace", prefix="NRFWater", asked=true}, -- Wasserwandeln
    },
    MAGE = {
        {id=1459, kind="BF", was="FH", use="replace", prefix="NRFInt", earlier=true, auto=true, skipFirstLocale="ptBR"}, -- Arkane Intelligenz
        {id=475, kind="FH", use="replace", prefix="NRFCurse", earlier=true, auto=true}, -- Geringen Fluch aufheben
        {id=10, kind="B", use="replace", prefix="NRFBlizz", ranks={6141,8427,10185,10186,10187}}, -- Blizzard
        {id=2120, kind="B", use="replace", prefix="NRFFlame", ranks={2121,8422,8423,10215,10216}}, -- Flammenstoß
        {id=118, kind="MO", use="replace", prefix="NRFPoly"}, -- Verwandlung
        {id=604, kind="BF", use="replace", prefix="NRFDampen", asked=true}, -- Magie dämpfen
        {id=1008, kind="BF", use="replace", prefix="NRFAmplify", asked=true}, -- Magie verstärken
    },
    WARLOCK = {
        {id=5740, kind="B", use="replace", prefix="NRFRain", ranks={6219,11677,11678}}, -- Feuerregen
        {id=1714, kind="MO", use="replace", prefix="NRFTongues"}, -- Fluch der Sprachen
        {id=5782, kind="MO", use="replace", prefix="NRFFear"}, -- Furcht
        {id=710, kind="MO", use="replace", prefix="NRFBanish"}, -- Verbannen
        {id=5697, kind="BF", use="replace", prefix="NRFBreath", asked=true}, -- Unendlicher Atem
    },
    DRUID = {
        {id=1126, kind="BF", was="FH", use="replace", prefix="NRFMark", earlier=true, auto=true}, -- Mal der Wildnis
        {id=774, kind="FH", use="replace", prefix="NRFRejuv", earlier=true}, -- Verjüngung
        {id=5185, kind="H", use="replace", prefix="NRFTouch"}, -- Heilende Berührung
        {id=8936, kind="H", use="replace", prefix="NRFRegrow"}, -- Nachwachsen
        {id=29166, kind="BF", was="FH", use="replace", prefix="NRFInnerv"}, -- Anregen
        {id=2782, kind="FH", use="replace", prefix="NRFCurse"}, -- Fluch aufheben
        {id=16914, kind="B", use="replace", prefix="NRFHurric", ranks={17401,17402}}, -- Hurrikan
        {id=18562, kind="FH", use="replace", prefix="NRFSwift"}, -- Rasche Heilung
        {id=2637, kind="MO", use="replace", prefix="NRFHiber"}, -- Winterschlaf
        {id=467, kind="BF", use="replace", prefix="NRFThorns", asked=true}, -- Dornen
    },
}
end)
