class_name UsedYard
extends RefCounted
## The used-vehicle yard. Cheaper matatus with a past, and some hide a fault. The seller has only so much patience,
## and every check and every offer uses some of it. Rules only: YardUi shows it.

const SIZE := 3              # cars standing in the yard
const STAY := 3              # trips until other cars stand there
const PATIENCE := 4
const SHOWS := 2             # trips until a fault you missed shows itself
const FAULTY := 0.6          # share of the cars that hide something
const TRUE_WORTH := 0.82     # what a car with a fault sells for, compared to a sound one

## fault -> [name, which check finds it, what the check tells, repair, as share of the new price, what it does to the car]
const FAULTS := {
	"engine": ["Blown head gasket", "listen", "Tok, tok, tok under the hum, and white smoke when it revs.", 0.16, {"accel": -0.18, "top": -0.10, "fuel": 0.12}],
	"gears": ["Worn gearbox", "listen", "A long whine, then a clunk when it goes into second.", 0.13, {"accel": -0.14, "comfort": -0.08}],
	"frame": ["Rusty frame", "under", "Fresh black paint on the frame. A coin goes straight through it.", 0.18, {"comfort": -0.15, "grip": -0.10}],
	"brakes": ["Leaking brake pipe", "under", "Something wet runs down behind the back wheel. It isn't water.", 0.09, {"brake": -0.22}],
	"debt": ["An old debt on it", "papers", "A lender's stamp on page two. Somebody still owes money on this car.", 0.14, {}],
}
## check -> [button, what it says on a sound car]
const CHECKS := {
	"listen": ["Listen to the engine", "An even hum. It hardly shakes the mirror."],
	"under": ["Look under it", "Dry and dusty, and no rust worth talking about."],
	"papers": ["Read the logbook", "Every stamp is there, and the names match."],
}
const SELLERS := ["Mzee Kamau", "Madam Achieng", "Bonny wa Magari", "Shiru", "Uncle Musa", "Kiprono"]
const PAST := ["A SACCO in Nakuru", "A school in Thika", "A church choir", "Two brothers from Machakos", "A wedding hire company", "A man who only drove on Sundays", "A football team"]

var offers: Array[Dictionary] = []   # {id, seller, owners, km, wear, fault, price, patience, seen: checks done}
var left := 0                        # trips until the yard changes
var _faults := {}                    # car uid -> {fault, known, left}


## Fills the yard when it is empty or the cars in it have been there long enough.
func stock(c: Career) -> void:
	if not offers.is_empty() or left > 0:
		return
	left = STAY
	var ids: Array = CarData.CARS.keys().filter(func(id: String) -> bool: return not CarData.CARS[id].hidden)
	for i in SIZE:
		var past := PAST.duplicate()
		var owners: Array = []
		for j in c.rng.randi_range(1, 3):
			owners.append(past.pop_at(c.rng.randi() % past.size()))
		var o := {"id": ids[0] if i == 0 else ids[c.rng.randi() % ids.size()], "seller": SELLERS[(c.trips + i) % SELLERS.size()], "owners": owners,
			"km": 900.0 * owners.size() + c.rng.randi_range(4, 30) * 100.0, "wear": float(c.rng.randi_range(20, 65)), "patience": PATIENCE, "seen": [],
			"fault": FAULTS.keys()[c.rng.randi() % FAULTS.size()] if c.rng.randf() < FAULTY else ""}
		# The price says nothing about the fault: that is for you to find.
		o.price = _round(c.price(o.id) * (0.86 - o.wear * 0.003 - o.km * 0.00002) * c.rng.randf_range(0.92, 1.08))
		offers.append(o)


static func _round(n: float) -> int:
	return maxi(100, int(n / 100.0) * 100)


## True when a check has shown what is wrong with this car.
static func found(o: Dictionary) -> bool:
	return o.fault != "" and FAULTS[o.fault][1] in o.seen


static func fix_cost(id: String, fault: String) -> int:
	return _round(CarData.CARS[id].price * FAULTS[fault][3])


## Does a check. Returns what you hear, see or read.
func check(o: Dictionary, how: String) -> String:
	if o.patience <= 0 or how in o.seen:
		return ""
	o.patience -= 1
	o.seen.append(how)
	return finding(o, how)


static func finding(o: Dictionary, how: String) -> String:
	return FAULTS[o.fault][2] if o.fault != "" and FAULTS[o.fault][1] == how else CHECKS[how][1]


## Asks for a better price. A fault you can point at always helps; without one it depends on your name and luck.
func bargain(c: Career, o: Dictionary) -> String:
	if o.patience <= 0:
		return ""
	if found(o) and not o.get("used", false):
		o.used = true
		o.patience -= 1
		o.price = _round(o.price - fix_cost(o.id, o.fault) * 1.2)
		return "\"Eish, you found it. Fine, take it for less.\""
	if c.rng.randf() < 0.45 + clampf(c.standing.rep, 0.0, 100.0) * 0.004:
		o.patience -= 1
		o.price = _round(o.price * 0.94)
		return "\"Only because it's you.\""
	o.patience = maxi(0, o.patience - 2)
	return "\"My friend, I have children to feed.\""


## The car has been paid for and stands in your garage.
func bought(o: Dictionary, uid: int) -> void:
	offers.erase(o)
	if o.fault != "":
		_faults[uid] = {"fault": o.fault, "known": found(o), "left": SHOWS}


## The fault you know of, or "".
func fault(uid: int) -> String:
	return _faults[uid].fault if _faults.has(uid) and _faults[uid].known else ""


## A fault does its harm whether you know of it or not.
func harm(uid: int, effects: Dictionary) -> Dictionary:
	if not _faults.has(uid):
		return effects
	var out := effects.duplicate()
	var bad: Dictionary = FAULTS[_faults[uid].fault][4]
	for k: String in bad:
		out[k] = out.get(k, 0.0) + bad[k]
	return out


func share(uid: int) -> float:
	return TRUE_WORTH if _faults.has(uid) else 1.0


func after_trip(c: Career) -> Array[String]:
	var out: Array[String] = []
	left = maxi(0, left - 1)
	if left == 0:
		offers.clear()
	var car := c.active_car()
	if not car.is_empty() and _faults.has(car.uid) and not _faults[car.uid].known:
		var f: Dictionary = _faults[car.uid]
		f.left -= 1
		if f.left <= 0:
			f.known = true
			out.append("%s hid something from you: %s. The garage can put it right for KSh %s." % [c.title(car), FAULTS[f.fault][0].to_lower(), Career.cash(fix_cost(car.id, f.fault))])
			c.logbook.note(car.uid, "scars", "%s, and the seller said nothing" % FAULTS[f.fault][0])
	return out


func forget(uid: int) -> void:
	_faults.erase(uid)


func save() -> Dictionary:
	var out := {}
	for uid: int in _faults:
		out[str(uid)] = _faults[uid]
	return {"offers": offers, "left": left, "faults": out}


static func _number(v: Variant, low: float, high: float) -> float:
	return clampf(v, low, high) if v is float or v is int else low


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	offers.clear()
	_faults.clear()
	left = 0
	if not data is Dictionary:
		return
	for d: Variant in data.get("offers") if data.get("offers") is Array else []:
		if not d is Dictionary or not CarData.CARS.has(d.get("id")) or CarData.CARS[d.id].hidden or not (d.get("fault") in FAULTS or d.get("fault") == "") or not d.get("price") is float:
			continue
		var list := func(key: String) -> Array: return d.get(key) if d.get(key) is Array else []
		offers.append({"id": d.id, "seller": str(d.get("seller", SELLERS[0])), "owners": list.call("owners").map(func(o: Variant) -> String: return str(o)), "km": _number(d.get("km"), 0.0, 99999.0),
			"wear": _number(d.get("wear"), 0.0, 100.0), "fault": d.fault, "price": int(_number(d.price, 100.0, 9999999.0)), "patience": int(_number(d.get("patience"), 0.0, PATIENCE)),
			"seen": list.call("seen").filter(func(k: Variant) -> bool: return CHECKS.has(k)), "used": d.get("used") == true})
	left = int(_number(data.get("left"), 0.0, STAY))
	if not data.get("faults") is Dictionary:
		return
	for car in cars:
		var f: Variant = data.faults.get(str(car.uid))
		if f is Dictionary and f.get("fault") in FAULTS:
			_faults[car.uid] = {"fault": f.fault, "known": f.get("known") == true, "left": int(_number(f.get("left"), 1.0, SHOWS))}
