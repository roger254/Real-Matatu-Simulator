class_name Coach
extends CanvasLayer
## Otis explains the game while it is played: a small plate with his words, and a big arrow to the thing he means.
## Everything else on the screen goes darker meanwhile, less on a road that keeps moving.
## The buttons are read in _input like the driving buttons, so a thumb can stay on the pedal.

const REST := 9.0             # seconds between two lessons on the road
const A_DAY := 2              # lessons for one trip, after the first one, besides those that can not wait
const LONGEST := 14.0         # a lesson that needs nothing goes by itself
const WIDE := 560.0
const DARK := 0.52            # how dark the rest goes while the game waits
const DUSK := 0.32            # and while it goes on
const ARROW := 136.0          # how long the arrow is

var main: Node
var lesson := ""
var _root: Control
var _dim: ColorRect
var _light: Control
var _box: PanelContainer
var _words: Label
var _sawa: Button
var _more: Button
var _face: TextureRect
var _time := 0.0
var _rest := 0.0
var _today := 0
var _state := -1
var _told := {}               # buttons the player pressed while a lesson was up


func setup(m: Node) -> void:
	main = m
	layer = 4
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.material = ShaderMaterial.new()
	_dim.material.shader = preload("res://shaders/spotlight.gdshader")
	_root.add_child(_dim)
	_light = Control.new()
	_light.set_anchors_preset(Control.PRESET_FULL_RECT)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.draw.connect(_draw_light)
	_root.add_child(_light)
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Board.plate(14.0))
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	_box.add_child(h)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(92, 104)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(_face)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	CareerUi.text(v, "Otis", 26, Board.RED)
	_words = CareerUi.text(v, "", 22, Board.INK, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_more = CareerUi.button(row, "", _second, false, 21)
	_sawa = CareerUi.button(row, "Sawa", understood, true, 23)
	for b: Button in [_more, _sawa]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	main.hud.horn_pressed.connect(func() -> void: _told["horn"] = true)
	main.hud.radio_pressed.connect(func() -> void: _told["radio"] = true)


func journey() -> Journey:
	return main.career.journey


## Otis stays away in tests, when the game drives itself, and when the player wants no explanations.
func quiet() -> bool:
	return journey().off or not Journey.in_tests and (main._auto != null or Career.test_path != "")


func showing() -> bool:
	return lesson != ""


## The drive waits while the player reads.
func holding() -> bool:
	return lesson != "" and Lessons.ALL[lesson].get("stop", false)


## The first people a new conductor serves have all the time in the world.
func patient() -> bool:
	return not quiet() and main.career.shifts == 0 and main.conductor.asked < 3


## The very first shift and the very first trip are only the work itself. Police checks, requests, people for other
## roads and the back road come with the second ones.
func calm() -> bool:
	return not quiet() and (main.career.trips == 0 if main.career.licensed else main.career.shifts == 0)


## Where we are, in the words of the lessons, or nothing when something else is on the screen.
func _where() -> String:
	if main.controls_ui.is_open() or main.help_ui.is_open() or main.area.is_open() or main.replay_ui.is_open() or main.replay.playing or main.music_ui.is_open() or main.shop.is_open() \
			or (main.tester != null and main.tester.is_open()):
		return ""
	if main.state == main.CONDUCTING:
		return "" if main.police.busy() else "shift"
	if main.state == main.DRIVING:
		if main.opening:
			return "dream"
		if main.police.busy() or main._crews > 0 or main.places.tests.running >= 0:
			return ""
		return "roam" if main.roam else "drive"
	if main.state == main.MENU and main.career_ui.visible and not main.menu.is_open() and not main.garage.visible and main.career_ui._quiz.is_empty() and not main.career_ui.dreaming:
		return "menu"
	return ""


## The first shift starts without the choices that can cost money. Called by _process, and once by main when a shift starts.
func _choices() -> void:
	if main.state == main.CONDUCTING:
		var brave: bool = quiet() or main.career.shifts > 0
		main.conductor._stand.visible = brave
		main.conductor._hurry.visible = brave


func _process(dt: float) -> void:
	_choices()
	# Two things to read at the same place are one too many.
	main.hud._msg.self_modulate.a = 0.0 if _root.visible else 1.0
	var where := _where()
	if main.state != _state:
		if main.state in [main.DRIVING, main.CONDUCTING] and _state != main.PAUSED and _state != main.TURNING or main.state == main.MENU:
			_today = 0
			_rest = 0.8
		_state = main.state
	if lesson != "":
		if quiet():
			_close()
		elif where != Lessons.ALL[lesson].at:
			# Something else came up. It is told again later.
			_root.visible = false
			if where != "" or main.state in [main.RESULT, main.MENU]:
				_close()
		else:
			_keep(dt)
		return
	if where == "" or quiet():
		return
	_rest -= dt
	for id: String in Lessons.ALL:
		var l: Dictionary = Lessons.ALL[id]
		if l.at != where or journey().known.has(id) or (_rest > 0.0 and not (l.get("soon", false) and _rest < REST - 1.5)):
			continue
		if where == "drive" and main.career.trips > 0 and _today >= A_DAY and not l.get("soon", false):
			continue
		if where == "menu" and _today >= 2:
			continue
		if Lessons.now(id, main):
			say(id)
			return


func say(id: String) -> void:
	lesson = id
	_time = 0.0
	if not Lessons.ALL[id].get("soon", false):
		_today += 1
	_told.clear()
	var l: Dictionary = Lessons.ALL[id]
	if _face.texture == null:
		_face.texture = _portrait()
	_words.text = Lessons.words(id, main)
	_sawa.text = "Close" if l.has("go") else "Sawa"
	_sawa.visible = not l.has("until")
	_more.visible = l.has("go") or id in ["gas", "home", "call"]
	_more.text = "Show me" if l.has("go") else "No tips, I know this"
	_words.get_parent().get_child(-1).visible = _sawa.visible or _more.visible
	_box.custom_minimum_size.x = 420.0 if l.at == "menu" and not main.career_ui.lobby.on() else WIDE
	Help.grow(_box)
	_root.visible = true
	if holding():
		main.sfx.engine(false)
	_put()


func _keep(dt: float) -> void:
	_root.visible = true
	_time += dt
	_put()
	_light.queue_redraw()
	var l: Dictionary = Lessons.ALL[lesson]
	var until: String = l.get("until", "")
	if until != "" and _time > 0.8 and (_told.has(until) or Lessons.did(until, main)):
		understood()
	elif _time > LONGEST and l.at != "menu" and not holding():
		understood()
	elif l.at == "menu" and not Lessons.now(lesson, main):
		_close()


## The lesson is over and never comes back.
func understood() -> void:
	if lesson == "":
		return
	journey().known[lesson] = true
	var at: String = Lessons.ALL[lesson].at
	_close()
	_rest = 0.9 if at == "dream" else 0.6 if at == "menu" else 3.0 if at == "shift" else REST
	if at != "dream":
		main.career.store()


func _close() -> void:
	lesson = ""
	_root.visible = false


func _second() -> void:
	var l: Dictionary = Lessons.ALL[lesson]
	if l.has("go"):
		understood()
		main.career_ui.open(l.go)
	else:
		journey().off = true
		_close()
		main.career.store()
		if main.opening:
			main.hud.say("You can turn Otis's tips on again in Settings.", true)


func _input(e: InputEvent) -> void:
	if not _root.visible or not e is InputEventScreenTouch or not e.pressed:
		return
	for b: Button in [_sawa, _more]:
		if b.is_visible_in_tree() and b.get_global_rect().grow(6.0).has_point(e.position):
			get_viewport().set_input_as_handled()
			b.pressed.emit()
			return
	if _box.get_global_rect().has_point(e.position):
		get_viewport().set_input_as_handled()


# ---- Where things are

## The part of the screen a lesson talks about, or an empty one when it is not there. All names are kept here.
func spot(what: String) -> Rect2:
	var h: Hud = main.hud
	var g: ConductorGame = main.conductor
	match what:
		"gas", "brake", "hand", "engine", "horn", "radio", "pause", "more", "round": return _of(h._pads[what])
		"steer":
			return Rect2() if Controls.working() == "tilt" else _of(h._pads["wheel"]) if Controls.working() == "wheel" else _of(h._pads["left"]).merge(_of(h._pads["right"]))
		"signals": return _of(h._pads["signal_l"]).merge(_of(h._pads["signal_r"]))
		"seats": return _of(h._seats)
		"money": return _of(h._target).merge(_of(h._money))
		"next": return _of(h._next.get_parent())
		"comfort": return _of(h._comfort_row)
		"speed": return _of(h._speed).merge(_of(h._limit))
		"fuel": return _of(h._fuel)
		"offer": return _of(h._offer)
		"map": return _of(main.mini)
		"place": return _of(main.places.card)
		"police": return _of(main.police._ask)
		"wrong": return _of(main.trip.riders._panel) if main.trip.riders else Rect2()
		"ask":
			for x: TripExtra in main.trip.extras:
				if x is Requests:
					return _of(x._box.get_parent())
		"fares": return _of(g._panel)
		"brave": return _of(g._stand).merge(_of(g._hurry))
		"tags", "owed", "leaving":
			for q in g.queue:
				if g.tags.has(q.seat) and (what == "tags" or what == "owed" and q.owed or what == "leaving" and q.dest <= main.trip.next_stage):
					return _of(g.tags[q.seat])
		"objective": return _lobby("Go")
	if what.begins_with("tab:"):
		var page := what.trim_prefix("tab:")
		return _lobby("Go" if page == "buy" else "Who" if page == "record" else page) if main.career_ui.lobby.on() else _of(main.career_ui.tab_buttons.get(page))
	return Rect2()


## The lobby makes its buttons again each time it is drawn, so they are looked up by name.
func _lobby(called: String) -> Rect2:
	return _of(main.career_ui.lobby.find_child(called, true, false)) if main.career_ui.lobby.on() else Rect2()


func _of(c: Variant) -> Rect2:
	return c.get_global_rect() if is_instance_valid(c) and c is Control and c.is_visible_in_tree() else Rect2()


## The plate stands where it hides neither the road nor what it points at.
func _put() -> void:
	var screen := _root.size
	var at: String = Lessons.ALL[lesson].at
	_box.reset_size()
	var sz := _box.size
	var target := spot(Lessons.ALL[lesson].spot)
	var spots: Array[Vector2] = [Vector2((screen.x - sz.x) * 0.5, 196.0), Vector2((screen.x - sz.x) * 0.5, screen.y - sz.y - 130.0), Vector2((screen.x - sz.x) * 0.5, screen.y - sz.y - 20.0), Vector2(360.0, 300.0)]
	if at == "menu":
		spots = [Vector2(screen.x - sz.x - 40.0, 226.0), Vector2(screen.x - sz.x - 40.0, 130.0), Vector2(24.0, screen.y - sz.y - 24.0)]
	elif at == "shift":
		spots = [Vector2(24.0, screen.y - sz.y - 24.0), Vector2(24.0, 90.0)]
	var best := spots[0]
	for s in spots:
		if not Rect2(s, sz).grow(8.0).intersects(target):
			best = s
			break
	_box.position = best.clamp(Vector2(8, 8), (screen - sz - Vector2(8, 8)).max(Vector2(8, 8)))


## The clear spot round a thing: a circle for the round buttons, else a box with round corners.
func _hole(r: Rect2) -> Rect2:
	if not Lessons.ALL[lesson].spot in ROUND:
		return r.grow(10.0)
	var half := maxf(r.size.x, r.size.y) * 0.5 + 10.0
	return Rect2(r.get_center() - Vector2.ONE * half, Vector2.ONE * half * 2.0)


func _draw_light() -> void:
	if lesson == "":
		return
	var r := spot(Lessons.ALL[lesson].spot)
	var there := r.has_area()
	var h := _hole(r) if there else Rect2()
	var corner := h.size.y * 0.5 if Lessons.ALL[lesson].spot in ROUND else 14.0
	var m: ShaderMaterial = _dim.material
	m.set_shader_parameter("area", _light.size)
	m.set_shader_parameter("hole", Vector4(h.position.x, h.position.y, h.size.x, h.size.y))
	m.set_shader_parameter("corner", corner)
	m.set_shader_parameter("dark", (DARK if holding() or there and Lessons.ALL[lesson].at == "menu" else DUSK if there else 0.0) * clampf(_time * 4.0, 0.0, 1.0))
	if not there:
		return
	var beat := 0.5 + 0.5 * sin(_time * 5.0)
	var st := StyleBoxFlat.new()
	st.draw_center = false
	st.set_border_width_all(6)
	st.border_color = Color(Hud.YELLOW, 0.7 + 0.3 * beat)
	st.set_corner_radius_all(int(corner) + 4)
	_light.draw_style_box(st, h.grow(4.0))
	var way := _way(h)
	_arrow(_edge(h, way) - way * (12.0 + 16.0 * beat), way)


## The point where a line through the middle, going this way, enters the clear spot.
func _edge(h: Rect2, way: Vector2) -> Vector2:
	var half := h.size * 0.5
	if Lessons.ALL[lesson].spot in ROUND:
		return h.get_center() - way * half.x
	var far := minf(half.x / absf(way.x) if absf(way.x) > 0.01 else INF, half.y / absf(way.y) if absf(way.y) > 0.01 else INF)
	return h.get_center() - way * far


## Which way the arrow points: it stays on the screen and off Otis's plate, and comes from his side when it can.
func _way(h: Rect2) -> Vector2:
	var all := Rect2(Vector2.ZERO, _light.size).grow(-4.0)
	var plate := Rect2(_box.position, _box.size).grow(6.0)
	var from := (h.get_center() - plate.get_center()).normalized()
	var best := Vector2.DOWN
	var least := INF
	for i in 8:
		var way := Vector2.from_angle(i * PI * 0.25)
		var tip := _edge(h, way) - way * 10.0
		var side := way.orthogonal() * 48.0
		var body := Rect2(tip, Vector2.ZERO)
		for p: Vector2 in [tip - way * 40.0 + side, tip - way * 40.0 - side, tip - way * (ARROW + 18.0) + side * 0.5, tip - way * (ARROW + 18.0) - side * 0.5]:
			body = body.expand(p)
		var off := body.get_area() - body.intersection(all).get_area()
		var cost := off * 3.0 + body.intersection(plate).get_area() * 2.0 - way.dot(from) * 900.0
		if cost < least:
			least = cost
			best = way
	return best


func _arrow(tip: Vector2, way: Vector2) -> void:
	var side := way.orthogonal()
	var neck := tip - way * 66.0
	var tail := tip - way * ARROW
	var shape := PackedVector2Array([tip, neck + side * 52.0, neck + side * 23.0, tail + side * 23.0, tail - side * 23.0, neck - side * 23.0, neck - side * 52.0])
	_light.draw_colored_polygon(shape, Hud.YELLOW)
	shape.append(tip)
	shape.append(shape[1])
	_light.draw_polyline(shape, Hud.INK, 6.0, true)


## Otis himself, photographed once.
func _portrait() -> Texture2D:
	var port := SubViewport.new()
	port.size = Vector2i(184, 208)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f2b632")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe6ee")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	port.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 150, 0)
	sun.light_energy = 1.2
	port.add_child(sun)
	var who := MeshInstance3D.new()
	who.mesh = Vehicles.mesh("people", OTIS)
	who.material_override = Mats.people()
	port.add_child(who)
	Vehicles.act(who, "hold")
	var cam := Camera3D.new()
	port.add_child(cam)
	add_child(port)
	cam.fov = 20.0
	cam.look_at_from_position(Vector3(0.25, 1.62, -1.75), Vector3(0, 1.55, 0))
	return port.get_texture()


const OTIS := "p0"
const ROUND := ["gas", "brake", "hand", "horn", "more", "round"]
