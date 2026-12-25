class_name Violations
extends Node3D
## Traffic offences on one trip: who breaks which rule, who sees it, and what it costs.
## Fines are a tenth of the published Kenyan schedule (Traffic (Minor Offences) Rules, 2016), to fit the game's prices.
## Overloading: the Traffic Act (section 100) allows up to KSh 20,000 and 5,000 for each person too many. The game takes a flat 150 each, so that the risk can be worth it.
## Lines, insurance, tyres, lights, "over 20" and all demerit points are game values.

signal message(text: String, good: bool)
signal sound(name: String)

# id -> [label, fine in game shillings, points]
const RULES := {
	"speed_6": ["Speeding, 6 to 10 km/h over", 50, 0],
	"speed_11": ["Speeding, 11 to 15 km/h over", 300, 2],
	"speed_16": ["Speeding, 16 to 20 km/h over", 1000, 3],
	"speed_21": ["Speeding, more than 20 over: court", 1500, 5],
	"red": ["Driving through a red light", 300, 3],
	"stage": ["Picking up away from a stage", 300, 1],
	"pavement": ["Driving off the road", 500, 3],
	"lines": ["Driving on the line", 200, 1],
	"obstruct": ["Blocking the road", 1000, 1],
	"overload": ["Carrying more than your seats", 150, 2],
	"insurance": ["Insurance out of date", 1000, 0],
	"tyres": ["Worn tyres", 500, 0],
	"lights": ["A broken light", 200, 0],
	"belts": ["Seat belts not working", 100, 0],
	"body": ["Not fit for the road", 1000, 0],
	"ran": ["Not stopping for the police", 500, 3],
}

var route: Route
var rng := RandomNumberGenerator.new()
var signs: RoadSigns
var caught: Array[Dictionary] = []
var _last_s := 0.0
var lanes := LaneKeeping.new()
var _parked := 0.0
var _police_done := false
var guided := false          # the police have the car at the side
var stops := false           # PoliceStop does the check by the road, so it is not done here
var _cameras := {}
var _last_limit := 0.0


func setup(r: Route, s: RoadSigns) -> void:
	route = r
	signs = s
	rng.randomize()
	_last_s = Route.STAGE_S[0]


func step(dt: float, p: Player, trip: Trip) -> void:
	var limit := Route.limit_at(p.s)
	if limit != _last_limit:
		if _last_limit > 0.0:
			message.emit("Speed limit %d" % limit, true)
		_last_limit = limit
	var nose := p.length * 0.5
	for i in Route.LIGHTS.size():
		var line := Route.LIGHTS[i] - nose
		if _last_s < line and p.s >= line and p.speed > 1.0 and signs.lights_state(i) == "red":
			_offence("red")
	_speed_cameras(p, limit)
	if not stops:
		_police(p, trip)
	_lines(dt, p, trip)
	_blocking(dt, p, trip)
	_last_s = p.s


## The trip turned onto a back road: the same record, on new streets.
func reroute(r: Route, s: RoadSigns, at: float) -> void:
	route = r
	signs = s
	_last_s = at


static func speed_rule(over: float) -> String:
	if over >= 21.0:
		return "speed_21"
	if over >= 16.0:
		return "speed_16"
	if over >= 11.0:
		return "speed_11"
	return "speed_6" if over >= 6.0 else ""


func _check_speed(p: Player, limit: float) -> bool:
	var over := floorf(p.kmh() - limit)
	var rule := speed_rule(over)
	if rule != "":
		_offence(rule, "%d in a %d zone" % [p.kmh(), limit])
		return true
	if over >= 1.0:
		message.emit("Warning: %d km/h over the limit" % over, false)
	return over >= 1.0


## One hidden camera in each stretch between stages.
func _speed_cameras(p: Player, limit: float) -> void:
	for i in Route.STAGE_S.size() - 1:
		var at := lerpf(Route.STAGE_S[i], Route.STAGE_S[i + 1], 0.35 + 0.25 * fposmod(i * 0.37 + route.stage_name(0).length() * 0.21, 1.0))
		if not _cameras.has(i) and not Route.on_back(at) and _last_s < at and p.s >= at:
			_cameras[i] = true
			_check_speed(p, limit)


func _police(p: Player, trip: Trip) -> void:
	if _police_done or Route.POLICE_S < 0.0 or p.s < Route.POLICE_S - 8.0:
		return
	_police_done = true
	var bad := _check_speed(p, minf(Route.limit_at(p.s), 80.0))
	var extra := trip.aboard.size() - trip.seats
	if extra > 0:
		_offence("overload", "%d too many" % extra, extra)
		bad = true
	if not bad:
		message.emit("Police check passed. Safi!", true)


## A warning first, and a fine for whoever does not listen.
func _lines(dt: float, p: Player, trip: Trip) -> void:
	if guided:
		return
	var said := lanes.step(dt, p, trip.hailers)
	if said.is_empty():
		return
	if said[0] == "warn":
		sound.emit("lose")
		message.emit(said[1], false)
	else:
		_offence(said[1])


func _blocking(dt: float, p: Player, trip: Trip) -> void:
	var held_up := trip.traffic_ahead or signs.stop_in(p.s + p.length * 0.5, 1, 0.0) < 45.0
	if p.kmh() > 2.0 or p.d < -Route.half_at(p.s) or trip.at_stage >= 0 or held_up:
		_parked = 0.0
		return
	var before := _parked
	_parked += dt
	if before < 7.0 and _parked >= 7.0:
		message.emit("You are blocking the road. Move!", false)
	if before < 15.0 and _parked >= 15.0:
		_offence("obstruct")


## Someone boarded away from a stage. Traffic police see it about half the time.
func picked_up_outside() -> void:
	if rng.randf() < 0.5:
		_offence("stage")


## Writes an offence down without a word: the police stop shows it in its own way.
func book(id: String, times := 1) -> int:
	var rule: Array = RULES[id]
	caught.append({"id": id, "label": rule[0], "fine": rule[1] * times, "points": rule[2]})
	return rule[1] * times


func _offence(id: String, detail := "", times := 1) -> void:
	var rule: Array = RULES[id]
	var fine := book(id, times)
	sound.emit("whistle")
	message.emit("%s%s. Fine KSh %d" % [rule[0], " (%s)" % detail if detail != "" else "", fine], false)


func fines() -> int:
	var n := 0
	for o in caught:
		n += o.fine
	return n


static func staff_offence(r: RandomNumberGenerator) -> Dictionary:
	var id: String = ["speed_6", "speed_11", "speed_11", "red", "stage", "overload"][r.randi() % 6]
	return {"label": RULES[id][0], "fine": RULES[id][1]}
