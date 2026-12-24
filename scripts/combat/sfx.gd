class_name Sfx
extends RefCounted
## Platzhalter-Töne, rechnerisch erzeugt (kein Download, keine Lizenzfrage).
## Später durch echte CC0-Aufnahmen ersetzbar: nur die Namen in make() bleiben gleich.

const RATE := 22050


static func make(kind: String) -> AudioStreamWAV:
	match kind:
		"swing":
			return _noise(0.22, 900.0, 0.35, 0.5)
		"hit":
			return _thump(0.2, 140.0, 60.0, 0.55, 0.35)
		"hurt":
			return _thump(0.32, 190.0, 70.0, 0.6, 0.5)
		"roll":
			return _noise(0.3, 450.0, 0.25, 0.45)
		"die":
			return _thump(0.7, 120.0, 35.0, 0.6, 0.25)
		"howl":
			return _howl()
		"coin":
			return _thump(0.18, 1500.0, 1900.0, 0.35, 0.0)
	return _noise(0.1, 500.0, 0.2, 0.3)


## Wolfsheulen: Ton steigt, hält mit leichtem Zittern und fällt ab
static func _howl() -> AudioStreamWAV:
	var count := int(1.9 * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		var pitch := 260.0 + 230.0 * smoothstep(0.0, 0.25, t) - 150.0 * smoothstep(0.65, 1.0, t) + 7.0 * sin(t * 62.0)
		phase += TAU * pitch / RATE
		var envelope := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.7, 1.0, t))
		var sample := (sin(phase) + 0.35 * sin(phase * 2.0) + 0.16 * sin(phase * 3.0)) * envelope * 0.4
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	return _wav(data)


## Rauschen mit Hüllkurve und einfachem Tiefpass (Zischen)
static func _noise(seconds: float, cutoff_hz: float, peak_at: float, volume: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var data := PackedByteArray()
	data.resize(count * 2)
	var low := 0.0
	var alpha := clampf(cutoff_hz / (cutoff_hz + RATE * 0.16), 0.02, 1.0)
	for i in count:
		var t := float(i) / count
		var envelope := (t / peak_at) if t < peak_at else (1.0 - t) / (1.0 - peak_at)
		low += alpha * (rng.randf_range(-1.0, 1.0) - low)
		data.encode_s16(i * 2, int(clampf(low * envelope * volume * 2.2, -1.0, 1.0) * 32000.0))
	return _wav(data)


## Dumpfer Schlag: fallende Frequenz plus etwas Rauschen
static func _thump(seconds: float, from_hz: float, to_hz: float, volume: float, noise: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		var envelope := pow(1.0 - t, 2.2)
		var sample := (sin(phase) + rng.randf_range(-1.0, 1.0) * noise) * envelope * volume
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	return _wav(data)


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream


## Echte Aufnahmen (Kenney, CC0), wo vorhanden; sonst der berechnete Platzhalter.
const FILES := {
	"hit": "impactPunch_medium",
	"hurt": "impactPunch_heavy",
	"die": "impactSoft_heavy",
	"step": "footstep_grass",
}
const SOUND_DIR := "res://assets/audio/kenney_impact/%s_%03d.ogg"


static func variants(kind: String) -> Array:
	var found: Array = []
	if FILES.has(kind):
		for i in 5:
			var path: String = SOUND_DIR % [FILES[kind], i]
			if ResourceLoader.exists(path):
				found.append(load(path))
	if found.is_empty() and kind != "step":
		found.append(make(kind))
	return found
