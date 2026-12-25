class_name WorldBuilder
extends Node3D
## Builds the road and the street beside it, in chunks so distant parts can be skipped when drawing.

const WALL_TINTS: Array[Color] = [Color("ffffff"), Color("f2e2c4"), Color("dfe6e4"), Color("f0cfae"), Color("e3dccd"), Color("cfd8cc")]
const SIGNS: Array[Color] = [Color("7d1a17"), Color("173f70"), Color("1c5a38"), Color("a86f12")]
const ADS: Array[String] = ["Chai bora sana\nTWENDE KAZI", "SOKO POA\nBei nafuu kila siku", "FIKA SALAMA\nEndesha pole pole", "UNGA TAMU\nKaribu mezani"]
const FLOOR := 3.1
## Corrections that bring the ground photographs to the same exposure.
const PAVE := Color(0.74, 0.72, 0.7)
const LAWN := Color(0.72, 0.78, 0.72)
const VELD := Color(1.12, 0.92, 0.6)
## Open country: [grass, far hills by day, their tops, by evening, their tops, height of the hills]
const LANDS := {
	"park": [VELD, "93a39c", "7f939b", "a68d7b", "8f7a74", 1.0],
	"tea": [Color(0.6, 0.8, 0.46), "7f9c86", "6f8d8c", "97896f", "84766c", 1.7],
	"dry": [Color(0.98, 0.81, 0.54), "a9a093", "95979b", "a98a76", "94776f", 1.25],
}
## How far the tea fields climb for each metre away from the road, starting 19 m from it.
const TEA_SLOPE := 0.15

var route: Route
var signs: RoadSigns
var _road := 0

static var _kept := {}         # road -> {place: [what stands there, the next chance]}

var rng := RandomNumberGenerator.new()
var steel := Mats.plain("steel", 0.42, 0.75)
var painted := Mats.plain("painted", 0.55)
var plastic := Mats.plain("plastic", 0.4)


## With "part" the work stops for breath now and then, and part is told how far it is, from 0 to 1.
func build(r: Route, part := Callable()) -> void:
	route = r
	rng.seed = 254
	_road = hash([r.id, r.reversed_trip, r.detour, r._pos, r._yaw, Route.LAYOUT, Route.BUMPS, Route.POTHOLES, Route.STAGE_S, Route.LIGHTS, Route.BACK, Route.LENGTH])
	var street := StreetSet.new()
	add_child(street)
	street.build(route)
	for i in Route.LAYOUT.size():
		var s0 := Route.START + i * Route.TILE
		street.dress(self, rng, s0)
		for half in 2:
			_ready_chunk(s0 + half * Route.TILE * 0.5, s0 + (half + 1) * Route.TILE * 0.5)
			if part.is_valid():
				await part.call((i + (half + 1) * 0.5) / Route.LAYOUT.size())
	signs = RoadSigns.new()
	add_child(signs)
	signs.build(route)
	for i in Route.STAGE_S.size():
		_stage(i)
	for b in Route.BRIDGES:
		_footbridge(b)
	if Route.POLICE_S > 0.0:
		_police()
	for i in Route.STAGE_S.size() - 1:
		if route.detour < 0 and not route.back_road(i).is_empty():
			_direction_sign(i)


static func _grey(v: float) -> Color:
	return Color(v, v, v)


## Strip along the road with textures at `scale` repeats per metre. y1 makes it a slope or a kerb face.
func _strip(k: Kit, m: Material, s0: float, s1: float, d0: float, d1: float, y: float, scale: float, step := 10.0, c0 := Color.WHITE, c1 := Color.WHITE, y1 := INF) -> void:
	var s := s0
	var far := y if y1 == INF else y1
	while s < s1 - 0.01:
		var e := minf(s + step, s1)
		var a := route.point(s, d0, y)
		var b := route.point(s, d1, far)
		var c := route.point(e, d1, far)
		var d := route.point(e, d0, y)
		var n := (b - a).cross(d - a).normalized()
		if n.y < 0.0 or (absf(n.y) < 0.05 and n.dot(route.point(s, 0.0) - a) < 0.0):
			n = -n
		k.quad(m, a, b, c, d, n, Rect2(d0 * scale, -s * scale, (d1 - d0) * scale if far == y else 0.4 * scale, -(e - s) * scale), c0, c1)
		s = e


## The same road is built again before every trip, and working out these shapes is most of the wait. So the last two roads are kept.
func _ready_chunk(s0: float, s1: float) -> void:
	var key := "%d %d" % [s0, rng.state]
	if not _kept.has(_road):
		while _kept.size() > 1:
			_kept.erase(_kept.keys()[0])
		_kept[_road] = {}
	var known: Dictionary = _kept[_road]
	if not known.has(key):
		var first := get_child_count()
		_chunk(s0, s1)
		var parts := []
		for i in range(first, get_child_count()):
			var n := get_child(i)
			parts.append([n.mesh, n.cast_shadow] if n is MeshInstance3D else [n.text, n.transform.origin, n.transform.basis, n.font_size, n.modulate])
		known[key] = [parts, rng.state]
		return
	for p: Array in known[key][0]:
		if p[0] is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.cast_shadow = p[1]
			add_child(mi)
		else:
			_sign(p[0], p[1], p[2], p[3], p[4])
	rng.state = known[key][1]


## Lets go of the roads that are kept, when the phone is short of memory.
static func forget() -> void:
	_kept.clear()


## What the ready-made stretches leave out: road paint and patches, speed bumps, lamps, poles and the land behind the buildings.
func _chunk(s0: float, s1: float) -> void:
	var g := Kit.new()
	var grass := Mats.surface("grass")
	var kind := StreetSet.kind(route, (s0 + s1) * 0.5)
	var tar := Mats.surface("asphalt", 0.55)
	var water := StreetSet.water_side(route, (s0 + s1) * 0.5)
	for side: float in [-1.0, 1.0]:
		if side == water:
			_shore(g, s0, s1, side)
			continue
		var land: Color = LANDS[kind][0] if kind in LANDS else LAWN
		if kind == "tea":
			_strip(g, grass, s0, s1, side * 39.5, side * 150.0, _tea(39.5) - 0.05, 0.12, 25.0, land, land, _tea(150.0))
		else:
			_strip(g, grass, s0, s1, side * 30.0, side * 150.0, -0.08, 0.12, 25.0, land, land)
	_road_lines(g, s0, s1)
	StreetSet.decals(g, route, rng, s0, s1)
	var line := Mats.overlay("paint")
	for b: float in Route.BUMPS:
		if b >= s0 and b < s1:
			if Route.on_back(b):
				_ramp(g, tar, b, -5.3, 5.3, 0.0, Color(0.62, 0.52, 0.42))
				continue
			_ramp(g, tar, b)
			for j in range(0, 9, 2):
				_ramp(g, line, b, -8.1 + j * 0.8, -7.3 + j * 0.8, 0.012, Color("f4c437"))
	_potholes(g, s0, s1)
	add_child(g.node(false))

	var k := Kit.new()
	var s := ceilf(s0 / 40.0) * 40.0
	while s < s1 and not kind in ["back", "tea", "dry"]:
		_street_light(k, s)
		s += 40.0
	if kind != "city":
		s = ceilf(s0 / 50.0) * 50.0
		while s < s1:
			_power_pole(k, s, {"back": 9.4, "dry": 13.0}.get(kind, 17.6) * (-1.0 if water > 0.0 else 1.0))
			s += 50.0
	for side: float in [-1.0, 1.0]:
		if side != water:
			_behind(k, s0, s1, side, kind)
	add_child(k.node())


## Where the water meets the next stretch, the land slopes down into it.
func _shore(g: Kit, s0: float, s1: float, side: float) -> void:
	var sand := Color(0.95, 0.85, 0.68) if StreetSet.kind(route, s0 + 1.0) == "sea" else Color(0.6, 0.56, 0.4)
	for end: Array in [[s0, 1.0], [s1, -1.0]]:
		if StreetSet.water_side(route, end[0] - end[1]) == side:
			continue
		var from := 25.0
		while from < 150.0:
			var reach := func(d: float) -> float: return 9.0 + 5.0 * sin(d * 0.13) + 2.0 * sin(d * 0.41)
			var a := route.point(end[0], side * from, -0.06)
			var b := route.point(end[0], side * (from + 6.25), -0.06)
			var c := route.point(end[0] + end[1] * reach.call(from + 6.25), side * (from + 6.25), -1.0)
			var d := route.point(end[0] + end[1] * reach.call(from), side * from, -1.0)
			g.quad(Mats.surface("grass"), a, b, c, d, Vector3.UP, Rect2(from * 0.1, 0, 0.6, 1.2), sand, sand)
			from += 6.25


func _road_lines(g: Kit, s0: float, s1: float) -> void:
	var line := Mats.overlay("paint")
	if Route.surface_at((s0 + s1) * 0.5) == "dirt":
		return
	if Route.on_back((s0 + s1) * 0.5):
		var at := s0
		while at < s1:
			_strip(g, line, at, at + 2.5, -0.06, 0.06, 0.018, 0.45, 2.5, _grey(0.75), _grey(0.75))
			at += 9.0
		return
	for d: float in [-7.75, -1.15, 1.15, 7.75]:
		var c := Color("f0c24a") if absf(d) < 2.0 else Color.WHITE
		_strip(g, line, s0, s1, d - 0.07, d + 0.07, 0.018, 0.45, 10.0, c, c)
	var s := s0
	while s < s1:
		for d: float in [-4.55, 4.55]:
			_strip(g, line, s, s + 3.0, d - 0.07, d + 0.07, 0.018, 0.45, 3.0)
		s += 9.0


func _ramp(k: Kit, m: Material, b: float, d0 := -8.2, d1 := -0.6, lift := 0.0, col := Color(0.8, 0.8, 0.8)) -> void:
	var hs := [[-0.9, 0.004], [-0.45, 0.06], [0.0, 0.085], [0.45, 0.06], [0.9, 0.004]]
	for i in 4:
		var a := route.point(b + hs[i][0], d0, hs[i][1] + lift)
		var c := route.point(b + hs[i][0], d1, hs[i][1] + lift)
		var e := route.point(b + hs[i + 1][0], d1, hs[i + 1][1] + lift)
		var f := route.point(b + hs[i + 1][0], d0, hs[i + 1][1] + lift)
		var n := (c - a).cross(f - a).normalized()
		k.quad(m, a, c, e, f, n if n.y > 0.0 else -n, Rect2(0, i * 0.12, (d1 - d0) * 0.42, 0.18), col)


func _street_light(k: Kit, s: float) -> void:
	var b := Basis(Vector3.UP, route.yaw_at(s))
	var p := route.point(s)
	var grey := Color("8b9095")
	k.cyl(steel, p + Vector3(0, 0.8, 0), p + Vector3(0, 9.0, 0), 0.1, 0.055, 8, grey)
	for sg: float in [-1.0, 1.0]:
		var prev := p + Vector3(0, 8.6, 0)
		for i in 4:
			var t := (i + 1) / 4.0
			var q := p + b * Vector3(sg * 2.3 * t, 8.6 + 0.75 * sin(t * PI * 0.5), 0)
			k.cyl(steel, prev, q, 0.04, 0.035, 6, grey, 0.5, false)
			prev = q
		k.box(steel, prev + b * Vector3(sg * 0.32, -0.02, 0), Vector3(0.72, 0.09, 0.26), b, 0.5, Color("6d7277"), false)
		k.box(plastic, prev + b * Vector3(sg * 0.36, -0.075, 0), Vector3(0.5, 0.03, 0.2), b, 0.5, Color("f2f0e4"), false)


func _power_pole(k: Kit, s: float, d: float) -> void:
	var wood := Mats.plain("wood", 0.9)
	var p := route.point(s, d)
	var b := Basis(Vector3.UP, route.yaw_at(s))
	k.cyl(wood, p, p + Vector3(0, 8.6, 0), 0.14, 0.1, 7, Color("5a4738"))
	k.box(wood, p + Vector3(0, 8.1, 0), Vector3(2.0, 0.12, 0.1), b, 0.5, Color("4b3b2f"), false)
	for x: float in [-0.85, 0.0, 0.85]:
		k.cyl(plastic, p + b * Vector3(x, 8.16, 0), p + b * Vector3(x, 8.36, 0), 0.05, 0.03, 6, Color("d6d3cb"))
		var a := p + b * Vector3(x, 8.34, 0)
		var e := route.point(s + 50.0, d) + Basis(Vector3.UP, route.yaw_at(s + 50.0)) * Vector3(x, 8.34, 0)
		var prev := a
		for i in 5:
			var t := (i + 1) / 5.0
			var q := a.lerp(e, t) - Vector3(0, 2.8 * t * (1.0 - t), 0)
			k.cyl(plastic, prev, q, 0.014, 0.014, 3, Color("1b1c1e"), 0.5, false)
			prev = q


## Broken tar with a dark, uneven bottom. The jolt comes from Player.
func _potholes(g: Kit, s0: float, s1: float) -> void:
	var m := Mats.cutout("pothole")
	for h in Route.POTHOLES:
		if h.x < s0 or h.x >= s1:
			continue
		for side: float in ([1.0, -1.0] if Route.on_back(h.x) else [1.0]):
			var r := h.z * 1.5
			var at := h.x + (4.5 if side < 0.0 else 0.0)
			var d := h.y * side
			var turn := int(h.x * 7.0) % 2
			g.quad(m, route.point(at - r * 1.2, d - r, 0.015), route.point(at - r * 1.2, d + r, 0.015), route.point(at + r * 1.2, d + r, 0.015), route.point(at + r * 1.2, d - r, 0.015), Vector3.UP, Rect2(turn, 1.0, 1.0 - 2.0 * turn, -1.0))


## Trees, bushes and a second row of buildings that fill the view behind the street.
func _behind(k: Kit, s0: float, s1: float, side: float, kind: String) -> void:
	if kind in ["tea", "dry"]:
		_plain(k, s0, s1, side, kind)
		return
	if kind == "park":
		_plain(k, s0, s1, side, kind)
		if side < 0.0 == not route.reversed_trip:
			return
	var s := s0
	while s < s1:
		var city := route.city_amount(s) if kind != "park" else 0.0
		var width := 12.8 if rng.randf() < 0.7 else 19.2
		var mid := s + width * 0.5
		if rng.randf() < (0.12 if kind in ["park", "sea", "lake"] else 0.3 + 0.6 * city):
			_building(k, mid, side * rng.randf_range(46.0, 62.0), width, 3 + int(rng.randf() * (2.0 + 15.0 * city)), 13.0, -side, city)
		if kind != "city":
			_tree(k, route.point(s + rng.randf() * width, side * rng.randf_range(39.0, 45.0), -0.1), city)
		if kind == "estate":
			for i in 5:
				k.plant(Mats.cutout("shrub"), route.point(s + rng.randf() * width, side * rng.randf_range(16.2, 18.0), -0.05), rng.randf_range(0.4, 1.0), rng.randf() * PI, _grey(rng.randf_range(0.7, 1.0)))
			if rng.randf() < 0.05 and not Route.near_stage(mid, 9.0):
				_billboard(k, mid, side * 16.6, Basis(Vector3.UP, route.yaw_at(mid)))
		s += width


## Open country: dry grass, thorn trees and a line of far hills.
func _tea(d: float) -> float:
	return (d - 19.0) * TEA_SLOPE


func _plain(k: Kit, s0: float, s1: float, side: float, kind: String) -> void:
	var land: Array = LANDS[kind]
	var tea := kind == "tea"
	var rise := _tea(150.0) if tea else 0.0
	var grass := Mats.surface("grass")
	_strip(k, grass, s0, s1, side * 150.0, side * 330.0, rise - 0.1, 0.1, 48.0, land[0], land[0])
	# Painted in the colour of the air between, so they sit back behind the haze.
	var hills := Mats.plain("hills", 1.0)
	hills.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hills.disable_fog = true
	var low := Color(land[3] if route.reversed_trip else land[1])
	var high := Color(land[4] if route.reversed_trip else land[2])
	var s := s0
	while s < s1 - 0.1:
		var e := s + (s1 - s0) / 4.0
		var a := route.point(s, side * 330.0, rise - 1.0)
		var b := route.point(e, side * 330.0, rise - 1.0)
		var a2 := route.point(s, side * 372.0, rise + _hill(s, side) * land[5])
		var b2 := route.point(e, side * 372.0, rise + _hill(e, side) * land[5])
		var n := (b - a).cross(a2 - a).normalized()
		k.quad(hills, a, b, b2, a2, n if n.y > 0.0 else -n, Rect2(0, 0, 1, 1), low, high)
		s = e
	if tea:
		# Wind breaks of tall trees between the fields.
		for i in int((s1 - s0) / 5.0):
			var d := rng.randf_range(44.0, 200.0)
			_tree(k, route.point(rng.randf_range(s0, s1), side * d, minf(_tea(d), rise) - 0.2), 0.0)
		return
	for i in int((s1 - s0) / 3.0):
		k.plant(Mats.cutout("shrub"), route.point(rng.randf_range(s0, s1), side * rng.randf_range(18.6, 42.0), -0.05), rng.randf_range(0.5, 1.3), rng.randf() * PI, Color(1.0, 0.92, 0.66) * rng.randf_range(0.75, 1.0))
	for i in int((s1 - s0) / 14.0):
		k.plant(Mats.cutout("acacia_far"), route.point(rng.randf_range(s0, s1), side * (45.0 + 240.0 * pow(rng.randf(), 1.4)), -0.1), rng.randf_range(6.5, 10.5), rng.randf() * PI, _grey(rng.randf_range(0.8, 1.0)), 2)


static func _hill(s: float, side: float) -> float:
	return 26.0 + 13.0 * sin(s * 0.011 + side) + 7.0 * sin(s * 0.031 + side * 2.0) + 3.0 * sin(s * 0.083)


## d is the distance of the front wall from the road centre; facing is the side of it the road is on.
func _building(k: Kit, s: float, d: float, width: float, floors: int, depth: float, facing: float, city: float) -> void:
	var b := Basis(Vector3.UP, route.yaw_at(s))
	var out := b * Vector3(facing, 0, 0)
	var along := b * Vector3(0, 0, -1)
	var c := route.point(s, d) - Vector3(0, 0.1, 0)
	var kinds: Array[String] = ["fac_apartment", "fac_casement", "fac_block"]
	if city > 0.5:
		kinds = ["fac_office", "fac_office", "fac_curtain", "fac_casement", "fac_apartment"]
	var kind := kinds[rng.randi() % kinds.size()]
	var m := Mats.facade(kind)
	var tint: Color = WALL_TINTS[rng.randi() % WALL_TINTS.size()] if kind != "fac_curtain" else Color.WHITE
	var h0 := 3.5
	var hw := along * width * 0.5
	var back := -out * depth
	var row := rng.randi() % 4
	var u0 := rng.randi_range(0, 2) / 3.0
	var up0 := Vector3(0, h0, 0)
	# Pictures must read left to right as seen from the road, whichever side the building is on.
	var left := c - hw * facing
	var right := c + hw * facing
	k.quad(Mats.facade("fac_shops"), left, right, right + up0, left + up0, out, Rect2(u0, 1.0 - row * 0.25 - 0.002, width / 12.8, -0.246))
	var top := h0
	if floors > 1:
		top = h0 + (floors - 1) * FLOOR
		var up := Vector3(0, top - h0, 0)
		k.quad(m, left + up0, right + up0, right + up0 + up, left + up0 + up, out, Rect2(rng.randi_range(0, 1) * 0.5, 1.0, width / 12.8, -(floors - 1) * 0.25), tint)
	# Side walls: windows higher up, plain plaster at street level.
	for sg: float in [-1.0, 1.0]:
		var e0 := c + hw * sg
		var e1 := e0 + back
		k.quad(Mats.surface("plaster"), e0, e1, e1 + up0, e0 + up0, along * sg, Rect2(0, 0, depth * 0.3, -h0 * 0.3), tint)
		if floors > 1:
			var up := Vector3(0, top - h0, 0)
			k.quad(m, e0 + up0, e1 + up0, e1 + up0 + up, e0 + up0 + up, along * sg, Rect2(0.25, 1.0, depth / 12.8, -(floors - 1) * 0.25), tint)
	var mid := c + back * 0.5
	var concrete := Mats.surface("concrete")
	if floors == 1:
		# Low iron roof with an overhang.
		var iron := Mats.surface("iron")
		var rust := Color("a06a4e") if rng.randf() < 0.45 else Color("8f9599")
		var eave := out * 1.3 + Vector3(0, h0 - 0.15, 0)
		var ridge := back + Vector3(0, h0 + 1.5, 0)
		var n := along.cross(eave - ridge).normalized()
		n = n if n.y > 0.0 else -n
		k.quad(iron, left + eave, right + eave, right + ridge, left + ridge, n, Rect2(0, 0, width * 0.5, 3.4), rust)
		k.quad(iron, left + eave, right + eave, right + ridge, left + ridge, -n, Rect2(0, 0, width * 0.5, 3.4), rust.darkened(0.6))
	else:
		k.box(concrete, mid + Vector3(0, top + 0.02, 0), Vector3(depth + 0.3, 0.3, width + 0.02), b, 0.3, Color(0.85, 0.84, 0.82))
		k.box(concrete, c + out * 0.02 + Vector3(0, top + 0.5, 0), Vector3(0.22, 0.9, width), b, 0.4, tint)
		k.box(concrete, c + out * 0.55 + Vector3(0, h0 - 0.05, 0), Vector3(1.3, 0.16, width - 0.05), b, 0.4, Color(0.8, 0.79, 0.77), false)
		for i in rng.randi_range(0, 2):
			var t := mid + along * rng.randf_range(-width * 0.35, width * 0.35) + Vector3(0, top + 0.15, 0)
			k.cyl(plastic, t, t + Vector3(0, 1.6, 0), 0.85, 0.85, 14, Color("15171a"))
			k.cyl(plastic, t + Vector3(0, 1.6, 0), t + Vector3(0, 1.95, 0), 0.85, 0.3, 14, Color("15171a"))
		if rng.randf() < 0.6:
			k.box(Mats.surface("plaster"), mid + along * width * 0.22 + Vector3(0, top + 1.4, 0), Vector3(3.4, 2.7, 3.6), b, 0.3, tint)


func _tree(k: Kit, p: Vector3, city: float) -> void:
	var r := rng.randf()
	var c := _grey(rng.randf_range(0.8, 1.0))
	var yaw := rng.randf() * PI
	if r < 0.32:
		k.plant(Mats.cutout("tree_purple"), p, rng.randf_range(9.0, 12.5), yaw, c, 3)
	elif r < 0.68:
		k.plant(Mats.cutout("tree_a"), p, rng.randf_range(8.5, 13.0), yaw, c, 3)
	elif r < 0.86 or city > 0.6:
		k.plant(Mats.cutout("tree_b"), p, rng.randf_range(6.5, 9.5), yaw, c, 3)
	else:
		k.plant(Mats.cutout("tree_c"), p, rng.randf_range(5.0, 7.0), yaw, c, 3)


func _billboard(k: Kit, s: float, d: float, basis: Basis) -> void:
	var c := route.point(s, d)
	k.cyl(steel, c, c + Vector3(0, 6.2, 0), 0.22, 0.2, 10, Color("7d8287"))
	k.box(steel, c + Vector3(0, 7.6, 0), Vector3(7.8, 3.8, 0.2), basis, 0.5, Color("3b3e42"), false)
	k.box(painted, c + basis * Vector3(0, 7.6, 0.08), Vector3(7.5, 3.5, 0.1), basis, 0.5, SIGNS[rng.randi() % SIGNS.size()], false)
	_sign(ADS[rng.randi() % ADS.size()], c + basis * Vector3(0, 7.6, 0.16), basis, 100, Color("f4f1e6"))


func _sign(text: String, p: Vector3, basis: Basis, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0075
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 120.0
	l.transform = Transform3D(basis, p)
	add_child(l)


func _passer_by(s: float, d: float) -> void:
	var p := Vehicles.person(rng)
	p.position = route.point(s, d, StreetSet.ground(route, s))
	p.rotation.y = route.yaw_at(s) + (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.5, 0.5)
	p.visibility_range_end = 95.0
	add_child(p)


func _stage(i: int) -> void:
	var s: float = Route.STAGE_S[i]
	var k := Kit.new()
	var h := Route.BAY_HALF_LEN
	var con := Mats.surface("concrete")
	# Estate stages get their own paved platform; elsewhere the pavement is already there.
	if not StreetSet.kind(route, s) in ["city", "town"]:
		_strip(k, Mats.surface("pavers"), s - h, s + h, -17.6, -12.4, 0.16, 0.42, 5.0, PAVE, PAVE)
		_strip(k, con, s - h, s + h, -12.4, -12.399, 0.0, 0.5, 5.0, Color.WHITE, Color.WHITE, 0.16)
	var line := Mats.overlay("paint")
	var yel := Color("f4c437")
	for e: float in [s - h, s + h - 0.3]:
		_strip(k, line, e, e + 0.3, -12.3, -8.1, 0.026, 0.45, 5.0, yel, yel)
	_strip(k, line, s - h, s + h, -8.3, -8.1, 0.026, 0.45, 5.0, yel, yel)
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	var c := route.point(s, -15.2, 0.16)
	var grey := Color("5c6166")
	for z: float in [-4.4, -1.5, 1.5, 4.4]:
		k.cyl(steel, c + basis * Vector3(-0.7, 0, z), c + basis * Vector3(-0.7, 2.7, z), 0.055, 0.055, 8, grey)
		k.cyl(steel, c + basis * Vector3(-0.7, 2.55, z), c + basis * Vector3(1.5, 2.95, z), 0.035, 0.035, 6, grey)
	k.box(Mats.surface("iron"), c + basis * Vector3(0.4, 2.85, 0), Vector3(2.7, 0.05, 9.6), basis * Basis(Vector3.BACK, 0.17), 0.5, Color("8fb8a4"), false)
	k.box(painted, c + basis * Vector3(1.72, 3.0, 0), Vector3(0.06, 0.3, 9.6), basis, 0.5, Color("173f70"), false)
	k.box(con, c + basis * Vector3(-0.35, 0.44, 0), Vector3(0.5, 0.1, 8.0), basis, 0.5, _grey(0.9), false)
	for z: float in [-3.4, 0.0, 3.4]:
		k.box(con, c + basis * Vector3(-0.35, 0.2, z), Vector3(0.4, 0.42, 0.25), basis, 0.5, _grey(0.8))
	var post := route.point(s + h - 1.0, -14.2)
	for x: float in [-1.7, 1.7]:
		k.cyl(steel, post + basis * Vector3(x, 0, 0), post + basis * Vector3(x, 4.6, 0), 0.05, 0.05, 7, grey)
	k.box(painted, post + Vector3(0, 4.1, 0), Vector3(4.3, 1.1, 0.08), basis, 0.5, Color("e8e8e4"), false)
	k.box(painted, post + basis * Vector3(0, 4.1, 0.012), Vector3(4.18, 0.98, 0.08), basis, 0.5, Color("123c74"), false)
	add_child(k.node())
	_sign("STAGE  " + route.stage_name(i).to_upper(), post + basis * Vector3(0, 4.1, 0.06), basis, 50, Color("f4f4f0"))


## Blue board at the turning: the back road to the left, the main road straight on.
func _direction_sign(i: int) -> void:
	var s := Route.turn_off(i) + 4.0
	var b := Basis(Vector3.UP, route.yaw_at(s))
	var c := route.point(s, -13.6)
	var k := Kit.new()
	for x: float in [-1.7, 1.7]:
		k.cyl(steel, c + b * Vector3(x, 0, 0), c + b * Vector3(x, 5.0, 0), 0.06, 0.06, 7, Color("6d7277"))
	k.box(painted, c + Vector3(0, 4.1, 0), Vector3(4.5, 1.75, 0.08), b, 0.5, Color("e8e8e4"), false)
	k.box(painted, c + b * Vector3(0, 4.1, 0.012), Vector3(4.38, 1.63, 0.08), b, 0.5, Color("0f4c8a"), false)
	add_child(k.node())
	_sign("\u2190 %s\n\u2191 %s" % [route.back_road(i)[0], Route.ALL[route.id].road], c + b * Vector3(0, 4.1, 0.06), b, 52, Color("f4f4f0"))


func _footbridge(s: float) -> void:
	var k := Kit.new()
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	var con := Mats.surface("concrete")
	var blue := Color("55697d")
	k.box(con, route.point(s, 0, 6.5), Vector3(31.0, 0.55, 2.8), basis, 0.35, _grey(0.94), false)
	k.box(con, route.point(s, 0, 6.1), Vector3(31.0, 0.5, 1.2), basis, 0.35, _grey(0.8), false)
	for z: float in [-1.3, 1.3]:
		for y: float in [7.1, 7.45, 7.9]:
			k.cyl(steel, route.point(s, 0, y) + basis * Vector3(-15.4, 0, z), route.point(s, 0, y) + basis * Vector3(15.4, 0, z), 0.03, 0.03, 5, blue)
		for i in 21:
			var p := route.point(s, 0, 6.7) + basis * Vector3(-15.4 + i * 1.54, 0, z)
			k.cyl(steel, p, p + Vector3(0, 1.2, 0), 0.03, 0.03, 5, blue)
	for d: float in [-14.6, 0.0, 14.6]:
		var p := route.point(s, d)
		k.cyl(con, p, p + Vector3(0, 6.0, 0), 0.42, 0.42, 14, _grey(0.9), 0.35)
	k.box(painted, route.point(s, -5.0, 7.35) + basis * Vector3(0, 0, 1.4), Vector3(9.0, 1.0, 0.08), basis, 0.5, Color("173f70"), false)
	add_child(k.node())
	_sign("ENDESHA SALAMA   DRIVE SAFELY", route.point(s, -5.0, 7.35) + basis * Vector3(0, 0, 1.46), basis, 62, Color("f4f4f0"))


var officers: Array[MeshInstance3D] = []      # the two at the police post, moved about by PoliceStop


func _police() -> void:
	var s := Route.POLICE_S
	var v := Node3D.new()
	v.add_child(Vehicles.model("suv", Mats.paint("pan_suv", Color("c4c7ca"))))
	v.add_child(Vehicles.ground_shadow(4.6, 1.9))
	var k := Kit.new()
	k.box(plastic, Vector3(0, 1.86, 0.1), Vector3(1.1, 0.12, 0.26), Basis.IDENTITY, 0.5, Color("17306b"), false)
	v.add_child(k.node(false))
	v.position = route.point(s, -11.2)
	v.rotation.y = route.yaw_at(s)
	add_child(v)
	for z: float in [4.2, 5.4]:
		var o := MeshInstance3D.new()
		o.mesh = Vehicles.mesh("people", "p6")
		o.material_override = Mats.people()
		o.set_meta("who", "p6")
		officers.append(o)
		o.position = route.point(s - z, -9.6)
		o.rotation.y = route.yaw_at(s) + PI + 0.3 * (z - 4.8)
		add_child(o)
	var post := route.point(s - 110.0, -13.2)
	var b2 := Basis(Vector3.UP, route.yaw_at(s - 110.0))
	var k2 := Kit.new()
	for x: float in [-0.9, 0.9]:
		k2.cyl(steel, post + b2 * Vector3(x, 0, 0), post + b2 * Vector3(x, 4.1, 0), 0.045, 0.045, 6, Color("6d7277"))
	k2.box(painted, post + Vector3(0, 3.4, 0), Vector3(2.7, 1.5, 0.08), b2, 0.5, Color("f0ead8"), false)
	k2.box(painted, post + b2 * Vector3(0, 3.4, 0.01), Vector3(2.58, 1.38, 0.08), b2, 0.5, Color("e2a81a"), false)
	add_child(k2.node())
	_sign("SPEED CHECK\nMAX 80", post + b2 * Vector3(0, 3.4, 0.06), b2, 56, Color("16171a"))
