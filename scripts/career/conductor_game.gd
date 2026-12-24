class_name ConductorGame
extends CanvasLayer
## The conductor's job: call out the route, take fares, give change, and remember who has paid.
## Otis drives meanwhile.

signal sound(name: String)

const NOTES := [500, 200, 100, 50, 20, 10]
const PATIENCE := 22.0
const CALL_BONUS := 20

var trip: Trip
var queue: Array[Dictionary] = []   # {seat, dest, fare, given}
var paid_seats: Array = []
var right := 0
var asked := 0
var bonus := 0
var tray := 0
var question := {}                  # {text, options, answer, kind}
var _seat := 0
var _since_check := 0
var _stage_called := -1
var _wait := 0.0
var _root: Control
var _box: VBoxContainer
var _head: Label
var _score: Label
var _say: Label
var _say_time := 0.0
var _tray_label: Label
var _bar: ProgressBar


func setup() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var top := HBoxContainer.new()
	top.anchor_right = 1.0
	top.offset_left = 30.0
	top.offset_right = -30.0
	top.offset_top = 18.0
	_root.add_child(top)
	_head = _outlined(top, 28)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score = _outlined(top, 28)
	_say = _outlined(_root, 32)
	_say.anchor_right = 1.0
	_say.offset_top = 70.0
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pc := PanelContainer.new()
	pc.anchor_left = 0.5
	pc.anchor_right = 0.5
	pc.anchor_top = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = -430.0
	pc.offset_right = 430.0
	pc.offset_bottom = -18.0
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var st := CareerUi.box(Color(Hud.INK, 0.9), 10)
	st.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", st)
	_root.add_child(pc)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	pc.add_child(_box)
	visible = false


func _outlined(parent: Node, size: int) -> Label:
	var l := CareerUi.text(parent, "", size, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Hud.INK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func start(t: Trip) -> void:
	trip = t
	queue.clear()
	paid_seats.clear()
	question = {}
	right = 0
	asked = 0
	bonus = 0
	tray = 0
	_seat = 0
	_since_check = 0
	_stage_called = -1
	_wait = 0.0
	trip.boarded.connect(_on_boarded)
	visible = true
	_show()


func _on_boarded(dest: int, paid: int) -> void:
	_seat += 1
	var notes := [100, 200, 200, 500, 1000].filter(func(n: int) -> bool: return n > paid)
	queue.append({"seat": _seat, "dest": dest, "fare": paid, "given": notes[randi() % notes.size()]})
	if queue.size() == 1 and question.is_empty():
		_wait = 0.0
		_show()


func step(dt: float) -> void:
	_say_time -= dt
	_say.modulate.a = clampf(_say_time * 2.0, 0.0, 1.0)
	var i := mini(trip.next_stage, trip.last_stage)
	_head.text = "At %s" % trip.route.stage_name(trip.at_stage) if trip.at_stage >= 0 else "Next: %s" % trip.route.stage_name(i)
	_score.text = "Right: %d of %d" % [right, asked]
	if trip.at_stage >= 0 and trip.at_stage < trip.last_stage and trip.at_stage != _stage_called and question.is_empty():
		_stage_called = trip.at_stage
		_ask_call()
	if question.is_empty() and queue.is_empty():
		return
	_wait += dt
	if _bar:
		_bar.value = 1.0 - _wait / PATIENCE
	if _wait > PATIENCE:
		if question.is_empty():
			asked += 1
			queue.pop_front()
			_tell("Too slow! The passenger got tired of waiting.", false)
		question = {}
		_next()


func _tell(words: String, good: bool) -> void:
	_say.text = words
	_say.add_theme_color_override("font_color", Color("9df5b5") if good else Color("ffb3a8"))
	_say_time = 2.6
	sound.emit("coin" if good else "door")


func _next() -> void:
	tray = 0
	_wait = 0.0
	_show()


func _ask_call() -> void:
	var r := trip.route
	var end := r.stage_name(Route.STAGE_S.size() - 1)
	var from := trip.at_stage
	var price := Trip.fare(Route.STAGE_S.size() - 1 - from)
	var good := "%s! %s, %d bob!" % [end, end, price]
	var options := [good, "%s! %s, %d bob!" % [r.stage_name(0), r.stage_name(0), price], "%s! %s, %d bob!" % [end, end, price * 3]]
	options.shuffle()
	question = {"text": "Call the passengers. We are going to %s, and the fare is KSh %d." % [end, price], "options": options, "answer": good, "kind": "call"}
	_next()


func _ask_paid() -> void:
	var has_paid: bool = randf() < 0.5 or queue.is_empty()
	var seat: int = paid_seats[randi() % paid_seats.size()] if has_paid else queue[randi() % queue.size()].seat
	question = {"text": "Seat %d says: \"I have paid already!\" Is that true?" % seat, "options": ["Yes, they paid", "No, not yet"], "answer": "Yes, they paid" if has_paid else "No, not yet", "kind": "paid"}


func choose(option: String) -> void:
	if question.is_empty():
		return
	var ok: bool = option == question.answer
	if question.kind == "call":
		if ok:
			bonus += CALL_BONUS
		_tell("Beba beba! They are coming. + KSh %d" % CALL_BONUS if ok else "They look confused and stay put.", ok)
	else:
		asked += 1
		right += 1 if ok else 0
		_tell("Good memory!" if ok else "Wrong. Keep an eye on who pays.", ok)
	question = {}
	_next()


func add_note(n: int) -> void:
	tray += n
	if _tray_label:
		_tray_label.text = "Your change: KSh %d" % tray


func give() -> void:
	if queue.is_empty() or not question.is_empty():
		return
	var q: Dictionary = queue.pop_front()
	var due: int = q.given - q.fare
	asked += 1
	if tray == due:
		right += 1
		_tell("Asante! Exactly KSh %d." % due, true)
	elif tray < due:
		_tell("Hey! My change is KSh %d short." % (due - tray), false)
	else:
		_tell("You gave KSh %d too much." % (tray - due), false)
	paid_seats.append(q.seat)
	_since_check += 1
	if _since_check >= 4:
		_since_check = 0
		_ask_paid()
	_next()


## Share of the work done right. People left waiting at the end count half.
func accuracy() -> float:
	var total := asked + queue.size() * 0.5
	return 1.0 if total <= 0.0 else right / total


func stop() -> void:
	visible = false
	queue.clear()
	question = {}


func _show() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_tray_label = null
	_bar = null
	if question.is_empty() and queue.is_empty():
		CareerUi.text(_box, "Everyone has paid. Enjoy the ride.", 24, CareerUi.SOFT)
		return
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.value = 1.0
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 3))
	_bar.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 3))
	_box.add_child(_bar)
	if not question.is_empty():
		CareerUi.text(_box, question.text, 26, Color.WHITE, true)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		_box.add_child(h)
		for o: String in question.options:
			var b := CareerUi.button(h, o, func() -> void: choose(o), false, 21)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_stretch_ratio = 1.0
			b.clip_text = false
			b.custom_minimum_size = Vector2(0, 84)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var q := queue[0]
	var row := HBoxContainer.new()
	_box.add_child(row)
	CareerUi.text(row, "Seat %d to %s. Fare KSh %d" % [q.seat, trip.route.stage_name(q.dest), q.fare], 26, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CareerUi.text(row, "Gives you KSh %d" % q.given, 28, Hud.YELLOW)
	var notes := HBoxContainer.new()
	notes.add_theme_constant_override("separation", 8)
	_box.add_child(notes)
	for n: int in NOTES:
		var b := CareerUi.button(notes, str(n), func() -> void: add_note(n), false, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 80)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 10)
	_box.add_child(last)
	_tray_label = CareerUi.text(last, "", 26, Color.WHITE)
	_tray_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_note(0)
	CareerUi.button(last, "Clear", func() -> void: add_note(-tray), false, 24)
	CareerUi.button(last, "Give change", give, true, 26)
	if queue.size() > 1:
		CareerUi.text(_box, "%d more waiting to pay" % (queue.size() - 1), 20, CareerUi.SOFT)
