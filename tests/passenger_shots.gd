extends SceneTree
## Pictures of the passenger features: godot --path . --resolution 1280x720 -s tests/passenger_shots.gd -- DIR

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


func extra(kind: Variant) -> TripExtra:
	return main.trip.extras.filter(func(x: TripExtra) -> bool: return is_instance_of(x, kind))[0]


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://passenger_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	main.career.licensed = true
	main.career_ui.work_pressed.emit("drive")
	await play(100)
	extra(FillOrGo)._has_rival = true
	await play(800)
	main.cam_mode = 1
	await snap("fill")
	main.cam_mode = 0
	main.player.s = 330.0
	main.player.d = Route.LANE_OUTER
	main.player.position = main.route.point(330.0, Route.LANE_OUTER)
	main.player.yaw = main.route.yaw_at(330.0)
	await play(30)
	extra(Requests)._at = INF
	extra(Requests).ask("change")
	await snap("change")
	extra(Requests).ask("stop")
	await snap("stop")
	var c: Career = main.career
	c.trips = 5
	c.standing.xp = 600
	FareBoard.force = 1
	Weather.force = 1
	c.pick_fare(3)
	main.trip.knocks = 3
	main.trip.tips = 120
	main.trip.fares = 1500
	main.weather.damage = 6.0
	main.rules._offence("red")
	extra(FareRun).argued = 3
	c.lost.story = "phone"
	c.lost.beat = 2
	main.trip._finish()
	await play(90)
	await snap("bill")
	main._panel_pressed()
	c.fares.grudge = 0
	c.pick_fare(3)
	main.career_ui.open("work")
	await process_frame
	main.career_ui._scroll.set_deferred("scroll_vertical", 260)
	await snap("fares")
	c.lost.found = "hen"
	c.standing.days = 3
	c.night.last_day = 2
	c.night.streak = 1
	c.night.done = 1
	main.career_ui.open("work")
	await process_frame
	main.career_ui._scroll.set_deferred("scroll_vertical", 0)
	await snap("hen")
	c.return_lost()
	await process_frame
	main.career_ui._scroll.set_deferred("scroll_vertical", 0)
	await snap("story")
	main.career_ui._scroll.set_deferred("scroll_vertical", 1150)
	await snap("night_card")
	Weather.force = 0
	main.career_ui.work_pressed.emit("night")
	await play(100)
	await snap("night_stage")
	for at: Array in [["night_street", 330.0], ["night_far", 900.0]]:
		main.player.s = at[1]
		main.player.d = Route.LANE_OUTER
		main.player.position = main.route.point(at[1], Route.LANE_OUTER)
		main.player.yaw = main.route.yaw_at(at[1])
		await play(40)
		await snap(at[0])
	var run: NightRun = extra(NightRun)
	run.tired = 0.9
	run._nod = 9.0
	main.player.speed = 8.0
	await play(30)
	await snap("nodding")
	main.night_shift = false
	main.roam = null
	main._menu()
	main.career_ui.open("record")
	await process_frame
	main.career_ui._scroll.set_deferred("scroll_vertical", 330)
	await snap("comments")
	quit()
