extends SceneTree
## Pictures of roadside children, the logbook and the share page: godot --path . -s tests/fans_shots.gd -- DIR

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://fans_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 99999
	c.trips = 3
	c.home = 2
	var car := c._add_car("matatu_14", 12.0)
	c.active = car.uid
	c.fit_parts(car.uid, {"horn": "gallop", "graphic": "beads", "accent": "yellow", "third": "blue", "paint": "teal", "rims": "five"})
	c.fans.add(car.uid, 640)
	for i in 24:
		c.logbook.after_trip(car, {"comfort": 99.0 if i % 7 == 0 else 80.0, "carried": 20, "knocks": 4 if i == 9 else 0, "stages": 4, "stages_on_time": 4 if i % 5 == 4 else 2}, "kasarani", 14, 6.0 if i == 15 else 0.0)
	main._on_work("drive")
	await process_frame
	var run: FanRun = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is FanRun)[0]
	for n in 3:
		var g: Dictionary = run._groups[n * 2]
		main.player.s = g.s - 13.0
		main.player.d = Route.LANE_OUTER
		main.player.position = main.route.point(main.player.s, main.player.d)
		main.player.yaw = main.route.yaw_at(main.player.s)
		for i in 40:
			await process_frame
		if n == 2:
			main._horn()
			for i in 12:
				await process_frame
		await _shot("%s/f_kids%d.jpg" % [dir, n])
	main._menu()
	main.career_ui.open("garage")
	main.career_ui._open_book = car.uid
	main.career_ui._draw_page()
	for i in 20:
		await process_frame
	await _shot(dir + "/f_logbook.jpg")
	main.garage.open(car.uid)
	main.garage._pick_group("share")
	for i in 40:
		await process_frame
	await _shot(dir + "/f_share.jpg")
	quit()
