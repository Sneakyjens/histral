# Projekt: „Das Tal, das sich erinnert“ (Arbeitstitel)

KI-gestütztes 2D-Spiel mit lebendiger, sprachgesteuerter Welt. V1 = Solo, Langfristziel = kommerzielles KI-MMO.
- Konzept, Architektur, Risiken: [docs/konzept.md](docs/konzept.md)
- Fahrplan: [docs/fahrplan.md](docs/fahrplan.md)

## Rahmen
- Solo-Entwickler, ~8 Std./Woche, hat Programmiererfahrung, kennt Git/GitHub
- Godot 4, GDScript, 2D Draufsicht
- Spiel-KI lokal (Ollama in Entwicklung), Sprache rein/raus (Speech-to-Text, Text-to-Speech)
- Entwickler-PC: RTX 5070 (12 GB VRAM)
- Claude-Abo: Pro → sparsam mit Volumen

## Konventionen
- **Spielsprache Englisch:** alle Texte, NPC-Dialoge, Prompts
- **Code Englisch** (Namen, keine Umlaute), Kommentare kurz auf Deutsch
- Kommunikation mit mir: Deutsch
- Nur Modelle/Assets mit kommerziell nutzbarer Lizenz

## Wie Claude hier arbeiten soll
- Claude schreibt größere Teile selbst; Code-Details nur bei Bedarf erklären
- **Vor jedem Feature:** kurz in Stichpunkten *was* gebaut wird, *warum*, und wie die Teile zusammenhängen – ich will immer das Konzept verstehen
- Ein Feature pro Sitzung, danach ist das Spiel lauffähig
- Kleine, klar getrennte Dateien
- Immer sagen, wie ich es in Godot teste
- Antworten kurz, in Stichpunkten
- Modellwahl: Sonnet für normale Sitzungen, Opus für Architektur und knifflige Fehler; vorerst keine Subagenten
- Am Ende jeder Sitzung „Aktueller Stand“ aktualisieren und committen

## Aktueller Stand
- Konzept und Fahrplan überarbeitet (Sprache als Kern, KI-Steckdose, Wow-Moment-Prototyp)
- Doku nach docs/ ausgelagert
- Godot 4.7.2 installiert (winget), leeres Projekt startet (`scenes/main.tscn`)
- Automatische Fehlerprüfung: `tools/check.ps1`, läuft als Hook nach jeder Änderung an .gd/.tscn/.tres/.godot
- Git-Remote: github.com/Sneakyjens/histral
- Spielfigur läuft (WASD/Pfeiltasten) durch eine Platzhalter-Karte mit Felsen und Randwänden, Kamera folgt (`scenes/player.tscn`, `scripts/player.gd`, `scenes/main.tscn`)
- Eingabe-Aktionen (`move_*`) werden in `player.gd` registriert
- **Nächster Schritt:** Phase 1 – ein NPC, der bei Annäherung/Taste einen festen Text zeigt (Dialogfeld)
