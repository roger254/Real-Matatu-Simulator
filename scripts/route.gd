class_name Route
extends RefCounted
## The road centre line. Positions are (s, d): metres along the road, metres right of centre.
## Kenya drives on the left, so the player's lanes have negative d.
## The values in capitals below belong to the route being driven; Route.new() fills them in from ALL.

const STEP := 4.0
const LANE_OUTER := -6.2
const LANE_INNER := -2.9
const ROAD_HALF := 8.2
const BAY_D := -10.1
const BAY_HALF_LEN := 17.0
const CROSSING := 9.0         # metres between the two stop lines of a pedestrian crossing
const START := -30.0          # where the first stretch of street begins
const TILE := 190.0
const BACK_HALF := 5.4        # half the width of a back road

const NAIROBI := {
	"kasarani": {
		"name": "Kasarani", "about": "Thika Road. Wide, quick and busy at every stage.",
		"length": 2300.0, "fare": [30, 20], "fuel": 1.0,
		"stages": [60.0, 560.0, 1090.0, 1640.0, 2210.0],
		"names": ["City Centre", "Pangani", "Allsops", "Roysambu", "Kasarani"],
		"bumps": [480.0, 1010.0, 1560.0, 2110.0], "lights": [200.0, 800.0, 2060.0], "highway": [880.0, 1960.0],
		"police": 1330.0, "bridges": [300.0, 1240.0, 1860.0],
		# Town to estate. "~" turns a stretch round, so each one gives two different views.
		"layout": ["city_a", "city_b", "city_a~", "city_b~", "town_a", "town_b", "town_a~", "town_b~", "estate_a", "estate_b", "estate_a~", "estate_b", "estate_a"],
		"mirror": 0.0, "potholes": 7,
		# Back roads: after which stage you can turn off, what it is called, and how many stretches it has.
		"back": {1: ["Juja Road", 2], 2: ["Baba Dogo Road", 3]}, "road": "Thika Road", "bearing": 40.0,
	},
	"rongai": {
		"name": "Rongai", "level": 4, "about": "Langata Road and Magadi Road. Hills, speed bumps and the national park. Fares are higher, and so is the fuel.",
		"length": 2630.0, "fare": [40, 27], "fuel": 1.3,
		"stages": [60.0, 600.0, 1060.0, 1640.0, 2540.0],
		"names": ["City Centre", "Nyayo", "Langata", "Bomas", "Rongai"],
		"bumps": [440.0, 760.0, 960.0, 1990.0, 2130.0, 2390.0], "lights": [230.0, 850.0, 2270.0], "highway": [1120.0, 1880.0],
		"police": 1450.0, "bridges": [500.0, 1160.0],
		"layout": ["city_b", "city_a~", "town_b~", "town_a", "estate_b~", "estate_a", "park_a", "park_b", "park_a", "park_b", "rongai_a", "rongai_b", "rongai_a~", "rongai_b~", "rongai_a"],
		# The way back is the same road seen from the other end: s becomes mirror - s, and "past" is what lies beyond the first stage.
		"mirror": 2600.0, "past": "city_a", "potholes": 22,
		"back": {0: ["Lusaka Road", 3], 1: ["Mbagathi Way", 2]}, "road": "Langata Road", "bearing": 215.0,
		# [s, value] pairs, joined smoothly.
		"height": [[330.0, 0.0], [540.0, -6.0], [670.0, -6.0], [900.0, 3.0], [1120.0, 3.0], [1330.0, 15.0], [1420.0, 15.0], [1580.0, 6.0], [1700.0, 6.0], [1880.0, -5.0], [1960.0, -5.0], [2230.0, 6.0], [2420.0, 6.0], [2500.0, 8.0]],
		"heading": [[100.0, 0.0], [330.0, 0.38], [480.0, 0.38], [760.0, -0.2], [900.0, -0.2], [1100.0, 0.1], [1650.0, -0.2], [1700.0, -0.2], [1880.0, 0.42], [2060.0, 0.05], [2200.0, 0.05], [2460.0, -0.3]],
	},
	"limuru": {
		"name": "Limuru", "level": 6, "about": "Waiyaki Way into the green highlands. A long climb past tea fields, with a fast stretch near the top.",
		"length": 2440.0, "fare": [45, 30], "fuel": 1.5,
		"stages": [60.0, 470.0, 860.0, 1390.0, 2350.0],
		"names": ["City Centre", "Westlands", "Kangemi", "Kikuyu", "Limuru"],
		"bumps": [410.0, 780.0, 1020.0, 1310.0, 2270.0], "lights": [220.0, 650.0], "highway": [1500.0, 2210.0],
		"police": 1960.0, "bridges": [570.0, 1130.0],
		"layout": ["city_a", "city_b~", "town_a", "town_b", "estate_a", "town_a~", "estate_b", "rongai_a", "tea_a", "tea_b", "tea_a~", "tea_b", "rongai_b", "tea_b"],
		"mirror": 2410.0, "past": "city_a~", "potholes": 14,
		"back": {1: ["Lower Kabete Road", 2]}, "road": "Waiyaki Way", "bearing": 300.0,
		"height": [[520.0, 0.0], [780.0, 9.0], [900.0, 9.0], [1130.0, 17.0], [1420.0, 17.0], [1660.0, 30.0], [1800.0, 27.0], [2060.0, 41.0], [2200.0, 41.0]],
		"heading": [[100.0, 0.0], [330.0, -0.35], [480.0, -0.35], [800.0, 0.12], [900.0, 0.12], [1200.0, -0.2], [1420.0, -0.2], [1660.0, 0.3], [1860.0, -0.18], [2060.0, 0.25], [2280.0, 0.0]],
	},
	"magadi": {
		"name": "Magadi", "level": 8, "about": "From Rongai down into the dry Rift Valley. Most of it is dirt: slippery, slow and full of holes. The best fares of all.",
		"length": 2630.0, "fare": [60, 45], "fuel": 1.7,
		"stages": [60.0, 440.0, 1200.0, 1770.0, 2540.0],
		"names": ["Rongai", "Kiserian", "Corner Baridi", "Olepolos", "Magadi"],
		"bumps": [170.0, 510.0, 1130.0, 1850.0, 2465.0], "lights": [270.0], "highway": [0.0, 1.0],
		"police": 1275.0, "bridges": [],
		"layout": ["rongai_a", "rongai_b", "rongai_a~", "dry_a", "dry_b", "dry_a~", "rongai_b~", "dry_b~", "dry_a", "rongai_a", "dry_b", "dry_a~", "dry_b~", "rongai_b", "dry_a"],
		"mirror": 2600.0, "past": "rongai_b", "potholes": 38,
		"back": {}, "road": "Magadi Road", "bearing": 220.0,
		"height": [[480.0, 0.0], [660.0, -8.0], [740.0, -8.0], [1040.0, 8.0], [1290.0, 8.0], [1480.0, -3.0], [1560.0, -3.0], [1690.0, -8.0], [1860.0, -8.0], [2080.0, -20.0], [2170.0, -18.0], [2440.0, -31.0]],
		"heading": [[100.0, 0.0], [300.0, 0.2], [480.0, 0.2], [700.0, -0.4], [860.0, 0.2], [1080.0, -0.1], [1290.0, -0.1], [1470.0, 0.35], [1680.0, -0.1], [1860.0, -0.1], [2040.0, -0.5], [2230.0, 0.1], [2420.0, -0.15]],
	},
}

## Other cities borrow the shape of a road from "like" and change what is listed. Their streets use the same stretches.
const MOMBASA := {
	"mtwapa": {"like": "rongai", "turned": true,
		"name": "Mtwapa", "level": 1, "about": "Malindi Road along the coast. Flat, warm and full of people going to the beach.",
		"fare": [30, 20], "fuel": 1.0, "potholes": 10, "road": "Malindi Road", "bearing": 30.0,
		"names": ["Mombasa Town", "Kongowea", "Bombolulu", "Bamburi", "Mtwapa"],
		"layout": ["city_a", "city_b~", "town_a", "coast_a", "estate_a", "coast_a~", "sea_a", "sea_a", "coast_a", "estate_b~", "sea_a", "sea_a", "rongai_a~", "coast_a~", "rongai_a"],
		"bridges": [500.0], "past": "city_b", "back": {0: ["Nyali Road", 3], 1: ["Links Road", 2]}, "height": [[0.0, 0.0], [1.0, 0.0]],
	},
	"mariakani": {"like": "limuru", "turned": true,
		"name": "Mariakani", "level": 4, "about": "The highway inland from the port. It climbs from the island, and the lorries climb with you.",
		"fare": [40, 27], "fuel": 1.3, "potholes": 18, "road": "Mombasa Road", "bearing": 300.0,
		"names": ["Mombasa Town", "Changamwe", "Miritini", "Mazeras", "Mariakani"],
		"layout": ["city_b", "coast_a", "town_b", "town_a~", "estate_b", "rongai_b", "rongai_a", "estate_a~", "coast_a~", "estate_a", "rongai_b~", "estate_b", "rongai_a~", "rongai_b"],
		"past": "city_a", "back": {1: ["Port Reitz Road", 2]},
	},
	"ukunda": {"like": "magadi", "turned": true,
		"name": "Ukunda", "level": 6, "about": "From the Likoni ferry to the south coast beaches. Visitors pay well and hate being late.",
		"fare": [50, 35], "fuel": 1.5, "potholes": 20, "road": "Ukunda Road", "bearing": 205.0,
		"names": ["Likoni", "Shelly Beach", "Ngombeni", "Tiwi", "Ukunda"],
		"layout": ["rongai_b", "coast_a", "town_b~", "estate_a", "sea_a~", "estate_a~", "coast_a~", "sea_a~", "sea_a~", "rongai_a", "estate_b", "sea_a~", "sea_a~", "coast_a", "rongai_a~"],
		"past": "rongai_a", "back": {}, "height": [[0.0, 0.0], [1.0, 0.0]],
	},
}
const KISUMU := {
	"maseno": {"like": "limuru", "turned": true,
		"name": "Maseno", "level": 1, "about": "Busia Road from the lake up to the university. Students, traders and a gentle climb.",
		"fare": [30, 20], "fuel": 1.0, "potholes": 9, "road": "Busia Road", "bearing": 290.0,
		"names": ["Kisumu Town", "Otonglo", "Kisian", "Lela", "Maseno"],
		"layout": ["city_b", "town_a", "town_b~", "estate_a", "town_b", "lake_a~", "lake_a~", "estate_a~", "estate_b", "estate_a", "estate_b~", "estate_a~", "rongai_b", "rongai_a~"],
		"past": "city_a", "back": {1: ["Riat Hills Road", 2]}, "bridges": [570.0],
		# Level beside the lake, then up into the hills.
		"height": [[1310.0, 0.0], [1540.0, 9.0], [1660.0, 14.0], [1800.0, 12.0], [2060.0, 24.0], [2200.0, 24.0]],
	},
	"awasi": {"like": "rongai", "turned": true,
		"name": "Awasi", "level": 4, "about": "Nairobi Road across the Kano plains. Flat rice country, long straights and market towns.",
		"fare": [40, 27], "fuel": 1.3, "potholes": 20, "road": "Nairobi Road", "bearing": 120.0,
		"names": ["Kisumu Town", "Nyamasaria", "Rabuor", "Ahero", "Awasi"],
		"layout": ["city_a~", "town_b", "town_a~", "estate_b", "estate_a", "rongai_b~", "estate_a~", "estate_b~", "estate_a", "estate_b", "rongai_a", "rongai_b", "rongai_a~", "rongai_b~", "rongai_a"],
		"past": "city_b", "back": {0: ["Ring Road", 3], 1: ["Kibos Road", 2]}, "height": [[0.0, 0.0], [1.0, 0.0]],
	},
	"kakamega": {"like": "magadi", "turned": true,
		"name": "Kakamega", "level": 6, "about": "Over the Maragoli hills to the edge of the forest. Green, steep in places, and red dirt where the tar runs out.",
		"fare": [55, 40], "fuel": 1.6, "potholes": 30, "road": "Kakamega Road", "bearing": 15.0,
		"names": ["Kisumu Town", "Kondele", "Kiboswa", "Chavakali", "Kakamega"],
		"layout": ["city_a", "town_a", "rongai_a~", "tea_a", "dry_b", "dry_a~", "rongai_b~", "dry_b~", "tea_a~", "rongai_a", "tea_b", "dry_a~", "tea_b~", "rongai_b", "tea_a"],
		"past": "city_b~", "back": {}, "sights": {"tea": "Maragoli Hills", "dry": "Kakamega Forest"},
	},
}
# id -> [name, its roads, the first road, what waits there]
const CITIES := {
	"nairobi": ["Nairobi", NAIROBI, "kasarani", "Where it all began."],
	"mombasa": ["Mombasa", MOMBASA, "mtwapa", "The island, the port and the long road up the coast."],
	"kisumu": ["Kisumu", KISUMU, "maseno", "The lake, the plains and the hills behind."],
}

static var city := "nairobi"
## The roads of the city the career is in. Everything that lists routes reads this.
static var ALL: Dictionary = NAIROBI
static var FIRST := "kasarani"
static var current := FIRST
static var LENGTH := 2300.0
static var STAGE_S: Array[float] = []
static var BUMPS: Array[float] = []
## Stop lines of the pedestrian crossings with traffic lights.
static var LIGHTS: Array[float] = []
## Where the 80 km/h highway stretch begins and ends; it is 50 on either side.
static var HIGHWAY: Array[float] = []
static var POLICE_S := 0.0
static var BRIDGES: Array[float] = []
static var LAYOUT: Array[String] = []
## Each one is (metres along, metres from the centre, radius).
static var POTHOLES: Array[Vector3] = []
## Where the back road begins and ends, or two zeros while you are on the main road.
static var BACK: Array[float] = [0.0, 0.0]
## For each stretch in LAYOUT: 0 wide tar, 1 a narrow back road, 2 a narrow dirt road.
static var _narrow := PackedByteArray()
## Short cuts the player has found, in the same form as "back": route -> {stage: [name, stretches]}.
static var PANYA := {}
## Stretches between stages whose holes have been repaired: route -> list.
static var MENDED := {}

var id := FIRST
var reversed_trip := false
var detour := -1              # the stage after which this trip left the main road
var _shift := 0.0             # how much later everything past the back road comes
var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()


## Changes the city. True when that changed anything.
static func move_to(where: String) -> bool:
	if where == city or not CITIES.has(where):
		return false
	city = where
	FIRST = CITIES[where][2]
	ALL = {}
	for id: String in CITIES[where][1]:
		ALL[id] = _filled(CITIES[where][1][id])
	use(FIRST, false)
	return true


## A road with everything it borrows. "turned" bends it the other way.
static func _filled(road: Dictionary) -> Dictionary:
	if not road.has("like"):
		return road
	var out: Dictionary = NAIROBI[road.like].duplicate(true)
	if road.get("turned", false):
		out.heading = out.heading.map(func(p: Array) -> Array: return [p[0], -p[1]])
	out.merge(road, true)
	return out


func _init(is_reversed: bool, which := current, turned_off := -1) -> void:
	id = which
	reversed_trip = is_reversed
	use(which, is_reversed)
	if turned_off >= 0:
		_take_back_road(turned_off)
	_add_potholes()
	var p := Vector3.ZERO
	for i in int(LENGTH / STEP) + 60:
		var s := i * STEP
		var there := s if s <= BACK[0] or detour < 0 else s - _shift
		var yaw := _main_yaw(there)
		p.y = _main_height(there)
		if on_detour(s):
			# The back road winds, and meets the main road again in its own direction.
			var t := (s - BACK[0]) / (BACK[1] - BACK[0])
			yaw = lerpf(_main_yaw(BACK[0]), _main_yaw(BACK[1] - _shift), smoothstep(0.0, 1.0, t)) + 0.34 * minf((BACK[1] - BACK[0]) / 380.0, 1.0) * sin(t * PI) * sin(t * TAU * 1.5)
			p.y = lerpf(_main_height(BACK[0]), _main_height(BACK[1] - _shift), smoothstep(0.0, 1.0, t))
		_pos.append(p)
		_yaw.append(yaw)
		p += forward(yaw) * STEP


func _main_yaw(s: float) -> float:
	var r: Dictionary = ALL[id]
	if r.mirror > 0.0:
		return _along(r.heading, r.mirror - s if reversed_trip else s)
	return (-1.0 if reversed_trip else 1.0) * smoothstep(100.0, 300.0, s) * (0.42 * sin(s / 210.0) + 0.16 * sin(s / 83.0))


func _main_height(s: float) -> float:
	var r: Dictionary = ALL[id]
	return _along(r.height, r.mirror - s if reversed_trip else s) if r.mirror > 0.0 else 0.0


## [name, stretches] of the back road that leaves after a stage, or nothing.
func back_road(after: int) -> Array:
	var i := STAGE_S.size() - 2 - after if reversed_trip else after
	return ALL[id].back.get(i, PANYA.get(id, {}).get(i, []))


func is_panya(after: int) -> bool:
	return PANYA.get(id, {}).has(STAGE_S.size() - 2 - after if reversed_trip else after)


## The stretch between two stages that s lies in, counted from the start of the route.
func stretch_of(s: float) -> int:
	var i := 0
	while i < STAGE_S.size() - 2 and s >= STAGE_S[i + 1]:
		i += 1
	return STAGE_S.size() - 2 - i if reversed_trip else i


## Where to turn off for it.
static func turn_off(after: int) -> float:
	return maxf(_tile_end(STAGE_S[after]) - 15.0, STAGE_S[after] + 24.0)


static func _tile_end(s: float) -> float:
	return START + (floorf((s - START) / TILE) + 1.0) * TILE


## Swaps the stretches between two stages for back streets. What comes after them moves along.
func _take_back_road(after: int) -> void:
	detour = after
	var from := _tile_end(STAGE_S[after])
	var to := _tile_end(STAGE_S[after + 1]) - TILE
	var count: int = back_road(after)[1]
	_shift = from + count * TILE - to
	BACK = [from, to + _shift]
	LENGTH += _shift
	for list: Array[float] in [STAGE_S, BUMPS, LIGHTS, BRIDGES]:
		for i in range(list.size() - 1, -1, -1):
			if list[i] >= to:
				list[i] += _shift
			elif list[i] > from:
				list.remove_at(i)
	for i in 2:
		HIGHWAY[i] = HIGHWAY[i] if HIGHWAY[i] <= from else maxf(HIGHWAY[i], to) + _shift
	if POLICE_S > from:
		POLICE_S = POLICE_S + _shift if POLICE_S >= to else -1000.0
	var first := int(round((from - START) / TILE))
	for i in int(round((to - from) / TILE)):
		LAYOUT.remove_at(first)
	for i in count:
		LAYOUT.insert(first, ["back_a", "back_b", "back_a~", "back_b~"][(i + after) % 4])
	var s := from + 70.0
	while s < BACK[1] - 30.0:
		BUMPS.append(s)
		s += 125.0
	BUMPS.sort()
	_find_narrow()


## The same holes every time, so a driver can learn them.
func _add_potholes() -> void:
	POTHOLES.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + int(reversed_trip)
	var count: int = ALL[id].potholes
	for i in count:
		_pothole(rng, 120.0 + (i + rng.randf_range(0.1, 0.9)) * (LENGTH - 260.0) / count)
	if detour >= 0:
		var s := BACK[0] + 18.0
		while s < BACK[1] - 10.0:
			_pothole(rng, s)
			s += rng.randf_range(11.0, 24.0)


func _pothole(rng: RandomNumberGenerator, s: float) -> void:
	var lane := LANE_INNER if on_back(s) or rng.randf() < 0.4 else LANE_OUTER
	var hole := Vector3(s, lane + rng.randf_range(-1.5, 1.5), rng.randf_range(0.35, 0.7))
	for x in BUMPS:
		if absf(x - s) < 9.0:
			return
	for x in LIGHTS:
		if s > x - 9.0 and s < x + CROSSING + 6.0:
			return
	if near_stage(s, 8.0) or limit_at(s) > 60.0:
		return
	if not on_detour(s) and stretch_of(s) in MENDED.get(id, []):
		return
	POTHOLES.append(hole)


## On the back road the trip turned onto.
static func on_detour(s: float) -> bool:
	return s > BACK[0] and s < BACK[1]


## On any narrow road: one lane each way, no median.
static func on_back(s: float) -> bool:
	return _narrow_at(s) > 0


static func _narrow_at(s: float) -> int:
	return 0 if _narrow.is_empty() else _narrow[clampi(int((s - START) / TILE), 0, _narrow.size() - 1)]


## "tarmac", "rough" or "dirt".
static func surface_at(s: float) -> String:
	return ["tarmac", "rough", "dirt"][_narrow_at(s)]


static func _find_narrow() -> void:
	_narrow.resize(LAYOUT.size())
	for i in LAYOUT.size():
		_narrow[i] = {"back": 1, "dry": 2}.get(LAYOUT[i].get_slice("_", 0), 0)


## Half the width of the tar.
static func half_at(s: float) -> float:
	return BACK_HALF if on_back(s) else ROAD_HALF


## Puts the numbers of one route, in one direction, where the rest of the game reads them.
static func use(which: String, is_reversed: bool) -> void:
	var r: Dictionary = ALL[which]
	current = which
	LENGTH = r.length
	BACK = [0.0, 0.0]
	var m: float = r.mirror if is_reversed else 0.0
	STAGE_S = _turned(r.stages, m)
	BUMPS = _turned(r.bumps, m)
	LIGHTS = _turned(r.lights, m - CROSSING if m > 0.0 else 0.0)
	HIGHWAY = _turned(r.highway, m)
	BRIDGES = _turned(r.bridges, m)
	POLICE_S = m - r.police if m > 0.0 else r.police
	LAYOUT.assign(r.layout)
	if is_reversed:
		LAYOUT.reverse()
	if m > 0.0:
		LAYOUT.pop_front()
		for i in LAYOUT.size():
			LAYOUT[i] = LAYOUT[i].trim_suffix("~") if LAYOUT[i].ends_with("~") else LAYOUT[i] + "~"
		LAYOUT.append(r.past)
	_find_narrow()


static func _turned(list: Array, m: float) -> Array[float]:
	var out: Array[float] = []
	out.assign(list)
	if m > 0.0:
		out.assign(list.map(func(x: float) -> float: return m - x))
		out.reverse()
	return out


## The value at s of a smooth line through [s, value] points.
static func _along(points: Array, s: float) -> float:
	if s <= points[0][0]:
		return points[0][1]
	for i in points.size() - 1:
		if s < points[i + 1][0]:
			return lerpf(points[i][1], points[i + 1][1], smoothstep(points[i][0], points[i + 1][0], s))
	return points[-1][1]


static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


static func right(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func yaw_at(s: float) -> float:
	var f := clampf(s / STEP, 0.0, _yaw.size() - 1.01)
	return lerpf(_yaw[int(f)], _yaw[int(f) + 1], f - int(f))


## Metres climbed for each metre driven.
func slope_at(s: float) -> float:
	var f := clampf(s / STEP - 0.5, 0.0, _pos.size() - 2.01)
	var i := int(f)
	return lerpf(_pos[i + 1].y - _pos[i].y, _pos[i + 2].y - _pos[i + 1].y, f - i) / STEP


func point(s: float, d := 0.0, y := 0.0) -> Vector3:
	var f := clampf(s / STEP, 0.0, _pos.size() - 1.01)
	var p := _pos[int(f)].lerp(_pos[int(f) + 1], f - int(f))
	return p + right(yaw_at(s)) * d + Vector3(0, y, 0) + (forward(_yaw[0]) * s if s < 0.0 else Vector3.ZERO)


## World position back to (s, d), searching out from the last known s.
func locate(p: Vector3, last_s: float) -> Vector2:
	var s := clampf(last_s, 0.0, (_pos.size() - 2) * STEP)
	for k in 6:
		var along := (p - point(s)).dot(forward(yaw_at(s)))
		s = clampf(s + along, 0.0, (_pos.size() - 2) * STEP)
		if absf(along) < 0.01:
			break
	return Vector2(s, (p - point(s)).dot(right(yaw_at(s))))


func stage_name(i: int) -> String:
	var names: Array = ALL[id].names
	return names[names.size() - 1 - i] if reversed_trip else names[i]


## 1 in the city centre, 0 out in the estates.
func city_amount(s: float) -> float:
	if not ALL[id].layout[0].begins_with("city"):
		return 0.0
	var t := clampf(s / LENGTH, 0.0, 1.0)
	return t if reversed_trip else 1.0 - t


static func near_stage(s: float, margin := 0.0) -> bool:
	for x in STAGE_S:
		if absf(s - x) < BAY_HALF_LEN + margin:
			return true
	return false


## Speed limit in km/h.
static func limit_at(s: float) -> float:
	return 80.0 if s >= HIGHWAY[0] and s < HIGHWAY[1] and not on_back(s) else 50.0


static func fare(hops: int) -> int:
	return ALL[current].fare[0] + ALL[current].fare[1] * hops
