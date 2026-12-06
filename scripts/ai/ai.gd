extends Node
## Autoload "AI": hält den aktuell eingesteckten Sprachmodell-Adapter.
## Schritt 3 wählt den Adapter per config/ai.cfg; bis dahin immer der Mock.

var text: TextGen


func _ready() -> void:
	text = MockTextGen.new()
	add_child(text)
