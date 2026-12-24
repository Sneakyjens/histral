class_name TextGenRequest
extends RefCounted
## Eine Anfrage ans Sprachmodell. Enthält keine Modellnamen – welches Modell
## antwortet, entscheidet die Config über die "role".

var player := ""
var current: Callable
var background := true
var role := "main_npc"
var system_prompt := ""
var messages: Array = []  # [{"role": "user", "content": "..."}]
var schema: Dictionary = {}  # JSON-Schema, nach dem die Antwort aufgebaut sein muss
var max_tokens := 200
var seed_value := -1  # -1 = Zufall
