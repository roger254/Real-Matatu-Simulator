class_name GameMenu
extends CanvasLayer
## The menu behind the pause button. It stands over every kind of drive, and leads to everything else in the game.
## Leaving a trip keeps it for later. Where something would be lost, the menu says what and asks first.

const TILE := 120.0
const COLUMNS := 4
const SIDE := 48.0

var main: Node
var _root: Control
var _middle: MarginContainer
var _box: VBoxContainer
var _tiles: GridContainer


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
	_middle = MarginContainer.new()
	_middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_middle.add_theme_constant_override("margin_top", 18)
	_middle.add_theme_constant_override("margin_bottom", 14)
	_root.add_child(_middle)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_middle.add_child(_box)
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
	var room := Board.notch(_root)
	_middle.add_theme_constant_override("margin_left", roundi(maxf(SIDE, room.x + 12.0)))
	_middle.add_theme_constant_override("margin_right", roundi(maxf(SIDE, room.y + 12.0)))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	_box.add_child(top)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.plate(10.0))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(pc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	pc.add_child(row)
	var n := Board.Number.new(76.0)
	n.show_road(main.route.id)
	row.add_child(n)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	CareerUi.text(words, "Paused", 38, Board.INK)
	var now := CareerUi.text(words, _status(), 22, Board.FADED)
	now.clip_text = true
	now.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var on := CareerUi.button(top, "Carry on", carry_on, true, 38)
	on.name = "Carry on"
	on.custom_minimum_size = Vector2(290, 96)
	Board.with_icon(on, "play", 36, Board.INK)
	var stripe := ColorRect.new()
	stripe.color = Board.YELLOW
	stripe.custom_minimum_size.y = 8.0
	_box.add_child(stripe)
	if kind() == "dream":
		CareerUi.button(_box, "Skip this", main._second_pressed, false, 26)
		CareerUi.button(_box, "Settings and help", main.help_ui.open, false, 26)
		Help.grow(_box)
		return
	_tiles = GridContainer.new()
	_tiles.columns = COLUMNS
	_tiles.add_theme_constant_override("h_separation", 12)
	_tiles.add_theme_constant_override("v_separation", 12)
	_box.add_child(_tiles)
	var c: Career = main.career
	var licence := "" if c.licensed else "Opens with your driving licence"

	var on_road: bool = main._paused_from == main.DRIVING
	_item("Map and destination", "map", "Map", "Where to go", _map, "" if on_road and kind() != "test" else "Opens when you drive")
	if kind() != "roam":
		var car := c.active_car()
		_item("Free roam", "road", "Free roam", "Drive where you like", func() -> void: _leave_for(func() -> void: main.start_work("roam")),
			"Opens with your own matatu" if car.is_empty() else ("Repair your car first" if c.broken(car) else ""))
	if on_road:
		_item("Change the view", "view", "View", "Now: %s" % ["behind", "from above", "at the bonnet", "driver's seat"][main.cam_mode], func() -> void:
			main.cam_mode = (main.cam_mode + 1) % 4
			_draw_page())
	if not main.replay.reels().is_empty():
		_item("Replay", "camera", "Replay", "Watch or save a video" if PhoneLink.can_save_video() else "Watch the last seconds", main.replay_ui.open)
	_item("Career", "job", "Career", "Goals and work", _page.bind("work"))
	var worn := c.cars.filter(func(x: Dictionary) -> bool: return x.wear > 60.0).size()
	_item("Garage and workshop", "garage", "Garage", "%d need%s a repair" % [worn, "s" if worn == 1 else ""] if worn > 0 else "%d of %d places used" % [c.cars.size(), c.places()], _page.bind("garage"), licence)
	_item("Crews and fleet", "crew", "Crew", "%d on the payroll" % c.staff.size(), _page.bind("staff"), "" if c.is_owner() else "Opens with your own matatu")
	_item("Property", "home", "Property", Career.HOMES[c.home][0] if c.property.is_empty() else "%d that earn" % c.property.size(), _page.bind("property"), licence)
	_item("Buy a matatu", "cash", "Buy", "%s saved" % CareerUi.ksh(c.money), _page.bind("buy"), licence)
	var calls := c.story.unread(c)
	_item("Phone", "phone", "Phone", "%d new" % calls if calls > 0 else "Family, story and jobs", _page.bind("phone"), "Rings after your first day" if PhoneUi.tab(c).is_empty() else "")
	_item("Driving record", "star", "Record", "No points" if c.points == 0 else "%d demerit points" % c.points, _page.bind("record"), licence)
	_item("Controls", "wheel", "Controls", "Now: %s" % Controls.WAYS[Controls.way].to_lower(), main.controls_ui.open)

	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 12)
	_box.add_child(low)
	_low(low, "Radio", "radio", "Radio: %s" % main.radio.label().get_slice(", ", 1), func() -> void:
		main.radio.next()
		c.station = main.radio.station
		_draw_page())
	if main.shop.on():
		_low(low, "Shop", "shop", "Shop", main.shop.open)
	_low(low, "Settings and help", "gear", "Settings", main.help_ui.open)
	if main.tester:
		_low(low, "Tester menu", "plus", "Tester", main.tester.open)
	if not OS.has_feature("web"):
		_low(low, "Close the game", "power", "Close the game", func() -> void: _leave_for(func() -> void:
			main.quality.driving(false)
			get_tree().quit()))
	_low(low, "Leave", "out", {"trip": "Save and leave", "roam": "End free roam", "test": "Give up the test"}.get(kind(), "Leave"), func() -> void: _leave_for(Callable()))
	Help.grow(_box, 700.0)


## A tile with a picture, a name and a second line. When it is locked, that line says what opens it.
func _item(id: String, sign: String, head: String, about: String, act: Callable, locked := "") -> void:
	var b := CareerUi.button(_tiles, "", act)
	b.name = id
	b.disabled = locked != ""
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(200, TILE)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18.0
	row.offset_right = -10.0
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	Board.icon(row, "lock" if b.disabled else sign, 46, Board.DIM if b.disabled else Board.YELLOW).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", -2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	CareerUi.text(lines, head, 28, Board.DIM if b.disabled else Color.WHITE)
	var l := CareerUi.text(lines, locked if b.disabled else about, 18, Board.SOFT, true)
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _low(row: Node, id: String, sign: String, head: String, act: Callable) -> void:
	var b := CareerUi.button(row, head, act, false, 21)
	b.name = id
	b.custom_minimum_size.y = 70.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = head.length() + 7.0      # long words get more room
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Board.with_icon(b, sign, 28, Board.YELLOW)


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
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(middle)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.plate(28.0))
	middle.add_child(pc)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 760.0
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	CareerUi.text(v, head, 40, Board.INK, true)
	CareerUi.text(v, about, 23, Board.INK, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for b: Button in [CareerUi.button(row, no, back, true, 28), CareerUi.button(row, yes, func() -> void:
			close()
			act.call(), false, 28)]:
		b.name = b.text
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 84.0
	Help.grow(_box)
