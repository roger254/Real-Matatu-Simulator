extends SceneTree
## Fill up or go, and passengers who call out: godot --headless --fixed-fps 60 --path . -s tests/fill_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func extra(kind: Variant) -> TripExtra:
	return main.trip.extras.filter(func(x: TripExtra) -> bool: return is_instance_of(x, kind))[0]


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://fill_test.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.career.licensed = true
	await _fill()
	await _requests()
	main.career_ui.work_pressed.emit("conduct")
	await frames(2)
	ok(main.trip.extras.is_empty(), "a conductor shift stays as it was")
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _fill() -> void:
	main.career_ui.work_pressed.emit("drive")
	var t: Trip = main.trip
	var f: FillOrGo = extra(FillOrGo)
	await frames(60)
	ok(not f._card_box.get_parent().visible, "no question while people get in")
	f._has_rival = true
	await frames(400)
	ok(t.aboard.size() == 9 and f._card_box.get_parent().visible, "then: %s" % f._free.text)
	ok(not f._car.is_empty() and f._car.s < main.player.s, "a matatu pulls in behind")
	var next: int = t.waiting[1].size()
	await frames(600)
	ok(t.aboard.size() > 9 and f.arrived > 0, "waiting brings more people (%d)" % t.aboard.size())
	var car: Dictionary = f._car
	ok(car.d < -9.0 and car.v < 0.5 and car.s < main.player.s - 4.0, "the matatu behind stands in the bay (%.1f, %.1f)" % [car.s - main.player.s, car.d])
	await frames(700)
	ok(f._gone and t.waiting[1].size() < next and f.lost > 0, "when it fills first, it takes people at the next stage (%d of %d)" % [f.lost, next])
	await frames(400)
	ok(car.s > main.player.s + 10.0 or car.s < -9000.0, "and drives past")
	ok(main.player.kmh() < 0.1 and absf(main.player.d + 10.1) < 0.6, "without pushing the player")
	ok(f._came <= FillOrGo.MOST, "the stage runs out of people")


func _requests() -> void:
	main.career_ui.work_pressed.emit("drive")
	var t: Trip = main.trip
	var q: Requests = extra(Requests)
	await frames(360)
	main.player.locked = true
	main.player.d = Route.LANE_OUTER
	main.player.s = 300.0
	main.player.position = main.route.point(300.0, Route.LANE_OUTER)
	main.player.speed = 0.0
	await frames(2)
	q._at = INF
	for kind: String in ["change", "where", "quiet", "window"]:
		q.ask(kind)
		t.comfort = 80.0
		var tips := t.tips
		ok(q._box.get_parent().visible, q._text.text)
		q.answer(q.now.good)
		ok(t.comfort > 80.0 and t.tips >= tips and q.now.is_empty() and not q._box.get_parent().visible, "a good answer pleases")
		q.ask(kind)
		t.comfort = 80.0
		if kind == "change":
			q.answer(q.now.due.find(q.now.due.min()))
		else:
			q.answer(1 - q.now.good)
		ok(t.comfort < 80.0, "a bad one doesn't")
	q.ask("loud")
	t.comfort = 80.0
	var had := t.tips
	await frames(2)
	q.ask("loud")
	await process_frame
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = q._buttons[0].get_global_rect().get_center()
	t.comfort = 80.0
	root.push_input(e, true)
	ok(t.tips == had + 20 and t.comfort < 80.0, "loud music: a tip from one, less comfort for all")
	q.ask("stop")
	var n := t.aboard.size()
	for i in 40:
		q.step(1.0 / 60.0, main.player)
	ok(t.aboard.size() == n - 1 and q.now.is_empty() and t.tips >= had + 50, "Shukisha hapo: stopping lets one off for a tip")
	q.ask("quiet")
	var was := q.ignored
	for i in 1250:
		q.step(1.0 / 60.0, main.player)
	ok(q.ignored == was + 1 and q.now.is_empty(), "no answer is an answer too")
	ok(q.result().helped >= 5, "the trip knows how many were helped")
