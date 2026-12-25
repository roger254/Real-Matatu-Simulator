class_name Roadworthy
extends RefCounted
## What the police look at on your own matatu: insurance, tyres, lights, seat belts and its general condition.
## Everything can be seen and put right before a trip. Career owns one and saves it. Rules only: RoadworthyUi shows it.

const TRIPS_A_DAY := 2
const COVER := 20            # trips one insurance sticker lasts
const COVER_COST := 800
const TREAD_LIMIT := 80.0    # tyres worn further than this fail
const TREAD_WARN := 65.0
const TYRES_COST := 900
const LIGHT_COST := 150
const BELT_COST := 80
const BODY_LIMIT := 70.0     # wear of the whole car
const SLIPPERY := 0.88       # what is left of the grip on worn tyres
const LIGHT_FAILS := 0.05    # the chance on each trip
const BELT_FAILS := 0.06
const SHORTEN := 2           # police stops seen in full before the short way is offered

## check -> [name on the officer's list, the offence it is in Violations.RULES]
const CHECKS := {
	"insurance": ["Insurance", "insurance"], "lights": ["Lights", "lights"], "tyres": ["Tyres", "tyres"],
	"belts": ["Seats and belts", "belts"], "body": ["General condition", "body"],
}

var seen := 0                # police stops so far
var rng := RandomNumberGenerator.new()
var _cars := {}              # car uid -> {cover: trips left, tyres: wear in percent, light: one is broken, belts: how many are broken}


func _init() -> void:
	rng.randomize()


## A car nobody has looked at yet: a new one is in order, an old one has a few things to put right.
func of(car: Dictionary) -> Dictionary:
	if not _cars.has(car.uid):
		var old: bool = car.wear >= 40.0
		_cars[car.uid] = {"cover": 6 if old else COVER, "tyres": clampf(car.wear * 0.8, 0.0, 70.0), "light": false, "belts": 1 if old else 0}
	return _cars[car.uid]


func after_trip(car: Dictionary, r: Dictionary) -> void:
	var it := of(car)
	var heavy: float = r.get("strain", 0.0)
	if not r.get("night", false):
		it.cover = maxi(0, it.cover - 1)
	it.tyres = minf(100.0, it.tyres + 3.0 + heavy * 1.5)
	if rng.randf() < LIGHT_FAILS:
		it.light = true
	if rng.randf() < BELT_FAILS + heavy * 0.05:
		it.belts = mini(it.belts + 1, 6)


## Worn tyres hold the road less well.
func hold(car: Dictionary) -> float:
	return SLIPPERY if of(car).tyres > TREAD_LIMIT else 1.0


## Every check, in the order the officer does them: {id, name, state, good, times, cost}. times counts the fines.
func list(c: Career, car: Dictionary) -> Array[Dictionary]:
	var it := of(car)
	var out: Array[Dictionary] = []
	for id: String in CHECKS:
		var good := true
		var state := ""
		var cost := 0
		var times := 1
		match id:
			"insurance":
				good = it.cover > 0
				state = "%d days left" % ceili(it.cover / float(TRIPS_A_DAY)) if it.cover > TRIPS_A_DAY else ("Last day" if good else "Out of date")
				cost = COVER_COST if it.cover <= COVER / 2 else 0
			"lights":
				good = not it.light
				state = "All working" if good else "One is broken"
				cost = 0 if good else LIGHT_COST
			"tyres":
				good = it.tyres <= TREAD_LIMIT
				state = ("Good" if it.tyres < TREAD_WARN else "Nearly worn out") if good else "Worn smooth"
				cost = TYRES_COST if it.tyres >= TREAD_WARN else 0
			"belts":
				good = it.belts == 0
				state = "All working" if good else ("1 belt is broken" if it.belts == 1 else "%d belts are broken" % it.belts)
				cost = it.belts * BELT_COST
				times = maxi(1, it.belts)
			"body":
				good = car.wear <= BODY_LIMIT
				state = "Fit for the road" if good else "Not fit for the road"
				cost = 0 if good else c.repair_cost(car)
		out.append({"id": id, "name": CHECKS[id][0], "state": state, "good": good, "times": times, "cost": cost})
	return out


## What the fines come to when the police stop you like this.
func risk(c: Career, car: Dictionary) -> int:
	var n := 0
	for x in list(c, car):
		n += 0 if x.good else int(Violations.RULES[CHECKS[x.id][1]][1]) * int(x.times)
	return n


func mend(car: Dictionary, id: String) -> void:
	var it := of(car)
	match id:
		"insurance": it.cover = COVER
		"lights": it.light = false
		"tyres": it.tyres = 0.0
		"belts": it.belts = 0


func forget(uid: int) -> void:
	_cars.erase(uid)


func save() -> Dictionary:
	return {"seen": seen, "cars": _cars}


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_cars.clear()
	seen = 0
	if not data is Dictionary:
		return
	seen = maxi(0, int(Career._num(data, "seen", 0.0)))
	for car in cars:
		var d: Variant = data.cars.get(str(car.uid)) if data.get("cars") is Dictionary else null
		if d is Dictionary:
			_cars[car.uid] = {"cover": clampi(int(Career._num(d, "cover", 0.0)), 0, COVER), "tyres": clampf(Career._num(d, "tyres", 0.0), 0.0, 100.0),
				"light": d.get("light") == true, "belts": clampi(int(Career._num(d, "belts", 0.0)), 0, 6)}
