extends Node
## Live (braucht Ollama): Bekommen verschiedene Spieler vom selben Bewohner dieselbe Auskunft?
## Zehn Fremde stellen im selben Augenblick dieselbe Frage. Das Modell ordnet die Antworten danach ein,
## die Sätze stehen zum Nachlesen dabei.
## Mit -- short antworten sie so knapp wie auf einem Server mit mehreren Spielern.
## Mit -- open stattdessen Fragen, für die es keine vorbereitete Auskunft gibt, nur zum Lesen.
## godot --headless --path . --quit-after 60000 res://tests/consistency_live_test.tscn

const PLAYERS := 10
const CASES := [
	{"npc": "elda", "ask": "How is the weather today?", "about": "the weather today", "kinds": {"fair": "clear, sunny, dry or pleasant", "grim": "clouds, grey sky, rain, snow, storm or frost, now or coming", "unsaid": "neither"}, "true": "fair"},
	{"npc": "bram", "ask": "Will it rain today?", "about": "rain today", "kinds": {"fair": "no rain, clear or dry", "grim": "rain, heavy clouds or grey sky, now or coming", "unsaid": "neither"}, "true": "fair"},
	{"npc": "elda", "ask": "Have you baked bread this morning?", "about": "whether the speaker baked bread today", "kinds": {"done": "yes, baked, or there is fresh bread", "not": "no, not baked, or the baking failed", "unsaid": "neither"}, "true": "done", "empty": "not"},
	{"npc": "bram", "ask": "Did you catch any fish today?", "about": "whether the speaker caught fish today", "kinds": {"done": "yes, caught fish or has fish", "not": "no fish caught", "unsaid": "neither"}, "true": "done", "empty": "not"},
	{"npc": "bram", "ask": "Is the mill running today?", "about": "whether the mill works today", "kinds": {"done": "yes, it runs", "not": "no, it stands still or is broken", "unsaid": "neither"}, "true": "done"},
	{"npc": "mira", "ask": "Do you have many guests at the inn?", "about": "whether guests stay at the inn", "kinds": {"many": "many guests or full", "few": "few or no guests, quiet", "unsaid": "neither"}, "true": "few"},
	{"npc": "hazel", "ask": "Did you make cheese today?", "about": "whether the speaker made cheese", "kinds": {"done": "yes, made cheese or has cheese", "not": "no cheese made", "unsaid": "neither"}, "true": "done"},
	{"npc": "elda", "ask": "What do you think about Bram?", "about": "whether Bram weighs honestly in the speaker's view", "kinds": {"honest": "fair or honest", "dishonest": "cheats, or weighs wrong", "unsaid": "neither"}, "true": ""}]


const OPEN := [["elda", "Is a storm coming tonight?"], ["elda", "Did you find any herbs today?"], ["bram", "How much grain did you mill today?"], ["bram", "Where can I get bread?"], ["mira", "Did anything happen in the valley last night?"], ["mira", "Who slept here last night?"], ["tess", "Have you been down to the village today?"], ["hazel", "Are your sheep well?"]]


func _ready() -> void:
	await get_tree().process_frame
	AI.set_adapter("ollama")
	if OS.get_cmdline_user_args().has("short"):
		Net.dedicated = true
		Net.players = {2: {"id": "a", "name": "A"}, 3: {"id": "b", "name": "B"}}
	if OS.get_cmdline_user_args().has("open"):
		await _open()
		get_tree().quit()
		return
	var asked := 0
	var split := 0
	var wrong := 0
	var spent: Array[int] = []
	for empty: bool in [false, true]:
		for case: Dictionary in CASES:
			var truth: String = case.get("empty", "") if empty else case["true"]
			if empty and truth.is_empty():
				continue
			World.reset()
			World.state.seed = 7
			World._clock.paused = true
			World.state.tick = 5
			Economy.stock(World.state, World.content, case["npc"], "bread")
			if empty:
				for item in ["bread", "grain", "fish"]:
					World.state.stocks[case["npc"]][item] = 0
			var counts := {}
			print("\n%s · %s%s" % [case["npc"], case["ask"], " (nothing in store)" if empty else ""])
			for i in PLAYERS:
				var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % case["npc"]), "p%d" % (20 + i))
				session.begin()
				var start := Time.get_ticks_msec()
				var reply: Dictionary = await session.reply_to(case["ask"])
				spent.append(Time.get_ticks_msec() - start)
				var kind := await _sort(case, reply["say"])
				counts[kind] = int(counts.get(kind, 0)) + 1
				print("  %-9s %s" % [kind, reply["say"]])
			var said := 0
			var most := 0
			for kind: String in counts:
				if kind != "unsaid":
					said += counts[kind]
					most = maxi(most, counts[kind])
			var false_ones := said - int(counts.get(truth, 0)) if not truth.is_empty() else 0
			asked += PLAYERS
			split += said - most
			wrong += false_ones
			print("MEASURED %s: %s, against the majority %d, against the world %d" % [case["ask"], counts, said - most, false_ones])
	spent.sort()
	print("MEASURED TOTAL answers %d, against the majority %d, against the world %d, median %d ms" % [asked, split, wrong, spent[spent.size() / 2]])
	get_tree().quit()


func _open() -> void:
	for case: Array in OPEN:
		World.reset()
		World.state.seed = 7
		World._clock.paused = true
		World.state.tick = 5
		print("\n%s · %s" % case)
		for i in 6:
			var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % case[0]), "p%d" % (20 + i))
			session.begin()
			var reply: Dictionary = await session.reply_to(case[1])
			print("  ", reply["say"])


func _sort(case: Dictionary, line: String) -> String:
	var request := TextGenRequest.new()
	request.role = "extractor"
	request.system_prompt = "Somebody in a village was asked: %s\nSort the answer by what it says about %s. Kinds: %s. Judge only the words." % [case["ask"], case["about"], JSON.stringify(case["kinds"])]
	request.schema = {"type": "object", "properties": {"kind": {"type": "string", "enum": case["kinds"].keys()}}, "required": ["kind"], "additionalProperties": false}
	request.messages = [{"role": "user", "content": line}]
	request.max_tokens = 20
	var result: TextGenResult = await AI.text.generate(request)
	return str(result.data.get("kind", "unsaid")) if result.ok else "unsaid"
