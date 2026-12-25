extends SceneTree
## The long game: godot --headless --fixed-fps 60 --path . -s tests/empire_test.gd

const FILE := "user://empire_test.json"

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


## An owner with some matatus. The first is the one the player drives.
func owner_of(cars := 3, money := 900000) -> Career:
	PoliceStop.always = 0
	Career.test_path = FILE
	DirAccess.remove_absolute(FILE)
	var c := Career.new()
	c.rng.seed = 5
	c.licensed = true
	c.stage = "owner"
	c.garages = Career.GARAGES.keys()
	c.new_hopefuls()
	for i in cars:
		c._add_car(CarData.FIRST, 0.0)
	c.active = c.cars[0].uid
	c.money = money
	return c


func worker(c: Career, role: String, car: int, more := {}) -> Dictionary:
	var p := {"uid": c.next_uid, "name": "Test %d" % c.next_uid, "role": role, "skill": 3, "habit": "careful", "ask": 200, "wage": 200, "mood": 70.0, "car": car, "done": 0, "lessons": 0}
	p.merge(more, true)
	c.next_uid += 1
	c.staff.append(p)
	return p


func again() -> Career:
	var c := Career.new()
	c.load_save()
	return c


func _initialize() -> void:
	_skills()
	_ladder()
	_newcomer()
	_wrecks()
	_board()
	_turf()
	_damage()
	await _screens()
	await _cities()
	await _leaving()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _skills() -> void:
	var c := owner_of()
	var s := c.empire.skills
	ok(s.spare(c) == 0 and not s.learn(c, "hands"), "level 1 has nothing to spend")
	c.standing.xp = Standing.xp_for(5)
	ok(s.spare(c) == 4, "each level after that gives a point")
	var full := c.price("matatu_14")
	for id: String in DriverSkills.ALL:
		s.learn(c, id)
	ok(s.spare(c) == 0 and c.price("matatu_14") < full and c.price("matatu_14") > full * 0.95, "bargaining takes a little off a car")
	var t := Trip.new()
	s.prepare(t)
	ok(t.comfort_factor > 1.0 and t.slack == 8.0 and s.wear() < 1.0, "hands, streets and ears help on the road")
	t.free()
	ok(again().empire.skills.points == s.points, "skills are saved")
	c.standing.xp = Standing.xp_for(40)
	for i in 20:
		for id: String in DriverSkills.ALL:
			s.learn(c, id)
	ok(s.spare(c) == 0 and s.of("ear") == DriverSkills.MOST, "in the end everything is mastered")


func _ladder() -> void:
	var c := owner_of(4)
	var l := c.empire.ladder
	worker(c, "driver", c.cars[1].uid)
	var p := worker(c, "conductor", c.cars[1].uid)
	ok(not l.train(c, p.uid) and Ladder.why_not(c, p) == "12 more trips first", "a conductor works first")
	for i in 12:
		c._crews_work()
	var had := c.money
	ok(l.train(c, p.uid) and c.money == had - 1500 and p.car == -1, "then the lessons cost money and time")
	c.next_post(p.uid)
	ok(p.car == -1, "nobody works while at the driving school")
	var saved := again().person(p.uid)
	ok(saved.lessons == 4 and saved.done == 12, "training is saved")
	for i in 4:
		c._crews_work()
	ok(p.role == "driver" and p.lessons == 0 and c.news[-1].contains("Asante"), "a happy one thanks you")
	c.next_post(p.uid)
	ok(p.car == c.cars[2].uid, "and gets a matatu to drive")
	var q := worker(c, "conductor", c.cars[2].uid, {"done": 12, "mood": 40.0})
	l.train(c, q.uid)
	for i in 4:
		c._crews_work()
	ok(c.person(q.uid).is_empty() and q.name in l.rivals, "an unhappy one starts their own line")
	p.merge({"done": 25, "skill": 5}, true)
	ok(l.train(c, p.uid), "a good driver can become the manager")
	for i in 6:
		c._crews_work()
	ok(p.role == "manager" and Ladder.manager(c).uid == p.uid, "and does")
	c.store()
	ok(not c.full_crew() and again().person(p.uid).role == "manager", "a manager takes no crew place, and is saved")
	ok(l._manage(c, 10000) == int(10000 * 0.18) - p.wage, "a manager brings in more than one tenth of the crews' money, less the wage")
	var r := worker(c, "driver", c.cars[3].uid, {"done": 30, "skill": 5})
	ok(Ladder.why_not(c, r) == "One manager is enough", "one is enough")
	r.skill = 3
	r.done = 19
	c._crews_work()
	ok(r.skill == 4 and r.ask > 200, "working makes people better, and dearer")


func _newcomer() -> void:
	var c := owner_of(1)
	var n := c.empire.newcomer
	c._round()
	ok(n.state == "none", "nobody comes to someone with one matatu")
	c._add_car(CarData.FIRST, 0.0)
	c._round()
	ok(n.asking(), "with two, a newcomer asks for work")
	worker(c, "driver", c.cars[1].uid)
	n.hire(c, 2)
	var p := c.person(n.uid)
	ok(p.role == "conductor" and p.habit == "careful" and p.car == c.cars[1].uid and not n.asking(), "advice shapes the worker, who starts at once")
	p.wage = 100
	for i in 32:
		c._round()
	ok(not c.person(n.uid).is_empty() and n.told == 4 and p.skill > 3, "they stay, learn fast and write")
	var d := again().empire.newcomer
	ok(d.uid == n.uid and d.state == "hired" and d.told == 4, "and are saved")
	c.let_go(n.uid)
	c._round()
	ok(n.state == "done", "letting them go ends it")


func _wrecks() -> void:
	var c := owner_of(2)
	c.standing.xp = Standing.xp_for(8)
	c._add_wreck("dhahabu")
	var wreck: Dictionary = c.cars[-1]
	ok(not c.can_work(wreck) and not FleetBoard.open(c), "a car without its parts does not count towards the fleet")
	c.staff.clear()
	c.empire.newcomer.look(c)
	c.empire.newcomer.hire(c, 0)
	ok(c.person(c.empire.newcomer.uid).car != wreck.uid, "nobody is sent to work in it")
	worker(c, "driver", wreck.uid)
	ok(not FleetBoard.working(c).has(wreck) and Convoy.crews(c).is_empty() and c.empire.crew_roads(c).is_empty(), "it is not on the board, in a convoy or on a road")
	for part: Array in Restoration.PARTS.dhahabu:
		c.part_found(wreck.uid, part[0])
	ok(FleetBoard.open(c) and FleetBoard.working(c).size() == 1, "once it runs, it works like any other")


func _board() -> void:
	var c := owner_of(4)
	var b := c.empire.board
	c._round()
	ok(not FleetBoard.open(c) and b.crowd.is_empty(), "one open road needs no board")
	c.standing.xp = Standing.xp_for(8)
	for i in [1, 2, 3]:
		worker(c, "driver", c.cars[i].uid)
	c._round()
	ok(FleetBoard.open(c) and b.crowd.values().count(1) == 1 and b.crowd.values().count(-1) == 1 and b.heard.size() == 3, "every morning has a busy road, an empty one and three rumours")
	var busy: String = b.crowd.find_key(1)
	var quiet: String = b.crowd.find_key(-1)
	var d := c.staff[0]
	ok(b.factor(c, c.cars[1], d, busy) > b.factor(c, c.cars[1], d, quiet) * 1.1, "a busy road pays more than an empty one")
	b.wet = true
	var dry := b.factor(c, c.cars[1], d, "magadi")
	d.habit = "fast"
	ok(b.factor(c, c.cars[1], d, "magadi") < dry, "only careful drivers do well on wet dirt")
	for car in FleetBoard.working(c):
		b.send(c, car.uid, b.best(c, car))
	for id: String in ["kasarani", "rongai", "limuru", "magadi"]:
		b.crowd = {"kasarani": 0, "rongai": 0, "limuru": 0, "magadi": 0}
		b.wet = false
		b.crowd[id] = 1
		ok(b.best(c, c.cars[1]) == id, "a packed road is the best road: %s" % id)
	for car in FleetBoard.working(c):
		b.send(c, car.uid, b.best(c, car))
	ok(again().empire.board.roads == b.roads and again().empire.board.crowd == b.crowd and again().empire.board.heard == b.heard, "the board is saved")
	c._round()
	ok(b.last.is_empty(), "the day is judged in the evening")
	c.standing.days += 1
	c._round()
	ok(b.last.right == 3 and b.last.pay == 3 * FleetBoard.RIGHT + FleetBoard.PERFECT and b.perfect == 1, "reading it right pays")
	ok(again().empire.board.last.pay == b.last.pay, "and is saved")
	for i in 300:
		c.standing.days += 1
		b.after_round(c)
	ok(b.score["Otis"][0] > b.score["Town FM"][0] and b.score["Town FM"][0] > b.score["Kevo"][0], "some people are worth listening to: %s" % b.score)


func _turf() -> void:
	var c := owner_of(3)
	var t := c.empire.turf
	var good := {"fares": 1700, "tips": 0, "fines": 0, "offences": [], "comfort": 95.0, "target": 0, "carried": 25, "stages": 4, "stages_on_time": 4, "knocks": 0, "time": 240.0}
	c.finish_trip(good)
	var one := t.of("kasarani")
	ok(one > 3.0, "a good trip takes passengers from the rivals")
	var sum := 0.0
	for r: Array in t.table("kasarani", "You", []):
		sum += r[1]
	ok(absf(sum - 100.0) < 0.1, "all the shares make a whole")
	var trips := 1
	while not t.leads("kasarani") and trips < 60:
		c.finish_trip(good)
		trips += 1
	ok(trips > 8 and trips < 25, "leading a road takes %d good trips" % trips)
	var trip := Trip.new()
	c.empire.prepare(c, trip)
	ok(trip.more_waiting == Turf.BAY, "the leader has the best bay")
	trip.free()
	ok(c.empire.fares(c, c.cars[1], worker(c, "driver", c.cars[1].uid)) > 1.0, "and crews who earn more")
	c._round()
	var had := c.money
	t.share["kasarani"] = 59.0
	c.finish_trip(good)
	ok("kasarani" in t.won and c.money > had + 5000, "holding most of a road wins it once")
	ok(is_equal_approx(again().empire.turf.of("kasarani"), t.of("kasarani")) and again().empire.turf.won == t.won, "roads are saved")
	t.share["rongai"] = 10.0
	c._round()
	ok(t.of("rongai") == 9.5 and t.of("kasarani") > 59.0, "a road without your people slips, one with a crew does not")


func _damage() -> void:
	for junk: String in ["{\"version\":2,\"skills\":[1],\"ladder\":\"x\",\"newcomer\":{\"state\":5,\"who\":3,\"told\":99}}", "{\"version\":2,\"skills\":{\"hands\":99,\"fly\":3},\"ladder\":{\"rivals\":[1,{}]},\"newcomer\":7,\"board\":{\"roads\":{\"1\":\"moon\"},\"crowd\":[],\"heard\":[5,{\"who\":\"Otis\"}],\"last\":{\"lines\":4},\"score\":{\"Otis\":[1]}},\"turf\":{\"share\":{\"kasarani\":\"all\",\"moon\":4.0},\"won\":7}}"]:
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		var c := again()
		ok(c.empire.skills.of("hands") <= 3 and c.empire.ladder.rivals.is_empty() and c.empire.newcomer.state == "none" and c.empire.board.heard.is_empty() and c.empire.turf.share.is_empty(), "a damaged save does no harm")


func _cities() -> void:
	var c := owner_of(4)
	c.trips = 90
	c.standing.xp = Standing.xp_for(9)
	c.story.family.step = 3
	c.story.titles.earned.assign(["road"])
	var t := c.empire.cities
	ok(Cities.why_not(c).contains("5 matatus") and not t.move(c, "mombasa", "ear"), "nobody leaves before there is an empire")
	c._add_car(CarData.FIRST, 0.0)
	c.empire.turf.won = ["kasarani", "rongai"]
	c.yard.stock(c)
	c._add_wreck("dhahabu")
	ok(Cities.why_not(c) == "" and not t.move(c, "nairobi", "ear") and not t.move(c, "moon", "ear"), "with one, another city can be chosen")
	ok(t.move(c, "mombasa", "ear"), "the player begins again")
	ok(c.city == "mombasa" and Route.FIRST == "mtwapa" and c.route_now() == "mtwapa" and not Route.ALL.has("kasarani"), "in Mombasa, on its own roads")
	ok(c.cars.is_empty() and c.staff.is_empty() and c.money == Cities.POCKET and c.trips == 0 and c.standing.level() == 1 and c.can_drive() and not c.is_owner(), "with a licence and little else")
	ok(c.empire.skills.of("ear") == DriverSkills.MOST and c.empire.skills.spare(c) == 0 and c.empire.turf.share.is_empty(), "and one skill mastered")
	ok(c.story.family.step == 3 and "road" in c.story.titles.earned, "home and titles come along")
	ok(c.yard.offers.is_empty() and c.restoring.save().missing.is_empty() and c.found.is_empty(), "the old yard and the unfinished cars stay behind")
	c._add_wreck("dhahabu")
	var parts := 0
	for road: String in Route.ALL:
		parts += c.restoring.on_road(c, road, false).size() + c.restoring.on_road(c, road, true).size()
	ok(parts == Restoration.PARTS.dhahabu.size(), "every part of a hidden car can be found on the new roads")
	for p: Array in Restoration.PARTS.dhahabu:
		ok(Restoration.where(p) != "" and Restoration.who_has(p).contains("stage at"), "%s: %s" % [p[0], Restoration.who_has(p)])
	c.yard.stock(c)
	c.store()
	ok(c.yard.offers.size() == UsedYard.SIZE and again().restoring.missing(c.cars[-1].uid).size() == parts, "a new yard opens, and the parts still missing are saved")
	var had := c.waiting_money
	c._round()
	ok(c.waiting_money == had + Cities.SENDS + Cities.ESTATE, "Nairobi sends money")
	var d := again()
	ok(d.city == "mombasa" and d.empire.cities.behind == ["nairobi"] and d.empire.skills.kept == ["ear"] and d.route == "mtwapa", "all of it is saved")
	MapData.forget()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	ok(MapData.roads().size() == 3 and main.route.id == "mtwapa" and main.route.stage_name(0) == "Mombasa Town", "the streets and the map are Mombasa's")
	for page: String in ["work", "record", "property", "phone", "garage", "buy"]:
		main.career_ui.open(page)
		await process_frame
	main._on_work("drive")
	for i in 30:
		await physics_frame
	ok(main.state == 1 and main.trip.waiting[0].size() > 5, "and people are waiting")
	main.queue_free()
	await process_frame
	for i in 5:
		d._add_car(CarData.FIRST, 0.0)
	d.stage = "owner"
	d.empire.turf.won = ["mtwapa", "ukunda"]
	ok(d.empire.cities.move(d, "kisumu", "hands") and d.empire.skills.kept.size() == 2 and d.empire.cities.sends() == 2 * Cities.SENDS + Cities.ESTATE and Route.FIRST == "maseno", "a third city, a second skill")
	DirAccess.remove_absolute(FILE)
	var e := again()
	ok(e.city == "nairobi" and Route.FIRST == "kasarani", "a new career starts in Nairobi")


## The button on the Routes page, with the whole game running.
func _leaving() -> void:
	var c := owner_of(5)
	c.opened = true
	c.empire.turf.won = ["kasarani", "rongai"]
	c.store()
	change_scene_to_file("res://main.tscn")
	for i in 5:
		await process_frame
	var old := current_scene.get_instance_id()
	EmpireUi.page = "routes"
	EmpireUi.moving = "kisumu"
	var ui: CareerUi = current_scene.career_ui
	ui.open("staff")
	for tap in 2:
		await process_frame
		for b: Button in ui._list.find_children("*", "Button", true, false):
			if b.text in ["Bargaining", "Tap again to leave"]:
				b.pressed.emit()
				break
	for i in 200:
		await process_frame
		if current_scene and current_scene.get_instance_id() != old:
			break
	await physics_frame
	ok(current_scene.career.city == "kisumu" and current_scene.route.id == "maseno" and current_scene.career_ui.visible, "two taps, and the game opens in Kisumu")
	ok(current_scene.career.empire.skills.kept == ["bargain"], "with the skill that was chosen")
	current_scene.queue_free()
	await process_frame


func _screens() -> void:
	var c := owner_of(3)
	c.standing.xp = Standing.xp_for(3)
	worker(c, "driver", c.cars[1].uid, {"done": 30, "skill": 4})
	worker(c, "conductor", c.cars[1].uid, {"lessons": 2})
	worker(c, "manager", -1)
	c._round()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var ui: CareerUi = main.career_ui
	for page: String in ["work", "staff", "record"]:
		ui.open(page)
		await process_frame
		ok(ui._list.get_child_count() > 2, "the %s page draws" % page)
	main.career.standing.xp = Standing.xp_for(8)
	main.career.empire.turf.share["kasarani"] = 50.0
	for page: String in ["board", "routes"]:
		EmpireUi.page = page
		ui.open("staff")
		await process_frame
		ok(ui._list.get_child_count() > 3, "the %s page draws" % page)
	EmpireUi.page = "people"
	ui.work_pressed.emit("drive")
	await physics_frame
	ok(main.world.find_children("*", "Label3D", true, false).any(func(l: Label3D) -> bool: return l.text.begins_with("BAY 1")), "the leader's bay is marked at the stages")
	main.queue_free()
	await process_frame
