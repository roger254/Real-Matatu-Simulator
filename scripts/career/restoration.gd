class_name Restoration
extends RefCounted
## Hidden cars are found broken. Each one misses parts, and every part lies beside a different stage somewhere in the country.
## Once all are found the car runs again. Rules only: PartHunt puts the parts by the road.

## car -> [[part, route, stage from town, evening, who has it]]
const PARTS := {
	"sungura": [["Carburettor", "kasarani", 2, false, "A jua kali mechanic at Allsops uses one as a paperweight."], ["Fan belt", "kasarani", 3, true, "A hardware stall at Roysambu never throws anything away."]],
	"shamba": [["Radiator", "kasarani", 3, false, "Someone at Roysambu keeps chickens behind one."], ["Tailgate", "kasarani", 2, true, "It is a bench at Allsops now."], ["Starter motor", "kasarani", 1, false, "Ask by the stage at Pangani."]],
	"mzee": [["Grille", "kasarani", 1, true, "It hangs on a wall at Pangani."], ["Clutch", "rongai", 1, false, "A taxi man at Nyayo has a spare."], ["Hubcaps", "kasarani", 2, false, "All four of them, at Allsops, holding up a kiosk."]],
	"kifaru": [["Drive shaft", "rongai", 3, false, "The mechanics at Bomas pulled one out of a river."], ["Spare wheel", "rongai", 2, true, "It is a flower bed at Langata."], ["Winch", "limuru", 2, false, "Kangemi. It lifts sacks of cabbage."]],
	"umeme": [["Turbo", "limuru", 1, false, "Westlands. The seller says he found it."], ["Gearbox", "rongai", 3, true, "At Bomas, under a tarpaulin."], ["Rear wing", "limuru", 3, true, "It is a bench in Kikuyu."], ["Ignition key", "kasarani", 1, true, "The man who left in a hurry dropped it at Pangani."]],
	"dhahabu": [["Gold rims", "kasarani", 3, false, "Roysambu. They have been polished every day."], ["Sound system", "rongai", 1, true, "A barber at Nyayo plays rhumba on it."], ["Crown", "limuru", 3, false, "The badge from its nose, in a shop in Kikuyu."], ["Engine", "magadi", 1, false, "DJ Fundi hid it with a cousin in Kiserian."]],
}
const ORDER_SHARE := 0.14    # of the car's price, to have Otis find a part for you
const WORTH := 0.5           # what an unfinished car sells for

var _missing := {}           # car uid -> [names still missing]
var _free: Array = []        # cars found before there was anything to restore


func begin(car: Dictionary) -> void:
	if PARTS.has(car.id) and not car.id in _free:
		_missing[car.uid] = PARTS[car.id].map(func(p: Array) -> String: return p[0])


func whole(uid: int) -> bool:
	return not _missing.has(uid)


func missing(uid: int) -> Array:
	return _missing.get(uid, [])


func share(uid: int) -> float:
	return 1.0 if whole(uid) else WORTH


static func order_cost(id: String) -> int:
	return int(CarData.CARS[id].price * ORDER_SHARE / 100.0) * 100


## The parts to be found on this road now: [car uid, part, stage counted from town].
func on_road(c: Career, road: String, evening: bool) -> Array:
	var out: Array = []
	for car in c.cars:
		for p: Array in PARTS.get(car.id, []):
			if road_of(p) == road and p[3] == evening and p[0] in missing(car.uid):
				out.append([car.uid, p[0], p[2]])
	return out


## Fits a part. Returns what there is to say.
func fit(c: Career, uid: int, part: String) -> String:
	var car := c.car_by(uid)
	if car.is_empty() or not part in missing(uid):
		return ""
	_missing[uid].erase(part)
	if not _missing[uid].is_empty():
		var n: int = _missing[uid].size()
		return "%s for %s! %d more %s to find." % [part, c.title(car), n, "part" if n == 1 else "parts"]
	_missing.erase(uid)
	car.wear = 5.0
	c.logbook.note(uid, "great", "Restored, and it started at the first try")
	return "%s for %s! It runs again, like the day it was new." % [part, c.title(car)]


## The parts are listed for Nairobi. In another city they lie along that city's roads, in the same order.
static func road_of(p: Array) -> String:
	if Route.ALL.has(p[1]):
		return p[1]
	return Route.ALL.keys()[mini(Route.NAIROBI.keys().find(p[1]), Route.ALL.size() - 1)]


static func who_has(p: Array) -> String:
	return p[4] if Route.ALL.has(p[1]) else "Somebody near the stage at %s has one." % Route.ALL[road_of(p)].names[p[2]]


static func where(p: Array) -> String:
	return "%s road, %s" % [Route.ALL[road_of(p)].name, "on the way back to town" if p[3] else "on the way out"]


func forget(uid: int) -> void:
	_missing.erase(uid)


func save() -> Dictionary:
	var out := {}
	for uid: int in _missing:
		out[str(uid)] = _missing[uid]
	return {"missing": out, "free": _free}


## Cars that waited at Otis's place before this was in the game stay complete.
func restore(data: Variant, cars: Array[Dictionary], held: Array) -> void:
	_missing.clear()
	_free = []
	if not data is Dictionary:
		_free = held.duplicate()
		return
	if data.get("free") is Array:
		_free = data.free.filter(func(id: Variant) -> bool: return PARTS.has(id))
	if not data.get("missing") is Dictionary:
		return
	for car in cars:
		var d: Variant = data.missing.get(str(car.uid))
		if d is Array and PARTS.has(car.id):
			var left: Array = PARTS[car.id].map(func(p: Array) -> String: return p[0]).filter(func(n: String) -> bool: return n in d)
			if not left.is_empty():
				_missing[car.uid] = left


## The list of parts on the car's card in the garage.
func show(ui: CareerUi, v: Node, car: Dictionary) -> void:
	var c := ui.career
	var price := order_cost(car.id)
	CareerUi.text(v, "It doesn't run yet. Stop beside each part to pick it up, or pay Otis to find it.", 20, CareerUi.SOFT, true)
	for p: Array in PARTS[car.id]:
		if not p[0] in missing(car.uid):
			CareerUi.text(v, "%s: fitted" % p[0], 21, CareerUi.GOOD)
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(words)
		CareerUi.text(words, p[0], 22, Color.WHITE)
		CareerUi.text(words, "%s %s." % [who_has(p), where(p)], 19, CareerUi.SOFT, true)
		CareerUi.button(h, CareerUi.ksh(price), func() -> void: c.order_part(car.uid, p[0]), false, 20).disabled = c.money < price
