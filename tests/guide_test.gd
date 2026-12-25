extends SceneTree
## Destinations: the places, the way to them, guidance on the road and what you can do on arrival.
## With a screen and "-- DIR" it also takes pictures.

var main: Node
var bad := 0
var dir := ""


func ok(right: bool, what: String) -> void:
	print("ok   " if right else "FAIL ", what)
	if not right:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func snap(name: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func jump(s: float, d := Route.LANE_OUTER) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.position = main.route.point(s, d)
	main.player.yaw = main.route.yaw_at(s)


func spot(id: String) -> Dictionary:
	for x in Guide.spots(main.career):
		if x.id == id:
			return x
	return {}


func stage_at(name: String) -> float:
	for i in Route.STAGE_S.size():
		if main.route.stage_name(i) == name:
			return Route.STAGE_S[i]
	return -1.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		dir = args[0]
		DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()


func _run() -> void:
	Career.test_path = "user://guide_test.json"
	SafeFile.drop(Career.test_path)
	SafeFile.drop("user://guide_test_trip.dat")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	var c: Career = main.career
	var guide: Guide = main.places.guide
	c.opened = true
	c.licensed = true
	c.trips = 10
	c.trust = 9
	c.money = 400000
	c.standing.xp = Standing.xp_for(9)
	c.buy_car(CarData.FIRST, false)
	c.home = 1
	c.garages = ["lockup"]
	c.property = ["car_wash"]
	main.career_ui.open()

	for city: String in Route.CITIES:
		if city == c.city:
			for id: String in Route.ALL:
				ok(range(Route.ALL[id].names.size()).any(func(i: int) -> bool: return RepairShop.at_stage(id, i)), id + " has a repair garage")
	var ids := Guide.spots(c).map(func(x: Dictionary) -> String: return x.id)
	ok("home" in ids and "garage:lockup" in ids and "property:car_wash" in ids and "yard" in ids, "home, garage, property and the yard are places")

	# Finding the way.
	var r := MapData.road("kasarani")
	var w := Guide.find("kasarani", 700.0, 1, "Allsops")
	ok(not w.turn and w.legs.size() == 1 and is_equal_approx(w.metres, r.stage_s[2] - 700.0), "a stage ahead is straight on")
	w = Guide.find("kasarani", 700.0, 1, "City Centre")
	ok(w.turn and is_equal_approx(w.metres, 700.0 - r.stage_s[0]), "a stage behind needs a turn round")
	w = Guide.find("kasarani", 700.0, -1, "Magadi")
	ok(not w.turn and w.legs.map(func(l: Dictionary) -> String: return l.road) == ["kasarani", "rongai", "magadi"], "Magadi is three roads away")
	ok(Guide.find("kasarani", 700.0, 1, "Nowhere").is_empty(), "no way to a place that is not there")

	# From the menu.
	main.area.tab = "go"
	main.area.open()
	await frames(3)
	var canvas: AreaMap.MapCanvas = main.area._canvas
	canvas._tap(canvas._to_screen(MapData.road("limuru").stages[-1]))
	ok(guide.to.get("stage", "") == "Limuru" and not guide.way.has("no"), "tapping a stage sets it as the destination")
	await snap("g1_menu")
	main.area.close()
	c.store()
	var again := Career.new(c.path)
	again.load_save()
	ok(again.roadside.get("guide") == "stage:Limuru", "the destination is saved")

	# Free roam.
	main.area.go_to(spot("fuel:Kiserian"))
	main.career_ui.work_pressed.emit("roam")
	await frames(20)
	ok(main.roam != null and main.route.id == "rongai" and not guide.way.turn, "free roam starts on the road the map shows")
	main.roam.take({"road": "kasarani", "back": false})
	main._next_road("Kasarani")
	while main.state != main.DRIVING:
		await process_frame
	await frames(12)
	ok(guide.way.turn, "on the wrong road it first says to turn round")
	ok(guide.pick(Roam.ways(main.route)) == Roam.ways(main.route).size() - 1, "and picks that at the end of the road")
	main._turn_round()
	while main.state != main.DRIVING:
		await process_frame
	await frames(12)
	ok(guide._label.text.contains("km") and guide.until() > 0.0, "the distance and the blue line are shown")
	jump(Route.STAGE_S[-1] - 120.0)
	await frames(15)
	ok(guide.advice().contains("City Centre") and guide.advice().contains("Langata Road"), "it says which road to take")
	jump(Route.STAGE_S[-1] - 40.0)
	await frames(15)
	var ways := Roam.ways(main.route)
	ok(main._choice >= 0 and ways[main._choice].road == "rongai", "the right road is chosen for you at the end")
	await snap("g2_ways")
	jump(Route.STAGE_S[-1] + 25.0)
	await frames(4)
	while main.state != main.DRIVING:
		await process_frame
	ok(main.route.id == "rongai", "and taken")
	c.cars[0].wear = 40.0
	main.places.guide.go(spot("repair:Langata"))
	jump(stage_at("Langata") - 200.0)
	await frames(15)
	ok(absf(guide.way.metres - 200.0) < 2.0, "the distance left is right")
	await snap("g3_near")
	jump(stage_at("Langata"), Route.BAY_D)
	await frames(15)
	ok(guide.to.is_empty() and guide.arrived.get("kind") == "repair", "stopping there is arriving")
	await snap("g4_repair")
	var money := c.money
	main.places.repair.offer().act.call(0)
	ok(c.cars[0].wear == 0.0 and c.money < money, "the garage repairs the car")
	ok(main.places.repair.offer().is_empty(), "and has nothing more to do")

	# The map from the pause menu.
	main._pause()
	main._open_map("go")
	ok(main.area.is_open() and main.area.tab == "go", "the map opens while paused")
	await frames(3)
	await snap("g5_paused")
	main.area.close()
	ok(main.state == main.DRIVING, "closing it goes on driving")

	# Property and the yard.
	c.waiting_money = 700
	main.places.guide.go(spot("property:car_wash"))
	var ask: Dictionary = main.places.yours.ask(spot("property:car_wash"))
	money = c.money
	ask.act.call(0)
	ok(c.waiting_money == 0 and c.money == money + 700, "rent is collected at your property")
	main.places.yours.ask(spot("yard")).act.call(0)
	await frames(2)
	main._panel_pressed()
	await frames(3)
	ok(main.career_ui.visible and main.career_ui.tab == "buy", "the yard ends the drive on the Buy page")

	# With passengers.
	guide.clear()
	c.pick_route("kasarani")
	main.career_ui.work_pressed.emit("drive")
	await frames(10)
	var names: Array = Route.ALL[main.route.id].names
	ok(guide.plan(spot("stage:Magadi")).has("no"), "a working trip can't go to another road")
	jump(Route.STAGE_S[1] - 60.0)
	main.trip.next_stage = 1
	await frames(3)
	ok(guide.plan(spot("stage:" + main.route.stage_name(0))).has("no"), "or back")
	ok(not guide.plan(spot("stage:" + main.route.stage_name(3))).has("no"), "but can stop further on")
	var fix := guide.nearest("repair")
	ok(fix.stage == names[names.size() / 2], "the nearest repair is on this road")
	c.cars[0].wear = 30.0
	guide.go(fix)
	main.trip.next_stage = 2
	main.trip.at_stage = 2
	jump(stage_at(fix.stage), Route.BAY_D)
	main.player.kmh()
	var clock: float = main.trip.time
	var q: Dictionary = main.places.repair.offer()
	ok(not q.is_empty(), "the garage works with passengers on board")
	if not q.is_empty():
		q.act.call(0)
		ok(is_equal_approx(main.trip.time, clock + RepairShop.TAKES), "and takes some of the trip's time")
	main._open_map("go")
	await frames(3)
	await snap("g6_trip")
	main.area.close()
	print("%d wrong" % bad)
	quit(1 if bad else 0)
