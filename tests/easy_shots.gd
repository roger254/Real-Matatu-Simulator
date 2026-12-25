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
	main.help_ui._pick("change", true)
	main.help_ui.close()
	main.career_ui.work_pressed.emit("conduct")
	var g: ConductorGame = main.conductor
	await play(400)
	await snap("easy_call")
	g.choose(g.question.answer)
	g.take()
	g.take()
	await play(20)
	await snap("easy_fare")
	main.help_ui._pick("big", true)
	await play(5)
	await snap("easy_big")
	Help.change = false
	g.helped()
	await snap("change_big")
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
