extends SceneTree
## Police stops, papers and condition, standing passengers and close calls:
## godot --headless --fixed-fps 60 --path . -s tests/police_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func until(f: Callable, most: int) -> bool:
	for i in most:
		if f.call():
			return true
		await physics_frame
	return f.call()


func ids() -> Array:
	return main.rules.caught.map(func(o: Dictionary) -> String: return o.id)


## A drive with this many on board, coming up to the police.
func approach(people: int, kmh: float, always := 1) -> void:
	PoliceStop.always = always
	main.career_ui.work_pressed.emit("drive")
	await frames(2)
	for w: Dictionary in main.trip.hailers:
		w.node.queue_free()
	main.trip.hailers.clear()
	var rng := RandomNumberGenerator.new()
	main.trip.aboard.clear()
	for i in people:
		var who := Vehicles.person(rng)
		main.trip.aboard.append({"dest": 4, "late": false, "paid": 60, "seat": i + 1, "look": who.mesh, "size": 1.0, "standing": i >= main.trip.seats})
		who.free()
	main.trip.next_stage = 3
	for i in Route.STAGE_S.size() - 1:
		main.rules._cameras[i] = true
	main.player.shove(Route.POLICE_S - 150.0, Route.LANE_OUTER)
	main.rules._last_s = main.player.s
	main.player.speed = kmh / 3.6
	main._fill_road()


func _initialize() -> void:
	Career.test_path = "user://police_test.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.career.licensed = true
	_papers()
	_bill()
	await _hired()
	await _own()
	await _drive_past()
	await _heavy()
	await _scare()
	await _tout()
	PoliceStop.always = -1
	DirAccess.remove_absolute(Career.test_path)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _papers() -> void:
	var c: Career = main.career
	c.money = 90000
	c.trust = Career.TRUST_NEEDED
	ok(c.buy_car(CarData.FIRST, false), "a car of your own")
	var car := c.active_car()
	var rw := c.roadworthy
	ok(rw.risk(c, car) == 0, "a new car passes every check")
	rw._cars[car.uid] = {"cover": 0, "tyres": 90.0, "light": true, "belts": 2}
	ok(rw.risk(c, car) == 1000 + 500 + 200 + 200, "each miss has its own fine (%d)" % rw.risk(c, car))
	ok(c.mods(car).grip < 1.0, "worn tyres hold the road less")
	c.store()
	var again := Career.new(c.path)
	again.load_save()
	ok(again.roadworthy.risk(again, again.active_car()) == 1900, "it is saved")
	var had := c.money
	for id: String in ["insurance", "tyres", "lights", "belts"]:
		ok(c.put_right(car.uid, id), "%s can be put right" % id)
	ok(rw.risk(c, car) == 0 and had - c.money == 800 + 900 + 150 + 160, "for KSh %d" % (had - c.money))
	ok(not c.put_right(car.uid, "tyres"), "and nothing is sold twice")
	main.career_ui.open("work")
	for i in Roadworthy.COVER:
		rw.after_trip(car, {"night": false})
	ok(rw.of(car).cover == 0, "insurance runs out after %d trips" % Roadworthy.COVER)
	rw.mend(car, "insurance")
	rw._cars[car.uid] = {"cover": 20, "tyres": 0.0, "light": false, "belts": 0}
	rw.after_trip(car, {"strain": 4.0})
	ok(rw.of(car).tyres == 9.0, "people standing wear the tyres")


func _bill() -> void:
	# The same trip in the owner's matatu with and without people standing.
	var sums := []
	for extra: int in [0, 300]:
		var c := Career.new("user://police_bill.json")
		c.licensed = true
		var r := {"fares": 1000 + extra, "tips": 0, "fines": 0, "offences": [], "knocks": 0, "carried": 20, "comfort": 60.0, "time": 200.0, "target": 1200, "standing_fares": extra, "standing": 4 if extra else 0, "strain": 2.0 if extra else 0.0}
		sums.append(c.finish_trip(r))
		DirAccess.remove_absolute("user://police_bill.json")
	ok(sums[1].net - sums[0].net == 300, "the owner never sees what standing people pay: %d and %d" % [sums[0].net, sums[1].net])
	ok(sums[1].standing.rep < sums[0].standing.rep, "but people talk")


func _hired() -> void:
	main.career.drive_car(-1)
	await approach(16, 50.0)
	ok(await until(func() -> bool: return main.police.state == PoliceStop.ASKED, 400), "an officer waves you down")
	main.police.pull_over()
	ok(await until(main.police.busy, 900), "the car is guided to the side")
	ok(absf(main.player.d - PoliceStop.SIDE) < 0.9 and main.player.speed == 0.0, "and stands there (%.1f)" % main.player.d)
	ok(main.police.rows.map(func(x: Dictionary) -> String: return x.id) == ["papers", "load", "speed"], "a hired driver: only passengers and speed")
	var clock: float = main.trip.time
	ok(await until(func() -> bool: return main.police._steps[main.police._step].id == "result", 60 * 40), "the officer walks all the way round")
	ok(main.trip.time == clock, "the clock waits")
	ok(ids() == ["overload"] and main.police.fines() == 300, "two too many: %s" % [main.rules.caught])
	main.police.release()
	ok(main.trip.aboard.size() == 14, "those who stood get off")
	await frames(30)
	ok(main.hud._game.visible and not main.police._list.visible and main.player._body.visible, "and you drive again")
	main.player.shove(Route.POLICE_S + 20.0, Route.LANE_OUTER)
	ok(await until(func() -> bool: return main.police.state == PoliceStop.OFF, 900), "the officers go back to their post")


func _own() -> void:
	main.career.roadworthy.forget(main.career.cars[0].uid)
	main.career.drive_car(main.career.cars[0].uid)
	await approach(12, 50.0)
	await until(func() -> bool: return main.police.state == PoliceStop.ASKED, 400)
	main.police.pull_over()
	await until(main.police.busy, 900)
	ok(main.police.rows.size() == 7, "your own car: all seven checks")
	main._pause()
	await frames(3)
	ok(not main.police._layer.visible, "the list hides while paused")
	main._panel_pressed()
	await frames(2)
	ok(main.police._layer.visible and not main.hud._game.visible, "and comes back")
	main.police._to_result()
	await frames(2)
	ok(main.police.fines() == 0 and main.police._go.is_inside_tree(), "all in order, no receipt %s" % [main.police.rows])
	main.police._go.pressed.emit()
	ok(ids().is_empty(), "and no offences")
	main.career.roadworthy.of(main.career.active_car()).light = true
	await approach(12, 50.0)
	await until(func() -> bool: return main.police.state == PoliceStop.ASKED, 400)
	main.police.pull_over()
	await until(main.police.busy, 900)
	main.police._to_result()
	ok(ids() == ["lights"] and main.police.fines() == 200, "a broken light has its own fine")
	main.police.release()


func _drive_past() -> void:
	await approach(15, 100.0, -1)
	main.player.locked = false
	for i in 400:
		if main.police.state == PoliceStop.OFF:
			break
		main.player.speed = 27.0
		await physics_frame
	ok("ran" in ids() and "overload" in ids() and ids().any(func(x: String) -> bool: return x.begins_with("speed_")), "driving on costs more: %s" % [ids()])
	await approach(10, 50.0, 0)
	for i in 700:
		if main.police.state == PoliceStop.OFF:
			break
		main.player.speed = 13.0
		await physics_frame
	ok(ids().is_empty(), "on most trips they wave you past")


func _heavy() -> void:
	var far := []
	for load: int in [0, 6]:
		await approach(14, 70.0, 0)
		main.trip.set_physics_process(false)
		var p: Player = main.player
		p.speed = 20.0
		p.load = load
		p.locked = false
		p.in_gas = false
		p.in_brake = true
		p.brake_time = 0.0
		p.brake_cap = INF
		var from := p.s
		main.state = main.RESULT
		for i in 600:
			p.step(1.0 / 60.0)
			if p.speed <= 0.0:
				break
		far.append(p.s - from)
		main.state = main.DRIVING
	ok(far[1] > far[0] * 1.15, "a full load needs longer to stop: %.0f m and %.0f m" % far)


func _scare() -> void:
	await approach(18, 60.0, 0)
	await frames(3)
	var before: float = main.trip.comfort
	main.scare.happen()
	ok(main.trip.comfort < before - 15.0, "a close call lowers the meter (%.0f to %.0f)" % [before, main.trip.comfort])
	await frames(5)
	ok(is_instance_valid(main.scare._cabin) and not main.hud._game.visible, "you see the people inside")
	ok(main.scare._cabin._riders.size() == 18, "sitting and standing (%d)" % main.scare._cabin._riders.size())
	await frames(200)
	ok(main.hud._game.visible and main.player._body.visible and not is_instance_valid(main.scare._cabin), "and then the road again")
	ok(main.trip.scares == 1 and main.scare._rest > 0.0, "not twice in a row")
	main.scare._rest = 0.0
	main.trip.aboard.clear()
	main.scare.hit(20.0)
	ok(main.trip.scares == 1, "nobody on board, nobody scared")


func _tout() -> void:
	PoliceStop.always = -1
	main.career_ui.work_pressed.emit("conduct")
	await frames(5)
	ok(Route.POLICE_S > Route.STAGE_S[1] and Route.POLICE_S < Route.STAGE_S[2], "the police stand on the way of the shift")
	var g: ConductorGame = main.conductor
	g._stand.pressed.emit()
	g._hurry.pressed.emit()
	ok(main.otis.hurry and main.trip.let_stand > 0, "you may ask Otis to hurry and let people stand")
	for i in 12:
		main.trip.add_waiting(0)
	var stopped := false
	for i in 60 * 260:
		if main.state != main.CONDUCTING:
			break
		if main.police.busy():
			stopped = true
			if main.police._steps[main.police._step].id == "result":
				print("     ", main.police.rows)
				main.police.release()
		while not g.queue.is_empty() and g.question.is_empty():
			g.take()
		if not g.question.is_empty():
			g.choose(g.question.answer)
		await physics_frame
	ok(stopped, "they stop Otis for speeding")
	ok(g.fines > 0, "and you pay: %d, after earning %d" % [g.fines, g.pocket])
	ok(main.state == main.RESULT, "the shift ends as always")
