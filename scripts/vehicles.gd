class_name Vehicles
extends RefCounted
## Loads the vehicle and people models and dresses them in shared materials. Models face -Z.

## The people who may walk by, wait or sell. p6 is the police officer.
const PEOPLE: Array[String] = ["p0", "p1", "p2", "p3", "p4", "p5", "p7", "p8", "p9", "p10"]
const WHEEL_RADIUS := 0.325
const PAINTS: Array[Color] = [Color("8f918f"), Color("6f7478"), Color("24282e"), Color("5e1114"), Color("1c2f4c"), Color("6b6f72"), Color("a39e92")]

static var _meshes := {}
static var _mats := {}
static var _seen: Array[int] = []


static func mesh(file: String, part := "") -> Mesh:
	var key := file + "/" + part
	if not _meshes.has(key):
		var root: Node = load("res://assets/models/%s.glb" % file).instantiate()
		var found := root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			found.append(root)
		for n: MeshInstance3D in found:
			_meshes[file + "/" + String(n.name)] = n.mesh
			_meshes[file + "/"] = n.mesh
		root.free()
	return _meshes[key]


static func model(file: String, paint: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(file)
	for i in mi.mesh.get_surface_count():
		var slot := mi.mesh.surface_get_material(i).resource_name
		mi.set_surface_override_material(i, paint if slot.begins_with("paint") else trim2() if slot.begins_with("trim2") else Mats.trim())
	return mi


## Lamps, grilles, wheels and plates of the newer models, in one picture. Vertex colours hold soft shade.
static func trim2() -> StandardMaterial3D:
	if _mats.has("trim2"):
		return _mats["trim2"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Mats.tex("veh_trim")
	var orm := Mats.tex("veh_trim_orm")
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_mats["trim2"] = m
	return m


## Car paint for the newer models: tinted, with door gaps pressed in.
static func body_paint(n: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := n + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Mats.tex(n)
	m.albedo_color = tint * Color(0.72, 0.71, 0.7)
	m.normal_enabled = true
	m.normal_texture = Mats.tex(n + "_n")
	m.metallic = 0.15
	m.roughness = 0.32
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	m.clearcoat_roughness = 0.08
	_mats[key] = m
	return m


## Dark patch on the road that grounds a vehicle.
static func ground_shadow(length: float, width: float) -> MeshInstance3D:
	var k := Kit.new()
	var x := width * 0.62
	var z := length * 0.56
	k.quad(Mats.overlay("shadow"), Vector3(-x, 0.035, z), Vector3(x, 0.035, z), Vector3(x, 0.035, -z), Vector3(-x, 0.035, -z), Vector3.UP, Rect2(0, 0, 1, 1))
	return k.node(false)


## Any car from CarData, without wheels.
static func car_body(id: String) -> Node3D:
	var car := CarData.of(id)
	var root := Node3D.new()
	root.add_child(model(car.model, Mats.paint(car.paint, car.tint) if car.model == "matatu" else body_paint(car.paint, car.tint)))
	return root


## Any car from CarData, standing on its wheels, for garages and for finding on the road.
static func player_car(id: String) -> Node3D:
	var car := CarData.of(id)
	var root := car_body(id)
	for z: float in [car.axles[0], car.axles[1]]:
		for sgn: float in [-1.0, 1.0]:
			var w := wheel()
			w.scale = Vector3.ONE * (car.axles[3] / WHEEL_RADIUS)
			w.position = Vector3(sgn * car.axles[2], car.axles[3], z)
			w.rotation.y = 0.0 if sgn > 0.0 else PI
			root.add_child(w)
	root.add_child(ground_shadow(car.length - 0.1, car.width - 0.1))
	return root


## The player's 14-seater, without wheels.
static func matatu(dest: String) -> Node3D:
	var root := Node3D.new()
	root.add_child(model("matatu", Mats.paint("livery_player")))
	return root


static func wheel() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh("wheel")
	mi.material_override = Mats.trim()
	return mi


## kind: car, suv, lorry, boda, matatu, bus. Returns {node, length, width}.
static func traffic(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var tint: Color = PAINTS[rng.randi() % PAINTS.size()]
	var pick := rng.randi() % 3
	var root := Node3D.new()
	var size := Vector2(4.5, 1.8)
	match kind:
		"matatu":
			root.add_child(model("matatu_lite", Mats.paint(["livery_a", "livery_b", "livery_c"][pick])))
			size = Vector2(4.8, 1.8)
		"lorry":
			root.add_child(model("lorry", body_paint("pan_lorry", [Color("83878b"), Color("2b4a78"), Color("8a2a1c")][pick])))
			size = Vector2(7.6, 2.4)
		"bus":
			root.add_child(model("bus", body_paint("pan_bus", [Color("2f7d5b"), Color("aeb1b5"), Color("a33a2c")][pick])))
			size = Vector2(10.1, 2.45)
		"boda":
			var m := Mats.plain("boda%d" % pick, 0.3, 0.2)
			m.albedo_color = [Color("7a1015"), Color("16305e"), Color("15161a")][pick]
			root.add_child(model("boda", m))
			var r := MeshInstance3D.new()
			r.mesh = mesh("people", "rider")
			r.material_override = Mats.people()
			root.add_child(r)
			size = Vector2(2.1, 0.8)
		"suv":
			root.add_child(model("suv", body_paint("pan_suv", tint)))
			size = Vector2(4.6, 1.9)
		_:
			var body: String = ["car", "hatch", "wagon"][pick]
			root.add_child(model(body, body_paint("pan_" + body, tint)))
			size = Vector2([4.5, 3.7, 4.3][pick], 1.75)
	root.add_child(ground_shadow(size.x, size.y))
	return {"node": root, "length": size.x, "width": size.y}


static func person(rng: RandomNumberGenerator) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# Never one of the last few chosen, so that twins do not stand side by side.
	var pick := rng.randi() % PEOPLE.size()
	while pick in _seen:
		pick = (pick + 1) % PEOPLE.size()
	_seen.append(pick)
	if _seen.size() > 4:
		_seen.pop_front()
	mi.mesh = mesh("people", PEOPLE[pick])
	mi.material_override = Mats.people()
	mi.scale = Vector3.ONE * rng.randf_range(0.96, 1.04)
	return mi
