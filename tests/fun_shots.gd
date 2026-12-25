extends SceneTree
## Pictures of the side jobs, the driving screen and the result: godot --path . --resolution 1280x720 -s tests/fun_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://fun_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	c.trips = 4
	c.trust = 5
	c.money = 7400
	main._new_trip()
	main.career_ui.open_offers()
	await snap("1_offers")
	HustleUi.go(main.career_ui, "chickens")
	var t: Trip = main.trip
	for i in 9:
		t.aboard.append({"dest": 4, "late": false, "paid": 80, "seat": i + 1})
	t.fares = 720
	t.streak.steps = 3
	t.waiting[0].clear()
	await create_timer(1.5).timeout
	await snap("2_drive")
	t.riders._here = 0
	t.fares = 1690
	t.tips = 250
	t.punctual = 175
	t.stages_on_time = 4
	t.carried = 25
	t.comfort = 93.0
	t.streak.extra = 148
	t.streak.best = 5
	t.rules._offence("speed_6")
	t._finish()
	await create_timer(2.5).timeout
	await snap("3_result")
	# The longest bill there is: your own matatu, in the rain, with a loan.
	main.hud.home_pressed.emit()
	c.money = 30000
	c.buy_car(CarData.FIRST, true)
	HustleUi.go(main.career_ui, "market")
	t = main.trip
	t.fares = 1690
	t.tips = 250
	t.punctual = 175
	t.streak.extra = 148
	t.streak.best = 5
	t.carried = 25
	t.comfort = 60.0
	t.rules._offence("speed_6")
	main.weather.damage = 6.0
	t._finish()
	await create_timer(2.0).timeout
	await snap("4_owner")
	quit()
