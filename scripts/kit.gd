class_name Kit
extends RefCounted
## Collects textured geometry, one surface per material, so a stretch of street is a handful of draw calls.

var _st := {}


func _tool(m: Material) -> SurfaceTool:
	if not _st.has(m):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[m] = s
	return _st[m]


func _v(s: SurfaceTool, p: Vector3, uv: Vector2, n: Vector3, c: Color) -> void:
	s.set_color(c)
	s.set_normal(n)
	s.set_uv(uv)
	s.add_vertex(p)


func tri(m: Material, p: Array, uv: Array, n: Vector3, cols: Array) -> void:
	var s := _tool(m)
	var o := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		o = [0, 2, 1]
	for i: int in o:
		_v(s, p[i], uv[i], n, cols[i])


## a-b is the bottom (or near) edge, d-c the top; uv.position belongs to a, uv.end to c.
func quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv: Rect2, col := Color.WHITE, col2 := Color(0, 0, 0, 0)) -> void:
	var cb := col if col2.a == 0.0 else col2
	var ua := uv.position
	var uc := uv.end
	tri(m, [a, b, c], [ua, Vector2(uc.x, ua.y), uc], n, [col, cb, cb])
	tri(m, [a, c, d], [ua, uc, Vector2(ua.x, uc.y)], n, [col, cb, col])


## Box with textures laid at `scale` repeats per metre.
func box(m: Material, center: Vector3, size: Vector3, basis := Basis.IDENTITY, scale := 0.5, col := Color.WHITE, skip_bottom := true) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn: float in [-1.0, 1.0]:
			if skip_bottom and axis == 1 and sgn < 0.0:
				continue
			var n := Vector3.ZERO
			n[axis] = sgn
			var ui := 2 if axis == 0 else 0
			var vi := 2 if axis == 1 else 1
			var u := Vector3.ZERO
			u[ui] = h[ui]
			var w := Vector3.ZERO
			w[vi] = h[vi]
			var o := center + basis * (n * h)
			var r := Rect2(0, 0, size[ui] * scale, -size[vi] * scale)
			quad(m, o + basis * (-u - w), o + basis * (u - w), o + basis * (u + w), o + basis * (-u + w), basis * n, r, col)


func cyl(m: Material, a: Vector3, b: Vector3, r0: float, r1: float, sides := 8, col := Color.WHITE, scale := 0.5, cap := true) -> void:
	var s := _tool(m)
	var t := (b - a).normalized()
	var u := t.cross(Vector3.FORWARD if absf(t.y) > 0.9 else Vector3.UP).normalized()
	var w := t.cross(u)
	var len_uv := a.distance_to(b) * scale
	var c := ceilf(TAU * r0 * scale) / sides
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var n0 := u * cos(a0) + w * sin(a0)
		var n1 := u * cos(a1) + w * sin(a1)
		var p: Array[Vector3] = [a + n0 * r0, a + n1 * r0, b + n1 * r1, b + n0 * r1]
		var nn: Array[Vector3] = [n0, n1, n1, n0]
		var uv: Array[Vector2] = [Vector2(i * c, 0), Vector2((i + 1) * c, 0), Vector2((i + 1) * c, -len_uv), Vector2(i * c, -len_uv)]
		var order := [0, 1, 2, 0, 2, 3]
		if (p[1] - p[0]).cross(p[2] - p[0]).dot(n0 + n1) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for k: int in order:
			_v(s, p[k], uv[k], nn[k], col)
		if cap and r1 > 0.03:
			tri(m, [b, p[3], p[2]], [Vector2.ZERO, Vector2(cos(a0), sin(a0)) * r1 * scale, Vector2(cos(a1), sin(a1)) * r1 * scale], t, [col, col, col])


## Upright crossed pictures of a tree or bush, lit from above so they shade softly.
func plant(m: Material, p: Vector3, size: float, yaw: float, col := Color.WHITE, planes := 2) -> void:
	for i in planes:
		var a := yaw + PI * i / planes
		var u := Vector3(cos(a), 0, sin(a)) * size * 0.5
		var up := Vector3(0, size, 0)
		# Both faces are drawn with the same upward normal, so neither side of the picture turns black.
		var c: Array[Vector3] = [p - u, p + u, p + u + up, p - u + up]
		var uv: Array[Vector2] = [Vector2(0, 0.995), Vector2(1, 0.995), Vector2(1, 0.005), Vector2(0, 0.005)]
		for j: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
			_v(_tool(m), c[j], uv[j], Vector3.UP, col)


func node(shadow := true) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for m: Material in _st:
		var s: SurfaceTool = _st[m]
		s.index()
		if m is StandardMaterial3D and m.normal_texture:     # weak phones switch the relief off, but it may come back
			s.generate_tangents()
		s.set_material(m)
		s.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
