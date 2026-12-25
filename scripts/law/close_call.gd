class_name CloseCall
extends Node3D
## When a drive nearly goes wrong. Nobody is hurt: for a few seconds you see the inside of the matatu, where it sways and people hold on
## tight and Otis has something to say, and then the safety and comfort meter falls. A full matatu gets here much sooner.

const SECONDS := 2.8
const REST := 25.0           # at least this long between two
const LOSS := 14.0
const LOSS_EACH := 2.0       # more for each person standing
const HARD_HIT := 7.0        # metres a second, running into another vehicle
const PATIENCE := 0.7        # seconds of driving on the edge
const SAID := ["Otis: \"Wueh! Pole pole, dereva!\"", "Otis: \"Haiya! Everybody hold on!\"", "Otis: \"Dere, we want to arrive, sio?\"", "Otis: \"Mama yangu! Slow down!\""]

var _main: Node
var _left := 0.0             # of the moment inside
var _rest := 0.0
var _edge := 0.0
var _cabin: Cabin
var _from := 0.0
var _said := 0
var _layer: CanvasLayer
var _words: Label
var _bar: ProgressBar
var _fill: StyleBoxFlat


func setup(m: Node) -> void:
	_main = m
	_layer = CanvasLayer.new()
	_layer.layer = 3
	_layer.visible = false
	add_child(_layer)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.offset_top = -170.0
	box.offset_bottom = -40.0
	box.add_theme_constant_override("separation", 10)
	_layer.add_child(box)
	_words = CareerUi.text(box, "", 36, Color.WHITE)
	_words.add_theme_color_override("font_outline_color", Hud.INK)
	_words.add_theme_constant_override("outline_size", 9)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l := CareerUi.text(box, "Safety and comfort", 22, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Hud.INK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 20)
	_fill = CareerUi.box(CareerUi.GOOD, 6)
	_bar.add_theme_stylebox_override("fill", _fill)
	_bar.add_theme_stylebox_override("background", CareerUi.box(Color(0, 0, 0, 0.6), 6))
	box.add_child(_bar)


func begin() -> void:
	_stop()
	_rest = 0.0
	_edge = 0.0


func _process(_dt: float) -> void:
	_layer.visible = _left > 0.0 and _main.state == _main.DRIVING


## Every moment of a drive, after the controls were read. True while the inside is shown: Otis has a hand on the wheel then.
func step(dt: float) -> bool:
	var p: Player = _main.player
	var t: Trip = _main.trip
	if _left > 0.0:
		_left -= dt
		var gone := 1.0 - _left / SECONDS
		_bar.value = lerpf(_from, t.comfort, clampf((gone - 0.35) * 2.4, 0.0, 1.0))
		_fill.bg_color = CareerUi.GOOD if _bar.value >= 70.0 else (CareerUi.YELLOW if _bar.value >= 40.0 else CareerUi.BAD)
		_main.otis.drive()
		p.in_gas = false
		if _left <= 0.0:
			_stop()
			_main.hud._game.visible = true
			_main.hud.say("That was close. Your passengers feel less safe", false)
		return _left > 0.0
	_rest -= dt
	if _rest > 0.0 or t.free_drive or t.aboard.is_empty() or t.done or _main.police.state in [PoliceStop.ASKED, PoliceStop.PULLING]:
		_edge = 0.0
		return false
	var load := t.overload()
	# Without people standing it takes a real skid or a full stop from high speed.
	var bend := 6.6 / (1.0 + 0.11 * load)
	var stop := 8.6 / (1.0 + 0.09 * load)
	var wild: bool = p.side_force > bend or p.slowing > stop and p.speed > 6.0 or load > 1 and p.kmh() > 88.0 - 3.0 * load and p.kmh() > Route.limit_at(p.s)
	_edge = _edge + dt if wild else maxf(0.0, _edge - dt * 0.7)
	if _edge > PATIENCE:
		happen()
	return false


func hit(power: float) -> void:
	if power > HARD_HIT and _rest <= 0.0 and _left <= 0.0 and _main.state == _main.DRIVING and not _main.trip.free_drive and not _main.trip.aboard.is_empty() and _main.police.state not in [PoliceStop.PULLING, PoliceStop.SCENE]:
		happen()


func happen() -> void:
	var t: Trip = _main.trip
	var left: float = Route.STAGE_S[mini(t.next_stage, t.last_stage)] - _main.player.s
	_edge = 0.0
	_rest = REST
	_from = t.comfort
	t.comfort = maxf(0.0, t.comfort - LOSS - LOSS_EACH * t.overload())
	t.scares += 1
	_main.sfx.play("crash")
	_main.sfx.buzz(160, 0.8)
	if left < 70.0 or t.at_stage >= 0:
		# Too close to a stage to look away from the road.
		_main.hud.say("That was close! People hold on tight", false)
		return
	_left = SECONDS
	_words.text = SAID[_said % SAID.size()]
	_said += 1
	_bar.value = _from
	_main.hud._game.visible = false
	_cabin = Cabin.of(t)
	_main.player.add_child(_cabin)
	_cabin.scare()
	_main.player._body.visible = false


func film(cam: Camera3D) -> bool:
	if _left <= 0.0 or not is_instance_valid(_cabin):
		return false
	var gone := SECONDS - _left
	_cabin.place(cam, _main.player._body, 0.0)
	# Two big sways that die down, and a jump of the camera.
	var sway := sin(gone * 5.2) * exp(-gone * 0.75)
	cam.transform = cam.transform * Transform3D(Basis(Vector3.BACK, sway * 0.17) * Basis(Vector3.UP, sway * 0.05), Vector3(sway * 0.10, absf(sin(gone * 9.0)) * 0.035 * exp(-gone), 0))
	return true


func _stop() -> void:
	_left = 0.0
	if is_instance_valid(_cabin):
		_cabin.release()
		_cabin.queue_free()
		_main.player._body.visible = true
	_cabin = null
