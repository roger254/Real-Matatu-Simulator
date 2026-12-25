extends SceneTree
## Pictures of rain: godot --path . --resolution 1280x720 -s tests/rain_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func put(s: float, d: float) -> void:
	var p: Player = main.player
	p.s = s
	p.d = d
	p.yaw = main.route.yaw_at(s)
	p.position = main.route.point(s, d)
	main._cam_yaw = p.yaw
	for c in main.traffic.cars:
		if absf(c.s - s) < 40.0:
			c.s = s - 85.0


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Weather.force = 1
	Career.test_path = "user://rain.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.career.licensed = true
	await snap("r0_menu")
	main.career_ui.work_pressed.emit("drive")
	await create_timer(1.0).timeout
	var hole: Vector3 = Route.POTHOLES[1]
	put(hole.x - 12.0, hole.y - 3.2 if hole.y > -4.5 else hole.y + 3.2)
	main.player.speed = 1.0
	await create_timer(0.4).timeout
	await snap("r1_hole")
	main.cam_mode = 2
	put(hole.x - 11.0, hole.y)
	main.player.speed = 0.0
	await create_timer(0.3).timeout
	await snap("r1b_close")
	main.cam_mode = 0
	put(hole.x - 22.0, hole.y)
	main.player.speed = 12.0
	await create_timer(1.95).timeout
	await snap("r2_hit")
	# Time per picture on this computer, dry and wet, with nothing else changed.
	main._auto = AutoDriver.new()
	main._auto.npc = true
	main._auto.main = main
	main.add_child(main._auto)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for wet in [0, 1, 0, 1]:
		Weather.force = wet
		main._new_trip()
		main._on_start()
		for i in 60:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 240:
			await process_frame
		print("wet %d: %.1f ms a picture, %d draws, %d triangles" % [wet, (Time.get_ticks_usec() - t0) / 240000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	main._auto = null
	main.career.trips = 9
	main._menu()
	main.career_ui.work_pressed.emit("drive")
	await create_timer(0.5).timeout
	put(1000.0, -6.2)
	await create_timer(0.5).timeout
	await snap("r3_evening")
	main._menu()
	main.career_ui.work_pressed.emit("conduct")
	await create_timer(4.0).timeout
	await snap("r4_inside")
	quit()
