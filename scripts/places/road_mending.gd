class_name RoadMending
extends Place
## Potholes can be repaired for good, one stretch between two stages at a time. Report a hole you hit
## and the county adds a little; the rest comes from a harambee.

const PER_HOLE := 250
const REPORT := 150
const GIFT := 500
const ASK_TIME := 7.0

var paid := {}               # route -> {stretch: money collected}
var _holes := {}             # route -> holes in each stretch, both ways together
var _asking := 0.0
var _stretch := -1
var _reported := {}


func restore(data: Variant) -> void:
	if not data is Dictionary:
		return
	for id: Variant in data:
		if Route.ALL.has(id) and data[id] is Dictionary:
			paid[id] = {}
			for i: Variant in data[id]:
				if int(i) >= 0 and int(i) < Route.ALL[id].stages.size() - 1:
					paid[id][int(i)] = maxi(0, number(data[id][i]))


func save() -> Variant:
	return paid


## Counts the holes of every road once. Route.new() overwrites the road being driven, so this runs before the first trip.
func setup() -> void:
	Route.MENDED.clear()
	for id: String in Route.ALL:
		var n := []
		n.resize(Route.ALL[id].stages.size() - 1)
		n.fill(0)
		for back: bool in [false, true]:
			var r := Route.new(back, id)
			for h in Route.POTHOLES:
				n[r.stretch_of(h.x)] += 1
		_holes[id] = n
	_tell()
	hub.main.player.bumped.connect(_hit)


func holes(id: String, stretch: int) -> int:
	return _holes[id][stretch]


func cost(id: String, stretch: int) -> int:
	return holes(id, stretch) * PER_HOLE


func collected(id: String, stretch: int) -> int:
	return paid.get(id, {}).get(stretch, 0)


func mended(id: String, stretch: int) -> bool:
	return collected(id, stretch) >= cost(id, stretch)


func _tell() -> void:
	Route.MENDED.clear()
	for id: String in paid:
		Route.MENDED[id] = paid[id].keys().filter(func(i: int) -> bool: return mended(id, i))


## True when this finished the job.
func add(id: String, stretch: int, money: int) -> bool:
	if mended(id, stretch):
		return false
	if not paid.has(id):
		paid[id] = {}
	paid[id][stretch] = mini(collected(id, stretch) + money, cost(id, stretch))
	var done := mended(id, stretch)
	if done:
		var names: Array = Route.ALL[id].names
		_tell()
		hub.career.standing._move(2)
		hub.career.news.append("The road between %s and %s is mended for good. People know who started it: %s." % [names[stretch], names[stretch + 1], hub.career.story.boost.add(Boost.ROAD)])
	hub.save()
	return done


func give(id: String, stretch: int) -> void:
	var n := mini(GIFT, cost(id, stretch) - collected(id, stretch))
	if n > 0 and hub.career._spend(n):
		add(id, stretch, n)


func begin(fresh: bool) -> void:
	_asking = 0.0
	if fresh:
		_reported.clear()


func _hit(_power: float, why: String) -> void:
	var r: Route = hub.main.route
	if not hub.playing or not why.begins_with("Pothole") or Route.on_detour(hub.main.player.s):
		return
	_stretch = r.stretch_of(hub.main.player.s)
	if not _reported.has(_stretch) and not mended(r.id, _stretch):
		_asking = ASK_TIME


func step(dt: float) -> void:
	_asking = maxf(0.0, _asking - dt)


func offer() -> Dictionary:
	if _asking <= 0.0:
		return {}
	return {"text": "Report that pothole to the county?", "buttons": ["Report it"], "act": func(_i: int) -> void:
		_asking = 0.0
		_reported[_stretch] = true
		if not add(hub.main.route.id, _stretch, REPORT):
			hub.say("Reported. The county adds KSh %d to the repair" % REPORT)}
