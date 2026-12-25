extends SceneTree
## Setting the fare, and passenger comments: godot --headless --fixed-fps 60 --path . -s tests/fare_test.gd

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
	Career.test_path = "user://fare_test.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	_rules()
	_comments()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _rules() -> void:
	var b := FareBoard.new()
	ok(b.leaving(1.0) == 0.0, "nobody minds the normal fare")
	b.level = 2
	ok(b.leaving(1.0) > 0.25 and b.leaving(FareBoard.worth(true, false)) == 0.0, "a higher fare is fine at rush hour, not at noon")
	b.level = 3
	ok(b.leaving(1.0) > 0.7 and b.leaving(FareBoard.worth(true, true)) < 0.2, "a very high one only nearly works in a wet rush hour")
	b.after_trip(trip({"overpriced": true}))
	b.level = 1
	ok(b.grudge == 2 and b.leaving(1.0) > 0.0, "people remember")
	b.after_trip(trip())
	b.after_trip(trip())
	ok(b.grudge == 0, "and forget after fair trips")
	var n := 0
	for i in 200:
		n += int(FareBoard.rush(i))
	ok(n > 50 and n < 110 and not FareBoard.rush(0) and not FareBoard.rush(1), "rush hour comes about four times in ten (%d of 200)" % n)
	var s := Standing.new()
	ok(s.after_trip(trip({"cheap": true, "stages_on_time": 0})).rep == 2 and s.after_trip(trip({"argued": 6, "stages_on_time": 0})).rep == -2, "cheap rides help your name, quarrels hurt it")


func _comments() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var c := Comments.new()
	var first := c.after_trip(trip({"wrong": 2, "comfort": 95.0}), rng)
	print("     " + Comments.line(first))
	ok(first[1] == 1 and first[2] in Comments.SAID.wrong[1], "the worst thing is said first")
	ok(c.count == 3 and c.latest.size() == 3, "three people comment")
	for i in 30:
		c.after_trip(trip({"comfort": 95.0, "stages_on_time": 4, "helped": 2}), rng)
	ok(c.latest.size() == Comments.KEEP and c.rating() > 4.0, "good trips are rated %.1f" % c.rating())
	var texts := c.latest.slice(0, 3).map(func(x: Array) -> String: return x[2])
	ok(texts[0] != texts[1] and texts[1] != texts[2], "nobody repeats the one before")
	ok(c.after_trip({"comfort": 100.0}, rng).is_empty(), "an empty car gets none")
	for t: String in Comments.SAID:
		for l: String in Comments.SAID[t][1]:
			ok(l.length() < 80, "short enough: " + l) if l.length() >= 80 else null
	var a := Career.new()
	a.licensed = true
	a.pick_fare(3)
	a.finish_trip(trip({"overpriced": true, "argued": 3}))
	var d := Career.new()
	d.load_save()
	ok(d.fares.save() == a.fares.save() and d.comments.save() == a.comments.save() and d.comments.count == 3, "both come back after saving")
	for junk: String in ['"fares":7,"comments":[]', '"fares":{"level":99,"grudge":-4},"comments":{"latest":[1,["a"],["a",9,"b"]],"count":"x"}']:
		var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string('{"version":2,%s}' % junk)
		f.close()
		d = Career.new()
		d.load_save()
		ok(d.fares.level < 4 and d.fares.grudge == 0 and d.comments.rating() == 0.0, "damaged data is mended")


func _play() -> void:
	DirAccess.remove_absolute(Career.test_path)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.licensed = true
	c.trips = 4
	FareBoard.force = 0
	c.pick_fare(3)
	main.career_ui.open("work")
	main.career_ui.work_pressed.emit("drive")
	var t: Trip = main.trip
	ok(t.price(100) == 170, "everyone pays the chosen fare")
	await frames(300)
	var run: FareRun = t.extras.filter(func(x: TripExtra) -> bool: return x is FareRun)[0]
	ok(run.argued > 2 and t.aboard.size() + run.argued == 9 and t.waiting[0].is_empty(), "%d of 9 walk away from a very high fare" % run.argued)
	ok(run.result().overpriced, "and it counts as too much")
	t._finish()
	await frames(2)
	# Now and then all nine walk away, and an empty trip leaves neither.
	ok(c.fares.grudge == (2 if t.carried > 0 else 0) and c.comments.count == (3 if t.carried > 0 else 0), "the trip leaves a grudge and comments")
	main._panel_pressed()
	FareBoard.force = 1
	c.pick_fare(2)
	main.career_ui.work_pressed.emit("drive")
	ok(main.trip.waiting[0].size() == 11, "rush hour brings a crowd")
	run = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is FareRun)[0]
	c.fares.grudge = 0
	await frames(400)
	ok(run.argued == 0 and main.trip.aboard.size() == 11, "who pays a higher fare without a word")
	main.career_ui.open("record")
	await frames(2)
	FareBoard.force = -1
