extends SceneTree
## Pictures of the question for the language and of a small phone in Swahili with larger text:
## godot --path . --resolution 1280x720 -s tests/words_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://words_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	PoliceStop.always = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.quality.pick("low")
	Words.asked = false
	Words.ask(main)
	await snap("choose")
	Words.pick("sw")
	Help.big = true
	main._helped()
	await snap("lobby")
	main.help_ui.open()
	for tab: String in ["driving", "fares", "screen"]:
		main.help_ui.show_tab(tab)
		await snap("settings_" + tab)
	main.help_ui.close()
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	c.trips = 24
	c.money = 212400
	c.buy_car(CarData.FIRST, false)
	for page: String in ["work", "garage", "buy", "staff", "property", "record", "phone"]:
		main.career_ui.open(page)
		await snap("page_" + page)
	main.career_ui.visible = false
	main._on_work("drive")
	for i in 40:
		await process_frame
	await snap("drive")
	for way: Array in [["go", GivingWay.GIVEN, "They are letting you in"], ["wait", GivingWay.WAIT, "Too close to stop! Wait for a gap"]]:
		main.set_process(false)
		main.set_physics_process(false)
		main.hud.show_signals(1, true, way[1])
		main.hud.say(way[2], true)
		await snap("indicator_" + way[0])
	for line: Array in LaneKeeping.KINDS.values():
		main.hud.say(line[1])
		await snap("line_" + line[1].get_slice(" ", 2))
	main.set_process(true)
	main.set_physics_process(true)
	main._panel_pressed()
	await snap("pause")
	quit()
