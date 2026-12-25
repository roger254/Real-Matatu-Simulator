extends SceneTree
## Pictures of the tester menu and its scenes: godot --path . --resolution 1280x720 -s tests/tester_shots.gd -- DIR [part of a scene's name ...]

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id.validate_filename().replace(" ", "_")], 0.88)


func go(plan: Dictionary) -> void:
	var old := main.get_instance_id()
	main.tester.go(plan)
	while not is_instance_valid(main) or main.get_instance_id() == old:
		await process_frame
		for n in root.get_children():
			if "tester" in n:
				main = n
	await create_timer(0.4).timeout


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	Career.test_path = "user://tester_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	if args.size() == 1:
		await snap("menu")
		main.tester.open()
		await snap("career")
		main.tester.page = "Drive"
		main.tester._draw_page()
		await snap("drive")
		main.tester.page = "Road"
		main.tester._draw_page()
		await snap("road")
		await go({"point": "fleet"})
		await snap("fleet")
		main.tester.page = "Career"
		main.tester.open()
		await snap("testing")
	for s: Dictionary in load("res://scripts/tester/scenes.gd").all():
		for a in args.slice(1):
			if a in s.name:
				await go(s)
				await snap(s.name)
	quit()
