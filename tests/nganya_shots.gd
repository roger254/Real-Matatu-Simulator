extends SceneTree
## Pictures of nganyas, the build page and launch day: godot --path . -s tests/nganya_shots.gd -- DIR

func _shot(path: String, frames := 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://nganya_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 400000
	c.trips = 4
	c.home = 3
	var looks := [["matatu_14", "skyline", "teal", "yellow", "night", 4], ["matatu_14", "rays", "maroon", "yellow", "gold", 7], ["nyota", "tiger", "orange", "night", "brown", 10], ["dhahabu", "tiger", "purple", "pink", "night", 10]]
	for i in looks.size():
		var l: Array = looks[i]
		var car := c._add_car(l[0], 5.0)
		for t: String in NganyaBuild.ORDER:
			c.nganya.of(car.uid).done[t] = l[5]
		c.workshop.put_on(car, {"graphic": l[1], "paint": l[2], "accent": l[3], "third": l[4], "rims": "dish", "under": "purple"})
		main.garage.open(car.uid)
		main.garage._pick_group("graphics")
		for view: String in ["side", "back"]:
			main.garage._look_from(view)
			await _shot("%s/n_%d_%s.jpg" % [dir, i, view])
		main.garage.close()
	var car: Dictionary = c.cars[1]
	main.career_ui._open_build = car.uid
	main.career_ui.open("garage")
	await _shot(dir + "/n_page.jpg")
	c.launch(car.uid)
	main._on_work("drive")
	await _shot(dir + "/n_launch.jpg", 60)
	quit()
