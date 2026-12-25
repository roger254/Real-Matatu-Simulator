class_name FareBoard
extends RefCounted
## The fare the player asks for. Rush hour and rain make people pay more. Ask too much and some walk away,
## tell others, and remember it. Career owns one and saves it. Rules only; FareRun plays it on the road.

# [label, times the normal fare]
const LEVELS := [["Cheap", 0.8], ["Normal", 1.0], ["Higher", 1.3], ["Very high", 1.7]]
const RUSH := 0.3             # how much more people accept
const RAIN := 0.25
const RUSH_CHANCE := 0.4
const RUSH_CROWD := 2         # more people at each stage
const FIRST_TRIPS := 2        # an ordinary start
const MOST_GRUDGE := 10

static var force := -1        # tests: 0 quiet, 1 rush hour

var level := 1
var grudge := 0               # grows when people feel cheated, fades with fair trips


## The same number of trips always gives the same answer, so the menu can tell you before you choose.
static func rush(trips: int) -> bool:
	if force >= 0:
		return force == 1
	if trips < FIRST_TRIPS:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(trips * 733 + 17)
	return rng.randf() < RUSH_CHANCE


## What people think a trip is worth now, as a multiple of the normal fare.
static func worth(is_rush: bool, rain: bool) -> float:
	return 1.0 + (RUSH if is_rush else 0.0) + (RAIN if rain else 0.0)


func factor() -> float:
	return LEVELS[level][1]


## The share of people who hear the fare and walk away.
func leaving(value: float) -> float:
	if factor() < 1.0:
		return 0.0
	return clampf(maxf(0.0, factor() / value - 1.0) * 1.1 + grudge * 0.02, 0.0, 0.85)


func after_trip(r: Dictionary) -> void:
	if r.get("carried", 0) == 0:
		return
	if r.get("overpriced", false):
		grudge = mini(grudge + 2, MOST_GRUDGE)
	else:
		grudge = maxi(grudge - (2 if factor() < 1.0 else 1), 0)


func save() -> Dictionary:
	return {"level": level, "grudge": grudge}


func restore(data: Variant) -> void:
	if data is Dictionary:
		level = clampi(int(data.level), 0, LEVELS.size() - 1) if data.get("level") is float else 1
		grudge = clampi(int(data.grudge), 0, MOST_GRUDGE) if data.get("grudge") is float else 0
