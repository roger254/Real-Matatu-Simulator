extends CenterContainer
## Asks for the testers' code. The code itself is written nowhere: only LOCK, what mix() makes of it, is kept.
## To change it, print mix("the new digits") on your own computer and put the result here. Keep the digits out of the repository.

signal opened

const SALT := "stage-17B-kasarani"
const ROUNDS := 5000
const LONG := 4

static var lock := "2903a8f669916db0032ed598ec7b7ef062b6d3209b0f998c8d338f4c1596a719"     # tests put their own here

var typed := ""
var _dots: Label
var _note: Label


static func mix(digits: String) -> String:
	var h := (SALT + digits).sha256_buffer()
	for i in ROUNDS:
		var c := HashingContext.new()
		c.start(HashingContext.HASH_SHA256)
		c.update(h)
		c.update(SALT.to_utf8_buffer())
		h = c.finish()
	return h.hex_encode()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.page(24.0))
	add_child(pc)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 420.0
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	CareerUi.text(v, "Tester menu", 34, Color.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots = CareerUi.text(v, "", 52, CareerUi.YELLOW)
	_note = CareerUi.text(v, "", 21, CareerUi.SOFT)
	for l: Label in [_dots, _note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys := GridContainer.new()
	keys.columns = 3
	keys.add_theme_constant_override("h_separation", 10)
	keys.add_theme_constant_override("v_separation", 10)
	v.add_child(keys)
	for k: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Close", "0", "Undo"]:
		var b := CareerUi.button(keys, k, press.bind(k), false, 34 if k.is_valid_int() else 24)
		b.name = "Key" + k
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(120, 76)
	visible = false


func ask() -> void:
	typed = ""
	_note.text = "Type the testers' code"
	_note.add_theme_color_override("font_color", CareerUi.SOFT)
	_draw_dots()
	visible = true


func press(key: String) -> void:
	match key:
		"Close":
			visible = false
			return
		"Undo": typed = typed.left(-1)
		_:
			if typed.length() < LONG:
				typed += key
	_draw_dots()
	if typed.length() < LONG:
		return
	if mix(typed) == lock:
		visible = false
		opened.emit()
	else:
		ask()
		_note.text = "That is not the code. Try again."
		_note.add_theme_color_override("font_color", CareerUi.BAD)


func _draw_dots() -> void:
	_dots.text = " ".join(range(LONG).map(func(i: int) -> String: return "\u2022" if i < typed.length() else "_"))


## The keys of a computer work too.
func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.is_pressed() or e.is_echo():
		return
	var k: String = OS.get_keycode_string((e as InputEventKey).keycode).trim_prefix("Kp ")
	if k == "Backspace":
		k = "Undo"
	if k == "Undo" or k.length() == 1 and k.is_valid_int():
		get_viewport().set_input_as_handled()
		press(k)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.8))
