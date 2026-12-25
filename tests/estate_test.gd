extends SceneTree
## Checks the large things to buy: godot --headless --path . -s tests/estate_test.gd [-- DIR for pictures, needs a screen]

const SAVE := "user://estate_test.json"

var bad := 0


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func rich() -> Career:
	DirAccess.remove_absolute(SAVE)
	var c := Career.new(SAVE)
	c.load_save()
	c.licensed = true
	c.opened = true
	c.stage = "owner"
	c.trips = 100
	c.repairs = 3
	c.standing.xp = Standing.xp_for(9)
	c.garages = ["lockup", "yard", "depot"]
	c.home = 3
	for i in 5:
		c._add_car(CarData.FIRST, 10.0)
	c.active = c.cars[0].uid
	for i in range(1, 5):
		c.staff.append({"uid": 900 + i, "name": "Tito", "role": "driver", "skill": 3, "habit": "careful", "ask": 300, "wage": 300, "mood": 80.0, "car": c.cars[i].uid, "done": 5, "lessons": 0})
	c.money = 2000000
	return c


func _initialize() -> void:
	Career.test_path = SAVE
	var c := rich()
	var car := c.active_car()

	# The petrol station.
	var fuel := c.trip_fuel(car)
	var crews := c.empire.fuel(c, c.cars[1])
	ok(c.buy_property("station") and absi(c.trip_fuel(car) * 2 - fuel) <= 20 and absi(c.empire.fuel(c, c.cars[1]) * 2 - crews) <= 2, "your station halves the price of fuel for you and the crews")
	var days := range(60)
	var pay := days.map(func(d: int) -> int:
		c.standing.days = d
		return Estate.income(c, "station"))
	var prices := days.map(func(d: int) -> float: return FuelPrices.price(d))
	ok(pay.min() > 0 and pay.find(pay.max()) == prices.find(prices.max()) and pay.max() > pay.min() * 1.5, "it earns most when fuel is dear (%d to %d)" % [pay.min(), pay.max()])

	# The SACCO office.
	c.empire.turf.share = {"kasarani": 60.0, "rongai": 40.0}
	ok(Estate.fee(c) == Career.SACCO_FEE and c.buy_property("sacco") and Estate.fee(c) == 0, "your own SACCO asks no fee")
	ok(Estate.income(c, "sacco") == 100 * Estate.MEMBERS, "members pay by your share of the roads")
	c.empire._here = ""
	c.staff.clear()
	c.empire.after_round(c)
	ok(c.empire.turf.of("rongai") == 40.0, "the roads no longer slip back")

	# The service garage.
	c = rich()
	var room := c.places()
	c.cars[1].wear = 60.0
	var bill := c.repair_cost(c.cars[1])
	c._crews_work()
	ok(c.cars[1].wear > 60.0, "without it a crew wears its matatu out")
	c.cars[1].wear = 60.0
	ok(c.buy_garage("service") and c.places() == room + 6 and c.repair_cost(c.cars[1]) * 2 == bill, "the service garage has room for 6 and halves repairs")
	c._crews_work()
	ok(c.cars[1].wear < 10.0 and c.cars[0].wear == 10.0, "it mends the crews' matatus by itself, not the one you drive")
	c.cars[1].wear = 60.0
	ok(Estate.service(c, c.cars[1]) == bill / 2, "and the bill is paid from what they earn")

	# The villa.
	c._add_car("sungura", 5.0)
	c._add_car("mzee", 5.0)
	c.active = c.cars[0].uid
	ok(Estate.visitors(c) == 0 and c.buy_home() and c.home == Estate.VILLA and Estate.visitors(c) == 2 * Estate.VISITORS, "visitors pay to see restored cars at the villa")
	c.restoring._missing[c.cars[-1].uid] = ["Grille"]
	ok(Estate.on_show(c) == 1, "but not one that misses parts")
	ok(not c.buy_home(), "there is no larger home")
	ok(Dream.valid("home:4"), "the villa can be a dream")

	# What it all pays, against the price.
	c.buy_property("station")
	c.buy_property("sacco")
	ok(Estate.owned(c) == Estate.LARGE, "all four are owned")
	c.store()
	var again := Career.new(SAVE)
	again.load_save()
	ok(Estate.owned(again) == Estate.LARGE, "and saved")
	var ids := Guide.spots(c).map(func(x: Dictionary) -> String: return x.id)
	ok("home" in ids and "garage:service" in ids and "property:sacco" in ids, "they are on the map")
	ok(Guide.spots(c).any(func(x: Dictionary) -> bool: return x.kind == "fuel" and x.name == "Your petrol station"), "your station is among the fuel stations")
	for city: String in Route.CITIES:
		c._in_city(city)
		ok(Guide.spots(c).any(func(x: Dictionary) -> bool: return x.name == "Your petrol station"), "in %s too" % city)
	c._in_city("nairobi")

	# Another city.
	c.empire.turf.won = ["kasarani", "rongai"]
	ok(c.empire.cities.move(c, "mombasa", "hands") and Estate.owned(c) == 0 and c.empire.cities.sends() == Cities.SENDS + Cities.ESTATE * Estate.LARGE, "what you leave behind goes on paying")
	again.load_save()
	ok(again.empire.cities.sends() == c.empire.cities.sends(), "also after a restart")
	c._in_city("nairobi")

	await _drive()
	DirAccess.remove_absolute(SAVE)
	print("DONE %d wrong" % bad)
	quit(1 if bad else 0)


func snap(name: String) -> void:
	var dir := OS.get_cmdline_user_args()
	if dir.is_empty():
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir[0], name], 0.9)


func _drive() -> void:
	var c := rich()
	c.rename(c.cars[0].uid, "Malaika")
	c.empire.turf.share = {"kasarani": 66.0, "rongai": 61.0, "limuru": 20.0}
	c.store()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	c = main.career
	main.career_ui.open("property")
	await process_frame
	main.career_ui._scroll.scroll_vertical = 125
	await snap("e1_villa")
	main.career_ui._scroll.scroll_vertical = 9999
	await snap("e2_large")
	c.buy_home()
	c._add_car("sungura", 5.0)
	c.active = c.cars[0].uid
	for id: String in ["station", "sacco"]:
		c.buy_property(id)
	c.buy_garage("service")
	main.career_ui.open("property")
	await snap("e3_yours")
	main.career_ui.open("buy")
	await process_frame
	main.career_ui._scroll.scroll_vertical = 9999
	await snap("e4_garages")
	main.area.tab = "go"
	main.area.open()
	await snap("e5_map")
	main.area.close()
	for x in Guide.spots(c):
		if x.id == "fuel:Bomas":
			main.places.guide.go(x)
	main.career_ui.work_pressed.emit("roam")
	while main.state != main.DRIVING:
		await process_frame
	for i in 12:
		await physics_frame
	var words: Array = main.places.props.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)
	ok(words.any(func(t: String) -> bool: return t.begins_with("Malaika Fuel")), "the sign at your station has your name")
	print("     on %s, signs: %s" % [main.route.id, words])
	var at: float = Route.STAGE_S[main.places.turned(3, 4)] - 31.0
	main.player.s = at
	main.player.position = main.route.point(at, main.player.d)
	main.player.yaw = main.route.yaw_at(at)
	for i in 200:
		await physics_frame
	await snap("e6_station")
	main.queue_free()
	await process_frame
