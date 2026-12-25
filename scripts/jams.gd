class_name Jams
extends Node3D
## Traffic jams. A jam is a point the traffic can only pass one car at a time, with a queue behind it.
## The main road jams more often. A back road is slow and rough, and now and then something blocks it too.

const REACH := 330.0          # the queue forms while it is still out of sight
const WAKE := 150.0
const EXTRA: Array[String] = ["car", "matatu", "suv", "car", "lorry", "matatu", "car", "matatu"]
# [cars in each lane, seconds between cars, words for the traffic report]
const LEVELS := [[0, 0.0, "moving well"], [4, 6.0, "slow"], [8, 10.0, "jammed"]]
const CONES := 5

var route: Route
var traffic: Traffic
var levels: Array[int] = []   # one per stretch between stages
var back_level := 0
var jams: Array[Dictionary] = []
var _extra: Array[Dictionary] = []


## Rolls the traffic for a trip. `quiet` is for conductor shifts and the first trips.
func plan(quiet: bool, busy: bool) -> void:
	levels.clear()
	back_level = 0
	for i in Route.STAGE_S.size() - 1:
		levels.append(0)
	if quiet:
		return
	for i in levels.size():
		var roll := randf() - (0.12 if busy else 0.0)
		if route_has_back(i):
			levels[i] = 2 if roll < 0.5 else 1 if roll < 0.75 else 0
		else:
			levels[i] = 1 if roll < 0.2 else 0
	back_level = 1 if randf() < 0.3 else 0


func route_has_back(i: int) -> bool:
	return not route.back_road(i).is_empty()


## Puts the queues on the road. Called again when the trip turns onto a back road.
func place(r: Route, t: Traffic) -> void:
	route = r
	traffic = t
	for c in get_children():
		c.queue_free()
	jams.clear()
	_extra.clear()
	for i in levels.size():
		var level := levels[i]
		var at := Route.STAGE_S[i + 1] - 75.0
		if i == route.detour:
			level = back_level
			at = Route.BACK[1] - 90.0
		if level == 0:
			continue
		for x in Route.LIGHTS:
			if at > x - 12.0 and at < x + 20.0:
				at = x - 14.0
		jams.append({"at": at, "level": level, "open": false, "next": [0.0, 0.0]})
		_roadworks(at)
	if jams.is_empty():
		return
	for kind in EXTRA:
		_extra.append(traffic.add_spare(kind))


func report(i: int) -> String:
	return LEVELS[levels[i]][2]


func step(p: Player) -> void:
	for j in jams:
		if not j.open and p.s > j.at - REACH and p.s < j.at - 60.0:
			j.open = true
			_fill(j, p)
		if p.s < j.at - WAKE:
			# The queue only starts to move once you can see it.
			for lane in 2:
				j.next[lane] = traffic.time + float(LEVELS[j.level][1]) * 0.6


## Lines cars up behind the narrow point, using those already on the road first.
func _fill(j: Dictionary, p: Player) -> void:
	var free: Array[Dictionary] = []
	for c in traffic.cars:
		if c.dir == 1 and c.kind != "boda" and not c.has("jam") and (c.s > p.s + 45.0 or c.s < p.s - 25.0):
			free.append(c)
	var lanes: Array = [Route.LANE_INNER] if Route.on_back(j.at) else [Route.LANE_OUTER, Route.LANE_INNER]
	var each: int = LEVELS[j.level][0]
	for lane: float in lanes:
		var s: float = j.at - 3.0
		for i in each:
			if free.is_empty() or s < p.s + 40.0:
				break
			var c: Dictionary = free.pop_back()
			c.s = s - c.length * 0.5
			s -= c.length + 2.6
			c.lane = lane
			c.d = lane
			c.v = 0.0
			c.push = 0.0
			c.jam = j


## Metres until this car must wait at the narrow point, or INF. Lets the first car of each lane through in turn.
func gate(c: Dictionary) -> float:
	if not c.has("jam"):
		return INF
	var j: Dictionary = c.jam
	var left: float = j.at - c.s - c.length * 0.5
	var lane := 0 if c.d < -4.5 else 1
	if left < 4.5 and traffic.time >= j.next[lane]:
		j.next[lane] = traffic.time + LEVELS[j.level][1] * randf_range(0.8, 1.2)
		c.erase("jam")
		return INF
	return maxf(left, 0.0)


## Barriers and cones on the centre side show why the traffic is stuck.
func _roadworks(at: float) -> void:
	var k := Kit.new()
	var plastic := Mats.plain("plastic", 0.4)
	var d := -0.55 if not Route.on_back(at) else 0.3
	for i in 3:
		var b := Basis(Vector3.UP, route.yaw_at(at + i * 2.4) + PI * 0.5)
		for stripe in 5:
			k.box(plastic, route.point(at + i * 2.4, d, 0.86) + b * Vector3(-0.8 + stripe * 0.4, 0, 0), Vector3(0.4, 0.26, 0.05), b, 0.5, Color("c9301f") if stripe % 2 == 0 else Color("e9e6dc"), false)
		for x: float in [-0.75, 0.75]:
			k.box(plastic, route.point(at + i * 2.4, d, 0.4) + b * Vector3(x, 0, 0), Vector3(0.07, 0.8, 0.07), b, 0.5, Color("55585c"), false)
	for i in CONES:
		var p := route.point(at - 3.0 - i * 3.2, d - 0.55 + i * 0.12, 0.0)
		k.cyl(plastic, p, p + Vector3(0, 0.62, 0), 0.17, 0.035, 9, Color("e0561b"))
		k.cyl(plastic, p + Vector3(0, 0.27, 0), p + Vector3(0, 0.41, 0), 0.115, 0.085, 9, Color("eeebe2"), 0.5, false)
	add_child(k.node())
