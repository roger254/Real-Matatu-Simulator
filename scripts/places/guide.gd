class_name Guide
extends Place
## The destination set on the map, the way there and the guidance while driving.
## Every place to drive to belongs to a stage, so a place is found by the name of its stage.
## In free roam any road that joins can be used. With passengers on board only the stages ahead count.

const TURN_COST := 150.0     # metres a turn round is worth, when two ways are compared
const COLOUR := Color("4ea6ff")
const KINDS := {"fuel": "Fuel", "repair": "Repair", "home": "Home", "garage": "Your garage", "property": "Your property", "yard": "Used vehicles", "stage": "Stage"}
# Where things stand: [which road of the city, which stage of it].
const HOMES := [[0, 4], [0, 3], [0, 1], [0, 4], [1, 4]]
const GARAGES := {"lockup": [0, 1], "yard": [0, 2], "depot": [0, 3], "service": [1, 2]}
const PROPERTY := {"kiosk": [0, 0], "money_shop": [0, 3], "car_wash": [0, 2], "flats": [0, 4], "station": [1, 3], "sacco": [0, 0]}
const YARD := [1, 1]

var to := {}                 # the place chosen, as spots() gives it, or nothing
var way := {}                # the way there from where the car is, as find() gives it
var arrived := {}            # the place just reached, until the car leaves the stage
var _label: Label
var _wait := 0


func save() -> Variant:
	return to.get("id", "")


func restore(data: Variant) -> void:
	to = {}
	if data is String:
		for x in spots(hub.career):
			if x.id == data:
				to = x


func setup() -> void:
	_label = CareerUi.text(hub.main.hud._game, "", 20, COLOUR.lightened(0.35))
	_label.add_theme_color_override("font_outline_color", Hud.INK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -380.0
	_label.offset_right = -24.0
	_label.offset_top = 328.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE


# ---- Places

static func _stage(at: Array) -> String:
	var names: Array = Route.ALL[Route.ALL.keys()[at[0]]].names
	return names[at[1]]


## Every place to drive to: {id, kind, name, stage}.
static func spots(c: Career) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(id: String, kind: String, name: String, stage: String) -> void:
		if not out.any(func(x: Dictionary) -> bool: return x.id == id):
			out.append({"id": id, "kind": kind, "name": name, "stage": stage})
	if c.home > 0:
		add.call("home", "home", Career.HOMES[c.home][0], _stage(HOMES[c.home]))
	for g: String in c.garages:
		add.call("garage:" + g, "garage", Career.GARAGES[g][0], _stage(GARAGES[g]))
	for p: String in c.property.filter(func(x: String) -> bool: return x != "station"):      # that one is listed with the fuel
		add.call("property:" + p, "property", Career.PROPERTY[p][0], _stage(PROPERTY[p]))
	if c.licensed:
		add.call("yard", "yard", "Used-vehicle yard", _stage(YARD))
	for id: String in Route.ALL:
		var names: Array = Route.ALL[id].names
		for i in names.size():
			var st := FuelPrices.station(id, i, 0)
			if not st.is_empty():
				add.call("fuel:" + names[i], "fuel", st.name if not FuelPrices.yours(c, names[i]) else "Your petrol station", names[i])
			if RepairShop.at_stage(id, i):
				add.call("repair:" + names[i], "repair", RepairShop.title(names[i]), names[i])
	for id: String in Route.ALL:
		for n: String in Route.ALL[id].names:
			add.call("stage:" + n, "stage", n, n)
	return out


# ---- Finding the way

## The way from a place on a road to a stage. s is measured from the first stage's end of the road, dir is 1 towards the last stage.
## {metres, turn: turn round first, legs: [{road, from, to}]}, or nothing when no road goes there.
static func find(road: String, s: float, dir: int, stage: String) -> Dictionary:
	var best := {}
	var r := MapData.road(road)
	var names: Array = Route.ALL[road].names
	var tries: Array = []
	for i in names.size():
		var last := i == 0 or i == names.size() - 1
		if names[i] == stage:
			tries.append([i, {"metres": 0.0, "legs": []}])
		elif last:
			var on := _onward(names[i], stage, [road])
			if not on.is_empty():
				tries.append([i, on])
	for t: Array in tries:
		var there: float = r.stage_s[t[0]]
		var turn := (there - s) * dir < -Route.BAY_HALF_LEN
		if not t[1].legs.is_empty():
			turn = (t[0] == 0) == (dir > 0)      # the ways on are at the end you drive towards
		var metres: float = absf(there - s) + t[1].metres
		if best.is_empty() or metres + (TURN_COST if turn else 0.0) < best.metres + (TURN_COST if best.turn else 0.0):
			best = {"metres": metres, "turn": turn, "legs": [{"road": road, "from": s, "to": there}] + t[1].legs}
	return best


## The shortest way from the end of a road to a stage, without using a road twice.
static func _onward(from: String, stage: String, used: Array) -> Dictionary:
	var best := {}
	for id: String in Route.ALL:
		var names: Array = Route.ALL[id].names
		if id in used or not from in [names[0], names[-1]]:
			continue
		var r := MapData.road(id)
		var start: float = r.stage_s[0 if names[0] == from else -1]
		var end := names.size() - 1 if names[0] == from else 0
		var tries: Array = []
		if stage in names:
			tries.append([names.find(stage), {"metres": 0.0, "legs": []}])
		var on := _onward(names[end], stage, used + [id])
		if not on.is_empty():
			tries.append([end, on])
		for t: Array in tries:
			var there: float = r.stage_s[t[0]]
			var metres: float = absf(there - start) + t[1].metres
			if best.is_empty() or metres < best.metres:
				best = {"metres": metres, "legs": [{"road": id, "from": start, "to": there}] + t[1].legs}
	return best


## The way from where the player is: on the road, or at the start of the next drive. "no" says why there is none.
func plan(spot: Dictionary) -> Dictionary:
	var m := hub.main
	var c := hub.career
	if m.state == m.MENU:
		var id := c.route_now()
		var back := c.way_back(id)
		var out := find(id, MapData.road(id).stage_s[-1 if back else 0], -1 if back else 1, spot.stage)
		if out.is_empty():
			return {"no": "No road goes there from here."}
		if out.legs.size() > 1 and is_equal_approx(out.legs[0].from, out.legs[0].to):
			out.legs.pop_front()      # it starts with another road from the same stage
			out.turn = false
		return out
	var route: Route = m.route
	var p: Player = m.player
	var last := Route.STAGE_S.size() - 1
	var names: Array = Route.ALL[route.id].names
	var i := names.find(spot.stage)
	var here := hub.turned(i, last)
	var out := find(route.id, MapData.main_s(route, p.s), -1 if route.reversed_trip else 1, spot.stage)
	if m.roam == null:
		var t: Trip = m.trip
		if i < 0:
			return {"no": "Not on this trip's road. Finish the trip, then drive there in free roam."}
		if here < t.next_stage and here != t.at_stage or here > t.last_stage:
			return {"no": "You have passed it, and the passengers want to go on. Drive there after this trip." if here < t.next_stage else "This trip ends before it."}
	if out.is_empty():
		return {"no": "No road goes there from here."}
	if out.legs.size() == 1 and i >= 0:
		# The real distance, also on a back road.
		out.metres = absf(Route.STAGE_S[here] - p.s)
		out.turn = Route.STAGE_S[here] < p.s - Route.BAY_HALF_LEN
	return out


## The nearest place of a kind that can be reached now, or nothing.
func nearest(kind: String) -> Dictionary:
	var best := {}
	var least := INF
	for x in spots(hub.career):
		if x.kind != kind:
			continue
		var w := plan(x)
		if not w.has("no") and w.metres + (TURN_COST if w.turn else 0.0) < least:
			least = w.metres + (TURN_COST if w.turn else 0.0)
			best = x
	return best


func go(spot: Dictionary) -> void:
	to = spot
	arrived = {}
	_wait = 0
	look()
	hub.save()


func clear() -> void:
	to = {}
	way = {}
	_label.text = ""
	hub.save()


func look() -> void:
	way = {} if to.is_empty() else plan(to)


# ---- On the road

static func far(metres: float) -> String:
	return "%.1f km" % (metres / 1000.0) if metres >= 995.0 else "%d m" % (roundi(metres / 10.0) * 10)


## What to do next, in a few words.
func advice() -> String:
	if way.is_empty() or way.has("no"):
		return ""
	if way.turn:
		return "Turn round when you can"
	if way.legs.size() > 1:
		var id: String = way.legs[0].road
		var names: Array = Route.ALL[id].names
		return "At %s, take %s" % [names[-1 if way.legs[0].to > way.legs[0].from else 0], Route.ALL[way.legs[1].road].road]
	return ""


func begin(_fresh: bool) -> void:
	arrived = {}
	_wait = 0
	_label.text = ""


func menu() -> void:
	_label.text = ""


func step(_dt: float) -> void:
	var t: Trip = hub.main.trip
	if t.at_stage < 0:
		arrived = {}
	if to.is_empty():
		_label.text = ""
		return
	_wait -= 1
	if _wait <= 0:
		_wait = 10
		look()
		var words := advice()
		_label.text = "" if way.has("no") else "%s  %s%s" % [to.name, far(way.metres), "\n" + words if words != "" else ""]
	if _label.text != "":
		hub.best._label.text = ""      # both stand under the mini map
	if t.at_stage >= 0 and hub.main.player.kmh() < 1.5 and hub.main.route.stage_name(t.at_stage) == to.stage:
		arrived = to
		hub.main.sfx.play("win")
		hub.say("You have arrived: %s" % to.name)
		clear()


## The way on at the end of the road that leads to the destination, or -1.
func pick(ways: Array[Dictionary]) -> int:
	if to.is_empty() or way.is_empty() or way.has("no"):
		return -1
	if way.turn:
		return ways.size() - 1
	if way.legs.size() < 2:
		return -1
	var next: Dictionary = way.legs[1]
	return ways.find_custom(func(w: Dictionary) -> bool: return w.road == next.road and w.back == (next.to < next.from))


## How far along the road being driven the blue line goes: a position on it, or -1 without one.
func until() -> float:
	if to.is_empty() or way.is_empty() or way.has("no") or way.turn:
		return -1.0
	if way.legs.size() > 1:
		return Route.STAGE_S[-1]
	var names: Array = Route.ALL[hub.main.route.id].names
	return Route.STAGE_S[hub.turned(names.find(to.stage), names.size() - 1)]


## What you came for is asked first, whatever else there is at the stage.
func offer() -> Dictionary:
	if arrived.is_empty():
		return {}
	match arrived.kind:
		"fuel": return hub.fuel.offer()
		"repair": return hub.repair.offer()
		"stage": return {}
	return hub.yours.ask(arrived)
