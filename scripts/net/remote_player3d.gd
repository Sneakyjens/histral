class_name RemotePlayer3D
extends Node3D
## Darstellung eines anderen Spielers: Figur und Namensschild, Position wird geglättet.

const SMOOTHING := 12.0

var target_position := Vector3.ZERO
var target_yaw := 0.0
var _figure := Figure3D.new()
var _label := Label3D.new()


func _ready() -> void:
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
	position = target_position


func set_player_name(text: String) -> void:
	_label.text = text


func set_pose(pos: Vector3, yaw: float, moving: bool) -> void:
	target_position = pos
	target_yaw = yaw
	_figure.set_moving(moving)


func _process(delta: float) -> void:
	var weight := minf(1.0, SMOOTHING * delta)
	position = position.lerp(target_position, weight)
	_figure.rotation.y = lerp_angle(_figure.rotation.y, target_yaw, weight)


func figure() -> Figure3D:
	return _figure
