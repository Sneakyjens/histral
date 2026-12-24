class_name TtsRequest
extends RefCounted
## Ein Satz, der gesprochen werden soll.

var text := ""
var voice := "default"  # logische Stimme aus dem NPC-Profil, kein Anbieter-Name
var on_piece := Callable()  # bekommt Tonstücke (WAV, Stille schon gekürzt), sobald es sie gibt; das Ergebnis kommt trotzdem ganz
