class_name MiniMap
extends Control
## The road around the car while driving. The way you face is up. Tap it for the area map.

signal tapped

var taken := Callable()       # whether a driving button stands at a place, which then gets the touch

const SIZE := Vector2(190, 212)
const SCALE := 0.72           # pixels for each metre
const CAR_AT := Vector2(95, 156)
const AHEAD := 260.0
const BEHIND := 100.0
const STEP := 8.0
const ROAD := Color("8f97a3")
static var LIGHTS: Dictionary:
	get: return {"red": Help.c("ff5a4d"), "amber": Help.c("ffb03a"), "green": Help.c("4fdc83")}
static var JAM: Array:
	get: return [Color.WHITE, Help.c("f08a32"), Help.c("e8483c")]

var route: Route
var player: Player
var traffic: Traffic
var jams: Jams
var trip: Trip
var guide: Guide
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
	if e is InputEventScreenTouch and e.pressed and is_visible_in_tree() and get_global_rect().has_point(e.position) \
			and not (taken.is_valid() and taken.call(e.position)):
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
			draw_polyline(_stretch(a, b), _look(Route.LAYOUT[tile].get_slice("_", 0))[0], 230.0 * SCALE)
			var water := StreetSet.water_of(Route.LAYOUT[tile])
			if water != 0.0:
				draw_polyline(_stretch(a, b, water * 27.0), MapDetail.SAND, 8.0 * SCALE)
				draw_polyline(_stretch(a, b, water * 85.0), MapDetail.WATER, 110.0 * SCALE)
		tile += 1
	_houses(from, to)
	_turning()
	_road(from, to)
	_way(from, to)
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
			draw_circle(_flat(c.node.position), 2.2 if c.kind == "boda" else 3.2, Color("20242b") if not is_same(c, traffic.manners.giver) else Color("8fe0ae"))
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


func _look(kind: String) -> Array:
	return MapDetail.LOOK.get("rongai" if kind == "back" else kind, MapDetail.LOOK.town)


## Side streets, buildings and trees. On the main road they are the ones on the area map.
func _houses(from: float, to: float) -> void:
	var way := -1.0 if route.reversed_trip else 1.0
	var here := MapData.main_s(route, player.s)
	var back := Route.on_detour(player.s)
	if back:
		here = player.s
		way = 1.0
	var a := here + (from - player.s) * way
	var b := here + (to - player.s) * way
	for k in range(int(minf(a, b) / MapDetail.PLOT), int(maxf(a, b) / MapDetail.PLOT) + 1):
		var s := player.s + ((k + 0.5) * MapDetail.PLOT - here) * way
		if s < from or s > to:
			continue
		var kind := Route.LAYOUT[clampi(int((s - Route.START) / Route.TILE), 0, Route.LAYOUT.size() - 1)].get_slice("_", 0)
		var look := _look(kind)
		var water := StreetSet.water_side(route, s)
		var turn := player.yaw - route.yaw_at(s)
		for side: float in [-1.0, 1.0]:
			if water == side:
				continue
			if MapDetail.street(kind, k):
				var edge := s - MapDetail.PLOT * 0.5 * way
				draw_line(_at(edge, 12.0 * side), _at(edge, 150.0 * side), look[1], 4.5)
			if look[2] > 0:
				draw_line(_at(s - 13.0, 62.0 * side), _at(s + 13.0, 62.0 * side), look[1], 4.0)
			for row in 3:
				var x := MapDetail.plot(route.id + ("back" if back else ""), kind, k, int(-side * way), row)
				if x.gap:
					continue
				var p := _at(s, MapDetail.ROWS[row] * side)
				if kind in MapDetail.WILD:
					draw_circle(p, 3.5 + x.odd * 4.5, x.shade)
				else:
					var half := Vector2(x.deep, x.long) * 0.5 * SCALE
					draw_set_transform(p, turn)
					draw_rect(Rect2(-half, half * 2.0), x.shade)
					draw_rect(Rect2(-half, Vector2(half.x, half.y * 2.0)), x.shade.darkened(0.2))
					draw_set_transform(Vector2.ZERO)


func _road(from: float, to: float) -> void:
	# A back road is narrower, so the line is drawn in pieces.
	var a := from
	for edge: float in [Route.BACK[0], Route.BACK[1], to]:
		var b := minf(edge, to)
		if b > a:
			draw_polyline(_stretch(a, b), ROAD, Route.half_at((a + b) * 0.5) * 2.0 * SCALE, true)
			_dirt(a, b)
			a = b


## Dirt under the wheels is brown on the map too.
func _dirt(from: float, to: float) -> void:
	var tile := maxi(int((from - Route.START) / Route.TILE), 0)
	while tile < Route.LAYOUT.size() and Route.START + tile * Route.TILE < to:
		var a := maxf(Route.START + tile * Route.TILE, from)
		var b := minf(Route.START + (tile + 1) * Route.TILE, to)
		if b > a and Route.LAYOUT[tile].get_slice("_", 0) in ["dry", "back"]:
			draw_polyline(_stretch(a, b), Color("94703f"), Route.half_at((a + b) * 0.5) * 2.0 * SCALE, true)
		tile += 1


## The blue line to the destination, along the side of the road you drive on.
func _way(from: float, to: float) -> void:
	var end := guide.until() if guide else -1.0
	if end < player.s + 1.0:
		return
	draw_polyline(_stretch(maxf(player.s, from), minf(end, to), -2.5), Guide.COLOUR, 6.0, true)
	if end < to and guide.way.legs.size() == 1:
		var p := _at(end, Route.BAY_D)
		draw_line(p, p + Vector2(0, -26), Color.WHITE, 2.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -27), p + Vector2(17, -21), p + Vector2(0, -14)]), Guide.COLOUR)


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
