class_name MiniMap
extends Control
## The road around the car while driving. The way you face is up. Tap it for the area map.

signal tapped

const SIZE := Vector2(190, 212)
const SCALE := 0.72           # pixels for each metre
const CAR_AT := Vector2(95, 156)
const AHEAD := 260.0
const BEHIND := 100.0
const STEP := 8.0
const ROAD := Color("8f97a3")
const WATER := Color("2f6f92")
const LAND := {"city": Color("3a3f48"), "town": Color("3d3f42"), "estate": Color("3f4238"), "park": Color("2c4a33"), "rongai": Color("4a4136"), "back": Color("453d33"), "tea": Color("2d5530"), "dry": Color("5a4b2e"), "coast": Color("4d463a"), "sea": Color("5a5238"), "lake": Color("364a35")}
static var LIGHTS: Dictionary:
	get: return {"red": Help.c("ff5a4d"), "amber": Help.c("ffb03a"), "green": Help.c("4fdc83")}
static var JAM: Array:
	get: return [Color.WHITE, Help.c("f08a32"), Help.c("e8483c")]

var route: Route
var player: Player
var traffic: Traffic
var jams: Jams
var trip: Trip
var every := 2                # drawn once in so many moves of the car: it is small, and drawing it takes time
var _turn := 0
var _view := Transform2D()


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	# Under the camera and pause buttons, above the horn.
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -SIZE.x - 24.0
	offset_right = -24.0
	offset_top = 112.0
	offset_bottom = 112.0 + SIZE.y


func show_drive(r: Route, p: Player, t: Traffic, j: Jams, on: Trip) -> void:
	route = r
	player = p
	traffic = t
	jams = j
	trip = on
	_turn += 1
	if _turn % every == 0:
		queue_redraw()


## Read here like the other driving buttons, so it works while a thumb holds the pedal.
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and is_visible_in_tree() and get_global_rect().has_point(e.position):
		tapped.emit()


func _flat(p: Vector3) -> Vector2:
	return _view * Vector2(p.x, p.z)


func _at(s: float, d := 0.0) -> Vector2:
	return _flat(route.point(s, d))


func _stretch(from: float, to: float, d := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := from
	while s < to:
		out.append(_at(s, d))
		s += STEP
	out.append(_at(to, d))
	return out


func _draw() -> void:
	if route == null or not is_instance_valid(trip):     # drawn a moment later than asked: the trip may be over
		return
	_view = Transform2D(0.0, CAR_AT) * Transform2D(player.yaw, Vector2.ZERO).scaled(Vector2.ONE * SCALE) * Transform2D(0.0, -Vector2(player.position.x, player.position.z))
	var from := maxf(player.s - BEHIND, 0.0)
	var to := minf(player.s + AHEAD, Route.LENGTH + 150.0)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("24282f"))
	# What stands along the road, one stretch at a time.
	var tile := int((from - Route.START) / Route.TILE)
	while tile < Route.LAYOUT.size() and Route.START + tile * Route.TILE < to:
		var a := maxf(Route.START + tile * Route.TILE, from)
		var b := minf(Route.START + (tile + 1) * Route.TILE, to)
		if b > a:
			draw_polyline(_stretch(a, b), LAND.get(Route.LAYOUT[tile].get_slice("_", 0), LAND.town), 170.0 * SCALE)
			var water := StreetSet.water_of(Route.LAYOUT[tile])
			if water != 0.0:
				draw_polyline(_stretch(a, b, water * 57.0), WATER, 58.0 * SCALE)
		tile += 1
	_houses(from, to)
	_turning()
	_road(from, to)
	for j in jams.jams:
		if j.at > from and j.at - 90.0 < to:
			var tail := maxf(j.at - (40.0 if j.level == 1 else 75.0), from)
			if tail >= to:
				continue
			var d := Route.LANE_INNER if Route.on_back(j.at) else (Route.LANE_INNER + Route.LANE_OUTER) * 0.5
			draw_polyline(_stretch(tail, minf(j.at, to), d), JAM[j.level], 7.0, true)
	for b in Route.BUMPS:
		if b > from and b < to:
			draw_line(_at(b, -Route.half_at(b)), _at(b, Route.half_at(b)), Color("2b2e34"), 2.5)
	for i in Route.LIGHTS.size():
		var s := Route.LIGHTS[i]
		if s > from and s < to and traffic.signs:
			var now := traffic.signs.lights_state(i)
			draw_line(_at(s, -Route.ROAD_HALF), _at(s, 0.0), LIGHTS[now], 3.0)
			draw_circle(_at(s, -Route.ROAD_HALF - 6.0), 4.5, LIGHTS[now])
	for c in traffic.cars:
		if c.node.visible and c.s > from and c.s < to:
			draw_circle(_flat(c.node.position), 2.2 if c.kind == "boda" else 3.2, Color("20242b"))
	for i in Route.STAGE_S.size():
		var s := Route.STAGE_S[i]
		if s + Route.BAY_HALF_LEN > from and s - Route.BAY_HALF_LEN < to:
			draw_line(_at(s - Route.BAY_HALF_LEN, Route.BAY_D), _at(s + Route.BAY_HALF_LEN, Route.BAY_D), Hud.YELLOW if i >= trip.next_stage or i == trip.at_stage else ROAD, 5.0)
	_pin()
	var up := PackedVector2Array([CAR_AT + Vector2(0, -11), CAR_AT + Vector2(8, 9), CAR_AT + Vector2(0, 5), CAR_AT + Vector2(-8, 9)])
	draw_colored_polygon(up, Color.WHITE)
	up.append(up[0])
	draw_polyline(up, Hud.INK, 1.5, true)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(1, 1, 1, 0.55), false, 3.0)


## Blocks beside the road, trees in the park. They only show how fast you move and what kind of place it is.
func _houses(from: float, to: float) -> void:
	for i in range(int(from / 26.0) + 1, int(to / 26.0)):
		var s := i * 26.0
		var kind := Route.LAYOUT[clampi(int((s - Route.START) / Route.TILE), 0, Route.LAYOUT.size() - 1)].get_slice("_", 0)
		var colour: Color = LAND.get(kind, LAND.town).lightened(0.14)
		for side in 2:
			if StreetSet.water_side(route, s) == side * 2 - 1:
				continue
			var odd := hash(i * 2 + side) % 100 / 100.0
			var p := _at(s, (32.0 + odd * 16.0) * (side * 2 - 1))
			if kind in ["park", "tea", "dry"]:
				draw_circle(p, 3.0 + odd * 3.0, colour)
			else:
				var half := Vector2(8.0 + odd * 4.0, 6.5 + odd * 2.0)
				draw_set_transform(p, player.yaw - route.yaw_at(s))
				draw_rect(Rect2(-half, half * 2.0), colour)
		draw_set_transform(Vector2.ZERO)


func _road(from: float, to: float) -> void:
	# A back road is narrower, so the line is drawn in pieces.
	var a := from
	for edge: float in [Route.BACK[0], Route.BACK[1], to]:
		var b := minf(edge, to)
		if b > a:
			draw_polyline(_stretch(a, b), ROAD, Route.half_at((a + b) * 0.5) * 2.0 * SCALE, true)
			a = b


## The way into the back road, as long as you can still take it.
func _turning() -> void:
	var after := trip.next_stage - 1
	if route.detour >= 0 or after >= Route.STAGE_S.size() - 1 or route.back_road(after).is_empty():
		return
	var s := Route.turn_off(after)
	if player.s > s:
		return
	draw_polyline(PackedVector2Array([_at(s, 0.0), _at(s + 8.0, -14.0), _at(s + 14.0, -34.0), _at(s + 18.0, -130.0)]), Color("b39a72"), Route.BACK_HALF * 2.0 * SCALE, true)


## Shows where the next stage is, held at the edge while it is still far.
func _pin() -> void:
	var next := mini(trip.next_stage, Route.STAGE_S.size() - 1)
	var s := minf(Route.STAGE_S[next], player.s + 190.0)
	var p := _at(s, Route.BAY_D).clamp(Vector2(16, 24), SIZE - Vector2(16, 12))
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(-7, -10), p + Vector2(7, -10)]), Hud.INK)
	draw_circle(p + Vector2(0, -13), 9.0, Hud.INK)
	draw_circle(p + Vector2(0, -13), 7.0, Hud.YELLOW)
	draw_circle(p + Vector2(0, -13), 2.8, Hud.INK)
