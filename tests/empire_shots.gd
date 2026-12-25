extends SceneTree
## Pictures of the long game: godot --path . --resolution 1280x720 -s tests/empire_shots.gd -- DIR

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


func person(c: Career, who: String, role: String, car: int, more := {}) -> void:
	var p := {"uid": c.next_uid, "name": who, "role": role, "skill": 3, "habit": "careful", "ask": 260, "wage": 260, "mood": 75.0, "car": car, "done": 14, "lessons": 0}
	p.merge(more, true)
	c.next_uid += 1
	c.staff.append(p)


func crew_page(id: String) -> void:
	EmpireUi.page = id
	main.career_ui.open("staff")
	await snap(id)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://empire_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	var c: Career = main.career
	c.licensed = true
	c.stage = "owner"
	c.trips = 40
	c.standing.xp = Standing.xp_for(8) + 90
	c.standing.rep = 70
	c.garages = Career.GARAGES.keys()
	for i in 5:
		c._add_car("nyota" if i == 2 else "matatu_14", 12.0)
		c.cars[i].name = ["Malaika", "Simba", "Big Mama", "Pepo", "Nyota"][i]
	c.active = c.cars[0].uid
	c.money = 48200
	person(c, "Wanjiku", "conductor", c.cars[1].uid)
	person(c, "Hassan", "driver", c.cars[1].uid, {"skill": 4, "done": 27})
	person(c, "Chebet", "driver", c.cars[2].uid, {"habit": "fast"})
	person(c, "Tito", "driver", c.cars[3].uid)
	person(c, "Zawadi", "manager", -1, {"skill": 5, "habit": "early", "ask": 430, "wage": 430})
	c.empire.turf.share = {"kasarani": 63.0, "rongai": 34.0, "limuru": 12.0, "magadi": 3.0}
	c.empire.turf.won = ["kasarani"]
	c.empire.skills.points = {"hands": 3, "ear": 2, "street": 1}
	c._round()
	await crew_page("people")
	c.empire.newcomer.hire(c, 0)
	await crew_page("people")
	c.empire.board.score = {"Otis": [9, 9], "Town FM": [7, 9], "Kevo": [4, 9]}
	c.standing.days += 1
	c._round()
	await crew_page("board")
	main.career_ui._scroll.scroll_vertical = 9999
	await snap("board_2")
	await crew_page("routes")
	c.empire.turf.won = ["kasarani", "rongai"]
	EmpireUi.moving = "mombasa"
	EmpireUi.page = "routes"
	main.career_ui.open("staff")
	await process_frame
	main.career_ui._scroll.scroll_vertical = 9999
	await snap("cities")
	main.career_ui._scroll.scroll_vertical = 0
	main.career_ui.open("record")
	await process_frame
	main.career_ui._scroll.scroll_vertical = 0
	main.career_ui._scroll.scroll_vertical = 0
	await snap("skills")
	main.career_ui.open("work")
	main.career_ui._scroll.scroll_vertical = 0
	await snap("work")
	main.career_ui.work_pressed.emit("drive")
	await play(20)
	main.player.s = Route.STAGE_S[1] - 14.0
	main.player.d = Route.LANE_OUTER
	main.player.position = main.route.point(main.player.s, main.player.d)
	main.player.yaw = main.route.yaw_at(main.player.s)
	main._cam_yaw = main.player.yaw
	await play(3)
	await snap("bay")
	main._menu()
	main.career_ui.work_pressed.emit("convoy3")
	await play(2)
	var auto := AutoDriver.new()
	auto.npc = true
	auto.main = main
	main.add_child(auto)
	main._auto = auto
	await play(60 * 22)
	main.cam_mode = 1
	await play(2)
	await snap("convoy_high")
	main.cam.position = main.player.position + Route.forward(main.player.yaw) * 9.0 + Route.right(main.player.yaw) * 4.5 + Vector3(0, 2.6, 0)
	main.cam.look_at(main.player.position - Route.forward(main.player.yaw) * 14.0)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	await snap("convoy_front")
	main.queue_free()
	await process_frame
	c.empire.turf.won = ["kasarani", "rongai"]
	EmpireUi.moving = "mombasa"
	c.empire.cities.move(c, "mombasa", "hands")
	EmpireUi.moving = ""
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	main.career_ui.open("work")
	await snap("mombasa_menu")
	main.area.open()
	await snap("mombasa_map")
	quit()
