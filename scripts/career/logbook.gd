class_name Logbook
extends RefCounted
## The life of each car: how far it has gone, who had it before, its great days and its scars.

const LINES := 8             # of each kind, the newest
const OLD := 1500.0          # km after which buyers start to doubt
const TIRED := 9000.0        # km at which the price stops falling
const LOST := 0.45           # share of the price that is gone by then
const REAL := 8.0            # the roads in the game are shorter than the real ones

## What the hidden cars went through before you found them.
const BEFORE := {
	"sungura": ["Mwalimu Njeri, who drove it to school for 30 years"], "mzee": ["A chief", "His son, who forgot where he parked it"], "shamba": ["A cabbage farmer from Kinangop"],
	"kifaru": ["A safari company", "A priest with a very big parish"], "umeme": ["A man who left in a hurry"], "dhahabu": ["DJ Fundi", "His cousin", "DJ Fundi again"],
}

var _of := {}


func of(uid: int) -> Dictionary:
	if not _of.has(uid):
		_of[uid] = {"km": 0.0, "trips": 0, "owners": [], "great": [], "scars": []}
	return _of[uid]


## Opens the book for a car that joins the garage.
func start(car: Dictionary, owners := [], km := -1.0) -> void:
	var b := of(car.uid)
	b.owners = owners.duplicate() if not owners.is_empty() else BEFORE.get(car.id, []).duplicate()
	b.km = km if km >= 0.0 else 900.0 * b.owners.size()


func note(uid: int, kind: String, line: String) -> void:
	var list: Array = of(uid)[kind]
	list.push_front(line)
	if list.size() > LINES:
		list.resize(LINES)


func drive(uid: int, metres: float) -> void:
	of(uid).km += metres / 1000.0 * REAL


func after_trip(car: Dictionary, r: Dictionary, road: String, seats: int, worse: float) -> void:
	var b := of(car.uid)
	drive(car.uid, Route.ALL[road].length)
	b.trips += 1
	var place: String = Route.ALL[road].name
	if r.comfort >= 98.0 and r.get("carried", 0) >= seats:
		note(car.uid, "great", "Trip %d, %s: full house and nobody spilled their tea" % [b.trips, place])
	elif r.get("stages", 0) > 0 and r.get("stages_on_time", 0) == r.stages and r.get("knocks", 0) == 0 and b.trips % 5 == 0:
		note(car.uid, "great", "Trip %d, %s: on time at every stage" % [b.trips, place])
	if b.trips in [10, 50, 100, 250, 500, 1000]:
		note(car.uid, "great", "Trip number %d" % b.trips)
	if r.get("knocks", 0) >= 3:
		note(car.uid, "scars", "Trip %d, %s: %d knocks in one trip" % [b.trips, place, r.knocks])
	elif worse >= 4.0:
		note(car.uid, "scars", "Trip %d, %s: bent a rim in a flooded pothole" % [b.trips, place])


## What is left of the price after all those kilometres. A great name is worth something too.
func share(uid: int) -> float:
	if not _of.has(uid):
		return 1.0
	var b: Dictionary = _of[uid]
	return 1.0 - LOST * clampf((b.km - OLD) / (TIRED - OLD), 0.0, 1.0) + minf(b.great.size() * 0.01, 0.05)


func verdict(uid: int) -> String:
	var s := share(uid)
	return "Buyers like it" if s >= 0.95 else "Buyers look at the kilometres" if s > 0.75 else "Hard to sell: buyers see how far it has gone"


func forget(uid: int) -> void:
	_of.erase(uid)


func save() -> Dictionary:
	var out := {}
	for uid: int in _of:
		out[str(uid)] = _of[uid]
	return out


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_of.clear()
	for car in cars:
		var d: Variant = data.get(str(car.uid)) if data is Dictionary else null
		if not d is Dictionary:
			start(car)
			continue
		var b := of(car.uid)
		b.km = maxf(0.0, float(d.km)) if d.get("km") is float or d.get("km") is int else 0.0
		b.trips = maxi(0, int(d.trips)) if d.get("trips") is float or d.get("trips") is int else 0
		for kind: String in ["owners", "great", "scars"]:
			if d.get(kind) is Array:
				for line: Variant in d[kind].slice(0, LINES):
					b[kind].append(str(line).left(120))


## The page in the garage.
func show(ui: CareerUi, v: Node, car: Dictionary) -> void:
	var b := of(car.uid)
	CareerUi.text(v, "%s km, %d trips with you. %s." % [Career.cash(int(b.km)), b.trips, verdict(car.uid)], 21, CareerUi.SOFT, true)
	for kind: Array in [["owners", "Before you"], ["great", "Great days"], ["scars", "Scars"]]:
		if not b[kind[0]].is_empty():
			CareerUi.text(v, kind[1], 21, Color.WHITE)
			for line: String in b[kind[0]]:
				CareerUi.text(v, line, 20, CareerUi.SOFT, true)
