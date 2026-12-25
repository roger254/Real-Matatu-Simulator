class_name Turf
extends RefCounted
## Who holds each route. Good trips take passengers from the other SACCOs; whoever has most gets the best bay at every stage.

const RIVALS := ["Upepo Line", "Tausi Movers", "Radi Express"]
const SPLIT := [0.45, 0.33, 0.22]   # how the rest is shared among them
const CROWN := 60.0          # the share at which a route is won for good
const SLIP := 0.5            # lost each round on a route nobody of yours is driving
const BAY := 2               # more people waiting for whoever leads
const LEAD_PAY := 1.1        # and more fares for the crews there

var share := {}              # route -> 0 to 100
var won: Array = []          # routes that have been won once


func of(road: String) -> float:
	return share.get(road, 0.0)


## [name, share] of everyone on a route, the biggest first.
func table(road: String, mine: String, left_us: Array[String]) -> Array:
	var out: Array = [[mine, of(road), true]]
	for i in RIVALS.size():
		var who: String = RIVALS[i]
		# Someone who left the player unhappy runs the smallest line.
		if i == RIVALS.size() - 1 and not left_us.is_empty():
			who = "%s's own line" % left_us[-1]
		out.append([who, (100.0 - of(road)) * SPLIT[i], false])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


func leads(road: String) -> bool:
	return of(road) > (100.0 - of(road)) * float(SPLIT[0])


func led() -> int:
	return share.keys().filter(leads).size()


## The more you hold, the harder the next passenger is to win.
func _take(c: Career, road: String, points: float) -> void:
	var led_before := leads(road)
	share[road] = clampf(of(road) + points * (1.0 - of(road) / 100.0), 0.0, 100.0)
	if leads(road) and not led_before:
		c.news.append("You lead the road to %s! The best bay at every stage is yours, and %d more people wait there." % [Route.ALL[road].name, BAY])
	if of(road) >= CROWN and not road in won:
		won.append(road)
		c.money += prize(road)
		c.news.append("%s belongs to you: %d%% of everyone who travels. The SACCO pays you %s." % [Route.ALL[road].name, int(CROWN), CareerUi.ksh(prize(road))])


static func prize(road: String) -> int:
	return 5000 + 1000 * Standing.level_needed(road)


## The player's own trip counts most, and a good one twice as much as a bad one.
func after_trip(c: Career, r: Dictionary, road: String) -> void:
	if r.get("carried", 0) == 0:
		return
	var points := 1.5
	points += 1.0 if r.comfort >= 90.0 else 0.0
	points += 1.0 if r.get("stages", 0) > 0 and r.get("stages_on_time", 0) >= r.stages else 0.0
	_take(c, road, points)


## Crews on the road hold and win a little. Roads without anybody slip back, but only while the player is working.
func after_crews(c: Career, roads: Dictionary) -> void:
	for road: String in roads:
		_take(c, road, roads[road] * 0.1)


func after_round(here: String, roads: Dictionary) -> void:
	for road: String in share:
		if road != here and not roads.has(road):
			share[road] = maxf(0.0, of(road) - SLIP)


func save() -> Dictionary:
	return {"share": share, "won": won}


func restore(data: Variant) -> void:
	share.clear()
	won.clear()
	var d: Dictionary = data if data is Dictionary else {}
	for id: String in Route.ALL:
		var v: Variant = FleetBoard._part(d, "share").get(id)
		if v is float:
			share[id] = clampf(v, 0.0, 100.0)
		if d.get("won") is Array and id in d.won:
			won.append(id)


# ---- On the road

## A yellow board at the front of every stage on a road the player leads.
static func add_bays(world: Node3D, route: Route, name: String) -> void:
	var k := Kit.new()
	var steel := Mats.plain("steel", 0.42, 0.75)
	var paint := Mats.plain("bay_board", 0.6, 0.0)
	for s in Route.STAGE_S:
		var at := s + Route.BAY_HALF_LEN - 8.0
		var basis := Basis(Vector3.UP, route.yaw_at(at))
		var post := route.point(at, -13.4)
		k.cyl(steel, post, post + Vector3(0, 3.0, 0), 0.05, 0.05, 7, Color("5c6166"))
		k.box(paint, post + Vector3(0, 2.9, 0), Vector3(2.3, 0.95, 0.07), basis, 0.5, Color("f2b81f"), false)
		var l := Label3D.new()
		l.text = "BAY 1\n" + name.to_upper()
		l.font_size = 40
		l.pixel_size = 0.0065
		l.modulate = Color("1d1a12")
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.visibility_range_end = 90.0
		l.transform = Transform3D(basis, post + basis * Vector3(0, 2.9, 0.05))
		world.add_child(l)
	world.add_child(k.node())
