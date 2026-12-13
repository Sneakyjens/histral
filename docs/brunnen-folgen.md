# Histral · Was nach einem Gespräch am Brunnen passieren könnte

13.12.2026 · Variante A ist auf Wunsch des Nutzers gebaut. Variante B (share_herbs) bleibt ein Vorschlag.

**Abweichung beim Bau:** Die Beschreibung unten übersah, dass Elda mittags nur mit Korn im Haus zum Brunnen ging. ask_for_grain setzt aber ein leeres Kornfach voraus. Deshalb geht sie jetzt auch dann zum Brunnen, wenn ein Einkauf möglich wäre, und hat dafür einen eigenen Anlass. Die Bestellung verweist auf das Gespräch, der Botengang selbst weiter auf das gelieferte Brennholz, damit das Journal dem Spieler seine Lieferung anrechnet.

## Ausgangspunkt

Elda und Mira sprechen höchstens einmal pro Spieltag über einen Anlass, den die Regeln wählen. Nur der Wortlaut stammt vom Modell. Das Gespräch verändert heute weder Waren noch Geld oder Beziehungen. Beide erinnern sich daran. Offen ist, ob eine der beiden danach selbst etwas tun darf.

## Erlaubte Aktionen

Der Host berechnet die Liste vor der Anfrage aus dem Bestand. Das Modell wählt höchstens einen Eintrag. Die beiden Sätze werden nie als Befehl gelesen.

| Aktion | Nur angeboten, wenn | Tatsächliche Kosten | Sichtbar durch |
|---|---|---|---|
| nothing | immer | keine | Beide gehen nach Hause. |
| share_herbs | Mira hat mehr als ein Bündel, Elda höchstens eines und Platz | Ein Bündel verlässt Miras Vorrat bei der Übergabe | Botengang mit Wartezeit wie bei der Kornhilfe |
| ask_for_grain | Elda hat kein Korn, kein Einkauf läuft, can_buy gilt | Preis und Sack wie beim bestehenden Einkauf | Elda geht zur Mühle, vorhandener Ablauf in bakery.gd |

Bewusst nicht enthalten sind neue Preise, Münzgeschenke, Beziehungspunkte, Aussagen über Bram und Aufträge an Spieler.

## Zuständigkeit des Hosts

1. Auswahl nach dem Gespräch als eigene Anfrage. Ein Ausfall bedeutet nothing.
2. Bei Aufbruch und bei Ankunft den Bestand erneut prüfen. Gebucht wird nur bei der Übergabe.
3. Das neue Ereignis verweist auf das well_talk-Ereignis als Ursache. Dieses verweist weiter auf das Geschenk. So bleibt die Kette bis zur Spielerhandlung lesbar.
4. Der Gast sieht Weg und Ergebnis. Er fragt kein Modell.

## Gegenprobe

Gleicher Seed, gleiche Vorräte. Im zweiten Lauf kauft der Spieler Miras letztes freies Bündel, bevor sie aufbricht. Erwartet: share_herbs entfällt, Miras Vorrat bleibt bei eins, kein Weg, keine Buchung. Danach dieselbe Probe mit einem Kauf während des Wegs. Erwartet: Umkehr mit Grund.

## Zwei Möglichkeiten

| | A · Nur ask_for_grain | B · A und share_herbs |
|---|---|---|
| Vorteil | Nutzt den geprüften Einkauf samt Speicherpunkt und Gastansicht | Eine neue Handlung, die ohne Krise entsteht |
| Nachteil | Überschneidet sich mit der Entscheidung, die bakery.gd ohnehin trifft. Beide dürfen nie gleichzeitig bestellen. | Braucht einen neuen gespeicherten Botengang. Konkurriert mit Pflege und Absprachen um dieselben Kräuter. |
| Spürbar für Spieler | Eldas Einkauf hat einen hörbaren Anlass | Vorräte wandern aus Freundschaft, der Spieler kann dazwischenkommen |

Empfehlung: A als technische Probe, B erst nach der Entscheidung, ob Kräuter ohne Krankheit verschenkt werden sollen. Das ist eine neue Regel der Wirtschaft.
