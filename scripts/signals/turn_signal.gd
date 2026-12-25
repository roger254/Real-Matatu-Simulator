class_name TurnSignal
extends RefCounted
## The player's indicator switch. It goes off by itself once the car has moved over and runs straight again.

const BEAT := 0.36           # seconds on, and seconds off
const MOVED := 2.0           # metres to the side that count as having moved over
const STEADY := 0.5          # seconds of driving straight after that

var side := 0                # -1 left, 1 right, 0 off
var time := 0.0              # since it was switched on
var from := 0.0              # where on the road the car was then
var changed := false         # the lamps went on or off in this step, for the sound
var _still := 0.0


func press(way: int, p: Player) -> void:
	put(0 if way == side else way, p)


func put(way: int, p: Player) -> void:
	if way == side:
		return
	side = way
	time = 0.0
	from = p.d
	_still = 0.0


func lit() -> bool:
	return side != 0 and fmod(time, BEAT * 2.0) < BEAT


## Metres moved towards the side that was shown.
func moved(p: Player) -> float:
	return (p.d - from) * side


func step(dt: float, p: Player) -> void:
	var before := lit()
	time += dt
	if side != 0:
		if moved(p) < 0.0:
			from = p.d
		var straight := absf(wrapf(p.yaw - p.route.yaw_at(p.s), -PI, PI)) < 0.06 and absf(p.in_steer) < 0.15
		_still = _still + dt if straight and moved(p) > MOVED else 0.0
		if _still > STEADY:
			put(0, p)
	changed = lit() != before
