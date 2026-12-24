# Eigener Server

Das Tal läuft auf einem Rechner, auf dem niemand mitspielt. Wer geht, findet seinen Charakter später am selben Ort wieder.

## Ausprobieren auf einem PC

1. Im Projektordner starten: `godot_console --headless --path . res://scenes/main3d.tscn -- server report=60`. Zusätze: `port=7777`, `max=16` (bis 32 mit Bots geprüft), `world=valley`, `ai=off`. Bereit ist er bei „valley open on port 7777“.
2. Spiel in Godot starten (F5), **Join a game**, Adresse `127.0.0.1`.
3. Ein paar Schritte gehen, mit Elda reden, etwas kaufen. Dann über **Esc** ins Hauptmenü und wieder beitreten: gleicher Ort, gleicher Beutel, Elda kennt dich noch.
4. Server mit Strg+C beenden und neu starten. Auch danach ist alles da. Gespeichert wird alle 5 Sekunden, so viel kann höchstens fehlen.

Zwei Spieler auf einem PC teilen sich den Charakterschlüssel. Das zweite Fenster übernimmt dann den Charakter des ersten.

## Chat

- **Enter** öffnet das Feld. Ohne Zusatz hören dich Spieler im Umkreis von 25 Metern.
- `/v Text` geht an das ganze Tal, `/who` zeigt die Anwesenden.
- `/mute Name` und `/unmute Name` gelten nur für dich und bleiben gespeichert.

## Tauschen

- Nah an jemandem **T** drücken oder `/trade Name` schreiben. Der andere antwortet mit **Y** oder **N**.
- Beide legen Münzen und Waren hinein. Gebucht wird erst, wenn beide demselben Stand zustimmen. Ändert einer etwas, gelten beide Zusagen nicht mehr.
- **Esc**, Weglaufen oder ein Verbindungsabbruch beenden den Tausch. Alles bleibt bei seinem Besitzer.

## Gruppe

- **G** oder `/invite Name` lädt ein, höchstens fünf Personen. Oben links stehen Leben und Entfernung, auf der Karte die Orte.
- `/g Text` hört nur die Gruppe, egal wie weit weg. `/leave` verlässt sie, `/remove Name` darf nur, wer sie führt.
- Wer die Verbindung verliert, behält seinen Platz fünf Minuten. Nach einem Neustart des Servers gibt es die Gruppe nicht mehr.

## Fertigkeiten und Ruf

- **C** zeigt Backen, Weben, Kämpfen, Heilen und Erkunden. Sie wachsen, wenn man es tut, je Spieltag begrenzt. Zahlen stehen in `data/world/skills.json`.
- **H** versorgt mit einem Bündel Kräuter die nächste verletzte Person im Umkreis von 4 Metern, sonst dich selbst.
- Die Überschrift im Fenster ist dein Ruf im Dorf. Wer gut angesehen ist, darf auch bei Bewohnern feilschen, die ihn kaum kennen.

## Dein Charakter

- Er hängt an der Datei `identity.key` im Benutzerordner des Spiels. Es gibt kein Passwort. Die Datei nie weitergeben, eine Kopie aufheben.
- Geht sie verloren, ist der Charakter auf dem Server nicht mehr erreichbar.
- Ein Name gehört auf einem Server dem, der ihn zuerst trägt.

## Spielstand

- `server/<Welt>.json` im Benutzerordner, getrennt vom Solo-Spielstand. Sicherungen liegen daneben unter `backups`, bei jedem Start und stündlich, die letzten 48.
- Ist die Datei unlesbar, startet der Server nicht und lässt sie unverändert. Dann eine Sicherung unter dem alten Namen zurücklegen.

## Winter ausrufen

- Während alle Mitspieler da sind, im Benutzerordner neben dem Spielstand eine leere Datei `server/<Welt>.winter` anlegen. Der Server prüft alle 5 Sekunden, löscht sie und meldet „Winter announced.“
- Geht nur einmal je Tal. Es zählt, wer in diesem Moment da ist. Baum und Vorrat sind im Dorf noch nicht zu sehen (W-2).

## Grenzen

- **Nicht offen ins Internet stellen.** Die Verbindung ist nicht verschlüsselt, es gibt keine Meldungen und keine Sperren. Unter Freunden über Tailscale spielen.
- Der Server prüft Tempo, Sprünge und Entfernung, aber keine Wände.
- Alle brauchen dieselbe Spielversion.

## Prüfen

- `node tools/test_server.cjs`: 16 Bots, Schummelversuche, Tausch und Gruppe, harter Abbruch, Neustart, rund eine Minute. `bots=32` prüft ein volles Tal.
- `node tools/test_server.cjs ai=on bots=4`: vier Spieler reden gleichzeitig mit dem echten Modell.
