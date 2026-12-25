class_name Replay
extends Node
## Remembers where everything near the player was in the last seconds of a drive, and puts it back there to be watched
## or filmed. Only places are kept, no pictures, so it costs a drive next to nothing.
## Good moments (a launch, a full load, a tight squeeze) are kept until the road changes.

const LONG := 15.0            # seconds
const RATE := 15.0            # places kept a second
const SHORTEST := 3.0
const CARS := 90.0            # how near something must be to be remembered, metres
const PEOPLE := 45.0
const AFTER := {"Full load": 6.0, "Tight squeeze": 4.0, "Launch day": 1.0}   # seconds kept after each moment
const SQUEEZE := 0.55         # metres between two vehicles
const SHOTS := [[-9.5, 1.6, 3.4, 62.0], [8.5, 1.5, 1.7, 58.0], [-6.2, -1.7, 1.5, 66.0]]   # metres ahead, right and up, and how wide it sees

var main: Node
var moments := {}             # name: list of samples
var playing := false
var _samples: Array[Dictionary] = []
var _clock := 0.0
var _wait := 0.0
var _look := 0.0
var _near: Array[MeshInstance3D] = []
var _cast := {}               # id of a person: {mesh, material}, for those who have left the road since
var _marked := {}             # name: when to keep it
var _full := false
var _launched := false
var _beside := {}             # id of a vehicle: the smallest gap while passing it
var _knocks := 0
var _reel: Array = []         # what is being shown
var _before := {}             # id: transform and more, to put back afterwards
var _extras := {}             # id: a stand-in for someone who is gone
var _still: Array[Node] = []


## A new road, or a new trip: nothing from before can be shown there.
func clear() -> void:
	stop()
	moments.clear()
	_samples.clear()
	_near.clear()
	_cast.clear()
	_marked.clear()
	_beside.clear()
	_clock = 0.0
	_look = 0.0
	_full = false
	_launched = false
	_knocks = 0


# ---- While driving

func step(dt: float) -> void:
	_clock += dt
	_wait -= dt
	_look -= dt
	_watch()
	if _wait > 0.0:
		return
	_wait = 1.0 / RATE
	if _look <= 0.0:
		_look = 1.0
		_find()
	_samples.append(_sample())
	while _clock - _samples[0].t > LONG:
		_samples.pop_front()
	for what: String in _marked.keys():
		if _clock >= _marked[what]:
			moments[what] = _samples.duplicate()
			_marked.erase(what)


func _find() -> void:
	_near.clear()
	var here: Vector3 = main.player.position
	for n in get_tree().get_nodes_in_group("people"):
		if n is MeshInstance3D and n.is_visible_in_tree() and n.global_position.distance_squared_to(here) < PEOPLE * PEOPLE:
			_near.append(n)
			_cast[n.get_instance_id()] = {"mesh": n.mesh, "material": n.material_override}


func _sample() -> Dictionary:
	var p: Player = main.player
	var turns := PackedVector2Array()
	for w in p._wheels:
		turns.append(Vector2(w.rotation.y, w.get_child(0).rotation.x))
	var out := {"t": _clock, "me": p.global_transform, "body": p._body.transform, "wheels": turns, "cars": {}, "people": {}}
	for c in main.traffic.cars:
		if c.node.visible and absf(c.s - p.s) < CARS:
			out.cars[c.node.get_instance_id()] = c.node.global_transform
	for n in _near:
		if is_instance_valid(n) and n.is_inside_tree():
			out.people[n.get_instance_id()] = [n.global_transform, n.get_instance_shader_parameter("act")]
	return out


func _mark(what: String) -> void:
	if not _marked.has(what):
		_marked[what] = _clock + AFTER[what]


## Looks out for something worth keeping.
func _watch() -> void:
	var p: Player = main.player
	var t: Trip = main.trip
	if not t.free_drive:
		var full := t.aboard.size() >= t.seats
		if full and not _full and _clock > 1.0:
			_mark("Full load")
		_full = full
		if not _launched and p.s > Route.STAGE_S[0] + 22.0:
			_launched = true
			if t.extras.any(func(x: TripExtra) -> bool: return x is LaunchParty):
				_mark("Launch day")
	# A squeeze only counts when nobody was touched.
	if t.knocks != _knocks:
		_knocks = t.knocks
		_beside.clear()
		_marked.erase("Tight squeeze")
	for c in main.traffic.cars:
		var id: int = c.node.get_instance_id()
		var past: bool = absf(c.s - p.s) > (c.length + p.length) * 0.5
		if past and not _beside.has(id):
			continue
		if past:
			if _beside[id] < SQUEEZE:
				_mark("Tight squeeze")
			_beside.erase(id)
		elif c.node.visible and p.speed > 5.0:
			_beside[id] = minf(_beside.get(id, 9.0), absf(c.d + c.push - p.d) - (c.width + p.width) * 0.5)


# ---- Watching it again

## Every moment that can be shown now, as name and samples. The last seconds are always first.
func reels() -> Array:
	var out := []
	if length(_samples) >= SHORTEST:
		out.append(["Last %d seconds" % roundi(length(_samples)), _samples.duplicate()])
	for what: String in moments:
		out.append([what, moments[what]])
	# One that was cut short by the pause is there as well.
	for what: String in _marked:
		if not moments.has(what) and length(_samples) >= SHORTEST:
			out.append([what, _samples.duplicate()])
	return out


static func length(reel: Array) -> float:
	return reel[-1].t - reel[0].t if reel.size() > 1 else 0.0


func start(reel: Array) -> void:
	stop()
	_reel = reel
	playing = true
	for n in main.world.get_children():
		if n is Walkers and n.is_processing():
			n.set_process(false)
			_still.append(n)
	_keep(main.player)
	_keep(main.player._body)
	for w in main.player._wheels:
		_keep(w)
		_keep(w.get_child(0))
	for c in main.traffic.cars:
		_keep(c.node)
		if c.fade < 1.0:
			main.traffic._fade(c, 1.0)
	for n in get_tree().get_nodes_in_group("people"):
		if n is MeshInstance3D and main.world.is_ancestor_of(n) and n.global_position.distance_squared_to(reel[0].me.origin) < 200.0 * 200.0:
			_keep(n)


func _keep(n: Node3D) -> void:
	_before[n.get_instance_id()] = [n.transform, n.visible, n.get_instance_shader_parameter("act") if n.is_in_group("people") else null]


## Puts everything back as it was when the drive stopped.
func stop() -> void:
	if not playing:
		return
	playing = false
	for id: int in _before:
		var n := instance_from_id(id) as Node3D
		if n:
			n.transform = _before[id][0]
			n.visible = _before[id][1]
			if _before[id][2] != null:
				n.set_instance_shader_parameter("act", _before[id][2])
	for id: int in _extras:
		_extras[id].queue_free()
	for n in _still:
		if is_instance_valid(n):
			n.set_process(true)
	_before.clear()
	_extras.clear()
	_still.clear()
	_reel = []


## Shows one moment of the reel, in seconds from its start, through this camera.
func pose(at: float, cam: Camera3D) -> void:
	var time: float = _reel[0].t + clampf(at, 0.0, length(_reel))
	var i := 0
	while i < _reel.size() - 2 and _reel[i + 1].t < time:
		i += 1
	var a: Dictionary = _reel[i]
	var b: Dictionary = _reel[mini(i + 1, _reel.size() - 1)]
	var k := clampf((time - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0)
	var p: Player = main.player
	p.global_transform = a.me.interpolate_with(b.me, k)
	p._body.transform = a.body.interpolate_with(b.body, k)
	for w in p._wheels.size():
		var turn: Vector2 = a.wheels[w].lerp(b.wheels[w], k)
		p._wheels[w].rotation.y = turn.x
		p._wheels[w].get_child(0).rotation.x = turn.y
	_look_on(at, cam)
	for c in main.traffic.cars:
		var id: int = c.node.get_instance_id()
		c.node.visible = a.cars.has(id)
		if a.cars.has(id):
			c.node.global_transform = _between(a.cars[id], b.cars.get(id, a.cars[id]), k)
			c.node.visible = not _hides(c, cam.position)
	for id: int in _extras:
		_extras[id].visible = false
	for id: int in a.people:
		var n := instance_from_id(id) as MeshInstance3D
		if n == null or n.is_queued_for_deletion():
			n = _stand_in(id)
		n.visible = true
		n.global_transform = _between(a.people[id][0], b.people.get(id, a.people[id])[0], k)
		if a.people[id][1] != null:
			n.set_instance_shader_parameter("act", a.people[id][1])
	# People who came later are not there yet.
	for id: int in _before:
		if _before[id][2] != null and not a.people.has(id):
			var n := instance_from_id(id) as Node3D
			if n and n.global_position.distance_squared_to(p.global_position) < 20.0 * 20.0:
				n.visible = false


## Something that was moved to another part of the road does not fly there.
static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return a if a.origin.distance_squared_to(b.origin) > 36.0 else a.interpolate_with(b, k)


func _stand_in(id: int) -> MeshInstance3D:
	if not _extras.has(id):
		var n := MeshInstance3D.new()
		n.mesh = _cast[id].mesh
		n.material_override = _cast[id].material
		n.extra_cull_margin = 1.0
		add_child(n)
		_extras[id] = n
	return _extras[id]


func _look_on(at: float, cam: Camera3D) -> void:
	var part := length(_reel) / SHOTS.size()
	var n := clampi(int(at / part), 0, SHOTS.size() - 1)
	var shot: Array = SHOTS[n]
	var slide := at / part - n
	var me: Transform3D = main.player.global_transform
	var f := Route.forward(me.basis.get_euler().y)
	var side := Route.right(me.basis.get_euler().y)
	cam.position = me.origin + f * (shot[0] + slide * 1.6) + side * shot[1] + Vector3.UP * shot[2]
	cam.fov = shot[3]
	cam.look_at(me.origin + Vector3.UP * 1.3 + f * (1.5 if shot[0] < 0.0 else 0.0))


## True for a vehicle that stands between the camera and the player's car.
func _hides(c: Dictionary, eye: Vector3) -> bool:
	if c.node.global_position.distance_squared_to(eye) > 20.0 * 20.0:
		return false
	var into: Transform3D = c.node.global_transform.affine_inverse()
	var box: AABB = c.box.grow(0.3)
	var from := into * eye
	return box.has_point(from) or box.intersects_segment(from, into * (main.player.global_position + Vector3.UP * 1.2)) != null
