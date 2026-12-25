extends SceneTree
## The phone, story and reasons to come back: godot --headless --fixed-fps 60 --path . -s tests/story_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func fresh(money := 0) -> Career:
	Career.test_path = "user://story_test.json"
	DirAccess.remove_absolute(Career.test_path)
	var c := Career.new()
	c.money = money
	return c


func trip(more := {}) -> Dictionary:
	var r := {"fares": 1700, "tips": 100, "fines": 0, "offences": [], "comfort": 95.0, "target": 1200, "carried": 25, "stages": 4, "stages_on_time": 4, "knocks": 0, "time": 240.0}
	r.merge(more, true)
	return r


func again() -> Career:
	var c := Career.new()
	c.load_save()
	return c


func _initialize() -> void:
	_jobs()
	_family()
	_chama()
	_damage()
	await _screens()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _jobs() -> void:
	var c := fresh()
	c.finish_shift(1.0, 0, 9)
	var j := c.story.jobs
	ok(j.slots.size() == 3 and j.slots.all(func(s: Dictionary) -> bool: return CrewJobs.JOBS[s.id][5] == "shift"), "a conductor gets three conductor jobs after the first shift")
	c.finish_shift(1.0, 0, 9)
	c.finish_shift(1.0, 0, 9)
	ok(j.ready() == 3, "good shifts finish them")
	var had := c.money
	var id: String = j.slots[0].id
	var pay: int = j.slots[0].pay
	j.collect(c, id)
	ok(c.money == had + pay and j.slots.size() == 2, "collecting pays once")
	j.collect(c, id)
	ok(c.money == had + pay, "and only once")
	c.finish_shift(0.0, 0, 0)
	ok(j.slots.size() == 3, "a new one comes the next morning")
	c = fresh()
	c.licensed = true
	j = c.story.jobs
	j.morning(c)
	ok(j.slots.size() == 3 and not j.slots.any(func(s: Dictionary) -> bool: return s.id == "explore"), "a hired driver gets driving jobs only")
	j.slots.assign([{"id": "eggs", "done": 0, "pay": 250}, {"id": "clean", "done": 0, "pay": 300}])
	c.finish_trip(trip({"comfort": 60.0}))
	ok(j.slots[0].done == 0 and j.slots[1].done == 1, "each job counts its own thing")
	c.finish_trip(trip({"carried": 0}))
	ok(j.slots[1].done == 1, "driving about empty finishes nothing")
	for i in 20:
		c.finish_trip(trip({"comfort": 60.0}))
	ok(j.slots.any(func(s: Dictionary) -> bool: return s.id == "eggs"), "an unfinished job never runs out")
	var before := j.slots.map(func(s: Dictionary) -> String: return s.id)
	j.swap(c, "eggs")
	ok(j.slots.size() == 3 and not j.slots.any(func(s: Dictionary) -> bool: return s.id == "eggs") and j.swaps == 0, "one can be turned down (%s)" % [before])
	ok(again().story.jobs.save() == j.save(), "jobs come back after saving")


func _family() -> void:
	var c := fresh(5000)
	var f := c.story.family
	ok(not f.calling(c), "Mum gives you time to settle in")
	c.finish_shift(1.0, 0, 5)
	c.finish_shift(1.0, 0, 5)
	ok(f.calling(c), "then she rings")
	var tips := c.tip_factor()
	var had := c.money
	ok(f.send(c, 200) == 200 and f.saved == 200 and c.money == had - 200, "money goes home")
	ok(f.send(c, 5000) == 800 and f.step == 1 and f.saved == 0, "never more than the plan needs")
	ok(is_equal_approx(c.tip_factor(), tips + Family.TIPS), "a finished plan raises tips")
	c.money = 10
	ok(f.send(c, 200) == 0 and c.money == 10, "nothing goes without money")
	ok(again().story.family.save() == f.save(), "home comes back after saving")
	c.money = 999999
	while not f.finished():
		f.send(c, 20000)
	ok(f.sent == Family.PLANS.reduce(func(n: int, p: Array) -> int: return n + p[1], 0) and f.message() != "" and f.send(c, 200) == 0, "it ends when everything is paid for")


func _circle(c: Career, pay: bool) -> void:
	var g := c.story.chama
	while g.on:
		if pay:
			g.pay(c)
		var told: Array[String] = []
		g.after_work(c, told)


func _chama() -> void:
	var c := fresh(1000)
	var g := c.story.chama
	ok(not g.join(c, 300), "big pots need trust")
	ok(g.join(c, 100), "the small one is open")
	_circle(c, true)
	ok(c.money == 1040 and g.trust == 3 and g.circles == 1, "paying every round gives it all back and a little more")
	for i in 30:
		c.money = 5000
		g.trust = 3
		g.join(c, 300)
		_circle(c, false)
		var worst := c.money + g.trust * 0 - g.owed
		if worst != 5000 or g.trust != 0:
			ok(false, "never paying is no way to get rich: %d, owed %d" % [c.money, g.owed])
		g.settle(c)
	ok(not g.on and g.owed == 0 and c.money == 5000, "never paying gains nothing in 30 circles, and costs all the trust")
	ok(g.join(c, 100), "trust can be earned back from nothing")
	g.pay(c)
	ok(again().story.chama.save() == g.save(), "the group comes back after saving")


func _damage() -> void:
	for junk: String in ["7", "[]", "null", '{"slots":[{"id":"eggs","done":-9},{"id":"eggs"},{"id":3},4],"swaps":"x"}', '{"step":99,"saved":-4,"read":"a"}', '{"on":true,"stake":7,"order":[0,0,1,2],"turn":44,"trust":-1}']:
		var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string('{"version":2,"trips":20,"shifts":6,"crew_jobs":%s,"family":%s,"chama":%s}' % [junk, junk, junk])
		f.close()
		var c := again()
		c.licensed = true
		c.finish_trip(trip())
		ok(c.story.family.message() != "" and c.story.jobs.slots.size() == 3 and not c.story.chama.on, "a damaged phone is mended: " + junk.left(30))


func _screens() -> void:
	fresh()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await physics_frame
	var c: Career = main.career
	var ui: CareerUi = main.career_ui
	ok(PhoneUi.tab(c).is_empty(), "no phone before the first shift")
	c.licensed = true
	c.money = 9000
	for i in 6:
		c.finish_trip(trip())
	for a: Array in PhoneUi.APPS:
		PhoneUi.app = a[0]
		ui.open("phone")
		await process_frame
		ok(ui._list.get_child_count() > 1, "the %s app opens" % a[1])
	c.story.chama.join(c, 100)
	ui.open("phone")
	await process_frame
	ok(ui._list.get_child_count() > 1, "and a running chama")
