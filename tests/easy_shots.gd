extends SceneTree
## Pictures of the help options, the simple fares and the larger text: godot --path . --resolution 1280x720 -s tests/easy_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func play(ticks: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in ticks:
		await physics_frame
	RenderingServer.render_loop_enabled = true


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://easy_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	DirAccess.remove_absolute(Help._path())
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	main.help_ui.open()
	main.help_ui.show_tab("fares")
	await snap("options")
	main.help_ui._pick("fares", "easy")
	main.help_ui.close()
	main._on_work("conduct")
	var g: ConductorGame = main.conductor
	await play(400)
	await snap("easy_call")
	g.choose(g.question.answer)
	for q: Dictionary in g.queue:
		q.fare = 70
		q.given = 200
	g.take()
	g.take()
	await play(20)
	await snap("easy_fare")
	main.help_ui._pick("big", true)
	await play(5)
	await snap("easy_big")
	for size: String in ["", "_big"]:
		main.help_ui._pick("big", size != "")
		Help.fares = "normal"
		g._empty_tray()
		g.queue[0].given = 200
		g.helped()
		await play(3)
		await snap("normal_start" + size)
		g.add_note(100)
		await snap("normal_part" + size)
		g.add_note(20)
		g.add_note(10)
		await snap("normal_exact" + size)
		Help.fares = "hard"
		g.helped()
		await snap("hard" + size)
		g.queue[0].given = g.queue[0].fare
		g.helped()
		await snap("pays_exactly" + size)
	g._ask_call()
	await snap("call_big")
	main.area.open()
	await snap("map_big")
	main.area.show_tab("places")
	await snap("places_big")
	main.area.close()
	main.help_ui.open()
	await snap("options_big")
	main.help_ui._pick("big", false)
	quit()
