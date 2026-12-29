# NoRushFlow · AoE-Prüfung für F und G (zentrale #52, 25.12.2026)

Ziel: F bleibt Einzelziel, G wird Fläche, sobald passende Fähigkeiten gelernt sind. Ohne geprüfte Vorlage bleibt G leer.
Quelle der IDs: `tests/data/tartarus-abilities.tsv` (DB2 12.1.7.71535 und 1.60.1.71542). `tests/test_aoe_audit.lua` prüft
für jede Zeile, dass der Zauber zu dieser Spezialisierung gehört, dass die Liste vollständig ist und dass „in F“ stimmt. Die Wirkung im Spiel ist
damit nicht geprüft, „fehlt in den Zauberdaten“ heißt nicht, dass es den Zauber im Spiel nicht gibt.

- **G umgesetzt:** eigene Flächenfolge, Vorlage in `NRFRotationPresets.lua` des Clients (`areaPresets`). Reihenfolge in Retail nach den
  Guides zu 12.1.7 (method.gg, Wildheit, Furor und Verstärkung auch icy-veins.com), in Forever nur Zauber ohne Haltungs- oder Gestaltwechsel.
- **in F:** Flächenzauber sind schon Teil der F-Folge, eine getrennte G-Folge gibt es nicht.
- **offen:** passende Zauber sind bekannt, eine Folge für G fehlt.
- **Lücke:** die Zauberdaten reichen für eine sinnvolle Folge nicht aus.

Selbst gespeicherte Folgen mit „[AoE]“ im Namen landen in beiden Clients weiter auf G.

## Retail

| Klasse | Spec | Name | Zauber-IDs | Stand | Hinweis |
|---|---|---|---|---|---|
| WARRIOR | 71 | Waffen | 1680 6343 227847 260708 | offen | die Guides zu 12.1.7 nennen keine eigene Flächenliste |
| WARRIOR | 72 | Furor | 190411 385059 | G umgesetzt | Wirbelwind zuerst, dann Toben und die normalen Schläge |
| WARRIOR | 73 | Schutz | 6343 6572 | offen | Donnerknall steckt schon in F, die Guides zu 12.1.7 nennen keine eigene Flächenliste |
| PALADIN | 65 | Heilig | 26573 415091 | offen | nur Nahbereich |
| PALADIN | 66 | Schutz | 26573 204019 375576 | in F | Weihe, Hammer und Himmlischer Glockenschlag stecken schon in F |
| PALADIN | 70 | Vergeltung | 53385 375576 | G umgesetzt | wie F, Göttlicher Sturm als einziger Verbraucher |
| HUNTER | 253 | Tierherrschaft | - | Lücke | Mehrfachschuss fehlt in den Zauberdaten |
| HUNTER | 254 | Treffsicherheit | 257620 257044 | G umgesetzt | Mehrfachschuss vor Schnellfeuer und Gezieltem Schuss |
| HUNTER | 255 | Überleben | 259495 1261193 | in F | Lauffeuerbombe steckt schon in F |
| ROGUE | 259 | Meucheln | 51723 | G umgesetzt | Dolchfächer als Aufbau, Vergiften als Abschluss, Blutroter Sturm fehlt in den Zauberdaten |
| ROGUE | 260 | Gesetzlosigkeit | 13877 | G umgesetzt | Klingenwirbel plus normale Folge |
| ROGUE | 261 | Täuschung | 280719 | Lücke | Shurikensturm fehlt in den Zauberdaten |
| PRIEST | 256 | Disziplin | - | Lücke | kein Flächenschaden in den Zauberdaten |
| PRIEST | 257 | Heilig | - | Lücke | kein Flächenschaden in den Zauberdaten |
| PRIEST | 258 | Schatten | - | Lücke | kein eigener Flächenzauber in den Zauberdaten, der Assistent in F reagiert selbst |
| DEATHKNIGHT | 250 | Blut | 50842 | in F | Siedendes Blut steckt schon in F, Tod und Verfall bleibt von Hand |
| DEATHKNIGHT | 251 | Frost | 49184 279302 | in F | Heulende Böe steckt schon in F, Frostsense fehlt in den Zauberdaten |
| DEATHKNIGHT | 252 | Unheilig | 43265 | Lücke | Flächen-Verbraucher fehlt in den Zauberdaten |
| SHAMAN | 262 | Elementar | 188443 | G umgesetzt | Kettenblitzschlag und Elementarschlag, Erdbeben fehlt in den Zauberdaten |
| SHAMAN | 263 | Verstärkung | 187874 188443 | G umgesetzt | Schmetternde Blitze zuerst, Kettenblitzschlag als Verbraucher |
| SHAMAN | 264 | Wiederherstellung | 188443 | offen | Kettenblitzschlag, G ist dort oft für Heilung belegt |
| MAGE | 62 | Arkan | 1449 44425 | Lücke | die Guides setzen auf Arkane Kugel, sie fehlt in den Zauberdaten |
| MAGE | 63 | Feuer | 153561 | Lücke | Flammenstoß fehlt in den Zauberdaten, Meteor allein trägt keine Folge |
| MAGE | 64 | Frost | 190356 84714 | G umgesetzt | Blizzard am Mauszeiger, mit dem Zieltalent am Ziel |
| WARLOCK | 265 | Gebrechen | - | Lücke | Saat der Verderbnis fehlt in den Zauberdaten |
| WARLOCK | 266 | Dämonologie | 105174 | in F | Hand von Gul'dan steckt schon in F |
| WARLOCK | 267 | Zerstörung | 1122 | Lücke | Feuerregen fehlt in den Zauberdaten |
| MONK | 268 | Braumeister | 322729 121253 115181 | G umgesetzt | Fasshieb, Feuerodem, Blackout-Tritt, Wirbelnder Kranichtritt |
| MONK | 269 | Windläufer | 101546 113656 392983 | G umgesetzt | Furorfäuste, Schlag des Windfürsten, Wirbelnder Kranichtritt |
| MONK | 270 | Nebelwirker | 101546 | offen | G ist dort oft für Heilung belegt |
| DRUID | 102 | Gleichgewicht | 194153 93402 | offen | Sternenfeuer steckt schon in F, Sternenregen fehlt in den Zauberdaten |
| DRUID | 103 | Wildheit | 213764 1243807 | G umgesetzt | Prankenhieb, dann Urtümlicher Zorn oder Wilder Biss |
| DRUID | 104 | Wächter | 77758 213764 | offen | Hauen steckt schon in F, G ist mit der Zauberfolge belegt |
| DRUID | 105 | Wiederherstellung | 93402 | Lücke | Prankenhieb bräuchte einen Gestaltwechsel |
| DEMONHUNTER | 577 | Verwüstung | 188499 198013 | in F | Klingentanz und Augenstrahl stecken schon in F |
| DEMONHUNTER | 581 | Rachsucht | 247454 258920 204596 | in F | Flächenfolge steckt schon in F |
| DEMONHUNTER | 1480 | Verschlinger | 473728 | in F | Leerenstrahl steckt schon in F |
| EVOKER | 1467 | Verheerung | 357208 362969 | offen | Feueratem steckt schon in F, Scheiterhaufen fehlt in den Zauberdaten |
| EVOKER | 1468 | Bewahrung | 357208 | offen | G ist dort oft für Heilung belegt |
| EVOKER | 1473 | Verstärkung | 396286 395160 | in F | Eruption und Umwälzung stecken schon in F |

## Forever

| Klasse | Spec | Name | Zauber-IDs | Stand | Hinweis |
|---|---|---|---|---|---|
| WARRIOR | 1 | Waffen | 6343 845 12292 | offen | Wirbelwind bräuchte einen Haltungswechsel |
| WARRIOR | 2 | Furor | 845 1680 6343 | offen | Donnerknall und Wirbelwind verlangen verschiedene Haltungen |
| WARRIOR | 3 | Schutz | 6343 845 | offen | Haltung für Donnerknall im Spiel prüfen |
| PALADIN | 1 | Heilig | 26573 407632 | offen | Weihe ab 20, hoher Manaverbrauch |
| PALADIN | 2 | Schutz | 26573 | in F | Weihe steckt schon in F, Hammer der Rechtschaffenen ab 40 fehlt dort |
| PALADIN | 3 | Vergeltung | 26573 407632 | offen | Weihe ab 20, hoher Manaverbrauch |
| HUNTER | 1 | Tierherrschaft | 2643 | offen | einziger Flächenangriff, liegt bewusst auf einer eigenen Taste (gemeinsame Abklingzeit mit Gezieltem Schuss) |
| HUNTER | 2 | Treffsicherheit | 2643 | offen | einziger Flächenangriff, liegt bewusst auf einer eigenen Taste (gemeinsame Abklingzeit mit Gezieltem Schuss) |
| HUNTER | 3 | Überleben | 2643 | offen | einziger Flächenangriff, liegt bewusst auf einer eigenen Taste (gemeinsame Abklingzeit mit Gezieltem Schuss) |
| ROGUE | 1 | Meucheln | - | Lücke | kein Flächenangriff gelernt, G bleibt leer |
| ROGUE | 2 | Kampf | 13877 | G umgesetzt | Klingenwirbel plus normale Folge |
| ROGUE | 3 | Täuschung | - | Lücke | kein Flächenangriff gelernt, G bleibt leer |
| PRIEST | 1 | Disziplin | - | Lücke | Heilige Nova fehlt in den Zauberdaten |
| PRIEST | 2 | Heilig | - | Lücke | Heilige Nova fehlt in den Zauberdaten |
| PRIEST | 3 | Schatten | - | Lücke | kein Flächenangriff in den Zauberdaten |
| SHAMAN | 1 | Elementar | 421 | G umgesetzt | Kettenblitzschlag ab 32, dazwischen Blitzschlag |
| SHAMAN | 2 | Verstärkung | 421 | offen | Nahkämpfer, Kettenblitzschlag unterbricht die Schläge |
| SHAMAN | 3 | Wiederherstellung | 421 | G umgesetzt | Kettenblitzschlag ab 32, dazwischen Blitzschlag |
| MAGE | 1 | Arkan | 1449 120 | G umgesetzt | Arkane Explosion ab 14, Kältekegel ab 26 |
| MAGE | 2 | Feuer | 1449 11113 120 | G umgesetzt | Arkane Explosion ab 14, Druckwelle, Kältekegel, Flammenstoß fehlt in den Zauberdaten |
| MAGE | 3 | Frost | 1449 120 | G umgesetzt | Arkane Explosion ab 14, Kältekegel ab 26, Blizzard fehlt in den Zauberdaten |
| WARLOCK | 1 | Gebrechen | - | Lücke | Feuerregen und Höllenfeuer fehlen in den Zauberdaten |
| WARLOCK | 2 | Dämonologie | - | Lücke | Feuerregen und Höllenfeuer fehlen in den Zauberdaten |
| WARLOCK | 3 | Zerstörung | - | Lücke | Feuerregen und Höllenfeuer fehlen in den Zauberdaten |
| DRUID | 1 | Gleichgewicht | 779 | offen | Prankenhieb nur als Bär, Hurrikan fehlt in den Zauberdaten |
| DRUID | 2 | Wilder Kampf | 779 | offen | Prankenhieb nur als Bär, F und G tragen Bären- und Zauberfolge |
| DRUID | 3 | Wiederherstellung | 779 | offen | Prankenhieb nur als Bär |
