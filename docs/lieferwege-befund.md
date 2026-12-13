# Kräuter auf dem Dorfplatz

Stand 13.12.2026 · Vorarbeit zu V4. Die Gegenproben für die Reihenfolge der Lieferungen, Eingriffe während des Wegs und volle Lager laufen in tests/residents_test.gd. tests/coop3d_test.gd prüft den Verbrauch samt Lagerbestand beim Gast. tests/coop_herbs_test.gd prüft dieselbe Ausgangslage mit zwei Reihenfolgen auf Host und Gast. Beide sehen Route, Umkehr und die jeweiligen Bestände.

## Warum das Ziel der Lieferung zählt

Mira hat zwei Bündel, Elda hat Fieber. Ein Bündel könnte in Eldas Vorrat wandern oder direkt bei der Pflege verbraucht werden. Im Spiel sind das zwei unterschiedliche Vorgänge. Ein einzelnes Bündel darf nur eine dieser Folgen haben.

| Moment | Absprache zur Vorratshilfe | Persönliche Hilfe |
|---|---|---|
| Auslöser | rumor_spread.gd ruft VillagePacts.tick auf. Eine aktive Regel beobachtet einen Bestand. | ResidentPlans.options prüft Krankheit, ausstehende Hilfe, gesunden Helfer und mindestens zwei Bündel. |
| Absender und Ziel | Regel give, beispielsweise mira.herbs.elda. Ein freier Lagerplatz ist nötig. | participants bestimmt den Helfer aus der Situation und die erkrankte Person als Ziel. |
| Beim Aufbruch | Bisher kein Weg. Der Welttakt prüft Schwelle, Reserve, Gültigkeit und Platz. | Der Director setzt departed. Mira besitzt die Kräuter weiter. Der Weg reserviert kein Bündel. |
| Letzte Prüfung | Unmittelbar vor Economy.take in village_pacts.gd. Danach Economy.put, uses um eins erhöhen und vier Takte Abstand. | ResidentPlans.deliver prüft options vor dem Verbrauch erneut. Ein Bündel verkürzt die Krankheit um HERB_TICKS. Kein Einlagern, assisted wird gesetzt. |
| Hilfe durch Spieler | Die nächste Prüfung sieht geänderte Vorräte. Volles Lager blockiert die Lieferung. | Ein Geschenk an die erkrankte Person setzt player_treated. Eine laufende Behandlung durch Mira entfällt. |
| Krankheit unterwegs | Ein erkrankter Geber darf beim Takt nichts abgeben. | Bei Krankheit der Helferin oder Genesung des Ziels vor Übergabe entfallen die Optionen. Sie kehrt um. |
| Abbruch und Rückgabe | Der direkte Transfer hat keinen Zwischenzustand. | Vor der Übergabe gehört alles weiter Mira. Eine Rückbuchung würde Kräuter erzeugen. |
| Laden und Koop | Regel, uses, next und Lager gehören zur Welt des Hosts. | Der Director speichert Wegpunkt und Rückkehr für die Pflege in village:aid_run, für Kornhilfe in village:aid_run:bread_runs_out. Ein früherer einzelner Kornweg wird beim Laden zugeordnet. Er stellt die Route aus der Situation wieder her. Positionsmeldungen an Gäste buchen nichts. Nach assisted darf kein zweiter Verbrauch stattfinden. |

## Gegenproben und offene Fälle

1. **Konkurrenz um das letzte freie Bündel.** Gleicher Seed, zwei Kräuter bei Mira, Reserve eins, Platz bei Elda. Einmal die Regel vor Ankunft ausführen, einmal erst danach. Im ersten Fall endet der Botengang ohne Behandlung. Im zweiten bleibt keine Ware für die Absprache. Mira hat am Ende jeweils ein Bündel. Nur im ersten Fall wächst Eldas Lager. Nur im zweiten verkürzt sich das Fieber durch Mira.
2. **Hilfe auf halbem Weg.** Einmal schenkt ein Spieler der kranken Elda Kräuter, einmal unterlässt er es. Vergleiche player_treated, assisted, Krankheitsbeginn, beide Lager und die Ereignistypen gift, neighbour_help und pact_delivery. Eine neue Implementierung darf dieselbe Gabe nicht nochmals als Behandlung verbuchen. Das erste Bündel wird bei Fieber verbraucht. Nur der Überschuss geht ins Lager. Fehlt dafür Platz, wird die ganze Gabe abgelehnt. Die Chronik verknüpft die Umkehr mit dem auslösenden Ereignis.
3. **Volles Lager.** Lagerhilfe muss ausbleiben, direkte Behandlung bleibt möglich. Beide Fälle vor und nach einem JSON-Rundweg sowie mit Gast prüfen. Ein Gast trennt die Verbindung unmittelbar vor der Ankunft. Die Bilanz des Hosts muss gleich bleiben.
4. **Belege.** Szenen tests/residents_test.tscn und tests/pacts_test.tscn für isolierte Regeln, tests/coop3d_test.tscn für die gemeinsame Sicht. Vor der ersten Buchung und nach Rückkehr jeweils die sichtbare Person, den Bestand und die Chronik vergleichen.

## Zwei technische Wege für sichtbare Absprachen

**A · Ware bis zur Ankunft beim Geber lassen.** Den bestehenden Director und die Prüfung von ResidentPlans nutzen. Der Host prüft die Absprache erst am Ziel abschließend. Wenig zusätzlicher Speicherzustand und einfache Umkehr. Das Bündel bleibt während des Wegs verkäuflich. Deshalb vor der Buchung nur eine leere Tasche zeigen. Vorab festlegen, was bei Ablauf der Absprache unterwegs passiert.

**B · Ware ab Abholung mitführen.** Das Muster aus bakery.gd übernehmen. Die Ware wechselt bei Abholung in einen eigenen gespeicherten Transportzustand. Auf der Rückkehr kann ein volles Lager die Einlagerung verzögern. Das erlaubt sichtbare Ladung und verhindert einen zweiten Verkauf. Zusätzlich braucht es Regeln für unterwegs erkrankte Träger, abgelaufene Absprachen und belegte Rückgabeplätze.

Für die erste Vergleichsszene genügt A. Soll die sichtbare Last von Beginn an einen echten Besitzwechsel bedeuten, braucht es B. Die Entscheidung bleibt offen. Keine der Alternativen ist für Dorfabsprachen implementiert.
