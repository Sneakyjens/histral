# E-1 · Regeln für den Winter-Prototyp

Stand 24.12.2026. **Vom Entwickler am 24.12.2026 freigegeben**, noch kein Code. Grundlage: [Endgame-Vorlage](e1-endgame.md), Richtung A „Jahre des Tals“. Alle Mengen sind aus den heutigen Preisen und Takten gerechnet und noch nicht gespielt.

## Was gebaut wird und warum

Ein einziger Winter. Das Dorf legt gemeinsam einen Wintervorrat an, drei kalte Nächte zehren davon, und danach sieht man dem Dorf für immer an, wie es ausging. Der Prototyp prüft, ob Leute dafür wiederkommen.

## Ablauf

| Abschnitt | Dauer | Was geschieht |
|---|---|---|
| Ankündigung | Beginn | Elda, Mira und Bram sprechen vom Winter. Der Vorrat steht am Brunnen, neben einem alten Baum. |
| Vorbereitung | 6 Spieltage, 72 min | Jeder legt mit E einzelne Stücke hinein, wie beim Kornspeicher. |
| Winter | 3 Nächte, 36 min | Jede Nacht verbraucht einen Teil. Nachliefern geht bis zuletzt. |
| Abschluss | sofort | Bleibende Spur, Chronikseite, Ausblick auf das nächste Jahr. |

**Zeitmaß:** Die Winteruhr läuft nur, wenn mindestens ein Spieler im Tal ist. Die übrige Welt läuft weiter wie bisher. So verschläft niemand den Winter.

**Start:** von Hand durch den Entwickler, nicht automatisch.

## Bedarf

Es zählt, wer bei der Ankündigung im Tal ist (n, gerechnet wird mit höchstens 8). Der Bedarf steigt danach nie. Wer später kommt, ist reine Hilfe. Ist jemand länger als einen Spieltag weg, sinkt er entsprechend.

- **Holz:** 3 je Person, eines je Nacht
- **Brot:** 3 je Person, eines je Nacht
- **Decken:** eine für je zwei Personen, aufgerundet. Sie werden nicht verbraucht.
- **Geändert am 24.12.2026, vom Entwickler freigegeben:** eine Decke für je **vier** Personen. Zu acht scheiterten fleißige Bots sonst immer. Die Tabelle unten zeigt noch den alten Bedarf, die neuen Zahlen stehen im [Bericht zu W-1](w1-winter.md).

| Personen | Holz | Brot | Decken | Kosten in Münzen | Startmünzen zusammen |
|---|---|---|---|---|---|
| 1 | 3 | 3 | 1 | 18 bis 19 | 10 |
| 2 | 6 | 6 | 1 | 24 bis 27 | 20 |
| 3 | 9 | 9 | 2 | 42 bis 46 | 30 |
| 4 | 12 | 12 | 2 | 48 bis 54 | 40 |
| 5 | 15 | 15 | 3 | 66 bis 73 | 50 |
| 8 | 24 | 24 | 4 | 96 bis 108 | 80 |

- **So gerechnet:** Decke 3 Wolle zu 4 Münzen. Brot selbst gebacken (Korn 2 Münzen, dazu ein Holz) oder zur Hälfte gekauft (3 Münzen). Holz sammelt man umsonst. Fürs Backen kommt je selbst gebackenem Brot ein Holz hinzu.
- **Das Fehlende** müssen Neulinge verdienen, zu viert 8 bis 14 Münzen. Ein Wolf bringt 3. Wer schon länger spielt, hat meist mehr und webt günstiger.
- **Stolperstelle:** Backen geht nur, wenn auf Eldas Regal Platz ist. Ist es voll, muss man erst ein Brot kaufen.

## Ausgang

Eine Nacht ist überstanden, wenn für jede gezählte Person ein Holz und ein Brot da sind und keine Decke fehlt. **Der Winter gelingt mit zwei von drei Nächten.** Ein Fehler wird also verziehen.

| | Gelungen | Harter Winter |
|---|---|---|
| Bleibende Spur | Der alte Baum steht, die Namen der Helfer sind eingeritzt. | Der Baum wurde verheizt. Ein Stumpf bleibt, daneben wächst ein Setzling. |
| Dorf | Die drei danken allen, die mindestens drei Stücke gaben (Wertschätzung +4). | Eldas Brotregal ist leer, ihre Kasse um 12 Münzen leichter. Das erholt sich von selbst. |
| Spieler | Niemand bekommt stärkere Werte. | Niemand verliert Besitz, Ruf oder Können. |

Texte im Spiel (Entwurf):

- „Winter is six days off. Bring wood, bread and blankets to the old tree.“
- „The second night was cold. There was not enough bread.“
- „The First Winter. The old tree still stands, and it carries your names.“
- „The First Winter. We burned the old tree to see the morning. A sapling grows beside it.“

## Gegen die bekannten Fehler

- **Pflichtgefühl:** kein Tagesziel, kein Abzug fürs Fehlen. Nur der gemeinsame Stand ist zu sehen.
- **Einer macht alles:** Die Namen stehen in der Reihenfolge der ersten Gabe, ohne Zahlen. Heute sortiert das Spiel bei Vorhaben nach der größten Menge, das passt hier nicht.
- **Wer den Winter verpasst,** findet Baum oder Stumpf vor und kann die Bewohner danach fragen. Die Chronik erzählt den Verlauf.
- **Leerlauf danach:** Die Bewohner nennen sofort eine offene Frage für das nächste Jahr, ohne dass der Prototyp sie schon einlöst.

## Hinweise für den Bau

- Eigene Datei für die Regeln und eigene Daten, nach dem Muster von `projects.gd` und `projects.json`. Nicht in `Projects` einbauen, dort hängt am Fertigstellen ein Lager.
- Der Server entscheidet alles. Das Sprachmodell erhält den Stand nur als Text.
- Neuer Teil im Weltzustand: Winteruhr, Bedarf, Gaben, Nächte, Ausgang. Alte Spielstände laden ohne Winter. Das Netzprotokoll steigt um eins.
- **Test ohne Modell:** Bedarf für 1 bis 8 Personen, Uhr steht im leeren Tal, beide Ausgänge, Nachliefern im Winter, Speichern mitten in der Nacht, später Beitritt, alter Spielstand.
- **Nachspielen vor dem Menschentest:** Bots mit Startmünzen für 1, 2, 4 und 8 Personen. Schaffen fleißige Bots es nicht, sinkt der Bedarf.
- **Bewusst nicht dabei:** Schnee, vier Jahreszeiten, Stonefold, neue Figuren, Ämter, besondere Gegner.
- **Aufwand:** weiter 2 bis 3 Wochen bei 15 Stunden, grob geschätzt.

## Test mit Menschen

Drei bis fünf Leute, die das Dorf schon kennen, zwei Stunden an einem Abend. Vorher steht fest, was zählt:

- **Weiterbauen:** Mindestens die Hälfte kommt in den sieben Tagen danach ohne Aufforderung zurück, und die meisten erzählen eine Folge ihres Winters richtig nach.
- **Umdenken:** Jemand nennt das Sammeln „Arbeit“, eine Person liefert mehr als die Hälfte, oder niemand fragt nach dem nächsten Jahr.
