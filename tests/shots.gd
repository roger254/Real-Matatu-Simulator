extends SceneTree
## Pictures of the career screens: godot --path . --resolution 1280x720 -s tests/shots.gd -- DIR

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var c: Career = main.career
	var ui: CareerUi = main.career_ui
	await snap("01_new")
	ui.work_pressed.emit("conduct")
	await create_timer(1.2).timeout
	await snap("02_call")
	main.conductor.choose(main.conductor.question.answer)
	await create_timer(2.5).timeout
	main.conductor.add_note(50)
	await snap("03_change")
	main.conductor.stop()
	main._new_trip()
	c.money = 1700
	main._menu()
	ui._start_quiz()
	await snap("04_test")
	ui._quiz.clear()
	c.licensed = true
	c.stage = "driver"
	c.trust = 5
	c.trips = 9
	c.money = 12400
	ui.open("work")
	await snap("05_driver")
	ui.open("buy")
	await snap("06_buy")
	c.buy_car(CarData.FIRST, true)
	c.money = 41250
	c.garages = ["lockup"]
	c.buy_car(CarData.FIRST, true)
	c.cars[0].wear = 38.0
	c.upgrade(c.cars[0].uid, "engine")
	c.rename(c.cars[0].uid, "Baraka")
	c.paint(c.cars[0].uid, "blue")
	c.hire(c.hopefuls[0].uid)
	c.waiting_money = 860
	c.news.append("Hassan was fined KSh 300: driving through a red light.")
	main._new_trip()
	ui.open("work")
	await snap("07_owner")
	ui._open_car = c.cars[0].uid
	ui.open("garage")
	await snap("08_garage")
	ui.open("staff")
	await snap("09_staff")
	ui.open("property")
	await snap("10_property")
	c.points = 4
	c.record = [["Driving through a red light", 300], ["Speeding, 11 to 15 km/h over", 300]]
	ui.open("record")
	await snap("11_record")
	ui.work_pressed.emit("drive")
	await create_timer(1.0).timeout
	for i in 9:
		main.trip.aboard.append({"dest": 4, "late": false})
	await snap("12_drive")
	main.player.s = 190.0
	main.player.d = -6.2
	main.player.position = main.route.point(190.0, -6.2)
	main.world.signs.time = 20.0
	await create_timer(0.7).timeout
	main.rules._offence("red")
	await snap("13_offence")
	quit()
