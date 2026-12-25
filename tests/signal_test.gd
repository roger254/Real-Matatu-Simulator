extends SceneTree
## Indicators, and how the other drivers answer them: godot --headless --fixed-fps 60 --path . -s tests/signal_test.gd

const DT := 1.0 / 60.0

var bad := 0
var route: Route
var t: Traffic
var p: Player
var hits: Array[float] = []


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


## An empty road with the player at `speed` in one lane.
func clean(speed: float, d := Route.LANE_OUTER) -> void:
	for c in t.cars:
		c.node.queue_free()
	t.cars.clear()
	t.manners = GivingWay.new()
	t._cooldown = 0.0
	hits.clear()
	p.setup(route, "")
	p.locked = false
	p.shove(1100.0, d)
	p.speed = speed


func car(ahead: float, speed: float, lane := Route.LANE_INNER, kind := "car") -> Dictionary:
	var c := t._add(kind, 1, p.s + ahead)
	c.lane = lane
	c.d = lane
	c.v = speed
	c.want = speed
	return c


## Holds the player's pace and lane, and lets the time go by.
func run(seconds: float, pace: float, lane := INF, until := Callable()) -> bool:
	for i in int(seconds / DT):
		if lane != INF:
			var aim := clampf((lane - p.d) * 0.09, -0.3, 0.3) - wrapf(p.route.yaw_at(p.s) - p.yaw, -PI, PI)
			p.in_steer = clampf(aim * 4.0, -1.0, 1.0)
		p.in_gas = p.speed < pace
		p.in_brake = p.speed > pace + 0.6
		p.step(DT)
		t.step(DT, p)
		if until.is_valid() and until.call():
			return true
	return false


func _initialize() -> void:
	Career.test_path = "user://signal_test.json"
	DirAccess.remove_absolute(Career.test_path)
	route = Route.new(false)
	Route.POTHOLES.clear()
	Route.BUMPS.clear()
	p = Player.new()
	root.add_child(p)
	t = Traffic.new()
	root.add_child(t)
	t.route = route
	t.crashed.connect(func(power: float) -> void: hits.append(power))
	_switch()
	_let_in()
	_too_late()
	_unseen()
	_bay()
	_queue()
	_they_pass()
	_old_files()
	for kind: String in ["car", "suv", "lorry", "bus", "matatu", "nganya", "boda"]:
		for i in 6:
			var v := Vehicles.traffic(kind, t.rng)
			if not SignalLamps.AT.has(v.model):
				ok(false, "%s has lamps" % v.model)
			v.node.free()
	for id: String in CarData.CARS:
		if not SignalLamps.AT.has(CarData.CARS[id].model):
			ok(false, "%s has lamps" % id)
	await _game()
	DirAccess.remove_absolute(Career.test_path)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _switch() -> void:
	clean(12.0)
	p.signals.press(1, p)
	run(0.1, 12.0)
	ok(p._lamps._sides[1].visible and not p._lamps._sides[-1].visible, "the right lamps burn")
	run(TurnSignal.BEAT, 12.0)
	ok(not p._lamps._sides[1].visible, "and blink")
	ok(run(8.0, 12.0, Route.LANE_INNER, func() -> bool: return p.signals.side == 0) and absf(p.d - Route.LANE_INNER) < 1.2, "it goes off after moving over")
	run(0.1, 12.0)
	ok(not p._lamps._sides[1].visible, "with its lamps")
	p.signals.press(-1, p)
	p.signals.press(-1, p)
	ok(p.signals.side == 0, "a second press turns it off")


func _let_in() -> void:
	clean(11.0)
	var c := car(-26.0, 13.0)
	run(1.5, 11.0)
	ok(c.v > 12.5, "without an indicator nobody slows down")
	clean(11.0)
	c = car(-26.0, 13.0)
	p.signals.press(1, p)
	ok(run(3.0, 11.0, INF, func() -> bool: return t.manners.way == GivingWay.GIVEN) and is_same(t.manners.giver, c), "with one, the driver behind lets the player in")
	var hardest := 0.0
	for i in 60 * 7:
		var before: float = c.v
		run(DT * 1.5, 11.0, Route.LANE_INNER)
		hardest = maxf(hardest, (before - c.v) / DT)
	ok(absf(p.d - Route.LANE_INNER) < 1.0 and hits.is_empty(), "and the lane change is clean")
	ok(GivingWay.room_behind(p, c) > 2.0, "with room to spare")
	print("     hardest braking %.1f m/s2" % hardest)
	clean(9.0)
	c = car(-22.0, 13.0)
	p.signals.press(1, p)
	run(4.0, 9.0)
	var kept: float = c.v
	run(16.0, 9.0)
	ok(kept < 11.0 and c.s > p.s, "nobody waits for ever: he drives on when the player stays")


func _too_late() -> void:
	clean(8.0)
	var c := car(-12.0, 14.0)
	p.signals.press(1, p)
	run(0.7, 8.0)
	ok(t.manners.way == GivingWay.WAIT and c.v > 13.0, "a driver who is too close and too fast goes on, and the player is told to wait")
	run(3.0, 8.0)
	ok(t.manners.way == GivingWay.CLEAR and c.s > p.s + 5.0, "then the way is clear")
	clean(12.0)
	c = car(0.0, 12.0)
	p.signals.press(1, p)
	run(1.0, 12.0)
	ok(t.manners.way == GivingWay.WAIT and c.v > 11.0, "one who is beside the player stays there")
	run(3.0, 12.0, Route.LANE_INNER)
	ok(not hits.is_empty() and t.cut_in, "and moving over anyway hits him")
	clean(5.0)
	c = car(-24.0, 15.0)
	p.signals.press(1, p)
	run(4.0, 5.0, Route.LANE_INNER)
	ok(not hits.is_empty() and t.cut_in and hits[0] > 1.5, "cutting in front of a fast one is a collision too")


func _unseen() -> void:
	# The same move, with and without an indicator.
	var crashes := [0, 0]
	for way in 2:
		for far in range(14, 34, 2):
			clean(7.0)
			car(-float(far), 14.0)
			if way == 1:
				p.signals.press(1, p)
				run(0.6, 7.0)
			run(4.0, 7.0, Route.LANE_INNER)
			crashes[way] += int(not hits.is_empty())
	print("     of 10 cut-ins, hit without indicator %d, with %d" % crashes)
	ok(crashes[1] < crashes[0], "indicating is safer than not")
	clean(12.0)
	var c := car(-30.0, 14.0, Route.LANE_OUTER)
	run(3.0, 12.0)
	p.in_gas = false
	run(4.0, 0.0)
	ok(hits.is_empty() and c.v < 1.5 and c.s < p.s - 6.0, "braking in one's own lane is still safe")


func _bay() -> void:
	clean(0.0, Route.BAY_D)
	p.locked = true
	var c := car(-50.0, 12.0, Route.LANE_OUTER)
	run(2.0, 0.0)
	ok(c.v > 11.0, "traffic drives past a stage")
	clean(0.0, Route.BAY_D)
	c = car(-50.0, 12.0, Route.LANE_OUTER)
	p.signals.press(1, p)
	run(4.0, 0.0)
	ok(c.v < 5.0 and c.s < p.s and t.manners.way == GivingWay.GIVEN, "but stops for somebody who wants to pull out")
	run(6.0, 9.0, Route.LANE_OUTER)
	ok(hits.is_empty() and absf(p.d - Route.LANE_OUTER) < 1.5, "who gets away without a scratch")


func _queue() -> void:
	clean(0.0)
	p.locked = true
	var line: Array[Dictionary] = []
	for i in 5:
		line.append(car(10.5 - i * 7.0, 1.0))
	p.signals.press(1, p)
	run(9.0, 0.0, INF, func() -> bool: return t.manners.way == GivingWay.GIVEN)
	var behind: Dictionary = {}
	for c in line:
		if c.s < p.s and (behind.is_empty() or c.s > behind.s):
			behind = c
	ok(is_same(t.manners.giver, behind) and behind.v < 0.9 and t.manners.way == GivingWay.GIVEN, "in a crawling queue somebody leaves a gap")


func _they_pass() -> void:
	clean(0.0, -30.0)
	p.shove(300.0, Route.BAY_D)
	p.locked = true
	var slow := t._add("lorry", 1, 1100.0)
	slow.want = 6.0
	slow.lane = Route.LANE_OUTER
	slow.d = slow.lane
	var c := t._add("car", 1, 1075.0)
	c.want = 14.0
	c.lane = Route.LANE_OUTER
	c.d = c.lane
	var showed := 0.0
	var early := 0.0
	p.s = 1050.0
	for i in 60 * 20:
		p.s = slow.s - 40.0
		t.step(DT, p)
		if GivingWay.shown(c) == 1:
			showed += DT
			early += DT if absf(c.d - Route.LANE_OUTER) < 0.05 else 0.0
	ok(c.lane == Route.LANE_INNER and c.s > slow.s + 10.0, "a car passes a slow lorry")
	ok(early > 1.0 and showed > early + 1.0 and c.has("lamps"), "and indicates before and while it moves over (%.1f s, %.1f s)" % [early, showed])
	# With somebody beside it, it stays.
	c.lane = Route.LANE_OUTER
	c.d = c.lane
	var other := t._add("car", 1, c.s)
	other.lane = Route.LANE_INNER
	other.d = other.lane
	ok(not t.place_free(c, Route.LANE_INNER, p), "not into somebody else")
	p.shove(c.s - 6.0, Route.LANE_INNER)
	other.s += 200.0
	ok(not t.place_free(c, Route.LANE_INNER, p), "nor into the player")
	p.shove(c.s - 6.0, Route.LANE_OUTER)
	p.signals.press(1, p)
	ok(not t.place_free(c, Route.LANE_INNER, p), "nor where the player shows to be going")


func _old_files() -> void:
	var f := ConfigFile.new()
	for a: String in Controls.ACTIONS:
		if not a in Controls.LATER:
			f.set_value("controller", a, JOY_BUTTON_RIGHT_SHOULDER if a == "more" else Controls.ACTIONS[a][2])
	f.save(Controls._path())
	Controls.load_all()
	ok(Controls.joy.more == JOY_BUTTON_RIGHT_SHOULDER and Controls.joy.signal_r == JOY_BUTTON_DPAD_UP, "buttons chosen before the indicators are kept")
	DirAccess.remove_absolute(Controls._path())
	Controls.load_all()


func _game() -> void:
	PoliceStop.always = 0
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await physics_frame
	main.career.licensed = true
	main._on_work("drive")
	await physics_frame
	var e := InputEventScreenTouch.new()
	e.position = main.hud._pads["signal_r"].get_global_rect().get_center()
	e.pressed = true
	root.push_input(e, true)
	await physics_frame
	await physics_frame
	ok(main.player.signals.side == 1 and main.hud._pads["signal_r"].on and not main.hud._pads["signal_l"].on, "a tap on the arrow turns it on")
	for size: Vector2 in [Vector2(1280, 720), Vector2(1280, 960), Vector2(1600, 720)]:
		var clear := true
		for id: String in ["signal_l", "signal_r"]:
			for other: String in main.hud._usual:
				if other != id:
					clear = clear and not Controls.too_close(main.hud.usual(id, size), main.hud.usual(other, size))
		ok(clear, "and is clear of the other buttons on %s" % size)
	main.queue_free()
	await physics_frame
