# W-1 · Winter: Regeln und nachgespielte Winter

Stand 24.12.2026. Grundlage: [freigegebene Regeln](e1-winter.md). Im Dorf ist noch nichts zu sehen, das ist W-2.

## Das Wichtigste

- Der Winter läuft vollständig nach Regeln, mit beiden Ausgängen. Der Server entscheidet alles.
- **Eine Zahl weicht von der Freigabe ab:** eine Decke für je vier statt je zwei Personen. Zu acht scheiterten fleißige Bots sonst in 40 von 40 Tälern. Holz und Brot sind unverändert.
- **Zu klären vor W-2:** Der Vorrat ist bei fleißigen Bots nach 4 bis 18 von 72 Minuten voll. Danach gibt es für den Winter nichts mehr zu tun.

## Was gebaut ist

- **Regeln** in `scripts/world/winter.gd`, **Zahlen und Texte** in `data/world/winter.json`. Unabhängig von `Projects`.
- **Weltzustand** `winter`: Uhr, gezählte Personen, Vorrat, Namen, Gaben, Nächte, Ausgang. Leer heißt: noch kein Winter. Alte Spielstände laden so.
- **Uhr:** zählt nur Takte, in denen jemand im Tal ist. Solo zählt der eigene Spieler, auf dem Server nur zugelassene Mitspieler.
- **Start von Hand:** F7 in Entwickler-Builds. Auf dem Server eine leere Datei `<Welt>.winter` neben dem Spielstand ([Anleitung](../server.md)). Spieler können ihn nicht auslösen. Nur einmal je Tal.
- **Gabe:** Befehl `winter_gift`, ein Stück je Aufruf, höchstens 3 m vom Baum. Mit `item` wählt man das Stück, ohne `item` nimmt der Server das nächste passende.
- **Platz des Baums:** `[-6.8, 5.9]`, knapp 4 m vom Brunnen. Der Test prüft, dass dort nichts steht.
- **Namen** stehen in der Reihenfolge der ersten Gabe. Auf dem Server erfährt jeder nur die eigene Menge.
- **Chronik:** Die Winter-Meldungen stehen schon unter „Valley news“. Eine eigene Seite kommt mit W-2.
- **Netzprotokoll 8.** Ältere Versionen werden abgewiesen, `Histral-Freunde.zip` passt nicht mehr.

## Wo die Regeln offen waren

| Frage | Entscheidung |
|---|---|
| Wann wird eine Nacht abgerechnet? | Am Ende, damit jede Gabe bis zuletzt zählt. Eine Nacht dauert einen Spieltag (12 min) der Winteruhr, unabhängig von der Uhrzeit im Spiel. |
| Was verbraucht eine kalte Nacht? | Was da ist, höchstens ein Holz und ein Brot je Person. |
| Wie zählt Abwesenheit? | Am Stück und nur, solange die Winteruhr läuft. Wer nach mehr als einem Spieltag wiederkommt, hilft mit, zählt aber nicht mehr. |
| Alle Gezählten sind weg, ein Neuer ist da? | Es wird für eine Person gerechnet. |
| Mehr als acht bei der Ankündigung? | Der Bedarf sinkt erst, wenn weniger als acht von ihnen übrig sind. |

## Messwerte

Je 40 Täler mit verschiedenen Seeds. Die Bots haben nur ihre 10 Startmünzen und nutzen die echten Regeln für Sammeln, Handel, Weben, Backen, Vorräte und Krankheiten. Wege kosten Zeit, ein Handel 20 s. Ohne Wölfe, Feilschen und Tausch untereinander.

**Gelungene Winter nach Personen je Decke:**

| Personen | 2 (freigegeben) | 3 | 4 (jetzt) | Vorrat voll bei 4, Mitte / spätestens |
|---|---|---|---|---|
| 1 | 38 | 38 | 38 | nur in 13 von 40 |
| 1, verkauft auch Decken | – | – | 40 | 7 / 13 min |
| 2 | 40 | 40 | 40 | 4 / 8 min |
| 4 | 39 | 39 | 40 | 4 / 10 min |
| 8 | 0 | 16 | 40 | 8 / 18 min |

**Neuer Bedarf und Kosten** (Decke 12 Münzen, selbst gebackenes Brot 2):

| Personen | Holz | Brot | Decken | Münzen | Startmünzen |
|---|---|---|---|---|---|
| 1 | 3 | 3 | 1 | 18 | 10 |
| 2 | 6 | 6 | 1 | 24 | 20 |
| 4 | 12 | 12 | 1 | 36 | 40 |
| 8 | 24 | 24 | 2 | 72 | 80 |

**Gemächliche Bots**, neuer Bedarf, jeweils 40 Täler:

| Personen | Arbeit | Gelungen | Vorrat voll, Mitte |
|---|---|---|---|
| 2 | ein Zehntel der Zeit | 40 | 41 min |
| 4 | ein Zehntel der Zeit | 40 | 34 min |
| 8 | ein Viertel der Zeit | 35 | 18 min |
| 8 | ein Viertel, gemeinsame Kasse | 40 | 18 min |
| 8 | ein Zehntel der Zeit | 38 | 39 min |
| 8 | ein Zehntel, gemeinsame Kasse | 40 | 41 min |

## Befunde

- **Sackgasse ohne Münzen:** Elda kauft rund acht Bündel Holz, dann ist ihr Lager voll und sie heizt nicht weiter, solange niemand ihr Brot kauft. Wer dann weniger als 12 Münzen hat, kann ohne Hilfe weder weben noch genug verdienen. Es helfen zusammenlegen, Decken verkaufen (12 Münzen Wolle, 14 Münzen Erlös) oder Wölfe. Mit gemeinsamer Kasse gelingt der Winter zu acht deshalb immer, ohne sie nicht ganz. Das Spiel sagt es nirgends, W-2 sollte einen Hinweis geben.
- **Leerlauf:** Mit fleißigen Leuten ist die Vorbereitung schnell vorbei. Für den Test mit Menschen wären weniger Vorbereitungstage zu überlegen, eine Zahl in `winter.json`. Nicht geändert, weil die Dauer freigegeben ist.
- **Backen braucht kein Holz:** Am Ofen reicht ein Sack Korn, und Eldas Regal muss nicht frei sein. Beides gilt nur für den gemeinsamen Backgang. Die Stolperstelle aus den Regeln trifft also kaum jemanden.

## Prüfung

- **Gesamtlauf** `node tools/verify_histral.cjs all`: 50 von 50, mit `VALLEY_MODELS_DIR` auf dem Modellordner. Ohne diese Angabe scheitert in einer Arbeitskopie nur `model_paths`.
- **Servertest** auf Port 7821 mit 16 Bots ohne Fehler, längster Schritt meist um 20 ms, einmal 50 ms. Neu darin: Ausrufen über die Datei, Spieler können es nicht, Gabe aus der Ferne abgelehnt, Gabe am Baum, andere sehen keine Mengen, der Winter übersteht den harten Abbruch.
- **Zu zweit:** `net_test` und `coop_social_test` ohne Fehler.
- **Neu:** `winter_test` ohne Modell, im Gesamtlauf. Deckt alle geforderten Fälle ab und spielt 12 Winter nach.
- **Zwei ältere Tests geändert:** `projects_test` und `revive_test` meldeten beim Beenden manchmal ein Leck durch laufende Tonspuren. Auf dem Stand vor W-1 passierte das in 4 von 8 Läufen. Beide warten jetzt 0,6 s auf das Ende der Töne, danach waren 16 von 16 Läufen sauber. Keine Prüfung geändert.
- **Nicht geprüft:** das echte Modell, das Windows-Paket und der Start mit F7 von Hand.

## Offen

- Nicht von Menschen gespielt. Bots reden nicht, kämpfen nicht und verlaufen sich nicht.
- Die Bewohner wissen im Gespräch noch nichts vom Winter und nennen keine Frage für das nächste Jahr. Das braucht `scripts/npc`, wo gerade K-2 läuft.
- W-2: Baum, Stumpf und Setzling, Anzeige am Vorrat, Gabe mit E, Chronikseite. Achtung: Baum und Brunnen liegen so nah, dass sich die Reichweiten für E überschneiden.
- Der Server hat keinen Befehl, einen Winter abzubrechen oder zu wiederholen.

## Selbst testen

- **Regeln und Bots:** `godot_console --headless --path . --quit-after 2200 res://tests/winter_test.tscn`, rund 15 Sekunden.
- **Messen:** dahinter `-- runs=40 people=8`, wahlweise `rest=3`, `team=on`, `crafty=on`, `blanket=2`.
- **In Godot:** F5, Solo starten, **F7** ruft den Winter aus, **J** zeigt die Meldung, **F9** spult je Druck einen Takt vor. Nach 324 Takten ohne Gaben ist der Baum verheizt und Eldas Regal leer. Gaben gehen erst mit W-2 per Taste. Am besten in einem neuen Spiel, denn der Winter bleibt im Spielstand.
