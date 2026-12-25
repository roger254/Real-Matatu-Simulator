class_name NightShift
extends RefCounted
## When the player may work at night, and how tired it makes them. Career owns one and saves it. NightRun plays it on the road.

const LEVEL := 2
const FARE := 1.5
const FRESH := 0.12           # tiredness at the start, of 1
const EACH_NIGHT := 0.16      # more for every night in a row
const OWN_BED := 0.05         # less for every better home
const MOST_NIGHTS := 4

var last_day := 0             # the number of finished days when the last night shift was driven
var streak := 0               # nights in a row
var done := 0


## Empty when a night shift can start, otherwise the reason it can't. One night follows each finished day.
func why_not(c: Career) -> String:
	if c.standing.level() < LEVEL:
		return "Opens at level %d." % LEVEL
	if not c.active_car().is_empty() and not c.is_psv(c.active_car()):
		return "You need a matatu for this."
	if c.broken(c.active_car()):
		return "Repair your matatu first."
	if c.way_back(c.route_now()):
		return "Finish the day first. Night comes after the trip back to town."
	if c.standing.days <= last_day:
		return "You worked last night. Drive a day first."
	return ""


func in_a_row(days: int) -> int:
	return streak if done > 0 and days <= last_day + 1 else 0


func tired(days: int, home: int) -> float:
	return maxf(0.0, FRESH + EACH_NIGHT * mini(in_a_row(days), MOST_NIGHTS) - OWN_BED * home)


func after(days: int) -> void:
	streak = in_a_row(days) + 1
	last_day = days
	done += 1


func save() -> Dictionary:
	return {"last_day": last_day, "streak": streak, "done": done}


func restore(data: Variant, days: int) -> void:
	last_day = 0
	streak = 0
	done = 0
	if data is Dictionary and data.get("last_day") is float and data.get("streak") is float and data.get("done") is float:
		last_day = clampi(int(data.last_day), 0, days)
		done = maxi(0, int(data.done))
		streak = clampi(int(data.streak), 0, done)
