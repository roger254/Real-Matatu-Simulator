extends SceneTree
## Side jobs, the smooth driving streak, the nearest goal and the radio: godot --headless --fixed-fps 60 -s tests/fun_test.gd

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
	Career.test_path = "user://fun_test.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	_goals()
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	await _offers()
	await _jobs()
	await _streak()
	await _result()
	await _radio()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _goals() -> void:
	var c := Career.new()
	c.money = 1000
	c.shifts = 1
	var g := Goals.nearest(c)
	ok(g.text.contains("One more shift") and g.text.contains("licence") and absf(g.part - 0.5) < 0.001, "a conductor is told how near the licence is: " + g.text)
	c.licensed = true
	c.money = 50000
	c.trust = 3
	ok(Goals.nearest(c).text.begins_with("2 more good trips"), "a hired driver with the money needs trust")
	c.trust = 5
	ok(Goals.nearest(c).now, "and is told when the matatu can be bought")
	c.buy_car(CarData.FIRST, false)
	c.money = 1200
	g = Goals.nearest(c)
	ok(not g.now and g.text.contains("KSh\u00a0800") and g.text.contains("level 1"), "an owner hears the cheapest thing out of reach: " + g.text)
	c.money = 10000000
	ok(Goals.nearest(c).now, "a rich owner is told to go shopping")
	c.points = 0
	c.suspended = 2
	ok(Goals.nearest(c).text.begins_with("2 more shifts"), "a suspended driver hears when the licence is back")


func _offers() -> void:
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	ok(not Hustle.ready(c), "the first trip has no side jobs")
	main.career_ui._drive()
	ok(main.state == 1 and main.trip.hustle == null, "and starts at once")
	c.trips = 1
	var seen := {}
	for i in 60:
		c.trips = i + 1
		var three := Hustle.offers(c)
		if three.size() != 3 or three[0] == three[1] or three[1] == three[2] or three[0] == three[2] or three != Hustle.offers(c):
			ok(false, "three different offers that stay put")
		for id: String in three:
			seen[id] = true
	ok(seen.size() == Hustle.ALL.size(), "every side job turns up sooner or later")
	c.trips = 1
	main._menu()
	main.career_ui._drive()
	ok(main.state == 0 and main.career_ui._picking, "later trips ask first")
	TripSave.drop(main.career)
	HustleUi.go(main.career_ui, Hustle.offers(c)[0])
	ok(main.state == 1 and main.trip.hustle.id == Hustle.offers(c)[0], "and then drive with the job")


func _with(id: String) -> void:
	main.career.trips = maxi(1, main.career.trips)
	main._menu()
	TripSave.drop(main.career)
	HustleUi.go(main.career_ui, id)
	await frames(2)


func _jobs() -> void:
	var t: Trip
	await _with("express")
	t = main.trip
	ok(t.waiting[0].size() + t.aboard.size() == t.seats and t.waiting[1].is_empty() and t.waiting[2].is_empty() and t.hailers.is_empty(), "the express is full at once and nobody waits on the way")
	ok(t.waiting[0].all(func(w: Dictionary) -> bool: return w.dest == t.last_stage) and t.riders == null, "everyone goes to the end")
	await _with("")
	var accel: float = main.player.accel
	await _with("market")
	ok(main.player.accel < accel and main.trip.waiting[0].size() + main.trip.aboard.size() > 9, "market day is heavy and busy")
	await _with("eco")
	main.player.speed = 63.0 / 3.6
	await frames(2)
	ok(main.trip.hustle.lost and main.trip.hustle.bill(main.trip)[1] == 0, "going too fast loses the fuel job")
	for pair: Array in [["cake", true], ["boss", true], ["chickens", false], ["exam", false]]:
		await _with(pair[0])
		t = main.trip
		ok(t.hustle.good(t) and t.hustle.bill(t)[1] > 0, pair[0] + " starts well")
		t.jolt(4.0, "bump")
		await frames(2)
		ok(t.hustle.lost == pair[1], pair[0] + (" is lost" if pair[1] else " survives") + " after a knock")
	t.time = t.due[t.last_stage] + 1.0
	await frames(2)
	ok(t.hustle.lost, "the exam is lost when the clock runs out")
	await _with("chickens")
	main.trip.comfort = 60.0
	ok(not main.trip.hustle.good(main.trip), "chickens want a calm ride")
	await _with("fans")
	ok(main.trip.tip_times == 3, "football fans tip three times as much")


func _streak() -> void:
	await _with("")
	var t: Trip = main.trip
	var p: Player = main.player
	var s := t.streak
	t.aboard.append({"dest": 4, "late": false, "paid": 100, "seat": 1})
	for i in 7:
		s.stage(t)
	ok(s.steps == Streak.MOST and is_equal_approx(s.times(), 1.2), "the streak stops growing at x1.20")
	ok(s.paid(100) == 20 and s.extra == 20, "and adds that share of a fare")
	p.slowing = 8.0
	for i in 10:
		s.step(1.0 / 60.0, t, p)
	ok(s.steps == Streak.MOST, "a short stab at the brake is forgiven")
	for i in 10:
		s.step(1.0 / 60.0, t, p)
	ok(s.steps == 0 and s.best == Streak.MOST, "a hard brake ends it")
	p.slowing = 0.0
	p.side_force = 0.0
	s._harsh = 0.0
	p.speed = 5.0
	p.s = Route.BUMPS[0] - 0.5
	s.step(0.01, t, p)
	p.s = Route.BUMPS[0] + 0.5
	s.step(0.01, t, p)
	ok(s.steps == 1, "a bump taken slowly is a step")
	p.speed = 0.0
	p.s = Route.LIGHTS[0] - p.length * 0.5 - 4.0
	for at in range(0, 40):
		main.world.signs.time = float(at)
		if main.world.signs.lights_state(0) == "red":
			break
	s.step(0.01, t, p)
	s.step(0.01, t, p)
	ok(s.steps == 2, "waiting at a red light is one step, not many")
	t.rules._offence("red")
	s.step(0.01, t, p)
	ok(s.steps == 0, "a fine ends it")


func _result() -> void:
	await _with("chickens")
	var t: Trip = main.trip
	var c: Career = main.career
	c.money = 0
	c.trust = 0
	t.fares = 1500
	t.streak.extra = 60
	t.streak.best = 3
	t.comfort = 95.0
	t._finish()
	ok(main.state == 3 and c.money == 1500 - Trip.TARGET + 60 + t.hustle.pay, "the job and the streak are paid (%d)" % c.money)
	var words := ""
	for l: Node in main.hud._panel_box.find_children("*", "Label", true, false):
		words += l.text + "|"
	ok(words.contains("Mama with ten chickens") and words.contains("x1.12") and words.contains("deposit"), "and the bill names them and the next goal")
	main.hud.start_pressed.emit()
	ok(main.state == 0 and main.career_ui._picking and c.hustle == "", "one more trip goes straight to new offers")
	TripSave.drop(main.career)
	HustleUi.go(main.career_ui, "")
	main.trip._finish()
	main.hud.home_pressed.emit()
	ok(main.state == 0 and main.career_ui.visible and not main.career_ui._picking, "home goes to the menu")


func _radio() -> void:
	ok(Radio.best_at(6.5) == "gospel" and Radio.best_at(10.0) == "rnb" and Radio.best_at(15.5) == "hiphop" and Radio.best_at(19.0) == "benga", "each time of day has its music")
	ok(Radio.clock_text(6.5) == "6:30 am" and Radio.clock_text(12.0) == "12:00 pm" and Radio.clock_text(15.5) == "3:30 pm", "the clock reads well")
	for id: String in Radio.STATIONS:
		ok(Radio.tracks(id).size() > 0, id + " has something to play")
	ok(Radio.tracks("nothing").is_empty(), "a station without files is silent")
	main.career.trips = 2         # a morning
	await _with("")
	var r: Radio = main.radio
	await frames(3)
	ok(r._player.stream != null and r.fits(), "gospel plays in the morning")
	r.next()
	await frames(2)
	ok(not main.trip.music_fits and r.station == "rnb" and main.career.station == "gospel", "another station does not fit")
	main.hud.radio_pressed.emit()
	ok(main.career.station == "hiphop", "the button changes it, and it is remembered")
	ok(r.turn(false) and not r.turn(false) and r.turn(true), "it can be turned down and up")
	main._pause()
	await frames(2)
	ok(r._player.stream_paused, "it stops with the game")
	main.hud.start_pressed.emit()
	r.station = "off"
	r._tune()
	await frames(2)
	ok(r._player.stream == null, "and can be switched off")
	var c := Career.new()
	c.load_save()
	main.career.store()
	c.load_save()
	ok(c.station == "hiphop", "the station is saved")
