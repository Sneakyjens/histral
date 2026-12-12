extends Node
## Autoload "Look": gibt jedem obersten Control (ohne Control-Elternteil) das gemeinsame UI-Theme.
## Das Theme am Root-Fenster allein erreichte die Controls nicht, deshalb dieser Weg.


func _ready() -> void:
	get_tree().root.theme = UiTheme.shared()
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var control := node as Control
	if control != null and control.theme == null and not (node.get_parent() is Control):
		control.theme = UiTheme.shared()
