extends SceneTree
## Plays the career in the real game: godot --headless --fixed-fps 60 -s tests/play_test.gd -- [conduct|cabin|offences|own|rain]

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	PoliceStop.always = 0
	Career.test_path = "user://play_%s.json" % part
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	main.ready.connect(func() -> void: Help.fares = "hard")      # so that mistakes can be made
	root.add_child(main)
	await frames(5)
	await call("_" + part)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _conduct() -> void:
	ok(main.career_ui.visible, "starts on the career screen")
	main._on_work("conduct")
	ok(main.state == 4, "shift starts")
	var g: ConductorGame = main.conductor
	var n := 0
	while main.state == 4 and n < 60 * 240:
		await frames(20)
		n += 20
		if main.state != 4:
			break
		if not g.question.is_empty():
			g.choose(g.question.answer)
		elif not g.queue.is_empty() and n % 180 == 0:
			g.add_note(g.queue[0].given - g.queue[0].fare)
			g.give()
	print("     %d of %d right, %d s, pay %d" % [g.right, g.asked, n / 60, main.career.money])
	ok(main.state == 3 and g.asked >= 8 and g.right == g.asked, "a careful conductor gets everything right")
	ok(main.career.money >= 280 and main.career.shifts == 1, "the shift is paid")
	main.hud._panel_box.get_child(-1).pressed.emit()
	ok(main.career_ui.visible and main.state == 0, "back on the career screen")
	main.career.money = 1600
	main.career_ui.start_quiz()
	for i in 5:
		main.career_ui.answer(main.career_ui._quiz[0][1][0])
	ok(main.career.licensed and main.career.money == 0, "passing the test gives the licence")


func _cabin() -> void:
	main._on_work("conduct")
	var g: ConductorGame = main.conductor
	ok(g.inside() and not main.player._body.visible, "a shift starts inside the matatu")
	while main.trip.aboard.size() < 9:
		await frames(10)
	ok(g.cabin._riders.size() == 9 and g.tags.size() == 9, "everyone aboard has a seat and a tag")
	g.question = {}
	var who: Dictionary = g.queue[4]
	g.serve(who.seat)
	ok(g.queue[0].seat == who.seat and g.queue.size() == 9, "tapping a passenger serves them next")
	var due: int = who.given - who.fare
	g.add_note(due - 10)
	g.give()
	ok(g.status(who.seat) == "owed" and g.right == 0 and g.asked == 1, "short change leaves them owed")
	g.serve(who.seat)
	ok(g.queue[0].given == 10, "for what was missing")
	g.add_note(10)
	g.give()
	ok(g.status(who.seat) == "paid" and g.asked == 1 and g.right == 0, "and paid once settled")
	var first: Dictionary = main.trip.aboard[0]
	main.trip._drop(first, main.player)
	ok(not g.cabin._riders.has(first.seat) and g.asked == 2 and g.queue.size() == 7, "getting off unpaid counts against you")
	var e := InputEventScreenTouch.new()
	e.pressed = true
	await frames(3)
	var last: int = g.queue[-1].seat
	e.position = g.tags[last].get_global_rect().get_center() + Vector2(0, 50)
	g._unhandled_input(e)
	ok(g.queue[0].seat == last, "a tap on the person works too")
	g.look_outside(true)
	await frames(2)
	ok(main.player._body.visible and main.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "looking outside brings the street view back")
	g.look_outside(false)
	await frames(2)
	main._pause()
	await frames(2)
	ok(g.inside() and not g.visible, "a pause keeps the inside view behind the menu")
	main.menu.carry_on()
	await frames(2)
	ok(g.inside(), "still inside after a pause")
	main._end_shift()
	await frames(3)
	ok(main.player._body.visible and not is_instance_valid(g.cabin) and main.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "the shift ends outside")


func put(s: float, d: float, kmh: float) -> void:
	main.player.s = s
	main.player.d = d
	main.player.position = main.route.point(s, d)
	main.player.yaw = main.route.yaw_at(s)
	main.player.speed = kmh / 3.6
	main.rules._last_s = s
	for c in main.traffic.cars:
		c.s = s - 85.0


func ids() -> Array:
	return main.rules.caught.map(func(o: Dictionary) -> String: return o.id)


func _offences() -> void:
	PoliceStop.always = -1
	main.career.licensed = true
	main._on_work("drive")
	await frames(30)
	for i in Route.STAGE_S.size() - 1:
		main.rules._cameras[i] = true
	main.world.signs.time = 20.0
	put(195.0, -6.2, 40.0)
	await frames(90)
	ok("red" in ids(), "a red light is an offence")
	PoliceStop.always = 0         # their own checks come by chance
	main.world.signs.time = 1.0
	put(2050.0, -6.2, 40.0)
	main.world.signs.time = fposmod(-22.0, 26.0) + 1.0
	var before := ids().size()
	await frames(60)
	ok(ids().size() == before, "a green light is not")
	PoliceStop.always = -1
	put(400.0, -10.6, 30.0)
	main.player.locked = true
	main.rules.caught.clear()
	Route.POTHOLES.clear()
	main.trip.hailers.clear()      # one waving near here would excuse pulling over
	for i in 110:
		put(400.0, -10.6, 30.0)
		await frames(1)
	ok(ids().is_empty() and main.hud._msg.text.contains("back on the road"), "leaving the road brings a warning first")
	for i in 240:
		put(400.0, -10.6, 30.0)
		await frames(1)
	ok(ids() == ["pavement"], "staying there is one offence")
	main.rules.caught.clear()
	put(700.0, -6.2, 0.0)
	await frames(60 * 16)
	ok(ids() == ["obstruct"], "parking in the lane blocks the road %s" % [ids()])
	main.rules.caught.clear()
	main.player.locked = false
	for i in 20:
		main.trip.aboard.append({"dest": 4, "late": false})
	main.rules._police_done = false
	main.police.begin(true)
	put(1320.0, -6.2, 97.0)
	await frames(30)
	print("     ", ids(), " fines ", main.rules.fines())
	ok("overload" in ids() and "speed_16" in ids(), "the police see speed and overloading")
	main.trip.aboard.resize(14)
	main.trip.waiting[2] = main.trip.waiting[3].duplicate()
	put(1090.0, -10.1, 0.0)
	main.player.locked = true
	await frames(20)
	ok(main.trip.can_squeeze(), "a full matatu can still squeeze people in")
	main.hud.squeeze_pressed.emit()
	ok(main.trip.aboard.size() >= 14, "and the button does it (%d)" % main.trip.aboard.size())
	main.trip.aboard.resize(3)
	main.trip.hailers.clear()      # one placed by chance near here would pay too
	main.trip.hailers.append({"node": Vehicles.person(main.trip.rng), "s": 900.0, "dest": 3, "wait": 0.0})
	main.trip.add_child(main.trip.hailers[-1].node)
	put(900.0, -9.5, 0.0)
	var was: int = main.trip.fares
	await frames(80)
	ok(main.trip.fares == was + 80, "someone waving between stages pays to get in")


func _hit(kmh: float) -> void:
	var hole: Vector3 = Route.POTHOLES[1]
	main.weather._rest = 0.0
	put(hole.x - 1.0, hole.y - main.player.track, kmh)
	main.player._last_s = hole.x - 1.0
	await frames(30)


func _rain() -> void:
	var c: Career = main.career
	c.licensed = true
	c.trust = 5
	c.money = 60000
	c.buy_car(CarData.FIRST, false)
	Weather.force = 0
	main._on_work("drive")
	await frames(3)
	var grip: float = main.player.grip
	var fast: float = main.player.top_speed
	var due: float = main.trip.due[4]
	await _hit(60.0)
	ok(not main.weather.visible and main.weather.damage == 0.0 and main.trip.knocks > 0, "a dry pothole only shakes the passengers")
	Weather.force = 1
	main._menu()
	main._on_work("drive")
	await frames(3)
	ok(main.weather.visible and main.player.grip < grip and main.trip.due[4] > due, "rain takes grip and gives more time")
	ok(main.weather._water != null and not main.sun.visible, "the holes fill up and the sun is gone")
	await _hit(26.0)
	ok(main.weather.damage == 0.0, "slow driving is safe")
	await _hit(42.0)
	var first: float = main.weather.damage
	ok(first > 2.0 and first < 6.0 and not main.weather.bent, "a pothole in the rain damages the car (%.1f)" % first)
	await _hit(60.0)
	ok(main.weather.bent and main.player.top_speed < fast, "a hard hit bends a wheel")
	for i in 8:
		await _hit(60.0)
	ok(main.weather.damage <= 20.01, "one trip can only do so much harm (%.1f)" % main.weather.damage)
	var water: Node = main.weather._water
	main.state = 1
	main._take_back_road(1, "Juja Road")
	await frames(90)
	ok(main.weather._water != water and main.weather._route == main.route, "a back road gets its own puddles")
	var wear: float = c.cars[0].wear
	c.repairs = 1
	var cost := c.repair_cost(c.cars[0])
	main.trip._finish()
	ok(c.cars[0].wear > wear + 20.0 and c.repair_cost(c.cars[0]) > cost + 1000, "the car needs a repair")
	print("     repair was %d, now %d" % [cost, c.repair_cost(c.cars[0])])
	c.drive_car(-1)
	main.hud._panel_box.get_child(-1).pressed.emit()
	ok(is_equal_approx(main.player.top_speed, Player.TOP_SPEED), "the next trip starts with straight wheels")
	var bill: Array = c.finish_trip({"fares": 1400, "tips": 0, "fines": 0, "comfort": 80.0, "target": 1200, "damage": 10.0}).bill
	ok(bill.any(func(b: Array) -> bool: return b[0] == "Pothole damage" and b[1] == -150), "a hired driver pays a share")
	Weather.force = -1
	var wet := 0
	for i in 400:
		wet += int(Weather.rolls_rain(i + 2, 6))
	ok(wet > 100 and wet < 180 and not Weather.rolls_rain(0, 0), "about a third of trips are wet (%d of 400), never the first" % wet)


func _own() -> void:
	var c: Career = main.career
	c.licensed = true
	c.trust = 5
	c.money = 60000
	c.buy_car(CarData.FIRST, true)
	c.upgrade(c.cars[0].uid, "engine")
	c.upgrade(c.cars[0].uid, "sound")
	c.paint(c.cars[0].uid, "blue")
	c.rename(c.cars[0].uid, "Baraka")
	for t: String in ["work", "garage", "buy", "staff", "property", "record"]:
		main.career_ui.open(t)
		await frames(2)
	ok(main.career_ui._list.get_child_count() > 0, "every page opens")
	main._on_work("drive")
	await frames(2)
	ok(main.player.accel > 4.2 and main.trip.target == 0, "your own matatu has its upgrades and no target")
	ok(main.player._body.get_node("name").text == "Baraka", "its name is on the back")
	var auto := AutoDriver.new()
	auto.npc = true
	auto.main = main
	main.add_child(auto)
	main._auto = auto
	var n := 0
	while main.state == 1 and n < 60 * 400:
		await frames(60)
		n += 60
	print("     on time at %d of 4, due %s, took %d" % [main.trip.stages_on_time, main.trip.due, main.trip.time])
	ok(main.trip.stages_on_time >= 3 and main.trip.punctual >= 75, "a careful driver without jams is on time and paid for it")
	var before: int = c.trips
	ok(main.state == 3 and before == 1, "a whole trip in your own matatu finishes")
	ok(c.cars[0].loan < 15000 and c.cars[0].wear > 25.0, "the loan and the wear are counted")
	print("     fares %d, money %d, offences %s" % [main.trip.fares, c.money, ids()])
	ok(ids().is_empty(), "a careful driver gets no fines")
