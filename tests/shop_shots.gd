extends SceneTree
## Pictures of the shop and what it sells: godot --path . -s tests/shop_shots.gd -- DIR [cars|money|bill|0 to 5]

func _shot(path: String, frames := 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://shop_shots_%d.json" % OS.get_process_id()
	for p in [Career.test_path, Shop._path(), Ads._path()]:
		SafeFile.drop(p)
	ShopUi.try_out = true
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	main.opening = null
	main._new_trip()
	main._menu()
	await _shot(dir + "/age.jpg", 10)
	Ads.answer(1990)
	main.shop._page = ""
	main.shop.close()
	main.shop._begin()
	main.career_ui.open("lobby")
	var part: String = (OS.get_cmdline_user_args() + PackedStringArray(["", ""]))[1]
	var c: Career = main.career
	c.licensed = true
	c.money = 400000
	c.trips = 12
	c.home = 3
	c.stage = "owner"
	await _shot(dir + "/menu.jpg", 10)
	main.shop.open()
	await _shot(dir + "/shop.jpg", 10)
	main.shop.close()
	main._on_work("drive")
	main._pause()
	await _shot(dir + "/pause.jpg", 10)
	main._new_trip()
	main._menu()
	Shop.take(Shop.GOODS.keys(), [])
	var looks := [["matatu_14", "leso", "teal", "yellow", "white"], ["matatu_14", "kitenge", "navy", "orange", "red"], ["matatu_14", "speakers", "night", "sky", "pink"], ["matatu_14", "crown", "maroon", "gold", "white"],
		["matatu_14", "legend", "cream", "orange", "brown"], ["nyota", "legend", "sky", "white", "navy"]]
	for i in ([int(part)] if part.is_valid_int() else range(looks.size()) if not part in ["money", "bill"] else []):
		var l: Array = looks[i]
		var car := c._add_car(l[0], 55.0)
		c.workshop.put_on(car, {"graphic": l[1], "paint": l[2], "accent": l[3], "third": l[4], "under": "aqua", "strips": "pink", "covers": "kitenge" if i % 2 else "neon"})
		main.garage.open(car.uid)
		main.garage._pick_group("graphics")
		await _shot("%s/look_%d.jpg" % [dir, i], 60)
		if i < 2:
			main.garage._look_from("inside")
			await _shot("%s/inside_%d.jpg" % [dir, i], 60)
		main.garage.close()
	if part == "cars" or part.is_valid_int():
		quit()
		return
	if c.cars.is_empty():
		c._add_car(CarData.FIRST, 55.0)
	main.career_ui.open("garage")
	if part != "bill":
		await _shot(dir + "/garage.jpg", 10)
	main.career_ui.close()
	main._new_trip()
	main.state = main.DRIVING
	main._on_finished({"carried": 24, "comfort": 88, "fares": 3200, "tips": 120, "target": 0, "fines": 500, "offences": [], "on_time": 200, "stages": 5, "stages_on_time": 4})
	await _shot(dir + "/bill.jpg", 80)
	quit()
