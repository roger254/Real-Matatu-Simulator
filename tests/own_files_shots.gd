extends SceneTree
## Pictures of the player's own picture on cars, and of the music page: godot --path . -s tests/own_files_shots.gd -- DIR

func _shot(path: String, frames := 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://own_files_shots.json"
	OwnMusic.folder = "user://own_files_shots_music"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	OwnFiles.stand_in = func(_many: bool) -> PackedStringArray: return PackedStringArray()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 40000
	c.home = 3
	c.garages = ["depot", "yard"]
	# A picture where left and right, up and down are easy to tell apart.
	var view := Image.create(800, 500, false, Image.FORMAT_RGB8)
	view.fill(Color("3f9ad8"))
	view.fill_rect(Rect2i(0, 330, 800, 170), Color("3f8f3a"))
	view.fill_rect(Rect2i(90, 60, 110, 110), Color("ffd23c"))
	view.fill_rect(Rect2i(470, 200, 220, 130), Color("d8342b"))
	view.fill_rect(Rect2i(500, 110, 160, 90), Color("f4efe2"))
	view.save_jpg("user://own_files_shot.jpg")
	for id: String in ["matatu_14", "nyota", "mzee", "kifaru", "umeme", "sungura", "shamba"]:
		var car := c._add_car(id, 0.0)
		main.garage.open(car.uid)
		main.garage._pick_group("graphics")
		main.garage.use_picture(PackedStringArray(["user://own_files_shot.jpg"]))
		c.picture.move(car.uid, "all")
		main.garage._pictured(car)
		main.garage._scroll.set_deferred("scroll_vertical", 9999)
		for from: String in ["side", "back"]:
			main.garage._look_from(from)
			await _shot("%s/o_%s_%s.jpg" % [dir, id, from])
		main.garage.close()
	OwnMusic._list = [{"file": "a.mp3", "name": "Safari Njema, Otis", "bytes": 1}, {"file": "b.mp3", "name": "Jioni", "bytes": 1}]
	main.career_ui.open("work")
	await _shot(dir + "/o_menu.jpg")
	main.music_ui.open()
	await _shot(dir + "/o_music.jpg", 10)
	quit()
