class_name RemotePlayer3D
extends Node3D
## Darstellung eines anderen Spielers: Figur und Namensschild, Position wird geglättet.

const SMOOTHING := 12.0

var target_position := Vector3.ZERO
var target_yaw := 0.0
var moving := false
var _pace := 0.0
var _pose_msec := 0
var _air_until := 0
## Auf dem eigenen Server null: niemand schaut zu, und der Bau hielte ihn rund 40 ms je Spieler an
var _figure: Figure3D = null if Net.dedicated else Figure3D.new()
var _label := Label3D.new()
var _name := ""
var _note := ""


func _ready() -> void:
	position = target_position
	if _figure == null:
		return
	_figure.character = "player"
	_figure.armed = true
	add_child(_figure)
	_label.pixel_size = 0.0045
	_label.font_size = 56
	_label.outline_size = 10
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 2.1
	add_child(_label)


func set_player_name(text: String) -> void:
	_name = text
	_label.text = _name + _note


## Zweite Zeile am Namensschild, zum Beispiel wer am Boden liegt
func set_note(text: String) -> void:
	_note = "" if text.is_empty() else "\n" + text
	_label.text = _name + _note


func _exit_tree() -> void:
	if _figure == null:
		_label.free()  # hängt dann nirgends


func set_pose(pos: Vector3, yaw: float, walks: bool) -> void:
	# Den Sprung an der Höhe erkennen. Hänge ändern sie langsamer, ein weiter Satz ist ein Ortswechsel.
	var now := Time.get_ticks_msec()
	var climb := (pos.y - target_position.y) * 1000.0 / maxf(now - _pose_msec, 66.0)
	if pos.distance_to(target_position) < 2.0:
		if climb > 3.5:
			_air_until = now + 450
		elif climb < -3.5:
			_air_until = now + 120
	_pose_msec = now
	target_position = pos
	target_yaw = yaw
	moving = walks
	if _figure != null:
		_figure.set_moving(walks)


func _process(delta: float) -> void:
	if _figure == null:
		position = target_position
		return
	_figure.set_airborne(Time.get_ticks_msec() < _air_until)
	var weight := minf(1.0, SMOOTHING * delta)
	var before := position
	position = position.lerp(target_position, weight)
	var pace := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.001)
	_pace = lerpf(_pace, minf(pace, 6.5), 1.0 - exp(-10.0 * delta))
	_figure.set_ground_speed(_pace)
	_figure.rotation.y = lerp_angle(_figure.rotation.y, target_yaw, weight)


## Null auf dem eigenen Server
func figure() -> Figure3D:
	return _figure
