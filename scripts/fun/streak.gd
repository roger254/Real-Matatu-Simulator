class_name Streak
extends RefCounted
## Smooth driving. Every gentle stop at a stage, slow bump and red light waited for is one step, and each step adds
## a share of the fare to what a passenger pays for. A hard brake, a sharp bend, a knock or a fine ends it.

const STEP := 0.04            # of the fare, for each step
const MOST := 5
const HARD_BRAKE := 6.0       # the same limits that passengers complain about in Trip
const HARD_BEND := 4.3
const PATIENCE := 0.25        # seconds of rough driving that are forgiven
const BUMP_KMH := 32.0        # Player says "slow down for bumps" above this

var steps := 0
var best := 0
var extra := 0                # earned so far
var rough := false            # true for the moment a rough one is noticed
var _harsh := 0.0
var _knocks := 0
var _fines := 0
var _last_s := -1.0
var _waited := {}


func times() -> float:
	return 1.0 + STEP * steps


func step(dt: float, t: Trip, p: Player) -> void:
	rough = false
	if t.free_drive:
		return
	var fines: int = t.rules.caught.size() if t.rules else 0
	var hard := p.slowing > HARD_BRAKE or p.side_force > HARD_BEND
	_harsh = _harsh + dt if hard and not t.aboard.is_empty() else 0.0
	if _harsh > PATIENCE or t.knocks > _knocks or fines > _fines:
		_harsh = -1.5
		rough = true
		_break(t)
	_knocks = t.knocks
	_fines = fines
	if _last_s >= 0.0 and p.s > _last_s and p.kmh() < BUMP_KMH:
		for b in Route.BUMPS:
			if _last_s < b and p.s >= b:
				_add(t)
	if t.rules and t.rules.signs and p.kmh() < 1.5:
		for i in Route.LIGHTS.size():
			var gap: float = Route.LIGHTS[i] - p.length * 0.5 - p.s
			if not _waited.has(i) and gap > -1.0 and gap < 14.0 and t.rules.signs.lights_state(i) == "red":
				_waited[i] = true
				_add(t)
	_last_s = p.s


## The trip reached a stage and stopped there.
func stage(t: Trip) -> void:
	_add(t)


## A passenger got off. Returns what the smooth ride added to their fare.
func paid(fare: int) -> int:
	var more := int(round(fare * STEP * steps))
	extra += more
	return more


## The road under the car was swapped, so the next step must not count bumps in between.
func moved() -> void:
	_last_s = -1.0
	_waited.clear()


func _add(t: Trip) -> void:
	if steps >= MOST or t.aboard.is_empty():
		return
	steps += 1
	best = maxi(best, steps)
	t.sound.emit("smooth%d" % steps)


func _break(t: Trip) -> void:
	if steps >= 2:
		t.message.emit("Smooth streak lost", false)
		t.sound.emit("lose")
	steps = 0
