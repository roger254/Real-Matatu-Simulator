class_name WorldBuilder
extends Node3D
## Builds the road and the street beside it, in chunks so distant parts can be skipped when drawing.

const CHUNK := 100.0
const WALL_TINTS: Array[Color] = [Color("ffffff"), Color("f2e2c4"), Color("dfe6e4"), Color("f0cfae"), Color("e3dccd"), Color("cfd8cc")]
const SIGNS: Array[Color] = [Color("7d1a17"), Color("173f70"), Color("1c5a38"), Color("a86f12")]
const SHOP_NAMES: Array[String] = ["MAMA NJERI SHOP", "KINYOZI", "FRESH CHAPATI", "SIMU REPAIRS", "MBOGA FRESH", "HOTELI SAFI", "FUNDI WA VIATU"]
const ADS: Array[String] = ["Chai bora sana\nTWENDE KAZI", "SOKO POA\nBei nafuu kila siku", "FIKA SALAMA\nEndesha pole pole", "UNGA TAMU\nKaribu mezani"]
const FLOOR := 3.1
## Corrections that bring the ground photographs to the same exposure.
const SOIL := Color(0.66, 0.72, 0.78)
const PAVE := Color(0.74, 0.72, 0.7)
const LAWN := Color(0.72, 0.78, 0.72)

var route: Route
var rng := RandomNumberGenerator.new()
var steel := Mats.plain("steel", 0.42, 0.75)
var painted := Mats.plain("painted", 0.55)
var plastic := Mats.plain("plastic", 0.4)


func build(r: Route) -> void:
	route = r
	rng.seed = 254
	var s := -40.0
	if not route.reversed_trip and not "--old-street" in OS.get_cmdline_user_args():
		_detailed_street()
		s = StreetSet.END
	while s < Route.LENGTH + 160.0:
		_chunk(s, minf(s + CHUNK, Route.LENGTH + 160.0))
		s += CHUNK
	for i in Route.STAGE_S.size():
		_stage(i)
	for b in Route.BRIDGES:
		_footbridge(b)
	_police()


func _detailed_street() -> void:
	var set_piece := StreetSet.new()
	add_child(set_piece)
	set_piece.build(route)
	set_piece.dress(self, route, rng)
	var g := Kit.new()
	_road_lines(g, StreetSet.START, StreetSet.END)
	StreetSet.decals(g, route, rng)
	add_child(g.node(false))
	var k := Kit.new()
	var s := 0.0
	while s < StreetSet.END:
		_street_light(k, s)
		s += 40.0
	add_child(k.node())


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


func _chunk(s0: float, s1: float) -> void:
	var g := Kit.new()
	var city := route.city_amount((s0 + s1) * 0.5)
	var grass := Mats.surface("grass")
	var soil := Mats.surface("soil")
	var tar := Mats.surface("asphalt", 0.55)
	var con := Mats.surface("concrete")
	for side: float in [-1.0, 1.0]:
		_strip(g, grass, s0, s1, side * 12.6, side * 34.0, -0.05, 0.28, 12.5, LAWN, LAWN)
		_strip(g, grass, s0, s1, side * 34.0, side * 150.0, -0.05, 0.12, 25.0, LAWN, LAWN)
		_strip(g, soil, s0, s1, side * 8.0, side * 12.7, -0.015, 0.3, 10.0, SOIL.darkened(0.25), SOIL)
		if city > 0.45:
			_strip(g, Mats.surface("pavers"), s0, s1, side * 12.6, side * 24.0, 0.1, 0.42, 10.0, PAVE, PAVE)
			_strip(g, con, s0, s1, side * 12.45, side * 12.62, 0.1, 0.5)
			_strip(g, con, s0, s1, side * 12.45, side * 12.451, -0.02, 0.5, 10.0, Color.WHITE, Color.WHITE, 0.1)
		else:
			_strip(g, soil, s0, s1, side * 12.6, side * 15.5, -0.012, 0.3, 10.0, SOIL, SOIL)
		# Tarmac with darker tyre tracks and dusty edges.
		var bands := [[0.0, 0.72], [1.7, 0.84], [2.1, 0.96], [2.9, 1.04], [3.7, 0.95], [4.55, 1.08], [5.3, 0.93], [6.2, 1.02], [7.0, 0.92], [7.9, 1.0], [8.25, 0.8]]
		for i in bands.size() - 1:
			var cb := _grey(bands[i + 1][1]) if i < bands.size() - 2 else Color(0.8, 0.66, 0.55)
			_strip(g, tar, s0, s1, side * bands[i][0], side * bands[i + 1][0], 0.0, 0.42, 10.0, _grey(bands[i][1]), cb)
	_road_lines(g, s0, s1)
	var line := Mats.overlay("paint")
	for b: float in Route.BUMPS:
		if b >= s0 and b < s1:
			_ramp(g, tar, b)
			for j in range(0, 9, 2):
				_ramp(g, line, b, -8.1 + j * 0.8, -7.3 + j * 0.8, 0.012, Color("f4c437"))
	add_child(g.node(false))

	var k := Kit.new()
	_barrier(k, s0, s1)
	var s := ceilf(s0 / 40.0) * 40.0
	while s < s1:
		_street_light(k, s)
		s += 40.0
	if city < 0.62:
		s = ceilf(s0 / 50.0) * 50.0
		while s < s1:
			_power_pole(k, s, 15.9)
			s += 50.0
	for side: float in [-1.0, 1.0]:
		_roadside(k, s0, s1, side)
	add_child(k.node())


func _road_lines(g: Kit, s0: float, s1: float) -> void:
	var line := Mats.overlay("paint")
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


## Concrete median barrier.
func _barrier(k: Kit, s0: float, s1: float) -> void:
	var m := Mats.surface("concrete")
	var prof := [[0.34, 0.0], [0.34, 0.09], [0.2, 0.34], [0.1, 0.86], [0.0, 0.88]]
	var s := s0
	while s < s1 - 0.01:
		var e := minf(s + 5.0, s1)
		var shade := rng.randf_range(0.82, 1.0)
		for side: float in [-1.0, 1.0]:
			var run := 0.0
			for i in prof.size() - 1:
				var a := route.point(s + 0.02, side * prof[i][0], prof[i][1])
				var b := route.point(e - 0.02, side * prof[i][0], prof[i][1])
				var c := route.point(e - 0.02, side * prof[i + 1][0], prof[i + 1][1])
				var d := route.point(s + 0.02, side * prof[i + 1][0], prof[i + 1][1])
				var n := (b - a).cross(d - a).normalized()
				if n.dot(route.point(s, side * 3.0, 1.0) - a) < 0.0:
					n = -n
				var h := a.distance_to(d)
				var v: float = (0.62 + 0.38 * minf(1.0, prof[i][1] * 2.2)) * shade
				k.quad(m, a, b, c, d, n, Rect2(s * 0.4, -run * 0.4, 2.0, -h * 0.4), Color(v, v * 0.92, v * 0.84))
				run += h
		s = e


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


func _roadside(k: Kit, s0: float, s1: float, side: float) -> void:
	var s := s0
	while s < s1:
		var city := route.city_amount(s)
		var width := 12.8 if rng.randf() < 0.7 else 19.2
		var mid := s + width * 0.5
		var stage_here := side < 0.0 and Route.near_stage(mid, 9.0)
		var basis := Basis(Vector3.UP, route.yaw_at(mid))
		if rng.randf() < 0.55 + 0.45 * city:
			var floors := 1 + int(rng.randf() * (1.7 + 9.0 * city * city))
			if city > 0.6:
				floors = maxi(floors, 3)
			var gap := rng.randf_range(20.0, 23.0) if stage_here or city < 0.45 else rng.randf_range(18.4, 19.6)
			_building(k, mid, side * gap, width - (0.0 if city > 0.7 else 1.4), floors, 12.0, -side, city)
		else:
			for i in 2:
				_tree(k, route.point(s + rng.randf() * width, side * rng.randf_range(18.5, 32.0), -0.1), city)
		if not stage_here:
			if city < 0.75 and rng.randf() < 0.35:
				_kiosk(k, mid, side * 15.2, basis, -side)
			elif rng.randf() < 0.42:
				_tree(k, route.point(mid, side * rng.randf_range(15.4, 16.6), -0.05), city)
			if rng.randf() < 0.07:
				_billboard(k, mid + 4.0, side * 16.0, basis)
			for i in rng.randi_range(0, 2):
				_passer_by(s + rng.randf() * width, side * rng.randf_range(13.0, 14.2))
			if city > 0.35 and rng.randf() < 0.16:
				_parked(mid, side * 14.2)
		if city < 0.7:
			for i in 7:
				k.plant(Mats.cutout("shrub"), route.point(s + rng.randf() * width, side * rng.randf_range(13.2, 17.5), -0.05), rng.randf_range(0.5, 1.25), rng.randf() * PI, _grey(rng.randf_range(0.7, 1.0)))
		# A second row further back fills the skyline.
		if rng.randf() < 0.3 + 0.6 * city:
			_building(k, mid, side * rng.randf_range(44.0, 60.0), width, 3 + int(rng.randf() * (2.0 + 15.0 * city)), 13.0, -side, city)
		s += width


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


func _kiosk(k: Kit, s: float, d: float, basis: Basis, facing: float) -> void:
	var iron := Mats.surface("iron")
	var c := route.point(s, d)
	var tint: Color = [Color("8fb39a"), Color("9db4c9"), Color("cf9a86"), Color("d7d2c4")][rng.randi() % 4]
	k.box(iron, c + Vector3(0, 1.15, 0), Vector3(2.2, 2.4, 3.6), basis, 0.5, tint)
	var left := c + basis * Vector3(facing * 1.12, 0.0, facing * 1.55)
	var right := c + basis * Vector3(facing * 1.12, 0.0, -facing * 1.55)
	k.quad(Mats.facade("fac_shops"), left + Vector3(0, 0.75, 0), right + Vector3(0, 0.75, 0), right + Vector3(0, 1.95, 0), left + Vector3(0, 1.95, 0), basis * Vector3(facing, 0, 0), Rect2(rng.randi() % 3 / 3.0 + 0.045, 0.93, 0.16, -0.10))
	k.box(iron, c + basis * Vector3(facing * 0.55, 2.42, 0), Vector3(3.7, 0.05, 4.2), basis * Basis(Vector3.BACK, -facing * 0.09), 0.5, Color("b7a598"), false)
	k.box(painted, c + basis * Vector3(facing * 1.3, 0.78, 0), Vector3(0.5, 0.06, 3.1), basis, 0.5, Color("6b4b34"), false)
	for z: float in [-1.7, 1.7]:
		k.cyl(painted, c + basis * Vector3(facing * 2.2, 0, z), c + basis * Vector3(facing * 2.2, 2.3, z), 0.045, 0.045, 5, Color("5b4636"))
	k.box(painted, c + basis * Vector3(facing * 1.14, 2.14, 0), Vector3(0.05, 0.36, 3.2), basis, 0.5, SIGNS[rng.randi() % SIGNS.size()])
	_sign(SHOP_NAMES[rng.randi() % SHOP_NAMES.size()], c + basis * Vector3(facing * 1.18, 2.14, 0), basis * Basis(Vector3.UP, facing * PI / 2.0), 34, Color("f0ede2"))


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
	p.position = route.point(s, d, 0.1 if route.city_amount(s) > 0.45 else -0.01)
	p.rotation.y = route.yaw_at(s) + (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.5, 0.5)
	p.visibility_range_end = 95.0
	add_child(p)


func _parked(s: float, d: float) -> void:
	var v: Node3D = Vehicles.traffic("suv" if rng.randf() < 0.4 else "car", rng).node
	v.position = route.point(s, d, 0.1 if route.city_amount(s) > 0.45 else 0.0)
	v.rotation.y = route.yaw_at(s) + (PI if d > 0.0 else 0.0)
	for c: MeshInstance3D in v.get_children():
		c.visibility_range_end = 130.0
	add_child(v)


func _stage(i: int) -> void:
	var s: float = Route.STAGE_S[i]
	var k := Kit.new()
	var h := Route.BAY_HALF_LEN
	var con := Mats.surface("concrete")
	var fine := i == 0 and not route.reversed_trip
	if not fine:
		_strip(k, Mats.surface("asphalt", 0.55), s - h, s + h, -12.4, -8.0, 0.008, 0.42, 5.0, _grey(0.78), _grey(0.95))
		_strip(k, Mats.surface("pavers"), s - h, s + h, -17.6, -12.4, 0.13, 0.42, 5.0, PAVE, PAVE)
		_strip(k, con, s - h, s + h, -12.4, -12.399, 0.0, 0.5, 5.0, Color.WHITE, Color.WHITE, 0.13)
	var line := Mats.overlay("paint")
	var yel := Color("f4c437")
	for e: float in [s - h, s + h - 0.3]:
		_strip(k, line, e, e + 0.3, -12.3, -8.1, 0.026, 0.45, 5.0, yel, yel)
	_strip(k, line, s - h, s + h, -8.3, -8.1, 0.026, 0.45, 5.0, yel, yel)
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	var c := route.point(s, -15.2, 0.13)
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
