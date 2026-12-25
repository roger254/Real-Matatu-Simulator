class_name RoadSigns
extends Node3D
## Traffic lights at the pedestrian crossings, speed limit signs and no-stopping signs.

const GREEN := 14.0
const AMBER := 3.0
const RED := 9.0
const COLOURS := {"red": Color(1.0, 0.06, 0.03), "amber": Color(1.0, 0.5, 0.02), "green": Color(0.05, 1.0, 0.35)}

var route: Route
var time := 0.0
var _lamps: Array[Dictionary] = []  # per crossing: {"red": [nodes], "amber": [...], "green": [...]}
var _shown: Array[String] = []


## "green", "amber" or "red" for the crossing Route.LIGHTS[i].
func lights_state(i: int) -> String:
	var t := fposmod(time + i * 11.0, GREEN + AMBER + RED)
	return "green" if t < GREEN else "amber" if t < GREEN + AMBER else "red"


## Metres left to a stop line that must be obeyed now, or INF. dir is 1 for the player's way, -1 for oncoming.
func stop_in(s: float, dir: int, speed: float) -> float:
	for i in Route.LIGHTS.size():
		var line: float = Route.LIGHTS[i] + (Route.CROSSING if dir < 0 else 0.0)
		var left := (line - s) * dir
		if left < -0.5 or left > 70.0:
			continue
		var now := lights_state(i)
		# On amber, only those who can still brake gently should stop.
		if now == "red" or (now == "amber" and left > speed * speed / 9.0):
			return maxf(left, 0.0)
	return INF


func build(r: Route) -> void:
	route = r
	var paint := Kit.new()
	var k := Kit.new()
	for i in Route.LIGHTS.size():
		_crossing(paint, k, Route.LIGHTS[i])
		_shown.append("")
	for s: float in [24.0, 330.0, 640.0, Route.HIGHWAY[0], Route.HIGHWAY[1]]:
		_limit(k, s, int(Route.limit_at(s)))
	_limit(k, (Route.HIGHWAY[0] + Route.HIGHWAY[1]) * 0.5 + 40.0, 80)
	var s := 120.0
	while s < Route.LENGTH - 60.0:
		if not Route.near_stage(s, 22.0) and not near_crossing(s):
			_disc(k, s, 2, 2.3, 0.6)
		s += 130.0
	add_child(paint.node(false))
	add_child(k.node())
	_refresh()


func _process(dt: float) -> void:
	time += dt
	_refresh()


static func near_crossing(s: float) -> bool:
	for x in Route.LIGHTS:
		if s > x - 14.0 and s < x + Route.CROSSING + 14.0:
			return true
	return false


func _refresh() -> void:
	for i in _lamps.size():
		var now := lights_state(i)
		if now == _shown[i]:
			continue
		_shown[i] = now
		for colour: String in _lamps[i]:
			for lamp: Node3D in _lamps[i][colour]:
				lamp.visible = colour == now


## The safe colours were switched on or off.
func recolour() -> void:
	for crossing in _lamps:
		for colour: String in crossing:
			for lamp: MeshInstance3D in crossing[colour]:
				lamp.material_override.albedo_color = Help.light(colour)


func _limit(k: Kit, s: float, kmh: int) -> void:
	_disc(k, s, 0 if kmh == 50 else 1, 2.5, 0.75)


## Round sign on a post at the kerb, facing the player's traffic.
func _disc(k: Kit, s: float, cell: int, height: float, size: float) -> void:
	var b := Basis(Vector3.UP, route.yaw_at(s))
	var p := route.point(s, -12.95)
	var steel := Mats.plain("steel", 0.42, 0.75)
	k.cyl(steel, p, p + Vector3(0, height + size * 0.4, 0), 0.035, 0.035, 8, Color("8b9095"))
	var c := p + Vector3(0, height, 0) + b * Vector3(0, 0, 0.05)
	var u := b * Vector3(size * 0.5, 0, 0)
	var v := Vector3(0, size * 0.5, 0)
	k.quad(Mats.cutout("road_signs"), c - u - v, c + u - v, c + u + v, c - u + v, b * Vector3(0, 0, 1), Rect2(cell / 3.0, 1.0, 1.0 / 3.0, -1.0))
	k.cyl(steel, c - b * Vector3(0, 0, 0.012), c - b * Vector3(0, 0, 0.02), size * 0.48, size * 0.48, 20, Color("6d7277"))


func _crossing(paint: Kit, k: Kit, s: float) -> void:
	var line := Mats.overlay("paint")
	var bar := func(s0: float, s1: float, d0: float, d1: float) -> void:
		paint.quad(line, route.point(s0, d0, 0.022), route.point(s0, d1, 0.022), route.point(s1, d1, 0.022), route.point(s1, d0, 0.022), Vector3.UP, Rect2(d0 * 0.45, -s0 * 0.45, (d1 - d0) * 0.45, -(s1 - s0) * 0.45))
	bar.call(s - 0.4, s, -8.1, -0.9)
	bar.call(s + Route.CROSSING, s + Route.CROSSING + 0.4, 0.9, 8.1)
	for i in 10:
		for side: float in [-1.0, 1.0]:
			bar.call(s + 2.6, s + 6.4, side * (0.95 + i * 1.15) - 0.3, side * (0.95 + i * 1.15) + 0.3)
	_lamps.append({"red": [], "amber": [], "green": []})
	_pole(k, s + 0.6, -1.0)
	_pole(k, s + Route.CROSSING - 0.6, 1.0)


## A post at the kerb with a head at eye height and an arm holding a second head over the lanes.
func _pole(k: Kit, s: float, side: float) -> void:
	var b := Basis(Vector3.UP, route.yaw_at(s) + (PI if side > 0.0 else 0.0))
	var p := route.point(s, side * 13.0)
	var steel := Mats.plain("steel", 0.42, 0.75)
	var grey := Color("4a4f54")
	k.cyl(steel, p, p + Vector3(0, 6.0, 0), 0.1, 0.08, 10, grey)
	k.cyl(steel, p + Vector3(0, 5.9, 0), p + Vector3(0, 6.1, 0) + b * Vector3(7.6, 0, 0), 0.06, 0.045, 8, grey)
	_head(k, p + Vector3(0, 2.9, 0) + b * Vector3(0, 0, 0.2), b)
	_head(k, p + Vector3(0, 5.75, 0) + b * Vector3(6.9, 0, 0.12), b)


func _head(k: Kit, c: Vector3, b: Basis) -> void:
	var black := Mats.plain("plastic", 0.4)
	k.box(black, c, Vector3(0.36, 1.05, 0.2), b, 0.5, Color("0d0e10"), false)
	var y := 0.33
	for colour: String in ["red", "amber", "green"]:
		var q := c + Vector3(0, y, 0) + b * Vector3(0, 0, 0.1)
		k.cyl(black, q, q + b * Vector3(0, 0, 0.012), 0.12, 0.12, 14, (COLOURS[colour] as Color).darkened(0.86))
		k.box(black, q + Vector3(0, 0.13, 0) + b * Vector3(0, 0, 0.09), Vector3(0.27, 0.02, 0.19), b, 0.5, Color("0d0e10"), false)
		var lamp := MeshInstance3D.new()
		var disc := SphereMesh.new()
		disc.radius = 0.125
		disc.height = 0.07
		disc.radial_segments = 16
		disc.rings = 5
		lamp.mesh = disc
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Help.light(colour)
		lamp.material_override = m
		lamp.transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), q + b * Vector3(0, 0, 0.012))
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lamp)
		_lamps[-1][colour].append(lamp)
		y -= 0.33
