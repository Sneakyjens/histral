extends Node2D
## Einstiegspunkt des Spiels. Später lädt diese Szene das Tal.


func _ready() -> void:
	print("The Valley That Remembers: started")
	AI.warm_up_all()
