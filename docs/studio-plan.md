# Histral · Umsetzungsplan für Codex und Claude Code

Stand 13. Dezember 2026 · Godot 4.7.2 · Windows · englisches 3D-Spiel

**Das erste Ziel ist ein Dorf, in dem eine Person nach zehn Minuten eine eigene Geschichte erzählen kann.** Sie hat etwas entdeckt, jemandem geholfen oder jemanden beschuldigt und später eine Folge wiedererkannt. Der [Review](review-histral.md) begründet die Prioritäten. Die [Auftragskarten](claude-pakete.md) beschreiben die delegierbaren Arbeiten. Nur eine ausdrückliche Zuteilung in [HANDOFF.md](../HANDOFF.md) startet ein Paket.

Der [Plan für die lebendige Welt](lebendige-welt.md) legt das langfristige Ziel fest. Jede Interaktion in der Welt soll eine nachvollziehbare Spur hinterlassen. Unterschiedliche Geschichten entstehen durch veränderte Beziehungen, Orte und Handlungsmöglichkeiten. Für jede neue Mechanik prüfen wir zwei Verläufe mit derselben Ausgangslage und genau einer anderen Spielerentscheidung.

## 1 · Zuständigkeiten und Übergaben

**Überholt seit 24.12.2026:** Die Leitung liegt bei Claude. Es gilt die [Aufgabentafel](aufgaben.md). Der Rest dieses Abschnitts beschreibt die frühere Aufteilung.

Für eine ausdrücklich gestartete Vertretung gilt das [Vertretungshandbuch](vertretung.md). Darin stehen der Einstieg, der Referenzfall und die vorab entschiedenen Arbeiten. Bis zur Aktivierung bleibt es bei der normalen Aufgabenverteilung.

Der Entwickler bestimmt die Vision. Codex verantwortet Spielregeln, Erzählung, visuelle Richtung, Systemgrenzen, Abwägungen, Integration und Freigabe. Claude darf eng umrissene Hilfsarbeiten ausführen. Auch eine kleine Änderung an Preisen, Wissensregeln, Kamera, Stil, Datenschema, Spielstand oder Netzprotokoll bleibt bei Codex.

1. Claude liest zuerst den neuesten Eintrag zum eigenen Paket und prüft `git status --short`, `git rev-parse --short HEAD` und `git diff -- <Dateien des Pakets>`. HEAD allein beschreibt den gemeinsamen Arbeitsstand unvollständig. Unversionierte Dateien im Zielbereich ausdrücklich prüfen.
2. Falls das Paket aktiv und frei ist, unten im Protokoll ID, Autor, Stand, Uhrzeit und genaue Schreibpfade als **in Arbeit** eintragen. Das Protokoll nur ergänzen. Gleichzeitige Änderungen an denselben Pfaden oder ein zurückgezogenes Paket bedeuten Stopp für dieses Paket. Eigene Zwischenstände erhalten.
3. Erst Ausgangsbefund, dann kleinste Änderung, dann dieselbe Prüfung wiederholen. Keine Projektbereinigung, neuen Abhängigkeiten, Downloads, Commits, externen Dienste oder Änderungen an bestehenden Erwartungen im Rahmen einer Hilfsaufgabe. Generierte Godot-UIDs zum eigenen neuen Skript im Bericht angeben.
4. Bei einer offenen Entscheidung die konkrete Frage, zwei beobachtbare Folgen und den Reproduktionsweg unter **blockiert** eintragen. Bestehende Vorgaben weiter abarbeiten, soweit unabhängig. Niemals einen Fehler durch großzügigere Toleranzen oder Überspringen verdecken.
5. Claude meldet **zur Prüfung** mit dem Formular unten. Codex liest den Diff einschließlich neuer Dateien, startet die relevanten Prüfungen selbst und vergleicht das Spiel mit den Bildvorlagen. Erst danach **abgenommen** oder **zurück mit Befund**. Ein grüner Test ersetzt keine Bild- oder Spielabnahme.
6. Ein neues Paket erhält eine eigene ID. Die Datei ist asynchron. Ein Auftrag ist erst angekommen, wenn Claude ihn quittiert. Die Anweisung an eine laufende Claude-Code-Sitzung lautet „Lies CLAUDE.md und das Ende von HANDOFF.md. Bearbeite ausschließlich das dort für dich aktive Paket.“

### Abschlussformular für HANDOFF.md

```text
Datum, Uhrzeit und Autor · Paket-ID · zur Prüfung / blockiert
Basis und zuvor vorhandene Änderungen im Zielbereich
Geänderte oder neue Dateien, je eine Zeile mit Zweck
Ausgangslage → Eingabe → erwartetes Ergebnis → beobachtetes Ergebnis
Aufruf, Godot-Version, Exitcode, Zahl bestandener und fehlender Prüfungen
Relative Pfade zu Logs oder Bildern, bei Bildern Auflösung und Tageszeit
Offene Abweichung, kürzeste Reproduktion und benötigte Entscheidung
```

Keine Nutzernamen aus Spielständen, Rohaufnahmen, privaten Chats oder absoluten Profilpfade übernehmen.

## 2 · Abnahmeszene für die ersten zehn Minuten

Die Zeiten sind Beobachtungsziele für einen frischen Spielstand. Der Spieler darf jeden Schritt auslassen. Keine erzwungene Reihenfolge, künstliche Wartezeit oder vorgegebene Schuld.

| Zeit | Was der Spieler selbst herausfinden soll | Technischer Nachweis |
|---|---|---|
| 0–1 min | Dorf betreten, gehen, Blick drehen, eine Person finden | Menü zeigt Solo zuerst. Kein Verbindungsformular vor „Join“. Ohne Mikrofon kann man tippen. |
| 1–3 min | Zwei Erklärungen für die leichte Lieferung hören | Mira nennt die Lieferung. Bram kann Stellung nehmen. Gespräch abbrechen und neu beginnen ohne doppelte Buchung. |
| 3–5 min | Draußen die Waage prüfen, in der Mühle das Buch lesen, in J nachschlagen | Gerade Seeds zeigen den klemmenden Stift, ungerade die gerissene Naht. Der zweite Eintrag ist leichter und ohne Zeugenvermerk. Beide Funde bleiben getrennt. |
| 5–7 min | Schweigen, nachfragen, beschuldigen oder helfen | Inspektion allein erzeugt keine Behauptung. „Who told you that?“ bezieht sich auf die tatsächliche Quelle. Ein expliziter Widerruf ändert nur eigene Aussagen. |
| 7–9 min | Bei Bram Getreide kaufen und im Gasthaus backen oder bei Elda Kräuter holen | Erst Angebot, dann einmal abbuchen. Ein Sack ergibt ein Brot. Brot als Geschenk an Elda zählt während der Knappheit. Ein Bündel pro Spieler je abgelaufenen Spieltag. |
| 9–10 min | Eine Folge an der Welt oder einer Person erkennen | Beutel, J, Antwort, Bestand und Wiederladen stimmen sachlich überein. Kein fester Sieg nötig. Beobachter fragt „Was hat sich durch dich verändert?“ |

**Praxistest vor Ausbau.** Fünf neue Personen einzeln, ohne Erklärung oder Lösungshinweise. Zwei beginnen mit Text, zwei mit Stimme, eine entscheidet frei. Zeit bis erste gelungene Handlung und erste selbst erkannte Folge, Irrwege, unverständliche Antworten und Abbrüche anonym notieren. Ziel für diese kleine Stichprobe sind vier von fünf, die ohne Hilfe ein Gebäude betreten, etwas bewirken und die Folge erklären können. Unterhalb dieses Werts zuerst den häufigsten Abbruchpunkt reparieren. Keine statistische Aussage über den Markt ableiten.

## 3 · Verbindliche Gestaltung für den Dorfabschnitt

Die aktuellen [Spielbilder](../build/Histral-Preview/Vergleich.html) sind lokale Ausgangsbilder. Bei einem frischen Checkout erzeugt `tests/screenshot_ui.tscn` den Ordner `build/Histral-Preview/screens`. Den Vergleich gibt es auf dem Entwicklungsrechner. Bilder des Menüs können lokale Namen enthalten. Nur lokal verwenden.

| Ansicht | Erhalten | Rückgabegrund |
|---|---|---|
| ui_2_hud, ui_square | Hellster begehbarer Weg lenkt zum ersten Ziel. Drei Türen bleiben als dunkle, von Holz gerahmte Öffnungen lesbar. | Schild über Gesicht, Pflanzkübel im Durchgang, Etikett durch Wand, dominanter Bodenglanz |
| ui_evening, ui_woods | Warme Fenster und Laternen gegen kühlere Fernwirkung. Stämme, Waldsaum und Hintergrund in getrennten Helligkeiten. | Schwarze Baumflächen, Gras in Innenräumen, sichtbare Wiederholungsreihen, flackernde Schatten |
| ui_windmill, ui_mill, ui_clue | Windrad als Fernzeichen. Waage aus der Nähe mit beiden Schalen im Blick. Ruhiger Hintergrund am Interaktionspunkt. | Hinweis nennt Schuld, Text verdeckt das Detail oder E erreicht zwei Ziele |
| ui_room_Inn | Ziegelbogen und Feuer als Blickpunkt, freie Arbeitsplatte, rotbrauner Läufer | Flammen außerhalb des Ofens, schwebende Gegenstände, Regal und Herd gleich hell |
| ui_room_Mill | Buch aufgeschlagen in der Mitte, dunkles Rad, Getreide und Register statt Apothekenregal | Buch im Schatten unlesbar, Sack schneidet Platte oder Regal |
| ui_room_Herbs | Grüne Stoffbahnen, aufgehängte Kräuter, abnehmbares Bündel auf der Platte | Bündel bleibt nach Entnahme sichtbar, erneute Ausgabe vor Frist |
| ui_3_dialogue, ui_4_chronicle, ui_5_pause | Blick auf Sprecher, lesbares Eingabefeld, gerahmte Buchseiten, klare Tastaturauswahl | Abgeschnittene Zeilen, unlesbarer Platzhalter, Verlust des Eingabefokus, Status allein durch Farbe |

**Geometrie.** Ein Meter entspricht einer Godot-Einheit. Bei den drei bestehenden Häusern liegt die Tür lokal bei z = 2, lichte Breite 1,46 m. Inn und Mill liegen auf x = 0, Herbs auf x = 1 im lokalen Raum. Spielfigurradius 0,30 m. Durchgang zwischen Tür und Arbeitsfläche frei lassen. Keine zusätzliche feste Kollisionsbox um das ganze Gebäude für die Figur. Kamera im Haus in Ich-Perspektive, beim Austritt ursprüngliche Distanz und Richtung erhalten. Prüfen mit Anlauf, Rückwärtsgang, diagonaler Annäherung, sofortiger Umkehr, zwei Spielern, Tageslicht und Nacht. Gebäudeschatten, Kollision und sichtbare Geometrie im selben Koordinatensystem halten.

**Material und Form.** Erst Silhouette, dann tragende Teile, zuletzt Gebrauchsspuren. Holzmaserung zur Konstruktion ausrichten. Kalk und Stein dürfen die Kanten der Gegenstände nicht übertönen. Im selben Blickfeld nur ein dominantes Arbeitsobjekt. Details mit Funktion gruppieren. Wiederkehrende Teile nach Oberfläche bündeln. Beleuchtung über `data/art/light_curve.json` und lokale Quellen. Keine pauschale Erhöhung von Sättigung, Bloom oder Nebel, um eine einzelne Ansicht zu verbessern. Neue Assets erst nach Herkunfts- und Lizenzprüfung durch Codex.

**UI und Bedienung.** Farben und Schriften aus `scripts/ui/ui_theme.gd`. Es gilt die Designlinie in [ui-review.md](ui-review.md): Sansita für Stimme und Titel, Cabin für Bedienung, Tannengrün als Fläche, Sonnengelb nur für Auswahl und nächsten Schritt, keine Rahmen. Jede Aktion zeigt Taste plus englisches Verb. Als nächste Abnahme bei 1280×720 und 1920×1080 auch lange Namen, volle Inventarzeile, Untertitel mit drei Zeilen, Ausfall der Stimme und Tastaturfokus prüfen. Ziel für normalen Text ist ein gemessener Kontrast von mindestens 4,5 zu 1 am tatsächlichen Hintergrund. Einblendungen dürfen Spielsteuerung und Dialog nie gleichzeitig auslösen. Musik, Umgebung, Stimme und Gesamtpegel getrennt prüfen.

## 4 · Baufolge nach der aktuellen Vorschau

Jede Zeile ist eine Entscheidung und ein Prüfauftrag für Codex. Claude erhält daraus ausschließlich die separat beschriebenen Pakete. Ein offener Punkt ist noch keine Zusage über den Lieferstand.

| Reihenfolge | Umsetzung durch Codex | Eintritt und Abschluss |
|---|---|---|
| A · Interaktion | Türbereich, Gespräch, Untersuchen und Benutzen nach Reichweite, Sicht und Fokus priorisieren. Prüfen, ob ein zentraler Interaktionsknoten die bestehenden getrennten E-Abfragen ersetzen soll. | Jetzt begehbare Erdgeschosse. Nächste Freigabe erst nach Tests an Türschwellen, bei abgewandtem Blick, mit hoher Latenz und nach Laden im Haus. |
| B · Ortsidentität | Mühle bekommt einen erkennbaren Arbeitsablauf vom Sack zur Waage. Gasthaus bekommt Sitzbereich und einen Blick zum Platz. Bei Elda werden Herkunft, Trocknen und Abholung unterscheidbar. | A abgeschlossen. Pro Ort eine Aufnahme von der Schwelle, eine am Objekt, eine nach Benutzung. Personen sollen die drei Räume auch ohne HUD zuordnen können. |
| C · Körper und Stimmen | Zuerst Mira als Muster. Fußkontakt, Blickziel, Atmung, Übergang vom Gehen zum Sprechen und eine zurückhaltende Reaktion auf Zweifel. Anschließend auf andere Figuren übertragen. Stimme und Untertitel bei Abbruch synchron stoppen. | A abgeschlossen. Zehn Gespräche in Folge, von links und rechts, mit und ohne reduzierte Kamerabewegung. Keine gleitenden Füße, keine Gesten in Wände. |
| D · Folgewirkung | Beiträge zu Brot und Krankheit vor und nach dem Welttakt sichtbar machen. Gerücht und Beobachtung im Gedächtnis getrennt halten. NPC darf nur Gesehenes oder Mitgeteiltes berichten. | A–C. Vier Fälle durchspielen, jeweils mit Hilfe, Ablehnung, Schweigen und Widerruf. Gegenprobe mit einem unbeteiligten zweiten Spieler. |
| E · Klang und Zugänglichkeit | Schritte nach Untergrund, Ofen und Mühlrad räumlich hörbar, Außenklang im Haus dämpfen. Textgröße und frei belegbare Tasten vorsehen. | B und C. Ohne Ton spielbar, ohne Mikrofon verständlich, mit Tastatur erreichbar. Keine Überlagerung zweier abgebrochener Stimmen. |
| F · Koop | Erst getrennte Identitäten bei Wiederverbindung, eindeutige Vorgänge und kleine Zustandsänderungen statt wiederholter Vollkopien konzipieren. Host entscheidet über Ressourcen. | D. Zwei, danach vier Teilnehmer. Gleichzeitig letztes Gut kaufen, Geschäft abbrechen, Host verlassen, Solo fortsetzen. Bestände und Geld müssen stimmen. |
| G · Betrieb | Messbare Spitzenlast und Kosten pro Sprachminute bestimmen. Wiederherstellung aus Sicherung, Versionswechsel, Moderation, Datenschutz, Support und Rücknahme einer Veröffentlichung einplanen. | Erst nach erfolgreichen Spieltests und Lastmodell über dauerhaften MMO-Betrieb entscheiden. Der aktuelle Freunde-Host ist kein Nachweis dafür. |

### Muster für die nächste Umgebungsaktion am Brunnen

Vorschlag für Codex, noch nicht zur Umsetzung delegiert. Der Brunnen bei `Terrain3D.WELL` soll eine gemeinsame Nachricht über den Zustand des Dorfs vermitteln. Zuerst nur untersuchen. Für eine Brotknappheit könnte ein Aushang neben dem Eimer Elda als Empfängerin nennen. Bei Erholung wird der Aushang entfernt. Der bestehende Zustand der Lage ist die einzige Quelle. Kein eigener Timer, keine neue Währung, kein zusätzlicher Belohnungskanal. Ohne aktive Lage nur das Wasser und die Mechanik zeigen. Sichtprüfung vor J, bei offenem J, nach Auflösung, nach Laden und auf einem zweiten Client. Diese kleine Probe entscheidet, ob ein weiterer Ort den Weg zur Hilfe tatsächlich verständlicher macht.

## 5 · Prüfen und ausliefern

Im Projektstamm in PowerShell mit Node.js und godot_console im PATH ausführen. Die ersten vier Befehle verwenden getrennte temporäre Anwendungsordner in build/qa. Für den Modellpfad-Test in all muss Whisper lokal installiert sein.

```powershell
node tools/verify_histral.cjs rooms
node tools/verify_histral.cjs dialogue
node tools/verify_histral.cjs ui
node tools/verify_histral.cjs all
godot_console --headless --path . res://tests/valley_simulation.tscn
godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 1500 res://tests/screenshot_ui.tscn
godot_console --path . --fullscreen --audio-driver Dummy --quit-after 1500 res://tests/screenshot_benchmark.tscn
```

- **Automatisch** · Keine fehlende Schlussmeldung, kein FAIL, kein Skriptfehler, keine beim Schließen verbleibenden Ressourcen. Der Renderer-Test schreibt lokale Bilder neu. Vor einem Bildvergleich den Ausgangsstand in einem neuen Ordner sichern. Claude rendert nur bei Zuteilung. Koop- und Liveprüfungen separat ausweisen.
- **Bildzeit** · Je Standort eine Sekunde Aufwärmen und 180 Frames. Ziel auf dem Entwicklungsrechner bei 1080p sind 60 FPS und p95 unter 20 ms. Für eine Freigabe zusätzlich zehn Minuten Bewegung mit laufender Spracherkennung und mehreren Spielern messen. Auflösung, GPU, Treiber, Build, p50, p95, Maximalwert, Grafikspeicher und Modellstatus angeben. Bei Ausreißern zuerst die betroffene Ansicht isolieren.
- **Fehlerpriorität** · Bei verlorenem Fortschritt, doppelter Abbuchung, Absturz oder fremder Erinnerung Auslieferung anhalten. Danach blockierte Wege, unlesbare Bedienung, falsche Wissensweitergabe oder stumme Eingabe ohne Ausweg beheben. Erst dann kosmetische Abweichungen sammeln.
- **Vorschau** · Codex exportiert Windows Client in einen gesonderten Ordner mit eigener override.cfg. Menü und 3D-Szene aus der EXE prüfen. Lokale Modelle, Schriftenlizenzen, Anleitung und Spielstandpfad verifizieren. Nur die ausdrücklich verlangten Kanäle zur Weitergabe nutzen.
