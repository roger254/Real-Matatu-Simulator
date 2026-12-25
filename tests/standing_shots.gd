extends SceneTree
## Pictures of the reputation and day screens: godot --path . --resolution 1280x720 -s tests/standing_shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


## Runs the game without drawing, which is slow without a graphics card.
func play(ticks: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in ticks:
		await physics_frame
	RenderingServer.render_loop_enabled = true


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://standing_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	var c: Career = main.career
	var ui: CareerUi = main.career_ui
	c.licensed = true
	c.stage = "driver"
	c.trips = 4
	c.standing.days = 2
	c.standing.xp = 260
	c.money = 3400
	ui.open("work")
	await snap("1_driver")
	ui.work_pressed.emit("drive")
	await play(450)
	main._camera(1.0)
	await snap("2_stage")
	main.cam.position = main.trip.riders.waiting[0][0].node.position + main.route.right(main.player.yaw) * 5.0 + Vector3(0, 1.7, 0)
	main.set_physics_process(false)
	main.cam.look_at(main.trip.riders.waiting[0][0].node.position + Vector3(0, 1.4, 0))
	await snap("3_names")
	main.set_physics_process(true)
	main.trip.riders.board(main.player)
	main.trip._finish()
	await snap("4_bill")
	main._panel_pressed()
	c.trust = 9
	c.money = 60000
	c.standing.rep = 72
	c.standing.xp = 1100
	c.trips = 20
	c.standing.days = 10
	c.buy_car(CarData.FIRST, true)
	c.pick_riders(true)
	ui.open("work")
	await snap("5_owner")
	c.trips = 21
	ui.open("work")
	await snap("6_evening")
	ui.open("buy")
	await snap("7_buy")
	ui.open("record")
	await snap("8_record")
	quit()
