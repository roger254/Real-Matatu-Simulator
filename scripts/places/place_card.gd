class_name PlaceCard
extends PanelContainer
## A small question above the steering arrows, with up to two buttons. Read in _input like the driving buttons,
## so it works while a thumb holds a pedal.

const WIDE := 312.0
const USUAL := -194.0         # its lower edge, above the steering arrows
const LOWEST := -138.0        # beside them there is room down to the speed

var _words: Label
var _buttons: Array[Button] = []
var _act := Callable()
var clear := Callable()       # moves it past driving buttons that the player put here
var above: Control            # the question about the other road; in large letters both are tall
var _above_y := 0.0


func _init() -> void:
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 24.0
	offset_right = 24.0 + WIDE
	offset_top = USUAL
	offset_bottom = USUAL
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group("cards")
	var st := CareerUi.box(Color(Hud.INK, 0.86), 8)
	st.set_content_margin_all(12)
	add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_words = CareerUi.text(v, "", 20, Color.WHITE, true)
	_words.custom_minimum_size.x = WIDE - 24.0      # so it knows its height before it is first drawn
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for i in 2:
		var b := CareerUi.button(row, "", func() -> void: pass, i == 0, 20)
		b.custom_minimum_size.y = 52.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_buttons.append(b)


func aside(on: bool) -> void:
	offset_left = 340.0 if on else 24.0
	if visible and clear.is_valid():
		offset_left = clear.call(offset_left, get_rect())
	offset_right = offset_left + WIDE
	_stay_below(on)


## Goes down as far as it must to stay off the plate above, which gives way for the rest.
func _stay_below(on: bool) -> void:
	if above == null:
		return
	if _above_y == 0.0:
		_above_y = above.position.y
	var over := 0.0
	if on and visible and above.visible:
		over = maxf(0.0, _above_y + above.size.y + 6.0 - (get_parent_area_size().y + USUAL - size.y))
	offset_bottom = minf(USUAL + over, LOWEST)
	offset_top = offset_bottom
	above.position.y = _above_y - maxf(0.0, over - (LOWEST - USUAL))


func ask(q: Dictionary) -> void:
	visible = not q.is_empty()
	if not visible:
		return
	_act = q.act
	_words.text = q.text
	_buttons[0].get_parent().visible = not q.buttons.is_empty()
	for i in _buttons.size():
		_buttons[i].visible = i < q.buttons.size()
		if _buttons[i].visible:
			_buttons[i].text = q.buttons[i]


func press(i: int) -> void:
	if visible and _act.is_valid():
		visible = false
		_act.call(i)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and is_visible_in_tree():
		for i in _buttons.size():
			if _buttons[i].visible and _buttons[i].get_global_rect().grow(6.0).has_point(e.position):
				press(i)
				return
