class_name Hud
extends CanvasLayer
## On-screen controls, money and trip information, and the start and result screens.

signal start_pressed
signal horn_pressed
signal camera_pressed
signal pause_pressed
signal squeeze_pressed
signal turn_pressed           # the first button on the traffic report
signal choice_pressed(i: int) # any button on it
signal round_pressed
signal home_pressed
signal radio_pressed
signal engine_pressed
signal signal_pressed(side: int)   # an indicator: -1 left, 1 right
signal counted               # one coin of a sum that is counting up

const INK := Board.INK
const YELLOW := Board.YELLOW

var steer := 0.0
var gas := false
var brake := false
var hand := false

var _root: Control
var _game: Control
var _pads := {}
var _usual := {}              # where each button is until the player moves it: [anchor, offset, size]
var _turn := {}               # the finger on the wheel, and where it came down
var tilting := false          # the phone itself is the wheel
var _offer: Control
var _offer_text: Label
var _offer_button: Button     # the first of the buttons below
var _offer_buttons: Array[Button] = []
var _fade: ColorRect
var _fade_text: Label
var _touch := {}
var _money: Label
var _seats: Label
var _seat_marks: Seats
var _number: Board.Number
var _far: Label
var _dial: PanelContainer
var _limit: LimitSign
var _fuel: FuelBar
var _radio: Label
var _job: Label
var _smooth: Label
var _shown := 0.0             # the money on screen, which runs after the real sum
var _left: Control
var _next: Label
var _clock: Label
var _speed: Label
var _speed_unit: Label
var _comfort: ProgressBar
var _comfort_row: Control
var _comfort_fill: StyleBoxFlat
var _target: Label
var _msg: Label
var _msg_time := 0.0
var _sitting := false         # the driver's view
var _strip: RouteStrip
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _boost: Label             # how much double XP is left


class Pad extends Control:
	var kind := ""
	var down := false
	var turned := 0.0         # the wheel, -1 to 1
	var off := false          # the engine is not running
	var on := false           # the indicators: switched on, the lamp burns, and whether there is a way in
	var lit := false
	var way := GivingWay.OFF

	func _draw() -> void:
		var r := size.x * 0.5
		var c := size * 0.5
		if kind == "pause":
			# The way to everything else, so it is the one button nobody should have to look for.
			draw_style_box(Board.box(YELLOW.darkened(0.2) if down else YELLOW, int(r * 0.22)), Rect2(Vector2.ZERO, size).grow(-r * 0.08))
			for g: float in [-1.0, 1.0]:
				draw_rect(Rect2(c + Vector2(g * r * 0.19 - r * 0.085, -r * 0.5), Vector2(r * 0.17, r * 0.55)), INK)
			draw_string(Board.HEAD, Vector2(0.0, c.y + r * 0.56), tr("Menu"), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(r * 0.5), INK)
			return
		if kind.begins_with("signal"):
			_draw_signal(r, c)
			return
		var w := {"gas": Help.c("8fe0ae"), "brake": Help.c("ff8f84"), "hand": Help.c("ff8f84"), "engine": Help.c("ff8f84" if off else "8fe0ae")}.get(kind, Color.WHITE) as Color
		if kind in ["camera", "radio", "engine"]:
			draw_style_box(Board.box(Color(INK, 0.92 if down else 0.72), int(r * 0.22)), Rect2(Vector2.ZERO, size))
		else:
			draw_circle(c, r, Color(INK, 0.85 if down else 0.5))
			draw_arc(c, r - 2.0, 0, TAU, 64, Color(w, 1.0 if down else 0.78), 3.5, true)
		if kind == "wheel":
			draw_arc(c, r * 0.68, 0, TAU, 48, w, r * 0.13, true)
			for a: float in [0.0, PI * 0.5, PI]:
				draw_line(c, c + Vector2.from_angle(a + turned * 1.6) * r * 0.66, w, r * 0.11, true)
			draw_circle(c, r * 0.2, w)
			return
		var half := r * (0.5 if kind in ["camera", "radio", "engine", "hand", "horn", "more", "round"] else 0.42)
		draw_texture_rect(Board.sign_of({"left": "l", "right": "r", "engine": "power"}.get(kind, kind)), Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, w)


	## The green arrow of a dashboard. Below it, while it is on: go, or wait.
	func _draw_signal(r: float, c: Vector2) -> void:
		draw_style_box(Board.box(Color(INK, 0.92 if down or on else 0.72), int(r * 0.22)), Rect2(Vector2.ZERO, size))
		var says := on and way != GivingWay.OFF
		var mid := c - Vector2(0.0, r * 0.24 if says else 0.0)
		var out := -1.0 if kind == "signal_l" else 1.0
		var arrow := PackedVector2Array()
		for at: Vector2 in [Vector2(0.62, 0.0), Vector2(0.08, -0.46), Vector2(0.08, -0.19), Vector2(-0.56, -0.19), Vector2(-0.56, 0.19), Vector2(0.08, 0.19), Vector2(0.08, 0.46)]:
			arrow.append(mid + Vector2(at.x * out, at.y) * r)
		draw_colored_polygon(arrow, Color("ffa21f") if lit else (Color(1.0, 0.64, 0.12, 0.35) if on else Color.WHITE))
		if says:
			var wait := way == GivingWay.WAIT
			var bar := Rect2(0.0, size.y - r * 0.62, size.x, r * 0.62)
			draw_style_box(Board.box(Help.c("ff8f84") if wait else Help.c("8fe0ae"), int(r * 0.22)), bar)
			draw_string(Board.HEAD, Vector2(0.0, size.y - r * 0.14), tr("Wait") if wait else tr("Go", "indicator"), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(r * 0.52), INK)


## The round red speed limit sign beside the speed.
class LimitSign extends Control:
	var limit := 50:
		set(v):
			if v != limit:
				limit = v
				queue_redraw()

	func _draw() -> void:
		var r := size.x * 0.5
		draw_circle(size * 0.5, r, Color.WHITE)
		draw_arc(size * 0.5, r * 0.86, 0, TAU, 48, Board.RED, r * 0.26, true)
		draw_string(Board.HEAD, Vector2(0.0, size.y * 0.5 + r * 0.34), str(limit), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(r * 0.96), INK)


## How much is in the tank: a pump and ten marks. The last ones turn red.
class FuelBar extends Control:
	const MARKS := 10
	var share := 1.0
	var low := false

	func show_share(v: float, is_low: bool) -> void:
		if ceili(v * MARKS) != ceili(share * MARKS) or is_low != low:
			share = v
			low = is_low
			queue_redraw()

	func _draw() -> void:
		var col := Help.c("ff6a5e") if low else Color.WHITE
		draw_texture_rect(Board.sign_of("fuel"), Rect2(-2.0, 0.0, size.y, size.y), false, col)
		var from := size.y + 6.0
		var w := (size.x - from - 3.0 * (MARKS - 1)) / MARKS
		for i in MARKS:
			draw_rect(Rect2(from + i * (w + 3.0), size.y * 0.5 - 4.0, w, 8.0), col if i < ceili(share * MARKS) else Color(1, 1, 1, 0.22))


## One small mark for each seat, yellow where somebody sits.
class Seats extends Control:
	var all := 14
	var taken := 0

	func show_seats(t: int, a: int) -> void:
		if t != taken or a != all:
			taken = t
			all = maxi(a, 1)
			queue_redraw()

	func _draw() -> void:
		var gap := 3.0
		var w := (size.x - gap * (all - 1)) / all
		for i in all:
			draw_rect(Rect2(i * (w + gap), 0.0, w, size.y), YELLOW if i < taken else Color(1, 1, 1, 0.22))


class RouteStrip extends Control:
	var at := 0.0
	var next := 1
	var stops := []

	func _draw() -> void:
		var y := size.y * 0.5
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(INK, 0.22), 4.0, true)
		draw_line(Vector2(0, y), Vector2(size.x * at, y), Board.RED, 4.0, true)
		for i in stops.size():
			var p := Vector2(size.x * stops[i], y)
			draw_circle(p, 6.0, INK if i >= next else Board.RED)
			draw_circle(p, 3.0, Board.PLATE)
		draw_circle(Vector2(size.x * at, y), 8.0, YELLOW)
		draw_arc(Vector2(size.x * at, y), 8.0, 0, TAU, 24, INK, 2.0, true)


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_game = Control.new()
	_game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_game)

	# The first one under a finger gets the touch, so nothing can take the way to the menu.
	_pad("pause", 92, Vector2(1, 0), Vector2(-108, 12))
	_pad("left", 150, Vector2(0, 1), Vector2(36, -186))
	_pad("right", 150, Vector2(0, 1), Vector2(212, -186))
	_pad("wheel", 176, Vector2(0, 1), Vector2(100, -188))
	_pad("gas", 168, Vector2(1, 1), Vector2(-204, -204))
	_pad("brake", 140, Vector2(1, 1), Vector2(-372, -176))
	_pad("hand", 92, Vector2(1, 1), Vector2(-366, -320))
	_pad("horn", 96, Vector2(1, 1), Vector2(-132, -322))
	_pad("camera", 76, Vector2(1, 0), Vector2(-200, 20))
	_pad("radio", 76, Vector2(1, 0), Vector2(-288, 20))
	_pad("engine", 76, Vector2(1, 0), Vector2(-376, 20))
	_pad("more", 96, Vector2(1, 1), Vector2(-252, -322))
	_pads["more"].visible = false
	_pad("round", 96, Vector2(1, 1), Vector2(-252, -322))
	_pads["round"].visible = false

	# On both sides of the speed, as on a dashboard.
	_pad("signal_l", 80, Vector2(0.5, 1), Vector2(-212, -98))
	_pad("signal_r", 80, Vector2(0.5, 1), Vector2(132, -98))

	var left := _card(Vector2(0, 0), Vector2(24, 20), Vector2(292, 0))
	_money = _label(left, 34, YELLOW)
	Board.head(_money, 42)
	_boost = _label(left, 20, YELLOW)
	_boost.visible = false
	_target = _label(left, 19, Board.SOFT)
	_seats = _label(left, 20, Color.WHITE)
	_seat_marks = Seats.new()
	_seat_marks.custom_minimum_size = Vector2(0, 11)
	left.add_child(_seat_marks)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	left.add_child(row)
	_comfort_row = row
	_label(row, 20, Color.WHITE).text = "Comfort"
	_comfort = ProgressBar.new()
	_comfort.show_percentage = false
	_comfort.custom_minimum_size = Vector2(105, 9)
	_comfort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comfort.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_comfort_fill = _style(Help.c("62bd84"), 4)
	_comfort.add_theme_stylebox_override("fill", _comfort_fill)
	_comfort.add_theme_stylebox_override("background", _style(Color(1, 1, 1, 0.2), 4))
	row.add_child(_comfort)
	_smooth = _label(left, 20, Color.WHITE)
	_job = _label(left, 20, Color.WHITE)
	_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio = _label(left, 20, Color.WHITE)
	_left = left.get_parent()

	# The route board: the number, the next stage and how far it is.
	var mid := _card(Vector2(0.5, 0), Vector2(-250, 16), Vector2(500, 0))
	mid.get_parent().add_theme_stylebox_override("panel", Board.plate(9.0))
	var board := HBoxContainer.new()
	board.add_theme_constant_override("separation", 14)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(board)
	_number = Board.Number.new(66.0)
	board.add_child(_number)
	var stage := VBoxContainer.new()
	stage.add_theme_constant_override("separation", -2)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(stage)
	_next = _label(stage, 36, INK)
	Board.head(_next, 38)
	_next.clip_text = true
	_clock = _label(stage, 20, Board.FADED)
	_clock.clip_text = true
	_far = _label(board, 34, INK)
	Board.head(_far, 36)
	_far.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_strip = RouteStrip.new()
	_strip.custom_minimum_size = Vector2(440, 20)
	mid.add_child(_strip)

	_dial = PanelContainer.new()
	var face := Board.box(Color(INK, 0.78), 8)
	face.content_margin_left = 16
	face.content_margin_right = 8
	face.content_margin_top = 4
	face.content_margin_bottom = 4
	_dial.add_theme_stylebox_override("panel", face)
	_place(_dial, Vector2(0.5, 1), Vector2(-118, -134), Vector2(236, 116))
	var face_rows := VBoxContainer.new()
	face_rows.add_theme_constant_override("separation", 0)
	_dial.add_child(face_rows)
	var dial := HBoxContainer.new()
	dial.add_theme_constant_override("separation", 8)
	face_rows.add_child(dial)
	_fuel = FuelBar.new()
	_fuel.custom_minimum_size = Vector2(0, 20)
	face_rows.add_child(_fuel)
	_speed = _label(dial, 58, Color.WHITE)
	Board.head(_speed, 64)
	_speed.custom_minimum_size.x = 78.0
	_speed_unit = _label(dial, 19, Board.SOFT)
	_speed_unit.text = "km/h"
	_speed_unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_limit = LimitSign.new()
	_limit.custom_minimum_size = Vector2(66, 66)
	_limit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dial.add_child(_limit)
	var card := _card(Vector2(0.5, 0), Vector2(-300, 218), Vector2(600, 0))
	_offer = card.get_parent()
	(_offer.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(INK, 0.94)
	_offer_text = _label(card, 23, Color.WHITE)
	_offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 4:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 66)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 25)
		Board.dress(b, false)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE      # read in _input, so it works while a thumb holds the pedal
		card.add_child(b)
		_offer_buttons.append(b)
	_offer_button = _offer_buttons[0]
	_offer.visible = false
	_offer.add_to_group("cards")
	_fade = ColorRect.new()
	_fade.color = INK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade.visible = false
	_fade_text = Label.new()
	_fade_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Board.head(_fade_text, 46)
	_fade.add_child(_fade_text)
	_root.add_child(_fade)
	_fade.z_index = 5
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg = Label.new()
	_place(_msg, Vector2(0.5, 0), Vector2(-400, 164), Vector2(800, 50))
	Board.head(_msg, 40)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_color_override("font_outline_color", INK)
	_msg.add_theme_constant_override("outline_size", 9)

	_panel = PanelContainer.new()
	var st := Board.plate(26.0, 8)
	_panel.add_theme_stylebox_override("panel", st)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	center.add_child(_panel)
	_panel_box = VBoxContainer.new()
	_panel_box.custom_minimum_size = Vector2(620, 0)
	_panel_box.add_theme_constant_override("separation", 10)
	_panel.add_child(_panel_box)
	_pads["pause"].z_index = 1
	_game.resized.connect(arrange)
	arrange()


## Keeps buttons clear of camera notches and rounded corners.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED or what == NOTIFICATION_READY:
		_fit_safe_area.call_deferred()


func _fit_safe_area() -> void:
	if not OS.has_feature("mobile") or _game == null:
		return
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or safe.size.x <= 0.0:
		return
	var k := _root.size.x / win.x
	_game.offset_left = maxf(0.0, safe.position.x) * k
	_game.offset_right = -maxf(0.0, win.x - safe.end.x) * k


func _frac(s: float) -> float:
	return clampf((s - Route.STAGE_S[0]) / (Route.STAGE_S[-1] - Route.STAGE_S[0]), 0.0, 1.0)


func _style(col: Color, radius: int) -> StyleBoxFlat:
	return Board.box(col, radius)


func _place(c: Control, anchor: Vector2, offset: Vector2, sz: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + sz.x
	c.offset_bottom = offset.y + sz.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(c)


func _pad(kind: String, sz: float, anchor: Vector2, offset: Vector2) -> void:
	var p := Pad.new()
	p.kind = kind
	_place(p, anchor, offset, Vector2(sz, sz))
	_pads[kind] = p
	_usual[kind] = [anchor, offset, sz]


## Where a button is on a screen of this size when nobody has moved it.
func usual(kind: String, area: Vector2) -> Rect2:
	var u: Array = _usual[kind]
	return Rect2(u[0] * area + u[1], Vector2(u[2], u[2]))


## Puts the buttons where the player wants them. A button that was never moved keeps to its corner.
func arrange() -> void:
	for id: String in _pads:
		var p: Pad = _pads[id]
		var u: Array = _usual[id]
		var off := u[1] as Vector2
		var sz := Vector2(u[2], u[2])
		if Controls.pads.has("more" if id == "round" else id):
			var r := Controls.rect(id, usual(id, _game.size), _game.size)
			off = r.position - (u[0] as Vector2) * _game.size
			sz = r.size
		p.offset_left = off.x
		p.offset_top = off.y
		p.offset_right = off.x + sz.x
		p.offset_bottom = off.y + sz.y
		p.modulate.a = Controls.seen(id)
		p.queue_redraw()
	_show_way()


## Only the buttons of the chosen way to steer are there.
func _show_way() -> void:
	for id: String in ["left", "right", "wheel"]:
		_pads[id].visible = Controls.shows(id)


func _card(anchor: Vector2, offset: Vector2, sz: Vector2) -> VBoxContainer:
	var pc := PanelContainer.new()
	var st := _style(Color(INK, 0.76), 8)
	st.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", st)
	_place(pc, anchor, offset, sz)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	return v


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _input(e: InputEvent) -> void:
	if not _game.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
			var hit := _pad_at(e.position)
			if hit == "wheel" and _turn.is_empty():
				_turn = {"finger": e.index, "x": e.position.x}
			elif hit == "horn":
				horn_pressed.emit()
			elif hit == "camera":
				camera_pressed.emit()
			elif hit == "pause":
				pause_pressed.emit()
			elif hit == "radio":
				radio_pressed.emit()
			elif hit == "engine":
				engine_pressed.emit()
			elif hit == "more":
				squeeze_pressed.emit()
			elif hit == "round":
				round_pressed.emit()
			elif hit.begins_with("signal"):
				signal_pressed.emit(-1 if hit == "signal_l" else 1)
			elif hit == "" and _offer.visible:
				for i in _offer_buttons.size():
					if _offer_buttons[i].visible and _offer_buttons[i].get_global_rect().grow(4.0 if _offer_buttons[1].visible else 12.0).has_point(e.position):
						if i == 0:
							turn_pressed.emit()
						choice_pressed.emit(i)
						break
		else:
			_touch.erase(e.index)
			if _turn.get("finger", -1) == e.index:
				_turn = {}
	elif e is InputEventScreenDrag:
		_touch[e.index] = e.position


func _pad_at(p: Vector2) -> String:
	for id: String in _pads:
		if not _pads[id].visible:
			continue
		var r: Rect2 = _pads[id].get_global_rect()
		# Thumbs drift, so each button also catches touches a little outside its edge.
		if p.distance_to(r.get_center()) < r.size.x * 0.5 + 14.0:
			return id
	return ""


func read_controls() -> void:
	_show_way()
	var held := {}
	for i in _touch:
		# The finger on the wheel may wander far from it without pressing anything else.
		held["wheel" if i == _turn.get("finger", -1) else _pad_at(_touch[i])] = true
	for id: String in _pads:
		var now := held.has(id)
		if _pads[id].down != now:
			_pads[id].down = now
			_pads[id].queue_redraw()
	var right := 1.0 if held.has("right") or Controls.key_held("right") else Controls.pushed("right")
	var left := 1.0 if held.has("left") or Controls.key_held("left") else Controls.pushed("left")
	steer = clampf(right - left + Controls.stick(), -1.0, 1.0)
	tilting = false
	if steer == 0.0:
		match Controls.working():
			"wheel":
				var wheel: Pad = _pads["wheel"]
				if _touch.has(_turn.get("finger", -1)):
					steer = clampf((_touch[_turn.finger].x - _turn.x) / (wheel.size.x * 0.42), -1.0, 1.0)
				if absf(wheel.turned - steer) > 0.01:
					wheel.turned = steer
					wheel.queue_redraw()
			"tilt":
				steer = Tilt.steer()
				tilting = true
	gas = held.has("gas") or Controls.key_held("gas") or Controls.pushed("gas") > 0.3
	hand = held.has("hand") or Controls.key_held("hand") or Controls.pushed("hand") > 0.3
	brake = held.has("brake") or Controls.key_held("brake") or Controls.pushed("brake") > 0.3


func refresh(dt: float, t: Trip, p: Player) -> void:
	var sum := t.fares + t.tips + t.punctual + t.streak.extra - t.fines()
	_shown = move_toward(_shown, sum, maxf(60.0, absf(sum - _shown) * 5.0) * dt)
	_money.text = "KSh %d" % roundi(_shown)
	_smooth.visible = not t.free_drive
	_smooth.text = "Smooth driving x%.2f" % t.streak.times()
	_colour(_smooth, YELLOW if t.streak.steps >= Streak.MOST else (Help.c("9df5b5") if t.streak.steps > 0 else Color("c3c7ce")))
	_job.visible = t.hustle != null
	if t.hustle:
		_job.text = t.hustle.line(t)
		_colour(_job, Help.c("9df5b5") if t.hustle.good(t) else Help.c("ff8a7e"))
	_target.text = "Your own matatu" if t.target == 0 else ("Owner's target: %d" % t.target if t.fares - t.standing_fares < t.target else "Target met. The rest is yours!")
	_seats.text = "Seats: %d / %d%s" % [t.aboard.size(), t.seats, ", %d standing" % t.overload() if t.overload() > 0 else ""]
	_colour(_seats, Help.c("ff8a7e") if t.aboard.size() > t.seats else Color.WHITE)
	_pads["more"].visible = t.can_squeeze() and p.kmh() < 1.5
	_comfort.value = t.comfort
	_comfort_fill.bg_color = Help.c("62bd84") if t.comfort >= 70.0 else (YELLOW if t.comfort >= 40.0 else Help.c("ef4b3f"))
	var i := mini(t.next_stage, Route.STAGE_S.size() - 1)
	var off := maxf(0.0, Route.STAGE_S[i] - p.s)
	var alight := 0
	for a in t.aboard:
		if a.dest == i:
			alight += 1
	if t.at_stage >= 0:
		_next.text = t.route.stage_name(t.at_stage) + (": stop here" if p.kmh() >= 1.5 else ": loading")
	else:
		_next.text = t.route.stage_name(i)
	_number.show_road(t.route.id)
	_far.visible = t.at_stage < 0
	_far.text = "%d m" % (int(off / 10.0) * 10)
	var left := int(ceilf(t.time_left()))
	var off_here := ", %d get%s off" % [alight, "s" if alight == 1 else ""] if alight > 0 and t.at_stage < 0 else ""
	_clock.visible = not t.due.is_empty()
	_clock.text = ("On time, %d:%02d left" % [left / 60, left % 60] if left >= 0 else "Late by %d:%02d" % [-left / 60, -left % 60]) + off_here
	_colour(_clock, Help.c("b3261d") if left < 0 else (Color("8a5a00") if left < 15 else Help.c("1f7a45")))
	var limit := Route.limit_at(p.s)
	_speed.text = str(int(p.kmh()))
	_colour(_speed, Help.c("ff6a5e") if p.kmh() > limit + 1.0 else Color.WHITE)
	_limit.limit = limit
	_seat_marks.visible = not t.free_drive
	_seat_marks.show_seats(mini(t.aboard.size(), t.seats), t.seats)
	if _sitting:
		_target.visible = false
		_smooth.visible = false
		_radio.visible = false
		_left.size.y = 0.0
	_strip.at = _frac(p.s)
	_strip.next = t.next_stage
	_strip.queue_redraw()
	_msg_time -= dt
	_msg.modulate.a = clampf(_msg_time * 2.0, 0.0, 1.0)


## Setting a colour again makes the words be laid out again, even when it is the same one.
static func _colour(l: Label, c: Color) -> void:
	if l.get_theme_color("font_color") != c:
		l.add_theme_color_override("font_color", c)


func show_boost(clock: String) -> void:
	_boost.visible = clock != ""
	_boost.text = "Double XP  %s" % clock


func show_engine(on: bool) -> void:
	if _pads["engine"].off == on:
		_pads["engine"].off = not on
		_pads["engine"].queue_redraw()


## A negative share means that nobody counts the fuel here.
func show_fuel(share: float, low := false) -> void:
	_fuel.visible = share >= 0.0
	_fuel.show_share(share, low)


func show_signals(side: int, lit: bool, way: int) -> void:
	for id: String in ["signal_l", "signal_r"]:
		var p: Pad = _pads[id]
		var on := side == (-1 if id == "signal_l" else 1)
		if p.on != on or on and (p.lit != lit or p.way != way):
			p.on = on
			p.lit = on and lit
			p.way = way
			p.queue_redraw()


func show_radio(text: String, fits: bool) -> void:
	_radio.text = text
	_radio.add_theme_color_override("font_color", Help.c("9df5b5") if fits else Color("c3c7ce"))


## Where the card on the left ends, for whatever goes under it.
func left_bottom() -> float:
	_left.size.y = 0.0
	return _left.position.y + _left.get_combined_minimum_size().y


## In the driver's seat the mirror hangs behind the money card and the wheel behind the speed, so both make room.
func sit(on: bool) -> void:
	if on == _sitting:
		return
	_sitting = on
	_left.position.y += 92.0 if on else -92.0
	_target.visible = not on
	_radio.visible = not on
	var by := -232.0 if on else 232.0
	_dial.offset_left += by
	_dial.offset_right += by
	_usual["signal_l"][1].x = -108.0 if on else -212.0     # the speed stands in its place
	arrange()


## A place for a small card that may give way: under the money card or in the second column, clear of the other
## cards and of the steering arrows. Vector2.INF when there is none.
func free_spot(card: Control) -> Vector2:
	var sz := card.get_combined_minimum_size()
	var low := _root.size.y - 200.0
	var taken: Array[Rect2] = []
	for c: Control in get_tree().get_nodes_in_group("cards"):
		if c != card and c.is_visible_in_tree():
			taken.append(c.get_global_rect().grow(6.0))
	for id: String in _pads:
		if _pads[id].visible:
			taken.append(_pads[id].get_global_rect())
	for x: float in [_left.position.x, _left.position.x + 316.0]:
		var spot := Rect2(Vector2(x, left_bottom() + 10.0), sz)
		for i in 4:
			for r in taken:
				if r.intersects(spot):
					spot.position.y = r.end.y + 4.0
		if spot.end.y <= low and not taken.any(func(r: Rect2) -> bool: return r.intersects(spot)):
			return spot.position
	return Vector2.INF


## How far from the left a card at this height has to start to be clear of the buttons, or its usual place when none is free.
func clear_x(from: float, card: Rect2) -> float:
	var x := from
	for i in 6:
		var spot := Rect2(x, card.position.y, card.size.x, card.size.y)
		if spot.end.x > _game.size.x - 10.0:
			break
		var past := x
		for id: String in _pads:
			if _pads[id].visible and _pads[id].get_rect().intersects(spot):
				past = maxf(past, _pads[id].get_rect().end.x + 10.0)
		if past == x:
			return x
		x = past
	return from


## The stages have moved: another route, or a back road.
func new_road() -> void:
	_strip.stops.clear()
	for x in Route.STAGE_S:
		_strip.stops.append(_frac(x))


## Traffic report with a button for the back road. No text hides it.
func offer(text: String, button := "", chosen := false) -> void:
	choose(text, [button], 0 if chosen else -1)


## A question with up to four buttons. The chosen one is lit.
func choose(text: String, buttons: Array, chosen := -1) -> void:
	_offer.visible = text != ""
	if text == "":
		return
	_offer_text.text = text
	for i in _offer_buttons.size():
		var b := _offer_buttons[i]
		b.visible = i < buttons.size()
		if not b.visible or (b.text == buttons[i] and b.get_meta("lit", -1) == int(i == chosen)):
			continue
		b.text = buttons[i]
		b.set_meta("lit", int(i == chosen))
		Board.dress(b, i == chosen)
		if i != chosen:
			b.remove_theme_font_override("font")
	_offer.size = Vector2(600, 0)


## Free roam shows how far you have gone instead of passengers.
func show_roam(on: bool) -> void:
	_comfort_row.visible = not on
	_pads["round"].visible = on


func refresh_roam(roam: Roam, fines: int) -> void:
	_money.text = "Free roam"
	_target.text = "%.1f km driven" % (roam.metres / 1000.0)
	_seats.text = "Fuel bought: KSh %d" % roam.fuel + ("   Fines: KSh %d" % fines if fines > 0 else "")
	_seats.add_theme_color_override("font_color", Help.c("ff8a7e") if fines > 0 else Color.WHITE)
	_next.text = _next.text.replace(": loading", "").replace(": stop here", "")


func refresh_convoy(line: String, good: bool, pay: int) -> void:
	_money.text = "Convoy"
	_target.text = "Pays up to KSh %d" % pay
	_seats.text = "Keep the line together"
	_job.visible = true
	_job.text = line
	_job.add_theme_color_override("font_color", Color("9df5b5") if good else Color("ff8a7e"))
	_next.text = _next.text.replace(": loading", "").replace(": stop here", ": park here")


## Darkens the picture for a moment. The new streets are built while it is dark.
func fade(on: bool, text := "") -> void:
	if on:
		_fade_text.text = text
		_fade.visible = true
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0 if on else 0.0, 0.35)
	await tw.finished
	_fade.visible = on


func say(text: String, good: bool) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", Help.c("9df5b5") if good else Help.c("ffb3a8"))
	_msg_time = Help.reading(2.2)


func show_game(on: bool) -> void:
	_game.visible = on
	_shown = 0.0 if not on else _shown
	_panel.visible = not on
	_touch.clear()
	_turn = {}


func panel(title: String, lines: Array, button: String, second := "") -> void:
	show_game(false)
	for c in _panel_box.get_children():
		_panel_box.remove_child(c)
		c.queue_free()
	# A long bill is set tighter, so the button never leaves the screen.
	var tight := lines.size() > 8
	_panel_box.add_theme_constant_override("separation", 2 if tight else 10)
	var h := _label(_panel_box, 38 if tight else 46, INK)
	Board.head(h, 40 if tight else 50)
	var stripe := Board.box(YELLOW, 6)
	stripe.content_margin_left = 18
	stripe.content_margin_right = 18
	stripe.content_margin_top = 4
	stripe.content_margin_bottom = 6
	h.add_theme_stylebox_override("normal", stripe)
	h.text = title
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A long bill gets two columns: how the sum came about, then the sum and what it means.
	var long := tight and lines.any(func(l: Variant) -> bool: return l is Array and l.size() > 2)
	_panel_box.custom_minimum_size.x = 1000.0 if long else 620.0
	var box := _panel_box
	var right := _panel_box
	if long:
		var two := HBoxContainer.new()
		two.add_theme_constant_override("separation", 48)
		_panel_box.add_child(two)
		var sides: Array[VBoxContainer] = []
		for i in 2:
			var side := VBoxContainer.new()
			side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side.size_flags_stretch_ratio = 1.0
			side.custom_minimum_size.x = 470.0
			side.add_theme_constant_override("separation", 5)
			two.add_child(side)
			sides.append(side)
		box = sides[0]
		right = sides[1]
	for line: Variant in lines:
		if line is Array:
			if long and line.size() > 2:
				box = right          # the sum and what follows it
			var row := HBoxContainer.new()
			box.add_child(row)
			var big: bool = line.size() > 2
			var a := _label(row, 32 if big else (23 if tight else 25), INK if big else Board.FADED)
			a.text = line[0]
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sum := _label(row, 32 if big else (23 if tight else 25), INK)
			if big:
				Board.head(a, 40)
				Board.head(sum, 40)
			sum.text = line[1]
			if big and line[1].begins_with("KSh "):
				_count_up(sum, int(line[1].trim_prefix("KSh ").replace(",", "")))
		elif line is Dictionary:
			_goal(box, line)
		else:
			var l := _label(box, 23 if tight else 25, Board.FADED)
			l.text = line
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if long:
		var gap := Control.new()
		gap.custom_minimum_size.y = 14.0
		_panel_box.add_child(gap)
	_panel_button(button, true).pressed.connect(func() -> void: start_pressed.emit())
	if second != "":
		_panel_button(second, false).pressed.connect(func() -> void: home_pressed.emit())
	Help.grow(_panel_box, 640.0)


## A small button in the corner beside the title, so that it takes no room from the lines below.
func corner(text: String, action: Callable) -> void:
	var b := _panel_button(text, false)
	b.pressed.connect(action)
	b.reparent(_panel_box.get_child(0), false)
	b.custom_minimum_size = Vector2(170, 56)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)


## Larger text and safe colours reach what is always on the screen.
func helped() -> void:
	Help.grow(_game)
	arrange()
	for id: String in _pads:
		_pads[id].queue_redraw()


## The next reward and how near it is.
func _goal(box: Control, goal: Dictionary) -> void:
	var l := _label(box, 25, Help.c("1f7a45"))
	l.text = goal.text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(Board.bar(goal.part, 10.0, true))


## The final sum runs up from nothing, a coin at a time.
func _count_up(l: Label, sum: int) -> void:
	if sum <= 0:
		return
	var tick := [0]
	var tw := l.create_tween()
	tw.tween_method(func(k: float) -> void:
		l.text = "KSh " + Career.cash(int(round(sum * k)))
		if int(k * 12.0) > tick[0]:
			tick[0] = int(k * 12.0)
			counted.emit(), 0.0, 1.0, 1.1)


## One more button above the others, for something the player may choose.
func panel_offer(words: String) -> Button:
	var b := _panel_button(words, false)
	for c in _panel_box.get_children():
		if c is Button:
			_panel_box.move_child(b, c.get_index())
			break
	return b


func _panel_button(text: String, main: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 40 if main else 26)
	b.custom_minimum_size = Vector2(0, 84 if main else 68)
	Board.dress(b, main)
	Board.springy(b)
	_panel_box.add_child(b)
	return b
