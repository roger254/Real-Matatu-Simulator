extends SceneTree
## Fans, horns, logbooks and design codes: godot --headless --path . -s tests/fans_test.gd

var _bad := 0


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://fans_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_codes()
	_rules()
	await _game()
	print("fans: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


func _codes() -> void:
	var c := Career.new()
	c.money = 999999
	var car := c._add_car("matatu_14", 0.0)
	ok(LiveryCode.write(c.workshop.fit(car)).length() < 5, "a plain car has a short code: " + LiveryCode.write(c.workshop.fit(car)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var good := true
	var longest := ""
	for i in 300:
		var f := c.workshop.fit(car)
		for slot: String in LiveryCode.ORDER:
			var all := LiveryCode._options(slot)
			if all.size() > LiveryCode.LETTERS.length():
				good = false
			f[slot] = all[rng.randi() % all.size()] if slot == "paint" or not Workshop.COLOUR_SLOTS.has(slot) else all[1 + rng.randi() % (all.size() - 1)]
		var code := LiveryCode.write(f)
		longest = code if code.length() > longest.length() else longest
		var back := LiveryCode.read(code.to_lower())
		for slot: String in LiveryCode.ORDER:
			good = good and back.get(slot) == f[slot]
	ok(good, "300 designs come back from their codes, such as " + longest)
	ok(LiveryCode.read("").is_empty() and LiveryCode.read("HELLO").is_empty() and LiveryCode.read(longest.left(-1) + "2").is_empty() and LiveryCode.read("<b>").is_empty(), "anything else is refused")
	var slip := 0
	for i in longest.length():
		if longest[i] != "-":
			for ch in LiveryCode.LETTERS:
				if ch != longest[i] and not LiveryCode.read(longest.left(i) + ch + longest.substr(i + 1)).is_empty():
					slip += 1
	ok(slip < 12, "nearly every single typing mistake is caught, %d were not" % slip)
	var secret := c.workshop.fit(car)
	secret.paint = "golden"
	secret.front = "bull"
	var low := c._add_car("umeme", 0.0)
	var use := LiveryCode.for_car(LiveryCode.read(LiveryCode.write(secret)), low, c.workshop)
	ok(not use.has("paint") and not use.has("front"), "a code gives no colour you have not earned and no part that does not fit")


func _rules() -> void:
	var c := Career.new()
	var car := c._add_car("matatu_14", 0.0)
	var fit := c.workshop.fit(car)
	var trip := {"carried": 20, "comfort": 95.0, "stages_on_time": 4, "stages": 4, "offences": [], "hoots": 5}
	var plain := c.fans.after_trip(car.uid, fit, trip)
	ok(plain > 10, "a good trip wins %d fans" % plain)
	for s: Array in [["graphic", "flames"], ["rims", "dish"], ["rear", "wing"], ["under", "blue"], ["horn", "benga"], ["front", "bull"]]:
		fit[s[0]] = s[1]
	ok(c.fans.after_trip(car.uid, fit, trip) > plain, "a handsome matatu wins more")
	c.fans.add(car.uid, 1000)
	ok(c.fans.after_trip(car.uid, fit, {"carried": 9, "comfort": 20.0, "offences": [1]}) < 0, "a rough trip with a fine loses some")
	ok(c.fans.waiting(car.uid) == 3 and c.fans.makes_way(car.uid), "many fans wait and make way")
	var new := c.value(car)
	c.logbook.of(car.uid).km = 9000.0
	ok(c.value(car) < new * 0.6, "a car that has gone far is worth less")
	c.logbook.after_trip(car, {"comfort": 99.0, "carried": 20, "knocks": 4}, "kasarani", 14, 0.0)
	ok(c.logbook.of(car.uid).great.size() == 1 and c.logbook.of(car.uid).scars.size() == 1, "great days and scars are written down")
	var old := c._add_car("dhahabu", 40.0)
	ok(c.logbook.of(old.uid).owners.size() == 3, "a found car has past owners")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.fans.count(car.uid) == c.fans.count(car.uid) and again.logbook.of(car.uid).great == c.logbook.of(car.uid).great and absf(again.logbook.of(car.uid).km - c.logbook.of(car.uid).km) < 0.01, "both are saved")
	c.logbook.restore({str(car.uid): {"km": "far", "great": 3, "scars": [4]}}, c.cars)
	c.fans.restore([1], c.cars)
	ok(c.logbook.of(car.uid).km == 0.0 and c.fans.count(car.uid) == 0, "broken saves do no harm")
	for id: String in Workshop.SLOTS.horn[3]:
		ok(id == "stock" or Horns.TUNES.has(id) and Horns.length(id) < 1.8, "horn %s has a tune" % id)
		if id != "stock":
			var w := Horns.wave(id)
			var peak := 0.0
			for i in 4000:
				peak = maxf(peak, absf(w.call(Horns.length(id) * i / 4000.0)))
			ok(peak > 0.3 and peak <= 1.0, "%s is loud but clean, %.2f" % [id, peak])


func _game() -> void:
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 99999
	c.trips = 3
	var car := c._add_car("matatu_14", 0.0)
	c.active = car.uid
	c.fit_parts(car.uid, {"horn": "gallop"})
	c.fans.add(car.uid, 300)
	main._on_work("drive")
	await process_frame
	var run: FanRun = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is FanRun)[0]
	ok(run._groups.size() >= 5, "%d groups of children stand by the road" % run._groups.size())
	var g: Dictionary = run._groups[0]
	main.player.s = g.s - 20.0
	main.player.d = Route.LANE_OUTER
	run.step(0.016, main.player)
	ok(g.sign.visible, "they wave when you come near")
	main._horn()
	ok(run.hoots > 0 and g.done, "a hoot wins %d fans" % run.hoots)
	var before := run.hoots
	main._horn()
	ok(run.hoots == before, "but only once")
	run._rest = 0.0
	for o in main.traffic.cars:
		o.s = -500.0
	var t: Dictionary = main.traffic.cars.filter(func(o: Dictionary) -> bool: return o.dir == 1 and o.kind == "car")[0]
	t.s = main.player.s + 15.0
	t.lane = Route.LANE_OUTER
	t.d = Route.LANE_OUTER
	main._horn()
	ok(t.lane == Route.LANE_INNER, "a driver who knows the matatu makes way")
	var ui: WorkshopUi = main.garage
	main._menu()
	ui.open(car.uid)
	ui._pick_group("share")
	var other := c.workshop.fit(car)
	other.graphic = "zebra"
	other.rims = "mesh"
	ok(ui.use_code(LiveryCode.write(other)) and ui.trial == {"graphic": "zebra", "rims": "mesh"}, "a friend's code is tried on the car")
	ok(not ui.use_code("nonsense"), "nonsense is not")
	ui.close()
