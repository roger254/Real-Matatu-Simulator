extends SceneTree
## Free roam: turning round, going from road to road, back roads and paying for the drive.
## With a folder after "--" it also saves pictures there.

var bad := 0
var main: Node
var dir := ""


func ok(good: bool, what: String) -> void:
	if not good:
		bad += 1
		print("FAIL " + what)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir != "":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	MapData.roads()
	_turns()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


## Turning round twice brings you back to the same place, and the map agrees on where that is.
func _turns() -> void:
	for id: String in Route.ALL:
		for back in [false, true]:
			for side in range(-1, Route.ALL[id].stages.size() - 1):
				var r := Route.new(back, id)
				if side >= 0 and r.back_road(side).is_empty():
					continue
				r = Route.new(back, id, side)
				var from := Route.STAGE_S[0]
				var to := Route.STAGE_S[-1]
				for i in 12:
					var s := lerpf(from, to, (i + 0.5) / 12.0)
					r = Route.new(back, id, side)
					var was := MapData.place(r, s)
					var on := Route.on_back(s)
					var roam := Roam.new()
					roam.turn_round(r, s)
					var other := Route.new(roam.back, roam.road, roam.side)
					var what := "%s %s %d at %d" % [id, back, side, s]
					ok(Route.on_back(roam.at) == on, what + ": stays on the same road")
					ok(MapData.place(other, roam.at).distance_to(was) < 40.0, what + ": turning round moves the car %d m" % MapData.place(other, roam.at).distance_to(was))


func go(s: float) -> void:
	main.player.s = s
	main.player.d = Route.LANE_INNER if Route.on_back(s) else Route.LANE_OUTER
	main.player.position = main.route.point(s, main.player.d)
	main.player.yaw = main.route.yaw_at(s)


func _play() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://roam_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.trips = 10
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	c.money = 5000
	var trips := c.trips
	var days: int = c.standing.days
	main.career_ui.open()
	await frames(2)
	await snap("r0_menu")
	main._on_work("roam")
	await frames(3)
	ok(main.state == 1 and main.trip.free_drive and main.trip.waiting[0].is_empty(), "a free drive with nobody waiting")
	ok(main.hud._pads["round"].visible and not main.hud._comfort_row.visible, "the turn round button shows")
	main.player.in_gas = true
	go(700.0)
	await frames(30)
	var was: float = main.player.s
	main.hud.round_pressed.emit()
	await frames(90)
	ok(main.state == 1 and main.route.reversed_trip, "turned round")
	ok(main.route.stage_name(main.trip.next_stage) == "Pangani" or main.player.s > 1400.0, "on the way back from %d at %d" % [was, main.player.s])
	await snap("r1_round")
	go(Route.STAGE_S[-1] - 40.0)
	await frames(4)
	ok(main.hud._offer.visible and main.hud._offer_buttons[0].text == "On to Rongai" and main.hud._offer_buttons[1].text == "On to Limuru" and main.hud._offer_buttons[2].text == "Turn round", "the city centre offers the roads that meet there")
	await snap("r2_choice")
	main.hud.choice_pressed.emit(0)
	go(Route.STAGE_S[-1] + 25.0)
	await frames(100)
	ok(main.state == 1 and main.route.id == "rongai" and not main.route.reversed_trip, "on to the road to Rongai")
	ok(c.route_now() == "kasarani", "without the level for its passengers")
	main.player.s = Route.turn_off(0) - 10.0
	go(main.player.s)
	await frames(2)
	main.hud.turn_pressed.emit()
	go(Route.turn_off(0))
	await frames(100)
	ok(Route.on_back(main.player.s), "onto a back road")
	main.player.speed = 2.0
	main._turn_round()
	await frames(100)
	ok(Route.on_back(main.player.s) and main.route.reversed_trip, "and round again on it")
	await snap("r3_back")
	main._pause()
	await frames(2)
	await snap("r4_pause")
	var metres: float = main.roam.metres
	main.hud.home_pressed.emit()
	await frames(2)
	await snap("r5_home")
	ok(metres > 0.5 and c.money == 5000, "a drive without a stop at a pump costs nothing: %d" % c.money)
	ok(main.places.fuel.share() < FuelPrices.FRESH, "but it burns what is in the tank")
	ok(c.trips == trips and c.standing.days == days, "the day has not moved on")
	main._panel_pressed()
	await frames(2)
	ok(main.state == 0 and main.career_ui.visible, "home")
	main._on_work("drive")
	await frames(2)
	ok(not main.trip.free_drive and main.trip.last_stage == Route.STAGE_S.size() - 1 and not main.hud._pads["round"].visible, "the next trip is ordinary work")
