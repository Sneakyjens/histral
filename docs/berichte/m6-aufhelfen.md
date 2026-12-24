## 24.12.2026 · Vertretung: Gefallenen aufhelfen (zweiter Teil von M6, vom Entwickler freigegeben)

- **Regeln:** Neuer Block `revive` in `data/world/combat.json`, Ablauf in `CombatSim`. Bei 0 Leben geht man zu Boden, wenn im Umkreis von 40 m noch jemand steht, sonst wacht man wie bisher sofort im Dorf auf. Am Boden: keine Bewegung, kein Schlag, kein Essen, keine Bisse. Nach 30 s oder wenn man selbst E hält (1,2 s), wacht man im Dorf auf.
- **Aufhelfen:** Daneben stehen (2,2 m) und E drei Sekunden halten. Biss, Weglaufen, Schlag, Rolle oder Loslassen brechen ab, danach beginnt es von vorn. Solange jemand hilft, steht die Frist still. Man steht mit 15 Leben auf, 1,5 s unverwundbar.
- **Heilen:** Die Fertigkeit gibt bis 30 Leben und braucht bis zu 40 % weniger Zeit. Ein Bündel Kräuter im Beutel wird immer verbraucht und gibt so viel dazu wie beim Versorgen (20 bis 40). Aufhelfen übt Heilen (15 Punkte) und hinterlässt das Ereignis `revive`.
- **Server entscheidet:** Clients melden nur „E gehalten“ und „aufgeben“. Wer liegt, wird auf dem Host festgehalten, auch wenn sein Rechner andere Orte meldet. Wer sich liegend trennt oder einen Absturz erlebt, kommt mit vollem Leben im Dorf zurück. Geht der Helfer, läuft die Frist weiter.
- **Darstellung:** Liegen, Knien und Aufstehen aus vorhandenen Animationen, Restzeit am Namensschild, Hinweis mit Balken in `scripts/combat/revive_prompt.gd` (nur Farben und Schriften aus `UiTheme`). Dateien der Oberfläche blieben unberührt.
- **Netzprotokoll 7.** `Histral-Freunde.zip` hat Protokoll 6 und passt nur zu sich selbst.
- **Gemessen** mit der Nachstellung aus `pack_test`, je 30 Kämpfe, zu zweit ohne Ausrüstung. „Beide“ heißt: gewonnen, und niemand musste ins Dorf.

| Rudel | Verhalten | Siege | Beide | Ins Dorf |
|---|---|---|---|---|
| 4 Wölfe | ohne Aufhelfen | 29 | 21 | 10 |
| 4 Wölfe | aufhelfen, wenn kein Wolf nah ist | 28 | 28 | 4 |
| 4 Wölfe | sofort aufhelfen | 21 | 21 | 18 |
| 6 Wölfe | ohne Aufhelfen | 9 | 2 | 49 |
| 6 Wölfe | aufhelfen, wenn kein Wolf nah ist | 9 | 9 | 42 |
| 6 Wölfe | sofort aufhelfen | 2 | 2 | 56 |

- **Folgerung:** Das Rudel wird nicht leichter, Aufhelfen bringt keine zusätzlichen Siege. Es lohnt sich, weil beide am Ort bleiben. Mitten unter den Wölfen zu knien schadet. Alle alten Zahlen aus `pack_test` sind unverändert.
- **Neue Tests:** `revive_test` (im Gesamtlauf), `coop_revive_test` (Port 7799, beide Richtungen, Schummeln, Aufgeben, Trennen am Boden und Rückkehr), Bilder `tests/screenshot_revive.tscn`.
- **Test berichtigt:** `pack_test` hielt beim Beenden eine Simulation im Speicher fest, dadurch meldete der Gesamtlauf ein Leck. Keine Erwartung geändert.
- **Prüfung:** Gesamtlauf am Endstand 46 von 47. `model_paths_test` schlägt in der Arbeitskopie fehl, weil die Sprachmodelle nicht in Git liegen. Bitte nach dem Zusammenführen in der Hauptkopie wiederholen. `projects_test` meldet unter Last manchmal ein Leck durch noch laufende Tonspuren beim Beenden (3 von 6 Läufen, die Prüfungen selbst bestehen immer). Die beiden letzten Gesamtläufe waren dort sauber. Ob das schon vorher so war, ist nicht geprüft. Servertest mit 16 Bots ohne Fehler, Rechenschritt meist 2 bis 6 ms, zweimal rund 22 bis 34 ms, längster Aussetzer mit 16 Spielern 148 ms, im Lauf davor 334 ms, als nebenher ein anderer Test lief. Ein Vergleichslauf ohne diese Änderung fehlt. `coop_revive_test` am Endstand ohne Fehler. `coop_pack_test`, `coopfight_test` und `coop_herbs_test` ohne Fehler, danach kam nur eine Abfrage für Server ohne Spielfigur dazu. Bilder angesehen.
- **Offen:** Nicht von Menschen gespielt. Die Spielfiguren der Nachstellung nutzen keine Kräuter und keine Fertigkeit. Fällt man in einem Gespräch, muss man es erst mit Esc schließen, bevor E zum Aufgeben wirkt. Kein eigener Ton. Die Einstiegshilfe unten im Bild bleibt am Boden stehen, weil sie zur Oberfläche gehört. Windows-Version nicht neu gebaut.
