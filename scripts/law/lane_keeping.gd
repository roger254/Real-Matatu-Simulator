class_name LaneKeeping
extends RefCounted
## Watches whether the player keeps to the road and between its lines. The first time brings a warning. Who carries on, or
## does it again soon after, is fined. Changing lanes, pulling over with an indicator, stages, and going round
## something that stands in the way are all fine. Violations asks it once for every step.

# Where the paint is, in metres from the middle of the road.
const YELLOW := -1.1         # the double line beside the barrier
const DASHES := -4.5         # between the two lanes, may be crossed
const WHITE := -7.7          # the single line at the edge

## what -> [seconds allowed, the warning, the offence in Violations.RULES]
const KINDS := {
	"off": [1.5, "Get back on the road or pay a fine", "pavement"],
	"white": [2.0, "Leave the white line or pay a fine", "lines"],
	"yellow": [1.5, "Leave the yellow line or pay a fine", "lines"],
	"dashes": [4.5, "Choose one lane or pay a fine", "lines"],
}
const CHANCE := 3.5          # seconds to put it right after the warning
const REMEMBERED := 45.0     # doing it again within this time brings no second warning
const REST := 12.0           # seconds after a fine before the next one
const INDICATED := 8.0       # an indicator explains this many seconds
const STAGE := 50.0          # metres before and after a bay in which people pull in and out
const SLOW := 3.0            # m/s: whoever creeps along is getting out of something

var gentle := false          # the first trip: warnings only
var excused := Callable()    # main: true when something else explains it
var cars: Array = []         # Traffic's list
var _time := 0.0             # on the line now
var _what := ""
var _warned := {}            # what -> seconds the warning is remembered
var _rest := 0.0


## What the wheels are on: "", "off", "white", "yellow" or "dashes".
static func under(p: Player) -> String:
	var left := p.d - p.track
	var right := p.d + p.track
	if Route.on_back(p.s):
		return "off" if Route.surface_at(p.s) != "dirt" and right < -Route.BACK_HALF else ""
	if right < WHITE:
		return "off"
	if left < WHITE:
		return "white"
	if right > YELLOW - 0.05:
		return "yellow"
	return "dashes" if left < DASHES - 0.25 and right > DASHES + 0.25 else ""


## Returns ["warn", words], ["fine", offence] or nothing.
func step(dt: float, p: Player, hailers: Array) -> Array:
	_rest = maxf(0.0, _rest - dt)
	var what := under(p)
	for id: String in _warned.keys():
		_warned[id] -= dt
		if _warned[id] <= 0.0:
			_warned.erase(id)
	if what == "" or _rest > 0.0 or _allowed(what, p, hailers):
		_time = maxf(0.0, _time - dt * 2.0) if what == "" else 0.0
		return []
	if what != _what:
		# Wandering from one line to the next does not start the clock again.
		_what = what
		_time = minf(_time, KINDS[what][0] * 0.5)
	_time += dt
	if _time < KINDS[what][0]:
		return []
	if not _warned.has(what):
		_warned[what] = REMEMBERED
		_time = KINDS[what][0] - CHANCE
		return ["warn", KINDS[what][1]]
	_time = 0.0
	if gentle:
		_warned.erase(what)
		_rest = REST
		return []
	_rest = REST
	_warned[what] = REMEMBERED
	return ["fine", KINDS[what][2]]


func _allowed(what: String, p: Player, hailers: Array) -> bool:
	if absf(p.speed) < SLOW or p.signals.side != 0 and p.signals.time < INDICATED or excused.is_valid() and excused.call():
		return true
	if what in ["off", "white"] and (Route.near_stage(p.s, STAGE) or hailers.any(func(h: Dictionary) -> bool: return absf(h.s - p.s) < 60.0)):
		return true
	for h in Route.POTHOLES:
		if h.x > p.s - 8.0 and h.x < p.s + 30.0:
			return true
	for c: Dictionary in cars:
		if c.dir == 1 and c.v < SLOW and c.s > p.s - 9.0 and c.s < p.s + 40.0 and absf(c.d - p.d) < 4.5:
			return true
	return false
