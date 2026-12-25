extends SceneTree
## Pictures of the conductor's view: godot --path . --resolution 1280x720 -s tests/cabin_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://cabin.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.career_ui.work_pressed.emit("conduct")
	var g: ConductorGame = main.conductor
	await create_timer(1.5).timeout
	await snap("c1_call")
	g.choose(g.question.answer)
	await create_timer(6.0).timeout
	for i in 2:
		g.add_note(g.queue[0].given - g.queue[0].fare)
		g.give()
	g.add_note(10)
	g.give()
	g.question = {}
	g.serve(g.queue[3].seat)
	g.add_note(50)
	await create_timer(0.3).timeout
	await snap("c2_change")
	g._ask_paid()
	g._show()
	await create_timer(5.0).timeout
	await snap("c3_claim")
	g.look_outside(true)
	await create_timer(0.3).timeout
	await snap("c4_outside")
	g.look_outside(false)
	while main.trip.aboard.size() < 14:
		var n := Vehicles.person(main.trip.rng)
		main.trip.add_child(n)
		main.trip._board({"node": n, "dest": 2}, 70, main.player)
	g.question = {}
	g._show()
	await snap("c5_full")
	main._end_shift()
	main.career.licensed = true
	main.career_ui.work_pressed.emit("drive")
	await create_timer(3.0).timeout
	await snap("c6_drive")
	main.trip.time = 70.0
	main.player.s = 552.0
	main.player.d = Route.BAY_D
	main.player.position = main.route.point(552.0, Route.BAY_D)
	main.trip.time = 60.0
	await create_timer(0.7).timeout
	await snap("c7_on_time")
	main.trip.comfort = 92.0
	main.trip._finish()
	await snap("c8_result")
	var c: Career = main.career
	c.trust = 5
	c.money = 20000
	c.points = 9
	c.buy_car(CarData.FIRST, true)
	main.career_ui.work_pressed.emit("drive")
	await create_timer(1.0).timeout
	main.rules._offence("red")
	main.trip.tips = 40
	main.trip.punctual = 175
	main.trip.stages_on_time = 4
	main.trip._finish()
	await snap("c9_long_bill")
	print("panel ", main.hud._panel.get_global_rect())
	quit()
