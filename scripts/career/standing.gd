class_name Standing
extends RefCounted
## What people think of the player (reputation, 0 to 100) and how far they have come (experience and level).
## Career owns one, saves it and tells it about every trip and shift. Rules only, no drawing.

const START := 30
# In order: [reputation from, label, discount on cars, extra people at each stage, time each one takes to board]
const TIERS := [
	[0, "Avoided", 0.0, -2, 1.4],
	[20, "New face", 0.0, 0, 1.0],
	[45, "Known", 0.03, 1, 0.8],
	[65, "Trusted", 0.07, 2, 0.6],
	[85, "Famous", 0.12, 3, 0.45],
]
const WRONG := 3            # reputation lost for each passenger who never wanted this route
const OFFENCE := 2
const MOST_CRAMMED := 3     # reputation lost for people standing, one for every three of them
const LEVEL_STEP := 150     # level 2 takes one step, level 3 two more, level 4 three more
const SHIFT_XP := 15

var rep := START
var xp := 0
var days := 0               # finished days, each one a trip out and a trip back
var anyone := false         # the choice for the day: also take people whose stop is not on the route


# ---- Reputation

func tier() -> Array:
	var out: Array = TIERS[0]
	for t: Array in TIERS:
		if rep >= t[0]:
			out = t
	return out


func label() -> String:
	return tier()[1]


## The next tier up, or nothing at the top.
func next_tier() -> Array:
	for t: Array in TIERS:
		if rep < t[0]:
			return t
	return []


func price(full: int) -> int:
	return int(round(full * (1.0 - tier()[2]) / 50.0)) * 50


func _move(by: int) -> int:
	var was := rep
	rep = clampi(rep + by, 0, 100)
	return rep - was


# ---- Levels

static func xp_for(level_wanted: int) -> int:
	return LEVEL_STEP * level_wanted * (level_wanted - 1) / 2


func level() -> int:
	var n := 1
	while xp >= xp_for(n + 1):
		n += 1
	return n


static func level_needed(route: String) -> int:
	return int(Route.ALL[route].get("level", 1))


## Adds experience and returns what to tell the player if that opened something.
func _learn(points: int) -> String:
	var was := level()
	xp += points
	var now := level()
	if now == was:
		return ""
	var opened: Array = Route.ALL.keys().filter(func(id: String) -> bool: return level_needed(id) > was and level_needed(id) <= now)
	if opened.is_empty():
		return "You reached level %d!" % now
	var names: Array = opened.map(func(id: String) -> String: return Route.ALL[id].name)
	return "Level %d! Your own matatu may now drive to %s." % [now, " and ".join(names)]


# ---- What a day's work does

## r is the trip's result. Returns {rep, xp, more, note}, where more is the part of xp that a boost added.
func after_trip(r: Dictionary) -> Dictionary:
	var carried: int = r.get("carried", 0)
	var wrong: int = r.get("wrong", 0)
	var clean: bool = r.get("offences", []).is_empty()
	var by: int = -OFFENCE * r.get("offences", []).size() - r.get("passed", 0) - WRONG * wrong
	by -= mini(MOST_CRAMMED, ceili(r.get("standing", 0) / 3.0))
	var gain := 0
	if carried > 0:
		by += 2 if r.comfort >= 90.0 else (1 if r.comfort >= 70.0 else (-3 if r.comfort < 40.0 else 0))
		by += 1 if r.get("stages", 0) > 0 and r.get("stages_on_time", 0) * 2 >= r.stages else 0
		by += 1 if r.get("helped", 0) >= 2 and r.get("ignored", 0) == 0 else 0
		by += (1 if r.get("cheap", false) else 0) - mini(4, ceili(r.get("argued", 0) / 2.0))
		gain = carried - wrong + (10 if r.comfort >= 90.0 else (5 if r.comfort >= 70.0 else 0)) + (10 if clean else 0)
	return _done(by, gain, r.get("boosted", false))


func after_shift(accuracy: float, fined := false, boosted := false) -> Dictionary:
	return _done((1 if accuracy >= 0.9 else (-1 if accuracy < 0.5 else 0)) - (OFFENCE if fined else 0), SHIFT_XP, boosted)


func _done(by: int, gain: int, boosted: bool) -> Dictionary:
	var more := gain * (Boost.TIMES - 1) if boosted else 0
	return {"rep": _move(by), "xp": gain + more, "more": more, "note": _learn(gain + more)}


## The line for the bill at the end of a trip or shift.
func line(done: Dictionary) -> Array:
	return ["Reputation %d, level %d" % [rep, level()], "%+d" % done.rep if done.rep != 0 else "no change"]


## The experience, for the same bill.
func xp_line(done: Dictionary) -> Array:
	return ["Experience, doubled" if done.more > 0 else "Experience", "+ %d XP" % done.xp]


## People who know you come to your matatu, and get in without haggling.
func fill(trip: Trip) -> void:
	trip.more_waiting += int(tier()[3])
	trip.board_time *= float(tier()[4])


# ---- Saving

func save() -> Dictionary:
	return {"rep": rep, "xp": xp, "days": days, "anyone": anyone}


## Older saves have no standing, so theirs is worked out from the work already done.
func restore(data: Variant, trips: int, shifts: int, trust: int) -> void:
	if not data is Dictionary:
		rep = mini(START + trust * 2, 60)
		xp = trips * 40 + shifts * SHIFT_XP
		days = trips / 2
		return
	rep = clampi(_number(data, "rep", START), 0, 100)
	xp = clampi(_number(data, "xp", 0), 0, 10000000)
	days = maxi(0, _number(data, "days", 0))
	anyone = data.get("anyone") is bool and data.anyone


static func _number(data: Dictionary, key: String, other: int) -> int:
	return int(data[key]) if data.get(key) is float else other
