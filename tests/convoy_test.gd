extends SceneTree
## Leading the fleet to a wedding, driven for real: godot --headless --fixed-fps 60 --path . -s tests/convoy_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://convoy_test.json"
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.stage = "owner"
	c.trips = 10
	for i in 4:
		c._add_car(CarData.FIRST, 0.0)
	c.active = c.cars[0].uid
	c.money = 5000
	var v := c.empire.convoy
	ok(not v.invited(c), "nobody invites a fleet without drivers")
	for i in [1, 2, 3]:
		c.staff.append({"uid": 90 + i, "name": "Test", "role": "driver", "skill": 3, "habit": "careful", "ask": 200, "wage": 200, "mood": 70.0, "car": c.cars[i].uid, "done": 0, "lessons": 0})
	ok(v.invited(c), "with crews there is an invitation")
	main.career_ui.open("work")
	await frames(2)
	main.career_ui.work_pressed.emit("convoy3")
	await frames(2)
	ok(v.followers.size() == 3 and main.trip.free_drive and main.trip.waiting.all(func(l: Array) -> bool: return l.is_empty()), "three crews line up, and nobody waits for a ride")
	var auto := AutoDriver.new()
	auto.npc = true
	auto.main = main
	main.add_child(auto)
	main._auto = auto
	var trips := c.trips
	var overlap := false
	var n := 0
	while main.state == 1 and n < 60 * 300:
		await frames(20)
		n += 20
		for i in 3:
			overlap = overlap or v.gap_after(i, main.player) < -0.3
	print("     %d seconds, %d%% together" % [n / 60, int(v.share() * 100)])
	ok(main.state == 3 and v.led == 1, "the convoy arrives")
	ok(not overlap, "nobody drives through the one in front")
	ok(v.best >= 75, "a calm leader keeps the line together")
	ok(c.money > 5000 + 800 and c.trips == trips, "the hosts pay, and the working day is as it was")
	ok(not v.invited(c), "the next invitation takes some days")
	c.standing.days += Convoy.EVERY
	ok(v.invited(c) and v.kind() == "final", "then it is a final")
	var d := Career.new()
	d.load_save()
	ok(d.empire.convoy.led == 1 and d.empire.convoy.best == v.best, "convoys are saved")
	# A leader who races away.
	main._panel_pressed(true)
	main._auto = null
	auto.queue_free()
	main.career_ui.work_pressed.emit("convoy2")
	await frames(2)
	for i in 60 * 40:
		main.player.s = minf(main.player.s + 26.0 / 60.0, Route.STAGE_S[-1] - 60.0)
		v.step(1.0 / 60.0, main.player, main.traffic)
		main.traffic.step(1.0 / 60.0, main.player)
	ok(v.share() < 0.5, "racing away breaks the line: %d%% together" % int(v.share() * 100))
	main.career_ui.work_pressed.emit("drive")
	await frames(3)
	ok(not v.on and main._crews == 0 and not main.traffic.cars.any(func(x: Dictionary) -> bool: return x.has("own")), "the next trip is an ordinary one")
	main.queue_free()
	await process_frame
	print("%d failed" % bad)
	quit(1 if bad else 0)
