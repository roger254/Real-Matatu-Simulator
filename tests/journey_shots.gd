extends SceneTree
## Plays the first days from the very first second, with a picture of everything Otis says:
## godot --resolution 1280x720 --fixed-fps 30 -s tests/journey_shots.gd -- DIR

var main: Node
var dir := ""
var seen := {}
var n := 0


func _initialize() -> void:
	_run()


func shot(what: String) -> void:
	n += 1
	print("%02d %s" % [n, what])
	if dir == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, n, what], 0.9)
	RenderingServer.render_loop_enabled = false


## Lets a moment pass. Takes a picture of each lesson and then does what it asks for.
func tick() -> void:
	await physics_frame
	var c: Coach = main.coach
	if c.lesson == "" or seen.has(c.lesson):
		return
	seen[c.lesson] = true
	var id := c.lesson
	await shot(id)
	match Lessons.ALL[id].get("until", ""):
		"horn": main.hud.horn_pressed.emit()
		"radio": main.hud.radio_pressed.emit()
		"": c.understood()


func home() -> void:
	main._panel_pressed(true)
	while main.state != 0:
		await physics_frame
	for i in 150:
		await tick()


func hold(pad: String, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = {"gas": 0, "brake": 1, "left": 2, "right": 3}[pad]
	e.pressed = on
	e.position = main.hud._pads[pad].get_global_rect().get_center()
	main.hud._input(e)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0] if not args.is_empty() else ""
	# Only the pictures are drawn, or a computer without a graphics card needs an hour.
	RenderingServer.render_loop_enabled = dir == ""
	Career.test_path = "user://journey_shots.json"
	for f: String in [Career.test_path, Career.test_path.replace(".json", "_help.cfg"), Career.test_path.replace(".json", "_trip.dat"), Career.test_path.replace(".json", "_controls.cfg")]:
		DirAccess.remove_absolute(f)
	Opening.in_tests = true
	Journey.in_tests = true
	Weather.force = 0
	seed(7)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	while not main.is_started:
		await physics_frame
	for i in 20:
		await physics_frame
	# The dream.
	for i in 2400:
		if main.opening == null:
			break
		if main.coach.lesson != "":
			var id: String = main.coach.lesson
			await tick()
			var pad: String = {"gas": "gas", "steer": "left", "brake": "brake"}.get(id, "")
			if pad != "" and main.opening:
				if pad == "left":
					hold("gas", false)
				hold(pad, true)
				for j in 30:
					await physics_frame
				hold(pad, false)
		if main.opening:
			main.player.in_gas = true
			hold("gas", true)
			await physics_frame
	hold("gas", false)
	while main.state != 0:
		await tick()
	for i in 90:
		await tick()
	await shot("menu")
	# Two shifts, played well.
	for day in 2:
		main._on_work("conduct")
		for i in 60 * 400:
			await tick()
			if main.state == 3:
				break
			var g: ConductorGame = main.conductor
			if main.coach.lesson != "" or not g.visible or i % 45 != 0:
				continue
			if not g.question.is_empty():
				g.choose(g.question.answer)
			elif not g.queue.is_empty():
				if day == 0 and g.asked == 3 and not g.queue[0].owed:
					g.add_note(10)
				else:
					g.add_note(g.queue[0].given - g.queue[0].fare)
				g.give()
		await shot("shift_%d_done" % (day + 1))
		await home()
		await shot("menu_after_shift_%d" % (day + 1))
	main.career_ui.start_step("licence")
	await shot("quiz")
	while not main.career_ui._quiz.is_empty():
		main.career_ui.answer(main.career_ui._quiz[0][1][0])
	for i in 60:
		await tick()
	await shot("menu_licensed")
	for day in 2:
		main.career_ui.start_step("drive")
		for i in 60:
			await tick()
		if main.state == 0:
			main._on_work("drive")
		var auto := AutoDriver.new()
		auto.main = main
		main.add_child(auto)
		main._auto = auto
		auto.set_process(false)   # it would start the next trip by itself
		for i in 60 * 400:
			await tick()
			if main.state == 3:
				break
		main._auto = null
		auto.queue_free()
		await shot("trip_%d_done" % (day + 1))
		await home()
		await shot("menu_after_trip_%d" % (day + 1))
	print("known: ", main.career.journey.known.keys())
	quit()
