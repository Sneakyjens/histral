# Histral · Test mit Freunden

Stand 25.12.2026. Alle brauchen genau diese Version, ältere können nicht beitreten. Bis zu vier Spieler, einer davon ist Gastgeber.

## Für alle

1. ZIP entpacken und `Histral.exe` starten. Windows warnt vor einem unbekannten Herausgeber, weil das Spiel nicht signiert ist. Nur starten, wenn die Datei direkt vom Gastgeber kommt.
2. Tailscale von tailscale.com installieren und der Einladung des Gastgebers folgen. Im selben WLAN geht es ohne.
3. **Join a game**, Namen eingeben, Adresse des Gastgebers eintragen (100.x.y.z, im WLAN die lokale Adresse).

Eine KI muss sonst niemand installieren. Gespräche und Stimmen rechnet der Gastgeber. Gesprochen und geschrieben wird mit den Bewohnern auf Englisch.

## Für den Gastgeber

1. Ollama mit `qwen3.5:9b` starten, dann `Histral.exe` öffnen und **Host a game** wählen. Fragt die Firewall, den Zugriff für private Netze erlauben. Benutzt wird Port 7777 (UDP).
2. Eigene Tailscale-Adresse an die anderen geben.
3. Das Tal wird beim Gastgeber gespeichert. Wer später wiederkommt, bekommt seinen Charakter zurück.

## Steuerung

| Taste | Wirkung |
|---|---|
| WASD, Umschalt, Leertaste | gehen, rennen, springen |
| Rechte Maustaste, Mausrad | umsehen, Abstand |
| E | reden, benutzen, einem Gefallenen aufhelfen (3 Sekunden halten) |
| Ctrl halten | im Gespräch ins Mikrofon sprechen |
| F oder Linksklick, R | zuschlagen, ausweichen |
| Q, H | essen, mit Kräutern versorgen |
| I, C, K, M, J | Beutel, Charakter, Handwerk, Karte, Chronik |
| T, G, Y/N | tauschen, in die Gruppe einladen, antworten |
| Enter | Chat, mit `/v` ans ganze Tal, mit `/g` an die Gruppe |

## Das bitte ausprobieren

1. Jeder redet mit Elda. Einer erzählt etwas über Bram, der andere fragt später bei Mira nach.
2. Etwas tauschen und dabei das Angebot im letzten Moment ändern.
3. Eine Gruppe bilden, zusammen einen Wolf außerhalb des Dorfes suchen und den Verletzten versorgen.
4. Einer backt und webt, einer erkundet. Nach einer Stunde die Fenster unter **C** vergleichen.
5. Gemeinsam Brennholz und Korn sammeln und den Kornspeicher hinter der Mühle oder das Wachfeuer im Süden bauen (**E**).
6. Am Wegweiser im Süden nach Stonefold gehen und Hazel und Tess kennenlernen. Erzählt im Dorf, dass Bram seine Kunden betrügt, und seht einen Spieltag später (12 Minuten) in der Chronik (**J**) nach, was Tess daraus macht.
7. Das Wolfsrudel suchen: Der Bau steht auf der Talkarte (**M**, „Den of …“). Erst allein versuchen, dann zusammen. Einer beschäftigt die Wölfe, der andere greift den Leitwolf an und unterbricht sein Heulen. Danach mit Bram über die Wölfe reden. Wer fällt, liegt bis zu 30 Sekunden: Ein Mitspieler hilft mit **E** auf, wer nicht warten will, hält selbst **E** und wacht im Dorf auf.
8. Sprecht mit den Bewohnern ins Mikrofon: Setzt die Stimme sauber ein, ohne Knacken und Aussetzer? Fragt zu zweit denselben Bewohner nach Wetter, Tagewerk oder Nachbarn. Bekommt ihr dieselbe Auskunft, und klingt sie trotzdem lebendig?
9. Spiel schließen, wieder beitreten: Ist alles noch da?

## Danach bitte kurz aufschreiben

- Was war der beste Moment, wann war es langweilig?
- Was hast du nicht verstanden?
- Hast du gemerkt, dass sich das Dorf an dich erinnert?
- Bei Fehlern: was du getan hast und was passiert ist. Protokoll: `%APPDATA%\Godot\app_userdata\The Valley That Remembers\logs\`

## Grenzen

Die Verbindung ist nicht verschlüsselt, deshalb nur unter Freunden und über Tailscale oder im eigenen WLAN spielen. Läuft das Spiel zu langsam, mit `Histral.exe --rendering-method gl_compatibility` starten.
