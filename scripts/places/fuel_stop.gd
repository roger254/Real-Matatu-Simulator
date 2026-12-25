class_name FuelStop
extends Node3D
## The pump at the front end of a stage bay, and what happens there: the car rolls up to it, the engine goes off, the
## attendant brings the nozzle, the numbers run, and the engine starts again. The clock of the trip runs on meanwhile.

enum { OFF, ROLL, BRING, FILL, BACK }

const AT := 12.5             # metres past the middle of the stage
const SIDE := -13.1          # the pump, from the middle of the road
const LANE := -10.2          # where the car stands
const ROLL_SPEED := 4.0
const WALK := 1.5
const TANK_TIME := 9.0       # seconds for a whole tank
const SHORTEST := 2.5
const BESIDE := Vector3(-0.42, 0, -0.5)     # where the attendant stands, from the filler cap
const TIN := Color("e9e6dc")
const GREEN := Color("0f6b4a")

var state := OFF
var _main: Node
var _fuel: FuelPrices
var _pumps := {}             # stage -> {men, base}: who works there, and where the pump stands
var _here := {}
var _station := {}
var _stage := 0
var _pays := true
var _want := 0.0             # litres
var _got := 0.0
var _cost := 0.0
var _owed := 0
var _rate := 1.0
var _t := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _long := 1.0
var _beat := 0.0
var _hose: Node3D
var _layer: CanvasLayer
var _name: Label
var _sum: Label
var _litres: Label
var _clock: Label
var _bar: Hud.FuelBar
var _enough: Button


func setup(m: Node, f: FuelPrices) -> void:
	_main = m
	_fuel = f
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	var pc := PanelContainer.new()
	var st := Board.page(18.0)
	st.bg_color.a = 0.92
	pc.add_theme_stylebox_override("panel", st)
	pc.offset_left = 28.0
	pc.offset_top = 28.0
	_layer.add_child(pc)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 330.0
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	_name = CareerUi.text(v, "", 24, Color.WHITE)
	_sum = CareerUi.text(v, "", 40, CareerUi.YELLOW)
	Board.head(_sum, 48)
	_litres = CareerUi.text(v, "", 24, Color.WHITE)
	_bar = Hud.FuelBar.new()
	_bar.custom_minimum_size = Vector2(0, 26)
	v.add_child(_bar)
	_clock = CareerUi.text(v, "", 20, CareerUi.SOFT)
	_enough = CareerUi.button(v, "That is enough", enough, false, 23)
	_enough.custom_minimum_size.y = 62.0
	_layer.visible = false


func busy() -> bool:
	return state != OFF


## A new road: the old pumps are gone with it.
func clear() -> void:
	state = OFF
	_pumps.clear()
	_here = {}
	_drop_hose()


func _process(_dt: float) -> void:
	_layer.visible = busy() and _main.state == _main.DRIVING


# ---- The forecourt

func _basis(s: float) -> Basis:
	return Basis(Vector3.UP, _main.route.yaw_at(s))


func build(stage: int, title: String) -> void:
	var r: Route = _main.route
	var s: float = Route.STAGE_S[stage] + AT
	var b := _basis(s)
	var base := r.point(s, SIDE, 0.16)
	var paint := Mats.plain("place_paint", 0.6)
	var steel := Mats.plain("place_steel", 0.4, 0.6)
	var stone := Mats.surface("concrete")
	var k := Kit.new()
	k.box(stone, base + Vector3(0, 0.07, 0), Vector3(0.9, 0.16, 3.6), b, 0.5, Color(0.9, 0.9, 0.9))
	# The pump: a body, a band in the colour of the station, a dark face with the numbers, and the holder of the nozzle.
	k.box(paint, base + Vector3(0, 0.85, 0), Vector3(0.5, 1.4, 0.85), b, 0.5, TIN)
	k.box(paint, base + Vector3(0, 1.68, 0), Vector3(0.54, 0.3, 0.9), b, 0.5, GREEN)
	for side: float in [-1.0, 1.0]:
		k.box(paint, base + b * Vector3(side * 0.255, 1.22, 0), Vector3(0.02, 0.36, 0.6), b, 0.5, Color("15181c"), false)
		k.box(CarLook.light(Color("ffb45a"), 0.9), base + b * Vector3(side * 0.267, 1.27, 0), Vector3(0.004, 0.09, 0.42), b, 0.5, Color.WHITE, false)
	k.box(steel, base + b * Vector3(0.02, 1.0, 0.46), Vector3(0.12, 0.34, 0.08), b, 0.5, Color("2b2e33"), false)
	# Two posts carry a roof that reaches over the car.
	for z: float in [-1.6, 1.6]:
		k.cyl(steel, base + b * Vector3(-0.75, 0, z), base + b * Vector3(-0.75, 4.35, z), 0.09, 0.09, 10, Color("d9dbdd"))
	var roof := base + b * Vector3(1.2, 4.5, 0)
	k.box(paint, roof, Vector3(5.2, 0.34, 5.0), b, 0.5, TIN, false)
	for z: float in [-2.51, 2.51]:
		k.box(paint, roof + b * Vector3(0, 0, z), Vector3(5.24, 0.44, 0.04), b, 0.5, GREEN, false)
	for x: float in [-2.61, 2.61]:
		k.box(paint, roof + b * Vector3(x, 0, 0), Vector3(0.04, 0.44, 5.06), b, 0.5, GREEN, false)
	for z: float in [-1.2, 1.2]:
		k.box(CarLook.light(Color("fff4dc"), 1.0), roof + b * Vector3(0.6, -0.175, z), Vector3(1.1, 0.02, 0.3), b, 0.5, Color.WHITE, false)
	_fuel.hub.props.add_child(k.node())
	var l := Label3D.new()
	l.text = title
	l.font_size = 60
	l.pixel_size = 0.0052
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.transform = Transform3D(b, roof + b * Vector3(0, 0, 2.54))
	l.visibility_range_end = 90.0
	_fuel.hub.props.add_child(l)
	var man := MeshInstance3D.new()
	man.mesh = Vehicles.mesh("people", "p4")
	man.material_override = Mats.people()
	man.set_meta("who", "p4")
	man.position = _rest(base, b)
	man.rotation.y = r.yaw_at(s) - PI * 0.5
	man.visibility_range_end = 95.0
	_fuel.hub.props.add_child(man)
	Vehicles.act(man, "idle")
	_pumps[stage] = {"man": man, "base": base, "basis": b}


## Where the attendant waits, beside the pump.
func _rest(base: Vector3, b: Basis) -> Vector3:
	return base + b * Vector3(0.1, 0.0, 1.05)


# ---- Filling up

func start(stage: int, station: Dictionary, litres: float, pays: bool) -> void:
	if busy() or not _pumps.has(stage) or litres <= 0.0:
		return
	var p: Player = _main.player
	state = ROLL
	_here = _pumps[stage]
	_stage = stage
	_station = station
	_pays = pays
	_want = litres
	_got = 0.0
	_cost = 0.0
	_owed = 0
	_t = 0.0
	_from = Vector2(p.s, p.d)
	_to = Vector2(Route.STAGE_S[stage] + AT, LANE)
	_long = maxf(1.2, _from.distance_to(_to) / ROLL_SPEED * 1.5)
	_rate = _fuel.holds() / TANK_TIME
	if _want / _rate < SHORTEST:
		_rate = _want / SHORTEST
	_name.text = station.name
	_enough.visible = false
	_show()
	_fuel.allow()


## The player has seen enough numbers run.
func enough() -> void:
	if state == FILL:
		_want = _got


## Every moment of a drive. True when the car stands at the pump and must not be driven.
func step(dt: float) -> bool:
	if not busy():
		return false
	_main.hud._game.visible = false
	var p: Player = _main.player
	_t += dt
	match state:
		ROLL:
			var k := minf(_t / _long, 1.0)
			var at := _from.lerp(_to, smoothstep(0.0, 1.0, k))
			p.glide(at.x, at.y, (at.x - p.s) / dt if k < 1.0 else 0.0, dt)
			_main.sfx.engine(true, absf(p.speed), k < 0.5)
			if k >= 1.0:
				p.running = false
				_main.sfx.engine(false)
				_main.sfx.play("engine_off")
				_go(BRING)
		BRING:
			if _walk(_rest(_here.base, _here.basis), _cap() + _here.basis * BESIDE, dt):
				_face(_here.man, _cap())
				Vehicles.act(_here.man, "write")
				_enough.visible = true
				_go(FILL)
			_draw_hose(_hand())
		FILL:
			_pour(dt)
			if _got >= _want - 0.0001:
				_enough.visible = false
				_go(BACK)
		BACK:
			if _walk(_cap() + _here.basis * BESIDE, _rest(_here.base, _here.basis), dt):
				_done()
				return true
			_draw_hose(_hand())
	_show()
	return true


func _go(next: int) -> void:
	state = next
	_t = 0.0


func _pour(dt: float) -> void:
	var some := minf(_rate * dt, _want - _got)
	_got += some
	_cost += _fuel.fill(some, _station.price, _pays)
	if roundi(_cost) > _owed:
		_fuel.owe(roundi(_cost) - _owed)
		_owed = roundi(_cost)
	_draw_hose(_cap())
	_beat -= dt
	if _beat <= 0.0:
		_beat = 0.16
		_main.sfx.play("pump")


func _done() -> void:
	state = OFF
	_drop_hose()
	Vehicles.act(_here.man, "idle")
	_here.man.rotation.y = _main.route.yaw_at(_main.player.s) - PI * 0.5
	var p: Player = _main.player
	p.speed = 0.0
	p.running = true
	_main.sfx.play("starter")
	_main.hud._game.visible = true
	_main.hud.say("%.1f litres filled up. Twende!" % _got if not _pays or _owed == 0 else "%.1f litres for KSh %s. Twende!" % [_got, Career.cash(_owed)], true)
	_fuel.hub.save()


func _show() -> void:
	var price := "The owner pays"
	if _pays:
		price = "KSh %s" % Career.cash(_owed)
	_sum.text = price
	_litres.text = "%.1f litres" % _got + (" at KSh %d" % _station.price if _pays else "")
	_bar.show_share(_fuel.share(), _fuel.low())
	var t: Trip = _main.trip
	_clock.visible = not t.due.is_empty()
	var left := int(ceilf(t.time_left()))
	_clock.text = "On time, %d:%02d left" % [left / 60, left % 60] if left >= 0 else "Late by %d:%02d" % [-left / 60, -left % 60]


# ---- The attendant and the hose

## The filler cap, on the pump's side of the car behind the door.
func _cap() -> Vector3:
	var p: Player = _main.player
	return p.global_transform * Vector3(-p.width * 0.5 - 0.02, 0.95, p.length * 0.24)


## The attendant's hand while walking.
func _hand() -> Vector3:
	return _here.man.global_position + _here.man.global_basis * Vector3(0.2, 0.95, -0.3)


func _walk(a: Vector3, b: Vector3, dt: float) -> bool:
	var man: MeshInstance3D = _here.man
	a.y = _here.base.y
	b.y = _here.base.y
	if _t <= dt * 1.5:
		Vehicles.act(man, "walk", WALK)
	_face(man, b)
	var k := minf(_t * WALK / maxf(a.distance_to(b), 0.1), 1.0)
	man.global_position = a.lerp(b, k)
	return k >= 1.0


func _face(man: Node3D, at: Vector3) -> void:
	var to := at - man.global_position
	if Vector2(to.x, to.z).length() > 0.05:
		man.global_rotation.y = atan2(-to.x, -to.z)


func _drop_hose() -> void:
	if is_instance_valid(_hose):
		_hose.queue_free()
	_hose = null


## A black hose that hangs between the pump and the nozzle.
func _draw_hose(to: Vector3) -> void:
	if state == FILL and is_instance_valid(_hose) and _hose.get_meta("to", Vector3.INF).distance_to(to) < 0.02:
		return
	_drop_hose()
	var k := Kit.new()
	var rubber := Mats.plain("pit_hard", 0.75)
	var from: Vector3 = _here.base + _here.basis * Vector3(0.1, 1.55, 0.46)
	var last := from
	for i in 12:
		var t := (i + 1) / 12.0
		var next := from.lerp(to, t) - Vector3(0, 2.6 * t * (1.0 - t), 0)
		next.y = maxf(next.y, _here.base.y + 0.03)
		k.cyl(rubber, last, next, 0.022, 0.022, 7, Color("17181b"), 0.5, false)
		last = next
	var way: Vector3 = _here.basis.x
	k.cyl(Mats.plain("place_steel", 0.4, 0.6), to, to + way * 0.14, 0.016, 0.012, 7, Color("c9ccd0"))
	k.box(Mats.plain("place_paint", 0.6), to - way * 0.05, Vector3(0.16, 0.06, 0.05), _here.basis, 0.5, Color("b3261d"), false)
	_hose = k.node(false)
	_hose.set_meta("to", to)
	add_child(_hose)


## The camera looks at the pump and the car from the road, a little ahead. False when nothing happens here.
func film(cam: Camera3D) -> bool:
	if not busy() or _here.is_empty():
		return false
	var b: Basis = _here.basis
	var c: Vector3 = _here.base + b * Vector3(1.5, 0, 0)
	cam.fov = 50.0
	cam.h_offset = 0.0
	cam.position = c + b * Vector3(-0.7 + 0.2 * sin(_t * 0.3), 2.0, 6.4)
	cam.look_at(c + b * Vector3(-0.9, 1.0, 0.0))
	return true
