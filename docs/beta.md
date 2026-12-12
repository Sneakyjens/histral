# Beta-Plan (festgelegt 12.12.2026)

## Entscheidungen des Entwicklers
- **Zielgruppe:** 5–10 Freunde/Tester (kein öffentlicher Start)
- **Darstellung:** 3D, realistisch
- **Mehrspieler:** Koop 2–4 Spieler, ein Spieler hostet; MMO-Server später (Architektur so bauen, dass es möglich bleibt)
- **KI:** läuft beim Host-Spieler (starker PC, wie Entwickler-PC), Mitspieler brauchen nur Internet; kein Mietserver, Kosten ~0 €/Monat
- **Sprache:** Kern, muss rein (Sprechen per Mikrofon, NPC antwortet mit Stimme)
- **Spielinhalt (Wunsch):** Reden/Gerüchte/Beziehungen, Quests, Handel/Wirtschaft, Kampf
- **Zeit:** 15+ Std./Woche, kein fester Termin

## Widersprüche, die geklärt wurden
- „KI aus der Cloud“ + „unter 50 €/Monat“ + Sprache: nicht vereinbar → KI beim Host
- „Ein Spieler hostet“ ist Koop, nicht MMO → Koop jetzt, MMO später
- „Alles zugleich“ (Reden, Quests, Handel, Kampf) ist sehr groß → in Stufen (unten)

## Stufen (Grobschätzung, bei 15 Std./Woche; echte Dauer wird unsicher bleiben)
| Stufe | Inhalt | Fertig, wenn … | Grobe Dauer |
|---|---|---|---|
| B0 Fundament | Simulationskern mit Befehlen/Ereignissen getrennt von der Darstellung, Mehrspieler-Grundgerüst (Host + Clients, Welt synchron) | 2 Spieler laufen im 3D-Dorf, sehen sich und dieselben NPCs | 6–8 Wochen |
| B1 Reden im Koop | Gespräche beider Spieler mit denselben NPCs, Gerüchte/Chronik gemeinsam, Sprache beim Host | Gerücht von Spieler A erreicht NPC, mit dem Spieler B spricht | 4–6 Wochen |
| B2 Quests | Aufträge von NPCs, Fortschritt pro Spieler, Belohnungen, Speichern | Ein Auftrag von Start bis Belohnung, übersteht Neustart | 4–6 Wochen |
| B3 Handel | Gegenstände, Geld, Inventar, Handel mit NPCs und zwischen Spielern, einfache Preise | Spieler tauschen/kaufen sicher, kein Duplizieren | 4–6 Wochen |
| B4 Kampf | Gegner, Waffen, Leben/Tod, Animationen, Balance | Ein Kampf ist spielbar und serverseitig nachvollziehbar | 8–12 Wochen |
| B5 Beta-Reife | Installer/Download, Fehlerberichte, Leitfaden, Stabilität, Sicherheit (Spieler-Eingaben, KI-Missbrauch) | Tester starten es ohne dich | 4–6 Wochen |
| Grafik (parallel) | Figuren, Häuser, Natur: realistischer Stil, Assets kaufen/anfertigen | Dorf sieht stimmig aus | laufend |

Summe grob 7–11 Monate. Die erste Beta für Freunde kann nach B2 oder B3 starten (ohne Kampf), Kampf kommt als Update.

## B0 in Etappen (jede lauffähig, headless testbar; Details in docs/konzept.md "Koop-Netzwerk B0")
1. (FERTIG 12.12.2026) Sim-Schnitt ohne Netz: `World` bekommt `player_id` statt `PLAYER_ID`; ein Befehlseingang `World.apply(player_id, cmd)` liefert Ereignisse. Test: `world_test` mit zwei Spielern
2. (FERTIG 12.12.2026) `NpcActor` aufteilen: Server-Teil (`NpcSession` pro Spieler und NPC) und Client-Teil (Dialogfeld, SpeechPlayer), lokal über Loopback verbunden. Test: `dialogue_flow_test` bleibt grün
3. (FERTIG 12.12.2026, tools/test_net.ps1) Autoload `Net` (offline/host/client/server), Start per Kommandozeile und Menü, Test mit Host und Client auf 127.0.0.1
4. (FERTIG 12.12.2026, tools/test_coop.ps1) Spieler spawnen und Positionen synchronisieren; Fertig-Kriterium: zwei Spieler sehen sich und dieselben NPCs
5. Echttest mit einem Freund (Portfreigabe oder Tailscale), Ping/Bandbreite mit F3
Nicht in B0: KI-Gespräche und Sprache übers Netz (B1), Lobby/Relay, Anti-Cheat, dedizierter Server, Accounts

## Technische Risiken
- **Hardware des Hosts:** KI, Sprache und 3D auf einer 12-GB-Karte sind knapp (Messung: ~11,5 GB belegt). Der Host muss eine ähnliche Karte haben; Spieler ohne starke Karte können nur beitreten.
- **Synchronisation:** NPC-Gedächtnis, Gerüchte und Chronik müssen im Host liegen; Clients bekommen nur Ergebnisse.
- **Missbrauch:** Spielertext/Sprache geht in die KI → Eingaben prüfen, Ergebnisse nur über Regeln wirksam machen (Prinzip „KI schlägt vor, Regeln entscheiden“ gilt auch für Quests, Handel, Kampf).
- **Assets:** Realistische Häuser und Figuren sind nicht kostenlos zu bekommen; Budget oder Eigenfertigung nötig.
- **Lizenz/Recht:** Steam verlangt KI-Offenlegung (später); Test mit Freunden unkritisch.

## Offene Fragen an den Entwickler
- Hat dein Router eine öffentliche IPv4 (Portfreigabe) oder DS-Lite (dann Tailscale)? Entscheidet die Verbindungsart
- (erledigt: Entwickler hostet immer, Mitspieler brauchen keine starke Hardware)
- (erledigt: Dorf bleibt Basis; Asset-Budget 0 €, nur freie Quellen)
