extends SceneTree
## Checks the people and the traffic along the whole road:
## godot --fixed-fps 60 --path . -s tests/street_test.gd -- [DIR for pictures]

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


func put(s: float, d := -6.2) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.position = main.route.point(s, d)
	main.player.yaw = main.route.yaw_at(s)
	main.rules._last_s = s


func snap(id: String, s: float, d: float, high: float, at: Vector2, up := 1.0) -> void:
	if dir == "":
		return
	var c := Camera3D.new()
	main.add_child(c)
	c.fov = 50.0
	c.position = main.route.point(s, d, high)
	c.look_at(main.route.point(at.x, at.y, up))
	c.make_current()
	main.hud.visible = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.92)
	main.hud.visible = true
	main.cam.make_current()
	c.queue_free()


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	PoliceStop.always = 0
	Career.test_path = "user://street_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.career.licensed = true
	main.career_ui.work_pressed.emit("drive")
	await frames(70)
	var walkers: Walkers = main.world.find_children("*", "Walkers", true, false)[0]
	ok(walkers._people.size() > 60, "%d people walk along the road" % walkers._people.size())
	var before := {}
	put(230.0)
	for w in walkers._people:
		before[w.node.get_instance_id()] = w.node.position
	var worst := 0.0
	var stuck := 0
	var sunk := 0
	for i in 60 * 40:
		await physics_frame
		if i % 30 == 0:
			for w in walkers._people:
				if absf(w.s - 230.0) > 90.0 or w.cross >= 0:
					continue
				for t in walkers._things:
					var deep: float = t.z + (0.12 if t.z < 1.2 else -0.3) - Vector2(t.x - w.s, t.y - w.d).length()
					if deep > maxf(worst, 0.35):
						print("     at %.1f m: thing %s, person at %.2f heading %d, line %.2f, home %.2f" % [w.s, t, w.d, w.dir, w.want, w.home])
					worst = maxf(worst, deep)
				if w.node.position.y < main.route.point(w.s, w.d).y - 0.05:
					sunk += 1
	var moved := 0
	var close := 0
	for w in walkers._people:
		if absf(w.s - 230.0) < 80.0:
			close += 1
			if before[w.node.get_instance_id()].distance_to(w.node.position) > 1.0:
				moved += 1
			else:
				stuck += 1
	ok(moved > close * 0.75, "%d of %d nearby walkers got somewhere" % [moved, close])
	ok(worst < 0.35, "nobody walks through a stall or tree (deepest %.2f m)" % worst)
	ok(sunk == 0, "nobody sinks into the ground")
	var crossing := 0
	put(185.0)
	for i in 60 * 60:
		await physics_frame
		for w in walkers._people:
			if w.cross >= 0 and absf(w.d) < 8.0 and w.leg != 2:
				crossing += 1
				if crossing == 90:
					await snap("cross", 190.0, -9.5, 3.0, Vector2(206.0, -3.0))
	ok(crossing > 0, "people cross at the lights")
	await snap("walk_city", 236.0, -9.0, 2.4, Vector2(256.0, -14.5))
	put(700.0)
	await frames(200)
	await snap("walk_town", 690.0, -8.0, 2.6, Vector2(712.0, -14.0))
	put(60.0)
	await frames(60)
	await snap("stage", 66.0, -8.0, 2.2, Vector2(56.0, -13.5))
	await _cars(false, "kasarani", -1)
	await _cars(true, "rongai", -1)
	await _cars(false, "rongai", 1)
	for kind: String in ["rongai", "magadi"]:
		_herds(Route.new(false, kind))
	print("%d failed" % bad)
	quit(1 if bad else 0)


## Drives the traffic on one road with nobody in the way, and watches how it takes bumps and holes.
func _cars(back: bool, id: String, turn: int) -> void:
	var r := Route.new(back, id, turn)
	var name := "%s%s%s" % [id, " to town" if back else "", ", back road" if turn >= 0 else ""]
	var t := Traffic.new()
	root.add_child(t)
	var p := Player.new()
	p.route = r
	p.d = -30.0
	p.s = 100.0
	t.setup(r, 100.0)
	var over := {}
	var high := 0.0
	var tilt := 0.0
	var holes := [0, 0, 0]          # missed, taken slowly, taken fast
	var was := {}
	var began := {}
	for i in 60 * 260:
		p.s = 100.0 + i / 60.0 * 9.0
		if p.s > Route.LENGTH - 100.0:
			break
		t.step(1.0 / 60.0, p)
		for c in t.cars:
			if not began.has(c.node):
				began[c.node] = c.s
			var before: float = was.get(c.node, c.s)
			was[c.node] = c.s
			if absf(before - c.s) > 2.0:
				began[c.node] = c.s
				continue
			if absf(c.s - began.get(c.node, INF)) < 65.0:
				continue                    # just put on the road, far from the player
			var lift: float = c.node.position.y - r.point(c.s, 0.0).y
			high = maxf(high, lift)
			tilt = maxf(tilt, absf(c.node.rotation.x - atan(r.slope_at(c.s)) * c.dir))
			for b in Route.BUMPS:
				if (before - b) * (c.s - b) < 0.0:
					if not over.has(c.kind):
						over[c.kind] = []
					over[c.kind].append(c.v * 3.6)
			if c.dir > 0:
				for h in Route.POTHOLES:
					if (before - h.x) * (c.s - h.x) < 0.0 and absf(h.y - c.lane) < 2.2:
						var track: float = c.width * 0.42 if c.kind != "boda" else 0.0
						var hit := minf(absf(c.d - track - h.y), absf(c.d + track - h.y)) < h.z
						holes[0 if not hit else 1 if c.v < 5.5 else 2] += 1
	var fast := 0
	var words := PackedStringArray()
	for k: String in over:
		words.append("%s %d" % [k, over[k].max()])
		if over[k].max() > RoadFeel.OVER.get(k, 4.0) * 3.6 + 4.0:
			fast += 1
	ok(not over.is_empty() and fast == 0, "%s: everyone slows for the bumps, at most km/h: %s" % [name, ", ".join(words)])
	ok(high > 0.05 and high < 0.2 and tilt > 0.02 and tilt < 0.2, "%s: cars rock over bumps (lift %.2f m, tilt %.2f)" % [name, high, tilt])
	ok(holes[2] * 10 <= holes[0] + holes[1], "%s: holes missed %d, taken slowly %d, taken fast %d" % [name, holes[0], holes[1], holes[2]])
	t.queue_free()
	p.free()


## Animals stand clear of the road and of one another, on the stretches meant for them.
func _herds(r: Route) -> void:
	var h := Herds.new(r)
	root.add_child(h)
	var kinds := {}
	var close := INF
	var apart := INF
	var before: Node3D = null
	for n: MeshInstance3D in h.get_children():
		var tall := roundi(n.get_aabb().size.y * 100.0)
		kinds[tall] = kinds.get(tall, 0) + 1
		var s := 0.0
		for i in int(Route.LENGTH / 10.0) + 10:
			if r.point(i * 10.0).distance_to(n.position) < r.point(s).distance_to(n.position):
				s = i * 10.0
		close = minf(close, absf(r.locate(n.position, s).y))
		if before:
			apart = minf(apart, before.position.distance_to(n.position))
		before = n
	ok(kinds.size() >= 3 and close > 20.0 and apart > 0.7, "%s: %d animals of %d kinds, nearest %.1f m from the middle of the road, %.1f m apart" % [r.id, h.get_child_count(), kinds.size(), close, apart])
	h.free()
