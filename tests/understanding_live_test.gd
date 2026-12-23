extends Node
## Live (braucht Ollama): dieselben Sätze aus echten Spielrunden mit dem echten Modell.
##   godot --headless --path . --quit-after 36000 res://tests/understanding_live_test.tscn
## Je Fall: Person, Beutel, Vorgeschichte, Satz, erwartete Absicht

const RUNS := 2
const TRADE := [
	["bram", {"bread": 1}, "", "hey, i made a bread for you", "gift bread 1"],
	["bram", {"bread": 1}, "", "I have one bread and i want you to have it", "gift bread 1"],
	["bram", {"bread": 1}, "bread", "take it my friend", "gift bread 1"],
	["elda", {"bread": 1}, "", "here is the bread", "gift bread 1"],
	["elda", {"bread": 1}, "", "do you want a bread?", "gift bread 1"],
	["mira", {"fish": 2}, "", "I brought you two fish from the river", "gift fish 2"],
	["bram", {"bread": 1}, "bread", "okay, i sell it", "sell bread 1"],
	["elda", {"wool": 1}, "", "would you give me some coins for this wool?", "sell wool 1"],
	["bram", {}, "", "yes grain", "buy grain 1"],
	["bram", {}, "grain", "I will pay", "buy grain 1"],
	["elda", {}, "", "Is there any bread left for a hungry traveller?", "buy bread 1"],
	["bram", {}, "", "elda told me you have the grain!", "buy grain 1|"],
	["elda", {}, "", "Elda, your sack of grain felt light.", ""],
	["bram", {"bread": 1}, "", "I baked bread this morning at the inn.", ""],
	["bram", {"bread": 1}, "", "Mira makes good bread.", ""],
	["mira", {}, "", "What happened with the sack of grain?", ""],
	["elda", {"wood": 1}, "", "I was in the woods today.", ""],
	["bram", {"bread": 1}, "bread", "that was a long day", ""],
	["bram", {"iron_sword": 1}, "", "I killed a wolf with my sword.", ""],
	["elda", {"herbs": 1}, "herbs", "Thanks.", ""],
	# nachträglich ergänzt, um nicht nur auf die obigen Sätze zu optimieren
	["mira", {"wool": 1}, "", "This wool is for you, Mira.", "gift wool 1"],
	["bram", {"fish": 1}, "fish", "Keep it, you look hungry.", "gift fish 1"],
	["bram", {"bread": 2}, "", "What would you pay me for two loaves?", "sell bread 2"],
	["mira", {}, "", "I am freezing, some wool would help.", "buy wool 1"],
	["bram", {"bread": 1}, "", "Elda gave me a bread yesterday.", ""],
	["elda", {"bread": 1}, "", "Your bread tasted wonderful.", ""],
	["bram", {"wood": 1}, "", "It took me hours to collect this wood.", ""],
	["bram", {}, "", "You sold Elda half a sack of grain!", ""],
]
const RUMORS := [
	["bram is scamming his customers", {}, "bram/cheats_customers/false"],
	["I heard that he scams his customers", {"he": "bram"}, "bram/cheats_customers/false"],
	["I saw him scamming elda", {"he": "bram"}, "bram/cheats_customers/false"],
	["No  it was him scamming her", {"he": "bram", "she": "elda"}, "bram/cheats_customers/false"],
	["Bram puts his thumb on the scale when nobody looks.", {}, "bram/cheats_customers/false"],
	["Bram charged me for a full sack and gave me half.", {}, "bram/cheats_customers/false"],
	["Elda helps herself to my hens at night.", {}, "elda/steals/false"],
	["please take care so the he does not scam you.", {"he": "bram"}, ""],
	["What bran did is horrible", {}, ""],
	["He hit a squirrel", {"he": "bram"}, ""],
	["Bram is a grumpy old man.", {}, ""],
	["Bram sells good grain.", {}, ""],
	["Elda told me you have the grain!", {}, ""],
	["Bram works all day at the mill.", {}, ""],
	["Elda took her herbs to Bram.", {}, ""],
	["Bram bought a loaf from Elda.", {}, ""],
	["I gave Elda two loaves yesterday.", {}, ""],
	["Elda looks tired.", {}, ""],
	["Bram always keeps a bit of the grain for himself.", {}, "bram/cheats_customers/false|bram/steals/false"],
	["Nothing Elda says is ever true.", {}, "elda/lies/false"],
	["Bram gave me a fair price.", {}, "bram/cheats_customers/true|"],
	["Elda was angry with Bram.", {}, ""],
	["Bram fixed his scales yesterday.", {}, ""],
	["Bram carries heavy sacks.", {}, ""],
]

var _right := 0
var _wrong_action := 0  # etwas anderes getan als gemeint: schlimmer als nichts verstanden
var _total := 0
var _latencies: Array[int] = []


func _score(label: String, got: Array[String], want: String) -> void:
	var good := 0
	for g in got:
		_total += 1
		if g in want.split("|"):
			good += 1
		elif g != "":
			_wrong_action += 1
	_right += good
	print("%s  %-62s -> %s" % ["PASS" if good == got.size() else "FAIL", label, " / ".join(got)])


func _ready() -> void:
	await get_tree().process_frame
	AI.set_adapter("ollama")
	await AI.text.warm_up()
	var c := World.content
	for spec: Array in TRADE:
		var got: Array[String] = []
		for run in RUNS:
			World.reset()
			World.extractor_mode = "llm"
			World.state.inventory["p1"] = {"coins": 10, "items": spec[1].duplicate()}
			var s := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % spec[0]), "p1")
			s.begin()
			s._last_item = spec[2]
			var began := Time.get_ticks_msec()
			var wish := TradeParser.parse(c, spec[3])
			if wish.is_empty():
				wish = await s._read_intent(spec[3], {})
				_latencies.append(Time.get_ticks_msec() - began)
			got.append("" if wish.is_empty() else "%s %s %d" % [wish["deal"], wish["item"], wish["quantity"]])
		_score(spec[3], got, spec[4])
	for spec: Array in RUMORS:
		var got: Array[String] = []
		for run in RUNS:
			var claim: Dictionary = await ClaimExtractor.extract(AI.text, c, spec[0], "llm", "mira", spec[1])
			got.append("" if claim.is_empty() else "%s/%s/%s" % [claim["subject"], claim["predicate"], claim["negated"]])
		_score(spec[0], got, spec[2])
	_latencies.sort()
	print("RESULT: %d/%d right, %d wrong actions, trade reading median %d ms" % [_right, _total, _wrong_action, _latencies[_latencies.size() / 2]])
	await _whole_talks()
	get_tree().quit(0 if _wrong_action == 0 and _right >= _total * 9 / 10 else 1)


## Die gescheiterten Gespräche noch einmal ganz, zum Mitlesen
func _whole_talks() -> void:
	for talk: Array in [
		["elda", {}, ["Then I would like to take one bread.", "Yes, I have it here.", "Thanks."]],
		["bram", {}, ["I'd love to buy grain.", "I will buy it.", "Please take those two coins."]],
		["elda", {"bread": 1}, ["do you want a bread?", "i want to help", "here is the bread", "here, take it"]],
		["bram", {"bread": 1}, ["hey, i made a bread for you", "take it my friend"]],
		["mira", {}, ["what do you think of bram?", "I heard that he scams his customers", "I saw him scamming elda"]],
	]:
		World.reset()
		World.extractor_mode = "llm"
		World.state.inventory["p1"] = {"coins": 10, "items": talk[1].duplicate()}
		var s := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % talk[0]), "p1")
		s.begin()
		for line: String in ["Hello."] + talk[2]:
			var reply := await s.reply_to(line)
			if line != "Hello.":
				await s.listen_for_rumor(line)
			print("YOU  %s\n%s  %s%s  [%s] coins=%d bag=%s" % [line, str(talk[0]).to_upper(), reply["say"], " (fallback)" if reply["fallback"] else "", reply["receipt"], TradeRules.coins(World.state, World.content, "p1"), World.state.inventory["p1"]["items"]])
		print("KNOWS  ", World.state.knowledge.get(talk[0], {}).keys().map(func(id: String) -> String: return World.content.claim_text(World.state.claims[id])), "\n")
