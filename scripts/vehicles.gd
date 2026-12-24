class_name Vehicles
extends RefCounted
## Vehicle and people models, all made from code. The front of every model points to -Z.

const GLASS := Color("22313f")
const TYRE := Color("1f2023")
const LAMP := Color("fff6d0")
const BRAKE := Color("d62f2a")
const SKIN: Array[Color] = [Color("5b3a29"), Color("7a4e35"), Color("8d5b3d"), Color("4a2f22")]
const CLOTHES: Array[Color] = [Color("e4572e"), Color("29a19c"), Color("f3a712"), Color("5b5ea6"), Color("d7263d"), Color("3f88c5"), Color("8cb369"), Color("f7f3e3")]


static func _wheels(k: MeshKit, x: float, zs: Array, r: float) -> void:
	for z: float in zs:
		for sgn: float in [-1.0, 1.0]:
			var b := Basis(Vector3.BACK, -sgn * PI / 2.0)
			k.cone(Vector3(sgn * (x - 0.22), r, z), r, r, 0.24, TYRE, 12, b)
			k.cone(Vector3(sgn * (x + 0.02), r, z), r * 0.55, r * 0.5, 0.03, Color("c9ccd1"), 8, b)


## The 14-seater. Returns the body node; labels are children of it.
static func matatu(col: Color, accent: Color, title: String, dest: String, wheels := true) -> Node3D:
	var root := Node3D.new()
	var k := MeshKit.new()
	k.extrude(PackedVector2Array([Vector2(-2.38, 0.34), Vector2(-2.46, 0.8), Vector2(-2.26, 1.12), Vector2(2.44, 1.12), Vector2(2.44, 0.34)]), 0.34, 0.9, 1.12, 0.92, col)
	k.extrude(PackedVector2Array([Vector2(-2.26, 1.12), Vector2(-1.52, 1.98), Vector2(-1.2, 2.1), Vector2(2.2, 2.1), Vector2(2.38, 1.98), Vector2(2.44, 1.12)]), 1.12, 0.92, 2.1, 0.79, col)
	var wide := func(y: float) -> float: return lerpf(0.92, 0.79, clampf((y - 1.12) / 0.98, 0.0, 1.0))
	for sgn: float in [-1.0, 1.0]:
		var n := Vector3(sgn, 0.13, 0).normalized()
		var wa: float = wide.call(1.24) + 0.012
		var wb: float = wide.call(1.84) + 0.012
		# Front door glass is a slanted panel, then three passenger windows.
		k.quad(Vector3(sgn * wa, 1.24, -1.95), Vector3(sgn * wa, 1.24, -1.0), Vector3(sgn * wb, 1.84, -1.0), Vector3(sgn * wb, 1.84, -1.46), n, GLASS)
		for z: float in [-0.88, 0.2, 1.28]:
			k.quad(Vector3(sgn * wa, 1.24, z), Vector3(sgn * wa, 1.24, z + 0.96), Vector3(sgn * wb, 1.84, z + 0.96), Vector3(sgn * wb, 1.84, z), n, GLASS)
		# The yellow line every matatu carries, with an accent swoosh under it.
		k.box(Vector3(sgn * 0.915, 1.0, 0.0), Vector3(0.03, 0.13, 4.7), Color("f7c600"))
		k.quad(Vector3(sgn * 0.925, 0.45, 2.3), Vector3(sgn * 0.925, 0.9, 2.3), Vector3(sgn * 0.925, 0.9, 0.5), Vector3(sgn * 0.925, 0.45, -0.9), Vector3(sgn, 0, 0), accent)
		k.box(Vector3(sgn * 1.04, 1.32, -1.95), Vector3(0.2, 0.26, 0.1), Color("26282d"))
		k.box(Vector3(sgn * 0.62, 0.78, -2.45), Vector3(0.36, 0.2, 0.08), LAMP)
		k.box(Vector3(sgn * 0.76, 0.86, 2.45), Vector3(0.18, 0.42, 0.08), Color("ff8a3c"))
		k.box(Vector3(sgn * 0.76, 0.6, 2.45), Vector3(0.18, 0.12, 0.08), LAMP)
	var out := Vector3(0, 0.74, -0.86).normalized()
	var lo := Vector3(0, 1.12, -2.26).lerp(Vector3(0, 1.98, -1.52), 0.1) + out * 0.015
	var hi := Vector3(0, 1.12, -2.26).lerp(Vector3(0, 1.98, -1.52), 0.93) + out * 0.015
	k.quad(lo + Vector3(-0.84, 0, 0), lo + Vector3(0.84, 0, 0), hi + Vector3(0.74, 0, 0), hi + Vector3(-0.74, 0, 0), out, GLASS)
	k.box(Vector3(0, 0.76, -2.43), Vector3(0.82, 0.14, 0.08), Color("26282d"))
	k.box(Vector3(0, 0.42, -2.42), Vector3(1.84, 0.2, 0.16), Color("33353b"))
	k.box(Vector3(0, 0.42, 2.46), Vector3(1.84, 0.2, 0.14), Color("33353b"))
	k.box(Vector3(0, 1.0, 2.44), Vector3(1.8, 0.09, 0.03), Color("f7c600"))
	k.quad(Vector3(-0.68, 1.42, 2.435), Vector3(0.68, 1.42, 2.435), Vector3(0.66, 1.9, 2.4), Vector3(-0.66, 1.9, 2.4), Vector3.BACK, GLASS)
	# Roof rack and party lights.
	for x: float in [-0.62, 0.62]:
		k.box(Vector3(x, 2.2, 0.6), Vector3(0.05, 0.05, 2.8), Color("c9ccd1"))
	for z: float in [-0.7, 0.2, 1.1, 1.95]:
		k.box(Vector3(0, 2.2, z), Vector3(1.24, 0.05, 0.05), Color("c9ccd1"))
	for i in 5:
		k.box(Vector3(-0.56 + i * 0.28, 2.17, -1.12), Vector3(0.16, 0.12, 0.1), [Color("3fd0ff"), Color("ff5bb0"), Color("ffe14a"), Color("ff5bb0"), Color("3fd0ff")][i])
	if wheels:
		_wheels(k, 0.86, [-1.5, 1.5], 0.34)
	root.add_child(k.node())
	_label(root, title, Vector3(0, 1.21, 2.47), 0.0, 46, Color.WHITE, 0.0042)
	_label(root, dest, Vector3(0, 1.66, 2.44), 0.0, 40, Color("ffe14a"), 0.004)
	_label(root, dest, Vector3(0, 0.99, -2.44), PI, 40, Color.WHITE, 0.0036)
	for sgn: float in [-1.0, 1.0]:
		_label(root, title, Vector3(sgn * 0.94, 0.68, 1.15), sgn * PI / 2.0, 52, Color.WHITE, 0.005)
	return root


static func _label(root: Node3D, text: String, p: Vector3, yaw: float, size: int, col: Color, px: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = Color(0.08, 0.08, 0.1)
	l.outline_size = 10
	l.double_sided = false
	l.position = p
	l.rotation.y = yaw
	l.visibility_range_end = 60.0
	root.add_child(l)


static func wheel() -> MeshInstance3D:
	var k := MeshKit.new()
	var b := Basis(Vector3.BACK, PI / 2.0)
	k.cone(Vector3(0.13, 0, 0), 0.34, 0.34, 0.26, TYRE, 14, b)
	for sgn: float in [-1.0, 1.0]:
		k.cone(Vector3(sgn * 0.14, 0, 0), 0.2, 0.2, 0.012, Color("d5d8dd"), 6, b)
		k.box(Vector3(sgn * 0.15, 0, 0), Vector3(0.02, 0.34, 0.07), Color("70747c"))
	return k.node()


## kind: car, lorry, boda, matatu, bus. Returns {node, length, width}.
static func traffic(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var col: Color = [Color("f2f2ee"), Color("b8bcc2"), Color("2d4a7a"), Color("a3262a"), Color("2f3136"), Color("d9b44a"), Color("4b7f6b")][rng.randi() % 7]
	var k := MeshKit.new()
	match kind:
		"matatu":
			var hues: Array[Color] = [Color("6a35b5"), Color("0f8f6e"), Color("c2272d"), Color("1b1c22")]
			var names: Array[String] = ["SIMBA", "NYOTA", "MSAFIRI", "TWENDE"]
			var i := rng.randi() % 4
			return {"node": matatu(hues[i], Color("ff9f1c"), names[i], "TOWN"), "length": 4.9, "width": 1.9}
		"lorry":
			k.box(Vector3(0, 1.45, -2.9), Vector3(2.2, 2.0, 1.7), col)
			k.box(Vector3(0, 1.85, -3.77), Vector3(1.9, 0.8, 0.05), GLASS)
			k.box(Vector3(0, 1.9, 0.9), Vector3(2.3, 2.4, 5.5), Color("d98f3c"))
			k.box(Vector3(0, 0.6, 0.6), Vector3(1.9, 0.25, 6.3), Color("2b2d31"))
			for sgn: float in [-1.0, 1.0]:
				k.box(Vector3(sgn * 0.95, 0.85, 3.68), Vector3(0.25, 0.25, 0.06), BRAKE)
				k.box(Vector3(sgn * 0.8, 0.8, -3.78), Vector3(0.35, 0.25, 0.06), LAMP)
			_wheels(k, 1.05, [-2.7, 1.6, 2.8], 0.5)
			return _wrap(k, 7.5, 2.3)
		"bus":
			k.box(Vector3(0, 1.75, 0), Vector3(2.4, 2.6, 9.0), Color("1f7a4d"))
			k.box(Vector3(0, 2.2, 0), Vector3(2.44, 0.95, 8.3), GLASS)
			k.box(Vector3(0, 2.15, -4.5), Vector3(2.2, 1.3, 0.06), GLASS)
			k.box(Vector3(0, 1.4, 0), Vector3(2.45, 0.16, 9.02), Color("f7c600"))
			for sgn: float in [-1.0, 1.0]:
				k.box(Vector3(sgn * 1.0, 0.95, 4.52), Vector3(0.25, 0.4, 0.06), BRAKE)
				k.box(Vector3(sgn * 0.9, 0.8, -4.52), Vector3(0.4, 0.25, 0.06), LAMP)
			_wheels(k, 1.15, [-3.0, 2.8], 0.5)
			return _wrap(k, 9.0, 2.4)
		"boda":
			k.box(Vector3(0, 0.75, 0.1), Vector3(0.28, 0.35, 1.2), [Color("c2272d"), Color("2d6fc1"), Color("1b1c22")][rng.randi() % 3])
			k.box(Vector3(0, 1.05, -0.6), Vector3(0.75, 0.07, 0.07), Color("2b2d31"))
			for z: float in [-0.72, 0.72]:
				k.cone(Vector3(0.07, 0.33, z), 0.33, 0.33, 0.14, TYRE, 10, Basis(Vector3.BACK, PI / 2.0))
			_figure(k, Vector3(0, 0.42, 0.1), CLOTHES[rng.randi() % CLOTHES.size()], SKIN[rng.randi() % SKIN.size()], true)
			k.box(Vector3(0, 0.95, 0.85), Vector3(0.2, 0.12, 0.05), BRAKE)
			return _wrap(k, 2.1, 0.8)
	k.box(Vector3(0, 0.62, 0), Vector3(1.7, 0.62, 4.1), col)
	k.extrude(PackedVector2Array([Vector2(-0.95, 0.92), Vector2(-0.35, 1.45), Vector2(1.2, 1.45), Vector2(1.75, 0.92)]), 0.92, 0.8, 1.45, 0.66, GLASS)
	k.box(Vector3(0, 1.46, 0.42), Vector3(1.3, 0.05, 1.5), col)
	for sgn: float in [-1.0, 1.0]:
		k.box(Vector3(sgn * 0.62, 0.7, 2.06), Vector3(0.34, 0.16, 0.05), BRAKE)
		k.box(Vector3(sgn * 0.62, 0.68, -2.06), Vector3(0.36, 0.16, 0.05), LAMP)
	_wheels(k, 0.8, [-1.3, 1.3], 0.31)
	return _wrap(k, 4.2, 1.75)


static func _wrap(k: MeshKit, length: float, width: float) -> Dictionary:
	return {"node": k.node(), "length": length, "width": width}


static func _figure(k: MeshKit, p: Vector3, shirt: Color, skin: Color, rider := false) -> void:
	if not rider:
		for sgn: float in [-1.0, 1.0]:
			k.box(p + Vector3(sgn * 0.1, 0.4, 0), Vector3(0.15, 0.8, 0.18), shirt.darkened(0.55))
	k.cone(p + Vector3(0, 0.76, 0), 0.25, 0.19, 0.62, shirt, 7)
	for sgn: float in [-1.0, 1.0]:
		k.box(p + Vector3(sgn * 0.28, 1.06, -0.05), Vector3(0.1, 0.56, 0.12), skin)
	k.ball(p + Vector3(0, 1.58, 0), Vector3(0.17, 0.2, 0.17), skin if not rider else Color("f0b429"), 7, 5)
	if not rider:
		k.ball(p + Vector3(0, 1.66, 0.03), Vector3(0.18, 0.17, 0.18), Color("1c1613"), 7, 4)


static func person(rng: RandomNumberGenerator) -> MeshInstance3D:
	var k := MeshKit.new()
	_figure(k, Vector3.ZERO, CLOTHES[rng.randi() % CLOTHES.size()], SKIN[rng.randi() % SKIN.size()])
	if rng.randf() < 0.35:
		k.box(Vector3(0.38, 0.65, 0), Vector3(0.12, 0.34, 0.3), CLOTHES[rng.randi() % CLOTHES.size()])
	var n := k.node()
	n.scale = Vector3.ONE * rng.randf_range(0.88, 1.05)
	return n
