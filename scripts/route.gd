class_name Route
extends RefCounted
## The road centre line. Positions are (s, d): metres along the road, metres right of centre.
## Kenya drives on the left, so the player's lanes have negative d.

const LENGTH := 2300.0
const STEP := 4.0
const LANE_OUTER := -6.2
const LANE_INNER := -2.9
const ROAD_HALF := 8.2
const BAY_D := -10.1
const BAY_HALF_LEN := 17.0
const STAGE_S: Array[float] = [60.0, 560.0, 1090.0, 1640.0, 2210.0]
const STAGE_NAMES: Array[String] = ["City Centre", "Pangani", "Allsops", "Roysambu", "Kasarani"]
const BUMPS: Array[float] = [480.0, 1010.0, 1560.0, 2110.0]
## Stop lines of the pedestrian crossings with traffic lights.
const LIGHTS: Array[float] = [200.0, 800.0, 2060.0]
## Where the 80 km/h highway stretch begins and ends; it is 50 on either side.
const HIGHWAY: Array[float] = [880.0, 1960.0]
const POLICE_S := 1330.0
const BRIDGES: Array[float] = [300.0, 1240.0, 1860.0]

var reversed_trip := false
var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()


func _init(is_reversed: bool) -> void:
	reversed_trip = is_reversed
	var p := Vector3.ZERO
	var flip := -1.0 if is_reversed else 1.0
	for i in int(LENGTH / STEP) + 60:
		var s := i * STEP
		var yaw := flip * smoothstep(100.0, 300.0, s) * (0.42 * sin(s / 210.0) + 0.16 * sin(s / 83.0))
		_pos.append(p)
		_yaw.append(yaw)
		p += forward(yaw) * STEP


static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


static func right(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func yaw_at(s: float) -> float:
	var f := clampf(s / STEP, 0.0, _yaw.size() - 1.01)
	return lerpf(_yaw[int(f)], _yaw[int(f) + 1], f - int(f))


func point(s: float, d := 0.0, y := 0.0) -> Vector3:
	var f := clampf(s / STEP, 0.0, _pos.size() - 1.01)
	var p := _pos[int(f)].lerp(_pos[int(f) + 1], f - int(f))
	return p + right(yaw_at(s)) * d + Vector3(0, y, 0) + (forward(0.0) * s if s < 0.0 else Vector3.ZERO)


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
	return STAGE_NAMES[STAGE_NAMES.size() - 1 - i] if reversed_trip else STAGE_NAMES[i]


## 1 in the city centre, 0 out in the estates.
func city_amount(s: float) -> float:
	var t := clampf(s / LENGTH, 0.0, 1.0)
	return t if reversed_trip else 1.0 - t


static func near_stage(s: float, margin := 0.0) -> bool:
	for x in STAGE_S:
		if absf(s - x) < BAY_HALF_LEN + margin:
			return true
	return false


## Speed limit in km/h.
static func limit_at(s: float) -> float:
	return 80.0 if s >= HIGHWAY[0] and s < HIGHWAY[1] else 50.0
