class_name Decorations
extends Node3D
## Bunting in the national colours, or strings of coloured lights, across the road at every stage on special days.
## One mesh for each stage, so far ones are skipped when drawing.

const FLAG := [Color("17181a"), Color("f2efe8"), Color("a81c22"), Color("f2efe8"), Color("1c6b35")]
const LINES := 3
const HIGH := 6.6             # clear of the tallest vehicles even where the string hangs lowest
const SAG := 1.0
const GAP := 11.0


## Nothing is built on an ordinary day.
static func add(world: Node3D, route: Route, event: String) -> void:
	if event == "" or KenyaCalendar.DAYS[event][4] == "":
		return
	var d := Decorations.new()
	world.add_child(d)
	for s in Route.STAGE_S:
		d._stage(route, s, KenyaCalendar.DAYS[event][4] == "lights")


static func _bulbs() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _cloth() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _stage(route: Route, stage: float, lights: bool) -> void:
	var k := Kit.new()
	var wire := Mats.plain("steel", 0.42, 0.75)
	var stuff := _bulbs() if lights else _cloth()
	for line in LINES:
		var s := stage + (line - 1) * GAP
		var near := -17.9
		var far := Route.half_at(s) + 1.2
		for d: float in [near, far]:
			k.cyl(wire, route.point(s, d), route.point(s, d, HIGH + 0.2), 0.06, 0.045, 7, Color("5c6166"))
		var count := int((far - near) / (0.62 if lights else 0.5))
		var last := route.point(s, near, HIGH)
		var along := Route.forward(route.yaw_at(s))
		for i in range(1, count + 1):
			var t := i / float(count)
			var here := route.point(s, lerpf(near, far, t), HIGH - SAG * 4.0 * t * (1.0 - t))
			k.cyl(wire, last, here, 0.012, 0.012, 4, Color("2a2c30"), 0.5, false)
			var mid := (last + here) * 0.5
			if lights:
				var col: Color = [Color("ffc02e"), Color("e8392b"), Color("2fae57"), Color("3f86e0")][(i + line) % 4]
				k.box(stuff, mid + Vector3(0, -0.14, 0), Vector3(0.17, 0.2, 0.17), Basis(Vector3.UP, i * 0.7), 0.5, col, false)
			else:
				var c: Color = FLAG[(i + line) % FLAG.size()]
				var swing := along * (0.1 * sin(i * 1.7 + line))
				k.tri(stuff, [last.lerp(here, 0.08), last.lerp(here, 0.92), mid + swing + Vector3(0, -0.52, 0)], [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN], -along, [c, c, c])
			last = here
	add_child(k.node(false))
