class_name MeshKit
extends RefCounted
## Builds flat-shaded, vertex-coloured meshes in code. One mesh = one draw call.

static var _mat: StandardMaterial3D

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
	return _mat


func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	# Godot front faces are clockwise, so flip when the cross product agrees with the normal.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	_v.append_array([a, b, c])
	_n.append_array([n, n, n])
	_c.append_array([col, col, col])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	tri(a, b, c, n, col)
	tri(a, c, d, n, col)


func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, top := Color(0, 0, 0, 0)) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var w := Vector3.ZERO
			w[(axis + 2) % 3] = h[(axis + 2) % 3]
			var o := Vector3.ZERO
			o[axis] = sgn * h[axis]
			var face_col := top if (axis == 1 and sgn > 0.0 and top.a > 0.0) else col
			quad(center + basis * (o - u - w), center + basis * (o + u - w),
				center + basis * (o + u + w), center + basis * (o - u + w), basis * n, face_col)


## Upright (or `basis`-rotated) cone or cylinder with its base at `base`.
func cone(base: Vector3, r0: float, r1: float, height: float, col: Color, sides := 8, basis := Basis.IDENTITY) -> void:
	var up := Vector3(0, height, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		var slope := (r0 - r1) / maxf(height, 0.01)
		var n := basis * ((p0 + p1).normalized() + Vector3.UP * slope).normalized()
		quad(base + basis * (p0 * r0), base + basis * (p1 * r0),
			base + basis * (p1 * r1 + up), base + basis * (p0 * r1 + up), n, col)
		if r1 > 0.0:
			tri(base + basis * up, base + basis * (p0 * r1 + up), base + basis * (p1 * r1 + up), basis * Vector3.UP, col)
		if r0 > 0.0:
			tri(base, base + basis * (p0 * r0), base + basis * (p1 * r0), basis * Vector3.DOWN, col)


## Low-poly ball.
func ball(center: Vector3, radius: Vector3, col: Color, sides := 7, rings := 4) -> void:
	for r in rings:
		var t0 := PI * r / rings
		var t1 := PI * (r + 1) / rings
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var p := [Vector3(sin(t0) * cos(a0), cos(t0), sin(t0) * sin(a0)), Vector3(sin(t0) * cos(a1), cos(t0), sin(t0) * sin(a1)),
				Vector3(sin(t1) * cos(a1), cos(t1), sin(t1) * sin(a1)), Vector3(sin(t1) * cos(a0), cos(t1), sin(t1) * sin(a0))]
			var n: Vector3 = (p[0] + p[1] + p[2] + p[3]).normalized()
			if r > 0:
				tri(center + p[0] * radius, center + p[1] * radius, center + p[2] * radius, n, col)
			if r < rings - 1:
				tri(center + p[0] * radius, center + p[2] * radius, center + p[3] * radius, n, col)


## Extrudes a convex side profile of (z, y) points; half width runs from w_low at y_low to w_high at y_high.
func extrude(profile: PackedVector2Array, y_low: float, w_low: float, y_high: float, w_high: float, col: Color) -> void:
	var mid := Vector2.ZERO
	for p in profile:
		mid += p / profile.size()
	var wide := func(y: float) -> float: return lerpf(w_low, w_high, clampf((y - y_low) / (y_high - y_low), 0.0, 1.0))
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var n2 := (b - a).orthogonal().normalized()
		if n2.dot((a + b) * 0.5 - mid) < 0.0:
			n2 = -n2
		var wa: float = wide.call(a.y)
		var wb: float = wide.call(b.y)
		quad(Vector3(-wa, a.y, a.x), Vector3(wa, a.y, a.x), Vector3(wb, b.y, b.x), Vector3(-wb, b.y, b.x), Vector3(0, n2.y, n2.x), col)
	var tilt := (w_low - w_high) / (y_high - y_low)
	for sgn: float in [-1.0, 1.0]:
		var n := Vector3(sgn, tilt, 0).normalized()
		for i in range(1, profile.size() - 1):
			var a := profile[0]
			var b := profile[i]
			var c := profile[i + 1]
			tri(Vector3(sgn * wide.call(a.y), a.y, a.x), Vector3(sgn * wide.call(b.y), b.y, b.x), Vector3(sgn * wide.call(c.y), c.y, c.x), n, col)


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material())
	return m


func node(shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
