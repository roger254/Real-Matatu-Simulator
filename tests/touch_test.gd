extends SceneTree
## Checks the real on-screen controls: godot --headless --fixed-fps 60 -s tests/touch_test.gd

var bad := 0


func _initialize() -> void:
	_run()


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func touch(main: Node, pad: String, finger: int, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.pressed = down
	e.position = main.hud._pads[pad].get_global_rect().get_center()
	main.hud._input(e)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://touch_test.json"
	DirAccess.remove_absolute(Career.test_path)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	ok(main.state == 0 and main.career_ui.visible, "opens on the career screen")
	main.career.licensed = true
	var p: Player = main.player
	ok(p.kmh() == 0.0, "matatu waits at the stage")
	main.career_ui.work_pressed.emit("drive")
	p = main.player
	await frames(400)
	ok(main.trip.aboard.size() == 9, "nine passengers board while parked")
	touch(main, "gas", 0, true)
	await frames(90)
	ok(p.kmh() > 12.0, "green button drives (%d km/h)" % p.kmh())
	var d0 := p.d
	touch(main, "right", 1, true)
	await frames(60)
	ok(p.d > d0 + 0.5, "right arrow steers right with two fingers down")
	touch(main, "right", 1, false)
	touch(main, "left", 1, true)
	d0 = p.d
	await frames(110)
	ok(p.steer < -0.5, "left arrow steers left")
	touch(main, "left", 1, false)
	touch(main, "gas", 0, false)
	touch(main, "brake", 0, true)
	await frames(240)
	ok(p.speed < 0.0, "holding the red button stops, then reverses")
	touch(main, "brake", 0, false)
	touch(main, "pause", 2, true)
	touch(main, "pause", 2, false)
	ok(main.state == 2, "pause button pauses")
	var at := p.s
	await frames(60)
	ok(p.s == at, "nothing moves while paused")
	main.hud._panel_box.get_child(-2).pressed.emit()      # the last one stops the trip
	ok(main.state == 1, "carries on after a pause")
	print("%d failed" % bad)
	quit(1 if bad else 0)
