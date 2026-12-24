class_name Traffic
extends Node3D
## Other vehicles. They keep to their lanes, keep their distance, and are recycled around the player.

signal crashed(strength: float)

const AHEAD := 230.0
const BEHIND := 90.0

var route: Route
var signs: RoadSigns
var rng := RandomNumberGenerator.new()
var cars: Array[Dictionary] = []
var _cooldown := 0.0


func setup(r: Route, player_s: float) -> void:
	route = r
	rng.seed = 77 if r.reversed_trip else 33
	for c in cars:
		c.node.queue_free()
	cars.clear()
	var same := ["car", "matatu", "lorry", "boda", "suv", "bus", "boda", "car", "matatu"]
	var other := ["car", "matatu", "suv", "lorry", "boda", "car", "bus"]
	for i in same.size():
		_add(same[i], 1, player_s + 35.0 + i * 24.0)
	for i in other.size():
		_add(other[i], -1, player_s + 20.0 + i * 32.0)


func _add(kind: String, dir: int, s: float) -> void:
	var v := Vehicles.traffic(kind, rng)
	add_child(v.node)
	var c := {"node": v.node, "length": v.length, "width": v.width, "kind": kind, "dir": dir, "s": s, "d": 0.0, "v": 8.0, "want": 10.0, "push": 0.0}
	_assign(c)
	cars.append(c)


func _assign(c: Dictionary) -> void:
	var inner: bool = rng.randf() < 0.45 and c.kind != "boda"
	c.d = (Route.LANE_INNER if inner else Route.LANE_OUTER) * c.dir
	if c.kind == "boda":
		c.d = -7.3 * c.dir
	var base: float = {"lorry": 9.0, "boda": 10.5, "bus": 11.0}.get(c.kind, 12.5)
	c.want = base + rng.randf_range(-1.0, 1.5) + (2.5 if inner else 0.0)
	c.v = c.want
	c.push = 0.0


func _free_spot(s: float, d: float, me: Dictionary) -> bool:
	for o in cars:
		if not is_same(o, me) and absf(o.d - d) < 2.0 and absf(o.s - s) < 16.0:
			return false
	return true


func step(dt: float, p: Player) -> void:
	_cooldown = maxf(0.0, _cooldown - dt)
	for c in cars:
		var gap := 999.0
		var lead := 99.0
		for o in cars:
			if is_same(o, c) or o.dir != c.dir or absf(o.d - c.d) > (o.width + c.width) * 0.5 + 0.1:
				continue
			var g: float = (o.s - c.s) * c.dir - (o.length + c.length) * 0.5
			if g > -1.0 and g < gap:
				gap = g
				lead = o.v
		if c.dir == 1 and absf(p.d - c.d) < (Player.WIDTH + c.width) * 0.5 + 0.25:
			var g2: float = p.s - c.s - (Player.LENGTH + c.length) * 0.5
			if g2 > -1.0 and g2 < gap:
				gap = g2
				lead = maxf(p.speed, 0.0)
		var stop: float = signs.stop_in(c.s + c.length * 0.5 * c.dir, c.dir, c.v) if signs else INF
		if stop + 2.0 < gap:
			gap = stop + 2.0
			lead = 0.0
		var safe := lead + (gap - 3.0 - lead * 0.6) * 0.7
		var goal: float = clampf(minf(c.want, safe), 0.0, c.want)
		c.v = move_toward(c.v, goal, (6.5 if goal < c.v else 2.0) * dt)
		c.s += c.v * c.dir * dt
		c.push = move_toward(c.push, 0.0, dt * 0.8)
		var rel: float = c.s - p.s
		if rel < -BEHIND or rel > AHEAD + 30.0:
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
			c.node.rotation.y = yaw if c.dir == 1 else yaw + PI
		if c.dir == 1 and c.node.visible:
			_touch(c, p)


func _touch(c: Dictionary, p: Player) -> void:
	var ds: float = c.s - p.s
	var dd: float = c.d + c.push - p.d
	var hl: float = (c.length + Player.LENGTH) * 0.5
	var hw: float = (c.width + Player.WIDTH) * 0.5
	if absf(ds) >= hl or absf(dd) >= hw:
		return
	var closing := p.speed - float(c.v)
	if hw - absf(dd) < 0.55 and hw - absf(dd) < hl - absf(ds):
		p.shove(p.s, c.d + c.push - (signf(dd) if dd != 0.0 else 1.0) * (hw + 0.02))
		c.push = clampf(c.push + signf(dd) * 0.12, -0.4, 0.4)
		p.speed *= 0.93
		_report(2.0)
	elif ds > 0.0:
		p.shove(c.s - hl - 0.05, p.d)
		c.v = minf(c.v + maxf(closing, 0.0) * 0.35, 20.0)
		p.speed = minf(p.speed, maxf(float(c.v) * 0.7, 0.0))
		if closing > 0.8:
			_report(closing)
	else:
		c.s = p.s - hl - 0.05
		c.v = minf(c.v, maxf(p.speed, 0.0))


func _report(strength: float) -> void:
	if _cooldown <= 0.0:
		_cooldown = 1.4
		crashed.emit(strength)
