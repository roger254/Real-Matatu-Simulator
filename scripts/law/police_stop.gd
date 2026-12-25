class_name PoliceStop
extends Node3D
## The police by the road. An officer waves you down, walks round the matatu and looks at each thing, tells you the result
## with a receipt for the fines, and waves you off again. In your own car they check its papers and condition too; as a hired
## driver or as the conductor only the passengers and the speed, because the rest is the owner's business.
## The fines are official and go through Violations. There is nothing to pay at the roadside.

enum { OFF, WATCHING, ASKED, PULLING, SCENE, LEAVING }

const SEES := 100.0          # metres before the post where the officer reads the speed and decides
const POST := 9.0            # past this you have driven on
const SPOT := 13.0           # where you stop, before the post
const SIDE := -10.1
const CHANCE := 0.2
const FOR_EACH := 0.05       # more for each person standing
const FOR_LIGHT := 0.15
const PACE := 1.5            # how fast an officer walks
const CALM := 4.0            # comfort gained when all is in order

static var always := -1      # for tests and the tester menu: 0 never, 1 every time

var state := OFF
var rows: Array[Dictionary] = []     # {id, name, state, good, fine, what}: the result, known from the start
var _main: Node
var _speed := -1.0           # what the radar read, over the limit; -1 before it
var _limit := 0.0
var _kmh := 0.0
var _braked := 0.0
var _pulled := 0.0
var _steps: Array[Dictionary] = []
var _step := -1
var _t := 0.0
var _shown := 0
var _path: Array[Vector3] = []
var _done := {}              # the officer beside the car is done with this step
var _cam_from := Vector3.ZERO
var _cam_at := Vector3.ZERO
var _cabin: Cabin
var _own_cabin := false
var _inside := false
var _was_outside := false
var _lamps: Array[MeshInstance3D] = []
var _layer: CanvasLayer
var _ask: Control
var _ask_button: Button
var _says: Label
var _list: PanelContainer
var _box: VBoxContainer
var _skip: Button
var _go: Button
var _base := Transform3D.IDENTITY


func setup(m: Node) -> void:
	_main = m
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_ask = PanelContainer.new()
	var low := _look(0.9)
	low.set_content_margin_all(12)
	_ask.add_theme_stylebox_override("panel", low)
	_ask.anchor_left = 0.5
	_ask.anchor_right = 0.5
	_ask.offset_left = -330.0
	_ask.offset_right = 330.0
	_ask.offset_top = 146.0
	root.add_child(_ask)
	# One low line, so the officer and the road stay in sight.
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	_ask.add_child(v)
	CareerUi.text(v, "The police are waving you down", 25, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ask_button = CareerUi.button(v, "Pull over", func() -> void: pass, true, 27)
	_ask_button.custom_minimum_size = Vector2(210, 66)
	_ask_button.mouse_filter = Control.MOUSE_FILTER_IGNORE      # read in _input, so it works while a thumb holds a pedal
	_says = CareerUi.text(root, "", 30, Color.WHITE, true)
	_says.anchor_top = 1.0
	_says.anchor_bottom = 1.0
	_says.anchor_right = 1.0
	_says.offset_left = 40.0
	_says.offset_right = -500.0
	_says.offset_top = -150.0
	_says.offset_bottom = -34.0
	_says.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_says.add_theme_color_override("font_outline_color", Hud.INK)
	_says.add_theme_constant_override("outline_size", 8)
	_list = PanelContainer.new()
	_list.add_theme_stylebox_override("panel", _look(0.92))
	_list.anchor_left = 1.0
	_list.anchor_right = 1.0
	_list.offset_left = -470.0
	_list.offset_right = -24.0
	_list.offset_top = 24.0
	root.add_child(_list)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_box.custom_minimum_size.x = 406.0
	_list.add_child(_box)
	_skip = CareerUi.button(root, "Skip to the result", _to_result, false, 23)
	_skip.offset_left = 40.0
	_skip.offset_top = 28.0
	_hide_all()


static func _look(a: float) -> StyleBoxFlat:
	var st := Board.page(18.0)
	st.bg_color.a = a
	return st


func _hide_all() -> void:
	for c: Control in [_ask, _says, _list, _skip]:
		c.visible = false


## A new trip. The post stands where the road says.
func begin(checks: bool) -> void:
	_end_scene()
	_clear_lamps()
	_hide_all()
	rows.clear()
	_speed = -1.0
	_braked = 0.0
	state = WATCHING if checks and Route.POLICE_S > 0.0 else OFF
	_main.rules.stops = state == WATCHING


func _process(_dt: float) -> void:
	_layer.visible = _main.state in [_main.DRIVING, _main.CONDUCTING]


func _input(e: InputEvent) -> void:
	if _ask.visible and _layer.visible and e is InputEventScreenTouch and e.pressed and _ask_button.get_global_rect().grow(6.0).has_point(e.position):
		pull_over()


## True while the scene plays and the drive stands still.
func busy() -> bool:
	return state == SCENE


func officers() -> Array:
	return _main.world.officers


## Every moment of a drive or shift, after the controls were read. True when the car must not move on.
func step(dt: float) -> bool:
	var p: Player = _main.player
	match state:
		WATCHING, ASKED:
			_watch(dt, p)
		PULLING:
			_pull(dt, p)
		SCENE:
			_play(dt)
		LEAVING:
			_leave(dt, p)
	return state == SCENE


# ---- Being asked to stop

func _watch(dt: float, p: Player) -> void:
	var left := Route.POLICE_S - p.s
	if left > SEES:
		return
	if _main.rules._police_done:
		state = OFF
		return
	if _speed < 0.0:
		_limit = minf(Route.limit_at(p.s), 80.0)
		_kmh = p.kmh()
		_speed = maxf(0.0, floorf(_kmh - _limit))
		if _wanted() or Violations.speed_rule(_speed) != "" and always != 0:
			_wave_down()
	if state == ASKED:
		_braked = _braked + dt if p.in_brake else 0.0
		# The brake says the same as the button. The test driver and Otis always stop.
		if _braked > 0.25 or (_main._auto != null or _main.state == _main.CONDUCTING):
			pull_over()
	if left < POST and state != PULLING:
		_driven_on()


## Whether this trip is one they stop. Speeding always is.
func _wanted() -> bool:
	if always >= 0:
		return always == 1
	var t: Trip = _main.trip
	var chance := FOR_EACH * t.overload()
	if _main.coach.calm():
		return false
	if not t.free_drive:
		chance += CHANCE
	var car := _car()
	if not car.is_empty() and _main.career.roadworthy.of(car).light:
		chance += FOR_LIGHT
	return randf() < chance


## The player's own car, or nothing in the owner's matatu.
func _car() -> Dictionary:
	return {} if _main.state == _main.CONDUCTING else _main.career.active_car()


func _wave_down() -> void:
	state = ASKED
	_ask.visible = _main.state != _main.CONDUCTING
	_main.sfx.play("whistle")
	if _main.state == _main.CONDUCTING:
		_main.conductor._tell("The police are waving Otis down!", false)
	var o: Array = officers()
	if not o.is_empty():
		o[0].position = _main.route.point(Route.POLICE_S - 7.0, -8.9)
		_face(o[0], -Route.forward(_main.route.yaw_at(Route.POLICE_S)))
		Vehicles.act(o[0], "flag")


func pull_over() -> void:
	if state == ASKED:
		state = PULLING
		_main.rules.guided = true
		_pulled = 0.0
		_ask.visible = false


## You passed the post without stopping.
func _driven_on() -> void:
	var asked := state == ASKED
	state = OFF
	_ask.visible = false
	var r: Violations = _main.rules
	r._police_done = true
	var rule := Violations.speed_rule(_speed)
	if rule != "":
		r._offence(rule, "%d in a %d zone" % [_kmh, _limit])
	if asked:
		var many: int = _main.trip.overload()
		if many > 0:
			r._offence("overload", "%d too many" % many, many)
		r._offence("ran")
		if not officers().is_empty():
			Vehicles.act(officers()[0], "write")
	elif _speed >= 1.0 and rule == "":
		_main.hud.say("Warning: %d km/h over the limit" % _speed, false)
	elif rule == "":
		_main.hud.say("The police wave you past. Safi!", true)


## The car is guided to the side and stops there.
func _pull(dt: float, p: Player) -> void:
	_pulled += dt
	var dist := Route.POLICE_S - SPOT - p.s
	var aside := SIDE - p.d
	var lane := SIDE
	if absf(aside) > 0.9 and not _main.otis._clear(SIDE, p):
		lane = p.d
	var top := sqrt(2.0 * 3.4 * maxf(0.0, dist - 0.4))
	if absf(aside) > 0.6 and dist > -3.0:
		top = maxf(top, 3.0)
	p.in_steer = clampf(clampf((lane - p.d) * 0.11, -0.34, 0.34) * 4.0 - 4.0 * wrapf(_main.route.yaw_at(p.s) - p.yaw, -PI, PI), -1.0, 1.0)
	p.in_brake = p.speed > top + 0.4 or top < 0.3
	p.in_gas = not p.in_brake and p.speed < minf(top, 9.0)
	if p.speed < 0.15 and top < 0.6 or _pulled > 14.0:
		p.in_steer = 0.0
		p.in_gas = false
		p.speed = 0.0
		if absf(p.d - SIDE) > 0.8:
			p.shove(p.s, SIDE)
		_start()


# ---- The scene

func _start() -> void:
	state = SCENE
	var p: Player = _main.player
	p.yaw = _main.route.yaw_at(p.s)
	p.rotation.y = p.yaw
	p.speed = 0.0
	_main.rules._police_done = true
	_main.sfx.engine(false)
	_main.hud._game.visible = false
	_check()
	_base = p.global_transform
	if _main.state == _main.CONDUCTING:
		_was_outside = _main.conductor._outside
		_main.conductor.look_outside(true)
		_main.conductor.visible = false
	_plan()
	_step = -1
	_shown = 0
	_says.visible = true
	_list.visible = true
	_skip.visible = _main.career.roadworthy.seen >= Roadworthy.SHORTEN
	_main.career.roadworthy.seen += 1
	_draw(false)
	_next()


## Works out the whole result at once and writes it down, so closing the game in the middle changes nothing.
func _check() -> void:
	rows.clear()
	var c: Career = _main.career
	var r: Violations = _main.rules
	var t: Trip = _main.trip
	var car := _car()
	if car.is_empty():
		rows.append({"id": "papers", "name": "Owner's papers", "state": "In order", "good": true, "fine": 0, "what": "windscreen"})
	else:
		for x in c.roadworthy.list(c, car):
			var fine := 0 if x.good else r.book(Roadworthy.CHECKS[x.id][1], x.times)
			rows.append({"id": x.id, "name": x.name, "state": x.state, "good": x.good, "fine": fine, "what": {"insurance": "windscreen", "lights": "windscreen", "tyres": "tyres", "belts": "cabin", "body": "back"}[x.id]})
	if not t.free_drive:
		var many := t.overload()
		rows.append({"id": "load", "name": "Passengers", "state": "%d on %d seats" % [t.aboard.size(), t.seats], "good": many == 0, "fine": 0 if many == 0 else r.book("overload", many), "what": "cabin"})
	var rule := Violations.speed_rule(maxf(0.0, _speed))
	rows.append({"id": "speed", "name": "Speed", "state": "%d in a %d zone" % [_kmh, _limit] if _speed >= 1.0 else "Within the limit", "good": rule == "", "fine": 0 if rule == "" else r.book(rule), "what": "window"})


func fines() -> int:
	var n := 0
	for x in rows:
		n += int(x.fine)
	return n


## Where the officer goes, in metres from the middle of the car: x to the right, z to the back.
func _plan() -> void:
	var p: Player = _main.player
	var long := p.length * 0.5
	var wide := p.width * 0.5
	var axle: float = CarData.of(p.car_id).axles[0]
	var own := rows.any(func(x: Dictionary) -> bool: return x.id == "tyres")
	_steps.clear()
	_add("windscreen", [Vector3(-0.55, 0, -long - 0.95)], Vector3(0, 0, 1), "talk", 2.8, Vector3(-3.1, 1.75, -long - 3.6), Vector3(-0.1, 1.15, -long + 0.3),
		"\"Habari ya safari, dereva? Insurance sticker, and switch on your lights.\"" if own else "\"Habari ya safari, dereva? The owner's papers, please.\"")
	if own:
		_add("tyres", [Vector3(-wide - 1.0, 0, -long - 0.8), Vector3(-wide - 0.85, 0, axle)], Vector3(1, 0, 0), "look", 2.6, Vector3(-wide - 3.0, 0.95, axle - 2.3), Vector3(-wide - 0.1, 0.75, axle),
			"The officer bends down to look at the tyres.")
	_add("cabin", [Vector3(-wide - 0.9, 0, 0.5)] if own else [Vector3(-wide - 1.0, 0, -long - 0.8), Vector3(-wide - 0.9, 0, 0.5)], Vector3(1, 0, 0), "look", 3.4, Vector3.ZERO, Vector3.ZERO,
		"\"Habari zenu, passengers? Let me count the heads and look at the belts.\"" if own else "\"Habari zenu, passengers? Let me count the heads.\"")
	if own:
		_add("back", [Vector3(-wide - 0.9, 0, long + 0.7), Vector3(-0.2, 0, long + 1.0)], Vector3(0, 0, -1), "look", 2.4, Vector3(-3.0, 1.8, long + 3.7), Vector3(-0.1, 1.05, long),
			"Now the back: lamps, doors and bodywork.")
	_add("window", ([Vector3(wide + 0.95, 0, long + 0.7)] if own else [Vector3(-wide - 1.0, 0, -long - 0.9), Vector3(wide + 0.8, 0, -long - 0.9)]) + [Vector3(wide + 0.75, 0, -1.0)], Vector3(-1, 0, 0), "write", 2.6,
		Vector3(wide + 2.1, 1.75, -4.3), Vector3(wide + 0.25, 1.35, -0.9), "The officer writes in the book.")
	_add("result", [], Vector3(-1, 0, 0), "talk", INF, Vector3(wide + 1.4, 1.65, -3.7), Vector3(wide + 0.35, 1.45, -0.95), "")


func _add(id: String, walk: Array, look: Vector3, what: String, secs: float, from: Vector3, at: Vector3, line: String) -> void:
	_steps.append({"id": id, "walk": walk, "look": look, "act": what, "secs": secs, "from": from, "at": at, "line": line})


func _next() -> void:
	_step += 1
	_t = 0.0
	var st := _steps[_step]
	_path.assign(st.walk.map(func(v: Vector3) -> Vector3: return _base * v))
	_done = {}
	_says.text = st.line
	if st.from != st.at:        # the look inside keeps the picture from before until it cuts
		_cam_from = _base * st.from
		_cam_at = _base * st.at
	var o: Array = officers()
	if not o.is_empty():
		Vehicles.act(o[0], "walk", PACE) if not _path.is_empty() else Vehicles.act(o[0], st.act)
	if _step == 0 and not o.is_empty():
		# The other officer watches the traffic behind the car.
		o[1].global_position = _base * Vector3(1.9, 0, _main.player.length * 0.5 + 5.0)
		_face(o[1], _base.basis * Vector3(0, 0, 1))
		Vehicles.act(o[1], "flag")
	if st.id == "windscreen":
		_light_up()
	if st.id == "result":
		_result()


func _play(dt: float) -> void:
	_main.hud._game.visible = false
	_t += dt
	var st := _steps[_step]
	var o: Array = officers()
	if not o.is_empty() and not _path.is_empty():
		if _walk(o[0], dt):
			_face(o[0], _base.basis * st.look)
			Vehicles.act(o[0], st.act)
			_t = 0.0
		elif _t < 9.0:
			return
		_path.clear()
	if st.id == "cabin" and _t > 0.7 and not _inside:
		_look_in(true)
	if _t > minf(st.secs * 0.5, 1.6) and st.id != "result" and not _done.has("shown"):
		_done["shown"] = true
		for x in rows:
			if x.what == st.id:
				_shown += 1
				x["seen"] = true
				if not x.good:
					_main.sfx.play("door")
		_draw(false)
	if st.id == "result" and _main._auto != null and _t > 1.0:
		release()
		return
	if _t > st.secs:
		if _inside:
			_look_in(false)
		_next()


## One stretch of the walk. True when the officer has arrived.
func _walk(who: Node3D, dt: float) -> bool:
	var to := _path[0] - who.global_position
	to.y = 0.0
	var go := PACE * dt
	if to.length() <= go:
		who.global_position = _path.pop_front()
		return _path.is_empty()
	who.global_position += to.normalized() * go
	who.rotation.y = lerp_angle(who.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 8.0))
	return false


func _face(who: Node3D, way: Vector3) -> void:
	who.rotation.y = atan2(-way.x, -way.z)


## From outside to the seats and back.
func _look_in(on: bool) -> void:
	var p: Player = _main.player
	if on:
		_own_cabin = _main.state != _main.CONDUCTING
		_cabin = Cabin.of(_main.trip) if _own_cabin else _main.conductor.cabin
		if _own_cabin:
			p.add_child(_cabin)
		_cabin.visible = true
	elif is_instance_valid(_cabin):
		_cabin.release()
		_cabin.visible = false
		if _own_cabin:
			_cabin.queue_free()
		_cabin = null
	p._body.visible = not on
	_inside = on


## The lamps shine while the officer looks, all but a broken one.
func _light_up() -> void:
	_clear_lamps()
	var p: Player = _main.player
	var car := _car()
	var broken: bool = not car.is_empty() and rows.any(func(x: Dictionary) -> bool: return x.id == "lights" and not x.good)
	for back: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			if broken and back < 0.0 and side > 0.0:
				continue
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2.ONE * (0.75 if back < 0.0 else 0.45)
			m.mesh = q
			m.material_override = _glow(Color(1.0, 0.95, 0.78) if back < 0.0 else Color(1.0, 0.16, 0.1))
			m.position = Vector3(side * (p.width * 0.5 - 0.24), 0.82, back * (p.length * 0.5 + 0.06))
			p.add_child(m)
			_lamps.append(m)


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.gradient = Gradient.new()
	t.gradient.offsets = [0.0, 0.25, 1.0]
	t.gradient.colors = [Color.WHITE, Color(c, 0.75), Color(c, 0.0)]
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


func _clear_lamps() -> void:
	for m in _lamps:
		if is_instance_valid(m):
			m.queue_free()
	_lamps.clear()


func _to_result() -> void:
	if state != SCENE or _steps[_step].id == "result":
		return
	if _inside:
		_look_in(false)
	for x in rows:
		x["seen"] = true
	_light_up()
	_step = _steps.size() - 2
	var o: Array = officers()
	if not o.is_empty():
		o[0].global_position = _base * Vector3(_main.player.width * 0.5 + 0.75, 0, -1.0)
		_face(o[0], _base.basis * Vector3(-1, 0, 0))
	_next()


func _result() -> void:
	_skip.visible = false
	var sum := fines()
	var many: int = _main.trip.overload()
	if sum == 0:
		_says.text = "\"Everything is in order. Safari njema!\""
		_main.trip.comfort = minf(100.0, _main.trip.comfort + CALM)
	elif many > 0:
		_says.text = "\"%s must get off here, and this is your receipt. Safety first.\"" % ("One passenger" if many == 1 else "%d passengers" % many)
	else:
		_says.text = "\"This is your receipt. Put it right before the next trip, sawa?\""
	_draw(true)
	_main.sfx.play("win" if sum == 0 else "slap")


## The officer's list, which becomes the receipt.
func _draw(receipt: bool) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	CareerUi.text(_box, "Receipt" if receipt and fines() > 0 else "Police check", 30, CareerUi.YELLOW)
	for x in rows:
		var seen: bool = x.get("seen", false)
		var r := HBoxContainer.new()
		_box.add_child(r)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(v)
		CareerUi.text(v, x.name, 23, Color.WHITE if seen else Color(1, 1, 1, 0.45))
		if seen:
			CareerUi.text(v, x.state, 19, CareerUi.SOFT if x.good else CareerUi.BAD)
			CareerUi.text(r, "OK" if x.good else CareerUi.ksh(x.fine), 24, CareerUi.GOOD if x.good else CareerUi.BAD)
	if receipt:
		var r := HBoxContainer.new()
		_box.add_child(r)
		CareerUi.text(r, "To pay after the trip" if fines() > 0 else "Nothing to pay", 25, CareerUi.YELLOW).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if fines() > 0:
			CareerUi.text(r, CareerUi.ksh(fines()), 27, CareerUi.YELLOW)
		_go = CareerUi.button(_box, "Drive on", release, true, 27)
		_go.custom_minimum_size = Vector2(0, 76)
	Help.grow(_box, 560.0)
	_list.reset_size()


## The camera of the scene. True when it has placed it.
func film(cam: Camera3D) -> bool:
	if state != SCENE:
		return false
	if _inside:
		_cabin.place(cam, _main.player._body, 0.34)
		return true
	cam.h_offset = 0.0
	cam.set_perspective(52.0, 0.05, 420.0)
	var drift := _base.basis * Vector3(0.10, 0.0, 0.05) * minf(_t, 6.0)
	cam.position = _cam_from + drift
	cam.look_at(_cam_at)
	# The list covers the right of the screen.
	cam.h_offset = 0.55
	return true


# ---- Driving on

## The officer steps back and waves the car on.
func release() -> void:
	if state != SCENE:
		return
	var p: Player = _main.player
	_get_off()
	_end_scene()
	state = LEAVING
	_t = 0.0
	var o: Array = officers()
	if not o.is_empty():
		o[0].global_position = _base * Vector3(-p.width * 0.5 - 0.7, 0, -p.length * 0.5 - 2.6)
		_face(o[0], _base.basis * Vector3(0.35, 0, 1))
		Vehicles.act(o[0], "go")
		o[1].global_position = _base * Vector3(2.9, 0, p.length * 0.5 + 4.0)
		Vehicles.act(o[1], "flag")
	if _main.state == _main.CONDUCTING:
		_main.conductor.visible = true
		_main.conductor.look_outside(_was_outside)
		_main.conductor.stopped(fines(), rows)
	else:
		_main.hud._game.visible = true
		_main.hud.say("The officer waves you on. Safari njema!" if fines() == 0 else "The officer waves you on.", true)


## Those who stood get out and walk to the side.
func _get_off() -> void:
	if _main.trip.overload() == 0:
		return
	var n := 0
	for a: Dictionary in _main.trip.let_off():
		var who := Vehicles.person(_main.trip.rng)
		if a.get("look"):
			who.mesh = a.look
		_main.trip.add_child(who)
		who.global_position = _base * Vector3(-_main.player.width * 0.5 - 0.6, 0, 0.4)
		var to := _base * Vector3(-_main.player.width * 0.5 - 2.4 - 0.5 * (n % 2), 0, -0.6 + n * 0.8)
		_face(who, to - who.global_position)
		Vehicles.act(who, "walk", 1.3)
		var tw := who.create_tween()
		tw.tween_interval(n * 0.5)
		tw.tween_property(who, "global_position", to, 1.6)
		tw.tween_callback(Vehicles.act.bind(who, "talk"))
		tw.tween_interval(12.0)
		tw.tween_callback(who.queue_free)
		n += 1


func _end_scene() -> void:
	if _inside:
		_look_in(false)
	if state == SCENE:
		_hide_all()
		_main.cam.set_perspective(62.0, 0.05, 420.0)
		_main.cam.h_offset = 0.0


## The officers look after you, then go back to their post.
func _leave(dt: float, p: Player) -> void:
	_t += dt
	if _t > 1.2:
		_clear_lamps()
	if p.d > -8.0 or p.s > Route.POLICE_S + 40.0:
		_main.rules.guided = false
	var o: Array = officers()
	if o.is_empty():
		state = OFF
		return
	if p.s > Route.POLICE_S + 14.0 and not _done.has("back"):
		_done["back"] = true
		Vehicles.act(o[1], "idle")
		o[1].global_position = _main.route.point(Route.POLICE_S - 5.4, -9.6)
		_path.assign([_main.route.point(Route.POLICE_S - 4.2, -9.6)])
		Vehicles.act(o[0], "walk", PACE)
	if _done.has("back") and (_path.is_empty() or _walk(o[0], dt)):
		Vehicles.act(o[0], "idle")
		state = OFF
