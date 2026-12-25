extends SceneTree
## Pictures of the used-vehicle yard, a part by the road and a car being restored: godot --path . -s tests/yard_shots.gd -- DIR

func _shot(path: String, frames := 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://yard_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.trust = 5
	c.money = 90000
	c.home = 3
	c.trips = 4
	c._add_car("matatu_14", 5.0)
	c.yard.stock(c)
	var o: Dictionary = c.yard.offers[0]
	o.fault = "engine"
	c.yard.check(o, "listen")
	c.yard.check(o, "under")
	main.career_ui.open("buy")
	await process_frame
	await process_frame
	main.career_ui._scroll.scroll_vertical = 470
	await _shot(dir + "/y_yard.jpg")
	c.car_found("mzee")
	c.part_found(c.cars[1].uid, "Clutch")
	main.career_ui.open("garage")
	await process_frame
	await process_frame
	main.career_ui._scroll.scroll_vertical = 330
	await _shot(dir + "/y_parts.jpg")
	main.garage.open(c.cars[1].uid)
	await _shot(dir + "/y_primer.jpg")
	main.garage.close()
	main._on_work("drive")
	await process_frame
	var p: Dictionary = main.parts.placed[0]
	main.player.s = p.s - 7.0
	main.player.d = -7.5
	main.player.speed = 0.0
	main.player.position = main.route.point(main.player.s, main.player.d)
	main.player.yaw = main.route.yaw_at(main.player.s)
	await _shot(dir + "/y_road.jpg", 60)
	quit()
