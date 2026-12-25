class_name RoadHelp
extends Place
## Now and then another matatu stands stuck at the roadside. Help its crew, and they help you when you break down.

const CHANCE := 0.35
const SIDE := -10.9
const TOW_SPEED := 9.0
const TOW_PAY := 200
const LEND_TIME := 10.0
const MOST := 5
const ASKS := {
	"spare": ["Their tyre is flat and they have no spare.", "Lend yours"],
	"tow": ["Their engine is dead. Tow them to %s?", "Tow them"],
	"crew": ["The driver and conductor are stranded. Take them to %s?", "Take them"],
}

var favours := 0
var kind := ""               # what the crew at the roadside needs, or nothing
var towing := -1             # the stage they are being towed to
var _s := 0.0
var _car: Node3D
var _people: Array[MeshInstance3D] = []
var _earned := 0
var _cam := -1               # the view before the tow


func restore(data: Variant) -> void:
	favours = clampi(number(data), 0, MOST)


func save() -> Variant:
	return favours


func begin(fresh: bool) -> void:
	_car = null
	_people.clear()
	if fresh:
		kind = ""
		towing = -1
		_earned = 0
		if hub.main.roam == null and hub.career.trips > 1 and randf() < CHANCE:
			_find_place()
			if _s > 0.0:
				_strand(ASKS.keys().pick_random())
	elif towing >= 0:
		_put_car()
	else:
		kind = ""                # they stood on the road you left


func _find_place() -> void:
	_s = 0.0
	for i in 60:
		var s := randf_range(Route.STAGE_S[1] + 60.0, Route.STAGE_S[-2] - 60.0)
		if not Route.near_stage(s, 45.0) and not Route.on_back(s) and not RoadSigns.near_crossing(s) and absf(s - Route.POLICE_S) > 130.0 and Route.limit_at(s) < 60.0 \
				and not Route.BRIDGES.any(func(b: float) -> bool: return absf(b - s) < 12.0):
			_s = s
			return


func _strand(what: String) -> void:
	_people.clear()
	kind = what
	_put_car()
	var r: Route = hub.main.route
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 2:
		var p := Vehicles.person(rng)
		p.position = r.point(_s - 4.4 - i * 0.9, SIDE - 0.9 + i * 0.4, 0.02)
		p.rotation.y = r.yaw_at(_s) + PI + 0.4 * (i * 2 - 1)
		hub.props.add_child(p)
		_people.append(p)
	var l := Label3D.new()
	l.text = "Help!"
	l.font_size = 72
	l.outline_size = 18
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("ffb066")
	l.visibility_range_end = 90.0
	l.position = r.point(_s, SIDE, 3.0)
	l.name = "help"
	hub.props.add_child(l)


## A car behind you fills the near view, so a tow is seen from higher up.
func _high(on: bool) -> void:
	if on and _cam < 0:
		_cam = hub.main.cam_mode
		hub.main.cam_mode = 1
	elif not on and _cam >= 0:
		hub.main.cam_mode = _cam
		_cam = -1


func menu() -> void:
	_high(false)


func _put_car() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_car = Vehicles.traffic("matatu", rng).node
	hub.props.add_child(_car)
	if towing >= 0:
		_rope()
	_stand(_s if towing < 0 else hub.main.player.s - 9.0, SIDE if towing < 0 else hub.main.player.d)


func _rope() -> void:
	var rope := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.06, 0.06, 2.6)
	m.material = Mats.plain("place_paint", 0.6)
	rope.mesh = m
	rope.name = "rope"
	rope.position = Vector3(0, 0.55, -3.4)
	_car.add_child(rope)


func _stand(s: float, d: float) -> void:
	var r: Route = hub.main.route
	_car.position = r.point(s, d)
	_car.rotation = Vector3(atan(r.slope_at(s)), r.yaw_at(s), 0.0)


func step(_dt: float) -> void:
	if towing < 0 or _car == null:
		return
	var p: Player = hub.main.player
	p.speed = minf(p.speed, TOW_SPEED)
	_stand(maxf(p.s - p.length * 0.5 - 4.6, 5.0), p.d)
	if p.s > Route.STAGE_S[towing] - 14.0:
		towing = -1
		_high(false)
		_car.get_node("rope").queue_free()
		_stand(p.s - p.length * 0.5 - 4.6, SIDE)
		_earned += TOW_PAY
		_thank("They pay KSh %d and owe you a favour" % TOW_PAY)


func offer() -> Dictionary:
	if kind == "" or towing >= 0 or not (stopped_at(_s, 12.0) or stopped_at(_s + 9.0, 7.0)):
		return {}
	var t: Trip = hub.main.trip
	var to: String = hub.main.route.stage_name(mini(t.next_stage, t.last_stage))
	var ask: Array = ASKS[kind]
	return {"text": ask[0] % to if "%s" in ask[0] else ask[0], "buttons": [ask[1]], "act": func(_i: int) -> void: help()}


func help() -> void:
	var t: Trip = hub.main.trip
	match kind:
		"spare":
			t.time += LEND_TIME
			_thank("Asante sana! They owe you a favour")
		"tow":
			towing = mini(t.next_stage, t.last_stage)
			_rope()
			_high(true)
			hub.say("Easy now. Not over %d km/h" % int(TOW_SPEED * 3.6))
		"crew":
			if t.aboard.size() + 2 > t.seats:
				hub.say("You need two free seats", false)
				return
			for p in _people:
				var seat := 1
				while t.aboard.any(func(a: Dictionary) -> bool: return a.get("seat", 0) == seat):
					seat += 1
				t.aboard.append({"dest": mini(t.next_stage, t.last_stage), "late": false, "seat": seat, "look": p.mesh, "size": p.scale.x})
				p.queue_free()
			_people.clear()
			_thank("Karibuni! They owe you a favour")
	kind = ""
	var sign_up := hub.props.get_node_or_null("help")
	if sign_up:
		sign_up.queue_free()


func _thank(words: String) -> void:
	favours = mini(favours + 1, MOST)
	hub.career.standing._move(1)
	hub.main.sfx.play("win")
	hub.say("%s. %s" % [words, hub.career.story.boost.add(Boost.HELP)])
	hub.save()


func finish(r: Dictionary) -> void:
	if _earned > 0:
		r.extra.append(["Towing", _earned])
