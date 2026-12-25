class_name Cockpit
extends Node3D
## The driver's place: dashboard, wheel, seats, what hangs from the mirror and what nods on the dashboard.
## Built round the driver's eye, so it fits any car. A child of the Player, which faces -Z and has the driver on the right.

const SKIN := {      # option -> [pattern, three colours, roughness]
	"stock": [0, "5a1c1f", "5a1c1f", "5a1c1f", 0.85], "leopard": [1, "c08a43", "23160c", "8a5522", 0.95], "tartan": [2, "8c1418", "15301d", "e8d9a0", 0.95],
	"beads": [3, "b3161a", "f1efe6", "1b57a8", 0.5], "quilt": [4, "17181b", "c9a24a", "17181b", 0.45], "velvet": [4, "5b1470", "e0b84c", "5b1470", 0.8], "fur": [5, "e9e4d8", "e9e4d8", "e9e4d8", 1.0],
	"wood": [6, "4a2510", "8a5426", "8a5426", 0.35], "plain": [0, "26272a", "26272a", "26272a", 0.8], "red": [5, "b0141c", "b0141c", "b0141c", 1.0], "chrome": [0, "d4d6d9", "d4d6d9", "d4d6d9", 0.2], "white": [5, "f0eee8", "f0eee8", "f0eee8", 1.0],
	"kitenge": [7, "123a7a", "f2a81d", "d2371f", 0.9], "neon": [4, "121317", "19f0d8", "121317", 0.5],
}
const PULL := 38.0           # how quickly things swing
const DRAG := 1.1

static var _skins := {}

var eye := Vector3.ZERO
var _p: Player
var _wheel: Node3D
var _needle: Node3D
var _hang: Node3D
var _toys: Array[Node3D] = []
var _swing := Vector2.ZERO        # sideways, forwards
var _swing_v := Vector2.ZERO
var _last := 0.0
var _nod := 0.0


static func skin(id: String) -> ShaderMaterial:
	if not _skins.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/career/cover.gdshader")
		m.resource_name = "cover_" + id
		var s: Array = SKIN[id]
		m.set_shader_parameter("pattern", s[0])
		for i in 3:
			m.set_shader_parameter(["one", "two", "three"][i], Color(s[i + 1]))
		m.set_shader_parameter("rough", s[4])
		_skins[id] = m
	return _skins[id]


## Where the driver's eyes are in a car.
static func eye_of(info: Dictionary) -> Vector3:
	var high := CarLook.top(info.model, 0.0, 0.0)
	var z: float = info.axles[0] + (0.55 if info.kind == "psv" else 1.25)
	return Vector3(info.width * 0.21, minf(high - 0.33, 1.9), z)


func build(p: Player, info: Dictionary, f: Dictionary, paint: Color) -> void:
	_p = p
	_last = p.speed
	eye = eye_of(info)
	var k := Kit.new()
	var hard := Mats.plain("pit_hard", 0.75)
	var metal := Mats.plain("part_chrome", 0.16, 0.95)
	var w: float = info.width * 0.5 - 0.05
	var dark := Color("1d1e21")
	var trim := Color("35373b")
	var cloth := skin(f.covers)
	var board := skin(f.board) if f.board != "stock" else null
	var y0 := eye.y - 0.36              # top of the dashboard
	var z0 := eye.z - 0.62              # its near edge
	var z1 := eye.z - 1.12              # foot of the windscreen
	var lid := eye.y + 0.3
	var none := Rect2(0, 0, 0, 0)
	# Dashboard: a top that falls away to the glass, a rounded lip and a face.
	k.quad(board if board and f.board == "fur" else hard, Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y0 - 0.03, z1 - 0.1), Vector3(-w, y0 - 0.03, z1 - 0.1), Vector3.UP, none, dark)
	k.cyl(hard, Vector3(-w, y0 - 0.02, z0), Vector3(w, y0 - 0.02, z0), 0.02, 0.02, 10, dark, 0.5, false)
	k.quad(board if board else hard, Vector3(-w, y0 - 0.17, z0 + 0.03), Vector3(w, y0 - 0.17, z0 + 0.03), Vector3(w, y0 - 0.02, z0 + 0.018), Vector3(-w, y0 - 0.02, z0 + 0.018), Vector3.BACK, none, trim)
	k.quad(hard, Vector3(-w, y0 - 0.6, z0 - 0.1), Vector3(w, y0 - 0.6, z0 - 0.1), Vector3(w, y0 - 0.17, z0 + 0.03), Vector3(-w, y0 - 0.17, z0 + 0.03), Vector3.BACK, none, dark)
	# Radio, vents and a glove box.
	k.box(hard, Vector3(0, y0 - 0.1, z0 + 0.03), Vector3(0.2, 0.075, 0.03), Basis.IDENTITY, 0.5, Color("0c0d0f"), false)
	k.box(CarLook.light(Color("ff9a3d"), 1.0), Vector3(-0.015, y0 - 0.095, z0 + 0.047), Vector3(0.1, 0.022, 0.002), Basis.IDENTITY, 0.5, Color.WHITE, false)
	for sg: float in [-1.0, 1.0]:
		k.cyl(metal, Vector3(sg * 0.082, y0 - 0.1, z0 + 0.04), Vector3(sg * 0.082, y0 - 0.1, z0 + 0.062), 0.013, 0.011, 10, Color("bfc2c6"))
		for i in 4:
			k.box(hard, Vector3(sg * 0.19, y0 - 0.065 - i * 0.02, z0 + 0.03), Vector3(0.11, 0.008, 0.02), Basis(Vector3.RIGHT, 0.5), 0.5, Color("0c0d0f"), false)
	k.box(hard, Vector3(-w * 0.62, y0 - 0.25, z0 + 0.012), Vector3(0.36, 0.13, 0.02), Basis(Vector3.RIGHT, -0.28), 0.5, Color("2a2b2f"), false)
	# Dials behind the wheel.
	var dial := Vector3(eye.x, y0 + 0.012, z0 - 0.03)
	k.box(hard, dial + Vector3(0, 0.02, -0.05), Vector3(0.34, 0.13, 0.12), Basis(Vector3.RIGHT, -0.35), 0.5, dark, false)
	for sg: float in [-1.0, 1.0]:
		var c := dial + Vector3(sg * 0.075, 0.034, 0.014)
		var tilt := Basis(Vector3.RIGHT, -0.35)
		k.cyl(hard, c, c + tilt * Vector3(0, 0, 0.004), 0.058, 0.058, 22, Color("08090a"))
		for i in 9:
			var a := lerpf(-2.2, 2.2, i / 8.0)
			k.box(CarLook.light(Color("dfe6ee"), 0.8), c + tilt * Vector3(sin(a) * 0.047, cos(a) * 0.047, 0.006), Vector3(0.003, 0.012, 0.001), tilt * Basis(Vector3.BACK, -a), 0.5, Color.WHITE, false)
	# Pillars, the edge of the roof, doors.
	for sg: float in [-1.0, 1.0]:
		CarLook._bar(k, hard, Vector3(sg * w, y0 - 0.04, z1), Vector3(sg * (w - 0.1), lid, eye.z - 0.42), 0.05, 0.075, trim)
		CarLook._bar(k, hard, Vector3(sg * (w - 0.1), lid, eye.z - 0.42), Vector3(sg * (w - 0.1), lid, eye.z + 1.2), 0.06, 0.05, trim)
		k.box(hard, Vector3(sg * w, y0 - 0.35, eye.z + 0.1), Vector3(0.05, 0.62, 2.4), Basis.IDENTITY, 0.5, trim, false)
		k.box(cloth, Vector3(sg * (w - 0.03), y0 - 0.26, eye.z + 0.05), Vector3(0.02, 0.26, 0.9), Basis.IDENTITY, 0.5, Color.WHITE, false)
		k.box(hard, Vector3(sg * (w - 0.03), (y0 + lid) * 0.5, eye.z + 0.42), Vector3(0.05, lid - y0, 0.1), Basis.IDENTITY, 0.5, trim, false)
	CarLook._bar(k, hard, Vector3(-w + 0.1, lid, eye.z - 0.42), Vector3(w - 0.1, lid, eye.z - 0.42), 0.05, 0.09, trim)
	k.quad(hard, Vector3(-w, lid + 0.02, eye.z - 0.42), Vector3(w, lid + 0.02, eye.z - 0.42), Vector3(w, lid + 0.02, eye.z + 1.3), Vector3(-w, lid + 0.02, eye.z + 1.3), Vector3.DOWN, none, Color("a8a398"))
	k.box(hard, Vector3(0, y0 - 0.86, eye.z), Vector3(w * 2.0, 0.04, 2.6), Basis.IDENTITY, 0.5, Color("232326"), false)
	if info.kind != "psv":
		# The bonnet of the car, seen over the dashboard.
		var a := Vector3(-w + 0.02, y0 - 0.06, z1 - 0.16)
		k.quad(Mats.plain("pit_paint", 0.3, 0.1), a, Vector3(-a.x, a.y, a.z), Vector3(-a.x * 0.9, a.y - 0.12, info.axles[0] - 0.55), Vector3(a.x * 0.9, a.y - 0.12, info.axles[0] - 0.55), Vector3.UP, none, paint)
	# Seats.
	for sg: float in [-1.0, 1.0]:
		var s := Vector3(sg * eye.x, eye.y - 0.82, eye.z + 0.12)
		k.box(cloth, s, Vector3(0.46, 0.16, 0.5), Basis.IDENTITY, 0.5, Color.WHITE, false)
		for e: float in [-1.0, 1.0]:
			k.cyl(cloth, s + Vector3(e * 0.21, 0.07, -0.25), s + Vector3(e * 0.21, 0.07, 0.25), 0.045, 0.045, 10, Color.WHITE)
		k.box(cloth, s + Vector3(0, 0.36, 0.28), Vector3(0.44, 0.6, 0.12), Basis(Vector3.RIGHT, 0.16), 0.5, Color.WHITE, false)
		k.box(cloth, s + Vector3(0, 0.74, 0.35), Vector3(0.25, 0.15, 0.09), Basis(Vector3.RIGHT, 0.16), 0.5, Color.WHITE, false)
	# Mirror.
	var glass := Vector3(0.02, eye.y + 0.2, eye.z - 0.52)
	k.cyl(hard, glass, Vector3(0.02, lid, eye.z - 0.47), 0.009, 0.009, 8, dark)
	k.box(hard, glass, Vector3(0.23, 0.065, 0.03), Basis(Vector3.UP, 0.2), 0.5, dark, false)
	k.box(metal, glass + Vector3(0.003, 0, 0.016), Vector3(0.215, 0.052, 0.003), Basis(Vector3.UP, 0.2), 0.5, Color("9fb0bd"), false)
	if f.cabin_glow != "none":
		var lit := CarLook.light(CarLook.GLOW[f.cabin_glow], 1.3)
		k.box(lit, Vector3(0, y0 - 0.185, z0 + 0.034), Vector3(w * 1.9, 0.012, 0.012), Basis.IDENTITY, 0.5, Color.WHITE, false)
		for sg: float in [-1.0, 1.0]:
			k.box(lit, Vector3(sg * (w - 0.13), lid - 0.02, eye.z + 0.3), Vector3(0.014, 0.014, 1.4), Basis.IDENTITY, 0.5, Color.WHITE, false)
	add_child(k.node(false))
	_steering(f)
	_needle = Node3D.new()
	_needle.position = dial + Vector3(-0.075, 0.034, 0.014) + Basis(Vector3.RIGHT, -0.35) * Vector3(0, 0, 0.009)
	_needle.rotation.x = -0.35
	var n := Kit.new()
	n.box(CarLook.light(Color("ff3b1f"), 1.0), Vector3(0, 0.018, 0), Vector3(0.004, 0.05, 0.001), Basis.IDENTITY, 0.5, Color.WHITE, false)
	_needle.add_child(n.node(false))
	add_child(_needle)
	_hang = Node3D.new()
	_hang.position = glass - Vector3(0, 0.03, 0)
	add_child(_hang)
	if f.mirror != "none":
		_hang.add_child(charm(f.mirror))
	if f.toy != "none":
		for spot: Vector3 in ([Vector3(-0.12, y0 - 0.005, z0 - 0.16)] if f.toy != "herd" else [Vector3(-0.3, y0 - 0.005, z0 - 0.16), Vector3(-0.16, y0 - 0.005, z0 - 0.2), Vector3(-0.03, y0 - 0.005, z0 - 0.15)]):
			_toy(f.toy, spot)


func _steering(f: Dictionary) -> void:
	var post := Node3D.new()
	post.position = Vector3(eye.x, eye.y - 0.42, eye.z - 0.44)
	post.rotation.x = -0.75
	add_child(post)
	_wheel = Node3D.new()
	post.add_child(_wheel)
	var k := Kit.new()
	var grip := skin("plain" if f.grip_cover == "stock" else f.grip_cover)
	var hard := Mats.plain("pit_hard", 0.75)
	var fat := 0.022 if SKIN["plain" if f.grip_cover == "stock" else f.grip_cover][0] == 5 else 0.014
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		k.cyl(grip, Vector3(sin(a), cos(a), 0) * 0.185, Vector3(sin(b), cos(b), 0) * 0.185, fat, fat, 8, Color.WHITE, 0.5, false)
	for a: float in [PI, 1.35, -1.35]:
		CarLook._bar(k, hard, Vector3(sin(a), cos(a), -0.1) * 0.04, Vector3(sin(a) * 0.178, cos(a) * 0.178, 0), 0.012, 0.03, Color("2a2b2f"))
	k.cyl(hard, Vector3(0, 0, -0.03), Vector3(0, 0, 0.012), 0.052, 0.046, 18, Color("1d1e21"))
	k.cyl(Mats.plain("part_chrome", 0.16, 0.95), Vector3(0, 0, 0.012), Vector3(0, 0, 0.015), 0.02, 0.018, 14, Color("c9ccd0"))
	k.cyl(hard, Vector3(0, 0, -0.03), Vector3(0, 0, -0.3), 0.03, 0.035, 10, Color("1d1e21"))
	_wheel.add_child(k.node(false))


static func _ball(k: Kit, m: Material, at: Vector3, size: Vector3, col: Color, rows := 6, sides := 10) -> void:
	for i in rows:
		var a := PI * i / rows - PI * 0.5
		var b := PI * (i + 1) / rows - PI * 0.5
		for j in sides:
			var u0 := Vector3(cos(TAU * j / sides), 0, sin(TAU * j / sides))
			var u1 := Vector3(cos(TAU * (j + 1) / sides), 0, sin(TAU * (j + 1) / sides))
			var n: Array[Vector3] = [u0 * cos(a) + Vector3.UP * sin(a), u1 * cos(a) + Vector3.UP * sin(a), u1 * cos(b) + Vector3.UP * sin(b), u0 * cos(b) + Vector3.UP * sin(b)]
			for q: int in [0, 1, 2, 0, 2, 3]:
				k._v(k._tool(m), at + n[q] * size, Vector2.ZERO, n[q], col)


## What hangs from the mirror. The string starts at the origin.
static func charm(id: String) -> Node3D:
	var k := Kit.new()
	var m := Mats.plain("part_gloss", 0.3, 0.1)
	var soft := Mats.plain("part_cloth", 0.9)
	var long := 0.09
	k.cyl(soft, Vector3.ZERO, Vector3(0, -long, 0), 0.0016, 0.0016, 5, Color("d8d2c0"), 0.5, false)
	match id:
		"dice":
			for sg: float in [-1.0, 1.0]:
				var c := Vector3(sg * 0.022, -long - 0.03 - sg * 0.012, sg * 0.008)
				var b := Basis.from_euler(Vector3(0.4, sg * 0.6, 0.3 * sg))
				k.cyl(soft, Vector3(0, -long, 0), c, 0.0014, 0.0014, 5, Color("d8d2c0"), 0.5, false)
				k.box(soft, c, Vector3.ONE * 0.042, b, 0.5, Color("c5161d"), false)
				for axis in 3:
					for e: float in [-1.0, 1.0]:
						for d: float in ([-0.011, 0.011] if axis != 1 else [0.0]):
							var at := Vector3(d, d, d)
							at[axis] = e * 0.0212
							var size := Vector3.ONE * 0.008
							size[axis] = 0.001
							k.box(soft, c + b * at, size, b, 0.5, Color("f4f1ea"), false)
		"ball":
			_ball(k, m, Vector3(0, -long - 0.03, 0), Vector3.ONE * 0.032, Color("f0efe9"), 8, 12)
			for i in 12:
				var up := 1.0 - 2.0 * (i + 0.5) / 12.0
				var a := i * 2.399
				var n := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
				k.cyl(m, Vector3(0, -long - 0.03, 0) + n * 0.029, Vector3(0, -long - 0.03, 0) + n * 0.0327, 0.011, 0.0101, 5, Color("16171a"))
		"beads":
			for j in 2:
				for i in 22:
					var a := PI * i / 21.0
					var wide := 0.026 + j * 0.012
					var c := Vector3(cos(a) * wide, -0.012 - sin(a) * (0.1 + j * 0.045), j * 0.006)
					_ball(k, m, c, Vector3.ONE * 0.0058, [Color("b3161a"), Color("f1efe6"), Color("1b57a8"), Color("eab308")][(i / 2 + j) % 4], 4, 6)
		"mirrorball":
			var shine := Mats.plain("part_chrome", 0.16, 0.95)
			for i in 9:
				var a := PI * (i + 0.5) / 9.0
				var count := maxi(4, int(18 * sin(a)))
				for j in count:
					var b := TAU * j / count
					var n := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
					k.box(shine, Vector3(0, -long - 0.036, 0) + n * 0.036, Vector3(0.0115, 0.0115, 0.004), Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT), 0.5, Color("e6ecf2") if (i + j) % 3 else Color("8fb7e6"), false)
		"tree":
			var g := Color("158a3c")
			for i in 3:
				var y := -long - 0.012 - i * 0.022
				k.cyl(soft, Vector3(0, y - 0.03, 0), Vector3(0, y, 0), 0.024 + i * 0.006, 0.004, 3, g)
			k.box(soft, Vector3(0, -long - 0.095, 0), Vector3(0.012, 0.02, 0.004), Basis.IDENTITY, 0.5, Color("6b4423"), false)
		"shoes":
			for sg: float in [-1.0, 1.0]:
				var c := Vector3(sg * 0.02, -long - 0.03 + sg * 0.01, 0)
				k.cyl(soft, Vector3(0, -long, 0), c + Vector3(0, 0.02, 0.012), 0.0012, 0.0012, 5, Color("f4f1ea"), 0.5, false)
				k.box(soft, c - Vector3(0, 0.016, 0), Vector3(0.02, 0.007, 0.062), Basis.IDENTITY, 0.5, Color("f4f1ea"), false)
				_ball(k, soft, c + Vector3(0, -0.006, -0.012), Vector3(0.0095, 0.012, 0.022), Color("d9590c"), 5, 8)
				k.cyl(soft, c + Vector3(0, -0.01, 0.017), c + Vector3(0, 0.018, 0.017), 0.011, 0.0125, 10, Color("d9590c"), 0.5, false)
	return k.node(false)


## Something on the dashboard. Its head is its own node, so it can nod.
func _toy(id: String, at: Vector3) -> void:
	var k := Kit.new()
	var h := Kit.new()
	var m := Mats.plain("part_gloss", 0.3, 0.1)
	var root := Node3D.new()
	root.position = at
	root.rotation.y = 0.5
	var head := Node3D.new()
	match id:
		"dog":
			var c := Color("9a6a3c")
			_ball(k, m, Vector3(0, 0.026, 0.016), Vector3(0.02, 0.022, 0.034), c)
			for sg: float in [-1.0, 1.0]:
				_ball(k, m, Vector3(sg * 0.014, 0.008, -0.022), Vector3(0.007, 0.008, 0.016), c, 4, 6)
				_ball(h, m, Vector3(sg * 0.021, 0.006, 0.004), Vector3(0.005, 0.016, 0.01), Color("4d2f17"), 4, 6)
				_ball(h, m, Vector3(sg * 0.008, 0.014, -0.018), Vector3.ONE * 0.003, Color("0c0c0c"), 4, 6)
			_ball(h, m, Vector3(0, 0.01, 0), Vector3(0.019, 0.018, 0.02), c)
			_ball(h, m, Vector3(0, 0.003, -0.02), Vector3(0.01, 0.008, 0.012), Color("e2c9a4"), 5, 8)
			_ball(h, m, Vector3(0, 0.007, -0.031), Vector3.ONE * 0.004, Color("0c0c0c"), 4, 6)
			head.position = Vector3(0, 0.05, -0.012)
		"herd", "giraffe":
			var c := Color("dba544")
			for x: float in [-0.009, 0.009]:
				for z: float in [-0.018, 0.018]:
					k.cyl(m, Vector3(x, 0, z), Vector3(x, 0.034, z), 0.0032, 0.004, 6, c)
			_ball(k, m, Vector3(0, 0.042, 0), Vector3(0.013, 0.013, 0.028), c)
			h.cyl(m, Vector3(0, -0.004, 0.002), Vector3(0, 0.05, -0.012), 0.0075, 0.005, 8, c)
			_ball(h, m, Vector3(0, 0.055, -0.02), Vector3(0.007, 0.007, 0.015), c, 5, 8)
			for sg: float in [-1.0, 1.0]:
				h.cyl(m, Vector3(sg * 0.004, 0.06, -0.012), Vector3(sg * 0.004, 0.07, -0.011), 0.0014, 0.002, 5, Color("5c3513"))
			for i in 7:
				_ball(k, m, Vector3((0.0118 if i % 2 else -0.0118), 0.038 + (i % 3) * 0.005, -0.02 + i * 0.006), Vector3(0.003, 0.004, 0.004), Color("7a441b"), 4, 6)
			head.position = Vector3(0, 0.046, -0.022)
		"rhino":
			var c := Color("7d8287")
			for x: float in [-0.014, 0.014]:
				for z: float in [-0.02, 0.022]:
					k.cyl(m, Vector3(x, 0, z), Vector3(x, 0.02, z), 0.007, 0.007, 8, c)
			_ball(k, m, Vector3(0, 0.03, 0.002), Vector3(0.022, 0.02, 0.038), c)
			_ball(h, m, Vector3(0, 0, -0.012), Vector3(0.013, 0.013, 0.022), c)
			h.cyl(m, Vector3(0, 0.008, -0.03), Vector3(0, 0.03, -0.036), 0.005, 0.001, 8, Color("e4ded0"))
			h.cyl(m, Vector3(0, 0.01, -0.02), Vector3(0, 0.02, -0.022), 0.004, 0.001, 8, Color("e4ded0"))
			head.position = Vector3(0, 0.032, -0.036)
		"flowers":
			k.cyl(m, Vector3.ZERO, Vector3(0, 0.03, 0), 0.014, 0.019, 12, Color("b4552d"))
			for i in 7:
				var a := i * 2.399
				var t := Vector3(cos(a) * 0.022, 0.03 + 0.012 * (i % 3), sin(a) * 0.022)
				h.cyl(m, Vector3.ZERO, t, 0.0015, 0.0015, 5, Color("2f7d32"), 0.5, false)
				_ball(h, m, t, Vector3(0.011, 0.008, 0.011), [Color("d23b86"), Color("eab308"), Color("f0efe9")][i % 3], 4, 7)
			head.position = Vector3(0, 0.03, 0)
	root.add_child(k.node(false))
	head.add_child(h.node(false))
	root.add_child(head)
	add_child(root)
	_toys.append(head)


func _process(dt: float) -> void:
	if not visible or _p == null or dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	position.y = _p._body.position.y * 0.6
	rotation = Vector3(_p._body.rotation.x * 0.6, 0, _p._body.rotation.z * 0.6)
	var pull := Vector2(_p.side_force * -signf(_p.steer), clampf((_p.speed - _last) / dt, -9.0, 5.0))
	_last = _p.speed
	pull += Vector2(_p._hop_v * 1.5, _p._hop_v * 2.0)
	_swing_v += (pull * 2.6 - _swing * PULL - _swing_v * DRAG) * dt
	_swing = (_swing + _swing_v * dt).limit_length(1.0)
	_hang.rotation = Vector3(-_swing.y, 0, _swing.x)
	_nod = lerpf(_nod, _swing.length(), dt * 3.0)
	for i in _toys.size():
		_toys[i].rotation = Vector3(sin(Time.get_ticks_msec() * 0.009 + i) * minf(0.04 + _nod * 0.8, 0.4) - _swing.y * 0.3, 0, _swing.x * 0.4)
	_wheel.rotation.z = -_p.steer * 1.9
	_needle.rotation.z = lerpf(2.2, -2.2, clampf(_p.kmh() / 160.0, 0.0, 1.0))


## The driver's view of the road.
func look_out(cam: Camera3D, rise: float) -> void:
	cam.global_transform = _p.global_transform * Transform3D(Basis.looking_at(Vector3(-0.05, -0.12 + rise * 0.3, -1.0)), eye + Vector3(0, _p._body.position.y, 0))


## Across the front seats, for the workshop.
func look_across(cam: Camera3D, turn: float, tilt: float) -> void:
	var way := Vector3(-0.16, -0.5 + tilt * 0.2, -1.0).rotated(Vector3.UP, clampf(turn, -0.7, 0.7))
	cam.global_transform = _p.global_transform * Transform3D(Basis.looking_at(way), eye + Vector3(-0.1, 0.14, 0.72))
