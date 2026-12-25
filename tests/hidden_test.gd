extends SceneTree
## Finds every hidden car on the road and drives every car in CarData.
## godot --fixed-fps 60 --path . -s tests/hidden_test.gd -- [DIR for pictures]

var bad := 0
var main: Node
var dir := ""


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir == "":
		return
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func put(s: float, d: float) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.position = main.route.point(s, d)
	main.player.yaw = main.route.yaw_at(s)
	main.rules._last_s = s


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	PoliceStop.always = 0
	Career.test_path = "user://hidden_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	var c: Career = main.career
	c.licensed = true
	c.trust = 5
	c.garages = ["depot", "yard"]
	for id: String in CarData.SPOTS:
		var spot: Dictionary = CarData.SPOTS[id]
		c.trips = spot.trips + (1 if (int(spot.trips) % 2 == 1) != spot.evening else 0)
		c.any_route = true
		c.route = spot.get("route", Route.FIRST)
		c.rongai_trips = int(spot.evening) if c.route == "rongai" else 0
		main.career_ui.work_pressed.emit("drive")
		await frames(5)
		ok(main.hidden.placed.has(id), "%s waits by the road" % id)
		if not main.hidden.placed.has(id):
			continue
		var s: float = main.hidden.placed[id]
		put(s - 9.0, -6.2)
		await frames(20)
		await snap("find_" + id)
		put(s, -6.2)
		await frames(80)
		ok(id in c.found and not main.hidden.placed.has(id), "stopping beside %s finds it" % id)
	c.route = Route.FIRST
	c.rongai_trips = 0
	for id: String in CarData.CARS:
		if not c.cars.any(func(x: Dictionary) -> bool: return x.id == id):
			c._add_car(id, 0.0)
		var mine: Dictionary = c.cars.filter(func(x: Dictionary) -> bool: return x.id == id)[0]
		mine.wear = 0.0
		c.active = mine.uid
		c.trips = 0
		main.career_ui.work_pressed.emit("drive")
		await frames(5)
		var p: Player = main.player
		ok(p.car_id == id and is_equal_approx(p.length, CarData.CARS[id].length), "%s is the car you drive" % id)
		put(1250.0, -3.3)
		for t in main.traffic.cars:
			t.s = 700.0
		for i in 60 * 7:
			var e := InputEventKey.new()
			e.keycode = KEY_UP
			e.physical_keycode = KEY_UP
			e.pressed = true
			Input.parse_input_event(e)
			await physics_frame
		print("     %s after 7 s: %d km/h, best %d" % [id, p.kmh(), CarData.CARS[id].top_speed * 3.6])
		ok(p.kmh() > 30.0, "%s drives" % id)
		await snap("drive_" + id)
	for f in DirAccess.get_files_at("res://assets/models"):
		if f.ends_with(".glb"):
			ok(_lods_match(f), "%s has as many far versions for shadows as for drawing" % f)
	print("%d failed" % bad)
	quit(1 if bad else 0)


## The renderer uses one number for both lists, so a shorter shadow list would be read past its end.
func _lods_match(file: String) -> bool:
	var scene: Node = load("res://assets/models/" + file).instantiate()
	var good := true
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh as ArrayMesh
		if m.shadow_mesh == null:
			continue
		var drawn: Array = m.get("_surfaces")
		var cast: Array = m.shadow_mesh.get("_surfaces")
		for n in drawn.size():
			good = good and drawn[n].get("lods", []).size() == cast[n].get("lods", []).size()
	scene.free()
	return good
