class_name MapData
extends RefCounted
## Every road in Route.ALL laid out on one flat map. Nothing here names a route: add one to Route.ALL and it appears.
## Map positions are metres, x to the east and y to the south.
## Optional in Route.ALL: "bearing", the compass direction of the far end in degrees. Without it the road takes the widest gap.

const STEP := 20.0


class Road:
	var id := ""
	var line := PackedVector2Array()    # one point every STEP metres of the main road
	var stage_s: Array[float] = []
	var stages := PackedVector2Array()
	var land: Array[String] = []        # kind of place for each stretch: city, town, estate, park ...
	var water: Array[float] = []        # for each stretch, the side the sea or the lake is on: -1 left, 1 right, 0 none
	var highway: Array[float] = []
	var backs := {}                     # stage it leaves after -> {name, from, to, line}

	func at(s: float) -> Vector2:
		return MapData.along(line, s / STEP)

	func land_at(s: float) -> String:
		return land[_tile(s)]

	func water_at(s: float) -> float:
		return water[_tile(s)]

	func _tile(s: float) -> int:
		return clampi(int((s - Route.START) / Route.TILE), 0, land.size() - 1)


static var _roads: Array[Road] = []


## Route.new() overwrites the route being driven, so main asks for the map once before the first trip and it is kept.
static func roads() -> Array[Road]:
	if _roads.is_empty():
		for id: String in Route.ALL:
			_roads.append(_lay_out(id))
	return _roads


## After a move to another city.
static func forget() -> void:
	_roads.clear()


static func road(id: String) -> Road:
	for r in roads():
		if r.id == id:
			return r
	return null


static func _lay_out(id: String) -> Road:
	var out := Road.new()
	out.id = id
	var r := Route.new(false, id)
	var last: float = Route.STAGE_S[-1]
	var count := int(ceilf((last + 60.0) / STEP))
	for i in count + 1:
		var p := r.point(i * STEP)
		out.line.append(Vector2(p.x, p.z))
	out.stage_s = Route.STAGE_S.duplicate()
	out.highway = Route.HIGHWAY.duplicate()
	for tile in Route.LAYOUT:
		out.land.append(tile.get_slice("_", 0))
		out.water.append(StreetSet.water_of(tile))
	# A road that begins at a stage already on the map starts there; the others share the middle.
	var first := r.stage_name(0)
	var origin := Vector2.ZERO
	var taken: Array[float] = []
	for other in _roads:
		var names: Array = Route.ALL[other.id].names
		if first in names:
			origin = other.stages[names.find(first)]
	for other in _roads:
		if other.stages[0].distance_to(origin) < 1.0:
			taken.append((other.stages[-1] - other.stages[0]).angle())
	var bearing: float = deg_to_rad(Route.ALL[id].bearing - 90.0) if Route.ALL[id].has("bearing") else _widest_gap(taken)
	var start := out.at(out.stage_s[0])
	var turn := Transform2D(bearing - (out.at(last) - start).angle(), Vector2.ZERO)
	for i in out.line.size():
		out.line[i] = origin + turn * (out.line[i] - start)
	for s in out.stage_s:
		out.stages.append(out.at(s))
	for after in out.stage_s.size() - 1:
		if r.back_road(after).is_empty():
			continue
		var side := Route.new(false, id, after)
		var long := Route.BACK[1] - Route.BACK[0]
		var from := Route.BACK[0]
		var to := Route.BACK[1] - side._shift
		out.backs[after] = {"name": r.back_road(after)[0], "from": from, "to": to, "line": _bow(out.at(from), out.at(to), long)}
	return out


## Adds the short cuts the player has found. Worked out without Route.new(), so it is safe in the middle of a trip.
static func add_short_cuts() -> void:
	for r in roads():
		for after: int in r.backs.keys():
			if r.backs[after].has("panya"):
				r.backs.erase(after)
		for after: int in Route.PANYA.get(r.id, {}):
			var way: Array = Route.PANYA[r.id][after]
			var from := Route._tile_end(r.stage_s[after])
			var to := Route._tile_end(r.stage_s[after + 1]) - Route.TILE
			r.backs[after] = {"name": way[0], "from": from, "to": to, "line": _bow(r.at(from), r.at(to), way[1] * Route.TILE), "panya": true}


static func _widest_gap(taken: Array[float]) -> float:
	if taken.is_empty():
		return -PI * 0.25
	var sorted := taken.map(func(a: float) -> float: return fposmod(a, TAU))
	sorted.sort()
	var best := 0.0
	var middle := 0.0
	for i in sorted.size():
		var next: float = sorted[i + 1] if i + 1 < sorted.size() else sorted[0] + TAU
		if next - sorted[i] > best:
			best = next - sorted[i]
			middle = (next + sorted[i]) * 0.5
	return middle


## A curve between two points that is about as long as the real back road. It bends to the left, the side you turn off to.
static func _bow(a: Vector2, b: Vector2, long: float) -> PackedVector2Array:
	var chord := a.distance_to(b)
	var high := 2.0 * chord / PI * sqrt(maxf(long / chord - 1.0, 0.05))
	var out := PackedVector2Array()
	var n := int(ceilf(long / STEP))
	for i in n + 1:
		var t := i / float(n)
		out.append(a.lerp(b, t) - (b - a).orthogonal().normalized() * -high * sin(t * PI))
	return out


static func along(line: PackedVector2Array, f: float) -> Vector2:
	f = clampf(f, 0.0, line.size() - 1.001)
	return line[int(f)].lerp(line[int(f) + 1], f - int(f))


## Where a place on the trip being driven lies on the map, whichever way the trip goes and also on a back road.
static func place(route: Route, s: float) -> Vector2:
	var back := _back_of(route)
	if not back.is_empty() and Route.on_detour(s):
		var t := (s - Route.BACK[0]) / (Route.BACK[1] - Route.BACK[0])
		return along(back.line, (1.0 - t if route.reversed_trip else t) * (back.line.size() - 1))
	return road(route.id).at(main_s(route, s))


## The back road this trip has taken, or nothing.
static func _back_of(route: Route) -> Dictionary:
	if route.detour < 0:
		return {}
	var r := road(route.id)
	return r.backs.get(r.stage_s.size() - 2 - route.detour if route.reversed_trip else route.detour, {})


## The same place measured along the main road from its first stage. On a back road it is the point beside you.
static func main_s(route: Route, s: float) -> float:
	var r := road(route.id)
	var n := r.stage_s.size()
	var back := _back_of(route)
	# Between two known places the map runs evenly.
	var known: Array[Vector2] = []
	for i in n:
		known.append(Vector2(Route.STAGE_S[i], r.stage_s[n - 1 - i if route.reversed_trip else i]))
	if not back.is_empty():
		known.append(Vector2(Route.BACK[0], back.to if route.reversed_trip else back.from))
		known.append(Vector2(Route.BACK[1], back.from if route.reversed_trip else back.to))
	known.sort()
	var way := -1.0 if route.reversed_trip else 1.0
	if s <= known[0].x:
		return known[0].y + (s - known[0].x) * way
	for i in known.size() - 1:
		if s < known[i + 1].x:
			return remap(s, known[i].x, known[i + 1].x, known[i].y, known[i + 1].y)
	return known[-1].y + (s - known[-1].x) * way
