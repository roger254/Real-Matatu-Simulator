class_name Roam
extends RefCounted
## Free roam: driving your own car along any road on the map, with no passengers and no clock.
## The world holds one road at a time, so going onto another one, or turning round, builds it while the screen is dark.

const DAY := 300.0            # seconds of daylight before the evening, and the other way round
const WARN := 70.0            # metres before the last stage at which the ways on are offered

var road := Route.FIRST
var back := false             # driving towards the first stage of the road
var side := -1                # the back road being driven, counted as Route does
var at := 0.0                 # where on the road the car comes out, 0 for the first stage
var evening := false
var metres := 0.0
var time := 0.0
var offences: Array = []
var fines := 0
var fuel := 0                 # paid at the pumps
var knocks := 0
var damage := 0.0           # wear from holes hidden by rain, in points


## Every way on from the end of the road: {road, back, text}. Turning round is always the last one.
static func ways(route: Route) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var here := route.stage_name(Route.STAGE_S.size() - 1)
	for id: String in Route.ALL:
		if id == route.id:
			continue
		var names: Array = Route.ALL[id].names
		if names[0] == here:
			out.append({"road": id, "back": false, "text": "On to %s" % names[-1]})
		elif names[-1] == here:
			out.append({"road": id, "back": true, "text": "On to %s" % names[0]})
	out.append({"road": route.id, "back": not route.reversed_trip, "text": "Turn round"})
	return out


func take(way: Dictionary) -> void:
	road = way.road
	back = way.back
	side = -1
	at = 0.0


## Turns round on the spot, also on a back road.
func turn_round(route: Route, s: float) -> void:
	road = route.id
	back = not route.reversed_trip
	side = -1
	var here := Route.STAGE_S.duplicate()
	var last := here.size() - 1
	var on := Route.on_detour(s)
	var t := (s - Route.BACK[0]) / maxf(Route.BACK[1] - Route.BACK[0], 1.0)
	if on:
		side = last - 1 - route.detour
	elif route.detour >= 0:
		# The other way is planned without the back road, so measure along the main road.
		if s >= Route.BACK[1]:
			s -= route._shift
		Route.use(route.id, route.reversed_trip)
		here = Route.STAGE_S.duplicate()
	Route.new(back, road, side)
	var there := Route.STAGE_S
	if on:
		at = lerpf(Route.BACK[1], Route.BACK[0], t)
	elif s <= here[0]:
		at = there[last] + here[0] - s
	elif s >= here[last]:
		at = there[0] - (s - here[last])
	else:
		for i in last:
			if s <= here[i + 1]:
				at = remap(s, here[i], here[i + 1], there[last - i], there[last - 1 - i])
				break
	at = clampf(at, 20.0, Route.LENGTH - 30.0)


## Adds up a stretch before its road is taken away.
func note(trip: Trip, hurt: float) -> void:
	damage += hurt
	offences.append_array(trip.rules.caught)
	fines += trip.fines()
	knocks += trip.knocks


func step(dt: float, p: Player) -> void:
	metres += absf(p.speed) * dt
	time += dt


func is_evening() -> bool:
	return evening != (int(time / DAY) % 2 == 1)
