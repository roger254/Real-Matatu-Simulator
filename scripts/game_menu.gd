class_name GameMenu
extends CanvasLayer
## The menu behind the pause button. It stands over every kind of drive, and leads to everything else in the game.
## Leaving a trip keeps it for later. Where something would be lost, the menu says what and asks first.

const ROW := 72.0

var main: Node
var _root: Control
var _box: VBoxContainer


func setup(m: Node) -> void:
	main = m
	layer = 3
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(CareerUi.INK, 0.86)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)
	var middle := MarginContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: Array in [["left", 56], ["right", 56], ["top", 20], ["bottom", 14]]:
		middle.add_theme_constant_override("margin_" + side[0], side[1])
	_root.add_child(middle)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	middle.add_child(_box)
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	_draw_page()


func close() -> void:
	_root.visible = false


func carry_on() -> void:
	main._panel_pressed()


# ---- What is going on

## "trip", "roam", "test", "shift", "convoy" or "dream"
func kind() -> String:
	if main.opening:
		return "dream"
	if main._paused_from == main.CONDUCTING:
		return "shift"
	if main.places.tests.running >= 0:
		return "test"
	return "roam" if main.roam else ("convoy" if main._crews > 0 else "trip")


func _status() -> String:
	var t: Trip = main.trip
	var c: Career = main.career
	match kind():
		"dream": return "The dream of a big matatu"
		"shift": return "Conductor's shift, %d of %d right so far" % [main.conductor.right, main.conductor.asked]
		"test": return "Driving test: %s" % SkillTests.TESTS[main.places.tests.running][0]
		"convoy": return "Convoy to %s" % main.route.stage_name(t.last_stage)
		"roam": return "Free roam, %.1f km. Fuel so far %s" % [main.roam.metres / 1000.0, CareerUi.ksh(c.roam_fuel(main.roam.metres))]
	return "Trip to %s. %s so far, %d of %d seats taken" % [main.route.stage_name(t.last_stage), CareerUi.ksh(t.fares + t.tips), t.aboard.size(), t.seats]


## What leaving now would lose, or nothing when the trip simply waits.
func _loss() -> String:
	var c: Career = main.career
	match kind():
		"shift": return "The shift stops here, so there is no pay for it."
		"test": return "The test stops here. The stars you already have stay yours."
		"convoy": return "The other matatus drive on without you, so there is no pay for this convoy."
		"roam":
			var fines: int = main.roam.fines + main.trip.fines()
			return "The free roam ends here. The fuel comes to %s%s." % [CareerUi.ksh(c.roam_fuel(main.roam.metres)), " and the fines to %s" % CareerUi.ksh(fines) if fines > 0 else ""]
	return ""


# ---- The page

func _draw_page() -> void:
	_clear()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	_box.add_child(top)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	CareerUi.text(words, "Paused", 38, CareerUi.YELLOW)
	CareerUi.text(words, _status(), 22, Color.WHITE)
	CareerUi.button(top, "Carry on", carry_on, true, 28).custom_minimum_size = Vector2(260, 76)
	if kind() == "dream":
		CareerUi.button(_box, "Skip this", main._second_pressed, false, 26)
		CareerUi.button(_box, "Settings and help", main.help_ui.open, false, 26)
		Help.grow(_box)
		return
	var three := HBoxContainer.new()
	three.add_theme_constant_override("separation", 18)
	_box.add_child(three)
	var c: Career = main.career
	var licence := "" if c.licensed else "Opens with your driving licence"

	var v := _column(three, "This drive")
	var on_road: bool = main._paused_from == main.DRIVING
	_item(v, "Map and destination", "The roads, and where to go", _map, "" if on_road and kind() != "test" else "Opens when you drive")
	if kind() != "roam":
		var car := c.active_car()
		_item(v, "Free roam", "Drive where you like", func() -> void: _leave_for(func() -> void: main._on_work("roam")),
			"Opens with your own matatu" if car.is_empty() else ("Repair your car first" if c.broken(car) else ""))
	if on_road:
		_item(v, "Change the view", "Now: %s" % ["behind", "from above", "at the bonnet", "driver's seat"][main.cam_mode], func() -> void:
			main.cam_mode = (main.cam_mode + 1) % 4
			_draw_page())
	if not main.replay.reels().is_empty():
		_item(v, "Replay", "Watch the last seconds, or save a video" if PhoneLink.can_save_video() else "Watch the last seconds again", main.replay_ui.open)
	_item(v, {"trip": "Save and leave", "roam": "End the free roam", "test": "Give up the test"}.get(kind(), "Leave"), "The trip waits for you" if _loss() == "" else "See what it costs first", func() -> void: _leave_for(Callable()))
	if not OS.has_feature("web"):
		_item(v, "Close the game", "The trip is saved" if _loss() == "" else "See what it costs first", func() -> void: _leave_for(func() -> void:
			main.quality.driving(false)
			get_tree().quit()))

	v = _column(three, "Your business")
	_item(v, "Career", "Goals and today's work", _page.bind("work"))
	var worn := c.cars.filter(func(x: Dictionary) -> bool: return x.wear > 60.0).size()
	_item(v, "Garage and workshop", "%d need a repair" % worn if worn > 0 else "%d of %d places used" % [c.cars.size(), c.places()], _page.bind("garage"), licence)
	_item(v, "Crews and fleet", "%d on the payroll" % c.staff.size(), _page.bind("staff"), "" if c.is_owner() else "Opens with your own matatu")
	_item(v, "Property", "%s, %s" % [Career.HOMES[c.home][0], "nothing that earns yet" if c.property.is_empty() else "%d that earn" % c.property.size()], _page.bind("property"), licence)
	_item(v, "Buy a matatu", "%s saved" % CareerUi.ksh(c.money), _page.bind("buy"), licence)

	v = _column(three, "You")
	var calls := c.story.unread(c)
	_item(v, "Phone", "%d new" % calls if calls > 0 else "Family, story and jobs", _page.bind("phone"), "Rings after your first day" if PhoneUi.tab(c).is_empty() else "")
	_item(v, "Driving record", "No points" if c.points == 0 else "%d demerit points" % c.points, _page.bind("record"), licence)
	_item(v, "Radio", "Now: %s" % main.radio.label().get_slice(", ", 1), func() -> void:
		main.radio.next()
		c.station = main.radio.station
		_draw_page())
	if main.shop.on():
		_item(v, "Shop", "Looks and sounds for your cars", main.shop.open)
	_item(v, "Controls", "Now: %s" % Controls.WAYS[Controls.way].to_lower(), main.controls_ui.open)
	_item(v, "Settings and help", "Braking help, text size, picture", main.help_ui.open)
	if main.tester:
		_item(v, "Tester menu", "Jump to any scene", main.tester.open)
	Help.grow(_box, 700.0)


func _column(row: Node, head: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.0
	v.custom_minimum_size.x = 300.0
	v.add_theme_constant_override("separation", 8)
	row.add_child(v)
	CareerUi.text(v, head, 24, CareerUi.YELLOW)
	return v


## A button with a second line. When it is locked, that line says what opens it.
func _item(v: Node, head: String, about: String, act: Callable, locked := "") -> void:
	var b := CareerUi.button(v, "", act)
	b.name = head
	b.disabled = locked != ""
	var lines := VBoxContainer.new()
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = 16.0
	lines.offset_right = -10.0
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lines)
	CareerUi.text(lines, head, 24, Color("8b919b") if b.disabled else Color.WHITE)
	var l := CareerUi.text(lines, locked if b.disabled else about, 18, CareerUi.SOFT)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size.y = ROW


func _clear() -> void:
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()


# ---- Going there

func _map() -> void:
	carry_on()
	main._open_map("go")


func _page(which: String) -> void:
	_leave_for(func() -> void: main.career_ui.open(which))


## Stops the drive and then does what is next. A trip is kept. Anything else that would be lost is asked about first.
func _leave_for(next: Callable) -> void:
	var go := func() -> void:
		main.stop_drive()
		if next.is_valid():
			next.call()
	if _loss() == "":
		go.call()
	else:
		ask("Leave now?", _loss(), "Leave", go, "Stay", _draw_page)


## A question with two answers, over whatever is open.
func ask(head: String, about: String, yes: String, act: Callable, no: String, back: Callable) -> void:
	_root.visible = true
	_clear()
	var gap := Control.new()
	gap.custom_minimum_size.y = 130.0
	_box.add_child(gap)
	CareerUi.text(_box, head, 38, CareerUi.YELLOW).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CareerUi.text(_box, about, 26, Color.WHITE, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)
	CareerUi.button(row, no, back, true, 26).custom_minimum_size = Vector2(300, 80)
	CareerUi.button(row, yes, func() -> void:
		close()
		act.call(), false, 26).custom_minimum_size = Vector2(300, 80)
	Help.grow(_box)
