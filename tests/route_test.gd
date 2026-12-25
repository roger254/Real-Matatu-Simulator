extends SceneTree
## Checks every route, both ways, with and without its back roads, then plays the choices:
## godot --headless --fixed-fps 60 --path . -s tests/route_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	if not cond:
		print("FAIL " + what)
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	for city: String in ["mombasa", "kisumu", "nairobi"]:
		Route.move_to(city)
		ok(Route.ALL.size() >= 3 and Route.ALL.has(Route.FIRST) and Standing.level_needed(Route.FIRST) == 1, city + " has roads and a place to start")
		for id: String in Route.ALL:
			for back in [false, true]:
				for turn in range(-1, 4):
					Route.use(id, back)
					if turn >= 0 and Route.new(back, id).back_road(turn).is_empty():
						continue
					_shape(Route.new(back, id, turn), "%s%s, back road %d" % [id, " to town" if back else "", turn])
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _shape(r: Route, what: String) -> void:
	ok(Route.STAGE_S.size() == 5, what + ": five stages")
	ok(Route.STAGE_S[0] == 60.0, what + ": starts at the first stage")
	var end := Route.START + Route.LAYOUT.size() * Route.TILE
	ok(end >= Route.STAGE_S[4] + 200.0, what + ": street goes on past the last stage (%d)" % end)
	ok(Route.LENGTH >= Route.STAGE_S[4] + 60.0 and Route.LENGTH < end - 100.0, what + ": length")
	for i in 5:
		ok(i == 0 or Route.STAGE_S[i] > Route.STAGE_S[i - 1] + 300.0, what + ": stages in order")
		ok(not Route.on_back(Route.STAGE_S[i] - 19.0) and not Route.on_back(Route.STAGE_S[i] + 19.0), what + ": stage %d is on the main road" % i)
		ok(not RoadSigns.near_crossing(Route.STAGE_S[i] - 18.0) and not RoadSigns.near_crossing(Route.STAGE_S[i] + 18.0), what + ": stage %d is clear of crossings" % i)
		ok(absf(r.slope_at(Route.STAGE_S[i])) < 0.045, what + ": stage %d is nearly flat" % i)
		if i < 4 and not r.back_road(i).is_empty() and r.detour < 0:
			ok(Route.turn_off(i) > Route.STAGE_S[i] + 17.0 and Route.turn_off(i) < Route.STAGE_S[i + 1] - 150.0, what + ": turning after stage %d" % i)
	for b in Route.BUMPS:
		ok(not Route.near_stage(b, 5.0) and not RoadSigns.near_crossing(b), what + ": bump at %d" % b)
	for x: float in Route.BRIDGES + [Route.POLICE_S]:
		ok(x < 0.0 or not Route.near_stage(x, 10.0), what + ": bridge or police at %d" % x)
	ok(Route.HIGHWAY[0] < Route.HIGHWAY[1], what + ": highway")
	for i in int(Route.LENGTH):
		var bend := absf(wrapf(r.yaw_at(i + 4.0) - r.yaw_at(i), -PI, PI)) / 4.0
		if bend > 1.0 / 100.0 or absf(r.slope_at(i)) > 0.1:
			ok(false, what + ": too sharp or steep at %d (radius %d, slope %.2f)" % [i, 1.0 / maxf(bend, 0.0001), r.slope_at(i)])
			break
		if i % 97 == 0 and absf(r.locate(r.point(i, -5.0), i + 6.0).x - i) > 0.3:
			ok(false, what + ": position lost at %d" % i)


func _play() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://route_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.route = "rongai"
	ok(c.route_now() == Route.FIRST, "a hired driver stays on the owner's route")
	c.trips = 10
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	c.pick_route("rongai")
	ok(c.route_now() == Route.FIRST, "the road to Rongai needs a level")
	c.standing.xp = Standing.xp_for(Route.ALL.rongai.level)
	c.pick_route("rongai")
	ok(c.route_now() == "rongai" and not c.way_back("rongai"), "an owner may drive to Rongai")
	main.career_ui.open()
	await frames(2)
	main.career_ui.work_pressed.emit("drive")
	await frames(3)
	ok(main.route.id == "rongai" and main.route.stage_name(4) == "Rongai", "the trip goes to Rongai")
	ok(main.hud._offer.visible, "the traffic report shows at the first stage")
	main.hud.turn_pressed.emit()
	main.player.s = Route.turn_off(0)
	main.player.d = Route.LANE_OUTER
	main.player.position = main.route.point(main.player.s, main.player.d)
	var waiting: int = main.trip.waiting[1].size()
	await frames(90)
	ok(main.state == 1 and main.route.detour == 0 and Route.on_back(main.player.s), "the turn leads onto the back road")
	ok(main.trip.waiting[1].size() == waiting and main.trip.waiting[1][0].node.position.distance_to(main.route.point(Route.STAGE_S[1], -13.0)) < 12.0, "people wait at the moved stage")
	ok(main.trip.riders.waiting[1][0].node.position.distance_to(main.route.point(Route.STAGE_S[1], -13.0)) < 22.0, "so do the people for other places")
	ok(not main.hud._offer.visible, "the report is gone")
	var fuel := c.trip_fuel(c.active_car())
	ok(fuel > c.fuel_cost(c.active_car()), "Rongai burns more fuel")
	c.finish_trip({"fares": 2000, "tips": 100, "fines": 0, "comfort": 90.0, "target": 0})
	ok(c.rongai_trips == 1 and c.way_back("rongai") and not c.way_back("kasarani"), "each route keeps its own direction")
	var again := Career.new(Career.test_path)
	again.load_save()
	ok(again.route == "rongai" and again.rongai_trips == 1, "the choice is saved")
	c.drive_car(-1)
	ok(c.route_now() == Route.FIRST, "Otis's shift runs to Kasarani")
