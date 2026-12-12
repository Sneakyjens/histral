# Spaß-Test (Ende Phase 3)

Frage, die der Test beantworten soll: **Merken Spieler von selbst, dass ihre Worte Folgen haben, und macht ihnen das Lust, es auszuprobieren?**

## Vorbereitung
- Ollama läuft, Spiel mit F5 starten, warten bis „The valley is waking up...“ verschwindet
- Neues Spiel: Esc → „New game“ (vor jeder Testperson)
- Mikrofon prüfen; Kopfhörer empfohlen, damit die NPC-Stimmen nicht ins Mikrofon gehen

## Der Testperson nur das sagen
> „This is a small valley. Walk around and talk to the people, by typing or by holding Ctrl and speaking. E talks, J shows the chronicle. Do whatever you like for ten minutes.“

Nichts über Gerüchte erklären. Nicht helfen. F9 (Zeit vorspulen, nur Entwickler-Builds) nicht verraten.

## Beobachten und notieren
| Frage | Person 1 | Person 2 |
|---|---|---|
| Hat sie etwas über jemand anderen erzählt? Nach wie vielen Minuten? | | |
| Hat sie Brams veränderte Reaktion bemerkt? | | |
| Hat sie verstanden, warum? (erst ohne, dann mit Chronik) | | |
| Hat sie danach absichtlich etwas Neues ausprobiert? Was? | | |
| Wo war sie frustriert (nicht verstanden, zu langsam, Figur ignoriert Gesagtes)? | | |

## Danach fragen
1. „What happened?“ (frei erzählen lassen)
2. „What would you try next time?“
3. „Would you play it again? Why (not)?“

## Auswerten
Das Spielprotokoll liegt in `%APPDATA%\Godot\app_userdata\The Valley That Remembers\playtest\` (bleibt lokal). Besonders ansehen: Zeilen mit `rumor: none`. Dort hat die Person etwas gesagt, das das Tal nicht verstanden hat. Aufnahme von Testpersonen nur mit ihrer Zustimmung weitergeben.

Kurzfassung eines Protokolls (ohne `-- log=` das neueste):

```powershell
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot_v4*_console.exe" | Select-Object -First 1).FullName
& $g --headless --path . --quit-after 600 res://tests/playtest_report.tscn
```

„Sentences not taken as rumor“ enthält auch normales Geplauder. Interessant sind nur die Sätze, die als Gerücht gemeint waren.

## Bekannte Grenzen
- Nur vier Gerüchtearten: betrügt, stiehlt, lügt, ist krank
- Der Name muss fallen, außer beim direkten Vorwurf („You cheat!“)
- NPCs erfinden manchmal kleine Details
