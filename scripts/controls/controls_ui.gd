class_name ControlsUi
extends CanvasLayer
## The page for how to steer, and for keys and controllers. "Move the buttons" opens the LayoutEditor over it.

var main: Node
var editor: LayoutEditor
var _root: Control
var _list: VBoxContainer
var _tab := "steer"
var _bar: TiltBar
var _asked := ""             # the action that waits for a key or a button
var _asked_joy := false
var _note := ""


## Shows how the phone is held, and what the wheel makes of it.
class TiltBar extends Control:
	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var y := size.y * 0.5
		var half := size.x * 0.5
		var most := 50.0
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(1, 1, 1, 0.2), 10.0)
		var reach := Tilt.full / most * half
		draw_line(Vector2(half - reach, y), Vector2(half + reach, y), Color(1, 1, 1, 0.4), 10.0)
		var still := maxf(Tilt.dead / most * half, 2.0)
		draw_rect(Rect2(half - still, y - 14.0, still * 2.0, 28.0), Color("8b919b"))
		if Tilt.works():
			var at := clampf((Tilt.angle() - Tilt.middle) / most, -1.0, 1.0)
			draw_circle(Vector2(half + at * half, y), 15.0, CareerUi.YELLOW)


func setup(m: Node) -> void:
	main = m
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.7)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(middle)
	var pc := PanelContainer.new()
	var st := Board.page(22.0)
	pc.add_theme_stylebox_override("panel", st)
	middle.add_child(pc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 960.0
	_list.add_theme_constant_override("separation", 9)
	pc.add_child(_list)
	_root.visible = false
	editor = LayoutEditor.new()
	add_child(editor)
	editor.setup(main.hud)
	editor.closed.connect(_draw_page)
	Input.joy_connection_changed.connect(func(_pad: int, _on: bool) -> void:
		if is_open():
			_draw_page())


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_tab = "steer"
	_note = ""
	_root.visible = true
	_draw_page()


## One step back: out of the editor, out of waiting for a key, then out of the page.
func close() -> void:
	if editor.visible:
		editor.close()
	elif _asked != "":
		_ask("", false)
	else:
		_root.visible = false
		if main.help_ui.is_open():
			main.help_ui._draw_page()


func show_tab(id: String) -> void:
	_tab = id
	_note = ""
	_asked = ""
	_draw_page()


func _draw_page() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	CareerUi.text(_list, "Controls", 40, Color.WHITE)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_list.add_child(tabs)
	for t: Array in [["steer", "Steering"], ["keys", "Keys and controller"]]:
		CareerUi.button(tabs, t[1], show_tab.bind(t[0]), t[0] == _tab).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CareerUi.button(tabs, "Move the buttons", editor.open).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _tab == "keys":
		_keys()
	else:
		_steer()
	# The keys fill the page, so there "Done" shares its line with the way back.
	var last: Control = _list.get_child(-1) if _tab == "keys" and _list.get_child(-1) is HBoxContainer else _list
	CareerUi.button(last, "Done", close, true, 28).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Help.grow(_list, 660.0)


# ---- Steering

func _steer() -> void:
	var row := _row("Steer with", {"arrows": "Tap or hold the two arrows.", "wheel": "Put your thumb on the wheel and slide it left or right.",
		"tilt": "Turn the whole phone like a steering wheel."}[Controls.way])
	for id: String in Controls.WAYS:
		CareerUi.button(row, Controls.WAYS[id], _pick_way.bind(id), Controls.way == id).disabled = id == "tilt" and not Tilt.works()
	if not Tilt.works():
		CareerUi.text(_list, "Tilting needs a phone that can feel how it is held. This device gives no such reading%s." % (", so the arrows stay for now" if Controls.way == "tilt" else ""), 20, CareerUi.SOFT, true)
	if editor.crowded():
		CareerUi.text(_list, "Some buttons now touch each other. Tap \"Move the buttons\" to put them right.", 21, CareerUi.BAD, true)
	if Controls.way != "tilt":
		row = _row("How hard it turns", "Gentle is calmer at speed, quick is better in town.")
		for id: String in Help.STEERING:
			CareerUi.button(row, Help.STEERING[id][0], func() -> void:
				Help.steering = id
				Help.store()
				_draw_page(), Help.steering == id)
		return
	_bar = TiltBar.new()
	_bar.custom_minimum_size.y = 44.0
	_list.add_child(_bar)
	row = _row("Straight ahead", "Hold the phone the way you like to drive, then tap.")
	CareerUi.button(row, "This is straight", func() -> void:
		Tilt.set_middle()
		_changed(), true)
	_steps("How far to tilt", "For a full turn of the wheel. Less is quicker.", "%d\u00b0" % roundi(Tilt.full), func(by: int) -> void: Tilt.full = clampf(Tilt.full + by * 4.0, Tilt.FULL_RANGE.x, Tilt.FULL_RANGE.y))
	_steps("Still area", "Small shakes in the middle do nothing.", "%d\u00b0" % roundi(Tilt.dead), func(by: int) -> void: Tilt.dead = clampf(Tilt.dead + by, Tilt.DEAD_RANGE.x, Tilt.DEAD_RANGE.y))
	row = _row("Other way round", "When left and right feel swapped.")
	CareerUi.button(row, "On" if Tilt.reverse else "Off", func() -> void:
		Tilt.reverse = not Tilt.reverse
		_changed(), Tilt.reverse).custom_minimum_size.x = 130.0


func _pick_way(id: String) -> void:
	# The first time, the way the phone is held right now is the best guess for straight ahead.
	if id == "tilt" and Controls.way != "tilt" and Tilt.middle == 0.0:
		Tilt.set_middle()
	Controls.way = id
	_changed()


func _changed() -> void:
	Controls.store()
	main.hud.arrange()
	_draw_page()


func _row(head: String, about: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_list.add_child(h)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(words)
	CareerUi.text(words, head, 24, Color.WHITE)
	CareerUi.text(words, about, 19, CareerUi.SOFT, true)
	return h


func _steps(head: String, about: String, now: String, move: Callable) -> void:
	var row := _row(head, about)
	for by: int in [-1, 1]:
		CareerUi.button(row, "-" if by < 0 else "+", func() -> void:
			move.call(by)
			_changed(), false, 28).custom_minimum_size.x = 76.0
	var l := CareerUi.text(row, now, 26, CareerUi.YELLOW)
	l.custom_minimum_size.x = 70.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.move_child(l, 2)


# ---- Keys and controller

static func has_keyboard() -> bool:
	return not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")) or DisplayServer.has_hardware_keyboard()


func _keys() -> void:
	var with_keys := has_keyboard()
	var pads := Input.get_connected_joypads()
	if _note != "":
		CareerUi.text(_list, _note, 21, CareerUi.YELLOW, true)
	elif pads.is_empty():
		CareerUi.text(_list, "Connect a controller by Bluetooth or cable to choose its buttons here." + ("" if with_keys else " A keyboard works too."), 21, CareerUi.SOFT, true)
	else:
		CareerUi.text(_list, "Tap a button, then press the new one on the %s. The left stick always steers unless you give it another job." % ("keyboard or controller" if with_keys else "controller"), 21, CareerUi.SOFT, true)
	if not with_keys and pads.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	_list.add_child(grid)
	for a: String in Controls.ACTIONS:
		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 8)
		grid.add_child(h)
		var l := CareerUi.text(h, Controls.ACTIONS[a][0], 21, Color.WHITE, true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if with_keys:
			_key(h, a, false)
		if not pads.is_empty():
			_key(h, a, true)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_list.add_child(foot)
	CareerUi.button(foot, "Back to the usual keys and buttons", func() -> void:
		Controls.keys = Controls.first(1)
		Controls.joy = Controls.first(2)
		_asked = ""
		_note = "Everything is as it was at the start."
		_changed())


func _key(h: Node, action: String, controller: bool) -> void:
	var waits := _asked == action and _asked_joy == controller
	var words := "Press..." if waits else (Controls.joy_name(Controls.joy[action]) if controller else Controls.key_name(Controls.keys[action]))
	var b := CareerUi.button(h, words, func() -> void: _ask("" if waits else action, controller), waits, 20)
	b.custom_minimum_size.x = 150.0
	b.clip_text = true


func _ask(action: String, controller: bool) -> void:
	_asked = action
	_asked_joy = controller
	_note = "" if action == "" else "Press the %s for \"%s\". Tap again to leave it." % ["controller button" if controller else "key", Controls.ACTIONS[action][0]]
	_draw_page()


func _input(e: InputEvent) -> void:
	if not is_open() or editor.visible:
		return
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()       # nothing behind the page hears keys
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		close()
		return
	if _asked == "":
		return
	var code := Controls.code_of(e)
	if e is InputEventKey and e.pressed and not e.echo:
		code = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		if code in [KEY_NONE, KEY_BACK, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]:
			code = -1
	if code < 0 or (e is InputEventKey) == _asked_joy:
		return
	var other := Controls.bind(_asked, code, _asked_joy)
	_note = "Done." if other == "" else "\"%s\" had that one, so the two changed places." % Controls.ACTIONS[other][0]
	_asked = ""
	_changed()
