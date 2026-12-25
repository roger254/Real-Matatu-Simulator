class_name MapDetail
extends RefCounted
## What lies around the roads on the area map: side streets, buildings, fields, trees, water and landmarks.
## Everything is one mesh in metres, so moving the map costs nothing. The mini map draws the first row from the same numbers.
## It is an impression of each place, drawn for the game. No real map data is in it.

const PLOT := 26.0            # metres along the road for each building
const NEAR := 40.0            # the first row of buildings stands this far from the middle of the road
const ROWS := [40.0, 84.0, 124.0, 168.0, 208.0]
const CROSS := [62.0, 146.0, 230.0]     # streets that run beside the main road
const FINE := 10.0            # cell size for "is a road here"
const FIELD := 130.0          # size of a field in the open country
const COARSE := 50.0          # cell size for "which road is this beside"

## kind -> [ground, street, buildings between two side streets, how far they reach, share of empty plots, roofs or trees]
const LOOK := {
	"city": [Color("353a43"), Color("565d69"), 3, 230.0, 0.06, [Color("6b7484"), Color("5b6373"), Color("7d8391"), Color("525a68")]],
	"town": [Color("34393d"), Color("535a61"), 4, 230.0, 0.16, [Color("6d6f70"), Color("7b6a5a"), Color("5b6670"), Color("806050")]],
	"estate": [Color("303a31"), Color("515b52"), 5, 230.0, 0.22, [Color("8a5a48"), Color("77685a"), Color("6a7466"), Color("94694f")]],
	"rongai": [Color("3b352b"), Color("645a49"), 5, 146.0, 0.28, [Color("7d6a52"), Color("4f6f86"), Color("8b5a40"), Color("6f665a")]],
	"coast": [Color("3f3b2f"), Color("675e4b"), 5, 146.0, 0.3, [Color("a08c69"), Color("8c7350"), Color("b0a184"), Color("7b6f55")]],
	"sea": [Color("4a4531"), Color("675e4b"), 6, 62.0, 0.4, [Color("b0a184"), Color("a08c69"), Color("4c7a48"), Color("4c7a48")]],
	"lake": [Color("2e4433"), Color("56614c"), 6, 62.0, 0.4, [Color("7d6a52"), Color("4c7a48"), Color("5c8a50"), Color("6f665a")]],
	"park": [Color("22422d"), Color("3b5238"), 0, 230.0, 0.45, [Color("2f6339"), Color("3b7344"), Color("4a7a40")]],
	"tea": [Color("23482a"), Color("52653f"), 0, 230.0, 0.1, [Color("2f6b36"), Color("38793d"), Color("2a5f31")]],
	"dry": [Color("4a3f29"), Color("6b5b3b"), 0, 230.0, 0.6, [Color("6f7443"), Color("7d7348"), Color("5f6a3d")]],
}
const FIELDS := [Color("242b2a"), Color("262e2a"), Color("292f29"), Color("232c2a"), Color("2c2f29")]
const PAST := 6               # plots drawn beyond each end of a road
const WILD := ["park", "tea", "dry"]
const WATER := Color("245a78")
const SAND := Color("a8966a")

## Landmarks: road -> [[name, sign, metres from the first stage's end of the road, metres to the left of it (minus for the right)]]
const SIGHTS := {
	"kasarani": [["City Market", "market", 100, 110], ["City Park", "tree", 470, 165], ["Karura Forest", "tree", 960, 215], ["Garden City", "market", 1530, -120], ["Kasarani Stadium", "stadium", 2130, -170]],
	"rongai": [["Uhuru Park", "tree", 230, -150], ["Nyayo Stadium", "stadium", 640, 130], ["Wilson Airport", "plane", 900, 180], ["Nairobi National Park", "lion", 1450, 185], ["Bomas of Kenya", "sight", 1700, -120]],
	"limuru": [["Arboretum", "tree", 290, -165], ["Westlands Market", "market", 500, 110], ["Kikuyu Station", "train", 1420, -140], ["Tea fields", "tree", 1850, 160]],
	"magadi": [["Ngong Hills", "peak", 1010, -190], ["Rift Valley viewpoint", "peak", 1290, 170], ["Olorgesailie", "sight", 1950, 150], ["Lake Magadi", "sight", 2480, -150]],
	"mtwapa": [["Fort Jesus", "sight", 110, -120], ["Haller Park", "tree", 1330, 130]],
	"mariakani": [["Port of Mombasa", "sight", 300, 150], ["Airport", "plane", 700, 170], ["Railway station", "train", 1500, 130]],
	"ukunda": [["Likoni Ferry", "sight", 90, 100], ["Kaya forest", "tree", 1500, 150]],
	"maseno": [["Kisumu Museum", "sight", 130, 120], ["Airport", "plane", 520, -150], ["Equator", "sight", 2250, 110]],
	"awasi": [["Jubilee Market", "market", 110, 110], ["Rice fields", "tree", 1500, 160]],
	"kakamega": [["Kibuye Market", "market", 300, 120], ["Crying Stone", "peak", 1850, 150], ["Kakamega Forest", "tree", 2060, -170]],
}

var mesh: ArrayMesh
var waters: Array = []        # [name, where to write it]
var _at := PackedVector2Array()
var _colours := PackedColorArray()
var _road := {}               # fine cell -> true where a road runs
var _side := {}               # coarse cell -> [distance, road] of the nearest road
var _used := {}
var _shores := {}             # road -> where along it the water comes close


## The building on plot k beside a road: {gap, long, deep, shade}. side is 1 on the left. The same on both maps.
static func plot(id: String, kind: String, k: int, side: int, row: int) -> Dictionary:
	var n := hash("%s%d,%d,%d" % [id, k, side, row])
	var look: Array = LOOK.get(kind, LOOK.town)
	return {"gap": (n % 97) / 97.0 < look[4], "long": 13.0 + (n / 97) % 9, "deep": 17.0 + (n / 873) % 12, "shade": look[5][(n / 10476) % look[5].size()], "odd": ((n / 41904) % 50) / 50.0}


## True where a side street leaves the road, before plot k.
static func street(kind: String, k: int) -> bool:
	var every: int = LOOK.get(kind, LOOK.town)[2]
	return every > 0 and k % every == 0


static func build() -> MapDetail:
	var out := MapDetail.new()
	out._find_roads()
	out._country()
	for r in MapData.roads():
		out._ground(r)
	for r in MapData.roads():
		out._water(r)
	for r in MapData.roads():
		out._streets(r)
	for r in MapData.roads():
		out._plots(r)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out._at
	a[Mesh.ARRAY_COLOR] = out._colours
	out.mesh = ArrayMesh.new()
	out.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## Landmarks of one road: [name, sign, position].
static func sights(r: MapData.Road) -> Array:
	return SIGHTS.get(r.id, []).map(func(x: Array) -> Array: return [x[0], x[1], beside(r, x[2], x[3])])


static func beside(r: MapData.Road, s: float, left: float) -> Vector2:
	var end := (r.line.size() - 1) * MapData.STEP
	if s < 0.0 or s > end:       # the town goes on past the end of the road
		var from := clampf(s, 0.0, end)
		var on := (r.at(from + 30.0) - r.at(from - 30.0)).normalized()
		return r.at(from) + on * (s - from) + on.orthogonal() * left
	return r.at(s) + (r.at(s + 30.0) - r.at(s - 30.0)).normalized().orthogonal() * left


func _find_roads() -> void:
	for r in MapData.roads():
		var lines := [r.line]
		for b: Dictionary in r.backs.values():
			lines.append(b.line)
		for line: PackedVector2Array in lines:
			for i in (line.size() - 1) * 2 + 1:
				var p := MapData.along(line, i * 0.5)
				var c := Vector2i((p / FINE).floor())
				for x in range(-2, 3):
					for y in range(-2, 3):
						_road[c + Vector2i(x, y)] = true
				if line != r.line or i % 2:
					continue
				c = Vector2i((p / COARSE).floor())
				for x in range(-6, 7):
					for y in range(-6, 7):
						var cell := c + Vector2i(x, y)
						var far := ((Vector2(cell) + Vector2(0.5, 0.5)) * COARSE).distance_squared_to(p)
						if not _side.has(cell) or far < _side[cell][0]:
							_side[cell] = [far, r.id]


func _free(r: MapData.Road, p: Vector2) -> bool:
	return _mine(r, p) and not _road.has(Vector2i((p / FINE).floor()))


func _mine(r: MapData.Road, p: Vector2) -> bool:
	var near: Array = _side.get(Vector2i((p / COARSE).floor()), [0.0, r.id])
	return near[1] == r.id


# ---- Shapes

func _tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	_at.append_array(PackedVector2Array([a, b, c]))
	_colours.append_array(PackedColorArray([ca, cb, cc]))


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, near: Color, far: Color) -> void:
	_tri(a, b, c, near, near, far)
	_tri(a, c, d, near, far, far)


func _block(p: Vector2, along: Vector2, long: float, deep: float, colour: Color) -> void:
	var u := along * long * 0.5
	var v := along.orthogonal() * deep * 0.5
	_quad(p - u - v, p + u - v, p + u, p - u, colour, colour)
	_quad(p - u, p + u, p + u + v, p - u + v, colour.darkened(0.2), colour.darkened(0.2))     # the other half of the roof


func _tree(p: Vector2, wide: float, colour: Color) -> void:
	for i in 6:
		_tri(p, p + Vector2.from_angle(i * TAU / 6.0) * wide, p + Vector2.from_angle((i + 1) * TAU / 6.0) * wide, colour.lightened(0.1), colour, colour)


func _path(a: Vector2, b: Vector2, wide: float, colour: Color) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	_quad(a - side, a + side, b + side, b - side, colour, colour)


# ---- Layers

## Fields and bush in the open country between the roads.
func _country() -> void:
	var all := Rect2(MapData.roads()[0].stages[0], Vector2.ZERO)
	for r in MapData.roads():
		for p in r.line:
			all = all.expand(p)
	all = all.grow(2600.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in range(int(all.position.y / FIELD), int(all.end.y / FIELD)):
		for x in range(int(all.position.x / FIELD), int(all.end.x / FIELD)):
			var shade: Color = FIELDS[rng.randi() % FIELDS.size()]
			_quad(_corner(x, y), _corner(x + 1, y), _corner(x + 1, y + 1), _corner(x, y + 1), shade, shade)
			if rng.randf() < 0.35:
				_tree(_corner(x, y).lerp(_corner(x + 1, y + 1), rng.randf()), rng.randf_range(7, 13), Color("314a35"))


## The corner of a field. The grid is bent so that no two fields have the same shape.
static func _corner(x: int, y: int) -> Vector2:
	var odd := hash(Vector2i(x, y))
	return Vector2(x + 0.55 * sin(y * 0.7) + 0.4 * sin(x * 0.23 + y * 0.31), y + 0.5 * sin(x * 0.6 + 1.0) + 0.4 * cos(x * 0.19)) * FIELD + Vector2(odd % 41 - 20, (odd / 41) % 41 - 20)


func _ground(r: MapData.Road) -> void:
	for i in r.line.size():
		if i % 3:
			continue
		var c: Color = LOOK.get(r.land_at(i * MapData.STEP), LOOK.town)[0]
		var edge := Color(c, 0.0)
		for k in 16:
			var u := Vector2.from_angle(k * TAU / 16.0)
			var v := Vector2.from_angle((k + 1) * TAU / 16.0)
			_tri(r.line[i], r.line[i] + u * 210.0, r.line[i] + v * 210.0, c, c, c)
			_quad(r.line[i] + v * 210.0, r.line[i] + u * 210.0, r.line[i] + u * 330.0, r.line[i] + v * 330.0, c, edge)


## How far from the road the shore is: close where the drive runs beside the water, further off elsewhere.
func _shore(r: MapData.Road, s: float) -> float:
	if not _shores.has(r.id):
		var wet: Array[float] = []
		for i in r.line.size():
			if r.water_at(i * MapData.STEP) != 0.0:
				wet.append(i * MapData.STEP)
		_shores[r.id] = wet
	var least := INF
	for w: float in _shores[r.id]:
		least = minf(least, absf(w - s))
	if least == INF:
		return INF
	return 66.0 + least * least / 260.0 if "lake" in r.land else 66.0 + minf(least * 0.6, 200.0) + 14.0 * sin(s * 0.017) * minf(least / 200.0, 1.0)


## The side the water is on, 1 for the left of the road, or 0 without any.
func _water_side(r: MapData.Road) -> float:
	for w in r.water:
		if w != 0.0:
			return -w
	return 0.0


## The sea or the lake, from the shore out to the edge of the map.
func _water(r: MapData.Road) -> void:
	var side := _water_side(r)
	if side == 0.0:
		return
	_shore(r, 0.0)
	var out := (r.line[-1] - r.line[0]).normalized().orthogonal() * side
	var name := "Lake Victoria" if "lake" in r.land else "Indian Ocean"
	if not waters.any(func(x: Array) -> bool: return x[0] == name):
		var middle: float = (_shores[r.id][0] + _shores[r.id][-1]) * 0.5
		waters.append([name, r.at(middle) + out * 620.0])
	var past := 0 if "lake" in r.land else 2600
	for s in range(-mini(past, 200), int((r.line.size() - 1) * MapData.STEP) + past, int(MapData.STEP)):
		var from := beside(r, s, 0.0) + out * _shore(r, s)
		var to := beside(r, s + MapData.STEP, 0.0) + out * _shore(r, s + MapData.STEP)
		var rows := [[0.0, SAND], [9.0, WATER.lightened(0.22)], [70.0, WATER], [4000.0, WATER]]
		for n in rows.size() - 1:
			var near: Color = rows[n][1] if n else SAND
			_quad(from + out * rows[n][0], to + out * rows[n][0], to + out * rows[n + 1][0], from + out * rows[n + 1][0], near, rows[n + 1][1] if n else SAND)


func _streets(r: MapData.Road) -> void:
	var last := int((r.line.size() - 1) * MapData.STEP / PLOT)
	var wet := _water_side(r)
	for k in range(-PAST, last + PAST):
		var s := k * PLOT
		var kind := r.land_at(s + 1.0)
		var look: Array = LOOK.get(kind, LOOK.town)
		for side: float in [-1.0, 1.0]:
			if side == -r.water_at(s) or look[2] == 0:
				continue
			var room := _shore(r, s) if side == wet else INF
			if street(kind, k):
				var d := 14.0
				while d < minf(look[3], room - 14.0):
					var a := beside(r, s, side * d)
					var b := beside(r, s, side * (d + 12.0))
					# A street that meets another road joins it and ends there.
					if not _mine(r, b) or (d > 30.0 and _road.has(Vector2i((a / FINE).floor()))):
						break
					_path(a, b, 6.0, look[1])
					d += 12.0
			for d: float in CROSS:
				if d > minf(look[3], room - 8.0):
					break
				var a := beside(r, s, side * d)
				var b := beside(r, s + PLOT, side * d)
				if _free(r, a) and _free(r, b) and r.land_at(s + PLOT) == kind:
					_path(a, b, 5.0, look[1])


func _plots(r: MapData.Road) -> void:
	var last := int((r.line.size() - 1) * MapData.STEP / PLOT)
	var wet := _water_side(r)
	for k in range(-PAST, last + PAST):
		var s := (k + 0.5) * PLOT
		var kind := r.land_at(s)
		var look: Array = LOOK.get(kind, LOOK.town)
		var along := (beside(r, s + 30.0, 0.0) - beside(r, s - 30.0, 0.0)).normalized()
		for side in [-1, 1]:
			if side == -r.water_at(s):
				continue
			var room := _shore(r, s) if side == wet else INF
			for row in ROWS.size():
				if ROWS[row] > minf(look[3], room - 20.0):
					break
				var x := plot(r.id, kind, k, side, row)
				var p := beside(r, s, side * ROWS[row])
				var cell := Vector2i((p / 21.0).round())
				if x.gap or _used.has(cell) or not _free(r, p):
					continue
				_used[cell] = true
				if kind == "tea":
					_block(p, along, 23.0, 34.0, x.shade)
				elif kind in WILD:
					_tree(p + Vector2.from_angle(x.odd * TAU) * 9.0, 5.0 + x.odd * 7.0, x.shade)
				else:
					_block(p, along, x.long, x.deep, x.shade)
