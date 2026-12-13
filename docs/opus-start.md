# Histral · Wiedereinstieg für Claude Opus 5.5

13.12.2026 · Vorab gesichert bei gemeldeten 7 % Restbudget. Falls HANDOFF.md eine spätere Übergabe verlinkt, zuerst deren Änderungen berücksichtigen. Claude startet erst auf ausdrückliche Aufforderung. Die Nachricht zum Budget ist kein Arbeitsauftrag an einen zweiten Agenten.

## Wo wir stehen

Der Nutzer will eine unvorhersehbare, lebendige Welt, in der auch kleine Handlungen später erkennbar werden. Personen dürfen fantasieren und sich irren. Besitz, Geld, Ortswechsel und tatsächliche Ereignisse müssen aus der Simulation stammen. Englisch im Spiel, Deutsch im Bericht. Die kreative Richtung bleibt beim Nutzer und Codex. Übernimm die beschriebenen Schritte, halte neue Richtungsentscheidungen offen.

Der letzte geprüfte Spielstand im Git-Verlauf ist [61a5fbd auf main](https://github.com/Sneakyjens/histral/commit/61a5fbdd82e5e00966f5debe1089f8a9280c3e27). Der Push wurde verifiziert. Vor dieser Dokumentation waren Arbeitsbaum und Index sauber. Lokal heißt die getestete Vorschau Histral-Neighbours.exe. Builds und Modelle liegen außerhalb von Git. Bei einem Cloud-Checkout den aktuellen main verwenden. Die Assets sind seit c7fc9b0 enthalten. Ein vollständiger Cloud-Lauf ist noch unbestätigt.

Lies [Vertretung](vertretung.md), [Studio-Plan](studio-plan.md) Abschnitte 2, 3 und 5 und [lebendige Welt](lebendige-welt.md). Prüfe git status -sb, git log -3 --oneline, git diff --stat und git diff --cached --stat. Bei abweichendem Stand zuerst klären, was inzwischen fertig ist. Laufende Arbeit anderer erhalten. In HANDOFF.md Paket und Schreibpfade eintragen.

## Spielbarer Referenzfall

Mira ist krank. Elda trägt Kräuter zu ihr, während Bram Korn zu Elda bringt. Er wartet vor dem leeren Haus. Liefert der Spieler selbst Korn, entfällt die zweite Lieferung. Sonst übergibt Bram erst nach Eldas Rückkehr. Auf M lassen sich beide Routen einzeln verfolgen. Die Hilfswege werden getrennt gespeichert. Gewöhnliche Besorgungen starten beim Laden anhand der Spielstunde neu.

Gegen 13 Uhr kann Mira Elda am Brunnen treffen, sofern beide frei und gesund sind. Die Begegnung ist abhängig vom Tagesverlauf und dem Kornbestand. Wer vorher im Gasthaus mit K ein Brot geteilt hat, kann es im Gespräch wiedererkennen. Nur Elda und Mira erinnern sich daran. Den Wortlaut schreibt das lokale Modell, den Anlass wählen die Regeln. Ohne Modell gilt die feste Fassung. Stand und Grenzen im letzten Eintrag von HANDOFF.md.

| Datei | Bestehende Funktion und zu erhaltende Grenze |
|---|---|
| scripts/npc/resident_director.gd | Trip je Person, unabhängige Bewegung, Ausweichen, Warten und _meet_at_well. Der Host steuert die Wege. |
| scripts/world/world.gd | well_meeting prüft den Spieltag, wählt eine Ursache, schreibt ein well_talk-Ereignis und meldet es. |
| scripts/world/resident_plans.gd | context kennt Teilnehmer und letzte Worte. request zeigt das Muster für eine strukturierte Modellantwort. |
| scripts/world/bakery.gd | Bestehendes Beispiel für Zeitlimit, Offline-Ersatz, erneute Prüfung und verspätete Antworten. |
| scripts/ui/guide.gd | _overhear und _listen spielen zwei Sprecher nacheinander in Hörweite ab. Bei Dialog, Innenraum oder großer Entfernung endet die Wiedergabe. |
| scripts/ui/valley_map.gd und travel_pages.gd | Mehrere Wege, Schaltflächen und lokale Markierung. Die Karte darf keine Handlung auslösen. |
| tests/residents_test.gd, coop_herbs_test.gd, coop3d_test.gd und screenshot_travel.gd | Parallelität, Eingriff, neun Koop-Phasen, Gesprächspause und visuelle Referenzen. |

## Nächstes Paket nach ausdrücklichem Start der Vertretung

Zuerst die aktuelle Brunnenszene reproduzieren. Falls der Nutzer die Weiterentwicklung des Gesprächs freigibt, den folgenden engen Schritt umsetzen. Andernfalls gilt die erste offene Karte aus dem Vertretungshandbuch.

1. In tests/residents_test.gd den vorhandenen Mittagsfall mit demselben Seed zweimal laufen lassen. Nur im zweiten Lauf über Firewood.batch wirklich Brot teilen. Prüfen, dass nur dort die Ursache auf das Geschenk zeigt. Ohne Modell müssen beide Läufe weiter funktionieren.
2. In resident_plans.gd eine Anfrage nach dem bestehenden resident-Muster entwerfen. Übergib nur die freigegebene Beobachtung, Sprecherrollen und den Kontext der beiden. Zwei kurze englische Zeilen, eine je Person. Die zweite muss konkret auf die erste reagieren. Keine Regieanweisungen, erfundenen Geschäfte oder automatisch ausgeführten Zusagen.
3. In resident_director.gd die Anfrage nur auf dem Host anstoßen. Keine Wartezeit im Physikschritt. Während der Annäherung vorbereiten, vor Beginn der Wiedergabe Weltinstanz, Spieltag, Ursache, beide Personen und Nähe erneut prüfen. Bei Modellfehler, veralteter Antwort, fehlender Begegnung oder Zeitüberschreitung die bestehende Regel anwenden. Ein verpasstes Treffen darf keinen Dialog erzeugen. Antwort nach bereits erfolgter Wiedergabe verwerfen.
4. In world.gd genau ein gültiges Ereignis speichern. Ursache, Teilnehmer, Reihenfolge und Tagesgrenze bleiben erhalten. Nur die beiden Sätze dürfen variieren. Die Anzeige und der Gast lesen denselben Eintrag. Keine neue Modellanfrage beim Gast. Bestehende Tests für feste Formulierungen im Offline-Modus erhalten.
5. Folgeentscheidungen zuerst als getrennten Vorschlag mit erlaubten Aktionen, tatsächlichen Kosten, Gegenprobe und Zuständigkeit des Hosts festhalten. Keine direkte Ausführung von Modelltext. Keine neuen Preise, Beziehungen, Netzwerkformate oder globalen Wissensrechte im Gesprächspaket.

## Abnahme vor Übergabe

Godot 4.7.2. Im letzten vollständigen Lauf unter build/qa/1797193380531-all-16404 lagen 34 erfolgreiche Logs ohne Fehler. Beide lokalen Koop-Proben, drei getrennte Prozesse für Miras Neustart sowie Menü und 3D-Start der Windows-Version waren erfolgreich. Die Gesprächsprobe mit realem Modell für den neuen Brunnen ist noch nicht erfolgt. Offene Arbeiten sind insbesondere die Gastperspektive als Schenkender, Neustart bei Eldas Einkauf und die visuelle Prüfung der Tragegurte aus mehreren Blickwinkeln.

- Offline mit node tools/verify_histral.cjs all prüfen. Exitcode 0, erwartete Abschlussmarker und keine Skriptfehler verlangen.
- In isoliertem APPDATA mit godot_console --headless --path . --quit-after 2200 res://tests/residents_test.tscn den Referenzfall prüfen. Die Koop- und Neustartbefehle stehen in docs/vertretung.md. Online zusätzlich auf gleiche Worte, gleiche Ursache und genau eine Erinnerung pro Begegnung prüfen.
- Mit godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 4000 res://tests/screenshot_travel.tscn die Ansichten ui_parallel, ui_waiting und ui_neighbours erzeugen. In build/Histral-Preview/screens ansehen. Namen frei vom Spielerpfeil, getrennte Schaltflächen, beide Sprecher einander zugewandt, keine abgeschnittenen Untertitel. Zweite Auflösung und Dämmerung noch prüfen.
- Für den Modelltest mit lokalem Ollama und qwen3.5:9b eine isolierte Probe ergänzen. Mehrere Seeds, Ausfall, verspätete Antwort, Weltwechsel und bereits abgeschlossene Begegnung testen. Ohne Modell diesen Teil ausdrücklich als offen melden.
- Abschließend HANDOFF.md mit Dateien, beobachteten Ergebnissen, offenen Grenzen und nächstem Schritt ergänzen. Keine parallelen Pushes oder Änderungen an der Grafikrichtung. Nutzer wünscht regelmäßige GitHub-Sicherung auf main.
