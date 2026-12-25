class_name Boost
extends RefCounted
## Double experience for a while, as thanks for things the player did not have to do. Story owns one and saves it.
## It counts working time only: the clock moves while a paid trip or a shift is on the road, and stands still in the
## menus, in a pause and while the game is closed. Work it was on for, even for a moment, counts double as a whole.

const TIMES := 2
const MUM := 60              # for a whole plan of Mum's, shared out over the money sent
# Minutes for each. Crew jobs are not here: they already pay well, and would keep it on all the time.
const LOST := 5
const HELP := 5
const TEST_STAR := 5
const CHAMA := 10
const WEEK_STAR := 10
const ROAD := 20
const CHAPTER := 30
const WAYS := [
	["Finish one of Mum's plans, or a part for each part you send", MUM],
	["Finish a story chapter", CHAPTER],
	["Pay for mending a bad road to the end", ROAD],
	["Win a star in the weekly challenge", WEEK_STAR],
	["Finish a savings round without missing", CHAMA],
	["Win a new star in a driving test", TEST_STAR],
	["Take back something a passenger left", LOST],
	["Help people who are stuck at the roadside", HELP],
]
const MOST := 360000.0       # seconds, only against damaged saves

var left := 0.0              # seconds


func on() -> bool:
	return left > 0.0


## Returns what to tell the player.
func add(minutes: int) -> String:
	left = minf(left + minutes * 60.0, MOST)
	return "+ %d min of double XP" % minutes


## True in the moment it runs out.
func step(dt: float) -> bool:
	if not on():
		return false
	left = maxf(0.0, left - dt)
	return not on()


func clock() -> String:
	var s := ceili(left)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]


func save() -> Dictionary:
	return {"left": left}


func restore(data: Variant) -> void:
	var n: Variant = data.get("left") if data is Dictionary else null
	left = clampf(n, 0.0, MOST) if n is float and is_finite(n) else 0.0
