# R-1 · Gegenprüfung Wolfsrudel

Geprüft von Astra, Branch `astra/r1-wolfsrudel`, Diff `19468b8..69ad7e4`. Arbeitsbasis `862e9f7` ändert danach nur Dokumentation. Keine Reparaturen. **Die M6-Gruppenschwelle ist für das Startrudel nicht belegt.** Die folgenden Pfade sind relativ zum Projekt.

## Hoch · Messung verwendet einen Gegner mehr

`tests/pack_test.gd:18–24,236–258` ruft immer `_sim()` mit vier Tieren auf. `scripts/world/fauna.gd:51–55,389–403` stellt drei zusammen und setzt andere Abstände. `pack_test:189` zählt sie korrekt, kämpft aber im Balancetest nie gegen diese Gruppe. Die frischen Zweier werden ausgegeben, ihre Siege haben keine Mindestschwelle.

Siege in je 30 Läufen, ohne Ausrüstung. Identische Botlogik und Zufallsfolge je Laufnummer, ohne Hindernisse.

| Aufbau | Allein nächstes Tier | Allein Leitwolf zuerst | Zu zweit |
|---|---:|---:|---:|
| Originaltest mit vier | 2 | 0 | 29 |
| Nur _sim(3) statt _sim() | 20 | 9 | nicht gemessen |
| Drei aus Startwelten, auf dieselbe Arena versetzt | 25 | 6 | 30 |

Gegenprobe zum Wiederholen im Testskript, in `_ready` statt der drei Teilaufrufe nach dem Laden der Konfiguration. Der Ausschnitt benutzt die unveränderten Hilfsfunktionen. Der Einzelgänger ist ausgeblendet. Versetzt wird der Bau samt Tieren, um den vorhandenen Botstart zu nutzen. Echte Geländewege, Netzlaufzeiten und Können von Menschen bleiben offen.

```gdscript
	_config.spawns = []
	for roles in [["guard"],["hunter"],["hunter","guard"]]:
		var n:=0
		for i in 30:
			var s:=WorldState.new()
			s.seed=i+1
			Ecology.ensure(s,36)
			var sim:=_sim(0)
			var br:=WolfBridge.new(sim,s)
			var pack:Dictionary=s.packs[0]
			var origin:=Vector3(pack.dx*0.1,0,pack.dz*0.1)
			sim.set_player("probe",origin,0)
			br.update()
			sim.remove_player("probe")
			for e in sim.enemies:
				if e.pack!=pack.id: e.gone=true
				e.pos=e.pos-origin+Vector3(42,0,43)
				e.home=e.pos
			if _fight(sim,roles,[0,0],90,i).won: n+=1
		print("seeds 1-30 ",roles," wins ",n)
```

`pack_test:57–84` kennt Ziel und Restdauer jedes Bisses genau. 60 % sind Rollversuche, keine gemessenen Ausweichquoten. Während der Rolle geht der Bot unverändert vorwärts und blockiert sich selbst für 0,45 s. Dazu fehlt menschliche Zielungenauigkeit. `combat_sim.gd:63–69,403–409` prüft Angriff und Rolle getrennt. Das ist kein fairer Beleg für die Stärke gegen Menschen. Sieg bedeutet hier Tod des Leitwolfs, auch mit Gefallenen.

## Hoch · Wiederholte Anerkennung für alte Treffer

`scripts/combat/combat_sim.gd:91,135–139,311–323`, `scripts/world/fauna.gd:378–385`. Ein Treffer bleibt am überlebenden Tier auch über Alarmende und Leitwolfwechsel hinaus. Die Löschung beim Respawn gilt nicht für permanente Wölfe. A trifft Begleiter 1 in `_sim()`, geht zum Dorf, 1800 Schritte zu 1/30 s später fällt der auf 1 HP gesetzte Leitwolf durch B. Gemessen wurden Helfer [a,b]. Bleibt der getroffene Wolf geladen, kann A auch beim nächsten Leitwolf erneut Ruf erhalten. Trennen entfernt A aus der aktuellen Spielerliste und damit aus der Wertung, eine Rückkehr unter derselben Kennung kann sie wiederherstellen. Umgekehrt geht ein echter Beitrag nach Entfernen des Kadavers verloren (`wolf_bridge.gd:41–46`). Die Probe in `pack_test:164` setzt den Eintrag direkt. Vorschlag für M6-2 ist eine Beitragsliste je Begegnung mit eindeutigem Abschluss.

## Mittel · Flucht endet durch Laden oder fehlende Spieler

`scripts/combat/combat_sim.gd:188–190,320`, `scripts/combat/wolf_bridge.gd:54–64,85–93,116–123`, `scripts/world/world_state.gd:74,121–122`. Fall aus `pack_test:184–210`, Seed 3. Direkt nach dem Tod stehen 9 s Flucht im Kampfzustand. JSON-Rundreise schon an Zeile 210, neue Bridge und Spieler am Bau ergeben sofort einen aktiven Nachfolger ohne Flucht. Gleiches bei letztem Spieler entfernen, Bridge aktualisieren, einen Schritt simulieren, Spieler wieder hinzufügen und aktualisieren. Der tote Vorgänger kann als Leiche mit Rang sichtbar bleiben. Der Test lädt erst nach 11 s. Die Natur speichert den Erben und Bau, keine Restzeit. Bei einem zweiten Spieler vor Ort bleiben die Gegner geladen.

## Mittel · Treffer zieht ein fremdes Rudel an

`scripts/combat/combat_sim.gd:92,203,361–363`. Spieler A bei (40,40), B bei (48,46), Wolf von Rudel 7 bei (40,39), einer von 8 bei (48,40), jeweils X/Z. Ein Schritt, A schlägt nach Norden, ein weiterer Schritt. Ziel des zweiten Wolfs wechselt von B zu A. Der Faktor 0,6 gilt für jeden alarmierten Verband, auch bei einem Treffer gegen einen Einzelgänger. `pack_test:153` setzt den Spielertimer direkt. Bei gewollter Bindung ans getroffene Rudel dessen Kennung mitführen.

## Mittel · Vier gleichzeitige Angriffe trotz Testtitel

`scripts/combat/combat_sim.gd:213–219,252–262`, `tests/pack_test.gd:107–118`. Ein Spieler bei (40,40), vier Tiere jeweils einen Meter entfernt in den vier Himmelsrichtungen. Nach einem Schritt sind die Ausholzeiten [0.42,0.38,0.38,0.38]. Nahe am Leitwolf ist die Obergrenze explizit aufgehoben. Sonst zählt sie je Ziel und ohne Leitwolf. Entweder diese Ausnahme dokumentieren und testen oder die Grenze global durchsetzen. Der jetzige Test zählt Ausholen in einer einzigen Fernstartlage.

## Weitere Prüfungen und Grenzen

- `scripts/combat/combat_controller.gd:192–205` akzeptiert die Schlagrichtung unabhängig von der letzten Pose. Spieler können sich serverseitig sofort ausrichten. Identität kommt vom Peer, Entfernung, Abklingzeit, Schaden und Ziel bestimmt die Simulation. Kein neuer direkter Clientbefehl für Bau, Heulen, Tod oder Belohnung im Diff. Keine Netzangriffe getestet.
- Tödlicher Schlag während 0,1 s Restheulen setzt den Wert auf −1, Tod vor Fluchtmeldung (`combat_sim.gd:104–112`). Ein alter Wolf ohne hp_max mit 15 Leben erscheint nach JSON-Rundreise als Anführer mit 50/100, als gewöhnlicher Wolf mit 15/30. Synthetischer Altstand, kein historischer Spielstand.
- `fauna.gd:369–377` versetzt nur dx/dz. Die Gruppe bleibt bis zum späteren Naturzug am alten Ort. Bei weniger als zwei Überlebenden entfällt der Bau ganz (434–438), die Chronik meldet trotzdem Flucht. In der Probe mit 10 000 Seeds, Tick 0 und Rudel 10 fand sich immer ein zulässiger Punkt. Kein Nachweis einer Garantie.
- Godot 4.7.2, frisches APPDATA je Lauf, einmaliger headless Import. `godot_console --headless --path . --quit-after 3600 res://tests/pack_test.tscn` meldete 0 Fehler. Zusätzliche isolierte Proben unter build, keine Änderung an den Tests im Repository. Keine Live-KI, keine Bildrate, kein Mehrrechnerlauf.
