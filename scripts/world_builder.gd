class_name WorldBuilder
extends Node3D
## Builds the road and everything beside it, in chunks so far-away parts can be skipped when drawing.

const CHUNK := 100.0
const GRASS := Color("7a9a4a")
const SOIL := Color("b5683c")
const TAR := Color("4b4d55")
const PAINT := Color("f1efe6")
const WALLS: Array[Color] = [Color("e8d9b8"), Color("d98f5c"), Color("9fc3c9"), Color("e6c35a"), Color("c96f5d"), Color("a9b98a"), Color("dfe3e6")]
const SHOPS: Array[Color] = [Color("2f9e5b"), Color("d8392f"), Color("2d6fc1"), Color("f0b429"), Color("8b4fb0")]
const SHOP_NAMES: Array[String] = ["MAMA NJERI SHOP", "KINYOZI", "FRESH CHAPATI", "SIMU REPAIRS", "MBOGA FRESH", "HOTELI SAFI", "FUNDI WA VIATU"]
const ADS: Array[String] = ["CHAI BORA SANA!\nTwende kazi", "SOKO POA\nBei nafuu kila siku", "DRIVE SAFE\nFika salama", "UNGA TAMU\nKaribu mezani"]

var route: Route
var rng := RandomNumberGenerator.new()


func build(r: Route) -> void:
	route = r
	rng.seed = 254
	var s := -40.0
	while s < Route.LENGTH + 160.0:
		_chunk(s, minf(s + CHUNK, Route.LENGTH + 160.0))
		s += CHUNK
	for i in Route.STAGE_S.size():
		_stage(i)
	for b in Route.BRIDGES:
		_footbridge(b)
	_police()


func _strip(k: MeshKit, s0: float, s1: float, d0: float, d1: float, y: float, col: Color, step := 10.0) -> void:
	var s := s0
	while s < s1 - 0.01:
		var e := minf(s + step, s1)
		k.quad(route.point(s, d0, y), route.point(s, d1, y), route.point(e, d1, y), route.point(e, d0, y), Vector3.UP, col)
		s = e


func _chunk(s0: float, s1: float) -> void:
	var ground := MeshKit.new()
	_strip(ground, s0, s1, -140.0, -12.5, -0.06, GRASS, 20.0)
	_strip(ground, s0, s1, 8.2, 140.0, -0.06, GRASS, 20.0)
	_strip(ground, s0, s1, -12.6, -8.2, -0.02, SOIL)
	_strip(ground, s0, s1, 8.2, 12.6, -0.02, SOIL)
	_strip(ground, s0, s1, -Route.ROAD_HALF, Route.ROAD_HALF, 0.0, TAR)
	for d: float in [-7.9, -1.25, 1.25, 7.9]:
		_strip(ground, s0, s1, d - 0.07, d + 0.07, 0.015, PAINT)
	var s := s0
	while s < s1:
		for d: float in [-4.55, 4.55]:
			_strip(ground, s, s + 3.0, d - 0.07, d + 0.07, 0.015, PAINT)
		s += 9.0
	for b in Route.BUMPS:
		if b >= s0 and b < s1:
			for j in 8:
				var col := Color("f4c20d") if j % 2 == 0 else Color("2b2b2e")
				var d0 := -Route.ROAD_HALF + j * 0.87
				_strip(ground, b - 0.7, b, d0, d0 + 0.87, 0.06, col)
				_strip(ground, b, b + 0.7, d0, d0 + 0.87, 0.06, col)
	add_child(ground.node(false))

	var k := MeshKit.new()
	s = s0
	while s < s1:
		# Median kerb with alternating paint, and street lights.
		var basis := Basis(Vector3.UP, route.yaw_at(s + 2.5))
		k.box(route.point(s + 2.5, 0, 0.14), Vector3(0.9, 0.34, 5.02), Color("d9d6cb") if int(s / 5.0) % 2 == 0 else Color("33343a"), basis)
		s += 5.0
	s = ceilf(s0 / 50.0) * 50.0
	while s < s1:
		var b2 := Basis(Vector3.UP, route.yaw_at(s))
		k.cone(route.point(s, 0, 0.3), 0.11, 0.07, 8.0, Color("8d9299"), 5)
		k.box(route.point(s, 0, 8.3), Vector3(5.0, 0.1, 0.14), Color("8d9299"), b2)
		for d: float in [-2.4, 2.4]:
			k.box(route.point(s, d, 8.2), Vector3(0.9, 0.12, 0.3), Color("fff3c4"), b2)
		s += 50.0
	for side: float in [-1.0, 1.0]:
		_roadside(k, s0, s1, side)
	add_child(k.node())


func _roadside(k: MeshKit, s0: float, s1: float, side: float) -> void:
	var s := s0
	while s < s1:
		var city := route.city_amount(s)
		var width := rng.randf_range(11.0, 19.0)
		var mid := s + width * 0.5
		var stage_here := side < 0.0 and Route.near_stage(mid, 8.0)
		var basis := Basis(Vector3.UP, route.yaw_at(mid))
		if rng.randf() < 0.45 + 0.5 * city:
			var floors := 1 + int(rng.randf() * (1.6 + 9.0 * city * city))
			var depth := rng.randf_range(9.0, 14.0)
			var gap := rng.randf_range(20.0, 24.0) if stage_here or city < 0.4 else rng.randf_range(17.0, 20.0)
			_building(k, mid, side * (gap + depth * 0.5), Vector3(width - 1.6, floors * 3.1, depth), floors, basis, -side)
		else:
			for i in 2:
				_tree(k, route.point(s + rng.randf() * width, side * rng.randf_range(17.0, 34.0)))
		if not stage_here and rng.randf() < 0.38:
			_kiosk(k, mid, side * 14.6, basis, -side)
		elif not stage_here and rng.randf() < 0.3:
			_tree(k, route.point(mid, side * 14.8))
		if not stage_here and rng.randf() < 0.05:
			_billboard(k, mid, side * 15.5, basis)
		# A second row further back fills the skyline.
		if rng.randf() < 0.25 + 0.6 * city:
			var f2 := 2 + int(rng.randf() * (2.0 + 16.0 * city))
			_building(k, mid, side * rng.randf_range(48.0, 62.0), Vector3(width, f2 * 3.1, 13.0), f2, basis, -side)
		s += width


func _building(k: MeshKit, s: float, d: float, size: Vector3, floors: int, basis: Basis, facing: float) -> void:
	var wall: Color = WALLS[rng.randi() % WALLS.size()]
	var c := route.point(s, d)
	# Along the road is the box's local z, so swap width and depth.
	var dims := Vector3(size.z, size.y, size.x)
	k.box(c + Vector3(0, size.y * 0.5 - 0.1, 0), dims, wall, basis, Color("8f5a45") if floors == 1 else Color("a8a59c"))
	k.box(c + Vector3(0, size.y, 0), Vector3(dims.x + 0.5, 0.35, dims.z + 0.5), wall.darkened(0.25), basis)
	var front := basis * Vector3(facing * (dims.x * 0.5 + 0.03), 0, 0)
	for f in floors:
		var y := f * 3.1 + 1.75
		if f == 0:
			k.box(c + front + Vector3(0, 1.15, 0), Vector3(0.1, 2.3, dims.z * 0.72), SHOPS[rng.randi() % SHOPS.size()].darkened(0.1), basis)
			k.box(c + basis * Vector3(facing * (dims.x * 0.5 + 0.7), 2.65, 0), Vector3(1.5, 0.12, dims.z * 0.85), SHOPS[rng.randi() % SHOPS.size()], basis)
			continue
		var n := maxi(2, int(dims.z / 3.2))
		for w in n:
			var z := (w + 0.5) / n * dims.z - dims.z * 0.5
			k.box(c + front + basis * Vector3(0, 0, z) + Vector3(0, y, 0), Vector3(0.1, 1.5, dims.z / n * 0.62), Color("3f5a70"), basis)
	if floors > 1:
		for sgn: float in [-1.0, 1.0]:
			for f in range(1, floors):
				k.box(c + basis * Vector3(0, 0, sgn * (dims.z * 0.5 + 0.03)) + Vector3(0, f * 3.1 + 1.75, 0), Vector3(dims.x * 0.7, 1.4, 0.1), Color("3f5a70"), basis)
	if rng.randf() < 0.5 and floors > 1:
		k.cone(c + Vector3(0, size.y, 0), 1.1, 1.1, 1.9, Color("2c2e33"), 8)


func _tree(k: MeshKit, p: Vector3) -> void:
	var h := rng.randf_range(3.2, 5.2)
	k.cone(p, 0.24, 0.14, h, Color("6b4a35"), 5)
	match rng.randi() % 3:
		0: # Flat-topped acacia
			k.cone(p + Vector3(0, h - 0.4, 0), 1.0, 3.4, 0.9, Color("5d7f36"), 8)
			k.cone(p + Vector3(0, h + 0.5, 0), 3.4, 1.7, 0.8, Color("6f9440"), 8)
		1: # Jacaranda
			k.ball(p + Vector3(0, h + 0.9, 0), Vector3(2.3, 1.8, 2.3), Color("8d6cc4"))
		_:
			k.ball(p + Vector3(0, h + 0.8, 0), Vector3(2.0, 2.0, 2.0), Color("4d8a3d"))


func _kiosk(k: MeshKit, s: float, d: float, basis: Basis, facing: float) -> void:
	var col: Color = SHOPS[rng.randi() % SHOPS.size()]
	var c := route.point(s, d)
	k.box(c + Vector3(0, 1.2, 0), Vector3(2.2, 2.5, 3.4), col, basis)
	k.box(c + basis * Vector3(facing * 1.12, 1.45, 0), Vector3(0.06, 1.0, 2.5), Color("33261c"), basis)
	k.box(c + basis * Vector3(facing * 0.5, 2.55, 0), Vector3(3.6, 0.12, 3.9), Color("b9bcc0"), basis)
	for i in 4:
		k.ball(c + basis * Vector3(facing * 1.35, 0.95, -0.9 + i * 0.6), Vector3(0.2, 0.2, 0.2), [Color("e2462e"), Color("f39c2c"), Color("5aa845"), Color("f0d03c")][i], 5, 3)
	_sign(SHOP_NAMES[rng.randi() % SHOP_NAMES.size()], c + basis * Vector3(facing * 1.16, 2.2, 0), basis * Basis(Vector3.UP, facing * PI / 2.0), 44, Color.WHITE)


func _billboard(k: MeshKit, s: float, d: float, basis: Basis) -> void:
	var c := route.point(s, d)
	for x: float in [-2.6, 2.6]:
		k.cone(c + basis * Vector3(x, 0, 0), 0.14, 0.14, 4.2, Color("6c7078"), 5)
	k.box(c + Vector3(0, 5.9, 0), Vector3(7.4, 3.6, 0.25), SHOPS[rng.randi() % SHOPS.size()], basis)
	_sign(ADS[rng.randi() % ADS.size()], c + basis * Vector3(0, 5.9, 0.16), basis, 110, Color.WHITE)


func _sign(text: String, p: Vector3, basis: Basis, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0075
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = 130.0
	l.transform = Transform3D(basis, p)
	add_child(l)


func _stage(i: int) -> void:
	var s := Route.STAGE_S[i]
	var k := MeshKit.new()
	var h := Route.BAY_HALF_LEN
	_strip(k, s - h, s + h, -12.3, -8.0, 0.012, Color("5b5d66"))
	_strip(k, s - h, s + h, -14.9, -12.3, 0.12, Color("cfc8b8"))
	for e: float in [s - h, s + h - 0.4]:
		_strip(k, e, e + 0.4, -12.2, -8.1, 0.03, Color("f4c20d"))
	_strip(k, s - h, s + h, -8.35, -8.1, 0.03, Color("f4c20d"))
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	var c := route.point(s, -14.6)
	for z: float in [-4.0, 0.0, 4.0]:
		k.cone(c + basis * Vector3(-0.6, 0, z), 0.09, 0.09, 2.8, Color("5a5f69"), 5)
	k.box(c + Vector3(0, 2.85, 0), Vector3(2.9, 0.16, 9.4), Color("2f9e5b"), basis)
	k.box(c + basis * Vector3(-0.4, 0.5, 0), Vector3(0.6, 0.12, 7.6), Color("a8703d"), basis)
	var post := route.point(s + h - 1.0, -13.2)
	k.cone(post, 0.09, 0.09, 4.4, Color("5a5f69"), 5)
	k.box(post + Vector3(0, 4.3, 0), Vector3(4.6, 1.2, 0.14), Color("1d4e89"), basis)
	add_child(k.node())
	_sign("STAGE: " + route.stage_name(i).to_upper(), post + basis * Vector3(0, 4.3, 0.09), basis, 62, Color.WHITE)


func _footbridge(s: float) -> void:
	var k := MeshKit.new()
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	k.box(route.point(s, 0, 6.6), Vector3(30.0, 0.35, 2.6), Color("b9b4a6"), basis)
	for z: float in [-1.25, 1.25]:
		k.box(route.point(s, 0, 7.4) + basis * Vector3(0, 0, z), Vector3(30.0, 1.1, 0.08), Color("2d6fc1"), basis)
	for d: float in [-14.0, 0.0, 14.0]:
		k.box(route.point(s, d, 3.2), Vector3(0.8, 6.6, 1.2), Color("a39e90"), basis)
	add_child(k.node())
	_sign("DRIVE SAFE  -  ENDESHA SALAMA", route.point(s, -5.5, 7.4) + basis * Vector3(0, 0, 1.31), basis, 90, Color.WHITE)


func _police() -> void:
	var s := Route.POLICE_S
	var k := MeshKit.new()
	var basis := Basis(Vector3.UP, route.yaw_at(s))
	var c := route.point(s, -11.4)
	k.box(c + Vector3(0, 0.75, 0), Vector3(1.8, 0.8, 4.3), Color("f2f2f2"), basis)
	k.box(c + Vector3(0, 0.75, 0), Vector3(1.84, 0.25, 4.32), Color("1d4e89"), basis)
	k.box(c + Vector3(0, 1.4, 0), Vector3(1.6, 0.6, 2.3), Color("33475a"), basis)
	k.box(c + Vector3(0, 1.8, 0), Vector3(1.2, 0.18, 0.35), Color("d8392f"), basis)
	add_child(k.node())
	var post := route.point(s - 110.0, -13.0)
	var b2 := Basis(Vector3.UP, route.yaw_at(s - 110.0))
	var k2 := MeshKit.new()
	k2.cone(post, 0.08, 0.08, 3.4, Color("5a5f69"), 5)
	k2.box(post + Vector3(0, 3.6, 0), Vector3(2.6, 1.5, 0.12), Color("f4c20d"), b2)
	add_child(k2.node())
	_sign("SPEED CHECK\nMAX 80", post + b2 * Vector3(0, 3.6, 0.08), b2, 60, Color("1b1b1e"))
