extends SceneTree
## Checks the mini map and the area map: godot --headless --fixed-fps 60 --path . -s tests/map_test.gd
## With a screen and "-- DIR" it also takes pictures.

var bad := 0
var main: Node
var dir := ""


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


func touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func jump(s: float, d := Route.LANE_OUTER) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.position = main.route.point(s, d)
	main.player.yaw = main.route.yaw_at(s)


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	_layout()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _layout() -> void:
	ok(MapData.roads().size() == Route.ALL.size(), "every route is on the map")
	for r in MapData.roads():
		var info: Dictionary = Route.ALL[r.id]
		ok(r.stages.size() == info.names.size() and r.backs.size() == info.back.size(), r.id + ": stages and back roads")
		for back in [false, true]:
			for turn in range(-1, r.stages.size() - 1):
				Route.use(r.id, back)
				if turn >= 0 and Route.new(back, r.id).back_road(turn).is_empty():
					continue
				var trip := Route.new(back, r.id, turn)
				var what := "%s%s, back road %d" % [r.id, " to town" if back else "", turn]
				var right := true
				for i in r.stages.size():
					var there := r.stages[r.stages.size() - 1 - i if back else i]
					right = right and MapData.place(trip, Route.STAGE_S[i]).distance_to(there) < 2.0
				ok(right, what + ": the trip passes its stages")
				var jumps := 0.0
				for s in range(0, int(Route.STAGE_S[-1]) + 40, 4):
					jumps = maxf(jumps, MapData.place(trip, s).distance_to(MapData.place(trip, s + 4.0)))
				ok(jumps < 50.0, what + ": the marker never jumps (%.1f m)" % jumps)


func _play() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://map_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	ok(Route.current == Route.FIRST and Route.LENGTH == Route.ALL[Route.FIRST].length, "making the map leaves the trip alone")
	ok(main.area._open.visible, "the menu has a map button")
	await snap("m1_menu")
	main.area._open.pressed.emit()
	await frames(3)
	ok(main.area.is_open() and not main.area.in_trip, "the button opens the area map")
	ok(not main.area._open.visible, "the menu button hides behind the map")
	await snap("m2_area_menu")
	main.area.choose("rongai")
	await snap("m3_locked")
	main.area.close()
	ok(main.state == 0 and main.career_ui.visible, "closing it goes back to the menu")
	main.career_ui.work_pressed.emit("conduct")
	await frames(5)
	ok(not main.mini.is_visible_in_tree() and not main.area._open.visible, "no maps in the conductor's inside view")
	main._open_map()
	ok(not main.area.is_open(), "and no way to open one")
	main._end_shift()
	main._panel_pressed()
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.trips = 10
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	c.standing.xp = Standing.xp_for(Route.ALL.rongai.level)
	c.pick_route("rongai")
	await frames(2)
	main.career_ui.work_pressed.emit("drive")
	await frames(3)
	ok(not main.area._open.visible, "no menu button while driving")
	main.jams.levels = [2, 1, 0, 0] as Array[int]
	main.jams.place(main.route, main.traffic)
	await frames(30)
	await snap("m4_mini_stage")
	jump(560.0 - 180.0)
	await frames(40)
	await snap("m5_mini_jam")
	for pad: String in main.hud._pads:
		ok(not main.hud._pads[pad].get_global_rect().intersects(main.mini.get_global_rect()), "the mini map is clear of " + pad)
	var spot: Vector2 = main.mini.get_global_rect().get_center()
	touch(spot, true)
	touch(spot, false)
	await frames(3)
	ok(main.area.is_open() and main.state == 2, "tapping the mini map pauses and opens the area map")
	var at: float = main.player.s
	await frames(30)
	ok(main.player.s == at, "nothing moves behind the map")
	await snap("m6_area_trip")
	var canvas: AreaMap.MapCanvas = main.area._canvas
	var other := canvas._to_screen(MapData.road(Route.FIRST).stages[2])
	touch(other, true)
	touch(other, false)
	await frames(2)
	ok(main.area.chosen == Route.FIRST, "tapping a road chooses it")
	main.area.choose("rongai")
	canvas._mid = canvas.me
	canvas.zoom(3.0)
	await snap("m7_zoomed")
	main._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not main.area.is_open() and main.state == 1 and main.hud._game.visible, "the phone's back button closes it and the drive goes on")
	main.trip.next_stage = 1
	main._take_back_road(0, "")
	await frames(90)
	ok(Route.on_back(main.player.s), "on the back road")
	await snap("m8_mini_back")
	main._open_map()
	await snap("m9_area_back")
	main.area.close()
	jump(Route.HIGHWAY[0] + 150.0)
	await frames(40)
	await snap("m10_mini_park")
