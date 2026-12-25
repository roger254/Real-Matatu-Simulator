class_name DriverSkills
extends RefCounted
## What the player gets better at. Every level after the first gives one point, and each skill takes three.

const MOST := 3
# id -> [name, what one point does, change for each point]
const ALL := {
	"hands": ["Smooth hands", "Bumps and hard braking upset passengers 8% less.", 0.08],
	"street": ["Street knowledge", "8 more seconds to reach every stage on time.", 8.0],
	"bargain": ["Bargaining", "Vehicles, upgrades and new crew cost 3% less.", 0.03],
	"ear": ["Mechanic's ear", "The vehicle you drive wears 12% less.", 0.12],
}

var points := {}          # id -> points put in
var kept: Array = []      # mastered for good in another city


func of(id: String) -> int:
	return MOST if id in kept else int(points.get(id, 0))


func spare(c: Career) -> int:
	var used := 0
	for id: String in points.keys().filter(func(i: String) -> bool: return not i in kept):
		used += int(points[id])
	return clampi(c.standing.level() - 1, 0, (ALL.size() - kept.size()) * MOST) - used


func learn(c: Career, id: String) -> bool:
	if not ALL.has(id) or of(id) >= MOST or spare(c) <= 0:
		return false
	points[id] = of(id) + 1
	c._done()
	return true


func comfort() -> float:
	return 1.0 + of("hands") * float(ALL.hands[2])


func seconds() -> float:
	return of("street") * float(ALL.street[2])


func wear() -> float:
	return 1.0 - of("ear") * float(ALL.ear[2])


## A price after bargaining, in whole tens.
func price(full: int) -> int:
	return full if of("bargain") == 0 else int(full * (1.0 - of("bargain") * float(ALL.bargain[2])) / 10.0) * 10


## Set before a trip begins.
func prepare(trip: Trip) -> void:
	trip.comfort_factor *= comfort()
	trip.slack = seconds()


func save() -> Dictionary:
	return points.merged({"kept": kept})


func restore(data: Variant) -> void:
	points.clear()
	for id: String in ALL:
		var n := Story.number(data, id, 0, 0, MOST)
		if n > 0:
			points[id] = n
	kept = ALL.keys().filter(func(id: String) -> bool: return data is Dictionary and data.get("kept") is Array and id in data.kept)
