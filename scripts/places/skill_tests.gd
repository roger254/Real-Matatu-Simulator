class_name SkillTests
extends Place
## Short driving tests at an empty stage, three stars each. main runs them as a free drive with no traffic.

const STAGE := 3
const GOAL := Color("7dffb0")
const PRIZE := 150           # for every new star
# name, about, seconds for three stars
const TESTS := [
	["Into the bay", "Drive in from the road and stop inside the marks.", 16.0],
	["Stop on the mark", "Get to 40 km/h, then stop inside the marks.", 17.0],
	["Round the cones", "Weave between the cones, then stop in the box.", 26.0],
	["Straight back", "Reverse between the cones to the box.", 24.0],
	["Between two matatus", "Pull past the gap, then reverse into it.", 34.0],
	["Packed stage", "The same with almost no room to spare.", 40.0],
]

var stars := {}
var running := -1
var touches := 0
var time := 0.0
var _things: Array[Rect2] = []   # x along the road, y across it
var _goal := Rect2()
var _before := Vector3.ZERO      # s, d and yaw one step ago
var _still := 0.0
var _sore := 0.0
var _fast := false
var _cam := 0


func restore(data: Variant) -> void:
	stars.clear()
	if data is Dictionary:
		for k: Variant in data:
			if str(k).is_valid_int() and int(str(k)) >= 0 and int(str(k)) < TESTS.size():
				stars[int(str(k))] = clampi(number(data[k]), 0, 3)


func save() -> Variant:
	return stars


func total() -> int:
	return stars.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func start(i: int) -> void:
	var m := hub.main
	running = i
	m.career_ui.close()
	m.roam = Roam.new()
	m.roam.road = Route.FIRST
	m._new_trip()
	m.trip.rules = null
	for c in m.traffic.cars:
		c.node.queue_free()
	m.traffic.cars.clear()
	m.jams.levels.fill(0)
	m.jams.place(m.route, m.traffic)
	m.hidden.setup(m.route, -1, [])
	m.hud._pads["round"].visible = false   # turning round would build the road again
	_cam = m.cam_mode
	m.cam_mode = 1
	touches = 0
	time = 0.0
	_still = 0.0
	_sore = 0.0
	_fast = false
	_things.clear()
	_lay_out(i)
	m.state = m.MENU
	m._on_start()


func _put(s: float, d: float) -> void:
	var p: Player = hub.main.player
	p.turn_into(hub.main.route, s)
	p.d = d
	p.speed = 0.0
	p.position = hub.main.route.point(s, d)
	_before = Vector3(s, d, p.yaw)


func _lay_out(i: int) -> void:
	var s := Route.STAGE_S[STAGE]
	var p: Player = hub.main.player
	var long := p.length
	var wide := p.width
	match i:
		0:
			_put(s - 62.0, Route.LANE_OUTER)
			_box(s, Route.BAY_D, long + 3.0, wide + 1.3)
		1:
			_put(s - 95.0, Route.LANE_OUTER)
			_box(s - long * 0.5, Route.LANE_OUTER, long + 2.4, wide + 1.6)
		2:
			_put(s - 80.0, Route.LANE_OUTER)
			for n in 5:
				_cone(s - 62.0 + n * 14.0, -4.6 - 1.6 * (1 if n % 2 == 0 else -1))
			_box(s + 16.0, Route.LANE_OUTER, long + 3.0, wide + 1.6)
		3:
			_put(s + 16.0, Route.LANE_OUTER)
			for n in 8:
				for side: float in [-1.0, 1.0]:
					_cone(s + 10.0 - n * 5.0, Route.LANE_OUTER + side * (wide * 0.5 + 0.75))
			_box(s - 31.0, Route.LANE_OUTER, long + 3.0, wide + 1.3)
		4, 5:
			var room := long + (5.2 if i == 4 else 3.4)
			_put(s - 34.0, Route.LANE_OUTER)
			_matatu(s + room * 0.5 + 2.4, Route.BAY_D)
			_matatu(s - room * 0.5 - 2.4, Route.BAY_D)
			_box(s, Route.BAY_D, room, wide + 1.2)


func _matatu(s: float, d: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s)
	var v := Vehicles.traffic("matatu", rng)
	v.node.position = hub.main.route.point(s, d)
	v.node.rotation.y = hub.main.route.yaw_at(s)
	hub.props.add_child(v.node)
	_things.append(Rect2(s - v.length * 0.5, d - v.width * 0.5, v.length, v.width))


func _cone(s: float, d: float) -> void:
	var k := Kit.new()
	var plastic := Mats.plain("plastic", 0.4)
	var p: Vector3 = hub.main.route.point(s, d)
	k.cyl(plastic, p, p + Vector3(0, 0.8, 0), 0.22, 0.05, 10, Color("e0561b"))
	k.cyl(plastic, p + Vector3(0, 0.35, 0), p + Vector3(0, 0.53, 0), 0.15, 0.11, 10, Color("eeebe2"), 0.5, false)
	hub.props.add_child(k.node())
	_things.append(Rect2(s - 0.18, d - 0.18, 0.36, 0.36))


## The place to stop in, painted on the road.
func _box(s: float, d: float, long: float, wide: float) -> void:
	_goal = Rect2(s - long * 0.5, d - wide * 0.5, long, wide)
	var k := Kit.new()
	var r: Route = hub.main.route
	var m := Mats.plain("place_glow", 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bar := func(a: float, b: float, c: float, e: float) -> void:
		k.quad(m, r.point(a, c, 0.05), r.point(a, e, 0.05), r.point(b, e, 0.05), r.point(b, c, 0.05), Vector3.UP, Rect2(0, 0, 1, 1), GOAL)
	bar.call(_goal.position.x, _goal.position.x + 0.25, _goal.position.y, _goal.end.y)
	bar.call(_goal.end.x - 0.25, _goal.end.x, _goal.position.y, _goal.end.y)
	bar.call(_goal.position.x, _goal.end.x, _goal.position.y, _goal.position.y + 0.25)
	bar.call(_goal.position.x, _goal.end.x, _goal.end.y - 0.25, _goal.end.y)
	hub.props.add_child(k.node(false))
	var l := Label3D.new()
	l.text = "Stop here"
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = GOAL
	l.position = r.point(s, d, 4.2)
	hub.props.add_child(l)


## Points around the car, as (s, d).
func _edge() -> Array[Vector2]:
	var p: Player = hub.main.player
	var turn := -wrapf(p.yaw - hub.main.route.yaw_at(p.s), -PI, PI)
	var out: Array[Vector2] = []
	for x: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for y: float in [-0.5, 0.5]:
			out.append(Vector2(p.s, p.d) + Vector2(x * p.length, y * p.width).rotated(turn))
	for x: float in [-0.5, 0.5]:
		out.append(Vector2(p.s, p.d) + Vector2(x * p.length, 0.0).rotated(turn))
	return out


func inside() -> bool:
	return _edge().all(func(q: Vector2) -> bool: return _goal.grow(0.08).has_point(q))


func step(dt: float) -> void:
	if running < 0:
		return
	var m := hub.main
	var p: Player = m.player
	m.roam.metres = 0.0          # a test costs no fuel
	time += dt
	_sore = maxf(0.0, _sore - dt)
	_fast = _fast or p.kmh() > 38.0
	m.hud._money.text = "Driving test"
	m.hud._target.text = TESTS[running][0]
	m.hud._seats.text = "Three stars: %d s" % int(TESTS[running][2])
	if _hits():
		if _sore <= 0.0:
			touches += 1
			m.sfx.play("crash")
		_sore = 1.0
		p.speed = 0.0
		p.yaw = _before.z
		p.shove(_before.x, _before.y)
	else:
		_before = Vector3(p.s, p.d, p.yaw)
	_still = _still + dt if p.kmh() < 0.8 and inside() and (running != 1 or _fast) else 0.0
	if _still > 0.7:
		_end(rate(running, time, touches))
	elif p.s > Route.STAGE_S[STAGE] + 75.0 or time > 150.0:
		_end(0)


func _hits() -> bool:
	var edge := _edge()
	var p: Player = hub.main.player
	var turn := -wrapf(p.yaw - hub.main.route.yaw_at(p.s), -PI, PI)
	for t in _things:
		for q in edge:
			if t.has_point(q):
				return true
		# A cone can slip between the points, so look from its side as well.
		var c := (t.get_center() - Vector2(p.s, p.d)).rotated(-turn)
		if absf(c.x) < p.length * 0.5 and absf(c.y) < p.width * 0.5:
			return true
	return false


static func rate(i: int, seconds: float, hit: int) -> int:
	if hit == 0 and seconds <= TESTS[i][2]:
		return 3
	return 2 if hit <= 1 and seconds <= TESTS[i][2] * 1.7 else 1


func offer() -> Dictionary:
	if running < 0:
		return {}
	return {"text": "%s\n%d s   Touches: %d" % [TESTS[running][1], int(time), touches], "buttons": ["Give up"], "act": func(_i: int) -> void: _end(0)}


func _end(got: int) -> void:
	var m := hub.main
	var i := running
	var more := maxi(0, got - int(stars.get(i, 0)))
	stars[i] = maxi(got, int(stars.get(i, 0)))
	hub.career.money += more * PRIZE
	hub.career.story.boost.add(more * Boost.TEST_STAR)
	hub.save()
	stop()
	m.state = m.RESULT
	m._again = false
	m.player.locked = true
	m.sfx.engine(false)
	m.sfx.play("win" if got > 0 else "door")
	var lines: Array = [["Time", "%d s" % int(time)], ["Three stars in", "%d s, no touches" % int(TESTS[i][2])], ["Touches", str(touches)]]
	if more > 0:
		lines.append(["Prize", "KSh %d" % (more * PRIZE), true])
		lines.append(["Double XP", "+ %d min" % (more * Boost.TEST_STAR)])
	m.hud.panel(TESTS[i][0] + ": " + (["not this time", "one star", "two stars", "three stars!"][got]), lines, "Carry on")


## Also when the player goes home from the pause screen.
func stop() -> void:
	if running >= 0:
		running = -1
		hub.main.roam = null
		hub.main.cam_mode = _cam


func menu() -> void:
	stop()
