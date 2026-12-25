class_name Board
## The look of every menu, box and button: the route boards in a matatu's windscreen.
## White plates with a red number, dark panels, and the yellow stripe that runs round every matatu.
## Everything that is drawn on the screen takes its colours, letters, boxes and signs from here.

const INK := Color("14171c")
const YELLOW := Color("ffc414")
const RED := Color("d0201c")
const PLATE := Color("f7f6f1")
const STEEL := Color("2c323c")      # buttons and cards on a dark panel
const CARD := Color("20252d")
const SOFT := Color("c9cdd4")
const DIM := Color("8f959f")
const FADED := Color("565b64")      # quiet words on a plate
const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const BODY := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const ICONS := "res://assets/ui/icons/"
const LARGE := 25                   # words of this size and up are headings, in the narrow letters of the boards
const WIDER := 1.16                 # those letters are narrow, so they are set this much taller

## The numbers matatus really carry on these roads. Roads without one show a small road instead.
const NUMBERS := {"kasarani": "17B", "rongai": "125", "limuru": "114"}

static var tap := Callable()        # plays the click of a button
static var _signs := {}


## Before anything is drawn: the letters of the game, and the parts no script dresses by hand.
static func begin() -> void:
	var old := ThemeDB.fallback_font
	if old == BODY:
		return
	var more: Array[Font] = [old, load("res://assets/fonts/signs.ttf")]
	for f: Font in [BODY, HEAD]:
		f.fallbacks = more
	ThemeDB.fallback_font = BODY
	var t := ThemeDB.get_default_theme()      # a CanvasLayer cuts its boxes off from the theme of the window
	t.default_font = BODY
	t.set_stylebox("panel", "PanelContainer", box(INK, 8))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		var track := box(Color(1, 1, 1, 0.08), 3)
		track.set_content_margin_all(3)
		t.set_stylebox("scroll", bar, track)
		for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(state, bar, box(Color(1, 1, 1, 0.35 if state == "grabber" else 0.6), 3))
	for state: String in ["normal", "focus"]:
		var line := box(Color("0d0f13"), 6)
		line.set_border_width_all(2)
		line.border_color = YELLOW if state == "focus" else Color(1, 1, 1, 0.3)
		line.set_content_margin_all(10)
		t.set_stylebox(state, "LineEdit", line)


# ---- Boxes

static func box(col: Color, radius := 8, margin := -1.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(radius)
	if margin >= 0.0:
		b.set_content_margin_all(margin)
	return b


## A white board with a thin dark line round it.
static func plate(margin := 16.0, radius := 6) -> StyleBoxFlat:
	var b := box(PLATE, radius, margin)
	b.set_border_width_all(2)
	b.border_color = INK
	b.shadow_color = Color(0, 0, 0, 0.35)
	b.shadow_size = 3
	b.shadow_offset = Vector2(0, 4)
	return b


## A dark page with the yellow stripe along its top.
static func page(margin := 22.0) -> StyleBoxFlat:
	var b := box(Color(INK, 0.97), 8, margin)
	b.border_width_top = 8
	b.border_color = YELLOW
	return b


## A button with an edge below it, which goes flat when it is pressed.
static func key(col: Color, state := "normal", lip := 4) -> StyleBoxFlat:
	var b := box(col, 8)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	match state:
		"hover": b.bg_color = col.lightened(0.06)
		"pressed":
			b.bg_color = col.darkened(0.14)
			b.content_margin_top = 4 + lip
		"disabled":
			b.bg_color = Color("23272e")          # readable on the dark pages and on the white boards
			return b
	if state != "pressed":
		b.border_width_bottom = lip
		b.border_color = col.darkened(0.34)
	return b


static func dress(b: Button, main: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, key(YELLOW if main else STEEL, state, 5 if main else 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, INK if main else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("a9afb9"))
	if main:
		b.add_theme_font_override("font", HEAD)


## A press is felt: the button gives a little, and clicks.
static func springy(b: BaseButton) -> void:
	b.button_down.connect(func() -> void:
		if tap.is_valid():
			tap.call()
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.965, 0.965), 0.05))
	b.button_up.connect(func() -> void:
		if b.is_inside_tree():
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.09))


static func bar(value := 0.0, height := 9.0, on_plate := false) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.max_value = 1.0
	b.step = 0.001
	b.value = value
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("fill", box(RED if on_plate else YELLOW, int(height * 0.5)))
	b.add_theme_stylebox_override("background", box(Color(INK, 0.16) if on_plate else Color(1, 1, 1, 0.18), int(height * 0.5)))
	return b


# ---- Words and signs

static func head(l: Label, size: int) -> void:
	l.add_theme_font_override("font", HEAD)
	l.add_theme_font_size_override("font_size", size)


static func words(parent: Node, text: String, size: int, col: Color, heading := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if heading:
		head(l, size)
	parent.add_child(l)
	return l


## Makes the letters of one line smaller until it fits its place. Swahili is often longer than English.
static func fit(l: Label, smallest := 24) -> void:
	await l.get_tree().process_frame
	if not is_instance_valid(l) or l.size.x <= 0.0:
		return
	var font := l.get_theme_font("font")
	var size := l.get_theme_font_size("font_size")
	while size > smallest and font.get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > l.size.x:
		size -= 1
	l.add_theme_font_size_override("font_size", size)


static func sign_of(id: String) -> Texture2D:
	if not _signs.has(id):
		_signs[id] = load(ICONS + id + ".svg")
	return _signs[id]


static func icon(parent: Node, id: String, size: float, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = sign_of(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(t)
	return t


## A sign in front of the words of a button.
static func with_icon(b: Button, id: String, size: int, col: Color) -> void:
	b.icon = sign_of(id)
	b.add_theme_constant_override("icon_max_width", size)
	b.add_theme_constant_override("h_separation", 12)
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(state, col)
	b.add_theme_color_override("icon_disabled_color", DIM)


## The red number on a route board.
class Number extends PanelContainer:
	var _l: Label
	var _road: TextureRect

	func _init(high := 60.0) -> void:
		custom_minimum_size = Vector2(high * 1.12, high)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := Board.box(Board.RED, 4)
		st.content_margin_left = high * 0.1
		st.content_margin_right = high * 0.1
		add_theme_stylebox_override("panel", st)
		_l = Board.words(self, "", int(high * 0.76), Color.WHITE, true)
		_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_l.set_meta("text_size", 99)      # larger text leaves the number alone
		_road = Board.icon(self, "road", high * 0.6)
		_road.visible = false

	func show_road(id: String) -> void:
		show_text(Board.NUMBERS.get(id, ""))

	func show_text(t: String) -> void:
		if _l.text != t or t == "":
			_l.text = t
			_l.visible = t != ""
			_road.visible = t == ""


## Room for the camera notch and round corners: left and right, in the units of the screen's layout.
static func notch(c: Control) -> Vector2:
	if not OS.has_feature("mobile") or not c.is_inside_tree():
		return Vector2.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or safe.size.x <= 0.0:
		return Vector2.ZERO
	var k := c.get_viewport_rect().size.x / win.x
	return Vector2(maxf(0.0, safe.position.x) * k, maxf(0.0, win.x - safe.end.x) * k)
