class_name StreetSet
extends Node3D
## The street on both sides of the road, laid out from six ready-made stretches with baked light.
## The stretches are straight models; the shader bends them along the route.

const DIR := "res://assets/street/"
const DAY := Vector3(1.75, 1.75, 1.75)
const EVENING := Vector3(1.62, 1.3, 1.12)

# Material name -> [texture, has normal map, grime, roughness, metal, glass, glow]
const LOOK := {
	"wall": ["plaster", true, 0.5, 0.0, 0.0, 0.0, 0.0], "conc": ["concrete", true, 0.5, 0.0, 0.0, 0.0, 0.0],
	"asph": ["asphalt", true, 0.45, 0.0, 0.0, 0.0, 0.0], "pave": ["pavers", true, 0.6, 0.0, 0.0, 0.0, 0.0],
	"soil": ["soil", true, 0.3, 0.0, 0.0, 0.0, 0.0], "block": ["block", true, 0.5, 0.0, 0.0, 0.0, 0.0],
	"veld": ["grass", true, 0.3, 0.0, 0.0, 0.0, 0.0],
	"iron": ["iron", true, 0.45, 0.6, 0.2, 0.0, 0.0],
	"shut": ["shutter", true, 0.6, 0.45, 0.35, 0.0, 0.0], "metal": ["", false, 0.35, 0.4, 0.2, 0.0, 0.0],
	"glass": ["", false, 0.0, 0.06, 0.0, 0.05, 0.0], "sign": ["signs", false, 0.1, 0.4, 0.0, 0.0, 0.0],
	"shop": ["shops", false, 0.0, 0.9, 0.0, 0.0, 0.55], "prop": ["props", false, 0.3, 0.6, 0.0, 0.0, 0.0],
	"water": ["", false, 0.25, 0.42, 0.0, 0.0, 0.0],
	"lamp": ["", false, 0.0, 0.6, 0.0, 0.0, 0.6], "cloth": ["", false, 0.2, 0.95, 0.0, 0.0, 0.0],
}

var _route: Route
var _curve: ImageTexture
var _materials := {}

static var _marks: StandardMaterial3D


static func stretch(_r: Route, s: float) -> String:
	var i := clampi(int((s - Route.START) / Route.TILE), 0, Route.LAYOUT.size() - 1)
	return Route.LAYOUT[i]


## The side of the road the sea or the lake is on: -1 left, 1 right, 0 where there is none.
static func water_side(route: Route, s: float) -> float:
	return water_of(stretch(route, s))


static func water_of(tile: String) -> float:
	if not tile.get_slice("_", 0) in ["sea", "lake"]:
		return 0.0
	return -1.0 if tile.ends_with("~") else 1.0


## The first word of a stretch, such as "city", "park" or "sea".
static func kind(route: Route, s: float) -> String:
	return stretch(route, s).split("_")[0]


## Height of the pavement or shoulder beside the road.
static func ground(route: Route, s: float) -> float:
	return 0.16 if kind(route, s) in ["city", "town"] else 0.02


static func _tex(n: String) -> Texture2D:
	for p: String in [DIR + n + ".jpg", DIR + n + ".png"]:
		if ResourceLoader.exists(p):
			return load(p)
	return Mats.tex(n)


func _material(n: String, tile: String) -> Material:
	var key := n + tile
	if _materials.has(key):
		return _materials[key]
	var s := ShaderMaterial.new()
	_materials[key] = s
	s.set_shader_parameter("curve", _curve)
	if n == "pane":
		s.shader = load("res://shaders/pane.gdshader")
		return s
	var look: Array = LOOK[n]
	s.shader = load("res://shaders/street.gdshader")
	if look[0] != "":
		s.set_shader_parameter("albedo_tex", _tex(look[0]))
	if look[1]:
		s.set_shader_parameter("normal_tex", _tex(look[0] + "_n"))
		s.set_shader_parameter("orm_tex", _tex(look[0] + "_orm"))
	if n == "veld":
		s.set_shader_parameter("soak", 0.12)
	if n == "block":
		s.set_shader_parameter("gain", 1.8)
	s.set_shader_parameter("light_tex", _tex(tile + "_light"))
	s.set_shader_parameter("light_gain", EVENING if _route.reversed_trip else DAY)
	s.set_shader_parameter("grunge_tex", _tex("grunge"))
	s.set_shader_parameter("lamps", 0.0 if tile.get_slice("_", 0) in ["back", "tea", "dry"] else 1.0)
	for i in 5:
		s.set_shader_parameter(["grime", "rough", "metal", "glass", "glow"][i], look[i + 2])
	return s


## At night the sea and the lake no longer throw the sky back.
func dark_water() -> void:
	for key: String in _materials:
		if key.begins_with("water"):
			_materials[key].set_shader_parameter("rough", 1.0)


## Swaps every street surface to the simple version for weak phones, or back.
func simple(on: bool) -> void:
	var s: Shader = load("res://shaders/street_plain.gdshader" if on else "res://shaders/street.gdshader")
	for m: ShaderMaterial in _materials.values():
		if m.shader.resource_path.get_file().begins_with("street"):
			m.shader = s


func build(route: Route) -> void:
	_route = route
	var img := Image.create_empty(int((Route.LENGTH + 280.0) / 4.0), 1, false, Image.FORMAT_RGBAF)
	for i in img.get_width():
		var p := route.point(-40.0 + i * 4.0)
		img.set_pixel(i, 0, Color(p.x, p.z, route.yaw_at(-40.0 + i * 4.0), p.y))
	_curve = ImageTexture.create_from_image(img)
	for i in Route.LAYOUT.size():
		var s0 := Route.START + i * Route.TILE
		var full := stretch(route, s0 + 1.0)
		var tile := full.trim_suffix("~")
		var turned := full.ends_with("~")
		var root: Node = load(DIR + tile + ".glb").instantiate()
		for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var mi := MeshInstance3D.new()
			mi.mesh = part.mesh
			# The model runs from -30 m to 160 m along -Z.
			mi.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -(s0 + 160.0))) if turned else Transform3D(Basis.IDENTITY, Vector3(0, 0, -(s0 + 30.0)))
			for j in part.mesh.get_surface_count():
				mi.set_surface_override_material(j, _material(part.mesh.surface_get_material(j).resource_name, tile))
			mi.custom_aabb = mi.transform.affine_inverse() * _bent_box(mi.transform * part.mesh.get_aabb())
			if String(part.name).ends_with("small"):
				mi.visibility_range_end = 175.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		root.free()


## The space a straight box fills once it follows the road.
func _bent_box(b: AABB) -> AABB:
	var out := AABB(_route.point(-b.position.z, b.position.x, b.position.y), Vector3.ZERO)
	for i in 11:
		var s := -lerpf(b.position.z, b.end.z, i / 10.0)
		for d: float in [b.position.x, b.end.x]:
			out = out.expand(_route.point(s, d, b.position.y)).expand(_route.point(s, d, b.end.y))
	return out.grow(0.5)


## Tar patches, sealed cracks, stains, manholes and litter laid on the road.
static func decals(k: Kit, route: Route, rng: RandomNumberGenerator, s0: float, s1: float) -> void:
	if _marks == null:
		_marks = StandardMaterial3D.new()
		_marks.albedo_texture = _tex("decals")
		_marks.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_marks.vertex_color_use_as_albedo = true
		_marks.roughness = 0.85
	var m := _marks
	var put := func(cell: int, s: float, d: float, w: float, l: float, y: float) -> void:
		var c := Vector2(cell % 4, cell / 4) * 0.25
		k.quad(m, route.point(s, d - w * 0.5, y), route.point(s, d + w * 0.5, y), route.point(s + l, d + w * 0.5, y), route.point(s + l, d - w * 0.5, y), Vector3.UP, Rect2(c.x + 0.003, c.y + 0.247, 0.244, -0.244), Color(0.8, 0.8, 0.8))
	if Route.surface_at((s0 + s1) * 0.5) == "dirt":
		return
	var half := Route.half_at((s0 + s1) * 0.5)
	# Patches belong on tar, which ends early where the shoulders are dirt.
	var wide := half - 0.6 if half < 8.0 else 11.5 if kind(route, (s0 + s1) * 0.5) in ["city", "town"] else 7.6
	var share := (s1 - s0) / Route.TILE
	for i in int(46 * share):
		put.call(rng.randi() % 4, rng.randf_range(s0, s1 - 8), rng.randf_range(1.6, wide) * (1 if i % 2 else -1), rng.randf_range(0.7, 2.6), rng.randf_range(1.0, 7.0), 0.006)
	for i in int(60 * share):
		put.call(4 + rng.randi() % 4, rng.randf_range(s0, s1 - 8), rng.randf_range(1.6, wide) * (1 if i % 2 else -1), rng.randf_range(1.5, 2.6), rng.randf_range(3.0, 6.0), 0.009)
	for i in int(70 * share):
		put.call(8 + rng.randi() % 4, rng.randf_range(s0, s1 - 5), rng.randf_range(1.6, wide) * (1 if i % 2 else -1), rng.randf_range(0.8, 2.4), rng.randf_range(0.9, 3.5), 0.011)
	for i in int(8 * share):
		put.call(12, s0 + 14.0 + i * 22.0, ([-2.1, 3.2, -3.4, 2.4] if half < 8.0 else [-6.1, 5.2, -3.4, 7.1])[i % 4], 0.8, 0.8, 0.013)
		put.call(13, rng.randf_range(s0, s1 - 10), ([-2.9, 2.9] if half < 8.0 else [-6.2, -2.9, 2.9, 6.2])[i % (2 if half < 8.0 else 4)], 2.3, 9.0, 0.012)
	for i in int(44 * share) if half > 8.0 else 0:
		var s := rng.randf_range(s0, s1 - 3)
		put.call(14, s, rng.randf_range(11.2, 11.9) * (1 if i % 2 else -1), 1.2, 2.0, 0.014)
		put.call(14, s, rng.randf_range(13.5, 17.0) * (1 if i % 2 else -1), 2.0, 2.0, ground(route, s) + 0.012)


## Street life along one stretch: trees, stalls, parked cars and motorbike riders waiting for work.
func dress(world: WorldBuilder, rng: RandomNumberGenerator, s0: float) -> void:
	var where := kind(_route, s0 + 1.0)
	if where == "back":
		_dress_back(world, rng, s0)
		return
	if where == "dry":
		_dress_dry(world, rng, s0)
		return
	var water := water_side(_route, s0 + 1.0)
	for side: float in [-1.0, 1.0]:
		var s := s0 + rng.randf_range(6.0, 16.0)
		while s < s0 + Route.TILE - 4.0:
			if _free(s, side, 6.0):
				if where == "park":
					# The game fence stands at 17.6 m: thorn trees grow behind it.
					_place("acacia", "", s, side * rng.randf_range(20.5, 27.0), rng.randf() * TAU, rng.randf_range(0.75, 1.25))
				elif where == "sea":
					_palm(s, side * (rng.randf_range(19.5, 23.5) if side == water else rng.randf_range(14.5, 18.0) if rng.randf() < 0.5 else rng.randf_range(24.0, 32.0)), rng)
				elif where == "lake" and side == water:
					pass     # Reeds, not trees.
				elif where == "coast" or (Route.city == "mombasa" and rng.randf() < 0.5):
					_palm(s, side * (rng.randf_range(14.8, 16.2) if where != "town" and where != "city" else 13.65), rng)
				elif where in ["estate", "rongai", "tea", "lake"]:
					_place("tree3d", "", s, side * rng.randf_range(14.2, 17.0), rng.randf() * TAU, rng.randf_range(0.32, 0.5))
				else:
					_place("tree3d", "", s, side * 13.65, rng.randf() * TAU, rng.randf_range(0.33, 0.42))
			s += {"estate": rng.randf_range(20.0, 40.0), "park": rng.randf_range(16.0, 34.0), "rongai": rng.randf_range(45.0, 90.0), "tea": rng.randf_range(30.0, 60.0), "sea": rng.randf_range(12.0, 24.0)}.get(where, rng.randf_range(30.0, 48.0))
		for i in {"park": 0, "tea": 1, "rongai": rng.randi_range(7, 10), "sea": 0 if side == water else 1, "lake": 0 if side == water else 2}.get(where, rng.randi_range(2, 4)):
			s = rng.randf_range(s0 + 5.0, s0 + Route.TILE - 5.0)
			if _free(s, side, 5.0):
				_stall(s, side * rng.randf_range(14.9, 15.6), side, rng)
		s = s0 + (rng.randf_range(4.0, 20.0) if not where in ["park", "tea"] else Route.TILE)
		while s < s0 + Route.TILE - 4.0:
			if _free(s, side, 16.0):
				if rng.randf() < 0.22:
					for j in rng.randi_range(2, 3):
						_vehicle("boda", s + j * 1.5, side * rng.randf_range(11.3, 11.5), 0.7, rng)
				else:
					_vehicle("suv" if rng.randf() < 0.4 else "car", s, side * 11.15, 0.0, rng)
			s += rng.randf_range(6.5, 40.0) if where in ["city", "rongai"] else rng.randf_range(14.0, 60.0)
		for i in {"city": 17, "town": 14, "estate": 8, "park": 1, "tea": 4, "rongai": 19, "coast": 15, "sea": 7, "lake": 7}[where]:
			world._passer_by(rng.randf_range(s0, s0 + Route.TILE), side * rng.randf_range(13.8, 17.2 if where == "city" else 15.2))


## Dry country: thorn trees close to the road, and now and then someone walking.
func _dress_dry(world: WorldBuilder, rng: RandomNumberGenerator, s0: float) -> void:
	for side: float in [-1.0, 1.0]:
		var s := s0 + rng.randf_range(5.0, 20.0)
		while s < s0 + Route.TILE - 4.0:
			_place("acacia", "", s, side * rng.randf_range(11.0, 15.5) if rng.randf() < 0.3 else side * rng.randf_range(28.0, 40.0), rng.randf() * TAU, rng.randf_range(0.55, 1.1))
			s += rng.randf_range(14.0, 32.0)
		for i in 3:
			world._passer_by(rng.randf_range(s0, s0 + Route.TILE), side * rng.randf_range(7.4, 11.0))


## A back road is narrow: everything stands closer, and life spills onto the edges.
func _dress_back(world: WorldBuilder, rng: RandomNumberGenerator, s0: float) -> void:
	for side: float in [-1.0, 1.0]:
		var s := s0 + rng.randf_range(5.0, 12.0)
		while s < s0 + Route.TILE - 5.0:
			var pick := rng.randf()
			if pick < 0.3:
				_stall(s, side * rng.randf_range(10.6, 11.6), side, rng)
			elif pick < 0.5:
				_vehicle(["car", "suv", "lorry"][rng.randi() % 3], s, side * rng.randf_range(8.0, 8.6), 0.0, rng)
			elif pick < 0.62:
				_vehicle("boda", s, side * 7.6, 0.7, rng)
			elif pick < 0.8:
				_place("tree3d", "", s, side * rng.randf_range(11.0, 13.0), rng.randf() * TAU, rng.randf_range(0.3, 0.42))
			s += rng.randf_range(6.0, 13.0)
		for i in 15:
			world._passer_by(rng.randf_range(s0, s0 + Route.TILE), side * rng.randf_range(6.9, 11.0))


## Keeps stages, crossings, the police check and footbridge pillars clear.
func _free(s: float, side: float, room: float) -> bool:
	for b in Route.BRIDGES:
		if absf(s - b) < 3.0:
			return false
	if RoadSigns.near_crossing(s):
		return false
	return side > 0.0 or not (Route.near_stage(s, room) or (s > Route.POLICE_S - 45.0 and s < Route.POLICE_S + 12.0))


func _stall(s: float, d: float, side: float, rng: RandomNumberGenerator) -> void:
	_place("stalls", "stall_fruit" if rng.randf() < 0.55 else "stall_small", s, d, side * PI / 2.0 + rng.randf_range(-0.12, 0.12), 1.0)
	var seller := Vehicles.person(rng)
	seller.position = _route.point(s + 0.4, d + side * 1.15, ground(_route, s))
	seller.rotation.y = _route.yaw_at(s) + side * PI / 2.0
	seller.visibility_range_end = 95.0
	add_child(seller)


func _vehicle(what: String, s: float, d: float, turn: float, rng: RandomNumberGenerator) -> void:
	var v: Node3D = Vehicles.traffic(what, rng).node
	v.position = _route.point(s, d)
	v.rotation.y = _route.yaw_at(s) + (PI if d > 0.0 else 0.0) + turn
	v.rotation.x = atan(_route.slope_at(s)) * (-1.0 if d > 0.0 else 1.0) * cos(turn)
	for c: MeshInstance3D in v.get_children():
		c.visibility_range_end = 110.0
	add_child(v)


func _palm(s: float, d: float, rng: RandomNumberGenerator) -> void:
	_place("palm", "", s, d, rng.randf() * TAU, rng.randf_range(0.8, 1.2))


func _place(file: String, part: String, s: float, d: float, yaw: float, size: float) -> void:
	for p: String in (["trunk", "leaves"] if file in ["tree3d", "acacia", "palm"] else [part]):
		var mi := MeshInstance3D.new()
		mi.mesh = Vehicles.mesh(file, p)
		mi.material_override = Mats.palm() if p == "leaves" and file == "palm" else Mats.leaves() if p == "leaves" else Mats.bark() if p == "trunk" else Mats.stall()
		mi.position = _route.point(s, d, ground(_route, s))
		mi.rotation.y = _route.yaw_at(s) + yaw
		mi.scale = Vector3.ONE * size
		mi.visibility_range_end = 85.0 if file == "stalls" else 260.0
		add_child(mi)
