class_name LayoutEditor
extends Control
## Drag the buttons of the drive to where the thumbs are, and make them bigger or smaller.

signal closed

const FREE := "Tap a button to pick it, drag it to move it."
# What else is on the screen during a drive, so nobody covers it unknowingly: [name, corner, place, size]
const OTHERS := [
	["Money and seats", Vector2(0, 0), Vector2(24, 20), Vector2(292, 190)],
	["Next stop", Vector2(0.5, 0), Vector2(-240, 20), Vector2(480, 112)],
	["Questions", Vector2(0.5, 0), Vector2(-300, 218), Vector2(600, 110)],
	["Speed", Vector2(0.5, 1), Vector2(-100, -112), Vector2(200, 94)],
]

var _hud: Hud
var _board: Control          # the same part of the screen as the buttons have, clear of a camera notch
var _pads := {}
var _others: Array[Rect2] = []
var _names: Array[String] = []
var _picked := ""
var _finger := -1
var _grip := Vector2.ZERO
var _tools: PanelContainer
var _head: Label
var _warn: Label
var _shown: Label
var _size: Array[Button] = []


func setup(hud: Hud) -> void:
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dark := ColorRect.new()
	dark.color = Color("2b3442")
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	_board = Control.new()
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_others)
	_board.resized.connect(_lay_out)
	add_child(_board)
	_tools = PanelContainer.new()
	var st := CareerUi.box(Color(CareerUi.INK, 0.95), 10)
	st.set_content_margin_all(16)
	_tools.add_theme_stylebox_override("panel", st)
	_tools.anchor_left = 0.5
	_tools.anchor_right = 0.5
	_tools.anchor_top = 0.5
	_tools.anchor_bottom = 0.5
	_tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tools.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_tools)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 480.0
	v.add_theme_constant_override("separation", 8)
	_tools.add_child(v)
	_head = CareerUi.text(v, FREE, 23, Color.WHITE, true)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn = CareerUi.text(v, "", 20, CareerUi.BAD, true)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _line(v)
	for by: float in [-0.1, 0.1]:
		_size.append(_wide(CareerUi.button(row, "Smaller" if by < 0.0 else "Bigger", resize.bind(by))))
	row = _line(v)
	_wide(CareerUi.button(row, "Fainter", fade.bind(-0.1)))
	_shown = CareerUi.text(row, "", 23, CareerUi.YELLOW)
	_shown.custom_minimum_size.x = 80.0
	_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wide(CareerUi.button(row, "Clearer", fade.bind(0.1)))
	row = _line(v)
	_wide(CareerUi.button(row, "Swap sides", swap))
	_wide(CareerUi.button(row, "Reset all", reset))
	CareerUi.button(v, "Done", close, true, 26)
	# On top of the tools, so a button that ends up there can be fetched back.
	var over := Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_rings.bind(over))
	_board.set_meta("over", over)
	for id: String in Controls.PADS:
		var p := Hud.Pad.new()
		p.kind = id
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.add_child(p)
		p.show_behind_parent = true
		_pads[id] = p
	add_child(over)


func _line(v: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	return h


func _wide(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## Wrapped words only know their height after they were laid out once.
func _process(_dt: float) -> void:
	if visible and _tools.size.y > _tools.get_combined_minimum_size().y + 1.0:
		_tools.reset_size()


func open() -> void:
	_picked = ""
	_finger = -1
	visible = true
	for c: Control in [_board, _board.get_meta("over")]:
		c.offset_left = _hud._game.offset_left
		c.offset_right = _hud._game.offset_right
	Help.grow(_tools)
	_lay_out()


func close() -> void:
	visible = false
	Controls.store()
	_hud.arrange()
	closed.emit()


func _usual(id: String) -> Rect2:
	return _hud.usual(id, _board.size)


func rect(id: String) -> Rect2:
	return Controls.rect(id, _usual(id), _board.size)


func _here() -> Array:
	return Controls.PADS.keys().filter(Controls.shows)


## Which buttons are so close that a thumb could press both.
func _touching(area: Vector2) -> Array:
	var out: Array = []
	var ids := _here()
	for i in ids.size():
		for j in i:
			if Controls.too_close(Controls.rect(ids[i], _hud.usual(ids[i], area), area), Controls.rect(ids[j], _hud.usual(ids[j], area), area)):
				out.append([ids[j], ids[i]])
	return out


func crowded() -> bool:
	return not _touching(_hud._game.size).is_empty()


func _lay_out() -> void:
	if not visible:
		return
	_others.clear()
	_names.clear()
	for o: Array in OTHERS:
		_others.append(Rect2(o[1] * _board.size + o[2], o[3]))
		_names.append(o[0])
	_others.append(Rect2(Vector2(_board.size.x - MiniMap.SIZE.x - 24.0, 112.0), MiniMap.SIZE))
	_names.append("Map")
	for id: String in _pads:
		var r := rect(id)
		_pads[id].visible = Controls.shows(id)
		_pads[id].position = r.position
		_pads[id].size = r.size
		_pads[id].modulate.a = Controls.seen(id)
		_pads[id].queue_redraw()
	_shown.text = "%d%%" % roundi(Controls.strength * 100.0)
	for b in _size:
		b.disabled = _picked == ""
	_head.text = FREE if _picked == "" else "%s is picked. Drag it, or change its size." % Controls.PADS[_picked]
	var touching := _touching(_board.size)
	_warn.text = ""
	if not touching.is_empty():
		_warn.text = "%s and %s touch each other. You could press both." % [Controls.PADS[touching[0][0]], Controls.PADS[touching[0][1]]]
	else:
		for id: String in _here():
			for i in _others.size():
				# Only for what the player moved: the usual places were made to fit.
				if Controls.pads.has(id) and _warn.text == "" and _others[i].intersects(rect(id).grow(-8.0)):
					_warn.text = "%s covers \"%s\" while you drive." % [Controls.PADS[id], _names[i]]
	_warn.visible = _warn.text != ""
	_tools.reset_size()
	_board.queue_redraw()
	(_board.get_meta("over") as Control).queue_redraw()


func _draw_others() -> void:
	var font := get_theme_default_font()
	for i in _others.size():
		_board.draw_rect(_others[i], Color(1, 1, 1, 0.07))
		_board.draw_string(font, _others[i].position + Vector2(12, 28), _names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Help.size(18), Color(1, 1, 1, 0.45))


func _draw_rings(over: Control) -> void:
	for pair: Array in _touching(_board.size):
		for id: String in pair:
			var r := rect(id)
			over.draw_arc(r.get_center(), r.size.x * 0.5 + 3.0, 0, TAU, 48, Help.c("ff6a5e"), 5.0, true)
	if _picked != "":
		var r := rect(_picked)
		over.draw_arc(r.get_center(), r.size.x * 0.5 + 9.0, 0, TAU, 48, CareerUi.YELLOW, 4.0, true)
	if Controls.shows("gas"):
		var e := rect("more")
		over.draw_string(get_theme_default_font(), Vector2(e.position.x - 40.0, e.position.y - 12.0), "Extra", HORIZONTAL_ALIGNMENT_CENTER, e.size.x + 80.0, Help.size(17), Color(1, 1, 1, 0.7))


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == _finger:
				_finger = -1
				_lay_out()
			return
		if _finger >= 0 or _on_tools(e.position):
			return
		var at: Vector2 = e.position - _board.global_position
		var near := ""
		for id: String in _here():
			var r := rect(id)
			if at.distance_to(r.get_center()) < r.size.x * 0.5 + 10.0 and (near == "" or at.distance_to(r.get_center()) < at.distance_to(rect(near).get_center())):
				near = id
		_picked = near
		if near != "":
			_finger = e.index
			_grip = at - rect(near).get_center()
		_lay_out()
	elif e is InputEventScreenDrag and e.index == _finger and _picked != "":
		move(_picked, e.position - _board.global_position - _grip)


func _on_tools(p: Vector2) -> bool:
	for b: Button in _tools.find_children("*", "Button", true, false):
		if b.get_global_rect().has_point(p):
			return true
	return false


## Puts the middle of a button at a place, as near as the edges allow.
func move(id: String, to: Vector2) -> void:
	_keep(id, to, Controls.pads[id][2] if Controls.pads.has(id) else 1.0)
	_lay_out()


func resize(by: float) -> void:
	if _picked != "":
		var now: float = Controls.pads[_picked][2] if Controls.pads.has(_picked) else 1.0
		_keep(_picked, rect(_picked).get_center(), clampf(snappedf(now + by, 0.1), Controls.SMALLEST, Controls.LARGEST))
		_lay_out()


## What is remembered is where the button really stands, not where the finger went beyond the edge.
func _keep(id: String, to: Vector2, big: float) -> void:
	if _board.size.x < 1.0 or _board.size.y < 1.0:
		return
	Controls.pads[id] = [to.x / _board.size.x, to.y / _board.size.y, big]
	var stands := rect(id).get_center() / _board.size
	Controls.pads[id] = [stands.x, stands.y, big]


func fade(by: float) -> void:
	Controls.strength = clampf(snappedf(Controls.strength + by, 0.05), Controls.FAINTEST, 1.0)
	_lay_out()


## Steering goes to the other thumb and the pedals to this one. The left arrow stays left of the right one.
func swap() -> void:
	var now := {}
	for id: String in Controls.LOW:
		now[id] = rect(id)
	for id: String in Controls.LOW:
		var from: String = {"left": "right", "right": "left"}.get(id, id)
		var c: Vector2 = now[from].get_center()
		_keep(id, Vector2(_board.size.x - c.x, c.y), Controls.pads[id][2] if Controls.pads.has(id) else 1.0)
	_lay_out()


func reset() -> void:
	Controls.pads = {}
	Controls.strength = 1.0
	_picked = ""
	_lay_out()
