class_name FleetBoard
extends RefCounted
## The morning board: where each crew drives today. Three people say what they heard about the roads,
## some more reliable than others. The evening shows the truth and how well the player read the day.

const VEHICLES := 3          # matatus before the board is worth having
const CROWD := 0.25          # more or less money on a busy or quiet road
const BIG := 20              # seats from which a vehicle gains and loses half as much again
const WET := 0.8             # what a crew still earns on wet dirt, unless the driver is careful
const FAR := 0.2             # longer roads bring in just enough to pay for their fuel, so the crowds decide
const CLOSE := 0.97          # near enough to the best road to count as right
const RIGHT := 60            # paid for every vehicle sent to its best road
const PERFECT := 200         # and for sending them all there
# who -> how often they are right
const SOURCES := {"Otis": 0.95, "Town FM": 0.75, "Kevo": 0.45}
const SAID := {
	1: ["%s will be packed today.", "Send your people to %s. They are queueing already."],
	0: ["Nothing special on the road to %s.", "%s? A day like any other."],
	-1: ["%s is asleep today. The stages are empty.", "I passed %s. You could hear the birds."],
}
const WHY := {"kasarani": "There was a match at the stadium.", "rongai": "It was market day.", "limuru": "The tea pickers had been paid.", "magadi": "There was a wedding by the lake."}

var roads := {}              # car uid -> route
var crowd := {}              # route -> -1 quiet, 0 ordinary, 1 busy
var heard: Array[Dictionary] = []   # {who, route, level}
var wet := false
var score := {}              # who -> [times right, times asked]
var last := {}               # yesterday: {right, of, pay, lines}
var perfect := 0             # days read without a mistake
var _day := -1
var _rng := RandomNumberGenerator.new()


static func open_roads(c: Career) -> Array:
	return Route.ALL.keys().filter(c.route_open)


## A choice needs vehicles to send and more than one road to send them on.
static func open(c: Career) -> bool:
	return c.is_owner() and c.cars.filter(c.can_work).size() >= VEHICLES and open_roads(c).size() > 1


func road_of(c: Career, car: Dictionary) -> String:
	var id: String = roads.get(int(car.uid), Route.FIRST)
	return id if open(c) and c.route_open(id) else Route.FIRST


## Vehicles with a driver, apart from the player's own.
static func working(c: Career) -> Array[Dictionary]:
	return c.cars.filter(func(car: Dictionary) -> bool: return car.uid != c.active and c.can_work(car) and not c.crew(car.uid, "driver").is_empty())


func send(c: Career, uid: int, road: String) -> void:
	if c.route_open(road):
		roads[uid] = road
		c._done()


static func dirt(road: String) -> bool:
	return Route.ALL[road].layout.any(func(t: String) -> bool: return t.begins_with("dry"))


## What a crew's fares are multiplied by on a road today.
func factor(c: Career, car: Dictionary, driver: Dictionary, road: String) -> float:
	var f: float = 1.0 + (float(Route.ALL[road].fuel) - 1.0) * FAR
	if open(c):
		f *= 1.0 + crowd.get(road, 0) * CROWD * (1.5 if c.info(car).seats >= BIG else 1.0)
		if wet and dirt(road) and driver.habit != "careful":
			f *= WET
	return f


func fuel(c: Career, car: Dictionary, road: String) -> int:
	return int(c.fuel_cost(car) * float(Route.ALL[road].fuel) * Estate.fuel(c))


func _worth(c: Career, car: Dictionary, road: String) -> float:
	return 1500.0 * c.info(car).seats / 14.0 * factor(c, car, c.crew(car.uid, "driver"), road) - fuel(c, car, road)


func best(c: Career, car: Dictionary) -> String:
	var out := Route.FIRST
	for id: String in open_roads(c):
		if _worth(c, car, id) > _worth(c, car, out):
			out = id
	return out


## Called after every round of work. When a new day has begun, the old one is settled and the board is wiped.
func after_round(c: Career) -> void:
	if not open(c):
		_day = -1
		return
	if _day == c.standing.days:
		return
	if _day >= 0:
		_settle(c)
	_day = c.standing.days
	_new_day(c)


func _settle(c: Career) -> void:
	var fleet := working(c)
	var right := 0
	var lines: Array[String] = []
	for car in fleet:
		var there := road_of(c, car)
		var top := best(c, car)
		if _worth(c, car, there) >= _worth(c, car, top) * CLOSE:
			right += 1
		else:
			lines.append("%s: %s was better than %s." % [c.title(car), Route.ALL[top].name, Route.ALL[there].name])
	for id: String in crowd:
		if crowd[id] == 1:
			lines.append("%s was packed. %s" % [Route.ALL[id].name, WHY.get(id, "Many people were travelling.")])
	for h in heard:
		var s: Array = score.get_or_add(h.who, [0, 0])
		s[0] += int(crowd.get(h.route, 0) == h.level)
		s[1] += 1
	if fleet.is_empty():
		last = {}
		return
	var all := right == fleet.size() and right > 1
	perfect += int(all)
	last = {"right": right, "of": fleet.size(), "pay": right * RIGHT + (PERFECT if all else 0), "lines": lines}
	c.waiting_money += int(last.pay)


## One road is packed, another is asleep, and the rest are ordinary.
func _new_day(c: Career) -> void:
	var open_now := open_roads(c)
	crowd.clear()
	for id: String in open_now:
		crowd[id] = 0
	var left := open_now.duplicate()
	crowd[left.pop_at(_rng.randi() % left.size())] = 1
	crowd[left.pop_at(_rng.randi() % left.size())] = -1
	wet = Weather.rolls_rain(c.trips, c.shifts)
	heard.clear()
	left = open_now.duplicate()
	for who: String in SOURCES:
		if left.is_empty():
			left = open_now.duplicate()
		var id: String = left.pop_at(_rng.randi() % left.size())
		var level: int = crowd[id]
		if _rng.randf() > SOURCES[who]:
			level = [-1, 0, 1].filter(func(n: int) -> bool: return n != crowd[id])[_rng.randi() % 2]
		heard.append({"who": who, "route": id, "level": level})


static func words(h: Dictionary) -> String:
	var list: Array = SAID[h.level]
	return list[hash(h.who + h.route) % 2] % Route.ALL[h.route].name


func save() -> Dictionary:
	var out := {}
	for uid: int in roads:
		out[str(uid)] = roads[uid]
	return {"roads": out, "crowd": crowd, "heard": heard, "wet": wet, "score": score, "last": last, "perfect": perfect, "day": _day}


func restore(data: Variant) -> void:
	var d: Dictionary = data if data is Dictionary else {}
	roads.clear()
	crowd.clear()
	heard.clear()
	score.clear()
	last = {}
	_day = Story.number(d, "day", -1, -1)
	perfect = Story.number(d, "perfect", 0)
	wet = Story.flag(d, "wet")
	for uid: String in _part(d, "roads"):
		if Route.ALL.has(d.roads[uid]):
			roads[int(uid)] = d.roads[uid]
	for id: String in _part(d, "crowd"):
		if Route.ALL.has(id):
			crowd[id] = Story.number(d.crowd, id, 0, -1, 1)
	if d.get("heard") is Array:
		for h: Variant in d.heard:
			if h is Dictionary and SOURCES.has(h.get("who")) and Route.ALL.has(h.get("route")):
				heard.append({"who": h.who, "route": h.route, "level": Story.number(h, "level", 0, -1, 1)})
	for who: String in SOURCES:
		var s: Variant = _part(d, "score").get(who)
		if s is Array and s.size() == 2 and s[0] is float and s[1] is float:
			score[who] = [int(s[0]), int(s[1])]
	var was := _part(d, "last")
	if was.get("lines") is Array:
		last = {"right": Story.number(was, "right", 0), "of": Story.number(was, "of", 1), "pay": Story.number(was, "pay", 0, 0, 100000), "lines": was.lines.filter(func(l: Variant) -> bool: return l is String)}


static func _part(d: Dictionary, key: String) -> Dictionary:
	return d[key] if d.get(key) is Dictionary else {}
