extends SceneTree
## Checks breakdowns, helping others, racing your best trip and the driving tests:
## godot --headless --fixed-fps 60 --path . -s tests/roadside_test.gd        (with a screen and "-- DIR" it takes pictures, and "-- DIR tests" runs one part)

var bad := 0
var main: Node
var hub: Places
var dir := ""
var only := ""               # one part, so that parts can run side by side


func _best_file() -> String:
	return Career.test_path.get_basename() + "_best.json"


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir == "":
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func jump(s: float, d := Route.LANE_OUTER) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.yaw = main.route.yaw_at(s)
	main.player.position = main.route.point(s, d)


func tap(at: Vector2, down := true) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = down
	hub.breakdown._game._on_input(e)


func drive() -> void:
	main.career_ui.work_pressed.emit("drive")
	await frames(2)
	hub.breakdown._at = -1.0
	hub.help.kind = ""


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1:
		only = OS.get_cmdline_user_args()[1]
	PoliceStop.always = 0
	Career.test_path = "user://roadside_test%s.json" % only
	for f: String in [Career.test_path, _best_file()]:
		DirAccess.remove_absolute(f)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	hub = main.places
	var c: Career = main.career
	c.licensed = true
	c.trips = 10
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	await drive()
	await frames(3)
	ok(not hub.card.visible, "nothing to ask on a quiet road")
	var parts := {"breakdowns": _breakdowns, "help": _help, "best": _best, "tests": _tests}
	for part: String in parts:
		if only == "" or only == part:
			await parts[part].call(c)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _breakdowns(c: Career) -> void:
	ok(Breakdowns.chance(30.0) == 0.0 and Breakdowns.chance(100.0) > 0.5, "only worn cars break down")
	await drive()
	jump(330.0)
	await frames(2)
	for what: String in Breakdowns.WORDS:
		hub.breakdown.fail(what)
		await frames(3)
		ok(hub.card.visible, what + ": the card asks")
		if what == "tyre":
			main.player.speed = 12.0
			for i in 90:
				hub.breakdown.step(1.0 / 60.0)
			ok(main.player.speed <= Breakdowns.CRAWL + 0.01, "a broken car only crawls")
			main.player.speed = 0.0
			await frames(2)
		var late: float = main.trip.time
		hub.card.press(0)
		await frames(3)
		var g: RepairGame = hub.breakdown._game
		ok(main.state == 2 and is_instance_valid(g), what + ": the repair opens")
		if what == "engine":
			tap(Vector2.ZERO)
			await create_timer(1.0).timeout
			await snap("r_engine")
			g.water = 0.95
			tap(Vector2.ZERO, false)
			ok(g.mistakes == 1 and g.water < 0.5, "too much water is a mistake")
			tap(Vector2.ZERO)
			g.water = 0.8
			tap(Vector2.ZERO, false)
		elif what == "tyre":
			tap(g.nut_at(3))
			ok(g.mistakes == 1, "the wrong nut is a mistake")
			for i in 10:
				if i == 7:
					await snap("r_tyre")
				tap(g.nut_at(RepairGame.NUTS[i % 5]))
		else:
			for i in 3:
				var n := 0
				while absf(g.wire() - g.mark()) > 0.1 and n < 2000:
					await process_frame
					n += 1
				if i == 2:
					await snap("r_exhaust")
				tap(Vector2.ZERO)
		await create_timer(0.8).timeout
		await frames(2)
		ok(main.state == 1 and hub.breakdown.broken == "" and main.trip.time > late, what + ": fixed, and the time counts")
	hub.breakdown.fail("tyre")
	hub.help.favours = 1
	await frames(2)
	hub.card.press(1)
	ok(hub.breakdown.broken == "" and hub.help.favours == 0, "a crew you helped fixes it")
	hub.breakdown.fail("tyre")
	var money := c.money
	await frames(2)
	hub.card.press(1)
	ok(c.money == money - Breakdowns.MECHANIC, "a mechanic wants money")


func _help(c: Career) -> void:
	var rep := c.standing.rep
	for what: String in RoadHelp.ASKS:
		hub.help._find_place()
		ok(hub.help._s > 0.0, "a place to stand")
		hub.help._strand(what)
		main.trip.next_stage = 2
		main.trip.aboard.clear()
		jump(hub.help._s - 16.0)
		await frames(3)
		await snap("h_" + what)
		jump(hub.help._s + 9.0, -9.0)
		await frames(3)
		ok(hub.card.visible, what + ": they ask")
		var had: int = hub.help.favours
		var riding: int = main.trip.aboard.size()
		hub.card.press(0)
		if what == "tow":
			await frames(3)
			jump(Route.STAGE_S[2] - 60.0)
			main.player.speed = 15.0
			await frames(20)
			ok(main.player.speed <= RoadHelp.TOW_SPEED, "towing is slow")
			await snap("h_towing")
			jump(Route.STAGE_S[2] - 10.0)
			await frames(3)
		elif what == "crew":
			ok(main.trip.aboard.size() == riding + 2, "the crew gets in")
		ok(hub.help.favours == had + 1, what + ": they owe you one")
	ok(c.standing.rep == rep + 3, "people hear about it")
	var r := {"extra": []}
	hub.help.finish(r)
	ok(r.extra == [["Towing", 200]], "towing pays")
	main.trip._finish()
	main._panel_pressed()
	await frames(2)


func _best(c: Career) -> void:
	hub.best.points.clear()
	hub.best._paths.clear()
	c.rongai_trips = 0
	c.trips = 10
	await drive()
	ok(hub.best._car == null, "no copy before there is a best trip")
	var way := hub.best._key
	main.trip.time = 0.0
	for i in 160:
		main.trip.time = i * 0.5
		main.player.s = 60.0 + i * 4.0
		hub.best.step(0.0)
	main.trip.time = 80.0
	main.trip._finish()
	ok(hub.best.points.has(way) and FileAccess.file_exists(_best_file()), "the first trip is the one to beat")
	main._panel_pressed()
	c.trips = 10
	await drive()
	ok(hub.best._car != null, "its copy drives along")
	main.trip.time = 30.0
	jump(270.0)
	await frames(3)
	ok(absf(hub.best.at(30.0).x - 300.0) < 1.0 and hub.best._label.text.contains("behind"), "where it was at that time: " + hub.best._label.text)
	main.trip.time = 28.2
	await frames(2)
	await snap("b_copy")
	var top: int = hub.best.points[way]
	main.trip.time = 900.0
	main.trip._finish()
	ok(hub.best.points[way] == top, "a worse trip changes nothing")
	ok(BestTrip.score({"comfort": 95.0, "time": 260.0, "offences": [], "knocks": 0}) > BestTrip.score({"comfort": 60.0, "time": 200.0, "offences": [{}], "knocks": 3}), "smooth and legal beats fast")
	main._panel_pressed()
	await frames(2)
	c.trips = 10
	await drive()
	main.trip.time = 60.0
	hub.best._now.clear()
	hub.best.step(0.0)
	ok(hub.best._now.is_empty(), "a trip carried on later is not recorded")
	hub.breakdown._at = 100.0
	jump(400.0)
	hub.breakdown.step(0.0)
	ok(hub.breakdown.broken == "", "and does not break down for a place long past")
	main.roam = Roam.new()
	main._new_trip()
	ok(hub.best._label.text == "" and hub.best._key == "", "free roam is not compared")
	main.roam = null
	main._new_trip()
	main._menu()
	var again := BestTrip.new()
	again.hub = hub
	again.restore(JSON.parse_string(JSON.stringify(hub.best.save())))
	again.setup()
	ok(again._paths.has(way) and again._paths[way].size() == hub.best._paths[way].size() and absf(again._paths[way][99][0] - hub.best._paths[way][99][0]) < 0.01, "the best trip is saved")


func _tests(c: Career) -> void:
	main.area.open()
	main.area.show_tab("tests")
	await frames(3)
	await snap("t_page")
	main.area.close()
	var money := c.money
	for i in SkillTests.TESTS.size():
		var t := hub.tests
		t.start(i)
		await frames(5)
		ok(main.state == 1 and t.touches == 0 and not t.inside() and hub.card.visible, "%s starts clear" % SkillTests.TESTS[i][0])
		if i > 1:
			await snap("t_%d" % i)
		t._fast = true
		jump(t._goal.get_center().x, t._goal.get_center().y)
		t._before = Vector3(main.player.s, main.player.d, main.player.yaw)
		await frames(3)
		if i in [0, 5]:
			await snap("t_in%d" % i)
		ok(t.inside() and t.touches == 0, "%s can be done" % SkillTests.TESTS[i][0])
		await frames(60)
		ok(main.state == 3 and t.stars.get(i) == 3 and t.running == -1, "and gives three stars")
		if i == 0:
			await snap("t_result")
		main._panel_pressed()
		await frames(2)
		ok(main.state == 0 and main.roam == null, "back in the menu")
	ok(c.money == money + 18 * SkillTests.PRIZE, "stars pay once")
	# Driven for real: touching a parked matatu counts, and does not let you through.
	hub.tests.start(5)
	await frames(2)
	jump(Route.STAGE_S[3] - 16.0, Route.BAY_D)
	hub.tests._before = Vector3(main.player.s, main.player.d, main.player.yaw)
	main.player.speed = 6.0
	await frames(120)
	ok(hub.tests.touches == 1 and main.player.s < Route.STAGE_S[3] - 4.0, "touching counts")
	main._pause()
	main._go_home()
	ok(main.state == 3 and main.roam == null and c.money == money + 18 * SkillTests.PRIZE, "giving up costs nothing")
	main._panel_pressed()
	await drive()
	ok(main.trip.rules != null and not main.traffic.cars.is_empty(), "the next trip is a normal one")
