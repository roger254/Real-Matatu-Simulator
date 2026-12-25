extends SceneTree
## Pictures of the lobby at every step of the career, the pages, the loading screen and a drive:
## godot --path . --resolution 1280x720 -s tests/look_shots.gd -- DIR [part] [big] [low]   part: lobby, pages, drive

var main: Node
var dir := ""


func snap(id: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.88)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	var part: String = args[1] if args.size() > 1 else ""
	Career.test_path = "user://look_shots_%s.json" % part
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	PoliceStop.always = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Help.big = "big" in args
	if "low" in args:
		main.quality.pick("low")
	main._helped()
	if part in ["", "lobby"]:
		await _lobby()
	if part in ["", "pages"]:
		await _pages()
	if part in ["", "drive"]:
		await _drive()
	if part in ["", "shift"]:
		await _shift()
	quit()


func _point(id: String) -> void:
	var c: Career = main.career
	match id:
		"driver":
			c.licensed = true
			c.stage = "driver"
			c.shifts = 3
			c.trips = 4
			c.trust = 5
			c.money = 15400
			c.standing.xp = Standing.xp_for(3)
			c.standing.rep = 44
		"owner":
			c.trips = 24
			c.money = 212400
			c.buy_car(CarData.FIRST, false)
			c.standing.xp = Standing.xp_for(6)
			c.standing.rep = 71
			c.waiting_money = 4200
			c.cars[0].wear = 34.0
		"fleet":
			c.money = 1912400
			for i in 3:
				c.money += 2000000
				c.buy_car("nganya" if CarData.CARS.has("nganya") else CarData.FIRST, false)
			c.standing.xp = Standing.xp_for(12)
			c.standing.rep = 88
			c.pick_route("rongai")
	c.changed.emit()
	main._new_trip()
	main._menu()


func _lobby() -> void:
	await snap("lobby_1_new")
	for p: String in ["driver", "owner", "fleet"]:
		_point(p)
		await snap("lobby_" + p)
	main.loading = Loading.new()
	root.add_child(main.loading)
	for kind: String in ["drive", "conduct", "night", "roam"]:
		main.loading.open(main.career, kind)
		main.loading.show_part(0.62)
		await snap("load_" + kind)
	main.loading.visible = false


func _pages() -> void:
	for p: String in ["driver", "owner", "fleet"]:
		_point(p)
	for id: String in main.career_ui._tab_list().map(func(t: Array) -> String: return t[0]):
		main.career_ui.open(id)
		await snap("page_" + id)
	main.career_ui.open("lobby")
	main._open_map()
	await snap("map")
	main.area.close()
	main.help_ui.open()
	await snap("settings")
	main.help_ui.close()
	main.controls_ui.open()
	await snap("controls")
	main.controls_ui.close()
	main.career_ui.lobby.go_to("upgrades")
	await snap("workshop")


func _drive() -> void:
	_point("driver")
	_point("owner")
	main._on_work("drive")
	await create_timer(1.0).timeout
	await snap("drive_1_stage")
	main.player.shove(Route.STAGE_S[1] + 60.0, Route.LANE_OUTER)
	main.player.speed = 14.0
	main.trip.next_stage = 2
	main.trip.fares = 700
	for i in 9:
		main.trip.aboard.append({"dest": 4, "late": false, "paid": 80, "seat": i + 1})
	main._fill_road()
	await create_timer(0.4).timeout
	await snap("drive_2_road")
	main._pause()
	await snap("drive_3_pause")
	main.menu.ask("Leave now?", "The other matatus drive on without you, so there is no pay for this convoy.", "Leave", func() -> void: pass, "Stay", main.menu._draw_page)
	await snap("drive_4_ask")
	main.menu.carry_on()
	main.player.shove(Route.STAGE_S[-1] - 2.0, Route.LANE_OUTER)
	main.trip._finish()
	await create_timer(1.5).timeout
	await snap("drive_5_result")


func _shift() -> void:
	main._on_work("conduct")
	await create_timer(1.0).timeout
	main.conductor.question = {}
	main.conductor._fill()
	await snap("shift_1_fares")
	main.conductor.menu_pressed.emit()
	await snap("shift_2_menu")
