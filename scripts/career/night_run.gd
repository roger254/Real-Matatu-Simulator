class_name NightRun
extends TripExtra
## One night shift on the road: who rides at night and what they want, and a driver who gets sleepy. Tea helps.

const TIRING := 0.0021        # each second; a night takes about five minutes
const HEAVY := 0.5            # from here the eyes start to close
const TEA := 50
const TEA_HELPS := 0.4
# kind -> [share, what they say when they get in]
const WHO := {
	"nurse": [0.4, ["\"Twelve hours on my feet. Pole pole, please.\"", "\"Night ward is over. Wake me at my stage.\""]],
	"clubber": [0.35, ["\"DEREEE! Is there an after-party in here?\"", "\"I've lost one shoe. Twende!\""]],
	"airport": [0.25, ["\"My shift at the airport starts soon. Usichelewe!\"", "\"Planes don't wait, boss.\""]],
}
const NURSE_COMFORT := 85.0
const SICK_COMFORT := 75.0
const CLEANING := 150

var tired := NightShift.FRESH
var teas := 0
var sick := 0
var pleased := 0
var _said := {}
var _shut := 0.0              # how far the eyes are closed, 0 to 1
var _nod := 0.0               # seconds left of this nod
var _next := 6.0
var _pull := 0.0
var _lids: Array[ColorRect] = []
var _box: VBoxContainer
var _text: Label
var _tea: Button


func setup(t: Trip) -> void:
	super(t)
	if hud == null:
		return
	for i in 2:
		var lid := ColorRect.new()
		lid.color = Color(0.01, 0.01, 0.015, 0.96)
		lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lid.anchor_right = 1.0
		hud._game.add_child(lid)
		hud._game.move_child(lid, 0)
		_lids.append(lid)
		_cards.append(lid)
	_box = card(404.0)
	_box.get_parent().position.x += WIDE + 16.0
	_text = words(_box, 20)
	_tea = button(_box)
	_tea.text = "Chai, KSh %d" % TEA


func fare(paid: int) -> int:
	return int(round(paid * NightShift.FARE / 10.0)) * 10


func got_in(a: Dictionary) -> void:
	var roll := trip.rng.randf()
	for k: String in WHO:
		roll -= WHO[k][0]
		if roll < 0.0:
			a["night"] = k
			break
	var kind: String = a.get("night", "airport")
	a["night"] = kind
	if not _said.has(kind):
		_said[kind] = true
		trip.message.emit(WHO[kind][1][trip.rng.randi() % 2], true)


func got_off(a: Dictionary) -> void:
	match a.get("night", ""):
		"nurse":
			if trip.comfort >= NURSE_COMFORT and not a.late:
				_thank(40, "Nurse")
		"airport":
			if not a.late and (trip.at_stage < 0 or trip.due.is_empty() or trip.time <= trip.due[trip.at_stage] + Trip.STOP_TIME):
				_thank(30, "Airport staff")
		"clubber":
			if trip.comfort < SICK_COMFORT and trip.rng.randf() < 0.5:
				sick += 1
				trip.message.emit("Too much party, too many bends. Cleaning: KSh %d" % CLEANING, false)


func _thank(tip: int, who: String) -> void:
	pleased += 1
	trip.tips += tip
	trip.sound.emit("coin")
	trip.message.emit("%s: \"Asante sana.\" + KSh %d tip" % [who, tip], true)


func step(dt: float, p: Player) -> void:
	super(dt, p)
	tired = minf(1.0, tired + TIRING * dt)
	_nodding(dt, p)
	if _box:
		var here := trip.at_stage >= 0 and trip.at_stage < trip.last_stage and p.kmh() < 1.5 and tired > 0.2
		_box.get_parent().visible = here
		if here:
			_text.text = "You can hardly see the road." if tired > 0.75 else ("Your eyes are heavy." if tired > HEAVY else "A long night. Tea now keeps you sharp.")
			_box.get_parent().size = Vector2(WIDE, 0)
		_draw_lids()


## The eyes fall shut for a moment and the car wanders. The more tired, the longer and the more often.
func _nodding(dt: float, p: Player) -> void:
	var how := clampf((tired - HEAVY) / (1.0 - HEAVY), 0.0, 1.0)
	if _nod > 0.0:
		_nod -= dt
		if p.speed > 3.0:
			p.yaw += _pull * dt
	elif tired > HEAVY and p.speed > 3.0:
		_next -= dt
		if _next <= 0.0:
			_nod = lerpf(0.7, 1.7, how)
			_next = lerpf(11.0, 4.5, how) * trip.rng.randf_range(0.8, 1.2)
			_pull = (0.1 + 0.16 * how) * (1.0 if trip.rng.randf() < 0.5 else -1.0)
	_shut = move_toward(_shut, lerpf(0.6, 0.94, how) if _nod > 0.0 else 0.0, dt * (2.2 if _nod > 0.0 else 4.0))


func _draw_lids() -> void:
	_lids[0].anchor_bottom = _shut * 0.5
	_lids[1].anchor_top = 1.0 - _shut * 0.5
	_lids[1].anchor_bottom = 1.0


func drink() -> void:
	if tired <= 0.2 or trip.at_stage < 0:
		return
	teas += 1
	tired = maxf(0.0, tired - TEA_HELPS)
	_nod = 0.0
	_next = 8.0
	trip.sound.emit("coin")
	trip.message.emit("Chai ya maziwa, very hot. You are awake!", true)


func _input(e: InputEvent) -> void:
	if _tea and tapped(e, _tea):
		drink()


func result() -> Dictionary:
	return {"night": true, "tea": teas * TEA, "cleaning": sick * CLEANING}
