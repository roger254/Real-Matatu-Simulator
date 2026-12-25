class_name ConductorGame
extends CanvasLayer
## The conductor's job: call out the route, take fares, give change, and remember who has paid.
## Otis drives meanwhile. Every passenger wears a tag that says what they still need from you.

signal sound(name: String)
signal menu_pressed

const NOTES := [500, 200, 100, 50, 20, 10]
# The colours of the real notes and coins.
const MONEY := {500: Color("8a4a2c"), 200: Color("2f5596"), 100: Color("74458a"), 50: Color("2f7550"), 20: Color("5d646f"), 10: Color("806118")}
const PATIENCE := 22.0        # at the shortest. Help.wait makes it longer.
const CALL_BONUS := 20
const HARD_PAY := 50          # at most, for a shift with every sum worked out by yourself
const CARD := 470.0
const STAND_PAY := 25         # yours for each one who stands: the owner never hears of them
const HURRY_PAY := 40         # for each stage reached in a hurry

var trip: Trip
var cabin: Cabin
var queue: Array[Dictionary] = []   # {seat, dest, fare, given, owed, wait}; the first one is being served
var tags := {}                      # seat -> Button
var paid_seats: Array = []
var right := 0
var asked := 0
var bonus := 0
var tray := 0
var _given: Array[int] = []          # the notes and coins in the tray, in the order they went in
var _own_sums := true               # every sum of this shift was worked out by the player
var _notes := {}                    # note -> Button
var _give: Button
var _undo: Button
var question := {}                  # {text, options, answer, kind, seat}
var _player: Player
var _look: Button
var pocket := 0                     # earned by letting people stand and by hurrying
var fines := 0                      # you asked for it, so you pay
var double := ""                   # how much double XP is left
var _stand: Button
var _hurry: Button
var otis: AutoDriver                # set by main
var _last_stage := 0
var _panel: PanelContainer
var _tags: Control
var _outside := false
var _since_check := 0
var _stage_called := -1
var _wait := 0.0
var _root: Control
var _box: VBoxContainer
var _head: Label
var _score: Label
var _double: Label
var _say: Label
var _say_time := 0.0
var _tray_label: Label
var _bar: ProgressBar
var _held := false
var patient := false                # nobody gets tired of waiting: the first people a new conductor serves


func setup() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_tags = Control.new()
	_tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_tags)
	var top := HBoxContainer.new()
	top.anchor_right = 1.0
	top.offset_left = 30.0
	top.offset_right = -30.0
	top.offset_top = 18.0
	_root.add_child(top)
	_head = _outlined(top, 28)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score = _outlined(top, 28)
	_stand = CareerUi.button(top, "", func() -> void:
		trip.let_stand = 0 if trip.let_stand > 0 else Trip.STANDING
		_choices(), false, 21)
	_hurry = CareerUi.button(top, "", func() -> void:
		otis.hurry = not otis.hurry
		_tell("Otis: \"Sawa, hold on! If the police see us, you pay.\"" if otis.hurry else "Otis: \"Pole pole then.\"", not otis.hurry)
		_choices(), false, 21)
	_look = CareerUi.button(top, "Look outside", func() -> void: look_outside(not _outside), false, 21)
	CareerUi.button(top, "Menu", func() -> void: menu_pressed.emit(), true, 21)
	top.add_theme_constant_override("separation", 18)
	_double = _outlined(_root, 24)
	_double.add_theme_color_override("font_color", Hud.YELLOW)
	_double.anchor_left = 1.0
	_double.anchor_right = 1.0
	_double.offset_left = -330.0
	_double.offset_right = -30.0
	_double.offset_top = 84.0
	_double.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_say = _outlined(_root, 30)
	_say.anchor_right = 1.0
	_say.offset_right = -CARD - 20.0
	_say.offset_top = 76.0
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pc := PanelContainer.new()
	_panel = pc
	pc.anchor_left = 1.0
	pc.anchor_right = 1.0
	pc.anchor_top = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = -CARD - 18.0
	pc.offset_right = -18.0
	pc.offset_bottom = -18.0
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var st := Board.plate(14.0, 8)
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


func start(t: Trip, p: Player) -> void:
	trip = t
	_player = p
	cabin = Cabin.new()
	p.add_child(cabin)
	queue.clear()
	paid_seats.clear()
	question = {}
	right = 0
	asked = 0
	bonus = 0
	pocket = 0
	fines = 0
	_own_sums = Help.fares == "hard"
	_last_stage = 0
	otis.hurry = false
	_choices()
	_empty_tray()
	_since_check = 0
	_stage_called = -1
	_wait = 0.0
	trip.boarded.connect(_on_boarded)
	trip.got_off.connect(_on_got_off)
	_held = false
	visible = true
	look_outside(false)
	Help.grow(_root)
	_show()


func _on_boarded(dest: int, paid: int) -> void:
	var who: Dictionary = trip.aboard[-1]
	cabin.sit(who.seat, who.look, who.size)
	if trip.overload() > 0:
		pocket += STAND_PAY
	var notes := [100, 200, 200, 500, 1000].filter(func(n: int) -> bool: return n > paid)
	var note: int = notes[randi() % notes.size()]
	if randf() < Help.FARES[Help.fares][2]:
		note = paid              # the exact fare, no change needed
	queue.append({"seat": who.seat, "dest": dest, "fare": paid, "given": note, "owed": false, "wait": 0.0})
	cabin.hold(who.seat, note)
	if queue.size() == 1 and question.is_empty():
		_wait = 0.0
		_show()


func _choices() -> void:
	_stand.text = "Standing: yes" if trip.let_stand > 0 else "Seats only"
	_hurry.text = "Hurrying" if otis.hurry else "Hurry up, Otis!"


## The police have let the matatu go.
func stopped(cost: int, rows: Array[Dictionary]) -> void:
	fines += cost
	if cost > 0:
		otis.hurry = false
		trip.let_stand = 0
		_choices()
		_tell("Otis: \"%s was your idea, so you pay the KSh %d.\"" % ["That" if rows.filter(func(x: Dictionary) -> bool: return not x.good).size() > 1 else "Hurrying" if rows.any(func(x: Dictionary) -> bool: return x.id == "speed" and not x.good) else "Letting them stand", cost], false)
	else:
		_tell("The police found nothing wrong. Twende!", true)


## Whoever leaves before you reach them is lost money, or an angry customer.
func _on_got_off(seat: int) -> void:
	cabin.leave(seat)
	paid_seats.erase(seat)
	if question.get("seat", 0) == seat:
		question = {}
		_next()
	for i in queue.size():
		if queue[i].seat == seat:
			if queue[i].owed:
				_tell("Seat %d got off without their KSh %d change!" % [seat, queue[i].given], false)
			else:
				asked += 1
				_tell("Seat %d got off without paying!" % seat, false)
			queue.remove_at(i)
			if i == 0 and question.is_empty():
				_next()
			return


func _leaving(q: Dictionary) -> bool:
	return trip.at_stage >= trip.last_stage or q.dest <= trip.at_stage


## Otis keeps the door shut while somebody who gets off here has not paid or still wants change.
func holding() -> bool:
	return Help.wait != "short" and trip.at_stage >= 0 and _player.kmh() < 1.5 and queue.any(_leaving)


## Whoever gets off here is served before the rest.
func _leavers_first() -> void:
	for i in queue.size():
		if _leaving(queue[i]):
			queue.push_front(queue.pop_at(i))
			return


## The help options have changed.
func helped() -> void:
	Help.grow(_root)
	_own_sums = _own_sums and Help.fares == "hard"
	if visible or is_instance_valid(cabin):
		_show()


## Serve this passenger now. The tags call it, and so does a tap on the person.
func serve(seat: int) -> void:
	if not question.is_empty():
		return
	for i in range(1, queue.size()):
		if queue[i].seat == seat:
			queue.push_front(queue.pop_at(i))
			_next()
			return


## What a passenger still needs: "pay", "owed", "paid", or "ask" while they claim to have paid.
func status(seat: int) -> String:
	if question.get("seat", 0) == seat:
		return "ask"
	for q in queue:
		if q.seat == seat:
			return "owed" if q.owed else "pay"
	return "paid"


func inside() -> bool:
	return not _outside and is_instance_valid(cabin)


func look_outside(on: bool) -> void:
	_outside = on
	_look.text = "Look inside" if on else "Look outside"
	_tags.visible = not on
	if is_instance_valid(cabin):
		cabin.visible = not on
		_player._body.visible = on
		if on:
			cabin.release()


func _unhandled_input(e: InputEvent) -> void:
	if not visible or not inside() or not e is InputEventScreenTouch or not e.pressed or _panel.get_global_rect().has_point(e.position):
		return
	var best := 90.0
	var seat := 0
	for id: int in tags:
		var gap: float = tags[id].get_global_rect().get_center().distance_to(e.position - Vector2(0, 50))
		if tags[id].visible and gap < best:
			best = gap
			seat = id
	if seat > 0:
		serve(seat)


const LOOKS := {"pay": Color("f2b632"), "owed": Color("ff8a5c"), "paid": Color("2f8f5b"), "ask": Color("ffffff")}

## Keeps a tag over every head: seat number, what they need, and who gets off next.
func _draw_tags() -> void:
	var cam := get_viewport().get_camera_3d()
	var here := {}
	for a in trip.aboard:
		var seat: int = a.get("seat", 0)
		if seat < 1 or seat > cabin.seat_count() + Cabin.AISLE.size():
			continue
		here[seat] = true
		if not tags.has(seat):
			var nb := CareerUi.button(_tags, "", func() -> void: serve(seat), false, 18)
			nb.custom_minimum_size = Vector2(64, 0)
			tags[seat] = nb
			Help.grow(_tags)
		var b: Button = tags[seat]
		var kind := status(seat)
		var words := "%d  Paid" % seat
		if kind == "ask":
			words = "%d  Paid?" % seat
		elif kind != "paid":
			for q in queue:
				if q.seat == seat:
					words = ("%d  Owed %d" if q.owed else "%d  %d/-") % [seat, q.given]
		if a.dest <= trip.next_stage:
			words += "\nnext stop"
		var served_now: bool = kind == "ask" or (question.is_empty() and not queue.is_empty() and queue[0].seat == seat)
		var look := kind + str(served_now)
		if b.get_meta("look", "") != look:
			b.set_meta("look", look)
			var s := CareerUi.box(LOOKS[kind], 7)
			s.content_margin_left = 8
			s.content_margin_right = 8
			s.content_margin_top = 2
			s.content_margin_bottom = 3
			if served_now:
				s.set_border_width_all(4)
				s.border_color = Color.WHITE if kind != "ask" else Hud.YELLOW
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, s)
			for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(c, Color.WHITE if kind == "paid" else Hud.INK)
			b.z_index = 30 if served_now else 20 - seat   # front rows over the rows behind
		b.text = words
		b.reset_size()
		var at := cabin.head(seat)
		b.visible = not cam.is_position_behind(at)
		b.position = cam.unproject_position(at) - Vector2(b.size.x * 0.5, b.size.y + 4.0)
	for seat: int in tags.keys():
		if not here.has(seat):
			tags[seat].queue_free()
			tags.erase(seat)


func step(dt: float) -> void:
	if inside():
		_draw_tags()
	_say_time -= dt
	_say.modulate.a = clampf(_say_time * 2.0, 0.0, 1.0)
	var i := mini(trip.next_stage, trip.last_stage)
	_head.text = "At %s" % trip.route.stage_name(trip.at_stage) if trip.at_stage >= 0 else "Next: %s" % trip.route.stage_name(i)
	_score.text = "Paid: %d of %d    Right: %d of %d" % [trip.aboard.size() - queue.size(), trip.aboard.size(), right, asked]
	_double.text = "Double XP  %s" % double if double != "" else ""
	if trip.at_stage > _last_stage:
		_last_stage = trip.at_stage
		if otis.hurry:
			pocket += HURRY_PAY
			_tell("Early! + KSh %d for you" % HURRY_PAY, true)
	if Help.big:                # larger words, and the Menu button must still fit
		_score.text = "Paid: %d of %d" % [trip.aboard.size() - queue.size(), trip.aboard.size()]
	var hold := holding()
	if hold:
		_head.text += ". Otis waits for fares"
		if not _held and question.is_empty() and tray == 0 and not _leaving(queue[0]):
			_leavers_first()
			_next()
	_held = hold
	if trip.at_stage >= 0 and trip.at_stage < trip.last_stage and trip.at_stage != _stage_called and question.is_empty():
		_stage_called = trip.at_stage
		_ask_call()
	if question.is_empty() and queue.is_empty():
		return
	if question.is_empty():
		# Each passenger keeps their own patience, so jumping between them does not reset it.
		queue[0].wait += dt
		_wait = queue[0].wait
	else:
		_wait += dt
	if patient:
		_wait = 0.0
		for q in queue:
			q.wait = 0.0
	if _bar:
		_bar.visible = not patient and Help.patience(PATIENCE) < INF
		_bar.value = 1.0 - _wait / Help.patience(PATIENCE)
	if _wait > Help.patience(PATIENCE):
		if question.is_empty():
			var q: Dictionary = queue.pop_front()
			cabin.hold(q.seat, 0)
			paid_seats.append(q.seat)
			if holding():
				_leavers_first()
			asked += 0 if q.owed else 1
			_tell("Too slow! The passenger got tired of waiting.", false)
		question = {}
		_next()


func _tell(words: String, good: bool) -> void:
	_say.text = words
	_say.add_theme_color_override("font_color", Help.c("9df5b5") if good else Help.c("ffb3a8"))
	_say_time = Help.reading(2.6)
	sound.emit("coin" if good else "door")


func _next() -> void:
	_empty_tray()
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
	if not has_paid and queue.any(func(q: Dictionary) -> bool: return q.seat == seat and q.owed):
		return
	question = {"text": "Seat %d says: \"I have paid already!\" Is that true?" % seat, "options": ["Yes, they paid", "No, not yet"], "answer": "Yes, they paid" if has_paid else "No, not yet", "kind": "paid", "seat": seat}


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
	if queue.is_empty() or Help.fares == "normal" and tray + n > change_due():
		return
	_given.append(n)
	tray += n
	_tray_changed()


## Takes back the last note.
func undo() -> void:
	if not _given.is_empty():
		tray -= _given.pop_back()
		_tray_changed()


func _empty_tray() -> void:
	tray = 0
	_given.clear()


## What the passenger at the front must get back.
func change_due() -> int:
	return queue[0].given - queue[0].fare if not queue.is_empty() else 0


func _tray_changed() -> void:
	if _tray_label == null:
		return
	var sum := " + ".join(_given.map(func(n: int) -> String: return str(n)))
	var to_go := change_due() - tray
	if Help.fares == "normal":
		_tray_label.text = "%s. Exactly right!" % sum if to_go == 0 else ("%s, %d to go" % [sum, to_go] if tray > 0 else "Tap notes and coins to make it up")
		_tray_label.add_theme_color_override("font_color", Color("1f6b43") if to_go == 0 else Board.INK)
		for n: int in _notes:
			_notes[n].disabled = n > to_go
	else:
		_tray_label.text = "Your change: KSh %d" % tray if _given.size() < 2 else "%s = %d" % [sum, tray]
	_undo.disabled = _given.is_empty()
	_give.disabled = Help.fares == "normal" and to_go != 0


## One tap: the exact fare, or the fare and the right change on Easy.
func take() -> void:
	if not queue.is_empty():
		tray = change_due()
		give()


func give() -> void:
	if queue.is_empty() or not question.is_empty() or Help.fares == "normal" and tray != change_due():
		return
	var q: Dictionary = queue.pop_front()
	var due: int = q.given - q.fare
	cabin.hold(q.seat, 0)
	asked += 0 if q.owed else 1
	if tray == due:
		right += 0 if q.owed else 1
		_tell("Asante! Exactly KSh %d." % due if due > 0 else "Asante! The exact fare.", true)
	elif tray < due:
		# They keep an "Owed" tag until you give them the rest.
		_tell("Hey! My change is KSh %d short." % (due - tray), false)
		q.fare = 0
		q.given = due - tray
		q.owed = true
		queue.append(q)
		if holding():
			_leavers_first()
		_next()
		return
	else:
		_tell("You gave KSh %d too much." % (tray - due), false)
	paid_seats.append(q.seat)
	if holding():
		_leavers_first()
	_since_check += 1
	if _since_check >= 4:
		_since_check = 0
		_ask_paid()
	_next()


## Extra pay on Hard, if it was Hard from the first fare to the last.
func hard_pay() -> int:
	return int(round(accuracy() * HARD_PAY / 10.0)) * 10 if _own_sums and right > 0 else 0


## Share of the work done right. People left waiting at the end count half.
func accuracy() -> float:
	var total := asked + queue.size() * 0.5
	return 1.0 if total <= 0.0 else right / total


func stop() -> void:
	look_outside(true)
	visible = false
	queue.clear()
	question = {}
	for seat: int in tags:
		tags[seat].queue_free()
	tags.clear()
	if is_instance_valid(cabin):
		cabin.queue_free()
	cabin = null


func _show() -> void:
	_fill()
	Help.grow(_box, 600.0)


func _fill() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_tray_label = null
	_bar = null
	_notes.clear()
	if question.is_empty() and queue.is_empty():
		CareerUi.text(_box, "Everyone has paid. Enjoy the ride.", 24, Board.FADED, true)
		return
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.value = 1.0
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 3))
	_bar.add_theme_stylebox_override("background", CareerUi.box(Color(Board.INK, 0.16), 3))
	_box.add_child(_bar)
	if not question.is_empty():
		CareerUi.text(_box, question.text, 26, Board.INK, true)
		var h := VBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		_box.add_child(h)
		for o: String in question.options:
			var b := CareerUi.button(h, o, func() -> void: choose(o), false, 21)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 74)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var q := queue[0]
	if q.owed:
		_top(q.seat, "Seat %d is still owed change" % q.seat)
		CareerUi.text(_box, "Give KSh %d" % q.given, 34, Board.RED)
	else:
		_top(q.seat, ("Gives you KSh %d" if q.given > q.fare else "Pays exactly KSh %d") % q.given)
		var row := HBoxContainer.new()
		_box.add_child(row)
		var to := CareerUi.text(row, "Fare to %s" % trip.route.stage_name(q.dest), 21, Board.FADED)
		to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		to.clip_text = true
		CareerUi.text(row, "KSh %d" % q.fare, 32, Board.INK)
	if Help.fares == "easy" or q.given == q.fare:
		var back := change_due()
		var one := CareerUi.button(_box, "Give KSh %d" % back if q.owed else ("Take %d, give back %d" % [q.given, back] if back > 0 else "Take KSh %d" % q.given), take, true, 28)
		one.custom_minimum_size = Vector2(0, 110)
		_others()
		return
	if Help.fares == "normal" and not q.owed:
		Board.words(_box, "Give back KSh %d" % change_due(), 40, Board.RED, true)
	_tray_label = CareerUi.text(_box, "", 24, Board.INK, true)
	var notes := GridContainer.new()
	notes.columns = 3
	notes.add_theme_constant_override("h_separation", 8)
	notes.add_theme_constant_override("v_separation", 8)
	_box.add_child(notes)
	for n: int in NOTES:
		var b := CareerUi.button(notes, str(n), func() -> void: add_note(n), false, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 72)
		b.add_theme_font_override("font", Board.HEAD)
		b.add_theme_font_size_override("font_size", 38)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, Board.key(MONEY[n], state))
		_notes[n] = b
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 10)
	_box.add_child(last)
	_undo = CareerUi.button(last, "Undo", undo, false, 24)
	_give = CareerUi.button(last, "Give change", give, true, 26)
	_give.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_changed()
	_others()


## The dark strip on top of the board: whose turn it is, and what they hold out.
func _top(seat: int, about: String) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.box(Board.INK, 5, 8.0))
	_box.add_child(pc)
	_box.move_child(pc, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	pc.add_child(row)
	var n := Board.Number.new(44.0)
	n.show_text(str(seat))
	row.add_child(n)
	var l := CareerUi.text(row, about, 26, Color.WHITE, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _others() -> void:
	if queue.size() > 1:
		CareerUi.text(_box, "%d more to serve. Tap a passenger to pick who is next." % (queue.size() - 1), 20, Board.FADED, true)
