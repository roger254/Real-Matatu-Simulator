class_name Lobby
extends Control
## Where every working day starts: your matatu at the stage, what to do now, and the way to everything else.
## CareerUi shows it in place of its pages.

const SIDE := 40.0
const NAV := 118.0            # height of the dark strip with the buttons
const ENTRIES := [["work", "job", "Jobs"], ["garage", "garage", "Garage"], ["upgrades", "up", "Upgrades"], ["map", "map", "Map"], ["staff", "crew", "Crew"], ["property", "home", "Property"], ["phone", "phone", "Phone"]]

var main: Node
var ui: CareerUi
var _light: OmniLight3D
var _in: Control              # everything that keeps clear of the camera notch
var _note: Label
var _note_time := 0.0
var _time := 0.0


func setup(m: Node) -> void:
	main = m
	ui = m.career_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade(0.0, 0.26, Color(Board.INK, 0.62), Color(Board.INK, 0.0))
	_shade(0.6, 1.0, Color(Board.INK, 0.0), Color(Board.INK, 0.6))
	for strip: Array in [[NAV, 0.0, Board.INK], [NAV + 11.0, NAV, Board.YELLOW]]:
		var r := ColorRect.new()
		r.color = strip[2]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_top = 1.0
		r.anchor_right = 1.0
		r.anchor_bottom = 1.0
		r.offset_top = -strip[0]
		r.offset_bottom = -strip[1]
		add_child(r)
	_in = Control.new()
	_in.set_anchors_preset(Control.PRESET_FULL_RECT)
	_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_in)
	# The matatu often stands in the shade of the houses. A lamp beside the camera brings it out.
	_light = OmniLight3D.new()
	_light.omni_range = 9.0
	_light.light_energy = 1.6
	_light.light_color = Color("fff0dc")
	_light.visible = false
	main.add_child(_light)
	visible = false
	visibility_changed.connect(_lamp)
	ui.visibility_changed.connect(_lamp)


func _lamp() -> void:
	_light.visible = on() and main.quality.level() != "low"


func on() -> bool:
	return visible and ui.visible


func _shade(from: float, to: float, a: Color, b: Color) -> void:
	var t := GradientTexture2D.new()
	t.gradient = Gradient.new()
	t.gradient.colors = PackedColorArray([a, b])
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 64
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_right = 1.0
	r.anchor_top = from
	r.anchor_bottom = to
	add_child(r)


func _process(dt: float) -> void:
	if not on():
		return
	_time += dt
	if _note and is_instance_valid(_note):
		_note_time -= dt
		_note.modulate.a = clampf(_note_time * 2.0, 0.0, 1.0)


## The camera stands low in front of the car and drifts a little.
func place(cam: Camera3D, p: Player) -> void:
	var long := maxf(p.length / 4.9, 0.9)
	var f := Route.forward(p.yaw)
	var r := Route.right(p.yaw)
	var a := 0.5 + sin(_time * 0.22) * 0.05
	cam.fov = 46.0
	cam.position = p.position + (f * cos(a) + r * sin(a)) * 7.5 * long + Vector3(0, 1.0 + 0.25 * (long - 1.0), 0)
	cam.look_at(p.position + r * 0.15 + Vector3(0, 0.95 * long, 0))
	_light.position = p.position + f * 4.5 * long + r * 3.5 * long + Vector3(0, 3.2, 0)


# ---- What there is to do

## {road, head, title, about, go, act}: the board on the left, and what the large button says and does.
func plan() -> Dictionary:
	var c := ui.career
	var saved := TripSave.peek(c)
	if TripSave.keeps(c, saved):
		return {"road": saved.stamp[1], "head": "Your trip is waiting", "title": saved.to, "go": "Carry on",
			"about": "%s so far. %s" % [CareerUi.ksh(saved.fares + saved.tips), "Everything is as you left it." if saved.stamp[2] == c.active else "It waits in %s." % ("the owner's matatu" if saved.stamp[2] == -1 else c.title(c.car_by(saved.stamp[2])))], "act": func() -> void:
				TripSave.go_back(c, saved)
				ui.work_pressed.emit("resume")}
	var step := Journey.objective(c)
	if not step.is_empty():
		step["road"] = c.route_now() if c.licensed else Route.FIRST
		step["act"] = ui.start_step.bind(step.kind)
		return step
	if not c.can_drive():
		var first: String = Route.ALL[Route.FIRST].name
		var about := "Collect the fares and give the right change. Otis drives."
		if c.suspended > 0:
			about = "Your licence is suspended. %d more shift%s and it is back." % [c.suspended, "" if c.suspended == 1 else "s"]
		return {"road": Route.FIRST, "head": "Conductor's shift", "title": first, "about": about, "go": "Start shift", "act": func() -> void: ui.work_pressed.emit("conduct")}
	var car := c.active_car()
	if c.broken(car):
		return {"road": c.route_now(), "head": "Not fit for the road", "title": c.title(car), "about": "It needs a repair before it can carry anyone.", "go": "Garage", "act": func() -> void: ui.open("garage")}
	var id := c.route_now()
	var out := {"road": id, "head": "Today's trip", "title": Route.ALL[id].names[0] if c.way_back(id) else Route.ALL[id].name, "go": "Drive", "act": ui._drive}
	if car.is_empty():
		out.about = "Bring the owner %s. What is left is yours." % CareerUi.ksh(Trip.TARGET)
	elif not c.is_psv(car):
		out.about = "A free drive in your own car. No passengers, only fuel."
	else:
		out.about = "Fill %d seats and arrive on time." % int(c.info(car).seats)
	return out


# ---- The page

func draw() -> void:
	for n in _in.get_children():
		_in.remove_child(n)
		n.queue_free()
	var room := Board.notch(self)
	_in.offset_left = maxf(SIDE, room.x + 12.0)
	_in.offset_right = -maxf(SIDE, room.y + 12.0)
	_who()
	_purse()
	var now := plan()
	_board(now)
	_nav()
	var go := CareerUi.button(_in, now.go, now.act, true, 50)
	go.name = "Go"
	Board.with_icon(go, "garage" if now.go == "Garage" else "play", 44, Board.INK)
	_put(go, Vector2(1, 1), Vector2(-308, -NAV - 128), Vector2(308, 104))
	go.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_note = CareerUi.text(_in, "", 30, Color.WHITE)
	_note.add_theme_color_override("font_outline_color", Board.INK)
	_note.add_theme_constant_override("outline_size", 9)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(_note, Vector2(0.5, 1), Vector2(-420, -NAV - 60), Vector2(840, 44))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_time = 0.0
	Help.grow(_in)


func _put(c: Control, anchor: Vector2, offset: Vector2, sz: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + sz.x
	c.offset_bottom = offset.y + sz.y


func say(words: String) -> void:
	if _note and is_instance_valid(_note):
		_note.text = words
		_note_time = Help.reading(3.0)


## Level, standing and reputation.
func _who() -> void:
	var s := ui.career.standing
	var boost := ui.career.story.boost
	var b := _flat(func() -> void: ui.open("record" if ui.career.licensed else "work"))
	b.name = "Who"
	_put(b, Vector2.ZERO, Vector2(0, 20), Vector2(400, 72))
	var row := _inside(b, 14)
	var n := Board.Number.new(64.0)
	n.show_text(str(s.level()))
	row.add_child(n)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -2)
	row.add_child(v)
	CareerUi.text(v, ui.rank(), 30, Color.WHITE)
	var stars := HBoxContainer.new()
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stars)
	Board.icon(stars, "star", 20, Board.YELLOW)
	CareerUi.text(stars, "Reputation %d, %s" % [s.rep, s.label().to_lower()] if not boost.on() else "Double XP, %s left" % boost.clock(), 20, Color.WHITE)


func _purse() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	_put(row, Vector2(1, 0), Vector2(-600, 20), Vector2(600, 66))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_in.add_child(row)
	var c := ui.career
	if c.waiting_money != 0:
		var b := CareerUi.button(row, ("Collect %s" if c.waiting_money > 0 else "Pay %s") % CareerUi.ksh(absi(c.waiting_money)), func() -> void:
			main.sfx.play("coin")
			c.news.clear()
			c.collect(), true, 25)
		b.name = "Collect"
	var purse := PanelContainer.new()
	var st := Board.box(Color(Board.INK, 0.88), 8)
	st.content_margin_left = 20
	st.content_margin_right = 20
	purse.add_theme_stylebox_override("panel", st)
	row.add_child(purse)
	CareerUi.text(purse, CareerUi.ksh(c.money), 36, Board.YELLOW).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gear := CareerUi.button(row, "", main.help_ui.open)
	gear.name = "Settings"
	gear.custom_minimum_size = Vector2(66, 66)
	_middle_icon(gear, "gear", 36, Color.WHITE)
	# How the matatu is doing, one tap from the garage.
	var car := c.active_car()
	if not car.is_empty():
		var worn := CareerUi.button(_in, "%s, wear %d%%" % [c.title(car), car.wear], func() -> void: ui.open("garage"), false, 19)
		worn.add_theme_color_override("font_color", CareerUi.BAD if car.wear > 60.0 else Color.WHITE)
		worn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		worn.clip_text = true
		_put(worn, Vector2(1, 0), Vector2(-300, 98), Vector2(300, 48))


## The route board: today's work, and what the money is for.
func _board(now: Dictionary) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.plate(18.0))
	_put(pc, Vector2.ZERO, Vector2(0, 112), Vector2(380, 0))
	_in.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	CareerUi.text(v, now.head, 21, Board.RED)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var n := Board.Number.new(56.0)
	n.show_road(now.road)
	row.add_child(n)
	var to := CareerUi.text(row, now.title, 44, Board.INK)
	to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.clip_text = true
	Board.fit(to)
	CareerUi.text(v, now.about, 20, Board.INK, true)
	var goal := {"text": now.count, "part": now.part, "now": false} if now.has("part") else Goals.nearest(ui.career)
	if not goal.is_empty():
		var line := ColorRect.new()
		line.color = Color(Board.INK, 0.16)
		line.custom_minimum_size.y = 2.0
		v.add_child(line)
		CareerUi.text(v, goal.text, 19, Board.INK, true)
		if goal.now:
			CareerUi.button(v, "Take the test" if not ui.career.licensed else "See it", _spend, true, 24)
		else:
			v.add_child(Board.bar(goal.part, 9.0, true))


## Where the money for the nearest goal is spent.
func _spend() -> void:
	var c := ui.career
	if not c.licensed:
		ui.start_quiz()
	elif c.dream.begins_with("home:"):
		ui.open("property")
	elif c.is_owner() and c.dream == "":
		ui.open("garage")
	else:
		ui.open("buy")


## Why an entry is still closed, or nothing.
func locked(id: String) -> String:
	var c := ui.career
	match id:
		"garage", "property": return "" if c.licensed else "Opens with your driving licence"
		"upgrades", "staff": return "" if c.is_owner() else "Opens with your own matatu"
		"phone": return "" if not PhoneUi.tab(c).is_empty() else "Rings after your first day"
	return ""


func _nav() -> void:
	var row := HBoxContainer.new()
	row.anchor_top = 1.0
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.offset_top = -NAV + 12.0
	row.offset_bottom = -12.0
	row.add_theme_constant_override("separation", 10)
	_in.add_child(row)
	for e: Array in ENTRIES + ([["shop", "shop", "Shop"]] if main.shop.on() else []):
		var why := locked(e[0])
		var b := CareerUi.button(row, "", go_to.bind(e[0]))
		b.name = e[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		b.custom_minimum_size.x = 60.0
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 1)
		b.add_child(v)
		Board.icon(v, "lock" if why != "" else e[1], 38, Board.YELLOW if why == "" else Board.DIM).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var l := CareerUi.text(v, e[2], 20, Color.WHITE if why == "" else Board.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var n := ui.career.story.unread(ui.career) if e[0] == "phone" and why == "" else 0
		if n > 0:
			var dot := PanelContainer.new()
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var st := Board.box(Board.RED, 15)
			st.content_margin_left = 10
			st.content_margin_right = 10
			dot.add_theme_stylebox_override("panel", st)
			b.add_child(dot)
			CareerUi.text(dot, str(mini(n, 9)), 19, Color.WHITE)
			_put(dot, Vector2(1, 0), Vector2(-36, -8), Vector2(30, 28))


func go_to(id: String) -> void:
	var why := locked(id)
	if why != "":
		say(why)
		return
	match id:
		"map": main._open_map()
		"shop": main.shop.open()
		"upgrades":
			var c := ui.career
			var car := c.active_car() if not c.active_car().is_empty() else c.cars[0]
			main.garage.from_lobby = true
			ui.workshop_pressed.emit(int(car.uid))
		_: ui.open(id)


func _flat(act: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(act)
	Board.springy(b)
	_in.add_child(b)
	return b


func _inside(b: Control, gap: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", gap)
	b.add_child(h)
	return h


func _middle_icon(b: Control, id: String, size: float, col: Color) -> void:
	var t := Board.icon(b, id, size, col)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.offset_left = -size * 0.5
	t.offset_right = size * 0.5
	t.offset_top = -size * 0.5 - 2.0
	t.offset_bottom = size * 0.5 - 2.0
