class_name HiddenCars
extends Node3D
## Rare cars parked just past a stage. Stopping beside one finds it.

signal car_found(id: String)

const PAST_STAGE := 25.0     # clear of the bay, and street parking keeps out of here
const SIDE := -11.2
const REACH := 7.0
const HOLD := 0.8            # seconds stopped beside it

var placed := {}             # id -> position along the road
var _cars := {}              # id -> the car standing there
var _held := 0.0


func setup(route: Route, trips: int, found: Array) -> void:
	for c in get_children():
		c.queue_free()
	placed.clear()
	_cars.clear()
	_held = 0.0
	for id: String in CarData.SPOTS:
		var spot: Dictionary = CarData.SPOTS[id]
		var road: String = spot.get("route", Route.FIRST)
		if (road if Route.ALL.has(road) else Route.FIRST) != route.id or id in found or trips < spot.trips or spot.evening != route.reversed_trip:
			continue
		var s: float = Route.STAGE_S[spot.stage + int(not Route.ALL.has(road))] + PAST_STAGE
		var car := Vehicles.player_car(id)
		car.position = route.point(s, SIDE)
		car.rotation.y = route.yaw_at(s)
		add_child(car)
		placed[id] = s
		_cars[id] = car


func step(dt: float, p: Player) -> void:
	var near := ""
	for id: String in placed:
		if absf(p.s - placed[id]) < REACH and p.d < -4.5:
			near = id
	if near == "" or absf(p.speed) > 0.6:
		_held = 0.0
		return
	_held += dt
	if _held >= HOLD:
		_held = 0.0
		placed.erase(near)
		_cars[near].queue_free()
		car_found.emit(near)
