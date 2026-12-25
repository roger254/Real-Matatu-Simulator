extends SceneTree
## Pictures of the phone and the story: godot --path . --resolution 1280x720 -s tests/story_shots.gd -- DIR

var main: Node
var dir := ""
var _shot := 0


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


func app(id: String) -> void:
	PhoneUi.app = id
	main.career_ui.open("phone")
	_shot += 1
	await snap("phone_%d_%s" % [_shot, id])


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	Story.test_now = 1798185600      # Christmas Day 2026, 11:00 in Nairobi
	Career.test_path = "user://story_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	var c: Career = main.career
	c.licensed = true
	c.trust = 9
	c.money = 60000
	c.standing.xp = 700
	c.standing.rep = 60
	c.trips = 14
	c.buy_car(CarData.FIRST, false)
	c.money = 4200
	c.story.jobs.morning(c)
	c.story.jobs.slots.assign([{"id": "eggs", "done": 2, "pay": 320}, {"id": "clean", "done": 1, "pay": 390}, {"id": "tips", "done": 60, "pay": 260}])
	c.story.family.step = 2
	c.story.family.saved = 5200
	c.story.chama.trust = 3
	c.story.chama.join(c, 300)
	c.story.chama.turn = 1
	c.story.chama.order = [2, 0, 1, 3]
	await app("jobs")
	await app("home")
	await app("chama")
	c.story.weekly.turn_page()
	c.story.weekly.best = 41
	c.story.weekly.tries = 1
	await app("week")
	c.trips = 55
	c.story.titles.best_run = 7
	await app("titles")
	c.story.titles.check(c)
	await app("story")
	c.story.chapters.choose(c, 0)
	await app("story")
	c.rename(c.cars[0].uid, "Malaika")
	c.story.chapters.step = 4
	c.story.chapters.chosen = -1
	await app("story")
	c.story.chapters.finish(c)
	c.paint(c.cars[0].uid, "golden")
	c.story.comeback.job = 1200
	c.story.comeback.away = 6
	main.career_ui.open("work")
	await snap("work")
	for day: Array in [["lights", 0], ["flags", 1811851200 - 1798185600]]:
		Story.test_now = 1798185600 + int(day[1])
		main.career_ui.work_pressed.emit("drive")
		await play(20)
		main.player.s = Route.STAGE_S[1] - 38.0
		main.player.d = Route.LANE_OUTER
		main.player.position = main.route.point(main.player.s, main.player.d)
		main.player.yaw = main.route.yaw_at(main.player.s)
		main._cam_yaw = main.player.yaw
		await play(2)
		main.town._next = 0.0
		main.trip.at_stage = -1
		main.town.step(0.1)
		await snap("street_" + day[0])
		main._menu()
	main.career_ui.work_pressed.emit("drive")
	await play(5)
	c.story.told.assign([])
	c.story.jobs.slots.assign([{"id": "eggs", "done": 1, "pay": 320}, {"id": "clean", "done": 2, "pay": 390}, {"id": "tips", "done": 149, "pay": 260}])
	c.story.comeback.job = 900
	main.trip.carried = 28
	main.trip.fares = 1900
	main.trip.tips = 280
	main.trip._finish()
	await snap("result")
	quit()
