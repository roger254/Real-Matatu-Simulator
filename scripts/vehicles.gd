class_name Vehicles
extends RefCounted
## Loads the vehicle and people models and dresses them in shared materials. Models face -Z.

## The people who may walk by, wait or sell. p6 is the police officer.
const PEOPLE: Array[String] = ["p0", "p1", "p2", "p3", "p4", "p5", "p7", "p8", "p9", "p10"]
## What people can do: first row in the picture of moves, rows, and times per second. See art_source/moves.py.
const ACTS := {
	"idle": [0, 32, 0.12], "phone": [33, 32, 0.11], "talk": [66, 32, 0.2], "sell": [99, 24, 0.28],
	"hail": [124, 16, 0.75], "walk": [141, 24, 0.9], "run": [166, 16, 1.6], "ride": [183, 1, 0.0], "sit": [185, 1, 0.0],
	"chat": [187, 32, 0.13], "flag": [220, 16, 0.8], "go": [237, 16, 0.9], "look": [254, 32, 0.22], "write": [287, 24, 0.35], "brace": [312, 24, 1.1], "hold": [337, 1, 0.0],
}
## Where each joint is in every act. An Image and not a texture: phones and browsers cannot read a texture back exactly.
const MOVES: Image = preload("res://assets/models/people_moves.res")
## Rows for one person and joints in the picture of moves, as in shaders/people.gdshader.
const ROWS := 341
const JOINTS := 20
## Metres each person covers in one round of walking; running takes a fifth more.
const STRIDES := {"p0": 1.9, "p1": 1.83, "p2": 0.97, "p3": 1.69, "p4": 1.78, "p5": 1.15, "p6": 1.89, "p7": 1.08, "p8": 1.88, "p9": 1.84, "p10": 1.25}
const ANIMALS: Array[String] = ["cow", "goat", "zebra", "giraffe", "warthog"]
const WHEEL_RADIUS := 0.325
const PAINTS: Array[Color] = [Color("8f918f"), Color("6f7478"), Color("24282e"), Color("5e1114"), Color("1c2f4c"), Color("6b6f72"), Color("a39e92")]

static var _meshes := {}
static var _mats := {}
static var _seen: Array[int] = []
static var _loud := -1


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


## kind: car, suv, lorry, boda, matatu, nganya, bus. Returns {node, length, width, model}.
static func traffic(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var tint: Color = PAINTS[rng.randi() % PAINTS.size()]
	var pick := rng.randi() % 3
	var root := Node3D.new()
	var size := Vector2(4.5, 1.8)
	var shape := kind
	match kind:
		"matatu":
			shape = "matatu_lite"
			root.add_child(model("matatu_lite", Mats.paint(["livery_a", "livery_b", "livery_c"][pick])))
			size = Vector2(4.8, 1.8)
		"nganya":              # the loud ones on the Rongai road, each in turn
			_loud = (_loud + 1) % 3
			pick = _loud
			if pick == 2:
				shape = "matatu_lite"
				root.add_child(model("matatu_lite", Mats.paint("livery_tufani")))
				size = Vector2(4.8, 1.8)
			else:
				var art := Mats.paint(["livery_radi", "livery_chui"][pick])
				art.vertex_color_use_as_albedo = true
				art.vertex_color_is_srgb = false
				root.add_child(model("nganya", art))
				size = Vector2(7.2, 2.2)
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
			r.mesh = _rider()
			r.material_override = Mats.people_still()
			root.add_child(r)
			size = Vector2(2.1, 0.8)
		"suv":
			root.add_child(model("suv", body_paint("pan_suv", tint)))
			size = Vector2(4.6, 1.9)
		_:
			var body: String = ["car", "hatch", "wagon"][pick]
			shape = body
			root.add_child(model(body, body_paint("pan_" + body, tint)))
			size = Vector2([4.5, 3.7, 4.3][pick], 1.75)
	root.add_child(ground_shadow(size.x, size.y))
	return {"node": root, "length": size.x, "width": size.y, "model": shape}


## An animal for the roadside, standing at the ground: one of ANIMALS.
static func animal(what: String) -> MeshInstance3D:
	if not _mats.has("animals"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Mats.tex("animals")
		m.roughness = 0.85
		m.metallic_specular = 0.25
		_mats["animals"] = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh("animals", what)
	mi.material_override = _mats["animals"]
	return mi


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
	mi.set_meta("who", PEOPLE[pick])
	mi.add_to_group("people")
	var chance := rng.randf()
	act(mi, "phone" if PEOPLE[pick] in ["p5", "p8"] and chance < 0.7 else "talk" if chance < 0.15 else "idle")
	return mi


static var _still: Mesh


## The motorbike rider never moves, so an ordinary mesh does, with simpler versions for further away.
static func _rider() -> Mesh:
	if _still == null:
		var m := ImporterMesh.new()
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, posed(mesh("people", "rider"), "ride").surface_get_arrays(0))
		m.generate_lods(60.0, 25.0, [])
		_still = m.get_mesh()
	return _still


## A still copy of a person in the first moment of an act, with an ordinary mesh that any material can dress.
static func posed(look: Mesh, what: String) -> Mesh:
	var out := ArrayMesh.new()
	for n in look.get_surface_count():
		var a := look.surface_get_arrays(n)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var bones: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var who := int(uv[0].y * 3.0) * 4 + int(uv[0].x * 4.0)
		var row: int = (who % 6) * ROWS + ACTS[what][0]
		var joints: Array[Transform3D] = []
		for j in JOINTS:
			var x := (who / 6) * JOINTS * 3 + j * 3
			var r := [MOVES.get_pixel(x, row), MOVES.get_pixel(x + 1, row), MOVES.get_pixel(x + 2, row)]
			joints.append(Transform3D(Vector3(r[0].r, r[1].r, r[2].r), Vector3(r[0].g, r[1].g, r[2].g), Vector3(r[0].b, r[1].b, r[2].b), Vector3(r[0].a, r[1].a, r[2].a)))
		for i in at.size():
			var c := bones[i]
			var one := joints[int(c.r * 255.0 / 8.0)]
			var two := joints[int(c.g * 255.0 / 8.0)]
			at[i] = (two * at[i]).lerp(one * at[i], c.b)
			normal[i] = (two.basis * normal[i]).lerp(one.basis * normal[i], c.b).normalized()
		var clean := []
		clean.resize(Mesh.ARRAY_MAX)
		clean[Mesh.ARRAY_VERTEX] = at
		clean[Mesh.ARRAY_NORMAL] = normal
		clean[Mesh.ARRAY_TEX_UV] = uv
		clean[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean)
	return out


## Tells a person what to do: a name from ACTS. For "walk" and "run", speed in m/s keeps the feet from sliding.
static func act(p: MeshInstance3D, what: String, speed := 0.0) -> void:
	var a: Array = ACTS[what]
	var rate: float = a[2]
	if speed > 0.0:
		rate = speed / (STRIDES.get(p.get_meta("who", ""), 1.5) * p.scale.y * (1.2 if what == "run" else 1.0))
	p.set_meta("act", what)
	p.extra_cull_margin = 1.0
	p.set_instance_shader_parameter("act", Vector4(a[0], a[1], rate, fposmod(p.get_instance_id() * 0.381966, 1.0)))
