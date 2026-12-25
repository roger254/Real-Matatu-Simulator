extends SceneTree
## Checks the hand brake, the engine button, the tank and the stop at the pump: godot --headless --fixed-fps 60 -s tests/fuel_test.gd
## With a screen and "-- DIR" it also takes pictures.

var bad := 0
var main: Node
var fuel: FuelPrices
var dir := ""


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir == "":
		return
	await process_frame
	main._camera(0.0)
	main.cam.force_update_transform()
	for i in 2:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.92)


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(id: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 5
		e.position = main.hud._pads[id].get_global_rect().get_center()
		e.pressed = down
		root.push_input(e, true)


func jump(s: float, d := Route.LANE_OUTER, kmh := 0.0) -> void:
	var p: Player = main.player
	p.speed = kmh / 3.6
	p.yaw = main.route.yaw_at(s)
	p.shove(s, d)


## An empty road, so nothing is in the way of what is tried.
func clear_road() -> void:
	for c: Dictionary in main.traffic.cars:
		c.s = main.player.s - 900.0


func ride(n: int) -> void:
	while main.trip.aboard.size() < n:
		main.trip.aboard.append({"dest": 4, "late": false, "paid": 50, "seat": main.trip.aboard.size() + 1})


func fill_up() -> float:
	var from: float = main.trip.time
	while fuel.pump.busy():
		await frames(1)
	return main.trip.time - from


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
		RenderingServer.render_loop_enabled = false      # only the pictures are drawn
	PoliceStop.always = 0
	Weather.force = 0
	Career.test_path = "user://fuel_test.json"
	for f: String in [Career.test_path, Controls._path(), Help._path()]:
		DirAccess.remove_absolute(f)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	fuel = main.places.fuel
	main.career.licensed = true
	main.career.trips = 10
	main._on_work("drive")
	await frames(3)
	await _hand_brake()
	await _engine()
	await _owner()
	await _own_car()
	await _empty()
	await _cards()
	_saves()
	print("%d failed" % bad)
	quit(1 if bad else 0)


## Metres and comfort that a stop from a speed takes.
func _stop(code: Key, kmh: float) -> Array:
	main.trip.comfort = 90.0
	main.trip._harsh = 0.0
	jump(330.0, Route.LANE_OUTER, kmh)
	clear_road()
	var from: float = main.player.s
	key(code, true)
	for i in 600:
		await frames(1)
		if main.player.speed <= 0.01:
			break
	key(code, false)
	await frames(2)
	return [main.player.s - from, 90.0 - main.trip.comfort]


## The question at the pump and the one about the other road stay off each other, also in large letters.
func _cards() -> void:
	var was := root.size
	root.size = Vector2i(1280, 720)
	for large: bool in [false, true]:
		Help.big = large
		Help.grow(main.hud._game)
		for left: bool in [false, true]:
			for i in 12:      # as in a drive, where both are asked again all the time
				main.hud.offer("Thika Road is moving well ahead. Juja Road is longer and rough.", "Take Juja Road")
				main.places.card.ask({"text": "Safi Energy. The tank is 60% full, and a full one costs KSh 1,240.", "buttons": ["Fill up", "KSh 200"], "act": func(_i: int) -> void: pass})
				main.places.card.aside(left)
				for l: Label in [main.hud._offer_text, main.places.card._words]:
					l.get_line_count()      # without a screen nothing else lays the words out
				await process_frame
			var a: Rect2 = main.hud._offer.get_global_rect()
			var b: Rect2 = main.places.card.get_global_rect()
			var dial: Rect2 = main.hud._dial.get_global_rect()
			ok(not a.intersects(b) and not dial.intersects(b), "the two questions fit%s%s: %s and %s" % [", large" if large else "", ", moved aside" if left else "", a, b])
	Help.big = false
	Help.grow(main.hud._game)
	main.hud.offer("")
	main.places.card.ask({})
	root.size = was


func _hand_brake() -> void:
	ride(8)
	main.trip.next_stage = 4
	var pedal := await _stop(KEY_S, 60.0)
	var hand := await _stop(KEY_SPACE, 60.0)
	ok(hand[0] < pedal[0] * 0.8, "the hand brake stops in %.1f m, the pedal in %.1f m" % [hand[0], pedal[0]])
	ok(hand[1] > pedal[1] + 5.0, "and costs more comfort at 60 km/h: %.1f against %.1f" % [hand[1], pedal[1]])
	ok(main.hud._msg.text in Trip.HAND_WORDS, "passengers complain: %s" % main.hud._msg.text)
	main.hud._msg.text = ""
	var slow := await _stop(KEY_SPACE, 22.0)
	ok(slow[1] <= 0.0 and not main.hud._msg.text in Trip.HAND_WORDS, "nobody minds it at 22 km/h")
	key(KEY_SPACE, true)
	key(KEY_W, true)
	await frames(60)
	ok(main.player.speed == 0.0, "it holds the car against the engine")
	key(KEY_SPACE, false)
	await frames(60)
	ok(main.player.kmh() > 5.0, "and lets go")
	key(KEY_W, false)


func _engine() -> void:
	jump(330.0, Route.LANE_OUTER, 40.0)
	tap("engine")
	ok(main.player.running, "the engine stays on while driving")
	jump(330.0)
	await frames(2)
	var before: float = fuel.share()
	await frames(60)
	ok(fuel.share() < before, "an engine that waits burns fuel")
	tap("engine")
	await frames(2)
	ok(not main.player.running and main.hud._pads["engine"].off and not main.sfx._engine.playing, "the button switches it off")
	before = fuel.share()
	key(KEY_W, true)
	await frames(60)
	ok(main.player.speed == 0.0 and fuel.share() == before, "then nothing moves and nothing burns")
	key(KEY_W, false)
	key(KEY_I, true)
	key(KEY_I, false)
	await frames(2)
	ok(main.player.running, "the key starts it again")


func _owner() -> void:
	var t: Trip = main.trip
	fuel._set_share(0.15)
	jump(500.0)
	await frames(3)
	ok(fuel._warned and fuel.low() and "Pangani" in main.hud._msg.text, "low fuel names the next station: %s" % main.hud._msg.text)
	await snap("1_low_fuel")
	t.next_stage = 1
	t.waiting[1].clear()
	jump(Route.STAGE_S[1], Route.BAY_D)
	await frames(90)
	var card: PlaceCard = main.places.card
	ok(card.visible and "owner pays" in card._words.text, "a station asks: %s" % card._words.text)
	await snap("2_station")
	var due: float = t.due[2]
	var past: float = t.due[0]
	card.press(0)
	ok(t.due[2] == due + FuelPrices.TIME_BACK and t.due[0] == past, "the timetable waits for the stop")
	for i in 400:
		await frames(1)
		if fuel.pump.state == FuelStop.BRING and fuel.pump._t > 0.4:
			await snap("3_attendant")
			break
	while fuel.pump.state != FuelStop.FILL:
		await frames(1)
	ok(not main.player.running, "the engine is off at the pump")
	await frames(150)
	await snap("4_filling")
	main._pause()
	var level: float = fuel.share()
	await frames(30)
	ok(fuel.share() == level, "a pause stops the pump too")
	main.menu.carry_on()
	var took := await fill_up()
	ok(fuel.share() > 0.99 and fuel.bought == 0, "the owner paid for a full tank")
	ok(main.player.running and main.hud._game.visible and t.at_stage == 1, "and the drive goes on from the stage")
	await frames(3)
	await snap("5_full")
	fuel._set_share(0.3)
	due = t.due[2]
	await frames(3)
	card.press(0)
	ok(fuel.pump.busy() and t.due[2] == due, "a second stop on a trip is in your own time")
	took = await fill_up()
	ok(took > 4.0 and took < FuelPrices.TIME_BACK, "filling up takes %.1f seconds, less than the time given back" % took)


func _own_car() -> void:
	var c: Career = main.career
	main.stop_drive()
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	c.money = 5000
	main._on_work("drive")
	await frames(3)
	ok(fuel.share() < FuelPrices.FRESH + 0.01, "a new car has its own tank")
	# A steady drive burns about what the menu says.
	var litres: float = fuel._thirst() * (Route.STAGE_S[-1] - Route.STAGE_S[0])
	ok(absf(litres * FuelPrices.NORMAL - c.fuel_need(c.active_car())) < 1.0, "a trip burns %.2f litres" % litres)
	var money := c.money
	fuel._set_share(0.2)
	main.trip.waiting[1].clear()
	jump(Route.STAGE_S[1], Route.BAY_D)
	await frames(90)
	var card: PlaceCard = main.places.card
	ok(card.visible and card._buttons[1].visible and "500" in card._buttons[1].text, "you can fill up or buy for KSh 500")
	card.press(1)
	await fill_up()
	ok(absi(fuel.bought - FuelPrices.SOME) <= 1 and c.money == money, "KSh %d goes on the bill of the trip (%d, %d)" % [fuel.bought, money, c.money])
	await frames(3)
	card.press(0)
	while fuel.pump.state != FuelStop.FILL:
		await frames(1)
	await frames(60)
	fuel.pump.enough()
	await fill_up()
	ok(fuel.share() < 0.95 and fuel.bought > FuelPrices.SOME, "you can stop the pump early")
	main._save_trip()
	var saved := TripSave.peek(c)
	ok(int(saved.fuel[0]) == fuel.bought, "a trip that waits remembers the fuel")
	var bought: int = fuel.bought
	main.stop_drive()
	main._on_work("resume")
	await frames(3)
	ok(fuel.bought == bought and fuel._allowed, "and has it when it goes on")
	main.trip._finish()
	ok(main.hud._panel_box.find_children("*", "Label", true, false).any(func(n: Label) -> bool: return n.text == "- KSh " + Career.cash(bought)), "it is on the bill")
	main._panel_pressed()
	# Leaving a trip does not make the fuel free.
	main._on_work("drive")
	await frames(3)
	fuel.owe(300)
	main._save_trip()
	c.money = 1000
	TripSave.give_up(c)
	ok(c.money == 700, "fuel is paid for when the trip is left")
	main.stop_drive()


func _empty() -> void:
	var c: Career = main.career
	c.money = 0
	TripSave.drop(c)
	main._on_work("drive")
	await frames(3)
	fuel._set_share(0.0001)
	jump(330.0, Route.LANE_OUTER, 30.0)
	clear_road()
	await frames(20)
	ok(not main.player.running and main.player.speed > 0.0, "an empty tank stops the engine, and the car rolls on")
	tap("engine")
	ok(not main.player.running, "it does not start again")
	jump(330.0)
	await frames(3)
	var card: PlaceCard = main.places.card
	ok(card.visible and "boda" in card._words.text, "a boda can bring petrol")
	await snap("6_empty")
	var time: float = main.trip.time
	card.press(0)
	ok(main.player.running and fuel.share() > 0.15 and fuel.bought > 0 and main.trip.time >= time + FuelPrices.BODA_TIME, "it costs KSh %d and half a minute, also without savings" % fuel.bought)
	fuel._set_share(0.1)
	main.trip.fares = 0
	main.trip.tips = 0
	ok(fuel.afford() == FuelPrices.LEAST, "a station always sells a little")
	main.stop_drive()
	# At night the pumps are open.
	main.night_shift = true
	c.standing.xp = 99999
	main._on_work("night")
	await frames(3)
	fuel._set_share(0.1)
	main.trip.waiting[1].clear()
	jump(Route.STAGE_S[1], Route.BAY_D)
	await frames(60)
	ok(main.night_shift and card.visible and "a litre" in card._words.text, "the pumps are open at night")
	main.stop_drive()


func _saves() -> void:
	fuel._set_share(0.42)
	main.places.save()
	var again := Career.new(Career.test_path)
	again.load_save()
	var other := FuelPrices.new()
	other.hub = main.places
	other.restore(again.roadside.fuel)
	ok(is_equal_approx(other.share(), 0.42), "each car's tank is saved")
	other.restore(12.0)
	ok(other.card == 12.0 and other.share() == FuelPrices.FRESH, "litres on an old fuel card are kept")
	ok(other.fill(1.0, 180, true) == 0.0 and other.card == 11.0, "and used first")
	for junk: Variant in [null, "x", [1.0], {"card": "x", "tanks": 3.0}, {"card": NAN, "tanks": {"a": 1.0, "2": "x", "3": 9.0}}]:
		other.restore(junk)
		ok(other.share() >= 0.0 and other.share() <= 1.0 and other.card >= 0.0, "a damaged save does no harm")
