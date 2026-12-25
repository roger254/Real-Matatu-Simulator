extends SceneTree
## A police stop and a close call in pictures, and as the frames of a short film:
## godot --fixed-fps 60 (15 for the film) --path . --resolution 1280x720 -s tests/police_shots.gd -- DIR [stop|bad|scare|page|tout] [--film]

const FPS := 15
var main: Node
var dir := ""
var film := false
var shots := 0


func save(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.93)


## Lets the game run without drawing. Physics keeps its own pace, so a picture can be taken at any moment.
func play(ticks: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in ticks:
		await physics_frame
	RenderingServer.render_loop_enabled = true


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	film = "--film" in args
	Career.test_path = "user://police_shots_%d.json" % OS.get_process_id()
	Weather.force = 0
	if film:
		Quality.mode = "medium"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await play(5)
	main.career.licensed = true
	main.career.opened = true
	for part: String in ["stop", "bad", "scare", "page", "tout"]:
		if part in args:
			await call("_" + part)
	DirAccess.remove_absolute(Career.test_path)
	quit()


func scene(name: String) -> Dictionary:
	return load("res://scripts/tester/scenes.gd").all().filter(func(x: Dictionary) -> bool: return x.name == name)[0]


func own() -> void:
	main.career.trust = 9
	main.career.money = 30000
	if main.career.cars.is_empty():
		main.career.buy_car(CarData.FIRST, false)


func _drive(id: String, name: String) -> void:
	var s := scene(name)
	if s.has("before"):
		s.before.call(main.career)
	main.career_ui.work_pressed.emit("drive")
	await play(3)
	s.after.call(main)
	main.career.roadworthy.seen = 0
	await _follow(id)


## A picture in the middle of every step, or every frame for the film.
func _follow(id: String) -> void:
	var step := -5
	var after := 0
	var n := 0
	for i in 60 * 80:
		var st: PoliceStop = main.police
		if st.state == PoliceStop.ASKED and Route.POLICE_S - main.player.s < 62.0:
			st.pull_over()
		if st.busy() and st._steps[st._step].id == "result" and st._t > 3.5:
			await save("%s_receipt" % id)
			st.release()
		if st.state == PoliceStop.LEAVING:
			after += 1
			main.player.locked = false
			main._auto = main.otis if after > 60 else null
			if after == 50 or after == 150:
				await save("%s_leave%d" % [id, after])
			if after > (FPS if film else 60) * 7:
				main._auto = null
				return
		if film:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/film_%s_%04d.jpg" % [dir, id, n], 0.93)
			n += 1
			continue
		await play(1)
		if st.state in [PoliceStop.ASKED, PoliceStop.PULLING] and step < -3 and Route.POLICE_S - main.player.s < 72.0:
			step = -3
			await save("%s_asked" % id)
		if st.busy() and st._step != step and st._t > 1.9 and st._path.is_empty():
			step = st._step
			await save("%s_%d_%s" % [id, step, st._steps[step].id])


func _stop() -> void:
	own()
	await _drive("stop", "Stopped, all in order")


func _bad() -> void:
	own()
	await _drive("bad", "Stopped, everything wrong")


func _scare() -> void:
	var s := scene("A close call")
	main.career_ui.work_pressed.emit("drive")
	await play(3)
	s.after.call(main)
	if film:
		for n in FPS * 4:
			await save("film_scare_%04d" % n)
		return
	for i in 5:
		await play(24)
		await save("scare_%d" % i)


func _page() -> void:
	own()
	var s := scene("Ready for a police check?")
	s.before.call(main.career)
	main.career_ui.open("work")
	s.after.call(main)
	await play(10)
	for i in 4:
		await process_frame
	await save("page")


func _tout() -> void:
	main.career_ui.work_pressed.emit("conduct")
	await play(3)
	for i in 9:
		main.trip.add_waiting(0)
	scene("As the conductor").after.call(main)
	await play(60 * 13)
	await save("tout")
