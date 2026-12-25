extends SceneTree
## Night shifts and lost property: godot --headless --fixed-fps 60 --path . -s tests/night_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func trip(more := {}) -> Dictionary:
	var r := {"fares": 1700, "tips": 200, "fines": 0, "offences": [], "comfort": 80.0, "target": 1200, "carried": 25, "stages": 4, "stages_on_time": 3}
	r.merge(more, true)
	return r


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://night_test.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	_shifts()
	_lost()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _shifts() -> void:
	var c := Career.new()
	c.licensed = true
	ok(c.night.why_not(c).contains("level 2"), "a newcomer can't work at night")
	c.standing.xp = Standing.xp_for(2)
	ok(c.night.why_not(c) != "", "nor before the first day is done")
	c.finish_trip(trip())
	ok(c.night.why_not(c).contains("Finish the day"), "nor halfway through a day")
	c.finish_trip(trip())
	ok(c.night.why_not(c) == "", "after a full day the night is open")
	var before := [c.trips, c.standing.days]
	var money := c.money
	var done := c.finish_trip(trip({"night": true, "tea": 100, "cleaning": 150}))
	ok([c.trips, c.standing.days] == before and not c.way_back(c.route_now()), "a night moves neither the day nor the way back")
	ok(done.bill.has(["Tea to stay awake", -100]) and done.bill.has(["Cleaning the seats", -150]) and c.money - money - done.lost.get("money", 0) == done.net, "tea and cleaning are on the bill")
	ok(c.night.why_not(c).contains("last night"), "one night for each day")
	var fresh := NightShift.new().tired(9, 0)
	ok(c.night.tired(c.standing.days, 0) > fresh and c.night.tired(c.standing.days, 2) < c.night.tired(c.standing.days, 0), "nights in a row tire you, a better bed helps")
	c.standing.days += 1
	ok(c.night.why_not(c) == "" and c.night.in_a_row(c.standing.days) == 1, "the next night makes two in a row")
	c.standing.days += 1
	ok(c.night.tired(c.standing.days, 0) == fresh, "a night off rests you")
	c.store()
	var d := Career.new()
	d.load_save()
	ok(d.night.save() == c.night.save(), "nights come back after saving")


func _lost() -> void:
	var c := Career.new()
	c.licensed = true
	c.money = 1000
	c.lost.next = "hen"
	ok(c.finish_trip(trip({"carried": 0})).lost.is_empty() or c.lost.found == "", "an empty car finds nothing")
	c.lost.next = "hen"
	var done := c.finish_trip(trip())
	ok(c.lost.found == "hen" and done.lost.line.contains("a hen"), "a hen is left behind")
	c.finish_trip(trip())
	ok(c.lost.found == "hen", "and waits until you decide")
	var rep := c.standing.rep
	var money := c.money
	ok(c.return_lost() and c.money == money - 150 and c.standing.rep == rep + LostFound.THANKS and c.lost.told != "", "taking her back costs a little and opens a story")
	var d := Career.new()
	d.load_save()
	ok(d.lost.save() == c.lost.save() and d.lost.story == "hen", "the story comes back after saving")
	c.finish_trip(trip())
	ok(c.lost.story == "hen" and c.lost.told.contains("Madam Speaker"), "the next trip tells more")
	money = c.money
	done = c.finish_trip(trip())
	ok(c.lost.story == "" and c.lost.stories == 1 and done.lost.money == 600 and c.money == money + done.net + 600, "the last part brings a reward")
	c.lost.found = "suit"
	rep = c.standing.rep
	c.keep_lost()
	ok(c.lost.found == "" and c.standing.rep == rep - LostFound.SHAME and not c.return_lost(), "keeping something costs your name")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var l := LostFound.new()
	var n := 0
	var all := {}
	for i in 400:
		l.after_trip(20, rng)
		if l.found != "":
			n += 1
			all[l.found] = true
			l.keep()
	ok(n > 90 and n < 150 and all.size() == LostFound.THINGS.size(), "things turn up on about 3 trips in 10, all of them sooner or later (%d of 400)" % n)
	for id: String in LostFound.THINGS:
		for part: String in LostFound.THINGS[id].story:
			if part.length() > 170:
				ok(false, "too long for the result screen: " + part)
	for junk: String in ['"night":3,"lost":[]', '"night":{"last_day":900,"streak":7,"done":2},"lost":{"found":"cow","story":"hen","beat":99,"seen":["x",4],"stories":-3}']:
		var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string('{"version":2,%s}' % junk)
		f.close()
		d = Career.new()
		d.load_save()
		ok(d.night.last_day <= d.standing.days and d.lost.found == "" and d.lost.seen.is_empty() and d.lost.stories == 0 and d.lost.beat < 3, "damaged data is mended")


func _play() -> void:
	DirAccess.remove_absolute(Career.test_path)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.standing.xp = Standing.xp_for(2)
	c.trips = 2
	c.standing.days = 1
	c.lost.found = "phone"
	main.career_ui.open("work")
	var cars: int = main.traffic.cars.size()
	main.career_ui.work_pressed.emit("night")
	await frames(2)
	var run: NightRun = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is NightRun)[0]
	ok(main.night.on and main.env.sky.sky_material.panorama == Night._sky, "it is dark")
	var about: int = main.traffic.cars.filter(func(x: Dictionary) -> bool: return x.s > -9000.0).size()
	ok(about > 4 and about <= cars / 2 + 1, "the road is emptier (%d of %d)" % [about, cars])
	ok(main.radio.hour >= 22.0 and main.trip.hustle == null, "it is late, and nobody offers a side job")
	ok(main.trip.price(100) == 150, "fares are half as high again")
	await frames(400)
	ok(main.trip.aboard.size() > 5 and main.trip.aboard.all(func(a: Dictionary) -> bool: return a.has("night")), "night people get in")
	run.tired = 0.9
	run.drink()
	ok(run.tired < 0.6 and run.teas == 1, "tea wakes you up")
	# Going round a back road builds the street again.
	run.tired = 1.0
	var p: Player = main.player
	p.s = 330.0
	p.d = Route.LANE_OUTER
	p.position = main.route.point(330.0, p.d)
	p.yaw = main.route.yaw_at(330.0)
	var most := 0.0
	var off := 0.0
	for i in 600:
		p.speed = 9.0
		await physics_frame
		most = maxf(most, run._shut)
		off = maxf(off, absf(p.d - Route.LANE_OUTER))
	ok(most > 0.6 and off > 0.2, "a tired driver nods off and wanders (%.1f m)" % off)
	var hailers: Array = main.trip.hailers
	p.speed = 0.0
	hailers.assign([{"node": Vehicles.person(main.trip.rng), "s": p.s, "dest": 4, "wait": 0.0}])
	main.trip.add_child(hailers[0].node)
	p.d = Route.LANE_OUTER
	main.trip.aboard.clear()
	main.trip.traffic_ahead = true
	main.trip._hail(2.0, p)
	ok(hailers.size() == 1, "nobody gets in while you wait in a queue")
	main.trip.traffic_ahead = false
	main.trip._hail(2.0, p)
	ok(hailers.is_empty() or main.rules.signs.stop_in(p.s + p.length * 0.5, 1, 0.0) < 45.0, "but they do when you stop for them")
	var tips: int = main.trip.tips
	main.trip.comfort = 95.0
	run.got_off({"night": "nurse", "late": false})
	ok(main.trip.tips == tips + 40, "a nurse thanks a gentle driver")
	main.trip.comfort = 30.0
	for i in 20:
		run.got_off({"night": "clubber", "late": false})
	ok(run.sick > 2, "a rough ride and a clubber don't mix")
	run.sick = 1
	main.trip._finish()
	await frames(2)
	ok(c.trips == 2 and c.night.done == 1, "the shift is counted")
	main._panel_pressed()
	await frames(2)
	ok(not main.night.on and main.env.sky.sky_material.panorama != Night._sky, "and the morning comes")
	# The test driver takes a whole night home.
	c.standing.days = 2
	main.career_ui.work_pressed.emit("night")
	var auto := AutoDriver.new()
	auto.npc = true
	auto.main = main
	main.add_child(auto)
	main._auto = auto
	run = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is NightRun)[0]
	var t := 0
	while main.state != 3 and t < 40000:
		await physics_frame
		t += 1
	ok(main.state == 3 and c.night.done == 2 and c.night.streak == 2, "a whole night is driven (%d s, tired %.2f)" % [t / 60, run.tired])
