extends SceneTree
## Nothing may stop the game or lose a trip: damaged trip files, calls at bad moments, and careless fingers.
## godot --headless --fixed-fps 60 --path . -s tests/steady_test.gd            ("-- 600 7" pokes at 600 scenes with seed 7)

const PATH := "user://steady_test.json"
const JUNK := [null, true, -5.0, -5, 7000000000000, INF, "x", [], {}, [null], {"x": null}]

var bad := 0
var main: Node
var rng := RandomNumberGenerator.new()


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	Career.test_path = PATH
	SafeFile.drop(PATH)
	load("res://scripts/tester/tester.gd").file = "user://steady_tester.json"
	SafeFile.drop("user://steady_test_trip.dat")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.opened = true
	c.stage = "driver"
	c.trips = 6
	c.store()
	main._menu()
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		await _trip_files()
		await _calls()
		await _once_broken()
	await _fingers(int(args[0]) if args.size() > 0 else 25, int(args[1]) if args.size() > 1 else 3)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _places(v: Variant, path: Array) -> Array:
	var out := []
	for k: Variant in v.keys() if v is Dictionary else range(mini(v.size(), 1)):
		out.append(path + [k])
		if v[k] is Dictionary or v[k] is Array:
			out.append_array(_places(v[k], path + [k]))
	return out


func _write(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(data)
	f.close()


func _trip_files() -> void:
	main._on_work("drive")
	await frames(2)
	var t: Trip = main.trip
	main.player.shove(Route.STAGE_S[1] + 60.0, Route.LANE_OUTER)
	t.next_stage = 2
	t.aboard.append({"dest": 3, "late": false, "paid": 60, "seat": 2})
	t.rules.caught.append({"id": "speed", "label": "Speeding", "fine": 500, "points": 1})
	t.rules._cameras[0] = true
	main._pause()
	main._second_pressed()
	var path := TripSave.path(main.career)
	var whole := TripSave.peek(main.career).duplicate(true)
	ok(not whole.is_empty() and TripSave.fits(main.career, whole), "a stopped trip can be read")
	for list: Array in [[whole, "due"], [whole, "aboard"], [whole, "waiting"], [whole, "extras"], [whole.rules, 0]]:
		list[0][list[1]] = Array(list[0][list[1]], TYPE_NIL, "", null)      # so that anything can be put in
	var turned_down := 0
	var played := 0
	for p: Array in _places(whole, []):
		for x: Variant in JUNK:
			var copy: Dictionary = whole.duplicate(true)
			var at: Variant = copy
			for k: Variant in p.slice(0, -1):
				at = at[k]
			at[p[-1]] = x
			SafeFile.drop(path)
			_write(path, copy)
			var got := TripSave.peek(main.career)
			if got.is_empty():
				turned_down += 1
			elif TripSave.fits(main.career, got) and typeof(x) != typeof(whole.get(p[0])) or p.size() > 1:
				# What gets through has to drive.
				played += 1
				main._on_work("resume")
				await frames(2)
				main._pause()
				main._second_pressed()
	ok(turned_down > 200 and played > 0, "%d damaged trips were turned down and %d could be driven" % [turned_down, played])
	SafeFile.drop(path)
	_write(path + ".old", whole)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(var_to_bytes(whole).slice(0, 90))
	f.close()
	ok(TripSave.peek(main.career).get("next_stage") == 2, "half a file falls back to the one before it")
	SafeFile.drop(path)


func _calls() -> void:
	main._on_work("drive")
	await frames(2)
	main.player.shove(Route.STAGE_S[1] + 22.0, Route.LANE_OUTER)
	main.trip.next_stage = 2
	TripSave.drop(main.career)
	main._take_back_road(1, "Juja Road")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(not TripSave.peek(main.career).is_empty(), "a call while the road changes saves the trip")
	await create_timer(3.0).timeout
	ok(main.state == main.PAUSED and main.menu.is_open() and main.route.detour == 1, "and the game waits on the new road")
	main._panel_pressed()
	main.places.breakdown.fail("tyre")
	main.player.speed = 0.0
	main.places.breakdown._fix()
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.state == main.PAUSED, "the back button does not drive off during a repair")
	main.places.breakdown._game.done.emit(0, 5.0)
	await frames(2)
	ok(main.state == main.DRIVING, "after the repair the trip goes on")
	main._pause()
	main._second_pressed()


## Two things that careless fingers once broke.
func _once_broken() -> void:
	ok(main.career.active_car().is_empty(), "a hired driver has no car")
	main.places.tests.start(0)
	await frames(5)
	ok(main.career.roam_fuel(500.0) == 0 and main.places.tests.running == 0, "and can still take a driving test")
	main._pause()
	main._go_home()
	main._panel_pressed()
	main.career.finish_roam(Roam.new())
	var h := HiddenCars.new()
	root.add_child(h)
	var r := Route.new(false, Route.FIRST)
	h.setup(r, 99, [])
	h.setup(r, 99, [])      # the road is often built twice in one frame
	var id: String = h.placed.keys()[0]
	var got := []
	h.car_found.connect(func(x: String) -> void: got.append(x))
	main.player.s = h.placed[id]
	main.player.d = -6.0
	main.player.speed = 0.0
	h.step(1.0, main.player)
	ok(got == [id], "a hidden car can be claimed after the road was built again")
	h.free()
	main._new_trip()
	main._menu()


func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = down
		root.push_input(e, true)
		var m := InputEventMouseButton.new()
		m.position = at
		m.global_position = at
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = down
		root.push_input(m, true)
		await physics_frame


## Opens scenes one after another and presses anything, with calls and the back button in between.
func _fingers(scenes: int, start: int) -> void:
	rng.seed = start
	seed(start)
	var all: Array = load("res://scripts/tester/scenes.gd").all()
	for n in scenes:
		var s: Dictionary = all[rng.randi() % all.size()]
		var old := main.get_instance_id()
		main.tester.go(s)
		while not is_instance_valid(main) or main.get_instance_id() == old:
			await process_frame
			for x in root.get_children():
				if "tester" in x and x.is_inside_tree():
					main = x
		await frames(3)
		if OS.get_cmdline_user_args().size() > 0:
			print("     %d %s" % [n, s.name])
		main.tester._open.disabled = true       # it would start another game
		for i in 30:
			for b: Button in main.menu._box.find_children("*", "Button", true, false):
				if b.name in ["Close the game", "Tester menu"]:
					b.disabled = true      # these would end the test
			var what := rng.randf()
			if what < 0.6:
				var buttons := root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled)
				var at := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720))
				if not buttons.is_empty() and rng.randf() < 0.8:
					at = buttons[rng.randi() % buttons.size()].get_global_rect().get_center()
				await _tap(at)
			elif what < 0.68:
				main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			elif what < 0.74 and main.state != main.MENU:
				main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			elif main.state == main.DRIVING:
				main.player.speed = rng.randf_range(0.0, 20.0)
				if rng.randf() < 0.3:
					main.player.shove(main.player.s + rng.randf_range(5.0, 120.0), rng.randf_range(-9.0, -1.0))
			await frames(rng.randi_range(1, 20))
	ok(main.is_inside_tree(), "%d scenes survived careless fingers" % scenes)
