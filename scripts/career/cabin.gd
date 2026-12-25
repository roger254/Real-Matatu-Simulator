class_name Cabin
extends Node3D
## The inside of the matatu, seen from beside the driver looking back at the passengers.
## A child of the player's vehicle, which faces -Z. Seats are numbered from 1, front row first.

const FLOOR := 0.55
const HALF := 0.98           # half the inside width
const SILL := 1.3
const TOP := 2.3
const ROOF := 2.72
const FRONT := -2.6
const BACK := 2.75
const EYE := Vector3(-0.05, 2.5, -2.45)
const SEAT_HIGH := 0.42
const ROWS := [[0.0, [0.7, 0.24, -0.68]], [0.74, [0.7, 0.24, -0.68]], [1.48, [0.71, 0.24, -0.23, -0.7]], [2.22, [0.71, 0.24, -0.23, -0.7]]]
const FOV := 45.0
const NEAR := 0.05
const AISLE: Array[Vector3] = [Vector3(-0.22, FLOOR, 0.3), Vector3(-0.84, FLOOR, -0.62), Vector3(0.8, FLOOR, -0.66), Vector3(-0.22, FLOOR + STEP, 1.05), Vector3(-0.3, FLOOR, -0.55), Vector3(0.3, FLOOR, -0.8)]
const STEP := 0.15           # each row sits a little higher, so faces show over the row in front

static var _seated := {}
static var _cloth := {}

var _spots: Array[Vector3] = []
var _riders := {}            # seat -> MeshInstance3D
var _cam: Camera3D
var _notes := {}             # seat -> MeshInstance3D


func _init() -> void:
	var k := Kit.new()
	var wall := Mats.plain("cabin_wall", 0.7)
	var cloth := Mats.plain("cabin_seat", 0.9)
	var metal := Mats.plain("cabin_rail", 0.35, 0.6)
	var grey := Color("8d8a84")
	var long := BACK - FRONT
	var mid := (BACK + FRONT) * 0.5
	k.box(wall, Vector3(0, FLOOR - 0.03, mid), Vector3(HALF * 2.0, 0.06, long), Basis.IDENTITY, 0.5, Color("3a3b3f"), false)
	k.box(wall, Vector3(0, ROOF + 0.03, mid), Vector3(HALF * 2.0 + 0.1, 0.06, long), Basis.IDENTITY, 0.5, Color("b9b4aa"), false)
	for sgn: float in [-1.0, 1.0]:
		var x := sgn * (HALF + 0.03)
		k.box(wall, Vector3(x, (FLOOR + SILL) * 0.5, mid), Vector3(0.06, SILL - FLOOR, long), Basis.IDENTITY, 0.5, Color("4a2422"), false)
		k.box(wall, Vector3(x, (TOP + ROOF) * 0.5, mid), Vector3(0.06, ROOF - TOP, long), Basis.IDENTITY, 0.5, grey, false)
		for z: float in [-1.6, -0.5, 0.62, 1.74, BACK]:
			k.box(wall, Vector3(x, (SILL + TOP) * 0.5, z), Vector3(0.07, TOP - SILL, 0.09), Basis.IDENTITY, 0.5, grey, false)
		k.cyl(metal, Vector3(sgn * 0.42, ROOF - 0.12, -0.5), Vector3(sgn * 0.42, ROOF - 0.12, BACK), 0.016, 0.016, 8, Color("d9b23c"))
		k.box(_glow(), Vector3(sgn * (HALF - 0.05), ROOF - 0.03, mid), Vector3(0.03, 0.025, long - 0.2), Basis.IDENTITY, 0.5, Color("7a4dff"), false)
	k.box(wall, Vector3(0, (FLOOR + SILL) * 0.5, BACK), Vector3(HALF * 2.0, SILL - FLOOR, 0.06), Basis.IDENTITY, 0.5, Color("4a2422"), false)
	k.box(wall, Vector3(0, (TOP + ROOF) * 0.5, BACK), Vector3(HALF * 2.0, ROOF - TOP, 0.06), Basis.IDENTITY, 0.5, grey, false)
	for i in ROWS.size():
		var z: float = ROWS[i][0]
		var y := FLOOR + i * STEP
		if i > 0:
			k.box(wall, Vector3(0, y - STEP * 0.5, z - 0.37 + (BACK - z + 0.37) * 0.5), Vector3(HALF * 2.0, STEP, BACK - z + 0.37), Basis.IDENTITY, 0.5, Color("3a3b3f"))
		for x: float in ROWS[i][1]:
			_spots.append(Vector3(x, y, z))
			var red := Color("7d1f22")
			k.box(cloth, Vector3(x, y + SEAT_HIGH - 0.06, z - 0.12), Vector3(0.44, 0.12, 0.46), Basis.IDENTITY, 0.5, red, false)
			k.box(cloth, Vector3(x, y + SEAT_HIGH + 0.26, z + 0.17), Vector3(0.44, 0.6, 0.09), Basis(Vector3.RIGHT, 0.12), 0.5, red, false)
			k.box(cloth, Vector3(x, y + SEAT_HIGH + 0.64, z + 0.21), Vector3(0.24, 0.16, 0.07), Basis(Vector3.RIGHT, 0.12), 0.5, Color("d8cdb4"), false)
			k.box(metal, Vector3(x, (FLOOR + y + 0.3) * 0.5, z - 0.05), Vector3(0.3, y + 0.3 - FLOOR, 0.3), Basis.IDENTITY, 0.5, Color("33353a"), false)
	add_child(k.node())


static func _glow() -> StandardMaterial3D:
	var m := Mats.plain("cabin_glow", 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## The cabin with everybody who is on board now.
static func of(t: Trip) -> Cabin:
	var out := Cabin.new()
	for a in t.aboard:
		out.sit(a.get("seat", 0), a.get("look"), a.get("size", 1.0))
	return out


func seat_count() -> int:
	return _spots.size()


## Seats the person who was waiting at the stage. look is their standing mesh.
func sit(seat: int, look: Mesh, size: float) -> void:
	leave(seat)
	if seat > _spots.size() and look != null:
		_stand(seat, look, size)
		return
	if seat < 1 or look == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = look
	# How high they are when they sit. The shape itself still stands: the clothes shader seats it.
	mi.set_meta("top", seated_height(look))
	mi.extra_cull_margin = 1.0
	mi.set_instance_shader_parameter("act", Vector4(Vehicles.ACTS["chat"][0], Vehicles.ACTS["chat"][1], Vehicles.ACTS["chat"][2] * randf_range(0.8, 1.2), randf()))
	var twins := []
	for r: MeshInstance3D in _riders.values():
		if r.mesh == mi.mesh and r.has_meta("nth"):
			twins.append(r.get_meta("nth"))
	var nth := 0
	while nth in twins and nth < 3:
		nth += 1
	mi.set_meta("nth", nth)
	mi.material_override = _clothes(nth)
	mi.scale = Vector3.ONE * size
	mi.position = _spots[seat - 1] + Vector3(0, SEAT_HIGH + 0.08, 0.02)
	mi.rotation.y = randf_range(-0.12, 0.12)
	add_child(mi)
	_riders[seat] = mi


## No seat left: they stand between the seats with a hand on the rail.
func _stand(seat: int, look: Mesh, size: float) -> void:
	var n := seat - _spots.size() - 1
	if n >= AISLE.size():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = look
	mi.material_override = Mats.people()
	mi.set_meta("top", 1.25)
	mi.scale = Vector3.ONE * minf(size, 1.0)
	mi.position = AISLE[n]
	mi.rotation.y = randf_range(-0.5, 0.5)
	add_child(mi)
	Vehicles.act(mi, "hold")
	_riders[seat] = mi
	mi.set_meta("stands", true)


## Everybody holds on tight.
func scare() -> void:
	for mi: MeshInstance3D in _riders.values():
		if mi.has_meta("stands"):
			var tw := mi.create_tween().set_trans(Tween.TRANS_SINE)
			for lean: float in [0.2, -0.17, 0.11, -0.06, 0.0]:
				tw.tween_property(mi, "rotation:z", lean, 0.45)
		else:
			mi.set_instance_shader_parameter("act", Vector4(Vehicles.ACTS["brace"][0], Vehicles.ACTS["brace"][1], Vehicles.ACTS["brace"][2] * randf_range(0.8, 1.2), randf()))


func leave(seat: int) -> void:
	hold(seat, 0)
	if _riders.has(seat):
		_riders[seat].queue_free()
		_riders.erase(seat)


## The bank note a passenger holds out. 0 puts it away.
func hold(seat: int, note: int) -> void:
	if _notes.has(seat):
		_notes[seat].queue_free()
		_notes.erase(seat)
	if note <= 0 or not _riders.has(seat) or seat > _spots.size():
		return
	var k := Kit.new()
	k.box(Mats.plain("cabin_note", 0.8), Vector3.ZERO, Vector3(0.17, 0.085, 0.006), Basis(Vector3.RIGHT, 0.5), 1.0, NOTE_COLOURS.get(note, Color.WHITE), false)
	var mi := k.node(false)
	mi.position = _spots[seat - 1] + Vector3(0.1, SEAT_HIGH + 0.3, -0.36)
	add_child(mi)
	_notes[seat] = mi


const NOTE_COLOURS := {50: Color("7f9c6a"), 100: Color("8a74b8"), 200: Color("5f8fb5"), 500: Color("a9825a"), 1000: Color("c0a04c")}


## Just above the passenger's head, in the world.
func head(seat: int) -> Vector3:
	var up: float = _riders[seat].get_meta("top") * _riders[seat].scale.y if _riders.has(seat) else 0.8
	return global_transform * (_spots[seat - 1] + Vector3(0, SEAT_HIGH + up, 0)) if seat <= _spots.size() else global_transform * (AISLE[mini(seat - _spots.size(), AISLE.size()) - 1] + Vector3(0, 1.75, 0))


## Rides along with the bouncing body, but softer, so nobody gets seasick.
func place(cam: Camera3D, body: Node3D, aside := 0.34) -> void:
	position.y = body.position.y * 0.5
	rotation = Vector3(body.rotation.x * 0.5, 0, body.rotation.z * 0.5)
	_cam = cam
	cam.global_transform = global_transform * Transform3D(Basis.looking_at(Vector3(0.0, -0.35, 1.0)), EYE)
	# The fare card covers the right of the screen, so the picture is moved to the left of it.
	var high := 2.0 * NEAR * tan(deg_to_rad(FOV * 0.5))
	cam.set_frustum(high, Vector2(high * aside, 0.0), NEAR, 420.0)


## Gives the camera back for the views from outside.
func release() -> void:
	if is_instance_valid(_cam):
		_cam.set_perspective(62.0, 0.05, 420.0)
	_cam = null


## Clothes for the nth person with the same model.
static func _clothes(nth: int) -> ShaderMaterial:
	if not _cloth.has(nth):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/career/rider.gdshader")
		m.set_shader_parameter("people", Mats.tex("people"))
		m.set_shader_parameter("moves", Mats.people().get_shader_parameter("moves"))
		m.set_shader_parameter("shift", [0.0, 0.55, 0.3, 0.78][nth])
		m.set_shader_parameter("pale", [Color.WHITE, Color("8fc3d8"), Color("e8c877"), Color("a9cf9a")][nth])
		_cloth[nth] = m
	return _cloth[nth]


## How far a seated person's head is above the hips.
static func seated_height(look: Mesh) -> float:
	if not _seated.has(look):
		_seated[look] = Vehicles.posed(look, "sit").get_aabb().end.y
	return _seated[look]
