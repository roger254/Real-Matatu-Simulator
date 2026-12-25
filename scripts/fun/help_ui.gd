class_name HelpUi
extends CanvasLayer
## The page with everything that makes the game easier to play. Its button stands on the menu and beside the pause screen.

signal changed

var main: Node
var _root: Control
var _list: VBoxContainer
var _tab := "driving"
var _refused := false        # the phone said no to notices


func setup(m: Node) -> void:
	main = m
	layer = 4
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.55)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(middle)
	var pc := PanelContainer.new()
	var st := Board.page(24.0)
	pc.add_theme_stylebox_override("panel", st)
	middle.add_child(pc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 860.0
	_list.add_theme_constant_override("separation", 10)
	pc.add_child(_list)
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_refused = false
	_root.visible = true
	_draw_page()


func close() -> void:
	_root.visible = false


func _draw_page() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	_list.add_child(top)
	CareerUi.text(top, "Settings", 40, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id: String in Words.NAMES:
		CareerUi.button(top, Words.NAMES[id], func() -> void: _pick("language", id), Words.language == id).custom_minimum_size.x = 150.0
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_list.add_child(tabs)
	for t: Array in [["driving", "Driving"], ["fares", "Fares and questions"], ["screen", "Screen"]] + ([["phone", "Reminder"]] if PhoneLink.here() else []):
		CareerUi.button(tabs, t[1], func() -> void: show_tab(t[0]), t[0] == _tab).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match _tab:
		"fares": _fares()
		"screen": _screen()
		"phone": _reminder()
		_: _driving()
	var feet := HBoxContainer.new()
	feet.add_theme_constant_override("separation", 10)
	_list.add_child(feet)
	if main.tester:
		var b := CareerUi.button(feet, "Tester menu", main.tester.ask, false, 24)
		b.name = "Tester menu"
	CareerUi.button(feet, "Done", close, true, 28).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Help.grow(_list, 650.0)


func show_tab(id: String) -> void:
	_tab = id
	_draw_page()


func _driving() -> void:
	CareerUi.button(_row("Controls", "Now: %s. Tilt the phone, move the buttons, or choose keys." % Controls.WAYS[Controls.way].to_lower()), "Change", main.controls_ui.open, true).custom_minimum_size.x = 130.0
	_switch("brakes", "Braking help", "Brakes gently, and in time for vehicles, red lights and bumps. You still stop at the stages yourself.", Help.brakes)
	var tips := _row("Otis explains", "He shows you each new thing once, when it first matters.")
	CareerUi.button(tips, "Start over", func() -> void:
		main.career.journey.again()
		main.career.store()
		_draw_page()).disabled = main.career.journey.known.is_empty()
	var on: bool = not main.career.journey.off
	CareerUi.button(tips, "On" if on else "Off", func() -> void:
		main.career.journey.off = on
		main.career.store()
		_draw_page(), on).custom_minimum_size.x = 130.0
	_switch("music", "Music on the menus", "The radio in the matatu has its own button while you drive.", Help.music)


func _fares() -> void:
	var how := _row("Giving change", Help.FARES[Help.fares][1])
	for id: String in Help.FARES:
		CareerUi.button(how, Help.FARES[id][0], func() -> void: _pick("fares", id), Help.fares == id)
	var row := _row("Time to answer", "How long passengers wait for you. Messages stay longer too.")
	for id: String in Help.WAITS:
		CareerUi.button(row, Help.WAITS[id][0], func() -> void: _pick("wait", id), Help.wait == id)
	_switch("calls", "Passengers call out", "They ask for change, music or a stop while you drive.", Help.calls)


func _screen() -> void:
	var q: Quality = main.quality
	CareerUi.text(_list, "Picture: automatic is now %s" % Quality.NAMES[q.level()].to_lower() if Quality.mode == "auto" else "Picture", 25, Color.WHITE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_list.add_child(row)
	for id: String in Quality.NAMES:
		CareerUi.button(row, Quality.NAMES[id], func() -> void: _pick("picture", id), Quality.mode == id).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch("rate", "Show picture speed", "A small line at the bottom while you play. 30 or more feels smooth.", Quality.show_rate)
	_switch("big", "Larger text", "Bigger words on the menus, the maps, and while you work.", Help.big)
	_switch("safe", "Colour-safe signs", "Blue and orange in place of green and red, on the lights, the maps and the screen.", Help.safe)
	_switch("shake", "Vibration", "The phone shakes on bumps, crashes and the conductor's slap.", Help.shake)


func _reminder() -> void:
	_switch("notice", "Tell me when the earnings are full", "One notice from the phone after you leave the game, when your crews and houses have earned all they can. Never at night.", Help.notice)
	if _refused:
		CareerUi.text(_list, "Your phone does not allow notices from this game. You can change that in the phone's settings, under Apps and Notifications.", 20, CareerUi.BAD, true)


## Only turned on when the phone allows it, and asked for only now.
func _want_notice(on: bool) -> void:
	_refused = false
	if not on:
		Help.notice = false
		PhoneLink.notice_cancel()
		return
	PhoneLink.ask_for_notices(func(allowed: bool) -> void:
		Help.notice = allowed
		_refused = not allowed
		Help.store()
		if is_open():
			_draw_page())


func _row(head: String, about: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_list.add_child(h)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(words)
	CareerUi.text(words, head, 25, Color.WHITE)
	CareerUi.text(words, about, 19, CareerUi.SOFT, true)
	return h


func _switch(what: String, head: String, about: String, on: bool) -> void:
	var b := CareerUi.button(_row(head, about), "On" if on else "Off", func() -> void: _pick(what, not on), on)
	b.custom_minimum_size.x = 130.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _pick(what: String, value: Variant) -> void:
	match what:
		"steering": Help.steering = value
		"brakes": Help.brakes = value
		"music": Help.music = value
		"big": Help.big = value
		"safe": Help.safe = value
		"shake": Help.shake = value
		"wait": Help.wait = value
		"fares": Help.fares = value
		"calls": Help.calls = value
		"notice": _want_notice(value)
		"language": Words.pick(value)
		"picture": main.quality.pick(value)
		"rate":
			Quality.show_rate = value
			main.quality.store()
	Help.store()
	_draw_page()
	changed.emit()
