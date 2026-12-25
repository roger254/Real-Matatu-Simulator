extends SceneTree
## Pictures of the opening, the dream, the driving help and a stopped trip: godot --path . --resolution 1280x720 -s tests/start_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://start_shots.json"
	for f: String in [Career.test_path, "user://start_shots_help.cfg", "user://start_shots_trip.dat"]:
		DirAccess.remove_absolute(f)
	Weather.force = 0
	Opening.in_tests = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.6).timeout
	await snap("1_opening")
	main._wake_up()
	await create_timer(1.0).timeout
	await snap("2_wake")
	await create_timer(2.2).timeout
	await snap("3_newcomer")
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	c.trips = 4
	c.trust = 5
	c.money = 15400
	main.career_ui.open()
	main.career_ui.dreams._browse(main.career_ui, true)
	await snap("4_dreams")
	main.career_ui._scroll.scroll_vertical = 900
	await snap("5_homes")
	c.dream = "car:nyota"
	main.career_ui.open()
	await snap("6_menu")
	main.help_ui.open()
	await snap("7_help")
	Help.big = true
	Help.safe = true
	main._helped()
	main.help_ui.open()
	await create_timer(0.3).timeout
	await snap("8_help_big")
	main.help_ui.close()
	main.career_ui.open()
	await snap("9_menu_big")
	HustleUi.go(main.career_ui, "chickens")
	var t: Trip = main.trip
	for i in 9:
		t.aboard.append({"dest": 4, "late": false, "paid": 80, "seat": i + 1})
	t.fares = 720
	t.waiting[0].clear()
	await create_timer(1.0).timeout
	await snap("10_drive_big")
	main._pause()
	await create_timer(0.3).timeout
	await snap("11_pause")
	main.hud.home_pressed.emit()
	Help.big = false
	Help.safe = false
	main._helped()
	await snap("12_stopped")
	quit()
