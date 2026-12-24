extends Node
## Netz-Test mit zwei Prozessen (Host und Client auf 127.0.0.1). Start über tools/test_net.ps1:
##   godot --headless --path . res://tests/net_test.tscn -- role=host port=7791
##   godot --headless --path . res://tests/net_test.tscn -- role=client port=7791

var _role := "host"
var _port := 7791
var _failures := 0
var _guest := ""


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + "[" + _role + "] " + label)
	if not condition:
		_failures += 1


func _wait_until(condition: Callable, seconds: float) -> bool:
	var waited := 0.0
	while waited < seconds:
		if condition.call():
			return true
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	return false


func _finish() -> void:
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(1 if _failures > 0 else 0)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
		elif arg.begins_with("port="):
			_port = int(arg.trim_prefix("port="))
	await get_tree().process_frame
	World.reset()
	if _role == "host":
		await _run_host()
	else:
		await _run_client()
	_finish()


func _run_host() -> void:
	Net.local_name = "Host"
	_check("host starts", Net.host(_port) == OK)
	_check("host is authority", Net.is_authority() and Net.local_player_id() == "p1")
	var joined := await _wait_until(func() -> bool: return Net.players.size() == 2, 15.0)
	_check("a client joined with a name", joined)
	if joined:
		var names := []
		_guest = Net.player_id_of(_client_peer())
		for entry: Dictionary in Net.players.values():
			names.append(entry["name"])
		_check("host knows both names", names.has("Host") and names.has("Anna"))
	# Zustand ändern: der Client muss ihn als Schnappschuss bekommen
	Net.send_command({"cmd": "learn_name", "npc": "mira", "name": "Tom"})
	_check("host changed its world", World.state.player_name("mira", "p1") == "Tom")
	# Befehle von Clients prüft der Host: unbekannte werden abgewiesen (kein Absturz, keine Änderung)
	await _wait_until(func() -> bool: return Net.players.size() == 1, 25.0)  # bis der Client wieder geht
	_check("client's forbidden command did not change the world", World.state.player_name("mira", _guest) == "" and _guest.begins_with("c_"))


func _client_peer() -> int:
	for peer_id: int in Net.players.keys():
		if peer_id != 1:
			return peer_id
	return 0


func _run_client() -> void:
	Net.local_name = "Anna"
	_check("client connects", Net.join("127.0.0.1", _port) == OK)
	var connected := await _wait_until(func() -> bool: return multiplayer.get_peers().size() > 0, 10.0)
	_check("connected to the host", connected)
	var got := await _wait_until(func() -> bool: return World.state.player_name("mira", "p1") == "Tom", 10.0)
	_check("client received the host's world", got)
	_check("client has its own id", Net.local_player_id().begins_with("c_"))
	_check("client does not run the clock", World._clock.is_stopped())
	# unerlaubter Befehl (Client darf nur erlaubte Befehle schicken): wird beim Host abgewiesen
	Net.send_command({"cmd": "learn_name", "npc": "mira", "name": "Hacker"})
	await get_tree().create_timer(1.5).timeout
	_check("snapshot still shows the host's world", World.state.player_name("mira", Net.local_player_id()) == "")
	# Gespräch über den Host (B1): Antwort kommt vom Host-Gehirn
	var replies := []
	Net.talk_reply.connect(func(r: Dictionary) -> void: replies.append(r))
	Net.talk_begin("elda")
	_check("greeting answer arrives", await _wait_until(func() -> bool: return replies.size() == 1, 10.0))
	_check("answer is from Elda with text", replies.size() == 1 and replies[0]["npc"] == "elda" and not str(replies[0]["say"]).is_empty())
	await get_tree().create_timer(0.5).timeout
	Net.talk_say("elda", "How is the weather?")
	_check("second answer arrives", await _wait_until(func() -> bool: return replies.size() == 2, 10.0))
	Net.talk_begin("nobody")
	Net.talk_begin("../../config/ai")
	Net.talk_say("elda", "")
	await get_tree().create_timer(1.0).timeout
	_check("unknown NPC and empty text get no answer", replies.size() == 2)
	# Sprache über den Host: Aufnahme hin, Text und Stimme zurück (Mock-KI)
	var chunks := []
	var starts := []
	Net.voice_chunk.connect(func(w: PackedByteArray, first: bool) -> void:
		chunks.append(w)
		starts.append(first))
	var heard := []
	Net.heard.connect(func(ok: bool, text: String, reason: String) -> void: heard.append([ok, text, reason]))
	var speech := PackedInt32Array()
	speech.resize(16000)  # 1 s Ton
	for i in speech.size():
		speech[i] = int(sin(i * 0.2) * 8000.0)
	Net.transcribe_remote(speech)
	_check("host transcribes the recording", await _wait_until(func() -> bool: return heard.size() == 1, 10.0) and heard[0][0] and not str(heard[0][1]).is_empty())
	Net.transcribe_remote(PackedInt32Array([1, 2, 3]))
	await _wait_until(func() -> bool: return heard.size() == 2, 10.0)
	_check("too short recording is reported", heard.size() == 2 and not heard[1][0] and heard[1][2] == "not_heard")
	await get_tree().create_timer(0.5).timeout
	Net.talk_say("elda", "Tell me about the valley.")
	_check("voice chunks arrived from the host", await _wait_until(func() -> bool: return chunks.size() >= 1, 10.0) and WavStream.from_bytes(chunks[0]) != null)
	_check("the first piece says that an answer begins", starts[0])
	Net.leave()
