# Histral · Aufgabentafel

Stand 24.12.2026. Hier steht, wer gerade woran arbeitet. Verlauf und Berichte stehen in [HANDOFF.md](../HANDOFF.md), die Reihenfolge im [Fahrplan](mmo-fahrplan.md).

## Wer entscheidet

- **Entwickler:** Vision und jede Freigabe, die Geld, Konten, Downloads oder Veröffentlichung betrifft.
- **Claude:** Leitung, Aufteilung, Gestaltung, Zusammenführen auf `main`, Windows-Paket.
- **Astra:** eigene Blöcke aus der Tafel und kritische Gegenprüfung fertiger Teile. Astra darf Befunden und Aufträgen widersprechen. Strittiges entscheidet der Entwickler.

## Ablauf

1. `git fetch`, dann diese Datei auf `origin/main` lesen. Nur eine Aufgabe nehmen, die dir zugeteilt ist.
2. In eigener Kopie (`git worktree`) auf dem genannten Branch arbeiten, nie im Hauptordner. Nur Dateien der Aufgabe ändern. Braucht es weitere, im Bericht begründen und klein halten.
3. Bericht nach `docs/berichte/<Aufgabe>.md`: was gebaut ist, Messwerte, welche Prüfung lief, was offen ist, bis zu welchem Commit. `HANDOFF.md` und diese Tafel ändert nur die Leitung, sonst gibt es Konflikte.
4. Den eigenen Branch pushen. Nicht nach `main` zusammenführen, kein Force-Push.
5. Die Leitung prüft den Diff, testet, führt zusammen und trägt den Stand hier ein.

**Regelmäßig nachsehen:** Beide lesen diese Tafel auf `origin/main` beim Start, nach jeder abgeschlossenen Aufgabe und vor jedem Push. Steht dort die nächste zugeteilte Aufgabe als „frei“, wird sie ohne Rückfrage begonnen. Ist nichts frei, endet die Arbeit mit einer kurzen Meldung an den Entwickler. Was das Ja des Entwicklers braucht, bleibt davon ausgenommen.

Die Datei selbst weckt niemanden. Läuft gerade keine Sitzung, braucht es einen Zeitplan oder ein Wort des Entwicklers.

## Gemeinsame Regeln

- Der Server entscheidet, die KI schlägt nur vor. Alte Spielstände laden weiter. Spieltexte und Code Englisch, Kommentare und Berichte Deutsch.
- Tests und Schwellen nicht abschwächen. Muss sich ein Test ändern, im Bericht sagen, warum.
- Keine Downloads und keine Änderung an Ollama-Einstellungen des PCs ohne Ja des Entwicklers. Nur kommerziell nutzbare Lizenzen.
- Keine privaten Pfade, Namen, Modelle oder Builds in Git. `scenes/main.tscn` nicht committen.
- Für jeden Testlauf ein leeres `APPDATA` setzen, damit der echte Spielstand unberührt bleibt. Neue Kopie einmal mit `godot_console --headless --path . --import` vorbereiten.
- **Eine Grafikkarte für alle:** Messungen mit dem KI-Modell oder mit Bildrate nur, wenn sonst nichts läuft. Den Entwickler vorher fragen.
- **Ports:** Die Koop-Tests 7791 bis 7799 sind fest vergeben (7799 `coop_revive_test`). Ist einer belegt, läuft derselbe Test nebenan, dann später wiederholen. Servertest: Claude `port=7801`, Astra `port=7871`.
- **Netzprotokoll** (`Net.PROTOCOL`): jetzt 9. Die nächste Änderung am Protokoll nimmt 10.

## Aufgaben

| Kennung | Aufgabe | Wer | Branch | Stand |
|---|---|---|---|---|
| M6-2 | Gefallenen aufhelfen | Claude, eigene Sitzung | `main` | fertig, [Bericht](berichte/m6-aufhelfen.md) |
| UI-1 | Durchgängige Designlinie, [Review](ui-review.md) | Claude | `main` | fertig, wartet auf den Eindruck des Entwicklers |
| R-1 | Gegenprüfung Wolfsrudel | Astra | `astra/r1-wolfsrudel` | fertig, [Bericht](berichte/r1-wolfsrudel.md) übernommen |
| K-1 | Befunde aus R-1 beheben | Claude | `main` | fertig, Bericht am Ende von [HANDOFF.md](../HANDOFF.md) |
| R-2 | Gegenprüfung K-1 | Astra | `astra/r2-rudel` | fertig, [Bericht](berichte/r2-rudel.md) übernommen |
| K-3 | Befunde aus R-2 beheben | Claude | `main` | fertig, Bericht am Ende von [HANDOFF.md](../HANDOFF.md) |
| E-1 | Endgame: Vorbilder und Vorschlag | Claude, eigene Sitzung | `main` | fertig: „Jahre des Tals“ gewählt, [Vorlage](berichte/e1-endgame.md), [Winter-Regeln](berichte/e1-winter.md) |
| K-2 | Bewohner widersprechen sich nicht mehr | Claude | `main` | fertig, Bericht am Ende von [HANDOFF.md](../HANDOFF.md) |
| T-1 | Spieltest mit echten Personen im jetzigen Dorf | Entwickler | – | bereit: Paket gebaut, [Anleitung](freunde-testen.md) |
| W-1 | Winter: Regeln und nachgespielte Winter | Claude, eigene Sitzung | `main` | fertig, [Bericht](berichte/w1-winter.md), zusammengeführt |
| W-2 | Winter: Baum, Hinweise, Chronikseite | offen | offen | wartet auf T-1 |
| S-1 | Stimme beginnt, während sie entsteht | Claude | `main` | fertig, noch nicht angehört, Bericht am Ende von [HANDOFF.md](../HANDOFF.md) |
| D-1 | Stolpersteine im Dorf: pleite, volles Lager, Karte am Boden | Claude | `main` | fertig, Bericht am Ende von [HANDOFF.md](../HANDOFF.md) |
| M7 | Mehrere KI-Gespräche gleichzeitig | Astra | `astra/m7-gespraeche` | fertig, [Bericht](berichte/m7-gespraeche.md), zusammengeführt |

### R-1 · Gegenprüfung Wolfsrudel

- **Umfang:** `git diff 19468b8 69ad7e4`. Schwerpunkt `scripts/combat/combat_sim.gd`, `scripts/combat/wolf_bridge.gd`, `scripts/combat/combat_controller.gd`, `scripts/world/fauna.gd` und `tests/pack_test.gd`.
- **Fragen:** Welche Lage bringt Rudel, Leitwolf oder Bau in einen falschen Zustand (Speichern und Laden, Verbindungsabbruch, zwei Rudel, Tod während des Heulens, alter Spielstand)? Kann ein Client etwas erzwingen? Prüft `pack_test` wirklich, was er behauptet, und sind die simulierten Spieler ein fairer Maßstab?
- **Fertig:** Bericht `docs/berichte/r1-wolfsrudel.md`. Befunde nach Schwere, jeweils Datei mit Zeile, Auslöser und Folge, möglichst mit einem Test, der den Fehler zeigt. Nichts reparieren, weil M6-2 gerade dieselben Dateien ändert. Kein Befund ist auch ein Ergebnis.

### K-1 · Befunde aus R-1

- **Stärke:** `pack_test` muss gegen das Rudel kämpfen, das `Fauna` wirklich aufstellt. Danach das Rudel so einstellen, dass einer allein ohne Ausrüstung höchstens 3 von 30 Kämpfen gewinnt und zwei mit etwas Ausrüstung mindestens 21. Die Schwellen bleiben.
- **Anerkennung:** Beiträge je Begegnung zählen, mit klarem Ende. Alte Treffer dürfen keinen Ruf mehr bringen.
- **Flucht:** Restzeit übersteht Laden und leere Umgebung.
- **Fremdes Rudel:** Ein Treffer bindet nur das getroffene Rudel.
- **Gleichzeitige Bisse:** Die Ausnahme nahe am Leitwolf entweder abschaffen oder ausdrücklich testen.
- **Fertig:** zu jedem Punkt ein Test, der vorher scheitert. Astra prüft gegen.

### R-2 · Gegenprüfung K-1

- **Umfang:** der Commit „K-1“ auf `main`. Sind die fünf Befunde wirklich behoben, und ist dabei Neues kaputtgegangen? Schwerpunkt: Beiträge je Kampf (`packs[id]["helpers"]`, `_forget_blows`), gespeicherte Flucht (`WolfBridge._keep_flight`), Obergrenze der Bisse (`_may_bite`).
- **Stärke:** `pack_test -- runs=120` misst auf mehr Welten. Ist der nachgespielte Kämpfer ein fairer Maßstab für Menschen?
- **Fertig:** Bericht `docs/berichte/r2-rudel.md`. Nichts reparieren, nur melden.

### E-1 · Endgame

- **Ergebnis:** Richtung A, „Jahre des Tals“. Gefunden über eine Websuche, GameGene hätte eine Registrierung verlangt.
- **Frage:** Was hält Spieler in einem dauerhaften Tal für 16 bis 32 Leute, wenn alles Bekannte erledigt ist? Der Entwickler hat am 24.12.2026 zugestimmt, dafür zuerst GameGene zu nutzen.
- **Datenschutz:** Der Dienst speichert Anfragen. Nur allgemein fragen, ohne Namen, Texte oder Pläne von Histral.
- **Fertig:** kurze Vorlage mit belegten Vorbildern und einer Empfehlung. Der Entwickler entscheidet.

### K-2 · Bewohner widersprechen sich nicht mehr

- **Befund aus M7:** Elda sagt einem Spieler, das Brot sei fertig, und dem nächsten, der Teig sei misslungen. Jedes Gespräch erfindet sein eigenes Bild.
- **Umfang:** Was die Bewohner über ihre Arbeit und das Wetter sagen, kommt aus dem Weltzustand und ist für alle gleich. Das Modell formuliert, es erfindet keine Ereignisse. Solo gilt dasselbe.
- **Fertig:** Prüfung ohne Modell, dass vier Spieler dieselben Fakten bekommen, und eine Messung mit echtem Modell, wie oft sich Antworten vorher und nachher widersprechen. Die Antwortzeit steigt nicht spürbar.

### T-1 · Spieltest

- Drei bis fünf Personen im jetzigen Dorf, [Anleitung](freunde-testen.md). Die Windows-Version dafür ist gebaut (25.12.2026, Netzprotokoll 9). Die Winter-Regeln sind darin, aber niemand kann den Winter dort versehentlich starten. Alle nehmen dieses Paket. Macht das Dorf keinen Spaß, wird zuerst das Dorf besser und nicht der Winter gebaut.

### W-1 und W-2 · Winter-Prototyp

- **Regeln:** [e1-winter.md](berichte/e1-winter.md), vom Entwickler am 24.12.2026 freigegeben.
- **W-1:** eigene Regeldatei und Daten, Winteruhr, Bedarf, Nächte, beide Ausgänge, Speichern. Netzprotokoll 8. Bots spielen den Winter mit Startmünzen für 1, 2, 4 und 8 Personen durch. Schaffen fleißige Bots ihn nicht, sinkt der Bedarf.
- **W-2:** erst danach die Darstellung im Dorf, Texte und Chronikseite. Die Bewohner nennen das Wetter seit K-2 aus `data/world/daybook.json` (immer klar und trocken). Der Winter muss dort eigene Sätze bekommen. Zu klären: Fleißige Bots haben den Vorrat nach 4 bis 18 von 72 Minuten voll, danach gibt es nichts mehr zu tun. Die Vorbereitung bleibt laut W-1-Sitzung bei sechs Spieltagen, im Spieltest auf Wartezeit achten. Einen Hinweis für Pleite gibt es seit D-1 beim Handel.

### M7 · Mehrere KI-Gespräche gleichzeitig

- **Ziel aus dem Fahrplan:** 16 Spieler, 4 gleichzeitig im Gespräch, Antwort im Median unter 2 Sekunden. Zuletzt gemessen: 2,3 Sekunden, längstens 4,3, weil das Modell alle nacheinander bedient.
- **Inhalt:** Warteschlange mit Vorrang (gesprochene Antwort vor Zuruf vor Hintergrundarbeit wie Beratung und Gerüchte-Auswertung), veraltete Anfragen verwerfen, Grenzen je Spieler, faire Reihenfolge, verständlicher Zustand bei Überlast, Messung je Anfrage und Kosten je Spielstunde.
- **Dateien:** `scripts/ai/*`, `config/ai.cfg`, `scripts/npc/npc_brain.gd`, `scripts/npc/npc_session.gd`, die Gesprächsteile von `scripts/net/net.gd`, eigene Tests. Nicht anfassen: `scripts/ui/*`, `scripts/dialogue_box.gd`, `scripts/combat/*`.
- **Grenzen:** `qwen3.5:9b` bleibt das Modell, Spracherkennung und Stimmen müssen weiter danebenpassen (12 GB Grafikspeicher). Solo darf nicht langsamer werden. Zuerst Regeln und Tests mit einem nachgestellten Modell, dann Messung.
- **Fertig:** neuer Test ohne Modell in `tools/verify_histral.cjs`, Gesamtlauf grün, `node tools/test_server.cjs ai=on bots=4 port=7871` vorher und nachher mit Zahlen, Bericht `docs/berichte/m7-gespraeche.md`. Wird das Ziel verfehlt, die Zahlen nennen und sagen, was fehlt.
