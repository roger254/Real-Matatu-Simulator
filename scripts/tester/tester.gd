extends CanvasLayer
## The tester menu: start anywhere in the career, set up any drive, or open a scene. Only in tester versions; the
## public build leaves this folder out. Test play has a career file of its own, so the real one is never touched.
## It is reached from Settings, and asks for a code once each time the game is started. Without the code a tester version
## plays like the public one. Add scenes in scenes.gd and career points in points.gd.

const Points := preload("points.gd")
const Scenes := preload("scenes.gd")
const Restart := preload("restart.gd")
const Keypad := preload("keypad.gd")
const FILE := "user://tester.json"

# The Drive page: what is chosen, kept while you jump about.
static var drive := {"kind": "drive", "point": "driver", "car": "", "city": "nairobi", "route": "kasarani", "back": false, "stage": 0, "rain": -1, "roads": -1}
static var page := "Career"
static var unlocked := false    # until the game is closed

var main: Node
var _keys: Control
var _root: Control
var _tabs: HFlowContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _go: Button              # stays in sight under the Drive page
var _scenes: Array[Dictionary] = []


## Where test play keeps its career. Checks that run side by side each have their own.
static func slot_file() -> String:
	return FILE if Career.test_path == "" else Career.test_path.replace(".json", "_tester.json")


static func testing() -> bool:
	return Career.slot == slot_file()


func setup(m: Node) -> void:
	main = m
	layer = 6
	_root = Control.new()
	_root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED      # it stays English, also between words that have Swahili
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var st := CareerUi.box(Color(CareerUi.INK, 0.98), 0)
	st.set_content_margin_all(22)
	st.content_margin_left = 60
	st.content_margin_right = 60
	panel.add_theme_stylebox_override("panel", st)
	_root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	CareerUi.text(top, "Tester menu", 32, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if testing():
		CareerUi.button(top, "Back to my real career", leave)
	elif FileAccess.file_exists(slot_file()):
		CareerUi.button(top, "Carry on with the test career", func() -> void:
			Career.slot = slot_file()
			_restart({}))
	CareerUi.button(top, "Close", close, true)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	v.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	v.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_go = CareerUi.button(v, "Go", func() -> void:
		var plan := drive.duplicate()
		plan.name = Route.CITIES[plan.city][1][plan.route].road
		go(plan), true, 28)
	_root.visible = false
	_keys = Keypad.new()
	_keys.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_keys)
	_keys.opened.connect(_unlock)
	if unlocked:
		main.shop.try_pretend()
	if testing():
		var mark := CareerUi.text(self, "TEST PLAY", 18, CareerUi.YELLOW)
		mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 6)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		move_child(mark, 0)
	if "--try-phone" in OS.get_cmdline_user_args():
		var one: Node = preload("phone_try.gd").new()
		one.main = main
		add_child(one)


func is_open() -> bool:
	return _root.visible or _keys.visible


## The button in Settings.
func ask() -> void:
	if unlocked:
		open()
	else:
		_keys.ask()


func _unlock() -> void:
	unlocked = true
	main.shop.try_pretend()
	open()


func open() -> void:
	if _scenes.is_empty():
		_scenes = Scenes.all()
	_root.visible = true
	_draw_page()


func close() -> void:
	_root.visible = false
	_keys.visible = false


# ---- Going somewhere

## Starts test play from a plan. See scenes.gd for what a plan may hold.
func go(plan: Dictionary) -> void:
	if not testing():
		main.career.store()
	Career.slot = slot_file()
	for f: String in [slot_file(), slot_file().trim_suffix(".json") + "_trip.dat"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	Weather.force = plan.get("rain", -1)
	PoliceStop.always = -1
	Story.test_now = plan.get("date", 0)
	# A plan without a city plays in Nairobi. The old game stands still from here: its road may be gone.
	main.process_mode = Node.PROCESS_MODE_DISABLED
	if Route.move_to(plan.get("city", "nairobi")):
		MapData.forget()
	var c := Career.new(slot_file())
	Points.make(c, plan.get("point", "driver"))
	if plan.get("car", "") != "":
		Points.own(c, plan.car)
	if plan.has("before"):
		plan.before.call(c)
	if plan.has("route"):
		_send(c, plan.route, plan.get("back", false))
	c.store()
	_restart(plan)


## Sets the route, and the way: out in the morning, or back in the evening.
func _send(c: Career, id: String, back: bool) -> void:
	c.route = id
	c.far_trips.clear()
	c.rongai_trips = 0
	c.trips += c.trips % 2
	if back:
		c.trips += 1
		if id == "rongai":
			c.rongai_trips = 1
		elif id != Route.FIRST:
			c.far_trips[id] = 1


func leave() -> void:
	Career.slot = Career.PATH
	Weather.force = -1
	PoliceStop.always = -1
	Story.test_now = 0
	_restart({})


func _restart(plan: Dictionary) -> void:
	var r := Restart.new()
	get_tree().root.add_child(r)
	r.run(main, plan)


## The game has been started again for this plan.
func arrive(plan: Dictionary) -> void:
	var kind: String = plan.get("kind", "")
	main.career.any_route = plan.has("route")
	if kind == "roam":
		main.career_ui.close()
		main.roam = Roam.new()
		main.roam.road = plan.get("route", Route.FIRST)
		main.roam.back = plan.get("back", false)
		main.roam.evening = plan.get("back", false)
		main._new_trip()
		main._on_start()
	elif kind != "":
		main.career.hustle = plan.get("hustle", "")
		main._on_work(kind)
	elif plan.has("about") and not plan.has("after") and not plan.has("city"):
		main.career_ui.open("work")          # what a scene shows on the menu is there, not in the lobby
	if plan.get("roads", -1) >= 0 and kind != "":
		main.jams.levels.fill(plan.roads)
		main.jams.back_level = mini(plan.roads, 1)
		main._fill_road()
	if plan.get("stage", 0) > 0 and kind != "" and kind != "conduct":
		Scenes.at(main, Route.STAGE_S[plan.stage], 0.0, Route.BAY_D)
	if plan.has("after"):
		plan.after.call(main)


# ---- Pages

func _draw_page() -> void:
	for box: Node in [_tabs, _list]:
		for n in box.get_children():
			box.remove_child(n)
			n.queue_free()
	var pages: Array[String] = ["Career", "Drive"]
	for s in _scenes:
		if not s.group in pages:
			pages.append(s.group)
	for p in pages:
		CareerUi.button(_tabs, p, func() -> void:
			page = p
			_scroll.scroll_vertical = 0
			_draw_page(), p == page, 21)
	_go.visible = page == "Drive"
	match page:
		"Career": _career()
		"Drive": _drive()
		_:
			for s in _scenes:
				if s.group == page:
					_line(s.name, s.about, "Go", go.bind(s))
	Help.grow(_list)


func _line(head: String, about: String, words: String, act: Callable) -> void:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := CareerUi.box(Color(1, 1, 1, 0.06), 8)
	st.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", st)
	_list.add_child(pc)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	CareerUi.text(v, head, 24, Color.WHITE)
	CareerUi.text(v, about, 20, CareerUi.SOFT, true)
	var b := CareerUi.button(h, words, act, true)
	b.custom_minimum_size.x = 120.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _career() -> void:
	CareerUi.text(_list, "You are in test play. Your real career waits untouched." if testing() else "Test play has its own career. Your real one stays as it is.", 21, CareerUi.GOOD, true)
	if testing():
		var c: Career = main.career
		CareerUi.text(_list, "Change this test career: %s, level %d, reputation %d" % [CareerUi.ksh(c.money), c.standing.level(), c.standing.rep], 22, Color.WHITE, true)
		var r := _row()
		_change(r, "+ KSh 10,000", func() -> void: c.money += 10000)
		_change(r, "+ KSh 100,000", func() -> void: c.money += 100000)
		_change(r, "Level up", func() -> void: c.standing.xp = Standing.xp_for(c.standing.level() + 1))
		_change(r, "Double XP, 10 min", func() -> void: c.story.boost.add(10))
		_change(r, "Reputation +10", func() -> void: c.standing._move(10))
		_change(r, "Reputation -10", func() -> void: c.standing._move(-10))
		_change(r, "Trust to buy", func() -> void: c.trust = Career.TRUST_NEEDED)
		if not c.active_car().is_empty():
			_change(r, "Wear out my car", func() -> void: c.active_car().wear = minf(100.0, c.active_car().wear + 30.0))
		_change(r, "No money", func() -> void: c.money = 0)
		if main.state == main.PAUSED and not main.conductor.visible and main._paused_from == main.DRIVING and main.roam == null and main.opening == null:
			_change(r, "End this trip now", func() -> void:
				close()
				main.help_ui.close()
				Scenes.finish(main))
	for id: String in Points.ALL:
		_line(Points.ALL[id][0], Points.ALL[id][1], "Start", go.bind({"point": id, "name": Points.ALL[id][0]}))


func _change(r: Node, words: String, act: Callable) -> void:
	CareerUi.button(r, words, func() -> void:
		act.call()
		main.career._done()
		if is_open():
			_draw_page(), false, 21)


func _row() -> HFlowContainer:
	var r := HFlowContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_constant_override("h_separation", 6)
	r.add_theme_constant_override("v_separation", 6)
	_list.add_child(r)
	return r


## One question of the Drive page, with its answers as buttons: [[words, value], ...].
func _pick(what: String, key: String, options: Array) -> void:
	CareerUi.text(_list, what, 21, CareerUi.SOFT)
	var r := _row()
	for o: Array in options:
		CareerUi.button(r, o[0], func() -> void:
			drive[key] = o[1]
			_draw_page(), typeof(drive[key]) == typeof(o[1]) and drive[key] == o[1], 21)


func _drive() -> void:
	_pick("What", "kind", [["Passengers", "drive"], ["Night shift", "night"], ["Free roam", "roam"]])
	_pick("City", "city", Route.CITIES.keys().map(func(id: String) -> Array: return [Route.CITIES[id][0], id]))
	var roads: Dictionary = Route.CITIES[drive.city][1]
	if not roads.has(drive.route):
		drive.route = Route.CITIES[drive.city][2]
	_pick("Route", "route", roads.keys().map(func(id: String) -> Array: return [roads[id].name, id]))
	_pick("Way and time of day", "back", [["Out, by day", false], ["Back, in the evening", true]])
	var names: Array = roads[drive.route].names.duplicate()
	if drive.back:
		names.reverse()
	_pick("Start at", "stage", range(4).map(func(i: int) -> Array: return [names[i], i]))
	_pick("Weather", "rain", [["As it comes", -1], ["Dry", 0], ["Rain", 1]])
	_pick("Traffic", "roads", [["As it comes", -1], ["Clear", 0], ["Slow", 1], ["Jammed", 2]])
	var cars: Array = [["The owner's matatu", ""]]
	for id: String in CarData.CARS:
		cars.append([CarData.CARS[id].name, id])
	_pick("Vehicle", "car", cars)
	_pick("Career", "point", Points.ALL.keys().slice(3).map(func(id: String) -> Array: return [Points.ALL[id][0], id]))
