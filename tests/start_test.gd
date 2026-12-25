extends SceneTree
## The opening, the pinned dream, the driving help and carrying on with a trip: godot --headless --fixed-fps 60 -s tests/start_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func fresh() -> void:
	for f: String in [Career.test_path, Career.test_path.replace(".json", "_help.cfg"), Career.test_path.replace(".json", "_trip.dat")]:
		DirAccess.remove_absolute(f)


## Closes the game and starts it again.
func again() -> void:
	main.queue_free()
	await process_frame
	await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)


func words(n: Node) -> String:
	var out := ""
	for l: Node in n.find_children("*", "Control", true, false):
		if l is Label or l is Button:
			out += l.text + "|"
	return out


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://start_test.json"
	fresh()
	Weather.force = 0
	Opening.in_tests = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	await _opening()
	_dreams()
	await _help()
	await _carry_on()
	await _leave()
	print("%d failed" % bad)
	fresh()
	quit(1 if bad else 0)


func _opening() -> void:
	ok(main.state == 1 and main.opening != null and main.player.car_id == "dhahabu", "a new career opens at the wheel of Dhahabu")
	ok(main.player.speed > 10.0 and main.trip.aboard.is_empty() and main.trip.rules == null and main.is_evening(), "already rolling, in the evening, with no rules to learn")
	var from: float = main.player.s
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(240)
	ok(main.player.s > from + 60.0, "the green button drives it")
	ok(not FileAccess.file_exists(TripSave.path(main.career)), "the dream is not a trip to save")
	await frames(60 * 58)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	for i in 400:
		await physics_frame
		if main.state == 0:
			break
	ok(main.state == 0 and main.career_ui.visible and main.opening == null, "a minute later you wake up on the menu")
	ok(main.player.car_id == CarData.FIRST and main.career.money == 0 and main.career.trips == 0, "as a newcomer with nothing")
	ok(words(main.career_ui).contains("only a dream"), "and the menu says so")
	await again()
	ok(main.state == 0 and main.opening == null, "it plays only once")


func _dreams() -> void:
	var c: Career = main.career
	var ui: CareerUi = main.career_ui
	c.shifts = 1
	ui.open()
	ok(words(ui).contains("Pin a dream"), "the menu asks what you are saving for")
	ui.dreams._browse(ui, true)
	ok(words(ui).contains("Nyota") and words(ui).contains("House in Kasarani"), "any vehicle or home can be pinned")
	ok(Dream.all().size() == 6 and not Dream.valid("car:dhahabu") and not Dream.valid("home:9"), "hidden cars are not offered")
	ok(Dream.cost(c, "home:2") == 34000, "a flat counts the bedsitter that comes before it")
	c.licensed = true
	c.trust = 5
	c.money = 6800
	c.dream = "car:nyota"
	ok(Dream.part(c) == 0.25 and Goals.nearest(c).text.contains("Nyota"), "a dream has a savings bar and is the goal after a trip: " + Goals.nearest(c).text)
	c.dream = "home:1"
	c.money = 6000
	ok(Goals.nearest(c).now, "a home in reach is said so")
	c.pinned()
	c.buy_home()
	ok(c.dream == "" and c.news[-1].contains("came true"), "buying it makes room for the next one")
	c.dream = "car:nyota"
	c.pinned()
	var d := Career.new()
	d.load_save()
	ok(d.dream == "car:nyota" and d.opened, "it is saved")
	ui.open()
	ok(words(ui).contains("Your dream"), "and stands on the menu")


func _help() -> void:
	var p: Player = main.player
	Help.brakes = true
	main._on_work("drive")
	main.trip._timer = 9999.0
	p = main.player
	for x: Dictionary in main.traffic.cars:
		x.s = 5000.0
	var car: Dictionary = main.traffic.cars[0]
	p.shove(200.0, Route.LANE_INNER)
	p.speed = 13.0
	p.in_brake = true
	p.brake_time = 2.0
	Help.assist(p, main.traffic, main.world.signs)
	p.step(1.0 / 60.0)
	ok(p.slowing <= Help.CALM + 0.01, "braking help keeps the brake gentle (%.1f)" % p.slowing)
	p.shove(260.0, Route.LANE_INNER)
	p.speed = 13.0
	car.s = 285.0
	car.d = Route.LANE_INNER
	car.v = 0.0
	car.push = 0.0
	var worst := 0.0
	for i in 600:
		p.in_steer = 0.0
		p.in_gas = true
		p.in_brake = false
		Help.assist(p, main.traffic, main.world.signs)
		p.step(1.0 / 60.0)
		worst = maxf(worst, p.slowing)
	ok(p.kmh() < 2.0 and p.s + p.length * 0.5 < car.s - car.length * 0.5, "it stops behind a standing car with the green button held (gap %.1f m, braking %.1f)" % [car.s - car.length * 0.5 - p.s - p.length * 0.5, worst])
	Help.brakes = false
	p.in_gas = true
	p.in_brake = false
	Help.assist(p, main.traffic, main.world.signs)
	ok(p.in_gas and not p.in_brake and p.brake_cap == INF, "without the help the driver decides alone")
	main._pause()
	await frames(2)
	ok(words(main.menu._box).contains("Settings"), "the help can be opened from the pause screen")
	main.help_ui.open()
	main.help_ui._pick("safe", true)
	ok(CareerUi.GOOD == Color("8fd0ff") and main.world.signs._lamps[0].green[0].material_override.albedo_color == Help.SAFE_LIGHTS.green, "safe colours reach the words and the traffic lights")
	var before: int = main.hud._money.get_theme_font_size("font_size")
	main.help_ui._pick("big", true)
	ok(main.hud._money.get_theme_font_size("font_size") > before, "larger text grows the driving screen")
	main.help_ui._pick("big", false)
	ok(main.hud._money.get_theme_font_size("font_size") == before, "and goes back")
	main.help_ui._pick("steering", "gentle")
	main.help_ui._pick("shake", false)
	Help.steering = "quick"
	Help.shake = true
	Help.load_all()
	ok(Help.steering == "gentle" and not Help.shake and Help.safe and Help.turn() < 1.0, "the choices are remembered")
	for pair: Array in [["steering", "normal"], ["shake", true], ["safe", false]]:
		main.help_ui._pick(pair[0], pair[1])
	main.help_ui.close()
	main.hud.home_pressed.emit()


## A trip with a side job and a back road is stopped, the game is closed, and everything is still there.
func _carry_on() -> void:
	var c: Career = main.career
	TripSave.drop(c)
	c.trips = 2
	c.pinned()
	c.hustle = "chickens"
	main._on_work("drive")
	await frames(3)
	ok(FileAccess.file_exists(TripSave.path(c)), "a trip is saved from the first stage")
	main._take_back_road(1, "Juja Road")
	for i in 120:
		await physics_frame
		if main.state == 1:
			break
	var t: Trip = main.trip
	var p: Player = main.player
	ok(t.route.detour == 1, "on the back road")
	p.shove(Route.BACK[0] + 60.0, Route.LANE_INNER)
	t.aboard.clear()
	for i in 5:
		t.aboard.append({"dest": 3, "late": i == 0, "paid": 70, "seat": i + 1, "look": null, "size": 1.0})
	t.aboard[4]["wrong"] = "Karen"
	t.riders.wrong = 1
	t.fares = 640
	t.tips = 35
	t.carried = 11
	t.comfort = 88.0
	t.time = 71.5
	t.next_stage = 2
	t.punctual = 25
	t.stages_on_time = 1
	t.streak.steps = 3
	t.streak.extra = 21
	t.rules._offence("speed_6")
	main.weather.damage = 4.0
	t.extras[1].helped = 2
	var left: int = t.waiting[2].size()
	var due: float = t.due[4]
	var at := p.s
	main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(main.state == 2 and words(main.menu._box).contains("Save and leave"), "a phone call pauses the game")
	await again()
	c = main.career
	ok(main.state == 0 and words(main.career_ui).contains("Carry on"), "after closing the app the menu offers to carry on")
	main._on_work("resume")
	t = main.trip
	p = main.player
	ok(main.state == 1 and t.route.detour == 1 and absf(p.s - at) < 0.1 and p.speed == 0.0, "at the same place on the back road")
	ok(t.fares == 640 and t.tips == 35 and t.carried == 11 and is_equal_approx(t.comfort, 88.0) and t.time == 71.5 and t.next_stage == 2 and t.due[4] == due, "with the same money, comfort and clock")
	ok(t.aboard.size() == 5 and t.aboard[4].wrong == "Karen" and t.aboard[0].late and t.riders.wrong == 1 and t.waiting[2].size() == left, "the same people")
	ok(t.fines() == 50 and t.streak.extra == 21 and t.streak.steps == 3 and main.weather.damage == 4.0 and t.hustle.id == "chickens" and t.hustle.good(t), "the same fine, streak, damage and side job")
	ok(t.extras[1].helped == 2, "and the passengers remember who was helped")
	t.hailers.clear()       # one who waves here by chance would get in, and that is a fine
	await frames(120)
	ok(t.streak.steps == 3 and t.fines() == 50, "and nothing is counted twice")
	t._drop(t.aboard[1], p)
	ok(t.aboard.size() == 4, "people can get off")
	main._pause()
	main.hud.home_pressed.emit()
	ok(main.state == 0 and words(main.career_ui.lobby).contains("Your trip is waiting"), "it can be stopped by hand")
	main._on_work("resume")
	var money: int = c.money
	main.trip._finish()
	ok(main.state == 3 and not FileAccess.file_exists(TripSave.path(c)) and c.money != money, "a finished trip is paid once and gone")
	await again()
	ok(not words(main.career_ui.lobby).contains("Your trip is waiting"), "and is not offered again")


func _leave() -> void:
	var c: Career = main.career
	c.money = 1000
	main._on_work("drive")
	main.trip.rules._offence("red")
	main._pause()
	main.hud.home_pressed.emit()
	var points: int = c.points
	TripSave.give_up(c)
	ok(c.money == 700 and c.points == points + 3 and c.trips == main.career.trips, "leaving a trip still costs its fines")
	var f := FileAccess.open(TripSave.path(c), FileAccess.WRITE)
	f.store_string("this is not a trip at all")
	f.close()
	ok(TripSave.peek(c).is_empty(), "a broken file is thrown away")
	# Another vehicle does not end the trip: it waits in the one it was driven with.
	main._on_work("drive")
	main._pause()
	main.hud.home_pressed.emit()
	c.money = 100000
	c.trust = 5
	c.buy_car(CarData.FIRST, false)
	await frames(3)
	ok(c.active != -1 and words(main.career_ui).contains("the owner's matatu"), "a trip waits in the vehicle it was driven with")
	TripSave.go_back(c, TripSave.peek(c))
	ok(TripSave.fits(c, TripSave.peek(c)), "and going back to that vehicle carries on with it")
	main._wanted("drive")
	ok(main.menu.is_open() and main.state == main.MENU and not TripSave.peek(c).is_empty(), "another trip asks before it ends the one that waits")
	main.menu.close()
