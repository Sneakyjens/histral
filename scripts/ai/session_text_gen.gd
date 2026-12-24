extends TextGen
## Reicht die Zuständigkeit auch durch Handelsdeutung und Gerüchteprüfung durch.
var player: String
var current: Callable
var background: bool
var busy := false

func _init(who: String, valid: Callable, low := false) -> void:
	player = who
	current = valid
	background = low

func generate(request: TextGenRequest) -> TextGenResult:
	request.player = player
	request.current = current
	request.background = background
	if current.is_valid() and current.call():
		var result := await AI.text.generate(request)
		busy = result.error == TextGenResult.ErrorKind.BUSY
		if current.is_valid() and current.call():
			return result
	return TextGenResult.failure(TextGenResult.ErrorKind.STALE, "stale")
