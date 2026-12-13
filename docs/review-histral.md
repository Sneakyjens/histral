# Histral · Review und Qualitätsmaßstab

13. Dezember 2026 · [Umsetzungsplan](studio-plan.md) · [Claude-Aufträge](claude-pakete.md) · [Spielanleitung](koop-testen.md)

## Urteil

**Die Simulation behalten und das Dorf als zusammenhängende spielbare Szene ausarbeiten.** Das stärkste Erlebnis entsteht, wenn ein Besucher eine Unstimmigkeit entdeckt, sich eine eigene Meinung bildet und später erfährt, was aus den eigenen Worten geworden ist. Ein kompletter Neubau würde die bereits prüfbaren Regeln für Erinnerung, Handel und Natur erneut benötigen. Der größte Abstand zur angestrebten Qualität liegt derzeit bei glaubwürdigen Figuren, unverwechselbaren Räumen, verlässlicher Gesprächsführung und dem Betrieb einer gemeinsamen Welt.

Grundlage dieses Reviews sind der zugängliche lokale Claude-Code-Verlauf, Projektanweisungen, Konzept, vorhandene Bildstände, Code, Spielstände in isolierten Prüfungen und eigene Läufe. Der frühere separate Claude-Chat lag nicht vor. Die historischen Notizen dokumentieren mehrere überholte Stände. Das ist keine Einzelabnahme jeder Datei, aller Kombinationen oder aller Assets.

## Was „2027“ hier bedeutet

Ein künftiger Studiostandard lässt sich nicht verifizieren. Die folgenden Ziele sind projektbezogene Ableitungen aus öffentlich dokumentierten Verfahren etablierter Studios.

| Beobachtung | Schluss für Histral |
|---|---|
| Square Enix nennt für [Dawntrail](https://na.finalfantasyxiv.com/dawntrail/system/) unter anderem Oberflächen, Figuren, Licht und Schatten. Das [Benchmark-Programm](https://na.finalfantasyxiv.com/benchmark/index.html) macht Leistung nachvollziehbar. | Figuren und Umgebung müssen im Gespräch zusammenpassen. Feste Kameraorte und gemessene Bildzeiten gehören gemeinsam zur Abnahme. |
| ArenaNet beschreibt [dynamische Ereignisse](https://www.guildwars2.com/en-gb/the-game/dynamic-events/) mit gemeinsamen Beiträgen und unterschiedlichen Folgen. | Wer Brot backt und es verschenkt, hilft auch ohne vorher akzeptierte Aufgabe. Unterlassene Hilfe muss verständliche Folgen haben. |
| Blizzard erläutert [HUD und Zugänglichkeit](https://worldofwarcraft.blizzard.com/en-us/news/23876525/accessibility-updates-in-dragonflight). Microsoft beschreibt [Zugang über Text, Bild, Eingaben und Ton](https://learn.microsoft.com/en-us/windows/uwp/gaming/accessibility-for-games). | Aktuelle Handlung am Objekt, weitere Details in J. Freie Texteingabe bei fehlender Stimme, getrennte Pegel, reduzierte Kamerabewegung. Größen- und Kontrastoptionen bleiben offen. |
| Blizzard beschreibt [Mentoring im Spiel](https://worldofwarcraft.blizzard.com/en-gb/news/10019972/introducing-the-guild-mentoring-program). | Zunächst sollen zwei Freunde denselben Vorfall aus unterschiedlichen Perspektiven lösen und einander helfen können. Für größere Gruppen fehlen geeignete soziale Werkzeuge und Moderation. |
| AWS nennt für [Spielstarts](https://aws.amazon.com/blogs/gametech/launch-phase-steps-for-successful-launches-on-amazon-gamelift-servers/) realistische Lastprüfungen und betriebliche Vorbereitung. | Vor einer öffentlichen Welt Spitzennutzung, Ausfälle, Wiederherstellung, Kosten der Sprache und Versionswechsel testen. Zwei Prozesse auf einem Rechner reichen für eine Funktionsprobe. |

## Befunde und Entscheidungen

| Bereich | Geändert oder beibehalten | Noch offen |
|---|---|---|
| Einstieg | Solo direkt erreichbar, Host und Join getrennt. Blick auf das Dorf, kurze Hinweise, englische Spieltexte. | Unbeobachtete Orientierung ist nicht nachgewiesen. Der Weg zu den Türen braucht menschliche Tests. |
| Welt | Eigene Fachwerkkonstruktion, Stein und Holz, bewegtes Windrad, Blumen, Efeu, Gras, Wege und Wald. Tag und Nacht, lebende Bäume und Tiere behalten. | Wiederkehrende Grundrisse, vereinfachte Baumkronen, wenig individuelle Gebrauchsspuren. Sichtbare Fauna und Umgebungsgeräusche ausbauen. |
| Gebäude | Drei begehbare Erdgeschosse. Schwingtüren reagieren auf Nähe, lokale Kamera wechselt ohne Szenenwechsel. Inventar und Gespräch greifen auf denselben Zustand zu. | Kein Obergeschoss im Gasthaus, kein vollständiger Tagesablauf. Möbel bleiben größtenteils Kulisse. Nahbereich prüft Entfernung, Blickrichtung und Sichtlinien noch nicht durchgängig. |
| Figuren | Haltung und Gesprächsausschnitt angepasst. Vorhandenes Skelett und Outfits behalten. | Gesichter, Hände, Gestik, Sprachbewegung, Haar und Stoff brauchen eigene Arbeit. Geringe Vielfalt der Körper und der Gegner. |
| Handel und Erinnerung | Mengen, Verneinung und Bestätigung getrennt. Waage und Buch erzeugen sachliche Befunde. Widerruf, Versprechen und Chronik an den Weltzustand gebunden. | Freie Sprache bleibt fehleranfällig. Beobachtung, Schlussfolgerung und das Wissen Dritter in längeren Gesprächen gegentesten. |
| UI und Ton | Tinte, Papier, Bronze und Alegreya beibehalten. Menühierarchie, Beutel, Hinweis, Dialog, Chronik und Pause überarbeitet. Eigene Lautstärken für Musik, Umgebung und Sprache. | Textvergrößerung, frei belegbare Tasten, lange Inhalte, Screenreader, bessere Rückmeldung bei langsamer KI und platzabhängiger Klang. |
| Bewegung und Natur | Gelände, Höhenbezug der Begegnungen und Kopplung an die simulierte Natur geprüft. | Bewegungsübergänge und Gruppenverhalten, schwierige Steigungen und ungünstige Kamerawinkel weiter testen. |
| Koop und Speichern | Stand vor einem Besuch getrennt aufbewahren. Host bucht die Raumaktionen, Besucher erhält Antwort und Zustand. Eigener Vorschauordner. | Verbindungskennung ist keine dauerhafte Identität. Vollständige Snapshots und clientgemeldete Bewegung begrenzen den Einsatz auf vertraute Testgruppen. |
| Produktion | Lokaler Windows-Export, isolierte Offline-Tests, feste Bilder und Messpunkte. | Release-Pipeline, Zielhardware unter Modelllast, Rechteprüfung vor Vertrieb, Support, Datenschutz und dauerhafter Serverbetrieb bleiben offen. |

## Messungen und Aussagegrenzen

- Die Offline-Suite umfasst 26 Szenen. In `rooms_test` setzt der Test die Figur vor die jeweilige Tür. Sie geht mit regulären Bewegungsbefehlen hinein und heraus und nutzt E im Raum. Geprüft sind auch zu wenig Getreide, die Versorgung von Elda, getrennte Besucher und Nachwachsen. Der Zweiprozess-Test prüft zusätzlich die Übertragung des Buchfundes. Kein Internet-Feldtest.
- `valley_simulation` prüft 100 Seeds über je 30 Takte. Vor der Überarbeitung war 97-mal Krankheit die erste Lage. Danach begannen 41 Welten mit Krankheit und 33 mit Brotknappheit. In 26 gab es während der ersten zehn simulierten Minuten keine Lage. Eine gezielte Beschuldigung bei Mira führte in 100 von 100 Varianten zu Brams Feindseligkeit, im Median nach 40 Sekunden, spätestens nach 100. Diese sehr verlässliche Reaktion ist auch ein Risiko für Wiederholbarkeit. Verhalten realer Spieler ist damit nicht gemessen.
- Bei der lokalen Sprachprobe mit einer vorhandenen WAV-Datei und warmen Modellen lagen drei Durchläufe im Median bei 1.304 ms bis zum ersten erzeugten Tonsegment. Es gab auch eine inhaltlich unpassende Antwort. Beim Erkennen von Aussagen nach Korrekturen 66 von 66 Durchläufen im bekannten Satzbestand, also 22 Fälle je dreimal. Das belegt keine allgemeine Sprachgenauigkeit. Mikrofon, neue Sprecher, Kaltstart und gleichzeitiger Betrieb sind gesondert zu prüfen.
- Lokale Godot-Messung mit RTX 5070, Vulkan Forward+, 1920 × 1080 im Vollbild, 180 Bilder pro Standort nach Aufwärmen. Dorfplatz 60,0 FPS, Gasthaus 60,1 und Wald 60,0. Die 95. Perzentile der Bildzeit lagen bei allen drei Ansichten bei 17,5 ms. Statische Ansichten, simulierte KI und Dummy-Audio. Unter laufenden Modellen fehlt diese Messung.
- Die Windows-Vorschau nutzt die lokale Modellinstallation. Menü und 3D-Szene wurden aus dem exportierten Programm ohne Fenster gestartet. Die Bilder stammen aus der gerenderten Godot-Projektszene mit simulierten Adaptern. Im Dialogbild wird der Ausfall des Textmodells bewusst ausgelöst.

**Nächste Freigabeentscheidung** · Zuerst eine neue Person ohne Einweisung vom Hauptmenü bis zu einer erkennbaren Folge beobachten. Falls sie das Buch liest, aber nur die nächste Anweisung sucht, muss das Spiel deutlicher zeigen, wem der Fund etwas bedeutet. Falls sie die Tür übersieht, zuerst Eingang, Blickführung und Geräusch verbessern.
