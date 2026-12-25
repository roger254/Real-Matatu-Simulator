class_name Fans
extends RefCounted
## People who follow one matatu. Reputation belongs to the driver; fans belong to the car, and leave with it.

## [fans needed, what the matatu is called then, how many more wait for it at each stage]
const LEVELS := [[0, "Nobody knows it yet", 0], [60, "Known at the stage", 1], [250, "Known on the route", 2], [800, "People wait for it", 3], [2500, "Famous", 4]]
const MAKES_WAY := 2         # from this level drivers let it pass when it hoots
const MOST := 99999
const LOOKS := ["finish", "graphic", "rims", "front", "rear", "roof", "skirts", "lamps", "under", "strips", "exhaust", "slogan", "horn"]

var said: Variant = null     # the line about fans for the end of a trip
var _of := {}


func count(uid: int) -> int:
	return _of.get(uid, 0)


static func level(n: int) -> int:
	var l := 0
	while l + 1 < LEVELS.size() and n >= LEVELS[l + 1][0]:
		l += 1
	return l


func waiting(uid: int) -> int:
	return LEVELS[level(count(uid))][2]


func makes_way(uid: int) -> bool:
	return level(count(uid)) >= MAKES_WAY


## 1 for a car as it came, up to 2 for one with everything on.
static func style(fit: Dictionary) -> float:
	var n := 0
	for slot: String in LOOKS:
		if fit.has(slot) and fit[slot] != Workshop.first(slot) and not Workshop.PACKS.has("%s:%s" % [slot, fit[slot]]):
			n += 1
	return 1.0 + minf(n / 10.0, 1.0)


func add(uid: int, by: int) -> void:
	_of[uid] = clampi(count(uid) + by, 0, MOST)


## What a trip does to the crowd: a good ride in a handsome car spreads the word, a bad one empties the phone.
func after_trip(uid: int, fit: Dictionary, r: Dictionary, stars := 0) -> int:
	var before := count(uid)
	var rode := int(r.get("carried", 0))
	var good: float = clampf((r.comfort - 55.0) / 45.0, -1.0, 1.0)
	var by := 0
	if good >= 0.0:
		by = roundi(rode * good * (style(fit) + stars * 0.2) * 0.8 + r.get("stages_on_time", 0) * 1.0)
	else:
		by = roundi(before * 0.12 * good)
	by -= roundi(before * 0.03 * r.get("offences", []).size())
	by += int(r.get("hoots", 0))
	add(uid, by)
	var now := count(uid)
	by = now - before
	said = ["Fans of your matatu", "%s%d, now %s" % ["+" if by >= 0 else "", by, Career.cash(now)]]
	if level(now) > level(before):
		said = "Your matatu is now: %s! %s" % [LEVELS[level(now)][1].to_lower(), "More people will wait for it." if level(now) != MAKES_WAY else "Hoot, and drivers ahead let you pass."]
	return by


func forget(uid: int) -> void:
	_of.erase(uid)


func save() -> Dictionary:
	var out := {}
	for uid: int in _of:
		out[str(uid)] = _of[uid]
	return out


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_of.clear()
	if data is Dictionary:
		for car in cars:
			var n: Variant = data.get(str(car.uid))
			if n is float or n is int:
				_of[car.uid] = clampi(int(n), 0, MOST)
