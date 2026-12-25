class_name Traffic
extends Node3D
## Other vehicles. They keep to their lanes, keep their distance, and are recycled around the player.

signal crashed(strength: float)

const AHEAD := 230.0
const BEHIND := 90.0
const ROCKS := 90.0           # further off than this nobody sees a car rock on a bump
const GHOST := 0.14           # how much of a vehicle is left when it hides the player's car

var route: Route
var signs: RoadSigns
var jams: Jams
var time := 0.0
var rng := RandomNumberGenerator.new()
var cars: Array[Dictionary] = []
var _cooldown := 0.0
var manners := GivingWay.new()
var cut_in := false           # the last crash came from moving over in front of somebody


func setup(r: Route, player_s: float) -> void:
	route = r
	rng.seed = 77 if r.reversed_trip else 33
	for c in cars:
		c.node.queue_free()
	cars.clear()
	manners = GivingWay.new()
	var same := ["car", "matatu", "lorry", "boda", "suv", "bus", "boda", "car", "matatu"]
	var other := ["car", "matatu", "suv", "lorry", "boda", "car", "bus"]
	if r.id == "rongai":
		same = ["nganya", "car", "matatu", "boda", "lorry", "nganya", "boda", "suv", "matatu"]
		other = ["matatu", "car", "nganya", "lorry", "boda", "suv", "matatu"]
	if r.id == "magadi":
		same = ["lorry", "matatu", "boda", "suv", "boda"]
		other = ["lorry", "boda", "matatu", "suv"]
	for i in same.size():
		_add(same[i], 1, player_s + 35.0 + i * 24.0)
	for i in other.size():
		_add(other[i], -1, player_s + 20.0 + i * 32.0)


func _add(kind: String, dir: int, s: float) -> Dictionary:
	var v := Vehicles.traffic(kind, rng)
	add_child(v.node)
	var c := {"node": v.node, "length": v.length, "width": v.width, "kind": kind, "model": v.model, "dir": dir, "s": s, "d": 0.0, "v": 8.0, "want": 10.0, "push": 0.0, "lane": 0.0,
		"box": _bounds(v.node), "fade": 1.0}
	_assign(c)
	cars.append(c)
	return c


## A car kept off the road until a jam needs it.
func add_spare(kind: String) -> Dictionary:
	var c := _add(kind, 1, -9999.0)
	c.spare = true
	c.node.visible = false
	return c


## One of the player's own crews in a convoy. Convoy sets its lane and pace; it is never moved to another place.
func add_own(node: Node3D, length: float, width: float, s: float) -> Dictionary:
	var c := {"node": node, "length": length, "width": width, "kind": "matatu", "model": CarData.of(node.car_id).model if node is Player else "", "dir": 1, "s": s, "d": Route.LANE_OUTER, "v": 0.0, "want": 0.0, "push": 0.0, "lane": Route.LANE_OUTER,
		"box": _bounds(node), "fade": 1.0, "own": true}
	# Nobody else stands where it starts.
	for o in cars:
		if o.dir == 1 and not o.has("own") and absf(o.s - s) < 18.0:
			o.s = -9999.0 if o.has("spare") else o.s + 60.0
	cars.append(c)
	return c


## Room beside a crew's vehicle to change lanes.
func lane_clear(me: Dictionary, d: float) -> bool:
	return not cars.any(func(o: Dictionary) -> bool: return not is_same(o, me) and absf(o.d - d) < 1.8 and absf(o.s - me.s) < (o.length + me.length) * 0.5 + 2.5)


## Room for a car to change lanes, with time for whoever comes up behind it there.
func place_free(me: Dictionary, d: float, p: Player) -> bool:
	for o in cars:
		if o.dir == me.dir and not is_same(o, me) and minf(absf(o.d - d), absf(float(o.get("to", o.lane)) - d)) < 1.8 \
				and not _apart((o.s - me.s) * me.dir, (o.length + me.length) * 0.5, me.v, o.v):
			return false
	# The lane the player shows to be going to is taken as well.
	return me.dir != 1 or minf(absf(p.d - d), absf(p.d + p.signals.side * 3.4 - d)) > 2.4 or _apart(p.s - me.s, (p.length + me.length) * 0.5, me.v, p.speed)


## Whether another vehicle, this far ahead (or behind, when negative), leaves room.
static func _apart(ahead: float, half: float, mine: float, other: float) -> bool:
	if ahead > 0.0:
		return ahead > half + 4.0 + maxf(mine - other, 0.0) * 1.5
	return -ahead > half + 4.0 + maxf(other - mine, 0.0) * 2.5


func _assign(c: Dictionary) -> void:
	c.erase("to")
	c.erase("saw")
	var inner: bool = rng.randf() < 0.45 and c.kind != "boda"
	c.d = (Route.LANE_INNER if inner else Route.LANE_OUTER) * c.dir
	if c.kind == "boda":
		c.d = -7.3 * c.dir
	c.lane = c.d
	c.d = _lane_at(c)
	var base: float = {"lorry": 9.0, "boda": 10.5, "bus": 11.0}.get(c.kind, 12.5)
	c.want = base + rng.randf_range(-1.0, 1.5) + (2.5 if inner else 0.0)
	c.v = c.want
	c.push = 0.0


## A back road has one lane each way.
func _lane_at(c: Dictionary) -> float:
	if Route.on_back(c.s):
		return (-4.5 if c.kind == "boda" else Route.LANE_INNER) * c.dir
	return c.lane


func _free_spot(s: float, d: float, me: Dictionary) -> bool:
	for o in cars:
		if not is_same(o, me) and absf(o.d - d) < 2.0 and absf(o.s - s) < 16.0:
			return false
	return true


func step(dt: float, p: Player) -> void:
	_cooldown = maxf(0.0, _cooldown - dt)
	time += dt
	# Every car looks at every other one, so the numbers it needs lie in plain lists, which are much quicker to read.
	var at := PackedFloat64Array()
	var across := PackedFloat64Array()
	var pace := PackedFloat64Array()
	var size := PackedFloat64Array()
	var wide := PackedFloat64Array()
	var same := {1: PackedInt32Array(), -1: PackedInt32Array()}
	for i in cars.size():
		var c := cars[i]
		at.append(c.s)
		across.append(c.d)
		pace.append(c.v)
		size.append(c.length)
		wide.append(c.width)
		same[c.dir].append(i)
	manners.look(dt, p, cars)
	for me in cars.size():
		var c := cars[me]
		if c.s < -9000.0:
			continue
		var gap := 999.0
		var lead := 99.0
		var way := float(c.dir)
		var here: float = c.s
		var line: float = c.d
		var long: float = c.length
		var girth: float = c.width
		var near: PackedInt32Array = same[c.dir]
		for i in near:
			var g := (at[i] - here) * way - (size[i] + long) * 0.5
			if g > -1.0 and g < gap and i != me and absf(across[i] - line) <= (wide[i] + girth) * 0.5 + 0.1:
				gap = g
				lead = pace[i]
		if c.dir == 1 and absf(p.d - c.d) < (p.width + c.width) * 0.5 + 0.25:
			var g2: float = p.s - c.s - (p.length + c.length) * 0.5
			if g2 > -1.0 and manners.sees(c, p, dt) and g2 < gap:
				gap = g2
				lead = maxf(p.speed, 0.0)
		else:
			c.saw = 0.0
		var stop: float = signs.stop_in(c.s + c.length * 0.5 * c.dir, c.dir, c.v) if signs else INF
		if stop + 2.0 < gap:
			gap = stop + 2.0
			lead = 0.0
		var wait := jams.gate(c) if jams else INF
		if wait + 2.0 < gap:
			gap = wait + 2.0
			lead = 0.0
		var safe := lead + (gap - 3.0 - lead * 0.6) * 0.7
		var goal: float = clampf(minf(c.want * (0.62 if Route.on_back(c.s) else 1.0), safe), 0.0, c.want)
		goal = minf(goal, RoadFeel.pace(c, dt))  # road feel
		goal = minf(goal, manners.pace(c, p))
		manners.pass_by(c, dt, gap, lead, p, self)
		c.v = move_toward(c.v, goal, (6.5 if goal < c.v else 2.0) * dt)
		c.s += c.v * c.dir * dt
		var was: float = c.d
		c.d = move_toward(c.d, _lane_at(c) + RoadFeel.aside(c), dt * 1.2)  # road feel
		c.turn = lerpf(c.get("turn", 0.0), atan2(c.d - was, maxf(c.v, 4.0) * dt), clampf(dt * 4.0, 0.0, 1.0))
		c.push = move_toward(c.push, 0.0, dt * 0.8)
		var rel: float = c.s - p.s
		if c.has("jam") or c.has("own"):
			pass
		elif c.has("spare") and (rel < -BEHIND or rel > AHEAD + 30.0):
			c.s = -9999.0
		elif rel < -BEHIND or rel > AHEAD + 30.0:
			# Same-way cars reappear ahead; oncoming ones too, once they have passed.
			var ns := p.s + AHEAD + rng.randf_range(-20.0, 20.0)
			if rel > 0.0 and c.dir == 1:
				ns = p.s - BEHIND + 15.0
			if ns < Route.LENGTH + 150.0 and ns > 10.0 and _free_spot(ns, c.d, c):
				c.s = ns
				_assign(c)
				if ns < p.s:
					c.v = minf(c.v, maxf(p.speed, 4.0))
		c.node.visible = c.s > 0.0 and c.s < Route.LENGTH + 170.0
		if c.node.visible:
			var yaw := route.yaw_at(c.s)
			c.node.position = route.point(c.s, c.d + c.push)
			c.node.rotation = Vector3(atan(route.slope_at(c.s)) * c.dir, (yaw if c.dir == 1 else yaw + PI) - c.turn * c.dir, 0.0)
			_blink(c)
			if absf(rel) < ROCKS:
				RoadFeel.ride(c, dt)  # road feel
		if c.dir == 1 and c.node.visible:
			_touch(c, p)
		at[me] = c.s
		across[me] = c.d
		pace[me] = c.v


## The indicators of a car that wants to change lanes, or is doing so.
func _blink(c: Dictionary) -> void:
	var side := GivingWay.shown(c)
	if side == 0 and not c.has("lamps"):
		return
	if not c.has("lamps"):
		c.lamps = SignalLamps.on(c.node, c.model, c.length, c.width)
	c.lamps.show_side(side, fmod(time, TurnSignal.BEAT * 2.0) < TurnSignal.BEAT)


func _bounds(n: Node3D) -> AABB:
	var box := AABB()
	for m: MeshInstance3D in _meshes(n):
		var t := Transform3D.IDENTITY
		var up: Node = m
		while up != n:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var b := t * m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box


func _meshes(n: Node) -> Array[Node]:
	var out := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		out.append(n)
	return out.filter(func(m: Node) -> bool: return not m.has_meta("lamp"))


## Turns any vehicle standing between the camera and the player's car into a faint outline.
func clear_view(dt: float, eye: Vector3, p: Player) -> void:
	var back := p.position - Route.forward(p.yaw) * p.length * 0.45
	var side := Route.right(p.yaw) * p.width * 0.4
	for c in cars:
		var blocks := false
		if c.node.visible and absf(c.s - p.s) < 40.0:
			var into: Transform3D = c.node.transform.affine_inverse()
			var box: AABB = c.box.grow(0.2 if c.fade == 1.0 else 0.6)
			var from := into * eye
			for to: Vector3 in [back + Vector3.UP * 1.1, back + side + Vector3.UP * 1.4, back - side + Vector3.UP * 1.4]:
				blocks = blocks or box.has_point(from) or box.intersects_segment(from, into * to) != null
		var fade := move_toward(c.fade, GHOST if blocks else 1.0, dt * 4.0)
		if fade != c.fade:
			_fade(c, fade)


func _fade(c: Dictionary, fade: float) -> void:
	c.fade = fade
	if not c.has("ghost"):
		var ghost := StandardMaterial3D.new()
		ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		c.ghost = ghost
		c.parts = _meshes(c.node).map(func(m: MeshInstance3D) -> Array: return [m, m.material_override])
	c.ghost.albedo_color = Color(0.8, 0.84, 0.9, minf(fade, 0.6))
	for part: Array in c.parts:
		part[0].material_override = c.ghost if fade < 1.0 else part[1]


func _touch(c: Dictionary, p: Player) -> void:
	var ds: float = c.s - p.s
	var dd: float = c.d + c.push - p.d
	var hl: float = (c.length + p.length) * 0.5
	var hw: float = (c.width + p.width) * 0.5
	if absf(ds) >= hl or absf(dd) >= hw:
		return
	var closing := p.speed - float(c.v)
	if hw - absf(dd) < 0.55 and hw - absf(dd) < hl - absf(ds):
		p.shove(p.s, c.d + c.push - (signf(dd) if dd != 0.0 else 1.0) * (hw + 0.02))
		c.push = clampf(c.push + signf(dd) * 0.12, -0.4, 0.4)
		p.speed *= 0.93
		_report(2.0, p.signals.side != 0 and p.signals.side == int(signf(dd)))
	elif ds > 0.0:
		p.shove(c.s - hl - 0.05, p.d)
		c.v = minf(c.v + maxf(closing, 0.0) * 0.35, 20.0)
		p.speed = minf(p.speed, maxf(float(c.v) * 0.7, 0.0))
		if closing > 0.8:
			_report(closing)
	else:
		# Somebody who had no time to stop for a car that moved over in front of him.
		if closing < -1.5 and GivingWay.cut_in(c):
			p.speed -= closing * 0.3
			_report(-closing, true)
		c.s = p.s - hl - 0.05
		c.v = minf(c.v, maxf(p.speed, 0.0))


func _report(strength: float, over := false) -> void:
	if _cooldown <= 0.0:
		cut_in = over
		_cooldown = 1.4
		crashed.emit(strength)
