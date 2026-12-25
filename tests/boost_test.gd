extends SceneTree
## Double XP for optional tasks: godot --headless --fixed-fps 60 --path . -s tests/boost_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func trip(boosted: bool) -> Dictionary:
	return {"fares": 1700, "tips": 100, "fines": 0, "offences": [], "comfort": 95.0, "target": 1200, "carried": 25, "stages": 4, "stages_on_time": 4, "knocks": 0, "time": 240.0, "boosted": boosted}


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://boost_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_rules()
	_mum()
	_others()
	_saved()
	await _drive()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _rules() -> void:
	var b := Boost.new()
	ok(not b.on() and not b.step(1.0), "off at first")
	b.add(1)
	ok(b.on() and b.clock() == "1:00", "a minute is on the clock")
	ok(not b.step(59.0) and b.step(2.0) and not b.on(), "it says so once when it runs out")
	b.add(125)
	ok(b.clock() == "2:05:00", "hours are readable")
	var c := Career.new()
	var plain := c.finish_trip(trip(false))
	var money := c.money
	var twice := c.finish_trip(trip(true))
	ok(plain.standing.xp == 45 and twice.standing.xp == 90 and twice.standing.more == 45, "a boosted trip teaches twice as much")
	ok(c.standing.xp == 135 and plain.net == twice.net and c.money - money >= twice.net, "and pays the same")
	c.finish_shift(1.0, 0, 9, false, true)
	ok(c.last_shift.xp == Standing.SHIFT_XP * 2, "a shift too")


func _mum() -> void:
	for part: int in [1000, 200, 70]:
		var c := Career.new()
		c.trips = 5
		c.money = 5000
		while c.story.family.step == 0:
			c.story.family.send(c, part)
		ok(is_equal_approx(c.story.boost.left, 3600.0), "Mum's first plan gives an hour, sent %d at a time" % part)
	var c := Career.new()
	c.money = 500
	ok(c.story.family.minutes(200) == 12, "the button can say 12 minutes for 200")
	c.story.family.send(c, 1000)
	ok(not c.story.boost.on() and c.money == 500, "nothing for money you don't have")
	c.story.family.step = Family.PLANS.size()
	ok(c.story.family.minutes(200) == 0, "nothing more once every plan is paid")


func _others() -> void:
	var c := Career.new()
	c.money = 5000
	c.lost.found = "bag"
	c.return_lost()
	ok(c.story.boost.left == Boost.LOST * 60.0, "taking a bag back")
	c.lost.found = "hen"
	c.keep_lost()
	ok(c.story.boost.left == Boost.LOST * 60.0, "but not keeping a hen")
	c.story.boost.left = 0.0
	c.story.chama.join(c, 100)
	for i in Chama.ROUND * 4:
		if c.story.chama.due():
			c.story.chama.pay(c)
		c.story.chama.after_work(c, c.story.told)
	ok(not c.story.chama.on and c.story.boost.left == Boost.CHAMA * 60.0, "a savings round without missing")
	c.story.boost.left = 0.0
	c.story.jobs.slots.assign([{"id": "eggs", "done": 2, "pay": 320}])
	c.story.jobs.collect(c, "eggs")
	ok(not c.story.boost.on(), "crew jobs pay money only")


func _saved() -> void:
	var c := Career.new()
	c.story.boost.add(7)
	c.store()
	var d := Career.new()
	d.load_save()
	ok(d.story.boost.left == 420.0, "it is saved")
	for x: Variant in [null, 5.0, {}, {"left": "x"}, {"left": -4.0}, {"left": NAN}]:
		d.story.boost.restore(x)
		ok(d.story.boost.left == 0.0, "a damaged save has none: %s" % str(x))


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _drive() -> void:
	DirAccess.remove_absolute(Career.test_path)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await ticks(5)
	main.opening = null
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	c.trips = 3
	c.opened = true
	var b := c.story.boost
	b.add(1)
	await ticks(60)
	ok(b.left == 60.0, "the clock stands still in the menu")
	main._on_work("drive")
	await ticks(5)
	if main.state != main.DRIVING:
		main._on_start()
	await ticks(120)
	ok(main.state == main.DRIVING and b.left < 59.0 and main.trip.boosted, "and runs on a paid trip")
	ok(main.hud._boost.visible and main.hud._boost.text.contains("0:5"), "the time left is on the screen")
	TripSave.put(main)
	ok(TripSave.peek(c).get("boosted") == true, "a trip that waits keeps it")
	main._pause()
	var was := b.left
	await ticks(60)
	ok(b.left == was, "a pause stops the clock")
	main._back()
	await ticks(5)
	b.left = 0.05
	await ticks(10)
	ok(not b.on() and not main.hud._boost.visible and main.trip.boosted, "it runs out, and the trip still counts")
	main.trip.finished.emit({"fares": 900, "tips": 0, "fines": 0, "offences": [], "comfort": 95.0, "target": 800, "carried": 10, "stages": 4, "stages_on_time": 4, "knocks": 0, "time": 200.0})
	ok(c.standing.xp == 60, "the trip counted double (%d)" % c.standing.xp)
	main.free()
