# M7 · Mehrere Gespräche im Tal

Branch `astra/m7-gespraeche`, Basis `862e9f7`, geprüfter Code `e15ed32`. Keine Änderung an Netzprotokoll, Modellauswahl, Kontextgröße oder Ollama-Konfiguration.

## Ablauf

- Der Server nimmt mehrere Gespräche gleichzeitig an. Ein laufender Modellaufruf darf fertig werden. Die Auswahl der nächsten Arbeit bleibt in Godot, damit keine Schlange von Hintergrundaufträgen bei Ollama entsteht. Ein freier Platz startet unmittelbar, ohne Wartefenster. Es läuft weiter nur eine Textinferenz gleichzeitig.
- Antworten und die dafür nötige Handelsdeutung gehen vor Bewohnerplänen und Gerüchten. Der Host hat für die Sprachausgabe eine eigene Warteschlange. Gesprochene Antworten gehen vor Zurufen. Die Zuruftexte stammen weiterhin aus Regeln. Die lokale Sprachausgabe bleibt unverändert.
- Pro Dienst höchstens 48 wartende Aufträge. Niedrige Prioritäten werden nur bis zum 16. belegten Warteplatz angenommen. Pro Spieler höchstens zwei Aufträge einschließlich laufender Arbeit. Innerhalb einer Stufe älteste Anfrage zuerst, nach Möglichkeit Wechsel nach jedem Spieler. Bei dauerndem Andrang können Hintergrundarbeiten auslaufen. Wartefristen 8 s für Antworten, 1,8 s für Zurufe und 5 s für Hintergrundarbeit. Diese Fristen betreffen den Warteplatz. Laufendes HTTP und Aufwärmen haben eigene Zeitlimits.
- Bei Überlast bittet der NPC auf Englisch, es gleich erneut zu versuchen. Bereits ausgeführter Handel behält seine Quittung. Sitzungswechsel, neuer Gesprächszug und Trennung entwerten verspätete Antworten vor dem Eintrag ins Gedächtnis. Gerüchte dürfen den nächsten Satz überdauern, aber kein neues Gespräch. Ein Weltwechsel entwertet ausstehende Modellantworten. Lokales Schließen per Esc wird nicht eigens ans Netz übertragen.
- Auf dedizierten Servern mit mehreren Spielern bittet der Prompt um einen kurzen Satz mit allen wesentlichen Einzelheiten. Im Solo-Modus bleibt der Prompt unverändert. In beiden Modi entfallen bei eindeutigen englischen Fragen nach bereits erledigter Arbeit zusätzliche Handelsdeutungen. Der Filter greift erst nach Handelsregeln und Preisanfragen, bei genau einer bekannten Ware und ohne offenes Angebot. Mengen, Empfänger und kombinierte Fragen bleiben außerhalb des Filters. Ein direkter Zeitvergleich für Solo fehlt.
- `scripts/ai/service_queue.gd` verwaltet die Plätze. `session_text_gen.gd` reicht Spieler und Gültigkeit an die bestehenden Deutungen durch. `ollama_text_gen.gd` erfasst im Serverlog unter `AI_USAGE` Wartedauer, Dienstzeit, Rolle, Fehler und Token je Anfrage. Der Speicher hält die letzten 256 Stichproben ohne Text oder Spielerkennung. Token sind gemeldete Eingabe- und Ausgabetoken erfolgreicher Modellantworten. Fehler ohne auswertbaren Tokenzähler können die Summe unterschätzen.

## Prüfungen

- Vorher aus dem R-1-Worktree mit unverändertem Spielcode von `862e9f7`. Nachher aus dem M7-Worktree. Jeweils frisches APPDATA. In beiden Kopien zuerst `godot_console --headless --path . --import`.
- `godot_console --headless --path . --quit-after 2200 res://tests/conversation_queue_test.tscn` prüft mit blockierbarem Adapter unter anderem Reihenfolge, Ablehnung, Platzreserve, verspätete Handelsdeutung, Gerüchte, Gedächtnis, Weltwechsel und vier Sprecher in 16 Sitzungen. 0 Fehler. `tests/net_test.tscn` als Host und Client auf Port 7791 je 0 Fehler mit nachgestellter Sprache.
- Der Test in `tests/bots/server_bots.gd` erhält eine optionale Sprecherzahl. Sonst entspricht die Zahl aller verbundenen Bots immer der Zahl der Sprecher. Die Zeitmessung und die drei Fragen bleiben gleich. Neu geprüft werden erfolgreiche Anmeldung, Begrüßung, fortbestehende Verbindung und zwölf Modellantworten ohne Ersatztext.
- Messung mit lokalem qwen3.5:9b, Port 7871, ohne Mikrofon und Stimmen. Die vier Begrüßungen laufen nacheinander vor der Zeitmessung. Pro Frage schicken alle vier gleichzeitig. Der vorhandene Runner gibt bei zwölf Antworten den siebten Wert als Median aus. Zum Vergleich mit der Tafel gilt dieser Wert. Zusätzlich ist der Mittelwert des sechsten und siebten Werts angegeben.

```powershell
node tools/test_server.cjs ai=on bots=4 port=7871
$env:HISTRAL_TEST_SPEAKERS = '4'
node tools/test_server.cjs ai=on bots=16 port=7871
Remove-Item Env:HISTRAL_TEST_SPEAKERS
```

## Ergebnis

| Stand | Verbunden / sprechen | Median laut Runner | Mittlere zwei gemittelt | Maximum | Ohne Ersatztext |
|---|---:|---:|---:|---:|---:|
| Ausgang | 4 / 4 | 2.008 ms | 1.946,5 ms | 4.292 ms | 12/12 |
| Warteschlange vor Filter | 4 / 4 | 2.353 ms | 2.114,5 ms | 5.039 ms | 12/12 |
| M7 | 4 / 4 | 1.864 ms | 1.690 ms | 2.849 ms | 12/12 |
| M7 | 16 / 4 | 1.667 ms | 1.558,5 ms | 2.534 ms | 12/12 |

Das Ziel unter 2 s ist im 16/4-Lauf erreicht. Drei der zwölf Antworten brauchten mehr als zwei Sekunden. Die zwölf weiteren Spieler blieben verbunden und untätig. Für 16/4 gibt es keinen eigenen Ausgangswert. Alle vier Läufe meldeten `SERVER TEST OK`. Die GPU war vor dem Start jeweils frei. Beim Zwischenstand liefen zeitweise weitere Headless-Tests. Jede Zeile ist eine einzelne Stichprobe mit variierenden Antworten. Ein Geschwindigkeitsvorteil durch mehr Spieler lässt sich daraus nicht ableiten.

Die Warteschlange allein verkürzt die Rechenarbeit nicht. Bei der zweiten Frage liefen zunächst vier zusätzliche Handelsdeutungen. Mit dem Filter sank die Zahl der Aufrufe einschließlich Begrüßungen von 20 auf 16. Mehrdeutiger Handel kann weiterhin mehrere Aufrufe erfordern. Die drei Fragen messen weder diese Last noch die Konsistenz der Aussagen. Derselbe NPC machte im 16/4-Lauf widersprüchliche Angaben zum Backen. Für belastbare Fakten braucht die Figur einen gemeinsamen, verbindlichen Arbeitsstand über Spieler hinweg.

### Einzelzeiten in ms, je vier Antworten in Ankunftsreihenfolge

| Stand | Wetter | Backen | Bram |
|---|---|---|---|
| Ausgang | 560 1046 1511 2008 | 2459 3114 3795 4292 | 787 1373 1885 2379 |
| Zwischenstand | 619 1190 1761 2353 | 3038 3626 4434 5039 | 680 1271 1876 2479 |
| M7 4/4 | 715 1516 2102 2849 | 665 1431 2166 2701 | 715 1298 1864 2431 |
| M7 16/4 | 600 1131 1667 2350 | 801 1450 1999 2534 | 615 1167 1761 2316 |

### Aufwand pro Betriebsstunde

| Stand | Zeit bis letzte Antwort | Token | Dienstzeit | Token/h | Dienstsekunden/h |
|---|---:|---:|---:|---:|---:|
| Zwischenstand | 26,597 s | 16.278 | 11,766 s | 2.203.286 | 1.593 |
| M7 4/4 | 23,797 s | 14.074 | 9,760 s | 2.129.109 | 1.476 |
| M7 16/4 | 26,848 s | 14.002 | 8,765 s | 1.877.503 | 1.175 |

Hochrechnung seit Adapterstart einschließlich Anmeldezeit, bei fortgesetztem Lastprofil. Lokal fallen keine API-Gebühren an. Dienstzeit umfasst das Warten auf Aufwärmen und HTTP, sie misst keine elektrische Leistung. Stromkosten und die gemeinsame Belegung des 12-GB-Speichers mit Spracherkennung und Stimmen wurden nicht gemessen.

## Integration für Claude

- Der Bot-Runner meldet beim Beenden bereits im Ausgangslauf und ebenso in M7 Fehler zu RID, ObjectDB und sechs verbleibenden Ressourcen. Der Server-Test wertet sie nicht als Fehlschlag. Keine Fehlerprüfung abgeschwächt. Die Ursache des Beendigungsfehlers ist offen.
- Beim Zusammenführen die M6-2-Prüfung für Gefallene mit den Gesprächsprüfungen in `net.gd` verbinden. Auch während einer laufenden Anfrage kann ein Spieler fallen. In `tools/verify_histral.cjs` beide neuen Tests in der Gruppe `all` behalten. Das ist die einzige Änderung am Prüfwerkzeug und für die automatische Offline-Prüfung erforderlich.

### Offline-Gesamtlauf

`node tools/verify_histral.cjs all` mit frischem Benutzerordner und `VALLEY_MODELS_DIR` auf dem vorhandenen lokalen Modellordner für die Pfadprüfung. Keine Downloads.

- Reiner M7-Branch, letzter Durchlauf **45/47**. Alle fachlichen Prüfungen erfolgreich. Der Runner wertet zusätzlich Ressourcenfehler beim Beenden. Bei `pack` blieben neun Objekte und vier Ressourcen, bei `projects` zwölf Objekte und fünf Ressourcen. Im ersten Durchlauf betraf es `well_talk` und `pack`. Der Brunnentest war danach einzeln und in beiden letzten Läufen sauber.
- `projects` einzeln mit `--verbose` war auf M7 sauber. Im R-1-Worktree mit unverändertem Spielcode blieb dieselbe Zahl an Objekten und Ressourcen wie beim M7-Fehler. Godot nannte dort drei Musik- und zwei Umgebungsdateien. Der Fehler ist sporadisch.
- Separate Prüfkopie im Build-Ordner, **47/47 grün**. Einzige inhaltliche Ergänzung gegenüber M7 war der Signal-Fix aus `d063951`, Hunk bei `tests/pack_test.gd:197`. Die Funktion hält das Gegner-Array anstelle der Simulation selbst fest. Die Korrektur liegt bei Claude und ist nicht Teil dieses Branches. Das war kein Test des gesamten M6-2-Branches. Nach dem Zusammenführen bitte den Gesamtlauf wiederholen.
