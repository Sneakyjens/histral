# Optimierungen bis zum Beta-Release

Bewertung durch einen MMORPG-Bewertungsagenten (Opus, nur lesend), Stand 12.12.2026. Koop-Test mit echten Spielern ist bewusst nachrangig.
Aufwand: S = bis 4 h, M = 4–10 h, L = 10+ h. Mit **[Annahme]** markierte Punkte hat der Agent nicht im Code geprüft.

## Kernbefund
- Technisch sauber (Host entscheidet, KI schlägt nur vor, viele Tests). Es fehlt der **rote Faden**: kein Fortschritt, Waren ohne Nutzen, nur 2 Aufträge, Wow-Moment (Gerüchte) wird nicht angeleitet.
- Die Regeln haben zu wenige Ausgänge: die KI entscheidet fast nie etwas, das man spürt. Mehr Unvorhersehbarkeit kommt aus **mehr Regel-Hebeln** und kontrolliertem Zufall (Seed), nicht aus freierer KI.
- Beta-Politur zuerst an der **Spielschleife rund ums Reden**, nicht an weiterem Kampf-Feinschliff.

## 1. Bewertung (1 = sehr gut, 5 = mangelhaft)
| Bereich | Note | Kern |
|---|---|---|
| NPC-Gespräche/Sprache | 2 | Stärke des Spiels; Handel nur per Schlüsselwort, wütende NPCs ohne Versöhnung |
| Kampf | 3 | gutes Gerüst, 1 Gegnertyp; Wölfe laufen durch Häuser; Zielen über Laufrichtung |
| Bewegung/Kamera | 3 | Umsehen nur mit rechter Maustaste, Schlag nicht zur Kamerarichtung |
| Audio | 3 | gute Stimmen/Treffer; keine Musik/Ambiente, Platzhalter für Schwung/Rolle |
| Grafik | 3 | Stilmix realistische Menschen + stilisierte Kits; Standard-Renderer Compatibility |
| Netcode/Stabilität | 3 | kompletter Schnappschuss bei jeder Änderung, `events` wachsen endlos |
| Performance | 3 | ca. 11,5 von 12 GB VRAM, Kaltstart bis 69 s, Speichern bei fast jeder Änderung |
| Speichern | 3 | atomar, aber Leben/Position fehlen, ein Spielstand |
| Quests | 4 | gute Engine, nur 2 Aufträge (beide Elda), „Set it right“ oft unsichtbar |
| Handel/Wirtschaft | 4 | sicher gebaut, aber Waren ohne Nutzen, endlose Münzen |
| Welt/Content | 4 | 44×44 m, 3 NPCs, nach 15–20 Min. gesehen **[Annahme]** |
| UI/UX/Onboarding | 4 | kein Tutorial, kein Pausemenü, F10 löscht Spielstand ohne Rückfrage |
| Immersion | 4 | starke Stimmen; NPCs statisch, kein Tag/Nacht, keine Musik, drehen sich nicht zum Spieler |
| Spieldynamik durch KI | 4 | Gerüchtekette funktioniert, aber deterministisch und eng (ein Verteiler: Mira) |
| Fortschritt/Ausrüstung | 5 | nicht vorhanden; Leben regeneriert nie |

## 2. Maßnahmen
### P0 – Muss vor Beta
1. **Geführter Einstieg** (M): Elda ruft, gestufte Hinweise (E → Ctrl sprechen → weitererzählen → J), Fortschritts-Flag in `WorldState`.
2. **Pausemenü + Einstellungen** (M): Esc; Lautstärke-Busse, Maus, Mikrofon, FOV in `user://settings.cfg`; F10 mit Rückfrage dorthin, F9 nur Debug.
3. **Heilung + Nutzen der Waren** (M): Regeneration in sicherer Zone, Brot/Fisch essbar (Client-Befehl `use`).
4. **Wölfe mit Hindernissen** (M): NavigationRegion3D oder billig: Spawns ohne Hindernis dazwischen.
5. **6–8 Aufträge, alle NPCs als Geber** (L): neue Zielarten `have_item`, `kill`, positives `told_claim`; „Set it right“ auch durch NPC-Gerüchte auslösbar.
6. **Schnappschuss entschlacken** (S–M): `events` kürzen, Speichern bündeln (max. alle 5 s), Broadcast pro Frame bündeln.
7. **KI-Ausfall sichtbar** (S): Status „Voice ready/loading/offline“, Rückfall auf Tippen.
8. **Tester-Doku korrigieren** (S): `docs/koop-testen.md` veraltet (Wolf, Paket, Rolle).
9. **I1 NPCs wenden sich zu und sprechen sichtbar** (S–M): Drehen, `Idle_Talking` solange Stimme läuft, Kamera im Dialog näher.
10. **I2 Ambiente + Musik** (M): Vögel, Mühlrad, ruhige Musik, Ducking beim Sprechen (CC0-Download braucht Freigabe).
11. **I3 Bruchloser Einstieg** (S): Ladebild mit Modellfortschritt, Kamera-Einflug, Elda ruft per Stimme.
12. **D1 Geglaubte Behauptungen wirken auf NPC-Beziehungen und Preise** (M): Zuhörer ändert `regard` zum Betroffenen, Laden reagiert (Preis/Weigerung), Prompt-Hinweis. Größter Hebel.
13. **D2 Gerüchte mit Wahrscheinlichkeit + gespeichertem Seed** (S–M): reproduzierbar, aber jede Partie anders; 4./5. NPC.

### P1 – Sollte
- Zielen über Kamera/weiches Anvisieren (S–M)
- Leichter Fortschritt: kaufbare Ausrüstung (`slot`/`bonus`), Ruf „Valley standing“ (L)
- Versöhnung wütender NPCs durch Entschuldigung + Geschenk (M)
- Spielerzustand speichern, `world.v3` (S)
- HUD aus einem Guss: Lebensbalken, Symbole, dauerhafte Auftragsliste (M)
- Stil-Entscheidung Figuren, Empfehlung stilisiert (M)
- Zweiter Gegnertyp / Rudelverhalten (M)
- I4 Tagesabläufe + Tag/Nacht (L)
- I5 Gerüchte sichtbar machen: Zurufe mit Stimme, tratschende NPCs, Chronik als Buch (M)
- I6 Reaktionen ohne Gespräch: Hinterherschauen, Winken, Zuruf bei Kampf (M)
- I7 Gesprächsfluss: Füllsatz statt „...“, Unterbrechung als Prompt-Kontext (S–M)
- D3 Dynamische Ereignisse aus Vorlagen (`data/world/events.json`) (M–L)
- D4 Wahrheit vs. Lüge: Lügen können auffliegen (M)
- D5 Aufträge aus geprüften Vorlagen, KI formuliert nur (L)
- D6 Überreden/Feilschen: Aktion `offer_discount` 0–20 % im Schema v2 (M)

### P2 – Nice-to-have
Sprinten, Tag/Nacht-Kopplung, mehrere Spielstände, Gesprächsverlauf scrollbar, Forward+ mit Rückfall, Sprechtaste belegbar, Wetter, Ambient-Wesen, HUD fast weg, NPC-Ziele/Fraktionen, Versprechen als Claims, Start-Szenario per Seed.

## 3. Etappen (je ca. 1–2 Wochen)
1. **Rahmen:** Pausemenü, Schnappschuss/Speichern, KI-Status, Doku, D2. *Ziel:* Esc-Menü mit Mikro/Lautstärke; Snapshot nach 30 Min. unter Grenzwert; ohne Ollama „AI offline“ und Tippen geht; zwei Seeds → zwei Wege.
2. **Schleife schließen:** Heilung, Essen, Wölfe mit Hindernissen, D1. *Ziel:* Brot kaufen, essen, heilen; kein Wolf durch Haus; „Mira glaubt Bram betrügt → Preis sinkt“ als Test.
3. **Aufträge:** 6+ Aufträge, Versöhnung, D4, D6. *Ziel:* `quest_test` für `have_item`/`kill`; aufgeflogene Lüge senkt `trust` bei zwei NPCs; Rabatt ≤ 20 % nur bei warmer Beziehung.
4. **Einstieg:** geführter Einstieg, I1, I2, I3, HUD. *Ziel:* Unbeteiligter Tester schafft in 10 Min. sprechen, Namen nennen, Gerücht streuen, Chronik öffnen (`playtest_report`).
5. **Wachstum und Gefühl:** Zielen, Ausrüstung, Spielerzustand, I6, I7, D3, Musik. *Ziel:* Ausrüstung ändert Schaden/Leben messbar; in 30 Min. ≥ 2 Weltereignisse, die NPCs weitererzählen.
6. **Stil und Abnahme:** Figurenstil, zweiter Gegner, I4, I5, D5 (ggf. eigene Etappe 7), Paket neu bauen, einmal von Hand durchspielen. *Ziel:* VRAM ≤ 11 GB, ein aus dem Zustand erzeugter Auftrag läuft durch.

Etappen 1–4 (ca. 6–8 Wochen) machen das Spiel betafähig. Wenn Zeit knapp ist: **D1 + D2 + D3** (ca. 20–30 h) bringen den Großteil der spürbaren Unvorhersehbarkeit.

## 4. Größte Risiken
1. **Onboarding:** Wow-Moment hängt am aktiven Lästern und Zurückkommen. → geführter Einstieg, Aufträge zum Weitererzählen, Protokoll-Messung.
2. **Host-Hardware/KI-Kette:** 11,5/12 GB VRAM, Kaltstart, drei externe Prozesse. → Statusanzeige, Rückfall Tippen, „Bekannte Probleme“.
3. **Flache Schleife jenseits des Redens:** keine Heilung/Nutzen/Fortschritt. → Etappen 2, 3, 5; klein bleiben.
4. **KI-Fehlverhalten als Bug erlebt:** Handel nicht erkannt, Name nicht gemerkt, NPC sagt „verkauft“ ohne Wirkung. → sichtbare UI-Meldung („−3 coins, +1 bread“), mehr Fälle in `prompt_cases.json`.
5. **Koop-Stabilität über Zeit:** voller Schnappschuss, wachsende `events`. → 60-Min-Dauertest mit zwei Prozessen.
6. **Wow nutzt sich ab:** zweiter Durchgang zeigt dieselbe Kette. → D1–D3, Protokoll: wie viele verschiedene Ereignisketten pro Tester.

**Abbruchgründe in den ersten 10 Minuten:** lange/ausbleibende erste Antwort, kein Ziel nach dem Gruß, Wolf durch Wand, Leben erholt sich nicht, Esc tut nichts, Schlag zeigt nicht zur Kamera, versehentliches F10, NPCs mit dem Rücken zum Spieler, Stille.

## 5. Ehrliche Bestandsaufnahme „Spieldynamik durch KI“
- **Wirklich emergent:** Gerüchte wandern mit Glaubwürdigkeit (`belief = 50 + trust/2 − skepticism/2`), Urheber wandert mit, Betroffene reagieren; Erinnerung und Zurufe; freie Sprache → Behauptungen.
- **Eng/vorab festgelegt:** nur Mira gibt Gerüchte weiter (gossip ≥ 50); 4 Prädikate über 3 NPCs; geglaubte Gerüchte ändern nur das Verhältnis Betroffener → Urheber; feste Preise und Aufträge; Welt handelt nie von selbst; Handel per Schlüsselwort.
- **Fehlende Spielerhandlungen:** überreden, drohen, Versprechen geben/brechen, Gerüchte gezielt stoppen, NPCs gegeneinander ausspielen.
- Widerspruch zum Konzept: „keine fixen Questgeber“ und „Gerüchte beeinflussen Preise“ sind im Code noch nicht umgesetzt (→ D1, D5).

## 6. Immersive Welt und Karte (Nachtrag, Note 4–5)
**Ist-Stand:** flacher Boden 40×40 m, unsichtbare Wände bei ±21 m, Layout hängt an der alten 2D-Szene (`SCENERY_2D`), kein Gelände/Wegenetz/Landmarke/Karte/Kompass/NavMesh, kein `addons/`. Gerüchte-Takt ohne Raumbezug. In 30 s ist alles abgelaufen.

**Empfehlung:** spielbar ca. **200×200 m** (Fluss als Rückgrat) plus nicht begehbarer Kulissenring bis ca. 400 m. Faustregel: alle 30–50 m etwas Interessantes (12–20 Punkte). Nicht größer (Streaming, dünne NPC-Dichte).

**Zonen:** (1) Dorfkern ca. 50 m, sicher, Brunnenplatz als Gerüchte-Treffpunkt; (2) Mühle am Bach 40–60 m entfernt, Bram zieht hierher, Brücke als Landmarke; (3) Weiden/Hof mit 4. NPC (Schäfer); (4) Waldrand → Wolfswald mit Gefahrengefälle bis Rudel/Alpha; (5) Anhöhe mit Turmruine/Steinkreis, überall sichtbar, mit Geheimnis; (6) Ränder aus Hängen, Wald, Fluss statt Glaswänden.

### P0
- **W1 Karte vom 2D-Layout lösen + Terrain mit Höhen** (L, 12–18 h): `data/world/map.json` (Orte, NPC-Plätze, Spawns, Wege). Terrain zuerst per Heightmap-PNG → `HeightMapShape3D` + ein Mesh (ca. 256²); Terrain3D-Addon erst später (Lizenz prüfen, Upgrade-Risiko 4.7). `CombatSim` bleibt x/z-2D, Höhe kommt aus Controller/View.
- **W2 Natürliche Grenzen** (M): Hänge, Felsen, Wald, Fluss; Kollision nur als Sicherung dahinter. *Abh.: W1*
- **W3 NavMesh für Wölfe/NPCs** (M): einmal backen, Host berechnet Wegpunkte (geht mit P0 4 auf). *Abh.: W1*
- **W4 Wegenetz + Sichtachsen** (M): Hauptweg Dorf → Brücke/Mühle → Hof → Waldrand, Landmarke von Dorfplatz und Brücke sichtbar, Wegweiser. *Abh.: W1*

### P1
- **W5 Kompass-Leiste mit Markern** (M): Auftragsziele, Landmarke, nur **kennengelernte** NPCs (`encounters`) bekommen Marker. *Abh.: W1, Aufträge*
- **W6 Weltkarte (M) als Pergament mit Nebel** (M–L): Zellen ca. 20 m pro Spieler in `WorldState` (`world.v3`), Aufträge/Gerüchte als Notizen am Ort. *Abh.: W1, W5*
- **W7 Erkundungsanreize** (M): 6–10 Fundorte in `map.json`, Befehl `pickup` (Host prüft, einmal pro Spieler); ein Fund kann eine Behauptung wahr machen (z. B. falscher Mehlsack → `cheats_customers`). *Abh.: W1, D4*
- **W8 Gefahrengefälle** (S–M): Spawn-Gruppen pro Zone, `leash`/`aggro` pro Zone, sichere Zone je Ort statt nur um den Ursprung.

### P2
Schnellreise/Rast am Lagerfeuer, Minimap (nur bei Tester-Klagen), Höhlen/Ruinen-Inneres, Wetter/Tag-Nacht (siehe I4/I8).

### Technik bei 200 m
- Kein Streaming nötig; `visibility_range_end` (60–80 m) und MultiMesh für Gras/Büsche/Bäume statt Einzel-Nodes (`_scatter_nature` erzeugt Einzel-Nodes **[Annahme]**).
- VRAM-Engpass sind Texturen: Terrain höchstens 2K, Spiel unter ca. 1,5 GB, mit F3 vorher/nachher messen; SDFGI aus.
- Netz: nur aktive/nahe Wölfe senden (< ca. 60 m); `_plausible` in `player_sync.gd` an neue Weltgröße anpassen **[Annahme]**.
- Assets: Quaternius/Kenney/Poly Haven (CC0) reichen für Terrain-Texturen, Felsen, Bäume, Brücke, Ruine.

### Zusammenspiel mit NPCs und Gerüchten (der eigentliche Gewinn)
- **Raum macht Gerüchte räumlich:** Weitergabe, wenn sich zwei NPCs im Tagesablauf treffen (Brunnen morgens, Gasthaus abends). Der Spieler kann ein Gerücht **überholen** (zur Mühle laufen und Bram warnen, Mira aufhalten). Regel bleibt deterministisch (Begegnung = Ereignis). *Abh.: I4, W3*
- Abgelegene NPCs erfahren Neuigkeiten spät → Aufträge „bring die Nachricht hin“ (D5). Wolfsangriff am Hof ist ein Ereignis, das dort entsteht und ins Dorf wandert (D3). Tageszeit + Ort = Erreichbarkeit; Kompass zeigt, wo ein bekannter NPC gerade ist.

### Einordnung in die Etappen
- **Etappe 2:** + W1 (Heightmap), W3. *Ziel:* Spieler und Wölfe auf Höhen, kein Wolf durch Haus/Hang, Karte aus `map.json`.
- **Etappe 3:** + W2, W4, W8. *Ziel:* Tal mit 5 Zonen ohne unsichtbare Wand begehbar, Bram an der Mühle, Spiel-VRAM < 1,5 GB.
- **Etappe 4:** + W5. *Ziel:* „Know the valley“ führt per Kompass zur Mühle; Tester findet Bram in < 2 Min.
- **Etappe 5:** + W7. *Ziel:* 6+ Fundorte, mindestens einer macht eine Behauptung nachweisbar wahr (`world_test`).
- **Etappe 6:** + W6, räumliche Gerüchte mit I4. *Ziel:* Gerücht nachweislich „überholbar“.

**Aufwand W1–W8:** ca. 45–70 h (4–6 Wochen bei 10–12 h/Woche). Bei knapper Zeit reichen **W1 + W2 + W4 + W5** (ca. 25–35 h) für „Tal statt Testraum“.
