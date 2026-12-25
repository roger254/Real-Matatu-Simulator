extends SceneTree
## Pictures of the coast and lake roads: godot --path . --resolution 1280x720 -s tests/coast_shots.gd -- DIR [id ...]
## Each one is [id, city, road, way back, rain, night, metres along, camera or a view from the side]

const VIEWS := [
	["mtwapa_day", "mombasa", "mtwapa", false, 0, false, 1200.0, 0], ["mtwapa_join_in", "mombasa", "mtwapa", false, 0, false, 1060.0, 1],
	["mtwapa_join_out", "mombasa", "mtwapa", false, 0, false, 1465.0, 1], ["mtwapa_side", "mombasa", "mtwapa", false, 0, false, 1300.0, 9],
	["mtwapa_edge", "mombasa", "mtwapa", false, 0, false, 1440.0, 9], ["mtwapa_edge_2", "mombasa", "mtwapa", false, 0, false, 1130.0, 8],
	["coast_town", "mombasa", "mtwapa", false, 0, false, 560.0, 0], ["coast_town_high", "mombasa", "mtwapa", false, 0, false, 930.0, 1],
	["mtwapa_evening", "mombasa", "mtwapa", true, 0, false, 1230.0, 0], ["mtwapa_evening_side", "mombasa", "mtwapa", true, 0, false, 1250.0, 7],
	["mtwapa_rain", "mombasa", "mtwapa", false, 1, false, 1200.0, 0], ["mtwapa_night", "mombasa", "mtwapa", false, 0, true, 1200.0, 0],
	["ukunda_day", "mombasa", "ukunda", false, 0, false, 1330.0, 0], ["ukunda_side", "mombasa", "ukunda", false, 0, false, 2100.0, 7], ["ukunda_evening", "mombasa", "ukunda", true, 0, false, 480.0, 0],
	["mariakani", "mombasa", "mariakani", false, 0, false, 1500.0, 0],
	["maseno_day", "kisumu", "maseno", false, 0, false, 960.0, 0], ["maseno_side", "kisumu", "maseno", false, 0, false, 1100.0, 7], ["maseno_edge", "kisumu", "maseno", false, 0, false, 1260.0, 7],
	["maseno_evening", "kisumu", "maseno", true, 0, false, 1200.0, 0], ["maseno_rain", "kisumu", "maseno", false, 1, false, 1000.0, 0], ["maseno_night", "kisumu", "maseno", false, 0, true, 1000.0, 0],
]

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func go(plan: Dictionary) -> void:
	var old := main.get_instance_id()
	main.tester.go(plan)
	while not is_instance_valid(main) or main.get_instance_id() == old:
		await process_frame
		for n in root.get_children():
			if "tester" in n:
				main = n
	await create_timer(0.3).timeout


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	Career.test_path = "user://coast_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var last := []
	for v: Array in VIEWS:
		if args.size() > 1 and not Array(args.slice(1)).any(func(a: String) -> bool: return v[0].begins_with(a)):
			continue
		if v.slice(1, 6) != last:
			last = v.slice(1, 6)
			main.process_mode = Node.PROCESS_MODE_INHERIT
			await go({"city": v[1], "point": "fleet", "kind": "drive", "route": v[2], "back": v[3], "rain": v[4]})
			if v[5]:
				main.night.begin(true)
		main.process_mode = Node.PROCESS_MODE_INHERIT
		main.cam_mode = v[7] if v[7] < 3 else 0
		var p: Player = main.player
		p.s = v[6]
		p.d = Route.LANE_OUTER
		p.speed = 0.0
		p.yaw = main.route.yaw_at(p.s)
		p.position = main.route.point(p.s, p.d)
		main._cam_yaw = p.yaw
		await create_timer(0.3).timeout
		if v[7] > 2:
			# Across the road: 9 to the right and ahead, 8 to the right and back, 7 to the left and ahead.
			main.process_mode = Node.PROCESS_MODE_DISABLED
			var side := -1.0 if v[7] == 7 else 1.0
			main.cam.position = main.route.point(p.s, side * 4.0, 4.5)
			main.cam.look_at(main.route.point(p.s + (-45.0 if v[7] == 8 else 45.0), side * 50.0, 0.5))
		await snap(v[0])
		print(v[0], " ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " triangles, ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " draws")
	quit()
