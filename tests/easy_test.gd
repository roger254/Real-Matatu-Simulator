extends SceneTree
## The help options for fares and questions: godot --headless --fixed-fps 60 --path . -s tests/easy_test.gd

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
	Career.test_path = "user://easy_test.json"
	DirAccess.remove_absolute(Career.test_path)
	DirAccess.remove_absolute(Help._path())
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	_options()
	await _change()
	await _conductor()
	await _requests()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _options() -> void:
	ok(Help.wait == "normal" and Help.fares == "normal" and Help.calls, "nothing is changed for a new player")
	ok(Help.patience(ConductorGame.PATIENCE) > 35.0 and Help.patience(Requests.TIME) > 18.0, "everyone has more time than before")
	main.help_ui.open()
	for t: String in ["driving", "fares", "screen"]:
		main.help_ui.show_tab(t)
		ok(main.help_ui._list.get_child_count() >= 5 - int(t == "driving"), "the %s page opens" % t)
	main.help_ui._pick("fares", "easy")
	main.help_ui._pick("wait", "none")
	main.help_ui._pick("calls", false)
	Help.fares = "hard"
	Help.wait = "short"
	Help.calls = true
	Help.load_all()
	ok(Help.fares == "easy" and Help.wait == "none" and not Help.calls and Help.patience(1.0) == INF, "the choices are remembered")
	Help.calls = true
	main.help_ui.close()
	var old := ConfigFile.new()
	old.set_value("help", "change", true)
	old.save(Help._path())
	Help.load_all()
	ok(Help.fares == "easy", "change given for you in an older version is Easy now")
	Help.wait = "none"


## Exact change from notes and coins, on every difficulty.
func _change() -> void:
	main._on_work("conduct")
	var g: ConductorGame = main.conductor
	while main.trip.aboard.size() < 9:
		await frames(10)
	if not g.question.is_empty():
		g.choose(g.question.answer)
	Help.fares = "normal"
	g.queue[0].fare = 70
	g.queue[0].given = 200
	g._show()
	ok(g._give.disabled and g._undo.disabled and g._notes[200].disabled and not g._notes[100].disabled, "Normal: 130 to give back, so 200 is too much")
	g.give()
	ok(g.right == 0 and g.asked == 0, "nothing wrong can be given")
	g.add_note(100)
	g.add_note(50)
	ok(g.tray == 100 and g._notes[50].disabled, "a note too many is refused")
	g.add_note(10)
	g.undo()
	g.add_note(20)
	ok(g._give.disabled and g.tray == 120, "the last note can be taken back: " + g._tray_label.text)
	g.add_note(10)
	ok(not g._give.disabled, "then it is exact: " + g._tray_label.text)
	g._give.pressed.emit()
	ok(g.right == 1 and g.asked == 1 and g.tray == 0, "and counts as right")
	g.queue[0].given = g.queue[0].fare
	g._show()
	ok(g._give == null or not is_instance_valid(g._give) or not g._give.is_inside_tree(), "the exact fare needs no change")
	g.take()
	ok(g.right == 2, "one tap takes it")
	Help.fares = "hard"
	g.queue[0].fare = 70
	g.queue[0].given = 200
	g._show()
	g.add_note(200)
	ok(g.tray == 200 and not g._give.disabled, "Hard: mistakes are yours to make")
	g.give()
	ok(g.right == 2 and g.asked == 3, "and they count")
	ok(g.hard_pay() == 0, "no extra pay for a shift that was not Hard from the start")
	g._own_sums = true
	ok(g.hard_pay() == int(round(g.accuracy() * 5.0)) * 10 and g.hard_pay() > 0, "extra pay follows the share done right (%d)" % g.hard_pay())
	Help.fares = "easy"
	g.helped()
	ok(not g._own_sums, "and ends when the difficulty changes")
	main.state = main.MENU
	g.stop()


func _conductor() -> void:
	main._on_work("conduct")
	var g: ConductorGame = main.conductor
	while main.trip.aboard.size() < 9:
		await frames(10)
	if not g.question.is_empty():
		g.choose(g.question.answer)
	var q: Dictionary = g.queue[0]
	g.take()
	ok(g.right == 1 and g.asked == 1 and g.status(q.seat) == "paid" and g.queue.size() == 8, "one tap takes the fare and gives the right change")
	ok(g.queue[0].given >= g.queue[0].fare and g.status(g.queue[0].seat) == "pay", "the others still have to be asked")
	for i in 60 * 100:
		g._wait += 1.0 / 60.0
	g.queue[0].wait = 500.0
	g.step(0.1)
	ok(g.queue.size() == 8, "without a limit nobody gets tired of waiting")
	# Nobody serves them on the way, so somebody wants to get off without paying.
	var n := 0
	while not g.holding() and n < 60 * 150:
		await frames(20)
		n += 20
		if not g.question.is_empty():
			g.choose(g.question.answer)
	ok(g.holding(), "Otis waits at the stage (%d s)" % (n / 60))
	var asked := g.asked
	var aboard: int = main.trip.aboard.size()
	await frames(300)
	ok(main.trip.aboard.size() == aboard and g.asked == asked and main.player.kmh() < 1.5, "and nobody leaves without paying")
	ok(g._leaving(g.queue[0]), "whoever gets off here comes first")
	while g.holding():
		if not g.question.is_empty():
			g.choose(g.question.answer)
		g.take()
		await frames(2)
	await frames(200)
	ok(main.trip.aboard.size() != aboard or main.trip.next_stage > 1, "then the trip goes on")
	n = 0
	while main.state == 4 and n < 60 * 240:
		await frames(20)
		n += 20
		if not g.question.is_empty():
			g.choose(g.question.answer)
		elif n % 120 == 0:
			g.take()
	ok(main.state == 3 and g.right == g.asked and g.asked > 9, "a shift with the change given for you ends well (%d of %d)" % [g.right, g.asked])
	main._panel_pressed(true)


func _requests() -> void:
	main.career.licensed = true
	Help.wait = "none"
	main._on_work("drive")
	await frames(200)
	var q: Requests = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is Requests)[0]
	main.trip.at_stage = -1
	q._at = INF
	q.ask("change")
	ok(q.now.options.size() == 1 and q._buttons[0].visible and not q._buttons[1].visible, "the right change is ready: " + q.now.options[0])
	for i in 3000:
		q.step(1.0 / 60.0, main.player)
	ok(not q.now.is_empty() and not q._bar.visible, "the question waits as long as you like")
	q.answer(0)
	ok(q.helped == 1 and q.now.is_empty(), "and one tap answers it")
	q.ask("where")
	main.trip.at_stage = 1
	q.step(0.1, main.player)
	ok(q.now.is_empty() and q.ignored == 0, "reaching a stage ends a question without anger")
	main.trip.at_stage = -1
	Help.calls = false
	q._leg = -1
	main.player.speed = 10.0
	for i in 200:
		q._at = 0.0
		q.step(1.0 / 60.0, main.player)
	ok(q.now.is_empty(), "nobody calls out when that is off")
