class_name UiTheme
extends RefCounted
## Gemeinsamer Look der Oberfläche, abgeleitet von den gemalten Ladenschildern (docs/ui-review.md).
## Eine glatte Fläche in Tannengrün, Kreide als Schrift, Sonnengelb nur für Auswahl und Hauptknopf.
## Farben und Schriftgrößen stehen nur hier, tests/ui_line_test.gd achtet darauf.

const BOARD := Color("14272a")
const RAIL := Color("0f1f22")
const RAISED := Color("1f383a")
const LINE := Color("33514f")
const CHALK := Color("f4f1e6")
const DIM := Color("a9bdb5")
const SUN := Color("f2b63f")
const ON_SUN := Color("1b1608")
const RED := Color("c9473d")
const RED_SOFT := Color("ff9a8c")  # Rot als Schrift auf Tannengrün
const CLEAR := Color("14272a00")

const SMALL := 15
const BODY := 18
const LARGE := 22
const HEAD := 28
const TITLE := 44
const LOGO := 96

const FONT_VOICE := "res://assets/fonts/Sansita-Regular.ttf"
const FONT_HEAD := "res://assets/fonts/Sansita-Bold.ttf"
const FONT_UI := "res://assets/fonts/Cabin.ttf"
const RADIUS := 6

static var _shared: Theme
static var _strong: FontVariation


## Ein Theme für alle (Controls ohne eigenes Theme erben es über Look)
static func shared() -> Theme:
	if _shared == null:
		_shared = build()
	return _shared


static func ui_font() -> Font:
	return load(FONT_UI)


## Cabin eine Stufe kräftiger, für Tasten, Knöpfe und Namen
static func strong_font() -> Font:
	if _strong == null:
		_strong = FontVariation.new()
		_strong.base_font = load(FONT_UI)
		_strong.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	return _strong


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = ui_font()
	theme.default_font_size = BODY
	theme.set_color("font_color", "Label", CHALK)
	_variation(theme, "VoiceLabel", "Label", load(FONT_VOICE), LARGE)
	_variation(theme, "HeadLabel", "Label", load(FONT_HEAD), HEAD)
	_variation(theme, "TitleLabel", "Label", load(FONT_HEAD), TITLE)
	_variation(theme, "StrongLabel", "Label", strong_font(), BODY)
	_buttons(theme)
	_fields(theme)
	theme.set_stylebox("panel", "PanelContainer", board())
	theme.set_stylebox("panel", "Panel", board())
	return theme


static func _variation(theme: Theme, name_: String, base: String, font: Font, size: int) -> void:
	theme.add_type(name_)
	theme.set_type_variation(name_, base)
	theme.set_font("font", name_, font)
	theme.set_font_size("font_size", name_, size)


static func _buttons(theme: Theme) -> void:
	for type in ["Button", "OptionButton"]:
		theme.set_font("font", type, strong_font())
		_states(theme, type, box(RAISED), box(LINE), box(LINE), box(RAIL))
		_inks(theme, type, CHALK, CHALK, DIM)
	# Hauptknopf: höchstens einer je Bereich
	_variation(theme, "PrimaryButton", "Button", strong_font(), BODY)
	_states(theme, "PrimaryButton", box(SUN), box(SUN.lightened(0.2)), box(SUN.darkened(0.1)), box(RAISED))
	_inks(theme, "PrimaryButton", ON_SUN, ON_SUN, DIM)
	# Zeile in einer Liste: erst die Auswahl hat eine Fläche
	_variation(theme, "RowButton", "Button", ui_font(), BODY)
	_states(theme, "RowButton", box(CLEAR), box(Color(RAISED, 0.6)), box(RAISED), box(CLEAR))
	_inks(theme, "RowButton", CHALK, CHALK, DIM)
	# Menüpunkt: Schrift der Schilder, Auswahl mit gelbem Strich
	_variation(theme, "MenuItem", "Button", load(FONT_VOICE), HEAD)
	_states(theme, "MenuItem", _marked(false), _marked(true), _marked(true), _marked(false))
	theme.set_stylebox("focus", "MenuItem", _marked(true))
	_inks(theme, "MenuItem", CHALK, SUN, DIM)


static func _states(theme: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, hover)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	var focus := box(CLEAR)
	focus.draw_center = false
	focus.border_color = SUN
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", type, focus)


static func _inks(theme: Theme, type: String, normal: Color, active: Color, disabled: Color) -> void:
	theme.set_color("font_color", type, normal)
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		theme.set_color("font_%s_color" % state, type, active)
	theme.set_color("font_disabled_color", type, disabled)


static func _fields(theme: Theme) -> void:
	theme.set_stylebox("normal", "LineEdit", box(RAISED))
	theme.set_stylebox("read_only", "LineEdit", box(RAIL))
	var focus := box(CLEAR)
	focus.draw_center = false
	focus.border_width_bottom = 2
	focus.border_color = SUN
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", CHALK)
	theme.set_color("caret_color", "LineEdit", SUN)
	theme.set_color("font_placeholder_color", "LineEdit", DIM)
	theme.set_color("selection_color", "LineEdit", LINE)
	theme.set_stylebox("slider", "HSlider", _rail_box(LINE))
	theme.set_stylebox("grabber_area", "HSlider", _rail_box(DIM))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _rail_box(SUN))
	theme.set_icon("grabber", "HSlider", _dot(CHALK))
	theme.set_icon("grabber_disabled", "HSlider", _dot(DIM))
	theme.set_icon("grabber_highlight", "HSlider", _dot(SUN))
	theme.set_icon("checked", "CheckBox", _tick(true))
	theme.set_icon("unchecked", "CheckBox", _tick(false))
	theme.set_color("font_color", "CheckBox", CHALK)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "PopupMenu", box(RAISED))
	theme.set_stylebox("hover", "PopupMenu", box(LINE))
	theme.set_color("font_color", "PopupMenu", CHALK)
	theme.set_color("font_hover_color", "PopupMenu", CHALK)
	for bar in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar, _rail_box(RAIL))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, bar, _rail_box(LINE if state == "grabber" else DIM))
	theme.set_stylebox("background", "ProgressBar", bar_box(Color(RAIL, 0.85)))
	theme.set_stylebox("fill", "ProgressBar", bar_box(SUN))


## Glatte Fläche mit Innenabstand, ohne Rahmen
static func box(fill: Color, across := 16, down := 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(RADIUS)
	style.content_margin_left = across
	style.content_margin_right = across
	style.content_margin_top = down
	style.content_margin_bottom = down
	return style


static func board() -> StyleBoxFlat:
	return box(BOARD, 28, 24)


static func bar_box(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(4)
	return style


static func health_bar(width: float, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", bar_box(RED))
	return bar


static func label(line: String, kind := "", color := CHALK, size := 0) -> Label:
	var made := Label.new()
	made.text = line
	style(made, kind, color, size)
	return made


static func style(made: Label, kind := "", color := CHALK, size := 0) -> void:
	made.theme_type_variation = kind
	made.add_theme_color_override("font_color", color)
	if size > 0:
		made.add_theme_font_size_override("font_size", size)


## Fließtext, der in der Breite seines Platzes umbricht
static func wrapped(made: Label) -> Label:
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## Schrift vor der Spielwelt: gleicher Look für alle Schilder über Köpfen und Dingen
static func world_label(made: Label3D, size: int, pixel := 0.0046) -> void:
	made.font = load(FONT_VOICE)
	made.font_size = size
	made.pixel_size = pixel
	made.outline_size = 10
	made.modulate = CHALK
	made.outline_modulate = BOARD
	made.billboard = BaseMaterial3D.BILLBOARD_ENABLED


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


static func _marked(on: bool) -> StyleBoxFlat:
	var style := box(CLEAR, 20, 5)
	style.set_corner_radius_all(0)
	style.draw_center = false
	style.border_color = SUN
	style.border_width_left = 4 if on else 0
	return style


static func _rail_box(color: Color) -> StyleBoxFlat:
	var style := bar_box(color)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(3)
	return style


static func _dot(color: Color) -> ImageTexture:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	for y in 18:
		for x in 18:
			var edge := Vector2(x - 8.5, y - 8.5).length()
			image.set_pixel(x, y, Color(color, clampf(8.5 - edge, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _tick(on: bool) -> ImageTexture:
	var image := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	image.fill(SUN if on else LINE)
	if on:
		for i in 13:
			var at := Vector2i(5 + i, 11 + i if i < 5 else 19 - i)
			image.fill_rect(Rect2i(at, Vector2i(2, 3)), ON_SUN)
	return ImageTexture.create_from_image(image)
