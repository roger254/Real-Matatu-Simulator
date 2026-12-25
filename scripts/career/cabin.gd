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


func seat_count() -> int:
	return _spots.size()


## Seats the person who was waiting at the stage. look is their standing mesh.
func sit(seat: int, look: Mesh, size: float) -> void:
	leave(seat)
	if seat < 1 or seat > _spots.size() or look == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = seated(look)
	var twins := []
	for r: MeshInstance3D in _riders.values():
		if r.mesh == mi.mesh:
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
	if note <= 0 or not _riders.has(seat):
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
	var up: float = _riders[seat].mesh.get_aabb().end.y * _riders[seat].scale.y if _riders.has(seat) else 0.8
	return global_transform * (_spots[seat - 1] + Vector3(0, SEAT_HIGH + up, 0))


## Rides along with the bouncing body, but softer, so nobody gets seasick.
func place(cam: Camera3D, body: Node3D) -> void:
	position.y = body.position.y * 0.5
	rotation = Vector3(body.rotation.x * 0.5, 0, body.rotation.z * 0.5)
	_cam = cam
	cam.global_transform = global_transform * Transform3D(Basis.looking_at(Vector3(0.0, -0.35, 1.0)), EYE)
	# The fare card covers the right of the screen, so the picture is moved to the left of it.
	var high := 2.0 * NEAR * tan(deg_to_rad(FOV * 0.5))
	cam.set_frustum(high, Vector2(high * 0.34, 0.0), NEAR, 420.0)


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
		m.set_shader_parameter("shift", [0.0, 0.55, 0.3, 0.78][nth])
		m.set_shader_parameter("pale", [Color.WHITE, Color("8fc3d8"), Color("e8c877"), Color("a9cf9a")][nth])
		_cloth[nth] = m
	return _cloth[nth]


## Which connected piece of the model each point belongs to: a hand, a shirt, the trousers.
static func _pieces(v: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
	var up := PackedInt32Array()
	var first := {}
	for i in v.size():
		var key := Vector3i(v[i] * 2000.0)
		if not first.has(key):
			first[key] = i
		up.append(first[key])
	for i in range(0, index.size(), 3):
		for j in 2:
			var a := index[i + j]
			var b := index[i + j + 1]
			while up[a] != a:
				up[a] = up[up[a]]
				a = up[a]
			while up[b] != b:
				up[b] = up[up[b]]
				b = up[b]
			up[maxi(a, b)] = mini(a, b)
	for i in up.size():
		up[i] = up[up[i]]
	return up


## Cloth over the thighs, closed at the knees, in one colour of the skirt.
static func _lap(arr: Array, uv: Vector2, length: float) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	const SIDES := 20
	# distance forward, half width, half height
	var rings := [[-0.13, 0.15, 0.13], [-0.02, 0.19, 0.12], [length * 0.5, 0.195, 0.105], [length, 0.19, 0.095], [length + 0.02, 0.0, 0.0]]
	var start := v.size()
	for r: Array in rings:
		for i in SIDES:
			var a := TAU * i / SIDES
			# Between a circle and a box, so it drapes over two legs.
			var c := signf(cos(a)) * pow(absf(cos(a)), 0.6)
			var s := signf(sin(a)) * pow(absf(sin(a)), 0.7)
			v.append(Vector3(c * r[1], s * r[2] - 0.005, -r[0]))
			n.append(Vector3(0, 0, -1) if r[1] == 0.0 else Vector3(cos(a), sin(a), 0))
			uvs.append(uv)
	for k in rings.size() - 1:
		for i in SIDES:
			var a := start + k * SIDES + i
			var b := start + k * SIDES + (i + 1) % SIDES
			index.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = index


## Bends a standing person at the hips and knees. The seat of the trousers ends up at height 0.
static func seated(look: Mesh) -> Mesh:
	if _seated.has(look):
		return _seated[look]
	var high := look.get_aabb().end.y
	var hip := high * 0.52
	var knee := high * 0.25
	# Walks down the leg in small steps, turning forward at the hip and back down at the knee.
	const N := 60
	var ds := (hip + 0.12) / N
	var at := PackedVector2Array()      # y, z of the middle of the leg
	var turn := PackedFloat32Array()
	var p := Vector2(0.1, 0.0)
	for i in N + 2:
		var t := i * ds - 0.1
		var a := PI * 0.5 * (smoothstep(-0.08, 0.08, t) - smoothstep(knee - 0.07, knee + 0.07, t) * 0.95)
		at.append(p)
		turn.append(a)
		p += Vector2(-cos(a), -sin(a)) * ds
	var out := ArrayMesh.new()
	for s in look.get_surface_count():
		var arr := look.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var skirt := Vector2(-1, -1)
		var piece := _pieces(v, arr[Mesh.ARRAY_INDEX])
		# How far down each piece reaches, and whether it spans the body from side to side.
		var low := {}
		var from := {}
		var to := {}
		for i in v.size():
			low[piece[i]] = minf(low.get(piece[i], INF), v[i].y)
			from[piece[i]] = minf(from.get(piece[i], INF), v[i].x)
			to[piece[i]] = maxf(to.get(piece[i], -INF), v[i].x)
		# Some people were made mid-stride. This finds where each leg is, so both can be set side by side.
		var sum := PackedFloat32Array()
		var count := PackedFloat32Array()
		sum.resize(48)
		count.resize(48)
		for i in v.size():
			if v[i].y < hip and low[piece[i]] < high * 0.2:
				var b := int(v[i].y / hip * 23.99) + (24 if v[i].x > 0.0 else 0)
				sum[b] += v[i].z
				count[b] += 1.0
		for b in 48:
			sum[b] = sum[b] / count[b] if count[b] > 0.0 else 0.0
		for i in v.size():
			var t := hip - v[i].y
			var wide: bool = from[piece[i]] < -0.1 and to[piece[i]] > 0.1
			# Hands and bags keep hanging straight.
			if t <= -0.1 or (not wide and low[piece[i]] > high * 0.2):
				v[i].y -= hip
				continue
			if t > 0.0:
				if low[piece[i]] > high * 0.2:
					t = minf(t, 0.02)      # the hem of a shirt, or a skirt, which gets a new lap below
					if low[piece[i]] < high * 0.42:
						skirt = arr[Mesh.ARRAY_TEX_UV][i]
				else:
					var side := 24 if v[i].x > 0.0 else 0
					var y := clampf(v[i].y / hip * 24.0 - 0.5, 3.0, 22.0)
					v[i].z -= lerpf(sum[side + int(y)], sum[side + int(y) + 1], y - int(y)) * smoothstep(0.0, 0.15, t)
			var f := clampf((t + 0.1) / ds, 0.0, N + 0.99)
			var c := at[int(f)].lerp(at[int(f) + 1], f - int(f))
			var a := lerpf(turn[int(f)], turn[int(f) + 1], f - int(f))
			v[i] = Vector3(v[i].x, c.x - v[i].z * sin(a), c.y + v[i].z * cos(a))
			n[i] = Vector3(n[i].x, n[i].y * cos(a) - n[i].z * sin(a), n[i].y * sin(a) + n[i].z * cos(a))
		var clean := []
		clean.resize(Mesh.ARRAY_MAX)
		clean[Mesh.ARRAY_VERTEX] = v
		clean[Mesh.ARRAY_NORMAL] = n
		clean[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
		clean[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		if skirt.x >= 0.0:
			_lap(clean, skirt, knee + 0.05)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean)
	_seated[look] = out
	return out
