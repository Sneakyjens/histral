# Koop testen (Beta-Stand 13.12.2026)

## Allein auf diesem PC losspielen

Im Projektordner `build/Histral-Preview/Histral-Well.exe` mit der beiliegenden `override.cfg` starten. Diese Vorschau nutzt %APPDATA%\\Histral Preview. Für freie Antworten den lokalen Ollama-Dienst mit installiertem qwen3.5:9b starten. Modelle liegen außerhalb der EXE. Der erste Start der Sprachausgabe kann dauern. Alle Texteingaben sind Englisch.

- Geh gerade durch eine Tür. Die Kamera wechselt im Haus in die Ich-Perspektive. Mit S gehst du zurück. Alternativ mit rechter Maustaste umdrehen.
- Prüfe mit E die Waage vor der Mühle und lies im Gebäude Brams Buch. Mit J kannst du die Hinweise vergleichen. Frag Bram „Why are there two entries in the ledger?“
- Kauf bei Bram mit „I want to buy one sack of grain“ und bestätige den Preis. Geh an den Ofen im Gasthaus und drücke E. Bei Brotknappheit zählt „I give you one loaf of bread“ bei Elda als Beitrag.
- In Eldas Haus liegt pro Spieler ein Bündel Kräuter bereit. Es trocknet ein Spieltag lang nach. Einem Kranken kannst du sagen „I give you a bundle of herbs“.

## Botengänge auf der Karte

Öffne mit **M** die Dorfansicht. Jede Raute markiert eine Person auf einem Botengang. Sind mehrere Bewohner unterwegs, siehst du ihre Namen, unterschiedliche Farben und jeweils eine eigene Schaltfläche. Die gestrichelte Linie führt bis zum nächsten Ziel. Klicke auf die Raute oder rechts auf **Follow**, damit die rote Fahne der Person folgt. Mit **Clear waypoint** löst du die Markierung. Das Ziel kannst du jederzeit durch einen eigenen Wegpunkt ersetzen.

Die Karte zeigt persönliche Hilfsgänge für Korn und Kräuter sowie Eldas Einkauf. Bei einer Umkehr wechselt die Linie auf den Rückweg. Gründe wie verkaufte Kräuter oder Hilfe durch einen anderen Spieler erscheinen rechts und in der Chronik. Die Dorfabsprache selbst wird weiterhin direkt gebucht. Nach dem Laden setzt der Bewohner den Weg am letzten erreichten Wegpunkt fort. Eine bereits abgeschlossene Übergabe wird nicht wiederholt.

Mehrere Bewohner können gleichzeitig aufbrechen. Ist Elda bei Mira, wartet Bram mit dem Korn, bis Elda zurück ist. Ein Gespräch mit Elda hält Bram unterwegs nicht auf. Während er wartet, kannst du durch eine eigene Lieferung seinen Weg überflüssig machen. Beide persönlichen Hilfswege haben getrennte Speicherpunkte.

Gegen 13 Uhr holt Mira Wasser, sofern sie gesund und frei ist. Je nach Tagesverlauf kann Elda mitkommen oder Bram prüft seine Waage. Treffen sich Elda und Mira am Brunnen, kannst du draußen in Hörweite ihren kurzen Austausch mitlesen. Pro Spieltag findet dort höchstens ein solches Gespräch statt. Ein geteiltes Brot oder eine Kornspende auf dem Weg zur Mühle kann dabei zur Sprache kommen. Mit lokalem Modell sprechen beide mit eigenen Worten, ohne Modell mit festen Sätzen. Nur die beiden erinnern sich später daran.

Fehlt Elda das Korn, obwohl sie Holz und genug Münzen hat, kann sie am Brunnen darüber sprechen. Danach entscheidet sie mit lokalem Modell selbst, ob sie bei Bram einen Sack kauft. Dann erscheint „After talking to Mira, Elda plans to fetch grain at the mill.“ Bezahlt wird erst an der Mühle. Ohne Modell geht sie nach dem Gespräch einfach nach Hause.

## Wenn jemand Fieber hat

Wähle im Inventar mit **I** die Kräuter aus. Bei einer aktiven Erkrankung zeigt die Schaltfläche die betroffene Person auf der Karte. Sprich sie an und sag „I give you one bundle of herbs.“ Ein Bündel wird für die Pflege verbraucht. Weitere Bündel desselben Geschenks gehen ins Lager. Fehlt für diese Platz, behältst du die ganze Gabe und kannst ein einzelnes Bündel anbieten.

Wenn Mira bereits unterwegs war, kann deine Hilfe ihren Gang beenden. Auch ein Einkauf bei ihr oder eine Dorfabsprache kann ihren Vorrat so weit senken, dass sie umkehrt. In der Chronik unter **J** steht der Anlass. Mira behält ein Bündel als Reserve für ihre eigene Hilfeleistung. Die Ware bleibt bis zur Ankunft in ihrem Laden verfügbar.

## Wald und Backofen

1. Öffne mit **K** das Handwerk und wähle **Mark nearest firewood**. Folge dem Wegpunkt zu einem ausgewachsenen Baum. Mit **E** sammelst du dort ein Bündel. Im Koop ist es damit für alle weg. Nach einem Spieltag liegen neue Zweige bereit, sofern der Baum noch lebt.
2. Für den eigenen Backgang brauchst du bei Bram an der Mühle einen Sack Korn. Sag ihm „I want to buy one sack of grain.“ Im Gasthaus wählst du unter **K** die Aktion **Bake and share**. Ein Brot bleibt bei dir, eines kommt in Eldas Regal und zählt für ein offenes Brotversprechen an sie. Ist das Regal voll, behältst du die Zutaten. Mit **E** am Ofen kannst du weiterhin allein aus Korn ein einzelnes Brot backen.
3. Alternativ verkaufst du Elda das Holz mit „I want to sell one bundle of firewood.“ Unter **K** siehst du ihre Vorräte und die letzte Entscheidung mit Spieltag. Bei höchstens sechs Broten kann sie zwei weitere backen oder das Holz aufheben. Fehlt Korn, braucht sie genügend Geld und Bram muss mindestens zwei Säcke haben. Elda läuft über den Dorfplatz, bezahlt erst an der Mühle und trägt einen Sack zurück. Bringst du ihr vor dem Kauf selbst Korn oder bleibt Bram nur seine Reserve, dreht sie ohne Zahlung um. Erst zurück am Gasthaus backt sie. Fehlt dann Holz oder Platz im Regal, lagert sie das Korn ein. Ohne lokales Modell backt sie bei höchstens vier Broten, wenn die Zutaten verfügbar sind.

4. Wähle **K → Find Elda on map**. Die rote Fahne folgt ihr auch während eines Botengangs. Setze einen anderen Wegpunkt oder nutze **Clear waypoint**, um die Verfolgung zu beenden.
5. Triff Elda vor der Bezahlung und sag ihr mit **E** „I give you one sack of grain.“ Dein Sack verschwindet aus dem Inventar. Elda trägt ihn zurück und spart den Einkauf. Erst am Gasthaus wird gebacken. Sind Brotregal und Kornlager voll, wartet der Sack dort auf Platz. Nach einer bereits erfolgten Zahlung ersetzt eine Schenkung den Einkauf nicht mehr.

Für Koop müssen alle dieselbe Vorschau verwenden. Die Übertragung der Spielerposition enthält jetzt auch die Kennung des Gesprächspartners. Damit warten Bewohner bei einem Gespräch mit einem Gast in ihrer Nähe. Nach Gesprächsende oder Trennung gehen sie weiter.

## Gemeinsam bauen

- Im Süden beginnt am Wegweiser der Weg nach **Stonefold** (gut 60 m). Dort leben Hazel und Tess. Tess geht jeden Vormittag mit Käse ins Dorf, handelt dort und trägt Korn und Neuigkeiten heim. Die Tafel in der Käserei zeigt ihre letzte Reise.
- Östlich hinter der Mühle entsteht ein **Kornspeicher** (10 Bündel Brennholz, 4 Säcke Korn), am Weg nach Süden ein **Wachfeuer** (8 Bündel). Geh mit dem Material hin und drücke **E**. Jedes Stück wird sofort verbaut und gehört dann dem Dorf.
- Der fertige Speicher sammelt, was in Brams Lager nicht mehr passt, und hilft Elda aus, wenn ihr Korn und Brot ausgehen. Das Feuer hält Wölfe vom Hof fern. Ein Bündel reicht für vier Minuten, höchstens neun passen hinein.
- Beides steht auf der Karte (**M**) und in der Chronik (**J**) unter „Shared work“. Frag Bram: „Can I help the village with something?“

## Charakter und Erkundung

- **C** zeigt Gesundheit, angelegte Ausrüstung, gebackene Brote, besuchte Geländeformen und abgegebene Berichte. Im geöffneten Fenster läuft die Zeit weiter.
- Frag Mira „I want to buy two balls of wool“. Bestätige den Handel. Geh in Eldas Kräuterhaus bis zum Trockengestell. Mit **C** und **Make shawl** verarbeitest du beide Knäuel. Das Schultertuch erhöht die maximale Gesundheit um sechs, solange du es besitzt. Du kannst es verschenken. Das Trocknen der Kräuter läuft unabhängig davon weiter.
- Nach einem Erdbeben kannst du das veränderte Gelände mit **C** markieren. Geh bis zum Rand der neuen Formation. Die Notizen entstehen automatisch. Öffne an Brams Buch in der Mühle **C** und gib deinen Bericht ab. Den ersten Bericht je Ort vergütet Bram mit drei Münzen aus seiner Kasse. Bei Krankheit oder leerer Kasse kannst du später wiederkommen. Im Koop besucht jeder den Ort selbst, die Bezahlung gibt es nur einmal pro Ort.
- Für Koop müssen beide dieselbe Version verwenden. Die Spielstände dieser Vorschau liegen im selben Ordner wie die vorherigen Vorschauen.

## Einmalig für Koop
- **Alle:** Tailscale installieren (tailscale.com, Konto kostenlos), im selben Tailnet anmelden. Der Host lädt die Freunde ein (Admin-Konsole → Users/Share). Danach hat der Host eine 100.x.y.z-Adresse.
- **Host:** Godot 4.7, Ollama mit `qwen3.5:9b`, whisper-server und Pocket-TTS (wie im Solo-Spiel, alles läuft bei dir). Braucht ca. 11 GB Grafikspeicher.
- **Clients:** nur Godot + Projekt (`git clone`), kein Ollama. Sprache geht zum Host, Stimme kommt von dort zurück.

## Starten
- Host: `powershell -File tools/start_host.ps1 -Name "Tom"`
- Client: `powershell -File tools/start_join.ps1 -HostAddress 100.x.y.z -Name "Anna"`
- Port 7777 (UDP). Im selben WLAN geht auch die lokale IP.

## Steuerung
- WASD oder Pfeiltasten laufen, rechte Maustaste halten = umsehen, Mausrad = Zoom. Im Haus siehst du aus der Ich-Perspektive, dort ändert das Mausrad nur den Abstand für draußen.
- **E** sprechen, untersuchen und benutzen. Das gilt für Bewohner, Waage, Brunnen, Brennholz und die Arbeitsplätze in den Häusern. Bewohner sprichst du draußen an.
- Im Gespräch: **Ctrl halten** = per Mikrofon sprechen, sobald du an der Reihe bist. Enter = senden, Esc = schließen
- **F oder linke Maustaste** = zuschlagen (nicht im Gespräch)
- **I** öffnet dein Inventar. Wähle eine Ware aus, um Menge, mögliche Käufer und offene Zusagen zu sehen. Bei fehlender Gesundheit kannst du gezielt essen. Auch versprochene Vorräte bleiben nutzbar.
- **M** öffnet die Karte. Wechsle zwischen Dorf und Tal. Ein Klick auf ein Haus markiert den Eingang, ein Klick ins Gelände setzt eine persönliche Fahne. Die Entfernung ist die Luftlinie. Rechtsklick auf die Karte entfernt die Fahne. Blau markiert Mitspieler, Grün deine Blickrichtung. Das Tal zeigt auch neu entstandene Geländeformen.
- **Esc** schließt zuerst das offene Fenster. Die Welt läuft im Inventar und auf der Karte weiter.
- **J** Chronik und Aufträge, **F3** Bildrate, **Esc** Pausemenü (Lautstärke, Maus, Sichtfeld, Mikrofon, Neues Spiel mit Rückfrage, Hauptmenü, Beenden)

## Was es gibt
- **Reden:** Elda, Mira und Bram merken sich Namen, Gespräche und Gerüchte, je Spieler getrennt. Gerüchte wandern zwischen den NPCs.
- **Aufträge:** Elda gibt „Know the valley“ und (nach einem Gerücht über Bram) „Set it right“. Fortschritt unter J, Hinweis oben im Bild.
- **Handel:** „I would like to buy two loaves of bread“ / „Can I sell fish?“ im Gespräch. Waren: Brot (Elda), Fisch (Bram), Wolle (Mira). Münzen und Gegenstände unten links.
- **Kampf:** Wölfe außerhalb des Dorfes (Mitte ist sicher). Drei Treffer töten einen Wolf (3 Münzen), bei 0 Leben wachst du im Dorf auf. **R** = Ausweichrolle (kurz unverwundbar), **Leertaste** = springen (auch über Zäune), **Umschalt halten** = rennen, **F**/Linksklick = Angriff, **Q** = essen (Brot/Fisch heilen), in der Dorfmitte erholt sich das Leben langsam.
- **Wolfsrudel:** Der Bau steht auf der Talkarte (M, „Den of …“). Sieht dich ein Wolf, kommen alle. Der Leitwolf bleibt hinten und heult: Das heilt und stachelt die anderen an, ein Treffer bricht es ab. Einer hält die Wölfe beschäftigt, der andere geht zum Leitwolf. Fällt er, flieht das Rudel und zieht weg, der Hof hat Ruhe und Bram dankt allen, die mitgekämpft haben.
- **Aufhelfen:** Ist ein Mitspieler im Umkreis von 40 m noch auf den Beinen, gehst du bei 0 Leben zu Boden statt ins Dorf. Die Wölfe lassen dich dann in Ruhe. Der andere stellt sich daneben und hält **E** drei Sekunden. Ein Biss, Weglaufen oder Zuschlagen bricht ab. Kräuter im Beutel geben mehr Leben. Nach 30 Sekunden, oder wenn du selbst E hältst, wachst du wie bisher im Dorf auf.

## Fehler melden
- Bei der Vorschau mit `override.cfg` liegen beide Ordner stattdessen unter `%APPDATA%\Histral Preview\`.
- Spielprotokoll des Hosts: `%APPDATA%\Godot\app_userdata\The Valley That Remembers\playtest\` (nur lokal, schick es nur, wenn du willst)
- Godot-Log: `%APPDATA%\Godot\app_userdata\The Valley That Remembers\logs\`
- Bitte dazu schreiben: was du getan hast, was du erwartet hast, was passierte.

## Bekannte Grenzen
- Clients speichern nichts, nur der Host (Spielstand des Hosts gilt für alle).
- Im Koop unter Freunden vertraut der Host der gemeldeten Bewegung. Auf dem [eigenen Server](server.md) wird sie geprüft. Handel, Kampf und Aufträge entscheidet immer der Host.
- **Enter** öffnet den Chat, `/v` spricht mit dem ganzen Tal, `/g` mit der Gruppe.
- Nah an einem Mitspieler: **T** tauschen, **G** in die Gruppe einladen, **Y**/**N** antworten, **H** mit Kräutern versorgen.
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
