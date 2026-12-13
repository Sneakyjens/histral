# Histral · Auftragskarten für Claude Code

Stand 13.12.2026 · Lies vor jeder Bearbeitung den [Umsetzungsplan](studio-plan.md) und den jüngsten Eintrag zu deiner ID in [HANDOFF.md](../HANDOFF.md). Der Kartenkatalog ist kein Sammelauftrag. Ein Paket endet mit seiner Rückmeldung. Für jedes Paket ist zusätzlich nur das Anhängen an HANDOFF.md vorgesehen. Vom Nutzer ausdrücklich erteilte neue Anweisungen haben Vorrang.

## C3 · Sachliche Bildkontrolle der drei Arbeitsplätze

**Zweck** · Feststellen, ob die überarbeiteten Innenräume erkennbare Darstellungsfehler zeigen. Nur beobachten. Entscheidungen und Korrekturen übernimmt Codex.

**Schreibrecht** · Ausschließlich am Ende von HANDOFF.md. Kein Rendern und kein Ändern der Bilder. Kein Editorstart.

1. Im Ordner `build/Histral-Preview/screens` die drei PNGs `ui_room_Inn`, `ui_room_Mill` und `ui_room_Herbs` öffnen. Die ähnlich benannten älteren Dateien ohne room_ überspringen. Bei fehlender Ansicht den Namen melden.
2. Pro Bild die ganze Ansicht und dann den Ausschnitt der Arbeitsplatte bei 100 % ansehen. Links oben ist der Pixelursprung. Zuerst wortgetreu den Text des E-Hinweises notieren.
3. Pro Raum prüfen, ob der Arbeitsplatz vollständig im Bild liegt, ob Gegenstände sichtbar in der Luft hängen oder sich durchdringen, ob eine helle Lichtfläche ein Detail verschluckt und ob sich UI-Texte überschneiden.
4. Zum Ofen den Ziegelbogen und die obere Grenze des Feuers vergleichen. In der Mühle prüfen, ob das Buch als offenes Buch zu erkennen ist und ob mindestens ein Getreidebehälter neben dem Rad erkennbar ist. Bei Elda das lose Bündel auf dem Tresen von den hängenden Kräutern unterscheiden.
5. Pro Ansicht genau eine Zeile mit Dateiname, Bildgröße, abgelesenem Text, Befund, ungefährem Pixelbereich und Sicherheit der Beobachtung. Bei keiner sichtbaren Abweichung „im Standbild unauffällig“. Keine Aussage über Bewegung, Funktion oder Ton aus einem PNG. Keine Korrekturvorschläge nötig.

**Abnahme durch Codex** · Drei eindeutige Ansichten und alle sichtbaren Befunde reproduzierbar. Fehlen Bilder oder ist Text unlesbar, zählt die konkrete Fehlermeldung als vollständiger Bericht für diese Ansicht.

## C4 · Vorhandene Befunde nach dem Laden prüfen

**Nur nach separater Zuteilung.** Zulässige neue Dateien `tests/room_memory_test.gd`, `tests/room_memory_test.tscn` und die zugehörige automatisch erzeugte UID. Keine Änderungen an Spielcode, Prüfläufer oder echten Spielständen.

- Vorlage für Szenenaufbau und Fehlerzähler ist `tests/rooms_test.gd`. Für diesen Test reicht ein Node mit World-Autoload. Headless starten, `World.reset()` nutzen und keine reale Datei speichern.
- `World.apply("p1", {"cmd":"work","station":"Mill"})` zweimal ausführen. Genau ein zusätzliches work-Ereignis, p1:ledger wahr, p2:ledger fehlt, keine neue Behauptung. Dann mit p1 einmal Herbs nutzen. Anzahl Kräuter und Tickwert merken.
- Über `JSON.stringify(World.state.to_dict())`, `JSON.parse_string` und `WorldState.from_dict` einen unabhängigen Zustand herstellen. Über `TradeRules.count` vor und nach vergleichen. Tick numerisch vergleichen, da JSON Zahlentypen ändern kann.
- `Chronicle.render(kopie, World.content, "p1")` enthält genau einmal `World.LEDGER`. Für p2 kommt dieser Text nullmal vor. Der Eintrag bleibt auch ohne vorherige Untersuchung der Waage neutral.
- Jedes Soll einzeln mit PASS oder FAIL ausgeben. Letzte Zeile nach dem Muster `RESULT: 0 failures`. Bei einem Fehler mit 1 beenden. Bei Abweichung Test und Befund abliefern. Keine Regression im Produkt selbst beheben.
- Aufruf `godot_console --headless --path . --quit-after 300 res://tests/room_memory_test.tscn`. Codex kontrolliert zusätzlich einen alten Zustand ohne Raumdaten und entscheidet über Aufnahme in die Prüfliste.

## C5 · Abweichungen zwischen Anleitung und Bedienung erfassen

**Nur nach separater Zuteilung.** Keine Dateien außer dem Bericht ändern. `docs/koop-testen.md`, `scripts/ui/pause_menu.gd`, `scripts/player3d.gd`, `scripts/art3d/village_room.gd` und die vorhandene Registrierung der Eingaben lesen. Für WASD, rechte Maustaste, Rad, E, Strg, J, Esc und Q jeweils Taste, tatsächliche Aktion, Sperre bei offenem Dialog und Fundstelle dokumentieren. Unbelegte Annahmen ausdrücklich offen lassen. Maximal acht Tabellenzeilen. Keine Änderung der Tastenbelegung.

## C6 · Inventar der tatsächlich verwendeten Dorf-Requisiten

**Nur nach separater Zuteilung.** Einzige neue Datei `docs/qa/dorf-requisiten.md`. Nur Aufrufe von `prop` und Einträge von `PROPS` in `scripts/art3d` erfassen. Für jede Modell-ID eine Zeile mit lokalem Pfad, aufrufender Datei, Verwendungsort und vorhandener Fundstelle in `assets/LICENSES.md`. Variable Modellnamen aus den Aufrufstellen ableiten. Unklarheiten als „unbelegt“ markieren. Keine Lizenzinterpretation, Downloads, Löschungen, Konvertierungen oder Umbauten. Codex vergleicht die Liste mit dem Export und prüft bei Bedarf selbst die Quelle.

## C7 · Wiederholbarkeit der Offline-Prüfungen

**Nur nach separater Zuteilung.** Einziger Schreibbereich neben dem Protokoll sind die automatisch erzeugten Laufordner unter `build/qa`. Im Projektstamm nacheinander zweimal `node tools/verify_histral.cjs rooms` ausführen. Pro Lauf Exitcode, fünf Testnamen und Schlussmeldung dokumentieren. Eine abweichende Zeile anonymisiert mit zugehörigem Dateinamen angeben. Bei einem fehlenden Programm den genauen Namen melden. Keine Installation oder Änderung der Systemkonfiguration. Keine Tests parallel zu Codex starten.

## Übergabe bei einem Fehler

Beispiel für das Format, kein tatsächlicher Befund

> C3 · zur Prüfung · ui_room_Mill.png · 1280 × 720 · „E · Read Bram’s ledger“ · Gegenstand rechts vom Buch schneidet die Platte bei x 805–842, y 370–390. Im Einzelbild sichtbar. Tiefe und Ursache ungeprüft.

Codex prüft den Ausschnitt aus einem zweiten Blickwinkel, entscheidet über die Korrektur und vergleicht danach denselben Aufnahmepunkt. Ein beobachteter Fehler ist ein nützliches Ergebnis.
