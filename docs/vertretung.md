# Histral · Vertretung durch Claude Opus 5.5

## Start in einer frischen Sitzung

Startsatz für den Nutzer: „Übernimm jetzt die Vertretung für Histral. Lies HANDOFF.md ab dem neuesten Eintrag, die dort verlinkte aktuelle Übergabe und docs/vertretung.md. Arbeite die erste offene Karte innerhalb ihrer Grenzen ab und prüfe sie im Spiel.“

1. Ohne Startsignal gilt die letzte Einzelzuteilung in [HANDOFF.md](../HANDOFF.md). Der Kontostand allein startet keinen zweiten Agenten. Nach dem Start hat die jüngste konkrete Nutzerentscheidung Vorrang. Neuere Änderungen können diese Momentaufnahme überholen.
2. Lies den letzten Eintrag, eine verlinkte Datei `docs/opus-uebergabe-*.md`, [Studio-Plan](studio-plan.md) Abschnitte 2, 3 und 5 und [lebendige Welt](lebendige-welt.md). Halte in drei Sätzen Ziel, aktuellen Befund und die eine beobachtbare Änderung fest. Spieltexte Englisch, Berichte Deutsch.
3. Prüfe `git status --short --branch`, `git rev-parse HEAD`, `git log -3 --oneline`, `git diff --stat`, `git diff --cached --stat` und bei Netzverbindung `git ls-remote origin refs/heads/main`. Lokal können unversionierte Skripte oder noch ungeteilte Tests liegen. Bei neuerer Cloud-Version keine lokalen Änderungen überschreiben. Abweichungen mit Dateipfaden dokumentieren. Keine Resets oder Force-Pushes.
4. Übernimm den ersten offenen Teilschritt aus der letzten Übergabe. Sonst prüfe zuerst den unten vermerkten Fortschritt. Trage Karte, Ausgangscommit, Zeitpunkt und eigene Schreibpfade in HANDOFF.md ein. Beende eine begonnene Prüfung vor weiteren Änderungen. Bei Konflikten mit paralleler Arbeit nur unabhängige Prüfungen fortsetzen.
5. Arbeite innerhalb der Karten selbstständig. Bei Entscheidungen zu Stil, Ökonomie, Weltregeln, Protokoll, Spielstandformat oder neuen Abhängigkeiten zwei kleine Alternativen mit konkreten Folgen beschreiben und diese Entscheidung offenlassen. Keine pauschale Neufassung des Spiels. Die Karten konkretisieren den vorhandenen Plan und geben keine freie Neugestaltung vor.

## Qualitätsmaßstab

Nach zehn Minuten muss ein Spieler eine Entscheidung, eine sichtbare Wirkung und eine spätere Konsequenz benennen können. Für jede neue Wechselwirkung zwei Läufe mit gleichem Seed und identischer Ausgangslage festhalten. Genau eine Handlung variieren. Die Welt darf überraschen, ihre Buchhaltung muss nachvollziehbar bleiben.

- Spieler können durch die Welt handeln. Bestehende Tasten E, K, I, M, J und C, Gebäudeschwellen und Gesprächsfokus erhalten. Ohne Ton oder lokales Sprachmodell muss die Handlung verständlich bleiben.
- Das Modell darf Absichten und Dialoge erfinden. Der Host prüft die Aktion im Moment der Ausführung. Keine generierten Skripte ausführen. Zeitüberschreitung und veraltete Antworten dürfen keinen zweiten Effekt auslösen. Persönliches Wissen, Beobachtung und Gerücht trennen.
- Ein Gegenstand befindet sich zu jedem Zeitpunkt an genau einem Ort. Bei einem Einkauf bleiben die Münzen beider Seiten in Summe erhalten. Jeder Verbrauch braucht eine tatsächliche Buchung. Jede Abzweigung auch bei erneutem Laden und im Koop prüfen.
- Pro Änderung eine Aufnahme vor, während und nach der Aktion bei gleicher Kamera, Tageszeit und Auflösung. Dieselbe Strecke bei Dämmerung ansehen. Auf Fußkontakt, Hände, Maßstab, verdeckte Gesichter, Schrift am Bildrand, Kollision, Flackern und sich überlagernde Hinweise achten. Bestehende Materialien und Lichtkurven beibehalten. Kein neues HUD als Ersatz für schlecht erkennbare Weltobjekte.
- Ein fehlerfreier Testlauf belegt Funktion. Für visuelle Freigabe müssen die Bilder tatsächlich betrachtet werden. Bei fehlender GPU die Abnahme als offen markieren. Einzelne FPS-Stichproben erlauben keine Aussage über dauerhaft erreichbare Bildraten.

## Fortschritt seit dem ersten Stand

V1 ist mit der Karte und dem Gespräch erweitert. In tests/firewood_test.gd sind JSON-Laden auf Hinweg, Rückweg und bei vollem Lager sowie das Geschenk über NpcSession abgedeckt. Bei einem Geschenk nimmt Elda einen Sack direkt mit. Der Verkauf an der Mühle entfällt. Unabhängig im Gasthaus eingelagertes Korn führt weiter zur leeren Rückkehr. V3 deckt den Kauf, die Anzeige beim Gast, die Gesprächspause und das Verlassen während des Rückwegs ab. tests/coop_bakery_test.gd belegt den gemeinsamen Rückweg und den Gast als Schenkenden auf Port 7794. tests/bakery_restart_test.gd belegt Beenden, Absturz nach der Zahlung und Neustart während Eldas Einkauf. V2 und V3 sind damit geprüft. Für V4 liegt der [Befund](lieferwege-befund.md) vor. Die Gegenproben für die Kräuterkonkurrenz laufen in tests/residents_test.gd. tests/coop_herbs_test.gd belegt beide Reihenfolgen im Koop auf Port 7793. tests/aid_restart_test.gd belegt den Neustart für Miras persönliche Hilfe. Die Tragegurte werden bereits in der lokalen YZ-Ebene aufgebaut.

## Referenzfall · Elda kauft Korn

Stand 13.12.2026. Godot 4.7.2, Einstieg über `scenes/main3d.tscn`. Die 2D-Szene ist keine visuelle Referenz. Die Gebäudearbeit des Spielers findet drinnen statt. Elda und Bram treffen sich bisher draußen an ihren Arbeitsplätzen. Die bewegliche Kartenmarkierung kommt aus scripts/ui/valley_map.gd. scripts/net/player_sync.gd meldet den Gesprächspartner des Gastes an den Host. Der Director verwaltet einen Weg pro Person. Kornhilfe und Pflege haben getrennte Speicherpunkte. Alltagswege laufen parallel und beginnen beim Laden anhand der Spielstunde neu. Die Dorfabsprachen in village_pacts.gd buchen noch direkt.

| Bereich | Datei und Verantwortung |
|---|---|
| Welt | `scripts/world/world.gd` nimmt Kommandos an, meldet Änderungen, speichert. `world_state.gd` hält Fakten und Ereignisse. `economy.gd` und `trade_rules.gd` bestimmen Mengen, Kassen, Kapazität und Preise. |
| Rohstoff | `scripts/world/firewood.gd` prüft Baum, Entfernung und Spieltag. `scripts/art3d/woodland_pickup.gd` zeigt den Vorrat. `scripts/ui/travel_pages.gd` verbindet K mit Karte und Ofen. |
| Einkauf | `scripts/world/bakery.gd` enthält choices, can_buy, decide, arrive und den Modellaufruf. `bakery:trip` enthält phase, step, cause, paid. `bakery:last` verweist auf einen Ereignisindex. Alte Welten können beide Fakten noch nicht haben. |
| Weg | `scripts/npc/resident_director.gd` plant über PATHS, pausiert beim Gespräch, verfolgt Wegpunkte und sendet Posen. `scripts/npc3d.gd` zeigt den Sack anhand des Botengangs. Die Anzeige darf nie selbst Bestände verändern. |
| Folgen | `scripts/world/npc_view.gd`, `scripts/world/situation_rules.gd`, `scripts/chronicle_panel.gd` und `scripts/ui/travel_pages.gd` beziehen sich auf dieselben Ereignisse. Der zweite Spieler darf die Lieferung des ersten nicht als eigene sehen. |

Ausgangslage für isolierte Tests nach dem Initialisieren der Händler über Economy.stock und Economy.purse: Elda hat zwei Brote, kein Korn und ein Holz. Bram hat mindestens zwei Säcke. Beide sind gesund. Elda hat mindestens den aktuellen Preis P, Bram Platz für P. Keine konkurrierende Produktion während der Messung. Den Director wie in tests/firewood_test.gd mit festen Physikschritten bewegen. Die Modellwahl für den Vergleich auf buy_and_bake festlegen.

| Zeitpunkt | Erwartung |
|---|---|
| Entscheidung, Hinweg | out, kein Geld bewegt, kein Brot erzeugt, keine zweite Bestellung. |
| Ankunft am Verkaufsplatz | carrying, Bram verliert einen Sack und erhält P, Elda zahlt P. Zwei Brote und ein Holz bleiben. Der Sack ist unterwegs. |
| Rückkehr | Vorgang entfernt, vier Brote, null Holz. Kein weiterer Geldfluss. Der Eintrag in K bezieht sich auf die Lieferung. |
| Persönliche Übergabe vor Kauf | carrying mit donated, keine Zahlung. Ein Sack im Gepäck der Bäckerin, noch keiner im Lager. Nach der Rückkehr zwei neue Brote und der Geber als Ursache. |
| Gegenprobe vor Kauf | Korn kommt unabhängig ins Lager oder Bram hat nur noch einen Sack. empty, Umkehr ohne Kauf, kein zweiter Verbrauch. |
| Gegenprobe nach Kauf | Regal voll oder Holz fehlt. Ein Korn ins Lager. Bei vollem Lager waiting bis Platz frei wird. Kein zweiter Kauf. |
| Neuladen | Letzter erreichter Wegpunkt genügt. Niemals erneut bezahlen. Doppelte Ankunft darf die Bilanz nicht verändern. |

## Karten für die Vertretung

### V1 · Unterbrechungen reproduzierbar prüfen

Schreibpfade: `tests/firewood_test.gd`, `tests/residents_test.gd`. Erst die bestehende Probe ausführen. Prüfe den vorhandenen Lauf des Directors, in dem ein Spieler vor dem Kauf Korn bringt. Prüfe getrennt Phase, Weg nach Hause, Betrag beider Kassen und Ladung. Wiederhole mit einem Gespräch mitten auf dem Weg, dann nach dessen Ende. Speichere je eine Kopie über den JSON-Rundweg von WorldState während out, carrying und waiting. Stelle die gespeicherte Welt in einer isolierten Testszene wieder her und lasse den Director zurücklaufen. Prüfe nach zwei weiteren Ankunftsversuchen unveränderte Bestände. Bei einem Fehler den kleinsten reproduzierbaren Ablauf melden. Keine Erwartung abschwächen.

### V2 · Tragebild und Wegpunkte

Schreibpfade: `tests/screenshot_firewood.gd` und ausschließlich die lokale Darstellung in `scripts/npc3d.gd` innerhalb von _make_pack. Sicht von schräg hinten und von der Seite, je eine Aufnahme unmittelbar vor Zahlung, während Rückweg und nach Ankunft. Kamera in der Testszene so positionieren, dass die eigene Figur frei neben Elda steht. Prüfe bei Drehung und Gespräch, ob der Beutel schwebt oder in die Schulter schneidet. Nur lokale Position, vorhandene Geometrie und Gurte angleichen. Kein Eingriff in Spielkamera, Animationen, globale Farben oder Namensschilder. Falls eine Knochenbindung nötig wäre, Befund mit Bild übergeben. Fertig, wenn der Sack aus beiden Winkeln erkennbar ist und nach Rückkehr verschwindet.

### V3 · Koop und Eingriffe

Schreibpfad: `tests/coop3d_test.gd`. Bestehende Host- und Gastrollen verwenden. Nach Abschluss der vorhandenen Interaktionen auf beiden Seiten dieselbe Ausgangslage abwarten. Nur der Host startet die Bestellung. Gast beobachtet die sichtbare Ladung und den Bestandswechsel. Eine Prüfung für genau eine Zahlung, eine für den verschwundenen Sack und eine für die korrekte Zuordnung in K. Mit Zeitlimit auf Bedingungen warten, keine willkürlichen langen Pausen. Zweiter Lauf mit Trennung nach Bezahlung. Die Host-Welt muss genau einmal abschließen. Keine Änderung an RPCs oder Weltregeln im Testpaket.

### V4 · Erste übertragbare Lieferstrecke vorbereiten

Schreibpfad: `docs/lieferwege-befund.md`. Lies `scripts/world/village_pacts.gd`, `resident_plans.gd`, `bakery.gd`, `scripts/npc/resident_director.gd` und die zugehörigen Tests. Für eine Kräuterlieferung an eine kranke Person Absender, Ziel, Besitz vor und nach Abholung, Krankheit unterwegs, konkurrierende Hilfe, Rückgabe bei vollem Lager, Laden und Gastansicht tabellarisch durchspielen. Stelle den direkt verbuchten Bestand dem sichtbaren Botengang gegenüber. Markiere Doppelzählungen und die Stelle der jeweiligen letzten Prüfung. Übergib zwei technische Möglichkeiten für den nächsten Ausbau mit Vor- und Nachteilen. Keine neue Warenregel, Routen-KI oder Änderung an bestehenden Absprachen vorwegnehmen.

## Prüfablauf und Übergabe

In einem frischen Checkout zuerst Godot-Import prüfen. Im Projektstamm unter Windows mit Godot 4.7.2 und Node ausführen. Für einzelne Proben ein eigenes temporäres APPDATA in einer separaten Shell verwenden. Der Node-Prüfer erledigt das selbst. Unter Linux heißt der Godot-Aufruf godot. Lokale Sprachdienste und Exportvorlagen können in der Cloud fehlen.

```powershell
git diff --check
node tools/verify_histral.cjs rooms
node tools/verify_histral.cjs all
```

Der vollständige Lauf umfasst aktuell 35 Szenen. Logs unter build/qa. Jeden Fehler, fehlenden Abschlussmarker und Ressourcenfehler prüfen. Bei fehlender lokaler Abhängigkeit den genauen Fall nennen. Niemals eine ausgelassene Prüfung als Erfolg verbuchen.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString()))).FullName
godot_console --headless --path . --quit-after 2200 res://tests/firewood_test.tscn
godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 4000 res://tests/screenshot_firewood.tscn
godot_console --headless --path . --quit-after 18000 res://tests/residents_live_test.tscn
```

Die letzte Probe braucht lokales Ollama samt qwen3.5:9b. Für Koop in zwei isolierten Konsolen zuerst Host, dann Gast innerhalb von zwei Sekunden starten. Jeweils `godot_console --headless --path . --quit-after 3000 res://tests/coop3d_test.tscn -- role=host` bzw. `role=client`. Beide Abschlussmeldungen und Fehlerausgaben prüfen. Bilder in build/Histral-Preview/screens bleiben lokal. Keine Spielstände, Modelle, persönlichen Pfade oder Builds einchecken.

Für die Konkurrenz um Kräuter in zwei Konsolen wie oben tests/coop_herbs_test.tscn verwenden. Beide Seiten müssen zehn Zustände bestätigen, einschließlich paralleler Wege, Warten und zweier Brunnengespräche. Im zweiten hat der Gast das Brot geteilt. Für den Neustarttest mit einem eigenen APPDATA nacheinander in derselben Shell ausführen. Die drei Prozesse nutzen eine eigene Testdatei.

```powershell
foreach ($phase in @("depart","arrive","return")) {
    godot_console --headless --path . --quit-after 1500 res://tests/aid_restart_test.tscn -- $phase
    if ($LASTEXITCODE -ne 0) { throw "Fehler in $phase" }
}
```

Für Eldas Einkauf ebenso mit leerem eigenem APPDATA. Die Probe nutzt den normalen Spielstand und verweigert den Start, wenn dort schon einer liegt.

```powershell
foreach ($phase in @("order","crash","pay","home","done")) {
    godot_console --headless --path . --quit-after 6000 res://tests/bakery_restart_test.tscn -- $phase
    if ($LASTEXITCODE -ne 0) { throw "Fehler in $phase" }
}
```

tests/coop_bakery_test.tscn läuft wie die übrigen Koop-Proben in zwei Konsolen, mit `--quit-after 9000` und `role=host` bzw. `role=client`.

Am Kartenende in HANDOFF.md ergänzen: Karte und Stand, veränderte Dateien, Ausgangsbefund, Änderung, Testbefehle und tatsächliche Ergebnisse, Bilder mit Beobachtung, offene Grenzen, erster nächster Schritt. Bei knappem Budget zuerst diesen Stand lokal sichern. Die stündliche Sicherung läuft auf dem Codex-PC. Cloud-Arbeit ist erst nach einem eigenen autorisierten Git-Abgleich dort sichtbar. Keine parallelen Pushes auf main. Nach V4 die Entscheidung über das nächste System an den Nutzer oder Codex zurückgeben.
