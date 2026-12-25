extends SceneTree
## Reputation, levels, the plan for the day and wrong passengers:
## godot --headless --fixed-fps 60 --path . -s tests/standing_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func fresh() -> Career:
	PoliceStop.always = 0
	Career.test_path = "user://standing_test.json"
	DirAccess.remove_absolute(Career.test_path)
	return Career.new()


func trip(more := {}) -> Dictionary:
	var r := {"fares": 1700, "tips": 200, "fines": 0, "offences": [], "comfort": 95.0, "target": 1200, "carried": 25, "stages": 4, "stages_on_time": 4}
	r.merge(more, true)
	return r


func _initialize() -> void:
	_rules()
	_days()
	_saving()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _rules() -> void:
	var s := Standing.new()
	ok(s.price(25000) == 25000 and s.level() == 1, "a newcomer pays full price at level 1")
	ok(s.after_trip(trip()).rep == 3 and s.rep == 33, "a gentle trip on time raises reputation")
	ok(s.after_trip(trip({"wrong": 2})).rep == 3 - 6, "wrong passengers cost more than a good trip earns")
	ok(s.after_trip(trip({"passed": 2, "comfort": 30.0, "stages_on_time": 0})).rep == -5, "so do missed stops and rough driving")
	ok(s.after_trip({"comfort": 100.0, "stages": 4, "stages_on_time": 4}).rep == 0, "driving about empty earns no name")
	s.rep = 2
	ok(s.after_trip(trip({"wrong": 14})).rep == -2 and s.rep == 0, "it stops at nothing")
	s.rep = 99
	s.after_trip(trip())
	ok(s.rep == 100 and s.next_tier().is_empty() and s.price(25000) == 22000, "the best name takes 12% off")
	var last := 1.0
	var waits := -9
	for t: Array in Standing.TIERS:
		s.rep = t[0]
		ok(1.0 - s.tier()[2] <= last and s.tier()[3] > waits, "%s: better than the one below" % s.label())
		last = 1.0 - s.tier()[2]
		waits = s.tier()[3]
	var x := Standing.new()
	x.xp = Standing.xp_for(4) - 1
	ok(x.level() == 3 and x.after_trip(trip()).note.contains("Rongai") and x.level() == 4, "level 4 opens Rongai and says so")
	for id: String in Route.ALL:
		var away := Riders.off_route(id)
		ok(away.size() >= 4 and away.all(func(n: String) -> bool: return not n in Route.ALL[id].names), "places off the route to " + id)


func _days() -> void:
	var c := fresh()
	c.licensed = true
	var n := 0
	for i in 7:
		c.finish_shift(0.8, 0)
	while not c.buy_car(CarData.FIRST, true) and n < 60:
		c.finish_trip(trip())
		n += 1
	print("     own matatu after %d trips: level %d, reputation %d, loan %d" % [n, c.standing.level(), c.standing.rep, c.cars[0].loan])
	ok(c.cars[0].loan < 15000, "a good name made it cheaper")
	if c.way_back(Route.FIRST):
		c.finish_trip(trip())
	var more := 0
	while not c.route_open("rongai") and more < 40:
		c.finish_trip(trip())
		c.finish_trip(trip())
		more += 2
	print("     Rongai %d trips later" % more)
	ok(more > 0 and more <= 12, "Rongai opens some trips after the first matatu")
	var day := c.standing.days
	c.pick_route("rongai")
	c.finish_trip(trip())
	c.pick_route(Route.FIRST)
	ok(c.route_now() == "rongai" and c.standing.days == day, "the route can't change before you are back")
	c.finish_trip(trip())
	c.pick_route(Route.FIRST)
	ok(c.route_now() == Route.FIRST and c.standing.days == day + 1, "a new day, a new choice")


func _saving() -> void:
	var c := fresh()
	c.standing.rep = 71
	c.standing.xp = 500
	c.standing.days = 9
	c.pick_riders(true)
	var d := Career.new()
	d.load_save()
	ok(d.standing.save() == c.standing.save(), "standing comes back after saving")
	for junk: String in ["7", "[]", '{"rep":"x","xp":-5,"days":null,"anyone":3}', '{"rep":900}']:
		var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string('{"version":2,"trips":20,"shifts":6,"trust":9,"standing":%s}' % junk)
		f.close()
		d = Career.new()
		d.load_save()
		ok(d.standing.rep >= 0 and d.standing.rep <= 100 and d.standing.xp >= 0 and not d.standing.anyone, "a damaged standing is mended: " + junk)
	var g := FileAccess.open(Career.test_path, FileAccess.WRITE)
	g.store_string('{"version":2,"trips":20,"shifts":6,"trust":9}')
	g.close()
	d = Career.new()
	d.load_save()
	ok(d.standing.rep == 48 and d.standing.level() == 3 and d.standing.days == 10, "a save from 0.5.0 keeps credit for its trips")


func _start(main: Node, anyone: bool) -> void:
	main.career.standing.anyone = anyone
	main.career_ui.work_pressed.emit("drive")


func _play() -> void:
	fresh()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.career.licensed = true
	_start(main, false)
	var t: Trip = main.trip
	ok(t.riders.waiting[0].size() > 0 and t.riders.waiting[4].is_empty(), "wrong passengers wait at the stages, none at the last")
	ok(not t.riders._panel.visible, "no question while the right ones get in")
	await frames(420)
	ok(t.aboard.size() == 9 and t.riders.wrong == 0, "only people for the route get in by themselves")
	ok(t.riders._panel.visible, "then the choice is offered: " + t.riders._words.text)
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = t.riders._button.get_global_rect().get_center()
	var had := t.fares
	root.push_input(e, true)
	await frames(2)
	ok(t.riders.wrong == 1 and t.aboard.size() == 10 and t.fares == had + Route.fare(4) + 30, "a tap takes one, who pays more")
	main._pause()
	ok(not t.riders._panel.is_visible_in_tree(), "the question hides on pause")
	main._panel_pressed()
	var who: Dictionary = t.aboard[-1]
	ok(who.dest == 4 and who.has("wrong"), "and sits to the end")
	var tips := t.tips
	t._drop(who, main.player)
	ok(t.tips == tips and main.hud._msg.text.contains("This isn't"), "then gets off angry, without a tip")
	_start(main, true)
	await frames(600)
	t = main.trip
	ok(t.riders.wrong > 0 and t.waiting[0].is_empty() and not t.riders._panel.visible, "on an anyone day they get in without asking (%d)" % t.riders.wrong)
	var rep: int = main.career.standing.rep
	var n := t.riders.wrong
	t._finish()
	ok(main.state == 3 and main.career.standing.rep <= rep - 3 * n + 3, "the bill for it comes at the end")
	await frames(3)
	main._panel_pressed()
	main.career.standing.rep = 90
	_start(main, false)
	await frames(1)
	ok(main.trip.waiting[0].size() + main.trip.aboard.size() == 12, "a famous driver finds more people waiting")
	await frames(400)
	ok(main.trip.aboard.size() >= 12, "and they are all in just as soon")
