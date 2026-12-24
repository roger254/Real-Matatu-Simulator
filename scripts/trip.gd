class_name Trip
extends Node3D
## Passengers, fares, comfort and the owner's target for one trip.

signal message(text: String, good: bool)
signal sound(name: String)
signal finished(result: Dictionary)

const SEATS := 14
const TARGET := 1200
const FINE := 300

var route: Route
var rng := RandomNumberGenerator.new()
var waiting: Array = []       # one list of {node, dest} per stage
var aboard: Array[Dictionary] = []
var fares := 0
var tips := 0
var fines := 0
var carried := 0
var comfort := 100.0
var time := 0.0
var next_stage := 1
var at_stage := -1
var done := false
var _timer := 0.0
var _police_done := false
var _harsh := 0.0
var _said_full := false
var _greeted := -1


func setup(r: Route) -> void:
	route = r
	rng.randomize()
	for i in Route.STAGE_S.size():
		var list: Array[Dictionary] = []
		if i < Route.STAGE_S.size() - 1:
			var count := 9 if i == 0 else rng.randi_range(4, 7)
			for j in count:
				var p := Vehicles.person(rng)
				p.position = route.point(Route.STAGE_S[i] + 3.0 - j * 1.15, -13.1 - (j % 2) * 0.75, 0.16)
				p.rotation.y = route.yaw_at(Route.STAGE_S[i]) - PI / 2.0 + rng.randf_range(-0.4, 0.4)
				add_child(p)
				list.append({"node": p, "dest": rng.randi_range(i + 1, Route.STAGE_S.size() - 1)})
		waiting.append(list)


static func fare(hops: int) -> int:
	return 30 + 20 * hops


func step(dt: float, p: Player) -> void:
	if done:
		return
	time += dt
	_comfort(dt, p)
	_police(p)
	at_stage = -1
	for i in Route.STAGE_S.size():
		var off := p.s - Route.STAGE_S[i]
		if absf(off) < Route.BAY_HALF_LEN - 2.0 and p.d < -8.3:
			at_stage = i
		if i == next_stage and off > Route.BAY_HALF_LEN + 6.0:
			_missed(i)
	if at_stage >= 0 and p.kmh() < 1.5:
		_serve(dt, p)
	else:
		_timer = 0.35


func _missed(i: int) -> void:
	next_stage = i + 1
	var upset := 0
	for a in aboard:
		if a.dest == i:
			a.dest = i + 1
			a.late = true
			upset += 1
	if upset > 0:
		comfort = maxf(0.0, comfort - 6.0)
		message.emit("Shukisha! You passed a passenger's stop", false)


func _serve(dt: float, p: Player) -> void:
	_timer -= dt
	if _timer > 0.0:
		return
	if at_stage >= next_stage:
		next_stage = at_stage + 1
	for a in aboard:
		if a.dest <= at_stage:
			_drop(a, p)
			_timer = 0.38
			return
	if at_stage == Route.STAGE_S.size() - 1:
		_finish()
		return
	var list: Array = waiting[at_stage]
	if not list.is_empty() and aboard.size() < SEATS:
		var w: Dictionary = list.pop_front()
		if w.dest <= at_stage:
			w.dest = at_stage + 1
		aboard.append({"dest": w.dest, "late": false})
		carried += 1
		var paid := fare(w.dest - at_stage)
		fares += paid
		sound.emit("coin")
		message.emit("+ KSh %d fare" % paid, true)
		var door := route.point(p.s - 0.6, p.d - 1.1, 0.1)
		var tw := create_tween()
		tw.tween_property(w.node, "position", door, 0.4)
		tw.tween_callback(w.node.queue_free)
		_timer = 0.5
	elif aboard.size() >= SEATS and not _said_full:
		_said_full = true
		message.emit("Full! Twende, let's go!", true)
	elif list.is_empty() and _greeted != at_stage:
		_greeted = at_stage
		message.emit("Everyone is in. Twende!", true)


func _drop(a: Dictionary, p: Player) -> void:
	aboard.erase(a)
	_said_full = false
	if comfort >= 70.0 and not a.late:
		var tip := 5 if comfort < 90.0 else 10
		tips += tip
		message.emit("Asante! + KSh %d tip" % tip, true)
		sound.emit("coin")
	else:
		sound.emit("door")
	var n := Vehicles.person(rng)
	n.position = route.point(p.s - 0.6, p.d - 1.1, 0.1)
	n.rotation.y = p.yaw + PI / 2.0
	add_child(n)
	var tw := create_tween()
	tw.tween_property(n, "position", route.point(p.s - 1.0 + rng.randf_range(-4.0, 4.0), -13.6, 0.16), 1.0)
	tw.tween_interval(6.0)
	tw.tween_callback(n.queue_free)


func _comfort(dt: float, p: Player) -> void:
	if aboard.is_empty():
		return
	var rough := maxf(0.0, p.slowing - 6.0) * 2.4 + maxf(0.0, p.side_force - 4.3) * 5.0
	if rough > 0.0:
		comfort = maxf(0.0, comfort - rough * dt)
		_harsh += dt
		if _harsh > 0.7:
			_harsh = -3.0
			message.emit("Pole pole, dereva! (Gently, driver!)", false)
	else:
		_harsh = move_toward(_harsh, 0.0, dt)
		comfort = minf(100.0, comfort + 0.22 * dt)


func jolt(strength: float, text: String) -> void:
	if done:
		return
	if not aboard.is_empty():
		comfort = maxf(0.0, comfort - clampf(strength * 1.6, 2.0, 16.0))
	message.emit(text, false)


func _police(p: Player) -> void:
	if _police_done or p.s < Route.POLICE_S - 8.0:
		return
	_police_done = true
	if p.kmh() > 83.0:
		fines += FINE
		sound.emit("whistle")
		message.emit("Speeding at %d km/h! Fine KSh %d" % [p.kmh(), FINE], false)
	else:
		message.emit("Speed check passed. Safi!", true)


func _finish() -> void:
	done = true
	var keep := maxi(0, fares - TARGET) + tips - fines
	finished.emit({"fares": fares, "tips": tips, "fines": fines, "carried": carried, "comfort": comfort,
		"time": time, "target": TARGET, "keep": maxi(0, keep)})
