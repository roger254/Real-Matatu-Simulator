@tool
extends EditorScenePostImport
## Runs when Godot imports the vehicle and people models. The importer judges their simplified versions
## too strictly because of the many hard edges, so far-off cars were drawn in full. This tells it to use
## them at distances where the difference is hard to see. The simplified trim also loses its lamps and
## plates, so their outer faces are put back.

## Cells of the trim picture to keep: lamps, tail lamps, indicators, grille and plates.
const KEEP: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(3, 2), Vector2i(0, 3), Vector2i(1, 3)]


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh as ArrayMesh
		var surfaces: Array = m.get("_surfaces")
		for n in surfaces.size():
			var s: Dictionary = surfaces[n]
			if not s.has("lods"):
				continue
			var slot := m.surface_get_material(n).resource_name if m.surface_get_material(n) else ""
			var trim := slot.begins_with("trim2")
			var rate := 0.0125 if trim else 0.008 if slot.begins_with("paint") else 0.0018
			var arrays := m.surface_get_arrays(n)
			var faces := _outer_faces(arrays) if trim else PackedInt32Array()
			var wide: int = 2 if s.vertex_count <= 65536 else 4
			var full: int = s.index_count
			var lods: Array = s.lods
			var last: int = lods[-1].size() / wide / 3
			if last > 800 and (trim or slot.begins_with("paint")):
				var far := _far(arrays, trim)
				if far.size() / 3 < last * 0.75:
					var bytes := PackedByteArray()
					bytes.resize(far.size() * wide)
					for k in far.size():
						if wide == 2:
							bytes.encode_u16(k * 2, far[k])
						else:
							bytes.encode_u32(k * 4, far[k])
					lods.append_array([INF, bytes])
			for i in range(0, lods.size(), 2):
				var share: float = lods[i + 1].size() / float(wide) / full
				lods[i] = minf(lods[i], rate / pow(share, 1.2 if trim else 2.0))
				var data: PackedByteArray = lods[i + 1]
				var at := data.size()
				data.resize(at + faces.size() * wide)
				for k in faces.size():
					if wide == 2:
						data.encode_u16(at + k * 2, faces[k])
					else:
						data.encode_u32(at + k * 4, faces[k])
				lods[i + 1] = data
		m.set("_surfaces", surfaces)
		# The importer's shadow copy keeps the old list of simplified versions. The renderer picks the same number
		# from both lists, so a shorter one is read past its end. Cast shadows from the model itself instead.
		m.shadow_mesh = null
	return scene


## A rough version for the far distance: corners closer than a hand-width or two become one.
func _far(a: Array, trim: bool) -> PackedInt32Array:
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var first := {}
	var seen := {}
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var tri: Array[int] = []
		for k in 3:
			var v := index[t + k]
			# Keep sides apart, so that the shading stays crisp, and never mix two colours of the trim picture.
			var n := normal[v]
			var way := n.abs().max_axis_index()
			var key := [Vector3i((at[v] / 0.24).round()), way, n[way] > 0.0, Vector2i(uv[v] * 4.0) if trim else Vector2i.ZERO]
			if not first.has(key):
				first[key] = v
			tri.append(first[key])
		if tri[0] == tri[1] or tri[1] == tri[2] or tri[0] == tri[2] or seen.has(tri):
			continue
		seen[tri] = true
		out.append_array(tri)
	return out


## The larger faces of the kept parts that look forward or back.
func _outer_faces(a: Array) -> PackedInt32Array:
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var p := index[t]
		var q := index[t + 1]
		var r := index[t + 2]
		var mid := (uv[p] + uv[q] + uv[r]) / 3.0
		var side := (at[q] - at[p]).cross(at[r] - at[p]) * 0.5
		if Vector2i(mid * 4.0) in KEEP and side.length() > 0.0003 and absf(side.normalized().z) > 0.5:
			out.append_array([p, q, r])
	return out
