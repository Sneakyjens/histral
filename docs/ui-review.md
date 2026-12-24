# Histral · Review der Oberfläche und Vorschlag für eine Designlinie

24.12.2026. Grundlage: alle Bildschirme frisch in 1600 × 900 aufgenommen, dazu der Code. Noch nichts umgebaut.

## Warum es nach KI aussieht

1. **Rahmen in Rahmen in Rahmen.** Fenster, Karten, Zeilen, Reiter und Knöpfe tragen dieselbe doppelte Bronzelinie. Im Beutel sind es über 20 Rahmen gleichzeitig. Nichts ist wichtiger als das andere.
2. **Fantasy von der Stange.** Fast schwarzes Braun, Goldlinie und abgeschrägte Ecken könnten zu jedem Rollenspiel gehören. Das Dorf hat eigene, bessere Formen: die runden, farbigen Ladenschilder. Die Oberfläche nutzt sie nicht.
3. **Vier Stile nebeneinander.** Menü und Gespräch sind frei und ruhig, Beutel und Handwerk sind Bronzekästen, die Chronik ist ein Papierbuch, das HUD besteht aus Kästen mit Strich links.
4. **Keine feste Ordnung.** 21 verschiedene Schriftgrößen und rund 50 von Hand eingetragene Farben neben der Palette (ohne Karte und Symbole). Tasten stehen mal als „E · Take“, mal „E: talk“, mal „Y Yes“.
5. **Text statt Gestaltung.** Listen, Punkte und Pfeile werden als Zeichen in einen Textblock geschrieben. Gerüchte, der Kern des Spiels, sehen aus wie ein Protokoll.

## Bildschirm für Bildschirm

| Element | Urteil | Was fehlt oder stört |
|---|---|---|
| Hauptmenü | behalten | Stärkster Bildschirm. Markierung „›“ passt nicht zum Pausemenü („◆“) |
| Beitreten | überarbeiten | Bronzefelder fremd zum Menü, „Join game“ und „Back“ stehen versetzt |
| HUD | neu | Kasten für den Hinweis ist breit und dauernd da, sechs Tasten unten rechts, Umriss-Schrift unruhig |
| Hinweis und Meldungen | neu | Fünf Orte für Text, sie überlappen sich beim Chat fast |
| Gespräch | behalten, schärfen | Gute Ruhe. Wer spricht, erkennt man nur am Namen |
| Schilder über Köpfen | überarbeiten | Mitspieler in anderer Schrift als Bewohner, „Mira“ liegt über ihrem Ladenschild |
| Beutel | neu | Zu viele Rahmen, Schwert und Weste haben dasselbe Ersatzsymbol, Text sitzt in den Zeilen zu hoch |
| Karte | überarbeiten | Karte selbst ist gut. Liste daneben sind fünf gleich laute Knöpfe |
| Charakter | neu | **Fehler:** Ruf-Überschrift und Leben liegen übereinander. Weben und Vermessen gehören nicht hierher |
| Handwerk | neu | Rezepte als Fließtext, Mengen mit Leerzeichen ausgerichtet und deshalb schief |
| Chronik | neu | Papierbuch passt zu nichts anderem, Standard-Rollbalken, Großbuchstaben und Kleinschrift bei Überschriften gemischt |
| Pause | überarbeiten | Links frei, rechts Bronzekasten. Hinweis und Schilder scheinen durch |
| Tausch | neu | Halb durchsichtig, die Welt stört beim Lesen. „You get“ ohne Symbole |
| Gruppe, Chat | überarbeiten | Chat ohne Untergrund auf hellem Pflaster schlecht lesbar |

## Vorschlag: „Die Schilder des Tals“

Alles leitet sich von den gemalten Ladenschildern ab, die im Spiel schon hängen.

- **Ein Material.** Eine glatte, deckende Fläche in tiefem Tannengrün. Keine Rahmen, kein Rauschen, keine abgeschrägten Ecken. Trennung nur durch Abstand und eine hellere Fläche für das Ausgewählte.
- **Ein Erkennungszeichen.** Runde Schilder. Jede Person hat ihres: Mira den Krug auf Rot, Elda den Zweig auf Grün, Bram die Waage auf Blau. Es steht im Gespräch, im Hinweis, in der Chronik und auf der Karte. Waren bekommen schlichte runde Symbole.
- **Ein Akzent.** Sonnengelb nur für das, was gerade gewählt ist oder als Nächstes zu tun ist. Rot nur für Leben und Ärger.
- **Zwei Schriften, feste Größen.** Sansita für Stimmen und Titel, Cabin für alles Bedienbare (Entscheidung des Entwicklers vom 24.12.2026, vorher Alegreya).
- **Tasten immer als kleine helle Taste** vor dem Wort, überall gleich.
- **Ein Talbuch** statt sechs Tasten im Bild: Beutel, Chronik, Karte, Du und Handwerk liegen links als Reiter. Rechts bleibt die Welt sichtbar. Die Einzeltasten gelten weiter.
- **Gerüchte als Weg:** Schild an Schild, wer es glaubt, wer zweifelt, wer wütend ist.
- **Ruhiges HUD:** Leben, ein Hinweis und höchstens eine Lage. Alles andere erscheint nur, wenn es gebraucht wird.

| Farbe | Wert | Zweck |
|---|---|---|
| Tannengrün | `#14272a` | Fläche |
| Tannengrün hell | `#1f383a` | Ausgewählte Zeile, Eingabefeld |
| Kreide | `#f4f1e6` | Text, Tasten |
| Kreide matt | `#a9bdb5` | Nebentext |
| Sonnengelb | `#f2b63f` | Auswahl, Hauptknopf |
| Schildrot | `#c9473d` | Leben, Ärger |

Die Personenfarben werden beim Bauen an die Schilder in der Szene angeglichen.

## Umsetzung

Gebaut am 24.12.2026. Bausteine: `scripts/ui/ui_theme.gd`, `key_line.gd`, `round_sign.gd`, `valley_book.gd`. `tests/ui_line_test.tscn` meldet Farben, Größen und Tasten, die daran vorbeigehen.

1. **Grundlage:** Farben, Größen, Taste, Schild und Zeile als gemeinsame Bausteine in `UiTheme`. Ein Test meldet Farben und Schriftgrößen außerhalb davon.
2. **HUD und Gespräch**, weil man sie immer sieht.
3. **Talbuch** mit Beutel, Chronik, Karte, Du und Handwerk.
4. **Tausch, Gruppe, Chat, Pause, Beitreten, Schilder über Köpfen.**

Nach jedem Schritt Bilder vorher und nachher, in 1280 × 720 und 1920 × 1080.
