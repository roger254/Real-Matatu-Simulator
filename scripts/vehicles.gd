class_name Vehicles
extends RefCounted
## Loads the vehicle and people models and dresses them in shared materials. Models face -Z.

const WHEEL_RADIUS := 0.325
const PAINTS: Array[Color] = [Color("8f918f"), Color("6f7478"), Color("24282e"), Color("5e1114"), Color("1c2f4c"), Color("6b6f72"), Color("a39e92")]

static var _meshes := {}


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
		var is_paint := mi.mesh.surface_get_material(i).resource_name.begins_with("paint")
		mi.set_surface_override_material(i, paint if is_paint else Mats.trim())
	return mi


## Dark patch on the road that grounds a vehicle.
static func ground_shadow(length: float, width: float) -> MeshInstance3D:
	var k := Kit.new()
	var x := width * 0.62
	var z := length * 0.56
	k.quad(Mats.overlay("shadow"), Vector3(-x, 0.035, z), Vector3(x, 0.035, z), Vector3(x, 0.035, -z), Vector3(-x, 0.035, -z), Vector3.UP, Rect2(0, 0, 1, 1))
	return k.node(false)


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
			root.add_child(model("lorry", Mats.paint("pan_lorry", [Color("83878b"), Color("2b4a78"), Color("8a2a1c")][pick])))
			size = Vector2(7.6, 2.4)
		"bus":
			root.add_child(model("bus", Mats.paint("pan_bus", [Color("2f7d5b"), Color("aeb1b5"), Color("a33a2c")][pick])))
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
			root.add_child(model("suv", Mats.paint("pan_suv", tint)))
			size = Vector2(4.6, 1.9)
		_:
			root.add_child(model("car", Mats.paint("pan_car", tint)))
	root.add_child(ground_shadow(size.x, size.y))
	return {"node": root, "length": size.x, "width": size.y}


static func person(rng: RandomNumberGenerator) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh("people", "p%d" % (rng.randi() % 8))
	mi.material_override = Mats.people()
	mi.scale = Vector3.ONE * rng.randf_range(0.96, 1.04)
	return mi


## Any car from CarData, without wheels.
static func car_body(id: String) -> Node3D:
	var car := CarData.of(id)
	var root := Node3D.new()
	root.add_child(model(car.model, Mats.paint(car.paint, car.tint)))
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
