extends SceneTree
## The used-vehicle yard and the parts of the hidden cars: godot --headless --path . -s tests/yard_test.gd

var _bad := 0


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://yard_test.json"
	_yard()
	_parts()
	await _game()
	print("yard: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


func _fresh() -> Career:
	DirAccess.remove_absolute(Career.test_path)
	var c := Career.new()
	c.money = 500000
	c.home = 3
	c.licensed = true
	c.trust = 5
	c.rng.seed = 4
	return c


func _yard() -> void:
	var c := _fresh()
	var y := c.yard
	y.stock(c)
	ok(y.offers.size() == 3 and y.offers.all(func(o: Dictionary) -> bool: return o.price > 5000 and o.price < c.price(o.id)), "three cars, all cheaper than new")
	var faults := 0
	for i in 200:
		y.offers.clear()
		y.left = 0
		y.stock(c)
		faults += y.offers.filter(func(o: Dictionary) -> bool: return o.fault != "").size()
	ok(faults > 300 and faults < 420, "a bit more than half hide something: %d of 600" % faults)
	var o: Dictionary = y.offers[0]
	o.fault = "engine"
	var asked: int = o.price
	ok(y.check(o, "under") == UsedYard.CHECKS.under[1] and not UsedYard.found(o), "looking under it doesn't show a bad engine")
	ok(y.check(o, "listen") == UsedYard.FAULTS.engine[2] and UsedYard.found(o), "listening does")
	y.bargain(c, o)
	ok(o.price <= asked - UsedYard.fix_cost(o.id, "engine"), "a fault you found pays for its repair")
	while o.patience > 0:
		y.bargain(c, o)
	var last: int = o.price
	ok(y.bargain(c, o) == "" and y.check(o, "papers") == "" and o.price == last, "patience runs out")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.yard.offers.size() == 3 and again.yard.offers[0].price == last and again.yard.offers[0].seen == ["under", "listen"], "the yard is saved")
	ok(not c.buy_used(o.duplicate().merged({"price": 1}, true)), "the price can't be made up")
	var had := c.money
	ok(c.buy_used(o) and c.money == had - last and c.is_owner() and y.offers.size() == 2, "you can buy it")
	var car := c.cars[0]
	ok(y.fault(car.uid) == "engine" and c.logbook.of(car.uid).owners == o.owners, "its past comes with it")
	var slow: float = c.mods(car).accel
	var cheap := c.value(car)
	ok(c.fix_fault(car.uid) and c.mods(car).accel > slow and c.value(car) > cheap and not c.fix_fault(car.uid), "putting it right helps")
	var two: Dictionary = y.offers[0]
	two.fault = "brakes"
	c.buy_used(two)
	var bad := c.cars[1]
	c.active = bad.uid
	ok(y.fault(bad.uid) == "" and c.mods(bad).brake < 1.0, "a fault you missed stays quiet, but it is there")
	y.after_trip(c)
	ok(y.after_trip(c).size() == 1 and y.fault(bad.uid) == "brakes", "after two trips it shows")
	y.after_trip(c)
	ok(y.offers.is_empty() and y.left == 0, "other cars come after three trips")
	c.sell_car(bad.uid)
	ok(y.save().faults.is_empty(), "selling it ends the trouble")
	for junk: Variant in [null, 4, {"offers": 3, "faults": []}, {"offers": [{"id": "umeme"}, {"id": "nyota", "fault": "x"}, 5, {"id": "nyota", "fault": "", "price": 9000.0, "seen": 3}], "left": "x"}]:
		y.restore(junk, c.cars)
	ok(y.offers.size() == 1 and y.offers[0].seen == [], "a broken save does no harm")
	ok(YardUi.engine("engine").data != YardUi.engine("").data and YardUi.engine("gears").data != YardUi.engine("").data, "a bad engine sounds different")


func _parts() -> void:
	for id in CarData.hidden_ids():
		var good: bool = Restoration.PARTS.has(id)
		for p: Array in Restoration.PARTS.get(id, []):
			good = good and Route.ALL.has(p[1]) and p[2] > 0 and p[2] < Route.ALL[p[1]].names.size() - 1
		ok(good, "every part of %s lies beside a stage" % id)
	var c := _fresh()
	c.car_found("dhahabu")
	var car := c.cars[0]
	ok(c.active == -1 and not c.drive_car(car.uid) and not c.can_work(car), "Dhahabu can't go anywhere yet")
	ok(c.restoring.on_road(c, "kasarani", false).size() == 1 and c.restoring.on_road(c, "kasarani", true).is_empty(), "one part on the way to Kasarani")
	var cheap := c.value(car)
	c.part_found(car.uid, "Crown")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.restoring.missing(car.uid) == ["Gold rims", "Sound system", "Engine"], "the search is saved")
	ok(c.order_part(car.uid, "Engine") and not c.order_part(car.uid, "Engine"), "Otis finds one for money")
	c.part_found(car.uid, "Gold rims")
	ok(c.part_found(car.uid, "Sound system").contains("runs again") and c.drive_car(car.uid) and c.value(car) > cheap, "with every part it runs again")
	# A career from before this was in the game.
	c = _fresh()
	c.held = ["mzee"]
	c.found = ["mzee"]
	c._add_car("umeme", 10.0)
	c.home = 0
	c.store()
	var f := FileAccess.open(Career.test_path, FileAccess.READ)
	var old: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	old.erase("restoring")
	f = FileAccess.open(Career.test_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	again = Career.new()
	again.load_save()
	again.home = 3
	again._place_held()
	ok(again.cars.size() == 2 and again.cars.all(func(x: Dictionary) -> bool: return again.restoring.whole(x.uid)), "cars found earlier stay complete")
	c.restoring.restore({"missing": {str(c.cars[0].uid): ["Turbo", "Moon", 4]}, "free": [3]}, c.cars, [])
	ok(c.restoring.missing(c.cars[0].uid) == ["Turbo"], "made-up parts are thrown away")


func _game() -> void:
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.trust = 5
	c.money = 300000
	c.home = 3
	c.trips = 4
	c._add_car("matatu_14", 0.0)
	c.car_found("sungura")
	main._on_work("drive")
	for i in 3:
		await physics_frame
	ok(main.parts.placed.size() == 1 and main.parts.placed[0].part == "Carburettor", "the carburettor stands by the road")
	main.player.s = main.parts.placed[0].s
	main.player.d = -6.2
	main.player.speed = 0.0
	for i in 5:
		main.parts.step(0.2, main.player)
	ok(main.parts.placed.is_empty() and c.restoring.missing(c.cars[1].uid) == ["Fan belt"], "stopping beside it picks it up")
	main._menu()
	for page: String in ["buy", "garage"]:
		main.career_ui.open(page)
		await process_frame
	main.garage.open(c.cars[1].uid)
	ok(main.garage.shown(c.cars[1]).paint == "brown", "it stands in primer until it is done")
	main.garage.close()
