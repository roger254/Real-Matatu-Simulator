class_name Walkers
extends Node3D
## Gives the people beside the road something to do. Many of those the street sets out start to walk; the
## rest stop to talk to a neighbour, mind their stall or look around. Some cross at the lights on red.
## Add it to the WorldBuilder after build(). It finds people by their group, so a rebuilt street is picked up too.

const NEAR := 120.0            # people further off than this stand still
const SHARE := 0.6             # of the passers-by who walk
const ROOM := 0.34             # half the width a person needs
const BLOCK := 8.0
const KERB := 12.75            # nobody walks closer to the road than this, except on a back road
const WALL := 0.88             # height of the wall between the two sides of the road

var close := 45.0              # past this they are moved on one frame in four; less on weak phones
var route: Route
var player: Player
var rng := RandomNumberGenerator.new()
var _people: Array[Dictionary] = []
var _known := {}
var _things: Array[Vector3] = []   # what stands on the pavement: metres along, metres from the centre, radius
var _near := {}                    # the same, by stretch of BLOCK metres and side of the road
var _marks := PackedVector3Array() # the middle of the road every 20 m
var _look := 0.0
var _frame := 0


func _init(r: Route, p: Player) -> void:
	route = r
	player = p
	rng.seed = 41


func _process(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 1.0
		_find()
	var step := minf(dt, 0.1)
	_frame += 1
	for i in range(_people.size() - 1, -1, -1):
		var w := _people[i]
		if not is_instance_valid(w.node):
			_people.remove_at(i)
			continue
		var far := absf(w.s - player.s)
		if far < close:
			_move(w, step)
		elif far < NEAR and (_frame + i) % 4 == 0:
			_move(w, minf(step * 4.0, 0.15))


## Takes on people who are new since the last look.
func _find() -> void:
	var world := get_parent()
	var fresh: Array[MeshInstance3D] = []
	for n in get_tree().get_nodes_in_group("people"):
		if not _known.has(n.get_instance_id()) and world.is_ancestor_of(n) and not n.is_queued_for_deletion():
			_known[n.get_instance_id()] = true
			fresh.append(n)
	if fresh.is_empty():
		return
	_things.clear()
	_near.clear()
	_survey(world)
	var at := {}
	for n in fresh:
		at[n] = route.locate(n.position, _guess(n.position))
	var stalls: Array[Vector2] = []
	for t in _things:
		if t.z > 1.2:
			stalls.append(Vector2(t.x, t.y))
	var standing: Array[MeshInstance3D] = []
	for n in fresh:
		var here: Vector2 = at[n]
		var side := signf(here.y)
		if stalls.any(func(q: Vector2) -> bool: return absf(q.x - here.x) < 0.9 and absf(q.y + side * 0.7 - here.y) < 0.4):
			Vehicles.act(n, "sell")
			continue
		if rng.randf() < SHARE:
			var w := {"node": n, "s": here.x, "d": here.y, "home": here.y, "dir": 1.0 if rng.randf() < 0.5 else -1.0,
				"pace": rng.randf_range(0.85, 1.12), "cross": -1, "want": here.y, "think": rng.randf() * 0.2, "wait": 0.0, "act": "", "yaw": n.rotation.y}
			_people.append(w)
			_do(w, "walk")
			continue
		_note(Vector3(here.x, here.y, 0.3))
		# Two who stand close turn to each other and talk.
		for m in standing:
			var to := m.position - n.position
			if to.length() < 2.2:
				n.rotation.y = atan2(-to.x, -to.z)
				m.rotation.y = atan2(to.x, to.z)
				Vehicles.act(n, "talk")
				Vehicles.act(m, "talk")
				break
		standing.append(n)


func _note(t: Vector3) -> void:
	_things.append(t)
	var key := Vector2i(floori(t.x / BLOCK), signi(roundi(t.y)))
	if not _near.has(key):
		_near[key] = []
	_near[key].append(t)


## Where along the road a place roughly is, to help Route.locate().
func _guess(p: Vector3) -> float:
	var best := 0.0
	var least := INF
	if _marks.is_empty():
		for i in int(Route.LENGTH / 20.0) + 8:
			_marks.append(route.point(i * 20.0))
	for i in _marks.size():
		var far := p.distance_squared_to(_marks[i])
		if far < least:
			least = far
			best = i * 20.0
	return best


## Notes trees, stalls, posts and shelters, so that people walk round them.
func _survey(world: Node) -> void:
	for mi: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var r := 0.0
		if mi.mesh in [Vehicles.mesh("tree3d", "trunk"), Vehicles.mesh("palm", "trunk")]:
			r = 0.3
		elif mi.mesh == Vehicles.mesh("stalls", "stall_fruit") or mi.mesh == Vehicles.mesh("stalls", "stall_small"):
			r = 1.45                                               # with the seller behind it
		if r > 0.0 and mi.is_inside_tree():
			var at := route.locate(mi.position, _guess(mi.position))
			_note(Vector3(at.x, at.y + (signf(at.y) * 0.45 if r > 1.0 else 0.0), r))
	# On a back road people pass between parked cars.
	for v in world.find_children("*", "Node3D", true, false):
		if v.get_class() == "Node3D" and v.get_script() == null and Route.BACK[1] > 0.0:
			var at := route.locate(v.position, _guess(v.position))
			if Route.on_back(at.x) and absf(at.y) < 9.5:
				for along: float in [-1.7, 0.0, 1.7]:
					_note(Vector3(at.x + along, at.y, 1.0))
	for b in Route.BRIDGES:
		for side: float in [-1.0, 1.0]:
			_note(Vector3(b, side * 14.6, 0.5))


func _do(w: Dictionary, what: String) -> void:
	if w.act == what:
		return
	w.act = what
	Vehicles.act(w.node, what, _speed(w) if what in ["walk", "run"] else 0.0)


func _speed(w: Dictionary) -> float:
	var n: MeshInstance3D = w.node
	var stride: float = Vehicles.STRIDES.get(n.get_meta("who", ""), 1.5) * n.scale.y
	return stride * w.pace * (1.9 if w.act == "run" else 0.92)


func _move(w: Dictionary, dt: float) -> void:
	if w.cross >= 0:
		_cross(w, dt)
		return
	var side := signf(w.home)
	if w.wait > 0.0:
		w.wait -= dt
		if w.wait <= 0.0:
			_do(w, "walk")
		return
	var v := _speed(w)
	w.think -= dt
	if w.think <= 0.0:
		w.think = 0.2
		w.want = _way(w, side)
		if is_nan(w.want):
			w.dir = -w.dir
			w.want = w.d
	var want: float = w.want
	var before: float = w.s
	w.d = move_toward(w.d, want, v * 0.45 * dt)
	w.s += v * w.dir * dt * (0.85 if absf(want - w.d) > 0.05 else 1.0)
	if w.s < 6.0 or w.s > Route.LENGTH + 60.0:
		w.dir = -w.dir
		w.s = before
	# At a crossing with the lights red some go over.
	for i in Route.LIGHTS.size():
		var mid: float = Route.LIGHTS[i] + 4.5
		if (before - mid) * (w.s - mid) <= 0.0 and before != w.s and rng.randf() < 0.55:
			w.cross = i
			w.s = mid + rng.randf_range(-1.3, 1.3)
			w["to"] = -side
			w["leg"] = 0
			return
	# Now and then someone stops to look around or check a phone.
	if rng.randf() < dt * 0.012 and not Route.near_stage(w.s, 3.0) and not RoadSigns.near_crossing(w.s):
		w.wait = rng.randf_range(4.0, 11.0)
		_do(w, "phone" if w.node.get_meta("who") in ["p5", "p8"] else "idle")
	_place(w, 0.0 if w.dir > 0.0 else PI, clampf((want - w.d) * w.dir, -1.0, 1.0) * -0.4, dt)


## How far from the centre to walk: their own line, moved aside for whatever stands in the way. NAN: no way through.
func _way(w: Dictionary, side: float) -> float:
	var back := Route.on_back(w.s)
	var least := Route.BACK_HALF + 0.6 if back else KERB
	var most := 11.6 if back else 17.3 if StreetSet.kind(route, w.s) == "city" else 15.4
	var line := clampf(absf(w.home), least, most)
	# Behind the shelter at the stages, where people queue in front.
	if side < 0.0 and Route.near_stage(w.s + w.dir * 4.0, 2.0) or side < 0.0 and Route.near_stage(w.s, 2.0):
		return -17.2
	var close := []
	var block := floori(w.s / BLOCK)
	for k in 3:
		for t: Vector3 in _near.get(Vector2i(block - 1 + k, int(side)), []):
			var ahead: float = (t.x - w.s) * w.dir
			if ahead > -t.z - 0.3 and ahead < 3.4 + t.z:
				close.append(Vector2(absf(t.y), t.z + ROOM))
	# Their own line if it is free, or else the nearest free line beside one of the things.
	var tries := [line]
	for t: Vector2 in close:
		tries.append(t.x - t.y)
		tries.append(t.x + t.y)
	var best := NAN
	var cost := INF
	for x: float in tries:
		var c := absf(x - absf(w.d)) + 0.3 * absf(x - line)
		if x < least - 0.01 or x > most + 0.01 or c >= cost or close.any(func(t: Vector2) -> bool: return absf(t.x - x) < t.y - 0.02):
			continue
		best = x
		cost = c
	if is_nan(best) and close.any(func(t: Vector2) -> bool: return absf(t.x - absf(w.d)) < t.y - 0.1):
		return w.d                                             # already in a tight spot: carry on out of it
	return side * best


## Over the road while the lights are red, with a stop on the median when they change.
func _cross(w: Dictionary, dt: float) -> void:
	var side: float = w.to
	var signs: RoadSigns = get_parent().get("signs")
	var red := signs != null and signs.lights_state(w.cross) == "red"
	var left := RoadSigns.RED - (fposmod(signs.time + w.cross * 11.0, RoadSigns.GREEN + RoadSigns.AMBER + RoadSigns.RED) - RoadSigns.GREEN - RoadSigns.AMBER) if red else 0.0
	var at_kerb := absf(w.d) >= 9.0
	if w.leg == 0 and at_kerb and absf(w.d) > 12.9:
		w.d = move_toward(w.d, -side * 12.85, _speed(w) * dt)      # up to the kerb first
		_place(w, -side * PI / 2.0, 0.0, dt)
		return
	if w.leg == 0 or w.leg == 2:
		_place(w, -side * PI / 2.0, 0.0, dt)
		_do(w, "idle")
		if red and left > (7.0 if w.leg == 0 else 5.0):
			w.leg += 1
			_do(w, "walk")
		return
	# Whoever is still in front of a moving car hurries.
	var danger := not red or _car_coming(w)
	_do(w, "run" if danger or left < 3.0 else "walk")
	if absf(w.d) < 0.75:
		_do(w, "run")                                              # up and over the wall
	w.d += side * _speed(w) * dt * (0.7 if absf(w.d) < 0.75 else 1.15)
	_place(w, -side * PI / 2.0, 0.0, dt)
	if w.leg == 1 and w.d * side >= -0.85:
		if left > 6.5 and not danger:
			w.leg = 3
		else:
			w.leg = 2
	elif w.leg == 3 and w.d * side >= 13.3:
		w.cross = -1
		w.home = side * rng.randf_range(13.9, 14.3)
		w.dir = 1.0 if rng.randf() < 0.5 else -1.0
		w.s += w.dir * 0.1
		_do(w, "walk")


## True when the player's car will reach this person within a couple of seconds.
func _car_coming(w: Dictionary) -> bool:
	var gap: float = w.s - player.s
	return w.d < 0.0 and gap > 0.0 and player.speed > 2.0 and gap < player.speed * 2.6 + 3.0


func _place(w: Dictionary, turn: float, lean: float, dt: float) -> void:
	var n: Node3D = w.node
	var y := StreetSet.ground(route, w.s)
	if not Route.on_back(w.s) and absf(w.d) < 12.9:
		y = lerpf(0.02, y, smoothstep(12.3, 12.7, absf(w.d))) + (WALL + 0.04) * (1.0 - smoothstep(0.3, 0.8, absf(w.d)))
	n.position = route.point(w.s, w.d, y)
	w.yaw = lerp_angle(w.yaw, route.yaw_at(w.s) + turn + lean, clampf(dt * 5.0, 0.0, 1.0))
	n.rotation.y = w.yaw
