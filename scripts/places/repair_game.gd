class_name RepairGame
extends CanvasLayer
## Three short jobs done by hand: change a tyre, fill a hot engine with water, tie up an exhaust.

signal done(mistakes: int, seconds: float)
signal sound(name: String)

const TITLES := {"tyre": "Change the tyre", "engine": "Cool the engine", "exhaust": "Tie the exhaust"}
const HELP := {
	"tyre": "Tap the yellow nut. Always go across the wheel, so it sits straight.",
	"engine": "Hold the bottle to pour. Let go when the water is in the green.",
	"exhaust": "Tap when the wire is over the green mark. Three turns hold it.",
}
const NUTS := [0, 2, 4, 1, 3]       # across the wheel each time
const FULL := 0.86                 # the water should end between LOW and FULL
const LOW := 0.72

var kind := ""
var mistakes := 0
var seconds := 0.0
var turn := 0                # nuts turned, or knots tied
var water := 0.0
var pouring := false
var _pic: Control
var _over := false


func start(what: String) -> void:
	kind = what
	layer = 4
	var back := ColorRect.new()
	back.color = Color(Hud.INK, 0.72)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 40.0
	v.offset_bottom = -30.0
	v.add_theme_constant_override("separation", 8)
	back.add_child(v)
	for line: Array in [[TITLES[what], 42, CareerUi.YELLOW], [HELP[what], 25, Color.WHITE]]:
		CareerUi.text(v, line[0], line[1], line[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pic = Control.new()
	_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pic.draw.connect(_draw_job)
	_pic.gui_input.connect(_on_input)
	v.add_child(_pic)


func _process(dt: float) -> void:
	if _over:
		return
	seconds += dt
	if pouring:
		water = minf(1.0, water + dt * 0.34)
	_pic.queue_redraw()


## Where the wire is on its bar, from -1 to 1.
func wire() -> float:
	return sin(seconds * (2.2 + turn * 0.7))


func mark() -> float:
	return [0.25, -0.45, 0.6][mini(turn, 2)]


func nut_at(i: int) -> Vector2:
	return _pic.size * 0.5 + Vector2.UP.rotated(i * TAU / 5.0) * 82.0


func _on_input(e: InputEvent) -> void:
	if _over or not e is InputEventScreenTouch:
		return
	match kind:
		"tyre":
			if e.pressed:
				for i in 5:
					if e.position.distance_to(nut_at(i)) < 40.0:
						_step(i == NUTS[turn % 5], 10)
						return
		"engine":
			if e.pressed:
				pouring = true
			elif pouring:
				pouring = false
				if water > FULL:
					water = 0.45
					_step(false, 1)
				elif water >= LOW:
					_step(true, 1)
		"exhaust":
			if e.pressed:
				_step(absf(wire() - mark()) < 0.2, 3)


func _step(right: bool, needed: int) -> void:
	if not right:
		mistakes += 1
		sound.emit("crash")
		return
	turn += 1
	sound.emit("door")
	if turn >= needed:
		_over = true
		_pic.queue_redraw()
		get_tree().create_timer(0.5).timeout.connect(func() -> void: done.emit(mistakes, seconds))


func _draw_job() -> void:
	var c := _pic.size * 0.5
	var grey := Color("aab0b8")
	var green := Color("4fae78")
	match kind:
		"tyre":
			_pic.draw_circle(c, 205.0, Color("1a1b1e"))
			_pic.draw_arc(c, 190.0, 0.0, TAU, 72, Color("2c2e33"), 12.0, true)
			_pic.draw_circle(c, 138.0, Color("7d848d"))
			_pic.draw_circle(c, 126.0, grey if turn < 5 else Color("c4c9d0"))
			for i in 5:
				_pic.draw_circle(c + Vector2.UP.rotated((i + 0.5) * TAU / 5.0) * 98.0, 17.0, Color("33363c"))
			_pic.draw_circle(c, 32.0, Color("5b626b"))
			for i in 5:
				var p := nut_at(i)
				# The first round takes the nuts off, the second puts them on the spare.
				var moved: bool = NUTS.find(i) < turn % 5 or _over
				var on := moved == (turn >= 5)
				var next: bool = not _over and i == NUTS[turn % 5]
				_pic.draw_circle(p, 27.0, Hud.YELLOW if next else Color("3b3f46"))
				var six := PackedVector2Array()
				for k in 6:
					six.append(p + Vector2.RIGHT.rotated(k * TAU / 6.0 + (0.5 if on else 0.0)) * 18.0)
				_pic.draw_colored_polygon(six, Color("e4e7eb") if on else Color("1f2125"))
		"engine":
			var tank := Rect2(c + Vector2(-90, -190), Vector2(180, 370))
			_pic.draw_rect(tank.grow(8.0), Color("5b626b"))
			_pic.draw_rect(tank, Color("1d2025"))
			_pic.draw_rect(Rect2(tank.position.x, tank.end.y - tank.size.y * FULL, tank.size.x, tank.size.y * (FULL - LOW)), Color(green, 0.55))
			_pic.draw_rect(Rect2(tank.position.x, tank.end.y - tank.size.y * water, tank.size.x, tank.size.y * water), Color(0.33, 0.62, 0.86, 0.75))
			var b := c + Vector2(150, -150)
			_pic.draw_set_transform(b, -1.9 if pouring else -0.5)
			_pic.draw_rect(Rect2(-24, -60, 48, 110), Color("6fb1dd"))
			_pic.draw_rect(Rect2(-11, -84, 22, 26), Color("2f6fa8"))
			_pic.draw_set_transform(Vector2.ZERO)
			if pouring:
				_pic.draw_line(b + Vector2(-80, 26), Vector2(c.x + 40, tank.end.y - tank.size.y * water), Color("7fc0ea"), 9.0)
			for i in 3:
				var up := fposmod(seconds * 46.0 + i * 40.0, 120.0)
				_pic.draw_circle(c + Vector2(-50 + i * 45 + sin(seconds * 3.0 + i) * 8.0, -200.0 - up), 13.0 + up * 0.14, Color(1, 1, 1, 0.24 * (1.0 - up / 120.0) * (1.0 - water)))
		"exhaust":
			_pic.draw_line(c + Vector2(-330, -70), c + Vector2(330, -70 + (0 if turn > 2 else 40 - turn * 14)), Color("7d848d"), 46.0)
			for i in turn:
				_pic.draw_arc(c + Vector2(-140 + i * 140, -66), 42.0, 0.0, TAU, 28, Color("e0a93a"), 7.0, true)
			var bar := Rect2(c + Vector2(-300, 70), Vector2(600, 44))
			_pic.draw_rect(bar.grow(4.0), Color("5b626b"))
			_pic.draw_rect(bar, Color("1d2025"))
			_pic.draw_rect(Rect2(c.x + (mark() - 0.2) * 300.0, bar.position.y, 120.0, 44.0), green)
			_pic.draw_rect(Rect2(c.x + wire() * 300.0 - 5.0, bar.position.y - 12.0, 10.0, 68.0), Hud.YELLOW)
