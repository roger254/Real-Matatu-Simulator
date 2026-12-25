class_name Places
extends Node3D
## Everything to do along the road besides carrying passengers. main calls begin, step, finish and menu;
## each feature is a Place in its own file, and career.roadside keeps what they save.

var main: Node
var career: Career
var card: PlaceCard
var fuel := FuelPrices.new()
var inspection := Inspection.new()
var stickers := Stickers.new()
var panya := PanyaRoutes.new()
var mending := RoadMending.new()
var stages := StageUpgrades.new()
var breakdown := Breakdowns.new()
var help := RoadHelp.new()
var best := BestTrip.new()
var tests := SkillTests.new()
var guide := Guide.new()
var repair := RepairShop.new()
var yours := YourPlaces.new()
var all: Array[Place] = []
var props: Node3D            # what the features put on the current road
var playing := false          # false during conductor shifts and for the test driver


func setup(m: Node) -> void:
	main = m
	career = m.career
	card = PlaceCard.new()
	card.clear = main.hud.clear_x
	card.above = main.hud._offer
	main.hud._game.add_child(card)
	for id: String in ["breakdown", "help", "best", "guide", "panya", "mending", "fuel", "repair", "stages", "stickers", "inspection", "tests", "yours"]:
		var f: Place = get(id)
		f.key = id
		f.hub = self
		all.append(f)
		f.restore(career.roadside.get(id))
	for f in all:
		f.setup()


func begin(conducting: bool, fresh := true) -> void:
	playing = not conducting
	if props:
		props.queue_free()
	props = Node3D.new()
	add_child(props)
	card.ask({})
	best.leave()
	for f in all:
		if (playing and tests.running < 0) or f == stages:
			f.begin(fresh)


func step(dt: float) -> void:
	if tests.running >= 0:
		tests.step(dt)
		card.ask(tests.offer() if tests.running >= 0 else {})
		return
	var ask := {}
	for f in all:
		f.step(dt)
		if ask.is_empty():
			ask = f.offer()
	# Offices and workshops are shut at night. By day the question moves aside for a passenger's card.
	var t: Trip = main.trip
	var taken: bool = t.riders != null and t.riders._panel != null and t.riders._panel.visible or t.extras.any(func(x: TripExtra) -> bool: return x.on_left())
	card.aside(taken)
	card.ask(fuel.offer() if main.night_shift else ask)     # the pumps are open all night


func finish(r: Dictionary) -> void:
	r.get_or_add("extra", [])
	for f in all:
		f.finish(r)


func menu() -> void:
	for f in all:
		f.menu()


func save() -> void:
	for f in all:
		career.roadside[f.key] = f.save()
	career._done()


## Takes money from the savings, or says there is not enough.
func pay(cost: int) -> bool:
	if career._spend(cost):
		return true
	main.hud.say("You need KSh %s" % Career.cash(cost), false)
	return false


func say(text: String, good := true) -> void:
	main.hud.say(text, good)


## The trip number of a stage or stretch counted from the start of the route, and the other way round.
func turned(i: int, last: int) -> int:
	return last - i if main.route.reversed_trip else i


## A painted board with words, facing the traffic.
func board(s: float, d: float, words: String, colour: Color, ink := Color.WHITE, size := Vector2(2.3, 1.3), high := 2.6) -> void:
	var r: Route = main.route
	var b := Basis(Vector3.UP, r.yaw_at(s))
	var at := r.point(s, d, StreetSet.ground(r, s))
	var k := Kit.new()
	var paint := Mats.plain("place_paint", 0.6)
	for x: float in [-0.4, 0.4]:
		k.cyl(Mats.plain("place_steel", 0.4, 0.6), at + b * Vector3(x * size.x, 0, 0), at + b * Vector3(x * size.x, high, 0), 0.045, 0.045, 7, Color("6d7277"))
	k.box(paint, at + Vector3(0, high, 0), Vector3(size.x, size.y, 0.08), b, 0.5, Color("ece8dc"), false)
	k.box(paint, at + b * Vector3(0, high, 0.012), Vector3(size.x - 0.1, size.y - 0.1, 0.08), b, 0.5, colour, false)
	props.add_child(k.node())
	var l := Label3D.new()
	l.text = words
	l.font_size = 72
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.transform = Transform3D(b, at + b * Vector3(0, high, 0.06))
	l.visibility_range_end = 90.0
	props.add_child(l)
