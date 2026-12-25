class_name PartHunt
extends Node3D
## The missing parts of your hidden cars, on a crate just past a stage. Stopping beside one picks it up.

signal picked(uid: int, part: String)

const SIDE := -11.6
const REACH := 6.0
const HOLD := 0.7

var placed: Array[Dictionary] = []    # {uid, part, s, node}
var _held := 0.0


func setup(route: Route, parts: Array, taken: Array) -> void:
	for c in get_children():
		c.queue_free()
	placed.clear()
	_held = 0.0
	for p: Array in parts:
		var stage: int = Route.STAGE_S.size() - 1 - p[2] if route.reversed_trip else p[2]
		var s: float = Route.STAGE_S[stage] + HiddenCars.PAST_STAGE
		# A hidden car or another part may stand here already: this one waits for the next time.
		if taken.any(func(x: float) -> bool: return absf(x - s) < 8.0):
			s += 9.0
		if placed.any(func(x: Dictionary) -> bool: return absf(x.s - s) < 8.0):
			continue
		var n := _crate(p[1])
		n.position = route.point(s, SIDE, 0.02)
		n.rotation.y = route.yaw_at(s)
		add_child(n)
		placed.append({"uid": p[0], "part": p[1], "s": s, "node": n})


func _crate(part: String) -> Node3D:
	var n := Node3D.new()
	var k := Kit.new()
	var wood := Mats.plain("wood", 0.85, 0.0)
	var col := Color("a9763f")
	for i in 5:
		k.box(wood, Vector3(-0.44 + i * 0.22, 0.5, 0), Vector3(0.19, 0.04, 0.9), Basis.IDENTITY, 0.5, col.darkened(0.08 * (i % 2)), false)
	for sg: float in [-1.0, 1.0]:
		for i in 3:
			k.box(wood, Vector3(sg * 0.5, 0.1 + i * 0.16, 0), Vector3(0.04, 0.13, 0.9), Basis.IDENTITY, 0.5, col.darkened(0.12), false)
			k.box(wood, Vector3(0, 0.1 + i * 0.16, sg * 0.45), Vector3(1.0, 0.13, 0.04), Basis.IDENTITY, 0.5, col.darkened(0.2), false)
	# The part under a cloth, so one shape serves for all of them.
	var steel := Mats.plain("steel", 0.35, 0.8)
	k.cyl(steel, Vector3(0, 0.52, 0), Vector3(0, 0.78, 0), 0.24, 0.2, 14, Color("8d939a"))
	k.cyl(steel, Vector3(0, 0.78, 0), Vector3(0, 0.9, 0), 0.09, 0.07, 10, Color("5a5f66"))
	k.cyl(steel, Vector3(-0.3, 0.6, 0.15), Vector3(0.3, 0.6, 0.15), 0.06, 0.06, 8, Color("b98a2e"))
	n.add_child(k.node())
	var l := Label3D.new()
	l.text = part
	l.font_size = 72
	l.pixel_size = 0.011
	l.outline_size = 18
	l.modulate = CareerUi.YELLOW
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true      # trees stand in front of some of them
	l.position = Vector3(0, 1.7, 0)
	n.add_child(l)
	return n


func step(dt: float, p: Player) -> void:
	var near := -1
	for i in placed.size():
		if absf(p.s - placed[i].s) < REACH and p.d < -4.5:
			near = i
	if near < 0 or absf(p.speed) > 0.6:
		_held = 0.0
		return
	_held += dt
	if _held >= HOLD:
		_held = 0.0
		var one: Dictionary = placed.pop_at(near)
		one.node.queue_free()
		picked.emit(one.uid, one.part)
