class_name PanyaRoutes
extends Place
## Short cuts that only the boda riders know. Ask one, and the way stays on your map under a name you can change.
## A short cut is a back road, as in Route, that is shorter than the main road.

const TIP := 50
const CHANCE := 0.6
const NAMES := ["Kwa Mama Njeri", "Nyuma ya Soko", "Kona Mbaya", "Reli Lane", "Mtaro Road", "Kwa Fundi", "Msalaba Lane", "Shamba Lane", "Kisima Road", "Mango Lane"]

var known := {}                # route -> {stretch: name}
var _rider := {}             # {s, stretch} of the one waiting on this trip


## How many street tiles lie between two stages, driving one way.
static func _tiles(id: String, back: bool, after: int) -> int:
	var r: Dictionary = Route.ALL[id]
	var st := Route._turned(r.stages, r.mirror if back else 0.0)
	return int(round((Route._tile_end(st[after + 1]) - Route._tile_end(st[after])) / Route.TILE)) - 1


## Stretches with room for a short cut, counted from the start of the route. One that skips the police check would be too easy.
static func possible(id: String) -> Array[int]:
	var out: Array[int] = []
	var last: int = Route.ALL[id].stages.size() - 2
	for i in last + 1:
		var police: float = Route.ALL[id].police
		if police > Route.ALL[id].stages[i] and police < Route.ALL[id].stages[i + 1]:
			continue
		if not Route.ALL[id].back.has(i) and mini(_tiles(id, false, i), _tiles(id, true, last - i)) >= 2:
			out.append(i)
	return out


## How many stretches of back street the short cut takes. A single one would be too sharp a bend for a long gap.
static func pieces(id: String, stretch: int) -> int:
	return clampi(mini(_tiles(id, false, stretch), _tiles(id, true, Route.ALL[id].stages.size() - 2 - stretch)) - 1, 1, 2)


func restore(data: Variant) -> void:
	if not data is Dictionary:
		return
	for id: Variant in data:
		if Route.ALL.has(id) and data[id] is Dictionary:
			for i: Variant in data[id]:
				if int(i) in possible(id):
					_learn(id, int(i), str(data[id][i]))


func save() -> Variant:
	return known


func setup() -> void:
	_tell()


func _learn(id: String, stretch: int, called: String) -> void:
	if not known.has(id):
		known[id] = {}
	known[id][stretch] = called.strip_edges().left(18)


## Puts them on the road and on the map.
func _tell() -> void:
	Route.PANYA.clear()
	for id: String in known:
		Route.PANYA[id] = {}
		for i: int in known[id]:
			Route.PANYA[id][i] = [known[id][i], pieces(id, i)]
	MapData.add_short_cuts()


func rename(id: String, stretch: int, called: String) -> void:
	if called.strip_edges() != "" and known.get(id, {}).has(stretch):
		_learn(id, stretch, called)
		_tell()
		hub.save()


func begin(fresh: bool) -> void:
	var r: Route = hub.main.route
	if fresh:
		_rider = {}
		var left := possible(r.id).filter(func(i: int) -> bool: return not known.get(r.id, {}).has(i))
		if not left.is_empty() and randf() < CHANCE:
			var last := Route.STAGE_S.size() - 2
			_rider = {"stretch": left.pick_random()}
			# He waits before the stage where the short cut begins, or the next one if you start there.
			_rider.stage = maxi(1, hub.turned(_rider.stretch, last))
	if not _rider.is_empty():
		_rider.s = Route.STAGE_S[_rider.stage] - 28.0
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(r.id)
		var v: Node3D = Vehicles.traffic("boda", rng).node
		v.position = r.point(_rider.s, -10.6)
		v.rotation.y = r.yaw_at(_rider.s) + 0.5
		hub.props.add_child(v)
		var l := Label3D.new()
		l.text = "Short cut?"
		l.font_size = 64
		l.outline_size = 16
		l.pixel_size = 0.0045
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Hud.YELLOW
		l.position = r.point(_rider.s, -10.6, 2.3)
		l.visibility_range_end = 70.0
		hub.props.add_child(l)


func offer() -> Dictionary:
	if _rider.is_empty() or not stopped_at(_rider.s):
		return {}
	return {"text": "The boda rider knows a short cut. He wants KSh %d for it." % TIP, "buttons": ["Ask him"], "act": func(_i: int) -> void: ask()}


func ask() -> void:
	if not hub.pay(TIP):
		return
	var r: Route = hub.main.route
	var n: int = _rider.stretch
	_learn(r.id, n, NAMES[absi(hash(r.id) + n * 3) % NAMES.size()])
	_rider = {}
	_tell()
	hub.main.sfx.play("win")
	hub.say("%s: a short cut between %s and %s" % [known[r.id][n], Route.ALL[r.id].names[n], Route.ALL[r.id].names[n + 1]])
	hub.save()
