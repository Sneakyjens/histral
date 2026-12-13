# Koop testen (Beta-Stand 13.12.2026)

## Allein auf diesem PC losspielen

Im Projektordner `build/Histral-Preview/Histral.exe` mit der beiliegenden `override.cfg` starten. Diese Vorschau nutzt %APPDATA%\\Histral Preview. Für freie Antworten den lokalen Ollama-Dienst mit installiertem qwen3.5:9b starten. Modelle liegen außerhalb der EXE. Der erste Start der Sprachausgabe kann dauern. Alle Texteingaben sind Englisch.

- Geh gerade durch eine Tür. Die Kamera wechselt im Haus in die Ich-Perspektive. Mit S gehst du zurück. Alternativ mit rechter Maustaste umdrehen.
- Prüfe mit E die Waage vor der Mühle und lies im Gebäude Brams Buch. Mit J kannst du die Hinweise vergleichen. Frag Bram „Why are there two entries in the ledger?“
- Kauf bei Bram mit „I want to buy one sack of grain“ und bestätige den Preis. Geh an den Ofen im Gasthaus und drücke E. Bei Brotknappheit zählt „I give you one loaf of bread“ bei Elda als Beitrag.
- In Eldas Haus liegt pro Spieler ein Bündel Kräuter bereit. Es trocknet ein Spieltag lang nach. Einem Kranken kannst du sagen „I give you a bundle of herbs“.

## Einmalig für Koop
- **Alle:** Tailscale installieren (tailscale.com, Konto kostenlos), im selben Tailnet anmelden. Der Host lädt die Freunde ein (Admin-Konsole → Users/Share). Danach hat der Host eine 100.x.y.z-Adresse.
- **Host:** Godot 4.7, Ollama mit `qwen3.5:9b`, whisper-server und Pocket-TTS (wie im Solo-Spiel, alles läuft bei dir). Braucht ca. 11 GB Grafikspeicher.
- **Clients:** nur Godot + Projekt (`git clone`), kein Ollama. Sprache geht zum Host, Stimme kommt von dort zurück.

## Starten
- Host: `powershell -File tools/start_host.ps1 -Name "Tom"`
- Client: `powershell -File tools/start_join.ps1 -HostAddress 100.x.y.z -Name "Anna"`
- Port 7777 (UDP). Im selben WLAN geht auch die lokale IP.

## Steuerung
- WASD laufen, rechte Maustaste halten = umsehen, Mausrad = Zoom
- **E** sprechen (an NPC), **Ctrl halten** = per Mikrofon sprechen, Enter = senden, Esc = schließen
- **F oder linke Maustaste** = zuschlagen (nicht im Gespräch)
- **J** Chronik und Aufträge, **F3** Bildrate, **Esc** Pausemenü (Lautstärke, Maus, Sichtfeld, Mikrofon, Neues Spiel mit Rückfrage, Hauptmenü, Beenden)

## Was es gibt
- **Reden:** Elda, Mira und Bram merken sich Namen, Gespräche und Gerüchte, je Spieler getrennt. Gerüchte wandern zwischen den NPCs.
- **Aufträge:** Elda gibt „Know the valley“ und (nach einem Gerücht über Bram) „Set it right“. Fortschritt unter J, Hinweis oben im Bild.
- **Handel:** „I would like to buy two loaves of bread“ / „Can I sell fish?“ im Gespräch. Waren: Brot (Elda), Fisch (Bram), Wolle (Mira). Münzen und Gegenstände unten links.
- **Kampf:** Wölfe außerhalb des Dorfes (Mitte ist sicher). Drei Treffer töten einen Wolf (3 Münzen), bei 0 Leben wachst du im Dorf auf. **Leertaste** = Ausweichrolle (kurz unverwundbar), **F**/Linksklick = Angriff, **Q** = essen (Brot/Fisch heilen), in der Dorfmitte erholt sich das Leben langsam.

## Fehler melden
- Spielprotokoll des Hosts: `%APPDATA%\Godot\app_userdata\The Valley That Remembers\playtest\` (nur lokal, schick es nur, wenn du willst)
- Godot-Log: `%APPDATA%\Godot\app_userdata\The Valley That Remembers\logs\`
- Bitte dazu schreiben: was du getan hast, was du erwartet hast, was passierte.

## Bekannte Grenzen
- Clients speichern nichts, nur der Host (Spielstand des Hosts gilt für alle).
- Bewegung vertraut dem Client (Koop unter Freunden); Handel, Kampf, Aufträge entscheidet der Host.
- Figuren und Gegner sind noch nicht fertig poliert (Wolf animiert, Figuren teils starr).
- Es gibt ein Paket (`tools/build_package.ps1`, ohne KI-Modelle); der Host braucht Ollama, whisper und TTS (siehe Anleitung).
- Tailscale-Free: Nutzungsbedingungen (nicht-kommerziell) vor einem Verkauf prüfen.

## Neu in Etappe 3 (Aufträge, Geschenke, Lügen)
- Zwei persönliche Aufgaben und gemeinsame Lagen wie Brotknappheit, Krankheit und Wölfe auf der Weide. Liste mit **J**. Waren bringst du den NPCs als Geschenk: „I give you two loaves of bread.“ (das hebt auch deren Wertschätzung und beruhigt wütende NPCs).
- Feilschen: „Can I buy bread cheaper?“ – nur wer dem NPC wohlgesinnt ist, bekommt 10 % (ab sehr guter Beziehung 20 %).
- Lügen können auffliegen: falsche Behauptungen (z. B. „Mira steals“) bemerkt Elda (skeptisch) sofort; das kostet Vertrauen.

## Neu in Etappe 5
- Weiches Zielen: ein Angriff dreht dich zum nächsten Wolf in Reichweite (ca. 3,4 m).
- Ausrüstung kaufen: Eisenschwert bei Bram (+5 Schaden), Lederweste bei Elda (+15 Leben). Das beste Stück je Platz zählt automatisch.
- Leben und Ort werden gespeichert (Solo/Host). „New game“ im Pausemenü setzt alles zurück.
- Die Welt macht selbst Ereignisse: ab und zu wird ein NPC krank und die Neuigkeit macht die Runde (Chronik: J).
- NPCs schauen dir nach, wenn du in der Nähe bist; wer wütend ist, dreht sich weg.

## Grafik
- Standard ist jetzt der Forward+-Renderer (Vulkan): Schatten, Umgebungsverdunkelung, globale Beleuchtung, Glow, Tag und Nacht.
- Zu langsam oder Grafikfehler? Spiel mit `--rendering-method gl_compatibility` starten (einfachere Optik, kein Tag/Nacht-Glanz).
- Ein Tag dauert etwa 12 Minuten (36 Takte). Abends und nachts brennen Lichter an den Häusern.
