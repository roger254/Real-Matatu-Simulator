extends SceneTree
## The people at a stage and on the conductor's screen. Pictures, and the frames of a short film:
## godot --path . --resolution 1280x720 -s tests/people_shots.gd -- DIR [stage|fares] [--film]

const FPS := 24
var main: Node
var dir := ""
var film := false


func save(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.93)


func shoot(id: String, seconds: float) -> void:
	for i in 4:
		await process_frame
	await save(id)
	if film:
		for f in int(FPS * seconds):
			await save("film_%s_%04d" % [id, f])


func play(ticks: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in ticks:
		await physics_frame
	RenderingServer.render_loop_enabled = true


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	film = "--film" in args
	Career.test_path = "user://people_shots_%d.json" % OS.get_process_id()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	if "stage" in args:
		await _stage()
	if "fares" in args:
		await _fares()
	DirAccess.remove_absolute(Career.test_path)
	quit()


func _stage() -> void:
	main.career.licensed = true
	main.career_ui.work_pressed.emit("drive")
	await play(30)
	var at: float = Route.STAGE_S[1]
	main.player.s = at - 60.0
	main.hud.visible = false
	main.player.visible = false
	while main.trip.waiting[1].size() < 7:
		main.trip.add_waiting(1)
	await play(30)
	var acts := ["hail", "talk", "idle", "phone", "talk", "idle", "idle"]
	for i in main.trip.waiting[1].size():
		Vehicles.act(main.trip.waiting[1][i].node, acts[i % acts.size()])
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 45.0
	eye.position = main.route.point(at + 5.6, -8.6, 1.6)
	eye.look_at(main.route.point(at + 0.2, -13.4, 0.92))
	eye.make_current()
	await shoot("stage", 5.0)


func _fares() -> void:
	main.career_ui.work_pressed.emit("conduct")
	var g: ConductorGame = main.conductor
	await play(60)
	while main.trip.aboard.size() < 12:
		var n := Vehicles.person(main.trip.rng)
		main.trip.add_child(n)
		main.trip._board({"node": n, "dest": 2}, 70, main.player)
	if not g.question.is_empty():
		g.choose(g.question.answer)
	g.question = {}
	g._show()
	await play(200)
	await shoot("fares", 5.0)
