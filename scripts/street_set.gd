class_name StreetSet
extends Node3D
## The detailed City Centre street. The model is straight; here it is bent along the route and given its materials.

const START := -30.0
const END := 160.0
const DIR := "res://assets/street/"

# Material name -> [texture, has normal map, grime, roughness, metal, glass, glow]
const LOOK := {
	"wall": ["plaster", true, 0.5, 0.0, 0.0, 0.0, 0.0], "conc": ["concrete", true, 0.5, 0.0, 0.0, 0.0, 0.0],
	"asph": ["asphalt", true, 0.45, 0.0, 0.0, 0.0, 0.0], "pave": ["pavers", true, 0.6, 0.0, 0.0, 0.0, 0.0],
	"shut": ["shutter", true, 0.6, 0.45, 0.35, 0.0, 0.0], "metal": ["", false, 0.35, 0.4, 0.2, 0.0, 0.0],
	"glass": ["", false, 0.0, 0.06, 0.0, 0.05, 0.0], "sign": ["signs", false, 0.1, 0.4, 0.0, 0.0, 0.0],
	"shop": ["shops", false, 0.0, 0.9, 0.0, 0.0, 0.55], "prop": ["props", false, 0.3, 0.6, 0.0, 0.0, 0.0],
	"lamp": ["", false, 0.0, 0.6, 0.0, 0.0, 0.6], "cloth": ["", false, 0.2, 0.95, 0.0, 0.0, 0.0],
}


static func _tex(n: String) -> Texture2D:
	for p: String in [DIR + n + ".jpg", DIR + n + ".png"]:
		if ResourceLoader.exists(p):
			return load(p)
	return Mats.tex(n)


static func _material(n: String) -> Material:
	if n == "pane":
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.05, 0.06, 0.06, 0.28)
		m.roughness = 0.05
		m.metallic_specular = 0.8
		return m
	var look: Array = LOOK[n]
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/street.gdshader")
	if look[0] != "":
		s.set_shader_parameter("albedo_tex", _tex(look[0]))
	if look[1]:
		s.set_shader_parameter("normal_tex", _tex(look[0] + "_n"))
		s.set_shader_parameter("orm_tex", _tex(look[0] + "_orm"))
	s.set_shader_parameter("light_tex", _tex("light"))
	s.set_shader_parameter("grunge_tex", _tex("grunge"))
	for i in 5:
		s.set_shader_parameter(["grime", "rough", "metal", "glass", "glow"][i], look[i + 2])
	return s


func build(route: Route) -> void:
	var root: Node = load(DIR + "street.glb").instantiate()
	var src: Mesh = (root if root is MeshInstance3D else root.find_children("*", "MeshInstance3D", true, false)[0]).mesh
	var mesh := ArrayMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for j in v.size():
			var s := -v[j].z
			v[j] = route.point(s, v[j].x, v[j].y)
			n[j] = n[j].rotated(Vector3.UP, route.yaw_at(s))
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(i, _material(src.surface_get_material(i).resource_name))
	root.free()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)


## Tar patches, sealed cracks, stains, manholes and litter laid on the road.
static func decals(k: Kit, route: Route, rng: RandomNumberGenerator) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex("decals")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	var put := func(cell: int, s: float, d: float, w: float, l: float, y: float) -> void:
		var c := Vector2(cell % 4, cell / 4) * 0.25
		k.quad(m, route.point(s, d - w * 0.5, y), route.point(s, d + w * 0.5, y), route.point(s + l, d + w * 0.5, y), route.point(s + l, d - w * 0.5, y), Vector3.UP, Rect2(c.x + 0.003, c.y + 0.247, 0.244, -0.244), Color(0.8, 0.8, 0.8))
	for i in 46:
		put.call(rng.randi() % 4, rng.randf_range(START, END - 8), rng.randf_range(1.6, 11.0) * (1 if i % 2 else -1), rng.randf_range(0.7, 2.6), rng.randf_range(1.0, 7.0), 0.006)
	for i in 60:
		put.call(4 + rng.randi() % 4, rng.randf_range(START, END - 8), rng.randf_range(1.6, 11.0) * (1 if i % 2 else -1), rng.randf_range(1.5, 2.6), rng.randf_range(3.0, 6.0), 0.009)
	for i in 70:
		put.call(8 + rng.randi() % 4, rng.randf_range(START, END - 5), rng.randf_range(1.6, 12.0) * (1 if i % 2 else -1), rng.randf_range(0.8, 2.4), rng.randf_range(0.9, 3.5), 0.011)
	for i in 8:
		put.call(12, START + 14.0 + i * 22.0, [-6.1, 5.2, -3.4, 7.1][i % 4], 0.8, 0.8, 0.013)
		put.call(13, rng.randf_range(START, END - 10), [-6.2, -2.9, 2.9, 6.2][i % 4], 2.3, 9.0, 0.012)
	for i in 44:
		put.call(14, rng.randf_range(START, END - 3), rng.randf_range(11.2, 11.9) * (1 if i % 2 else -1), 1.2, 2.0, 0.014)
		put.call(14, rng.randf_range(START, END - 3), rng.randf_range(13.5, 17.0) * (1 if i % 2 else -1), 2.0, 2.0, 0.172)


## Street life: trees, stalls, parked cars and motorbike riders waiting for work.
func dress(world: WorldBuilder, route: Route, rng: RandomNumberGenerator) -> void:
	for t: Array in [[-18.0, -13.6, 0.62], [19.0, -13.7, 0.55], [98.0, -13.6, 0.66], [139.0, -13.7, 0.58], [4.0, 13.7, 0.6], [44.0, 13.6, 0.68], [84.0, 13.8, 0.56], [124.0, 13.6, 0.64]]:
		_place("tree3d", "", route, t[0], t[1], rng.randf() * TAU, t[2] * 0.62)
	for t: Array in [[29.0, -15.4, 0], [36.0, -15.8, 1], [84.0, -15.6, 0], [91.0, -15.4, 1], [128.0, -15.6, 0], [22.0, 15.4, 0], [57.0, 15.5, 1], [63.0, 15.4, 0], [108.0, 15.6, 1]]:
		var side := 1.0 if t[1] < 0.0 else -1.0
		_place("stalls", ["stall_fruit", "stall_small"][t[2]], route, t[0], t[1], -side * PI / 2.0 + rng.randf_range(-0.12, 0.12), 1.0)
		var seller := Vehicles.person(rng)
		seller.position = route.point(t[0] + 0.4, t[1] - side * 1.15, 0.16)
		seller.rotation.y = route.yaw_at(t[0]) - side * PI / 2.0
		add_child(seller)
	for t: Array in [[106.0, -11.1], [112.5, -11.1], [125.0, -11.2], [150.0, -11.1], [-12.0, 11.1], [12.0, 11.2], [30.0, 11.1], [36.5, 11.1], [70.0, 11.2], [92.0, 11.1], [98.5, 11.1], [136.0, 11.2]]:
		_vehicle("suv" if rng.randf() < 0.4 else "car", route, t[0], t[1], 0.0, rng)
	for t: Array in [[88.0, -11.4], [89.6, -11.5], [91.1, -11.3], [50.0, 11.4], [51.5, 11.5]]:
		_vehicle("boda", route, t[0], t[1], 0.7, rng)
	for i in 34:
		world._passer_by(rng.randf_range(-20.0, END), (1.0 if i % 2 else -1.0) * rng.randf_range(13.8, 17.6))


func _vehicle(kind: String, route: Route, s: float, d: float, turn: float, rng: RandomNumberGenerator) -> void:
	var v: Node3D = Vehicles.traffic(kind, rng).node
	v.position = route.point(s, d)
	v.rotation.y = route.yaw_at(s) + (PI if d > 0.0 else 0.0) + turn
	for c: MeshInstance3D in v.get_children():
		c.visibility_range_end = 110.0
	add_child(v)


func _place(file: String, part: String, route: Route, s: float, d: float, yaw: float, size: float) -> void:
	for p: String in (["trunk", "leaves"] if file == "tree3d" else [part]):
		var mi := MeshInstance3D.new()
		mi.mesh = Vehicles.mesh(file, p)
		mi.material_override = Mats.leaves() if p == "leaves" else Mats.bark() if p == "trunk" else Mats.stall()
		mi.position = route.point(s, d, 0.16)
		mi.rotation.y = route.yaw_at(s) + yaw
		mi.scale = Vector3.ONE * size
		if file == "stalls":
			mi.visibility_range_end = 85.0
		add_child(mi)
