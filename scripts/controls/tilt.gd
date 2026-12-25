class_name Tilt
## Steering by tilting the phone like a wheel. It reads which way is down, not how fast the phone turns: a gyroscope only
## knows the turning, so its middle would wander, and many cheap phones have none. Every phone has an accelerometer.
## Godot turns the reading along with the screen, so it is the same whichever long side is up.

const FULL := 26.0            # degrees that turn the wheel all the way
const FULL_RANGE := Vector2(12.0, 44.0)
const DEAD := 3.0             # degrees around the middle that do nothing
const DEAD_RANGE := Vector2(0.0, 8.0)
const CALM := 0.07            # seconds over which shaking is evened out

static var middle := 0.0      # degrees at which the wheel is straight
static var full := FULL
static var dead := DEAD
static var reverse := false
static var _down := Vector3.ZERO
static var _last := 0


## Which way is down. The phone's own gravity reading where it has one, else the accelerometer, which also feels shaking.
static func _read() -> Vector3:
	var g := Input.get_gravity()
	return g if g.length() > 3.0 else Input.get_accelerometer()


## False on computers, and on phones and browsers that give no reading.
static func works() -> bool:
	return _read().length() > 3.0


## How far the right side of the phone is lower than the left one, in degrees. It is the same held upright or lying flat.
static func angle() -> float:
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1000000.0
	var g := _read()
	if dt > 0.0:
		_down = g if dt > 0.5 or _down == Vector3.ZERO else _down.lerp(g, 1.0 - exp(-dt / CALM))
		_last = now
	return rad_to_deg(asin(clampf(_down.x / _down.length(), -1.0, 1.0))) if _down.length() > 0.1 else 0.0


## The wheel, from -1 for all the way left to 1.
static func steer() -> float:
	return turn(angle())


static func turn(degrees: float) -> float:
	var off := degrees - middle
	var x := clampf((absf(off) - dead) / maxf(full - dead, 1.0), 0.0, 1.0)
	# A little softer near the middle, where a fast matatu needs small corrections.
	return signf(off) * pow(x, 1.25) * (-1.0 if reverse else 1.0)


## The way the phone is held now becomes straight ahead.
static func set_middle() -> void:
	middle = clampf(angle(), -60.0, 60.0)
