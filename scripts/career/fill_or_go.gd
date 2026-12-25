class_name FillOrGo
extends TripExtra
## Fill up or go. Once everyone at a stage is in, more people come one by one while you wait. The clock runs,
## and a matatu behind you is loading too. If it fills first, it takes most of the people at your next stage.

const ARRIVE := 6.5           # seconds between people, before reputation
const MOST := 5               # how many come to one stage
const RIVAL_CHANCE := 0.8
const RIVAL_SEAT := 1.5       # seconds it needs for each of its seats
const RIVAL_SEATS := 14
const TAKES := 0.6            # its share of the next stage

var traffic: Traffic
var arrived := 0              # on the whole trip
var lost := 0                 # people the matatu behind took
var behind := 0.0             # how many it has loaded
var _stage := -1
var _came := 0
var _next := 0.0
var _has_rival := false
var _gone := false
var _car := {}
var _card_box: VBoxContainer
var _free: Label
var _rival: Label


func setup(t: Trip) -> void:
	super(t)
	if hud:
		_card_box = card(404.0)
		_free = words(_card_box, 19)
		_rival = words(_card_box, 19, Hud.YELLOW)


func step(dt: float, p: Player) -> void:
	super(dt, p)
	var i := trip.at_stage
	var parked := i >= 0 and i < trip.last_stage and p.kmh() < 1.5
	if i >= 0 and i != _stage and parked:
		_arrive_at(i)
	if not _car.is_empty():
		_drive_rival(p)
	var filling: bool = parked and i == _stage and trip.waiting[i].is_empty() and trip.aboard.size() < trip.seats
	if filling:
		_wait(dt, i)
	if parked and i == _stage and _has_rival and not _gone and trip.waiting[i].is_empty():
		behind += dt / RIVAL_SEAT
		if behind >= RIVAL_SEATS:
			_rival_leaves(i)
	_show(filling)


func _arrive_at(i: int) -> void:
	_stage = i
	_came = 0
	_next = ARRIVE * trip.board_time
	behind = 0.0
	_gone = false
	_has_rival = i < trip.last_stage and trip.rng.randf() < RIVAL_CHANCE
	_let_go()


func _wait(dt: float, i: int) -> void:
	var express := trip.hustle != null and trip.hustle.id == "express"
	if _came >= MOST or express and i > 0:
		return
	_next -= dt
	if _next > 0.0:
		return
	_next = ARRIVE * trip.board_time * trip.rng.randf_range(0.8, 1.3)
	_came += 1
	arrived += 1
	var who := Vehicles.person(trip.rng)
	trip.add_child(who)
	trip._stand(who, i, 1)
	trip.waiting[i].append({"node": who, "dest": trip.last_stage if express else trip.rng.randi_range(i + 1, trip.last_stage)})


func _rival_leaves(i: int) -> void:
	_gone = true
	_let_go()
	var next: Array = trip.waiting[i + 1] if i + 1 < trip.last_stage else []
	var gone := int(ceilf(next.size() * TAKES))
	for n in gone:
		next.pop_back().node.queue_free()
	lost += gone
	if gone > 0:
		if trip.riders:
			trip.riders.stand()
		trip.message.emit("The matatu behind filled first! It takes %d people at %s" % [gone, trip.route.stage_name(i + 1)], false)


# ---- The matatu itself, borrowed from the traffic

func _drive_rival(p: Player) -> void:
	var goal: float = p.s - (p.length + _car.length) * 0.5 - 2.5
	if trip.at_stage != _stage or p.s > Route.STAGE_S[_stage] + 25.0:
		_let_go()
		return
	_car.want = clampf((goal - _car.s) * 0.6, 0.0, 8.0)
	_car.lane = Route.BAY_D if goal - _car.s < 28.0 else Route.LANE_OUTER


func _bring_rival(p: Player) -> void:
	if traffic == null or p.s < Route.STAGE_S[_stage] - 6.0 or not traffic._free_spot(p.s - 42.0, Route.LANE_OUTER, {}):
		return
	_car = traffic.add_spare("matatu")
	_car.s = p.s - 42.0
	_car.lane = Route.LANE_OUTER
	_car.d = _car.lane
	_car.v = 6.0


## It pulls out when the lane beside it is free, and from then on it is ordinary traffic.
func _let_go() -> void:
	if _car.is_empty():
		return
	_car.lane = Route.LANE_OUTER
	_car.want = 12.5
	_car = {}


func _show(filling: bool) -> void:
	if filling and _has_rival and not _gone and _car.is_empty() and behind > 0.0 and behind < 2.0:
		_bring_rival(player)
	if _card_box == null:
		return
	_card_box.get_parent().visible = filling
	if not filling:
		return
	# Beside the card about people for other routes when that is up, so neither covers the steering.
	var beside: bool = trip.riders != null and trip.riders._panel != null and trip.riders._panel.visible
	_card_box.get_parent().position = Vector2(LEFT + (WIDE + 16.0 if beside else 0.0), hud.left_bottom() + 10.0)
	var free := trip.seats - trip.aboard.size()
	_free.text = "%d seat%s free. %s" % [free, "" if free == 1 else "s", "Nobody else is coming." if _came >= MOST else "Wait for more, or go?"]
	_rival.visible = _has_rival
	_rival.text = "It left before you!" if _gone else "Matatu behind: %d of %d" % [mini(int(behind), RIVAL_SEATS), RIVAL_SEATS]


func result() -> Dictionary:
	return {"waited_for": arrived, "lost_people": lost}
