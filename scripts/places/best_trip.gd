class_name BestTrip
extends Place
## A faint copy of your best trip on this road drives along with you. Comfort and clean driving count for more than speed.
## The path itself is kept in a file of its own, because the career is saved often.

const EVERY := 0.5           # seconds between two notes of where the car was
const LONGEST := 1500        # notes

var on := true
var points := {}             # road and direction -> points of the best trip
var _paths := {}
var _car: Node3D
var _now: Array = []
var _next := 0.0
var _key := ""
var _label: Label


func _file() -> String:
	return hub.career.path.get_basename() + "_best.json"


func restore(data: Variant) -> void:
	points.clear()
	if data is Dictionary:
		on = data.get("on") != false
		if data.get("points") is Dictionary:
			for k: Variant in data.points:
				if Route.ALL.has(str(k).trim_suffix("<")):
					points[k] = number(data.points[k])


func save() -> Variant:
	return {"on": on, "points": points}


func setup() -> void:
	_label = CareerUi.text(hub.main.hud._game, "", 19, Color("cfe6ff"))
	_label.add_theme_color_override("font_outline_color", Hud.INK)
	_label.add_theme_constant_override("outline_size", 5)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -340.0
	_label.offset_right = -24.0
	_label.offset_top = 328.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if FileAccess.file_exists(_file()):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(_file())) == OK and json.data is Dictionary:
			for k: Variant in json.data:
				if points.has(k) and _good(json.data[k]):
					_paths[k] = json.data[k]


static func _good(path: Variant) -> bool:
	return path is Array and path.size() > 2 and path.all(func(x: Variant) -> bool: return x is Array and x.size() == 3 and x.all(func(n: Variant) -> bool: return n is float))


static func score(r: Dictionary) -> int:
	return maxi(0, int(1000.0 + r.comfort * 5.0 - r.time * 1.5) - 200 * r.offences.size() - 40 * r.knocks)


## Before every trip, also those that are not compared.
func leave() -> void:
	_car = null
	_key = ""
	_label.text = ""


func begin(fresh: bool) -> void:
	if not fresh or hub.main.roam != null or hub.main.trip.free_drive:
		return                   # a back road is another road, so this trip is not compared
	var r: Route = hub.main.route
	_key = r.id + ("<" if r.reversed_trip else "")
	_now = []
	_next = 0.0
	if on and _paths.has(_key):
		_car = Vehicles.player_car(CarData.FIRST)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.albedo_color = Color(0.62, 0.84, 1.0, 0.26)
		for part: Node in _car.get_children():
			if part is MeshInstance3D:
				part.material_override = m
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.props.add_child(_car)


## Where the best trip was after so many seconds: (s, d, turn of the car).
func at(seconds: float) -> Vector3:
	var path: Array = _paths[_key]
	var f := clampf(seconds / EVERY, 0.0, path.size() - 1.001)
	var a: Array = path[int(f)]
	var b: Array = path[int(f) + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), f - int(f))


func step(_dt: float) -> void:
	if _key == "":
		return
	var t: Trip = hub.main.trip
	var p: Player = hub.main.player
	if _now.is_empty() and t.time > 2.0:
		_next = INF              # carried on from a saved trip, so its start is not known
	while t.time >= _next and _now.size() < LONGEST:
		_now.append([snappedf(p.s, 0.1), snappedf(p.d, 0.01), snappedf(wrapf(p.yaw - hub.main.route.yaw_at(p.s), -PI, PI), 0.01)])
		_next += EVERY
	if _car == null:
		return
	var g := at(t.time)
	var r: Route = hub.main.route
	_car.position = r.point(g.x, g.y)
	_car.rotation = Vector3(atan(r.slope_at(g.x)), r.yaw_at(g.x) + g.z, 0.0)
	# Out of the way while it is on top of you.
	_car.visible = absf(g.x - p.s) > 6.5 or absf(g.y - p.d) > 2.4
	var gap := p.s - g.x
	_label.text = "Level with your best trip" if absf(gap) < 5.0 else "%d m %s your best trip" % [absf(gap), "ahead of" if gap > 0.0 else "behind"]


func finish(r: Dictionary) -> void:
	if _key == "" or _now.size() < 20 or not r.has("comfort"):
		return
	var got := score(r)
	if got <= points.get(_key, 0):
		return
	if points.has(_key):
		hub.career.news.append("Your best trip on %s yet: %s points." % [Route.ALL[hub.main.route.id].road, Career.cash(got)])
	points[_key] = got
	# As JSON would give it back, so a path is the same before and after a restart.
	_paths[_key] = _now.map(func(x: Array) -> Array: return [float(x[0]), float(x[1]), float(x[2])])
	hub.career.roadside[key] = save()
	var f := FileAccess.open(_file(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_paths))
