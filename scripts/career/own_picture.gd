class_name OwnPicture
extends RefCounted
## The player's own picture on each car. The save only knows where it goes; the picture itself is a small copy in user://.

const WIDE := 640
const HIGH := 400
const PLACES := {"sides": "Both sides", "back": "The back", "all": "Sides and back"}
## Where the flat part of the side ends, below the windows.
const SILL := {"matatu": 0.98, "nyota": 1.24, "sungura": 0.80, "mzee": 0.82, "shamba": 0.92, "kifaru": 1.06, "umeme": 0.74}
## The middle and the height of the picture on the back: a window, a door, a boot or the spare wheel. It stays above the number plate.
const BACK := {"matatu": [1.56, 0.28], "nyota": [1.04, 0.38], "sungura": [0.90, 0.24], "mzee": [0.82, 0.15], "shamba": [0.89, 0.17], "kifaru": [1.10, 0.36], "umeme": [0.75, 0.17]}

static var _seen := {}       # file -> [texture, stamp]

var _of := {}                # car uid -> {place, stamp}
var _folder := ""


func _init(save_path: String) -> void:
	_folder = save_path.get_basename() + "_pictures"


func file(uid: int) -> String:
	return "%s/%d_%d.png" % [_folder, uid, _of[uid].stamp] if _of.has(uid) else ""


func has(uid: int) -> bool:
	return _of.has(uid)


func place(uid: int) -> String:
	return _of[uid].place if _of.has(uid) else ""


## What CarLook needs to draw it, or nothing.
func shown(uid: int) -> Dictionary:
	return {"file": file(uid), "place": place(uid)} if _of.has(uid) and FileAccess.file_exists(file(uid)) else {}


func move(uid: int, where: String) -> void:
	if _of.has(uid) and PLACES.has(where):
		_of[uid].place = where


## Puts a picture on a car. Returns what went wrong, or "".
func put(uid: int, address: String) -> String:
	var got := OwnFiles.picture(address)
	if got.has("error"):
		return got.error
	var image: Image = got.image
	# The middle of it, in the shape of the panel.
	var w := image.get_width()
	var h := image.get_height()
	var cut := Vector2i(w, w * HIGH / WIDE) if w * HIGH <= h * WIDE else Vector2i(h * WIDE / HIGH, h)
	image = image.get_region(Rect2i((Vector2i(w, h) - cut) / 2, cut))
	image.resize(WIDE, HIGH, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(_folder)
	var was := file(uid)
	var where := place(uid) if has(uid) else "sides"
	var stamp: int = _of[uid].stamp + 1 if has(uid) else 1
	var name := "%s/%d_%d.png" % [_folder, uid, stamp]
	if image.save_png(name) != OK:
		return "The phone has no room left to keep the picture."
	_of[uid] = {"place": where, "stamp": stamp}
	_drop(was)
	return ""


func forget(uid: int) -> void:
	_drop(file(uid))
	_of.erase(uid)


func _drop(name: String) -> void:
	_seen.erase(name)
	if name != "" and FileAccess.file_exists(name):
		DirAccess.remove_absolute(name)


static func texture(name: String) -> Texture2D:
	if not _seen.has(name):
		var image := Image.load_from_file(name) if FileAccess.file_exists(name) else null
		if image == null or image.is_empty():
			return null
		image.generate_mipmaps()
		_seen[name] = ImageTexture.create_from_image(image)
	return _seen[name]


## Lays the picture over the bodywork, bent the way the panel is.
static func draw(root: Node3D, info: Dictionary, f: Dictionary, edge: Color) -> void:
	var on: Dictionary = f.get("picture", {})
	if on.is_empty() or not SILL.has(info.model):
		return
	var tex := texture(on.file)
	if tex == null:
		return
	var id: String = info.model
	var ax: Array = info.axles
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.35
	m.metallic = 0.1
	var rim := StandardMaterial3D.new()
	rim.albedo_color = edge
	rim.roughness = 0.35
	if on.place != "back":
		# Between the wheels, and in front of the speakers where a nganya has them.
		var a: float = ax[0] + ax[3] + 0.16
		var b: float = ax[1] - ax[3] - 0.14
		var sound: int = f.get("build", {}).get("sound", 0)
		if sound > 2:
			b -= 0.1 + 0.36 * clampi((sound - 1) / 2, 0, 3)
		var y1: float = SILL[id]
		var y0: float = ax[3] + 0.12
		if CarLook.flank(id, 0.0, y0) > CarLook.flank(id, 0.0, y0 + 0.1) + 0.04:
			y0 += 0.1        # clear of a running board
		var wide := minf(b - a, (y1 - y0) * WIDE / HIGH)
		var high := wide * HIGH / WIDE
		var mid := Vector2((a + b) * 0.5, (y0 + y1) * 0.5)
		for sg: float in [-1.0, 1.0]:
			var at := func(u: float, v: float, out: float) -> Vector3:
				# u runs from left to right as you look at that side.
				var z: float = mid.x + (u - 0.5) * wide * sg * -1.0
				var y: float = mid.y + (0.5 - v) * high
				return Vector3(sg * (CarLook.flank(id, z, y) + out), y, z)
			root.add_child(_sheet(at, rim, 0.022, 0.012, wide))
			root.add_child(_sheet(at, m, 0.0, 0.017, wide))
	if on.place != "sides":
		var high: float = BACK[id][1]
		var wide := high * WIDE / HIGH
		var y: float = BACK[id][0]
		# Flat, and leaning the way the back does. Lamps and handles stay under it.
		const ROWS := 7
		var z := []
		for i in ROWS:
			z.append( [-0.5, -0.4, -0.3, -0.2, 0.0, 0.2, 0.3, 0.4, 0.5].map(func(x: float) -> float: return CarLook.tail(id, x * wide, y + (0.5 - i / (ROWS - 1.0)) * high)).max())
		var bulge := 0.0
		for i in ROWS:
			bulge = maxf(bulge, z[i] - lerpf(z[0], z[-1], i / (ROWS - 1.0)))
		var at := func(u: float, v: float, out: float) -> Vector3:
			return Vector3((u - 0.5) * wide, y + (0.5 - v) * high, lerpf(z[0], z[-1], v) + bulge + out)
		root.add_child(_sheet(at, rim, 0.022, 0.012, wide))
		root.add_child(_sheet(at, m, 0.0, 0.017, wide))


static func _sheet(at: Callable, m: Material, grow: float, out: float, wide: float) -> MeshInstance3D:
	const N := 8
	var g := grow / wide
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in N + 1:
		for i in N + 1:
			var uv := Vector2(i, j) / N
			s.set_uv(uv)
			s.add_vertex(at.call(lerpf(-g, 1.0 + g, uv.x), lerpf(-g * WIDE / HIGH, 1.0 + g * WIDE / HIGH, uv.y), out))
	for j in N:
		for i in N:
			var k := j * (N + 1) + i
			for n: int in [k, k + 1, k + N + 1, k + 1, k + N + 2, k + N + 1]:
				s.add_index(n)
	s.generate_normals()
	s.set_material(m)
	var n := MeshInstance3D.new()
	n.mesh = s.commit()
	n.add_to_group("own_picture")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func save() -> Dictionary:
	var out := {}
	for uid: int in _of:
		out[str(uid)] = _of[uid]
	return out


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_of.clear()
	if not data is Dictionary:
		return
	for car in cars:
		var d: Variant = data.get(str(car.uid))
		if d is Dictionary and d.get("place") in PLACES and (d.get("stamp") is float or d.get("stamp") is int):
			_of[car.uid] = {"place": d.place, "stamp": int(d.stamp)}
