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
- **Spieler-Hardware ist schwächer** → später kleineres Modell oder Cloud-Fallback einplanen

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
