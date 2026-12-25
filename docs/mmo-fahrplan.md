# Histral · Fahrplan zum Online-Rollenspiel

Stand 24. Dezember 2026. Vom Entwickler beauftragt. Dieser Plan legt ab jetzt die Reihenfolge fest. [Studio-Plan](studio-plan.md) und [lebendige Welt](lebendige-welt.md) bleiben Maßstab für Qualität und Ton.

## Was Histral online sein soll

**Abgegrenzte Täler, die dauerhaft laufen und sich an jeden erinnern.** Jedes Tal ist ein eigener Raum mit eigener Geschichte und festem Kreis an Spielern, nicht eine Karte für Tausende (Vorschlag des Entwicklers vom 23.12.2026). Was ein Spieler sagt oder tut, erreicht andere Spieler über die Bewohner. Das unterscheidet Histral von großen MMORPGs, die mehr Inhalt haben.

| Ziel | Wert | Warum |
|---|---|---|
| Spieler gleichzeitig je Tal | 16, höchstens 32 | Man kennt sich, Taten fallen auf, und die KI kommt mit |
| Weitere Spieler | eigenes Tal mit eigenem Spielstand | Wachstum durch mehr Täler statt durch vollere. Täler sind nicht verbunden, Charaktere bleiben in ihrem Tal |
| Dauer der Welt | läuft weiter, wenn niemand da ist | Ohne das ist es gewöhnliches Koop |

Nicht geplant sind tausend Spieler am selben Ort, eine zusammenhängende Welt über mehrere Server, Echtgeldhandel und zufällig erzeugte Füllaufträge.

## Stufen

Jede Stufe endet spielbar. Eine Stufe gilt erst als fertig, wenn die Abnahme mit Zahlen belegt ist.

| Stufe | Inhalt | Abnahme |
|---|---|---|
| **M1 · Dauerhafte Welt** | Eigener Server ohne mitspielenden Host. Charakter mit Schlüssel statt Passwort. Ort, Leben, Beutel und Beziehungen bleiben beim Trennen und nach einem Serverneustart erhalten. Sicherungen. | Trennen, Server neu starten, wieder beitreten: gleicher Charakter, gleicher Stand |
| **M2 · Viele Spieler** | Nur Änderungen übertragen. Nur Spieler in der Nähe senden. Der Server prüft Bewegung und Reichweite. Private Daten bleiben privat. | 16 Bots, Datenmenge je Spieler gemessen, Schummelversuche scheitern |
| **M3 · Miteinander** | Chat in der Nähe und im Tal, Stummschalten, Gruppen, sicherer Tausch, Freundesliste. | Zwei Fremde finden sich, verabreden sich und tauschen ohne Betrugslücke |
| **M4 · Charakter** | Fertigkeiten wachsen durch Tun: Backen, Weben, Kämpfen, Heilen, Erkunden. Ruf je Dorf. Keine Klassenwahl am Anfang. | Zwei Charaktere sind nach zwei Stunden spürbar verschieden |
| **M5 · Mehr Welt** | Zweites Dorf im selben Tal mit eigenen Bewohnern, Weg dazwischen, Gerüchte wandern zwischen den Dörfern. Gemeinsame Vorhaben wie Brücke und Kornspeicher. | Eine Lüge aus Dorf 1 hat eine Folge in Dorf 2 |
| **M6 · Gemeinsame Gefahren** | Gegner mit Rudelverhalten, Orte für Gruppen, Rollen aus Fertigkeiten und Ausrüstung. | Eine Gruppe schafft, was allein nicht geht |
| **M7 · KI für viele** | Warteschlange mit Vorrang, mehrere Gespräche gleichzeitig, Grenzen je Spieler, Kosten je Spielstunde. | 16 Spieler, 4 gleichzeitig im Gespräch, Antwort im Median unter 2 s |
| **M8 · Betrieb** | Verschlüsselte Verbindung, Meldungen und Sperren, Datenschutz, Patchen, Überwachung, Linux-Server. | Einwöchiger geschlossener Test ohne Datenverlust |
| **M9 · Veröffentlichung** | Geschlossene Beta, dann Early Access. | Entscheidung nach echten Zahlen aus M8 |

## Stand der Umsetzung

| Stufe | Stand 24.12.2026 |
|---|---|
| M1 | Gebaut. Abnahme mit Bots bestanden: Server hart beendet, neu gestartet, Charakter am selben Ort, Elda erinnert sich |
| M2 | Gebaut. 16 Bots auf einem PC: 4,5 KB/s je Spieler, Rechenzeit des Servers je Schritt unter 5 ms ohne KI. 32 Bots: 9,5 KB/s je Spieler, längster Aussetzer 32 ms. Mit echten Rechnern und Leitungen nicht geprüft |
| M3 | Chat, Stummschalten, sicherer Tausch und Gruppen bis 5 gebaut, Betrugsversuche der Bots scheitern. Offen: Freundesliste, Abnahme mit zwei echten Personen |
| M4 | Gebaut: fünf Fertigkeiten, Ruf im Dorf, Versorgen mit Kräutern, Decken weben. Nachgespielt über zwei Stunden Spielzeit: Handwerker mit Backen und Weben auf Stufe 4 von 5, Wanderer mit Kämpfen und Erkunden auf Stufe 2. Abnahme mit echten Personen offen |
| M5 | Gebaut: Kornspeicher und Wachfeuer als gemeinsame Vorhaben. Nachgespielt: Der Speicher senkt die Zeit ohne Brot und Korn im Gasthaus auf ein Drittel, das Feuer halbiert den Wolfsdruck. Stonefold im Südwesten hat zwei Bewohnerinnen. Tess bringt täglich Käse ins Dorf und Korn sowie Gerüchte zurück. Nachgespielt: Eine Lüge über Bram im Dorf beendet den Kornhandel, Hazel geht das Korn aus |
| M6 | Erster Teil gebaut: Wolfsrudel mit Leitwolf, Heulen und Bau. Nachgespielt mit einfachen Spielerfiguren: Gegen das Rudel, mit dem neue Welten beginnen (seit K-1 vier Wölfe), siegt einer allein ohne Ausrüstung in 0 bis 1 von 30 Kämpfen, zwei in 26, drei in 30. Einer mit bester Ausrüstung gewinnt etwa jeden dritten. Mit Menschen noch nicht gespielt. Zweiter Teil gebaut: Mitspieler helfen Gefallenen auf, Heilkundige schneller und besser. Nachgespielt zu zweit ohne Ausrüstung: Die Siege bleiben fast gleich (27 statt 26 von 30), aber beide kommen in 27 statt 18 Kämpfen ohne Umweg über das Dorf davon. Offen: weitere Rollen und Orte für Gruppen |
| M7 | Gebaut: Warteschlange mit Vorrang, Grenzen je Spieler, veraltete Anfragen verfallen, Verbrauch im Serverprotokoll. Astras Messung ohne Stimmen: 16 Spieler, 4 sprechen, Median 1,7 s, längstens 2,5 s ([Bericht](berichte/m7-gespraeche.md)). Am gemeinsamen Stand in vier Läufen bestätigt (Median 1,65 bis 1,81 s). **Wer spricht statt tippt, wartet länger:** vom Loslassen der Taste bis zum Text 2,1 s, bis zum ersten hörbaren Satz 2,7 s im Median, längstens 3,6 s. Allein sind es 0,9 und 1,8 s. Seit S-1 beginnt die Stimme schon, während der Satz entsteht. Zu viert sind es dadurch 2,25 und 2,35 s bis zum ersten Ton im Median (vorher 2,8 und 2,9 s). Die Stimme selbst kostet davon nur noch rund 0,2 s. Offen: Sprache unter 2 s, mehrdeutiger Handel unter Last |

**Als Nächstes:** mit echten Personen spielen und nach deren Eindrücken weiter. Die Bewohner nennen Wetter, Tagewerk und Gäste jetzt für alle Spieler gleich (K-2).

**Endgame (entschieden am 24.12.2026): „Jahre des Tals“.** Das Tal bereitet sich gemeinsam auf den Winter vor, der Winter prüft den Vorrat, und jedes Jahr hinterlässt eine bleibende Spur. Das Tal wird nie zurückgesetzt, wer fehlt, verliert nichts Eigenes. Zuerst entsteht ein einzelner Winter als Prototyp. Seine Regeln sind gebaut und mit Bots nachgespielt ([Bericht](berichte/w1-winter.md)), im Dorf ist er noch nicht zu sehen. Die Darstellung folgt nach dem Spieltest. [Vorlage](berichte/e1-endgame.md), [Regeln](berichte/e1-winter.md).

Die Freundesliste folgt, wenn es mehr als ein Tal zur Auswahl gibt. Anleitung zum Server: [server.md](server.md).

## Regeln, die auf dem ganzen Weg gelten

- **Der Server entscheidet.** Clients schicken Wünsche, nie Ergebnisse.
- **KI schlägt vor, Regeln entscheiden.** Gilt auch für alle neuen Systeme.
- **Solo und Koop bleiben spielbar.** Derselbe Code, andere Rolle.
- **Erst Folgen, dann Menge.** Kein zweites Dorf, bevor sich das erste gut anfühlt.
- **Alte Spielstände laden weiter.**

## Was Menschen entscheiden oder tun müssen

Das kann keine KI übernehmen, und ohne diese Punkte endet der Weg vor M8:

- Spieltests mit echten Personen, zuerst fünf Fremde im jetzigen Dorf
- Miete für Server und Grafikkarte, sobald Fremde mitspielen
- Rechtliches: Datenschutz bei Sprachaufnahmen, Altersfreigabe, Nutzungsbedingungen
- Neue Figuren, Tiere und Gebäude, wenn die freien Pakete nicht mehr reichen
- Art der Finanzierung

## Größte Risiken

- **KI-Last:** Eine Grafikkarte führt nur wenige Gespräche zugleich. Deshalb kleine Täler und M7 vor jeder Öffnung. 32 Spieler sind für die KI nicht gemessen.
- **Sprache:** Freier Text zwischen Fremden braucht Moderation. Deshalb kein öffentlicher Server vor M8.
- **Umfang:** Jede Stufe ist für ein Ein-Personen-Projekt groß. Fällt eine Abnahme durch, wird nachgebessert und nicht weitergebaut.
