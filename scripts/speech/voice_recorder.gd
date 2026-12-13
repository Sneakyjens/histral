class_name VoiceRecorder
extends Node
## Mikrofon-Aufnahme für Push-to-talk. Das Mikrofon läuft ab Spielstart auf einem
## stummen Bus (sonst fehlen die ersten Silben); start()/stop() schneiden nur aus.
## Liefert 16 kHz Mono, 16 Bit.

const BUS_NAME := "Record"
const PRE_ROLL_SEC := 0.3  # so viel vor dem Tastendruck mitnehmen
const MAX_SEC := 20.0

var _capture: AudioEffectCapture
var _rate := 48000.0
var _pre := PackedFloat32Array()
var _take := PackedFloat32Array()
var _recording := false
var peak := 0.0


func _ready() -> void:
	_rate = AudioServer.get_mix_rate()
	# Ohne Fenster (Tests) gibt es kein Mikrofon
	if DisplayServer.get_name() == "headless" or AI.preview:
		return
	_capture = _ensure_bus()
	var player := AudioStreamPlayer.new()
	player.stream = AudioStreamMicrophone.new()
	player.bus = BUS_NAME
	add_child(player)
	player.play()


func _process(_delta: float) -> void:
	_drain()


func start() -> void:
	_drain()
	peak = 0.0
	_take = _pre.duplicate()
	_recording = true


func stop() -> PackedInt32Array:
	_drain()
	_recording = false
	var samples := resample_to_16k(_take, _rate)
	_take = PackedFloat32Array()
	return samples


## Rechnet Mono-Floats (-1..1) auf 16 kHz / 16 Bit um (Mittelwert je Abschnitt).
static func resample_to_16k(mono: PackedFloat32Array, source_rate: float) -> PackedInt32Array:
	var ratio := source_rate / SttRequest.SAMPLE_RATE
	var out := PackedInt32Array()
	out.resize(int(mono.size() / ratio))
	for i in out.size():
		var from := int(i * ratio)
		var to := mini(maxi(int((i + 1) * ratio), from + 1), mono.size())
		var sum := 0.0
		for j in range(from, to):
			sum += mono[j]
		out[i] = clampi(roundi(sum / (to - from) * 32767.0), -32768, 32767)
	return out


func _drain() -> void:
	if _capture == null:
		return
	var available := _capture.get_frames_available()
	if available <= 0:
		return
	var frames := _capture.get_buffer(available)
	var mono := PackedFloat32Array()
	mono.resize(frames.size())
	for i in frames.size():
		mono[i] = (frames[i].x + frames[i].y) * 0.5
	if _recording:
		var maximum := int(MAX_SEC * _rate)
		peak *= 0.8
		for sample in mono:
			peak = maxf(peak, absf(sample))
		if _take.size() + mono.size() <= maximum:
			_take.append_array(mono)
		elif _take.size() < maximum:
			_take.append_array(mono.slice(0, maximum - _take.size()))
		return
	_pre.append_array(mono)
	var keep := int(PRE_ROLL_SEC * _rate)
	if _pre.size() > keep:
		_pre = _pre.slice(_pre.size() - keep)


func _ensure_bus() -> AudioEffectCapture:
	var index := AudioServer.get_bus_index(BUS_NAME)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS_NAME)
		AudioServer.set_bus_mute(index, true)  # sich nicht selbst hören
		var effect := AudioEffectCapture.new()
		effect.buffer_length = 0.5
		AudioServer.add_bus_effect(index, effect)
	return AudioServer.get_bus_effect(index, 0) as AudioEffectCapture
