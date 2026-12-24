# R-2 · Gegenprüfung von K-1

Branch `astra/r2-rudel`. Geprüft wurde `302cf69` auf dem Stand `7b26c4f`. Keine Reparaturen. **Die Standardszenarien bestehen. Die Speicherung der Flucht und die Anerkennung nach kurzer Abwesenheit bleiben lückenhaft.** Für das Verhalten von Menschen reichen die Botwerte nicht aus.

## Mittel · Schon ein leerer Simulationsschritt löscht die Hilfe

`scripts/combat/wolf_bridge.gd:54–63`, `scripts/combat/combat_sim.gd:213–229,346–360`. A trifft einen Begleiter und trennt die Verbindung als letzter Spieler im Gebiet. Die Brücke entfernt die Tiere. Der nächste Schritt löscht das gesamte Rudel aus der Simulation, einschließlich der Helferliste. A ist sofort wieder da, als B den Leitwolf besiegt. Gemeldet wurde nur B. A fehlt bei der Anerkennung, obwohl weder das Zeitlimit noch der Tod des Leitwolfs den vorigen Kampf beendet hatte. Laut K-1-Übergabe zählt ein vor dem Ende zurückgekehrter Helfer mit. Bei dauerhaft materialisiertem Rudel funktioniert das Löschen nach Ruhe und beim Führungswechsel. Kein erneuter Ruf für alte Treffer im Standardtest.

Empfehlung für Claude: Beiträge mit Ablaufzeit auch über eine kurze Entladung erhalten. Gegenprobe einmal vor und einmal nach Ablauf des Alarms plus 30 Sekunden, mit denselben Charakterkennungen.

## Mittel · Letzter Überlebender verliert beim Laden die Flucht

`scripts/world/fauna.gd:424–442`, `scripts/combat/combat_sim.gd:116–123`, `scripts/combat/wolf_bridge.gd:63–66,80–99,110–113`. Zwei Begleiter töten, dann den Leitwolf. Der Todeshandler löst das Zweier-Rudel auf und setzt den letzten Wolf auf Rudel 0, bevor das Signal zum Speichern der Flucht kommt. Ohne Laden läuft er unter seiner bisherigen Rudelnummer davon. Nach sofortigem Speichern und Laden ist derselbe Wolf ein normaler Einzelgänger. Gemessen 9 s vor, 0 s nach dem Laden, ein lebender Wolf. Für diesen Fall braucht die verbleibende Zeit einen Speicherort am Tier oder einen bis zum Fluchtende erhaltenen Rudeldatensatz.

## Mittel · Tagesaktualisierung und Laden überspringen die Flucht

`scripts/world/ecology.gd:118–119`, `scripts/world/fauna.gd:59–64`, `scripts/combat/combat_controller.gd:376–382`. Leitwolf kurz vor dem täglichen Naturdurchlauf besiegen. Bei Tick 37 mit 36 Ticks pro Tag löscht der Durchlauf den gespeicherten Wert unabhängig vom Alter. Speichern und Laden vor dem nächsten Brückenupdate ergab sofort wieder einen Leitwolf und 0 statt 9 s Flucht. Im laufenden Kampf kann das nächste Brückenupdate den Wert wiederherstellen. Das Zeitfenster ist daher kurz. Nur nach tatsächlichem Ablauf löschen.

Zusätzlich bleibt ohne Spieler die Restzeit bis zur Rückkehr oder Tagesaktualisierung stehen. Nach 30 Sekunden ohne Spieler im Gebiet blieben alle 9 Sekunden übrig. Das erfüllt „Restzeit übersteht leere Umgebung“, unterscheidet sich aber von einer in Weltzeit laufenden Frist. Die beiden Zeitregeln sollten zusammenpassen.

## Übrige Punkte

- `scripts/combat/combat_sim.gd:97–105,395–400` bindet die Zielgewichtung an das zuletzt getroffene Rudel. Die Zweirudelprobe besteht. Ein unabhängiger Alarm durch Nähe ist weiter möglich.
- `scripts/combat/combat_sim.gd:177–181,203–209,288–297` prüft beide Angriffswege pro Ziel über alle Rudel. Direkt am Leitwolf mit einem und zwei Rudeln hält die Grenze von drei gleichzeitigen Angriffsvorbereitungen. Sie garantiert keinen Mindestabstand zwischen aufeinanderfolgenden Treffern.
- `tests/pack_test.gd:28–47,431–481` übernimmt die vier Tiere realer neuer Täler einschließlich Abständen und Aggression. Die Schwellen bestehen. Alte Spielstände mit kleineren Rudeln sind davon ausgenommen.

## Spielstärke und Aussagekraft

Siege je 120 Welten, Seeds 1 bis 120. Mittlere Spalte ist der unveränderte Test. Für die anderen Spalten wurde nur die Wahrscheinlichkeit für den Rollversuch in einer temporären Kopie von `tests/pack_test.gd:124` verändert. Abklingzeit und Unverwundbarkeit bleiben gleich. Die Chance ist keine garantierte Ausweichquote.

| Strategie | 30 % | 60 % | 90 % |
|---|---:|---:|---:|
| Allein, zuerst Leitwolf | – | 0 | – |
| Allein, nächstes Tier | 0 | 9 | 66 |
| Allein, beste Ausrüstung und Fähigkeit | – | 40 | – |
| Zwei ohne Ausrüstung | 57 | 112 | 120 |
| Zwei mit etwas Ausrüstung | 116 | 119 | 120 |
| Drei ohne Ausrüstung | – | 120 | – |

Das vorbereitete Duo gewinnt robust. Beim Solo-Bot steigt die Quote von 7,5 % auf 55 %, wenn er häufiger rechtzeitig rollt. Das widerlegt keine getestete Schwelle, zeigt aber die Abhängigkeit von der Botannahme. Ein geübter Mensch ist damit nicht vermessen.

Der Bot kennt Ziel, Restzeit jedes Angriffs und Position aller Tiere. Er reagiert bei 0,18 s Restzeit, dreht sofort und kämpft auf freier Fläche. Er nutzt das normale Tempo 3,7 m/s, aber keinen Sprint, keine Beschleunigung, Hindernisse oder Netzverzögerung. Die Rolle gibt Schutz und eine Angriffspause, ohne den Bewegungsablauf aus `scripts/player3d.gd:150–154,250–261` mit 8,5 m/s für 0,42 s nachzuspielen. Im Messmodus gibt er am Boden sofort auf. Sieg bedeutet Tod des Leitwolfs. Für T-1 zunächst Solo und Duo mit gleicher Ausrüstung messen, Rollversuche, Treffer, Aufhelfen und Überlebende getrennt erfassen.

## Reproduktion

Godot 4.7.2, eigener Worktree, vor jedem Lauf leeres APPDATA. Nach Headless-Import jeweils `godot_console --headless --path . --quit-after 3600 res://tests/pack_test.tscn` ohne Zusatz (0 Fehler) und mit `-- runs=120` (sechs Messreihen, keine Assertions in diesem Modus). Keine KI- oder Bildratenmessung. Keine erneute Gesamtsuite.

Für die Randfälle diese temporäre Node-Szene mit dem folgenden Skript als Wurzel starten. Wie im vorhandenen Test setzt `_strike` den Schlag gezielt und die Probe verkürzt die Lebenspunkte. Die Signale verwenden die Brücke wie im Fluchttest. Die Prüfung umfasst den JSON-Rundlauf des Weltzustands, keine echte Netzwerkverbindung. `midnight` bezeichnet hier den täglichen Naturdurchlauf bei Slot 1.

```gdscript
extends "res://tests/pack_test.gd"
func _ready() -> void:
	_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json"))
	for mode in ["last","exit","midnight","long"]:
		var s := WorldState.new()
		s.seed = 3
		Ecology.ensure(s, 36)
		var sim := _sim(0)
		var bridge := WolfBridge.new(sim, s)
		sim.enemy_died.connect(bridge.on_enemy_died.unbind(2))
		sim.pack_broken.connect(bridge.on_pack_broken.unbind(2))
		var pack := int(s.packs[0]["id"])
		var here := Vector3(int(s.packs[0]["dx"]) / 10.0, 0, int(s.packs[0]["dz"]) / 10.0)
		sim.set_player("a", here, 0.0)
		bridge.update()
		var members := sim.enemies.filter(func(e): return e.pack == pack and e.kind == "wolf")
		var leader: Dictionary = sim.enemies.filter(func(e): return e.kind == "leader")[0]
		if mode=="last":
			for i in 2:
				members[i].hp = 1
				_strike(sim,"a",members[i].id)
		if mode=="exit":
			_strike(sim,"a",members[0].id)
			sim.remove_player("a")
			bridge.update()
			sim.step(STEP)
			sim.set_player("a",here,0.0)
			bridge.update()
			leader = sim.enemies.filter(func(e): return e.kind=="leader" and not e.gone)[0]
		var names := []
		sim.pack_broken.connect(func(_id,_who,h): names.append(h))
		sim.set_player("b", here, 0.0)
		leader.hp=1
		_strike(sim,"b",leader.id)
		print(mode," helpers=",names," flee=",bridge._flees(pack))
		if mode=="long":
			sim.remove_player("a")
			sim.remove_player("b")
			bridge.update()
			for i in 900:
				sim.step(STEP)
				if i%30==0: bridge.update()
		if mode=="midnight":
			s.tick=37
			Ecology.tick(s,36)
		s=WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
		sim=_sim(0)
		sim.set_player("a",here,0.0)
		bridge=WolfBridge.new(sim,s)
		bridge.update()
		print(mode," after load flee=",bridge._flees(pack)," leaders=",sim.enemies.filter(func(e): return e.kind=="leader").size()," wolves=",sim.enemies.size())
	get_tree().quit()
```
