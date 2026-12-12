# Spielkonzept – „Das Tal, das sich erinnert“ (Arbeitstitel)

KI-gestütztes Spiel mit einer nicht-deterministischen, lebendigen Welt.
Langfristige Vision: kommerzielles KI-MMO. **Erste Version: Solo-Spiel**, um die lebendige Welt ohne Netzwerk-Aufwand zu beweisen.

## Kernversprechen (Leitstern für jede Entscheidung)
> In den ersten 10 Minuten spürt der Spieler: Das ist **kein** klassisches MMORPG mit statischen Inhalten – die Welt reagiert auf ihn, und er kann nachvollziehen, warum.

**„Wow-Moment“-Prototyp (Ziel Phase 2–3):**
Spieler *sagt* einem NPC etwas → Gerücht wandert weiter → anderer NPC verhält sich spürbar anders → Chronik zeigt die Kette.

## Spiel V1
Ein Tal, ein Dorf, ~10 KI-Bewohner. Keine klassischen Quests, keine Ausrufezeichen, keine fixen Questgeber.

**Kern (muss sitzen):**
- **Sprache als Interaktion:** Spieler spricht per Mikrofon mit NPCs, NPCs antworten mit eigener Stimme. Text-Eingabe bleibt als Alternative.
- **Gerüchte als Währung:** Infos wandern von NPC zu NPC. Spieler kann sie verbreiten, verfälschen oder stoppen → beeinflusst Preise, Beziehungen, Konflikte
- **Chronik des Tals:** automatisches Tagebuch, das zeigt, *warum* etwas passiert ist

**Optional (erst, wenn der Kern Spaß macht):**
- Versprechen statt Quests (gebrochene Versprechen werden zu Gerüchten)
- Geschichten sammeln (Erlebnisse als Gegenstände, die man weitererzählt)
- Jahreszeiten mit hartem Winter → Vorräte, Hüttenbau, Bündnisse
- Kampf: selten und teuer, Konflikte auch durch Reden/Tauschen/Tricksen lösbar

## Architektur-Prinzipien
1. **KI schlägt vor, Regeln entscheiden:** KI liefert Aktionen als JSON (z. B. `{"action":"trade","target":"baker"}`), ein Validator prüft gegen feste Spielregeln, erst dann ändert sich der Weltzustand. Ollama mit festem JSON-Schema + Fallback-Regel bei ungültiger Antwort.
2. **KI-„Steckdose“: Modelle sind austauschbar, die Spielarchitektur nicht** (verbindlich)
   Ziel: Neue/bessere KI-Modelle einbauen, ohne Spiellogik oder Gesamtarchitektur anzufassen.
   - **Pro Fähigkeit eine Schnittstelle**, nicht pro Modell: `TextGen` (Sprachmodell), `SpeechToText`, `TextToSpeech` – später ggf. weitere (z. B. Bilder, Embeddings für Gedächtnis)
   - **Adapter dahinter:** je Anbieter eine kleine Datei (Ollama, Plugin wie NobodyWho, Cloud …). Nur Adapter kennen Modell-Eigenheiten.
   - **Spiellogik kennt keine Modellnamen.** Sie fragt nur: „Gib mir eine Antwort nach diesem JSON-Schema.“
   - **Auswahl per Konfigurationsdatei:** Welcher Adapter/welches Modell für welche Rolle (z. B. Hauptfigur vs. Hintergrund-NPC) – Wechsel ohne Code-Änderung
   - **Prompts als Daten-Dateien**, nicht im Code; versioniert in Git
   - **Fester Vertrag = JSON-Schema + Validator:** egal welches Modell, ins Spiel kommt nur, was den Regeln entspricht
   - **Prompt-Testsuite als Qualitätsmaß:** feste Testgespräche gegen jedes neue Modell → messbar, ob ein Wechsel besser oder schlechter ist
   - MMO-tauglich: Dieselbe Schnittstelle kann später auf einen Server zeigen statt auf den lokalen PC
   Sprache ist nur eine Ein-/Ausgabeschicht über dem Textdialog: **erst Text bauen, Stimme obendrauf.**
3. **KI-Detailstufen (AI-LOD):** wenige Hauptfiguren → Sprachmodell; Hintergrund-NPCs → Regel-/Utility-KI; unbeobachtete Bereiche → nur Zahlen
4. **Ereignisgesteuert:** NPCs „denken“ nur bei Anlass, nicht dauernd
5. **Ereignissystem:** Quellen → Relevanz-Filter → betroffene NPCs reagieren → neue Ereignisse (Kettenreaktion)
6. **Leitplanken:** maximale Kettentiefe, Erholungskräfte, Ankündigung durch Gerüchte/Omen, KI erfindet keine Belohnungen
7. **Gedächtnis:** NPC-Erinnerungen als kurze Zusammenfassungen
8. **Debugbarkeit:** Zufall mit festem Seed, Ereignis-Log

## Technik-Rahmen
- Godot 4, GDScript, 2D Draufsicht, Platzhalter-Grafik (z. B. Kenney, CC0)
- Entwickler-PC: RTX 5070 (12 GB VRAM) → Modelle bis ~8B Parameter (quantisiert) + kleines Whisper parallel machbar
- **Lizenzen:** Nur Modelle/Stimmen mit kommerziell nutzbarer Lizenz (z. B. Apache 2.0) – vor Festlegung prüfen

### KI-Steckdose: Festlegungen Phase 2 (Stand 06.12.2026, Empfehlung des Architekt-Agenten)
- **Entwicklungsmodell:** `qwen3.5:9b` (Apache 2.0 laut Modellkarte) über Ollama ≥ 0.31.2 (installiert: 0.40.21). Gegenkandidat `gemma4:12b` (Apache 2.0, ihr Ruf als kreativer ist nicht gemessen). Entscheidung per Prompt-Testsuite, Wechsel nur über `config/ai.cfg`.
- **Ausgeschlossen:** Llama (Community License) und Gemma ≤ 3 (Gemma Terms of Use). Lizenztexte vor dem Release nochmal selbst prüfen.
- **Ollama-Aufruf** immer mit `format` (JSON-Schema), `think:false`, `stream:false`, `keep_alive`. Basis-URL `127.0.0.1` statt `localhost` (IPv6-Falle unter Windows).
- **`TextGen.generate(request) -> TextGenResult`** ist eine `await`-Coroutine, wirft nie, Fehler stehen im Result. Kein Streaming bis Phase 2b.
- **Drei Prüfstufen:** Adapter (HTTP/Parsing) → SchemaCheck → Spielregel-Validator. Einmal wiederholen, dann Fallback-Zeile aus dem NPC-Profil.
- **Mock-Adapter ist Pflicht:** Spiel und Tests laufen ohne Ollama.
- **Schema `npc_reply.v1`:** `say` (Pflicht) + `actions[]` mit `type`-Enum. Neue Aktion = Enum-Wert + Validator-Regel.
- **Regel:** Eine KI-Aktion mit Fakten des Spielers (z. B. Name) wird nur angenommen, wenn der Fakt wörtlich in der Spielereingabe steht und nur aus Buchstaben besteht.
- **Prompt-Tests:** Godot-Testszene headless, jeder Fall 3-mal, Ergebnis-JSON pro Modell und Datum in `tests/results/`.
- **Ausblick Auslieferung (Phase 5):** NobodyWho (EUPL-1.2, espeak-ng/GPL-Backend meiden) oder mitgelieferter `llama-server` (MIT); vorher Test mit Godot 4.7.

**Erste Messung (06.12.2026, RTX 5070, `qwen3.5:9b`, `think:false`, Schema aktiv):**
- Antwort-JSON war in 4 von 4 Fällen schema-gültig.
- **Warm: 0,4–0,6 s** pro Antwort. **Kalt (erster Aufruf nach Laden): 68,7 s.** Der Kaltstart ist ein Spielstart-Problem: `warm_up()` beim Start, großzügiger Timeout für den ersten Aufruf (nicht 20 s), im Spiel „Elda is thinking…“ anzeigen.
- **Kaltstart später (Schritt 3, Modell entladen, Datei im Windows-Cache): 6,9 s** bis zur ersten Antwort, inklusive Laden. Die 69 s waren das allererste Laden von der Platte. Ein frischer Neustart des PCs kann also wieder langsam sein.
- VRAM: ca. 8,2 GB belegt, davon ca. 1,8 GB durch andere Programme. Etwa 4 GB frei für Whisper.
- **Qualitätsbefund, der die Validator-Regel begründet:** Auf „Hi, I'm Tom“ setzte das Modell die Aktion `remember_player_name` mit dem Wert `"remember_player_name"` statt `"Tom"`. Ohne Validator wäre das im Spielzustand gelandet. Prompt muss das Feld `value` klarer erklären; Validator lehnt solche Werte ab.
- Antworten sind teils länger als 1–2 Sätze (Anna-Fall: Erzählertext mit Anführungszeichen). Prompt-Regel „kurz, keine Regieanweisungen“ nachschärfen und `max_words` im Validator erzwingen.
- **Spieler-Hardware ist schwächer** → später kleineres Modell oder Cloud-Fallback einplanen

### KI-Steckdose: Festlegungen Phase 2b – Spracherkennung (Stand 06.12.2026, Empfehlung des Architekt-Agenten)
- **`SpeechToText.transcribe(request) -> SttResult`**, await, wirft nie. Eingabe 16 kHz Mono PCM + `hint_words`, Ausgabe Text + `ErrorKind`. Mock-Adapter Pflicht, headless immer Mock.
- **Standard:** whisper.cpp `whisper-server` (MIT) als eigener Prozess, HTTP `127.0.0.1` (wie Ollama). Modell Whisper large-v3-turbo q5 (MIT) auf der GPU; Ersatz: small.en auf der CPU (Konfig-Wechsel, `config/ai.cfg [stt]`).
- **Plan B:** sherpa-onnx (Apache-2.0) + Parakeet TDT 0.6b (CC-BY-4.0, Namensnennung in den Credits; Lizenzangabe vor Release prüfen, NVIDIA-Seite nennt eine andere). GDExtension (godot-whisper) erst für die Auslieferung prüfen, deckt nur Godot ≤ 4.3 ab.
- **Eigennamen:** NPC- und Ortsnamen als `prompt` aus den Daten. Erkannter Text läuft durch denselben Validator wie getippter Text.
- **Aufnahme:** Mikrofon-Stream läuft ab Spielstart auf einem stummen Bus, Push-to-talk schneidet aus. Godot rechnet selbst auf 16 kHz Mono um. Zu kurze (< 0,3 s) oder stille Aufnahmen werden nicht geschickt (Whisper erfindet bei Stille Sätze).
- **RTX 50:** Offizielle Windows-CUDA-Binaries haben kein sm_120. Selbst bauen (CUDA ≥ 12.8, Arch 120), Vulkan oder CPU.
- **Zu messen (Schätzungen im Bericht nicht belegt):** STT-Latenz (Ziel < 0,7 s), VRAM neben Ollama, Namens-Trefferquote mit/ohne `prompt` (10 feste WAVs), erfundene Sätze bei Stille.
- **Messung CPU (06.12.2026, whisper.cpp b5907, 5,9 s Testsatz mit Windows-Stimme, Satz „Hi, I'm Tom. Is Elda the herbalist still up on the mountain?“):** `small.en` ca. 2,5 s (Elda als „Elder“, mit `prompt` „Elda“ richtig, aber „herbalist“ falsch); `large-v3-turbo-q5` ca. 11–14 s (mit `prompt` ebenfalls Wortsalat). Server startet in 1,6 s. **CPU reicht nicht für das Ziel < 0,7 s, GPU nötig.** Hinweise: der `prompt` ist kein Selbstläufer und muss mit echter Stimme getestet werden; offizielle CUDA-Binary (700 MB) kennt RTX 50 evtl. nicht
- **Messung GPU (CUDA-12.4-Binary läuft auf der RTX 5070 per JIT):** warm ca. 0,11–0,13 s für 5,9 s Sprache, mit `small.en` und mit `large-v3-turbo-q5` gleich schnell; VRAM ca. 1,8–1,9 GB (ohne Ollama gemessen). **Erste Anfrage nach Serverstart 12–30 s (JIT-Kompilierung) → beim Spielstart eine Aufwärm-Anfrage schicken.** Entscheidung: `large-v3-turbo-q5` auf der GPU als Standard (bessere Erkennung bei gleicher Geschwindigkeit). Offen: VRAM gleichzeitig mit Ollama, Test mit echter Stimme

### KI-Steckdose: Festlegungen Phase 2b – Sprachausgabe (Stand 07.12.2026, Empfehlung des Architekt-Agenten)
- **`TextToSpeech.synthesize(request) -> TtsResult`**, await, wirft nie. Eingabe: Text + logische Stimme (`voice` aus dem NPC-JSON); Ausgabe: WAV-Bytes + `ErrorKind`. Mock Pflicht, headless immer Mock. Zuordnung logische Stimme → Adapter-Stimme in `config/ai.cfg [tts.voices]`.
- **Standard (vorläufig, Messung offen):** Kyutai Pocket TTS (Code MIT, Gewichte CC-BY-4.0, kein espeak-ng), eigener Prozess, HTTP `127.0.0.1`, CPU (kein VRAM übrig).
- **Erlaubte Stimmen:** nur CC0/CC-BY (voice-donations, voice-zero, VCTK, alba). **Verboten:** `cosette`, `jean` (Expresso/EARS, CC-BY-NC). Eigene Stimmen nur mit schriftlicher Einwilligung. Credits: Kyutai + Stimmquellen nennen.
- **Latenz-Maß:** Zeit bis zum ersten Ton < 1 s; Antwort satzweise erzeugen und abspielen.
- **Plan B:** Kokoro-82M (Apache-2.0; Trainingsdaten teils synthetisch von geschlossenen Anbietern) über sherpa-onnx; espeak-ng (GPL) nur als getrennter Prozess.
- **Ausgeschlossen:** Piper (GPL-3.0), KittenTTS 2 (keine Open-Source-Lizenz), Orpheus (Llama-Lizenz), GPU-Modelle.
- **Offen vor Release:** Herkunft der Pocket-Trainingsdaten unbekannt; Lizenzen der Binary-Abhängigkeiten ungeprüft.
- **Messung (08.12.2026, Rust-Binary v3.3.0, `POST /tts` mit `text` + `voice_url`):** warm ca. 0,4 s für einen kurzen Satz, ca. 1,1 s für 26 Wörter; erster Aufruf je Stimme +1 s. Ausgabe 24 kHz/16 Bit Mono, Länge im WAV-Kopf ist falsch (Streaming). Gewichte lädt die Binary aus `kyutai/pocket-tts` (ca. 210 MB). **Ganze Kette (Spracherkennung → qwen → erster Satz gesprochen): 1,0–1,45 s, Median 1,35 s**

### Gerüchte und Weltzustand: Festlegungen Phase 3 (Stand 08.12.2026, Empfehlung des Architekt-Agenten)
- **Weltzustand** `WorldState` ist reine Daten (Ereignisse, Behauptungen, Wissen, Beziehungen, Spielernamen), nur ganze Zahlen, Speicherformat `world.v1`. Änderungen nur über `WorldRules`, jede Änderung erzeugt ein Ereignis mit `cause`.
- **Gerüchte** entstehen nur aus Spielertext: Regel-Vorfilter → Aufruf `claim_extract.v1` (feste Listen) → `ClaimValidator` (Name/Alias und Stichwort wörtlich im Text, keine Frage, Verneinung passend, max. 1 pro Nachricht). NPC-Antworten erzeugen nie Weltwissen.
- **Ausbreitung** ohne Sprachmodell und ohne Zufall: Takt alle 20 s, `gossip ≥ 50` und `belief ≥ 50`, eine Weitergabe pro NPC und Takt, Ziele aus `talks_to`. Keine Verzerrung in Phase 3.
- **Glaube:** `50 + trust/2 - skepticism/2`. Die betroffene Person senkt ihre Einstellung zum Urheber um `severity*20`; eine Verteidigung hebt sie um `severity*15`.
- **Prompt** bekommt `{knowledge}` (max. 3 Sätze aus Vorlagen) und `{attitude}` (per Regel). Feindseligkeit wirkt auch ohne Modell (Gespräch endet, Name rot).
- **Chronik** = reine Funktion über dem Ereignis-Log, Vorlagen als Daten, vorerst allwissend.
- **Server-Tauglichkeit:** IDs als Strings, Takte statt Bildwechsel, kein Zustand in Nodes. Netzwerk ausdrücklich nicht jetzt.
- **Messung (08.12.2026):** Gerüchte-Erkennung 51/54 richtig, 0 falsche Gerüchte, Median 0,5 s (18 Sätze × 3; Regeln wurden an einem Teil dieser Sätze nachgeschärft, echte Spielersprache wird schlechter abschneiden). Bram konfrontiert den Spieler in 3 von 3 Läufen.

## Erinnerung und Zurufe, Stand 08.12.2026
- **Begegnungsgedächtnis** in `WorldState.encounters` (Speicherformat `world.v2`, lädt auch `v1`): Zahl der Gespräche und die letzten 2 Sätze des Spielers wörtlich (max. 120 Zeichen). Keine Zusammenfassung durch das Modell. Geht nur in den Prompt, nie ins Weltwissen
- **Zurufe** beim Vorbeigehen: reine Funktion `NpcView.bark`, ohne Zufall und ohne Modell (Variante = Takt), Texte als Daten. Pause (45 s) nur in der Darstellung, jedes Gerücht wird je NPC höchstens einmal angesprochen
- **Spaß-Test auswerten:** `tests/playtest_report.tscn` liest das Spielprotokoll über feste Zeilenmarken (`PlayLog`)
- Gemessen: Prompt v3 18/18 (davon „erinnert sich an die Ziege“ 3/3), Median ca. 0,5 s
- Restrisiko: Worte des Spielers stehen jetzt im System-Prompt. Anführungs- und Klammerzeichen werden entfernt, der Prompt erklärt sie zu Zitaten; Aktionen prüft weiterhin der Validator

## Darstellung in 3D, Stand 09.12.2026
Wunsch des Entwicklers: 3D-Welt, langfristig MMO. Entscheidungsvorlage des `architect`:
- **Engine bleibt Godot 4.** Die Ordner `scripts/world|ai|speech|voice`, `data/` und `tests/` enthalten keine 2D-Typen. Unity/Unreal wären Neubau (grob 3–6 Monate bis zum heutigen Stand, geschätzt)
- **Stil:** Low-Poly, feste schräge Draufsicht. Assets nur CC0 (KayKit, Quaternius, Kenney). Mixamo meiden (Adobe-Bedingungen zu KI/ML unklar)
- **Trennung:** Verhalten eines NPCs steckt in `NpcActor` (ohne Darstellung), `npc.gd` (2D) und `npc3d.gd` (3D) zeigen es nur an
- **MMO** ist eine eigene, spätere Entscheidung: erst 3D-Dorf allein, dann Simulationskern, der nur Befehle annimmt und Ereignisse ausgibt, dann Koop mit Host (2–4 Spieler), Server erst danach. Tausende Spieler sind solo nicht realistisch
- **3D-Probelauf** (`scenes/main3d.tscn`, Grundformen): gleiche drei NPCs, Gerüchte, Stimme, Chronik. Messung (RTX 5070, Compatibility-Renderer, F3 zeigt Werte): 60 FPS, Spiel selbst 28 MB Grafikspeicher laut Godot. Gesamte Karte mit Ollama + Whisper + TTS + Spiel: 11,6 von 12,2 GB belegt, davon ca. 4,1 GB schon vor dem Start durch andere Programme (Browser, WoW u. a.). Es passt, ist aber eng. Offen: Messung mit echtem Gespräch und mit Forward+-Renderer
- **Verfolgerkamera und realistischere Optik (12.12.2026):** `player3d.gd` mit Kamera hinter der Figur (rechte Maustaste = umsehen, Mausrad = Zoom, Laufen relativ zur Kamera, Arm weicht Hindernissen aus). Licht/Himmel in `scenery3d.gd` (Himmel, weiche Schatten, Umgebungsverdunkelung, globale Beleuchtung, Filmic); wirkt nur mit Forward+, Start dann mit `--rendering-method forward_plus` (Projekt bleibt bei Compatibility)
- Messung Forward+ gegenüber Compatibility (gleiche Szene, alle KI-Dienste an): jeweils 60 FPS, Gesamtbelegung 11,5 GB von 12,2 GB (Spiel laut Godot 547 MB gegen 32 MB). Realistische Texturen und viele Modelle würden 2–4 GB zusätzlich brauchen: nur machbar mit geschlossenen Hintergrundprogrammen, kleinerem Sprachmodell oder KI auf einem Server
- **Realistische Figuren sind der teure Teil.** Mögliche Quellen mit klarer Lizenz (Lizenz vor Nutzung prüfen): Poly Haven und ambientCG (CC0, Texturen/Umgebungen/Props), MakeHuman (Ausgabe CC0, realistische Menschen), Quaternius Universal Animation Library (CC0) zum Animieren. Mixamo meiden
- **Erste echte Dateien (12.12.2026):** Poly-Haven-Texturen (1k, PBR, per Triplanar auf Boden, Wände, Dächer, Pflaster) und Himmelsbild, dazu die Quaternius-Puppe mit Skelett und Animationen (Idle, Walk). Alle CC0, Herkunft in `assets/LICENSES.md`, Nachladen mit `tools/fetch_assets.ps1`. Die Puppe ist stilisiert, nicht realistisch. Realistische Menschen bleiben offen (Quaternius „Universal Base Characters“ ist laut Beschreibung stilisiert, MakeHuman ungeprüft)
- Messung mit allen KI-Diensten und Forward+: 60 FPS, Spiel laut Godot 601 MB Grafikspeicher, Gesamtbelegung der Karte 9,3 von 12,2 GB (andere Programme dabei geschlossen). Die Gesamtbelegung schwankt um mehrere GB je nachdem, was nebenher offen ist
- **Realistische Menschen (12.12.2026, Test bestanden):** MakeHuman/MPFB2 in Blender, per Skript (`tools/blender/make_characters.py`): 4 Figuren (Elda, Mira, Bram, Spieler) mit Haut, Haaren, Kleidung, 1024-px-Texturen, je ca. 6 MB. Nur CC0-Teile. Die Quaternius-Animationen laufen darauf über Godots Humanoid-Zuordnung (`tools/bonemap_*.tres`). Voraussetzungen, die erst gefunden werden mussten: Figur muss im T-Pose als Ruhepose exportiert werden (Quaternius ist T-Pose), Skelett und Körper gemeinsam anheben (das Add-on hebt sonst nur das Netz), Positionsspuren und Fingerspuren der Animationen weglassen (sonst verzerrt sich die Figur). Grenzen: Finger starr, kein Gesicht animiert, Kleidung ist modern (MakeHuman-Logo-Shirt), Haare einfach. Messung Forward+: 60 FPS, Spiel 721 MB Grafikspeicher (vorher 601 MB)
- **Requisiten ohne Epic-Account (12.12.2026):** 16 Poly-Haven-Modelle (Fässer, Kisten, Eimer, Bank, Laterne, Baumstümpfe, Felsen, Farn), 49 MB, CC0, per `tools/fetch_assets.ps1`, platziert in `scenery3d.gd` (`PROPS`). Poly-Haven-Bäume sind für Spiele unbrauchbar (fir_tree_01 465 MB, pine_tree_01 914 MB), darum bleiben die Low-Poly-Bäume. Häuser: kein freies realistisches Dorfhaus gefunden
- Offene Fragen für den Entwickler: Kameraperspektive, Ziel-Hardware der Spieler (8-GB-Karten brauchen kleineres Modell oder Server-KI), ob die Solo-V1 vor dem Online-Teil bleibt

## Bekannte Risiken
- MMO als Erstprojekt zu groß → Solo-V1
- Zu viele Mechaniken → Kern = Sprache + Gerüchte + Chronik, Rest optional
- Spaß erst spät getestet → Wow-Moment-Prototyp früh
- Unvorhersehbares schwer zu testen → fester Seed, automatisierte Prompt-Tests
- Emergenz kann langweilig sein → KI-Regisseur
- Spieler sehen Kettenreaktionen nicht → Chronik
- Spieler manipulieren NPCs per Chat/Sprache → Validator, harte Regeln
- LLM-NPCs klingen alle gleich → kurze Antworten, starke Profile, **eigene Stimme pro NPC**
- **Sprach-Latenz:** Spracherkennung + Modell + Sprachausgabe ≈ 2–5 s → früh messen, Wartezeit im Spiel überbrücken
- **Erkennungsfehler** (Namen, Akzente) → tolerante Zuordnung, Text-Eingabe als Ausweg
- Ollama-Installation für Spieler unzumutbar → KI-Steckdose, später eingebautes Plugin

## Koop-Netzwerk B0, Stand 12.12.2026 (Empfehlung des Architekt-Agenten, vom Entwickler als Plan übernommen)
- Godot High-Level-Multiplayer über ENet. Host = Server und Spieler im selben Prozess (peer 1); der Entwickler hostet in der Beta immer. Clients rendern nur und senden/empfangen Eingabe und Audio. KI-Dienste laufen nur beim Host.
- Verbindung: Portfreigabe (UDP) am Router des Hosts; bei DS-Lite/CGNAT Tailscale (Personal gratis bis 6 Nutzer, laut Preisseite nichtkommerziell, vor Nutzung prüfen). Kein Relay, kein Matchmaking in der Beta.
- Vertrag: Befehle Client→Host, Ereignisse Host→Clients, als versionierte Dictionaries. Absender kommt aus `get_remote_sender_id()`, nie vom Client. Der Host-Spieler nimmt denselben Weg (`call_local`), Solo läuft über Loopback. Dedizierter Server später = derselbe Code mit `--server`, headless, ohne lokalen Spieler.
- Autorität: Weltzustand, NPC-Gespräche, KI, Speichern nur beim Host. Bewegung bis B3 beim Client (Koop unter Freunden); ab Handel/Kampf liegt alles mit Wert beim Host.
- Sprache (B1): PCM 16 kHz Mono in 0,25-s-Stücken während des Sprechens zum Host, TTS satzweise zurück (PCM) plus Text für Untertitel. Kompression erst nach Messung (μ-law, dann Opus/two-voip-godot-4, vorher mit Godot 4.7 testen). Latenz/Bandbreite sind gerechnet, nicht gemessen.
- Größte Arbeit in B0 ist nicht das Netz, sondern das Herauslösen eines Simulationskerns: `World` und `NpcActor` nehmen heute genau einen Spieler an (`PLAYER_ID := "p1"`) und greifen auf UI-Knoten zu.
- Risiken: DS-Lite beim Host; Last auf dem Host (VRAM 9,3–11,5 GB plus Server); Ollama bearbeitet Gespräche nacheinander (Warteschlange in B1); Uplink der Clients; Godot-4.7-Eigenheiten bei Multiplayer-Tests in einem Prozess.

## Lagen statt Aufträge (Beschluss 12.12.2026, Empfehlung Opus-Berater)
- Feste Aufträge pro Spieler (Botengänge, „töte N“) passen nicht in eine geteilte, dynamische Welt (Wiederholung, Inflation, jeder Spieler bekommt seine eigene Kopie desselben Problems). Sie entfallen.
- Stattdessen **Lagen**: Regel-Vorlagen in `data/world/situations.json` (Auslöser, Lösung, Frist, Folgen bei Erfolg und bei Ablauf, Beiträge), ausgelöst nur vom Weltzustand (`facts`, `stocks`, `pressure`, Beziehungen zwischen NPCs), mit Seed, ohne Modell.
- Eine Lage gilt **einmal pro Welt**, nicht pro Spieler. Kein Annehmen: wer handelt, trägt bei. Beiträge vom Host geprüft, pro Spieler gedeckelt, sichtbar in der Chronik.
- **Jede Lage endet mit bleibender Folge**, auch wenn niemand hilft (Scheitern ist Inhalt).
- Endliche Welt-Zahlen: NPC-Vorrat (`stocks`), NPC-Kasse (`purses`), Druck je Zone (`pressure`). Belohnungen kommen aus der Kasse eines NPCs und als Beziehung, nie aus dem Nichts.
- Das Sprachmodell bekommt Lagen nur als Text und darf um Hilfe bitten, aber nichts auslösen oder belohnen.
- Persönliche Fäden (Einstieg, Versprechen) bleiben pro Spieler. Sprache als Mechanik: Verhör („Who told you?“) und Versprechen.
- Skalierung: Druckraten wachsen mit der Zahl aktiver Spieler; Lagen gelten pro Welt-Instanz.
- Gestrichen: Botengänge von Laden zu Laden, Töte-N-Zähler, Münzbelohnung aus dem Nichts, Ketten über `quest_done`.
- Offen: Balancing (Raten, Fristen) ist geschätzt, braucht Langläufe mit mehreren Seeds.

## Lebendige Natur (Empfehlung Opus-Berater, 12.12.2026)
- Eigene Simulation `Ecology` im WorldState, nur beim Host, je Welttakt gestaffelt (Takt ≤ 2 ms). Detailstufen: Bodendecke und Hasen nur als Zahl pro Kachel (8×8 m), Rehe als Herden, Wölfe einzeln in Rudeln (mit Namen), Bäume als Einträge (≤ 600).
- Zufall: zustandsloser Würfel `Dice.roll(seed, tick, stream, id)` mit eigener Ganzzahl-Hash-Funktion (nicht Godots `hash()`). Seed pro Partie, Zustand ist die Wahrheit, wiederholbar nur in Tests. Nur ganze Zahlen im Zustand (Dezimeter, Takte). Kampf bleibt ohne Zufall.
- Darstellung nur aus dem Zustand (MultiMesh je Art/Stufe, Skalierung nach Alter); CombatObstacles aus dem Zustand.
- Tiere kommen nur in Spielernähe (ca. 60 m) ins CombatSim und werden danach zurückgeschrieben; Tod ist endgültig, Nachschub durch Geburt und Zuwanderung vom Talrand.
- Gegenkräfte: logistisches Wachstum, Obergrenzen pro Kachel und Art, Zuwanderung als Untergrenze, Änderung pro Takt gedeckelt. Pflicht: Langlauf-Tests (20 Seeds × 100 Tage) mit festen Bändern.
- Kopplung: farm-Druck aus hungrigen Wölfen in Hofnähe, Holz-Vorrat aus Totholz/Fällen, Lagen lesen Natur-Fakten; das Sprachmodell bekommt Natur nur als Text.
- Netz/Speichern: Flora und Fauna nicht im allgemeinen Schnappschuss, sondern beim Beitritt einmal ganz, dann als Änderungen pro Öko-Takt; nur bemerkenswerte Natur-Ereignisse in `events`.
- Etappen: 1 Flora als Zustand, 2 Flora-Dynamik + Langlauf, 3 Fauna/Rudel, 4 Materialisieren im Kampf, 5 Kopplung mit Lagen. Voraussetzung: Gelände/Karte (Terrain3D steht).
