class_name Requests
extends TripExtra
## Passengers call out between stages: change, the music, the window, or "Shukisha hapo!".
## A good answer pleases them. Ignoring them costs comfort.

const CHANCE := 0.7           # that someone calls out between two stages
const TIME := 11.0            # to answer, at the shortest. Help.wait makes it longer.
const STOP_TIME := 16.0       # to pull over, the same
const ROOM := 130.0           # metres to the next stage, so nobody talks while you park
const STOP_ROOM := 260.0

var raining := false
var radio: Radio              # null in tests without music
var helped := 0
var ignored := 0
var now := {}                 # {kind, text, options, good, ...} while someone waits for an answer
var _left := 0.0
var _full := TIME            # what _left started from
var _at := INF                # where the next one speaks
var _leg := -1
var _last := ""
var _held := 0.0
var _box: VBoxContainer
var _text: Label
var _bar: ProgressBar
var _buttons: Array[Button] = []


func setup(t: Trip) -> void:
	super(t)
	if hud == null:
		return
	_box = card(190.0)
	_box.add_theme_constant_override("separation", 8)
	_text = words(_box, 20)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 3))
	_bar.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 3))
	_box.add_child(_bar)
	for i in 3:
		_buttons.append(button(_box))


func step(dt: float, p: Player) -> void:
	super(dt, p)
	if not now.is_empty():
		_left -= dt
		if now.kind == "stop":
			_pull_over(dt, p)
		if not now.is_empty() and trip.at_stage >= 0:
			# The stage comes first. Nobody is angry with a driver who was busy parking.
			now = {}
			_show()
		elif not now.is_empty() and _left <= 0.0:
			_ignore()
	elif trip.at_stage < 0 and Help.calls:
		_listen(p)
	if _bar:
		_bar.visible = _full < INF
		_bar.value = _left / _full if _full < INF else 1.0


func _listen(p: Player) -> void:
	var leg := trip.next_stage
	if leg != _leg and leg <= trip.last_stage:
		_leg = leg
		var from := Route.STAGE_S[leg - 1]
		_at = lerpf(from, Route.STAGE_S[leg], trip.rng.randf_range(0.2, 0.5)) if trip.rng.randf() < CHANCE else INF
	if p.s < _at or trip.aboard.is_empty() or p.kmh() < 8.0:
		return
	_at = INF
	var room := Route.STAGE_S[mini(leg, trip.last_stage)] - p.s
	if room > ROOM:
		ask(_pick(p, room))


func _pick(p: Player, room: float) -> String:
	var kinds := ["change", "quiet", "loud", "window", "where"]
	if room > STOP_ROOM and Route.limit_at(p.s) <= 50.0:
		kinds.append_array(["stop", "stop"])
	if radio and (radio.station == "off" or radio.volume == 0):
		kinds.erase("quiet")
	if radio and (radio.station == "off" or radio.volume == Radio.VOLUMES.size() - 1):
		kinds.erase("loud")
	kinds.erase(_last)
	return kinds[trip.rng.randi() % kinds.size()]


func ask(kind: String) -> void:
	_last = kind
	_full = Help.patience(STOP_TIME if kind == "stop" else TIME)
	_left = _full
	_held = 0.0
	match kind:
		"change":
			var paid: int = [50, 70, 80, 120][trip.rng.randi() % 4]
			var gave: int = [200, 500][trip.rng.randi() % 2]
			var due := gave - paid
			var sums := [due - 50, due, due + 50]
			sums.shuffle()
			if Help.fares == "easy":
				now = {"text": "\"Change yangu? I gave you %d.\" The fare is %d." % [gave, paid], "options": ["Give KSh %d" % due], "good": 0, "due": [due]}
				now["kind"] = kind
				trip.sound.emit("door")
				_show()
				return
			now = {"text": "\"Change yangu? I gave you %d, and the fare is %d.\"" % [gave, paid], "options": sums.map(func(n: int) -> String: return "KSh %d" % n), "good": sums.find(due), "due": sums}
		"quiet":
			now = {"text": "\"Punguza music! I can't hear my phone.\"", "options": ["Turn it down", "Leave it"], "good": 0}
		"loud":
			now = {"text": "\"Ongeza volume, dere! That's my song!\"", "options": ["Turn it up", "Not today"], "good": 1}
		"window":
			now = {"text": "\"Funga dirisha! The rain is coming in.\"" if raining else "\"Fungua dirisha! It's too hot in here.\"", "options": ["Shut it", "Leave it"] if raining else ["Open it", "Leave it"], "good": 0}
		"where":
			var ahead := trip.route.stage_name(trip.next_stage)
			var other := trip.route.stage_name(trip.next_stage - 1 if trip.next_stage >= trip.last_stage else trip.next_stage + 1)
			var yes := trip.rng.randf() < 0.5
			now = {"text": "\"Is the next stop %s?\"" % (ahead if yes else other), "options": ["Yes", "No"], "good": 0 if yes else 1}
		"stop":
			now = {"text": "\"Shukisha hapo!\" Pull over on the left and stop, for a tip.", "options": ["Wait for the stage"], "good": -1}
	now["kind"] = kind
	trip.sound.emit("door")
	_show()


func answer(i: int) -> void:
	if now.is_empty() or i >= now.options.size():
		return
	var q := now
	now = {}
	if radio and i == 0 and q.kind in ["quiet", "loud"]:
		radio.turn(q.kind == "loud")
	if q.kind == "stop":
		comfort(-1.0)
		trip.message.emit("\"Haya, the stage then.\"", true)
	elif q.kind == "loud" and i == 0:
		# One happy passenger, and a matatu full of others.
		helped += 1
		_tip(20)
		comfort(-5.0)
	elif q.kind == "loud":
		trip.message.emit("\"Boring!\" The rest are thankful.", true)
		comfort(1.0)
	elif i == q.good:
		helped += 1
		comfort(3.0)
		if q.kind in ["change", "where"]:
			_tip(10)
		else:
			trip.message.emit("\"Asante sana, dere!\"", true)
	elif q.kind == "change" and i < q.due.size() and q.due[i] > q.due[q.good]:
		trip.tips -= 50
		trip.message.emit("You gave KSh 50 too much", false)
	else:
		ignored += 1
		comfort(-4.0)
		trip.message.emit({"change": "\"This is short! Thief!\"", "where": "\"You don't know your own route?\""}.get(q.kind, "\"Rude driver!\""), false)
	_show()


func _tip(n: int) -> void:
	trip.tips += n
	trip.sound.emit("coin")
	trip.message.emit("\"Asante!\" + KSh %d tip" % n, true)


func _ignore() -> void:
	now = {}
	ignored += 1
	comfort(-4.0)
	trip.message.emit("\"Is this driver deaf?\"", false)
	_show()


func _pull_over(dt: float, p: Player) -> void:
	var side := -1.0 if Route.on_back(p.s) else -5.0
	_held = _held + dt if p.kmh() < 1.5 and p.d < side else 0.0
	if _held < 0.5 or trip.aboard.is_empty():
		return
	now = {}
	helped += 1
	var a: Dictionary = trip.aboard[trip.rng.randi() % trip.aboard.size()]
	for b in trip.aboard:
		if not b.has("wrong"):
			a = b
	trip._drop(a, p)
	_tip(30)
	_show()


func _show() -> void:
	if _box == null:
		return
	_box.get_parent().visible = not now.is_empty()
	if now.is_empty():
		return
	_text.text = now.text
	for i in _buttons.size():
		_buttons[i].visible = i < now.options.size()
		if _buttons[i].visible:
			_buttons[i].text = now.options[i]
	_box.get_parent().position.y = hud.left_bottom() + 10.0
	_box.get_parent().size = Vector2(WIDE, 0)


func _input(e: InputEvent) -> void:
	for i in _buttons.size():
		if tapped(e, _buttons[i]):
			answer(i)
			return


func asking() -> bool:
	return not now.is_empty()


func result() -> Dictionary:
	return {"helped": helped, "ignored": ignored}
