class_name UiTheme
extends RefCounted
## Gemeinsamer Look der Oberfläche (Art-Bible): warmes Tintenschwarz, Bronze statt Gold, Papier-Cremeweiß.
## Rahmen mit abgeschrägten Ecken und doppelter Linie werden als 9-Patch-Bild einmal gezeichnet.
## Schriften: Alegreya (Stimme/Überschriften) und Alegreya Sans (Beschriftungen), beide OFL.

const INK := Color(0.105, 0.09, 0.075)
const INK_SOFT := Color(0.16, 0.135, 0.11)
const PAPER := Color(0.91, 0.86, 0.74)
const PAPER_DIM := Color(0.66, 0.61, 0.5)
const BRONZE := Color(0.55, 0.43, 0.24)
const AMBER := Color(0.86, 0.66, 0.3)  # sparsam: nur Name, Auswahl, Wichtiges
const DANGER := Color(0.78, 0.31, 0.25)

const FONT_VOICE := "res://assets/fonts/Alegreya.ttf"
const FONT_VOICE_ITALIC := "res://assets/fonts/Alegreya-Italic.ttf"
const FONT_UI := "res://assets/fonts/AlegreyaSans-Regular.ttf"
const FONT_UI_MEDIUM := "res://assets/fonts/AlegreyaSans-Medium.ttf"

static var _cache := {}


static var _shared: Theme


## Ein Theme für alle (Controls ohne eigenes Theme erben es über Look)
static func shared() -> Theme:
	if _shared == null:
		_shared = build()
	return _shared


static func build() -> Theme:
	var theme := Theme.new()
	var ui := _font(FONT_UI)
	var medium := _font(FONT_UI_MEDIUM)
	var voice := _font(FONT_VOICE)
	if ui != null:
		theme.default_font = ui
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.55))
	theme.set_constant("outline_size", "Label", 2)
	# Stimme: Dialog, Chronik, Überschriften
	theme.add_type("VoiceLabel")
	theme.set_type_variation("VoiceLabel", "Label")
	if voice != null:
		theme.set_font("font", "VoiceLabel", voice)
	theme.set_font_size("font_size", "VoiceLabel", 22)
	theme.add_type("TitleLabel")
	theme.set_type_variation("TitleLabel", "Label")
	if voice != null:
		theme.set_font("font", "TitleLabel", voice)
	theme.set_font_size("font_size", "TitleLabel", 54)
	theme.set_color("font_color", "TitleLabel", PAPER)
	theme.set_constant("outline_size", "TitleLabel", 6)
	theme.set_color("font_outline_color", "TitleLabel", Color(0, 0, 0, 0.7))
	# Knöpfe
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "Button", button_box(state))
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", AMBER)
	theme.set_color("font_pressed_color", "Button", AMBER)
	theme.set_color("font_disabled_color", "Button", PAPER_DIM)
	if medium != null:
		theme.set_font("font", "Button", medium)
	# Menüpunkt: nur Schrift, Auswahl durch Farbe (Marker zeichnet das Menü selbst)
	theme.add_type("MenuItem")
	theme.set_type_variation("MenuItem", "Button")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "MenuItem", StyleBoxEmpty.new())
	theme.set_font_size("font_size", "MenuItem", 26)
	if voice != null:
		theme.set_font("font", "MenuItem", voice)
	theme.set_color("font_color", "MenuItem", PAPER)
	theme.set_color("font_hover_color", "MenuItem", AMBER)
	theme.set_color("font_focus_color", "MenuItem", AMBER)
	theme.set_color("font_pressed_color", "MenuItem", AMBER)
	theme.set_color("font_disabled_color", "MenuItem", PAPER_DIM)
	theme.set_constant("h_separation", "MenuItem", 0)
	# Felder
	theme.set_stylebox("normal", "LineEdit", field_box(false))
	theme.set_stylebox("focus", "LineEdit", field_box(true))
	theme.set_stylebox("read_only", "LineEdit", field_box(false))
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("caret_color", "LineEdit", AMBER)
	theme.set_color("font_placeholder_color", "LineEdit", PAPER_DIM)
	theme.set_color("selection_color", "LineEdit", Color(BRONZE, 0.5))
	# Panels
	theme.set_stylebox("panel", "PanelContainer", frame())
	theme.set_stylebox("panel", "Panel", frame())
	# Regler: dünne Schiene, Bronze-Füllung, runder Griff
	theme.set_stylebox("slider", "HSlider", _line_box(Color(0.3, 0.26, 0.2), 4))
	theme.set_stylebox("grabber_area", "HSlider", _line_box(BRONZE, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _line_box(AMBER, 4))
	var knob := _knob(false)
	var knob_hot := _knob(true)
	theme.set_icon("grabber", "HSlider", knob)
	theme.set_icon("grabber_highlight", "HSlider", knob_hot)
	theme.set_icon("grabber_disabled", "HSlider", knob)
	# Auswahlfeld (Mikrofon) wie Knopf
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "OptionButton", button_box(state))
	theme.set_color("font_color", "OptionButton", PAPER)
	theme.set_color("font_hover_color", "OptionButton", AMBER)
	var popup := frame(INK, 0.97)
	theme.set_stylebox("panel", "PopupMenu", popup)
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_hover_color", "PopupMenu", AMBER)
	theme.set_stylebox("hover", "PopupMenu", StyleBoxEmpty.new())
	return theme


## Weicher Verlauf für Text direkt vor der Spielwelt.
static func wash(from: Color, to: Color, vertical := false) -> TextureRect:
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([from, to])
	ramp.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	ramp.width = 4 if vertical else 256
	ramp.height = 256 if vertical else 4
	var sheet := TextureRect.new()
	sheet.texture = ramp
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sheet


static func _font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Font


## Rahmen mit abgeschrägten Ecken und doppelter Linie (9-Patch). cut = Größe der Abschrägung in Pixeln.
static func frame(fill := INK, alpha := 0.92, cut := 7, line := BRONZE) -> StyleBoxTexture:
	var key := "frame_%s_%s_%d_%s" % [fill.to_html(), alpha, cut, line.to_html()]
	if _cache.has(key):
		return (_cache[key] as StyleBoxTexture).duplicate()
	var size := 48
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var dx := mini(x, size - 1 - x)
			var dy := mini(y, size - 1 - y)
			if dx + dy < cut:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var color := fill
			var noise := (float((x * 73856093) ^ (y * 19349663)) / 4294967296.0)
			noise = fposmod(noise * 97.0, 1.0)
			color = color.lightened(noise * 0.05)
			color.a = alpha
			var on_outer := dx == 0 or dy == 0 or dx + dy == cut
			var on_inner := (dx == 4 and dy >= 4 and dx + dy >= cut + 4) or (dy == 4 and dx >= 4 and dx + dy >= cut + 4) or (dx + dy == cut + 4 and dx >= 4 and dy >= 4)
			if on_outer:
				color = line.darkened(0.35)
				color.a = 1.0
			elif on_inner:
				color = line
				color.a = 0.75
			image.set_pixel(x, y, color)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 16)
		box.set_content_margin(side, 16)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_cache[key] = box
	return box.duplicate()


static func plate() -> StyleBoxTexture:
	var box := frame(INK_SOFT, 0.96, 5)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, 20)
	box.set_content_margin(SIDE_TOP, 8)
	box.set_content_margin(SIDE_BOTTOM, 8)
	return box


static func button_box(state: String) -> StyleBox:
	match state:
		"hover":
			var box := frame(Color(0.2, 0.165, 0.12), 0.95, 5, AMBER)
			_tight(box)
			return box
		"pressed":
			var box := frame(Color(0.08, 0.07, 0.06), 0.98, 5, AMBER)
			_tight(box)
			return box
		"focus":
			var box := frame(INK_SOFT, 0.9, 5, AMBER)
			_tight(box)
			return box
		"disabled":
			var box := frame(Color(0.12, 0.11, 0.1), 0.8, 5, Color(0.3, 0.27, 0.22))
			_tight(box)
			return box
	var box := frame(INK_SOFT, 0.92, 5)
	_tight(box)
	return box


static func field_box(focused: bool) -> StyleBox:
	var box := frame(Color(0.07, 0.06, 0.05), 0.95, 4, AMBER if focused else BRONZE.darkened(0.2))
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, 14)
	box.set_content_margin(SIDE_TOP, 6)
	box.set_content_margin(SIDE_BOTTOM, 6)
	return box


static func _tight(box: StyleBoxTexture) -> void:
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, 18)
	box.set_content_margin(SIDE_TOP, 7)
	box.set_content_margin(SIDE_BOTTOM, 7)


static func _line_box(color: Color, height: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(1)
	box.content_margin_top = height / 2.0
	box.content_margin_bottom = height / 2.0
	return box


static func _knob(hot: bool) -> ImageTexture:
	var size := 18
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var centre := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - centre, y - centre).length()
			if d <= 8.0:
				var color := AMBER if hot else PAPER_DIM
				if d > 6.2:
					color = BRONZE.darkened(0.4)
				image.set_pixel(x, y, color)
			else:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(image)
