# Die Glocke unter dem Tal

Entwurf für den ersten spielbaren Moment in Histral. Die Glocke, die Ruine und ihre Folgen sind Vorschläge. Der aktuelle Spielstart bleibt bis zur Entscheidung unverändert.

## Das Bild, das bleiben soll

Über dem Dorf fliegt ein Schwarm auf. Im Wald kippen die Wipfel nach innen. Staub löst sich im Gegenlicht und gibt einen verwitterten Spitzbogen frei. Darin schwingt eine grün angelaufene Glocke, halb im Erdreich. Unter ihr führt eine Treppe ins Dunkel. Am Rand des Brunnens neben dir klirrt noch die Kette.

Beim ersten Schlag hörst du die Glocke unter deinen Füßen. Beim zweiten siehst du sie. **Ob sie ein drittes Mal schlägt, liegt an den Menschen im Tal.**

## Die ersten Augenblicke

| Zeit ab spielbereiter Welt | Inszenierung | Freiheit |
|---|---|---|
| 0–5 s | Die letzte Kamerabewegung des Menüs setzt sich über einem Dachfirst fort. Der Blick sinkt hinter die Figur am Brunnen. Aus dem Musikmotiv bleibt ein einzelner gestrichener Ton. | Bewegung und Blick übernehmen sofort. Kein Warten auf ein Modell. |
| 5–12 s | Vögel verstummen. Der erste Schlag fährt durch den Boden. Ringe laufen über das Wasser. Ein Eimer schlägt gegen Stein. Mira hält mitten im Satz inne, falls sie vor Ort ist. | Wer zur Mühle läuft, hört dort die losen Bretter antworten. Kein Zurückdrehen der Kamera. |
| 12–25 s | Eine Welle fliehender Vögel zeigt die Richtung. Der Hang bricht in zwei Schritten auf. Im letzten Staub fällt ein Lichtstreifen auf die Bronze. Erst jetzt setzt der zweite Schlag ein, mit einem langen Echo von der gegenüberliegenden Talseite. | Wer wegschaut, bekommt Richtung und Entfernung durch Ton und die Blicke der Anwesenden. |
| 25–90 s | Die Musik nimmt das Intervall der Glocke auf. Vor Ort hängt das Seil im Wurzelgeflecht. Eine Person aus dem Dorf bricht auf, eine andere bleibt bei ihrer Arbeit oder warnt andere. | Seil ziehen, an der Ruine vorbeigehen, jemanden ansprechen, zum Dorf zurücklaufen. Kein Auswahlfenster und kein Countdown. |

Der Titel **HISTRAL** könnte beim Freilegen kurz im freien Himmel stehen. Nur bei passender Blickrichtung und freier Fläche. Die Glocke und der erste eigene Schritt haben Vorrang. Den großen Klang über eine hörbare mittlere Tonlage und ein kurzes metallisches Anschlagen auch auf kleinen Lautsprechern erhalten. Kamerabeben abschaltbar, Richtung akustischer Ereignisse optional untertiteln.

## Ein konkreter erster Verlauf

Du läutest. Bram hört es auf dem Weg zur Mühle und biegt ab. Wer ihm folgt, sieht, wie er an der Treppe unter einer Wurzel ein altes Mühlzeichen freilegt. Wer zum Dorf zurückläuft, trifft zunächst auf eine leere Mühle. Eine wartende Lieferung verschiebt sich nur dann, wenn tatsächlich eine aussteht und Bram dafür gebraucht wird. Am Abend kann Elda erzählen, wie lange sie gewartet hat. Wer das Läuten ausgelöst hat, weiß sie nur, wenn sie es gesehen oder von einem Zeugen erfahren hat.

Gegenprobe mit demselben Weltstart. Du lässt das Seil in Ruhe. Bram kommt zur Mühle. Eine andere Person kann den Turm später aufsuchen und selbst läuten. Der Fund bleibt zugänglich. Im Koop kann jemand am Turm sein, während ein anderer die Folgen im Dorf erlebt.

Das ist ein zu prüfender Verlauf. Die Regel dahinter soll auch für andere laute Ereignisse taugen. Eine Person hört etwas, wägt Neugier gegen eine laufende Verpflichtung ab und entscheidet, ob sie den Weg ändert. Eine eilige Lieferung an einen Kranken darf wichtiger sein. Der dritte Schlag ist ein beobachtbares Ereignis mit Verursacher, keine automatische Zuweisung einer Quest.

## Abwechslung und Wiedereinstieg

Die Glocke ist ein möglicher Weltanfang. Für den ersten Prototyp nur diesen einen ausarbeiten. Später denselben Aufbau für andere Ursachen erproben, etwa einen plötzlich verstummenden Fluss, in dessen Bett eine Straße auftaucht. Wetter, Sichtlinie, anwesende Bewohner und laufende Verpflichtungen aus der Welt lesen. Keine Pflichtbesetzung herbeizaubern.

Ein später Beitritt zeigt den aktuellen Stand. Staub kann sich schon gelegt haben, Fußspuren führen hinunter, das Seil bewegt sich vielleicht noch. Beim Laden keine erneute Zerstörung und keine doppelte Erinnerung. Den Übergang aus dem Menü kann man überspringen, die Handlungen der anderen Spieler bleiben gültig.

## Erster Bauversuch und Abnahme

1. Zunächst zehn Sekunden mit festem Teststand und Platzhaltergeometrie aufnehmen. Kamera am Brunnen auf Augenhöhe, dann dieselbe Aufnahme vom Weg zur Mühle. Turmkrone, Schwarm und Staub müssen sich als Silhouetten lesen lassen. Falls der Wald die Sicht verdeckt, zuerst Standort und Bildaufbau ändern. Keine globale Ausdünnung der Wiese oder des Waldes.
2. Die bestehende Menükamera in `scripts/menu.gd` zeigt eine eigene Vorschau bei 20.25 Uhr. Die Spielszene wird separat geladen. Blickrichtung und Bewegung beim Wechsel erhalten, Tageszeit und Licht aus der echten Welt nehmen. Bei Fortsetzen und Gastbeitritt nie den Spielstand für das Bild verändern.
3. Für eine erste Probe eine freie Zone aus `scripts/world/land_changes.gd` verwenden. Der tiefste zulässige Kern liegt vier Meter unter dem Gelände. Das reicht für eine Turmkrone. Ein begehbarer Untergrund braucht einen eigenen Zugang, Innenraum und passende Kollision. Keine tiefe Höhle durch die Höhenkarte vortäuschen.
4. Die heutige Geländeänderung über `World.reshape` ist unmittelbar. Effekte, Sichtbarkeit und Kollision am tatsächlichen Zustandswechsel synchronisieren. Vorher mit einem zweiten Spieler in der Zone testen. Bei belegtem Boden den Eingriff verwerfen und niemanden versetzen. Kein verwaister Turm nach einer Ablehnung. Den regulären Tagesversuch in `land_director.gd` separat betrachten und keine Zone zweimal verbrauchen.
5. Erst nach dieser Bildprobe den dritten Schlag mit einer echten Wegänderung verknüpfen. Host entscheidet einmal, zwei gleichzeitige Eingaben prüfen. Speichern vor und nach dem Schlag, neu laden, später beitreten, mit und ohne Modell testen. Gegenprobe ohne Läuten bei identischem Seed. Handel, Lieferungen, Beobachter und Erinnerung vergleichen.

Abnahme mit einer Person, die den Entwurf nicht kennt. Nach zwei Minuten fragen, woher der Ton kam, wohin sie gehen wollte und was sie selbst verändert hat. Wer nur von einem schönen Film erzählt, hat noch zu wenig eigene Wirkung erlebt.
