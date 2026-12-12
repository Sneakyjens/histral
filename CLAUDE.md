# Projekt: „Das Tal, das sich erinnert“ (Arbeitstitel)

KI-gestütztes 2D-Spiel (3D-Probelauf läuft) mit lebendiger, sprachgesteuerter Welt. V1 = Solo, Langfristziel = kommerzielles KI-MMO.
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
- Modellwahl: Sonnet für normale Sitzungen, Opus für knifflige Fehler
- **Agent `architect`** (Opus, nur lesend + Web-Recherche, `.claude/agents/architect.md`): nur für grundlegende Architekturentscheidungen aufrufen (KI-Schnittstelle, Modell/Lizenz, Ereignis-/Gerüchtesystem, Gedächtnis, Speichern, Server-Tauglichkeit). Liefert eine Entscheidungsvorlage; Hauptsitzung setzt um und trägt Ergebnis in `docs/konzept.md` ein. Sonst keine Subagenten (Pro-Volumen)
- Am Ende jeder Sitzung „Aktueller Stand“ aktualisieren und committen

## Aktueller Stand
- Konzept und Fahrplan überarbeitet (Sprache als Kern, KI-Steckdose, Wow-Moment-Prototyp)
- Doku nach docs/ ausgelagert
- Godot 4.7.2 installiert (winget), leeres Projekt startet (`scenes/main.tscn`)
- Automatische Fehlerprüfung: `tools/check.ps1`, läuft als Hook nach jeder Änderung an .gd/.tscn/.tres/.godot
- Git-Remote: github.com/Sneakyjens/histral
- Spielfigur läuft (WASD/Pfeiltasten) durch eine Platzhalter-Karte mit Felsen und Randwänden, Kamera folgt (`scenes/player.tscn`, `scripts/player.gd`, `scenes/main.tscn`)
- Eingabe-Aktionen (`move_*`) werden in `player.gd` registriert
- NPC „Elda“ mit festem Text: `scenes/npc.tscn` + `scripts/npc.gd`, Text aus `data/npcs/elda.json`; Dialogfeld `scenes/dialogue_box.tscn` (zeigt nur Text, quellenunabhängig); Taste E = sprechen/weiter, Esc = schließen; Figur steht im Dialog still
- **Phase 1 ist inhaltlich fertig** (offen nur: selbst in Godot testen)
- Phase 2 vorbereitet: Ollama 0.40.21 installiert, Modell `qwen3.5:9b` geladen und per curl getestet (warm ca. 0,5 s, Kaltstart ca. 69 s, JSON schema-gültig). Entscheidungen und Messwerte in `docs/konzept.md` (Abschnitt „KI-Steckdose: Festlegungen Phase 2“)
- Phase 2, Schritt 1 fertig: `data/schemas/npc_reply.v1.json`, `data/prompts/npc_dialogue.v1.txt` (Platzhalter `{npc_name} {persona} {style} {memory}`), `data/npcs/elda.json` um `persona`, `speech_style`, `fallback_lines` erweitert (`lines` bleibt für den festen Dialog). Gegen das Modell geprüft: 10 von 10 Antworten gültiges JSON, Name „Tom“ korrekt übernommen, fremder Name und Manipulation ohne Aktion, Antworten 9–24 Wörter, warm 0,3–0,5 s
- Phase 2, Schritt 2 fertig: `scripts/ai/` (`TextGen`, `TextGenRequest`, `TextGenResult` mit `ErrorKind`, `adapters/mock_text_gen.gd`, Autoload `AI` in `ai.gd`), `scripts/npc/npc_brain.gd` (Prompt aus Datei, Ersatzsatz bei Ausfall), Dialogfeld mit Wartezustand „...“ und Gesprächs-ID (späte Antworten werden verworfen). Elda spricht jetzt über die KI-Schicht; Spieler-Eingabe ist vorerst ein festes „Hello.“ (`npc.gd`, `GREETING`)
- Ablauf-Test (ohne Fenster, Mock, kein Ollama nötig): `godot --headless --path . res://tests/dialogue_flow_test.tscn` (Exit-Code 0 = bestanden, 20 Prüfpunkte). Godot-Konsole liegt unter `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v4*_console.exe`
- GDScript-Falle: Ein Enum namens `Error` kollidiert mit Godots eigenem `Error` (deshalb `ErrorKind`)
- Phase 2, Schritt 3 fertig: `scripts/ai/adapters/ollama_text_gen.gd` (Ollama-Aufruf mit Schema, `think:false`, eigener HTTPRequest pro Anfrage, Warm-up mit Warten, wirft nie), `config/ai.cfg` (Adapter, Modell, Sampling; `user://ai.cfg` überschreibt), `AI` liest die Config, `set_adapter()`. **Headless nimmt AI immer den Mock** (Hook/Tests wecken das Modell nicht). Elda antwortet im Spiel live mit `qwen3.5:9b`; Warm-up startet mit dem Spiel
- Live-Test (braucht laufendes Ollama, läuft NICHT automatisch): `godot --headless --path . res://tests/ollama_smoke_test.tscn` (echte Antworten, Name „Tom“ als Aktion, Ausfall mit toter Adresse, unbekannte Rolle). Für echten Kaltstart vorher `ollama stop qwen3.5:9b`
- Stolperfalle: Godot liest JSON-Zahlen als Float (300 → 300.0), Ollama lehnt `maxLength: 300.0` ab → Adapter wandelt ganze Floats im Schema zurück in int
- Phase 2, Schritt 4 fertig: Spieler tippt jetzt selbst (Eingabefeld im Dialogfeld: Enter = senden, Esc = schließen, E schließt nicht mehr). Prüfung in drei Stufen: Adapter → `scripts/ai/schema_check.gd` (Schema) → `scripts/npc/npc_reply_validator.gd` (Regeln: max. 60 Wörter, nur bekannte Aktionen, Name nur nach „I'm / my name is / call me“ in der Spielernachricht, keine Stoppwörter, nur Buchstaben/Bindestrich/Leerzeichen, ≤20 Zeichen). `NpcBrain` wiederholt einmal bei kaputter Antwort, sonst Ersatzsatz; merkt sich den Namen und gibt ihn im nächsten Prompt mit (Verlauf max. 8 Nachrichten). Bewusst streng: ein nacktes „Tom“ als Antwort wird nicht gemerkt
- Tests: `res://tests/rules_test.tscn` (Schema/Validator/Brain mit `tests/scripted_text_gen.gd`, ohne Modell), `res://tests/dialogue_flow_test.tscn` (neuer Chat-Ablauf, Mock), `res://tests/ollama_smoke_test.tscn` (live, jetzt mit Namensgedächtnis: Tom gemerkt, Anna nicht). Alle grün
- Phase 2, Schritt 5 (Runner) fertig: `res://tests/prompt_runner.tscn` (live, braucht Ollama; `-- model=<name>` überschreibt das Modell), Fälle in `tests/prompt_cases.json` (5 Fälle × 3 Läufe: Gruß, Name, fremder Name, Manipulation, Out-of-World), Ergebnisse in `tests/results/`. `qwen3.5:9b`: 15/15, Median ca. 0,5 s
- Modellvergleich (5 Fälle × 3 Läufe, gleiche Sampling-Werte): `qwen3.5:9b` 15/15, Median 0,5 s, VRAM ca. 8,2 GB; `gemma4:12b` 15/15, Median 0,63 s, VRAM ca. 10 GB (nur ca. 2 GB frei für Whisper), erste Antwort trotz Warm-up 27 s. **Entscheidung: `qwen3.5:9b` bleibt Standard**, gemma4 als Ersatzkandidat (Ergebnisse in `tests/results/`)
- Phase 2b, Schritt 1 fertig: Entscheidung Spracherkennung in `docs/konzept.md` (whisper.cpp `whisper-server` per HTTP, Modell large-v3-turbo q5 oder small.en/CPU, Plan B sherpa-onnx+Parakeet). Gebaut: `scripts/speech/` (`SpeechToText` mit `check_audio` gegen zu kurze/stille Aufnahmen, `SttRequest`, `SttResult`, `WavEncoder`, `adapters/mock_stt.gd`), Test `res://tests/stt_test.tscn` (12 Prüfpunkte, grün). Noch nicht ans Spiel angeschlossen
- Phase 2b, Schritt 2 teilweise: whisper.cpp CPU-Binary (b5907) und Modelle `small.en` + `large-v3-turbo-q5` liegen in `models/whisper/` (gitignored). Server-Start: `whisper-server.exe -m "<Pfad>" --port 8178` (Pfad mit Leerzeichen in Anführungszeichen!). CPU-Messung: small.en ca. 2,5 s, turbo-q5 11–14 s für 5,9 s Sprache, also zu langsam
- Phase 2b, Schritt 2 fertig: GPU-Binary (`models/whisper/bin-cuda/Release/whisper-server.exe`, b5907 CUDA 12.4) läuft auf der RTX 5070: warm ca. 0,12 s, VRAM ca. 1,9 GB, erste Anfrage 12–30 s (JIT) → Aufwärm-Anfrage nötig. Standard: `large-v3-turbo-q5`
- Phase 2b, Schritt 3 fertig (Sprechen im Spiel): im Gespräch **Ctrl halten = sprechen**. `scripts/speech/voice_recorder.gd` (stummer Bus, 0,3 s Vorlauf, 16 kHz Mono), `adapters/whisper_server_stt.gd` (startet/wärmt/beendet den Server selbst), `voice_input.gd` (Knoten in `main.tscn`, erkannter Text geht wie getippter ins Gespräch), `config/ai.cfg [stt]`, Autoload `AI.speech`. Letzte Aufnahme liegt in `user://last_recording.wav`. Tests: `stt_test`, `dialogue_flow_test` (mit Spracheingabe, `tests/fake_recorder.gd`), `rules_test`, live `whisper_smoke_test` (ca. 0,12–0,15 s) alle grün. `use_hints=true` korrigiert „Elda“, verschlechtert aber evtl. andere Wörter
- Spracheingabe mit echtem Mikrofon im Spiel getestet: klappt. Für Phase 2b fehlt noch: NPC antwortet mit Stimme (Text-to-Speech) und Gesamtlatenz messen
- Sprachausgabe, Schritt 1: Entscheidung in `docs/konzept.md` (Kyutai Pocket TTS, CPU, nur CC0/CC-BY-Stimmen). Gebaut: `scripts/voice/` (`TextToSpeech` mit `split_sentences`, `TtsRequest`, `TtsResult`, `adapters/mock_tts.gd`), Test `res://tests/tts_test.tscn` grün. Noch nicht ans Spiel angeschlossen. Tests mit `--quit-after 600` starten, sonst hängt Godot bei Parse-Fehlern
- Sprachausgabe fertig: `adapters/pocket_tts.gd` (startet/wärmt/beendet den Server, sperrt `cosette`/`jean`), `speech_player.gd` (satzweise; Esc, Senden oder Ctrl macht still), `wav_stream.gd`, `config/ai.cfg [tts] [tts.voices]` (Elda = `caro_davy`), NPC-Feld `voice`, Dateien in `models/tts/`. Alle Tests grün, live `tests/voice_chain_test.tscn`: Median 1,35 s bis zum ersten Ton. **Phase 2b fertig** (im Spiel gehört und bestätigt, Elda bleibt `caro_davy`)
- **Phase 3 (Wow-Moment) gebaut:** 3 NPCs (Elda, Mira, Bram; Profile mit `gossip`, `skepticism`, `talks_to`, Stimmen), `scripts/world/` (WorldState, WorldRules, RumorSpread, Chronicle, NpcView, ClaimValidator, ClaimExtractor, Autoload `World`), Daten in `data/world/`, Prompts `npc_dialogue.v2` und `claim_extract.v1`, Chronik (Taste J), F9 = Zeit vorspulen (sonst Takt alle 20 s). Wütende NPCs: Name rot, Gespräch endet nach 2 Antworten
- Für den Spaß-Test: Autospeichern (`user://savegame.json`, **F10 = neues Spiel**), Spielprotokoll `user://playtest/` (nur lokal), Ladeanzeige, direkter Vorwurf („You cheat!“) zählt. Ganzes Szenario live geprüft (`playthrough_live_test`, bestanden). Headless speichert und protokolliert nie
- Tests: `world_test` (Regeln, Szenario, Speicherformat), `dialogue_flow_test` (inkl. Gerücht bis Bram), live `rumor_live_test` (51/54, 0 falsche Gerüchte), `prompt_runner` mit Prompt v2 15/15. `screenshot.tscn` (mit Fenster) für Sichtprüfung
- Welt gezeichnet (Häuser, Bäume, Wege, Figuren: `scripts/art/`, Stil vorläufig), „!“ bei neuem Wissen, „he/she“ nach genanntem Namen zählt, vierte Gerüchteart `lies`. `rumor_live_test` 60/66, 0 falsche Gerüchte
- Erinnerung: NPCs wissen, wie oft man da war und was man zuletzt sagte (`world.v2`, Prompt `npc_dialogue.v3`); Zurufe beim Vorbeigehen (`NpcView.bark`); Protokoll-Auswertung `tests/playtest_report.tscn`. Offline-Tests grün, `prompt_runner` 18/18, `playthrough_live_test` bestanden
- `tools/check.ps1` nur über PowerShell starten; aus Git Bash wartet es endlos auf Eingabe
- **Spaß-Test bestanden** (Meldung des Entwicklers, 09.12.2026): Phase 3 abgeschlossen
- **3D-Probelauf gebaut** (Entscheidung und Messwerte in `docs/konzept.md`, Abschnitt „Darstellung in 3D“): `scenes/main3d.tscn` (in Godot öffnen, F6), Grundformen, gleiche NPCs/Gerüchte/Stimme. `scripts/npc/npc_actor.gd` = Verhalten ohne Darstellung, `npc.gd` (2D) und `npc3d.gd` (3D) nur Anzeige. F3 = FPS und Grafikspeicher. Verfolgerkamera (rechte Maustaste umsehen, Mausrad Zoom); realistischere Optik nur mit `--rendering-method forward_plus`. Test: `tests/flow3d_test.tscn`, Bild: `tests/screenshot3d.tscn`
- 3D-Szene hat jetzt echte CC0-Dateien: Poly-Haven-Texturen und Himmel, Quaternius-Puppe mit Animationen (`assets/`, Herkunft `assets/LICENSES.md`, Nachladen `tools/fetch_assets.ps1`). Realistische Menschen noch offen
- **Realistische Menschen im 3D-Probelauf:** `assets/characters/*.glb` (MakeHuman/MPFB2 in Blender, Skript `tools/blender/make_characters.py`, CC0), Animationen von Quaternius darauf übertragen. Schwächen: Finger starr, moderne Kleidung
- **Beta-Plan festgelegt (12.12.2026):** `docs/beta.md` (3D, Koop 2–4 mit Host-KI, Sprache Kern, Reden+Quests+Handel+Kampf in Stufen B0–B5, 15+ Std./Woche)
- **Beta B0, Etappe 1 fertig:** `World` kennt viele Spieler (`World.apply(player_id, cmd)`, `LOCAL_PLAYER_ID`), Test `world_test` mit zwei Spielern. Netzwerk-Entscheidung (ENet, Host im selben Prozess, Tailscale statt Portfreigabe) in `docs/konzept.md`, Etappen in `docs/beta.md`. Nächste Etappe: `NpcActor` in Server-Teil (Sitzung pro Spieler) und Client-Teil aufteilen
- **Beta B0, Etappe 2 fertig:** `NpcProfile` (Daten), `NpcSession` (Gespräch eines Spielers mit einem NPC, Server-Teil), `NpcActor` nur noch Anzeige für den lokalen Spieler. Test `session_test` (zwei Spieler parallel). Nächste Etappe: Autoload `Net` (ENet Host/Client)
- **Beta B0, Etappe 3 fertig:** Autoload `Net` (ENet; `host()`, `join()`, `send_command`; Host schickt Weltzustand als Schnappschuss, Clients dürfen nur Befehle aus `CLIENT_COMMANDS`), `World.set_follower`/`apply_snapshot`. Test mit zwei Prozessen: `powershell -File tools/test_net.ps1` (läuft nicht automatisch)
- **Beta B0, Etappe 4 fertig:** `PlayerSync` + `RemotePlayer3D` (Posen 15 Hz über Host, Namensschild), Start mit `-- host` / `-- join=<IP> name=<Name> port=<Port>` (`main3d.gd`). Test mit echter Szene, zwei Prozesse: `powershell -File tools/test_coop.ps1`
- **Beta B1, Schritt 1 fertig (Text-Gespräche im Koop):** Client schickt Text an den Host (`Net.talk_begin/talk_say/talk_request_bark`), Host führt `NpcSession` je Spieler+NPC aus und antwortet; NPC-Kennung wird geprüft (Pfad-Schutz). `NpcActor` nimmt als Client diesen Weg. Test: `tools/test_net.ps1`. Offen in B1: Sprache (Audio zum Host, Stimme zurück)
- **Beta B1 fertig (Sprache im Koop):** Aufnahme geht zum Host (`Net.transcribe_remote` → `heard`), Stimme kommt Satz für Satz zurück (`voice_chunk` → `SpeechPlayer.play_wav`); Clients (`join=`) laden keine Modelle. Start: `tools/start_host.ps1`, `tools/start_join.ps1`, Anleitung `docs/koop-testen.md`. Echter Test mit Freund über Tailscale noch offen (B0 Etappe 5)
- **Beta B2 gebaut (Aufträge):** `data/world/quests.json` (2 Aufträge: Know the valley, Set it right), `scripts/world/quest_rules.gd` (Bedingungen `met`, `told_claim`; Belohnung als Beziehungsänderung; Fortschritt je Spieler in `WorldState.quests`, gespeichert), Auftragssatz kommt über `NpcSession` in den Prompt (Modell kennt Aufträge nur als Text), Hinweis oben im Bild, Liste in der Chronik (J). Test `quest_test`. Live mit echtem Modell noch nicht geprüft
- **Beta B3 gebaut (Handel):** `data/world/items.json` (3 Waren, Läden je NPC, 10 Startmünzen), `TradeRules` (kaufen/verkaufen/geben, ganze Zahlen, erst prüfen dann ändern), `TradeParser` (Kauf/Verkauf aus dem Chat per Textregeln), Ergebnis und Laden kommen als Text in den Prompt; Spieler-zu-Spieler `give` (Client-Befehl, vom Host geprüft); Münzen/Gegenstände unten links; Aufträge zahlen Münzen. Tests `trade_test`, live `trade_live_test` (Elda verkauft korrekt)
- **Beta B4 gebaut (Kampf):** `data/world/combat.json` (Wolf, 3 Spawns, sichere Zone), `scripts/combat/combat_sim.gd` (Host entscheidet Treffer, Schaden, Tod, Beute; ohne Zufall), `combat_controller.gd` (Eingabe F/Linksklick, 10-Hz-Zustand zu Clients, Wiederbeleben im Dorf), `enemy_view3d.gd` (Wolf aus Grundformen). Tests `combat_test`, `combat3d_test`, Zwei-Prozess `tools/test_fight.ps1`
- **Beta B5 (Teil):** Nachrichten-Begrenzung gegen Überflutung (0,4 s je Spieler), Tester-Anleitung `docs/koop-testen.md` (Steuerung, Fehlerberichte). Offen: Installationspaket (Godot-Export braucht Export-Vorlagen, ca. 1 GB Download), Menü statt Kommandozeile, echter Test mit Freund über Tailscale
- **Alle Beta-Stufen B0–B4 sind gebaut und im Test grün; es fehlt der Test mit echten Spielern.** Nächster Schritt: Entwickler spielt Solo (`tools/start_host.ps1`) und dann mit einem Freund (`docs/koop-testen.md`)
- **Beta B5: Startmenü gebaut** (`scenes/menu.tscn` ist jetzt Hauptszene: Allein / Hosten / Beitreten mit Adresse, Name wird gemerkt; Modelle laden erst bei Solo/Host über `AI.warm_up_all()`, Clients laden keine). Paket vorbereitet (`export_presets.cfg`, `tools/build_package.ps1`, `tools/install_export_templates.ps1`), aber Export-Vorlagen noch nicht installiert (Download wartet auf Freigabe)
- **Nächster Schritt:** Entwickler spielt `main3d.tscn` (am besten mit `--rendering-method forward_plus`) und entscheidet: realistische Figuren behalten oder stilisiert, Kameraperspektive
