class_name Trip
extends Node3D
## Passengers, fares, comfort and the owner's target for one trip.

signal message(text: String, good: bool)
signal sound(name: String)
signal finished(result: Dictionary)
signal boarded(dest: int, paid: int)
signal got_off(seat: int)
signal on_time(stage: int, pay: int)

const SEATS := 14
const TARGET := 1200
const HAIL_FARE := 80
# The timetable: seconds allowed per metre of road and per stage, and what each stage reached on time pays.
const PACE := 0.1
const DIRT_PACE := 0.05       # added for each metre of dirt road
const STOP_TIME := 15.0
const ON_TIME_PAY := 25
const STANDING := 4           # how many can squeeze in beyond the seats

var route: Route
# Set by main before setup(), from the car being driven.
var seats := SEATS
var target := TARGET
var last_stage := 4
var more_waiting := 0
var comfort_factor := 1.0
var board_time := 1.0         # less when people trust the driver
var riders: Riders            # people for other routes, or null
var extras: Array[TripExtra] = []   # passenger features, set by main before setup()
var rules: Violations
var traffic_ahead := false
var hailers: Array[Dictionary] = []
var knocks := 0
var free_drive := false      # a private car: no passengers
var rng := RandomNumberGenerator.new()
var waiting: Array = []       # one list of {node, dest} per stage
var aboard: Array[Dictionary] = []
var fares := 0
var tips := 0
var carried := 0
var comfort := 100.0
var time := 0.0
var next_stage := 1
var due: Array[float] = []   # when each stage should be reached, empty for a private drive
var punctual := 0            # pay earned for being on time
var stages_on_time := 0
var at_stage := -1
var done := false
var _timer := 0.0
var _harsh := 0.0
var _said_full := false
var _greeted := -1


func setup(r: Route) -> void:
	route = r
	rng.randomize()
	if rules and not free_drive:
		due = timetable(route.STAGE_S)
	for i in Route.STAGE_S.size():
		var list: Array[Dictionary] = []
		if i < Route.STAGE_S.size() - 1 and not free_drive:
			var count := 9 + more_waiting if i == 0 else rng.randi_range(4, 7) + more_waiting
			for j in count:
				var p := Vehicles.person(rng)
				_stand(p, i, j)
				add_child(p)
				list.append({"node": p, "dest": rng.randi_range(i + 1, Route.STAGE_S.size() - 1)})
		waiting.append(list)
	if riders:
		add_child(riders)
		riders.setup(self)
	for x in extras:
		add_child(x)
		x.setup(self)
	_place_hailers()


## Set once at the start, so a clever way round a jam beats the clock.
static func timetable(stages: Array[float]) -> Array[float]:
	var out: Array[float] = [0.0]
	var dirt := 0.0
	for i in range(1, stages.size()):
		var s := stages[i - 1] + 5.0
		while s < stages[i]:
			dirt += 10.0 if Route.surface_at(s) == "dirt" else 0.0
			s += 10.0
		out.append((stages[i] - stages[0]) * PACE + dirt * DIRT_PACE + i * STOP_TIME)
	return out


## Seconds left until the next stage is due. Negative when late.
func time_left() -> float:
	return due[mini(next_stage, last_stage)] - time if not due.is_empty() else 0.0


func _clock_in(stage: int) -> bool:
	if due.is_empty() or time > due[stage]:
		return false
	# The last stage counts once for every leg of the route.
	var pay := ON_TIME_PAY * (last_stage if stage >= last_stage else 1)
	punctual += pay
	stages_on_time += 1
	on_time.emit(stage, pay)
	message.emit("On time! + KSh %d" % pay, true)
	sound.emit("coin")
	return true


func _stand(p: Node3D, i: int, j: int) -> void:
	p.position = route.point(Route.STAGE_S[i] + 3.0 - j * 1.15, -13.1 - (j % 2) * 0.75, 0.16)
	p.rotation.y = route.yaw_at(Route.STAGE_S[i]) - PI / 2.0 + rng.randf_range(-0.4, 0.4)


## The trip turned onto a back road: the stages ahead have moved.
func reroute(r: Route) -> void:
	route = r
	for i in waiting.size():
		for j in waiting[i].size():
			_stand(waiting[i][j].node, i, j)
	if riders:
		riders.stand()
	for h in hailers:
		h.node.queue_free()
	hailers.clear()
	_place_hailers()


## People who wave between stages. Stopping for them pays, but it is an offence.
func _place_hailers() -> void:
	if free_drive or rules == null:
		return
	for i in Route.STAGE_S.size() - 1:
		if rng.randf() < 0.3:
			continue
		var s := Route.STAGE_S[i] + rng.randf_range(0.3, 0.75) * (Route.STAGE_S[i + 1] - Route.STAGE_S[i])
		if absf(s - Route.POLICE_S) < 130.0 or Route.near_stage(s, 60.0):
			continue
		var side := -7.2 if Route.on_back(s) else -12.6
		var p := Vehicles.person(rng)
		p.position = route.point(s, side, StreetSet.ground(route, s))
		p.rotation.y = route.yaw_at(s) - PI / 2.0
		add_child(p)
		Vehicles.act(p, "hail")
		hailers.append({"node": p, "s": s, "dest": i + 1, "wait": 0.0})


func _hail(dt: float, p: Player) -> void:
	for h in hailers:
		if absf(h.s - p.s) < 8.0 and p.kmh() < 1.5 and p.d < (-1.0 if Route.on_back(h.s) else -5.0) and aboard.size() < seats:
			h.wait += dt
			if h.wait > 0.8:
				hailers.erase(h)
				_board(h, HAIL_FARE, p)
				if rules:
					rules.picked_up_outside()
				return


## What a fare comes to after every feature has had its say.
func price(paid: int) -> int:
	for x in extras:
		paid = x.fare(paid)
	return paid


func _board(w: Dictionary, paid: int, p: Player) -> void:
	paid = price(paid)
	var seat := 1
	while aboard.any(func(a: Dictionary) -> bool: return a.get("seat", 0) == seat):
		seat += 1
	aboard.append({"dest": w.dest, "late": false, "seat": seat, "look": w.node.mesh, "size": w.node.scale.x})
	carried += 1
	fares += paid
	boarded.emit(w.dest, paid)
	sound.emit("coin")
	message.emit("+ KSh %d fare" % paid, true)
	for x in extras:
		x.got_in(aboard.back())
	var door := route.point(p.s - 0.6, p.d - 1.1, 0.1)
	Vehicles.act(w.node, "run")
	var tw := create_tween()
	tw.tween_property(w.node, "position", door, 0.4)
	tw.tween_callback(w.node.queue_free)


## True while the seats are full and someone at the stage would stand.
func can_squeeze() -> bool:
	return at_stage >= 0 and at_stage < last_stage and aboard.size() >= seats and aboard.size() < seats + STANDING and not waiting[at_stage].is_empty()


func squeeze(p: Player) -> void:
	if can_squeeze() and p.kmh() < 1.5:
		var w: Dictionary = waiting[at_stage].pop_front()
		w.dest = maxi(w.dest, at_stage + 1)
		_board(w, fare(w.dest - at_stage), p)


static func fare(hops: int) -> int:
	return Route.fare(hops)


func step(dt: float, p: Player) -> void:
	if done:
		return
	time += dt
	_comfort(dt, p)
	if rules:
		rules.step(dt, p, self)
	_hail(dt, p)
	if riders:
		riders.step(p)
	at_stage = -1
	for i in Route.STAGE_S.size():
		var off := p.s - Route.STAGE_S[i]
		if absf(off) < Route.BAY_HALF_LEN - 2.0 and p.d < -8.3:
			at_stage = i
		if i == next_stage and off > Route.BAY_HALF_LEN + 6.0:
			_missed(i)
	for x in extras:
		x.step(dt, p)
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
		if riders:
			riders.passed += upset
		comfort = maxf(0.0, comfort - 6.0)
		message.emit("Shukisha! You passed a passenger's stop", false)


func _serve(dt: float, p: Player) -> void:
	_timer -= dt
	if _timer > 0.0:
		return
	if at_stage >= next_stage:
		next_stage = at_stage + 1
		if _clock_in(at_stage):
			_timer = 1.0         # a moment to read the good news
			return
	for a in aboard:
		if a.dest <= at_stage:
			_drop(a, p)
			_timer = 0.38
			return
	if at_stage >= last_stage:
		_finish()
		return
	var list: Array = waiting[at_stage]
	if not list.is_empty() and aboard.size() < seats:
		var w: Dictionary = list.pop_front()
		if extras.any(func(x: TripExtra) -> bool: return x.turns_away(w)):
			_timer = 0.4
			return
		if w.dest <= at_stage:
			w.dest = at_stage + 1
		_board(w, fare(w.dest - at_stage), p)
		_timer = 0.5 * board_time
	elif riders and riders.board_next(p):
		_timer = 0.5 * board_time
	elif aboard.size() >= seats and not _said_full:
		_said_full = true
		message.emit("Full! Twende, let's go!", true)
	elif list.is_empty() and _greeted != at_stage:
		_greeted = at_stage
		message.emit("Safari njema!" if free_drive else "Everyone is in. Twende!", true)


func _drop(a: Dictionary, p: Player) -> void:
	aboard.erase(a)
	got_off.emit(a.get("seat", 0))
	for x in extras:
		x.got_off(a)
	_said_full = false
	if a.has("wrong"):
		riders.let_down(a)
	if comfort >= 70.0 and not a.late:
		var tip := 5 if comfort < 90.0 else 10
		tips += tip
		message.emit("Asante! + KSh %d tip" % tip, true)
		sound.emit("coin")
	else:
		sound.emit("door")
	var n := Vehicles.person(rng)
	if a.get("look"):
		n.mesh = a.look      # the same person who got in
	n.position = route.point(p.s - 0.6, p.d - 1.1, 0.1)
	n.rotation.y = p.yaw + PI / 2.0
	add_child(n)
	Vehicles.act(n, "walk")
	var tw := create_tween()
	tw.tween_property(n, "position", route.point(p.s - 1.0 + rng.randf_range(-4.0, 4.0), -13.6, 0.16), 1.0)
	tw.tween_callback(Vehicles.act.bind(n, "idle"))
	tw.tween_interval(6.0)
	tw.tween_callback(n.queue_free)


func _comfort(dt: float, p: Player) -> void:
	if aboard.is_empty():
		return
	var rough := maxf(0.0, p.slowing - 6.0) * 2.4 + maxf(0.0, p.side_force - 4.3) * 5.0
	rough *= (1.0 + 0.2 * maxi(0, aboard.size() - seats)) / comfort_factor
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
	knocks += 1
	if not aboard.is_empty():
		comfort = maxf(0.0, comfort - clampf(strength * 1.6, 2.0, 16.0) / comfort_factor)
	message.emit(text, false)


func _finish() -> void:
	done = true
	finished.emit({"fares": fares, "tips": tips, "fines": fines(), "offences": rules.caught if rules else [], "knocks": knocks, "carried": carried, "comfort": comfort,
		"time": time, "target": target, "on_time": punctual, "stages_on_time": stages_on_time, "stages": last_stage})


func fines() -> int:
	return rules.fines() if rules else 0
