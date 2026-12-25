extends SceneTree
## The tester menu: godot --headless --fixed-fps 60 --path . -s tests/tester_test.gd
## Opens every career point and every scene in scripts/tester/, so a scene that breaks fails here.

const TESTER := "res://scripts/tester/"
const REAL := "user://tester_real.json"
const SLOT := "user://tester_real_tester.json"

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Waits until the game has been started again.
func arrived() -> void:
	var old := main.get_instance_id()
	for i in 60:
		await process_frame
		var now := root.get_node_or_null("Main")
		if now == null:
			for n in root.get_children():
				if "tester" in n and "career" in n:
					now = n
		if now and now.get_instance_id() != old:
			main = now
			break
	await frames(3)


func _button(words: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text == words and b.is_visible_in_tree():
			return b
	return null


## The real code is not written here. The test has one of its own.
func _code() -> void:
	var pad: GDScript = load(TESTER + "keypad.gd")
	ok(pad.lock.length() == 64 and pad.lock != pad.mix("1234") and pad.lock != pad.mix("0000"), "the lock is a hash, and not of an easy code")
	pad.lock = pad.mix("9071")
	ok(_button("Tester menu") == null, "the lobby has no tester button")
	main.help_ui.open()
	ok(_button("Tester menu") != null, "the settings have it")
	_button("Tester menu").pressed.emit()
	for k in "9070":
		_button(k).pressed.emit()
	ok(not main.tester.unlocked and not main.tester._root.visible and main.tester._keys.visible, "a wrong code opens nothing")
	main._back()
	ok(not main.tester.is_open() and main.help_ui.is_open(), "the back button closes the keys")
	ShopUi.try_out = true
	ok(main.shop.store == null, "there is no pretend shop before the code")
	_button("Tester menu").pressed.emit()
	for k in "9071":
		_button(k).pressed.emit()
	ok(main.tester.unlocked and main.tester._root.visible, "the right code opens the menu")
	ok(main.shop.store != null and Shop.pretend, "and the pretend shop")
	ShopUi.try_out = false
	main.tester.close()
	_button("Tester menu").pressed.emit()
	ok(main.tester._root.visible, "the code is asked only once")
	main.tester.close()
	main.help_ui.close()


func _initialize() -> void:
	Career.test_path = REAL
	Opening.in_tests = true
	for f: String in [REAL, SLOT, "user://tester_real_tester_trip.dat", "user://tester_real_trip.dat"]:
		DirAccess.remove_absolute(f)
	var real := Career.new()
	real.money = 777
	real.opened = true
	real.store()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	ok(main.tester != null and not main.tester.is_open(), "a tester version starts like any other")
	await _code()
	ok(main.career.money == 777, "the real career is open")
	main.tester.open()
	ok(main.tester.is_open(), "the tester menu opens")

	var points: Dictionary = load(TESTER + "points.gd").ALL
	for id: String in points:
		main.tester.go({"point": id, "name": id})
		await arrived()
		var c: Career = main.career
		ok(c.path == SLOT, "%s: plays in the tester career" % id)
		var right := true
		match id:
			"new": right = main.opening != null
			"conductor": right = main.opening == null and c.shifts == 0 and main.career_ui.visible
			"licence": right = c.money >= Career.LICENCE_COST and not c.licensed
			"driver": right = c.licensed and c.cars.is_empty() and c.standing.level() == 2
			"nearly": right = c.trust == Career.TRUST_NEEDED and c.cars.is_empty()
			"owner": right = c.cars.size() == 1 and c.cars[0].loan > 0 and c.standing.level() == 4
			"fleet": right = c.cars.size() == 4 and c.staff.size() >= 2 and c.standing.level() == 8
			"boss": right = Cities.why_not(c) == "" and FleetBoard.open(c) and not Ladder.manager(c).is_empty()
			"all": right = c.money == 2000000 and CarData.CARS.keys().all(func(k: String) -> bool: return c.cars.any(func(x: Dictionary) -> bool: return x.id == k))
		ok(right, "%s: starts where it should" % id)

	for route: String in Route.ALL:
		for back in [false, true]:
			main.tester.go({"kind": "drive", "point": "driver", "route": route, "back": back, "stage": 2, "rain": 1, "roads": 2})
			await arrived()
			ok(Route.current == route and main.is_evening() == back and absf(main.player.s - Route.STAGE_S[2]) < 8.0, "%s %s: starts at the third stage" % [route, "back" if back else "out"])
			ok(main.weather.raining and main.jams.levels[0] == 2, "%s: rain and jams as asked" % route)
	main.tester.go({"kind": "drive", "point": "driver", "city": "kisumu", "route": "awasi", "back": true, "stage": 1})
	await arrived()
	ok(Route.city == "kisumu" and Route.current == "awasi" and main.career.city == "kisumu", "a drive in another city")
	main.tester.page = "Drive"
	main.tester.drive.city = "mombasa"
	main.tester.open()
	ok(main.tester.drive.route == "mtwapa", "the Drive page offers that city's roads")
	main.tester.drive.city = "nairobi"
	main.tester.page = "Career"
	main.tester.go({"kind": "roam", "point": "owner", "route": "rongai"})
	await arrived()
	ok(main.roam != null and Route.current == "rongai", "free roam starts on the road asked for")

	var scenes: Array = load(TESTER + "scenes.gd").all()
	var began := Time.get_ticks_msec()
	for s: Dictionary in scenes:
		main.tester.go(s)
		await arrived()
		await frames(20)
		var kind: String = s.get("kind", "")
		if s.name == "A trip left waiting":
			ok(not TripSave.peek(main.career).is_empty(), "the stopped trip is waiting")
			kind = ""
		if s.group == "Driving tests":
			kind = "drive"
		var there: bool = main.career_ui.visible or main.garage.visible if kind == "" else not (main.career_ui.visible and main.state == main.MENU)
		ok(there and main.career.path == SLOT and Route.city == s.get("city", "nairobi"), "%s: %s" % [s.group, s.name])
	print("%d scenes in %.0f s" % [scenes.size(), (Time.get_ticks_msec() - began) / 1000.0])

	main.tester.leave()
	await arrived()
	ok(main.career.path == REAL and main.career.money == 777, "the real career is as it was left")
	ok(Weather.force == -1 and Story.test_now == 0, "and the weather and the date are real again")
	print("FAILED %d" % bad if bad else "all passed")
	quit(1 if bad else 0)
