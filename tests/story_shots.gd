extends SceneTree
## Pictures of the phone and the story: godot --path . --resolution 1280x720 -s tests/story_shots.gd -- DIR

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


func app(id: String) -> void:
	PhoneUi.app = id
	main.career_ui.open("phone")
	await snap("phone_" + id)


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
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
	quit()
