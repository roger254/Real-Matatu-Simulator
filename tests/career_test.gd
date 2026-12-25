extends SceneTree
## Career rules: godot --headless --fixed-fps 60 -s tests/career_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func fresh(money := 0) -> Career:
	Career.test_path = "user://career_test.json"
	DirAccess.remove_absolute(Career.test_path)
	var c := Career.new()
	c.rng.seed = 5
	c.money = money
	c.new_hopefuls()
	return c


func trip(fares := 1700, offences := [], comfort := 95.0) -> Dictionary:
	var fines := 0
	for o in offences:
		fines += o.fine
	return {"fares": fares, "tips": 200, "fines": fines, "offences": offences, "comfort": comfort, "target": 1200, "knocks": 1, "carried": 25, "time": 200.0}


func _initialize() -> void:
	_climb()
	_buying()
	_record()
	_garages()
	_crews()
	_saving()
	_speeds()
	var t := Trip.timetable([100.0, 900.0, 2400.0] as Array[float])
	ok(t == ([0.0, 95.0, 260.0] as Array[float]), "the timetable follows the distance between stages of any route")
	var late := Career.new("user://career_test_time.json")
	late.licensed = true
	var paid := late.finish_trip({"fares": 1300, "tips": 0, "fines": 0, "comfort": 90.0, "target": 1200, "on_time": 175})
	ok(late.money == 275 and paid.bill.any(func(b: Array) -> bool: return b[0].begins_with("On-time pay") and b[1] == 175), "on-time pay is on the bill and in the savings")
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _climb() -> void:
	var c := fresh()
	ok(not c.can_drive(), "a newcomer can't drive")
	ok(not c.pay_for_licence(), "no licence without money")
	ok(c.finish_shift(1.0, 40) == 340 and c.finish_shift(0.0, 0) == 200, "shift pay runs from 200 to 300 plus bonus")
	var n := 2
	while c.money < Career.LICENCE_COST:
		c.finish_shift(0.7, 20)
		n += 1
	print("     shifts to the licence: %d" % n)
	ok(n >= 5 and n <= 9, "licence takes 5 to 9 shifts")
	ok(c.pay_for_licence() and c.can_drive() and c.stage == "driver", "licence makes you a driver")
	n = 0
	while c.why_not_buy(CarData.FIRST, true) != "" and n < 100:
		c.finish_trip(trip())
		n += 1
	print("     trips to the first matatu: %d" % n)
	ok(n >= 12 and n <= 24, "first matatu takes 12 to 24 trips")


func _buying() -> void:
	var c := fresh(10000)
	c.licensed = true
	ok(not c.buy_car(CarData.FIRST, true), "the SACCO wants good trips first")
	c.trust = 5
	ok(c.buy_car(CarData.FIRST, true) and c.money == 0, "deposit buys the first matatu")
	var car := c.active_car()
	ok(car.loan == 15000 and car.pay == 300, "loan is 50 payments of 300")
	var r := c.finish_trip(trip())
	ok(r.net == 1700 + 200 - 300 - 150 - 300, "owner pays fuel, SACCO and loan, keeps the rest (%d)" % r.net)
	ok(car.loan == 14700 and car.wear > 25.0, "loan goes down, wear goes up")
	c.money = 0
	c.finish_trip(trip(100, []))
	ok(c.money >= 0 and car.missed == 1 and car.loan == 14750, "a missed payment costs a late fee, not the matatu")
	c.money = 3000
	ok(c.upgrade(car.uid, "engine") and c.money == 0 and c.mods(car).accel > 1.0, "engine upgrade is paid for and works")
	ok(not c.upgrade(car.uid, "engine"), "no upgrade without money")
	c.money = 99999
	c.upgrade(car.uid, "engine")
	c.upgrade(car.uid, "engine")
	ok(not c.upgrade(car.uid, "engine"), "three levels at most")
	car.wear = 100.0
	ok(c.broken(car) and c.mods(car).top_speed < 1.12, "a worn out matatu pulls worse")
	var half := c.repair_cost(car)
	var worn: float = car.wear
	ok(c.repair(car.uid) and car.wear == 0.0, "repair mends it")
	car.wear = worn
	ok(absi(c.repair_cost(car) - half * 2) <= 1 and c.repairs == 1, "the first full repair is half price")
	car.wear = 0.0
	car.wear = 50.0
	c.money = 100
	ok(c.repair(car.uid) and c.money == 0 and car.wear < 50.0 and car.wear > 0.0, "part repair with little money")
	ok(c.paint(car.uid, "purple") == false, "paint needs money")
	c.rename(car.uid, "  A very long matatu name  ")
	ok(car.name == "A very long mata", "names are trimmed")
	c.money = 0
	car.loan = 0
	ok(c.sell_car(car.uid) and c.money > 5000 and c.active == -1, "selling gives money and Otis's matatu back")


func _record() -> void:
	var c := fresh(5000)
	c.licensed = true
	var red := {"label": "Red light", "fine": 300, "points": 3}
	c.finish_trip(trip(1200, [red, red]))
	ok(c.money == 5000 + 200 - 600, "fines bite into savings")
	c.finish_trip(trip(1700, [red]))
	ok(c.points == 9 and c.can_drive(), "nine points: still driving")
	c.finish_trip(trip(1700, [red]))
	ok(c.points == 12 and c.suspended == 3 and not c.can_drive(), "ten points suspend the licence")
	for i in 3:
		c.finish_shift(1.0, 0)
	ok(c.can_drive() and c.points == 12, "three shifts bring it back, the points stay")
	c.finish_trip(trip())
	ok(c.can_drive() and c.points == 11, "the same step is not served twice, and a clean trip takes a point off")
	c.finish_trip(trip(1700, [red]))
	ok(c.suspended == 6, "fourteen points suspend for longer")
	c.suspended = 0
	for i in 10:
		c.finish_trip(trip())
	ok(c.points == 0 and c.served == 0, "ten clean trips wipe the points")
	var rough := fresh(5000)
	rough.licensed = true
	for i in Career.KNOWN_AFTER - 1:
		rough.finish_trip(trip(900))
	ok(rough.why_no_car() != "", "poor trips earn no trust at first")
	rough.finish_trip(trip(900))
	ok(rough.why_no_car() == "", "after %d trips the SACCO knows you anyway" % Career.KNOWN_AFTER)


func _garages() -> void:
	var c := fresh(500000)
	c.licensed = true
	c.trust = 5
	c.buy_car(CarData.FIRST, false)
	ok(not c.buy_car(CarData.FIRST, false), "one parking place holds one car")
	ok(c.car_found("mzee").contains("Otis keeps it") and c.held == ["mzee"], "a found car waits when there is no room")
	ok(c.car_found("mzee") == "", "a car is found only once")
	ok(c.buy_garage("lockup") and c.held.is_empty() and c.cars.size() == 2, "a garage makes room for it")
	ok(not c.buy_garage("lockup"), "a garage is bought once")
	ok(not c.buy_car("mzee", false), "hidden cars are not for sale")
	ok(not c.drive_car(c.cars[1].uid), "a found car needs its parts first")
	for part: String in c.restoring.missing(c.cars[1].uid).duplicate():
		c.part_found(c.cars[1].uid, part)
	ok(c.drive_car(c.cars[1].uid) and c.active_car().id == "mzee", "you can drive a found car")
	var homes := 0
	while c.buy_home():
		homes += 1
	ok(homes == 4 and c.places() == 8, "homes improve in order and add parking")
	c.buy_property("flats")
	var before := c.waiting_money
	c.finish_shift(1.0, 0)
	ok(c.waiting_money - before == 1250, "property pays rent every trip")
	c.last_seen = 1000000
	c.waiting_money = 0
	ok(c.catch_up(1000000 + 3600 * 50) == 1250 * 6, "time away pays six rounds at most")
	ok(c.catch_up(1000000) == 0, "turning the clock back pays nothing")


func _crews() -> void:
	var c := fresh(500000)
	c.licensed = true
	c.trust = 5
	c.garages = ["yard"]
	for i in 3:
		c.buy_car(CarData.FIRST, false)
	ok(c.active == c.cars[0].uid, "you drive the first one")
	while c.staff.size() < 4:
		c.hire(c.hopefuls[0].uid)
		if c.hopefuls.is_empty():
			c.new_hopefuls()
	var drivers := c.staff.filter(func(p: Dictionary) -> bool: return p.role == "driver" and p.car != -1).size()
	ok(drivers == 2, "drivers go to the free matatus")
	var total := 0
	for i in 40:
		c.waiting_money = 0
		c.finish_shift(1.0, 0)
		total += c.waiting_money
		for car in c.cars:
			total -= c.repair_cost(car)
			c.repair(car.uid)
	print("     two crews earn %d a trip after repairs" % (total / 40))
	ok(total / 40 > 150 and total / 40 < 1600, "two crews are worth having but not a fortune")
	var p := c.staff[0]
	c.set_wage(p.uid, 0)
	for i in 30:
		c.finish_shift(1.0, 0)
	ok(c.person(p.uid).is_empty(), "underpaid people leave")
	c.staff[0].car = c.cars[1].uid
	c.drive_car(c.cars[1].uid)
	ok(c.crew(c.cars[1].uid, "driver").is_empty(), "the hired driver steps aside for you")


func _saving() -> void:
	var c := fresh(50000)
	c.licensed = true
	c.trust = 7
	c.buy_car(CarData.FIRST, true)
	c.upgrade(c.cars[0].uid, "tyres")
	c.hire(c.hopefuls[0].uid)
	c.waiting_money = -120
	c.store()
	var d := Career.new()
	d.load_save()
	ok(d.money == c.money and d.cars.size() == 1 and d.level(d.cars[0], "tyres") == 1 and d.cars[0].loan == 15000 and d.staff.size() == 1, "a career comes back after saving")
	ok(d.active == c.active and d.waiting_money == -120 and d.licensed, "so do the active car and the job")
	d.finish_trip(trip())
	ok(true, "and it can be played on")
	var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
	f.store_string('{"money":780,"trips":3,"best_comfort":98}')
	f.close()
	var old := Career.new()
	old.load_save()
	ok(old.money == 780 and old.trips == 3 and old.licensed and old.stage == "driver", "saves from the first test build carry on as a hired driver")
	for junk: String in ["", "[1,2]", "{\"version\":2,\"cars\":[{\"id\":\"nope\",\"uid\":1},5],\"staff\":\"x\",\"money\":\"lots\",\"home\":99}"]:
		SafeFile.drop(Career.test_path)      # or the save from before the damage would be used
		f = FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		old = Career.new()
		old.load_save()
		ok(old.money == 0 and old.cars.is_empty() and old.home < Career.HOMES.size(), "a damaged save doesn't crash the game")


func _speeds() -> void:
	var want := {0: "", 5: "", 6: "speed_6", 10: "speed_6", 11: "speed_11", 15: "speed_11", 16: "speed_16", 20: "speed_16", 21: "speed_21", 60: "speed_21"}
	var fine := true
	for over: int in want:
		fine = fine and Violations.speed_rule(over) == want[over]
	ok(fine, "speeding bands match the published schedule")
