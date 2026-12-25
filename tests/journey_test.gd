extends SceneTree
## Checks the introduction: godot --headless --fixed-fps 60 -s tests/journey_test.gd
## tests/journey_shots.gd plays the first days from the first second and takes a picture of every lesson.

var bad := 0
var main: Node


func _initialize() -> void:
	_run()


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


## Waits until Otis says this, and answers everything else he says on the way.
func until(id: String, longest := 1500) -> bool:
	for i in longest:
		if main.coach.lesson == id:
			return true
		if main.coach.lesson != "":
			main.coach.understood()
		await frames(1)
	return false


func _run() -> void:
	Career.test_path = "user://journey_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_steps()
	_saves()
	_words()
	DirAccess.remove_absolute(Career.test_path)      # the licences above were saved
	await _play()
	print("journey: %s" % ("all good" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)


func _steps() -> void:
	var c := Career.new()
	ok(Journey.step(c) == "shift1" and Journey.objective(c).kind == "conduct", "a new career starts with a shift")
	ok(Journey.licence_price(c) == Career.LICENCE_COST and not c.pay_for_licence(), "nobody gets the licence without work")
	c.shifts = 1
	ok(Journey.step(c) == "shift2", "then comes a second shift")
	c.shifts = 2
	c.money = 500
	ok(Journey.step(c) == "licence" and Journey.licence_price(c) == 500, "after two shifts Otis pays the rest of the licence")
	ok(c.pay_for_licence() and c.licensed and c.money == 0, "the licence takes what the player has")
	var rich := Career.new()
	rich.shifts = 5
	rich.money = Career.LICENCE_COST + 300
	ok(rich.pay_for_licence() and rich.money == 300, "nobody pays more than the licence costs")
	ok(Journey.step(c) == "trip1", "then the first trip")
	c.trips = 2
	ok(Journey.step(c) == "dream" and Journey.objective(c).part > 0.7, "then something to save for")
	c.dream = "x"
	ok(Journey.objective(c).is_empty(), "and the first days are over")
	for id: String in Journey.STEPS:
		ok(Journey.STEPS[id][1].length() <= 110, "%s fits on the route board" % id)


func _saves() -> void:
	var c := Career.new()
	var j := c.journey
	j.known["gas"] = true
	j.off = true
	var k := Journey.new()
	k.restore(JSON.parse_string(JSON.stringify(j.save())), c)
	ok(k.known.keys() == ["gas"] and k.off, "what is known is saved")
	for data: Variant in [{"known": 7, "off": "yes"}, {"known": [3, null, "nonsense"]}, {}]:
		k.restore(data, c)
		ok(k.known.is_empty() and not k.off, "a damaged save explains everything again")
	c.trips = 30
	k.restore(null, c)
	ok(k.known.size() == Lessons.ALL.size(), "an old career is not taught what it knows")
	k.again()
	ok(k.known.is_empty(), "start over tells everything again")


func _words() -> void:
	for id: String in Lessons.ALL:
		var l: Dictionary = Lessons.ALL[id]
		if not l.at in ["dream", "shift", "drive", "roam", "menu"] or l.say.length() > 175:
			ok(false, "%s is short and has a place" % id)


func _play() -> void:
	Journey.in_tests = true
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	while not main.is_started:
		await physics_frame
	var coach: Coach = main.coach
	ok(await until("home"), "Otis says good morning in the lobby")
	ok(coach._root.visible and not coach.spot("objective").intersects(coach._box.get_global_rect()), "his words don't cover the button he means")
	ok(main.career_ui.lobby.plan().title == "First shift", "the lobby shows the first step")
	coach.understood()
	await frames(5)
	ok(coach.lesson != "home", "a lesson comes once")

	main._on_work("conduct")
	ok(await until("call"), "the first shift starts with calling")
	var t: float = main.trip.time
	await frames(30)
	ok(coach.holding() and main.trip.time == t, "the shift waits while the player reads")
	ok(not main.conductor._hurry.visible, "the choices that can cost money come later")
	# The button under a finger, as on a phone.
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = coach._sawa.get_global_rect().get_center()
	root.push_input(e, true)
	await frames(30)
	ok(coach.lesson != "call" and main.trip.time > t, "a tap on Sawa carries on")
	main.career.shifts = 2
	main.career.money = 400
	main._new_trip()
	main._menu()
	await frames(5)
	ok(await until("exam"), "Otis offers the rest for the licence")
	coach.understood()
	main.career_ui.start_step("licence")
	while not main.career_ui._quiz.is_empty():
		main.career_ui.answer(main.career_ui._quiz[0][1][0])
	ok(main.career.licensed and main.career_ui.lobby.on(), "passing the test leads back to the lobby")
	ok(main.career_ui.lobby.plan().title == "First trip", "where the first trip waits")

	main._on_work("drive")
	ok(main.trip.riders == null and main.trip.extras.is_empty(), "the first trip is a calm one")
	ok(await until("target"), "the owner's target is explained")
	t = main.trip.time
	await frames(20)
	ok(main.trip.time == t, "the drive waits while the player reads")
	coach._second()
	ok(main.career.journey.off, "the tips can be turned off")
	await frames(600)
	ok(coach.lesson == "" and not coach._root.visible, "then Otis is quiet")
	main.career.journey.again()
	main.career.trips = 1
	main._new_trip()
	main._on_work("drive")
	ok(main.trip.riders != null, "the second trip has everything")

	# Every plate stays on the screen, with larger text too.
	coach.set_process(false)
	for large: bool in [false, true]:
		Help.big = large
		for id: String in Lessons.ALL:
			coach.say(id)
			await process_frame
			coach._put()
			var r := coach._box.get_global_rect()
			if not Rect2(Vector2.ZERO, coach._root.size).encloses(r):
				ok(false, "%s stays on the screen, larger text %s: %s" % [id, large, r])
			coach._close()
	Help.big = false
	ok(true, "every plate was laid out")
	# The arrow points at everything on the driving screen without covering Otis or leaving the screen.
	coach._box.position = Vector2(360, 196)
	coach._box.size = Vector2(560, 200)
	coach.lesson = "gas"
	for id: String in main.hud._pads:
		var h := coach._hole(main.hud._pads[id].get_global_rect())
		if not h.has_area() or not main.hud._pads[id].is_visible_in_tree():
			continue
		var way := coach._way(h)
		var tip := coach._edge(h, way)
		var tail := tip - way * (Coach.ARROW + 28.0)
		ok(Rect2(Vector2.ZERO, coach._root.size).has_point(tail) and not Rect2(coach._box.position, coach._box.size).has_point(tail) and h.grow(1.0).has_point(tip), "the arrow finds room beside %s" % id)
	coach._close()
	main.queue_free()
	await frames(2)
